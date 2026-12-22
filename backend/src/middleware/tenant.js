import mongoose from "mongoose";
import { BusinessMembership } from "../models/BusinessMembership.js";
import { badRequest, forbidden } from "../utils/errors.js";

// Resolve tenant from X-Business-Id header and verify active membership.
// Must run after requireAuth. Attaches req.businessId + req.membership.
export async function requireTenant(req, _res, next) {
  try {
    const businessId = req.headers["x-business-id"];
    if (!businessId) throw badRequest("X-Business-Id header is required");
    if (!mongoose.isValidObjectId(businessId)) throw badRequest("Invalid business id");
    const membership = await BusinessMembership.findOne({
      businessId, userId: req.user._id, status: "active",
    });
    if (!membership) throw forbidden("You are not a member of this business");
    req.businessId = businessId;
    req.membership = membership;
    next();
  } catch (e) { next(e); }
}

// Variant for /businesses/:id routes where the id is in the path.
export async function requireBusinessMember(req, _res, next) {
  try {
    const businessId = req.params.id;
    if (!mongoose.isValidObjectId(businessId)) throw badRequest("Invalid business id");
    const membership = await BusinessMembership.findOne({
      businessId, userId: req.user._id, status: "active",
    });
    if (!membership) throw forbidden("You are not a member of this business");
    req.businessId = businessId;
    req.membership = membership;
    next();
  } catch (e) { next(e); }
}
