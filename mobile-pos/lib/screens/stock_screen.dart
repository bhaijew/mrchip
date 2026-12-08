import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/pos_models.dart';
import '../services/pos_store.dart';
import '../theme/app_theme.dart';
import 'products_screen.dart';

class StockScreen extends StatefulWidget {
  final PosStore store;
  const StockScreen({super.key, required this.store});

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  String _search = '';
  bool _showHistory = false;

  String _num(double n) => NumberFormat('#,##0.##').format(n);

  Future<void> _openStockDialog([StockItemModel? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final unitCtrl = TextEditingController(text: existing?.unit ?? 'pcs');
    final qtyCtrl = TextEditingController(text: existing != null ? '${existing.quantity}' : '0');
    final lowCtrl = TextEditingController(
      text: existing != null ? '${existing.lowStockThreshold}' : '10',
    );
    bool saving = false;
    String? err;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null ? 'Add Stock Item' : 'Edit Stock Item',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Item Name (e.g. Nuggets, Potatoes, Boxes)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Opening / Current Qty'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: unitCtrl,
                        decoration: const InputDecoration(labelText: 'Unit (KG, Box, pcs)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: lowCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Low Stock Alert Threshold'),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: saving
                        ? null
                        : () async {
                            if (nameCtrl.text.trim().isEmpty) {
                              setModal(() => err = 'Item name is required');
                              return;
                            }
                            setModal(() {
                              saving = true;
                              err = null;
                            });
                            final res = await widget.store.saveStockItem(
                              id: existing?.id,
                              name: nameCtrl.text.trim(),
                              unit: unitCtrl.text.trim(),
                              quantity: double.tryParse(qtyCtrl.text.trim()) ?? 0,
                              lowStockThreshold: double.tryParse(lowCtrl.text.trim()) ?? 10,
                            );
                            if (!ctx.mounted) return;
                            if (res == null) {
                              Navigator.pop(ctx);
                            } else {
                              setModal(() {
                                saving = false;
                                err = res;
                              });
                            }
                          },
                    child: Text(saving ? 'Saving...' : 'Save Stock Item'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openAddQtyDialog(StockItemModel item) async {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController(text: 'New Box / Stock Received');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add Stock: ${item.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Received Quantity (${item.unit})',
                hintText: 'e.g. 20',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note (e.g. New Box Arrived)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () async {
              final delta = double.tryParse(amtCtrl.text.trim()) ?? 0;
              if (delta <= 0) return;
              Navigator.pop(ctx);
              final err = await widget.store.addStockQuantity(
                item,
                delta,
                note: noteCtrl.text.trim().isEmpty ? 'New Stock Received' : noteCtrl.text.trim(),
              );
              if (!mounted || err == null) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
            },
            child: const Text('Add Stock +'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final items = s.stockItems.where((it) {
      if (_search.trim().isEmpty) return true;
      return it.name.toLowerCase().contains(_search.trim().toLowerCase());
    }).toList();

    final lowCount = s.stockItems.where((i) => i.isLow).length;

    return RefreshIndicator(
      onRefresh: s.refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Stock Ledger', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () => setState(() => _showHistory = !_showHistory),
                    icon: Icon(_showHistory ? Icons.inventory_2_outlined : Icons.history_rounded, size: 18),
                    label: Text(_showHistory ? 'Items' : 'History'),
                  ),
                  TextButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(builder: (_) => ProductsScreen(store: s)),
                    ),
                    icon: const Icon(Icons.fastfood_rounded, size: 18),
                    label: const Text('Products'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Top Summary Strip
          Row(
            children: [
              Expanded(
                child: _topPill('Total Items', '${s.stockItems.length}', AppColors.secondaryContainer, AppColors.onSecondaryContainer),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _topPill(
                  'Low / Out',
                  '$lowCount',
                  lowCount > 0 ? AppColors.errorContainer : AppColors.successContainer,
                  lowCount > 0 ? AppColors.onErrorContainer : AppColors.onSuccessContainer,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _topPill('Logs', '${s.stockLogs.length}', AppColors.surfaceLow, AppColors.onSurface),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_showHistory) ...[
            const Text('Stock Movement History (Received & Sold Out)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 8),
            if (s.stockLogs.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: const Text(
                  'No stock movements logged yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.onSurfaceVariant),
                ),
              )
            else
              ...s.stockLogs.map((log) {
                final isIn = log.changeType == 'stock_in';
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.outlineVariant),
                  ),
                  child: ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 18,
                      backgroundColor: isIn ? AppColors.successContainer : AppColors.errorContainer,
                      child: Icon(
                        isIn ? Icons.add_box_outlined : Icons.shopping_bag_outlined,
                        size: 18,
                        color: isIn ? AppColors.onSuccessContainer : AppColors.onErrorContainer,
                      ),
                    ),
                    title: Text(log.itemName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      '${log.note} · ${DateFormat('dd MMM, hh:mm a').format(log.createdAt)}',
                      style: const TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant),
                    ),
                    trailing: Text(
                      '${isIn ? "+" : "-"}${_num(log.qty)} ${log.unit}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: isIn ? AppColors.success : AppColors.error,
                      ),
                    ),
                  ),
                );
              }),
          ] else ...[
            TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: const InputDecoration(
                hintText: 'Search stock items (e.g. Nuggets, Potatoes)...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.inventory_2_outlined, size: 40, color: AppColors.onSurfaceVariant),
                    SizedBox(height: 8),
                    Text('No stock items added yet.', style: TextStyle(fontWeight: FontWeight.w600)),
                    SizedBox(height: 4),
                    Text(
                      'Tap "Add Stock Item" below to track received, sold out, and remaining stock.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                    ),
                  ],
                ),
              )
            else
              ...items.map((item) {
                final target = item.totalReceived > 0
                    ? item.totalReceived
                    : (item.lowStockThreshold > 0 ? item.lowStockThreshold * 3 : 30.0);
                final ratio = (item.quantity / target).clamp(0.0, 1.0).toDouble();
                final outOfStock = item.quantity <= 0;
                final statusColor = outOfStock
                    ? AppColors.error
                    : item.isLow
                        ? AppColors.warning
                        : AppColors.success;
                final statusBg = outOfStock
                    ? AppColors.errorContainer
                    : item.isLow
                        ? AppColors.warningContainer
                        : AppColors.successContainer;
                final statusText = outOfStock
                    ? 'Out of Stock'
                    : item.isLow
                        ? 'Low Stock'
                        : 'In Stock';

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.inventory_2_rounded, color: Colors.white),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: InkWell(
                              onTap: () => _openStockDialog(item),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                                  Text(
                                    'Alert <= ${_num(item.lowStockThreshold)} ${item.unit}',
                                    style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(20)),
                            child: Text(
                              statusText,
                              style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Received / Sold Out / Remaining 3-Column Ledger
                      Row(
                        children: [
                          Expanded(
                            child: _ledgerCell('Aya (Received)', '${_num(item.totalReceived)} ${item.unit}', AppColors.surfaceLow, AppColors.onSurface),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _ledgerCell('Sale Out', '${_num(item.totalSold)} ${item.unit}', AppColors.warningContainer, AppColors.onWarningContainer),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _ledgerCell('Baki (Left)', '${_num(item.quantity)} ${item.unit}', statusBg, statusColor),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 7,
                          backgroundColor: AppColors.surfaceLow,
                          valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              minimumSize: Size.zero,
                            ),
                            onPressed: () => _openAddQtyDialog(item),
                            icon: const Icon(Icons.add, size: 15),
                            label: const Text('Add Box / Stock', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: () => _openStockDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Add Stock Item', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _topPill(String label, String val, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Column(
          children: [
            Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: fg)),
            Text(val, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: fg)),
          ],
        ),
      );

  Widget _ledgerCell(String label, String val, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 10, color: fg)),
            Text(
              val,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg),
            ),
          ],
        ),
      );
}
