import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/models/editable_lap.dart';
import '../../domain/models/lap_filter_state.dart';
import '../../domain/models/propulsion_analysis.dart';
import '../../domain/models/raw_fit_activity.dart';
import '../../domain/models/runner_profile.dart';
import '../../domain/models/session_run_type.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../domain/services/split_tooltip_builder.dart';
import '../../domain/services/threshold_evaluator.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/metric_tooltip.dart';
import '../common/responsive.dart';
import '../common/section_card.dart';
import '../common/terrain_slope_badge.dart';
import '../theme/lab_theme.dart';

sealed class _SplitTableEntry {
  const _SplitTableEntry();
}

class _LapRowEntry extends _SplitTableEntry {
  final SplitSummary split;
  const _LapRowEntry(this.split);
}

class _DiscontinuityRowEntry extends _SplitTableEntry {
  final ExclusionDiscontinuity discontinuity;
  const _DiscontinuityRowEntry(this.discontinuity);
}

/// Shared constants and builders for both [SliverSplitsHeatmapTable] (used in
/// `DashboardScreen`'s `CustomScrollView`) and standalone [SplitsHeatmapTable].
mixin _SplitsHeatmapTableMixin<T extends StatefulWidget> on State<T> {
  static const double kHeadingRowHeight = 40.0;
  static const double kDataRowHeight = 52.0;
  static const double kSeparatorRowHeight = 28.0;
  static const double kFrozenColWidth = 108.0;
  static const double kRunTypeColWidth = 66.0;
  static const double kFirstScrollableColExtraLeftPadding = 8.0;

  static const List<double> kMetricColWidths = [
    64.0, // 2. DIST
    70.0, // 3. PACE
    68.0, // 4. GAP
    84.0, // 5. GRADE
    66.0, // 6. HR
    76.0, // 7. POWER
    82.0, // 8. RE_GAP
    88.0, // 9. CADENCE
    78.0, // 10. STEP L
    66.0, // 11. GCT
    78.0, // 12. FLIGHT
    78.0, // 13. DUTY F
    74.0, // 14. V.OSC
    84.0, // 15. V.RATIO
    92.0, // 16. L / R BAL
    74.0, // 17. k_leg
    64.0, // 18. ORI
    98.0, // 19. HIP/LEG
  ];

  static const double kTotalMetricsWidth = 1384.0;

  static List<double> metricColWidths(bool showRunTypeCol) {
    final widths = showRunTypeCol
        ? [kRunTypeColWidth, ...kMetricColWidths]
        : List<double>.of(kMetricColWidths);
    widths[0] += kFirstScrollableColExtraLeftPadding;
    return widths;
  }

  static double totalMetricsWidth(bool showRunTypeCol) =>
      kTotalMetricsWidth +
      (showRunTypeCol ? kRunTypeColWidth : 0.0) +
      kFirstScrollableColExtraLeftPadding;

  int? _hoveredLapIndex;

  AnalyzedActivity get tableActivity;
  AppController get tableController;
  ThresholdEvaluator get tableEvaluator;
  SplitTooltipBuilder get tableTooltipBuilder;

  List<_SplitTableEntry> buildTableEntries(AnalyzedActivity activity) {
    final splits = activity.includedLapSummaries;
    final entries = <_SplitTableEntry>[];
    for (int i = 0; i < splits.length; i++) {
      if (i > 0) {
        final prev = splits[i - 1];
        final cur = splits[i];
        final prevIdx = prev.originalLapIndex ?? prev.splitIndex;
        final curIdx = cur.originalLapIndex ?? cur.splitIndex;
        if (curIdx > prevIdx + 1) {
          ExclusionDiscontinuity? match;
          for (final d in activity.discontinuities) {
            if (d.afterLapIndex == prevIdx && d.beforeLapIndex == curIdx) {
              match = d;
              break;
            }
          }
          match ??= ExclusionDiscontinuity(
            afterLapIndex: prevIdx,
            beforeLapIndex: curIdx,
            skippedLapCount: curIdx - prevIdx - 1,
            skippedDistanceM:
                (cur.startDistanceM - prev.endDistanceM).clamp(0.0, 1e9),
            filteredDistanceM: cur.filteredStartDistanceM,
            filteredElapsedSec: 0.0,
            precedingSegmentId: prev.segmentId,
            followingSegmentId: cur.segmentId,
          );
          entries.add(_DiscontinuityRowEntry(match));
        }
      }
      entries.add(_LapRowEntry(splits[i]));
    }
    return entries;
  }

  Widget buildCardTrailing(AnalyzedActivity activity, AppStrings s, int splitCount) {
    final Color sourceColor = switch (activity.lapSource) {
      LapSource.fitOriginal => LabTheme.optimalGreen,
      LapSource.auto1Km => LabTheme.accentIndigo,
      LapSource.custom => LabTheme.monitorAmber,
    };

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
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
              Flexible(
                child: Text(
                  activity.isFiltered
                      ? s.lapSourceFilteredBadgeFor(
                          activity.lapSource,
                          activity.includedLaps.length,
                          activity.editableLaps.length,
                          format: activity.rawActivity.sourceFormat,
                        )
                      : s.lapSourceBadgeFor(
                          activity.lapSource,
                          splitCount,
                          format: activity.rawActivity.sourceFormat,
                        ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sourceColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        Text(
          s.lapSyncedFromFilterEditorHint,
          key: const ValueKey('tier4_synced_hint'),
          style: const TextStyle(
            color: LabTheme.textMuted,
            fontSize: 10.5,
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );
  }

  Widget buildTouchScrollHint(AppStrings s) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Align(
        alignment: Alignment.centerRight,
        child: Row(
          key: const ValueKey('tier4_scroll_metrics_hint'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                s.mobileTableScrollMetricsHint,
                style: const TextStyle(
                  color: LabTheme.primaryCyan,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.arrow_forward,
              size: 12,
              color: LabTheme.primaryCyan,
            ),
          ],
        ),
      ),
    );
  }

  static Widget buildFrozenHeaderCell({
    required SplitColumnTooltipSpec splitTooltip,
    required AppLocale locale,
    bool isPinned = false,
  }) {
    return Container(
      width: kFrozenColWidth,
      height: kHeadingRowHeight,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        border: Border(
          right: const BorderSide(color: LabTheme.borderLight, width: 1.2),
          bottom: BorderSide(
            color: isPinned
                ? LabTheme.primaryCyan.withOpacity(0.45)
                : LabTheme.border,
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.28),
            blurRadius: 6,
            offset: const Offset(3, 0),
          ),
        ],
      ),
      child: ScientificHeaderTooltip(
        spec: splitTooltip,
        locale: locale,
        isRightmost: false,
      ),
    );
  }

  static Widget buildMetricsHeaderRow({
    required List<SplitColumnTooltipSpec> metricTooltips,
    required AppLocale locale,
    bool showRunTypeCol = false,
    bool isPinned = false,
  }) {
    final widths = metricColWidths(showRunTypeCol);
    return Container(
      width: totalMetricsWidth(showRunTypeCol),
      height: kHeadingRowHeight,
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        border: Border(
          bottom: BorderSide(
            color: isPinned
                ? LabTheme.primaryCyan.withOpacity(0.45)
                : LabTheme.border,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          for (int c = 0; c < metricTooltips.length; c++)
            SizedBox(
              width: widths[c],
              child: Padding(
                padding: EdgeInsets.only(
                  left: c == 0
                      ? 4.0 + kFirstScrollableColExtraLeftPadding
                      : 4.0,
                  right: 4.0,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ScientificHeaderTooltip(
                    spec: metricTooltips[c],
                    locale: locale,
                    isRightmost: metricTooltips[c].columnIndex >= 15,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget buildFrozenColumn({
    required List<_SplitTableEntry> entries,
    required AnalyzedActivity activity,
    required AppController controller,
    required AppStrings s,
    SplitColumnTooltipSpec? headerTooltip,
  }) {
    return Container(
      key: const ValueKey('tier4_frozen_split_column'),
      width: kFrozenColWidth,
      decoration: BoxDecoration(
        color: LabTheme.cardSurface,
        border: const Border(
          right: BorderSide(color: LabTheme.borderLight, width: 1.2),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.28),
            blurRadius: 6,
            offset: const Offset(3, 0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (headerTooltip != null)
            Container(
              height: kHeadingRowHeight,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.centerLeft,
              decoration: const BoxDecoration(
                color: LabTheme.cardSurfaceLight,
                border: Border(
                  bottom: BorderSide(color: LabTheme.border, width: 1),
                ),
              ),
              child: ScientificHeaderTooltip(
                spec: headerTooltip,
                locale: controller.locale,
                isRightmost: false,
              ),
            ),
          for (final entry in entries)
            switch (entry) {
              _LapRowEntry(:final split) =>
                _buildFrozenRow(split, activity, controller, s),
              _DiscontinuityRowEntry(:final discontinuity) =>
                _buildFrozenDiscontinuityStub(discontinuity),
            },
        ],
      ),
    );
  }

  Widget buildMetricsBodyColumn({
    required List<_SplitTableEntry> entries,
    required AnalyzedActivity activity,
    required AppController controller,
    required RunnerProfile profile,
    required bool isStryd,
    required AppStrings s,
    List<SplitColumnTooltipSpec>? headerTooltips,
  }) {
    final bool showRunTypeCol = activity.isPerLapMode;
    return SizedBox(
      width: totalMetricsWidth(showRunTypeCol),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (headerTooltips != null)
            buildMetricsHeaderRow(
              metricTooltips: headerTooltips,
              locale: controller.locale,
              showRunTypeCol: showRunTypeCol,
            ),
          for (final entry in entries)
            switch (entry) {
              _LapRowEntry(:final split) => _buildMetricsRow(
                  split,
                  activity,
                  controller,
                  profile,
                  isStryd,
                  s,
                ),
              _DiscontinuityRowEntry(:final discontinuity) =>
                _buildDiscontinuityRow(discontinuity, s, showRunTypeCol),
            },
        ],
      ),
    );
  }

  Widget _buildFrozenDiscontinuityStub(ExclusionDiscontinuity discontinuity) {
    return Container(
      key: ValueKey(
        'tier4_discontinuity_stub_${discontinuity.afterLapIndex}_${discontinuity.beforeLapIndex}',
      ),
      height: kSeparatorRowHeight,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: LabTheme.background.withOpacity(0.75),
        border: const Border(
          bottom: BorderSide(color: LabTheme.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: LabTheme.textMuted.withOpacity(0.65),
                  width: 1,
                ),
                right: BorderSide(
                  color: LabTheme.textMuted.withOpacity(0.65),
                  width: 1,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '– ${discontinuity.skippedLapCount} lap',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: LabTheme.textMuted,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscontinuityRow(
    ExclusionDiscontinuity d,
    AppStrings s,
    bool showRunTypeCol,
  ) {
    final skippedKm = (d.skippedDistanceM / 1000.0).toStringAsFixed(2);
    return Container(
      key: ValueKey(
        'tier4_discontinuity_row_${d.afterLapIndex}_${d.beforeLapIndex}',
      ),
      width: totalMetricsWidth(showRunTypeCol),
      height: kSeparatorRowHeight,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: LabTheme.background.withOpacity(0.75),
        border: const Border(
          bottom: BorderSide(color: LabTheme.border, width: 1),
        ),
      ),
      child: Text(
        '— ${s.tableSkippedLapsDivider(d.skippedLapCount, skippedKm)} —',
        style: const TextStyle(
          color: LabTheme.textMuted,
          fontSize: 10.5,
          fontStyle: FontStyle.italic,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  bool _isLapRowClickable(AnalyzedActivity activity, SplitSummary sp) {
    if (!sp.isGarminLap) return false;
    final lapIdx = sp.originalLapIndex ?? sp.splitIndex;
    return activity.includedLaps.any((l) => l.lapIndex == lapIdx);
  }

  Widget _buildFrozenRow(
    SplitSummary split,
    AnalyzedActivity activity,
    AppController controller,
    AppStrings s,
  ) {
    final lapIdx = split.originalLapIndex ?? split.splitIndex;
    final isClickable = _isLapRowClickable(activity, split);
    final isInspected = isClickable && controller.inspectedLapIndex == lapIdx;
    final isHovered = isClickable && _hoveredLapIndex == lapIdx;

    final Color bgColor;
    if (isInspected) {
      bgColor = LabTheme.primaryCyan.withOpacity(0.14);
    } else if (isHovered) {
      bgColor = LabTheme.primaryCyan.withOpacity(0.06);
    } else {
      bgColor = Colors.transparent;
    }

    return MouseRegion(
      cursor: isClickable ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: isClickable
          ? (_) => setState(() => _hoveredLapIndex = lapIdx)
          : null,
      onExit: isClickable
          ? (_) {
              if (_hoveredLapIndex == lapIdx) {
                setState(() => _hoveredLapIndex = null);
              }
            }
          : null,
      child: GestureDetector(
        key: ValueKey('tier4_lap_row_frozen_$lapIdx'),
        behavior: HitTestBehavior.opaque,
        onTap: isClickable ? () => controller.openLapInspector(lapIdx) : null,
        child: Container(
          height: kDataRowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: bgColor,
            border: Border(
              left: isInspected
                  ? const BorderSide(color: LabTheme.primaryCyan, width: 3.0)
                  : BorderSide.none,
              bottom: const BorderSide(
                color: LabTheme.border,
                width: 1,
              ),
            ),
          ),
          child: _buildSplitCell(
            split,
            s,
            lapIdx: lapIdx,
            isClickable: isClickable,
            isInspected: isInspected,
            isHovered: isHovered,
          ),
        ),
      ),
    );
  }

  Widget _buildMetricsRow(
    SplitSummary sp,
    AnalyzedActivity activity,
    AppController controller,
    RunnerProfile profile,
    bool isStryd,
    AppStrings s,
  ) {
    final lapIdx = sp.originalLapIndex ?? sp.splitIndex;
    final bool showRunTypeCol = activity.isPerLapMode;
    final isClickable = _isLapRowClickable(activity, sp);
    final isInspected = isClickable && controller.inspectedLapIndex == lapIdx;
    final isHovered = isClickable && _hoveredLapIndex == lapIdx;
    final evaluator = tableEvaluator;
    final v = sp.avgSpeedMs;
    final SessionRunType runType = showRunTypeCol
        ? (sp.effectiveRunType ?? controller.activeRunType)
        : controller.activeRunType;
    final bool isStandingRow = !sp.isRunningActiveLap || sp.avgSpeedMs < 1.80;

    final paceZone = sp.avgPaceSecPerKm > 0
        ? evaluator.evaluatePace(sp.avgPaceSecPerKm, profile, runType)
        : MetricStatusZone.optimal;
    final gapZone = sp.avgGapPaceSecPerKm > 0
        ? evaluator.evaluatePace(sp.avgGapPaceSecPerKm, profile, runType)
        : MetricStatusZone.optimal;
    final hrZone = sp.avgHeartRateBpm != null
        ? evaluator.evaluateHeartRate(sp.avgHeartRateBpm!, profile, runType)
        : MetricStatusZone.optimal;
    final pwrZone = sp.avgPowerWatts != null
        ? evaluator.evaluatePower(
            sp.avgPowerWatts!,
            profile,
            runType,
            isStrydPower: isStryd,
          )
        : MetricStatusZone.optimal;
    final reZone = sp.avgRunningEffectiveness != null
        ? evaluator.evaluateRunningEffectiveness(
            sp.avgRunningEffectiveness!,
            runType,
            isStrydPower: isStryd,
          )
        : MetricStatusZone.optimal;

    final cadZone = sp.avgCadenceSpm != null
        ? evaluator.evaluateCadence(sp.avgCadenceSpm!, v, profile, runType)
        : MetricStatusZone.optimal;
    final stepZone = sp.avgStepLengthM != null
        ? evaluator.evaluateStepLength(sp.avgStepLengthM!, v, profile, runType)
        : MetricStatusZone.optimal;
    final gctZone = sp.avgStanceTimeMs != null
        ? evaluator.evaluateGct(sp.avgStanceTimeMs!, v, profile, runType)
        : MetricStatusZone.optimal;
    final flightZone = sp.avgFlightTimeMs != null
        ? evaluator.evaluateFlightTime(sp.avgFlightTimeMs!, runType)
        : MetricStatusZone.optimal;
    final dfZone = sp.avgStepDutyFactorPercent != null
        ? evaluator.evaluateDutyFactor(sp.avgStepDutyFactorPercent!, runType)
        : MetricStatusZone.optimal;
    final voZone = sp.avgVerticalOscillationCm != null
        ? evaluator.evaluateVerticalOscillation(
            sp.avgVerticalOscillationCm!,
            profile,
            runType,
          )
        : MetricStatusZone.optimal;
    final vrZone = sp.avgVerticalRatioPercent != null
        ? evaluator.evaluateVerticalRatio(sp.avgVerticalRatioPercent!, runType)
        : MetricStatusZone.optimal;
    final balZone = sp.avgStanceTimeBalancePercent != null
        ? evaluator.evaluateGctBalance(sp.avgStanceTimeBalancePercent!)
        : MetricStatusZone.optimal;
    final klegZone = sp.avgLegStiffnessKNm != null
        ? evaluator.evaluateLegStiffness(
            sp.avgLegStiffnessKNm!,
            profile,
            runType,
          )
        : MetricStatusZone.optimal;
    final oriZone = sp.avgOverstridingRiskIndex != null
        ? evaluator.evaluateOri(sp.avgOverstridingRiskIndex!)
        : MetricStatusZone.optimal;

    final widths = metricColWidths(showRunTypeCol);
    final cells = <Widget>[
      if (showRunTypeCol)
        _buildRunTypeBadgeCell(
          lapIdx: lapIdx,
          runType: runType,
          isManual: sp.isRunTypeManualOverride,
          s: s,
          locale: controller.locale,
        ),
      Text('${(sp.distanceM / 1000.0).toStringAsFixed(2)}k', style: _cellStyle),
      isStandingRow
          ? Text(
              _formatPace(sp.avgPaceSecPerKm),
              style: const TextStyle(color: LabTheme.textMuted, fontSize: 10.5),
            )
          : _tintedCell(_formatPace(sp.avgPaceSecPerKm), paceZone),
      isStandingRow
          ? Text(
              _formatPace(sp.avgGapPaceSecPerKm),
              style: const TextStyle(color: LabTheme.textMuted, fontSize: 10.5),
            )
          : _tintedCell(_formatPace(sp.avgGapPaceSecPerKm), gapZone),
      _buildGradeCell(sp, s, lapIdx),
      sp.avgHeartRateBpm != null
          ? _tintedCell(
              '${sp.avgHeartRateBpm!.toStringAsFixed(0)} bpm',
              hrZone,
            )
          : _mutedDashCell(),
      sp.avgPowerWatts != null
          ? _tintedCell(
              '${sp.avgPowerWatts!.toStringAsFixed(0)} W',
              pwrZone,
            )
          : _mutedDashCell(),
      sp.avgRunningEffectiveness != null
          ? _tintedCell(
              sp.avgRunningEffectiveness!.toStringAsFixed(2),
              reZone,
            )
          : _mutedDashCell(),
      sp.avgCadenceSpm != null
          ? _tintedCell(
              '${sp.avgCadenceSpm!.toStringAsFixed(0)} spm',
              cadZone,
            )
          : _mutedDashCell(),
      sp.avgStepLengthM != null
          ? _tintedCell(
              '${sp.avgStepLengthM!.toStringAsFixed(2)} m',
              stepZone,
            )
          : _mutedDashCell(),
      sp.avgStanceTimeMs != null
          ? _tintedCell(
              '${sp.avgStanceTimeMs!.toStringAsFixed(0)} ms',
              gctZone,
            )
          : _mutedDashCell(),
      sp.avgFlightTimeMs != null
          ? _tintedCell(
              '${sp.avgFlightTimeMs!.toStringAsFixed(0)} ms',
              flightZone,
            )
          : _mutedDashCell(),
      sp.avgStepDutyFactorPercent != null
          ? _tintedCell(
              '${sp.avgStepDutyFactorPercent!.toStringAsFixed(1)}%',
              dfZone,
            )
          : _mutedDashCell(),
      sp.avgVerticalOscillationCm != null
          ? _tintedCell(
              '${sp.avgVerticalOscillationCm!.toStringAsFixed(1)} cm',
              voZone,
            )
          : _mutedDashCell(),
      sp.avgVerticalRatioPercent != null
          ? _tintedCell(
              '${sp.avgVerticalRatioPercent!.toStringAsFixed(1)}%',
              vrZone,
            )
          : _mutedDashCell(),
      sp.avgStanceTimeBalancePercent != null
          ? _tintedCell(
              '${sp.avgStanceTimeBalancePercent!.toStringAsFixed(1)}% L',
              balZone,
            )
          : _mutedDashCell(),
      sp.avgLegStiffnessKNm != null
          ? _tintedCell(
              sp.avgLegStiffnessKNm!.toStringAsFixed(2),
              klegZone,
            )
          : _mutedDashCell(),
      sp.avgOverstridingRiskIndex != null
          ? _tintedCell(
              sp.avgOverstridingRiskIndex!.toStringAsFixed(0),
              oriZone,
            )
          : _mutedDashCell(),
      _buildPropulsionCell(sp, s),
    ];

    final Color rowBg;
    if (isInspected) {
      rowBg = LabTheme.primaryCyan.withOpacity(0.14);
    } else if (isHovered) {
      rowBg = LabTheme.primaryCyan.withOpacity(0.06);
    } else {
      rowBg = Colors.transparent;
    }

    return MouseRegion(
      cursor: isClickable ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: isClickable
          ? (_) => setState(() => _hoveredLapIndex = lapIdx)
          : null,
      onExit: isClickable
          ? (_) {
              if (_hoveredLapIndex == lapIdx) {
                setState(() => _hoveredLapIndex = null);
              }
            }
          : null,
      child: GestureDetector(
        key: ValueKey('tier4_lap_row_metrics_$lapIdx'),
        behavior: HitTestBehavior.opaque,
        onTap: isClickable ? () => controller.openLapInspector(lapIdx) : null,
        child: Container(
          height: kDataRowHeight,
          decoration: BoxDecoration(
            color: rowBg,
            border: const Border(
              bottom: BorderSide(color: LabTheme.border, width: 1),
            ),
          ),
          child: Row(
            children: [
              for (int c = 0; c < cells.length; c++)
                SizedBox(
                  width: widths[c],
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: c == 0
                          ? 4.0 + kFirstScrollableColExtraLeftPadding
                          : 4.0,
                      right: 4.0,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: cells[c],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGradeCell(SplitSummary sp, AppStrings s, int lapIdx) {
    final gradeText =
        '${sp.avgGradePercent >= 0 ? '+' : ''}${sp.avgGradePercent.toStringAsFixed(1)}%';
    final terrain = sp.terrainCategory;
    if (terrain == null) {
      return Text(gradeText, style: _cellStyle);
    }

    final color = TerrainSlopeBadge.colorFor(terrain);
    final bg = terrain == LapTerrainCategory.flat
        ? Colors.transparent
        : color.withOpacity(0.12);
    final textColor = terrain == LapTerrainCategory.flat
        ? LabTheme.textSecondary
        : color;

    return Tooltip(
      message: '${s.terrainTagLabel(terrain)} ($gradeText)',
      child: Container(
        key: ValueKey('tier4_grade_cell_$lapIdx'),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              TerrainSlopeBadge.iconFor(terrain),
              key: ValueKey('tier4_terrain_icon_$lapIdx'),
              size: 13.0,
              color: color,
            ),
            const SizedBox(width: 3.5),
            Flexible(
              child: Text(
                gradeText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 11.0,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPropulsionCell(SplitSummary sp, AppStrings s) {
    final p = sp.propulsion;
    if (p == null) {
      return _mutedDashCell();
    }
    final hip = p.hipDrivePercent.round().clamp(0, 100);
    final leg = 100 - hip;
    final compactText = hip >= 50
        ? '$hip% ${s.propulsionHipShort}'
        : '$leg% ${s.propulsionLegShort}';

    final Color bg;
    final Color fg;
    switch (p.patternBias) {
      case PropulsionPatternBias.hipDriven:
        bg = const Color(0xFF14B8A6).withOpacity(0.12);
        fg = const Color(0xFF2DD4BF);
      case PropulsionPatternBias.balanced:
        bg = Colors.transparent;
        fg = LabTheme.textSecondary;
      case PropulsionPatternBias.legDriven:
        bg = const Color(0xFFF59E0B).withOpacity(0.12);
        fg = const Color(0xFFFBBF24);
    }

    final driversText =
        p.topDrivers.map((d) => s.propulsionDriverTag(d)).join(' • ');
    final tooltipMsg = driversText.isNotEmpty
        ? '${s.propulsionScrubReadout(p.hipDrivePercent)} (${s.propulsionBiasLabel(p.patternBias)})\n$driversText'
        : '${s.propulsionScrubReadout(p.hipDrivePercent)} (${s.propulsionBiasLabel(p.patternBias)})';

    return Tooltip(
      message: tooltipMsg,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          compactText,
          style: TextStyle(
            color: fg,
            fontSize: 11.0,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  Widget _buildSplitCell(
    SplitSummary sp,
    AppStrings s, {
    required int lapIdx,
    required bool isClickable,
    required bool isInspected,
    required bool isHovered,
  }) {
    if (!sp.isGarminLap) {
      return Text(
        sp.name,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          color: LabTheme.primaryCyan,
          fontSize: 11.5,
          height: 1.1,
        ),
      );
    }

    final phaseLabel = s.lapPhaseLabel(sp.lapPhase);
    final phaseColor = _phaseColor(sp.lapPhase);
    final startKm = (sp.startDistanceM / 1000.0).toStringAsFixed(2);
    final endKm = (sp.endDistanceM / 1000.0).toStringAsFixed(2);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 4,
                runSpacing: 1,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    sp.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: LabTheme.primaryCyan,
                      fontSize: 10.5,
                      height: 1.05,
                    ),
                  ),
                  if (phaseLabel != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 0.5,
                      ),
                      decoration: BoxDecoration(
                        color: phaseColor.withOpacity(0.16),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: phaseColor.withOpacity(0.5),
                          width: 0.7,
                        ),
                      ),
                      child: Text(
                        phaseLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: phaseColor,
                          fontSize: 8.0,
                          fontWeight: FontWeight.w700,
                          height: 1.05,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '$startKm – $endKm km',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: const TextStyle(
                  color: LabTheme.textMuted,
                  fontSize: 8.5,
                  height: 1.05,
                ),
              ),
            ],
          ),
        ),
        if (isClickable) ...[
          const SizedBox(width: 4),
          Tooltip(
            message: s.lapInspectorOpenTooltip,
            child: Icon(
              Icons.map_outlined,
              key: ValueKey('tier4_lap_map_cue_$lapIdx'),
              size: 14.5,
              color: (isInspected || isHovered)
                  ? LabTheme.primaryCyan
                  : LabTheme.primaryCyan.withOpacity(0.62),
            ),
          ),
        ],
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

  Widget _buildRunTypeBadgeCell({
    required int lapIdx,
    required SessionRunType runType,
    required bool isManual,
    required AppStrings s,
    required AppLocale locale,
  }) {
    final color = isManual ? LabTheme.monitorAmber : LabTheme.optimalGreen;
    final modeTag = isManual ? s.runTypeManualBadge : s.runTypeAutoBadge;
    return Tooltip(
      message: '${runType.label(locale)} ($modeTag)',
      child: Container(
        key: ValueKey('tier4_lap_run_type_pill_$lapIdx'),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withOpacity(0.16),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: color.withOpacity(0.60)),
        ),
        child: Text(
          '${runType.shortLabel(locale)}${isManual ? '*' : ''}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color,
            fontSize: 10.0,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _mutedDashCell() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      child: Text(
        '—',
        style: TextStyle(
          color: LabTheme.textMuted,
          fontSize: 10.5,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _tintedCell(String text, MetricStatusZone zone) {
    final Color bg;
    final Color fg;
    switch (zone) {
      case MetricStatusZone.optimal:
        bg = LabTheme.optimalGreenBg.withOpacity(0.2);
        fg = LabTheme.optimalGreen;
      case MetricStatusZone.monitor:
        bg = LabTheme.monitorAmberBg.withOpacity(0.25);
        fg = LabTheme.monitorAmber;
      case MetricStatusZone.actionNeeded:
        bg = LabTheme.actionRedBg.withOpacity(0.3);
        fg = LabTheme.actionRed;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
        style: TextStyle(color: fg, fontSize: 10.5, fontWeight: FontWeight.w600),
      ),
    );
  }

  static const TextStyle _cellStyle = TextStyle(
    color: LabTheme.textPrimary,
    fontSize: 10.5,
  );

  static String _formatPace(double secPerKm) {
    if (secPerKm <= 0.0 || secPerKm.isNaN || secPerKm.isInfinite) return '-';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

/// Sliver-based Tier 4 heatmap table mounting a pinned 19-column sticky header
/// (`tier4_sticky_header_row`) synchronized bidirectionally with zero horizontal
/// drift against the scrolling body (`tier4_metrics_scroll_view`).
class SliverSplitsHeatmapTable extends StatefulWidget {
  final AnalyzedActivity activity;
  final AppController controller;
  final ThresholdEvaluator evaluator;
  final SplitTooltipBuilder tooltipBuilder;
  final bool attachedToAccordionHeader;

  const SliverSplitsHeatmapTable({
    super.key,
    required this.activity,
    required this.controller,
    this.evaluator = const ThresholdEvaluator(),
    this.tooltipBuilder = const SplitTooltipBuilder(),
    this.attachedToAccordionHeader = false,
  });

  @override
  State<SliverSplitsHeatmapTable> createState() =>
      _SliverSplitsHeatmapTableState();
}

class _SliverSplitsHeatmapTableState extends State<SliverSplitsHeatmapTable>
    with _SplitsHeatmapTableMixin {
  late final ScrollController _headerHorizontalController;
  late final ScrollController _bodyHorizontalController;
  bool _isSyncingHorizontal = false;
  double _lastSyncedOffset = 0.0;

  @override
  AnalyzedActivity get tableActivity => widget.activity;

  @override
  AppController get tableController => widget.controller;

  @override
  ThresholdEvaluator get tableEvaluator => widget.evaluator;

  @override
  SplitTooltipBuilder get tableTooltipBuilder => widget.tooltipBuilder;

  @override
  void initState() {
    super.initState();
    _headerHorizontalController = ScrollController()
      ..addListener(
        () => _syncHorizontal(
          _headerHorizontalController,
          _bodyHorizontalController,
        ),
      );
    _bodyHorizontalController = ScrollController()
      ..addListener(
        () => _syncHorizontal(
          _bodyHorizontalController,
          _headerHorizontalController,
        ),
      );
  }

  @override
  void dispose() {
    _headerHorizontalController.dispose();
    _bodyHorizontalController.dispose();
    super.dispose();
  }

  void _syncHorizontal(ScrollController source, ScrollController target) {
    if (_isSyncingHorizontal || !source.hasClients) return;
    final srcOffset = source.offset;
    _lastSyncedOffset = srcOffset;
    if (!target.hasClients) return;
    final maxExtent = target.position.maxScrollExtent;
    final clamped = srcOffset.clamp(0.0, maxExtent).toDouble();
    if ((target.offset - clamped).abs() < 1e-4) return;
    _isSyncingHorizontal = true;
    try {
      target.jumpTo(clamped);
    } finally {
      _isSyncingHorizontal = false;
    }
  }

  void _ensureAlignedAfterBuild() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isSyncingHorizontal) return;
      if (_headerHorizontalController.hasClients &&
          _bodyHorizontalController.hasClients) {
        final target = _lastSyncedOffset;
        final hMax = _headerHorizontalController.position.maxScrollExtent;
        final bMax = _bodyHorizontalController.position.maxScrollExtent;
        final hTarget = target.clamp(0.0, hMax).toDouble();
        final bTarget = target.clamp(0.0, bMax).toDouble();
        if ((_headerHorizontalController.offset - hTarget).abs() >= 0.5 ||
            (_bodyHorizontalController.offset - bTarget).abs() >= 0.5) {
          _isSyncingHorizontal = true;
          try {
            if ((_headerHorizontalController.offset - hTarget).abs() >= 0.5) {
              _headerHorizontalController.jumpTo(hTarget);
            }
            if ((_bodyHorizontalController.offset - bTarget).abs() >= 0.5) {
              _bodyHorizontalController.jumpTo(bTarget);
            }
          } finally {
            _isSyncingHorizontal = false;
          }
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    final controller = widget.controller;
    final s = AppStrings.of(controller.locale);
    final splits = activity.includedLapSummaries;
    final entries = buildTableEntries(activity);
    final profile = controller.activeProfile;
    final runType = controller.activeRunType;
    final isStryd = activity.detectedHardware.isStrydPower;
    final useTouch = Responsive.useTouchSheets(context);
    final bodyPad = Responsive.cardBodyPadding(context);

    final bool showRunTypeCol = activity.isPerLapMode;
    final tooltips = widget.tooltipBuilder.buildAllTooltips(
      activity: activity,
      profile: profile,
      runType: runType,
      locale: controller.locale,
      showGarminLaps: true,
      runTypeMode: activity.runTypeMode,
      distinctActiveRunTypes: activity.distinctActiveLapRunTypes,
    );

    const guideBuilder = ChartReadingGuideBuilder();
    final guide = guideBuilder.buildGuide(
      chartId: 'chart7b_splits_table',
      profile: profile,
      runType: runType,
      locale: controller.locale,
      isHillyCourse: activity.isHillyCourse,
      runTypeMode: activity.runTypeMode,
      distinctActiveRunTypes: activity.distinctActiveLapRunTypes,
    );

    final splitTooltip = tooltips.first;
    final metricTooltips = showRunTypeCol
        ? [
            widget.tooltipBuilder.buildRunTypeColumnTooltip(
              locale: controller.locale,
              distinctActiveRunTypes: activity.distinctActiveLapRunTypes,
            ),
            ...tooltips.skip(1),
          ]
        : tooltips.skip(1).toList();

    _ensureAlignedAfterBuild();

    final bool attached = widget.attachedToAccordionHeader;
    final Color frameBorderColor = attached
        ? LabTheme.primaryCyan.withOpacity(0.65)
        : LabTheme.border;
    final double frameBorderWidth = attached ? 1.4 : 1.0;

    final Widget topChromeInner = Container(
      decoration: BoxDecoration(
        color: LabTheme.cardSurface,
        borderRadius: attached
            ? null
            : const BorderRadius.vertical(top: Radius.circular(12)),
        border: Border(
          top: attached
              ? BorderSide.none
              : BorderSide(color: frameBorderColor, width: frameBorderWidth),
          left: BorderSide(color: frameBorderColor, width: frameBorderWidth),
          right: BorderSide(color: frameBorderColor, width: frameBorderWidth),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCardHeader(
            title: s.chart7bTitle,
            subtitle: s.chart7bSubtitle,
            tierBadge: 'TIER 4 • CHART 7B',
            readingGuide: guide,
            locale: controller.locale,
            trailing: buildCardTrailing(activity, s, splits.length),
          ),
          const Divider(height: 1, color: LabTheme.border),
          Padding(
            padding: EdgeInsets.fromLTRB(
              bodyPad.left,
              bodyPad.top,
              bodyPad.right,
              0,
            ),
            child: useTouch
                ? buildTouchScrollHint(s)
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );

    final Widget bodyRowsInner = Container(
      decoration: attached
          ? const BoxDecoration(color: LabTheme.cardSurface)
          : BoxDecoration(
              color: LabTheme.cardSurface,
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(12)),
              border: Border(
                left: BorderSide(
                  color: frameBorderColor,
                  width: frameBorderWidth,
                ),
                right: BorderSide(
                  color: frameBorderColor,
                  width: frameBorderWidth,
                ),
                bottom: BorderSide(
                  color: frameBorderColor,
                  width: frameBorderWidth,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
      padding: EdgeInsets.fromLTRB(
        bodyPad.left + (attached ? frameBorderWidth : 0.0),
        0,
        bodyPad.right + (attached ? frameBorderWidth : 0.0),
        bodyPad.bottom + (attached ? frameBorderWidth : 0.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildFrozenColumn(
            entries: entries,
            activity: activity,
            controller: controller,
            s: s,
          ),
          Expanded(
            child: Scrollbar(
              controller: _bodyHorizontalController,
              thumbVisibility: true,
              child: SingleChildScrollView(
                key: const ValueKey('tier4_metrics_scroll_view'),
                controller: _bodyHorizontalController,
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                child: buildMetricsBodyColumn(
                  entries: entries,
                  activity: activity,
                  controller: controller,
                  profile: profile,
                  isStryd: isStryd,
                  s: s,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return SliverMainAxisGroup(
      slivers: [
        // 1. Card Top Chrome (Flush when attached to expanded TIER 4 header)
        SliverToBoxAdapter(child: topChromeInner),

        // 2. Sticky 19-Column Header (Frozen SPLIT + Synced Columns 2–19)
        SliverPersistentHeader(
          pinned: true,
          delegate: _StickySplitsHeaderDelegate(
            activity: activity,
            locale: controller.locale,
            profile: profile,
            runType: runType,
            showRunTypeCol: showRunTypeCol,
            splitTooltip: splitTooltip,
            metricTooltips: metricTooltips,
            headerHorizontalController: _headerHorizontalController,
            bodyPad: bodyPad,
            attachedToAccordionHeader: attached,
          ),
        ),

        // 3. Table Body Rows + Bottom Card Chrome
        SliverToBoxAdapter(
          child: attached
              ? CustomPaint(
                  foregroundPainter: AccordionFrameBorderPainter(
                    radius: 10.0,
                    borderColor: frameBorderColor,
                    borderWidth: frameBorderWidth,
                    mode: AccordionFrameMode.bottomOpen,
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(10),
                    ),
                    child: bodyRowsInner,
                  ),
                )
              : bodyRowsInner,
        ),
      ],
    );
  }
}

class _StickySplitsHeaderDelegate extends SliverPersistentHeaderDelegate {
  final AnalyzedActivity activity;
  final AppLocale locale;
  final RunnerProfile profile;
  final SessionRunType runType;
  final bool showRunTypeCol;
  final SplitColumnTooltipSpec splitTooltip;
  final List<SplitColumnTooltipSpec> metricTooltips;
  final ScrollController headerHorizontalController;
  final EdgeInsets bodyPad;
  final bool attachedToAccordionHeader;

  const _StickySplitsHeaderDelegate({
    required this.activity,
    required this.locale,
    required this.profile,
    required this.runType,
    this.showRunTypeCol = false,
    required this.splitTooltip,
    required this.metricTooltips,
    required this.headerHorizontalController,
    required this.bodyPad,
    this.attachedToAccordionHeader = false,
  });

  @override
  double get minExtent => _SplitsHeatmapTableMixin.kHeadingRowHeight;

  @override
  double get maxExtent => _SplitsHeatmapTableMixin.kHeadingRowHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final bool isPinned = overlapsContent || shrinkOffset > 0.5;
    final bool attached = attachedToAccordionHeader;
    final Color frameBorderColor = attached
        ? LabTheme.primaryCyan.withOpacity(0.65)
        : LabTheme.border;
    final double frameBorderWidth = attached ? 1.4 : 1.0;

    return Container(
      key: const ValueKey('tier4_sticky_header_row'),
      height: _SplitsHeatmapTableMixin.kHeadingRowHeight,
      padding: EdgeInsets.fromLTRB(
        bodyPad.left,
        0,
        bodyPad.right,
        0,
      ),
      decoration: BoxDecoration(
        color: LabTheme.cardSurface,
        border: Border(
          left: BorderSide(color: frameBorderColor, width: frameBorderWidth),
          right: BorderSide(color: frameBorderColor, width: frameBorderWidth),
        ),
        boxShadow: isPinned
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.45),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SplitsHeatmapTableMixin.buildFrozenHeaderCell(
            splitTooltip: splitTooltip,
            locale: locale,
            isPinned: isPinned,
          ),
          Expanded(
            child: SingleChildScrollView(
              key: const ValueKey('tier4_header_horizontal_scroll'),
              controller: headerHorizontalController,
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              child: _SplitsHeatmapTableMixin.buildMetricsHeaderRow(
                metricTooltips: metricTooltips,
                locale: locale,
                showRunTypeCol: showRunTypeCol,
                isPinned: isPinned,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickySplitsHeaderDelegate oldDelegate) {
    return activity != oldDelegate.activity ||
        locale != oldDelegate.locale ||
        profile != oldDelegate.profile ||
        runType != oldDelegate.runType ||
        showRunTypeCol != oldDelegate.showRunTypeCol ||
        bodyPad != oldDelegate.bodyPad ||
        attachedToAccordionHeader != oldDelegate.attachedToAccordionHeader ||
        headerHorizontalController != oldDelegate.headerHorizontalController ||
        !listEquals(metricTooltips, oldDelegate.metricTooltips);
  }
}

/// Standalone box-widget Tier 4 heatmap table preserved for isolated box-layout
/// widget and golden tests outside a `CustomScrollView`.
class SplitsHeatmapTable extends StatefulWidget {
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
  State<SplitsHeatmapTable> createState() => _SplitsHeatmapTableState();
}

class _SplitsHeatmapTableState extends State<SplitsHeatmapTable>
    with _SplitsHeatmapTableMixin {
  late final ScrollController _horizontalScrollController;

  @override
  AnalyzedActivity get tableActivity => widget.activity;

  @override
  AppController get tableController => widget.controller;

  @override
  ThresholdEvaluator get tableEvaluator => widget.evaluator;

  @override
  SplitTooltipBuilder get tableTooltipBuilder => widget.tooltipBuilder;

  @override
  void initState() {
    super.initState();
    _horizontalScrollController = ScrollController();
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    final controller = widget.controller;
    final s = AppStrings.of(controller.locale);
    final splits = activity.includedLapSummaries;
    final entries = buildTableEntries(activity);
    final profile = controller.activeProfile;
    final runType = controller.activeRunType;
    final isStryd = activity.detectedHardware.isStrydPower;
    final useTouch = Responsive.useTouchSheets(context);

    final bool showRunTypeCol = activity.isPerLapMode;
    final tooltips = widget.tooltipBuilder.buildAllTooltips(
      activity: activity,
      profile: profile,
      runType: runType,
      locale: controller.locale,
      showGarminLaps: true,
      runTypeMode: activity.runTypeMode,
      distinctActiveRunTypes: activity.distinctActiveLapRunTypes,
    );

    const guideBuilder = ChartReadingGuideBuilder();
    final guide = guideBuilder.buildGuide(
      chartId: 'chart7b_splits_table',
      profile: profile,
      runType: runType,
      locale: controller.locale,
      isHillyCourse: activity.isHillyCourse,
      runTypeMode: activity.runTypeMode,
      distinctActiveRunTypes: activity.distinctActiveLapRunTypes,
    );

    final splitTooltip = tooltips.first;
    final metricTooltips = showRunTypeCol
        ? [
            widget.tooltipBuilder.buildRunTypeColumnTooltip(
              locale: controller.locale,
              distinctActiveRunTypes: activity.distinctActiveLapRunTypes,
            ),
            ...tooltips.skip(1),
          ]
        : tooltips.skip(1).toList();

    return SectionCard(
      title: s.chart7bTitle,
      subtitle: s.chart7bSubtitle,
      tierBadge: 'TIER 4 • CHART 7B',
      readingGuide: guide,
      locale: controller.locale,
      trailing: buildCardTrailing(activity, s, splits.length),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (useTouch) buildTouchScrollHint(s),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildFrozenColumn(
                entries: entries,
                activity: activity,
                controller: controller,
                s: s,
                headerTooltip: splitTooltip,
              ),
              Expanded(
                child: Scrollbar(
                  controller: _horizontalScrollController,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    key: const ValueKey('tier4_metrics_scroll_view'),
                    controller: _horizontalScrollController,
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    child: buildMetricsBodyColumn(
                      entries: entries,
                      activity: activity,
                      controller: controller,
                      profile: profile,
                      isStryd: isStryd,
                      s: s,
                      headerTooltips: metricTooltips,
                    ),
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
