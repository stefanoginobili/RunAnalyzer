import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/domain/models/activity_trim.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';

void main() {
  group('TASK-20: Sprint 4 Activity Trimming Widget & UX Tests', () {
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

    testWidgets('Auto-trimmed 25271317917.zip UX: FIT auto-trim pills, View Full <-> Re-Apply, Laps 2..8 & Chart 5 badges', (tester) async {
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

      // Panel & Banner checks
      expect(find.byKey(const ValueKey('activity_trim_panel')), findsOneWidget);
      expect(find.text('FIT Workout Auto-Trim'), findsOneWidget);
      expect(find.text('4x1600m Threshold'), findsAtLeastNWidgets(1));
      expect(find.text('Pace Target'), findsOneWidget);
      expect(find.byKey(const ValueKey('activity_banner_trim_pill')), findsOneWidget);
      expect(find.textContaining('7.91 / 12.10 km (65%)'), findsAtLeastNWidgets(1));
      expect(controller.activeRunType, equals(SessionRunType.tempoThreshold));

      // Chart 5 Adaptive Gate & Work-Bout Pa:Hr badges
      expect(find.text('Warm-Up Gate: 0 min (Already Trimmed)'), findsOneWidget);
      expect(find.text('Work-Bout Pa:Hr'), findsAtLeastNWidgets(1));

      // View Full Activity -> Apply Phase Trim roundtrip
      await tester.tap(find.byKey(const ValueKey('view_full_activity_btn')));
      await tester.pumpAndSettle();

      expect(controller.trimMode, equals(TrimMode.untrimmed));
      expect(controller.analyzedActivity!.isTrimmed, isFalse);
      expect(find.text('Untrimmed (Full Run)'), findsOneWidget);
      expect(find.byKey(const ValueKey('apply_phase_trim_btn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('apply_phase_trim_btn')));
      await tester.pumpAndSettle();

      expect(controller.trimMode, equals(TrimMode.autoExplicitFit));
      expect(controller.analyzedActivity!.isTrimmed, isTrue);

      // Tier 4 unified table shows FIT Laps (7) & Laps 2..8 directly
      expect(find.byKey(const ValueKey('tier4_lap_source_pill')), findsOneWidget);
      expect(find.text('FIT Laps (7)'), findsOneWidget);
      expect(find.text('Lap 2'), findsOneWidget);
      expect(find.text('Lap 8'), findsOneWidget);
      expect(find.text('Lap 1'), findsNothing);
      expect(find.text('Lap 9'), findsNothing);
      expect(find.text('0.00 – 1.60 km'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('24915433799.zip Heuristic Suggestion Banner: Apply Suggested Trim & Dismiss flows', (tester) async {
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

      // Initially untrimmed with visible Heuristic Suggestion Banner
      expect(controller.trimMode, equals(TrimMode.suggestedHeuristic));
      expect(controller.analyzedActivity!.isTrimmed, isFalse);
      expect(find.byKey(const ValueKey('heuristic_suggestion_banner')), findsOneWidget);
      expect(find.text('Estimated Warm-Up / Cool-Down Detected'), findsOneWidget);

      // Tap Apply Suggested Trim
      await tester.tap(find.byKey(const ValueKey('apply_suggested_trim_btn')));
      await tester.pumpAndSettle();

      expect(controller.trimMode, equals(TrimMode.appliedHeuristic));
      expect(controller.analyzedActivity!.isTrimmed, isTrue);
      expect(find.text('Suggested Trim Applied'), findsOneWidget);
      expect(find.byKey(const ValueKey('heuristic_suggestion_banner')), findsNothing);

      // Reset to full -> suggestion returns, then Dismiss hides it
      await tester.tap(find.byKey(const ValueKey('view_full_activity_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('heuristic_suggestion_banner')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('dismiss_suggested_trim_btn')));
      await tester.pumpAndSettle();
      expect(controller.trimMode, equals(TrimMode.untrimmed));
      expect(find.byKey(const ValueKey('heuristic_suggestion_banner')), findsNothing);
      expect(find.text('Untrimmed (Full Run)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('US-19: Untruncated Samples popup menu switches cleanly between 24915433799.zip and 25271317917.zip', (tester) async {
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

      expect(find.textContaining('24915433799'), findsAtLeastNWidgets(1));

      // Open Samples dropdown menu
      await tester.tap(find.byKey(const ValueKey('samples_menu_button')));
      await tester.pumpAndSettle();

      // Both full untruncated labels are rendered cleanly
      final longRunItem = find.text('Long Run — 28.9 km (24915433799.zip)');
      final thresholdItem = find.text('4x1600m Threshold — 12.1 km (25271317917.zip)');
      expect(longRunItem, findsOneWidget);
      expect(thresholdItem, findsOneWidget);

      // Tap 4x1600m Threshold fixture -> loads & auto-trims
      await tester.tap(thresholdItem);
      await tester.pumpAndSettle();

      expect(controller.rawActivity!.fileName, contains('25271317917'));
      expect(find.textContaining('25271317917'), findsAtLeastNWidgets(1));
      expect(controller.trimMode, equals(TrimMode.autoExplicitFit));
      expect(find.text('FIT Workout Auto-Trim'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Tier 4 Partial lap badge + pointer-transparent MetricTooltip does not block PointerScrollEvent (US-13)', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await createInitializedController(
        bytes: longRunZipBytes,
        fileName: '24915433799.zip',
        fixture: SampleFixtureId.longRun24915433799,
      );

      // Manual mid-lap trim: 3.40 km to 10.50 km -> Lap 4 & Lap 11 are Partial!
      controller.setManualTrimRange(3400.0, 10500.0);
      controller.toggleLapTable(true);

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Manual Trim'), findsOneWidget);
      expect(find.text('Lap 4'), findsOneWidget);
      expect(find.text('Partial'), findsAtLeastNWidgets(1));

      // Scroll down until Lap 4 & Partial badge are well inside viewport
      final partialBadgeFinder = find.text('Partial').first;
      await tester.ensureVisible(partialBadgeFinder);
      await tester.pumpAndSettle();

      // Hover mouse over Partial badge to open MetricTooltip overlay
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      final badgeCenter = tester.getCenter(partialBadgeFinder);
      await gesture.moveTo(badgeCenter);
      await tester.pumpAndSettle();

      expect(find.textContaining('Partial lap (trimmed at start):'), findsOneWidget);

      // Send PointerScrollEvent directly over the tooltip/badge -> Dashboard SingleChildScrollView must scroll!
      final scrollableState = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(SingleChildScrollView).first,
          matching: find.byType(Scrollable),
        ).first,
      );
      final beforeScroll = scrollableState.position.pixels;

      final scrollPointer = TestPointer(2, PointerDeviceKind.mouse);
      scrollPointer.hover(badgeCenter);
      await tester.sendEventToBinding(scrollPointer.scroll(const Offset(0, -250)));
      await tester.pumpAndSettle();

      expect(scrollableState.position.pixels, isNot(equals(beforeScroll)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Italian (IT) translation renders all Sprint 4 ActivityTrimPanel, Chart 5 & Partial-Lap labels', (tester) async {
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
      controller.toggleLapTable(true);

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Editor Taglio e Lap Attività'), findsOneWidget);
      expect(find.text('Taglio Auto Allenamento FIT'), findsOneWidget);
      expect(find.text('Target Passo'), findsOneWidget);
      expect(find.text('Mostra Intera Attività'), findsOneWidget);
      expect(find.text('Soglia Riscaldamento: 0 min (Già Escluso)'), findsOneWidget);
      expect(find.text('Pa:Hr Frazioni Attive'), findsAtLeastNWidgets(1));
      expect(find.text('Attivo'), findsAtLeastNWidgets(1));
      expect(find.text('Recupero'), findsAtLeastNWidgets(1));

      // Also verify Partial translates to 'Parziale'
      controller.setManualTrimRange(2500.0, 9000.0);
      await tester.pumpAndSettle();
      expect(find.text('Parziale'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);
    });
  });
}
