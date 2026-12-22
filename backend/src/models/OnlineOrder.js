import mongoose from "mongoose";
// Online store order. Money fields are integer minor units. Stock is only
// decremented when the merchant confirms the order (converted to a Sale).
const itemSchema = new mongoose.Schema({
  productId: { type: mongoose.Schema.Types.ObjectId, ref: "Product", required: true },
  name: { type: String, default: "" },
  qty: { type: Number, required: true, min: 0 },
  unitType: { type: String, enum: ["unit", "kg"], default: "unit" },
  price: { type: Number, required: true, min: 0, validate: Number.isInteger },
  taxRateBps: { type: Number, default: 0, min: 0 },
  tax: { type: Number, default: 0, validate: Number.isInteger },
  lineTotal: { type: Number, required: true, validate: Number.isInteger },
}, { _id: false });
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  orderNo: { type: String, required: true },
  customerName: { type: String, required: true, trim: true },
  customerPhone: { type: String, required: true, trim: true },
  customerAddress: { type: String, required: true, trim: true },
  customerEmail: { type: String, default: "", lowercase: true, trim: true },
  note: { type: String, default: "" },
  items: { type: [itemSchema], required: true },
  subtotal: { type: Number, required: true, validate: Number.isInteger },
  tax: { type: Number, default: 0, validate: Number.isInteger },
  total: { type: Number, required: true, validate: Number.isInteger },
  status: {
    type: String,
    enum: ["pending", "confirmed", "shipped", "delivered", "cancelled"],
    default: "pending", index: true,
  },
  saleId: { type: mongoose.Schema.Types.ObjectId, ref: "Sale", default: null },
  customerId: { type: mongoose.Schema.Types.ObjectId, ref: "Customer", default: null },
}, { timestamps: true });
schema.index({ businessId: 1, orderNo: 1 }, { unique: true });
schema.index({ businessId: 1, createdAt: -1 });
export const OnlineOrder = mongoose.model("OnlineOrder", schema);
