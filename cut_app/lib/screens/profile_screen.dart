import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/account_provider.dart';
import '../providers/calorie_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/profile_form.dart';
import '../widgets/reminders_card.dart';
import '../widgets/section_card.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        title: const Text(
          'PROFILE',
          style: TextStyle(
            fontFamily: 'BebasNeue',
            color: AppColors.accent,
            fontSize: 24,
            letterSpacing: 1.5,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const _AccountCard(),
            const SizedBox(height: 14),
            const RemindersCard(),
            const SizedBox(height: 14),
            ProfileForm(
              initial: ref.read(userProfileProvider),
              saveLabel: 'SAVE PROFILE',
              onSave: (profile) async {
                final messenger = ScaffoldMessenger.of(context);
                await ref
                    .read(userProfileProvider.notifier)
                    .updateProfile(profile);
                messenger.showSnackBar(
                  const SnackBar(content: Text('Profile updated.')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountCard extends ConsumerStatefulWidget {
  const _AccountCard();

  @override
  ConsumerState<_AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends ConsumerState<_AccountCard> {
  bool _busy = false;

  Future<void> _signOut() async {
    // Signing out removes this account's data from the device, so make sure
    // it is backed up first.
    setState(() => _busy = true);
    final backedUp = await ref
        .read(syncProvider.notifier)
        .push()
        .timeout(const Duration(seconds: 20), onTimeout: () => false);
    if (!mounted) return;

    if (!backedUp && !await _confirmLosingChanges()) {
      if (mounted) setState(() => _busy = false);
      return;
    }
    if (!mounted) return;

    try {
      await ref.read(accountProvider.notifier).signOut();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmLosingChanges() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text(
          'Sign out without a backup?',
          style: TextStyle(color: AppColors.text),
        ),
        content: const Text(
          'Some changes have not reached the cloud. Signing out now deletes them from this device. Connect to the internet to keep them.',
          style: TextStyle(color: AppColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Stay signed in'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Sign out anyway',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final firebaseReady = ref.watch(firebaseReadyProvider);
    final user = ref.watch(authStateChangesProvider).valueOrNull;
    final isAdmin = ref.watch(isAdminProvider);
    final syncStatus = ref.watch(syncProvider);

    final String details;
    if (_busy) {
      details = 'Backing up before you sign out...';
    } else if (!firebaseReady) {
      details = 'Cloud backup is unavailable';
    } else if (user == null) {
      details = 'Guest: your data stays on this device';
    } else {
      final status = switch (syncStatus) {
        SyncStatus.idle => '',
        SyncStatus.syncing => '\nBacking up...',
        SyncStatus.synced => '\nBacked up',
        SyncStatus.failed => '\nNot backed up yet',
      };
      details = '${user.email ?? 'Signed in'}$status';
    }

    return SectionCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'Cloud account',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (isAdmin) const _AdminBadge(),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  details,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (_busy)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else if (user != null)
            OutlinedButton(
              onPressed: _signOut,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.muted,
                side: const BorderSide(color: AppColors.border),
              ),
              child: const Text('SIGN OUT'),
            )
          else if (firebaseReady)
            ElevatedButton(
              onPressed: ref.read(accountProvider.notifier).showSignIn,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.background,
              ),
              child: const Text('SIGN IN'),
            ),
        ],
      ),
    );
  }
}

class _AdminBadge extends StatelessWidget {
  const _AdminBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.accent),
      ),
      child: const Text(
        'ADMIN',
        style: TextStyle(
          color: AppColors.accent,
          fontSize: 10,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
