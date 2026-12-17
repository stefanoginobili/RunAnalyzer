import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/chart_hover_readout.dart';
import '../common/responsive.dart';
import '../common/section_card.dart';
import '../common/telemetry_unavailable_card.dart';
import '../theme/lab_theme.dart';

class FatigueDriftRadarChart extends StatefulWidget {
  final AnalyzedActivity activity;
  final AppLocale locale;

  const FatigueDriftRadarChart({
    super.key,
    required this.activity,
    this.locale = AppLocale.en,
  });

  @override
  State<FatigueDriftRadarChart> createState() => _FatigueDriftRadarChartState();
}

class _FatigueDriftRadarChartState extends State<FatigueDriftRadarChart> {
  int? _hoveredAxis;

  @override
  void didUpdateWidget(covariant FatigueDriftRadarChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activity != oldWidget.activity) {
      _hoveredAxis = null;
    }
  }

  void _updateHover(Offset localPos, Size size) {
    final center = Offset(size.width / 2.0, size.height / 2.0);
    final dx = localPos.dx - center.dx;
    final dy = localPos.dy - center.dy;
    var angle = math.atan2(dy, dx) + math.pi / 2.0;
    if (angle < 0) angle += 2.0 * math.pi;
    final axis = ((angle / (2.0 * math.pi / 6.0)).round()) % 6;
    if (_hoveredAxis != axis) {
      setState(() => _hoveredAxis = axis);
    }
  }

  List<ChartReadoutToken> _buildReadoutTokens(bool isIt) {
    if (_hoveredAxis == null || _hoveredAxis! < 0 || _hoveredAxis! >= 6) {
      return const [];
    }
    final act = widget.activity;
    final axis = _hoveredAxis!;
    final axisName =
        (isIt ? _RadarPainter.axisLabelsIt : _RadarPainter.axisLabelsEn)[axis];
    final dKLeg = act.fatigueDriftLegStiffnessPercent ?? 0.0;
    final dGct = act.fatigueDriftGctPercent ?? 0.0;
    final dVr = act.fatigueDriftVrPercent ?? 0.0;
    final dAsym = act.fatigueDriftAsymmetryShiftPercent ?? 0.0;
    final bfdi = act.biomechanicalFatigueDriftIndex ?? 0.0;

    final tokens = <ChartReadoutToken>[
      ChartReadoutToken(
        label: isIt ? 'Asse' : 'Axis',
        value: axisName,
        color: LabTheme.primaryCyan,
        valueKey: const ValueKey('chart7a_readout_primary'),
      ),
    ];

    switch (axis) {
      case 0: // Leg Stiffness
        if (act.t1LegStiffnessKNm != null && act.t3LegStiffnessKNm != null) {
          tokens.add(ChartReadoutToken(
            label: 'T1 -> T3',
            value:
                '${act.t1LegStiffnessKNm!.toStringAsFixed(2)} -> ${act.t3LegStiffnessKNm!.toStringAsFixed(2)} kN/m',
            color: LabTheme.textPrimary,
          ));
        } else if (act.legStiffnessKNm != null) {
          tokens.add(ChartReadoutToken(
            label: isIt ? 'Media' : 'Mean',
            value: '${act.legStiffnessKNm!.toStringAsFixed(2)} kN/m',
            color: LabTheme.textPrimary,
          ));
        }
        tokens.add(ChartReadoutToken(
          label: 'Δk_leg',
          value: '${dKLeg >= 0 ? '+' : ''}${dKLeg.toStringAsFixed(1)}%',
          color: dKLeg >= -5.0 ? LabTheme.optimalGreen : LabTheme.actionRed,
        ));
        break;
      case 1: // Flight Time
        if (act.avgFlightTimeMs != null) {
          tokens.add(ChartReadoutToken(
            label: isIt ? 'Media t_f' : 'Mean t_f',
            value: '${act.avgFlightTimeMs!.toStringAsFixed(0)} ms',
            color: LabTheme.textPrimary,
          ));
        }
        final retention = (100.0 * (1.0 - (dGct / 150.0))).clamp(20.0, 115.0);
        tokens.add(ChartReadoutToken(
          label: isIt ? 'Tenuta T3/T1' : 'T3/T1 Retention',
          value: '${retention.toStringAsFixed(1)}%',
          color: dGct <= 5.0 ? LabTheme.optimalGreen : LabTheme.actionRed,
        ));
        break;
      case 2: // GCT Economy
        if (act.t1GctMs != null && act.t3GctMs != null) {
          tokens.add(ChartReadoutToken(
            label: 'T1 -> T3',
            value:
                '${act.t1GctMs!.toStringAsFixed(0)} -> ${act.t3GctMs!.toStringAsFixed(0)} ms',
            color: LabTheme.textPrimary,
          ));
        } else if (act.avgStanceTimeMs != null) {
          tokens.add(ChartReadoutToken(
            label: isIt ? 'Media' : 'Mean',
            value: '${act.avgStanceTimeMs!.toStringAsFixed(0)} ms',
            color: LabTheme.textPrimary,
          ));
        }
        tokens.add(ChartReadoutToken(
          label: 'Δt_c',
          value: '${dGct >= 0 ? '+' : ''}${dGct.toStringAsFixed(1)}%',
          color: dGct <= 5.0 ? LabTheme.optimalGreen : LabTheme.actionRed,
        ));
        break;
      case 3: // Vertical Economy
        if (act.avgVerticalRatioPercent != null) {
          tokens.add(ChartReadoutToken(
            label: isIt ? 'VR Medio' : 'Mean VR',
            value: '${act.avgVerticalRatioPercent!.toStringAsFixed(1)}%',
            color: LabTheme.textPrimary,
          ));
        }
        tokens.add(ChartReadoutToken(
          label: 'ΔVR',
          value: '${dVr >= 0 ? '+' : ''}${dVr.toStringAsFixed(1)}%',
          color: dVr <= 5.0 ? LabTheme.optimalGreen : LabTheme.actionRed,
        ));
        break;
      case 4: // Symmetry
        if (act.avgStanceTimeBalancePercent != null) {
          final bL = act.avgStanceTimeBalancePercent!;
          tokens.add(ChartReadoutToken(
            label: isIt ? 'Bilanc. Medio' : 'Mean Bal',
            value: '${bL.toStringAsFixed(1)}% L / ${(100.0 - bL).toStringAsFixed(1)}% R',
            color: LabTheme.textPrimary,
          ));
        }
        tokens.add(ChartReadoutToken(
          label: 'Δ|AI_GCT|',
          value: '${dAsym >= 0 ? '+' : ''}${dAsym.toStringAsFixed(2)}%',
          color: dAsym <= 0.4 ? LabTheme.optimalGreen : LabTheme.actionRed,
        ));
        break;
      case 5: // Aerobic Economy
        if (act.aerobicDecouplingPaHrPercent != null) {
          final paHr = act.aerobicDecouplingPaHrPercent!;
          tokens.add(ChartReadoutToken(
            label: 'Pa:Hr',
            value: '${paHr.toStringAsFixed(1)}%',
            color: paHr < 3.5
                ? LabTheme.optimalGreen
                : (paHr <= 5.5 ? LabTheme.monitorAmber : LabTheme.actionRed),
          ));
        }
        if (act.efGapHalf1 != null && act.efGapHalf2 != null) {
          tokens.add(ChartReadoutToken(
            label: 'EF H1 -> H2',
            value:
                '${act.efGapHalf1!.toStringAsFixed(2)} -> ${act.efGapHalf2!.toStringAsFixed(2)} m/beat',
            color: LabTheme.textPrimary,
          ));
        }
        tokens.add(ChartReadoutToken(
          label: 'BFDI',
          value: '${bfdi.toStringAsFixed(0)} / 100',
          color: bfdi < 20
              ? LabTheme.optimalGreen
              : (bfdi < 45 ? LabTheme.monitorAmber : LabTheme.actionRed),
        ));
        break;
    }

    return tokens;
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    final locale = widget.locale;
    final s = AppStrings.of(locale);
    final isIt = s.isIt;
    final isMobile = Responsive.isMobile(context);
    final useTouch = Responsive.useTouchSheets(context);
    final hasInsufficient = activity.hasInsufficientBfdiData;
    final bfdi = activity.biomechanicalFatigueDriftIndex ?? 0.0;
    final dKLeg = activity.fatigueDriftLegStiffnessPercent ?? 0.0;
    final dGct = activity.fatigueDriftGctPercent ?? 0.0;
    final dVr = activity.fatigueDriftVrPercent ?? 0.0;
    final dAsym = activity.fatigueDriftAsymmetryShiftPercent ?? 0.0;
    final guide = const ChartReadingGuideBuilder().buildGuide(
      chartId: 'chart7a_radar',
      profile: activity.profile,
      runType: activity.sessionRunType,
      locale: locale,
      isHillyCourse: activity.isHillyCourse,
      runTypeMode: activity.runTypeMode,
      distinctActiveRunTypes: activity.distinctActiveLapRunTypes,
    );

    if (!activity.detectedHardware.hasRunningDynamics) {
      return SectionCard(
        title: s.chart7aTitle,
        subtitle: s.chart7aSubtitle,
        tierBadge: 'TIER 3 • CHART 7A',
        readingGuide: guide,
        locale: locale,
        trailing: Container(
          key: const ValueKey('chart7a_unavailable_trailing_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: LabTheme.cardSurfaceLight,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: LabTheme.borderLight),
          ),
          child: const Text(
            'BFDI: N/A',
            style: TextStyle(
              color: LabTheme.textMuted,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
        child: TelemetryUnavailableCard(
          chartId: 'chart7a_radar',
          locale: locale,
          missingStreams: const ['k_leg', 'GCT', 'Vert. Ratio', 'L/R Balance'],
        ),
      );
    }

    final canvasHeight = isMobile ? 250.0 : 220.0;
    final readoutTokens = _buildReadoutTokens(isIt);

    return SectionCard(
      title: s.chart7aTitle,
      subtitle: s.chart7aSubtitle,
      tierBadge: 'TIER 3 • CHART 7A',
      readingGuide: guide,
      locale: locale,
      trailing: hasInsufficient
          ? Container(
              key: const ValueKey('chart7a_insufficient_trailing_badge'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: LabTheme.monitorAmberBg.withOpacity(0.25),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: LabTheme.monitorAmber),
              ),
              child: const Text(
                'BFDI: N/A',
                style: TextStyle(
                  color: LabTheme.monitorAmber,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            )
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: bfdi < 20
                    ? LabTheme.optimalGreenBg.withOpacity(0.4)
                    : (bfdi < 45
                        ? LabTheme.monitorAmberBg.withOpacity(0.4)
                        : LabTheme.actionRedBg.withOpacity(0.4)),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: bfdi < 20
                      ? LabTheme.optimalGreen
                      : (bfdi < 45 ? LabTheme.monitorAmber : LabTheme.actionRed),
                ),
              ),
              child: Text(
                'BFDI: ${bfdi.toStringAsFixed(0)} / 100',
                style: TextStyle(
                  color: bfdi < 20
                      ? LabTheme.optimalGreen
                      : (bfdi < 45 ? LabTheme.monitorAmber : LabTheme.actionRed),
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
      child: hasInsufficient
          ? Container(
              key: const ValueKey('chart7a_insufficient_distance_notice'),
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
                      s.bfdiInsufficientDistanceBadge,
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
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Delta Pills Ribbon
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _deltaPill(
                      'Δk_leg',
                      '${dKLeg.toStringAsFixed(1)}%',
                      dKLeg >= -5.0,
                    ),
                    _deltaPill(
                      'Δt_c',
                      '${dGct >= 0 ? '+' : ''}${dGct.toStringAsFixed(1)}%',
                      dGct <= 5.0,
                    ),
                    _deltaPill(
                      'ΔVR',
                      '${dVr >= 0 ? '+' : ''}${dVr.toStringAsFixed(1)}%',
                      dVr <= 5.0,
                    ),
                    _deltaPill(
                      'Δ|AI_GCT|',
                      '${dAsym >= 0 ? '+' : ''}${dAsym.toStringAsFixed(2)}%',
                      dAsym <= 0.4,
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                ChartHoverReadoutBar(
                  barKey: const ValueKey('chart7a_hover_readout'),
                  idleHint: s.tier3InspectRadarHint,
                  tokens: readoutTokens,
                  isCompact: isMobile,
                ),
                const SizedBox(height: 8),

                // Radar Polygon Canvas
                SizedBox(
                  height: canvasHeight,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final canvasSize = Size(constraints.maxWidth, canvasHeight);
                      return MouseRegion(
                        onHover: (e) => _updateHover(e.localPosition, canvasSize),
                        onExit: (_) {
                          if (!useTouch && _hoveredAxis != null) {
                            setState(() => _hoveredAxis = null);
                          }
                        },
                        child: GestureDetector(
                          key: const ValueKey('chart7a_touch_scrub_area'),
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (d) =>
                              _updateHover(d.localPosition, canvasSize),
                          onHorizontalDragStart: (d) =>
                              _updateHover(d.localPosition, canvasSize),
                          onHorizontalDragUpdate: (d) =>
                              _updateHover(d.localPosition, canvasSize),
                          child: RepaintBoundary(
                            child: CustomPaint(
                              size: canvasSize,
                              painter: _RadarPainter(
                                dKLeg: dKLeg,
                                dGct: dGct,
                                dVr: dVr,
                                dAsym: dAsym,
                                bfdi: bfdi,
                                isIt: isIt,
                                isMobile: isMobile,
                                hoveredAxis: _hoveredAxis,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 18,
                  runSpacing: 6,
                  children: [
                    _legendDot(
                      LabTheme.optimalGreen,
                      isIt
                          ? 'T1: Poligono Inizio Corsa (Fresco)'
                          : 'T1: Early Run Fresh Polygon',
                    ),
                    _legendDot(
                      LabTheme.actionRed,
                      isIt
                          ? 'T3: Poligono Fine Corsa (Affaticato)'
                          : 'T3: Late Run Fatigued Polygon',
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _deltaPill(String label, String value, bool isGood) {
    final color = isGood ? LabTheme.optimalGreen : LabTheme.actionRed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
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

class _RadarPainter extends CustomPainter {
  final double dKLeg;
  final double dGct;
  final double dVr;
  final double dAsym;
  final double bfdi;
  final bool isIt;
  final bool isMobile;
  final int? hoveredAxis;

  static const List<String> axisLabelsEn = [
    'Leg Stiffness',
    'Flight Time',
    'GCT Economy',
    'Vertical Economy',
    'Symmetry',
    'Aerobic Econ.',
  ];

  static const List<String> axisLabelsIt = [
    'Rigidezza Arto',
    'Tempo Volo',
    'Economia TCS',
    'Economia Vert.',
    'Simmetria',
    'Econ. Aerobica',
  ];

  _RadarPainter({
    required this.dKLeg,
    required this.dGct,
    required this.dVr,
    required this.dAsym,
    required this.bfdi,
    this.isIt = false,
    this.isMobile = false,
    this.hoveredAxis,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2.0, size.height / 2.0);
    final double sideBudget = isMobile ? 76.0 : 96.0;
    final double radius = math
        .min((size.width / 2.0) - sideBudget, (size.height / 2.0) - 28.0)
        .clamp(48.0, 90.0);
    const numAxes = 6;
    const angleStep = (2 * math.pi) / numAxes;

    // Draw concentric hexagonal grid
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    for (int level = 1; level <= 3; level++) {
      final r = (radius / 3) * level;
      final path = Path();
      for (int i = 0; i < numAxes; i++) {
        final angle = -math.pi / 2 + (i * angleStep);
        final pt = Offset(
          center.dx + r * math.cos(angle),
          center.dy + r * math.sin(angle),
        );
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      path.close();
      canvas.drawPath(path, gridPaint);
    }

    // Draw axes and §9.1.4 Quadrant-Aware Outer Vertex Anchored Labels
    final labels = isIt ? axisLabelsIt : axisLabelsEn;

    for (int i = 0; i < numAxes; i++) {
      final bool isHighlighted = i == hoveredAxis;
      final angle = -math.pi / 2 + (i * angleStep);
      final cosA = math.cos(angle);
      final pt = Offset(
        center.dx + radius * cosA,
        center.dy + radius * math.sin(angle),
      );
      canvas.drawLine(
        center,
        pt,
        isHighlighted
            ? (Paint()
              ..color = LabTheme.primaryCyan.withOpacity(0.85)
              ..strokeWidth = 1.8)
            : gridPaint,
      );

      final textStyle = TextStyle(
        color: isHighlighted ? LabTheme.primaryCyan : LabTheme.textMuted,
        fontSize: isMobile ? 9.0 : 9.5,
        fontWeight: FontWeight.bold,
        fontFamily: 'Roboto',
        height: 1.15,
      );

      if (i == 0) {
        // Top vertex: centered above
        final tp = TextPainter(
          text: TextSpan(text: labels[i], style: textStyle),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          maxLines: 2,
        )..layout(maxWidth: size.width - 16.0);
        tp.paint(
          canvas,
          Offset(
            pt.dx - tp.width / 2.0,
            math.max(2.0, pt.dy - 8.0 - tp.height),
          ),
        );
      } else if (i == 3) {
        // Bottom vertex: centered below
        final tp = TextPainter(
          text: TextSpan(text: labels[i], style: textStyle),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          maxLines: 2,
        )..layout(maxWidth: size.width - 16.0);
        tp.paint(
          canvas,
          Offset(
            pt.dx - tp.width / 2.0,
            math.min(size.height - tp.height - 2.0, pt.dy + 8.0),
          ),
        );
      } else if (cosA > 0) {
        // Right vertices: left-aligned outside (pt.dx + 8) bounded to right edge
        final double anchorX = pt.dx + 8.0;
        final double maxW = math.max(44.0, size.width - anchorX - 4.0);
        final tp = TextPainter(
          text: TextSpan(text: labels[i], style: textStyle),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          maxLines: 2,
        )..layout(maxWidth: maxW);
        final double drawY = (pt.dy - tp.height / 2.0)
            .clamp(2.0, math.max(2.0, size.height - tp.height - 2.0))
            .toDouble();
        tp.paint(canvas, Offset(anchorX, drawY));
      } else {
        // Left vertices: right-aligned outside (pt.dx - 8) bounded to left edge
        final double anchorX = pt.dx - 8.0;
        final double maxW = math.max(44.0, anchorX - 4.0);
        final tp = TextPainter(
          text: TextSpan(text: labels[i], style: textStyle),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.right,
          maxLines: 2,
        )..layout(maxWidth: maxW);
        final double drawX = math.max(4.0, anchorX - tp.width);
        final double drawY = (pt.dy - tp.height / 2.0)
            .clamp(2.0, math.max(2.0, size.height - tp.height - 2.0))
            .toDouble();
        tp.paint(canvas, Offset(drawX, drawY));
      }
    }

    // T1 Polygon (Fresh = baseline ~0.85 across all axes)
    final t1Ratios = [0.88, 0.85, 0.86, 0.87, 0.90, 0.88];
    _drawPolygon(
      canvas,
      center,
      radius,
      t1Ratios,
      LabTheme.optimalGreen.withOpacity(0.25),
      LabTheme.optimalGreen,
    );

    // T3 Polygon (Degraded by drift deltas)
    final kLegRatio = (0.88 * (1.0 + (dKLeg / 100.0))).clamp(0.2, 1.0);
    final gctRatio = (0.86 * (1.0 - (dGct / 100.0))).clamp(0.2, 1.0);
    final vrRatio = (0.87 * (1.0 - (dVr / 100.0))).clamp(0.2, 1.0);
    final asymRatio = (0.90 * (1.0 - (dAsym / 5.0))).clamp(0.2, 1.0);
    final aeroRatio = (0.88 * (1.0 - (bfdi / 200.0))).clamp(0.2, 1.0);
    final flightRatio = (0.85 * (1.0 - (dGct / 150.0))).clamp(0.2, 1.0);

    final t3Ratios = [
      kLegRatio,
      flightRatio,
      gctRatio,
      vrRatio,
      asymRatio,
      aeroRatio,
    ];
    _drawPolygon(
      canvas,
      center,
      radius,
      t3Ratios,
      LabTheme.actionRed.withOpacity(0.3),
      LabTheme.actionRed,
    );

    // Highlight T1 and T3 vertices on hovered spoke
    if (hoveredAxis != null && hoveredAxis! >= 0 && hoveredAxis! < numAxes) {
      final angle = -math.pi / 2 + (hoveredAxis! * angleStep);
      final pT1 = Offset(
        center.dx + (radius * t1Ratios[hoveredAxis!]) * math.cos(angle),
        center.dy + (radius * t1Ratios[hoveredAxis!]) * math.sin(angle),
      );
      final pT3 = Offset(
        center.dx + (radius * t3Ratios[hoveredAxis!]) * math.cos(angle),
        center.dy + (radius * t3Ratios[hoveredAxis!]) * math.sin(angle),
      );
      for (final (pt, col) in [
        (pT1, LabTheme.optimalGreen),
        (pT3, LabTheme.actionRed),
      ]) {
        canvas.drawCircle(pt, 7.0, Paint()..color = col.withOpacity(0.3));
        canvas.drawCircle(pt, 4.2, Paint()..color = col);
        canvas.drawCircle(
          pt,
          4.2,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
  }

  void _drawPolygon(
    Canvas canvas,
    Offset center,
    double maxR,
    List<double> ratios,
    Color fill,
    Color stroke,
  ) {
    const numAxes = 6;
    const angleStep = (2 * math.pi) / numAxes;
    final path = Path();

    for (int i = 0; i < numAxes; i++) {
      final r = maxR * ratios[i];
      final angle = -math.pi / 2 + (i * angleStep);
      final pt = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..color = fill
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      oldDelegate.dKLeg != dKLeg ||
      oldDelegate.dGct != dGct ||
      oldDelegate.dVr != dVr ||
      oldDelegate.dAsym != dAsym ||
      oldDelegate.bfdi != bfdi ||
      oldDelegate.isIt != isIt ||
      oldDelegate.isMobile != isMobile ||
      oldDelegate.hoveredAxis != hoveredAxis;
}
