import { Router } from "express";
import { z } from "zod";
import { Bom } from "../models/Bom.js";
import { ProductionOrder } from "../models/ProductionOrder.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { badRequest } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";
import { crudRouter } from "./crud.js";
import { findScoped, loadProducts, resolveStockLocation, notifyLowStock } from "./helpers.js";
import { applyStockChange } from "./inventory.routes.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");

// ---- BOMs / recipes ----
const bomCreate = z.object({
  name: z.string().min(1),
  finishedProductId: oid,
  outputQty: z.number().positive().optional().default(1),
  items: z.array(z.object({
    productId: oid, qty: z.number().positive(),
  })).min(1),
});
const bomsCrud = crudRouter({
  model: Bom, createSchema: bomCreate, updateSchema: bomCreate.partial(),
  viewPerm: "production.view", managePerm: "production.manage",
});
export const bomsRouter = Router();
bomsRouter.use(requireAuth, requireTenant);
bomsRouter.post("/", requirePermission("production.manage"), validate(bomCreate),
  asyncHandler(async (req, res) => {
    const all = [{ productId: req.body.finishedProductId }, ...req.body.items];
    const byId = await loadProducts(req.businessId, all);
    if (req.body.items.some((i) => i.productId === req.body.finishedProductId)) {
      throw badRequest("Finished product cannot be its own raw material");
    }
    const doc = await Bom.create({
      businessId: req.businessId, name: req.body.name,
      finishedProductId: req.body.finishedProductId, outputQty: req.body.outputQty,
      items: req.body.items.map((i) => ({
        productId: i.productId, qty: i.qty, name: byId.get(i.productId).name,
      })),
      createdBy: req.user._id,
    });
    res.status(201).json({ data: doc });
  }));
bomsRouter.use(bomsCrud);

// ---- Production orders ----
// Consume raw materials and add finished stock at one location.
// Costing: totalCost = sum(raw qty * raw costPrice); unitCost per finished unit.
export const productionRouter = Router();
productionRouter.use(requireAuth, requireTenant);

const orderSchema = z.object({
  bomId: oid,
  qty: z.number().positive(), // finished units to produce
  storeId: oid.nullable().optional(),
  warehouseId: oid.nullable().optional(),
});
productionRouter.post("/", requirePermission("production.manage"), validate(orderSchema),
  asyncHandler(async (req, res) => {
    const bom = await findScoped(Bom, req.businessId, req.body.bomId, "BOM");
    const { locationType, locationId } = await resolveStockLocation(
      req.businessId, { storeId: req.body.storeId, warehouseId: req.body.warehouseId }
    );
    const rawItems = bom.items.map((i) => ({
      productId: i.productId.toString(),
      qty: (i.qty * req.body.qty) / bom.outputQty,
    }));
    const byId = await loadProducts(req.businessId, [
      { productId: bom.finishedProductId.toString() }, ...rawItems,
    ]);
    const lines = rawItems.map((i) => {
      const product = byId.get(i.productId);
      return {
        productId: product._id, name: product.name, qty: i.qty,
        unitCost: product.costPrice, _trackStock: product.trackStock, _product: product,
      };
    });
    const totalCost = lines.reduce((s, l) => s + Math.round(l.qty * l.unitCost), 0);
    const unitCost = Math.round(totalCost / req.body.qty);

    // Consume raw stock (compensating rollback on insufficient stock).
    const done = [];
    try {
      for (const line of lines) {
        if (!line._trackStock) continue;
        await applyStockChange({
          businessId: req.businessId, productId: line.productId,
          locationType, locationId, delta: -line.qty, type: "production",
          reason: "raw material consumption", refType: "production",
          userId: req.user._id,
        });
        done.push(line);
      }
      const finished = byId.get(bom.finishedProductId.toString());
      if (finished.trackStock) {
        await applyStockChange({
          businessId: req.businessId, productId: finished._id,
          locationType, locationId, delta: req.body.qty, type: "production",
          reason: "finished goods", refType: "production", userId: req.user._id,
        });
      }
    } catch (e) {
      for (const line of done) {
        await applyStockChange({
          businessId: req.businessId, productId: line.productId,
          locationType, locationId, delta: line.qty, type: "adjustment",
          reason: "rollback: production aborted", userId: req.user._id,
        }).catch(() => {});
      }
      throw e;
    }

    const order = await ProductionOrder.create({
      businessId: req.businessId, bomId: bom._id,
      finishedProductId: bom.finishedProductId, qty: req.body.qty,
      items: lines.map(({ _trackStock, _product, ...rest }) => rest),
      totalCost, unitCost, createdBy: req.user._id,
    });
    for (const line of lines) {
      if (line._trackStock) await notifyLowStock(req.businessId, line._product).catch(() => {});
    }
    res.status(201).json({ data: order });
  }));

productionRouter.get("/", requirePermission("production.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  res.json(await paginate(
    ProductionOrder.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    ProductionOrder.countDocuments(filter), { page, limit }
  ));
}));

productionRouter.get("/:id", requirePermission("production.view"), asyncHandler(async (req, res) => {
  res.json({
    data: await findScoped(ProductionOrder, req.businessId, req.params.id, "Production order"),
  });
}));
