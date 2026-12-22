import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../core/utils/weight.dart";
import "widgets.dart";

/// Editor for document line items (purchases, quotations): pick a
/// product, adjust quantity and unit price, remove lines. The parent
/// owns the [items] list and is notified via [onChanged].
/// [useCostPrice] seeds the unit price from the product's cost price
/// (purchases) instead of its sale price (quotations).
class DocumentItemsEditor extends StatefulWidget {
  final List<DocumentItem> items;
  final ValueChanged<List<DocumentItem>> onChanged;
  final bool useCostPrice;

  const DocumentItemsEditor({
    super.key,
    required this.items,
    required this.onChanged,
    this.useCostPrice = false,
  });

  @override
  State<DocumentItemsEditor> createState() => _DocumentItemsEditorState();
}

class _DocumentItemsEditorState extends State<DocumentItemsEditor> {
  List<Product> _products = [];
  bool _loading = true;
  String? _error;
  Product? _selected;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final products = await context.read<AppState>().catalog.products();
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

  void _addSelected() {
    final product = _selected;
    if (product == null) return;
    final items = [...widget.items];
    final index = items.indexWhere((i) => i.productId == product.id);
    if (index >= 0 && !product.sellByWeight) {
      items[index] =
          items[index].copyWith(quantity: items[index].quantity + 1);
    } else {
      items.add(DocumentItem(
        productId: product.id,
        name: product.name,
        quantity: 1,
        price: widget.useCostPrice ? product.costPrice : product.salePrice,
        sellByWeight: product.sellByWeight,
      ));
    }
    widget.onChanged(items);
  }

  void _update(int index, DocumentItem item) {
    final items = [...widget.items];
    if (item.quantity <= 0) {
      items.removeAt(index);
    } else {
      items[index] = item;
    }
    widget.onChanged(items);
  }

  Future<void> _editPrice(int index) async {
    final item = widget.items[index];
    final controller =
        TextEditingController(text: Money.toInput(item.price));
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text("Unit price — ${item.name}"),
        content: AppTextField(
          controller: controller,
          label: "Unit price",
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text("Save"),
          ),
        ],
      ),
    );
    if (saved == true) {
      final minor = Money.parseToMinor(controller.text);
      if (minor != null) _update(index, item.copyWith(price: minor));
    }
    controller.dispose();
  }

  Future<void> _editWeight(int index) async {
    final item = widget.items[index];
    final controller =
        TextEditingController(text: "${item.quantity}");
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text("Weight (kg) — ${item.name}"),
        content: AppTextField(
          controller: controller,
          label: "Kilograms (e.g. 0.5 = 500 g)",
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text("Save"),
          ),
        ],
      ),
    );
    if (saved == true) {
      final kg = Weight.parseToKg(controller.text);
      if (kg != null) _update(index, item.copyWith(quantity: kg));
    }
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: LoadingView(message: "Loading products…"),
      );
    }
    if (_error != null) {
      return ErrorState(message: _error!, onRetry: _loadProducts);
    }
    if (_products.isEmpty) {
      return const EmptyState(
        icon: Icons.inventory_2_outlined,
        title: "No products yet",
        subtitle: "Add products in Inventory first, then come back here.",
      );
    }
    final subtotal =
        widget.items.fold<int>(0, (sum, i) => sum + i.lineTotal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<Product>(
                value: _selected,
                isExpanded: true,
                decoration: const InputDecoration(labelText: "Product"),
                items: _products
                    .map((p) => DropdownMenuItem(
                          value: p,
                          child: Text(p.name,
                              overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (p) => setState(() => _selected = p),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            FilledButton.icon(
              onPressed: _selected == null ? null : _addSelected,
              icon: const Icon(Icons.add, size: 18),
              label: const Text("Add"),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (widget.items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Text("No items yet — pick a product and tap Add.",
                style: TextStyle(color: AppColors.muted)),
          )
        else
          ...widget.items.asMap().entries.map((entry) {
            final i = entry.key;
            final item = entry.value;
            return Card(
              child: ListTile(
                title: Text(item.name.isEmpty ? "Item" : item.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(item.sellByWeight
                    ? "${Weight.format(item.quantity)} @ ${Money.format(item.price, currency: currency)}/kg · tap to edit"
                    : "${Money.format(item.price, currency: currency)} each · tap to edit price"),
                onTap: () => _editPrice(i),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.sellByWeight)
                      IconButton(
                        tooltip: "Edit weight",
                        icon: const Icon(Icons.scale_outlined),
                        onPressed: () => _editWeight(i),
                      )
                    else
                      QuantityStepper(
                        quantity: item.quantity.round(),
                        onChanged: (q) =>
                            _update(i, item.copyWith(quantity: q.toDouble())),
                      ),
                    SizedBox(
                      width: 84,
                      child: Text(
                        Money.format(item.lineTotal, currency: currency),
                        textAlign: TextAlign.end,
                        style: moneyTextStyle.copyWith(
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text("Subtotal",
                style: TextStyle(fontWeight: FontWeight.w700)),
            Text(Money.format(subtotal, currency: currency),
                style: moneyTextStyle.copyWith(
                    fontWeight: FontWeight.w700, fontSize: 16)),
          ],
        ),
      ],
    );
  }
}
