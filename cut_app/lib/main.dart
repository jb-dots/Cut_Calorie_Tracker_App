// lib/main.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'providers/account_provider.dart';
import 'providers/calorie_provider.dart';
import 'providers/food_provider.dart';
import 'providers/reminder_provider.dart';
import 'services/notification_service.dart';
import 'services/food_search.dart';
import 'services/storage_service.dart';
import 'screens/login_screen.dart';
import 'screens/main_nav_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/register_screen.dart';
import 'screens/splash_screen.dart';
import 'theme/app_colors.dart';
import 'widgets/cut_logo.dart';

void main() {
  // Keep the system's launch screen up until the logo is ready; otherwise it
  // blinks when the loading page takes over.
  final binding = WidgetsFlutterBinding.ensureInitialized()..deferFirstFrame();
  CutLogo.preload().whenComplete(binding.allowFirstFrame);
  runApp(const StartupApp(load: _loadApp));
}

/// Everything the app needs before its first real page.
Future<List<Override>> _loadApp() async {
  final prefs = await SharedPreferences.getInstance();
  final foods = await loadFoodCatalog(rootBundle);
  final firebaseReady = await _initFirebaseSafe();
  if (firebaseReady) await _claimLocalData(StorageService(prefs));
  final notifications = await _initNotifications();

  return [
    // Inject the real SharedPreferences instance
    sharedPrefsProvider.overrideWithValue(prefs),
    firebaseReadyProvider.overrideWithValue(firebaseReady),
    foodCatalogProvider.overrideWithValue(foods),
    notificationsProvider.overrideWithValue(notifications),
  ];
}

/// The app works without notifications, so this never stops it from starting.
Future<AppNotifications> _initNotifications() async {
  try {
    return await LocalNotifications.create().timeout(
      const Duration(seconds: 10),
    );
  } catch (_) {
    return const NoopNotifications();
  }
}

Future<bool> _initFirebaseSafe() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 10));
    return true;
  } catch (_) {
    return false;
  }
}

/// Older versions did not record which account the local data belongs to.
/// If someone is already signed in at startup, it is theirs.
Future<void> _claimLocalData(StorageService storage) async {
  final userId = FirebaseAuth.instance.currentUser?.uid;
  if (userId == null || storage.owner == userId) return;
  if (storage.owner != null) await storage.clearUserData();
  await storage.saveOwner(userId);
}

/// Shows the loading page until [load] is done, then fades into the app.
class StartupApp extends StatefulWidget {
  final Future<List<Override>> Function() load;

  const StartupApp({super.key, required this.load});

  @override
  State<StartupApp> createState() => _StartupAppState();
}

class _StartupAppState extends State<StartupApp> {
  /// One turn of the ring, so that a fast start does not just flicker.
  static const _minimumTime = Duration(milliseconds: 1200);

  List<Override>? _overrides;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (overrides, _) =
          await (widget.load(), Future<void>.delayed(_minimumTime)).wait;
      if (mounted) setState(() => _overrides = overrides);
    } catch (e) {
      debugPrint('Startup failed: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  void _retry() {
    setState(() => _failed = false);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final overrides = _overrides;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: overrides == null
            ? MaterialApp(
                title: 'Cut',
                debugShowCheckedModeBanner: false,
                theme: _theme,
                home: SplashScreen(onRetry: _failed ? _retry : null),
              )
            : ProviderScope(overrides: overrides, child: const CutApp()),
      ),
    );
  }
}

class CutApp extends ConsumerStatefulWidget {
  const CutApp({super.key});

  @override
  ConsumerState<CutApp> createState() => _CutAppState();
}

class _CutAppState extends ConsumerState<CutApp> with WidgetsBindingObserver {
  Timer? _midnightTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
    // After the first frame, so a slow connection never delays the app.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(syncProvider.notifier).pull();
      ref.read(reminderProvider.notifier).apply();
    });
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Timers do not run while the phone sleeps.
    ref.read(currentDayProvider.notifier).refresh();
    _scheduleMidnight();
    ref.read(syncProvider.notifier).request();
  }

  void _scheduleMidnight() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(
      midnight.difference(now) + const Duration(seconds: 1),
      () {
        ref.read(currentDayProvider.notifier).refresh();
        _scheduleMidnight();
      },
    );
  }

  /// New users: setup questions, then registration, then the app.
  Widget _home() {
    if (ref.watch(firebaseReadyProvider) && !ref.watch(authBypassProvider)) {
      final auth = ref.watch(authStateChangesProvider);
      if (auth.isLoading) return const SplashScreen();

      final user = auth.valueOrNull;
      if (user == null) {
        return switch (ref.watch(authPageProvider)) {
          AuthPage.setup => const OnboardingScreen(),
          AuthPage.register => const RegisterScreen(),
          AuthPage.signIn => const LoginScreen(),
        };
      }
      // Signed in, but the account's data is still loading.
      if (user.uid != ref.watch(accountProvider)) return const SplashScreen();
    }
    // Guests and accounts that do not have a profile yet.
    if (!ref.watch(onboardingCompleteProvider)) return const OnboardingScreen();
    return const MainNavScreen();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cut',
      debugShowCheckedModeBanner: false,
      theme: _theme,
      home: _home(),
    );
  }
}

final _theme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: AppColors.background,
  colorScheme: const ColorScheme.dark(
    primary: AppColors.accent,
    surface: AppColors.surface,
  ),
  fontFamily: 'DMSans',
  snackBarTheme: const SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: AppColors.accent,
    actionTextColor: AppColors.background,
    contentTextStyle: TextStyle(
      fontFamily: 'DMSans',
      color: AppColors.background,
    ),
  ),
);
