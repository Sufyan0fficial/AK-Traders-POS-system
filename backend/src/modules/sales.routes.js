import { Router } from "express";
import { z } from "zod";
import mongoose from "mongoose";
import { Sale } from "../models/Sale.js";
import { Product } from "../models/Product.js";
import { Customer } from "../models/Customer.js";
import { Payment } from "../models/Payment.js";
import { Business } from "../models/Business.js";
import { Warehouse } from "../models/Warehouse.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { badRequest, notFound } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";
import { applyStockChange, assertLocation } from "./inventory.routes.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
const createSchema = z.object({
  customerId: oid.nullable().optional(),
  storeId: oid.nullable().optional(),
  warehouseId: oid.nullable().optional(),
  items: z.array(z.object({
    productId: oid,
    qty: z.number().positive(),
    price: z.number().int().min(0).optional(),      // minor units; defaults to product.salePrice
    discount: z.number().int().min(0).optional().default(0),
  })).min(1),
  discount: z.number().int().min(0).optional().default(0), // order-level, minor units
  paid: z.number().int().min(0).optional().default(0),
  paymentMethod: z.string().optional().default("cash"),
});

const router = Router();
router.use(requireAuth, requireTenant);

router.post("/", requirePermission("sales.create"), validate(createSchema),
  asyncHandler(async (req, res) => {
    const { customerId, storeId, warehouseId, items, discount: orderDiscount, paid, paymentMethod } = req.body;

    if (customerId) {
      const customer = await Customer.findOne({ _id: customerId, businessId: req.businessId });
      if (!customer) throw notFound("Customer not found");
    }

    // Resolve stock location: explicit store/warehouse, else default warehouse.
    let locationType, locationId;
    if (storeId) { locationType = "store"; locationId = storeId; }
    else if (warehouseId) { locationType = "warehouse"; locationId = warehouseId; }
    else {
      const def = await Warehouse.findOne({ businessId: req.businessId, isDefault: true })
        || await Warehouse.findOne({ businessId: req.businessId });
      if (!def) throw badRequest("No warehouse configured for this business");
      locationType = "warehouse"; locationId = def._id;
    }
    await assertLocation(req.businessId, locationType, locationId);

    const products = await Product.find({
      _id: { $in: items.map((i) => i.productId) }, businessId: req.businessId,
    });
    const byId = new Map(products.map((p) => [p._id.toString(), p]));

    let subtotal = 0, lineDiscounts = 0, taxTotal = 0;
    const saleItems = items.map((i) => {
      const product = byId.get(i.productId);
      if (!product) throw notFound(`Product ${i.productId} not found in this business`);
      const price = i.price ?? product.salePrice;
      const gross = Math.round(i.qty * price);
      const discount = Math.min(i.discount || 0, gross);
      const taxable = gross - discount;
      const tax = Math.round((taxable * product.taxRateBps) / 10000);
      subtotal += gross;
      lineDiscounts += discount;
      taxTotal += tax;
      return {
        productId: product._id, name: product.name, qty: i.qty, price,
        discount, taxRateBps: product.taxRateBps, tax, lineTotal: taxable + tax,
        _trackStock: product.trackStock,
      };
    });

    const total = subtotal - lineDiscounts - orderDiscount + taxTotal;
    if (total < 0) throw badRequest("Discount exceeds sale total");
    const paidApplied = Math.min(paid, total);
    const due = total - paidApplied;
    if (due > 0 && !customerId) throw badRequest("A customer is required for a due (credit) sale");

    // Decrement stock first; insufficient stock aborts before the sale is saved.
    const decremented = [];
    try {
      for (const item of saleItems) {
        if (!item._trackStock) continue;
        await applyStockChange({
          businessId: req.businessId, productId: item.productId,
          locationType, locationId, delta: -item.qty, type: "sale",
          refType: "sale", userId: req.user._id,
        });
        decremented.push(item);
      }
    } catch (e) {
      // Compensate any items already decremented.
      for (const item of decremented) {
        await applyStockChange({
          businessId: req.businessId, productId: item.productId,
          locationType, locationId, delta: item.qty, type: "adjustment",
          reason: "rollback: sale aborted", userId: req.user._id,
        }).catch(() => {});
      }
      throw e;
    }

    const business = await Business.findByIdAndUpdate(
      req.businessId, { $inc: { invoiceSeq: 1 } }, { new: true }
    );
    const invoiceNo = `INV-${String(business.invoiceSeq).padStart(6, "0")}`;

    const sale = await Sale.create({
      businessId: req.businessId,
      storeId: locationType === "store" ? locationId : (storeId || null),
      warehouseId: locationType === "warehouse" ? locationId : (warehouseId || null),
      invoiceNo, customerId: customerId || null,
      items: saleItems.map(({ _trackStock, ...rest }) => rest),
      subtotal, discount: lineDiscounts + orderDiscount, tax: taxTotal,
      total, paid: paidApplied, due, paymentMethod,
      status: due === 0 ? "completed" : paidApplied > 0 ? "partial" : "due",
      cashierId: req.user._id, createdBy: req.user._id,
    });

    // Record POS-time payment so the customer ledger credits it exactly once.
    if (customerId && paidApplied > 0) {
      await Payment.create({
        businessId: req.businessId, partyType: "customer", partyId: customerId,
        amount: paidApplied, method: paymentMethod,
        refType: "sale-pos", refId: sale._id, createdBy: req.user._id,
      });
    }

    res.status(201).json({ data: sale, change: Math.max(0, paid - total) });
  }));

router.get("/", requirePermission("sales.view"), asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.customerId) filter.customerId = req.query.customerId;
  if (req.query.status) filter.status = req.query.status;
  res.json(await paginate(
    Sale.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    Sale.countDocuments(filter),
    { page, limit }
  ));
}));

router.get("/:id", requirePermission("sales.view"), asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw notFound("Sale not found");
  const sale = await Sale.findOne({ _id: req.params.id, businessId: req.businessId });
  if (!sale) throw notFound("Sale not found");
  res.json({ data: sale });
}));

export default router;
