import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../domain/services/threshold_evaluator.dart';
import '../../l10n/app_strings.dart';
import '../common/adaptive_lap_labels.dart';
import '../common/chart_layout.dart';
import '../common/responsive.dart';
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
    final isMobile = Responsive.isMobile(context);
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

    final leftLabel = isIt
        ? 'PIEDE SINISTRO: ${bL.toStringAsFixed(1)}%'
        : 'LEFT FOOT: ${bL.toStringAsFixed(1)}%';
    final rightLabel = isIt
        ? 'PIEDE DESTRO: ${bR.toStringAsFixed(1)}%'
        : 'RIGHT FOOT: ${bR.toStringAsFixed(1)}%';
    final badge = StatusBadge(
      zone: zone,
      customLabel: isIt
          ? 'Bilanciamento: ${zone == MetricStatusZone.optimal ? s.statusOptimal : s.statusMonitor} (Δtc ${deltaMs.toStringAsFixed(1)}ms)'
          : 'Balance: ${zone.label} (Δtc ${deltaMs.toStringAsFixed(1)}ms)',
      locale: locale,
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
            padding: EdgeInsets.all(isMobile ? 10 : 12),
            decoration: BoxDecoration(
              color: LabTheme.cardSurfaceLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: LabTheme.border),
            ),
            child: Column(
              children: [
                if (isMobile) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          leftLabel,
                          style: const TextStyle(
                            color: LabTheme.primaryCyan,
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          rightLabel,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            color: LabTheme.accentIndigo,
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Center(child: badge),
                ] else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          leftLabel,
                          style: const TextStyle(
                            color: LabTheme.primaryCyan,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      badge,
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          rightLabel,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            color: LabTheme.accentIndigo,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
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
                        child:
                            Container(height: 10, color: LabTheme.accentIndigo),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Bottom Bar Chart: Split-by-Split Diverging Asymmetry
          LayoutBuilder(
            builder: (context, constraints) {
              final layout = computeAdaptiveBarLayout(
                count: splits.length,
                viewportWidth: constraints.maxWidth,
                isMobile: isMobile,
                desktopSideMargin: 20.0,
              );

              final chartCanvas = RepaintBoundary(
                child: CustomPaint(
                  size: Size(layout.canvasWidth, 180),
                  painter: _SplitAsymmetryPainter(
                    splits: splits,
                    layout: layout,
                    isMobile: isMobile,
                  ),
                ),
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (layout.needsScroll)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Row(
                          key: const ValueKey('chart4_swipe_hint'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                s.mobileChartSwipeLapsHint(splits.length),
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
                    height: 180,
                    child: layout.needsScroll
                        ? SingleChildScrollView(
                            key: const ValueKey('chart4_horizontal_scroll'),
                            scrollDirection: Axis.horizontal,
                            child: chartCanvas,
                          )
                        : chartCanvas,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              isIt
                  ? 'Barre divergenti per lap (Centro = 50.0% simmetrico perfetto)'
                  : 'Diverging bars centered at 50.0% perfect balance per lap',
              textAlign: TextAlign.center,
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
  final AdaptiveBarLayout layout;
  final bool isMobile;

  _SplitAsymmetryPainter({
    required this.splits,
    required this.layout,
    required this.isMobile,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final n = splits.length;
    if (n == 0) return;

    final centerY = (h - 18.0) / 2.0;

    // Full-width Center Reference Line (50.0%)
    canvas.drawLine(
      Offset(layout.sideMargin, centerY),
      Offset(w - layout.sideMargin, centerY),
      Paint()
        ..color = LabTheme.borderLight.withOpacity(0.75)
        ..strokeWidth = 1.0,
    );

    // Subtle L / R Polarity Cues at 50% line
    final tpL = TextPainter(
      text: const TextSpan(
        text: 'L',
        style: TextStyle(
          color: LabTheme.primaryCyan,
          fontSize: 8.5,
          fontWeight: FontWeight.bold,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tpL.paint(canvas, Offset(2, centerY - tpL.height - 2));

    final tpR = TextPainter(
      text: const TextSpan(
        text: 'R',
        style: TextStyle(
          color: LabTheme.accentIndigo,
          fontSize: 8.5,
          fontWeight: FontWeight.bold,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tpR.paint(canvas, Offset(2, centerY + 2));

    final leftPaint = Paint()..color = LabTheme.primaryCyan.withOpacity(0.85);
    final rightPaint = Paint()..color = LabTheme.accentIndigo.withOpacity(0.85);

    for (int i = 0; i < n; i++) {
      final s = splits[i];
      final bal = s.avgStanceTimeBalancePercent ?? 50.0;
      final dev = bal - 50.0;

      final x = layout.sideMargin + i * layout.pitch;
      const maxDev = 2.5; // +- 2.5% scale
      final barH =
          ((dev.abs() / maxDev) * (centerY - 10)).clamp(0.0, centerY - 10);

      if (dev >= 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, centerY - barH, layout.barWidth, barH),
            const Radius.circular(2),
          ),
          leftPaint,
        );
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, centerY, layout.barWidth, barH),
            const Radius.circular(2),
          ),
          rightPaint,
        );
      }
    }

    // Decluttered Unified X-Axis Lap Labels preserving first & last anchors
    paintAdaptiveLapLabels(
      canvas: canvas,
      size: size,
      splits: splits,
      layout: layout,
      yOffset: h - 14,
    );
  }

  @override
  bool shouldRepaint(covariant _SplitAsymmetryPainter oldDelegate) =>
      oldDelegate.splits != splits ||
      oldDelegate.layout.canvasWidth != layout.canvasWidth ||
      oldDelegate.layout.barWidth != layout.barWidth ||
      oldDelegate.isMobile != isMobile;
}
