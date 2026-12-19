import 'package:flutter/material.dart';

import '../../../domain/models/lap_inspector_data.dart';
import '../../../domain/models/propulsion_analysis.dart';
import '../../../domain/models/raw_fit_activity.dart';
import '../../../domain/models/session_run_type.dart';
import '../../../l10n/app_strings.dart';
import '../../../state/app_controller.dart';
import '../../common/terrain_slope_badge.dart';
import '../../theme/lab_theme.dart';

/// Compact Inspector header displaying Lap identity, phase pill, raw distance span,
/// included-lap sequential stepper (`◀ Prev / Next ▶`), close button, and 6-tile KPI strip.
class LapInspectorHeader extends StatelessWidget {
  final AppController controller;
  final LapInspectorData data;

  const LapInspectorHeader({
    super.key,
    required this.controller,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(controller.locale);
    final terrain = data.terrain;
    final phaseColor = _phaseColor(terrain.lapPhase);
    final phaseLabel =
        s.lapPhaseLabel(terrain.lapPhase) ?? s.phaseChipUnstructured;
    final startKm = (terrain.rawStartDistanceM / 1000.0).toStringAsFixed(2);
    final endKm = (terrain.rawEndDistanceM / 1000.0).toStringAsFixed(2);
    final distKm = (terrain.distanceM / 1000.0).toStringAsFixed(2);

    return Container(
      decoration: BoxDecoration(
        color: LabTheme.cardSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LabTheme.border),
      ),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Identity Row + Close Button
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.lapInspectorTitle(data.lapIndex),
                      key: const ValueKey('lap_inspector_title'),
                      style: const TextStyle(
                        color: LabTheme.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          key: const ValueKey('lap_inspector_phase_pill'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: phaseColor.withOpacity(0.16),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: phaseColor.withOpacity(0.55),
                            ),
                          ),
                          child: Text(
                            phaseLabel,
                            style: TextStyle(
                              color: phaseColor,
                              fontSize: 10.0,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (data.runTypeMode == RunTypeMode.perLap)
                          Builder(
                            builder: (_) {
                              final rt = data.paceTargetBracket.runType;
                              final badgeColor = data.isRunTypeManualOverride
                                  ? LabTheme.monitorAmber
                                  : LabTheme.optimalGreen;
                              final modeTag = data.isRunTypeManualOverride
                                  ? s.runTypeManualBadge
                                  : s.runTypeAutoBadge;
                              return Container(
                                key: const ValueKey(
                                    'lap_inspector_run_type_pill'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor.withOpacity(0.16),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: badgeColor.withOpacity(0.55),
                                  ),
                                ),
                                child: Text(
                                  '${s.lapInspectorPerLapBadge}: ${rt.shortLabel(controller.locale)} ($modeTag)',
                                  style: TextStyle(
                                    color: badgeColor,
                                    fontSize: 10.0,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              );
                            },
                          ),
                        if (terrain.terrainCategory != null)
                          TerrainSlopeBadge(
                            key: const ValueKey('lap_inspector_terrain_badge'),
                            category: terrain.terrainCategory!,
                            locale: controller.locale,
                            avgGradePercent: terrain.avgGradePercent,
                            compact: true,
                          ),
                        if (terrain.propulsion != null)
                          Builder(
                            builder: (_) {
                              final p = terrain.propulsion!;
                              final hipPct = p.hipDrivePercent.round();
                              final legPct = 100 - hipPct;
                              final Color badgeColor;
                              switch (p.patternBias) {
                                case PropulsionPatternBias.hipDriven:
                                  badgeColor = const Color(0xFF2DD4BF);
                                case PropulsionPatternBias.legDriven:
                                  badgeColor = LabTheme.monitorAmber;
                                case PropulsionPatternBias.balanced:
                                  badgeColor = LabTheme.textSecondary;
                              }
                              return Container(
                                key: const ValueKey(
                                  'lap_inspector_propulsion_badge',
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: badgeColor.withOpacity(0.55),
                                  ),
                                ),
                                child: Text(
                                  '${s.propulsionHipShort} $hipPct% / ${s.propulsionLegShort} $legPct%',
                                  style: TextStyle(
                                    color: badgeColor,
                                    fontSize: 10.0,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              );
                            },
                          ),
                        Text(
                          '$startKm – $endKm km ($distKm km)',
                          style: const TextStyle(
                            color: LabTheme.textSecondary,
                            fontSize: 11.0,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey('lap_inspector_close_btn'),
                tooltip: s.lapInspectorCloseTooltip,
                onPressed: controller.closeLapInspector,
                icon: const Icon(
                  Icons.close,
                  size: 18,
                  color: LabTheme.textSecondary,
                ),
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Sequential Included-Lap Stepper (◀ Prev | i / M | Next ▶)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('lap_inspector_prev_btn'),
                  onPressed: data.hasPreviousIncludedLap
                      ? () => controller.stepInspectedLap(-1)
                      : null,
                  icon: const Icon(Icons.chevron_left, size: 16),
                  label: Text(
                    s.lapInspectorPrevLap,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: LabTheme.primaryCyan,
                    disabledForegroundColor: LabTheme.textMuted.withOpacity(0.45),
                    side: BorderSide(
                      color: data.hasPreviousIncludedLap
                          ? LabTheme.primaryCyan.withOpacity(0.55)
                          : LabTheme.border,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 32),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Container(
                  key: const ValueKey('lap_inspector_stepper_position'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: LabTheme.background,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: LabTheme.border),
                  ),
                  child: Text(
                    '${data.includedLapPosition} / ${data.includedLapCount}',
                    style: const TextStyle(
                      color: LabTheme.textPrimary,
                      fontSize: 11.0,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: OutlinedButton(
                  key: const ValueKey('lap_inspector_next_btn'),
                  onPressed: data.hasNextIncludedLap
                      ? () => controller.stepInspectedLap(1)
                      : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: LabTheme.primaryCyan,
                    disabledForegroundColor: LabTheme.textMuted.withOpacity(0.45),
                    side: BorderSide(
                      color: data.hasNextIncludedLap
                          ? LabTheme.primaryCyan.withOpacity(0.55)
                          : LabTheme.border,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 32),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          s.lapInspectorNextLap,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.0,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right, size: 16),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Compact 3x2 Responsive Summary KPI Strip
          _buildKpiGrid(s, terrain),
        ],
      ),
    );
  }

  Widget _buildKpiGrid(AppStrings s, LapTerrainSummary terrain) {
    final tiles = [
      _KpiTileData(
        key: const ValueKey('lap_inspector_kpi_pace'),
        label: s.avgPace,
        value: _formatPace(terrain.avgPaceSecPerKm),
        color: LabTheme.primaryCyan,
      ),
      _KpiTileData(
        key: const ValueKey('lap_inspector_kpi_gap'),
        label: 'GAP',
        value: _formatPace(terrain.avgGapPaceSecPerKm),
        color: const Color(0xFF38BDF8),
      ),
      _KpiTileData(
        key: const ValueKey('lap_inspector_kpi_hr'),
        label: s.avgHr,
        value: terrain.avgHeartRateBpm != null
            ? '${terrain.avgHeartRateBpm!.toStringAsFixed(0)} bpm'
            : '—',
        color: const Color(0xFFEF4444),
      ),
      _KpiTileData(
        key: const ValueKey('lap_inspector_kpi_elev'),
        label: '+D / -D',
        value:
            '+${terrain.elevationGainM.toStringAsFixed(0)} m / -${terrain.elevationLossM.toStringAsFixed(0)} m',
        color: LabTheme.optimalGreen,
      ),
      _KpiTileData(
        key: const ValueKey('lap_inspector_kpi_avg_grade'),
        label: s.lapInspectorAvgGrade,
        value: _signedPct(terrain.avgGradePercent),
        color: LabTheme.monitorAmber,
      ),
      _KpiTileData(
        key: const ValueKey('lap_inspector_kpi_peak_grade'),
        label: '${s.lapInspectorMaxUphill} / ${s.lapInspectorMaxDownhill}',
        value:
            '${_signedPct(terrain.maxUphillGradePercent)} / ${_signedPct(terrain.maxDownhillGradePercent)}',
        color: LabTheme.textPrimary,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final colWidth = ((constraints.maxWidth - 12.0) / 3.0).clamp(90.0, 260.0);
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final tile in tiles)
              SizedBox(
                width: colWidth,
                child: Container(
                  key: tile.key,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: LabTheme.background,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: LabTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tile.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: LabTheme.textMuted,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tile.value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tile.color,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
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
        return LabTheme.primaryCyan;
    }
  }

  static String _formatPace(double secPerKm) {
    if (secPerKm <= 0.0 || !secPerKm.isFinite) return '—';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final sec = totalSec % 60;
    return '$m:${sec.toString().padLeft(2, '0')} /km';
  }

  static String _signedPct(double pct) {
    final sign = pct >= 0.0 ? '+' : '';
    return '$sign${pct.toStringAsFixed(1)}%';
  }
}

class _KpiTileData {
  final ValueKey<String> key;
  final String label;
  final String value;
  final Color color;

  const _KpiTileData({
    required this.key,
    required this.label,
    required this.value,
    required this.color,
  });
}
