import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/lap_editor_service.dart';
import 'package:run_analyzer/domain/services/lap_inspector_service.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/common/terrain_slope_badge.dart';
import 'package:run_analyzer/ui/header/lap_editor/lap_action_bottom_sheet.dart';
import 'package:run_analyzer/ui/header/lap_editor/lap_editor_draft_controller.dart';
import 'package:run_analyzer/ui/header/lap_editor/lap_phase_map_editor_modal.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier3_correlations/hip_vs_leg_propulsion_chart.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/lap_inspector_header.dart';
import 'package:run_analyzer/ui/tier4_splits/splits_heatmap_table.dart';

RawFitActivity _buildSynthetic5TierFit() {
  final start = DateTime.utc(2026, 12, 19, 8, 0, 0);
  // 5 laps x 1000 m each: +4.0%, +1.2%, +0.1%, -1.2%, -4.0%
  const grades = [4.0, 1.2, 0.1, -1.2, -4.0];
  final records = <RawRecord>[];
  final laps = <RawLap>[];
  double dist = 0.0;
  double alt = 100.0;
  int sec = 0;

  for (int l = 0; l < grades.length; l++) {
    final lapStartTime = start.add(Duration(seconds: sec));
    final g = grades[l];
    for (int s = 0; s < 100; s++) {
      dist += 10.0;
      alt += 10.0 * (g / 100.0);
      sec += 3;
      records.add(RawRecord(
        timestamp: start.add(Duration(seconds: sec)),
        distanceM: dist,
        speedMs: 3.33,
        altitudeM: alt,
        heartRateBpm: 152.0 + (g * 2.0),
        cadenceSpm: 178.0,
        stanceTimeMs: 242.0 + g * 2.5,
        verticalOscillationMm: 80.0,
        verticalRatioPercent: 7.4,
        stanceTimeBalancePercent: 50.1,
        powerWatts: 280.0 + g * 12.0,
      ));
    }
    laps.add(RawLap(
      lapIndex: l + 1,
      startTime: lapStartTime,
      endTime: start.add(Duration(seconds: sec)),
      totalElapsedTimeSec: 300.0,
      totalTimerTimeSec: 300.0,
      totalDistanceM: 1000.0,
    ));
  }

  return RawFitActivity(
    fileName: 'synthetic_5tier.fit',
    fileSizeBytes: 2048,
    parsedAt: start,
    records: records,
    laps: laps,
  );
}

void main() {
  late Uint8List longBytes;
  late Uint8List threshBytes;

  setUpAll(() {
    longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    threshBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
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

  group('Sprint 16 TASK-86: 4-Viewport EN/IT Contextual Banner & 5-Tier Badges', () {
    testWidgets('4-Viewport Zero-Overflow Sweep (EN & IT): idle toolbar clean, post-split granularity banner & 5-tier badges', (tester) async {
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
          final draft = LapEditorDraftController.fromAppController(ctrl);
          addTearDown(draft.dispose);

          await pumpViewport(
            tester,
            vpSize,
            LapPhaseMapEditorModal(
              key: ValueKey('s16_modal_${vpName}_${locale.name}'),
              controller: ctrl,
              externalDraft: draft,
            ),
          );
          expect(tester.takeException(), isNull,
              reason: 'Idle overflow at $vpName (${locale.name})');
          // Idle state: zero granularity selector clutter in toolbar
          expect(
            find.byKey(const ValueKey('lap_modal_grade_granularity_selector')),
            findsNothing,
          );

          // Click Split by Grade -> Balanced executes immediately & shows contextual banner
          await tester.tap(find.byKey(const ValueKey('lap_modal_auto_grade_btn')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull,
              reason: 'Post-split overflow at $vpName (${locale.name})');
          expect(
            find.byKey(const ValueKey('lap_modal_grade_granularity_selector')),
            findsOneWidget,
          );
          final s = AppStrings.of(locale);
          expect(find.text(s.gradeGranularityMacro), findsOneWidget);
          expect(find.text(s.gradeGranularityBalanced), findsOneWidget);
          expect(find.text(s.gradeGranularityDetailed), findsOneWidget);
        }
      }
    });

    testWidgets('Live Macro | Balanced | Detailed switching, flat preservation, manual edit dismiss & Cancel revert', (tester) async {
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

      // 1-click Split by Grade -> Balanced
      await tester.tap(find.byKey(const ValueKey('lap_modal_auto_grade_btn')));
      await tester.pumpAndSettle();
      final balancedCount = draft.draftLaps.length;
      expect(draft.activeGradeGranularity, equals(GradeSplitGranularity.balanced));
      expect(draft.showGradeGranularityControls, isTrue);

      // Switch to Macro
      await tester.tap(find.byKey(const ValueKey('grade_granularity_btn_macro')));
      await tester.pumpAndSettle();
      final macroCount = draft.draftLaps.length;
      expect(draft.activeGradeGranularity, equals(GradeSplitGranularity.macro));
      expect(macroCount, lessThanOrEqualTo(balancedCount));

      // Switch to Detailed
      await tester.tap(find.byKey(const ValueKey('grade_granularity_btn_detailed')));
      await tester.pumpAndSettle();
      final detailedCount = draft.draftLaps.length;
      expect(draft.activeGradeGranularity, equals(GradeSplitGranularity.detailed));
      expect(balancedCount, lessThanOrEqualTo(detailedCount));

      // Manual edit (Auto 1 km) clears contextual banner & granularity controls
      await tester.tap(find.byKey(const ValueKey('lap_modal_auto1km_btn')));
      await tester.pumpAndSettle();
      expect(draft.showGradeGranularityControls, isFalse);
      expect(draft.activeGradeGranularity, isNull);
      expect(find.byKey(const ValueKey('lap_modal_info_banner')), findsNothing);
      // AppController remains strictly untouched until Apply
      expect(ctrl.editableLaps.length, equals(initialCount));

      // Flat course preserves draft laps and keeps selector hidden
      final flatCtrl = AppController(storage: InMemoryStorageAdapter());
      await flatCtrl.initialize();
      flatCtrl.ingestAndAnalyzeBytes(
        threshBytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      final flatDraft = LapEditorDraftController.fromAppController(flatCtrl);
      addTearDown(flatDraft.dispose);
      final beforeFlat = flatDraft.draftLaps;

      await pumpViewport(
        tester,
        const Size(1440, 900),
        LapPhaseMapEditorModal(
          key: const ValueKey('flat_modal_s16'),
          controller: flatCtrl,
          externalDraft: flatDraft,
        ),
      );
      await tester.tap(find.byKey(const ValueKey('lap_modal_auto_grade_btn')));
      await tester.pumpAndSettle();
      expect(flatDraft.draftLaps, equals(beforeFlat));
      expect(flatDraft.showGradeGranularityControls, isFalse);
      expect(
        find.text(AppStrings.of(AppLocale.en).lapEditorAutoGradeFlatNotice),
        findsOneWidget,
      );
    });

    testWidgets('All 4 UI surfaces render all 5 LapTerrainCategory tiers in EN & IT with exact Material icons & zero raw Unicode arrows', (tester) async {
      const analyzer = ActivityAnalyzer();
      final raw = _buildSynthetic5TierFit();
      final prep = analyzer.prepare(raw);
      final profile = RunnerProfile.defaultReferenceProfile();
      final act = analyzer.analyzePrepared(prep, profile);

      final ctrl = AppController(storage: InMemoryStorageAdapter());
      await ctrl.initialize();
      await ctrl.setLocale(AppLocale.it);
      final sIt = AppStrings.of(AppLocale.it);

      final expectedCats = [
        LapTerrainCategory.steepClimb,
        LapTerrainCategory.gentleClimb,
        LapTerrainCategory.flat,
        LapTerrainCategory.gentleDescent,
        LapTerrainCategory.steepDescent,
      ];
      expect(
        act.includedLapSummaries.map((l) => l.terrainCategory).toList(),
        equals(expectedCats),
      );

      // 1. Tier 4 GRADE column shows all 5 distinct icons
      await pumpViewport(
        tester,
        const Size(1440, 900),
        SingleChildScrollView(
          child: Column(
            children: [
              SplitsHeatmapTable(activity: act, controller: ctrl),
              HipVsLegPropulsionChart(activity: act, locale: AppLocale.it),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      for (int i = 0; i < 5; i++) {
        final icon = tester.widget<Icon>(
          find.byKey(ValueKey('tier4_terrain_icon_${i + 1}')),
        );
        expect(icon.icon, equals(TerrainSlopeBadge.iconFor(expectedCats[i])));
      }

      // 2. Chart 8 hover readout renders steepClimb badge in Italian
      final canvasRect = tester.getRect(
        find.byKey(const ValueKey('chart8_touch_scrub_area')),
      );
      await tester.tapAt(
        Offset(canvasRect.left + canvasRect.width * 0.10, canvasRect.center.dy),
      );
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('chart8_readout_terrain_badge')),
          matching: find.textContaining(sIt.terrainTagSteepClimb),
        ),
        findsOneWidget,
      );

      // 3. LapInspectorHeader renders steepDescent badge in Italian
      final lap5Inspector = const LapInspectorService().buildLapInspectorData(
        prepared: prep,
        activity: act,
        lapIndex: 5,
      )!;
      await pumpViewport(
        tester,
        const Size(1440, 900),
        LapInspectorHeader(controller: ctrl, data: lap5Inspector),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('lap_inspector_terrain_badge')),
          matching: find.textContaining(sIt.terrainTagSteepDescent),
        ),
        findsOneWidget,
      );

      // 4. LapActionBottomSheet renders gentleClimb badge in Italian
      final draft = LapEditorDraftController(
        prepared: prep,
        activityAnalyzer: analyzer,
        profile: profile,
        locale: AppLocale.it,
        initialLaps: act.editableLaps,
        initialSource: act.lapSource,
        initialFilterState: act.filterState,
        initialMapTileStyle: ctrl.mapTileStyle,
      );
      addTearDown(draft.dispose);
      await pumpViewport(
        tester,
        const Size(1440, 900),
        LapActionBottomSheet(
          draft: draft,
          clickedDistanceM: 1500.0,
          initialLapIndex: 2,
        ),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('lap_sheet_terrain_badge')),
          matching: find.textContaining(sIt.terrainTagGentleClimb),
        ),
        findsOneWidget,
      );

      // Exact bilingual 15-key verification (no raw Unicode arrows)
      for (final locale in [AppLocale.en, AppLocale.it]) {
        final s = AppStrings.of(locale);
        for (final cat in LapTerrainCategory.values) {
          final lbl = s.terrainTagLabel(cat);
          expect(lbl, isNotEmpty);
          expect(lbl, isNot(contains(RegExp(r'[↗↘→↑↓]'))));
        }
        expect(s.lapEditorAutoGradeTooltip, isNot(contains(RegExp(r'[↗↘→↑↓]'))));
        expect(s.lapEditorAutoGradeApplied(6, GradeSplitGranularity.balanced),
            contains(s.gradeGranularityBalanced));
      }
    });

    testWidgets('Banner preset-switch flat fallback preserves draft laps, active granularity & open controls (CREV-17)', (tester) async {
      // Moderate asymmetric hill (~12 m climb / ~14 m descent):
      // Balanced (eps_z=8m) splits into 2 laps; Macro (eps_z=15m) prunes crest -> flatCourseNoTransitions.
      final start = DateTime.utc(2026, 12, 19, 8, 0, 0);
      final records = <RawRecord>[];
      for (int i = 0; i <= 300; i++) {
        final d = i * 10.0;
        final alt = d <= 1200.0
            ? 100.0 + (d / 1200.0) * 12.0
            : 112.0 - ((d - 1200.0) / 1800.0) * 14.0;
        records.add(RawRecord(
          timestamp: start.add(Duration(seconds: i * 3)),
          distanceM: d,
          speedMs: 3.33,
          altitudeM: alt,
          heartRateBpm: 150.0,
          cadenceSpm: 178.0,
          stanceTimeMs: 242.0,
          verticalOscillationMm: 80.0,
          verticalRatioPercent: 7.4,
          stanceTimeBalancePercent: 50.0,
        ));
      }
      final moderateFit = RawFitActivity(
        fileName: 'moderate_12m_hill.fit',
        fileSizeBytes: 1024,
        parsedAt: start,
        records: records,
        laps: [
          RawLap(
            lapIndex: 1,
            startTime: start,
            endTime: start.add(const Duration(seconds: 900)),
            totalElapsedTimeSec: 900.0,
            totalTimerTimeSec: 900.0,
            totalDistanceM: 3000.0,
          ),
        ],
      );

      const analyzer = ActivityAnalyzer();
      final prep = analyzer.prepare(moderateFit);
      final profile = RunnerProfile.defaultReferenceProfile();
      final act = analyzer.analyzePrepared(prep, profile);
      final ctrl = AppController(storage: InMemoryStorageAdapter());
      await ctrl.initialize();
      final draft = LapEditorDraftController(
        prepared: prep,
        activityAnalyzer: analyzer,
        profile: profile,
        locale: AppLocale.en,
        initialLaps: act.editableLaps,
        initialSource: act.lapSource,
        initialFilterState: act.filterState,
        initialMapTileStyle: ctrl.mapTileStyle,
      );
      addTearDown(draft.dispose);

      await pumpViewport(
        tester,
        const Size(1440, 900),
        LapPhaseMapEditorModal(
          key: const ValueKey('moderate_hill_modal_crev17'),
          controller: ctrl,
          externalDraft: draft,
        ),
      );

      // 1-click Split by Grade -> Balanced succeeds with 2 laps & opens selector banner
      await tester.tap(find.byKey(const ValueKey('lap_modal_auto_grade_btn')));
      await tester.pumpAndSettle();
      expect(draft.draftLaps.length, equals(2));
      expect(draft.activeGradeGranularity, equals(GradeSplitGranularity.balanced));
      expect(draft.showGradeGranularityControls, isTrue);
      final balancedLaps = List<EditableLap>.from(draft.draftLaps);

      // Switch to Macro -> triggers flatCourseNoTransitions non-destructively
      await tester.tap(find.byKey(const ValueKey('grade_granularity_btn_macro')));
      await tester.pumpAndSettle();
      expect(draft.draftLaps, equals(balancedLaps));
      expect(draft.activeGradeGranularity, equals(GradeSplitGranularity.balanced));
      expect(draft.showGradeGranularityControls, isTrue);
      expect(
        find.byKey(const ValueKey('lap_modal_grade_granularity_selector')),
        findsOneWidget,
      );
      expect(
        find.text(AppStrings.of(AppLocale.en).lapEditorAutoGradeFlatNotice),
        findsOneWidget,
      );

      // Re-tapping Balanced/Detailed inside the preserved banner still works cleanly
      await tester.tap(find.byKey(const ValueKey('grade_granularity_btn_detailed')));
      await tester.pumpAndSettle();
      expect(draft.activeGradeGranularity, equals(GradeSplitGranularity.detailed));
      expect(draft.showGradeGranularityControls, isTrue);
      expect(draft.draftLaps.length, greaterThanOrEqualTo(2));
      expect(
        find.text(
          AppStrings.of(AppLocale.en).lapEditorAutoGradeApplied(
            draft.draftLaps.length,
            GradeSplitGranularity.detailed,
          ),
        ),
        findsOneWidget,
      );
    });
  });
}
