import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/section_card.dart';
import '../theme/lab_theme.dart';

class GaitDutyRibbonChart extends StatelessWidget {
  final AnalyzedActivity activity;
  final AppLocale locale;

  const GaitDutyRibbonChart({
    super.key,
    required this.activity,
    this.locale = AppLocale.en,
  });

  @override
  Widget build(BuildContext context) {
    final splits = activity.trimmedLaps;
    if (splits.isEmpty) return const SizedBox.shrink();

    final s = AppStrings.of(locale);
    final isIt = s.isIt;
    final guide = const ChartReadingGuideBuilder().buildGuide(
      chartId: 'chart3_gait_duty',
      profile: activity.profile,
      runType: activity.sessionRunType,
      locale: locale,
      isHillyCourse: activity.isHillyCourse,
    );

    return SectionCard(
      title: s.chart3Title,
      subtitle: s.chart3Subtitle,
      tierBadge: 'TIER 3 • CHART 3',
      readingGuide: guide,
      locale: locale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 240,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return RepaintBoundary(
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, 240),
                    painter: _GaitDutyPainter(splits: splits),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendBox(LabTheme.accentIndigo.withOpacity(0.8), isIt ? 'Fase di Contatto (t_c ms)' : 'Stance Phase (t_c ms)'),
              const SizedBox(width: 16),
              _legendBox(LabTheme.primaryCyan.withOpacity(0.7), isIt ? 'Fase di Volo (t_f ms)' : 'Flight Phase (t_f ms)'),
              const SizedBox(width: 16),
              _legendLine(LabTheme.actionRed, isIt ? 'Rischio Overstriding (ORI)' : 'Overstriding Risk (ORI)'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendBox(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(color: LabTheme.textSecondary, fontSize: 11)),
      ],
    );
  }

  Widget _legendLine(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 16, height: 2.5, color: color),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(color: LabTheme.textSecondary, fontSize: 11)),
      ],
    );
  }
}

class _GaitDutyPainter extends CustomPainter {
  final List<SplitSummary> splits;

  _GaitDutyPainter({required this.splits});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final n = splits.length;
    if (n == 0) return;

    // Background Grid
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.3)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 4; i++) {
      final y = (h / 5) * i;
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }

    final barWidth = math.max(6.0, (w - 60) / n - 4.0);
    const spacing = 4.0;

    final stancePaint = Paint()..color = LabTheme.accentIndigo.withOpacity(0.85);
    final flightPaint = Paint()..color = LabTheme.primaryCyan.withOpacity(0.75);

    // 1. Draw Stance vs Flight stacked bars
    for (int i = 0; i < n; i++) {
      final s = splits[i];
      final tc = s.avgStanceTimeMs ?? 250.0;
      final tf = s.avgFlightTimeMs ?? 80.0;
      final totalStep = tc + tf;

      final normTc = (tc / totalStep).clamp(0.0, 1.0);
      final normTf = (tf / totalStep).clamp(0.0, 1.0);

      final barH = h - 40;
      final x = 30 + i * (barWidth + spacing);

      // Stance bar (bottom)
      final tcH = barH * normTc;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (h - 20) - tcH, barWidth, tcH),
          const Radius.circular(2),
        ),
        stancePaint,
      );

      // Flight bar (top)
      final tfH = barH * normTf;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (h - 20) - tcH - tfH, barWidth, tfH),
          const Radius.circular(2),
        ),
        flightPaint,
      );
    }

    // 2. Draw continuous ORI trend line
    final oriPath = Path();
    bool started = false;
    for (int i = 0; i < n; i++) {
      final ori = splits[i].avgOverstridingRiskIndex ?? 20.0;
      final x = 30 + i * (barWidth + spacing) + (barWidth / 2);
      final normY = (ori / 100.0).clamp(0.0, 1.0);
      final y = (h - 40) * (1.0 - normY) + 10;

      if (!started) {
        oriPath.moveTo(x, y);
        started = true;
      } else {
        oriPath.lineTo(x, y);
      }
    }

    final oriPaint = Paint()
      ..color = LabTheme.actionRed
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawPath(oriPath, oriPaint);

    for (int i = 0; i < n; i++) {
      final ori = splits[i].avgOverstridingRiskIndex ?? 20.0;
      final x = 30 + i * (barWidth + spacing) + (barWidth / 2);
      final normY = (ori / 100.0).clamp(0.0, 1.0);
      final y = (h - 40) * (1.0 - normY) + 10;

      canvas.drawCircle(Offset(x, y), 3.5, Paint()..color = LabTheme.actionRed);
    }

    // 3. Decluttered Unified X-Axis Lap Labels (L2, L3* ...)
    const labelStyle = TextStyle(
      color: LabTheme.textMuted,
      fontSize: 9.0,
      fontWeight: FontWeight.w600,
      fontFamily: 'Roboto',
    );
    double lastRightX = -100.0;
    for (int i = 0; i < n; i++) {
      final s = splits[i];
      final lapNum = s.originalLapIndex ?? s.splitIndex;
      final text = 'L$lapNum${s.isPartial ? '*' : ''}';
      final tp = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final centerX = 30 + i * (barWidth + spacing) + (barWidth / 2);
      final drawX = centerX - (tp.width / 2);
      if (drawX >= lastRightX + 4.0) {
        tp.paint(canvas, Offset(drawX, h - 15));
        lastRightX = drawX + tp.width;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GaitDutyPainter oldDelegate) =>
      oldDelegate.splits != splits;
}
