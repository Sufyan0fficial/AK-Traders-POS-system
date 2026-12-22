import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../shared/widgets/widgets.dart";
import "../customers/customers_screen.dart";

/// More tab: account/business settings + entry points to modules.
/// Modules not yet built are listed honestly as "Coming soon" — they are
/// planned (docs/FEATURE_INVENTORY.md), not implemented.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.user;
    final business = state.currentBusiness;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: AppColors.primary.withValues(alpha: 0.12),
              child: const Icon(Icons.person_outline,
                  color: AppColors.primary),
            ),
            title: Text(user?.name ?? "Account",
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(user?.email ?? ""),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: AppColors.primary.withValues(alpha: 0.12),
              child: const Icon(Icons.storefront_outlined,
                  color: AppColors.primary),
            ),
            title: Text(business?.name ?? "No business selected",
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text([
              if (business?.type.isNotEmpty ?? false) business!.type,
              business?.currency ?? "",
              if (business?.role.isNotEmpty ?? false) business!.role,
            ].join(" · ")),
            trailing: TextButton(
              onPressed: state.showBusinessPicker,
              child: const Text("Switch"),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const Text("Manage",
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.people_outline,
          title: "Customers",
          subtitle: "Customer list, ledgers, due collection",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CustomersScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.receipt_long_outlined,
          title: "Sales history",
          subtitle: "Recent invoices for this business",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SalesHistoryScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const Text("Coming soon",
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: AppSpacing.sm),
        ...const [
          (Icons.shopping_bag_outlined, "Purchases & suppliers"),
          (Icons.account_balance_outlined, "Accounting, income & expenses"),
          (Icons.groups_outlined, "HRM, attendance & payroll"),
          (Icons.bar_chart_outlined, "Reports & analytics"),
          (Icons.warehouse_outlined, "Warehouses & stock transfers"),
          (Icons.settings_outlined, "Business settings"),
        ].map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Card(
              child: ListTile(
                enabled: false,
                leading: Icon(item.$1),
                title: Text(item.$2),
                trailing: const Chip(
                  label: Text("Planned", style: TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: const Text("Log out?"),
                content: const Text(
                    "Your data stays safe in the cloud; log in again on "
                    "this or any device to restore it."),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: const Text("Cancel"),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    child: const Text("Log out"),
                  ),
                ],
              ),
            );
            if (ok == true) await state.logout();
          },
          icon: const Icon(Icons.logout, color: AppColors.error),
          label: const Text("Log out",
              style: TextStyle(color: AppColors.error)),
        ),
      ],
    );
  }
}

class SalesHistoryScreen extends StatefulWidget {
  const SalesHistoryScreen({super.key});

  @override
  State<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends State<SalesHistoryScreen> {
  List<Sale> _sales = [];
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
      final sales = await context.read<AppState>().sales.sales();
      if (!mounted) return;
      setState(() {
        _sales = sales;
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

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    return Scaffold(
      appBar: AppBar(title: const Text("Sales history")),
      body: _loading
          ? const LoadingView(message: "Loading sales…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : _sales.isEmpty
                  ? const EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: "No sales yet",
                      subtitle: "Completed POS sales will appear here.",
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding:
                            const EdgeInsets.all(AppSpacing.screenPadding),
                        itemCount: _sales.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, i) {
                          final s = _sales[i];
                          return AppListRow(
                            icon: Icons.receipt_outlined,
                            title: s.invoiceNo.isEmpty
                                ? "Sale"
                                : "Invoice ${s.invoiceNo}",
                            subtitle: [
                              if (s.customerName.isNotEmpty) s.customerName,
                              if (s.createdAt.isNotEmpty)
                                s.createdAt.split("T").first,
                              if (s.due > 0)
                                "Due ${Money.format(s.due, currency: currency)}",
                            ].join(" · "),
                            trailing:
                                Money.format(s.total, currency: currency),
                          );
                        },
                      ),
                    ),
    );
  }
}
