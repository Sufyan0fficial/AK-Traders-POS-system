# API Documentation (Design — Not Yet Implemented)

Base: `/api/v1`. JSON. Auth: `Authorization: Bearer <accessToken>`. Business context: `X-Business-Id` header (validated against membership) or path param. Errors: `{ error: { code, message, details? } }`. Pagination: `?page&limit`, response `{ data, meta: { page, limit, total } }`.

## Auth
- `POST /auth/register` {name,email,password} → user + tokens
- `POST /auth/login` {email,password,deviceInfo} → tokens (multi-device allowed)
- `POST /auth/refresh`, `POST /auth/logout`, `POST /auth/forgot-password`, `GET /auth/me`

## Businesses & Membership
- `POST /businesses`, `GET /businesses` (mine), `GET/PATCH /businesses/:id`
- `GET/POST /businesses/:id/members`, `PATCH/DELETE /businesses/:id/members/:userId`
- `GET/POST /stores`, `GET/POST /warehouses` (+ PATCH/DELETE)

## Catalog & Inventory
- CRUD `/categories`, `/brands`, `/units`, `/products` (search `?q=`, barcode lookup `GET /products/barcode/:code`)
- `GET /inventory` (levels by location), `POST /inventory/adjustments`, `POST /inventory/transfers`

## Sales & Purchases
- `POST /sales` (POS checkout), `GET /sales`, `GET /sales/:id`, `POST /sales/:id/returns`
- CRUD `/quotations` (+ `POST /quotations/:id/convert`)
- `POST /purchases`, `GET /purchases`, `POST /purchases/:id/returns`
- CRUD `/customers`, `/suppliers`; `GET /customers/:id/ledger`, `POST /payments` (due collection)

## Accounting, HRM, Reports
- CRUD `/accounts`, `/transactions` (income/expense), `/loans`, `/investors`
- CRUD `/employees`, `/attendance`, `/leaves`, `/payrolls`
- `GET /reports/dashboard`, `/reports/sales`, `/reports/profit`, `/reports/stock`, `/reports/tax`
- `/assets`, `/warranties`, `/productions`, `/notifications`, `/settings`

Full request/response schemas will be maintained as OpenAPI alongside implementation; endpoints above are planned, not live.
