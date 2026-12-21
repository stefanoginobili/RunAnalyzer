import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/main.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/header/activity_banner.dart';
import 'package:run_analyzer/ui/header/profile_manager_modal.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/map_tile_provider.dart';

void main() {
  group('TASK-31: Sprint 6 Multi-Viewport Zero-Overflow & Mobile Interaction Tests', () {
    late Uint8List longRunZipBytes;
    late Uint8List thresholdZipBytes;

    setUpAll(() {
      longRunZipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      thresholdZipBytes =
          File('test/fixtures/25271317917.zip').readAsBytesSync();
    });

    Future<AppController> createController({
      Uint8List? zipBytes,
      String? fileName,
      SampleFixtureId? fixture,
      AppLocale locale = AppLocale.en,
    }) async {
      final controller = AppController(storage: InMemoryStorageAdapter());
      await controller.initialize(systemLanguageCode: locale.code);
      if (zipBytes != null && fileName != null) {
        controller.ingestAndAnalyzeBytes(
          zipBytes,
          fileName,
          sampleFixture: fixture,
        );
      }
      if (locale != controller.locale) {
        await controller.setLocale(locale);
      }
      return controller;
    }

    Future<List<FlutterErrorDetails>> pumpWithCapturedErrors(
      WidgetTester tester, {
      required Size viewport,
      required Widget child,
    }) async {
      final errors = <FlutterErrorDetails>[];
      final oldOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details);
      };

      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      try {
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

    testWidgets(
      'Zero-overflow sweep across 4 viewports (EN & IT) for Empty State + 44px touch targets',
      (tester) async {
        for (final locale in [AppLocale.en, AppLocale.it]) {
          for (final (label, size) in viewports) {
            final controller = await createController(locale: locale);
            final errors = await pumpWithCapturedErrors(
              tester,
              viewport: size,
              child: DashboardScreen(controller: controller),
            );
            expect(
              errors,
              isEmpty,
              reason: 'Empty State overflow at $label (${locale.code}): $errors',
            );
            expect(tester.takeException(), isNull);

            if (size.width < 600) {
              final rect = tester.getRect(
                find.byKey(const ValueKey('empty_state_upload_button')),
              );
              expect(
                rect.height,
                greaterThanOrEqualTo(44.0),
                reason: 'empty_state_upload_button must meet >=44px mobile touch height',
              );
              for (final removedKey in [
                'empty_state_sample_long_run',
                'empty_state_sample_threshold',
                'empty_state_sample_tcx_track',
              ]) {
                expect(find.byKey(ValueKey(removedKey)), findsNothing);
              }
            }
          }
        }
      },
    );

    testWidgets(
      'Zero-overflow sweep across 4 viewports (EN & IT) for 24915433799.zip (29 laps)',
      (tester) async {
        for (final locale in [AppLocale.en, AppLocale.it]) {
          for (final (label, size) in viewports) {
            final controller = await createController(
              zipBytes: longRunZipBytes,
              fileName: '24915433799.zip',
              fixture: SampleFixtureId.longRun24915433799,
              locale: locale,
            );
            // Apply heuristic Warm-Up phase consolidation & exclusion
            controller.applyHeuristicPhaseLaps();

            final errors = await pumpWithCapturedErrors(
              tester,
              viewport: size,
              child: DashboardScreen(controller: controller),
            );
            expect(
              errors,
              isEmpty,
              reason:
                  '24915433799.zip overflow at $label (${locale.code}): $errors',
            );
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    testWidgets(
      'Zero-overflow sweep across 4 viewports (EN & IT) for 25271317917.zip (4x1600m)',
      (tester) async {
        for (final locale in [AppLocale.en, AppLocale.it]) {
          for (final (label, size) in viewports) {
            final controller = await createController(
              zipBytes: thresholdZipBytes,
              fileName: '25271317917.zip',
              fixture: SampleFixtureId.threshold4x1600m25271317917,
              locale: locale,
            );
            // Trigger manual RunType override so Italian "Selezionato Manualmente" + "Ripristina Auto" are tested too
            controller.setManualRunType(controller.activeRunType);

            final errors = await pumpWithCapturedErrors(
              tester,
              viewport: size,
              child: DashboardScreen(controller: controller),
            );
            expect(
              errors,
              isEmpty,
              reason:
                  '25271317917.zip overflow at $label (${locale.code}): $errors',
            );
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    testWidgets(
      'ActivityBanner scrolls inside SingleChildScrollView across all viewports (non-sticky) and spans full width with zero side gaps on wide screens',
      (tester) async {
        final controller = await createController(
          zipBytes: thresholdZipBytes,
          fileName: '25271317917.zip',
          fixture: SampleFixtureId.threshold4x1600m25271317917,
        );

        // Mobile (<1024px): ActivityBanner scrolls inside SingleChildScrollView & uses compact layout
        final mobileErrors = await pumpWithCapturedErrors(
          tester,
          viewport: const Size(375, 812),
          child: DashboardScreen(controller: controller),
        );
        expect(mobileErrors, isEmpty);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('dashboard_main_scroll_view')),
            matching: find.byType(ActivityBanner),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('activity_banner_wide_metrics_row')),
          findsNothing,
        );

        // Exact desktop breakpoint (1024px): ActivityBanner standalone renders wide metrics row with zero overflow
        for (final locale in [AppLocale.en, AppLocale.it]) {
          final errors1024 = await pumpWithCapturedErrors(
            tester,
            viewport: const Size(1024, 240),
            child: Scaffold(
              body: ActivityBanner(
                activity: controller.analyzedActivity!,
                locale: locale,
              ),
            ),
          );
          expect(errors1024, isEmpty);
          expect(
            find.byKey(const ValueKey('activity_banner_wide_metrics_row')),
            findsOneWidget,
          );
          final rect1024 = tester.getRect(find.byType(ActivityBanner));
          expect(rect1024.left, closeTo(0.0, 0.5));
          expect(rect1024.width, closeTo(1024.0, 0.5));
        }

        // Desktop & Ultrawide (>=1024px): ActivityBanner is non-sticky (inside scroll view),
        // spans full viewport width edge-to-edge (zero side gaps), and uses wide metric strip.
        for (final locale in [AppLocale.en, AppLocale.it]) {
          await controller.setLocale(locale);
          for (final viewport in const [
            Size(1280, 800),
            Size(1440, 900),
            Size(1920, 1080),
          ]) {
            final errors = await pumpWithCapturedErrors(
              tester,
              viewport: viewport,
              child: DashboardScreen(controller: controller),
            );
            expect(
              errors,
              isEmpty,
              reason:
                  'Unexpected overflow/error at ${viewport.width}x${viewport.height} (${locale.name})',
            );
            final bannerFinder = find.byType(ActivityBanner);
            expect(bannerFinder, findsOneWidget);
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('dashboard_main_scroll_view')),
                matching: bannerFinder,
              ),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('activity_banner_wide_metrics_row')),
              findsOneWidget,
            );

            final bannerRect = tester.getRect(bannerFinder);
            expect(
              bannerRect.left,
              closeTo(0.0, 0.5),
              reason:
                  'ActivityBanner must not leave left side gap at ${viewport.width}px',
            );
            expect(
              bannerRect.width,
              closeTo(viewport.width, 0.5),
              reason:
                  'ActivityBanner must span full width with no side gaps at ${viewport.width}px',
            );
          }
        }

        // Counter-test: scrolling dashboard_main_scroll_view on desktop moves ActivityBanner upward (not sticky)
        await pumpWithCapturedErrors(
          tester,
          viewport: const Size(1440, 900),
          child: DashboardScreen(controller: controller),
        );
        final initialTop = tester.getTopLeft(find.byType(ActivityBanner)).dy;
        await tester.drag(
          find.byKey(const ValueKey('dashboard_main_scroll_view')),
          const Offset(0, -350),
        );
        await tester.pumpAndSettle();
        final scrolledTop = tester.getTopLeft(find.byType(ActivityBanner)).dy;
        expect(
          scrolledTop,
          lessThan(initialTop - 200),
          reason: 'ActivityBanner must scroll away with content on desktop (non-sticky)',
        );
      },
    );

    testWidgets(
      'Touch Bottom Sheets open on tap at 375x812 for KPI cards, How-to-read guides, and Tier 4 SPLIT headers with zero truncation',
      (tester) async {
        final controller = await createController(
          zipBytes: longRunZipBytes,
          fileName: '24915433799.zip',
          fixture: SampleFixtureId.longRun24915433799,
        );
        controller.applyHeuristicPhaseLaps();

        final errors = await pumpWithCapturedErrors(
          tester,
          viewport: const Size(375, 812),
          child: DashboardScreen(controller: controller),
        );
        expect(errors, isEmpty);

        // 1. Tap a KPI card ("Leg Stiffness (k_leg)") -> 3-zone scientific sheet
        final kpiFinder = find.text('Leg Stiffness (k_leg)');
        await tester.ensureVisible(kpiFinder);
        await tester.pumpAndSettle();
        await tester.tap(kpiFinder);
        await tester.pumpAndSettle();

        expect(find.text('1. WHAT IT IS'), findsOneWidget);
        expect(find.text('2. RUNNING IMPACT'), findsOneWidget);
        expect(find.text('3. 3-ZONE TARGETS & DRIVERS'), findsOneWidget);
        expect(find.byKey(const ValueKey('scientific_sheet_close_btn')),
            findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('scientific_sheet_close_btn')));
        await tester.pumpAndSettle();

        // 2. Tap a "How to read" guide badge -> ChartReadingGuideCard bottom sheet
        controller.setExpandedTier(DashboardTier.tier2);
        await tester.pumpAndSettle();
        final guideFinder = find.text('How to read').first;
        await tester.ensureVisible(guideFinder);
        await tester.pumpAndSettle();
        await tester.tap(guideFinder);
        await tester.pumpAndSettle();

        expect(find.text('1. WHAT IT SHOWS'), findsOneWidget);
        expect(find.text('2. HOW TO READ IT'), findsOneWidget);
        expect(find.text('3. TARGET & INTERPRETATION'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('scientific_sheet_close_btn')));
        await tester.pumpAndSettle();

        // 3. Tap a Tier 4 column header ("SPLIT") -> ScientificTooltipCard bottom sheet
        controller.setExpandedTier(DashboardTier.tier4);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('SPLIT', skipOffstage: false));
        await tester.pumpAndSettle();
        final splitHeader = find.text('SPLIT');
        await tester.tap(splitHeader);
        await tester.pumpAndSettle();

        expect(find.text('1. WHAT IT IS'), findsOneWidget);
        expect(find.text('3. YOUR DYNAMIC TARGET'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('scientific_sheet_close_btn')));
        await tester.pumpAndSettle();

        // 4. Confirm zero legacy Partial badges are rendered in Sprint 7 Tier 4 table
        expect(find.text('Partial'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Mobile ProfileManagerModal renders overflow-free under 300px keyboard viewInsets & triggers live weight reanalysis',
      (tester) async {
        final controller = await createController(
          zipBytes: thresholdZipBytes,
          fileName: '25271317917.zip',
          fixture: SampleFixtureId.threshold4x1600m25271317917,
        );
        final initialRevision = controller.analysisRevision;

        final errors = await pumpWithCapturedErrors(
          tester,
          viewport: const Size(375, 812),
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(375, 812),
              viewInsets: EdgeInsets.only(bottom: 300),
            ),
            child: ProfileManagerModal(controller: controller),
          ),
        );
        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);

        // Edit body mass and Save & Apply Live
        final weightField = find.widgetWithText(TextFormField, '91.0');
        expect(weightField, findsOneWidget);
        await tester.enterText(weightField, '74.5');
        await tester.pumpAndSettle();

        final saveBtn = find.text('Save & Apply Live');
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(controller.activeProfile.weightKg, closeTo(74.5, 0.01));
        expect(controller.analysisRevision, greaterThan(initialRevision));
      },
    );

    testWidgets(
      'LapPhaseMapEditorModal toggles per-lap include switches, splits, enforces <100m guardrail, merges, labels phases & track long-press opens touch sheet',
      (tester) async {
        final controller = await createController(
          zipBytes: thresholdZipBytes,
          fileName: '25271317917.zip',
          fixture: SampleFixtureId.threshold4x1600m25271317917,
        );
        final en = AppStrings.of(AppLocale.en);

        final errors = await pumpWithCapturedErrors(
          tester,
          viewport: const Size(375, 812),
          child: DashboardScreen(controller: controller),
        );
        expect(errors, isEmpty);

        // Open dedicated Lap, Phase & Map Editor modal
        final editLapsBtn = find.byKey(const ValueKey('open_lap_editor_modal_btn'));
        await tester.ensureVisible(editLapsBtn);
        await tester.pumpAndSettle();
        await tester.tap(editLapsBtn);
        await tester.pumpAndSettle();
        expect(find.text(en.lapModalTitle), findsOneWidget);
        expect(find.text(en.lapModalMobileHintBar), findsOneWidget);

        // Toggle Lap 2 Include Switch inside LapActionBottomSheet (>= 44px touch target) -> excludes Lap 2 in draft (3/10), dashboard unchanged until Apply
        final totalM = controller.preparedActivity!.rawTotalDistanceM;
        Future<void> tapTimelineAt(double dM) async {
          final topLane = find.byKey(const ValueKey('lap_editor_top_lane'));
          await tester.ensureVisible(topLane);
          await tester.pumpAndSettle();
          final rect = tester.getRect(topLane);
          await tester.tapAt(Offset(
            rect.left + 14.0 + ((dM / totalM) * (rect.width - 28.0)),
            rect.center.dy,
          ));
          await tester.pumpAndSettle();
        }

        final lap2MidM =
            (controller.editableLaps[1].startDistanceM + controller.editableLaps[1].endDistanceM) / 2.0;
        await tapTimelineAt(lap2MidM);

        final lap2Switch = find.byKey(const ValueKey('lap_sheet_include_switch_2'));
        expect(lap2Switch, findsOneWidget);
        expect(tester.getRect(lap2Switch).height, greaterThanOrEqualTo(44.0));
        await tester.ensureVisible(lap2Switch);
        await tester.pumpAndSettle();
        await tester.tap(lap2Switch);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
        await tester.pumpAndSettle();

        final draftBadgeFinder = find.byKey(const ValueKey('lap_modal_draft_summary_badge'));
        expect(
          find.descendant(of: draftBadgeFinder, matching: find.textContaining('3/10 laps')),
          findsOneWidget,
        );
        expect(controller.analyzedActivity!.includedLapSummaries.length, equals(4));

        // Re-include Lap 2 via Switch -> restores 4/10 in draft
        await tapTimelineAt(lap2MidM);
        await tester.tap(find.byKey(const ValueKey('lap_sheet_include_switch_2')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: draftBadgeFinder, matching: find.textContaining('4/10 laps')),
          findsOneWidget,
        );

        final initialLapCount = controller.editableLaps.length;

        // 1. Tap inside Lap 1 -> Split at midpoint -> auto-closes & increments count by 1
        await tapTimelineAt(955.0);
        final firstSplitBtn = find.byKey(const ValueKey('lap_sheet_split_btn'));
        await tester.ensureVisible(firstSplitBtn);
        await tester.pumpAndSettle();
        await tester.tap(firstSplitBtn);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: draftBadgeFinder, matching: find.textContaining('${initialLapCount + 1} laps')),
          findsOneWidget,
        );

        // Re-open Lap 1 -> shrink Distance via Precision field to 0.08 km (< 100 m) -> Split disables LIVE!
        await tapTimelineAt(300.0);
        final distField = find.byKey(const ValueKey('lap_edit_distance_field'));
        await tester.ensureVisible(distField);
        await tester.pumpAndSettle();
        await tester.enterText(distField, '0.08');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        final disabledSplitFinder = find.byKey(const ValueKey('lap_sheet_split_btn'));
        await tester.ensureVisible(disabledSplitFinder);
        await tester.pumpAndSettle();
        final OutlinedButton disabledBtn =
            tester.widget<OutlinedButton>(disabledSplitFinder);
        expect(disabledBtn.onPressed, isNull);
        await tester.tap(disabledSplitFinder);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('lap_action_bottom_sheet')), findsOneWidget);

        // 2. Merge Lap 1 with Next -> auto-closes sheet and restores count to initialLapCount
        final mergeLap1 = find.byKey(const ValueKey('lap_sheet_merge_next_btn'));
        await tester.ensureVisible(mergeLap1);
        await tester.pumpAndSettle();
        await tester.tap(mergeLap1);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: draftBadgeFinder, matching: find.textContaining('$initialLapCount laps')),
          findsOneWidget,
        );

        // 3. Assign Rest phase to Lap 1, close sheet, then Apply Changes atomically
        await tapTimelineAt(400.0);
        final phaseBtn = find.byKey(const ValueKey('lap_sheet_phase_1_rest'));
        await tester.ensureVisible(phaseBtn);
        await tester.pumpAndSettle();
        await tester.tap(phaseBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
        await tester.pumpAndSettle();
        expect(controller.editableLaps.length, equals(initialLapCount));
        expect(controller.editableLaps.first.phase, equals(LapPhase.rest));

        // 4. Re-open modal & long-press on LapEditorTrack inside longest lap midpoint -> unified bottom sheet splits lap
        await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
        await tester.pumpAndSettle();
        final countBeforeLongPress = controller.editableLaps.length;
        final middleBandFinder =
            find.byKey(const ValueKey('lap_editor_middle_band'));
        await tester.ensureVisible(middleBandFinder);
        await tester.pumpAndSettle();
        final middleRect = tester.getRect(middleBandFinder);
        final longestLap = controller.editableLaps.reduce(
          (a, b) => a.distanceM >= b.distanceM ? a : b,
        );
        final lapMidM =
            (longestLap.startDistanceM + longestLap.endDistanceM) / 2.0;
        final tapX = middleRect.left +
            14.0 +
            ((lapMidM / totalM) * (middleRect.width - 28.0));
        await tester.longPressAt(Offset(tapX, middleRect.center.dy));
        await tester.pumpAndSettle();

        expect(
          find.byKey(ValueKey('lap_sheet_include_switch_${longestLap.lapIndex}')),
          findsOneWidget,
        );
        final splitBtn = find.byKey(const ValueKey('lap_sheet_split_btn'));
        await tester.ensureVisible(splitBtn);
        await tester.pumpAndSettle();
        await tester.tap(splitBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
        await tester.pumpAndSettle();
        expect(controller.editableLaps.length, equals(countBeforeLongPress + 1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Chart 1 touch scrub updates crosshair, Charts 3/4 scroll for 29 laps & Tier 4 frozen SPLIT column stays fixed during horizontal scroll',
      (tester) async {
        final controller = await createController(
          zipBytes: longRunZipBytes,
          fileName: '24915433799.zip',
          fixture: SampleFixtureId.longRun24915433799,
        );

        final errors = await pumpWithCapturedErrors(
          tester,
          viewport: const Size(375, 812),
          child: DashboardScreen(controller: controller),
        );
        expect(errors, isEmpty);

        // 1. Chart 1 15-chip selector, touch hint & horizontal scrub
        controller.setExpandedTier(DashboardTier.tier2);
        await tester.pumpAndSettle();
        final chart1Area =
            find.byKey(const ValueKey('chart1_touch_scrub_area'));
        await tester.ensureVisible(chart1Area);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('chart1_track_chips_wrap')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('chart1_max_two_hint')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('chart1_touch_hint')), findsOneWidget);

        await tester.drag(chart1Area, const Offset(120, 0));
        await tester.pumpAndSettle();
        expect(controller.hoveredSampleIndex, isNotNull);

        // 2. Charts 3 & 4 show swipe hints & horizontal scroll views for 29 laps
        controller.setExpandedTier(DashboardTier.tier3);
        await tester.pumpAndSettle();
        final chart3Scroll =
            find.byKey(const ValueKey('chart3_horizontal_scroll'));
        await tester.ensureVisible(chart3Scroll);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('chart3_swipe_hint')), findsOneWidget);

        final chart4Scroll =
            find.byKey(const ValueKey('chart4_horizontal_scroll'));
        await tester.ensureVisible(chart4Scroll);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('chart4_swipe_hint')), findsOneWidget);

        // 3. Tier 4 Frozen SPLIT column stays stationary during horizontal scroll of metrics
        controller.setExpandedTier(DashboardTier.tier4);
        await tester.pumpAndSettle();
        final frozenFinder =
            find.byKey(const ValueKey('tier4_frozen_split_column'));
        final metricsScrollFinder =
            find.byKey(const ValueKey('tier4_metrics_scroll_view'));
        await tester.ensureVisible(
          find.byKey(
            const ValueKey('tier4_scroll_metrics_hint'),
            skipOffstage: false,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('tier4_scroll_metrics_hint')),
            findsOneWidget);

        await tester.ensureVisible(
          find.byKey(
            const ValueKey('tier4_lap_row_frozen_1'),
            skipOffstage: false,
          ),
        );
        await tester.pumpAndSettle();
        final frozenDxBefore = tester.getTopLeft(frozenFinder).dx;
        final oriHeaderDxBefore = tester.getTopLeft(find.text('ORI')).dx;

        final metricsTopLeft = tester.getTopLeft(metricsScrollFinder);
        await tester.dragFrom(
          metricsTopLeft + const Offset(120, 20),
          const Offset(-320, 0),
        );
        await tester.pumpAndSettle();

        final frozenDxAfter = tester.getTopLeft(frozenFinder).dx;
        final oriHeaderDxAfter = tester.getTopLeft(find.text('ORI')).dx;

        expect(frozenDxAfter, closeTo(frozenDxBefore, 0.01));
        expect(oriHeaderDxAfter, lessThan(oriHeaderDxBefore - 150.0));
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'PWA manifest.json omits orientation lock so installed mobile PWAs respect portrait/landscape and OS rotation lock',
      () {
        final raw = File('web/manifest.json').readAsStringSync();
        final manifest = jsonDecode(raw) as Map<String, dynamic>;

        expect(manifest['display'], equals('standalone'));
        expect(manifest['start_url'], equals('.'));
        expect(
          manifest.containsKey('orientation'),
          isFalse,
          reason:
              'Omitting orientation keeps Android WebAPK at SCREEN_ORIENTATION_UNSPECIFIED so both portrait and landscape work and OS rotation lock is respected.',
        );
      },
    );

    test(
      'PWA manifest.json declares both any and maskable icons (192x192 and 512x512) with existing asset files for native Android adaptive icons',
      () {
        final raw = File('web/manifest.json').readAsStringSync();
        final manifest = jsonDecode(raw) as Map<String, dynamic>;
        final icons = (manifest['icons'] as List<dynamic>)
            .cast<Map<String, dynamic>>();

        bool hasIcon(String sizes, String purpose) => icons.any(
          (icon) => icon['sizes'] == sizes && icon['purpose'] == purpose,
        );

        expect(hasIcon('192x192', 'any'), isTrue);
        expect(hasIcon('512x512', 'any'), isTrue);
        expect(hasIcon('192x192', 'maskable'), isTrue);
        expect(hasIcon('512x512', 'maskable'), isTrue);

        for (final icon in icons) {
          final src = icon['src'] as String;
          expect(
            File('web/$src').existsSync(),
            isTrue,
            reason: 'Manifest icon asset web/$src must exist.',
          );
        }
      },
    );
    test(
      'PWA manifest.json, web/index.html, and MaterialApp unify status bar and gesture bar color to #0b0f19 dark chrome',
      () {
        final manifestRaw = File('web/manifest.json').readAsStringSync();
        final manifest = jsonDecode(manifestRaw) as Map<String, dynamic>;
        final indexHtml = File('web/index.html').readAsStringSync();

        expect(manifest['background_color'], equals('#0b0f19'));
        expect(manifest['theme_color'], equals('#0b0f19'));
        expect(
          indexHtml,
          contains('<meta name="theme-color" content="#0b0f19">'),
        );
        expect(
          indexHtml,
          contains('<meta name="color-scheme" content="dark">'),
        );
        expect(indexHtml, contains('color-scheme: dark;'));
      },
    );

    testWidgets(
      'RunAnalyzerApp sets MaterialApp.color to LabTheme.background so Flutter Web preserves dark #0b0f19 theme-color',
      (tester) async {
        final controller = await createController();
        await tester.pumpWidget(RunAnalyzerApp(controller: controller));
        await tester.pump();

        final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
        expect(app.color, equals(LabTheme.background));
      },
    );
  });
}
