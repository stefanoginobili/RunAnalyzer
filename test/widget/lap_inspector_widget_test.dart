import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/lap_inspector_data.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/map_tile_provider.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/slippy_map_viewport.dart';

class _FakeIngestor extends ActivityIngestor {
  final RawFitActivity raw;
  const _FakeIngestor(this.raw);

  @override
  RawFitActivity ingestBytes(Uint8List bytes, {String fileName = 'indoor.fit'}) =>
      raw;
}

RawFitActivity _buildSyntheticIndoorActivity({bool includePower = false}) {
  final start = DateTime.utc(2026, 12, 9, 7, 30, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int i = 0; i < 45; i++) {
    const v = 3.2;
    if (i > 0) dist += v;
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: i)),
      latitudeDeg: null,
      longitudeDeg: null,
      distanceM: dist,
      speedMs: v,
      altitudeM: 100.0 + (i % 4) * 0.2,
      heartRateBpm: 148.0 + (i % 5),
      cadenceSpm: 174.0,
      powerWatts: includePower ? 260.0 : null,
      stanceTimeMs: null,
      verticalOscillationMm: null,
      stepLengthMm: 1100.0,
    ));
  }
  return RawFitActivity(
    fileName: 'indoor_treadmill.fit',
    fileSizeBytes: 512,
    parsedAt: start,
    records: records,
    laps: [
      RawLap(
        lapIndex: 1,
        startTime: start,
        endTime: start.add(const Duration(seconds: 44)),
        totalElapsedTimeSec: 44.0,
        totalTimerTimeSec: 44.0,
        totalDistanceM: dist,
        intensity: 0,
      ),
    ],
  );
}

void main() {
  group('TASK-40 / TASK-41 / TASK-42 / TASK-43: Sprint 8 Lap Inspector Widget Tests', () {
    late Uint8List thresholdZipBytes;
    late Uint8List longRunZipBytes;

    setUpAll(() {
      thresholdZipBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      longRunZipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    });

    Future<AppController> createController({
      required Uint8List bytes,
      required String fileName,
      SampleFixtureId? fixture,
      AppLocale locale = AppLocale.en,
      ActivityIngestor? ingestor,
    }) async {
      final controller = AppController(
        storage: InMemoryStorageAdapter(),
        activityIngestor: ingestor ?? const ActivityIngestor(),
      );
      await controller.initialize(systemLanguageCode: locale.code);
      controller.ingestAndAnalyzeBytes(bytes, fileName, sampleFixture: fixture);
      if (controller.locale != locale) {
        await controller.setLocale(locale);
      }
      return controller;
    }

    Future<List<FlutterErrorDetails>> pumpDashboardWithOfflineTiles(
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

    const viewports = <(String, Size)>[
      ('Mobile Portrait 375x812', Size(375, 812)),
      ('Mobile Landscape 812x375', Size(812, 375)),
      ('Tablet 768x1024', Size(768, 1024)),
      ('Desktop 1440x900', Size(1440, 900)),
    ];

    testWidgets('4-Viewport Zero-Overflow Sweep (EN & IT) with Inspector open across Grade, Pace, & Topo', (tester) async {
      for (final locale in [AppLocale.en, AppLocale.it]) {
        for (final (label, size) in viewports) {
          final ctrl = await createController(
            bytes: thresholdZipBytes,
            fileName: '25271317917.zip',
            fixture: SampleFixtureId.threshold4x1600m25271317917,
            locale: locale,
          );
          ctrl.openLapInspector(2);
          ctrl.setMapTileStyle(MapTileStyle.topo);
          ctrl.setMapColorMode(MapRouteColorMode.pace);
          ctrl.toggleLapOverlay(LapOverlayMetric.heartRate);

          final errors = await pumpDashboardWithOfflineTiles(
            tester,
            viewport: size,
            controller: ctrl,
          );
          expect(
            errors,
            isEmpty,
            reason: 'Overflow/layout error on $label (${locale.code})',
          );

          if (size.width >= 1024) {
            expect(find.byKey(const ValueKey('lap_inspector_desktop_drawer')), findsOneWidget);
            expect(find.byKey(const ValueKey('lap_inspector_mobile_sheet')), findsNothing);
          } else {
            expect(find.byKey(const ValueKey('lap_inspector_mobile_sheet')), findsOneWidget);
            expect(find.byKey(const ValueKey('lap_inspector_desktop_drawer')), findsNothing);
          }
          expect(find.textContaining('Target (CV: 4:24–4:46 /km)'), findsOneWidget);
        }
      }
    });

    testWidgets('Tier 4 click-to-open, active highlight, US-43 scroll preservation, Prev/Next stepping, tile/color switches, FIFO & scrub', (tester) async {
      final ctrl = await createController(
        bytes: thresholdZipBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      ctrl.setExpandedTier(DashboardTier.tier4);
      final errors = await pumpDashboardWithOfflineTiles(
        tester,
        viewport: const Size(1440, 900),
        controller: ctrl,
      );
      expect(errors, isEmpty);

      // Scroll down to Tier 4 and capture exact US-43 ScrollController offset
      final mainScroll = tester.widget<CustomScrollView>(
        find.byKey(const ValueKey('dashboard_main_scroll_view')),
      );
      final scrollFinder = find.byKey(const ValueKey('dashboard_main_scroll_view'));
      await tester.ensureVisible(
        find.byKey(const ValueKey('tier4_lap_row_frozen_2'), skipOffstage: false),
      );
      await tester.pumpAndSettle();

      // Verify frozen SPLIT column map cues exist for included laps (L2, L4, L6, L8)
      expect(find.byKey(const ValueKey('tier4_lap_map_cue_2')), findsOneWidget);
      expect(find.byKey(const ValueKey('tier4_lap_map_cue_4')), findsOneWidget);

      final scrollState = tester.state<ScrollableState>(
        find.descendant(of: scrollFinder, matching: find.byType(Scrollable)).first,
      );
      final offsetBeforeOpen = scrollState.position.pixels;
      expect(offsetBeforeOpen, greaterThan(250.0));
      assert(mainScroll.key != null);

      // Tap Lap 2 row -> opens Desktop Right-Side Drawer with zero scroll drift
      await tester.tap(find.byKey(const ValueKey('tier4_lap_row_frozen_2')));
      await tester.pumpAndSettle();
      expect(ctrl.inspectedLapIndex, equals(2));
      expect(find.byKey(const ValueKey('lap_inspector_desktop_drawer')), findsOneWidget);
      expect(scrollState.position.pixels, equals(offsetBeforeOpen));
      expect(find.text('1 / 4'), findsOneWidget);

      // Switch directly to Lap 6 in-place without closing panel
      ctrl.openLapInspector(6);
      await tester.pumpAndSettle();
      expect(ctrl.inspectedLapIndex, equals(6));
      expect(find.text('3 / 4'), findsOneWidget);
      expect(scrollState.position.pixels, equals(offsetBeforeOpen));

      // Step Prev (6 -> 4) and Next (4 -> 6 -> 8)
      await tester.tap(find.byKey(const ValueKey('lap_inspector_prev_btn')));
      await tester.pumpAndSettle();
      expect(ctrl.inspectedLapIndex, equals(4));
      await tester.tap(find.byKey(const ValueKey('lap_inspector_next_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_inspector_next_btn')));
      await tester.pumpAndSettle();
      expect(ctrl.inspectedLapIndex, equals(8));
      expect(find.text('4 / 4'), findsOneWidget);

      // Switch tiles Dark Matter -> OSM -> Topo & color modes Highlight -> Grade -> Pace
      await tester.tap(find.byKey(const ValueKey('lap_inspector_tile_osm')));
      await tester.pumpAndSettle();
      expect(ctrl.mapTileStyle, equals(MapTileStyle.osm));
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('lap_inspector_tile_topo')));
      await tester.pumpAndSettle();
      expect(ctrl.mapTileStyle, equals(MapTileStyle.topo));
      expect(find.text('© OpenStreetMap • © OpenTopoMap (CC-BY-SA)'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('lap_inspector_color_grade')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lap_inspector_legend_grade')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('lap_inspector_color_pace')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lap_inspector_legend_pace')), findsOneWidget);
      expect(find.textContaining('Target (CV: 4:24–4:46 /km)'), findsOneWidget);

      // Max-2 FIFO overlay chips: default [pace, heartRate] -> tap GAP -> [heartRate, gap] -> tap kLeg -> [gap, kLeg] -> tap gctBalance -> [kLeg, gctBalance]
      expect(
        ctrl.activeLapOverlays,
        equals([LapOverlayMetric.pace, LapOverlayMetric.heartRate]),
      );
      await tester.tap(find.byKey(const ValueKey('lap_inspector_overlay_chip_gap')));
      await tester.pumpAndSettle();
      expect(
        ctrl.activeLapOverlays,
        equals([LapOverlayMetric.heartRate, LapOverlayMetric.gap]),
      );
      expect(
        find.byKey(const ValueKey('lap_inspector_secondary_range_gap')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('lap_inspector_overlay_chip_kLeg')));
      await tester.pumpAndSettle();
      expect(
        ctrl.activeLapOverlays,
        equals([LapOverlayMetric.gap, LapOverlayMetric.kLeg]),
      );

      await tester.tap(find.byKey(const ValueKey('lap_inspector_overlay_chip_gctBalance')));
      await tester.pumpAndSettle();
      expect(
        ctrl.activeLapOverlays,
        equals([LapOverlayMetric.kLeg, LapOverlayMetric.gctBalance]),
      );

      // Live scrub via chart tap/drag updates readout strip
      final chartPaintFinder =
          find.byKey(const ValueKey('lap_inspector_chart_canvas_gesture'));
      await tester.ensureVisible(chartPaintFinder);
      await tester.pumpAndSettle();
      final chartRect = tester.getRect(chartPaintFinder);
      await tester.tapAt(chartRect.center);
      await tester.pumpAndSettle();
      final readoutFinder =
          find.byKey(const ValueKey('lap_inspector_scrub_readout'));
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('Raw ', findRichText: true),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('k_leg ', findRichText: true),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('L/R ', findRichText: true),
        ),
        findsWidgets,
      );

      // Esc key closes drawer with US-43 exact scroll preservation
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(ctrl.isLapInspectorOpen, isFalse);
      expect(scrollState.position.pixels, equals(offsetBeforeOpen));

      // Tap scrolling metrics row directly (Lap 4) -> opens Lap 4 cleanly, then close via backdrop
      final row4TopLeft =
          tester.getTopLeft(find.byKey(const ValueKey('tier4_lap_row_metrics_4')));
      await tester.tapAt(row4TopLeft + const Offset(40, 20));
      await tester.pumpAndSettle();
      expect(ctrl.isLapInspectorOpen, isTrue);
      expect(ctrl.inspectedLapIndex, equals(4));
      await tester.tapAt(const Offset(100, 300));
      await tester.pumpAndSettle();
      expect(ctrl.isLapInspectorOpen, isFalse);
      expect(scrollState.position.pixels, equals(offsetBeforeOpen));
    });

    testWidgets('Scroll-safe US-13 contract: raw wheel over map bubbles cleanly & Ctrl+wheel claims zoom', (tester) async {
      final ctrl = await createController(
        bytes: longRunZipBytes,
        fileName: '24915433799.zip',
        fixture: SampleFixtureId.longRun24915433799,
      );
      ctrl.openLapInspector(14);
      ctrl.setMapColorMode(MapRouteColorMode.grade);

      final errors = await pumpDashboardWithOfflineTiles(
        tester,
        viewport: const Size(1280, 680),
        controller: ctrl,
      );
      expect(errors, isEmpty);

      final inspectorScrollFinder =
          find.byKey(const ValueKey('lap_inspector_scroll_view'));
      final inspectorScroll = tester.state<ScrollableState>(
        find.descendant(
          of: inspectorScrollFinder,
          matching: find.byType(Scrollable),
        ).first,
      );
      final mapFinder = find.byType(SlippyMapViewport);
      expect(mapFinder, findsOneWidget);

      List<Positioned> currentTiles() => tester
          .widgetList<Positioned>(
            find.descendant(of: mapFinder, matching: find.byType(Positioned)),
          )
          .toList();

      final initialTiles = currentTiles();
      final initialTileKeys = initialTiles.map((p) => p.key).toList();
      final initialTileWidth = initialTiles.first.width!;
      expect(initialTileKeys, isNotEmpty);

      // 1. Raw pointer scroll (without Ctrl/Cmd) over map viewport scrolls drawer without zooming map
      final mapCenter = tester.getCenter(mapFinder);
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(mapCenter));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 120)));
      await tester.pumpAndSettle();
      expect(inspectorScroll.position.pixels, greaterThan(0.0));
      expect(currentTiles().map((p) => p.key).toList(), equals(initialTileKeys));
      expect(currentTiles().first.width, closeTo(initialTileWidth, 1e-6));

      // 2. Modifier-gated Ctrl+wheel claims pointerSignalResolver: zooms map without scrolling drawer
      final updatedMapCenter = tester.getCenter(mapFinder);
      final scrollOffsetBeforeCtrlZoom = inspectorScroll.position.pixels;
      await tester.sendEventToBinding(pointer.hover(updatedMapCenter));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -120)));
      await tester.pumpAndSettle();
      expect(inspectorScroll.position.pixels, equals(scrollOffsetBeforeCtrlZoom));
      final afterOneTickTiles = currentTiles();
      final changedTileLevel =
          afterOneTickTiles.map((p) => p.key).toList().toString() !=
              initialTileKeys.toString();
      expect(
        changedTileLevel || afterOneTickTiles.first.width! > initialTileWidth,
        isTrue,
      );

      // Two more Ctrl+wheel ticks cross tileZ boundary cleanly
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -120)));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -120)));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(inspectorScroll.position.pixels, equals(scrollOffsetBeforeCtrlZoom));
      expect(
        currentTiles().map((p) => p.key).toList(),
        isNot(equals(initialTileKeys)),
      );
      // Verify selectTileZoom never upscales tiles above 1.0x within maxNativeZoom
      expect(
        SlippyMapViewport.selectTileZoom(
          zoom: 14.85,
          maxNativeZoom: 19,
          devicePixelRatio: 2.0,
        ),
        equals(16),
      );
      expect(
        SlippyMapViewport.selectTileZoom(
          zoom: 14.85,
          maxNativeZoom: 19,
          devicePixelRatio: 1.0,
        ),
        equals(15),
      );
      expect(
        SlippyMapViewport.selectTileZoom(
          zoom: 18.5,
          maxNativeZoom: 17,
          devicePixelRatio: 2.0,
        ),
        equals(17),
      );
    });

    testWidgets('Indoor / No-GPS fallback & disabled missing-sensor overlay chips in EN and IT', (tester) async {
      final indoorRaw = _buildSyntheticIndoorActivity(includePower: false);
      final ctrl = await createController(
        bytes: Uint8List(4),
        fileName: 'indoor_treadmill.fit',
        ingestor: _FakeIngestor(indoorRaw),
        locale: AppLocale.it,
      );
      ctrl.openLapInspector(1);

      ctrl.setExpandedTier(DashboardTier.tier4);
      final errors = await pumpDashboardWithOfflineTiles(
        tester,
        viewport: const Size(1440, 900),
        controller: ctrl,
      );
      expect(errors, isEmpty);

      // Indoor fallback renders with zero SlippyMapViewport / zero map tiles
      expect(find.byKey(const ValueKey('lap_inspector_indoor_fallback')), findsOneWidget);
      expect(find.text('Indoor / Nessuna Traccia GPS'), findsOneWidget);
      expect(find.byType(SlippyMapViewport), findsNothing);

      // Missing sensor chips (power, gct, gctBalance, kLeg) are cleanly disabled (tapping is a no-op)
      await tester.tap(find.byKey(const ValueKey('lap_inspector_overlay_chip_power')));
      await tester.pump();
      expect(ctrl.activeLapOverlays.contains(LapOverlayMetric.power), isFalse);
      await tester.tap(find.byKey(const ValueKey('lap_inspector_overlay_chip_gctBalance')));
      await tester.pump();
      expect(ctrl.activeLapOverlays.contains(LapOverlayMetric.gctBalance), isFalse);
      await tester.tap(find.byKey(const ValueKey('lap_inspector_overlay_chip_kLeg')));
      await tester.pump();
      expect(ctrl.activeLapOverlays.contains(LapOverlayMetric.kLeg), isFalse);

      // Available HR chip starts active by default on indoor run; toggling off & back on works cleanly
      expect(ctrl.activeLapOverlays.contains(LapOverlayMetric.heartRate), isTrue);
      await tester.tap(find.byKey(const ValueKey('lap_inspector_overlay_chip_heartRate')));
      await tester.pump();
      expect(ctrl.activeLapOverlays.contains(LapOverlayMetric.heartRate), isFalse);
      await tester.tap(find.byKey(const ValueKey('lap_inspector_overlay_chip_heartRate')));
      await tester.pump();
      expect(ctrl.activeLapOverlays.contains(LapOverlayMetric.heartRate), isTrue);
    });

    testWidgets('Mobile Lap Inspector keeps drag handle pinned on scroll and dismisses via handle drag', (tester) async {
      final ctrl = await createController(
        bytes: thresholdZipBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      ctrl.openLapInspector(2);

      final errors = await pumpDashboardWithOfflineTiles(
        tester,
        viewport: const Size(375, 812),
        controller: ctrl,
      );
      expect(errors, isEmpty);

      final handleBarFinder =
          find.byKey(const ValueKey('lap_inspector_drag_handle_bar'));
      final handleFinder =
          find.byKey(const ValueKey('lap_inspector_drag_handle'));
      final scrollFinder =
          find.byKey(const ValueKey('lap_inspector_scroll_view'));
      final kpiTileFinder =
          find.byKey(const ValueKey('lap_inspector_kpi_pace'));

      expect(handleBarFinder, findsOneWidget);
      expect(handleFinder, findsOneWidget);

      // Realistic multi-frame touch drag on the non-map header expands the sheet
      // to maxChildSize (0.96) and scrolls the body downward.
      await tester.timedDrag(
        kpiTileFinder,
        const Offset(0, -280),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();

      final scrollState = tester.state<ScrollableState>(
        find.descendant(
          of: scrollFinder,
          matching: find.byType(Scrollable),
        ).first,
      );
      expect(scrollState.position.pixels, greaterThan(0.0));
      expect(handleFinder, findsOneWidget);
      // Handle bar must stay pinned directly above the scrollable viewport
      expect(
        tester.getBottomLeft(handleBarFinder).dy,
        lessThanOrEqualTo(tester.getTopLeft(scrollFinder).dy + 2.0),
      );
      expect(tester.getTopLeft(handleFinder).dy, greaterThan(0.0));

      // Dragging the pinned handle bar downward dismisses the sheet even while scrolled
      await tester.timedDrag(
        handleBarFinder,
        const Offset(0, 420),
        const Duration(milliseconds: 250),
      );
      await tester.pumpAndSettle();
      expect(ctrl.isLapInspectorOpen, isFalse);
    });

    testWidgets('Tier 4 first scrollable column keeps left clearance from frozen SPLIT border in both global and per-lap modes', (tester) async {
      final ctrl = await createController(
        bytes: thresholdZipBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      // 1. Single-session mode: first scrollable column is DIST
      ctrl.setManualRunType(SessionRunType.tempoThreshold);
      ctrl.setExpandedTier(DashboardTier.tier4);
      final errors = await pumpDashboardWithOfflineTiles(
        tester,
        viewport: const Size(375, 812),
        controller: ctrl,
      );
      expect(errors, isEmpty);

      await tester.ensureVisible(
        find.byKey(const ValueKey('tier4_lap_row_frozen_2'), skipOffstage: false),
      );
      await tester.pumpAndSettle();

      final frozenRightGlobal =
          tester.getTopRight(find.byKey(const ValueKey('tier4_frozen_split_column'))).dx;
      final row2MetricsFinder = find.byKey(const ValueKey('tier4_lap_row_metrics_2'));
      final firstDistText = find.descendant(
        of: row2MetricsFinder,
        matching: find.byType(Text),
      ).first;
      expect(
        tester.getTopLeft(firstDistText).dx - frozenRightGlobal,
        greaterThanOrEqualTo(11.5),
      );

      // 2. Per-lap mode: first scrollable column is the RUN TYPE pill
      ctrl.setPerLapRunTypeMode();
      await tester.pumpAndSettle();

      final frozenRightPerLap =
          tester.getTopRight(find.byKey(const ValueKey('tier4_frozen_split_column'))).dx;
      final runTypePill = find.byKey(const ValueKey('tier4_lap_run_type_pill_2'));
      expect(runTypePill, findsOneWidget);
      expect(
        tester.getTopLeft(runTypePill).dx - frozenRightPerLap,
        greaterThanOrEqualTo(11.5),
      );
    });
  });
}
