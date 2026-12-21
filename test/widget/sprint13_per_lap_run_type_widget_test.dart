import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/header/lap_editor/lap_phase_map_editor_modal.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/map_tile_provider.dart';

void main() {
  group('TASK-72: Sprint 13 Per-Lap Run Type & Hybrid Tier 1-4 Widget Tests', () {
    late Uint8List threshBytes;
    late Uint8List longBytes;

    setUpAll(() {
      threshBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    });

    Future<AppController> createController({
      required Uint8List bytes,
      required String fileName,
      SampleFixtureId? fixture,
      AppLocale locale = AppLocale.en,
    }) async {
      final ctrl = AppController(storage: InMemoryStorageAdapter());
      await ctrl.initialize(systemLanguageCode: locale.code);
      ctrl.ingestAndAnalyzeBytes(bytes, fileName, sampleFixture: fixture);
      if (ctrl.locale != locale) {
        await ctrl.setLocale(locale);
      }
      return ctrl;
    }

    Future<List<FlutterErrorDetails>> pumpDashboardWithErrors(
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

    Offset timelinePointForDistance(
      WidgetTester tester,
      double distanceM,
      double rawTotalM,
    ) {
      final topLaneRect =
          tester.getRect(find.byKey(const ValueKey('lap_editor_top_lane')));
      final clamped = (distanceM / rawTotalM).clamp(0.0, 1.0);
      return Offset(
        topLaneRect.left + 14.0 + (clamped * (topLaneRect.width - 28.0)),
        topLaneRect.center.dy,
      );
    }

    const viewports = <(String, Size)>[
      ('Mobile Portrait 375x812', Size(375, 812)),
      ('Mobile Landscape 812x375', Size(812, 375)),
      ('Tablet 768x1024', Size(768, 1024)),
      ('Desktop 1440x900', Size(1440, 900)),
    ];

    testWidgets(
      '4-Viewport Zero-Overflow Sweep (EN & IT): Per-Lap Auto-Activated Dashboard, TYPE Column & Modal/Sheet',
      (tester) async {
        for (final locale in [AppLocale.en, AppLocale.it]) {
          final s = AppStrings.of(locale);
          for (final (label, size) in viewports) {
            final ctrl = await createController(
              bytes: threshBytes,
              fileName: '25271317917.zip',
              fixture: SampleFixtureId.threshold4x1600m25271317917,
              locale: locale,
            );
            ctrl.selectAllLaps();

            final errors = await pumpDashboardWithErrors(
              tester,
              viewport: size,
              controller: ctrl,
            );
            expect(
              errors,
              isEmpty,
              reason: 'Dashboard overflow at $label (${locale.code}): $errors',
            );

            // Header shows Cyan Per-Lap mode pill & mix pill on summary bar
            expect(ctrl.isPerLapRunTypeMode, isTrue);
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('run_type_dropdown_container')),
                matching: find.byIcon(Icons.layers),
              ),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('lap_summary_per_lap_mix_pill')),
              findsOneWidget,
            );

            // Expand Tier 4 table to confirm conditional TYPE / TIPO column & badges render cleanly
            ctrl.setExpandedTier(DashboardTier.tier4);
            await tester.pumpAndSettle();
            final tableFinder = find.byKey(const ValueKey('tier4_lap_run_type_pill_2'));
            await tester.scrollUntilVisible(
              tableFinder,
              320,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            expect(find.text(s.tier4ColRunType), findsWidgets);
            expect(find.byKey(const ValueKey('tier4_lap_run_type_pill_5')), findsOneWidget);
          }
        }
      },
    );

    testWidgets(
      'Interactive Flows: 7-Option Dropdown, Lap Editor Stepper & Non-Destructive Override + Inspector + Chart 1',
      (tester) async {
        final ctrl = await createController(
          bytes: threshBytes,
          fileName: '25271317917.zip',
          fixture: SampleFixtureId.threshold4x1600m25271317917,
          locale: AppLocale.en,
        );
        await pumpDashboardWithErrors(
          tester,
          viewport: const Size(1440, 900),
          controller: ctrl,
        );

        // 1. Default Active-Only is singleSession; no TYPE column & no mix pill
        expect(ctrl.isPerLapRunTypeMode, isFalse);
        expect(find.byKey(const ValueKey('lap_summary_per_lap_mix_pill')), findsNothing);
        expect(find.text('TYPE'), findsNothing);

        // 2. Tap All Laps -> auto-activates Per-Lap Run Type
        await tester.tap(find.byKey(const ValueKey('phase_filter_all_laps_btn')));
        await tester.pumpAndSettle();
        expect(ctrl.isPerLapRunTypeMode, isTrue);
        expect(find.byKey(const ValueKey('lap_summary_per_lap_mix_pill')), findsOneWidget);

        // Expand Tier 2 Chart 1 & verify live scrub readout appends short run-type code
        ctrl.setExpandedTier(DashboardTier.tier2);
        await tester.pumpAndSettle();
        final chartCoordFinder =
            find.byKey(const ValueKey('chart1_crosshair_coord'));
        await tester.scrollUntilVisible(
          chartCoordFinder,
          280,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        ctrl.setHoveredIndex(
          (ctrl.analyzedActivity!.activeSamples.length * 0.28).round(),
        );
        await tester.pumpAndSettle();
        final coordText =
            tester.widget<Text>(chartCoordFinder).data!;
        expect(coordText, contains('Lap '));
        expect(coordText, contains('•'));

        // Expand Tier 4 & verify conditional TYPE column is mounted
        ctrl.setExpandedTier(DashboardTier.tier4);
        await tester.pumpAndSettle();
        final tier4Pill2 = find.byKey(const ValueKey('tier4_lap_run_type_pill_2'));
        await tester.scrollUntilVisible(
          tier4Pill2,
          360,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('TYPE'), findsWidgets);

        // Scroll back to top header before opening dropdown & Lap Editor modal
        final mainScroll = tester.widget<Scrollable>(find.byType(Scrollable).first);
        final headerDropdown =
            find.byKey(const ValueKey('run_type_dropdown_container'));
        await tester.ensureVisible(headerDropdown);
        await tester.pumpAndSettle();
        if (mainScroll.controller != null) {
          mainScroll.controller!.jumpTo(0.0);
          await tester.pumpAndSettle();
        }

        // 3. Header 7-Option Dropdown shows Per-Lap (Auto) + all 6 SessionRunTypes
        await tester.tap(headerDropdown);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('run_type_option_per_lap')), findsWidgets);
        for (final rt in SessionRunType.values) {
          expect(find.byKey(ValueKey('run_type_option_${rt.id}')), findsWidgets);
        }
        // Switch manually to Marathon Steady, verify TYPE hides cleanly, then back to Per-Lap
        await tester.tap(
          find.byKey(ValueKey('run_type_option_${SessionRunType.marathonSteady.id}')).last,
        );
        await tester.pumpAndSettle();
        expect(ctrl.isPerLapRunTypeMode, isFalse);
        expect(find.text('TYPE'), findsNothing);

        await tester.tap(headerDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('run_type_option_per_lap')).last);
        await tester.pumpAndSettle();
        expect(ctrl.isPerLapRunTypeMode, isTrue);

        // 4. Open Lap Editor Modal, tap Lap 3, step Next -> Lap 4, set manual override on Lap 4, Apply
        await tester.tap(find.byKey(const ValueKey('open_lap_editor_modal_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(LapPhaseMapEditorModal), findsOneWidget);

        final laps = ctrl.analyzedActivity!.editableLaps;
        final totalM = ctrl.analyzedActivity!.rawTotalDistanceM;
        final lap3Mid = (laps[2].startDistanceM + laps[2].endDistanceM) / 2.0;
        await tester.tapAt(timelinePointForDistance(tester, lap3Mid, totalM));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('lap_sheet_run_type_dropdown')), findsOneWidget);
        expect(find.byKey(const ValueKey('lap_sheet_lap_counter')), findsOneWidget);
        expect(
          tester.widget<Text>(find.byKey(const ValueKey('lap_sheet_lap_counter'))).data,
          equals('3 / 10'),
        );

        await tester.tap(find.byKey(const ValueKey('lap_sheet_next_lap_btn')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.byKey(const ValueKey('lap_sheet_lap_counter'))).data,
          equals('4 / 10'),
        );

        await tester.tap(find.byKey(const ValueKey('lap_sheet_run_type_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(SessionRunType.recovery.label(AppLocale.en)).last,
        );
        await tester.pumpAndSettle();

        // Close bottom sheet & confirm Reset Lap Types button is visible in modal
        await tester.tap(find.byKey(const ValueKey('lap_action_sheet_close_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('lap_modal_reset_run_types_btn')), findsOneWidget);

        // Apply draft -> commits Amber override on L4 in Tier 4
        await tester.tap(find.byKey(const ValueKey('lap_modal_apply_btn')));
        await tester.pumpAndSettle();
        expect(ctrl.analyzedActivity!.editableLaps[3].manualRunType, equals(SessionRunType.recovery));

        // 5. Tap Lap 5 row in Tier 4 -> Lap Inspector opens with Lap Target badge & CR bracket
        final row5 = find.byKey(const ValueKey('tier4_lap_row_frozen_5'));
        await tester.scrollUntilVisible(
          row5,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(row5);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('lap_inspector_run_type_pill')), findsOneWidget);
        expect(
          ctrl.inspectedLapData!.paceTargetBracket.runType,
          equals(SessionRunType.recovery),
        );

        // 6. Long Run guard stays singleSession visually in header
        final longCtrl = await createController(
          bytes: longBytes,
          fileName: '24915433799.zip',
          fixture: SampleFixtureId.longRun24915433799,
        );
        await pumpDashboardWithErrors(
          tester,
          viewport: const Size(1440, 900),
          controller: longCtrl,
        );
        expect(longCtrl.isPerLapRunTypeMode, isFalse);
        expect(longCtrl.analyzedActivity!.healthScores.overallScore, equals(84));
      },
    );
  });
}
