import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/chart_zoom_viewport.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/adaptive_lap_labels.dart';
import '../common/chart_hover_readout.dart';
import '../common/chart_layout.dart';
import '../common/chart_zoom_controls.dart';
import '../common/discontinuity_painter.dart';
import '../common/responsive.dart';
import '../common/section_card.dart';
import '../common/telemetry_unavailable_card.dart';
import '../theme/lab_theme.dart';

class GaitDutyRibbonChart extends StatefulWidget {
  final AnalyzedActivity activity;
  final AppLocale locale;

  const GaitDutyRibbonChart({
    super.key,
    required this.activity,
    this.locale = AppLocale.en,
  });

  @override
  State<GaitDutyRibbonChart> createState() => _GaitDutyRibbonChartState();
}

class _GaitDutyRibbonChartState extends State<GaitDutyRibbonChart> {
  int? _hoveredIndex;
  ChartZoomViewport1D _viewport = ChartZoomViewport1D.identity;
  ChartZoomViewport1D? _panStartViewport;
  double? _panStartFocalDx;
  double? _pinchBaseZoom;
  double? _pinchAnchorGlobalNorm;

  @override
  void didUpdateWidget(covariant GaitDutyRibbonChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activity != oldWidget.activity) {
      _hoveredIndex = null;
      _viewport = ChartZoomViewport1D.identity;
      _clearGestureModes();
    }
  }

  void _clearGestureModes() {
    _panStartViewport = null;
    _panStartFocalDx = null;
    _pinchBaseZoom = null;
    _pinchAnchorGlobalNorm = null;
  }

  void _handlePinchStart(ScaleStartDetails details, double viewportWidth) {
    _clearGestureModes();
    _pinchBaseZoom = _viewport.zoom;
    final localFrac = viewportWidth > 0.0
        ? (details.localFocalPoint.dx / viewportWidth).clamp(0.0, 1.0)
        : 0.5;
    _pinchAnchorGlobalNorm = _viewport.fromViewportFraction(localFrac);
  }

  void _handlePinchUpdate(ScaleUpdateDetails details, double viewportWidth) {
    if (viewportWidth <= 0.0) return;
    _pinchBaseZoom ??= _viewport.zoom;
    final focalFrac =
        (details.localFocalPoint.dx / viewportWidth).clamp(0.0, 1.0);
    _pinchAnchorGlobalNorm ??= _viewport.fromViewportFraction(focalFrac);
    final rawNext = (_pinchBaseZoom! * math.max(0.1, details.scale))
        .clamp(ChartZoomViewport1D.minZoom, ChartZoomViewport1D.maxZoom)
        .toDouble();
    final snappedZoom = (rawNext < _viewport.zoom &&
            rawNext <= ChartZoomViewport1D.snapResetThreshold)
        ? ChartZoomViewport1D.minZoom
        : rawNext;
    if (snappedZoom <= 1.0001) {
      setState(() => _viewport = ChartZoomViewport1D.identity);
      return;
    }
    final nextSpan = 1.0 / snappedZoom;
    final maxStart = math.max(0.0, 1.0 - nextSpan);
    final nextStart = (_pinchAnchorGlobalNorm! - focalFrac * nextSpan)
        .clamp(0.0, maxStart)
        .toDouble();
    setState(() {
      _viewport = ChartZoomViewport1D(zoom: snappedZoom, viewStart: nextStart);
    });
  }

  void _updateHoverFromDx(
    double dx,
    ZoomedBarProjection projection,
    int count,
  ) {
    if (count <= 0) return;
    final idx = projection.hitTestBar(dx, count);
    if (_hoveredIndex != idx) {
      setState(() => _hoveredIndex = idx);
    }
  }

  List<ChartReadoutToken> _buildReadoutTokens(
    List<SplitSummary> splits,
    bool isIt,
  ) {
    if (_hoveredIndex == null ||
        _hoveredIndex! < 0 ||
        _hoveredIndex! >= splits.length) {
      return const [];
    }
    final split = splits[_hoveredIndex!];
    final lapNum = split.originalLapIndex ?? split.splitIndex;
    final tc = split.avgStanceTimeMs;
    final tf = split.avgFlightTimeMs;
    final df = split.avgStepDutyFactorPercent ??
        (tc != null && tf != null && (tc + tf) > 0
            ? (tc / (tc + tf)) * 100.0
            : null);
    final ori = split.avgOverstridingRiskIndex;

    return [
      ChartReadoutToken(
        label: 'Lap',
        value: 'L$lapNum',
        color: LabTheme.textPrimary,
        valueKey: const ValueKey('chart3_readout_primary'),
      ),
      ChartReadoutToken(
        label: isIt ? 'Contatto t_c' : 'Stance t_c',
        value: tc != null ? '${tc.toStringAsFixed(0)} ms' : '-',
        color: LabTheme.accentIndigo,
      ),
      ChartReadoutToken(
        label: isIt ? 'Volo t_f' : 'Flight t_f',
        value: tf != null ? '${tf.toStringAsFixed(0)} ms' : '-',
        color: LabTheme.primaryCyan,
      ),
      ChartReadoutToken(
        label: 'DF%',
        value: df != null ? '${df.toStringAsFixed(1)}%' : '-',
        color: LabTheme.textSecondary,
      ),
      ChartReadoutToken(
        label: 'ORI',
        value: ori != null ? '${ori.toStringAsFixed(0)} / 100' : '-',
        color: LabTheme.actionRed,
      ),
      ChartReadoutToken(
        label: isIt ? 'Passo' : 'Pace',
        value: formatChartPace(split.avgPaceSecPerKm),
        color: LabTheme.optimalGreen,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final splits = widget.activity.includedLapSummaries;
    if (splits.isEmpty) return const SizedBox.shrink();

    final s = AppStrings.of(widget.locale);
    final isIt = s.isIt;
    final isMobile = Responsive.isMobile(context);
    final useTouch = Responsive.useTouchSheets(context);
    final bool hasDiscontinuities = _hasDiscontinuities(splits);

    final guide = const ChartReadingGuideBuilder().buildGuide(
      chartId: 'chart3_gait_duty',
      profile: widget.activity.profile,
      runType: widget.activity.sessionRunType,
      locale: widget.locale,
      isHillyCourse: widget.activity.isHillyCourse,
      runTypeMode: widget.activity.runTypeMode,
      distinctActiveRunTypes: widget.activity.distinctActiveLapRunTypes,
    );

    if (!widget.activity.detectedHardware.hasRunningDynamics) {
      return SectionCard(
        title: s.chart3Title,
        subtitle: s.chart3Subtitle,
        tierBadge: 'TIER 3 • CHART 3',
        readingGuide: guide,
        locale: widget.locale,
        child: TelemetryUnavailableCard(
          chartId: 'chart3_gait_duty',
          locale: widget.locale,
          missingStreams: const ['GCT', 'Flight Time', 'ORI'],
        ),
      );
    }

    final readoutTokens = _buildReadoutTokens(splits, isIt);

    return SectionCard(
      title: s.chart3Title,
      subtitle: s.chart3Subtitle,
      tierBadge: 'TIER 3 • CHART 3',
      readingGuide: guide,
      locale: widget.locale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final viewportWidth = constraints.maxWidth;
              final baseLayout = computeAdaptiveBarLayout(
                count: splits.length,
                viewportWidth: viewportWidth,
                isMobile: isMobile,
                desktopSideMargin: 30.0,
                hasDiscontinuities: hasDiscontinuities,
              );
              final projection = computeZoomedBarProjection(
                baseLayout: baseLayout,
                count: splits.length,
                viewportWidth: viewportWidth,
                zoom: _viewport.zoom,
                viewStart: _viewport.clampedViewStart,
                hasDiscontinuities: hasDiscontinuities,
              );
              final bool useHorizontalScroll =
                  !_viewport.isZoomed && baseLayout.needsScroll;

              final gestures = <Type, GestureRecognizerFactory>{
                if (_viewport.isZoomed || !baseLayout.needsScroll)
                  ChartSinglePointerHorizontalDragGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                          ChartSinglePointerHorizontalDragGestureRecognizer>(
                    () => ChartSinglePointerHorizontalDragGestureRecognizer(
                      debugOwner: this,
                    ),
                    (ChartSinglePointerHorizontalDragGestureRecognizer inst) {
                      inst.onStart = (d) {
                        if (_viewport.isZoomed) {
                          _panStartViewport = _viewport;
                          _panStartFocalDx = d.localPosition.dx;
                        } else {
                          _updateHoverFromDx(
                            d.localPosition.dx,
                            projection,
                            splits.length,
                          );
                        }
                      };
                      inst.onUpdate = (d) {
                        if (_viewport.isZoomed &&
                            _panStartViewport != null &&
                            _panStartFocalDx != null &&
                            viewportWidth > 0.0) {
                          final deltaFrac =
                              (d.localPosition.dx - _panStartFocalDx!) /
                                  viewportWidth;
                          final next = _panStartViewport!
                              .panByNormalizedDelta(deltaFrac);
                          if (next != _viewport) {
                            setState(() => _viewport = next);
                          }
                        } else {
                          _updateHoverFromDx(
                            d.localPosition.dx,
                            projection,
                            splits.length,
                          );
                        }
                      };
                      inst.onEnd = (_) => _clearGestureModes();
                      inst.onCancel = _clearGestureModes;
                    },
                  ),
                ChartPinchScaleGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                        ChartPinchScaleGestureRecognizer>(
                  () => ChartPinchScaleGestureRecognizer(debugOwner: this),
                  (ChartPinchScaleGestureRecognizer inst) {
                    inst.onStart = (d) => _handlePinchStart(d, viewportWidth);
                    inst.onUpdate = (d) => _handlePinchUpdate(d, viewportWidth);
                    inst.onEnd = (_) => _clearGestureModes();
                  },
                ),
                TapGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  () => TapGestureRecognizer(debugOwner: this),
                  (TapGestureRecognizer inst) {
                    inst.onTapDown = (d) => _updateHoverFromDx(
                          d.localPosition.dx,
                          projection,
                          splits.length,
                        );
                  },
                ),
              };

              final interactiveCanvas = Listener(
                onPointerSignal: (e) {
                  handleChartZoomPointerSignal(
                    event: e,
                    currentZoom: _viewport.zoom,
                    plotBounds: Rect.fromLTWH(0.0, 0.0, viewportWidth, 240.0),
                    onZoom: (nextZoom, anchorX, _) {
                      if (!mounted) return;
                      setState(() {
                        _viewport = _viewport.zoomAtAnchor(
                          nextZoom: nextZoom,
                          anchorFraction: anchorX,
                        );
                      });
                    },
                  );
                },
                child: MouseRegion(
                  cursor: _viewport.isZoomed
                      ? SystemMouseCursors.grab
                      : MouseCursor.defer,
                  onHover: (e) => _updateHoverFromDx(
                    e.localPosition.dx,
                    projection,
                    splits.length,
                  ),
                  onExit: (_) {
                    if (!useTouch && _hoveredIndex != null) {
                      setState(() => _hoveredIndex = null);
                    }
                  },
                  child: RawGestureDetector(
                    key: const ValueKey('chart3_touch_scrub_area'),
                    behavior: HitTestBehavior.opaque,
                    gestures: gestures,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size(projection.canvasWidth, 240),
                        painter: _GaitDutyPainter(
                          splits: splits,
                          projection: projection,
                          isMobile: isMobile,
                          hoveredIndex: _hoveredIndex,
                        ),
                      ),
                    ),
                  ),
                ),
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ChartHoverReadoutBar(
                    barKey: const ValueKey('chart3_hover_readout'),
                    idleHint: useHorizontalScroll
                        ? s.tier3InspectTapBarHint
                        : s.tier3InspectHint,
                    tokens: readoutTokens,
                    isCompact: isMobile,
                  ),
                  const SizedBox(height: 8),
                  if (useHorizontalScroll)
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
                    child: baseLayout.needsScroll
                        ? SingleChildScrollView(
                            key: const ValueKey('chart3_horizontal_scroll'),
                            scrollDirection: Axis.horizontal,
                            physics: _viewport.isZoomed
                                ? const NeverScrollableScrollPhysics()
                                : const ClampingScrollPhysics(),
                            child: interactiveCanvas,
                          )
                        : interactiveCanvas,
                  ),
                  const SizedBox(height: 4),
                  ChartZoomViewportBar(
                    indicatorKey: const ValueKey('chart3_viewport_indicator'),
                    isZoomed: _viewport.isZoomed,
                    startFraction: _viewport.clampedViewStart,
                    widthFraction: _viewport.visibleSpan,
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ChartZoomToolbar(
                      keyPrefix: 'chart3',
                      zoom: _viewport.zoom,
                      locale: widget.locale,
                      compact: isMobile,
                      onZoomIn: () =>
                          setState(() => _viewport = _viewport.zoomIn()),
                      onZoomOut: () =>
                          setState(() => _viewport = _viewport.zoomOut()),
                      onReset: () =>
                          setState(() => _viewport = _viewport.reset()),
                    ),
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

  static bool _hasDiscontinuities(List<SplitSummary> splits) {
    for (int i = 0; i < splits.length - 1; i++) {
      final curIdx = splits[i].originalLapIndex ?? splits[i].splitIndex;
      final nextIdx =
          splits[i + 1].originalLapIndex ?? splits[i + 1].splitIndex;
      if (nextIdx > curIdx + 1 ||
          splits[i + 1].segmentId != splits[i].segmentId) {
        return true;
      }
    }
    return false;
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
  final ZoomedBarProjection projection;
  final bool isMobile;
  final int? hoveredIndex;

  _GaitDutyPainter({
    required this.splits,
    required this.projection,
    required this.isMobile,
    required this.hoveredIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final n = splits.length;
    if (n == 0) return;

    final layout = projection.layout;

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, h));

    // Background Grid
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.3)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 4; i++) {
      final y = (h / 5) * i;
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }

    // Hover column highlight backdrop
    if (hoveredIndex != null && hoveredIndex! >= 0 && hoveredIndex! < n) {
      final hx = projection.barLeft(hoveredIndex!);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(hx - 2.0, 6.0, layout.barWidth + 4.0, h - 24.0),
          const Radius.circular(4),
        ),
        Paint()..color = LabTheme.primaryCyan.withOpacity(0.12),
      );
    }

    final stancePaint = Paint()..color = LabTheme.accentIndigo.withOpacity(0.85);
    final flightPaint = Paint()..color = LabTheme.primaryCyan.withOpacity(0.75);

    // 1. Stance vs Flight stacked bars + ║ Discontinuity Dividers
    for (int i = 0; i < n; i++) {
      final s = splits[i];
      final tc = s.avgStanceTimeMs ?? 250.0;
      final tf = s.avgFlightTimeMs ?? 80.0;
      final totalStep = math.max(1.0, tc + tf);

      final normTc = (tc / totalStep).clamp(0.0, 1.0);
      final normTf = (tf / totalStep).clamp(0.0, 1.0);

      final barH = h - 40;
      final x = projection.barLeft(i);

      if (x + layout.barWidth >= -4.0 && x <= w + 4.0) {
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

        if (i == hoveredIndex) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                x,
                (h - 20) - tcH - tfH,
                layout.barWidth,
                tcH + tfH,
              ),
              const Radius.circular(2),
            ),
            Paint()
              ..color = Colors.white.withOpacity(0.85)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4,
          );
        }
      }

      if (i < n - 1 && _isDiscontinuityAfter(i)) {
        final xGap = x + layout.barWidth + (layout.gap / 2.0);
        if (xGap >= -4.0 && xGap <= w + 4.0) {
          paintDiscontinuityDivider(
            canvas,
            x: xGap,
            topY: 8.0,
            bottomY: h - 20.0,
          );
        }
      }
    }

    // 2. ORI Trend Line (solid between contiguous laps, dashed jump across discontinuities)
    final solidOriPaint = Paint()
      ..color = LabTheme.actionRed
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    final dashedOriPaint = Paint()
      ..color = LabTheme.actionRed.withOpacity(0.65)
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;

    Offset pointFor(int idx) {
      final ori = splits[idx].avgOverstridingRiskIndex ?? 20.0;
      final x = projection.barLeft(idx) + (layout.barWidth / 2.0);
      final normY = (ori / 100.0).clamp(0.0, 1.0);
      final y = (h - 40) * (1.0 - normY) + 10;
      return Offset(x, y);
    }

    for (int i = 0; i < n - 1; i++) {
      final p0 = pointFor(i);
      final p1 = pointFor(i + 1);
      if (_isDiscontinuityAfter(i)) {
        _drawDashedSegment(canvas, p0, p1, dashedOriPaint);
      } else {
        canvas.drawLine(p0, p1, solidOriPaint);
      }
    }

    final double dotRadius = isMobile ? 2.5 : 3.5;
    for (int i = 0; i < n; i++) {
      final pt = pointFor(i);
      if (pt.dx < -10.0 || pt.dx > w + 10.0) continue;
      if (i == hoveredIndex) {
        canvas.drawCircle(
          pt,
          dotRadius + 3.0,
          Paint()..color = LabTheme.actionRed.withOpacity(0.3),
        );
        canvas.drawCircle(
          pt,
          dotRadius + 1.2,
          Paint()..color = LabTheme.actionRed,
        );
        canvas.drawCircle(
          pt,
          dotRadius + 1.2,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      } else {
        canvas.drawCircle(
          pt,
          dotRadius,
          Paint()..color = LabTheme.actionRed,
        );
      }
    }

    // 3. Decluttered Unified X-Axis Lap Labels (`L*`, zero `*` partial suffix)
    paintAdaptiveLapLabels(
      canvas: canvas,
      size: size,
      splits: splits,
      layout: layout,
      yOffset: h - 15,
      xOffset: -projection.shiftPx,
      isZoomed: projection.isZoomed,
    );

    canvas.restore();
  }

  bool _isDiscontinuityAfter(int i) {
    final curIdx = splits[i].originalLapIndex ?? splits[i].splitIndex;
    final nextIdx = splits[i + 1].originalLapIndex ?? splits[i + 1].splitIndex;
    return nextIdx > curIdx + 1 ||
        splits[i + 1].segmentId != splits[i].segmentId;
  }

  static void _drawDashedSegment(
    Canvas canvas,
    Offset p0,
    Offset p1,
    Paint paint,
  ) {
    final dx = p1.dx - p0.dx;
    final dy = p1.dy - p0.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist <= 1e-3) return;
    const double dashLen = 3.0;
    const double gapLen = 3.0;
    double traveled = 0.0;
    while (traveled < dist) {
      final double endT = math.min(dist, traveled + dashLen);
      final f0 = traveled / dist;
      final f1 = endT / dist;
      canvas.drawLine(
        Offset(p0.dx + dx * f0, p0.dy + dy * f0),
        Offset(p0.dx + dx * f1, p0.dy + dy * f1),
        paint,
      );
      traveled += dashLen + gapLen;
    }
  }

  @override
  bool shouldRepaint(covariant _GaitDutyPainter oldDelegate) =>
      oldDelegate.splits != splits ||
      oldDelegate.projection.canvasWidth != projection.canvasWidth ||
      oldDelegate.projection.shiftPx != projection.shiftPx ||
      oldDelegate.projection.isZoomed != projection.isZoomed ||
      oldDelegate.projection.layout.barWidth != projection.layout.barWidth ||
      oldDelegate.projection.layout.gap != projection.layout.gap ||
      oldDelegate.isMobile != isMobile ||
      oldDelegate.hoveredIndex != hoveredIndex;
}
