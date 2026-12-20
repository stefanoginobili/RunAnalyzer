import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/chart_zoom_viewport.dart';
import '../../domain/models/explorer_metric.dart';
import '../../domain/models/raw_fit_activity.dart';
import '../../domain/models/sample_point.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../domain/services/explorer_track_service.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/chart_zoom_controls.dart';
import '../common/discontinuity_painter.dart';
import '../common/responsive.dart';
import '../common/section_card.dart';
import '../theme/lab_theme.dart';

/// Canonical dark-lab accent color for each of the 15 [ExplorerMetric] tracks (§16.3 & §18.3.5).
Color explorerMetricColor(
  ExplorerMetric metric, {
  bool isSoleGap = false,
}) {
  switch (metric) {
    case ExplorerMetric.pace:
      return const Color(0xFF0EA5E9);
    case ExplorerMetric.gap:
      return isSoleGap ? const Color(0xFF22D3EE) : const Color(0xFF38BDF8);
    case ExplorerMetric.grade:
      return const Color(0xFFA3E635);
    case ExplorerMetric.heartRate:
      return const Color(0xFFEF4444);
    case ExplorerMetric.efGap:
      return const Color(0xFFF472B6);
    case ExplorerMetric.power:
      return const Color(0xFFF59E0B);
    case ExplorerMetric.reGap:
      return const Color(0xFFFB923C);
    case ExplorerMetric.cadence:
      return const Color(0xFF6366F1);
    case ExplorerMetric.stepLength:
      return const Color(0xFF818CF8);
    case ExplorerMetric.gct:
      return const Color(0xFF8B5CF6);
    case ExplorerMetric.flightTime:
      return const Color(0xFFC084FC);
    case ExplorerMetric.legStiffness:
      return const Color(0xFF10B981);
    case ExplorerMetric.verticalOscillation:
      return const Color(0xFF34D399);
    case ExplorerMetric.gctBalance:
      return const Color(0xFF2DD4BF);
    case ExplorerMetric.hipDrivePercent:
      return const Color(0xFF14B8A6);
  }
}

class SynchronizedExplorerChart extends StatefulWidget {
  final AnalyzedActivity activity;
  final AppController controller;
  final List<ExplorerMetric>? initialTracks;

  const SynchronizedExplorerChart({
    super.key,
    required this.activity,
    required this.controller,
    this.initialTracks,
  });

  @override
  State<SynchronizedExplorerChart> createState() =>
      _SynchronizedExplorerChartState();
}

class _SynchronizedExplorerChartState extends State<SynchronizedExplorerChart> {
  static const ExplorerTrackService _service = ExplorerTrackService();

  late Map<ExplorerMetric, ExplorerTrackAvailability> _availability;
  late List<ExplorerMetric> _activeTracks;
  late ExplorerRenderPlan _renderPlan;
  late bool _cachedUseSmoothed;

  ChartZoomViewport1D _viewport = ChartZoomViewport1D.identity;
  ChartZoomViewport1D? _panStartViewport;
  double? _panStartFocalDx;
  double? _pinchBaseZoom;
  double? _pinchAnchorGlobalNorm;

  @override
  void initState() {
    super.initState();
    _availability = _service.resolveAvailability(widget.activity);
    _activeTracks = widget.initialTracks != null
        ? _service.reconcileSelection(
            widget.initialTracks!,
            _availability,
            fallbackIfEmpty: false,
          )
        : _service.defaultTracksFor(_availability);
    _cachedUseSmoothed = widget.controller.useSmoothedStream;
    _rebuildPlan();
  }

  @override
  void didUpdateWidget(covariant SynchronizedExplorerChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.activity, oldWidget.activity)) {
      _availability = _service.resolveAvailability(widget.activity);
      final bool isNewFile = !identical(
        widget.activity.rawActivity,
        oldWidget.activity.rawActivity,
      );
      _activeTracks = isNewFile
          ? _service.defaultTracksFor(_availability)
          : _service.reconcileSelection(
              _activeTracks,
              _availability,
              fallbackIfEmpty: false,
            );
      _cachedUseSmoothed = widget.controller.useSmoothedStream;
      _rebuildPlan();

      _viewport = ChartZoomViewport1D.identity;
      _clearGestureModes();
      final hovered = widget.controller.hoveredSampleIndex;
      final newLen = widget.activity.activeSamples.length;
      if (hovered != null && (newLen == 0 || hovered >= newLen)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.controller.setHoveredIndex(null);
          }
        });
      }
    } else if (_cachedUseSmoothed != widget.controller.useSmoothedStream) {
      _cachedUseSmoothed = widget.controller.useSmoothedStream;
      _rebuildPlan();
    }
  }

  void _rebuildPlan() {
    _renderPlan = _service.buildRenderPlan(
      activity: widget.activity,
      activeTracks: _activeTracks,
      useSmoothed: _cachedUseSmoothed,
      availability: _availability,
    );
  }

  void _ensurePlanFreshForController() {
    final useSmoothed = widget.controller.useSmoothedStream;
    if (_cachedUseSmoothed != useSmoothed) {
      _cachedUseSmoothed = useSmoothed;
      _rebuildPlan();
    }
  }

  void _toggleTrack(ExplorerMetric metric) {
    final next = _service.toggleTrackFifo(_activeTracks, metric, _availability);
    if (listEquals(next, _activeTracks)) return;
    setState(() {
      _activeTracks = next;
      _cachedUseSmoothed = widget.controller.useSmoothedStream;
      _rebuildPlan();
    });
  }

  void _clearGestureModes() {
    _panStartViewport = null;
    _panStartFocalDx = null;
    _pinchBaseZoom = null;
    _pinchAnchorGlobalNorm = null;
  }

  int? _sampleIndexFromLocalDx(double dx, double width, int sampleCount) {
    if (sampleCount <= 0 || width <= 0.0) return null;
    if (sampleCount == 1) return 0;
    final viewportFraction = (dx / width).clamp(0.0, 1.0);
    final globalFraction = _viewport.fromViewportFraction(viewportFraction);
    return (globalFraction * (sampleCount - 1))
        .round()
        .clamp(0, sampleCount - 1);
  }

  void _updateScrubFromLocalDx(double dx, double width, int sampleCount) {
    final sampleIdx = _sampleIndexFromLocalDx(dx, width, sampleCount);
    if (sampleIdx == null) return;
    widget.controller.setHoveredIndex(sampleIdx);
  }

  void _handleDesktopCanvasTapUp(
    TapUpDetails details,
    double width,
    AnalyzedActivity act,
    List<SamplePoint> active,
  ) {
    final sampleIdx = _sampleIndexFromLocalDx(
      details.localPosition.dx,
      width,
      active.length,
    );
    if (sampleIdx == null) return;
    widget.controller.setHoveredIndex(sampleIdx);
    final lapIdx = active[sampleIdx].lapIndex;
    if (act.includedLaps.any((l) => l.lapIndex == lapIdx)) {
      widget.controller.openLapInspector(lapIdx);
    }
  }

  void _handlePinchStart(ScaleStartDetails details, double width) {
    _clearGestureModes();
    _pinchBaseZoom = _viewport.zoom;
    final localFrac =
        width > 0.0 ? (details.localFocalPoint.dx / width).clamp(0.0, 1.0) : 0.5;
    _pinchAnchorGlobalNorm = _viewport.fromViewportFraction(localFrac);
  }

  void _handlePinchUpdate(ScaleUpdateDetails details, double width) {
    if (width <= 0.0) return;
    _pinchBaseZoom ??= _viewport.zoom;
    final focalFrac = (details.localFocalPoint.dx / width).clamp(0.0, 1.0);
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

  @override
  Widget build(BuildContext context) {
    final act = widget.activity;
    final active = act.activeSamples;
    if (active.isEmpty) {
      return const SizedBox.shrink();
    }

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        _ensurePlanFreshForController();
        final plan = _renderPlan;
        final s = AppStrings.of(widget.controller.locale);
        final isMobile = Responsive.isMobile(context);
        final useTouch = Responsive.useTouchSheets(context);
        final chartHeight = isMobile ? 230.0 : 280.0;

        final hoveredIdx = widget.controller.hoveredSampleIndex;
        final sampleIdx =
            (hoveredIdx != null && hoveredIdx >= 0 && hoveredIdx < active.length)
                ? hoveredIdx
                : active.length - 1;
        final hoveredSample = active[sampleIdx];

        const guideBuilder = ChartReadingGuideBuilder();
        final guide = guideBuilder.buildGuide(
          chartId: 'chart1_explorer',
          profile: widget.controller.activeProfile,
          runType: widget.controller.activeRunType,
          locale: widget.controller.locale,
          isHillyCourse: act.isHillyCourse,
          runTypeMode: act.runTypeMode,
          distinctActiveRunTypes: act.distinctActiveLapRunTypes,
        );

        final isSoleGap = plan.activeTracks.length == 1 &&
            plan.activeTracks.first == ExplorerMetric.gap;

        return SectionCard(
          title: s.chart1Title,
          subtitle: s.chart1Subtitle,
          tierBadge: 'TIER 2 • CHART 1',
          readingGuide: guide,
          locale: widget.controller.locale,
          trailing: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // X-Axis Toggle
              OutlinedButton(
                onPressed: () => widget.controller
                    .toggleXAxis(!widget.controller.useDistanceXAxis),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: const BorderSide(color: LabTheme.border),
                ),
                child: Text(
                  widget.controller.useDistanceXAxis
                      ? 'X: ${s.distanceAxis}'
                      : 'X: ${s.timeAxis}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: LabTheme.textSecondary,
                  ),
                ),
              ),
              // Smoothing Toggle
              OutlinedButton(
                onPressed: () => widget.controller
                    .toggleSmoothing(!widget.controller.useSmoothedStream),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide(
                    color: widget.controller.useSmoothedStream
                        ? LabTheme.primaryCyan
                        : LabTheme.border,
                  ),
                ),
                child: Text(
                  widget.controller.useSmoothedStream
                      ? '${s.smoothedStream} (15s)'
                      : s.rawStream,
                  style: TextStyle(
                    fontSize: 11,
                    color: widget.controller.useSmoothedStream
                        ? LabTheme.primaryCyan
                        : LabTheme.textSecondary,
                    fontWeight: widget.controller.useSmoothedStream
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 14-Chip Pure Individual Track Selector + Max-2 Badge (Strictly NO Preset Bar)
              Wrap(
                key: const ValueKey('chart1_track_chips_wrap'),
                spacing: 6,
                runSpacing: 5,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final metric in ExplorerMetric.values)
                    _buildTrackChip(
                      s,
                      metric: metric,
                      plan: plan,
                      isSoleGap: isSoleGap,
                      isMobile: isMobile,
                    ),
                  _buildMaxTwoBadge(s),
                ],
              ),

              if (plan.isUnifiedPaceGap ||
                  useTouch ||
                  act.includedLaps.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (plan.isUnifiedPaceGap) _buildUnifiedAxisPill(s),
                    if (useTouch)
                      Text(
                        s.explorerTouchInspectHint,
                        key: const ValueKey('chart1_touch_hint'),
                        style: const TextStyle(
                          color: LabTheme.textMuted,
                          fontSize: 10,
                          fontStyle: FontStyle.italic,
                        ),
                      )
                    else if (act.includedLaps.isNotEmpty)
                      Text(
                        s.explorerDesktopInspectHint,
                        key: const ValueKey('chart1_desktop_inspect_hint'),
                        style: const TextStyle(
                          color: LabTheme.textMuted,
                          fontSize: 10,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 8),

              // Unified MouseRegion over Readout Strip + Plot Canvas so moving
              // from a hovered lap up to the "Inspect Lap" CTA never resets hover.
              MouseRegion(
                hitTestBehavior: HitTestBehavior.opaque,
                onExit: (_) {
                  if (!useTouch) {
                    widget.controller.setHoveredIndex(null);
                  }
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Fixed-Height Dynamic Scrub Readout Strip
                    _buildScrubReadoutStrip(
                      s: s,
                      act: act,
                      plan: plan,
                      hoveredSample: hoveredSample,
                      sampleIdx: sampleIdx,
                      isSoleGap: isSoleGap,
                      isMobile: isMobile,
                      useTouch: useTouch,
                    ),
                    const SizedBox(height: 8),

                    // Plot Canvas + Zero-Track Overlay Hint
                    SizedBox(
                      height: chartHeight,
                      child: Stack(
                        children: [
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              final isCompactWidth = width < 600.0;
                              final gestures = <Type, GestureRecognizerFactory>{
                                ChartSinglePointerHorizontalDragGestureRecognizer:
                                    GestureRecognizerFactoryWithHandlers<
                                        ChartSinglePointerHorizontalDragGestureRecognizer>(
                                  () =>
                                      ChartSinglePointerHorizontalDragGestureRecognizer(
                                    debugOwner: this,
                                  ),
                                  (ChartSinglePointerHorizontalDragGestureRecognizer
                                      inst) {
                                    inst.onStart = (d) {
                                      if (_viewport.isZoomed) {
                                        _panStartViewport = _viewport;
                                        _panStartFocalDx = d.localPosition.dx;
                                      } else {
                                        _updateScrubFromLocalDx(
                                          d.localPosition.dx,
                                          width,
                                          active.length,
                                        );
                                      }
                                    };
                                    inst.onUpdate = (d) {
                                      if (_viewport.isZoomed &&
                                          _panStartViewport != null &&
                                          _panStartFocalDx != null &&
                                          width > 0.0) {
                                        final deltaFrac = (d.localPosition.dx -
                                                _panStartFocalDx!) /
                                            width;
                                        final next = _panStartViewport!
                                            .panByNormalizedDelta(deltaFrac);
                                        if (next != _viewport) {
                                          setState(() => _viewport = next);
                                        }
                                      } else {
                                        _updateScrubFromLocalDx(
                                          d.localPosition.dx,
                                          width,
                                          active.length,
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
                                  () => ChartPinchScaleGestureRecognizer(
                                    debugOwner: this,
                                  ),
                                  (ChartPinchScaleGestureRecognizer inst) {
                                    inst.onStart =
                                        (d) => _handlePinchStart(d, width);
                                    inst.onUpdate =
                                        (d) => _handlePinchUpdate(d, width);
                                    inst.onEnd = (_) => _clearGestureModes();
                                  },
                                ),
                                TapGestureRecognizer:
                                    GestureRecognizerFactoryWithHandlers<
                                        TapGestureRecognizer>(
                                  () => TapGestureRecognizer(debugOwner: this),
                                  (TapGestureRecognizer inst) {
                                    inst.onTapDown = (d) =>
                                        _updateScrubFromLocalDx(
                                          d.localPosition.dx,
                                          width,
                                          active.length,
                                        );
                                    inst.onTapUp = useTouch
                                        ? null
                                        : (d) => _handleDesktopCanvasTapUp(
                                              d,
                                              width,
                                              act,
                                              active,
                                            );
                                  },
                                ),
                              };

                              return Listener(
                                onPointerSignal: (e) {
                                  handleChartZoomPointerSignal(
                                    event: e,
                                    currentZoom: _viewport.zoom,
                                    plotBounds: Rect.fromLTWH(
                                      0.0,
                                      0.0,
                                      width,
                                      chartHeight,
                                    ),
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
                                      : (!useTouch &&
                                              act.includedLaps.isNotEmpty
                                          ? SystemMouseCursors.click
                                          : MouseCursor.defer),
                                  onHover: (e) => _updateScrubFromLocalDx(
                                    e.localPosition.dx,
                                    width,
                                    active.length,
                                  ),
                                  child: RawGestureDetector(
                                    key: const ValueKey(
                                      'chart1_touch_scrub_area',
                                    ),
                                    behavior: HitTestBehavior.opaque,
                                    gestures: gestures,
                                    child: RepaintBoundary(
                                      child: CustomPaint(
                                        size: Size(width, chartHeight),
                                        painter: _ExplorerChartPainter(
                                          activeSamples: active,
                                          includedLaps:
                                              act.includedLapSummaries,
                                          renderPlan: plan,
                                          strings: s,
                                          hoveredIdx: hoveredIdx,
                                          inspectedLapIndex: widget
                                              .controller.inspectedLapIndex,
                                          useTouch: useTouch,
                                          isCompactWidth: isCompactWidth,
                                          viewport: _viewport,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          if (plan.activeTracks.isEmpty)
                            Center(
                              child: IgnorePointer(
                                child: Container(
                                  key: const ValueKey(
                                    'chart1_empty_tracks_hint',
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        LabTheme.cardSurface.withOpacity(0.90),
                                    borderRadius: BorderRadius.circular(999),
                                    border:
                                        Border.all(color: LabTheme.borderLight),
                                  ),
                                  child: Text(
                                    s.explorerEmptyTracksHint,
                                    style: const TextStyle(
                                      color: LabTheme.textSecondary,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              ChartZoomViewportBar(
                indicatorKey: const ValueKey('chart1_viewport_indicator'),
                isZoomed: _viewport.isZoomed,
                startFraction: _viewport.clampedViewStart,
                widthFraction: _viewport.visibleSpan,
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: ChartZoomToolbar(
                  keyPrefix: 'chart1',
                  zoom: _viewport.zoom,
                  locale: widget.controller.locale,
                  compact: isMobile,
                  onZoomIn: () =>
                      setState(() => _viewport = _viewport.zoomIn()),
                  onZoomOut: () =>
                      setState(() => _viewport = _viewport.zoomOut()),
                  onReset: () => setState(() => _viewport = _viewport.reset()),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTrackChip(
    AppStrings s, {
    required ExplorerMetric metric,
    required ExplorerRenderPlan plan,
    required bool isSoleGap,
    required bool isMobile,
  }) {
    final avail = _availability[metric];
    final isAvailable = avail?.isAvailable ?? false;
    final missingElev = avail?.missingElevation ?? false;
    final isLeft = plan.leftSeries?.metric == metric;
    final isRight = plan.rightSeries?.metric == metric;
    final isSelected = isLeft || isRight;
    final color = explorerMetricColor(metric, isSoleGap: isSoleGap);
    final label = s.explorerTrackLabel(metric);

    final Widget swatch;
    if (isLeft) {
      swatch = Container(
        width: 12,
        height: 2.5,
        margin: const EdgeInsets.only(right: 5),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(1),
        ),
      );
    } else if (isRight) {
      swatch = Container(
        width: 12,
        height: 2.5,
        margin: const EdgeInsets.only(right: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(width: 4.5, height: 2.0, color: color),
            Container(width: 4.5, height: 2.0, color: color),
          ],
        ),
      );
    } else {
      swatch = Container(
        width: 6,
        height: 6,
        margin: const EdgeInsets.only(right: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(isAvailable ? 0.80 : 0.45),
          shape: BoxShape.circle,
        ),
      );
    }

    final chipBody = MouseRegion(
      cursor: isAvailable ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        key: ValueKey('chart1_track_chip_${metric.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: isAvailable ? () => _toggleTrack(metric) : null,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 7.5 : 8.5,
            vertical: isMobile ? 4.5 : 5.0,
          ),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.16) : LabTheme.background,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isSelected ? color.withOpacity(0.85) : LabTheme.border,
              width: isLeft ? 1.3 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              swatch,
              Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? color
                      : (isAvailable
                          ? LabTheme.textSecondary
                          : LabTheme.textMuted),
                  fontSize: isMobile ? 10.0 : 10.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!isAvailable) {
      return Tooltip(
        message: missingElev
            ? s.explorerRequiresElevationTooltip
            : (metric == ExplorerMetric.hipDrivePercent
                ? s.propulsionNoRdMsg
                : s.explorerSensorUnavailable),
        child: Opacity(opacity: 0.38, child: chipBody),
      );
    }
    return chipBody;
  }

  Widget _buildMaxTwoBadge(AppStrings s) {
    return Container(
      key: const ValueKey('chart1_max_two_hint'),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: LabTheme.border),
      ),
      child: Text(
        s.explorerMaxTwoHint,
        style: const TextStyle(
          color: LabTheme.textMuted,
          fontSize: 9.8,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildUnifiedAxisPill(AppStrings s) {
    return Container(
      key: const ValueKey('chart1_unified_pace_gap_pill'),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: const Color(0xFF0EA5E9).withOpacity(0.12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: const Color(0xFF38BDF8).withOpacity(0.55),
          width: 0.8,
        ),
      ),
      child: Text(
        s.explorerUnifiedPaceGapHint,
        style: const TextStyle(
          color: Color(0xFF38BDF8),
          fontSize: 9.8,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildScrubReadoutStrip({
    required AppStrings s,
    required AnalyzedActivity act,
    required ExplorerRenderPlan plan,
    required SamplePoint hoveredSample,
    required int sampleIdx,
    required bool isSoleGap,
    required bool isMobile,
    required bool useTouch,
  }) {
    final lapPhaseByIndex = <int, LapPhase>{
      for (final lap in act.editableLaps) lap.lapIndex: lap.phase,
    };
    final hoveredLapIdx = hoveredSample.lapIndex;
    final canInspectHoveredLap =
        act.includedLaps.any((l) => l.lapIndex == hoveredLapIdx);
    final isHoveredLapInspected =
        widget.controller.inspectedLapIndex == hoveredLapIdx;

    final hoveredPhase = lapPhaseByIndex[hoveredLapIdx];
    final hoveredPhaseLabel = hoveredPhase != null
        ? (s.lapPhaseLabel(hoveredPhase) ?? s.phaseChipUnstructured)
        : s.phaseChipUnstructured;
    String? hoveredRunTypeCode;
    if (act.isPerLapMode) {
      for (final sp in act.includedLapSummaries) {
        if ((sp.originalLapIndex ?? sp.splitIndex) == hoveredLapIdx) {
          hoveredRunTypeCode =
              sp.effectiveRunType?.shortLabel(widget.controller.locale);
          break;
        }
      }
      hoveredRunTypeCode ??= act.autoDetectedLapRunTypes[hoveredLapIdx]
          ?.shortLabel(widget.controller.locale);
    }
    final lapIdentity = hoveredRunTypeCode != null
        ? 'Lap $hoveredLapIdx ($hoveredPhaseLabel • $hoveredRunTypeCode)'
        : 'Lap $hoveredLapIdx ($hoveredPhaseLabel)';
    final analyzedCoordStr = widget.controller.useDistanceXAxis
        ? '${(hoveredSample.filteredDistanceM / 1000.0).toStringAsFixed(2)} km'
        : _formatMmSs(hoveredSample.filteredElapsedSec);
    final bool hasRawOffset =
        (hoveredSample.rawDistanceM - hoveredSample.filteredDistanceM).abs() >
            5.0;
    final String dualCursorStr = hasRawOffset
        ? '$lapIdentity • $analyzedCoordStr (${s.chartCrosshairRawCoord((hoveredSample.rawDistanceM / 1000.0).toStringAsFixed(2))})'
        : '$lapIdentity • $analyzedCoordStr';

    final hasValidElev = plan.elevationBounds.hasValidElevation;
    final gradeVal = hoveredSample.gradePercent.clamp(
      ExplorerTrackService.minGradePercent,
      ExplorerTrackService.maxGradePercent,
    );
    final gradeSign = gradeVal >= 0.0 ? '+' : '';

    final metricTokens = <Widget>[
      if (hasValidElev)
        _readoutMetricToken(
          label: s.lapInspectorReadoutAlt,
          value: '${hoveredSample.altitudeM.toStringAsFixed(1)} m',
          color: const Color(0xFF94A3B8),
        ),
      if (plan.activeTracks.isEmpty && hasValidElev)
        _readoutMetricToken(
          label: s.explorerTrackGrade,
          value: '$gradeSign${gradeVal.toStringAsFixed(1)}%',
          color: explorerMetricColor(ExplorerMetric.grade),
        ),
      if (plan.leftSeries != null)
        _readoutMetricToken(
          label: s.explorerTrackLabel(plan.leftSeries!.metric),
          value: plan.leftSeries!.metric == ExplorerMetric.hipDrivePercent
              ? s.propulsionScrubReadout(
                  sampleIdx < plan.leftSeries!.values.length
                      ? plan.leftSeries!.values[sampleIdx]
                      : null,
                )
              : _service.formatValue(
                  plan.leftSeries!.metric,
                  sampleIdx < plan.leftSeries!.values.length
                      ? plan.leftSeries!.values[sampleIdx]
                      : null,
                ),
          color: explorerMetricColor(
            plan.leftSeries!.metric,
            isSoleGap: isSoleGap,
          ),
        ),
      if (plan.rightSeries != null)
        _readoutMetricToken(
          label: s.explorerTrackLabel(plan.rightSeries!.metric),
          value: plan.rightSeries!.metric == ExplorerMetric.hipDrivePercent
              ? s.propulsionScrubReadout(
                  sampleIdx < plan.rightSeries!.values.length
                      ? plan.rightSeries!.values[sampleIdx]
                      : null,
                )
              : _service.formatValue(
                  plan.rightSeries!.metric,
                  sampleIdx < plan.rightSeries!.values.length
                      ? plan.rightSeries!.values[sampleIdx]
                      : null,
                ),
          color: explorerMetricColor(plan.rightSeries!.metric),
        ),
    ];

    final inspectBtn = canInspectHoveredLap
        ? _buildInspectLapButton(
            s: s,
            lapIndex: hoveredLapIdx,
            isInspected: isHoveredLapInspected,
            isMobile: isMobile,
            useTouch: useTouch,
          )
        : null;

    return Container(
      key: const ValueKey('chart1_scrub_readout'),
      alignment: Alignment.centerLeft,
      constraints: BoxConstraints(minHeight: isMobile ? 64.0 : 40.0),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 14,
        vertical: isMobile ? 6 : 6,
      ),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.border),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        dualCursorStr,
                        key: const ValueKey('chart1_crosshair_coord'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: LabTheme.primaryCyan,
                          fontSize: 11.2,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    if (inspectBtn != null) ...[
                      const SizedBox(width: 8),
                      inspectBtn,
                    ],
                  ],
                ),
                if (metricTokens.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: metricTokens,
                  ),
                ],
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 14,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              dualCursorStr,
                              key: const ValueKey('chart1_crosshair_coord'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: LabTheme.primaryCyan,
                                fontSize: 11.2,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                      ...metricTokens,
                    ],
                  ),
                ),
                if (inspectBtn != null) ...[
                  const SizedBox(width: 10),
                  inspectBtn,
                ],
              ],
            ),
    );
  }

  Widget _buildInspectLapButton({
    required AppStrings s,
    required int lapIndex,
    required bool isInspected,
    required bool isMobile,
    required bool useTouch,
  }) {
    final fullLabel = s.explorerInspectLapBtn(lapIndex);
    final visibleLabel =
        isMobile ? s.explorerInspectLapShortBtn(lapIndex) : fullLabel;

    return Tooltip(
      message: s.lapInspectorOpenTooltip,
      child: Semantics(
        button: true,
        label: fullLabel,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: const ValueKey('chart1_inspect_lap_btn'),
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.controller.openLapInspector(lapIndex),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: useTouch || isMobile ? 32.0 : 28.0,
              ),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 8 : 9,
                  vertical: isMobile ? 5 : 4,
                ),
                decoration: BoxDecoration(
                  color: LabTheme.primaryCyan.withOpacity(
                    isInspected ? 0.22 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: LabTheme.primaryCyan.withOpacity(
                      isInspected ? 0.90 : 0.55,
                    ),
                    width: 1.0,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.map_outlined,
                      size: 13.5,
                      color: LabTheme.primaryCyan,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      visibleLabel,
                      style: TextStyle(
                        color: LabTheme.primaryCyan,
                        fontSize: isMobile ? 10.5 : 10.8,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (isMobile) ...[
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.chevron_right,
                        size: 13.5,
                        color: LabTheme.primaryCyan,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _readoutMetricToken({
    required String label,
    required String value,
    required Color color,
  }) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(
          fontSize: 11.2,
          fontFamily: 'Roboto',
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        children: [
          TextSpan(
            text: '$label ',
            style: const TextStyle(
              color: LabTheme.textMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  static String _formatMmSs(double sec) {
    final total = math.max(0, sec.round());
    final m = total ~/ 60;
    final rem = total % 60;
    return '${m.toString().padLeft(2, '0')}:${rem.toString().padLeft(2, '0')}';
  }
}

class _ExplorerChartPainter extends CustomPainter {
  static const ExplorerTrackService _service = ExplorerTrackService();

  final List<SamplePoint> activeSamples;
  final List<SplitSummary> includedLaps;
  final ExplorerRenderPlan renderPlan;
  final AppStrings strings;
  final int? hoveredIdx;
  final int? inspectedLapIndex;
  final bool useTouch;
  final bool isCompactWidth;
  final ChartZoomViewport1D viewport;

  _ExplorerChartPainter({
    required this.activeSamples,
    required this.includedLaps,
    required this.renderPlan,
    required this.strings,
    this.hoveredIdx,
    this.inspectedLapIndex,
    required this.useTouch,
    required this.isCompactWidth,
    this.viewport = ChartZoomViewport1D.identity,
  });

  double _xForIndex(int idx, int n, double w) {
    final globalFrac = n > 1 ? idx / (n - 1) : 0.0;
    return viewport.toViewportFraction(globalFrac) * w;
  }

  static double _yForValue(
    double value,
    ExplorerAxisBounds bounds,
    double traceTop,
    double traceH,
  ) {
    final norm = ((value - bounds.min) / bounds.range).clamp(0.0, 1.0);
    return bounds.isInverted
        ? traceTop + norm * traceH
        : traceTop + (1.0 - norm) * traceH;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (activeSamples.isEmpty) return;

    final w = size.width;
    final h = size.height;
    final n = activeSamples.length;
    const double traceTop = 34.0;
    final double traceBottom = math.max(traceTop + 20.0, h - 22.0);
    final double traceH = traceBottom - traceTop;

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, h));

    // Background Grid
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.40)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 4; i++) {
      final y = (h / 5) * i;
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }
    for (int i = 1; i <= 6; i++) {
      final x = (w / 7) * i;
      canvas.drawLine(Offset(x, 0), Offset(x, h), gridPaint);
    }

    // 1. Passive Shaded Elevation Backdrop (12.0 m min floor, hard segmentId breaks)
    _drawElevationBackdrop(canvas, w, h, n);

    // 1a. Hovered & Inspected Lap Highlight Bands (runs even for 1-lap runs)
    _drawLapHighlightBands(canvas, size);

    // 1b. Lap Dividers (Faint Dashed vs Double-Line ║ Discontinuity)
    final double leftHeaderWidth = _measureAxisHeaderWidth(
      renderPlan.leftSeries?.metric,
      renderPlan.leftAxisBounds,
    );
    final double rightHeaderWidth = _measureAxisHeaderWidth(
      renderPlan.rightSeries?.metric,
      renderPlan.rightAxisBounds,
    );
    _drawLapBoundaryDividers(
      canvas,
      size,
      leftHeaderWidth: leftHeaderWidth,
      rightHeaderWidth: rightHeaderWidth,
    );

    final bool isSoleGap = renderPlan.activeTracks.length == 1 &&
        renderPlan.activeTracks.first == ExplorerMetric.gap;

    // 2. Reference Guardrails (50.0% GCT Balance Symmetry & 0.0% Flat-Terrain Grade)
    if (renderPlan.leftSeries != null && renderPlan.leftAxisBounds != null) {
      _drawReferenceLinesForAxis(
        canvas: canvas,
        w: w,
        traceTop: traceTop,
        traceH: traceH,
        metric: renderPlan.leftSeries!.metric,
        bounds: renderPlan.leftAxisBounds!,
        isLeftSide: true,
        isSoleGap: isSoleGap,
      );
    }
    if (renderPlan.rightSeries != null && renderPlan.rightAxisBounds != null) {
      _drawReferenceLinesForAxis(
        canvas: canvas,
        w: w,
        traceTop: traceTop,
        traceH: traceH,
        metric: renderPlan.rightSeries!.metric,
        bounds: renderPlan.rightAxisBounds!,
        isLeftSide: false,
        isSoleGap: false,
      );
    }

    // 3. Secondary Trace (Right / Dashed [5, 3] 1.8 px, or GAP 2.0 px #38BDF8 in unified mode)
    if (renderPlan.rightSeries != null) {
      final rSeries = renderPlan.rightSeries!;
      final rColor = explorerMetricColor(rSeries.metric);
      _drawSeriesTrace(
        canvas: canvas,
        w: w,
        n: n,
        traceTop: traceTop,
        traceH: traceH,
        series: rSeries,
        color: rColor,
        strokeWidth: renderPlan.isUnifiedPaceGap ? 2.0 : 1.8,
        dashed: true,
      );
    }

    // 4. Primary Trace (Left / Solid 2.0 px)
    if (renderPlan.leftSeries != null) {
      final lSeries = renderPlan.leftSeries!;
      final lColor = explorerMetricColor(
        lSeries.metric,
        isSoleGap: isSoleGap,
      );
      _drawSeriesTrace(
        canvas: canvas,
        w: w,
        n: n,
        traceTop: traceTop,
        traceH: traceH,
        series: lSeries,
        color: lColor,
        strokeWidth: 2.0,
        dashed: false,
      );
    }

    // 5. Crosshair Line & Point Markers
    if (hoveredIdx != null && hoveredIdx! >= 0 && hoveredIdx! < n) {
      final idx = hoveredIdx!;
      final hx = _xForIndex(idx, n, w);
      if (hx >= -1.0 && hx <= w + 1.0) {
        canvas.drawLine(
          Offset(hx, 0),
          Offset(hx, h),
          Paint()
            ..color = LabTheme.textPrimary.withOpacity(0.80)
            ..strokeWidth = 1.2
            ..style = PaintingStyle.stroke,
        );

        _drawHoverMarker(
          canvas: canvas,
          hx: hx,
          idx: idx,
          series: renderPlan.leftSeries,
          color: renderPlan.leftSeries != null
              ? explorerMetricColor(
                  renderPlan.leftSeries!.metric,
                  isSoleGap: isSoleGap,
                )
              : LabTheme.primaryCyan,
          traceTop: traceTop,
          traceH: traceH,
        );
        _drawHoverMarker(
          canvas: canvas,
          hx: hx,
          idx: idx,
          series: renderPlan.rightSeries,
          color: renderPlan.rightSeries != null
              ? explorerMetricColor(renderPlan.rightSeries!.metric)
              : LabTheme.primaryCyan,
          traceTop: traceTop,
          traceH: traceH,
        );
      }
    }

    canvas.restore();

    // 6. Color-Coded Left & Right Y-Axis Ticks, Unit Headers & Reference Pills (above traces)
    _drawAxisHeadersAndTicks(
      canvas: canvas,
      size: size,
      traceTop: traceTop,
      traceBottom: traceBottom,
      isSoleGap: isSoleGap,
    );
    if (renderPlan.leftSeries != null && renderPlan.leftAxisBounds != null) {
      _drawReferenceLabelsForAxis(
        canvas: canvas,
        w: w,
        traceTop: traceTop,
        traceH: traceH,
        metric: renderPlan.leftSeries!.metric,
        bounds: renderPlan.leftAxisBounds!,
        isLeftSide: true,
        isSoleGap: isSoleGap,
      );
    }
    if (renderPlan.rightSeries != null && renderPlan.rightAxisBounds != null) {
      _drawReferenceLabelsForAxis(
        canvas: canvas,
        w: w,
        traceTop: traceTop,
        traceH: traceH,
        metric: renderPlan.rightSeries!.metric,
        bounds: renderPlan.rightAxisBounds!,
        isLeftSide: false,
        isSoleGap: false,
      );
    }
  }

  void _drawElevationBackdrop(Canvas canvas, double w, double h, int n) {
    final elevBounds = renderPlan.elevationBounds;
    if (!elevBounds.hasValidElevation) {
      final baseY = h - 2.0;
      canvas.drawRect(
        Rect.fromLTRB(0, baseY, w, h),
        Paint()..color = const Color(0xFF64748B).withOpacity(0.14),
      );
      canvas.drawLine(
        Offset(0, baseY),
        Offset(w, baseY),
        Paint()
          ..color = const Color(0xFF94A3B8).withOpacity(0.35)
          ..strokeWidth = 1.0,
      );
      return;
    }

    final elevFillPath = Path();
    final elevStrokePath = Path();
    int blockStart = 0;
    while (blockStart < n) {
      final segId = activeSamples[blockStart].segmentId;
      int blockEnd = blockStart;
      while (blockEnd + 1 < n &&
          activeSamples[blockEnd + 1].segmentId == segId) {
        blockEnd++;
      }

      final startX = _xForIndex(blockStart, n, w);
      final endX = _xForIndex(blockEnd, n, w);
      elevFillPath.moveTo(startX, h);
      for (int i = blockStart; i <= blockEnd; i++) {
        final x = _xForIndex(i, n, w);
        final normAlt = ((activeSamples[i].altitudeM - elevBounds.minM) /
                elevBounds.spanM)
            .clamp(0.0, 1.0);
        final y = h - (normAlt * (h * 0.28));
        elevFillPath.lineTo(x, y);
        if (i == blockStart) {
          elevStrokePath.moveTo(x, y);
        } else {
          elevStrokePath.lineTo(x, y);
        }
      }
      elevFillPath.lineTo(endX, h);
      elevFillPath.close();
      blockStart = blockEnd + 1;
    }

    canvas.drawPath(
      elevFillPath,
      Paint()
        ..color = const Color(0xFF64748B).withOpacity(0.20)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      elevStrokePath,
      Paint()
        ..color = const Color(0xFF94A3B8).withOpacity(0.75)
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke,
    );
  }

  void _drawReferenceLinesForAxis({
    required Canvas canvas,
    required double w,
    required double traceTop,
    required double traceH,
    required ExplorerMetric metric,
    required ExplorerAxisBounds bounds,
    required bool isLeftSide,
    required bool isSoleGap,
  }) {
    if (bounds.showSymmetryRef50) {
      final color = explorerMetricColor(metric, isSoleGap: isSoleGap);
      final y50 = _yForValue(50.0, bounds, traceTop, traceH);
      _drawHorizontalDashedRef(
        canvas: canvas,
        w: w,
        y: y50,
        dash: 5.0,
        gap: 4.0,
        color: color.withOpacity(0.55),
        strokeWidth: 1.2,
      );
    }

    if (bounds.showZeroRef) {
      final color = explorerMetricColor(metric, isSoleGap: isSoleGap);
      final y0 = _yForValue(0.0, bounds, traceTop, traceH);
      _drawHorizontalDashedRef(
        canvas: canvas,
        w: w,
        y: y0,
        dash: 4.0,
        gap: 4.0,
        color: color.withOpacity(0.40),
        strokeWidth: 1.0,
      );
    }
  }

  void _drawReferenceLabelsForAxis({
    required Canvas canvas,
    required double w,
    required double traceTop,
    required double traceH,
    required ExplorerMetric metric,
    required ExplorerAxisBounds bounds,
    required bool isLeftSide,
    required bool isSoleGap,
  }) {
    if (bounds.showSymmetryRef50) {
      final color = explorerMetricColor(metric, isSoleGap: isSoleGap);
      final y50 = _yForValue(50.0, bounds, traceTop, traceH);
      _paintRefTickLabel(
        canvas: canvas,
        text: '50.0%',
        color: color,
        y: y50,
        w: w,
        traceTop: traceTop,
        isLeftSide: isLeftSide,
      );
    }

    if (bounds.showZeroRef) {
      final color = explorerMetricColor(metric, isSoleGap: isSoleGap);
      final y0 = _yForValue(0.0, bounds, traceTop, traceH);
      _paintRefTickLabel(
        canvas: canvas,
        text: '0%',
        color: color,
        y: y0,
        w: w,
        traceTop: traceTop,
        isLeftSide: isLeftSide,
      );
    }
  }

  static void _drawHorizontalDashedRef({
    required Canvas canvas,
    required double w,
    required double y,
    required double dash,
    required double gap,
    required Color color,
    required double strokeWidth,
  }) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth;
    double dx = 0.0;
    while (dx < w) {
      canvas.drawLine(
        Offset(dx, y),
        Offset(math.min(w, dx + dash), y),
        paint,
      );
      dx += dash + gap;
    }
  }

  static void _paintRefTickLabel({
    required Canvas canvas,
    required String text,
    required Color color,
    required double y,
    required double w,
    required double traceTop,
    required bool isLeftSide,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 9.0,
          fontWeight: FontWeight.bold,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final labelY =
        (y - tp.height - 2.0 >= traceTop) ? y - tp.height - 2.0 : y + 3.0;
    final labelX = isLeftSide ? 8.0 : (w - tp.width - 8.0);
    final pillRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        labelX - 3.0,
        labelY - 1.0,
        tp.width + 6.0,
        tp.height + 2.0,
      ),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(
      pillRect,
      Paint()..color = LabTheme.cardSurface.withOpacity(0.88),
    );
    canvas.drawRRect(
      pillRect,
      Paint()
        ..color = color.withOpacity(0.45)
        ..strokeWidth = 0.7
        ..style = PaintingStyle.stroke,
    );
    tp.paint(canvas, Offset(labelX, labelY));
  }

  static void _paintPillText(Canvas canvas, TextPainter tp, Offset pos) {
    final pillRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        pos.dx - 3.0,
        pos.dy - 1.0,
        tp.width + 6.0,
        tp.height + 2.0,
      ),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(
      pillRect,
      Paint()..color = LabTheme.background.withOpacity(0.84),
    );
    tp.paint(canvas, pos);
  }

  void _drawSeriesTrace({
    required Canvas canvas,
    required double w,
    required int n,
    required double traceTop,
    required double traceH,
    required ExplorerResolvedSeries series,
    required Color color,
    required double strokeWidth,
    required bool dashed,
  }) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final segments = <List<Offset>>[];
    List<Offset>? current;
    int? prevSegId;

    for (int i = 0; i < n; i++) {
      final val = i < series.values.length ? series.values[i] : null;
      final segId = activeSamples[i].segmentId;
      if (val == null || !val.isFinite) {
        if (current != null && current.isNotEmpty) {
          segments.add(current);
        }
        current = null;
        prevSegId = segId;
        continue;
      }

      if (current != null && segId != prevSegId) {
        segments.add(current);
        current = null;
      }

      final pt = Offset(
        _xForIndex(i, n, w),
        _yForValue(val, series.bounds, traceTop, traceH),
      );
      current ??= <Offset>[];
      current.add(pt);
      prevSegId = segId;
    }
    if (current != null && current.isNotEmpty) {
      segments.add(current);
    }

    if (segments.isEmpty) return;

    if (!dashed) {
      final path = Path();
      for (final pts in segments) {
        if (pts.length == 1) {
          canvas.drawCircle(pts.first, 1.5, Paint()..color = color);
          continue;
        }
        path.moveTo(pts.first.dx, pts.first.dy);
        for (int i = 1; i < pts.length; i++) {
          path.lineTo(pts[i].dx, pts[i].dy);
        }
      }
      canvas.drawPath(path, paint);
    } else {
      final dashedPath = Path();
      for (final pts in segments) {
        if (pts.length == 1) {
          canvas.drawCircle(pts.first, 1.5, Paint()..color = color);
          continue;
        }
        _appendDashedPolyline(dashedPath, pts, dashPx: 5.0, gapPx: 3.0);
      }
      canvas.drawPath(dashedPath, paint);
    }
  }

  static void _appendDashedPolyline(
    Path path,
    List<Offset> pts, {
    required double dashPx,
    required double gapPx,
  }) {
    double carry = 0.0;
    bool drawDash = true;
    Offset a = pts.first;

    for (int i = 1; i < pts.length; i++) {
      final b = pts[i];
      final delta = b - a;
      final segLen = delta.distance;
      if (segLen < 0.4 && i < pts.length - 1) continue;
      if (segLen <= 1e-6) {
        a = b;
        continue;
      }
      final dir = delta / segLen;
      double walked = 0.0;
      while (walked < segLen) {
        final limit = drawDash ? dashPx : gapPx;
        final target = limit - carry;
        final step = math.min(target, segLen - walked);
        if (drawDash) {
          final p1 = a + dir * walked;
          final p2 = a + dir * (walked + step);
          path.moveTo(p1.dx, p1.dy);
          path.lineTo(p2.dx, p2.dy);
        }
        walked += step;
        carry += step;
        if (carry >= limit - 1e-6) {
          carry = 0.0;
          drawDash = !drawDash;
        }
      }
      a = b;
    }
  }

  void _drawHoverMarker({
    required Canvas canvas,
    required double hx,
    required int idx,
    required ExplorerResolvedSeries? series,
    required Color color,
    required double traceTop,
    required double traceH,
  }) {
    if (series == null || idx >= series.values.length) return;
    final val = series.values[idx];
    if (val == null || !val.isFinite) return;
    final hy = _yForValue(val, series.bounds, traceTop, traceH);
    canvas.drawCircle(Offset(hx, hy), 4.5, Paint()..color = color);
    canvas.drawCircle(
      Offset(hx, hy),
      4.5,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );
  }

  String _axisHeaderLabel(ExplorerMetric metric, ExplorerAxisBounds bounds) {
    if (bounds.isInverted) {
      return isCompactWidth
          ? strings.explorerInvertedPaceCueCompact
          : strings.explorerInvertedPaceCue;
    }
    return metric.unit;
  }

  double _measureAxisHeaderWidth(
    ExplorerMetric? metric,
    ExplorerAxisBounds? bounds,
  ) {
    if (metric == null || bounds == null) return 0.0;
    final label = _axisHeaderLabel(metric, bounds);
    final tp = TextPainter(
      text: TextSpan(
        text: label.replaceAll('↑', ''),
        style: const TextStyle(
          fontSize: 9.2,
          fontWeight: FontWeight.w700,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    return tp.width + (label.contains('↑') ? 10.0 : 0.0);
  }

  static void _paintAxisHeader(
    Canvas canvas, {
    required String text,
    required Color color,
    required double topY,
    double? leftX,
    double? rightEdgeX,
  }) {
    const unitStyle = TextStyle(
      fontSize: 9.2,
      fontWeight: FontWeight.w700,
      fontFamily: 'Roboto',
    );
    final style = unitStyle.copyWith(color: color);

    if (!text.contains('↑')) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = leftX ?? (rightEdgeX! - tp.width);
      tp.paint(canvas, Offset(dx, topY));
      return;
    }

    final parts = text.split('↑');
    final prefix = parts.first.trimRight();
    final suffix = parts.length > 1 ? parts[1].trimLeft() : '';
    final tpPrefix = prefix.isEmpty
        ? null
        : (TextPainter(
            text: TextSpan(text: '$prefix ', style: style),
            textDirection: TextDirection.ltr,
          )..layout());
    final tpSuffix = suffix.isEmpty
        ? null
        : (TextPainter(
            text: TextSpan(text: ' $suffix', style: style),
            textDirection: TextDirection.ltr,
          )..layout());
    const double arrowW = 8.0;
    final totalW =
        (tpPrefix?.width ?? 0.0) + arrowW + (tpSuffix?.width ?? 0.0);
    double cursorX = leftX ?? (rightEdgeX! - totalW);
    final double lineH = tpSuffix?.height ?? tpPrefix?.height ?? 11.0;

    if (tpPrefix != null) {
      tpPrefix.paint(canvas, Offset(cursorX, topY));
      cursorX += tpPrefix.width;
    }

    // Crisp vector up-arrow (avoids missing Unicode glyph boxes in bundled Roboto)
    final arrowCx = cursorX + arrowW * 0.5;
    final arrowTop = topY + 2.0;
    final arrowBot = topY + lineH - 2.0;
    final arrowPaint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(arrowCx, arrowBot),
      Offset(arrowCx, arrowTop),
      arrowPaint,
    );
    final headPath = Path()
      ..moveTo(arrowCx - 2.8, arrowTop + 3.0)
      ..lineTo(arrowCx, arrowTop)
      ..lineTo(arrowCx + 2.8, arrowTop + 3.0);
    canvas.drawPath(headPath, arrowPaint);
    cursorX += arrowW;

    if (tpSuffix != null) {
      tpSuffix.paint(canvas, Offset(cursorX, topY));
    }
  }

  void _drawAxisHeadersAndTicks({
    required Canvas canvas,
    required Size size,
    required double traceTop,
    required double traceBottom,
    required bool isSoleGap,
  }) {
    const tickStyle = TextStyle(
      color: LabTheme.textMuted,
      fontSize: 9.5,
      fontWeight: FontWeight.bold,
      fontFamily: 'Roboto',
    );

    if (renderPlan.leftSeries != null && renderPlan.leftAxisBounds != null) {
      final leftMetric = renderPlan.leftSeries!.metric;
      final leftBounds = renderPlan.leftAxisBounds!;
      final leftColor = explorerMetricColor(leftMetric, isSoleGap: isSoleGap);

      _paintAxisHeader(
        canvas,
        text: _axisHeaderLabel(leftMetric, leftBounds),
        color: leftColor,
        topY: 4.0,
        leftX: 8.0,
      );

      final topVal = leftBounds.isInverted ? leftBounds.min : leftBounds.max;
      final botVal = leftBounds.isInverted ? leftBounds.max : leftBounds.min;

      final tpTop = TextPainter(
        text: TextSpan(
          text: _service.formatAxisTick(leftMetric, topVal),
          style: tickStyle.copyWith(color: leftColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      _paintPillText(canvas, tpTop, Offset(8, traceTop - 4));

      final tpBot = TextPainter(
        text: TextSpan(
          text: _service.formatAxisTick(leftMetric, botVal),
          style: tickStyle.copyWith(color: leftColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      _paintPillText(canvas, tpBot, Offset(8, traceBottom - 8));
    }

    if (renderPlan.rightSeries != null && renderPlan.rightAxisBounds != null) {
      final rightMetric = renderPlan.rightSeries!.metric;
      final rightBounds = renderPlan.rightAxisBounds!;
      final rightColor = explorerMetricColor(rightMetric);

      _paintAxisHeader(
        canvas,
        text: _axisHeaderLabel(rightMetric, rightBounds),
        color: rightColor,
        topY: 4.0,
        rightEdgeX: size.width - 8.0,
      );

      final topVal = rightBounds.isInverted ? rightBounds.min : rightBounds.max;
      final botVal = rightBounds.isInverted ? rightBounds.max : rightBounds.min;

      final tpTop = TextPainter(
        text: TextSpan(
          text: _service.formatAxisTick(rightMetric, topVal),
          style: tickStyle.copyWith(color: rightColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      _paintPillText(
        canvas,
        tpTop,
        Offset(size.width - tpTop.width - 8, traceTop - 4),
      );

      final tpBot = TextPainter(
        text: TextSpan(
          text: _service.formatAxisTick(rightMetric, botVal),
          style: tickStyle.copyWith(color: rightColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      _paintPillText(
        canvas,
        tpBot,
        Offset(size.width - tpBot.width - 8, traceBottom - 8),
      );
    }
  }

  void _drawLapHighlightBands(Canvas canvas, Size size) {
    final n = activeSamples.length;
    if (n == 0) return;

    final w = size.width;
    final h = size.height;
    const double bandTop = 16.0;
    final bool isMultiLap = includedLaps.length > 1;

    // Soft hover band on desktop multi-lap charts (never overrides inspected band)
    if (!useTouch &&
        isMultiLap &&
        hoveredIdx != null &&
        hoveredIdx! >= 0 &&
        hoveredIdx! < n) {
      final hoveredLapIdx = activeSamples[hoveredIdx!].lapIndex;
      if (hoveredLapIdx != inspectedLapIndex) {
        final range = _sampleRangeForLap(hoveredLapIdx);
        if (range != null) {
          final (x1, x2) = _lapBandHorizontalSpan(range.$1, range.$2, n, w);
          if (x2 >= 0.0 && x1 <= w) {
            canvas.drawRect(
              Rect.fromLTRB(x1.clamp(0.0, w), bandTop, x2.clamp(0.0, w), h),
              Paint()..color = LabTheme.primaryCyan.withOpacity(0.06),
            );
          }
        }
      }
    }

    // Active inspected lap highlight band (synced with LapInspectorHost)
    if (inspectedLapIndex != null) {
      final range = _sampleRangeForLap(inspectedLapIndex!);
      if (range != null) {
        final (x1, x2) = _lapBandHorizontalSpan(range.$1, range.$2, n, w);
        if (x2 >= 0.0 && x1 <= w) {
          final clampedLeft = x1.clamp(0.0, w);
          final clampedRight = x2.clamp(0.0, w);
          canvas.drawRect(
            Rect.fromLTRB(clampedLeft, bandTop, clampedRight, h),
            Paint()
              ..color = LabTheme.primaryCyan.withOpacity(
                isMultiLap ? 0.11 : 0.08,
              ),
          );
          canvas.drawLine(
            Offset(clampedLeft, bandTop + 1.0),
            Offset(clampedRight, bandTop + 1.0),
            Paint()
              ..color = LabTheme.primaryCyan.withOpacity(0.85)
              ..strokeWidth = 2.0,
          );
          if (isMultiLap) {
            final edgePaint = Paint()
              ..color = LabTheme.primaryCyan.withOpacity(0.35)
              ..strokeWidth = 1.0;
            if (x1 > 0.5 && x1 < w - 0.5) {
              canvas.drawLine(Offset(x1, bandTop), Offset(x1, h), edgePaint);
            }
            if (x2 > 0.5 && x2 < w - 0.5) {
              canvas.drawLine(Offset(x2, bandTop), Offset(x2, h), edgePaint);
            }
          }
        }
      }
    }
  }

  (double, double) _lapBandHorizontalSpan(int start, int end, int n, double w) {
    if (n <= 1) return (0.0, w);
    final double leftFrac = start == 0
        ? 0.0
        : (activeSamples[start].segmentId != activeSamples[start - 1].segmentId
            ? (start - 0.5) / (n - 1)
            : start / (n - 1));
    final double rightFrac = end == n - 1
        ? 1.0
        : (activeSamples[end + 1].segmentId != activeSamples[end].segmentId
            ? (end + 0.5) / (n - 1)
            : (end + 1) / (n - 1));
    return (
      viewport.toViewportFraction(leftFrac) * w,
      viewport.toViewportFraction(rightFrac) * w,
    );
  }

  (int, int)? _sampleRangeForLap(int targetLapIndex) {
    final n = activeSamples.length;
    if (n == 0) return null;

    int lo = 0;
    int hi = n;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (activeSamples[mid].lapIndex < targetLapIndex) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    if (lo >= n || activeSamples[lo].lapIndex != targetLapIndex) {
      return null;
    }

    int uLo = lo;
    int uHi = n;
    while (uLo < uHi) {
      final mid = (uLo + uHi) >> 1;
      if (activeSamples[mid].lapIndex <= targetLapIndex) {
        uLo = mid + 1;
      } else {
        uHi = mid;
      }
    }
    return (lo, uLo - 1);
  }

  void _drawLapBoundaryDividers(
    Canvas canvas,
    Size size, {
    required double leftHeaderWidth,
    required double rightHeaderWidth,
  }) {
    final n = activeSamples.length;
    if (n <= 1 || includedLaps.length < 2) return;

    final w = size.width;
    final h = size.height;
    final dashPaint = Paint()
      ..color = LabTheme.textSecondary.withOpacity(0.20)
      ..strokeWidth = 1.0;

    const tagStyle = TextStyle(
      color: LabTheme.textSecondary,
      fontSize: 9.0,
      fontWeight: FontWeight.w700,
      fontFamily: 'Roboto',
    );
    final activeTagStyle = tagStyle.copyWith(
      color: LabTheme.primaryCyan,
      fontWeight: FontWeight.w800,
    );
    final int? hoveredLapIdx =
        (!useTouch && hoveredIdx != null && hoveredIdx! >= 0 && hoveredIdx! < n)
            ? activeSamples[hoveredIdx!].lapIndex
            : null;

    final dividerXs = <double>[];
    for (int j = 0; j < includedLaps.length - 1; j++) {
      final curLap = includedLaps[j];
      final nextLap = includedLaps[j + 1];
      final curIdx = curLap.originalLapIndex ?? curLap.splitIndex;
      final nextIdx = nextLap.originalLapIndex ?? nextLap.splitIndex;

      final idx = _firstSampleIndexForLap(nextIdx);
      final bool isDiscontinuity = nextIdx > curIdx + 1 ||
          nextLap.segmentId != curLap.segmentId ||
          (idx > 0 &&
              activeSamples[idx].segmentId != activeSamples[idx - 1].segmentId);

      final double rawFrac = isDiscontinuity && idx > 0
          ? ((idx - 0.5) / (n - 1))
          : (idx / (n - 1));
      final double x = viewport.toViewportFraction(rawFrac) * w;
      dividerXs.add(x);

      if (x < -4.0 || x > w + 4.0) continue;

      if (isDiscontinuity) {
        paintDiscontinuityDivider(
          canvas,
          x: x,
          topY: 18.0,
          bottomY: h,
        );
      } else {
        const double dash = 4.0;
        const double gap = 4.0;
        double y = 18.0;
        while (y < h) {
          canvas.drawLine(
            Offset(x, y),
            Offset(x, math.min(h, y + dash)),
            dashPaint,
          );
          y += dash + gap;
        }
      }
    }

    final double minTagClearance = isCompactWidth ? 36.0 : 28.0;
    const double tagY = 18.0;
    final double leftGuardX = math.max(46.0, leftHeaderWidth + 14.0);
    final double rightGuardX = math.min(w - 46.0, w - rightHeaderWidth - 14.0);
    double lastTagX = -1000.0;

    final firstLapNum =
        includedLaps.first.originalLapIndex ?? includedLaps.first.splitIndex;
    final firstSpanStartX = viewport.toViewportFraction(0.0) * w;
    final firstLabelX =
        math.max(leftGuardX, (firstSpanStartX + dividerXs.first) * 0.5 - 8.0);
    if (dividerXs.first > leftGuardX &&
        firstLabelX + 20.0 < dividerXs.first - 6.0 &&
        firstLabelX + 24.0 <= rightGuardX) {
      final isHighlighted =
          firstLapNum == inspectedLapIndex || firstLapNum == hoveredLapIdx;
      final tp0 = TextPainter(
        text: TextSpan(
          text: 'L$firstLapNum',
          style: isHighlighted ? activeTagStyle : tagStyle,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp0.paint(canvas, Offset(firstLabelX, tagY));
      lastTagX = firstLabelX;
    }

    for (int j = 0; j < dividerXs.length; j++) {
      final x = dividerXs[j];
      if ((x - lastTagX) < minTagClearance) continue;
      final nextLap = includedLaps[j + 1];
      final lapNum = nextLap.originalLapIndex ?? nextLap.splitIndex;
      final isHighlighted =
          lapNum == inspectedLapIndex || lapNum == hoveredLapIdx;
      final tp = TextPainter(
        text: TextSpan(
          text: 'L$lapNum',
          style: isHighlighted ? activeTagStyle : tagStyle,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final drawX = x + 4.0;
      if (drawX >= leftGuardX && drawX + tp.width <= rightGuardX) {
        tp.paint(canvas, Offset(drawX, tagY));
        lastTagX = x;
      }
    }
  }

  int _firstSampleIndexForLap(int targetLapIndex) {
    int lo = 0;
    int hi = activeSamples.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (activeSamples[mid].lapIndex < targetLapIndex) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  @override
  bool shouldRepaint(covariant _ExplorerChartPainter oldDelegate) {
    return oldDelegate.hoveredIdx != hoveredIdx ||
        oldDelegate.inspectedLapIndex != inspectedLapIndex ||
        oldDelegate.useTouch != useTouch ||
        oldDelegate.renderPlan != renderPlan ||
        oldDelegate.strings.locale != strings.locale ||
        oldDelegate.activeSamples != activeSamples ||
        oldDelegate.includedLaps != includedLaps ||
        oldDelegate.isCompactWidth != isCompactWidth ||
        oldDelegate.viewport != viewport;
  }
}
