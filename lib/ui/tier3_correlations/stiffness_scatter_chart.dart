import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/section_card.dart';
import '../common/telemetry_unavailable_card.dart';
import '../theme/lab_theme.dart';

class StiffnessScatterChart extends StatefulWidget {
  final AnalyzedActivity activity;
  final AppLocale locale;

  const StiffnessScatterChart({
    super.key,
    required this.activity,
    this.locale = AppLocale.en,
  });

  @override
  State<StiffnessScatterChart> createState() => _StiffnessScatterChartState();
}

class _StiffnessScatterChartState extends State<StiffnessScatterChart> {
  int _mode = 0; // 0: GCT vs Leg Stiffness, 1: Cadence vs GCT, 2: Pace vs Vertical Ratio

  @override
  Widget build(BuildContext context) {
    final act = widget.activity;
    final s = AppStrings.of(widget.locale);
    final isIt = s.isIt;
    final guide = const ChartReadingGuideBuilder().buildGuide(
      chartId: 'chart2_stiffness',
      profile: act.profile,
      runType: act.sessionRunType,
      locale: widget.locale,
      isHillyCourse: act.isHillyCourse,
    );

    if (!act.detectedHardware.hasRunningDynamics) {
      return SectionCard(
        title: s.chart2Title,
        subtitle: s.chart2Subtitle,
        tierBadge: 'TIER 3 • CHART 2',
        readingGuide: guide,
        locale: widget.locale,
        child: TelemetryUnavailableCard(
          chartId: 'chart2_stiffness',
          locale: widget.locale,
          missingStreams: const ['GCT', 'k_leg', 'Vert. Ratio'],
        ),
      );
    }

    return SectionCard(
      title: s.chart2Title,
      subtitle: s.chart2Subtitle,
      tierBadge: 'TIER 3 • CHART 2',
      readingGuide: guide,
      locale: widget.locale,
      trailing: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          _modeButton(0, isIt ? 'TCS vs Rigidezza' : 'GCT vs Stiffness'),
          _modeButton(1, isIt ? 'Cadenza vs TCS' : 'Cadence vs GCT'),
          _modeButton(2, isIt ? 'Passo vs VR' : 'Pace vs VR'),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (act.hasInsufficientBfdiData ||
              act.t1GctMs == null ||
              act.t3GctMs == null) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                key: const ValueKey('chart2_insufficient_distance_badge'),
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: LabTheme.monitorAmberBg.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: LabTheme.monitorAmber.withOpacity(0.55),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 12,
                      color: LabTheme.monitorAmber,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      s.bfdiInsufficientDistanceBadge,
                      style: const TextStyle(
                        color: LabTheme.monitorAmber,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          SizedBox(
            height: 260,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return RepaintBoundary(
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, 260),
                    painter: _ScatterPainter(activity: act, mode: _mode),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 6,
            children: [
              _legendDot(LabTheme.optimalGreen, isIt ? 'Centroide Inizio T1 (Fresco)' : 'Early Run T1 Centroid (Fresh)'),
              _legendDot(LabTheme.actionRed, isIt ? 'Centroide Fine T3 (Affaticato)' : 'Late Run T3 Centroid (Fatigued)'),
              _legendDot(LabTheme.primaryCyan, isIt ? '-> Vettore Deriva da Fatica' : '-> Fatigue Drift Vector'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _modeButton(int mode, String label) {
    final isSel = _mode == mode;
    return OutlinedButton(
      onPressed: () => setState(() => _mode = mode),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        backgroundColor: isSel ? LabTheme.primaryCyan.withOpacity(0.15) : Colors.transparent,
        side: BorderSide(color: isSel ? LabTheme.primaryCyan : LabTheme.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isSel ? LabTheme.primaryCyan : LabTheme.textSecondary,
          fontSize: 11,
          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(color: LabTheme.textSecondary, fontSize: 11),
          ),
        ),
      ],
    );
  }
}

class _ScatterPainter extends CustomPainter {
  final AnalyzedActivity activity;
  final int mode;

  _ScatterPainter({required this.activity, required this.mode});

  @override
  void paint(Canvas canvas, Size size) {
    final active = activity.activeSamples;
    if (active.isEmpty) return;

    final w = size.width;
    final h = size.height;

    // Background Grid
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.3)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 4; i++) {
      final y = (h / 5) * i;
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }
    for (int i = 1; i <= 6; i++) {
      final x = (w / 7) * i;
      canvas.drawLine(Offset(x, 0), Offset(x, h), gridPaint);
    }

    // Determine X and Y streams based on mode
    List<double?> xList;
    List<double?> yList;
    bool invertX = false;

    if (mode == 0) {
      // GCT (inverted) vs Leg Stiffness
      xList = active.map((s) => s.stanceTimeMs).toList();
      yList = active.map((s) => s.legStiffnessKNm).toList();
      invertX = true;
    } else if (mode == 1) {
      // Cadence vs GCT
      xList = active.map((s) => s.cadenceSpm).toList();
      yList = active.map((s) => s.stanceTimeMs).toList();
      invertX = false;
    } else {
      // Pace vs Vertical Ratio
      xList = active.map((s) => s.paceSecPerKm).toList();
      yList = active.map((s) => s.verticalRatioPercent).toList();
      invertX = false;
    }

    final validPairs = <math.Point<double>>[];
    for (int i = 0; i < active.length; i++) {
      final x = xList[i];
      final y = yList[i];
      if (x != null && y != null && x > 0 && y > 0) {
        validPairs.add(math.Point(x, y));
      }
    }
    if (validPairs.isEmpty) return;

    final xVals = validPairs.map((p) => p.x);
    final yVals = validPairs.map((p) => p.y);
    final minX = xVals.reduce(math.min);
    final maxX = xVals.reduce(math.max);
    final minY = yVals.reduce(math.min);
    final maxY = yVals.reduce(math.max);

    final rangeX = math.max(1.0, maxX - minX);
    final rangeY = math.max(1.0, maxY - minY);

    final dotPaint = Paint()..style = PaintingStyle.fill;

    // Draw active sample dots (downsampled if very large)
    final step = math.max(1, validPairs.length ~/ 600);
    for (int i = 0; i < validPairs.length; i += step) {
      final p = validPairs[i];
      double normX = (p.x - minX) / rangeX;
      if (invertX) normX = 1.0 - normX;
      final normY = (p.y - minY) / rangeY;

      final px = 30 + normX * (w - 60);
      final py = (h - 25) - normY * (h - 50);

      // Color by speed
      final speed = active[i].speedMs;
      dotPaint.color = _speedColor(speed).withOpacity(0.5);
      canvas.drawCircle(Offset(px, py), 2.2, dotPaint);
    }

    // Draw T1 and T3 Centroids + Fatigue Vector if in mode 0
    if (mode == 0 && activity.t1GctMs != null && activity.t3GctMs != null &&
        activity.t1LegStiffnessKNm != null && activity.t3LegStiffnessKNm != null) {
      final t1X = activity.t1GctMs!;
      final t1Y = activity.t1LegStiffnessKNm!;
      final t3X = activity.t3GctMs!;
      final t3Y = activity.t3LegStiffnessKNm!;

      double nT1X = (t1X - minX) / rangeX;
      if (invertX) nT1X = 1.0 - nT1X;
      final nT1Y = (t1Y - minY) / rangeY;
      final p1 = Offset(30 + nT1X * (w - 60), (h - 25) - nT1Y * (h - 50));

      double nT3X = (t3X - minX) / rangeX;
      if (invertX) nT3X = 1.0 - nT3X;
      final nT3Y = (t3Y - minY) / rangeY;
      final p2 = Offset(30 + nT3X * (w - 60), (h - 25) - nT3Y * (h - 50));

      // Fatigue Vector Arrow (Cyan)
      final arrowPaint = Paint()
        ..color = LabTheme.primaryCyan
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      canvas.drawLine(p1, p2, arrowPaint);

      // Centroid T1 circle (Green)
      canvas.drawCircle(p1, 7, Paint()..color = LabTheme.optimalGreen);
      canvas.drawCircle(p1, 7, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.5);

      // Centroid T3 circle (Red)
      canvas.drawCircle(p2, 7, Paint()..color = LabTheme.actionRed);
      canvas.drawCircle(p2, 7, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.5);
    }
  }

  Color _speedColor(double v) {
    if (v >= 3.8) return LabTheme.primaryCyan;
    if (v >= 3.2) return LabTheme.accentIndigo;
    return LabTheme.textMuted;
  }

  @override
  bool shouldRepaint(covariant _ScatterPainter oldDelegate) {
    return oldDelegate.mode != mode || oldDelegate.activity != activity;
  }
}
