import 'package:flutter/material.dart';

import '../models/pos_models.dart';
import '../services/pos_store.dart';
import '../theme/app_theme.dart';

class CategoriesScreen extends StatefulWidget {
  final PosStore store;
  const CategoriesScreen({super.key, required this.store});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  static const _swatches = [
    '#c2410c',
    '#ea580c',
    '#d97706',
    '#15803d',
    '#0284c7',
    '#7c3aed',
    '#db2777',
    '#334155',
  ];

  Color _parseColor(String hex) {
    final clean = hex.replaceAll('#', '');
    if (clean.length == 6) {
      return Color(int.tryParse('FF$clean', radix: 16) ?? 0xFFC2410C);
    }
    return AppColors.primary;
  }

  Future<void> _openEditor([CategoryModel? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final sortCtrl = TextEditingController(
      text: '${existing?.sortOrder ?? (widget.store.allCategories.length + 1)}',
    );
    String color = existing?.colorHex ?? _swatches.first;
    bool active = existing?.isActive ?? true;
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
                  existing == null ? 'Add Category' : 'Edit Category',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Category Name',
                    hintText: 'e.g. Pizzas, Chips, Burgers, Drinks',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: sortCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Sort Order'),
                ),
                const SizedBox(height: 12),
                const Text('Color Badge', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _swatches.map((hex) {
                    final selected = color.toLowerCase() == hex.toLowerCase();
                    return GestureDetector(
                      onTap: () => setModalState(() => color = hex),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: _parseColor(hex),
                          shape: BoxShape.circle,
                          border: selected ? Border.all(color: Colors.black, width: 3) : null,
                        ),
                        child: selected ? const Icon(Icons.check, color: Colors.white, size: 18) : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active on POS & Live Menu', style: TextStyle(fontWeight: FontWeight.w600)),
                  value: active,
                  onChanged: (v) => setModalState(() => active = v),
                ),
                if (err != null) ...[
                  Text(err!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
                  const SizedBox(height: 8),
                ],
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
                              setModalState(() => err = 'Category name is required');
                              return;
                            }
                            setModalState(() {
                              saving = true;
                              err = null;
                            });
                            final res = await widget.store.saveCategory(
                              id: existing?.id,
                              name: nameCtrl.text.trim(),
                              colorHex: color,
                              sortOrder: int.tryParse(sortCtrl.text.trim()) ?? 0,
                              isActive: active,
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
                    child: Text(saving ? 'Saving...' : (existing == null ? 'Add Category' : 'Save Changes')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(CategoryModel c, int productCount) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Category?'),
        content: Text(
          productCount > 0
              ? 'Delete "${c.name}" and its $productCount product(s)?'
              : 'Delete category "${c.name}"?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final err = await widget.store.deleteCategory(c.id);
      if (!mounted || err == null) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final cats = s.allCategories;

    return Scaffold(
      appBar: AppBar(title: Text('Categories (${cats.length})')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add),
        label: const Text('Add Category'),
      ),
      body: RefreshIndicator(
        onRefresh: s.refreshAll,
        child: cats.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('No categories yet. Tap + Add Category.')),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: cats.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, idx) {
                  final c = cats[idx];
                  final count = s.allProducts.where((p) => p.categoryId == c.id).length;
                  final badgeColor = _parseColor(c.colorHex);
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
                            CircleAvatar(
                              radius: 22,
                              backgroundColor: badgeColor,
                              child: Text(
                                c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                                  Text(
                                    '$count product(s) · Sort #${c.sortOrder}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: c.isActive ? AppColors.successContainer : AppColors.surfaceLow,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                c.isActive ? 'Live' : 'Hidden',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: c.isActive ? AppColors.onSuccessContainer : AppColors.onSurfaceVariant,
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
                                  value: c.isActive,
                                  activeTrackColor: AppColors.primary,
                                  onChanged: (_) => s.toggleCategoryActive(c),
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
                                  onPressed: () => _openEditor(c),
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
                                  onPressed: () => _confirmDelete(c, count),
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
