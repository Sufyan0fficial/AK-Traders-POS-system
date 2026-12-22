import "package:flutter/foundation.dart";

/// App-wide configuration.
///
/// The API base URL can be overridden at build/run time:
///   flutter run --dart-define=API_BASE_URL=https://api.example.com/api/v1
///
/// On web (no override) the API is same-origin: the backend serves the
/// web build and /api/v1 together. Default otherwise targets the Android
/// emulator host loopback (10.0.2.2) where a locally running backend on
/// port 3000 is reachable.
class AppConfig {
  static const String _envApiBaseUrl = String.fromEnvironment("API_BASE_URL");

  static String get apiBaseUrl {
    if (_envApiBaseUrl.isNotEmpty) return _envApiBaseUrl;
    if (kIsWeb) return "${Uri.base.origin}/api/v1";
    return "http://10.0.2.2:3000/api/v1";
  }

  static const Duration requestTimeout = Duration(seconds: 30);
}
