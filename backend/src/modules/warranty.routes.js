import { Router } from "express";
import { z } from "zod";
import { Warranty } from "../models/Warranty.js";
import { WarrantyClaim } from "../models/WarrantyClaim.js";
import { Product } from "../models/Product.js";
import { Customer } from "../models/Customer.js";
import { Sale } from "../models/Sale.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { badRequest, conflict } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";
import { findScoped } from "./helpers.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");

export const warrantiesRouter = Router();
warrantiesRouter.use(requireAuth, requireTenant);

const createSchema = z.object({
  productId: oid,
  customerId: oid.nullable().optional(),
  saleId: oid.nullable().optional(),
  serialNumber: z.string().optional().default(""),
  startDate: z.string().datetime().optional(),
  months: z.number().int().min(0).optional(), // default: product.warrantyMonths
});
warrantiesRouter.post("/", requirePermission("warranty.manage"), validate(createSchema),
  asyncHandler(async (req, res) => {
    const product = await findScoped(Product, req.businessId, req.body.productId, "Product");
    if (req.body.customerId) {
      await findScoped(Customer, req.businessId, req.body.customerId, "Customer");
    }
    if (req.body.saleId) {
      await findScoped(Sale, req.businessId, req.body.saleId, "Sale");
    }
    const months = req.body.months ?? product.warrantyMonths ?? 0;
    if (months <= 0) throw badRequest("Warranty months must be greater than 0");
    const startDate = req.body.startDate ? new Date(req.body.startDate) : new Date();
    const expiryDate = new Date(startDate);
    expiryDate.setMonth(expiryDate.getMonth() + months);
    const doc = await Warranty.create({
      businessId: req.businessId, productId: product._id,
      customerId: req.body.customerId || null, saleId: req.body.saleId || null,
      serialNumber: req.body.serialNumber, startDate, months, expiryDate,
      status: expiryDate < new Date() ? "expired" : "active",
      createdBy: req.user._id,
    });
    res.status(201).json({ data: doc });
  }));

warrantiesRouter.get("/", requirePermission("warranty.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.productId) filter.productId = req.query.productId;
  if (req.query.customerId) filter.customerId = req.query.customerId;
  if (req.query.serialNumber) filter.serialNumber = req.query.serialNumber;
  if (req.query.status) filter.status = req.query.status;
  res.json(await paginate(
    Warranty.find(filter).populate("productId", "name").populate("customerId", "name")
      .sort({ createdAt: -1 }).skip(skip).limit(limit),
    Warranty.countDocuments(filter), { page, limit }
  ));
}));

warrantiesRouter.get("/:id", requirePermission("warranty.view"), asyncHandler(async (req, res) => {
  const doc = await findScoped(Warranty, req.businessId, req.params.id, "Warranty");
  const claims = await WarrantyClaim.find({
    businessId: req.businessId, warrantyId: doc._id,
  }).sort({ createdAt: -1 });
  res.json({ data: doc, claims });
}));

const updateSchema = z.object({
  serialNumber: z.string().optional(),
  status: z.enum(["active", "expired", "void"]).optional(),
});
warrantiesRouter.patch("/:id", requirePermission("warranty.manage"), validate(updateSchema),
  asyncHandler(async (req, res) => {
    const doc = await findScoped(Warranty, req.businessId, req.params.id, "Warranty");
    Object.assign(doc, req.body);
    await doc.save();
    res.json({ data: doc });
  }));

// ---- Claims ----
const claimSchema = z.object({ issue: z.string().min(1) });
warrantiesRouter.post("/:id/claims", requirePermission("warranty.manage"), validate(claimSchema),
  asyncHandler(async (req, res) => {
    const warranty = await findScoped(Warranty, req.businessId, req.params.id, "Warranty");
    if (warranty.status === "void") throw conflict("Warranty is void");
    if (warranty.expiryDate < new Date()) throw conflict("Warranty has expired");
    const claim = await WarrantyClaim.create({
      businessId: req.businessId, warrantyId: warranty._id,
      issue: req.body.issue, createdBy: req.user._id,
    });
    res.status(201).json({ data: claim });
  }));

export const warrantyClaimsRouter = Router();
warrantyClaimsRouter.use(requireAuth, requireTenant);

warrantyClaimsRouter.get("/", requirePermission("warranty.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.status) filter.status = req.query.status;
  if (req.query.warrantyId) filter.warrantyId = req.query.warrantyId;
  res.json(await paginate(
    WarrantyClaim.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    WarrantyClaim.countDocuments(filter), { page, limit }
  ));
}));

const claimUpdateSchema = z.object({
  status: z.enum(["open", "in-progress", "resolved", "rejected"]).optional(),
  resolution: z.string().optional(),
});
warrantyClaimsRouter.patch("/:id", requirePermission("warranty.manage"),
  validate(claimUpdateSchema), asyncHandler(async (req, res) => {
    const doc = await findScoped(WarrantyClaim, req.businessId, req.params.id, "Warranty claim");
    Object.assign(doc, req.body);
    await doc.save();
    res.json({ data: doc });
  }));
