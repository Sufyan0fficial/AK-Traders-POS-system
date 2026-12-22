import mongoose from "mongoose";
// Money fields are integer minor units (e.g. cents). taxRateBps = basis points (1000 = 10%).
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  name: { type: String, required: true, trim: true },
  sku: { type: String, default: "", trim: true },
  barcode: { type: String, default: "", trim: true },
  categoryId: { type: mongoose.Schema.Types.ObjectId, ref: "Category", default: null },
  brandId: { type: mongoose.Schema.Types.ObjectId, ref: "Brand", default: null },
  unitId: { type: mongoose.Schema.Types.ObjectId, ref: "Unit", default: null },
  costPrice: { type: Number, default: 0, min: 0, validate: Number.isInteger },
  salePrice: { type: Number, required: true, min: 0, validate: Number.isInteger },
  taxRateBps: { type: Number, default: 0, min: 0, max: 10000, validate: Number.isInteger },
  // Weight-based retail: when sellByWeight, salePrice/costPrice are per KG
  // and stock/quantities are decimal kilograms.
  sellByWeight: { type: Boolean, default: false },
  unitType: { type: String, enum: ["unit", "kg"], default: "unit" },
  trackStock: { type: Boolean, default: true },
  imageUrl: { type: String, default: "" },
  lowStockThreshold: { type: Number, default: null, min: 0 }, // null = business default
  warrantyMonths: { type: Number, default: 0, min: 0 },
  isActive: { type: Boolean, default: true },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: "User" },
}, { timestamps: true });
schema.index({ businessId: 1, barcode: 1 }, { unique: true, partialFilterExpression: { barcode: { $gt: "" } } });
schema.index({ businessId: 1, name: 1 });
export const Product = mongoose.model("Product", schema);
