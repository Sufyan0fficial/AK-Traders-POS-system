import "package:flutter/foundation.dart";

/// App-wide configuration.
///
/// The API base URL can be overridden at build/run time:
///   flutter run --dart-define=API_BASE_URL=https://api.example.com/api/v1
///
/// On web (no override) the API is same-origin: the backend serves the
/// web build and /api/v1 together. Mobile/desktop builds default to the
/// live deployed API so the APK works out of the box; override with
/// --dart-define=API_BASE_URL=http://10.0.2.2:3210/api/v1 for local dev.
class AppConfig {
  static const String _envApiBaseUrl = String.fromEnvironment("API_BASE_URL");

  static String get apiBaseUrl {
    if (_envApiBaseUrl.isNotEmpty) return _envApiBaseUrl;
    if (kIsWeb) return "${Uri.base.origin}/api/v1";
    return "https://ak-traders-pos-system.onrender.com/api/v1";
  }

  static const Duration requestTimeout = Duration(seconds: 90);
}
