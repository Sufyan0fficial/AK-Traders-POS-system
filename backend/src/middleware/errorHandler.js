import { ApiError } from "../utils/errors.js";

export function notFoundHandler(_req, res) {
  res.status(404).json({ error: { code: "not_found", message: "Route not found" } });
}

export function errorHandler(err, _req, res, _next) {
  if (err instanceof ApiError) {
    return res.status(err.status).json({
      error: { code: err.code, message: err.message, ...(err.details ? { details: err.details } : {}) },
    });
  }
  if (err?.code === 11000) {
    return res.status(409).json({
      error: { code: "conflict", message: "Duplicate value", details: err.keyValue },
    });
  }
  if (err?.name === "ValidationError" || err?.name === "CastError") {
    return res.status(400).json({ error: { code: "bad_request", message: err.message } });
  }
  console.error(err);
  res.status(500).json({ error: { code: "internal", message: "Internal server error" } });
}
