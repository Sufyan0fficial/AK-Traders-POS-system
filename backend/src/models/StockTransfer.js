import mongoose from "mongoose";
const itemSchema = new mongoose.Schema({
  productId: { type: mongoose.Schema.Types.ObjectId, ref: "Product", required: true },
  name: { type: String, default: "" },
  qty: { type: Number, required: true, min: 0 },
  unitType: { type: String, enum: ["unit", "kg"], default: "unit" },
}, { _id: false });
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  fromLocationType: { type: String, enum: ["store", "warehouse"], required: true },
  fromLocationId: { type: mongoose.Schema.Types.ObjectId, required: true },
  toLocationType: { type: String, enum: ["store", "warehouse"], required: true },
  toLocationId: { type: mongoose.Schema.Types.ObjectId, required: true },
  items: { type: [itemSchema], required: true },
  status: { type: String, enum: ["completed", "cancelled"], default: "completed" },
  note: { type: String, default: "" },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: "User" },
}, { timestamps: true });
schema.index({ businessId: 1, createdAt: -1 });
export const StockTransfer = mongoose.model("StockTransfer", schema);
