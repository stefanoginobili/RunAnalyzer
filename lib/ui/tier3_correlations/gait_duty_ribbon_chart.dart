import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/adaptive_lap_labels.dart';
import '../common/chart_layout.dart';
import '../common/responsive.dart';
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
    final isMobile = Responsive.isMobile(context);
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
          LayoutBuilder(
            builder: (context, constraints) {
              final layout = computeAdaptiveBarLayout(
                count: splits.length,
                viewportWidth: constraints.maxWidth,
                isMobile: isMobile,
                desktopSideMargin: 30.0,
              );

              final chartCanvas = RepaintBoundary(
                child: CustomPaint(
                  size: Size(layout.canvasWidth, 240),
                  painter: _GaitDutyPainter(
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
                          key: const ValueKey('chart3_swipe_hint'),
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
                    height: 240,
                    child: layout.needsScroll
                        ? SingleChildScrollView(
                            key: const ValueKey('chart3_horizontal_scroll'),
                            scrollDirection: Axis.horizontal,
                            child: chartCanvas,
                          )
                        : chartCanvas,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 6,
            children: [
              _legendBox(
                LabTheme.accentIndigo.withOpacity(0.8),
                isIt ? 'Fase di Contatto (t_c ms)' : 'Stance Phase (t_c ms)',
              ),
              _legendBox(
                LabTheme.primaryCyan.withOpacity(0.7),
                isIt ? 'Fase di Volo (t_f ms)' : 'Flight Phase (t_f ms)',
              ),
              _legendLine(
                LabTheme.actionRed,
                isIt ? 'Rischio Overstriding (ORI)' : 'Overstriding Risk (ORI)',
              ),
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
        Container(
          width: 12,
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
        Container(width: 16, height: 2.5, color: color),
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

class _GaitDutyPainter extends CustomPainter {
  final List<SplitSummary> splits;
  final AdaptiveBarLayout layout;
  final bool isMobile;

  _GaitDutyPainter({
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

    // Background Grid
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.3)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 4; i++) {
      final y = (h / 5) * i;
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }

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
      final x = layout.sideMargin + i * layout.pitch;

      final tcH = barH * normTc;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (h - 20) - tcH, layout.barWidth, tcH),
          const Radius.circular(2),
        ),
        stancePaint,
      );

      final tfH = barH * normTf;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (h - 20) - tcH - tfH, layout.barWidth, tfH),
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
      final x = layout.sideMargin + i * layout.pitch + (layout.barWidth / 2.0);
      final normY = (ori / 100.0).clamp(0.0, 1.0);
      final y = (h - 40) * (1.0 - normY) + 10;

      if (!started) {
        oriPath.moveTo(x, y);
        started = true;
      } else {
        oriPath.lineTo(x, y);
      }
    }

    canvas.drawPath(
      oriPath,
      Paint()
        ..color = LabTheme.actionRed
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke,
    );

    final double dotRadius = isMobile ? 2.5 : 3.5;
    for (int i = 0; i < n; i++) {
      final ori = splits[i].avgOverstridingRiskIndex ?? 20.0;
      final x = layout.sideMargin + i * layout.pitch + (layout.barWidth / 2.0);
      final normY = (ori / 100.0).clamp(0.0, 1.0);
      final y = (h - 40) * (1.0 - normY) + 10;

      canvas.drawCircle(
        Offset(x, y),
        dotRadius,
        Paint()..color = LabTheme.actionRed,
      );
    }

    // 3. Decluttered Unified X-Axis Lap Labels preserving first & last anchors
    paintAdaptiveLapLabels(
      canvas: canvas,
      size: size,
      splits: splits,
      layout: layout,
      yOffset: h - 15,
    );
  }

  @override
  bool shouldRepaint(covariant _GaitDutyPainter oldDelegate) =>
      oldDelegate.splits != splits ||
      oldDelegate.layout.canvasWidth != layout.canvasWidth ||
      oldDelegate.layout.barWidth != layout.barWidth ||
      oldDelegate.isMobile != isMobile;
}
