import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/lap_inspector_data.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier3_correlations/fatigue_drift_radar_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/pace_bucket_profile_chart.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/map_tile_provider.dart';

class _FakeIndoorIngestor extends ActivityIngestor {
  final RawFitActivity raw;
  const _FakeIndoorIngestor(this.raw);

  @override
  RawFitActivity ingestBytes(Uint8List bytes, {String fileName = 'indoor.fit'}) =>
      raw;
}

RawFitActivity _buildSyntheticIndoorActivity() {
  final start = DateTime.utc(2026, 12, 14, 7, 30, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int i = 0; i < 120; i++) {
    const v = 3.3;
    if (i > 0) dist += v;
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: i)),
      latitudeDeg: null,
      longitudeDeg: null,
      distanceM: dist,
      speedMs: v,
      altitudeM: null,
      heartRateBpm: 148.0 + (i % 6),
      cadenceSpm: 174.0,
      powerWatts: 260.0,
      stepLengthMm: 1120.0,
    ));
  }
  return RawFitActivity(
    fileName: 'indoor_sprint11.fit',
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
        totalDistanceM: 59 * 3.3,
        intensity: 0,
      ),
      RawLap(
        lapIndex: 2,
        startTime: start.add(const Duration(seconds: 60)),
        endTime: start.add(const Duration(seconds: 119)),
        totalElapsedTimeSec: 59.0,
        totalTimerTimeSec: 59.0,
        totalDistanceM: dist - (59 * 3.3),
        intensity: 0,
      ),
    ],
  );
}

void main() {
  group('TASK-63: Sprint 11 Ergonomics 4-Viewport, Scroll-Safety, Sticky Tier 4, Zoom & Pace/GAP Widget Suite', () {
    late Uint8List longRunBytes;
    late Uint8List thresholdBytes;

    setUpAll(() {
      longRunBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      thresholdBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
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
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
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

    String badgeText(WidgetTester tester, String prefix) {
      return tester
              .widget<Text>(
                find.descendant(
                  of: find.byKey(ValueKey('${prefix}_zoom_badge')),
                  matching: find.byType(Text),
                ),
              )
              .data ??
          '';
    }

    const viewports = <(String, Size)>[
      ('Mobile Portrait 375x812', Size(375, 812)),
      ('Mobile Landscape 812x375', Size(812, 375)),
      ('Tablet 768x1024', Size(768, 1024)),
      ('Desktop 1440x900', Size(1440, 900)),
    ];

    testWidgets('4-Viewport Zero-Overflow Sweep (EN & IT): Zoom Toolbars, Sticky Tier 4, Elevation-First Modal & Separated Pace/GAP Inspector', (tester) async {
      for (final locale in [AppLocale.en, AppLocale.it]) {
        for (final (label, size) in viewports) {
          final ctrl = await createController(
            bytes: longRunBytes,
            fileName: '24915433799.zip',
            fixture: SampleFixtureId.longRun24915433799,
            locale: locale,
          );
          final errors = await pumpDashboard(
            tester,
            viewport: size,
            controller: ctrl,
          );
          expect(
            errors,
            isEmpty,
            reason: 'Dashboard overflow at $label (${locale.code}): $errors',
          );

          for (final prefix in ['chart1', 'chart2', 'chart3', 'chart4', 'chart5']) {
            ctrl.setExpandedTier(
              prefix == 'chart1' ? DashboardTier.tier2 : DashboardTier.tier3,
            );
            await tester.pumpAndSettle();
            final plusBtn = find.byKey(ValueKey('${prefix}_zoom_in_btn'));
            await tester.ensureVisible(plusBtn);
            await tester.pumpAndSettle();
            await tester.tap(plusBtn);
            await tester.pumpAndSettle();
            expect(badgeText(tester, prefix), equals('1.4×'));
          }

          // Open Lap Editor Modal & verify Elevation-first toggles + zoom controls
          final modalErrors = <FlutterErrorDetails>[];
          final oldOnError = FlutterError.onError;
          FlutterError.onError = modalErrors.add;
          try {
            final modalBtn = find.byKey(const ValueKey('open_lap_editor_modal_btn'));
            await tester.ensureVisible(modalBtn);
            await tester.pumpAndSettle();
            await tester.tap(modalBtn);
            await tester.pumpAndSettle();

            expect(find.byKey(const ValueKey('lap_track_toggle_elevation')), findsOneWidget);
            expect(find.byKey(const ValueKey('lap_track_toggle_pace')), findsOneWidget);
            expect(find.byKey(const ValueKey('lap_track_toggle_hr')), findsOneWidget);
            expect(badgeText(tester, 'lap_timeline'), equals('1.0×'));

            await tester.tap(find.byKey(const ValueKey('lap_modal_cancel_btn')));
            await tester.pumpAndSettle();
          } finally {
            FlutterError.onError = oldOnError;
          }
          expect(
            modalErrors,
            isEmpty,
            reason: 'Modal overflow at $label (${locale.code}): $modalErrors',
          );

          // Open Lap Inspector & verify unified Pace+GAP hint without overflow (default is [pace, heartRate])
          final inspErrors = <FlutterErrorDetails>[];
          FlutterError.onError = inspErrors.add;
          try {
            ctrl.openLapInspector(1);
            ctrl.toggleLapOverlay(LapOverlayMetric.heartRate);
            ctrl.toggleLapOverlay(LapOverlayMetric.gap);
            await tester.pumpAndSettle();
            expect(
              find.byKey(const ValueKey('lap_inspector_unified_pace_axis_hint')),
              findsOneWidget,
            );
            ctrl.closeLapInspector();
            await tester.pumpAndSettle();
          } finally {
            FlutterError.onError = oldOnError;
          }
          expect(
            inspErrors,
            isEmpty,
            reason: 'Inspector overflow at $label (${locale.code}): $inspErrors',
          );
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('US-13 / US-65 Scroll-Safety Counter-Tests & Charts 6/7A Exclusion', (tester) async {
      final ctrl = await createController(
        bytes: longRunBytes,
        fileName: '24915433799.zip',
        fixture: SampleFixtureId.longRun24915433799,
      );
      final errors = await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: ctrl,
      );
      expect(errors, isEmpty);

      final mainScrollFinder = find.byKey(const ValueKey('dashboard_main_scroll_view'));
      final mainScrollable = tester.state<ScrollableState>(
        find.descendant(of: mainScrollFinder, matching: find.byType(Scrollable)).first,
      );
      final ptr = TestPointer(7, PointerDeviceKind.mouse);

      // Verify all 5 zoom-enabled charts ignore unmodified wheel (bubbles to dashboard scroll)
      // and zoom smoothly on Ctrl + wheel WITHOUT scrolling dashboard.
      for (final prefix in ['chart1', 'chart2', 'chart3', 'chart4', 'chart5']) {
        ctrl.setExpandedTier(
          prefix == 'chart1' ? DashboardTier.tier2 : DashboardTier.tier3,
        );
        await tester.pumpAndSettle();
        final area = find.byKey(ValueKey('${prefix}_touch_scrub_area'));
        await tester.ensureVisible(area);
        await tester.pumpAndSettle();

        final center = tester.getCenter(area);
        final scrollBeforeRaw = mainScrollable.position.pixels;
        final wheelDelta =
            scrollBeforeRaw >= mainScrollable.position.maxScrollExtent - 5.0
                ? const Offset(0, -120)
                : const Offset(0, 120);

        await tester.sendEventToBinding(ptr.hover(center));
        await tester.sendEventToBinding(ptr.scroll(wheelDelta));
        await tester.pumpAndSettle();
        expect(
          mainScrollable.position.pixels,
          isNot(equals(scrollBeforeRaw)),
          reason: 'Unmodified wheel over $prefix must bubble to dashboard scroll',
        );
        expect(badgeText(tester, prefix), equals('1.0×'));

        // Re-center after scroll and test Ctrl + wheel
        await tester.ensureVisible(area);
        await tester.pumpAndSettle();
        final updatedCenter = tester.getCenter(area);
        final scrollBeforeCtrl = mainScrollable.position.pixels;

        await tester.sendEventToBinding(ptr.hover(updatedCenter));
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendEventToBinding(ptr.scroll(const Offset(0, -120)));
        await tester.pumpAndSettle();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();

        expect(
          mainScrollable.position.pixels,
          equals(scrollBeforeCtrl),
          reason: 'Ctrl+wheel over $prefix must zoom without scrolling page',
        );
        expect(badgeText(tester, prefix), isNot(equals('1.0×')));

        // Reset back to 1.0x cleanly
        final resetBtn = find.byKey(ValueKey('${prefix}_zoom_reset_btn'));
        await tester.ensureVisible(resetBtn);
        await tester.pumpAndSettle();
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();
        expect(badgeText(tester, prefix), equals('1.0×'));
      }

      // Charts 6 & 7A strictly excluded: zero zoom buttons/badges & Ctrl+wheel does not trap
      expect(find.byKey(const ValueKey('chart6_zoom_in_btn')), findsNothing);
      expect(find.byKey(const ValueKey('chart7a_zoom_in_btn')), findsNothing);
      expect(find.byType(PaceBucketProfileChart), findsOneWidget);
      expect(find.byType(FatigueDriftRadarChart), findsOneWidget);

      final chart6Center = tester.getCenter(find.byType(PaceBucketProfileChart));
      final scrollBeforeChart6 = mainScrollable.position.pixels;
      await tester.sendEventToBinding(ptr.hover(chart6Center));
      await tester.sendEventToBinding(ptr.scroll(const Offset(0, 120)));
      await tester.pumpAndSettle();
      expect(mainScrollable.position.pixels, isNot(equals(scrollBeforeChart6)));

      // Compact modal (375x812): unmodified wheel over LapEditorTrack scrolls modal body without zooming
      final compactCtrl = await createController(
        bytes: thresholdBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      await pumpDashboard(
        tester,
        viewport: const Size(375, 812),
        controller: compactCtrl,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('open_lap_editor_modal_btn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();

      final modalScrollFinder = find.byKey(const ValueKey('lap_modal_scroll_body'));
      final modalScroll = tester.state<ScrollableState>(
        find.descendant(of: modalScrollFinder, matching: find.byType(Scrollable)).first,
      );
      final trackMid = find.byKey(const ValueKey('lap_editor_middle_band'));
      await tester.ensureVisible(trackMid);
      await tester.pumpAndSettle();

      final modalBeforeRaw = modalScroll.position.pixels;
      final trackCenter = tester.getCenter(trackMid);
      await tester.sendEventToBinding(ptr.hover(trackCenter));
      await tester.sendEventToBinding(ptr.scroll(const Offset(0, -120)));
      await tester.pumpAndSettle();
      expect(modalScroll.position.pixels, isNot(equals(modalBeforeRaw)));
      expect(badgeText(tester, 'lap_timeline'), equals('1.0×'));

      await tester.ensureVisible(trackMid);
      await tester.pumpAndSettle();
      final modalBeforeCtrl = modalScroll.position.pixels;
      await tester.sendEventToBinding(ptr.hover(tester.getCenter(trackMid)));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendEventToBinding(ptr.scroll(const Offset(0, -120)));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(modalScroll.position.pixels, equals(modalBeforeCtrl));
      expect(badgeText(tester, 'lap_timeline'), isNot(equals('1.0×')));
      expect(tester.takeException(), isNull);
    });

    testWidgets('US-64 Sticky Tier 4 Header: Pinned on Vertical Scroll, Zero-Drift Horizontal Sync & Non-Blocking Tooltips', (tester) async {
      final ctrl = await createController(
        bytes: longRunBytes,
        fileName: '24915433799.zip',
        fixture: SampleFixtureId.longRun24915433799,
      );
      ctrl.setExpandedTier(DashboardTier.tier4);
      final errors = await pumpDashboard(
        tester,
        viewport: const Size(1024, 768),
        controller: ctrl,
      );
      expect(errors, isEmpty);

      // Scroll down to Lap 22 so Tier 4 sticky header is actively pinned at top
      await tester.ensureVisible(
        find.byKey(
          const ValueKey('tier4_lap_row_frozen_22'),
          skipOffstage: false,
        ),
      );
      await tester.pumpAndSettle();

      final stickyHeaderFinder = find.byKey(const ValueKey('tier4_sticky_header_row'));
      expect(stickyHeaderFinder, findsOneWidget);
      final stickyRect = tester.getRect(stickyHeaderFinder);
      expect(stickyRect.top, greaterThanOrEqualTo(0.0));
      expect(stickyRect.top, lessThan(120.0));

      // Zero-drift bidirectional horizontal scroll sync between body & sticky header
      final headerScrollFinder =
          find.byKey(const ValueKey('tier4_header_horizontal_scroll'));
      final bodyScrollFinder =
          find.byKey(const ValueKey('tier4_metrics_scroll_view'));
      final headerScroll = tester.state<ScrollableState>(
        find.descendant(of: headerScrollFinder, matching: find.byType(Scrollable)).first,
      );
      final bodyScroll = tester.state<ScrollableState>(
        find.descendant(of: bodyScrollFinder, matching: find.byType(Scrollable)).first,
      );

      bodyScroll.position.jumpTo(320.0);
      await tester.pumpAndSettle();
      expect(headerScroll.position.pixels, closeTo(320.0, 0.01));

      headerScroll.position.jumpTo(140.0);
      await tester.pumpAndSettle();
      expect(bodyScroll.position.pixels, closeTo(140.0, 0.01));

      // Non-blocking vertical wheel over pinned header + functional tooltip tap while pinned
      final mainScrollFinder = find.byKey(const ValueKey('dashboard_main_scroll_view'));
      final mainScroll = tester.state<ScrollableState>(
        find.descendant(of: mainScrollFinder, matching: find.byType(Scrollable)).first,
      );
      final splitText = find.descendant(
        of: stickyHeaderFinder,
        matching: find.text('SPLIT'),
      );
      final ptr = TestPointer(9, PointerDeviceKind.mouse);
      final splitCenter = tester.getCenter(splitText);
      final yBeforeWheel = mainScroll.position.pixels;
      await tester.sendEventToBinding(ptr.hover(splitCenter));
      await tester.sendEventToBinding(ptr.scroll(const Offset(0, -180)));
      await tester.pumpAndSettle();
      expect(mainScroll.position.pixels, isNot(equals(yBeforeWheel)));

      await tester.tap(splitText);
      await tester.pumpAndSettle();
      expect(find.text('1. WHAT IT IS'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('scientific_sheet_close_btn')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('US-63 & US-66 Indoor Fallback & Live Grade/Altitude Hover Strip + Separated Pace/GAP Inspector', (tester) async {
      // 1. Outdoor hover strip shows Altitude (m) + Grade (%) and keeps fixed height
      final outdoorCtrl = await createController(
        bytes: longRunBytes,
        fileName: '24915433799.zip',
        fixture: SampleFixtureId.longRun24915433799,
      );
      await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: outdoorCtrl,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('open_lap_editor_modal_btn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();

      final stripFinder =
          find.byKey(const ValueKey('lap_editor_hover_telemetry_strip'));
      final idleHeight = tester.getSize(stripFinder).height;

      final middleBand = find.byKey(const ValueKey('lap_editor_middle_band'));
      final midRect = tester.getRect(middleBand);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: midRect.center);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(Offset(midRect.left + midRect.width * 0.4, midRect.center.dy));
      await tester.pump();

      expect(tester.getSize(stripFinder).height, equals(idleHeight));
      expect(
        find.descendant(of: stripFinder, matching: find.textContaining('Grade ')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: stripFinder, matching: find.textContaining('Alt ')),
        findsOneWidget,
      );

      // Toggle Pace ON & Elevation OFF cleanly
      await tester.tap(find.byKey(const ValueKey('lap_track_toggle_pace')));
      await tester.tap(find.byKey(const ValueKey('lap_track_toggle_hr')));
      await tester.tap(find.byKey(const ValueKey('lap_track_toggle_elevation')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('lap_modal_cancel_btn')));
      await tester.pumpAndSettle();

      // 2. Indoor treadmill: LapEditorTrack disables Elevation, Lap Inspector defaults to [pace] & disables GAP
      final indoorCtrl = await createController(
        bytes: Uint8List(4),
        fileName: 'indoor_sprint11.fit',
        ingestor: _FakeIndoorIngestor(_buildSyntheticIndoorActivity()),
      );
      await pumpDashboard(
        tester,
        viewport: const Size(1440, 900),
        controller: indoorCtrl,
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('open_lap_editor_modal_btn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();
      // Tapping disabled Elevation chip does nothing; hover strip shows 'Alt —' and 'Grade —'
      await tester.tap(find.byKey(const ValueKey('lap_track_toggle_elevation')));
      await tester.pump();
      final indoorMidRect =
          tester.getRect(find.byKey(const ValueKey('lap_editor_middle_band')));
      await mouse.moveTo(indoorMidRect.center);
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('lap_editor_hover_telemetry_strip')),
          matching: find.textContaining('Alt —'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('lap_editor_hover_telemetry_strip')),
          matching: find.textContaining('Grade —'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('lap_modal_cancel_btn')));
      await tester.pumpAndSettle();

      // Open indoor Lap Inspector: defaults to [pace, heartRate], GAP disabled (tap is a no-op)
      indoorCtrl.openLapInspector(1);
      await tester.pumpAndSettle();
      expect(
        indoorCtrl.activeLapOverlays,
        equals([LapOverlayMetric.pace, LapOverlayMetric.heartRate]),
      );
      expect(
        find.byKey(const ValueKey('lap_inspector_unified_pace_axis_hint')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('lap_inspector_overlay_chip_gap')));
      await tester.pump();
      expect(
        indoorCtrl.activeLapOverlays,
        equals([LapOverlayMetric.pace, LapOverlayMetric.heartRate]),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
