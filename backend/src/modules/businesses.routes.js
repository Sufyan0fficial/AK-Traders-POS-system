import { Router } from "express";
import { z } from "zod";
import { Business } from "../models/Business.js";
import { BusinessMembership } from "../models/BusinessMembership.js";
import { Store } from "../models/Store.js";
import { Warehouse } from "../models/Warehouse.js";
import { User } from "../models/User.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireBusinessMember } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { badRequest, conflict, forbidden, notFound } from "../utils/errors.js";
import { ROLES, permissionsForRole, PERMISSIONS } from "../utils/permissions.js";

const router = Router();
router.use(requireAuth);

const createSchema = z.object({
  name: z.string().min(1),
  type: z.string().optional().default(""),
  currency: z.string().length(3).optional().default("USD"),
  timezone: z.string().optional().default("UTC"),
});
const updateSchema = createSchema.partial().extend({
  logoUrl: z.string().optional(),
  taxSettings: z.record(z.any()).optional(),
  settings: z.record(z.any()).optional(),
});
const memberSchema = z.object({
  email: z.string().email(),
  role: z.enum(ROLES),
  permissions: z.array(z.enum(PERMISSIONS)).optional(),
});
const memberUpdateSchema = z.object({
  role: z.enum(ROLES).optional(),
  permissions: z.array(z.enum(PERMISSIONS)).optional(),
  status: z.enum(["active", "disabled"]).optional(),
});

router.post("/", validate(createSchema), asyncHandler(async (req, res) => {
  const business = await Business.create({ ...req.body, ownerId: req.user._id });
  const membership = await BusinessMembership.create({
    businessId: business._id, userId: req.user._id,
    role: "owner", permissions: permissionsForRole("owner"),
  });
  // Default store + warehouse so POS/inventory work immediately.
  const store = await Store.create({ businessId: business._id, name: "Main Store", createdBy: req.user._id });
  const warehouse = await Warehouse.create({
    businessId: business._id, name: "Main Warehouse", isDefault: true, createdBy: req.user._id,
  });
  res.status(201).json({ business, membership, store, warehouse });
}));

router.get("/", asyncHandler(async (req, res) => {
  const memberships = await BusinessMembership.find({ userId: req.user._id, status: "active" });
  const businesses = await Business.find({ _id: { $in: memberships.map((m) => m.businessId) } });
  const byId = new Map(memberships.map((m) => [m.businessId.toString(), m]));
  res.json({
    data: businesses.map((b) => ({
      ...b.toObject(),
      role: byId.get(b._id.toString())?.role,
      permissions: byId.get(b._id.toString())?.permissions,
    })),
  });
}));

router.get("/:id", requireBusinessMember, asyncHandler(async (req, res) => {
  const business = await Business.findById(req.businessId);
  if (!business) throw notFound("Business not found");
  res.json({ business, membership: req.membership });
}));

router.patch("/:id", requireBusinessMember, requirePermission("business.manage"),
  validate(updateSchema), asyncHandler(async (req, res) => {
    const business = await Business.findByIdAndUpdate(req.businessId, req.body, { new: true });
    res.json({ business });
  }));

router.get("/:id/members", requireBusinessMember, asyncHandler(async (req, res) => {
  const members = await BusinessMembership.find({ businessId: req.businessId })
    .populate("userId", "name email phone");
  res.json({ data: members });
}));

router.post("/:id/members", requireBusinessMember, requirePermission("members.manage"),
  validate(memberSchema), asyncHandler(async (req, res) => {
    const user = await User.findOne({ email: req.body.email.toLowerCase() });
    if (!user) throw notFound("No registered user with that email");
    if (await BusinessMembership.exists({ businessId: req.businessId, userId: user._id })) {
      throw conflict("User is already a member of this business");
    }
    const membership = await BusinessMembership.create({
      businessId: req.businessId, userId: user._id, role: req.body.role,
      permissions: req.body.permissions ?? permissionsForRole(req.body.role),
    });
    res.status(201).json({ membership });
  }));

async function ownerCount(businessId) {
  return BusinessMembership.countDocuments({ businessId, role: "owner", status: "active" });
}

router.patch("/:id/members/:userId", requireBusinessMember, requirePermission("members.manage"),
  validate(memberUpdateSchema), asyncHandler(async (req, res) => {
    const target = await BusinessMembership.findOne({
      businessId: req.businessId, userId: req.params.userId,
    });
    if (!target) throw notFound("Membership not found");
    const demotingOwner = target.role === "owner" &&
      ((req.body.role && req.body.role !== "owner") || req.body.status === "disabled");
    if (demotingOwner && (await ownerCount(req.businessId)) <= 1) {
      throw badRequest("Cannot demote or disable the last owner");
    }
    if (req.body.role) {
      target.role = req.body.role;
      if (!req.body.permissions) target.permissions = permissionsForRole(req.body.role);
    }
    if (req.body.permissions) target.permissions = req.body.permissions;
    if (req.body.status) target.status = req.body.status;
    await target.save();
    res.json({ membership: target });
  }));

router.delete("/:id/members/:userId", requireBusinessMember, requirePermission("members.manage"),
  asyncHandler(async (req, res) => {
    const target = await BusinessMembership.findOne({
      businessId: req.businessId, userId: req.params.userId,
    });
    if (!target) throw notFound("Membership not found");
    if (target.role === "owner" && (await ownerCount(req.businessId)) <= 1) {
      throw badRequest("Cannot remove the last owner");
    }
    if (target.userId.toString() === req.user._id.toString()) {
      throw forbidden("You cannot remove yourself");
    }
    await target.deleteOne();
    res.json({ ok: true });
  }));

export default router;
