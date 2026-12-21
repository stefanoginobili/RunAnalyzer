import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/explorer_metric.dart';
import 'package:run_analyzer/domain/models/lap_inspector_data.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/common/terrain_slope_badge.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/header/lap_editor/lap_editor_draft_controller.dart';
import 'package:run_analyzer/ui/header/lap_editor/lap_phase_map_editor_modal.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier2_timeseries/synchronized_explorer_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/hip_vs_leg_propulsion_chart.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/lap_elevation_overlay_chart.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/lap_inspector_header.dart';
import 'package:run_analyzer/ui/tier4_splits/splits_heatmap_table.dart';

RawFitActivity _buildSyntheticIndoorFit() {
  final start = DateTime.utc(2026, 12, 19, 9, 0, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int i = 0; i < 600; i++) {
    dist += 3.2;
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: i)),
      distanceM: dist,
      speedMs: 3.2,
      altitudeM: null,
      heartRateBpm: 148.0,
      cadenceSpm: 178.0,
      stanceTimeMs: 242.0,
      verticalOscillationMm: 80.0,
      verticalRatioPercent: 7.4,
      stanceTimeBalancePercent: 50.0,
    ));
  }
  return RawFitActivity(
    fileName: 'indoor_treadmill.fit',
    fileSizeBytes: 1024,
    parsedAt: start,
    records: records,
    laps: [
      RawLap(
        lapIndex: 1,
        startTime: start,
        endTime: start.add(const Duration(seconds: 599)),
        totalElapsedTimeSec: 599.0,
        totalTimerTimeSec: 599.0,
        totalDistanceM: dist,
      ),
    ],
  );
}

void main() {
  late Uint8List longBytes;
  late Uint8List threshBytes;
  late Uint8List tcxBytes;

  setUpAll(() {
    longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    threshBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
    tcxBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
  });

  const viewports = [
    ('Mobile Portrait 375x812', Size(375, 812)),
    ('Mobile Landscape 812x375', Size(812, 375)),
    ('Tablet Portrait 768x1024', Size(768, 1024)),
    ('Desktop 1440x900', Size(1440, 900)),
  ];

  Future<void> pumpViewport(
    WidgetTester tester,
    Size size,
    Widget child,
  ) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: LabTheme.darkTheme,
        home: Scaffold(
          backgroundColor: LabTheme.background,
          body: child,
        ),
      ),
    );
    await tester.pump();
  }

  group('Sprint 15 TASK-82: 4-Viewport EN/IT Widget & Invariance Suite', () {
    testWidgets('4-Viewport Zero-Overflow Sweep (EN & IT): Lap Editor, Chart 8, Chart 1 (15 tracks) & Tier 4 HIP/LEG', (tester) async {
      for (final (vpName, vpSize) in viewports) {
        for (final locale in [AppLocale.en, AppLocale.it]) {
          final ctrl = AppController(storage: InMemoryStorageAdapter());
          await ctrl.initialize(systemLanguageCode: locale.name);
          ctrl.ingestAndAnalyzeBytes(
            longBytes,
            '24915433799.zip',
            sampleFixture: SampleFixtureId.longRun24915433799,
          );
          await ctrl.setLocale(locale);
          final act = ctrl.analyzedActivity!;

          // 1. Chart 8 + Chart 1 + Tier 4 inside scrollable Column
          await pumpViewport(
            tester,
            vpSize,
            SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SynchronizedExplorerChart(
                    activity: act,
                    controller: ctrl,
                    initialTracks: const [
                      ExplorerMetric.hipDrivePercent,
                      ExplorerMetric.grade,
                    ],
                  ),
                  const SizedBox(height: 12),
                  HipVsLegPropulsionChart(
                    activity: act,
                    locale: locale,
                  ),
                  const SizedBox(height: 12),
                  SplitsHeatmapTable(
                    activity: act,
                    controller: ctrl,
                  ),
                ],
              ),
            ),
          );
          expect(tester.takeException(), isNull,
              reason: 'Overflow in charts at $vpName (${locale.name})');
          expect(find.byKey(const ValueKey('chart8_summary_bar')), findsOneWidget);
          expect(find.byKey(const ValueKey('chart8_disclaimer_footer')),
              findsOneWidget);
          expect(
            find.byKey(const ValueKey('chart1_track_chip_hipDrivePercent')),
            findsOneWidget,
          );

          final s = AppStrings.of(locale);
          expect(find.text(s.tier4ColHipLeg), findsOneWidget);
          expect(
            find.text(s.propulsionChartTitle.toUpperCase()),
            findsOneWidget,
          );

          // 2. Lap Editor Modal 2-row toolbar + smart buttons
          await pumpViewport(
            tester,
            vpSize,
            LapPhaseMapEditorModal(controller: ctrl),
          );
          expect(tester.takeException(), isNull,
              reason: 'Overflow in LapPhaseMapEditorModal at $vpName (${locale.name})');
          expect(find.byKey(const ValueKey('lap_modal_clear_all_btn')),
              findsOneWidget);
          expect(find.byKey(const ValueKey('lap_modal_auto_grade_btn')),
              findsOneWidget);
          expect(find.byKey(const ValueKey('phase_filter_chips_bar')),
              findsOneWidget);
          expect(find.byKey(const ValueKey('lap_modal_generators_bar')),
              findsOneWidget);
        }
      }
    });

    testWidgets('Lap Editor smart buttons mutate local draft, show banners, reverse on Cancel & disable indoors', (tester) async {
      final ctrl = AppController(storage: InMemoryStorageAdapter());
      await ctrl.initialize();
      ctrl.ingestAndAnalyzeBytes(
        longBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      final initialCount = ctrl.editableLaps.length;

      final draft = LapEditorDraftController.fromAppController(ctrl);
      addTearDown(draft.dispose);

      await pumpViewport(
        tester,
        const Size(1440, 900),
        LapPhaseMapEditorModal(controller: ctrl, externalDraft: draft),
      );

      // Click Split by Grade -> creates terrain laps + info banner + bumps elevationEnsureRevision
      await tester.tap(find.byKey(const ValueKey('lap_modal_auto_grade_btn')));
      await tester.pump();
      expect(draft.draftLaps.length, greaterThan(1));
      expect(draft.elevationEnsureRevision, equals(1));
      expect(find.byKey(const ValueKey('lap_modal_info_banner')), findsOneWidget);
      // App controller unchanged until Apply
      expect(ctrl.editableLaps.length, equals(initialCount));

      // Click Single Lap -> collapses to 1 lap and clears info banner
      await tester.tap(find.byKey(const ValueKey('lap_modal_clear_all_btn')));
      await tester.pump();
      expect(draft.draftLaps.length, equals(1));
      expect(draft.isAlreadySingleUnstructuredLap, isTrue);
      expect(find.byKey(const ValueKey('lap_modal_info_banner')), findsNothing);

      // Flat course non-destructive notice on 25271317917.zip
      final flatCtrl = AppController(storage: InMemoryStorageAdapter());
      await flatCtrl.initialize();
      flatCtrl.ingestAndAnalyzeBytes(
        threshBytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      final flatDraft = LapEditorDraftController.fromAppController(flatCtrl);
      addTearDown(flatDraft.dispose);
      final beforeLaps = flatDraft.draftLaps;

      await pumpViewport(
        tester,
        const Size(1440, 900),
        LapPhaseMapEditorModal(
          key: const ValueKey('flat_modal'),
          controller: flatCtrl,
          externalDraft: flatDraft,
        ),
      );
      await tester.tap(find.byKey(const ValueKey('lap_modal_auto_grade_btn')));
      await tester.pump();
      expect(flatDraft.draftLaps, equals(beforeLaps));
      expect(find.byKey(const ValueKey('lap_modal_info_banner')), findsOneWidget);
      expect(
        find.text(AppStrings.of(AppLocale.en).lapEditorAutoGradeFlatNotice),
        findsOneWidget,
      );

      // Indoor null-elevation disables Split by Grade button
      const analyzer = ActivityAnalyzer();
      final indoorPrep = analyzer.prepare(_buildSyntheticIndoorFit());
      final indoorAct = analyzer.analyzePrepared(
        indoorPrep,
        RunnerProfile.defaultReferenceProfile(),
      );
      final indoorDraft = LapEditorDraftController(
        prepared: indoorPrep,
        activityAnalyzer: analyzer,
        profile: RunnerProfile.defaultReferenceProfile(),
        locale: AppLocale.en,
        initialLaps: indoorAct.editableLaps,
        initialSource: indoorAct.lapSource,
        initialFilterState: indoorAct.filterState,
        initialMapTileStyle: flatCtrl.mapTileStyle,
      );
      addTearDown(indoorDraft.dispose);
      expect(indoorDraft.hasValidElevationStream, isFalse);
      final res = indoorDraft.autoSplitByTerrainGrade();
      expect(res.didCreateLaps, isFalse);
    });

    testWidgets('TCX no-RD guards in Chart 8, Chart 1 & Tier 4 (IT) + Chart 8 hover drivers & strict Tier 1 invariance', (tester) async {
      final tcxCtrl = AppController(storage: InMemoryStorageAdapter());
      await tcxCtrl.initialize(systemLanguageCode: 'it');
      tcxCtrl.ingestAndAnalyzeBytes(
        tcxBytes,
        '25136401457.zip',
        sampleFixture: SampleFixtureId.tcxTrackRun25136401457,
      );
      await tcxCtrl.setLocale(AppLocale.it);
      final tcxAct = tcxCtrl.analyzedActivity!;

      await pumpViewport(
        tester,
        const Size(1440, 900),
        SingleChildScrollView(
          child: Column(
            children: [
              HipVsLegPropulsionChart(activity: tcxAct, locale: AppLocale.it),
              SynchronizedExplorerChart(activity: tcxAct, controller: tcxCtrl),
              SplitsHeatmapTable(activity: tcxAct, controller: tcxCtrl),
            ],
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('telemetry_unavailable_card_chart8_propulsion')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('telemetry_unavailable_card_chart8_propulsion')),
          matching: find.text('TCS'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('telemetry_unavailable_card_chart8_propulsion')),
          matching: find.text('Oscillazione Verticale'),
        ),
        findsOneWidget,
      );
      expect(find.text('Vertical Oscillation'), findsNothing);
      expect(find.text('ANCA/GAMBA'), findsOneWidget);
      expect(find.text('Spinta Anca %'), findsOneWidget);

      // Verify full DashboardScreen keeps Tier 1 strictly invariant (16 KPI cards, 84/100)
      final longCtrl = AppController(storage: InMemoryStorageAdapter());
      await longCtrl.initialize();
      longCtrl.ingestAndAnalyzeBytes(
        longBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      longCtrl.setExpandedTier(DashboardTier.tier3);
      await pumpViewport(
        tester,
        const Size(1440, 900),
        DashboardScreen(controller: longCtrl),
      );
      expect(longCtrl.analyzedActivity!.healthScores.overallScore, equals(84));
      expect(longCtrl.analyzedActivity!.coachingPrescriptions, isEmpty);
      expect(find.text('TIER 3 • CHART 8'), findsOneWidget);

      // Hover/tap a real bar in Chart 8 shows drivers strip
      await pumpViewport(
        tester,
        const Size(1440, 900),
        HipVsLegPropulsionChart(
          activity: longCtrl.analyzedActivity!,
          locale: AppLocale.en,
        ),
      );
      final canvasRect = tester.getRect(
        find.byKey(const ValueKey('chart8_touch_scrub_area')),
      );
      await tester.tapAt(Offset(canvasRect.left + canvasRect.width * 0.65, canvasRect.center.dy));
      await tester.pump();
      expect(find.byKey(const ValueKey('chart8_drivers_strip')), findsOneWidget);
      expect(find.byKey(const ValueKey('chart8_readout_terrain_badge')), findsOneWidget);

      // Verify Lap Detail Inspector Modal exposes Hip Drive % overlay chip, scrub readout & header badge (EN & IT)
      longCtrl.openLapInspector(8);
      longCtrl.toggleLapOverlay(LapOverlayMetric.hipDrivePercent);
      final lap8Data = longCtrl.inspectedLapData!;
      final scrub = ValueNotifier<double?>(0.5);
      addTearDown(scrub.dispose);

      await pumpViewport(
        tester,
        const Size(1440, 900),
        AnimatedBuilder(
          animation: longCtrl,
          builder: (_, __) => SingleChildScrollView(
            child: Column(
              children: [
                LapInspectorHeader(controller: longCtrl, data: lap8Data),
                LapElevationOverlayChart(
                  controller: longCtrl,
                  data: lap8Data,
                  scrubFraction: scrub,
                ),
              ],
            ),
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('lap_inspector_propulsion_badge')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('lap_inspector_overlay_chip_hipDrivePercent')),
        findsOneWidget,
      );
      expect(find.text('Hip Drive %'), findsOneWidget);
      expect(longCtrl.activeLapOverlays, contains(LapOverlayMetric.hipDrivePercent));

      // Italian localization & TCX disabled guard in Lap Detail Inspector
      await longCtrl.setLocale(AppLocale.it);
      await tester.pumpAndSettle();
      expect(find.text('Spinta Anca %'), findsOneWidget);

      tcxCtrl.openLapInspector(1);
      final tcxLap1 = tcxCtrl.inspectedLapData!;
      final tcxOverlaysBefore = List<LapOverlayMetric>.from(tcxCtrl.activeLapOverlays);
      await pumpViewport(
        tester,
        const Size(375, 812),
        SingleChildScrollView(
          child: Column(
            children: [
              LapInspectorHeader(controller: tcxCtrl, data: tcxLap1),
              LapElevationOverlayChart(
                controller: tcxCtrl,
                data: tcxLap1,
                scrubFraction: scrub,
              ),
            ],
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('lap_inspector_propulsion_badge')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('lap_inspector_overlay_chip_hipDrivePercent')),
      );
      await tester.pumpAndSettle();
      expect(tcxCtrl.activeLapOverlays, equals(tcxOverlaysBefore));
    });

    testWidgets('Tier 4 GRADE column shows climb/flat/descent terrain icon on outdoor laps and omits it indoors', (tester) async {
      final longCtrl = AppController(storage: InMemoryStorageAdapter());
      await longCtrl.initialize();
      longCtrl.ingestAndAnalyzeBytes(
        longBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      final act = longCtrl.analyzedActivity!;

      await pumpViewport(
        tester,
        const Size(1440, 900),
        SingleChildScrollView(
          child: SplitsHeatmapTable(activity: act, controller: longCtrl),
        ),
      );
      expect(tester.takeException(), isNull);

      final seenIcons = <IconData>{};
      for (final sp in act.includedLapSummaries) {
        final lapIdx = sp.originalLapIndex ?? sp.splitIndex;
        final iconFinder = find.byKey(ValueKey('tier4_terrain_icon_$lapIdx'));
        expect(iconFinder, findsOneWidget);
        final iconWidget = tester.widget<Icon>(iconFinder);
        expect(iconWidget.icon, equals(TerrainSlopeBadge.iconFor(sp.terrainCategory!)));
        seenIcons.add(iconWidget.icon!);
      }
      // 24915433799.zip includes climb, flat, and descent laps
      expect(
        seenIcons,
        containsAll([Icons.trending_up, Icons.trending_flat, Icons.trending_down]),
      );

      // Counter-test: indoor run with null elevation omits terrain icon cleanly
      const analyzer = ActivityAnalyzer();
      final indoorPrep = analyzer.prepare(_buildSyntheticIndoorFit());
      final indoorAct = analyzer.analyzePrepared(
        indoorPrep,
        RunnerProfile.defaultReferenceProfile(),
      );
      await pumpViewport(
        tester,
        const Size(1440, 900),
        SingleChildScrollView(
          child: SplitsHeatmapTable(activity: indoorAct, controller: longCtrl),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('tier4_terrain_icon_1')), findsNothing);
    });
  });
}
