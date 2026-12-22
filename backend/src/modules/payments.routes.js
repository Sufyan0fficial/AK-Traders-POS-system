import { Router } from "express";
import { z } from "zod";
import { Payment } from "../models/Payment.js";
import { Customer } from "../models/Customer.js";
import { Supplier } from "../models/Supplier.js";
import { Sale } from "../models/Sale.js";
import { Purchase } from "../models/Purchase.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { badRequest, notFound } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
const createSchema = z.object({
  partyType: z.enum(["customer", "supplier"]),
  partyId: oid,
  amount: z.number().int().positive(), // minor units
  method: z.string().optional().default("cash"),
  refType: z.string().optional().default(""),
  refId: oid.nullable().optional(),
  note: z.string().optional().default(""),
});

const router = Router();
router.use(requireAuth, requireTenant);

// Due collection / party payment.
router.post("/", requirePermission("payments.create"), validate(createSchema),
  asyncHandler(async (req, res) => {
    const { partyType, partyId, amount, method, refType, refId, note } = req.body;
    const Model = partyType === "customer" ? Customer : Supplier;
    const party = await Model.findOne({ _id: partyId, businessId: req.businessId });
    if (!party) throw notFound(`${partyType} not found in this business`);

    let sale = null;
    if (refType === "sale" && refId) {
      sale = await Sale.findOne({ _id: refId, businessId: req.businessId });
      if (!sale) throw notFound("Sale not found in this business");
      if (amount > sale.due) throw badRequest("Payment exceeds sale due amount");
    }
    let purchase = null;
    if (refType === "purchase" && refId) {
      purchase = await Purchase.findOne({ _id: refId, businessId: req.businessId });
      if (!purchase) throw notFound("Purchase not found in this business");
      if (amount > purchase.due) throw badRequest("Payment exceeds purchase due amount");
    }

    const payment = await Payment.create({
      businessId: req.businessId, partyType, partyId, amount, method,
      refType, refId: refId || null, note, createdBy: req.user._id,
    });

    if (sale) {
      sale.paid += amount;
      sale.due -= amount;
      sale.status = sale.due === 0 ? "completed" : "partial";
      await sale.save();
    }
    if (purchase) {
      purchase.paid += amount;
      purchase.due -= amount;
      purchase.status = purchase.due === 0 ? "completed" : "partial";
      await purchase.save();
    }
    res.status(201).json({
      data: payment,
      ...(sale ? { sale } : {}),
      ...(purchase ? { purchase } : {}),
    });
  }));

router.get("/", requirePermission("sales.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.partyId) filter.partyId = req.query.partyId;
  if (req.query.partyType) filter.partyType = req.query.partyType;
  res.json(await paginate(
    Payment.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    Payment.countDocuments(filter),
    { page, limit }
  ));
}));

export default router;
