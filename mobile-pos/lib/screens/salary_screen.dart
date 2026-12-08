import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/pos_models.dart';
import '../services/pos_store.dart';
import '../theme/app_theme.dart';

class SalaryScreen extends StatefulWidget {
  final PosStore store;
  const SalaryScreen({super.key, required this.store});

  @override
  State<SalaryScreen> createState() => _SalaryScreenState();
}

class _SalaryScreenState extends State<SalaryScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  String get _monthKey => DateFormat('yyyy-MM').format(_selectedMonth);
  String get _monthLabel => DateFormat('MMMM yyyy').format(_selectedMonth);
  String _fmt(double n) => '${widget.store.currency} ${NumberFormat('#,##0').format(n.round())}';

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'S';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _openEmployeeEditor([EmployeeModel? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final roleCtrl = TextEditingController(text: existing?.role ?? 'Staff');
    final salCtrl = TextEditingController(
      text: existing != null ? '${existing.monthlySalary.round()}' : '',
    );
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: Text(existing == null ? 'Add Employee' : 'Edit Employee'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Employee Name')),
              const SizedBox(height: 10),
              TextField(controller: roleCtrl, decoration: const InputDecoration(labelText: 'Role (Cashier, Chef...)')),
              const SizedBox(height: 10),
              TextField(
                controller: salCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: 'Monthly Salary (${widget.store.currency})'),
              ),
            ],
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await widget.store.deleteEmployee(existing.id);
                },
                child: const Text('Delete', style: TextStyle(color: AppColors.error)),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: saving
                  ? null
                  : () async {
                      if (nameCtrl.text.trim().isEmpty) return;
                      setModal(() => saving = true);
                      final err = await widget.store.saveEmployee(
                        id: existing?.id,
                        name: nameCtrl.text.trim(),
                        role: roleCtrl.text.trim(),
                        monthlySalary: double.tryParse(salCtrl.text.trim()) ?? 0,
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (err != null && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _paySalary(EmployeeModel emp) async {
    final err = await widget.store.paySalary(
      employeeId: emp.id,
      salaryMonth: _monthKey,
      amount: emp.monthlySalary,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err ?? 'Salary marked as Paid for ${emp.name} ($_monthLabel)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final month = _monthKey;
    final paidByEmp = {
      for (final p in s.salaryPayments.where((x) => x.salaryMonth == month && x.status == 'paid'))
        p.employeeId: p,
    };

    final totalPayroll = s.employees.fold(0.0, (sum, e) => sum + e.monthlySalary);
    final totalPaid = s.employees
        .where((e) => paidByEmp.containsKey(e.id))
        .fold(0.0, (sum, e) => sum + (paidByEmp[e.id]?.amount ?? e.monthlySalary));
    final totalPending = (totalPayroll - totalPaid).clamp(0.0, double.infinity).toDouble();

    return Scaffold(
      appBar: AppBar(title: const Text('Staff & Salary')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _openEmployeeEditor(),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add Staff'),
      ),
      body: RefreshIndicator(
        onRefresh: s.refreshAll,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            // Month Switcher
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: () => setState(() {
                      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
                    }),
                  ),
                  Text(_monthLabel, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: () => setState(() {
                      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Payroll Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF261813),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(child: _stat('TOTAL PAYROLL', _fmt(totalPayroll), Colors.white)),
                  Expanded(child: _stat('PAID', _fmt(totalPaid), const Color(0xFF4ADE80))),
                  Expanded(child: _stat('PENDING', _fmt(totalPending), const Color(0xFFFCD34D))),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (s.employees.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: const Text(
                  'No staff added yet. Tap + Add Staff to manage salaries.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.onSurfaceVariant),
                ),
              )
            else
              ...s.employees.map((emp) {
                final isPaid = paidByEmp.containsKey(emp.id);
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.outlineVariant),
                  ),
                  child: ListTile(
                    onTap: () => _openEmployeeEditor(emp),
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primary,
                      child: Text(
                        _initials(emp.name),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                    title: Text(emp.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      '${emp.role} · ${_fmt(emp.monthlySalary)} / month',
                      style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                    ),
                    trailing: isPaid
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.successContainer,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Paid',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.onSuccessContainer,
                              ),
                            ),
                          )
                        : FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              minimumSize: Size.zero,
                            ),
                            onPressed: () => _paySalary(emp),
                            child: const Text('Pay Salary', style: TextStyle(fontSize: 12)),
                          ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String val, Color c) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFFE2BFB2), fontSize: 10, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(val, style: TextStyle(color: c, fontSize: 14, fontWeight: FontWeight.w700)),
        ],
      );
}
