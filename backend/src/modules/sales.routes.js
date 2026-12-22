import { Router } from "express";
import { z } from "zod";
import mongoose from "mongoose";
import { Sale } from "../models/Sale.js";
import { Customer } from "../models/Customer.js";
import { Payment } from "../models/Payment.js";
import { Business } from "../models/Business.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { badRequest, notFound } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";
import { qtyField, withQty } from "../utils/qty.js";
import {
  resolveStockLocation, loadProducts, priceItems, stripInternal, applyStockLines, notifyLowStock,
} from "./helpers.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
export const saleItemSchema = withQty(z.object({
  productId: oid,
  ...qtyField,
  price: z.number().int().min(0).optional(),      // minor units; defaults to product.salePrice
  discount: z.number().int().min(0).optional().default(0),
}));
const createSchema = z.object({
  customerId: oid.nullable().optional(),
  storeId: oid.nullable().optional(),
  warehouseId: oid.nullable().optional(),
  items: z.array(saleItemSchema).min(1),
  discount: z.number().int().min(0).optional().default(0), // order-level, minor units
  paid: z.number().int().min(0).optional().default(0),
  paymentMethod: z.string().optional().default("cash"),
});

// Shared by POS checkout and quotation conversion.
export async function createSaleRecord({
  businessId, userId, customerId, storeId, warehouseId, items,
  discount: orderDiscount = 0, paid = 0, paymentMethod = "cash",
}) {
  if (customerId) {
    const customer = await Customer.findOne({ _id: customerId, businessId });
    if (!customer) throw notFound("Customer not found");
  }
  const { locationType, locationId } = await resolveStockLocation(
    businessId, { storeId, warehouseId }
  );
  const byId = await loadProducts(businessId, items);
  const { lines, subtotal, lineDiscounts, taxTotal } = priceItems(items, byId, "salePrice");

  const total = subtotal - lineDiscounts - orderDiscount + taxTotal;
  if (total < 0) throw badRequest("Discount exceeds sale total");
  const paidApplied = Math.min(paid, total);
  const due = total - paidApplied;
  if (due > 0 && !customerId) throw badRequest("A customer is required for a due (credit) sale");

  // Decrement stock first; insufficient stock aborts before the sale is saved.
  await applyStockLines({
    businessId, lines, locationType, locationId,
    deltaSign: -1, type: "sale", refType: "sale", userId,
  });

  const business = await Business.findByIdAndUpdate(
    businessId, { $inc: { invoiceSeq: 1 } }, { new: true }
  );
  const invoiceNo = `${business.invoicePrefix || "INV-"}${String(business.invoiceSeq).padStart(6, "0")}`;

  const sale = await Sale.create({
    businessId,
    storeId: locationType === "store" ? locationId : (storeId || null),
    warehouseId: locationType === "warehouse" ? locationId : (warehouseId || null),
    invoiceNo, customerId: customerId || null,
    items: stripInternal(lines),
    subtotal, discount: lineDiscounts + orderDiscount, tax: taxTotal,
    total, paid: paidApplied, due, paymentMethod,
    status: due === 0 ? "completed" : paidApplied > 0 ? "partial" : "due",
    cashierId: userId, createdBy: userId,
  });

  // Record POS-time payment so the customer ledger credits it exactly once.
  if (customerId && paidApplied > 0) {
    await Payment.create({
      businessId, partyType: "customer", partyId: customerId,
      amount: paidApplied, method: paymentMethod,
      refType: "sale-pos", refId: sale._id, createdBy: userId,
    });
  }
  // Best-effort low-stock notifications; never block a completed sale.
  for (const line of lines) {
    if (line._trackStock) await notifyLowStock(businessId, line._product).catch(() => {});
  }
  return { sale, change: Math.max(0, paid - total) };
}

const router = Router();
router.use(requireAuth, requireTenant);

router.post("/", requirePermission("sales.create"), validate(createSchema),
  asyncHandler(async (req, res) => {
    const { sale, change } = await createSaleRecord({
      businessId: req.businessId, userId: req.user._id, ...req.body,
    });
    res.status(201).json({ data: sale, change });
  }));

router.get("/", requirePermission("sales.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.customerId) filter.customerId = req.query.customerId;
  if (req.query.status) filter.status = req.query.status;
  res.json(await paginate(
    Sale.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    Sale.countDocuments(filter),
    { page, limit }
  ));
}));

router.get("/:id", requirePermission("sales.view"), asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw notFound("Sale not found");
  const sale = await Sale.findOne({ _id: req.params.id, businessId: req.businessId });
  if (!sale) throw notFound("Sale not found");
  res.json({ data: sale });
}));

export default router;
