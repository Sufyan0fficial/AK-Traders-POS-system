import mongoose from "mongoose";
const itemSchema = new mongoose.Schema({
  productId: { type: mongoose.Schema.Types.ObjectId, ref: "Product", required: true },
  name: { type: String, default: "" },
  qty: { type: Number, required: true, min: 0 },
  unitType: { type: String, enum: ["unit", "kg"], default: "unit" },
  price: { type: Number, required: true, min: 0, validate: Number.isInteger },
  lineTotal: { type: Number, required: true, validate: Number.isInteger },
}, { _id: false });
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  saleId: { type: mongoose.Schema.Types.ObjectId, ref: "Sale", required: true, index: true },
  customerId: { type: mongoose.Schema.Types.ObjectId, ref: "Customer", default: null, index: true },
  items: { type: [itemSchema], required: true },
  total: { type: Number, required: true, validate: Number.isInteger },
  dueReduction: { type: Number, default: 0, validate: Number.isInteger },
  refund: { type: Number, default: 0, validate: Number.isInteger }, // cash refunded to customer
  reason: { type: String, default: "" },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: "User" },
}, { timestamps: true });
schema.index({ businessId: 1, createdAt: -1 });
export const SaleReturn = mongoose.model("SaleReturn", schema);
