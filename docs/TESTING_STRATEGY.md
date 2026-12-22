# Testing Strategy

- **Backend unit tests**: services, permission checks, money/stock calculations (Jest/Vitest).
- **Backend integration tests**: supertest against test MongoDB (in-memory or Docker); auth flows, CRUD, POS checkout totals, stock movement integrity.
- **Tenant-isolation tests (mandatory)**: for every module, business A cannot read/modify business B records; role matrix tests (Owner/Admin/Cashier/Staff).
- **Flutter tests**: widget tests for design-system components and forms; unit tests for state/bloc logic; golden tests for key screens where practical.
- **E2E/manual**: scripted Android flows — register → create business → add product → POS sale → due collection → report; multi-device login restore check.
- **CI**: lint + tests on every push; coverage tracked, not gamed.
- Results recorded in PROJECT_STATUS.md after each task.
