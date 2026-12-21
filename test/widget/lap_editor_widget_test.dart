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
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/map_tile_provider.dart';

void main() {
  group('TASK-25 -> Sprint 10 Migrated: Lap, Phase & Map Editor Widget Tests', () {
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

    Widget wrapDashboard(AppController controller) {
      return LapMapTileProviderScope(
        tileBuilder: offlineProceduralMapTileBuilder,
        child: MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
    }

    Offset dxForDistance(Rect laneRect, double distM, double rawTotalDistM) {
      const inset = 14.0;
      final innerW = laneRect.width - (2.0 * inset);
      final dx = laneRect.left + inset + ((distM / rawTotalDistM) * innerW);
      return Offset(dx, laneRect.center.dy);
    }

    testWidgets('2-Lane editor inside Modal (zero RangeSlider), FIT Laps / Auto 1 km resets & Tier 4 sync pill', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await initController(
        thresholdZipBytes,
        '25271317917.zip',
        SampleFixtureId.threshold4x1600m25271317917,
      );

      await tester.pumpWidget(wrapDashboard(controller));
      await tester.pumpAndSettle();

      // Summary bar replaces inline editor on dashboard
      expect(find.byKey(const ValueKey('activity_lap_summary_bar')), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_summary_phase_strip')), findsOneWidget);
      expect(find.byType(RangeSlider), findsNothing);
      controller.setExpandedTier(DashboardTier.tier4);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('tier4_synced_hint'), skipOffstage: false),
      );
      await tester.pumpAndSettle();
      expect(find.text('Synced with Lap & Phase Filter Editor'), findsOneWidget);
      expect(find.text('FIT Laps (4/10)'), findsAtLeastNWidgets(1));

      // Open dedicated Lap, Phase & Map Editor modal
      await tester.ensureVisible(
        find.byKey(const ValueKey('open_lap_editor_modal_btn'), skipOffstage: false),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('lap_phase_map_editor_modal')), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_editor_top_lane')), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_editor_middle_band')), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_editor_hover_telemetry_strip')), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_track_toggle_elevation')), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_track_toggle_pace')), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_track_toggle_hr')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('lap_phase_map_editor_modal')),
          matching: find.text('Elevation'),
        ),
        findsOneWidget,
      );
      expect(find.text('Pace'), findsAtLeastNWidgets(1));
      expect(find.text('HR'), findsAtLeastNWidgets(1));
      expect(find.byKey(const ValueKey('lap_editor_hint_bar')), findsOneWidget);

      // Reset to Auto 1 km in draft + Apply -> neutral Unstructured phases keep all 13/13 laps included
      await tester.tap(find.byKey(const ValueKey('lap_modal_auto1km_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lap_modal_unsaved_badge')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
      await tester.pumpAndSettle();

      expect(controller.lapSource, equals(LapSource.auto1Km));
      expect(controller.analyzedActivity!.isWorkBoutDecoupling, isFalse);
      expect(find.text('Auto 1 km (13)'), findsAtLeastNWidgets(1));
      controller.setExpandedTier(DashboardTier.tier3);
      await tester.pumpAndSettle();
      expect(find.text('Work-Bout Pa:Hr'), findsNothing);

      // Re-open modal & restore to FIT Laps -> Work-Bout Pa:Hr & FIT Laps (4/10) restored
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_modal_fit_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
      await tester.pumpAndSettle();

      expect(controller.lapSource, equals(LapSource.fitOriginal));
      expect(controller.analyzedActivity!.isWorkBoutDecoupling, isTrue);
      expect(find.text('FIT Laps (4/10)'), findsAtLeastNWidgets(1));
      expect(find.text('Work-Bout Pa:Hr'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Segment click splits Lap 2 at 2.71 km, supports Exclude Lap 2 & disables < 50 m edge splits', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await initController(
        thresholdZipBytes,
        '25271317917.zip',
        SampleFixtureId.threshold4x1600m25271317917,
      );

      await tester.pumpWidget(wrapDashboard(controller));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();

      final topLaneRect = tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
      final rawTotal = controller.preparedActivity!.rawTotalDistanceM;

      // 1. Click too close (< 50 m) to outer boundary -> exact click invalid, sheet gracefully falls back to Split at midpoint
      final nearEdgePt = dxForDistance(topLaneRect, 25.0, rawTotal);
      await tester.tapAt(nearEdgePt);
      await tester.pumpAndSettle();

      expect(find.text('Split at\nmidpoint'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
      await tester.pumpAndSettle();

      // 2. Click at 2.71 km inside Lap 2 -> unified sheet shows Include switch, Split at 2.71 km • MM:SS, Phase pills & Precision editor
      final midLapPt = dxForDistance(topLaneRect, 2710.0, rawTotal);
      await tester.tapAt(midLapPt);
      await tester.pumpAndSettle();

      expect(find.text('Include in Analysis'), findsOneWidget);
      expect(find.text('Split at\n2.71 km'), findsOneWidget);
      expect(find.text('Lap Phase'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('lap_sheet_split_btn')));
      await tester.pumpAndSettle();
      // Auto-closed after split -> now Apply Changes
      expect(find.byKey(const ValueKey('lap_action_bottom_sheet')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
      await tester.pumpAndSettle();

      expect(controller.lapSource, equals(LapSource.custom));
      expect(controller.editableLaps.length, equals(11));
      expect(controller.analyzedActivity!.includedLapSummaries.length, equals(5));
      expect(find.text('Custom Laps (5/11)'), findsAtLeastNWidgets(1));
      controller.setExpandedTier(DashboardTier.tier4);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('tier4_lap_row_frozen_9'), skipOffstage: false),
      );
      await tester.pumpAndSettle();
      expect(find.text('Lap 9'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Scenario B UI: Marker click focuses map only, Lap sheet merges Lap 1+2 & tagging Warm-Up auto-excludes Warm-Up group cleanly', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await initController(
        longRunZipBytes,
        '24915433799.zip',
        SampleFixtureId.longRun24915433799,
      );

      await tester.pumpWidget(wrapDashboard(controller));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();

      final topLaneRect = tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
      final rawTotal = controller.preparedActivity!.rawTotalDistanceM;
      final marker0Pt = dxForDistance(
        topLaneRect,
        controller.editableLaps[0].endDistanceM,
        rawTotal,
      );

      // Click boundary b_1 (1.00 km) -> focuses map only without opening a bottom sheet
      await tester.tapAt(marker0Pt);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lap_action_bottom_sheet')), findsNothing);

      // Click inside Lap 1 -> open unified Lap Bottom Sheet & tap Merge with Lap 2
      final lap1MidBeforePt = dxForDistance(
        topLaneRect,
        controller.editableLaps[0].endDistanceM * 0.5,
        rawTotal,
      );
      await tester.tapAt(lap1MidBeforePt);
      await tester.pumpAndSettle();

      expect(find.text('Merge with\nLap 2'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lap_sheet_merge_next_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lap_action_bottom_sheet')), findsNothing);

      // Click inside merged Lap 1 -> assign Warm-Up -> §10.1.4 auto-excludes Warm-Up & zeroes G_eff
      final lap1MidPt = dxForDistance(topLaneRect, 950.0, rawTotal);
      await tester.tapAt(lap1MidPt);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_sheet_phase_1_warmup')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
      await tester.pumpAndSettle();

      expect(controller.editableLaps.length, equals(28));
      expect(controller.editableLaps.first.phase, equals(LapPhase.warmup));
      expect(controller.analyzedActivity!.isFiltered, isTrue);
      expect(controller.filterState.selectedPhases.contains(PhaseFilterGroup.warmup), isFalse);
      expect(controller.analyzedActivity!.effectiveWarmupGateSec, equals(0.0));
      controller.setExpandedTier(DashboardTier.tier3);
      await tester.pumpAndSettle();
      expect(find.text('Warm-Up Gate: 0 min (Warm-Up Lap Excluded)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Top pin drag shows adjacent Duration+Distance tooltip & commits clamped move, preserving US-13 vertical wheel scroll', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await initController(
        thresholdZipBytes,
        '25271317917.zip',
        SampleFixtureId.threshold4x1600m25271317917,
      );

      await tester.pumpWidget(wrapDashboard(controller));
      await tester.pumpAndSettle();

      // 1. Verify US-13 wheel scroll over ActivityLapSummaryBar scrolls main dashboard
      final summaryBar = find.byKey(const ValueKey('activity_lap_summary_bar'));
      final barCenter = tester.getCenter(summaryBar);
      final scrollableState = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(const ValueKey('dashboard_main_scroll_view')),
          matching: find.byType(Scrollable),
        ).first,
      );
      final beforeScroll = scrollableState.position.pixels;
      final scrollPointer = TestPointer(3, PointerDeviceKind.mouse);
      scrollPointer.hover(barCenter);
      await tester.sendEventToBinding(scrollPointer.scroll(const Offset(0, 250)));
      await tester.pumpAndSettle();
      expect(scrollableState.position.pixels, greaterThan(beforeScroll));

      // 2. Scroll back to summary bar, open modal & drag top pin -> verify upgraded adjacent-lap tooltip & Apply commit
      final openModalBtn = find.byKey(const ValueKey('open_lap_editor_modal_btn'));
      await tester.ensureVisible(openModalBtn);
      await tester.pumpAndSettle();
      await tester.tap(openModalBtn);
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
      expect(find.textContaining('L1:'), findsAtLeastNWidgets(1));
      expect(find.textContaining('L2:'), findsAtLeastNWidgets(1));
      expect(find.textContaining('km'), findsAtLeastNWidgets(1));
      await dragGesture.up();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
      await tester.pumpAndSettle();

      expect(controller.lapSource, equals(LapSource.custom));
      expect(controller.editableLaps[0].endDistanceM, greaterThan(beforeDist + 50.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Full Italian (IT) localization renders all Sprint 10 Summary Bar, Modal & Tier 4 labels', (tester) async {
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

      await tester.pumpWidget(wrapDashboard(controller));
      await tester.pumpAndSettle();

      expect(find.text('Modifica Lap e Mappa'), findsOneWidget);
      expect(find.text('Lap FIT (4/10)'), findsAtLeastNWidgets(1));
      controller.setExpandedTier(DashboardTier.tier4);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('tier4_synced_hint'), skipOffstage: false),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sincronizzato con Editor Lap e Filtro Fasi'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('open_lap_editor_modal_btn'), skipOffstage: false),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Editor Lap, Fasi e Mappa'), findsOneWidget);
      expect(find.text('Lap FIT'), findsOneWidget);
      expect(find.text('Auto 1 km'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('lap_phase_map_editor_modal')),
          matching: find.text('Altimetria'),
        ),
        findsOneWidget,
      );
      expect(find.text('Passo'), findsAtLeastNWidgets(1));
      expect(find.text('FC'), findsAtLeastNWidgets(1));
      expect(find.text('Applica Modifiche'), findsOneWidget);
      expect(find.text('Annulla'), findsOneWidget);
      expect(find.byKey(const ValueKey('lap_editor_hint_bar')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
