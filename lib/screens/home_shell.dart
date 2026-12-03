import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models/activity.dart';
import '../models/organizer_activity.dart';
import '../models/review_record.dart';
import '../models/user_role.dart';
import '../services/in_app_reminder_scheduler.dart';
import '../theme/app_theme.dart';
import '../widgets/campus_bottom_nav.dart';
import '../widgets/campus_header.dart';
import 'home_screen.dart';
import 'organizer_activities_screen.dart';
import 'organizer_activity_form.dart';
import 'participant_reminders_screen.dart';
import 'reviewer_approvals_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.session, required this.onSignOut});

  final AuthSession session;
  final Future<void> Function() onSignOut;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _searchController = TextEditingController();
  late final List<OrganizerActivityRecord> _organizerActivities;
  late final List<ReviewRecord> _reviewRecords;
  final Set<String> _registeredActivityIds = {};
  final Map<String, List<Duration>> _reminderOffsets = {};
  late final InAppReminderScheduler _reminderScheduler = InAppReminderScheduler(
    onReminder: _showReminder,
  );
  int _selectedIndex = 0;
  String _searchQuery = '';

  List<CampusDestination> get _destinations =>
      destinationsForRole(widget.session.role);

  @override
  void initState() {
    super.initState();
    _organizerActivities = List<OrganizerActivityRecord>.from(
      mockOrganizerActivities,
    );
    _reviewRecords = List<ReviewRecord>.from(mockReviewQueue);
    if (widget.session.role == UserRole.participant) _syncReminders();
  }

  @override
  void dispose() {
    _reminderScheduler.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _selectDestination(int index) {
    if (index < 0 || index >= _destinations.length) return;
    setState(() => _selectedIndex = index);
  }

  void _registerActivity(String activityId) {
    setState(() => _registeredActivityIds.add(activityId));
    _syncReminders();
  }

  void _updateReminderOffsets(String activityId, List<Duration> offsets) {
    setState(() => _reminderOffsets[activityId] = offsets);
    _syncReminders();
  }

  void _syncReminders() {
    _reminderScheduler.update(
      mockActivities
          .where(
            (activity) =>
                (activity.registrationState == RegistrationState.registered ||
                    _registeredActivityIds.contains(activity.id)) &&
                activity.startTime != null,
          )
          .map(
            (activity) => ReminderSchedule(
              activityId: activity.id,
              activityTitle: activity.title,
              activityStart: activity.startTime!,
              offsets:
                  _reminderOffsets[activity.id] ??
                  const [Duration(hours: 24), Duration(hours: 1)],
            ),
          ),
    );
  }

  void _showReminder(InAppReminder reminder) {
    if (!mounted) return;
    final timing = reminder.offset.inHours == 24
        ? 'in 24 hours'
        : 'in ${reminder.offset.inHours} hour${reminder.offset.inHours == 1 ? '' : 's'}';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${reminder.activityTitle} starts $timing.')),
    );
  }

  void _updateOrganizerActivity(OrganizerActivityRecord updated) {
    final index = _organizerActivities.indexWhere(
      (record) => record.activity.id == updated.activity.id,
    );
    setState(() {
      if (index == -1) {
        _organizerActivities.add(updated);
      } else {
        _organizerActivities[index] = updated;
      }
    });
  }

  void _createOrganizerActivity(Activity activity) {
    _updateOrganizerActivity(
      OrganizerActivityRecord(
        activity: activity,
        status: ActivityReviewStatus.pending,
      ),
    );
    setState(() => _selectedIndex = 1);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Activity submitted for review.')),
    );
  }

  void _updateReviewRecord(ReviewRecord updated) {
    final index = _reviewRecords.indexWhere(
      (record) => record.id == updated.id,
    );
    if (index == -1) return;
    setState(() => _reviewRecords[index] = updated);
  }

  Widget _buildDestinationPage(int index) {
    final destination = _destinations[index];
    if (destination.label == 'Profile') {
      return _ProfilePage(session: widget.session, onSignOut: widget.onSignOut);
    }
    if (widget.session.role == UserRole.participant &&
        destination.label == 'My Events') {
      return ParticipantRemindersScreen(
        activities: mockActivities
            .where(
              (activity) =>
                  activity.registrationState == RegistrationState.registered ||
                  _registeredActivityIds.contains(activity.id),
            )
            .toList(),
        reminderOffsets: _reminderOffsets,
        onOffsetsChanged: _updateReminderOffsets,
      );
    }
    if (widget.session.role == UserRole.participant &&
        destination.label == 'Scan') {
      return const _ScanUnavailablePage();
    }
    if (widget.session.role == UserRole.organizer &&
        destination.label == 'My Activities') {
      return OrganizerActivitiesScreen(
        activities: _organizerActivities,
        onActivityUpdated: _updateOrganizerActivity,
        onNavigate: _selectDestination,
      );
    }
    if (widget.session.role == UserRole.organizer &&
        destination.label == 'Create') {
      return OrganizerActivityFormView(onSubmit: _createOrganizerActivity);
    }
    if (widget.session.role == UserRole.reviewer &&
        destination.label == 'Approvals') {
      return ReviewerApprovalsScreen(
        records: _reviewRecords,
        onRecordUpdated: _updateReviewRecord,
        onNavigate: _selectDestination,
      );
    }
    return _DestinationPage(destination: destination);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CampusHeader(
        role: widget.session.role,
        searchController: _searchController,
        showSearch: _selectedIndex == 0,
        onSearchChanged: (value) => setState(() => _searchQuery = value),
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          HomeScreen(
            role: widget.session.role,
            searchQuery: _searchQuery,
            onNavigate: _selectDestination,
            registeredActivityIds: _registeredActivityIds,
            onRegistered: _registerActivity,
          ),
          for (var index = 1; index < _destinations.length; index++)
            _buildDestinationPage(index),
        ],
      ),
      bottomNavigationBar: CampusBottomNav(
        role: widget.session.role,
        currentIndex: _selectedIndex,
        onSelected: _selectDestination,
      ),
    );
  }
}

class _DestinationPage extends StatelessWidget {
  const _DestinationPage({required this.destination});

  final CampusDestination destination;

  @override
  Widget build(BuildContext context) {
    final description = switch (destination.label) {
      'My Events' =>
        'Your registered activities will be added in the Participant stage.',
      'Accounts' => 'Account creation, editing, status, and deletion will be added in the Administrator stage.',
      _ => 'This page will be added in the next stage.',
    };

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 620),
          padding: const EdgeInsets.all(38),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FC),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(destination.icon, color: AppColors.blue, size: 31),
              ),
              const SizedBox(height: 20),
              Text(
                destination.label,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 10),
              Text(
                description,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, height: 1.55),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanUnavailablePage extends StatelessWidget {
  const _ScanUnavailablePage();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 620),
          padding: const EdgeInsets.all(38),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.border),
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.qr_code_scanner_rounded,
                color: AppColors.blue,
                size: 62,
              ),
              SizedBox(height: 20),
              Text(
                'Scan on mobile',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 10),
              Text(
                'QR code scanning is not available on the web. Please use the mobile app to scan an activity code.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, height: 1.55),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfilePage extends StatefulWidget {
  const _ProfilePage({required this.session, required this.onSignOut});

  final AuthSession session;
  final Future<void> Function() onSignOut;

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  bool _isSigningOut = false;

  Future<void> _signOut() async {
    if (_isSigningOut) return;
    setState(() => _isSigningOut = true);
    try {
      await widget.onSignOut();
    } finally {
      if (mounted) setState(() => _isSigningOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 560),
          padding: const EdgeInsets.all(34),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 38,
                backgroundColor: const Color(0xFFEAF2FC),
                child: Icon(
                  widget.session.role.icon,
                  color: AppColors.blue,
                  size: 34,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                widget.session.username,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 7),
              Text(
                widget.session.role.label,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 28),
              OutlinedButton.icon(
                key: const Key('sign-out-button'),
                onPressed: _isSigningOut ? null : _signOut,
                icon: _isSigningOut
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.logout_rounded),
                label: Text(_isSigningOut ? 'Signing out...' : 'Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
