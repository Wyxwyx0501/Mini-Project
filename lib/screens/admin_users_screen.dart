import 'package:flutter/material.dart';

import '../models/admin_user.dart';
import '../models/user_role.dart';
import '../services/admin_service.dart';
import '../theme/app_theme.dart';

enum _StatusFilter { all, active, disabled }

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({
    super.key,
    required this.session,
    required this.useRealApi,
  });

  final AuthSession session;
  final bool useRealApi;

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  late final AdminService _service;
  final _searchController = TextEditingController();
  List<AdminUserAccount> _users = const [];
  UserRole? _roleFilter;
  _StatusFilter _statusFilter = _StatusFilter.all;
  bool _loading = true;
  String? _error;
  String? _busyUserId;

  @override
  void initState() {
    super.initState();
    _service = widget.useRealApi
        ? ApiAdminService(session: widget.session)
        : MockAdminService();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _service.close();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final users = await _service.getUsers();
      if (!mounted) return;
      setState(() {
        _users = users;
        _loading = false;
      });
    } on AdminServiceException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.userMessage;
      });
    }
  }

  List<AdminUserAccount> get _filteredUsers {
    final query = _searchController.text.trim().toLowerCase();
    return _users.where((user) {
      final matchesSearch =
          query.isEmpty ||
          user.username.toLowerCase().contains(query) ||
          user.displayName.toLowerCase().contains(query) ||
          (user.clubName?.toLowerCase().contains(query) ?? false) ||
          (user.studentId?.toLowerCase().contains(query) ?? false);
      final matchesRole = _roleFilter == null || user.role == _roleFilter;
      final matchesStatus = switch (_statusFilter) {
        _StatusFilter.all => true,
        _StatusFilter.active => user.isActive,
        _StatusFilter.disabled => !user.isActive,
      };
      return matchesSearch && matchesRole && matchesStatus;
    }).toList();
  }

  bool _isCurrentAccount(AdminUserAccount user) {
    return user.id == widget.session.userId ||
        user.username == widget.session.username;
  }

  bool _clubHasAnotherOrganizer(String? clubName, {String? exceptUserId}) {
    final normalized = clubName?.trim().toLowerCase() ?? '';
    if (normalized.isEmpty) return false;
    return _users.any(
      (user) =>
          user.id != exceptUserId &&
          user.role == UserRole.organizer &&
          user.clubName?.trim().toLowerCase() == normalized,
    );
  }

  Future<void> _createUser() async {
    final input = await showDialog<AdminUserInput>(
      context: context,
      builder: (_) => const _AccountEditorDialog(),
    );
    if (input == null || !mounted) return;
    if (input.role == UserRole.organizer) {
      if (_clubHasAnotherOrganizer(input.clubName)) {
        _showMessage(
          'This club already has an organizer account.',
          isError: true,
        );
        return;
      }
      final confirmed = await _confirm(
        title: 'Create organizer and club?',
        message: 'Create this organizer account and a new club?',
        confirmLabel: 'Confirm',
        destructive: false,
      );
      if (!confirmed || !mounted) return;
    }
    try {
      final created = await _service.createUser(input);
      if (!mounted) return;
      setState(() => _users = [..._users, created]);
      _showMessage('Account created successfully.');
    } on AdminServiceException catch (error) {
      if (mounted) _showMessage(error.userMessage, isError: true);
    }
  }

  Future<void> _editUser(AdminUserAccount user) async {
    final input = await showDialog<AdminUserInput>(
      context: context,
      builder: (_) => _AccountEditorDialog(account: user),
    );
    if (input == null || !mounted) return;
    if (user.role == UserRole.organizer &&
        (input.role != UserRole.organizer ||
            input.clubName?.trim() != user.clubName?.trim())) {
      _showMessage(
        "The organizer's club assignment cannot be changed here.",
        isError: true,
      );
      return;
    }
    final becomingOrganizer =
        user.role != UserRole.organizer && input.role == UserRole.organizer;
    if (becomingOrganizer) {
      if (_clubHasAnotherOrganizer(input.clubName, exceptUserId: user.id)) {
        _showMessage(
          'This club already has an organizer account.',
          isError: true,
        );
        return;
      }
      final confirmed = await _confirm(
        title: 'Change account role?',
        message: 'Change this account to Organizer and create a new club?',
        confirmLabel: 'Confirm',
        destructive: false,
      );
      if (!confirmed || !mounted) return;
    }
    setState(() => _busyUserId = user.id);
    try {
      final updated = await _service.updateUser(user.id, input);
      if (!mounted) return;
      setState(() {
        _users = [
          for (final item in _users)
            if (item.id == user.id) updated else item,
        ];
        _busyUserId = null;
      });
      _showMessage('Account updated successfully.');
    } on AdminServiceException catch (error) {
      if (!mounted) return;
      setState(() => _busyUserId = null);
      _showMessage(error.userMessage, isError: true);
    }
  }

  Future<void> _toggleStatus(AdminUserAccount user) async {
    final nextActive = !user.isActive;
    final confirmed = await _confirm(
      title: nextActive ? 'Enable account?' : 'Disable account?',
      message: nextActive
          ? '${user.displayName} will be able to sign in again.'
          : '${user.displayName} will no longer be able to use protected features.',
      confirmLabel: nextActive ? 'Enable' : 'Disable',
      destructive: !nextActive,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busyUserId = user.id);
    try {
      await _service.setUserActive(user.id, nextActive);
      if (!mounted) return;
      setState(() {
        _users = [
          for (final item in _users)
            if (item.id == user.id)
              item.copyWith(isActive: nextActive)
            else
              item,
        ];
        _busyUserId = null;
      });
      _showMessage(nextActive ? 'Account enabled.' : 'Account disabled.');
    } on AdminServiceException catch (error) {
      if (!mounted) return;
      setState(() => _busyUserId = null);
      _showMessage(error.userMessage, isError: true);
    }
  }

  Future<void> _deleteUser(AdminUserAccount user) async {
    final confirmed = await _confirm(
      title: 'Delete account?',
      message:
          '${user.displayName} will be removed. The backend may archive the account when related records exist.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busyUserId = user.id);
    try {
      await _service.deleteUser(user.id);
      if (!mounted) return;
      setState(() {
        _users = _users.where((item) => item.id != user.id).toList();
        _busyUserId = null;
      });
      _showMessage('Account deleted.');
    } on AdminServiceException catch (error) {
      if (!mounted) return;
      setState(() => _busyUserId = null);
      _showMessage(error.userMessage, isError: true);
    }
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    required bool destructive,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const Key('confirm-account-action-button'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: destructive
                    ? FilledButton.styleFrom(backgroundColor: AppColors.red)
                    : null,
                child: Text(confirmLabel),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.red : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = _users.where((user) => user.isActive).length;
    final disabled = _users.length - active;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Account management',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Create accounts, update roles, and control access to the platform.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              FilledButton.icon(
                key: const Key('create-account-button'),
                onPressed: _createUser,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Create account'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 720;
              final cards = [
                _AccountMetric(
                  label: 'Total accounts',
                  value: '${_users.length}',
                  icon: Icons.people_alt_outlined,
                  color: AppColors.blue,
                ),
                _AccountMetric(
                  label: 'Active accounts',
                  value: '$active',
                  icon: Icons.verified_user_outlined,
                  color: AppColors.green,
                ),
                _AccountMetric(
                  label: 'Disabled accounts',
                  value: '$disabled',
                  icon: Icons.person_off_outlined,
                  color: AppColors.red,
                ),
              ];
              return stacked
                  ? Column(
                      children: [
                        for (var index = 0; index < cards.length; index++) ...[
                          cards[index],
                          if (index < cards.length - 1)
                            const SizedBox(height: 12),
                        ],
                      ],
                    )
                  : Row(
                      children: [
                        for (var index = 0; index < cards.length; index++) ...[
                          Expanded(child: cards[index]),
                          if (index < cards.length - 1)
                            const SizedBox(width: 14),
                        ],
                      ],
                    );
            },
          ),
          const SizedBox(height: 20),
          _buildFilters(),
          const SizedBox(height: 18),
          if (_loading)
            const _AccountLoading()
          else if (_error != null)
            _AccountError(message: _error!, onRetry: _loadUsers)
          else if (_filteredUsers.isEmpty)
            const _EmptyAccounts()
          else
            _AccountTable(
              users: _filteredUsers,
              currentSession: widget.session,
              busyUserId: _busyUserId,
              onEdit: _editUser,
              onToggleStatus: _toggleStatus,
              onDelete: _deleteUser,
              isCurrentAccount: _isCurrentAccount,
            ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked = constraints.maxWidth < 760;
          final search = TextField(
            key: const Key('account-search-field'),
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Search accounts',
              hintText: 'Username, name, club, or student ID',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          );
          final role = DropdownButtonFormField<UserRole?>(
            initialValue: _roleFilter,
            decoration: const InputDecoration(labelText: 'Role'),
            items: [
              const DropdownMenuItem<UserRole?>(
                value: null,
                child: Text('All roles'),
              ),
              ...UserRole.values.map(
                (value) => DropdownMenuItem<UserRole?>(
                  value: value,
                  child: Text(value.label),
                ),
              ),
            ],
            onChanged: (value) => setState(() => _roleFilter = value),
          );
          final status = DropdownButtonFormField<_StatusFilter>(
            initialValue: _statusFilter,
            decoration: const InputDecoration(labelText: 'Status'),
            items: const [
              DropdownMenuItem(
                value: _StatusFilter.all,
                child: Text('All statuses'),
              ),
              DropdownMenuItem(
                value: _StatusFilter.active,
                child: Text('Active'),
              ),
              DropdownMenuItem(
                value: _StatusFilter.disabled,
                child: Text('Disabled'),
              ),
            ],
            onChanged: (value) => setState(() => _statusFilter = value!),
          );
          if (stacked) {
            return Column(
              children: [
                search,
                const SizedBox(height: 12),
                role,
                const SizedBox(height: 12),
                status,
              ],
            );
          }
          return Row(
            children: [
              Expanded(flex: 2, child: search),
              const SizedBox(width: 12),
              Expanded(child: role),
              const SizedBox(width: 12),
              Expanded(child: status),
            ],
          );
        },
      ),
    );
  }
}

class _AccountMetric extends StatelessWidget {
  const _AccountMetric({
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

class _AccountTable extends StatelessWidget {
  const _AccountTable({
    required this.users,
    required this.currentSession,
    required this.busyUserId,
    required this.onEdit,
    required this.onToggleStatus,
    required this.onDelete,
    required this.isCurrentAccount,
  });

  final List<AdminUserAccount> users;
  final AuthSession currentSession;
  final String? busyUserId;
  final ValueChanged<AdminUserAccount> onEdit;
  final ValueChanged<AdminUserAccount> onToggleStatus;
  final ValueChanged<AdminUserAccount> onDelete;
  final bool Function(AdminUserAccount) isCurrentAccount;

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
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(const Color(0xFFF4F7FB)),
              columns: const [
                DataColumn(label: Text('Account')),
                DataColumn(label: Text('Role')),
                DataColumn(label: Text('Club / Student ID')),
                DataColumn(label: Text('Status')),
                DataColumn(label: Text('Actions')),
              ],
              rows: users.map((user) {
                final busy = busyUserId == user.id;
                final current = isCurrentAccount(user);
                return DataRow(
                  cells: [
                    DataCell(
                      SizedBox(
                        width: 230,
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: const Color(0xFFEAF2FC),
                              child: Icon(
                                user.role.icon,
                                size: 18,
                                color: AppColors.blue,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.displayName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '@${user.username}',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    DataCell(_RoleChip(role: user.role)),
                    DataCell(
                      SizedBox(
                        width: 180,
                        child: Text(
                          user.clubName ?? user.studentId ?? '—',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    DataCell(_StatusChip(isActive: user.isActive)),
                    DataCell(
                      busy
                          ? const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  key: Key('edit-account-${user.id}'),
                                  tooltip: 'Edit account',
                                  onPressed: () => onEdit(user),
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'More account actions',
                                  onSelected: (value) {
                                    if (value == 'status') onToggleStatus(user);
                                    if (value == 'delete') onDelete(user);
                                  },
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 'status',
                                      enabled: !current,
                                      child: Row(
                                        children: [
                                          Icon(
                                            user.isActive
                                                ? Icons.person_off_outlined
                                                : Icons.person_outline_rounded,
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            user.isActive
                                                ? 'Disable account'
                                                : 'Enable account',
                                          ),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      enabled: !current,
                                      child: const Row(
                                        children: [
                                          Icon(
                                            Icons.delete_outline_rounded,
                                            color: AppColors.red,
                                          ),
                                          SizedBox(width: 10),
                                          Text(
                                            'Delete account',
                                            style: TextStyle(
                                              color: AppColors.red,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.role});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final color = switch (role) {
      UserRole.participant => AppColors.blue,
      UserRole.organizer => const Color(0xFF7447C9),
      UserRole.reviewer => const Color(0xFFD47B13),
      UserRole.administrator => AppColors.red,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        role.label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? AppColors.green : AppColors.muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 9, color: color),
        const SizedBox(width: 7),
        Text(
          isActive ? 'Active' : 'Disabled',
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _AccountEditorDialog extends StatefulWidget {
  const _AccountEditorDialog({this.account});

  final AdminUserAccount? account;

  @override
  State<_AccountEditorDialog> createState() => _AccountEditorDialogState();
}

class _AccountEditorDialogState extends State<_AccountEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _usernameController;
  late final TextEditingController _displayNameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _clubNameController;
  late final TextEditingController _studentIdController;
  late UserRole _role;

  bool get _editing => widget.account != null;
  bool get _organizerAssignmentLocked =>
      widget.account?.role == UserRole.organizer;

  @override
  void initState() {
    super.initState();
    final account = widget.account;
    _usernameController = TextEditingController(text: account?.username ?? '');
    _displayNameController = TextEditingController(
      text: account?.displayName ?? '',
    );
    _passwordController = TextEditingController();
    _clubNameController = TextEditingController(text: account?.clubName ?? '');
    _studentIdController = TextEditingController(
      text: account?.studentId ?? '',
    );
    _role = account?.role ?? UserRole.participant;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _displayNameController.dispose();
    _passwordController.dispose();
    _clubNameController.dispose();
    _studentIdController.dispose();
    super.dispose();
  }

  String? _required(String? value) {
    return value == null || value.trim().isEmpty
        ? 'This field is required.'
        : null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      AdminUserInput(
        username: _usernameController.text.trim(),
        displayName: _displayNameController.text.trim(),
        role: _role,
        password: _passwordController.text,
        clubName: _role == UserRole.organizer
            ? _clubNameController.text.trim()
            : null,
        studentId: _role == UserRole.participant
            ? _studentIdController.text.trim()
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_editing ? 'Edit account' : 'Create account'),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  key: const Key('admin-username-field'),
                  controller: _usernameController,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    prefixIcon: Icon(Icons.alternate_email_rounded),
                  ),
                  validator: _required,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('admin-display-name-field'),
                  controller: _displayNameController,
                  decoration: const InputDecoration(
                    labelText: 'Display name',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  validator: _required,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('admin-password-field'),
                  controller: _passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: _editing
                        ? 'New password (optional)'
                        : 'Temporary password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                  ),
                  validator: (value) => !_editing ? _required(value) : null,
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<UserRole>(
                  key: const Key('admin-role-field'),
                  initialValue: _role,
                  decoration: const InputDecoration(
                    labelText: 'Role',
                    prefixIcon: Icon(Icons.admin_panel_settings_outlined),
                  ),
                  items: UserRole.values
                      .map(
                        (role) => DropdownMenuItem(
                          value: role,
                          child: Text(role.label),
                        ),
                      )
                      .toList(),
                  onChanged: _organizerAssignmentLocked
                      ? null
                      : (value) => setState(() => _role = value!),
                ),
                if (_role == UserRole.organizer) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('admin-club-name-field'),
                    controller: _clubNameController,
                    readOnly: _organizerAssignmentLocked,
                    decoration: const InputDecoration(
                      labelText: 'Club name',
                      prefixIcon: Icon(Icons.groups_2_outlined),
                    ),
                    validator: _required,
                  ),
                ],
                if (_role == UserRole.participant) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('admin-student-id-field'),
                    controller: _studentIdController,
                    decoration: const InputDecoration(
                      labelText: 'Student ID',
                      prefixIcon: Icon(Icons.school_outlined),
                    ),
                    validator: _required,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('save-account-button'),
          onPressed: _submit,
          child: Text(_editing ? 'Save changes' : 'Create account'),
        ),
      ],
    );
  }
}

class _AccountLoading extends StatelessWidget {
  const _AccountLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 80),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class _AccountError extends StatelessWidget {
  const _AccountError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 60),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 46, color: AppColors.red),
          const SizedBox(height: 13),
          const Text(
            'Unable to load accounts',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 18),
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

class _EmptyAccounts extends StatelessWidget {
  const _EmptyAccounts();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 70),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(Icons.person_search_outlined, size: 46, color: AppColors.muted),
          SizedBox(height: 13),
          Text(
            'No accounts match these filters',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
