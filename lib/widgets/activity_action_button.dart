import 'package:flutter/material.dart';

import '../models/activity.dart';
import '../models/user_role.dart';
import '../theme/app_theme.dart';

class ActivityActionButton extends StatelessWidget {
  const ActivityActionButton({
    super.key,
    required this.role,
    required this.state,
    required this.onPressed,
    this.wide = false,
  });

  final UserRole role;
  final RegistrationState state;
  final VoidCallback? onPressed;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final participant = role == UserRole.participant;
    final enabled = participant && state == RegistrationState.available;
    final label = !participant
        ? 'Unavailable'
        : switch (state) {
            RegistrationState.available => 'Register',
            RegistrationState.registered => 'Registered',
            RegistrationState.full => 'Full',
            RegistrationState.closed => 'Registration closed',
            RegistrationState.unavailable => 'Unable to register',
          };

    return SizedBox(
      width: wide ? 190 : 108,
      height: wide ? 52 : 42,
      child: FilledButton(
        onPressed: enabled ? onPressed : null,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          backgroundColor: AppColors.red,
          disabledBackgroundColor: const Color(0xFFB9C1CC),
          disabledForegroundColor: Colors.white,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: wide ? 15 : 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
