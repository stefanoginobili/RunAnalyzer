import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/sample_point.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/discontinuity_painter.dart';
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
            SizedBox(
              height: 220,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return RepaintBoundary(
                    child: CustomPaint(
                      size: Size(constraints.maxWidth, 220),
                      painter: _DecouplingPainter(
                        steadySamples: steady,
                        ef1: ef1,
                        ef2: ef2,
                      ),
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

    double xFor(int idx) => 20.0 + (idx / (n - 1)) * math.max(1.0, w - 40.0);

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
          paintDiscontinuityDivider(
            canvas,
            x: xDiv,
            topY: 16.0,
            bottomY: h - 22.0,
          );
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
      double lastRightX = -100.0;
      for (final (lapIdx, x0, x1) in boutSpans) {
        final tp = TextPainter(
          text: TextSpan(text: 'L$lapIdx', style: tagStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        final centerX = 0.5 * (x0 + x1) - tp.width / 2.0;
        final double drawX = centerX
            .clamp(20.0, math.max(20.0, w - 20.0 - tp.width))
            .toDouble();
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
      final normY = (val - minEf) / rangeEf;
      final y = (h - 25) - normY * (h - 50);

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

    // Global OLS linear regression drift trendline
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

        final startY = (h - 25) - ((startVal - minEf) / rangeEf) * (h - 50);
        final endY = (h - 25) - ((endVal - minEf) / rangeEf) * (h - 50);

        final trendPaint = Paint()
          ..color = LabTheme.monitorAmber
          ..strokeWidth = 1.8
          ..style = PaintingStyle.stroke;
        canvas.drawLine(Offset(20, startY), Offset(w - 20, endY), trendPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DecouplingPainter oldDelegate) {
    return oldDelegate.steadySamples != steadySamples ||
        oldDelegate.steadySamples.length != steadySamples.length ||
        oldDelegate.ef1 != ef1 ||
        oldDelegate.ef2 != ef2;
  }
}
