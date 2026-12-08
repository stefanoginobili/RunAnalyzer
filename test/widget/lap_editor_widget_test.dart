import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';

void main() {
  group('TASK-25 -> Sprint 7 Migrated: Lap & Phase Filter Editor Widget Tests', () {
    late Uint8List thresholdZipBytes;
    late Uint8List longRunZipBytes;

    setUpAll(() {
      thresholdZipBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      longRunZipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    });

    Future<AppController> initController(
      Uint8List bytes,
      String fileName,
      SampleFixtureId fixture,
    ) async {
      final controller = AppController(storage: InMemoryStorageAdapter());
      await controller.profileRepo.initialize();
      controller.ingestAndAnalyzeBytes(bytes, fileName, sampleFixture: fixture);
      return controller;
    }

    Offset dxForDistance(Rect laneRect, double distM, double rawTotalDistM) {
      const inset = 14.0;
      final innerW = laneRect.width - (2.0 * inset);
      final dx = laneRect.left + inset + ((distM / rawTotalDistM) * innerW);
      return Offset(dx, laneRect.center.dy);
    }

    testWidgets('2-Lane editor (zero RangeSlider), FIT Laps / Auto 1 km resets & Tier 4 sync pill', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await initController(
        thresholdZipBytes,
        '25271317917.zip',
        SampleFixtureId.threshold4x1600m25271317917,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lap & Phase Filter Editor'), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_editor_top_lane')), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_editor_middle_band')), findsOneWidget);
      expect(find.byType(RangeSlider), findsNothing);
      expect(find.text('GAP Speed'), findsOneWidget);
      expect(find.text('Heart Rate'), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_editor_hint_bar')), findsOneWidget);

      // Tier 4 read-only filtered sync pill + hint
      expect(find.text('Auto 1 km Splits'), findsNothing);
      expect(find.text('Synced with Lap & Phase Filter Editor'), findsOneWidget);
      expect(find.text('FIT Laps (4/10)'), findsAtLeastNWidgets(1));

      // Reset to Auto 1 km -> neutral Unstructured phases keep all 13/13 laps included & deactivate Work-Bout Pa:Hr
      await tester.tap(find.byKey(const ValueKey('lap_source_auto1km_btn')));
      await tester.pumpAndSettle();

      expect(controller.lapSource, equals(LapSource.auto1Km));
      expect(controller.analyzedActivity!.isWorkBoutDecoupling, isFalse);
      expect(find.text('Auto 1 km (13)'), findsAtLeastNWidgets(1));
      expect(find.text('Work-Bout Pa:Hr'), findsNothing);

      // Restore to FIT Laps -> Work-Bout Pa:Hr & FIT Laps (4/10) restored
      await tester.tap(find.byKey(const ValueKey('lap_source_fit_btn')));
      await tester.pumpAndSettle();

      expect(controller.lapSource, equals(LapSource.fitOriginal));
      expect(controller.analyzedActivity!.isWorkBoutDecoupling, isTrue);
      expect(find.text('FIT Laps (4/10)'), findsAtLeastNWidgets(1));
      expect(find.text('Work-Bout Pa:Hr'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Segment right-click splits Lap 2 at 2.71 km, supports Exclude Lap 2 & disables < 50 m edge splits', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await initController(
        thresholdZipBytes,
        '25271317917.zip',
        SampleFixtureId.threshold4x1600m25271317917,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      final topLaneRect = tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
      final rawTotal = controller.preparedActivity!.rawTotalDistanceM;

      // 1. Right-click too close (< 50 m) to outer boundary -> Add disabled
      final nearEdgePt = dxForDistance(topLaneRect, 25.0, rawTotal);
      await tester.tapAt(nearEdgePt, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();

      expect(find.text('Too close to boundary (min 50 m lap)'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // 2. Right-click at 2.71 km inside Lap 2 -> Exclude Lap 2 option, Add Lap Marker, Set Phase
      final midLapPt = dxForDistance(topLaneRect, 2710.0, rawTotal);
      await tester.tapAt(midLapPt, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();

      expect(find.text('Exclude Lap 2 from Analysis'), findsOneWidget);
      expect(find.textContaining('Add Lap Marker Here (2.71 km • '), findsOneWidget);
      expect(find.text('Set Phase for Lap 2'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ctx_add_marker_item')));
      await tester.pumpAndSettle();

      expect(controller.lapSource, equals(LapSource.custom));
      expect(controller.editableLaps.length, equals(11));
      expect(controller.analyzedActivity!.includedLapSummaries.length, equals(5));
      expect(find.text('Custom Laps (5/11)'), findsAtLeastNWidgets(1));
      expect(find.text('Lap 9'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Scenario B UI: Marker right-click merges Lap 1+2 & tagging Warm-Up auto-excludes Warm-Up group cleanly', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await initController(
        longRunZipBytes,
        '24915433799.zip',
        SampleFixtureId.longRun24915433799,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      final topLaneRect = tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
      final rawTotal = controller.preparedActivity!.rawTotalDistanceM;
      final marker0Pt = dxForDistance(
        topLaneRect,
        controller.editableLaps[0].endDistanceM,
        rawTotal,
      );

      // Right-click boundary b_1 (1.00 km) -> Remove Marker + Left/Right phase menus
      await tester.tapAt(marker0Pt, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();

      expect(find.text('Remove Marker (Merge Lap 1 & Lap 2)'), findsOneWidget);
      expect(find.text('Set Phase for Lap 1 (Left)'), findsOneWidget);
      expect(find.text('Set Phase for Lap 2 (Right)'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ctx_remove_marker_item')));
      await tester.pumpAndSettle();

      expect(controller.editableLaps.length, equals(28));

      // Right-click inside merged Lap 1 -> assign Warm-Up -> §10.1.4 auto-excludes Warm-Up & zeroes G_eff
      final lap1MidPt = dxForDistance(topLaneRect, 950.0, rawTotal);
      await tester.tapAt(lap1MidPt, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ctx_phase_1_warmup')));
      await tester.pumpAndSettle();

      expect(controller.editableLaps.first.phase, equals(LapPhase.warmup));
      expect(controller.analyzedActivity!.isFiltered, isTrue);
      expect(controller.filterState.selectedPhases.contains(PhaseFilterGroup.warmup), isFalse);
      expect(controller.analyzedActivity!.effectiveWarmupGateSec, equals(0.0));
      expect(find.text('Warm-Up Gate: 0 min (Warm-Up Lap Excluded)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Top pin drag updates live tooltip & commits clamped move, preserving US-13 vertical wheel scroll', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await initController(
        thresholdZipBytes,
        '25271317917.zip',
        SampleFixtureId.threshold4x1600m25271317917,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      final topLaneRect = tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
      final rawTotal = controller.preparedActivity!.rawTotalDistanceM;
      final beforeDist = controller.editableLaps[0].endDistanceM;
      final pinPt = dxForDistance(topLaneRect, beforeDist, rawTotal);

      final dragGesture = await tester.startGesture(pinPt);
      await tester.pump();
      await dragGesture.moveBy(const Offset(22.0, 0.0));
      await tester.pump();
      await dragGesture.moveBy(const Offset(18.0, 0.0));
      await tester.pump();
      final tooltipFinder = find.byKey(const ValueKey('lap_pin_drag_tooltip'));
      expect(tooltipFinder, findsOneWidget);
      final tooltipText = tester.widget<Text>(
        find.descendant(of: tooltipFinder, matching: find.byType(Text)),
      );
      expect(tooltipText.data, contains('km • '));
      expect(tooltipText.data, contains('(L1:'));
      expect(tooltipText.data, contains('| L2:'));
      await dragGesture.up();
      await tester.pumpAndSettle();

      expect(controller.lapSource, equals(LapSource.custom));
      expect(controller.editableLaps[0].endDistanceM, greaterThan(beforeDist + 50.0));

      final scrollableState = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(SingleChildScrollView).first,
          matching: find.byType(Scrollable),
        ).first,
      );
      final beforeScroll = scrollableState.position.pixels;
      final scrollPointer = TestPointer(3, PointerDeviceKind.mouse);
      scrollPointer.hover(topLaneRect.center);
      await tester.sendEventToBinding(scrollPointer.scroll(const Offset(0, 250)));
      await tester.pumpAndSettle();

      expect(scrollableState.position.pixels, greaterThan(beforeScroll));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Full Italian (IT) localization renders all Sprint 7 Filter Editor & Tier 4 labels', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await initController(
        thresholdZipBytes,
        '25271317917.zip',
        SampleFixtureId.threshold4x1600m25271317917,
      );
      await controller.setLocale(AppLocale.it);

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Editor Lap e Filtro Fasi'), findsOneWidget);
      expect(find.text('Lap FIT'), findsOneWidget);
      expect(find.text('Auto 1 km'), findsOneWidget);
      expect(find.text('Passo GAP'), findsOneWidget);
      expect(find.text('Freq. Cardiaca'), findsOneWidget);
      expect(find.text('Lap FIT (4/10)'), findsAtLeastNWidgets(1));
      expect(find.text('Sincronizzato con Editor Lap e Filtro Fasi'), findsOneWidget);
      expect(
        find.text(
          'Trascina i pin in alto per spostare i lap • Clic destro per dividere, unire, cambiare fase o escludere un lap',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
