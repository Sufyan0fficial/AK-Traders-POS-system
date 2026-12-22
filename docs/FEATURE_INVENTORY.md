# Feature Inventory (Preliminary)

Status key: **Planned** = scoped, not implemented. **Backend done** = API implemented + tested, Flutter UI may still be pending. **Partial** = some sub-features done. Evidence column: user confirmed 2026-12-22 he has no reference APK/screens; built from spec.

| # | Module | Key features | Status | Evidence |
|---|--------|--------------|--------|----------|
| 1 | Authentication & account | Register, login, multi-device sessions, password reset, profile | Partial (password-reset email not configured) | Brief |
| 2 | Business setup | Create/switch business, memberships, invitations | Backend done (add-by-email members; no email invitations) | Brief |
| 3 | Dashboard | KPIs, sales chart, low stock, dues | Partial (KPI endpoint + app screen; no chart) | Brief |
| 4 | POS & billing | Cart, barcode, discounts, tax, split payment, hold bill, receipt | Partial (no split payment/hold bill/receipt printing) | Brief |
| 5 | Sales & sales returns | Invoice list/detail, returns, refunds | Backend done | Brief |
| 6 | Products & categories | CRUD, variants, images, pricing tiers | Partial (CRUD only; no variants/pricing tiers) | Brief |
| 7 | Brands & units | CRUD, unit conversion | Partial (CRUD; conversion not applied) | Brief |
| 8 | Barcode management | Generate/print labels, scan lookup | Partial (lookup endpoint only) | Brief |
| 9 | Inventory & adjustments | Stock per location, adjustment reasons, audit | Backend done | Brief |
| 10 | Warehouses & transfers | Locations, transfer orders, in-transit stock | Backend done (immediate transfer; no in-transit state) | Brief |
| 11 | Purchases & returns | PO, purchase invoice, returns | Backend done (purchase invoice + returns; no PO workflow) | Brief |
| 12 | Customers & suppliers | CRUD, groups, credit limits | Partial (CRUD + creditLimit field; no groups/enforcement) | Brief |
| 13 | Ledgers | Customer/supplier ledger, statements | Backend done (incl. purchases/returns) | Brief |
| 14 | Due collection | Due list, partial collection, reminders | Partial (collection + due report; no reminders) | Brief |
| 15 | Accounting | Journal, chart of accounts | Partial (income/expense/transfer transactions; no double-entry journal) | Brief |
| 16 | Accounts & bank | Cash/bank accounts, transfers, reconciliation | Partial (accounts + transfers + balances; no reconciliation) | Brief |
| 17 | Income & expenses | Categories, recurring entries | Partial (categories; no recurring) | Brief |
| 18 | Loans & investors | Loan accounts, investor shares/profit | Backend done (repayments; profit/loss/withdrawal entries; no interest accrual) | Brief |
| 19 | HRM / employees | Employee records, documents | Backend done (CRUD; no document uploads) | Brief |
| 20 | Attendance & leave | Check-in/out, leave requests/approval | Backend done | Brief |
| 21 | Payroll | Salary structure, payslips, advances | Backend done (generate/adjust/pay + salary expense; no PDF payslip) | Brief |
| 22 | Reports & analytics | Sales/profit/stock/tax reports, export | Partial (dashboard/sales/profit/stock/due; no tax report/export) | Brief |
| 23 | Online store | Storefront settings, online orders | Backend done (public catalog no cost leak, public orders, confirm→COD sale + stock; no payments/shipping integration) | Brief |
| 24 | Production | BOM/recipes, production orders, costing | Backend done (BOM, stock consume/add, unit costing) | Brief |
| 25 | Assets | Asset register, depreciation | Backend done (straight-line depreciation) | Brief |
| 26 | Warranty | Warranty registration, claims | Backend done (register, claims lifecycle) | Brief |
| 27 | Quotations | Quote → sale conversion | Backend done | Brief |
| 28 | Notifications | In-app + push (low stock, dues, approvals) | Partial (in-app list/read + auto low-stock on sale/production; no push, no due reminders) | Brief |
| 29 | AI assistant | Natural-language queries over business data | Backend done (rule-based intents: today sales, low stock, due, top products, profit, stock-of-product; LLM provider plug-in via env, not wired) | Brief |
| 30 | Printing & PDF | Thermal receipts, A4 PDF invoices | Partial (invoice payload + 32/48-char thermal text endpoints; no server PDF binary / printer integration) | Brief |
| 31 | Business settings | Tax, currency, invoice template, roles | Backend done (GET/PATCH /settings: tax, currency, invoice prefix applied to sales, invoice template fields, low-stock threshold) | Brief |

Phase 4 backend (2026-12-22) implemented HRM/attendance/leave/payroll, loans/investors, assets, warranty, production, in-app notifications, and business settings (API + tests; Flutter UI pending). Final backend phase (2026-12-22) implemented online store, rule-based AI assistant, and invoice/receipt data endpoints (56/56 tests).
