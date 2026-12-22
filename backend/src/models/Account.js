import mongoose from "mongoose";
// balance/openingBalance are integer minor units, maintained by transactions.
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  name: { type: String, required: true, trim: true },
  type: { type: String, enum: ["cash", "bank"], default: "cash" },
  bankName: { type: String, default: "" },
  accountNumber: { type: String, default: "" },
  openingBalance: { type: Number, default: 0, validate: Number.isInteger },
  balance: { type: Number, default: 0, validate: Number.isInteger },
  isActive: { type: Boolean, default: true },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: "User" },
}, { timestamps: true });
schema.index({ businessId: 1, name: 1 });
export const Account = mongoose.model("Account", schema);
