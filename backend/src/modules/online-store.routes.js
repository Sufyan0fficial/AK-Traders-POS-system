import { Router } from "express";
import { z } from "zod";
import { Business } from "../models/Business.js";
import { Product } from "../models/Product.js";
import { StockLevel } from "../models/StockLevel.js";
import { OnlineOrder } from "../models/OnlineOrder.js";
import { Customer } from "../models/Customer.js";
import { Notification } from "../models/Notification.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { qtyField, withQty } from "../utils/qty.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { badRequest, conflict, notFound } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";
import { findScoped, loadProducts, priceItems, stripInternal } from "./helpers.js";
import { createSaleRecord } from "./sales.routes.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
const slugSchema = z.string().regex(
  /^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$/,
  "Slug must be lowercase letters, numbers and hyphens"
);

// ---------- Merchant: store settings ----------
export const onlineStoreRouter = Router();
onlineStoreRouter.use(requireAuth, requireTenant);

function storeView(b) {
  const s = b.onlineStore || {};
  return {
    enabled: !!s.enabled, slug: s.slug || "",
    name: s.name || b.name, description: s.description || "",
    currency: b.currency,
    publicPath: s.slug ? `/api/v1/public/store/${s.slug}` : null,
  };
}

onlineStoreRouter.get("/", requirePermission("onlineOrders.view"),
  asyncHandler(async (req, res) => {
    const business = await Business.findById(req.businessId);
    if (!business) throw notFound("Business not found");
    res.json({ data: storeView(business) });
  }));

const storeSettingsSchema = z.object({
  enabled: z.boolean().optional(),
  slug: slugSchema.optional(),
  name: z.string().min(1).max(120).optional(),
  description: z.string().max(1000).optional(),
});
onlineStoreRouter.patch("/", requirePermission("onlineStore.manage"),
  validate(storeSettingsSchema),
  asyncHandler(async (req, res) => {
    const business = await Business.findById(req.businessId);
    if (!business) throw notFound("Business not found");
    const next = { ...(business.onlineStore?.toObject?.() || business.onlineStore || {}), ...req.body };
    if (next.enabled && !next.slug) {
      throw badRequest("Set a store slug before enabling the online store");
    }
    if (next.slug) {
      const taken = await Business.findOne({
        "onlineStore.slug": next.slug, _id: { $ne: business._id },
      }).select("_id");
      if (taken) throw conflict(`Store slug "${next.slug}" is already taken`);
    }
    business.onlineStore = next;
    await business.save();
    res.json({ data: storeView(business) });
  }));

// ---------- Public storefront (no auth) ----------
export const publicStoreRouter = Router();

async function enabledStore(slug) {
  const business = await Business.findOne({ "onlineStore.slug": slug });
  // Disabled or unknown store: 404 either way (no existence leak).
  if (!business || !business.onlineStore?.enabled) throw notFound("Store not found");
  return business;
}

publicStoreRouter.get("/store/:slug", asyncHandler(async (req, res) => {
  const business = await enabledStore(req.params.slug);
  res.json({ data: {
    name: business.onlineStore.name || business.name,
    description: business.onlineStore.description || "",
    currency: business.currency,
    logoUrl: business.logoUrl || "",
  } });
}));

// Public catalog: sale price only — costPrice is never exposed.
publicStoreRouter.get("/store/:slug/products", asyncHandler(async (req, res) => {
  const business = await enabledStore(req.params.slug);
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: business._id, isActive: true };
  if (req.query.q) filter.name = { $regex: String(req.query.q), $options: "i" };
  if (req.query.categoryId) filter.categoryId = req.query.categoryId;
  const [products, total] = await Promise.all([
    Product.find(filter).sort({ name: 1 }).skip(skip).limit(limit)
      .select("name sku barcode categoryId brandId unitId salePrice taxRateBps imageUrl trackStock sellByWeight unitType"),
    Product.countDocuments(filter),
  ]);
  const levels = await StockLevel.aggregate([
    { $match: { businessId: business._id, productId: { $in: products.map((p) => p._id) } } },
    { $group: { _id: "$productId", quantity: { $sum: "$quantity" } } },
  ]);
  const stockOf = new Map(levels.map((l) => [l._id.toString(), l.quantity]));
  res.json({
    data: products.map((p) => ({
      _id: p._id, name: p.name, sku: p.sku, barcode: p.barcode,
      categoryId: p.categoryId, brandId: p.brandId, unitId: p.unitId,
      price: p.salePrice, taxRateBps: p.taxRateBps, imageUrl: p.imageUrl,
      sellByWeight: !!p.sellByWeight, unitType: p.unitType || "unit",
      inStock: !p.trackStock || (stockOf.get(p._id.toString()) || 0) > 0,
      stockQuantity: p.trackStock ? (stockOf.get(p._id.toString()) || 0) : null,
    })),
    meta: { page, limit, total },
  });
}));

const publicOrderSchema = z.object({
  customerName: z.string().min(1).max(120),
  customerPhone: z.string().min(3).max(30),
  customerAddress: z.string().min(1).max(500),
  customerEmail: z.string().email().optional().or(z.literal("")),
  note: z.string().max(500).optional().default(""),
  items: z.array(withQty(z.object({
    productId: oid, ...qtyField,
  }))).min(1).max(100),
});

// Prices and tax are computed server-side from the catalog; the client
// cannot set prices. Stock is checked now, decremented on confirmation.
publicStoreRouter.post("/store/:slug/orders", validate(publicOrderSchema),
  asyncHandler(async (req, res) => {
    const business = await enabledStore(req.params.slug);
    const byId = await loadProducts(business._id, req.body.items);
    for (const i of req.body.items) {
      const product = byId.get(i.productId);
      if (!product.isActive) throw badRequest(`"${product.name}" is not available`);
      if (product.trackStock) {
        const levels = await StockLevel.find({
          businessId: business._id, productId: product._id,
        });
        const available = levels.reduce((s, l) => s + l.quantity, 0);
        if (i.qty > available) {
          throw conflict(`Only ${available} of "${product.name}" in stock`);
        }
      }
    }
    const { lines, subtotal, taxTotal } = priceItems(req.body.items, byId, "salePrice");
    const updated = await Business.findByIdAndUpdate(
      business._id, { $inc: { onlineOrderSeq: 1 } }, { new: true }
    );
    const order = await OnlineOrder.create({
      businessId: business._id,
      orderNo: `ON-${String(updated.onlineOrderSeq).padStart(6, "0")}`,
      customerName: req.body.customerName,
      customerPhone: req.body.customerPhone,
      customerAddress: req.body.customerAddress,
      customerEmail: req.body.customerEmail || "",
      note: req.body.note || "",
      items: stripInternal(lines),
      subtotal, tax: taxTotal, total: subtotal + taxTotal,
      status: "pending",
    });
    await Notification.create({
      businessId: business._id, type: "online_order",
      title: `New online order ${order.orderNo}`,
      message: `${order.customerName} ordered ${order.items.length} item(s), total ${order.total} minor units.`,
      refType: "onlineOrder", refId: order._id,
    }).catch(() => {});
    res.status(201).json({ data: {
      _id: order._id, orderNo: order.orderNo, status: order.status,
      items: order.items, subtotal: order.subtotal,
      tax: order.tax, total: order.total, currency: business.currency,
      createdAt: order.createdAt,
    } });
  }));

// ---------- Merchant: online orders ----------
export const onlineOrdersRouter = Router();
onlineOrdersRouter.use(requireAuth, requireTenant);

onlineOrdersRouter.get("/", requirePermission("onlineOrders.view"),
  asyncHandler(async (req, res) => {
    const { page, limit, skip } = pageParams(req);
    const filter = { businessId: req.businessId };
    if (req.query.status) filter.status = req.query.status;
    res.json(await paginate(
      OnlineOrder.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
      OnlineOrder.countDocuments(filter), { page, limit }
    ));
  }));

onlineOrdersRouter.get("/:id", requirePermission("onlineOrders.view"),
  asyncHandler(async (req, res) => {
    const order = await findScoped(OnlineOrder, req.businessId, req.params.id, "Online order");
    res.json({ data: order });
  }));

const TRANSITIONS = {
  pending: ["confirmed", "cancelled"],
  confirmed: ["shipped"],
  shipped: ["delivered"],
  delivered: [],
  cancelled: [],
};
const patchOrderSchema = z.object({
  status: z.enum(["pending", "confirmed", "shipped", "delivered", "cancelled"]),
});

// Confirming converts the order to a Sale (stock decrement + invoice).
// The buyer becomes/reuses a Customer matched by phone; amount is due
// (cash on delivery) until collected via payments.
onlineOrdersRouter.patch("/:id", requirePermission("onlineOrders.manage"),
  validate(patchOrderSchema),
  asyncHandler(async (req, res) => {
    const order = await findScoped(OnlineOrder, req.businessId, req.params.id, "Online order");
    const next = req.body.status;
    if (next === order.status) return res.json({ data: order });
    if (!TRANSITIONS[order.status].includes(next)) {
      throw conflict(`Cannot move order from "${order.status}" to "${next}"`);
    }
    if (next === "confirmed") {
      let customer = await Customer.findOne({
        businessId: req.businessId, phone: order.customerPhone,
      });
      if (!customer) {
        customer = await Customer.create({
          businessId: req.businessId, name: order.customerName,
          phone: order.customerPhone, email: order.customerEmail,
          address: order.customerAddress, createdBy: req.user._id,
        });
      }
      const { sale } = await createSaleRecord({
        businessId: req.businessId, userId: req.user._id,
        customerId: customer._id,
        items: order.items.map((i) => ({
          productId: i.productId.toString(), qty: i.qty, price: i.price, discount: 0,
        })),
        discount: 0, paid: 0, paymentMethod: "cod",
      });
      order.saleId = sale._id;
      order.customerId = customer._id;
    }
    order.status = next;
    await order.save();
    res.json({ data: order });
  }));
