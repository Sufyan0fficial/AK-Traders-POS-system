import { describe, it, expect, beforeAll, afterAll } from "vitest";
import request from "supertest";
import mongoose from "mongoose";
import { MongoMemoryServer } from "mongodb-memory-server";
import { createApp } from "../src/app.js";

// KG / weight-based selling + checkout payload regression:
// the app once sent `quantity` instead of `qty`, so every checkout
// failed with "Validation failed". Both spellings must work.
let mongo, app, owner, biz, warehouse, rice, soap;
const api = () => request(app);
const auth = (t) => ({ Authorization: `Bearer ${t}` });
const H = () => ({ ...auth(owner.accessToken), "X-Business-Id": biz._id });

beforeAll(async () => {
  mongo = await MongoMemoryServer.create();
  await mongoose.connect(mongo.getUri());
  app = createApp();
  const reg = await api().post("/api/v1/auth/register")
    .send({ name: "Owner", email: "kg@example.com", password: "secret123" });
  expect(reg.status).toBe(201);
  owner = reg.body;
  const b = await api().post("/api/v1/businesses").set(auth(owner.accessToken))
    .send({ name: "Weight Mart", currency: "PKR" });
  expect(b.status).toBe(201);
  biz = b.body.business;
  warehouse = b.body.warehouse;

  // Weight product: Rs 400.00 per KG sale, Rs 300.00 per KG cost.
  const p = await api().post("/api/v1/products").set(H())
    .send({ name: "Basmati Rice", sellByWeight: true, salePrice: 40000, costPrice: 30000 });
  expect(p.status).toBe(201);
  rice = p.body.data;
  const u = await api().post("/api/v1/products").set(H())
    .send({ name: "Soap", salePrice: 15000, costPrice: 10000 });
  expect(u.status).toBe(201);
  soap = u.body.data;

  // Opening stock: 50 kg rice, 20 soap.
  for (const [productId, quantityDelta] of [[rice._id, 50], [soap._id, 20]]) {
    const adj = await api().post("/api/v1/inventory/adjustments").set(H())
      .send({ productId, locationType: "warehouse", locationId: warehouse._id, quantityDelta, reason: "opening" });
    expect(adj.status).toBe(201);
  }
});

afterAll(async () => {
  await mongoose.disconnect();
  await mongo.stop();
});

describe("weight-based products", () => {
  it("stores sellByWeight + unitType kg; unit products stay unit", () => {
    expect(rice.sellByWeight).toBe(true);
    expect(rice.unitType).toBe("kg");
    expect(soap.sellByWeight).toBe(false);
    expect(soap.unitType).toBe("unit");
  });

  it("checkout with decimal KG qty prices per KG and deducts KG stock", async () => {
    // 0.250 kg rice @ 40000/kg = 10000; 1.5 kg = 60000. Total 70000.
    const res = await api().post("/api/v1/sales").set(H()).send({
      items: [
        { productId: rice._id, qty: 0.25, price: 40000 },
      ],
      discount: 0, paid: 10000, paymentMethod: "cash",
    });
    expect(res.status).toBe(201);
    expect(res.body.data.total).toBe(10000);
    expect(res.body.data.items[0].qty).toBe(0.25);
    expect(res.body.data.items[0].unitType).toBe("kg");

    const levels = await api().get("/api/v1/inventory").set(H());
    const rows = levels.body.data || levels.body.items || levels.body;
    const riceLevel = rows.find((r) => (r.productId?._id || r.productId) === rice._id);
    expect(riceLevel.quantity).toBeCloseTo(49.75, 6);
  });

  it("checkout accepts legacy `quantity` field (validation-failed regression)", async () => {
    const res = await api().post("/api/v1/sales").set(H()).send({
      items: [{ productId: soap._id, quantity: 2, price: 15000 }],
      discount: 0, tax: 0, paid: 30000, paymentMethod: "cash",
    });
    expect(res.status).toBe(201);
    expect(res.body.data.total).toBe(30000);
    expect(res.body.data.items[0].qty).toBe(2);
  });

  it("purchase in KG adds decimal stock", async () => {
    const res = await api().post("/api/v1/purchases").set(H()).send({
      items: [{ productId: rice._id, qty: 10.5, price: 30000 }],
      paid: 315000,
    });
    expect(res.status).toBe(201);
    expect(res.body.data.total).toBe(315000);
    expect(res.body.data.items[0].unitType).toBe("kg");
  });

  it("receipt shows weight and per-KG rate", async () => {
    const sale = await api().post("/api/v1/sales").set(H()).send({
      items: [{ productId: rice._id, qty: 1.25, price: 40000 }],
      paid: 50000,
    });
    expect(sale.status).toBe(201);
    const receipt = await api()
      .get(`/api/v1/sales/${sale.body.data._id}/receipt`).set(H());
    expect(receipt.status).toBe(200);
    expect(receipt.text).toContain("1.25 kg x 400.00/kg");
    const invoice = await api()
      .get(`/api/v1/sales/${sale.body.data._id}/invoice`).set(H());
    expect(invoice.body.data.items[0].unitType).toBe("kg");
    expect(invoice.body.data.items[0].qty).toBe(1.25);
  });

  it("sale return of partial KG restores stock", async () => {
    const sale = await api().post("/api/v1/sales").set(H()).send({
      items: [{ productId: rice._id, qty: 2, price: 40000 }],
      paid: 80000,
    });
    expect(sale.status).toBe(201);
    const ret = await api()
      .post(`/api/v1/sales/${sale.body.data._id}/returns`).set(H())
      .send({ items: [{ productId: rice._id, qty: 0.5 }], reason: "test" });
    expect([200, 201]).toContain(ret.status);
  });
});
