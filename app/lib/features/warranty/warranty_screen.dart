import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../shared/widgets/widgets.dart";

/// Warranty register: list, register a warranty, file a claim.
class WarrantyScreen extends StatefulWidget {
  const WarrantyScreen({super.key});

  @override
  State<WarrantyScreen> createState() => _WarrantyScreenState();
}

class _WarrantyScreenState extends State<WarrantyScreen> {
  List<Warranty> _warranties = [];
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
      final list = await context.read<AppState>().warranties.warranties();
      if (!mounted) return;
      setState(() {
        _warranties = list;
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

  bool _isExpired(Warranty w) {
    if (w.status.toLowerCase() == "expired") return true;
    final end = DateTime.tryParse(w.endDate);
    return end != null && end.isBefore(DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Warranty")),
      body: _loading
          ? const LoadingView(message: "Loading warranties…")
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : Column(
                  children: [
                    Expanded(
                      child: _warranties.isEmpty
                          ? EmptyState(
                              icon: Icons.verified_user_outlined,
                              title: "No warranties yet",
                              subtitle:
                                  "Register product warranties and track claims.",
                              actionLabel: "Register warranty",
                              onAction: () =>
                                  _sheet(const _RegisterWarrantySheet()),
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                padding: const EdgeInsets.all(
                                    AppSpacing.screenPadding),
                                itemCount: _warranties.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: AppSpacing.sm),
                                itemBuilder: (context, i) {
                                  final w = _warranties[i];
                                  final expired = _isExpired(w);
                                  return Card(
                                    child: ListTile(
                                      leading: CircleAvatar(
                                        backgroundColor: (expired
                                                ? AppColors.error
                                                : AppColors.success)
                                            .withValues(alpha: 0.12),
                                        child: Icon(
                                          expired
                                              ? Icons.gpp_bad_outlined
                                              : Icons.verified_user_outlined,
                                          color: expired
                                              ? AppColors.error
                                              : AppColors.success,
                                          size: 20,
                                        ),
                                      ),
                                      title: Text(
                                          w.productName.isEmpty
                                              ? "Product"
                                              : w.productName,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600)),
                                      subtitle: Text([
                                        if (w.customerName.isNotEmpty)
                                          w.customerName,
                                        if (w.serialNo.isNotEmpty)
                                          "S/N ${w.serialNo}",
                                        if (w.endDate.isNotEmpty)
                                          "Until ${w.endDate.split("T").first}",
                                        expired ? "Expired" : w.status,
                                        if (w.claimCount > 0)
                                          "${w.claimCount} claim(s)",
                                      ].join(" · ")),
                                      trailing: expired
                                          ? const Chip(
                                              label: Text("Expired",
                                                  style:
                                                      TextStyle(fontSize: 11)),
                                              visualDensity:
                                                  VisualDensity.compact,
                                            )
                                          : FilledButton.tonal(
                                              onPressed: () => _sheet(
                                                  _ClaimSheet(warranty: w)),
                                              child: const Text("Claim"),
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
                        label: "Register warranty",
                        icon: Icons.add,
                        onPressed: () =>
                            _sheet(const _RegisterWarrantySheet()),
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _RegisterWarrantySheet extends StatefulWidget {
  const _RegisterWarrantySheet();

  @override
  State<_RegisterWarrantySheet> createState() =>
      _RegisterWarrantySheetState();
}

class _RegisterWarrantySheetState extends State<_RegisterWarrantySheet> {
  final _formKey = GlobalKey<FormState>();
  final _serial = TextEditingController();
  final _months = TextEditingController(text: "12");
  List<Product> _products = [];
  List<Customer> _customers = [];
  String? _productId;
  String? _customerId;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadPickers();
  }

  Future<void> _loadPickers() async {
    try {
      final state = context.read<AppState>();
      final products = await state.catalog.products();
      var customers = <Customer>[];
      try {
        customers = await state.customers.customers();
      } catch (_) {
        customers = [];
      }
      if (!mounted) return;
      setState(() {
        _products = products;
        _customers = customers;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showError(context, e.toString());
    }
  }

  @override
  void dispose() {
    _serial.dispose();
    _months.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_productId == null) {
      showError(context, "Select a product.");
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppState>().warranties.registerWarranty(
            productId: _productId!,
            customerId: _customerId,
            serialNo: _serial.text.trim(),
            months: int.tryParse(_months.text.trim()) ?? 12,
          );
      if (!mounted) return;
      showSuccess(context, "Warranty registered.");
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
            const Text("Register warranty",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            if (_loading)
              const LoadingView(message: "Loading products…")
            else ...[
              DropdownButtonFormField<String>(
                value: _productId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: "Product",
                  prefixIcon: Icon(Icons.inventory_2_outlined, size: 20),
                ),
                items: _products
                    .map((p) => DropdownMenuItem(
                          value: p.id,
                          child:
                              Text(p.name, overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (v) => setState(() => _productId = v),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String?>(
                value: _customerId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: "Customer (optional)",
                  prefixIcon: Icon(Icons.person_outline, size: 20),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                      value: null, child: Text("No customer")),
                  ..._customers.map((c) => DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text(c.name, overflow: TextOverflow.ellipsis),
                      )),
                ],
                onChanged: (v) => setState(() => _customerId = v),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _serial,
              label: "Serial number (optional)",
              icon: Icons.qr_code_outlined,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _months,
              label: "Warranty period (months)",
              icon: Icons.calendar_month_outlined,
              keyboardType: TextInputType.number,
              validator: (v) =>
                  int.tryParse((v ?? "").trim()) == null
                      ? "Enter months"
                      : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "Register",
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

class _ClaimSheet extends StatefulWidget {
  final Warranty warranty;
  const _ClaimSheet({required this.warranty});

  @override
  State<_ClaimSheet> createState() => _ClaimSheetState();
}

class _ClaimSheetState extends State<_ClaimSheet> {
  final _formKey = GlobalKey<FormState>();
  final _issue = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _issue.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context
          .read<AppState>()
          .warranties
          .addClaim(widget.warranty.id, _issue.text.trim());
      if (!mounted) return;
      showSuccess(context, "Claim filed.");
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
            Text("File claim · ${widget.warranty.productName}",
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _issue,
              label: "Issue description",
              hint: "e.g. Compressor not cooling",
              icon: Icons.report_problem_outlined,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? "Describe the issue"
                  : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "File claim",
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
