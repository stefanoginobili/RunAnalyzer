import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/explorer_metric.dart';
import 'package:run_analyzer/domain/models/lap_inspector_data.dart';
import 'package:run_analyzer/domain/models/llm_prompt_export.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/chart_reading_guide_builder.dart';
import 'package:run_analyzer/domain/services/kpi_tooltip_builder.dart';
import 'package:run_analyzer/domain/services/lap_editor_service.dart';
import 'package:run_analyzer/domain/services/lap_inspector_service.dart';
import 'package:run_analyzer/domain/services/split_tooltip_builder.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/platform/file_picker_adapter.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/common/metric_tooltip.dart';
import 'package:run_analyzer/ui/common/terrain_slope_badge.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/footer/llm_prompt_export_card.dart';
import 'package:run_analyzer/ui/footer/llm_prompt_preview_dialog.dart';
import 'package:run_analyzer/ui/header/activity_banner.dart';
import 'package:run_analyzer/ui/header/activity_lap_summary_bar.dart';
import 'package:run_analyzer/ui/header/hardware_details_sheet.dart';
import 'package:run_analyzer/ui/header/lap_editor/lap_action_bottom_sheet.dart';
import 'package:run_analyzer/ui/header/lap_editor/lap_editor_draft_controller.dart';
import 'package:run_analyzer/ui/header/lap_editor/lap_phase_map_editor_modal.dart';
import 'package:run_analyzer/ui/header/placement_warning_banner.dart';
import 'package:run_analyzer/ui/header/profile_manager_modal.dart';
import 'package:run_analyzer/ui/header/top_control_bar.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier1_executive/health_score_panel.dart';
import 'package:run_analyzer/ui/tier1_executive/kpi_cards_grid.dart';
import 'package:run_analyzer/ui/tier1_executive/virtual_coach_panel.dart';
import 'package:run_analyzer/ui/tier2_timeseries/synchronized_explorer_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/aerobic_decoupling_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/fatigue_drift_radar_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/gait_duty_ribbon_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/gct_asymmetry_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/hip_vs_leg_propulsion_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/pace_bucket_profile_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/stiffness_scatter_chart.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/lap_inspector_content.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/map_tile_provider.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/lap_inspector_header.dart';
import 'package:run_analyzer/ui/tier4_splits/splits_heatmap_table.dart';

class _FakeIndoorIngestor extends ActivityIngestor {
  final RawFitActivity raw;
  const _FakeIndoorIngestor(this.raw);

  @override
  RawFitActivity ingestBytes(Uint8List bytes, {String fileName = 'indoor.fit'}) =>
      raw;
}

RawFitActivity _buildGoldenIndoorTreadmillActivity() {
  final start = DateTime.utc(2026, 12, 9, 7, 30, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int i = 0; i < 320; i++) {
    const v = 3.4;
    if (i > 0) dist += v;
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: i)),
      latitudeDeg: null,
      longitudeDeg: null,
      distanceM: dist,
      speedMs: v + math.sin(i * 0.08) * 0.12,
      altitudeM: 112.0,
      heartRateBpm: 146.0 + (i * 12 / 320),
      cadenceSpm: 176.0,
      powerWatts: 275.0,
      stanceTimeMs: 242.0,
      verticalOscillationMm: 80.0,
      stepLengthMm: 1150.0,
    ));
  }
  return RawFitActivity(
    fileName: 'treadmill_steady_5k.fit',
    fileSizeBytes: 1024,
    parsedAt: start,
    records: records,
    laps: [
      RawLap(
        lapIndex: 1,
        startTime: start,
        endTime: start.add(const Duration(seconds: 319)),
        totalElapsedTimeSec: 319.0,
        totalTimerTimeSec: 319.0,
        totalDistanceM: dist,
        intensity: 0,
      ),
    ],
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();

    // Load TrueType fonts from Flutter SDK or system so numbers and labels render crisp & readable
    final fontDir = Directory('/sdks/flutter/bin/cache/artifacts/material_fonts');
    if (fontDir.existsSync()) {
      final robotoLoader = FontLoader('Roboto');
      for (final name in ['Roboto-Regular.ttf', 'Roboto-Bold.ttf', 'Roboto-Medium.ttf']) {
        final f = File('${fontDir.path}/$name');
        if (f.existsSync()) {
          robotoLoader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
        }
      }
      await robotoLoader.load();

      final iconFile = File('${fontDir.path}/MaterialIcons-Regular.otf');
      if (iconFile.existsSync()) {
        final iconLoader = FontLoader('MaterialIcons');
        iconLoader.addFont(Future.value(ByteData.view(iconFile.readAsBytesSync().buffer)));
        await iconLoader.load();
      }
    } else {
      final sysFontDir = Directory('/usr/share/fonts/truetype/roboto/unhinted/RobotoTTF');
      if (sysFontDir.existsSync()) {
        final robotoLoader = FontLoader('Roboto');
        for (final name in ['Roboto-Regular.ttf', 'Roboto-Bold.ttf', 'Roboto-Medium.ttf']) {
          final f = File('${sysFontDir.path}/$name');
          if (f.existsSync()) {
            robotoLoader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
          }
        }
        await robotoLoader.load();
      }
    }
  });

  group('Visual Golden Screenshot Suite (Crisp PNG Renderings)', () {
    late AppController controller;

    setUp(() async {
      controller = AppController();
      await controller.profileRepo.initialize();

      final zipFile = File('test/fixtures/24915433799.zip');
      expect(zipFile.existsSync(), isTrue);
      final bytes = zipFile.readAsBytesSync();
      controller.ingestAndAnalyzeBytes(bytes, '24915433799.zip');
      expect(controller.analyzedActivity, isNotNull);
    });

    Future<void> captureWidget({
      required WidgetTester tester,
      required Widget widget,
      required String outputPath,
      required Size size,
      Future<void> Function()? beforeCapture,
      bool settle = true,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final key = GlobalKey();

      final appWidget = LapMapTileProviderScope(
        tileBuilder: offlineProceduralMapTileBuilder,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: LabTheme.darkTheme,
          home: Scaffold(
            backgroundColor: LabTheme.background,
            body: Center(
              child: beforeCapture != null
                  ? SizedBox(width: size.width, height: size.height, child: widget)
                  : RepaintBoundary(
                      key: key,
                      child: SizedBox(
                        width: size.width,
                        height: size.height,
                        child: widget,
                      ),
                    ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(
        beforeCapture != null
            ? RepaintBoundary(key: key, child: appWidget)
            : appWidget,
      );
      if (settle) {
        await tester.pumpAndSettle();
      } else {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
      }

      if (beforeCapture != null) {
        await beforeCapture();
        if (settle) {
          await tester.pumpAndSettle();
        } else {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 220));
        }
      }

      await tester.runAsync(() async {
        final element = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
        if (element == null) {
          throw StateError('RenderRepaintBoundary not found for $outputPath');
        }
        final ui.Image image = await element.toImage(pixelRatio: 1.0);
        final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        final Uint8List pngBytes = byteData!.buffer.asUint8List();

        final file = File(outputPath);
        file.parent.createSync(recursive: true);
        file.writeAsBytesSync(pngBytes);
        expect(file.existsSync(), isTrue);
        expect(file.lengthSync(), greaterThan(1000));
      });
    }

    testWidgets('01: Full Dashboard Overview', (tester) async {
      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath: 'docs/04-reviews/screenshots/01-full-dashboard-overview.png',
        size: const Size(1600, 1200),
      );
    });

    testWidgets('02: Tier 1 Executive and Virtual Coach', (tester) async {
      final act = controller.analyzedActivity!;
      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HealthScorePanel(scores: act.healthScores),
              const SizedBox(height: 16),
              KpiCardsGrid(activity: act),
              const SizedBox(height: 16),
              VirtualCoachPanel(
                strengths: act.coachingStrengths,
                prescriptions: act.coachingPrescriptions,
              ),
            ],
          ),
        ),
        outputPath: 'docs/04-reviews/screenshots/02-tier1-executive-and-coach.png',
        size: const Size(1400, 1850),
      );
    });

    testWidgets('03: Tier 2 Timeseries Explorer', (tester) async {
      final act = controller.analyzedActivity!;
      await captureWidget(
        tester: tester,
        widget: Padding(
          padding: const EdgeInsets.all(20),
          child: SynchronizedExplorerChart(activity: act, controller: controller),
        ),
        outputPath: 'docs/04-reviews/screenshots/03-tier2-timeseries-explorer.png',
        size: const Size(1400, 720),
      );
    });

    testWidgets('04: Tier 3 Stiffness and Gait Charts', (tester) async {
      final act = controller.analyzedActivity!;
      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StiffnessScatterChart(activity: act),
              const SizedBox(height: 16),
              GaitDutyRibbonChart(activity: act),
            ],
          ),
        ),
        outputPath: 'docs/04-reviews/screenshots/04-tier3-stiffness-and-gait-charts.png',
        size: const Size(1400, 850),
      );
    });

    testWidgets('05: Tier 3 Asymmetry Decoupling Fatigue', (tester) async {
      final act = controller.analyzedActivity!;
      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GctAsymmetryChart(activity: act),
              const SizedBox(height: 16),
              AerobicDecouplingChart(activity: act),
              const SizedBox(height: 16),
              PaceBucketProfileChart(activity: act),
              const SizedBox(height: 16),
              FatigueDriftRadarChart(activity: act),
            ],
          ),
        ),
        outputPath: 'docs/04-reviews/screenshots/05-tier3-asymmetry-decoupling-fatigue.png',
        size: const Size(1400, 1500),
      );
    });

    testWidgets('06: Tier 4 Splits Heatmap Table', (tester) async {
      final act = controller.analyzedActivity!;
      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: SplitsHeatmapTable(activity: act, controller: controller),
        ),
        outputPath: 'docs/04-reviews/screenshots/06-tier4-splits-heatmap-table.png',
        size: const Size(1400, 1250),
      );
    });

    testWidgets('07: Profile Manager Modal', (tester) async {
      await captureWidget(
        tester: tester,
        widget: Center(
          child: ProfileManagerModal(controller: controller),
        ),
        outputPath: 'docs/04-reviews/screenshots/07-profile-manager-modal.png',
        size: const Size(1000, 800),
      );
    });

    testWidgets('08: Italian Dashboard Overview', (tester) async {
      await controller.setLocale(AppLocale.it);
      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath: 'docs/04-reviews/screenshots/08-italian-dashboard-overview.png',
        size: const Size(1600, 1200),
      );
      // Reset back to English
      await controller.setLocale(AppLocale.en);
    });

    testWidgets('09: Tier 4 Column Tooltip Preview', (tester) async {
      final act = controller.analyzedActivity!;
      const builder = SplitTooltipBuilder();
      final specs = builder.buildAllTooltips(
        activity: act,
        profile: act.profile,
        runType: act.sessionRunType,
        locale: AppLocale.en,
      );
      final kLegSpec = specs.firstWhere((s) => s.shortHeaderLabel == 'k_leg');

      await captureWidget(
        tester: tester,
        widget: Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: LabTheme.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: LabTheme.border),
            ),
            child: ScientificTooltipCard(spec: kLegSpec, locale: AppLocale.en),
          ),
        ),
        outputPath: 'docs/04-reviews/screenshots/09-tier4-column-tooltip-preview.png',
        size: const Size(600, 500),
      );
    });

    testWidgets('10: Sprint 4 Auto-Trim 4x1600m Overview', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath: 'docs/04-reviews/screenshots/10-sprint4-auto-trim-4x1600m-overview.png',
        size: const Size(1600, 1200),
      );
    });

    testWidgets('11: Sprint 4 4x1600m FIT Laps Table', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: SplitsHeatmapTable(activity: act, controller: controller),
        ),
        outputPath: 'docs/04-reviews/screenshots/11-sprint4-4x1600m-fit-laps-table.png',
        size: const Size(1460, 680),
      );
    });

    testWidgets('12: Sprint 4 Heuristic Suggestion Long Run', (tester) async {
      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath: 'docs/04-reviews/screenshots/12-sprint4-heuristic-suggestion-longrun.png',
        size: const Size(1600, 1200),
      );
    });

    testWidgets('13: Sprint 4 Heuristic Phase Filter & Splits Table', (tester) async {
      controller.applyHeuristicPhaseLaps();
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ActivityLapSummaryBar(controller: controller),
              const SizedBox(height: 16),
              SplitsHeatmapTable(activity: act, controller: controller),
            ],
          ),
        ),
        outputPath: 'docs/04-reviews/screenshots/13-sprint4-manual-midlap-partial-trim.png',
        size: const Size(1460, 1050),
      );
    });

    testWidgets('14: Sprint 4 Filtering Italian UI', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      await controller.setLocale(AppLocale.it);
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TopControlBar(controller: controller),
              const SizedBox(height: 8),
              ActivityBanner(activity: act, locale: AppLocale.it),
              const SizedBox(height: 8),
              ActivityLapSummaryBar(controller: controller),
              const SizedBox(height: 16),
              AerobicDecouplingChart(activity: act, locale: AppLocale.it),
              const SizedBox(height: 16),
              SplitsHeatmapTable(activity: act, controller: controller),
            ],
          ),
        ),
        outputPath: 'docs/04-reviews/screenshots/14-sprint4-trimming-italian-ui.png',
        size: const Size(1540, 1450),
      );
      await controller.setLocale(AppLocale.en);
    });

    testWidgets('15: Sprint 5 Dual-Lane Filter & Lap Editor', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ActivityBanner(activity: act, locale: AppLocale.en),
              const SizedBox(height: 12),
              ActivityLapSummaryBar(controller: controller),
            ],
          ),
        ),
        outputPath: 'docs/04-reviews/screenshots/15-sprint5-dual-lane-trim-lap-editor.png',
        size: const Size(1480, 480),
      );
    });

    testWidgets('16: Sprint 5 Mid-Repeat Split Unified Dashboard Sync', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      controller.splitLapAt(2710.0);
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SynchronizedExplorerChart(activity: act, controller: controller),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: GaitDutyRibbonChart(activity: act)),
                  const SizedBox(width: 14),
                  Expanded(child: GctAsymmetryChart(activity: act)),
                ],
              ),
              const SizedBox(height: 14),
              SplitsHeatmapTable(activity: act, controller: controller),
            ],
          ),
        ),
        outputPath: 'docs/04-reviews/screenshots/16-sprint5-mid-repeat-split-unified-sync.png',
        size: const Size(1540, 1460),
      );
    });

    testWidgets('17: Sprint 5 Context Menu & Phase Filter', (tester) async {
      controller.removeLapBoundary(0);
      controller.updateLapPhase(1, LapPhase.warmup);

      await captureWidget(
        tester: tester,
        widget: Padding(
          padding: const EdgeInsets.all(20),
          child: LapPhaseMapEditorModal(controller: controller),
        ),
        outputPath: 'docs/04-reviews/screenshots/17-sprint5-context-menu-and-phase-trim.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          final laneRect =
              tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
          final rawTotal = controller.preparedActivity!.rawTotalDistanceM;
          final dx = laneRect.left +
              14.0 +
              ((1100.0 / rawTotal) * (laneRect.width - 28.0));
          await tester.tapAt(
            Offset(dx, laneRect.center.dy),
          );
        },
      );
    });

    testWidgets('18: Sprint 5 Lap Editor Italian UI', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      controller.selectAllLaps();
      await controller.setLocale(AppLocale.it);
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ActivityBanner(activity: act, locale: AppLocale.it),
              const SizedBox(height: 10),
              ActivityLapSummaryBar(controller: controller),
              const SizedBox(height: 14),
              SplitsHeatmapTable(activity: act, controller: controller),
            ],
          ),
        ),
        outputPath: 'docs/04-reviews/screenshots/18-sprint5-lap-editor-italian-ui.png',
        size: const Size(1540, 1200),
      );
      await controller.setLocale(AppLocale.en);
    });

    testWidgets('19: Sprint 6 Mobile Portrait Empty State & Adaptive Header', (tester) async {
      final emptyController = AppController(storage: InMemoryStorageAdapter());
      await emptyController.initialize(systemLanguageCode: 'en');

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: emptyController),
        outputPath:
            'docs/04-reviews/screenshots/19-sprint6-mobile-portrait-empty-and-header.png',
        size: const Size(390, 844),
      );
    });

    testWidgets('20: Sprint 6 Mobile Portrait Tier 1, Trim & Virtual Coach', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ActivityBanner(activity: act, locale: AppLocale.en),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ActivityLapSummaryBar(controller: controller),
                    HealthScorePanel(
                      scores: act.healthScores,
                      locale: AppLocale.en,
                      profile: act.profile,
                      runType: act.sessionRunType,
                      isHillyCourse: act.isHillyCourse,
                    ),
                    const SizedBox(height: 12),
                    KpiCardsGrid(activity: act, locale: AppLocale.en),
                    const SizedBox(height: 12),
                    VirtualCoachPanel(
                      strengths: act.coachingStrengths,
                      prescriptions: act.coachingPrescriptions,
                      locale: AppLocale.en,
                      profile: act.profile,
                      runType: act.sessionRunType,
                      isHillyCourse: act.isHillyCourse,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/20-sprint6-mobile-portrait-tier1-trim-coach.png',
        size: const Size(390, 3550),
      );
    });

    testWidgets('21: Sprint 6 Mobile Portrait Charts Tier 2 & Tier 3', (tester) async {
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SynchronizedExplorerChart(activity: act, controller: controller),
              const SizedBox(height: 12),
              GaitDutyRibbonChart(activity: act, locale: AppLocale.en),
              const SizedBox(height: 12),
              GctAsymmetryChart(activity: act, locale: AppLocale.en),
              const SizedBox(height: 12),
              PaceBucketProfileChart(activity: act, locale: AppLocale.en),
              const SizedBox(height: 12),
              FatigueDriftRadarChart(activity: act, locale: AppLocale.en),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/21-sprint6-mobile-portrait-charts-tier2-tier3.png',
        size: const Size(390, 2560),
      );
    });

    testWidgets('22: Sprint 6 Mobile Portrait Tier 4 Frozen SPLIT & Scientific Sheet', (tester) async {
      controller.applyHeuristicPhaseLaps();
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: SplitsHeatmapTable(activity: act, controller: controller),
        ),
        outputPath:
            'docs/04-reviews/screenshots/22-sprint6-mobile-portrait-tier4-frozen-and-sheet.png',
        size: const Size(390, 844),
        beforeCapture: () async {
          final metricsScrollFinder =
              find.byKey(const ValueKey('tier4_metrics_scroll_view'));
          final topLeft = tester.getTopLeft(metricsScrollFinder);
          await tester.dragFrom(
            topLeft + const Offset(100, 20),
            const Offset(-280, 0),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('RE_GAP'));
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('23: Sprint 6 Mobile Edit Laps & Profile Manager Sheets (IT)', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      await controller.setLocale(AppLocale.it);

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left 390x844 frame: Edit Laps Sheet in Italian
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      border: Border.all(color: LabTheme.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.bottomCenter,
                    child: Material(
                      color: const Color(0xFF141923),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            const BorderRadius.vertical(top: Radius.circular(16)),
                        side: BorderSide(
                          color: LabTheme.primaryCyan.withOpacity(0.45),
                          width: 1.2,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: LapPhaseMapEditorModal(controller: controller),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Right 390x844 frame: Responsive Profile Manager Sheet in Italian
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      border: Border.all(color: LabTheme.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ProfileManagerModal(controller: controller),
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/23-sprint6-mobile-edit-laps-and-profile-sheets.png',
        size: const Size(816, 868),
      );
      await controller.setLocale(AppLocale.en);
    });

    testWidgets('24: Sprint 6 Mobile Landscape (812x375) & Tablet (768x1024)', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Top: Mobile Landscape 812x375
              Container(
                width: 812,
                height: 375,
                decoration: BoxDecoration(
                  border: Border.all(color: LabTheme.primaryCyan.withOpacity(0.5)),
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(812, 375)),
                  child: DashboardScreen(controller: controller),
                ),
              ),
              const SizedBox(height: 16),
              // Bottom: Tablet 768x1024
              Container(
                width: 768,
                height: 1024,
                decoration: BoxDecoration(
                  border: Border.all(color: LabTheme.primaryCyan.withOpacity(0.5)),
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(768, 1024)),
                  child: DashboardScreen(controller: controller),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/24-sprint6-mobile-landscape-and-tablet.png',
        size: const Size(844, 1448),
      );
    });

    testWidgets('25: Sprint 7 Active-Only Phase Filter Editor & Tier 1', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ActivityBanner(activity: act, locale: AppLocale.en),
              const SizedBox(height: 12),
              ActivityLapSummaryBar(controller: controller),
              const SizedBox(height: 14),
              HealthScorePanel(scores: act.healthScores),
              const SizedBox(height: 14),
              KpiCardsGrid(activity: act),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/25-sprint7-active-only-filter-editor-and-tier1.png',
        size: const Size(1540, 1480),
      );
    });

    testWidgets('26: Sprint 7 Non-Contiguous Charts Discontinuities & Dual Crosshair', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await captureWidget(
        tester: tester,
        widget: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final act = controller.analyzedActivity!;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SynchronizedExplorerChart(activity: act, controller: controller),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: GaitDutyRibbonChart(activity: act)),
                      const SizedBox(width: 14),
                      Expanded(child: GctAsymmetryChart(activity: act)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AerobicDecouplingChart(activity: act),
                ],
              ),
            );
          },
        ),
        outputPath:
            'docs/04-reviews/screenshots/26-sprint7-noncontiguous-charts-discontinuities.png',
        size: const Size(1540, 1480),
        beforeCapture: () async {
          controller.setHoveredIndex(180);
        },
      );
    });

    testWidgets('27: Sprint 7 Tier 4 Table & Per-Lap Override Excluding Lap 2', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      controller.toggleLapInclusion(2, forceInclude: false);
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ActivityLapSummaryBar(controller: controller),
              const SizedBox(height: 14),
              SplitsHeatmapTable(activity: act, controller: controller),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/27-sprint7-tier4-table-and-perlap-override.png',
        size: const Size(1540, 1020),
      );
    });

    testWidgets('28: Sprint 7 Heuristic Warm-Up Lap Creation Before & After (Long Run)', (tester) async {
      final bytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      final beforeCtrl = AppController(storage: InMemoryStorageAdapter());
      await beforeCtrl.profileRepo.initialize();
      beforeCtrl.ingestAndAnalyzeBytes(
        bytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );

      final afterCtrl = AppController(storage: InMemoryStorageAdapter());
      await afterCtrl.profileRepo.initialize();
      afterCtrl.ingestAndAnalyzeBytes(
        bytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      afterCtrl.applyHeuristicPhaseLaps();

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ActivityLapSummaryBar(controller: beforeCtrl),
              const SizedBox(height: 16),
              ActivityLapSummaryBar(controller: afterCtrl),
              const SizedBox(height: 16),
              AerobicDecouplingChart(activity: afterCtrl.analyzedActivity!),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/28-sprint7-heuristic-lap-creation-longrun.png',
        size: const Size(1540, 1220),
      );
    });

    testWidgets('29: Sprint 7 Italian Phase Filter UI (4x1600m Active Only)', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      await controller.setLocale(AppLocale.it);
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TopControlBar(controller: controller),
              const SizedBox(height: 8),
              ActivityBanner(activity: act, locale: AppLocale.it),
              const SizedBox(height: 8),
              ActivityLapSummaryBar(controller: controller),
              const SizedBox(height: 14),
              AerobicDecouplingChart(activity: act, locale: AppLocale.it),
              const SizedBox(height: 14),
              SplitsHeatmapTable(activity: act, controller: controller),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/29-sprint7-italian-phase-filter-ui.png',
        size: const Size(1540, 1480),
      );
      await controller.setLocale(AppLocale.en);
    });

    testWidgets('30: Sprint 7 Mobile Phase Filter & Edit Laps Sheet (390px)', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      controller.toggleLapInclusion(2, forceInclude: false);

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left 390x844 frame: Mobile Phase Filter Editor + Tier 4 Skipped Rows
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    decoration: BoxDecoration(
                      color: LabTheme.background,
                      border: Border.all(color: LabTheme.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ActivityLapSummaryBar(controller: controller),
                          const SizedBox(height: 10),
                          SplitsHeatmapTable(
                            activity: controller.analyzedActivity!,
                            controller: controller,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Right 390x844 frame: Responsive Lap, Phase & Map Editor Modal
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      border: Border.all(color: LabTheme.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: LapPhaseMapEditorModal(controller: controller),
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/30-sprint7-mobile-phase-filter-and-edit-laps.png',
        size: const Size(816, 868),
      );
    });

    testWidgets('31: Sprint 8 Desktop Lap Inspector — Hilly Long Run Grade Coloring & Dual Overlay Scrub', (tester) async {
      final splits = controller.analyzedActivity!.includedLapSummaries;
      var hillySplit = splits.first;
      double bestElevDelta = -1.0;
      for (final sp in splits) {
        final delta = sp.elevationGainM + sp.elevationLossM;
        if (delta > bestElevDelta) {
          bestElevDelta = delta;
          hillySplit = sp;
        }
      }
      final hillyLapIdx = hillySplit.originalLapIndex ?? hillySplit.splitIndex;

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath:
            'docs/04-reviews/screenshots/31-sprint8-desktop-lap-inspector-hilly-grade.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          controller.setExpandedTier(DashboardTier.tier4);
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(
              ValueKey('tier4_lap_row_frozen_$hillyLapIdx'),
              skipOffstage: false,
            ),
          );
          await tester.pumpAndSettle();

          controller.openLapInspector(hillyLapIdx);
          controller.setMapTileStyle(MapTileStyle.darkMatter);
          controller.setMapColorMode(MapRouteColorMode.grade);
          controller.toggleLapOverlay(LapOverlayMetric.heartRate);
          await tester.pumpAndSettle();

          final chartFinder =
              find.byKey(const ValueKey('lap_inspector_elevation_chart'));
          final paintFinder = find.descendant(
            of: chartFinder,
            matching: find.byType(CustomPaint),
          ).last;
          final rect = tester.getRect(paintFinder);
          await tester.tapAt(
            Offset(rect.left + rect.width * 0.44, rect.center.dy),
          );
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('32: Sprint 8 Desktop Track 4x1600m Pace Coloring, 3-Layer Hierarchy & 12m Floor', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath:
            'docs/04-reviews/screenshots/32-sprint8-desktop-track-4x1600m-pace-layers.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          controller.setExpandedTier(DashboardTier.tier4);
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(
              const ValueKey('tier4_lap_row_frozen_2'),
              skipOffstage: false,
            ),
          );
          await tester.pumpAndSettle();

          controller.openLapInspector(2);
          controller.setMapTileStyle(MapTileStyle.darkMatter);
          controller.setMapColorMode(MapRouteColorMode.pace);
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('33: Sprint 8 Map Styles Comparison — OpenTopoMap (Fit Full Run) & OpenStreetMap (Fit Lap)', (tester) async {
      final bytes = File('test/fixtures/24915433799.zip').readAsBytesSync();

      final topoCtrl = AppController(storage: InMemoryStorageAdapter());
      await topoCtrl.profileRepo.initialize();
      topoCtrl.ingestAndAnalyzeBytes(
        bytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      topoCtrl.openLapInspector(10);
      topoCtrl.setMapTileStyle(MapTileStyle.topo);
      topoCtrl.setMapColorMode(MapRouteColorMode.highlight);

      final osmCtrl = AppController(storage: InMemoryStorageAdapter());
      await osmCtrl.profileRepo.initialize();
      osmCtrl.ingestAndAnalyzeBytes(
        bytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      osmCtrl.openLapInspector(10);
      osmCtrl.setMapTileStyle(MapTileStyle.osm);
      osmCtrl.setMapColorMode(MapRouteColorMode.highlight);

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  key: const ValueKey('golden33_topo_panel'),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: LabTheme.primaryCyan.withOpacity(0.45),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: LapInspectorContent(
                    controller: topoCtrl,
                    data: topoCtrl.inspectedLapData!,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Container(
                  key: const ValueKey('golden33_osm_panel'),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: LabTheme.primaryCyan.withOpacity(0.45),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: LapInspectorContent(
                    controller: osmCtrl,
                    data: osmCtrl.inspectedLapData!,
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/33-sprint8-map-styles-topo-and-osm.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          final fitRunFinder = find.descendant(
            of: find.byKey(const ValueKey('golden33_topo_panel')),
            matching: find.byKey(const ValueKey('lap_inspector_fit_run_btn')),
          );
          await tester.tap(fitRunFinder);
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('34: Sprint 8 Italian Localization, FIFO k_leg Overlays & Live Scrub Readout', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      await controller.setLocale(AppLocale.it);

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath:
            'docs/04-reviews/screenshots/34-sprint8-italian-inspector-overlays-and-scrub.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          controller.setExpandedTier(DashboardTier.tier4);
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(
              const ValueKey('tier4_lap_row_frozen_4'),
              skipOffstage: false,
            ),
          );
          await tester.pumpAndSettle();

          controller.openLapInspector(4);
          controller.setMapTileStyle(MapTileStyle.darkMatter);
          controller.setMapColorMode(MapRouteColorMode.highlight);
          controller.toggleLapOverlay(LapOverlayMetric.kLeg);
          await tester.pumpAndSettle();

          final chartFinder =
              find.byKey(const ValueKey('lap_inspector_elevation_chart'));
          final paintFinder = find.descendant(
            of: chartFinder,
            matching: find.byType(CustomPaint),
          ).last;
          final rect = tester.getRect(paintFinder);
          await tester.tapAt(
            Offset(rect.left + rect.width * 0.56, rect.center.dy),
          );
          await tester.pumpAndSettle();
        },
      );
      await controller.setLocale(AppLocale.en);
    });

    testWidgets('35: Sprint 8 Mobile Portrait (390x844) Tier 4 Frozen Cue & Inspector Bottom Sheet', (tester) async {
      final bytes = File('test/fixtures/24915433799.zip').readAsBytesSync();

      final tableCtrl = AppController(storage: InMemoryStorageAdapter());
      await tableCtrl.profileRepo.initialize();
      tableCtrl.ingestAndAnalyzeBytes(
        bytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );

      final sheetCtrl = AppController(storage: InMemoryStorageAdapter());
      await sheetCtrl.profileRepo.initialize();
      sheetCtrl.ingestAndAnalyzeBytes(
        bytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      sheetCtrl.openLapInspector(14);
      sheetCtrl.setMapColorMode(MapRouteColorMode.grade);
      sheetCtrl.toggleLapOverlay(LapOverlayMetric.heartRate);

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left 390x844 frame: Tier 4 frozen SPLIT map cues
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    decoration: BoxDecoration(
                      color: LabTheme.background,
                      border: Border.all(color: LabTheme.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(10),
                      child: SplitsHeatmapTable(
                        activity: tableCtrl.analyzedActivity!,
                        controller: tableCtrl,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Right 390x844 frame: Draggable Bottom Sheet open on 390x844
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    key: const ValueKey('golden35_sheet_frame'),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: LabTheme.primaryCyan.withOpacity(0.5),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: DashboardScreen(controller: sheetCtrl),
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/35-sprint8-mobile-portrait-inspector-sheet.png',
        size: const Size(816, 868),
        beforeCapture: () async {
          final sheetFrame = find.byKey(const ValueKey('golden35_sheet_frame'));
          final chartFinder = find.descendant(
            of: sheetFrame,
            matching: find.byKey(const ValueKey('lap_inspector_elevation_chart')),
          );
          await tester.ensureVisible(chartFinder);
          await tester.pumpAndSettle();
          final paintFinder = find.descendant(
            of: chartFinder,
            matching: find.byType(CustomPaint),
          ).last;
          final rect = tester.getRect(paintFinder);
          await tester.tapAt(
            Offset(rect.left + rect.width * 0.48, rect.center.dy),
          );
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('36: Sprint 8 Indoor / No-GPS Fallback with Interactive Elevation & Overlays', (tester) async {
      final indoorRaw = _buildGoldenIndoorTreadmillActivity();
      final indoorCtrl = AppController(
        storage: InMemoryStorageAdapter(),
        activityIngestor: _FakeIndoorIngestor(indoorRaw),
      );
      await indoorCtrl.profileRepo.initialize();
      indoorCtrl.ingestAndAnalyzeBytes(
        Uint8List(4),
        'treadmill_steady_5k.fit',
      );
      indoorCtrl.openLapInspector(1);
      indoorCtrl.toggleLapOverlay(LapOverlayMetric.heartRate);

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: indoorCtrl),
        outputPath:
            'docs/04-reviews/screenshots/36-sprint8-indoor-no-gps-fallback.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          final chartFinder =
              find.byKey(const ValueKey('lap_inspector_elevation_chart'));
          final paintFinder = find.descendant(
            of: chartFinder,
            matching: find.byType(CustomPaint),
          ).last;
          final rect = tester.getRect(paintFinder);
          await tester.tapAt(
            Offset(rect.left + rect.width * 0.50, rect.center.dy),
          );
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('37: Sprint 9 Fenix 8 Auto-Detection & Hardware Details Popover (Desktop)', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath:
            'docs/04-reviews/screenshots/37-sprint9-fenix8-autodetect-and-hardware-popover.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          await tester.tap(
            find.byKey(const ValueKey('activity_banner_hardware_cluster')),
          );
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('38: Sprint 9 Stripped-Device Placement Unknown Warning Banner Fallback', (tester) async {
      final bytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      final raw = const ActivityIngestor().ingestBytes(
        bytes,
        fileName: '24915433799.zip',
      );
      final stripped = RawFitActivity(
        fileName: 'stripped_device_info_rd_run.fit',
        fileSizeBytes: raw.fileSizeBytes,
        parsedAt: raw.parsedAt,
        sourceFormat: raw.sourceFormat,
        session: raw.session,
        laps: raw.laps,
        records: raw.records,
        devices: const [],
        pairedSensors: const [],
        developerDataIds: const [],
      );
      final strippedCtrl = AppController(
        storage: InMemoryStorageAdapter(),
        activityIngestor: _FakeIndoorIngestor(stripped),
      );
      await strippedCtrl.profileRepo.initialize();
      strippedCtrl.ingestAndAnalyzeBytes(
        Uint8List(4),
        'stripped_device_info_rd_run.fit',
      );

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: strippedCtrl),
        outputPath:
            'docs/04-reviews/screenshots/38-sprint9-unknown-placement-warning-fallback.png',
        size: const Size(1440, 900),
      );
    });

    testWidgets('39: Sprint 9 TCX Degraded Telemetry Tier 1 Health, KPIs & Scoped Coach', (tester) async {
      final tcxBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
      final tcxCtrl = AppController(storage: InMemoryStorageAdapter());
      await tcxCtrl.profileRepo.initialize();
      tcxCtrl.ingestAndAnalyzeBytes(
        tcxBytes,
        '25136401457.zip',
        sampleFixture: SampleFixtureId.tcxTrackRun25136401457,
      );

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: tcxCtrl),
        outputPath:
            'docs/04-reviews/screenshots/39-sprint9-tcx-degraded-tier1-and-coach.png',
        size: const Size(1440, 900),
      );
    });

    testWidgets('40: Sprint 9 TCX Active Charts, Telemetry Unavailable Cards, Table & GPS Inspector', (tester) async {
      final tcxBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
      final tcxCtrl = AppController(storage: InMemoryStorageAdapter());
      await tcxCtrl.profileRepo.initialize();
      tcxCtrl.ingestAndAnalyzeBytes(
        tcxBytes,
        '25136401457.zip',
        sampleFixture: SampleFixtureId.tcxTrackRun25136401457,
      );
      tcxCtrl.setExpandedTier(DashboardTier.tier3);
      tcxCtrl.openLapInspector(1);
      tcxCtrl.setMapColorMode(MapRouteColorMode.pace);
      tcxCtrl.toggleLapOverlay(LapOverlayMetric.cadence);

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: tcxCtrl),
        outputPath:
            'docs/04-reviews/screenshots/40-sprint9-tcx-charts-table-and-gps-inspector.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          await tester.ensureVisible(
            find.byKey(const ValueKey('telemetry_unavailable_card_chart2_stiffness')),
          );
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('41: Sprint 9 Italian Hardware Profile Modal, 3-Sample Empty State & TCX Degraded View', (tester) async {
      final tcxBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
      final itTcxCtrl = AppController(storage: InMemoryStorageAdapter());
      await itTcxCtrl.initialize(systemLanguageCode: 'it');
      itTcxCtrl.ingestAndAnalyzeBytes(
        tcxBytes,
        '25136401457.zip',
        sampleFixture: SampleFixtureId.tcxTrackRun25136401457,
      );
      final itAct = itTcxCtrl.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left half: Athlete-only Italian ProfileManagerModal (zero tier dropdown, no Import FIT)
              Expanded(
                flex: 11,
                child: ProfileManagerModal(controller: itTcxCtrl),
              ),
              const SizedBox(width: 14),
              // Right half: Top = Italian TCX Banner & Partial 2/4 Health + Bottom = 3-Sample Empty State hint
              Expanded(
                flex: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ActivityBanner(activity: itAct, locale: AppLocale.it),
                    const SizedBox(height: 10),
                    HealthScorePanel(
                      scores: itAct.healthScores,
                      locale: AppLocale.it,
                      profile: itAct.profile,
                      hardware: itAct.detectedHardware,
                      runType: itAct.sessionRunType,
                      isHillyCourse: itAct.isHillyCourse,
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: LabTheme.cardSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: LabTheme.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.of(AppLocale.it).emptyStateUploadCta,
                            style: const TextStyle(
                              color: LabTheme.primaryCyan,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Chip(label: Text(AppStrings.of(AppLocale.it).sampleLongRunTitle, style: const TextStyle(fontSize: 10.5))),
                              Chip(label: Text(AppStrings.of(AppLocale.it).sampleThresholdTitle, style: const TextStyle(fontSize: 10.5))),
                              Chip(label: Text(AppStrings.of(AppLocale.it).sampleTcxTrackTitle, style: const TextStyle(fontSize: 10.5))),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/41-sprint9-italian-hardware-profile-and-tcx.png',
        size: const Size(1440, 900),
      );
    });

    testWidgets('42: Sprint 9 Mobile Portrait (390x844) Wrapped Hardware Banner, Warning, Sheet & TCX', (tester) async {
      final tcxBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
      final tcxCtrl = AppController(storage: InMemoryStorageAdapter());
      await tcxCtrl.profileRepo.initialize();
      tcxCtrl.ingestAndAnalyzeBytes(
        tcxBytes,
        '25136401457.zip',
        sampleFixture: SampleFixtureId.tcxTrackRun25136401457,
      );

      final fenixBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      final fenixCtrl = AppController(storage: InMemoryStorageAdapter());
      await fenixCtrl.profileRepo.initialize();
      fenixCtrl.ingestAndAnalyzeBytes(
        fenixBytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      final rawLong = const ActivityIngestor().ingestBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        fileName: '24915433799.zip',
      );
      final stripped = RawFitActivity(
        fileName: 'stripped_mobile_run.fit',
        fileSizeBytes: rawLong.fileSizeBytes,
        parsedAt: rawLong.parsedAt,
        sourceFormat: rawLong.sourceFormat,
        session: rawLong.session,
        laps: rawLong.laps,
        records: rawLong.records,
        devices: const [],
      );
      final strippedCtrl = AppController(
        storage: InMemoryStorageAdapter(),
        activityIngestor: _FakeIndoorIngestor(stripped),
      );
      await strippedCtrl.profileRepo.initialize();
      strippedCtrl.ingestAndAnalyzeBytes(Uint8List(4), 'stripped_mobile_run.fit');

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left 390x844 frame: Stripped amber Placement Warning + wrapped TCX Banner & Degraded Tier 1
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    decoration: BoxDecoration(
                      color: LabTheme.background,
                      border: Border.all(color: LabTheme.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ActivityBanner(
                            activity: strippedCtrl.analyzedActivity!,
                            locale: AppLocale.en,
                          ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: PlacementWarningBanner(
                              hardware: strippedCtrl.analyzedActivity!.detectedHardware,
                              locale: AppLocale.en,
                              onOpenDetails: () {},
                              onDismiss: () {},
                            ),
                          ),
                          ActivityBanner(
                            activity: tcxCtrl.analyzedActivity!,
                            locale: AppLocale.en,
                          ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: HealthScorePanel(
                              scores: tcxCtrl.analyzedActivity!.healthScores,
                              locale: AppLocale.en,
                              profile: tcxCtrl.analyzedActivity!.profile,
                              hardware: tcxCtrl.analyzedActivity!.detectedHardware,
                              runType: tcxCtrl.analyzedActivity!.sessionRunType,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Right 390x844 frame: Fenix 8 Mobile Dashboard + Hardware Details Bottom Sheet open
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    key: const ValueKey('golden42_sheet_frame'),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: LabTheme.primaryCyan.withOpacity(0.5),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Builder(
                      builder: (frameCtx) => Navigator(
                        onGenerateRoute: (_) => MaterialPageRoute<void>(
                          builder: (_) => DashboardScreen(controller: fenixCtrl),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/42-sprint9-mobile-portrait-hardware-and-tcx.png',
        size: const Size(816, 868),
        beforeCapture: () async {
          final sheetFrame = find.byKey(const ValueKey('golden42_sheet_frame'));
          final clusterFinder = find.descendant(
            of: sheetFrame,
            matching: find.byKey(const ValueKey('activity_banner_hardware_cluster')),
          );
          final ctx = tester.element(clusterFinder);
          // ignore: unawaited_futures
          showHardwareDetailsDialogOrSheet(
            ctx,
            hardware: fenixCtrl.analyzedActivity!.detectedHardware,
            locale: AppLocale.en,
          );
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('43: Sprint 10 Compact Dashboard Summary Bar & Tier 1 Prominence (Desktop 1440x900)', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath:
            'docs/04-reviews/screenshots/43-sprint10-compact-dashboard-summary-bar.png',
        size: const Size(1440, 900),
      );
    });

    testWidgets('44: Sprint 10 Desktop Modal — Full-Width GPS Map, Timeline & Unified Lap Bottom Sheet', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath:
            'docs/04-reviews/screenshots/44-sprint10-desktop-modal-map-timeline-and-numeric.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
          await tester.pumpAndSettle();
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
          await tester.tap(find.byKey(const ValueKey('lap_edit_dist_plus_50')));
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('45: Sprint 10 Pin-Drag Adjacent Duration+Distance Tooltip & Local Boundary Shift (24915433799.zip)', (tester) async {
      TestGesture? activeDrag;
      addTearDown(() async {
        if (activeDrag != null) {
          await activeDrag!.up();
          activeDrag = null;
        }
      });

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath:
            'docs/04-reviews/screenshots/45-sprint10-pin-drag-tooltip-and-local-shift.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
          await tester.pumpAndSettle();

          final topLaneRect =
              tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
          final rawTotal = controller.preparedActivity!.rawTotalDistanceM;
          final pin1Dist = controller.editableLaps[1].endDistanceM;
          const inset = 14.0;
          final innerW = topLaneRect.width - (2.0 * inset);
          final pinPt = Offset(
            topLaneRect.left + inset + ((pin1Dist / rawTotal) * innerW),
            topLaneRect.center.dy,
          );
          activeDrag = await tester.startGesture(pinPt);
          await tester.pump();
          await activeDrag!.moveBy(const Offset(22.0, 0.0));
          await tester.pump();
          await activeDrag!.moveBy(const Offset(-12.0, 0.0));
          await tester.pump();
          expect(
            find.byKey(const ValueKey('lap_pin_drag_tooltip')),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('46: Sprint 10 Indoor / No-GPS Modal Fallback with Operational Timeline & Bottom Sheet', (tester) async {
      final indoorRaw = _buildGoldenIndoorTreadmillActivity();
      final indoorCtrl = AppController(
        storage: InMemoryStorageAdapter(),
        activityIngestor: _FakeIndoorIngestor(indoorRaw),
      );
      await indoorCtrl.profileRepo.initialize();
      indoorCtrl.ingestAndAnalyzeBytes(
        Uint8List(4),
        'treadmill_steady_5k.fit',
      );
      indoorCtrl.splitLapAt(520.0);

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: indoorCtrl),
        outputPath:
            'docs/04-reviews/screenshots/46-sprint10-indoor-no-gps-modal-fallback.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
          await tester.pumpAndSettle();
          final topLaneRect =
              tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
          final rawTotal = indoorCtrl.preparedActivity!.rawTotalDistanceM;
          final lap1MidM =
              (indoorCtrl.editableLaps[0].startDistanceM +
                  indoorCtrl.editableLaps[0].endDistanceM) /
                  2.0;
          await tester.tapAt(
            Offset(
              topLaneRect.left + 14.0 + ((lap1MidM / rawTotal) * (topLaneRect.width - 28.0)),
              topLaneRect.center.dy,
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('lap_edit_dur_plus_5')));
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('47: Sprint 10 Italian Localization — Full-Width Modal & Unified Lap Bottom Sheet', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      controller.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      await controller.setLocale(AppLocale.it);

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath:
            'docs/04-reviews/screenshots/47-sprint10-italian-modal-and-summary-bar.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
          await tester.pumpAndSettle();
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
          await tester.tap(find.byKey(const ValueKey('lap_edit_dur_plus_5')));
          await tester.pumpAndSettle();
        },
      );
      await controller.setLocale(AppLocale.en);
    });

    testWidgets('48: Sprint 10 Mobile Portrait (390x844) Compact Summary Bar & Full-Screen Modal', (tester) async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      final summaryCtrl = AppController(storage: InMemoryStorageAdapter());
      await summaryCtrl.profileRepo.initialize();
      summaryCtrl.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      final modalCtrl = AppController(storage: InMemoryStorageAdapter());
      await modalCtrl.profileRepo.initialize();
      modalCtrl.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left 390x844 frame: Compact Summary Bar + Tier 1 immediately visible
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: LabTheme.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: DashboardScreen(controller: summaryCtrl),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Right 390x844 frame: Full-screen responsive Lap, Phase & Map Editor modal
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    key: const ValueKey('golden48_modal_frame'),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: LabTheme.primaryCyan.withOpacity(0.5),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Navigator(
                      onGenerateRoute: (_) => MaterialPageRoute<void>(
                        builder: (_) => DashboardScreen(controller: modalCtrl),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/48-sprint10-mobile-portrait-summary-and-modal.png',
        size: const Size(816, 868),
        beforeCapture: () async {
          final frame = find.byKey(const ValueKey('golden48_modal_frame'));
          final ctaFinder = find.descendant(
            of: frame,
            matching: find.byKey(const ValueKey('open_lap_editor_modal_btn')),
          );
          await tester.tap(ctaFinder);
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('49: Sprint 11 Elevation-First LapEditorTrack, Toggles & Live Altitude/Grade Strip (1440x900)', (tester) async {
      TestGesture? mouseHover;
      addTearDown(() async {
        if (mouseHover != null) {
          await mouseHover!.removePointer();
          mouseHover = null;
        }
      });

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath:
            'docs/04-reviews/screenshots/49-sprint11-lap-editor-elevation-first-and-toggles.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
          await tester.pumpAndSettle();

          final midBand = find.byKey(const ValueKey('lap_editor_middle_band'));
          final midRect = tester.getRect(midBand);
          mouseHover = await tester.createGesture(kind: PointerDeviceKind.mouse);
          await mouseHover!.addPointer(location: midRect.center);
          await mouseHover!.moveTo(
            Offset(midRect.left + midRect.width * 0.42, midRect.center.dy),
          );
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('50: Sprint 11 Sticky 18-Column Tier 4 Header Scrolled on 24915433799.zip (1440x900)', (tester) async {
      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: controller),
        outputPath:
            'docs/04-reviews/screenshots/50-sprint11-tier4-sticky-header-scrolled.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          controller.setExpandedTier(DashboardTier.tier4);
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(
              const ValueKey('tier4_lap_row_frozen_24'),
              skipOffstage: false,
            ),
          );
          await tester.pumpAndSettle();
          final bodyScroll = tester.state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const ValueKey('tier4_metrics_scroll_view')),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          bodyScroll.position.jumpTo(160.0);
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('51: Sprint 11 Unified Zoomed Tier 2 Chart 1 & Tier 3 Charts 2 & 5 (1440x900)', (tester) async {
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(14),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SynchronizedExplorerChart(
                  activity: act,
                  controller: controller,
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: StiffnessScatterChart(
                        activity: act,
                        locale: AppLocale.en,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AerobicDecouplingChart(
                        activity: act,
                        locale: AppLocale.en,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/51-sprint11-tier2-and-tier3-zoomed-charts.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          for (final prefix in ['chart1', 'chart2', 'chart5']) {
            final plusBtn = find.byKey(ValueKey('${prefix}_zoom_in_btn'));
            for (int k = 0; k < 4; k++) {
              await tester.tap(plusBtn);
              await tester.pump();
            }
          }
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('52: Sprint 11 Lap Inspector Separated Pace & GAP Unified Axis + Dual Pairing (1440x900)', (tester) async {
      int hillyLapIdx = 1;
      double maxGain = -1.0;
      for (final s in controller.analyzedActivity!.includedLapSummaries) {
        if (s.isGarminLap && s.elevationGainM > maxGain) {
          maxGain = s.elevationGainM;
          hillyLapIdx = s.originalLapIndex ?? s.splitIndex;
        }
      }

      final unifiedCtrl = AppController(storage: InMemoryStorageAdapter());
      await unifiedCtrl.profileRepo.initialize();
      unifiedCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      unifiedCtrl.openLapInspector(hillyLapIdx);

      final dualCtrl = AppController(storage: InMemoryStorageAdapter());
      await dualCtrl.profileRepo.initialize();
      dualCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      dualCtrl.openLapInspector(hillyLapIdx);
      dualCtrl.toggleLapOverlay(LapOverlayMetric.heartRate);

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  key: const ValueKey('golden52_left_panel'),
                  decoration: BoxDecoration(
                    color: LabTheme.cardSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: LabTheme.border),
                  ),
                  child: LapInspectorContent(
                    controller: unifiedCtrl,
                    data: unifiedCtrl.inspectedLapData!,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Container(
                  key: const ValueKey('golden52_right_panel'),
                  decoration: BoxDecoration(
                    color: LabTheme.cardSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: LabTheme.border),
                  ),
                  child: LapInspectorContent(
                    controller: dualCtrl,
                    data: dualCtrl.inspectedLapData!,
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/52-sprint11-lap-inspector-separated-pace-gap.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          for (final panelKey in ['golden52_left_panel', 'golden52_right_panel']) {
            final chartFinder = find.descendant(
              of: find.byKey(ValueKey(panelKey)),
              matching: find.byKey(const ValueKey('lap_inspector_elevation_chart')),
            );
            await tester.ensureVisible(chartFinder);
          }
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('53: Sprint 11 Italian Localization Across Toggles, Zoom Controls & Separated Pace/GAP (1440x900)', (tester) async {
      final itCtrl = AppController(storage: InMemoryStorageAdapter());
      await itCtrl.profileRepo.initialize();
      itCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      await itCtrl.setLocale(AppLocale.it);
      itCtrl.openLapInspector(1);

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 6,
                child: LapPhaseMapEditorModal(controller: itCtrl),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Container(
                        key: const ValueKey('golden53_inspector_panel'),
                        decoration: BoxDecoration(
                          color: LabTheme.cardSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: LabTheme.border),
                        ),
                        child: LapInspectorContent(
                          controller: itCtrl,
                          data: itCtrl.inspectedLapData!,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AerobicDecouplingChart(
                      activity: itCtrl.analyzedActivity!,
                      locale: AppLocale.it,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/53-sprint11-italian-sprint11-controls.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          final chartFinder = find.descendant(
            of: find.byKey(const ValueKey('golden53_inspector_panel')),
            matching: find.byKey(const ValueKey('lap_inspector_elevation_chart')),
          );
          await tester.ensureVisible(chartFinder);
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('54: Sprint 11 Mobile Portrait (390x844) Zoom Controls, Sticky Tier 4, Elevation-First Modal & Pace/GAP Inspector', (tester) async {
      final stickyCtrl = AppController(storage: InMemoryStorageAdapter());
      await stickyCtrl.profileRepo.initialize();
      stickyCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      stickyCtrl.setExpandedTier(DashboardTier.tier4);

      final modalCtrl = AppController(storage: InMemoryStorageAdapter());
      await modalCtrl.profileRepo.initialize();
      modalCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );

      final inspCtrl = AppController(storage: InMemoryStorageAdapter());
      await inspCtrl.profileRepo.initialize();
      inspCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      inspCtrl.openLapInspector(1);

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Frame 1: 390x844 Mobile Dashboard scrolled to Sticky Tier 4 Header
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    key: const ValueKey('golden54_sticky_frame'),
                    decoration: BoxDecoration(
                      border: Border.all(color: LabTheme.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: DashboardScreen(controller: stickyCtrl),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Frame 2: 390x844 Mobile Elevation-First LapEditorTrack Modal
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    key: const ValueKey('golden54_modal_frame'),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: LabTheme.primaryCyan.withOpacity(0.5),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Navigator(
                      onGenerateRoute: (_) => MaterialPageRoute<void>(
                        builder: (_) => DashboardScreen(controller: modalCtrl),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Frame 3: 390x844 Mobile Lap Inspector with separated Pace/GAP chips
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: LabTheme.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: DashboardScreen(controller: inspCtrl),
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/54-sprint11-mobile-portrait-zoom-and-sticky.png',
        size: const Size(1218, 868),
        beforeCapture: () async {
          final stickyFrame = find.byKey(const ValueKey('golden54_sticky_frame'));
          final row20 = find.descendant(
            of: stickyFrame,
            matching: find.byKey(
              const ValueKey('tier4_lap_row_frozen_20'),
              skipOffstage: false,
            ),
            skipOffstage: false,
          );
          await tester.ensureVisible(row20);
          await tester.pumpAndSettle();

          final modalFrame = find.byKey(const ValueKey('golden54_modal_frame'));
          final ctaFinder = find.descendant(
            of: modalFrame,
            matching: find.byKey(const ValueKey('open_lap_editor_modal_btn')),
          );
          await tester.tap(ctaFinder);
          await tester.pumpAndSettle();
          final zoomInFinder = find.descendant(
            of: modalFrame,
            matching: find.byKey(const ValueKey('lap_timeline_zoom_in_btn')),
          );
          await tester.ensureVisible(zoomInFinder);
          await tester.tap(zoomInFinder);
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('55: Sprint 12 Chart 1 Default [Pace, GAP] Unified Inverted Axis & 14 Pure Chips (1440x900)', (tester) async {
      final act = controller.analyzedActivity!;
      // Pick a mid-to-late hilly active sample (L21 climb) clear of Y-axis ticks
      int hillySampleIdx = (act.activeSamples.length * 0.68).round();
      for (int i = (act.activeSamples.length * 0.60).round();
          i < act.activeSamples.length;
          i++) {
        if (act.activeSamples[i].gradePercent >= 3.0) {
          hillySampleIdx = i;
          break;
        }
      }

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(20),
          child: Center(
            child: SynchronizedExplorerChart(
              activity: act,
              controller: controller,
            ),
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/55-sprint12-chart1-default-pace-gap-unified-axis.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          controller.setHoveredIndex(hillySampleIdx);
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('56: Sprint 12 Chart 1 Cross-Domain Dual Axes (GAP+HR Zoomed w/ Discontinuities & Grade+L/R Guardrails) (1440x900)', (tester) async {
      final longAct = controller.analyzedActivity!;

      final threshCtrl = AppController(storage: InMemoryStorageAdapter());
      await threshCtrl.profileRepo.initialize();
      threshCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25271317917.zip').readAsBytesSync(),
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      final threshAct = threshCtrl.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  key: const ValueKey('golden56_left_chart'),
                  child: SynchronizedExplorerChart(
                    activity: threshAct,
                    controller: threshCtrl,
                    initialTracks: const [
                      ExplorerMetric.gap,
                      ExplorerMetric.heartRate,
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Container(
                  key: const ValueKey('golden56_right_chart'),
                  child: SynchronizedExplorerChart(
                    activity: longAct,
                    controller: controller,
                    initialTracks: const [
                      ExplorerMetric.grade,
                      ExplorerMetric.gctBalance,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/56-sprint12-chart1-cross-domain-dual-axis-and-guards.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          final leftZoomBtn = find.descendant(
            of: find.byKey(const ValueKey('golden56_left_chart')),
            matching: find.byKey(const ValueKey('chart1_zoom_in_btn')),
          );
          await tester.tap(leftZoomBtn);
          await tester.pump();
          threshCtrl.setHoveredIndex(
            (threshAct.activeSamples.length * 0.55).round(),
          );
          controller.setHoveredIndex(
            (longAct.activeSamples.length * 0.65).round(),
          );
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('57: Sprint 12 Chart 1 Italian Localization, TCX Sensor Guards & Updated Reading Guide (1440x900)', (tester) async {
      final tcxCtrl = AppController(storage: InMemoryStorageAdapter());
      await tcxCtrl.profileRepo.initialize();
      tcxCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25136401457.zip').readAsBytesSync(),
        '25136401457.zip',
        sampleFixture: SampleFixtureId.tcxTrackRun25136401457,
      );
      await tcxCtrl.setLocale(AppLocale.it);
      final tcxAct = tcxCtrl.analyzedActivity!;

      const guideBuilder = ChartReadingGuideBuilder();
      final guideSpec = guideBuilder.buildGuide(
        chartId: 'chart1_explorer',
        profile: tcxCtrl.activeProfile,
        runType: SessionRunType.intervalSpeed,
        locale: AppLocale.it,
        isHillyCourse: tcxAct.isHillyCourse,
      );

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 6,
                child: SingleChildScrollView(
                  child: SynchronizedExplorerChart(
                    activity: tcxAct,
                    controller: tcxCtrl,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 4,
                child: Container(
                  decoration: BoxDecoration(
                    color: LabTheme.cardSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: LabTheme.border),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: ChartReadingGuideCard(
                      spec: guideSpec,
                      locale: AppLocale.it,
                      isBottomSheet: true,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/57-sprint12-chart1-italian-and-tcx-sensor-guards.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          tcxCtrl.setHoveredIndex((tcxAct.activeSamples.length * 0.45).round());
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('58: Sprint 12 Chart 1 Mobile Portrait (390x844) Free 14-Chip Wrapping & Dual Y-Axes', (tester) async {
      final act = controller.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: Container(
            color: LabTheme.background,
            padding: const EdgeInsets.all(10),
            child: SingleChildScrollView(
              child: SynchronizedExplorerChart(
                activity: act,
                controller: controller,
                initialTracks: const [
                  ExplorerMetric.gap,
                  ExplorerMetric.heartRate,
                ],
              ),
            ),
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/58-sprint12-chart1-mobile-portrait-free-tracks.png',
        size: const Size(390, 844),
        beforeCapture: () async {
          controller.setHoveredIndex((act.activeSamples.length * 0.50).round());
          await tester.pumpAndSettle();
        },
      );
    });

    // =========================================================================
    // Sprint 13 (v1.12) Visual Golden Suite — Screenshots 59–63
    // =========================================================================

    testWidgets('59: Sprint 13 Per-Lap Auto-Activated Header, Summary Mix Pill & Hybrid Tier 1 (1440x900)', (tester) async {
      final threshCtrl = AppController(storage: InMemoryStorageAdapter());
      await threshCtrl.initialize();
      threshCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25271317917.zip').readAsBytesSync(),
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      threshCtrl.selectAllLaps();

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: threshCtrl),
        outputPath:
            'docs/04-reviews/screenshots/59-sprint13-per-lap-auto-activated-header-and-tier1.png',
        size: const Size(1440, 900),
      );
    });

    testWidgets('60: Sprint 13 Lap Editor Per-Lap Dropdown, Prev/Next Stepper & Ribbon Badges (1440x900)', (tester) async {
      final threshCtrl = AppController(storage: InMemoryStorageAdapter());
      await threshCtrl.initialize();
      threshCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25271317917.zip').readAsBytesSync(),
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      threshCtrl.selectAllLaps();
      // Pre-set an Amber manual override on L4 so ribbon & Reset Lap Types button display clearly
      final tweakedLaps = const LapEditorService().setLapRunType(
        threshCtrl.analyzedActivity!.editableLaps,
        4,
        SessionRunType.tempoThreshold,
      );
      threshCtrl.applyLapEditorDraft(
        editableLaps: tweakedLaps,
        lapSource: threshCtrl.analyzedActivity!.lapSource,
        filterState: threshCtrl.analyzedActivity!.filterState,
        activatePerLapMode: true,
      );

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: threshCtrl),
        outputPath:
            'docs/04-reviews/screenshots/60-sprint13-lap-editor-per-lap-dropdown-stepper-and-ribbon.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
          await tester.pumpAndSettle();

          final laps = threshCtrl.analyzedActivity!.editableLaps;
          final totalM = threshCtrl.analyzedActivity!.rawTotalDistanceM;
          final lap3Mid = (laps[2].startDistanceM + laps[2].endDistanceM) / 2.0;
          final topLaneRect =
              tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
          final clamped = (lap3Mid / totalM).clamp(0.0, 1.0);
          await tester.tapAt(Offset(
            topLaneRect.left + 14.0 + (clamped * (topLaneRect.width - 28.0)),
            topLaneRect.center.dy,
          ));
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('61: Sprint 13 Tier 4 TYPE Col, Lap Inspector Target Badge & Chart 1 Per-Lap Scrub (1440x900)', (tester) async {
      final threshCtrl = AppController(storage: InMemoryStorageAdapter());
      await threshCtrl.initialize();
      threshCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25271317917.zip').readAsBytesSync(),
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      threshCtrl.selectAllLaps();
      final tweakedLaps = const LapEditorService().setLapRunType(
        threshCtrl.analyzedActivity!.editableLaps,
        3,
        SessionRunType.recovery,
      );
      threshCtrl.applyLapEditorDraft(
        editableLaps: tweakedLaps,
        lapSource: threshCtrl.analyzedActivity!.lapSource,
        filterState: threshCtrl.analyzedActivity!.filterState,
        activatePerLapMode: true,
      );
      threshCtrl.openLapInspector(5);
      final act = threshCtrl.analyzedActivity!;

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 7,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SynchronizedExplorerChart(
                        activity: act,
                        controller: threshCtrl,
                      ),
                      const SizedBox(height: 12),
                      SplitsHeatmapTable(
                        activity: act,
                        controller: threshCtrl,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: LabTheme.cardSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: LabTheme.border),
                  ),
                  child: SingleChildScrollView(
                    child: LapInspectorContent(
                      controller: threshCtrl,
                      data: threshCtrl.inspectedLapData!,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/61-sprint13-tier4-type-col-tooltip-inspector-and-chart1.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          threshCtrl.setHoveredIndex((act.activeSamples.length * 0.25).round());
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('62: Sprint 13 Italian Per-Lap Localization Showcase (1440x900)', (tester) async {
      final threshCtrl = AppController(storage: InMemoryStorageAdapter());
      await threshCtrl.initialize(systemLanguageCode: 'it');
      threshCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25271317917.zip').readAsBytesSync(),
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      await threshCtrl.setLocale(AppLocale.it);
      threshCtrl.selectAllLaps();
      final act = threshCtrl.analyzedActivity!;

      final overallTip = const KpiTooltipBuilder().buildOverallHealthScore(
        profile: threshCtrl.activeProfile,
        runType: act.sessionRunType,
        locale: AppLocale.it,
        runTypeMode: act.runTypeMode,
        distinctActiveRunTypes: act.distinctActiveLapRunTypes,
      );
      final cadTip = const KpiTooltipBuilder().buildKpiSpec(
        kpiId: '2.1_cadence',
        profile: threshCtrl.activeProfile,
        runType: act.sessionRunType,
        locale: AppLocale.it,
        speedMs: act.avgSpeedMs,
        runTypeMode: act.runTypeMode,
        distinctActiveRunTypes: act.distinctActiveLapRunTypes,
      );

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TopControlBar(controller: threshCtrl),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ActivityLapSummaryBar(controller: threshCtrl),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: 7,
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    HealthScorePanel(
                                      scores: act.healthScores,
                                      profile: threshCtrl.activeProfile,
                                      runType: act.sessionRunType,
                                      locale: AppLocale.it,
                                      runTypeMode: act.runTypeMode,
                                      distinctActiveRunTypes:
                                          act.distinctActiveLapRunTypes,
                                    ),
                                    const SizedBox(height: 12),
                                    SplitsHeatmapTable(
                                      activity: act,
                                      controller: threshCtrl,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              flex: 3,
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: LabTheme.cardSurface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: LabTheme.border),
                                ),
                                child: SingleChildScrollView(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _goldenMetricTooltipSummary(overallTip),
                                      const SizedBox(height: 12),
                                      _goldenMetricTooltipSummary(cadTip),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/62-sprint13-italian-per-lap-localization.png',
        size: const Size(1440, 900),
      );
    });

    testWidgets('63: Sprint 13 Mobile Portrait (390x844) Per-Lap Responsive Dashboard', (tester) async {
      final threshCtrl = AppController(storage: InMemoryStorageAdapter());
      await threshCtrl.initialize();
      threshCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25271317917.zip').readAsBytesSync(),
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      threshCtrl.selectAllLaps();

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: threshCtrl),
        outputPath:
            'docs/04-reviews/screenshots/63-sprint13-mobile-portrait-per-lap.png',
        size: const Size(390, 844),
      );
    });

    testWidgets('64: Sprint 14 Desktop Footer LLM Export Card Below Tier 4 (1440x900)', (tester) async {
      final longCtrl = AppController(storage: InMemoryStorageAdapter());
      await longCtrl.initialize();
      longCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: longCtrl),
        outputPath:
            'docs/04-reviews/screenshots/64-sprint14-footer-llm-export-card-desktop.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          final scrollState = tester.state<ScrollableState>(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_main_scroll_view')),
              matching: find.byType(Scrollable),
            ).first,
          );
          scrollState.position.jumpTo(scrollState.position.maxScrollExtent);
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('65: Sprint 14 Preview Modal & Laps Only on 25271317917.zip (1440x900)', (tester) async {
      final threshCtrl = AppController(storage: InMemoryStorageAdapter());
      await threshCtrl.initialize();
      threshCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25271317917.zip').readAsBytesSync(),
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      threshCtrl.setLlmExportGranularity(LlmExportGranularity.lapsOnly);
      final pkg = threshCtrl.compactLlmPromptPackage!;

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: LlmPromptExportCard(controller: threshCtrl),
                ),
              ),
              Container(color: Colors.black.withOpacity(0.55)),
              Center(
                child: LlmPromptPreviewDialog(
                  controller: threshCtrl,
                  package: pkg,
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/65-sprint14-preview-modal-and-laps-only-desktop.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          final scrollState = tester.state<ScrollableState>(
            find.descendant(
              of: find.byKey(const ValueKey('llm_export_preview_dialog')),
              matching: find.byType(Scrollable),
            ).first,
          );
          scrollState.position.jumpTo(scrollState.position.maxScrollExtent);
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('66: Sprint 14 Italian TCX Footer & Preview Modal (1440x900)', (tester) async {
      final tcxCtrl = AppController(storage: InMemoryStorageAdapter());
      await tcxCtrl.initialize(systemLanguageCode: 'it');
      tcxCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25136401457.zip').readAsBytesSync(),
        '25136401457.zip',
        sampleFixture: SampleFixtureId.tcxTrackRun25136401457,
      );
      await tcxCtrl.setLocale(AppLocale.it);
      final pkg = tcxCtrl.compactLlmPromptPackage!;

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LlmPromptExportCard(controller: tcxCtrl),
              const SizedBox(height: 14),
              Expanded(
                child: LlmPromptPreviewDialog(
                  controller: tcxCtrl,
                  package: pkg,
                  clipboardFallbackMode: true,
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/66-sprint14-italian-tcx-footer-and-preview.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          final scrollState = tester.state<ScrollableState>(
            find.descendant(
              of: find.byKey(const ValueKey('llm_export_preview_dialog')),
              matching: find.byType(Scrollable),
            ).first,
          );
          scrollState.position.jumpTo(
            (scrollState.position.maxScrollExtent * 0.20).clamp(0.0, scrollState.position.maxScrollExtent),
          );
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('67: Sprint 14 Mobile Portrait (390x844) Footer LLM Export Card', (tester) async {
      final longCtrl = AppController(storage: InMemoryStorageAdapter());
      await longCtrl.initialize();
      longCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );

      await captureWidget(
        tester: tester,
        widget: DashboardScreen(controller: longCtrl),
        outputPath:
            'docs/04-reviews/screenshots/67-sprint14-mobile-portrait-llm-export-card.png',
        size: const Size(390, 844),
        beforeCapture: () async {
          final scrollState = tester.state<ScrollableState>(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_main_scroll_view')),
              matching: find.byType(Scrollable),
            ).first,
          );
          scrollState.position.jumpTo(scrollState.position.maxScrollExtent);
          await tester.pumpAndSettle();
        },
      );
    });

    // =========================================================================
    // Sprint 15 (v1.14) — Smart Lap Division, Terrain Slope Tags & Propulsion (68–72)
    // =========================================================================

    testWidgets('68: Sprint 16 (refreshed) Lap Editor TP-PLA Balanced & 5-Tier Terrain Badges (1440x900)', (tester) async {
      final longCtrl = AppController(storage: InMemoryStorageAdapter());
      await longCtrl.initialize();
      longCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LapPhaseMapEditorModal(controller: longCtrl),
              ),
              const SizedBox(height: 10),
              const Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(
                    'Universal 5-Tier Terrain Badges (Font-Safe Material Icons):',
                    style: TextStyle(
                      color: LabTheme.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TerrainSlopeBadge(
                    category: LapTerrainCategory.steepClimb,
                    locale: AppLocale.en,
                    avgGradePercent: 4.2,
                  ),
                  TerrainSlopeBadge(
                    category: LapTerrainCategory.gentleClimb,
                    locale: AppLocale.en,
                    avgGradePercent: 1.4,
                  ),
                  TerrainSlopeBadge(
                    category: LapTerrainCategory.flat,
                    locale: AppLocale.en,
                    avgGradePercent: 0.1,
                  ),
                  TerrainSlopeBadge(
                    category: LapTerrainCategory.gentleDescent,
                    locale: AppLocale.en,
                    avgGradePercent: -1.3,
                  ),
                  TerrainSlopeBadge(
                    category: LapTerrainCategory.steepDescent,
                    locale: AppLocale.en,
                    avgGradePercent: -3.9,
                  ),
                ],
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/68-sprint15-lap-editor-auto-grade-and-single-lap-desktop.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          await tester.tap(find.byKey(const ValueKey('lap_modal_auto_grade_btn')));
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('69: Sprint 15 Tier 3 Chart 8 Hip-vs-Leg & Top Drivers (1440x900)', (tester) async {
      final longCtrl = AppController(storage: InMemoryStorageAdapter());
      await longCtrl.initialize();
      longCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      final threshCtrl = AppController(storage: InMemoryStorageAdapter());
      await threshCtrl.initialize();
      threshCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25271317917.zip').readAsBytesSync(),
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(10),
          child: FittedBox(
            fit: BoxFit.contain,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 1420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HipVsLegPropulsionChart(
                    key: const ValueKey('golden_chart8_long'),
                    activity: longCtrl.analyzedActivity!,
                    locale: AppLocale.en,
                  ),
                  const SizedBox(height: 10),
                  HipVsLegPropulsionChart(
                    key: const ValueKey('golden_chart8_thresh'),
                    activity: threshCtrl.analyzedActivity!,
                    locale: AppLocale.en,
                  ),
                ],
              ),
            ),
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/69-sprint15-tier3-chart8-hip-vs-leg-and-drivers-desktop.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          final longCanvas = tester.getRect(
            find.descendant(
              of: find.byKey(const ValueKey('golden_chart8_long')),
              matching: find.byKey(const ValueKey('chart8_touch_scrub_area')),
            ),
          );
          await tester.tapAt(
            Offset(longCanvas.left + longCanvas.width * 0.25, longCanvas.center.dy),
          );
          final threshCanvas = tester.getRect(
            find.descendant(
              of: find.byKey(const ValueKey('golden_chart8_thresh')),
              matching: find.byKey(const ValueKey('chart8_touch_scrub_area')),
            ),
          );
          await tester.tapAt(
            Offset(threshCanvas.left + threshCanvas.width * 0.40, threshCanvas.center.dy),
          );
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('70: Sprint 15 Chart 1 Hip Drive % Track & Tier 4 HIP/LEG Column (1440x900)', (tester) async {
      final longCtrl = AppController(storage: InMemoryStorageAdapter());
      await longCtrl.initialize();
      longCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(14),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SynchronizedExplorerChart(
                  activity: longCtrl.analyzedActivity!,
                  controller: longCtrl,
                  initialTracks: const [
                    ExplorerMetric.hipDrivePercent,
                    ExplorerMetric.grade,
                  ],
                ),
                const SizedBox(height: 12),
                SplitsHeatmapTable(
                  activity: longCtrl.analyzedActivity!,
                  controller: longCtrl,
                ),
              ],
            ),
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/70-sprint15-chart1-hip-drive-track-and-tier4-col-desktop.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          final hScrollables = find.descendant(
            of: find.byType(SplitsHeatmapTable),
            matching: find.byType(Scrollable),
          );
          for (final elem in hScrollables.evaluate()) {
            final st = (elem as StatefulElement).state;
            if (st is ScrollableState &&
                st.position.axis == Axis.horizontal &&
                st.position.maxScrollExtent > 50) {
              st.position.jumpTo(st.position.maxScrollExtent);
            }
          }
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('71: Sprint 15 Italian TCX Guards & Flat-Course Notice (1440x1208)', (tester) async {
      final tcxCtrl = AppController(storage: InMemoryStorageAdapter());
      await tcxCtrl.initialize(systemLanguageCode: 'it');
      tcxCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25136401457.zip').readAsBytesSync(),
        '25136401457.zip',
        sampleFixture: SampleFixtureId.tcxTrackRun25136401457,
      );
      await tcxCtrl.setLocale(AppLocale.it);

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          HipVsLegPropulsionChart(
                            activity: tcxCtrl.analyzedActivity!,
                            locale: AppLocale.it,
                          ),
                          const SizedBox(height: 10),
                          Expanded(
                            child: SingleChildScrollView(
                              physics: const NeverScrollableScrollPhysics(),
                              child: SynchronizedExplorerChart(
                                activity: tcxCtrl.analyzedActivity!,
                                controller: tcxCtrl,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 5,
                      child: LapPhaseMapEditorModal(controller: tcxCtrl),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 276,
                child: ClipRect(
                  child: SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    child: SplitsHeatmapTable(
                      activity: tcxCtrl.analyzedActivity!,
                      controller: tcxCtrl,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/71-sprint15-italian-tcx-guards-and-flat-notice-desktop.png',
        size: const Size(1440, 1208),
        beforeCapture: () async {
          await tester.tap(find.byKey(const ValueKey('lap_modal_auto_grade_btn')));
          final hScrollables = find.descendant(
            of: find.byType(SplitsHeatmapTable),
            matching: find.byType(Scrollable),
          );
          for (final elem in hScrollables.evaluate()) {
            final st = (elem as StatefulElement).state;
            if (st is ScrollableState &&
                st.position.axis == Axis.horizontal &&
                st.position.maxScrollExtent > 50) {
              st.position.jumpTo(st.position.maxScrollExtent);
            }
          }
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('72: Sprint 15 Mobile Portrait (390x844) Lap Editor & Chart 8', (tester) async {
      final longCtrl = AppController(storage: InMemoryStorageAdapter());
      await longCtrl.initialize();
      longCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 360,
                  child: LapPhaseMapEditorModal(controller: longCtrl),
                ),
                const SizedBox(height: 10),
                HipVsLegPropulsionChart(
                  key: const ValueKey('golden_chart8_mobile'),
                  activity: longCtrl.analyzedActivity!,
                  locale: AppLocale.en,
                ),
              ],
            ),
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/72-sprint15-mobile-portrait-lap-editor-and-chart8.png',
        size: const Size(390, 844),
        beforeCapture: () async {
          final mobileCanvas = tester.getRect(
            find.descendant(
              of: find.byKey(const ValueKey('golden_chart8_mobile')),
              matching: find.byKey(const ValueKey('chart8_touch_scrub_area')),
            ),
          );
          await tester.tapAt(
            Offset(mobileCanvas.left + mobileCanvas.width * 0.55, mobileCanvas.center.dy),
          );
          await tester.pumpAndSettle();
        },
      );
    });

    // =========================================================================
    // Sprint 16 (v1.15) — TP-PLA Auto-Lapping, Granularity & 5-Tier Badges (73–75)
    // =========================================================================

    testWidgets('73: Sprint 16 Synthetic 18.0 km Morphology (Exact 6 Clean Macro Laps) (1440x900)', (tester) async {
      const analyzer = ActivityAnalyzer();
      final raw = _buildGoldenScreenshotMorphologyFit();
      final prep = analyzer.prepare(raw);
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

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(18),
          child: LapPhaseMapEditorModal(
            controller: ctrl,
            externalDraft: draft,
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/73-sprint16-synthetic-screenshot-morphology-6-laps-desktop.png',
        size: const Size(1440, 900),
        beforeCapture: () async {
          await tester.tap(find.byKey(const ValueKey('lap_modal_auto_grade_btn')));
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('74: Sprint 16 Italian 5-Tier Terrain Badges Across All 4 Surfaces & Granularity (1440x900)', (tester) async {
      const analyzer = ActivityAnalyzer();
      final raw = _buildGolden5TierFit();
      final prep = analyzer.prepare(raw);
      final profile = RunnerProfile.defaultReferenceProfile();
      final act = analyzer.analyzePrepared(prep, profile);
      final lap5Inspector = const LapInspectorService().buildLapInspectorData(
        prepared: prep,
        activity: act,
        lapIndex: 5,
      )!;

      final ctrl = AppController(storage: InMemoryStorageAdapter());
      await ctrl.initialize(systemLanguageCode: 'it');
      await ctrl.setLocale(AppLocale.it);
      final sheetDraft = LapEditorDraftController(
        prepared: prep,
        activityAnalyzer: analyzer,
        profile: profile,
        locale: AppLocale.it,
        initialLaps: act.editableLaps,
        initialSource: act.lapSource,
        initialFilterState: act.filterState,
        initialMapTileStyle: ctrl.mapTileStyle,
      );
      addTearDown(sheetDraft.dispose);

      final longCtrl = AppController(storage: InMemoryStorageAdapter());
      await longCtrl.initialize(systemLanguageCode: 'it');
      longCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      await longCtrl.setLocale(AppLocale.it);

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 6,
                      child: LapPhaseMapEditorModal(controller: longCtrl),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LapInspectorHeader(
                            controller: ctrl,
                            data: lap5Inspector,
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Material(
                                color: const Color(0xFF141923),
                                child: LapActionBottomSheet(
                                  draft: sheetDraft,
                                  clickedDistanceM: 1500.0,
                                  initialLapIndex: 2,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: HipVsLegPropulsionChart(
                      key: const ValueKey('golden_chart8_it_5tier'),
                      activity: act,
                      locale: AppLocale.it,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 5,
                    child: SplitsHeatmapTable(
                      activity: act,
                      controller: ctrl,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/74-sprint16-italian-5tier-terrain-badges-and-granularity-desktop.png',
        size: const Size(1440, 1080),
        beforeCapture: () async {
          await tester.tap(find.byKey(const ValueKey('lap_modal_auto_grade_btn')));
          await tester.pumpAndSettle();
          final canvas = tester.getRect(
            find.descendant(
              of: find.byKey(const ValueKey('golden_chart8_it_5tier')),
              matching: find.byKey(const ValueKey('chart8_touch_scrub_area')),
            ),
          );
          await tester.tapAt(
            Offset(canvas.left + canvas.width * 0.10, canvas.center.dy),
          );
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('75: Sprint 16 Mobile Portrait (390x844) Wrapped Granularity Banner & 5-Tier Badges', (tester) async {
      final longCtrl = AppController(storage: InMemoryStorageAdapter());
      await longCtrl.initialize();
      longCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LapPhaseMapEditorModal(controller: longCtrl),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: LabTheme.cardSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: LabTheme.border),
                ),
                child: const Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    TerrainSlopeBadge(
                      category: LapTerrainCategory.steepClimb,
                      locale: AppLocale.en,
                      avgGradePercent: 4.2,
                      compact: true,
                    ),
                    TerrainSlopeBadge(
                      category: LapTerrainCategory.gentleClimb,
                      locale: AppLocale.en,
                      avgGradePercent: 1.2,
                      compact: true,
                    ),
                    TerrainSlopeBadge(
                      category: LapTerrainCategory.flat,
                      locale: AppLocale.en,
                      avgGradePercent: 0.1,
                      compact: true,
                    ),
                    TerrainSlopeBadge(
                      category: LapTerrainCategory.gentleDescent,
                      locale: AppLocale.en,
                      avgGradePercent: -1.1,
                      compact: true,
                    ),
                    TerrainSlopeBadge(
                      category: LapTerrainCategory.steepDescent,
                      locale: AppLocale.en,
                      avgGradePercent: -3.8,
                      compact: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        outputPath:
            'docs/04-reviews/screenshots/75-sprint16-mobile-portrait-granularity-banner-and-5tier-badges.png',
        size: const Size(390, 844),
        beforeCapture: () async {
          await tester.tap(find.byKey(const ValueKey('lap_modal_auto_grade_btn')));
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('76: Sprint 16 Invernalissima 2026 Half Marathon TP-PLA Balanced (IT, 1440x860)', (tester) async {
      final invCtrl = AppController(storage: InMemoryStorageAdapter());
      await invCtrl.initialize(systemLanguageCode: 'it');
      invCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/invernalissima_2026.zip').readAsBytesSync(),
        'invernalissima_2026.zip',
      );
      await invCtrl.setLocale(AppLocale.it);

      await captureWidget(
        tester: tester,
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(16),
          child: LapPhaseMapEditorModal(controller: invCtrl),
        ),
        outputPath:
            'docs/04-reviews/screenshots/76-sprint16-invernalissima-2026-tp-pla-balanced-desktop.png',
        size: const Size(1440, 860),
        beforeCapture: () async {
          await tester.tap(find.byKey(const ValueKey('lap_modal_auto_grade_btn')));
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('77: Sprint 17 Exclusive 4-Tier Accordion & Immediate Upload Loading Feedback (Desktop 1440x900)', (tester) async {
      final longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      final accCtrl = AppController(storage: InMemoryStorageAdapter());
      await accCtrl.initialize(systemLanguageCode: 'en');
      accCtrl.ingestAndAnalyzeBytes(
        longBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );

      final footerCtrl = AppController(storage: InMemoryStorageAdapter());
      await footerCtrl.initialize(systemLanguageCode: 'en');
      footerCtrl.ingestAndAnalyzeBytes(
        longBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      footerCtrl.setExpandedTier(null);

      final pendingRead = Completer<PickedActivityFile?>();
      final loadCtrl = AppController(
        storage: InMemoryStorageAdapter(),
        filePicker: _GoldenPendingPicker((onSelected) {
          onSelected?.call('24915433799_marathon_long_run.zip');
          return pendingRead.future;
        }),
        yieldFrame: () => Completer<void>().future,
      );
      await loadCtrl.initialize(systemLanguageCode: 'en');
      unawaited(loadCtrl.pickAndLoadFile());

      await captureWidget(
        tester: tester,
        settle: false,
        size: const Size(1440, 900),
        outputPath:
            'docs/04-reviews/screenshots/77-sprint17-exclusive-accordion-and-loading-desktop.png',
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left half: Fresh-load default TIER 1 expanded (84/100, up-chevron)
              Expanded(
                flex: 48,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: LabTheme.primaryCyan.withOpacity(0.45)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: 1040,
                      height: 1352,
                      child: MediaQuery(
                        data: const MediaQueryData(size: Size(1040, 1352)),
                        child: DashboardScreen(controller: accCtrl),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Right half: Top = Loading feedback, Bottom = Collapsed TIER 1-4 + LLM Export footer
              Expanded(
                flex: 52,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 38,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: LabTheme.border),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: DashboardScreen(controller: loadCtrl),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      flex: 62,
                      child: Container(
                        key: const ValueKey('golden77_collapsed_footer_frame'),
                        decoration: BoxDecoration(
                          border: Border.all(color: LabTheme.border),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          alignment: Alignment.topCenter,
                          child: SizedBox(
                            width: 1040,
                            height: 765,
                            child: MediaQuery(
                              data: const MediaQueryData(size: Size(1040, 765)),
                              child: DashboardScreen(controller: footerCtrl),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        beforeCapture: () async {
          final frame = find.byKey(const ValueKey('golden77_collapsed_footer_frame'));
          final scrollFinder = find.descendant(
            of: frame,
            matching: find.byKey(const ValueKey('dashboard_main_scroll_view')),
          );
          final scrollable = tester.state<ScrollableState>(
            find.descendant(of: scrollFinder, matching: find.byType(Scrollable)).first,
          );
          scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 120));
          expect(accCtrl.expandedTier, equals(DashboardTier.tier1));
          expect(loadCtrl.isLoading, isTrue);
          // Verify TIER 2-4 collapsed headers and footer LLM card are rendered in frame
          expect(
            find.descendant(
              of: frame,
              matching: find.byKey(const ValueKey('accordion_tier_header_tier2')),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: frame,
              matching: find.byKey(const ValueKey('llm_export_footer_card')),
            ),
            findsOneWidget,
          );
        },
      );
    });

    testWidgets('78: Sprint 17 Chart 1 [Pace, HR] Default & Lap Inspector 15-Metric Parity + 3.3x Zoom (Desktop 1440x900)', (tester) async {
      final longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      final ctrl = AppController(storage: InMemoryStorageAdapter());
      await ctrl.initialize(systemLanguageCode: 'en');
      ctrl.ingestAndAnalyzeBytes(
        longBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      ctrl.setExpandedTier(DashboardTier.tier2);
      ctrl.openLapInspector(14);

      await captureWidget(
        tester: tester,
        size: const Size(1440, 900),
        outputPath:
            'docs/04-reviews/screenshots/78-sprint17-chart1-pace-hr-and-lap-inspector-15metrics-zoom-desktop.png',
        widget: DashboardScreen(controller: ctrl),
        beforeCapture: () async {
          final zoomInBtn =
              find.byKey(const ValueKey('lap_inspector_chart_zoom_in_btn'));
          await tester.ensureVisible(zoomInBtn);
          await tester.pumpAndSettle();
          for (int i = 0; i < 4; i++) {
            await tester.tap(zoomInBtn);
            await tester.pump();
          }
          final canvasFinder =
              find.byKey(const ValueKey('lap_inspector_chart_canvas_gesture'));
          final rect = tester.getRect(canvasFinder);
          await tester.tapAt(Offset(rect.left + rect.width * 0.55, rect.center.dy));
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('79: Sprint 17 Italian TCX 15-Metric Sensor Guards (7/15) & Exclusive Accordion + Loading (Desktop 1440x900)', (tester) async {
      final tcxBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
      final itCtrl = AppController(storage: InMemoryStorageAdapter());
      await itCtrl.initialize(systemLanguageCode: 'it');
      itCtrl.ingestAndAnalyzeBytes(
        tcxBytes,
        '25136401457.zip',
        sampleFixture: SampleFixtureId.tcxTrackRun25136401457,
      );
      await itCtrl.setLocale(AppLocale.it);
      itCtrl.setExpandedTier(null);

      final itInspCtrl = AppController(storage: InMemoryStorageAdapter());
      await itInspCtrl.initialize(systemLanguageCode: 'it');
      itInspCtrl.ingestAndAnalyzeBytes(
        tcxBytes,
        '25136401457.zip',
        sampleFixture: SampleFixtureId.tcxTrackRun25136401457,
      );
      await itInspCtrl.setLocale(AppLocale.it);
      itInspCtrl.openLapInspector(1);
      final itInspData = itInspCtrl.inspectedLapData!;
      final inspScrollCtrl = ScrollController();
      addTearDown(inspScrollCtrl.dispose);

      final pendingRead = Completer<PickedActivityFile?>();
      final itLoadCtrl = AppController(
        storage: InMemoryStorageAdapter(),
        filePicker: _GoldenPendingPicker((onSelected) {
          onSelected?.call('25136401457_track_run.tcx');
          return pendingRead.future;
        }),
        yieldFrame: () => Completer<void>().future,
      );
      await itLoadCtrl.initialize(systemLanguageCode: 'it');
      unawaited(itLoadCtrl.pickAndLoadFile());

      await captureWidget(
        tester: tester,
        settle: false,
        size: const Size(1440, 900),
        outputPath:
            'docs/04-reviews/screenshots/79-sprint17-italian-tcx-15metrics-guards-and-accordion-desktop.png',
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left column: Top = IT TCX all 4 accordion headers, Bottom = IT loading feedback
              Expanded(
                flex: 56,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 55,
                      child: Container(
                        key: const ValueKey('golden79_accordion_frame'),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: LabTheme.primaryCyan.withOpacity(0.4),
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          alignment: Alignment.topCenter,
                          child: SizedBox(
                            width: 1040,
                            height: 636,
                            child: MediaQuery(
                              data: const MediaQueryData(size: Size(1040, 636)),
                              child: DashboardScreen(controller: itCtrl),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      flex: 45,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: LabTheme.border),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: DashboardScreen(controller: itLoadCtrl),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Right column: IT TCX LapInspectorContent with 7/15 enabled / 8/15 disabled chips & zoom bar
              Expanded(
                flex: 44,
                child: Container(
                  key: const ValueKey('golden79_inspector_frame'),
                  decoration: BoxDecoration(
                    color: LabTheme.background,
                    border: Border.all(
                      color: LabTheme.primaryCyan.withOpacity(0.45),
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListenableBuilder(
                    listenable: itInspCtrl,
                    builder: (_, __) => LapInspectorContent(
                      controller: itInspCtrl,
                      data: itInspData,
                      scrollController: inspScrollCtrl,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        beforeCapture: () async {
          // Scroll left TCX dashboard to show all 4 Italian accordion headers cleanly
          final accFrame = find.byKey(const ValueKey('golden79_accordion_frame'));
          final accScrollFinder = find.descendant(
            of: accFrame,
            matching: find.byKey(const ValueKey('dashboard_main_scroll_view')),
          );
          final accScroll = tester.state<ScrollableState>(
            find
                .descendant(of: accScrollFinder, matching: find.byType(Scrollable))
                .first,
          );
          accScroll.position.jumpTo(185.0);
          // Scroll right inspector cleanly to display all 15 Italian chips + bottom zoom toolbar
          inspScrollCtrl.jumpTo(inspScrollCtrl.position.maxScrollExtent);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 120));
          expect(itLoadCtrl.isLoading, isTrue);
        },
      );
    });

    testWidgets('80: Sprint 17 Mobile Portrait (390x844) Exclusive Accordion, Italian Loading Card & 15-Chip Zoomed Lap Inspector', (tester) async {
      final longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();

      final accCtrl = AppController(storage: InMemoryStorageAdapter());
      await accCtrl.initialize(systemLanguageCode: 'en');
      accCtrl.ingestAndAnalyzeBytes(
        longBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      accCtrl.setExpandedTier(null);

      final pendingRead = Completer<PickedActivityFile?>();
      final itLoadCtrl = AppController(
        storage: InMemoryStorageAdapter(),
        filePicker: _GoldenPendingPicker((onSelected) {
          onSelected?.call('25136401457.zip');
          return pendingRead.future;
        }),
        yieldFrame: () => Completer<void>().future,
      );
      await itLoadCtrl.initialize(systemLanguageCode: 'it');
      unawaited(itLoadCtrl.pickAndLoadFile());

      final inspCtrl = AppController(storage: InMemoryStorageAdapter());
      await inspCtrl.initialize(systemLanguageCode: 'en');
      inspCtrl.ingestAndAnalyzeBytes(
        longBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      inspCtrl.openLapInspector(14);

      await captureWidget(
        tester: tester,
        settle: false,
        size: const Size(1218, 868),
        outputPath:
            'docs/04-reviews/screenshots/80-sprint17-mobile-portrait-accordion-and-lap-inspector-zoom.png',
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Frame 1: 390x844 All-Collapsed Exclusive 4-Tier Accordion + Footer visible
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: LabTheme.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: DashboardScreen(controller: accCtrl),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Frame 2: 390x844 Italian Immediate Upload Loading Card + Caricamento... Top Bar
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: LabTheme.primaryCyan.withOpacity(0.5),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: DashboardScreen(controller: itLoadCtrl),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Frame 3: 390x844 Lap Inspector 15-Chip Wrap + Bottom-Anchored Zoom Toolbar (3.3x)
              SizedBox(
                width: 390,
                height: 844,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(390, 844)),
                  child: Container(
                    key: const ValueKey('golden80_insp_frame'),
                    decoration: BoxDecoration(
                      border: Border.all(color: LabTheme.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: DashboardScreen(controller: inspCtrl),
                  ),
                ),
              ),
            ],
          ),
        ),
        beforeCapture: () async {
          final frame3 = find.byKey(const ValueKey('golden80_insp_frame'));
          final zoomInBtn = find.descendant(
            of: frame3,
            matching: find.byKey(const ValueKey('lap_inspector_chart_zoom_in_btn')),
          );
          await tester.ensureVisible(zoomInBtn);
          await tester.pump();
          for (int i = 0; i < 4; i++) {
            await tester.tap(zoomInBtn);
            await tester.pump();
          }
          await tester.pump(const Duration(milliseconds: 120));
        },
      );
    });

    testWidgets('81: Sprint 18 Accordion Clarity — TIER 3 Unified Framing, TIER 4 Flush Sticky Header & All-Collapsed + LLM Footer (Desktop 1440x900)', (tester) async {
      final longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();

      final t3Ctrl = AppController(storage: InMemoryStorageAdapter());
      await t3Ctrl.initialize(systemLanguageCode: 'en');
      t3Ctrl.ingestAndAnalyzeBytes(
        longBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      t3Ctrl.setExpandedTier(DashboardTier.tier3);

      final t4Ctrl = AppController(storage: InMemoryStorageAdapter());
      await t4Ctrl.initialize(systemLanguageCode: 'en');
      t4Ctrl.ingestAndAnalyzeBytes(
        longBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      t4Ctrl.setExpandedTier(DashboardTier.tier4);

      final collapsedCtrl = AppController(storage: InMemoryStorageAdapter());
      await collapsedCtrl.initialize(systemLanguageCode: 'en');
      collapsedCtrl.ingestAndAnalyzeBytes(
        longBytes,
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      collapsedCtrl.setExpandedTier(null);

      await captureWidget(
        tester: tester,
        size: const Size(1440, 900),
        outputPath:
            'docs/04-reviews/screenshots/81-sprint18-accordion-clarity-tier3-and-tier4-containment-desktop.png',
        widget: Container(
          color: LabTheme.background,
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left half: TIER 3 expanded with unified TierAccordionBody + 4 px left cyan stripe
              Expanded(
                flex: 50,
                child: Container(
                  key: const ValueKey('golden81_tier3_frame'),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: LabTheme.primaryCyan.withOpacity(0.45),
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: 1040,
                      height: 1300,
                      child: MediaQuery(
                        data: const MediaQueryData(size: Size(1040, 1300)),
                        child: DashboardScreen(controller: t3Ctrl),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Right half: Top = TIER 4 expanded flush sticky header; Bottom = All-4-collapsed + LLM footer
              Expanded(
                flex: 50,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 48,
                      child: Container(
                        key: const ValueKey('golden81_tier4_frame'),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: LabTheme.primaryCyan.withOpacity(0.45),
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          alignment: Alignment.topCenter,
                          child: SizedBox(
                            width: 1040,
                            height: 616,
                            child: MediaQuery(
                              data: const MediaQueryData(size: Size(1040, 616)),
                              child: DashboardScreen(controller: t4Ctrl),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      flex: 52,
                      child: Container(
                        key: const ValueKey('golden81_collapsed_frame'),
                        decoration: BoxDecoration(
                          border: Border.all(color: LabTheme.border),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          alignment: Alignment.topCenter,
                          child: SizedBox(
                            width: 1140,
                            height: 730,
                            child: MediaQuery(
                              data: const MediaQueryData(size: Size(1140, 730)),
                              child: DashboardScreen(controller: collapsedCtrl),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        beforeCapture: () async {
          // Scroll Left TIER 3 down so TIER 1-2 collapsed + TIER 3 unified header/body framing are clear
          final t3Frame = find.byKey(const ValueKey('golden81_tier3_frame'));
          final t3Scroll = tester.state<ScrollableState>(
            find.descendant(
              of: find.descendant(
                of: t3Frame,
                matching: find.byKey(const ValueKey('dashboard_main_scroll_view')),
              ),
              matching: find.byType(Scrollable),
            ).first,
          );
          t3Scroll.position.jumpTo(260.0);

          // Scroll Right-Top TIER 4 to show flush header + pinned sticky table header + cyan left stripe
          final t4Frame = find.byKey(const ValueKey('golden81_tier4_frame'));
          final t4Scroll = tester.state<ScrollableState>(
            find.descendant(
              of: find.descendant(
                of: t4Frame,
                matching: find.byKey(const ValueKey('dashboard_main_scroll_view')),
              ),
              matching: find.byType(Scrollable),
            ).first,
          );
          t4Scroll.position.jumpTo(525.0);

          // Scroll Right-Bottom all-collapsed overview to maxScrollExtent showing TIER 1-4 + LLM footer
          final cFrame = find.byKey(const ValueKey('golden81_collapsed_frame'));
          final cScroll = tester.state<ScrollableState>(
            find.descendant(
              of: find.descendant(
                of: cFrame,
                matching: find.byKey(const ValueKey('dashboard_main_scroll_view')),
              ),
              matching: find.byType(Scrollable),
            ).first,
          );
          cScroll.position.jumpTo(cScroll.position.maxScrollExtent);
          await tester.pumpAndSettle();
        },
      );
    });
  });
}

class _GoldenPendingPicker implements FilePickerAdapter {
  final Future<PickedActivityFile?> Function(
    void Function(String fileName)? onFileSelected,
  ) _handler;

  _GoldenPendingPicker(this._handler);

  @override
  Future<PickedActivityFile?> pickActivityFile({
    void Function(String fileName)? onFileSelected,
  }) =>
      _handler(onFileSelected);
}

RawFitActivity _buildGoldenScreenshotMorphologyFit() {
  final start = DateTime.utc(2026, 12, 19, 8, 0, 0);
  final records = <RawRecord>[];
  for (int i = 0; i <= 1800; i++) {
    final d = i * 10.0;
    double alt;
    if (d <= 5400.0) {
      alt = 100.0 + 32.0 * (d / 5400.0);
      final notch = (d - 5200.0).abs();
      if (notch < 30.0) alt -= 3.5 * (1.0 - notch / 30.0);
    } else if (d <= 8100.0) {
      alt = 132.0 - 18.0 * ((d - 5400.0) / 2700.0);
    } else if (d <= 10500.0) {
      alt = 114.0 + 22.0 * ((d - 8100.0) / 2400.0);
      if (d >= 8500.0 && d <= 9700.0) {
        alt += 3.5 * math.sin(2.0 * math.pi * (d - 8500.0) / 400.0);
      }
    } else if (d <= 11400.0) {
      alt = 136.0 - 11.0 * ((d - 10500.0) / 900.0);
    } else if (d <= 12600.0) {
      alt = 125.0 + 22.0 * ((d - 11400.0) / 1200.0);
    } else {
      alt = 147.0 - 47.0 * ((d - 12600.0) / 5400.0);
      final bump = (d - 15000.0).abs();
      if (bump < 40.0) alt += 3.5 * (1.0 - bump / 40.0);
    }
    final theta = 2.0 * math.pi * (i / 1800.0);
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: i * 3)),
      distanceM: d,
      speedMs: 3.33,
      altitudeM: alt,
      heartRateBpm: 146.0 + 8.0 * math.sin(theta * 2.0),
      cadenceSpm: 178.0,
      latitudeDeg: 45.4642 + 0.025 * math.sin(theta),
      longitudeDeg: 9.1900 + 0.032 * (1.0 - math.cos(theta)),
      stanceTimeMs: 242.0,
      verticalOscillationMm: 80.0,
      verticalRatioPercent: 7.4,
      stanceTimeBalancePercent: 50.0,
    ));
  }
  const editor = LapEditorService();
  final autoLaps = editor.fromAuto1Km(rawTotalDistanceM: 18000.0);
  return RawFitActivity(
    fileName: 'synthetic_18km_morphology.fit',
    fileSizeBytes: 4096,
    parsedAt: start,
    records: records,
    laps: [
      for (final lap in autoLaps)
        RawLap(
          lapIndex: lap.lapIndex,
          startTime: start.add(Duration(seconds: (lap.startDistanceM * 0.3).round())),
          endTime: start.add(Duration(seconds: (lap.endDistanceM * 0.3).round())),
          totalElapsedTimeSec: lap.distanceM * 0.3,
          totalTimerTimeSec: lap.distanceM * 0.3,
          totalDistanceM: lap.distanceM,
        ),
    ],
  );
}

RawFitActivity _buildGolden5TierFit() {
  final start = DateTime.utc(2026, 12, 19, 8, 0, 0);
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
    fileName: 'synthetic_5tier_it.fit',
    fileSizeBytes: 2048,
    parsedAt: start,
    records: records,
    laps: laps,
  );
}

Widget _goldenMetricTooltipSummary(MetricTooltipSpec spec) {
  return Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: LabTheme.cardSurfaceLight,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: LabTheme.primaryCyan.withOpacity(0.4)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          spec.title,
          style: const TextStyle(
            color: LabTheme.primaryCyan,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          spec.whatItIs,
          style: const TextStyle(color: LabTheme.textSecondary, fontSize: 11),
        ),
        const SizedBox(height: 8),
        Text(
          spec.optimalRange,
          style: const TextStyle(
            color: LabTheme.optimalGreen,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          spec.calibrationDrivers,
          style: const TextStyle(
            color: LabTheme.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
