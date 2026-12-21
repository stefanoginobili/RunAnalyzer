import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier2_timeseries/synchronized_explorer_chart.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/map_tile_provider.dart';

class _SingleLapFakeIngestor extends ActivityIngestor {
  final RawFitActivity raw;
  const _SingleLapFakeIngestor(this.raw);

  @override
  RawFitActivity ingestBytes(Uint8List bytes, {String fileName = 'single.fit'}) =>
      raw;
}

RawFitActivity _buildSingleLapIndoorActivity() {
  final start = DateTime.utc(2026, 12, 20, 8, 0, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int i = 0; i < 60; i++) {
    const v = 3.2;
    if (i > 0) dist += v;
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: i)),
      latitudeDeg: null,
      longitudeDeg: null,
      distanceM: dist,
      speedMs: v,
      altitudeM: 100.0 + (i % 5) * 0.2,
      heartRateBpm: 146.0 + (i % 4),
      cadenceSpm: 174.0,
      powerWatts: 255.0,
      stanceTimeMs: 245.0,
      verticalOscillationMm: 82.0,
      stepLengthMm: 1100.0,
    ));
  }
  return RawFitActivity(
    fileName: 'single_lap_indoor.fit',
    fileSizeBytes: 512,
    parsedAt: start,
    records: records,
    laps: [
      RawLap(
        lapIndex: 1,
        startTime: start,
        endTime: start.add(const Duration(seconds: 59)),
        totalElapsedTimeSec: 59.0,
        totalTimerTimeSec: 59.0,
        totalDistanceM: dist,
        intensity: 0,
      ),
    ],
  );
}

void main() {
  group('v1.15.1 Quick UX Enhancement: Tier 2 Direct Lap Inspector Access', () {
    late Uint8List thresholdZipBytes;
    late Uint8List longRunZipBytes;

    setUpAll(() {
      thresholdZipBytes =
          File('test/fixtures/25271317917.zip').readAsBytesSync();
      longRunZipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    });

    Future<AppController> createController({
      required Uint8List bytes,
      required String fileName,
      AppLocale locale = AppLocale.en,
      ActivityIngestor? ingestor,
    }) async {
      final controller = AppController(
        storage: InMemoryStorageAdapter(),
        activityIngestor: ingestor ?? const ActivityIngestor(),
      );
      await controller.initialize(systemLanguageCode: locale.code);
      controller.ingestAndAnalyzeBytes(bytes, fileName);
      if (controller.locale != locale) {
        await controller.setLocale(locale);
      }
      controller.setExpandedTier(DashboardTier.tier2);
      return controller;
    }

    Future<List<FlutterErrorDetails>> pumpDashboard(
      WidgetTester tester, {
      required Size viewport,
      required AppController controller,
    }) async {
      final errors = <FlutterErrorDetails>[];
      final oldOnError = FlutterError.onError;
      FlutterError.onError = errors.add;

      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      try {
        await tester.pumpWidget(
          LapMapTileProviderScope(
            tileBuilder: offlineProceduralMapTileBuilder,
            child: MaterialApp(
              key: ValueKey(
                '${controller.locale.code}_${viewport.width}x${viewport.height}_${controller.analyzedActivity?.rawActivity.fileName}',
              ),
              debugShowCheckedModeBanner: false,
              theme: LabTheme.darkTheme,
              home: DashboardScreen(controller: controller),
            ),
          ),
        );
        await tester.pumpAndSettle();
      } finally {
        FlutterError.onError = oldOnError;
      }
      return errors;
    }

    Future<void> scrollToChart1(WidgetTester tester) async {
      final chartCardFinder = find.byType(SynchronizedExplorerChart);
      final scrollFinder =
          find.byKey(const ValueKey('dashboard_main_scroll_view'));
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('chart1_touch_scrub_area')),
        240.0,
        scrollable: find.descendant(
          of: scrollFinder,
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.pumpAndSettle();
      // Align the top of SynchronizedExplorerChart (chips + readout + canvas)
      // cleanly inside the scrollable viewport below TopControlBar.
      await Scrollable.ensureVisible(
        tester.element(chartCardFinder),
        alignment: 0.05,
        duration: Duration.zero,
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'Desktop (1440x900): direct canvas click opens Lap Inspector on clicked lap and preserves scroll offset',
      (tester) async {
        final ctrl = await createController(
          bytes: longRunZipBytes,
          fileName: '24915433799.zip',
        );
        final errors = await pumpDashboard(
          tester,
          viewport: const Size(1440, 900),
          controller: ctrl,
        );
        expect(errors, isEmpty);

        await scrollToChart1(tester);
        final scrollFinder =
            find.byKey(const ValueKey('dashboard_main_scroll_view'));
        final scrollState = tester.state<ScrollableState>(
          find
              .descendant(
                of: scrollFinder,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        final offsetBefore = scrollState.position.pixels;
        expect(offsetBefore, greaterThan(0.0));

        expect(find.byKey(const ValueKey('chart1_desktop_inspect_hint')),
            findsOneWidget);
        expect(ctrl.isLapInspectorOpen, isFalse);

        final canvasFinder =
            find.byKey(const ValueKey('chart1_touch_scrub_area'));
        final rect = tester.getRect(canvasFinder);
        final active = ctrl.analyzedActivity!.activeSamples;

        // Click near 25% of the chart width
        const frac = 0.25;
        final expectedIdx = (frac * (active.length - 1)).round();
        final expectedLap = active[expectedIdx].lapIndex;

        await tester.tapAt(Offset(rect.left + rect.width * frac, rect.center.dy));
        await tester.pumpAndSettle();

        expect(ctrl.isLapInspectorOpen, isTrue);
        expect(ctrl.inspectedLapIndex, expectedLap);
        expect(find.byKey(const ValueKey('lap_inspector_desktop_drawer')),
            findsOneWidget);
        // US-43: Dashboard scroll position stays anchored
        expect(scrollState.position.pixels, closeTo(offsetBefore, 1.0));
      },
    );

    testWidgets(
      'Desktop (1440x900): horizontal drag at 1.0x and zoomed >1.0x never opens inspector; zoomed click maps via viewport',
      (tester) async {
        final ctrl = await createController(
          bytes: longRunZipBytes,
          fileName: '24915433799.zip',
        );
        final errors = await pumpDashboard(
          tester,
          viewport: const Size(1440, 900),
          controller: ctrl,
        );
        expect(errors, isEmpty);

        await scrollToChart1(tester);
        final canvasFinder =
            find.byKey(const ValueKey('chart1_touch_scrub_area'));

        // Horizontal drag at 1.0x scrubs only (must not open inspector)
        await tester.drag(canvasFinder, const Offset(120, 0));
        await tester.pumpAndSettle();
        expect(ctrl.isLapInspectorOpen, isFalse);

        // Zoom in twice (1.0x -> 1.5x -> 2.25x centered on middle)
        final zoomInBtn = find.byKey(const ValueKey('chart1_zoom_in_btn'));
        await Scrollable.ensureVisible(
          tester.element(zoomInBtn),
          alignment: 0.85,
          duration: Duration.zero,
        );
        await tester.pumpAndSettle();
        await tester.tap(zoomInBtn);
        await tester.pumpAndSettle();
        await tester.tap(zoomInBtn);
        await tester.pumpAndSettle();

        // Horizontal drag while zoomed pans only (must not open inspector)
        await tester.drag(canvasFinder, const Offset(80, 0));
        await tester.pumpAndSettle();
        expect(ctrl.isLapInspectorOpen, isFalse);

        // Clean click near 10% of zoomed canvas should open a lap inside the
        // zoomed window (strictly > Lap 3, whereas unzoomed 10% is ~Lap 3)
        final rect = tester.getRect(canvasFinder);
        await tester.tapAt(Offset(rect.left + rect.width * 0.10, rect.center.dy));
        await tester.pumpAndSettle();

        expect(ctrl.isLapInspectorOpen, isTrue);
        final unzoomedLapAt10Pct =
            ctrl.analyzedActivity!.activeSamples[(0.10 * (ctrl.analyzedActivity!.activeSamples.length - 1)).round()].lapIndex;
        expect(ctrl.inspectedLapIndex, greaterThan(unzoomedLapAt10Pct));
      },
    );

    testWidgets(
      'Desktop (1440x900): hovering a lap and moving pointer up across 8px gap to Inspect CTA preserves hovered lap',
      (tester) async {
        final ctrl = await createController(
          bytes: longRunZipBytes,
          fileName: '24915433799.zip',
        );
        final errors = await pumpDashboard(
          tester,
          viewport: const Size(1440, 900),
          controller: ctrl,
        );
        expect(errors, isEmpty);

        await scrollToChart1(tester);
        final canvasRect =
            tester.getRect(find.byKey(const ValueKey('chart1_touch_scrub_area')));
        final btnFinder = find.byKey(const ValueKey('chart1_inspect_lap_btn'));
        final btnRect = tester.getRect(btnFinder);
        final active = ctrl.analyzedActivity!.activeSamples;

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);

        // Hover at 20% across canvas (early lap, far from last lap 29)
        final hoverPos = Offset(canvasRect.left + canvasRect.width * 0.20, canvasRect.top + 30);
        await mouse.moveTo(hoverPos);
        await tester.pump();

        final hoveredIdxAfterCanvas = ctrl.hoveredSampleIndex;
        expect(hoveredIdxAfterCanvas, isNotNull);
        final hoveredLap = active[hoveredIdxAfterCanvas!].lapIndex;
        expect(hoveredLap, lessThan(15));
        expect(find.text('Inspect Lap $hoveredLap'), findsOneWidget);

        // Move straight up through the 8px gap into the readout strip and over CTA
        await mouse.moveTo(Offset(hoverPos.dx, canvasRect.top - 4));
        await tester.pump();
        expect(ctrl.hoveredSampleIndex, hoveredIdxAfterCanvas);

        await mouse.moveTo(btnRect.center);
        await tester.pump();
        expect(ctrl.hoveredSampleIndex, hoveredIdxAfterCanvas);
        expect(find.text('Inspect Lap $hoveredLap'), findsOneWidget);

        // Clicking CTA opens that exact hovered lap
        await tester.tap(btnFinder);
        await tester.pumpAndSettle();

        expect(ctrl.isLapInspectorOpen, isTrue);
        expect(ctrl.inspectedLapIndex, hoveredLap);
      },
    );

    testWidgets(
      'Mobile (375x812) & Tablet (768x1024): canvas tap/drag scrubs only; Inspect CTA (>=32px) opens mobile sheet',
      (tester) async {
        for (final (viewport, isPortraitMobile) in [
          (const Size(375, 812), true),
          (const Size(768, 1024), false),
        ]) {
          final ctrl = await createController(
            bytes: longRunZipBytes,
            fileName: '24915433799.zip',
          );
          final errors = await pumpDashboard(
            tester,
            viewport: viewport,
            controller: ctrl,
          );
          expect(errors, isEmpty, reason: 'Overflow at $viewport');

          await scrollToChart1(tester);

          expect(find.byKey(const ValueKey('chart1_touch_hint')), findsOneWidget);
          expect(find.byKey(const ValueKey('chart1_desktop_inspect_hint')),
              findsNothing);

          final canvasFinder =
              find.byKey(const ValueKey('chart1_touch_scrub_area'));
          await Scrollable.ensureVisible(
            tester.element(canvasFinder),
            alignment: 0.5,
            duration: Duration.zero,
          );
          await tester.pumpAndSettle();
          final rect = tester.getRect(canvasFinder);

          // Tap canvas at 30%: must scrub WITHOUT opening bottom sheet
          await tester.tapAt(Offset(rect.left + rect.width * 0.30, rect.center.dy));
          await tester.pumpAndSettle();
          expect(ctrl.isLapInspectorOpen, isFalse);
          expect(ctrl.hoveredSampleIndex, isNotNull);

          // Drag canvas: still must NOT open bottom sheet
          await tester.drag(canvasFinder, const Offset(40, 0));
          await tester.pumpAndSettle();
          expect(ctrl.isLapInspectorOpen, isFalse);

          final scrubbedLap =
              ctrl.analyzedActivity!.activeSamples[ctrl.hoveredSampleIndex!].lapIndex;

          final btnFinder = find.byKey(const ValueKey('chart1_inspect_lap_btn'));
          expect(btnFinder, findsOneWidget);
          expect(tester.getSize(btnFinder).height, greaterThanOrEqualTo(32.0));
          expect(
            find.descendant(
              of: btnFinder,
              matching: find.text(
                isPortraitMobile ? 'Lap $scrubbedLap' : 'Inspect Lap $scrubbedLap',
              ),
            ),
            findsOneWidget,
          );

          // Tap CTA -> opens mobile Lap Inspector sheet for scrubbedLap
          await tester.ensureVisible(btnFinder);
          await tester.pumpAndSettle();
          await tester.tap(btnFinder);
          await tester.pumpAndSettle();
          expect(ctrl.isLapInspectorOpen, isTrue);
          expect(ctrl.inspectedLapIndex, scrubbedLap);
          expect(find.byKey(const ValueKey('lap_inspector_mobile_sheet')),
              findsOneWidget);
        }
      },
    );

    testWidgets(
      'Single-lap run, non-contiguous laps, All Laps (standing rest) & 0-track mode work across 4 viewports (EN & IT)',
      (tester) async {
        // 1. Single-lap indoor run: desktop click + mobile CTA
        final singleCtrl = await createController(
          bytes: Uint8List(4),
          fileName: 'single_lap_indoor.fit',
          ingestor: _SingleLapFakeIngestor(_buildSingleLapIndoorActivity()),
        );
        var errors = await pumpDashboard(
          tester,
          viewport: const Size(1440, 900),
          controller: singleCtrl,
        );
        expect(errors, isEmpty);
        await scrollToChart1(tester);
        await tester.tap(find.byKey(const ValueKey('chart1_touch_scrub_area')));
        await tester.pumpAndSettle();
        expect(singleCtrl.isLapInspectorOpen, isTrue);
        expect(singleCtrl.inspectedLapIndex, 1);

        // 2. Non-contiguous threshold workout (25271317917.zip): Active-only,
        //    0-active-tracks elevation-only, and All Laps across 4 viewports in EN & IT
        const viewports = [
          Size(375, 812),
          Size(812, 375),
          Size(768, 1024),
          Size(1440, 900),
        ];
        for (final locale in [AppLocale.en, AppLocale.it]) {
          for (final vp in viewports) {
            final ctrl = await createController(
              bytes: thresholdZipBytes,
              fileName: '25271317917.zip',
              locale: locale,
            );
            errors = await pumpDashboard(
              tester,
              viewport: vp,
              controller: ctrl,
            );
            expect(errors, isEmpty, reason: 'Failed $locale @ $vp');

            await scrollToChart1(tester);

            // Toggle off both default tracks (Pace + Heart Rate) -> 0-active-track mode
            final paceChip = find.byKey(const ValueKey('chart1_track_chip_pace'));
            await tester.ensureVisible(paceChip);
            await tester.pumpAndSettle();
            await tester.tap(paceChip);
            await tester.pumpAndSettle();
            final hrChip = find.byKey(const ValueKey('chart1_track_chip_heartRate'));
            await tester.ensureVisible(hrChip);
            await tester.pumpAndSettle();
            await tester.tap(hrChip);
            await tester.pumpAndSettle();
            expect(find.byKey(const ValueKey('chart1_empty_tracks_hint')),
                findsOneWidget);

            // Tap CTA pill in 0-track mode -> opens inspector cleanly
            final btnFinder =
                find.byKey(const ValueKey('chart1_inspect_lap_btn'));
            await tester.ensureVisible(btnFinder);
            await tester.pumpAndSettle();
            await tester.tap(btnFinder);
            await tester.pumpAndSettle();
            expect(ctrl.isLapInspectorOpen, isTrue);

            // Switch to All Laps while inspector is open (exercises 0-active-sample standing rest laps)
            ctrl.selectAllLaps();
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    testWidgets(
      'Bottom-anchored zoom controls: ChartZoomToolbar sits directly below every zoomable chart canvas',
      (tester) async {
        final ctrl = await createController(
          bytes: longRunZipBytes,
          fileName: '24915433799.zip',
        );
        final errors = await pumpDashboard(
          tester,
          viewport: const Size(1440, 900),
          controller: ctrl,
        );
        expect(errors, isEmpty);

        final scrollFinder =
            find.byKey(const ValueKey('dashboard_main_scroll_view'));
        final scrollable = find
            .descendant(
              of: scrollFinder,
              matching: find.byType(Scrollable),
            )
            .first;

        for (final prefix in [
          'chart1',
          'chart2',
          'chart3',
          'chart4',
          'chart8',
          'chart5',
        ]) {
          ctrl.setExpandedTier(
            prefix == 'chart1' ? DashboardTier.tier2 : DashboardTier.tier3,
          );
          await tester.pumpAndSettle();
          final zoomBtn = find.byKey(ValueKey('${prefix}_zoom_in_btn'));
          final canvas = find.byKey(ValueKey('${prefix}_touch_scrub_area'));
          await tester.scrollUntilVisible(
            zoomBtn,
            300.0,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();

          final canvasRect = tester.getRect(canvas);
          final zoomRect = tester.getRect(zoomBtn);
          expect(
            zoomRect.top,
            greaterThanOrEqualTo(canvasRect.bottom),
            reason: '$prefix zoom toolbar should be directly below its canvas',
          );
        }
      },
    );
  });
}
