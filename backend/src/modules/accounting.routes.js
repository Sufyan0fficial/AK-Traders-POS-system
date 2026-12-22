import { Router } from "express";
import { z } from "zod";
import mongoose from "mongoose";
import { Account } from "../models/Account.js";
import { Transaction } from "../models/Transaction.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { badRequest, conflict, notFound } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
const accountCreateSchema = z.object({
  name: z.string().min(1),
  type: z.enum(["cash", "bank"]).optional().default("cash"),
  bankName: z.string().optional().default(""),
  accountNumber: z.string().optional().default(""),
  openingBalance: z.number().int().optional().default(0), // minor units
});
const accountUpdateSchema = z.object({
  name: z.string().min(1).optional(),
  bankName: z.string().optional(),
  accountNumber: z.string().optional(),
  isActive: z.boolean().optional(),
});
const transactionSchema = z.object({
  accountId: oid,
  counterAccountId: oid.nullable().optional(),
  type: z.enum(["income", "expense", "transfer"]),
  category: z.string().optional().default(""),
  amount: z.number().int().positive(), // minor units
  date: z.string().datetime().optional(),
  note: z.string().optional().default(""),
});

// All accounting endpoints require accounting.manage (owner/admin by default).
export const accountsRouter = Router();
accountsRouter.use(requireAuth, requireTenant, requirePermission("accounting.manage"));

async function findAccount(businessId, id) {
  if (!mongoose.isValidObjectId(id)) throw notFound("Account not found");
  const account = await Account.findOne({ _id: id, businessId });
  if (!account) throw notFound("Account not found");
  return account;
}

accountsRouter.post("/", validate(accountCreateSchema), asyncHandler(async (req, res) => {
  const account = await Account.create({
    businessId: req.businessId, ...req.body,
    balance: req.body.openingBalance, createdBy: req.user._id,
  });
  res.status(201).json({ data: account });
}));

accountsRouter.get("/", asyncHandler(async (req, res) => {
  const data = await Account.find({ businessId: req.businessId }).sort({ createdAt: 1 });
  const totalBalance = data.filter((a) => a.isActive).reduce((s, a) => s + a.balance, 0);
  res.json({ data, totalBalance });
}));

accountsRouter.get("/:id", asyncHandler(async (req, res) => {
  res.json({ data: await findAccount(req.businessId, req.params.id) });
}));

accountsRouter.patch("/:id", validate(accountUpdateSchema), asyncHandler(async (req, res) => {
  const account = await findAccount(req.businessId, req.params.id);
  Object.assign(account, req.body);
  await account.save();
  res.json({ data: account });
}));

accountsRouter.delete("/:id", asyncHandler(async (req, res) => {
  const account = await findAccount(req.businessId, req.params.id);
  const used = await Transaction.countDocuments({
    businessId: req.businessId,
    $or: [{ accountId: account._id }, { counterAccountId: account._id }],
  });
  if (used > 0) throw conflict("Account has transactions; deactivate it instead");
  await account.deleteOne();
  res.json({ data: { deleted: true } });
}));

export const transactionsRouter = Router();
transactionsRouter.use(requireAuth, requireTenant, requirePermission("accounting.manage"));

// Balance effect of a transaction on its account(s).
function effects(tx) {
  if (tx.type === "income") return [[tx.accountId, tx.amount]];
  if (tx.type === "expense") return [[tx.accountId, -tx.amount]];
  return [[tx.accountId, -tx.amount], [tx.counterAccountId, tx.amount]]; // transfer
}

async function applyEffects(businessId, tx, sign) {
  for (const [accountId, delta] of effects(tx)) {
    await Account.updateOne(
      { _id: accountId, businessId }, { $inc: { balance: sign * delta } }
    );
  }
}

transactionsRouter.post("/", validate(transactionSchema), asyncHandler(async (req, res) => {
  const { accountId, counterAccountId, type, amount } = req.body;
  const account = await findAccount(req.businessId, accountId);
  let counter = null;
  if (type === "transfer") {
    if (!counterAccountId) throw badRequest("counterAccountId is required for a transfer");
    if (counterAccountId === accountId) throw badRequest("Cannot transfer to the same account");
    counter = await findAccount(req.businessId, counterAccountId);
  }
  if ((type === "expense" || type === "transfer") && account.balance < amount) {
    throw conflict("Insufficient account balance");
  }

  const tx = await Transaction.create({
    businessId: req.businessId, ...req.body,
    counterAccountId: type === "transfer" ? counterAccountId : null,
    date: req.body.date || new Date(),
    createdBy: req.user._id,
  });
  await applyEffects(req.businessId, tx, 1);

  const [freshAccount, freshCounter] = await Promise.all([
    Account.findById(account._id),
    counter ? Account.findById(counter._id) : null,
  ]);
  res.status(201).json({ data: tx, account: freshAccount, counterAccount: freshCounter });
}));

transactionsRouter.get("/", asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.accountId) filter.accountId = req.query.accountId;
  if (req.query.type) filter.type = req.query.type;
  if (req.query.from || req.query.to) {
    filter.date = {};
    if (req.query.from) filter.date.$gte = new Date(req.query.from);
    if (req.query.to) filter.date.$lte = new Date(req.query.to);
  }
  res.json(await paginate(
    Transaction.find(filter).sort({ date: -1, createdAt: -1 }).skip(skip).limit(limit),
    Transaction.countDocuments(filter),
    { page, limit }
  ));
}));

transactionsRouter.delete("/:id", asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw notFound("Transaction not found");
  const tx = await Transaction.findOne({ _id: req.params.id, businessId: req.businessId });
  if (!tx) throw notFound("Transaction not found");
  await applyEffects(req.businessId, tx, -1); // reverse balance effect
  await tx.deleteOne();
  res.json({ data: { deleted: true } });
}));
