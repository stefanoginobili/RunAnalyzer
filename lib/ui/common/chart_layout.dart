import 'dart:math' as math;

/// Immutable bar-chart geometry computed by [computeAdaptiveBarLayout] for
/// Charts 3 and 4 so every split renders without late-run clipping.
class AdaptiveBarLayout {
  final double sideMargin;
  final double barWidth;
  final double gap;
  final double canvasWidth;
  final bool needsScroll;

  const AdaptiveBarLayout({
    required this.sideMargin,
    required this.barWidth,
    required this.gap,
    required this.canvasWidth,
    required this.needsScroll,
  });

  double get pitch => barWidth + gap;
}

/// Computes two-tier adaptive bar geometry:
/// 1. Fit-to-width when all [count] bars satisfy legible minimum pitch.
/// 2. Horizontal scroll mode (`scrollBarWidth = 10.0`, `scrollGap = 3.0`,
///    `pitch = 13.0 >= 12.0`) when [count] splits exceed [viewportWidth].
AdaptiveBarLayout computeAdaptiveBarLayout({
  required int count,
  required double viewportWidth,
  required bool isMobile,
  double desktopSideMargin = 24.0,
  bool hasDiscontinuities = false,
}) {
  final double sideMargin = isMobile ? 14.0 : desktopSideMargin;
  if (count <= 0) {
    return AdaptiveBarLayout(
      sideMargin: sideMargin,
      barWidth: 0.0,
      gap: 0.0,
      canvasWidth: math.max(0.0, viewportWidth),
      needsScroll: false,
    );
  }

  const double minBarWidth = 7.0;
  const double fitMinBarWidth = 9.5;
  const double scrollBarWidth = 10.0;
  final double scrollGap = hasDiscontinuities ? 6.0 : 3.0;

  final double baseFitGap = isMobile ? (count > 12 ? 2.5 : 4.0) : 4.0;
  final double fitGap =
      hasDiscontinuities ? math.max(6.0, baseFitGap) : baseFitGap;
  final double minRequired =
      2.0 * sideMargin + count * fitMinBarWidth + math.max(0, count - 1) * fitGap;

  if (minRequired <= viewportWidth) {
    final double usable = math.max(
      0.0,
      viewportWidth - 2.0 * sideMargin - math.max(0, count - 1) * fitGap,
    );
    final double barWidth = math.max(minBarWidth, usable / count);
    final double requiredCanvas =
        2.0 * sideMargin + count * barWidth + math.max(0, count - 1) * fitGap;
    return AdaptiveBarLayout(
      sideMargin: sideMargin,
      barWidth: barWidth,
      gap: fitGap,
      canvasWidth: math.max(viewportWidth, requiredCanvas),
      needsScroll: false,
    );
  }

  final double canvasWidth = math.max(
    viewportWidth,
    2.0 * sideMargin +
        count * scrollBarWidth +
        math.max(0, count - 1) * scrollGap,
  );
  return AdaptiveBarLayout(
    sideMargin: sideMargin,
    barWidth: scrollBarWidth,
    gap: scrollGap,
    canvasWidth: canvasWidth,
    needsScroll: true,
  );
}

/// Zoom-aware discrete bar projection shared by Charts 3 and 4 (`1.0×`–`10.0×`).
class ZoomedBarProjection {
  final AdaptiveBarLayout layout;
  final double canvasWidth;
  final double shiftPx;
  final bool isZoomed;

  const ZoomedBarProjection({
    required this.layout,
    required this.canvasWidth,
    required this.shiftPx,
    required this.isZoomed,
  });

  double barLeft(int index) =>
      layout.sideMargin + index * layout.pitch - shiftPx;

  int hitTestBar(double localDx, int count) {
    if (count <= 0) return 0;
    final virtualDx = localDx + shiftPx;
    final raw =
        ((virtualDx - layout.sideMargin) / math.max(1.0, layout.pitch)).floor();
    return raw.clamp(0, count - 1);
  }
}

ZoomedBarProjection computeZoomedBarProjection({
  required AdaptiveBarLayout baseLayout,
  required int count,
  required double viewportWidth,
  required double zoom,
  required double viewStart,
  bool hasDiscontinuities = false,
}) {
  if (zoom <= 1.0001 || count <= 0 || viewportWidth <= 0.0) {
    return ZoomedBarProjection(
      layout: baseLayout,
      canvasWidth: baseLayout.canvasWidth,
      shiftPx: 0.0,
      isZoomed: false,
    );
  }
  final virtualTotalW = viewportWidth * zoom;
  final sideMargin = baseLayout.sideMargin;
  final double maxGap = hasDiscontinuities ? 16.0 : 12.0;
  final gap = math.min(baseLayout.gap * zoom, maxGap);
  final usable = math.max(10.0, virtualTotalW - 2.0 * sideMargin);
  final barWidth =
      math.max(2.0, (usable - math.max(0, count - 1) * gap) / count);
  final shiftPx = viewStart * virtualTotalW;
  return ZoomedBarProjection(
    layout: AdaptiveBarLayout(
      sideMargin: sideMargin,
      barWidth: barWidth,
      gap: gap,
      canvasWidth: virtualTotalW,
      needsScroll: false,
    ),
    canvasWidth: viewportWidth,
    shiftPx: shiftPx,
    isZoomed: true,
  );
}
