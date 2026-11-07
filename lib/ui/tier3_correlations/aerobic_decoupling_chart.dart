import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/sample_point.dart';
import '../common/section_card.dart';
import '../theme/lab_theme.dart';

class AerobicDecouplingChart extends StatelessWidget {
  final AnalyzedActivity activity;

  const AerobicDecouplingChart({super.key, required this.activity});

  @override
  Widget build(BuildContext context) {
    final steady = activity.steadyCardioSamples;
    final paHr = activity.aerobicDecouplingPaHrPercent ?? 0.0;
    final ef1 = activity.efGapHalf1 ?? 0.0;
    final ef2 = activity.efGapHalf2 ?? 0.0;

    return SectionCard(
      title: 'Tier 3 — Chart 5: Aerobic Decoupling & Efficiency Factor (EF)',
      subtitle: 'Post-warmup EF_GAP (m/beat) with Half 1 vs Half 2 mean lines and linear cardiac drift regression',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Pa:Hr Decoupling: ${paHr.toStringAsFixed(1)}%',
            style: TextStyle(
              color: paHr < 3.5 ? LabTheme.optimalGreen : (paHr <= 5.5 ? LabTheme.monitorAmber : LabTheme.actionRed),
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '(${ef1.toStringAsFixed(2)} -> ${ef2.toStringAsFixed(2)} m/beat)',
            style: const TextStyle(color: LabTheme.textMuted, fontSize: 11),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 220,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return RepaintBoundary(
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, 220),
                    painter: _DecouplingPainter(steadySamples: steady, ef1: ef1, ef2: ef2),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendLine(LabTheme.primaryCyan, 'Rolling EF_GAP (m/beat)'),
              const SizedBox(width: 16),
              _legendLine(LabTheme.optimalGreen, 'Half 1 (H1) Mean'),
              const SizedBox(width: 16),
              _legendLine(LabTheme.actionRed, 'Half 2 (H2) Mean'),
              const SizedBox(width: 16),
              _legendDashed(Colors.white, 'Linear Drift Trendline'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendLine(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 14, height: 2, color: color),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(color: LabTheme.textSecondary, fontSize: 11)),
      ],
    );
  }

  Widget _legendDashed(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 14, height: 2, color: color.withOpacity(0.6)),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(color: LabTheme.textSecondary, fontSize: 11)),
      ],
    );
  }
}

class _DecouplingPainter extends CustomPainter {
  final List<SamplePoint> steadySamples;
  final double ef1;
  final double ef2;

  _DecouplingPainter({required this.steadySamples, required this.ef1, required this.ef2});

  @override
  void paint(Canvas canvas, Size size) {
    if (steadySamples.length < 30) return;

    final w = size.width;
    final h = size.height;
    final n = steadySamples.length;

    final efVals = steadySamples.map((s) => s.smoothedEfGap ?? s.efficiencyFactorGap).whereType<double>().toList();
    if (efVals.isEmpty) return;

    final minEf = math.min(efVals.reduce(math.min), math.min(ef1, ef2)) * 0.95;
    final maxEf = math.max(efVals.reduce(math.max), math.max(ef1, ef2)) * 1.05;
    final efRange = math.max(0.1, maxEf - minEf);

    // Halfway vertical divider (H1 vs H2)
    final midX = w / 2;
    final divPaint = Paint()
      ..color = LabTheme.border
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(midX, 0), Offset(midX, h), divPaint);

    // Shaded H1 and H2 horizontal mean reference lines
    if (ef1 > 0) {
      final y1 = (h - 20) * (1.0 - ((ef1 - minEf) / efRange)) + 10;
      final p1 = Paint()..color = LabTheme.optimalGreen.withOpacity(0.7)..strokeWidth = 1.8;
      canvas.drawLine(Offset(0, y1), Offset(midX, y1), p1);
    }
    if (ef2 > 0) {
      final y2 = (h - 20) * (1.0 - ((ef2 - minEf) / efRange)) + 10;
      final p2 = Paint()..color = LabTheme.actionRed.withOpacity(0.7)..strokeWidth = 1.8;
      canvas.drawLine(Offset(midX, y2), Offset(w, y2), p2);
    }

    // Rolling EF trace
    final tracePath = Path();
    bool started = false;
    for (int i = 0; i < n; i++) {
      final val = steadySamples[i].smoothedEfGap ?? steadySamples[i].efficiencyFactorGap;
      if (val == null) continue;
      final x = (i / (n - 1)) * w;
      final normY = ((val - minEf) / efRange).clamp(0.0, 1.0);
      final y = (h - 20) * (1.0 - normY) + 10;

      if (!started) {
        tracePath.moveTo(x, y);
        started = true;
      } else {
        tracePath.lineTo(x, y);
      }
    }
    canvas.drawPath(tracePath, Paint()..color = LabTheme.primaryCyan..strokeWidth = 1.8..style = PaintingStyle.stroke);

    // Linear OLS trendline
    double sumX = 0, sumY = 0, sumXY = 0, sumX2 = 0;
    int count = 0;
    for (int i = 0; i < n; i++) {
      final val = steadySamples[i].smoothedEfGap ?? steadySamples[i].efficiencyFactorGap;
      if (val == null) continue;
      final x = i.toDouble();
      sumX += x;
      sumY += val;
      sumXY += x * val;
      sumX2 += x * x;
      count++;
    }
    if (count > 1) {
      final slope = (count * sumXY - sumX * sumY) / (count * sumX2 - sumX * sumX);
      final intercept = (sumY - slope * sumX) / count;

      final trendYStart = intercept;
      final trendYEnd = intercept + slope * (n - 1);

      final yStart = (h - 20) * (1.0 - ((trendYStart - minEf) / efRange).clamp(0.0, 1.0)) + 10;
      final yEnd = (h - 20) * (1.0 - ((trendYEnd - minEf) / efRange).clamp(0.0, 1.0)) + 10;

      final trendPaint = Paint()
        ..color = Colors.white.withOpacity(0.6)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      canvas.drawLine(Offset(0, yStart), Offset(w, yEnd), trendPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DecouplingPainter oldDelegate) => true;
}
