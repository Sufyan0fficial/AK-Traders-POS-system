# Changelog

## 2026-12-22 — KG/weight-based selling + auth/checkout fixes + AK logo
- **Weight-based retail**: products gain `sellByWeight`/`unitType` (`kg`|`unit`); for weight products sale/cost price are per KG and all quantities (POS, purchases, returns, transfers, quotations, online orders, stock) are decimal kilograms. Document line items snapshot `unitType`. Thermal receipt + invoice payload show weight (e.g. `1.25 kg x 400.00/kg`, `250 g`). Flutter: product form "Sell by weight (KG)" toggle with per-KG price labels, POS weight-entry dialog (kg/g switch, 100g–5kg chips, live amount), weight formatting across cart/checkout/invoice/returns/document editor.
- **Checkout "Validation failed" fixed**: app sent `quantity`, backend required `qty` (reproduced on live API). App now sends `qty`; backend accepts both spellings on sales/purchases/returns/transfers/quotations/online orders. Regression test added.
- **"Session expired" fixed**: access tokens live 15 min but the app never refreshed on 401 outside startup. ApiClient now transparently refreshes (single-flight, rotation-safe) and retries the original request once; session-expired only when refresh truly fails. Request timeout raised 30s→90s for Render free-tier cold starts.
- **Signup/login**: confirm-password match validation (already present, verified) + eye visibility toggle on all password fields.
- **Logo**: new AK monogram (interlocked A+K, teal→blue brand gradient) in app, web favicon/PWA icons, Android launcher icons; app renamed "AK Traders POS" in manifest/labels.
- Tests: backend 62/62 (6 new weight/checkout tests), `flutter analyze` 0 errors, web release build OK.
- **Android APK built**: `app-release.apk` (~50 MB, package `com.multibusiness.ak_traders_pos`, minSdk 24, targetSdk 35), default API base = live Render URL; signed with debug keys (direct install OK, Play Store needs a release keystore). Android SDK pinned compileSdk/targetSdk 35 in `app/android/app/build.gradle.kts`.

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

## 2026-12-22 — Flutter Phase 3 screens
- Purchases (list/create), Suppliers (list/add/ledger/pay), sale returns from sales history, stock transfers, quotations (list/create/convert), accounting (accounts, income/expense), reports (sales/profit/stock) added to the Flutter app, wired to the documented API; More tab navigation updated; HRM/payroll, loans, production, online store, AI, printing remain marked Planned. Source only — uncompiled in this environment.

## 2026-12-22 — Backend Phase 3 modules (purchases, returns, transfers, quotations, accounting, reports)
- New models: Purchase, PurchaseReturn, SaleReturn, StockTransfer, Quotation, Account, Transaction. Business gained purchaseSeq/quotationSeq; Sale gained returnedTotal.
- Purchases: create (stock in, supplier due, cost-price update, `PUR-000001` numbering, purchase-time payment to supplier ledger), list/get, purchase returns (stock out, due reduced first, remainder refund, over-return rejected). Payments can now settle a purchase due (`refType:"purchase"`).
- Sale returns: `POST/GET /sales/:id/returns`, `GET /sale-returns` (stock back, due reduced first, remainder refund, over-return rejected). Customer/supplier ledgers now include returns and purchases.
- Stock transfers: `POST/GET /inventory/transfers` (+ `/:id`) between stores/warehouses with transferOut/transferIn movements and rollback on insufficient stock.
- Quotations: CRUD + status, `POST /quotations/:id/convert` creates a sale at quoted prices (one-time; double-convert → 409). Sales creation extracted to shared `createSaleRecord`.
- Accounting: cash/bank accounts with opening balance + maintained balance, income/expense/transfer transactions (insufficient-balance rejected, delete reverses balance), all behind `accounting.manage`.
- Reports: `GET /reports/sales` (by-day + returns + net, date filters), `/reports/profit` (revenue ex-tax − COGS at current costPrice − expenses + other income), `/reports/stock` (value at cost/sale, low-stock), `/reports/due` (customer + supplier dues). Dashboard report unchanged.
- Tests: new `tests/modules.test.js` (18 tests) incl. tenant isolation for purchases/accounting and cashier RBAC denials. `npm test` → **34/34 passing** (16 existing + 18 new). Vitest set to run test files serially (each spins its own in-memory MongoDB).
- Not built: HRM/payroll, loans/investors, production, online store, assets, warranty, notifications, AI assistant, printing/PDF, tax report/export, PO workflow, recurring transactions, reconciliation.

## 2026-12-22 — Backend Phase 4 modules (HRM, loans/investors, assets, warranty, production, notifications, settings)
- HRM: employees CRUD, attendance check-in/out (one record per employee/day), leave requests with approve/reject, payroll generation per period (idempotent), payslip adjustment (allowances/deductions/advance), mark-paid with optional salary expense transaction.
- Loans & investors: loan CRUD + repayments (balance, auto-close, overpay rejected); investor CRUD + investment/profit/loss/withdrawal entries with balance tracking.
- Assets: register CRUD + straight-line depreciation (`GET /assets/:id/depreciation?asOf=`).
- Warranty: registration (product warrantyMonths default, expiry computed), claims with status lifecycle; expired/void warranties reject claims.
- Production: BOM/recipes CRUD; production orders consume raw stock, add finished stock (rollback on insufficient stock), total/unit costing from raw costPrice.
- Notifications: in-app list/unread-count/mark-read/read-all; auto low-stock notification after sales and production (threshold per product or business, deduped while unread). No push.
- Business settings: `GET/PATCH /settings` (tax, currency, invoice prefix now used in sale invoice numbers, invoice template fields, low-stock threshold); write requires business.manage.
- New permissions: assets.manage, warranty.view/manage, production.view/manage, notifications.view.
- Tests: new `tests/phase4.test.js` (11 tests) incl. tenant isolation spot-checks; `npm test` → **45/45 passing** (34 existing + 11 new).
- Not built: online store, AI assistant, printing/PDF, push notifications, loan interest accrual, PDF payslips. Flutter UI for Phase 4 pending.
- Flutter Phase 4 screens (source, uncompiled): HRM (employees/attendance/leaves/payroll), loans & investors, assets, warranty + claims, production (BOMs + orders), notifications with More-tab unread badge, business settings. More tab Planned list reduced to online store, AI assistant, printing/PDF.
- Flutter final-phase screens (source, uncompiled): online store settings + orders (confirm/status), AI assistant chat with quick questions, invoice view + receipt text (copy works; share/print/PDF labelled as needing device plugins), POS manual barcode entry (camera scanning labelled as needing a device plugin, not faked). More tab has no Planned modules left.

## 2026-12-22 — Backend final phase (online store, AI assistant, printing data)
- Online store settings + public storefront catalog/orders (no auth, no cost-price leak, disabled store 404), merchant order management with confirm→COD sale conversion and stock decrement.
- Rule-based AI assistant `POST /ai/query` (today's sales, low stock, total due, top products, profit this month, stock of product); LLM provider env plug-in point, not wired.
- Invoice payload `GET /sales/:id/invoice` + thermal receipt text `GET /sales/:id/receipt` (32/48 char). No server PDF binary.
- Tests: `tests/final-phase.test.js` (11 tests); `npm test` → **56/56 passing**.
