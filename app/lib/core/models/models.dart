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
  final double stock; // current quantity if provided by API (kg if weight)
  final bool sellByWeight; // salePrice/costPrice are per KG when true
  final String unitType; // "kg" | "unit"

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
    this.sellByWeight = false,
    this.unitType = "unit",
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
        taxRate: j["taxRateBps"] != null
            ? _d(j["taxRateBps"]) / 100
            : _d(j["taxRate"]),
        stock: _d(j["stock"] ?? j["quantity"] ?? j["stockQuantity"]),
        sellByWeight: j["sellByWeight"] == true || j["unitType"] == "kg",
        unitType: _s(j["unitType"]).isEmpty
            ? (j["sellByWeight"] == true ? "kg" : "unit")
            : _s(j["unitType"]),
      );

  Map<String, dynamic> toPayload() => {
        "name": name,
        "sku": sku,
        "barcode": barcode,
        if (categoryId.isNotEmpty) "categoryId": categoryId,
        "costPrice": costPrice,
        "salePrice": salePrice,
        "taxRateBps": (taxRate * 100).round(),
        "sellByWeight": sellByWeight,
        "unitType": sellByWeight ? "kg" : unitType,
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
  final double quantity; // units, or decimal KG for weight products
  final int price; // unit / per-KG price, minor units
  final bool sellByWeight;

  const SaleItem({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.price,
    this.sellByWeight = false,
  });

  int get lineTotal => (price * quantity).round();

  // Backend canonical field is `qty` (sending only `quantity` caused
  // checkout "Validation failed"); send both for compatibility.
  Map<String, dynamic> toPayload() => {
        "productId": productId,
        "qty": quantity,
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
  double quantity; // units, or decimal KG for weight products

  CartItem({required this.product, this.quantity = 1});

  int get lineTotal => (product.salePrice * quantity).round();

  SaleItem toSaleItem() => SaleItem(
        productId: product.id,
        name: product.name,
        quantity: quantity,
        price: product.salePrice,
        sellByWeight: product.sellByWeight,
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
  final double quantity; // units, or decimal KG for weight products
  final int price;
  final bool sellByWeight;

  const DocumentItem({
    required this.productId,
    this.name = "",
    required this.quantity,
    required this.price,
    this.sellByWeight = false,
  });

  int get lineTotal => (price * quantity).round();

  factory DocumentItem.fromJson(Map<String, dynamic> j) => DocumentItem(
        productId: _s(j["productId"] is Map
            ? (j["productId"] as Map)["_id"]
            : j["productId"]),
        name: _s(j["name"] ??
            j["productName"] ??
            (j["productId"] is Map ? (j["productId"] as Map)["name"] : "")),
        quantity: _d(j["quantity"] ?? j["qty"]),
        sellByWeight: j["unitType"] == "kg" || j["sellByWeight"] == true,
        price: _i(j["price"] ?? j["unitPrice"] ?? j["costPrice"]),
      );

  Map<String, dynamic> toPayload() => {
        "productId": productId,
        "qty": quantity,
        "quantity": quantity,
        "price": price,
      };

  DocumentItem copyWith({double? quantity, int? price}) => DocumentItem(
        productId: productId,
        name: name,
        quantity: quantity ?? this.quantity,
        price: price ?? this.price,
        sellByWeight: sellByWeight,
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

// ---------------------------------------------------------------------------
// Phase 4 models: HRM, loans/investors, assets, warranty, production,
// notifications, business settings. Money = integer minor units.
// ---------------------------------------------------------------------------

bool _b(dynamic v) => v == true || v == 1 || _s(v).toLowerCase() == "true";

String _nameOf(dynamic v) =>
    v is Map ? _s(v["name"]) : "";
String _idOf(dynamic v) => v is Map ? _s(v["_id"] ?? v["id"]) : _s(v);

class Employee {
  final String id;
  final String name;
  final String designation;
  final String phone;
  final String email;
  final int salary; // monthly, minor units
  final String joiningDate;
  final String status;

  const Employee({
    required this.id,
    required this.name,
    this.designation = "",
    this.phone = "",
    this.email = "",
    this.salary = 0,
    this.joiningDate = "",
    this.status = "",
  });

  factory Employee.fromJson(Map<String, dynamic> j) => Employee(
        id: _s(j["id"] ?? j["_id"]),
        name: _s(j["name"]),
        designation: _s(j["designation"] ?? j["role"] ?? j["position"]),
        phone: _s(j["phone"]),
        email: _s(j["email"]),
        salary: _i(j["baseSalary"] ?? j["salary"] ?? j["monthlySalary"]),
        joiningDate: _s(j["joiningDate"] ?? j["joinDate"] ?? j["createdAt"]),
        status: _s(j["status"]),
      );
}

class AttendanceRecord {
  final String id;
  final String employeeId;
  final String employeeName;
  final String date;
  final String checkIn;
  final String checkOut;
  final String status; // present | absent | late | half-day | leave

  const AttendanceRecord({
    required this.id,
    this.employeeId = "",
    this.employeeName = "",
    this.date = "",
    this.checkIn = "",
    this.checkOut = "",
    this.status = "",
  });

  bool get isCheckedIn => checkIn.isNotEmpty && checkOut.isEmpty;

  factory AttendanceRecord.fromJson(Map<String, dynamic> j) =>
      AttendanceRecord(
        id: _s(j["id"] ?? j["_id"]),
        employeeId: _idOf(j["employeeId"]),
        employeeName:
            _s(j["employeeName"]).isNotEmpty ? _s(j["employeeName"]) : _nameOf(j["employeeId"]),
        date: _s(j["date"] ?? j["createdAt"]),
        checkIn: _s(j["checkIn"] ?? j["checkInAt"]),
        checkOut: _s(j["checkOut"] ?? j["checkOutAt"]),
        status: _s(j["status"]),
      );
}

class LeaveRequest {
  final String id;
  final String employeeId;
  final String employeeName;
  final String from;
  final String to;
  final String type;
  final String reason;
  final String status; // pending | approved | rejected

  const LeaveRequest({
    required this.id,
    this.employeeId = "",
    this.employeeName = "",
    this.from = "",
    this.to = "",
    this.type = "",
    this.reason = "",
    this.status = "pending",
  });

  factory LeaveRequest.fromJson(Map<String, dynamic> j) => LeaveRequest(
        id: _s(j["id"] ?? j["_id"]),
        employeeId: _idOf(j["employeeId"]),
        employeeName:
            _s(j["employeeName"]).isNotEmpty ? _s(j["employeeName"]) : _nameOf(j["employeeId"]),
        from: _s(j["from"] ?? j["fromDate"] ?? j["startDate"]),
        to: _s(j["to"] ?? j["toDate"] ?? j["endDate"]),
        type: _s(j["type"] ?? j["leaveType"]),
        reason: _s(j["reason"]),
        status: _s(j["status"]).isEmpty ? "pending" : _s(j["status"]),
      );
}

class Payroll {
  final String id;
  final String employeeId;
  final String employeeName;
  final String period; // e.g. 2026-12
  final int gross;
  final int deductions;
  final int net;
  final String status; // pending | paid

  const Payroll({
    required this.id,
    this.employeeId = "",
    this.employeeName = "",
    this.period = "",
    this.gross = 0,
    this.deductions = 0,
    this.net = 0,
    this.status = "pending",
  });

  bool get isPaid => status.toLowerCase() == "paid";

  factory Payroll.fromJson(Map<String, dynamic> j) => Payroll(
        id: _s(j["id"] ?? j["_id"]),
        employeeId: _idOf(j["employeeId"]),
        employeeName:
            _s(j["employeeName"]).isNotEmpty ? _s(j["employeeName"]) : _nameOf(j["employeeId"]),
        period: _s(j["period"] ?? j["month"] ?? j["periodStart"]).split("T").first,
        gross: _i(j["gross"] ?? j["grossSalary"] ?? j["salary"]),
        deductions: _i(j["deductions"] ?? j["deduction"]),
        net: _i(j["net"] ?? j["netSalary"] ?? j["amount"]),
        status: _s(j["status"]).isEmpty ? "pending" : _s(j["status"]),
      );
}

class Loan {
  final String id;
  final String party; // lender / borrower name
  final String direction; // taken | given
  final int principal;
  final int balance; // outstanding, minor units
  final String dueDate;
  final String note;
  final String status;

  const Loan({
    required this.id,
    required this.party,
    this.direction = "taken",
    this.principal = 0,
    this.balance = 0,
    this.dueDate = "",
    this.note = "",
    this.status = "",
  });

  factory Loan.fromJson(Map<String, dynamic> j) => Loan(
        id: _s(j["id"] ?? j["_id"]),
        party: _s(j["lenderName"] ?? j["party"] ?? j["name"]),
        direction:
            _s(j["direction"] ?? j["type"]).isEmpty ? "taken" : _s(j["direction"] ?? j["type"]),
        principal: _i(j["principal"] ?? j["amount"]),
        balance: _i(j["balance"] ?? j["outstanding"] ?? j["principal"] ?? j["amount"]),
        dueDate: _s(j["dueDate"] ?? j["repaymentDate"]),
        note: _s(j["note"] ?? j["terms"]),
        status: _s(j["status"]),
      );
}

class Investor {
  final String id;
  final String name;
  final int investment; // minor units
  final double sharePercent;
  final int balance;
  final String phone;

  const Investor({
    required this.id,
    required this.name,
    this.investment = 0,
    this.sharePercent = 0,
    this.balance = 0,
    this.phone = "",
  });

  factory Investor.fromJson(Map<String, dynamic> j) => Investor(
        id: _s(j["id"] ?? j["_id"]),
        name: _s(j["name"] ?? j["party"]),
        investment: _i(j["investmentAmount"] ?? j["investment"] ?? j["amount"]),
        sharePercent: j["sharePercentBps"] != null ? _i(j["sharePercentBps"]) / 100 : _d(j["sharePercent"]),
        balance: _i(j["balance"] ?? j["investmentAmount"] ?? j["investment"]),
        phone: _s(j["phone"]),
      );
}

class Asset {
  final String id;
  final String name;
  final String category;
  final int purchasePrice;
  final int currentValue;
  final String purchaseDate;
  final String location;
  final String status;

  const Asset({
    required this.id,
    required this.name,
    this.category = "",
    this.purchasePrice = 0,
    this.currentValue = 0,
    this.purchaseDate = "",
    this.location = "",
    this.status = "",
  });

  factory Asset.fromJson(Map<String, dynamic> j) => Asset(
        id: _s(j["id"] ?? j["_id"]),
        name: _s(j["name"]),
        category: _s(j["category"] ?? j["type"]),
        purchasePrice: _i(j["purchaseCost"] ?? j["purchasePrice"] ?? j["price"]),
        currentValue:
            _i(j["currentValue"] ?? j["value"] ?? j["purchaseCost"] ?? j["purchasePrice"]),
        purchaseDate: _s(j["purchaseDate"] ?? j["date"] ?? j["createdAt"]),
        location: _s(j["location"]),
        status: _s(j["status"]),
      );
}

class Warranty {
  final String id;
  final String productName;
  final String customerName;
  final String serialNo;
  final String startDate;
  final String endDate;
  final String status; // active | expired | claimed
  final int claimCount;

  const Warranty({
    required this.id,
    this.productName = "",
    this.customerName = "",
    this.serialNo = "",
    this.startDate = "",
    this.endDate = "",
    this.status = "active",
    this.claimCount = 0,
  });

  factory Warranty.fromJson(Map<String, dynamic> j) => Warranty(
        id: _s(j["id"] ?? j["_id"]),
        productName: _s(j["productName"]).isNotEmpty
            ? _s(j["productName"])
            : _nameOf(j["productId"]),
        customerName: _s(j["customerName"]).isNotEmpty
            ? _s(j["customerName"])
            : _nameOf(j["customerId"]),
        serialNo: _s(j["serialNo"] ?? j["serialNumber"] ?? j["serial"]),
        startDate: _s(j["startDate"] ?? j["createdAt"]),
        endDate: _s(j["endDate"] ?? j["expiryDate"] ?? j["validUntil"]),
        status: _s(j["status"]).isEmpty ? "active" : _s(j["status"]),
        claimCount: j["claims"] is List
            ? (j["claims"] as List).length
            : _i(j["claimCount"]),
      );
}

/// Bill of materials: a finished product and its component items.
class Bom {
  final String id;
  final String name;
  final String productId;
  final String productName;
  final List<DocumentItem> components;

  const Bom({
    required this.id,
    this.name = "",
    this.productId = "",
    this.productName = "",
    this.components = const [],
  });

  factory Bom.fromJson(Map<String, dynamic> j) => Bom(
        id: _s(j["id"] ?? j["_id"]),
        name: _s(j["name"]),
        productId: _idOf(j["productId"] ?? j["finishedProductId"]),
        productName: _s(j["productName"]).isNotEmpty
            ? _s(j["productName"])
            : _nameOf(j["productId"] ?? j["finishedProductId"]),
        components: (j["components"] ?? j["items"] ?? j["ingredients"]) is List
            ? ((j["components"] ?? j["items"] ?? j["ingredients"]) as List)
                .map((e) => DocumentItem.fromJson(asItemMap(e)))
                .toList()
            : const [],
      );
}

class ProductionOrder {
  final String id;
  final String orderNo;
  final String productName;
  final int quantity;
  final String status; // planned | in-progress | completed
  final String createdAt;

  const ProductionOrder({
    required this.id,
    this.orderNo = "",
    this.productName = "",
    this.quantity = 0,
    this.status = "",
    this.createdAt = "",
  });

  factory ProductionOrder.fromJson(Map<String, dynamic> j) =>
      ProductionOrder(
        id: _s(j["id"] ?? j["_id"]),
        orderNo: _s(j["orderNo"] ?? j["reference"]),
        productName: _s(j["productName"]).isNotEmpty
            ? _s(j["productName"])
            : _nameOf(j["finishedProductId"] ?? j["productId"]),
        quantity: _i(j["quantity"] ?? j["qty"]),
        status: _s(j["status"]),
        createdAt: _s(j["createdAt"] ?? j["date"]),
      );
}

class AppNotification {
  final String id;
  final String title;
  final String body;
  final String type;
  final bool read;
  final String createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    this.body = "",
    this.type = "",
    this.read = false,
    this.createdAt = "",
  });

  AppNotification copyWith({bool? read}) => AppNotification(
        id: id,
        title: title,
        body: body,
        type: type,
        read: read ?? this.read,
        createdAt: createdAt,
      );

  factory AppNotification.fromJson(Map<String, dynamic> j) =>
      AppNotification(
        id: _s(j["id"] ?? j["_id"]),
        title: _s(j["title"]).isEmpty ? "Notification" : _s(j["title"]),
        body: _s(j["body"] ?? j["message"] ?? j["description"]),
        type: _s(j["type"]),
        read: _b(j["read"] ?? j["isRead"]),
        createdAt: _s(j["createdAt"] ?? j["date"]),
      );
}

/// Business settings (currency, default tax, invoice numbering).
class BusinessSettings {
  final String currency;
  final double taxRate; // percent, e.g. 5 = 5%
  final String invoicePrefix;
  final String businessName;
  final String phone;
  final String address;

  const BusinessSettings({
    this.currency = "PKR",
    this.taxRate = 0,
    this.invoicePrefix = "INV-",
    this.businessName = "",
    this.phone = "",
    this.address = "",
  });

  factory BusinessSettings.fromJson(Map<String, dynamic> j) {
    // Settings may be nested under "settings"/"taxSettings" or flat.
    final nested = j["settings"] is Map ? asItemMap(j["settings"]) : j;
    final tax = nested["taxSettings"] is Map
        ? asItemMap(nested["taxSettings"])
        : nested;
    return BusinessSettings(
      currency: _s(nested["currency"] ?? j["currency"]).isEmpty
          ? "PKR"
          : _s(nested["currency"] ?? j["currency"]),
      taxRate: _d(tax["taxRate"] ?? tax["defaultTaxRate"] ??
          (_i(tax["taxRateBps"]) / 100)),
      invoicePrefix: _s(nested["invoicePrefix"] ?? j["invoicePrefix"]).isEmpty
          ? "INV-"
          : _s(nested["invoicePrefix"] ?? j["invoicePrefix"]),
      businessName: _s(j["name"] ?? nested["businessName"]),
      phone: _s(nested["phone"] ?? j["phone"]),
      address: _s(nested["address"] ?? j["address"]),
    );
  }

  Map<String, dynamic> toPayload() => {
        "currency": currency,
        "invoicePrefix": invoicePrefix,
        "taxSettings": {"taxRate": taxRate},
        "settings": {
          "currency": currency,
          "taxRate": taxRate,
          "invoicePrefix": invoicePrefix,
          "phone": phone,
          "address": address,
        },
      };
}

/// Online storefront settings for the current business.
class OnlineStoreSettings {
  final bool enabled;
  final String slug;
  final String name;
  final String description;

  const OnlineStoreSettings({
    this.enabled = false,
    this.slug = "",
    this.name = "",
    this.description = "",
  });

  factory OnlineStoreSettings.fromJson(Map<String, dynamic> j) {
    // May be flat or nested under "onlineStore"/"store"/"settings".
    final nested = j["onlineStore"] is Map
        ? asItemMap(j["onlineStore"])
        : j["store"] is Map
            ? asItemMap(j["store"])
            : j["settings"] is Map
                ? asItemMap(j["settings"])
                : j;
    return OnlineStoreSettings(
      enabled: _b(nested["enabled"] ?? nested["isEnabled"] ?? j["enabled"]),
      slug: _s(nested["slug"] ?? j["slug"]),
      name: _s(nested["name"] ?? nested["storeName"] ?? j["name"]),
      description:
          _s(nested["description"] ?? nested["about"] ?? j["description"]),
    );
  }

  Map<String, dynamic> toPayload() => {
        "enabled": enabled,
        "slug": slug,
        "name": name,
        "description": description,
      };
}

/// An order placed through the online storefront.
class OnlineOrder {
  final String id;
  final String orderNo;
  final String customerName;
  final String customerPhone;
  final String address;
  final String status; // pending/confirmed/shipped/delivered/cancelled
  final int total; // minor units
  final String createdAt;
  final List<DocumentItem> items;

  const OnlineOrder({
    required this.id,
    this.orderNo = "",
    this.customerName = "",
    this.customerPhone = "",
    this.address = "",
    this.status = "pending",
    this.total = 0,
    this.createdAt = "",
    this.items = const [],
  });

  factory OnlineOrder.fromJson(Map<String, dynamic> j) => OnlineOrder(
        id: _s(j["id"] ?? j["_id"]),
        orderNo: _s(j["orderNo"] ?? j["orderNumber"] ?? j["invoiceNo"]),
        customerName: _s(j["customerName"] ??
            (j["customer"] is Map ? (j["customer"] as Map)["name"] : "") ??
            j["name"]),
        customerPhone: _s(j["customerPhone"] ??
            (j["customer"] is Map ? (j["customer"] as Map)["phone"] : "") ??
            j["phone"]),
        address: _s(j["customerAddress"] ?? j["address"] ?? j["deliveryAddress"]),
        status: _s(j["status"]).isEmpty ? "pending" : _s(j["status"]),
        total: _i(j["total"] ?? j["totalAmount"] ?? j["amount"]),
        createdAt: _s(j["createdAt"] ?? j["date"]),
        items: j["items"] is List
            ? (j["items"] as List)
                .map((e) => DocumentItem.fromJson(asItemMap(e)))
                .toList()
            : const [],
      );

  OnlineOrder copyWith({String? status}) => OnlineOrder(
        id: id,
        orderNo: orderNo,
        customerName: customerName,
        customerPhone: customerPhone,
        address: address,
        status: status ?? this.status,
        total: total,
        createdAt: createdAt,
        items: items,
      );
}

/// Answer from POST /ai/query.
class AiAnswer {
  final String answer;

  const AiAnswer(this.answer);

  factory AiAnswer.fromJson(Map<String, dynamic> j) {
    final text = _s(j["answer"] ??
        j["message"] ??
        j["text"] ??
        j["response"] ??
        j["result"]);
    return AiAnswer(
        text.isEmpty ? "I could not find an answer for that." : text);
  }
}

/// Formatted invoice payload from GET /sales/:id/invoice.
/// Money in minor units. Fields the backend omits stay at defaults and
/// the screen falls back to the sale record it already has.
class SaleInvoice {
  final String businessName;
  final String businessPhone;
  final String businessAddress;
  final String invoiceNo;
  final String date;
  final String customerName;
  final String customerPhone;
  final String currency;
  final List<DocumentItem> items;
  final int subtotal;
  final int discount;
  final int tax;
  final int total;
  final int paid;
  final int due;
  final String paymentMethod;
  final String footerNote;

  const SaleInvoice({
    this.businessName = "",
    this.businessPhone = "",
    this.businessAddress = "",
    this.invoiceNo = "",
    this.date = "",
    this.customerName = "",
    this.customerPhone = "",
    this.currency = "",
    this.items = const [],
    this.subtotal = 0,
    this.discount = 0,
    this.tax = 0,
    this.total = 0,
    this.paid = 0,
    this.due = 0,
    this.paymentMethod = "",
    this.footerNote = "",
  });

  factory SaleInvoice.fromJson(Map<String, dynamic> j) {
    // Payload may nest business/customer/sale objects or be flat.
    final business =
        j["business"] is Map ? asItemMap(j["business"]) : const {};
    final customer =
        j["customer"] is Map ? asItemMap(j["customer"]) : const {};
    final sale = j["sale"] is Map
        ? asItemMap(j["sale"])
        : j["invoice"] is Map
            ? asItemMap(j["invoice"])
            : j;
    final totals = j["totals"] is Map ? asItemMap(j["totals"]) : sale;
    final template = j["template"] is Map ? asItemMap(j["template"]) : const {};
    final rawItems = sale["items"] ?? j["items"];
    return SaleInvoice(
      businessName:
          _s(business["name"] ?? j["businessName"] ?? sale["businessName"]),
      businessPhone: _s(business["phone"] ?? j["businessPhone"]),
      businessAddress: _s(business["address"] ?? j["businessAddress"]),
      invoiceNo: _s(sale["invoiceNo"] ?? j["invoiceNo"]),
      date: _s(sale["createdAt"] ?? sale["date"] ?? j["date"]),
      customerName: _s(customer["name"] ??
          sale["customerName"] ??
          j["customerName"]),
      customerPhone: _s(customer["phone"] ?? j["customerPhone"]),
      currency: _s(business["currency"] ?? j["currency"] ?? sale["currency"]),
      items: rawItems is List
          ? rawItems
              .map((e) => DocumentItem.fromJson(asItemMap(e)))
              .toList()
          : const [],
      subtotal: _i(totals["subtotal"] ?? sale["subtotal"] ?? j["subtotal"]),
      discount: _i(totals["discount"] ?? sale["discount"] ?? j["discount"]),
      tax: _i(totals["tax"] ?? sale["tax"] ?? j["tax"]),
      total: _i(totals["total"] ?? sale["total"] ?? j["total"]),
      paid: _i(totals["paid"] ?? sale["paid"] ?? j["paid"]),
      due: _i(totals["due"] ?? sale["due"] ?? j["due"]),
      paymentMethod: _s(sale["paymentMethod"] ?? j["paymentMethod"]),
      footerNote: _s(template["footer"] ?? j["footerNote"] ?? j["footer"] ?? j["note"]),
    );
  }
}
