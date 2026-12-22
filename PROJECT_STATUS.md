# Project Status

**Current phase:** Phase 3 backend modules built & tested (34/34); Flutter app source written (uncompiled), app UI for Phase 3 modules not yet built. The project is **not** complete; many modules remain planned (see below).

## Completed
- Workspace inspection (2026-12-22): no existing POS code; **reference APK not found** anywhere in `~/workspace`.
- Project structure created: `multi-business-pos/docs/`, `multi-business-pos/reference/apk/`.
- Documentation set authored (13 docs + this file): overview, requirements, preliminary feature inventory (31 modules), APK analysis (blocked on files), UI/UX + design system, system architecture, database schema design, API design, auth/RBAC, security, roadmap, testing strategy, changelog.

## Pending
- First end-to-end run on the user's machine: backend against a real MongoDB + Flutter app compile/run (app source is uncompiled — see Flutter App section below).
- Flutter UI for Phase 3 modules (purchases, returns, transfers, quotations, accounting, reports screens) — backend APIs ready.
- Remaining planned modules: HRM/payroll, loans/investors, production, online store, assets, warranty, notifications, AI assistant, printing/PDF — see FEATURE_INVENTORY.md.

## Blocked
- Nothing blocked. Reference APK analysis was dropped 2026-12-22: the user confirmed he has no reference APK or screens and directed development from the spec alone, so UX workflows are our own design, not verified against a reference.

## Current Architecture
Flutter (Android-first) → REST API (Node/Express, JWT, RBAC) → MongoDB (Mongoose). Multi-tenant: User ↔ BusinessMembership ↔ Business; every business record scoped by `businessId`; stores/warehouses per business. No Firebase, no subscription/premium locks.

## Files Created/Modified
- `docs/PROJECT_OVERVIEW.md`, `docs/REQUIREMENTS.md`, `docs/FEATURE_INVENTORY.md`, `docs/APK_ANALYSIS.md`, `docs/UI_UX_SPECIFICATION.md`, `docs/SYSTEM_ARCHITECTURE.md`, `docs/DATABASE_SCHEMA.md`, `docs/API_DOCUMENTATION.md`, `docs/AUTHENTICATION_AND_RBAC.md`, `docs/SECURITY.md`, `docs/DEVELOPMENT_ROADMAP.md`, `docs/TESTING_STRATEGY.md`, `docs/CHANGELOG.md`, `PROJECT_STATUS.md`

## Dependencies Added
Backend and Flutter dependencies are listed in the Backend and Flutter App sections below.

## Tests Executed
Backend: `npm test` → 45/45 passing (16 core + 18 Phase 3 + 11 Phase 4 tests). Flutter app: none — no Dart toolchain in this environment; brace-balance check only.

## Known Issues
- Flutter app uncompiled until first run on the user's machine. Offline-mode requirement undecided (assumed out of Phase 1). See Backend section for backend limitations.

## Next Recommended Task
Run backend against a real MongoDB (local/Atlas) + Flutter app end-to-end on the user's machine and report errors; then Phase 3 modules (purchases, transfers, quotations, accounting, reports suite) on the user's go-ahead. Code is pushed to https://github.com/Sufyan0fficial/AK-Traders-POS-system (main).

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

## Flutter App — Phase 3 Screens (2026-12-22, later same day)
- Added (source only, still **uncompiled** — no Flutter/Dart in this environment), wired to the documented API contract: Purchases list + create (supplier picker, line items at cost price, discount/tax, paid/due); Suppliers list/search/add + ledger + pay-supplier; sale-return flow from Sales history (tap invoice → item quantities + refund → `POST /sales/:id/returns`); Stock transfer (store/warehouse locations from `/stores` + `/warehouses`, items → `POST /inventory/transfers`); Quotations list/create/convert-to-sale; Accounting (cash/bank accounts + balances, income/expense list with filter + add); Reports (sales/profit/stock summaries as KPI cards + rows). Every screen has loading/empty/error/success states.
- New files: `app/lib/features/purchases/purchases_screen.dart`, `suppliers/suppliers_screen.dart`, `sales/sale_return_screen.dart`, `inventory/transfer_screen.dart`, `quotations/quotations_screen.dart`, `accounting/accounting_screen.dart`, `reports/reports_screen.dart`, `app/lib/shared/widgets/document_items_editor.dart` (shared line-items editor). Models added (`Supplier`, `Purchase`, `Quotation`, `DocumentItem`, `StockLocation`, `Account`, `TransactionEntry`, `ReportSummary`; `Sale.items`) and services (`SupplierService`, `PurchaseService`, `QuotationService`, `TransferService`, `AccountingService`, `ReportsService`, sale detail/return) in existing style; exposed via `AppState`. More tab now navigates to all of the above.
- Still Planned in app (honestly marked in More tab): HRM/attendance/payroll, loans & investors, production, online store, AI assistant, printing/PDF, business settings; also barcode scanning, notifications, assets, warranty.
- Checks: brace-balance + import-resolution sanity pass on all 27 Dart files (~6,500 lines). No analyzer/compiler run possible here; backend endpoints for these screens were being added in parallel, so parsers are defensive about response shapes.

## Backend Phase 3 (2026-12-22)
- Added: purchases + purchase returns (supplier due/ledger, cost-price update), sale returns (stock back, due/refund split), stock transfers between stores/warehouses, quotations + convert-to-sale, accounting (cash/bank accounts, income/expense/transfer transactions, maintained balances), reports (sales by day, profit, stock value, dues) with date filters.
- New models: Purchase, PurchaseReturn, SaleReturn, StockTransfer, Quotation, Account, Transaction. Shared helpers in `src/modules/helpers.js`; sales creation extracted to `createSaleRecord` for quotation conversion.
- Tests: `tests/modules.test.js` 18 new tests (incl. tenant isolation for purchases/accounting, cashier RBAC); full suite **34/34 passing**.
- Known limitations: profit COGS uses current product costPrice (no historical cost layers); transfers are immediate (no in-transit state); accounting is single-entry income/expense (no double-entry journal/reconciliation); returns use compensating rollback, not Mongo transactions; Flutter screens for these modules not built yet.
- Next recommended task: Flutter UI for Phase 3 modules + first end-to-end run on user's machine; then HRM/loans/etc. on go-ahead.

## Backend Phase 4 (2026-12-22)
- Added: HRM (employees CRUD; attendance check-in/out + daily list; leave requests + approve/reject; payroll generate-per-period idempotent, adjust allowances/deductions/advance, payslip detail, mark paid with optional salary expense transaction debiting an account); loans (CRUD, repayments, balance/close, overpay rejected) + investors (CRUD, investment/profit/loss/withdrawal entries, balance tracking); assets register + straight-line depreciation endpoint (`?asOf=`); warranty registration (defaults to product warrantyMonths, expiry computed) + claims lifecycle (expired/void claims rejected); production (BOM/recipes, production orders consuming raw stock and adding finished stock with rollback, total/unit costing); in-app notifications (list/unread/mark-read/read-all, auto low-stock after sales and production, deduped while unread); business settings (`GET/PATCH /settings`: tax, currency, invoice prefix — now applied to sale invoice numbers, invoice template fields, low-stock threshold).
- New models: Employee, Attendance, LeaveRequest, Payroll, Loan, LoanRepayment, Investor, InvestorEntry, Asset, Warranty, WarrantyClaim, Bom, ProductionOrder, Notification. New permissions: assets.manage, warranty.view/manage, production.view/manage, notifications.view (owner/admin full; cashier warranty.view+notifications.view; staff +production.view). Business gained invoicePrefix/invoiceTemplate/lowStockThreshold; Product gained lowStockThreshold override.
- Tests: `tests/phase4.test.js` 11 new tests incl. tenant-isolation spot-checks per module and cashier RBAC denials; full suite **45/45 passing**.
- Known limitations: no interest accrual on loans; depreciation computed on demand, not posted to accounting; payroll has no PDF payslip, tax withholding, or attendance-based proration; notifications in-app only (no push/due reminders); production uses current raw costPrice and single-location orders; Flutter UI for Phase 4 modules not built yet.
- Still Planned (next phase): online store, AI assistant, printing/PDF.

## Flutter App — Phase 4 Screens (2026-12-22, later same day)
- Added (source only, still **uncompiled** — no Flutter/Dart in this environment), aligned to the landed Phase 4 backend contract: HRM (tabs: employees list/add with baseSalary; today's attendance with check-in/out; leave list/request/approve/reject; payroll list for current period, generate, mark paid), Loans & investors (loans list/add/repay via `/loans/:id/repayments`; investors list/add with share % → bps, payout via withdrawal entry), Assets (list with total value, add), Warranty (list with expired highlighting, register via product/customer pickers + months, file claim), Production (BOM/recipe list + create with component editor; production orders list + create from BOM), Notifications (list, tap mark-read, mark-all-read, unread badge count in More tab), Business settings (currency, default tax rate, invoice prefix, phone/address via `GET/PATCH /settings`; currency change reflected app-wide).
- New files: `app/lib/features/hrm/hrm_screen.dart`, `loans/loans_screen.dart`, `assets/assets_screen.dart`, `warranty/warranty_screen.dart`, `production/production_screen.dart`, `notifications/notifications_screen.dart`, `settings/business_settings_screen.dart`. Models added (`Employee`, `AttendanceRecord`, `LeaveRequest`, `Payroll`, `Loan`, `Investor`, `Asset`, `Warranty`, `Bom`, `ProductionOrder`, `AppNotification`, `BusinessSettings`) and services (`HrmService`, `LoansService`, `AssetsService`, `WarrantyService`, `ProductionService`, `NotificationsService`, `SettingsService`) in existing style; exposed via `AppState`. More tab now navigates to all of the above with an unread-notifications badge.
- Still Planned in app (honestly marked in More tab): online store, AI assistant, printing/PDF invoices; also barcode scanning and push notifications.
- Checks: brace-balance + import-resolution sanity pass on all 34 Dart files (~10,200 lines). No analyzer/compiler run possible here.
