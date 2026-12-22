import mongoose from "mongoose";
const schema = new mongoose.Schema({
  ownerId: { type: mongoose.Schema.Types.ObjectId, ref: "User", required: true, index: true },
  name: { type: String, required: true, trim: true },
  type: { type: String, default: "" },
  currency: { type: String, default: "USD", uppercase: true },
  timezone: { type: String, default: "UTC" },
  taxSettings: { type: Object, default: {} },
  logoUrl: { type: String, default: "" },
  settings: { type: Object, default: {} },
  invoicePrefix: { type: String, default: "INV-" },
  invoiceTemplate: { type: Object, default: {} }, // header/footer/terms for printing
  lowStockThreshold: { type: Number, default: 5, min: 0 },
  invoiceSeq: { type: Number, default: 0 }, // per-business invoice counter
  purchaseSeq: { type: Number, default: 0 },
  quotationSeq: { type: Number, default: 0 },
}, { timestamps: true });
export const Business = mongoose.model("Business", schema);
