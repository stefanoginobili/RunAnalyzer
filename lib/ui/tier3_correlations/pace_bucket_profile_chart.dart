import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/chart_hover_readout.dart';
import '../common/responsive.dart';
import '../common/section_card.dart';
import '../theme/lab_theme.dart';

class _PaceBucketLayout {
  final double leftMargin;
  final double rightMargin;
  final double bottomPad;
  final double plotWidth;
  final double barWidth;
  final double spacing;
  final double slotPitch;

  const _PaceBucketLayout({
    required this.leftMargin,
    required this.rightMargin,
    required this.bottomPad,
    required this.plotWidth,
    required this.barWidth,
    required this.spacing,
    required this.slotPitch,
  });

  factory _PaceBucketLayout.compute({
    required int count,
    required double canvasWidth,
    required bool isCompact,
  }) {
    final double leftMargin = isCompact ? 36.0 : 30.0;
    final double rightMargin = isCompact ? 16.0 : 30.0;
    final double bottomPad = isCompact ? 50.0 : 30.0;
    final double plotWidth = math.max(10.0, canvasWidth - leftMargin - rightMargin);
    final double barWidth = math.min(
      36.0,
      math.max(10.0, plotWidth / (math.max(1, count) * (isCompact ? 1.55 : 1.6))),
    );
    final double spacing = count > 1
        ? math.max(4.0, (plotWidth - (count * barWidth)) / (count - 1))
        : 0.0;
    return _PaceBucketLayout(
      leftMargin: leftMargin,
      rightMargin: rightMargin,
      bottomPad: bottomPad,
      plotWidth: plotWidth,
      barWidth: barWidth,
      spacing: spacing,
      slotPitch: barWidth + spacing,
    );
  }

  double barLeft(int idx, int count) {
    if (count == 1) {
      return leftMargin + (plotWidth - barWidth) / 2.0;
    }
    return leftMargin + idx * slotPitch;
  }
}

class PaceBucketProfileChart extends StatefulWidget {
  final AnalyzedActivity activity;
  final AppLocale locale;

  const PaceBucketProfileChart({
    super.key,
    required this.activity,
    this.locale = AppLocale.en,
  });

  @override
  State<PaceBucketProfileChart> createState() => _PaceBucketProfileChartState();
}

class _PaceBucketProfileChartState extends State<PaceBucketProfileChart> {
  int? _hoveredIndex;

  @override
  void didUpdateWidget(covariant PaceBucketProfileChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activity != oldWidget.activity) {
      _hoveredIndex = null;
    }
  }

  void _updateHoverFromDx(
    double dx,
    _PaceBucketLayout layout,
    int count,
  ) {
    if (count <= 0) return;
    final idx = count == 1
        ? 0
        : ((dx - layout.leftMargin) / math.max(1.0, layout.slotPitch))
            .floor()
            .clamp(0, count - 1);
    if (_hoveredIndex != idx) {
      setState(() => _hoveredIndex = idx);
    }
  }

  List<ChartReadoutToken> _buildReadoutTokens(
    List<PaceBucketSummary> buckets,
    bool isIt,
  ) {
    if (_hoveredIndex == null ||
        _hoveredIndex! < 0 ||
        _hoveredIndex! >= buckets.length) {
      return const [];
    }
    final b = buckets[_hoveredIndex!];
    final cad = b.avgCadenceSpm;
    final deltaCad = cad != null ? (cad - b.theoreticalCadenceSpm) : null;

    return [
      ChartReadoutToken(
        label: isIt ? 'Fascia Passo' : 'Pace Bucket',
        value: '${b.label}/km',
        color: LabTheme.textPrimary,
        valueKey: const ValueKey('chart6_readout_primary'),
      ),
      ChartReadoutToken(
        label: isIt ? 'Cadenza' : 'Cadence',
        value: cad != null ? '${cad.toStringAsFixed(0)} spm' : '-',
        color: LabTheme.primaryCyan,
      ),
      ChartReadoutToken(
        label: 'SPM_ref',
        value: '${b.theoreticalCadenceSpm.toStringAsFixed(0)} spm',
        color: LabTheme.actionRed,
      ),
      if (deltaCad != null)
        ChartReadoutToken(
          label: 'ΔSPM',
          value: '${deltaCad >= 0 ? '+' : ''}${deltaCad.toStringAsFixed(1)} spm',
          color: deltaCad.abs() <= 5.0
              ? LabTheme.optimalGreen
              : LabTheme.monitorAmber,
        ),
      if (b.avgStanceTimeMs != null)
        ChartReadoutToken(
          label: isIt ? 'TCS' : 'GCT',
          value: '${b.avgStanceTimeMs!.toStringAsFixed(0)} ms',
          color: LabTheme.optimalGreen,
        )
      else if (b.avgStepLengthM != null)
        ChartReadoutToken(
          label: isIt ? 'Lungh. Passo' : 'Step Len',
          value: '${b.avgStepLengthM!.toStringAsFixed(2)} m',
          color: LabTheme.accentIndigo,
        ),
      if (b.avgLegStiffnessKNm != null)
        ChartReadoutToken(
          label: 'k_leg',
          value: '${b.avgLegStiffnessKNm!.toStringAsFixed(2)} kN/m',
          color: LabTheme.textSecondary,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final buckets = widget.activity.paceBuckets;
    if (buckets.isEmpty) return const SizedBox.shrink();

    final s = AppStrings.of(widget.locale);
    final isIt = s.isIt;
    final isMobile = Responsive.isMobile(context);
    final useTouch = Responsive.useTouchSheets(context);
    final guide = const ChartReadingGuideBuilder().buildGuide(
      chartId: 'chart6_pace_buckets',
      profile: widget.activity.profile,
      runType: widget.activity.sessionRunType,
      locale: widget.locale,
      isHillyCourse: widget.activity.isHillyCourse,
      runTypeMode: widget.activity.runTypeMode,
      distinctActiveRunTypes: widget.activity.distinctActiveLapRunTypes,
    );

    final readoutTokens = _buildReadoutTokens(buckets, isIt);

    return SectionCard(
      title: s.chart6Title,
      subtitle: s.chart6Subtitle,
      tierBadge: 'TIER 3 • CHART 6',
      readingGuide: guide,
      locale: widget.locale,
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
              final layout = _PaceBucketLayout.compute(
                count: buckets.length,
                canvasWidth: canvasWidth,
                isCompact: isCompact,
              );

              final interactiveCanvas = MouseRegion(
                onHover: (e) => _updateHoverFromDx(
                  e.localPosition.dx,
                  layout,
                  buckets.length,
                ),
                onExit: (_) {
                  if (!useTouch && _hoveredIndex != null) {
                    setState(() => _hoveredIndex = null);
                  }
                },
                child: GestureDetector(
                  key: const ValueKey('chart6_touch_scrub_area'),
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _updateHoverFromDx(
                    d.localPosition.dx,
                    layout,
                    buckets.length,
                  ),
                  onHorizontalDragStart: needsScroll
                      ? null
                      : (d) => _updateHoverFromDx(
                            d.localPosition.dx,
                            layout,
                            buckets.length,
                          ),
                  onHorizontalDragUpdate: needsScroll
                      ? null
                      : (d) => _updateHoverFromDx(
                            d.localPosition.dx,
                            layout,
                            buckets.length,
                          ),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: Size(canvasWidth, chartHeight),
                      painter: _PaceBucketPainter(
                        buckets: buckets,
                        layout: layout,
                        isCompact: isCompact,
                        hoveredIndex: _hoveredIndex,
                      ),
                    ),
                  ),
                ),
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ChartHoverReadoutBar(
                    barKey: const ValueKey('chart6_hover_readout'),
                    idleHint: needsScroll
                        ? s.tier3InspectTapBarHint
                        : s.tier3InspectHint,
                    tokens: readoutTokens,
                    isCompact: isMobile,
                  ),
                  const SizedBox(height: 8),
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
                            child: interactiveCanvas,
                          )
                        : interactiveCanvas,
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
  final _PaceBucketLayout layout;
  final bool isCompact;
  final int? hoveredIndex;

  _PaceBucketPainter({
    required this.buckets,
    required this.layout,
    required this.isCompact,
    required this.hoveredIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;

    final h = size.height;
    final n = buckets.length;

    const minCad = 140.0;
    const maxCad = 200.0;
    const cadRange = maxCad - minCad;

    final double barAreaH = math.max(20.0, h - layout.bottomPad - 10.0);
    final double barBaseY = h - layout.bottomPad;

    // Hover column highlight backdrop
    if (hoveredIndex != null && hoveredIndex! >= 0 && hoveredIndex! < n) {
      final hx = layout.barLeft(hoveredIndex!, n);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(hx - 3.0, 6.0, layout.barWidth + 6.0, barBaseY - 6.0),
          const Radius.circular(4),
        ),
        Paint()..color = LabTheme.primaryCyan.withOpacity(0.12),
      );
    }

    final double lastCenterX =
        layout.barLeft(n - 1, n) + (layout.barWidth / 2.0);
    double lastLabeledCenterX = -1000.0;

    final theoPoints = <Offset>[];

    for (int i = 0; i < n; i++) {
      final b = buckets[i];
      final x = layout.barLeft(i, n);
      final centerX = x + (layout.barWidth / 2.0);

      // Actual Cadence Bar (skipped cleanly when null)
      final cadSpm = b.avgCadenceSpm;
      if (cadSpm != null) {
        final normCad = ((cadSpm - minCad) / cadRange).clamp(0.0, 1.0);
        final barH = normCad * barAreaH;
        final rect = Rect.fromLTWH(x, barBaseY - barH, layout.barWidth, barH);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(3)),
          Paint()..color = LabTheme.primaryCyan.withOpacity(0.8),
        );
        if (i == hoveredIndex) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(3)),
            Paint()
              ..color = Colors.white.withOpacity(0.9)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
        }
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
            color: i == hoveredIndex ? LabTheme.primaryCyan : LabTheme.textMuted,
            fontSize: 8.5,
            fontWeight: i == hoveredIndex ? FontWeight.bold : FontWeight.normal,
            fontFamily: 'Roboto',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      if (isCompact) {
        final bool isFirstOrLast = i == 0 || i == n - 1;
        final bool passesThinning = layout.slotPitch >= 26.0 || (i % 2 == 0);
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
    }

    for (int i = 0; i < theoPoints.length; i++) {
      final p = theoPoints[i];
      if (i == hoveredIndex) {
        canvas.drawCircle(
          p,
          7.0,
          Paint()..color = LabTheme.actionRed.withOpacity(0.3),
        );
        canvas.drawCircle(p, 4.5, Paint()..color = LabTheme.actionRed);
        canvas.drawCircle(
          p,
          4.5,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      } else {
        canvas.drawCircle(p, 3.5, Paint()..color = LabTheme.actionRed);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PaceBucketPainter oldDelegate) =>
      oldDelegate.buckets != buckets ||
      oldDelegate.isCompact != isCompact ||
      oldDelegate.hoveredIndex != hoveredIndex;
}
