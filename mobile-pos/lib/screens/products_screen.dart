import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/pos_models.dart';
import '../services/pos_store.dart';
import '../theme/app_theme.dart';

class ProductsScreen extends StatefulWidget {
  final PosStore store;
  const ProductsScreen({super.key, required this.store});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _VariantRow {
  final TextEditingController nameCtrl;
  final TextEditingController priceCtrl;
  final TextEditingController costCtrl;
  _VariantRow({String name = '', String price = '', String cost = ''})
      : nameCtrl = TextEditingController(text: name),
        priceCtrl = TextEditingController(text: price),
        costCtrl = TextEditingController(text: cost);

  void dispose() {
    nameCtrl.dispose();
    priceCtrl.dispose();
    costCtrl.dispose();
  }
}

class _ProductsScreenState extends State<ProductsScreen> {
  String _filterCat = 'all';
  String _search = '';

  String _fmt(double n) => '${widget.store.currency} ${NumberFormat('#,##0').format(n.round())}';

  Future<void> _openEditor([ProductModel? existing]) async {
    final cats = widget.store.allCategories;
    if (cats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please create a Category first.')),
      );
      return;
    }

    String catId = existing?.categoryId ?? cats.first.id;
    if (!cats.any((c) => c.id == catId)) catId = cats.first.id;

    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final priceCtrl = TextEditingController(text: existing != null ? '${existing.price}' : '');
    final costCtrl = TextEditingController(text: existing != null ? '${existing.costPrice}' : '0');
    final imgCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    final sortCtrl = TextEditingController(
      text: '${existing?.sortOrder ?? (widget.store.allProducts.length + 1)}',
    );
    bool isActive = existing?.isActive ?? true;
    final variantRows = <_VariantRow>[
      if (existing != null)
        ...existing.variants.map(
          (v) => _VariantRow(name: v.name, price: '${v.price}', cost: '${v.costPrice}'),
        ),
    ];
    final stockLinks = <StockLink>[
      if (existing != null) ...existing.stockLinks,
    ];

    bool saving = false;
    bool uploadingImg = false;
    String? err;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null ? 'Add Product' : 'Edit Product',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: catId,
                  decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
                  items: cats
                      .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => catId = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Product Name',
                    hintText: 'e.g. Chicken Tikka Pizza',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Sale Price', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: costCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Cost Price', border: OutlineInputBorder()),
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
                        height: 110,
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
                                setModalState(() {
                                  uploadingImg = true;
                                  err = null;
                                });
                                final bytes = await file.readAsBytes();
                                final url = await widget.store.uploadProductImage(bytes, file.name);
                                if (!ctx.mounted) return;
                                setModalState(() {
                                  uploadingImg = false;
                                  if (url != null) {
                                    imgCtrl.text = url;
                                  } else {
                                    err = 'Upload failed. Run 009_mobile_storage_rls.sql in Supabase.';
                                  }
                                });
                              },
                        icon: uploadingImg
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.photo_library_outlined, size: 18),
                        label: Text(uploadingImg ? 'Uploading...' : 'Upload Photo'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 90,
                      child: TextField(
                        controller: sortCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Sort #', isDense: true, border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: imgCtrl,
                  onChanged: (_) => setModalState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Live Image URL (auto-filled on upload)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Size Variants (Small / Medium / Large)',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                    TextButton.icon(
                      onPressed: () => setModalState(() => variantRows.add(_VariantRow())),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add Size'),
                    ),
                  ],
                ),
                ...variantRows.asMap().entries.map((entry) {
                  final i = entry.key;
                  final r = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: r.nameCtrl,
                            decoration: const InputDecoration(hintText: 'Size', isDense: true, border: OutlineInputBorder()),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: r.priceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(hintText: 'Sale', isDense: true, border: OutlineInputBorder()),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: r.costCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(hintText: 'Cost', isDense: true, border: OutlineInputBorder()),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18, color: Color(0xFFDC2626)),
                          onPressed: () => setModalState(() {
                            variantRows.removeAt(i).dispose();
                          }),
                        ),
                      ],
                    ),
                  );
                }),
                if (widget.store.stockItems.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Auto-Deduct Stock on Sale',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                      TextButton.icon(
                        onPressed: () {
                          final first = widget.store.stockItems.first;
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
                    final validId = widget.store.stockItems.any((s) => s.id == link.stockItemId)
                        ? link.stockItemId
                        : widget.store.stockItems.first.id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<String>(
                              initialValue: validId,
                              isDense: true,
                              decoration: const InputDecoration(border: OutlineInputBorder()),
                              items: widget.store.stockItems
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
                            width: 72,
                            child: TextFormField(
                              initialValue: '${link.qty}',
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(hintText: 'Qty', isDense: true, border: OutlineInputBorder()),
                              onChanged: (v) {
                                final q = double.tryParse(v.trim()) ?? 1;
                                stockLinks[i] = StockLink(stockItemId: validId, qty: q);
                              },
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 18, color: Color(0xFFDC2626)),
                            onPressed: () => setModalState(() => stockLinks.removeAt(i)),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active on POS & Menu', style: TextStyle(fontWeight: FontWeight.w700)),
                  value: isActive,
                  onChanged: (v) => setModalState(() => isActive = v),
                ),
                if (err != null) ...[
                  Text(err!, style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12)),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: saving
                        ? null
                        : () async {
                            if (nameCtrl.text.trim().isEmpty) {
                              setModalState(() => err = 'Product name is required');
                              return;
                            }
                            final variants = variantRows
                                .where((r) => r.nameCtrl.text.trim().isNotEmpty)
                                .map((r) => ProductVariant(
                                      name: r.nameCtrl.text.trim(),
                                      price: double.tryParse(r.priceCtrl.text.trim()) ?? 0,
                                      costPrice: double.tryParse(r.costCtrl.text.trim()) ?? 0,
                                    ))
                                .toList();
                            final basePrice = double.tryParse(priceCtrl.text.trim()) ??
                                (variants.isNotEmpty ? variants.first.price : 0);
                            final baseCost = double.tryParse(costCtrl.text.trim()) ??
                                (variants.isNotEmpty ? variants.first.costPrice : 0);

                            setModalState(() {
                              saving = true;
                              err = null;
                            });
                            final res = await widget.store.saveProduct(
                              id: existing?.id,
                              categoryId: catId,
                              name: nameCtrl.text.trim(),
                              description: descCtrl.text.trim(),
                              price: basePrice,
                              costPrice: baseCost,
                              variants: variants,
                              stockLinks: stockLinks,
                              imageUrl: imgCtrl.text.trim(),
                              sortOrder: int.tryParse(sortCtrl.text.trim()) ?? 0,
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
                    child: Text(saving ? 'Saving...' : (existing == null ? 'Add Product' : 'Save Product')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(ProductModel p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Product?'),
        content: Text('Delete "${p.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final err = await widget.store.deleteProduct(p.id);
      if (!mounted || err == null) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final catMap = {for (final c in s.allCategories) c.id: c.name};
    final visible = s.allProducts.where((p) {
      if (_filterCat != 'all' && p.categoryId != _filterCat) return false;
      if (_search.trim().isNotEmpty &&
          !p.name.toLowerCase().contains(_search.trim().toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text('Products (${visible.length})')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFFDC2626),
        foregroundColor: Colors.white,
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add),
        label: const Text('Add Product'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search products...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text('All (${s.allProducts.length})'),
                    selected: _filterCat == 'all',
                    onSelected: (_) => setState(() => _filterCat = 'all'),
                  ),
                ),
                ...s.allCategories.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(c.name),
                      selected: _filterCat == c.id,
                      onSelected: (_) => setState(() => _filterCat = c.id),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: s.refreshAll,
              child: visible.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 100),
                        Center(child: Text('No products found.')),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 90),
                      itemCount: visible.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final p = visible[idx];
                        final priceText = p.variants.isNotEmpty
                            ? p.variants.map((v) => '${v.name}: ${_fmt(v.price)}').join(' · ')
                            : 'Sale: ${_fmt(p.price)} · Cost: ${_fmt(p.costPrice)}';
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.outlineVariant),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: p.imageUrl.isNotEmpty
                                        ? Image.network(
                                            p.imageUrl,
                                            width: 52,
                                            height: 52,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) => Container(
                                              width: 52,
                                              height: 52,
                                              color: AppColors.secondaryContainer,
                                              child: const Icon(Icons.fastfood_rounded, color: AppColors.primary),
                                            ),
                                          )
                                        : Container(
                                            width: 52,
                                            height: 52,
                                            color: AppColors.secondaryContainer,
                                            child: const Icon(Icons.fastfood_rounded, color: AppColors.primary),
                                          ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                                        Text(
                                          '${catMap[p.categoryId] ?? 'Menu'} · $priceText',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: p.isActive ? AppColors.successContainer : AppColors.surfaceLow,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      p.isActive ? 'Live' : 'Hidden',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: p.isActive ? AppColors.onSuccessContainer : AppColors.onSurfaceVariant,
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
                                        value: p.isActive,
                                        activeTrackColor: AppColors.primary,
                                        onChanged: (_) => s.toggleProductActive(p),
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
                                        onPressed: () => _openEditor(p),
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
                                        onPressed: () => _confirmDelete(p),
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
          ),
        ],
      ),
    );
  }
}
