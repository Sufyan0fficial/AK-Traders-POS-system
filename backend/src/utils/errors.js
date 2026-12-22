export class ApiError extends Error {
  constructor(status, code, message, details) {
    super(message);
    this.status = status;
    this.code = code;
    this.details = details;
  }
}
export const badRequest = (m, d) => new ApiError(400, "bad_request", m, d);
export const unauthorized = (m = "Unauthorized") => new ApiError(401, "unauthorized", m);
export const forbidden = (m = "Forbidden") => new ApiError(403, "forbidden", m);
export const notFound = (m = "Not found") => new ApiError(404, "not_found", m);
export const conflict = (m) => new ApiError(409, "conflict", m);
