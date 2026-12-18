import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'add_food_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'workout_screen.dart';
import '../providers/account_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/sign_in_prompt.dart';

/// Position of the Workout tab.
const _workoutTab = 2;

class MainNavScreen extends ConsumerStatefulWidget {
  const MainNavScreen({super.key});

  @override
  ConsumerState<MainNavScreen> createState() => _MainNavScreenState();
}

class _MainNavScreenState extends ConsumerState<MainNavScreen> {
  late final PageController _pageController;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// Workouts need an account. Guests keep the rest of the app. Without
  /// Firebase nobody can sign in, so nothing is locked then.
  bool _isLocked(int index) =>
      index == _workoutTab &&
      ref.read(firebaseReadyProvider) &&
      ref.read(accountProvider) == null;

  /// Offers sign-in. Returns true if the user is now signed in. Choosing the
  /// sign-in page replaces the app with it, so that also returns false.
  Future<bool> _askToSignIn() async {
    final choice = await showSignInPrompt(context, feature: 'workouts');
    if (choice == SignInChoice.signInPage && mounted) {
      await ref.read(accountProvider.notifier).showSignIn();
    }
    return choice == SignInChoice.signedIn;
  }

  Future<void> _onTap(int index) async {
    if (_isLocked(index) && !await _askToSignIn()) return;
    if (!mounted) return;
    setState(() => _index = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  /// Swiping can reach a locked tab too: ask, then go back to where they were.
  Future<void> _onPageChanged(int index) async {
    if (!_isLocked(index)) return setState(() => _index = index);

    final signedIn = await _askToSignIn();
    if (!mounted) return;
    if (signedIn) return setState(() => _index = index);
    await _pageController.animateToPage(
      _index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController,
        onPageChanged: _onPageChanged,
        children: [
          HomeScreen(onAddFood: () => _onTap(1)),
          const AddFoodScreen(),
          const WorkoutScreen(),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: _onTap,
        backgroundColor: const Color(0xFF121212),
        selectedItemColor: AppColors.accent,
        unselectedItemColor: AppColors.muted,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_circle_outline),
            activeIcon: Icon(Icons.add_circle),
            label: 'Add',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.fitness_center_outlined),
            activeIcon: Icon(Icons.fitness_center),
            label: 'Workout',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
