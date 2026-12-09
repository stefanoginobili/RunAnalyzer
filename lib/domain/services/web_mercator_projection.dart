import 'dart:math' as math;

import '../models/lap_inspector_data.dart';
import 'signal_cleaner.dart';

/// Fitted camera center & Web Mercator zoom result.
class WebMercatorCameraFit {
  final double centerLatDeg;
  final double centerLonDeg;
  final double zoom;

  const WebMercatorCameraFit({
    required this.centerLatDeg,
    required this.centerLonDeg,
    required this.zoom,
  });
}

/// Pure-Dart EPSG:3857 Web Mercator projection, camera auto-fit, and bearing utilities.
class WebMercatorProjection {
  const WebMercatorProjection._();

  static const double tileSize = 256.0;
  static const double maxMercatorLatDeg = 85.05112878;
  static const double minZoom = 2.0;
  static const double maxZoom = 19.0;

  static double worldSizePx(double zoom) {
    return tileSize * math.pow(2.0, zoom).toDouble();
  }

  /// Projects WGS-84 `(latDeg, lonDeg)` into global Web Mercator pixel coordinates at [zoom].
  static ({double x, double y}) latLonToWorldPixel(
    double latDeg,
    double lonDeg,
    double zoom,
  ) {
    final clampedLat = latDeg.clamp(-maxMercatorLatDeg, maxMercatorLatDeg);
    final clampedLon = lonDeg.clamp(-180.0, 180.0);
    final xNorm = (clampedLon + 180.0) / 360.0;
    final sinLat = math.sin(clampedLat * math.pi / 180.0);
    final yNorm =
        0.5 - math.log((1.0 + sinLat) / (1.0 - sinLat)) / (4.0 * math.pi);
    final worldPx = worldSizePx(zoom);
    return (x: xNorm * worldPx, y: yNorm * worldPx);
  }

  /// Inverse projects global Web Mercator pixel `(worldX, worldY)` at [zoom] to WGS-84.
  static ({double latDeg, double lonDeg}) worldPixelToLatLon(
    double worldX,
    double worldY,
    double zoom,
  ) {
    final worldPx = worldSizePx(zoom);
    final xNorm = worldX / worldPx;
    final yNorm = worldY / worldPx;
    final lonDeg = (xNorm * 360.0 - 180.0).clamp(-180.0, 180.0);
    final n = (math.pi - 2.0 * math.pi * yNorm).clamp(-20.0, 20.0);
    final sinhN = 0.5 * (math.exp(n) - math.exp(-n));
    final latDeg = (math.atan(sinhN) * 180.0 / math.pi)
        .clamp(-maxMercatorLatDeg, maxMercatorLatDeg);
    return (latDeg: latDeg, lonDeg: lonDeg);
  }

  /// Computes a bounded Web Mercator camera framing [bounds] inside `[viewportWidthPx x viewportHeightPx]`
  /// with ~16% padding and an [minSpanMeters] floor preventing over-zoom past `z = 19`.
  static WebMercatorCameraFit fitBounds({
    required GeoBounds bounds,
    required double viewportWidthPx,
    required double viewportHeightPx,
    double paddingFraction = 0.22,
    double minSpanMeters = 80.0,
    double maxZoomLimit = maxZoom,
    double minZoomLimit = minZoom,
  }) {
    if (bounds.isEmpty || viewportWidthPx <= 1.0 || viewportHeightPx <= 1.0) {
      return WebMercatorCameraFit(
        centerLatDeg: 0.0,
        centerLonDeg: 0.0,
        zoom: minZoomLimit,
      );
    }

    final centerLat = bounds.centerLatDeg.clamp(
      -maxMercatorLatDeg,
      maxMercatorLatDeg,
    );
    final centerLon = bounds.centerLonDeg.clamp(-180.0, 180.0);

    final topLeft0 = latLonToWorldPixel(bounds.maxLatDeg, bounds.minLonDeg, 0.0);
    final bottomRight0 =
        latLonToWorldPixel(bounds.minLatDeg, bounds.maxLonDeg, 0.0);
    final rawSpanX0 = (bottomRight0.x - topLeft0.x).abs();
    final rawSpanY0 = (bottomRight0.y - topLeft0.y).abs();

    final cosLat = math.max(0.1, math.cos(centerLat * math.pi / 180.0));
    final metersPerWorldPx0 =
        (2.0 * math.pi * SignalCleaner.earthRadiusM * cosLat) / tileSize;
    final minWorldSpan0 = minSpanMeters / metersPerWorldPx0;

    final effectiveSpanX0 = math.max(rawSpanX0, minWorldSpan0);
    final effectiveSpanY0 = math.max(rawSpanY0, minWorldSpan0);

    final padScale = (1.0 - paddingFraction).clamp(0.15, 1.0);
    final usableW = viewportWidthPx * padScale;
    final usableH = viewportHeightPx * padScale;

    final scaleX = usableW / effectiveSpanX0;
    final scaleY = usableH / effectiveSpanY0;
    final targetScale = math.min(scaleX, scaleY);
    final rawZoom = targetScale > 0.0
        ? (math.log(targetScale) / math.ln2)
        : minZoomLimit;

    return WebMercatorCameraFit(
      centerLatDeg: centerLat,
      centerLonDeg: centerLon,
      zoom: rawZoom.clamp(minZoomLimit, maxZoomLimit),
    );
  }

  /// Forward bearing in radians (`0` = North, `+pi/2` = East, `pi` = South) matching `Canvas.rotate`.
  static double bearingRad(
    double lat1Deg,
    double lon1Deg,
    double lat2Deg,
    double lon2Deg,
  ) {
    final cosLat = math.cos(lat1Deg * math.pi / 180.0);
    final dx = (lon2Deg - lon1Deg) * cosLat;
    final dy = lat2Deg - lat1Deg;
    if (dx.abs() < 1e-12 && dy.abs() < 1e-12) return 0.0;
    return math.atan2(dx, dy);
  }
}
