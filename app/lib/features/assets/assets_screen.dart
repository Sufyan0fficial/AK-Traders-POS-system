import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../shared/widgets/widgets.dart";

/// Fixed assets register: list with total current value, add asset.
class AssetsScreen extends StatefulWidget {
  const AssetsScreen({super.key});

  @override
  State<AssetsScreen> createState() => _AssetsScreenState();
}

class _AssetsScreenState extends State<AssetsScreen> {
  List<Asset> _assets = [];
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
      final assets = await context.read<AppState>().assets.assets();
      if (!mounted) return;
      setState(() {
        _assets = assets;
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

  Future<void> _add() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AddAssetSheet(),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    final totalValue =
        _assets.fold<int>(0, (s, a) => s + a.currentValue);
    return Scaffold(
      appBar: AppBar(title: const Text("Assets")),
      body: _loading
          ? const LoadingView(message: "Loading assets…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screenPadding,
                          AppSpacing.screenPadding,
                          AppSpacing.screenPadding,
                          0),
                      child: KpiCard(
                        label: "Total current value · ${_assets.length} assets",
                        value: Money.format(totalValue, currency: currency),
                        icon: Icons.precision_manufacturing_outlined,
                      ),
                    ),
                    Expanded(
                      child: _assets.isEmpty
                          ? EmptyState(
                              icon: Icons.precision_manufacturing_outlined,
                              title: "No assets yet",
                              subtitle:
                                  "Register equipment, vehicles and furniture your business owns.",
                              actionLabel: "Add asset",
                              onAction: _add,
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                padding: const EdgeInsets.all(
                                    AppSpacing.screenPadding),
                                itemCount: _assets.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: AppSpacing.sm),
                                itemBuilder: (context, i) {
                                  final a = _assets[i];
                                  return AppListRow(
                                    icon: Icons.precision_manufacturing_outlined,
                                    title: a.name,
                                    subtitle: [
                                      if (a.category.isNotEmpty) a.category,
                                      if (a.location.isNotEmpty) a.location,
                                      if (a.purchaseDate.isNotEmpty)
                                        "Bought ${a.purchaseDate.split("T").first}",
                                      if (a.status.isNotEmpty) a.status,
                                    ].join(" · "),
                                    trailing: Money.format(a.currentValue,
                                        currency: currency),
                                  );
                                },
                              ),
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.screenPadding),
                      child: PrimaryButton(
                        label: "Add asset",
                        icon: Icons.add,
                        onPressed: _add,
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _AddAssetSheet extends StatefulWidget {
  const _AddAssetSheet();

  @override
  State<_AddAssetSheet> createState() => _AddAssetSheetState();
}

class _AddAssetSheetState extends State<_AddAssetSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _category = TextEditingController();
  final _price = TextEditingController();
  final _location = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _price.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<AppState>().assets.createAsset(
            name: _name.text.trim(),
            category: _category.text.trim(),
            purchasePrice: Money.parseToMinor(_price.text) ?? 0,
            location: _location.text.trim(),
          );
      if (!mounted) return;
      showSuccess(context, "Asset added.");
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
            const Text("Add asset",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _name,
              label: "Asset name",
              hint: "e.g. Delivery van, Deep freezer",
              icon: Icons.precision_manufacturing_outlined,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? "Name is required" : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _category,
              label: "Category (optional)",
              hint: "e.g. Vehicle, Equipment, Furniture",
              icon: Icons.category_outlined,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _price,
              label: "Purchase price",
              icon: Icons.payments_outlined,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) =>
                  Money.parseToMinor(v ?? "") == null
                      ? "Enter a valid amount"
                      : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _location,
              label: "Location (optional)",
              icon: Icons.location_on_outlined,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "Save asset",
              icon: Icons.check,
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
