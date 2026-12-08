import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/home_dashboard_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/pin_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/settings_hub_screen.dart';
import 'screens/stock_screen.dart';
import 'screens/verify_orders_screen.dart';
import 'services/pos_store.dart';
import 'services/printer_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final printer = PrinterService();
  final store = PosStore(printer);
  runApp(PizzaPosApp(store: store, printer: printer));
}

class PizzaPosApp extends StatefulWidget {
  final PosStore store;
  final PrinterService printer;
  const PizzaPosApp({super.key, required this.store, required this.printer});

  @override
  State<PizzaPosApp> createState() => _PizzaPosAppState();
}

class _PizzaPosAppState extends State<PizzaPosApp> {
  bool _ready = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_onUpdate);
    widget.printer.addListener(_onUpdate);
    widget.store.bootstrap().then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.store.removeListener(_onUpdate);
    widget.printer.removeListener(_onUpdate);
    super.dispose();
  }

  void _selectTab(int idx) {
    if (_tab == idx) return;
    HapticFeedback.selectionClick();
    setState(() => _tab = idx);
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    int badge = 0,
  }) {
    final active = _tab == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _selectTab(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    active ? activeIcon : icon,
                    size: 24,
                    color: active ? AppColors.primary : AppColors.onSurfaceVariant,
                  ),
                  if (badge > 0)
                    Positioned(
                      right: -8,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.error,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          '$badge',
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active ? AppColors.primary : AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showVerify = widget.store.shop?.orderVerifyEnabled == true;
    final screens = <Widget>[
      HomeDashboardScreen(
        store: widget.store,
        onOpenStockTab: () => _selectTab(1),
      ),
      StockScreen(store: widget.store),
      if (showVerify) VerifyOrdersScreen(store: widget.store),
      ReportsScreen(store: widget.store),
      SettingsHubScreen(store: widget.store),
    ];
    final safeTab = _tab.clamp(0, screens.length - 1);

    Widget home;
    if (!_ready) {
      home = const Scaffold(body: Center(child: CircularProgressIndicator()));
    } else if (!widget.store.pinUnlocked) {
      home = PinLockScreen(store: widget.store);
    } else {
      home = Scaffold(
        body: Column(
          children: [
            ShopAppHeader(
              shopName: widget.store.shop?.name ?? 'Shop POS',
              location: widget.store.shop?.address ?? '',
              loading: widget.store.loading,
              onSync: widget.store.refreshAll,
              onLock: widget.store.lockWithPin,
            ),
            if (widget.store.latestAlertOrder != null)
              Builder(
                builder: (ctx) {
                  final ord = widget.store.latestAlertOrder!;
                  final code = widget.store.dailyOrderCode(ord);
                  return Container(
                    margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [
                        BoxShadow(color: Color(0x26000000), blurRadius: 8, offset: Offset(0, 3)),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.notifications_active_rounded, color: Colors.white),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'New Live Order #$code (${ord.orderType.toUpperCase()})',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                              Text(
                                '${ord.customerName.isNotEmpty ? "${ord.customerName} · " : ""}${widget.store.currency} ${ord.total.round()}',
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            minimumSize: Size.zero,
                          ),
                          onPressed: () {
                            widget.store.clearOrderAlert();
                            Navigator.push(
                              ctx,
                              MaterialPageRoute<void>(
                                builder: (_) => Scaffold(
                                  appBar: AppBar(title: const Text('Live Orders')),
                                  body: OrdersScreen(store: widget.store),
                                ),
                              ),
                            );
                          },
                          child: const Text('View', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white, size: 18),
                          onPressed: widget.store.clearOrderAlert,
                        ),
                      ],
                    ),
                  );
                },
              ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: KeyedSubtree(key: ValueKey(safeTab), child: screens[safeTab]),
              ),
            ),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                _buildNavItem(
                  index: 0,
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Dashboard',
                ),
                _buildNavItem(
                  index: 1,
                  icon: Icons.inventory_2_outlined,
                  activeIcon: Icons.inventory_2_rounded,
                  label: 'Stock',
                  badge: widget.store.lowStockItems.length,
                ),
                if (showVerify)
                  _buildNavItem(
                    index: 2,
                    icon: Icons.verified_outlined,
                    activeIcon: Icons.verified_rounded,
                    label: 'Verify',
                    badge: widget.store.pendingVerifyOrders.length,
                  ),
                _buildNavItem(
                  index: showVerify ? 3 : 2,
                  icon: Icons.bar_chart_outlined,
                  activeIcon: Icons.bar_chart_rounded,
                  label: 'Reports',
                ),
                _buildNavItem(
                  index: showVerify ? 4 : 3,
                  icon: Icons.settings_outlined,
                  activeIcon: Icons.settings_rounded,
                  label: 'Settings',
                ),
              ],
            ),
          ),
        ),
      );
    }

    return MaterialApp(
      title: 'Mr Chips',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: home,
    );
  }
}
