import { Router } from "express";
import { z } from "zod";
import mongoose from "mongoose";
import { Quotation } from "../models/Quotation.js";
import { Customer } from "../models/Customer.js";
import { Business } from "../models/Business.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { badRequest, conflict, notFound } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";
import { loadProducts, priceItems, stripInternal } from "./helpers.js";
import { createSaleRecord, saleItemSchema } from "./sales.routes.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
const createSchema = z.object({
  customerId: oid.nullable().optional(),
  items: z.array(saleItemSchema).min(1),
  discount: z.number().int().min(0).optional().default(0),
  validUntil: z.string().datetime().nullable().optional(),
  note: z.string().optional().default(""),
});
const updateSchema = z.object({
  status: z.enum(["draft", "sent", "accepted", "cancelled"]).optional(),
  validUntil: z.string().datetime().nullable().optional(),
  note: z.string().optional(),
});
const convertSchema = z.object({
  storeId: oid.nullable().optional(),
  warehouseId: oid.nullable().optional(),
  paid: z.number().int().min(0).optional().default(0),
  paymentMethod: z.string().optional().default("cash"),
});

const router = Router();
router.use(requireAuth, requireTenant);

async function findQuote(req) {
  if (!mongoose.isValidObjectId(req.params.id)) throw notFound("Quotation not found");
  const quote = await Quotation.findOne({ _id: req.params.id, businessId: req.businessId });
  if (!quote) throw notFound("Quotation not found");
  return quote;
}

router.post("/", requirePermission("sales.create"), validate(createSchema),
  asyncHandler(async (req, res) => {
    const { customerId, items, discount: orderDiscount, validUntil, note } = req.body;
    if (customerId) {
      const customer = await Customer.findOne({ _id: customerId, businessId: req.businessId });
      if (!customer) throw notFound("Customer not found");
    }
    const byId = await loadProducts(req.businessId, items);
    const { lines, subtotal, lineDiscounts, taxTotal } = priceItems(items, byId, "salePrice");
    const total = subtotal - lineDiscounts - orderDiscount + taxTotal;
    if (total < 0) throw badRequest("Discount exceeds quotation total");

    const business = await Business.findByIdAndUpdate(
      req.businessId, { $inc: { quotationSeq: 1 } }, { new: true }
    );
    const quote = await Quotation.create({
      businessId: req.businessId,
      quoteNo: `QUO-${String(business.quotationSeq).padStart(6, "0")}`,
      customerId: customerId || null,
      items: stripInternal(lines),
      subtotal, discount: lineDiscounts + orderDiscount, tax: taxTotal, total,
      validUntil: validUntil || null, note, createdBy: req.user._id,
    });
    res.status(201).json({ data: quote });
  }));

router.get("/", requirePermission("sales.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.customerId) filter.customerId = req.query.customerId;
  if (req.query.status) filter.status = req.query.status;
  res.json(await paginate(
    Quotation.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    Quotation.countDocuments(filter),
    { page, limit }
  ));
}));

router.get("/:id", requirePermission("sales.view"), asyncHandler(async (req, res) => {
  res.json({ data: await findQuote(req) });
}));

router.patch("/:id", requirePermission("sales.create"), validate(updateSchema),
  asyncHandler(async (req, res) => {
    const quote = await findQuote(req);
    if (quote.status === "converted") throw conflict("Converted quotation cannot be changed");
    Object.assign(quote, req.body);
    await quote.save();
    res.json({ data: quote });
  }));

router.delete("/:id", requirePermission("sales.create"), asyncHandler(async (req, res) => {
  const quote = await findQuote(req);
  if (quote.status === "converted") throw conflict("Converted quotation cannot be deleted");
  await quote.deleteOne();
  res.json({ data: { deleted: true } });
}));

// Convert to a real sale (stock decrements, invoice issued). One-time only.
router.post("/:id/convert", requirePermission("sales.create"), validate(convertSchema),
  asyncHandler(async (req, res) => {
    const quote = await findQuote(req);
    if (quote.status === "converted") throw conflict("Quotation already converted");
    if (quote.status === "cancelled") throw conflict("Cancelled quotation cannot be converted");

    // Preserve quoted prices/discounts; order discount already in quote.discount
    // minus line discounts, so pass the remainder as order-level discount.
    const lineDiscounts = quote.items.reduce((s, i) => s + i.discount, 0);
    const { sale, change } = await createSaleRecord({
      businessId: req.businessId, userId: req.user._id,
      customerId: quote.customerId,
      storeId: req.body.storeId, warehouseId: req.body.warehouseId,
      items: quote.items.map((i) => ({
        productId: i.productId.toString(), qty: i.qty, price: i.price, discount: i.discount,
      })),
      discount: quote.discount - lineDiscounts,
      paid: req.body.paid, paymentMethod: req.body.paymentMethod,
    });

    quote.status = "converted";
    quote.convertedSaleId = sale._id;
    await quote.save();
    res.status(201).json({ data: quote, sale, change });
  }));

export default router;
