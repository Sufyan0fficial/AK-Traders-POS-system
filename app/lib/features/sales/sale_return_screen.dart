import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../core/utils/weight.dart";
import "../../shared/widgets/widgets.dart";

/// Sale detail + return flow, opened from sales history. Loads the
/// full sale (with items), lets the user pick return quantities per
/// line and a refund amount, then posts POST /sales/:id/returns.
class SaleReturnScreen extends StatefulWidget {
  final Sale sale;
  const SaleReturnScreen({super.key, required this.sale});

  @override
  State<SaleReturnScreen> createState() => _SaleReturnScreenState();
}

class _SaleReturnScreenState extends State<SaleReturnScreen> {
  Sale? _sale;
  final Map<String, double> _returnQty = {}; // productId -> qty to return
  final _reason = TextEditingController();
  bool _loading = true;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final sale =
          await context.read<AppState>().sales.sale(widget.sale.id);
      if (!mounted) return;
      setState(() {
        // Fall back to the list-row data if detail has no items.
        _sale = sale.items.isEmpty && widget.sale.items.isNotEmpty
            ? widget.sale
            : sale;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  int get _returnValue {
    final sale = _sale;
    if (sale == null) return 0;
    var sum = 0;
    for (final item in sale.items) {
      sum += (item.price * (_returnQty[item.productId] ?? 0)).round();
    }
    return sum;
  }

  Future<void> _submit() async {
    final sale = _sale;
    if (sale == null) return;
    final items = <DocumentItem>[];
    for (final item in sale.items) {
      final qty = _returnQty[item.productId] ?? 0;
      if (qty > 0) items.add(item.copyWith(quantity: qty));
    }
    if (items.isEmpty) {
      showError(context, "Select at least one item to return.");
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppState>().sales.createReturn(
            saleId: sale.id,
            items: items,
            reason: _reason.text.trim(),
          );
      if (!mounted) return;
      showSuccess(context, "Return recorded — stock restored.");
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    final sale = _sale;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sale.invoiceNo.isEmpty
            ? "Sale return"
            : "Invoice ${widget.sale.invoiceNo}"),
      ),
      body: _loading
          ? const LoadingView(message: "Loading sale…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : sale == null
                  ? const EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: "Sale not found",
                    )
                  : ListView(
                      padding:
                          const EdgeInsets.all(AppSpacing.screenPadding),
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              children: [
                                _row("Total", sale.total, currency,
                                    bold: true),
                                _row("Paid", sale.paid, currency),
                                if (sale.due > 0)
                                  _row("Due", sale.due, currency),
                                if (sale.customerName.isNotEmpty)
                                  Padding(
                                    padding:
                                        const EdgeInsets.only(top: 4),
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                          "Customer: ${sale.customerName}",
                                          style: const TextStyle(
                                              color: AppColors.muted)),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const Text("Return items",
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: AppSpacing.sm),
                        if (sale.items.isEmpty)
                          const EmptyState(
                            icon: Icons.inventory_2_outlined,
                            title: "No line items on this sale",
                            subtitle:
                                "Returns need item details from the server.",
                          )
                        else
                          ...sale.items.map((item) {
                            final qty =
                                _returnQty[item.productId] ?? 0;
                            return Card(
                              child: ListTile(
                                title: Text(
                                    item.name.isEmpty
                                        ? "Item"
                                        : item.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                subtitle: Text(
                                    item.sellByWeight
                                        ? "Sold ${Weight.format(item.quantity)} @ ${Money.format(item.price, currency: currency)}/kg"
                                        : "Sold ${Weight.qtyLabel(item.quantity, false)} × ${Money.format(item.price, currency: currency)}"),
                                trailing: item.sellByWeight
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () => setState(() {
                                              final v = qty - 0.25;
                                              _returnQty[item.productId] =
                                                  v < 0 ? 0 : v;
                                            }),
                                            icon: const Icon(Icons
                                                .remove_circle_outline),
                                          ),
                                          Text(Weight.format(qty),
                                              style: const TextStyle(
                                                  fontWeight:
                                                      FontWeight.w700)),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () => setState(() {
                                              final v = qty + 0.25;
                                              _returnQty[item.productId] =
                                                  v > item.quantity
                                                      ? item.quantity
                                                      : v;
                                            }),
                                            icon: const Icon(
                                                Icons.add_circle_outline),
                                          ),
                                        ],
                                      )
                                    : QuantityStepper(
                                        quantity: qty.round(),
                                        onChanged: (q) => setState(() {
                                          _returnQty[item.productId] = q < 0
                                              ? 0
                                              : (q > item.quantity
                                                  ? item.quantity
                                                  : q.toDouble());
                                        }),
                                      ),
                              ),
                            );
                          }),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                          children: [
                            const Text("Return value",
                                style:
                                    TextStyle(fontWeight: FontWeight.w700)),
                            Text(
                                Money.format(_returnValue,
                                    currency: currency),
                                style: moneyTextStyle.copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16)),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        const SizedBox(height: AppSpacing.md),
                        const Text(
                          "Customer due is reduced first; any remainder "
                          "is refunded in cash.",
                          style: TextStyle(color: AppColors.muted),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          controller: _reason,
                          label: "Reason (optional)",
                          icon: Icons.note_outlined,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        PrimaryButton(
                          label: "Record return",
                          icon: Icons.assignment_return_outlined,
                          loading: _saving,
                          onPressed: _submit,
                        ),
                      ],
                    ),
    );
  }

  Widget _row(String label, int minor, String currency,
      {bool bold = false}) {
    final style = moneyTextStyle.copyWith(
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        fontSize: bold ? 16 : 14);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(Money.format(minor, currency: currency), style: style),
        ],
      ),
    );
  }
}
