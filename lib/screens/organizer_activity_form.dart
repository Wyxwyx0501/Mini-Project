import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/activity.dart';
import '../models/user_role.dart';
import '../services/campus_service.dart';
import '../theme/app_theme.dart';
import '../widgets/campus_bottom_nav.dart';
import '../widgets/campus_header.dart';

class OrganizerActivityFormView extends StatefulWidget {
  const OrganizerActivityFormView({
    super.key,
    this.initialActivity,
    required this.onSubmit,
    required this.service,
    this.submitLabel = 'Submit for review',
  });

  final Activity? initialActivity;
  final ValueChanged<Activity> onSubmit;
  final String submitLabel;
  final CampusService service;

  @override
  State<OrganizerActivityFormView> createState() =>
      _OrganizerActivityFormViewState();
}

class _OrganizerActivityFormViewState extends State<OrganizerActivityFormView> {
  static const _defaultCategories = [
    'Workshop',
    'Technology',
    'Music',
    'Community',
    'Skills',
    'Arts',
    'Culture',
    'Sports',
  ];
  static const _defaultVenues = [
    VenueOption(id: 'venue-001', name: 'Innovation Hall · Room 204'),
    VenueOption(id: 'venue-002', name: 'Engineering Center · Atrium'),
    VenueOption(id: 'venue-003', name: 'South Lawn Stage'),
    VenueOption(id: 'venue-004', name: 'Student Center · Studio B'),
    VenueOption(id: 'venue-005', name: 'Library · Collaboration Room'),
    VenueOption(id: 'venue-006', name: 'Central Campus Square'),
    VenueOption(id: 'venue-007', name: 'Sports Center · Court 3'),
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _coordinatorController;
  late final TextEditingController _scheduleController;
  late final TextEditingController _startController;
  late final TextEditingController _endController;
  late final TextEditingController _deadlineController;
  late final TextEditingController _capacityController;
  late String _category;
  late String _venueId;
  List<String> _categories = _defaultCategories;
  List<VenueOption> _venues = _defaultVenues;
  DateTime? _startAt;
  DateTime? _endAt;
  DateTime? _deadlineAt;
  String? _posterName;
  PlatformFile? _posterFile;

  bool get _editing => widget.initialActivity != null;

  @override
  void initState() {
    super.initState();
    final activity = widget.initialActivity;
    _titleController = TextEditingController(text: activity?.title ?? '');
    _descriptionController = TextEditingController(
      text: activity?.description ?? '',
    );
    _coordinatorController = TextEditingController(
      text: activity?.coordinator ?? '',
    );
    _scheduleController = TextEditingController(text: activity?.schedule ?? '');
    _startAt = DateTime.tryParse(activity?.startTime ?? '');
    _endAt = DateTime.tryParse(activity?.endTime ?? '');
    _deadlineAt = DateTime.tryParse(activity?.registrationDeadline ?? '');
    _startController = TextEditingController(
      text: _startAt == null
          ? activity?.time ?? ''
          : _displayDateTime(_startAt!),
    );
    _endController = TextEditingController(
      text: _endAt == null ? activity?.time ?? '' : _displayDateTime(_endAt!),
    );
    _deadlineController = TextEditingController(
      text: _deadlineAt == null ? '' : _displayDateTime(_deadlineAt!),
    );
    _capacityController = TextEditingController(
      text: activity?.capacity.toString() ?? '',
    );
    _category = _defaultCategories.contains(activity?.category)
        ? activity!.category
        : _defaultCategories.first;
    final initialVenue = _defaultVenues.where(
      (venue) =>
          venue.id == activity?.venueId || venue.name == activity?.location,
    );
    _venueId = initialVenue.isEmpty
        ? _defaultVenues.first.id
        : initialVenue.first.id;
    if (activity != null) _posterName = 'current-poster.jpg';
    _loadOptions();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _coordinatorController.dispose();
    _scheduleController.dispose();
    _startController.dispose();
    _endController.dispose();
    _deadlineController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      final results = await Future.wait<dynamic>([
        widget.service.getActivityCategories(),
        widget.service.getVenues(),
      ]);
      if (!mounted) return;
      final categories = results[0] as List<String>;
      final venues = results[1] as List<VenueOption>;
      setState(() {
        if (categories.isNotEmpty) {
          _categories = categories;
          if (!_categories.contains(_category)) _category = _categories.first;
        }
        if (venues.isNotEmpty) {
          _venues = venues;
          final current = widget.initialActivity;
          final match = venues.where(
            (venue) =>
                venue.id == current?.venueId || venue.name == current?.location,
          );
          if (match.isNotEmpty) {
            _venueId = match.first.id;
          } else if (!venues.any((venue) => venue.id == _venueId)) {
            _venueId = venues.first.id;
          }
        }
      });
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

  Future<DateTime?> _chooseDateTime({DateTime? initialValue}) async {
    final initial = initialValue ?? DateTime(2026, 12, 2, 14);
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2026, 1, 1),
      lastDate: DateTime(2028, 12, 31),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickStartTime() async {
    final value = await _chooseDateTime(initialValue: _startAt);
    if (value == null || !mounted) return;
    final invalidatesEnd = _endAt != null && !_endAt!.isAfter(value);
    setState(() {
      _startAt = value;
      _startController.text = _displayDateTime(value);
      if (invalidatesEnd) {
        _endAt = null;
        _endController.clear();
      }
    });
    if (invalidatesEnd) {
      _showTimeError('Please choose an end time after the start time.');
    }
  }

  Future<void> _pickEndTime() async {
    if (_startAt == null) {
      _showTimeError('Please choose the start time first.');
      return;
    }
    final value = await _chooseDateTime(
      initialValue: _endAt ?? _startAt!.add(const Duration(hours: 1)),
    );
    if (value == null || !mounted) return;
    if (!value.isAfter(_startAt!)) {
      _showTimeError('End time must be after the start time.');
      return;
    }
    setState(() {
      _endAt = value;
      _endController.text = _displayDateTime(value);
    });
  }

  void _showTimeError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.red),
    );
  }

  Future<void> _pickDeadline() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(2026, 11, 30),
      firstDate: DateTime(2026, 1, 1),
      lastDate: DateTime(2028, 12, 31),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 23, minute: 59),
    );
    if (time == null) return;
    _deadlineAt = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    _deadlineController.text = _displayDateTime(_deadlineAt!);
  }

  String _displayDateTime(DateTime value) =>
      '${_monthName(value.month)} ${value.day.toString().padLeft(2, '0')}, '
      '${value.year} · '
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  String _monthName(int month) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][month - 1];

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

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (_startAt == null || _endAt == null || !_endAt!.isAfter(_startAt!)) {
      _showTimeError('End time must be after the start time.');
      return;
    }
    final current = widget.initialActivity;
    final activity = Activity(
      id: current?.id ?? 'activity-${DateTime.now().millisecondsSinceEpoch}',
      title: _titleController.text.trim(),
      time: '${_startController.text} – ${_endController.text}',
      location: _venues.firstWhere((venue) => venue.id == _venueId).name,
      category: _category,
      description: _descriptionController.text.trim(),
      organizer: current?.organizer ?? 'Campus Organizer Collective',
      coordinator: _coordinatorController.text.trim(),
      schedule: _scheduleController.text.trim(),
      participants: current?.participants ?? 0,
      capacity: int.parse(_capacityController.text),
      registrationState:
          current?.registrationState ?? RegistrationState.available,
      paletteIndex: current?.paletteIndex ?? 0,
      venueId: _venueId,
      startTime: _startAt?.toIso8601String(),
      endTime: _endAt?.toIso8601String(),
      registrationDeadline: _deadlineAt?.toIso8601String(),
      posterBytes: _posterFile?.bytes,
      posterFileName: _posterFile?.name,
    );
    widget.onSubmit(activity);
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 52),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _editing ? 'Modify activity' : 'Create an activity',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 7),
                Text(
                  _editing
                      ? 'Update the information below and send it back for review.'
                      : 'Share the details your reviewer and participants need.',
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 24),
                _FormSection(
                  title: 'Activity information',
                  child: Column(
                    children: [
                      TextFormField(
                        key: const Key('activity-title-field'),
                        controller: _titleController,
                        decoration: const InputDecoration(
                          labelText: 'Activity name',
                          prefixIcon: Icon(Icons.event_outlined),
                        ),
                        validator: _required,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _descriptionController,
                        minLines: 4,
                        maxLines: 6,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          alignLabelWithHint: true,
                        ),
                        validator: _required,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _coordinatorController,
                        decoration: const InputDecoration(
                          labelText: 'Activity coordinator',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                        validator: _required,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _scheduleController,
                        minLines: 3,
                        maxLines: 5,
                        decoration: const InputDecoration(
                          labelText: 'Activity schedule',
                          alignLabelWithHint: true,
                        ),
                        validator: _required,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _FormSection(
                  title: 'Category and venue',
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final stacked = constraints.maxWidth < 660;
                      final fields = [
                        DropdownButtonFormField<String>(
                          initialValue: _category,
                          decoration: const InputDecoration(
                            labelText: 'Activity type',
                            prefixIcon: Icon(Icons.category_outlined),
                          ),
                          items: _categories
                              .map(
                                (value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(value),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _category = value!),
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: _venueId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Location',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                          items: _venues
                              .map(
                                (value) => DropdownMenuItem(
                                  value: value.id,
                                  child: Text(
                                    value.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _venueId = value!),
                        ),
                      ];
                      if (stacked) {
                        return Column(
                          children: [
                            fields[0],
                            const SizedBox(height: 16),
                            fields[1],
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: fields[0]),
                          const SizedBox(width: 16),
                          Expanded(child: fields[1]),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),
                _FormSection(
                  title: 'Time and capacity',
                  child: Column(
                    children: [
                      _DateTimeField(
                        fieldKey: const Key('activity-start-time-field'),
                        controller: _startController,
                        label: 'Start time',
                        onPressed: _pickStartTime,
                        validator: _required,
                      ),
                      const SizedBox(height: 16),
                      _DateTimeField(
                        fieldKey: const Key('activity-end-time-field'),
                        controller: _endController,
                        label: 'End time',
                        onPressed: _pickEndTime,
                        validator: _required,
                      ),
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final stacked = constraints.maxWidth < 660;
                          final deadline = _DateTimeField(
                            fieldKey: const Key(
                              'activity-registration-deadline-field',
                            ),
                            controller: _deadlineController,
                            label: 'Registration deadline',
                            onPressed: _pickDeadline,
                            validator: _required,
                          );
                          final capacity = TextFormField(
                            controller: _capacityController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Capacity',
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
                              children: [
                                deadline,
                                const SizedBox(height: 16),
                                capacity,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: deadline),
                              const SizedBox(width: 16),
                              Expanded(child: capacity),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _FormSection(
                  title: 'Recruitment poster',
                  child: InkWell(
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
                                key: const Key('activity-poster-preview'),
                                height: 260,
                                width: double.infinity,
                                fit: BoxFit.contain,
                              ),
                            ),
                            const SizedBox(height: 16),
                          ] else if (_editing &&
                              (widget.initialActivity?.posterUrl ?? '')
                                  .isNotEmpty) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.network(
                                widget.initialActivity!.posterUrl!,
                                height: 260,
                                width: double.infinity,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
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
                            _posterName ?? 'Choose a poster image',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 5),
                          const Text(
                            'JPG, PNG or WebP · poster is optional',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    FilledButton.icon(
                      key: const Key('submit-activity-button'),
                      onPressed: _submit,
                      icon: const Icon(Icons.send_outlined),
                      label: Text(widget.submitLabel),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class OrganizerActivityEditScreen extends StatelessWidget {
  const OrganizerActivityEditScreen({
    super.key,
    required this.activity,
    required this.onSubmit,
    required this.onNavigate,
    required this.service,
  });

  final Activity activity;
  final ValueChanged<Activity> onSubmit;
  final ValueChanged<int> onNavigate;
  final CampusService service;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CampusHeader(
        role: UserRole.organizer,
        showSearch: false,
        showBack: true,
      ),
      body: OrganizerActivityFormView(
        initialActivity: activity,
        submitLabel: 'Resubmit for review',
        onSubmit: onSubmit,
        service: service,
      ),
      bottomNavigationBar: CampusBottomNav(
        role: UserRole.organizer,
        currentIndex: 1,
        onSelected: onNavigate,
      ),
    );
  }
}

class _DateTimeField extends StatelessWidget {
  const _DateTimeField({
    required this.fieldKey,
    required this.controller,
    required this.label,
    required this.onPressed,
    required this.validator,
  });

  final Key fieldKey;
  final TextEditingController controller;
  final String label;
  final VoidCallback onPressed;
  final FormFieldValidator<String> validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: fieldKey,
      controller: controller,
      readOnly: true,
      onTap: onPressed,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.schedule_outlined),
        suffixIcon: IconButton(
          tooltip: 'Choose $label',
          onPressed: onPressed,
          icon: const Icon(Icons.calendar_month_outlined),
        ),
      ),
      validator: validator,
    );
  }
}

class _FormSection extends StatelessWidget {
  const _FormSection({required this.title, required this.child});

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
