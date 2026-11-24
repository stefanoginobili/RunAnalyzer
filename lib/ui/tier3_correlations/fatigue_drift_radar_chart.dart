import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/section_card.dart';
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

    return SectionCard(
      title: s.chart7aTitle,
      subtitle: s.chart7aSubtitle,
      tierBadge: 'TIER 3 • CHART 7A',
      readingGuide: guide,
      locale: locale,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bfdi < 20 ? LabTheme.optimalGreenBg.withOpacity(0.4) : (bfdi < 45 ? LabTheme.monitorAmberBg.withOpacity(0.4) : LabTheme.actionRedBg.withOpacity(0.4)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: bfdi < 20 ? LabTheme.optimalGreen : (bfdi < 45 ? LabTheme.monitorAmber : LabTheme.actionRed)),
        ),
        child: Text(
          'BFDI: ${bfdi.toStringAsFixed(0)} / 100',
          style: TextStyle(
            color: bfdi < 20 ? LabTheme.optimalGreen : (bfdi < 45 ? LabTheme.monitorAmber : LabTheme.actionRed),
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Delta Pills Ribbon
          Wrap(
            spacing: 12,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _deltaPill('Δk_leg', '${dKLeg.toStringAsFixed(1)}%', dKLeg >= -5.0),
              _deltaPill('Δt_c', '${dGct >= 0 ? '+' : ''}${dGct.toStringAsFixed(1)}%', dGct <= 5.0),
              _deltaPill('ΔVR', '${dVr >= 0 ? '+' : ''}${dVr.toStringAsFixed(1)}%', dVr <= 5.0),
              _deltaPill('Δ|AI_GCT|', '${dAsym >= 0 ? '+' : ''}${dAsym.toStringAsFixed(2)}%', dAsym <= 0.4),
            ],
          ),
          const SizedBox(height: 12),

          // Radar Polygon Canvas
          SizedBox(
            height: 220,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return RepaintBoundary(
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, 220),
                    painter: _RadarPainter(
                      dKLeg: dKLeg,
                      dGct: dGct,
                      dVr: dVr,
                      dAsym: dAsym,
                      bfdi: bfdi,
                      isIt: isIt,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendDot(LabTheme.optimalGreen, isIt ? 'T1: Poligono Inizio Corsa (Fresco)' : 'T1: Early Run Fresh Polygon'),
              const SizedBox(width: 18),
              _legendDot(LabTheme.actionRed, isIt ? 'T3: Poligono Fine Corsa (Affaticato)' : 'T3: Late Run Fatigued Polygon'),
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
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _legendDot(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(color: LabTheme.textSecondary, fontSize: 11)),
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
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 28;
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
        final pt = Offset(center.dx + r * math.cos(angle), center.dy + r * math.sin(angle));
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      path.close();
      canvas.drawPath(path, gridPaint);
    }

    // Draw axes and labels
    const textStyle = TextStyle(color: LabTheme.textMuted, fontSize: 9.5, fontWeight: FontWeight.bold, fontFamily: 'Roboto');
    for (int i = 0; i < numAxes; i++) {
      final angle = -math.pi / 2 + (i * angleStep);
      final pt = Offset(center.dx + radius * math.cos(angle), center.dy + radius * math.sin(angle));
      canvas.drawLine(center, pt, gridPaint);

      final labelPt = Offset(center.dx + (radius + 16) * math.cos(angle), center.dy + (radius + 16) * math.sin(angle));
      final labels = isIt ? axisLabelsIt : axisLabelsEn;
      final tp = TextPainter(text: TextSpan(text: labels[i], style: textStyle), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(labelPt.dx - tp.width / 2, labelPt.dy - tp.height / 2));
    }

    // T1 Polygon (Fresh = baseline ~0.85 across all axes)
    final t1Ratios = [0.88, 0.85, 0.86, 0.87, 0.90, 0.88];
    _drawPolygon(canvas, center, radius, t1Ratios, LabTheme.optimalGreen.withOpacity(0.25), LabTheme.optimalGreen);

    // T3 Polygon (Degraded by drift deltas)
    final kLegRatio = (0.88 * (1.0 + (dKLeg / 100.0))).clamp(0.2, 1.0);
    final gctRatio = (0.86 * (1.0 - (dGct / 100.0))).clamp(0.2, 1.0);
    final vrRatio = (0.87 * (1.0 - (dVr / 100.0))).clamp(0.2, 1.0);
    final asymRatio = (0.90 * (1.0 - (dAsym / 5.0))).clamp(0.2, 1.0);
    final aeroRatio = (0.88 * (1.0 - (bfdi / 200.0))).clamp(0.2, 1.0);
    final flightRatio = (0.85 * (1.0 - (dGct / 150.0))).clamp(0.2, 1.0);

    final t3Ratios = [kLegRatio, flightRatio, gctRatio, vrRatio, asymRatio, aeroRatio];
    _drawPolygon(canvas, center, radius, t3Ratios, LabTheme.actionRed.withOpacity(0.3), LabTheme.actionRed);
  }

  void _drawPolygon(Canvas canvas, Offset center, double maxR, List<double> ratios, Color fill, Color stroke) {
    const numAxes = 6;
    const angleStep = (2 * math.pi) / numAxes;
    final path = Path();

    for (int i = 0; i < numAxes; i++) {
      final r = maxR * ratios[i];
      final angle = -math.pi / 2 + (i * angleStep);
      final pt = Offset(center.dx + r * math.cos(angle), center.dy + r * math.sin(angle));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();

    canvas.drawPath(path, Paint()..color = fill..style = PaintingStyle.fill);
    canvas.drawPath(path, Paint()..color = stroke..style = PaintingStyle.stroke..strokeWidth = 2.0);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) => true;
}
