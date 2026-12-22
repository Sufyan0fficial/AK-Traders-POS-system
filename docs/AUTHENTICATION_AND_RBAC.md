# Authentication & RBAC

## Authentication
- Email/password registration (public), bcrypt/argon2 password hashing.
- JWT access token (short-lived) + refresh token (rotating, hashed at rest, per-device session record) → multi-device login supported; logout revokes that device's session only.
- Password reset via emailed token. Rate limiting on auth endpoints.

## Authorization (server-side, every request)
1. Authenticate user from JWT.
2. Resolve `BusinessMembership` for (user, businessId). No membership → 403.
3. Check required permission for the action. Missing → 403.
4. Scope all queries by `businessId`.

## Roles (default permission sets, extensible)
| Permission area | Owner | Admin | Cashier | Staff |
|---|---|---|---|---|
| Business settings, members, delete business | ✓ | – | – | – |
| Products/inventory manage | ✓ | ✓ | view | view/adjust* |
| POS sale, due collection | ✓ | ✓ | ✓ | – |
| Purchases | ✓ | ✓ | – | view |
| Accounting, loans, investors | ✓ | ✓ | – | – |
| HRM/payroll | ✓ | ✓ | – | own attendance |
| Reports | ✓ | ✓ | own sales | – |

\* Configurable per membership. Owner cannot be removed by others; last-owner protection enforced.
