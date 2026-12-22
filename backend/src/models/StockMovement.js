import mongoose from "mongoose";
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  productId: { type: mongoose.Schema.Types.ObjectId, ref: "Product", required: true, index: true },
  locationType: { type: String, enum: ["store", "warehouse"], required: true },
  locationId: { type: mongoose.Schema.Types.ObjectId, required: true },
  type: { type: String, enum: ["sale", "purchase", "adjustment", "transferIn", "transferOut", "return", "production"], required: true },
  quantityDelta: { type: Number, required: true },
  reason: { type: String, default: "" },
  refType: { type: String, default: "" },
  refId: { type: mongoose.Schema.Types.ObjectId, default: null },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: "User" },
}, { timestamps: true });
schema.index({ businessId: 1, createdAt: -1 });
export const StockMovement = mongoose.model("StockMovement", schema);
