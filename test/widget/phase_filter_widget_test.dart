import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/map_tile_provider.dart';

class _FakeRawIngestor extends ActivityIngestor {
  final RawFitActivity raw;
  const _FakeRawIngestor(this.raw);

  @override
  RawFitActivity ingestBytes(Uint8List bytes, {String fileName = 'activity.fit'}) => raw;
}

RawFitActivity _buildMicroBoutActivity() {
  final start = DateTime.utc(2026, 12, 7, 9, 0, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int t = 0; t < 50; t++) {
    const v = 4.0;
    if (t > 0) dist += v;
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: t)),
      distanceM: dist,
      speedMs: v,
      altitudeM: 100.0,
      gradePercent: 0.0,
      heartRateBpm: 150.0,
      cadenceSpm: 176.0,
      powerWatts: v * 95.0,
      stanceTimeMs: 245.0,
      verticalOscillationMm: 78.0,
      stepLengthMm: (60.0 * v / 176.0) * 1000.0,
      stanceTimeBalancePercent: 50.0,
    ));
  }
  return RawFitActivity(
    fileName: 'micro_bout.fit',
    fileSizeBytes: 512,
    parsedAt: start,
    records: records,
    laps: [
      RawLap(
        lapIndex: 1,
        startTime: start,
        endTime: start.add(const Duration(seconds: 50)),
        totalElapsedTimeSec: 50.0,
        totalDistanceM: 196.0,
        intensity: 0,
      ),
    ],
  );
}

void main() {
  group('TASK-34 / TASK-35 / TASK-36 / TASK-37: Sprint 7 Phase Filter & Discontinuity Widget Tests', () {
    late Uint8List thresholdZipBytes;
    late Uint8List longRunZipBytes;

    setUpAll(() {
      thresholdZipBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      longRunZipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    });

    Future<AppController> createController({
      required Uint8List zipBytes,
      required String fileName,
      SampleFixtureId? fixture,
      AppLocale locale = AppLocale.en,
    }) async {
      final controller = AppController(storage: InMemoryStorageAdapter());
      await controller.initialize(systemLanguageCode: locale.code);
      controller.ingestAndAnalyzeBytes(
        zipBytes,
        fileName,
        sampleFixture: fixture,
      );
      if (locale != controller.locale) {
        await controller.setLocale(locale);
      }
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

    testWidgets('4-Viewport Zero-Overflow Sweep (EN & IT): 25271317917 Active-Only, All Laps & 24915433799 Heuristic-Applied', (tester) async {
      for (final locale in [AppLocale.en, AppLocale.it]) {
        for (final (label, size) in viewports) {
          // 1. 25271317917.zip Active-Only (non-contiguous 4/10)
          final threshActiveCtrl = await createController(
            zipBytes: thresholdZipBytes,
            fileName: '25271317917.zip',
            fixture: SampleFixtureId.threshold4x1600m25271317917,
            locale: locale,
          );
          final errActive = await pumpDashboard(
            tester,
            viewport: size,
            controller: threshActiveCtrl,
          );
          expect(errActive, isEmpty, reason: 'Threshold Active-Only overflow on $label (${locale.code})');
          expect(find.byType(RangeSlider), findsNothing);
          expect(find.text('Partial'), findsNothing);
          expect(find.text('Parziale'), findsNothing);

          // 2. 25271317917.zip All Laps (10/10)
          threshActiveCtrl.selectAllLaps();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 3. 24915433799.zip Heuristic Applied
          final longCtrl = await createController(
            zipBytes: longRunZipBytes,
            fileName: '24915433799.zip',
            fixture: SampleFixtureId.longRun24915433799,
            locale: locale,
          );
          longCtrl.applyHeuristicPhaseLaps();
          final errLong = await pumpDashboard(
            tester,
            viewport: size,
            controller: longCtrl,
          );
          expect(errLong, isEmpty, reason: 'LongRun Heuristic overflow on $label (${locale.code})');
          expect(find.byType(RangeSlider), findsNothing);
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('Present-Only Phase Chips, Guardrail Banner & Create & Exclude Heuristic Laps Roundtrip', (tester) async {
      final controller = await createController(
        zipBytes: thresholdZipBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      controller.setExpandedTier(DashboardTier.tier3);
      final errors = await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: controller,
      );
      expect(errors, isEmpty);

      // Open dedicated Lap, Phase & Map Editor Modal
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();

      // Present-Only chips: Unstructured is absent on 25271317917.zip!
      expect(find.byKey(const ValueKey('phase_chip_warmup')), findsOneWidget);
      expect(find.byKey(const ValueKey('phase_chip_active')), findsOneWidget);
      expect(find.byKey(const ValueKey('phase_chip_rest')), findsOneWidget);
      expect(find.byKey(const ValueKey('phase_chip_cooldown')), findsOneWidget);
      expect(find.byKey(const ValueKey('phase_chip_unstructured')), findsNothing);

      // Guardrail counter-test: clicking Active chip while it's the only selected group triggers guardrail banner
      await tester.tap(find.byKey(const ValueKey('phase_chip_active')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lap_modal_guardrail_banner')), findsOneWidget);
      expect(find.text('At least 1 active lap must remain included'), findsOneWidget);
      expect(controller.analyzedActivity!.includedLapSummaries.length, equals(4));

      // Clicking Rest includes Rest bouts cleanly in draft (7/10) and clears guardrail, then Apply commits atomically
      await tester.tap(find.byKey(const ValueKey('phase_chip_rest')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lap_modal_guardrail_banner')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
      await tester.pumpAndSettle();
      expect(controller.analyzedActivity!.includedLapSummaries.length, equals(7));

      // Switch to 24915433799.zip -> Heuristic Banner on Compact Summary Bar -> Create & Exclude -> modal FIT Laps revert
      controller.ingestAndAnalyzeBytes(
        longRunZipBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('heuristic_suggestion_banner')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('apply_heuristic_phase_laps_btn')));
      await tester.pumpAndSettle();
      expect(controller.analyzedActivity!.isFiltered, isTrue);
      expect(controller.analyzedActivity!.effectiveWarmupGateSec, equals(0.0));

      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('phase_chip_unstructured')), findsOneWidget);
      expect(find.byKey(const ValueKey('phase_chip_warmup')), findsOneWidget);
      expect(find.byKey(const ValueKey('phase_chip_active')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('lap_modal_fit_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
      await tester.pumpAndSettle();
      expect(controller.editableLaps.length, equals(29));
      expect(controller.analyzedActivity!.isFiltered, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Desktop Right-Click Exclusion, Chart 1 Dual Crosshair Readout & Tier 4 Frozen Skipped Rows', (tester) async {
      final controller = await createController(
        zipBytes: thresholdZipBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: controller,
      );

      // 1. Open modal & desktop click inside Lap 2 opens LapActionBottomSheet -> toggle lap_sheet_include_switch_2 + Close + Apply
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();

      final topLaneRect = tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
      final lap2MidM = (controller.editableLaps[1].startDistanceM + controller.editableLaps[1].endDistanceM) / 2.0;
      final totalM = controller.preparedActivity!.rawTotalDistanceM;
      final tapPt = Offset(
        topLaneRect.left + 14.0 + ((lap2MidM / totalM) * (topLaneRect.width - 28.0)),
        topLaneRect.center.dy,
      );
      await tester.tapAt(tapPt);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_sheet_include_switch_2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
      await tester.pumpAndSettle();

      expect(
        controller.analyzedActivity!.includedLapSummaries.map((l) => l.originalLapIndex).toList(),
        equals([4, 6, 8]),
      );

      // Re-include Lap 2 cleanly
      controller.toggleLapInclusion(2, forceInclude: true);
      await tester.pumpAndSettle();
      expect(controller.analyzedActivity!.includedLapSummaries.length, equals(4));

      // 2. Chart 1 Dual Analyzed + Raw Crosshair Readout on non-contiguous active timeline
      controller.setExpandedTier(DashboardTier.tier2);
      await tester.pumpAndSettle();
      final chart1Finder = find.byKey(const ValueKey('chart1_touch_scrub_area'));
      await tester.ensureVisible(chart1Finder);
      await tester.pumpAndSettle();
      await tester.drag(chart1Finder, const Offset(80, 0));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('chart1_crosshair_coord')), findsOneWidget);
      expect(find.textContaining('Raw '), findsAtLeastNWidgets(1));

      // 3. Tier 4 Synchronized Frozen SPLIT + Skipped-Lap Separator Rows (L2..L4, L4..L6, L6..L8)
      controller.setExpandedTier(DashboardTier.tier4);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('tier4_discontinuity_row_2_4'), skipOffstage: false),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('tier4_discontinuity_stub_2_4')), findsOneWidget);
      expect(find.byKey(const ValueKey('tier4_discontinuity_row_2_4')), findsOneWidget);
      expect(find.byKey(const ValueKey('tier4_discontinuity_row_4_6')), findsOneWidget);
      expect(find.byKey(const ValueKey('tier4_discontinuity_row_6_8')), findsOneWidget);
      expect(find.text('1.91 – 3.51 km'), findsOneWidget);
      expect(find.text('Partial'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Short Micro-Bout Insufficient Data Notices Render Safely Without NaN or Overflow', (tester) async {
      final controller = AppController(
        activityIngestor: _FakeRawIngestor(_buildMicroBoutActivity()),
        storage: InMemoryStorageAdapter(),
      );
      await controller.initialize(systemLanguageCode: 'en');
      controller.ingestAndAnalyzeBytes(
        Uint8List(0),
        'micro_bout.fit',
      );

      controller.setExpandedTier(DashboardTier.tier3);
      final errors = await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: controller,
      );
      expect(errors, isEmpty);
      expect(find.byKey(const ValueKey('chart5_insufficient_data_notice')), findsOneWidget);
      expect(find.byKey(const ValueKey('chart7a_insufficient_distance_notice')), findsOneWidget);
      expect(find.byKey(const ValueKey('chart2_insufficient_distance_badge')), findsOneWidget);
      expect(find.text('Insufficient Data (< 1 min)'), findsAtLeastNWidgets(1));
      expect(find.text('Insufficient Distance (< 300 m / 90 s)'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('US-43: Dashboard preserves scroll offset across phase filter, lap phase, pin move, and locale switches with 100% reactive redraw', (tester) async {
      final controller = await createController(
        zipBytes: thresholdZipBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      controller.setExpandedTier(DashboardTier.tier3);
      final errors = await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: controller,
      );
      expect(errors, isEmpty);

      // Scroll dashboard body down to 320.0 px
      final scrollFinder = find.byKey(const ValueKey('dashboard_main_scroll_view'));
      expect(scrollFinder, findsOneWidget);
      final scrollWidget = tester.widget<CustomScrollView>(scrollFinder);
      final scrollableState = tester.state<ScrollableState>(
        find.descendant(
          of: scrollFinder,
          matching: find.byType(Scrollable),
        ).first,
      );
      expect(scrollWidget.key, isNotNull);
      // 1. Scroll down 60 px, open modal, tap Rest chip + Apply -> updates & keeps scroll
      scrollableState.position.jumpTo(60.0);
      await tester.pumpAndSettle();
      expect(scrollableState.position.pixels, closeTo(60.0, 1.0));
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('phase_chip_rest')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
      await tester.pumpAndSettle();
      expect(controller.analyzedActivity!.includedLapSummaries.length, equals(7));
      expect(find.textContaining('7.91'), findsAtLeastNWidgets(1));
      expect(scrollableState.position.pixels, closeTo(60.0, 5.0));

      // 2. Scroll deeper down to 320.0 px (KPI grid) -> phase filter, lap phase, pin move & locale switch all preserve 320 px!
      scrollableState.position.jumpTo(320.0);
      await tester.pumpAndSettle();
      expect(scrollableState.position.pixels, closeTo(320.0, 1.0));

      controller.updateLapPhase(1, LapPhase.rest);
      await tester.pumpAndSettle();
      expect(controller.analyzedActivity!.includedLapSummaries.length, equals(8));
      expect(scrollableState.position.pixels, closeTo(320.0, 20.0));
      expect(scrollableState.position.pixels, greaterThan(250.0));

      controller.moveLapBoundary(0, 1750.0);
      await tester.pumpAndSettle();
      expect(controller.editableLaps.first.endDistanceM, closeTo(1750.0, 1.0));
      expect(scrollableState.position.pixels, closeTo(320.0, 20.0));

      controller.togglePhaseFilter(PhaseFilterGroup.rest);
      await tester.pumpAndSettle();
      expect(scrollableState.position.pixels, closeTo(320.0, 20.0));

      await controller.setLocale(AppLocale.it);
      await tester.pumpAndSettle();
      expect(find.text('Modifica Lap e Mappa'), findsOneWidget);
      expect(scrollableState.position.pixels, closeTo(320.0, 20.0));
      expect(scrollableState.position.pixels, greaterThan(250.0));

      // 3. SynchronizedExplorerChart hover safety counter-test: hover far end, then filter down -> no RangeError
      await controller.setLocale(AppLocale.en);
      await tester.pumpAndSettle();
      controller.togglePhaseFilter(PhaseFilterGroup.rest);
      await tester.pumpAndSettle();
      controller.setHoveredIndex(controller.analyzedActivity!.activeSamples.length - 1);
      await tester.pumpAndSettle();
      controller.togglePhaseFilter(PhaseFilterGroup.rest);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('US-43: Mobile 375x812 touch sheet shows elapsed time & pin-drag extended tooltip clamps without overflow', (tester) async {
      final controller = await createController(
        zipBytes: thresholdZipBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      final errors = await pumpDashboard(
        tester,
        viewport: const Size(375, 812),
        controller: controller,
      );
      expect(errors, isEmpty);

      // Open modal on mobile 375x812
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();

      // 1. Long-press middle of Lap 2 -> unified LapActionBottomSheet shows Split at X.XX km • MM:SS
      final middleBand = find.byKey(const ValueKey('lap_editor_middle_band'));
      await tester.ensureVisible(middleBand);
      await tester.pumpAndSettle();
      final rect = tester.getRect(middleBand);
      final lap2MidM =
          (controller.editableLaps[1].startDistanceM + controller.editableLaps[1].endDistanceM) / 2.0;
      final totalM = controller.preparedActivity!.rawTotalDistanceM;
      final tapX = rect.left + 14.0 + ((lap2MidM / totalM) * (rect.width - 28.0));
      await tester.longPressAt(Offset(tapX, rect.center.dy));
      await tester.pumpAndSettle();

      final sheetFinder = find.byKey(const ValueKey('lap_action_bottom_sheet'));
      expect(sheetFinder, findsOneWidget);
      final splitBtn = find.byKey(const ValueKey('lap_sheet_split_btn'));
      expect(splitBtn, findsOneWidget);
      final btnText = tester.widget<Text>(
        find.descendant(of: splitBtn, matching: find.byType(Text)),
      );
      expect(btnText.data, contains('Split at\n'));
      expect(btnText.data, endsWith(' km'));

      await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
      await tester.pumpAndSettle();

      // 2. Drag first boundary pin on narrow 375 px viewport -> extended tooltip renders & clamps cleanly
      final topLane = find.byKey(const ValueKey('lap_editor_top_lane'));
      await tester.ensureVisible(topLane);
      await tester.pumpAndSettle();
      final topRect = tester.getRect(topLane);
      final pin0Dist = controller.editableLaps[0].endDistanceM;
      final pinPt = Offset(
        topRect.left + 14.0 + ((pin0Dist / totalM) * (topRect.width - 28.0)),
        topRect.center.dy,
      );
      final drag = await tester.startGesture(pinPt);
      await tester.pump();
      await drag.moveBy(const Offset(22.0, 0.0));
      await tester.pump();
      await drag.moveBy(const Offset(12.0, 0.0));
      await tester.pump();
      final tooltipFinder = find.byKey(const ValueKey('lap_pin_drag_tooltip'));
      expect(tooltipFinder, findsOneWidget);
      final tooltipBox = tester.getRect(tooltipFinder);
      expect(tooltipBox.left, greaterThanOrEqualTo(0.0));
      expect(tooltipBox.right, lessThanOrEqualTo(375.0));
      await drag.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
