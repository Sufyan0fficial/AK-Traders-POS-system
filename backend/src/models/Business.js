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
  onlineOrderSeq: { type: Number, default: 0 },
  // Public online storefront. slug is globally unique when set.
  onlineStore: {
    enabled: { type: Boolean, default: false },
    slug: { type: String, default: "", lowercase: true, trim: true },
    name: { type: String, default: "" },
    description: { type: String, default: "" },
  },
}, { timestamps: true });
schema.index(
  { "onlineStore.slug": 1 },
  { unique: true, partialFilterExpression: { "onlineStore.slug": { $gt: "" } } }
);
export const Business = mongoose.model("Business", schema);
