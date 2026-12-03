import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models/activity.dart';
import '../models/user_role.dart';
import '../theme/app_theme.dart';
import '../widgets/activity_card.dart';
import '../widgets/featured_carousel.dart';
import 'activity_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.role,
    required this.searchQuery,
    required this.onNavigate,
    this.initialActivityId,
  });

  final UserRole role;
  final String searchQuery;
  final ValueChanged<int> onNavigate;
  final String? initialActivityId;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _pageSize = 20;
  final _scrollController = ScrollController();
  final Set<String> _registeredActivityIds = {};
  int _pageIndex = 0;
  bool _showScrollToTop = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openLinkedActivity();
    });
  }

  void _openLinkedActivity() {
    final activityId = widget.initialActivityId?.trim();
    if (activityId == null || activityId.isEmpty) return;
    if (widget.role != UserRole.participant) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sign in as a participant to use this activity link.'),
        ),
      );
      return;
    }

    for (final activity in mockActivities) {
      if (activity.id == activityId) {
        _openActivity(activity);
        return;
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Activity not found for this link.')),
    );
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchQuery != widget.searchQuery) {
      setState(() => _pageIndex = 0);
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  void _handleScroll() {
    final shouldShow = _scrollController.offset > 480;
    if (shouldShow != _showScrollToTop) {
      setState(() => _showScrollToTop = shouldShow);
    }
  }

  List<Activity> get _filteredActivities {
    final query = widget.searchQuery.trim().toLowerCase();
    if (query.isEmpty) return mockActivities;
    return mockActivities
        .where(
          (activity) =>
              activity.title.toLowerCase().contains(query) ||
              activity.location.toLowerCase().contains(query) ||
              activity.category.toLowerCase().contains(query),
        )
        .toList();
  }

  RegistrationState _stateFor(Activity activity) {
    if (_registeredActivityIds.contains(activity.id)) {
      return RegistrationState.registered;
    }
    return activity.registrationState;
  }

  void _register(Activity activity) {
    if (widget.role != UserRole.participant) return;
    setState(() => _registeredActivityIds.add(activity.id));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('You are registered for ${activity.title}.')),
    );
  }

  void _openActivity(Activity activity) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ActivityDetailScreen(
          activity: activity,
          role: widget.role,
          initialRegistrationState: _stateFor(activity),
          onRegister: () => _register(activity),
          onNavigate: (index) {
            Navigator.of(context).pop();
            widget.onNavigate(index);
          },
        ),
      ),
    );
  }

  void _changePage(int index) {
    setState(() => _pageIndex = index);
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredActivities;
    final pageCount = math.max(1, (filtered.length / _pageSize).ceil());
    if (_pageIndex >= pageCount) _pageIndex = pageCount - 1;
    final start = _pageIndex * _pageSize;
    final end = math.min(start + _pageSize, filtered.length);
    final pageItems = start < filtered.length
        ? filtered.sublist(start, end)
        : const <Activity>[];

    return Stack(
      children: [
        SingleChildScrollView(
          key: const Key('home-scroll-view'),
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1220),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_pageIndex == 0) ...[
                    FeaturedCarousel(
                      activities: mockActivities.take(5).toList(),
                      onOpen: _openActivity,
                    ),
                    const SizedBox(height: 34),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.searchQuery.trim().isEmpty
                                  ? 'Explore campus events'
                                  : 'Search results',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 7),
                            Text(
                              widget.searchQuery.trim().isEmpty
                                  ? 'Find something worth showing up for.'
                                  : '${filtered.length} activities match “${widget.searchQuery.trim()}”.',
                              style: const TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        filtered.isEmpty
                            ? '0 events'
                            : '${start + 1}–$end of ${filtered.length}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (pageItems.isEmpty)
                    const _EmptyResults()
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 920 ? 2 : 1;
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: pageItems.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 18,
                                mainAxisSpacing: 18,
                                mainAxisExtent: 222,
                              ),
                          itemBuilder: (context, index) {
                            final activity = pageItems[index];
                            return ActivityCard(
                              activity: activity,
                              role: widget.role,
                              registrationState: _stateFor(activity),
                              onOpen: () => _openActivity(activity),
                              onRegister: () => _register(activity),
                            );
                          },
                        );
                      },
                    ),
                  const SizedBox(height: 34),
                  if (filtered.isNotEmpty)
                    _Pagination(
                      pageCount: pageCount,
                      currentIndex: _pageIndex,
                      onChanged: _changePage,
                    ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 24,
          bottom: 22,
          child: AnimatedScale(
            scale: _showScrollToTop ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            child: FloatingActionButton.small(
              key: const Key('scroll-to-top'),
              tooltip: 'Back to top',
              onPressed: () => _scrollController.animateTo(
                0,
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
              ),
              backgroundColor: AppColors.ink,
              foregroundColor: Colors.white,
              child: const Icon(Icons.arrow_upward_rounded),
            ),
          ),
        ),
      ],
    );
  }
}

class _Pagination extends StatelessWidget {
  const _Pagination({
    required this.pageCount,
    required this.currentIndex,
    required this.onChanged,
  });

  final int pageCount;
  final int currentIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          IconButton.outlined(
            tooltip: 'Previous page',
            onPressed: currentIndex > 0
                ? () => onChanged(currentIndex - 1)
                : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          for (var index = 0; index < pageCount; index++)
            SizedBox(
              width: 42,
              height: 42,
              child: index == currentIndex
                  ? FilledButton(
                      onPressed: () => onChanged(index),
                      style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                      child: Text('${index + 1}'),
                    )
                  : OutlinedButton(
                      onPressed: () => onChanged(index),
                      style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                      child: Text('${index + 1}'),
                    ),
            ),
          IconButton.outlined(
            tooltip: 'Next page',
            onPressed: currentIndex < pageCount - 1
                ? () => onChanged(currentIndex + 1)
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults();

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
          Icon(Icons.search_off_rounded, size: 50, color: AppColors.muted),
          SizedBox(height: 14),
          Text(
            'No activities found',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 6),
          Text(
            'Try a different activity name, category, or location.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
