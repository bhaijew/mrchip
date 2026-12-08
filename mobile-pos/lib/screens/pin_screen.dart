import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/pos_store.dart';

/// 100% PIN-Only POS Login Screen (Zero Email or Password required!).
class PinLockScreen extends StatefulWidget {
  final PosStore store;
  const PinLockScreen({super.key, required this.store});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String _entered = '';
  bool _verifying = false;
  String? _error;

  Future<void> _submitPin([String? override]) async {
    final pin = override ?? _entered;
    if (pin.length < 4 || _verifying) return;
    setState(() {
      _verifying = true;
      _error = null;
    });
    final err = await widget.store.unlockWithPin(pin);
    if (!mounted) return;
    if (err != null) {
      HapticFeedback.heavyImpact();
      setState(() {
        _verifying = false;
        _error = err;
        _entered = '';
      });
    } else {
      HapticFeedback.mediumImpact();
    }
  }

  void _tapDigit(String d) {
    if (_verifying || _entered.length >= 6) return;
    HapticFeedback.lightImpact();
    setState(() {
      _error = null;
      _entered += d;
    });
    // Auto-unlock on 4 digits (standard 4-digit shop PIN); supports 5-6 digits via check button if needed
    final expectedLen = (widget.store.shop?.posPin.length ?? 4).clamp(4, 6);
    if (_entered.length == expectedLen) {
      _submitPin(_entered);
    }
  }

  void _backspace() {
    if (_verifying || _entered.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _entered = _entered.substring(0, _entered.length - 1);
      _error = null;
    });
  }

  Widget _numBtn(String label, {VoidCallback? onTap, IconData? icon, Color? bg, Color? fg}) {
    return SizedBox(
      width: 82,
      height: 68,
      child: Material(
        color: bg ?? Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _verifying ? null : (onTap ?? () => _tapDigit(label)),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: bg != null ? Colors.transparent : const Color(0xFFE2E8F0)),
              boxShadow: const [
                BoxShadow(color: Color(0x0A0F172A), blurRadius: 8, offset: Offset(0, 3)),
              ],
            ),
            alignment: Alignment.center,
            child: icon != null
                ? Icon(icon, size: 24, color: fg ?? const Color(0xFF0F172A))
                : Text(
                    label,
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      color: fg ?? const Color(0xFF0F172A),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shopName = widget.store.shop?.name ?? 'PIZZA POS';
    final dotCount = (_entered.length > 4 ? _entered.length : (widget.store.shop?.posPin.length ?? 4)).clamp(4, 6);

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F6),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset(
                    'assets/app_icon.png',
                    width: 84,
                    height: 84,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  shopName,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -0.4),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Enter Cashier POS PIN',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(dotCount, (i) {
                    final filled = i < _entered.length;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutBack,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      width: filled ? 20 : 16,
                      height: filled ? 20 : 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled ? const Color(0xFFC2410C) : Colors.white,
                        border: Border.all(
                          color: filled ? const Color(0xFFC2410C) : const Color(0xFFE2BFB2),
                          width: 2.2,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 28,
                  child: _verifying
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                            SizedBox(width: 8),
                            Text('Unlocking live POS...', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        )
                      : _error != null
                          ? Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w700, fontSize: 12),
                            )
                          : const Text(
                              'Live Cloud Sync · Bluetooth Printer Ready',
                              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                            ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  alignment: WrapAlignment.center,
                  children: [_numBtn('1'), _numBtn('2'), _numBtn('3')],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  alignment: WrapAlignment.center,
                  children: [_numBtn('4'), _numBtn('5'), _numBtn('6')],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  alignment: WrapAlignment.center,
                  children: [_numBtn('7'), _numBtn('8'), _numBtn('9')],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  alignment: WrapAlignment.center,
                  children: [
                    _numBtn('', icon: Icons.backspace_outlined, onTap: _backspace),
                    _numBtn('0'),
                    _numBtn(
                      '',
                      icon: Icons.check_rounded,
                      bg: const Color(0xFFC2410C),
                      fg: Colors.white,
                      onTap: () => _submitPin(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
