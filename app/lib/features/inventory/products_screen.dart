import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/api/api_client.dart";
import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../core/utils/weight.dart";
import "../../shared/widgets/widgets.dart";

/// Inventory tab: product list with search, add/edit/delete.
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  List<Product> _products = [];
  bool _loading = true;
  String? _error;
  String _query = "";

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

  Future<void> _openForm([Product? product]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProductFormScreen(product: product),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _confirmDelete(Product p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Delete product?"),
        content: Text("\"${p.name}\" will be removed from inventory."),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await context.read<AppState>().catalog.deleteProduct(p.id);
      if (mounted) showSuccess(context, "Product deleted.");
      _load();
    } on ApiException catch (e) {
      if (mounted) showError(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: SearchField(
              hint: "Search products…",
              onChanged: (v) {
                _query = v.trim();
                _load();
              },
            ),
          ),
          Expanded(child: _buildList(currency)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text("Add product"),
      ),
    );
  }

  Widget _buildList(String currency) {
    if (_loading) return const LoadingView(message: "Loading products…");
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    if (_products.isEmpty) {
      return EmptyState(
        icon: Icons.inventory_2_outlined,
        title: "No products yet",
        subtitle: "Add your first product to start selling.",
        actionLabel: "Add product",
        onAction: () => _openForm(),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0,
            AppSpacing.screenPadding, 96),
        itemCount: _products.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, i) {
          final p = _products[i];
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.10),
                child: const Icon(Icons.inventory_2_outlined,
                    color: AppColors.primary, size: 20),
              ),
              title: Text(p.name,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text([
                if (p.sku.isNotEmpty) "SKU ${p.sku}",
                if (p.barcode.isNotEmpty) p.barcode,
                if (p.sellByWeight) "Sold by weight (kg)",
                "Stock ${Weight.qtyLabel(p.stock, p.sellByWeight)}",
              ].join(" · ")),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                      Money.format(p.salePrice, currency: currency) +
                          (p.sellByWeight ? "/kg" : ""),
                      style: moneyTextStyle.copyWith(
                          fontWeight: FontWeight.w700, fontSize: 15)),
                  PopupMenuButton<String>(
                    onSelected: (v) =>
                        v == "edit" ? _openForm(p) : _confirmDelete(p),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: "edit", child: Text("Edit")),
                      PopupMenuItem(value: "delete", child: Text("Delete")),
                    ],
                  ),
                ],
              ),
              onTap: () => _openForm(p),
            ),
          );
        },
      ),
    );
  }
}

class ProductFormScreen extends StatefulWidget {
  final Product? product;
  const ProductFormScreen({super.key, this.product});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?.name ?? "");
  late final _sku = TextEditingController(text: widget.product?.sku ?? "");
  late final _barcode =
      TextEditingController(text: widget.product?.barcode ?? "");
  late final _cost = TextEditingController(
      text: widget.product == null
          ? ""
          : Money.toInput(widget.product!.costPrice));
  late final _price = TextEditingController(
      text: widget.product == null
          ? ""
          : Money.toInput(widget.product!.salePrice));
  late final _tax = TextEditingController(
      text: widget.product == null ? "0" : "${widget.product!.taxRate}");
  bool _loading = false;
  late bool _sellByWeight = widget.product?.sellByWeight ?? false;

  bool get _isEdit => widget.product != null;

  @override
  void dispose() {
    for (final c in [_name, _sku, _barcode, _cost, _price, _tax]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _moneyValidator(String? v) =>
      Money.parseToMinor(v ?? "") == null ? "Enter a valid amount" : null;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final product = Product(
      id: widget.product?.id ?? "",
      name: _name.text.trim(),
      sku: _sku.text.trim(),
      barcode: _barcode.text.trim(),
      categoryId: widget.product?.categoryId ?? "",
      costPrice: Money.parseToMinor(_cost.text) ?? 0,
      salePrice: Money.parseToMinor(_price.text) ?? 0,
      taxRate: double.tryParse(_tax.text.trim()) ?? 0,
      stock: widget.product?.stock ?? 0,
      sellByWeight: _sellByWeight,
      unitType: _sellByWeight ? "kg" : "unit",
    );
    try {
      final catalog = context.read<AppState>().catalog;
      if (_isEdit) {
        await catalog.updateProduct(product);
      } else {
        await catalog.createProduct(product);
      }
      if (!mounted) return;
      showSuccess(context, _isEdit ? "Product updated." : "Product added.");
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) showError(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? "Edit product" : "Add product")),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  controller: _name,
                  label: "Product name",
                  icon: Icons.inventory_2_outlined,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? "Enter a product name"
                      : null,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                        child: AppTextField(controller: _sku, label: "SKU")),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                        child: AppTextField(
                            controller: _barcode, label: "Barcode")),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text("Sell by weight (KG)"),
                  subtitle: Text(_sellByWeight
                      ? "Prices below are per KG; stock and POS quantity in kg/grams."
                      : "Unit product. Turn on for rice, flour, sugar etc. sold by weight."),
                  value: _sellByWeight,
                  onChanged: (v) => setState(() => _sellByWeight = v),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _cost,
                        label: _sellByWeight ? "Cost price / kg" : "Cost price",
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        validator: _moneyValidator,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: AppTextField(
                        controller: _price,
                        label: _sellByWeight ? "Sale price / kg" : "Sale price",
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        validator: _moneyValidator,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _tax,
                  label: "Tax rate %",
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) => double.tryParse(v?.trim() ?? "") == null
                      ? "Enter a number"
                      : null,
                ),
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(
                  label: _isEdit ? "Save changes" : "Add product",
                  loading: _loading,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
