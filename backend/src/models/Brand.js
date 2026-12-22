import mongoose from "mongoose";
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  name: { type: String, required: true, trim: true },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: "User" },
}, { timestamps: true });
schema.index({ businessId: 1, name: 1 }, { unique: true });
export const Brand = mongoose.model("Brand", schema);
