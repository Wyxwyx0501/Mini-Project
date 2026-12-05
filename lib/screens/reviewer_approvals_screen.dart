import 'package:flutter/material.dart';

import '../models/review_record.dart';
import '../services/campus_service.dart';
import '../theme/app_theme.dart';
import '../widgets/activity_poster.dart';
import 'reviewer_activity_detail_screen.dart';

enum _ReviewListMode { pending, reviewed }

enum _QueueFilter { all, posters, conflicts }

class ReviewerApprovalsScreen extends StatefulWidget {
  const ReviewerApprovalsScreen({
    super.key,
    required this.records,
    required this.onRecordUpdated,
    required this.onNavigate,
    required this.service,
  });

  final List<ReviewRecord> records;
  final ValueChanged<ReviewRecord> onRecordUpdated;
  final ValueChanged<int> onNavigate;
  final CampusService service;

  @override
  State<ReviewerApprovalsScreen> createState() =>
      _ReviewerApprovalsScreenState();
}

class _ReviewerApprovalsScreenState extends State<ReviewerApprovalsScreen> {
  _ReviewListMode _mode = _ReviewListMode.pending;
  _QueueFilter _filter = _QueueFilter.all;

  @override
  Widget build(BuildContext context) {
    final pendingCount = widget.records
        .where((record) => record.decision == ReviewDecision.pending)
        .length;
    final reviewedCount = widget.records.length - pendingCount;
    final modeRecords = widget.records.where((record) {
      return _mode == _ReviewListMode.pending
          ? record.decision == ReviewDecision.pending
          : record.decision != ReviewDecision.pending;
    });
    final filtered = modeRecords.where((record) {
      return switch (_filter) {
        _QueueFilter.all => true,
        _QueueFilter.posters => record.hasPoster,
        _QueueFilter.conflicts => record.hasVenueConflict,
      };
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Activity approvals',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 7),
              const Text(
                'Review activity information, posters, and venue availability.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 22),
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 700;
                  final cards = [
                    _ReviewMetric(
                      label: 'Pending reviews',
                      value: '$pendingCount',
                      icon: Icons.pending_actions_rounded,
                      color: const Color(0xFFD47B13),
                    ),
                    _ReviewMetric(
                      label: 'Posters to check',
                      value:
                          '${widget.records.where((record) => record.decision == ReviewDecision.pending && record.hasPoster).length}',
                      icon: Icons.image_outlined,
                      color: const Color(0xFF7447C9),
                    ),
                    _ReviewMetric(
                      label: 'Venue conflicts',
                      value:
                          '${widget.records.where((record) => record.decision == ReviewDecision.pending && record.hasVenueConflict).length}',
                      icon: Icons.warning_amber_rounded,
                      color: AppColors.red,
                    ),
                  ];
                  return compact
                      ? Column(
                          children: [
                            for (
                              var index = 0;
                              index < cards.length;
                              index++
                            ) ...[
                              cards[index],
                              if (index < cards.length - 1)
                                const SizedBox(height: 12),
                            ],
                          ],
                        )
                      : Row(
                          children: [
                            for (
                              var index = 0;
                              index < cards.length;
                              index++
                            ) ...[
                              Expanded(child: cards[index]),
                              if (index < cards.length - 1)
                                const SizedBox(width: 14),
                            ],
                          ],
                        );
                },
              ),
              const SizedBox(height: 22),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<_ReviewListMode>(
                    key: const Key('review-mode-filter'),
                    segments: [
                      ButtonSegment(
                        value: _ReviewListMode.pending,
                        icon: const Icon(Icons.pending_actions_rounded),
                        label: Text('Pending ($pendingCount)'),
                      ),
                      ButtonSegment(
                        value: _ReviewListMode.reviewed,
                        icon: const Icon(Icons.task_alt_rounded),
                        label: Text('Reviewed ($reviewedCount)'),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (value) => setState(() {
                      _mode = value.first;
                      _filter = _QueueFilter.all;
                    }),
                  ),
                  const SizedBox(width: 4),
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _filter == _QueueFilter.all,
                    onSelected: (_) =>
                        setState(() => _filter = _QueueFilter.all),
                  ),
                  ChoiceChip(
                    label: const Text('With poster'),
                    avatar: const Icon(Icons.image_outlined, size: 17),
                    selected: _filter == _QueueFilter.posters,
                    onSelected: (_) =>
                        setState(() => _filter = _QueueFilter.posters),
                  ),
                  ChoiceChip(
                    label: const Text('Venue conflict'),
                    avatar: const Icon(Icons.warning_amber_rounded, size: 17),
                    selected: _filter == _QueueFilter.conflicts,
                    onSelected: (_) =>
                        setState(() => _filter = _QueueFilter.conflicts),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (filtered.isEmpty)
                _EmptyReviewList(mode: _mode)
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
                        mainAxisExtent: 232,
                      ),
                      itemBuilder: (context, index) {
                        final record = filtered[index];
                        return _ReviewCard(
                          record: record,
                          onOpen: () => _openRecord(record),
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

  Future<void> _openRecord(ReviewRecord record) async {
    ReviewRecord detail;
    try {
      detail = await widget.service.getReview(record.id);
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
        builder: (_) => ReviewerActivityDetailScreen(
          record: detail,
          onReviewed: widget.onRecordUpdated,
          onNavigate: (index) {
            Navigator.of(context).popUntil((route) => route.isFirst);
            widget.onNavigate(index);
          },
          service: widget.service,
        ),
      ),
    );
  }
}

class _ReviewMetric extends StatelessWidget {
  const _ReviewMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(label, style: const TextStyle(color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.record, required this.onOpen});

  final ReviewRecord record;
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
                              fontSize: 18,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _DecisionChip(decision: record.decision),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      activity.organizer,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 9),
                    _ReviewLine(
                      icon: Icons.schedule_rounded,
                      text: activity.time,
                    ),
                    const SizedBox(height: 6),
                    _ReviewLine(
                      icon: Icons.location_on_outlined,
                      text: activity.location,
                    ),
                    const Spacer(),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      children: [
                        _SmallFlag(
                          icon: record.hasPoster
                              ? Icons.image_outlined
                              : Icons.hide_image_outlined,
                          label: record.hasPoster ? 'Poster' : 'No poster',
                          color: const Color(0xFF7447C9),
                        ),
                        if (record.hasVenueConflict)
                          const _SmallFlag(
                            icon: Icons.warning_amber_rounded,
                            label: 'Conflict',
                            color: AppColors.red,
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

class _ReviewLine extends StatelessWidget {
  const _ReviewLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: 1),
        Icon(icon, size: 16, color: AppColors.locationBlue),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.locationBlue,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _SmallFlag extends StatelessWidget {
  const _SmallFlag({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _DecisionChip extends StatelessWidget {
  const _DecisionChip({required this.decision});

  final ReviewDecision decision;

  @override
  Widget build(BuildContext context) {
    final color = switch (decision) {
      ReviewDecision.pending => const Color(0xFFD47B13),
      ReviewDecision.approved => AppColors.green,
      ReviewDecision.rejected => AppColors.red,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        decision.label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _EmptyReviewList extends StatelessWidget {
  const _EmptyReviewList({required this.mode});

  final _ReviewListMode mode;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 68),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(Icons.inbox_outlined, color: AppColors.muted, size: 46),
          const SizedBox(height: 13),
          Text(
            mode == _ReviewListMode.pending
                ? 'No pending activities match this filter'
                : 'No reviewed activities match this filter',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
