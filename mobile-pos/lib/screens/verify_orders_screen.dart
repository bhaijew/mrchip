import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/pos_store.dart';
import '../theme/app_theme.dart';

class VerifyOrdersScreen extends StatelessWidget {
  final PosStore store;
  const VerifyOrdersScreen({super.key, required this.store});

  String _fmt(double n) => '${store.currency} ${NumberFormat('#,##0').format(n.round())}';

  @override
  Widget build(BuildContext context) {
    final pending = store.pendingVerifyOrders;

    return RefreshIndicator(
      onRefresh: store.refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Verify Orders', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.warningContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${pending.length} Pending',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onWarningContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (pending.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: const Column(
                children: [
                  Icon(Icons.verified_outlined, size: 42, color: AppColors.success),
                  SizedBox(height: 8),
                  Text('All orders verified!', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  SizedBox(height: 4),
                  Text(
                    'New incoming orders from your live menu will appear here automatically.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                  ),
                ],
              ),
            )
          else
            ...pending.map((o) {
              final code = store.dailyOrderCode(o);
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primary, width: 1.4),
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
                                code,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  o.orderType.replaceAll('_', ' ').toUpperCase(),
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.onSurfaceVariant),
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
                    if (o.customerName.isNotEmpty || o.customerPhone.isNotEmpty || o.deliveryAddress.isNotEmpty) ...[
                      const SizedBox(height: 8),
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
                    const Divider(height: 16, color: AppColors.outlineVariant),
                    ...o.items.map(
                      (it) => Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${it.qty}x ${it.productName}${it.variantName.isNotEmpty ? " (${it.variantName})" : ""}',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ),
                            Text(_fmt(it.lineTotal),
                                style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side: const BorderSide(color: AppColors.errorContainer),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () async {
                              final err = await store.rejectOrder(o);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(err ?? 'Order $code rejected.')),
                              );
                            },
                            icon: const Icon(Icons.cancel_outlined, size: 18),
                            label: const Text('Reject', style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.success,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () async {
                              final err = await store.verifyAndConfirmOrder(o);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(err ?? 'Order $code confirmed!')),
                              );
                            },
                            icon: const Icon(Icons.check_circle_outline, size: 18),
                            label: const Text('Confirm Order', style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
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
