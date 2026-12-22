# Project Status

**Current phase:** Phase 1/2 — Backend core built & tested; Flutter app source written (uncompiled). The project is **not** complete; many modules remain planned (see below).

## Completed
- Workspace inspection (2026-12-22): no existing POS code; **reference APK not found** anywhere in `~/workspace`.
- Project structure created: `multi-business-pos/docs/`, `multi-business-pos/reference/apk/`.
- Documentation set authored (13 docs + this file): overview, requirements, preliminary feature inventory (31 modules), APK analysis (blocked on files), UI/UX + design system, system architecture, database schema design, API design, auth/RBAC, security, roadmap, testing strategy, changelog.

## Pending
- Reference APK analysis (needs APK files placed in `reference/apk/`).
- Phase 1 foundation: Flutter + Node scaffolding, auth, businesses/memberships/RBAC, design system, Docker, CI/tests.
- All feature modules (see FEATURE_INVENTORY.md) — planned only.

## Blocked
- APK feature-evidence table: blocked until reference APK is provided. UX workflow details remain provisional until then.

## Current Architecture
Flutter (Android-first) → REST API (Node/Express, JWT, RBAC) → MongoDB (Mongoose). Multi-tenant: User ↔ BusinessMembership ↔ Business; every business record scoped by `businessId`; stores/warehouses per business. No Firebase, no subscription/premium locks.

## Files Created/Modified
- `docs/PROJECT_OVERVIEW.md`, `docs/REQUIREMENTS.md`, `docs/FEATURE_INVENTORY.md`, `docs/APK_ANALYSIS.md`, `docs/UI_UX_SPECIFICATION.md`, `docs/SYSTEM_ARCHITECTURE.md`, `docs/DATABASE_SCHEMA.md`, `docs/API_DOCUMENTATION.md`, `docs/AUTHENTICATION_AND_RBAC.md`, `docs/SECURITY.md`, `docs/DEVELOPMENT_ROADMAP.md`, `docs/TESTING_STRATEGY.md`, `docs/CHANGELOG.md`, `PROJECT_STATUS.md`

## Dependencies Added
None.

## Tests Executed
None (no code yet). Documentation files verified present on disk.

## Known Issues
- Reference workflows unverified (no APK). Offline-mode requirement undecided (assumed out of Phase 1).

## Next Recommended Task
Provide the reference APK (or screenshots/screen recordings) for analysis; then approve Phase 1 scaffolding.

## Flutter App (2026-12-22)
- Source written by hand at `app/` — **not compiled**: Flutter/Dart is not installed in this environment. First build/test happens on the user's machine (see `app/README.md`; run `flutter create --platforms=android .` inside `app/` to regenerate missing platform files such as launcher icons/Gradle wrapper, then `flutter pub get`).
- Implemented in source: login/register/forgot-password + session restore; business create/select/switch; dashboard KPIs (`/reports/dashboard` with fallback) + recent sales; POS grid/search/cart/checkout (discount/tax/paid/due, due requires customer); product list/search/add/edit/delete; customers list/add/ledger/due collection; More/settings + sales history; bottom nav Dashboard·POS·Inventory·More; loading/empty/error/success states on every screen; money in minor units; provider state management; API client with JWT storage + `X-Business-Id`.
- Dependencies declared in `app/pubspec.yaml`: http, shared_preferences, provider, intl, cupertino_icons (not fetched — no Flutter here).
- Not implemented in app: purchases/suppliers, accounting, HRM/payroll, reports screens, warehouses/transfers UI, barcode scanning, printing/PDF, notifications, AI assistant, online store, production, assets, warranty, quotations (shown as "Planned" in More tab).
- Tests: none executed for the app (no Dart toolchain); brace-balance sanity check passed on all 19 Dart files.

## Backend (2026-12-22)
- Built at `backend/` (Node 20+ ESM, Express 4, Mongoose 8): config/env+db, middleware (JWT auth, tenant via `X-Business-Id`, RBAC `requirePermission`, zod validation, error handler), 16 models, route modules (auth, businesses, catalog CRUD, products, inventory, parties+ledger, sales, payments, reports), `.env.example`, Dockerfile, README.
- Implemented: register/login/refresh (rotating, hashed, per-device → multi-device)/logout/me; businesses + members with last-owner protection and default store/warehouse on creation; stores/warehouses/categories/brands/units CRUD; products CRUD + search + barcode lookup; inventory levels/movements/adjustments; customers/suppliers CRUD + ledger; POS sales (discounts, tax bps, paid/due, stock decrement + movement ledger, per-business `INV-000001` numbering, insufficient-stock abort/rollback, due requires customer); payments/due collection; dashboard KPIs. Money = integer minor units; strict `businessId` scoping (cross-tenant → 404, non-member → 403).
- Dependencies: express, mongoose, jsonwebtoken, bcryptjs, zod, helmet, cors, dotenv; dev: vitest, supertest, mongodb-memory-server. `npm install` done.
- Tests: `npm test` → **16/16 passing** (auth flow, refresh rotation + multi-device independence, logout revocation, business/membership, cashier RBAC denials, product/stock/barcode, POS totals+tax+discount+due+stock decrement, oversell/due-without-customer rejection, due collection + ledger balance, tenant isolation, dashboard). Note: in this sandbox the mongodb-memory-server binary download was blocked by the proxy; binary was fetched via curl into `~/.cache/mongodb-binaries/` — on a normal machine `npm test` downloads it automatically.
- Known issues / not built: purchases & returns, sale returns, quotations, stock transfers, accounting, HRM/payroll, loans/investors, assets, warranty, production, online store, notifications, AI assistant, printing/PDF, OpenAPI; `POST /auth/forgot-password` returns not-configured (no email provider); sales stock decrement uses compensating rollback rather than Mongo transactions (standalone MongoDB has none — revisit with replica set/Atlas).
- Next recommended task: run backend against a real MongoDB (local/Atlas) + Flutter app end-to-end on user's machine; then Phase 3 modules (purchases, transfers, quotations, accounting, reports suite).
