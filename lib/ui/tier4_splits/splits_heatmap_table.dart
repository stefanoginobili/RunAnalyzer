import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/models/editable_lap.dart';
import '../../domain/models/raw_fit_activity.dart';
import '../../domain/models/runner_profile.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../domain/services/split_tooltip_builder.dart';
import '../../domain/services/threshold_evaluator.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/metric_tooltip.dart';
import '../common/section_card.dart';
import '../theme/lab_theme.dart';

class SplitsHeatmapTable extends StatelessWidget {
  final AnalyzedActivity activity;
  final AppController controller;
  final ThresholdEvaluator evaluator;
  final SplitTooltipBuilder tooltipBuilder;

  const SplitsHeatmapTable({
    super.key,
    required this.activity,
    required this.controller,
    this.evaluator = const ThresholdEvaluator(),
    this.tooltipBuilder = const SplitTooltipBuilder(),
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(controller.locale);
    final splits = activity.trimmedLaps;
    final profile = controller.activeProfile;
    final runType = controller.activeRunType;
    final isStryd = profile.sensorTier == SensorPlacementTier.tier3Footpod;

    final tooltips = tooltipBuilder.buildAllTooltips(
      activity: activity,
      profile: profile,
      runType: runType,
      locale: controller.locale,
      showGarminLaps: true,
    );

    const guideBuilder = ChartReadingGuideBuilder();
    final guide = guideBuilder.buildGuide(
      chartId: 'chart7b_splits_table',
      profile: profile,
      runType: runType,
      locale: controller.locale,
      isHillyCourse: activity.isHillyCourse,
    );

    final Color sourceColor = switch (activity.lapSource) {
      LapSource.fitOriginal => LabTheme.optimalGreen,
      LapSource.auto1Km => LabTheme.accentIndigo,
      LapSource.custom => LabTheme.monitorAmber,
    };

    return SectionCard(
      title: s.chart7bTitle,
      subtitle: s.chart7bSubtitle,
      tierBadge: 'TIER 4 • CHART 7B',
      readingGuide: guide,
      locale: controller.locale,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: const ValueKey('tier4_lap_source_pill'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: sourceColor.withOpacity(0.14),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: sourceColor.withOpacity(0.55)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.sync_alt, size: 12, color: sourceColor),
                const SizedBox(width: 5),
                Text(
                  s.lapSourceBadge(activity.lapSource, splits.length),
                  style: TextStyle(
                    color: sourceColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            s.lapSyncedFromEditorHint,
            key: const ValueKey('tier4_synced_hint'),
            style: const TextStyle(
              color: LabTheme.textMuted,
              fontSize: 10.5,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 40,
          dataRowMinHeight: 46,
          dataRowMaxHeight: 54,
          columnSpacing: 14,
          horizontalMargin: 8,
          headingRowColor: MaterialStateProperty.all(LabTheme.cardSurfaceLight),
          columns: tooltips.map((spec) {
            final isRightmost = spec.columnIndex >= 15;
            return DataColumn(
              label: ScientificHeaderTooltip(
                spec: spec,
                locale: controller.locale,
                isRightmost: isRightmost,
              ),
            );
          }).toList(),
          rows: splits.map((sp) => _buildRow(sp, profile, isStryd, s)).toList(),
        ),
      ),
    );
  }

  DataRow _buildRow(SplitSummary sp, RunnerProfile profile, bool isStryd, AppStrings s) {
    final v = sp.avgSpeedMs;
    final runType = controller.activeRunType;

    // Evaluate each evaluatable metric dynamically against active (profile, runType)
    final paceZone = sp.avgPaceSecPerKm > 0 ? evaluator.evaluatePace(sp.avgPaceSecPerKm, profile, runType) : MetricStatusZone.optimal;
    final gapZone = sp.avgGapPaceSecPerKm > 0 ? evaluator.evaluatePace(sp.avgGapPaceSecPerKm, profile, runType) : MetricStatusZone.optimal;
    final hrZone = sp.avgHeartRateBpm != null ? evaluator.evaluateHeartRate(sp.avgHeartRateBpm!, profile, runType) : MetricStatusZone.optimal;
    final pwrZone = sp.avgPowerWatts != null ? evaluator.evaluatePower(sp.avgPowerWatts!, profile, runType, isStrydPower: isStryd) : MetricStatusZone.optimal;
    final reZone = sp.avgRunningEffectiveness != null ? evaluator.evaluateRunningEffectiveness(sp.avgRunningEffectiveness!, runType, isStrydPower: isStryd) : MetricStatusZone.optimal;

    final cadZone = sp.avgCadenceSpm != null ? evaluator.evaluateCadence(sp.avgCadenceSpm!, v, profile, runType) : MetricStatusZone.optimal;
    final stepZone = sp.avgStepLengthM != null ? evaluator.evaluateStepLength(sp.avgStepLengthM!, v, profile, runType) : MetricStatusZone.optimal;
    final gctZone = sp.avgStanceTimeMs != null ? evaluator.evaluateGct(sp.avgStanceTimeMs!, v, profile, runType) : MetricStatusZone.optimal;
    final flightZone = sp.avgFlightTimeMs != null ? evaluator.evaluateFlightTime(sp.avgFlightTimeMs!, runType) : MetricStatusZone.optimal;
    final dfZone = sp.avgStepDutyFactorPercent != null ? evaluator.evaluateDutyFactor(sp.avgStepDutyFactorPercent!, runType) : MetricStatusZone.optimal;
    final voZone = sp.avgVerticalOscillationCm != null ? evaluator.evaluateVerticalOscillation(sp.avgVerticalOscillationCm!, profile, runType) : MetricStatusZone.optimal;
    final vrZone = sp.avgVerticalRatioPercent != null ? evaluator.evaluateVerticalRatio(sp.avgVerticalRatioPercent!, runType) : MetricStatusZone.optimal;
    final balZone = sp.avgStanceTimeBalancePercent != null ? evaluator.evaluateGctBalance(sp.avgStanceTimeBalancePercent!) : MetricStatusZone.optimal;
    final klegZone = sp.avgLegStiffnessKNm != null ? evaluator.evaluateLegStiffness(sp.avgLegStiffnessKNm!, profile, runType) : MetricStatusZone.optimal;
    final oriZone = sp.avgOverstridingRiskIndex != null ? evaluator.evaluateOri(sp.avgOverstridingRiskIndex!) : MetricStatusZone.optimal;

    return DataRow(
      cells: [
        // 1. SPLIT
        DataCell(_buildSplitCell(sp, s)),
        // 2. DIST
        DataCell(Text('${(sp.distanceM / 1000.0).toStringAsFixed(2)}k', style: _cellStyle)),
        // 3. PACE
        DataCell(_tintedCell(_formatPace(sp.avgPaceSecPerKm), paceZone)),
        // 4. GAP
        DataCell(_tintedCell(_formatPace(sp.avgGapPaceSecPerKm), gapZone)),
        // 5. GRADE
        DataCell(Text('${sp.avgGradePercent >= 0 ? '+' : ''}${sp.avgGradePercent.toStringAsFixed(1)}%', style: _cellStyle)),
        // 6. HR
        DataCell(_tintedCell(sp.avgHeartRateBpm != null ? '${sp.avgHeartRateBpm!.toStringAsFixed(0)} bpm' : '-', hrZone)),
        // 7. POWER
        DataCell(_tintedCell(sp.avgPowerWatts != null ? '${sp.avgPowerWatts!.toStringAsFixed(0)} W' : '-', pwrZone)),
        // 8. RE_GAP
        DataCell(_tintedCell(sp.avgRunningEffectiveness != null ? sp.avgRunningEffectiveness!.toStringAsFixed(2) : '-', reZone)),
        // 9. CADENCE
        DataCell(_tintedCell('${sp.avgCadenceSpm?.toStringAsFixed(0) ?? '-'} spm', cadZone)),
        // 10. STEP L
        DataCell(_tintedCell(sp.avgStepLengthM != null ? '${sp.avgStepLengthM!.toStringAsFixed(2)} m' : '-', stepZone)),
        // 11. GCT
        DataCell(_tintedCell('${sp.avgStanceTimeMs?.toStringAsFixed(0) ?? '-'} ms', gctZone)),
        // 12. FLIGHT
        DataCell(_tintedCell('${sp.avgFlightTimeMs?.toStringAsFixed(0) ?? '-'} ms', flightZone)),
        // 13. DUTY F
        DataCell(_tintedCell('${sp.avgStepDutyFactorPercent?.toStringAsFixed(1) ?? '-'}%', dfZone)),
        // 14. V.OSC
        DataCell(_tintedCell(sp.avgVerticalOscillationCm != null ? '${sp.avgVerticalOscillationCm!.toStringAsFixed(1)} cm' : '-', voZone)),
        // 15. V.RATIO
        DataCell(_tintedCell('${sp.avgVerticalRatioPercent?.toStringAsFixed(1) ?? '-'}%', vrZone)),
        // 16. L / R BAL
        DataCell(_tintedCell('${sp.avgStanceTimeBalancePercent?.toStringAsFixed(1) ?? '-'}% L', balZone)),
        // 17. k_leg
        DataCell(_tintedCell(sp.avgLegStiffnessKNm != null ? sp.avgLegStiffnessKNm!.toStringAsFixed(2) : '-', klegZone)),
        // 18. ORI
        DataCell(_tintedCell(sp.avgOverstridingRiskIndex != null ? sp.avgOverstridingRiskIndex!.toStringAsFixed(0) : '-', oriZone)),
      ],
    );
  }

  Widget _buildSplitCell(SplitSummary sp, AppStrings s) {
    if (!sp.isGarminLap) {
      return Text(
        sp.name,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          color: LabTheme.primaryCyan,
          fontSize: 11.5,
        ),
      );
    }

    final phaseLabel = s.lapPhaseLabel(sp.lapPhase);
    final phaseColor = _phaseColor(sp.lapPhase);
    final startKm = (sp.startDistanceM / 1000.0).toStringAsFixed(2);
    final endKm = (sp.endDistanceM / 1000.0).toStringAsFixed(2);
    final trimmedKm = (sp.distanceM / 1000.0).toStringAsFixed(2);
    final origKm = (sp.originalDistanceM / 1000.0).toStringAsFixed(2);

    String partialTooltipText = '';
    if (sp.isPartialStart && sp.isPartialEnd) {
      partialTooltipText = s.trimLapPartialBothTooltip(trimmedKm, origKm);
    } else if (sp.isPartialStart) {
      partialTooltipText = s.trimLapPartialStartTooltip(trimmedKm, origKm);
    } else if (sp.isPartialEnd) {
      partialTooltipText = s.trimLapPartialEndTooltip(trimmedKm, origKm);
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              sp.name,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: LabTheme.primaryCyan,
                fontSize: 11.5,
              ),
            ),
            if (phaseLabel != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: phaseColor.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: phaseColor.withOpacity(0.5), width: 0.7),
                ),
                child: Text(
                  phaseLabel,
                  style: TextStyle(
                    color: phaseColor,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (sp.isPartial) ...[
              const SizedBox(width: 5),
              MetricTooltip(
                title: '${sp.name} — ${s.trimLapPartialBadge}',
                formula: '$trimmedKm km / $origKm km',
                explanation: partialTooltipText,
                locale: controller.locale,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: LabTheme.monitorAmberBg.withOpacity(0.32),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: LabTheme.monitorAmber.withOpacity(0.75),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    s.trimLapPartialBadge,
                    style: const TextStyle(
                      color: LabTheme.monitorAmber,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 1),
        Text(
          '$startKm – $endKm km',
          style: const TextStyle(
            color: LabTheme.textMuted,
            fontSize: 9.5,
          ),
        ),
      ],
    );
  }

  static Color _phaseColor(LapPhase phase) {
    switch (phase) {
      case LapPhase.warmup:
        return LabTheme.monitorAmber;
      case LapPhase.active:
        return LabTheme.optimalGreen;
      case LapPhase.rest:
      case LapPhase.recovery:
        return LabTheme.accentIndigo;
      case LapPhase.cooldown:
        return LabTheme.accentPurple;
      case LapPhase.interval:
      case LapPhase.other:
      case LapPhase.unknown:
        return LabTheme.textSecondary;
    }
  }

  Widget _tintedCell(String text, MetricStatusZone zone) {
    Color bg;
    Color fg;
    switch (zone) {
      case MetricStatusZone.optimal:
        bg = LabTheme.optimalGreenBg.withOpacity(0.2);
        fg = LabTheme.optimalGreen;
        break;
      case MetricStatusZone.monitor:
        bg = LabTheme.monitorAmberBg.withOpacity(0.25);
        fg = LabTheme.monitorAmber;
        break;
      case MetricStatusZone.actionNeeded:
        bg = LabTheme.actionRedBg.withOpacity(0.3);
        fg = LabTheme.actionRed;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }

  static const TextStyle _cellStyle = TextStyle(
    color: LabTheme.textPrimary,
    fontSize: 11,
  );

  static String _formatPace(double secPerKm) {
    if (secPerKm <= 0.0 || secPerKm.isNaN || secPerKm.isInfinite) return '-';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
