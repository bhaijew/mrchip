class ShopModel {
  final String id;
  final String name;
  final String phone;
  final String address;
  final String currency;
  final String footerText;
  final int paperWidth;
  final double taxPercent;
  final String posPin;
  final bool pinLockEnabled;
  final bool orderVerifyEnabled;
  final bool waEnabled;
  final String waSessionId;
  final String waApiKey;
  final String googleReviewLink;

  const ShopModel({
    required this.id,
    required this.name,
    required this.phone,
    required this.address,
    required this.currency,
    required this.footerText,
    required this.paperWidth,
    required this.taxPercent,
    required this.posPin,
    required this.pinLockEnabled,
    this.orderVerifyEnabled = false,
    this.waEnabled = false,
    this.waSessionId = '',
    this.waApiKey = '',
    this.googleReviewLink = '',
  });

  factory ShopModel.fromJson(Map<String, dynamic> j) => ShopModel(
        id: j['id'].toString(),
        name: (j['name'] ?? 'PIZZA POS').toString(),
        phone: (j['phone'] ?? '').toString(),
        address: (j['address'] ?? '').toString(),
        currency: (j['currency'] ?? 'Rs.').toString(),
        footerText: (j['footer_text'] ?? 'Thank you for ordering!').toString(),
        paperWidth: (j['paper_width'] is int && j['paper_width'] == 80) ? 80 : 58,
        taxPercent: double.tryParse('${j['tax_percent'] ?? 0}') ?? 0,
        posPin: (j['pos_pin'] ?? '1234').toString(),
        pinLockEnabled: j['pin_lock_enabled'] != false,
        orderVerifyEnabled: j['order_verify_enabled'] == true,
        waEnabled: j['wa_enabled'] == true,
        waSessionId: (j['wa_session_id'] ?? '').toString(),
        waApiKey: (j['wa_api_key'] ?? '').toString(),
        googleReviewLink: (j['google_review_link'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'address': address,
        'currency': currency,
        'footer_text': footerText,
        'paper_width': paperWidth,
        'tax_percent': taxPercent,
        'pos_pin': posPin,
        'pin_lock_enabled': pinLockEnabled,
        'order_verify_enabled': orderVerifyEnabled,
        'wa_enabled': waEnabled,
        'wa_session_id': waSessionId,
        'wa_api_key': waApiKey,
        'google_review_link': googleReviewLink,
      };
}

class CategoryModel {
  final String id;
  final String shopId;
  final String name;
  final String colorHex;
  final int sortOrder;
  final bool isActive;

  const CategoryModel({
    required this.id,
    required this.shopId,
    required this.name,
    required this.colorHex,
    required this.sortOrder,
    required this.isActive,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> j) => CategoryModel(
        id: j['id'].toString(),
        shopId: j['shop_id'].toString(),
        name: (j['name'] ?? '').toString(),
        colorHex: (j['color_hex'] ?? '#dc2626').toString(),
        sortOrder: int.tryParse('${j['sort_order'] ?? 0}') ?? 0,
        isActive: j['is_active'] != false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'name': name,
        'color_hex': colorHex,
        'sort_order': sortOrder,
        'is_active': isActive,
      };
}

class ProductVariant {
  final String name;
  final double price;
  final double costPrice;

  const ProductVariant({
    required this.name,
    required this.price,
    this.costPrice = 0,
  });

  factory ProductVariant.fromJson(Map<String, dynamic> j) => ProductVariant(
        name: (j['name'] ?? '').toString(),
        price: double.tryParse('${j['price'] ?? 0}') ?? 0,
        costPrice: double.tryParse('${j['cost_price'] ?? 0}') ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'price': price,
        'cost_price': costPrice,
      };
}

class StockLink {
  final String stockItemId;
  final double qty;

  const StockLink({required this.stockItemId, required this.qty});

  factory StockLink.fromJson(Map<String, dynamic> j) => StockLink(
        stockItemId: (j['stock_item_id'] ?? '').toString(),
        qty: double.tryParse('${j['qty'] ?? 1}') ?? 1,
      );

  Map<String, dynamic> toJson() => {
        'stock_item_id': stockItemId,
        'qty': qty,
      };
}

class ProductModel {
  final String id;
  final String shopId;
  final String categoryId;
  final String name;
  final String description;
  final double price;
  final double costPrice;
  final List<ProductVariant> variants;
  final List<StockLink> stockLinks;
  final String imageUrl;
  final int sortOrder;
  final bool isActive;

  const ProductModel({
    required this.id,
    required this.shopId,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.price,
    required this.costPrice,
    required this.variants,
    this.stockLinks = const [],
    this.imageUrl = '',
    required this.sortOrder,
    required this.isActive,
  });

  factory ProductModel.fromJson(Map<String, dynamic> j) {
    final rawVars = j['variants'];
    final vars = <ProductVariant>[];
    if (rawVars is List) {
      for (final item in rawVars) {
        if (item is Map<String, dynamic>) {
          vars.add(ProductVariant.fromJson(item));
        } else if (item is Map) {
          vars.add(ProductVariant.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    final rawLinks = j['stock_links'];
    final links = <StockLink>[];
    if (rawLinks is List) {
      for (final item in rawLinks) {
        if (item is Map<String, dynamic>) {
          links.add(StockLink.fromJson(item));
        } else if (item is Map) {
          links.add(StockLink.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return ProductModel(
      id: j['id'].toString(),
      shopId: j['shop_id'].toString(),
      categoryId: j['category_id'].toString(),
      name: (j['name'] ?? '').toString(),
      description: (j['description'] ?? '').toString(),
      price: double.tryParse('${j['price'] ?? 0}') ?? 0,
      costPrice: double.tryParse('${j['cost_price'] ?? 0}') ?? 0,
      variants: vars,
      stockLinks: links,
      imageUrl: (j['image_url'] ?? '').toString(),
      sortOrder: int.tryParse('${j['sort_order'] ?? 0}') ?? 0,
      isActive: j['is_active'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'category_id': categoryId,
        'name': name,
        'description': description,
        'price': price,
        'cost_price': costPrice,
        'variants': variants.map((v) => v.toJson()).toList(),
        'stock_links': stockLinks.map((l) => l.toJson()).toList(),
        'image_url': imageUrl,
        'sort_order': sortOrder,
        'is_active': isActive,
      };
}

class CartItem {
  final ProductModel product;
  final String variantName;
  final double unitPrice;
  final double unitCost;
  int qty;
  String note;

  CartItem({
    required this.product,
    required this.variantName,
    required this.unitPrice,
    required this.unitCost,
    this.qty = 1,
    this.note = '',
  });

  String get key => '${product.id}__${variantName}__${note.trim()}';
  double get lineTotal => unitPrice * qty;
  double get costTotal => unitCost * qty;
  double get lineProfit => lineTotal - costTotal;
}

class OrderItemModel {
  final String id;
  final String? productId;
  final String productName;
  final String variantName;
  final double unitPrice;
  final double unitCost;
  final int qty;
  final double lineTotal;
  final double costTotal;
  final double profit;
  final String itemNote;

  const OrderItemModel({
    required this.id,
    this.productId,
    required this.productName,
    required this.variantName,
    required this.unitPrice,
    required this.unitCost,
    required this.qty,
    required this.lineTotal,
    required this.costTotal,
    required this.profit,
    required this.itemNote,
  });

  factory OrderItemModel.fromJson(Map<String, dynamic> j) => OrderItemModel(
        id: (j['id'] ?? '').toString(),
        productId: j['product_id']?.toString(),
        productName: (j['product_name'] ?? '').toString(),
        variantName: (j['variant_name'] ?? '').toString(),
        unitPrice: double.tryParse('${j['unit_price'] ?? 0}') ?? 0,
        unitCost: double.tryParse('${j['unit_cost'] ?? 0}') ?? 0,
        qty: int.tryParse('${j['qty'] ?? 1}') ?? 1,
        lineTotal: double.tryParse('${j['line_total'] ?? 0}') ?? 0,
        costTotal: double.tryParse('${j['cost_total'] ?? 0}') ?? 0,
        profit: double.tryParse('${j['profit'] ?? 0}') ?? 0,
        itemNote: (j['item_note'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'product_id': productId,
        'product_name': productName,
        'variant_name': variantName,
        'unit_price': unitPrice,
        'unit_cost': unitCost,
        'qty': qty,
        'line_total': lineTotal,
        'cost_total': costTotal,
        'profit': profit,
        'item_note': itemNote,
      };
}

class OrderModel {
  final String id;
  final int orderNumber;
  final String orderType;
  final String paymentMethod;
  final String status;
  final String customerName;
  final String customerPhone;
  final String deliveryAddress;
  final String tableNumber;
  final String notes;
  final double subtotal;
  final double discount;
  final double deliveryFee;
  final double taxAmount;
  final double total;
  final double totalCost;
  final double netProfit;
  final DateTime createdAt;
  final List<OrderItemModel> items;

  const OrderModel({
    required this.id,
    required this.orderNumber,
    required this.orderType,
    required this.paymentMethod,
    required this.status,
    required this.customerName,
    required this.customerPhone,
    required this.deliveryAddress,
    required this.tableNumber,
    required this.notes,
    required this.subtotal,
    required this.discount,
    required this.deliveryFee,
    required this.taxAmount,
    required this.total,
    required this.totalCost,
    required this.netProfit,
    required this.createdAt,
    required this.items,
  });

  factory OrderModel.fromJson(Map<String, dynamic> j) {
    final rawItems = j['order_items'];
    final parsedItems = <OrderItemModel>[];
    if (rawItems is List) {
      for (final x in rawItems) {
        if (x is Map) {
          parsedItems.add(OrderItemModel.fromJson(Map<String, dynamic>.from(x)));
        }
      }
    }
    return OrderModel(
      id: j['id'].toString(),
      orderNumber: int.tryParse('${j['order_number'] ?? 0}') ?? 0,
      orderType: (j['order_type'] ?? 'takeaway').toString(),
      paymentMethod: (j['payment_method'] ?? 'cash').toString(),
      status: (j['status'] ?? 'preparing').toString(),
      customerName: (j['customer_name'] ?? '').toString(),
      customerPhone: (j['customer_phone'] ?? '').toString(),
      deliveryAddress: (j['delivery_address'] ?? '').toString(),
      tableNumber: (j['table_number'] ?? '').toString(),
      notes: (j['notes'] ?? '').toString(),
      subtotal: double.tryParse('${j['subtotal'] ?? 0}') ?? 0,
      discount: double.tryParse('${j['discount'] ?? 0}') ?? 0,
      deliveryFee: double.tryParse('${j['delivery_fee'] ?? 0}') ?? 0,
      taxAmount: double.tryParse('${j['tax_amount'] ?? 0}') ?? 0,
      total: double.tryParse('${j['total'] ?? 0}') ?? 0,
      totalCost: double.tryParse('${j['total_cost'] ?? 0}') ?? 0,
      netProfit: double.tryParse('${j['net_profit'] ?? 0}') ?? 0,
      createdAt: DateTime.tryParse('${j['created_at'] ?? ''}')?.toLocal() ?? DateTime.now(),
      items: parsedItems,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'order_number': orderNumber,
        'order_type': orderType,
        'payment_method': paymentMethod,
        'status': status,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'delivery_address': deliveryAddress,
        'table_number': tableNumber,
        'notes': notes,
        'subtotal': subtotal,
        'discount': discount,
        'delivery_fee': deliveryFee,
        'tax_amount': taxAmount,
        'total': total,
        'total_cost': totalCost,
        'net_profit': netProfit,
        'created_at': createdAt.toUtc().toIso8601String(),
        'order_items': items.map((e) => e.toJson()).toList(),
      };
}

class CashSessionModel {
  final String id;
  final double openingCash;
  final double? closingCash;
  final double? expectedCash;
  final double? difference;
  final double totalSales;
  final double cashSales;
  final double onlineSales;
  final double totalCost;
  final double grossProfit;
  final double totalExpenses;
  final double netProfit;
  final String status;
  final String notes;
  final DateTime openedAt;
  final DateTime? closedAt;

  const CashSessionModel({
    required this.id,
    required this.openingCash,
    this.closingCash,
    this.expectedCash,
    this.difference,
    this.totalSales = 0,
    this.cashSales = 0,
    this.onlineSales = 0,
    this.totalCost = 0,
    this.grossProfit = 0,
    this.totalExpenses = 0,
    this.netProfit = 0,
    required this.status,
    required this.notes,
    required this.openedAt,
    this.closedAt,
  });

  factory CashSessionModel.fromJson(Map<String, dynamic> j) => CashSessionModel(
        id: j['id'].toString(),
        openingCash: double.tryParse('${j['opening_cash'] ?? 0}') ?? 0,
        closingCash: j['closing_cash'] == null ? null : double.tryParse('${j['closing_cash']}'),
        expectedCash: j['expected_cash'] == null ? null : double.tryParse('${j['expected_cash']}'),
        difference: j['difference'] == null ? null : double.tryParse('${j['difference']}'),
        totalSales: double.tryParse('${j['total_sales'] ?? 0}') ?? 0,
        cashSales: double.tryParse('${j['cash_sales'] ?? 0}') ?? 0,
        onlineSales: double.tryParse('${j['online_sales'] ?? 0}') ?? 0,
        totalCost: double.tryParse('${j['total_cost'] ?? 0}') ?? 0,
        grossProfit: double.tryParse('${j['gross_profit'] ?? 0}') ?? 0,
        totalExpenses: double.tryParse('${j['total_expenses'] ?? 0}') ?? 0,
        netProfit: double.tryParse('${j['net_profit'] ?? 0}') ?? 0,
        status: (j['status'] ?? 'open').toString(),
        notes: (j['notes'] ?? '').toString(),
        openedAt: DateTime.tryParse('${j['opened_at'] ?? ''}')?.toLocal() ?? DateTime.now(),
        closedAt: j['closed_at'] == null ? null : DateTime.tryParse('${j['closed_at']}')?.toLocal(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'opening_cash': openingCash,
        'closing_cash': closingCash,
        'expected_cash': expectedCash,
        'difference': difference,
        'total_sales': totalSales,
        'cash_sales': cashSales,
        'online_sales': onlineSales,
        'total_cost': totalCost,
        'gross_profit': grossProfit,
        'total_expenses': totalExpenses,
        'net_profit': netProfit,
        'status': status,
        'notes': notes,
        'opened_at': openedAt.toUtc().toIso8601String(),
        'closed_at': closedAt?.toUtc().toIso8601String(),
      };
}

class CashTxModel {
  final String id;
  final String? sessionId;
  final String txType;
  final double amount;
  final String reason;
  final DateTime createdAt;

  const CashTxModel({
    required this.id,
    this.sessionId,
    required this.txType,
    required this.amount,
    required this.reason,
    required this.createdAt,
  });

  factory CashTxModel.fromJson(Map<String, dynamic> j) => CashTxModel(
        id: j['id'].toString(),
        sessionId: j['session_id']?.toString(),
        txType: (j['tx_type'] ?? 'expense').toString(),
        amount: double.tryParse('${j['amount'] ?? 0}') ?? 0,
        reason: (j['reason'] ?? '').toString(),
        createdAt: DateTime.tryParse('${j['created_at'] ?? ''}')?.toLocal() ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'session_id': sessionId,
        'tx_type': txType,
        'amount': amount,
        'reason': reason,
        'created_at': createdAt.toUtc().toIso8601String(),
      };
}

class StockItemModel {
  final String id;
  final String shopId;
  final String name;
  final String unit;
  final double quantity;
  final double lowStockThreshold;
  final double totalReceived;
  final double totalSold;

  const StockItemModel({
    required this.id,
    required this.shopId,
    required this.name,
    required this.unit,
    required this.quantity,
    required this.lowStockThreshold,
    this.totalReceived = 0,
    this.totalSold = 0,
  });

  bool get isLow => quantity <= lowStockThreshold;

  factory StockItemModel.fromJson(Map<String, dynamic> j) => StockItemModel(
        id: j['id'].toString(),
        shopId: j['shop_id'].toString(),
        name: (j['name'] ?? '').toString(),
        unit: (j['unit'] ?? 'pcs').toString(),
        quantity: double.tryParse('${j['quantity'] ?? 0}') ?? 0,
        lowStockThreshold: double.tryParse('${j['low_stock_threshold'] ?? 10}') ?? 10,
        totalReceived: double.tryParse('${j['total_received'] ?? j['quantity'] ?? 0}') ?? 0,
        totalSold: double.tryParse('${j['total_sold'] ?? 0}') ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'name': name,
        'unit': unit,
        'quantity': quantity,
        'low_stock_threshold': lowStockThreshold,
        'total_received': totalReceived,
        'total_sold': totalSold,
      };
}

class StockLogModel {
  final String id;
  final String shopId;
  final String stockItemId;
  final String itemName;
  final String unit;
  final String changeType;
  final double qty;
  final String note;
  final DateTime createdAt;

  const StockLogModel({
    required this.id,
    required this.shopId,
    required this.stockItemId,
    required this.itemName,
    required this.unit,
    required this.changeType,
    required this.qty,
    required this.note,
    required this.createdAt,
  });

  factory StockLogModel.fromJson(Map<String, dynamic> j) => StockLogModel(
        id: (j['id'] ?? '').toString(),
        shopId: (j['shop_id'] ?? '').toString(),
        stockItemId: (j['stock_item_id'] ?? '').toString(),
        itemName: (j['item_name'] ?? '').toString(),
        unit: (j['unit'] ?? 'pcs').toString(),
        changeType: (j['change_type'] ?? 'stock_in').toString(),
        qty: double.tryParse('${j['qty'] ?? 0}') ?? 0,
        note: (j['note'] ?? '').toString(),
        createdAt: DateTime.tryParse('${j['created_at'] ?? ''}')?.toLocal() ?? DateTime.now(),
      );
}

class EmployeeModel {
  final String id;
  final String shopId;
  final String name;
  final String role;
  final double monthlySalary;
  final bool isActive;

  const EmployeeModel({
    required this.id,
    required this.shopId,
    required this.name,
    required this.role,
    required this.monthlySalary,
    required this.isActive,
  });

  factory EmployeeModel.fromJson(Map<String, dynamic> j) => EmployeeModel(
        id: j['id'].toString(),
        shopId: j['shop_id'].toString(),
        name: (j['name'] ?? '').toString(),
        role: (j['role'] ?? 'Staff').toString(),
        monthlySalary: double.tryParse('${j['monthly_salary'] ?? 0}') ?? 0,
        isActive: j['is_active'] != false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'name': name,
        'role': role,
        'monthly_salary': monthlySalary,
        'is_active': isActive,
      };
}

class AttendanceModel {
  final String id;
  final String shopId;
  final String employeeId;
  final String attDate;
  final String status;
  final String checkIn;
  final String checkOut;

  const AttendanceModel({
    required this.id,
    required this.shopId,
    required this.employeeId,
    required this.attDate,
    required this.status,
    required this.checkIn,
    required this.checkOut,
  });

  factory AttendanceModel.fromJson(Map<String, dynamic> j) => AttendanceModel(
        id: j['id'].toString(),
        shopId: j['shop_id'].toString(),
        employeeId: j['employee_id'].toString(),
        attDate: (j['att_date'] ?? '').toString(),
        status: (j['status'] ?? 'present').toString(),
        checkIn: (j['check_in'] ?? '').toString(),
        checkOut: (j['check_out'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'employee_id': employeeId,
        'att_date': attDate,
        'status': status,
        'check_in': checkIn,
        'check_out': checkOut,
      };
}

class SalaryPaymentModel {
  final String id;
  final String shopId;
  final String employeeId;
  final String salaryMonth;
  final double amount;
  final String status;

  const SalaryPaymentModel({
    required this.id,
    required this.shopId,
    required this.employeeId,
    required this.salaryMonth,
    required this.amount,
    required this.status,
  });

  factory SalaryPaymentModel.fromJson(Map<String, dynamic> j) => SalaryPaymentModel(
        id: j['id'].toString(),
        shopId: j['shop_id'].toString(),
        employeeId: j['employee_id'].toString(),
        salaryMonth: (j['salary_month'] ?? '').toString(),
        amount: double.tryParse('${j['amount'] ?? 0}') ?? 0,
        status: (j['status'] ?? 'paid').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'employee_id': employeeId,
        'salary_month': salaryMonth,
        'amount': amount,
        'status': status,
      };
}
