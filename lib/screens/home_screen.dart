import 'package:flutter/material.dart';

import '../models/activity.dart';
import '../models/user_role.dart';
import '../services/campus_service.dart';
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
    required this.service,
    this.initialActivityId,
  });

  final UserRole role;
  final String searchQuery;
  final ValueChanged<int> onNavigate;
  final CampusService service;
  final String? initialActivityId;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _pageSize = 20;
  final _scrollController = ScrollController();
  int _pageIndex = 0;
  int _pageCount = 1;
  int _total = 0;
  List<Activity> _activities = const [];
  List<Activity> _featured = const [];
  bool _loading = true;
  String? _error;
  String? _busyActivityId;
  bool _showScrollToTop = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _loadActivities(loadFeatured: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openLinkedActivity();
    });
  }

  Future<void> _openLinkedActivity() async {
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

    try {
      final activity = await widget.service.getActivity(activityId);
      if (!mounted) return;
      await _openActivity(activity);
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
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchQuery != widget.searchQuery) {
      _pageIndex = 0;
      _loadActivities();
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    }
  }

  Future<void> _loadActivities({bool loadFeatured = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final pageFuture = widget.service.getActivities(
        page: _pageIndex + 1,
        pageSize: _pageSize,
        search: widget.searchQuery,
      );
      final featuredFuture = loadFeatured || _featured.isEmpty
          ? widget.service.getFeaturedActivities(limit: 5)
          : Future.value(_featured);
      final results = await Future.wait<dynamic>([pageFuture, featuredFuture]);
      if (!mounted) return;
      final page = results[0] as PageResult<Activity>;
      setState(() {
        _activities = page.items;
        _pageCount = page.totalPages;
        _total = page.total;
        _featured = results[1] as List<Activity>;
        _loading = false;
      });
    } on CampusServiceException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.userMessage;
      });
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

  Future<bool> _register(Activity activity) async {
    if (widget.role != UserRole.participant) return false;
    if (_busyActivityId != null) return false;
    setState(() => _busyActivityId = activity.id);
    try {
      final updated = await widget.service.registerForActivity(activity.id);
      if (!mounted) return false;
      setState(() {
        _activities = [
          for (final item in _activities)
            if (item.id == updated.id) updated else item,
        ];
        _featured = [
          for (final item in _featured)
            if (item.id == updated.id) updated else item,
        ];
        _busyActivityId = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('You are registered for ${activity.title}.')),
      );
      return true;
    } on CampusServiceException catch (error) {
      if (!mounted) return false;
      setState(() => _busyActivityId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.userMessage),
          backgroundColor: AppColors.red,
        ),
      );
      return false;
    }
  }

  Future<void> _openActivity(Activity activity) async {
    Activity detail;
    try {
      detail = await widget.service.getActivity(activity.id);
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
        builder: (_) => ActivityDetailScreen(
          activity: detail,
          role: widget.role,
          initialRegistrationState: detail.registrationState,
          onRegister: () => _register(detail),
          onNavigate: (index) {
            Navigator.of(context).pop();
            widget.onNavigate(index);
          },
        ),
      ),
    );
  }

  void _changePage(int index) {
    _pageIndex = index;
    _loadActivities();
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final start = _total == 0 ? 0 : _pageIndex * _pageSize + 1;
    final end = (_pageIndex * _pageSize + _activities.length).clamp(0, _total);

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
                  if (_pageIndex == 0 && _featured.isNotEmpty) ...[
                    FeaturedCarousel(
                      activities: _featured,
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
                                  : '$_total activities match “${widget.searchQuery.trim()}”.',
                              style: const TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _total == 0 ? '0 events' : '$start–$end of $_total',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 80),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null)
                    _HomeLoadError(message: _error!, onRetry: _loadActivities)
                  else if (_activities.isEmpty)
                    const _EmptyResults()
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 920 ? 2 : 1;
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _activities.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 18,
                                mainAxisSpacing: 18,
                                mainAxisExtent: 222,
                              ),
                          itemBuilder: (context, index) {
                            final activity = _activities[index];
                            return ActivityCard(
                              activity: activity,
                              role: widget.role,
                              registrationState: activity.registrationState,
                              onOpen: () => _openActivity(activity),
                              onRegister: _busyActivityId == null
                                  ? () => _register(activity)
                                  : () {},
                            );
                          },
                        );
                      },
                    ),
                  const SizedBox(height: 34),
                  if (!_loading && _error == null && _total > 0)
                    _Pagination(
                      pageCount: _pageCount,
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

class _HomeLoadError extends StatelessWidget {
  const _HomeLoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 48, color: AppColors.red),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}
