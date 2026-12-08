import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/pos_store.dart';
import '../theme/app_theme.dart';
import 'cash_screen.dart';
import 'expenses_screen.dart';
import 'orders_screen.dart';
import 'pos_screen.dart';
import 'printer_screen.dart';

class HomeDashboardScreen extends StatelessWidget {
  final PosStore store;
  final VoidCallback onOpenStockTab;
  const HomeDashboardScreen({
    super.key,
    required this.store,
    required this.onOpenStockTab,
  });

  String _fmt(double n) => '${store.currency} ${NumberFormat('#,##0').format(n.round())}';

  bool _isToday(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  @override
  Widget build(BuildContext context) {
    final todayOrders = store.orders.where((o) => o.status != 'cancelled' && _isToday(o.createdAt)).toList();
    final todaySales = todayOrders.fold(0.0, (sum, o) => sum + o.total);
    final todayCash = todayOrders.where((o) => o.paymentMethod == 'cash').fold(0.0, (sum, o) => sum + o.total);
    final todayOnline = todayOrders.where((o) => o.paymentMethod != 'cash').fold(0.0, (sum, o) => sum + o.total);
    final todayExpenses = store.cashTransactions
        .where((t) => (t.txType == 'expense' || t.txType == 'cash_out') && _isToday(t.createdAt))
        .fold(0.0, (sum, t) => sum + t.amount);
    final netCash = todayCash - todayExpenses;
    final pendingCount = store.orders
        .where((o) => o.status == 'pending' || o.status == 'preparing')
        .length;
    final lowItems = store.lowStockItems;

    return RefreshIndicator(
      onRefresh: store.refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (lowItems.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.secondaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Restock Essentials Fast!',
                          style: TextStyle(
                            color: AppColors.onSecondaryContainer,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${lowItems.first.name} is low (${NumberFormat('#,##0.##').format(lowItems.first.quantity)} ${lowItems.first.unit})'
                          '${lowItems.length > 1 ? " + ${lowItems.length - 1} more" : ""}',
                          style: const TextStyle(color: AppColors.onSecondaryContainer, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                    onPressed: onOpenStockTab,
                    child: const Text('Restock', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          const Text('POS Dashboard', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _kpiCard(
                  icon: Icons.payments_outlined,
                  iconBg: AppColors.successContainer,
                  iconFg: AppColors.onSuccessContainer,
                  label: 'Today Sales',
                  value: _fmt(todaySales),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpiCard(
                  icon: Icons.receipt_long_outlined,
                  iconBg: AppColors.secondaryContainer,
                  iconFg: AppColors.onSecondaryContainer,
                  label: 'Total Orders',
                  value: '${todayOrders.length}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpiCard(
                  icon: Icons.schedule_outlined,
                  iconBg: AppColors.warningContainer,
                  iconFg: AppColors.onWarningContainer,
                  label: 'Pending',
                  value: '$pendingCount',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          const Text('Quick Actions', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.25,
            children: [
              _quickActionCard(
                icon: Icons.add_shopping_cart_rounded,
                label: 'New Order',
                primary: true,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('POS New Order')),
                      body: PosScreen(
                        store: store,
                        onOpenPrinter: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => Scaffold(
                              appBar: AppBar(title: const Text('Thermal Printer')),
                              body: PrinterScreen(store: store),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _quickActionCard(
                icon: Icons.receipt_long_rounded,
                label: 'Live Orders',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Live Orders')),
                      body: OrdersScreen(store: store),
                    ),
                  ),
                ),
              ),
              _quickActionCard(
                icon: Icons.store_rounded,
                label: 'Shop Shift',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Shop Opening & Closing')),
                      body: CashScreen(store: store),
                    ),
                  ),
                ),
              ),
              _quickActionCard(
                icon: Icons.account_balance_wallet_outlined,
                label: "Today's Expenses",
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => ExpensesScreen(store: store)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Today's Net Cash & Online",
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _splitBox(
                        label: 'Net Cash (Cash - Exp)',
                        value: _fmt(netCash),
                        bg: AppColors.successContainer,
                        fg: AppColors.onSuccessContainer,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _splitBox(
                        label: 'Online / Card',
                        value: _fmt(todayOnline),
                        bg: AppColors.secondaryContainer,
                        fg: AppColors.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Cash Sale: ${_fmt(todayCash)}  ·  Expenses: -${_fmt(todayExpenses)}',
                  style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _splitBox({
    required String label,
    required String value,
    required Color bg,
    required Color fg,
  }) =>
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: fg)),
            const SizedBox(height: 2),
            Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: fg)),
          ],
        ),
      );

  Widget _kpiCard({
    required IconData icon,
    required Color iconBg,
    required Color iconFg,
    required String label,
    required String value,
  }) =>
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: iconBg,
              child: Icon(icon, size: 17, color: iconFg),
            ),
            const SizedBox(height: 10),
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant)),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      );

  Widget _quickActionCard({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool primary = false,
  }) =>
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: primary ? AppColors.primary : AppColors.secondaryContainer,
                child: Icon(
                  icon,
                  size: 24,
                  color: primary ? Colors.white : AppColors.onSecondaryContainer,
                ),
              ),
              const SizedBox(height: 10),
              Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );
}
