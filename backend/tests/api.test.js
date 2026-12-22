import { describe, it, expect, beforeAll, afterAll } from "vitest";
import request from "supertest";
import mongoose from "mongoose";
import { MongoMemoryServer } from "mongodb-memory-server";
import { createApp } from "../src/app.js";

let mongo, app;
const api = () => request(app);

async function register(email, name = "User") {
  const res = await api().post("/api/v1/auth/register")
    .send({ name, email, password: "secret123", deviceInfo: "test-phone" });
  expect(res.status).toBe(201);
  return res.body;
}
const auth = (t) => ({ Authorization: `Bearer ${t}` });
const biz = (t, id) => ({ ...auth(t), "X-Business-Id": id });

let ownerA, ownerB, cashier, bizA, bizB, productA, customerA, warehouseA;

beforeAll(async () => {
  mongo = await MongoMemoryServer.create();
  await mongoose.connect(mongo.getUri());
  app = createApp();

  ownerA = await register("owner-a@example.com", "Owner A");
  ownerB = await register("owner-b@example.com", "Owner B");
  cashier = await register("cashier@example.com", "Cashier");

  const a = await api().post("/api/v1/businesses").set(auth(ownerA.accessToken))
    .send({ name: "Alpha Mart", currency: "PKR" });
  expect(a.status).toBe(201);
  bizA = a.body.business;
  warehouseA = a.body.warehouse;

  const b = await api().post("/api/v1/businesses").set(auth(ownerB.accessToken))
    .send({ name: "Beta Store" });
  bizB = b.body.business;

  // Add cashier to business A
  const m = await api().post(`/api/v1/businesses/${bizA._id}/members`)
    .set(auth(ownerA.accessToken))
    .send({ email: "cashier@example.com", role: "cashier" });
  expect(m.status).toBe(201);
  expect(m.body.membership.role).toBe("cashier");
});

afterAll(async () => {
  await mongoose.disconnect();
  await mongo.stop();
});

describe("auth flow", () => {
  it("login works and wrong password is rejected", async () => {
    const ok = await api().post("/api/v1/auth/login")
      .send({ email: "owner-a@example.com", password: "secret123" });
    expect(ok.status).toBe(200);
    expect(ok.body.accessToken).toBeTruthy();
    const bad = await api().post("/api/v1/auth/login")
      .send({ email: "owner-a@example.com", password: "wrong" });
    expect(bad.status).toBe(401);
  });

  it("duplicate registration is a conflict", async () => {
    const res = await api().post("/api/v1/auth/register")
      .send({ name: "Dup", email: "owner-a@example.com", password: "secret123" });
    expect(res.status).toBe(409);
  });

  it("refresh rotates and old token cannot be reused; multi-device sessions independent", async () => {
    const device2 = await api().post("/api/v1/auth/login")
      .send({ email: "owner-a@example.com", password: "secret123", deviceInfo: "tablet" });
    const refreshed = await api().post("/api/v1/auth/refresh")
      .send({ refreshToken: ownerA.refreshToken });
    expect(refreshed.status).toBe(200);
    expect(refreshed.body.refreshToken).not.toBe(ownerA.refreshToken);
    const reuse = await api().post("/api/v1/auth/refresh")
      .send({ refreshToken: ownerA.refreshToken });
    expect(reuse.status).toBe(401);
    // Second device session still valid after first rotated.
    const device2Refresh = await api().post("/api/v1/auth/refresh")
      .send({ refreshToken: device2.body.refreshToken });
    expect(device2Refresh.status).toBe(200);
    ownerA.accessToken = refreshed.body.accessToken;
    ownerA.refreshToken = refreshed.body.refreshToken;
  });

  it("me requires a valid token", async () => {
    expect((await api().get("/api/v1/auth/me")).status).toBe(401);
    const me = await api().get("/api/v1/auth/me").set(auth(ownerA.accessToken));
    expect(me.status).toBe(200);
    expect(me.body.user.email).toBe("owner-a@example.com");
    expect(me.body.user.passwordHash).toBeUndefined();
  });

  it("logout revokes that device session", async () => {
    const login = await api().post("/api/v1/auth/login")
      .send({ email: "owner-b@example.com", password: "secret123" });
    await api().post("/api/v1/auth/logout").send({ refreshToken: login.body.refreshToken });
    const res = await api().post("/api/v1/auth/refresh")
      .send({ refreshToken: login.body.refreshToken });
    expect(res.status).toBe(401);
  });
});

describe("business + membership", () => {
  it("owner sees own business with role; defaults created", async () => {
    const res = await api().get("/api/v1/businesses").set(auth(ownerA.accessToken));
    expect(res.body.data).toHaveLength(1);
    expect(res.body.data[0].role).toBe("owner");
    expect(warehouseA.isDefault).toBe(true);
  });

  it("cashier cannot manage members or business settings", async () => {
    const add = await api().post(`/api/v1/businesses/${bizA._id}/members`)
      .set(auth(cashier.accessToken))
      .send({ email: "owner-b@example.com", role: "staff" });
    expect(add.status).toBe(403);
    const patch = await api().patch(`/api/v1/businesses/${bizA._id}`)
      .set(auth(cashier.accessToken)).send({ name: "Hacked" });
    expect(patch.status).toBe(403);
  });
});

describe("catalog, inventory, POS sale", () => {
  it("owner creates product, stocks it, barcode lookup works", async () => {
    const cat = await api().post("/api/v1/categories").set(biz(ownerA.accessToken, bizA._id))
      .send({ name: "Drinks" });
    expect(cat.status).toBe(201);
    const p = await api().post("/api/v1/products").set(biz(ownerA.accessToken, bizA._id))
      .send({
        name: "Cola 500ml", barcode: "8964000001", categoryId: cat.body.data._id,
        costPrice: 8000, salePrice: 10000, taxRateBps: 1000, // 100.00 + 10% tax
      });
    expect(p.status).toBe(201);
    productA = p.body.data;

    const adj = await api().post("/api/v1/inventory/adjustments")
      .set(biz(ownerA.accessToken, bizA._id))
      .send({ productId: productA._id, locationType: "warehouse", locationId: warehouseA._id, quantityDelta: 50, reason: "opening" });
    expect(adj.status).toBe(201);
    expect(adj.body.data.quantity).toBe(50);

    const lookup = await api().get("/api/v1/products/barcode/8964000001")
      .set(biz(cashier.accessToken, bizA._id));
    expect(lookup.status).toBe(200);
    expect(lookup.body.data._id).toBe(productA._id);
  });

  it("RBAC: cashier cannot create/edit products", async () => {
    const create = await api().post("/api/v1/products").set(biz(cashier.accessToken, bizA._id))
      .send({ name: "Nope", salePrice: 100 });
    expect(create.status).toBe(403);
    const patch = await api().patch(`/api/v1/products/${productA._id}`)
      .set(biz(cashier.accessToken, bizA._id)).send({ salePrice: 1 });
    expect(patch.status).toBe(403);
  });

  it("POS sale: totals, tax, discount, due, stock decrement, invoice number", async () => {
    const cust = await api().post("/api/v1/customers").set(biz(cashier.accessToken, bizA._id))
      .send({ name: "Walk-in Credit", phone: "0300" });
    expect(cust.status).toBe(201);
    customerA = cust.body.data;

    // 2 x 10000, line discount 1000 => taxable 19000, tax 10% = 1900,
    // order discount 900 => total 20000. Paid 12000 => due 8000.
    const sale = await api().post("/api/v1/sales").set(biz(cashier.accessToken, bizA._id))
      .send({
        customerId: customerA._id,
        items: [{ productId: productA._id, qty: 2, discount: 1000 }],
        discount: 900, paid: 12000, paymentMethod: "cash",
      });
    expect(sale.status).toBe(201);
    const s = sale.body.data;
    expect(s.invoiceNo).toBe("INV-000001");
    expect(s.subtotal).toBe(20000);
    expect(s.discount).toBe(1900);
    expect(s.tax).toBe(1900);
    expect(s.total).toBe(20000);
    expect(s.paid).toBe(12000);
    expect(s.due).toBe(8000);
    expect(s.status).toBe("partial");

    const inv = await api().get(`/api/v1/inventory?productId=${productA._id}`)
      .set(biz(ownerA.accessToken, bizA._id));
    expect(inv.body.data[0].quantity).toBe(48);
  });

  it("due sale without customer is rejected; overselling stock is rejected", async () => {
    const noCust = await api().post("/api/v1/sales").set(biz(cashier.accessToken, bizA._id))
      .send({ items: [{ productId: productA._id, qty: 1 }], paid: 0 });
    expect(noCust.status).toBe(400);
    const over = await api().post("/api/v1/sales").set(biz(cashier.accessToken, bizA._id))
      .send({ items: [{ productId: productA._id, qty: 9999 }], paid: 200000000 });
    expect(over.status).toBe(409);
    // Stock unchanged after failed sale
    const inv = await api().get(`/api/v1/inventory?productId=${productA._id}`)
      .set(biz(ownerA.accessToken, bizA._id));
    expect(inv.body.data[0].quantity).toBe(48);
  });

  it("due collection payment updates sale + customer ledger", async () => {
    const sales = await api().get("/api/v1/sales").set(biz(ownerA.accessToken, bizA._id));
    const sale = sales.body.data[0];
    const pay = await api().post("/api/v1/payments").set(biz(cashier.accessToken, bizA._id))
      .send({ partyType: "customer", partyId: customerA._id, amount: 8000, refType: "sale", refId: sale._id });
    expect(pay.status).toBe(201);
    expect(pay.body.sale.due).toBe(0);
    expect(pay.body.sale.status).toBe("completed");

    const ledger = await api().get(`/api/v1/customers/${customerA._id}/ledger`)
      .set(biz(ownerA.accessToken, bizA._id));
    expect(ledger.status).toBe(200);
    expect(ledger.body.balance).toBe(0);
  });
});

describe("tenant isolation", () => {
  it("non-member is forbidden from another business context", async () => {
    const res = await api().get("/api/v1/products").set(biz(ownerB.accessToken, bizA._id));
    expect(res.status).toBe(403);
  });

  it("business B cannot read business A's product or sale by id", async () => {
    // Even guessing ids inside B's own context resolves to 404.
    const p = await api().get(`/api/v1/products/${productA._id}`)
      .set(biz(ownerB.accessToken, bizB._id));
    expect(p.status).toBe(404);
    const sales = await api().get("/api/v1/sales").set(biz(ownerA.accessToken, bizA._id));
    const s = await api().get(`/api/v1/sales/${sales.body.data[0]._id}`)
      .set(biz(ownerB.accessToken, bizB._id));
    expect(s.status).toBe(404);
    const list = await api().get("/api/v1/products").set(biz(ownerB.accessToken, bizB._id));
    expect(list.body.data).toHaveLength(0);
  });

  it("dashboard report returns KPIs for owner", async () => {
    const res = await api().get("/api/v1/reports/dashboard")
      .set(biz(ownerA.accessToken, bizA._id));
    expect(res.status).toBe(200);
    expect(res.body.data.todaySalesTotal).toBe(20000);
    expect(res.body.data.totalDue).toBe(0);
    expect(res.body.data.productCount).toBe(1);
  });

  it("missing X-Business-Id is a 400", async () => {
    const res = await api().get("/api/v1/products").set(auth(ownerA.accessToken));
    expect(res.status).toBe(400);
  });
});
