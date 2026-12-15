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
import 'services/food_search.dart';
import 'services/storage_service.dart';
import 'screens/login_screen.dart';
import 'screens/main_nav_screen.dart';
import 'screens/onboarding_screen.dart';
import 'theme/app_colors.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final foods = await loadFoodCatalog(rootBundle);
  final firebaseReady = await _initFirebaseSafe();
  if (firebaseReady) await _claimLocalData(StorageService(prefs));

  runApp(
    ProviderScope(
      overrides: [
        // Inject the real SharedPreferences instance
        sharedPrefsProvider.overrideWithValue(prefs),
        firebaseReadyProvider.overrideWithValue(firebaseReady),
        foodCatalogProvider.overrideWithValue(foods),
      ],
      child: const CutApp(),
    ),
  );
}

Future<bool> _initFirebaseSafe() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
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
      if (mounted) ref.read(syncProvider.notifier).pull();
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

  Widget _home() {
    if (!ref.watch(onboardingCompleteProvider)) return const OnboardingScreen();
    if (!ref.watch(firebaseReadyProvider) || ref.watch(authBypassProvider)) {
      return const MainNavScreen();
    }

    final accountId = ref.watch(accountProvider);
    return ref.watch(authStateChangesProvider).when(
          data: (user) {
            if (user == null) return const LoginScreen();
            // Signed in, but the account's data is still loading.
            if (user.uid != accountId) return const _SplashGate();
            return const MainNavScreen();
          },
          loading: () => const _SplashGate(),
          error: (_, __) => const LoginScreen(),
        );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cut',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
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
      ),
      home: _home(),
    );
  }
}

class _SplashGate extends StatelessWidget {
  const _SplashGate();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 132,
              height: 132,
              child: Image(
                image: AssetImage('assets/logo/Gemini_Generated_Image_nd1wcund1wcund1w.png'),
                fit: BoxFit.contain,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'CUT',
              style: TextStyle(
                fontFamily: 'BebasNeue',
                color: AppColors.accent,
                fontSize: 38,
                letterSpacing: 1.6,
              ),
            ),
            SizedBox(height: 8),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                color: AppColors.accent,
                strokeWidth: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
