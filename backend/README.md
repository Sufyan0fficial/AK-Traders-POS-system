# Multi-Business POS — Backend

Node.js + Express + MongoDB (Mongoose), JWT auth, role-based access control,
strict multi-tenant isolation (`businessId` scoping on every record/query).

## Run
```bash
cp .env.example .env   # set MONGODB_URI + JWT_SECRET
npm install
npm start              # http://localhost:4000  (GET /health)
npm test               # vitest + supertest + in-memory MongoDB
```

Docker:
```bash
docker build -t pos-backend .
docker run -p 4000:4000 -e MONGODB_URI=mongodb://host.docker.internal:27017/pos \
  -e JWT_SECRET=<secret> pos-backend
```

## Conventions
- Base path `/api/v1`. Errors: `{ error: { code, message, details? } }`.
- Auth: `Authorization: Bearer <accessToken>`; refresh tokens rotate and are
  stored hashed, one session per device (multi-device login).
- Business context: `X-Business-Id: <id>` header on all business-scoped routes.
  Non-members get 403; other businesses' record ids resolve to 404.
- **Money is integer minor units** (e.g. 1050 = 10.50). Product tax is
  `taxRateBps` (basis points, 1000 = 10%).

## Implemented endpoints
Auth (register/login/refresh/logout/me), businesses + members, stores,
warehouses, categories/brands/units, products (+ barcode lookup), inventory
levels/movements/adjustments, customers/suppliers (+ ledger), POS sales,
payments (due collection). See `../docs/API_DOCUMENTATION.md` for the full
planned surface; unbuilt modules are listed in `../PROJECT_STATUS.md`.
