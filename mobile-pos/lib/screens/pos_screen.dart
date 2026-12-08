import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/pos_models.dart';
import '../services/pos_store.dart';

class PosScreen extends StatefulWidget {
  final PosStore store;
  final VoidCallback onOpenPrinter;
  const PosScreen({super.key, required this.store, required this.onOpenPrinter});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  String _selectedCatId = 'all';
  String _search = '';
  String? _pulsingProductId;

  Color _parseHex(String hex) {
    final clean = hex.replaceAll('#', '');
    final val = int.tryParse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
    return Color(val ?? 0xFFDC2626);
  }

  String _fmt(double n) => '${widget.store.currency} ${NumberFormat('#,##0').format(n.round())}';

  void _triggerPulse(String productId) {
    HapticFeedback.lightImpact();
    setState(() => _pulsingProductId = productId);
    Future<void>.delayed(const Duration(milliseconds: 160), () {
      if (mounted && _pulsingProductId == productId) {
        setState(() => _pulsingProductId = null);
      }
    });
  }

  void _onProductTap(ProductModel p) {
    if (p.variants.isEmpty) {
      widget.store.addToCart(p, price: p.price, costPrice: p.costPrice);
      _triggerPulse(p.id);
      return;
    }
    _showVariantPicker(p);
  }

  void _showVariantPicker(ProductModel p) {
    final noteCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(2)),
              ),
            ),
            Text(p.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            if (p.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(p.description, style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
              ),
            const SizedBox(height: 14),
            TextField(
              controller: noteCtrl,
              decoration: InputDecoration(
                labelText: 'Kitchen Note (Optional: Extra Cheese / No Onion)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            const Text('Tap Size to Add to Cart', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 8),
            ...p.variants.map(
              (v) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    widget.store.addToCart(
                      p,
                      variantName: v.name,
                      price: v.price,
                      costPrice: v.costPrice > 0 ? v.costPrice : p.costPrice,
                      note: noteCtrl.text,
                    );
                    _triggerPulse(p.id);
                    Navigator.pop(ctx);
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(v.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                      Text(_fmt(v.price), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFFDC2626))),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openCheckoutSheet() {
    String orderType = 'takeaway';
    String payment = 'cash';
    bool printBill = widget.store.printer.autoPrintBill;
    bool printKot = widget.store.printer.alsoPrintKot;
    bool submitting = false;

    final discCtrl = TextEditingController(text: '0');
    final delivCtrl = TextEditingController(text: '0');
    final tableCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final sub = widget.store.cartSubtotal;
          final disc = double.tryParse(discCtrl.text) ?? 0;
          final deliv = orderType == 'delivery' ? (double.tryParse(delivCtrl.text) ?? 0) : 0.0;
          final taxPct = widget.store.shop?.taxPercent ?? 0;
          final double taxable = (sub - disc).clamp(0, double.infinity).toDouble();
          final double taxAmt = taxable * (taxPct / 100.0);
          final double grand = (taxable + taxAmt + deliv).clamp(0, double.infinity).toDouble();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.88,
            maxChildSize: 0.95,
            minChildSize: 0.55,
            builder: (_, scrollCtrl) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Checkout & Thermal Print', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                      ),
                      TextButton(
                        onPressed: () {
                          widget.store.clearCart();
                          Navigator.pop(ctx);
                        },
                        child: const Text('Clear Cart', style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView(
                    controller: scrollCtrl,
                    padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(ctx).viewInsets.bottom + 24),
                    children: [
                      ...widget.store.cart.asMap().entries.map((entry) {
                        final i = entry.key;
                        final item = entry.value;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            item.variantName.isEmpty
                                ? item.product.name
                                : '${item.product.name} (${item.variantName})',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                          subtitle: Text(
                            item.note.isEmpty ? _fmt(item.unitPrice) : '${_fmt(item.unitPrice)} · ${item.note}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () {
                                  widget.store.decrementCart(i);
                                  if (widget.store.cart.isEmpty) {
                                    Navigator.pop(ctx);
                                  } else {
                                    setSheet(() {});
                                  }
                                },
                              ),
                              Text('${item.qty}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline, color: Color(0xFFDC2626)),
                                onPressed: () {
                                  widget.store.incrementCart(i);
                                  setSheet(() {});
                                },
                              ),
                            ],
                          ),
                        );
                      }),
                      const Divider(),
                      const SizedBox(height: 6),
                      const Text('Order Type', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      const SizedBox(height: 6),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'takeaway', label: Text('Takeaway')),
                          ButtonSegment(value: 'dine_in', label: Text('Dine-In')),
                          ButtonSegment(value: 'delivery', label: Text('Delivery')),
                        ],
                        selected: {orderType},
                        onSelectionChanged: (s) => setSheet(() => orderType = s.first),
                      ),
                      const SizedBox(height: 12),
                      const Text('Payment Method', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      const SizedBox(height: 6),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'cash', label: Text('Cash')),
                          ButtonSegment(value: 'online', label: Text('Online')),
                          ButtonSegment(value: 'card', label: Text('Card')),
                        ],
                        selected: {payment},
                        onSelectionChanged: (s) => setSheet(() => payment = s.first),
                      ),
                      const SizedBox(height: 12),
                      if (orderType == 'dine_in')
                        TextField(
                          controller: tableCtrl,
                          decoration: InputDecoration(
                            labelText: 'Table Number',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            isDense: true,
                          ),
                        ),
                      if (orderType == 'delivery') ...[
                        TextField(
                          controller: nameCtrl,
                          decoration: InputDecoration(
                            labelText: 'Customer Name',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: 'Phone Number',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: addrCtrl,
                          decoration: InputDecoration(
                            labelText: 'Delivery Address',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: discCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setSheet(() {}),
                              decoration: InputDecoration(
                                labelText: 'Discount (${widget.store.currency})',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                isDense: true,
                              ),
                            ),
                          ),
                          if (orderType == 'delivery') ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: delivCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setSheet(() {}),
                                decoration: InputDecoration(
                                  labelText: 'Delivery Fee',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: noteCtrl,
                        decoration: InputDecoration(
                          labelText: 'Order Note (Optional)',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Print Customer Thermal Slip'),
                        value: printBill,
                        onChanged: (v) => setSheet(() => printBill = v ?? true),
                      ),
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Also Print Kitchen KOT Slip'),
                        value: printKot,
                        onChanged: (v) => setSheet(() => printKot = v ?? false),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('GRAND TOTAL', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                            Text(
                              _fmt(grand),
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF16A34A)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFDC2626),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: submitting
                              ? null
                              : () async {
                                  setSheet(() => submitting = true);
                                  final res = await widget.store.submitOrder(
                                    orderType: orderType,
                                    paymentMethod: payment,
                                    discount: disc,
                                    deliveryFee: deliv,
                                    customerName: nameCtrl.text,
                                    customerPhone: phoneCtrl.text,
                                    deliveryAddress: addrCtrl.text,
                                    tableNumber: tableCtrl.text,
                                    notes: noteCtrl.text,
                                    printBillNow: printBill,
                                    printKotNow: printKot,
                                  );
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  if (!mounted) return;
                                  if (res.error != null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(res.error!), backgroundColor: const Color(0xFFDC2626)),
                                    );
                                  } else {
                                    HapticFeedback.mediumImpact();
                                    final pStatus = (printBill || printKot)
                                        ? (res.printedBill || res.printedKot
                                            ? ' · Printed!'
                                            : ' · Saved (connect BT printer)')
                                        : ' · Saved!';
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Order #${widget.store.dailyOrderCode(res.order!)}$pStatus'),
                                        backgroundColor: const Color(0xFF16A34A),
                                      ),
                                    );
                                  }
                                },
                          icon: submitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.print),
                          label: Text(
                            submitting
                                ? 'Saving & Printing...'
                                : (printBill || printKot)
                                    ? 'PLACE ORDER & PRINT SLIP'
                                    : 'PLACE ORDER',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cats = widget.store.categories;
    final filtered = widget.store.products.where((p) {
      if (_selectedCatId != 'all' && p.categoryId != _selectedCatId) return false;
      if (_search.trim().isNotEmpty && !p.name.toLowerCase().contains(_search.trim().toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    final catColorMap = {for (final c in cats) c.id: _parseHex(c.colorHex)};
    final printerOk = widget.store.printer.isConnected;
    final hasCart = widget.store.cart.isNotEmpty;

    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _search = v),
                      decoration: InputDecoration(
                        hintText: 'Search pizza, burger, deal...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        filled: true,
                        fillColor: Colors.white,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: widget.onOpenPrinter,
                    borderRadius: BorderRadius.circular(14),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                      decoration: BoxDecoration(
                        color: printerOk ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: printerOk ? const Color(0xFF86EFAC) : const Color(0xFFFECACA)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            printerOk ? Icons.print : Icons.print_disabled,
                            size: 18,
                            color: printerOk ? const Color(0xFF15803D) : const Color(0xFFDC2626),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            printerOk ? 'BT OK' : 'BT Off',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: printerOk ? const Color(0xFF15803D) : const Color(0xFFDC2626),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('All', style: TextStyle(fontWeight: FontWeight.w700)),
                      selected: _selectedCatId == 'all',
                      selectedColor: const Color(0xFF0F172A),
                      labelStyle: TextStyle(color: _selectedCatId == 'all' ? Colors.white : const Color(0xFF334155)),
                      onSelected: (_) => setState(() => _selectedCatId = 'all'),
                    ),
                  ),
                  ...cats.map((c) {
                    final sel = _selectedCatId == c.id;
                    final col = _parseHex(c.colorHex);
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        selected: sel,
                        selectedColor: col,
                        labelStyle: TextStyle(color: sel ? Colors.white : const Color(0xFF334155)),
                        onSelected: (_) => setState(() => _selectedCatId = c.id),
                      ),
                    );
                  }),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          widget.store.loading
                              ? 'Syncing live menu...'
                              : 'No products found.\nTap Settings -> Menu Products to add items.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFF64748B)),
                        ),
                      ),
                    )
                  : GridView.builder(
                      padding: EdgeInsets.fromLTRB(14, 8, 14, hasCart ? 96 : 20),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 1.08,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (_, idx) {
                        final p = filtered[idx];
                        final accent = catColorMap[p.categoryId] ?? const Color(0xFFDC2626);
                        final hasSizes = p.variants.isNotEmpty;
                        final inCartQty = widget.store.productQtyInCart(p.id);
                        final pulsing = _pulsingProductId == p.id;

                        return AnimatedScale(
                          scale: pulsing ? 0.94 : 1.0,
                          duration: const Duration(milliseconds: 140),
                          curve: Curves.easeOutBack,
                          child: Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _onProductTap(p),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: inCartQty > 0 ? accent : const Color(0xFFE2E8F0),
                                    width: inCartQty > 0 ? 2 : 1,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(color: Color(0x080F172A), blurRadius: 8, offset: Offset(0, 3)),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                      Container(
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: accent,
                                        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                                      ),
                                    ),
                                    if (p.imageUrl.isNotEmpty)
                                      ClipRRect(
                                        child: Image.network(
                                          p.imageUrl,
                                          height: 58,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                        ),
                                      ),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.all(11),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    p.name,
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                                  ),
                                                ),
                                                if (inCartQty > 0)
                                                  AnimatedSwitcher(
                                                    duration: const Duration(milliseconds: 180),
                                                    transitionBuilder: (child, anim) =>
                                                        ScaleTransition(scale: anim, child: child),
                                                    child: Container(
                                                      key: ValueKey(inCartQty),
                                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: accent,
                                                        borderRadius: BorderRadius.circular(10),
                                                      ),
                                                      child: Text(
                                                        '×$inCartQty',
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w900,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(
                                                  hasSizes ? 'From ${_fmt(p.price)}' : _fmt(p.price),
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 13.5,
                                                    color: accent,
                                                  ),
                                                ),
                                                if (!hasSizes && inCartQty > 0)
                                                  Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      InkWell(
                                                        onTap: () {
                                                          HapticFeedback.selectionClick();
                                                          widget.store.decrementProduct(p);
                                                        },
                                                        child: Container(
                                                          padding: const EdgeInsets.all(4),
                                                          decoration: BoxDecoration(
                                                            color: const Color(0xFFF1F5F9),
                                                            borderRadius: BorderRadius.circular(8),
                                                          ),
                                                          child: const Icon(Icons.remove, size: 15),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      InkWell(
                                                        onTap: () => _onProductTap(p),
                                                        child: Container(
                                                          padding: const EdgeInsets.all(4),
                                                          decoration: BoxDecoration(
                                                            color: accent,
                                                            borderRadius: BorderRadius.circular(8),
                                                          ),
                                                          child: const Icon(Icons.add, size: 15, color: Colors.white),
                                                        ),
                                                      ),
                                                    ],
                                                  )
                                                else if (hasSizes)
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFFF1F5F9),
                                                      borderRadius: BorderRadius.circular(7),
                                                    ),
                                                    child: Text(
                                                      '${p.variants.length} sizes',
                                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),

        // Smooth Animated Floating Cart Bar
        Positioned(
          left: 14,
          right: 14,
          bottom: 12,
          child: IgnorePointer(
            ignoring: !hasCart,
            child: AnimatedSlide(
              offset: hasCart ? Offset.zero : const Offset(0, 1.4),
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              child: AnimatedOpacity(
                opacity: hasCart ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 220),
                child: Material(
                  elevation: 8,
                  shadowColor: const Color(0x44DC2626),
                  color: const Color(0xFFDC2626),
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _openCheckoutSheet,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                                child: Container(
                                  key: ValueKey(widget.store.cartCount),
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${widget.store.cartCount}',
                                    style: const TextStyle(
                                      color: Color(0xFFDC2626),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child: Text(
                                  _fmt(widget.store.cartSubtotal),
                                  key: ValueKey(widget.store.cartSubtotal.round()),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Row(
                            children: [
                              Text(
                                'Checkout & Print',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14),
                              ),
                              SizedBox(width: 6),
                              Icon(Icons.print_rounded, color: Colors.white, size: 19),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
