import 'dart:math' as math;

/// Pure-Dart immutable 1D horizontal viewport reducer (`1.0x` to `maxZoomLimit`,
/// defaulting to `10.0x` with `16.0x` support for the Lap Inspector) shared by
/// Tier 2 Chart 1, Tier 3 Charts 3–5, `LapEditorTrack`, and `LapElevationOverlayChart`.
class ChartZoomViewport1D {
  static const double minZoom = 1.0;
  static const double maxZoom = 10.0;
  static const double maxLapInspectorZoom = 16.0;
  static const double stepFactor = 1.35;
  static const double snapResetThreshold = 1.02;

  final double zoom;
  final double viewStart;
  final double maxZoomLimit;

  const ChartZoomViewport1D({
    this.zoom = minZoom,
    this.viewStart = 0.0,
    this.maxZoomLimit = maxZoom,
  });

  static const ChartZoomViewport1D identity = ChartZoomViewport1D();
  static const ChartZoomViewport1D identity16 = ChartZoomViewport1D(
    maxZoomLimit: maxLapInspectorZoom,
  );

  double get _effectiveMaxZoom =>
      maxZoomLimit.isFinite && maxZoomLimit >= minZoom ? maxZoomLimit : maxZoom;

  bool get isZoomed => zoom > 1.0001;

  double get visibleSpan => 1.0 / zoom.clamp(minZoom, _effectiveMaxZoom);

  double get clampedViewStart => !isZoomed
      ? 0.0
      : viewStart.clamp(0.0, math.max(0.0, 1.0 - visibleSpan)).toDouble();

  double get viewEnd =>
      (clampedViewStart + visibleSpan).clamp(0.0, 1.0).toDouble();

  bool get canZoomIn => zoom < _effectiveMaxZoom - 1e-4;

  bool get canZoomOut => isZoomed;

  /// Scales toward [nextZoom] while keeping the data coordinate at
  /// [anchorFraction] (`[0.0, 1.0]`) stationary under the cursor/focal point.
  ChartZoomViewport1D zoomAtAnchor({
    required double nextZoom,
    double anchorFraction = 0.5,
  }) {
    if (!nextZoom.isFinite) return this;
    final clampedZoom = nextZoom.clamp(minZoom, _effectiveMaxZoom).toDouble();
    final snappedZoom = (clampedZoom < zoom && clampedZoom <= snapResetThreshold)
        ? minZoom
        : clampedZoom;
    if (snappedZoom <= 1.0001) {
      return reset();
    }

    final anchor = anchorFraction.isFinite
        ? anchorFraction.clamp(0.0, 1.0).toDouble()
        : 0.5;
    final oldSpan = visibleSpan;
    final newSpan = 1.0 / snappedZoom;
    final maxStart = math.max(0.0, 1.0 - newSpan);
    final nextStart = (clampedViewStart + anchor * (oldSpan - newSpan))
        .clamp(0.0, maxStart)
        .toDouble();
    return ChartZoomViewport1D(
      zoom: snappedZoom,
      viewStart: nextStart,
      maxZoomLimit: _effectiveMaxZoom,
    );
  }

  ChartZoomViewport1D zoomIn({double anchorFraction = 0.5}) => zoomAtAnchor(
        nextZoom: zoom * stepFactor,
        anchorFraction: anchorFraction,
      );

  ChartZoomViewport1D zoomOut({double anchorFraction = 0.5}) => zoomAtAnchor(
        nextZoom: zoom / stepFactor,
        anchorFraction: anchorFraction,
      );

  /// Shifts the visible window by `-deltaViewportFraction * visibleSpan`,
  /// strictly clamped within `[0.0, 1.0 - visibleSpan]`.
  ChartZoomViewport1D panByNormalizedDelta(double deltaViewportFraction) {
    if (!isZoomed || !deltaViewportFraction.isFinite) return this;
    final span = visibleSpan;
    final maxStart = math.max(0.0, 1.0 - span);
    final nextStart = (clampedViewStart - deltaViewportFraction * span)
        .clamp(0.0, maxStart)
        .toDouble();
    return ChartZoomViewport1D(
      zoom: zoom,
      viewStart: nextStart,
      maxZoomLimit: _effectiveMaxZoom,
    );
  }

  ChartZoomViewport1D reset() {
    if ((_effectiveMaxZoom - maxZoom).abs() < 1e-9) return identity;
    if ((_effectiveMaxZoom - maxLapInspectorZoom).abs() < 1e-9) {
      return identity16;
    }
    return ChartZoomViewport1D(maxZoomLimit: _effectiveMaxZoom);
  }

  /// Projects a global normalized coordinate (`[0.0, 1.0]`) into visible
  /// viewport coordinates (`[0.0, 1.0]` inside the clipped plot window).
  double toViewportFraction(double globalFraction) =>
      (globalFraction - clampedViewStart) * zoom;

  /// Maps a visible viewport coordinate (`[0.0, 1.0]`) back into global
  /// normalized coordinates (`[0.0, 1.0]`).
  double fromViewportFraction(double viewportFraction) =>
      (clampedViewStart + viewportFraction.clamp(0.0, 1.0) * visibleSpan)
          .clamp(0.0, 1.0)
          .toDouble();

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ChartZoomViewport1D &&
            (other.zoom - zoom).abs() < 1e-9 &&
            (other.viewStart - viewStart).abs() < 1e-9 &&
            (other.maxZoomLimit - maxZoomLimit).abs() < 1e-9);
  }

  @override
  int get hashCode => Object.hash(
        (zoom * 1e6).round(),
        (viewStart * 1e6).round(),
        (maxZoomLimit * 1e6).round(),
      );
}

/// Pure-Dart immutable uniform 2D viewport reducer (`z_x == z_y` in `[1.0, 10.0]`)
/// used by Tier 3 Chart 2 (`StiffnessScatterChart`).
///
/// Normalized coordinates are measured left-to-right for X (`[0.0, 1.0]`) and
/// bottom-to-top for Y (`[0.0, 1.0]`) in plot data space.
class ChartZoomViewport2D {
  static const double minZoom = ChartZoomViewport1D.minZoom;
  static const double maxZoom = ChartZoomViewport1D.maxZoom;
  static const double stepFactor = ChartZoomViewport1D.stepFactor;
  static const double snapResetThreshold = ChartZoomViewport1D.snapResetThreshold;

  final double zoom;
  final double viewStartX;
  final double viewStartY;

  const ChartZoomViewport2D({
    this.zoom = minZoom,
    this.viewStartX = 0.0,
    this.viewStartY = 0.0,
  });

  static const ChartZoomViewport2D identity = ChartZoomViewport2D();

  bool get isZoomed => zoom > 1.0001;

  double get visibleSpan => 1.0 / zoom.clamp(minZoom, maxZoom);

  double get clampedViewStartX => !isZoomed
      ? 0.0
      : viewStartX.clamp(0.0, math.max(0.0, 1.0 - visibleSpan)).toDouble();

  double get clampedViewStartY => !isZoomed
      ? 0.0
      : viewStartY.clamp(0.0, math.max(0.0, 1.0 - visibleSpan)).toDouble();

  double get viewEndX =>
      (clampedViewStartX + visibleSpan).clamp(0.0, 1.0).toDouble();

  double get viewEndY =>
      (clampedViewStartY + visibleSpan).clamp(0.0, 1.0).toDouble();

  bool get canZoomIn => zoom < maxZoom - 1e-4;

  bool get canZoomOut => isZoomed;

  ChartZoomViewport2D zoomAtAnchor({
    required double nextZoom,
    double anchorX = 0.5,
    double anchorY = 0.5,
  }) {
    if (!nextZoom.isFinite) return this;
    final clampedZoom = nextZoom.clamp(minZoom, maxZoom).toDouble();
    final snappedZoom = (clampedZoom < zoom && clampedZoom <= snapResetThreshold)
        ? minZoom
        : clampedZoom;
    if (snappedZoom <= 1.0001) {
      return identity;
    }

    final ax = anchorX.isFinite ? anchorX.clamp(0.0, 1.0).toDouble() : 0.5;
    final ay = anchorY.isFinite ? anchorY.clamp(0.0, 1.0).toDouble() : 0.5;
    final oldSpan = visibleSpan;
    final newSpan = 1.0 / snappedZoom;
    final maxStart = math.max(0.0, 1.0 - newSpan);

    final nextStartX = (clampedViewStartX + ax * (oldSpan - newSpan))
        .clamp(0.0, maxStart)
        .toDouble();
    final nextStartY = (clampedViewStartY + ay * (oldSpan - newSpan))
        .clamp(0.0, maxStart)
        .toDouble();
    return ChartZoomViewport2D(
      zoom: snappedZoom,
      viewStartX: nextStartX,
      viewStartY: nextStartY,
    );
  }

  ChartZoomViewport2D zoomIn({double anchorX = 0.5, double anchorY = 0.5}) =>
      zoomAtAnchor(
        nextZoom: zoom * stepFactor,
        anchorX: anchorX,
        anchorY: anchorY,
      );

  ChartZoomViewport2D zoomOut({double anchorX = 0.5, double anchorY = 0.5}) =>
      zoomAtAnchor(
        nextZoom: zoom / stepFactor,
        anchorX: anchorX,
        anchorY: anchorY,
      );

  ChartZoomViewport2D panByNormalizedDelta(
    double dxViewportFrac,
    double dyViewportFrac,
  ) {
    if (!isZoomed || !dxViewportFrac.isFinite || !dyViewportFrac.isFinite) {
      return this;
    }
    final span = visibleSpan;
    final maxStart = math.max(0.0, 1.0 - span);
    final nextStartX = (clampedViewStartX - dxViewportFrac * span)
        .clamp(0.0, maxStart)
        .toDouble();
    final nextStartY = (clampedViewStartY - dyViewportFrac * span)
        .clamp(0.0, maxStart)
        .toDouble();
    return ChartZoomViewport2D(
      zoom: zoom,
      viewStartX: nextStartX,
      viewStartY: nextStartY,
    );
  }

  ChartZoomViewport2D reset() => identity;

  double toViewportX(double globalNormX) =>
      (globalNormX - clampedViewStartX) * zoom;

  double toViewportY(double globalNormY) =>
      (globalNormY - clampedViewStartY) * zoom;

  double fromViewportX(double viewportNormX) =>
      (clampedViewStartX + viewportNormX.clamp(0.0, 1.0) * visibleSpan)
          .clamp(0.0, 1.0)
          .toDouble();

  double fromViewportY(double viewportNormY) =>
      (clampedViewStartY + viewportNormY.clamp(0.0, 1.0) * visibleSpan)
          .clamp(0.0, 1.0)
          .toDouble();

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ChartZoomViewport2D &&
            (other.zoom - zoom).abs() < 1e-9 &&
            (other.viewStartX - viewStartX).abs() < 1e-9 &&
            (other.viewStartY - viewStartY).abs() < 1e-9);
  }

  @override
  int get hashCode => Object.hash(
        (zoom * 1e6).round(),
        (viewStartX * 1e6).round(),
        (viewStartY * 1e6).round(),
      );
}
