# Changelog

## 2026-12-22 — Phase 0: Architecture & Documentation
- Inspected workspace: no existing POS project, no reference APK found.
- Created project folder `multi-business-pos/` with `docs/` and `reference/apk/`.
- Authored: PROJECT_OVERVIEW, REQUIREMENTS, FEATURE_INVENTORY, APK_ANALYSIS, UI_UX_SPECIFICATION, SYSTEM_ARCHITECTURE, DATABASE_SCHEMA, API_DOCUMENTATION, AUTHENTICATION_AND_RBAC, SECURITY, DEVELOPMENT_ROADMAP, TESTING_STRATEGY, CHANGELOG, and PROJECT_STATUS.
- No application code, no dependencies installed.

## 2026-12-22 — Flutter app source (Phase 1/2 client, uncompiled)
- Created `app/`: pubspec (http, shared_preferences, provider, intl), minimal hand-written `android/` config, design-system theme/widgets, API client (JWT + X-Business-Id), models, services, provider app state.
- Screens: login, register, business select/create/switch, dashboard KPIs + recent sales, POS with cart + checkout (discount/tax/paid/due), products list/add/edit/delete, customers + ledger + due collection, More/settings + sales history. Bottom navigation Dashboard·POS·Inventory·More.
- Not compiled/tested: Flutter/Dart unavailable in this environment; first build on user's machine per `app/README.md`.

## 2026-12-22 — Backend Phase 1/2 core (Node/Express/MongoDB)
- Created `backend/`: Express app (`/api/v1`), Mongoose models (User, Business, BusinessMembership, Store, Warehouse, Category, Brand, Unit, Product, StockLevel, StockMovement, Customer, Supplier, Sale, Payment, RefreshToken), JWT auth with rotating hashed per-device refresh sessions (multi-device), tenant middleware (`X-Business-Id` + membership), RBAC permission middleware (owner/admin/cashier/staff), zod validation, helmet/cors, error format `{error:{code,message}}`.
- Endpoints: auth register/login/refresh/logout/me; businesses + members (last-owner protection); stores/warehouses/categories/brands/units CRUD; products CRUD + search + barcode lookup; inventory levels/movements/adjustments; customers/suppliers CRUD + ledger; POS sales (line/order discount, tax via `taxRateBps`, paid/due, stock decrement + movements, per-business invoice numbers, insufficient-stock rollback); payments (due collection updates sale); `GET /reports/dashboard` KPIs.
- Money as integer minor units everywhere. All business queries scoped by `businessId`; cross-tenant ids → 404, non-members → 403.
- `.env.example`, Dockerfile, README. Tests: vitest + supertest + mongodb-memory-server, **16/16 passing** (auth, refresh rotation/multi-device, membership, RBAC cashier restrictions, POS totals/stock/due, due collection + ledger, tenant isolation, dashboard).
- Not built: purchases/returns, sale returns, quotations, stock transfers, accounting, HRM/payroll, loans/investors, assets, warranty, production, online store, notifications, AI assistant, printing/PDF, password-reset email (endpoint returns not-configured), OpenAPI spec.

- 2026-12-22: Pushed to https://github.com/Sufyan0fficial/AK-Traders-POS-system (main).
