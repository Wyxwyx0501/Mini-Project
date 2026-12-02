import 'package:flutter/material.dart';

import '../models/user_role.dart';
import '../theme/app_theme.dart';

class RoleWheel extends StatefulWidget {
  const RoleWheel({super.key, required this.value, required this.onChanged});

  final UserRole value;
  final ValueChanged<UserRole> onChanged;

  @override
  State<RoleWheel> createState() => _RoleWheelState();
}

class _RoleWheelState extends State<RoleWheel> {
  late final FixedExtentScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = FixedExtentScrollController(initialItem: widget.value.index);
  }

  @override
  void didUpdateWidget(covariant RoleWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value &&
        _controller.selectedItem != widget.value.index) {
      _controller.animateToItem(
        widget.value.index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 132,
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            top: 44,
            bottom: 44,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2FC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBFD5F1)),
              ),
            ),
          ),
          ListWheelScrollView.useDelegate(
            key: const Key('role-wheel'),
            controller: _controller,
            itemExtent: 44,
            diameterRatio: 1.55,
            perspective: 0.004,
            physics: const FixedExtentScrollPhysics(),
            onSelectedItemChanged: (index) {
              widget.onChanged(UserRole.values[index]);
            },
            childDelegate: ListWheelChildBuilderDelegate(
              childCount: UserRole.values.length,
              builder: (context, index) {
                final role = UserRole.values[index];
                final selected = role == widget.value;
                return InkWell(
                  onTap: () => _controller.animateToItem(
                    index,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                  ),
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 160),
                      style: TextStyle(
                        color: selected ? AppColors.blue : AppColors.muted,
                        fontSize: selected ? 16 : 14,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            role.icon,
                            size: selected ? 20 : 18,
                            color: selected ? AppColors.blue : AppColors.muted,
                          ),
                          const SizedBox(width: 9),
                          Text(role.label),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
