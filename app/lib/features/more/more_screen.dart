import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../shared/widgets/widgets.dart";
import "../accounting/accounting_screen.dart";
import "../ai/ai_assistant_screen.dart";
import "../assets/assets_screen.dart";
import "../customers/customers_screen.dart";
import "../hrm/hrm_screen.dart";
import "../inventory/transfer_screen.dart";
import "../loans/loans_screen.dart";
import "../notifications/notifications_screen.dart";
import "../online_store/online_store_screen.dart";
import "../production/production_screen.dart";
import "../purchases/purchases_screen.dart";
import "../quotations/quotations_screen.dart";
import "../reports/reports_screen.dart";
import "../sales/invoice_screen.dart";
import "../settings/business_settings_screen.dart";
import "../suppliers/suppliers_screen.dart";
import "../warranty/warranty_screen.dart";

/// More tab: account/business settings + entry points to modules.
/// Only device-plugin features (camera scan, thermal print) remain
/// labelled as needing a device build — nothing is faked.
class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _loadUnread();
  }

  Future<void> _loadUnread() async {
    try {
      final count =
          await context.read<AppState>().notifications.unreadCount();
      if (!mounted) return;
      setState(() => _unread = count);
    } catch (_) {
      // Badge is best-effort; the notifications screen shows errors.
    }
  }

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
          icon: Icons.local_shipping_outlined,
          title: "Suppliers",
          subtitle: "Supplier list, ledgers, payables",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SuppliersScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.shopping_bag_outlined,
          title: "Purchases",
          subtitle: "Stock purchases from suppliers",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const PurchasesScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.receipt_long_outlined,
          title: "Sales history",
          subtitle: "Recent invoices — tap one to view the invoice",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SalesHistoryScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.request_quote_outlined,
          title: "Quotations",
          subtitle: "Quotes you can convert into sales",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const QuotationsScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.swap_horiz,
          title: "Stock transfer",
          subtitle: "Move stock between stores and warehouses",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const StockTransferScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.account_balance_outlined,
          title: "Accounting",
          subtitle: "Cash/bank accounts, income & expenses",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AccountingScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.bar_chart_outlined,
          title: "Reports",
          subtitle: "Sales, profit and stock summaries",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ReportsScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.groups_outlined,
          title: "HRM",
          subtitle: "Employees, attendance, leaves, payroll",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const HrmScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.handshake_outlined,
          title: "Loans & investors",
          subtitle: "Borrowed/lent money, investor capital",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const LoansScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.precision_manufacturing_outlined,
          title: "Assets",
          subtitle: "Equipment, vehicles, furniture register",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AssetsScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.verified_user_outlined,
          title: "Warranty",
          subtitle: "Warranty register and claims",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const WarrantyScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.factory_outlined,
          title: "Production",
          subtitle: "Recipes (BOM) and production orders",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ProductionScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.notifications_outlined,
          title: "Notifications",
          subtitle: "Low-stock, due and approval alerts",
          trailing: _unread > 0 ? "$_unread new" : null,
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const NotificationsScreen()),
            );
            _loadUnread();
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.settings_outlined,
          title: "Business settings",
          subtitle: "Currency, tax rate, invoice prefix",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
                builder: (_) => const BusinessSettingsScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.storefront_outlined,
          title: "Online store",
          subtitle: "Storefront settings and online orders",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const OnlineStoreScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.smart_toy_outlined,
          title: "AI assistant",
          subtitle: "Ask about sales, stock and dues",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AiAssistantScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppListRow(
          icon: Icons.print_outlined,
          title: "Invoices & receipts",
          subtitle: "View invoice / receipt text for any sale",
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SalesHistoryScreen()),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const Text("Needs a device build",
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: AppSpacing.sm),
        ...const [
          (
            Icons.photo_camera_outlined,
            "Camera barcode scanning",
            "Manual barcode entry works in POS today"
          ),
          (
            Icons.print_outlined,
            "Thermal printing & PDF share",
            "Invoice/receipt view + copy text works today"
          ),
        ].map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Card(
              child: ListTile(
                enabled: false,
                leading: Icon(item.$1),
                title: Text(item.$2),
                subtitle: Text(item.$3),
                trailing: const Chip(
                  label:
                      Text("Device plugin", style: TextStyle(fontSize: 11)),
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
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                    builder: (_) =>
                                        InvoiceScreen(sale: s)),
                              );
                              _load();
                            },
                          );
                        },
                      ),
                    ),
    );
  }
}
