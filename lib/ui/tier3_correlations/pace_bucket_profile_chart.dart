import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/section_card.dart';
import '../theme/lab_theme.dart';

class PaceBucketProfileChart extends StatelessWidget {
  final AnalyzedActivity activity;
  final AppLocale locale;

  const PaceBucketProfileChart({
    super.key,
    required this.activity,
    this.locale = AppLocale.en,
  });

  @override
  Widget build(BuildContext context) {
    final buckets = activity.paceBuckets;
    if (buckets.isEmpty) return const SizedBox.shrink();

    final s = AppStrings.of(locale);
    final isIt = s.isIt;
    final guide = const ChartReadingGuideBuilder().buildGuide(
      chartId: 'chart6_pace_buckets',
      profile: activity.profile,
      runType: activity.sessionRunType,
      locale: locale,
      isHillyCourse: activity.isHillyCourse,
    );

    return SectionCard(
      title: s.chart6Title,
      subtitle: s.chart6Subtitle,
      tierBadge: 'TIER 3 • CHART 6',
      readingGuide: guide,
      locale: locale,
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
                    painter: _PaceBucketPainter(buckets: buckets),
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
              _legendBar(LabTheme.primaryCyan, isIt ? 'Cadenza Passo Effettiva (SPM)' : 'Actual Step Cadence (SPM)'),
              _legendLine(LabTheme.actionRed, isIt ? 'SPM_ref(v) Teorica' : 'Theoretical SPM_ref(v) = 152 + 6.5v'),
              _legendLine(LabTheme.optimalGreen, isIt ? 'TCS Medio (ms)' : 'Mean GCT (ms)'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendBar(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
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

class _PaceBucketPainter extends CustomPainter {
  final List<PaceBucketSummary> buckets;

  _PaceBucketPainter({required this.buckets});

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;

    final w = size.width;
    final h = size.height;
    final n = buckets.length;

    final barWidth = math.min(36.0, (w - 60) / (n * 1.6));
    final spacing = (w - 60 - (n * barWidth)) / math.max(1, n - 1);

    const minCad = 140.0;
    const maxCad = 200.0;
    const cadRange = maxCad - minCad;

    // Draw Cadence Bars and Theoretical Line
    final theoPoints = <Offset>[];

    for (int i = 0; i < n; i++) {
      final b = buckets[i];
      final x = 30 + i * (barWidth + spacing);

      // Actual Cadence Bar
      final normCad = ((b.avgCadenceSpm - minCad) / cadRange).clamp(0.0, 1.0);
      final barH = normCad * (h - 40);
      final rect = Rect.fromLTWH(x, h - 30 - barH, barWidth, barH);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(3)), Paint()..color = LabTheme.primaryCyan.withOpacity(0.8));

      // Theoretical point
      final normTheo = ((b.theoreticalCadenceSpm - minCad) / cadRange).clamp(0.0, 1.0);
      final theoY = (h - 40) * (1.0 - normTheo) + 10;
      theoPoints.add(Offset(x + (barWidth / 2), theoY));

      // Label below bar
      final textPainter = TextPainter(
        text: TextSpan(text: b.label, style: const TextStyle(color: LabTheme.textMuted, fontSize: 8.5, fontFamily: 'Roboto')),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, Offset(x + (barWidth / 2) - (textPainter.width / 2), h - 20));
    }

    // Connect theoretical line
    if (theoPoints.length > 1) {
      final path = Path()..moveTo(theoPoints.first.dx, theoPoints.first.dy);
      for (int i = 1; i < theoPoints.length; i++) {
        path.lineTo(theoPoints[i].dx, theoPoints[i].dy);
      }
      canvas.drawPath(path, Paint()..color = LabTheme.actionRed..strokeWidth = 2.0..style = PaintingStyle.stroke);

      for (final p in theoPoints) {
        canvas.drawCircle(p, 3.5, Paint()..color = LabTheme.actionRed);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PaceBucketPainter oldDelegate) => true;
}
