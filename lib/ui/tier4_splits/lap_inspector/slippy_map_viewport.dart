import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/lap_inspector_data.dart';
import '../../../domain/models/raw_fit_activity.dart';
import '../../../domain/models/runner_profile.dart';
import '../../../domain/models/session_run_type.dart';
import '../../../domain/services/lap_inspector_service.dart';
import '../../../domain/services/web_mercator_projection.dart';
import '../../theme/lab_theme.dart';
import 'map_tile_provider.dart';

/// Lightweight imperative camera controller for [SlippyMapViewport].
class SlippyMapController extends ChangeNotifier {
  int _fitLapRequestCount = 0;
  int _fitFullRunRequestCount = 0;
  int _zoomDeltaRequestCount = 0;
  double _pendingZoomDelta = 0.0;

  int get fitLapRequestCount => _fitLapRequestCount;
  int get fitFullRunRequestCount => _fitFullRunRequestCount;
  int get zoomDeltaRequestCount => _zoomDeltaRequestCount;
  double get pendingZoomDelta => _pendingZoomDelta;

  void requestFitLap() {
    _fitLapRequestCount++;
    notifyListeners();
  }

  void requestFitFullRun() {
    _fitFullRunRequestCount++;
    notifyListeners();
  }

  void requestZoomDelta(double delta) {
    _pendingZoomDelta = delta;
    _zoomDeltaRequestCount++;
    notifyListeners();
  }
}

/// Pure-Flutter Web Mercator XYZ slippy map viewport with native over-zoom scaling,
/// scroll-safe pan/pinch & modifier-gated wheel zoom, 3-layer route rendering,
/// and 60 FPS ValueListenable scrub beacon isolation.
class SlippyMapViewport extends StatefulWidget {
  final LapInspectorData data;
  final MapTileStyle tileStyle;
  final MapRouteColorMode colorMode;
  final RunnerProfile profile;
  final SessionRunType runType;
  final ValueListenable<double?> scrubFraction;
  final SlippyMapController controller;

  const SlippyMapViewport({
    super.key,
    required this.data,
    required this.tileStyle,
    required this.colorMode,
    required this.profile,
    required this.runType,
    required this.scrubFraction,
    required this.controller,
  });

  /// Selects the sharpest native integer tile zoom for display [zoom] and
  /// [devicePixelRatio] without upscaling 256 px tiles above 1.0x when native
  /// tiles exist (biasing slightly upward on HiDPI/Retina displays so labels
  /// and roads stay crisp).
  static int selectTileZoom({
    required double zoom,
    required int maxNativeZoom,
    double devicePixelRatio = 1.0,
  }) {
    final hiDpiBias = devicePixelRatio >= 1.5 ? 0.25 : 0.0;
    return (zoom + hiDpiBias).ceil().clamp(0, maxNativeZoom);
  }

  @override
  State<SlippyMapViewport> createState() => _SlippyMapViewportState();
}

class _SlippyMapViewportState extends State<SlippyMapViewport>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;

  double _centerLat = 0.0;
  double _centerLon = 0.0;
  double _zoom = 14.0;
  bool _cameraInitialized = false;
  Size _lastViewportSize = Size.zero;

  double _animStartLat = 0.0;
  double _animStartLon = 0.0;
  double _animStartZoom = 14.0;
  double _animEndLat = 0.0;
  double _animEndLon = 0.0;
  double _animEndZoom = 14.0;

  int _seenFitLap = 0;
  int _seenFitFullRun = 0;
  int _seenZoomDelta = 0;

  // Scale / pan gesture anchor state
  Offset? _gestureStartFocal;
  double _gestureStartZoom = 14.0;
  double _gestureStartCenterLat = 0.0;
  double _gestureStartCenterLon = 0.0;

  @override
  void initState() {
    super.initState();
    _seenFitLap = widget.controller.fitLapRequestCount;
    _seenFitFullRun = widget.controller.fitFullRunRequestCount;
    _seenZoomDelta = widget.controller.zoomDeltaRequestCount;
    widget.controller.addListener(_onCameraCommand);

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(_onAnimationTick);
  }

  @override
  void didUpdateWidget(SlippyMapViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onCameraCommand);
      _seenFitLap = widget.controller.fitLapRequestCount;
      _seenFitFullRun = widget.controller.fitFullRunRequestCount;
      _seenZoomDelta = widget.controller.zoomDeltaRequestCount;
      widget.controller.addListener(_onCameraCommand);
    }
    if (oldWidget.data.lapIndex != widget.data.lapIndex &&
        _lastViewportSize.width > 1 &&
        _lastViewportSize.height > 1) {
      _animateFitBounds(widget.data.selectedLapBounds);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onCameraCommand);
    _animController.dispose();
    super.dispose();
  }

  void _onAnimationTick() {
    final t = Curves.easeOutCubic.transform(_animController.value);
    setState(() {
      _centerLat = _animStartLat + (_animEndLat - _animStartLat) * t;
      _centerLon = _animStartLon + (_animEndLon - _animStartLon) * t;
      _zoom = _animStartZoom + (_animEndZoom - _animStartZoom) * t;
    });
  }

  void _onCameraCommand() {
    if (_lastViewportSize.width <= 1 || _lastViewportSize.height <= 1) return;
    final ctrl = widget.controller;
    if (ctrl.fitLapRequestCount != _seenFitLap) {
      _seenFitLap = ctrl.fitLapRequestCount;
      _animateFitBounds(widget.data.selectedLapBounds);
    } else if (ctrl.fitFullRunRequestCount != _seenFitFullRun) {
      _seenFitFullRun = ctrl.fitFullRunRequestCount;
      _animateFitBounds(widget.data.fullRunBounds);
    } else if (ctrl.zoomDeltaRequestCount != _seenZoomDelta) {
      _seenZoomDelta = ctrl.zoomDeltaRequestCount;
      final nextZoom = (_zoom + ctrl.pendingZoomDelta).clamp(
        WebMercatorProjection.minZoom,
        WebMercatorProjection.maxZoom,
      );
      _animateTo(_centerLat, _centerLon, nextZoom);
    }
  }

  void _animateFitBounds(GeoBounds bounds) {
    final fit = WebMercatorProjection.fitBounds(
      bounds: bounds,
      viewportWidthPx: _lastViewportSize.width,
      viewportHeightPx: _lastViewportSize.height,
    );
    _animateTo(fit.centerLatDeg, fit.centerLonDeg, fit.zoom);
  }

  void _animateTo(double lat, double lon, double zoom) {
    _animStartLat = _centerLat;
    _animStartLon = _centerLon;
    _animStartZoom = _zoom;
    _animEndLat = lat;
    _animEndLon = lon;
    _animEndZoom = zoom;
    _animController.forward(from: 0.0);
  }

  void _handleScaleStart(ScaleStartDetails details) {
    _animController.stop();
    _gestureStartFocal = details.localFocalPoint;
    _gestureStartZoom = _zoom;
    _gestureStartCenterLat = _centerLat;
    _gestureStartCenterLon = _centerLon;
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) {
    if (_gestureStartFocal == null) return;
    final nextZoom =
        (_gestureStartZoom + math.log(math.max(0.01, details.scale)) / math.ln2)
            .clamp(WebMercatorProjection.minZoom, WebMercatorProjection.maxZoom);

    final startCenterWorld = WebMercatorProjection.latLonToWorldPixel(
      _gestureStartCenterLat,
      _gestureStartCenterLon,
      _gestureStartZoom,
    );

    final halfW = _lastViewportSize.width / 2.0;
    final halfH = _lastViewportSize.height / 2.0;
    final anchorWorldX = startCenterWorld.x + (_gestureStartFocal!.dx - halfW);
    final anchorWorldY = startCenterWorld.y + (_gestureStartFocal!.dy - halfH);
    final anchorGeo = WebMercatorProjection.worldPixelToLatLon(
      anchorWorldX,
      anchorWorldY,
      _gestureStartZoom,
    );

    final anchorAtNextZoom = WebMercatorProjection.latLonToWorldPixel(
      anchorGeo.latDeg,
      anchorGeo.lonDeg,
      nextZoom,
    );
    final nextCenterWorldX =
        anchorAtNextZoom.x - (details.localFocalPoint.dx - halfW);
    final nextCenterWorldY =
        anchorAtNextZoom.y - (details.localFocalPoint.dy - halfH);
    final nextCenter = WebMercatorProjection.worldPixelToLatLon(
      nextCenterWorldX,
      nextCenterWorldY,
      nextZoom,
    );

    setState(() {
      _zoom = nextZoom;
      _centerLat = nextCenter.latDeg;
      _centerLon = nextCenter.lonDeg;
    });
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final isModifierHeld = HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (!isModifierHeld) {
      // Scroll-safe US-13 contract: raw wheel/trackpad always bubbles to parent Scrollable.
      return;
    }

    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (PointerSignalEvent resolved) {
        if (resolved is! PointerScrollEvent || !mounted) return;
        _animController.stop();
        final zoomStep = resolved.scrollDelta.dy < 0 ? 0.45 : -0.45;
        final nextZoom = (_zoom + zoomStep).clamp(
          WebMercatorProjection.minZoom,
          WebMercatorProjection.maxZoom,
        );
        if ((nextZoom - _zoom).abs() < 1e-6) return;

        final centerWorld = WebMercatorProjection.latLonToWorldPixel(
          _centerLat,
          _centerLon,
          _zoom,
        );
        final halfW = _lastViewportSize.width / 2.0;
        final halfH = _lastViewportSize.height / 2.0;
        final cursorGeo = WebMercatorProjection.worldPixelToLatLon(
          centerWorld.x + (resolved.localPosition.dx - halfW),
          centerWorld.y + (resolved.localPosition.dy - halfH),
          _zoom,
        );
        final cursorNext = WebMercatorProjection.latLonToWorldPixel(
          cursorGeo.latDeg,
          cursorGeo.lonDeg,
          nextZoom,
        );
        final nextCenter = WebMercatorProjection.worldPixelToLatLon(
          cursorNext.x - (resolved.localPosition.dx - halfW),
          cursorNext.y - (resolved.localPosition.dy - halfH),
          nextZoom,
        );
        setState(() {
          _zoom = nextZoom;
          _centerLat = nextCenter.latDeg;
          _centerLon = nextCenter.lonDeg;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tileBuilder = LapMapTileProviderScope.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final viewportSize = Size(width, height);

        if (!_cameraInitialized && width > 1.0 && height > 1.0) {
          final fit = WebMercatorProjection.fitBounds(
            bounds: widget.data.selectedLapBounds,
            viewportWidthPx: width,
            viewportHeightPx: height,
          );
          _centerLat = fit.centerLatDeg;
          _centerLon = fit.centerLonDeg;
          _zoom = fit.zoom;
          _cameraInitialized = true;
        }
        _lastViewportSize = viewportSize;

        final centerWorld = WebMercatorProjection.latLonToWorldPixel(
          _centerLat,
          _centerLon,
          _zoom,
        );
        final topLeftWorldX = centerWorld.x - (width / 2.0);
        final topLeftWorldY = centerWorld.y - (height / 2.0);

        final dpr = MediaQuery.devicePixelRatioOf(context);
        final tileZ = SlippyMapViewport.selectTileZoom(
          zoom: _zoom,
          maxNativeZoom: widget.tileStyle.maxNativeZoom,
          devicePixelRatio: dpr,
        );
        final tileScale = math.pow(2.0, _zoom - tileZ).toDouble();
        final renderedTileSize = WebMercatorProjection.tileSize * tileScale;
        final nTiles = 1 << tileZ;

        final minTileX = (topLeftWorldX / renderedTileSize).floor();
        final maxTileX = ((topLeftWorldX + width) / renderedTileSize).floor();
        final minTileY =
            (topLeftWorldY / renderedTileSize).floor().clamp(0, nTiles - 1);
        final maxTileY = ((topLeftWorldY + height) / renderedTileSize)
            .floor()
            .clamp(0, nTiles - 1);

        final tileWidgets = <Widget>[];
        for (int ty = minTileY; ty <= maxTileY; ty++) {
          for (int tx = minTileX; tx <= maxTileX; tx++) {
            final wrappedX = ((tx % nTiles) + nTiles) % nTiles;
            final left = tx * renderedTileSize - topLeftWorldX;
            final top = ty * renderedTileSize - topLeftWorldY;
            tileWidgets.add(
              Positioned(
                key: ValueKey(
                  'map_tile_${widget.tileStyle.name}_${tileZ}_${wrappedX}_$ty',
                ),
                left: left,
                top: top,
                width: renderedTileSize + 0.6,
                height: renderedTileSize + 0.6,
                child: tileBuilder(
                  context,
                  tileZ,
                  wrappedX,
                  ty,
                  widget.tileStyle,
                ),
              ),
            );
          }
        }

        return ClipRect(
          child: Listener(
            onPointerSignal: _handlePointerSignal,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: _handleScaleStart,
              onScaleUpdate: _handleScaleUpdate,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: Stack(
                      fit: StackFit.expand,
                      children: tileWidgets,
                    ),
                  ),
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: _LapRoutePainter(
                        data: widget.data,
                        tileStyle: widget.tileStyle,
                        colorMode: widget.colorMode,
                        profile: widget.profile,
                        runType: widget.runType,
                        zoom: _zoom,
                        topLeftWorldX: topLeftWorldX,
                        topLeftWorldY: topLeftWorldY,
                      ),
                    ),
                  ),
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: _ScrubBeaconPainter(
                        data: widget.data,
                        zoom: _zoom,
                        topLeftWorldX: topLeftWorldX,
                        topLeftWorldY: topLeftWorldY,
                        scrubFraction: widget.scrubFraction,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LapRoutePainter extends CustomPainter {
  final LapInspectorData data;
  final MapTileStyle tileStyle;
  final MapRouteColorMode colorMode;
  final RunnerProfile profile;
  final SessionRunType runType;
  final double zoom;
  final double topLeftWorldX;
  final double topLeftWorldY;

  const _LapRoutePainter({
    required this.data,
    required this.tileStyle,
    required this.colorMode,
    required this.profile,
    required this.runType,
    required this.zoom,
    required this.topLeftWorldX,
    required this.topLeftWorldY,
  });

  Offset _project(double latDeg, double lonDeg) {
    final w = WebMercatorProjection.latLonToWorldPixel(latDeg, lonDeg, zoom);
    return Offset(w.x - topLeftWorldX, w.y - topLeftWorldY);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Layer 1 (Bottom): Excluded Laps — muted slate dashed
    final excludedPaint = Paint()
      ..color = const Color(0xFF64748B).withOpacity(0.40)
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final poly in data.excludedContextPolylines) {
      for (final seg in poly.subSegments) {
        _drawDashedPolyline(canvas, seg, excludedPaint, 6.0, 4.0);
      }
    }

    // Layer 2 (Middle): Included Non-Selected Laps — context solid stroke
    final contextColor = tileStyle.isDarkBasemap
        ? const Color(0xFF38BDF8)
        : const Color(0xFF0284C7);
    final includedPaint = Paint()
      ..color = contextColor.withOpacity(0.52)
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final poly in data.includedContextPolylines) {
      for (final seg in poly.subSegments) {
        _drawSolidPolyline(canvas, seg, includedPaint);
      }
    }

    // Layer 3 (Top Foreground): Selected Lap
    final selected = data.selectedLapPolyline;
    final haloPaint = Paint()
      ..color = const Color(0xFF0B0F19).withOpacity(0.88)
      ..strokeWidth = 8.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final seg in selected.subSegments) {
      _drawSolidPolyline(canvas, seg, haloPaint);
    }

    if (colorMode == MapRouteColorMode.highlight) {
      final fgPaint = Paint()
        ..color = _phaseColor(selected.lapPhase)
        ..strokeWidth = 4.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final seg in selected.subSegments) {
        _drawSolidPolyline(canvas, seg, fgPaint);
      }
    } else {
      final segPaint = Paint()
        ..strokeWidth = 4.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final seg in selected.subSegments) {
        if (seg.length < 2) continue;
        Offset prevPt = _project(seg.first.latitudeDeg, seg.first.longitudeDeg);
        for (int i = 1; i < seg.length; i++) {
          final a = seg[i - 1];
          final b = seg[i];
          final currPt = _project(b.latitudeDeg, b.longitudeDeg);
          segPaint.color = colorMode == MapRouteColorMode.grade
              ? _gradeColor(0.5 * (a.gradePercent + b.gradePercent))
              : _paceColor(
                  0.5 * (a.smoothed5sSpeedMs + b.smoothed5sSpeedMs),
                );
          canvas.drawLine(prevPt, currPt, segPaint);
          prevPt = currPt;
        }
      }
    }

    // Directional Chevrons
    for (final chevron in selected.chevrons) {
      final pos = _project(chevron.latitudeDeg, chevron.longitudeDeg);
      _drawChevron(canvas, pos, chevron.bearingRad);
    }

    // Start (A) and End (B) circular pins with closed-loop overlap guard
    final startPin = selected.startPin;
    final endPin = selected.endPin;
    if (startPin != null) {
      final posA = _project(startPin.latitudeDeg, startPin.longitudeDeg);
      _drawPinBadge(
        canvas,
        posA,
        'A',
        const Color(0xFF10B981),
      );
    }
    if (endPin != null) {
      var posB = _project(endPin.latitudeDeg, endPin.longitudeDeg);
      if (selected.isClosedLoopOverlap) {
        final ang = selected.endBackwardTangentRad;
        posB += Offset(14.0 * math.sin(ang), -14.0 * math.cos(ang));
      }
      _drawPinBadge(
        canvas,
        posB,
        'B',
        const Color(0xFFEF4444),
      );
    }
  }

  void _drawSolidPolyline(Canvas canvas, List<GpsVertex> seg, Paint paint) {
    if (seg.length < 2) return;
    final path = Path();
    final first = _project(seg.first.latitudeDeg, seg.first.longitudeDeg);
    path.moveTo(first.dx, first.dy);
    for (int i = 1; i < seg.length; i++) {
      final pt = _project(seg[i].latitudeDeg, seg[i].longitudeDeg);
      path.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(path, paint);
  }

  void _drawDashedPolyline(
    Canvas canvas,
    List<GpsVertex> seg,
    Paint paint,
    double dashPx,
    double gapPx,
  ) {
    if (seg.length < 2) return;
    Offset prev = _project(seg.first.latitudeDeg, seg.first.longitudeDeg);
    double carry = 0.0;
    bool drawDash = true;

    for (int i = 1; i < seg.length; i++) {
      final next = _project(seg[i].latitudeDeg, seg[i].longitudeDeg);
      final delta = next - prev;
      final segLen = delta.distance;
      if (segLen <= 0.1) {
        prev = next;
        continue;
      }
      final dir = delta / segLen;
      double walked = 0.0;
      while (walked < segLen) {
        final targetLen = (drawDash ? dashPx : gapPx) - carry;
        final step = math.min(targetLen, segLen - walked);
        final p1 = prev + dir * walked;
        final p2 = prev + dir * (walked + step);
        if (drawDash) {
          canvas.drawLine(p1, p2, paint);
        }
        walked += step;
        carry += step;
        final limit = drawDash ? dashPx : gapPx;
        if (carry >= limit - 1e-6) {
          carry = 0.0;
          drawDash = !drawDash;
        }
      }
      prev = next;
    }
  }

  void _drawChevron(Canvas canvas, Offset center, double bearingRad) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(bearingRad);

    final path = Path()
      ..moveTo(0.0, -5.0)
      ..lineTo(4.0, 3.8)
      ..lineTo(0.0, 1.4)
      ..lineTo(-4.0, 3.8)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF0B0F19)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
    canvas.restore();
  }

  void _drawPinBadge(
    Canvas canvas,
    Offset center,
    String letter,
    Color fillColor,
  ) {
    const double radius = 11.0;
    canvas.drawCircle(
      center,
      radius + 1.5,
      Paint()..color = const Color(0xFF0B0F19),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = fillColor,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: letter,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.0,
          fontWeight: FontWeight.w800,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2.0, tp.height / 2.0));
  }

  static Color _phaseColor(LapPhase phase) {
    switch (phase) {
      case LapPhase.warmup:
        return const Color(0xFFF59E0B);
      case LapPhase.active:
        return const Color(0xFF10B981);
      case LapPhase.rest:
      case LapPhase.recovery:
        return const Color(0xFF6366F1);
      case LapPhase.cooldown:
        return const Color(0xFF8B5CF6);
      case LapPhase.interval:
      case LapPhase.other:
      case LapPhase.unknown:
        return const Color(0xFF0EA5E9);
    }
  }

  static Color _gradeColor(double midpointGrade) {
    switch (LapInspectorService.classifyGradeBand(midpointGrade)) {
      case GradeColorBand.steepDownhill:
        return const Color(0xFF3B82F6);
      case GradeColorBand.moderateDownhill:
        return const Color(0xFF06B6D4);
      case GradeColorBand.flat:
        return const Color(0xFF10B981);
      case GradeColorBand.moderateUphill:
        return const Color(0xFFF59E0B);
      case GradeColorBand.steepUphill:
        return const Color(0xFFEF4444);
    }
  }

  Color _paceColor(double smoothed5sSpeedMs) {
    switch (LapInspectorService.classifyPaceBand(
      smoothed5sSpeedMs,
      profile,
      runType,
    )) {
      case PaceColorBand.stopSlow:
        return const Color(0xFF94A3B8);
      case PaceColorBand.slowerThanTarget:
        return const Color(0xFF38BDF8);
      case PaceColorBand.onTarget:
        return const Color(0xFF10B981);
      case PaceColorBand.briskAboveTarget:
        return const Color(0xFFF59E0B);
      case PaceColorBand.fastSurge:
        return const Color(0xFFF43F5E);
    }
  }

  @override
  bool shouldRepaint(_LapRoutePainter oldDelegate) {
    return data != oldDelegate.data ||
        tileStyle != oldDelegate.tileStyle ||
        colorMode != oldDelegate.colorMode ||
        profile != oldDelegate.profile ||
        runType != oldDelegate.runType ||
        zoom != oldDelegate.zoom ||
        topLeftWorldX != oldDelegate.topLeftWorldX ||
        topLeftWorldY != oldDelegate.topLeftWorldY;
  }
}

class _ScrubBeaconPainter extends CustomPainter {
  final LapInspectorData data;
  final double zoom;
  final double topLeftWorldX;
  final double topLeftWorldY;
  final ValueListenable<double?> scrubFraction;

  _ScrubBeaconPainter({
    required this.data,
    required this.zoom,
    required this.topLeftWorldX,
    required this.topLeftWorldY,
    required this.scrubFraction,
  }) : super(repaint: scrubFraction);

  @override
  void paint(Canvas canvas, Size size) {
    final u = scrubFraction.value;
    if (u == null) return;
    final snap = LapInspectorService.resolveScrub(data, u);
    if (snap == null ||
        !snap.hasBeacon ||
        snap.beaconLatDeg == null ||
        snap.beaconLonDeg == null) {
      return;
    }

    final world = WebMercatorProjection.latLonToWorldPixel(
      snap.beaconLatDeg!,
      snap.beaconLonDeg!,
      zoom,
    );
    final center = Offset(world.x - topLeftWorldX, world.y - topLeftWorldY);

    canvas.drawCircle(
      center,
      7.5,
      Paint()..color = const Color(0xFF0B0F19).withOpacity(0.92),
    );
    canvas.drawCircle(
      center,
      6.0,
      Paint()..color = LabTheme.primaryCyan,
    );
    canvas.drawCircle(
      center,
      3.0,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_ScrubBeaconPainter oldDelegate) {
    return data != oldDelegate.data ||
        zoom != oldDelegate.zoom ||
        topLeftWorldX != oldDelegate.topLeftWorldX ||
        topLeftWorldY != oldDelegate.topLeftWorldY ||
        scrubFraction != oldDelegate.scrubFraction;
  }
}
