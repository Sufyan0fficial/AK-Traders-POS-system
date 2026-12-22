import { verifyAccessToken } from "../utils/tokens.js";
import { unauthorized } from "../utils/errors.js";
import { User } from "../models/User.js";

export async function requireAuth(req, _res, next) {
  try {
    const header = req.headers.authorization || "";
    const [scheme, token] = header.split(" ");
    if (scheme !== "Bearer" || !token) throw unauthorized("Missing bearer token");
    let payload;
    try { payload = verifyAccessToken(token); }
    catch { throw unauthorized("Invalid or expired token"); }
    const user = await User.findById(payload.sub);
    if (!user || user.status !== "active") throw unauthorized("User not found or disabled");
    req.user = user;
    next();
  } catch (e) { next(e); }
}

// Tiny in-memory rate limiter for auth endpoints (per IP).
const hits = new Map();
export function authRateLimit({ windowMs = 15 * 60 * 1000, max = 100 } = {}) {
  return (req, res, next) => {
    if (process.env.NODE_ENV === "test") return next();
    const key = req.ip;
    const now = Date.now();
    const arr = (hits.get(key) || []).filter((t) => now - t < windowMs);
    arr.push(now);
    hits.set(key, arr);
    if (arr.length > max) {
      return res.status(429).json({ error: { code: "rate_limited", message: "Too many attempts" } });
    }
    next();
  };
}
