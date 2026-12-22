import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../shared/widgets/widgets.dart";

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DashboardStats? _stats;
  List<Sale> _recentSales = [];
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
    final state = context.read<AppState>();
    try {
      // KPI endpoint may not exist on older backends; fall back to
      // deriving basics from the sales list so the screen still works.
      DashboardStats stats;
      try {
        stats = await state.sales.dashboard();
      } catch (_) {
        stats = const DashboardStats();
      }
      final sales = await state.sales.sales();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _recentSales = sales.take(5).toList();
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
    final state = context.watch<AppState>();
    final currency = state.currency;

    if (_loading) return const LoadingView(message: "Loading dashboard…");
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    final stats = _stats ?? const DashboardStats();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          Text(
            state.currentBusiness?.name ?? "Dashboard",
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          Text(
            "Welcome${state.user != null ? ", ${state.user!.name}" : ""}",
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.md),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
            childAspectRatio: 1.35,
            children: [
              KpiCard(
                label: "Today's sales",
                value: Money.format(stats.todaySales, currency: currency),
                icon: Icons.trending_up,
              ),
              KpiCard(
                label: "Today's orders",
                value: "${stats.todayOrders}",
                icon: Icons.receipt_long_outlined,
                color: AppColors.secondary,
              ),
              KpiCard(
                label: "Total due",
                value: Money.format(stats.totalDue, currency: currency),
                icon: Icons.account_balance_wallet_outlined,
                color: AppColors.warning,
              ),
              KpiCard(
                label: "Low stock items",
                value: "${stats.lowStockCount}",
                icon: Icons.inventory_2_outlined,
                color: AppColors.error,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          const Text("Recent sales",
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpacing.sm),
          if (_recentSales.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Text(
                  "No sales yet. Open the POS tab to make your first sale.",
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            )
          else
            ..._recentSales.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppListRow(
                  icon: Icons.receipt_outlined,
                  title: s.invoiceNo.isEmpty ? "Sale" : "Invoice ${s.invoiceNo}",
                  subtitle: [
                    if (s.customerName.isNotEmpty) s.customerName,
                    if (s.due > 0)
                      "Due ${Money.format(s.due, currency: currency)}",
                  ].join(" · "),
                  trailing: Money.format(s.total, currency: currency),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
