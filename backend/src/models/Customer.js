import mongoose from "mongoose";
// Money fields are integer minor units.
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  name: { type: String, required: true, trim: true },
  phone: { type: String, default: "" },
  email: { type: String, default: "", lowercase: true, trim: true },
  address: { type: String, default: "" },
  openingBalance: { type: Number, default: 0, validate: Number.isInteger },
  creditLimit: { type: Number, default: 0, min: 0, validate: Number.isInteger },
  isActive: { type: Boolean, default: true },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: "User" },
}, { timestamps: true });
schema.index({ businessId: 1, name: 1 });
export const Customer = mongoose.model("Customer", schema);
