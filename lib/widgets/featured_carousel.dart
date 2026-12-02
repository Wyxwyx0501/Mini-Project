import 'dart:async';

import 'package:flutter/material.dart';

import '../models/activity.dart';
import '../theme/app_theme.dart';
import 'activity_poster.dart';

class FeaturedCarousel extends StatefulWidget {
  const FeaturedCarousel({
    super.key,
    required this.activities,
    required this.onOpen,
  });

  final List<Activity> activities;
  final ValueChanged<Activity> onOpen;

  @override
  State<FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<FeaturedCarousel> {
  late final PageController _controller;
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) => _next());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (widget.activities.isEmpty || !_controller.hasClients) return;
    final wrapped = index % widget.activities.length;
    _controller.animateToPage(
      wrapped,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  void _next() => _goTo(_index + 1);

  void _previous() =>
      _goTo(_index - 1 < 0 ? widget.activities.length - 1 : _index - 1);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 680;
        return SizedBox(
          height: compact ? 264 : 360,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Stack(
              children: [
                PageView.builder(
                  key: const Key('featured-carousel'),
                  controller: _controller,
                  itemCount: widget.activities.length,
                  onPageChanged: (value) => setState(() => _index = value),
                  itemBuilder: (context, index) {
                    final activity = widget.activities[index];
                    return InkWell(
                      onTap: () => widget.onOpen(activity),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ActivityPoster(
                            activity: activity,
                            borderRadius: 0,
                            showTitle: false,
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  Color(0xD90B1C36),
                                  Color(0x8A0B1C36),
                                  Color(0x000B1C36),
                                ],
                                stops: [0, 0.55, 1],
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              compact ? 64 : 58,
                              compact ? 28 : 56,
                              compact ? 64 : 52,
                              44,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: compact ? 380 : 540,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.28,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'FEATURED THIS WEEK',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          letterSpacing: 1.15,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      activity.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: compact ? 28 : 42,
                                        height: 1.06,
                                        letterSpacing: -0.8,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      '${activity.time}  ·  ${activity.location}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.9,
                                        ),
                                        fontSize: compact ? 13 : 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                Positioned(
                  left: 16,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _CarouselArrow(
                      tooltip: 'Previous slide',
                      icon: Icons.chevron_left_rounded,
                      onPressed: _previous,
                    ),
                  ),
                ),
                Positioned(
                  right: 16,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _CarouselArrow(
                      tooltip: 'Next slide',
                      icon: Icons.chevron_right_rounded,
                      onPressed: _next,
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 17,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(widget.activities.length, (index) {
                      final selected = index == _index;
                      return Semantics(
                        button: true,
                        label: 'Show slide ${index + 1}',
                        child: GestureDetector(
                          onTap: () => _goTo(index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: selected ? 12 : 9,
                            height: selected ? 12 : 9,
                            margin: const EdgeInsets.symmetric(horizontal: 5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: selected ? AppColors.red : Colors.white,
                              border: Border.all(
                                color: Colors.black.withValues(alpha: 0.12),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CarouselArrow extends StatelessWidget {
  const _CarouselArrow({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: const Color(0x8F0A1A31),
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 44),
      ),
      icon: Icon(icon, size: 28),
    );
  }
}
