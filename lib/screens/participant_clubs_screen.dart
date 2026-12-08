import 'package:flutter/material.dart';

import '../models/club.dart';
import '../services/campus_service.dart';
import '../theme/app_theme.dart';

enum _ParticipantClubSection { myClubs, joinClubs }

class ParticipantClubsScreen extends StatefulWidget {
  const ParticipantClubsScreen({super.key, required this.service});

  final CampusService service;

  @override
  State<ParticipantClubsScreen> createState() => _ParticipantClubsScreenState();
}

class _ParticipantClubsScreenState extends State<ParticipantClubsScreen> {
  final _searchController = TextEditingController();
  late List<ClubRecruitment> _clubs;
  late List<ClubRecruitment> _myClubs;
  bool _loading = true;
  bool _loadingMyClubs = true;
  String? _error;
  String? _myClubsError;
  _ParticipantClubSection _section = _ParticipantClubSection.myClubs;

  @override
  void initState() {
    super.initState();
    _clubs = [];
    _myClubs = [];
    _loadClubs();
    _loadMyClubs();
  }

  Future<void> _loadClubs() async {
    try {
      final clubs = await widget.service.getClubs();
      if (!mounted) return;
      setState(() {
        _clubs = clubs;
        _loading = false;
        _error = null;
      });
    } on CampusServiceException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.userMessage;
      });
    }
  }

  Future<void> _loadMyClubs() async {
    setState(() {
      _loadingMyClubs = true;
      _myClubsError = null;
    });
    try {
      final clubs = await widget.service.getMyClubs();
      if (!mounted) return;
      setState(() {
        _myClubs = clubs;
        _loadingMyClubs = false;
      });
    } on CampusServiceException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingMyClubs = false;
        _myClubsError = error.userMessage;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ClubRecruitment> get _visibleClubs {
    final query = _searchController.text.trim().toLowerCase();
    final source = _section == _ParticipantClubSection.myClubs
        ? _myClubs
        : _clubs;
    if (query.isEmpty) return source;
    return source.where((club) {
      return club.name.toLowerCase().contains(query) ||
          club.displayName.toLowerCase().contains(query) ||
          club.category.toLowerCase().contains(query) ||
          club.advisor.toLowerCase().contains(query);
    }).toList();
  }

  bool get _activeLoading =>
      _section == _ParticipantClubSection.myClubs ? _loadingMyClubs : _loading;

  String? get _activeError =>
      _section == _ParticipantClubSection.myClubs ? _myClubsError : _error;

  Future<void> _reloadActiveSection() =>
      _section == _ParticipantClubSection.myClubs
      ? _loadMyClubs()
      : _loadClubs();

  Future<void> _showClubDetails(ClubRecruitment club) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _ClubDetailsDialog(
        club: club,
        onApply: club.applicationState == ClubApplicationState.available
            ? () {
                Navigator.of(dialogContext).pop();
                _applyToClub(club);
              }
            : null,
      ),
    );
  }

  Future<void> _applyToClub(ClubRecruitment club) async {
    final position = await showDialog<ClubPosition>(
      context: context,
      builder: (_) => _PositionDialog(clubName: club.displayName),
    );
    if (position == null || !mounted) return;
    try {
      final updated = await widget.service.applyToClub(club.id, position);
      if (!mounted) return;
      setState(() {
        _clubs = [
          for (final item in _clubs)
            if (item.id == club.id) updated else item,
        ];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Application sent for ${position.label}. The club organizer will review it.',
          ),
        ),
      );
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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 52),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'My clubs',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 7),
              Text(
                _section == _ParticipantClubSection.myClubs
                    ? 'View the clubs you have joined and your current role in each community.'
                    : 'Find a community that fits you and choose the role you want to apply for.',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 22),
              Align(
                alignment: Alignment.centerLeft,
                child: SegmentedButton<_ParticipantClubSection>(
                  segments: const [
                    ButtonSegment(
                      value: _ParticipantClubSection.myClubs,
                      icon: Icon(Icons.groups_2_outlined),
                      label: Text('My Clubs'),
                    ),
                    ButtonSegment(
                      value: _ParticipantClubSection.joinClubs,
                      icon: Icon(Icons.group_add_outlined),
                      label: Text('Join Clubs'),
                    ),
                  ],
                  selected: {_section},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _section = selection.first;
                      _searchController.clear();
                    });
                  },
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                key: const Key('club-search-field'),
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Search clubs',
                  hintText: 'Club name, category, or advisor',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 20),
              if (_activeLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_activeError != null)
                Center(
                  child: Column(
                    children: [
                      Text(_activeError!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _reloadActiveSection,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Try again'),
                      ),
                    ],
                  ),
                )
              else if (_visibleClubs.isEmpty)
                _NoClubsFound(
                  myClubs: _section == _ParticipantClubSection.myClubs,
                  hasSearch: _searchController.text.trim().isNotEmpty,
                )
              else
                for (var index = 0; index < _visibleClubs.length; index++) ...[
                  _ClubCard(
                    club: _visibleClubs[index],
                    onOpen: () => _showClubDetails(_visibleClubs[index]),
                    onApply:
                        _visibleClubs[index].applicationState ==
                            ClubApplicationState.available
                        ? () => _applyToClub(_visibleClubs[index])
                        : null,
                  ),
                  if (index < _visibleClubs.length - 1)
                    const SizedBox(height: 16),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ClubCard extends StatelessWidget {
  const _ClubCard({
    required this.club,
    required this.onOpen,
    required this.onApply,
  });

  final ClubRecruitment club;
  final VoidCallback onOpen;
  final VoidCallback? onApply;

  String get _buttonLabel => switch (club.applicationState) {
    ClubApplicationState.available => 'Join club',
    ClubApplicationState.pending => 'Application sent',
    ClubApplicationState.joined => 'Joined',
    ClubApplicationState.full => 'Recruitment full',
    ClubApplicationState.closed => 'Recruitment closed',
  };

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.border),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 690;
              final poster = _ClubPoster(
                club: club,
                width: stacked ? double.infinity : 190,
                height: stacked ? 158 : 205,
              );
              final details = Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      club.displayName,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      club.category,
                      style: const TextStyle(
                        color: AppColors.green,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'Advisor · ${club.advisor}',
                      style: const TextStyle(color: AppColors.locationBlue),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      club.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 16,
                      runSpacing: 12,
                      children: [
                        Text(
                          '${club.members}/${club.capacity} members',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        FilledButton(
                          key: Key('join-club-${club.id}'),
                          onPressed: onApply,
                          style: FilledButton.styleFrom(
                            backgroundColor: onApply == null
                                ? AppColors.muted
                                : AppColors.red,
                          ),
                          child: Text(_buttonLabel),
                        ),
                      ],
                    ),
                    if (club.requestedPosition != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        club.applicationState == ClubApplicationState.joined
                            ? 'Your role · ${club.requestedPosition!.label}'
                            : 'Requested role · ${club.requestedPosition!.label}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              );
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [poster, details],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  poster,
                  Expanded(child: details),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ClubPoster extends StatelessWidget {
  const _ClubPoster({
    required this.club,
    required this.width,
    required this.height,
  });

  final ClubRecruitment club;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    const palettes = [
      [Color(0xFF0B5FC7), Color(0xFF4AA3FF)],
      [Color(0xFF7447C9), Color(0xFFB48EF2)],
      [Color(0xFF9B4D20), Color(0xFFF0A65A)],
      [Color(0xFF147A58), Color(0xFF51B98D)],
      [Color(0xFFB02C4A), Color(0xFFF16C83)],
      [Color(0xFF334B70), Color(0xFF8099BE)],
    ];
    final colors = palettes[club.paletteIndex % palettes.length];
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(21),
          bottomLeft: Radius.circular(21),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Icon(Icons.groups_2_rounded, color: Colors.white, size: 34),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                club.category.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                club.displayName,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PositionDialog extends StatefulWidget {
  const _PositionDialog({required this.clubName});

  final String clubName;

  @override
  State<_PositionDialog> createState() => _PositionDialogState();
}

class _PositionDialogState extends State<_PositionDialog> {
  ClubPosition _position = ClubPosition.member;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Choose a club role'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Your application to ${widget.clubName} will be reviewed by the club organizer.',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 18),
            DropdownButtonFormField<ClubPosition>(
              key: const Key('club-position-field'),
              initialValue: _position,
              decoration: const InputDecoration(
                labelText: 'Position',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              items: ClubPosition.values
                  .map(
                    (position) => DropdownMenuItem(
                      value: position,
                      child: Text(position.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _position = value!),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('submit-club-application-button'),
          onPressed: () => Navigator.of(context).pop(_position),
          child: const Text('Send application'),
        ),
      ],
    );
  }
}

class _ClubDetailsDialog extends StatelessWidget {
  const _ClubDetailsDialog({required this.club, required this.onApply});

  final ClubRecruitment club;
  final VoidCallback? onApply;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      titlePadding: EdgeInsets.zero,
      title: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        child: _ClubPoster(club: club, width: 620, height: 190),
      ),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              club.displayName,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            _DetailLine(icon: Icons.category_outlined, text: club.category),
            _DetailLine(
              icon: Icons.school_outlined,
              text: 'Advisor · ${club.advisor}',
            ),
            _DetailLine(
              icon: Icons.groups_outlined,
              text: '${club.members}/${club.capacity} members',
            ),
            const SizedBox(height: 12),
            const Text(
              'About the club',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              club.description,
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        if (onApply != null)
          FilledButton(
            onPressed: onApply,
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            child: const Text('Join club'),
          ),
      ],
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.blue),
          const SizedBox(width: 9),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _NoClubsFound extends StatelessWidget {
  const _NoClubsFound({required this.myClubs, required this.hasSearch});

  final bool myClubs;
  final bool hasSearch;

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
          const Icon(
            Icons.search_off_rounded,
            size: 48,
            color: AppColors.muted,
          ),
          const SizedBox(height: 12),
          Text(
            hasSearch
                ? 'No clubs match your search'
                : myClubs
                ? 'You have not joined any clubs yet'
                : 'No clubs are available right now',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
