import 'package:flutter/material.dart';

import '../models/activity.dart';
import '../models/user_role.dart';
import '../theme/app_theme.dart';
import '../widgets/activity_action_button.dart';
import '../widgets/activity_poster.dart';
import '../widgets/activity_qr_card.dart';
import '../widgets/campus_bottom_nav.dart';
import '../widgets/campus_header.dart';

class ActivityDetailScreen extends StatefulWidget {
  const ActivityDetailScreen({
    super.key,
    required this.activity,
    required this.role,
    required this.initialRegistrationState,
    required this.onRegister,
    required this.onNavigate,
  });

  final Activity activity;
  final UserRole role;
  final RegistrationState initialRegistrationState;
  final Future<bool> Function() onRegister;
  final ValueChanged<int> onNavigate;

  @override
  State<ActivityDetailScreen> createState() => _ActivityDetailScreenState();
}

class _ActivityDetailScreenState extends State<ActivityDetailScreen> {
  late RegistrationState _registrationState;

  @override
  void initState() {
    super.initState();
    _registrationState = widget.initialRegistrationState;
  }

  Future<void> _register() async {
    final registered = await widget.onRegister();
    if (!registered) return;
    if (!mounted) return;
    setState(() => _registrationState = RegistrationState.registered);
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    return Scaffold(
      appBar: CampusHeader(
        role: widget.role,
        showBack: true,
        showSearch: false,
      ),
      bottomNavigationBar: CampusBottomNav(
        role: widget.role,
        currentIndex: 0,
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
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 150),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1040),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: viewport.maxWidth < 620 ? 250 : 340,
                          child: ActivityPoster(
                            activity: activity,
                            borderRadius: 26,
                            showTitle: true,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Container(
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
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium
                                          ?.copyWith(fontSize: 31),
                                    ),
                                  ),
                                  const SizedBox(width: 20),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF0F4F9),
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                    child: Text(
                                      '${activity.participants}/${activity.capacity}',
                                      style: const TextStyle(
                                        color: AppColors.ink,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 22),
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  _InfoPill(
                                    icon: Icons.schedule_rounded,
                                    label: activity.time,
                                    color: AppColors.green,
                                  ),
                                  _InfoPill(
                                    icon: Icons.location_on_outlined,
                                    label: activity.location,
                                    color: AppColors.locationBlue,
                                  ),
                                  _InfoPill(
                                    icon: Icons.category_outlined,
                                    label: activity.category,
                                    color: const Color(0xFF7447C9),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 30),
                              _DetailSection(
                                title: 'About this activity',
                                text: activity.description,
                              ),
                              const SizedBox(height: 26),
                              _SimpleSection(
                                title: 'Activity coordinator',
                                icon: Icons.badge_outlined,
                                text: activity.coordinator,
                              ),
                              const SizedBox(height: 26),
                              _DetailSection(
                                title: 'Activity schedule',
                                text: activity.schedule,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        ActivityQrCard(activityId: activity.id),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: left,
                bottom: 20,
                child: Material(
                  elevation: 12,
                  borderRadius: BorderRadius.circular(12),
                  shadowColor: const Color(0x3D081F3B),
                  child: ActivityActionButton(
                    role: widget.role,
                    state: _registrationState,
                    onPressed: _register,
                    wide: true,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _DetailSection extends StatefulWidget {
  const _DetailSection({required this.title, required this.text});

  final String title;
  final String text;

  @override
  State<_DetailSection> createState() => _DetailSectionState();
}

class _DetailSectionState extends State<_DetailSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        Text(
          widget.text,
          maxLines: _expanded ? null : 3,
          overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 15,
            height: 1.65,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            tooltip: _expanded ? 'Show less' : 'Show more',
            onPressed: () => setState(() => _expanded = !_expanded),
            icon: Icon(
              _expanded
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
            ),
          ),
        ),
      ],
    );
  }
}

class _SimpleSection extends StatelessWidget {
  const _SimpleSection({
    required this.title,
    required this.icon,
    required this.text,
  });

  final String title;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(icon, color: AppColors.blue),
            const SizedBox(width: 9),
            Text(
              text,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
