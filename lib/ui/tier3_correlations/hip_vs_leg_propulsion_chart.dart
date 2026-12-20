import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/chart_zoom_viewport.dart';
import '../../domain/models/propulsion_analysis.dart';
import '../../domain/models/split_summary.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/adaptive_lap_labels.dart';
import '../common/chart_hover_readout.dart';
import '../common/chart_layout.dart';
import '../common/chart_zoom_controls.dart';
import '../common/discontinuity_painter.dart';
import '../common/responsive.dart';
import '../common/section_card.dart';
import '../common/telemetry_unavailable_card.dart';
import '../common/terrain_slope_badge.dart';
import '../theme/lab_theme.dart';

/// TIER 3 • CHART 8: Per-lap 100% stacked Hip-Driven vs. Leg-Driven running
/// propulsion likelihood chart with top run-wide summary bar, confidence chip,
/// `50%` equilibrium midline, `║` discontinuity seams, unified 1D zoom/pan,
/// interactive Top 2–3 biomechanical drivers, and non-EMG disclaimer (§18.3.6).
class HipVsLegPropulsionChart extends StatefulWidget {
  final AnalyzedActivity activity;
  final AppLocale locale;

  const HipVsLegPropulsionChart({
    super.key,
    required this.activity,
    this.locale = AppLocale.en,
  });

  @override
  State<HipVsLegPropulsionChart> createState() =>
      _HipVsLegPropulsionChartState();
}

class _HipVsLegPropulsionChartState extends State<HipVsLegPropulsionChart> {
  static const Color _kHipTeal = Color(0xFF14B8A6);
  static const Color _kHipTealText = Color(0xFF2DD4BF);
  static const Color _kLegAmber = Color(0xFFF59E0B);
  static const Color _kLegAmberText = Color(0xFFFBBF24);
  static const double _kPlotHeight = 186.0;
  static const double _kLeftAxisWidth = 34.0;

  int? _hoveredIndex;
  ChartZoomViewport1D _viewport = ChartZoomViewport1D.identity;
  ChartZoomViewport1D? _panStartViewport;
  double? _panStartFocalDx;
  double? _pinchBaseZoom;
  double? _pinchAnchorGlobalNorm;

  @override
  void didUpdateWidget(covariant HipVsLegPropulsionChart oldWidget) {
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

  void _handlePinchStart(ScaleStartDetails details, double viewportWidth) {
    _clearGestureModes();
    _pinchBaseZoom = _viewport.zoom;
    final localFrac = viewportWidth > 0.0
        ? (details.localFocalPoint.dx / viewportWidth).clamp(0.0, 1.0)
        : 0.5;
    _pinchAnchorGlobalNorm = _viewport.fromViewportFraction(localFrac);
  }

  void _handlePinchUpdate(ScaleUpdateDetails details, double viewportWidth) {
    if (viewportWidth <= 0.0) return;
    _pinchBaseZoom ??= _viewport.zoom;
    final focalFrac =
        (details.localFocalPoint.dx / viewportWidth).clamp(0.0, 1.0);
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

  void _updateHoverFromDx(
    double dx,
    ZoomedBarProjection projection,
    int count,
  ) {
    if (count <= 0) return;
    final idx = projection.hitTestBar(dx, count);
    if (_hoveredIndex != idx) {
      setState(() => _hoveredIndex = idx);
    }
  }

  List<ChartReadoutToken> _buildReadoutTokens(
    SplitSummary? split,
    AppStrings s,
  ) {
    if (split == null) return const [];
    final lapNum = split.originalLapIndex ?? split.splitIndex;
    final p = split.propulsion;
    if (p == null) {
      return [
        ChartReadoutToken(
          label: 'Lap',
          value: 'L$lapNum',
          color: LabTheme.textPrimary,
          valueKey: const ValueKey('chart8_readout_primary'),
        ),
        const ChartReadoutToken(
          label: 'Hip/Leg',
          value: 'N/A',
          color: LabTheme.textMuted,
        ),
      ];
    }

    final hip = p.hipDrivePercent.round().clamp(0, 100);
    final leg = 100 - hip;
    final gradeVal = split.avgGradePercent;
    final gradeSign = gradeVal >= 0.05 ? '+' : '';

    return [
      ChartReadoutToken(
        label: 'Lap',
        value: 'L$lapNum',
        color: LabTheme.textPrimary,
        valueKey: const ValueKey('chart8_readout_primary'),
      ),
      ChartReadoutToken(
        label: s.propulsionHipLabel,
        value: '$hip%',
        color: _kHipTealText,
      ),
      ChartReadoutToken(
        label: s.propulsionLegLabel,
        value: '$leg%',
        color: _kLegAmberText,
      ),
      ChartReadoutToken(
        label: s.isIt ? 'Profilo' : 'Bias',
        value: s.propulsionBiasLabel(p.patternBias),
        color: _biasColor(p.patternBias),
      ),
      if (split.terrainCategory != null)
        ChartReadoutToken(
          label: s.propulsionAvgGradeLabel,
          value: '$gradeSign${gradeVal.toStringAsFixed(1)}%',
          color: TerrainSlopeBadge.colorFor(split.terrainCategory!),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.locale);
    final isMobile = Responsive.isMobile(context);
    final useTouch = Responsive.useTouchSheets(context);
    final guide = const ChartReadingGuideBuilder().buildGuide(
      chartId: 'chart8_propulsion',
      profile: widget.activity.profile,
      runType: widget.activity.sessionRunType,
      locale: widget.locale,
      isHillyCourse: widget.activity.isHillyCourse,
      runTypeMode: widget.activity.runTypeMode,
      distinctActiveRunTypes: widget.activity.distinctActiveLapRunTypes,
    );

    final summary = widget.activity.propulsionSummary;
    if (summary == null) {
      return SectionCard(
        title: s.propulsionChartTitle,
        subtitle: s.propulsionChartSubtitle,
        tierBadge: 'TIER 3 • CHART 8',
        readingGuide: guide,
        locale: widget.locale,
        child: TelemetryUnavailableCard(
          chartId: 'chart8_propulsion',
          locale: widget.locale,
          missingStreams: widget.locale == AppLocale.it
              ? const ['TCS', 'Oscillazione Verticale']
              : const ['GCT', 'Vertical Oscillation'],
        ),
      );
    }

    final splits = widget.activity.includedLapSummaries;
    final hasDiscontinuities = _hasDiscontinuities(splits);
    final hoveredSplit = (_hoveredIndex != null &&
            _hoveredIndex! >= 0 &&
            _hoveredIndex! < splits.length)
        ? splits[_hoveredIndex!]
        : null;
    final readoutTokens = _buildReadoutTokens(hoveredSplit, s);

    return SectionCard(
      title: s.propulsionChartTitle,
      subtitle: s.propulsionChartSubtitle,
      tierBadge: 'TIER 3 • CHART 8',
      readingGuide: guide,
      locale: widget.locale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSummarySplitBar(summary, s, isMobile),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final viewportWidth =
                  math.max(80.0, constraints.maxWidth - _kLeftAxisWidth);
              final baseLayout = computeAdaptiveBarLayout(
                count: splits.length,
                viewportWidth: viewportWidth,
                isMobile: isMobile,
                desktopSideMargin: 12.0,
                hasDiscontinuities: hasDiscontinuities,
              );
              final projection = computeZoomedBarProjection(
                baseLayout: baseLayout,
                count: splits.length,
                viewportWidth: viewportWidth,
                zoom: _viewport.zoom,
                viewStart: _viewport.clampedViewStart,
                hasDiscontinuities: hasDiscontinuities,
              );
              final useHorizontalScroll =
                  !_viewport.isZoomed && baseLayout.needsScroll;

              final gestures = _buildGestures(
                projection: projection,
                baseLayout: baseLayout,
                viewportWidth: viewportWidth,
                count: splits.length,
              );

              final interactiveCanvas = Listener(
                onPointerSignal: (e) {
                  handleChartZoomPointerSignal(
                    event: e,
                    currentZoom: _viewport.zoom,
                    plotBounds:
                        Rect.fromLTWH(0.0, 0.0, viewportWidth, _kPlotHeight),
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
                    projection,
                    splits.length,
                  ),
                  onExit: (_) {
                    if (!useTouch && _hoveredIndex != null) {
                      setState(() => _hoveredIndex = null);
                    }
                  },
                  child: RawGestureDetector(
                    key: const ValueKey('chart8_touch_scrub_area'),
                    behavior: HitTestBehavior.opaque,
                    gestures: gestures,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size(projection.canvasWidth, _kPlotHeight),
                        painter: _HipLegBarPainter(
                          splits: splits,
                          projection: projection,
                          hoveredIndex: _hoveredIndex,
                        ),
                      ),
                    ),
                  ),
                ),
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ChartHoverReadoutBar(
                    barKey: const ValueKey('chart8_hover_readout'),
                    idleHint: useHorizontalScroll
                        ? s.tier3InspectTapBarHint
                        : s.tier3InspectHint,
                    tokens: readoutTokens,
                    isCompact: isMobile,
                  ),
                  const SizedBox(height: 8),
                  if (useHorizontalScroll)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Row(
                          key: const ValueKey('chart8_swipe_hint'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                s.mobileChartSwipeLapsHint(splits.length),
                                style: const TextStyle(
                                  color: _kHipTealText,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.arrow_forward,
                              size: 12,
                              color: _kHipTealText,
                            ),
                          ],
                        ),
                      ),
                    ),
                  SizedBox(
                    height: _kPlotHeight,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildFixedYAxis(),
                        Expanded(
                          child: baseLayout.needsScroll
                              ? SingleChildScrollView(
                                  key: const ValueKey(
                                      'chart8_horizontal_scroll'),
                                  scrollDirection: Axis.horizontal,
                                  physics: _viewport.isZoomed
                                      ? const NeverScrollableScrollPhysics()
                                      : const ClampingScrollPhysics(),
                                  child: interactiveCanvas,
                                )
                              : interactiveCanvas,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  ChartZoomViewportBar(
                    indicatorKey: const ValueKey('chart8_viewport_indicator'),
                    isZoomed: _viewport.isZoomed,
                    startFraction: _viewport.clampedViewStart,
                    widthFraction: _viewport.visibleSpan,
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ChartZoomToolbar(
                      keyPrefix: 'chart8',
                      zoom: _viewport.zoom,
                      locale: widget.locale,
                      compact: isMobile,
                      onZoomIn: () =>
                          setState(() => _viewport = _viewport.zoomIn()),
                      onZoomOut: () =>
                          setState(() => _viewport = _viewport.zoomOut()),
                      onReset: () =>
                          setState(() => _viewport = _viewport.reset()),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildHoverDetailsStrip(hoveredSplit, s),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          _buildLegendAndDisclaimerFooter(s),
        ],
      ),
    );
  }

  Map<Type, GestureRecognizerFactory> _buildGestures({
    required ZoomedBarProjection projection,
    required AdaptiveBarLayout baseLayout,
    required double viewportWidth,
    required int count,
  }) {
    return <Type, GestureRecognizerFactory>{
      if (_viewport.isZoomed || !baseLayout.needsScroll)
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
                _updateHoverFromDx(d.localPosition.dx, projection, count);
              }
            };
            inst.onUpdate = (d) {
              if (_viewport.isZoomed &&
                  _panStartViewport != null &&
                  _panStartFocalDx != null &&
                  viewportWidth > 0.0) {
                final deltaFrac =
                    (d.localPosition.dx - _panStartFocalDx!) / viewportWidth;
                final next =
                    _panStartViewport!.panByNormalizedDelta(deltaFrac);
                if (next != _viewport) {
                  setState(() => _viewport = next);
                }
              } else {
                _updateHoverFromDx(d.localPosition.dx, projection, count);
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
          inst.onStart = (d) => _handlePinchStart(d, viewportWidth);
          inst.onUpdate = (d) => _handlePinchUpdate(d, viewportWidth);
          inst.onEnd = (_) => _clearGestureModes();
        },
      ),
      TapGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
        () => TapGestureRecognizer(debugOwner: this),
        (TapGestureRecognizer inst) {
          inst.onTapDown = (d) =>
              _updateHoverFromDx(d.localPosition.dx, projection, count);
        },
      ),
    };
  }

  Widget _buildSummarySplitBar(
    SessionPropulsionSummary summary,
    AppStrings s,
    bool isMobile,
  ) {
    final hip = summary.hipDrivePercent.round().clamp(5, 95);
    final leg = 100 - hip;
    final biasColor = _biasColor(summary.patternBias);
    final isWrist = summary.confidence == PropulsionConfidence.estimatedWrist;
    final confColor = isWrist ? LabTheme.monitorAmber : _kHipTealText;

    return Container(
      key: const ValueKey('chart8_summary_bar'),
      padding: EdgeInsets.all(isMobile ? 10 : 12),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${s.propulsionHipLabel} $hip%',
                    style: TextStyle(
                      color: _kHipTealText,
                      fontWeight: FontWeight.w800,
                      fontSize: isMobile ? 12.0 : 13.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const Text(
                    '/',
                    style: TextStyle(
                      color: LabTheme.textMuted,
                      fontSize: 12.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${s.propulsionLegLabel} $leg%',
                    style: TextStyle(
                      color: _kLegAmberText,
                      fontWeight: FontWeight.w800,
                      fontSize: isMobile ? 12.0 : 13.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    key: const ValueKey('chart8_pattern_bias_pill'),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: biasColor.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: biasColor.withOpacity(0.65)),
                    ),
                    child: Text(
                      s.propulsionBiasLabel(summary.patternBias),
                      style: TextStyle(
                        color: biasColor,
                        fontSize: 10.0,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    key: const ValueKey('chart8_confidence_badge'),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: confColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: confColor.withOpacity(0.50)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isWrist
                              ? Icons.watch_outlined
                              : Icons.verified_outlined,
                          size: 12,
                          color: confColor,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            s.propulsionConfidenceLabel(summary.confidence),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                            style: TextStyle(
                              color: confColor,
                              fontSize: 9.8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 12,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final barW = constraints.maxWidth;
                final centerX = barW * 0.5;
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Row(
                        children: [
                          Expanded(
                            flex: (summary.hipDrivePercent * 10).round(),
                            child: Container(height: 12, color: _kHipTeal),
                          ),
                          Expanded(
                            flex: (summary.legDrivePercent * 10).round(),
                            child: Container(height: 12, color: _kLegAmber),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: centerX - 1.0,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        width: 2.0,
                        color: Colors.white.withOpacity(0.92),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHoverDetailsStrip(SplitSummary? split, AppStrings s) {
    final p = split?.propulsion;
    final hasTerrain = split?.terrainCategory != null;
    final hasDetails = split != null && (p != null || hasTerrain);

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        key: const ValueKey('chart8_drivers_slot'),
        alignment: Alignment.centerLeft,
        constraints: const BoxConstraints(minHeight: 36.0),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: LabTheme.background.withOpacity(0.75),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: hasDetails ? _kHipTeal.withOpacity(0.40) : LabTheme.border,
          ),
        ),
        child: hasDetails
            ? Wrap(
                key: const ValueKey('chart8_drivers_strip'),
                spacing: 6,
                runSpacing: 5,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (hasTerrain)
                    TerrainSlopeBadge(
                      key: const ValueKey('chart8_readout_terrain_badge'),
                      category: split.terrainCategory!,
                      locale: widget.locale,
                      avgGradePercent: split.avgGradePercent,
                      compact: true,
                    ),
                  if (p != null && p.topDrivers.isNotEmpty) ...[
                    Text(
                      '${s.propulsionDriversHeading}:',
                      style: const TextStyle(
                        color: LabTheme.textMuted,
                        fontSize: 10.0,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    for (final driver in p.topDrivers)
                      _buildDriverChip(driver, s),
                  ],
                  if (p != null && p.isSteepSlopeContext)
                    Container(
                      key: const ValueKey('chart8_steep_slope_pill'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6.5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _kLegAmber.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: _kLegAmber.withOpacity(0.55)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.terrain_outlined,
                            size: 11.5,
                            color: _kLegAmberText,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              s.propulsionSteepSlopeNote,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: const TextStyle(
                                color: _kLegAmberText,
                                fontSize: 9.8,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              )
            : Row(
                children: [
                  Flexible(
                    child: Text(
                      '${s.propulsionDriversHeading}: —',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: LabTheme.textMuted,
                        fontSize: 10.0,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildDriverChip(PropulsionDriver driver, AppStrings s) {
    final isHip = driver.direction == PropulsionDirection.hip;
    final accent = isHip ? _kHipTealText : _kLegAmberText;
    final bg = isHip ? _kHipTeal : _kLegAmber;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
      decoration: BoxDecoration(
        color: bg.withOpacity(0.12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: bg.withOpacity(0.50), width: 0.8),
      ),
      child: Text(
        s.propulsionDriverTag(driver),
        style: TextStyle(
          color: accent,
          fontSize: 9.8,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildFixedYAxis() {
    return const SizedBox(
      width: _kLeftAxisWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 2, right: 4),
            child: Text(
              '100%',
              style: TextStyle(
                color: LabTheme.textMuted,
                fontSize: 8.8,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Spacer(),
          Padding(
            padding: EdgeInsets.only(right: 4, bottom: 8),
            child: Text(
              '50%',
              style: TextStyle(
                color: LabTheme.textSecondary,
                fontSize: 8.8,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Spacer(),
          Padding(
            padding: EdgeInsets.only(bottom: 16, right: 4),
            child: Text(
              '0%',
              style: TextStyle(
                color: LabTheme.textMuted,
                fontSize: 8.8,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendAndDisclaimerFooter(AppStrings s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          runSpacing: 4,
          children: [
            _legendItem(_kHipTeal, s.propulsionHipLabel),
            _legendItem(_kLegAmber, s.propulsionLegLabel),
            _legendItem(
              Colors.white.withOpacity(0.70),
              s.isIt ? '50% Equilibrio' : '50% Equilibrium',
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          key: const ValueKey('chart8_disclaimer_footer'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: LabTheme.background.withOpacity(0.55),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: LabTheme.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.info_outline,
                  size: 13,
                  color: LabTheme.textMuted,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.propulsionDisclaimer,
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 10.2,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: LabTheme.textSecondary,
            fontSize: 10.2,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  static Color _biasColor(PropulsionPatternBias bias) {
    switch (bias) {
      case PropulsionPatternBias.hipDriven:
        return _kHipTealText;
      case PropulsionPatternBias.balanced:
        return LabTheme.textSecondary;
      case PropulsionPatternBias.legDriven:
        return _kLegAmberText;
    }
  }

  static bool _hasDiscontinuities(List<SplitSummary> splits) {
    for (int i = 0; i < splits.length - 1; i++) {
      final curIdx = splits[i].originalLapIndex ?? splits[i].splitIndex;
      final nextIdx =
          splits[i + 1].originalLapIndex ?? splits[i + 1].splitIndex;
      if (nextIdx > curIdx + 1 ||
          splits[i + 1].segmentId != splits[i].segmentId) {
        return true;
      }
    }
    return false;
  }
}

class _HipLegBarPainter extends CustomPainter {
  static const Color _kHipTeal = Color(0xFF14B8A6);
  static const Color _kLegAmber = Color(0xFFF59E0B);

  final List<SplitSummary> splits;
  final ZoomedBarProjection projection;
  final int? hoveredIndex;

  _HipLegBarPainter({
    required this.splits,
    required this.projection,
    required this.hoveredIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final n = splits.length;
    if (n == 0) return;

    final layout = projection.layout;
    const topY = 8.0;
    final bottomY = h - 18.0;
    final plotH = math.max(10.0, bottomY - topY);
    final midY = topY + (plotH * 0.5);

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, h));

    // Faint 100% and 0% gridlines
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.55)
      ..strokeWidth = 0.8;
    canvas.drawLine(const Offset(0, topY), Offset(w, topY), gridPaint);
    canvas.drawLine(Offset(0, bottomY), Offset(w, bottomY), gridPaint);

    // Hover column backdrop highlight
    if (hoveredIndex != null && hoveredIndex! >= 0 && hoveredIndex! < n) {
      final hx = projection.barLeft(hoveredIndex!);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(hx - 2.0, topY - 3.0, layout.barWidth + 4.0, plotH + 6.0),
          const Radius.circular(4),
        ),
        Paint()..color = _kHipTeal.withOpacity(0.14),
      );
    }

    final hipPaint = Paint()..color = _kHipTeal.withOpacity(0.90);
    final legPaint = Paint()..color = _kLegAmber.withOpacity(0.84);
    final naFillPaint = Paint()..color = LabTheme.cardSurfaceLight.withOpacity(0.55);
    final naBorderPaint = Paint()
      ..color = LabTheme.borderLight.withOpacity(0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    for (int i = 0; i < n; i++) {
      final sp = splits[i];
      final x = projection.barLeft(i);
      final p = sp.propulsion;

      if (x + layout.barWidth >= -4.0 && x <= w + 4.0) {
        if (p == null) {
          final slotRect = Rect.fromLTWH(x, topY, layout.barWidth, plotH);
          canvas.drawRRect(
            RRect.fromRectAndRadius(slotRect, const Radius.circular(2)),
            naFillPaint,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(slotRect, const Radius.circular(2)),
            naBorderPaint,
          );
          if (layout.barWidth >= 14.0) {
            final tp = TextPainter(
              text: const TextSpan(
                text: 'N/A',
                style: TextStyle(
                  color: LabTheme.textMuted,
                  fontSize: 7.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Roboto',
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            tp.paint(
              canvas,
              Offset(
                x + (layout.barWidth - tp.width) * 0.5,
                midY - tp.height * 0.5,
              ),
            );
          }
        } else {
          final hipFrac = (p.hipDrivePercent / 100.0).clamp(0.0, 1.0);
          final hipH = hipFrac * plotH;
          final legH = plotH - hipH;

          // Top Amber segment: Leg-Driven %
          if (legH > 0.5) {
            canvas.drawRRect(
              RRect.fromRectAndCorners(
                Rect.fromLTWH(x, topY, layout.barWidth, legH),
                topLeft: const Radius.circular(2),
                topRight: const Radius.circular(2),
              ),
              legPaint,
            );
          }
          // Bottom Teal segment: Hip-Driven %
          if (hipH > 0.5) {
            canvas.drawRRect(
              RRect.fromRectAndCorners(
                Rect.fromLTWH(x, topY + legH, layout.barWidth, hipH),
                bottomLeft: const Radius.circular(2),
                bottomRight: const Radius.circular(2),
              ),
              hipPaint,
            );
          }

          if (i == hoveredIndex) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(x, topY, layout.barWidth, plotH),
                const Radius.circular(2),
              ),
              Paint()
                ..color = Colors.white.withOpacity(0.95)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.4,
            );
          }
        }
      }

      if (i < n - 1) {
        final curIdx = sp.originalLapIndex ?? sp.splitIndex;
        final nextIdx =
            splits[i + 1].originalLapIndex ?? splits[i + 1].splitIndex;
        if (nextIdx > curIdx + 1 || splits[i + 1].segmentId != sp.segmentId) {
          final xGap = x + layout.barWidth + (layout.gap / 2.0);
          if (xGap >= -4.0 && xGap <= w + 4.0) {
            paintDiscontinuityDivider(
              canvas,
              x: xGap,
              topY: topY - 2.0,
              bottomY: bottomY,
            );
          }
        }
      }
    }

    // Crisp dashed 50% equilibrium midline over bars
    _drawDashedLine(
      canvas,
      y: midY,
      startX: 0.0,
      endX: w,
      color: Colors.white.withOpacity(0.75),
      strokeWidth: 1.0,
      dash: 5.0,
      gap: 4.0,
    );

    paintAdaptiveLapLabels(
      canvas: canvas,
      size: size,
      splits: splits,
      layout: layout,
      yOffset: h - 14.0,
      xOffset: -projection.shiftPx,
      isZoomed: projection.isZoomed,
    );

    canvas.restore();
  }

  static void _drawDashedLine(
    Canvas canvas, {
    required double y,
    required double startX,
    required double endX,
    required Color color,
    required double strokeWidth,
    required double dash,
    required double gap,
  }) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth;
    double x = startX;
    while (x < endX) {
      final segEnd = math.min(x + dash, endX);
      canvas.drawLine(Offset(x, y), Offset(segEnd, y), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _HipLegBarPainter oldDelegate) =>
      oldDelegate.splits != splits ||
      oldDelegate.projection.canvasWidth != projection.canvasWidth ||
      oldDelegate.projection.shiftPx != projection.shiftPx ||
      oldDelegate.projection.isZoomed != projection.isZoomed ||
      oldDelegate.projection.layout.barWidth != projection.layout.barWidth ||
      oldDelegate.projection.layout.gap != projection.layout.gap ||
      oldDelegate.hoveredIndex != hoveredIndex;
}
