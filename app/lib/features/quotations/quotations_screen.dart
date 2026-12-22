import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../shared/widgets/document_items_editor.dart";
import "../../shared/widgets/widgets.dart";

/// Quotations: list, create (optional customer, items, discount/tax),
/// and convert an accepted quotation into a sale.
class QuotationsScreen extends StatefulWidget {
  const QuotationsScreen({super.key});

  @override
  State<QuotationsScreen> createState() => _QuotationsScreenState();
}

class _QuotationsScreenState extends State<QuotationsScreen> {
  List<Quotation> _quotations = [];
  bool _loading = true;
  String? _error;
  String? _convertingId;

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
      final quotations =
          await context.read<AppState>().quotations.quotations();
      if (!mounted) return;
      setState(() {
        _quotations = quotations;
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
      MaterialPageRoute(builder: (_) => const CreateQuotationScreen()),
    );
    if (saved == true) _load();
  }

  Future<void> _convert(Quotation q) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Convert to sale?"),
        content: Text(
            "Quotation ${q.quoteNo.isEmpty ? "" : q.quoteNo} will become "
            "a sale and stock will be deducted."),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text("Convert"),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _convertingId = q.id);
    try {
      final sale =
          await context.read<AppState>().quotations.convert(q.id);
      if (!mounted) return;
      showSuccess(
          context,
          sale.invoiceNo.isEmpty
              ? "Converted to sale."
              : "Converted — invoice ${sale.invoiceNo}.");
      _load();
    } catch (e) {
      if (!mounted) return;
      showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _convertingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    return Scaffold(
      appBar: AppBar(title: const Text("Quotations")),
      body: _loading
          ? const LoadingView(message: "Loading quotations…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : _quotations.isEmpty
                  ? EmptyState(
                      icon: Icons.request_quote_outlined,
                      title: "No quotations yet",
                      subtitle:
                          "Create a quotation and convert it to a sale "
                          "when the customer accepts.",
                      actionLabel: "New quotation",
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
                        itemCount: _quotations.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, i) {
                          final q = _quotations[i];
                          final converted = q.status == "converted";
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppColors.primary
                                    .withValues(alpha: 0.10),
                                child: const Icon(
                                    Icons.request_quote_outlined,
                                    color: AppColors.primary,
                                    size: 20),
                              ),
                              title: Text(
                                  q.quoteNo.isEmpty
                                      ? "Quotation"
                                      : "Quotation ${q.quoteNo}",
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              subtitle: Text([
                                if (q.customerName.isNotEmpty)
                                  q.customerName,
                                if (q.status.isNotEmpty) q.status,
                                if (q.validUntil.isNotEmpty)
                                  "Valid till ${q.validUntil.split("T").first}",
                              ].join(" · ")),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    Money.format(q.total,
                                        currency: currency),
                                    style: moneyTextStyle.copyWith(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15),
                                  ),
                                  if (!converted)
                                    IconButton(
                                      tooltip: "Convert to sale",
                                      onPressed: _convertingId == q.id
                                          ? null
                                          : () => _convert(q),
                                      icon: _convertingId == q.id
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child:
                                                  CircularProgressIndicator(
                                                      strokeWidth: 2),
                                            )
                                          : const Icon(
                                              Icons.point_of_sale_outlined),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text("New quotation"),
      ),
    );
  }
}

class CreateQuotationScreen extends StatefulWidget {
  const CreateQuotationScreen({super.key});

  @override
  State<CreateQuotationScreen> createState() => _CreateQuotationScreenState();
}

class _CreateQuotationScreenState extends State<CreateQuotationScreen> {
  List<Customer> _customers = [];
  String? _customerId;
  List<DocumentItem> _items = [];
  final _discount = TextEditingController();
  final _validDays = TextEditingController(text: "7");
  bool _loadingCustomers = true;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  @override
  void dispose() {
    _discount.dispose();
    _validDays.dispose();
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    setState(() {
      _loadingCustomers = true;
      _error = null;
    });
    try {
      final customers = await context.read<AppState>().customers.customers();
      if (!mounted) return;
      setState(() {
        _customers = customers;
        _loadingCustomers = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loadingCustomers = false;
      });
    }
  }

  int get _subtotal => _items.fold<int>(0, (s, i) => s + i.lineTotal);
  int get _total =>
      _subtotal - (Money.parseToMinor(_discount.text) ?? 0);

  Future<void> _save() async {
    if (_items.isEmpty) {
      showError(context, "Add at least one item.");
      return;
    }
    final days = int.tryParse(_validDays.text.trim()) ?? 0;
    final validUntil = days > 0
        ? DateTime.now().add(Duration(days: days)).toIso8601String()
        : null;
    setState(() => _saving = true);
    try {
      await context.read<AppState>().quotations.createQuotation(
            customerId: _customerId,
            items: _items,
            discount: Money.parseToMinor(_discount.text) ?? 0,
            validUntil: validUntil,
          );
      if (!mounted) return;
      showSuccess(context, "Quotation saved.");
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
      appBar: AppBar(title: const Text("New quotation")),
      body: _loadingCustomers
          ? const LoadingView(message: "Loading customers…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _loadCustomers)
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.screenPadding),
                  children: [
                    DropdownButtonFormField<String?>(
                      value: _customerId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: "Customer (optional)",
                        prefixIcon: Icon(Icons.person_outline, size: 20),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                            value: null, child: Text("No customer")),
                        ..._customers.map((c) => DropdownMenuItem<String?>(
                              value: c.id,
                              child: Text(
                                  c.phone.isEmpty
                                      ? c.name
                                      : "${c.name} (${c.phone})",
                                  overflow: TextOverflow.ellipsis),
                            )),
                      ],
                      onChanged: (v) => setState(() => _customerId = v),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const Text("Items",
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: AppSpacing.sm),
                    DocumentItemsEditor(
                      items: _items,
                      onChanged: (items) => setState(() => _items = items),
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
                      controller: _validDays,
                      label: "Valid for (days)",
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("Total",
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 16)),
                        Text(Money.format(_total, currency: currency),
                            style: moneyTextStyle.copyWith(
                                fontWeight: FontWeight.w700, fontSize: 16)),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    PrimaryButton(
                      label: "Save quotation",
                      icon: Icons.check,
                      loading: _saving,
                      onPressed: _save,
                    ),
                  ],
                ),
    );
  }
}
