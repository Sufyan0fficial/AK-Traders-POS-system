import mongoose from "mongoose";
import { ROLES } from "../utils/permissions.js";
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  userId: { type: mongoose.Schema.Types.ObjectId, ref: "User", required: true, index: true },
  role: { type: String, enum: ROLES, required: true },
  permissions: { type: [String], default: [] },
  status: { type: String, enum: ["active", "invited", "disabled"], default: "active" },
}, { timestamps: true });
schema.index({ businessId: 1, userId: 1 }, { unique: true });
export const BusinessMembership = mongoose.model("BusinessMembership", schema);
