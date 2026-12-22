import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../shared/widgets/document_items_editor.dart";
import "../../shared/widgets/widgets.dart";

/// Purchases: list of purchase invoices + create (supplier, items,
/// discount/tax, paid/due). Stock increases server-side on creation.
class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  List<Purchase> _purchases = [];
  bool _loading = true;
  String? _error;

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
    try {
      final purchases = await context.read<AppState>().purchases.purchases();
      if (!mounted) return;
      setState(() {
        _purchases = purchases;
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

  Future<void> _create() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CreatePurchaseScreen()),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    return Scaffold(
      appBar: AppBar(title: const Text("Purchases")),
      body: _loading
          ? const LoadingView(message: "Loading purchases…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : _purchases.isEmpty
                  ? EmptyState(
                      icon: Icons.shopping_bag_outlined,
                      title: "No purchases yet",
                      subtitle:
                          "Record stock purchases from suppliers here.",
                      actionLabel: "New purchase",
                      onAction: _create,
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpacing.screenPadding,
                            AppSpacing.screenPadding,
                            AppSpacing.screenPadding,
                            96),
                        itemCount: _purchases.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, i) {
                          final p = _purchases[i];
                          return AppListRow(
                            icon: Icons.shopping_bag_outlined,
                            title: p.invoiceNo.isEmpty
                                ? "Purchase"
                                : "Purchase ${p.invoiceNo}",
                            subtitle: [
                              if (p.supplierName.isNotEmpty) p.supplierName,
                              if (p.createdAt.isNotEmpty)
                                p.createdAt.split("T").first,
                              if (p.due > 0)
                                "Due ${Money.format(p.due, currency: currency)}",
                            ].join(" · "),
                            trailing:
                                Money.format(p.total, currency: currency),
                          );
                        },
                      ),
                    ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text("New purchase"),
      ),
    );
  }
}

class CreatePurchaseScreen extends StatefulWidget {
  const CreatePurchaseScreen({super.key});

  @override
  State<CreatePurchaseScreen> createState() => _CreatePurchaseScreenState();
}

class _CreatePurchaseScreenState extends State<CreatePurchaseScreen> {
  List<Supplier> _suppliers = [];
  String? _supplierId;
  List<DocumentItem> _items = [];
  final _discount = TextEditingController();
  final _paid = TextEditingController();
  bool _loadingSuppliers = true;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadSuppliers();
  }

  @override
  void dispose() {
    _discount.dispose();
    _paid.dispose();
    super.dispose();
  }

  Future<void> _loadSuppliers() async {
    setState(() {
      _loadingSuppliers = true;
      _error = null;
    });
    try {
      final suppliers = await context.read<AppState>().suppliers.suppliers();
      if (!mounted) return;
      setState(() {
        _suppliers = suppliers;
        _loadingSuppliers = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loadingSuppliers = false;
      });
    }
  }

  int get _subtotal => _items.fold<int>(0, (s, i) => s + i.lineTotal);
  int get _discountMinor => Money.parseToMinor(_discount.text) ?? 0;
  int get _total => _subtotal - _discountMinor;
  int get _paidMinor => Money.parseToMinor(_paid.text) ?? 0;
  int get _due => _total - _paidMinor;

  Future<void> _save() async {
    if (_supplierId == null) {
      showError(context, "Select a supplier first.");
      return;
    }
    if (_items.isEmpty) {
      showError(context, "Add at least one item.");
      return;
    }
    if (_total < 0 || _paidMinor > _total) {
      showError(context, "Paid amount cannot exceed the total.");
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppState>().purchases.createPurchase(
            supplierId: _supplierId!,
            items: _items,
            discount: _discountMinor,
            paid: _paidMinor,
          );
      if (!mounted) return;
      showSuccess(context, "Purchase saved — stock updated.");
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
    return Scaffold(
      appBar: AppBar(title: const Text("New purchase")),
      body: _loadingSuppliers
          ? const LoadingView(message: "Loading suppliers…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _loadSuppliers)
              : _suppliers.isEmpty
                  ? const EmptyState(
                      icon: Icons.local_shipping_outlined,
                      title: "No suppliers yet",
                      subtitle:
                          "Add a supplier first (More → Suppliers), then "
                          "record the purchase.",
                    )
                  : ListView(
                      padding:
                          const EdgeInsets.all(AppSpacing.screenPadding),
                      children: [
                        DropdownButtonFormField<String>(
                          value: _supplierId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: "Supplier",
                            prefixIcon:
                                Icon(Icons.local_shipping_outlined, size: 20),
                          ),
                          items: _suppliers
                              .map((s) => DropdownMenuItem(
                                    value: s.id,
                                    child: Text(
                                        s.phone.isEmpty
                                            ? s.name
                                            : "${s.name} (${s.phone})",
                                        overflow: TextOverflow.ellipsis),
                                  ))
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _supplierId = v),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const Text("Items",
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: AppSpacing.sm),
                        DocumentItemsEditor(
                          items: _items,
                          useCostPrice: true,
                          onChanged: (items) =>
                              setState(() => _items = items),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                controller: _discount,
                                label: "Discount",
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          controller: _paid,
                          label: "Paid amount",
                          keyboardType:
                              const TextInputType.numberWithOptions(
                                  decimal: true),
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              children: [
                                _totalRow("Total", _total, currency,
                                    bold: true),
                                _totalRow("Paid", _paidMinor, currency),
                                _totalRow(
                                    _due >= 0 ? "Due to supplier" : "Overpaid",
                                    _due.abs(),
                                    currency),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        PrimaryButton(
                          label: "Save purchase",
                          icon: Icons.check,
                          loading: _saving,
                          onPressed: _save,
                        ),
                      ],
                    ),
    );
  }

  Widget _totalRow(String label, int minor, String currency,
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
