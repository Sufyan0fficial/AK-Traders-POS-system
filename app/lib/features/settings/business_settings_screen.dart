import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../shared/widgets/widgets.dart";

/// Business settings: currency, default tax rate, invoice prefix,
/// contact phone/address. Saved via PATCH /settings.
class BusinessSettingsScreen extends StatefulWidget {
  const BusinessSettingsScreen({super.key});

  @override
  State<BusinessSettingsScreen> createState() =>
      _BusinessSettingsScreenState();
}

class _BusinessSettingsScreenState extends State<BusinessSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currency = TextEditingController();
  final _taxRate = TextEditingController();
  final _invoicePrefix = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  bool _loading = true;
  bool _saving = false;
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
      final s = await context.read<AppState>().settings.settings();
      if (!mounted) return;
      _apply(s);
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      // Fall back to the current business values so the form is usable.
      final business = context.read<AppState>().currentBusiness;
      _apply(BusinessSettings(
        currency: business?.currency ?? "PKR",
        businessName: business?.name ?? "",
      ));
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  void _apply(BusinessSettings s) {
    _currency.text = s.currency;
    _taxRate.text =
        s.taxRate % 1 == 0 ? s.taxRate.toInt().toString() : "${s.taxRate}";
    _invoicePrefix.text = s.invoicePrefix;
    _phone.text = s.phone;
    _address.text = s.address;
  }

  @override
  void dispose() {
    _currency.dispose();
    _taxRate.dispose();
    _invoicePrefix.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final tax = double.tryParse(_taxRate.text.trim()) ?? 0;
    final settings = BusinessSettings(
      currency: _currency.text.trim().toUpperCase(),
      taxRate: tax,
      invoicePrefix: _invoicePrefix.text.trim(),
      phone: _phone.text.trim(),
      address: _address.text.trim(),
    );
    setState(() => _saving = true);
    try {
      final state = context.read<AppState>();
      await state.settings.updateSettings(settings);
      state.updateCurrentBusinessCurrency(settings.currency);
      if (!mounted) return;
      showSuccess(context, "Business settings saved.");
      setState(() {
        _saving = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final business = context.watch<AppState>().currentBusiness;
    return Scaffold(
      appBar: AppBar(title: const Text("Business settings")),
      body: _loading
          ? const LoadingView(message: "Loading settings…")
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.screenPadding),
                children: [
                  if (business != null)
                    AppListRow(
                      icon: Icons.storefront_outlined,
                      title: business.name,
                      subtitle: [
                        if (business.type.isNotEmpty) business.type,
                        if (business.role.isNotEmpty) business.role,
                      ].join(" · "),
                    ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.cloud_off_outlined,
                            color: AppColors.warning),
                        title: const Text("Couldn't load saved settings"),
                        subtitle: Text(_error!),
                        trailing: TextButton(
                          onPressed: _load,
                          child: const Text("Retry"),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    controller: _currency,
                    label: "Currency code",
                    hint: "e.g. PKR, USD, AED",
                    icon: Icons.attach_money_outlined,
                    validator: (v) => (v == null || v.trim().length < 3)
                        ? "Enter a 3-letter currency code"
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _taxRate,
                    label: "Default tax rate %",
                    hint: "e.g. 5 for 5%",
                    icon: Icons.percent_outlined,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) =>
                        double.tryParse((v ?? "").trim()) == null
                            ? "Enter a tax rate"
                            : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _invoicePrefix,
                    label: "Invoice prefix",
                    hint: "e.g. INV-",
                    icon: Icons.receipt_long_outlined,
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? "Invoice prefix is required"
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _phone,
                    label: "Business phone (optional)",
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _address,
                    label: "Business address (optional)",
                    icon: Icons.location_on_outlined,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: "Save settings",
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
