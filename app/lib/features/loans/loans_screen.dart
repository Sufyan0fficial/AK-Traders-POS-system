import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../shared/widgets/widgets.dart";

/// Loans (taken/given, repay) and investors (add, payout).
class LoansScreen extends StatefulWidget {
  const LoansScreen({super.key});

  @override
  State<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends State<LoansScreen> {
  List<Loan> _loans = [];
  List<Investor> _investors = [];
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
      final svc = context.read<AppState>().loans;
      final loans = await svc.loans();
      var investors = <Investor>[];
      try {
        investors = await svc.investors();
      } catch (_) {
        investors = [];
      }
      if (!mounted) return;
      setState(() {
        _loans = loans;
        _investors = investors;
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

  Future<void> _repay({required String title, required int balance, required Future<void> Function(int amount) action}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RepaySheet(title: title, balance: balance, action: action),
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
          title: const Text("Loans & investors"),
          bottom: const TabBar(
            tabs: [Tab(text: "Loans"), Tab(text: "Investors")],
          ),
        ),
        body: _loading
            ? const LoadingView(message: "Loading loans…")
            : _error != null
                ? ErrorState(message: _error!, onRetry: _load)
                : TabBarView(
                    children: [_loansTab(currency), _investorsTab(currency)],
                  ),
      ),
    );
  }

  Widget _loansTab(String currency) {
    final outstanding =
        _loans.fold<int>(0, (s, l) => s + l.balance);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding,
              AppSpacing.screenPadding, AppSpacing.screenPadding, 0),
          child: KpiCard(
            label: "Outstanding balance",
            value: Money.format(outstanding, currency: currency),
            icon: Icons.handshake_outlined,
          ),
        ),
        Expanded(
          child: _loans.isEmpty
              ? EmptyState(
                  icon: Icons.handshake_outlined,
                  title: "No loans yet",
                  subtitle: "Track money borrowed or lent, with repayments.",
                  actionLabel: "Add loan",
                  onAction: () => _sheet(const _AddLoanSheet()),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.screenPadding),
                    itemCount: _loans.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final l = _loans[i];
                      final taken = true;
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                AppColors.primary.withValues(alpha: 0.10),
                            child: Icon(
                              taken
                                  ? Icons.arrow_downward
                                  : Icons.arrow_upward,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          title: Text(l.party,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600)),
                          subtitle: Text([
                            taken ? "Loan taken" : "Loan given",
                            "Principal ${Money.format(l.principal, currency: currency)}",
                            if (l.dueDate.isNotEmpty)
                              "Due ${l.dueDate.split("T").first}",
                            if (l.note.isNotEmpty) l.note,
                          ].join(" · ")),
                          trailing: l.balance > 0
                              ? FilledButton.tonal(
                                  onPressed: () => _repay(
                                    title: "Repay ${l.party}",
                                    balance: l.balance,
                                    action: (amount) => context
                                        .read<AppState>()
                                        .loans
                                        .repayLoan(l.id, amount),
                                  ),
                                  child: Text(
                                      "Repay ${Money.format(l.balance, currency: currency)}"),
                                )
                              : const Chip(
                                  label: Text("Settled",
                                      style: TextStyle(fontSize: 11)),
                                  visualDensity: VisualDensity.compact,
                                ),
                        ),
                      );
                    },
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: PrimaryButton(
            label: "Add loan",
            icon: Icons.add,
            onPressed: () => _sheet(const _AddLoanSheet()),
          ),
        ),
      ],
    );
  }

  Widget _investorsTab(String currency) {
    final total =
        _investors.fold<int>(0, (s, i) => s + i.investment);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding,
              AppSpacing.screenPadding, AppSpacing.screenPadding, 0),
          child: KpiCard(
            label: "Total investment",
            value: Money.format(total, currency: currency),
            icon: Icons.trending_up,
            color: AppColors.success,
          ),
        ),
        Expanded(
          child: _investors.isEmpty
              ? EmptyState(
                  icon: Icons.trending_up,
                  title: "No investors yet",
                  subtitle: "Record investor capital and profit shares.",
                  actionLabel: "Add investor",
                  onAction: () => _sheet(const _AddInvestorSheet()),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.screenPadding),
                    itemCount: _investors.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final inv = _investors[i];
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                AppColors.success.withValues(alpha: 0.12),
                            child: const Icon(Icons.person_outline,
                                color: AppColors.success, size: 20),
                          ),
                          title: Text(inv.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600)),
                          subtitle: Text([
                            "Invested ${Money.format(inv.investment, currency: currency)}",
                            if (inv.sharePercent > 0)
                              "${inv.sharePercent.toStringAsFixed(inv.sharePercent % 1 == 0 ? 0 : 1)}% share",
                            if (inv.phone.isNotEmpty) inv.phone,
                          ].join(" · ")),
                          trailing: inv.balance > 0
                              ? FilledButton.tonal(
                                  onPressed: () => _repay(
                                    title: "Payout to ${inv.name}",
                                    balance: inv.balance,
                                    action: (amount) => context
                                        .read<AppState>()
                                        .loans
                                        .repayInvestor(inv.id, amount),
                                  ),
                                  child: const Text("Payout"),
                                )
                              : null,
                        ),
                      );
                    },
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: PrimaryButton(
            label: "Add investor",
            icon: Icons.add,
            onPressed: () => _sheet(const _AddInvestorSheet()),
          ),
        ),
      ],
    );
  }
}

class _RepaySheet extends StatefulWidget {
  final String title;
  final int balance;
  final Future<void> Function(int amount) action;
  const _RepaySheet(
      {required this.title, required this.balance, required this.action});

  @override
  State<_RepaySheet> createState() => _RepaySheetState();
}

class _RepaySheetState extends State<_RepaySheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final minor = Money.parseToMinor(_amount.text);
    if (minor == null || minor <= 0) {
      showError(context, "Enter a valid amount.");
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.action(minor);
      if (!mounted) return;
      showSuccess(context, "Payment recorded.");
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
            Text(widget.title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.sm),
            Text(
                "Outstanding: ${Money.format(widget.balance, currency: currency)}",
                style: const TextStyle(color: AppColors.muted)),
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
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "Record payment",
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

class _AddLoanSheet extends StatefulWidget {
  const _AddLoanSheet();

  @override
  State<_AddLoanSheet> createState() => _AddLoanSheetState();
}

class _AddLoanSheetState extends State<_AddLoanSheet> {
  final _formKey = GlobalKey<FormState>();
  final _party = TextEditingController();
  final _principal = TextEditingController();
  final _dueDate = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _party.dispose();
    _principal.dispose();
    _dueDate.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<AppState>().loans.createLoan(
            party: _party.text.trim(),
            direction: "taken",
            principal: Money.parseToMinor(_principal.text) ?? 0,
            dueDate: _dueDate.text.trim(),
            note: _note.text.trim(),
          );
      if (!mounted) return;
      showSuccess(context, "Loan added.");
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
            const Text("Add loan",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _party,
              label: "Lender name",
              icon: Icons.person_outline,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? "Name is required" : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _principal,
              label: "Principal amount",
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
              controller: _dueDate,
              label: "Due date (yyyy-MM-dd, optional)",
              icon: Icons.calendar_today_outlined,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _note,
              label: "Note / terms (optional)",
              icon: Icons.note_outlined,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "Save loan",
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

class _AddInvestorSheet extends StatefulWidget {
  const _AddInvestorSheet();

  @override
  State<_AddInvestorSheet> createState() => _AddInvestorSheetState();
}

class _AddInvestorSheetState extends State<_AddInvestorSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _investment = TextEditingController();
  final _share = TextEditingController();
  final _phone = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _investment.dispose();
    _share.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<AppState>().loans.createInvestor(
            name: _name.text.trim(),
            investment: Money.parseToMinor(_investment.text) ?? 0,
            sharePercent: double.tryParse(_share.text.trim()) ?? 0,
            phone: _phone.text.trim(),
          );
      if (!mounted) return;
      showSuccess(context, "Investor added.");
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
            const Text("Add investor",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _name,
              label: "Investor name",
              icon: Icons.person_outline,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? "Name is required" : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _investment,
              label: "Investment amount",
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
              controller: _share,
              label: "Profit share % (optional)",
              icon: Icons.percent_outlined,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _phone,
              label: "Phone (optional)",
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "Save investor",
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
