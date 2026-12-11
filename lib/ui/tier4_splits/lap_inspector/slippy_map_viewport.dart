import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/models/lap_inspector_data.dart';
import '../../../domain/models/runner_profile.dart';
import '../../../domain/models/session_run_type.dart';
import '../../../domain/services/lap_inspector_service.dart';
import '../../../domain/services/web_mercator_projection.dart';
import '../../common/map_route_painting.dart';
import '../../common/slippy_tile_canvas.dart';

export '../../common/slippy_tile_canvas.dart' show SlippyMapController;

/// Sprint 8 On-Demand Lap Inspector GPS map viewport built on the shared [SlippyTileCanvas].
class SlippyMapViewport extends StatelessWidget {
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

  static int selectTileZoom({
    required double zoom,
    required int maxNativeZoom,
    double devicePixelRatio = 1.0,
  }) =>
      SlippyTileCanvas.selectTileZoom(
        zoom: zoom,
        maxNativeZoom: maxNativeZoom,
        devicePixelRatio: devicePixelRatio,
      );

  @override
  Widget build(BuildContext context) {
    return SlippyTileCanvas(
      initialBounds: data.selectedLapBounds,
      fitResetToken: data.lapIndex,
      fitPrimaryBounds: () => data.selectedLapBounds,
      fitFullRunBounds: () => data.fullRunBounds,
      tileStyle: tileStyle,
      controller: controller,
      routePainterBuilder: (zoom, topLeftWorldX, topLeftWorldY) =>
          _LapRoutePainter(
        data: data,
        tileStyle: tileStyle,
        colorMode: colorMode,
        profile: profile,
        runType: runType,
        zoom: zoom,
        topLeftWorldX: topLeftWorldX,
        topLeftWorldY: topLeftWorldY,
      ),
      beaconPainterBuilder: (zoom, topLeftWorldX, topLeftWorldY) =>
          _ScrubBeaconPainter(
        data: data,
        zoom: zoom,
        topLeftWorldX: topLeftWorldX,
        topLeftWorldY: topLeftWorldY,
        scrubFraction: scrubFraction,
      ),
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

  Offset _project(double latDeg, double lonDeg) =>
      MapRoutePainting.projectLatLon(
        latDeg,
        lonDeg,
        zoom: zoom,
        topLeftWorldX: topLeftWorldX,
        topLeftWorldY: topLeftWorldY,
      );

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
        MapRoutePainting.drawDashedPolyline(
          canvas,
          seg,
          excludedPaint,
          zoom: zoom,
          topLeftWorldX: topLeftWorldX,
          topLeftWorldY: topLeftWorldY,
        );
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
        MapRoutePainting.drawSolidPolyline(
          canvas,
          seg,
          includedPaint,
          zoom: zoom,
          topLeftWorldX: topLeftWorldX,
          topLeftWorldY: topLeftWorldY,
        );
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
      MapRoutePainting.drawSolidPolyline(
        canvas,
        seg,
        haloPaint,
        zoom: zoom,
        topLeftWorldX: topLeftWorldX,
        topLeftWorldY: topLeftWorldY,
      );
    }

    if (colorMode == MapRouteColorMode.highlight) {
      final fgPaint = Paint()
        ..color = MapRoutePainting.phaseColor(selected.lapPhase)
        ..strokeWidth = 4.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final seg in selected.subSegments) {
        MapRoutePainting.drawSolidPolyline(
          canvas,
          seg,
          fgPaint,
          zoom: zoom,
          topLeftWorldX: topLeftWorldX,
          topLeftWorldY: topLeftWorldY,
        );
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
      MapRoutePainting.drawPinBadge(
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
      MapRoutePainting.drawPinBadge(
        canvas,
        posB,
        'B',
        const Color(0xFFEF4444),
      );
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
    MapRoutePainting.drawCursorBeacon(
      canvas,
      Offset(world.x - topLeftWorldX, world.y - topLeftWorldY),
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
