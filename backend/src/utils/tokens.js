import jwt from "jsonwebtoken";
import crypto from "node:crypto";
import { env } from "../config/env.js";
import { RefreshToken } from "../models/RefreshToken.js";

export function signAccessToken(user) {
  return jwt.sign({ sub: user._id.toString(), email: user.email }, env.jwtSecret, {
    expiresIn: env.jwtExpiresIn,
  });
}
export function verifyAccessToken(token) {
  return jwt.verify(token, env.jwtSecret);
}
const hash = (t) => crypto.createHash("sha256").update(t).digest("hex");

// Issue a per-device refresh session; only the hash is stored.
export async function issueRefreshToken(userId, deviceInfo = "") {
  const token = crypto.randomBytes(48).toString("hex");
  await RefreshToken.create({
    userId,
    tokenHash: hash(token),
    deviceInfo,
    expiresAt: new Date(Date.now() + env.refreshTokenDays * 864e5),
  });
  return token;
}
// Rotate: validate + revoke the presented token, return its record.
export async function consumeRefreshToken(token) {
  if (!token) return null;
  const rec = await RefreshToken.findOne({ tokenHash: hash(token) });
  if (!rec || rec.revokedAt || rec.expiresAt < new Date()) return null;
  rec.revokedAt = new Date();
  await rec.save();
  return rec;
}
export async function revokeRefreshToken(token) {
  if (!token) return;
  await RefreshToken.updateOne(
    { tokenHash: hash(token), revokedAt: null },
    { revokedAt: new Date() }
  );
}
