import { Router } from "express";
import { z } from "zod";
import mongoose from "mongoose";
import { Purchase } from "../models/Purchase.js";
import { PurchaseReturn } from "../models/PurchaseReturn.js";
import { Supplier } from "../models/Supplier.js";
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
  resolveStockLocation, loadProducts, priceItems, stripInternal,
  applyStockLines, buildReturnLines,
} from "./helpers.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
const createSchema = z.object({
  supplierId: oid.nullable().optional(),
  storeId: oid.nullable().optional(),
  warehouseId: oid.nullable().optional(),
  supplierInvoiceNo: z.string().optional().default(""),
  items: z.array(withQty(z.object({
    productId: oid,
    ...qtyField, // decimal KG for weight products
    price: z.number().int().min(0).optional(), // unit/per-KG cost; defaults to product.costPrice
    discount: z.number().int().min(0).optional().default(0),
  }))).min(1),
  discount: z.number().int().min(0).optional().default(0),
  paid: z.number().int().min(0).optional().default(0),
  paymentMethod: z.string().optional().default("cash"),
  note: z.string().optional().default(""),
});
const returnSchema = z.object({
  items: z.array(withQty(z.object({ productId: oid, ...qtyField }))).min(1),
  reason: z.string().optional().default(""),
});

const router = Router();
router.use(requireAuth, requireTenant);

router.post("/", requirePermission("purchases.manage"), validate(createSchema),
  asyncHandler(async (req, res) => {
    const {
      supplierId, storeId, warehouseId, supplierInvoiceNo, items,
      discount: orderDiscount, paid, paymentMethod, note,
    } = req.body;

    if (supplierId) {
      const supplier = await Supplier.findOne({ _id: supplierId, businessId: req.businessId });
      if (!supplier) throw notFound("Supplier not found");
    }
    const { locationType, locationId } = await resolveStockLocation(
      req.businessId, { storeId, warehouseId }
    );
    const byId = await loadProducts(req.businessId, items);
    const { lines, subtotal, lineDiscounts, taxTotal } = priceItems(items, byId, "costPrice");

    const total = subtotal - lineDiscounts - orderDiscount + taxTotal;
    if (total < 0) throw badRequest("Discount exceeds purchase total");
    const paidApplied = Math.min(paid, total);
    const due = total - paidApplied;
    if (due > 0 && !supplierId) throw badRequest("A supplier is required for a due (credit) purchase");

    await applyStockLines({
      businessId: req.businessId, lines, locationType, locationId,
      deltaSign: 1, type: "purchase", refType: "purchase", userId: req.user._id,
    });

    const business = await Business.findByIdAndUpdate(
      req.businessId, { $inc: { purchaseSeq: 1 } }, { new: true }
    );
    const purchaseNo = `PUR-${String(business.purchaseSeq).padStart(6, "0")}`;

    const purchase = await Purchase.create({
      businessId: req.businessId,
      storeId: locationType === "store" ? locationId : (storeId || null),
      warehouseId: locationType === "warehouse" ? locationId : (warehouseId || null),
      purchaseNo, supplierId: supplierId || null, supplierInvoiceNo,
      items: stripInternal(lines),
      subtotal, discount: lineDiscounts + orderDiscount, tax: taxTotal,
      total, paid: paidApplied, due, paymentMethod, note,
      status: due === 0 ? "completed" : paidApplied > 0 ? "partial" : "due",
      createdBy: req.user._id,
    });

    // Latest purchase cost becomes the product's cost price (for profit reports).
    for (const line of lines) {
      if (line._product.costPrice !== line.price) {
        line._product.costPrice = line.price;
        await line._product.save();
      }
    }

    // Record purchase-time payment so the supplier ledger credits it once.
    if (supplierId && paidApplied > 0) {
      await Payment.create({
        businessId: req.businessId, partyType: "supplier", partyId: supplierId,
        amount: paidApplied, method: paymentMethod,
        refType: "purchase-pos", refId: purchase._id, createdBy: req.user._id,
      });
    }

    res.status(201).json({ data: purchase });
  }));

router.get("/", requirePermission("purchases.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.supplierId) filter.supplierId = req.query.supplierId;
  if (req.query.status) filter.status = req.query.status;
  res.json(await paginate(
    Purchase.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    Purchase.countDocuments(filter),
    { page, limit }
  ));
}));

router.get("/:id", requirePermission("purchases.view"), asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw notFound("Purchase not found");
  const purchase = await Purchase.findOne({ _id: req.params.id, businessId: req.businessId });
  if (!purchase) throw notFound("Purchase not found");
  res.json({ data: purchase });
}));

// Purchase return: stock goes back out, supplier due is reduced first,
// any remainder is a refund owed back from the supplier.
router.post("/:id/returns", requirePermission("purchases.manage"), validate(returnSchema),
  asyncHandler(async (req, res) => {
    if (!mongoose.isValidObjectId(req.params.id)) throw notFound("Purchase not found");
    const purchase = await Purchase.findOne({ _id: req.params.id, businessId: req.businessId });
    if (!purchase) throw notFound("Purchase not found");

    const prior = await PurchaseReturn.find({ businessId: req.businessId, purchaseId: purchase._id });
    const { lines, total } = buildReturnLines(req.body.items, purchase.items, prior);

    const byId = await loadProducts(req.businessId, lines.map((l) => ({ productId: l.productId.toString() })));
    const stockLines = lines.map((l) => ({ ...l, _trackStock: byId.get(l.productId.toString()).trackStock }));
    const locationType = purchase.storeId ? "store" : "warehouse";
    const locationId = purchase.storeId || purchase.warehouseId;
    await applyStockLines({
      businessId: req.businessId, lines: stockLines, locationType, locationId,
      deltaSign: -1, type: "return", refType: "purchase-return", userId: req.user._id,
    });

    const dueReduction = Math.min(total, purchase.due);
    const refund = Math.min(total - dueReduction, purchase.paid);
    purchase.due -= dueReduction;
    purchase.paid -= refund;
    purchase.returnedTotal += total;
    purchase.status = purchase.returnedTotal >= purchase.total ? "returned"
      : purchase.due === 0 ? "completed"
      : purchase.paid > 0 ? "partial" : "due";
    await purchase.save();

    const ret = await PurchaseReturn.create({
      businessId: req.businessId, purchaseId: purchase._id,
      supplierId: purchase.supplierId, items: lines, total,
      dueReduction, refund, reason: req.body.reason, createdBy: req.user._id,
    });
    res.status(201).json({ data: ret, purchase });
  }));

router.get("/:id/returns", requirePermission("purchases.view"), asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw notFound("Purchase not found");
  const purchase = await Purchase.findOne({ _id: req.params.id, businessId: req.businessId });
  if (!purchase) throw notFound("Purchase not found");
  const data = await PurchaseReturn.find({ businessId: req.businessId, purchaseId: purchase._id })
    .sort({ createdAt: -1 });
  res.json({ data });
}));

export default router;
