import 'package:flutter/material.dart';

import '../models/activity.dart';
import '../models/user_role.dart';
import '../theme/app_theme.dart';
import '../widgets/campus_bottom_nav.dart';
import '../widgets/campus_header.dart';

class OrganizerActivityFormView extends StatefulWidget {
  const OrganizerActivityFormView({
    super.key,
    this.initialActivity,
    required this.onSubmit,
    this.submitLabel = 'Submit for review',
  });

  final Activity? initialActivity;
  final ValueChanged<Activity> onSubmit;
  final String submitLabel;

  @override
  State<OrganizerActivityFormView> createState() =>
      _OrganizerActivityFormViewState();
}

class _OrganizerActivityFormViewState extends State<OrganizerActivityFormView> {
  static const _categories = [
    'Workshop',
    'Technology',
    'Music',
    'Community',
    'Skills',
    'Arts',
    'Culture',
    'Sports',
  ];
  static const _locations = [
    'Innovation Hall · Room 204',
    'Engineering Center · Atrium',
    'South Lawn Stage',
    'Student Center · Studio B',
    'Library · Collaboration Room',
    'Central Campus Square',
    'Sports Center · Court 3',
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
  late String _location;
  String? _posterName;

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
    _startController = TextEditingController(text: activity?.time ?? '');
    _endController = TextEditingController(text: activity?.time ?? '');
    _deadlineController = TextEditingController();
    _capacityController = TextEditingController(
      text: activity?.capacity.toString() ?? '',
    );
    _category = _categories.contains(activity?.category)
        ? activity!.category
        : _categories.first;
    _location = _locations.contains(activity?.location)
        ? activity!.location
        : _locations.first;
    if (activity != null) _posterName = 'current-poster.jpg';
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

  Future<void> _pickDateTime(TextEditingController controller) async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(2026, 12, 2),
      firstDate: DateTime(2026, 1, 1),
      lastDate: DateTime(2028, 12, 31),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 14, minute: 0),
    );
    if (time == null || !mounted) return;
    controller.text =
        '${_monthName(date.month)} ${date.day.toString().padLeft(2, '0')}, '
        '${date.year} · ${time.format(context)}';
  }

  Future<void> _pickDeadline() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(2026, 11, 30),
      firstDate: DateTime(2026, 1, 1),
      lastDate: DateTime(2028, 12, 31),
    );
    if (date == null) return;
    _deadlineController.text =
        '${_monthName(date.month)} ${date.day.toString().padLeft(2, '0')}, ${date.year}';
  }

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

  void _saveDraft() {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Draft saved.')));
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final current = widget.initialActivity;
    final activity = Activity(
      id: current?.id ?? 'activity-${DateTime.now().millisecondsSinceEpoch}',
      title: _titleController.text.trim(),
      time: '${_startController.text} – ${_endController.text}',
      location: _location,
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
                          initialValue: _location,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Location',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                          items: _locations
                              .map(
                                (value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(
                                    value,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _location = value!),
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
                        controller: _startController,
                        label: 'Start time',
                        onPressed: () => _pickDateTime(_startController),
                        validator: _required,
                      ),
                      const SizedBox(height: 16),
                      _DateTimeField(
                        controller: _endController,
                        label: 'End time',
                        onPressed: () => _pickDateTime(_endController),
                        validator: _required,
                      ),
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final stacked = constraints.maxWidth < 660;
                          final deadline = _DateTimeField(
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
                    onTap: () => setState(
                      () => _posterName = 'campus-activity-poster.jpg',
                    ),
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
                            'JPG or PNG · poster is optional',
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
                    OutlinedButton.icon(
                      key: const Key('save-draft-button'),
                      onPressed: _saveDraft,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Save draft'),
                    ),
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
  });

  final Activity activity;
  final ValueChanged<Activity> onSubmit;
  final ValueChanged<int> onNavigate;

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
    required this.controller,
    required this.label,
    required this.onPressed,
    required this.validator,
  });

  final TextEditingController controller;
  final String label;
  final VoidCallback onPressed;
  final FormFieldValidator<String> validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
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
