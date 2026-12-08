import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../models/pos_models.dart';
import 'printer_service.dart';

/// PIN-Only Live POS Store (Zero Email/Password on Mobile!).
/// Uses x-pos-pin header verified strictly by Supabase Postgres RLS.
class PosStore extends ChangeNotifier {
  static const _kCacheShop = 'cache_shop_v3';
  static const _kCacheCats = 'cache_cats_v3';
  static const _kCacheProds = 'cache_prods_v3';
  static const _kCacheOrders = 'cache_orders_v3';
  static const _kCacheCashSess = 'cache_cash_sess_v3';
  static const _kCacheCashTx = 'cache_cash_tx_v3';

  final PrinterService printer;
  PosStore(this.printer);

  SupabaseClient? _client;
  String? activePin;
  bool pinUnlocked = false;

  ShopModel? shop;
  List<CategoryModel> allCategories = [];
  List<ProductModel> allProducts = [];
  List<OrderModel> orders = [];
  List<CashSessionModel> cashSessions = [];
  List<CashTxModel> cashTransactions = [];
  List<StockItemModel> stockItems = [];
  List<StockLogModel> stockLogs = [];
  List<EmployeeModel> employees = [];
  List<AttendanceModel> attendanceLogs = [];
  List<SalaryPaymentModel> salaryPayments = [];

  List<CategoryModel> get categories => allCategories.where((c) => c.isActive).toList();
  List<ProductModel> get products => allProducts.where((p) => p.isActive).toList();
  List<StockItemModel> get lowStockItems => stockItems.where((s) => s.isLow).toList();

  final List<CartItem> cart = [];
  bool loading = false;
  String? error;
  RealtimeChannel? _channel;
  Timer? _autoSyncTimer;
  int unreadOrderAlerts = 0;
  OrderModel? latestAlertOrder;
  final Set<String> _waSentOrderIds = {};
  final Set<String> _stockDeductedOrderIds = {};

  List<OrderModel> get pendingVerifyOrders =>
      orders.where((o) => o.status == 'pending').toList();

  void clearOrderAlert() {
    unreadOrderAlerts = 0;
    latestAlertOrder = null;
    notifyListeners();
  }

  /// Daily sequential order code e.g. 0712-1, 0712-2 (sorted by orderNumber so it never collides)
  String dailyOrderCode(OrderModel o) {
    final prefix = DateFormat('ddMM').format(o.createdAt);
    final sameDay = orders
        .where((x) =>
            x.createdAt.year == o.createdAt.year &&
            x.createdAt.month == o.createdAt.month &&
            x.createdAt.day == o.createdAt.day)
        .toList()
      ..sort((a, b) => a.orderNumber.compareTo(b.orderNumber));
    final idx = sameDay.indexWhere((x) => x.id == o.id);
    final seq = idx >= 0 ? idx + 1 : 1;
    return '$prefix-$seq';
  }

  String get currency => shop?.currency ?? 'Rs.';
  double get cartSubtotal => cart.fold(0.0, (sum, item) => sum + item.lineTotal);
  double get cartTotalCost => cart.fold(0.0, (sum, item) => sum + item.costTotal);
  int get cartCount => cart.fold(0, (sum, item) => sum + item.qty);

  int productQtyInCart(String productId) {
    return cart.where((c) => c.product.id == productId).fold(0, (sum, c) => sum + c.qty);
  }

  CashSessionModel? get openCashSession {
    for (final s in cashSessions) {
      if (s.status == 'open') return s;
    }
    return null;
  }

  List<OrderModel> get activeReportOrders {
    final open = openCashSession;
    if (open != null) {
      return orders
          .where((o) => o.status != 'cancelled' && !o.createdAt.isBefore(open.openedAt))
          .toList();
    }
    final now = DateTime.now();
    return orders
        .where((o) =>
            o.status != 'cancelled' &&
            o.createdAt.year == now.year &&
            o.createdAt.month == now.month &&
            o.createdAt.day == now.day)
        .toList();
  }

  double get reportCashSales => activeReportOrders
      .where((o) => o.paymentMethod == 'cash')
      .fold(0.0, (a, b) => a + b.total);
  double get reportOnlineSales => activeReportOrders
      .where((o) => o.paymentMethod != 'cash')
      .fold(0.0, (a, b) => a + b.total);
  double get reportTotalSales => reportCashSales + reportOnlineSales;
  double get reportTotalCost => activeReportOrders.fold(0.0, (a, b) => a + b.totalCost);
  double get reportGrossProfit => reportTotalSales - reportTotalCost;

  List<CashTxModel> get currentSessionTxs {
    final s = openCashSession;
    if (s == null) return [];
    return cashTransactions.where((t) => t.sessionId == s.id).toList();
  }

  double get sessionCashIn =>
      currentSessionTxs.where((t) => t.txType == 'cash_in').fold(0.0, (a, b) => a + b.amount);
  double get sessionCashOut => currentSessionTxs
      .where((t) => t.txType == 'cash_out' || t.txType == 'expense')
      .fold(0.0, (a, b) => a + b.amount);
  double get reportNetProfit => reportGrossProfit - sessionCashOut;

  double get sessionExpectedCash {
    final s = openCashSession;
    if (s == null) return 0;
    return s.openingCash + reportCashSales + sessionCashIn - sessionCashOut;
  }

  Future<void> bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    await _loadLocalCache(prefs);
    await printer.init();
    // Always open straight onto the PIN Pad — zero email/password!
    pinUnlocked = false;
    notifyListeners();
  }

  SupabaseClient _buildPinClient(String pin) {
    return SupabaseClient(
      AppConfig.defaultSupabaseUrl,
      AppConfig.defaultSupabaseAnonKey,
      headers: {'x-pos-pin': pin},
    );
  }

  /// PIN-Only Login: Verifies PIN directly against Supabase RLS (`x-pos-pin`).
  Future<String?> unlockWithPin(String enteredPin) async {
    final clean = enteredPin.trim();
    if (clean.length < 4) return 'Enter at least 4 digits';

    loading = true;
    error = null;
    notifyListeners();

    try {
      final candidate = _buildPinClient(clean);
      final rows = await candidate
          .from('shops')
          .select()
          .order('updated_at', ascending: false)
          .limit(1);

      if ((rows as List).isEmpty) {
        await candidate.dispose();
        loading = false;
        notifyListeners();
        return 'Incorrect PIN. Check PIN in Web Admin -> Shop & Mobile PIN.';
      }

      await _detachRealtime();
      await _client?.dispose();
      _client = candidate;
      activePin = clean;
      shop = ShopModel.fromJson(Map<String, dynamic>.from(rows.first as Map));
      pinUnlocked = true;
      await refreshAll();
      return null;
    } catch (e) {
      // Offline fallback: if cached shop has matching PIN, let cashier open cached menu!
      if (shop != null && shop!.posPin == clean) {
        _client = _buildPinClient(clean);
        activePin = clean;
        pinUnlocked = true;
        loading = false;
        notifyListeners();
        return null;
      }
      loading = false;
      notifyListeners();
      return 'Connection error. Check internet & retry.';
    }
  }

  void lockWithPin() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
    pinUnlocked = false;
    notifyListeners();
  }

  Future<void> silentSyncOrders() async {
    if (_client == null || shop == null || !pinUnlocked) return;
    try {
      final rows = await _client!
          .from('orders')
          .select('*, order_items(*)')
          .eq('shop_id', shop!.id)
          .order('created_at', ascending: false)
          .limit(150);
      final fetched = (rows as List)
          .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final existingIds = orders.map((o) => o.id).toSet();
      OrderModel? newestIncoming;
      for (final o in fetched) {
        if (!existingIds.contains(o.id)) {
          newestIncoming ??= o;
          unreadOrderAlerts += 1;
        }
      }
      orders = fetched;
      if (newestIncoming != null) {
        latestAlertOrder = newestIncoming;
        HapticFeedback.heavyImpact();
        SystemSound.play(SystemSoundType.alert);
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshAll() async {
    if (_client == null || shop == null) return;
    loading = true;
    error = null;
    notifyListeners();

    try {
      final sb = _client!;
      final shopRow = await sb.from('shops').select().eq('id', shop!.id).maybeSingle();
      if (shopRow != null) {
        shop = ShopModel.fromJson(Map<String, dynamic>.from(shopRow));
        await printer.updatePrefs(paperMm: shop!.paperWidth);
      }

      final results = await Future.wait([
        sb
            .from('categories')
            .select()
            .eq('shop_id', shop!.id)
            .order('sort_order', ascending: true)
            .order('name', ascending: true),
        sb
            .from('products')
            .select()
            .eq('shop_id', shop!.id)
            .order('sort_order', ascending: true)
            .order('name', ascending: true),
        sb
            .from('orders')
            .select('*, order_items(*)')
            .eq('shop_id', shop!.id)
            .order('created_at', ascending: false)
            .limit(150),
        sb
            .from('cash_sessions')
            .select()
            .eq('shop_id', shop!.id)
            .order('opened_at', ascending: false)
            .limit(30),
        sb
            .from('cash_transactions')
            .select()
            .eq('shop_id', shop!.id)
            .order('created_at', ascending: false)
            .limit(100),
      ]);

      allCategories = (results[0] as List)
          .map((e) => CategoryModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      allProducts = (results[1] as List)
          .map((e) => ProductModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      orders = (results[2] as List)
          .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      cashSessions = (results[3] as List)
          .map((e) => CashSessionModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      cashTransactions = (results[4] as List)
          .map((e) => CashTxModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      // Load Stock, Employees, Attendance & Salary safely (if 008 migration is applied)
      try {
        final extra = await Future.wait([
          sb.from('stock_items').select().eq('shop_id', shop!.id).order('name', ascending: true),
          sb.from('employees').select().eq('shop_id', shop!.id).order('name', ascending: true),
          sb.from('attendance_logs').select().eq('shop_id', shop!.id).order('att_date', ascending: false).limit(120),
          sb.from('salary_payments').select().eq('shop_id', shop!.id).order('salary_month', ascending: false).limit(120),
        ]);
        stockItems = (extra[0] as List).map((e) => StockItemModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
        employees = (extra[1] as List).map((e) => EmployeeModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
        attendanceLogs = (extra[2] as List).map((e) => AttendanceModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
        salaryPayments = (extra[3] as List).map((e) => SalaryPaymentModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
        try {
          final logRows = await sb
              .from('stock_logs')
              .select()
              .eq('shop_id', shop!.id)
              .order('created_at', ascending: false)
              .limit(120);
          stockLogs = (logRows as List)
              .map((e) => StockLogModel.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
        } catch (_) {}
      } catch (_) {}

      await _saveLocalCache();
      _attachRealtime(shop!.id);
    } catch (e) {
      error = 'Sync warning: $e';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void _attachRealtime(String shopId) {
    if (_channel != null || _client == null) return;
    final sb = _client!;
    _channel = sb
        .channel('mobile-pin-pos-$shopId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'categories',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'shop_id', value: shopId),
          callback: (_) => refreshAll(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'products',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'shop_id', value: shopId),
          callback: (_) => refreshAll(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'shops',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: shopId),
          callback: (_) => refreshAll(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'shop_id', value: shopId),
          callback: (payload) async {
            final newId = payload.newRecord['id']?.toString();
            if (newId == null) return;
            // Wait briefly so order_items finish committing in the same/adjacent request
            await Future<void>.delayed(const Duration(milliseconds: 350));
            try {
              final row = await sb
                  .from('orders')
                  .select('*, order_items(*)')
                  .eq('id', newId)
                  .maybeSingle();
              if (row != null) {
                final incoming = OrderModel.fromJson(Map<String, dynamic>.from(row));
                final existingIdx = orders.indexWhere((o) => o.id == incoming.id);
                if (existingIdx >= 0) {
                  orders[existingIdx] = incoming;
                } else {
                  orders.insert(0, incoming);
                  latestAlertOrder = incoming;
                  unreadOrderAlerts += 1;
                  HapticFeedback.heavyImpact();
                  SystemSound.play(SystemSoundType.alert);
                }
                await _saveLocalCache();
                notifyListeners();
              }
            } catch (_) {
              await refreshAll();
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'shop_id', value: shopId),
          callback: (payload) async {
            final id = payload.newRecord['id']?.toString();
            if (id == null) return;
            try {
              final row = await sb.from('orders').select('*, order_items(*)').eq('id', id).maybeSingle();
              if (row != null) {
                final updated = OrderModel.fromJson(Map<String, dynamic>.from(row));
                final idx = orders.indexWhere((o) => o.id == id);
                if (idx >= 0) {
                  orders[idx] = updated;
                } else {
                  orders.insert(0, updated);
                }
                notifyListeners();
              }
            } catch (_) {}
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'order_items',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'shop_id', value: shopId),
          callback: (payload) async {
            final ordId = payload.newRecord['order_id']?.toString();
            if (ordId == null) return;
            try {
              final row = await sb.from('orders').select('*, order_items(*)').eq('id', ordId).maybeSingle();
              if (row != null) {
                final updated = OrderModel.fromJson(Map<String, dynamic>.from(row));
                final idx = orders.indexWhere((o) => o.id == ordId);
                if (idx >= 0) {
                  orders[idx] = updated;
                  notifyListeners();
                }
              }
            } catch (_) {}
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'cash_sessions',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'shop_id', value: shopId),
          callback: (_) => refreshAll(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'cash_transactions',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'shop_id', value: shopId),
          callback: (_) => refreshAll(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'stock_items',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'shop_id', value: shopId),
          callback: (_) => refreshAll(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'employees',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'shop_id', value: shopId),
          callback: (_) => refreshAll(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'attendance_logs',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'shop_id', value: shopId),
          callback: (_) => refreshAll(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'salary_payments',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'shop_id', value: shopId),
          callback: (_) => refreshAll(),
        )
        .subscribe();

    // Auto-sync fallback every 10s so new orders always appear even if WebSocket sleeps
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      silentSyncOrders();
    });
  }

  Future<void> _detachRealtime() async {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
    if (_channel != null && _client != null) {
      await _client!.removeChannel(_channel!);
      _channel = null;
    }
  }

  Future<void> _saveLocalCache() async {
    final prefs = await SharedPreferences.getInstance();
    if (shop != null) await prefs.setString(_kCacheShop, jsonEncode(shop!.toJson()));
    await prefs.setString(_kCacheCats, jsonEncode(allCategories.map((e) => e.toJson()).toList()));
    await prefs.setString(_kCacheProds, jsonEncode(allProducts.map((e) => e.toJson()).toList()));
    await prefs.setString(_kCacheOrders, jsonEncode(orders.map((e) => e.toJson()).toList()));
    await prefs.setString(_kCacheCashSess, jsonEncode(cashSessions.map((e) => e.toJson()).toList()));
    await prefs.setString(_kCacheCashTx, jsonEncode(cashTransactions.map((e) => e.toJson()).toList()));
  }

  Future<void> _loadLocalCache(SharedPreferences prefs) async {
    try {
      final s = prefs.getString(_kCacheShop);
      if (s != null) shop = ShopModel.fromJson(jsonDecode(s) as Map<String, dynamic>);
      final c = prefs.getString(_kCacheCats);
      if (c != null) {
        allCategories = (jsonDecode(c) as List)
            .map((e) => CategoryModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      final p = prefs.getString(_kCacheProds);
      if (p != null) {
        allProducts = (jsonDecode(p) as List)
            .map((e) => ProductModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      final o = prefs.getString(_kCacheOrders);
      if (o != null) {
        orders = (jsonDecode(o) as List)
            .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      final cs = prefs.getString(_kCacheCashSess);
      if (cs != null) {
        cashSessions = (jsonDecode(cs) as List)
            .map((e) => CashSessionModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      final ct = prefs.getString(_kCacheCashTx);
      if (ct != null) {
        cashTransactions = (jsonDecode(ct) as List)
            .map((e) => CashTxModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
    } catch (_) {}
  }

  // ---------------- CASH & DAY CLOSING ACTIONS ----------------
  Future<String?> openCashDrawer(double openingCash) async {
    if (_client == null || shop == null) return 'Not connected';
    try {
      await _client!.from('cash_sessions').insert({
        'shop_id': shop!.id,
        'opening_cash': openingCash,
        'status': 'open',
      });
      await refreshAll();
      return null;
    } catch (e) {
      return 'Failed to open shift: $e';
    }
  }

  Future<String?> addCashEntry({
    required String txType,
    required double amount,
    required String reason,
  }) async {
    if (_client == null || shop == null) return 'Not connected';
    try {
      await _client!.from('cash_transactions').insert({
        'shop_id': shop!.id,
        'session_id': openCashSession?.id,
        'tx_type': txType,
        'amount': amount,
        'reason': reason.trim().isEmpty ? txType.replaceAll('_', ' ') : reason.trim(),
      });
      await refreshAll();
      return null;
    } catch (e) {
      return 'Failed to save entry: $e';
    }
  }

  Future<String?> closeCashDrawer({
    required double countedCash,
    required String notes,
    required bool printZReport,
  }) async {
    final s = openCashSession;
    if (_client == null || shop == null || s == null) return 'No open shift';
    final openAmt = s.openingCash;
    final cashSales = reportCashSales;
    final onlineSales = reportOnlineSales;
    final totalSales = reportTotalSales;
    final totalCost = reportTotalCost;
    final grossProfit = reportGrossProfit;
    final inAmt = sessionCashIn;
    final outAmt = sessionCashOut;
    final netProfit = reportNetProfit;
    final expAmt = sessionExpectedCash;

    try {
      await _client!.from('cash_sessions').update({
        'status': 'closed',
        'expected_cash': expAmt,
        'closing_cash': countedCash,
        'difference': countedCash - expAmt,
        'total_sales': totalSales,
        'cash_sales': cashSales,
        'online_sales': onlineSales,
        'total_cost': totalCost,
        'gross_profit': grossProfit,
        'total_expenses': outAmt,
        'net_profit': netProfit,
        'notes': notes.trim(),
        'closed_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', s.id);

      if (printZReport) {
        await printer.printCashZReport(
          shop: shop!,
          openingCash: openAmt,
          cashSales: cashSales,
          onlineSales: onlineSales,
          totalCost: totalCost,
          cashIn: inAmt,
          cashOut: outAmt,
          expectedCash: expAmt,
          countedCash: countedCash,
        );
      }

      await refreshAll();
      return null;
    } catch (e) {
      return 'Close failed: $e';
    }
  }

  // ---------------- REAL-TIME CART ACTIONS ----------------
  void addToCart(
    ProductModel product, {
    String variantName = '',
    double? price,
    double? costPrice,
    String note = '',
  }) {
    final unit = price ?? product.price;
    final unitCost = costPrice ?? product.costPrice;
    final key = '${product.id}__${variantName}__${note.trim()}';
    final idx = cart.indexWhere((c) => c.key == key);
    if (idx >= 0) {
      cart[idx].qty += 1;
    } else {
      cart.add(CartItem(
        product: product,
        variantName: variantName,
        unitPrice: unit,
        unitCost: unitCost,
        qty: 1,
        note: note.trim(),
      ));
    }
    notifyListeners();
  }

  void decrementProduct(ProductModel product) {
    final idx = cart.lastIndexWhere((c) => c.product.id == product.id);
    if (idx >= 0) decrementCart(idx);
  }

  void incrementCart(int index) {
    cart[index].qty += 1;
    notifyListeners();
  }

  void decrementCart(int index) {
    if (cart[index].qty > 1) {
      cart[index].qty -= 1;
    } else {
      cart.removeAt(index);
    }
    notifyListeners();
  }

  void clearCart() {
    cart.clear();
    notifyListeners();
  }

  // ---------------- SUBMIT ORDER (WITH COST & PROFIT) + THERMAL PRINT ----------------
  Future<({OrderModel? order, bool printedBill, bool printedKot, String? error})> submitOrder({
    required String orderType,
    required String paymentMethod,
    required double discount,
    required double deliveryFee,
    required String customerName,
    required String customerPhone,
    required String deliveryAddress,
    required String tableNumber,
    required String notes,
    required bool printBillNow,
    required bool printKotNow,
  }) async {
    if (_client == null || shop == null || cart.isEmpty) {
      return (order: null, printedBill: false, printedKot: false, error: 'Cart is empty');
    }

    try {
      final sb = _client!;
      OrderModel order;

      // Prefer server-verified RPC (place_pos_order) so prices/tax/cost come strictly from DB
      try {
        final rpcRes = await sb.rpc('place_pos_order', params: {
          'p_shop_id': shop!.id,
          'p_pin': activePin ?? '',
          'p_order_type': orderType,
          'p_payment_method': paymentMethod,
          'p_discount': discount,
          'p_delivery_fee': deliveryFee,
          'p_customer_name': customerName.trim(),
          'p_customer_phone': customerPhone.trim(),
          'p_delivery_address': deliveryAddress.trim(),
          'p_table_number': tableNumber.trim(),
          'p_notes': notes.trim(),
          'p_items': cart
              .map((c) => {
                    'product_id': c.product.id,
                    'variant_name': c.variantName,
                    'qty': c.qty,
                    'item_note': c.note,
                  })
              .toList(),
        });
        order = OrderModel.fromJson(Map<String, dynamic>.from(rpcRes as Map));
      } catch (_) {
        // Fallback if 012_server_verified_pos_order.sql is not yet applied
        final sub = cartSubtotal;
        final totalCost = cartTotalCost;
        final taxable = (sub - discount).clamp(0, double.infinity).toDouble();
        final taxAmt = taxable * (shop!.taxPercent / 100.0);
        final grandTotal = (taxable + taxAmt + deliveryFee).clamp(0, double.infinity).toDouble();
        final orderProfit = grandTotal - totalCost;

        final insertedOrder = await sb
            .from('orders')
            .insert({
              'shop_id': shop!.id,
              'order_type': orderType,
              'payment_method': paymentMethod,
              'status': 'preparing',
              'customer_name': customerName.trim(),
              'customer_phone': customerPhone.trim(),
              'delivery_address': deliveryAddress.trim(),
              'table_number': tableNumber.trim(),
              'notes': notes.trim(),
              'subtotal': sub,
              'discount': discount,
              'delivery_fee': deliveryFee,
              'tax_amount': taxAmt,
              'total': grandTotal,
              'total_cost': totalCost,
              'net_profit': orderProfit,
            })
            .select()
            .single();

        final orderId = insertedOrder['id'].toString();
        final itemRows = cart
            .map((c) => {
                  'shop_id': shop!.id,
                  'order_id': orderId,
                  'product_id': c.product.id,
                  'product_name': c.product.name,
                  'variant_name': c.variantName,
                  'unit_price': c.unitPrice,
                  'unit_cost': c.unitCost,
                  'qty': c.qty,
                  'line_total': c.lineTotal,
                  'cost_total': c.costTotal,
                  'profit': c.lineProfit,
                  'item_note': c.note,
                })
            .toList();

        final insertedItems = await sb.from('order_items').insert(itemRows).select();

        final fullMap = Map<String, dynamic>.from(insertedOrder);
        fullMap['order_items'] = insertedItems;
        order = OrderModel.fromJson(fullMap);
      }

      orders.insert(0, order);
      cart.clear();
      // Auto-deduct linked raw-material stock immediately
      _deductStockForOrder(order);
      notifyListeners();
      _saveLocalCache();

      bool printedBill = false;
      bool printedKot = false;
      if (printBillNow) {
        printedBill = await printer.printCustomerReceipt(shop!, order);
      }
      if (printKotNow) {
        if (printedBill) await Future<void>.delayed(const Duration(milliseconds: 500));
        printedKot = await printer.printKitchenKot(order);
      }

      return (order: order, printedBill: printedBill, printedKot: printedKot, error: null);
    } catch (e) {
      return (order: null, printedBill: false, printedKot: false, error: 'Order save failed: $e');
    }
  }

  // ---------------- AUTO STOCK DEDUCTION ----------------
  Future<void> _deductStockForOrder(OrderModel order) async {
    if (_client == null || _stockDeductedOrderIds.contains(order.id)) return;
    _stockDeductedOrderIds.add(order.id);
    final prodMap = {for (final p in allProducts) p.id: p};
    final deductions = <String, double>{};

    for (final item in order.items) {
      if (item.productId == null) continue;
      final prod = prodMap[item.productId];
      if (prod == null || prod.stockLinks.isEmpty) continue;
      for (final link in prod.stockLinks) {
        if (link.stockItemId.isEmpty || link.qty <= 0) continue;
        deductions[link.stockItemId] = (deductions[link.stockItemId] ?? 0) + (link.qty * item.qty);
      }
    }
    if (deductions.isEmpty) return;

    final orderCode = dailyOrderCode(order);
    for (final entry in deductions.entries) {
      final idx = stockItems.indexWhere((s) => s.id == entry.key);
      if (idx < 0) continue;
      final current = stockItems[idx];
      final nextQty = (current.quantity - entry.value).clamp(0.0, double.infinity).toDouble();
      final nextSold = current.totalSold + entry.value;
      stockItems[idx] = StockItemModel(
        id: current.id,
        shopId: current.shopId,
        name: current.name,
        unit: current.unit,
        quantity: nextQty,
        lowStockThreshold: current.lowStockThreshold,
        totalReceived: current.totalReceived,
        totalSold: nextSold,
      );
      _client!
          .from('stock_items')
          .update({'quantity': nextQty, 'total_sold': nextSold})
          .eq('id', current.id)
          .then((_) {}, onError: (_) {});
      _insertStockLog(
        stockItemId: current.id,
        itemName: current.name,
        unit: current.unit,
        changeType: 'sale_out',
        qty: entry.value,
        note: 'Order #$orderCode',
      );
    }
    notifyListeners();
  }

  // ---------------- WEB-ADMIN PARITY: INSTANT OPTIMISTIC CRUD ----------------
  Future<String?> updateOrderStatus(String orderId, String status) async {
    if (_client == null || shop == null) return 'Not connected';
    final idx = orders.indexWhere((o) => o.id == orderId);
    if (idx >= 0) {
      final old = orders[idx];
      orders[idx] = OrderModel(
        id: old.id,
        orderNumber: old.orderNumber,
        orderType: old.orderType,
        paymentMethod: old.paymentMethod,
        status: status,
        customerName: old.customerName,
        customerPhone: old.customerPhone,
        deliveryAddress: old.deliveryAddress,
        tableNumber: old.tableNumber,
        notes: old.notes,
        subtotal: old.subtotal,
        discount: old.discount,
        deliveryFee: old.deliveryFee,
        taxAmount: old.taxAmount,
        total: old.total,
        totalCost: old.totalCost,
        netProfit: old.netProfit,
        createdAt: old.createdAt,
        items: old.items,
      );
      notifyListeners();
    }
    try {
      await _client!.from('orders').update({'status': status}).eq('id', orderId);
      return null;
    } catch (e) {
      return 'Failed to update status: $e';
    }
  }

  Future<String?> saveCategory({
    String? id,
    required String name,
    required String colorHex,
    required int sortOrder,
    bool isActive = true,
  }) async {
    if (_client == null || shop == null) return 'Not connected';
    try {
      if (id != null && id.isNotEmpty) {
        final row = await _client!
            .from('categories')
            .update({
              'name': name.trim(),
              'color_hex': colorHex,
              'sort_order': sortOrder,
              'is_active': isActive,
            })
            .eq('id', id)
            .select()
            .single();
        final updated = CategoryModel.fromJson(Map<String, dynamic>.from(row));
        final idx = allCategories.indexWhere((c) => c.id == id);
        if (idx >= 0) allCategories[idx] = updated;
      } else {
        final row = await _client!
            .from('categories')
            .insert({
              'shop_id': shop!.id,
              'name': name.trim(),
              'color_hex': colorHex,
              'sort_order': sortOrder,
              'is_active': isActive,
            })
            .select()
            .single();
        allCategories.add(CategoryModel.fromJson(Map<String, dynamic>.from(row)));
      }
      allCategories.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      notifyListeners();
      _saveLocalCache();
      return null;
    } catch (e) {
      return 'Failed to save category: $e';
    }
  }

  Future<String?> toggleCategoryActive(CategoryModel c) async {
    if (_client == null) return 'Not connected';
    final next = !c.isActive;
    final idx = allCategories.indexWhere((x) => x.id == c.id);
    if (idx >= 0) {
      allCategories[idx] = CategoryModel(
        id: c.id,
        shopId: c.shopId,
        name: c.name,
        colorHex: c.colorHex,
        sortOrder: c.sortOrder,
        isActive: next,
      );
      notifyListeners();
    }
    try {
      await _client!.from('categories').update({'is_active': next}).eq('id', c.id);
      return null;
    } catch (e) {
      return 'Failed to update category: $e';
    }
  }

  Future<String?> deleteCategory(String id) async {
    if (_client == null) return 'Not connected';
    allCategories.removeWhere((c) => c.id == id);
    allProducts.removeWhere((p) => p.categoryId == id);
    notifyListeners();
    try {
      await _client!.from('categories').delete().eq('id', id);
      return null;
    } catch (e) {
      return 'Failed to delete category: $e';
    }
  }

  Future<String?> ensureDealsCategory() async {
    if (_client == null || shop == null) return null;
    for (final c in allCategories) {
      if (c.name.trim().toLowerCase() == 'deals') return c.id;
    }
    try {
      final inserted = await _client!
          .from('categories')
          .insert({
            'shop_id': shop!.id,
            'name': 'Deals',
            'color_hex': '#ea580c',
            'sort_order': 2,
            'is_active': true,
          })
          .select()
          .single();
      final cat = CategoryModel.fromJson(Map<String, dynamic>.from(inserted));
      allCategories.add(cat);
      notifyListeners();
      return cat.id;
    } catch (_) {
      return null;
    }
  }

  Future<String?> saveProduct({
    String? id,
    required String categoryId,
    required String name,
    required String description,
    required double price,
    required double costPrice,
    required List<ProductVariant> variants,
    List<StockLink> stockLinks = const [],
    required String imageUrl,
    required int sortOrder,
    bool isActive = true,
  }) async {
    if (_client == null || shop == null) return 'Not connected';
    try {
      final payload = {
        'shop_id': shop!.id,
        'category_id': categoryId,
        'name': name.trim(),
        'description': description.trim(),
        'price': price,
        'cost_price': costPrice,
        'variants': variants.map((v) => v.toJson()).toList(),
        'stock_links': stockLinks.map((l) => l.toJson()).toList(),
        'image_url': imageUrl.trim(),
        'sort_order': sortOrder,
        'is_active': isActive,
      };
      if (id != null && id.isNotEmpty) {
        final row = await _client!.from('products').update(payload).eq('id', id).select().single();
        final updated = ProductModel.fromJson(Map<String, dynamic>.from(row));
        final idx = allProducts.indexWhere((p) => p.id == id);
        if (idx >= 0) allProducts[idx] = updated;
      } else {
        final row = await _client!.from('products').insert(payload).select().single();
        allProducts.add(ProductModel.fromJson(Map<String, dynamic>.from(row)));
      }
      allProducts.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      notifyListeners();
      _saveLocalCache();
      return null;
    } catch (e) {
      return 'Failed to save product: $e';
    }
  }

  Future<String?> toggleProductActive(ProductModel p) async {
    if (_client == null) return 'Not connected';
    final next = !p.isActive;
    final idx = allProducts.indexWhere((x) => x.id == p.id);
    if (idx >= 0) {
      allProducts[idx] = ProductModel(
        id: p.id,
        shopId: p.shopId,
        categoryId: p.categoryId,
        name: p.name,
        description: p.description,
        price: p.price,
        costPrice: p.costPrice,
        variants: p.variants,
        stockLinks: p.stockLinks,
        imageUrl: p.imageUrl,
        sortOrder: p.sortOrder,
        isActive: next,
      );
      notifyListeners();
    }
    try {
      await _client!.from('products').update({'is_active': next}).eq('id', p.id);
      return null;
    } catch (e) {
      return 'Failed to update product: $e';
    }
  }

  Future<String?> deleteProduct(String id) async {
    if (_client == null) return 'Not connected';
    allProducts.removeWhere((p) => p.id == id);
    notifyListeners();
    try {
      await _client!.from('products').delete().eq('id', id);
      return null;
    } catch (e) {
      return 'Failed to delete product: $e';
    }
  }

  Future<String?> updateShopSettings({
    required String name,
    required String phone,
    required String address,
    required String currency,
    required String footerText,
    required int paperWidth,
    required double taxPercent,
    required String posPin,
    required bool pinLockEnabled,
    bool? orderVerifyEnabled,
  }) async {
    if (_client == null || shop == null) return 'Not connected';
    final cleanPin = posPin.replaceAll(RegExp(r'\D'), '');
    if (cleanPin.length < 4 || cleanPin.length > 6) {
      return 'PIN must be 4 to 6 digits';
    }
    try {
      await _client!.from('shops').update({
        'name': name.trim().isEmpty ? 'MY PIZZA SHOP' : name.trim(),
        'phone': phone.trim(),
        'address': address.trim(),
        'currency': currency.trim().isEmpty ? 'Rs.' : currency.trim(),
        'footer_text': footerText.trim(),
        'paper_width': paperWidth == 80 ? 80 : 58,
        'tax_percent': taxPercent,
        'pos_pin': cleanPin,
        'pin_lock_enabled': pinLockEnabled,
        if (orderVerifyEnabled != null) 'order_verify_enabled': orderVerifyEnabled,
      }).eq('id', shop!.id);

      // If PIN changed, swap the active SupabaseClient header to the new PIN
      if (cleanPin != activePin) {
        await _detachRealtime();
        await _client?.dispose();
        _client = _buildPinClient(cleanPin);
        activePin = cleanPin;
      }
      await refreshAll();
      return null;
    } catch (e) {
      return 'Failed to update shop settings: $e';
    }
  }

  // ---------------- SOLEWHAT AI WHATSAPP AUTOMATION & ORDER VERIFY ----------------
  String formatWhatsappPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0') && digits.length >= 10) {
      return '92${digits.substring(1)}';
    }
    return digits;
  }

  Future<String?> sendWhatsAppMessage({
    required String to,
    required String text,
    String? overrideSessionId,
    String? overrideApiKey,
  }) async {
    final sid = (overrideSessionId ?? shop?.waSessionId ?? '').trim();
    final apiKey = (overrideApiKey ?? shop?.waApiKey ?? '').trim();
    if (sid.isEmpty || apiKey.isEmpty) {
      return 'Solewhat Session ID and API Key are required.';
    }
    final phone = formatWhatsappPhone(to);
    if (phone.length < 10) {
      return 'Valid customer WhatsApp number is required.';
    }
    try {
      final uri = Uri.parse('https://wa.solewhat.store/api/messages/$sid/send');
      final res = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'x-api-key': apiKey,
        },
        body: jsonEncode({'to': phone, 'text': text}),
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return null;
      }
      return 'WhatsApp API error (${res.statusCode}): ${res.body}';
    } catch (e) {
      return 'WhatsApp send failed: $e';
    }
  }

  Future<String?> saveSolewhatSettings({
    required bool waEnabled,
    required String sessionId,
    required String apiKey,
    required String googleReviewLink,
  }) async {
    if (_client == null || shop == null) return 'Not connected';
    try {
      await _client!.from('shops').update({
        'wa_enabled': waEnabled,
        'wa_session_id': sessionId.trim(),
        'wa_api_key': apiKey.trim(),
        'google_review_link': googleReviewLink.trim(),
      }).eq('id', shop!.id);
      await refreshAll();
      return null;
    } catch (e) {
      return 'Failed to save WhatsApp settings: $e';
    }
  }

  Future<String?> sendOrderConfirmationWhatsApp(OrderModel order, {bool force = false}) async {
    if (shop == null || !shop!.waEnabled) return null;
    if (order.customerPhone.trim().isEmpty) return null;
    if (!force && _waSentOrderIds.contains(order.id)) return null;
    _waSentOrderIds.add(order.id);
    final cust = order.customerName.trim().isEmpty ? 'Customer' : order.customerName.trim();
    final code = dailyOrderCode(order);
    final totalStr = NumberFormat('#,##0').format(order.total.round());
    final review = shop!.googleReviewLink.trim();
    final reviewLine = review.isNotEmpty
        ? '\n\nHow was your food? Share your review here: $review'
        : '';
    final msg =
        'Salam $cust! 🎉 Your order #$code is confirmed. Total: ${shop!.currency} $totalStr.$reviewLine';
    return sendWhatsAppMessage(to: order.customerPhone, text: msg);
  }

  Future<String?> verifyAndConfirmOrder(OrderModel order) async {
    final err = await updateOrderStatus(order.id, 'preparing');
    if (err != null) return err;
    _deductStockForOrder(order);
    if (shop?.waEnabled == true && order.customerPhone.trim().isNotEmpty) {
      await sendOrderConfirmationWhatsApp(order);
    }
    return null;
  }

  Future<String?> rejectOrder(OrderModel order) async {
    return updateOrderStatus(order.id, 'cancelled');
  }

  Future<void> _insertStockLog({
    required String stockItemId,
    required String itemName,
    required String unit,
    required String changeType,
    required double qty,
    required String note,
  }) async {
    if (_client == null || shop == null || qty <= 0) return;
    final log = StockLogModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      shopId: shop!.id,
      stockItemId: stockItemId,
      itemName: itemName,
      unit: unit,
      changeType: changeType,
      qty: qty,
      note: note,
      createdAt: DateTime.now(),
    );
    stockLogs.insert(0, log);
    try {
      await _client!.from('stock_logs').insert({
        'shop_id': shop!.id,
        'stock_item_id': stockItemId,
        'item_name': itemName,
        'unit': unit,
        'change_type': changeType,
        'qty': qty,
        'note': note,
      });
    } catch (_) {}
  }

  // ---------------- STOCK, EMPLOYEES, ATTENDANCE & SALARY (NO DEMO DATA) ----------------
  Future<String?> saveStockItem({
    String? id,
    required String name,
    required String unit,
    required double quantity,
    required double lowStockThreshold,
  }) async {
    if (_client == null || shop == null) return 'Not connected';
    try {
      final cleanUnit = unit.trim().isEmpty ? 'pcs' : unit.trim();
      final payload = {
        'shop_id': shop!.id,
        'name': name.trim(),
        'unit': cleanUnit,
        'quantity': quantity,
        'low_stock_threshold': lowStockThreshold,
      };
      if (id != null && id.isNotEmpty) {
        final row = await _client!.from('stock_items').update(payload).eq('id', id).select().single();
        final updated = StockItemModel.fromJson(Map<String, dynamic>.from(row));
        final idx = stockItems.indexWhere((s) => s.id == id);
        if (idx >= 0) stockItems[idx] = updated;
      } else {
        payload['total_received'] = quantity;
        payload['total_sold'] = 0;
        final row = await _client!.from('stock_items').insert(payload).select().single();
        final created = StockItemModel.fromJson(Map<String, dynamic>.from(row));
        stockItems.add(created);
        stockItems.sort((a, b) => a.name.compareTo(b.name));
        if (quantity > 0) {
          _insertStockLog(
            stockItemId: created.id,
            itemName: created.name,
            unit: created.unit,
            changeType: 'stock_in',
            qty: quantity,
            note: 'Initial Stock Received',
          );
        }
      }
      notifyListeners();
      return null;
    } catch (e) {
      return 'Failed to save stock item: $e';
    }
  }

  Future<String?> addStockQuantity(StockItemModel item, double delta, {String note = 'New Stock / Box Received'}) async {
    if (_client == null) return 'Not connected';
    final next = (item.quantity + delta).clamp(0, double.infinity).toDouble();
    final nextReceived = delta > 0 ? item.totalReceived + delta : item.totalReceived;
    final idx = stockItems.indexWhere((s) => s.id == item.id);
    if (idx >= 0) {
      stockItems[idx] = StockItemModel(
        id: item.id,
        shopId: item.shopId,
        name: item.name,
        unit: item.unit,
        quantity: next,
        lowStockThreshold: item.lowStockThreshold,
        totalReceived: nextReceived,
        totalSold: item.totalSold,
      );
      notifyListeners();
    }
    try {
      await _client!
          .from('stock_items')
          .update({'quantity': next, 'total_received': nextReceived})
          .eq('id', item.id);
      if (delta > 0) {
        await _insertStockLog(
          stockItemId: item.id,
          itemName: item.name,
          unit: item.unit,
          changeType: 'stock_in',
          qty: delta,
          note: note,
        );
        notifyListeners();
      }
      return null;
    } catch (e) {
      return 'Failed to update stock: $e';
    }
  }

  Future<String?> deleteStockItem(String id) async {
    if (_client == null) return 'Not connected';
    try {
      await _client!.from('stock_items').delete().eq('id', id);
      await refreshAll();
      return null;
    } catch (e) {
      return 'Failed to delete stock item: $e';
    }
  }

  Future<String?> saveEmployee({
    String? id,
    required String name,
    required String role,
    required double monthlySalary,
  }) async {
    if (_client == null || shop == null) return 'Not connected';
    try {
      final payload = {
        'shop_id': shop!.id,
        'name': name.trim(),
        'role': role.trim().isEmpty ? 'Staff' : role.trim(),
        'monthly_salary': monthlySalary,
        'is_active': true,
      };
      if (id != null && id.isNotEmpty) {
        await _client!.from('employees').update(payload).eq('id', id);
      } else {
        await _client!.from('employees').insert(payload);
      }
      await refreshAll();
      return null;
    } catch (e) {
      return 'Failed to save employee: $e';
    }
  }

  Future<String?> deleteEmployee(String id) async {
    if (_client == null) return 'Not connected';
    try {
      await _client!.from('employees').delete().eq('id', id);
      await refreshAll();
      return null;
    } catch (e) {
      return 'Failed to delete employee: $e';
    }
  }

  Future<String?> uploadProductImage(Uint8List bytes, String fileName) async {
    if (_client == null || shop == null) return null;
    try {
      final cleanName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final path = '${shop!.id}/${DateTime.now().millisecondsSinceEpoch}_$cleanName';
      await _client!.storage.from('product-images').uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'),
          );
      return _client!.storage.from('product-images').getPublicUrl(path);
    } catch (_) {
      return null;
    }
  }

  Future<String?> markAttendance({
    required String employeeId,
    required String attDate,
    required String status,
    required String checkIn,
    required String checkOut,
  }) async {
    if (_client == null || shop == null) return 'Not connected';
    // Enforce immutability: once check-out or absent is saved, attendance cannot be changed
    for (final a in attendanceLogs) {
      if (a.employeeId == employeeId && a.attDate == attDate) {
        if (a.status == 'absent' || a.checkOut.trim().isNotEmpty) {
          return 'Attendance is already saved & locked for this day.';
        }
      }
    }
    try {
      await _client!.from('attendance_logs').upsert({
        'shop_id': shop!.id,
        'employee_id': employeeId,
        'att_date': attDate,
        'status': status,
        'check_in': checkIn.trim(),
        'check_out': checkOut.trim(),
      }, onConflict: 'employee_id,att_date');
      await refreshAll();
      return null;
    } catch (e) {
      return 'Failed to mark attendance: $e';
    }
  }

  Future<String?> paySalary({
    required String employeeId,
    required String salaryMonth,
    required double amount,
  }) async {
    if (_client == null || shop == null) return 'Not connected';
    try {
      await _client!.from('salary_payments').upsert({
        'shop_id': shop!.id,
        'employee_id': employeeId,
        'salary_month': salaryMonth,
        'amount': amount,
        'status': 'paid',
        'paid_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'employee_id,salary_month');
      await refreshAll();
      return null;
    } catch (e) {
      return 'Failed to record salary: $e';
    }
  }
}
