import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/common/section_card.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/footer/llm_prompt_export_card.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier1_executive/health_score_panel.dart';
import 'package:run_analyzer/ui/tier2_timeseries/synchronized_explorer_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/stiffness_scatter_chart.dart';
import 'package:run_analyzer/ui/tier4_splits/splits_heatmap_table.dart';

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  const viewports = <Size>[
    Size(375, 812),
    Size(812, 375),
    Size(768, 1024),
    Size(1440, 900),
  ];

  late Uint8List longBytes;
  late Uint8List threshBytes;
  late Uint8List tcxBytes;

  setUpAll(() {
    longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    threshBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
    tcxBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
  });

  group('Sprint 18 (TASK-93 / US-94–US-96): Bilingual Copy & Font Safety', () {
    test('All 23 PRD §23.4 EN/IT keys match verbatim with zero raw Unicode arrows/triangles', () {
      final en = AppStrings.of(AppLocale.en);
      final it = AppStrings.of(AppLocale.it);

      final allValues = <String>[
        en.accordionActionExpand,
        en.accordionActionCollapse,
        en.accordionTier1PlainTitle,
        en.accordionTier2PlainTitle,
        en.accordionTier3PlainTitle,
        en.accordionTier4PlainTitle,
        en.accordionChipScore(84),
        en.accordionChip16Kpis,
        en.accordionChipVirtualCoach,
        en.accordionChipVirtualCoachCount(2),
        en.accordionChipMultiMetricChart,
        en.accordionChipElevation,
        en.accordionChipClickLapMap,
        en.accordionChip7Charts,
        en.accordionChipStiffness,
        en.accordionChipLrSymmetry,
        en.accordionChipHipVsLeg,
        en.accordionChipDecoupling,
        en.accordionChipFatigue,
        en.accordionChipLaps(29),
        en.accordionChipLaps(1),
        en.accordionChipHeatmapTable,
        en.accordionChipLapMapProfile,
        it.accordionActionExpand,
        it.accordionActionCollapse,
        it.accordionTier1PlainTitle,
        it.accordionTier2PlainTitle,
        it.accordionTier3PlainTitle,
        it.accordionTier4PlainTitle,
        it.accordionChipScore(83),
        it.accordionChip16Kpis,
        it.accordionChipVirtualCoach,
        it.accordionChipVirtualCoachCount(2),
        it.accordionChipMultiMetricChart,
        it.accordionChipElevation,
        it.accordionChipClickLapMap,
        it.accordionChip7Charts,
        it.accordionChipStiffness,
        it.accordionChipLrSymmetry,
        it.accordionChipHipVsLeg,
        it.accordionChipDecoupling,
        it.accordionChipFatigue,
        it.accordionChipLaps(27),
        it.accordionChipLaps(1),
        it.accordionChipHeatmapTable,
        it.accordionChipLapMapProfile,
      ];

      expect(en.accordionActionExpand, 'Expand');
      expect(it.accordionActionExpand, 'Apri');
      expect(en.accordionActionCollapse, 'Collapse');
      expect(it.accordionActionCollapse, 'Chiudi');
      expect(en.accordionTier1PlainTitle, 'Health Score, 16 KPIs & Virtual Coach');
      expect(it.accordionTier1PlainTitle, 'Valutazione, 16 KPI e Virtual Coach');
      expect(en.accordionTier2PlainTitle, 'Run Telemetry Timeline (15 Metrics)');
      expect(it.accordionTier2PlainTitle, 'Andamento Corsa nel Tempo (15 Metriche)');
      expect(en.accordionTier3PlainTitle, 'Biomechanics, Symmetry & Fatigue');
      expect(it.accordionTier3PlainTitle, 'Analisi Biomeccanica, Simmetria e Fatica');
      expect(en.accordionTier4PlainTitle, 'Per-Lap & Per-Km Detailed Table');
      expect(it.accordionTier4PlainTitle, 'Tabella Dettaglio per Lap e Chilometro');
      expect(en.accordionChipScore(84), 'Score 84/100');
      expect(it.accordionChipScore(83), 'Punteggio 83/100');
      expect(en.accordionChipClickLapMap, 'Click Lap -> Map');
      expect(it.accordionChipClickLapMap, 'Click su Lap -> Mappa');
      expect(en.accordionChipLaps(29), '29 Laps');
      expect(en.accordionChipLaps(1), '1 Lap');
      expect(it.accordionChipLaps(27), '27 Lap');
      expect(it.accordionChipLaps(1), '1 Lap');
      expect(en.accordionTierHeadingBody(1), en.accordionTier1PlainTitle);
      expect(it.accordionTierHeadingBody(4), it.accordionTier4PlainTitle);

      for (final value in allValues) {
        expect(value, isNot(contains('▾')));
        expect(value, isNot(contains('▴')));
        expect(value, isNot(contains('→')));
      }
    });
  });

  group('Sprint 18 (TASK-93 / US-94–US-96): 4-Viewport Accordion Clarity & Containment', () {
    testWidgets('Action pills, plain titles, preview chips, unified TIER 1–3 framing & zero overflow (4 viewports × EN/IT)', (tester) async {
      for (final locale in [AppLocale.en, AppLocale.it]) {
        final s = AppStrings.of(locale);
        for (final vp in viewports) {
          _setViewport(tester, vp);
          final ctrl = AppController();
          await ctrl.initialize(systemLanguageCode: locale.code);
          ctrl.ingestAndAnalyzeBytes(longBytes, '24915433799.zip');

          await tester.pumpWidget(
            MaterialApp(
              theme: LabTheme.darkTheme,
              home: DashboardScreen(controller: ctrl),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'Initial render $vp (${locale.code})');

          // Plain-language titles & preview chips visible even while TIER 2-4 collapsed
          expect(find.text(s.accordionTier1PlainTitle, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionTier2PlainTitle, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionTier3PlainTitle, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionTier4PlainTitle, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipScore(84), skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChip16Kpis, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipVirtualCoach, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipMultiMetricChart, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipElevation, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipClickLapMap, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChip7Charts, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipStiffness, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipLrSymmetry, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipHipVsLeg, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipDecoupling, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipFatigue, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipLaps(29), skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipHeatmapTable, skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipLapMapProfile, skipOffstage: false), findsOneWidget);

          // Anti-feature guard: strictly NO internal quick-jump summary bar anywhere
          expect(find.byKey(const ValueKey('accordion_quick_jump_bar'), skipOffstage: false), findsNothing);
          expect(find.byType(LlmPromptExportCard, skipOffstage: false), findsOneWidget);

          // TIER 1 expanded action pill = Collapse + up chevron; TIER 2-4 = Expand + down chevron
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('accordion_tier_action_pill_tier1'), skipOffstage: false),
              matching: find.text(s.accordionActionCollapse, skipOffstage: false),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('accordion_tier_action_pill_tier1'), skipOffstage: false),
              matching: find.byIcon(Icons.keyboard_arrow_up, skipOffstage: false),
            ),
            findsOneWidget,
          );
          for (final id in ['tier2', 'tier3', 'tier4']) {
            final pill = find.byKey(ValueKey('accordion_tier_action_pill_$id'), skipOffstage: false);
            expect(find.descendant(of: pill, matching: find.text(s.accordionActionExpand, skipOffstage: false)), findsOneWidget);
            expect(find.descendant(of: pill, matching: find.byIcon(Icons.keyboard_arrow_down, skipOffstage: false)), findsOneWidget);
          }

          // Flush unified containment check: TIER 1 body touches TIER 1 header with 0 px gap
          expect(find.byKey(const ValueKey('accordion_tier_body_tier1'), skipOffstage: false), findsOneWidget);
          expect(find.byKey(const ValueKey('accordion_tier_body_tier2'), skipOffstage: false), findsNothing);
          expect(find.byKey(const ValueKey('accordion_tier_body_tier3'), skipOffstage: false), findsNothing);
          final t1HeaderRect = tester.getRect(find.byKey(const ValueKey('accordion_tier_header_tier1'), skipOffstage: false));
          final t1BodyRect = tester.getRect(find.byKey(const ValueKey('accordion_tier_body_tier1'), skipOffstage: false));
          expect((t1BodyRect.top - t1HeaderRect.bottom).abs(), lessThan(0.5));
          expect(t1BodyRect.left, equals(t1HeaderRect.left));
          expect(t1BodyRect.right, equals(t1HeaderRect.right));

          // Switch to TIER 2 -> verify flush framing & chips persist in expanded state
          final t2Header = find.byKey(const ValueKey('accordion_tier_header_tier2'), skipOffstage: false);
          await tester.ensureVisible(t2Header);
          await tester.pumpAndSettle();
          await tester.tap(t2Header);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'TIER 2 $vp (${locale.code})');
          expect(find.byType(HealthScorePanel), findsNothing);
          expect(find.byType(SynchronizedExplorerChart, skipOffstage: false), findsOneWidget);
          expect(find.byKey(const ValueKey('accordion_tier_body_tier2'), skipOffstage: false), findsOneWidget);
          expect(find.text(s.accordionChipClickLapMap, skipOffstage: false), findsOneWidget);
          final t2HeaderRect = tester.getRect(t2Header);
          final t2BodyRect = tester.getRect(find.byKey(const ValueKey('accordion_tier_body_tier2'), skipOffstage: false));
          expect((t2BodyRect.top - t2HeaderRect.bottom).abs(), lessThan(0.5));

          // Switch to TIER 3 -> verify flush framing
          final t3Header = find.byKey(const ValueKey('accordion_tier_header_tier3'), skipOffstage: false);
          await tester.ensureVisible(t3Header);
          await tester.pumpAndSettle();
          await tester.tap(t3Header);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'TIER 3 $vp (${locale.code})');
          expect(find.byType(StiffnessScatterChart, skipOffstage: false), findsOneWidget);
          expect(find.byKey(const ValueKey('accordion_tier_body_tier3'), skipOffstage: false), findsOneWidget);
          final t3HeaderRect = tester.getRect(t3Header);
          final t3BodyRect = tester.getRect(find.byKey(const ValueKey('accordion_tier_body_tier3'), skipOffstage: false));
          expect((t3BodyRect.top - t3HeaderRect.bottom).abs(), lessThan(0.5));

          // Switch to TIER 4 -> verify attachedToAccordionHeader == true & flush top chrome
          final t4Header = find.byKey(const ValueKey('accordion_tier_header_tier4'), skipOffstage: false);
          await tester.ensureVisible(t4Header);
          await tester.pumpAndSettle();
          await tester.tap(t4Header);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'TIER 4 $vp (${locale.code})');
          final sliverTable = tester.widget<SliverSplitsHeatmapTable>(
            find.byType(SliverSplitsHeatmapTable, skipOffstage: false),
          );
          expect(sliverTable.attachedToAccordionHeader, isTrue);
          expect(find.byKey(const ValueKey('tier4_sticky_header_row'), skipOffstage: false), findsOneWidget);
          expect(find.byType(LlmPromptExportCard, skipOffstage: false), findsOneWidget);
        }
      }
    });

    testWidgets('Live dynamic chips update across fixtures (84->83 TCX, Coach count, 29 Laps -> 1 Lap)', (tester) async {
      _setViewport(tester, const Size(1440, 900));
      final ctrl = AppController();
      await ctrl.initialize(systemLanguageCode: 'en');
      ctrl.ingestAndAnalyzeBytes(longBytes, '24915433799.zip');

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: ctrl),
        ),
      );
      await tester.pumpAndSettle();

      // Baseline 24915433799.zip: Score 84/100, Virtual Coach (0 rx), 29 Laps
      expect(find.text('Score 84/100'), findsOneWidget);
      expect(find.text('Virtual Coach'), findsOneWidget);
      expect(find.text('29 Laps'), findsOneWidget);

      // Collapse editable laps to Single Lap -> live counter chip becomes singular '1 Lap'
      final single = ctrl.activityAnalyzer.lapEditor.collapseToSingleLap(
        rawTotalDistanceM: ctrl.preparedActivity!.rawTotalDistanceM,
      );
      final accepted = ctrl.applyLapEditorDraft(
        editableLaps: single,
        lapSource: LapSource.custom,
        filterState: LapFilterState(
          selectedPhases: {PhaseFilterGroup.fromLapPhase(single.first.phase)},
        ),
      );
      expect(accepted, isTrue);
      await tester.pumpAndSettle();
      expect(find.text('1 Lap'), findsOneWidget);
      expect(find.text('29 Laps'), findsNothing);

      // Load 25271317917.zip (threshold workout) -> Virtual Coach ({C}) with live count > 0
      ctrl.ingestAndAnalyzeBytes(threshBytes, '25271317917.zip');
      await tester.pumpAndSettle();
      final rxCount = ctrl.analyzedActivity!.coachingPrescriptions.length;
      expect(rxCount, greaterThan(0));
      expect(find.text('Virtual Coach ($rxCount)'), findsOneWidget);
      expect(
        find.text('Score ${ctrl.analyzedActivity!.healthScores.overallScore}/100'),
        findsOneWidget,
      );

      // Switch to IT + TCX 25136401457.zip -> Punteggio 83/100 & 27 Lap
      await ctrl.setLocale(AppLocale.it);
      ctrl.ingestAndAnalyzeBytes(tcxBytes, '25136401457.zip');
      await tester.pumpAndSettle();
      expect(find.text('Punteggio 83/100'), findsOneWidget);
      expect(find.text('27 Lap'), findsOneWidget);
      expect(find.text('Apri'), findsNWidgets(3));
      expect(find.text('Chiudi'), findsOneWidget);
    });

    testWidgets('TIER 4 sticky header remains pinned with 0.0 px horizontal lock-step during scroll', (tester) async {
      _setViewport(tester, const Size(1440, 900));
      final ctrl = AppController();
      await ctrl.initialize(systemLanguageCode: 'en');
      ctrl.ingestAndAnalyzeBytes(longBytes, '24915433799.zip');
      ctrl.setExpandedTier(DashboardTier.tier4);

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: ctrl),
        ),
      );
      await tester.pumpAndSettle();

      // Verify flush top-chrome left/right match TIER 4 header
      final t4HeaderRect = tester.getRect(find.byKey(const ValueKey('accordion_tier_header_tier4')));
      final stickyBefore = tester.getRect(find.byKey(const ValueKey('tier4_sticky_header_row')));
      expect(stickyBefore.left, equals(t4HeaderRect.left));
      expect(stickyBefore.right, equals(t4HeaderRect.right));

      // Scroll vertically past the TIER 4 header & table top chrome so sticky header pins at top edge
      final scrollFinder = find.byKey(const ValueKey('dashboard_main_scroll_view'));
      final scrollRect = tester.getRect(scrollFinder);
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: scrollFinder, matching: find.byType(Scrollable)).first,
      );
      scrollable.position.jumpTo(stickyBefore.top + 220.0);
      await tester.pumpAndSettle();

      final stickyAfter = tester.getRect(find.byKey(const ValueKey('tier4_sticky_header_row')));
      final frozenColRect = tester.getRect(find.byKey(const ValueKey('tier4_frozen_split_column')));
      final stickyMetricsLeft = tester.getRect(
        find.byKey(const ValueKey('tier4_header_horizontal_scroll')),
      ).left;
      final bodyMetricsLeft = tester.getRect(
        find.byKey(const ValueKey('tier4_metrics_scroll_view')),
      ).left;

      // Sticky header stays pinned cleanly at the top edge of the scroll viewport
      expect((stickyAfter.top - scrollRect.top).abs(), lessThan(1.0));
      // 0.0 px horizontal lock-step between sticky header and frozen/scrollable body
      expect((stickyAfter.left - t4HeaderRect.left).abs(), lessThan(0.01));
      expect((stickyMetricsLeft - bodyMetricsLeft).abs(), lessThan(0.01));
      expect((stickyMetricsLeft - frozenColRect.right).abs(), lessThan(0.01));
      expect(find.byType(TierSectionHeader, skipOffstage: false), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Opening a TIER scrolls its header smoothly to the top of the scroll viewport',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final controller = AppController(storage: _MemoryStorage());
        await controller.initialize(systemLanguageCode: 'en');
        controller.ingestAndAnalyzeBytes(longRunZipBytes, '24915433799.zip');
        controller.setExpandedTier(null);

        await tester.pumpWidget(_wrapApp(controller));
        await tester.pumpAndSettle();

        final scrollFinder = find.byKey(const ValueKey('dashboard_main_scroll_view'));
        final scrollTop = tester.getRect(scrollFinder).top;

        // Open TIER 3 (tallest section, guaranteed scrollable to top edge)
        await tester.tap(find.byKey(const ValueKey('accordion_tier_header_tier3')));
        await tester.pumpAndSettle();

        final t3Top = tester.getRect(
          find.byKey(const ValueKey('accordion_tier_header_tier3')),
        ).top;
        expect((t3Top - scrollTop).abs(), lessThan(1.0));

        // Open TIER 4 while scrolled down -> TIER 3 collapses and TIER 4 aligns to viewport top
        await tester.ensureVisible(
          find.byKey(const ValueKey('accordion_tier_header_tier4')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('accordion_tier_header_tier4')));
        await tester.pumpAndSettle();

        final t4Top = tester.getRect(
          find.byKey(const ValueKey('accordion_tier_header_tier4')),
        ).top;
        expect((t4Top - scrollTop).abs(), lessThan(1.0));

        expect(tester.takeException(), isNull);
      },
    );
  });
}
