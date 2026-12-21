import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/map_tile_provider.dart';

void main() {
  group('TASK-20 -> Sprint 7 Migrated: Activity Phase Filtering Widget & UX Tests', () {
    late Uint8List thresholdZipBytes;
    late Uint8List longRunZipBytes;

    setUpAll(() {
      thresholdZipBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      longRunZipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    });

    Future<AppController> createInitializedController({
      required Uint8List bytes,
      required String fileName,
      SampleFixtureId? fixture,
    }) async {
      final controller = AppController(storage: InMemoryStorageAdapter());
      await controller.profileRepo.initialize();
      controller.ingestAndAnalyzeBytes(
        bytes,
        fileName,
        sampleFixture: fixture,
      );
      return controller;
    }

    testWidgets('Auto-filtered 25271317917.zip UX: Active-only chips, All Laps <-> Active Only, L2/L4/L6/L8 & Chart 5 badges', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await createInitializedController(
        bytes: thresholdZipBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await tester.pumpWidget(
        LapMapTileProviderScope(
          tileBuilder: offlineProceduralMapTileBuilder,
          child: MaterialApp(
            theme: LabTheme.darkTheme,
            home: DashboardScreen(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Zero legacy trim controls or Partial badges
      expect(find.byType(RangeSlider), findsNothing);
      expect(find.text('Partial'), findsNothing);
      expect(find.text('Parziale'), findsNothing);

      // Compact Summary Bar & Banner checks
      expect(find.byKey(const ValueKey('activity_lap_summary_bar')), findsOneWidget);
      expect(find.text('Edit Laps & Map'), findsOneWidget);
      expect(find.text('4x1600m Threshold'), findsAtLeastNWidgets(1));
      expect(find.text('Pace Target'), findsOneWidget);
      expect(find.byKey(const ValueKey('activity_banner_filter_pill')), findsOneWidget);
      expect(find.textContaining('Analyzing 4/10 laps'), findsAtLeastNWidgets(1));
      expect(controller.activeRunType, equals(SessionRunType.tempoThreshold));

      // Chart 5 Adaptive Gate & Work-Bout Pa:Hr badges (expand TIER 3 via accordion)
      controller.setExpandedTier(DashboardTier.tier3);
      await tester.pumpAndSettle();
      expect(find.text('Warm-Up Gate: 0 min (Warm-Up Lap Excluded)'), findsOneWidget);
      expect(find.text('Work-Bout Pa:Hr'), findsAtLeastNWidgets(1));

      // All Laps -> Active Only roundtrip
      await tester.tap(find.byKey(const ValueKey('phase_filter_all_laps_btn')));
      await tester.pumpAndSettle();

      expect(controller.analyzedActivity!.isFiltered, isFalse);
      expect(controller.analyzedActivity!.includedLapSummaries.length, equals(10));
      expect(find.text('FIT Laps (10)'), findsAtLeastNWidgets(1));

      await tester.tap(find.byKey(const ValueKey('phase_filter_active_only_btn')));
      await tester.pumpAndSettle();

      expect(controller.filterState.selectedPhases, equals({PhaseFilterGroup.active}));
      expect(controller.analyzedActivity!.isFiltered, isTrue);

      // Tier 4 unified table shows FIT Laps (4/10), Active bouts, raw spans & skipped separator rows
      controller.setExpandedTier(DashboardTier.tier4);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('tier4_lap_source_pill'), skipOffstage: false),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('tier4_lap_source_pill')), findsOneWidget);
      expect(find.text('FIT Laps (4/10)'), findsAtLeastNWidgets(1));
      expect(find.text('Lap 2'), findsOneWidget);
      expect(find.text('Lap 8'), findsOneWidget);
      expect(find.text('Lap 1'), findsNothing);
      expect(find.text('Lap 9'), findsNothing);
      expect(find.text('1.91 – 3.51 km'), findsOneWidget);
      expect(find.byKey(const ValueKey('tier4_discontinuity_row_2_4')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('24915433799.zip Heuristic Suggestion Banner: Create & Exclude Phase Laps & Dismiss flows', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await createInitializedController(
        bytes: longRunZipBytes,
        fileName: '24915433799.zip',
        fixture: SampleFixtureId.longRun24915433799,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      // Initially unfiltered with visible Heuristic Suggestion Banner
      expect(controller.analyzedActivity!.isFiltered, isFalse);
      expect(find.byKey(const ValueKey('heuristic_suggestion_banner')), findsOneWidget);
      expect(find.text('Estimated Warm-Up / Cool-Down Detected'), findsOneWidget);
      expect(find.text('Create & Exclude Phase Laps'), findsOneWidget);

      // Tap Create & Exclude Phase Laps
      await tester.tap(find.byKey(const ValueKey('apply_heuristic_phase_laps_btn')));
      await tester.pumpAndSettle();

      expect(controller.analyzedActivity!.isFiltered, isTrue);
      expect(controller.analyzedActivity!.effectiveWarmupGateSec, equals(0.0));
      expect(find.byKey(const ValueKey('heuristic_suggestion_banner')), findsNothing);

      // Open modal -> reset to FIT Laps -> Apply -> suggestion returns, then Dismiss hides it
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_modal_fit_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('heuristic_suggestion_banner')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('dismiss_heuristic_suggestion_btn')));
      await tester.pumpAndSettle();
      expect(controller.analyzedActivity!.isFiltered, isFalse);
      expect(find.byKey(const ValueKey('heuristic_suggestion_banner')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('US-30 / v1.14.1: Sample links are absent from TopControlBar and homepage while controller loads 25271317917.zip with Active filter', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = AppController();
      await controller.initialize(systemLanguageCode: 'en');

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('samples_menu_button')), findsNothing);
      expect(find.text('Long Run — 28.9 km'), findsNothing);
      expect(find.text('4x1600m Threshold — 12.1 km'), findsNothing);

      await controller.loadSampleActivity(
        SampleFixtureId.threshold4x1600m25271317917,
      );
      await tester.pumpAndSettle();

      expect(controller.rawActivity!.fileName, contains('25271317917'));
      expect(controller.filterState.selectedPhases, equals({PhaseFilterGroup.active}));
      expect(find.text('Edit Laps & Map'), findsOneWidget);
      expect(find.byKey(const ValueKey('samples_menu_button')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Tier 4 MetricTooltip stays pointer-transparent & does not block PointerScrollEvent (US-13)', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await createInitializedController(
        bytes: thresholdZipBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll down until Tier 4 SPLIT header & discontinuity separator row are in view
      controller.setExpandedTier(DashboardTier.tier4);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('SPLIT', skipOffstage: false));
      await tester.pumpAndSettle();
      final splitHeaderFinder = find.text('SPLIT');

      // Hover over SPLIT header to trigger pointer-transparent tooltip
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      final headerCenter = tester.getCenter(splitHeaderFinder);
      await gesture.moveTo(headerCenter);
      await tester.pumpAndSettle();

      final scrollableState = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(const ValueKey('dashboard_main_scroll_view')),
          matching: find.byType(Scrollable),
        ).first,
      );
      final beforeScroll = scrollableState.position.pixels;

      final scrollPointer = TestPointer(2, PointerDeviceKind.mouse);
      scrollPointer.hover(headerCenter);
      await tester.sendEventToBinding(scrollPointer.scroll(const Offset(0, -250)));
      await tester.pumpAndSettle();

      expect(scrollableState.position.pixels, isNot(equals(beforeScroll)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Italian (IT) translation renders all Sprint 10 ActivityLapSummaryBar & Chart 5 labels', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await createInitializedController(
        bytes: thresholdZipBytes,
        fileName: '25271317917.zip',
        fixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      await controller.setLocale(AppLocale.it);

      await tester.pumpWidget(
        LapMapTileProviderScope(
          tileBuilder: offlineProceduralMapTileBuilder,
          child: MaterialApp(
            theme: LabTheme.darkTheme,
            home: DashboardScreen(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Modifica Lap e Mappa'), findsOneWidget);
      expect(find.text('4 / 10 lap'), findsOneWidget);
      expect(find.text('Target Passo'), findsOneWidget);
      expect(find.text('Tutti i Lap'), findsOneWidget);
      controller.setExpandedTier(DashboardTier.tier3);
      await tester.pumpAndSettle();
      expect(find.text('Soglia Riscaldamento: 0 min (Lap Riscaldamento Escluso)'), findsOneWidget);
      expect(find.text('Pa:Hr Frazioni Attive'), findsAtLeastNWidgets(1));
      expect(find.text('Parziale'), findsNothing);
      // Verify Italian summary uses "lap" (no hardcoded English "laps") and Tier 4 divider uses Roboto dash without tofu
      expect(find.textContaining('laps'), findsNothing);
      controller.setExpandedTier(DashboardTier.tier4);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('tier4_discontinuity_row_2_4'), skipOffstage: false),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('1 lap escluso • '), findsAtLeastNWidgets(1));
      expect(find.textContaining('⋯'), findsNothing);

      // Switching to All Laps reveals 'Solo Attivi' quick preset button cleanly
      await tester.ensureVisible(
        find.text('Tutti i Lap', skipOffstage: false),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tutti i Lap'));
      await tester.pumpAndSettle();
      expect(find.text('Solo Attivi'), findsOneWidget);

      // Open modal to verify Italian phase chips & open Bottom Sheet for precision labels
      await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Editor Lap, Fasi e Mappa'), findsOneWidget);
      expect(find.textContaining('Attivo'), findsAtLeastNWidgets(1));
      expect(find.textContaining('Recupero'), findsAtLeastNWidgets(1));

      final topLaneRect =
          tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
      final rawTotal = controller.preparedActivity!.rawTotalDistanceM;
      final lap2MidM =
          (controller.editableLaps[1].startDistanceM +
                  controller.editableLaps[1].endDistanceM) /
              2.0;
      await tester.tapAt(
        Offset(
          topLaneRect.left + 14.0 + ((lap2MidM / rawTotal) * (topLaneRect.width - 28.0)),
          topLaneRect.center.dy,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Durata'), findsOneWidget);
      expect(find.text('Distanza (km)'), findsOneWidget);
      expect(find.text("Includi nell'Analisi"), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
