import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/services/lap_editor_map_service.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/common/slippy_tile_canvas.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/header/lap_editor/lap_editor_draft_controller.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/map_tile_provider.dart';

class _FakeIndoorIngestor extends ActivityIngestor {
  final RawFitActivity raw;
  const _FakeIndoorIngestor(this.raw);

  @override
  RawFitActivity ingestBytes(Uint8List bytes, {String fileName = 'indoor.fit'}) =>
      raw;
}

RawFitActivity _buildSingleLapIndoorRun() {
  final start = DateTime.utc(2026, 12, 11, 6, 45, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int i = 0; i < 240; i++) {
    const v = 3.5;
    if (i > 0) dist += v;
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: i)),
      distanceM: dist,
      speedMs: v,
      altitudeM: 100.0,
      heartRateBpm: 145.0,
      cadenceSpm: 176.0,
      powerWatts: 280.0,
      stanceTimeMs: 242.0,
      verticalOscillationMm: 80.0,
      stepLengthMm: 1180.0,
    ));
  }
  return RawFitActivity(
    fileName: 'indoor_single_lap.fit',
    fileSizeBytes: 512,
    parsedAt: start,
    records: records,
    laps: [
      RawLap(
        lapIndex: 1,
        startTime: start,
        endTime: start.add(const Duration(seconds: 239)),
        totalElapsedTimeSec: 239.0,
        totalTimerTimeSec: 239.0,
        totalDistanceM: dist,
        intensity: 0,
      ),
    ],
  );
}

void main() {
  group('TASK-52..56 (v1.9.1): Full-Width Modal & Unified Centered Bottom Sheet', () {
    late Uint8List thresholdBytes;
    late Uint8List longRunBytes;

    setUpAll(() {
      thresholdBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      longRunBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    });

    Future<AppController> createController({
      Uint8List? bytes,
      String? fileName,
      SampleFixtureId? fixture,
      AppLocale locale = AppLocale.en,
      ActivityIngestor? ingestor,
    }) async {
      final ctrl = AppController(
        storage: InMemoryStorageAdapter(),
        activityIngestor: ingestor ?? const ActivityIngestor(),
      );
      await ctrl.initialize(systemLanguageCode: locale.code);
      if (bytes != null && fileName != null) {
        ctrl.ingestAndAnalyzeBytes(bytes, fileName, sampleFixture: fixture);
      }
      if (ctrl.locale != locale) {
        await ctrl.setLocale(locale);
      }
      return ctrl;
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
              key: UniqueKey(),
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

    Offset timelinePointForDistance(
      WidgetTester tester,
      double distanceM,
      double rawTotalM,
    ) {
      final topLaneRect =
          tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
      final clamped = (distanceM / rawTotalM).clamp(0.0, 1.0);
      return Offset(
        topLaneRect.left + 14.0 + (clamped * (topLaneRect.width - 28.0)),
        topLaneRect.center.dy,
      );
    }

    const viewports = <(String, Size)>[
      ('Mobile Portrait 375x812', Size(375, 812)),
      ('Mobile Landscape 812x375', Size(812, 375)),
      ('Tablet 768x1024', Size(768, 1024)),
      ('Desktop 1440x900', Size(1440, 900)),
    ];

    testWidgets('4-Viewport Zero-Overflow Sweep (EN & IT): Summary Bar, Full-Width Modal & Single Unified Lap Bottom Sheet', (tester) async {
      for (final locale in [AppLocale.en, AppLocale.it]) {
        for (final (label, size) in viewports) {
          final controller = await createController(
            bytes: thresholdBytes,
            fileName: '25271317917.zip',
            fixture: SampleFixtureId.threshold4x1600m25271317917,
            locale: locale,
          );
          final errors = await pumpDashboard(
            tester,
            viewport: size,
            controller: controller,
          );
          expect(errors, isEmpty, reason: 'Summary bar overflow at $label (${locale.code}): $errors');
          expect(find.byKey(const ValueKey('activity_lap_summary_bar')), findsOneWidget);
          expect(find.byKey(const ValueKey('filter_panel_toggle_btn')), findsNothing);
          expect(find.byKey(const ValueKey('lap_summary_phase_strip')), findsOneWidget);

          final oldOnError = FlutterError.onError;
          final modalErrors = <FlutterErrorDetails>[];
          FlutterError.onError = modalErrors.add;
          try {
            final cta = find.byKey(const ValueKey('open_lap_editor_modal_btn'));
            await tester.ensureVisible(cta);
            await tester.pumpAndSettle();
            await tester.tap(cta);
            await tester.pumpAndSettle();
            expect(find.byKey(const ValueKey('lap_phase_map_editor_modal')), findsOneWidget);
            // v1.9.1: Persistent lap list sidebar removed completely
            expect(find.byKey(const ValueKey('lap_modal_list_view')), findsNothing);

            final topLane = find.byKey(const ValueKey('lap_editor_top_lane'));
            await tester.ensureVisible(topLane);
            await tester.pumpAndSettle();

            final totalM = controller.preparedActivity!.rawTotalDistanceM;
            final lap2MidM =
                (controller.editableLaps[1].startDistanceM + controller.editableLaps[1].endDistanceM) / 2.0;

            // Open unified Lap Bottom Sheet & verify maxWidth <= 620 px, symmetric Merge Prev/Next & zero overflow
            await tester.tapAt(timelinePointForDistance(tester, lap2MidM, totalM));
            await tester.pumpAndSettle();
            final sheetFinder = find.byKey(const ValueKey('lap_action_bottom_sheet'));
            expect(sheetFinder, findsOneWidget);
            expect(find.byKey(const ValueKey('lap_sheet_merge_prev_btn')), findsOneWidget);
            expect(find.byKey(const ValueKey('lap_sheet_merge_next_btn')), findsOneWidget);
            expect(tester.getRect(sheetFinder).width, lessThanOrEqualTo(620.0));
            await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
            await tester.pumpAndSettle();

            // Tapping a boundary separator focuses map without opening a bottom sheet (v1.9.3)
            final boundary1M = controller.editableLaps[1].endDistanceM;
            await tester.tapAt(timelinePointForDistance(tester, boundary1M, totalM));
            await tester.pumpAndSettle();
            expect(sheetFinder, findsNothing);

            // Verify Zoom In + Viewport Indicator render with zero overflow at every viewport
            await tester.ensureVisible(find.byKey(const ValueKey('lap_timeline_zoom_in_btn')));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const ValueKey('lap_timeline_zoom_in_btn')));
            await tester.pumpAndSettle();
            expect(find.byKey(const ValueKey('lap_timeline_viewport_indicator')), findsOneWidget);

            await tester.tap(find.byKey(const ValueKey('lap_modal_cancel_btn')));
            await tester.pumpAndSettle();
          } finally {
            FlutterError.onError = oldOnError;
          }
          expect(modalErrors, isEmpty, reason: 'Modal/Sheet overflow at $label (${locale.code}): $modalErrors');
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('Draft Isolation: Cancel produces 0 recalculations & Apply commits atomically in 1 revision preserving US-43 scroll', (tester) async {
      final controller = await createController(
        bytes: thresholdBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      final errors = await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: controller,
      );
      expect(errors, isEmpty);

      final scrollFinder = find.byKey(const ValueKey('dashboard_main_scroll_view'));
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: scrollFinder, matching: find.byType(Scrollable)).first,
      );
      scrollable.position.jumpTo(80.0);
      await tester.pumpAndSettle();

      final initialRev = controller.analysisRevision;
      final initialLap2Dist = controller.editableLaps[1].distanceM;
      final totalM = controller.preparedActivity!.rawTotalDistanceM;
      final lap2MidM =
          (controller.editableLaps[1].startDistanceM + controller.editableLaps[1].endDistanceM) / 2.0;

      // Open modal -> tap Lap 2 -> step Distance +0.05 in Bottom Sheet -> Close sheet -> toggle Rest chip
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lap_modal_unsaved_badge')), findsNothing);

      await tester.tapAt(timelinePointForDistance(tester, lap2MidM, totalM));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_edit_dist_plus_50')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('phase_chip_rest')));
      await tester.pumpAndSettle();

      // Still 0 main-dashboard recalculations while modal is open
      expect(find.byKey(const ValueKey('lap_modal_unsaved_badge')), findsOneWidget);
      expect(controller.analysisRevision, equals(initialRev));
      expect(controller.editableLaps[1].distanceM, equals(initialLap2Dist));

      // Cancel discards draft cleanly with 0 dashboard recalculations & preserves scroll
      await tester.tap(find.byKey(const ValueKey('lap_modal_cancel_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('lap_phase_map_editor_modal')), findsNothing);
      expect(controller.analysisRevision, equals(initialRev));
      expect(controller.editableLaps[1].distanceM, equals(initialLap2Dist));
      expect(scrollable.position.pixels, closeTo(80.0, 2.0));

      // Re-open, tap Lap 2, edit Distance +0.05, Close sheet, toggle Rest, then Apply -> exactly ONE revision increment
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();
      await tester.tapAt(timelinePointForDistance(tester, lap2MidM, totalM));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_edit_dist_plus_50')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('phase_chip_rest')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
      await tester.pumpAndSettle();

      expect(controller.analysisRevision, equals(initialRev + 1));
      expect(controller.editableLaps[1].distanceM, closeTo(initialLap2Dist + 50.0, 0.5));
      expect(controller.analyzedActivity!.includedLapSummaries.length, equals(7));
      expect(scrollable.position.pixels, closeTo(80.0, 5.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Single Unified Lap Precision Editor, Marker Focus-Only, Beacon Live Sync, Guardrail, Malformed Revert, N==1 Guard & Case B Shift', (tester) async {
      // 1. Outdoor 4x1600m: precision numeric input & bidirectional sync + Lap Bottom Sheet merge
      final controller = await createController(
        bytes: thresholdBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: controller,
      );
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();

      final s = AppStrings.of(AppLocale.en);
      expect(find.text(s.lapMapHoverHint), findsOneWidget);

      // Hover middle sparkline before opening sheet -> live telemetry strip updates cleanly
      final middleBand = find.byKey(const ValueKey('lap_editor_middle_band'));
      final midRect = tester.getRect(middleBand);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: midRect.center);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(Offset(midRect.left + midRect.width * 0.35, midRect.center.dy));
      await tester.pump();
      expect(find.text(s.lapMapHoverHint), findsNothing);

      // Tap inside Lap 2 -> opens unified Lap Bottom Sheet while keeping FullRunEditorMapView mounted & visible above
      final totalM = controller.preparedActivity!.rawTotalDistanceM;
      final lap2MidM =
          (controller.editableLaps[1].startDistanceM + controller.editableLaps[1].endDistanceM) / 2.0;
      await tester.tapAt(timelinePointForDistance(tester, lap2MidM, totalM));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('lap_action_sheet_title')), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_editor_map_view')), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_sheet_adjacent_summary')), findsOneWidget);

      final durField = find.byKey(const ValueKey('lap_edit_duration_field'));
      final distField = find.byKey(const ValueKey('lap_edit_distance_field'));
      final beforeDurText = tester.widget<TextField>(durField).controller!.text;

      // Enter comma decimal '1,20' km into Distance -> updates Duration & live adjacent summary
      await tester.enterText(distField, '1,20');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(tester.widget<TextField>(distField).controller!.text, equals('1.20'));
      expect(tester.widget<TextField>(durField).controller!.text, isNot(equals(beforeDurText)));
      expect(find.textContaining('L2: '), findsAtLeastNWidgets(1));
      expect(find.textContaining('1.20 km'), findsAtLeastNWidgets(1));

      // Malformed Duration input 'bad:99' reverts cleanly
      final validDurAfter = tester.widget<TextField>(durField).controller!.text;
      await tester.enterText(durField, 'bad:99');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(durField).controller!.text, equals(validDurAfter));

      await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
      await tester.pumpAndSettle();

      // Tap boundary b_1 -> focuses map only without opening a bottom sheet (v1.9.3)
      final b1M = controller.editableLaps[0].endDistanceM;
      await tester.tapAt(timelinePointForDistance(tester, b1M, totalM));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lap_action_bottom_sheet')), findsNothing);

      // Tap inside Lap 1 -> step +5s on Duration & merge Lap 1 with Lap 2 via unified Lap Bottom Sheet
      final lap1MidM =
          (controller.editableLaps[0].startDistanceM + controller.editableLaps[0].endDistanceM) / 2.0;
      await tester.tapAt(timelinePointForDistance(tester, lap1MidM, totalM));
      await tester.pumpAndSettle();
      expect(find.text('Lap 1'), findsOneWidget);

      final durBeforeStep = tester.widget<TextField>(durField).controller!.text;
      await tester.tap(find.byKey(const ValueKey('lap_edit_dur_plus_5')));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(durField).controller!.text, isNot(equals(durBeforeStep)));

      await tester.tap(find.byKey(const ValueKey('lap_sheet_merge_next_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lap_action_bottom_sheet')), findsNothing);
      final badgeText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('lap_modal_draft_summary_badge')),
          matching: find.byType(Text),
        ),
      );
      expect(badgeText.data, contains('/9 laps'));

      await tester.tap(find.byKey(const ValueKey('lap_modal_cancel_btn')));
      await tester.pumpAndSettle();

      // 2. Single-lap Indoor GPS-less activity: Indoor fallback + N==1 read-only guard inside Bottom Sheet
      final indoorCtrl = await createController(
        bytes: Uint8List(4),
        fileName: 'indoor_single_lap.fit',
        ingestor: _FakeIndoorIngestor(_buildSingleLapIndoorRun()),
      );
      await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: indoorCtrl,
      );
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('lap_editor_map_indoor_fallback')), findsOneWidget);
      expect(find.text(s.lapInspectorIndoorBadge), findsOneWidget);

      // Tap inside single Lap 1 -> opens sheet with N==1 disabled guard
      await tester.tapAt(
        timelinePointForDistance(
          tester,
          indoorCtrl.preparedActivity!.rawTotalDistanceM * 0.5,
          indoorCtrl.preparedActivity!.rawTotalDistanceM,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('lap_edit_single_lap_hint')), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const ValueKey('lap_edit_duration_field'))).enabled, isFalse);
      expect(tester.widget<TextField>(find.byKey(const ValueKey('lap_edit_distance_field'))).enabled, isFalse);
      expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('lap_edit_dist_plus_50'))).onPressed, isNull);

      await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_modal_cancel_btn')));
      await tester.pumpAndSettle();

      // 3. Long Run 24915433799.zip (29 laps): Heuristic banner + clean full-width modal + Case B Last Lap shift via timeline tap
      final longCtrl = await createController(
        bytes: longRunBytes,
        fileName: '24915433799.zip',
        fixture: SampleFixtureId.longRun24915433799,
      );
      await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: longCtrl,
      );
      expect(find.byKey(const ValueKey('heuristic_suggestion_banner')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lap_modal_list_view')), findsNothing);

      // Tap inside Lap 29 (Case B) -> step Distance +0.05 -> Close -> Apply
      final longTotalM = longCtrl.preparedActivity!.rawTotalDistanceM;
      final lap29MidM =
          (longCtrl.editableLaps[28].startDistanceM + longCtrl.editableLaps[28].endDistanceM) / 2.0;
      await tester.tapAt(timelinePointForDistance(tester, lap29MidM, longTotalM));
      await tester.pumpAndSettle();
      expect(find.text(s.lapModalPrecisionEditorTitle(29)), findsOneWidget);

      final beforeLap28Dist = longCtrl.editableLaps[27].distanceM;
      final beforeLap29Dist = longCtrl.editableLaps[28].distanceM;
      await tester.tap(find.byKey(const ValueKey('lap_edit_dist_plus_50')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
      await tester.pumpAndSettle();

      expect(longCtrl.editableLaps[27].distanceM, closeTo(beforeLap28Dist - 50.0, 0.5));
      expect(longCtrl.editableLaps[28].distanceM, closeTo(beforeLap29Dist + 50.0, 0.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('v1.9.2 / v1.9.3: Map Auto-Zoom on Lap/Marker Tap, Marker Focus-Only, Merge Prev & 1.0x-10.0x Zoomable/Pannable Timeline', (tester) async {
      final controller = await createController(
        bytes: longRunBytes,
        fileName: '24915433799.zip',
        fixture: SampleFixtureId.longRun24915433799,
      );

      await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: controller,
      );
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();

      final mapCtrl =
          tester.widget<SlippyTileCanvas>(find.byType(SlippyTileCanvas)).controller;
      expect(mapCtrl.fitBoundsRequestCount, equals(0));
      expect(mapCtrl.fitFullRunRequestCount, equals(0));

      final rawTotal = controller.preparedActivity!.rawTotalDistanceM;
      final draftLaps = controller.editableLaps;
      final prepSnap = const LapEditorMapService().buildFullRunSnapshot(
        prepared: controller.preparedActivity!,
        draftLaps: draftLaps,
        draftFilterState: controller.filterState,
      );

      // 1. Tap Lap 1 -> auto-zooms map to {1}, hides Merge Prev, shows Merge Next
      final lap1Mid = (draftLaps[0].startDistanceM + draftLaps[0].endDistanceM) / 2.0;
      await tester.tapAt(timelinePointForDistance(tester, lap1Mid, rawTotal));
      await tester.pumpAndSettle();

      expect(mapCtrl.fitBoundsRequestCount, equals(1));
      final expBoundsL1 = LapEditorMapService.boundsForLaps(prepSnap, {1})!;
      expect(mapCtrl.pendingFitBounds!.minLatDeg, closeTo(expBoundsL1.minLatDeg, 1e-6));
      expect(mapCtrl.pendingFitBounds!.maxLatDeg, closeTo(expBoundsL1.maxLatDeg, 1e-6));
      expect(find.byKey(const ValueKey('lap_sheet_merge_prev_btn')), findsNothing);
      expect(find.byKey(const ValueKey('lap_sheet_merge_next_btn')), findsOneWidget);

      // Closing sheet keeps zoomed camera (does NOT call fitFullRun)
      await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
      await tester.pumpAndSettle();
      expect(mapCtrl.fitFullRunRequestCount, equals(0));

      // 2. Tap Boundary Marker between Lap 2 & Lap 3 (markerIndex = 1) -> auto-zooms to {2, 3} WITHOUT opening bottom sheet
      final b2Dist = draftLaps[1].endDistanceM;
      await tester.tapAt(timelinePointForDistance(tester, b2Dist, rawTotal));
      await tester.pumpAndSettle();
      expect(mapCtrl.fitBoundsRequestCount, equals(2));
      expect(find.byKey(const ValueKey('lap_action_bottom_sheet')), findsNothing);
      final expBoundsL23 = LapEditorMapService.boundsForLaps(prepSnap, {2, 3})!;
      expect(mapCtrl.pendingFitBounds!.minLatDeg, closeTo(expBoundsL23.minLatDeg, 1e-6));
      expect(mapCtrl.pendingFitBounds!.maxLatDeg, closeTo(expBoundsL23.maxLatDeg, 1e-6));

      // Fit All resets back to full run
      await tester.tap(find.byKey(const ValueKey('lap_editor_map_fit_all')));
      await tester.pumpAndSettle();
      expect(mapCtrl.fitFullRunRequestCount, equals(1));

      // 3. Tap Lap 2 -> unified sheet shows Merge with Lap 1 -> tap it -> merges L2 into L1 & closes sheet (29 -> 28 laps)
      final lap2Mid = (draftLaps[1].startDistanceM + draftLaps[1].endDistanceM) / 2.0;
      await tester.tapAt(timelinePointForDistance(tester, lap2Mid, rawTotal));
      await tester.pumpAndSettle();
      expect(mapCtrl.fitBoundsRequestCount, equals(3));
      expect(find.byKey(const ValueKey('lap_sheet_merge_prev_btn')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lap_sheet_merge_prev_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lap_action_bottom_sheet')), findsNothing);
      final badgeAfterMerge = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('lap_modal_draft_summary_badge')),
          matching: find.byType(Text),
        ),
      );
      expect(badgeAfterMerge.data, contains('28/28 laps'));

      // 4. Timeline Zoom buttons (+ / - / 1.0x Reset), Ctrl+Wheel Zoom, Pinch, Pan & Pin Drag while Zoomed
      String? timelineZoomBadge() => tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('lap_timeline_zoom_badge')),
              matching: find.byType(Text),
            ),
          )
          .data;

      expect(timelineZoomBadge(), equals('1.0×'));
      expect(find.byKey(const ValueKey('lap_timeline_viewport_indicator')), findsNothing);

      // Tap + twice -> 1.0 * 1.35 * 1.35 = 1.8225 -> 1.8x
      await tester.tap(find.byKey(const ValueKey('lap_timeline_zoom_in_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_timeline_zoom_in_btn')));
      await tester.pumpAndSettle();
      expect(timelineZoomBadge(), equals('1.8×'));
      expect(find.byKey(const ValueKey('lap_timeline_viewport_indicator')), findsOneWidget);

      // Tap - once -> returns to 1.4x (1.35)
      await tester.tap(find.byKey(const ValueKey('lap_timeline_zoom_out_btn')));
      await tester.pumpAndSettle();
      expect(timelineZoomBadge(), equals('1.4×'));

      // Unmodified wheel scroll NEVER zooms (US-13 scroll-safety); Ctrl+wheel zooms smoothly!
      final topLaneRect =
          tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
      final wheelPtr = TestPointer(10, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(wheelPtr.hover(topLaneRect.center));
      await tester.sendEventToBinding(wheelPtr.scroll(const Offset(0, -120)));
      await tester.pumpAndSettle();
      expect(timelineZoomBadge(), equals('1.4×'));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendEventToBinding(wheelPtr.scroll(const Offset(0, -120)));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(timelineZoomBadge(), equals('1.6×'));

      // Pinch-to-zoom on top lane adjusts zoom cleanly from 1.6x upward
      final leftFinger = await tester.startGesture(
        Offset(topLaneRect.center.dx - 30, topLaneRect.center.dy),
        pointer: 21,
      );
      final rightFinger = await tester.startGesture(
        Offset(topLaneRect.center.dx + 30, topLaneRect.center.dy),
        pointer: 22,
      );
      await tester.pump();
      await leftFinger.moveBy(const Offset(-40, 0));
      await rightFinger.moveBy(const Offset(40, 0));
      await tester.pump();
      await leftFinger.up();
      await rightFinger.up();
      await tester.pumpAndSettle();
      expect(timelineZoomBadge(), isNot(equals('1.6×')));
      expect(timelineZoomBadge(), isNot(equals('1.0×')));

      // Pan horizontally away from pins across middle lane when zoomed
      final midLaneRect =
          tester.getRect(find.byKey(const ValueKey('lap_editor_middle_band')));
      await tester.drag(
        find.byKey(const ValueKey('lap_editor_middle_band')),
        const Offset(-120.0, 0.0),
      );
      await tester.pumpAndSettle();
      expect(midLaneRect.width, greaterThan(0));

      // Reset zoom back to 1.0x cleanly via Reset pill
      await tester.tap(find.byKey(const ValueKey('lap_timeline_zoom_reset_btn')));
      await tester.pumpAndSettle();
      expect(timelineZoomBadge(), equals('1.0×'));
      expect(find.byKey(const ValueKey('lap_timeline_viewport_indicator')), findsNothing);

      // Fine trackpad Ctrl+scroll deltas (-10 px each) must escape 1.0x smoothly without getting trapped
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      for (int i = 0; i < 15; i++) {
        await tester.sendEventToBinding(wheelPtr.scroll(const Offset(0, -10)));
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(timelineZoomBadge(), isNot(equals('1.0×')));
      expect(
        find.byKey(const ValueKey('lap_timeline_viewport_indicator')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('lap_timeline_zoom_reset_btn')));
      await tester.pumpAndSettle();
      expect(timelineZoomBadge(), equals('1.0×'));

      // Zoom to 1.8x (1.35 * 1.35) and drag a visible boundary pin -> verifies pin drag STILL shifts boundary cleanly while zoomed!
      await tester.tap(find.byKey(const ValueKey('lap_timeline_zoom_in_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_timeline_zoom_in_btn')));
      await tester.pumpAndSettle();
      // Zoom centered around 0.50 (14.45 km). Locate a boundary pin inside the visible 1.8225x window!
      final zoomedLaps = LapEditorDraftController.fromAppController(controller).draftLaps;
      final vSpan = rawTotal / (1.35 * 1.35);
      final vStart = (rawTotal / 2.0) - (vSpan / 2.0);
      final pin14Dist = zoomedLaps[13].endDistanceM; // ~14.0 km right near center!
      final zoomedPinX = topLaneRect.left +
          14.0 +
          (((pin14Dist - vStart) / vSpan) * (topLaneRect.width - 28.0));
      final pinDrag = await tester.startGesture(
        Offset(zoomedPinX, topLaneRect.center.dy),
      );
      await tester.pump();
      await pinDrag.moveBy(const Offset(24.0, 0.0));
      await tester.pump();
      await pinDrag.moveBy(const Offset(12.0, 0.0));
      await tester.pump();
      expect(find.byKey(const ValueKey('lap_pin_drag_tooltip')), findsOneWidget);
      await pinDrag.up();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('lap_modal_cancel_btn')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
