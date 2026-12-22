import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/models/models.dart";
import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../core/utils/money.dart";
import "../../shared/widgets/widgets.dart";

/// Secondary HRM lists degrade to empty if an endpoint is unavailable.
Future<List<T>> _orEmpty<T>(Future<List<T>> future) async {
  try {
    return await future;
  } catch (_) {
    return <T>[];
  }
}

String _today() => DateTime.now().toIso8601String().split("T").first;
String _thisPeriod() {
  final now = DateTime.now();
  return "${now.year}-${now.month.toString().padLeft(2, "0")}";
}

String _timeOf(String iso) {
  if (iso.isEmpty) return "";
  final t = iso.split("T");
  if (t.length < 2) return iso;
  final time = t[1].split(".").first;
  return time.length > 5 ? time.substring(0, 5) : time;
}

/// HRM: employees, today's attendance (check-in/out), leave requests
/// with approval, and payroll (generate for a period, mark paid).
class HrmScreen extends StatefulWidget {
  const HrmScreen({super.key});

  @override
  State<HrmScreen> createState() => _HrmScreenState();
}

class _HrmScreenState extends State<HrmScreen> {
  List<Employee> _employees = [];
  List<AttendanceRecord> _attendance = [];
  List<LeaveRequest> _leaves = [];
  List<Payroll> _payrolls = [];
  bool _loading = true;
  String? _error;
  String _period = _thisPeriod();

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
      final svc = context.read<AppState>().hrm;
      final employees = await svc.employees();
      // Secondary lists degrade gracefully if an endpoint is missing.
      final attendance =
          await _orEmpty(svc.attendance(date: _today()));
      final leaves =
          await _orEmpty(svc.leaves());
      final payrolls = await _orEmpty(svc.payrolls(period: _period));
      if (!mounted) return;
      setState(() {
        _employees = employees;
        // Keep only today's records if the backend returned more.
        _attendance = attendance
            .where((a) => a.date.isEmpty || a.date.startsWith(_today()))
            .toList();
        _leaves = leaves;
        _payrolls = payrolls;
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

  AttendanceRecord? _recordFor(Employee e) {
    for (final a in _attendance) {
      if (a.employeeId == e.id) return a;
    }
    return null;
  }

  Future<void> _sheet(Widget sheet) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => sheet,
    );
    if (saved == true) _load();
  }

  Future<void> _toggleAttendance(Employee e) async {
    final record = _recordFor(e);
    try {
      final svc = context.read<AppState>().hrm;
      if (record != null && record.isCheckedIn) {
        await svc.checkOut(e.id);
        if (mounted) showSuccess(context, "${e.name} checked out.");
      } else if (record != null && record.checkOut.isNotEmpty) {
        showError(context, "${e.name} already completed today.");
        return;
      } else {
        await svc.checkIn(e.id);
        if (mounted) showSuccess(context, "${e.name} checked in.");
      }
      _load();
    } catch (err) {
      if (mounted) showError(context, err.toString());
    }
  }

  Future<void> _leaveDecision(LeaveRequest leave, String status) async {
    try {
      await context.read<AppState>().hrm.setLeaveStatus(leave.id, status);
      if (mounted) showSuccess(context, "Leave $status.");
      _load();
    } catch (e) {
      if (mounted) showError(context, e.toString());
    }
  }

  Future<void> _generatePayroll() async {
    try {
      await context.read<AppState>().hrm.generatePayroll(_period);
      if (mounted) {
        showSuccess(context, "Payroll generated for $_period.");
      }
      _load();
    } catch (e) {
      if (mounted) showError(context, e.toString());
    }
  }

  Future<void> _markPaid(Payroll p) async {
    try {
      await context.read<AppState>().hrm.markPayrollPaid(p.id);
      if (mounted) showSuccess(context, "Marked as paid.");
      _load();
    } catch (e) {
      if (mounted) showError(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppState>().currency;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("HRM"),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: "Employees"),
              Tab(text: "Attendance"),
              Tab(text: "Leaves"),
              Tab(text: "Payroll"),
            ],
          ),
        ),
        body: _loading
            ? const LoadingView(message: "Loading HRM…")
            : _error != null
                ? ErrorState(message: _error!, onRetry: _load)
                : TabBarView(
                    children: [
                      _employeesTab(currency),
                      _attendanceTab(),
                      _leavesTab(),
                      _payrollTab(currency),
                    ],
                  ),
      ),
    );
  }

  Widget _employeesTab(String currency) {
    return Column(
      children: [
        Expanded(
          child: _employees.isEmpty
              ? EmptyState(
                  icon: Icons.groups_outlined,
                  title: "No employees yet",
                  subtitle: "Add staff to track attendance and payroll.",
                  actionLabel: "Add employee",
                  onAction: () => _sheet(const _AddEmployeeSheet()),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.screenPadding),
                    itemCount: _employees.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final e = _employees[i];
                      return AppListRow(
                        icon: Icons.badge_outlined,
                        title: e.name,
                        subtitle: [
                          if (e.designation.isNotEmpty) e.designation,
                          if (e.phone.isNotEmpty) e.phone,
                        ].join(" · "),
                        trailing: e.salary > 0
                            ? Money.format(e.salary, currency: currency)
                            : null,
                      );
                    },
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: PrimaryButton(
            label: "Add employee",
            icon: Icons.person_add_outlined,
            onPressed: () => _sheet(const _AddEmployeeSheet()),
          ),
        ),
      ],
    );
  }

  Widget _attendanceTab() {
    if (_employees.isEmpty) {
      return const EmptyState(
        icon: Icons.fact_check_outlined,
        title: "No employees yet",
        subtitle: "Add employees first, then check them in here.",
      );
    }
    final present = _attendance.length;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        itemCount: _employees.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, i) {
          if (i == 0) {
            return AppListRow(
              icon: Icons.today_outlined,
              title: "Today · ${_today()}",
              subtitle: "$present of ${_employees.length} checked in",
            );
          }
          final e = _employees[i - 1];
          final record = _recordFor(e);
          final done = record != null && record.checkOut.isNotEmpty;
          final checkedIn = record != null && record.isCheckedIn;
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: (done
                        ? AppColors.muted
                        : checkedIn
                            ? AppColors.success
                            : AppColors.primary)
                    .withValues(alpha: 0.12),
                child: Icon(
                  done
                      ? Icons.check_circle_outline
                      : checkedIn
                          ? Icons.login
                          : Icons.schedule_outlined,
                  color: done
                      ? AppColors.muted
                      : checkedIn
                          ? AppColors.success
                          : AppColors.primary,
                  size: 20,
                ),
              ),
              title: Text(e.name,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                record == null
                    ? "Not checked in"
                    : [
                        if (record.checkIn.isNotEmpty)
                          "In ${_timeOf(record.checkIn)}",
                        if (record.checkOut.isNotEmpty)
                          "Out ${_timeOf(record.checkOut)}",
                        if (record.status.isNotEmpty) record.status,
                      ].join(" · "),
              ),
              trailing: done
                  ? const Chip(
                      label: Text("Done", style: TextStyle(fontSize: 11)),
                      visualDensity: VisualDensity.compact,
                    )
                  : FilledButton.tonal(
                      onPressed: () => _toggleAttendance(e),
                      child: Text(checkedIn ? "Check out" : "Check in"),
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _leavesTab() {
    return Column(
      children: [
        Expanded(
          child: _leaves.isEmpty
              ? EmptyState(
                  icon: Icons.event_busy_outlined,
                  title: "No leave requests",
                  subtitle: "Requests you add will appear here for approval.",
                  actionLabel: "Request leave",
                  onAction: () =>
                      _sheet(_RequestLeaveSheet(employees: _employees)),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.screenPadding),
                    itemCount: _leaves.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final l = _leaves[i];
                      final pending =
                          l.status.toLowerCase() == "pending";
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                AppColors.primary.withValues(alpha: 0.10),
                            child: const Icon(Icons.event_busy_outlined,
                                color: AppColors.primary, size: 20),
                          ),
                          title: Text(
                              l.employeeName.isEmpty
                                  ? "Employee"
                                  : l.employeeName,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600)),
                          subtitle: Text([
                            if (l.type.isNotEmpty) l.type,
                            "${l.from.split("T").first} → ${l.to.split("T").first}",
                            if (l.reason.isNotEmpty) l.reason,
                            l.status,
                          ].join(" · ")),
                          trailing: pending
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: "Approve",
                                      icon: const Icon(
                                          Icons.check_circle_outline,
                                          color: AppColors.success),
                                      onPressed: () =>
                                          _leaveDecision(l, "approved"),
                                    ),
                                    IconButton(
                                      tooltip: "Reject",
                                      icon: const Icon(Icons.cancel_outlined,
                                          color: AppColors.error),
                                      onPressed: () =>
                                          _leaveDecision(l, "rejected"),
                                    ),
                                  ],
                                )
                              : Chip(
                                  label: Text(l.status,
                                      style: const TextStyle(fontSize: 11)),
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
            label: "Request leave",
            icon: Icons.add,
            onPressed: _employees.isEmpty
                ? null
                : () => _sheet(_RequestLeaveSheet(employees: _employees)),
          ),
        ),
      ],
    );
  }

  Widget _payrollTab(String currency) {
    final totalNet = _payrolls.fold<int>(0, (s, p) => s + p.net);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding,
              AppSpacing.screenPadding, AppSpacing.screenPadding, 0),
          child: Row(
            children: [
              Expanded(
                child: KpiCard(
                  label: "Net payroll · $_period",
                  value: Money.format(totalNet, currency: currency),
                  icon: Icons.payments_outlined,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _payrolls.isEmpty
              ? EmptyState(
                  icon: Icons.payments_outlined,
                  title: "No payroll for $_period",
                  subtitle:
                      "Generate payroll from employee salaries, then mark each row paid.",
                  actionLabel: "Generate payroll",
                  onAction: _generatePayroll,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.screenPadding),
                    itemCount: _payrolls.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final p = _payrolls[i];
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                AppColors.primary.withValues(alpha: 0.10),
                            child: const Icon(Icons.badge_outlined,
                                color: AppColors.primary, size: 20),
                          ),
                          title: Text(
                              p.employeeName.isEmpty
                                  ? "Employee"
                                  : p.employeeName,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600)),
                          subtitle: Text([
                            if (p.period.isNotEmpty) p.period,
                            "Gross ${Money.format(p.gross, currency: currency)}",
                            if (p.deductions > 0)
                              "Deductions ${Money.format(p.deductions, currency: currency)}",
                            p.status,
                          ].join(" · ")),
                          trailing: p.isPaid
                              ? const Chip(
                                  label: Text("Paid",
                                      style: TextStyle(fontSize: 11)),
                                  visualDensity: VisualDensity.compact,
                                )
                              : FilledButton.tonal(
                                  onPressed: () => _markPaid(p),
                                  child: Text(
                                      "Pay ${Money.format(p.net, currency: currency)}"),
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
            label: "Generate payroll for $_period",
            icon: Icons.playlist_add_check_outlined,
            onPressed: _generatePayroll,
          ),
        ),
      ],
    );
  }
}

class _AddEmployeeSheet extends StatefulWidget {
  const _AddEmployeeSheet();

  @override
  State<_AddEmployeeSheet> createState() => _AddEmployeeSheetState();
}

class _AddEmployeeSheetState extends State<_AddEmployeeSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _designation = TextEditingController();
  final _phone = TextEditingController();
  final _salary = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _designation.dispose();
    _phone.dispose();
    _salary.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<AppState>().hrm.createEmployee(
            name: _name.text.trim(),
            designation: _designation.text.trim(),
            phone: _phone.text.trim(),
            salary: Money.parseToMinor(_salary.text) ?? 0,
            joiningDate: _today(),
          );
      if (!mounted) return;
      showSuccess(context, "Employee added.");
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
            const Text("Add employee",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _name,
              label: "Full name",
              icon: Icons.person_outline,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? "Name is required" : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _designation,
              label: "Designation (optional)",
              hint: "e.g. Cashier, Salesman",
              icon: Icons.work_outline,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _phone,
              label: "Phone (optional)",
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _salary,
              label: "Monthly salary",
              icon: Icons.payments_outlined,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) =>
                  Money.parseToMinor(v ?? "") == null
                      ? "Enter a valid salary"
                      : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "Save employee",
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

class _RequestLeaveSheet extends StatefulWidget {
  final List<Employee> employees;
  const _RequestLeaveSheet({required this.employees});

  @override
  State<_RequestLeaveSheet> createState() => _RequestLeaveSheetState();
}

class _RequestLeaveSheetState extends State<_RequestLeaveSheet> {
  final _formKey = GlobalKey<FormState>();
  final _from = TextEditingController(text: _today());
  final _to = TextEditingController(text: _today());
  final _reason = TextEditingController();
  String? _employeeId;
  String _type = "casual";
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.employees.isNotEmpty) {
      _employeeId = widget.employees.first.id;
    }
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_employeeId == null) {
      showError(context, "Select an employee.");
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppState>().hrm.requestLeave(
            employeeId: _employeeId!,
            from: _from.text.trim(),
            to: _to.text.trim(),
            type: _type,
            reason: _reason.text.trim(),
          );
      if (!mounted) return;
      showSuccess(context, "Leave requested.");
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
            const Text("Request leave",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              value: _employeeId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: "Employee",
                prefixIcon: Icon(Icons.badge_outlined, size: 20),
              ),
              items: widget.employees
                  .map((e) => DropdownMenuItem(
                        value: e.id,
                        child: Text(e.name, overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _employeeId = v),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              value: _type,
              decoration: const InputDecoration(
                labelText: "Leave type",
                prefixIcon: Icon(Icons.category_outlined, size: 20),
              ),
              items: const [
                DropdownMenuItem(value: "casual", child: Text("Casual")),
                DropdownMenuItem(value: "sick", child: Text("Sick")),
                DropdownMenuItem(value: "annual", child: Text("Annual")),
                DropdownMenuItem(value: "unpaid", child: Text("Unpaid")),
              ],
              onChanged: (v) => setState(() => _type = v ?? "casual"),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _from,
                    label: "From (yyyy-MM-dd)",
                    icon: Icons.calendar_today_outlined,
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? "Required"
                        : null,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppTextField(
                    controller: _to,
                    label: "To (yyyy-MM-dd)",
                    icon: Icons.calendar_today_outlined,
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? "Required"
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _reason,
              label: "Reason (optional)",
              icon: Icons.note_outlined,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: "Submit request",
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
