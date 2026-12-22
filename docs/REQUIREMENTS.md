# Requirements

## Functional
1. **Accounts**: public registration, login, logout, password reset, profile; login on multiple Android devices concurrently; business data restored from cloud on login.
2. **Businesses**: a user may own multiple businesses and be a member of others; business setup wizard (name, type, currency, tax, logo).
3. **Roles & permissions**: Owner, Admin, Cashier, Staff; permission-based checks enforced server-side.
4. **Stores & warehouses**: multiple per business; stock tracked per location.
5. **POS/billing**: fast checkout, barcode scan, discounts, taxes, split payments, held bills, receipt printing, PDF invoices.
6. **Inventory**: products, categories, brands, units, barcodes, stock adjustments, transfers between warehouses/stores, low-stock alerts.
7. **Purchases**: purchase orders/invoices, purchase returns, supplier ledgers.
8. **Sales**: sales history, sales returns, quotations, due (credit) collection, customer ledgers.
9. **Accounting**: chart of accounts, bank/cash accounts, income, expenses, loans, investors.
10. **HRM**: employees, attendance, leave, payroll.
11. **Reports/analytics**: sales, profit, stock, ledger, tax reports; dashboard KPIs.
12. **Extras**: online store management, production management, assets, warranty, notifications, AI assistant, business settings.

## Non-Functional
- Strict tenant isolation: every business-owned record carries `businessId`; backend authorizes every request against membership + permission. Authentication alone is never sufficient.
- Cloud storage; environment-based config; Docker-ready backend; secure file storage; API documentation; automated tests.
- Android-first responsive UI; centralized design system; loading/empty/error/success states; accessibility.
- No Firebase as primary backend. No subscription/premium gating.

## Assumptions (not verified facts)
- Reference app workflows are the UX benchmark "where verifiable"; APK not yet available, so workflow details are provisional.
- Currency/tax defaults configurable per business; no single-country hardcoding.
- Offline mode is out of scope for Phase 1 unless later required (cloud-first per brief).
