import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/models/editable_lap.dart';
import '../../domain/models/lap_filter_state.dart';
import '../../domain/models/raw_fit_activity.dart';
import '../../domain/models/runner_profile.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../domain/services/split_tooltip_builder.dart';
import '../../domain/services/threshold_evaluator.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/metric_tooltip.dart';
import '../common/responsive.dart';
import '../common/section_card.dart';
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

class _SplitsHeatmapTableState extends State<SplitsHeatmapTable> {
  static const double _kHeadingRowHeight = 40.0;
  static const double _kDataRowHeight = 52.0;
  static const double _kSeparatorRowHeight = 28.0;
  static const double _kFrozenColWidth = 108.0;

  int? _hoveredLapIndex;

  static const List<double> _kMetricColWidths = [
    64.0, // 2. DIST
    70.0, // 3. PACE
    68.0, // 4. GAP
    76.0, // 5. GRADE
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
  ];

  static const double _kTotalMetricsWidth = 1278.0;

  late final ScrollController _horizontalScrollController;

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

  List<_SplitTableEntry> _buildEntries(AnalyzedActivity activity) {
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

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    final controller = widget.controller;
    final s = AppStrings.of(controller.locale);
    final splits = activity.includedLapSummaries;
    final entries = _buildEntries(activity);
    final profile = controller.activeProfile;
    final runType = controller.activeRunType;
    final isStryd = activity.detectedHardware.isStrydPower;
    final useTouch = Responsive.useTouchSheets(context);

    final tooltips = widget.tooltipBuilder.buildAllTooltips(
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

    final splitTooltip = tooltips.first;
    final metricTooltips = tooltips.skip(1).toList();

    return SectionCard(
      title: s.chart7bTitle,
      subtitle: s.chart7bSubtitle,
      tierBadge: 'TIER 4 • CHART 7B',
      readingGuide: guide,
      locale: controller.locale,
      trailing: Wrap(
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
                            splits.length,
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
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (useTouch)
            Padding(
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
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Frozen Column 1: SPLIT
              Container(
                key: const ValueKey('tier4_frozen_split_column'),
                width: _kFrozenColWidth,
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
                    // Header (40 px)
                    Container(
                      height: _kHeadingRowHeight,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.centerLeft,
                      decoration: const BoxDecoration(
                        color: LabTheme.cardSurfaceLight,
                        border: Border(
                          bottom: BorderSide(color: LabTheme.border, width: 1),
                        ),
                      ),
                      child: ScientificHeaderTooltip(
                        spec: splitTooltip,
                        locale: controller.locale,
                        isRightmost: false,
                      ),
                    ),
                    for (final entry in entries)
                      switch (entry) {
                        _LapRowEntry(:final split) =>
                          _buildFrozenRow(split, activity, controller, s),
                        _DiscontinuityRowEntry(:final discontinuity) =>
                          Container(
                            key: ValueKey(
                              'tier4_discontinuity_stub_${discontinuity.afterLapIndex}_${discontinuity.beforeLapIndex}',
                            ),
                            height: _kSeparatorRowHeight,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            alignment: Alignment.centerLeft,
                            decoration: BoxDecoration(
                              color: LabTheme.background.withOpacity(0.75),
                              border: const Border(
                                bottom: BorderSide(
                                  color: LabTheme.border,
                                  width: 1,
                                ),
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
                                        color: LabTheme.textMuted
                                            .withOpacity(0.65),
                                        width: 1,
                                      ),
                                      right: BorderSide(
                                        color: LabTheme.textMuted
                                            .withOpacity(0.65),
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
                          ),
                      },
                  ],
                ),
              ),

              // Horizontally Scrollable Columns 2-18 (DIST through ORI)
              Expanded(
                child: Scrollbar(
                  controller: _horizontalScrollController,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    key: const ValueKey('tier4_metrics_scroll_view'),
                    controller: _horizontalScrollController,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: _kTotalMetricsWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Header Row (40 px)
                          Container(
                            height: _kHeadingRowHeight,
                            decoration: const BoxDecoration(
                              color: LabTheme.cardSurfaceLight,
                              border: Border(
                                bottom: BorderSide(
                                  color: LabTheme.border,
                                  width: 1,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                for (int c = 0;
                                    c < metricTooltips.length;
                                    c++)
                                  SizedBox(
                                    width: _kMetricColWidths[c],
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: ScientificHeaderTooltip(
                                          spec: metricTooltips[c],
                                          locale: controller.locale,
                                          isRightmost:
                                              metricTooltips[c].columnIndex >=
                                                  15,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          for (final entry in entries)
                            switch (entry) {
                              _LapRowEntry(:final split) =>
                                _buildMetricsRow(
                                  split,
                                  activity,
                                  controller,
                                  profile,
                                  isStryd,
                                ),
                              _DiscontinuityRowEntry(:final discontinuity) =>
                                _buildDiscontinuityRow(discontinuity, s),
                            },
                        ],
                      ),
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

  Widget _buildDiscontinuityRow(
    ExclusionDiscontinuity d,
    AppStrings s,
  ) {
    final skippedKm = (d.skippedDistanceM / 1000.0).toStringAsFixed(2);
    return Container(
      key: ValueKey(
        'tier4_discontinuity_row_${d.afterLapIndex}_${d.beforeLapIndex}',
      ),
      width: _kTotalMetricsWidth,
      height: _kSeparatorRowHeight,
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
          height: _kDataRowHeight,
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
  ) {
    final lapIdx = sp.originalLapIndex ?? sp.splitIndex;
    final isClickable = _isLapRowClickable(activity, sp);
    final isInspected = isClickable && controller.inspectedLapIndex == lapIdx;
    final isHovered = isClickable && _hoveredLapIndex == lapIdx;
    final evaluator = widget.evaluator;
    final v = sp.avgSpeedMs;
    final runType = widget.controller.activeRunType;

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

    final cells = <Widget>[
      Text('${(sp.distanceM / 1000.0).toStringAsFixed(2)}k', style: _cellStyle),
      _tintedCell(_formatPace(sp.avgPaceSecPerKm), paceZone),
      _tintedCell(_formatPace(sp.avgGapPaceSecPerKm), gapZone),
      Text(
        '${sp.avgGradePercent >= 0 ? '+' : ''}${sp.avgGradePercent.toStringAsFixed(1)}%',
        style: _cellStyle,
      ),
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
          height: _kDataRowHeight,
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
                  width: _kMetricColWidths[c],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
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
