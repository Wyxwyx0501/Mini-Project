import 'package:flutter/material.dart';

import '../models/activity.dart';

class ActivityPoster extends StatelessWidget {
  const ActivityPoster({
    super.key,
    required this.activity,
    this.borderRadius = 16,
    this.showTitle = false,
  });

  final Activity activity;
  final double borderRadius;
  final bool showTitle;

  static const _palettes = [
    [Color(0xFF3154D9), Color(0xFF6F8BFF)],
    [Color(0xFF007C91), Color(0xFF38B5A5)],
    [Color(0xFF6A3FC4), Color(0xFFCB6CE6)],
    [Color(0xFFDB6A32), Color(0xFFFFB45E)],
    [Color(0xFF245E45), Color(0xFF71B280)],
    [Color(0xFFB12D52), Color(0xFFF06A78)],
  ];

  @override
  Widget build(BuildContext context) {
    final colors = _palettes[activity.paletteIndex % _palettes.length];
    final fallback = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: _GeneratedPoster(activity: activity, showTitle: showTitle),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: (activity.posterUrl ?? '').isEmpty
          ? fallback
          : Image.network(
              activity.posterUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
              loadingBuilder: (context, child, progress) {
                return progress == null ? child : fallback;
              },
            ),
    );
  }
}

class _GeneratedPoster extends StatelessWidget {
  const _GeneratedPoster({required this.activity, required this.showTitle});

  final Activity activity;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 190;
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              right: -34,
              top: -30,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
            ),
            Positioned(
              left: -24,
              bottom: -38,
              child: Transform.rotate(
                angle: -0.45,
                child: Container(
                  width: 110,
                  height: 90,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    color: Colors.black.withValues(alpha: 0.09),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(compact ? 12 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 7 : 9,
                      vertical: compact ? 3 : 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      activity.category.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    _iconForCategory(activity.category),
                    color: Colors.white.withValues(alpha: 0.95),
                    size: showTitle ? (compact ? 26 : 42) : 32,
                  ),
                  if (showTitle) ...[
                    SizedBox(height: compact ? 6 : 12),
                    Text(
                      activity.title,
                      maxLines: compact ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 15 : 22,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  IconData _iconForCategory(String category) => switch (category) {
    'Technology' => Icons.memory_rounded,
    'Music' => Icons.music_note_rounded,
    'Community' => Icons.volunteer_activism_rounded,
    'Sports' => Icons.sports_basketball_rounded,
    'Arts' => Icons.palette_outlined,
    'Culture' => Icons.public_rounded,
    'Skills' => Icons.lightbulb_outline_rounded,
    _ => Icons.auto_awesome_rounded,
  };
}
