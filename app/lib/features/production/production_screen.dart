import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../shared/widgets/document_items_editor.dart";
import "../../shared/widgets/widgets.dart";

/// Production: bills of materials (list + create) and production
/// orders (list + create). Creating an order consumes components and
/// adds finished-product stock server-side.
class ProductionScreen extends StatefulWidget {
  const ProductionScreen({super.key});

  @override
  State<ProductionScreen> createState() => _ProductionScreenState();
}

class _ProductionScreenState extends State<ProductionScreen> {
  List<Bom> _boms = [];
  List<ProductionOrder> _orders = [];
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
      final svc = context.read<AppState>().production;
      var boms = <Bom>[];
      try {
        boms = await svc.boms();
      } catch (_) {
        boms = [];
      }
      final orders = await svc.orders();
      if (!mounted) return;
      setState(() {
        _boms = boms;
        _orders = orders;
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

  Future<void> _sheet(Widget sheet) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => sheet,
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Production"),
          bottom: const TabBar(
            tabs: [Tab(text: "Recipes (BOM)"), Tab(text: "Orders")],
          ),
        ),
        body: _loading
            ? const LoadingView(message: "Loading production…")
            : _error != null
                ? ErrorState(message: _error!, onRetry: _load)
                : TabBarView(children: [_bomsTab(), _ordersTab()]),
      ),
    );
  }

  Widget _bomsTab() {
    return Column(
      children: [
        Expanded(
          child: _boms.isEmpty
              ? EmptyState(
                  icon: Icons.factory_outlined,
                  title: "No recipes yet",
                  subtitle:
                      "A recipe (bill of materials) lists the components needed to make one finished product.",
                  actionLabel: "Create recipe",
                  onAction: () => _sheet(const _CreateBomSheet()),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.screenPadding),
                    itemCount: _boms.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final b = _boms[i];
                      return AppListRow(
                        icon: Icons.factory_outlined,
                        title: b.name.isEmpty ? b.productName : b.name,
                        subtitle: [
                          if (b.productName.isNotEmpty)
                            "Makes: ${b.productName}",
                          if (b.components.isNotEmpty)
                            b.components
                                .map((c) =>
                                    "${c.name.isEmpty ? "Item" : c.name} ×${c.quantity}")
                                .join(", "),
                        ].join("\n"),
                        trailing: "${b.components.length} items",
                      );
                    },
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: PrimaryButton(
            label: "Create recipe",
            icon: Icons.add,
            onPressed: () => _sheet(const _CreateBomSheet()),
          ),
        ),
      ],
    );
  }

  Widget _ordersTab() {
    return Column(
      children: [
        Expanded(
          child: _orders.isEmpty
              ? EmptyState(
                  icon: Icons.precision_manufacturing_outlined,
                  title: "No production orders",
                  subtitle:
                      "Produce finished stock from a recipe's components.",
                  actionLabel: "New production order",
                  onAction: () => _sheet(_CreateOrderSheet(boms: _boms)),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.screenPadding),
                    itemCount: _orders.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final o = _orders[i];
                      return AppListRow(
                        icon: Icons.precision_manufacturing_outlined,
                        title: o.productName.isEmpty
                            ? "Production order"
                            : o.productName,
                        subtitle: [
                          if (o.orderNo.isNotEmpty) o.orderNo,
                          if (o.createdAt.isNotEmpty)
                            o.createdAt.split("T").first,
                          if (o.status.isNotEmpty) o.status,
                        ].join(" · "),
                        trailing: "×${o.quantity}",
                      );
                    },
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: PrimaryButton(
            label: "New production order",
            icon: Icons.add,
            onPressed: () => _sheet(_CreateOrderSheet(boms: _boms)),
          ),
        ),
      ],
    );
  }
}

class _CreateBomSheet extends StatefulWidget {
  const _CreateBomSheet();

  @override
  State<_CreateBomSheet> createState() => _CreateBomSheetState();
}

class _CreateBomSheetState extends State<_CreateBomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  List<Product> _products = [];
  String? _productId;
  List<DocumentItem> _components = [];
  bool _loadingProducts = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    try {
      final products = await context.read<AppState>().catalog.products();
      if (!mounted) return;
      setState(() {
        _products = products;
        _loadingProducts = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingProducts = false);
      showError(context, e.toString());
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_productId == null) {
      showError(context, "Select the finished product.");
      return;
    }
    if (_components.isEmpty) {
      showError(context, "Add at least one component.");
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppState>().production.createBom(
            name: _name.text.trim(),
            productId: _productId!,
            components: _components,
          );
      if (!mounted) return;
      showSuccess(context, "Recipe created.");
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.lg,
        AppSpacing.screenPadding,
        MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text("Create recipe (BOM)",
                  style:
                      TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _name,
                label: "Recipe name",
                hint: "e.g. Standard burger recipe",
                icon: Icons.factory_outlined,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? "Name is required"
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              if (_loadingProducts)
                const LoadingView(message: "Loading products…")
              else
                DropdownButtonFormField<String>(
                  value: _productId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: "Finished product",
                    prefixIcon: Icon(Icons.inventory_2_outlined, size: 20),
                  ),
                  items: _products
                      .map((p) => DropdownMenuItem(
                            value: p.id,
                            child: Text(p.name,
                                overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _productId = v),
                ),
              const SizedBox(height: AppSpacing.md),
              const Text("Components (per finished unit)",
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpacing.sm),
              DocumentItemsEditor(
                items: _components,
                useCostPrice: true,
                onChanged: (items) =>
                    setState(() => _components = items),
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: "Save recipe",
                icon: Icons.check,
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateOrderSheet extends StatefulWidget {
  final List<Bom> boms;
  const _CreateOrderSheet({required this.boms});

  @override
  State<_CreateOrderSheet> createState() => _CreateOrderSheetState();
}

class _CreateOrderSheetState extends State<_CreateOrderSheet> {
  final _formKey = GlobalKey<FormState>();
  final _quantity = TextEditingController(text: "1");
  Bom? _bom;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.boms.isNotEmpty) _bom = widget.boms.first;
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final qty = int.tryParse(_quantity.text.trim()) ?? 0;
    if (qty <= 0) {
      showError(context, "Enter a quantity above zero.");
      return;
    }
    if (_bom == null) {
      showError(context, "Create a recipe (BOM) first.");
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppState>().production.createOrder(
            bomId: _bom!.id,
            quantity: qty,
          );
      if (!mounted) return;
      showSuccess(context, "Production order created.");
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.lg,
        AppSpacing.screenPadding,
        MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text("New production order",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            if (widget.boms.isEmpty)
              const EmptyState(
                icon: Icons.factory_outlined,
                title: "No recipes yet",
                subtitle:
                    "Create a recipe (BOM) in the Recipes tab first, then produce from it.",
              )
            else ...[
              DropdownButtonFormField<Bom>(
                value: _bom,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: "Recipe (BOM)",
                  prefixIcon: Icon(Icons.factory_outlined, size: 20),
                ),
                items: widget.boms
                    .map((b) => DropdownMenuItem(
                          value: b,
                          child: Text(
                              b.name.isEmpty ? b.productName : b.name,
                              overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (b) => setState(() => _bom = b),
              ),
              if (_bom != null && _bom!.productName.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text("Produces: ${_bom!.productName}",
                    style: const TextStyle(color: AppColors.muted)),
              ],
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _quantity,
                label: "Quantity to produce",
                icon: Icons.numbers_outlined,
                keyboardType: TextInputType.number,
                validator: (v) =>
                    int.tryParse((v ?? "").trim()) == null
                        ? "Enter a quantity"
                        : null,
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: "Create order",
                icon: Icons.check,
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
