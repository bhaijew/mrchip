import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/pos_models.dart';
import '../services/pos_store.dart';
import '../theme/app_theme.dart';

class OrdersScreen extends StatefulWidget {
  final PosStore store;
  const OrdersScreen({super.key, required this.store});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  static const _statuses = ['all', 'pending', 'preparing', 'ready', 'completed', 'cancelled'];
  String _filterStatus = 'all';
  DateTime? _filterDate = DateTime.now();

  String _fmt(double n) => '${widget.store.currency} ${NumberFormat('#,##0').format(n.round())}';

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Color _statusBg(String s) {
    switch (s) {
      case 'pending':
        return AppColors.warningContainer;
      case 'preparing':
        return const Color(0xFFEFF6FF);
      case 'ready':
        return AppColors.successContainer;
      case 'completed':
        return AppColors.surfaceLow;
      case 'cancelled':
        return AppColors.errorContainer;
      default:
        return AppColors.surfaceLow;
    }
  }

  Color _statusFg(String s) {
    switch (s) {
      case 'pending':
        return AppColors.onWarningContainer;
      case 'preparing':
        return const Color(0xFF1D4ED8);
      case 'ready':
        return AppColors.onSuccessContainer;
      case 'completed':
        return AppColors.onSurface;
      case 'cancelled':
        return AppColors.onErrorContainer;
      default:
        return AppColors.onSurface;
    }
  }

  Future<void> _changeStatus(OrderModel o, String next) async {
    final err = await widget.store.updateOrderStatus(o.id, next);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    if ((next == 'preparing' || next == 'completed') &&
        widget.store.shop?.waEnabled == true &&
        o.customerPhone.trim().isNotEmpty) {
      final waErr = await widget.store.sendOrderConfirmationWhatsApp(o);
      if (mounted && waErr == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('WhatsApp sent to ${o.customerPhone}!')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final verifyOn = store.shop?.orderVerifyEnabled == true;
    final waOn = store.shop?.waEnabled == true;

    final dayOrders = _filterDate == null
        ? store.orders
        : store.orders.where((o) => _sameDay(o.createdAt, _filterDate!)).toList();

    final dayValid = dayOrders.where((o) => o.status != 'cancelled').toList();
    final dayTotal = dayValid.fold(0.0, (sum, o) => sum + o.total);

    final visibleOrders = _filterStatus == 'all'
        ? dayOrders
        : dayOrders.where((o) => o.status == _filterStatus).toList();

    return RefreshIndicator(
      onRefresh: store.refreshAll,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Date Switcher (Every Day Orders + All Days toggle)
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
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded),
                      onPressed: () => setState(() {
                        final base = _filterDate ?? DateTime.now();
                        _filterDate = base.subtract(const Duration(days: 1));
                      }),
                    ),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _filterDate ?? DateTime.now(),
                          firstDate: DateTime(2024),
                          lastDate: DateTime.now().add(const Duration(days: 1)),
                        );
                        if (picked != null) setState(() => _filterDate = picked);
                      },
                      child: Text(
                        _filterDate == null
                            ? 'All Days'
                            : _sameDay(_filterDate!, DateTime.now())
                                ? 'Today · ${DateFormat('dd MMM').format(_filterDate!)}'
                                : DateFormat('EEE, dd MMM').format(_filterDate!),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded),
                      onPressed: _filterDate == null || _sameDay(_filterDate!, DateTime.now())
                          ? null
                          : () => setState(() {
                                _filterDate = _filterDate!.add(const Duration(days: 1));
                              }),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _filterDate = _filterDate == null ? DateTime.now() : null;
                  }),
                  child: Text(_filterDate == null ? 'Today Only' : 'Show All'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF261813),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _filterDate == null ? 'TOTAL SALES' : "DAY'S SALES",
                      style: const TextStyle(color: Color(0xFFE2BFB2), fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _fmt(dayTotal),
                      style: const TextStyle(color: Color(0xFF4ADE80), fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('ORDERS',
                        style: TextStyle(color: Color(0xFFE2BFB2), fontSize: 11, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      '${dayValid.length}',
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _statuses.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, idx) {
                final st = _statuses[idx];
                final active = _filterStatus == st;
                final count = st == 'all'
                    ? dayOrders.length
                    : dayOrders.where((o) => o.status == st).length;
                return ChoiceChip(
                  label: Text('${st[0].toUpperCase()}${st.substring(1)} ($count)'),
                  selected: active,
                  onSelected: (_) => setState(() => _filterStatus = st),
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : AppColors.onSurface,
                  ),
                  backgroundColor: Colors.white,
                  side: BorderSide(color: active ? AppColors.primary : AppColors.outlineVariant),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          if (visibleOrders.isEmpty)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(
                child: Text('No orders match this filter.', style: TextStyle(color: AppColors.onSurfaceVariant)),
              ),
            )
          else
            ...visibleOrders.map((o) {
              final dailyCode = store.dailyOrderCode(o);
              final needsVerify = verifyOn && o.status == 'pending';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: needsVerify ? AppColors.primary : AppColors.outlineVariant,
                    width: needsVerify ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                dailyCode,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${o.orderType.replaceAll('_', ' ').toUpperCase()} · ${o.paymentMethod.toUpperCase()}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant, fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  DateFormat('dd MMM, hh:mm a').format(o.createdAt),
                                  style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Text(_fmt(o.total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: _statusBg(o.status),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _statuses.contains(o.status) ? o.status : 'preparing',
                              isDense: true,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _statusFg(o.status),
                              ),
                              items: _statuses
                                  .where((s) => s != 'all')
                                  .map((s) => DropdownMenuItem(value: s, child: Text(s.toUpperCase())))
                                  .toList(),
                              onChanged: (val) {
                                if (val != null && val != o.status) _changeStatus(o, val);
                              },
                            ),
                          ),
                        ),
                        if (o.tableNumber.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text('Table: ${o.tableNumber}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ],
                      ],
                    ),
                    if (o.customerName.isNotEmpty || o.customerPhone.isNotEmpty || o.deliveryAddress.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        [
                          if (o.customerName.isNotEmpty) o.customerName,
                          if (o.customerPhone.isNotEmpty) o.customerPhone,
                          if (o.deliveryAddress.isNotEmpty) o.deliveryAddress,
                        ].join(' · '),
                        style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                      ),
                    ],
                    if (o.notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('Note: ${o.notes}',
                          style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600)),
                    ],
                    const SizedBox(height: 8),
                    ...o.items.map(
                      (it) => Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${it.qty}x ${it.productName}${it.variantName.isNotEmpty ? " (${it.variantName})" : ""}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            Text(_fmt(it.lineTotal),
                                style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                    if (needsVerify) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.success),
                          onPressed: () async {
                            final err = await store.verifyAndConfirmOrder(o);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(err ?? 'Order $dailyCode verified & confirmed!')),
                            );
                          },
                          icon: const Icon(Icons.verified_rounded, size: 18),
                          label: const Text('Verify & Confirm Order'),
                        ),
                      ),
                    ],
                    const Divider(height: 18, color: AppColors.outlineVariant),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              if (store.shop == null) return;
                              final ok = await store.printer.printCustomerReceipt(store.shop!, o);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(ok ? 'Bill reprinted!' : (store.printer.lastError ?? 'Not connected'))),
                              );
                            },
                            icon: const Icon(Icons.receipt, size: 16),
                            label: const Text('Bill'),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final ok = await store.printer.printKitchenKot(o);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(ok ? 'KOT reprinted!' : (store.printer.lastError ?? 'Not connected'))),
                              );
                            },
                            icon: const Icon(Icons.restaurant, size: 16),
                            label: const Text('KOT'),
                          ),
                        ),
                        if (waOn && o.customerPhone.trim().isNotEmpty) ...[
                          const SizedBox(width: 6),
                          IconButton.filledTonal(
                            tooltip: 'Send WhatsApp Confirmation',
                            onPressed: () async {
                              final err = await store.sendOrderConfirmationWhatsApp(o, force: true);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(err ?? 'WhatsApp sent to ${o.customerPhone}!')),
                              );
                            },
                            icon: const Icon(Icons.chat_rounded, size: 18),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
