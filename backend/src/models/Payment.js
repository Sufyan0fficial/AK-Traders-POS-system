import mongoose from "mongoose";
// Amount is integer minor units.
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  partyType: { type: String, enum: ["customer", "supplier"], required: true },
  partyId: { type: mongoose.Schema.Types.ObjectId, required: true, index: true },
  amount: { type: Number, required: true, min: 1, validate: Number.isInteger },
  method: { type: String, default: "cash" },
  accountId: { type: mongoose.Schema.Types.ObjectId, default: null },
  refType: { type: String, default: "" },
  refId: { type: mongoose.Schema.Types.ObjectId, default: null },
  note: { type: String, default: "" },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: "User" },
}, { timestamps: true });
schema.index({ businessId: 1, partyType: 1, partyId: 1, createdAt: -1 });
export const Payment = mongoose.model("Payment", schema);
