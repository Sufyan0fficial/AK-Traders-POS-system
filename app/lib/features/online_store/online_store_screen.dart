import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../core/utils/weight.dart";
import "../../shared/widgets/widgets.dart";

/// Online store: storefront settings (enable/disable, slug, name,
/// description) + online orders with confirm / status actions.
class OnlineStoreScreen extends StatefulWidget {
  const OnlineStoreScreen({super.key});

  @override
  State<OnlineStoreScreen> createState() => _OnlineStoreScreenState();
}

class _OnlineStoreScreenState extends State<OnlineStoreScreen> {
  bool _enabled = false;
  final _slug = TextEditingController();
  final _name = TextEditingController();
  final _description = TextEditingController();
  List<OnlineOrder> _orders = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _ordersError;

  static const _statuses = [
    "pending",
    "confirmed",
    "shipped",
    "delivered",
    "cancelled",
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _slug.dispose();
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _ordersError = null;
    });
    final state = context.read<AppState>();
    try {
      final settings = await state.onlineStore.settings();
      if (!mounted) return;
      setState(() {
        _enabled = settings.enabled;
        _slug.text = settings.slug;
        _name.text = settings.name.isEmpty
            ? (state.currentBusiness?.name ?? "")
            : settings.name;
        _description.text = settings.description;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
    try {
      final orders = await state.onlineStore.orders();
      if (!mounted) return;
      setState(() => _orders = orders);
    } catch (e) {
      if (!mounted) return;
      setState(() => _ordersError = e.toString());
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final slug = _slug.text.trim().toLowerCase();
    if (_enabled && slug.isEmpty) {
      showError(context, "Choose a store slug (web address) first.");
      return;
    }
    if (slug.isNotEmpty &&
        !RegExp(r"^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$").hasMatch(slug)) {
      showError(context,
          "Slug: 3-50 lowercase letters, numbers and hyphens, starting and ending with a letter or number.");
      return;
    }
    setState(() => _saving = true);
    try {
      final saved =
          await context.read<AppState>().onlineStore.updateSettings(
                OnlineStoreSettings(
                  enabled: _enabled,
                  slug: slug,
                  name: _name.text.trim(),
                  description: _description.text.trim(),
                ),
              );
      if (!mounted) return;
      setState(() {
        _enabled = saved.enabled;
        if (saved.slug.isNotEmpty) _slug.text = saved.slug;
      });
      showSuccess(
          context,
          _enabled
              ? "Online store enabled (slug: $slug)."
              : "Online store settings saved (store is off).");
    } catch (e) {
      if (mounted) showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirm(OnlineOrder order) async {
    try {
      await context.read<AppState>().onlineStore.confirmOrder(order.id);
      if (!mounted) return;
      setState(() {
        _orders = [
          for (final o in _orders)
            o.id == order.id ? o.copyWith(status: "confirmed") : o,
        ];
      });
      showSuccess(context, "Order confirmed.");
    } catch (e) {
      if (mounted) showError(context, e.toString());
    }
  }

  Future<void> _setStatus(OnlineOrder order, String status) async {
    try {
      await context
          .read<AppState>()
          .onlineStore
          .setOrderStatus(order.id, status);
      if (!mounted) return;
      setState(() {
        _orders = [
          for (final o in _orders)
            o.id == order.id ? o.copyWith(status: status) : o,
        ];
      });
      showSuccess(context, "Order marked $status.");
    } catch (e) {
      if (mounted) showError(context, e.toString());
    }
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case "confirmed":
        return AppColors.secondary;
      case "shipped":
        return AppColors.warning;
      case "delivered":
        return AppColors.success;
      case "cancelled":
        return AppColors.error;
      default:
        return AppColors.muted;
    }
  }

  void _showOrder(OnlineOrder order, String currency) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                order.orderNo.isEmpty
                    ? "Online order"
                    : "Order ${order.orderNo}",
                style: const TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (order.customerName.isNotEmpty)
                Text(order.customerName),
              if (order.customerPhone.isNotEmpty)
                Text(order.customerPhone,
                    style: const TextStyle(color: AppColors.muted)),
              if (order.address.isNotEmpty)
                Text(order.address,
                    style: const TextStyle(color: AppColors.muted)),
              const Divider(height: AppSpacing.lg),
              if (order.items.isEmpty)
                const Text("No item details on this order.",
                    style: TextStyle(color: AppColors.muted))
              else
                ...order.items.map((i) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(
                              child: Text(
                                  "${i.name.isEmpty ? "Item" : i.name} · ${Weight.qtyLabel(i.quantity, i.sellByWeight)}")),
                          Text(
                              Money.format(i.lineTotal,
                                  currency: currency),
                              style: moneyTextStyle),
                        ],
                      ),
                    )),
              const Divider(height: AppSpacing.lg),
              Row(
                children: [
                  const Text("Total",
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text(Money.format(order.total, currency: currency),
                      style: moneyTextStyle.copyWith(
                          fontWeight: FontWeight.w700, fontSize: 17)),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              if (order.status.toLowerCase() == "pending") ...[
                PrimaryButton(
                  label: "Confirm order",
                  icon: Icons.check_circle_outline,
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    _confirm(order);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              const Text("Set status",
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                // Backend enforces: pending -> confirmed/cancelled,
                // confirmed -> shipped, shipped -> delivered.
                children: _statuses
                    .where((s) =>
                        s == order.status.toLowerCase() ||
                        (order.status.toLowerCase() == "pending" &&
                            (s == "confirmed" || s == "cancelled")) ||
                        (order.status.toLowerCase() == "confirmed" &&
                            s == "shipped") ||
                        (order.status.toLowerCase() == "shipped" &&
                            s == "delivered"))
                    .map((s) => ChoiceChip(
                          label: Text(s),
                          selected: order.status.toLowerCase() == s,
                          onSelected: (_) {
                            Navigator.of(sheetContext).pop();
                            _setStatus(order, s);
                          },
                        ))
                    .toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    return Scaffold(
      appBar: AppBar(title: const Text("Online store")),
      body: _loading
          ? const LoadingView(message: "Loading online store…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding:
                        const EdgeInsets.all(AppSpacing.screenPadding),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text("Store enabled",
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600)),
                                subtitle: Text(_enabled
                                    ? "Customers can browse and order online."
                                    : "Storefront is hidden from customers."),
                                value: _enabled,
                                onChanged: (v) =>
                                    setState(() => _enabled = v),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              AppTextField(
                                controller: _name,
                                label: "Store name",
                                icon: Icons.storefront_outlined,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AppTextField(
                                controller: _slug,
                                label: "Store slug (web address)",
                                hint: "e.g. ak-traders",
                                icon: Icons.link_outlined,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AppTextField(
                                controller: _description,
                                label: "Description",
                                hint: "What your store sells…",
                                icon: Icons.description_outlined,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              PrimaryButton(
                                label: "Save store settings",
                                icon: Icons.save_outlined,
                                loading: _saving,
                                onPressed: _save,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const Text("Online orders",
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700)),
                      const SizedBox(height: AppSpacing.sm),
                      if (_ordersError != null)
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.cloud_off_outlined,
                                color: AppColors.error),
                            title: const Text("Could not load orders"),
                            subtitle: Text(_ordersError!),
                            trailing: TextButton(
                              onPressed: _load,
                              child: const Text("Retry"),
                            ),
                          ),
                        )
                      else if (_orders.isEmpty)
                        const Card(
                          child: ListTile(
                            leading: Icon(Icons.shopping_bag_outlined),
                            title: Text("No online orders yet"),
                            subtitle: Text(
                                "Orders placed on your storefront will "
                                "appear here."),
                          ),
                        )
                      else
                        ..._orders.map((o) => Padding(
                              padding: const EdgeInsets.only(
                                  bottom: AppSpacing.sm),
                              child: Card(
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: _statusColor(o.status)
                                        .withValues(alpha: 0.12),
                                    child: Icon(
                                        Icons.shopping_bag_outlined,
                                        color: _statusColor(o.status),
                                        size: 20),
                                  ),
                                  title: Text(
                                    o.orderNo.isEmpty
                                        ? (o.customerName.isEmpty
                                            ? "Online order"
                                            : o.customerName)
                                        : "Order ${o.orderNo}",
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600),
                                  ),
                                  subtitle: Text([
                                    if (o.customerName.isNotEmpty)
                                      o.customerName,
                                    if (o.createdAt.isNotEmpty)
                                      o.createdAt.split("T").first,
                                    o.status,
                                  ].join(" · ")),
                                  trailing: Text(
                                    Money.format(o.total,
                                        currency: currency),
                                    style: moneyTextStyle.copyWith(
                                        fontWeight: FontWeight.w700),
                                  ),
                                  onTap: () => _showOrder(o, currency),
                                ),
                              ),
                            )),
                    ],
                  ),
                ),
    );
  }
}
