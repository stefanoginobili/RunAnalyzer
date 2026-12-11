import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/editable_lap.dart';
import '../../domain/models/heuristic_phase_detection.dart';
import '../../domain/models/lap_filter_state.dart';
import '../../domain/models/raw_fit_activity.dart';
import '../../domain/services/lap_editor_map_service.dart';
import '../../domain/services/lap_editor_service.dart';
import '../../l10n/app_strings.dart';
import '../common/discontinuity_painter.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';

/// Callback-driven 2-lane interactive Lap & Phase timeline with adjacent-lap
/// Duration + Distance pin-drag tooltips, 60 FPS cursor propagation, and a
/// fixed-height live hover/scrub telemetry strip (§13.3 & §14.5.3).
class LapEditorTrack extends StatefulWidget {
  final AppLocale locale;
  final PreparedRawActivity prepared;
  final double rawTotalDist;
  final List<EditableLap> laps;
  final LapFilterState filterState;
  final int? selectedLapIndex;
  final ValueNotifier<double?>? cursorDistanceM;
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
    required this.onMoveLapBoundary,
    required this.onTimelineTap,
  });

  @override
  State<LapEditorTrack> createState() => _LapEditorTrackState();
}

class _LapEditorTrackState extends State<LapEditorTrack> {
  static const double _kTrackHorizontalInset = 14.0;
  static const double _kPinHitRadiusPx = 11.0;
  static const double _kMinZoom = 1.0;
  static const double _kMaxZoom = 10.0;

  int? _pendingDragMarkerIndex;
  int? _draggingMarkerIndex;
  double? _draggingMarkerDistanceM;
  int? _hoveredMarkerIndex;

  double _zoomFactor = _kMinZoom;
  double _viewStartM = 0.0;
  double? _panBaseViewStartM;
  double? _panStartFocalDx;
  double? _pinchBaseZoom;
  double? _pinchBaseViewStartM;
  double? _pinchAnchorDistM;
  bool _middleScrubActive = false;

  double get _visibleSpanM {
    if (widget.rawTotalDist <= 0.0) return 0.0;
    return widget.rawTotalDist / _zoomFactor;
  }

  double get _clampedViewStartM {
    if (widget.rawTotalDist <= 0.0 || _zoomFactor <= 1.0001) return 0.0;
    final maxStart = math.max(0.0, widget.rawTotalDist - _visibleSpanM);
    return _viewStartM.clamp(0.0, maxStart).toDouble();
  }

  double get _viewEndM => _clampedViewStartM + _visibleSpanM;

  @override
  void didUpdateWidget(covariant LapEditorTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.prepared != oldWidget.prepared ||
        widget.rawTotalDist != oldWidget.rawTotalDist) {
      _pendingDragMarkerIndex = null;
      _draggingMarkerIndex = null;
      _draggingMarkerDistanceM = null;
      _hoveredMarkerIndex = null;
      _zoomFactor = _kMinZoom;
      _viewStartM = 0.0;
      _clearGestureModes();
    } else if (_draggingMarkerIndex != null &&
        _draggingMarkerIndex! >= widget.laps.length - 1) {
      _draggingMarkerIndex = null;
      _draggingMarkerDistanceM = null;
    }
  }

  void _clearGestureModes() {
    _pendingDragMarkerIndex = null;
    _panBaseViewStartM = null;
    _panStartFocalDx = null;
    _pinchBaseZoom = null;
    _pinchBaseViewStartM = null;
    _pinchAnchorDistM = null;
    _middleScrubActive = false;
  }

  void _setZoomAtAnchor({
    required double nextZoom,
    double anchorFrac = 0.5,
  }) {
    final total = widget.rawTotalDist;
    if (total <= 0.0) return;
    final clampedZoom = nextZoom.clamp(_kMinZoom, _kMaxZoom).toDouble();
    final snappedZoom = (clampedZoom < _zoomFactor && clampedZoom <= 1.02)
        ? _kMinZoom
        : clampedZoom;
    final oldStart = _clampedViewStartM;
    final oldSpan = total / _zoomFactor;
    final clampedAnchor = anchorFrac.clamp(0.0, 1.0).toDouble();
    final anchorDistM = oldStart + clampedAnchor * oldSpan;
    final newSpan = total / snappedZoom;
    final maxStart = math.max(0.0, total - newSpan);
    final nextStart = (snappedZoom <= 1.0001)
        ? 0.0
        : (anchorDistM - clampedAnchor * newSpan)
            .clamp(0.0, maxStart)
            .toDouble();
    setState(() {
      _zoomFactor = snappedZoom;
      _viewStartM = nextStart;
    });
  }

  void _resetZoom() {
    if (_zoomFactor <= 1.0001 && _viewStartM <= 1e-6) return;
    setState(() {
      _zoomFactor = _kMinZoom;
      _viewStartM = 0.0;
    });
  }

  void _handlePointerSignal(PointerSignalEvent event, double innerWidth) {
    if (event is! PointerScrollEvent || widget.rawTotalDist <= 0.0) return;
    if (event.scrollDelta.dy.abs() < 0.01) return;
    if (event.scrollDelta.dy > 0 && _zoomFactor <= 1.0001) return;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (PointerSignalEvent resolved) {
        if (resolved is! PointerScrollEvent || !mounted) return;
        final clampedDy =
            resolved.scrollDelta.dy.clamp(-120.0, 120.0).toDouble();
        final factor = math.exp(-clampedDy * 0.0012);
        final anchorFrac =
            ((resolved.localPosition.dx - _kTrackHorizontalInset) / innerWidth)
                .clamp(0.0, 1.0)
                .toDouble();
        _setZoomAtAnchor(
          nextZoom: _zoomFactor * factor,
          anchorFrac: anchorFrac,
        );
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
    if (_zoomFactor > 1.0001) {
      _panBaseViewStartM = vStart;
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
        _panBaseViewStartM != null &&
        _zoomFactor > 1.0001) {
      final deltaDx = details.localPosition.dx - _panStartFocalDx!;
      final visibleSpan = _visibleSpanM;
      final deltaMeters = (deltaDx / innerWidth) * visibleSpan;
      final maxStart = math.max(0.0, total - visibleSpan);
      final nextStart =
          (_panBaseViewStartM! - deltaMeters).clamp(0.0, maxStart).toDouble();
      if ((nextStart - _viewStartM).abs() > 1e-4) {
        setState(() {
          _viewStartM = nextStart;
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
    final vStart = _clampedViewStartM;
    final vSpan = _visibleSpanM;
    _clearGestureModes();
    _pinchBaseZoom = _zoomFactor;
    _pinchBaseViewStartM = vStart;
    _pinchAnchorDistM = _dxToDistance(
      details.localFocalPoint.dx,
      innerWidth,
      viewStartM: vStart,
      visibleSpanM: vSpan,
    );
  }

  void _handlePinchUpdate(ScaleUpdateDetails details, double innerWidth) {
    final total = widget.rawTotalDist;
    if (total <= 0.0) return;
    _pinchBaseZoom ??= _zoomFactor;
    _pinchBaseViewStartM ??= _clampedViewStartM;
    _pinchAnchorDistM ??= _dxToDistance(
      details.localFocalPoint.dx,
      innerWidth,
      viewStartM: _clampedViewStartM,
      visibleSpanM: _visibleSpanM,
    );
    final rawNext = (_pinchBaseZoom! * math.max(0.1, details.scale))
        .clamp(_kMinZoom, _kMaxZoom)
        .toDouble();
    final nextZoom =
        (rawNext < _zoomFactor && rawNext <= 1.02) ? _kMinZoom : rawNext;
    final newSpan = total / nextZoom;
    final focalFrac =
        ((details.localFocalPoint.dx - _kTrackHorizontalInset) / innerWidth)
            .clamp(0.0, 1.0)
            .toDouble();
    final maxStart = math.max(0.0, total - newSpan);
    final nextStart = (nextZoom <= 1.0001)
        ? 0.0
        : (_pinchAnchorDistM! - focalFrac * newSpan)
            .clamp(0.0, maxStart)
            .toDouble();
    setState(() {
      _zoomFactor = nextZoom;
      _viewStartM = nextStart;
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
                            : (_zoomFactor > 1.0001
                                ? SystemMouseCursors.grab
                                : SystemMouseCursors.click),
                        painter: _TopLapRibbonPainter(
                          laps: previewLaps,
                          filterState: filterState,
                          viewStartM: vStart,
                          viewEndM: vEnd,
                          highlightedMarkerIndex:
                              dragIdx ?? _hoveredMarkerIndex,
                          selectedLapIndex: widget.selectedLapIndex,
                          clampedLapIndex: clampedLapIndex,
                        ),
                      ),

                      const Divider(height: 1, color: LabTheme.border),

                      // 2. Middle Lane: Full-Run GAP+HR Sparkline + Hover/Pan/Pinch Scrub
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
                        cursor: _zoomFactor > 1.0001
                            ? SystemMouseCursors.grab
                            : SystemMouseCursors.click,
                        painter: _MiddleSparklinePainter(
                          sparkline: widget.prepared.fullSparkline,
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
        SizedBox(
          height: 4.0,
          child: (_zoomFactor > 1.0001 && widget.rawTotalDist > 0.0)
              ? Container(
                  key: const ValueKey('lap_timeline_viewport_indicator'),
                  decoration: BoxDecoration(
                    color: LabTheme.cardSurfaceLight,
                    borderRadius: BorderRadius.circular(2.0),
                    border: Border.all(
                      color: LabTheme.border.withOpacity(0.6),
                      width: 0.5,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2.0),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _ViewportIndicatorPainter(
                          startFraction:
                              _clampedViewStartM / widget.rawTotalDist,
                          widthFraction: (_visibleSpanM / widget.rawTotalDist)
                              .clamp(0.02, 1.0),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),

        const SizedBox(height: 6),

        // 3. Fixed-Height Zero-Flicker Live Hover / Scrub Telemetry Strip (§13.3.2)
        _buildHoverTelemetryStrip(
          s: s,
          laps: previewLaps,
          isMobile: isMobile,
        ),

        const SizedBox(height: 6),

        // 4. Compact Legend, Zoom Controls & Interaction Hint Bar
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _legendItem(LabTheme.primaryCyan, s.trimLegendGapSpeed),
                  _legendItem(LabTheme.actionRed, s.trimLegendHeartRate),
                  if (hasPhases) ...[
                    _legendItem(LabTheme.monitorAmber, s.lapPhaseWarmup),
                    _legendItem(LabTheme.optimalGreen, s.lapPhaseActive),
                    _legendItem(LabTheme.accentIndigo, s.lapPhaseRest),
                    _legendItem(LabTheme.accentPurple, s.lapPhaseCooldown),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            _buildTimelineZoomControls(s),
          ],
        ),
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

  Widget _buildHoverTelemetryStrip({
    required AppStrings s,
    required List<EditableLap> laps,
    required bool isMobile,
  }) {
    final containerConstraints = BoxConstraints(minHeight: isMobile ? 48.0 : 34.0);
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
            : s.lapModalPaceStopLabel;
        final gapStr = t.smoothed5sGapSecPerKm != null
            ? '${_formatPace(t.smoothed5sGapSecPerKm!)} /km'
            : '—';
        final altStr =
            t.altitudeM != null ? '${t.altitudeM!.toStringAsFixed(1)} m' : '—';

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
              ),
              _telemetryReadoutChip(
                label:
                    '${s.lapModalPaceLabel} $paceStr • ${s.lapModalGapLabel} $gapStr',
              ),
              if (t.heartRateBpm != null)
                _telemetryReadoutChip(
                  label: '${t.heartRateBpm!.round()} ${s.lapModalHrUnit}',
                  accent: LabTheme.actionRed,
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
      _SinglePointerHorizontalDragGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<
              _SinglePointerHorizontalDragGestureRecognizer>(
        () => _SinglePointerHorizontalDragGestureRecognizer(debugOwner: this),
        (_SinglePointerHorizontalDragGestureRecognizer instance) {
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
      _PinchScaleGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<_PinchScaleGestureRecognizer>(
        () => _PinchScaleGestureRecognizer(debugOwner: this),
        (_PinchScaleGestureRecognizer instance) {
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

  Widget _buildTimelineZoomControls(AppStrings s) {
    final bool canZoomOut = _zoomFactor > 1.0001;
    final bool canZoomIn = _zoomFactor < _kMaxZoom - 0.01;
    return Container(
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: LabTheme.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: s.lapTimelineZoomOutTooltip,
            child: InkWell(
              key: const ValueKey('lap_timeline_zoom_out_btn'),
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(6)),
              onTap: canZoomOut
                  ? () => _setZoomAtAnchor(nextZoom: _zoomFactor / 1.5)
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Icon(
                  Icons.remove,
                  size: 13,
                  color: canZoomOut
                      ? LabTheme.textPrimary
                      : LabTheme.textMuted.withOpacity(0.45),
                ),
              ),
            ),
          ),
          Container(width: 1, height: 14, color: LabTheme.border),
          Tooltip(
            message: s.lapTimelineZoomResetTooltip,
            child: InkWell(
              key: const ValueKey('lap_timeline_zoom_reset_btn'),
              onTap: canZoomOut ? _resetZoom : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                child: Text(
                  '${_zoomFactor.toStringAsFixed(1)}×',
                  style: TextStyle(
                    color: canZoomOut
                        ? LabTheme.primaryCyan
                        : LabTheme.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          Container(width: 1, height: 14, color: LabTheme.border),
          Tooltip(
            message: s.lapTimelineZoomInTooltip,
            child: InkWell(
              key: const ValueKey('lap_timeline_zoom_in_btn'),
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(6)),
              onTap: canZoomIn
                  ? () => _setZoomAtAnchor(nextZoom: _zoomFactor * 1.5)
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Icon(
                  Icons.add,
                  size: 13,
                  color: canZoomIn
                      ? LabTheme.textPrimary
                      : LabTheme.textMuted.withOpacity(0.45),
                ),
              ),
            ),
          ),
        ],
      ),
    );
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
  final List<EditableLap> laps;
  final LapFilterState filterState;
  final double viewStartM;
  final double viewEndM;
  final int? highlightedMarkerIndex;
  final int? selectedLapIndex;
  final int? clampedLapIndex;

  _TopLapRibbonPainter({
    required this.laps,
    required this.filterState,
    required this.viewStartM,
    required this.viewEndM,
    this.highlightedMarkerIndex,
    this.selectedLapIndex,
    this.clampedLapIndex,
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
        final tp = TextPainter(
          text: TextSpan(
            text: 'L${lap.lapIndex}',
            style: TextStyle(
              color: isExcluded ? LabTheme.textMuted : Colors.white,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              fontFamily: 'Roboto',
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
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
    return oldDelegate.laps != laps ||
        oldDelegate.filterState != filterState ||
        oldDelegate.viewStartM != viewStartM ||
        oldDelegate.viewEndM != viewEndM ||
        oldDelegate.highlightedMarkerIndex != highlightedMarkerIndex ||
        oldDelegate.selectedLapIndex != selectedLapIndex ||
        oldDelegate.clampedLapIndex != clampedLapIndex;
  }
}

class _MiddleSparklinePainter extends CustomPainter {
  final List<FullRunSparklinePoint> sparkline;
  final List<EditableLap> laps;
  final LapFilterState filterState;
  final double viewStartM;
  final double viewEndM;
  final int? highlightedMarkerIndex;

  _MiddleSparklinePainter({
    required this.sparkline,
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

    // 2. Normalized Full-Run GAP Speed & Heart Rate Sparklines
    const double padY = 4.0;
    final double plotH = math.max(8.0, h - (2.0 * padY));

    if (sparkline.length >= 2) {
      final gapVals = sparkline.map((p) => p.gapSpeedMs).toList();
      final minGap = math.max(1.2, gapVals.reduce(math.min) * 0.94);
      final maxGap = math.max(minGap + 0.5, gapVals.reduce(math.max) * 1.04);

      final gapPath = Path();
      bool startedGap = false;
      for (int i = 0; i < sparkline.length; i++) {
        final p = sparkline[i];
        final nextDist = i + 1 < sparkline.length ? sparkline[i + 1].distanceM : p.distanceM;
        final prevDist = i > 0 ? sparkline[i - 1].distanceM : p.distanceM;
        if (nextDist < viewStartM || prevDist > viewEndM) continue;
        final x = ((p.distanceM - viewStartM) / viewSpan) * w;
        final normY =
            ((p.gapSpeedMs - minGap) / (maxGap - minGap)).clamp(0.0, 1.0);
        final y = padY + plotH * (1.0 - normY);
        if (!startedGap) {
          gapPath.moveTo(x, y);
          startedGap = true;
        } else {
          gapPath.lineTo(x, y);
        }
      }
      if (startedGap) {
        canvas.drawPath(
          gapPath,
          Paint()
            ..color = LabTheme.primaryCyan.withOpacity(0.92)
            ..strokeWidth = 1.6
            ..style = PaintingStyle.stroke,
        );
      }

      final hrVals =
          sparkline.map((p) => p.heartRateBpm).whereType<double>().toList();
      if (hrVals.length >= 2) {
        final minHr = math.max(60.0, hrVals.reduce(math.min) - 5.0);
        final maxHr = math.max(minHr + 10.0, hrVals.reduce(math.max) + 4.0);
        final hrPath = Path();
        bool started = false;
        for (int i = 0; i < sparkline.length; i++) {
          final p = sparkline[i];
          if (p.heartRateBpm == null) continue;
          final nextDist = i + 1 < sparkline.length ? sparkline[i + 1].distanceM : p.distanceM;
          final prevDist = i > 0 ? sparkline[i - 1].distanceM : p.distanceM;
          if (nextDist < viewStartM || prevDist > viewEndM) continue;
          final x = ((p.distanceM - viewStartM) / viewSpan) * w;
          final normY =
              ((p.heartRateBpm! - minHr) / (maxHr - minHr)).clamp(0.0, 1.0);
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
              ..color = LabTheme.actionRed.withOpacity(0.85)
              ..strokeWidth = 1.4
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
      final x0 = (((lap.startDistanceM - viewStartM) / viewSpan) * w).clamp(0.0, w);
      final x1 = (((lap.endDistanceM - viewStartM) / viewSpan) * w).clamp(0.0, w);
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
  bool shouldRepaint(covariant _MiddleSparklinePainter oldDelegate) {
    return oldDelegate.sparkline != sparkline ||
        oldDelegate.laps != laps ||
        oldDelegate.filterState != filterState ||
        oldDelegate.viewStartM != viewStartM ||
        oldDelegate.viewEndM != viewEndM ||
        oldDelegate.highlightedMarkerIndex != highlightedMarkerIndex;
  }
}

class _ViewportIndicatorPainter extends CustomPainter {
  final double startFraction;
  final double widthFraction;

  const _ViewportIndicatorPainter({
    required this.startFraction,
    required this.widthFraction,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final left = (startFraction.clamp(0.0, 1.0)) * size.width;
    final width = (widthFraction.clamp(0.02, 1.0)) * size.width;
    final clampedLeft = math.min(left, math.max(0.0, size.width - width));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(clampedLeft, 0, width, size.height),
        const Radius.circular(2.0),
      ),
      Paint()..color = LabTheme.primaryCyan.withOpacity(0.85),
    );
  }

  @override
  bool shouldRepaint(covariant _ViewportIndicatorPainter oldDelegate) {
    return oldDelegate.startFraction != startFraction ||
        oldDelegate.widthFraction != widthFraction;
  }
}

/// Horizontal drag recognizer with standard 18 px touch slop that yields cleanly
/// when a second pointer arrives so 2-finger pinch-to-zoom can take over.
class _SinglePointerHorizontalDragGestureRecognizer
    extends HorizontalDragGestureRecognizer {
  _SinglePointerHorizontalDragGestureRecognizer({super.debugOwner});

  final Set<int> _tracked = <int>{};
  bool _accepted = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_tracked.isNotEmpty) {
      if (!_accepted) {
        resolve(GestureDisposition.rejected);
      }
      return;
    }
    _tracked.add(event.pointer);
    super.addAllowedPointer(event);
  }

  @override
  void acceptGesture(int pointer) {
    _accepted = true;
    super.acceptGesture(pointer);
  }

  @override
  void rejectGesture(int pointer) {
    _tracked.remove(pointer);
    super.rejectGesture(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _tracked.clear();
    _accepted = false;
    super.didStopTrackingLastPointer(pointer);
  }
}

/// Scale recognizer restricted to multi-finger pinch (or trackpad pan-zoom) so
/// 1-finger pin dragging and vertical page scrolling keep normal touch slop.
class _PinchScaleGestureRecognizer extends ScaleGestureRecognizer {
  _PinchScaleGestureRecognizer({super.debugOwner});

  final Set<int> _pointers = <int>{};
  final Set<int> _panZoomPointers = <int>{};

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _pointers.add(event.pointer);
    super.addAllowedPointer(event);
  }

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    _panZoomPointers.add(event.pointer);
    super.addAllowedPointerPanZoom(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _pointers.remove(event.pointer);
    } else if (event is PointerPanZoomEndEvent) {
      _panZoomPointers.remove(event.pointer);
    }
    super.handleEvent(event);
  }

  @override
  void rejectGesture(int pointer) {
    _pointers.remove(pointer);
    _panZoomPointers.remove(pointer);
    super.rejectGesture(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointers.clear();
    _panZoomPointers.clear();
    super.didStopTrackingLastPointer(pointer);
  }

  @override
  void resolve(GestureDisposition disposition) {
    if (disposition == GestureDisposition.accepted &&
        _pointers.length < 2 &&
        _panZoomPointers.isEmpty) {
      return;
    }
    super.resolve(disposition);
  }
}
