import 'package:flutter/material.dart';

import '../services/pos_store.dart';

class PrinterScreen extends StatefulWidget {
  final PosStore store;
  const PrinterScreen({super.key, required this.store});

  @override
  State<PrinterScreen> createState() => _PrinterScreenState();
}

class _PrinterScreenState extends State<PrinterScreen> {
  @override
  void initState() {
    super.initState();
    widget.store.printer.scanPairedDevices();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.store.printer;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: p.isConnected ? const Color(0xFF86EFAC) : const Color(0xFFE2E8F0)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      p.isConnected ? Icons.print : Icons.print_disabled,
                      color: p.isConnected ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.isConnected ? 'Printer Connected' : 'No Printer Connected',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            p.isConnected
                                ? '${p.connectedName ?? "Thermal Printer"} (${p.connectedMac ?? ""})'
                                : 'Pair your Bluetooth printer in Android settings, then tap Connect below.',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F172A)),
                        onPressed: p.isConnected
                            ? () async {
                                final ok = await p.printTestSlip(widget.store.shop);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(ok ? 'Test slip sent to printer!' : (p.lastError ?? 'Print failed')),
                                  ),
                                );
                              }
                            : null,
                        icon: const Icon(Icons.receipt_long, size: 18),
                        label: const Text('Test Print'),
                      ),
                    ),
                    if (p.isConnected) ...[
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: p.disconnect,
                        child: const Text('Disconnect'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Auto-Print Customer Receipt', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Print bill immediately when order is saved'),
                value: p.autoPrintBill,
                onChanged: (v) => p.updatePrefs(autoBill: v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Also Print Kitchen Slip (KOT)', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Prints bold chef ticket without prices'),
                value: p.alsoPrintKot,
                onChanged: (v) => p.updatePrefs(kot: v),
              ),
              const Divider(height: 1),
              ListTile(
                title: const Text('Thermal Paper Width', style: TextStyle(fontWeight: FontWeight.w600)),
                trailing: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 58, label: Text('58mm')),
                    ButtonSegment(value: 80, label: Text('80mm')),
                  ],
                  selected: {p.paperWidthMm},
                  onSelectionChanged: (s) => p.updatePrefs(paperMm: s.first),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Paired Bluetooth Devices', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            TextButton.icon(
              onPressed: p.isBusy ? null : p.scanPairedDevices,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Refresh'),
            ),
          ],
        ),
        if (p.lastError != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Text(p.lastError!, style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 13)),
          ),
        if (p.isBusy)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (p.pairedDevices.isEmpty)
          const Card(
            elevation: 0,
            color: Colors.white,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'No paired Bluetooth printers found. Turn ON your thermal printer, pair it in Android Bluetooth Settings (PIN is usually 0000 or 1234), then tap Refresh.',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
              ),
            ),
          )
        else
          ...p.pairedDevices.map((d) {
            final selected = p.isConnected && p.connectedMac == d.macAdress;
            return Card(
              elevation: 0,
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: selected ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0)),
              ),
              child: ListTile(
                leading: Icon(Icons.bluetooth, color: selected ? const Color(0xFF16A34A) : const Color(0xFF0284C7)),
                title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(d.macAdress, style: const TextStyle(fontSize: 12)),
                trailing: selected
                    ? const Chip(
                        label: Text('Connected', style: TextStyle(color: Color(0xFF15803D), fontSize: 11)),
                        backgroundColor: Color(0xFFDCFCE7),
                      )
                    : FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
                        onPressed: () async {
                          final ok = await p.connect(d.macAdress, d.name);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(ok ? 'Connected to ${d.name}!' : (p.lastError ?? 'Failed'))),
                          );
                        },
                        child: const Text('Connect'),
                      ),
              ),
            );
          }),
      ],
    );
  }
}
