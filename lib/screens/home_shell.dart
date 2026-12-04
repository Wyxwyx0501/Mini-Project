import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models/activity.dart';
import '../models/organizer_activity.dart';
import '../models/review_record.dart';
import '../models/user_role.dart';
import '../theme/app_theme.dart';
import '../widgets/campus_bottom_nav.dart';
import '../widgets/campus_header.dart';
import 'admin_users_screen.dart';
import 'home_screen.dart';
import 'organizer_activities_screen.dart';
import 'organizer_activity_form.dart';
import 'organizer_club_screen.dart';
import 'participant_clubs_screen.dart';
import 'reviewer_approvals_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.session,
    required this.onSignOut,
    this.useRealAdminApi = false,
  });

  final AuthSession session;
  final Future<void> Function() onSignOut;
  final bool useRealAdminApi;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _searchController = TextEditingController();
  late final List<OrganizerActivityRecord> _organizerActivities;
  late final List<ReviewRecord> _reviewRecords;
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
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _selectDestination(int index) {
    if (index < 0 || index >= _destinations.length) return;
    setState(() => _selectedIndex = index);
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
        destination.label == 'Scan') {
      return const _ScanUnavailablePage();
    }
    if (widget.session.role == UserRole.participant &&
        destination.label == 'Join Clubs') {
      return const ParticipantClubsScreen();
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
    if (widget.session.role == UserRole.organizer &&
        destination.label == 'My Club') {
      return const OrganizerClubScreen();
    }
    if (widget.session.role == UserRole.reviewer &&
        destination.label == 'Approvals') {
      return ReviewerApprovalsScreen(
        records: _reviewRecords,
        onRecordUpdated: _updateReviewRecord,
        onNavigate: _selectDestination,
      );
    }
    if (widget.session.role == UserRole.administrator &&
        destination.label == 'Accounts') {
      return AdminUsersScreen(
        session: widget.session,
        useRealApi: widget.useRealAdminApi,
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

  Future<void> _reportAccountIssue() async {
    final submitted = await showDialog<bool>(
      context: context,
      builder: (_) => _AccountIssueDialog(username: widget.session.username),
    );
    if (submitted != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Your account issue was reported to the administrator.'),
      ),
    );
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
              if (widget.session.role != UserRole.administrator) ...[
                OutlinedButton.icon(
                  key: const Key('report-account-issue-button'),
                  onPressed: _reportAccountIssue,
                  icon: const Icon(Icons.support_agent_outlined),
                  label: const Text('Report an account issue'),
                ),
                const SizedBox(height: 12),
              ],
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

class _AccountIssueDialog extends StatefulWidget {
  const _AccountIssueDialog({required this.username});

  final String username;

  @override
  State<_AccountIssueDialog> createState() => _AccountIssueDialogState();
}

class _AccountIssueDialogState extends State<_AccountIssueDialog> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  String _category = 'Unable to access a feature';

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Report an account issue'),
      content: SizedBox(
        width: 500,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Account · @${widget.username}',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Issue type',
                  prefixIcon: Icon(Icons.report_problem_outlined),
                ),
                items:
                    const [
                          'Unable to access a feature',
                          'Incorrect account information',
                          'Role or permission problem',
                          'Other account issue',
                        ]
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ),
                        )
                        .toList(),
                onChanged: (value) => setState(() => _category = value!),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('account-issue-description-field'),
                controller: _descriptionController,
                minLines: 4,
                maxLines: 7,
                decoration: const InputDecoration(
                  labelText: 'Describe the problem',
                  alignLabelWithHint: true,
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Please describe the account issue.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          key: const Key('submit-account-issue-button'),
          onPressed: _submit,
          icon: const Icon(Icons.send_outlined),
          label: const Text('Send report'),
        ),
      ],
    );
  }
}
