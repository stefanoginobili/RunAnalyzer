import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/detected_hardware.dart';
import '../../l10n/app_strings.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';
import 'hardware_details_sheet.dart';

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
        final sensorBadges = _buildSensorBadges(s);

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
                      child: _buildClickableHardwareCluster(
                        context: context,
                        s: s,
                        alignment: WrapAlignment.end,
                        badges: sensorBadges,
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
                    _buildClickableHardwareCluster(
                      context: context,
                      s: s,
                      alignment: WrapAlignment.start,
                      badges: sensorBadges,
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

  Widget _buildClickableHardwareCluster({
    required BuildContext context,
    required AppStrings s,
    required WrapAlignment alignment,
    required List<Widget> badges,
  }) {
    final hw = activity.detectedHardware;
    return Tooltip(
      message: s.hwDetailsOpenTooltip,
      child: InkWell(
        key: const ValueKey('activity_banner_hardware_cluster'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => showHardwareDetailsDialogOrSheet(
          context,
          hardware: hw,
          locale: locale,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Wrap(
            alignment: alignment,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: badges,
          ),
        ),
      ),
    );
  }

  List<Widget> _buildSensorBadges(AppStrings s) {
    final hw = activity.detectedHardware;
    final rec = hw.primaryRecorder;
    final rdSensor = hw.primaryRdOrFootpodSensor;

    final Color confColor;
    final Color confBg;
    final IconData confIcon;
    switch (hw.placementConfidence) {
      case DetectedPlacementConfidence.verified:
        confColor = LabTheme.optimalGreen;
        confBg = LabTheme.optimalGreenBg;
        confIcon = Icons.verified;
      case DetectedPlacementConfidence.assumedUnknownFallback:
        confColor = LabTheme.monitorAmber;
        confBg = LabTheme.monitorAmberBg;
        confIcon = Icons.warning_amber_rounded;
      case DetectedPlacementConfidence.noRunningDynamics:
        confColor = LabTheme.textMuted;
        confBg = LabTheme.cardSurfaceLight;
        confIcon = Icons.sensors_off;
    }

    return [
      _sensorBadge(
        rec.displayName,
        rec.isSmartphone ? Icons.smartphone : Icons.watch,
      ),
      _sensorBadge(
        s.hrSourceBannerLabel(hw),
        hw.hrSourceType == HrSourceType.none
            ? Icons.heart_broken_outlined
            : Icons.monitor_heart,
        textColor: hw.hrSourceType == HrSourceType.none
            ? LabTheme.textMuted
            : LabTheme.textSecondary,
      ),
      if (rdSensor != null)
        _sensorBadge(
          rdSensor.displayName,
          Icons.sensors,
        ),
      _sensorBadge(
        s.placementBannerPill(hw),
        confIcon,
        bgColor: confBg.withOpacity(
          hw.placementConfidence == DetectedPlacementConfidence.noRunningDynamics
              ? 0.9
              : 0.3,
        ),
        borderColor: confColor.withOpacity(0.55),
        textColor: confColor,
        trailingInfoIcon: true,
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

  Widget _sensorBadge(
    String label,
    IconData icon, {
    Color? bgColor,
    Color? borderColor,
    Color textColor = LabTheme.textSecondary,
    bool trailingInfoIcon = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor ?? LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: borderColor ?? LabTheme.border,
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: textColor,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                color: textColor,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (trailingInfoIcon) ...[
            const SizedBox(width: 4),
            Icon(
              Icons.info_outline,
              size: 11,
              color: textColor.withOpacity(0.9),
            ),
          ],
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
