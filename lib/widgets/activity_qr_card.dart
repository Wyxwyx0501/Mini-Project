import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../config/api_config.dart';
import '../theme/app_theme.dart';

Uri activityDetailUri(String activityId, {Uri? baseUri}) {
  final configuredBaseUrl = ApiConfig.qrBaseUrl.trim();
  final resolvedBaseUri =
      baseUri ??
      (configuredBaseUrl.isEmpty ? Uri.base : Uri.parse(configuredBaseUrl));
  return resolvedBaseUri.replace(
    queryParameters: {
      ...resolvedBaseUri.queryParameters,
      'activityId': activityId,
    },
    fragment: '',
  );
}

class ActivityQrCard extends StatelessWidget {
  const ActivityQrCard({super.key, required this.activityId});

  final String activityId;

  @override
  Widget build(BuildContext context) {
    final qrContent = activityDetailUri(activityId).toString();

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
            'Scan to open this activity page. Confirm registration on the page.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F8FC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    qrContent,
                    key: const Key('activity-qr-link'),
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                IconButton(
                  key: const Key('copy-activity-qr-link'),
                  tooltip: 'Copy link',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: qrContent));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Activity link copied.')),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
