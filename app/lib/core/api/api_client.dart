import "dart:async";
import "dart:convert";

import "package:http/http.dart" as http;
import "package:shared_preferences/shared_preferences.dart";

import "../config.dart";

/// Error surfaced to the UI with a human-readable message.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;

  const ApiException(this.message, {this.statusCode, this.code});

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// REST client for the POS backend (contract: docs/API_DOCUMENTATION.md).
///
/// - Base URL from [AppConfig.apiBaseUrl] (/api/v1).
/// - Sends `Authorization: Bearer <accessToken>` when logged in.
/// - Sends `X-Business-Id` when a business is selected (tenant context;
///   the backend still validates membership + permission server-side).
/// - Persists tokens + selected business in shared_preferences so login
///   survives app restarts; data itself is restored from the cloud.
/// - Unwraps `{ data: ... }` envelopes and parses
///   `{ error: { code, message } }` failures.
class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  String? _accessToken;
  String? _refreshToken;
  String? _businessId;

  static const _kAccess = "access_token";
  static const _kRefresh = "refresh_token";
  static const _kBusiness = "business_id";

  bool get isLoggedIn => _accessToken != null && _accessToken!.isNotEmpty;
  String? get businessId => _businessId;

  Future<void> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString(_kAccess);
    _refreshToken = prefs.getString(_kRefresh);
    _businessId = prefs.getString(_kBusiness);
  }

  Future<void> saveTokens({
    required String accessToken,
    String? refreshToken,
  }) async {
    _accessToken = accessToken;
    if (refreshToken != null) _refreshToken = refreshToken;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAccess, accessToken);
    if (refreshToken != null) await prefs.setString(_kRefresh, refreshToken);
  }

  Future<void> setBusinessId(String? id) async {
    _businessId = id;
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_kBusiness);
    } else {
      await prefs.setString(_kBusiness, id);
    }
  }

  Future<void> clearSession() async {
    _accessToken = null;
    _refreshToken = null;
    _businessId = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kAccess);
    await prefs.remove(_kRefresh);
    await prefs.remove(_kBusiness);
  }

  Map<String, String> _headers({bool businessScoped = true}) => {
        "Content-Type": "application/json",
        "Accept": "application/json",
        if (isLoggedIn) "Authorization": "Bearer $_accessToken",
        if (businessScoped && _businessId != null)
          "X-Business-Id": _businessId!,
      };

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = AppConfig.apiBaseUrl.replaceAll(RegExp(r"/+$"), "");
    final p = path.startsWith("/") ? path : "/$path";
    return Uri.parse("$base$p").replace(queryParameters: query);
  }

  Future<dynamic> get(String path,
          {Map<String, String>? query, bool businessScoped = true}) =>
      _send(() => _client.get(_uri(path, query),
          headers: _headers(businessScoped: businessScoped)));

  Future<dynamic> post(String path,
          {Object? body, bool businessScoped = true}) =>
      _send(() => _client.post(_uri(path),
          headers: _headers(businessScoped: businessScoped),
          body: jsonEncode(body ?? {})));

  Future<dynamic> patch(String path,
          {Object? body, bool businessScoped = true}) =>
      _send(() => _client.patch(_uri(path),
          headers: _headers(businessScoped: businessScoped),
          body: jsonEncode(body ?? {})));

  /// GET a plain-text response (e.g. thermal receipt). Returns the
  /// raw body on success; throws [ApiException] otherwise.
  Future<String> getText(String path,
      {Map<String, String>? query, bool businessScoped = true}) async {
    http.Response res;
    try {
      res = await _client
          .get(_uri(path, query),
              headers: _headers(businessScoped: businessScoped))
          .timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw const ApiException(
          "Request timed out. Check your connection and try again.");
    } catch (_) {
      throw const ApiException(
          "Cannot reach the server. Check your connection and the API URL.");
    }
    if (res.statusCode == 401 && await _refreshOnce()) {
      return getText(path, query: query, businessScoped: businessScoped);
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return res.body;
    throw ApiException("Something went wrong (${res.statusCode}).",
        statusCode: res.statusCode);
  }

  Future<dynamic> delete(String path, {bool businessScoped = true}) =>
      _send(() => _client.delete(_uri(path),
          headers: _headers(businessScoped: businessScoped)));

  Future<dynamic> _send(Future<http.Response> Function() run,
      {bool allowRefreshRetry = true}) async {
    http.Response res;
    try {
      res = await run().timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw const ApiException(
          "Request timed out. Check your connection and try again.");
    } catch (_) {
      throw const ApiException(
          "Cannot reach the server. Check your connection and the API URL.");
    }

    // Access tokens are short-lived (15 min). On 401, transparently
    // refresh once and retry the original request instead of surfacing
    // "Session expired" — that only shows when refresh truly fails.
    if (res.statusCode == 401 && allowRefreshRetry && await _refreshOnce()) {
      return _send(run, allowRefreshRetry: false);
    }

    dynamic decoded;
    if (res.body.isNotEmpty) {
      try {
        decoded = jsonDecode(res.body);
      } catch (_) {
        decoded = null;
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (decoded is Map<String, dynamic> && decoded.containsKey("data")) {
        return decoded["data"];
      }
      return decoded;
    }

    String message = "Something went wrong (${res.statusCode}).";
    String? code;
    if (decoded is Map<String, dynamic>) {
      final err = decoded["error"];
      if (err is Map) {
        message = err["message"]?.toString() ?? message;
        code = err["code"]?.toString();
      } else if (decoded["message"] != null) {
        message = decoded["message"].toString();
      }
    }
    if (res.statusCode == 401) {
      message = "Session expired. Please log in again.";
    }
    throw ApiException(message, statusCode: res.statusCode, code: code);
  }

  /// Try to refresh the access token. Returns false when refresh is not
  /// possible (caller should send the user back to login).
  Future<bool>? _refreshInFlight;

  /// Single-flight refresh: parallel 401s share one refresh call
  /// (refresh tokens rotate, so concurrent refreshes would invalidate
  /// each other).
  Future<bool> _refreshOnce() {
    return _refreshInFlight ??= tryRefresh().whenComplete(() {
      _refreshInFlight = null;
    });
  }

  Future<bool> tryRefresh() async {
    if (_refreshToken == null || _refreshToken!.isEmpty) return false;
    try {
      final res = await _client
          .post(_uri("/auth/refresh"),
              headers: const {
                "Content-Type": "application/json",
                "Accept": "application/json",
              },
              body: jsonEncode({"refreshToken": _refreshToken}))
          .timeout(AppConfig.requestTimeout);
      if (res.statusCode < 200 || res.statusCode >= 300) return false;
      final map = _asMap(jsonDecode(res.body));
      final access = map["accessToken"]?.toString();
      if (access == null || access.isEmpty) return false;
      await saveTokens(
        accessToken: access,
        refreshToken: map["refreshToken"]?.toString(),
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// Coerce decoded JSON into a string-keyed map (empty map otherwise).
Map<String, dynamic> asMap(dynamic v) =>
    v is Map ? v.map((k, value) => MapEntry(k.toString(), value)) : {};

Map<String, dynamic> _asMap(dynamic v) => asMap(v);

/// Coerce decoded JSON into a list of maps. Accepts a bare list or an
/// object wrapping one under a common key (items/results/...).
List<Map<String, dynamic>> asMapList(dynamic v) {
  if (v is List) return v.map(asMap).toList();
  if (v is Map) {
    for (final key in ["items", "results", "rows", "entries"]) {
      if (v[key] is List) return (v[key] as List).map(asMap).toList();
    }
  }
  return [];
}
