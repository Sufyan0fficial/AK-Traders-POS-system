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

let owner, other, cashier, business, otherBiz, warehouse, store2;
let supplier, customer, product, purchase, sale;

beforeAll(async () => {
  mongo = await MongoMemoryServer.create();
  await mongoose.connect(mongo.getUri());
  app = createApp();

  owner = await register("owner@modules.example.com", "Owner");
  other = await register("other@modules.example.com", "Other");
  cashier = await register("cashier@modules.example.com", "Cashier");

  const a = await api().post("/api/v1/businesses").set(auth(owner.accessToken))
    .send({ name: "Module Mart", currency: "PKR" });
  business = a.body.business;
  warehouse = a.body.warehouse;
  const b = await api().post("/api/v1/businesses").set(auth(other.accessToken))
    .send({ name: "Other Biz" });
  otherBiz = b.body.business;

  await api().post(`/api/v1/businesses/${business._id}/members`)
    .set(auth(owner.accessToken))
    .send({ email: "cashier@modules.example.com", role: "cashier" });

  const H = biz(owner.accessToken, business._id);
  store2 = (await api().post("/api/v1/stores").set(H).send({ name: "Branch Store" })).body.data;
  supplier = (await api().post("/api/v1/suppliers").set(H).send({ name: "Supplier One" })).body.data;
  customer = (await api().post("/api/v1/customers").set(H).send({ name: "Customer One" })).body.data;
  product = (await api().post("/api/v1/products").set(H).send({
    name: "Widget", barcode: "W-001", costPrice: 4000, salePrice: 10000, taxRateBps: 0,
  })).body.data;
});

afterAll(async () => {
  await mongoose.disconnect();
  await mongo.stop();
});

const H = () => biz(owner.accessToken, business._id);
async function stockAt(locationId) {
  const res = await api().get(`/api/v1/inventory?productId=${product._id}&locationId=${locationId}`).set(H());
  return res.body.data[0]?.quantity ?? 0;
}

describe("purchases", () => {
  it("purchase increases stock, records due, updates cost price", async () => {
    const res = await api().post("/api/v1/purchases").set(H()).send({
      supplierId: supplier._id,
      items: [{ productId: product._id, qty: 20, price: 5000 }],
      paid: 60000,
    });
    expect(res.status).toBe(201);
    purchase = res.body.data;
    expect(purchase.purchaseNo).toBe("PUR-000001");
    expect(purchase.total).toBe(100000);
    expect(purchase.paid).toBe(60000);
    expect(purchase.due).toBe(40000);
    expect(purchase.status).toBe("partial");
    expect(await stockAt(warehouse._id)).toBe(20);
    const p = await api().get(`/api/v1/products/${product._id}`).set(H());
    expect(p.body.data.costPrice).toBe(5000);
  });

  it("due purchase without supplier is rejected; cashier cannot purchase", async () => {
    const noSupplier = await api().post("/api/v1/purchases").set(H()).send({
      items: [{ productId: product._id, qty: 1, price: 5000 }], paid: 0,
    });
    expect(noSupplier.status).toBe(400);
    const asCashier = await api().post("/api/v1/purchases")
      .set(biz(cashier.accessToken, business._id))
      .send({ supplierId: supplier._id, items: [{ productId: product._id, qty: 1 }], paid: 5000 });
    expect(asCashier.status).toBe(403);
  });

  it("supplier ledger shows purchase debit and payment credit; paying due works", async () => {
    let ledger = await api().get(`/api/v1/suppliers/${supplier._id}/ledger`).set(H());
    expect(ledger.body.balance).toBe(40000); // 100000 purchase - 60000 paid

    const pay = await api().post("/api/v1/payments").set(H()).send({
      partyType: "supplier", partyId: supplier._id, amount: 15000,
      refType: "purchase", refId: purchase._id,
    });
    expect(pay.status).toBe(201);
    expect(pay.body.purchase.due).toBe(25000);
    purchase = pay.body.purchase;

    const over = await api().post("/api/v1/payments").set(H()).send({
      partyType: "supplier", partyId: supplier._id, amount: 99999,
      refType: "purchase", refId: purchase._id,
    });
    expect(over.status).toBe(400);

    ledger = await api().get(`/api/v1/suppliers/${supplier._id}/ledger`).set(H());
    expect(ledger.body.balance).toBe(25000);
  });

  it("purchase return reduces stock and supplier due first", async () => {
    const res = await api().post(`/api/v1/purchases/${purchase._id}/returns`).set(H())
      .send({ items: [{ productId: product._id, qty: 4 }], reason: "damaged" });
    expect(res.status).toBe(201);
    expect(res.body.data.total).toBe(20000); // 4 x 5000
    expect(res.body.data.dueReduction).toBe(20000);
    expect(res.body.data.refund).toBe(0);
    expect(res.body.purchase.due).toBe(5000);
    purchase = res.body.purchase;
    expect(await stockAt(warehouse._id)).toBe(16);

    const tooMany = await api().post(`/api/v1/purchases/${purchase._id}/returns`).set(H())
      .send({ items: [{ productId: product._id, qty: 100 }] });
    expect(tooMany.status).toBe(400);

    const ledger = await api().get(`/api/v1/suppliers/${supplier._id}/ledger`).set(H());
    expect(ledger.body.balance).toBe(5000);
  });

  it("tenant isolation: other business cannot see or return this purchase", async () => {
    const H2 = biz(other.accessToken, otherBiz._id);
    expect((await api().get(`/api/v1/purchases/${purchase._id}`).set(H2)).status).toBe(404);
    expect((await api().get("/api/v1/purchases").set(H2)).body.data).toHaveLength(0);
    const ret = await api().post(`/api/v1/purchases/${purchase._id}/returns`).set(H2)
      .send({ items: [{ productId: product._id, qty: 1 }] });
    expect(ret.status).toBe(404);
    // Non-member using business A's id -> 403
    const nonMember = await api().get("/api/v1/purchases")
      .set(biz(other.accessToken, business._id));
    expect(nonMember.status).toBe(403);
  });
});

describe("sale returns", () => {
  it("sale then partial return restores stock and reduces due", async () => {
    const res = await api().post("/api/v1/sales").set(H()).send({
      customerId: customer._id,
      items: [{ productId: product._id, qty: 5 }], // 5 x 10000
      paid: 30000,
    });
    expect(res.status).toBe(201);
    sale = res.body.data;
    expect(sale.due).toBe(20000);
    expect(await stockAt(warehouse._id)).toBe(11);

    const ret = await api().post(`/api/v1/sales/${sale._id}/returns`).set(H())
      .send({ items: [{ productId: product._id, qty: 2 }] });
    expect(ret.status).toBe(201);
    expect(ret.body.data.total).toBe(20000);
    expect(ret.body.data.dueReduction).toBe(20000);
    expect(ret.body.data.refund).toBe(0);
    expect(ret.body.sale.due).toBe(0);
    expect(ret.body.sale.status).toBe("completed");
    sale = ret.body.sale;
    expect(await stockAt(warehouse._id)).toBe(13);

    const ledger = await api().get(`/api/v1/customers/${customer._id}/ledger`).set(H());
    expect(ledger.body.balance).toBe(0); // 50000 sale - 30000 paid - 20000 return
  });

  it("return beyond sold qty is rejected", async () => {
    const res = await api().post(`/api/v1/sales/${sale._id}/returns`).set(H())
      .send({ items: [{ productId: product._id, qty: 4 }] }); // only 3 remain
    expect(res.status).toBe(400);
  });
});

describe("stock transfers", () => {
  it("moves stock warehouse -> store with movements", async () => {
    const res = await api().post("/api/v1/inventory/transfers").set(H()).send({
      fromLocationType: "warehouse", fromLocationId: warehouse._id,
      toLocationType: "store", toLocationId: store2._id,
      items: [{ productId: product._id, qty: 5 }],
    });
    expect(res.status).toBe(201);
    expect(await stockAt(warehouse._id)).toBe(8);
    expect(await stockAt(store2._id)).toBe(5);

    const list = await api().get("/api/v1/inventory/transfers").set(H());
    expect(list.body.data).toHaveLength(1);
  });

  it("insufficient stock aborts and leaves levels unchanged", async () => {
    const res = await api().post("/api/v1/inventory/transfers").set(H()).send({
      fromLocationType: "warehouse", fromLocationId: warehouse._id,
      toLocationType: "store", toLocationId: store2._id,
      items: [{ productId: product._id, qty: 999 }],
    });
    expect(res.status).toBe(409);
    expect(await stockAt(warehouse._id)).toBe(8);
    expect(await stockAt(store2._id)).toBe(5);
  });
});

describe("quotations", () => {
  let quote;
  it("creates a quotation without touching stock", async () => {
    const res = await api().post("/api/v1/quotations").set(H()).send({
      customerId: customer._id,
      items: [{ productId: product._id, qty: 3, price: 9000 }],
    });
    expect(res.status).toBe(201);
    quote = res.body.data;
    expect(quote.quoteNo).toBe("QUO-000001");
    expect(quote.total).toBe(27000);
    expect(quote.status).toBe("draft");
    expect(await stockAt(warehouse._id)).toBe(8);
  });

  it("convert creates a sale at quoted price and cannot convert twice", async () => {
    const res = await api().post(`/api/v1/quotations/${quote._id}/convert`).set(H())
      .send({ paid: 27000 });
    expect(res.status).toBe(201);
    expect(res.body.sale.total).toBe(27000);
    expect(res.body.sale.invoiceNo).toMatch(/^INV-/);
    expect(res.body.data.status).toBe("converted");
    expect(await stockAt(warehouse._id)).toBe(5);

    const again = await api().post(`/api/v1/quotations/${quote._id}/convert`).set(H())
      .send({ paid: 27000 });
    expect(again.status).toBe(409);
  });
});

describe("accounting", () => {
  let cash, bank, expenseTx;
  it("accounts with opening balances; income/expense/transfer move balances", async () => {
    cash = (await api().post("/api/v1/accounts").set(H())
      .send({ name: "Cash Drawer", type: "cash", openingBalance: 100000 })).body.data;
    bank = (await api().post("/api/v1/accounts").set(H())
      .send({ name: "Main Bank", type: "bank", openingBalance: 0 })).body.data;
    expect(cash.balance).toBe(100000);

    const income = await api().post("/api/v1/transactions").set(H()).send({
      accountId: cash._id, type: "income", category: "Other", amount: 20000,
    });
    expect(income.body.account.balance).toBe(120000);

    const expense = await api().post("/api/v1/transactions").set(H()).send({
      accountId: cash._id, type: "expense", category: "Rent", amount: 30000,
    });
    expenseTx = expense.body.data;
    expect(expense.body.account.balance).toBe(90000);

    const transfer = await api().post("/api/v1/transactions").set(H()).send({
      accountId: cash._id, counterAccountId: bank._id, type: "transfer", amount: 40000,
    });
    expect(transfer.body.account.balance).toBe(50000);
    expect(transfer.body.counterAccount.balance).toBe(40000);

    const list = await api().get("/api/v1/accounts").set(H());
    expect(list.body.totalBalance).toBe(90000);
  });

  it("insufficient balance expense is rejected; deleting a tx reverses it", async () => {
    const over = await api().post("/api/v1/transactions").set(H()).send({
      accountId: cash._id, type: "expense", amount: 999999,
    });
    expect(over.status).toBe(409);

    const del = await api().delete(`/api/v1/transactions/${expenseTx._id}`).set(H());
    expect(del.status).toBe(200);
    const after = await api().get(`/api/v1/accounts/${cash._id}`).set(H());
    expect(after.body.data.balance).toBe(80000); // 50000 + 30000 reversed
  });

  it("tenant isolation + RBAC: cashier and other business blocked", async () => {
    const asCashier = await api().get("/api/v1/accounts")
      .set(biz(cashier.accessToken, business._id));
    expect(asCashier.status).toBe(403);

    const H2 = biz(other.accessToken, otherBiz._id);
    expect((await api().get("/api/v1/accounts").set(H2)).body.data).toHaveLength(0);
    expect((await api().get(`/api/v1/accounts/${cash._id}`).set(H2)).status).toBe(404);
    const tx = await api().post("/api/v1/transactions").set(H2).send({
      accountId: cash._id, type: "expense", amount: 100,
    });
    expect(tx.status).toBe(404);
  });
});

describe("reports", () => {
  it("sales report totals with returns and date filter", async () => {
    const res = await api().get("/api/v1/reports/sales").set(H());
    expect(res.status).toBe(200);
    // Sales: 50000 (first) + 27000 (quotation conversion)
    expect(res.body.data.summary.total).toBe(77000);
    expect(res.body.data.summary.salesCount).toBe(2);
    expect(res.body.data.returnsTotal).toBe(20000);
    expect(res.body.data.netSales).toBe(57000);
    expect(res.body.data.byDay.length).toBeGreaterThan(0);

    const past = await api().get("/api/v1/reports/sales?from=2020-01-01&to=2020-01-31").set(H());
    expect(past.body.data.summary.total).toBe(0);
  });

  it("profit report: revenue - COGS - expenses + income", async () => {
    const res = await api().get("/api/v1/reports/profit").set(H());
    const d = res.body.data;
    // Revenue ex-tax: 77000 - 20000 returns = 57000
    expect(d.revenue).toBe(57000);
    // COGS at cost 5000: sold 5+3=8, returned 2 -> net 6 x 5000
    expect(d.cogs).toBe(30000);
    expect(d.grossProfit).toBe(27000);
    // Expense tx was deleted; income 20000 remains
    expect(d.expenses).toBe(0);
    expect(d.otherIncome).toBe(20000);
    expect(d.netProfit).toBe(47000);
  });

  it("stock and due reports", async () => {
    const stock = await api().get("/api/v1/reports/stock").set(H());
    // Warehouse 5 + store 5 = 10 units
    const qty = stock.body.data.rows.reduce((s, r) => s + r.quantity, 0);
    expect(qty).toBe(10);
    expect(stock.body.data.totalValueAtCost).toBe(50000);
    expect(stock.body.data.totalValueAtSale).toBe(100000);

    const due = await api().get("/api/v1/reports/due").set(H());
    expect(due.body.data.totalCustomerDue).toBe(0);
    expect(due.body.data.totalSupplierDue).toBe(5000);
    expect(due.body.data.suppliers[0].name).toBe("Supplier One");
  });

  it("reports require reports.view (cashier blocked)", async () => {
    const res = await api().get("/api/v1/reports/sales")
      .set(biz(cashier.accessToken, business._id));
    expect(res.status).toBe(403);
  });
});
