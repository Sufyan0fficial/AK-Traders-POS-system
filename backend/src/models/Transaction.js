import mongoose from "mongoose";
// Income/expense/transfer against cash/bank accounts. Amount minor units.
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  accountId: { type: mongoose.Schema.Types.ObjectId, ref: "Account", required: true, index: true },
  counterAccountId: { type: mongoose.Schema.Types.ObjectId, ref: "Account", default: null },
  type: { type: String, enum: ["income", "expense", "transfer"], required: true },
  category: { type: String, default: "", trim: true },
  amount: { type: Number, required: true, min: 1, validate: Number.isInteger },
  date: { type: Date, default: Date.now },
  note: { type: String, default: "" },
  refType: { type: String, default: "" },
  refId: { type: mongoose.Schema.Types.ObjectId, default: null },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: "User" },
}, { timestamps: true });
schema.index({ businessId: 1, date: -1 });
export const Transaction = mongoose.model("Transaction", schema);
