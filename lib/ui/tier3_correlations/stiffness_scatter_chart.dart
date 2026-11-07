import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../common/section_card.dart';
import '../theme/lab_theme.dart';

class StiffnessScatterChart extends StatefulWidget {
  final AnalyzedActivity activity;

  const StiffnessScatterChart({super.key, required this.activity});

  @override
  State<StiffnessScatterChart> createState() => _StiffnessScatterChartState();
}

class _StiffnessScatterChartState extends State<StiffnessScatterChart> {
  int _mode = 0; // 0: GCT vs Leg Stiffness, 1: Cadence vs GCT, 2: Pace vs Vertical Ratio, 3: Grade vs Stiffness

  @override
  Widget build(BuildContext context) {
    final act = widget.activity;

    return SectionCard(
      title: 'Tier 3 — Chart 2: Spring-Mass Quadrant & Fatigue Vector',
      subtitle: 'Inverted GCT X-axis vs Leg Stiffness with Early (T1) vs Late (T3) Centroids & Fatigue Vector',
      trailing: Wrap(
        spacing: 6,
        children: [
          _modeButton(0, 'GCT vs Stiffness'),
          _modeButton(1, 'Cadence vs GCT'),
          _modeButton(2, 'Pace vs VR'),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendDot(LabTheme.optimalGreen, 'Early Run T1 Centroid (Fresh)'),
              const SizedBox(width: 16),
              _legendDot(LabTheme.actionRed, 'Late Run T3 Centroid (Fatigued)'),
              const SizedBox(width: 16),
              _legendDot(LabTheme.primaryCyan, '-> Fatigue Drift Vector'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _modeButton(int modeIdx, String label) {
    final isSelected = _mode == modeIdx;
    return InkWell(
      onTap: () => setState(() => _mode = modeIdx),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? LabTheme.primaryCyan.withOpacity(0.2) : LabTheme.cardSurfaceLight,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: isSelected ? LabTheme.primaryCyan : LabTheme.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            color: isSelected ? LabTheme.primaryCyan : LabTheme.textSecondary,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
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
        Text(text, style: const TextStyle(color: LabTheme.textSecondary, fontSize: 11)),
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

    // Draw background grid
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.3)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 4; i++) {
      canvas.drawLine(Offset(0, (h / 5) * i), Offset(w, (h / 5) * i), gridPaint);
      canvas.drawLine(Offset((w / 5) * i, 0), Offset((w / 5) * i, h), gridPaint);
    }

    // Coordinates mapping
    final xVals = <double>[];
    final yVals = <double>[];

    for (final s in active) {
      if (mode == 0) {
        if (s.stanceTimeMs != null && s.legStiffnessKNm != null) {
          xVals.add(s.stanceTimeMs!);
          yVals.add(s.legStiffnessKNm!);
        }
      } else if (mode == 1) {
        if (s.cadenceSpm != null && s.stanceTimeMs != null) {
          xVals.add(s.cadenceSpm!);
          yVals.add(s.stanceTimeMs!);
        }
      } else {
        if (s.paceSecPerKm > 0 && s.verticalRatioPercent != null) {
          xVals.add(s.paceSecPerKm);
          yVals.add(s.verticalRatioPercent!);
        }
      }
    }

    if (xVals.isEmpty || yVals.isEmpty) return;

    final minX = xVals.reduce(math.min);
    final maxX = xVals.reduce(math.max);
    final minY = yVals.reduce(math.min);
    final maxY = yVals.reduce(math.max);

    final xRange = math.max(0.1, maxX - minX);
    final yRange = math.max(0.1, maxY - minY);

    final dotPaint = Paint()..color = LabTheme.primaryCyan.withOpacity(0.35);

    // Plot scatter points
    for (int i = 0; i < xVals.length; i++) {
      double normX;
      if (mode == 0) {
        // Invert GCT X-axis: shorter contact is to the right
        normX = 1.0 - ((xVals[i] - minX) / xRange);
      } else {
        normX = (xVals[i] - minX) / xRange;
      }
      final normY = (yVals[i] - minY) / yRange;

      final px = 20 + normX * (w - 40);
      final py = h - 20 - normY * (h - 40);

      canvas.drawCircle(Offset(px, py), 2.5, dotPaint);
    }

    // T1 and T3 Centroids + Fatigue Vector Arrow (Mode 0)
    if (mode == 0 &&
        activity.t1GctMs != null &&
        activity.t1LegStiffnessKNm != null &&
        activity.t3GctMs != null &&
        activity.t3LegStiffnessKNm != null) {
      final t1NormX = 1.0 - ((activity.t1GctMs! - minX) / xRange).clamp(0.0, 1.0);
      final t1NormY = ((activity.t1LegStiffnessKNm! - minY) / yRange).clamp(0.0, 1.0);
      final p1 = Offset(20 + t1NormX * (w - 40), h - 20 - t1NormY * (h - 40));

      final t3NormX = 1.0 - ((activity.t3GctMs! - minX) / xRange).clamp(0.0, 1.0);
      final t3NormY = ((activity.t3LegStiffnessKNm! - minY) / yRange).clamp(0.0, 1.0);
      final p2 = Offset(20 + t3NormX * (w - 40), h - 20 - t3NormY * (h - 40));

      // Draw Fatigue Vector Arrow from T1 to T3
      final arrowPaint = Paint()
        ..color = LabTheme.primaryCyan
        ..strokeWidth = 3.0
        ..style = PaintingStyle.stroke;
      canvas.drawLine(p1, p2, arrowPaint);

      // Arrow head
      final angle = math.atan2(p2.dy - p1.dy, p2.dx - p1.dx);
      final arrowHead1 = Offset(p2.dx - 10 * math.cos(angle - 0.5), p2.dy - 10 * math.sin(angle - 0.5));
      final arrowHead2 = Offset(p2.dx - 10 * math.cos(angle + 0.5), p2.dy - 10 * math.sin(angle + 0.5));
      canvas.drawLine(p2, arrowHead1, arrowPaint);
      canvas.drawLine(p2, arrowHead2, arrowPaint);

      // Centroid T1 circle (Green)
      canvas.drawCircle(p1, 7, Paint()..color = LabTheme.optimalGreen);
      canvas.drawCircle(p1, 7, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.5);

      // Centroid T3 circle (Red)
      canvas.drawCircle(p2, 7, Paint()..color = LabTheme.actionRed);
      canvas.drawCircle(p2, 7, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.5);
    }
  }

  @override
  bool shouldRepaint(covariant _ScatterPainter oldDelegate) {
    return oldDelegate.mode != mode || oldDelegate.activity != activity;
  }
}
