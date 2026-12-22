import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../shared/widgets/document_items_editor.dart";
import "../../shared/widgets/widgets.dart";

/// Stock transfer between stores/warehouses:
/// pick source + destination locations and items, then
/// POST /inventory/transfers.
class StockTransferScreen extends StatefulWidget {
  const StockTransferScreen({super.key});

  @override
  State<StockTransferScreen> createState() => _StockTransferScreenState();
}

class _StockTransferScreenState extends State<StockTransferScreen> {
  List<StockLocation> _locations = [];
  StockLocation? _from;
  StockLocation? _to;
  List<DocumentItem> _items = [];
  bool _loading = true;
  String? _error;
  bool _saving = false;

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
      final locations =
          await context.read<AppState>().transfers.locations();
      if (!mounted) return;
      setState(() {
        _locations = locations;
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

  Future<void> _submit() async {
    if (_from == null || _to == null) {
      showError(context, "Select both locations.");
      return;
    }
    if (_from!.id == _to!.id && _from!.kind == _to!.kind) {
      showError(context, "Source and destination must be different.");
      return;
    }
    if (_items.isEmpty) {
      showError(context, "Add at least one item to transfer.");
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppState>().transfers.createTransfer(
            from: _from!,
            to: _to!,
            items: _items,
          );
      if (!mounted) return;
      showSuccess(context,
          "Transfer completed: ${_from!.name} → ${_to!.name}.");
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e.toString());
    }
  }

  Widget _locationDropdown({
    required String label,
    required IconData icon,
    required StockLocation? value,
    required ValueChanged<StockLocation?> onChanged,
  }) {
    return DropdownButtonFormField<StockLocation>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20),
      ),
      items: _locations
          .map((l) => DropdownMenuItem(
                value: l,
                child: Text(l.label, overflow: TextOverflow.ellipsis),
              ))
          .toList(),
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Stock transfer")),
      body: _loading
          ? const LoadingView(message: "Loading locations…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : _locations.length < 2
                  ? const EmptyState(
                      icon: Icons.warehouse_outlined,
                      title: "Need at least two locations",
                      subtitle:
                          "Add another store or warehouse before "
                          "transferring stock between them.",
                    )
                  : ListView(
                      padding:
                          const EdgeInsets.all(AppSpacing.screenPadding),
                      children: [
                        _locationDropdown(
                          label: "From",
                          icon: Icons.output_outlined,
                          value: _from,
                          onChanged: (v) => setState(() => _from = v),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _locationDropdown(
                          label: "To",
                          icon: Icons.input_outlined,
                          value: _to,
                          onChanged: (v) => setState(() => _to = v),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const Text("Items",
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: AppSpacing.sm),
                        DocumentItemsEditor(
                          items: _items,
                          onChanged: (items) =>
                              setState(() => _items = items),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        PrimaryButton(
                          label: "Transfer stock",
                          icon: Icons.swap_horiz,
                          loading: _saving,
                          onPressed: _submit,
                        ),
                      ],
                    ),
    );
  }
}
