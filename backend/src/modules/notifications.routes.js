import { Router } from "express";
import { z } from "zod";
import { Notification } from "../models/Notification.js";
import { Business } from "../models/Business.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { notFound } from "../utils/errors.js";
import { pageParams, paginate } from "../utils/pagination.js";
import { findScoped } from "./helpers.js";

// ---- In-app notifications ----
export const notificationsRouter = Router();
notificationsRouter.use(requireAuth, requireTenant, requirePermission("notifications.view"));

notificationsRouter.get("/", asyncHandler(async (req, res) => {
  const { page, limit, skip } = pageParams(req);
  const filter = { businessId: req.businessId };
  if (req.query.unread === "true") filter.isRead = false;
  if (req.query.type) filter.type = req.query.type;
  const [result, unreadCount] = await Promise.all([
    paginate(
      Notification.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
      Notification.countDocuments(filter), { page, limit }
    ),
    Notification.countDocuments({ businessId: req.businessId, isRead: false }),
  ]);
  res.json({ ...result, unreadCount });
}));

notificationsRouter.get("/unread-count", asyncHandler(async (req, res) => {
  const unreadCount = await Notification.countDocuments({
    businessId: req.businessId, isRead: false,
  });
  res.json({ data: { unreadCount } });
}));

notificationsRouter.post("/read-all", asyncHandler(async (req, res) => {
  const r = await Notification.updateMany(
    { businessId: req.businessId, isRead: false }, { $set: { isRead: true } }
  );
  res.json({ data: { markedRead: r.modifiedCount } });
}));

notificationsRouter.patch("/:id/read", asyncHandler(async (req, res) => {
  const doc = await findScoped(Notification, req.businessId, req.params.id, "Notification");
  doc.isRead = true;
  await doc.save();
  res.json({ data: doc });
}));

// ---- Business settings ----
// Tax, currency, invoice prefix/template, low-stock threshold.
// Read: any member. Write: business.manage (owner by default).
export const settingsRouter = Router();
settingsRouter.use(requireAuth, requireTenant);

function settingsView(b) {
  return {
    businessId: b._id, name: b.name, type: b.type, currency: b.currency,
    timezone: b.timezone, logoUrl: b.logoUrl, taxSettings: b.taxSettings || {},
    invoicePrefix: b.invoicePrefix || "INV-",
    invoiceTemplate: b.invoiceTemplate || {},
    lowStockThreshold: b.lowStockThreshold ?? 5,
    settings: b.settings || {},
  };
}

settingsRouter.get("/", asyncHandler(async (req, res) => {
  const business = await Business.findById(req.businessId);
  if (!business) throw notFound("Business not found");
  res.json({ data: settingsView(business) });
}));

const settingsSchema = z.object({
  name: z.string().min(1).optional(),
  type: z.string().optional(),
  currency: z.string().length(3).optional(),
  timezone: z.string().optional(),
  logoUrl: z.string().optional(),
  taxSettings: z.record(z.any()).optional(),
  invoicePrefix: z.string().min(1).max(12).optional(),
  invoiceTemplate: z.record(z.any()).optional(),
  lowStockThreshold: z.number().min(0).optional(),
  settings: z.record(z.any()).optional(),
});
settingsRouter.patch("/", requirePermission("business.manage"), validate(settingsSchema),
  asyncHandler(async (req, res) => {
    const business = await Business.findByIdAndUpdate(
      req.businessId, req.body, { new: true }
    );
    if (!business) throw notFound("Business not found");
    res.json({ data: settingsView(business) });
  }));
