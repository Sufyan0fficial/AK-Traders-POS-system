import { Router } from "express";
import bcrypt from "bcryptjs";
import { z } from "zod";
import { User } from "../models/User.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { validate } from "../middleware/validate.js";
import { requireAuth, authRateLimit } from "../middleware/auth.js";
import { badRequest, conflict, unauthorized } from "../utils/errors.js";
import {
  signAccessToken, issueRefreshToken, consumeRefreshToken, revokeRefreshToken,
} from "../utils/tokens.js";

const router = Router();
router.use(authRateLimit());

const registerSchema = z.object({
  name: z.string().min(1),
  email: z.string().email(),
  password: z.string().min(6),
  phone: z.string().optional().default(""),
  deviceInfo: z.string().optional().default(""),
});
const loginSchema = z.object({
  email: z.string().email(),
  password: z.string().min(1),
  deviceInfo: z.string().optional().default(""),
});

async function tokenPair(user, deviceInfo) {
  return {
    accessToken: signAccessToken(user),
    refreshToken: await issueRefreshToken(user._id, deviceInfo),
  };
}

router.post("/register", validate(registerSchema), asyncHandler(async (req, res) => {
  const { name, email, password, phone, deviceInfo } = req.body;
  if (await User.exists({ email: email.toLowerCase() })) {
    throw conflict("Email already registered");
  }
  const user = await User.create({
    name, email, phone, passwordHash: await bcrypt.hash(password, 10),
  });
  res.status(201).json({ user, ...(await tokenPair(user, deviceInfo)) });
}));

router.post("/login", validate(loginSchema), asyncHandler(async (req, res) => {
  const { email, password, deviceInfo } = req.body;
  const user = await User.findOne({ email: email.toLowerCase() }).select("+passwordHash");
  if (!user || !(await bcrypt.compare(password, user.passwordHash))) {
    throw unauthorized("Invalid email or password");
  }
  if (user.status !== "active") throw unauthorized("Account disabled");
  res.json({ user, ...(await tokenPair(user, deviceInfo)) });
}));

// Rotating refresh: presented token is revoked, a new pair is issued.
// Each device holds its own session, so multi-device login works.
router.post("/refresh", asyncHandler(async (req, res) => {
  const rec = await consumeRefreshToken(req.body?.refreshToken);
  if (!rec) throw unauthorized("Invalid or expired refresh token");
  const user = await User.findById(rec.userId);
  if (!user || user.status !== "active") throw unauthorized("User not found or disabled");
  res.json({ user, ...(await tokenPair(user, rec.deviceInfo)) });
}));

router.post("/logout", asyncHandler(async (req, res) => {
  await revokeRefreshToken(req.body?.refreshToken);
  res.json({ ok: true });
}));

router.get("/me", requireAuth, (req, res) => res.json({ user: req.user }));

// Password reset requires an email provider; not wired yet (see PROJECT_STATUS).
router.post("/forgot-password", (_req, _res, next) =>
  next(badRequest("Password reset email is not configured yet")));

export default router;
