import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/split_summary.dart';
import '../theme/lab_theme.dart';
import 'chart_layout.dart';

/// Paints collision-free X-axis `L*` lap labels for Charts 3 & 4 while
/// strictly preserving both the first (`0`) and last (`n - 1`) lap anchors.
void paintAdaptiveLapLabels({
  required Canvas canvas,
  required Size size,
  required List<SplitSummary> splits,
  required AdaptiveBarLayout layout,
  required double yOffset,
  double minClearance = 5.0,
  double xOffset = 0.0,
  bool isZoomed = false,
}) {
  final n = splits.length;
  if (n == 0) return;

  const labelStyle = TextStyle(
    color: LabTheme.textMuted,
    fontSize: 9.0,
    fontWeight: FontWeight.w600,
    fontFamily: 'Roboto',
  );

  String labelFor(SplitSummary s) {
    final lapNum = s.originalLapIndex ?? s.splitIndex;
    return 'L$lapNum';
  }

  TextPainter layoutLabel(String text) => TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();

  double centerXFor(int i) =>
      xOffset + layout.sideMargin + i * layout.pitch + (layout.barWidth / 2.0);

  if (n == 1) {
    final tp = layoutLabel(labelFor(splits.first));
    final rawX = centerXFor(0) - tp.width / 2.0;
    final drawX = isZoomed
        ? rawX
        : rawX
            .clamp(
              layout.sideMargin,
              math.max(
                layout.sideMargin,
                size.width - layout.sideMargin - tp.width,
              ),
            )
            .toDouble();
    if (!isZoomed || (drawX + tp.width >= 0.0 && drawX <= size.width)) {
      tp.paint(canvas, Offset(drawX, yOffset));
    }
    return;
  }

  final lastTp = layoutLabel(labelFor(splits.last));
  final double maxLastX =
      math.max(layout.sideMargin, size.width - layout.sideMargin - lastTp.width);
  final double rawLastDrawX = centerXFor(n - 1) - lastTp.width / 2.0;
  final double lastDrawX = isZoomed
      ? rawLastDrawX
      : rawLastDrawX.clamp(layout.sideMargin, maxLastX).toDouble();

  double lastRightX = -100000.0;
  for (int i = 0; i < n - 1; i++) {
    final tp = layoutLabel(labelFor(splits[i]));
    double drawX = centerXFor(i) - (tp.width / 2.0);
    if (i == 0 && !isZoomed) {
      drawX = math.max(layout.sideMargin, drawX);
    }
    if (isZoomed && (drawX + tp.width < -12.0 || drawX > size.width + 12.0)) {
      continue;
    }
    final bool clearsLeft = drawX >= lastRightX + minClearance;
    final bool clearsLast = drawX + tp.width + minClearance <= lastDrawX;
    if (clearsLeft && clearsLast) {
      tp.paint(canvas, Offset(drawX, yOffset));
      lastRightX = drawX + tp.width;
    }
  }

  if (!isZoomed ||
      (lastDrawX + lastTp.width >= 0.0 && lastDrawX <= size.width)) {
    lastTp.paint(canvas, Offset(lastDrawX, yOffset));
  }
}
