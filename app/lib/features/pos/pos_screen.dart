import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/api/api_client.dart";
import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../core/utils/weight.dart";
import "../../shared/widgets/widgets.dart";

/// POS: product grid + search, cart, checkout (discount / tax / paid /
/// due). All amounts in minor units.
class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  List<Product> _products = [];
  final Map<String, CartItem> _cart = {}; // productId -> item
  final _barcode = TextEditingController();
  bool _loading = true;
  bool _barcodeBusy = false;
  String? _error;
  String _query = "";

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _barcode.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final products =
          await context.read<AppState>().catalog.products(query: _query);
      if (!mounted) return;
      setState(() {
        _products = products;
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

  int get _cartCount => _cart.length;
  int get _subtotal =>
      _cart.values.fold(0, (sum, item) => sum + item.lineTotal);

  void _addToCart(Product p) {
    if (p.sellByWeight) {
      _openWeightEntry(p);
      return;
    }
    setState(() {
      final existing = _cart[p.id];
      if (existing != null) {
        existing.quantity++;
      } else {
        _cart[p.id] = CartItem(product: p);
      }
    });
  }

  /// Weight entry for KG products: type kg or grams (or tap a chip),
  /// amount updates live from the per-KG price.
  Future<void> _openWeightEntry(Product p) async {
    final currency = context.read<AppState>().currency;
    final existing = _cart[p.id]?.quantity;
    final kg = await showDialog<double>(
      context: context,
      builder: (_) => _WeightEntryDialog(
        product: p,
        currency: currency,
        initialKg: existing,
      ),
    );
    if (kg == null || !mounted) return;
    setState(() {
      if (kg <= 0) {
        _cart.remove(p.id);
      } else if (_cart[p.id] != null) {
        _cart[p.id]!.quantity = kg;
      } else {
        _cart[p.id] = CartItem(product: p, quantity: kg);
      }
    });
  }

  void _setQty(String productId, double qty) {
    setState(() {
      if (qty <= 0) {
        _cart.remove(productId);
      } else {
        _cart[productId]?.quantity = qty;
      }
    });
  }

  /// Manual barcode entry: type/paste a barcode (or use a hardware
  /// scanner, which types like a keyboard) and the product is added
  /// straight to the cart. Camera scanning needs a device plugin
  /// (e.g. mobile_scanner) tested on a real device — not faked here.
  Future<void> _addByBarcode() async {
    final code = _barcode.text.trim();
    if (code.isEmpty || _barcodeBusy) return;
    setState(() => _barcodeBusy = true);
    try {
      final product =
          await context.read<AppState>().catalog.productByBarcode(code);
      if (!mounted) return;
      _addToCart(product);
      _barcode.clear();
      showSuccess(context, "Added ${product.name} to cart.");
    } on ApiException catch (e) {
      if (mounted) {
        showError(
            context,
            e.statusCode == 404
                ? "No product with barcode $code."
                : e.message);
      }
    } catch (e) {
      if (mounted) showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _barcodeBusy = false);
    }
  }

  void _cameraScanNote() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Camera scanning needs a device build"),
        content: const Text(
          "Scanning barcodes with the phone camera needs a device "
          "plugin (e.g. mobile_scanner) added and tested on a real "
          "Android device. It is not faked here.\n\n"
          "For now, type the barcode in the barcode field, or use a "
          "hardware barcode scanner — it types into that field like a "
          "keyboard.",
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

  Future<void> _openCheckout() async {
    if (_cart.isEmpty) return;
    final currency = context.read<AppState>().currency;
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CheckoutSheet(
        items: _cart.values.toList(),
        subtotal: _subtotal,
        currency: currency,
      ),
    );
    if (done == true && mounted) {
      setState(_cart.clear);
      showSuccess(context, "Sale completed.");
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding,
                AppSpacing.screenPadding, AppSpacing.screenPadding, 0),
            child: SearchField(
              hint: "Search products by name or barcode…",
              onChanged: (v) {
                _query = v.trim();
                _load();
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _barcode,
                    keyboardType: TextInputType.text,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addByBarcode(),
                    decoration: const InputDecoration(
                      hintText: "Enter barcode, then Add…",
                      prefixIcon: Icon(Icons.qr_code_2_outlined, size: 20),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                FilledButton(
                  onPressed: _barcodeBusy ? null : _addByBarcode,
                  child: _barcodeBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text("Add"),
                ),
                IconButton(
                  tooltip: "Camera scanning (needs device plugin)",
                  onPressed: _cameraScanNote,
                  icon: const Icon(Icons.photo_camera_outlined),
                ),
              ],
            ),
          ),
          Expanded(child: _buildGrid(currency)),
        ],
      ),
      bottomNavigationBar: _cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: FilledButton.icon(
                  onPressed: _openCheckout,
                  icon: const Icon(Icons.shopping_cart_checkout),
                  label: Text(
                    "Checkout · $_cartCount item(s) · "
                    "${Money.format(_subtotal, currency: currency)}",
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildGrid(String currency) {
    if (_loading) return const LoadingView(message: "Loading products…");
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    if (_products.isEmpty) {
      return const EmptyState(
        icon: Icons.inventory_2_outlined,
        title: "No products found",
        subtitle: "Add products in the Inventory tab, then sell them here.",
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 700 ? 4 : 2;
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding, 0, AppSpacing.screenPadding, 96),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
            childAspectRatio: 1.15,
          ),
          itemCount: _products.length,
          itemBuilder: (context, i) {
            final p = _products[i];
            final inCart = _cart[p.id]?.quantity ?? 0.0;
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () => _addToCart(p),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.inventory_2_outlined,
                              color: AppColors.primary),
                          const Spacer(),
                          if (inCart > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                  Weight.qtyLabel(inCart, p.sellByWeight),
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700)),
                            ),
                        ],
                      ),
                      const Spacer(),
                      Text(p.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(
                        Money.format(p.salePrice, currency: currency) +
                            (p.sellByWeight ? " / kg" : ""),
                        style: moneyTextStyle.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700),
                      ),
                      if (inCart > 0 && !p.sellByWeight)
                        QuantityStepper(
                          quantity: inCart.round(),
                          onChanged: (q) => _setQty(p.id, q.toDouble()),
                        ),
                      if (inCart > 0 && p.sellByWeight)
                        Text(
                          "${Weight.format(inCart)} = "
                          "${Money.format(_cart[p.id]!.lineTotal, currency: currency)} · tap to change",
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.muted),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _CheckoutSheet extends StatefulWidget {
  final List<CartItem> items;
  final int subtotal;
  final String currency;

  const _CheckoutSheet({
    required this.items,
    required this.subtotal,
    required this.currency,
  });

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  final _discount = TextEditingController(text: "0");
  final _tax = TextEditingController(text: "0");
  final _paid = TextEditingController();
  List<Customer> _customers = [];
  String? _customerId;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _paid.text = Money.toInput(widget.subtotal);
    _loadCustomers();
  }

  @override
  void dispose() {
    _discount.dispose();
    _tax.dispose();
    _paid.dispose();
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    try {
      final customers = await context.read<AppState>().customers.customers();
      if (mounted) setState(() => _customers = customers);
    } catch (_) {
      // Walk-in checkout still works without the customer list.
    }
  }

  int get _discountMinor => Money.parseToMinor(_discount.text) ?? 0;
  int get _taxMinor => Money.parseToMinor(_tax.text) ?? 0;
  int get _paidMinor => Money.parseToMinor(_paid.text) ?? 0;
  int get _total => widget.subtotal - _discountMinor + _taxMinor;
  int get _due => _total - _paidMinor;

  Future<void> _confirm() async {
    if (_due > 0 && (_customerId == null || _customerId!.isEmpty)) {
      showError(context,
          "Select a customer for a due (credit) sale, or collect full payment.");
      return;
    }
    setState(() => _loading = true);
    try {
      final sale = await context.read<AppState>().sales.checkout(
            items: widget.items.map((i) => i.toSaleItem()).toList(),
            customerId: _customerId,
            discount: _discountMinor,
            tax: _taxMinor,
            paid: _paidMinor,
          );
      if (!mounted) return;
      showSuccess(
        context,
        "Invoice ${sale.invoiceNo} · Total "
        "${Money.format(sale.total, currency: widget.currency)}"
        "${sale.due > 0 ? " · Due ${Money.format(sale.due, currency: widget.currency)}" : ""}",
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) showError(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _amountRow(String label, int minor, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(label,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  color: bold ? null : AppColors.muted)),
          const Spacer(),
          Text(Money.format(minor, currency: widget.currency),
              style: moneyTextStyle.copyWith(
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  fontSize: bold ? 17 : 15)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text("Checkout",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.sm),
            ...widget.items.map((i) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(
                          child: Text(i.product.sellByWeight
                              ? "${i.product.name} · ${Weight.format(i.quantity)}"
                                " @ ${Money.format(i.product.salePrice, currency: widget.currency)}/kg"
                              : "${i.product.name} × ${Weight.qtyLabel(i.quantity, false)}")),
                      Text(
                          Money.format(i.lineTotal,
                              currency: widget.currency),
                          style: moneyTextStyle),
                    ],
                  ),
                )),
            const Divider(height: AppSpacing.lg),
            DropdownButtonFormField<String?>(
              value: _customerId,
              decoration: const InputDecoration(
                labelText: "Customer (walk-in if none)",
                prefixIcon: Icon(Icons.person_outline, size: 20),
              ),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text("Walk-in customer")),
                ..._customers.map((c) => DropdownMenuItem<String?>(
                      value: c.id,
                      child: Text(c.phone.isEmpty
                          ? c.name
                          : "${c.name} (${c.phone})"),
                    )),
              ],
              onChanged: (v) => setState(() => _customerId = v),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _discount,
                    label: "Discount",
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: AppTextField(
                    controller: _tax,
                    label: "Tax",
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _paid,
              label: "Paid amount",
              icon: Icons.payments_outlined,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
            _amountRow("Subtotal", widget.subtotal),
            _amountRow("Discount", -_discountMinor),
            _amountRow("Tax", _taxMinor),
            _amountRow("Total", _total, bold: true),
            _amountRow("Paid", _paidMinor),
            _amountRow(_due >= 0 ? "Due" : "Change", _due.abs(), bold: true),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "Complete sale",
              icon: Icons.check_circle_outline,
              loading: _loading,
              onPressed: _confirm,
            ),
          ],
        ),
      ),
    );
  }
}


/// KG/grams entry dialog for weight-based products.
class _WeightEntryDialog extends StatefulWidget {
  final Product product;
  final String currency;
  final double? initialKg;

  const _WeightEntryDialog({
    required this.product,
    required this.currency,
    this.initialKg,
  });

  @override
  State<_WeightEntryDialog> createState() => _WeightEntryDialogState();
}

class _WeightEntryDialogState extends State<_WeightEntryDialog> {
  final _input = TextEditingController();
  bool _grams = false;

  @override
  void initState() {
    super.initState();
    final kg = widget.initialKg;
    if (kg != null && kg > 0) {
      if (kg < 1) {
        _grams = true;
        _input.text = "${(kg * 1000).round()}";
      } else {
        _input.text = kg.toStringAsFixed(3).replaceFirst(RegExp(r"\.?0+$"), "");
      }
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  double? get _kg => Weight.parseToKg(_input.text, grams: _grams);
  int get _amount =>
      _kg == null ? 0 : (widget.product.salePrice * _kg!).round();

  void _setChip(double kg) {
    setState(() {
      if (kg < 1) {
        _grams = true;
        _input.text = "${(kg * 1000).round()}";
      } else {
        _grams = false;
        _input.text = kg.toStringAsFixed(3).replaceFirst(RegExp(r"\.?0+$"), "");
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return AlertDialog(
      title: Text(p.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            "${Money.format(p.salePrice, currency: widget.currency)} per kg",
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: _grams ? "Weight (grams)" : "Weight (kg)",
                    hintText: _grams ? "e.g. 250" : "e.g. 0.5",
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text("kg")),
                  ButtonSegment(value: true, label: Text("g")),
                ],
                selected: {_grams},
                onSelectionChanged: (v) =>
                    setState(() => _grams = v.first),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final kg in [0.1, 0.25, 0.5, 1.0, 2.0, 5.0])
                ActionChip(
                  label: Text(Weight.format(kg)),
                  onPressed: () => _setChip(kg),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_kg == null ? "Amount" : "Amount · ${Weight.format(_kg!)}",
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(Money.format(_amount, currency: widget.currency),
                  style: moneyTextStyle.copyWith(
                      fontWeight: FontWeight.w700, fontSize: 17)),
            ],
          ),
        ],
      ),
      actions: [
        if (widget.initialKg != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop(0.0),
            child: const Text("Remove"),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text("Cancel"),
        ),
        FilledButton(
          onPressed: _kg == null
              ? null
              : () => Navigator.of(context).pop(_kg),
          child: const Text("Add to cart"),
        ),
      ],
    );
  }
}
