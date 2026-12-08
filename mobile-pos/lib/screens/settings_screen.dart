import 'package:flutter/material.dart';

import '../services/pos_store.dart';

class ShopSettingsScreen extends StatefulWidget {
  final PosStore store;
  const ShopSettingsScreen({super.key, required this.store});

  @override
  State<ShopSettingsScreen> createState() => _ShopSettingsScreenState();
}

class _ShopSettingsScreenState extends State<ShopSettingsScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addrCtrl;
  late final TextEditingController _currCtrl;
  late final TextEditingController _footerCtrl;
  late final TextEditingController _taxCtrl;
  late final TextEditingController _pinCtrl;
  late int _paperWidth;
  late bool _pinLock;
  late bool _orderVerify;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final sh = widget.store.shop;
    _nameCtrl = TextEditingController(text: sh?.name ?? '');
    _phoneCtrl = TextEditingController(text: sh?.phone ?? '');
    _addrCtrl = TextEditingController(text: sh?.address ?? '');
    _currCtrl = TextEditingController(text: sh?.currency ?? 'Rs.');
    _footerCtrl = TextEditingController(text: sh?.footerText ?? '');
    _taxCtrl = TextEditingController(text: '${sh?.taxPercent ?? 0}');
    _pinCtrl = TextEditingController(text: sh?.posPin ?? '1234');
    _paperWidth = sh?.paperWidth == 80 ? 80 : 58;
    _pinLock = sh?.pinLockEnabled ?? true;
    _orderVerify = sh?.orderVerifyEnabled ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addrCtrl.dispose();
    _currCtrl.dispose();
    _footerCtrl.dispose();
    _taxCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final err = await widget.store.updateShopSettings(
      name: _nameCtrl.text,
      phone: _phoneCtrl.text,
      address: _addrCtrl.text,
      currency: _currCtrl.text,
      footerText: _footerCtrl.text,
      paperWidth: _paperWidth,
      taxPercent: double.tryParse(_taxCtrl.text.trim()) ?? 0,
      posPin: _pinCtrl.text,
      pinLockEnabled: _pinLock,
      orderVerifyEnabled: _orderVerify,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err ?? 'Shop settings saved & synced!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Shop & Receipt Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'Shop Name', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone Number', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _addrCtrl,
            decoration: const InputDecoration(labelText: 'Address', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _currCtrl,
                  decoration: const InputDecoration(labelText: 'Currency (e.g. Rs.)', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _taxCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Tax %', border: OutlineInputBorder()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _footerCtrl,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Receipt Footer Text', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          const Text('Thermal Paper Width', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 8),
          Row(
            children: [58, 80].map((mm) {
              final active = _paperWidth == mm;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: mm == 58 ? 8 : 0),
                  child: ChoiceChip(
                    label: Center(child: Text('${mm}mm Paper')),
                    selected: active,
                    onSelected: (_) => setState(() => _paperWidth = mm),
                    selectedColor: const Color(0xFFDC2626),
                    labelStyle: TextStyle(
                      color: active ? Colors.white : const Color(0xFF0F172A),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _pinCtrl,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(
              labelText: 'Mobile POS PIN (4–6 digits)',
              border: OutlineInputBorder(),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('PIN Lock Enabled', style: TextStyle(fontWeight: FontWeight.w700)),
            value: _pinLock,
            onChanged: (v) => setState(() => _pinLock = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Order Verification (Public Menu)', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Require staff Verify & Confirm on incoming /menu orders'),
            value: _orderVerify,
            onChanged: (v) => setState(() => _orderVerify = v),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_rounded),
              label: Text(_saving ? 'Saving...' : 'Save Settings'),
            ),
          ),
        ],
      ),
    );
  }
}
