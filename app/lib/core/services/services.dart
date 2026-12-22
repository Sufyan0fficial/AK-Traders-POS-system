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

  Future<List<Sale>> sales() async {
    final data = await _api.get("/sales", query: {"limit": "100"});
    return asMapList(data).map(Sale.fromJson).toList();
  }

  Future<DashboardStats> dashboard() async => DashboardStats.fromJson(
      asMap(await _api.get("/reports/dashboard")));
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
