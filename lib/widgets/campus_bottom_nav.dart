import 'package:flutter/material.dart';

import '../models/user_role.dart';
import '../theme/app_theme.dart';

class CampusDestination {
  const CampusDestination({
    required this.label,
    required this.icon,
    this.featured = false,
  });

  final String label;
  final IconData icon;
  final bool featured;
}

List<CampusDestination> destinationsForRole(UserRole role) => switch (role) {
  UserRole.participant => const [
    CampusDestination(label: 'Home', icon: Icons.home_rounded),
    CampusDestination(label: 'My Events', icon: Icons.event_note_rounded),
    CampusDestination(
      label: 'Scan',
      icon: Icons.qr_code_scanner_rounded,
      featured: true,
    ),
    CampusDestination(label: 'Join Clubs', icon: Icons.group_add_outlined),
    CampusDestination(label: 'Profile', icon: Icons.person_rounded),
  ],
  UserRole.organizer => const [
    CampusDestination(label: 'Home', icon: Icons.home_rounded),
    CampusDestination(label: 'My Activities', icon: Icons.event_note_rounded),
    CampusDestination(label: 'Create', icon: Icons.add_rounded, featured: true),
    CampusDestination(label: 'My Club', icon: Icons.groups_2_outlined),
    CampusDestination(label: 'Profile', icon: Icons.person_rounded),
  ],
  UserRole.reviewer => const [
    CampusDestination(label: 'Home', icon: Icons.home_rounded),
    CampusDestination(label: 'Approvals', icon: Icons.fact_check_rounded),
    CampusDestination(label: 'Profile', icon: Icons.person_rounded),
  ],
  UserRole.administrator => const [
    CampusDestination(label: 'Home', icon: Icons.home_rounded),
    CampusDestination(label: 'Accounts', icon: Icons.manage_accounts_rounded),
    CampusDestination(label: 'Profile', icon: Icons.person_rounded),
  ],
};

class CampusBottomNav extends StatelessWidget {
  const CampusBottomNav({
    super.key,
    required this.role,
    required this.currentIndex,
    required this.onSelected,
  });

  final UserRole role;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final destinations = destinationsForRole(role);
    return Material(
      color: Colors.white,
      elevation: 14,
      shadowColor: const Color(0x33082A54),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 76,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Row(
                children: List.generate(destinations.length, (index) {
                  final destination = destinations[index];
                  return Expanded(
                    child: _DestinationButton(
                      destination: destination,
                      selected: currentIndex == index,
                      onPressed: () => onSelected(index),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DestinationButton extends StatelessWidget {
  const _DestinationButton({
    required this.destination,
    required this.selected,
    required this.onPressed,
  });

  final CampusDestination destination;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (destination.featured) {
      return Transform.translate(
        offset: const Offset(0, -13),
        child: Semantics(
          button: true,
          selected: selected,
          label: destination.label,
          child: InkResponse(
            onTap: onPressed,
            radius: 38,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.blue,
                    border: Border.all(color: Colors.white, width: 4),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x3D0B5FC7),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(destination.icon, color: Colors.white, size: 29),
                ),
                const SizedBox(height: 2),
                Text(
                  destination.label,
                  style: const TextStyle(
                    color: AppColors.blue,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final color = selected ? AppColors.blue : AppColors.muted;
    return InkWell(
      onTap: onPressed,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(destination.icon, color: color, size: 25),
          const SizedBox(height: 4),
          Text(
            destination.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
