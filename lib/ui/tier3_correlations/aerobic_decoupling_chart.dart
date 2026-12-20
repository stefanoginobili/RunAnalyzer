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
import '../common/discontinuity_painter.dart';
import '../common/responsive.dart';
import '../common/section_card.dart';
import '../theme/lab_theme.dart';

class AerobicDecouplingChart extends StatefulWidget {
  final AnalyzedActivity activity;
  final AppLocale locale;

  const AerobicDecouplingChart({
    super.key,
    required this.activity,
    this.locale = AppLocale.en,
  });

  @override
  State<AerobicDecouplingChart> createState() => _AerobicDecouplingChartState();
}

class _AerobicDecouplingChartState extends State<AerobicDecouplingChart> {
  static const double _kPadX = 20.0;

  int? _hoveredIndex;
  ChartZoomViewport1D _viewport = ChartZoomViewport1D.identity;
  ChartZoomViewport1D? _panStartViewport;
  double? _panStartFocalDx;
  double? _pinchBaseZoom;
  double? _pinchAnchorGlobalNorm;

  @override
  void didUpdateWidget(covariant AerobicDecouplingChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activity != oldWidget.activity) {
      _hoveredIndex = null;
      _viewport = ChartZoomViewport1D.identity;
      _clearGestureModes();
    }
  }

  void _clearGestureModes() {
    _panStartViewport = null;
    _panStartFocalDx = null;
    _pinchBaseZoom = null;
    _pinchAnchorGlobalNorm = null;
  }

  void _handlePinchStart(ScaleStartDetails details, double plotW) {
    _clearGestureModes();
    _pinchBaseZoom = _viewport.zoom;
    final localFrac = plotW > 0.0
        ? ((details.localFocalPoint.dx - _kPadX) / plotW).clamp(0.0, 1.0)
        : 0.5;
    _pinchAnchorGlobalNorm = _viewport.fromViewportFraction(localFrac);
  }

  void _handlePinchUpdate(ScaleUpdateDetails details, double plotW) {
    if (plotW <= 0.0) return;
    _pinchBaseZoom ??= _viewport.zoom;
    final focalFrac =
        ((details.localFocalPoint.dx - _kPadX) / plotW).clamp(0.0, 1.0);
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

  void _updateHoverFromDx(double dx, double width, int count) {
    if (count < 2 || width <= 0.0) return;
    final plotW = math.max(1.0, width - (2.0 * _kPadX));
    final viewportFrac = ((dx - _kPadX) / plotW).clamp(0.0, 1.0);
    final globalFrac = _viewport.fromViewportFraction(viewportFrac);
    final idx = (globalFrac * (count - 1)).round().clamp(0, count - 1);
    if (_hoveredIndex != idx) {
      setState(() => _hoveredIndex = idx);
    }
  }

  List<ChartReadoutToken> _buildReadoutTokens(
    List<SamplePoint> steady,
    bool isIt,
  ) {
    if (_hoveredIndex == null ||
        _hoveredIndex! < 0 ||
        _hoveredIndex! >= steady.length) {
      return const [];
    }
    final idx = _hoveredIndex!;
    final sample = steady[idx];
    final isH1 = idx < (steady.length / 2.0);
    final efVal = sample.smoothedEfGap ?? sample.efficiencyFactorGap;
    final distKm = '${(sample.filteredDistanceM / 1000.0).toStringAsFixed(2)} km';

    return [
      ChartReadoutToken(
        label: 'Lap',
        value: 'L${sample.lapIndex} • $distKm',
        color: LabTheme.textPrimary,
        valueKey: const ValueKey('chart5_readout_primary'),
      ),
      ChartReadoutToken(
        label: isIt ? 'Metà' : 'Half',
        value: isH1 ? 'H1' : 'H2',
        color: isH1 ? LabTheme.optimalGreen : LabTheme.actionRed,
      ),
      ChartReadoutToken(
        label: 'EF_GAP',
        value: efVal != null ? '${efVal.toStringAsFixed(2)} m/beat' : '-',
        color: LabTheme.primaryCyan,
      ),
      ChartReadoutToken(
        label: 'GAP',
        value: formatChartPace(sample.gapPaceSecPerKm ?? sample.paceSecPerKm),
        color: LabTheme.monitorAmber,
      ),
      ChartReadoutToken(
        label: isIt ? 'FC' : 'HR',
        value: sample.heartRateBpm != null
            ? '${sample.heartRateBpm!.toStringAsFixed(0)} bpm'
            : '-',
        color: LabTheme.actionRed,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    final locale = widget.locale;
    final s = AppStrings.of(locale);
    final isIt = s.isIt;
    final isMobile = Responsive.isMobile(context);
    final useTouch = Responsive.useTouchSheets(context);
    final steady = activity.decouplingSteadySamples;
    final hasInsufficient = activity.hasInsufficientDecouplingData;
    final paHr = activity.aerobicDecouplingPaHrPercent ?? 0.0;
    final ef1 = activity.efGapHalf1 ?? 0.0;
    final ef2 = activity.efGapHalf2 ?? 0.0;
    final guide = const ChartReadingGuideBuilder().buildGuide(
      chartId: 'chart5_decoupling',
      profile: activity.profile,
      runType: activity.sessionRunType,
      locale: locale,
      isHillyCourse: activity.isHillyCourse,
      runTypeMode: activity.runTypeMode,
      distinctActiveRunTypes: activity.distinctActiveLapRunTypes,
    );

    final bool showGateWarmupExcluded =
        activity.hasExcludedLeadingWarmup && activity.effectiveWarmupGateSec <= 1.0;
    final bool showGateScaled = !showGateWarmupExcluded &&
        (activity.preExcludedActiveSec > 0.0 ||
            activity.effectiveWarmupGateSec <= 1.0);
    final bool showQualifiers = showGateWarmupExcluded ||
        showGateScaled ||
        activity.isWorkBoutDecoupling ||
        (!hasInsufficient && activity.isShortDecouplingWindow);

    final readoutTokens = _buildReadoutTokens(steady, isIt);

    return SectionCard(
      title: s.chart5Title,
      subtitle: s.chart5Subtitle,
      tierBadge: 'TIER 3 • CHART 5',
      readingGuide: guide,
      locale: locale,
      trailing: hasInsufficient
          ? Text(
              'Pa:Hr — ${s.decouplingInsufficientDataBadge}',
              style: const TextStyle(
                color: LabTheme.monitorAmber,
                fontWeight: FontWeight.bold,
                fontSize: 11.5,
              ),
            )
          : Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Pa:Hr ${isIt ? 'Disaccoppiamento' : 'Decoupling'}: ${paHr.toStringAsFixed(1)}%',
                  style: TextStyle(
                    color: paHr < 3.5
                        ? LabTheme.optimalGreen
                        : (paHr <= 5.5
                            ? LabTheme.monitorAmber
                            : LabTheme.actionRed),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                Text(
                  '(${ef1.toStringAsFixed(2)} -> ${ef2.toStringAsFixed(2)} m/beat)',
                  style: const TextStyle(color: LabTheme.textMuted, fontSize: 11),
                ),
              ],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showQualifiers) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (showGateWarmupExcluded)
                  _qualifierBadge(
                    key: const ValueKey('chart5_warmup_gate_excluded_badge'),
                    label: s.gateWarmupExcludedBadge,
                    color: LabTheme.primaryCyan,
                    icon: Icons.verified,
                  ),
                if (showGateScaled)
                  _qualifierBadge(
                    label: s.trimGateScaledBadge(
                      (activity.effectiveWarmupGateSec / 60.0)
                          .toStringAsFixed(1),
                    ),
                    color: LabTheme.primaryCyan,
                    icon: Icons.tune,
                  ),
                if (activity.isWorkBoutDecoupling)
                  _qualifierBadge(
                    key: const ValueKey('chart5_work_bout_badge'),
                    label: s.trimWorkBoutDecouplingBadge,
                    color: LabTheme.optimalGreen,
                    icon: Icons.bolt,
                  ),
                if (!hasInsufficient && activity.isShortDecouplingWindow)
                  _qualifierBadge(
                    key: const ValueKey('chart5_short_window_badge'),
                    label: s.trimShortWindowBadge,
                    color: LabTheme.monitorAmber,
                    icon: Icons.schedule,
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (hasInsufficient)
            Container(
              key: const ValueKey('chart5_insufficient_data_notice'),
              height: 140,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: LabTheme.cardSurfaceLight.withOpacity(0.55),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: LabTheme.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 18,
                    color: LabTheme.monitorAmber,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      s.decouplingInsufficientDataBadge,
                      style: const TextStyle(
                        color: LabTheme.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            ChartHoverReadoutBar(
              barKey: const ValueKey('chart5_hover_readout'),
              idleHint: s.tier3InspectHint,
              tokens: readoutTokens,
              isCompact: isMobile,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 220,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final plotW = math.max(1.0, width - (2.0 * _kPadX));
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
                            _updateHoverFromDx(
                              d.localPosition.dx,
                              width,
                              steady.length,
                            );
                          }
                        };
                        inst.onUpdate = (d) {
                          if (_viewport.isZoomed &&
                              _panStartViewport != null &&
                              _panStartFocalDx != null &&
                              plotW > 0.0) {
                            final deltaFrac =
                                (d.localPosition.dx - _panStartFocalDx!) /
                                    plotW;
                            final next = _panStartViewport!
                                .panByNormalizedDelta(deltaFrac);
                            if (next != _viewport) {
                              setState(() => _viewport = next);
                            }
                          } else {
                            _updateHoverFromDx(
                              d.localPosition.dx,
                              width,
                              steady.length,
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
                        inst.onStart = (d) => _handlePinchStart(d, plotW);
                        inst.onUpdate = (d) => _handlePinchUpdate(d, plotW);
                        inst.onEnd = (_) => _clearGestureModes();
                      },
                    ),
                    TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                        TapGestureRecognizer>(
                      () => TapGestureRecognizer(debugOwner: this),
                      (TapGestureRecognizer inst) {
                        inst.onTapDown = (d) => _updateHoverFromDx(
                              d.localPosition.dx,
                              width,
                              steady.length,
                            );
                      },
                    ),
                  };

                  return Listener(
                    onPointerSignal: (e) {
                      handleChartZoomPointerSignal(
                        event: e,
                        currentZoom: _viewport.zoom,
                        plotBounds: Rect.fromLTWH(_kPadX, 0.0, plotW, 220.0),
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
                      onHover: (e) => _updateHoverFromDx(
                        e.localPosition.dx,
                        width,
                        steady.length,
                      ),
                      onExit: (_) {
                        if (!useTouch && _hoveredIndex != null) {
                          setState(() => _hoveredIndex = null);
                        }
                      },
                      child: RawGestureDetector(
                        key: const ValueKey('chart5_touch_scrub_area'),
                        behavior: HitTestBehavior.opaque,
                        gestures: gestures,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: Size(width, 220),
                            painter: _DecouplingPainter(
                              steadySamples: steady,
                              ef1: ef1,
                              ef2: ef2,
                              hoveredIndex: _hoveredIndex,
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
              indicatorKey: const ValueKey('chart5_viewport_indicator'),
              isZoomed: _viewport.isZoomed,
              startFraction: _viewport.clampedViewStart,
              widthFraction: _viewport.visibleSpan,
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: ChartZoomToolbar(
                keyPrefix: 'chart5',
                zoom: _viewport.zoom,
                locale: locale,
                compact: isMobile,
                onZoomIn: () => setState(() => _viewport = _viewport.zoomIn()),
                onZoomOut: () =>
                    setState(() => _viewport = _viewport.zoomOut()),
                onReset: () => setState(() => _viewport = _viewport.reset()),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 6,
              children: [
                _legendDot(
                  LabTheme.optimalGreen,
                  isIt ? 'Media Prima Metà (H1)' : 'Half 1 Mean (H1)',
                ),
                _legendDot(
                  LabTheme.actionRed,
                  isIt ? 'Media Seconda Metà (H2)' : 'Half 2 Mean (H2)',
                ),
                _legendDot(
                  LabTheme.primaryCyan,
                  isIt ? 'Traccia Rolling EF_GAP' : 'Rolling EF_GAP Trace',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _qualifierBadge({
    Key? key,
    required String label,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withOpacity(0.5), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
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

class _DecouplingPainter extends CustomPainter {
  final List<SamplePoint> steadySamples;
  final double ef1;
  final double ef2;
  final int? hoveredIndex;
  final ChartZoomViewport1D viewport;

  _DecouplingPainter({
    required this.steadySamples,
    required this.ef1,
    required this.ef2,
    required this.hoveredIndex,
    this.viewport = ChartZoomViewport1D.identity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final n = steadySamples.length;
    if (n < 2) return;

    const double padX = 20.0;
    final double plotW = math.max(1.0, w - (2.0 * padX));

    // Background Grid
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.3)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 4; i++) {
      final y = (h / 5) * i;
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }

    // Global Y-Axis bounds computed across ALL steadySamples (never subset)
    final efVals = steadySamples
        .map((s) => s.smoothedEfGap ?? s.efficiencyFactorGap)
        .whereType<double>()
        .toList();
    if (efVals.isEmpty) return;

    final minEf = math.min(
          ef1 > 0 ? ef1 : 1.0,
          math.min(ef2 > 0 ? ef2 : 1.0, efVals.reduce(math.min)),
        ) *
        0.92;
    final maxEf =
        math.max(ef1, math.max(ef2, efVals.reduce(math.max))) * 1.08;
    final rangeEf = math.max(0.1, maxEf - minEf);

    double xForFrac(double globalFrac) =>
        padX + viewport.toViewportFraction(globalFrac) * plotW;
    double xFor(int idx) => xForFrac(idx / (n - 1));
    double yFor(double val) => (h - 25) - ((val - minEf) / rangeEf) * (h - 50);

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(padX, 0.0, plotW, h));

    // Session-level H1 vs H2 horizontal reference lines (projected & clipped)
    final startX = xForFrac(0.0);
    final midX = xForFrac(0.5);
    final endX = xForFrac(1.0);
    if (ef1 > 0) {
      final y1 = yFor(ef1);
      final p1 = Paint()
        ..color = LabTheme.optimalGreen.withOpacity(0.6)
        ..strokeWidth = 1.5;
      if (midX - 10.0 > startX) {
        canvas.drawLine(Offset(startX, y1), Offset(midX - 10, y1), p1);
      }
    }
    if (ef2 > 0) {
      final y2 = yFor(ef2);
      final p2 = Paint()
        ..color = LabTheme.actionRed.withOpacity(0.6)
        ..strokeWidth = 1.5;
      if (endX > midX + 10.0) {
        canvas.drawLine(Offset(midX + 10, y2), Offset(endX, y2), p2);
      }
    }

    // Session-level H1/H2 midpoint divider line
    canvas.drawLine(
      Offset(midX, 10),
      Offset(midX, h - 20),
      Paint()
        ..color = LabTheme.border
        ..strokeWidth = 1.0,
    );

    // Identify bout discontinuities (`segmentId` change or skipped `lapIndex`)
    final boutSpans = <(int lapIndex, double xStart, double xEnd)>[];
    int spanStart = 0;
    for (int i = 1; i <= n; i++) {
      final bool isBreak = i == n ||
          steadySamples[i].segmentId != steadySamples[i - 1].segmentId ||
          steadySamples[i].lapIndex > steadySamples[i - 1].lapIndex + 1;
      if (isBreak) {
        boutSpans.add((
          steadySamples[spanStart].lapIndex,
          xFor(spanStart),
          xFor(i - 1),
        ));
        if (i < n) {
          final xDiv = 0.5 * (xFor(i - 1) + xFor(i));
          if (xDiv >= padX - 4.0 && xDiv <= w - padX + 4.0) {
            paintDiscontinuityDivider(
              canvas,
              x: xDiv,
              topY: 16.0,
              bottomY: h - 22.0,
            );
          }
        }
        spanStart = i;
      }
    }

    if (boutSpans.length >= 2) {
      const tagStyle = TextStyle(
        color: LabTheme.textSecondary,
        fontSize: 9.0,
        fontWeight: FontWeight.w700,
        fontFamily: 'Roboto',
      );
      double lastRightX = -10000.0;
      for (final (lapIdx, x0, x1) in boutSpans) {
        final tp = TextPainter(
          text: TextSpan(text: 'L$lapIdx', style: tagStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        final centerX = 0.5 * (x0 + x1) - tp.width / 2.0;
        final double drawX = viewport.isZoomed
            ? centerX
            : centerX
                .clamp(padX, math.max(padX, w - padX - tp.width))
                .toDouble();
        if (viewport.isZoomed &&
            (drawX + tp.width < padX - 8.0 || drawX > w - padX + 8.0)) {
          continue;
        }
        if (drawX >= lastRightX + 8.0) {
          tp.paint(canvas, Offset(drawX, 4.0));
          lastRightX = drawX + tp.width;
        }
      }
    }

    // Rolling EF trace with hard moveTo breaks across segment/bout discontinuities
    final tracePath = Path();
    bool started = false;
    int? prevSegId;
    int? prevLapIdx;
    for (int i = 0; i < n; i++) {
      final s = steadySamples[i];
      final val = s.smoothedEfGap ?? s.efficiencyFactorGap;
      if (val == null) continue;

      final x = xFor(i);
      final y = yFor(val);

      final bool isBreak = prevSegId != null &&
          (s.segmentId != prevSegId ||
              (prevLapIdx != null && s.lapIndex > prevLapIdx + 1));

      if (!started || isBreak) {
        tracePath.moveTo(x, y);
        started = true;
      } else {
        tracePath.lineTo(x, y);
      }
      prevSegId = s.segmentId;
      prevLapIdx = s.lapIndex;
    }

    final tracePaint = Paint()
      ..color = LabTheme.primaryCyan
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawPath(tracePath, tracePaint);

    // Session-level OLS linear regression drift trendline (NEVER recomputed on zoomed subset)
    double sumX = 0;
    double sumY = 0;
    double sumXY = 0;
    double sumXX = 0;
    int count = 0;
    for (int i = 0; i < n; i++) {
      final val =
          steadySamples[i].smoothedEfGap ?? steadySamples[i].efficiencyFactorGap;
      if (val != null) {
        sumX += i;
        sumY += val;
        sumXY += i * val;
        sumXX += i * i;
        count++;
      }
    }
    if (count > 2) {
      final denom = count * sumXX - sumX * sumX;
      if (denom.abs() > 1e-9) {
        final slope = (count * sumXY - sumX * sumY) / denom;
        final intercept = (sumY - slope * sumX) / count;

        final startVal = intercept;
        final endVal = slope * (n - 1) + intercept;

        final startY = yFor(startVal);
        final endY = yFor(endVal);

        final trendPaint = Paint()
          ..color = LabTheme.monitorAmber
          ..strokeWidth = 1.8
          ..style = PaintingStyle.stroke;
        canvas.drawLine(Offset(startX, startY), Offset(endX, endY), trendPaint);
      }
    }

    // Interactive Crosshair & Point Marker
    if (hoveredIndex != null && hoveredIndex! >= 0 && hoveredIndex! < n) {
      final hx = xFor(hoveredIndex!);
      if (hx >= padX - 2.0 && hx <= w - padX + 2.0) {
        canvas.drawLine(
          Offset(hx, 12.0),
          Offset(hx, h - 20.0),
          Paint()
            ..color = LabTheme.textPrimary.withOpacity(0.65)
            ..strokeWidth = 1.2,
        );

        final s = steadySamples[hoveredIndex!];
        final val = s.smoothedEfGap ?? s.efficiencyFactorGap;
        if (val != null) {
          final hy = yFor(val);
          canvas.drawCircle(
            Offset(hx, hy),
            7.5,
            Paint()..color = LabTheme.primaryCyan.withOpacity(0.28),
          );
          canvas.drawCircle(
            Offset(hx, hy),
            4.2,
            Paint()..color = LabTheme.primaryCyan,
          );
          canvas.drawCircle(
            Offset(hx, hy),
            4.2,
            Paint()
              ..color = Colors.white
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
        }
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DecouplingPainter oldDelegate) {
    return oldDelegate.steadySamples != steadySamples ||
        oldDelegate.steadySamples.length != steadySamples.length ||
        oldDelegate.ef1 != ef1 ||
        oldDelegate.ef2 != ef2 ||
        oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.viewport != viewport;
  }
}
