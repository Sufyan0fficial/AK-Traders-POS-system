import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/api/api_client.dart";
import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../shared/widgets/widgets.dart";

/// Customers: list + search, add, ledger view, due collection.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  List<Customer> _customers = [];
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
      final customers =
          await context.read<AppState>().customers.customers(query: _query);
      if (!mounted) return;
      setState(() {
        _customers = customers;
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

  Future<void> _addCustomer() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AddCustomerSheet(),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    return Scaffold(
      appBar: AppBar(title: const Text("Customers")),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: SearchField(
              hint: "Search customers…",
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
        onPressed: _addCustomer,
        icon: const Icon(Icons.person_add_outlined),
        label: const Text("Add customer"),
      ),
    );
  }

  Widget _buildList(String currency) {
    if (_loading) return const LoadingView(message: "Loading customers…");
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    if (_customers.isEmpty) {
      return EmptyState(
        icon: Icons.people_outline,
        title: "No customers yet",
        subtitle: "Add customers to track dues and ledgers.",
        actionLabel: "Add customer",
        onAction: _addCustomer,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0,
            AppSpacing.screenPadding, 96),
        itemCount: _customers.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, i) {
          final c = _customers[i];
          return AppListRow(
            icon: Icons.person_outline,
            title: c.name,
            subtitle: [
              if (c.phone.isNotEmpty) c.phone,
              if (c.balance > 0)
                "Due ${Money.format(c.balance, currency: currency)}",
            ].join(" · "),
            trailing: c.balance > 0
                ? Money.format(c.balance, currency: currency)
                : null,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CustomerLedgerScreen(customer: c),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AddCustomerSheet extends StatefulWidget {
  const _AddCustomerSheet();

  @override
  State<_AddCustomerSheet> createState() => _AddCustomerSheetState();
}

class _AddCustomerSheetState extends State<_AddCustomerSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await context.read<AppState>().customers.createCustomer(Customer(
            id: "",
            name: _name.text.trim(),
            phone: _phone.text.trim(),
            email: _email.text.trim(),
            address: _address.text.trim(),
          ));
      if (!mounted) return;
      showSuccess(context, "Customer added.");
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) showError(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text("Add customer",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _name,
              label: "Name",
              icon: Icons.person_outline,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? "Enter a name"
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _phone,
              label: "Phone",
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
              icon: Icons.location_on_outlined,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "Add customer",
              loading: _loading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class CustomerLedgerScreen extends StatefulWidget {
  final Customer customer;
  const CustomerLedgerScreen({super.key, required this.customer});

  @override
  State<CustomerLedgerScreen> createState() => _CustomerLedgerScreenState();
}

class _CustomerLedgerScreenState extends State<CustomerLedgerScreen> {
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
          .customers
          .ledger(widget.customer.id);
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

  Future<void> _collectDue() async {
    final controller = TextEditingController();
    final amount = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Collect due"),
        content: AppTextField(
          controller: controller,
          label: "Amount received",
          icon: Icons.payments_outlined,
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext)
                .pop(Money.parseToMinor(controller.text)),
            child: const Text("Collect"),
          ),
        ],
      ),
    );
    if (amount == null || amount <= 0 || !mounted) return;
    try {
      await context.read<AppState>().customers.collectDue(
            customerId: widget.customer.id,
            amount: amount,
          );
      if (mounted) showSuccess(context, "Payment recorded.");
      _load();
    } on ApiException catch (e) {
      if (mounted) showError(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    final c = widget.customer;
    return Scaffold(
      appBar: AppBar(title: Text(c.name)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Current balance",
                              style: TextStyle(color: AppColors.muted)),
                          Text(
                            Money.format(c.balance, currency: currency),
                            style: moneyTextStyle.copyWith(
                                fontSize: 22, fontWeight: FontWeight.w700),
                          ),
                          if (c.phone.isNotEmpty)
                            Text(c.phone,
                                style:
                                    const TextStyle(color: AppColors.muted)),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _collectDue,
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text("Collect due"),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: _buildEntries(currency)),
        ],
      ),
    );
  }

  Widget _buildEntries(String currency) {
    if (_loading) return const LoadingView(message: "Loading ledger…");
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    if (_entries.isEmpty) {
      return const EmptyState(
        icon: Icons.menu_book_outlined,
        title: "No ledger entries yet",
        subtitle: "Sales and payments for this customer will appear here.",
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenPadding),
        itemCount: _entries.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, i) {
          final e = _entries[i];
          final isDebit = e.debit > 0;
          return AppListRow(
            icon: isDebit
                ? Icons.arrow_upward
                : Icons.arrow_downward,
            title: e.title,
            subtitle: [
              if (e.date.isNotEmpty) e.date.split("T").first,
              "Balance ${Money.format(e.balance, currency: currency)}",
            ].join(" · "),
            trailing: Money.format(isDebit ? e.debit : e.credit,
                currency: currency),
          );
        },
      ),
    );
  }
}
