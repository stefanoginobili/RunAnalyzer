import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/sample_point.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/section_card.dart';
import '../theme/lab_theme.dart';

enum ExplorerTrackType {
  paceGap,
  heartRate,
  powerRe,
  cadenceStep,
  gctFlight,
  stiffnessVo,
  gctBalance,
}

extension ExplorerTrackTypeExtension on ExplorerTrackType {
  String localizedLabel(bool isIt) {
    switch (this) {
      case ExplorerTrackType.paceGap:
        return isIt ? 'Passo & GAP' : 'Pace & GAP';
      case ExplorerTrackType.heartRate:
        return isIt ? 'Frequenza Cardiaca' : 'Heart Rate';
      case ExplorerTrackType.powerRe:
        return isIt ? 'Potenza & RE' : 'Power & RE';
      case ExplorerTrackType.cadenceStep:
        return isIt ? 'Cadenza & Passo' : 'Cadence & Step';
      case ExplorerTrackType.gctFlight:
        return isIt ? 'TCS & Volo' : 'GCT & Flight';
      case ExplorerTrackType.stiffnessVo:
        return isIt ? 'Rigidezza & Rimbalzo' : 'Stiffness & Bounce';
      case ExplorerTrackType.gctBalance:
        return isIt ? 'Bilanciamento TCS S/D' : 'L/R GCT Balance';
    }
  }

  String get label => localizedLabel(false);
}

class SynchronizedExplorerChart extends StatefulWidget {
  final AnalyzedActivity activity;
  final AppController controller;

  const SynchronizedExplorerChart({
    super.key,
    required this.activity,
    required this.controller,
  });

  @override
  State<SynchronizedExplorerChart> createState() => _SynchronizedExplorerChartState();
}

class _SynchronizedExplorerChartState extends State<SynchronizedExplorerChart> {
  ExplorerTrackType _selectedTrack = ExplorerTrackType.paceGap;

  @override
  Widget build(BuildContext context) {
    final act = widget.activity;
    final active = act.activeSamples;
    if (active.isEmpty) {
      return const SizedBox.shrink();
    }

    final s = AppStrings.of(widget.controller.locale);
    final isIt = s.isIt;
    final hoveredIdx = widget.controller.hoveredSampleIndex;
    final hoveredSample = (hoveredIdx != null && hoveredIdx >= 0 && hoveredIdx < active.length)
        ? active[hoveredIdx]
        : active.last;

    const guideBuilder = ChartReadingGuideBuilder();
    final guide = guideBuilder.buildGuide(
      chartId: 'chart1_explorer',
      profile: widget.controller.activeProfile,
      runType: widget.controller.activeRunType,
      locale: widget.controller.locale,
      isHillyCourse: act.isHillyCourse,
    );

    return SectionCard(
      title: s.chart1Title,
      subtitle: s.chart1Subtitle,
      tierBadge: 'TIER 2 • CHART 1',
      readingGuide: guide,
      locale: widget.controller.locale,
      trailing: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Track selector dropdown
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: LabTheme.cardSurfaceLight,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: LabTheme.border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<ExplorerTrackType>(
                value: _selectedTrack,
                dropdownColor: LabTheme.cardSurfaceLight,
                items: ExplorerTrackType.values.map((t) {
                  return DropdownMenuItem(value: t, child: Text(t.localizedLabel(isIt), style: const TextStyle(fontSize: 11.5)));
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedTrack = val);
                },
              ),
            ),
          ),
          // X-Axis Toggle
          OutlinedButton(
            onPressed: () => widget.controller.toggleXAxis(!widget.controller.useDistanceXAxis),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              side: const BorderSide(color: LabTheme.border),
            ),
            child: Text(
              widget.controller.useDistanceXAxis ? 'X: ${s.distanceAxis}' : 'X: ${s.timeAxis}',
              style: const TextStyle(fontSize: 11, color: LabTheme.textSecondary),
            ),
          ),
          // Smoothing Toggle
          OutlinedButton(
            onPressed: () => widget.controller.toggleSmoothing(!widget.controller.useSmoothedStream),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              side: BorderSide(color: widget.controller.useSmoothedStream ? LabTheme.primaryCyan : LabTheme.border),
            ),
            child: Text(
              widget.controller.useSmoothedStream ? '${s.smoothedStream} (15s)' : s.rawStream,
              style: TextStyle(
                fontSize: 11,
                color: widget.controller.useSmoothedStream ? LabTheme.primaryCyan : LabTheme.textSecondary,
                fontWeight: widget.controller.useSmoothedStream ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Synchronized Live Crosshair Readout Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: LabTheme.cardSurfaceLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: LabTheme.border),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _readoutItem('X Cursor', widget.controller.useDistanceXAxis ? '${(hoveredSample.distanceM / 1000.0).toStringAsFixed(2)} km' : '${(hoveredSample.elapsedSec / 60.0).toStringAsFixed(1)} min'),
                _readoutItem('Pace', _formatPace(widget.controller.useSmoothedStream ? (hoveredSample.smoothedPaceSecPerKm ?? hoveredSample.paceSecPerKm) : hoveredSample.paceSecPerKm)),
                _readoutItem('GAP', _formatPace(hoveredSample.gapPaceSecPerKm ?? 0.0)),
                _readoutItem('HR', hoveredSample.heartRateBpm != null ? '${hoveredSample.heartRateBpm!.toStringAsFixed(0)} bpm' : '-'),
                _readoutItem('Power', hoveredSample.powerWatts != null ? '${hoveredSample.powerWatts!.toStringAsFixed(0)} W' : '-'),
                _readoutItem('Cadence', hoveredSample.cadenceSpm != null ? '${hoveredSample.cadenceSpm!.toStringAsFixed(0)} spm' : '-'),
                _readoutItem('GCT', hoveredSample.stanceTimeMs != null ? '${hoveredSample.stanceTimeMs!.toStringAsFixed(0)} ms' : '-'),
                _readoutItem('k_leg', hoveredSample.legStiffnessKNm != null ? '${hoveredSample.legStiffnessKNm!.toStringAsFixed(2)} kN/m' : '-'),
                _readoutItem('L/R Bal', hoveredSample.stanceTimeBalancePercent != null ? '${hoveredSample.stanceTimeBalancePercent!.toStringAsFixed(1)}% L' : '-'),
                _readoutItem('Elev', '${hoveredSample.altitudeM.toStringAsFixed(1)} m (${hoveredSample.gradePercent.toStringAsFixed(1)}%)'),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Chart Canvas
          SizedBox(
            height: 280,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return MouseRegion(
                  onHover: (e) {
                    final fraction = (e.localPosition.dx / constraints.maxWidth).clamp(0.0, 1.0);
                    final sampleIdx = (fraction * (active.length - 1)).round();
                    widget.controller.setHoveredIndex(sampleIdx);
                  },
                  onExit: (_) => widget.controller.setHoveredIndex(null),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: Size(constraints.maxWidth, 280),
                      painter: _ExplorerChartPainter(
                        activeSamples: active,
                        trimmedLaps: widget.activity.trimmedLaps,
                        useDistance: widget.controller.useDistanceXAxis,
                        useSmoothed: widget.controller.useSmoothedStream,
                        trackType: _selectedTrack,
                        hoveredIdx: hoveredIdx,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _readoutItem(String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$label: ', style: const TextStyle(color: LabTheme.textMuted, fontSize: 11)),
        Text(value, style: const TextStyle(color: LabTheme.primaryCyan, fontSize: 11.5, fontWeight: FontWeight.bold)),
      ],
    );
  }

  static String _formatPace(double secPerKm) {
    if (secPerKm <= 0.0 || secPerKm.isNaN || secPerKm.isInfinite) return '-';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}/km';
  }
}

class _ExplorerChartPainter extends CustomPainter {
  final List<SamplePoint> activeSamples;
  final List<SplitSummary> trimmedLaps;
  final bool useDistance;
  final bool useSmoothed;
  final ExplorerTrackType trackType;
  final int? hoveredIdx;

  _ExplorerChartPainter({
    required this.activeSamples,
    required this.trimmedLaps,
    required this.useDistance,
    required this.useSmoothed,
    required this.trackType,
    this.hoveredIdx,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (activeSamples.isEmpty) return;

    final w = size.width;
    final h = size.height;
    final n = activeSamples.length;

    // Background Grid
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.4)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 4; i++) {
      final y = (h / 5) * i;
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }
    for (int i = 1; i <= 6; i++) {
      final x = (w / 7) * i;
      canvas.drawLine(Offset(x, 0), Offset(x, h), gridPaint);
    }

    // 1. Shaded Elevation Backdrop
    final minAlt = activeSamples.map((s) => s.altitudeM).reduce(math.min);
    final maxAlt = activeSamples.map((s) => s.altitudeM).reduce(math.max);
    final altRange = math.max(10.0, maxAlt - minAlt);

    final elevPath = Path();
    elevPath.moveTo(0, h);
    for (int i = 0; i < n; i++) {
      final x = (i / (n - 1)) * w;
      final normAlt = (activeSamples[i].altitudeM - minAlt) / altRange;
      // Occupy bottom 28% of canvas
      final y = h - (normAlt * (h * 0.28));
      elevPath.lineTo(x, y);
    }
    elevPath.lineTo(w, h);
    elevPath.close();

    final elevPaint = Paint()
      ..color = LabTheme.primaryCyan.withOpacity(0.08)
      ..style = PaintingStyle.fill;
    canvas.drawPath(elevPath, elevPaint);

    final elevStroke = Paint()
      ..color = LabTheme.primaryCyan.withOpacity(0.25)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawPath(elevPath, elevStroke);

    // 1b. Unified Editable Lap Vertical Dashed Dividers
    _drawLapBoundaryDividers(canvas, size);

    // 2. Primary Metric Stream
    final values = _extractValues(trackType, useSmoothed);
    final validVals = values.whereType<double>().toList();
    if (validVals.isEmpty) return;

    final minVal = validVals.reduce(math.min);
    final maxVal = validVals.reduce(math.max);
    final range = math.max(0.001, maxVal - minVal);

    // 2b. Secondary Metric Stream (Dual-stream overlay)
    final secValues = _extractSecondaryValues(trackType, useSmoothed);
    final validSecVals = secValues.whereType<double>().toList();
    double minSecVal = 0.0;
    double maxSecVal = 1.0;
    double secRange = 1.0;
    if (validSecVals.isNotEmpty) {
      minSecVal = validSecVals.reduce(math.min);
      maxSecVal = validSecVals.reduce(math.max);
      secRange = math.max(0.001, maxSecVal - minSecVal);

      final secPath = Path();
      bool secStarted = false;
      for (int i = 0; i < n; i++) {
        final val = secValues[i];
        if (val == null) continue;
        final x = (i / (n - 1)) * w;
        double normY;
        if (trackType == ExplorerTrackType.paceGap) {
          normY = 1.0 - ((val - minSecVal) / secRange);
        } else {
          normY = (val - minSecVal) / secRange;
        }
        final y = h * 0.12 + (1.0 - normY) * (h * 0.72);
        if (!secStarted) {
          secPath.moveTo(x, y);
          secStarted = true;
        } else {
          secPath.lineTo(x, y);
        }
      }
      final secPaint = Paint()
        ..color = _colorForSecondary(trackType)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      canvas.drawPath(secPath, secPaint);
    }

    // Primary trace
    final tracePath = Path();
    bool started = false;
    for (int i = 0; i < n; i++) {
      final val = values[i];
      if (val == null) continue;

      final x = (i / (n - 1)) * w;
      double normY;
      if (trackType == ExplorerTrackType.paceGap) {
        normY = 1.0 - ((val - minVal) / range);
      } else {
        normY = (val - minVal) / range;
      }
      final y = h * 0.12 + (1.0 - normY) * (h * 0.72);

      if (!started) {
        tracePath.moveTo(x, y);
        started = true;
      } else {
        tracePath.lineTo(x, y);
      }
    }

    final tracePaint = Paint()
      ..color = _colorForTrack(trackType)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(tracePath, tracePaint);

    // 3. Y-Axis Min/Max Labels & In-Canvas Legend
    _drawLabelsAndLegend(
      canvas: canvas,
      size: size,
      trackType: trackType,
      minPrimary: minVal,
      maxPrimary: maxVal,
      minSec: validSecVals.isNotEmpty ? minSecVal : null,
      maxSec: validSecVals.isNotEmpty ? maxSecVal : null,
    );

    // 4. Crosshair Line & Point Marker
    if (hoveredIdx != null && hoveredIdx! >= 0 && hoveredIdx! < n) {
      final hx = (hoveredIdx! / (n - 1)) * w;
      final crossPaint = Paint()
        ..color = LabTheme.textPrimary.withOpacity(0.8)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke;
      canvas.drawLine(Offset(hx, 0), Offset(hx, h), crossPaint);

      final val = values[hoveredIdx!];
      if (val != null) {
        final double normY = (trackType == ExplorerTrackType.paceGap)
            ? 1.0 - ((val - minVal) / range)
            : (val - minVal) / range;
        final hy = h * 0.12 + (1.0 - normY) * (h * 0.72);
        final dotPaint = Paint()..color = _colorForTrack(trackType);
        canvas.drawCircle(Offset(hx, hy), 4.5, dotPaint);
        final ringPaint = Paint()
          ..color = Colors.white
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke;
        canvas.drawCircle(Offset(hx, hy), 4.5, ringPaint);
      }
    }
  }

  void _drawLabelsAndLegend({
    required Canvas canvas,
    required Size size,
    required ExplorerTrackType trackType,
    required double minPrimary,
    required double maxPrimary,
    double? minSec,
    double? maxSec,
  }) {
    const labelStyle = TextStyle(
      color: LabTheme.textMuted,
      fontSize: 9.5,
      fontWeight: FontWeight.bold,
      fontFamily: 'Roboto',
    );

    final primColor = _colorForTrack(trackType);
    final secColor = _colorForSecondary(trackType);
    final (primName, secName) = _trackNames(trackType);

    // Primary Y-Axis Max (top left) & Min (bottom left)
    final topPrimStr = (trackType == ExplorerTrackType.paceGap)
        ? _formatPace(minPrimary)
        : minPrimary.toStringAsFixed(1);
    final botPrimStr = (trackType == ExplorerTrackType.paceGap)
        ? _formatPace(maxPrimary)
        : maxPrimary.toStringAsFixed(1);

    final tpTop = TextPainter(text: TextSpan(text: topPrimStr, style: labelStyle.copyWith(color: primColor)), textDirection: TextDirection.ltr)..layout();
    tpTop.paint(canvas, const Offset(8, 6));

    final tpBot = TextPainter(text: TextSpan(text: botPrimStr, style: labelStyle.copyWith(color: primColor)), textDirection: TextDirection.ltr)..layout();
    tpBot.paint(canvas, Offset(8, size.height - 18));

    // Secondary Y-Axis Max & Min (right side)
    if (minSec != null && maxSec != null) {
      final topSecStr = (trackType == ExplorerTrackType.paceGap)
          ? _formatPace(minSec)
          : maxSec.toStringAsFixed(1);
      final botSecStr = (trackType == ExplorerTrackType.paceGap)
          ? _formatPace(maxSec)
          : minSec.toStringAsFixed(1);

      final tpSecTop = TextPainter(text: TextSpan(text: topSecStr, style: labelStyle.copyWith(color: secColor)), textDirection: TextDirection.ltr)..layout();
      tpSecTop.paint(canvas, Offset(size.width - tpSecTop.width - 8, 6));

      final tpSecBot = TextPainter(text: TextSpan(text: botSecStr, style: labelStyle.copyWith(color: secColor)), textDirection: TextDirection.ltr)..layout();
      tpSecBot.paint(canvas, Offset(size.width - tpSecBot.width - 8, size.height - 18));
    }

    // Legend at Top Center
    final tpLegend = TextPainter(
      text: TextSpan(
        children: [
          TextSpan(text: '- $primName  ', style: labelStyle.copyWith(color: primColor, fontWeight: FontWeight.bold)),
          if (secName.isNotEmpty)
            TextSpan(text: '--- $secName', style: labelStyle.copyWith(color: secColor, fontWeight: FontWeight.bold)),
        ],
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tpLegend.paint(canvas, Offset((size.width / 2) - (tpLegend.width / 2), 6));
  }

  void _drawLapBoundaryDividers(Canvas canvas, Size size) {
    final n = activeSamples.length;
    if (n <= 1 || trimmedLaps.length < 2) return;

    final w = size.width;
    final h = size.height;
    final dashPaint = Paint()
      ..color = LabTheme.textSecondary.withOpacity(0.22)
      ..strokeWidth = 1.0;

    const tagStyle = TextStyle(
      color: LabTheme.textSecondary,
      fontSize: 9.0,
      fontWeight: FontWeight.w700,
      fontFamily: 'Roboto',
    );

    final dividerXs = <double>[];
    for (int j = 0; j < trimmedLaps.length - 1; j++) {
      final boundaryDist = trimmedLaps[j].endDistanceM;
      final idx = _sampleIndexForDistance(boundaryDist);
      final x = (idx / (n - 1)) * w;
      dividerXs.add(x);

      const double dash = 4.0;
      const double gap = 4.0;
      double y = 16.0;
      while (y < h) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, math.min(h, y + dash)),
          dashPaint,
        );
        y += dash + gap;
      }
    }

    // Top tags (`L2`, `L3`, ...) with >= 28.0 px horizontal decluttering guard
    double lastTagX = -100.0;
    final firstLapNum =
        trimmedLaps.first.originalLapIndex ?? trimmedLaps.first.splitIndex;
    final firstLabelX = math.max(52.0, dividerXs.first * 0.5 - 8.0);
    if (firstLabelX + 20.0 < dividerXs.first - 6.0) {
      final tp0 = TextPainter(
        text: TextSpan(text: 'L$firstLapNum', style: tagStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp0.paint(canvas, Offset(firstLabelX, 20.0));
      lastTagX = firstLabelX;
    }

    for (int j = 0; j < dividerXs.length; j++) {
      final x = dividerXs[j];
      if ((x - lastTagX) < 28.0) continue;
      final nextLap = trimmedLaps[j + 1];
      final lapNum = nextLap.originalLapIndex ?? nextLap.splitIndex;
      final tp = TextPainter(
        text: TextSpan(text: 'L$lapNum', style: tagStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final drawX = x + 3.0;
      if (drawX + tp.width <= w - 48.0) {
        tp.paint(canvas, Offset(drawX, 20.0));
        lastTagX = x;
      }
    }
  }

  int _sampleIndexForDistance(double targetDistM) {
    int lo = 0;
    int hi = activeSamples.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (activeSamples[mid].distanceM < targetDistM) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  (String, String) _trackNames(ExplorerTrackType t) {
    switch (t) {
      case ExplorerTrackType.paceGap:
        return ('Pace', 'GAP');
      case ExplorerTrackType.heartRate:
        return ('Heart Rate', 'Power');
      case ExplorerTrackType.powerRe:
        return ('Power', 'RE_GAP');
      case ExplorerTrackType.cadenceStep:
        return ('Cadence', 'Step Length');
      case ExplorerTrackType.gctFlight:
        return ('GCT', 'Flight Time');
      case ExplorerTrackType.stiffnessVo:
        return ('k_leg', 'Vert Oscillation');
      case ExplorerTrackType.gctBalance:
        return ('GCT Balance % Left', '50% Symmetric');
    }
  }

  List<double?> _extractValues(ExplorerTrackType t, bool smooth) {
    return activeSamples.map((s) {
      switch (t) {
        case ExplorerTrackType.paceGap:
          return smooth ? (s.smoothedPaceSecPerKm ?? s.paceSecPerKm) : s.paceSecPerKm;
        case ExplorerTrackType.heartRate:
          return smooth ? (s.smoothedHeartRateBpm ?? s.heartRateBpm) : s.heartRateBpm;
        case ExplorerTrackType.powerRe:
          return smooth ? (s.smoothedPowerWatts ?? s.powerWatts) : s.powerWatts;
        case ExplorerTrackType.cadenceStep:
          return smooth ? (s.smoothedCadenceSpm ?? s.cadenceSpm) : s.cadenceSpm;
        case ExplorerTrackType.gctFlight:
          return smooth ? (s.smoothedStanceTimeMs ?? s.stanceTimeMs) : s.stanceTimeMs;
        case ExplorerTrackType.stiffnessVo:
          return smooth ? (s.smoothedLegStiffnessKNm ?? s.legStiffnessKNm) : s.legStiffnessKNm;
        case ExplorerTrackType.gctBalance:
          return s.stanceTimeBalancePercent;
      }
    }).toList();
  }

  static String _formatPace(double secPerKm) {
    if (secPerKm <= 0.0 || secPerKm.isNaN || secPerKm.isInfinite) return '-';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  List<double?> _extractSecondaryValues(ExplorerTrackType t, bool smooth) {
    return activeSamples.map((s) {
      switch (t) {
        case ExplorerTrackType.paceGap:
          return s.gapPaceSecPerKm;
        case ExplorerTrackType.heartRate:
          return smooth ? (s.smoothedPowerWatts ?? s.powerWatts) : s.powerWatts;
        case ExplorerTrackType.powerRe:
          return s.gradeAdjustedRunningEffectiveness;
        case ExplorerTrackType.cadenceStep:
          return (s.stepLengthMm != null) ? s.stepLengthMm! / 1000.0 : null;
        case ExplorerTrackType.gctFlight:
          return s.flightTimeMs;
        case ExplorerTrackType.stiffnessVo:
          return (s.verticalOscillationMm != null) ? s.verticalOscillationMm! / 10.0 : null;
        case ExplorerTrackType.gctBalance:
          return 50.0;
      }
    }).toList();
  }

  Color _colorForTrack(ExplorerTrackType t) {
    switch (t) {
      case ExplorerTrackType.paceGap:
        return LabTheme.primaryCyan;
      case ExplorerTrackType.heartRate:
        return LabTheme.actionRed;
      case ExplorerTrackType.powerRe:
        return LabTheme.monitorAmber;
      case ExplorerTrackType.cadenceStep:
        return LabTheme.accentIndigo;
      case ExplorerTrackType.gctFlight:
        return LabTheme.accentPurple;
      case ExplorerTrackType.stiffnessVo:
        return LabTheme.optimalGreen;
      case ExplorerTrackType.gctBalance:
        return Colors.tealAccent;
    }
  }

  Color _colorForSecondary(ExplorerTrackType t) {
    switch (t) {
      case ExplorerTrackType.paceGap:
        return LabTheme.monitorAmber;
      case ExplorerTrackType.heartRate:
        return LabTheme.primaryCyan.withOpacity(0.7);
      case ExplorerTrackType.powerRe:
        return LabTheme.primaryCyan;
      case ExplorerTrackType.cadenceStep:
        return LabTheme.primaryCyan;
      case ExplorerTrackType.gctFlight:
        return LabTheme.primaryCyan;
      case ExplorerTrackType.stiffnessVo:
        return LabTheme.accentIndigo;
      case ExplorerTrackType.gctBalance:
        return LabTheme.textMuted;
    }
  }

  @override
  bool shouldRepaint(covariant _ExplorerChartPainter oldDelegate) {
    return oldDelegate.hoveredIdx != hoveredIdx ||
        oldDelegate.trackType != trackType ||
        oldDelegate.useSmoothed != useSmoothed ||
        oldDelegate.useDistance != useDistance ||
        oldDelegate.activeSamples != activeSamples ||
        oldDelegate.trimmedLaps != trimmedLaps;
  }
}
