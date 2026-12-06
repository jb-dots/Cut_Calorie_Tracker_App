// lib/main.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'providers/calorie_provider.dart';
import 'services/cloud_sync_service.dart';
import 'services/storage_service.dart';
import 'screens/login_screen.dart';
import 'screens/main_nav_screen.dart';
import 'screens/onboarding_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize SharedPreferences before the app starts
  final prefs = await SharedPreferences.getInstance();
  final firebaseReady = await _initFirebaseSafe();
  await _restoreCloudDataSafe(prefs, firebaseReady);

  runApp(
    ProviderScope(
      overrides: [
        // Inject the real SharedPreferences instance
        sharedPrefsProvider.overrideWithValue(prefs),
        firebaseReadyProvider.overrideWithValue(firebaseReady),
      ],
      child: const CutApp(),
    ),
  );
}

Future<void> _restoreCloudDataSafe(
  SharedPreferences prefs,
  bool firebaseReady,
) async {
  if (!firebaseReady) return;

  try {
    final storage = StorageService(prefs);
    final sync = CloudSyncService(FirebaseFirestore.instance, storage);
    final userId = FirebaseAuth.instance.currentUser?.uid;
    await sync.pullUserDataToLocal(userId: userId);
  } catch (_) {
    // Keep local-first behavior if restore fails.
  }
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

class CutApp extends ConsumerWidget {
  const CutApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnboardingComplete = ref.watch(onboardingCompleteProvider);
    final firebaseReady = ref.watch(firebaseReadyProvider);
    final authBypass = ref.watch(authBypassProvider);
    final authState = ref.watch(authStateChangesProvider);

    Widget home;
    if (!isOnboardingComplete) {
      home = const OnboardingScreen();
    } else if (!firebaseReady || authBypass) {
      home = const MainNavScreen();
    } else {
      home = authState.when(
        data: (user) => user == null ? const LoginScreen() : const MainNavScreen(),
        loading: () => const _SplashGate(),
        error: (_, __) => const LoginScreen(),
      );
    }

    return MaterialApp(
      title: 'Cut',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0E0E0E),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFC8F135),
          surface: Color(0xFF171717),
        ),
        fontFamily: 'DMSans',
        snackBarTheme: const SnackBarThemeData(
          contentTextStyle: TextStyle(color: Color(0xFF0E0E0E)),
        ),
      ),
      home: home,
    );
  }
}

class _SplashGate extends StatelessWidget {
  const _SplashGate();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF0E0E0E),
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
                color: Color(0xFFC8F135),
                fontSize: 38,
                letterSpacing: 1.6,
              ),
            ),
            SizedBox(height: 8),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                color: Color(0xFFC8F135),
                strokeWidth: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
