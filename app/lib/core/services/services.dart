import "../api/api_client.dart";
import "../models/models.dart";

/// Service layer over [ApiClient], one class per API area
/// (docs/API_DOCUMENTATION.md). Screens depend on these, not on raw HTTP.

class AuthService {
  AuthService(this._api);
  final ApiClient _api;

  Future<User> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final data = await _api.post(
      "/auth/register",
      body: {"name": name, "email": email, "password": password},
      businessScoped: false,
    );
    return _saveAndParseUser(data);
  }

  Future<User> login({
    required String email,
    required String password,
  }) async {
    final data = await _api.post(
      "/auth/login",
      body: {
        "email": email,
        "password": password,
        "deviceInfo": "Android app",
      },
      businessScoped: false,
    );
    return _saveAndParseUser(data);
  }

  Future<User> _saveAndParseUser(dynamic data) async {
    final map = asMap(data);
    final access = (map["accessToken"] ?? map["token"])?.toString();
    if (access == null || access.isEmpty) {
      throw const ApiException("Login failed: no token returned by server.");
    }
    await _api.saveTokens(
      accessToken: access,
      refreshToken: map["refreshToken"]?.toString(),
    );
    final userJson = map["user"];
    if (userJson is Map) return User.fromJson(asMap(userJson));
    return me();
  }

  Future<User> me() async =>
      User.fromJson(asMap(await _api.get("/auth/me", businessScoped: false)));

  Future<void> forgotPassword(String email) => _api.post(
        "/auth/forgot-password",
        body: {"email": email},
        businessScoped: false,
      );

  Future<void> logout() async {
    try {
      await _api.post("/auth/logout", businessScoped: false);
    } catch (_) {
      // Local logout proceeds even if the server call fails.
    }
    await _api.clearSession();
  }
}

class BusinessService {
  BusinessService(this._api);
  final ApiClient _api;

  Future<List<Business>> myBusinesses() async {
    final data = await _api.get("/businesses", businessScoped: false);
    return asMapList(data).map(Business.fromJson).toList();
  }

  Future<Business> createBusiness({
    required String name,
    String type = "",
    String currency = "PKR",
  }) async {
    final data = await _api.post(
      "/businesses",
      body: {"name": name, "type": type, "currency": currency},
      businessScoped: false,
    );
    return Business.fromJson(asMap(data));
  }
}

class CatalogService {
  CatalogService(this._api);
  final ApiClient _api;

  Future<List<Product>> products({String query = ""}) async {
    final data = await _api.get("/products",
        query: {if (query.isNotEmpty) "q": query, "limit": "200"});
    return asMapList(data).map(Product.fromJson).toList();
  }

  Future<Product> createProduct(Product product) async => Product.fromJson(
      asMap(await _api.post("/products", body: product.toPayload())));

  Future<Product> updateProduct(Product product) async => Product.fromJson(
      asMap(await _api.patch("/products/${product.id}",
          body: product.toPayload())));

  Future<void> deleteProduct(String id) => _api.delete("/products/$id");

  /// Exact barcode lookup (manual entry / hardware scanner wedge).
  /// Camera scanning needs a device plugin and is not faked here.
  Future<Product> productByBarcode(String barcode) async =>
      Product.fromJson(asMap(
          await _api.get("/products/barcode/${Uri.encodeComponent(barcode)}")));

  Future<List<Category>> categories() async {
    final data = await _api.get("/categories", query: {"limit": "200"});
    return asMapList(data).map(Category.fromJson).toList();
  }
}

class SalesService {
  SalesService(this._api);
  final ApiClient _api;

  /// POS checkout. All money values are minor units.
  Future<Sale> checkout({
    required List<SaleItem> items,
    String? customerId,
    int discount = 0,
    int tax = 0,
    required int paid,
    String paymentMethod = "cash",
  }) async {
    final data = await _api.post("/sales", body: {
      "items": items.map((i) => i.toPayload()).toList(),
      if (customerId != null && customerId.isNotEmpty)
        "customerId": customerId,
      "discount": discount,
      "tax": tax,
      "paid": paid,
      "paymentMethod": paymentMethod,
    });
    return Sale.fromJson(asMap(data));
  }

  Future<Sale> sale(String id) async =>
      Sale.fromJson(asMap(await _api.get("/sales/$id")));

  /// Record a return against a sale. The backend restores stock,
  /// reduces customer due first and refunds any remainder in cash.
  Future<void> createReturn({
    required String saleId,
    required List<DocumentItem> items,
    String reason = "",
  }) =>
      _api.post("/sales/$saleId/returns", body: {
        "items": items
            .map((i) => {"productId": i.productId, "qty": i.quantity})
            .toList(),
        if (reason.isNotEmpty) "reason": reason,
      });

  Future<List<Sale>> sales() async {
    final data = await _api.get("/sales", query: {"limit": "100"});
    return asMapList(data).map(Sale.fromJson).toList();
  }

  Future<DashboardStats> dashboard() async => DashboardStats.fromJson(
      asMap(await _api.get("/reports/dashboard")));

  /// Formatted invoice payload for a sale.
  Future<SaleInvoice> invoice(String saleId) async => SaleInvoice.fromJson(
      asMap(await _api.get("/sales/$saleId/invoice")));

  /// Plain-text receipt (thermal-printer style) for a sale.
  /// Backend serves text/plain, so this bypasses JSON unwrapping.
  Future<String> receiptText(String saleId) =>
      _api.getText("/sales/$saleId/receipt");
}

class CustomerService {
  CustomerService(this._api);
  final ApiClient _api;

  Future<List<Customer>> customers({String query = ""}) async {
    final data = await _api.get("/customers",
        query: {if (query.isNotEmpty) "q": query, "limit": "200"});
    return asMapList(data).map(Customer.fromJson).toList();
  }

  Future<Customer> createCustomer(Customer customer) async =>
      Customer.fromJson(
          asMap(await _api.post("/customers", body: customer.toPayload())));

  Future<List<LedgerEntry>> ledger(String customerId) async {
    final data = await _api.get("/customers/$customerId/ledger");
    final map = asMap(data);
    final entries = map.isNotEmpty && map.containsKey("entries")
        ? asMapList(map)
        : asMapList(data);
    return entries.map(LedgerEntry.fromJson).toList();
  }

  /// Record a due collection payment (minor units).
  Future<void> collectDue({
    required String customerId,
    required int amount,
    String paymentMethod = "cash",
  }) =>
      _api.post("/payments", body: {
        "partyType": "customer",
        "partyId": customerId,
        "amount": amount,
        "method": paymentMethod,
      });
}

class SupplierService {
  SupplierService(this._api);
  final ApiClient _api;

  Future<List<Supplier>> suppliers({String query = ""}) async {
    final data = await _api.get("/suppliers",
        query: {if (query.isNotEmpty) "q": query, "limit": "200"});
    return asMapList(data).map(Supplier.fromJson).toList();
  }

  Future<Supplier> createSupplier(Supplier supplier) async =>
      Supplier.fromJson(
          asMap(await _api.post("/suppliers", body: supplier.toPayload())));

  Future<List<LedgerEntry>> ledger(String supplierId) async {
    final data = await _api.get("/suppliers/$supplierId/ledger");
    final map = asMap(data);
    final entries = map.isNotEmpty && map.containsKey("entries")
        ? asMapList(map)
        : asMapList(data);
    return entries.map(LedgerEntry.fromJson).toList();
  }

  /// Pay a supplier against outstanding dues (minor units).
  Future<void> paySupplier({
    required String supplierId,
    required int amount,
    String paymentMethod = "cash",
  }) =>
      _api.post("/payments", body: {
        "partyType": "supplier",
        "partyId": supplierId,
        "amount": amount,
        "method": paymentMethod,
      });
}

class PurchaseService {
  PurchaseService(this._api);
  final ApiClient _api;

  Future<List<Purchase>> purchases() async {
    final data = await _api.get("/purchases", query: {"limit": "100"});
    return asMapList(data).map(Purchase.fromJson).toList();
  }

  /// Create a purchase. All money values are minor units; due is
  /// derived server-side as total - paid.
  Future<Purchase> createPurchase({
    required String supplierId,
    required List<DocumentItem> items,
    int discount = 0,
    required int paid,
    String paymentMethod = "cash",
  }) async {
    final data = await _api.post("/purchases", body: {
      "supplierId": supplierId,
      "items": items.map((i) => i.toPayload()).toList(),
      "discount": discount,
      "paid": paid,
      "paymentMethod": paymentMethod,
    });
    return Purchase.fromJson(asMap(data));
  }
}

class QuotationService {
  QuotationService(this._api);
  final ApiClient _api;

  Future<List<Quotation>> quotations() async {
    final data = await _api.get("/quotations", query: {"limit": "100"});
    return asMapList(data).map(Quotation.fromJson).toList();
  }

  Future<Quotation> createQuotation({
    String? customerId,
    required List<DocumentItem> items,
    int discount = 0,
    String? validUntil,
  }) async {
    final data = await _api.post("/quotations", body: {
      if (customerId != null && customerId.isNotEmpty)
        "customerId": customerId,
      "items": items.map((i) => i.toPayload()).toList(),
      "discount": discount,
      if (validUntil != null && validUntil.isNotEmpty)
        "validUntil": validUntil,
    });
    return Quotation.fromJson(asMap(data));
  }

  /// Convert an accepted quotation into a sale.
  Future<Sale> convert(String quotationId) async => Sale.fromJson(
      asMap(await _api.post("/quotations/$quotationId/convert")));
}

class TransferService {
  TransferService(this._api);
  final ApiClient _api;

  /// Stores + warehouses as one list of stock locations.
  Future<List<StockLocation>> locations() async {
    final stores = await _api.get("/stores", query: {"limit": "200"});
    final warehouses =
        await _api.get("/warehouses", query: {"limit": "200"});
    return [
      ...asMapList(stores).map((j) => StockLocation.fromJson(j, "store")),
      ...asMapList(warehouses)
          .map((j) => StockLocation.fromJson(j, "warehouse")),
    ];
  }

  Future<void> createTransfer({
    required StockLocation from,
    required StockLocation to,
    required List<DocumentItem> items,
  }) =>
      _api.post("/inventory/transfers", body: {
        "fromLocationId": from.id,
        "fromLocationType": from.kind,
        "toLocationId": to.id,
        "toLocationType": to.kind,
        "items": items
            .map((i) => {"productId": i.productId, "qty": i.quantity})
            .toList(),
      });
}

class AccountingService {
  AccountingService(this._api);
  final ApiClient _api;

  Future<List<Account>> accounts() async {
    final data = await _api.get("/accounts", query: {"limit": "200"});
    return asMapList(data).map(Account.fromJson).toList();
  }

  Future<Account> createAccount({
    required String name,
    required String type,
    int openingBalance = 0,
  }) async =>
      Account.fromJson(asMap(await _api.post("/accounts", body: {
        "name": name,
        "type": type,
        "openingBalance": openingBalance,
      })));

  Future<List<TransactionEntry>> transactions({String? type}) async {
    final data = await _api.get("/transactions", query: {
      "limit": "100",
      if (type != null && type.isNotEmpty) "type": type,
    });
    return asMapList(data).map(TransactionEntry.fromJson).toList();
  }

  Future<TransactionEntry> createTransaction({
    required String type, // income | expense
    required String category,
    required String accountId,
    required int amount,
    String note = "",
  }) async =>
      TransactionEntry.fromJson(
          asMap(await _api.post("/transactions", body: {
        "type": type,
        "category": category,
        "accountId": accountId,
        "amount": amount,
        if (note.isNotEmpty) "note": note,
      })));
}

class ReportsService {
  ReportsService(this._api);
  final ApiClient _api;

  Future<ReportSummary> sales() async =>
      ReportSummary.fromJson(asMap(await _api.get("/reports/sales")));

  Future<ReportSummary> profit() async =>
      ReportSummary.fromJson(asMap(await _api.get("/reports/profit")));

  Future<ReportSummary> stock() async =>
      ReportSummary.fromJson(asMap(await _api.get("/reports/stock")));
}

// ---------------------------------------------------------------------------
// Phase 4 services. Backend endpoints are being added in parallel, so a
// few action calls try the RESTful form first and fall back to the
// action-endpoint form (same defensive approach as the parsers).
// ---------------------------------------------------------------------------

String _asDateTime(String v) =>
    v.contains("T") ? v : "${v}T00:00:00.000Z";

class HrmService {
  HrmService(this._api);
  final ApiClient _api;

  Future<List<Employee>> employees() async {
    final data = await _api.get("/employees", query: {"limit": "200"});
    return asMapList(data).map(Employee.fromJson).toList();
  }

  Future<Employee> createEmployee({
    required String name,
    String designation = "",
    String phone = "",
    int salary = 0,
    String? joiningDate,
  }) async =>
      Employee.fromJson(asMap(await _api.post("/employees", body: {
        "name": name,
        if (designation.isNotEmpty) "designation": designation,
        if (phone.isNotEmpty) "phone": phone,
        "baseSalary": salary,
        if (joiningDate != null && joiningDate.isNotEmpty)
          "joiningDate": joiningDate,
      })));

  /// Attendance for one day (yyyy-MM-dd). Defaults to today server-side
  /// when the backend ignores the filter; callers filter defensively.
  Future<List<AttendanceRecord>> attendance({String? date}) async {
    final data = await _api.get("/attendance", query: {
      "limit": "200",
      if (date != null && date.isNotEmpty) "date": date,
    });
    return asMapList(data).map(AttendanceRecord.fromJson).toList();
  }

  Future<void> checkIn(String employeeId) async {
    try {
      await _api.post("/attendance/check-in",
          body: {"employeeId": employeeId});
    } catch (_) {
      await _api.post("/attendance", body: {
        "employeeId": employeeId,
        "date": DateTime.now().toIso8601String(),
        "checkIn": DateTime.now().toIso8601String(),
        "status": "present",
      });
    }
  }

  Future<void> checkOut(String employeeId) async {
    try {
      await _api.post("/attendance/check-out",
          body: {"employeeId": employeeId});
    } catch (_) {
      await _api.post("/attendance", body: {
        "employeeId": employeeId,
        "date": DateTime.now().toIso8601String(),
        "checkOut": DateTime.now().toIso8601String(),
        "status": "present",
      });
    }
  }

  Future<List<LeaveRequest>> leaves() async {
    final data = await _api.get("/leaves", query: {"limit": "100"});
    return asMapList(data).map(LeaveRequest.fromJson).toList();
  }

  Future<LeaveRequest> requestLeave({
    required String employeeId,
    required String from,
    required String to,
    String type = "casual",
    String reason = "",
  }) async =>
      LeaveRequest.fromJson(asMap(await _api.post("/leaves", body: {
        "employeeId": employeeId,
        "fromDate": _asDateTime(from),
        "toDate": _asDateTime(to),
        "type": type,
        if (reason.isNotEmpty) "reason": reason,
      })));

  Future<void> setLeaveStatus(String leaveId, String status) =>
      _api.post("/leaves/$leaveId/${status == "approved" ? "approve" : "reject"}");

  Future<List<Payroll>> payrolls({String? period}) async {
    final data = await _api.get("/payrolls", query: {"limit": "200"});
    final all = asMapList(data).map(Payroll.fromJson).toList();
    if (period == null || period.isEmpty) return all;
    return all.where((p) => p.period.startsWith(period)).toList();
  }

  /// Generate payroll rows for a period (yyyy-MM) from employee salaries.
  Future<void> generatePayroll(String period) async {
    final parts = period.split("-");
    final year = int.tryParse(parts.first) ?? DateTime.now().year;
    final month =
        parts.length > 1 ? int.tryParse(parts[1]) ?? 1 : 1;
    final start = DateTime.utc(year, month, 1);
    final end = DateTime.utc(year, month + 1, 0);
    await _api.post("/payrolls/generate", body: {
      "periodStart": start.toIso8601String(),
      "periodEnd": end.toIso8601String(),
    });
  }

  Future<void> markPayrollPaid(String payrollId) =>
      _api.post("/payrolls/$payrollId/pay", body: {});
}

class LoansService {
  LoansService(this._api);
  final ApiClient _api;

  Future<List<Loan>> loans() async {
    final data = await _api.get("/loans", query: {"limit": "100"});
    return asMapList(data).map(Loan.fromJson).toList();
  }

  Future<Loan> createLoan({
    required String party,
    required String direction, // taken | given
    required int principal,
    String? dueDate,
    String note = "",
  }) async =>
      Loan.fromJson(asMap(await _api.post("/loans", body: {
        "lenderName": party,
        "principal": principal,
        if (dueDate != null && dueDate.isNotEmpty) "dueDate": dueDate,
        if (note.isNotEmpty) "note": note,
      })));

  Future<void> repayLoan(String loanId, int amount) =>
      _api.post("/loans/$loanId/repayments", body: {"amount": amount});

  Future<List<Investor>> investors() async {
    final data = await _api.get("/investors", query: {"limit": "100"});
    return asMapList(data).map(Investor.fromJson).toList();
  }

  Future<Investor> createInvestor({
    required String name,
    required int investment,
    double sharePercent = 0,
    String phone = "",
  }) async =>
      Investor.fromJson(asMap(await _api.post("/investors", body: {
        "name": name,
        "investmentAmount": investment,
        "sharePercentBps": (sharePercent * 100).round(),
        if (phone.isNotEmpty) "phone": phone,
      })));

  /// Record a payout / partial return of investment (minor units).
  Future<void> repayInvestor(String investorId, int amount) =>
      _api.post("/investors/$investorId/entries",
          body: {"type": "withdrawal", "amount": amount});
}

class AssetsService {
  AssetsService(this._api);
  final ApiClient _api;

  Future<List<Asset>> assets() async {
    final data = await _api.get("/assets", query: {"limit": "200"});
    return asMapList(data).map(Asset.fromJson).toList();
  }

  Future<Asset> createAsset({
    required String name,
    String category = "",
    required int purchasePrice,
    String location = "",
  }) async =>
      Asset.fromJson(asMap(await _api.post("/assets", body: {
        "name": name,
        if (category.isNotEmpty) "category": category,
        "purchaseCost": purchasePrice,
        "usefulLifeMonths": 60,
        if (location.isNotEmpty) "location": location,
      })));
}

class WarrantyService {
  WarrantyService(this._api);
  final ApiClient _api;

  Future<List<Warranty>> warranties() async {
    final data = await _api.get("/warranties", query: {"limit": "200"});
    return asMapList(data).map(Warranty.fromJson).toList();
  }

  Future<Warranty> registerWarranty({
    required String productId,
    String? customerId,
    String serialNo = "",
    required int months,
  }) async =>
      Warranty.fromJson(asMap(await _api.post("/warranties", body: {
        "productId": productId,
        if (customerId != null && customerId.isNotEmpty)
          "customerId": customerId,
        if (serialNo.isNotEmpty) "serialNumber": serialNo,
        "months": months,
      })));

  Future<void> addClaim(String warrantyId, String issue) =>
      _api.post("/warranties/$warrantyId/claims", body: {"issue": issue});
}

class ProductionService {
  ProductionService(this._api);
  final ApiClient _api;

  Future<List<Bom>> boms() async {
    final data = await _api.get("/boms", query: {"limit": "100"});
    return asMapList(data).map(Bom.fromJson).toList();
  }

  Future<Bom> createBom({
    required String name,
    required String productId,
    required List<DocumentItem> components,
  }) async =>
      Bom.fromJson(asMap(await _api.post("/boms", body: {
        "name": name,
        "finishedProductId": productId,
        "items": components
            .map((i) => {"productId": i.productId, "qty": i.quantity})
            .toList(),
      })));

  Future<List<ProductionOrder>> orders() async {
    final data =
        await _api.get("/production-orders", query: {"limit": "100"});
    return asMapList(data).map(ProductionOrder.fromJson).toList();
  }

  /// Create a production order: consume BOM components, add finished stock.
  Future<ProductionOrder> createOrder({
    required String bomId,
    required int quantity,
  }) async =>
      ProductionOrder.fromJson(
          asMap(await _api.post("/production-orders", body: {
        "bomId": bomId,
        "qty": quantity,
      })));
}

class NotificationsService {
  NotificationsService(this._api);
  final ApiClient _api;

  Future<List<AppNotification>> notifications() async {
    final data = await _api.get("/notifications", query: {"limit": "100"});
    return asMapList(data).map(AppNotification.fromJson).toList();
  }

  Future<int> unreadCount() async {
    try {
      final data = await _api.get("/notifications/unread-count");
      final map = asMap(data);
      final count = map["count"] ?? map["unread"] ?? map["unreadCount"];
      if (count is num) return count.round();
    } catch (_) {
      // Fall through to counting the list.
    }
    final list = await notifications();
    return list.where((n) => !n.read).length;
  }

  Future<void> markRead(String id) =>
      _api.patch("/notifications/$id/read");

  Future<void> markAllRead(List<AppNotification> unread) async {
    try {
      await _api.post("/notifications/read-all");
    } catch (_) {
      for (final n in unread) {
        await markRead(n.id);
      }
    }
  }
}

class SettingsService {
  SettingsService(this._api);
  final ApiClient _api;

  Future<BusinessSettings> settings() async =>
      BusinessSettings.fromJson(asMap(await _api.get("/settings")));

  Future<BusinessSettings> updateSettings(BusinessSettings s) async =>
      BusinessSettings.fromJson(
          asMap(await _api.patch("/settings", body: s.toPayload())));
}

class OnlineStoreService {
  OnlineStoreService(this._api);
  final ApiClient _api;

  /// Settings live at /online-store/settings (fallback /online-store
  /// while the backend contract settles). The path that answered is
  /// remembered so saves go to the same place.
  String _settingsPath = "/online-store";

  Future<OnlineStoreSettings> settings() async {
    try {
      final data = await _api.get(_settingsPath);
      return OnlineStoreSettings.fromJson(asMap(data));
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      _settingsPath = "/online-store/settings";
      final data = await _api.get(_settingsPath);
      return OnlineStoreSettings.fromJson(asMap(data));
    }
  }

  Future<OnlineStoreSettings> updateSettings(
      OnlineStoreSettings settings) async {
    try {
      final data =
          await _api.patch(_settingsPath, body: settings.toPayload());
      return OnlineStoreSettings.fromJson(asMap(data));
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      _settingsPath =
          _settingsPath == "/online-store/settings" ? "/online-store" : "/online-store/settings";
      final data =
          await _api.patch(_settingsPath, body: settings.toPayload());
      return OnlineStoreSettings.fromJson(asMap(data));
    }
  }

  Future<List<OnlineOrder>> orders() async {
    final data = await _api.get("/online-orders", query: {"limit": "100"});
    return asMapList(data).map(OnlineOrder.fromJson).toList();
  }

  /// Confirm a pending online order (backend converts it to a Sale,
  /// stock decremented, amount due as cash-on-delivery).
  Future<void> confirmOrder(String orderId) =>
      setOrderStatus(orderId, "confirmed");

  /// Move an order to a new status. Backend enforces transitions:
  /// pending -> confirmed/cancelled -> shipped -> delivered.
  Future<void> setOrderStatus(String orderId, String status) =>
      _api.patch("/online-orders/$orderId", body: {"status": status});
}

class AiService {
  AiService(this._api);
  final ApiClient _api;

  /// Ask the backend AI assistant a question about this business.
  Future<AiAnswer> query(String question) async {
    final data = await _api.post("/ai/query", body: {"question": question});
    if (data is String) return AiAnswer(data);
    return AiAnswer.fromJson(asMap(data));
  }
}
