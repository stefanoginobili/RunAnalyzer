import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/models/lap_inspector_data.dart';
import '../../domain/models/raw_fit_activity.dart';
import '../../domain/services/web_mercator_projection.dart';
import '../theme/lab_theme.dart';

/// Shared map route painting primitives used by Sprint 8's `SlippyMapViewport`
/// and Sprint 10's `FullRunEditorMapView` to guarantee visual parity without duplication.
class MapRoutePainting {
  const MapRoutePainting._();

  static Offset projectLatLon(
    double latDeg,
    double lonDeg, {
    required double zoom,
    required double topLeftWorldX,
    required double topLeftWorldY,
  }) {
    final w = WebMercatorProjection.latLonToWorldPixel(latDeg, lonDeg, zoom);
    return Offset(w.x - topLeftWorldX, w.y - topLeftWorldY);
  }

  static Color phaseColor(LapPhase phase) {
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
        return LabTheme.primaryCyan;
    }
  }

  static void drawSolidPolyline(
    Canvas canvas,
    List<GpsVertex> seg,
    Paint paint, {
    required double zoom,
    required double topLeftWorldX,
    required double topLeftWorldY,
  }) {
    if (seg.length < 2) return;
    final path = Path();
    final first = projectLatLon(
      seg.first.latitudeDeg,
      seg.first.longitudeDeg,
      zoom: zoom,
      topLeftWorldX: topLeftWorldX,
      topLeftWorldY: topLeftWorldY,
    );
    path.moveTo(first.dx, first.dy);
    for (int i = 1; i < seg.length; i++) {
      final pt = projectLatLon(
        seg[i].latitudeDeg,
        seg[i].longitudeDeg,
        zoom: zoom,
        topLeftWorldX: topLeftWorldX,
        topLeftWorldY: topLeftWorldY,
      );
      path.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(path, paint);
  }

  static void drawDashedPolyline(
    Canvas canvas,
    List<GpsVertex> seg,
    Paint paint, {
    required double zoom,
    required double topLeftWorldX,
    required double topLeftWorldY,
    double dashPx = 6.0,
    double gapPx = 4.0,
  }) {
    if (seg.length < 2) return;
    Offset prev = projectLatLon(
      seg.first.latitudeDeg,
      seg.first.longitudeDeg,
      zoom: zoom,
      topLeftWorldX: topLeftWorldX,
      topLeftWorldY: topLeftWorldY,
    );
    double carry = 0.0;
    bool drawDash = true;

    for (int i = 1; i < seg.length; i++) {
      final next = projectLatLon(
        seg[i].latitudeDeg,
        seg[i].longitudeDeg,
        zoom: zoom,
        topLeftWorldX: topLeftWorldX,
        topLeftWorldY: topLeftWorldY,
      );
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

  static void drawPinBadge(
    Canvas canvas,
    Offset center,
    String letter,
    Color fillColor, {
    double radius = 11.0,
  }) {
    canvas.drawCircle(
      center,
      radius + 1.5,
      Paint()..color = LabTheme.background,
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = fillColor,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: letter,
        style: TextStyle(
          color: Colors.white,
          fontSize: radius,
          fontWeight: FontWeight.w800,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2.0, tp.height / 2.0));
  }

  static void drawCursorBeacon(Canvas canvas, Offset center) {
    canvas.drawCircle(
      center,
      7.5,
      Paint()..color = LabTheme.background.withOpacity(0.92),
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
}
