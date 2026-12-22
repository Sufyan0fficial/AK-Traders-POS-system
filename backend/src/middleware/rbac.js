import { forbidden } from "../utils/errors.js";

export function requirePermission(permission) {
  return (req, _res, next) => {
    const perms = req.membership?.permissions || [];
    if (!perms.includes(permission)) {
      return next(forbidden(`Missing permission: ${permission}`));
    }
    next();
  };
}
