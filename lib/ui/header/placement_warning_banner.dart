import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/detected_hardware.dart';
import '../../l10n/app_strings.dart';
import '../theme/lab_theme.dart';

class PlacementWarningBanner extends StatelessWidget {
  final DetectedHardwareProfile hardware;
  final AppLocale locale;
  final VoidCallback onOpenDetails;
  final VoidCallback onDismiss;

  const PlacementWarningBanner({
    super.key,
    required this.hardware,
    required this.locale,
    required this.onOpenDetails,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(locale);

    return Container(
      key: const ValueKey('placement_unknown_warning_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: LabTheme.monitorAmberBg.withOpacity(0.28),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: LabTheme.monitorAmber.withOpacity(0.75),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.warning_amber_rounded,
              color: LabTheme.monitorAmber,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.hwPlacementUnknownBadge,
                  style: const TextStyle(
                    color: LabTheme.monitorAmber,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  s.hwPlacementUnknownWarning,
                  style: const TextStyle(
                    color: LabTheme.textPrimary,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      key: const ValueKey('placement_warning_details_btn'),
                      onPressed: onOpenDetails,
                      icon: const Icon(Icons.info_outline, size: 14),
                      label: Text(
                        s.hwPlacementWarningDetailsBtn,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: LabTheme.monitorAmber,
                        side: BorderSide(
                          color: LabTheme.monitorAmber.withOpacity(0.65),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('placement_warning_dismiss_btn'),
                      onPressed: onDismiss,
                      style: TextButton.styleFrom(
                        foregroundColor: LabTheme.textSecondary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        s.hwPlacementWarningDismiss,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
