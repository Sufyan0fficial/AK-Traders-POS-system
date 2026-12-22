import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../shared/widgets/widgets.dart";

/// Accounting: cash/bank accounts with balances, income & expense
/// entries (list + add). Tabs: Transactions · Accounts.
class AccountingScreen extends StatefulWidget {
  const AccountingScreen({super.key});

  @override
  State<AccountingScreen> createState() => _AccountingScreenState();
}

class _AccountingScreenState extends State<AccountingScreen> {
  List<Account> _accounts = [];
  List<TransactionEntry> _transactions = [];
  bool _loading = true;
  String? _error;
  String _filter = ""; // "" all | income | expense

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
      final svc = context.read<AppState>().accounting;
      final accounts = await svc.accounts();
      final transactions =
          await svc.transactions(type: _filter.isEmpty ? null : _filter);
      if (!mounted) return;
      setState(() {
        _accounts = accounts;
        _transactions = transactions;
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

  Future<void> _addTransaction(String type) async {
    if (_accounts.isEmpty) {
      showError(context, "Add an account first (Accounts tab).");
      return;
    }
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _AddTransactionSheet(type: type, accounts: _accounts),
    );
    if (saved == true) _load();
  }

  Future<void> _addAccount() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AddAccountSheet(),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Accounting"),
          bottom: const TabBar(
            tabs: [
              Tab(text: "Transactions"),
              Tab(text: "Accounts"),
            ],
          ),
        ),
        body: _loading
            ? const LoadingView(message: "Loading accounting…")
            : _error != null
                ? ErrorState(message: _error!, onRetry: _load)
                : TabBarView(
                    children: [
                      _transactionsTab(currency),
                      _accountsTab(currency),
                    ],
                  ),
      ),
    );
  }

  Widget _transactionsTab(String currency) {
    final income = _transactions
        .where((t) => t.isIncome)
        .fold<int>(0, (s, t) => s + t.amount);
    final expense = _transactions
        .where((t) => !t.isIncome)
        .fold<int>(0, (s, t) => s + t.amount);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding,
              AppSpacing.screenPadding, AppSpacing.screenPadding, 0),
          child: Row(
            children: [
              Expanded(
                child: KpiCard(
                  label: "Income (shown)",
                  value: Money.format(income, currency: currency),
                  icon: Icons.trending_up,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: KpiCard(
                  label: "Expenses (shown)",
                  value: Money.format(expense, currency: currency),
                  icon: Icons.trending_down,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Row(
            children: [
              for (final (value, label) in [
                ("", "All"),
                ("income", "Income"),
                ("expense", "Expenses"),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: _filter == value,
                    onSelected: (_) {
                      setState(() => _filter = value);
                      _load();
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _transactions.isEmpty
              ? EmptyState(
                  icon: Icons.account_balance_wallet_outlined,
                  title: "No transactions yet",
                  subtitle:
                      "Record income and expenses against your accounts.",
                  actionLabel: "Add expense",
                  onAction: () => _addTransaction("expense"),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screenPadding,
                        0,
                        AppSpacing.screenPadding,
                        96),
                    itemCount: _transactions.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final t = _transactions[i];
                      return AppListRow(
                        icon: t.isIncome
                            ? Icons.arrow_downward
                            : Icons.arrow_upward,
                        title: t.category.isEmpty
                            ? (t.isIncome ? "Income" : "Expense")
                            : t.category,
                        subtitle: [
                          if (t.accountName.isNotEmpty) t.accountName,
                          if (t.date.isNotEmpty) t.date.split("T").first,
                          if (t.note.isNotEmpty) t.note,
                        ].join(" · "),
                        trailing:
                            "${t.isIncome ? "+" : "−"}${Money.format(t.amount, currency: currency)}",
                      );
                    },
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _addTransaction("income"),
                  icon: const Icon(Icons.add, color: AppColors.success),
                  label: const Text("Income",
                      style: TextStyle(color: AppColors.success)),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _addTransaction("expense"),
                  icon: const Icon(Icons.remove, color: AppColors.error),
                  label: const Text("Expense",
                      style: TextStyle(color: AppColors.error)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _accountsTab(String currency) {
    if (_accounts.isEmpty) {
      return EmptyState(
        icon: Icons.account_balance_outlined,
        title: "No accounts yet",
        subtitle: "Add your cash and bank accounts to track balances.",
        actionLabel: "Add account",
        onAction: _addAccount,
      );
    }
    final total = _accounts.fold<int>(0, (s, a) => s + a.balance);
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              itemCount: _accounts.length + 1,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) {
                if (i == _accounts.length) {
                  return AppListRow(
                    icon: Icons.summarize_outlined,
                    title: "Total balance",
                    trailing: Money.format(total, currency: currency),
                  );
                }
                final a = _accounts[i];
                return AppListRow(
                  icon: a.type == "bank"
                      ? Icons.account_balance_outlined
                      : Icons.payments_outlined,
                  title: a.name,
                  subtitle: a.type == "bank" ? "Bank" : "Cash",
                  trailing: Money.format(a.balance, currency: currency),
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: PrimaryButton(
            label: "Add account",
            icon: Icons.add,
            onPressed: _addAccount,
          ),
        ),
      ],
    );
  }
}

class _AddTransactionSheet extends StatefulWidget {
  final String type; // income | expense
  final List<Account> accounts;
  const _AddTransactionSheet({required this.type, required this.accounts});

  @override
  State<_AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<_AddTransactionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _category = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _accountId;
  bool _saving = false;

  bool get _isIncome => widget.type == "income";

  @override
  void initState() {
    super.initState();
    if (widget.accounts.isNotEmpty) _accountId = widget.accounts.first.id;
  }

  @override
  void dispose() {
    _category.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final minor = Money.parseToMinor(_amount.text);
    if (minor == null || minor <= 0) {
      showError(context, "Enter a valid amount.");
      return;
    }
    if (_accountId == null) {
      showError(context, "Select an account.");
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppState>().accounting.createTransaction(
            type: widget.type,
            category: _category.text.trim(),
            accountId: _accountId!,
            amount: minor,
            note: _note.text.trim(),
          );
      if (!mounted) return;
      showSuccess(
          context, _isIncome ? "Income recorded." : "Expense recorded.");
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
            Text(_isIncome ? "Add income" : "Add expense",
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _category,
              label: "Category",
              hint: _isIncome ? "e.g. Other income" : "e.g. Rent, Utilities",
              icon: Icons.category_outlined,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? "Category is required"
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _amount,
              label: "Amount",
              icon: Icons.payments_outlined,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) =>
                  Money.parseToMinor(v ?? "") == null
                      ? "Enter a valid amount"
                      : null,
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              value: _accountId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: "Account",
                prefixIcon:
                    Icon(Icons.account_balance_wallet_outlined, size: 20),
              ),
              items: widget.accounts
                  .map((a) => DropdownMenuItem(
                        value: a.id,
                        child: Text(a.name,
                            overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _accountId = v),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _note,
              label: "Note (optional)",
              icon: Icons.note_outlined,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: _isIncome ? "Save income" : "Save expense",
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

class _AddAccountSheet extends StatefulWidget {
  const _AddAccountSheet();

  @override
  State<_AddAccountSheet> createState() => _AddAccountSheetState();
}

class _AddAccountSheetState extends State<_AddAccountSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _opening = TextEditingController();
  String _type = "cash";
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<AppState>().accounting.createAccount(
            name: _name.text.trim(),
            type: _type,
            openingBalance: Money.parseToMinor(_opening.text) ?? 0,
          );
      if (!mounted) return;
      showSuccess(context, "Account added.");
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
            const Text("Add account",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _name,
              label: "Account name",
              hint: "e.g. Cash drawer, Meezan Bank",
              icon: Icons.account_balance_wallet_outlined,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? "Name is required" : null,
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              value: _type,
              decoration: const InputDecoration(
                labelText: "Type",
                prefixIcon: Icon(Icons.category_outlined, size: 20),
              ),
              items: const [
                DropdownMenuItem(value: "cash", child: Text("Cash")),
                DropdownMenuItem(value: "bank", child: Text("Bank")),
              ],
              onChanged: (v) => setState(() => _type = v ?? "cash"),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _opening,
              label: "Opening balance (optional)",
              icon: Icons.payments_outlined,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "Save account",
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
