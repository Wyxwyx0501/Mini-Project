import 'package:flutter/material.dart';

import '../models/activity.dart';
import '../widgets/activity_reminder_settings.dart';

class ParticipantRemindersScreen extends StatelessWidget {
  const ParticipantRemindersScreen({
    super.key,
    required this.activities,
    required this.reminderOffsets,
    required this.onOffsetsChanged,
  });

  final List<Activity> activities;
  final Map<String, List<Duration>> reminderOffsets;
  final void Function(String activityId, List<Duration> offsets)
  onOffsetsChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'My Events',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'Choose when to be reminded about your registered activities.',
              ),
              const SizedBox(height: 8),
              const Text(
                'These settings are kept only for this session. Timed reminders are not being sent yet.',
              ),
              const SizedBox(height: 20),
              if (activities.isEmpty)
                const Text('No registered activities yet.')
              else
                for (final activity in activities) ...[
                  ActivityReminderSettings(
                    key: ValueKey('reminder-settings-${activity.id}'),
                    activityTitle: activity.title,
                    initialOffsets:
                        reminderOffsets[activity.id] ??
                        const [Duration(hours: 24), Duration(hours: 1)],
                    onChanged: (offsets) =>
                        onOffsetsChanged(activity.id, offsets),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
