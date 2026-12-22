import mongoose from "mongoose";
const itemSchema = new mongoose.Schema({
  productId: { type: mongoose.Schema.Types.ObjectId, ref: "Product", required: true },
  name: { type: String, default: "" },
  qty: { type: Number, required: true, min: 0 },
  unitType: { type: String, enum: ["unit", "kg"], default: "unit" },
  price: { type: Number, required: true, min: 0, validate: Number.isInteger },
  discount: { type: Number, default: 0, min: 0, validate: Number.isInteger },
  taxRateBps: { type: Number, default: 0, min: 0 },
  tax: { type: Number, default: 0, validate: Number.isInteger },
  lineTotal: { type: Number, required: true, validate: Number.isInteger },
}, { _id: false });
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  quoteNo: { type: String, required: true },
  customerId: { type: mongoose.Schema.Types.ObjectId, ref: "Customer", default: null, index: true },
  items: { type: [itemSchema], required: true },
  subtotal: { type: Number, required: true, validate: Number.isInteger },
  discount: { type: Number, default: 0, validate: Number.isInteger },
  tax: { type: Number, default: 0, validate: Number.isInteger },
  total: { type: Number, required: true, validate: Number.isInteger },
  status: { type: String, enum: ["draft", "sent", "accepted", "converted", "cancelled"], default: "draft" },
  validUntil: { type: Date, default: null },
  convertedSaleId: { type: mongoose.Schema.Types.ObjectId, ref: "Sale", default: null },
  note: { type: String, default: "" },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: "User" },
}, { timestamps: true });
schema.index({ businessId: 1, quoteNo: 1 }, { unique: true });
schema.index({ businessId: 1, createdAt: -1 });
export const Quotation = mongoose.model("Quotation", schema);
