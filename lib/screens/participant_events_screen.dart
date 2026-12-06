import 'package:flutter/material.dart';

import '../models/activity.dart';
import '../models/user_role.dart';
import '../services/campus_service.dart';
import '../services/in_app_reminder_scheduler.dart';
import '../theme/app_theme.dart';
import '../widgets/activity_card.dart';
import '../widgets/activity_reminder_settings.dart';
import 'activity_detail_screen.dart';

class ParticipantEventsScreen extends StatefulWidget {
  const ParticipantEventsScreen({
    super.key,
    required this.service,
    required this.onNavigate,
  });

  final CampusService service;
  final ValueChanged<int> onNavigate;

  @override
  State<ParticipantEventsScreen> createState() =>
      _ParticipantEventsScreenState();
}

class _ParticipantEventsScreenState extends State<ParticipantEventsScreen> {
  static const _pageSize = 20;
  List<ActivityRegistration> _registrations = const [];
  int _page = 1;
  int _totalPages = 1;
  bool _loading = true;
  String? _error;
  String? _busyId;

  final Map<String, List<Duration>> _reminderOffsets = {};

  late final InAppReminderScheduler _reminderScheduler = InAppReminderScheduler(
    onReminder: _showReminder,
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reminderScheduler.dispose();
    super.dispose();
  }

  void _updateReminderOffsets(String activityId, List<Duration> offsets) {
    setState(() => _reminderOffsets[activityId] = offsets);
    _syncReminders();
  }

  void _syncReminders() {
    final schedules = <ReminderSchedule>[];

    for (final registration in _registrations) {
      final startTime = DateTime.tryParse(
        registration.activity.startTime ?? '',
      );
      if (startTime == null) continue;

      schedules.add(
        ReminderSchedule(
          activityId: registration.activity.id,
          activityTitle: registration.activity.title,
          activityStart: startTime,
          offsets:
              _reminderOffsets[registration.activity.id] ??
              const [Duration(hours: 24), Duration(hours: 1)],
        ),
      );
    }

    _reminderScheduler.update(schedules);
  }

  void _showReminder(InAppReminder reminder) {
    if (!mounted) return;

    final timing = reminder.offset.inHours == 24
        ? 'in 24 hours'
        : 'in ${reminder.offset.inHours} '
              'hour${reminder.offset.inHours == 1 ? '' : 's'}';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${reminder.activityTitle} starts $timing.')),
    );
  }

  Future<void> _load({int? page}) async {
    setState(() {
      _loading = true;
      _error = null;
      if (page != null) _page = page;
    });
    try {
      final result = await widget.service.getMyRegistrations(
        page: _page,
        pageSize: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _registrations = result.items;
        _totalPages = result.totalPages;
        _loading = false;
      });
      _syncReminders();
    } on CampusServiceException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.userMessage;
      });
    }
  }

  Future<void> _cancel(ActivityRegistration registration) async {
    setState(() => _busyId = registration.id);
    try {
      await widget.service.cancelRegistration(registration.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Registration for ${registration.activity.title} was cancelled.',
          ),
        ),
      );
      await _load();
    } on CampusServiceException catch (error) {
      if (!mounted) return;
      setState(() => _busyId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.userMessage),
          backgroundColor: AppColors.red,
        ),
      );
    }
  }

  Future<void> _open(Activity activity) async {
    Activity detail;
    try {
      detail = await widget.service.getActivity(activity.id);
    } on CampusServiceException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.userMessage),
          backgroundColor: AppColors.red,
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ActivityDetailScreen(
          activity: detail,
          role: UserRole.participant,
          initialRegistrationState: RegistrationState.registered,
          onRegister: () async => false,
          onNavigate: (index) {
            Navigator.of(context).pop();
            widget.onNavigate(index);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 52),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'My events',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 7),
              const Text(
                'Activities you have successfully registered for.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 22),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 90),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                _LoadError(message: _error!, onRetry: _load)
              else if (_registrations.isEmpty)
                const _EmptyRegistrations()
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 920 ? 2 : 1;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _registrations.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 18,
                        mainAxisSpacing: 18,
                        mainAxisExtent: 285,
                      ),
                      itemBuilder: (context, index) {
                        final registration = _registrations[index];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              height: 222,
                              child: ActivityCard(
                                activity: registration.activity,
                                role: UserRole.participant,
                                registrationState: RegistrationState.registered,
                                onOpen: () => _open(registration.activity),
                                onRegister: () {},
                              ),
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: _busyId == registration.id
                                    ? null
                                    : () => _cancel(registration),
                                icon: _busyId == registration.id
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.event_busy_outlined),
                                label: const Text('Cancel registration'),
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),

              if (!_loading && _error == null && _registrations.isNotEmpty) ...[
                const SizedBox(height: 30),
                Text(
                  'Activity reminders',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 7),
                const Text(
                  'Choose when to be reminded. Reminders appear while this app is open.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                for (final registration in _registrations) ...[
                  ActivityReminderSettings(
                    key: ValueKey(
                      'reminder-settings-${registration.activity.id}',
                    ),
                    activityTitle: registration.activity.title,
                    initialOffsets:
                        _reminderOffsets[registration.activity.id] ??
                        const [Duration(hours: 24), Duration(hours: 1)],
                    onChanged: (offsets) => _updateReminderOffsets(
                      registration.activity.id,
                      offsets,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
              if (!_loading && _error == null && _totalPages > 1) ...[
                const SizedBox(height: 26),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    for (var value = 1; value <= _totalPages; value++)
                      value == _page
                          ? FilledButton(
                              onPressed: () => _load(page: value),
                              child: Text('$value'),
                            )
                          : OutlinedButton(
                              onPressed: () => _load(page: value),
                              child: Text('$value'),
                            ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 60),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_outlined, color: AppColors.red, size: 46),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class _EmptyRegistrations extends StatelessWidget {
  const _EmptyRegistrations();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 72),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(Icons.event_available_outlined, size: 48, color: AppColors.blue),
          SizedBox(height: 13),
          Text(
            'No registered activities yet',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 7),
          Text(
            'Browse the home page and register for something that interests you.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
