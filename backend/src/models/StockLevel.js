import mongoose from "mongoose";
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  productId: { type: mongoose.Schema.Types.ObjectId, ref: "Product", required: true, index: true },
  locationType: { type: String, enum: ["store", "warehouse"], required: true },
  locationId: { type: mongoose.Schema.Types.ObjectId, required: true, index: true },
  quantity: { type: Number, default: 0 },
}, { timestamps: true });
schema.index({ businessId: 1, productId: 1, locationId: 1 }, { unique: true });
export const StockLevel = mongoose.model("StockLevel", schema);
