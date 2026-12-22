import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "core/state/app_state.dart";
import "core/theme/app_theme.dart";
import "features/auth/login_screen.dart";
import "features/business/business_screen.dart";
import "features/shell/home_shell.dart";
import "shared/widgets/widgets.dart";

class MultiBusinessPosApp extends StatelessWidget {
  const MultiBusinessPosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Multi Business POS",
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const _Root(),
    );
  }
}

/// Routes by app phase: loading → login → business picker → home shell.
class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final phase = context.watch<AppState>().phase;
    switch (phase) {
      case AppPhase.loading:
        return const Scaffold(
          body: LoadingView(message: "Restoring your session…"),
        );
      case AppPhase.loggedOut:
        return const LoginScreen();
      case AppPhase.needsBusiness:
        return const BusinessScreen();
      case AppPhase.ready:
        return const HomeShell();
    }
  }
}
