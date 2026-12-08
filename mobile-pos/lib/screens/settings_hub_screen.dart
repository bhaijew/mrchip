import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/pos_models.dart';
import '../services/pos_store.dart';
import '../theme/app_theme.dart';
import 'attendance_screen.dart';
import 'categories_screen.dart';
import 'deals_screen.dart';
import 'printer_screen.dart';
import 'products_screen.dart';
import 'salary_screen.dart';
import 'settings_screen.dart';
import 'solewhat_screen.dart';

class SettingsHubScreen extends StatefulWidget {
  final PosStore store;
  const SettingsHubScreen({super.key, required this.store});

  @override
  State<SettingsHubScreen> createState() => _SettingsHubScreenState();
}

class _SettingsHubScreenState extends State<SettingsHubScreen> {
  String _fmt(double n) => '${widget.store.currency} ${NumberFormat('#,##0').format(n.round())}';
  String get _currentMonth => DateFormat('yyyy-MM').format(DateTime.now());

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'S';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _openAddEmployee([EmployeeModel? existing]) async {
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

  Future<void> _payEmployeeSalary(EmployeeModel emp) async {
    final err = await widget.store.paySalary(
      employeeId: emp.id,
      salaryMonth: _currentMonth,
      amount: emp.monthlySalary,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err ?? 'Salary marked as Paid for ${emp.name}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final month = _currentMonth;
    final paidByEmp = {
      for (final p in s.salaryPayments.where((x) => x.salaryMonth == month && x.status == 'paid'))
        p.employeeId: p,
    };

    return RefreshIndicator(
      onRefresh: s.refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          const Text('Settings', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          _navCard(
            icon: Icons.print_outlined,
            title: 'Printer Settings',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Printer Settings')),
                  body: PrinterScreen(store: s),
                ),
              ),
            ),
          ),
          _navCard(
            icon: Icons.storefront_outlined,
            title: 'Shop Profile, Tax & PIN',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => ShopSettingsScreen(store: s)),
            ),
          ),
          _navCard(
            icon: Icons.fastfood_outlined,
            title: 'Menu Products (${s.allProducts.length})',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => ProductsScreen(store: s)),
            ),
          ),
          _navCard(
            icon: Icons.local_fire_department_outlined,
            title: 'Deals & Combos',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => DealsScreen(store: s)),
            ),
          ),
          _navCard(
            icon: Icons.category_outlined,
            title: 'Categories (${s.allCategories.length})',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => CategoriesScreen(store: s)),
            ),
          ),
          _navCard(
            icon: Icons.chat_rounded,
            title: 'Solewhat AI · WhatsApp & Review Link',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => SolewhatScreen(store: s)),
            ),
          ),
          _navCard(
            icon: Icons.fact_check_outlined,
            title: 'Attendance Today',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => AttendanceScreen(store: s)),
            ),
          ),
          _navCard(
            icon: Icons.account_balance_wallet_outlined,
            title: 'Staff & Salary Page',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => SalaryScreen(store: s)),
            ),
          ),
          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Salary ($month)', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              TextButton.icon(
                onPressed: () => _openAddEmployee(),
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: const Text('Add Staff'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (s.employees.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: const Text(
                'No staff added yet. Tap "Add Staff" to manage attendance & salaries.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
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
                  onTap: () => _openAddEmployee(emp),
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primary,
                    child: Text(
                      _initials(emp.name),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                  title: Text(emp.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    '${emp.role} · Salary ${_fmt(emp.monthlySalary)}',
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
                          onPressed: () => _payEmployeeSalary(emp),
                          child: const Text('Pay', style: TextStyle(fontSize: 12)),
                        ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _navCard({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) =>
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.outlineVariant),
        ),
        child: ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: AppColors.primary,
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.onSurfaceVariant),
        ),
      );
}
