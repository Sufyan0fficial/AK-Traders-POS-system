import { Router } from "express";
import { z } from "zod";
import mongoose from "mongoose";
import { StockLevel } from "../models/StockLevel.js";
import { StockMovement } from "../models/StockMovement.js";
import { Product } from "../models/Product.js";
import { Store } from "../models/Store.js";
import { Warehouse } from "../models/Warehouse.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { qtyField, withQty } from "../utils/qty.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { badRequest, conflict, notFound } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";
import { StockTransfer } from "../models/StockTransfer.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
const adjustmentSchema = z.object({
  productId: oid,
  locationType: z.enum(["store", "warehouse"]),
  locationId: oid,
  quantityDelta: z.number().refine((n) => n !== 0, "quantityDelta cannot be 0"),
  reason: z.string().optional().default(""),
});

const router = Router();
router.use(requireAuth, requireTenant);

router.get("/", requirePermission("inventory.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.productId) filter.productId = req.query.productId;
  if (req.query.locationId) filter.locationId = req.query.locationId;
  res.json(await paginate(
    StockLevel.find(filter).populate("productId", "name sku barcode salePrice")
      .sort({ updatedAt: -1 }).skip(skip).limit(limit),
    StockLevel.countDocuments(filter),
    { page, limit }
  ));
}));

router.get("/movements", requirePermission("inventory.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.productId) filter.productId = req.query.productId;
  res.json(await paginate(
    StockMovement.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    StockMovement.countDocuments(filter),
    { page, limit }
  ));
}));

export async function assertLocation(businessId, locationType, locationId) {
  const Model = locationType === "store" ? Store : Warehouse;
  const loc = await Model.findOne({ _id: locationId, businessId });
  if (!loc) throw notFound(`${locationType} not found in this business`);
  return loc;
}

// Apply a stock change: update cached level + append movement ledger entry.
export async function applyStockChange({
  businessId, productId, locationType, locationId, delta, type, reason = "", refType = "", refId = null, userId,
}) {
  const level = await StockLevel.findOneAndUpdate(
    { businessId, productId, locationId },
    { $setOnInsert: { locationType }, $inc: { quantity: delta } },
    { upsert: true, new: true }
  );
  if (level.quantity < -1e-9) { // epsilon for decimal KG arithmetic
    // Roll back the increment; negative stock is not allowed.
    await StockLevel.updateOne({ _id: level._id }, { $inc: { quantity: -delta } });
    throw conflict("Insufficient stock");
  }
  await StockMovement.create({
    businessId, productId, locationType, locationId, type,
    quantityDelta: delta, reason, refType, refId, createdBy: userId,
  });
  return level;
}

router.post("/adjustments", requirePermission("inventory.adjust"), validate(adjustmentSchema),
  asyncHandler(async (req, res) => {
    const { productId, locationType, locationId, quantityDelta, reason } = req.body;
    const product = await Product.findOne({ _id: productId, businessId: req.businessId });
    if (!product) throw notFound("Product not found");
    await assertLocation(req.businessId, locationType, locationId);
    const level = await applyStockChange({
      businessId: req.businessId, productId, locationType, locationId,
      delta: quantityDelta, type: "adjustment", reason, userId: req.user._id,
    });
    res.status(201).json({ data: level });
  }));

const transferSchema = z.object({
  fromLocationType: z.enum(["store", "warehouse"]),
  fromLocationId: oid,
  toLocationType: z.enum(["store", "warehouse"]),
  toLocationId: oid,
  items: z.array(withQty(z.object({ productId: oid, ...qtyField }))).min(1),
  note: z.string().optional().default(""),
});

// Stock transfer between stores/warehouses: transferOut + transferIn
// movements, compensating rollback if any line fails (e.g. low stock).
router.post("/transfers", requirePermission("inventory.adjust"), validate(transferSchema),
  asyncHandler(async (req, res) => {
    const { fromLocationType, fromLocationId, toLocationType, toLocationId, items, note } = req.body;
    if (fromLocationId === toLocationId) throw badRequest("Source and destination must differ");
    await assertLocation(req.businessId, fromLocationType, fromLocationId);
    await assertLocation(req.businessId, toLocationType, toLocationId);

    const products = await Product.find({
      _id: { $in: items.map((i) => i.productId) }, businessId: req.businessId,
    });
    const byId = new Map(products.map((p) => [p._id.toString(), p]));
    const lines = items.map((i) => {
      const product = byId.get(i.productId);
      if (!product) throw notFound(`Product ${i.productId} not found in this business`);
      return { productId: product._id, name: product.name, qty: i.qty, unitType: product.sellByWeight ? "kg" : (product.unitType || "unit"), _trackStock: product.trackStock };
    });

    const moved = [];
    try {
      for (const line of lines) {
        if (!line._trackStock) continue;
        await applyStockChange({
          businessId: req.businessId, productId: line.productId,
          locationType: fromLocationType, locationId: fromLocationId,
          delta: -line.qty, type: "transferOut", refType: "transfer", userId: req.user._id,
        });
        moved.push(line);
        await applyStockChange({
          businessId: req.businessId, productId: line.productId,
          locationType: toLocationType, locationId: toLocationId,
          delta: line.qty, type: "transferIn", refType: "transfer", userId: req.user._id,
        });
      }
    } catch (e) {
      for (const line of moved) {
        await applyStockChange({
          businessId: req.businessId, productId: line.productId,
          locationType: toLocationType, locationId: toLocationId,
          delta: -line.qty, type: "adjustment", reason: "rollback: transfer aborted", userId: req.user._id,
        }).catch(() => {});
        await applyStockChange({
          businessId: req.businessId, productId: line.productId,
          locationType: fromLocationType, locationId: fromLocationId,
          delta: line.qty, type: "adjustment", reason: "rollback: transfer aborted", userId: req.user._id,
        }).catch(() => {});
      }
      throw e;
    }

    const transfer = await StockTransfer.create({
      businessId: req.businessId, fromLocationType, fromLocationId,
      toLocationType, toLocationId,
      items: lines.map(({ _trackStock, ...rest }) => rest),
      note, createdBy: req.user._id,
    });
    res.status(201).json({ data: transfer });
  }));

router.get("/transfers", requirePermission("inventory.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  res.json(await paginate(
    StockTransfer.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    StockTransfer.countDocuments(filter),
    { page, limit }
  ));
}));

router.get("/transfers/:id", requirePermission("inventory.view"), asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw notFound("Transfer not found");
  const transfer = await StockTransfer.findOne({ _id: req.params.id, businessId: req.businessId });
  if (!transfer) throw notFound("Transfer not found");
  res.json({ data: transfer });
}));

export default router;
