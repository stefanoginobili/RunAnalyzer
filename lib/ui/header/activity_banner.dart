import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/runner_profile.dart';
import '../../l10n/app_strings.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';

class ActivityBanner extends StatelessWidget {
  final AnalyzedActivity activity;
  final AppLocale locale;

  const ActivityBanner({
    super.key,
    required this.activity,
    this.locale = AppLocale.en,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(locale);
    final raw = activity.rawActivity;
    final distKm = (activity.totalDistanceM / 1000.0).toStringAsFixed(2);
    final activeMin = (activity.totalActiveSec / 60.0).toStringAsFixed(1);
    final paceStr = _formatPace(activity.avgPaceSecPerKm);
    final gapStr = _formatPace(activity.avgGapPaceSecPerKm);
    final trimRange = activity.trimRange;
    final workoutName = activity.trimDetection?.workoutName ?? raw.workout?.name;
    final isMobile = Responsive.isMobile(context);

    return Container(
      padding: isMobile
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
          : const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: LabTheme.cardSurface,
        border: Border(bottom: BorderSide(color: LabTheme.border, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: isMobile ? 8 : 10,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: LabTheme.primaryCyan.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  s.runningSession,
                  style: const TextStyle(
                    color: LabTheme.primaryCyan,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              Text(
                raw.fileName,
                style: TextStyle(
                  color: LabTheme.textPrimary,
                  fontSize: isMobile ? 13 : 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (workoutName != null && workoutName.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: LabTheme.accentIndigo.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: LabTheme.accentIndigo.withOpacity(0.55),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.fitness_center,
                          size: 11, color: LabTheme.accentIndigo),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          workoutName,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: const TextStyle(
                            color: LabTheme.textPrimary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (activity.isTrimmed && trimRange != null)
                Container(
                  key: const ValueKey('activity_banner_trim_pill'),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: LabTheme.primaryCyan.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: LabTheme.primaryCyan.withOpacity(0.55),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.content_cut,
                          size: 11, color: LabTheme.primaryCyan),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          s.trimCoreSummaryChip(
                            (trimRange.trimmedDistanceM / 1000.0)
                                .toStringAsFixed(2),
                            (trimRange.rawTotalDistanceM / 1000.0)
                                .toStringAsFixed(2),
                            (trimRange.coreFraction * 100).round(),
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: const TextStyle(
                            color: LabTheme.primaryCyan,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                '•  ${raw.records.isNotEmpty ? raw.records.first.timestamp.toLocal().toString().split('.')[0] : ''}',
                style: const TextStyle(color: LabTheme.textMuted, fontSize: 12),
              ),
              // Hardware Sensor Badges
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _sensorBadge(activity.profile.watchModel, Icons.watch),
                  _sensorBadge(activity.profile.hrSensorModel, Icons.monitor_heart),
                  _sensorBadge(activity.profile.sensorTier.shortBadge, Icons.accessibility_new, isTier: true),
                ],
              ),
            ],
          ),
          SizedBox(height: isMobile ? 10 : 12),
          // Macro Metrics Ribbon
          Wrap(
            spacing: isMobile ? 14 : 24,
            runSpacing: isMobile ? 8 : 10,
            children: [
              _metricCallout(s.distance, '$distKm km', Icons.straighten),
              _metricCallout(s.activeTime, '$activeMin min', Icons.timer),
              _metricCallout(s.avgPace, paceStr, Icons.speed),
              _metricCallout(s.gradeAdjustedGap, gapStr, Icons.landscape),
              _metricCallout(s.elevation, '+${activity.elevationGainM.toStringAsFixed(0)}m / -${activity.elevationLossM.toStringAsFixed(0)}m', Icons.trending_up),
              if (activity.avgHeartRateBpm != null)
                _metricCallout(s.avgHr, '${activity.avgHeartRateBpm!.toStringAsFixed(0)} bpm', Icons.favorite),
              if (activity.avgPowerWatts != null)
                _metricCallout(s.avgPower, '${activity.avgPowerWatts!.toStringAsFixed(0)} W', Icons.bolt),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sensorBadge(String label, IconData icon, {bool isTier = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isTier ? LabTheme.optimalGreenBg.withOpacity(0.3) : LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isTier ? LabTheme.optimalGreen.withOpacity(0.5) : LabTheme.border,
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: isTier ? LabTheme.optimalGreen : LabTheme.textSecondary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                color: isTier ? LabTheme.optimalGreen : LabTheme.textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCallout(String label, String value, IconData icon) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: LabTheme.primaryCyan.withOpacity(0.8)),
        const SizedBox(width: 6),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label.toUpperCase(),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: const TextStyle(color: LabTheme.textMuted, fontSize: 9.5, letterSpacing: 0.5),
              ),
              Text(
                value,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: const TextStyle(color: LabTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _formatPace(double secPerKm) {
    if (secPerKm <= 0.0 || secPerKm.isNaN || secPerKm.isInfinite) return '-';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')} /km';
  }
}
