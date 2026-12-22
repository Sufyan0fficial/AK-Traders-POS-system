import { Router } from "express";
import { z } from "zod";
import { Employee } from "../models/Employee.js";
import { Attendance } from "../models/Attendance.js";
import { LeaveRequest } from "../models/LeaveRequest.js";
import { Payroll } from "../models/Payroll.js";
import { Account } from "../models/Account.js";
import { Transaction } from "../models/Transaction.js";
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
const money = z.number().int().min(0); // minor units
const day = z.string().regex(/^\d{4}-\d{2}-\d{2}$/, "date must be YYYY-MM-DD");

// ---- Employees (CRUD via generic tenant-scoped router) ----
const employeeCreate = z.object({
  name: z.string().min(1),
  email: z.string().optional().default(""),
  phone: z.string().optional().default(""),
  designation: z.string().optional().default(""),
  department: z.string().optional().default(""),
  baseSalary: money.optional().default(0),
  joiningDate: z.string().datetime().optional(),
  status: z.enum(["active", "inactive"]).optional().default("active"),
  userId: oid.nullable().optional(),
});
export const employeesRouter = crudRouter({
  model: Employee, createSchema: employeeCreate,
  updateSchema: employeeCreate.partial(),
  viewPerm: "hrm.manage", managePerm: "hrm.manage",
  searchFields: ["name", "email", "designation", "department"],
});

// ---- Attendance ----
export const attendanceRouter = Router();
attendanceRouter.use(requireAuth, requireTenant, requirePermission("hrm.manage"));

const checkInSchema = z.object({
  employeeId: oid,
  date: day.optional(), // defaults to today (UTC)
  checkIn: z.string().datetime().optional(),
  status: z.enum(["present", "absent", "leave", "half-day"]).optional().default("present"),
  note: z.string().optional().default(""),
});
attendanceRouter.post("/check-in", validate(checkInSchema), asyncHandler(async (req, res) => {
  await findScoped(Employee, req.businessId, req.body.employeeId, "Employee");
  const date = req.body.date || new Date().toISOString().slice(0, 10);
  const existing = await Attendance.findOne({
    businessId: req.businessId, employeeId: req.body.employeeId, date,
  });
  if (existing) throw conflict("Attendance already recorded for this employee on this date");
  const doc = await Attendance.create({
    businessId: req.businessId, employeeId: req.body.employeeId, date,
    checkIn: req.body.checkIn || new Date(), status: req.body.status,
    note: req.body.note, createdBy: req.user._id,
  });
  res.status(201).json({ data: doc });
}));

const checkOutSchema = z.object({
  employeeId: oid,
  date: day.optional(),
  checkOut: z.string().datetime().optional(),
});
attendanceRouter.post("/check-out", validate(checkOutSchema), asyncHandler(async (req, res) => {
  const date = req.body.date || new Date().toISOString().slice(0, 10);
  const doc = await Attendance.findOne({
    businessId: req.businessId, employeeId: req.body.employeeId, date,
  });
  if (!doc) throw badRequest("No check-in found for this employee on this date");
  if (doc.checkOut) throw conflict("Already checked out");
  doc.checkOut = req.body.checkOut || new Date();
  await doc.save();
  res.json({ data: doc });
}));

attendanceRouter.get("/", asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.date) filter.date = req.query.date;
  if (req.query.employeeId) filter.employeeId = req.query.employeeId;
  res.json(await paginate(
    Attendance.find(filter).populate("employeeId", "name designation")
      .sort({ date: -1, createdAt: -1 }).skip(skip).limit(limit),
    Attendance.countDocuments(filter), { page, limit }
  ));
}));

// ---- Leave requests ----
export const leavesRouter = Router();
leavesRouter.use(requireAuth, requireTenant, requirePermission("hrm.manage"));

const leaveSchema = z.object({
  employeeId: oid,
  fromDate: z.string().datetime(),
  toDate: z.string().datetime(),
  type: z.string().optional().default("casual"),
  reason: z.string().optional().default(""),
});
leavesRouter.post("/", validate(leaveSchema), asyncHandler(async (req, res) => {
  await findScoped(Employee, req.businessId, req.body.employeeId, "Employee");
  if (new Date(req.body.toDate) < new Date(req.body.fromDate)) {
    throw badRequest("toDate must be on or after fromDate");
  }
  const doc = await LeaveRequest.create({
    businessId: req.businessId, ...req.body, createdBy: req.user._id,
  });
  res.status(201).json({ data: doc });
}));

leavesRouter.get("/", asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.status) filter.status = req.query.status;
  if (req.query.employeeId) filter.employeeId = req.query.employeeId;
  res.json(await paginate(
    LeaveRequest.find(filter).populate("employeeId", "name")
      .sort({ createdAt: -1 }).skip(skip).limit(limit),
    LeaveRequest.countDocuments(filter), { page, limit }
  ));
}));

for (const [path, status] of [["approve", "approved"], ["reject", "rejected"]]) {
  leavesRouter.post(`/:id/${path}`, asyncHandler(async (req, res) => {
    const doc = await findScoped(LeaveRequest, req.businessId, req.params.id, "Leave request");
    if (doc.status !== "pending") throw conflict(`Leave request already ${doc.status}`);
    doc.status = status;
    doc.reviewedBy = req.user._id;
    await doc.save();
    res.json({ data: doc });
  }));
}

// ---- Payroll ----
export const payrollsRouter = Router();
payrollsRouter.use(requireAuth, requireTenant, requirePermission("hrm.manage"));

const generateSchema = z.object({
  periodStart: z.string().datetime(),
  periodEnd: z.string().datetime(),
  employeeIds: z.array(oid).optional(), // default: all active employees
});
// Generate draft payslips for a period from each employee's base salary.
// Existing payslips for the same employee+period are skipped, not duplicated.
payrollsRouter.post("/generate", validate(generateSchema), asyncHandler(async (req, res) => {
  const { periodStart, periodEnd, employeeIds } = req.body;
  if (new Date(periodEnd) < new Date(periodStart)) {
    throw badRequest("periodEnd must be on or after periodStart");
  }
  const filter = { businessId: req.businessId, status: "active" };
  if (employeeIds?.length) filter._id = { $in: employeeIds };
  const employees = await Employee.find(filter);
  const created = [], skipped = [];
  for (const emp of employees) {
    const exists = await Payroll.findOne({
      businessId: req.businessId, employeeId: emp._id, periodStart, periodEnd,
    });
    if (exists) { skipped.push(emp._id); continue; }
    created.push(await Payroll.create({
      businessId: req.businessId, employeeId: emp._id, periodStart, periodEnd,
      gross: emp.baseSalary, net: emp.baseSalary, createdBy: req.user._id,
    }));
  }
  res.status(201).json({ data: created, skippedEmployeeIds: skipped });
}));

payrollsRouter.get("/", asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.status) filter.status = req.query.status;
  if (req.query.employeeId) filter.employeeId = req.query.employeeId;
  res.json(await paginate(
    Payroll.find(filter).populate("employeeId", "name designation")
      .sort({ periodStart: -1, createdAt: -1 }).skip(skip).limit(limit),
    Payroll.countDocuments(filter), { page, limit }
  ));
}));

payrollsRouter.get("/:id", asyncHandler(async (req, res) => {
  const doc = await findScoped(Payroll, req.businessId, req.params.id, "Payroll");
  await doc.populate("employeeId", "name designation department");
  res.json({ data: doc }); // payslip data
}));

const payrollUpdateSchema = z.object({
  gross: money.optional(), allowances: money.optional(),
  deductions: money.optional(), advance: money.optional(),
});
payrollsRouter.patch("/:id", validate(payrollUpdateSchema), asyncHandler(async (req, res) => {
  const doc = await findScoped(Payroll, req.businessId, req.params.id, "Payroll");
  if (doc.status === "paid") throw conflict("Paid payroll cannot be edited");
  Object.assign(doc, req.body);
  doc.net = doc.gross + doc.allowances - doc.deductions - doc.advance;
  await doc.save();
  res.json({ data: doc });
}));

const paySchema = z.object({ accountId: oid.nullable().optional() });
// Mark paid; if an account is given, record a salary expense transaction
// and debit that account (same balance rules as accounting module).
payrollsRouter.post("/:id/pay", validate(paySchema), asyncHandler(async (req, res) => {
  const doc = await findScoped(Payroll, req.businessId, req.params.id, "Payroll");
  if (doc.status === "paid") throw conflict("Payroll already paid");
  let transaction = null;
  if (req.body.accountId) {
    const account = await findScoped(Account, req.businessId, req.body.accountId, "Account");
    if (doc.net > 0 && account.balance < doc.net) {
      throw conflict("Insufficient account balance");
    }
    if (doc.net > 0) {
      transaction = await Transaction.create({
        businessId: req.businessId, accountId: account._id, type: "expense",
        category: "salary", amount: doc.net, date: new Date(),
        note: `Payroll ${doc._id}`, refType: "payroll", refId: doc._id,
        createdBy: req.user._id,
      });
      await Account.updateOne({ _id: account._id }, { $inc: { balance: -doc.net } });
      doc.accountId = account._id;
      doc.transactionId = transaction._id;
    }
  }
  doc.status = "paid";
  doc.paidAt = new Date();
  await doc.save();
  res.json({ data: doc, transaction });
}));
