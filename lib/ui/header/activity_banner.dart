import 'dart:math' as math;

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
    final workoutName = activity.workoutName ?? raw.workout?.name;
    final metrics = _buildMetrics(s);

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : Responsive.widthOf(context);
        final isMobile = effectiveWidth < Responsive.mobileBreakpoint;
        final isWide = effectiveWidth >= Responsive.desktopBreakpoint;
        final horizontalPadding = isMobile ? 12.0 : (isWide ? 20.0 : 16.0);
        final verticalPadding = isMobile ? 10.0 : (isWide ? 14.0 : 12.0);

        final identityItems = _buildIdentityItems(
          s: s,
          fileName: raw.fileName,
          workoutName: workoutName,
          timestampLabel: raw.records.isNotEmpty
              ? raw.records.first.timestamp.toLocal().toString().split('.')[0]
              : '',
          isMobile: isMobile,
        );
        final sensorBadges = _buildSensorBadges();

        return Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          decoration: const BoxDecoration(
            color: LabTheme.cardSurface,
            border: Border(
              bottom: BorderSide(color: LabTheme.border, width: 1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        runSpacing: 6,
                        children: identityItems,
                      ),
                    ),
                    const SizedBox(width: 16),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: (effectiveWidth - horizontalPadding * 2) * 0.48,
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: sensorBadges,
                      ),
                    ),
                  ],
                )
              else
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: isMobile ? 8 : 10,
                  runSpacing: 6,
                  children: [
                    ...identityItems,
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: sensorBadges,
                    ),
                  ],
                ),
              if (isWide)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: LabTheme.border.withOpacity(0.55),
                  ),
                )
              else
                SizedBox(height: isMobile ? 10 : 12),
              if (isWide)
                _buildWideMetricsRow(metrics)
              else
                Wrap(
                  spacing: isMobile ? 14 : 20,
                  runSpacing: isMobile ? 8 : 10,
                  children: [
                    for (final metric in metrics) _compactMetricCallout(metric),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  List<_BannerMetric> _buildMetrics(AppStrings s) {
    final distKm = (activity.totalDistanceM / 1000.0).toStringAsFixed(2);
    final activeMin = (activity.totalActiveSec / 60.0).toStringAsFixed(1);
    final paceStr = _formatPace(activity.avgPaceSecPerKm);
    final gapStr = _formatPace(activity.avgGapPaceSecPerKm);

    return [
      _BannerMetric(s.distance, '$distKm km', Icons.straighten),
      _BannerMetric(s.activeTime, '$activeMin min', Icons.timer),
      _BannerMetric(s.avgPace, paceStr, Icons.speed),
      _BannerMetric(s.gradeAdjustedGap, gapStr, Icons.landscape),
      _BannerMetric(
        s.elevation,
        '+${activity.elevationGainM.toStringAsFixed(0)}m / -${activity.elevationLossM.toStringAsFixed(0)}m',
        Icons.trending_up,
      ),
      if (activity.avgHeartRateBpm != null)
        _BannerMetric(
          s.avgHr,
          '${activity.avgHeartRateBpm!.toStringAsFixed(0)} bpm',
          Icons.favorite,
        ),
      if (activity.avgPowerWatts != null)
        _BannerMetric(
          s.avgPower,
          '${activity.avgPowerWatts!.toStringAsFixed(0)} W',
          Icons.bolt,
        ),
    ];
  }

  List<Widget> _buildIdentityItems({
    required AppStrings s,
    required String fileName,
    required String? workoutName,
    required String timestampLabel,
    required bool isMobile,
  }) {
    return [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: LabTheme.primaryCyan.withOpacity(0.15),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: LabTheme.primaryCyan.withOpacity(0.35),
            width: 0.8,
          ),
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
        fileName,
        style: TextStyle(
          color: LabTheme.textPrimary,
          fontSize: isMobile ? 13 : 14.5,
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
              const Icon(
                Icons.fitness_center,
                size: 11,
                color: LabTheme.accentIndigo,
              ),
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
      if (activity.isFiltered)
        Container(
          key: const ValueKey('activity_banner_filter_pill'),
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
              const Icon(
                Icons.filter_alt,
                size: 11,
                color: LabTheme.primaryCyan,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  s.phaseFilterSummaryBadge(
                    activity.includedLaps.length,
                    activity.editableLaps.length,
                    (activity.totalDistanceM / 1000.0).toStringAsFixed(2),
                    (activity.rawTotalDistanceM / 1000.0).toStringAsFixed(2),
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
      if (timestampLabel.isNotEmpty)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.schedule,
              size: 12,
              color: LabTheme.textMuted,
            ),
            const SizedBox(width: 4),
            Text(
              timestampLabel,
              style: const TextStyle(color: LabTheme.textMuted, fontSize: 12),
            ),
          ],
        ),
    ];
  }

  List<Widget> _buildSensorBadges() {
    return [
      _sensorBadge(activity.profile.watchModel, Icons.watch),
      _sensorBadge(activity.profile.hrSensorModel, Icons.monitor_heart),
      _sensorBadge(
        activity.profile.sensorTier.shortBadge,
        Icons.accessibility_new,
        isTier: true,
      ),
    ];
  }

  Widget _buildWideMetricsRow(List<_BannerMetric> metrics) {
    return Row(
      key: const ValueKey('activity_banner_wide_metrics_row'),
      children: [
        for (int i = 0; i < metrics.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            flex: metrics[i].flexWeight,
            child: _wideMetricTile(metrics[i]),
          ),
        ],
      ],
    );
  }

  Widget _wideMetricTile(_BannerMetric metric) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight.withOpacity(0.45),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: LabTheme.border.withOpacity(0.75),
          width: 0.9,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                metric.icon,
                size: 12.5,
                color: LabTheme.primaryCyan.withOpacity(0.85),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  metric.label.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.45,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              metric.value,
              maxLines: 1,
              style: const TextStyle(
                color: LabTheme.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sensorBadge(String label, IconData icon, {bool isTier = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isTier
            ? LabTheme.optimalGreenBg.withOpacity(0.3)
            : LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isTier
              ? LabTheme.optimalGreen.withOpacity(0.5)
              : LabTheme.border,
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: isTier ? LabTheme.optimalGreen : LabTheme.textSecondary,
          ),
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

  Widget _compactMetricCallout(_BannerMetric metric) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          metric.icon,
          size: 14,
          color: LabTheme.primaryCyan.withOpacity(0.8),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                metric.label.toUpperCase(),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: const TextStyle(
                  color: LabTheme.textMuted,
                  fontSize: 9.5,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                metric.value,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: const TextStyle(
                  color: LabTheme.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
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

class _BannerMetric {
  final String label;
  final String value;
  final IconData icon;

  const _BannerMetric(this.label, this.value, this.icon);

  int get flexWeight => math.max(label.length, value.length).clamp(10, 20);
}
