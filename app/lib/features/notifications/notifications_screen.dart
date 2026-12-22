import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../shared/widgets/widgets.dart";

/// Notifications list: unread highlighted, tap to mark read,
/// mark-all-read in the app bar.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _items = [];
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
      final items =
          await context.read<AppState>().notifications.notifications();
      if (!mounted) return;
      setState(() {
        _items = items;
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

  Future<void> _markRead(AppNotification n) async {
    if (n.read) return;
    setState(() {
      _items = [
        for (final item in _items)
          item.id == n.id ? item.copyWith(read: true) : item,
      ];
    });
    try {
      await context.read<AppState>().notifications.markRead(n.id);
    } catch (e) {
      if (mounted) showError(context, e.toString());
      _load();
    }
  }

  Future<void> _markAllRead() async {
    final unread = _items.where((n) => !n.read).toList();
    if (unread.isEmpty) return;
    setState(() {
      _items = [for (final n in _items) n.copyWith(read: true)];
    });
    try {
      await context.read<AppState>().notifications.markAllRead(unread);
      if (mounted) showSuccess(context, "All notifications marked read.");
    } catch (e) {
      if (mounted) showError(context, e.toString());
      _load();
    }
  }

  IconData _iconFor(AppNotification n) {
    switch (n.type.toLowerCase()) {
      case "low_stock":
      case "low-stock":
        return Icons.inventory_2_outlined;
      case "due":
      case "payment":
        return Icons.payments_outlined;
      case "leave":
      case "approval":
        return Icons.fact_check_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((n) => !n.read).length;
    return Scaffold(
      appBar: AppBar(
        title: Text(unread > 0 ? "Notifications ($unread)" : "Notifications"),
        actions: [
          if (unread > 0)
            TextButton(
              onPressed: _markAllRead,
              child: const Text("Mark all read"),
            ),
        ],
      ),
      body: _loading
          ? const LoadingView(message: "Loading notifications…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : _items.isEmpty
                  ? const EmptyState(
                      icon: Icons.notifications_none_outlined,
                      title: "No notifications",
                      subtitle:
                          "Low-stock, due-payment and approval alerts will appear here.",
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding:
                            const EdgeInsets.all(AppSpacing.screenPadding),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, i) {
                          final n = _items[i];
                          return Card(
                            child: ListTile(
                              onTap: () => _markRead(n),
                              leading: CircleAvatar(
                                backgroundColor: (n.read
                                        ? AppColors.muted
                                        : AppColors.primary)
                                    .withValues(alpha: 0.12),
                                child: Icon(_iconFor(n),
                                    color: n.read
                                        ? AppColors.muted
                                        : AppColors.primary,
                                    size: 20),
                              ),
                              title: Text(n.title,
                                  style: TextStyle(
                                      fontWeight: n.read
                                          ? FontWeight.w500
                                          : FontWeight.w700)),
                              subtitle: Text([
                                if (n.body.isNotEmpty) n.body,
                                if (n.createdAt.isNotEmpty)
                                  n.createdAt.split("T").first,
                              ].join("\n")),
                              trailing: n.read
                                  ? null
                                  : const Icon(Icons.circle,
                                      size: 10, color: AppColors.primary),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
