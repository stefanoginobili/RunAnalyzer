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
          LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxWidth < 480.0;
              final chartHeight = isCompact ? 245.0 : 220.0;
              final bool needsScroll = isCompact &&
                  (buckets.length * 33.0 + 52.0 > constraints.maxWidth);
              final double canvasWidth = needsScroll
                  ? math.max(
                      constraints.maxWidth,
                      buckets.length * 44.0 + 52.0,
                    )
                  : constraints.maxWidth;

              final canvasWidget = RepaintBoundary(
                child: CustomPaint(
                  size: Size(canvasWidth, chartHeight),
                  painter: _PaceBucketPainter(
                    buckets: buckets,
                    isCompact: isCompact,
                  ),
                ),
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (needsScroll)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Row(
                          key: const ValueKey('chart6_swipe_hint'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                isIt
                                    ? 'Scorri fasce passo'
                                    : 'Swipe pace buckets',
                                style: const TextStyle(
                                  color: LabTheme.primaryCyan,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.arrow_forward,
                              size: 12,
                              color: LabTheme.primaryCyan,
                            ),
                          ],
                        ),
                      ),
                    ),
                  SizedBox(
                    height: chartHeight,
                    child: needsScroll
                        ? SingleChildScrollView(
                            key: const ValueKey('chart6_horizontal_scroll'),
                            scrollDirection: Axis.horizontal,
                            child: canvasWidget,
                          )
                        : canvasWidget,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 6,
            children: [
              _legendBar(
                LabTheme.primaryCyan,
                isIt
                    ? 'Cadenza Passo Effettiva (SPM)'
                    : 'Actual Step Cadence (SPM)',
              ),
              _legendLine(
                LabTheme.actionRed,
                isIt
                    ? 'SPM_ref(v) Teorica'
                    : 'Theoretical SPM_ref(v) = 152 + 6.5v',
              ),
              if (buckets.any((b) => b.avgStanceTimeMs != null))
                _legendLine(
                  LabTheme.optimalGreen,
                  isIt ? 'TCS Medio (ms)' : 'Mean GCT (ms)',
                )
              else if (buckets.any((b) => b.avgStepLengthM != null))
                _legendBar(
                  LabTheme.accentIndigo,
                  isIt
                      ? 'Lungh. Passo Derivata (L = 60v/SPM)'
                      : 'Derived Step Length (L = 60v/SPM)',
                ),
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
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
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

  Widget _legendLine(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 14, height: 2, color: color),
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

class _PaceBucketPainter extends CustomPainter {
  final List<PaceBucketSummary> buckets;
  final bool isCompact;

  _PaceBucketPainter({
    required this.buckets,
    required this.isCompact,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;

    final w = size.width;
    final h = size.height;
    final n = buckets.length;

    final double leftMargin = isCompact ? 36.0 : 30.0;
    final double rightMargin = isCompact ? 16.0 : 30.0;
    final double bottomPad = isCompact ? 50.0 : 30.0;
    final double plotWidth = math.max(10.0, w - leftMargin - rightMargin);
    final double barWidth = math.min(
      36.0,
      math.max(10.0, plotWidth / (n * (isCompact ? 1.55 : 1.6))),
    );
    final double spacing = n > 1
        ? math.max(4.0, (plotWidth - (n * barWidth)) / (n - 1))
        : 0.0;

    const minCad = 140.0;
    const maxCad = 200.0;
    const cadRange = maxCad - minCad;

    final double barAreaH = math.max(20.0, h - bottomPad - 10.0);
    final double barBaseY = h - bottomPad;
    final double slotPitch = barWidth + spacing;

    final double lastCenterX = leftMargin + (n - 1) * slotPitch + (barWidth / 2);
    double lastLabeledCenterX = -1000.0;

    final theoPoints = <Offset>[];

    for (int i = 0; i < n; i++) {
      final b = buckets[i];
      final x = n == 1
          ? leftMargin + (plotWidth - barWidth) / 2.0
          : leftMargin + i * slotPitch;
      final centerX = x + (barWidth / 2.0);

      // Actual Cadence Bar (skipped cleanly when null)
      final cadSpm = b.avgCadenceSpm;
      if (cadSpm != null) {
        final normCad = ((cadSpm - minCad) / cadRange).clamp(0.0, 1.0);
        final barH = normCad * barAreaH;
        final rect = Rect.fromLTWH(x, barBaseY - barH, barWidth, barH);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(3)),
          Paint()..color = LabTheme.primaryCyan.withOpacity(0.8),
        );
      }

      // Theoretical point
      final normTheo =
          ((b.theoreticalCadenceSpm - minCad) / cadRange).clamp(0.0, 1.0);
      final theoY = barAreaH * (1.0 - normTheo) + 10.0;
      theoPoints.add(Offset(centerX, theoY));

      // X-Axis Label (rotated -40° on < 480 px with >= 4 px collision guard)
      final textPainter = TextPainter(
        text: TextSpan(
          text: b.label,
          style: TextStyle(
            color: LabTheme.textMuted,
            fontSize: isCompact ? 8.5 : 8.5,
            fontFamily: 'Roboto',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      if (isCompact) {
        final bool isFirstOrLast = i == 0 || i == n - 1;
        final bool passesThinning = slotPitch >= 26.0 || (i % 2 == 0);
        final bool clearsPrev = centerX - lastLabeledCenterX >= 22.0;
        final bool clearsLast =
            i == n - 1 || (lastCenterX - centerX) >= 22.0;
        if ((isFirstOrLast || passesThinning) && clearsPrev && clearsLast) {
          canvas.save();
          canvas.translate(centerX, barBaseY + 6.0);
          canvas.rotate(-40.0 * math.pi / 180.0);
          textPainter.paint(canvas, Offset(-textPainter.width, 0));
          canvas.restore();
          lastLabeledCenterX = centerX;
        }
      } else {
        textPainter.paint(
          canvas,
          Offset(centerX - (textPainter.width / 2.0), h - 20.0),
        );
      }
    }

    // Connect theoretical line
    if (theoPoints.length > 1) {
      final path = Path()..moveTo(theoPoints.first.dx, theoPoints.first.dy);
      for (int i = 1; i < theoPoints.length; i++) {
        path.lineTo(theoPoints[i].dx, theoPoints[i].dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = LabTheme.actionRed
          ..strokeWidth = 2.0
          ..style = PaintingStyle.stroke,
      );

      for (final p in theoPoints) {
        canvas.drawCircle(p, 3.5, Paint()..color = LabTheme.actionRed);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PaceBucketPainter oldDelegate) =>
      oldDelegate.buckets != buckets || oldDelegate.isCompact != isCompact;
}
