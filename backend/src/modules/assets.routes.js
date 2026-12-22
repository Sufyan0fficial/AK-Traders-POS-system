import { Router } from "express";
import { z } from "zod";
import { Asset } from "../models/Asset.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { badRequest } from "../utils/errors.js";
import { crudRouter } from "./crud.js";
import { findScoped } from "./helpers.js";

const money = z.number().int().min(0);
const assetCreate = z.object({
  name: z.string().min(1),
  category: z.string().optional().default(""),
  purchaseCost: money.optional().default(0),
  salvageValue: money.optional().default(0),
  usefulLifeMonths: z.number().int().min(1),
  purchaseDate: z.string().datetime().optional(),
  status: z.enum(["active", "disposed"]).optional().default("active"),
  note: z.string().optional().default(""),
});
const assetsCrud = crudRouter({
  model: Asset, createSchema: assetCreate,
  updateSchema: assetCreate.partial(),
  viewPerm: "assets.manage", managePerm: "assets.manage",
  searchFields: ["name", "category"],
});

export const assetsRouter = Router();
assetsRouter.use(requireAuth, requireTenant, requirePermission("assets.manage"));
assetsRouter.post("/", validate(assetCreate), asyncHandler(async (req, res) => {
  if (req.body.salvageValue > req.body.purchaseCost) {
    throw badRequest("salvageValue cannot exceed purchaseCost");
  }
  const doc = await Asset.create({
    businessId: req.businessId, ...req.body, createdBy: req.user._id,
  });
  res.status(201).json({ data: doc });
}));

// Straight-line depreciation as of ?asOf=<ISO date> (default now).
export function depreciation(asset, asOf = new Date()) {
  const depreciable = Math.max(0, asset.purchaseCost - asset.salvageValue);
  const monthly = Math.floor(depreciable / asset.usefulLifeMonths);
  const start = new Date(asset.purchaseDate);
  let monthsElapsed = (asOf.getFullYear() - start.getFullYear()) * 12
    + (asOf.getMonth() - start.getMonth());
  if (asOf.getDate() < start.getDate()) monthsElapsed -= 1;
  monthsElapsed = Math.min(Math.max(monthsElapsed, 0), asset.usefulLifeMonths);
  const accumulated = Math.min(depreciable, monthly * monthsElapsed
    + (monthsElapsed === asset.usefulLifeMonths
      ? depreciable - monthly * asset.usefulLifeMonths : 0));
  return {
    method: "straight-line",
    purchaseCost: asset.purchaseCost,
    salvageValue: asset.salvageValue,
    usefulLifeMonths: asset.usefulLifeMonths,
    monthlyDepreciation: monthly,
    monthsElapsed,
    accumulatedDepreciation: accumulated,
    bookValue: asset.purchaseCost - accumulated,
    asOf: asOf.toISOString(),
  };
}

assetsRouter.get("/:id/depreciation", asyncHandler(async (req, res) => {
  const asset = await findScoped(Asset, req.businessId, req.params.id, "Asset");
  const asOf = req.query.asOf ? new Date(req.query.asOf) : new Date();
  if (Number.isNaN(asOf.getTime())) throw badRequest("Invalid asOf date");
  res.json({ data: { asset, depreciation: depreciation(asset, asOf) } });
}));
assetsRouter.use(assetsCrud);
