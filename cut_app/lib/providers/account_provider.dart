import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/cloud_data.dart';
import '../services/cloud_sync_service.dart';
import '../services/storage_service.dart';
import 'calorie_provider.dart';
import 'food_provider.dart';
import 'progress_provider.dart';
import 'workout_provider.dart';

const _cloudTimeout = Duration(seconds: 15);

/// How long a sign-in step may take once the user has picked an account, so
/// that a weak connection ends in a message and not an endless spinner.
const _signInTimeout = Duration(seconds: 20);

/// The Google account picker waits for the user, so it gets longer.
const _pickerTimeout = Duration(minutes: 2);

final firebaseReadyProvider = Provider<bool>((ref) => false);

/// What to do with data logged as a guest when the account already has data.
enum GuestDataChoice {
  /// Delete the guest data and keep only the account's.
  useAccount,

  /// Combine the two.
  combine,
}

/// Asks the user; null means they cancelled.
typedef GuestDataPrompt = Future<GuestDataChoice?> Function();

/// The user backed out of signing in when asked about their guest data.
class SignInCancelled implements Exception {}

final firebaseAuthProvider = Provider<FirebaseAuth?>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return null;
  return FirebaseAuth.instance;
});

final authStateChangesProvider = StreamProvider<User?>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  if (auth == null) return const Stream.empty();
  return auth.authStateChanges();
});

/// Accounts that are admins. Only the app checks this for now: no
/// Firestore rule gives admins extra access. If one ever does, check the
/// same things in the rule (verified email, Google sign-in) and keep the two
/// lists in step.
const _adminEmails = {'dutarojohnbenedic@gmail.com'};

/// Admins must have signed in with Google and have a verified email. Anyone
/// can register an email and password under an address they do not own, so
/// the address alone proves nothing.
bool isAdminUser(User? user) {
  final email = user?.email?.toLowerCase();
  return user != null &&
      email != null &&
      _adminEmails.contains(email) &&
      user.emailVerified &&
      user.providerData.any((info) => info.providerId == 'google.com');
}

final isAdminProvider = Provider<bool>(
  (ref) => isAdminUser(ref.watch(authStateChangesProvider).valueOrNull),
);

final cloudSyncServiceProvider = Provider<CloudSyncService?>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return null;
  return CloudSyncService(FirebaseFirestore.instance);
});

// ---------------------------------------------------------------------------
// Sync — runs in the background; the UI never waits for it
// ---------------------------------------------------------------------------

enum SyncStatus { idle, syncing, synced, failed }

class SyncNotifier extends Notifier<SyncStatus> {
  Future<bool>? _running;
  bool _pending = false;

  @override
  SyncStatus build() => SyncStatus.idle;

  /// Uploads unsynced changes without making the caller wait.
  void request() => unawaited(push());

  /// Uploads unsynced changes. Returns false if something is not backed up.
  Future<bool> push() {
    _pending = true;
    return _running ??= _pushPending().whenComplete(() => _running = null);
  }

  Future<bool> _pushPending() async {
    var ok = true;
    while (_pending && ok) {
      _pending = false;
      ok = await _pushOnce();
    }
    return ok;
  }

  Future<bool> _pushOnce() async {
    final cloud = ref.read(cloudSyncServiceProvider);
    final userId = ref.read(accountProvider);
    // Guests stay on the device.
    if (cloud == null || userId == null) return true;

    final storage = ref.read(storageServiceProvider);
    if (!storage.hasUnsyncedChanges) return true;

    state = SyncStatus.syncing;
    // Food and workouts are uploaded on their own, so that trouble with one
    // never keeps the other from being backed up.
    // They run side by side, so a slow connection waits once, not twice.
    final results = await Future.wait([
      if (storage.hasUnsyncedMain) _pushMain(cloud, userId, storage),
      if (storage.hasUnsyncedWorkouts) _pushWorkouts(cloud, userId, storage),
    ]);
    final ok = results.every((done) => done);
    state = ok ? SyncStatus.synced : SyncStatus.failed;
    return ok;
  }

  Future<bool> _pushMain(
    CloudSyncService cloud,
    String userId,
    StorageService storage,
  ) async {
    final days = storage.loadUnsyncedDays();
    final foods = storage.loadUnsyncedFoods();
    final profile = storage.isProfileUnsynced
        ? storage.loadProfile(kDefaultUserProfile)
        : null;
    try {
      // Offline, Firestore never reports back, hence the timeout.
      await cloud
          .push(userId, profile: profile, days: days, foods: foods)
          .timeout(_cloudTimeout);
      if (ref.read(accountProvider) == userId) {
        await storage.markSynced(days: days, foods: foods, profile: profile);
      }
      return true;
    } catch (e) {
      debugPrint('Could not back up food and profile: $e');
      return false;
    }
  }

  Future<bool> _pushWorkouts(
    CloudSyncService cloud,
    String userId,
    StorageService storage,
  ) async {
    final routine = storage.loadUnsyncedRoutine();
    final sessions = storage.loadUnsyncedSessions();
    try {
      await cloud
          .pushWorkouts(userId, routine: routine, sessions: sessions)
          .timeout(_cloudTimeout);
      if (ref.read(accountProvider) == userId) {
        await storage.markWorkoutsSynced(routine: routine, sessions: sessions);
      }
      return true;
    } catch (e) {
      debugPrint('Could not back up workouts: $e');
      return false;
    }
  }

  /// Downloads changes made on other devices, then uploads local ones.
  Future<void> pull() async {
    final cloud = ref.read(cloudSyncServiceProvider);
    final userId = ref.read(accountProvider);
    if (cloud == null || userId == null) return;

    try {
      final data = await cloud.fetch(userId).timeout(_cloudTimeout);
      if (ref.read(accountProvider) != userId) return;
      await ref
          .read(storageServiceProvider)
          .mergeCloud(data ?? const CloudData(), adopting: false);
      _reloadLocalData(ref);
      state = SyncStatus.synced;
    } catch (_) {
      state = SyncStatus.failed;
      return;
    }
    await push();
  }
}

final syncProvider =
    NotifierProvider<SyncNotifier, SyncStatus>(SyncNotifier.new);

void _reloadLocalData(Ref ref) {
  ref.invalidate(userProfileProvider);
  ref.invalidate(foodLogProvider);
  ref.invalidate(waterIntakeProvider);
  ref.invalidate(weighInsProvider);
  ref.invalidate(userFoodsProvider);
  ref.invalidate(routineProvider);
  ref.invalidate(sessionsProvider);
}

// ---------------------------------------------------------------------------
// Account — the user id that owns the data on this device (null = guest)
// ---------------------------------------------------------------------------

class AccountLoadException implements Exception {}

/// The user closed the Google account picker.
class _GoogleSignInClosed implements Exception {}

enum AuthPage { setup, register, signIn }

/// Which page signed-out users see. New users answer the setup questions, then
/// register to save them. After signing out there is no profile left on the
/// device, so that leads to sign-in.
final authPageProvider = StateProvider<AuthPage>((ref) {
  if (!ref.read(onboardingCompleteProvider)) return AuthPage.setup;
  return ref.read(storageServiceProvider).hasProfile
      ? AuthPage.register
      : AuthPage.signIn;
});

class AccountNotifier extends Notifier<String?> {
  @override
  String? build() => ref.read(storageServiceProvider).owner;

  Future<void> signInWithEmail(
    String email,
    String password, {
    required bool register,
    GuestDataPrompt? onGuestDataConflict,
  }) async {
    final auth = ref.read(firebaseAuthProvider)!;
    final credential = await (register
            ? auth.createUserWithEmailAndPassword(
                email: email, password: password)
            : auth.signInWithEmailAndPassword(email: email, password: password))
        .timeout(_signInTimeout);
    await _connectOrSignOut(
      auth,
      credential,
      isNew: register,
      onGuestDataConflict: onGuestDataConflict,
    );
  }

  /// Succeeds even if [email] has no account, so that nobody can use this to
  /// find out who has one.
  Future<void> sendPasswordReset(String email) async {
    try {
      await ref
          .read(firebaseAuthProvider)!
          .sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      if (e.code != 'user-not-found') rethrow;
    }
  }

  /// Does nothing if the user closes the Google account picker.
  Future<void> signInWithGoogle({GuestDataPrompt? onGuestDataConflict}) async {
    final auth = ref.read(firebaseAuthProvider)!;
    final UserCredential credential;
    try {
      credential = kIsWeb
          // The browser has its own Google popup, which needs no client id.
          ? await auth.signInWithPopup(GoogleAuthProvider())
          : await _signInWithGoogleApp(auth);
    } on _GoogleSignInClosed {
      return;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request') {
        return;
      }
      rethrow;
    }
    await _connectOrSignOut(
      auth,
      credential,
      isNew: credential.additionalUserInfo?.isNewUser ?? false,
      onGuestDataConflict: onGuestDataConflict,
    );
  }

  Future<UserCredential> _signInWithGoogleApp(FirebaseAuth auth) async {
    final google = GoogleSignIn();
    try {
      // Forget the last account, so that the chooser always opens and lets the
      // user pick another one. Without this Google may reuse the old account.
      await google.signOut().timeout(const Duration(seconds: 5));
    } catch (_) {
      // Nothing to forget, or not available; the chooser still opens.
    }
    final account = await google.signIn().timeout(_pickerTimeout);
    if (account == null) throw _GoogleSignInClosed();

    final tokens = await account.authentication.timeout(_signInTimeout);
    return auth
        .signInWithCredential(
          GoogleAuthProvider.credential(
            accessToken: tokens.accessToken,
            idToken: tokens.idToken,
          ),
        )
        .timeout(_signInTimeout);
  }

  Future<void> _connectOrSignOut(
    FirebaseAuth auth,
    UserCredential credential, {
    required bool isNew,
    GuestDataPrompt? onGuestDataConflict,
  }) async {
    try {
      await connect(
        credential.user!.uid,
        isNew: isNew,
        onGuestDataConflict: onGuestDataConflict,
      );
    } on SignInCancelled {
      // Nothing was changed on the device; just leave the account again.
      await auth.signOut();
      if (!kIsWeb) {
        try {
          await GoogleSignIn().signOut();
        } catch (_) {}
      }
    } catch (e, stack) {
      // The user only sees a general message; the cause goes to the console.
      debugPrint('Account load failed: $e\n$stack');
      await auth.signOut();
      throw AccountLoadException();
    }
  }

  /// Links this device to [userId]: guest data joins the account, while data
  /// left by a different account is removed first.
  ///
  /// A new account ([isNew]) has nothing to download, so registering does not
  /// depend on the database being reachable.
  ///
  /// If the account already has data and the device holds data logged as a
  /// guest, [onGuestDataConflict] decides which one is kept. Without it the
  /// two are combined.
  Future<void> connect(
    String userId, {
    bool isNew = false,
    GuestDataPrompt? onGuestDataConflict,
  }) async {
    final storage = ref.read(storageServiceProvider);
    final data = isNew
        ? null
        : await ref
            .read(cloudSyncServiceProvider)!
            .fetch(userId)
            .timeout(_cloudTimeout);

    final previous = storage.owner;
    var clear = previous != null && previous != userId;

    // The account's workouts could not be read, so we cannot tell what is in
    // them. Uploading this device's workouts now could overwrite them.
    if (data != null &&
        data.workouts == null &&
        previous != userId &&
        storage.hasWorkoutData) {
      throw Exception('The account workouts could not be read');
    }

    if (previous == null &&
        data != null &&
        data.hasContent &&
        storage.hasLoggedData &&
        onGuestDataConflict != null) {
      final choice = await onGuestDataConflict();
      if (choice == null) throw SignInCancelled();
      clear = choice == GuestDataChoice.useAccount;
    }
    if (clear) await storage.clearUserData();
    await storage.mergeCloud(
      data ?? const CloudData(),
      adopting: previous != userId,
    );
    await storage.saveOwner(userId);

    _reloadLocalData(ref);
    // A brand-new account without a profile still has to do the setup.
    await ref
        .read(onboardingCompleteProvider.notifier)
        .setCompleted(storage.hasProfile);
    await ref.read(authBypassProvider.notifier).setBypassed(false);
    state = userId;
    ref.read(syncProvider.notifier).request();
  }

  Future<void> signOut() async {
    await ref.read(firebaseAuthProvider)?.signOut();
    if (!kIsWeb) {
      try {
        // Otherwise Google silently picks the same account next time.
        await GoogleSignIn().signOut();
      } catch (_) {
        // Not available on every platform.
      }
    }
    await _clear();
    await showSignIn();
  }

  /// Leaves guest mode and brings up the sign-in page.
  Future<void> showSignIn() async {
    ref.read(authPageProvider.notifier).state = AuthPage.signIn;
    await ref.read(authBypassProvider.notifier).setBypassed(false);
  }

  Future<void> continueAsGuest() async {
    final storage = ref.read(storageServiceProvider);
    if (storage.owner != null) await _clear();
    await ref.read(authBypassProvider.notifier).setBypassed(true);
    if (!storage.hasProfile) {
      await ref.read(onboardingCompleteProvider.notifier).setCompleted(false);
    }
  }

  Future<void> _clear() async {
    await ref.read(storageServiceProvider).clearUserData();
    state = null;
    _reloadLocalData(ref);
    ref.invalidate(syncProvider);
  }
}

final accountProvider =
    NotifierProvider<AccountNotifier, String?>(AccountNotifier.new);
