import { Router } from "express";
import mongoose from "mongoose";
import { Sale } from "../models/Sale.js";
import { Product } from "../models/Product.js";
import { Customer } from "../models/Customer.js";
import { StockLevel } from "../models/StockLevel.js";
import { SaleReturn } from "../models/SaleReturn.js";
import { Purchase } from "../models/Purchase.js";
import { Supplier } from "../models/Supplier.js";
import { Transaction } from "../models/Transaction.js";
import { badRequest } from "../utils/errors.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";

const router = Router();
router.use(requireAuth, requireTenant);

router.get("/dashboard", requirePermission("reports.view"), asyncHandler(async (req, res) => {
  const businessId = req.businessId;
  const startOfDay = new Date(); startOfDay.setHours(0, 0, 0, 0);
  const [todayAgg, dueAgg, productCount, customerCount, lowStock] = await Promise.all([
    Sale.aggregate([
      { $match: { businessId: new mongoose.Types.ObjectId(businessId), createdAt: { $gte: startOfDay } } },
      { $group: { _id: null, total: { $sum: "$total" }, count: { $sum: 1 } } },
    ]),
    Sale.aggregate([
      { $match: { businessId: new mongoose.Types.ObjectId(businessId), due: { $gt: 0 } } },
      { $group: { _id: null, total: { $sum: "$due" }, count: { $sum: 1 } } },
    ]),
    Product.countDocuments({ businessId, isActive: true }),
    Customer.countDocuments({ businessId, isActive: true }),
    StockLevel.countDocuments({ businessId, quantity: { $lte: 5 } }),
  ]);
  res.json({
    data: {
      todaySalesTotal: todayAgg[0]?.total || 0,
      todaySalesCount: todayAgg[0]?.count || 0,
      totalDue: dueAgg[0]?.total || 0,
      dueSalesCount: dueAgg[0]?.count || 0,
      productCount, customerCount, lowStockCount: lowStock,
    },
  });
}));

// ?from=YYYY-MM-DD&to=YYYY-MM-DD (inclusive). Defaults: last 30 days.
function dateRange(req) {
  const to = req.query.to ? new Date(req.query.to) : new Date();
  const from = req.query.from
    ? new Date(req.query.from)
    : new Date(to.getTime() - 30 * 24 * 60 * 60 * 1000);
  if (isNaN(from) || isNaN(to)) throw badRequest("Invalid from/to date");
  if (req.query.to) to.setHours(23, 59, 59, 999);
  return { from, to };
}
const oidOf = (req) => new mongoose.Types.ObjectId(req.businessId);

router.get("/sales", requirePermission("reports.view"), asyncHandler(async (req, res) => {
  const { from, to } = dateRange(req);
  const match = { businessId: oidOf(req), createdAt: { $gte: from, $lte: to } };
  const [byDay, returnsAgg] = await Promise.all([
    Sale.aggregate([
      { $match: match },
      { $group: {
        _id: { $dateToString: { format: "%Y-%m-%d", date: "$createdAt" } },
        salesCount: { $sum: 1 }, total: { $sum: "$total" },
        tax: { $sum: "$tax" }, discount: { $sum: "$discount" },
        paid: { $sum: "$paid" }, due: { $sum: "$due" },
      } },
      { $sort: { _id: 1 } },
    ]),
    SaleReturn.aggregate([
      { $match: match },
      { $group: { _id: null, total: { $sum: "$total" }, count: { $sum: 1 } } },
    ]),
  ]);
  const summary = byDay.reduce((acc, d) => ({
    salesCount: acc.salesCount + d.salesCount, total: acc.total + d.total,
    tax: acc.tax + d.tax, discount: acc.discount + d.discount,
    paid: acc.paid + d.paid, due: acc.due + d.due,
  }), { salesCount: 0, total: 0, tax: 0, discount: 0, paid: 0, due: 0 });
  const returnsTotal = returnsAgg[0]?.total || 0;
  res.json({ data: {
    from, to, byDay, summary,
    returnsTotal, returnsCount: returnsAgg[0]?.count || 0,
    netSales: summary.total - returnsTotal,
  } });
}));

// Profit: revenue (ex-tax, net of discounts) - COGS at current product
// costPrice - expenses in period. Returns reverse revenue and COGS.
router.get("/profit", requirePermission("reports.view"), asyncHandler(async (req, res) => {
  const { from, to } = dateRange(req);
  const [sales, returns, expenseAgg, incomeAgg] = await Promise.all([
    Sale.find({ businessId: req.businessId, createdAt: { $gte: from, $lte: to } }),
    SaleReturn.find({ businessId: req.businessId, createdAt: { $gte: from, $lte: to } }),
    Transaction.aggregate([
      { $match: { businessId: oidOf(req), type: "expense", date: { $gte: from, $lte: to } } },
      { $group: { _id: null, total: { $sum: "$amount" } } },
    ]),
    Transaction.aggregate([
      { $match: { businessId: oidOf(req), type: "income", date: { $gte: from, $lte: to } } },
      { $group: { _id: null, total: { $sum: "$amount" } } },
    ]),
  ]);
  const productIds = [...new Set(
    [...sales, ...returns].flatMap((d) => d.items.map((i) => i.productId.toString()))
  )];
  const products = await Product.find({ _id: { $in: productIds }, businessId: req.businessId });
  const costOf = new Map(products.map((p) => [p._id.toString(), p.costPrice]));

  let revenue = 0, cogs = 0;
  for (const sale of sales) {
    revenue += sale.total - sale.tax;
    for (const i of sale.items) cogs += Math.round(i.qty * (costOf.get(i.productId.toString()) || 0));
  }
  for (const ret of returns) {
    revenue -= ret.total;
    for (const i of ret.items) cogs -= Math.round(i.qty * (costOf.get(i.productId.toString()) || 0));
  }
  const expenses = expenseAgg[0]?.total || 0;
  const otherIncome = incomeAgg[0]?.total || 0;
  const grossProfit = revenue - cogs;
  res.json({ data: {
    from, to, revenue, cogs, grossProfit, expenses, otherIncome,
    netProfit: grossProfit - expenses + otherIncome,
    salesCount: sales.length, returnsCount: returns.length,
  } });
}));

router.get("/stock", requirePermission("reports.view"), asyncHandler(async (req, res) => {
  const lowThreshold = Number(req.query.lowThreshold ?? 5);
  const levels = await StockLevel.find({ businessId: req.businessId })
    .populate("productId", "name sku barcode costPrice salePrice trackStock");
  const rows = levels
    .filter((l) => l.productId)
    .map((l) => ({
      productId: l.productId._id, name: l.productId.name,
      sku: l.productId.sku, barcode: l.productId.barcode,
      locationType: l.locationType, locationId: l.locationId,
      quantity: l.quantity,
      costPrice: l.productId.costPrice, salePrice: l.productId.salePrice,
      valueAtCost: Math.round(l.quantity * l.productId.costPrice),
      valueAtSale: Math.round(l.quantity * l.productId.salePrice),
      lowStock: l.quantity <= lowThreshold,
    }))
    .sort((a, b) => a.quantity - b.quantity);
  res.json({ data: {
    rows,
    totalValueAtCost: rows.reduce((s, r) => s + r.valueAtCost, 0),
    totalValueAtSale: rows.reduce((s, r) => s + r.valueAtSale, 0),
    lowStockCount: rows.filter((r) => r.lowStock).length,
  } });
}));

// Outstanding dues: customers (from sales) and suppliers (from purchases).
router.get("/due", requirePermission("reports.view"), asyncHandler(async (req, res) => {
  const [customerDues, supplierDues] = await Promise.all([
    Sale.aggregate([
      { $match: { businessId: oidOf(req), due: { $gt: 0 }, customerId: { $ne: null } } },
      { $group: { _id: "$customerId", due: { $sum: "$due" }, invoices: { $sum: 1 } } },
      { $sort: { due: -1 } },
    ]),
    Purchase.aggregate([
      { $match: { businessId: oidOf(req), due: { $gt: 0 }, supplierId: { $ne: null } } },
      { $group: { _id: "$supplierId", due: { $sum: "$due" }, invoices: { $sum: 1 } } },
      { $sort: { due: -1 } },
    ]),
  ]);
  const [customers, suppliers] = await Promise.all([
    Customer.find({ _id: { $in: customerDues.map((d) => d._id) }, businessId: req.businessId }),
    Supplier.find({ _id: { $in: supplierDues.map((d) => d._id) }, businessId: req.businessId }),
  ]);
  const cName = new Map(customers.map((c) => [c._id.toString(), c.name]));
  const sName = new Map(suppliers.map((s) => [s._id.toString(), s.name]));
  const customerRows = customerDues.map((d) => ({
    customerId: d._id, name: cName.get(d._id.toString()) || "", due: d.due, invoices: d.invoices,
  }));
  const supplierRows = supplierDues.map((d) => ({
    supplierId: d._id, name: sName.get(d._id.toString()) || "", due: d.due, invoices: d.invoices,
  }));
  res.json({ data: {
    customers: customerRows, suppliers: supplierRows,
    totalCustomerDue: customerRows.reduce((s, r) => s + r.due, 0),
    totalSupplierDue: supplierRows.reduce((s, r) => s + r.due, 0),
  } });
}));

export default router;
