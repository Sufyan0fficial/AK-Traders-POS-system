# Database Schema (Design — Not Yet Implemented)

MongoDB via Mongoose. All business-owned collections include `businessId` (indexed), `createdAt`, `updatedAt`, `createdBy`. Money stored as integer minor units + `currency` on business.

## Core / Tenancy
- **users**: name, email (unique), phone, passwordHash, avatarUrl, status.
- **businesses**: ownerId→users, name, type, currency, timezone, taxSettings, logoUrl, settings.
- **businessMemberships**: businessId, userId, role (owner/admin/cashier/staff), permissions[], status. Unique (businessId,userId).
- **stores**: businessId, name, address, phone.
- **warehouses**: businessId, name, address, isDefault.
- **refreshTokens/sessions**: userId, deviceInfo, tokenHash, expiresAt, revokedAt.

## Catalog & Inventory
- **categories, brands, units**: businessId, name (+ conversion factor for units).
- **products**: businessId, name, sku, barcode (unique per business), categoryId, brandId, unitId, costPrice, salePrice, taxRate, trackStock, imageUrl, warrantyMonths.
- **stockLevels**: businessId, productId, locationType (store/warehouse), locationId, quantity. Unique compound index.
- **stockMovements**: businessId, productId, locationId, type (sale/purchase/adjustment/transferIn/transferOut/return/production), quantityDelta, refType, refId.
- **stockTransfers**: businessId, fromLocationId, toLocationId, items[], status.

## Sales & Purchases
- **customers / suppliers**: businessId, name, phone, email, address, openingBalance, creditLimit.
- **sales**: businessId, storeId, invoiceNo (unique per business), customerId?, items[{productId,qty,price,discount,tax}], subtotal, discount, tax, total, paid, due, paymentMethod, status, cashierId.
- **saleReturns**, **quotations**, **purchases**, **purchaseReturns**: analogous structures.
- **payments**: businessId, partyType (customer/supplier), partyId, amount, method, accountId, refType/refId (due collection posts here).

## Accounting & HRM
- **accounts**: businessId, name, type (cash/bank), balance.
- **transactions**: businessId, accountId, type (income/expense/transfer/loan), category, amount, date, ref.
- **loans, investors**: businessId, party, principal, terms, balance.
- **employees**: businessId, userId?, name, designation, salary, joiningDate.
- **attendance**: businessId, employeeId, date, checkIn, checkOut, status.
- **leaves**: businessId, employeeId, from, to, type, status.
- **payrolls**: businessId, employeeId, period, gross, deductions, net, status.

## Misc
- **assets**, **warranties**, **productions** (BOM + orders), **notifications**, **auditLogs** (businessId, userId, action, entity, before/after).

## Indexing Rules
Compound `{businessId:1, ...}` on every query path; unique invoice numbers per business; text index on product name/barcode for POS search.
