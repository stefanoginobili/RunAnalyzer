import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/ui/common/chart_layout.dart';
import 'package:run_analyzer/ui/tier2_timeseries/synchronized_explorer_chart.dart';

void main() {
  group('TASK-30 / TASK-31: Sprint 6 Responsive Chart Math & Y-Axis Invariants', () {
    test('Chart 1 primary Y-axis puts faster pace on top for paceGap and max-on-top for all 6 non-pace tracks', () {
      // paceGap: lower sec/km (faster) must be on top, higher sec/km (slower) on bottom
      final (paceTop, paceBot) = formatExplorerPrimaryAxisLabels(
        ExplorerTrackType.paceGap,
        255.0, // 4:15 /km (faster)
        315.0, // 5:15 /km (slower)
      );
      expect(paceTop, equals('4:15'));
      expect(paceBot, equals('5:15'));
      expect(paceTop, isNot(equals('5:15')));

      // All 6 non-pace tracks must display maxPrimary on top and minPrimary on bottom
      final nonPaceTracks = ExplorerTrackType.values
          .where((t) => t != ExplorerTrackType.paceGap)
          .toList();
      expect(nonPaceTracks.length, equals(6));

      for (final track in nonPaceTracks) {
        final (top, bot) = formatExplorerPrimaryAxisLabels(track, 120.4, 182.7);
        expect(top, equals('182.7'), reason: 'Track $track must show max on top');
        expect(bot, equals('120.4'), reason: 'Track $track must show min on bottom');
        expect(
          double.parse(top),
          greaterThan(double.parse(bot)),
          reason: 'Counter-test: top label must numerically exceed bottom label for $track',
        );
      }
    });

    test('Counter-Test: Chart 1 gctBalance expands primary bounds to include 50.0% reference on shared scale', () {
      // Purely left-biased session (> 50%) must still include 49.5..50.0
      final leftBiased = computeExplorerPrimaryAxisBounds(
        ExplorerTrackType.gctBalance,
        [51.2, 51.8, 52.4],
      );
      expect(leftBiased.min, equals(49.5));
      expect(leftBiased.max, equals(52.4));
      expect(50.0, greaterThan(leftBiased.min));
      expect(50.0, lessThan(leftBiased.max));

      // Normalized Y position of 50.0% is strictly inside (0, 1) — never pinned to bottom edge
      final normY50 = (50.0 - leftBiased.min) / leftBiased.range;
      expect(normY50, greaterThan(0.10));
      expect(normY50, lessThan(0.90));

      // Purely right-biased session (< 50%) must expand max to at least 50.5
      final rightBiased = computeExplorerPrimaryAxisBounds(
        ExplorerTrackType.gctBalance,
        [48.1, 48.6, 49.0],
      );
      expect(rightBiased.min, equals(48.1));
      expect(rightBiased.max, equals(50.5));
      expect(50.0, greaterThan(rightBiased.min));
      expect(50.0, lessThan(rightBiased.max));

      // Non-gctBalance tracks do not expand to [49.5, 50.5]
      final hrBounds = computeExplorerPrimaryAxisBounds(
        ExplorerTrackType.heartRate,
        [142.0, 168.0],
      );
      expect(hrBounds.min, equals(142.0));
      expect(hrBounds.max, equals(168.0));
    });

    test('Charts 3 & 4 computeAdaptiveBarLayout activates scroll for 29 laps on 327px with zero clipping while 7 laps fits cleanly', () {
      // 29 laps on narrow portrait mobile (375 px -> ~327 px plot width)
      final mobile29 = computeAdaptiveBarLayout(
        count: 29,
        viewportWidth: 327.0,
        isMobile: true,
      );
      expect(mobile29.needsScroll, isTrue);
      expect(mobile29.barWidth, greaterThanOrEqualTo(7.0));
      expect(mobile29.pitch, greaterThanOrEqualTo(12.0));
      expect(mobile29.canvasWidth, greaterThan(327.0));
      final mobile29RightEdge =
          mobile29.sideMargin + 29 * mobile29.barWidth + 28 * mobile29.gap + mobile29.sideMargin;
      expect(mobile29RightEdge, lessThanOrEqualTo(mobile29.canvasWidth + 0.01));

      // 29 laps on 390 px mobile (~340 px plot width) also scrolls cleanly
      final mobile390 = computeAdaptiveBarLayout(
        count: 29,
        viewportWidth: 340.0,
        isMobile: true,
      );
      expect(mobile390.needsScroll, isTrue);
      final right390 =
          mobile390.sideMargin + 29 * mobile390.barWidth + 28 * mobile390.gap + mobile390.sideMargin;
      expect(right390, lessThanOrEqualTo(mobile390.canvasWidth + 0.01));

      // 7 laps on 327 px mobile fits without scrolling
      final mobile7 = computeAdaptiveBarLayout(
        count: 7,
        viewportWidth: 327.0,
        isMobile: true,
      );
      expect(mobile7.needsScroll, isFalse);
      expect(mobile7.canvasWidth, equals(327.0));
      expect(mobile7.barWidth, greaterThanOrEqualTo(7.0));
      final mobile7RightEdge =
          mobile7.sideMargin + 7 * mobile7.barWidth + 6 * mobile7.gap + mobile7.sideMargin;
      expect(mobile7RightEdge, lessThanOrEqualTo(mobile7.canvasWidth + 0.01));

      // 29 laps on desktop (1328 px plot width) fits without scrolling
      final desktop29 = computeAdaptiveBarLayout(
        count: 29,
        viewportWidth: 1328.0,
        isMobile: false,
        desktopSideMargin: 30.0,
      );
      expect(desktop29.needsScroll, isFalse);
      expect(desktop29.canvasWidth, equals(1328.0));
      final desktopRightEdge = desktop29.sideMargin +
          29 * desktop29.barWidth +
          28 * desktop29.gap +
          desktop29.sideMargin;
      expect(desktopRightEdge, lessThanOrEqualTo(desktop29.canvasWidth + 0.01));

      // Edge cases: count == 0 and count == 1 remain safe
      final empty = computeAdaptiveBarLayout(
        count: 0,
        viewportWidth: 327.0,
        isMobile: true,
      );
      expect(empty.needsScroll, isFalse);
      expect(empty.barWidth, equals(0.0));

      final single = computeAdaptiveBarLayout(
        count: 1,
        viewportWidth: 327.0,
        isMobile: true,
      );
      expect(single.needsScroll, isFalse);
      expect(
        single.sideMargin + single.barWidth + single.sideMargin,
        lessThanOrEqualTo(single.canvasWidth + 0.01),
      );

      // Sprint 7: Discontinuous laps enforce >= 6.0 px gap for double-line ║ dividers
      final discontinuous4 = computeAdaptiveBarLayout(
        count: 4,
        viewportWidth: 260.0,
        isMobile: true,
        hasDiscontinuities: true,
      );
      expect(discontinuous4.gap, greaterThanOrEqualTo(6.0));
    });
  });
}
