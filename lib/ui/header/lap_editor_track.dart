import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/chart_zoom_viewport.dart';
import '../../domain/models/editable_lap.dart';
import '../../domain/models/heuristic_phase_detection.dart';
import '../../domain/models/lap_filter_state.dart';
import '../../domain/models/lap_track_telemetry.dart';
import '../../domain/models/raw_fit_activity.dart';
import '../../domain/models/session_run_type.dart';
import '../../domain/services/lap_editor_map_service.dart';
import '../../domain/services/lap_editor_service.dart';
import '../../l10n/app_strings.dart';
import '../common/chart_zoom_controls.dart';
import '../common/discontinuity_painter.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';

/// Callback-driven 2-lane interactive Lap & Phase timeline with Elevation-first
/// telemetry toggles (`Elevation` / `Pace` / `HR`), adjacent-lap pin-drag
/// tooltips, 60 FPS cursor propagation, unified `Ctrl`/`Cmd` scroll-safe zoom
/// (`1.0×`–`10.0×`), and a fixed-height live altitude/grade hover strip (§15.3).
class LapEditorTrack extends StatefulWidget {
  final AppLocale locale;
  final PreparedRawActivity prepared;
  final double rawTotalDist;
  final List<EditableLap> laps;
  final LapFilterState filterState;
  final int? selectedLapIndex;
  final ValueNotifier<double?>? cursorDistanceM;
  final Map<int, SessionRunType> lapEffectiveRunTypes;
  final Set<int> manualRunTypeLapIndices;
  final bool showPerLapCodes;
  final int ensureElevationRevision;
  final void Function(int markerIndex, double newDistanceM) onMoveLapBoundary;
  final void Function(double distanceM, int? hitMarkerIndex) onTimelineTap;

  const LapEditorTrack({
    super.key,
    required this.locale,
    required this.prepared,
    required this.rawTotalDist,
    required this.laps,
    required this.filterState,
    this.selectedLapIndex,
    this.cursorDistanceM,
    this.lapEffectiveRunTypes = const {},
    this.manualRunTypeLapIndices = const {},
    this.showPerLapCodes = false,
    this.ensureElevationRevision = 0,
    required this.onMoveLapBoundary,
    required this.onTimelineTap,
  });

  @override
  State<LapEditorTrack> createState() => _LapEditorTrackState();
}

class _LapEditorTrackState extends State<LapEditorTrack> {
  static const double _kTrackHorizontalInset = 14.0;
  static const double _kPinHitRadiusPx = 11.0;
  static const Color _kElevationFillColor = Color(0xFF64748B);
  static const Color _kElevationRidgeColor = Color(0xFF94A3B8);
  static const Color _kPaceColor = Color(0xFF0EA5E9);
  static const Color _kHrColor = Color(0xFFEF4444);

  int? _pendingDragMarkerIndex;
  int? _draggingMarkerIndex;
  double? _draggingMarkerDistanceM;
  int? _hoveredMarkerIndex;

  ChartZoomViewport1D _viewport = ChartZoomViewport1D.identity;
  ChartZoomViewport1D? _panStartViewport;
  double? _panStartFocalDx;
  double? _pinchBaseZoom;
  double? _pinchAnchorGlobalNorm;
  bool _middleScrubActive = false;

  late LapTrackStreamAvailability _availability;
  late LapTrackToggleState _toggles;
  late LapTrackGlobalSeries _series;

  double get _visibleSpanM {
    if (widget.rawTotalDist <= 0.0) return 0.0;
    return widget.rawTotalDist * _viewport.visibleSpan;
  }

  double get _clampedViewStartM {
    if (widget.rawTotalDist <= 0.0 || !_viewport.isZoomed) return 0.0;
    return widget.rawTotalDist * _viewport.clampedViewStart;
  }

  double get _viewEndM => _clampedViewStartM + _visibleSpanM;

  @override
  void initState() {
    super.initState();
    _initTelemetryCache();
  }

  void _initTelemetryCache() {
    _series = LapTrackGlobalSeries.fromPrepared(widget.prepared);
    _availability = _series.availability;
    _toggles = LapTrackToggleState.defaultFor(_availability);
  }

  @override
  void didUpdateWidget(covariant LapEditorTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.prepared != oldWidget.prepared ||
        widget.rawTotalDist != oldWidget.rawTotalDist) {
      _pendingDragMarkerIndex = null;
      _draggingMarkerIndex = null;
      _draggingMarkerDistanceM = null;
      _hoveredMarkerIndex = null;
      _viewport = ChartZoomViewport1D.identity;
      _clearGestureModes();
      _initTelemetryCache();
    } else {
      if (_draggingMarkerIndex != null &&
          _draggingMarkerIndex! >= widget.laps.length - 1) {
        _draggingMarkerIndex = null;
        _draggingMarkerDistanceM = null;
      }
      if (widget.ensureElevationRevision != oldWidget.ensureElevationRevision &&
          _availability.hasValidElevationStream &&
          !_toggles.showElevation) {
        _toggles = _toggles.copyWith(showElevation: true);
      }
    }
  }

  void _clearGestureModes() {
    _pendingDragMarkerIndex = null;
    _panStartViewport = null;
    _panStartFocalDx = null;
    _pinchBaseZoom = null;
    _pinchAnchorGlobalNorm = null;
    _middleScrubActive = false;
  }

  void _handlePointerSignal(PointerSignalEvent event, double innerWidth) {
    if (widget.rawTotalDist <= 0.0 || innerWidth <= 0.0) return;
    handleChartZoomPointerSignal(
      event: event,
      currentZoom: _viewport.zoom,
      plotBounds: Rect.fromLTWH(_kTrackHorizontalInset, 0.0, innerWidth, 100.0),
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
  }

  void _handleHorizontalDragStart(
    DragStartDetails details,
    List<EditableLap> baseLaps,
    double innerWidth, {
    required bool isTopLane,
  }) {
    final vStart = _clampedViewStartM;
    final vSpan = _visibleSpanM;

    if (isTopLane &&
        _pendingDragMarkerIndex != null &&
        _pendingDragMarkerIndex! >= 0 &&
        _pendingDragMarkerIndex! < baseLaps.length - 1) {
      final hit = _pendingDragMarkerIndex!;
      _pendingDragMarkerIndex = null;
      final startDist = baseLaps[hit].endDistanceM;
      _updateCursorDistance(startDist);
      setState(() {
        _draggingMarkerIndex = hit;
        _draggingMarkerDistanceM = startDist;
      });
      return;
    }

    _pendingDragMarkerIndex = null;
    if (_viewport.isZoomed) {
      _panStartViewport = _viewport;
      _panStartFocalDx = details.localPosition.dx;
    } else if (!isTopLane) {
      _middleScrubActive = true;
      _updateCursorDistance(
        _dxToDistance(
          details.localPosition.dx,
          innerWidth,
          viewStartM: vStart,
          visibleSpanM: vSpan,
        ),
      );
    }
  }

  void _handleHorizontalDragUpdate(
    DragUpdateDetails details,
    List<EditableLap> baseLaps,
    double innerWidth,
  ) {
    final total = widget.rawTotalDist;
    if (total <= 0.0) return;

    final mIdx = _draggingMarkerIndex;
    if (mIdx != null && mIdx >= 0 && mIdx < baseLaps.length - 1) {
      final rawDist = _dxToDistance(
        details.localPosition.dx,
        innerWidth,
        viewStartM: _clampedViewStartM,
        visibleSpanM: _visibleSpanM,
      );
      final left = baseLaps[mIdx];
      final right = baseLaps[mIdx + 1];
      final minD = left.startDistanceM + LapEditorService.minLapDistanceM;
      final maxD = right.endDistanceM - LapEditorService.minLapDistanceM;
      final clamped = (minD <= maxD)
          ? rawDist.clamp(minD, maxD).toDouble()
          : left.endDistanceM;
      _updateCursorDistance(clamped);
      setState(() {
        _draggingMarkerDistanceM = clamped;
      });
      return;
    }

    if (_panStartFocalDx != null &&
        _panStartViewport != null &&
        _viewport.isZoomed &&
        innerWidth > 0.0) {
      final deltaFrac =
          (details.localPosition.dx - _panStartFocalDx!) / innerWidth;
      final nextViewport = _panStartViewport!.panByNormalizedDelta(deltaFrac);
      if (nextViewport != _viewport) {
        setState(() {
          _viewport = nextViewport;
        });
      }
      return;
    }

    if (_middleScrubActive) {
      _updateCursorDistance(
        _dxToDistance(
          details.localPosition.dx,
          innerWidth,
          viewStartM: _clampedViewStartM,
          visibleSpanM: _visibleSpanM,
        ),
      );
    }
  }

  void _handleHorizontalDragEnd() {
    final mIdx = _draggingMarkerIndex;
    final dist = _draggingMarkerDistanceM;
    _clearGestureModes();
    if (mIdx != null) {
      setState(() {
        _draggingMarkerIndex = null;
        _draggingMarkerDistanceM = null;
      });
      if (dist != null) {
        _updateCursorDistance(dist);
        widget.onMoveLapBoundary(mIdx, dist);
      }
    }
  }

  void _handlePinchStart(ScaleStartDetails details, double innerWidth) {
    _clearGestureModes();
    _pinchBaseZoom = _viewport.zoom;
    final localFrac = innerWidth > 0.0
        ? ((details.localFocalPoint.dx - _kTrackHorizontalInset) / innerWidth)
            .clamp(0.0, 1.0)
            .toDouble()
        : 0.5;
    _pinchAnchorGlobalNorm = _viewport.fromViewportFraction(localFrac);
  }

  void _handlePinchUpdate(ScaleUpdateDetails details, double innerWidth) {
    if (widget.rawTotalDist <= 0.0 || innerWidth <= 0.0) return;
    _pinchBaseZoom ??= _viewport.zoom;
    final focalFrac =
        ((details.localFocalPoint.dx - _kTrackHorizontalInset) / innerWidth)
            .clamp(0.0, 1.0)
            .toDouble();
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
      _viewport = ChartZoomViewport1D(
        zoom: snappedZoom,
        viewStart: nextStart,
      );
    });
  }

  void _handlePinchEnd() {
    _clearGestureModes();
  }

  void _updateCursorDistance(double? distanceM) {
    final notifier = widget.cursorDistanceM;
    if (notifier == null) return;
    if (notifier.value != distanceM) {
      notifier.value = distanceM;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.locale);
    final isMobile = Responsive.isMobile(context);
    final useTouch = Responsive.useTouchSheets(context);
    final double topLaneHeight = isMobile ? 42.0 : 32.0;
    final double pinHitRadius = useTouch ? 14.0 : _kPinHitRadiusPx;
    final baseLaps = widget.laps;
    final filterState = widget.filterState;

    final dragIdx = _draggingMarkerIndex;
    final dragDist = _draggingMarkerDistanceM;
    int? clampedLapIndex;
    bool isLeftClamped = false;
    bool isRightClamped = false;

    if (dragIdx != null &&
        dragDist != null &&
        dragIdx >= 0 &&
        dragIdx + 1 < baseLaps.length) {
      final left = baseLaps[dragIdx];
      final right = baseLaps[dragIdx + 1];
      final minD = left.startDistanceM + LapEditorService.minLapDistanceM;
      final maxD = right.endDistanceM - LapEditorService.minLapDistanceM;
      isLeftClamped = (dragDist - minD).abs() <= 0.1;
      isRightClamped = (maxD - dragDist).abs() <= 0.1;
      if (isLeftClamped) {
        clampedLapIndex = left.lapIndex;
      } else if (isRightClamped) {
        clampedLapIndex = right.lapIndex;
      }
    }

    final previewLaps = (dragIdx != null && dragDist != null)
        ? const LapEditorService().moveMarkerTo(baseLaps, dragIdx, dragDist)
        : baseLaps;

    final bool hasPhases = previewLaps.any((l) =>
        l.phase == LapPhase.warmup ||
        l.phase == LapPhase.active ||
        l.phase == LapPhase.rest ||
        l.phase == LapPhase.recovery ||
        l.phase == LapPhase.cooldown);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 0. Independent Telemetry Layer Toggles + Shared Scroll-Safe Zoom Toolbar
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildTelemetryToggleChip(
                    chipKey: const ValueKey('lap_track_toggle_elevation'),
                    label: s.lapTrackToggleElevation,
                    color: _kElevationRidgeColor,
                    isAvailable: _availability.hasValidElevationStream,
                    isActive: _toggles.showElevation,
                    disabledTooltip: s.lapTrackNoElevationTooltip,
                    isAreaSwatch: true,
                    onTap: () => setState(() {
                      _toggles = _toggles
                          .copyWith(showElevation: !_toggles.showElevation)
                          .reconcileWith(_availability);
                    }),
                  ),
                  _buildTelemetryToggleChip(
                    chipKey: const ValueKey('lap_track_toggle_pace'),
                    label: s.lapTrackTogglePace,
                    color: _kPaceColor,
                    isAvailable: _availability.hasValidPaceStream,
                    isActive: _toggles.showPace,
                    disabledTooltip: s.lapTrackNoPaceTooltip,
                    onTap: () => setState(() {
                      _toggles = _toggles
                          .copyWith(showPace: !_toggles.showPace)
                          .reconcileWith(_availability);
                    }),
                  ),
                  _buildTelemetryToggleChip(
                    chipKey: const ValueKey('lap_track_toggle_hr'),
                    label: s.lapTrackToggleHr,
                    color: _kHrColor,
                    isAvailable: _availability.hasValidHrStream,
                    isActive: _toggles.showHr,
                    disabledTooltip: s.lapTrackNoHrTooltip,
                    onTap: () => setState(() {
                      _toggles = _toggles
                          .copyWith(showHr: !_toggles.showHr)
                          .reconcileWith(_availability);
                    }),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),

        // 1 & 2. 2-Lane Interactive Timeline Track
        Container(
          key: const ValueKey('lap_editor_2lane_track'),
          decoration: BoxDecoration(
            color: LabTheme.background,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: LabTheme.border),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final innerWidth = math.max(
                1.0,
                constraints.maxWidth - (2.0 * _kTrackHorizontalInset),
              );

              final vStart = _clampedViewStartM;
              final vSpan = _visibleSpanM;
              final vEnd = _viewEndM;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Top Lane: Phase Ribbon + Draggable Boundary Pins
                      _buildInteractiveLane(
                        laneKey: const ValueKey('lap_editor_top_lane'),
                        height: topLaneHeight,
                        verticalPadding: 3,
                        isTopLane: true,
                        useTouch: useTouch,
                        baseLaps: baseLaps,
                        innerWidth: innerWidth,
                        viewStartM: vStart,
                        visibleSpanM: vSpan,
                        pinHitRadius: pinHitRadius,
                        dragIdx: dragIdx,
                        cursor: (dragIdx != null || _hoveredMarkerIndex != null)
                            ? SystemMouseCursors.resizeLeftRight
                            : (_viewport.isZoomed
                                ? SystemMouseCursors.grab
                                : SystemMouseCursors.click),
                        painter: _TopLapRibbonPainter(
                          locale: widget.locale,
                          laps: previewLaps,
                          filterState: filterState,
                          viewStartM: vStart,
                          viewEndM: vEnd,
                          highlightedMarkerIndex:
                              dragIdx ?? _hoveredMarkerIndex,
                          selectedLapIndex: widget.selectedLapIndex,
                          clampedLapIndex: clampedLapIndex,
                          lapEffectiveRunTypes: widget.lapEffectiveRunTypes,
                          manualRunTypeLapIndices:
                              widget.manualRunTypeLapIndices,
                          showPerLapCodes: widget.showPerLapCodes,
                        ),
                      ),

                      const Divider(height: 1, color: LabTheme.border),

                      // 2. Middle Lane: Elevation-First Telemetry + Hover/Pan/Pinch Scrub
                      _buildInteractiveLane(
                        laneKey: const ValueKey('lap_editor_middle_band'),
                        height: isMobile ? 64 : 70,
                        verticalPadding: 4,
                        isTopLane: false,
                        useTouch: useTouch,
                        baseLaps: baseLaps,
                        innerWidth: innerWidth,
                        viewStartM: vStart,
                        visibleSpanM: vSpan,
                        pinHitRadius: useTouch ? 8.0 : pinHitRadius,
                        dragIdx: dragIdx,
                        cursor: _viewport.isZoomed
                            ? SystemMouseCursors.grab
                            : SystemMouseCursors.click,
                        painter: _MiddleTelemetryPainter(
                          series: _series,
                          toggles: _toggles,
                          laps: previewLaps,
                          filterState: filterState,
                          viewStartM: vStart,
                          viewEndM: vEnd,
                          highlightedMarkerIndex:
                              dragIdx ?? _hoveredMarkerIndex,
                        ),
                      ),
                    ],
                  ),
                  if (dragIdx != null &&
                      dragDist != null &&
                      dragIdx + 1 < baseLaps.length)
                    _buildPinDragTooltip(
                      s: s,
                      leftLap: previewLaps[dragIdx],
                      rightLap: previewLaps[dragIdx + 1],
                      dragDist: dragDist,
                      isLeftClamped: isLeftClamped,
                      isRightClamped: isRightClamped,
                      centerDx: _distanceToDx(
                        dragDist,
                        innerWidth,
                        viewStartM: vStart,
                        visibleSpanM: vSpan,
                      ),
                      topOffset: topLaneHeight + 4.0,
                      maxWidth: constraints.maxWidth,
                    ),
                ],
              );
            },
          ),
        ),

        const SizedBox(height: 4),
        ChartZoomViewportBar(
          indicatorKey: const ValueKey('lap_timeline_viewport_indicator'),
          isZoomed: _viewport.isZoomed && widget.rawTotalDist > 0.0,
          startFraction: _viewport.clampedViewStart,
          widthFraction: _viewport.visibleSpan,
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: ChartZoomToolbar(
            keyPrefix: 'lap_timeline',
            zoom: _viewport.zoom,
            locale: widget.locale,
            compact: isMobile,
            onZoomIn: () => setState(() {
              _viewport = _viewport.zoomIn();
            }),
            onZoomOut: () => setState(() {
              _viewport = _viewport.zoomOut();
            }),
            onReset: () => setState(() {
              _viewport = _viewport.reset();
            }),
          ),
        ),

        const SizedBox(height: 6),

        // 3. Fixed-Height Zero-Flicker Live Hover / Scrub Telemetry Strip (§14.1.4)
        _buildHoverTelemetryStrip(
          s: s,
          laps: previewLaps,
          isMobile: isMobile,
        ),

        if (hasPhases) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _legendItem(LabTheme.monitorAmber, s.lapPhaseWarmup),
              _legendItem(LabTheme.optimalGreen, s.lapPhaseActive),
              _legendItem(LabTheme.accentIndigo, s.lapPhaseRest),
              _legendItem(LabTheme.accentPurple, s.lapPhaseCooldown),
            ],
          ),
        ],
        const SizedBox(height: 4),
        Row(
          children: [
            const Icon(
              Icons.touch_app,
              size: 12,
              color: LabTheme.textMuted,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                useTouch ? s.lapModalMobileHintBar : s.lapModalDesktopHintBar,
                key: const ValueKey('lap_editor_hint_bar'),
                style: const TextStyle(
                  color: LabTheme.textMuted,
                  fontSize: 10.5,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTelemetryToggleChip({
    required Key chipKey,
    required String label,
    required Color color,
    required bool isAvailable,
    required bool isActive,
    required String disabledTooltip,
    required VoidCallback onTap,
    bool isAreaSwatch = false,
  }) {
    final chip = MouseRegion(
      cursor: isAvailable ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        key: chipKey,
        behavior: HitTestBehavior.opaque,
        onTap: isAvailable ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isActive ? color.withOpacity(0.18) : LabTheme.cardSurfaceLight,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isActive ? color.withOpacity(0.85) : LabTheme.border,
              width: isActive ? 1.2 : 0.9,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isAreaSwatch)
                Container(
                  width: 9,
                  height: 7,
                  decoration: BoxDecoration(
                    color: _kElevationFillColor.withOpacity(0.35),
                    border: Border(
                      top: BorderSide(
                        color: isActive ? color : LabTheme.textMuted,
                        width: 1.5,
                      ),
                    ),
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                )
              else
                Container(
                  width: 10,
                  height: 2.2,
                  decoration: BoxDecoration(
                    color: isActive ? color : LabTheme.textMuted,
                    borderRadius: BorderRadius.circular(1.0),
                  ),
                ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: isActive
                      ? LabTheme.textPrimary
                      : (isAvailable
                          ? LabTheme.textSecondary
                          : LabTheme.textMuted),
                  fontSize: 10.5,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!isAvailable) {
      return Tooltip(
        message: disabledTooltip,
        child: Opacity(opacity: 0.42, child: chip),
      );
    }
    return chip;
  }

  Widget _buildHoverTelemetryStrip({
    required AppStrings s,
    required List<EditableLap> laps,
    required bool isMobile,
  }) {
    final containerConstraints = BoxConstraints(minHeight: isMobile ? 52.0 : 36.0);
    final notifier = widget.cursorDistanceM;
    if (notifier == null) {
      return _telemetryStripShell(
        constraints: containerConstraints,
        child: _idleTelemetryHint(s),
      );
    }

    return ValueListenableBuilder<double?>(
      valueListenable: notifier,
      builder: (context, distM, _) {
        if (distM == null) {
          return _telemetryStripShell(
            constraints: containerConstraints,
            child: _idleTelemetryHint(s),
          );
        }

        final t = LapEditorMapService.resolveCursorTelemetry(
          prepared: widget.prepared,
          draftLaps: laps,
          draftFilterState: widget.filterState,
          distanceM: distM,
        );
        final phaseColor = _lapPhaseColor(t.lapPhase);
        final phaseText =
            s.lapPhaseLabel(t.lapPhase) ?? s.lapPhaseNeutral;
        final paceStr = t.smoothed5sPaceSecPerKm != null
            ? '${_formatPace(t.smoothed5sPaceSecPerKm!)} /km'
            : (_availability.hasValidPaceStream
                ? s.lapModalPaceStopLabel
                : '—');
        final altStr =
            t.altitudeM != null ? '${t.altitudeM!.toStringAsFixed(1)} m' : '—';
        final gradeStr = t.gradePercent != null
            ? '${t.gradePercent! >= 0 ? '+' : ''}${t.gradePercent!.toStringAsFixed(1)}%'
            : '—';
        final hrStr = t.heartRateBpm != null
            ? '${t.heartRateBpm!.round()} ${s.lapModalHrUnit}'
            : '—';

        return _telemetryStripShell(
          constraints: containerConstraints,
          isActive: true,
          child: Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: t.lapPhase == LapPhase.unknown
                          ? LabTheme.primaryCyan
                          : phaseColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'L${t.lapIndex} ($phaseText)',
                    style: const TextStyle(
                      color: LabTheme.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (!t.isIncluded) ...[
                    const SizedBox(width: 4),
                    Text(
                      '• ${s.lapExcludedBadge}',
                      style: const TextStyle(
                        color: LabTheme.textMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              if (widget.showPerLapCodes &&
                  widget.lapEffectiveRunTypes.containsKey(t.lapIndex))
                Builder(
                  builder: (_) {
                    final hoverRt = widget.lapEffectiveRunTypes[t.lapIndex]!;
                    final isManual =
                        widget.manualRunTypeLapIndices.contains(t.lapIndex);
                    return _telemetryReadoutChip(
                      label:
                          '${hoverRt.shortLabel(widget.locale)} (${isManual ? s.runTypeManualBadge : s.runTypeAutoBadge})',
                      accent: isManual
                          ? LabTheme.monitorAmber
                          : LabTheme.optimalGreen,
                    );
                  },
                ),
              _telemetryReadoutChip(
                label: '${_fmtKm(t.distanceM)} km',
                accent: LabTheme.primaryCyan,
              ),
              _telemetryReadoutChip(
                label:
                    '${s.lapModalElapsedLabel} ${LapEditorService.formatClockDuration(t.elapsedSec)}',
              ),
              _telemetryReadoutChip(
                label: '${s.lapModalAltitudeLabel} $altStr',
                accent: t.altitudeM != null
                    ? _kElevationRidgeColor
                    : LabTheme.textMuted,
              ),
              _telemetryReadoutChip(
                label: '${s.lapTrackGradeLabel} $gradeStr',
                accent: t.gradePercent != null
                    ? LabTheme.monitorAmber
                    : LabTheme.textMuted,
              ),
              _telemetryReadoutChip(
                label: '${s.lapModalPaceLabel} $paceStr',
                accent: t.smoothed5sPaceSecPerKm != null
                    ? _kPaceColor
                    : LabTheme.textSecondary,
              ),
              _telemetryReadoutChip(
                label: '${s.lapTrackToggleHr} $hrStr',
                accent: t.heartRateBpm != null
                    ? _kHrColor
                    : LabTheme.textMuted,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _telemetryStripShell({
    required BoxConstraints constraints,
    required Widget child,
    bool isActive = false,
  }) {
    return Container(
      key: const ValueKey('lap_editor_hover_telemetry_strip'),
      constraints: constraints,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: isActive
            ? LabTheme.cardSurfaceLight.withOpacity(0.75)
            : LabTheme.background,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: isActive
              ? LabTheme.primaryCyan.withOpacity(0.45)
              : LabTheme.border,
          width: 0.9,
        ),
      ),
      child: child,
    );
  }

  Widget _idleTelemetryHint(AppStrings s) {
    return Row(
      children: [
        const Icon(
          Icons.my_location_outlined,
          size: 13,
          color: LabTheme.textMuted,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            s.lapMapHoverHint,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: LabTheme.textMuted,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }

  Widget _telemetryReadoutChip({
    required String label,
    Color accent = LabTheme.textSecondary,
  }) {
    return Text(
      label,
      style: TextStyle(
        color: accent,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildPinDragTooltip({
    required AppStrings s,
    required EditableLap leftLap,
    required EditableLap rightLap,
    required double dragDist,
    required bool isLeftClamped,
    required bool isRightClamped,
    required double centerDx,
    required double topOffset,
    required double maxWidth,
  }) {
    final boundarySec =
        widget.prepared.interpolateElapsedSecAtDistance(dragDist);
    final leftStartSec = widget.prepared.interpolateElapsedSecAtDistance(
      leftLap.startDistanceM,
    );
    final rightEndSec = widget.prepared.interpolateElapsedSecAtDistance(
      rightLap.endDistanceM,
    );
    final leftDur = LapEditorService.formatClockDuration(
      math.max(0.0, boundarySec - leftStartSec),
    );
    final rightDur = LapEditorService.formatClockDuration(
      math.max(0.0, rightEndSec - boundarySec),
    );
    final leftKm = _fmtKm(dragDist - leftLap.startDistanceM);
    final rightKm = _fmtKm(rightLap.endDistanceM - dragDist);
    final leftSegmentText = 'L${leftLap.lapIndex}: $leftDur • $leftKm km';
    final rightSegmentText = 'L${rightLap.lapIndex}: $rightDur • $rightKm km';
    final contextLine = s.lapModalPinContextPrefix(
      _fmtKm(dragDist),
      LapEditorService.formatClockDuration(boundarySec),
    );
    final isAnyClamped = isLeftClamped || isRightClamped;

    final primaryFull = s.lapDragAdjacentPrimary(
      leftLap.lapIndex,
      leftDur,
      leftKm,
      rightLap.lapIndex,
      rightDur,
      rightKm,
    );
    final double pillMaxW = math.max(140.0, math.min(maxWidth - 8.0, 380.0));
    final double estWidth = math.min(pillMaxW, primaryFull.length * 6.3 + 28.0);
    final double left = (centerDx - estWidth / 2.0)
        .clamp(4.0, math.max(4.0, maxWidth - estWidth - 4.0))
        .toDouble();
    final double availableRight = math.max(120.0, maxWidth - left - 4.0);

    return Positioned(
      top: topOffset,
      left: left,
      child: IgnorePointer(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: math.min(pillMaxW, availableRight),
          ),
          child: Container(
            key: const ValueKey('lap_pin_drag_tooltip'),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: LabTheme.cardSurface.withOpacity(0.96),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color:
                    isAnyClamped ? LabTheme.monitorAmber : LabTheme.primaryCyan,
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.55),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                    children: [
                      TextSpan(
                        text: leftSegmentText,
                        style: TextStyle(
                          color: isLeftClamped
                              ? LabTheme.monitorAmber
                              : LabTheme.primaryCyan,
                        ),
                      ),
                      const TextSpan(
                        text: '  |  ',
                        style: TextStyle(color: LabTheme.textMuted),
                      ),
                      TextSpan(
                        text: rightSegmentText,
                        style: TextStyle(
                          color: isRightClamped
                              ? LabTheme.monitorAmber
                              : LabTheme.primaryCyan,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  isAnyClamped
                      ? '$contextLine • ${s.lapEditMinDistanceGuard}'
                      : contextLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isAnyClamped
                        ? LabTheme.monitorAmber
                        : LabTheme.textSecondary,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInteractiveLane({
    required ValueKey<String> laneKey,
    required double height,
    required double verticalPadding,
    required bool isTopLane,
    required bool useTouch,
    required List<EditableLap> baseLaps,
    required double innerWidth,
    required double viewStartM,
    required double visibleSpanM,
    required double pinHitRadius,
    required int? dragIdx,
    required MouseCursor cursor,
    required CustomPainter painter,
  }) {
    final gestures = <Type, GestureRecognizerFactory>{
      ChartSinglePointerHorizontalDragGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<
              ChartSinglePointerHorizontalDragGestureRecognizer>(
        () => ChartSinglePointerHorizontalDragGestureRecognizer(debugOwner: this),
        (ChartSinglePointerHorizontalDragGestureRecognizer instance) {
          instance.onStart = (d) => _handleHorizontalDragStart(
                d,
                baseLaps,
                innerWidth,
                isTopLane: isTopLane,
              );
          instance.onUpdate =
              (d) => _handleHorizontalDragUpdate(d, baseLaps, innerWidth);
          instance.onEnd = (_) => _handleHorizontalDragEnd();
          instance.onCancel = _clearGestureModes;
        },
      ),
      ChartPinchScaleGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<ChartPinchScaleGestureRecognizer>(
        () => ChartPinchScaleGestureRecognizer(debugOwner: this),
        (ChartPinchScaleGestureRecognizer instance) {
          instance.onStart = (d) => _handlePinchStart(d, innerWidth);
          instance.onUpdate = (d) => _handlePinchUpdate(d, innerWidth);
          instance.onEnd = (_) => _handlePinchEnd();
        },
      ),
      TapGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
        () => TapGestureRecognizer(debugOwner: this),
        (TapGestureRecognizer instance) {
          instance.onTapUp = (d) {
            _pendingDragMarkerIndex = null;
            if (_draggingMarkerIndex != null) return;
            _handleTimelineTap(
              localDx: d.localPosition.dx,
              laps: baseLaps,
              innerWidth: innerWidth,
              viewStartM: viewStartM,
              visibleSpanM: visibleSpanM,
              hitRadius: pinHitRadius,
            );
          };
        },
      ),
      if (useTouch)
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(debugOwner: this),
          (LongPressGestureRecognizer instance) {
            instance.onLongPressStart = (d) {
              _pendingDragMarkerIndex = null;
              _handleTimelineTap(
                localDx: d.localPosition.dx,
                laps: baseLaps,
                innerWidth: innerWidth,
                viewStartM: viewStartM,
                visibleSpanM: visibleSpanM,
                hitRadius: pinHitRadius,
              );
            };
          },
        ),
    };

    return SizedBox(
      height: height,
      child: Listener(
        onPointerSignal: (e) => _handlePointerSignal(e, innerWidth),
        onPointerDown: (e) {
          _pendingDragMarkerIndex = isTopLane
              ? _findHitMarkerIndex(
                  e.localPosition.dx,
                  baseLaps,
                  innerWidth,
                  viewStartM: viewStartM,
                  visibleSpanM: visibleSpanM,
                  hitRadius: pinHitRadius,
                )
              : null;
        },
        child: MouseRegion(
          cursor: cursor,
          onHover: (e) {
            if (dragIdx != null) return;
            if (isTopLane) {
              final hit = _findHitMarkerIndex(
                e.localPosition.dx,
                baseLaps,
                innerWidth,
                viewStartM: viewStartM,
                visibleSpanM: visibleSpanM,
                hitRadius: pinHitRadius,
              );
              if (hit != _hoveredMarkerIndex) {
                setState(() => _hoveredMarkerIndex = hit);
              }
            }
            _updateCursorDistance(
              _dxToDistance(
                e.localPosition.dx,
                innerWidth,
                viewStartM: viewStartM,
                visibleSpanM: visibleSpanM,
              ),
            );
          },
          onExit: (_) {
            if (isTopLane && _hoveredMarkerIndex != null) {
              setState(() => _hoveredMarkerIndex = null);
            }
            if (_draggingMarkerIndex == null) {
              _updateCursorDistance(null);
            }
          },
          child: RawGestureDetector(
            key: laneKey,
            behavior: HitTestBehavior.opaque,
            gestures: gestures,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: _kTrackHorizontalInset,
                vertical: verticalPadding,
              ),
              child: RepaintBoundary(
                child: CustomPaint(painter: painter),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _handleTimelineTap({
    required double localDx,
    required List<EditableLap> laps,
    required double innerWidth,
    required double viewStartM,
    required double visibleSpanM,
    required double hitRadius,
  }) {
    if (laps.isEmpty || visibleSpanM <= 0.0) return;
    final distanceM = _dxToDistance(
      localDx,
      innerWidth,
      viewStartM: viewStartM,
      visibleSpanM: visibleSpanM,
    );
    final hitMarkerIdx = _findHitMarkerIndex(
      localDx,
      laps,
      innerWidth,
      viewStartM: viewStartM,
      visibleSpanM: visibleSpanM,
      hitRadius: hitRadius,
    );
    _updateCursorDistance(
      hitMarkerIdx != null ? laps[hitMarkerIdx].endDistanceM : distanceM,
    );
    widget.onTimelineTap(distanceM, hitMarkerIdx);
  }

  static double _dxToDistance(
    double localDx,
    double innerWidth, {
    required double viewStartM,
    required double visibleSpanM,
  }) {
    if (visibleSpanM <= 0.0 || innerWidth <= 0.0) return viewStartM;
    return viewStartM +
        (((localDx - _kTrackHorizontalInset) / innerWidth).clamp(0.0, 1.0) *
            visibleSpanM);
  }

  static double _distanceToDx(
    double distM,
    double innerWidth, {
    required double viewStartM,
    required double visibleSpanM,
  }) {
    if (visibleSpanM <= 0.0) return _kTrackHorizontalInset;
    return _kTrackHorizontalInset +
        (((distM - viewStartM) / visibleSpanM) * innerWidth);
  }

  static int? _findHitMarkerIndex(
    double localDx,
    List<EditableLap> laps,
    double innerWidth, {
    required double viewStartM,
    required double visibleSpanM,
    double hitRadius = _kPinHitRadiusPx,
  }) {
    if (laps.length < 2 || visibleSpanM <= 0.0) return null;
    int? bestIdx;
    double bestDistPx = hitRadius + 0.01;
    for (int i = 0; i < laps.length - 1; i++) {
      final pinDx = _distanceToDx(
        laps[i].endDistanceM,
        innerWidth,
        viewStartM: viewStartM,
        visibleSpanM: visibleSpanM,
      );
      if (pinDx < _kTrackHorizontalInset - hitRadius ||
          pinDx > _kTrackHorizontalInset + innerWidth + hitRadius) {
        continue;
      }
      final delta = (localDx - pinDx).abs();
      if (delta < bestDistPx) {
        bestDistPx = delta;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: LabTheme.textMuted, fontSize: 10),
        ),
      ],
    );
  }

  static String _fmtKm(double meters) => (meters / 1000.0).toStringAsFixed(2);

  static String _formatPace(double secPerKm) {
    if (secPerKm <= 0.0 || !secPerKm.isFinite) return '—';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final sec = totalSec % 60;
    return '$m:${sec.toString().padLeft(2, '0')}';
  }
}

Color _lapPhaseColor(LapPhase phase) {
  switch (phase) {
    case LapPhase.warmup:
      return LabTheme.monitorAmber;
    case LapPhase.active:
      return LabTheme.optimalGreen;
    case LapPhase.rest:
    case LapPhase.recovery:
      return LabTheme.accentIndigo;
    case LapPhase.cooldown:
      return LabTheme.accentPurple;
    case LapPhase.interval:
    case LapPhase.other:
    case LapPhase.unknown:
      return LabTheme.cardSurfaceLight;
  }
}

class _TopLapRibbonPainter extends CustomPainter {
  final AppLocale locale;
  final List<EditableLap> laps;
  final LapFilterState filterState;
  final double viewStartM;
  final double viewEndM;
  final int? highlightedMarkerIndex;
  final int? selectedLapIndex;
  final int? clampedLapIndex;
  final Map<int, SessionRunType> lapEffectiveRunTypes;
  final Set<int> manualRunTypeLapIndices;
  final bool showPerLapCodes;

  _TopLapRibbonPainter({
    required this.locale,
    required this.laps,
    required this.filterState,
    required this.viewStartM,
    required this.viewEndM,
    this.highlightedMarkerIndex,
    this.selectedLapIndex,
    this.clampedLapIndex,
    this.lapEffectiveRunTypes = const {},
    this.manualRunTypeLapIndices = const {},
    this.showPerLapCodes = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final viewSpan = viewEndM - viewStartM;
    if (w <= 1 || h <= 4 || viewSpan <= 0 || laps.isEmpty) return;

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, h));

    // 1. Contiguous Phase-Colored Lap Segments with In-Place Dimmed/Hatched Exclusions
    for (final lap in laps) {
      if (lap.endDistanceM < viewStartM || lap.startDistanceM > viewEndM) {
        continue;
      }
      final x0 = ((lap.startDistanceM - viewStartM) / viewSpan) * w;
      final x1 = ((lap.endDistanceM - viewStartM) / viewSpan) * w;
      final segW = x1 - x0;
      if (segW <= 0.5) continue;

      final isNeutral = lap.phase == LapPhase.unknown ||
          lap.phase == LapPhase.interval ||
          lap.phase == LapPhase.other;
      final isExcluded = !filterState.isIncluded(lap);
      final isSelected = lap.lapIndex == selectedLapIndex;
      final isClamped = lap.lapIndex == clampedLapIndex;

      final baseColor = isClamped
          ? LabTheme.monitorAmber
          : _lapPhaseColor(lap.phase);
      final double opacity = isClamped
          ? 0.42
          : (isNeutral
              ? (isExcluded ? 0.28 : 0.90)
              : (isExcluded ? 0.26 : 0.72));

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(x0 + 0.5, 2, x1 - 0.5, h - 2),
        const Radius.circular(3),
      );
      canvas.drawRRect(rect, Paint()..color = baseColor.withOpacity(opacity));

      if (isExcluded) {
        canvas.save();
        canvas.clipRRect(rect);
        paintDiagonalHatch(
          canvas,
          rect.outerRect,
          color: LabTheme.textMuted.withOpacity(0.28),
          spacing: 6.0,
        );
        canvas.restore();
      }

      canvas.drawRRect(
        rect,
        Paint()
          ..color = isClamped
              ? LabTheme.monitorAmber
              : (isSelected
                  ? Colors.white.withOpacity(0.92)
                  : (isNeutral
                      ? LabTheme.borderLight.withOpacity(isExcluded ? 0.30 : 0.55)
                      : baseColor.withOpacity(isExcluded ? 0.40 : 0.90)))
          ..strokeWidth = (isSelected || isClamped) ? 1.5 : 0.8
          ..style = PaintingStyle.stroke,
      );

      final double visX0 = math.max(0.0, x0);
      final double visX1 = math.min(w, x1);
      final double visW = visX1 - visX0;
      if (visW >= 24.0) {
        final lapRt = showPerLapCodes ? lapEffectiveRunTypes[lap.lapIndex] : null;
        final isManualRt = manualRunTypeLapIndices.contains(lap.lapIndex);
        final String fullLabel = (showPerLapCodes && lapRt != null && visW >= 46.0)
            ? 'L${lap.lapIndex} • ${lapRt.shortLabel(locale)}${isManualRt ? '*' : ''}'
            : 'L${lap.lapIndex}';
        final baseStyle = TextStyle(
          color: isExcluded ? LabTheme.textMuted : Colors.white,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          fontFamily: 'Roboto',
        );
        var tp = TextPainter(
          text: TextSpan(text: fullLabel, style: baseStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        if (tp.width > visW - 6.0 && fullLabel != 'L${lap.lapIndex}') {
          tp = TextPainter(
            text: TextSpan(text: 'L${lap.lapIndex}', style: baseStyle),
            textDirection: TextDirection.ltr,
          )..layout();
        }
        if (tp.width <= visW - 6.0) {
          tp.paint(
            canvas,
            Offset(visX0 + (visW - tp.width) / 2, (h - tp.height) / 2),
          );
        }
      }
    }

    // 2. Interior Draggable Boundary Pins
    for (int i = 0; i < laps.length - 1; i++) {
      final boundD = laps[i].endDistanceM;
      if (boundD < viewStartM - 1e-6 || boundD > viewEndM + 1e-6) continue;
      final bx = (((boundD - viewStartM) / viewSpan).clamp(0.0, 1.0)) * w;
      final isActive = highlightedMarkerIndex == i;
      final pinColor = isActive ? LabTheme.primaryCyan : Colors.white;

      canvas.drawLine(
        Offset(bx, 1),
        Offset(bx, h - 1),
        Paint()
          ..color = pinColor.withOpacity(isActive ? 1.0 : 0.75)
          ..strokeWidth = isActive ? 2.2 : 1.4,
      );

      final handleRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(bx, h / 2),
          width: isActive ? 8.0 : 6.0,
          height: isActive ? 16.0 : 12.0,
        ),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(
        handleRect,
        Paint()..color = isActive ? LabTheme.primaryCyan : LabTheme.cardSurface,
      );
      canvas.drawRRect(
        handleRect,
        Paint()
          ..color = pinColor
          ..strokeWidth = 1.2
          ..style = PaintingStyle.stroke,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TopLapRibbonPainter oldDelegate) {
    return oldDelegate.locale != locale ||
        oldDelegate.laps != laps ||
        oldDelegate.filterState != filterState ||
        oldDelegate.viewStartM != viewStartM ||
        oldDelegate.viewEndM != viewEndM ||
        oldDelegate.highlightedMarkerIndex != highlightedMarkerIndex ||
        oldDelegate.selectedLapIndex != selectedLapIndex ||
        oldDelegate.clampedLapIndex != clampedLapIndex ||
        oldDelegate.showPerLapCodes != showPerLapCodes ||
        !mapEquals(oldDelegate.lapEffectiveRunTypes, lapEffectiveRunTypes) ||
        !setEquals(
            oldDelegate.manualRunTypeLapIndices, manualRunTypeLapIndices);
  }
}

class _MiddleTelemetryPainter extends CustomPainter {
  final LapTrackGlobalSeries series;
  final LapTrackToggleState toggles;
  final List<EditableLap> laps;
  final LapFilterState filterState;
  final double viewStartM;
  final double viewEndM;
  final int? highlightedMarkerIndex;

  _MiddleTelemetryPainter({
    required this.series,
    required this.toggles,
    required this.laps,
    required this.filterState,
    required this.viewStartM,
    required this.viewEndM,
    this.highlightedMarkerIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final viewSpan = viewEndM - viewStartM;
    if (w <= 1 || h <= 6 || viewSpan <= 0) return;

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, h));

    // 1. Synchronized Faint Dashed Lap Boundary Drop-Lines
    for (int i = 0; i < laps.length - 1; i++) {
      final boundD = laps[i].endDistanceM;
      if (boundD < viewStartM - 1e-6 || boundD > viewEndM + 1e-6) continue;
      final bx = (((boundD - viewStartM) / viewSpan).clamp(0.0, 1.0)) * w;
      final isActive = highlightedMarkerIndex == i;
      final dropPaint = Paint()
        ..color = isActive
            ? LabTheme.primaryCyan.withOpacity(0.85)
            : LabTheme.textSecondary.withOpacity(0.28)
        ..strokeWidth = isActive ? 1.4 : 0.9;
      const double dash = 3.5;
      const double gap = 3.5;
      double y = 0.0;
      while (y < h) {
        canvas.drawLine(
          Offset(bx, y),
          Offset(bx, math.min(h, y + dash)),
          dropPaint,
        );
        y += dash + gap;
      }
    }

    // 2. Active Telemetry Layers on Zoom-Invariant Global Y-Axes (Back-to-Front)
    const double padY = 4.0;
    final double plotH = math.max(8.0, h - (2.0 * padY));
    final pts = series.points;
    final bounds = series.bounds;
    final avail = series.availability;

    if (pts.length >= 2) {
      double xForDist(double d) => ((d - viewStartM) / viewSpan) * w;

      bool inWindow(int idx) {
        final nextDist = idx + 1 < pts.length ? pts[idx + 1].distanceM : pts[idx].distanceM;
        final prevDist = idx > 0 ? pts[idx - 1].distanceM : pts[idx].distanceM;
        return nextDist >= viewStartM && prevDist <= viewEndM;
      }

      // Layer 1 (Back): Elevation Fill + Ridge Stroke
      if (toggles.showElevation && avail.hasValidElevationStream) {
        final elevSpan =
            math.max(1e-6, bounds.elevAxisMaxM - bounds.elevAxisMinM);
        final areaPath = Path();
        final ridgePath = Path();
        bool started = false;
        double lastX = 0.0;
        for (int i = 0; i < pts.length; i++) {
          final z = pts[i].altitudeM;
          if (z == null || !inWindow(i)) continue;
          final x = xForDist(pts[i].distanceM);
          final normY =
              ((z - bounds.elevAxisMinM) / elevSpan).clamp(0.0, 1.0);
          final y = padY + plotH * (1.0 - normY);
          if (!started) {
            areaPath.moveTo(x, h);
            areaPath.lineTo(x, y);
            ridgePath.moveTo(x, y);
            started = true;
          } else {
            areaPath.lineTo(x, y);
            ridgePath.lineTo(x, y);
          }
          lastX = x;
        }
        if (started) {
          areaPath.lineTo(lastX, h);
          areaPath.close();
          canvas.drawPath(
            areaPath,
            Paint()
              ..color = _LapEditorTrackState._kElevationFillColor
                  .withOpacity(0.26)
              ..style = PaintingStyle.fill,
          );
          canvas.drawPath(
            ridgePath,
            Paint()
              ..color = _LapEditorTrackState._kElevationRidgeColor
              ..strokeWidth = 1.5
              ..style = PaintingStyle.stroke,
          );
        }
      }

      // Layer 2 (Middle): Inverted Pace Curve (with moveTo breaks across stops)
      if (toggles.showPace && avail.hasValidPaceStream) {
        final paceSpan = math.max(
          1e-6,
          bounds.paceAxisMaxSecPerKm - bounds.paceAxisMinSecPerKm,
        );
        final pacePath = Path();
        bool started = false;
        for (int i = 0; i < pts.length; i++) {
          final pace = pts[i].paceSecPerKm;
          if (pace == null || !inWindow(i)) {
            started = false;
            continue;
          }
          final x = xForDist(pts[i].distanceM);
          final normInverted =
              ((pace - bounds.paceAxisMinSecPerKm) / paceSpan).clamp(0.0, 1.0);
          final y = padY + plotH * normInverted;
          if (!started) {
            pacePath.moveTo(x, y);
            started = true;
          } else {
            pacePath.lineTo(x, y);
          }
        }
        canvas.drawPath(
          pacePath,
          Paint()
            ..color = _LapEditorTrackState._kPaceColor
            ..strokeWidth = 1.6
            ..style = PaintingStyle.stroke,
        );
      }

      // Layer 3 (Front): Heart Rate Curve (standard axis)
      if (toggles.showHr && avail.hasValidHrStream) {
        final hrSpan = math.max(
          1e-6,
          bounds.hrAxisMaxBpm - bounds.hrAxisMinBpm,
        );
        final hrPath = Path();
        bool started = false;
        for (int i = 0; i < pts.length; i++) {
          final hr = pts[i].heartRateBpm;
          if (hr == null || !inWindow(i)) continue;
          final x = xForDist(pts[i].distanceM);
          final normY =
              ((hr - bounds.hrAxisMinBpm) / hrSpan).clamp(0.0, 1.0);
          final y = padY + plotH * (1.0 - normY);
          if (!started) {
            hrPath.moveTo(x, y);
            started = true;
          } else {
            hrPath.lineTo(x, y);
          }
        }
        if (started) {
          canvas.drawPath(
            hrPath,
            Paint()
              ..color = _LapEditorTrackState._kHrColor
              ..strokeWidth = 1.5
              ..style = PaintingStyle.stroke,
          );
        }
      }
    }

    // 3. In-Place Dimmed + Diagonal Hatched Shading over Excluded Laps
    final maskPaint = Paint()..color = Colors.black.withOpacity(0.55);
    for (final lap in laps) {
      if (filterState.isIncluded(lap)) continue;
      if (lap.endDistanceM < viewStartM || lap.startDistanceM > viewEndM) {
        continue;
      }
      final x0 =
          (((lap.startDistanceM - viewStartM) / viewSpan) * w).clamp(0.0, w);
      final x1 =
          (((lap.endDistanceM - viewStartM) / viewSpan) * w).clamp(0.0, w);
      if (x1 - x0 <= 0.5) continue;
      final rect = Rect.fromLTRB(x0, 0, x1, h);
      canvas.drawRect(rect, maskPaint);
      paintDiagonalHatch(
        canvas,
        rect,
        color: LabTheme.textMuted.withOpacity(0.20),
        spacing: 7.0,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MiddleTelemetryPainter oldDelegate) {
    return oldDelegate.series != series ||
        oldDelegate.toggles != toggles ||
        oldDelegate.laps != laps ||
        oldDelegate.filterState != filterState ||
        oldDelegate.viewStartM != viewStartM ||
        oldDelegate.viewEndM != viewEndM ||
        oldDelegate.highlightedMarkerIndex != highlightedMarkerIndex;
  }
}
