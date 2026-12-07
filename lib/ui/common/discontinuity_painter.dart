import 'package:flutter/material.dart';

import '../theme/lab_theme.dart';

/// Paints a crisp 3.5 px dark break channel flanked by paired 1.1 px dashed lines (`║`)
/// across Charts 1, 3, 4, and 5 to mark excluded-lap discontinuities uniformly.
void paintDiscontinuityDivider(
  Canvas canvas, {
  required double x,
  required double topY,
  required double bottomY,
  Color? lineColor,
  Color? gapFillColor,
}) {
  if (bottomY <= topY) return;

  const double channelWidth = 3.5;
  const double halfGap = channelWidth / 2.0;

  canvas.drawRect(
    Rect.fromLTRB(x - halfGap, topY, x + halfGap, bottomY),
    Paint()..color = gapFillColor ?? LabTheme.background.withOpacity(0.85),
  );

  final strokePaint = Paint()
    ..color = lineColor ?? LabTheme.textSecondary.withOpacity(0.48)
    ..strokeWidth = 1.1;

  const double dash = 4.0;
  const double gap = 3.0;
  for (final lineX in [x - halfGap, x + halfGap]) {
    double y = topY;
    while (y < bottomY) {
      final yEnd = y + dash < bottomY ? y + dash : bottomY;
      canvas.drawLine(Offset(lineX, y), Offset(lineX, yEnd), strokePaint);
      y += dash + gap;
    }
  }
}

/// Paints subtle -45° diagonal hatch lines inside [rect] for excluded laps
/// on `LapEditorTrack`.
void paintDiagonalHatch(
  Canvas canvas,
  Rect rect, {
  Color? color,
  double spacing = 7.0,
}) {
  if (rect.width <= 0.5 || rect.height <= 0.5) return;

  canvas.save();
  canvas.clipRect(rect);

  final hatchPaint = Paint()
    ..color = color ?? LabTheme.textMuted.withOpacity(0.24)
    ..strokeWidth = 1.0;

  final double h = rect.height;
  for (double startX = rect.left - h;
      startX <= rect.right + h;
      startX += spacing) {
    canvas.drawLine(
      Offset(startX, rect.bottom),
      Offset(startX + h, rect.top),
      hatchPaint,
    );
  }

  canvas.restore();
}
