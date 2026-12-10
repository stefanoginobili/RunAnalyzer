import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/responsive.dart';
import '../common/section_card.dart';
import '../common/telemetry_unavailable_card.dart';
import '../theme/lab_theme.dart';

class FatigueDriftRadarChart extends StatelessWidget {
  final AnalyzedActivity activity;
  final AppLocale locale;

  const FatigueDriftRadarChart({
    super.key,
    required this.activity,
    this.locale = AppLocale.en,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(locale);
    final isIt = s.isIt;
    final isMobile = Responsive.isMobile(context);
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
              _deltaPill('Δk_leg', '${dKLeg.toStringAsFixed(1)}%', dKLeg >= -5.0),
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
          const SizedBox(height: 12),

          // Radar Polygon Canvas
          SizedBox(
            height: canvasHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return RepaintBoundary(
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, canvasHeight),
                    painter: _RadarPainter(
                      dKLeg: dKLeg,
                      dGct: dGct,
                      dVr: dVr,
                      dAsym: dAsym,
                      bfdi: bfdi,
                      isIt: isIt,
                      isMobile: isMobile,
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
    final textStyle = TextStyle(
      color: LabTheme.textMuted,
      fontSize: isMobile ? 9.0 : 9.5,
      fontWeight: FontWeight.bold,
      fontFamily: 'Roboto',
      height: 1.15,
    );
    final labels = isIt ? axisLabelsIt : axisLabelsEn;

    for (int i = 0; i < numAxes; i++) {
      final angle = -math.pi / 2 + (i * angleStep);
      final cosA = math.cos(angle);
      final pt = Offset(
        center.dx + radius * cosA,
        center.dy + radius * math.sin(angle),
      );
      canvas.drawLine(center, pt, gridPaint);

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
      oldDelegate.isMobile != isMobile;
}
