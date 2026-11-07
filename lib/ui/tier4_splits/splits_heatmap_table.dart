import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/threshold_evaluator.dart';
import '../../state/app_controller.dart';
import '../common/section_card.dart';
import '../theme/lab_theme.dart';

class SplitsHeatmapTable extends StatelessWidget {
  final AnalyzedActivity activity;
  final AppController controller;
  final ThresholdEvaluator evaluator;

  const SplitsHeatmapTable({
    super.key,
    required this.activity,
    required this.controller,
    this.evaluator = const ThresholdEvaluator(),
  });

  @override
  Widget build(BuildContext context) {
    final showGarminLaps = controller.showGarminLapsInTable;
    final splits = showGarminLaps ? activity.garminLaps : activity.autoKmSplits;

    return SectionCard(
      title: 'Tier 4 — Chart 7b: Splits & Lap Biomechanical Heatmap Table',
      subtitle: '18-column biomechanical & physiological telemetry table with speed-contextualized cell status tinting',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton(
            onPressed: () => controller.toggleLapTable(false),
            style: OutlinedButton.styleFrom(
              backgroundColor: !showGarminLaps ? LabTheme.primaryCyan.withOpacity(0.15) : Colors.transparent,
              side: BorderSide(color: !showGarminLaps ? LabTheme.primaryCyan : LabTheme.border),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            child: Text(
              'Auto 1 km Splits',
              style: TextStyle(
                color: !showGarminLaps ? LabTheme.primaryCyan : LabTheme.textSecondary,
                fontSize: 11,
                fontWeight: !showGarminLaps ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          const SizedBox(width: 6),
          OutlinedButton(
            onPressed: () => controller.toggleLapTable(true),
            style: OutlinedButton.styleFrom(
              backgroundColor: showGarminLaps ? LabTheme.primaryCyan.withOpacity(0.15) : Colors.transparent,
              side: BorderSide(color: showGarminLaps ? LabTheme.primaryCyan : LabTheme.border),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            child: Text(
              'Recorded FIT Laps (${activity.garminLaps.length})',
              style: TextStyle(
                color: showGarminLaps ? LabTheme.primaryCyan : LabTheme.textSecondary,
                fontSize: 11,
                fontWeight: showGarminLaps ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 38,
          dataRowMinHeight: 34,
          dataRowMaxHeight: 36,
          columnSpacing: 14,
          horizontalMargin: 8,
          headingRowColor: MaterialStateProperty.all(LabTheme.cardSurfaceLight),
          columns: const [
            DataColumn(label: Text('SPLIT', style: _headerStyle)),
            DataColumn(label: Text('DIST', style: _headerStyle)),
            DataColumn(label: Text('PACE', style: _headerStyle)),
            DataColumn(label: Text('GAP', style: _headerStyle)),
            DataColumn(label: Text('GRADE', style: _headerStyle)),
            DataColumn(label: Text('HR', style: _headerStyle)),
            DataColumn(label: Text('POWER', style: _headerStyle)),
            DataColumn(label: Text('RE_GAP', style: _headerStyle)),
            DataColumn(label: Text('CADENCE', style: _headerStyle)),
            DataColumn(label: Text('STEP L', style: _headerStyle)),
            DataColumn(label: Text('GCT', style: _headerStyle)),
            DataColumn(label: Text('FLIGHT', style: _headerStyle)),
            DataColumn(label: Text('DUTY F', style: _headerStyle)),
            DataColumn(label: Text('V.OSC', style: _headerStyle)),
            DataColumn(label: Text('V.RATIO', style: _headerStyle)),
            DataColumn(label: Text('L / R BAL', style: _headerStyle)),
            DataColumn(label: Text('k_leg', style: _headerStyle)),
            DataColumn(label: Text('ORI', style: _headerStyle)),
          ],
          rows: splits.map((s) => _buildRow(s)).toList(),
        ),
      ),
    );
  }

  DataRow _buildRow(SplitSummary s) {
    final v = s.avgSpeedMs;

    // Status zones
    final cadZone = s.avgCadenceSpm != null ? evaluator.evaluateCadence(s.avgCadenceSpm!, v) : MetricStatusZone.optimal;
    final gctZone = s.avgStanceTimeMs != null ? evaluator.evaluateGct(s.avgStanceTimeMs!, v) : MetricStatusZone.optimal;
    final dfZone = s.avgStepDutyFactorPercent != null ? evaluator.evaluateDutyFactor(s.avgStepDutyFactorPercent!) : MetricStatusZone.optimal;
    final vrZone = s.avgVerticalRatioPercent != null ? evaluator.evaluateVerticalRatio(s.avgVerticalRatioPercent!) : MetricStatusZone.optimal;
    final balZone = s.avgStanceTimeBalancePercent != null ? evaluator.evaluateGctBalance(s.avgStanceTimeBalancePercent!) : MetricStatusZone.optimal;
    final oriZone = s.avgOverstridingRiskIndex != null ? evaluator.evaluateOri(s.avgOverstridingRiskIndex!) : MetricStatusZone.optimal;

    return DataRow(
      cells: [
        DataCell(Text(s.name, style: const TextStyle(fontWeight: FontWeight.bold, color: LabTheme.primaryCyan, fontSize: 11.5))),
        DataCell(Text('${(s.distanceM / 1000.0).toStringAsFixed(2)}k', style: _cellStyle)),
        DataCell(Text(_formatPace(s.avgPaceSecPerKm), style: _cellStyle)),
        DataCell(Text(_formatPace(s.avgGapPaceSecPerKm), style: _cellStyle)),
        DataCell(Text('${s.avgGradePercent >= 0 ? '+' : ''}${s.avgGradePercent.toStringAsFixed(1)}%', style: _cellStyle)),
        DataCell(Text(s.avgHeartRateBpm != null ? '${s.avgHeartRateBpm!.toStringAsFixed(0)} bpm' : '-', style: _cellStyle)),
        DataCell(Text(s.avgPowerWatts != null ? '${s.avgPowerWatts!.toStringAsFixed(0)} W' : '-', style: _cellStyle)),
        DataCell(Text(s.avgRunningEffectiveness != null ? s.avgRunningEffectiveness!.toStringAsFixed(2) : '-', style: _cellStyle)),
        DataCell(_tintedCell('${s.avgCadenceSpm?.toStringAsFixed(0) ?? '-'} spm', cadZone)),
        DataCell(Text(s.avgStepLengthM != null ? '${s.avgStepLengthM!.toStringAsFixed(2)} m' : '-', style: _cellStyle)),
        DataCell(_tintedCell('${s.avgStanceTimeMs?.toStringAsFixed(0) ?? '-'} ms', gctZone)),
        DataCell(Text(s.avgFlightTimeMs != null ? '${s.avgFlightTimeMs!.toStringAsFixed(0)} ms' : '-', style: _cellStyle)),
        DataCell(_tintedCell('${s.avgStepDutyFactorPercent?.toStringAsFixed(1) ?? '-'}%', dfZone)),
        DataCell(Text(s.avgVerticalOscillationCm != null ? '${s.avgVerticalOscillationCm!.toStringAsFixed(1)} cm' : '-', style: _cellStyle)),
        DataCell(_tintedCell('${s.avgVerticalRatioPercent?.toStringAsFixed(1) ?? '-'}%', vrZone)),
        DataCell(_tintedCell('${s.avgStanceTimeBalancePercent?.toStringAsFixed(1) ?? '-'}% L', balZone)),
        DataCell(Text(s.avgLegStiffnessKNm != null ? s.avgLegStiffnessKNm!.toStringAsFixed(2) : '-', style: _cellStyle)),
        DataCell(_tintedCell(s.avgOverstridingRiskIndex != null ? s.avgOverstridingRiskIndex!.toStringAsFixed(0) : '-', oriZone)),
      ],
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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }

  static const TextStyle _headerStyle = TextStyle(
    color: LabTheme.textSecondary,
    fontSize: 10,
    fontWeight: FontWeight.bold,
    letterSpacing: 0.5,
  );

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
