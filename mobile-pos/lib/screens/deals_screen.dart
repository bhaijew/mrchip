import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/pos_models.dart';
import '../services/pos_store.dart';
import '../theme/app_theme.dart';

class DealsScreen extends StatefulWidget {
  final PosStore store;
  const DealsScreen({super.key, required this.store});

  @override
  State<DealsScreen> createState() => _DealsScreenState();
}

class _DealPick {
  final String key;
  final String label;
  final double unitSale;
  final double unitCost;
  int qty = 1;
  _DealPick({
    required this.key,
    required this.label,
    required this.unitSale,
    required this.unitCost,
  });
}

class _DealsScreenState extends State<DealsScreen> {
  String _fmt(double n) => '${widget.store.currency} ${NumberFormat('#,##0').format(n.round())}';

  CategoryModel? get _dealsCat {
    for (final c in widget.store.allCategories) {
      if (c.name.trim().toLowerCase() == 'deals') return c;
    }
    return null;
  }

  Future<void> _openDealBuilder([ProductModel? existing]) async {
    final s = widget.store;
    final dealsCatId = _dealsCat?.id;
    final nonDealCats = s.allCategories.where((c) => c.isActive && c.id != dealsCatId).toList();
    final baseProducts = s.products.where((p) => p.categoryId != dealsCatId).toList();

    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final saleCtrl = TextEditingController(text: existing != null ? '${existing.price}' : '');
    final costCtrl = TextEditingController(text: existing != null ? '${existing.costPrice}' : '');
    final imgCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    final picks = <_DealPick>[];
    final stockLinks = <StockLink>[if (existing != null) ...existing.stockLinks];
    String pickSearch = '';
    String pickCatId = 'all';
    bool isActive = existing?.isActive ?? true;
    bool saving = false;
    bool uploadingImg = false;
    String? err;

    void syncDescAndTotals(void Function(void Function()) setModalState) {
      final regSale = picks.fold(0.0, (sum, it) => sum + it.unitSale * it.qty);
      final regCost = picks.fold(0.0, (sum, it) => sum + it.unitCost * it.qty);
      descCtrl.text = picks.map((p) => '${p.qty}x ${p.label}').join(' + ');
      costCtrl.text = regCost.toStringAsFixed(0);
      if (saleCtrl.text.trim().isEmpty && regSale > 0) {
        saleCtrl.text = regSale.toStringAsFixed(0);
      }
      setModalState(() {});
    }

    void addPick(_DealPick opt, void Function(void Function()) setModalState) {
      final idx = picks.indexWhere((p) => p.key == opt.key);
      if (idx >= 0) {
        picks[idx].qty += 1;
      } else {
        picks.add(opt);
      }
      syncDescAndTotals(setModalState);
    }

    Future<void> handleProductTap(ProductModel p, void Function(void Function()) setModalState) async {
      if (p.variants.isEmpty) {
        addPick(
          _DealPick(key: p.id, label: p.name, unitSale: p.price, unitCost: p.costPrice),
          setModalState,
        );
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (dCtx) => AlertDialog(
          title: Text('Select Size: ${p.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: p.variants
                .map(
                  (v) => ListTile(
                    title: Text(v.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: Text(_fmt(v.price),
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
                    onTap: () {
                      Navigator.pop(dCtx);
                      addPick(
                        _DealPick(
                          key: '${p.id}__${v.name}',
                          label: '${p.name} (${v.name})',
                          unitSale: v.price,
                          unitCost: v.costPrice > 0 ? v.costPrice : p.costPrice,
                        ),
                        setModalState,
                      );
                    },
                  ),
                )
                .toList(),
          ),
        ),
      );
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final regSale = picks.fold(0.0, (sum, it) => sum + it.unitSale * it.qty);
          final regCost = picks.fold(0.0, (sum, it) => sum + it.unitCost * it.qty);
          final dealSaleVal = double.tryParse(saleCtrl.text.trim()) ?? 0;
          final savings = (regSale - dealSaleVal).clamp(0.0, double.infinity);

          final filteredProds = baseProducts.where((p) {
            if (pickCatId != 'all' && p.categoryId != pickCatId) return false;
            if (pickSearch.trim().isNotEmpty &&
                !p.name.toLowerCase().contains(pickSearch.trim().toLowerCase())) {
              return false;
            }
            return true;
          }).toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.90,
            maxChildSize: 0.96,
            builder: (_, scrollCtrl) => Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                16,
                18,
                MediaQuery.of(ctx).viewInsets.bottom + 18,
              ),
              child: ListView(
                controller: scrollCtrl,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        existing == null ? 'Create Combo Deal' : 'Edit Combo Deal',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Deal Name',
                      hintText: 'e.g. Family Feast Deal 1',
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Search & Pick Items
                  const Text('1. Pick Menu Items for Deal',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 6),
                  TextField(
                    onChanged: (v) => setModalState(() => pickSearch = v),
                    decoration: const InputDecoration(
                      hintText: 'Search menu items...',
                      prefixIcon: Icon(Icons.search, size: 18),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 34,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: const Text('All', style: TextStyle(fontSize: 11)),
                            selected: pickCatId == 'all',
                            onSelected: (_) => setModalState(() => pickCatId = 'all'),
                          ),
                        ),
                        ...nonDealCats.map(
                          (c) => Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(c.name, style: const TextStyle(fontSize: 11)),
                              selected: pickCatId == c.id,
                              onSelected: (_) => setModalState(() => pickCatId = c.id),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (filteredProds.isEmpty)
                    const Text('No active items found.', style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant))
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: filteredProds.map((p) {
                        final hasSizes = p.variants.isNotEmpty;
                        return ActionChip(
                          backgroundColor: AppColors.surfaceLow,
                          label: Text(
                            hasSizes ? '${p.name} (Sizes)' : '${p.name} · ${_fmt(p.price)}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                          onPressed: () => handleProductTap(p, setModalState),
                        );
                      }).toList(),
                    ),

                  if (picks.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Selected Deal Items',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.onSecondaryContainer)),
                          const SizedBox(height: 6),
                          ...picks.asMap().entries.map((entry) {
                            final i = entry.key;
                            final p = entry.value;
                            return Row(
                              children: [
                                Expanded(
                                  child: Text('${p.qty}x ${p.label}',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline, size: 18),
                                  onPressed: () {
                                    if (p.qty > 1) {
                                      p.qty -= 1;
                                    } else {
                                      picks.removeAt(i);
                                    }
                                    syncDescAndTotals(setModalState);
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline, size: 18),
                                  onPressed: () {
                                    p.qty += 1;
                                    syncDescAndTotals(setModalState);
                                  },
                                ),
                              ],
                            );
                          }),
                          const Divider(color: AppColors.outlineVariant),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Regular: ${_fmt(regSale)}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                              Text('Cost: ${_fmt(regCost)}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                              if (dealSaleVal > 0 && savings > 0)
                                Text('Save ${_fmt(savings)}',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.success)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Deal Items Summary / Description'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: saleCtrl,
                          onChanged: (_) => setModalState(() {}),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Deal Sale Price'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: costCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Deal Cost Price'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (imgCtrl.text.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          imgCtrl.text.trim(),
                          height: 100,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: uploadingImg
                              ? null
                              : () async {
                                  final picker = ImagePicker();
                                  final file = await picker.pickImage(
                                    source: ImageSource.gallery,
                                    maxWidth: 900,
                                    imageQuality: 80,
                                  );
                                  if (file == null) return;
                                  setModalState(() => uploadingImg = true);
                                  final bytes = await file.readAsBytes();
                                  final url = await s.uploadProductImage(bytes, file.name);
                                  if (!ctx.mounted) return;
                                  setModalState(() {
                                    uploadingImg = false;
                                    if (url != null) imgCtrl.text = url;
                                  });
                                },
                          icon: const Icon(Icons.photo_library_outlined, size: 18),
                          label: Text(uploadingImg ? 'Uploading...' : 'Upload Deal Photo'),
                        ),
                      ),
                    ],
                  ),

                  if (s.stockItems.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Auto-Deduct Stock on Deal Sale',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                        TextButton.icon(
                          onPressed: () {
                            final first = s.stockItems.first;
                            setModalState(() => stockLinks.add(StockLink(stockItemId: first.id, qty: 1)));
                          },
                          icon: const Icon(Icons.inventory_2_outlined, size: 15),
                          label: const Text('Link Stock'),
                        ),
                      ],
                    ),
                    ...stockLinks.asMap().entries.map((entry) {
                      final i = entry.key;
                      final link = entry.value;
                      final validId = s.stockItems.any((st) => st.id == link.stockItemId)
                          ? link.stockItemId
                          : s.stockItems.first.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: DropdownButtonFormField<String>(
                                initialValue: validId,
                                isDense: true,
                                items: s.stockItems
                                    .map((st) => DropdownMenuItem(value: st.id, child: Text('${st.name} (${st.unit})')))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setModalState(() => stockLinks[i] = StockLink(stockItemId: v, qty: link.qty));
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 6),
                            SizedBox(
                              width: 70,
                              child: TextFormField(
                                initialValue: '${link.qty}',
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(hintText: 'Qty', isDense: true),
                                onChanged: (v) {
                                  final q = double.tryParse(v.trim()) ?? 1;
                                  stockLinks[i] = StockLink(stockItemId: validId, qty: q);
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 18, color: AppColors.error),
                              onPressed: () => setModalState(() => stockLinks.removeAt(i)),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],

                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active on POS & Live Menu', style: TextStyle(fontWeight: FontWeight.w600)),
                    value: isActive,
                    onChanged: (v) => setModalState(() => isActive = v),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 6),
                    Text(err!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
                  ],
                  const SizedBox(height: 12),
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
                                setModalState(() => err = 'Deal name is required');
                                return;
                              }
                              setModalState(() {
                                saving = true;
                                err = null;
                              });
                              final catId = await s.ensureDealsCategory();
                              if (catId == null) {
                                setModalState(() {
                                  saving = false;
                                  err = 'Could not create Deals category';
                                });
                                return;
                              }
                              final res = await s.saveProduct(
                                id: existing?.id,
                                categoryId: catId,
                                name: nameCtrl.text.trim(),
                                description: descCtrl.text.trim(),
                                price: double.tryParse(saleCtrl.text.trim()) ?? 0,
                                costPrice: double.tryParse(costCtrl.text.trim()) ?? 0,
                                variants: const [],
                                stockLinks: stockLinks,
                                imageUrl: imgCtrl.text.trim(),
                                sortOrder: existing?.sortOrder ?? 1,
                                isActive: isActive,
                              );
                              if (!ctx.mounted) return;
                              if (res == null) {
                                Navigator.pop(ctx);
                              } else {
                                setModalState(() {
                                  saving = false;
                                  err = res;
                                });
                              }
                            },
                      child: Text(saving ? 'Saving...' : (existing == null ? 'Create Deal' : 'Save Deal')),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final dealsCat = _dealsCat;
    final deals = dealsCat == null
        ? <ProductModel>[]
        : s.allProducts.where((p) => p.categoryId == dealsCat.id).toList();

    return Scaffold(
      appBar: AppBar(title: Text('Deals & Combos (${deals.length})')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _openDealBuilder(),
        icon: const Icon(Icons.local_fire_department_rounded),
        label: const Text('New Deal'),
      ),
      body: RefreshIndicator(
        onRefresh: s.refreshAll,
        child: deals.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('No deals yet. Tap + New Deal to create a combo!')),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: deals.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, idx) {
                  final d = deals[idx];
                  return Container(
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
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: d.imageUrl.isNotEmpty
                                  ? Image.network(
                                      d.imageUrl,
                                      width: 50,
                                      height: 50,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        width: 50,
                                        height: 50,
                                        color: AppColors.secondaryContainer,
                                        child: const Icon(Icons.local_fire_department_rounded, color: AppColors.primary),
                                      ),
                                    )
                                  : Container(
                                      width: 50,
                                      height: 50,
                                      color: AppColors.secondaryContainer,
                                      child: const Icon(Icons.local_fire_department_rounded, color: AppColors.primary),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(d.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                                  if (d.description.isNotEmpty)
                                    Text(
                                      d.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                                    ),
                                  Text(
                                    'Sale: ${_fmt(d.price)} · Cost: ${_fmt(d.costPrice)}',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: d.isActive ? AppColors.successContainer : AppColors.surfaceLow,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                d.isActive ? 'Live' : 'Hidden',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: d.isActive ? AppColors.onSuccessContainer : AppColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18, color: AppColors.outlineVariant),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Switch(
                                  value: d.isActive,
                                  activeTrackColor: AppColors.primary,
                                  onChanged: (_) => s.toggleProductActive(d),
                                ),
                                const Text('Visible', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              ],
                            ),
                            Row(
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    minimumSize: Size.zero,
                                  ),
                                  onPressed: () => _openDealBuilder(d),
                                  icon: const Icon(Icons.edit_outlined, size: 16),
                                  label: const Text('Edit', style: TextStyle(fontSize: 12)),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                    side: const BorderSide(color: AppColors.errorContainer),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    minimumSize: Size.zero,
                                  ),
                                  onPressed: () => s.deleteProduct(d.id),
                                  icon: const Icon(Icons.delete_outline, size: 16),
                                  label: const Text('Delete', style: TextStyle(fontSize: 12)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
