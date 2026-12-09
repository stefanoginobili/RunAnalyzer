import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../domain/models/lap_inspector_data.dart';

/// Builder callback producing a single Web Mercator XYZ tile widget at `(z, x, y)`.
typedef MapTileBuilder = Widget Function(
  BuildContext context,
  int z,
  int x,
  int y,
  MapTileStyle style,
);

/// Inherited test/runtime seam decoupling production web raster tiles from
/// deterministic offline Docker procedural tiles (zero network calls in tests).
class LapMapTileProviderScope extends InheritedWidget {
  final MapTileBuilder tileBuilder;

  const LapMapTileProviderScope({
    super.key,
    required this.tileBuilder,
    required super.child,
  });

  static MapTileBuilder of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<LapMapTileProviderScope>();
    return scope?.tileBuilder ?? defaultNetworkMapTileBuilder;
  }

  @override
  bool updateShouldNotify(LapMapTileProviderScope oldWidget) {
    return tileBuilder != oldWidget.tileBuilder;
  }
}

/// Client-side dark-theme 4x5 RGBA color matrix (`invert(100%)` + `hue-rotate(180deg)`
/// + subtle dark-slate contrast & navy lift) transforming standard OpenStreetMap
/// tiles into a crisp dark laboratory basemap with zero third-party API keys.
const List<double> darkOsmColorMatrix = <double>[
  0.4936, -1.2298, -0.1238, 0.0, 231.3,
  -0.3749, -0.3784, -0.1267, 0.0, 239.4,
  -0.4004, -1.3442, 0.8046, 0.0, 263.7,
  0.0, 0.0, 0.0, 1.0, 0.0,
];

/// Production Flutter Web XYZ raster tile builder (zero custom headers -> zero CORS preflight).
Widget defaultNetworkMapTileBuilder(
  BuildContext context,
  int z,
  int x,
  int y,
  MapTileStyle style,
) {
  final tileImage = Image.network(
    style.tileUrl(z, x, y),
    fit: BoxFit.fill,
    gaplessPlayback: true,
    filterQuality: FilterQuality.high,
    errorBuilder: (context, _, __) => _NetworkFallbackGridTile(style: style),
  );
  if (style.usesDarkColorFilter) {
    return ColorFiltered(
      key: ValueKey('lap_map_dark_color_filter_${z}_${x}_$y'),
      colorFilter: const ColorFilter.matrix(darkOsmColorMatrix),
      child: tileImage,
    );
  }
  return tileImage;
}

/// Deterministic zero-I/O procedural cartographic tile builder for Docker widget tests & Golden PNGs.
Widget offlineProceduralMapTileBuilder(
  BuildContext context,
  int z,
  int x,
  int y,
  MapTileStyle style,
) {
  return CustomPaint(
    painter: _ProceduralCartoTilePainter(
      z: z,
      x: x,
      y: y,
      style: style,
    ),
  );
}

class _NetworkFallbackGridTile extends StatelessWidget {
  final MapTileStyle style;

  const _NetworkFallbackGridTile({required this.style});

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color gridColor;
    switch (style) {
      case MapTileStyle.darkMatter:
        bg = const Color(0xFF0E1525);
        gridColor = const Color(0xFF1C2942);
      case MapTileStyle.osm:
        bg = const Color(0xFFEBE8E1);
        gridColor = const Color(0xFFD2CEC5);
      case MapTileStyle.topo:
        bg = const Color(0xFFEAE3CF);
        gridColor = const Color(0xFFCBBFA2);
    }
    return CustomPaint(
      painter: _FallbackGridPainter(bg: bg, gridColor: gridColor),
    );
  }
}

class _FallbackGridPainter extends CustomPainter {
  final Color bg;
  final Color gridColor;

  const _FallbackGridPainter({required this.bg, required this.gridColor});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);
    final p = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;
    for (int i = 1; i < 4; i++) {
      final f = i / 4.0;
      canvas.drawLine(
        Offset(size.width * f, 0),
        Offset(size.width * f, size.height),
        p,
      );
      canvas.drawLine(
        Offset(0, size.height * f),
        Offset(size.width, size.height * f),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_FallbackGridPainter oldDelegate) =>
      bg != oldDelegate.bg || gridColor != oldDelegate.gridColor;
}

class _ProceduralCartoTilePainter extends CustomPainter {
  final int z;
  final int x;
  final int y;
  final MapTileStyle style;

  const _ProceduralCartoTilePainter({
    required this.z,
    required this.x,
    required this.y,
    required this.style,
  });

  int _hash(int salt) {
    int h = (x * 73856093) ^ (y * 19349663) ^ (z * 83492791) ^ (salt * 2654435761);
    h = (h ^ (h >> 13)) * 1274126177;
    return (h ^ (h >> 16)).abs();
  }

  @override
  void paint(Canvas canvas, Size size) {
    switch (style) {
      case MapTileStyle.darkMatter:
        _paintDarkMatter(canvas, size);
      case MapTileStyle.osm:
        _paintOsm(canvas, size);
      case MapTileStyle.topo:
        _paintTopo(canvas, size);
    }
  }

  void _paintDarkMatter(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0E1526),
    );

    final minorGrid = Paint()
      ..color = const Color(0xFF17223B)
      ..strokeWidth = 0.8;
    for (int i = 1; i < 6; i++) {
      final pos = size.width * (i / 6.0);
      canvas.drawLine(Offset(pos, 0), Offset(pos, size.height), minorGrid);
      canvas.drawLine(Offset(0, pos), Offset(size.width, pos), minorGrid);
    }

    // Water channel / river band on deterministic subset of tiles
    if (_hash(1) % 3 == 0) {
      final waterY = size.height * (0.25 + (_hash(2) % 50) / 100.0);
      final waterPath = Path()
        ..moveTo(0, waterY)
        ..quadraticBezierTo(
          size.width * 0.5,
          waterY + size.height * 0.14,
          size.width,
          waterY - size.height * 0.08,
        );
      canvas.drawPath(
        waterPath,
        Paint()
          ..color = const Color(0xFF09223B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * 0.09
          ..strokeCap = StrokeCap.round,
      );
    }

    // Arterial dark roads
    final arterialPaint = Paint()
      ..color = const Color(0xFF233354)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    final offsetA = (_hash(3) % 60) / 100.0 + 0.18;
    final offsetB = (_hash(4) % 60) / 100.0 + 0.18;
    canvas.drawLine(
      Offset(0, size.height * offsetA),
      Offset(size.width, size.height * offsetB),
      arterialPaint,
    );
    canvas.drawLine(
      Offset(size.width * offsetB, 0),
      Offset(size.width * offsetA, size.height),
      arterialPaint,
    );
  }

  void _paintOsm(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF1EFEA),
    );

    // Park green patch
    if (_hash(10) % 2 == 0) {
      final px = size.width * (0.12 + (_hash(11) % 45) / 100.0);
      final py = size.height * (0.12 + (_hash(12) % 45) / 100.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(px, py, size.width * 0.34, size.height * 0.28),
          const Radius.circular(8),
        ),
        Paint()..color = const Color(0xFFCDE7B4),
      );
    }

    // Urban block tint
    final bx = size.width * (0.08 + (_hash(13) % 50) / 100.0);
    final by = size.height * (0.10 + (_hash(14) % 50) / 100.0);
    canvas.drawRect(
      Rect.fromLTWH(bx, by, size.width * 0.22, size.height * 0.18),
      Paint()..color = const Color(0xFFE3DFD7),
    );

    // River / waterway
    if (_hash(15) % 4 == 0) {
      final wy = size.height * (0.2 + (_hash(16) % 60) / 100.0);
      final path = Path()
        ..moveTo(0, wy)
        ..cubicTo(
          size.width * 0.33,
          wy - size.height * 0.12,
          size.width * 0.66,
          wy + size.height * 0.12,
          size.width,
          wy,
        );
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFA8D3EE)
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * 0.08,
      );
    }

    // Minor street grid
    final casing = Paint()
      ..color = const Color(0xFFD5D0C7)
      ..strokeWidth = 3.2;
    final street = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.0;
    for (int i = 1; i <= 4; i++) {
      final f = i / 5.0;
      canvas.drawLine(
        Offset(0, size.height * f),
        Offset(size.width, size.height * f),
        casing,
      );
      canvas.drawLine(
        Offset(size.width * f, 0),
        Offset(size.width * f, size.height),
        casing,
      );
      canvas.drawLine(
        Offset(0, size.height * f),
        Offset(size.width, size.height * f),
        street,
      );
      canvas.drawLine(
        Offset(size.width * f, 0),
        Offset(size.width * f, size.height),
        street,
      );
    }

    // Primary yellow arterial road
    final roadOffset = 0.2 + (_hash(17) % 60) / 100.0;
    canvas.drawLine(
      Offset(0, size.height * roadOffset),
      Offset(size.width, size.height * (1.0 - roadOffset * 0.6)),
      Paint()
        ..color = const Color(0xFFE8B94A)
        ..strokeWidth = 4.2,
    );
    canvas.drawLine(
      Offset(0, size.height * roadOffset),
      Offset(size.width, size.height * (1.0 - roadOffset * 0.6)),
      Paint()
        ..color = const Color(0xFFFDE293)
        ..strokeWidth = 2.6,
    );
  }

  void _paintTopo(Canvas canvas, Size size) {
    // Warm topographic base with subtle NW->SE hillshade
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF1EBD8), Color(0xFFE0D7BF)],
        ).createShader(rect),
    );

    // Woodland patch
    if (_hash(21) % 2 == 0) {
      canvas.drawOval(
        Rect.fromLTWH(
          size.width * 0.14,
          size.height * 0.18,
          size.width * 0.45,
          size.height * 0.36,
        ),
        Paint()..color = const Color(0xFFD2E2B8).withOpacity(0.75),
      );
    }

    // Smooth elevation contour arcs
    final minorContour = Paint()
      ..color = const Color(0xFFB79B74).withOpacity(0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final indexContour = Paint()
      ..color = const Color(0xFF917149).withOpacity(0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    final phase = (_hash(22) % 100) / 100.0 * math.pi;
    for (int i = 0; i < 6; i++) {
      final baseY = size.height * ((i + 0.5) / 6.0);
      final path = Path()..moveTo(0, baseY);
      path.cubicTo(
        size.width * 0.33,
        baseY + math.sin(phase + i) * size.height * 0.10,
        size.width * 0.67,
        baseY - math.cos(phase + i) * size.height * 0.10,
        size.width,
        baseY + math.sin(phase + i * 0.7) * size.height * 0.05,
      );
      canvas.drawPath(path, i % 2 == 0 ? indexContour : minorContour);
    }

    // Dashed hiking/running trail
    final trailY = size.height * (0.3 + (_hash(23) % 40) / 100.0);
    final trailPaint = Paint()
      ..color = const Color(0xFF8B4F2B)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    const dashLen = 6.0;
    const gapLen = 4.0;
    double dx = 0.0;
    while (dx < size.width) {
      final nextX = math.min(size.width, dx + dashLen);
      final y1 = trailY + (dx / size.width - 0.5) * size.height * 0.25;
      final y2 = trailY + (nextX / size.width - 0.5) * size.height * 0.25;
      canvas.drawLine(Offset(dx, y1), Offset(nextX, y2), trailPaint);
      dx += dashLen + gapLen;
    }
  }

  @override
  bool shouldRepaint(_ProceduralCartoTilePainter oldDelegate) {
    return z != oldDelegate.z ||
        x != oldDelegate.x ||
        y != oldDelegate.y ||
        style != oldDelegate.style;
  }
}
