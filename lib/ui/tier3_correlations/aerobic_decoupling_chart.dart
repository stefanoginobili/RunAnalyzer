import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/sample_point.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/section_card.dart';
import '../theme/lab_theme.dart';

class AerobicDecouplingChart extends StatelessWidget {
  final AnalyzedActivity activity;
  final AppLocale locale;

  const AerobicDecouplingChart({
    super.key,
    required this.activity,
    this.locale = AppLocale.en,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(locale);
    final isIt = s.isIt;
    final steady = activity.steadyCardioSamples;
    final paHr = activity.aerobicDecouplingPaHrPercent ?? 0.0;
    final ef1 = activity.efGapHalf1 ?? 0.0;
    final ef2 = activity.efGapHalf2 ?? 0.0;
    final guide = const ChartReadingGuideBuilder().buildGuide(
      chartId: 'chart5_decoupling',
      profile: activity.profile,
      runType: activity.sessionRunType,
      locale: locale,
      isHillyCourse: activity.isHillyCourse,
    );

    final bool showGateBypassed = activity.effectiveWarmupGateSec <= 1.0;
    final bool showGateScaled = !showGateBypassed &&
        activity.trimRange != null &&
        activity.trimRange!.startActiveSec > 0.0;
    final bool showTrimQualifiers = showGateBypassed ||
        showGateScaled ||
        activity.isWorkBoutDecoupling ||
        activity.isShortDecouplingWindow;

    return SectionCard(
      title: s.chart5Title,
      subtitle: s.chart5Subtitle,
      tierBadge: 'TIER 3 • CHART 5',
      readingGuide: guide,
      locale: locale,
      trailing: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Pa:Hr ${isIt ? 'Disaccoppiamento' : 'Decoupling'}: ${paHr.toStringAsFixed(1)}%',
            style: TextStyle(
              color: paHr < 3.5 ? LabTheme.optimalGreen : (paHr <= 5.5 ? LabTheme.monitorAmber : LabTheme.actionRed),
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
          if (showTrimQualifiers) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (showGateBypassed)
                  _qualifierBadge(
                    label: s.trimGateBypassedBadge,
                    color: LabTheme.primaryCyan,
                    icon: Icons.verified,
                  ),
                if (showGateScaled)
                  _qualifierBadge(
                    label: s.trimGateScaledBadge(
                      (activity.effectiveWarmupGateSec / 60.0).toStringAsFixed(1),
                    ),
                    color: LabTheme.primaryCyan,
                    icon: Icons.tune,
                  ),
                if (activity.isWorkBoutDecoupling)
                  _qualifierBadge(
                    label: s.trimWorkBoutDecouplingBadge,
                    color: LabTheme.optimalGreen,
                    icon: Icons.bolt,
                  ),
                if (activity.isShortDecouplingWindow)
                  _qualifierBadge(
                    label: s.trimShortWindowBadge,
                    color: LabTheme.monitorAmber,
                    icon: Icons.schedule,
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            height: 220,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return RepaintBoundary(
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, 220),
                    painter: _DecouplingPainter(steadySamples: steady, ef1: ef1, ef2: ef2),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 6,
            children: [
              _legendDot(LabTheme.optimalGreen, isIt ? 'Media Prima Meta (H1)' : 'Half 1 Mean (H1)'),
              _legendDot(LabTheme.actionRed, isIt ? 'Media Seconda Meta (H2)' : 'Half 2 Mean (H2)'),
              _legendDot(LabTheme.primaryCyan, isIt ? 'Traccia Rolling EF_GAP' : 'Rolling EF_GAP Trace'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _qualifierBadge({
    required String label,
    required Color color,
    required IconData icon,
  }) {
    return Container(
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

  _DecouplingPainter({
    required this.steadySamples,
    required this.ef1,
    required this.ef2,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final n = steadySamples.length;
    if (n < 2) return;

    // Background Grid
    final gridPaint = Paint()
      ..color = LabTheme.border.withOpacity(0.3)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 4; i++) {
      final y = (h / 5) * i;
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }

    final efVals = steadySamples.map((s) => s.smoothedEfGap ?? s.efficiencyFactorGap).whereType<double>().toList();
    if (efVals.isEmpty) return;

    final minEf = math.min(ef1 > 0 ? ef1 : 1.0, math.min(ef2 > 0 ? ef2 : 1.0, efVals.reduce(math.min))) * 0.92;
    final maxEf = math.max(ef1, math.max(ef2, efVals.reduce(math.max))) * 1.08;
    final rangeEf = math.max(0.1, maxEf - minEf);

    // Shaded H1 vs H2 horizontal reference lines
    final midX = w / 2.0;
    if (ef1 > 0) {
      final y1 = (h - 25) - ((ef1 - minEf) / rangeEf) * (h - 50);
      final p1 = Paint()
        ..color = LabTheme.optimalGreen.withOpacity(0.6)
        ..strokeWidth = 1.5;
      canvas.drawLine(Offset(20, y1), Offset(midX - 10, y1), p1);
    }
    if (ef2 > 0) {
      final y2 = (h - 25) - ((ef2 - minEf) / rangeEf) * (h - 50);
      final p2 = Paint()
        ..color = LabTheme.actionRed.withOpacity(0.6)
        ..strokeWidth = 1.5;
      canvas.drawLine(Offset(midX + 10, y2), Offset(w - 20, y2), p2);
    }

    // Midpoint divider line
    canvas.drawLine(
      Offset(midX, 10),
      Offset(midX, h - 20),
      Paint()..color = LabTheme.border..strokeWidth = 1.0,
    );

    // Continuous rolling EF trace
    final tracePath = Path();
    bool started = false;
    for (int i = 0; i < n; i++) {
      final val = steadySamples[i].smoothedEfGap ?? steadySamples[i].efficiencyFactorGap;
      if (val == null) continue;

      final x = 20 + (i / (n - 1)) * (w - 40);
      final normY = (val - minEf) / rangeEf;
      final y = (h - 25) - normY * (h - 50);

      if (!started) {
        tracePath.moveTo(x, y);
        started = true;
      } else {
        tracePath.lineTo(x, y);
      }
    }

    final tracePaint = Paint()
      ..color = LabTheme.primaryCyan
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawPath(tracePath, tracePaint);

    // OLS linear regression drift trendline
    double sumX = 0;
    double sumY = 0;
    double sumXY = 0;
    double sumXX = 0;
    int count = 0;
    for (int i = 0; i < n; i++) {
      final val = steadySamples[i].smoothedEfGap ?? steadySamples[i].efficiencyFactorGap;
      if (val != null) {
        sumX += i;
        sumY += val;
        sumXY += i * val;
        sumXX += i * i;
        count++;
      }
    }
    if (count > 2) {
      final slope = (count * sumXY - sumX * sumY) / (count * sumXX - sumX * sumX);
      final intercept = (sumY - slope * sumX) / count;

      final startVal = intercept;
      final endVal = slope * (n - 1) + intercept;

      final startY = (h - 25) - ((startVal - minEf) / rangeEf) * (h - 50);
      final endY = (h - 25) - ((endVal - minEf) / rangeEf) * (h - 50);

      final trendPaint = Paint()
        ..color = LabTheme.monitorAmber
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke;
      canvas.drawLine(Offset(20, startY), Offset(w - 20, endY), trendPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DecouplingPainter oldDelegate) {
    return oldDelegate.steadySamples != steadySamples ||
        oldDelegate.ef1 != ef1 ||
        oldDelegate.ef2 != ef2;
  }
}
