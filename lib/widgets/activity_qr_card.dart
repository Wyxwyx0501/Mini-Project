import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../theme/app_theme.dart';

class ActivityQrCard extends StatelessWidget {
  const ActivityQrCard({super.key, required this.activityId});

  final String activityId;

  @override
  Widget build(BuildContext context) {
    final qrContent = jsonEncode({
      'type': 'CAMPUS_ACTIVITY',
      'version': 1,
      'activityId': activityId,
    });

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Activity QR code',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          Center(
            child: QrImageView(
              data: qrContent,
              version: QrVersions.auto,
              size: 220,
              backgroundColor: Colors.white,
              semanticsLabel: 'QR code for activity $activityId',
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'This code identifies the activity. Scanning it does not register a participant.',
            style: TextStyle(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}