import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'data/repository.dart';
import 'push.dart';
import 'screens/welcome.dart';
import 'screens/login.dart';
import 'screens/parent_shell.dart';
import 'screens/driver_trip.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initRepository();
  // Brand (name + colors) from the school dashboard settings; keeps defaults on failure.
  if (!repo.isDemo) await loadBrand();
  runApp(const MasarApp());
  // After first frame, start push (asks permission and saves the device token). No-op in demo mode.
  if (!repo.isDemo) Push.start();
}

class MasarApp extends StatelessWidget {
  const MasarApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: brandVersion,
        builder: (context, _, __) => _app(),
      );

  Widget _app() => MaterialApp(
        title: brandName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: _home(),
      );
}

/// Preview helper: ?screen=parent|alerts|children|driver opens that screen directly.
Widget _home() {
  switch (Uri.base.queryParameters['screen']) {
    case 'parent':
      return const ParentShell();
    case 'alerts':
      return const ParentShell(initial: 1);
    case 'children':
      return const ParentShell(initial: 2);
    case 'login':
      return LoginScreen(role: Role.parent, next: () => const ParentShell());
    case 'driver':
      return const DriverTripScreen();
  }
  return const WelcomeScreen();
}
