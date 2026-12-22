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

let owner, other, cashier, business, otherBiz, warehouse, product, product2;
const H = () => biz(owner.accessToken, business._id);
const HO = () => biz(other.accessToken, otherBiz._id);
const HC = () => biz(cashier.accessToken, business._id);

beforeAll(async () => {
  mongo = await MongoMemoryServer.create();
  await mongoose.connect(mongo.getUri());
  app = createApp();
  owner = await register("owner@final.example.com", "Owner");
  other = await register("other@final.example.com", "Other");
  cashier = await register("cashier@final.example.com", "Cashier");
  const a = await api().post("/api/v1/businesses").set(auth(owner.accessToken))
    .send({ name: "AK Traders", currency: "PKR" });
  business = a.body.business; warehouse = a.body.warehouse;
  const b = await api().post("/api/v1/businesses").set(auth(other.accessToken))
    .send({ name: "Other Biz" });
  otherBiz = b.body.business;
  await api().post(`/api/v1/businesses/${business._id}/members`)
    .set(auth(owner.accessToken))
    .send({ email: "cashier@final.example.com", role: "cashier" });

  product = (await api().post("/api/v1/products").set(H()).send({
    name: "Cooking Oil 5L", costPrice: 200000, salePrice: 285000, taxRateBps: 0,
  })).body.data;
  product2 = (await api().post("/api/v1/products").set(H()).send({
    name: "Sugar 1kg", costPrice: 10000, salePrice: 17500,
  })).body.data;
  for (const [p, qty] of [[product, 10], [product2, 3]]) {
    await api().post("/api/v1/inventory/adjustments").set(H()).send({
      productId: p._id, locationType: "warehouse",
      locationId: warehouse._id, quantityDelta: qty, reason: "opening",
    });
  }
});

afterAll(async () => { await mongoose.disconnect(); await mongo.stop(); });

describe("Online store settings + public catalog", () => {
  it("disabled/unknown store is 404 publicly", async () => {
    const res = await api().get("/api/v1/public/store/ak-traders/products");
    expect(res.status).toBe(404);
  });

  it("owner enables store; slug conflict rejected; cashier cannot manage", async () => {
    const denied = await api().patch("/api/v1/online-store").set(HC())
      .send({ enabled: true, slug: "ak-traders" });
    expect(denied.status).toBe(403);
    const res = await api().patch("/api/v1/online-store").set(H())
      .send({ enabled: true, slug: "ak-traders", name: "AK Traders Online" });
    expect(res.status).toBe(200);
    expect(res.body.data.enabled).toBe(true);
    const clash = await api().patch("/api/v1/online-store").set(HO())
      .send({ enabled: true, slug: "ak-traders" });
    expect(clash.status).toBe(409);
  });

  it("public catalog has prices/stock but NO cost price leak", async () => {
    const res = await api().get("/api/v1/public/store/ak-traders/products");
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBe(2);
    const oil = res.body.data.find((p) => p.name === "Cooking Oil 5L");
    expect(oil.price).toBe(285000);
    expect(oil.stockQuantity).toBe(10);
    expect(JSON.stringify(res.body)).not.toContain("costPrice");
    expect(JSON.stringify(res.body)).not.toContain("200000");
  });
});

describe("Online orders", () => {
  let order;
  it("public order priced server-side; over-stock rejected", async () => {
    const over = await api().post("/api/v1/public/store/ak-traders/orders").send({
      customerName: "Ahmed", customerPhone: "03001234567",
      customerAddress: "Lahore", items: [{ productId: product._id, qty: 99 }],
    });
    expect(over.status).toBe(409);
    const res = await api().post("/api/v1/public/store/ak-traders/orders").send({
      customerName: "Ahmed", customerPhone: "03001234567",
      customerAddress: "Lahore",
      items: [{ productId: product._id, qty: 2 }, { productId: product2._id, qty: 1 }],
    });
    expect(res.status).toBe(201);
    order = res.body.data;
    expect(order.orderNo).toBe("ON-000001");
    expect(order.total).toBe(2 * 285000 + 17500);
    expect(order.status).toBe("pending");
  });

  it("merchant lists order; other business cannot see it", async () => {
    const list = await api().get("/api/v1/online-orders").set(H());
    expect(list.body.data.length).toBe(1);
    const cross = await api().get(`/api/v1/online-orders/${order._id}`).set(HO());
    expect(cross.status).toBe(404);
  });

  it("confirm converts to sale, decrements stock, creates customer due", async () => {
    const badJump = await api().patch(`/api/v1/online-orders/${order._id}`).set(H())
      .send({ status: "delivered" });
    expect(badJump.status).toBe(409);
    const res = await api().patch(`/api/v1/online-orders/${order._id}`).set(H())
      .send({ status: "confirmed" });
    expect(res.status).toBe(200);
    expect(res.body.data.saleId).toBeTruthy();
    const inv = await api().get("/api/v1/inventory").set(H());
    const oilLevel = inv.body.data.find((l) => (l.productId._id || l.productId) === product._id);
    expect(oilLevel.quantity).toBe(8);
    const sale = await api().get(`/api/v1/sales/${res.body.data.saleId}`).set(H());
    expect(sale.body.data.total).toBe(order.total);
    expect(sale.body.data.due).toBe(order.total); // COD
    expect(sale.body.data.customerId).toBeTruthy();
    // ship + deliver transitions
    for (const status of ["shipped", "delivered"]) {
      const r = await api().patch(`/api/v1/online-orders/${order._id}`).set(H())
        .send({ status });
      expect(r.status).toBe(200);
    }
  });
});

describe("AI assistant", () => {
  const ask = (question, headers = H()) =>
    api().post("/api/v1/ai/query").set(headers).send({ question });

  it("today's sales, total due, top products", async () => {
    const sales = await ask("What are today's sales?");
    expect(sales.status).toBe(200);
    expect(sales.body.data.intent).toBe("today_sales");
    expect(sales.body.data.data.total).toBe(587500);
    expect(sales.body.data.provider).toBe("rule-based");
    const due = await ask("How much total due is outstanding?");
    expect(due.body.data.data.totalDue).toBe(587500);
    const top = await ask("What are my top products?");
    expect(top.body.data.data.products[0].name).toBe("Cooking Oil 5L");
  });

  it("low stock + stock of product + profit + unknown", async () => {
    const low = await ask("Which products are low in stock?");
    expect(low.body.data.data.products.map((p) => p.name)).toContain("Sugar 1kg");
    const stock = await ask("How much stock of Cooking Oil is left?");
    expect(stock.body.data.data.products[0].quantity).toBe(8);
    const profit = await ask("What is my profit this month?");
    expect(profit.body.data.intent).toBe("profit_this_month");
    // revenue 587500 - cogs (2*200000 + 10000) = 177500
    expect(profit.body.data.data.netProfit).toBe(177500);
    const unknown = await ask("Tell me a joke");
    expect(unknown.body.data.intent).toBe("unknown");
    expect(unknown.body.data.data.supportedQuestions.length).toBeGreaterThan(0);
  });

  it("tenant isolation: other business sees only its own (empty) data", async () => {
    const res = await ask("What are today's sales?", HO());
    expect(res.body.data.data.total).toBe(0);
  });
});

describe("Printing / invoice data", () => {
  let saleId;
  beforeAll(async () => {
    const orders = await api().get("/api/v1/online-orders").set(H());
    saleId = orders.body.data[0].saleId;
  });

  it("invoice payload has business, customer, items, totals", async () => {
    const res = await api().get(`/api/v1/sales/${saleId}/invoice`).set(H());
    expect(res.status).toBe(200);
    expect(res.body.data.business.name).toBe("AK Traders");
    expect(res.body.data.customer.name).toBe("Ahmed");
    expect(res.body.data.items.length).toBe(2);
    expect(res.body.data.totals.total).toBe(587500);
    expect(res.body.data.invoice.invoiceNo).toMatch(/^INV-/);
    const cross = await api().get(`/api/v1/sales/${saleId}/invoice`).set(HO());
    expect(cross.status).toBe(404);
  });

  it("thermal receipt is plain text within 32 chars", async () => {
    const res = await api().get(`/api/v1/sales/${saleId}/receipt`).set(H());
    expect(res.status).toBe(200);
    expect(res.headers["content-type"]).toMatch(/text\/plain/);
    expect(res.text).toContain("AK Traders");
    expect(res.text).toContain("TOTAL");
    for (const lineText of res.text.split("\n")) {
      expect(lineText.length).toBeLessThanOrEqual(32);
    }
    const wide = await api().get(`/api/v1/sales/${saleId}/receipt?width=48`).set(H());
    for (const lineText of wide.text.split("\n")) {
      expect(lineText.length).toBeLessThanOrEqual(48);
    }
  });
});
