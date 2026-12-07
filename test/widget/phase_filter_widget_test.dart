import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';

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
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: LabTheme.darkTheme,
            home: DashboardScreen(controller: controller),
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

      final errors = await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: controller,
      );
      expect(errors, isEmpty);

      // Present-Only chips: Unstructured is absent on 25271317917.zip!
      expect(find.byKey(const ValueKey('phase_chip_warmup')), findsOneWidget);
      expect(find.byKey(const ValueKey('phase_chip_active')), findsOneWidget);
      expect(find.byKey(const ValueKey('phase_chip_rest')), findsOneWidget);
      expect(find.byKey(const ValueKey('phase_chip_cooldown')), findsOneWidget);
      expect(find.byKey(const ValueKey('phase_chip_unstructured')), findsNothing);

      // Guardrail counter-test: clicking Active chip while it's the only selected group triggers guardrail banner
      await tester.tap(find.byKey(const ValueKey('phase_chip_active')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('phase_filter_guardrail_banner')), findsOneWidget);
      expect(find.text('At least 1 active lap must remain included'), findsOneWidget);
      expect(controller.analyzedActivity!.includedLapSummaries.length, equals(4));

      // Clicking Rest includes Rest bouts cleanly (7/10) and clears guardrail
      await tester.tap(find.byKey(const ValueKey('phase_chip_rest')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('phase_filter_guardrail_banner')), findsNothing);
      expect(controller.analyzedActivity!.includedLapSummaries.length, equals(7));

      // Switch to 24915433799.zip -> Unstructured chip only + Heuristic Banner -> Create & Exclude -> FIT Laps revert
      controller.ingestAndAnalyzeBytes(
        longRunZipBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('phase_chip_unstructured')), findsOneWidget);
      expect(find.byKey(const ValueKey('phase_chip_active')), findsNothing);
      expect(find.byKey(const ValueKey('heuristic_suggestion_banner')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('apply_heuristic_phase_laps_btn')));
      await tester.pumpAndSettle();
      expect(controller.analyzedActivity!.isFiltered, isTrue);
      expect(controller.analyzedActivity!.effectiveWarmupGateSec, equals(0.0));
      expect(find.byKey(const ValueKey('phase_chip_warmup')), findsOneWidget);
      // Singular lap wording (no "1 laps") in Excluded summary tile
      expect(find.textContaining('1 lap • '), findsAtLeastNWidgets(1));
      expect(find.textContaining('1 laps'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('lap_source_fit_btn')));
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

      // 1. Desktop right-click inside Lap 2 excludes Lap 2 via ctx_toggle_include_lap_2
      final topLaneRect = tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
      final lap2MidM = (controller.editableLaps[1].startDistanceM + controller.editableLaps[1].endDistanceM) / 2.0;
      final totalM = controller.preparedActivity!.rawTotalDistanceM;
      final tapPt = Offset(
        topLaneRect.left + 14.0 + ((lap2MidM / totalM) * (topLaneRect.width - 28.0)),
        topLaneRect.center.dy,
      );
      await tester.tapAt(tapPt, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ctx_toggle_include_lap_2')));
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
      final chart1Finder = find.byKey(const ValueKey('chart1_touch_scrub_area'));
      await tester.ensureVisible(chart1Finder);
      await tester.pumpAndSettle();
      await tester.drag(chart1Finder, const Offset(80, 0));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('chart1_crosshair_coord')), findsOneWidget);
      expect(find.textContaining('Raw '), findsAtLeastNWidgets(1));

      // 3. Tier 4 Synchronized Frozen SPLIT + Skipped-Lap Separator Rows (L2..L4, L4..L6, L6..L8)
      await tester.ensureVisible(find.byKey(const ValueKey('tier4_discontinuity_row_2_4')));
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
  });
}
