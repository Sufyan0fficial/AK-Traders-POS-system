/// App-wide configuration.
///
/// The API base URL can be overridden at build/run time:
///   flutter run --dart-define=API_BASE_URL=https://api.example.com/api/v1
///
/// Default targets the Android emulator host loopback (10.0.2.2) where a
/// locally running backend on port 3000 is reachable. For a physical
/// device use your machine's LAN IP via --dart-define.
class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    "API_BASE_URL",
    defaultValue: "http://10.0.2.2:3000/api/v1",
  );

  static const Duration requestTimeout = Duration(seconds: 30);
}
