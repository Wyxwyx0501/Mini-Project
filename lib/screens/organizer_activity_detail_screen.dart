import 'package:flutter/material.dart';

import '../models/organizer_activity.dart';
import '../models/user_role.dart';
import '../services/campus_service.dart';
import '../theme/app_theme.dart';
import '../widgets/activity_poster.dart';
import '../widgets/campus_bottom_nav.dart';
import '../widgets/campus_header.dart';
import '../widgets/activity_qr_card.dart';
import 'organizer_activity_form.dart';

class OrganizerActivityDetailScreen extends StatefulWidget {
  const OrganizerActivityDetailScreen({
    super.key,
    required this.record,
    required this.onActivityUpdated,
    required this.onActivityCancelled,
    required this.onNavigate,
    required this.service,
  });

  final OrganizerActivityRecord record;
  final ValueChanged<OrganizerActivityRecord> onActivityUpdated;
  final ValueChanged<String> onActivityCancelled;
  final ValueChanged<int> onNavigate;
  final CampusService service;

  @override
  State<OrganizerActivityDetailScreen> createState() =>
      _OrganizerActivityDetailScreenState();
}

class _OrganizerActivityDetailScreenState
    extends State<OrganizerActivityDetailScreen> {
  final _scrollController = ScrollController();
  final _participantsKey = GlobalKey();
  late OrganizerActivityRecord _record;
  bool _withdrawing = false;

  @override
  void initState() {
    super.initState();
    _record = widget.record;
    if (_approved) _loadParticipants();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  bool get _approved => _record.status == ActivityReviewStatus.approved;
  bool get _pending => _record.status == ActivityReviewStatus.pending;

  Future<void> _loadParticipants() async {
    try {
      final participants = await widget.service.getActivityParticipants(
        _record.activity.id,
      );
      if (!mounted) return;
      setState(() => _record = _record.copyWith(registrations: participants));
    } on CampusServiceException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.userMessage),
          backgroundColor: AppColors.red,
        ),
      );
    }
  }

  void _handlePrimaryAction() {
    if (_approved) {
      final target = _participantsKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrganizerActivityEditScreen(
          activity: _record.activity,
          service: widget.service,
          onSubmit: (updatedActivity) {
            final updatedRecord = _record.copyWith(
              activity: updatedActivity,
              status: ActivityReviewStatus.pending,
            );
            setState(() => _record = updatedRecord);
            widget.onActivityUpdated(updatedRecord);
            Navigator.of(context).pop();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Activity resubmitted for review.')),
            );
          },
          onNavigate: widget.onNavigate,
        ),
      ),
    );
  }

  Future<void> _cancelApplication() async {
    if (_withdrawing) return;
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Withdraw this activity?'),
            content: const Text(
              'The activity application will be cancelled and removed from your active lists.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Keep activity'),
              ),
              FilledButton(
                key: const Key('confirm-cancel-activity-button'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                child: const Text('Withdraw application'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    setState(() => _withdrawing = true);
    try {
      await widget.service.cancelActivity(_record.activity.id);
      if (!mounted) return;
      widget.onActivityCancelled(_record.activity.id);
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Activity application withdrawn.')),
      );
    } on CampusServiceException catch (error) {
      if (!mounted) return;
      setState(() => _withdrawing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.userMessage),
          backgroundColor: AppColors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activity = _record.activity;
    return Scaffold(
      appBar: const CampusHeader(
        role: UserRole.organizer,
        showSearch: false,
        showBack: true,
      ),
      bottomNavigationBar: CampusBottomNav(
        role: UserRole.organizer,
        currentIndex: 1,
        onSelected: widget.onNavigate,
      ),
      body: LayoutBuilder(
        builder: (context, viewport) {
          final left = viewport.maxWidth > 1040
              ? (viewport.maxWidth - 1040) / 2 + 22
              : 22.0;
          return Stack(
            children: [
              SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 144),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1040),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: viewport.maxWidth < 620 ? 250 : 330,
                          child: ActivityPoster(
                            activity: activity,
                            borderRadius: 26,
                            showTitle: true,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _ActivitySummary(record: _record),
                        if (_record.status ==
                            ActivityReviewStatus.rejected) ...[
                          const SizedBox(height: 20),
                          _ReviewerComment(
                            comment: _record.reviewerComment ?? '',
                          ),
                        ],
                        if (_approved) ...[
                          const SizedBox(height: 20),
                          ActivityQrCard(activityId: activity.id),
                          const SizedBox(height: 20),
                          _ParticipantTable(
                            key: _participantsKey,
                            participants: _record.registrations,
                            registered: activity.participants,
                            capacity: activity.capacity,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: left,
                bottom: 20,
                child: Row(
                  children: [
                    if (!_approved) ...[
                      Material(
                        elevation: 8,
                        borderRadius: BorderRadius.circular(12),
                        child: OutlinedButton.icon(
                          key: const Key('cancel-activity-button'),
                          onPressed: _withdrawing ? null : _cancelApplication,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(190, 52),
                            foregroundColor: AppColors.red,
                            backgroundColor: Colors.white,
                          ),
                          icon: _withdrawing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.cancel_outlined),
                          label: Text(
                            _withdrawing
                                ? 'Withdrawing...'
                                : 'Withdraw application',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    if (!_pending)
                      Material(
                        elevation: 12,
                        borderRadius: BorderRadius.circular(12),
                        shadowColor: const Color(0x3D081F3B),
                        child: FilledButton.icon(
                          key: Key(
                            _approved
                                ? 'view-participants-button'
                                : 'modify-activity-button',
                          ),
                          onPressed: _handlePrimaryAction,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(190, 52),
                            backgroundColor: _approved
                                ? AppColors.blue
                                : AppColors.red,
                          ),
                          icon: Icon(
                            _approved
                                ? Icons.groups_outlined
                                : Icons.edit_outlined,
                          ),
                          label: Text(
                            _approved ? 'View participants' : 'Modify activity',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ActivitySummary extends StatelessWidget {
  const _ActivitySummary({required this.record});

  final OrganizerActivityRecord record;

  @override
  Widget build(BuildContext context) {
    final activity = record.activity;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  activity.title,
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontSize: 30),
                ),
              ),
              const SizedBox(width: 14),
              _DetailStatus(status: record.status),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _InfoPill(icon: Icons.schedule_rounded, text: activity.time),
              _InfoPill(
                icon: Icons.location_on_outlined,
                text: activity.location,
              ),
              _InfoPill(icon: Icons.category_outlined, text: activity.category),
              if (record.status == ActivityReviewStatus.approved)
                _InfoPill(
                  icon: Icons.groups_outlined,
                  text: '${activity.participants}/${activity.capacity}',
                ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            'About this activity',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 9),
          Text(
            activity.description,
            style: const TextStyle(color: AppColors.muted, height: 1.6),
          ),
          const SizedBox(height: 24),
          Text(
            'Activity coordinator',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 9),
          Text(
            activity.coordinator,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 24),
          Text(
            'Activity schedule',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 9),
          Text(
            activity.schedule,
            style: const TextStyle(color: AppColors.muted, height: 1.6),
          ),
        ],
      ),
    );
  }
}

class _ReviewerComment extends StatelessWidget {
  const _ReviewerComment({required this.comment});

  final String comment;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4F5),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF2B7BE)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.rate_review_outlined,
            color: AppColors.red,
            size: 28,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Reviewer feedback',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  comment,
                  style: const TextStyle(color: AppColors.muted, height: 1.55),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ParticipantTable extends StatelessWidget {
  const _ParticipantTable({
    super.key,
    required this.participants,
    required this.registered,
    required this.capacity,
  });

  final List<ParticipantEntry> participants;
  final int registered;
  final int capacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Registered participants',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Text(
                '$registered/$capacity',
                style: const TextStyle(
                  color: AppColors.blue,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Participant')),
                DataColumn(label: Text('Student ID')),
                DataColumn(label: Text('Registered at')),
              ],
              rows: participants
                  .map(
                    (participant) => DataRow(
                      cells: [
                        DataCell(Text(participant.name)),
                        DataCell(Text(participant.studentId)),
                        DataCell(Text(participant.registeredAt)),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F5FB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: AppColors.blue),
          const SizedBox(width: 7),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _DetailStatus extends StatelessWidget {
  const _DetailStatus({required this.status});

  final ActivityReviewStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      ActivityReviewStatus.approved => AppColors.green,
      ActivityReviewStatus.rejected => AppColors.red,
      ActivityReviewStatus.pending => const Color(0xFFD47B13),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}
