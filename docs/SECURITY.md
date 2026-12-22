# Security

- **Tenant isolation**: `businessId` scoping + membership/permission middleware on every business route; cross-tenant IDs return 403/404. Automated isolation tests required per module.
- **Auth**: hashed passwords (argon2/bcrypt), short-lived JWTs, rotating hashed refresh tokens, per-device revocation, auth rate limiting, account lockout backoff.
- **Transport/config**: HTTPS only in production, secrets via environment variables, no secrets in repo, CORS allowlist.
- **Input**: schema validation on all endpoints (e.g. zod/Joi), Mongoose validation, output sanitization, file-upload type/size limits, signed URLs for private files.
- **Hardening**: helmet headers, request size limits, audit logs for sensitive actions (price changes, deletions, stock adjustments, payments).
- **Data**: regular MongoDB backups, least-privilege DB user, soft-delete for financial records (no hard delete of sales/payments).
