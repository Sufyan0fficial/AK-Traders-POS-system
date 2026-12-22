import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/api/api_client.dart";
import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../shared/widgets/widgets.dart";

/// Select / switch / create a business. Shown after login when no
/// business is selected, and from More → Switch business.
class BusinessScreen extends StatefulWidget {
  const BusinessScreen({super.key});

  @override
  State<BusinessScreen> createState() => _BusinessScreenState();
}

class _BusinessScreenState extends State<BusinessScreen> {
  bool _refreshing = false;

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    await context.read<AppState>().refreshBusinesses();
    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _createBusiness() async {
    final created = await showModalBottomSheet<Business>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _CreateBusinessSheet(),
    );
    if (created != null && mounted) {
      final state = context.read<AppState>();
      await state.refreshBusinesses();
      await state.selectBusiness(created);
      if (mounted) showSuccess(context, "Business \"${created.name}\" ready.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final businesses = state.myBusinesses;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Your businesses"),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshing ? null : _refresh,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: "Log out",
            onPressed: () => state.logout(),
          ),
        ],
      ),
      body: _refreshing
          ? const LoadingView(message: "Loading businesses…")
          : businesses.isEmpty
              ? EmptyState(
                  icon: Icons.storefront_outlined,
                  title: "No business yet",
                  subtitle:
                      "Create your first business to start selling. "
                      "You can add more businesses later and switch anytime.",
                  actionLabel: "Create business",
                  onAction: _createBusiness,
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.screenPadding),
                  itemCount: businesses.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, i) {
                    final b = businesses[i];
                    final isCurrent = state.currentBusiness?.id == b.id;
                    return AppListRow(
                      icon: Icons.storefront_outlined,
                      title: b.name,
                      subtitle: [
                        if (b.type.isNotEmpty) b.type,
                        b.currency,
                        if (b.role.isNotEmpty) b.role,
                        if (isCurrent) "current",
                      ].join(" · "),
                      onTap: () => state.selectBusiness(b),
                    );
                  },
                ),
      floatingActionButton: businesses.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _createBusiness,
              icon: const Icon(Icons.add),
              label: const Text("New business"),
            ),
    );
  }
}

class _CreateBusinessSheet extends StatefulWidget {
  const _CreateBusinessSheet();

  @override
  State<_CreateBusinessSheet> createState() => _CreateBusinessSheetState();
}

class _CreateBusinessSheetState extends State<_CreateBusinessSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _type = TextEditingController();
  String _currency = "PKR";
  bool _loading = false;

  static const _currencies = ["PKR", "USD", "EUR", "GBP", "AED", "SAR", "INR"];

  @override
  void dispose() {
    _name.dispose();
    _type.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final business = await context.read<AppState>().businesses.createBusiness(
            name: _name.text.trim(),
            type: _type.text.trim(),
            currency: _currency,
          );
      if (mounted) Navigator.of(context).pop(business);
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
            const Text("Create business",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _name,
              label: "Business name",
              icon: Icons.storefront_outlined,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? "Enter a business name"
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _type,
              label: "Business type (optional)",
              hint: "e.g. Grocery, Pharmacy, Electronics",
              icon: Icons.category_outlined,
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              value: _currency,
              decoration: const InputDecoration(
                labelText: "Currency",
                prefixIcon: Icon(Icons.payments_outlined, size: 20),
              ),
              items: _currencies
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _currency = v ?? "PKR"),
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "Create business",
              loading: _loading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
