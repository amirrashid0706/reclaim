import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme.dart';
import 'core/providers/settings_provider.dart';
import 'core/providers/stats_provider.dart';
import 'core/services/app_background_service.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/onboarding/splash_screen.dart';
import 'features/home/home_screen.dart';
import 'features/lock/lock_screen.dart';
import 'features/settings/select_apps_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// MethodChannel used to check if LockActivity forwarded a "show_lock" signal.
const _overlayChannel = MethodChannel('reclaim/overlay');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final bool onboardingComplete = prefs.getBool('onboarding_complete') ?? false;

  String initialRoute = '/splash';

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProxyProvider<SettingsProvider, StatsProvider>(
          create: (context) => StatsProvider(
            Provider.of<SettingsProvider>(context, listen: false),
          ),
          update: (context, settings, previous) => previous!..refresh(),
        ),
        ProxyProvider<SettingsProvider, AppBackgroundService>(
          lazy: false,
          update: (context, settings, previous) {
            final service = previous ?? AppBackgroundService(settings, navigatorKey);
            service.startMonitoring();
            // Trigger an immediate check whenever settings change (e.g. extension added)
            service.updateBlockedList();
            return service;
          },
          dispose: (_, service) => service.stopMonitoring(),
        ),
      ],
      child: ReclaimApp(
        initialRoute: initialRoute,
      ),
    ),
  );
}

class ReclaimApp extends StatefulWidget {
  final String initialRoute;
  const ReclaimApp({super.key, required this.initialRoute});

  @override
  State<ReclaimApp> createState() => _ReclaimAppState();
}

class _ReclaimAppState extends State<ReclaimApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Check on cold start whether LockActivity signalled us
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkPendingLock());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Called whenever the app is resumed (comes back to foreground).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPendingLock();
    }
  }

  /// Polls native side for the pending lock flag set by LockActivity.
  Future<void> _checkPendingLock() async {
    try {
      final bool pending =
          await _overlayChannel.invokeMethod<bool>('hasPendingLock') ?? false;
      if (pending && !LockScreen.isShown) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => const LockScreen()),
        );
      }
    } catch (_) {
      // Channel not yet ready on first frame — ignore.
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);

    return MaterialApp(
      title: 'Reclaim',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      themeMode: settings.themeMode,
      theme: ReclaimTheme.lightTheme,
      darkTheme: ReclaimTheme.darkTheme,
      initialRoute: widget.initialRoute,
      routes: {
        '/splash': (context) => const SplashScreen(),
        '/onboarding': (context) => const OnboardingScreen(),
        '/home': (context) => const HomeScreen(),
        '/select-apps': (context) => const SelectAppsScreen(),
        '/lock': (context) => const LockScreen(),
      },
    );
  }
}
