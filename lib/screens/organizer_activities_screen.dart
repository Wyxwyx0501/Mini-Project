import 'package:flutter/material.dart';

import '../models/organizer_activity.dart';
import '../services/campus_service.dart';
import '../theme/app_theme.dart';
import '../widgets/activity_poster.dart';
import 'organizer_activity_detail_screen.dart';

class OrganizerActivitiesScreen extends StatefulWidget {
  const OrganizerActivitiesScreen({
    super.key,
    required this.activities,
    required this.onActivityUpdated,
    required this.onActivityCancelled,
    required this.onNavigate,
    required this.service,
  });

  final List<OrganizerActivityRecord> activities;
  final ValueChanged<OrganizerActivityRecord> onActivityUpdated;
  final ValueChanged<String> onActivityCancelled;
  final ValueChanged<int> onNavigate;
  final CampusService service;

  @override
  State<OrganizerActivitiesScreen> createState() =>
      _OrganizerActivitiesScreenState();
}

class _OrganizerActivitiesScreenState extends State<OrganizerActivitiesScreen> {
  ActivityReviewStatus _status = ActivityReviewStatus.approved;

  @override
  Widget build(BuildContext context) {
    final filtered = widget.activities
        .where((record) => record.status == _status)
        .toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'My activities',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 7),
              const Text(
                'Track review progress and keep each activity up to date.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 22),
              Align(
                alignment: Alignment.centerLeft,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<ActivityReviewStatus>(
                    key: const Key('organizer-status-filter'),
                    segments: ActivityReviewStatus.values
                        .map(
                          (status) => ButtonSegment(
                            value: status,
                            icon: Icon(_statusIcon(status)),
                            label: Text(
                              '${status.label} '
                              '(${widget.activities.where((item) => item.status == status).length})',
                            ),
                          ),
                        )
                        .toList(),
                    selected: {_status},
                    onSelectionChanged: (selection) =>
                        setState(() => _status = selection.first),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              if (filtered.isEmpty)
                _EmptyStatus(status: _status)
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 820 ? 2 : 1;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 18,
                        mainAxisSpacing: 18,
                        mainAxisExtent: 224,
                      ),
                      itemBuilder: (context, index) {
                        final record = filtered[index];
                        return _OrganizerActivityCard(
                          record: record,
                          onOpen: () => _openActivity(record),
                        );
                      },
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openActivity(OrganizerActivityRecord record) async {
    OrganizerActivityRecord detail;
    try {
      detail = await widget.service.getOrganizerActivity(record.activity.id);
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
        builder: (_) => OrganizerActivityDetailScreen(
          record: detail,
          onActivityUpdated: widget.onActivityUpdated,
          onActivityCancelled: widget.onActivityCancelled,
          onNavigate: (index) {
            Navigator.of(context).popUntil((route) => route.isFirst);
            widget.onNavigate(index);
          },
          service: widget.service,
        ),
      ),
    );
  }

  IconData _statusIcon(ActivityReviewStatus status) => switch (status) {
    ActivityReviewStatus.approved => Icons.check_circle_outline_rounded,
    ActivityReviewStatus.rejected => Icons.cancel_outlined,
    ActivityReviewStatus.pending => Icons.schedule_rounded,
  };
}

class _OrganizerActivityCard extends StatelessWidget {
  const _OrganizerActivityCard({required this.record, required this.onOpen});

  final OrganizerActivityRecord record;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final activity = record.activity;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0B12315B),
                blurRadius: 18,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: 128, child: ActivityPoster(activity: activity)),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            activity.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 18,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _StatusChip(status: record.status),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _CardLine(
                      icon: Icons.schedule_rounded,
                      text: activity.time,
                      color: AppColors.green,
                    ),
                    const SizedBox(height: 7),
                    _CardLine(
                      icon: Icons.location_on_outlined,
                      text: activity.location,
                      color: AppColors.locationBlue,
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            record.status == ActivityReviewStatus.approved
                                ? '${activity.participants}/${activity.capacity} registered'
                                : record.status == ActivityReviewStatus.rejected
                                ? 'Reviewer feedback available'
                                : 'Waiting for reviewer decision',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color:
                                  record.status == ActivityReviewStatus.approved
                                  ? AppColors.ink
                                  : AppColors.muted,
                              fontSize:
                                  record.status == ActivityReviewStatus.approved
                                  ? null
                                  : 12,
                              fontWeight:
                                  record.status == ActivityReviewStatus.approved
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: AppColors.blue,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final ActivityReviewStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      ActivityReviewStatus.approved => AppColors.green,
      ActivityReviewStatus.rejected => AppColors.red,
      ActivityReviewStatus.pending => const Color(0xFFD47B13),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CardLine extends StatelessWidget {
  const _CardLine({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 17),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyStatus extends StatelessWidget {
  const _EmptyStatus({required this.status});

  final ActivityReviewStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 72, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.event_busy_outlined,
            color: AppColors.muted,
            size: 46,
          ),
          const SizedBox(height: 14),
          Text(
            'No ${status.label.toLowerCase()} activities',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
