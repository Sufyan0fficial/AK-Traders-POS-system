import { Router } from "express";
import { z } from "zod";
import { Loan } from "../models/Loan.js";
import { LoanRepayment } from "../models/LoanRepayment.js";
import { Investor } from "../models/Investor.js";
import { InvestorEntry } from "../models/InvestorEntry.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { badRequest, conflict } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";
import { crudRouter } from "./crud.js";
import { findScoped } from "./helpers.js";

const oid = z.string().regex(/^[a-f\d]{24}$/i, "Invalid id");
const money = z.number().int().min(0);

// ---- Loans (accounting.manage: owner/admin) ----
const loanCreate = z.object({
  lenderName: z.string().min(1),
  principal: z.number().int().positive(),
  interestRateBps: z.number().int().min(0).optional().default(0),
  startDate: z.string().datetime().optional(),
  dueDate: z.string().datetime().nullable().optional(),
  note: z.string().optional().default(""),
});
const loansCrud = crudRouter({
  model: Loan, createSchema: loanCreate,
  updateSchema: loanCreate.partial().omit({ principal: true }),
  viewPerm: "accounting.manage", managePerm: "accounting.manage",
  searchFields: ["lenderName"],
});
// Balance starts at principal; wrap create so crud factory can't skip it.
export const loansRouter = Router();
loansRouter.use(requireAuth, requireTenant, requirePermission("accounting.manage"));
loansRouter.post("/", validate(loanCreate), asyncHandler(async (req, res) => {
  const doc = await Loan.create({
    businessId: req.businessId, ...req.body,
    balance: req.body.principal, createdBy: req.user._id,
  });
  res.status(201).json({ data: doc });
}));

const repaymentSchema = z.object({
  amount: z.number().int().positive(),
  date: z.string().datetime().optional(),
  note: z.string().optional().default(""),
});
loansRouter.post("/:id/repayments", validate(repaymentSchema), asyncHandler(async (req, res) => {
  const loan = await findScoped(Loan, req.businessId, req.params.id, "Loan");
  if (loan.status === "closed") throw conflict("Loan is already closed");
  if (req.body.amount > loan.balance) {
    throw badRequest(`Repayment exceeds outstanding balance ${loan.balance}`);
  }
  const repayment = await LoanRepayment.create({
    businessId: req.businessId, loanId: loan._id, ...req.body,
    date: req.body.date || new Date(), createdBy: req.user._id,
  });
  loan.balance -= req.body.amount;
  if (loan.balance === 0) loan.status = "closed";
  await loan.save();
  res.status(201).json({ data: repayment, loan });
}));

loansRouter.get("/:id/repayments", asyncHandler(async (req, res) => {
  const loan = await findScoped(Loan, req.businessId, req.params.id, "Loan");
  const data = await LoanRepayment.find({
    businessId: req.businessId, loanId: loan._id,
  }).sort({ date: -1, createdAt: -1 });
  res.json({ data, loan });
}));
loansRouter.use(loansCrud); // GET list/detail, PATCH, DELETE

// ---- Investors ----
const investorCreate = z.object({
  name: z.string().min(1),
  phone: z.string().optional().default(""),
  email: z.string().optional().default(""),
  investmentAmount: money.optional().default(0),
  sharePercentBps: z.number().int().min(0).max(10000).optional().default(0),
  status: z.enum(["active", "inactive"]).optional().default("active"),
});
const investorsCrud = crudRouter({
  model: Investor, createSchema: investorCreate,
  updateSchema: investorCreate.partial().omit({ investmentAmount: true }),
  viewPerm: "accounting.manage", managePerm: "accounting.manage",
});
export const investorsRouter = Router();
investorsRouter.use(requireAuth, requireTenant, requirePermission("accounting.manage"));
investorsRouter.post("/", validate(investorCreate), asyncHandler(async (req, res) => {
  const doc = await Investor.create({
    businessId: req.businessId, ...req.body,
    balance: req.body.investmentAmount, createdBy: req.user._id,
  });
  if (req.body.investmentAmount > 0) {
    await InvestorEntry.create({
      businessId: req.businessId, investorId: doc._id, type: "investment",
      amount: req.body.investmentAmount, createdBy: req.user._id,
    });
  }
  res.status(201).json({ data: doc });
}));

const entrySchema = z.object({
  type: z.enum(["investment", "profit", "loss", "withdrawal"]),
  amount: z.number().int().positive(),
  date: z.string().datetime().optional(),
  note: z.string().optional().default(""),
});
// Profit-share / capital movements. investment+profit increase balance,
// loss+withdrawal decrease it (never below zero).
investorsRouter.post("/:id/entries", validate(entrySchema), asyncHandler(async (req, res) => {
  const investor = await findScoped(Investor, req.businessId, req.params.id, "Investor");
  const sign = ["investment", "profit"].includes(req.body.type) ? 1 : -1;
  if (sign < 0 && req.body.amount > investor.balance) {
    throw badRequest(`Amount exceeds investor balance ${investor.balance}`);
  }
  const entry = await InvestorEntry.create({
    businessId: req.businessId, investorId: investor._id, ...req.body,
    date: req.body.date || new Date(), createdBy: req.user._id,
  });
  investor.balance += sign * req.body.amount;
  if (req.body.type === "investment") investor.investmentAmount += req.body.amount;
  await investor.save();
  res.status(201).json({ data: entry, investor });
}));

investorsRouter.get("/:id/entries", asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const investor = await findScoped(Investor, req.businessId, req.params.id, "Investor");
  const filter = { businessId: req.businessId, investorId: investor._id };
  const result = await paginate(
    InvestorEntry.find(filter).sort({ date: -1, createdAt: -1 }).skip(skip).limit(limit),
    InvestorEntry.countDocuments(filter), { page, limit }
  );
  res.json({ ...result, investor });
}));
investorsRouter.use(investorsCrud);
