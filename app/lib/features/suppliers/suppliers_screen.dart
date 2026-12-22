import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../shared/widgets/widgets.dart";

/// Suppliers: list + search, add, ledger view, pay outstanding dues.
class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  List<Supplier> _suppliers = [];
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
      final suppliers =
          await context.read<AppState>().suppliers.suppliers(query: _query);
      if (!mounted) return;
      setState(() {
        _suppliers = suppliers;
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

  Future<void> _addSupplier() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AddSupplierSheet(),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    return Scaffold(
      appBar: AppBar(title: const Text("Suppliers")),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: SearchField(
              hint: "Search suppliers…",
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
        onPressed: _addSupplier,
        icon: const Icon(Icons.person_add_outlined),
        label: const Text("Add supplier"),
      ),
    );
  }

  Widget _buildList(String currency) {
    if (_loading) return const LoadingView(message: "Loading suppliers…");
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    if (_suppliers.isEmpty) {
      return EmptyState(
        icon: Icons.local_shipping_outlined,
        title: "No suppliers yet",
        subtitle: "Add suppliers to record purchases and payables.",
        actionLabel: "Add supplier",
        onAction: _addSupplier,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding, 0, AppSpacing.screenPadding, 96),
        itemCount: _suppliers.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, i) {
          final s = _suppliers[i];
          return AppListRow(
            icon: Icons.local_shipping_outlined,
            title: s.name,
            subtitle: [
              if (s.phone.isNotEmpty) s.phone,
              if (s.balance > 0)
                "Payable ${Money.format(s.balance, currency: currency)}",
            ].join(" · "),
            trailing: s.balance > 0
                ? Money.format(s.balance, currency: currency)
                : null,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => SupplierLedgerScreen(supplier: s)),
              );
              _load();
            },
          );
        },
      ),
    );
  }
}

class _AddSupplierSheet extends StatefulWidget {
  const _AddSupplierSheet();

  @override
  State<_AddSupplierSheet> createState() => _AddSupplierSheetState();
}

class _AddSupplierSheetState extends State<_AddSupplierSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<AppState>().suppliers.createSupplier(Supplier(
            id: "",
            name: _name.text.trim(),
            phone: _phone.text.trim(),
            email: _email.text.trim(),
            address: _address.text.trim(),
          ));
      if (!mounted) return;
      showSuccess(context, "Supplier added.");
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
            const Text("Add supplier",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _name,
              label: "Name",
              icon: Icons.person_outline,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? "Name is required" : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _phone,
              label: "Phone (optional)",
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _email,
              label: "Email (optional)",
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _address,
              label: "Address (optional)",
              icon: Icons.place_outlined,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "Save supplier",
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

/// Supplier ledger: purchases (credit) and payments (debit), with a
/// pay-supplier action for outstanding dues.
class SupplierLedgerScreen extends StatefulWidget {
  final Supplier supplier;
  const SupplierLedgerScreen({super.key, required this.supplier});

  @override
  State<SupplierLedgerScreen> createState() => _SupplierLedgerScreenState();
}

class _SupplierLedgerScreenState extends State<SupplierLedgerScreen> {
  List<LedgerEntry> _entries = [];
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
      final entries = await context
          .read<AppState>()
          .suppliers
          .ledger(widget.supplier.id);
      if (!mounted) return;
      setState(() {
        _entries = entries;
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

  Future<void> _pay() async {
    final controller = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text("Pay ${widget.supplier.name}"),
        content: AppTextField(
          controller: controller,
          label: "Amount",
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text("Pay"),
          ),
        ],
      ),
    );
    final minor = Money.parseToMinor(controller.text);
    controller.dispose();
    if (saved != true) return;
    if (minor == null || minor <= 0) {
      if (mounted) showError(context, "Enter a valid amount.");
      return;
    }
    try {
      await context.read<AppState>().suppliers.paySupplier(
            supplierId: widget.supplier.id,
            amount: minor,
          );
      if (!mounted) return;
      showSuccess(context, "Payment recorded.");
      _load();
    } catch (e) {
      if (!mounted) return;
      showError(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    return Scaffold(
      appBar: AppBar(title: Text(widget.supplier.name)),
      body: _loading
          ? const LoadingView(message: "Loading ledger…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : _entries.isEmpty
                  ? const EmptyState(
                      icon: Icons.menu_book_outlined,
                      title: "No ledger entries yet",
                      subtitle:
                          "Purchases and payments for this supplier will "
                          "appear here.",
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpacing.screenPadding,
                            AppSpacing.screenPadding,
                            AppSpacing.screenPadding,
                            96),
                        itemCount: _entries.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, i) {
                          final e = _entries[i];
                          final isPayment = e.debit > 0;
                          return AppListRow(
                            icon: isPayment
                                ? Icons.payments_outlined
                                : Icons.shopping_bag_outlined,
                            title: e.title,
                            subtitle: [
                              if (e.date.isNotEmpty) e.date.split("T").first,
                              "Balance ${Money.format(e.balance, currency: currency)}",
                            ].join(" · "),
                            trailing: Money.format(
                                isPayment ? e.debit : e.credit,
                                currency: currency),
                          );
                        },
                      ),
                    ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _pay,
        icon: const Icon(Icons.payments_outlined),
        label: const Text("Pay supplier"),
      ),
    );
  }
}
