import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/pos_store.dart';

class CashScreen extends StatefulWidget {
  final PosStore store;
  const CashScreen({super.key, required this.store});

  @override
  State<CashScreen> createState() => _CashScreenState();
}

class _CashScreenState extends State<CashScreen> {
  final _openCtrl = TextEditingController(text: '5000');
  final _amtCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  final _closeCtrl = TextEditingController();
  final _closeNoteCtrl = TextEditingController();
  String _txType = 'expense';
  bool _printZ = true;
  bool _busy = false;

  @override
  void dispose() {
    _openCtrl.dispose();
    _amtCtrl.dispose();
    _reasonCtrl.dispose();
    _closeCtrl.dispose();
    _closeNoteCtrl.dispose();
    super.dispose();
  }

  String _fmt(double n) => '${widget.store.currency} ${NumberFormat('#,##0').format(n.round())}';

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final open = s.openCashSession;

    return RefreshIndicator(
      onRefresh: s.refreshAll,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Live Day Profit Summary Banner (Sale, Cost, Profit, Cash vs Online!)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'DAY CLOSING · PROFIT SUMMARY',
                      style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w800),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: const Color(0xFF38BDF8)),
                      onPressed: () async {
                        if (s.shop == null) return;
                        final ok = await s.printer.printCashZReport(
                          shop: s.shop!,
                          openingCash: open?.openingCash ?? 0,
                          cashSales: s.reportCashSales,
                          onlineSales: s.reportOnlineSales,
                          totalCost: s.reportTotalCost,
                          cashIn: s.sessionCashIn,
                          cashOut: s.sessionCashOut,
                          expectedCash: s.sessionExpectedCash,
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(ok ? 'Z-Report printed!' : (s.printer.lastError ?? 'No BT printer'))),
                        );
                      },
                      icon: const Icon(Icons.print, size: 16),
                      label: const Text('Print Z-Report', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('NET PROFIT', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
                        Text(
                          _fmt(s.reportNetProfit),
                          style: const TextStyle(color: Color(0xFF4ADE80), fontSize: 25, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('TOTAL SALE', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
                        Text(
                          _fmt(s.reportTotalSales),
                          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(color: Color(0xFF334155), height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Cash: ${_fmt(s.reportCashSales)}', style: const TextStyle(color: Color(0xFF86EFAC), fontSize: 12, fontWeight: FontWeight.w600)),
                    Text('Online: ${_fmt(s.reportOnlineSales)}', style: const TextStyle(color: Color(0xFF7DD3FC), fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Cost: ${_fmt(s.reportTotalCost)}', style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 12, fontWeight: FontWeight.w600)),
                    Text('Expenses: -${_fmt(s.sessionCashOut)}', style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Net Cash (Cash - Exp): ${_fmt(s.reportCashSales - s.sessionCashOut)}',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    if (open != null)
                      Text(
                        'Opened ${DateFormat('hh:mm a').format(open.openedAt)}',
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (open == null)
            Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Open Cash Drawer Shift', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _openCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Opening Cash (${s.currency})',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: _busy
                          ? null
                          : () async {
                              setState(() => _busy = true);
                              final err = await s.openCashDrawer(double.tryParse(_openCtrl.text) ?? 0);
                              if (!context.mounted) return;
                              setState(() => _busy = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(err ?? 'Day shift opened!')),
                              );
                            },
                      icon: const Icon(Icons.lock_open),
                      label: const Text('OPEN DAY SHIFT', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            Card(
              elevation: 0,
              color: const Color(0xFFECFDF5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFFA7F3D0)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('EXPECTED CASH IN DRAWER', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF065F46))),
                    Text(_fmt(s.sessionExpectedCash), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF047857))),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Add Expense / Cash Entry', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 10),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'expense', label: Text('Expense')),
                        ButtonSegment(value: 'cash_out', label: Text('Cash Out')),
                        ButtonSegment(value: 'cash_in', label: Text('Cash In')),
                      ],
                      selected: {_txType},
                      onSelectionChanged: (v) => setState(() => _txType = v.first),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _amtCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Amount',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _reasonCtrl,
                            decoration: InputDecoration(
                              labelText: 'Reason (Cheese, Gas...)',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F172A)),
                      onPressed: _busy
                          ? null
                          : () async {
                              final amt = double.tryParse(_amtCtrl.text) ?? 0;
                              if (amt <= 0) return;
                              setState(() => _busy = true);
                              final err = await s.addCashEntry(
                                txType: _txType,
                                amount: amt,
                                reason: _reasonCtrl.text,
                              );
                              if (!context.mounted) return;
                              _amtCtrl.clear();
                              _reasonCtrl.clear();
                              setState(() => _busy = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(err ?? 'Saved cash entry!')),
                              );
                            },
                      child: const Text('Save Entry'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Close Day & Print Z-Report', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _closeCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Counted Physical Cash (${s.currency})',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _closeNoteCtrl,
                      decoration: InputDecoration(
                        labelText: 'Closing Note (Optional)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        isDense: true,
                      ),
                    ),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Print Profit & Cash Z-Report'),
                      value: _printZ,
                      onChanged: (v) => setState(() => _printZ = v ?? true),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
                      onPressed: _busy
                          ? null
                          : () async {
                              final counted = double.tryParse(_closeCtrl.text);
                              if (counted == null) return;
                              setState(() => _busy = true);
                              final err = await s.closeCashDrawer(
                                countedCash: counted,
                                notes: _closeNoteCtrl.text,
                                printZReport: _printZ,
                              );
                              if (!context.mounted) return;
                              _closeCtrl.clear();
                              _closeNoteCtrl.clear();
                              setState(() => _busy = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(err ?? 'Day closed & synced!')),
                              );
                            },
                      child: const Text('CLOSE DAY SHIFT', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Text('Recent Closed Shifts (Real-Time Closing History)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (s.cashSessions.where((c) => c.status == 'closed').isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('No closed shifts yet.', style: TextStyle(color: Color(0xFF64748B))),
            )
          else
            ...s.cashSessions.where((c) => c.status == 'closed').take(10).map((cs) => Card(
                  elevation: 0,
                  color: Colors.white,
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              cs.closedAt != null ? DateFormat('dd MMM yyyy, hh:mm a').format(cs.closedAt!) : 'Closed',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                            ),
                            Text(
                              'Net Profit: ${_fmt(cs.netProfit)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: cs.netProfit >= 0 ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Sale: ${_fmt(cs.totalSales)} (Cash ${_fmt(cs.cashSales)} / Online ${_fmt(cs.onlineSales)}) · Exp: ${_fmt(cs.totalExpenses)}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
                        ),
                        Text(
                          'Expected: ${_fmt(cs.expectedCash ?? 0)} · Counted: ${_fmt(cs.closingCash ?? 0)} · Diff: ${_fmt(cs.difference ?? 0)}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                )),
          const SizedBox(height: 14),
          const Text('Recent Cash Log', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (s.cashTransactions.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: Text('No cash entries yet.', style: TextStyle(color: Color(0xFF64748B)))),
            )
          else
            ...s.cashTransactions.take(20).map((t) {
              final plus = t.txType == 'cash_sale' || t.txType == 'cash_in';
              return Card(
                elevation: 0,
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    plus ? Icons.arrow_downward : Icons.arrow_upward,
                    color: plus ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                  ),
                  title: Text(t.reason.isEmpty ? t.txType : t.reason, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(DateFormat('dd MMM hh:mm a').format(t.createdAt), style: const TextStyle(fontSize: 11)),
                  trailing: Text(
                    '${plus ? "+" : "-"}${_fmt(t.amount)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: plus ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
