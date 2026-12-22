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
| 18 | Loans & investors | Loan accounts, investor shares/profit | Planned | Brief |
| 19 | HRM / employees | Employee records, documents | Planned | Brief |
| 20 | Attendance & leave | Check-in/out, leave requests/approval | Planned | Brief |
| 21 | Payroll | Salary structure, payslips, advances | Planned | Brief |
| 22 | Reports & analytics | Sales/profit/stock/tax reports, export | Partial (dashboard/sales/profit/stock/due; no tax report/export) | Brief |
| 23 | Online store | Storefront settings, online orders | Planned | Brief |
| 24 | Production | BOM/recipes, production orders, costing | Planned | Brief |
| 25 | Assets | Asset register, depreciation | Planned | Brief |
| 26 | Warranty | Warranty registration, claims | Planned | Brief |
| 27 | Quotations | Quote → sale conversion | Backend done | Brief |
| 28 | Notifications | In-app + push (low stock, dues, approvals) | Planned | Brief |
| 29 | AI assistant | Natural-language queries over business data | Planned | Brief |
| 30 | Printing & PDF | Thermal receipts, A4 PDF invoices | Planned | Brief |
| 31 | Business settings | Tax, currency, invoice template, roles | Partial (currency/tax fields, roles; no invoice template) | Brief |

Rows not listed as done/partial (loans/investors, HRM, attendance/leave, payroll, online store, production, assets, warranty, notifications, AI assistant, printing/PDF) remain Planned — not implemented.
