import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/chart_zoom_viewport.dart';
import '../../domain/models/sample_point.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/chart_hover_readout.dart';
import '../common/chart_zoom_controls.dart';
import '../common/responsive.dart';
import '../common/section_card.dart';
import '../common/telemetry_unavailable_card.dart';
import '../theme/lab_theme.dart';

enum _ScatterCentroidTarget { t1, t3 }

class _ScatterEntry {
  final SamplePoint sample;
  final double xVal;
  final double yVal;

  const _ScatterEntry({
    required this.sample,
    required this.xVal,
    required this.yVal,
  });
}

class _ScatterPlotData {
  static const double kLeftMargin = 48.0;
  static const double kRightMargin = 16.0;
  static const double kTopMargin = 14.0;
  static const double kBottomMargin = 26.0;

  final List<_ScatterEntry> drawnEntries;
  final double minX;
  final double maxX;
  final double minY;
  final double maxY;
  final double rangeX;
  final double rangeY;
  final bool invertX;

  const _ScatterPlotData({
    required this.drawnEntries,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
    required this.rangeX,
    required this.rangeY,
    required this.invertX,
  });

  Rect plotRect(Size size) {
    const left = kLeftMargin;
    final right = math.max(left + 10.0, size.width - kRightMargin);
    const top = kTopMargin;
    final bottom = math.max(top + 10.0, size.height - kBottomMargin);
    return Rect.fromLTRB(left, top, right, bottom);
  }

  Offset offsetFor(
    double xVal,
    double yVal,
    Size size, {
    ChartZoomViewport2D viewport = ChartZoomViewport2D.identity,
  }) {
    final rect = plotRect(size);
    double normX = (xVal - minX) / rangeX;
    if (invertX) normX = 1.0 - normX;
    final normY = (yVal - minY) / rangeY;
    final visX = viewport.toViewportX(normX);
    final visY = viewport.toViewportY(normY);
    final px = rect.left + visX * rect.width;
    final py = rect.bottom - visY * rect.height;
    return Offset(px, py);
  }

  static double _percentile(List<double> sorted, double q) {
    if (sorted.isEmpty) return 0.0;
    if (sorted.length == 1) return sorted.first;
    final pos = q.clamp(0.0, 1.0) * (sorted.length - 1);
    final lo = pos.floor();
    final hi = pos.ceil();
    if (lo == hi) return sorted[lo];
    final frac = pos - lo;
    return sorted[lo] * (1.0 - frac) + sorted[hi] * frac;
  }

  static _ScatterPlotData? build(AnalyzedActivity activity, int mode) {
    final active = activity.activeSamples;
    if (active.isEmpty) return null;

    final bool invertX = mode == 0;
    final valid = <_ScatterEntry>[];

    for (final s in active) {
      double? x;
      double? y;
      if (mode == 0) {
        x = s.stanceTimeMs;
        y = s.legStiffnessKNm;
      } else if (mode == 1) {
        x = s.cadenceSpm;
        y = s.stanceTimeMs;
      } else {
        x = s.paceSecPerKm;
        y = s.verticalRatioPercent;
      }
      if (x != null && y != null && x > 0 && y > 0 && x.isFinite && y.isFinite) {
        valid.add(_ScatterEntry(sample: s, xVal: x, yVal: y));
      }
    }
    if (valid.isEmpty) return null;

    // Robust P2–P98 percentile bounds so isolated slowdown/turn outliers never
    // crush 98% of the running cloud into a narrow corner of the chart.
    final sortedX = valid.map((e) => e.xVal).toList()..sort();
    final sortedY = valid.map((e) => e.yVal).toList()..sort();
    final bool usePercentiles = valid.length >= 20;

    double loX = usePercentiles ? _percentile(sortedX, 0.02) : sortedX.first;
    double hiX = usePercentiles ? _percentile(sortedX, 0.98) : sortedX.last;
    double loY = usePercentiles ? _percentile(sortedY, 0.02) : sortedY.first;
    double hiY = usePercentiles ? _percentile(sortedY, 0.98) : sortedY.last;

    // Always keep T1 / T3 centroids comfortably inside bounds in mode 0
    if (mode == 0) {
      for (final cx in [activity.t1GctMs, activity.t3GctMs]) {
        if (cx != null && cx.isFinite) {
          loX = math.min(loX, cx);
          hiX = math.max(hiX, cx);
        }
      }
      for (final cy in [activity.t1LegStiffnessKNm, activity.t3LegStiffnessKNm]) {
        if (cy != null && cy.isFinite) {
          loY = math.min(loY, cy);
          hiY = math.max(hiY, cy);
        }
      }
    }

    final double minSpanX = mode == 0 ? 12.0 : (mode == 1 ? 6.0 : 12.0);
    final double minSpanY = mode == 0 ? 0.8 : (mode == 1 ? 12.0 : 0.6);

    final double rawSpanX = math.max(minSpanX, hiX - loX);
    final double rawSpanY = math.max(minSpanY, hiY - loY);

    final double padX = rawSpanX * 0.08;
    final double padY = rawSpanY * 0.10;

    final double midX = 0.5 * (loX + hiX);
    final double midY = 0.5 * (loY + hiY);

    final double minX = math.max(0.0, midX - (rawSpanX / 2.0) - padX);
    final double maxX = midX + (rawSpanX / 2.0) + padX;
    final double minY = math.max(0.0, midY - (rawSpanY / 2.0) - padY);
    final double maxY = midY + (rawSpanY / 2.0) + padY;

    // Filter to in-bounds samples prior to downsampling so every plotted dot
    // sits cleanly inside the robust viewport without piling up on frame edges.
    final inBounds = valid
        .where(
          (e) =>
              e.xVal >= minX &&
              e.xVal <= maxX &&
              e.yVal >= minY &&
              e.yVal <= maxY,
        )
        .toList();
    final source = inBounds.isNotEmpty ? inBounds : valid;

    final step = math.max(1, source.length ~/ 600);
    final drawn = <_ScatterEntry>[];
    for (int i = 0; i < source.length; i += step) {
      drawn.add(source[i]);
    }

    return _ScatterPlotData(
      drawnEntries: drawn,
      minX: minX,
      maxX: maxX,
      minY: minY,
      maxY: maxY,
      rangeX: math.max(1e-3, maxX - minX),
      rangeY: math.max(1e-3, maxY - minY),
      invertX: invertX,
    );
  }
}

class StiffnessScatterChart extends StatefulWidget {
  final AnalyzedActivity activity;
  final AppLocale locale;

  const StiffnessScatterChart({
    super.key,
    required this.activity,
    this.locale = AppLocale.en,
  });

  @override
  State<StiffnessScatterChart> createState() => _StiffnessScatterChartState();
}

class _StiffnessScatterChartState extends State<StiffnessScatterChart> {
  int _mode = 0; // 0: GCT vs Leg Stiffness, 1: Cadence vs GCT, 2: Pace vs Vertical Ratio
  int? _hoveredEntryIdx;
  _ScatterCentroidTarget? _hoveredCentroid;
  ChartZoomViewport2D _viewport = ChartZoomViewport2D.identity;
  ChartZoomViewport2D? _panStartViewport;
  Offset? _panStartFocal;
  double? _pinchBaseZoom;
  Offset? _pinchAnchorGlobalNorm;

  @override
  void didUpdateWidget(covariant StiffnessScatterChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activity != oldWidget.activity) {
      _hoveredEntryIdx = null;
      _hoveredCentroid = null;
      _viewport = ChartZoomViewport2D.identity;
      _clearGestureModes();
    }
  }

  void _clearGestureModes() {
    _panStartViewport = null;
    _panStartFocal = null;
    _pinchBaseZoom = null;
    _pinchAnchorGlobalNorm = null;
  }

  void _handlePinchStart(ScaleStartDetails details, Rect rect) {
    _clearGestureModes();
    _pinchBaseZoom = _viewport.zoom;
    final ax = rect.width > 0.0
        ? ((details.localFocalPoint.dx - rect.left) / rect.width)
            .clamp(0.0, 1.0)
            .toDouble()
        : 0.5;
    final ay = rect.height > 0.0
        ? ((rect.bottom - details.localFocalPoint.dy) / rect.height)
            .clamp(0.0, 1.0)
            .toDouble()
        : 0.5;
    _pinchAnchorGlobalNorm = Offset(
      _viewport.fromViewportX(ax),
      _viewport.fromViewportY(ay),
    );
  }

  void _handlePinchUpdate(ScaleUpdateDetails details, Rect rect) {
    if (rect.width <= 0.0 || rect.height <= 0.0) return;
    _pinchBaseZoom ??= _viewport.zoom;
    final ax = ((details.localFocalPoint.dx - rect.left) / rect.width)
        .clamp(0.0, 1.0)
        .toDouble();
    final ay = ((rect.bottom - details.localFocalPoint.dy) / rect.height)
        .clamp(0.0, 1.0)
        .toDouble();
    _pinchAnchorGlobalNorm ??= Offset(
      _viewport.fromViewportX(ax),
      _viewport.fromViewportY(ay),
    );

    final rawNext = (_pinchBaseZoom! * math.max(0.1, details.scale))
        .clamp(ChartZoomViewport2D.minZoom, ChartZoomViewport2D.maxZoom)
        .toDouble();
    final snappedZoom = (rawNext < _viewport.zoom &&
            rawNext <= ChartZoomViewport2D.snapResetThreshold)
        ? ChartZoomViewport2D.minZoom
        : rawNext;
    if (snappedZoom <= 1.0001) {
      setState(() => _viewport = ChartZoomViewport2D.identity);
      return;
    }
    final nextSpan = 1.0 / snappedZoom;
    final maxStart = math.max(0.0, 1.0 - nextSpan);
    final nextStartX =
        (_pinchAnchorGlobalNorm!.dx - ax * nextSpan).clamp(0.0, maxStart).toDouble();
    final nextStartY =
        (_pinchAnchorGlobalNorm!.dy - ay * nextSpan).clamp(0.0, maxStart).toDouble();
    setState(() {
      _viewport = ChartZoomViewport2D(
        zoom: snappedZoom,
        viewStartX: nextStartX,
        viewStartY: nextStartY,
      );
    });
  }

  void _updateHover(Offset localPos, Size size, _ScatterPlotData plotData) {
    final act = widget.activity;
    final rect = plotData.plotRect(size);
    final visibleBounds = rect.inflate(8.0);

    // Prioritize T1 / T3 centroids in mode 0 when pointer is right on top of them
    if (_mode == 0 &&
        act.t1GctMs != null &&
        act.t3GctMs != null &&
        act.t1LegStiffnessKNm != null &&
        act.t3LegStiffnessKNm != null) {
      final p1 = plotData.offsetFor(
        act.t1GctMs!,
        act.t1LegStiffnessKNm!,
        size,
        viewport: _viewport,
      );
      final p3 = plotData.offsetFor(
        act.t3GctMs!,
        act.t3LegStiffnessKNm!,
        size,
        viewport: _viewport,
      );
      final d1 = visibleBounds.contains(p1)
          ? (p1 - localPos).distance
          : double.infinity;
      final d3 = visibleBounds.contains(p3)
          ? (p3 - localPos).distance
          : double.infinity;
      if (d1 <= 14.0 || d3 <= 14.0) {
        final target = d1 <= d3
            ? _ScatterCentroidTarget.t1
            : _ScatterCentroidTarget.t3;
        if (_hoveredCentroid != target || _hoveredEntryIdx != null) {
          setState(() {
            _hoveredCentroid = target;
            _hoveredEntryIdx = null;
          });
        }
        return;
      }
    }

    int? bestIdx;
    double bestDistSq = double.infinity;
    final entries = plotData.drawnEntries;
    for (int i = 0; i < entries.length; i++) {
      final pt = plotData.offsetFor(
        entries[i].xVal,
        entries[i].yVal,
        size,
        viewport: _viewport,
      );
      if (!visibleBounds.contains(pt)) continue;
      final dx = pt.dx - localPos.dx;
      final dy = pt.dy - localPos.dy;
      final dSq = dx * dx + dy * dy;
      if (dSq < bestDistSq) {
        bestDistSq = dSq;
        bestIdx = i;
      }
    }

    if (_hoveredEntryIdx != bestIdx || _hoveredCentroid != null) {
      setState(() {
        _hoveredEntryIdx = bestIdx;
        _hoveredCentroid = null;
      });
    }
  }

  List<ChartReadoutToken> _buildReadoutTokens(
    _ScatterPlotData? plotData,
    bool isIt,
  ) {
    final act = widget.activity;

    if (_hoveredCentroid != null && _mode == 0) {
      final isT1 = _hoveredCentroid == _ScatterCentroidTarget.t1;
      final gct = isT1 ? act.t1GctMs : act.t3GctMs;
      final kLeg = isT1 ? act.t1LegStiffnessKNm : act.t3LegStiffnessKNm;
      final dKLeg = act.fatigueDriftLegStiffnessPercent;
      final dGct = act.fatigueDriftGctPercent;
      return [
        ChartReadoutToken(
          label: isIt ? 'Centroide' : 'Centroid',
          value: isT1
              ? (isIt ? 'T1 (Fresco)' : 'T1 (Fresh)')
              : (isIt ? 'T3 (Affaticato)' : 'T3 (Fatigued)'),
          color: isT1 ? LabTheme.optimalGreen : LabTheme.actionRed,
          valueKey: const ValueKey('chart2_readout_primary'),
        ),
        if (gct != null)
          ChartReadoutToken(
            label: isIt ? 'TCS' : 'GCT',
            value: '${gct.toStringAsFixed(0)} ms',
            color: LabTheme.textPrimary,
          ),
        if (kLeg != null)
          ChartReadoutToken(
            label: 'k_leg',
            value: '${kLeg.toStringAsFixed(2)} kN/m',
            color: LabTheme.primaryCyan,
          ),
        if (dKLeg != null)
          ChartReadoutToken(
            label: 'Δk_leg',
            value: '${dKLeg >= 0 ? '+' : ''}${dKLeg.toStringAsFixed(1)}%',
            color: dKLeg >= -5.0 ? LabTheme.optimalGreen : LabTheme.actionRed,
          ),
        if (dGct != null)
          ChartReadoutToken(
            label: 'Δt_c',
            value: '${dGct >= 0 ? '+' : ''}${dGct.toStringAsFixed(1)}%',
            color: dGct <= 5.0 ? LabTheme.optimalGreen : LabTheme.actionRed,
          ),
      ];
    }

    if (plotData == null ||
        _hoveredEntryIdx == null ||
        _hoveredEntryIdx! < 0 ||
        _hoveredEntryIdx! >= plotData.drawnEntries.length) {
      return const [];
    }

    final entry = plotData.drawnEntries[_hoveredEntryIdx!];
    final sample = entry.sample;
    final distKm = '${(sample.filteredDistanceM / 1000.0).toStringAsFixed(2)} km';

    if (_mode == 0) {
      return [
        ChartReadoutToken(
          label: 'Lap',
          value: 'L${sample.lapIndex} • $distKm',
          color: LabTheme.textPrimary,
          valueKey: const ValueKey('chart2_readout_primary'),
        ),
        ChartReadoutToken(
          label: isIt ? 'TCS' : 'GCT',
          value: '${entry.xVal.toStringAsFixed(0)} ms',
          color: LabTheme.accentIndigo,
        ),
        ChartReadoutToken(
          label: 'k_leg',
          value: '${entry.yVal.toStringAsFixed(2)} kN/m',
          color: LabTheme.primaryCyan,
        ),
        ChartReadoutToken(
          label: isIt ? 'Passo' : 'Pace',
          value: formatChartPace(sample.paceSecPerKm),
          color: LabTheme.optimalGreen,
        ),
      ];
    } else if (_mode == 1) {
      return [
        ChartReadoutToken(
          label: 'Lap',
          value: 'L${sample.lapIndex} • $distKm',
          color: LabTheme.textPrimary,
          valueKey: const ValueKey('chart2_readout_primary'),
        ),
        ChartReadoutToken(
          label: isIt ? 'Cadenza' : 'Cadence',
          value: '${entry.xVal.toStringAsFixed(0)} spm',
          color: LabTheme.primaryCyan,
        ),
        ChartReadoutToken(
          label: isIt ? 'TCS' : 'GCT',
          value: '${entry.yVal.toStringAsFixed(0)} ms',
          color: LabTheme.accentIndigo,
        ),
        ChartReadoutToken(
          label: isIt ? 'Passo' : 'Pace',
          value: formatChartPace(sample.paceSecPerKm),
          color: LabTheme.optimalGreen,
        ),
      ];
    } else {
      return [
        ChartReadoutToken(
          label: 'Lap',
          value: 'L${sample.lapIndex} • $distKm',
          color: LabTheme.textPrimary,
          valueKey: const ValueKey('chart2_readout_primary'),
        ),
        ChartReadoutToken(
          label: isIt ? 'Passo' : 'Pace',
          value: formatChartPace(entry.xVal),
          color: LabTheme.primaryCyan,
        ),
        ChartReadoutToken(
          label: isIt ? 'Rapporto Vert.' : 'Vert. Ratio',
          value: '${entry.yVal.toStringAsFixed(1)}%',
          color: LabTheme.monitorAmber,
        ),
        if (sample.verticalOscillationCm != null)
          ChartReadoutToken(
            label: isIt ? 'Osc. Vert.' : 'Vert. Osc.',
            value: '${sample.verticalOscillationCm!.toStringAsFixed(1)} cm',
            color: LabTheme.accentIndigo,
          ),
      ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final act = widget.activity;
    final s = AppStrings.of(widget.locale);
    final isIt = s.isIt;
    final isMobile = Responsive.isMobile(context);
    final useTouch = Responsive.useTouchSheets(context);
    final guide = const ChartReadingGuideBuilder().buildGuide(
      chartId: 'chart2_stiffness',
      profile: act.profile,
      runType: act.sessionRunType,
      locale: widget.locale,
      isHillyCourse: act.isHillyCourse,
      runTypeMode: act.runTypeMode,
      distinctActiveRunTypes: act.distinctActiveLapRunTypes,
    );

    if (!act.detectedHardware.hasRunningDynamics) {
      return SectionCard(
        title: s.chart2Title,
        subtitle: s.chart2Subtitle,
        tierBadge: 'TIER 3 • CHART 2',
        readingGuide: guide,
        locale: widget.locale,
        child: TelemetryUnavailableCard(
          chartId: 'chart2_stiffness',
          locale: widget.locale,
          missingStreams: const ['GCT', 'k_leg', 'Vert. Ratio'],
        ),
      );
    }

    final plotData = _ScatterPlotData.build(act, _mode);
    final readoutTokens = _buildReadoutTokens(plotData, isIt);

    return SectionCard(
      title: s.chart2Title,
      subtitle: s.chart2Subtitle,
      tierBadge: 'TIER 3 • CHART 2',
      readingGuide: guide,
      locale: widget.locale,
      trailing: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _modeButton(0, isIt ? 'TCS vs Rigidezza' : 'GCT vs Stiffness'),
          _modeButton(1, isIt ? 'Cadenza vs TCS' : 'Cadence vs GCT'),
          _modeButton(2, isIt ? 'Passo vs VR' : 'Pace vs VR'),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (act.hasInsufficientBfdiData ||
              act.t1GctMs == null ||
              act.t3GctMs == null) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                key: const ValueKey('chart2_insufficient_distance_badge'),
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: LabTheme.monitorAmberBg.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: LabTheme.monitorAmber.withOpacity(0.55),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 12,
                      color: LabTheme.monitorAmber,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      s.bfdiInsufficientDistanceBadge,
                      style: const TextStyle(
                        color: LabTheme.monitorAmber,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          ChartHoverReadoutBar(
            barKey: const ValueKey('chart2_hover_readout'),
            idleHint: s.tier3InspectHint,
            tokens: readoutTokens,
            isCompact: isMobile,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 260,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final canvasSize = Size(constraints.maxWidth, 260);
                final rect = plotData?.plotRect(canvasSize) ??
                    Rect.fromLTWH(0, 0, canvasSize.width, canvasSize.height);

                final gestures = <Type, GestureRecognizerFactory>{
                  if (plotData != null && _viewport.isZoomed)
                    ChartSinglePointerPanGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                            ChartSinglePointerPanGestureRecognizer>(
                      () => ChartSinglePointerPanGestureRecognizer(
                        debugOwner: this,
                      ),
                      (ChartSinglePointerPanGestureRecognizer inst) {
                        inst.onStart = (d) {
                          _panStartViewport = _viewport;
                          _panStartFocal = d.localPosition;
                        };
                        inst.onUpdate = (d) {
                          if (_panStartViewport == null ||
                              _panStartFocal == null ||
                              rect.width <= 0.0 ||
                              rect.height <= 0.0) {
                            return;
                          }
                          final dxFrac =
                              (d.localPosition.dx - _panStartFocal!.dx) /
                                  rect.width;
                          final dyFrac =
                              -(d.localPosition.dy - _panStartFocal!.dy) /
                                  rect.height;
                          final next = _panStartViewport!
                              .panByNormalizedDelta(dxFrac, dyFrac);
                          if (next != _viewport) {
                            setState(() => _viewport = next);
                          }
                        };
                        inst.onEnd = (_) => _clearGestureModes();
                        inst.onCancel = _clearGestureModes;
                      },
                    )
                  else if (plotData != null)
                    ChartSinglePointerHorizontalDragGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                            ChartSinglePointerHorizontalDragGestureRecognizer>(
                      () => ChartSinglePointerHorizontalDragGestureRecognizer(
                        debugOwner: this,
                      ),
                      (ChartSinglePointerHorizontalDragGestureRecognizer inst) {
                        inst.onStart = (d) =>
                            _updateHover(d.localPosition, canvasSize, plotData);
                        inst.onUpdate = (d) =>
                            _updateHover(d.localPosition, canvasSize, plotData);
                      },
                    ),
                  if (plotData != null)
                    ChartPinchScaleGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                            ChartPinchScaleGestureRecognizer>(
                      () => ChartPinchScaleGestureRecognizer(debugOwner: this),
                      (ChartPinchScaleGestureRecognizer inst) {
                        inst.onStart = (d) => _handlePinchStart(d, rect);
                        inst.onUpdate = (d) => _handlePinchUpdate(d, rect);
                        inst.onEnd = (_) => _clearGestureModes();
                      },
                    ),
                  if (plotData != null)
                    TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                        TapGestureRecognizer>(
                      () => TapGestureRecognizer(debugOwner: this),
                      (TapGestureRecognizer inst) {
                        inst.onTapDown = (d) =>
                            _updateHover(d.localPosition, canvasSize, plotData);
                      },
                    ),
                };

                return Listener(
                  onPointerSignal: plotData == null
                      ? null
                      : (e) {
                          handleChartZoomPointerSignal(
                            event: e,
                            currentZoom: _viewport.zoom,
                            plotBounds: rect,
                            onZoom: (nextZoom, ax, ay) {
                              if (!mounted) return;
                              setState(() {
                                _viewport = _viewport.zoomAtAnchor(
                                  nextZoom: nextZoom,
                                  anchorX: ax,
                                  anchorY: ay,
                                );
                              });
                            },
                          );
                        },
                  child: MouseRegion(
                    cursor: _viewport.isZoomed
                        ? SystemMouseCursors.grab
                        : MouseCursor.defer,
                    onHover: plotData == null
                        ? null
                        : (e) => _updateHover(
                              e.localPosition,
                              canvasSize,
                              plotData,
                            ),
                    onExit: (_) {
                      if (!useTouch &&
                          (_hoveredEntryIdx != null ||
                              _hoveredCentroid != null)) {
                        setState(() {
                          _hoveredEntryIdx = null;
                          _hoveredCentroid = null;
                        });
                      }
                    },
                    child: RawGestureDetector(
                      key: const ValueKey('chart2_touch_scrub_area'),
                      behavior: HitTestBehavior.opaque,
                      gestures: gestures,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: canvasSize,
                          painter: _ScatterPainter(
                            activity: act,
                            mode: _mode,
                            plotData: plotData,
                            hoveredEntryIdx: _hoveredEntryIdx,
                            hoveredCentroid: _hoveredCentroid,
                            viewport: _viewport,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          ChartZoomViewportBar(
            indicatorKey: const ValueKey('chart2_viewport_indicator'),
            isZoomed: _viewport.isZoomed,
            startFraction: _viewport.clampedViewStartX,
            widthFraction: _viewport.visibleSpan,
          ),
          if (plotData != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: ChartZoomToolbar(
                keyPrefix: 'chart2',
                zoom: _viewport.zoom,
                locale: widget.locale,
                compact: isMobile,
                onZoomIn: () => setState(() => _viewport = _viewport.zoomIn()),
                onZoomOut: () =>
                    setState(() => _viewport = _viewport.zoomOut()),
                onReset: () => setState(() => _viewport = _viewport.reset()),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 6,
            children: [
              _legendDot(
                LabTheme.optimalGreen,
                isIt
                    ? 'Centroide Inizio T1 (Fresco)'
                    : 'Early Run T1 Centroid (Fresh)',
              ),
              _legendDot(
                LabTheme.actionRed,
                isIt
                    ? 'Centroide Fine T3 (Affaticato)'
                    : 'Late Run T3 Centroid (Fatigued)',
              ),
              _legendDot(
                LabTheme.primaryCyan,
                isIt ? '-> Vettore Deriva da Fatica' : '-> Fatigue Drift Vector',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _modeButton(int mode, String label) {
    final isSel = _mode == mode;
    return OutlinedButton(
      onPressed: () => setState(() {
        _mode = mode;
        _hoveredEntryIdx = null;
        _hoveredCentroid = null;
        _viewport = ChartZoomViewport2D.identity;
        _clearGestureModes();
      }),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        backgroundColor:
            isSel ? LabTheme.primaryCyan.withOpacity(0.15) : Colors.transparent,
        side: BorderSide(color: isSel ? LabTheme.primaryCyan : LabTheme.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isSel ? LabTheme.primaryCyan : LabTheme.textSecondary,
          fontSize: 11,
          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(color: LabTheme.textSecondary, fontSize: 11),
          ),
        ),
      ],
    );
  }
}

class _ScatterPainter extends CustomPainter {
  final AnalyzedActivity activity;
  final int mode;
  final _ScatterPlotData? plotData;
  final int? hoveredEntryIdx;
  final _ScatterCentroidTarget? hoveredCentroid;
  final ChartZoomViewport2D viewport;

  _ScatterPainter({
    required this.activity,
    required this.mode,
    required this.plotData,
    required this.hoveredEntryIdx,
    required this.hoveredCentroid,
    this.viewport = ChartZoomViewport2D.identity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final data = plotData;
    if (data == null || data.drawnEntries.isEmpty) return;

    final rect = data.plotRect(size);

    // Subtle plot frame & grid
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.35)
      ..strokeWidth = 0.8;
    for (int i = 0; i <= 4; i++) {
      final y = rect.top + (rect.height / 4.0) * i;
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), gridPaint);
    }
    for (int i = 0; i <= 4; i++) {
      final x = rect.left + (rect.width / 4.0) * i;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), gridPaint);
    }

    // Emphasize center quadrant dividers slightly
    final midGridPaint = Paint()
      ..color = LabTheme.borderLight.withOpacity(0.45)
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(rect.left, rect.center.dy),
      Offset(rect.right, rect.center.dy),
      midGridPaint,
    );
    canvas.drawLine(
      Offset(rect.center.dx, rect.top),
      Offset(rect.center.dx, rect.bottom),
      midGridPaint,
    );

    // Dynamic Visible Axis Ticks (Y: visMin..visMax; X: left..right)
    final visMinY = data.minY + viewport.clampedViewStartY * data.rangeY;
    final visMaxY = data.minY + viewport.viewEndY * data.rangeY;
    final visMidY = 0.5 * (visMinY + visMaxY);
    _drawAxisLabel(
      canvas,
      _formatY(visMaxY),
      Offset(rect.left - 6, rect.top - 5),
      alignRight: true,
    );
    _drawAxisLabel(
      canvas,
      _formatY(visMidY),
      Offset(rect.left - 6, rect.center.dy - 5),
      alignRight: true,
    );
    _drawAxisLabel(
      canvas,
      _formatY(visMinY),
      Offset(rect.left - 6, rect.bottom - 9),
      alignRight: true,
    );

    final double leftXVal = data.invertX
        ? data.maxX - viewport.clampedViewStartX * data.rangeX
        : data.minX + viewport.clampedViewStartX * data.rangeX;
    final double rightXVal = data.invertX
        ? data.maxX - viewport.viewEndX * data.rangeX
        : data.minX + viewport.viewEndX * data.rangeX;
    final double midXVal = 0.5 * (leftXVal + rightXVal);

    _drawAxisLabel(
      canvas,
      _formatX(leftXVal),
      Offset(rect.left, rect.bottom + 6),
    );
    _drawAxisLabel(
      canvas,
      _formatX(midXVal),
      Offset(rect.center.dx, rect.bottom + 6),
      alignCenter: true,
    );
    _drawAxisLabel(
      canvas,
      _formatX(rightXVal),
      Offset(rect.right, rect.bottom + 6),
      alignRight: true,
    );

    canvas.save();
    canvas.clipRect(rect);

    final dotPaint = Paint()..style = PaintingStyle.fill;

    // Draw active sample dots
    for (final entry in data.drawnEntries) {
      final pt = data.offsetFor(entry.xVal, entry.yVal, size, viewport: viewport);
      dotPaint.color = _speedColor(entry.sample.speedMs).withOpacity(0.55);
      canvas.drawCircle(pt, 2.3, dotPaint);
    }

    // Draw T1 and T3 Centroids + Fatigue Vector if in mode 0
    Offset? p1;
    Offset? p2;
    if (mode == 0 &&
        activity.t1GctMs != null &&
        activity.t3GctMs != null &&
        activity.t1LegStiffnessKNm != null &&
        activity.t3LegStiffnessKNm != null) {
      p1 = data.offsetFor(
        activity.t1GctMs!,
        activity.t1LegStiffnessKNm!,
        size,
        viewport: viewport,
      );
      p2 = data.offsetFor(
        activity.t3GctMs!,
        activity.t3LegStiffnessKNm!,
        size,
        viewport: viewport,
      );

      // Fatigue Vector Arrow (Cyan)
      final arrowPaint = Paint()
        ..color = LabTheme.primaryCyan
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      canvas.drawLine(p1, p2, arrowPaint);

      // Centroid T1 circle (Green)
      canvas.drawCircle(p1, 7, Paint()..color = LabTheme.optimalGreen);
      canvas.drawCircle(
        p1,
        7,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );

      // Centroid T3 circle (Red)
      canvas.drawCircle(p2, 7, Paint()..color = LabTheme.actionRed);
      canvas.drawCircle(
        p2,
        7,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // Draw interactive hover crosshair & highlight ring
    Offset? focusPt;
    Color focusColor = LabTheme.primaryCyan;
    double highlightRadius = 4.5;

    if (hoveredCentroid != null && p1 != null && p2 != null) {
      final isT1 = hoveredCentroid == _ScatterCentroidTarget.t1;
      focusPt = isT1 ? p1 : p2;
      focusColor = isT1 ? LabTheme.optimalGreen : LabTheme.actionRed;
      highlightRadius = 10.5;
    } else if (hoveredEntryIdx != null &&
        hoveredEntryIdx! >= 0 &&
        hoveredEntryIdx! < data.drawnEntries.length) {
      final e = data.drawnEntries[hoveredEntryIdx!];
      focusPt = data.offsetFor(e.xVal, e.yVal, size, viewport: viewport);
      focusColor = LabTheme.primaryCyan;
    }

    if (focusPt != null) {
      final crosshairPaint = Paint()
        ..color = LabTheme.textPrimary.withOpacity(0.4)
        ..strokeWidth = 1.0;
      canvas.drawLine(
        Offset(focusPt.dx, rect.top),
        Offset(focusPt.dx, rect.bottom),
        crosshairPaint,
      );
      canvas.drawLine(
        Offset(rect.left, focusPt.dy),
        Offset(rect.right, focusPt.dy),
        crosshairPaint,
      );

      canvas.drawCircle(
        focusPt,
        highlightRadius + 4.5,
        Paint()..color = focusColor.withOpacity(0.24),
      );
      if (hoveredCentroid == null) {
        canvas.drawCircle(focusPt, highlightRadius, Paint()..color = focusColor);
        canvas.drawCircle(
          focusPt,
          highlightRadius,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      } else {
        canvas.drawCircle(
          focusPt,
          highlightRadius,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }
    }

    canvas.restore();
  }

  String _formatY(double val) {
    if (mode == 0) return val.toStringAsFixed(1);
    if (mode == 1) return '${val.round()} ms';
    return '${val.toStringAsFixed(1)}%';
  }

  String _formatX(double val) {
    if (mode == 0) return '${val.round()} ms';
    if (mode == 1) return '${val.round()} spm';
    final totalSec = val.round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  void _drawAxisLabel(
    Canvas canvas,
    String text,
    Offset anchor, {
    bool alignRight = false,
    bool alignCenter = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: LabTheme.textMuted,
          fontSize: 9.0,
          fontWeight: FontWeight.w500,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    double dx = anchor.dx;
    if (alignRight) {
      dx -= tp.width;
    } else if (alignCenter) {
      dx -= tp.width / 2.0;
    }
    tp.paint(canvas, Offset(dx, anchor.dy));
  }

  Color _speedColor(double v) {
    if (v >= 3.8) return LabTheme.primaryCyan;
    if (v >= 3.2) return LabTheme.accentIndigo;
    return LabTheme.textMuted;
  }

  @override
  bool shouldRepaint(covariant _ScatterPainter oldDelegate) {
    return oldDelegate.mode != mode ||
        oldDelegate.activity != activity ||
        oldDelegate.hoveredEntryIdx != hoveredEntryIdx ||
        oldDelegate.hoveredCentroid != hoveredCentroid ||
        oldDelegate.viewport != viewport;
  }
}
