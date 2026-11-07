import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/threshold_evaluator.dart';
import '../common/section_card.dart';
import '../common/status_badge.dart';
import '../theme/lab_theme.dart';

class GctAsymmetryChart extends StatelessWidget {
  final AnalyzedActivity activity;
  final ThresholdEvaluator evaluator;

  const GctAsymmetryChart({
    super.key,
    required this.activity,
    this.evaluator = const ThresholdEvaluator(),
  });

  @override
  Widget build(BuildContext context) {
    final bL = activity.avgStanceTimeBalancePercent ?? 50.0;
    final bR = 100.0 - bL;
    final deltaMs = activity.avgContactTimeAsymmetryMs ?? 0.0;
    final zone = evaluator.evaluateGctBalance(bL);
    final splits = activity.autoKmSplits;

    return SectionCard(
      title: 'Tier 3 — Chart 4: Bilateral GCT Asymmetry & Longitudinal Drift',
      subtitle: 'Symmetrical 50/50 balance gauge and kilometer split diverging bars to isolate static pod offset from fatigue',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Gauge: 50/50 Diverging Balance Bar
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: LabTheme.cardSurfaceLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: LabTheme.border),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'LEFT FOOT: ${bL.toStringAsFixed(1)}%',
                      style: const TextStyle(color: LabTheme.primaryCyan, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    StatusBadge(zone: zone, customLabel: 'Balance: ${zone.label} (Δtc ${deltaMs.toStringAsFixed(1)}ms)'),
                    Text(
                      'RIGHT FOOT: ${bR.toStringAsFixed(1)}%',
                      style: const TextStyle(color: LabTheme.accentIndigo, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Diverging Progress Bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 14,
                    child: Row(
                      children: [
                        Expanded(
                          flex: (bL * 10).round(),
                          child: Container(color: LabTheme.primaryCyan),
                        ),
                        Container(width: 2, color: Colors.white),
                        Expanded(
                          flex: (bR * 10).round(),
                          child: Container(color: LabTheme.accentIndigo),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                const Center(
                  child: Text('^ 50.0% / 50.0% Symmetrical Baseline', style: TextStyle(color: LabTheme.textMuted, fontSize: 10, fontFamily: 'Roboto')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Bottom: Split-by-Split Diverging Bar Chart
          SizedBox(
            height: 160,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return RepaintBoundary(
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, 160),
                    painter: _SplitAsymmetryPainter(splits: splits),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SplitAsymmetryPainter extends CustomPainter {
  final List<SplitSummary> splits;

  _SplitAsymmetryPainter({required this.splits});

  @override
  void paint(Canvas canvas, Size size) {
    if (splits.isEmpty) return;

    final w = size.width;
    final h = size.height;
    final midY = h / 2;
    final n = splits.length;

    // Center Baseline (50.0%)
    final linePaint = Paint()
      ..color = LabTheme.border
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(0, midY), Offset(w, midY), linePaint);

    final barWidth = math.min(32.0, (w - 60) / (n * 1.5));
    final spacing = (w - 60 - (n * barWidth)) / math.max(1, n - 1);

    const maxDev = 3.0; // Max deviation +/- 3%

    for (int i = 0; i < n; i++) {
      final s = splits[i];
      final bL = s.avgStanceTimeBalancePercent ?? 50.0;
      final dev = (bL - 50.0); // positive = Left lingers longer (above), negative = Right (below)

      final x = 30 + i * (barWidth + spacing);
      final barH = (dev.abs() / maxDev) * (midY - 15);

      final isLeft = dev >= 0;
      final color = isLeft ? LabTheme.primaryCyan : LabTheme.accentIndigo;
      final y = isLeft ? midY - barH : midY;

      final rect = Rect.fromLTWH(x, y, barWidth, math.max(2.0, barH));
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)), Paint()..color = color);

      // Label below
      final textPainter = TextPainter(
        text: TextSpan(text: '${s.splitIndex}k', style: const TextStyle(color: LabTheme.textMuted, fontSize: 9.5, fontFamily: 'Roboto')),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, Offset(x + (barWidth / 2) - (textPainter.width / 2), h - 14));
    }
  }

  @override
  bool shouldRepaint(covariant _SplitAsymmetryPainter oldDelegate) => true;
}
