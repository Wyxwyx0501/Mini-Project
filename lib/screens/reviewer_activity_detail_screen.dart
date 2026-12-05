import 'package:flutter/material.dart';

import '../models/review_record.dart';
import '../models/user_role.dart';
import '../services/campus_service.dart';
import '../theme/app_theme.dart';
import '../widgets/activity_poster.dart';
import '../widgets/campus_bottom_nav.dart';
import '../widgets/campus_header.dart';

class ReviewerActivityDetailScreen extends StatefulWidget {
  const ReviewerActivityDetailScreen({
    super.key,
    required this.record,
    required this.onReviewed,
    required this.onNavigate,
    required this.service,
  });

  final ReviewRecord record;
  final ValueChanged<ReviewRecord> onReviewed;
  final ValueChanged<int> onNavigate;
  final CampusService service;

  @override
  State<ReviewerActivityDetailScreen> createState() =>
      _ReviewerActivityDetailScreenState();
}

class _ReviewerActivityDetailScreenState
    extends State<ReviewerActivityDetailScreen> {
  final _commentController = TextEditingController();

  bool get _pending => widget.record.decision == ReviewDecision.pending;

  @override
  void initState() {
    super.initState();
    _commentController.text = widget.record.reviewerComment ?? '';
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _approve() async {
    if (widget.record.hasVenueConflict) return;
    try {
      final updated = await widget.service.approveReview(
        widget.record.id,
        _commentController.text.trim(),
      );
      if (!mounted) return;
      widget.onReviewed(updated);
      Navigator.of(context).pop();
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

  Future<void> _reject() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) =>
          _RejectionDialog(initialReason: _commentController.text.trim()),
    );
    if (reason == null || !mounted) return;
    try {
      final updated = await widget.service.rejectReview(
        widget.record.id,
        reason,
      );
      if (!mounted) return;
      widget.onReviewed(updated);
      Navigator.of(context).pop();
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

  @override
  Widget build(BuildContext context) {
    final activity = widget.record.activity;
    return Scaffold(
      appBar: const CampusHeader(
        role: UserRole.reviewer,
        showSearch: false,
        showBack: true,
      ),
      bottomNavigationBar: CampusBottomNav(
        role: UserRole.reviewer,
        currentIndex: 1,
        onSelected: widget.onNavigate,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, 26, 22, _pending ? 44 : 70),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).width < 620 ? 250 : 330,
                  child: ActivityPoster(
                    activity: activity,
                    borderRadius: 26,
                    showTitle: true,
                  ),
                ),
                const SizedBox(height: 20),
                _ReviewSummary(record: widget.record),
                const SizedBox(height: 20),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stacked = constraints.maxWidth < 720;
                    final poster = _PosterReview(record: widget.record);
                    final conflict = _VenueCheck(record: widget.record);
                    return stacked
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              poster,
                              const SizedBox(height: 16),
                              conflict,
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: poster),
                              const SizedBox(width: 16),
                              Expanded(child: conflict),
                            ],
                          );
                  },
                ),
                const SizedBox(height: 20),
                if (_pending)
                  _DecisionPanel(
                    commentController: _commentController,
                    hasVenueConflict: widget.record.hasVenueConflict,
                    onApprove: _approve,
                    onReject: _reject,
                  )
                else
                  _CompletedReview(record: widget.record),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RejectionDialog extends StatefulWidget {
  const _RejectionDialog({required this.initialReason});

  final String initialReason;

  @override
  State<_RejectionDialog> createState() => _RejectionDialogState();
}

class _RejectionDialogState extends State<_RejectionDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _reasonController;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController(text: widget.initialReason);
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reject activity'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          key: const Key('rejection-reason-field'),
          controller: _reasonController,
          autofocus: true,
          minLines: 3,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Reason for rejection',
            hintText: 'Explain what the organizer needs to change.',
            alignLabelWithHint: true,
          ),
          validator: (value) => value == null || value.trim().isEmpty
              ? 'A rejection reason is required.'
              : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('confirm-rejection-button'),
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.of(context).pop(_reasonController.text.trim());
            }
          },
          style: FilledButton.styleFrom(backgroundColor: AppColors.red),
          child: const Text('Reject activity'),
        ),
      ],
    );
  }
}

class _ReviewSummary extends StatelessWidget {
  const _ReviewSummary({required this.record});

  final ReviewRecord record;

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
              _DecisionBadge(decision: record.decision),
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
              _InfoPill(
                icon: Icons.upload_outlined,
                text: 'Submitted ${record.submittedAt}',
              ),
            ],
          ),
          const SizedBox(height: 26),
          _TextSection(
            title: 'About this activity',
            text: activity.description,
          ),
          const SizedBox(height: 23),
          _TextSection(title: 'Activity schedule', text: activity.schedule),
          const SizedBox(height: 23),
          Text('Organizer', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 9),
          Row(
            children: [
              const Icon(Icons.groups_2_outlined, color: AppColors.blue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${activity.organizer} · ${activity.coordinator}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PosterReview extends StatelessWidget {
  const _PosterReview({required this.record});

  final ReviewRecord record;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                record.hasPoster
                    ? Icons.image_outlined
                    : Icons.hide_image_outlined,
                color: const Color(0xFF7447C9),
              ),
              const SizedBox(width: 8),
              Text(
                'Poster review',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (record.hasPoster) ...[
            SizedBox(
              height: 156,
              child: ActivityPoster(
                activity: record.activity,
                borderRadius: 16,
                showTitle: true,
              ),
            ),
            const SizedBox(height: 11),
            const Text(
              'Poster attached · check the event name, venue, time, and content.',
              style: TextStyle(color: AppColors.muted, height: 1.45),
            ),
          ] else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 30),
              decoration: const BoxDecoration(
                color: Color(0xFFF7F5FB),
                borderRadius: BorderRadius.all(Radius.circular(16)),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.image_not_supported_outlined,
                    color: AppColors.muted,
                    size: 35,
                  ),
                  SizedBox(height: 9),
                  Text(
                    'No poster provided',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'A poster is optional and does not block approval.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _VenueCheck extends StatelessWidget {
  const _VenueCheck({required this.record});

  final ReviewRecord record;

  @override
  Widget build(BuildContext context) {
    final conflict = record.hasVenueConflict;
    final color = conflict ? AppColors.red : AppColors.green;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                conflict
                    ? Icons.warning_amber_rounded
                    : Icons.event_available_outlined,
                color: color,
              ),
              const SizedBox(width: 8),
              Text(
                'Venue availability',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            conflict ? 'Venue conflict detected' : 'No conflicts found',
            style: TextStyle(
              color: color,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            conflict
                ? record.conflictMessage ?? 'The venue is not available.'
                : '${record.activity.location} is available for the requested time.',
            style: const TextStyle(color: AppColors.muted, height: 1.5),
          ),
          if (conflict) ...[
            const SizedBox(height: 12),
            const Text(
              'This activity cannot be approved until the conflict is resolved.',
              style: TextStyle(
                color: AppColors.red,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DecisionPanel extends StatelessWidget {
  const _DecisionPanel({
    required this.commentController,
    required this.hasVenueConflict,
    required this.onApprove,
    required this.onReject,
  });

  final TextEditingController commentController;
  final bool hasVenueConflict;
  final VoidCallback onApprove;
  final VoidCallback onReject;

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
          Text(
            'Review decision',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 7),
          const Text(
            'Approval comments are optional. A rejection reason is required.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('review-comment-field'),
            controller: commentController,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Reviewer comment',
              hintText: 'Add a note for the organizer.',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 12,
            runSpacing: 12,
            children: [
              OutlinedButton.icon(
                key: const Key('reject-review-button'),
                onPressed: onReject,
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
                icon: const Icon(Icons.close_rounded),
                label: const Text('Reject'),
              ),
              Tooltip(
                message: hasVenueConflict
                    ? 'Resolve the venue conflict before approving.'
                    : 'Approve activity',
                child: FilledButton.icon(
                  key: const Key('approve-review-button'),
                  onPressed: hasVenueConflict ? null : onApprove,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                  ),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Approve'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompletedReview extends StatelessWidget {
  const _CompletedReview({required this.record});

  final ReviewRecord record;

  @override
  Widget build(BuildContext context) {
    final approved = record.decision == ReviewDecision.approved;
    final color = approved ? AppColors.green : AppColors.red;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            approved ? Icons.check_circle_outline : Icons.cancel_outlined,
            color: color,
            size: 28,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  approved ? 'Activity approved' : 'Activity rejected',
                  style: TextStyle(
                    color: color,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if ((record.reviewerComment ?? '').isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    record.reviewerComment!,
                    style: const TextStyle(color: AppColors.muted, height: 1.5),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TextSection extends StatelessWidget {
  const _TextSection({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 9),
        Text(text, style: const TextStyle(color: AppColors.muted, height: 1.6)),
      ],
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

class _DecisionBadge extends StatelessWidget {
  const _DecisionBadge({required this.decision});

  final ReviewDecision decision;

  @override
  Widget build(BuildContext context) {
    final color = switch (decision) {
      ReviewDecision.pending => const Color(0xFFD47B13),
      ReviewDecision.approved => AppColors.green,
      ReviewDecision.rejected => AppColors.red,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        decision.label,
        style: TextStyle(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}
