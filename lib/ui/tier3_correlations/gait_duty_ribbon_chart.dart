import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/split_summary.dart';
import '../common/section_card.dart';
import '../theme/lab_theme.dart';

class GaitDutyRibbonChart extends StatelessWidget {
  final AnalyzedActivity activity;

  const GaitDutyRibbonChart({super.key, required this.activity});

  @override
  Widget build(BuildContext context) {
    final splits = activity.autoKmSplits;
    if (splits.isEmpty) return const SizedBox.shrink();

    return SectionCard(
      title: 'Tier 3 — Chart 3: Gait Phase & Duty Factor Ribbon',
      subtitle: 'Stacked Stance Phase (tc ms) vs Flight Phase (tf ms) across kilometer splits with ORI trend',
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
              _legendBox(LabTheme.accentIndigo.withOpacity(0.8), 'Stance Phase (t_c ms)'),
              const SizedBox(width: 16),
              _legendBox(LabTheme.primaryCyan.withOpacity(0.7), 'Flight Phase (t_f ms)'),
              const SizedBox(width: 16),
              _legendLine(LabTheme.actionRed, 'Overstriding Risk (ORI)'),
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
        Container(width: 14, height: 2, color: color),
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
    if (splits.isEmpty) return;

    final w = size.width;
    final h = size.height;
    final n = splits.length;

    final barWidth = math.min(36.0, (w - 60) / (n * 1.5));
    final spacing = (w - 60 - (n * barWidth)) / math.max(1, n - 1);

    const maxMs = 400.0; // Max vertical scale for step period (GCT + Flight)

    for (int i = 0; i < n; i++) {
      final s = splits[i];
      final gct = s.avgStanceTimeMs ?? 240.0;
      final tf = s.avgFlightTimeMs ?? 100.0;

      final x = 30 + i * (barWidth + spacing);

      // Heights
      final gctHeight = (gct / maxMs) * (h - 40);
      final tfHeight = (tf / maxMs) * (h - 40);

      // Stance bar (bottom)
      final gctRect = Rect.fromLTWH(x, h - 30 - gctHeight, barWidth, gctHeight);
      final gctPaint = Paint()..color = LabTheme.accentIndigo.withOpacity(0.85);
      canvas.drawRRect(RRect.fromRectAndRadius(gctRect, const Radius.circular(3)), gctPaint);

      // Flight bar (stacked on top of stance)
      final tfRect = Rect.fromLTWH(x, h - 30 - gctHeight - tfHeight, barWidth, tfHeight);
      final tfPaint = Paint()..color = LabTheme.primaryCyan.withOpacity(0.75);
      canvas.drawRRect(RRect.fromRectAndRadius(tfRect, const Radius.circular(3)), tfPaint);

      // Label below bar
      final textPainter = TextPainter(
        text: TextSpan(text: '${s.splitIndex}k', style: const TextStyle(color: LabTheme.textMuted, fontSize: 10, fontFamily: 'Roboto')),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, Offset(x + (barWidth / 2) - (textPainter.width / 2), h - 20));
    }

    // Overlay ORI trendline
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
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    canvas.drawPath(oriPath, oriPaint);

    for (int i = 0; i < n; i++) {
      final ori = splits[i].avgOverstridingRiskIndex ?? 20.0;
      final x = 30 + i * (barWidth + spacing) + (barWidth / 2);
      final normY = (ori / 100.0).clamp(0.0, 1.0);
      final y = (h - 40) * (1.0 - normY) + 10;

      canvas.drawCircle(Offset(x, y), 3.5, Paint()..color = LabTheme.actionRed);
    }
  }

  @override
  bool shouldRepaint(covariant _GaitDutyPainter oldDelegate) => true;
}
