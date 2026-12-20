import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/chart_zoom_viewport.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../domain/services/threshold_evaluator.dart';
import '../../l10n/app_strings.dart';
import '../common/adaptive_lap_labels.dart';
import '../common/chart_hover_readout.dart';
import '../common/chart_layout.dart';
import '../common/chart_zoom_controls.dart';
import '../common/discontinuity_painter.dart';
import '../common/responsive.dart';
import '../common/section_card.dart';
import '../common/status_badge.dart';
import '../common/telemetry_unavailable_card.dart';
import '../theme/lab_theme.dart';

class GctAsymmetryChart extends StatefulWidget {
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
  State<GctAsymmetryChart> createState() => _GctAsymmetryChartState();
}

class _GctAsymmetryChartState extends State<GctAsymmetryChart> {
  int? _hoveredIndex;
  ChartZoomViewport1D _viewport = ChartZoomViewport1D.identity;
  ChartZoomViewport1D? _panStartViewport;
  double? _panStartFocalDx;
  double? _pinchBaseZoom;
  double? _pinchAnchorGlobalNorm;

  @override
  void didUpdateWidget(covariant GctAsymmetryChart oldWidget) {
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
    final balL = split.avgStanceTimeBalancePercent;
    final balR = balL != null ? (100.0 - balL) : null;
    final tc = split.avgStanceTimeMs;
    final deltaTcMs = (balL != null && tc != null)
        ? 2.0 * tc * (balL - 50.0).abs() / 100.0
        : null;
    final dev = balL != null ? (balL - 50.0) : null;
    final biasStr = dev == null
        ? '-'
        : (dev.abs() < 0.05
            ? '50/50'
            : (dev > 0
                ? '+${dev.toStringAsFixed(1)}% ${isIt ? 'S' : 'L'}'
                : '+${dev.abs().toStringAsFixed(1)}% ${isIt ? 'D' : 'R'}'));

    return [
      ChartReadoutToken(
        label: 'Lap',
        value: 'L$lapNum',
        color: LabTheme.textPrimary,
        valueKey: const ValueKey('chart4_readout_primary'),
      ),
      ChartReadoutToken(
        label: isIt ? 'Sinistro' : 'Left',
        value: balL != null ? '${balL.toStringAsFixed(1)}%' : '-',
        color: LabTheme.primaryCyan,
      ),
      ChartReadoutToken(
        label: isIt ? 'Destro' : 'Right',
        value: balR != null ? '${balR.toStringAsFixed(1)}%' : '-',
        color: LabTheme.accentIndigo,
      ),
      ChartReadoutToken(
        label: isIt ? 'Sbilanc.' : 'Bias',
        value: biasStr,
        color: dev != null && dev.abs() <= 0.8
            ? LabTheme.optimalGreen
            : LabTheme.monitorAmber,
      ),
      if (deltaTcMs != null)
        ChartReadoutToken(
          label: 'Δtc',
          value: '${deltaTcMs.toStringAsFixed(1)} ms',
          color: LabTheme.textSecondary,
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
    final s = AppStrings.of(widget.locale);
    final isIt = s.isIt;
    final isMobile = Responsive.isMobile(context);
    final useTouch = Responsive.useTouchSheets(context);
    final guide = const ChartReadingGuideBuilder().buildGuide(
      chartId: 'chart4_asymmetry',
      profile: widget.activity.profile,
      runType: widget.activity.sessionRunType,
      locale: widget.locale,
      isHillyCourse: widget.activity.isHillyCourse,
      runTypeMode: widget.activity.runTypeMode,
      distinctActiveRunTypes: widget.activity.distinctActiveLapRunTypes,
    );

    if (!widget.activity.detectedHardware.streams.hasGctBalance &&
        widget.activity.avgStanceTimeBalancePercent == null) {
      return SectionCard(
        title: s.chart4Title,
        subtitle: s.chart4Subtitle,
        tierBadge: 'TIER 3 • CHART 4',
        readingGuide: guide,
        locale: widget.locale,
        child: TelemetryUnavailableCard(
          chartId: 'chart4_asymmetry',
          locale: widget.locale,
          missingStreams: const ['L/R Balance'],
        ),
      );
    }

    final bL = widget.activity.avgStanceTimeBalancePercent ?? 50.0;
    final bR = 100.0 - bL;
    final deltaMs = widget.activity.avgContactTimeAsymmetryMs ?? 0.0;
    final zone = widget.evaluator.evaluateGctBalance(bL);
    final splits = widget.activity.includedLapSummaries;
    final bool hasDiscontinuities = _hasDiscontinuities(splits);
    final readoutTokens = _buildReadoutTokens(splits, isIt);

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
      locale: widget.locale,
    );

    return SectionCard(
      title: s.chart4Title,
      subtitle: s.chart4Subtitle,
      tierBadge: 'TIER 3 • CHART 4',
      readingGuide: guide,
      locale: widget.locale,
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
                        child:
                            Container(height: 10, color: LabTheme.primaryCyan),
                      ),
                      Container(width: 2, height: 10, color: Colors.white),
                      Expanded(
                        flex: (bR * 10).round(),
                        child: Container(
                          height: 10,
                          color: LabTheme.accentIndigo,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Bottom Bar Chart: Split-by-Split Diverging Asymmetry + ║ Dividers
          LayoutBuilder(
            builder: (context, constraints) {
              final viewportWidth = constraints.maxWidth;
              final baseLayout = computeAdaptiveBarLayout(
                count: splits.length,
                viewportWidth: viewportWidth,
                isMobile: isMobile,
                desktopSideMargin: 20.0,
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
                    plotBounds: Rect.fromLTWH(0.0, 0.0, viewportWidth, 180.0),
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
                    key: const ValueKey('chart4_touch_scrub_area'),
                    behavior: HitTestBehavior.opaque,
                    gestures: gestures,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size(projection.canvasWidth, 180),
                        painter: _SplitAsymmetryPainter(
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
                    barKey: const ValueKey('chart4_hover_readout'),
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
                    child: baseLayout.needsScroll
                        ? SingleChildScrollView(
                            key: const ValueKey('chart4_horizontal_scroll'),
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
                    indicatorKey: const ValueKey('chart4_viewport_indicator'),
                    isZoomed: _viewport.isZoomed,
                    startFraction: _viewport.clampedViewStart,
                    widthFraction: _viewport.visibleSpan,
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ChartZoomToolbar(
                      keyPrefix: 'chart4',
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
}

class _SplitAsymmetryPainter extends CustomPainter {
  final List<SplitSummary> splits;
  final ZoomedBarProjection projection;
  final bool isMobile;
  final int? hoveredIndex;

  _SplitAsymmetryPainter({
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
    final centerY = (h - 18.0) / 2.0;

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, h));

    // Hover column highlight backdrop
    if (hoveredIndex != null && hoveredIndex! >= 0 && hoveredIndex! < n) {
      final hx = projection.barLeft(hoveredIndex!);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(hx - 2.0, 4.0, layout.barWidth + 4.0, h - 22.0),
          const Radius.circular(4),
        ),
        Paint()..color = LabTheme.primaryCyan.withOpacity(0.12),
      );
    }

    // Full-width Center Reference Line (50.0%)
    final double lineLeft = projection.isZoomed ? layout.sideMargin : layout.sideMargin;
    final double lineRight = projection.isZoomed ? w - layout.sideMargin : w - layout.sideMargin;
    canvas.drawLine(
      Offset(lineLeft, centerY),
      Offset(lineRight, centerY),
      Paint()
        ..color = LabTheme.borderLight.withOpacity(0.75)
        ..strokeWidth = 1.0,
    );

    final leftPaint = Paint()..color = LabTheme.primaryCyan.withOpacity(0.85);
    final rightPaint = Paint()..color = LabTheme.accentIndigo.withOpacity(0.85);

    for (int i = 0; i < n; i++) {
      final s = splits[i];
      final bal = s.avgStanceTimeBalancePercent ?? 50.0;
      final dev = bal - 50.0;

      final x = projection.barLeft(i);
      const maxDev = 2.5;
      final barH =
          ((dev.abs() / maxDev) * (centerY - 10)).clamp(0.0, centerY - 10);

      if (x + layout.barWidth >= -4.0 && x <= w + 4.0) {
        final Rect barRect;
        if (dev >= 0) {
          barRect = Rect.fromLTWH(x, centerY - barH, layout.barWidth, barH);
          canvas.drawRRect(
            RRect.fromRectAndRadius(barRect, const Radius.circular(2)),
            leftPaint,
          );
        } else {
          barRect = Rect.fromLTWH(x, centerY, layout.barWidth, barH);
          canvas.drawRRect(
            RRect.fromRectAndRadius(barRect, const Radius.circular(2)),
            rightPaint,
          );
        }

        if (i == hoveredIndex) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(barRect, const Radius.circular(2)),
            Paint()
              ..color = Colors.white.withOpacity(0.9)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4,
          );
          final tipY = dev >= 0 ? centerY - barH : centerY + barH;
          canvas.drawCircle(
            Offset(x + layout.barWidth / 2.0, tipY),
            3.2,
            Paint()..color = Colors.white,
          );
        }
      }

      if (i < n - 1) {
        final curIdx = splits[i].originalLapIndex ?? splits[i].splitIndex;
        final nextIdx =
            splits[i + 1].originalLapIndex ?? splits[i + 1].splitIndex;
        if (nextIdx > curIdx + 1 ||
            splits[i + 1].segmentId != splits[i].segmentId) {
          final xGap = x + layout.barWidth + (layout.gap / 2.0);
          if (xGap >= -4.0 && xGap <= w + 4.0) {
            paintDiscontinuityDivider(
              canvas,
              x: xGap,
              topY: 6.0,
              bottomY: h - 18.0,
            );
          }
        }
      }
    }

    // Decluttered Unified X-Axis Lap Labels (`L*`, zero `*` partial suffix)
    paintAdaptiveLapLabels(
      canvas: canvas,
      size: size,
      splits: splits,
      layout: layout,
      yOffset: h - 14,
      xOffset: -projection.shiftPx,
      isZoomed: projection.isZoomed,
    );

    canvas.restore();

    // Fixed L / R axis anchors outside clip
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
  }

  @override
  bool shouldRepaint(covariant _SplitAsymmetryPainter oldDelegate) =>
      oldDelegate.splits != splits ||
      oldDelegate.projection.canvasWidth != projection.canvasWidth ||
      oldDelegate.projection.shiftPx != projection.shiftPx ||
      oldDelegate.projection.isZoomed != projection.isZoomed ||
      oldDelegate.projection.layout.barWidth != projection.layout.barWidth ||
      oldDelegate.projection.layout.gap != projection.layout.gap ||
      oldDelegate.isMobile != isMobile ||
      oldDelegate.hoveredIndex != hoveredIndex;
}
