import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../l10n/app_strings.dart';
import '../theme/lab_theme.dart';

class TelemetryUnavailableCard extends StatelessWidget {
  final String chartId;
  final AppLocale locale;
  final List<String> missingStreams;

  const TelemetryUnavailableCard({
    super.key,
    required this.chartId,
    required this.locale,
    this.missingStreams = const [],
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(locale);

    return Container(
      key: ValueKey('telemetry_unavailable_card_$chartId'),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight.withOpacity(0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LabTheme.border, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: LabTheme.cardSurface,
              shape: BoxShape.circle,
              border: Border.all(color: LabTheme.borderLight),
            ),
            child: const Icon(
              Icons.sensors_off,
              size: 24,
              color: LabTheme.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            s.chartUnavailableTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: LabTheme.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Text(
              s.chartUnavailableRdBody,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: LabTheme.textSecondary,
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: LabTheme.cardSurface,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: LabTheme.borderLight),
                ),
                child: Text(
                  s.telemetryRequiresRd,
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final stream in missingStreams)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                  decoration: BoxDecoration(
                    color: LabTheme.cardSurface,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: LabTheme.border),
                  ),
                  child: Text(
                    stream,
                    style: const TextStyle(
                      color: LabTheme.textMuted,
                      fontSize: 10.5,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
