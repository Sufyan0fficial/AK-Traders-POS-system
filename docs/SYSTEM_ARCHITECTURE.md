# System Architecture

## Stack
- **Frontend**: Flutter/Dart, Android-first, responsive, centralized theme/design system.
- **Backend**: Node.js + Express, REST API, JWT auth, RBAC.
- **Database**: MongoDB + Mongoose (indexes, schema validation).
- **Infra**: env-based config, secure file storage (S3-compatible), Docker-ready backend, OpenAPI docs, automated tests. No Firebase as primary backend.

## Multi-Tenancy Model
`User` ──< `BusinessMembership` (role, permissions) >── `Business` ──< `Store`, `Warehouse`, and all business-owned records.
- A user may own multiple businesses and be a member of others.
- Every business-owned document carries `businessId` (plus `storeId`/`warehouseId` where applicable).
- Request flow: JWT auth → resolve membership for the target `businessId` → permission check → query always scoped by `businessId`. Cross-tenant access returns 403/404, never data.

## Proposed Repository Structure
```
multi-business-pos/
  docs/                  # this documentation set
  reference/apk/         # reference APKs (analysis only)
  app/                   # Flutter app
    lib/
      core/              # theme, routing, network, errors, utils
      features/          # auth, business, dashboard, pos, inventory, ...
      shared/widgets/    # design-system components
  backend/
    src/
      config/            # env, db
      middleware/        # auth, tenant, rbac, validation, errors
      modules/           # auth, businesses, products, sales, ...
      models/            # Mongoose schemas
      utils/
    tests/
    Dockerfile
  PROJECT_STATUS.md
```

## Key Decisions
| Decision | Reasoning |
|---|---|
| Shared DB, `businessId` on every record | Simplest strict isolation with indexed scoping; scales to many small businesses |
| Membership join entity with role+permissions | Supports multi-business users and per-business roles |
| JWT access + refresh tokens | Multi-device login; revocable refresh sessions per device |
| REST + OpenAPI | Clear contract for Flutter client and tests |
| Money as integer minor units | Avoids floating-point errors in POS/accounting |
| Stock as movement ledger + cached balance | Auditable inventory; adjustments/transfers/sales all post movements |
