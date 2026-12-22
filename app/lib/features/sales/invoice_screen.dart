import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../core/utils/weight.dart";
import "../../shared/widgets/widgets.dart";
import "sale_return_screen.dart";

/// Invoice view for one sale: formatted invoice (GET /sales/:id/invoice)
/// and plain-text receipt (GET /sales/:id/receipt).
///
/// Honest device limitation: real sharing/printing/PDF needs device
/// plugins (share_plus, printing, thermal-printer SDK) added and tested
/// on a real device build. Those buttons explain that instead of
/// pretending to print. Copying the receipt text works today.
class InvoiceScreen extends StatefulWidget {
  final Sale sale;
  const InvoiceScreen({super.key, required this.sale});

  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  SaleInvoice? _invoice;
  String _receipt = "";
  bool _loading = true;
  String? _error;
  bool _showReceipt = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final sales = context.read<AppState>().sales;
    try {
      final invoice = await sales.invoice(widget.sale.id);
      if (!mounted) return;
      setState(() => _invoice = invoice);
    } catch (e) {
      // Invoice endpoint unavailable: fall back to the sale record so
      // the user still sees a formatted invoice from known data.
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
    try {
      final receipt = await sales.receiptText(widget.sale.id);
      if (!mounted) return;
      setState(() => _receipt = receipt);
    } catch (_) {
      // Receipt is best-effort; invoice view still works.
    }
    if (mounted) setState(() => _loading = false);
  }

  /// Merge backend invoice with the sale we already have (backend wins
  /// where it provided a value).
  SaleInvoice get _effective {
    final inv = _invoice;
    final s = widget.sale;
    if (inv == null) {
      return SaleInvoice(
        invoiceNo: s.invoiceNo,
        date: s.createdAt,
        customerName: s.customerName,
        items: s.items,
        total: s.total,
        paid: s.paid,
        due: s.due,
      );
    }
    return SaleInvoice(
      businessName: inv.businessName,
      businessPhone: inv.businessPhone,
      businessAddress: inv.businessAddress,
      invoiceNo: inv.invoiceNo.isEmpty ? s.invoiceNo : inv.invoiceNo,
      date: inv.date.isEmpty ? s.createdAt : inv.date,
      customerName:
          inv.customerName.isEmpty ? s.customerName : inv.customerName,
      customerPhone: inv.customerPhone,
      currency: inv.currency,
      items: inv.items.isEmpty ? s.items : inv.items,
      subtotal: inv.subtotal,
      discount: inv.discount,
      tax: inv.tax,
      total: inv.total == 0 ? s.total : inv.total,
      paid: inv.paid == 0 && s.paid != 0 ? s.paid : inv.paid,
      due: inv.due == 0 && s.due != 0 ? s.due : inv.due,
      paymentMethod: inv.paymentMethod,
      footerNote: inv.footerNote,
    );
  }

  void _devicePluginNote(String feature) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text("$feature needs a device build"),
        content: const Text(
          "Sharing, PDF and thermal printing need device plugins "
          "(share_plus / printing / printer SDK) added and tested on a "
          "real Android device. They are not faked here.\n\n"
          "For now, use \"Copy receipt text\" and paste it anywhere.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  Future<void> _copyReceipt() async {
    final text = _receipt.isNotEmpty ? _receipt : _receiptFallback();
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showSuccess(context, "Receipt text copied.");
  }

  String _receiptFallback() {
    final inv = _effective;
    final currency = inv.currency.isEmpty
        ? context.read<AppState>().currency
        : inv.currency;
    final b = StringBuffer()
      ..writeln(inv.businessName.isEmpty ? "Invoice" : inv.businessName)
      ..writeln("Invoice ${inv.invoiceNo}")
      ..writeln(inv.date.split("T").first)
      ..writeln("--------------------------------");
    for (final i in inv.items) {
      b.writeln(
          "${i.name.isEmpty ? "Item" : i.name} ${i.sellByWeight ? Weight.format(i.quantity) : "x${Weight.qtyLabel(i.quantity, false)}"}  "
          "${Money.format(i.lineTotal, currency: currency)}");
    }
    b
      ..writeln("--------------------------------")
      ..writeln("Total: ${Money.format(inv.total, currency: currency)}")
      ..writeln("Paid:  ${Money.format(inv.paid, currency: currency)}")
      ..writeln("Due:   ${Money.format(inv.due, currency: currency)}");
    return b.toString();
  }

  Widget _amountRow(String label, int minor, String currency,
      {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(label,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  color: bold ? null : AppColors.muted)),
          const Spacer(),
          Text(Money.format(minor, currency: currency),
              style: moneyTextStyle.copyWith(
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  fontSize: bold ? 17 : 15)),
        ],
      ),
    );
  }

  Widget _invoiceCard(String currency) {
    final inv = _effective;
    final businessName = inv.businessName.isEmpty
        ? (context.read<AppState>().currentBusiness?.name ?? "Invoice")
        : inv.businessName;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(businessName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800)),
            if (inv.businessAddress.isNotEmpty)
              Text(inv.businessAddress,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted)),
            if (inv.businessPhone.isNotEmpty)
              Text(inv.businessPhone,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted)),
            const Divider(height: AppSpacing.lg),
            Row(
              children: [
                Text(
                    inv.invoiceNo.isEmpty
                        ? "Invoice"
                        : "Invoice ${inv.invoiceNo}",
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                Text(inv.date.split("T").first,
                    style: const TextStyle(color: AppColors.muted)),
              ],
            ),
            if (inv.customerName.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text("Customer: ${inv.customerName}"),
              if (inv.customerPhone.isNotEmpty)
                Text(inv.customerPhone,
                    style: const TextStyle(color: AppColors.muted)),
            ],
            const Divider(height: AppSpacing.lg),
            if (inv.items.isEmpty)
              const Text("No item details on this invoice.",
                  style: TextStyle(color: AppColors.muted))
            else
              ...inv.items.map((i) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                              "${i.name.isEmpty ? "Item" : i.name}\n" +
                                  (i.sellByWeight
                                  ? "${Weight.format(i.quantity)} @ ${Money.format(i.price, currency: currency)}/kg"
                                      : "${Money.format(i.price, currency: currency)} × ${Weight.qtyLabel(i.quantity, false)}")),
                        ),
                        Text(
                            Money.format(i.lineTotal, currency: currency),
                            style: moneyTextStyle),
                      ],
                    ),
                  )),
            const Divider(height: AppSpacing.lg),
            if (inv.subtotal != 0)
              _amountRow("Subtotal", inv.subtotal, currency),
            if (inv.discount != 0)
              _amountRow("Discount", -inv.discount, currency),
            if (inv.tax != 0) _amountRow("Tax", inv.tax, currency),
            _amountRow("Total", inv.total, currency, bold: true),
            _amountRow("Paid", inv.paid, currency),
            _amountRow("Due", inv.due, currency, bold: inv.due > 0),
            if (inv.paymentMethod.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text("Payment: ${inv.paymentMethod}",
                  style: const TextStyle(color: AppColors.muted)),
            ],
            if (inv.footerNote.isNotEmpty) ...[
              const Divider(height: AppSpacing.lg),
              Text(inv.footerNote,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted)),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final currency = _effective.currency.isEmpty
        ? state.currency
        : _effective.currency;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sale.invoiceNo.isEmpty
            ? "Invoice"
            : "Invoice ${widget.sale.invoiceNo}"),
      ),
      body: _loading
          ? const LoadingView(message: "Loading invoice…")
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              children: [
                if (_error != null) ...[
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.info_outline,
                          color: AppColors.warning),
                      title: const Text(
                          "Showing invoice from sale record"),
                      subtitle: Text(_error!),
                      trailing: TextButton(
                        onPressed: _load,
                        child: const Text("Retry"),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                        value: false,
                        icon: Icon(Icons.receipt_long_outlined),
                        label: Text("Invoice")),
                    ButtonSegment(
                        value: true,
                        icon: Icon(Icons.receipt_outlined),
                        label: Text("Receipt text")),
                  ],
                  selected: {_showReceipt},
                  onSelectionChanged: (s) =>
                      setState(() => _showReceipt = s.first),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_showReceipt)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: SelectableText(
                        _receipt.isNotEmpty
                            ? _receipt
                            : _receiptFallback(),
                        style: const TextStyle(
                            fontFamily: "monospace", height: 1.4),
                      ),
                    ),
                  )
                else
                  _invoiceCard(currency),
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(
                  label: "Copy receipt text",
                  icon: Icons.copy_outlined,
                  onPressed: _copyReceipt,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _devicePluginNote("Sharing"),
                        icon: const Icon(Icons.share_outlined),
                        label: const Text("Share"),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _devicePluginNote("Printing"),
                        icon: const Icon(Icons.print_outlined),
                        label: const Text("Print / PDF"),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  onPressed: () async {
                    final changed =
                        await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                          builder: (_) =>
                              SaleReturnScreen(sale: widget.sale)),
                    );
                    if (changed == true && mounted) _load();
                  },
                  icon: const Icon(Icons.assignment_return_outlined),
                  label: const Text("Record a return"),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  "Share / Print / PDF need device plugins tested on a "
                  "real Android build — see the note when tapped. "
                  "Copy receipt text works now.",
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
    );
  }
}
