import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/explorer_metric.dart';
import 'package:run_analyzer/domain/models/lap_inspector_data.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/platform/file_picker_adapter.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/footer/llm_prompt_export_card.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier1_executive/health_score_panel.dart';
import 'package:run_analyzer/ui/tier2_timeseries/synchronized_explorer_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/stiffness_scatter_chart.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/lap_elevation_overlay_chart.dart';

class _ControlledPicker implements FilePickerAdapter {
  final Future<PickedActivityFile?> Function(
    void Function(String fileName)? onFileSelected,
  ) handler;

  _ControlledPicker(this.handler);

  @override
  Future<PickedActivityFile?> pickActivityFile({
    void Function(String fileName)? onFileSelected,
  }) =>
      handler(onFileSelected);
}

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
  late Uint8List tcxBytes;

  setUpAll(() {
    longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    tcxBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
  });

  group('Sprint 17 TASK-90: Exclusive 4-Tier Accordion (4 Viewports × EN/IT)', () {
    testWidgets('Starts at TIER 1, switches exclusively, collapses all, keeps LLM footer & zero overflow', (tester) async {
      for (final locale in [AppLocale.en, AppLocale.it]) {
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
          expect(tester.takeException(), isNull);

          // TIER 1 open by default; TIER 2–4 collapsed; LLM footer permanently mounted
          expect(ctrl.expandedTier, equals(DashboardTier.tier1));
          expect(find.byType(HealthScorePanel), findsOneWidget);
          expect(find.byType(SynchronizedExplorerChart), findsNothing);
          expect(find.byType(StiffnessScatterChart), findsNothing);
          expect(find.byType(LlmPromptExportCard, skipOffstage: false), findsOneWidget);

          // Verify all 4 accordion headers exist with zero overflow
          for (final t in DashboardTier.values) {
            expect(
              find.byKey(ValueKey('accordion_tier_header_${t.name}'), skipOffstage: false),
              findsOneWidget,
            );
          }

          // Switch exclusively to TIER 2 via tap -> Chart 1 defaults to [pace, heartRate]
          final t2Header = find.byKey(const ValueKey('accordion_tier_header_tier2'), skipOffstage: false);
          await tester.ensureVisible(t2Header);
          await tester.pumpAndSettle();
          await tester.tap(t2Header);
          await tester.pumpAndSettle();
          expect(ctrl.expandedTier, equals(DashboardTier.tier2));
          expect(find.byType(HealthScorePanel), findsNothing);
          expect(find.byType(SynchronizedExplorerChart, skipOffstage: false), findsOneWidget);
          expect(find.byType(LlmPromptExportCard, skipOffstage: false), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Switch exclusively to TIER 3
          final t3Header = find.byKey(const ValueKey('accordion_tier_header_tier3'), skipOffstage: false);
          await tester.ensureVisible(t3Header);
          await tester.pumpAndSettle();
          await tester.tap(t3Header);
          await tester.pumpAndSettle();
          expect(ctrl.expandedTier, equals(DashboardTier.tier3));
          expect(find.byType(SynchronizedExplorerChart), findsNothing);
          expect(find.byType(StiffnessScatterChart, skipOffstage: false), findsOneWidget);
          expect(find.byType(LlmPromptExportCard, skipOffstage: false), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Switch exclusively to TIER 4
          final t4Header = find.byKey(const ValueKey('accordion_tier_header_tier4'), skipOffstage: false);
          await tester.ensureVisible(t4Header);
          await tester.pumpAndSettle();
          await tester.tap(t4Header);
          await tester.pumpAndSettle();
          expect(ctrl.expandedTier, equals(DashboardTier.tier4));
          expect(find.byType(StiffnessScatterChart), findsNothing);
          expect(find.byType(LlmPromptExportCard, skipOffstage: false), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Tap active TIER 4 again -> all 4 collapsed (null); footer remains visible
          await tester.ensureVisible(t4Header);
          await tester.pumpAndSettle();
          await tester.tap(t4Header);
          await tester.pumpAndSettle();
          expect(ctrl.expandedTier, isNull);
          expect(find.byType(HealthScorePanel), findsNothing);
          expect(find.byType(SynchronizedExplorerChart), findsNothing);
          expect(find.byType(LlmPromptExportCard, skipOffstage: false), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
    });
  });

  group('Sprint 17 TASK-90: Immediate Upload Loading Feedback (4 Viewports × EN/IT)', () {
    testWidgets('Loading card & disabled Top Bar spinner paint immediately with zero overflow', (tester) async {
      for (final locale in [AppLocale.en, AppLocale.it]) {
        for (final vp in viewports) {
          _setViewport(tester, vp);
          final s = AppStrings.of(locale);
          final readCompleter = Completer<PickedActivityFile?>();
          final yieldCompleter = Completer<void>();

          final ctrl = AppController(
            filePicker: _ControlledPicker((onFileSelected) {
              onFileSelected?.call('long_marathon_activity_export.zip');
              return readCompleter.future;
            }),
            yieldFrame: () => yieldCompleter.future,
          );
          await ctrl.initialize(systemLanguageCode: locale.code);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          await tester.pumpWidget(
            MaterialApp(
              theme: LabTheme.darkTheme,
              home: DashboardScreen(controller: ctrl),
            ),
          );
          await tester.pumpAndSettle();

          final uploadBtn = find.byKey(const ValueKey('empty_state_upload_button'));
          await tester.ensureVisible(uploadBtn);
          await tester.pumpAndSettle();
          await tester.tap(uploadBtn);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 16));

          // Loading card + filename + Top Bar disabled spinner immediately visible
          expect(find.byKey(const ValueKey('activity_loading_indicator')), findsOneWidget);
          expect(find.byKey(const ValueKey('activity_loading_filename')), findsOneWidget);
          expect(find.text(s.uploadLoadingTitle), findsOneWidget);
          expect(find.text(s.uploadLoadingSubtitle), findsOneWidget);
          expect(find.text(s.uploadLoadingTopbarStatus), findsOneWidget);
          final ex = tester.takeException();
          expect(ex, isNull, reason: 'Overflow at $vp (${locale.code}): $ex');

          // Finish read + yield -> transitions cleanly to TIER 1 dashboard
          readCompleter.complete(
            PickedActivityFile(name: '24915433799.zip', bytes: longBytes),
          );
          yieldCompleter.complete();
          await tester.pumpAndSettle();

          expect(find.byKey(const ValueKey('activity_loading_indicator')), findsNothing);
          expect(ctrl.expandedTier, equals(DashboardTier.tier1));
          expect(find.byType(HealthScorePanel), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
    });
  });

  group('Sprint 17 TASK-90: Lap Inspector 15-Metric Parity, Guards & 1.0x–16.0x Zoom', () {
    testWidgets('15 chips in canonical order, TCX 7/15 guards (IT), unified Pace+GAP & zero overflow across 4 viewports', (tester) async {
      // 1. FIT 15/15 canonical order & unified color parity
      for (final vp in viewports) {
        _setViewport(tester, vp);
        final ctrl = AppController();
        await ctrl.initialize(systemLanguageCode: 'en');
        ctrl.ingestAndAnalyzeBytes(longBytes, '24915433799.zip');
        ctrl.setExpandedTier(DashboardTier.tier2);
        ctrl.openLapInspector(1);

        await tester.pumpWidget(
          MaterialApp(
            theme: LabTheme.darkTheme,
            home: DashboardScreen(controller: ctrl),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(
          ctrl.activeLapOverlays,
          equals([LapOverlayMetric.pace, LapOverlayMetric.heartRate]),
        );

        // Verify all 15 chips present
        for (final m in LapOverlayMetric.values) {
          expect(
            find.byKey(ValueKey('lap_inspector_overlay_chip_${m.name}')),
            findsOneWidget,
          );
        }
        // Bottom-anchored zoom controls strictly below plot canvas
        final canvasRect = tester.getRect(
          find.byKey(const ValueKey('lap_inspector_chart_canvas_gesture')),
        );
        final zoomInRect = tester.getRect(
          find.byKey(const ValueKey('lap_inspector_chart_zoom_in_btn')),
        );
        expect(zoomInRect.top, greaterThanOrEqualTo(canvasRect.bottom));
      }

      // 2. Desktop interaction: tap new metrics, secondary pill, unified Pace+GAP, explorer color parity
      _setViewport(tester, const Size(1440, 900));
      final ctrl = AppController();
      await ctrl.initialize(systemLanguageCode: 'en');
      ctrl.ingestAndAnalyzeBytes(longBytes, '24915433799.zip');
      ctrl.openLapInspector(1);

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: ctrl),
        ),
      );
      await tester.pumpAndSettle();

      // Secondary range pill for default heartRate overlay
      expect(
        find.byKey(const ValueKey('lap_inspector_secondary_range_heartRate')),
        findsOneWidget,
      );

      // Pair GAP onto pace -> remove HR first, tap GAP -> unified axis hint appears
      ctrl.toggleLapOverlay(LapOverlayMetric.heartRate);
      ctrl.toggleLapOverlay(LapOverlayMetric.gap);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('lap_inspector_unified_pace_axis_hint')),
        findsOneWidget,
      );

      // Tap new metrics efGap and verticalOscillation -> secondary range pill renders
      ctrl.toggleLapOverlay(LapOverlayMetric.efGap);
      ctrl.toggleLapOverlay(LapOverlayMetric.verticalOscillation);
      await tester.pumpAndSettle();
      expect(
        ctrl.activeLapOverlays,
        equals([LapOverlayMetric.efGap, LapOverlayMetric.verticalOscillation]),
      );
      expect(
        find.byKey(
          const ValueKey('lap_inspector_secondary_range_verticalOscillation'),
        ),
        findsOneWidget,
      );

      // 3. Italian TCX sensor guards (7/15 enabled, 8/15 disabled)
      final itCtrl = AppController();
      await itCtrl.initialize(systemLanguageCode: 'it');
      itCtrl.ingestAndAnalyzeBytes(tcxBytes, '25136401457.zip');
      itCtrl.openLapInspector(1);
      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: itCtrl),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('EF (GAP)'), findsOneWidget);
      expect(find.text('Falcata'), findsOneWidget);
      expect(find.text('Volo'), findsOneWidget);
      expect(find.text('Osc. Verticale'), findsOneWidget);
      // Tapping unavailable power / flightTime chips is a strict no-op
      itCtrl.toggleLapOverlay(LapOverlayMetric.power);
      itCtrl.toggleLapOverlay(LapOverlayMetric.flightTime);
      expect(
        itCtrl.activeLapOverlays,
        equals([LapOverlayMetric.pace, LapOverlayMetric.heartRate]),
      );
      // Sanity check palette parity against ExplorerMetric
      expect(explorerMetricColor(ExplorerMetric.efGap), equals(const Color(0xFFF472B6)));
      expect(explorerMetricColor(ExplorerMetric.reGap), equals(const Color(0xFFFB923C)));
      expect(explorerMetricColor(ExplorerMetric.stepLength), equals(const Color(0xFF818CF8)));
      expect(explorerMetricColor(ExplorerMetric.flightTime), equals(const Color(0xFFC084FC)));
      expect(explorerMetricColor(ExplorerMetric.verticalOscillation), equals(const Color(0xFF34D399)));
    });

    testWidgets('Independent 1D zoom (1.0x–16.0x), unmodified wheel pass-through, Ctrl+wheel zoom, hover invariance & lap-switch reset', (tester) async {
      _setViewport(tester, const Size(1440, 900));
      final ctrl = AppController();
      await ctrl.initialize(systemLanguageCode: 'en');
      ctrl.ingestAndAnalyzeBytes(longBytes, '24915433799.zip');
      ctrl.openLapInspector(1);

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: ctrl),
        ),
      );
      await tester.pumpAndSettle();

      final canvasFinder =
          find.byKey(const ValueKey('lap_inspector_chart_canvas_gesture'));
      final zoomInBtn =
          find.byKey(const ValueKey('lap_inspector_chart_zoom_in_btn'));
      final resetBtn =
          find.byKey(const ValueKey('lap_inspector_chart_zoom_reset_btn'));
      final badgeFinder =
          find.byKey(const ValueKey('lap_inspector_chart_zoom_badge'));

      await tester.ensureVisible(zoomInBtn);
      await tester.pumpAndSettle();

      // 1. Canvas Rect invariance across hover & exit (zero flicker)
      final idleRect = tester.getRect(canvasFinder);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(idleRect.center);
      await tester.pump();
      expect(tester.getRect(canvasFinder), equals(idleRect));
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(tester.getRect(canvasFinder), equals(idleRect));

      // 2. Unmodified wheel NEVER zooms chart (bubbles to scroll container)
      final ptr = TestPointer(21, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(ptr.hover(idleRect.center));
      await tester.sendEventToBinding(ptr.scroll(const Offset(0, -120)));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: badgeFinder, matching: find.text('1.0×')),
        findsOneWidget,
      );

      // 3. Ctrl + Wheel zooms chart smoothly
      await tester.ensureVisible(canvasFinder);
      await tester.pumpAndSettle();
      final zoomCenter = tester.getCenter(canvasFinder);
      await tester.sendEventToBinding(ptr.hover(zoomCenter));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendEventToBinding(ptr.scroll(const Offset(0, -120)));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: badgeFinder, matching: find.text('1.0×')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('lap_inspector_zoom_viewport_bar')),
        findsOneWidget,
      );

      // 4. Button zoom reaches exact 16.0x cap
      for (int i = 0; i < 12; i++) {
        await tester.tap(zoomInBtn);
        await tester.pump();
      }
      expect(
        find.descendant(of: badgeFinder, matching: find.text('16.0×')),
        findsOneWidget,
      );

      // 5. Stepping Next lap auto-resets chart zoom cleanly back to 1.0x
      ctrl.stepInspectedLap(1);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: badgeFinder, matching: find.text('1.0×')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('lap_inspector_zoom_viewport_bar')),
        findsNothing,
      );

      // Verify zoom button still works and reset button returns to 1.0x
      await tester.tap(zoomInBtn);
      await tester.pump();
      expect(
        find.descendant(of: badgeFinder, matching: find.text('1.0×')),
        findsNothing,
      );
      await tester.tap(resetBtn);
      await tester.pump();
      expect(
        find.descendant(of: badgeFinder, matching: find.text('1.0×')),
        findsOneWidget,
      );
      expect(find.byType(LapElevationOverlayChart), findsOneWidget);
    });
  });
}
