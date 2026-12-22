import { Router } from "express";
import { z } from "zod";
import mongoose from "mongoose";
import { Customer } from "../models/Customer.js";
import { Supplier } from "../models/Supplier.js";
import { Sale } from "../models/Sale.js";
import { Payment } from "../models/Payment.js";
import { crudRouter } from "./crud.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { notFound } from "../utils/errors.js";

const createSchema = z.object({
  name: z.string().min(1),
  phone: z.string().optional().default(""),
  email: z.string().email().optional().or(z.literal("")).default(""),
  address: z.string().optional().default(""),
  openingBalance: z.number().int().optional().default(0),
  creditLimit: z.number().int().min(0).optional().default(0),
});
const updateSchema = createSchema.partial().extend({ isActive: z.boolean().optional() });

function partyRouter(Model, partyType, viewPerm, managePerm) {
  const router = Router();
  // Ledger route must be registered before crudRouter's /:id handling is
  // fine either way (different path shape), but keep it first for clarity.
  router.get("/:id/ledger", requireAuth, requireTenant, requirePermission(viewPerm),
    asyncHandler(async (req, res) => {
      if (!mongoose.isValidObjectId(req.params.id)) throw notFound();
      const party = await Model.findOne({ _id: req.params.id, businessId: req.businessId });
      if (!party) throw notFound();
      const entries = [];
      if (party.openingBalance) {
        entries.push({ type: "opening", debit: party.openingBalance, credit: 0, at: party.createdAt });
      }
      if (partyType === "customer") {
        const sales = await Sale.find({ businessId: req.businessId, customerId: party._id })
          .sort({ createdAt: 1 });
        for (const s of sales) {
          entries.push({ type: "sale", refId: s._id, invoiceNo: s.invoiceNo, debit: s.total, credit: 0, at: s.createdAt });
        }
      }
      const payments = await Payment.find({
        businessId: req.businessId, partyType, partyId: party._id,
      }).sort({ createdAt: 1 });
      for (const p of payments) {
        entries.push({ type: "payment", refId: p._id, debit: 0, credit: p.amount, method: p.method, at: p.createdAt });
      }
      entries.sort((a, b) => new Date(a.at) - new Date(b.at));
      let balance = 0;
      for (const e of entries) { balance += e.debit - e.credit; e.balance = balance; }
      res.json({ party, entries, balance });
    }));
  router.use(crudRouter({ model: Model, createSchema, updateSchema, viewPerm, managePerm, searchFields: ["name", "phone"] }));
  return router;
}

export const customersRouter = partyRouter(Customer, "customer", "customers.view", "customers.manage");
export const suppliersRouter = partyRouter(Supplier, "supplier", "suppliers.view", "suppliers.manage");
