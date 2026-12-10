import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/lap_inspector_data.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/chart_reading_guide_builder.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/common/metric_tooltip.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier1_executive/kpi_cards_grid.dart';
import 'package:run_analyzer/ui/tier3_correlations/aerobic_decoupling_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/fatigue_drift_radar_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/gait_duty_ribbon_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/gct_asymmetry_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/pace_bucket_profile_chart.dart';
import 'package:run_analyzer/ui/tier3_correlations/stiffness_scatter_chart.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/lap_elevation_overlay_chart.dart';

void main() {
  late Uint8List fullRdZipBytes;
  late Uint8List tcxNoRdZipBytes;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    fullRdZipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    tcxNoRdZipBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
  });

  Future<AppController> loadActivity({
    required Uint8List bytes,
    required String fileName,
    AppLocale locale = AppLocale.en,
  }) async {
    final ctrl = AppController(storage: InMemoryStorageAdapter());
    await ctrl.initialize(systemLanguageCode: locale.code);
    ctrl.ingestAndAnalyzeBytes(bytes, fileName);
    return ctrl;
  }

  Future<List<FlutterErrorDetails>> pumpSurface(
    WidgetTester tester, {
    required Size viewport,
    required Widget child,
  }) async {
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final captured = <FlutterErrorDetails>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final msg = details.exceptionAsString();
      if (msg.contains('overflowed') || msg.contains('RenderFlex')) {
        captured.add(details);
      } else {
        prevOnError?.call(details);
      }
    };

    try {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: LabTheme.darkTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: child,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    } finally {
      FlutterError.onError = prevOnError;
    }
    return captured;
  }

  group('KPI Cards Unavailable Chip Full-Visibility (EN & IT)', () {
    testWidgets(
      'Renders full untruncated Running Dynamics chip text across Desktop, Tablet, and Mobile in EN and IT',
      (tester) async {
        const viewports = [
          Size(1440, 900),
          Size(768, 1024),
          Size(375, 812),
        ];

        for (final locale in [AppLocale.en, AppLocale.it]) {
          final ctrl = await loadActivity(
            bytes: tcxNoRdZipBytes,
            fileName: '25136401457.zip',
            locale: locale,
          );
          final s = AppStrings.of(locale);

          for (final vp in viewports) {
            final errors = await pumpSurface(
              tester,
              viewport: vp,
              child: KpiCardsGrid(
                activity: ctrl.analyzedActivity!,
                locale: locale,
              ),
            );
            expect(
              errors,
              isEmpty,
              reason: 'Overflow at $vp (${locale.code}): $errors',
            );

            final chipTextFinder = find.text(s.telemetryRequiresRd);
            expect(chipTextFinder, findsWidgets);

            for (final element in chipTextFinder.evaluate()) {
              final textWidget = element.widget as Text;
              expect(
                textWidget.overflow,
                isNot(TextOverflow.ellipsis),
                reason: 'Chip text must not ellipsize at $vp (${locale.code})',
              );
              expect(
                textWidget.maxLines,
                isNull,
                reason: 'Chip text must allow wrapping at $vp (${locale.code})',
              );
              expect(textWidget.softWrap, isTrue);
            }
          }
        }
      },
    );
  });

  group('Tier 3 Interactive Hover & Touch Readouts', () {
    testWidgets(
      'All 6 Tier 3 charts update live readout on desktop mouse hover and clear on mouse exit',
      (tester) async {
        final ctrl = await loadActivity(
          bytes: fullRdZipBytes,
          fileName: '24915433799.zip',
          locale: AppLocale.en,
        );
        final act = ctrl.analyzedActivity!;

        final charts = <(String id, Widget widget)>[
          ('chart2', StiffnessScatterChart(activity: act, locale: AppLocale.en)),
          ('chart3', GaitDutyRibbonChart(activity: act, locale: AppLocale.en)),
          ('chart4', GctAsymmetryChart(activity: act, locale: AppLocale.en)),
          ('chart5', AerobicDecouplingChart(activity: act, locale: AppLocale.en)),
          ('chart6', PaceBucketProfileChart(activity: act, locale: AppLocale.en)),
          ('chart7a', FatigueDriftRadarChart(activity: act, locale: AppLocale.en)),
        ];

        final gesture = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);

        for (final (id, chartWidget) in charts) {
          final errors = await pumpSurface(
            tester,
            viewport: const Size(1280, 900),
            child: chartWidget,
          );
          expect(errors, isEmpty, reason: 'Overflow on $id');

          final readoutFinder = find.byKey(ValueKey('${id}_hover_readout'));
          expect(readoutFinder, findsOneWidget);
          expect(find.byKey(ValueKey('${id}_readout_primary')), findsNothing);
          final idleHeight = tester.getSize(readoutFinder).height;

          final area = find.byKey(ValueKey('${id}_touch_scrub_area'));
          expect(area, findsOneWidget);
          final rect = tester.getRect(area);

          await gesture.moveTo(rect.center);
          await tester.pump();
          expect(
            find.byKey(ValueKey('${id}_readout_primary')),
            findsOneWidget,
            reason: '$id should show live readout on mouse hover',
          );
          expect(
            tester.getSize(readoutFinder).height,
            equals(idleHeight),
            reason: '$id readout bar height must stay constant on hover (no flicker)',
          );

          await gesture.moveTo(const Offset(1, 1));
          await tester.pump();
          expect(
            find.byKey(ValueKey('${id}_readout_primary')),
            findsNothing,
            reason: '$id should clear readout when mouse exits on desktop',
          );
        }
      },
    );

    testWidgets(
      'All 6 Tier 3 charts update live readout on mobile touch tap (IT locale) with zero overflow',
      (tester) async {
        final ctrl = await loadActivity(
          bytes: fullRdZipBytes,
          fileName: '24915433799.zip',
          locale: AppLocale.it,
        );
        final act = ctrl.analyzedActivity!;

        final charts = <(String id, Widget widget)>[
          ('chart2', StiffnessScatterChart(activity: act, locale: AppLocale.it)),
          ('chart3', GaitDutyRibbonChart(activity: act, locale: AppLocale.it)),
          ('chart4', GctAsymmetryChart(activity: act, locale: AppLocale.it)),
          ('chart5', AerobicDecouplingChart(activity: act, locale: AppLocale.it)),
          ('chart6', PaceBucketProfileChart(activity: act, locale: AppLocale.it)),
          ('chart7a', FatigueDriftRadarChart(activity: act, locale: AppLocale.it)),
        ];

        for (final (id, chartWidget) in charts) {
          final errors = await pumpSurface(
            tester,
            viewport: const Size(375, 812),
            child: chartWidget,
          );
          expect(errors, isEmpty, reason: 'Mobile overflow on $id');

          final area = find.byKey(ValueKey('${id}_touch_scrub_area'));
          expect(area, findsOneWidget);
          final rect = tester.getRect(area);
          // Clamp tap X inside the 375px viewport in case the chart is horizontally scrollable
          final tapPoint = Offset(
            rect.center.dx.clamp(rect.left + 24.0, 340.0),
            rect.center.dy,
          );

          await tester.tapAt(tapPoint);
          await tester.pump();

          expect(
            find.byKey(ValueKey('${id}_readout_primary')),
            findsOneWidget,
            reason: '$id should show live readout on mobile tap',
          );
        }
      },
    );
  });

  group('ChartInfoTooltip ("How to read") Viewport Clamping & Symbol Legend', () {
    testWidgets(
      'Clamps strictly inside viewport from all 4 corners on standard and short screens, and displays symbol legend',
      (tester) async {
        const builder = ChartReadingGuideBuilder();
        final guideIt = builder.buildGuide(
          chartId: 'chart7a_radar',
          profile: RunnerProfile.defaultReferenceProfile(),
          runType: SessionRunType.longRun,
          locale: AppLocale.it,
        );

        const viewports = [
          Size(1280, 800),
          Size(1024, 520), // Short laptop screen
          Size(640, 420), // Very small screen
        ];
        const alignments = [
          Alignment.topRight,
          Alignment.bottomRight,
          Alignment.topLeft,
          Alignment.bottomLeft,
        ];

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);

        for (final vp in viewports) {
          tester.view.physicalSize = vp;
          tester.view.devicePixelRatio = 1.0;

          for (final align in alignments) {
            final captured = <FlutterErrorDetails>[];
            final prevOnError = FlutterError.onError;
            FlutterError.onError = (details) {
              final msg = details.exceptionAsString();
              if (msg.contains('overflowed') || msg.contains('RenderFlex')) {
                captured.add(details);
              } else {
                prevOnError?.call(details);
              }
            };

            try {
              await tester.pumpWidget(
                MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: LabTheme.darkTheme,
                  home: Scaffold(
                    body: Align(
                      alignment: align,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: ChartInfoTooltip(
                          spec: guideIt,
                          locale: AppLocale.it,
                        ),
                      ),
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();

              final badgeCenter = tester.getCenter(find.text('Come leggere'));
              await mouse.moveTo(badgeCenter);
              await tester.pumpAndSettle();

              final popoverFinder = find.byKey(
                const ValueKey('chart_reading_guide_popover_chart7a_radar'),
              );
              expect(popoverFinder, findsOneWidget);
              expect(find.text('4. LEGENDA SIGLE E SIMBOLI'), findsOneWidget);
              expect(find.text('BFDI'), findsOneWidget);
              expect(find.text('ΔVR'), findsOneWidget);

              final rect = tester.getRect(popoverFinder);
              expect(
                rect.left,
                greaterThanOrEqualTo(11.5),
                reason: 'Left edge clipped at $vp / $align: $rect',
              );
              expect(
                rect.right,
                lessThanOrEqualTo(vp.width - 11.5),
                reason: 'Right edge clipped at $vp / $align: $rect',
              );
              expect(
                rect.top,
                greaterThanOrEqualTo(11.5),
                reason: 'Top edge clipped at $vp / $align: $rect',
              );
              expect(
                rect.bottom,
                lessThanOrEqualTo(vp.height - 11.5),
                reason: 'Bottom edge clipped at $vp / $align: $rect',
              );
              expect(
                captured,
                isEmpty,
                reason: 'Overflow at $vp / $align: $captured',
              );

              // Move mouse away before next iteration
              await mouse.moveTo(Offset(vp.width / 2, vp.height / 2));
              await tester.pumpAndSettle();
            } finally {
              FlutterError.onError = prevOnError;
            }
          }
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    testWidgets(
      'Clicking "Come leggere" opens scrollable full guide sheet on both Desktop and Mobile',
      (tester) async {
        const builder = ChartReadingGuideBuilder();
        final guideIt = builder.buildGuide(
          chartId: 'chart7a_radar',
          profile: RunnerProfile.defaultReferenceProfile(),
          runType: SessionRunType.longRun,
          locale: AppLocale.it,
        );

        for (final vp in [const Size(1280, 620), const Size(375, 667)]) {
          final errors = await pumpSurface(
            tester,
            viewport: vp,
            child: Align(
              alignment: Alignment.topRight,
              child: ChartInfoTooltip(
                spec: guideIt,
                locale: AppLocale.it,
              ),
            ),
          );
          expect(errors, isEmpty);

          await tester.tap(find.text('Come leggere'));
          await tester.pumpAndSettle();

          expect(find.byKey(const ValueKey('scientific_sheet_close_btn')), findsOneWidget);
          expect(find.text('4. LEGENDA SIGLE E SIMBOLI'), findsOneWidget);
          expect(find.text('BFDI'), findsOneWidget);
          expect(find.text('ΔVR'), findsOneWidget);

          await tester.tap(find.byKey(const ValueKey('scientific_sheet_close_btn')));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('scientific_sheet_close_btn')), findsNothing);
        }
      },
    );
  });

  group('LapElevationOverlayChart Scrub Bar Zero-Flicker Height Consistency', () {
    testWidgets(
      'Keeps identical readout strip height between idle and hovered states in EN and IT across drawer widths',
      (tester) async {
        for (final locale in [AppLocale.en, AppLocale.it]) {
          final ctrl = await loadActivity(
            bytes: fullRdZipBytes,
            fileName: '24915433799.zip',
            locale: locale,
          );
          ctrl.openLapInspector(1);
          // Test with max-2 overlays active (e.g. default + Pace/GAP)
          ctrl.toggleLapOverlay(LapOverlayMetric.paceGap);
          final data = ctrl.inspectedLapData!;

          for (final width in [440.0, 520.0, 375.0]) {
            final scrub = ValueNotifier<double?>(null);
            addTearDown(scrub.dispose);

            final errors = await pumpSurface(
              tester,
              viewport: Size(width, 812),
              child: LapElevationOverlayChart(
                controller: ctrl,
                data: data,
                scrubFraction: scrub,
              ),
            );
            expect(errors, isEmpty);

            final barFinder = find.byKey(const ValueKey('lap_inspector_scrub_readout'));
            expect(barFinder, findsOneWidget);
            final idleHeight = tester.getSize(barFinder).height;

            scrub.value = 0.45;
            await tester.pump();
            final activeHeight = tester.getSize(barFinder).height;

            expect(
              activeHeight,
              equals(idleHeight),
              reason:
                  'Lap readout bar height must not change between idle ($idleHeight) and active ($activeHeight) at width=$width (${locale.code})',
            );
          }
        }
      },
    );
  });
}
