import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/club.dart';
import '../services/campus_service.dart';
import '../theme/app_theme.dart';

enum _ClubSection { recruitment, members }

class OrganizerClubScreen extends StatefulWidget {
  const OrganizerClubScreen({super.key, required this.service});

  final CampusService service;

  @override
  State<OrganizerClubScreen> createState() => _OrganizerClubScreenState();
}

class _OrganizerClubScreenState extends State<OrganizerClubScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _advisorController;
  late final TextEditingController _capacityController;
  late List<ClubMember> _members;
  late List<ClubJoinRequest> _requests;
  late ClubRecruitment _club;
  bool _loading = true;
  String? _error;
  _ClubSection _section = _ClubSection.recruitment;
  String _category = 'Technology';
  String? _posterName;
  PlatformFile? _posterFile;

  static const _categories = [
    'Technology',
    'Arts',
    'Music',
    'Sports',
    'Community',
    'Culture',
    'Skills',
  ];

  @override
  void initState() {
    super.initState();
    _club = const ClubRecruitment(
      id: '',
      name: '',
      category: 'Technology',
      description: '',
      advisor: '',
      members: 0,
      capacity: 0,
      paletteIndex: 0,
    );
    _nameController = TextEditingController();
    _descriptionController = TextEditingController();
    _advisorController = TextEditingController();
    _capacityController = TextEditingController();
    _members = [];
    _requests = [];
    _loadClub();
  }

  Future<void> _loadClub() async {
    try {
      final data = await widget.service.getOrganizerClub();
      if (!mounted) return;
      setState(() {
        _club = data.club;
        _members = data.members;
        _requests = data.requests;
        _category = data.club.category;
        _nameController.text = data.club.name;
        _descriptionController.text = data.club.description;
        _advisorController.text = data.club.advisor;
        _capacityController.text = '${data.club.capacity}';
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

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _advisorController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  String? _required(String? value) {
    return value == null || value.trim().isEmpty
        ? 'This field is required.'
        : null;
  }

  void _saveDraft() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Recruitment draft saved.')));
  }

  Future<void> _pickPoster() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
      withData: true,
    );
    if (result == null || result.files.isEmpty || !mounted) return;
    final file = result.files.single;
    if (file.bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to read the selected poster file.'),
          backgroundColor: AppColors.red,
        ),
      );
      return;
    }
    setState(() {
      _posterFile = file;
      _posterName = file.name;
    });
  }

  Future<void> _publishRecruitment() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      final updated = await widget.service.updateClubRecruitment(
        _club.copyWith(
          name: _nameController.text.trim(),
          category: _category,
          description: _descriptionController.text.trim(),
          advisor: _advisorController.text.trim(),
          capacity: int.parse(_capacityController.text),
          posterBytes: _posterFile?.bytes,
          posterFileName: _posterFile?.name,
        ),
      );
      if (!mounted) return;
      setState(() => _club = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Club recruitment published.')),
      );
    } on CampusServiceException catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _approveRequest(ClubJoinRequest request) async {
    try {
      final member = await widget.service.approveClubRequest(request.id);
      if (!mounted) return;
      setState(() {
        _requests = _requests.where((item) => item.id != request.id).toList();
        _members = [..._members, member];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${request.name} was added to the club.')),
      );
    } on CampusServiceException catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _rejectRequest(ClubJoinRequest request) async {
    try {
      await widget.service.rejectClubRequest(request.id);
      if (!mounted) return;
      setState(() {
        _requests = _requests.where((item) => item.id != request.id).toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${request.name}\'s application was rejected.')),
      );
    } on CampusServiceException catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _changePosition(ClubMember member, ClubPosition position) async {
    try {
      final updated = await widget.service.changeClubMemberPosition(
        member.id.isEmpty ? member.studentId : member.id,
        position,
      );
      if (!mounted) return;
      setState(() {
        _members = [
          for (final item in _members)
            if (item.studentId == member.studentId) updated else item,
        ];
      });
    } on CampusServiceException catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _removeMember(ClubMember member) async {
    try {
      await widget.service.removeClubMember(
        member.id.isEmpty ? member.studentId : member.id,
      );
      if (!mounted) return;
      setState(() {
        _members = _members
            .where((item) => item.studentId != member.studentId)
            .toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${member.name} was removed from the club.')),
      );
    } on CampusServiceException catch (error) {
      if (mounted) _showError(error);
    }
  }

  void _showError(CampusServiceException error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error.userMessage),
        backgroundColor: AppColors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _loadClub,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 52),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'My club',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 7),
              const Text(
                'Publish recruitment information and keep your member list organized.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 22),
              Align(
                alignment: Alignment.centerLeft,
                child: SegmentedButton<_ClubSection>(
                  segments: [
                    const ButtonSegment(
                      value: _ClubSection.recruitment,
                      icon: Icon(Icons.campaign_outlined),
                      label: Text('Recruitment'),
                    ),
                    ButtonSegment(
                      value: _ClubSection.members,
                      icon: const Icon(Icons.manage_accounts_outlined),
                      label: Text('Member management (${_requests.length})'),
                    ),
                  ],
                  selected: {_section},
                  onSelectionChanged: (selection) {
                    setState(() => _section = selection.first);
                  },
                ),
              ),
              const SizedBox(height: 22),
              if (_section == _ClubSection.recruitment)
                _buildRecruitmentForm()
              else
                _buildMemberManagement(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecruitmentForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ClubPanel(
            title: 'Club information',
            child: Column(
              children: [
                TextFormField(
                  key: const Key('club-name-field'),
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Club name',
                    prefixIcon: Icon(Icons.groups_2_outlined),
                  ),
                  validator: _required,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('club-description-field'),
                  controller: _descriptionController,
                  minLines: 4,
                  maxLines: 7,
                  decoration: const InputDecoration(
                    labelText: 'Club introduction',
                    alignLabelWithHint: true,
                  ),
                  validator: _required,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('club-advisor-field'),
                  controller: _advisorController,
                  decoration: const InputDecoration(
                    labelText: 'Club advisor',
                    prefixIcon: Icon(Icons.school_outlined),
                  ),
                  validator: _required,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _ClubPanel(
            title: 'Recruitment settings',
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 620;
                final category = DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(
                    labelText: 'Club type',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  items: _categories
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _category = value!),
                );
                final capacity = TextFormField(
                  key: const Key('club-capacity-field'),
                  controller: _capacityController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Member capacity',
                    prefixIcon: Icon(Icons.groups_outlined),
                  ),
                  validator: (value) {
                    final number = int.tryParse(value ?? '');
                    return number == null || number <= 0
                        ? 'Enter a valid capacity.'
                        : null;
                  },
                );
                if (stacked) {
                  return Column(
                    children: [category, const SizedBox(height: 16), capacity],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: category),
                    const SizedBox(width: 16),
                    Expanded(child: capacity),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 18),
          _ClubPanel(
            title: 'Recruitment poster',
            child: InkWell(
              key: const Key('club-poster-upload'),
              onTap: _pickPoster,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 34,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F9FC),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFB9C9DC)),
                ),
                child: Column(
                  children: [
                    if (_posterFile?.bytes != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.memory(
                          _posterFile!.bytes!,
                          key: const Key('club-poster-preview'),
                          height: 260,
                          width: double.infinity,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ] else if ((_club.posterUrl ?? '').isNotEmpty) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.network(
                          _club.posterUrl!,
                          height: 260,
                          width: double.infinity,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Icon(
                      _posterName == null
                          ? Icons.cloud_upload_outlined
                          : Icons.image_outlined,
                      color: AppColors.blue,
                      size: 38,
                    ),
                    const SizedBox(height: 11),
                    Text(
                      _posterName ?? 'Choose a recruitment poster',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'JPG, PNG or WebP · poster is optional',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 12,
            runSpacing: 12,
            children: [
              OutlinedButton.icon(
                key: const Key('save-club-draft-button'),
                onPressed: _saveDraft,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save draft'),
              ),
              FilledButton.icon(
                key: const Key('publish-club-recruitment-button'),
                onPressed: _publishRecruitment,
                icon: const Icon(Icons.campaign_outlined),
                label: const Text('Publish recruitment'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMemberManagement() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final stacked = constraints.maxWidth < 620;
            final cards = [
              _MemberMetric(
                label: 'Active members',
                value: '${_members.length}',
                icon: Icons.groups_2_outlined,
                color: AppColors.blue,
              ),
              _MemberMetric(
                label: 'Pending applications',
                value: '${_requests.length}',
                icon: Icons.pending_actions_outlined,
                color: const Color(0xFFD47B13),
              ),
            ];
            if (stacked) {
              return Column(
                children: [cards[0], const SizedBox(height: 12), cards[1]],
              );
            }
            return Row(
              children: [
                Expanded(child: cards[0]),
                const SizedBox(width: 14),
                Expanded(child: cards[1]),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        Text(
          'New member applications',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        if (_requests.isEmpty)
          const _EmptyRequests()
        else
          for (var index = 0; index < _requests.length; index++) ...[
            _RequestCard(
              request: _requests[index],
              onApprove: () => _approveRequest(_requests[index]),
              onReject: () => _rejectRequest(_requests[index]),
            ),
            if (index < _requests.length - 1) const SizedBox(height: 10),
          ],
        const SizedBox(height: 24),
        Text('Club members', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        _MemberTable(
          members: _members,
          onPositionChanged: _changePosition,
          onRemove: _removeMember,
        ),
      ],
    );
  }
}

class _ClubPanel extends StatelessWidget {
  const _ClubPanel({required this.title, required this.child});

  final String title;
  final Widget child;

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
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _MemberMetric extends StatelessWidget {
  const _MemberMetric({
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
      padding: const EdgeInsets.all(20),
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(label, style: const TextStyle(color: AppColors.muted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.onApprove,
    required this.onReject,
  });

  final ClubJoinRequest request;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked = constraints.maxWidth < 620;
          final identity = Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFFEAF2FC),
                child: Icon(Icons.person_outline, color: AppColors.blue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.name,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${request.studentId} · ${request.position.label}',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    Text(
                      'Applied ${request.appliedAt}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
          final actions = Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: onReject,
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
                child: const Text('Reject'),
              ),
              FilledButton(onPressed: onApprove, child: const Text('Approve')),
            ],
          );
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                identity,
                const SizedBox(height: 14),
                Align(alignment: Alignment.centerRight, child: actions),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: identity),
              const SizedBox(width: 16),
              actions,
            ],
          );
        },
      ),
    );
  }
}

class _MemberTable extends StatelessWidget {
  const _MemberTable({
    required this.members,
    required this.onPositionChanged,
    required this.onRemove,
  });

  final List<ClubMember> members;
  final void Function(ClubMember, ClubPosition) onPositionChanged;
  final ValueChanged<ClubMember> onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(
                  const Color(0xFFF4F7FB),
                ),
                columns: const [
                  DataColumn(label: Text('Student ID')),
                  DataColumn(label: Text('Name')),
                  DataColumn(label: Text('Position')),
                  DataColumn(label: Text('Actions')),
                ],
                rows: members.map((member) {
                  return DataRow(
                    cells: [
                      DataCell(Text(member.studentId)),
                      DataCell(
                        Text(
                          member.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      DataCell(
                        DropdownButton<ClubPosition>(
                          value: member.position,
                          underline: const SizedBox.shrink(),
                          items: ClubPosition.values
                              .map(
                                (position) => DropdownMenuItem(
                                  value: position,
                                  child: Text(position.label),
                                ),
                              )
                              .toList(),
                          onChanged: (position) {
                            if (position != null) {
                              onPositionChanged(member, position);
                            }
                          },
                        ),
                      ),
                      DataCell(
                        IconButton(
                          tooltip: 'Remove member',
                          onPressed: () => onRemove(member),
                          icon: const Icon(
                            Icons.person_remove_outlined,
                            color: AppColors.red,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EmptyRequests extends StatelessWidget {
  const _EmptyRequests();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(Icons.task_alt_rounded, color: AppColors.green, size: 38),
          SizedBox(height: 9),
          Text(
            'All applications have been reviewed',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
