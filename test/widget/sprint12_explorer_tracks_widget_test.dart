import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/explorer_metric.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier2_timeseries/synchronized_explorer_chart.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/map_tile_provider.dart';

class _FakeIndoorIngestor extends ActivityIngestor {
  final RawFitActivity raw;
  const _FakeIndoorIngestor(this.raw);

  @override
  RawFitActivity ingestBytes(Uint8List bytes, {String fileName = 'indoor.fit'}) =>
      raw;
}

RawFitActivity _buildSyntheticIndoorActivity() {
  final start = DateTime.utc(2026, 12, 15, 7, 30, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int i = 0; i < 90; i++) {
    const v = 3.35;
    if (i > 0) dist += v;
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: i)),
      latitudeDeg: null,
      longitudeDeg: null,
      distanceM: dist,
      speedMs: v,
      altitudeM: null,
      heartRateBpm: 146.0 + (i % 6),
      cadenceSpm: 174.0,
      powerWatts: 262.0,
      stepLengthMm: 1140.0,
    ));
  }
  return RawFitActivity(
    fileName: 'indoor_sprint12.fit',
    fileSizeBytes: 512,
    parsedAt: start,
    records: records,
    laps: [
      RawLap(
        lapIndex: 1,
        startTime: start,
        endTime: start.add(const Duration(seconds: 89)),
        totalElapsedTimeSec: 89.0,
        totalTimerTimeSec: 89.0,
        totalDistanceM: dist,
        intensity: 0,
      ),
    ],
  );
}

void main() {
  group('TASK-67: Sprint 12 Chart 1 Free 14-Track Selection, Max-2 FIFO & 4-Viewport Widget Suite', () {
    late Uint8List longRunBytes;
    late Uint8List thresholdBytes;
    late Uint8List tcxBytes;

    setUpAll(() {
      longRunBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      thresholdBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      tcxBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
    });

    Future<AppController> createController({
      required Uint8List bytes,
      required String fileName,
      SampleFixtureId? fixture,
      AppLocale locale = AppLocale.en,
      ActivityIngestor? ingestor,
    }) async {
      final ctrl = AppController(
        storage: InMemoryStorageAdapter(),
        activityIngestor: ingestor ?? const ActivityIngestor(),
      );
      await ctrl.initialize(systemLanguageCode: locale.code);
      ctrl.ingestAndAnalyzeBytes(bytes, fileName, sampleFixture: fixture);
      if (ctrl.locale != locale) {
        await ctrl.setLocale(locale);
      }
      return ctrl;
    }

    Future<List<FlutterErrorDetails>> pumpWithCapturedErrors(
      WidgetTester tester, {
      required Size viewport,
      required Widget child,
    }) async {
      final errors = <FlutterErrorDetails>[];
      final oldOnError = FlutterError.onError;
      FlutterError.onError = errors.add;

      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      try {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(
          LapMapTileProviderScope(
            tileBuilder: offlineProceduralMapTileBuilder,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: LabTheme.darkTheme,
              home: child,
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

    testWidgets('4-Viewport Zero-Overflow Sweep (EN & IT): 14 Chips, Zero Presets, Unified Pace+GAP & TCX Guards', (tester) async {
      for (final locale in [AppLocale.en, AppLocale.it]) {
        final s = AppStrings.of(locale);
        for (final (label, size) in viewports) {
          final ctrl = await createController(
            bytes: longRunBytes,
            fileName: '24915433799.zip',
            fixture: SampleFixtureId.longRun24915433799,
            locale: locale,
          );
          final errors = await pumpWithCapturedErrors(
            tester,
            viewport: size,
            child: SingleChildScrollView(
              child: SynchronizedExplorerChart(
                activity: ctrl.analyzedActivity!,
                controller: ctrl,
              ),
            ),
          );
          expect(
            errors,
            isEmpty,
            reason: 'Chart 1 overflow at $label (${locale.code}): $errors',
          );

          // Strictly zero legacy DropdownButton / preset bar
          expect(find.byType(DropdownButton<dynamic>), findsNothing);
          expect(find.text('Pace & GAP'), findsNothing);
          expect(find.text('Passo & GAP'), findsNothing);

          // All 15 individual chips + Max 2 badge (default is now [pace, heartRate] — pair GAP to verify Unified Pace/GAP pill)
          expect(find.byKey(const ValueKey('chart1_track_chips_wrap')), findsOneWidget);
          for (final metric in ExplorerMetric.values) {
            expect(
              find.byKey(ValueKey('chart1_track_chip_${metric.name}')),
              findsOneWidget,
            );
          }
          expect(find.byKey(const ValueKey('chart1_max_two_hint')), findsOneWidget);
          expect(find.text(s.explorerMaxTwoHint), findsOneWidget);
          expect(find.byKey(const ValueKey('chart1_unified_pace_gap_pill')), findsNothing);
          await tester.tap(find.byKey(const ValueKey('chart1_track_chip_heartRate')));
          await tester.tap(find.byKey(const ValueKey('chart1_track_chip_gap')));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('chart1_unified_pace_gap_pill')), findsOneWidget);
          expect(find.text(s.explorerUnifiedPaceGapHint), findsOneWidget);
        }
      }

      // TCX 4-viewport zero-overflow check in IT & EN
      for (final locale in [AppLocale.en, AppLocale.it]) {
        for (final (label, size) in viewports) {
          final tcxCtrl = await createController(
            bytes: tcxBytes,
            fileName: '25136401457.zip',
            fixture: SampleFixtureId.tcxTrackRun25136401457,
            locale: locale,
          );
          final errors = await pumpWithCapturedErrors(
            tester,
            viewport: size,
            child: SingleChildScrollView(
              child: SynchronizedExplorerChart(
                activity: tcxCtrl.analyzedActivity!,
                controller: tcxCtrl,
              ),
            ),
          );
          expect(
            errors,
            isEmpty,
            reason: 'TCX Chart 1 overflow at $label (${locale.code}): $errors',
          );
        }
      }
    });

    testWidgets('FIFO Eviction, Cross-Domain GAP+HR Dual Axes, Zero-Track Hint & TCX Disabled Chip Counter-Test', (tester) async {
      final ctrl = await createController(
        bytes: tcxBytes,
        fileName: '25136401457.zip',
        fixture: SampleFixtureId.tcxTrackRun25136401457,
      );

      final errors = await pumpWithCapturedErrors(
        tester,
        viewport: const Size(1440, 900),
        child: Scaffold(
          backgroundColor: LabTheme.background,
          body: SingleChildScrollView(
            child: SynchronizedExplorerChart(
              activity: ctrl.analyzedActivity!,
              controller: ctrl,
            ),
          ),
        ),
      );
      expect(errors, isEmpty);

      final readoutFinder = find.byKey(const ValueKey('chart1_scrub_readout'));
      expect(readoutFinder, findsOneWidget);
      // Fresh load defaults to [pace, heartRate] (no unified Pace+GAP pill)
      expect(find.byKey(const ValueKey('chart1_unified_pace_gap_pill')), findsNothing);
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('Heart Rate', findRichText: true),
        ),
        findsOneWidget,
      );

      // 1. Tap GAP -> FIFO evicts Pace, leaves [heartRate, gap] (cross-domain dual axes)
      await tester.tap(find.byKey(const ValueKey('chart1_track_chip_gap')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('chart1_unified_pace_gap_pill')), findsNothing);
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('Heart Rate', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('GAP', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('Pace', findRichText: true),
        ),
        findsNothing,
      );

      // 2. Counter-Test: tapping disabled TCX RD/Power chips is a strict no-op
      for (final disabledName in [
        'power',
        'reGap',
        'gct',
        'flightTime',
        'legStiffness',
        'verticalOscillation',
        'gctBalance',
      ]) {
        await tester.tap(find.byKey(ValueKey('chart1_track_chip_$disabledName')));
        await tester.pump();
        expect(
          find.descendant(
            of: readoutFinder,
            matching: find.textContaining('Heart Rate', findRichText: true),
          ),
          findsOneWidget,
        );
      }

      // 3. Deselect GAP and Heart Rate -> 0-track empty elevation hint + Grade readout
      await tester.tap(find.byKey(const ValueKey('chart1_track_chip_gap')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('chart1_track_chip_heartRate')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('chart1_empty_tracks_hint')), findsOneWidget);
      expect(find.text('Select up to 2 tracks to overlay'), findsOneWidget);
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('Grade', findRichText: true),
        ),
        findsOneWidget,
      );

      // 4. Selecting Grade + Cadence restores traces & clears empty hint
      await tester.tap(find.byKey(const ValueKey('chart1_track_chip_grade')));
      await tester.tap(find.byKey(const ValueKey('chart1_track_chip_cadence')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('chart1_empty_tracks_hint')), findsNothing);
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('Cadence', findRichText: true),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Indoor Fallback, New-File Reset vs Phase-Filter Continuity, X-Axis/Raw/Zoom & Reading Guide Compatibility', (tester) async {
      // 1. Indoor synthetic activity defaults to [pace, heartRate] without unified pill & disables GAP/Grade
      final indoorCtrl = await createController(
        bytes: Uint8List(4),
        fileName: 'indoor_sprint12.fit',
        ingestor: _FakeIndoorIngestor(_buildSyntheticIndoorActivity()),
      );
      indoorCtrl.setExpandedTier(DashboardTier.tier2);
      await pumpWithCapturedErrors(
        tester,
        viewport: const Size(1440, 900),
        child: DashboardScreen(controller: indoorCtrl),
      );

      final readoutFinder = find.byKey(const ValueKey('chart1_scrub_readout'));
      expect(find.byKey(const ValueKey('chart1_unified_pace_gap_pill')), findsNothing);
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('Pace', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('Heart Rate', findRichText: true),
        ),
        findsOneWidget,
      );
      // Tapping disabled GAP or Grade chip does nothing
      final gapChip = find.byKey(const ValueKey('chart1_track_chip_gap'));
      await tester.ensureVisible(gapChip);
      await tester.pumpAndSettle();
      await tester.tap(gapChip);
      await tester.tap(find.byKey(const ValueKey('chart1_track_chip_grade')));
      await tester.pump();
      expect(find.byKey(const ValueKey('chart1_unified_pace_gap_pill')), findsNothing);

      // 2. Load outdoor interval fixture 25271317917.zip -> new file resets to [pace, heartRate]
      final threshCtrl = await createController(
        bytes: thresholdBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      threshCtrl.setExpandedTier(DashboardTier.tier2);
      await pumpWithCapturedErrors(
        tester,
        viewport: const Size(1440, 900),
        child: DashboardScreen(controller: threshCtrl),
      );
      final gapChipOut = find.byKey(const ValueKey('chart1_track_chip_gap'));
      await tester.ensureVisible(gapChipOut);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('chart1_unified_pace_gap_pill')), findsNothing);

      // Select [heartRate, gap] via FIFO, then toggle Rest phase filter -> selection preserved!
      await tester.tap(gapChipOut);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('chart1_unified_pace_gap_pill')), findsNothing);

      threshCtrl.togglePhaseFilter(PhaseFilterGroup.rest);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('Heart Rate', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: readoutFinder,
          matching: find.textContaining('GAP', findRichText: true),
        ),
        findsOneWidget,
      );

      // Distance/Time toggle & Raw/Smoothed toggle & Zoom button compatibility
      final xToggle = find.text('X: Distance (km)');
      await tester.ensureVisible(xToggle);
      await tester.pumpAndSettle();
      await tester.tap(xToggle);
      await tester.pumpAndSettle();
      expect(find.text('X: Time (min)'), findsOneWidget);

      final smoothToggle = find.text('Smoothed (15s)');
      await tester.ensureVisible(smoothToggle);
      await tester.tap(smoothToggle);
      await tester.pumpAndSettle();
      expect(find.text('Raw 1 Hz'), findsOneWidget);

      final zoomInBtn = find.byKey(const ValueKey('chart1_zoom_in_btn'));
      await tester.ensureVisible(zoomInBtn);
      await tester.tap(zoomInBtn);
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(
          find.descendant(
            of: find.byKey(const ValueKey('chart1_zoom_badge')),
            matching: find.byType(Text),
          ),
        ).data,
        equals('1.4×'),
      );

      // Scroll-safety counter-test: unmodified wheel over Chart 1 scrolls dashboard, NOT zoom
      final mainScrollFinder = find.byKey(const ValueKey('dashboard_main_scroll_view'));
      final mainScrollable = tester.state<ScrollableState>(
        find.descendant(of: mainScrollFinder, matching: find.byType(Scrollable)).first,
      );
      final chart1Area = find.byKey(const ValueKey('chart1_touch_scrub_area'));
      await tester.ensureVisible(chart1Area);
      await tester.pumpAndSettle();

      final ptr = TestPointer(12, PointerDeviceKind.mouse);
      final scrollBefore = mainScrollable.position.pixels;
      final wheelDelta =
          scrollBefore >= mainScrollable.position.maxScrollExtent - 5.0
              ? const Offset(0, -120)
              : const Offset(0, 120);
      await tester.sendEventToBinding(ptr.hover(tester.getCenter(chart1Area)));
      await tester.sendEventToBinding(ptr.scroll(wheelDelta));
      await tester.pumpAndSettle();
      expect(mainScrollable.position.pixels, isNot(equals(scrollBefore)));

      // Ctrl + wheel zooms Chart 1 without scrolling dashboard
      await tester.ensureVisible(chart1Area);
      await tester.pumpAndSettle();
      final scrollBeforeCtrl = mainScrollable.position.pixels;
      await tester.sendEventToBinding(ptr.hover(tester.getCenter(chart1Area)));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendEventToBinding(ptr.scroll(const Offset(0, -120)));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(mainScrollable.position.pixels, equals(scrollBeforeCtrl));
      expect(
        tester.widget<Text>(
          find.descendant(
            of: find.byKey(const ValueKey('chart1_zoom_badge')),
            matching: find.byType(Text),
          ),
        ).data,
        isNot(equals('1.4×')),
      );

      // Verify Chart 1 Reading Guide reflects Sprint 12 free Max-2 explorer copy
      final guideBtn = find.descendant(
        of: find.byType(SynchronizedExplorerChart),
        matching: find.text('How to read'),
      );
      await tester.ensureVisible(guideBtn);
      await tester.pumpAndSettle();
      mainScrollable.position.jumpTo(
        math.max(0.0, mainScrollable.position.pixels - 120.0),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(guideBtn);
      await tester.pumpAndSettle();
      await tester.tap(guideBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('Select any 1 or 2 tracks'), findsOneWidget);
      expect(find.textContaining('GAP + Heart Rate'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
