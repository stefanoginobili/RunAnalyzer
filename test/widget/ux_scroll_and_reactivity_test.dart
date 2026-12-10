import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/split_tooltip_builder.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/common/metric_tooltip.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';

void main() {
  group('TASK-09 / TASK-10: UX Scroll Non-Blocking & Instant Reactivity Widget Tests', () {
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

    testWidgets('US-13: MetricTooltip overlay does NOT trap PointerScrollEvent during trackpad scroll', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final scrollController = ScrollController();

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              controller: scrollController,
              child: Column(
                children: [
                  const SizedBox(height: 50),
                  MetricTooltip(
                    title: 'Leg Stiffness',
                    formula: 'F_max / Delta_L',
                    explanation: 'Spring stiffness of the leg.',
                    child: Container(
                      key: const ValueKey('tooltip_target'),
                      width: 200,
                      height: 100,
                      color: Colors.blue,
                      child: const Text('Hover Me'),
                    ),
                  ),
                  const SizedBox(height: 1500), // Ensures scrollability
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final initialScroll = scrollController.offset;
      expect(initialScroll, equals(0.0));

      // 1. Move mouse pointer over the tooltip target — hover MUST NOT open tooltip
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      final targetCenter = tester.getCenter(find.byKey(const ValueKey('tooltip_target')));
      await gesture.moveTo(targetCenter);
      await tester.pumpAndSettle();

      expect(find.text('Leg Stiffness'), findsNothing);

      // 2. Dispatch a trackpad / mouse scroll event directly over the target
      final scrollLocation = targetCenter;
      final testPointer = TestPointer(1, PointerDeviceKind.mouse);
      testPointer.hover(scrollLocation);

      await tester.sendEventToBinding(
        testPointer.scroll(const Offset(0, 300)),
      );
      await tester.pumpAndSettle();

      // 3. Scroll offset MUST have increased cleanly without any hover overlay interference
      expect(scrollController.offset, greaterThan(initialScroll));

      // 4. Scroll back into view and verify clicking opens the unified bottom sheet cleanly
      scrollController.jumpTo(0.0);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tooltip_target')));
      await tester.pumpAndSettle();
      expect(find.text('Leg Stiffness'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('scientific_sheet_close_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Leg Stiffness'), findsNothing);
    });

    testWidgets('US-14: Live profile edit updates analysisRevision and triggers instant UI refresh', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      final initialRevision = controller.analysisRevision;
      expect(initialRevision, greaterThan(0));

      // Verify initial profile name is rendered
      expect(find.textContaining('Default Runner'), findsAtLeastNWidgets(1));

      // Modify profile live
      final currentProfile = controller.currentProfile;
      final updatedProfile = currentProfile.copyWith(name: 'Sprint 2 Pioneer Athlete');
      await controller.saveAndActivateProfile(updatedProfile);
      await tester.pumpAndSettle();

      // 1. analysisRevision has incremented
      expect(controller.analysisRevision, greaterThan(initialRevision));

      // 2. Dashboard UI immediately reflects new name without reload
      expect(find.textContaining('Sprint 2 Pioneer Athlete'), findsAtLeastNWidgets(1));
    });

    testWidgets('US-10: Language toggle instantly refreshes entire dashboard between EN and IT', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      // Starts in English
      expect(controller.locale, equals(AppLocale.en));
      expect(find.textContaining('BIOMECHANICAL & PHYSIOLOGICAL'), findsOneWidget);

      // Switch to Italian
      await controller.setLocale(AppLocale.it);
      await tester.pumpAndSettle();

      expect(controller.locale, equals(AppLocale.it));
      expect(find.textContaining('SALUTE BIOMECCANICA E FISIOLOGICA'), findsOneWidget);

      // Switch back to English
      await controller.setLocale(AppLocale.en);
      await tester.pumpAndSettle();

      expect(controller.locale, equals(AppLocale.en));
      expect(find.textContaining('BIOMECHANICAL & PHYSIOLOGICAL'), findsOneWidget);
    });

    testWidgets('US-11: Manual Run Type override and Reset to Auto updates UI and badges live', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      final act = controller.analyzedActivity!;
      // Auto detected as long run
      expect(act.autoDetectedRunType, equals(SessionRunType.longRun));
      expect(act.sessionRunType, equals(SessionRunType.longRun));
      expect(act.isRunTypeManualOverride, isFalse);

      // Verify auto-detected run type styles the dropdown green & matches Upload/Profile height
      final runTypeFinder = find.byKey(const ValueKey('run_type_dropdown_container'));
      final uploadFinder = find.byKey(const ValueKey('top_bar_upload_button'));
      final profileFinder = find.byKey(const ValueKey('profile_dropdown_container'));
      expect(runTypeFinder, findsOneWidget);
      expect(tester.getSize(runTypeFinder).height, equals(tester.getSize(uploadFinder).height));
      expect(tester.getSize(profileFinder).height, equals(tester.getSize(uploadFinder).height));

      final autoDeco =
          tester.widget<Container>(runTypeFinder).decoration as BoxDecoration;
      expect(autoDeco.border!.top.color, equals(LabTheme.optimalGreen.withOpacity(0.6)));

      // Override manually to intervalSpeed
      controller.setManualRunType(SessionRunType.intervalSpeed);
      await tester.pumpAndSettle();

      final updatedAct = controller.analyzedActivity!;
      expect(updatedAct.sessionRunType, equals(SessionRunType.intervalSpeed));
      expect(updatedAct.isRunTypeManualOverride, isTrue);

      // Verify manual override tints the dropdown container amber
      final manualDeco =
          tester.widget<Container>(runTypeFinder).decoration as BoxDecoration;
      expect(manualDeco.border!.top.color, equals(LabTheme.monitorAmber.withOpacity(0.6)));

      // Reset to Auto restores green styling
      controller.resetRunTypeToAuto();
      await tester.pumpAndSettle();

      final resetAct = controller.analyzedActivity!;
      expect(resetAct.sessionRunType, equals(SessionRunType.longRun));
      expect(resetAct.isRunTypeManualOverride, isFalse);
      final restoredDeco =
          tester.widget<Container>(runTypeFinder).decoration as BoxDecoration;
      expect(restoredDeco.border!.top.color, equals(LabTheme.optimalGreen.withOpacity(0.6)));
    });

    testWidgets('US-18: Dashboard renders uniform TierSectionHeaders for TIER 1 through TIER 4', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('TIER 1'), findsOneWidget);
      expect(find.text('TIER 2'), findsOneWidget);
      expect(find.text('TIER 3'), findsOneWidget);
      expect(find.text('TIER 4'), findsOneWidget);
    });

    testWidgets('US-16 & US-15: ScientificTooltipCard and MetricTooltip render at width 340 without overflow', (tester) async {
      final spec = SplitColumnTooltipSpec(
        columnIndex: 6,
        shortHeaderLabel: 'GCT',
        fullTitle: 'Ground Contact Time (t_c)',
        whatItIs: 'Duration in milliseconds that the foot remains in contact with the ground during stance phase.',
        runningImpact: 'Shorter GCT reflects greater leg stiffness and elastic energy return.',
        optimalRange: '🟢 Optimal: < 240 ms',
        monitorRange: '🟡 Monitor: 240 – 260 ms',
        actionNeededRange: '🔴 Action Needed: > 260 ms',
        calibrationDrivers: 'Body mass (70 kg), speed (3.50 m/s), SessionRunType: Long Run',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: Scaffold(
            body: Center(
              child: ScientificTooltipCard(
                spec: spec,
                locale: AppLocale.en,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cardFinder = find.byType(ScientificTooltipCard);
      expect(cardFinder, findsOneWidget);

      final renderBox = tester.renderObject<RenderBox>(cardFinder);
      expect(renderBox.size.width, equals(340.0));
      expect(tester.takeException(), isNull);
    });
  });
}
