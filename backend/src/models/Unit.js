import mongoose from "mongoose";
const schema = new mongoose.Schema({
  businessId: { type: mongoose.Schema.Types.ObjectId, ref: "Business", required: true, index: true },
  name: { type: String, required: true, trim: true },
  shortName: { type: String, default: "" },
  conversionFactor: { type: Number, default: 1, min: 0 },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: "User" },
}, { timestamps: true });
schema.index({ businessId: 1, name: 1 }, { unique: true });
export const Unit = mongoose.model("Unit", schema);
