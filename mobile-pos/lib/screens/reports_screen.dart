import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/pos_store.dart';
import '../theme/app_theme.dart';

class ReportsScreen extends StatefulWidget {
  final PosStore store;
  const ReportsScreen({super.key, required this.store});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ItemStat {
  final String name;
  int qty = 0;
  double sale = 0;
  double cost = 0;
  double profit = 0;
  _ItemStat(this.name);
}

class _CustStat {
  final String name;
  final String phone;
  int orders = 0;
  double spent = 0;
  _CustStat(this.name, this.phone);
}

class _ReportsScreenState extends State<ReportsScreen> {
  DateTime _selectedDate = DateTime.now();

  String _fmt(double n) => '${widget.store.currency} ${NumberFormat('#,##0').format(n.round())}';

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final dayOrders = s.orders
        .where((o) => o.status != 'cancelled' && _sameDay(o.createdAt, _selectedDate))
        .toList();
    final dayExpenses = s.cashTransactions
        .where((t) =>
            (t.txType == 'expense' || t.txType == 'cash_out') &&
            _sameDay(t.createdAt, _selectedDate))
        .fold(0.0, (sum, t) => sum + t.amount);
    final dayCashIn = s.cashTransactions
        .where((t) => t.txType == 'cash_in' && _sameDay(t.createdAt, _selectedDate))
        .fold(0.0, (sum, t) => sum + t.amount);

    double daySales = 0;
    double cashSale = 0;
    double onlineSale = 0;
    double totalCost = 0;
    final itemMap = <String, _ItemStat>{};
    final custMap = <String, _CustStat>{};

    for (final o in dayOrders) {
      daySales += o.total;
      if (o.paymentMethod == 'cash') {
        cashSale += o.total;
      } else {
        onlineSale += o.total;
      }

      double orderCost = 0;
      for (final it in o.items) {
        final lineCost = it.costTotal > 0 ? it.costTotal : (it.unitCost * it.qty);
        orderCost += lineCost;
        final key = it.variantName.isNotEmpty ? '${it.productName} (${it.variantName})' : it.productName;
        final st = itemMap.putIfAbsent(key, () => _ItemStat(key));
        st.qty += it.qty;
        st.sale += it.lineTotal;
        st.cost += lineCost;
        st.profit += (it.lineTotal - lineCost);
      }
      totalCost += o.totalCost > 0 ? o.totalCost : orderCost;
    }

    for (final o in s.orders.where((o) => o.status != 'cancelled')) {
      final cname = o.customerName.trim();
      final cphone = o.customerPhone.trim();
      if (cname.isEmpty && cphone.isEmpty) continue;
      final key = cphone.isNotEmpty ? cphone : cname.toLowerCase();
      final cs = custMap.putIfAbsent(key, () => _CustStat(cname.isNotEmpty ? cname : cphone, cphone));
      cs.orders += 1;
      cs.spent += o.total;
    }

    // Real 7-day sales bars
    final weekDays = List.generate(7, (i) => _selectedDate.subtract(Duration(days: 6 - i)));
    final weekTotals = weekDays.map((d) {
      return s.orders
          .where((o) => o.status != 'cancelled' && _sameDay(o.createdAt, d))
          .fold(0.0, (sum, o) => sum + o.total);
    }).toList();
    final maxWeek = weekTotals.fold(0.0, (a, b) => a > b ? a : b);
    final weekSum = weekTotals.fold(0.0, (a, b) => a + b);

    final itemsList = itemMap.values.toList()..sort((a, b) => b.sale.compareTo(a.sale));
    final topProduct = itemsList.isNotEmpty ? itemsList.first : null;
    final topCustomers = custMap.values.toList()..sort((a, b) => b.orders.compareTo(a.orders));

    final netCashAfterExpenses = cashSale + dayCashIn - dayExpenses;
    final netSaleAfterExpenses = daySales - dayExpenses;
    final grossProfit = daySales - totalCost;
    final netProfit = grossProfit - dayExpenses;
    final isToday = _sameDay(_selectedDate, DateTime.now());

    final dayClosedShifts = s.cashSessions
        .where((cs) => cs.status == 'closed' && cs.closedAt != null && _sameDay(cs.closedAt!, _selectedDate))
        .toList();

    return RefreshIndicator(
      onRefresh: s.refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Daily Reports', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: () => setState(() {
                      _selectedDate = _selectedDate.subtract(const Duration(days: 1));
                    }),
                  ),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime(2024),
                        lastDate: DateTime.now().add(const Duration(days: 1)),
                      );
                      if (picked != null) setState(() => _selectedDate = picked);
                    },
                    child: Text(
                      isToday ? 'Today' : DateFormat('dd MMM').format(_selectedDate),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.primary),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: isToday
                        ? null
                        : () => setState(() {
                              _selectedDate = _selectedDate.add(const Duration(days: 1));
                            }),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Real Daily Sale, Cash, Online & Minus Expenses Executive Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF261813),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'REAL DAILY MANAGEMENT REPORT',
                      style: TextStyle(color: Color(0xFFE2BFB2), fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${dayOrders.length} Orders',
                      style: const TextStyle(color: Color(0xFFFFB599), fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Total Sale', style: TextStyle(color: Color(0xFFE2BFB2), fontSize: 11)),
                        Text(_fmt(daySales),
                            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('Sale - Expenses', style: TextStyle(color: Color(0xFFE2BFB2), fontSize: 11)),
                        Text(
                          _fmt(netSaleAfterExpenses),
                          style: TextStyle(
                            color: netSaleAfterExpenses >= 0 ? const Color(0xFF4ADE80) : const Color(0xFFF87171),
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(color: Color(0xFF5A4138), height: 22),
                Row(
                  children: [
                    Expanded(child: _darkStat('Cash Sale', _fmt(cashSale), const Color(0xFF86EFAC))),
                    Expanded(child: _darkStat('Online / Card', _fmt(onlineSale), const Color(0xFF7DD3FC))),
                    Expanded(child: _darkStat('Expenses (-)', '-${_fmt(dayExpenses)}', const Color(0xFFFCA5A5))),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _darkStat('Net Cash (Cash - Exp)', _fmt(netCashAfterExpenses), Colors.white)),
                    Expanded(child: _darkStat('Item Cost', _fmt(totalCost), const Color(0xFFFDE68A))),
                    Expanded(
                      child: _darkStat(
                        'Net Profit',
                        _fmt(netProfit),
                        netProfit >= 0 ? const Color(0xFF4ADE80) : const Color(0xFFF87171),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2x2 KPI Grid matching mobile ui/reports/code.html
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.45,
            children: [
              _kpiBox(Icons.payments_outlined, 'Net Cash', _fmt(netCashAfterExpenses)),
              _kpiBox(Icons.group_outlined, 'Customers', '${custMap.length}'),
              _kpiBox(
                Icons.fastfood_outlined,
                'Top Product',
                topProduct != null ? topProduct.name : 'No orders',
                sub: topProduct != null ? '${topProduct.qty} sold' : null,
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 13,
                          backgroundColor: AppColors.secondaryContainer,
                          child: Icon(Icons.trending_up, size: 15, color: AppColors.onSecondaryContainer),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Week (${_fmt(weekSum)})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(7, (i) {
                        final h = maxWeek > 0 ? (weekTotals[i] / maxWeek) * 28 + 4 : 4.0;
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 10,
                              height: h,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              DateFormat('E').format(weekDays[i]).substring(0, 1),
                              style: const TextStyle(fontSize: 9, color: AppColors.onSurfaceVariant),
                            ),
                          ],
                        );
                      }),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Daily Closed Shifts (Real Closing Reports)
          if (dayClosedShifts.isNotEmpty) ...[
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
                  const Text('Daily Shop Closings', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 8),
                  ...dayClosedShifts.map((cs) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLow,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Closed ${DateFormat('hh:mm a').format(cs.closedAt!)}',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                                ),
                                Text(
                                  'Net Profit: ${_fmt(cs.netProfit)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: cs.netProfit >= 0 ? AppColors.success : AppColors.error,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Sale: ${_fmt(cs.totalSales)} (Cash ${_fmt(cs.cashSales)} / Online ${_fmt(cs.onlineSales)}) · Exp: ${_fmt(cs.totalExpenses)}',
                              style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant),
                            ),
                            Text(
                              'Expected: ${_fmt(cs.expectedCash ?? 0)} · Counted: ${_fmt(cs.closingCash ?? 0)} · Diff: ${_fmt(cs.difference ?? 0)}',
                              style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant),
                            ),
                          ],
                        ),
                      )),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Item-Wise Profit Breakdown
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
                Text('Item-Wise Sales & Profit (${itemsList.length})',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 8),
                if (itemsList.isEmpty)
                  const Text('No items sold on this date.',
                      style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant))
                else
                  ...itemsList.map((it) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.secondaryContainer,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text('${it.qty}x',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                      color: AppColors.onSecondaryContainer)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(it.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                  Text('Sale ${_fmt(it.sale)} · Cost ${_fmt(it.cost)}',
                                      style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant)),
                                ],
                              ),
                            ),
                            Text(
                              '+${_fmt(it.profit)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: it.profit >= 0 ? AppColors.success : AppColors.error,
                              ),
                            ),
                          ],
                        ),
                      )),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Customers Section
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
                const Text('Customers', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 8),
                if (topCustomers.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No customer info recorded on orders yet.',
                      style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                    ),
                  )
                else
                  ...topCustomers.take(8).map(
                        (c) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: AppColors.primary,
                            child: Text(
                              c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                            ),
                          ),
                          title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          subtitle: c.phone.isNotEmpty ? Text(c.phone, style: const TextStyle(fontSize: 12)) : null,
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.secondaryContainer,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${c.orders} orders',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.onSecondaryContainer,
                              ),
                            ),
                          ),
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _darkStat(String label, String val, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFFE2BFB2), fontSize: 10)),
          const SizedBox(height: 2),
          Text(val, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      );

  Widget _kpiBox(IconData icon, String label, String value, {String? sub}) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: AppColors.secondaryContainer,
                  child: Icon(icon, size: 15, color: AppColors.onSecondaryContainer),
                ),
                const SizedBox(width: 6),
                Text(label, style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant)),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                if (sub != null)
                  Text(sub, style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant)),
              ],
            ),
          ],
        ),
      );
}
