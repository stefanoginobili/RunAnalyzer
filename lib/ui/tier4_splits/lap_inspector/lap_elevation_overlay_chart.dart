import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/models/lap_inspector_data.dart';
import '../../../domain/services/lap_inspector_service.dart';
import '../../../l10n/app_strings.dart';
import '../../../state/app_controller.dart';
import '../../common/responsive.dart';
import '../../theme/lab_theme.dart';

/// Lower section of the On-Demand Lap Inspector displaying the locally framed
/// elevation profile (`12.0 m` minimum span floor), 9-stream Max-2 FIFO overlay chips,
/// live synchronized readout strip, and scroll-safe hover/horizontal-drag scrub canvas.
class LapElevationOverlayChart extends StatelessWidget {
  final AppController controller;
  final LapInspectorData data;
  final ValueNotifier<double?> scrubFraction;

  const LapElevationOverlayChart({
    super.key,
    required this.controller,
    required this.data,
    required this.scrubFraction,
  });

  static const double _kLeftMargin = 46.0;
  static const double _kRightMargin = 50.0;
  static const double _kTopMargin = 14.0;
  static const double _kBottomMargin = 22.0;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(controller.locale);
    final isMobile = Responsive.isMobile(context);
    final plotHeight = isMobile ? 178.0 : 185.0;
    final activeOverlays = controller.activeLapOverlays;
    final isUnifiedPaceGap =
        LapInspectorService.isUnifiedPaceGapPair(activeOverlays);

    return Container(
      key: const ValueKey('lap_inspector_elevation_chart'),
      decoration: BoxDecoration(
        color: LabTheme.cardSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LabTheme.border),
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Title & Max-2 Limit Hint
          Row(
            children: [
              Expanded(
                child: Text(
                  s.lapInspectorProfileTitle,
                  style: const TextStyle(
                    color: LabTheme.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                key: const ValueKey('lap_inspector_overlay_limit_hint'),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: LabTheme.background,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: LabTheme.border),
                ),
                child: Text(
                  s.lapInspectorOverlayLimitHint,
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 10.0,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // 9-Stream Overlay Chip Bar (Max-2 FIFO + Sensor-Availability Guard)
          Wrap(
            spacing: 6,
            runSpacing: 5,
            children: [
              for (final metric in LapOverlayMetric.values)
                _buildOverlayChip(
                  s,
                  metric,
                  activeOverlays,
                  isUnifiedPaceGap: isUnifiedPaceGap,
                ),
            ],
          ),
          if (isUnifiedPaceGap) ...[
            const SizedBox(height: 5),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                key: const ValueKey('lap_inspector_unified_pace_axis_hint'),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF0EA5E9).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: const Color(0xFF38BDF8).withOpacity(0.5),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  s.lapInspectorUnifiedPaceAxisHint,
                  style: const TextStyle(
                    color: Color(0xFF38BDF8),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 6),

          // Live Scrub Readout Strip
          ValueListenableBuilder<double?>(
            valueListenable: scrubFraction,
            builder: (context, u, _) {
              final snap =
                  u != null ? LapInspectorService.resolveScrub(data, u) : null;
              return Container(
                key: const ValueKey('lap_inspector_scrub_readout'),
                alignment: Alignment.centerLeft,
                constraints: BoxConstraints(minHeight: isMobile ? 60.0 : 48.0),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: LabTheme.background,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: snap != null
                        ? LabTheme.primaryCyan.withOpacity(0.45)
                        : LabTheme.border,
                  ),
                ),
                child: snap == null
                    ? Row(
                        children: [
                          const Icon(
                            Icons.touch_app_outlined,
                            size: 14,
                            color: LabTheme.textMuted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              s.lapInspectorScrubHint,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: LabTheme.textMuted,
                                fontSize: 10.5,
                                height: 1.3,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        ],
                      )
                    : _buildActiveReadout(s, snap, activeOverlays),
              );
            },
          ),
          const SizedBox(height: 6),

          // Plot Canvas (Zero Vertical Drag Recognizer -> Sheet Scroll Safe)
          SizedBox(
            height: plotHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalWidth = constraints.maxWidth;
                void updateFromDx(double dx) {
                  final plotWidth =
                      math.max(1.0, totalWidth - _kLeftMargin - _kRightMargin);
                  final u = ((dx - _kLeftMargin) / plotWidth).clamp(0.0, 1.0);
                  scrubFraction.value = u;
                }

                return MouseRegion(
                  onHover: (event) => updateFromDx(event.localPosition.dx),
                  onExit: (_) => scrubFraction.value = null,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) =>
                        updateFromDx(details.localPosition.dx),
                    onHorizontalDragStart: (details) =>
                        updateFromDx(details.localPosition.dx),
                    onHorizontalDragUpdate: (details) =>
                        updateFromDx(details.localPosition.dx),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size(totalWidth, plotHeight),
                        painter: _LapElevationOverlayPainter(
                          data: data,
                          activeOverlays: activeOverlays,
                          scrubFraction: scrubFraction,
                          leftMargin: _kLeftMargin,
                          rightMargin: _kRightMargin,
                          topMargin: _kTopMargin,
                          bottomMargin: _kBottomMargin,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverlayChip(
    AppStrings s,
    LapOverlayMetric metric,
    List<LapOverlayMetric> activeOverlays, {
    required bool isUnifiedPaceGap,
  }) {
    final stats = data.overlayStats[metric];
    final isAvailable = stats?.isAvailable ?? false;
    final activePos = activeOverlays.indexOf(metric);
    final bool isSoleGap = activeOverlays.length == 1 &&
        activeOverlays.first == LapOverlayMetric.gap;
    final isPrimary = isUnifiedPaceGap
        ? metric == LapOverlayMetric.pace
        : activePos == 0;
    final isSecondary = isUnifiedPaceGap
        ? metric == LapOverlayMetric.gap
        : activePos == 1;
    final color = _metricColor(metric, isSoleGap: isSoleGap);
    final label = s.lapInspectorOverlayLabel(metric);

    final Widget chipBody = GestureDetector(
      key: ValueKey('lap_inspector_overlay_chip_${metric.name}'),
      behavior: HitTestBehavior.opaque,
      onTap: isAvailable ? () => controller.toggleLapOverlay(metric) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: (isPrimary || isSecondary)
              ? color.withOpacity(0.16)
              : LabTheme.background,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: (isPrimary || isSecondary)
                ? color.withOpacity(0.85)
                : LabTheme.border,
            width: isPrimary ? 1.3 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isPrimary)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 5),
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              )
            else if (isSecondary)
              Container(
                width: 12,
                height: 2,
                margin: const EdgeInsets.only(right: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(width: 4, height: 2, color: color),
                    Container(width: 4, height: 2, color: color),
                  ],
                ),
              ),
            Text(
              label,
              style: TextStyle(
                color: (isPrimary || isSecondary)
                    ? color
                    : (isAvailable
                        ? LabTheme.textSecondary
                        : LabTheme.textMuted),
                fontSize: 10.5,
                fontWeight: (isPrimary || isSecondary)
                    ? FontWeight.w700
                    : FontWeight.w500,
              ),
            ),
            if (isSecondary && !isUnifiedPaceGap && stats != null) ...[
              const SizedBox(width: 5),
              Container(
                key: ValueKey(
                  'lap_inspector_secondary_range_${metric.name}',
                ),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  _formatRangePill(metric, stats),
                  style: TextStyle(
                    color: color,
                    fontSize: 9.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (!isAvailable) {
      return Tooltip(
        message: metric == LapOverlayMetric.gap
            ? s.lapInspectorOverlayGapNoElev
            : (metric == LapOverlayMetric.hipDrivePercent
                ? s.propulsionNoRdMsg
                : s.lapInspectorSensorUnavailable),
        child: Opacity(opacity: 0.38, child: chipBody),
      );
    }
    return chipBody;
  }

  Widget _buildActiveReadout(
    AppStrings s,
    LapScrubSnapshot snap,
    List<LapOverlayMetric> activeOverlays,
  ) {
    final sample = snap.nearestSample;
    final lapKm = (snap.lapDistanceM / 1000.0).toStringAsFixed(2);
    final rawKm = (snap.rawDistanceM / 1000.0).toStringAsFixed(2);
    final altStr = '${sample.altitudeM.toStringAsFixed(1)} m';
    final gradeSign = sample.gradePercent >= 0 ? '+' : '';
    final gradeStr = '$gradeSign${sample.gradePercent.toStringAsFixed(1)}%';

    return Wrap(
      spacing: 10,
      runSpacing: 4,
      children: [
        _readoutToken(
          s.lapInspectorReadoutLapDist,
          '$lapKm km',
          LabTheme.primaryCyan,
        ),
        _readoutToken(
          '',
          s.chartCrosshairRawCoord(rawKm),
          LabTheme.textSecondary,
        ),
        _readoutToken(
          s.lapInspectorReadoutAlt,
          altStr,
          const Color(0xFF94A3B8),
        ),
        _readoutToken(
          s.lapInspectorReadoutGrade,
          gradeStr,
          const Color(0xFFF59E0B),
        ),
        for (final m in activeOverlays)
          _buildOverlayReadoutToken(
            s,
            m,
            sample,
            isSoleGap: activeOverlays.length == 1 &&
                activeOverlays.first == LapOverlayMetric.gap,
          ),
      ],
    );
  }

  Widget _buildOverlayReadoutToken(
    AppStrings s,
    LapOverlayMetric metric,
    LapProfileSample sample, {
    required bool isSoleGap,
  }) {
    final color = _metricColor(metric, isSoleGap: isSoleGap);
    switch (metric) {
      case LapOverlayMetric.grade:
        final sign = sample.gradePercent >= 0 ? '+' : '';
        return _readoutToken(
          s.lapInspectorOverlayGrade,
          '$sign${sample.gradePercent.toStringAsFixed(1)}%',
          color,
        );
      case LapOverlayMetric.pace:
        final paceStr = _formatPace(sample.smoothed5sPaceSecPerKm);
        return _readoutToken(
          s.lapInspectorOverlayPace,
          paceStr == '—' ? '—' : '$paceStr /km',
          color,
        );
      case LapOverlayMetric.gap:
        final gapStr = _formatPace(sample.smoothed5sGapPaceSecPerKm);
        return _readoutToken(
          s.lapInspectorOverlayGap,
          gapStr == '—' ? '—' : '$gapStr /km',
          color,
        );
      case LapOverlayMetric.heartRate:
        final v = sample.smoothed3sHeartRateBpm;
        return _readoutToken(
          s.lapInspectorReadoutHr,
          v != null ? '${v.round()} bpm' : '—',
          color,
        );
      case LapOverlayMetric.power:
        final v = sample.smoothed5sPowerWatts;
        return _readoutToken(
          s.lapInspectorOverlayPower,
          v != null ? '${v.round()} W' : '—',
          color,
        );
      case LapOverlayMetric.cadence:
        final v = sample.smoothed5sCadenceSpm;
        return _readoutToken(
          s.lapInspectorOverlayCadence,
          v != null ? '${v.round()} spm' : '—',
          color,
        );
      case LapOverlayMetric.gct:
        final v = sample.smoothed5sStanceTimeMs;
        return _readoutToken(
          s.lapInspectorOverlayGct,
          v != null ? '${v.round()} ms' : '—',
          color,
        );
      case LapOverlayMetric.gctBalance:
        final left = sample.smoothed5sStanceTimeBalancePercent;
        final text = left != null
            ? '${left.toStringAsFixed(1)}% / ${(100.0 - left).toStringAsFixed(1)}%'
            : '—';
        return _readoutToken(
          s.lapInspectorReadoutGctBalance,
          text,
          color,
        );
      case LapOverlayMetric.kLeg:
        final v = sample.smoothed5sLegStiffnessKNm;
        return _readoutToken(
          'k_leg',
          v != null ? '${v.toStringAsFixed(2)} kN/m' : '—',
          color,
        );
      case LapOverlayMetric.hipDrivePercent:
        final v = sample.smoothed30sHipDrivePercent;
        return _readoutToken(
          '',
          s.propulsionScrubReadout(v),
          color,
        );
    }
  }

  Widget _readoutToken(String label, String value, Color color) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 10.5, fontFamily: 'Roboto'),
        children: [
          if (label.isNotEmpty)
            TextSpan(
              text: '$label ',
              style: const TextStyle(
                color: LabTheme.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  static Color _metricColor(
    LapOverlayMetric metric, {
    bool isSoleGap = false,
  }) {
    switch (metric) {
      case LapOverlayMetric.grade:
        return const Color(0xFFF59E0B);
      case LapOverlayMetric.pace:
        return const Color(0xFF0EA5E9);
      case LapOverlayMetric.gap:
        return isSoleGap ? const Color(0xFF22D3EE) : const Color(0xFF38BDF8);
      case LapOverlayMetric.heartRate:
        return const Color(0xFFEF4444);
      case LapOverlayMetric.power:
        return const Color(0xFFA855F7);
      case LapOverlayMetric.cadence:
        return const Color(0xFF10B981);
      case LapOverlayMetric.gct:
        return const Color(0xFFEC4899);
      case LapOverlayMetric.gctBalance:
        return const Color(0xFF818CF8);
      case LapOverlayMetric.kLeg:
        return const Color(0xFF14B8A6);
      case LapOverlayMetric.hipDrivePercent:
        return const Color(0xFF2DD4BF);
    }
  }

  static String _formatRangePill(
    LapOverlayMetric metric,
    LapOverlayStreamStats stats,
  ) {
    switch (metric) {
      case LapOverlayMetric.grade:
        return '${stats.dataMin.toStringAsFixed(1)}..${stats.dataMax.toStringAsFixed(1)}%';
      case LapOverlayMetric.pace:
      case LapOverlayMetric.gap:
        return '${_formatPace(stats.dataMin)}–${_formatPace(stats.dataMax)}';
      case LapOverlayMetric.heartRate:
        return '${stats.dataMin.round()}–${stats.dataMax.round()} bpm';
      case LapOverlayMetric.power:
        return '${stats.dataMin.round()}–${stats.dataMax.round()} W';
      case LapOverlayMetric.cadence:
        return '${stats.dataMin.round()}–${stats.dataMax.round()} spm';
      case LapOverlayMetric.gct:
        return '${stats.dataMin.round()}–${stats.dataMax.round()} ms';
      case LapOverlayMetric.gctBalance:
        return '${stats.dataMin.toStringAsFixed(1)}–${stats.dataMax.toStringAsFixed(1)}%';
      case LapOverlayMetric.kLeg:
        return '${stats.dataMin.toStringAsFixed(1)}–${stats.dataMax.toStringAsFixed(1)}';
      case LapOverlayMetric.hipDrivePercent:
        return '${stats.dataMin.round()}–${stats.dataMax.round()}%';
    }
  }

  static String _formatPace(double? secPerKm) {
    if (secPerKm == null || secPerKm <= 0.0 || !secPerKm.isFinite) return '—';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final sec = totalSec % 60;
    return '$m:${sec.toString().padLeft(2, '0')}';
  }
}

class _LapElevationOverlayPainter extends CustomPainter {
  final LapInspectorData data;
  final List<LapOverlayMetric> activeOverlays;
  final ValueListenable<double?> scrubFraction;
  final double leftMargin;
  final double rightMargin;
  final double topMargin;
  final double bottomMargin;

  _LapElevationOverlayPainter({
    required this.data,
    required this.activeOverlays,
    required this.scrubFraction,
    required this.leftMargin,
    required this.rightMargin,
    required this.topMargin,
    required this.bottomMargin,
  }) : super(repaint: scrubFraction);

  @override
  void paint(Canvas canvas, Size size) {
    final plotLeft = leftMargin;
    final plotRight = math.max(plotLeft + 10.0, size.width - rightMargin);
    final plotTop = topMargin;
    final plotBottom = math.max(plotTop + 10.0, size.height - bottomMargin);
    final plotW = plotRight - plotLeft;
    final plotH = plotBottom - plotTop;
    final plotRect = Rect.fromLTRB(plotLeft, plotTop, plotRight, plotBottom);

    // Subtle plot background & gridlines
    canvas.drawRect(
      plotRect,
      Paint()..color = const Color(0xFF0B0F19).withOpacity(0.55),
    );
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.6)
      ..strokeWidth = 0.8;
    for (int g = 0; g <= 2; g++) {
      final y = plotTop + (plotH * g / 2.0);
      canvas.drawLine(Offset(plotLeft, y), Offset(plotRight, y), gridPaint);
    }

    final samples = data.profileSamples;
    final totalDist = math.max(1.0, data.terrain.distanceM);
    final zMin = data.terrain.elevationAxisMinM;
    final zMax = data.terrain.elevationAxisMaxM;
    final zSpan = math.max(0.1, zMax - zMin);

    double xForDist(double localDistM) =>
        plotLeft + ((localDistM / totalDist).clamp(0.0, 1.0) * plotW);
    double yForAlt(double altM) =>
        plotBottom - (((altM - zMin) / zSpan).clamp(0.0, 1.0) * plotH);

    // Left Y-Axis Elevation Labels
    _drawAxisLabel(
      canvas,
      '${zMax.toStringAsFixed(0)} m',
      Offset(plotLeft - 5, plotTop),
      alignRight: true,
      color: const Color(0xFF94A3B8),
    );
    _drawAxisLabel(
      canvas,
      '${((zMin + zMax) * 0.5).toStringAsFixed(0)} m',
      Offset(plotLeft - 5, plotTop + plotH * 0.5 - 5),
      alignRight: true,
      color: const Color(0xFF64748B),
    );
    _drawAxisLabel(
      canvas,
      '${zMin.toStringAsFixed(0)} m',
      Offset(plotLeft - 5, plotBottom - 10),
      alignRight: true,
      color: const Color(0xFF94A3B8),
    );

    // X-Axis Local Distance Ticks
    final endLabel = totalDist >= 1000.0
        ? '${(totalDist / 1000.0).toStringAsFixed(2)} km'
        : '${totalDist.round()} m';
    final midLabel = totalDist >= 1000.0
        ? '${(totalDist / 2000.0).toStringAsFixed(2)} km'
        : '${(totalDist * 0.5).round()} m';
    _drawAxisLabel(
      canvas,
      '0 m',
      Offset(plotLeft, plotBottom + 5),
      color: LabTheme.textMuted,
    );
    _drawAxisLabel(
      canvas,
      midLabel,
      Offset(plotLeft + plotW * 0.5 - 16, plotBottom + 5),
      color: LabTheme.textMuted,
    );
    _drawAxisLabel(
      canvas,
      endLabel,
      Offset(plotRight - 42, plotBottom + 5),
      color: LabTheme.textMuted,
    );

    if (samples.isEmpty) return;

    // 1. Shaded Elevation Area Polygon & Ridge Stroke
    final ridgePath = Path();
    final areaPath = Path();
    for (int i = 0; i < samples.length; i++) {
      final pt = Offset(
        xForDist(samples[i].lapDistanceM),
        yForAlt(samples[i].altitudeM),
      );
      if (i == 0) {
        ridgePath.moveTo(pt.dx, pt.dy);
        areaPath.moveTo(pt.dx, plotBottom);
        areaPath.lineTo(pt.dx, pt.dy);
      } else {
        ridgePath.lineTo(pt.dx, pt.dy);
        areaPath.lineTo(pt.dx, pt.dy);
      }
      if (i == samples.length - 1) {
        areaPath.lineTo(pt.dx, plotBottom);
        areaPath.close();
      }
    }
    canvas.drawPath(
      areaPath,
      Paint()..color = const Color(0xFF64748B).withOpacity(0.24),
    );
    canvas.drawPath(
      ridgePath,
      Paint()
        ..color = const Color(0xFF94A3B8)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );

    // 2 & 3. Active Overlays (Unified Pace+GAP or Standard Primary+Secondary)
    final bool isUnifiedPaceGap =
        LapInspectorService.isUnifiedPaceGapPair(activeOverlays);
    final LapOverlayStreamStats? unifiedStats = isUnifiedPaceGap
        ? LapInspectorService.computeUnifiedPaceGapStats(data.overlayStats)
        : null;
    final bool isSoleGap = activeOverlays.length == 1 &&
        activeOverlays.first == LapOverlayMetric.gap;

    if (isUnifiedPaceGap && unifiedStats != null) {
      const paceColor = Color(0xFF0EA5E9);
      const gapColor = Color(0xFF38BDF8);

      _paintOverlayStream(
        canvas: canvas,
        samples: samples,
        metric: LapOverlayMetric.pace,
        stats: unifiedStats,
        xForDist: xForDist,
        plotTop: plotTop,
        plotH: plotH,
        color: paceColor,
        strokeWidth: 2.0,
        dashed: false,
      );
      _paintOverlayStream(
        canvas: canvas,
        samples: samples,
        metric: LapOverlayMetric.gap,
        stats: unifiedStats,
        xForDist: xForDist,
        plotTop: plotTop,
        plotH: plotH,
        color: gapColor,
        strokeWidth: 2.0,
        dashed: true,
      );

      // Single Unified Inverted Right Y-Axis (min/km)
      _drawAxisLabel(
        canvas,
        _formatAxisTick(LapOverlayMetric.pace, unifiedStats.axisMin),
        Offset(plotRight + 4, plotTop),
        color: gapColor,
      );
      _drawAxisLabel(
        canvas,
        _formatAxisTick(LapOverlayMetric.pace, unifiedStats.axisMax),
        Offset(plotRight + 4, plotBottom - 10),
        color: paceColor,
      );
    } else {
      // 2. Primary Overlay (Index 0 — Solid + Right Y-Axis)
      if (activeOverlays.isNotEmpty) {
        final primary = activeOverlays[0];
        final stats = data.overlayStats[primary];
        if (stats != null && stats.isAvailable) {
          final primaryColor = LapElevationOverlayChart._metricColor(
            primary,
            isSoleGap: isSoleGap,
          );
          if (primary == LapOverlayMetric.grade ||
              primary == LapOverlayMetric.gctBalance ||
              primary == LapOverlayMetric.hipDrivePercent) {
            final refVal = primary == LapOverlayMetric.grade ? 0.0 : 50.0;
            final refY = _yForOverlayValue(refVal, stats, plotTop, plotH);
            if (refY >= plotTop && refY <= plotBottom) {
              _drawHorizontalDashedLine(
                canvas,
                plotLeft,
                plotRight,
                refY,
                Paint()
                  ..color = primaryColor.withOpacity(0.45)
                  ..strokeWidth = 1.0,
              );
            }
          }

          _paintOverlayStream(
            canvas: canvas,
            samples: samples,
            metric: primary,
            stats: stats,
            xForDist: xForDist,
            plotTop: plotTop,
            plotH: plotH,
            color: primaryColor,
            strokeWidth: 2.0,
            dashed: false,
          );

          // Right Y-Axis Labels
          final topVal = stats.isInvertedAxis ? stats.axisMin : stats.axisMax;
          final botVal = stats.isInvertedAxis ? stats.axisMax : stats.axisMin;
          _drawAxisLabel(
            canvas,
            _formatAxisTick(primary, topVal),
            Offset(plotRight + 4, plotTop),
            color: primaryColor,
          );
          _drawAxisLabel(
            canvas,
            _formatAxisTick(primary, botVal),
            Offset(plotRight + 4, plotBottom - 10),
            color: primaryColor,
          );
        }
      }

      // 3. Secondary Overlay (Index 1 — Dashed on Independent Scale)
      if (activeOverlays.length >= 2) {
        final secondary = activeOverlays[1];
        final stats = data.overlayStats[secondary];
        if (stats != null && stats.isAvailable) {
          final secColor = LapElevationOverlayChart._metricColor(secondary);
          _paintOverlayStream(
            canvas: canvas,
            samples: samples,
            metric: secondary,
            stats: stats,
            xForDist: xForDist,
            plotTop: plotTop,
            plotH: plotH,
            color: secColor,
            strokeWidth: 1.8,
            dashed: true,
          );
        }
      }
    }

    // 4. Synchronized Scrub Crosshair & Sample Markers
    final u = scrubFraction.value;
    if (u != null) {
      final snap = LapInspectorService.resolveScrub(data, u);
      if (snap != null) {
        final cx = xForDist(snap.lapDistanceM);
        canvas.drawLine(
          Offset(cx, plotTop),
          Offset(cx, plotBottom),
          Paint()
            ..color = LabTheme.textPrimary.withOpacity(0.75)
            ..strokeWidth = 1.2,
        );
        final elevY = yForAlt(snap.nearestSample.altitudeM);
        canvas.drawCircle(
          Offset(cx, elevY),
          3.5,
          Paint()..color = const Color(0xFF94A3B8),
        );
        for (final m in activeOverlays) {
          final st = (isUnifiedPaceGap &&
                  unifiedStats != null &&
                  (m == LapOverlayMetric.pace || m == LapOverlayMetric.gap))
              ? unifiedStats
              : data.overlayStats[m];
          final v = snap.nearestSample.valueForMetric(m);
          if (st != null && st.isAvailable && v != null) {
            final vy = _yForOverlayValue(v, st, plotTop, plotH);
            canvas.drawCircle(
              Offset(cx, vy),
              4.0,
              Paint()
                ..color = LapElevationOverlayChart._metricColor(
                  m,
                  isSoleGap: isSoleGap,
                ),
            );
            canvas.drawCircle(
              Offset(cx, vy),
              2.0,
              Paint()..color = Colors.white,
            );
          }
        }
      }
    }
  }

  void _paintOverlayStream({
    required Canvas canvas,
    required List<LapProfileSample> samples,
    required LapOverlayMetric metric,
    required LapOverlayStreamStats stats,
    required double Function(double) xForDist,
    required double plotTop,
    required double plotH,
    required Color color,
    required double strokeWidth,
    required bool dashed,
  }) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    _drawNullableSeries(
      canvas: canvas,
      samples: samples,
      valueGetter: (s) => s.valueForMetric(metric),
      stats: stats,
      xForDist: xForDist,
      plotTop: plotTop,
      plotH: plotH,
      paint: paint,
      dashed: dashed,
    );
  }

  void _drawNullableSeries({
    required Canvas canvas,
    required List<LapProfileSample> samples,
    required double? Function(LapProfileSample) valueGetter,
    required LapOverlayStreamStats stats,
    required double Function(double) xForDist,
    required double plotTop,
    required double plotH,
    required Paint paint,
    required bool dashed,
  }) {
    final segments = <List<Offset>>[];
    List<Offset>? current;
    for (final s in samples) {
      final v = valueGetter(s);
      if (v == null || !v.isFinite) {
        if (current != null && current.length >= 2) {
          segments.add(current);
        }
        current = null;
      } else {
        final pt = Offset(
          xForDist(s.lapDistanceM),
          _yForOverlayValue(v, stats, plotTop, plotH),
        );
        current ??= <Offset>[];
        current.add(pt);
      }
    }
    if (current != null && current.length >= 2) {
      segments.add(current);
    }

    for (final pts in segments) {
      if (!dashed) {
        final path = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (int i = 1; i < pts.length; i++) {
          path.lineTo(pts[i].dx, pts[i].dy);
        }
        canvas.drawPath(path, paint);
      } else {
        _drawDashedOffsets(canvas, pts, paint, 5.0, 3.0);
      }
    }
  }

  static double _yForOverlayValue(
    double value,
    LapOverlayStreamStats stats,
    double plotTop,
    double plotH,
  ) {
    final span = math.max(1e-6, stats.axisMax - stats.axisMin);
    final norm = ((value - stats.axisMin) / span).clamp(0.0, 1.0);
    if (stats.isInvertedAxis) {
      return plotTop + norm * plotH;
    }
    return plotTop + plotH - (norm * plotH);
  }

  static void _drawDashedOffsets(
    Canvas canvas,
    List<Offset> pts,
    Paint paint,
    double dashPx,
    double gapPx,
  ) {
    double carry = 0.0;
    bool drawDash = true;
    for (int i = 1; i < pts.length; i++) {
      final a = pts[i - 1];
      final b = pts[i];
      final delta = b - a;
      final segLen = delta.distance;
      if (segLen <= 0.1) continue;
      final dir = delta / segLen;
      double walked = 0.0;
      while (walked < segLen) {
        final target = (drawDash ? dashPx : gapPx) - carry;
        final step = math.min(target, segLen - walked);
        if (drawDash) {
          canvas.drawLine(a + dir * walked, a + dir * (walked + step), paint);
        }
        walked += step;
        carry += step;
        final limit = drawDash ? dashPx : gapPx;
        if (carry >= limit - 1e-6) {
          carry = 0.0;
          drawDash = !drawDash;
        }
      }
    }
  }

  static void _drawHorizontalDashedLine(
    Canvas canvas,
    double left,
    double right,
    double y,
    Paint paint,
  ) {
    double x = left;
    while (x < right) {
      final end = math.min(right, x + 5.0);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
      x += 8.0;
    }
  }

  static void _drawAxisLabel(
    Canvas canvas,
    String text,
    Offset pos, {
    required Color color,
    bool alignRight = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 9.0,
          fontWeight: FontWeight.w600,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final drawPos = alignRight ? Offset(pos.dx - tp.width, pos.dy) : pos;
    tp.paint(canvas, drawPos);
  }

  static String _formatAxisTick(LapOverlayMetric metric, double value) {
    switch (metric) {
      case LapOverlayMetric.grade:
        final sign = value > 0.05 ? '+' : '';
        return '$sign${value.toStringAsFixed(1)}%';
      case LapOverlayMetric.pace:
      case LapOverlayMetric.gap:
        return LapElevationOverlayChart._formatPace(value);
      case LapOverlayMetric.heartRate:
        return '${value.round()}';
      case LapOverlayMetric.power:
        return '${value.round()}W';
      case LapOverlayMetric.cadence:
        return '${value.round()}';
      case LapOverlayMetric.gct:
        return '${value.round()}ms';
      case LapOverlayMetric.gctBalance:
        return '${value.toStringAsFixed(1)}%';
      case LapOverlayMetric.kLeg:
        return value.toStringAsFixed(1);
      case LapOverlayMetric.hipDrivePercent:
        return '${value.round()}%';
    }
  }

  @override
  bool shouldRepaint(_LapElevationOverlayPainter oldDelegate) {
    return data != oldDelegate.data ||
        !listEquals(activeOverlays, oldDelegate.activeOverlays) ||
        scrubFraction != oldDelegate.scrubFraction;
  }
}
