import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../domain/services/threshold_evaluator.dart';
import '../../l10n/app_strings.dart';
import '../common/section_card.dart';
import '../common/status_badge.dart';
import '../theme/lab_theme.dart';

class GctAsymmetryChart extends StatelessWidget {
  final AnalyzedActivity activity;
  final ThresholdEvaluator evaluator;
  final AppLocale locale;

  const GctAsymmetryChart({
    super.key,
    required this.activity,
    this.evaluator = const ThresholdEvaluator(),
    this.locale = AppLocale.en,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(locale);
    final isIt = s.isIt;
    final bL = activity.avgStanceTimeBalancePercent ?? 50.0;
    final bR = 100.0 - bL;
    final deltaMs = activity.avgContactTimeAsymmetryMs ?? 0.0;
    final zone = evaluator.evaluateGctBalance(bL);
    final splits = activity.trimmedLaps;
    final guide = const ChartReadingGuideBuilder().buildGuide(
      chartId: 'chart4_asymmetry',
      profile: activity.profile,
      runType: activity.sessionRunType,
      locale: locale,
      isHillyCourse: activity.isHillyCourse,
    );

    return SectionCard(
      title: s.chart4Title,
      subtitle: s.chart4Subtitle,
      tierBadge: 'TIER 3 • CHART 4',
      readingGuide: guide,
      locale: locale,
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
                      isIt ? 'PIEDE SINISTRO: ${bL.toStringAsFixed(1)}%' : 'LEFT FOOT: ${bL.toStringAsFixed(1)}%',
                      style: const TextStyle(color: LabTheme.primaryCyan, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    StatusBadge(
                      zone: zone,
                      customLabel: isIt
                          ? 'Bilanciamento: ${zone == MetricStatusZone.optimal ? s.statusOptimal : s.statusMonitor} (Δtc ${deltaMs.toStringAsFixed(1)}ms)'
                          : 'Balance: ${zone.label} (Δtc ${deltaMs.toStringAsFixed(1)}ms)',
                      locale: locale,
                    ),
                    Text(
                      isIt ? 'PIEDE DESTRO: ${bR.toStringAsFixed(1)}%' : 'RIGHT FOOT: ${bR.toStringAsFixed(1)}%',
                      style: const TextStyle(color: LabTheme.accentIndigo, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Row(
                    children: [
                      Expanded(
                        flex: (bL * 10).round(),
                        child: Container(height: 10, color: LabTheme.primaryCyan),
                      ),
                      Container(width: 2, height: 10, color: Colors.white),
                      Expanded(
                        flex: (bR * 10).round(),
                        child: Container(height: 10, color: LabTheme.accentIndigo),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Bottom Bar Chart: Split-by-Split Diverging Asymmetry
          SizedBox(
            height: 180,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return RepaintBoundary(
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, 180),
                    painter: _SplitAsymmetryPainter(splits: splits),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              isIt
                  ? 'Barre divergenti per lap (Centro = 50.0% simmetrico perfetto)'
                  : 'Diverging bars centered at 50.0% perfect balance per lap',
              style: const TextStyle(color: LabTheme.textMuted, fontSize: 10.5),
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
    final w = size.width;
    final h = size.height;
    final n = splits.length;
    if (n == 0) return;

    final centerY = (h - 18.0) / 2.0;

    // Center Reference Line (50.0%)
    final centerPaint = Paint()
      ..color = LabTheme.border
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(20, centerY), Offset(w - 20, centerY), centerPaint);

    final barWidth = math.max(6.0, (w - 40) / n - 4.0);
    const spacing = 4.0;

    final leftPaint = Paint()..color = LabTheme.primaryCyan.withOpacity(0.85);
    final rightPaint = Paint()..color = LabTheme.accentIndigo.withOpacity(0.85);

    const labelStyle = TextStyle(
      color: LabTheme.textMuted,
      fontSize: 9.0,
      fontWeight: FontWeight.w600,
      fontFamily: 'Roboto',
    );
    double lastRightX = -100.0;

    for (int i = 0; i < n; i++) {
      final s = splits[i];
      final bal = s.avgStanceTimeBalancePercent ?? 50.0;
      final dev = bal - 50.0; // Positive = left favored (up), Negative = right favored (down)

      final x = 20 + i * (barWidth + spacing);
      const maxDev = 2.5; // +- 2.5% scale
      final barH = ((dev.abs() / maxDev) * (centerY - 10)).clamp(0.0, centerY - 10);

      if (dev >= 0) {
        // Upward (Left)
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, centerY - barH, barWidth, barH),
            const Radius.circular(2),
          ),
          leftPaint,
        );
      } else {
        // Downward (Right)
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, centerY, barWidth, barH),
            const Radius.circular(2),
          ),
          rightPaint,
        );
      }

      // Decluttered Unified X-Axis Lap Label (L2, L3* ...)
      final lapNum = s.originalLapIndex ?? s.splitIndex;
      final text = 'L$lapNum${s.isPartial ? '*' : ''}';
      final tp = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final centerX = x + (barWidth / 2);
      final drawX = centerX - (tp.width / 2);
      if (drawX >= lastRightX + 4.0) {
        tp.paint(canvas, Offset(drawX, h - 14));
        lastRightX = drawX + tp.width;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SplitAsymmetryPainter oldDelegate) =>
      oldDelegate.splits != splits;
}
