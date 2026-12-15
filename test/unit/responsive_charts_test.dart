import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/domain/models/explorer_metric.dart';
import 'package:run_analyzer/domain/services/explorer_track_service.dart';
import 'package:run_analyzer/ui/common/chart_layout.dart';

void main() {
  const explorerService = ExplorerTrackService();

  group('TASK-30 / TASK-31 / TASK-67: Responsive Chart Math & Y-Axis Invariants', () {
    test('Chart 1 Y-axis puts faster pace on top for inverted tracks (pace, gap) and max-on-top for all 12 non-inverted tracks', () {
      // Inverted pace & gap: lower sec/km (faster) must be on top, higher sec/km (slower) on bottom
      for (final invertedTrack in [ExplorerMetric.pace, ExplorerMetric.gap]) {
        final top = explorerService.formatAxisTick(invertedTrack, 255.0);
        final bot = explorerService.formatAxisTick(invertedTrack, 315.0);
        expect(top, equals('4:15'));
        expect(bot, equals('5:15'));
        expect(top, isNot(equals('5:15')));
      }

      // All 12 non-inverted tracks must place max on top and min on bottom
      final nonInvertedTracks =
          ExplorerMetric.values.where((m) => !m.isInvertedAxis).toList();
      expect(nonInvertedTracks.length, equals(12));

      for (final track in nonInvertedTracks) {
        final bounds = explorerService.computeAxisBounds(track, [120.4, 182.7]);
        final topVal = bounds.isInverted ? bounds.min : bounds.max;
        final botVal = bounds.isInverted ? bounds.max : bounds.min;
        expect(
          topVal,
          greaterThan(botVal),
          reason: 'Counter-test: top bound must exceed bottom bound for $track',
        );
        expect(
          explorerService.formatAxisTick(track, topVal),
          isNotEmpty,
        );
      }
    });

    test('Counter-Test: Chart 1 gctBalance expands bounds to include [49.5, 50.5] and 50.0% symmetry reference', () {
      // Purely left-biased session (> 50%) must still include 49.5..50.0
      final leftBiased = explorerService.computeAxisBounds(
        ExplorerMetric.gctBalance,
        [51.2, 51.8, 52.4],
      );
      expect(leftBiased.min, equals(49.5));
      expect(leftBiased.max, equals(52.4));
      expect(leftBiased.showSymmetryRef50, isTrue);
      expect(50.0, greaterThan(leftBiased.min));
      expect(50.0, lessThan(leftBiased.max));

      // Normalized Y position of 50.0% is strictly inside (0, 1) — never pinned to bottom edge
      final normY50 = (50.0 - leftBiased.min) / leftBiased.range;
      expect(normY50, greaterThan(0.10));
      expect(normY50, lessThan(0.90));

      // Purely right-biased session (< 50%) must expand max to at least 50.5
      final rightBiased = explorerService.computeAxisBounds(
        ExplorerMetric.gctBalance,
        [48.1, 48.6, 49.0],
      );
      expect(rightBiased.min, equals(48.1));
      expect(rightBiased.max, equals(50.5));
      expect(rightBiased.showSymmetryRef50, isTrue);
      expect(50.0, greaterThan(rightBiased.min));
      expect(50.0, lessThan(rightBiased.max));

      // Non-gctBalance tracks do not expand to [49.5, 50.5]
      final hrBounds = explorerService.computeAxisBounds(
        ExplorerMetric.heartRate,
        [142.0, 168.0],
      );
      expect(hrBounds.min, equals(142.0));
      expect(hrBounds.max, equals(168.0));
      expect(hrBounds.showSymmetryRef50, isFalse);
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
