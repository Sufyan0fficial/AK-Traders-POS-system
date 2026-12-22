import { Router } from "express";
import { Business } from "../models/Business.js";
import { Sale } from "../models/Sale.js";
import { Customer } from "../models/Customer.js";
import { asyncHandler } from "../utils/asyncHandler.js";
import { requireAuth } from "../middleware/auth.js";
import { requireTenant } from "../middleware/tenant.js";
import { requirePermission } from "../middleware/rbac.js";
import { findScoped } from "./helpers.js";

// Printing/PDF data layer: structured A4 invoice payload (the client
// renders the PDF from it) + plain-text thermal receipt. No PDF binary is
// generated server-side.
const router = Router();
router.use(requireAuth, requireTenant);

async function invoicePayload(businessId, saleId) {
  const sale = await findScoped(Sale, businessId, saleId, "Sale");
  const [business, customer] = await Promise.all([
    Business.findById(businessId),
    sale.customerId ? Customer.findById(sale.customerId) : null,
  ]);
  return {
    business: {
      name: business.name, type: business.type || "",
      currency: business.currency, logoUrl: business.logoUrl || "",
      taxSettings: business.taxSettings || {},
    },
    template: business.invoiceTemplate || {},
    invoice: {
      invoiceNo: sale.invoiceNo, date: sale.createdAt,
      status: sale.status, paymentMethod: sale.paymentMethod,
    },
    customer: customer
      ? { name: customer.name, phone: customer.phone,
          email: customer.email, address: customer.address }
      : { name: "Walk-in Customer", phone: "", email: "", address: "" },
    items: sale.items.map((i) => ({
      productId: i.productId, name: i.name, qty: i.qty,
      unitType: i.unitType || "unit", price: i.price,
      discount: i.discount, taxRateBps: i.taxRateBps, tax: i.tax,
      lineTotal: i.lineTotal,
    })),
    totals: {
      subtotal: sale.subtotal, discount: sale.discount, tax: sale.tax,
      total: sale.total, paid: sale.paid, due: sale.due,
      returnedTotal: sale.returnedTotal || 0,
    },
    currency: business.currency,
    moneyUnit: "minor",
  };
}

router.get("/:id/invoice", requirePermission("sales.view"),
  asyncHandler(async (req, res) => {
    res.json({ data: await invoicePayload(req.businessId, req.params.id) });
  }));

const money = (minor) => (minor / 100).toFixed(2);
// 0.25 -> "250 g", 1.25 -> "1.250 kg"
export const fmtWeight = (kg) => kg < 1
  ? `${Math.round(kg * 1000)} g`
  : `${kg.toFixed(3).replace(/\.?0+$/, "")} kg`;
function center(text, width) {
  const t = String(text).slice(0, width);
  const pad = Math.max(0, Math.floor((width - t.length) / 2));
  return " ".repeat(pad) + t;
}
function row(left, right, width) {
  const r = String(right);
  const l = String(left).slice(0, Math.max(0, width - r.length - 1));
  return l + " ".repeat(Math.max(1, width - l.length - r.length)) + r;
}

router.get("/:id/receipt", requirePermission("sales.view"),
  asyncHandler(async (req, res) => {
    const width = Number(req.query.width) === 48 ? 48 : 32;
    const p = await invoicePayload(req.businessId, req.params.id);
    const line = "-".repeat(width);
    const out = [
      center(p.template.header || p.business.name, width),
      center(p.invoice.invoiceNo, width),
      center(new Date(p.invoice.date).toISOString().slice(0, 16).replace("T", " "), width),
      line,
      `Customer: ${p.customer.name}`.slice(0, width),
      line,
    ];
    for (const i of p.items) {
      out.push(String(i.name).slice(0, width));
      out.push(row(
        i.unitType === "kg"
          ? `  ${fmtWeight(i.qty)} x ${money(i.price)}/kg`
          : `  ${i.qty} x ${money(i.price)}`,
        money(i.lineTotal), width));
      if (i.discount) out.push(row("  discount", `-${money(i.discount)}`, width));
    }
    out.push(line);
    out.push(row("Subtotal", money(p.totals.subtotal), width));
    if (p.totals.discount) out.push(row("Discount", `-${money(p.totals.discount)}`, width));
    if (p.totals.tax) out.push(row("Tax", money(p.totals.tax), width));
    out.push(row("TOTAL", `${p.currency} ${money(p.totals.total)}`, width));
    out.push(row("Paid", money(p.totals.paid), width));
    if (p.totals.due) out.push(row("Due", money(p.totals.due), width));
    out.push(line);
    out.push(center(p.template.footer || "Thank you!", width));
    if (p.template.terms) out.push(center(p.template.terms, width));
    res.type("text/plain").send(out.join("\n") + "\n");
  }));

export default router;
