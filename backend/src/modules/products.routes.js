import { Router } from "express";
import { z } from "zod";
import mongoose from "mongoose";
import { Product } from "../models/Product.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { notFound } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
const money = z.number().int().min(0);
const createSchema = z.object({
  name: z.string().min(1),
  sku: z.string().optional().default(""),
  barcode: z.string().optional().default(""),
  categoryId: oid.nullable().optional(),
  brandId: oid.nullable().optional(),
  unitId: oid.nullable().optional(),
  costPrice: money.optional().default(0),
  salePrice: money,
  taxRateBps: z.number().int().min(0).max(10000).optional().default(0),
  sellByWeight: z.boolean().optional().default(false),
  unitType: z.enum(["unit", "kg"]).optional(),
  lowStockThreshold: z.number().min(0).nullable().optional(),
  trackStock: z.boolean().optional().default(true),
  imageUrl: z.string().optional().default(""),
  warrantyMonths: z.number().int().min(0).optional().default(0),
});
const updateSchema = createSchema.partial().extend({ isActive: z.boolean().optional() });

const router = Router();
router.use(requireAuth, requireTenant);

router.get("/", requirePermission("products.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.categoryId) filter.categoryId = req.query.categoryId;
  if (req.query.q) {
    const rx = new RegExp(req.query.q.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), "i");
    filter.$or = [{ name: rx }, { sku: rx }, { barcode: rx }];
  }
  res.json(await paginate(
    Product.find(filter).sort({ name: 1 }).skip(skip).limit(limit),
    Product.countDocuments(filter),
    { page, limit }
  ));
}));

router.get("/barcode/:code", requirePermission("products.view"), asyncHandler(async (req, res) => {
  const product = await Product.findOne({ businessId: req.businessId, barcode: req.params.code });
  if (!product) throw notFound("No product with that barcode");
  res.json({ data: product });
}));

router.post("/", requirePermission("products.manage"), validate(createSchema),
  asyncHandler(async (req, res) => {
    const body = { ...req.body };
    body.unitType = body.sellByWeight ? "kg" : (body.unitType || "unit");
    body.sellByWeight = body.unitType === "kg";
    const product = await Product.create({
      ...body, businessId: req.businessId, createdBy: req.user._id,
    });
    res.status(201).json({ data: product });
  }));

async function findScoped(req) {
  if (!mongoose.isValidObjectId(req.params.id)) throw notFound("Product not found");
  const doc = await Product.findOne({ _id: req.params.id, businessId: req.businessId });
  if (!doc) throw notFound("Product not found");
  return doc;
}

router.get("/:id", requirePermission("products.view"), asyncHandler(async (req, res) => {
  res.json({ data: await findScoped(req) });
}));
router.patch("/:id", requirePermission("products.manage"), validate(updateSchema),
  asyncHandler(async (req, res) => {
    const doc = await findScoped(req);
    const body = { ...req.body };
    if (body.sellByWeight !== undefined || body.unitType !== undefined) {
      body.unitType = body.sellByWeight ? "kg" : (body.unitType || "unit");
      body.sellByWeight = body.unitType === "kg";
    }
    Object.assign(doc, body);
    await doc.save();
    res.json({ data: doc });
  }));
router.delete("/:id", requirePermission("products.manage"), asyncHandler(async (req, res) => {
  const doc = await findScoped(req);
  await doc.deleteOne();
  res.json({ ok: true });
}));

export default router;
