import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/models/lap_inspector_data.dart';
import '../../domain/services/web_mercator_projection.dart';
import '../tier4_splits/lap_inspector/map_tile_provider.dart';

/// Builder callback returning a vector overlay [CustomPainter] for the current camera transform.
typedef SlippyMapPainterBuilder = CustomPainter Function(
  double zoom,
  double topLeftWorldX,
  double topLeftWorldY,
);

/// Lightweight imperative camera controller shared by [SlippyTileCanvas] consumers.
class SlippyMapController extends ChangeNotifier {
  int _fitLapRequestCount = 0;
  int _fitFullRunRequestCount = 0;
  int _fitBoundsRequestCount = 0;
  int _zoomDeltaRequestCount = 0;
  GeoBounds? _pendingFitBounds;
  double _pendingZoomDelta = 0.0;

  int get fitLapRequestCount => _fitLapRequestCount;
  int get fitFullRunRequestCount => _fitFullRunRequestCount;
  int get fitBoundsRequestCount => _fitBoundsRequestCount;
  int get zoomDeltaRequestCount => _zoomDeltaRequestCount;
  GeoBounds? get pendingFitBounds => _pendingFitBounds;
  double get pendingZoomDelta => _pendingZoomDelta;

  void requestFitLap() {
    _fitLapRequestCount++;
    notifyListeners();
  }

  void requestFitFullRun() {
    _fitFullRunRequestCount++;
    notifyListeners();
  }

  void requestFitBounds(GeoBounds bounds) {
    if (bounds.isEmpty) return;
    _pendingFitBounds = bounds;
    _fitBoundsRequestCount++;
    notifyListeners();
  }

  void requestZoomDelta(double delta) {
    _pendingZoomDelta = delta;
    _zoomDeltaRequestCount++;
    notifyListeners();
  }
}

/// Shared Web Mercator XYZ slippy map canvas housing tile grid rendering,
/// HiDPI [selectTileZoom], Topo over-zoom, animated camera fit/zoom, pan/pinch,
/// US-13 scroll-safety, and RepaintBoundary-isolated route + 60 FPS beacon layers.
class SlippyTileCanvas extends StatefulWidget {
  final GeoBounds initialBounds;
  final Object fitResetToken;
  final GeoBounds Function()? fitPrimaryBounds;
  final GeoBounds Function()? fitFullRunBounds;
  final MapTileStyle tileStyle;
  final SlippyMapController controller;
  final SlippyMapPainterBuilder routePainterBuilder;
  final SlippyMapPainterBuilder? beaconPainterBuilder;

  const SlippyTileCanvas({
    super.key,
    required this.initialBounds,
    required this.fitResetToken,
    this.fitPrimaryBounds,
    this.fitFullRunBounds,
    required this.tileStyle,
    required this.controller,
    required this.routePainterBuilder,
    this.beaconPainterBuilder,
  });

  /// Selects the sharpest native integer tile zoom for display [zoom] and
  /// [devicePixelRatio] without upscaling 256 px tiles above 1.0x when native
  /// tiles exist.
  static int selectTileZoom({
    required double zoom,
    required int maxNativeZoom,
    double devicePixelRatio = 1.0,
  }) {
    final hiDpiBias = devicePixelRatio >= 1.5 ? 0.25 : 0.0;
    return (zoom + hiDpiBias).ceil().clamp(0, maxNativeZoom);
  }

  @override
  State<SlippyTileCanvas> createState() => _SlippyTileCanvasState();
}

class _SlippyTileCanvasState extends State<SlippyTileCanvas>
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
  int _seenFitBounds = 0;
  int _seenZoomDelta = 0;

  Offset? _gestureStartFocal;
  double _gestureStartZoom = 14.0;
  double _gestureStartCenterLat = 0.0;
  double _gestureStartCenterLon = 0.0;

  @override
  void initState() {
    super.initState();
    _seenFitLap = widget.controller.fitLapRequestCount;
    _seenFitFullRun = widget.controller.fitFullRunRequestCount;
    _seenFitBounds = widget.controller.fitBoundsRequestCount;
    _seenZoomDelta = widget.controller.zoomDeltaRequestCount;
    widget.controller.addListener(_onCameraCommand);

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(_onAnimationTick);
  }

  @override
  void didUpdateWidget(SlippyTileCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onCameraCommand);
      _seenFitLap = widget.controller.fitLapRequestCount;
      _seenFitFullRun = widget.controller.fitFullRunRequestCount;
      _seenFitBounds = widget.controller.fitBoundsRequestCount;
      _seenZoomDelta = widget.controller.zoomDeltaRequestCount;
      widget.controller.addListener(_onCameraCommand);
    }
    if (oldWidget.fitResetToken != widget.fitResetToken &&
        _lastViewportSize.width > 1 &&
        _lastViewportSize.height > 1) {
      _animateFitBounds(widget.initialBounds);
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
      _animateFitBounds(
        widget.fitPrimaryBounds?.call() ?? widget.initialBounds,
      );
    } else if (ctrl.fitFullRunRequestCount != _seenFitFullRun) {
      _seenFitFullRun = ctrl.fitFullRunRequestCount;
      _animateFitBounds(
        widget.fitFullRunBounds?.call() ?? widget.initialBounds,
      );
    } else if (ctrl.fitBoundsRequestCount != _seenFitBounds) {
      _seenFitBounds = ctrl.fitBoundsRequestCount;
      final target = ctrl.pendingFitBounds;
      if (target != null && !target.isEmpty) {
        _animateFitBounds(target);
      }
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
            bounds: widget.initialBounds,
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
        final tileZ = SlippyTileCanvas.selectTileZoom(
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
                      painter: widget.routePainterBuilder(
                        _zoom,
                        topLeftWorldX,
                        topLeftWorldY,
                      ),
                    ),
                  ),
                  if (widget.beaconPainterBuilder != null)
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: widget.beaconPainterBuilder!(
                          _zoom,
                          topLeftWorldX,
                          topLeftWorldY,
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
