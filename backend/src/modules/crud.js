import { Router } from "express";
import mongoose from "mongoose";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { notFound } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";

// Generic tenant-scoped CRUD. All queries are scoped by businessId, so
// another business's ids resolve to 404, never to data.
export function crudRouter({ model, createSchema, updateSchema, viewPerm, managePerm, searchFields = ["name"] }) {
  const router = Router();
  router.use(requireAuth, requireTenant);

  router.get("/", requirePermission(viewPerm), asyncHandler(async (req, res) => {
    const { page, limit, skip } = pageParams(req);
    const filter = { businessId: req.businessId };
    if (req.query.q) {
      const rx = new RegExp(req.query.q.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), "i");
      filter.$or = searchFields.map((f) => ({ [f]: rx }));
    }
    res.json(await paginate(
      model.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
      model.countDocuments(filter),
      { page, limit }
    ));
  }));

  router.post("/", requirePermission(managePerm), validate(createSchema),
    asyncHandler(async (req, res) => {
      const doc = await model.create({
        ...req.body, businessId: req.businessId, createdBy: req.user._id,
      });
      res.status(201).json({ data: doc });
    }));

  async function findScoped(req) {
    if (!mongoose.isValidObjectId(req.params.id)) throw notFound();
    const doc = await model.findOne({ _id: req.params.id, businessId: req.businessId });
    if (!doc) throw notFound();
    return doc;
  }

  router.get("/:id", requirePermission(viewPerm), asyncHandler(async (req, res) => {
    res.json({ data: await findScoped(req) });
  }));

  router.patch("/:id", requirePermission(managePerm), validate(updateSchema),
    asyncHandler(async (req, res) => {
      const doc = await findScoped(req);
      Object.assign(doc, req.body);
      await doc.save();
      res.json({ data: doc });
    }));

  router.delete("/:id", requirePermission(managePerm), asyncHandler(async (req, res) => {
    const doc = await findScoped(req);
    await doc.deleteOne();
    res.json({ ok: true });
  }));

  return router;
}
