import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/reminder_provider.dart';
import '../theme/app_colors.dart';
import 'section_card.dart';

/// Switches for the reminders, with the time (and day) of each.
class RemindersCard extends ConsumerWidget {
  const RemindersCard({super.key});

  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  Future<void> _toggle(
    BuildContext context,
    Future<bool> Function(bool on) set,
    bool on,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await set(on)) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('Allow notifications for Cut in your phone settings '
              'to get reminders.'),
        ));
    }
  }

  Future<TimeOfDay?> _pick(BuildContext context, TimeOfDay initial) =>
      showTimePicker(context: context, initialTime: initial);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(reminderProvider);
    final reminders = ref.read(reminderProvider.notifier);

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Reminders',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Log your meals',
                style: TextStyle(color: AppColors.text)),
            subtitle: const Text('Every day',
                style: TextStyle(color: AppColors.muted, fontSize: 12)),
            value: settings.meals,
            onChanged: (on) => _toggle(context, reminders.setMeals, on),
          ),
          if (settings.meals)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final time = await _pick(context, settings.mealTime);
                  if (time != null) reminders.setMealTime(time);
                },
                icon: const Icon(Icons.schedule, size: 18),
                label: Text('At ${settings.mealTime.format(context)}'),
              ),
            ),
          const Divider(color: AppColors.border),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Weekly weigh-in',
                style: TextStyle(color: AppColors.text)),
            subtitle: const Text('Once a week',
                style: TextStyle(color: AppColors.muted, fontSize: 12)),
            value: settings.weighIn,
            onChanged: (on) => _toggle(context, reminders.setWeighIn, on),
          ),
          if (settings.weighIn)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<int>(
                  value: settings.weighInDay,
                  dropdownColor: AppColors.card,
                  underline: const SizedBox.shrink(),
                  style: const TextStyle(color: AppColors.text),
                  items: [
                    for (var i = 0; i < 7; i++)
                      DropdownMenuItem(
                        value: DateTime.monday + i,
                        child: Text(_days[i]),
                      ),
                  ],
                  onChanged: (day) {
                    if (day != null) reminders.setWeighInDay(day);
                  },
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final time = await _pick(context, settings.weighInTime);
                    if (time != null) reminders.setWeighInTime(time);
                  },
                  icon: const Icon(Icons.schedule, size: 18),
                  label: Text('At ${settings.weighInTime.format(context)}'),
                ),
              ],
            ),
          const Divider(color: AppColors.border),
          TextButton.icon(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final sent = await reminders.sendTest();
              if (sent) return;
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(const SnackBar(
                  content: Text('Notifications are off for Cut. Allow them in '
                      'your phone settings.'),
                ));
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.muted),
            icon: const Icon(Icons.notifications_none, size: 18),
            label: const Text('Send a test notification'),
          ),
        ],
      ),
    );
  }
}
