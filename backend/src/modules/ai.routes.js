import { Router } from "express";
import { z } from "zod";
import mongoose from "mongoose";
import { Business } from "../models/Business.js";
import { Sale } from "../models/Sale.js";
import { SaleReturn } from "../models/SaleReturn.js";
import { Product } from "../models/Product.js";
import { StockLevel } from "../models/StockLevel.js";
import { Transaction } from "../models/Transaction.js";
import { env } from "../config/env.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";

// AI assistant: rule-based natural-language answers over this business's
// data — no external LLM key required. If AI_PROVIDER + AI_API_KEY are set
// in env, answerWithLlm() is the plug-in point for a provider call; until a
// provider is wired it returns null and rule-based answers are used.
async function answerWithLlm(_question, _context) {
  if (!env.aiProvider || !env.aiApiKey) return null;
  // TODO(provider): call env.aiProvider (model env.aiModel) with the
  // question + a data summary, return { answer, data }. Intentionally not
  // faked: without a real integration we fall through to rule-based.
  return null;
}

const fmt = (minor, currency) =>
  `${currency} ${(minor / 100).toLocaleString(undefined, {
    minimumFractionDigits: 2, maximumFractionDigits: 2,
  })}`;

async function stockTotals(businessId) {
  const levels = await StockLevel.aggregate([
    { $match: { businessId: new mongoose.Types.ObjectId(businessId) } },
    { $group: { _id: "$productId", quantity: { $sum: "$quantity" } } },
  ]);
  return new Map(levels.map((l) => [l._id.toString(), l.quantity]));
}

const SUPPORTED = [
  "What are today's sales?",
  "Which products are low in stock?",
  "How much total due is outstanding?",
  "What are my top products?",
  "What is my profit this month?",
  "How much stock of <product name> is left?",
];

async function ruleBasedAnswer(businessId, question) {
  const q = question.toLowerCase();
  const business = await Business.findById(businessId).select("currency lowStockThreshold");
  const currency = business?.currency || "USD";
  const oid = new mongoose.Types.ObjectId(businessId);
  const now = new Date();

  // Stock of a named product
  const stockOfMatch =
    q.match(/stock of (.+?)(?:\?|$)/) ||
    q.match(/how (?:many|much) (.+?) (?:are |is )?(?:left|in stock)/) ||
    q.match(/how many (.+?) do (?:i|we) have/);
  if (stockOfMatch && !/low/.test(q)) {
    const term = stockOfMatch[1].trim().replace(/\?$/, "")
      .replace(/\s+(?:is|are)\s+(?:left|in stock)$/, "").trim();
    const products = await Product.find({
      businessId, isActive: true,
      name: { $regex: term.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), $options: "i" },
    }).limit(10);
    if (!products.length) {
      return { intent: "stock_of_product",
        answer: `I couldn't find a product matching "${term}".`,
        data: { term, products: [] } };
    }
    const totals = await stockTotals(businessId);
    const rows = products.map((p) => ({
      productId: p._id, name: p.name,
      quantity: p.trackStock ? (totals.get(p._id.toString()) || 0) : null,
    }));
    const answer = rows.map((r) =>
      r.quantity === null
        ? `${r.name} is not stock-tracked.`
        : `You have ${r.quantity} × ${r.name} in stock.`
    ).join(" ");
    return { intent: "stock_of_product", answer, data: { products: rows } };
  }

  if (/low (?:in )?stock|running low|out of stock|reorder/.test(q)) {
    const threshold = business?.lowStockThreshold ?? 5;
    const [products, totals] = await Promise.all([
      Product.find({ businessId, isActive: true, trackStock: true }),
      stockTotals(businessId),
    ]);
    const rows = products
      .map((p) => ({
        productId: p._id, name: p.name,
        quantity: totals.get(p._id.toString()) || 0,
        threshold: p.lowStockThreshold ?? threshold,
      }))
      .filter((r) => r.quantity <= r.threshold)
      .sort((a, b) => a.quantity - b.quantity);
    return { intent: "low_stock",
      answer: rows.length
        ? `${rows.length} product(s) are low in stock: ` +
          rows.slice(0, 5).map((r) => `${r.name} (${r.quantity} left)`).join(", ") +
          (rows.length > 5 ? ", and more." : ".")
        : "No products are low in stock right now.",
      data: { threshold, products: rows } };
  }

  if (/due|outstanding|receivable|owe/.test(q)) {
    const agg = await Sale.aggregate([
      { $match: { businessId: oid, due: { $gt: 0 } } },
      { $group: { _id: null, total: { $sum: "$due" }, count: { $sum: 1 } } },
    ]);
    const totalDue = agg[0]?.total || 0;
    const count = agg[0]?.count || 0;
    return { intent: "total_due",
      answer: totalDue
        ? `Customers owe you ${fmt(totalDue, currency)} across ${count} unpaid invoice(s).`
        : "No customer dues are outstanding.",
      data: { totalDue, dueInvoices: count, currency } };
  }

  if (/top|best.?sell|popular/.test(q)) {
    const from = new Date(now.getTime() - 30 * 24 * 60 * 60 * 1000);
    const rows = await Sale.aggregate([
      { $match: { businessId: oid, createdAt: { $gte: from } } },
      { $unwind: "$items" },
      { $group: {
        _id: "$items.productId", name: { $first: "$items.name" },
        qtySold: { $sum: "$items.qty" }, revenue: { $sum: "$items.lineTotal" },
      } },
      { $sort: { qtySold: -1 } }, { $limit: 5 },
    ]);
    return { intent: "top_products",
      answer: rows.length
        ? "Top products (last 30 days): " +
          rows.map((r) => `${r.name} (${r.qtySold} sold, ${fmt(r.revenue, currency)})`).join(", ") + "."
        : "No sales in the last 30 days yet.",
      data: { periodDays: 30, products: rows, currency } };
  }

  if (/profit/.test(q)) {
    const from = new Date(now.getFullYear(), now.getMonth(), 1);
    const [sales, returns, expenseAgg, incomeAgg] = await Promise.all([
      Sale.find({ businessId, createdAt: { $gte: from } }),
      SaleReturn.find({ businessId, createdAt: { $gte: from } }),
      Transaction.aggregate([
        { $match: { businessId: oid, type: "expense", date: { $gte: from } } },
        { $group: { _id: null, total: { $sum: "$amount" } } },
      ]),
      Transaction.aggregate([
        { $match: { businessId: oid, type: "income", date: { $gte: from } } },
        { $group: { _id: null, total: { $sum: "$amount" } } },
      ]),
    ]);
    const ids = [...new Set([...sales, ...returns]
      .flatMap((d) => d.items.map((i) => i.productId.toString())))];
    const products = await Product.find({ _id: { $in: ids }, businessId });
    const costOf = new Map(products.map((p) => [p._id.toString(), p.costPrice]));
    let revenue = 0, cogs = 0;
    for (const s of sales) {
      revenue += s.total - s.tax;
      for (const i of s.items) cogs += Math.round(i.qty * (costOf.get(i.productId.toString()) || 0));
    }
    for (const r of returns) {
      revenue -= r.total;
      for (const i of r.items) cogs -= Math.round(i.qty * (costOf.get(i.productId.toString()) || 0));
    }
    const expenses = expenseAgg[0]?.total || 0;
    const otherIncome = incomeAgg[0]?.total || 0;
    const netProfit = revenue - cogs - expenses + otherIncome;
    return { intent: "profit_this_month",
      answer: `This month so far: revenue ${fmt(revenue, currency)}, ` +
        `cost of goods ${fmt(cogs, currency)}, expenses ${fmt(expenses, currency)}, ` +
        `net profit ${fmt(netProfit, currency)}.`,
      data: { revenue, cogs, expenses, otherIncome, netProfit, currency } };
  }

  if (/sale|revenue|earned|income today|today/.test(q)) {
    const start = new Date(now); start.setHours(0, 0, 0, 0);
    const agg = await Sale.aggregate([
      { $match: { businessId: oid, createdAt: { $gte: start } } },
      { $group: {
        _id: null, total: { $sum: "$total" }, count: { $sum: 1 },
        paid: { $sum: "$paid" }, due: { $sum: "$due" },
      } },
    ]);
    const total = agg[0]?.total || 0, count = agg[0]?.count || 0;
    return { intent: "today_sales",
      answer: count
        ? `Today's sales are ${fmt(total, currency)} from ${count} invoice(s) ` +
          `(${fmt(agg[0].paid, currency)} collected, ${fmt(agg[0].due, currency)} due).`
        : "No sales recorded today yet.",
      data: { total, count, paid: agg[0]?.paid || 0, due: agg[0]?.due || 0, currency } };
  }

  return { intent: "unknown",
    answer: "I can answer questions like: " + SUPPORTED.join(" "),
    data: { supportedQuestions: SUPPORTED } };
}

const router = Router();
router.use(requireAuth, requireTenant);

router.post("/query", requirePermission("ai.query"),
  validate(z.object({ question: z.string().min(1).max(500) })),
  asyncHandler(async (req, res) => {
    const llm = await answerWithLlm(req.body.question, { businessId: req.businessId });
    const result = llm || await ruleBasedAnswer(req.businessId, req.body.question);
    res.json({ data: {
      question: req.body.question,
      answer: result.answer, data: result.data,
      intent: result.intent || "llm",
      provider: llm ? env.aiProvider : "rule-based",
    } });
  }));

export default router;
