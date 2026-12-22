import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../shared/widgets/widgets.dart";

/// Reports: sales, profit and stock summaries from
/// GET /reports/sales|profit|stock. Figures render as KPI cards;
/// row data (when provided) renders as a simple list.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ReportSummary? _sales;
  ReportSummary? _profit;
  ReportSummary? _stock;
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
      final svc = context.read<AppState>().reports;
      final results = await Future.wait([
        svc.sales(),
        svc.profit(),
        svc.stock(),
      ]);
      if (!mounted) return;
      setState(() {
        _sales = results[0];
        _profit = results[1];
        _stock = results[2];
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
      appBar: AppBar(title: const Text("Reports")),
      body: _loading
          ? const LoadingView(message: "Loading reports…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.screenPadding),
                    children: [
                      _section("Sales", Icons.point_of_sale_outlined,
                          _sales, currency),
                      _section("Profit", Icons.trending_up, _profit,
                          currency),
                      _section("Stock", Icons.inventory_2_outlined,
                          _stock, currency),
                    ],
                  ),
                ),
    );
  }

  Widget _section(String title, IconData icon, ReportSummary? report,
      String currency) {
    final figures = report?.figures ?? const <String, int>{};
    final rows = report?.rows ?? const <Map<String, dynamic>>[];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Text(title,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (figures.isEmpty && rows.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Text("No data yet for this report.",
                    style: TextStyle(color: AppColors.muted)),
              ),
            )
          else ...[
            if (figures.isNotEmpty)
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 1.9,
                children: figures.entries
                    .map((e) => KpiCard(
                          label: _label(e.key),
                          value: _isCount(e.key)
                              ? "${e.value}"
                              : Money.format(e.value, currency: currency),
                          icon: icon,
                        ))
                    .toList(),
              ),
            if (rows.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              ...rows.take(20).map((row) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: AppListRow(
                      icon: icon,
                      title: _rowTitle(row),
                      subtitle: _rowSubtitle(row, currency),
                      trailing: _rowTrailing(row, currency),
                    ),
                  )),
            ],
          ],
        ],
      ),
    );
  }

  bool _isCount(String key) {
    final k = key.toLowerCase();
    return k.contains("count") ||
        k.contains("quantity") ||
        k.contains("orders") ||
        k.contains("items") ||
        k.contains("units");
  }

  /// "totalSales" -> "Total sales"
  String _label(String key) {
    final spaced = key.replaceAllMapped(
        RegExp(r"(?<=[a-z0-9])(?=[A-Z])"), (_) => " ");
    if (spaced.isEmpty) return key;
    return spaced[0].toUpperCase() + spaced.substring(1);
  }

  String _rowTitle(Map<String, dynamic> row) {
    for (final key in ["name", "productName", "date", "_id", "label", "category"]) {
      final v = row[key]?.toString();
      if (v != null && v.isNotEmpty) return v.split("T").first;
    }
    return "Entry";
  }

  String? _rowSubtitle(Map<String, dynamic> row, String currency) {
    final parts = <String>[];
    row.forEach((k, v) {
      if (v is num &&
          !["total", "amount", "value", "sales", "profit"].contains(k)) {
        parts.add(
            "${_label(k)}: ${_isCount(k) ? v.round() : Money.format(v.round(), currency: currency)}");
      }
    });
    return parts.isEmpty ? null : parts.take(3).join(" · ");
  }

  String? _rowTrailing(Map<String, dynamic> row, String currency) {
    for (final key in ["total", "amount", "value", "sales", "profit"]) {
      final v = row[key];
      if (v is num) return Money.format(v.round(), currency: currency);
    }
    return null;
  }
}
