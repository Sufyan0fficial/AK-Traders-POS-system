import { Router } from "express";
import { z } from "zod";
import mongoose from "mongoose";
import { Sale } from "../models/Sale.js";
import { SaleReturn } from "../models/SaleReturn.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { qtyField, withQty } from "../utils/qty.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { notFound } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";
import { loadProducts, applyStockLines, buildReturnLines } from "./helpers.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
const returnSchema = z.object({
  items: z.array(withQty(z.object({ productId: oid, ...qtyField }))).min(1),
  reason: z.string().optional().default(""),
});

// Mounted at API root: /sales/:id/returns and /sale-returns
const router = Router();
router.use(requireAuth, requireTenant);

// Sale return: stock comes back, customer due is reduced first,
// any remainder is a cash refund to the customer.
router.post("/sales/:id/returns", requirePermission("sales.create"), validate(returnSchema),
  asyncHandler(async (req, res) => {
    if (!mongoose.isValidObjectId(req.params.id)) throw notFound("Sale not found");
    const sale = await Sale.findOne({ _id: req.params.id, businessId: req.businessId });
    if (!sale) throw notFound("Sale not found");

    const prior = await SaleReturn.find({ businessId: req.businessId, saleId: sale._id });
    const { lines, total } = buildReturnLines(req.body.items, sale.items, prior);

    const byId = await loadProducts(req.businessId, lines.map((l) => ({ productId: l.productId.toString() })));
    const stockLines = lines.map((l) => ({ ...l, _trackStock: byId.get(l.productId.toString()).trackStock }));
    const locationType = sale.storeId ? "store" : "warehouse";
    const locationId = sale.storeId || sale.warehouseId;
    await applyStockLines({
      businessId: req.businessId, lines: stockLines, locationType, locationId,
      deltaSign: 1, type: "return", refType: "sale-return", userId: req.user._id,
    });

    const dueReduction = Math.min(total, sale.due);
    const refund = Math.min(total - dueReduction, sale.paid);
    sale.due -= dueReduction;
    sale.paid -= refund;
    sale.returnedTotal = (sale.returnedTotal || 0) + total;
    sale.status = sale.returnedTotal >= sale.total ? "returned"
      : sale.due === 0 ? "completed"
      : sale.paid > 0 ? "partial" : "due";
    await sale.save();

    const ret = await SaleReturn.create({
      businessId: req.businessId, saleId: sale._id, customerId: sale.customerId,
      items: lines, total, dueReduction, refund,
      reason: req.body.reason, createdBy: req.user._id,
    });
    res.status(201).json({ data: ret, sale });
  }));

router.get("/sales/:id/returns", requirePermission("sales.view"), asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw notFound("Sale not found");
  const sale = await Sale.findOne({ _id: req.params.id, businessId: req.businessId });
  if (!sale) throw notFound("Sale not found");
  const data = await SaleReturn.find({ businessId: req.businessId, saleId: sale._id })
    .sort({ createdAt: -1 });
  res.json({ data });
}));

router.get("/sale-returns", requirePermission("sales.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.customerId) filter.customerId = req.query.customerId;
  res.json(await paginate(
    SaleReturn.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    SaleReturn.countDocuments(filter),
    { page, limit }
  ));
}));

export default router;
