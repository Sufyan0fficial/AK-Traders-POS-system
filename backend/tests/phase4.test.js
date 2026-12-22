import { describe, it, expect, beforeAll, afterAll } from "vitest";
import request from "supertest";
import mongoose from "mongoose";
import { MongoMemoryServer } from "mongodb-memory-server";
import { createApp } from "../src/app.js";

let mongo, app;
const api = () => request(app);
const auth = (t) => ({ Authorization: `Bearer ${t}` });
const biz = (t, id) => ({ ...auth(t), "X-Business-Id": id });

async function register(email, name = "User") {
  const res = await api().post("/api/v1/auth/register")
    .send({ name, email, password: "secret123" });
  expect(res.status).toBe(201);
  return res.body;
}

let owner, other, cashier, business, otherBiz, warehouse;
let employee, rawProduct, finishedProduct, customer, account;
const H = () => biz(owner.accessToken, business._id);
const HO = () => biz(other.accessToken, otherBiz._id);
const HC = () => biz(cashier.accessToken, business._id);

beforeAll(async () => {
  mongo = await MongoMemoryServer.create();
  await mongoose.connect(mongo.getUri());
  app = createApp();
  owner = await register("owner@p4.example.com", "Owner");
  other = await register("other@p4.example.com", "Other");
  cashier = await register("cashier@p4.example.com", "Cashier");
  const a = await api().post("/api/v1/businesses").set(auth(owner.accessToken))
    .send({ name: "Phase4 Mart", currency: "PKR" });
  business = a.body.business; warehouse = a.body.warehouse;
  const b = await api().post("/api/v1/businesses").set(auth(other.accessToken))
    .send({ name: "Other Biz" });
  otherBiz = b.body.business;
  await api().post(`/api/v1/businesses/${business._id}/members`)
    .set(auth(owner.accessToken))
    .send({ email: "cashier@p4.example.com", role: "cashier" });

  customer = (await api().post("/api/v1/customers").set(H()).send({ name: "Cust" })).body.data;
  rawProduct = (await api().post("/api/v1/products").set(H()).send({
    name: "Raw Flour", costPrice: 1000, salePrice: 2000, warrantyMonths: 12,
  })).body.data;
  finishedProduct = (await api().post("/api/v1/products").set(H()).send({
    name: "Bread", costPrice: 0, salePrice: 5000,
  })).body.data;
  account = (await api().post("/api/v1/accounts").set(H())
    .send({ name: "Cash", openingBalance: 10000000 })).body.data;
  // Stock raw material: 100 units
  await api().post("/api/v1/inventory/adjustments").set(H()).send({
    productId: rawProduct._id, locationType: "warehouse",
    locationId: warehouse._id, quantityDelta: 100, reason: "opening",
  });
});

afterAll(async () => { await mongoose.disconnect(); await mongo.stop(); });

describe("HRM", () => {
  it("employee CRUD + cashier denied", async () => {
    const res = await api().post("/api/v1/employees").set(H()).send({
      name: "Ali Khan", designation: "Cashier", baseSalary: 5000000,
    });
    expect(res.status).toBe(201);
    employee = res.body.data;
    const denied = await api().get("/api/v1/employees").set(HC());
    expect(denied.status).toBe(403);
    const cross = await api().get(`/api/v1/employees/${employee._id}`).set(HO());
    expect(cross.status).toBe(404); // tenant isolation
  });

  it("attendance check-in/out, duplicate rejected, daily list", async () => {
    const date = "2026-12-22";
    const inRes = await api().post("/api/v1/attendance/check-in").set(H())
      .send({ employeeId: employee._id, date });
    expect(inRes.status).toBe(201);
    const dup = await api().post("/api/v1/attendance/check-in").set(H())
      .send({ employeeId: employee._id, date });
    expect(dup.status).toBe(409);
    const out = await api().post("/api/v1/attendance/check-out").set(H())
      .send({ employeeId: employee._id, date });
    expect(out.status).toBe(200);
    expect(out.body.data.checkOut).toBeTruthy();
    const list = await api().get(`/api/v1/attendance?date=${date}`).set(H());
    expect(list.body.data).toHaveLength(1);
  });

  it("leave request approve + reject flow", async () => {
    const mk = () => api().post("/api/v1/leaves").set(H()).send({
      employeeId: employee._id,
      fromDate: "2026-12-25T00:00:00.000Z", toDate: "2026-12-26T00:00:00.000Z",
      reason: "family",
    });
    const l1 = (await mk()).body.data;
    const approved = await api().post(`/api/v1/leaves/${l1._id}/approve`).set(H()).send({});
    expect(approved.body.data.status).toBe("approved");
    const again = await api().post(`/api/v1/leaves/${l1._id}/reject`).set(H()).send({});
    expect(again.status).toBe(409);
    const l2 = (await mk()).body.data;
    const rejected = await api().post(`/api/v1/leaves/${l2._id}/reject`).set(H()).send({});
    expect(rejected.body.data.status).toBe("rejected");
  });

  it("payroll generate (idempotent), adjust, pay with expense transaction", async () => {
    const period = {
      periodStart: "2026-12-01T00:00:00.000Z", periodEnd: "2026-12-31T00:00:00.000Z",
    };
    const gen = await api().post("/api/v1/payrolls/generate").set(H()).send(period);
    expect(gen.status).toBe(201);
    expect(gen.body.data).toHaveLength(1);
    const payroll = gen.body.data[0];
    expect(payroll.gross).toBe(5000000);
    expect(payroll.net).toBe(5000000);
    const gen2 = await api().post("/api/v1/payrolls/generate").set(H()).send(period);
    expect(gen2.body.data).toHaveLength(0);
    expect(gen2.body.skippedEmployeeIds).toHaveLength(1);

    const adj = await api().patch(`/api/v1/payrolls/${payroll._id}`).set(H())
      .send({ allowances: 200000, deductions: 100000, advance: 50000 });
    expect(adj.body.data.net).toBe(5050000);

    const balBefore = (await api().get(`/api/v1/accounts/${account._id}`).set(H())).body.data.balance;
    const paid = await api().post(`/api/v1/payrolls/${payroll._id}/pay`).set(H())
      .send({ accountId: account._id });
    expect(paid.status).toBe(200);
    expect(paid.body.data.status).toBe("paid");
    expect(paid.body.transaction.category).toBe("salary");
    expect(paid.body.transaction.amount).toBe(5050000);
    const balAfter = (await api().get(`/api/v1/accounts/${account._id}`).set(H())).body.data.balance;
    expect(balBefore - balAfter).toBe(5050000);
    const repay = await api().post(`/api/v1/payrolls/${payroll._id}/pay`).set(H()).send({});
    expect(repay.status).toBe(409);
  });
});

describe("loans & investors", () => {
  it("loan repayment reduces balance and closes; overpay rejected; isolation", async () => {
    const loan = (await api().post("/api/v1/loans").set(H()).send({
      lenderName: "Bank Alfalah", principal: 1000000, interestRateBps: 1200,
    })).body.data;
    expect(loan.balance).toBe(1000000);
    const over = await api().post(`/api/v1/loans/${loan._id}/repayments`).set(H())
      .send({ amount: 1000001 });
    expect(over.status).toBe(400);
    const r1 = await api().post(`/api/v1/loans/${loan._id}/repayments`).set(H())
      .send({ amount: 400000 });
    expect(r1.body.loan.balance).toBe(600000);
    const r2 = await api().post(`/api/v1/loans/${loan._id}/repayments`).set(H())
      .send({ amount: 600000 });
    expect(r2.body.loan.balance).toBe(0);
    expect(r2.body.loan.status).toBe("closed");
    const list = await api().get(`/api/v1/loans/${loan._id}/repayments`).set(H());
    expect(list.body.data).toHaveLength(2);
    const cross = await api().get(`/api/v1/loans/${loan._id}`).set(HO());
    expect(cross.status).toBe(404);
  });

  it("investor profit/loss/withdrawal entries track balance", async () => {
    const inv = (await api().post("/api/v1/investors").set(H()).send({
      name: "Investor One", investmentAmount: 2000000, sharePercentBps: 2500,
    })).body.data;
    expect(inv.balance).toBe(2000000);
    const profit = await api().post(`/api/v1/investors/${inv._id}/entries`).set(H())
      .send({ type: "profit", amount: 100000, note: "Dec share" });
    expect(profit.body.investor.balance).toBe(2100000);
    const loss = await api().post(`/api/v1/investors/${inv._id}/entries`).set(H())
      .send({ type: "loss", amount: 50000 });
    expect(loss.body.investor.balance).toBe(2050000);
    const tooMuch = await api().post(`/api/v1/investors/${inv._id}/entries`).set(H())
      .send({ type: "withdrawal", amount: 99999999 });
    expect(tooMuch.status).toBe(400);
    const entries = await api().get(`/api/v1/investors/${inv._id}/entries`).set(H());
    expect(entries.body.data.length).toBe(3); // investment + profit + loss
    const cross = await api().get(`/api/v1/investors/${inv._id}`).set(HO());
    expect(cross.status).toBe(404);
  });
});

describe("assets", () => {
  it("straight-line depreciation calculation", async () => {
    const asset = (await api().post("/api/v1/assets").set(H()).send({
      name: "Delivery Van", purchaseCost: 1200000, salvageValue: 0,
      usefulLifeMonths: 12, purchaseDate: "2026-01-15T00:00:00.000Z",
    })).body.data;
    const res = await api()
      .get(`/api/v1/assets/${asset._id}/depreciation?asOf=2026-07-15T00:00:00.000Z`).set(H());
    expect(res.status).toBe(200);
    const d = res.body.data.depreciation;
    expect(d.monthlyDepreciation).toBe(100000);
    expect(d.monthsElapsed).toBe(6);
    expect(d.accumulatedDepreciation).toBe(600000);
    expect(d.bookValue).toBe(600000);
    const cross = await api().get(`/api/v1/assets/${asset._id}`).set(HO());
    expect(cross.status).toBe(404);
  });
});

describe("warranty", () => {
  it("register from product warrantyMonths, claim lifecycle, expired rejected", async () => {
    const w = (await api().post("/api/v1/warranties").set(H()).send({
      productId: rawProduct._id, customerId: customer._id, serialNumber: "SN-1",
    })).body.data;
    expect(w.months).toBe(12);
    expect(w.status).toBe("active");
    expect(new Date(w.expiryDate) > new Date()).toBe(true);

    const claim = (await api().post(`/api/v1/warranties/${w._id}/claims`).set(H())
      .send({ issue: "Not working" })).body.data;
    expect(claim.status).toBe("open");
    const resolved = await api().patch(`/api/v1/warranty-claims/${claim._id}`).set(H())
      .send({ status: "resolved", resolution: "Replaced" });
    expect(resolved.body.data.status).toBe("resolved");

    const expired = (await api().post("/api/v1/warranties").set(H()).send({
      productId: rawProduct._id, months: 1,
      startDate: "2020-01-01T00:00:00.000Z",
    })).body.data;
    expect(expired.status).toBe("expired");
    const badClaim = await api().post(`/api/v1/warranties/${expired._id}/claims`).set(H())
      .send({ issue: "late" });
    expect(badClaim.status).toBe(409);
    const cross = await api().get(`/api/v1/warranties/${w._id}`).set(HO());
    expect(cross.status).toBe(404);
  });
});

describe("production", () => {
  it("BOM + production order consumes raw, adds finished, costing", async () => {
    const bom = (await api().post("/api/v1/boms").set(H()).send({
      name: "Bread recipe", finishedProductId: finishedProduct._id,
      outputQty: 1, items: [{ productId: rawProduct._id, qty: 2 }],
    })).body.data;
    expect(bom._id).toBeTruthy();

    const order = await api().post("/api/v1/production-orders").set(H())
      .send({ bomId: bom._id, qty: 10 });
    expect(order.status).toBe(201);
    expect(order.body.data.totalCost).toBe(20000); // 20 raw * 1000
    expect(order.body.data.unitCost).toBe(2000);

    const rawStock = await api()
      .get(`/api/v1/inventory?productId=${rawProduct._id}&locationId=${warehouse._id}`).set(H());
    expect(rawStock.body.data[0].quantity).toBe(80);
    const finStock = await api()
      .get(`/api/v1/inventory?productId=${finishedProduct._id}&locationId=${warehouse._id}`).set(H());
    expect(finStock.body.data[0].quantity).toBe(10);

    const tooMuch = await api().post("/api/v1/production-orders").set(H())
      .send({ bomId: bom._id, qty: 1000 });
    expect(tooMuch.status).toBe(409); // insufficient raw stock
    const rawAfter = await api()
      .get(`/api/v1/inventory?productId=${rawProduct._id}&locationId=${warehouse._id}`).set(H());
    expect(rawAfter.body.data[0].quantity).toBe(80); // unchanged after rollback
    const cross = await api().get(`/api/v1/boms/${bom._id}`).set(HO());
    expect(cross.status).toBe(404);
  });
});

describe("notifications & settings", () => {
  it("low stock notification auto-created after sale, mark read", async () => {
    // Finished product stock is 10; threshold default 5. Sell 6 -> 4 left.
    const sale = await api().post("/api/v1/sales").set(H()).send({
      items: [{ productId: finishedProduct._id, qty: 6 }], paid: 30000,
    });
    expect(sale.status).toBe(201);
    const list = await api().get("/api/v1/notifications?unread=true").set(H());
    const low = list.body.data.find((n) => n.type === "low_stock");
    expect(low).toBeTruthy();
    expect(list.body.unreadCount).toBeGreaterThanOrEqual(1);

    const read = await api().patch(`/api/v1/notifications/${low._id}/read`).set(H()).send({});
    expect(read.body.data.isRead).toBe(true);
    // Selling more while a new unread does not exist creates another;
    // but duplicate unread for same product is suppressed.
    await api().post("/api/v1/sales").set(H()).send({
      items: [{ productId: finishedProduct._id, qty: 1 }], paid: 5000,
    });
    await api().post("/api/v1/sales").set(H()).send({
      items: [{ productId: finishedProduct._id, qty: 1 }], paid: 5000,
    });
    const unread = await api().get("/api/v1/notifications/unread-count").set(H());
    expect(unread.body.data.unreadCount).toBe(1);
    const crossList = await api().get("/api/v1/notifications").set(HO());
    expect(crossList.body.data).toHaveLength(0); // isolation
    const readAll = await api().post("/api/v1/notifications/read-all").set(H()).send({});
    expect(readAll.body.data.markedRead).toBe(1);
  });

  it("business settings read/update; invoice prefix applies to sales", async () => {
    const before = await api().get("/api/v1/settings").set(H());
    expect(before.body.data.currency).toBe("PKR");
    expect(before.body.data.invoicePrefix).toBe("INV-");
    const denied = await api().patch("/api/v1/settings").set(HC())
      .send({ invoicePrefix: "AK-" });
    expect(denied.status).toBe(403); // cashier lacks business.manage
    const upd = await api().patch("/api/v1/settings").set(H()).send({
      invoicePrefix: "AK-", lowStockThreshold: 3,
      taxSettings: { defaultRateBps: 500 },
      invoiceTemplate: { header: "AK Traders", footer: "Thank you" },
    });
    expect(upd.status).toBe(200);
    expect(upd.body.data.invoicePrefix).toBe("AK-");
    expect(upd.body.data.invoiceTemplate.header).toBe("AK Traders");
    const sale = await api().post("/api/v1/sales").set(H()).send({
      items: [{ productId: rawProduct._id, qty: 1 }], paid: 2000,
    });
    expect(sale.body.data.invoiceNo).toMatch(/^AK-\d{6}$/);
  });
});
