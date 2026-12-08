import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/pos_models.dart';

class PrinterService extends ChangeNotifier {
  static const _kSavedMac = 'bt_printer_mac';
  static const _kSavedName = 'bt_printer_name';
  static const _kAutoPrint = 'bt_auto_print';
  static const _kPrintKot = 'bt_print_kot';
  static const _kPaperMm = 'bt_paper_mm';

  List<BluetoothInfo> pairedDevices = [];
  String? connectedMac;
  String? connectedName;
  bool isConnected = false;
  bool isBusy = false;
  bool autoPrintBill = true;
  bool alsoPrintKot = true;
  int paperWidthMm = 58;
  String? lastError;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    autoPrintBill = prefs.getBool(_kAutoPrint) ?? true;
    alsoPrintKot = prefs.getBool(_kPrintKot) ?? true;
    paperWidthMm = prefs.getInt(_kPaperMm) ?? 58;
    connectedMac = prefs.getString(_kSavedMac);
    connectedName = prefs.getString(_kSavedName);
    notifyListeners();

    await checkConnection();
    if (!isConnected && connectedMac != null && connectedMac!.isNotEmpty) {
      await connect(connectedMac!, connectedName ?? 'Thermal Printer', silent: true);
    }
  }

  Future<bool> requestPermissions() async {
    final statuses = await [
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
      Permission.locationWhenInUse,
    ].request();
    final connectOk = statuses[Permission.bluetoothConnect]?.isGranted ?? true;
    final scanOk = statuses[Permission.bluetoothScan]?.isGranted ?? true;
    return connectOk && scanOk;
  }

  Future<void> checkConnection() async {
    try {
      isConnected = await PrintBluetoothThermal.connectionStatus;
    } catch (_) {
      isConnected = false;
    }
    notifyListeners();
  }

  Future<void> scanPairedDevices() async {
    isBusy = true;
    lastError = null;
    notifyListeners();
    try {
      await requestPermissions();
      final btOn = await PrintBluetoothThermal.bluetoothEnabled;
      if (!btOn) {
        lastError = 'Bluetooth is turned OFF. Please enable Bluetooth in Android settings.';
        pairedDevices = [];
      } else {
        pairedDevices = await PrintBluetoothThermal.pairedBluetooths;
      }
    } catch (e) {
      lastError = 'Bluetooth scan error: $e';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> connect(String mac, String name, {bool silent = false}) async {
    if (!silent) {
      isBusy = true;
      lastError = null;
      notifyListeners();
    }
    try {
      await requestPermissions();
      final ok = await PrintBluetoothThermal.connect(macPrinterAddress: mac);
      isConnected = ok;
      if (ok) {
        connectedMac = mac;
        connectedName = name;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kSavedMac, mac);
        await prefs.setString(_kSavedName, name);
      } else if (!silent) {
        lastError = 'Could not connect to $name. Make sure printer power is ON.';
      }
      return ok;
    } catch (e) {
      isConnected = false;
      if (!silent) lastError = 'Connection failed: $e';
      return false;
    } finally {
      if (!silent) isBusy = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (_) {}
    isConnected = false;
    notifyListeners();
  }

  Future<void> updatePrefs({bool? autoBill, bool? kot, int? paperMm}) async {
    final prefs = await SharedPreferences.getInstance();
    if (autoBill != null) {
      autoPrintBill = autoBill;
      await prefs.setBool(_kAutoPrint, autoBill);
    }
    if (kot != null) {
      alsoPrintKot = kot;
      await prefs.setBool(_kPrintKot, kot);
    }
    if (paperMm != null) {
      paperWidthMm = paperMm == 80 ? 80 : 58;
      await prefs.setInt(_kPaperMm, paperWidthMm);
    }
    notifyListeners();
  }

  String _cleanAscii(String text) {
    return text.replaceAll(RegExp(r'[^\x20-\x7E]'), ' ').trim();
  }

  String _fmtMoney(String currency, double amount) {
    final f = NumberFormat('#,##0');
    return '${_cleanAscii(currency)} ${f.format(amount.round())}';
  }

  Future<bool> _ensureConnected() async {
    await checkConnection();
    if (isConnected) return true;
    if (connectedMac != null && connectedMac!.isNotEmpty) {
      return connect(connectedMac!, connectedName ?? 'Printer', silent: true);
    }
    lastError = 'No Bluetooth thermal printer connected.';
    notifyListeners();
    return false;
  }

  Future<bool> printTestSlip(ShopModel? shop) async {
    if (!await _ensureConnected()) return false;
    final profile = await CapabilityProfile.load();
    final paper = paperWidthMm == 80 ? PaperSize.mm80 : PaperSize.mm58;
    final gen = Generator(paper, profile);
    final bytes = <int>[];

    bytes.addAll(gen.reset());
    bytes.addAll(gen.text(
      _cleanAscii(shop?.name ?? 'PIZZA POS'),
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      ),
    ));
    bytes.addAll(gen.text(
      'BLUETOOTH PRINTER TEST OK!',
      styles: const PosStyles(align: PosAlign.center, bold: true),
    ));
    bytes.addAll(gen.hr());
    bytes.addAll(gen.text(
      'Paper: ${paperWidthMm}mm  |  ${DateFormat('dd MMM yyyy hh:mm a').format(DateTime.now())}',
      styles: const PosStyles(align: PosAlign.center),
    ));
    bytes.addAll(gen.hr());
    bytes.addAll(gen.text(
      'Ready to print live orders!',
      styles: const PosStyles(align: PosAlign.center),
    ));
    bytes.addAll(gen.feed(3));
    bytes.addAll(gen.cut());

    return PrintBluetoothThermal.writeBytes(bytes);
  }

  /// Customer Receipt ESC/POS Slip
  Future<bool> printCustomerReceipt(ShopModel shop, OrderModel order) async {
    if (!await _ensureConnected()) return false;
    final profile = await CapabilityProfile.load();
    final paper = paperWidthMm == 80 ? PaperSize.mm80 : PaperSize.mm58;
    final gen = Generator(paper, profile);
    final bytes = <int>[];

    bytes.addAll(gen.reset());
    bytes.addAll(gen.text(
      _cleanAscii(shop.name).toUpperCase(),
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      ),
    ));
    if (shop.address.isNotEmpty) {
      bytes.addAll(gen.text(_cleanAscii(shop.address), styles: const PosStyles(align: PosAlign.center)));
    }
    if (shop.phone.isNotEmpty) {
      bytes.addAll(gen.text('Tel: ${_cleanAscii(shop.phone)}', styles: const PosStyles(align: PosAlign.center)));
    }
    bytes.addAll(gen.hr(ch: '='));

    bytes.addAll(gen.row([
      PosColumn(
        text: 'ORDER #${order.orderNumber}',
        width: 7,
        styles: const PosStyles(bold: true, height: PosTextSize.size2),
      ),
      PosColumn(
        text: order.orderType.replaceAll('_', ' ').toUpperCase(),
        width: 5,
        styles: const PosStyles(align: PosAlign.right, bold: true),
      ),
    ]));
    bytes.addAll(gen.text(
      '${DateFormat('dd/MM/yyyy hh:mm a').format(order.createdAt)}  |  ${order.paymentMethod.toUpperCase()}',
    ));

    if (order.tableNumber.isNotEmpty) {
      bytes.addAll(gen.text('Table: ${_cleanAscii(order.tableNumber)}', styles: const PosStyles(bold: true)));
    }
    if (order.customerName.isNotEmpty) {
      bytes.addAll(gen.text('Cust: ${_cleanAscii(order.customerName)}'));
    }
    if (order.customerPhone.isNotEmpty) {
      bytes.addAll(gen.text('Phone: ${_cleanAscii(order.customerPhone)}'));
    }
    if (order.deliveryAddress.isNotEmpty) {
      bytes.addAll(gen.text('Addr: ${_cleanAscii(order.deliveryAddress)}'));
    }

    bytes.addAll(gen.hr());
    bytes.addAll(gen.row([
      PosColumn(text: 'ITEM', width: 7, styles: const PosStyles(bold: true)),
      PosColumn(text: 'QTY', width: 2, styles: const PosStyles(align: PosAlign.center, bold: true)),
      PosColumn(text: 'AMT', width: 3, styles: const PosStyles(align: PosAlign.right, bold: true)),
    ]));
    bytes.addAll(gen.hr());

    for (final it in order.items) {
      final label = it.variantName.isNotEmpty
          ? '${_cleanAscii(it.productName)} (${_cleanAscii(it.variantName)})'
          : _cleanAscii(it.productName);
      bytes.addAll(gen.row([
        PosColumn(text: label, width: 7),
        PosColumn(text: '${it.qty}', width: 2, styles: const PosStyles(align: PosAlign.center)),
        PosColumn(
          text: NumberFormat('#,##0').format(it.lineTotal.round()),
          width: 3,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]));
      if (it.itemNote.isNotEmpty) {
        bytes.addAll(gen.text('  * ${_cleanAscii(it.itemNote)}'));
      }
    }

    bytes.addAll(gen.hr());
    bytes.addAll(gen.row([
      PosColumn(text: 'Subtotal', width: 6),
      PosColumn(
        text: _fmtMoney(shop.currency, order.subtotal),
        width: 6,
        styles: const PosStyles(align: PosAlign.right),
      ),
    ]));
    if (order.discount > 0) {
      bytes.addAll(gen.row([
        PosColumn(text: 'Discount', width: 6),
        PosColumn(
          text: '-${_fmtMoney(shop.currency, order.discount)}',
          width: 6,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]));
    }
    if (order.deliveryFee > 0) {
      bytes.addAll(gen.row([
        PosColumn(text: 'Delivery', width: 6),
        PosColumn(
          text: _fmtMoney(shop.currency, order.deliveryFee),
          width: 6,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]));
    }
    if (order.taxAmount > 0) {
      bytes.addAll(gen.row([
        PosColumn(text: 'Tax', width: 6),
        PosColumn(
          text: _fmtMoney(shop.currency, order.taxAmount),
          width: 6,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]));
    }

    bytes.addAll(gen.hr(ch: '='));
    bytes.addAll(gen.row([
      PosColumn(
        text: 'TOTAL',
        width: 5,
        styles: const PosStyles(bold: true, height: PosTextSize.size2),
      ),
      PosColumn(
        text: _fmtMoney(shop.currency, order.total),
        width: 7,
        styles: const PosStyles(align: PosAlign.right, bold: true, height: PosTextSize.size2),
      ),
    ]));
    bytes.addAll(gen.hr());

    if (shop.footerText.isNotEmpty) {
      bytes.addAll(gen.text(
        _cleanAscii(shop.footerText),
        styles: const PosStyles(align: PosAlign.center, bold: true),
      ));
    }
    bytes.addAll(gen.feed(3));
    bytes.addAll(gen.cut());

    return PrintBluetoothThermal.writeBytes(bytes);
  }

  /// Kitchen Order Ticket (KOT) ESC/POS Slip — Bold, No Prices, Chef Friendly
  Future<bool> printKitchenKot(OrderModel order) async {
    if (!await _ensureConnected()) return false;
    final profile = await CapabilityProfile.load();
    final paper = paperWidthMm == 80 ? PaperSize.mm80 : PaperSize.mm58;
    final gen = Generator(paper, profile);
    final bytes = <int>[];

    bytes.addAll(gen.reset());
    bytes.addAll(gen.text(
      '*** KITCHEN KOT ***',
      styles: const PosStyles(align: PosAlign.center, bold: true),
    ));
    bytes.addAll(gen.text(
      '#${order.orderNumber}  ${order.orderType.replaceAll('_', ' ').toUpperCase()}',
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      ),
    ));
    bytes.addAll(gen.text(
      DateFormat('hh:mm a  dd/MM').format(order.createdAt),
      styles: const PosStyles(align: PosAlign.center),
    ));
    if (order.tableNumber.isNotEmpty) {
      bytes.addAll(gen.text(
        'TABLE: ${_cleanAscii(order.tableNumber)}',
        styles: const PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size2),
      ));
    }
    bytes.addAll(gen.hr(ch: '='));

    for (final it in order.items) {
      final line = it.variantName.isNotEmpty
          ? '${it.qty}x ${_cleanAscii(it.productName)} (${_cleanAscii(it.variantName)})'
          : '${it.qty}x ${_cleanAscii(it.productName)}';
      bytes.addAll(gen.text(
        line,
        styles: const PosStyles(bold: true, height: PosTextSize.size2),
      ));
      if (it.itemNote.isNotEmpty) {
        bytes.addAll(gen.text(
          '   NOTE: ${_cleanAscii(it.itemNote)}',
          styles: const PosStyles(bold: true),
        ));
      }
    }

    if (order.notes.isNotEmpty) {
      bytes.addAll(gen.hr());
      bytes.addAll(gen.text('ORDER NOTE: ${_cleanAscii(order.notes)}', styles: const PosStyles(bold: true)));
    }

    bytes.addAll(gen.hr(ch: '='));
    bytes.addAll(gen.feed(3));
    bytes.addAll(gen.cut());

    return PrintBluetoothThermal.writeBytes(bytes);
  }

  /// Cash Drawer & Profit Day Closing Z-Report ESC/POS Slip
  Future<bool> printCashZReport({
    required ShopModel shop,
    required double openingCash,
    required double cashSales,
    required double onlineSales,
    required double totalCost,
    required double cashIn,
    required double cashOut,
    required double expectedCash,
    double? countedCash,
  }) async {
    if (!await _ensureConnected()) return false;
    final profile = await CapabilityProfile.load();
    final paper = paperWidthMm == 80 ? PaperSize.mm80 : PaperSize.mm58;
    final gen = Generator(paper, profile);
    final bytes = <int>[];

    final totalSales = cashSales + onlineSales;
    final grossProfit = totalSales - totalCost;
    final netProfit = grossProfit - cashOut;

    bytes.addAll(gen.reset());
    bytes.addAll(gen.text(
      _cleanAscii(shop.name).toUpperCase(),
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      ),
    ));
    bytes.addAll(gen.text(
      'DAY CLOSING & PROFIT Z-REPORT',
      styles: const PosStyles(align: PosAlign.center, bold: true),
    ));
    bytes.addAll(gen.text(
      DateFormat('dd/MM/yyyy hh:mm a').format(DateTime.now()),
      styles: const PosStyles(align: PosAlign.center),
    ));
    bytes.addAll(gen.hr(ch: '='));

    void line(String lbl, double amt, {bool bold = false}) {
      bytes.addAll(gen.row([
        PosColumn(text: lbl, width: 6, styles: PosStyles(bold: bold)),
        PosColumn(
          text: _fmtMoney(shop.currency, amt),
          width: 6,
          styles: PosStyles(align: PosAlign.right, bold: bold),
        ),
      ]));
    }

    line('Cash Sales', cashSales);
    line('Online/Card', onlineSales);
    line('TOTAL SALE', totalSales, bold: true);
    bytes.addAll(gen.hr());
    line('Product Cost', totalCost);
    line('Gross Profit', grossProfit, bold: true);
    line('Expenses (-)', cashOut);
    line('NET PROFIT', netProfit, bold: true);
    bytes.addAll(gen.hr(ch: '='));
    line('Opening Cash', openingCash);
    line('Cash In (+)', cashIn);
    line('EXPECTED CASH', expectedCash, bold: true);
    if (countedCash != null) {
      line('COUNTED CASH', countedCash, bold: true);
      line('DIFFERENCE', countedCash - expectedCash, bold: true);
    }
    bytes.addAll(gen.hr(ch: '='));
    bytes.addAll(gen.feed(3));
    bytes.addAll(gen.cut());

    return PrintBluetoothThermal.writeBytes(bytes);
  }
}
