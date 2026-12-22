import "package:flutter/foundation.dart";

import "../api/api_client.dart";
import "../models/models.dart";
import "../services/services.dart";

enum AppPhase { loading, loggedOut, needsBusiness, ready }

/// App-wide state (provider): session, current user, selected business.
/// Business data itself is fetched per screen from the cloud API.
class AppState extends ChangeNotifier {
  AppState(this.api)
      : auth = AuthService(api),
        businesses = BusinessService(api),
        catalog = CatalogService(api),
        sales = SalesService(api),
        customers = CustomerService(api),
        suppliers = SupplierService(api),
        purchases = PurchaseService(api),
        quotations = QuotationService(api),
        transfers = TransferService(api),
        accounting = AccountingService(api),
        reports = ReportsService(api),
        hrm = HrmService(api),
        loans = LoansService(api),
        assets = AssetsService(api),
        warranties = WarrantyService(api),
        production = ProductionService(api),
        notifications = NotificationsService(api),
        settings = SettingsService(api),
        onlineStore = OnlineStoreService(api),
        ai = AiService(api);

  final ApiClient api;
  final AuthService auth;
  final BusinessService businesses;
  final CatalogService catalog;
  final SalesService sales;
  final CustomerService customers;
  final SupplierService suppliers;
  final PurchaseService purchases;
  final QuotationService quotations;
  final TransferService transfers;
  final AccountingService accounting;
  final ReportsService reports;
  final HrmService hrm;
  final LoansService loans;
  final AssetsService assets;
  final WarrantyService warranties;
  final ProductionService production;
  final NotificationsService notifications;
  final SettingsService settings;
  final OnlineStoreService onlineStore;
  final AiService ai;

  AppPhase phase = AppPhase.loading;
  User? user;
  Business? currentBusiness;
  List<Business> myBusinesses = [];

  String get currency => currentBusiness?.currency ?? "PKR";

  /// Restore session on app start: token -> /auth/me -> businesses ->
  /// previously selected business (or ask the user to pick/create one).
  Future<void> bootstrap() async {
    phase = AppPhase.loading;
    notifyListeners();
    await api.loadSession();
    if (!api.isLoggedIn) {
      phase = AppPhase.loggedOut;
      notifyListeners();
      return;
    }
    try {
      user = await auth.me();
    } on ApiException catch (e) {
      if (e.isUnauthorized && await api.tryRefresh()) {
        try {
          user = await auth.me();
        } catch (_) {
          await _forceLogout();
          return;
        }
      } else {
        await _forceLogout();
        return;
      }
    }
    await _loadBusinesses();
  }

  Future<void> onAuthenticated(User loggedInUser) async {
    user = loggedInUser;
    await _loadBusinesses();
  }

  Future<void> _loadBusinesses() async {
    try {
      myBusinesses = await businesses.myBusinesses();
    } catch (_) {
      myBusinesses = [];
    }
    final savedId = api.businessId;
    Business? selected;
    for (final b in myBusinesses) {
      if (b.id == savedId) selected = b;
    }
    if (selected != null) {
      currentBusiness = selected;
      phase = AppPhase.ready;
    } else if (myBusinesses.length == 1) {
      await selectBusiness(myBusinesses.first, notify: false);
      phase = AppPhase.ready;
    } else {
      currentBusiness = null;
      phase = AppPhase.needsBusiness;
    }
    notifyListeners();
  }

  Future<void> refreshBusinesses() => _loadBusinesses();

  Future<void> selectBusiness(Business business,
      {bool notify = true}) async {
    currentBusiness = business;
    await api.setBusinessId(business.id);
    phase = AppPhase.ready;
    if (notify) notifyListeners();
  }

  /// Reflect a currency change saved in Business settings.
  void updateCurrentBusinessCurrency(String currency) {
    final b = currentBusiness;
    if (b == null || currency.isEmpty || b.currency == currency) return;
    currentBusiness = Business(
      id: b.id,
      name: b.name,
      type: b.type,
      currency: currency,
      role: b.role,
    );
    notifyListeners();
  }

  /// Go back to the business picker (switch business).
  void showBusinessPicker() {
    phase = AppPhase.needsBusiness;
    notifyListeners();
  }

  Future<void> logout() async {
    await auth.logout();
    user = null;
    currentBusiness = null;
    myBusinesses = [];
    phase = AppPhase.loggedOut;
    notifyListeners();
  }

  Future<void> _forceLogout() async {
    await api.clearSession();
    user = null;
    currentBusiness = null;
    phase = AppPhase.loggedOut;
    notifyListeners();
  }
}
