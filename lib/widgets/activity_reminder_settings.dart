import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class ActivityReminderSettings extends StatefulWidget {
  const ActivityReminderSettings({
    super.key,
    required this.activityTitle,
    required this.onChanged,
    this.initialOffsets = const [Duration(hours: 24), Duration(hours: 1)],
  });

  final String activityTitle;
  final List<Duration> initialOffsets;
  final ValueChanged<List<Duration>> onChanged;

  @override
  State<ActivityReminderSettings> createState() =>
      _ActivityReminderSettingsState();
}

class _ActivityReminderSettingsState extends State<ActivityReminderSettings> {
  static const _oneDay = Duration(hours: 24);
  static const _twoHours = Duration(hours: 2);
  static const _oneHour = Duration(hours: 1);

  late final Set<Duration> _selectedOffsets;

  @override
  void initState() {
    super.initState();
    _selectedOffsets = widget.initialOffsets.toSet();
  }

  @override
  void didUpdateWidget(covariant ActivityReminderSettings oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!setEquals(
      oldWidget.initialOffsets.toSet(),
      widget.initialOffsets.toSet(),
    )) {
      _selectedOffsets
        ..clear()
        ..addAll(widget.initialOffsets);
    }
  }

  void _setOffset(Duration offset, bool selected) {
    setState(() {
      if (selected) {
        _selectedOffsets.add(offset);
      } else {
        _selectedOffsets.remove(offset);
      }
    });
    final offsets = _selectedOffsets.toList()
      ..sort((first, second) => second.compareTo(first));
    widget.onChanged(offsets);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.activityTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Choose when to be reminded. Turn all options off to disable reminders.',
            ),
            SwitchListTile.adaptive(
              key: const Key('remind-24h'),
              contentPadding: EdgeInsets.zero,
              title: const Text('24 hours before'),
              value: _selectedOffsets.contains(_oneDay),
              onChanged: (value) => _setOffset(_oneDay, value),
            ),
            SwitchListTile.adaptive(
              key: const Key('remind-2h'),
              contentPadding: EdgeInsets.zero,
              title: const Text('2 hours before'),
              value: _selectedOffsets.contains(_twoHours),
              onChanged: (value) => _setOffset(_twoHours, value),
            ),
            SwitchListTile.adaptive(
              key: const Key('remind-1h'),
              contentPadding: EdgeInsets.zero,
              title: const Text('1 hour before'),
              value: _selectedOffsets.contains(_oneHour),
              onChanged: (value) => _setOffset(_oneHour, value),
            ),
          ],
        ),
      ),
    );
  }
}
