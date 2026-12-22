import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "app.dart";
import "core/api/api_client.dart";
import "core/state/app_state.dart";

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final appState = AppState(ApiClient());
  // Restore saved session (token + selected business) from local storage;
  // business data itself is fetched from the cloud API.
  appState.bootstrap();
  runApp(
    ChangeNotifierProvider<AppState>.value(
      value: appState,
      child: const MultiBusinessPosApp(),
    ),
  );
}
