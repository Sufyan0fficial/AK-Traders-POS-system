import express from "express";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import helmet from "helmet";
import cors from "cors";
import { env } from "./config/env.js";
import { errorHandler, notFoundHandler } from "./middleware/errorHandler.js";
import authRoutes from "./modules/auth.routes.js";
import businessesRoutes from "./modules/businesses.routes.js";
import {
  storesRouter, warehousesRouter, categoriesRouter, brandsRouter, unitsRouter,
} from "./modules/catalog.routes.js";
import productsRoutes from "./modules/products.routes.js";
import inventoryRoutes from "./modules/inventory.routes.js";
import { customersRouter, suppliersRouter } from "./modules/parties.routes.js";
import salesRoutes from "./modules/sales.routes.js";
import paymentsRoutes from "./modules/payments.routes.js";
import reportsRoutes from "./modules/reports.routes.js";
import purchasesRoutes from "./modules/purchases.routes.js";
import returnsRoutes from "./modules/returns.routes.js";
import quotationsRoutes from "./modules/quotations.routes.js";
import { accountsRouter, transactionsRouter } from "./modules/accounting.routes.js";
import { employeesRouter, attendanceRouter, leavesRouter, payrollsRouter } from "./modules/hrm.routes.js";
import { loansRouter, investorsRouter } from "./modules/finance.routes.js";
import { assetsRouter } from "./modules/assets.routes.js";
import { warrantiesRouter, warrantyClaimsRouter } from "./modules/warranty.routes.js";
import { bomsRouter, productionRouter } from "./modules/production.routes.js";
import { notificationsRouter, settingsRouter } from "./modules/notifications.routes.js";
import { onlineStoreRouter, onlineOrdersRouter, publicStoreRouter } from "./modules/online-store.routes.js";
import aiRoutes from "./modules/ai.routes.js";
import printingRoutes from "./modules/printing.routes.js";

export function createApp() {
  const app = express();
  app.use(helmet({ contentSecurityPolicy: false })); // Flutter web needs inline scripts
  app.use(cors({
    origin: env.corsOrigins.includes("*") ? true : env.corsOrigins,
  }));
  app.use(express.json({ limit: "2mb" }));

  app.get("/health", (_req, res) => res.json({ ok: true }));

  const api = express.Router();
  api.use("/auth", authRoutes);
  api.use("/businesses", businessesRoutes);
  api.use("/stores", storesRouter);
  api.use("/warehouses", warehousesRouter);
  api.use("/categories", categoriesRouter);
  api.use("/brands", brandsRouter);
  api.use("/units", unitsRouter);
  api.use("/products", productsRoutes);
  api.use("/inventory", inventoryRoutes);
  api.use("/customers", customersRouter);
  api.use("/suppliers", suppliersRouter);
  api.use("/sales", salesRoutes);
  api.use("/payments", paymentsRoutes);
  api.use("/reports", reportsRoutes);
  api.use("/purchases", purchasesRoutes);
  api.use("/quotations", quotationsRoutes);
  api.use("/accounts", accountsRouter);
  api.use("/transactions", transactionsRouter);
  api.use("/employees", employeesRouter);
  api.use("/attendance", attendanceRouter);
  api.use("/leaves", leavesRouter);
  api.use("/payrolls", payrollsRouter);
  api.use("/loans", loansRouter);
  api.use("/investors", investorsRouter);
  api.use("/assets", assetsRouter);
  api.use("/warranties", warrantiesRouter);
  api.use("/warranty-claims", warrantyClaimsRouter);
  api.use("/boms", bomsRouter);
  api.use("/production-orders", productionRouter);
  api.use("/notifications", notificationsRouter);
  api.use("/settings", settingsRouter);
  api.use("/online-store", onlineStoreRouter);
  api.use("/online-orders", onlineOrdersRouter);
  api.use("/ai", aiRoutes);
  api.use("/sales", printingRoutes); // /sales/:id/invoice, /sales/:id/receipt
  api.use("/public", publicStoreRouter); // no auth: storefront catalog + orders
  api.use("/", returnsRoutes); // /sales/:id/returns, /sale-returns
  app.use("/api/v1", api);

  // Serve the Flutter web build (same origin as the API) when present.
  const here = path.dirname(fileURLToPath(import.meta.url));
  const webDir = [path.join(here, "../public"), path.join(here, "../../app/build/web")]
    .find((d) => fs.existsSync(path.join(d, "index.html")));
  if (webDir) {
    app.use(express.static(webDir));
    app.get(/^(?!\/api\/|\/health).*/, (_req, res) =>
      res.sendFile(path.join(webDir, "index.html"))
    );
  }

  app.use(notFoundHandler);
  app.use(errorHandler);
  return app;
}
