import { Product } from "../models/Product.js";
import { Warehouse } from "../models/Warehouse.js";
import { badRequest, notFound } from "../utils/errors.js";
import { applyStockChange, assertLocation } from "./inventory.routes.js";

// Resolve stock location: explicit store/warehouse, else default warehouse.
export async function resolveStockLocation(businessId, { storeId, warehouseId } = {}) {
  let locationType, locationId;
  if (storeId) { locationType = "store"; locationId = storeId; }
  else if (warehouseId) { locationType = "warehouse"; locationId = warehouseId; }
  else {
    const def = await Warehouse.findOne({ businessId, isDefault: true })
      || await Warehouse.findOne({ businessId });
    if (!def) throw badRequest("No warehouse configured for this business");
    locationType = "warehouse"; locationId = def._id;
  }
  await assertLocation(businessId, locationType, locationId);
  return { locationType, locationId };
}

export async function loadProducts(businessId, items) {
  const products = await Product.find({
    _id: { $in: items.map((i) => i.productId) }, businessId,
  });
  const byId = new Map(products.map((p) => [p._id.toString(), p]));
  for (const i of items) {
    if (!byId.get(i.productId)) {
      throw notFound(`Product ${i.productId} not found in this business`);
    }
  }
  return byId;
}

// Price line items (minor units). priceField: "salePrice" | "costPrice".
export function priceItems(items, byId, priceField) {
  let subtotal = 0, lineDiscounts = 0, taxTotal = 0;
  const lines = items.map((i) => {
    const product = byId.get(i.productId);
    const price = i.price ?? product[priceField];
    const gross = Math.round(i.qty * price);
    const discount = Math.min(i.discount || 0, gross);
    const taxable = gross - discount;
    const tax = Math.round((taxable * product.taxRateBps) / 10000);
    subtotal += gross;
    lineDiscounts += discount;
    taxTotal += tax;
    return {
      productId: product._id, name: product.name, qty: i.qty,
      unitType: product.sellByWeight ? "kg" : (product.unitType || "unit"), price,
      discount, taxRateBps: product.taxRateBps, tax, lineTotal: taxable + tax,
      _trackStock: product.trackStock, _product: product,
    };
  });
  return { lines, subtotal, lineDiscounts, taxTotal };
}

export const stripInternal = (lines) =>
  lines.map(({ _trackStock, _product, ...rest }) => rest);

// Apply stock changes for all tracked lines, compensating on failure
// (standalone MongoDB has no transactions; same approach as sales).
export async function applyStockLines({ businessId, lines, locationType, locationId, deltaSign, type, refType, userId }) {
  const done = [];
  try {
    for (const item of lines) {
      if (!item._trackStock) continue;
      await applyStockChange({
        businessId, productId: item.productId, locationType, locationId,
        delta: deltaSign * item.qty, type, refType, userId,
      });
      done.push(item);
    }
  } catch (e) {
    for (const item of done) {
      await applyStockChange({
        businessId, productId: item.productId, locationType, locationId,
        delta: -deltaSign * item.qty, type: "adjustment",
        reason: "rollback: operation aborted", userId,
      }).catch(() => {});
    }
    throw e;
  }
}

// Validate return quantities against original document minus prior returns.
// originalItems/returnDocs items: [{productId, qty, lineTotal, price, name}]
export function buildReturnLines(requested, originalItems, priorReturns) {
  const returnedQty = new Map();
  for (const r of priorReturns) {
    for (const i of r.items) {
      const k = i.productId.toString();
      returnedQty.set(k, (returnedQty.get(k) || 0) + i.qty);
    }
  }
  let total = 0;
  const lines = requested.map((req) => {
    const orig = originalItems.find((i) => i.productId.toString() === req.productId);
    if (!orig) throw badRequest(`Product ${req.productId} was not on the original document`);
    const already = returnedQty.get(req.productId) || 0;
    if (req.qty > orig.qty - already + 1e-9) {
      throw badRequest(
        `Return qty ${req.qty} exceeds remaining ${orig.qty - already} for ${orig.name || req.productId}`
      );
    }
    // Proportional share of the original line total (incl. discount/tax).
    const lineTotal = Math.round((orig.lineTotal * req.qty) / orig.qty);
    total += lineTotal;
    return {
      productId: orig.productId, name: orig.name, qty: req.qty,
      unitType: orig.unitType || "unit",
      price: orig.price, lineTotal,
    };
  });
  return { lines, total };
}

import mongoose from "mongoose";
import { StockLevel } from "../models/StockLevel.js";
import { Notification } from "../models/Notification.js";
import { Business } from "../models/Business.js";

// Tenant-scoped document lookup: other businesses' ids -> 404.
export async function findScoped(model, businessId, id, label = "Record") {
  if (!mongoose.isValidObjectId(id)) throw notFound(`${label} not found`);
  const doc = await model.findOne({ _id: id, businessId });
  if (!doc) throw notFound(`${label} not found`);
  return doc;
}

// Create a low-stock notification if total stock across locations is at or
// below the product/business threshold. Deduped while an unread one exists.
export async function notifyLowStock(businessId, product) {
  if (!product?.trackStock) return;
  const business = await Business.findById(businessId).select("lowStockThreshold");
  const threshold = product.lowStockThreshold ?? business?.lowStockThreshold ?? 5;
  const levels = await StockLevel.find({ businessId, productId: product._id });
  const total = levels.reduce((s, l) => s + l.quantity, 0);
  if (total > threshold) return;
  const existing = await Notification.findOne({
    businessId, type: "low_stock", refId: product._id, isRead: false,
  });
  if (existing) return;
  await Notification.create({
    businessId, type: "low_stock",
    title: `Low stock: ${product.name}`,
    message: `${product.name} has ${total} left (threshold ${threshold}).`,
    refType: "product", refId: product._id,
  });
}
