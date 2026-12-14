import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/chart_zoom_viewport.dart';
import '../../domain/models/raw_fit_activity.dart';
import '../../domain/models/sample_point.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/chart_zoom_controls.dart';
import '../common/discontinuity_painter.dart';
import '../common/responsive.dart';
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

/// Primary Y-axis bounds computed for Chart 1 (`SynchronizedExplorerChart`).
class ExplorerAxisBounds {
  final double min;
  final double max;
  final double range;

  const ExplorerAxisBounds({
    required this.min,
    required this.max,
    required this.range,
  });
}

/// Computes primary Y-axis bounds for [trackType]. For [ExplorerTrackType.gctBalance],
/// expands bounds to at least `[49.5, 50.5]` so the `50.0%` symmetry reference line
/// always plots cleanly on the shared primary scale (Domain §9.2).
ExplorerAxisBounds computeExplorerPrimaryAxisBounds(
  ExplorerTrackType trackType,
  List<double> validValues,
) {
  if (validValues.isEmpty) {
    return trackType == ExplorerTrackType.gctBalance
        ? const ExplorerAxisBounds(min: 49.5, max: 50.5, range: 1.0)
        : const ExplorerAxisBounds(min: 0.0, max: 1.0, range: 1.0);
  }
  double minVal = validValues.reduce(math.min);
  double maxVal = validValues.reduce(math.max);
  if (trackType == ExplorerTrackType.gctBalance) {
    minVal = math.min(minVal, 49.5);
    maxVal = math.max(maxVal, 50.5);
  }
  final range = math.max(0.001, maxVal - minVal);
  return ExplorerAxisBounds(min: minVal, max: maxVal, range: range);
}

/// Formats top and bottom primary Y-axis labels for Chart 1 (Domain §9.2).
(String topLabel, String bottomLabel) formatExplorerPrimaryAxisLabels(
  ExplorerTrackType trackType,
  double minPrimary,
  double maxPrimary,
) {
  if (trackType == ExplorerTrackType.paceGap) {
    return (
      _formatExplorerPace(minPrimary),
      _formatExplorerPace(maxPrimary),
    );
  }
  return (maxPrimary.toStringAsFixed(1), minPrimary.toStringAsFixed(1));
}

String _formatExplorerPace(double secPerKm) {
  if (secPerKm <= 0.0 || secPerKm.isNaN || secPerKm.isInfinite) return '-';
  final totalSec = secPerKm.round();
  final m = totalSec ~/ 60;
  final s = totalSec % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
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
  State<SynchronizedExplorerChart> createState() =>
      _SynchronizedExplorerChartState();
}

class _SynchronizedExplorerChartState extends State<SynchronizedExplorerChart> {
  ExplorerTrackType _selectedTrack = ExplorerTrackType.paceGap;
  ChartZoomViewport1D _viewport = ChartZoomViewport1D.identity;
  ChartZoomViewport1D? _panStartViewport;
  double? _panStartFocalDx;
  double? _pinchBaseZoom;
  double? _pinchAnchorGlobalNorm;

  @override
  void didUpdateWidget(covariant SynchronizedExplorerChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activity != oldWidget.activity) {
      if (!_isTrackAvailable(_selectedTrack, widget.activity)) {
        _selectedTrack = ExplorerTrackType.paceGap;
      }
      _viewport = ChartZoomViewport1D.identity;
      _clearGestureModes();
      final hovered = widget.controller.hoveredSampleIndex;
      final newLen = widget.activity.activeSamples.length;
      if (hovered != null && (newLen == 0 || hovered >= newLen)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.controller.setHoveredIndex(null);
          }
        });
      }
    }
  }

  void _clearGestureModes() {
    _panStartViewport = null;
    _panStartFocalDx = null;
    _pinchBaseZoom = null;
    _pinchAnchorGlobalNorm = null;
  }

  bool _isTrackAvailable(ExplorerTrackType t, AnalyzedActivity act) {
    final streams = act.detectedHardware.streams;
    switch (t) {
      case ExplorerTrackType.paceGap:
        return true;
      case ExplorerTrackType.heartRate:
        return streams.hasHeartRate || act.avgHeartRateBpm != null;
      case ExplorerTrackType.powerRe:
        return streams.hasPower || act.avgPowerWatts != null;
      case ExplorerTrackType.cadenceStep:
        return streams.hasCadence || act.avgCadenceSpm != null;
      case ExplorerTrackType.gctFlight:
        return streams.hasStanceTime || act.avgStanceTimeMs != null;
      case ExplorerTrackType.stiffnessVo:
        return streams.hasVerticalOscillation ||
            act.legStiffnessKNm != null ||
            act.avgVerticalOscillationCm != null;
      case ExplorerTrackType.gctBalance:
        return streams.hasGctBalance || act.avgStanceTimeBalancePercent != null;
    }
  }

  void _updateScrubFromLocalDx(double dx, double width, int sampleCount) {
    if (sampleCount <= 1 || width <= 0.0) return;
    final viewportFraction = (dx / width).clamp(0.0, 1.0);
    final globalFraction = _viewport.fromViewportFraction(viewportFraction);
    final sampleIdx = (globalFraction * (sampleCount - 1)).round();
    widget.controller.setHoveredIndex(sampleIdx);
  }

  void _handlePinchStart(ScaleStartDetails details, double width) {
    _clearGestureModes();
    _pinchBaseZoom = _viewport.zoom;
    final localFrac =
        width > 0.0 ? (details.localFocalPoint.dx / width).clamp(0.0, 1.0) : 0.5;
    _pinchAnchorGlobalNorm = _viewport.fromViewportFraction(localFrac);
  }

  void _handlePinchUpdate(ScaleUpdateDetails details, double width) {
    if (width <= 0.0) return;
    _pinchBaseZoom ??= _viewport.zoom;
    final focalFrac = (details.localFocalPoint.dx / width).clamp(0.0, 1.0);
    _pinchAnchorGlobalNorm ??= _viewport.fromViewportFraction(focalFrac);
    final rawNext = (_pinchBaseZoom! * math.max(0.1, details.scale))
        .clamp(ChartZoomViewport1D.minZoom, ChartZoomViewport1D.maxZoom)
        .toDouble();
    final snappedZoom = (rawNext < _viewport.zoom &&
            rawNext <= ChartZoomViewport1D.snapResetThreshold)
        ? ChartZoomViewport1D.minZoom
        : rawNext;
    if (snappedZoom <= 1.0001) {
      setState(() => _viewport = ChartZoomViewport1D.identity);
      return;
    }
    final nextSpan = 1.0 / snappedZoom;
    final maxStart = math.max(0.0, 1.0 - nextSpan);
    final nextStart = (_pinchAnchorGlobalNorm! - focalFrac * nextSpan)
        .clamp(0.0, maxStart)
        .toDouble();
    setState(() {
      _viewport = ChartZoomViewport1D(zoom: snappedZoom, viewStart: nextStart);
    });
  }

  @override
  Widget build(BuildContext context) {
    final act = widget.activity;
    final active = act.activeSamples;
    if (active.isEmpty) {
      return const SizedBox.shrink();
    }

    final s = AppStrings.of(widget.controller.locale);
    final isIt = s.isIt;
    final isMobile = Responsive.isMobile(context);
    final useTouch = Responsive.useTouchSheets(context);
    final chartHeight = isMobile ? 230.0 : 280.0;

    final hoveredIdx = widget.controller.hoveredSampleIndex;
    final hoveredSample =
        (hoveredIdx != null && hoveredIdx >= 0 && hoveredIdx < active.length)
            ? active[hoveredIdx]
            : active.last;

    final lapPhaseByIndex = <int, LapPhase>{
      for (final lap in act.editableLaps) lap.lapIndex: lap.phase,
    };
    final hoveredPhase = lapPhaseByIndex[hoveredSample.lapIndex];
    final hoveredPhaseLabel = hoveredPhase != null
        ? (s.lapPhaseLabel(hoveredPhase) ?? s.phaseChipUnstructured)
        : s.phaseChipUnstructured;
    final analyzedCoordStr = widget.controller.useDistanceXAxis
        ? '${(hoveredSample.filteredDistanceM / 1000.0).toStringAsFixed(2)} km'
        : '${(hoveredSample.filteredElapsedSec / 60.0).toStringAsFixed(1)} min';
    final bool hasRawOffset =
        (hoveredSample.rawDistanceM - hoveredSample.filteredDistanceM).abs() >
            5.0;
    final String dualCursorStr = hasRawOffset
        ? 'Lap ${hoveredSample.lapIndex} ($hoveredPhaseLabel) • $analyzedCoordStr (${s.chartCrosshairRawCoord((hoveredSample.rawDistanceM / 1000.0).toStringAsFixed(2))})'
        : 'Lap ${hoveredSample.lapIndex} ($hoveredPhaseLabel) • $analyzedCoordStr';

    const guideBuilder = ChartReadingGuideBuilder();
    final guide = guideBuilder.buildGuide(
      chartId: 'chart1_explorer',
      profile: widget.controller.activeProfile,
      runType: widget.controller.activeRunType,
      locale: widget.controller.locale,
      isHillyCourse: act.isHillyCourse,
    );

    final effectiveTrack = _isTrackAvailable(_selectedTrack, act)
        ? _selectedTrack
        : ExplorerTrackType.paceGap;
    final hasPower =
        act.detectedHardware.streams.hasPower || act.avgPowerWatts != null;
    final (primName, rawSecName) = _trackNames(effectiveTrack);
    final secName =
        (effectiveTrack == ExplorerTrackType.heartRate && !hasPower)
            ? ''
            : rawSecName;
    final primColor = _colorForTrack(effectiveTrack);
    final secColor = _colorForSecondary(effectiveTrack);

    return SectionCard(
      title: s.chart1Title,
      subtitle: s.chart1Subtitle,
      tierBadge: 'TIER 2 • CHART 1',
      readingGuide: guide,
      locale: widget.controller.locale,
      trailing: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Track selector dropdown
          SizedBox(
            width: isMobile ? 195 : 235,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: LabTheme.cardSurfaceLight,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: LabTheme.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<ExplorerTrackType>(
                  value: effectiveTrack,
                  isDense: true,
                  isExpanded: true,
                  dropdownColor: LabTheme.cardSurfaceLight,
                  selectedItemBuilder: (context) {
                    return ExplorerTrackType.values.map((t) {
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          t.localizedLabel(isIt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: LabTheme.textPrimary,
                          ),
                        ),
                      );
                    }).toList();
                  },
                  items: ExplorerTrackType.values.map((t) {
                    final avail = _isTrackAvailable(t, act);
                    return DropdownMenuItem(
                      value: t,
                      enabled: avail,
                      child: Text(
                        avail
                            ? t.localizedLabel(isIt)
                            : '${t.localizedLabel(isIt)} (${isIt ? 'N/D' : 'N/A'})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: avail
                              ? LabTheme.textPrimary
                              : LabTheme.textMuted,
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null && _isTrackAvailable(val, act)) {
                      setState(() => _selectedTrack = val);
                    }
                  },
                ),
              ),
            ),
          ),
          // X-Axis Toggle
          OutlinedButton(
            onPressed: () => widget.controller
                .toggleXAxis(!widget.controller.useDistanceXAxis),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              side: const BorderSide(color: LabTheme.border),
            ),
            child: Text(
              widget.controller.useDistanceXAxis
                  ? 'X: ${s.distanceAxis}'
                  : 'X: ${s.timeAxis}',
              style: const TextStyle(
                fontSize: 11,
                color: LabTheme.textSecondary,
              ),
            ),
          ),
          // Smoothing Toggle
          OutlinedButton(
            onPressed: () => widget.controller
                .toggleSmoothing(!widget.controller.useSmoothedStream),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              side: BorderSide(
                color: widget.controller.useSmoothedStream
                    ? LabTheme.primaryCyan
                    : LabTheme.border,
              ),
            ),
            child: Text(
              widget.controller.useSmoothedStream
                  ? '${s.smoothedStream} (15s)'
                  : s.rawStream,
              style: TextStyle(
                fontSize: 11,
                color: widget.controller.useSmoothedStream
                    ? LabTheme.primaryCyan
                    : LabTheme.textSecondary,
                fontWeight: widget.controller.useSmoothedStream
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
          ),
          ChartZoomToolbar(
            keyPrefix: 'chart1',
            zoom: _viewport.zoom,
            locale: widget.controller.locale,
            compact: isMobile,
            onZoomIn: () => setState(() => _viewport = _viewport.zoomIn()),
            onZoomOut: () => setState(() => _viewport = _viewport.zoomOut()),
            onReset: () => setState(() => _viewport = _viewport.reset()),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Synchronized Live Crosshair Readout Header (Dual Analyzed + Raw)
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 10 : 14,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: LabTheme.cardSurfaceLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: LabTheme.border),
            ),
            child: Wrap(
              spacing: isMobile ? 12 : 16,
              runSpacing: 4,
              children: [
                _readoutItem(
                  'X Cursor',
                  dualCursorStr,
                  valueKey: const ValueKey('chart1_crosshair_coord'),
                ),
                _readoutItem(
                  'Pace',
                  _formatPace(widget.controller.useSmoothedStream
                      ? (hoveredSample.smoothedPaceSecPerKm ??
                          hoveredSample.paceSecPerKm)
                      : hoveredSample.paceSecPerKm),
                ),
                _readoutItem(
                  'GAP',
                  _formatPace(hoveredSample.gapPaceSecPerKm ?? 0.0),
                ),
                _readoutItem(
                  'HR',
                  hoveredSample.heartRateBpm != null
                      ? '${hoveredSample.heartRateBpm!.toStringAsFixed(0)} bpm'
                      : '-',
                ),
                _readoutItem(
                  'Power',
                  hoveredSample.powerWatts != null
                      ? '${hoveredSample.powerWatts!.toStringAsFixed(0)} W'
                      : '-',
                ),
                _readoutItem(
                  'Cadence',
                  hoveredSample.cadenceSpm != null
                      ? '${hoveredSample.cadenceSpm!.toStringAsFixed(0)} spm'
                      : '-',
                ),
                _readoutItem(
                  'GCT',
                  hoveredSample.stanceTimeMs != null
                      ? '${hoveredSample.stanceTimeMs!.toStringAsFixed(0)} ms'
                      : '-',
                ),
                _readoutItem(
                  'k_leg',
                  hoveredSample.legStiffnessKNm != null
                      ? '${hoveredSample.legStiffnessKNm!.toStringAsFixed(2)} kN/m'
                      : '-',
                ),
                _readoutItem(
                  'L/R Bal',
                  hoveredSample.stanceTimeBalancePercent != null
                      ? '${hoveredSample.stanceTimeBalancePercent!.toStringAsFixed(1)}% L'
                      : '-',
                ),
                _readoutItem(
                  'Elev',
                  '${hoveredSample.altitudeM.toStringAsFixed(1)} m (${hoveredSample.gradePercent.toStringAsFixed(1)}%)',
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Externalized Series Legend (§9.1.1)
          Wrap(
            key: const ValueKey('chart1_external_legend'),
            spacing: 14,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _legendSwatch(
                color: primColor,
                label: primName,
                dashed: false,
              ),
              if (secName.isNotEmpty)
                _legendSwatch(
                  color: secColor,
                  label: secName,
                  dashed: true,
                ),
              if (useTouch)
                Text(
                  s.mobileExplorerTouchHint,
                  key: const ValueKey('chart1_touch_hint'),
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 10,
                    fontStyle: FontStyle.italic,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Chart Canvas (Option A Concatenated Analyzed Axis + Hard Breaks + ║ Dividers)
          SizedBox(
            height: chartHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final isCompactWidth = width < 600.0;
                final gestures = <Type, GestureRecognizerFactory>{
                  ChartSinglePointerHorizontalDragGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                          ChartSinglePointerHorizontalDragGestureRecognizer>(
                    () => ChartSinglePointerHorizontalDragGestureRecognizer(
                      debugOwner: this,
                    ),
                    (ChartSinglePointerHorizontalDragGestureRecognizer inst) {
                      inst.onStart = (d) {
                        if (_viewport.isZoomed) {
                          _panStartViewport = _viewport;
                          _panStartFocalDx = d.localPosition.dx;
                        } else {
                          _updateScrubFromLocalDx(
                            d.localPosition.dx,
                            width,
                            active.length,
                          );
                        }
                      };
                      inst.onUpdate = (d) {
                        if (_viewport.isZoomed &&
                            _panStartViewport != null &&
                            _panStartFocalDx != null &&
                            width > 0.0) {
                          final deltaFrac =
                              (d.localPosition.dx - _panStartFocalDx!) / width;
                          final next = _panStartViewport!
                              .panByNormalizedDelta(deltaFrac);
                          if (next != _viewport) {
                            setState(() => _viewport = next);
                          }
                        } else {
                          _updateScrubFromLocalDx(
                            d.localPosition.dx,
                            width,
                            active.length,
                          );
                        }
                      };
                      inst.onEnd = (_) => _clearGestureModes();
                      inst.onCancel = _clearGestureModes;
                    },
                  ),
                  ChartPinchScaleGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                          ChartPinchScaleGestureRecognizer>(
                    () => ChartPinchScaleGestureRecognizer(debugOwner: this),
                    (ChartPinchScaleGestureRecognizer inst) {
                      inst.onStart = (d) => _handlePinchStart(d, width);
                      inst.onUpdate = (d) => _handlePinchUpdate(d, width);
                      inst.onEnd = (_) => _clearGestureModes();
                    },
                  ),
                  TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                      TapGestureRecognizer>(
                    () => TapGestureRecognizer(debugOwner: this),
                    (TapGestureRecognizer inst) {
                      inst.onTapDown = (d) => _updateScrubFromLocalDx(
                            d.localPosition.dx,
                            width,
                            active.length,
                          );
                    },
                  ),
                };

                return Listener(
                  onPointerSignal: (e) {
                    handleChartZoomPointerSignal(
                      event: e,
                      currentZoom: _viewport.zoom,
                      plotBounds: Rect.fromLTWH(0.0, 0.0, width, chartHeight),
                      onZoom: (nextZoom, anchorX, _) {
                        if (!mounted) return;
                        setState(() {
                          _viewport = _viewport.zoomAtAnchor(
                            nextZoom: nextZoom,
                            anchorFraction: anchorX,
                          );
                        });
                      },
                    );
                  },
                  child: MouseRegion(
                    cursor: _viewport.isZoomed
                        ? SystemMouseCursors.grab
                        : MouseCursor.defer,
                    onHover: (e) => _updateScrubFromLocalDx(
                      e.localPosition.dx,
                      width,
                      active.length,
                    ),
                    onExit: (_) {
                      if (!useTouch) {
                        widget.controller.setHoveredIndex(null);
                      }
                    },
                    child: RawGestureDetector(
                      key: const ValueKey('chart1_touch_scrub_area'),
                      behavior: HitTestBehavior.opaque,
                      gestures: gestures,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: Size(width, chartHeight),
                          painter: _ExplorerChartPainter(
                            activeSamples: active,
                            includedLaps: act.includedLapSummaries,
                            useDistance: widget.controller.useDistanceXAxis,
                            useSmoothed: widget.controller.useSmoothedStream,
                            trackType: _selectedTrack,
                            hoveredIdx: hoveredIdx,
                            isCompactWidth: isCompactWidth,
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
            indicatorKey: const ValueKey('chart1_viewport_indicator'),
            isZoomed: _viewport.isZoomed,
            startFraction: _viewport.clampedViewStart,
            widthFraction: _viewport.visibleSpan,
          ),
        ],
      ),
    );
  }

  Widget _legendSwatch({
    required Color color,
    required String label,
    required bool dashed,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!dashed)
          Container(width: 16, height: 2.5, color: color)
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 5, height: 2, color: color),
              const SizedBox(width: 2),
              Container(width: 5, height: 2, color: color),
              const SizedBox(width: 2),
              Container(width: 4, height: 2, color: color),
            ],
          ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _readoutItem(String label, String value, {Key? valueKey}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: const TextStyle(color: LabTheme.textMuted, fontSize: 11),
        ),
        Flexible(
          child: Text(
            value,
            key: valueKey,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: LabTheme.primaryCyan,
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  static String _formatPace(double secPerKm) {
    if (secPerKm <= 0.0 || secPerKm.isNaN || secPerKm.isInfinite) return '-';
    return '${_formatExplorerPace(secPerKm)}/km';
  }

  static (String, String) _trackNames(ExplorerTrackType t) {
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

  static Color _colorForTrack(ExplorerTrackType t) {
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

  static Color _colorForSecondary(ExplorerTrackType t) {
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
}

class _ExplorerChartPainter extends CustomPainter {
  final List<SamplePoint> activeSamples;
  final List<SplitSummary> includedLaps;
  final bool useDistance;
  final bool useSmoothed;
  final ExplorerTrackType trackType;
  final int? hoveredIdx;
  final bool isCompactWidth;
  final ChartZoomViewport1D viewport;

  _ExplorerChartPainter({
    required this.activeSamples,
    required this.includedLaps,
    required this.useDistance,
    required this.useSmoothed,
    required this.trackType,
    this.hoveredIdx,
    required this.isCompactWidth,
    this.viewport = ChartZoomViewport1D.identity,
  });

  double _xForIndex(int idx, int n, double w) {
    final globalFrac = n > 1 ? idx / (n - 1) : 0.0;
    return viewport.toViewportFraction(globalFrac) * w;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (activeSamples.isEmpty) return;

    final w = size.width;
    final h = size.height;
    final n = activeSamples.length;

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, h));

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

    // 1. Shaded Elevation Backdrop with Hard Segment Breaks (Global Y-Axis)
    final minAlt = activeSamples.map((s) => s.altitudeM).reduce(math.min);
    final maxAlt = activeSamples.map((s) => s.altitudeM).reduce(math.max);
    final altRange = math.max(10.0, maxAlt - minAlt);

    final bool hasMultipleSegments =
        activeSamples.any((s) => s.segmentId != activeSamples.first.segmentId);

    if (!hasMultipleSegments) {
      final elevPath = Path();
      final xFirst = _xForIndex(0, n, w);
      final xLast = _xForIndex(n - 1, n, w);
      elevPath.moveTo(xFirst, h);
      for (int i = 0; i < n; i++) {
        final x = _xForIndex(i, n, w);
        final normAlt = (activeSamples[i].altitudeM - minAlt) / altRange;
        final y = h - (normAlt * (h * 0.28));
        elevPath.lineTo(x, y);
      }
      elevPath.lineTo(xLast, h);
      elevPath.close();

      canvas.drawPath(
        elevPath,
        Paint()
          ..color = LabTheme.primaryCyan.withOpacity(0.08)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        elevPath,
        Paint()
          ..color = LabTheme.primaryCyan.withOpacity(0.25)
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke,
      );
    } else {
      final elevFillPath = Path();
      final elevStrokePath = Path();
      int blockStart = 0;
      while (blockStart < n) {
        final segId = activeSamples[blockStart].segmentId;
        int blockEnd = blockStart;
        while (blockEnd + 1 < n && activeSamples[blockEnd + 1].segmentId == segId) {
          blockEnd++;
        }
        final startX = _xForIndex(blockStart, n, w);
        final endX = _xForIndex(blockEnd, n, w);
        elevFillPath.moveTo(startX, h);
        for (int i = blockStart; i <= blockEnd; i++) {
          final x = _xForIndex(i, n, w);
          final normAlt = (activeSamples[i].altitudeM - minAlt) / altRange;
          final y = h - (normAlt * (h * 0.28));
          elevFillPath.lineTo(x, y);
          if (i == blockStart) {
            elevStrokePath.moveTo(x, y);
          } else {
            elevStrokePath.lineTo(x, y);
          }
        }
        elevFillPath.lineTo(endX, h);
        elevFillPath.close();
        blockStart = blockEnd + 1;
      }

      canvas.drawPath(
        elevFillPath,
        Paint()
          ..color = LabTheme.primaryCyan.withOpacity(0.08)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        elevStrokePath,
        Paint()
          ..color = LabTheme.primaryCyan.withOpacity(0.25)
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke,
      );
    }

    // 1b. Lap Dividers (Single Faint Dashed vs ║ Double-Line Discontinuity)
    _drawLapBoundaryDividers(canvas, size);

    // 2. Primary Metric Stream (Global Y-Axis over all activeSamples)
    final values = _extractValues(trackType, useSmoothed);
    final validVals = values.whereType<double>().toList();
    if (validVals.isEmpty) {
      canvas.restore();
      return;
    }

    final bounds = computeExplorerPrimaryAxisBounds(trackType, validVals);
    final minVal = bounds.min;
    final maxVal = bounds.max;
    final range = bounds.range;

    // 2b. Secondary Metric Stream (with hard moveTo breaks on segmentId changes)
    double? minSecVal;
    double? maxSecVal;
    if (trackType == ExplorerTrackType.gctBalance) {
      final y50 = h * 0.12 + (1.0 - ((50.0 - minVal) / range)) * (h * 0.72);
      final refPaint = Paint()
        ..color = LabTheme.textMuted.withOpacity(0.75)
        ..strokeWidth = 1.2;
      const double dash = 5.0;
      const double gap = 4.0;
      double dx = 0.0;
      while (dx < w) {
        canvas.drawLine(
          Offset(dx, y50),
          Offset(math.min(w, dx + dash), y50),
          refPaint,
        );
        dx += dash + gap;
      }

      final tp50 = TextPainter(
        text: const TextSpan(
          text: '50.0%',
          style: TextStyle(
            color: LabTheme.textSecondary,
            fontSize: 9.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'Roboto',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final labelY = (y50 - tp50.height - 2.0 >= 4.0)
          ? y50 - tp50.height - 2.0
          : y50 + 3.0;
      tp50.paint(canvas, Offset(w - tp50.width - 8.0, labelY));
    } else {
      final secValues = _extractSecondaryValues(trackType, useSmoothed);
      final validSecVals = secValues.whereType<double>().toList();
      if (validSecVals.isNotEmpty) {
        final sMin = validSecVals.reduce(math.min);
        final sMax = validSecVals.reduce(math.max);
        final secRange = math.max(0.001, sMax - sMin);
        minSecVal = sMin;
        maxSecVal = sMax;

        final secPath = Path();
        bool secStarted = false;
        int? prevSeg;
        for (int i = 0; i < n; i++) {
          final val = secValues[i];
          final segId = activeSamples[i].segmentId;
          if (val == null) continue;
          final x = _xForIndex(i, n, w);
          final double normY = (trackType == ExplorerTrackType.paceGap)
              ? 1.0 - ((val - sMin) / secRange)
              : (val - sMin) / secRange;
          final y = h * 0.12 + (1.0 - normY) * (h * 0.72);
          if (!secStarted || segId != prevSeg) {
            secPath.moveTo(x, y);
            secStarted = true;
          } else {
            secPath.lineTo(x, y);
          }
          prevSeg = segId;
        }
        canvas.drawPath(
          secPath,
          Paint()
            ..color = _SynchronizedExplorerChartState._colorForSecondary(trackType)
            ..strokeWidth = 1.5
            ..style = PaintingStyle.stroke,
        );
      }
    }

    // Primary trace with hard moveTo breaks on segmentId changes
    final tracePath = Path();
    bool started = false;
    int? prevPrimSeg;
    for (int i = 0; i < n; i++) {
      final val = values[i];
      final segId = activeSamples[i].segmentId;
      if (val == null) continue;

      final x = _xForIndex(i, n, w);
      final double normY = (trackType == ExplorerTrackType.paceGap)
          ? 1.0 - ((val - minVal) / range)
          : (val - minVal) / range;
      final y = h * 0.12 + (1.0 - normY) * (h * 0.72);

      if (!started || segId != prevPrimSeg) {
        tracePath.moveTo(x, y);
        started = true;
      } else {
        tracePath.lineTo(x, y);
      }
      prevPrimSeg = segId;
    }

    canvas.drawPath(
      tracePath,
      Paint()
        ..color = _SynchronizedExplorerChartState._colorForTrack(trackType)
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // 4. Crosshair Line & Point Marker
    if (hoveredIdx != null && hoveredIdx! >= 0 && hoveredIdx! < n) {
      final hx = _xForIndex(hoveredIdx!, n, w);
      if (hx >= -1.0 && hx <= w + 1.0) {
        canvas.drawLine(
          Offset(hx, 0),
          Offset(hx, h),
          Paint()
            ..color = LabTheme.textPrimary.withOpacity(0.8)
            ..strokeWidth = 1.2
            ..style = PaintingStyle.stroke,
        );

        final val = values[hoveredIdx!];
        if (val != null) {
          final double normY = (trackType == ExplorerTrackType.paceGap)
              ? 1.0 - ((val - minVal) / range)
              : (val - minVal) / range;
          final hy = h * 0.12 + (1.0 - normY) * (h * 0.72);
          canvas.drawCircle(
            Offset(hx, hy),
            4.5,
            Paint()
              ..color =
                  _SynchronizedExplorerChartState._colorForTrack(trackType),
          );
          canvas.drawCircle(
            Offset(hx, hy),
            4.5,
            Paint()
              ..color = Colors.white
              ..strokeWidth = 1.5
              ..style = PaintingStyle.stroke,
          );
        }
      }
    }

    canvas.restore();

    // 3. Y-Axis Min/Max Labels anchored on screen edges outside clip
    _drawAxisLabels(
      canvas: canvas,
      size: size,
      trackType: trackType,
      minPrimary: minVal,
      maxPrimary: maxVal,
      minSec: minSecVal,
      maxSec: maxSecVal,
    );
  }

  void _drawAxisLabels({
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

    final primColor = _SynchronizedExplorerChartState._colorForTrack(trackType);
    final secColor =
        _SynchronizedExplorerChartState._colorForSecondary(trackType);

    final (topPrimStr, botPrimStr) = formatExplorerPrimaryAxisLabels(
      trackType,
      minPrimary,
      maxPrimary,
    );

    final tpTop = TextPainter(
      text:
          TextSpan(text: topPrimStr, style: labelStyle.copyWith(color: primColor)),
      textDirection: TextDirection.ltr,
    )..layout();
    tpTop.paint(canvas, const Offset(8, 6));

    final tpBot = TextPainter(
      text:
          TextSpan(text: botPrimStr, style: labelStyle.copyWith(color: primColor)),
      textDirection: TextDirection.ltr,
    )..layout();
    tpBot.paint(canvas, Offset(8, size.height - 18));

    if (minSec != null && maxSec != null) {
      final topSecStr = (trackType == ExplorerTrackType.paceGap)
          ? _formatExplorerPace(minSec)
          : maxSec.toStringAsFixed(1);
      final botSecStr = (trackType == ExplorerTrackType.paceGap)
          ? _formatExplorerPace(maxSec)
          : minSec.toStringAsFixed(1);

      final tpSecTop = TextPainter(
        text: TextSpan(
          text: topSecStr,
          style: labelStyle.copyWith(color: secColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tpSecTop.paint(canvas, Offset(size.width - tpSecTop.width - 8, 6));

      final tpSecBot = TextPainter(
        text: TextSpan(
          text: botSecStr,
          style: labelStyle.copyWith(color: secColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tpSecBot.paint(
        canvas,
        Offset(size.width - tpSecBot.width - 8, size.height - 18),
      );
    }
  }

  void _drawLapBoundaryDividers(Canvas canvas, Size size) {
    final n = activeSamples.length;
    if (n <= 1 || includedLaps.length < 2) return;

    final w = size.width;
    final h = size.height;
    final dashPaint = Paint()
      ..color = LabTheme.textSecondary.withOpacity(0.20)
      ..strokeWidth = 1.0;

    const tagStyle = TextStyle(
      color: LabTheme.textSecondary,
      fontSize: 9.0,
      fontWeight: FontWeight.w700,
      fontFamily: 'Roboto',
    );

    final dividerXs = <double>[];
    for (int j = 0; j < includedLaps.length - 1; j++) {
      final curLap = includedLaps[j];
      final nextLap = includedLaps[j + 1];
      final curIdx = curLap.originalLapIndex ?? curLap.splitIndex;
      final nextIdx = nextLap.originalLapIndex ?? nextLap.splitIndex;

      final idx = _firstSampleIndexForLap(nextIdx);
      final bool isDiscontinuity = nextIdx > curIdx + 1 ||
          nextLap.segmentId != curLap.segmentId ||
          (idx > 0 && activeSamples[idx].segmentId != activeSamples[idx - 1].segmentId);

      final double rawFrac = isDiscontinuity && idx > 0
          ? ((idx - 0.5) / (n - 1))
          : (idx / (n - 1));
      final double x = viewport.toViewportFraction(rawFrac) * w;
      dividerXs.add(x);

      if (x < -4.0 || x > w + 4.0) continue;

      if (isDiscontinuity) {
        paintDiscontinuityDivider(
          canvas,
          x: x,
          topY: 16.0,
          bottomY: h,
        );
      } else {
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
    }

    // Top tags (`L2`, `L4`, `L6`, `L8`, ...) with §9.1.1 clearance guard
    final double minTagClearance = isCompactWidth ? 36.0 : 28.0;
    const double tagY = 22.0;
    double lastTagX = -1000.0;
    final firstLapNum =
        includedLaps.first.originalLapIndex ?? includedLaps.first.splitIndex;
    final firstSpanStartX = viewport.toViewportFraction(0.0) * w;
    final firstLabelX =
        math.max(44.0, (firstSpanStartX + dividerXs.first) * 0.5 - 8.0);
    if (dividerXs.first > 44.0 &&
        firstLabelX + 20.0 < dividerXs.first - 6.0 &&
        firstLabelX + 24.0 <= w - 44.0) {
      final tp0 = TextPainter(
        text: TextSpan(text: 'L$firstLapNum', style: tagStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp0.paint(canvas, Offset(firstLabelX, tagY));
      lastTagX = firstLabelX;
    }

    for (int j = 0; j < dividerXs.length; j++) {
      final x = dividerXs[j];
      if ((x - lastTagX) < minTagClearance) continue;
      final nextLap = includedLaps[j + 1];
      final lapNum = nextLap.originalLapIndex ?? nextLap.splitIndex;
      final tp = TextPainter(
        text: TextSpan(text: 'L$lapNum', style: tagStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final drawX = x + 4.0;
      if (drawX >= 44.0 && drawX + tp.width <= w - 44.0) {
        tp.paint(canvas, Offset(drawX, tagY));
        lastTagX = x;
      }
    }
  }

  int _firstSampleIndexForLap(int targetLapIndex) {
    int lo = 0;
    int hi = activeSamples.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (activeSamples[mid].lapIndex < targetLapIndex) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  List<double?> _extractValues(ExplorerTrackType t, bool smooth) {
    return activeSamples.map((s) {
      switch (t) {
        case ExplorerTrackType.paceGap:
          return smooth
              ? (s.smoothedPaceSecPerKm ?? s.paceSecPerKm)
              : s.paceSecPerKm;
        case ExplorerTrackType.heartRate:
          return smooth
              ? (s.smoothedHeartRateBpm ?? s.heartRateBpm)
              : s.heartRateBpm;
        case ExplorerTrackType.powerRe:
          return smooth ? (s.smoothedPowerWatts ?? s.powerWatts) : s.powerWatts;
        case ExplorerTrackType.cadenceStep:
          return smooth ? (s.smoothedCadenceSpm ?? s.cadenceSpm) : s.cadenceSpm;
        case ExplorerTrackType.gctFlight:
          return smooth
              ? (s.smoothedStanceTimeMs ?? s.stanceTimeMs)
              : s.stanceTimeMs;
        case ExplorerTrackType.stiffnessVo:
          return smooth
              ? (s.smoothedLegStiffnessKNm ?? s.legStiffnessKNm)
              : s.legStiffnessKNm;
        case ExplorerTrackType.gctBalance:
          return s.stanceTimeBalancePercent;
      }
    }).toList();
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
          return (s.verticalOscillationMm != null)
              ? s.verticalOscillationMm! / 10.0
              : null;
        case ExplorerTrackType.gctBalance:
          return 50.0;
      }
    }).toList();
  }

  @override
  bool shouldRepaint(covariant _ExplorerChartPainter oldDelegate) {
    return oldDelegate.hoveredIdx != hoveredIdx ||
        oldDelegate.trackType != trackType ||
        oldDelegate.useSmoothed != useSmoothed ||
        oldDelegate.useDistance != useDistance ||
        oldDelegate.activeSamples != activeSamples ||
        oldDelegate.includedLaps != includedLaps ||
        oldDelegate.isCompactWidth != isCompactWidth ||
        oldDelegate.viewport != viewport;
  }
}
