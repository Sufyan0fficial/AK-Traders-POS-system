import mongoose from "mongoose";
const schema = new mongoose.Schema({
  name: { type: String, required: true, trim: true },
  email: { type: String, required: true, unique: true, lowercase: true, trim: true, index: true },
  phone: { type: String, default: "" },
  passwordHash: { type: String, required: true, select: false },
  avatarUrl: { type: String, default: "" },
  status: { type: String, enum: ["active", "disabled"], default: "active" },
}, { timestamps: true });
schema.methods.toJSON = function () {
  const o = this.toObject();
  delete o.passwordHash;
  return o;
};
export const User = mongoose.model("User", schema);
