import mongoose from "mongoose";
// All money fields are integer minor units.
const itemSchema = new mongoose.Schema({
  productId: { type: mongoose.Schema.Types.ObjectId, ref: "Product", required: true },
  name: { type: String, default: "" },
  qty: { type: Number, required: true, min: 0 },
  unitType: { type: String, enum: ["unit", "kg"], default: "unit" },
  price: { type: Number, required: true, min: 0, validate: Number.isInteger }, // unit cost
  discount: { type: Number, default: 0, min: 0, validate: Number.isInteger },
  taxRateBps: { type: Number, default: 0, min: 0 },
  tax: { type: Number, default: 0, validate: Number.isInteger },
  lineTotal: { type: Number, required: true, validate: Number.isInteger },
}, { _id: false });
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  storeId: { type: mongoose.Schema.Types.ObjectId, ref: "Store", default: null },
  warehouseId: { type: mongoose.Schema.Types.ObjectId, ref: "Warehouse", default: null },
  purchaseNo: { type: String, required: true },
  supplierId: { type: mongoose.Schema.Types.ObjectId, ref: "Supplier", default: null, index: true },
  supplierInvoiceNo: { type: String, default: "" },
  items: { type: [itemSchema], required: true },
  subtotal: { type: Number, required: true, validate: Number.isInteger },
  discount: { type: Number, default: 0, validate: Number.isInteger },
  tax: { type: Number, default: 0, validate: Number.isInteger },
  total: { type: Number, required: true, validate: Number.isInteger },
  paid: { type: Number, default: 0, validate: Number.isInteger },
  due: { type: Number, default: 0, validate: Number.isInteger },
  returnedTotal: { type: Number, default: 0, validate: Number.isInteger },
  paymentMethod: { type: String, default: "cash" },
  status: { type: String, enum: ["completed", "partial", "due", "returned", "cancelled"], default: "completed" },
  note: { type: String, default: "" },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: "User" },
}, { timestamps: true });
schema.index({ businessId: 1, purchaseNo: 1 }, { unique: true });
schema.index({ businessId: 1, createdAt: -1 });
export const Purchase = mongoose.model("Purchase", schema);
