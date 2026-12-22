/// Data models mirroring the API contract (docs/API_DOCUMENTATION.md).
/// Money fields are integer minor units. Parsers are defensive: unknown
/// or missing fields fall back to safe defaults instead of crashing.

String _s(dynamic v) => v?.toString() ?? "";
int _i(dynamic v) => v is num ? v.round() : int.tryParse(_s(v)) ?? 0;
double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse(_s(v)) ?? 0;

class User {
  final String id;
  final String name;
  final String email;
  final String phone;

  const User({
    required this.id,
    required this.name,
    required this.email,
    this.phone = "",
  });

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: _s(j["id"] ?? j["_id"]),
        name: _s(j["name"]),
        email: _s(j["email"]),
        phone: _s(j["phone"]),
      );
}

class Business {
  final String id;
  final String name;
  final String type;
  final String currency;
  final String role; // caller's role in this business, if provided

  const Business({
    required this.id,
    required this.name,
    this.type = "",
    this.currency = "PKR",
    this.role = "",
  });

  factory Business.fromJson(Map<String, dynamic> j) => Business(
        id: _s(j["id"] ?? j["_id"]),
        name: _s(j["name"]),
        type: _s(j["type"]),
        currency: _s(j["currency"]).isEmpty ? "PKR" : _s(j["currency"]),
        role: _s(j["role"] ?? j["membershipRole"]),
      );

  Map<String, dynamic> toJson() => {
        "id": id,
        "name": name,
        "type": type,
        "currency": currency,
        "role": role,
      };
}

class Category {
  final String id;
  final String name;
  const Category({required this.id, required this.name});
  factory Category.fromJson(Map<String, dynamic> j) =>
      Category(id: _s(j["id"] ?? j["_id"]), name: _s(j["name"]));
}

class Product {
  final String id;
  final String name;
  final String sku;
  final String barcode;
  final String categoryId;
  final int costPrice; // minor units
  final int salePrice; // minor units
  final double taxRate; // percent, e.g. 5 = 5%
  final int stock; // current quantity if provided by API

  const Product({
    required this.id,
    required this.name,
    this.sku = "",
    this.barcode = "",
    this.categoryId = "",
    this.costPrice = 0,
    this.salePrice = 0,
    this.taxRate = 0,
    this.stock = 0,
  });

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: _s(j["id"] ?? j["_id"]),
        name: _s(j["name"]),
        sku: _s(j["sku"]),
        barcode: _s(j["barcode"]),
        categoryId: _s(j["categoryId"] is Map
            ? (j["categoryId"] as Map)["_id"]
            : j["categoryId"]),
        costPrice: _i(j["costPrice"]),
        salePrice: _i(j["salePrice"]),
        taxRate: _d(j["taxRate"]),
        stock: _i(j["stock"] ?? j["quantity"] ?? j["stockQuantity"]),
      );

  Map<String, dynamic> toPayload() => {
        "name": name,
        "sku": sku,
        "barcode": barcode,
        if (categoryId.isNotEmpty) "categoryId": categoryId,
        "costPrice": costPrice,
        "salePrice": salePrice,
        "taxRate": taxRate,
      };
}

class Customer {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String address;
  final int balance; // minor units; positive = customer owes the business

  const Customer({
    required this.id,
    required this.name,
    this.phone = "",
    this.email = "",
    this.address = "",
    this.balance = 0,
  });

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
        id: _s(j["id"] ?? j["_id"]),
        name: _s(j["name"]),
        phone: _s(j["phone"]),
        email: _s(j["email"]),
        address: _s(j["address"]),
        balance: _i(j["balance"] ?? j["dueBalance"] ?? j["openingBalance"]),
      );

  Map<String, dynamic> toPayload() => {
        "name": name,
        "phone": phone,
        "email": email,
        "address": address,
      };
}

class LedgerEntry {
  final String id;
  final String title;
  final String date;
  final int debit; // minor units
  final int credit; // minor units
  final int balance; // running balance, minor units

  const LedgerEntry({
    required this.id,
    required this.title,
    this.date = "",
    this.debit = 0,
    this.credit = 0,
    this.balance = 0,
  });

  factory LedgerEntry.fromJson(Map<String, dynamic> j) => LedgerEntry(
        id: _s(j["id"] ?? j["_id"]),
        title: _s(j["title"] ?? j["description"] ?? j["type"] ?? "Entry"),
        date: _s(j["date"] ?? j["createdAt"]),
        debit: _i(j["debit"]),
        credit: _i(j["credit"]),
        balance: _i(j["balance"]),
      );
}

class SaleItem {
  final String productId;
  final String name;
  final int quantity;
  final int price; // unit price, minor units

  const SaleItem({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.price,
  });

  int get lineTotal => price * quantity;

  Map<String, dynamic> toPayload() => {
        "productId": productId,
        "quantity": quantity,
        "price": price,
      };
}

class Sale {
  final String id;
  final String invoiceNo;
  final String customerName;
  final int total;
  final int paid;
  final int due;
  final String createdAt;
  final String status;
  final List<DocumentItem> items;

  const Sale({
    required this.id,
    this.invoiceNo = "",
    this.customerName = "",
    this.total = 0,
    this.paid = 0,
    this.due = 0,
    this.createdAt = "",
    this.status = "",
    this.items = const [],
  });

  factory Sale.fromJson(Map<String, dynamic> j) => Sale(
        id: _s(j["id"] ?? j["_id"]),
        invoiceNo: _s(j["invoiceNo"] ?? j["invoiceNumber"]),
        customerName: _s(j["customerName"] ??
            (j["customerId"] is Map
                ? (j["customerId"] as Map)["name"]
                : "")),
        total: _i(j["total"]),
        paid: _i(j["paid"]),
        due: _i(j["due"]),
        createdAt: _s(j["createdAt"]),
        status: _s(j["status"]),
        items: j["items"] is List
            ? (j["items"] as List)
                .map((e) => DocumentItem.fromJson(asItemMap(e)))
                .toList()
            : const [],
      );
}

/// One line in the POS cart.
class CartItem {
  final Product product;
  int quantity;

  CartItem({required this.product, this.quantity = 1});

  int get lineTotal => product.salePrice * quantity;

  SaleItem toSaleItem() => SaleItem(
        productId: product.id,
        name: product.name,
        quantity: quantity,
        price: product.salePrice,
      );
}

/// Dashboard KPIs from GET /reports/dashboard. All money in minor units.
class DashboardStats {
  final int todaySales;
  final int todayOrders;
  final int totalDue;
  final int lowStockCount;
  final int productCount;
  final int customerCount;

  const DashboardStats({
    this.todaySales = 0,
    this.todayOrders = 0,
    this.totalDue = 0,
    this.lowStockCount = 0,
    this.productCount = 0,
    this.customerCount = 0,
  });

  factory DashboardStats.fromJson(Map<String, dynamic> j) => DashboardStats(
        todaySales: _i(j["todaySales"] ?? j["salesToday"]),
        todayOrders: _i(j["todayOrders"] ?? j["ordersToday"] ?? j["todaySalesCount"]),
        totalDue: _i(j["totalDue"] ?? j["dueAmount"]),
        lowStockCount: _i(j["lowStockCount"] ?? j["lowStock"]),
        productCount: _i(j["productCount"] ?? j["totalProducts"]),
        customerCount: _i(j["customerCount"] ?? j["totalCustomers"]),
      );
}

Map<String, dynamic> asItemMap(dynamic v) =>
    v is Map ? v.map((k, value) => MapEntry(k.toString(), value)) : {};

/// Generic line item shared by purchases, quotations and sale returns.
/// [price] is the unit price in minor units.
class DocumentItem {
  final String productId;
  final String name;
  final int quantity;
  final int price;

  const DocumentItem({
    required this.productId,
    this.name = "",
    required this.quantity,
    required this.price,
  });

  int get lineTotal => price * quantity;

  factory DocumentItem.fromJson(Map<String, dynamic> j) => DocumentItem(
        productId: _s(j["productId"] is Map
            ? (j["productId"] as Map)["_id"]
            : j["productId"]),
        name: _s(j["name"] ??
            j["productName"] ??
            (j["productId"] is Map ? (j["productId"] as Map)["name"] : "")),
        quantity: _i(j["quantity"] ?? j["qty"]),
        price: _i(j["price"] ?? j["unitPrice"] ?? j["costPrice"]),
      );

  Map<String, dynamic> toPayload() => {
        "productId": productId,
        "qty": quantity,
        "quantity": quantity,
        "price": price,
      };

  DocumentItem copyWith({int? quantity, int? price}) => DocumentItem(
        productId: productId,
        name: name,
        quantity: quantity ?? this.quantity,
        price: price ?? this.price,
      );
}

class Supplier {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String address;
  final int balance; // minor units; positive = business owes the supplier

  const Supplier({
    required this.id,
    required this.name,
    this.phone = "",
    this.email = "",
    this.address = "",
    this.balance = 0,
  });

  factory Supplier.fromJson(Map<String, dynamic> j) => Supplier(
        id: _s(j["id"] ?? j["_id"]),
        name: _s(j["name"]),
        phone: _s(j["phone"]),
        email: _s(j["email"]),
        address: _s(j["address"]),
        balance: _i(j["balance"] ?? j["dueBalance"] ?? j["openingBalance"]),
      );

  Map<String, dynamic> toPayload() => {
        "name": name,
        "phone": phone,
        "email": email,
        "address": address,
      };
}

class Purchase {
  final String id;
  final String invoiceNo;
  final String supplierId;
  final String supplierName;
  final int total;
  final int paid;
  final int due;
  final String createdAt;
  final String status;
  final List<DocumentItem> items;

  const Purchase({
    required this.id,
    this.invoiceNo = "",
    this.supplierId = "",
    this.supplierName = "",
    this.total = 0,
    this.paid = 0,
    this.due = 0,
    this.createdAt = "",
    this.status = "",
    this.items = const [],
  });

  factory Purchase.fromJson(Map<String, dynamic> j) => Purchase(
        id: _s(j["id"] ?? j["_id"]),
        invoiceNo: _s(j["invoiceNo"] ?? j["purchaseNo"] ?? j["reference"]),
        supplierId: _s(j["supplierId"] is Map
            ? (j["supplierId"] as Map)["_id"]
            : j["supplierId"]),
        supplierName: _s(j["supplierName"] ??
            (j["supplierId"] is Map
                ? (j["supplierId"] as Map)["name"]
                : "")),
        total: _i(j["total"]),
        paid: _i(j["paid"]),
        due: _i(j["due"]),
        createdAt: _s(j["createdAt"] ?? j["date"]),
        status: _s(j["status"]),
        items: j["items"] is List
            ? (j["items"] as List)
                .map((e) => DocumentItem.fromJson(asItemMap(e)))
                .toList()
            : const [],
      );
}

class Quotation {
  final String id;
  final String quoteNo;
  final String customerId;
  final String customerName;
  final int total;
  final String validUntil;
  final String createdAt;
  final String status; // draft / sent / accepted / converted / expired
  final List<DocumentItem> items;

  const Quotation({
    required this.id,
    this.quoteNo = "",
    this.customerId = "",
    this.customerName = "",
    this.total = 0,
    this.validUntil = "",
    this.createdAt = "",
    this.status = "",
    this.items = const [],
  });

  factory Quotation.fromJson(Map<String, dynamic> j) => Quotation(
        id: _s(j["id"] ?? j["_id"]),
        quoteNo: _s(j["quoteNo"] ?? j["quotationNo"] ?? j["invoiceNo"]),
        customerId: _s(j["customerId"] is Map
            ? (j["customerId"] as Map)["_id"]
            : j["customerId"]),
        customerName: _s(j["customerName"] ??
            (j["customerId"] is Map
                ? (j["customerId"] as Map)["name"]
                : "")),
        total: _i(j["total"]),
        validUntil: _s(j["validUntil"] ?? j["expiryDate"]),
        createdAt: _s(j["createdAt"]),
        status: _s(j["status"]),
        items: j["items"] is List
            ? (j["items"] as List)
                .map((e) => DocumentItem.fromJson(asItemMap(e)))
                .toList()
            : const [],
      );
}

/// A stock location: a store or a warehouse.
class StockLocation {
  final String id;
  final String name;
  final String kind; // "store" | "warehouse"

  const StockLocation(
      {required this.id, required this.name, required this.kind});

  factory StockLocation.fromJson(Map<String, dynamic> j, String kind) =>
      StockLocation(
        id: _s(j["id"] ?? j["_id"]),
        name: _s(j["name"]),
        kind: _s(j["kind"] ?? j["type"]).isEmpty
            ? kind
            : _s(j["kind"] ?? j["type"]),
      );

  String get label => "$name (${kind == "warehouse" ? "Warehouse" : "Store"})";
}

class Account {
  final String id;
  final String name;
  final String type; // cash | bank
  final int balance; // minor units

  const Account({
    required this.id,
    required this.name,
    this.type = "cash",
    this.balance = 0,
  });

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: _s(j["id"] ?? j["_id"]),
        name: _s(j["name"]),
        type: _s(j["type"]).isEmpty ? "cash" : _s(j["type"]),
        balance: _i(j["balance"] ?? j["openingBalance"]),
      );
}

class TransactionEntry {
  final String id;
  final String type; // income | expense
  final String category;
  final String accountId;
  final String accountName;
  final int amount; // minor units
  final String date;
  final String note;

  const TransactionEntry({
    required this.id,
    required this.type,
    this.category = "",
    this.accountId = "",
    this.accountName = "",
    this.amount = 0,
    this.date = "",
    this.note = "",
  });

  bool get isIncome => type == "income";

  factory TransactionEntry.fromJson(Map<String, dynamic> j) =>
      TransactionEntry(
        id: _s(j["id"] ?? j["_id"]),
        type: _s(j["type"]).isEmpty ? "expense" : _s(j["type"]),
        category: _s(j["category"]),
        accountId: _s(j["accountId"] is Map
            ? (j["accountId"] as Map)["_id"]
            : j["accountId"]),
        accountName: _s(j["accountName"] ??
            (j["accountId"] is Map ? (j["accountId"] as Map)["name"] : "")),
        amount: _i(j["amount"]),
        date: _s(j["date"] ?? j["createdAt"]),
        note: _s(j["note"] ?? j["description"]),
      );
}

/// Flexible report payload: headline figures + optional rows, parsed
/// defensively because report shapes vary per endpoint.
class ReportSummary {
  final Map<String, int> figures; // label -> minor units (or count)
  final List<Map<String, dynamic>> rows;

  const ReportSummary({this.figures = const {}, this.rows = const []});

  factory ReportSummary.fromJson(Map<String, dynamic> j) {
    final figures = <String, int>{};
    j.forEach((k, v) {
      if (v is num) figures[k] = v.round();
      if (v is Map) {
        // e.g. sales report nests headline figures under "summary".
        v.forEach((sk, sv) {
          if (sv is num) figures[sk.toString()] = sv.round();
        });
      }
    });
    var rows = <Map<String, dynamic>>[];
    for (final key in ["rows", "items", "results", "byDay", "byProduct"]) {
      if (j[key] is List) {
        rows = (j[key] as List).map(asItemMap).toList();
        break;
      }
    }
    return ReportSummary(figures: figures, rows: rows);
  }
}
