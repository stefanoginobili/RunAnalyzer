import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/lap_inspector_data.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/header/profile_manager_modal.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';
import 'package:run_analyzer/ui/tier4_splits/lap_inspector/map_tile_provider.dart';

class _FakeRawIngestor extends ActivityIngestor {
  final RawFitActivity raw;
  const _FakeRawIngestor(this.raw);

  @override
  RawFitActivity ingestBytes(Uint8List bytes, {String fileName = 'fake.fit'}) =>
      raw;
}

RawFitActivity _stripDevices(RawFitActivity source) {
  return RawFitActivity(
    fileName: 'stripped_${source.fileName}',
    fileSizeBytes: source.fileSizeBytes,
    parsedAt: source.parsedAt,
    sourceFormat: source.sourceFormat,
    session: source.session,
    laps: source.laps,
    records: source.records,
    devices: const [],
    pairedSensors: const [],
    developerDataIds: const [],
    userProfile: source.userProfile,
    zonesTarget: source.zonesTarget,
  );
}

void main() {
  late Uint8List longRunZipBytes;
  late Uint8List fenix8ZipBytes;
  late Uint8List tcxTrackZipBytes;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    longRunZipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    fenix8ZipBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
    tcxTrackZipBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
  });

  Future<AppController> createController({
    Uint8List? bytes,
    String? fileName,
    SampleFixtureId? fixture,
    ActivityIngestor? ingestor,
    AppLocale locale = AppLocale.en,
  }) async {
    final ctrl = AppController(
      storage: InMemoryStorageAdapter(),
      activityIngestor: ingestor ?? const ActivityIngestor(),
    );
    await ctrl.initialize(systemLanguageCode: locale.code);
    if (bytes != null && fileName != null) {
      ctrl.ingestAndAnalyzeBytes(bytes, fileName, sampleFixture: fixture);
    }
    return ctrl;
  }

  Future<List<FlutterErrorDetails>> pumpWithCapturedErrors(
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
      FlutterError.onError = prevOnError;
    }
    return captured;
  }

  const viewports = <(String, Size)>[
    ('Mobile Portrait 375x812', Size(375, 812)),
    ('Mobile Landscape 812x375', Size(812, 375)),
    ('Tablet 768x1024', Size(768, 1024)),
    ('Desktop 1440x900', Size(1440, 900)),
  ];

  group('Sprint 9 Widget & 4-Viewport UX Tests', () {
    testWidgets(
      'Fenix 8 banner excludes OpenRun by Shokz and opens Hardware Details Dialog (Desktop) & Sheet (Mobile) while preserving scroll offset',
      (tester) async {
        // Desktop 1440x900
        final desktopCtrl = await createController(
          bytes: fenix8ZipBytes,
          fileName: '25271317917.zip',
          fixture: SampleFixtureId.threshold4x1600m25271317917,
        );
        final desktopErrors = await pumpWithCapturedErrors(
          tester,
          viewport: const Size(1440, 900),
          child: DashboardScreen(controller: desktopCtrl),
        );
        expect(desktopErrors, isEmpty);
        expect(find.textContaining('Garmin fēnix 8 AMOLED (47/51mm)'), findsOneWidget);
        expect(find.textContaining('Garmin HRM 200'), findsOneWidget);
        expect(find.textContaining('Garmin Running Dynamics Pod'), findsOneWidget);
        expect(find.textContaining('OpenRun'), findsNothing);
        expect(find.textContaining('Shokz'), findsNothing);
        expect(find.byKey(const ValueKey('placement_unknown_warning_banner')), findsNothing);

        // Scroll 32 px so offset is non-zero while ActivityBanner remains visible,
        // and verify US-43 preserves offset when opening/closing Hardware Details Dialog.
        final scrollFinder = find.byKey(const ValueKey('dashboard_main_scroll_view'));
        await tester.drag(scrollFinder, const Offset(0, -32));
        await tester.pumpAndSettle();
        final scrollStateBefore =
            tester.state<ScrollableState>(find.descendant(
              of: scrollFinder,
              matching: find.byType(Scrollable),
            ).first);
        final offsetBefore = scrollStateBefore.position.pixels;
        expect(offsetBefore, greaterThan(0.0));

        await tester.tap(find.byKey(const ValueKey('activity_banner_hardware_cluster')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('hardware_details_dialog')), findsOneWidget);
        expect(find.byKey(const ValueKey('hardware_details_sheet')), findsNothing);
        expect(find.text('ANT+'), findsWidgets);
        expect(find.text('BLE'), findsWidgets);
        await tester.tap(find.byKey(const ValueKey('hardware_details_close_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('hardware_details_dialog')), findsNothing);
        expect(scrollStateBefore.position.pixels, equals(offsetBefore));

        // Mobile 375x812 opens bottom sheet
        final mobileCtrl = await createController(
          bytes: fenix8ZipBytes,
          fileName: '25271317917.zip',
          fixture: SampleFixtureId.threshold4x1600m25271317917,
        );
        final mobileErrors = await pumpWithCapturedErrors(
          tester,
          viewport: const Size(375, 812),
          child: DashboardScreen(controller: mobileCtrl),
        );
        expect(mobileErrors, isEmpty);
        await tester.tap(find.byKey(const ValueKey('activity_banner_hardware_cluster')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('hardware_details_sheet')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('hardware_details_close_btn')));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Stripped device_info RD activity shows amber PlacementWarningBanner across 4 viewports (EN & IT), dismissible & re-openable',
      (tester) async {
        final rawLong = const ActivityIngestor().ingestBytes(
          longRunZipBytes,
          fileName: '24915433799.zip',
        );
        final strippedRaw = _stripDevices(rawLong);

        for (final locale in [AppLocale.en, AppLocale.it]) {
          for (final (label, size) in viewports) {
            final ctrl = await createController(
              bytes: Uint8List(4),
              fileName: strippedRaw.fileName,
              ingestor: _FakeRawIngestor(strippedRaw),
              locale: locale,
            );
            final errors = await pumpWithCapturedErrors(
              tester,
              viewport: size,
              child: DashboardScreen(controller: ctrl),
            );
            expect(
              errors,
              isEmpty,
              reason: 'Placement warning overflow at $label (${locale.code}): $errors',
            );
            expect(
              find.byKey(const ValueKey('placement_unknown_warning_banner')),
              findsOneWidget,
            );
          }
        }

        // Interaction test: Details opens modal, Dismiss hides banner
        final ctrl = await createController(
          bytes: Uint8List(4),
          fileName: strippedRaw.fileName,
          ingestor: _FakeRawIngestor(strippedRaw),
        );
        await pumpWithCapturedErrors(
          tester,
          viewport: const Size(1440, 900),
          child: DashboardScreen(controller: ctrl),
        );
        await tester.tap(find.byKey(const ValueKey('placement_warning_details_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('hardware_details_dialog')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('hardware_details_close_btn')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('placement_warning_dismiss_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('placement_unknown_warning_banner')), findsNothing);
        // Re-inspecting via amber cluster still works
        await tester.tap(find.byKey(const ValueKey('activity_banner_hardware_cluster')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('hardware_details_dialog')), findsOneWidget);
      },
    );

    testWidgets(
      'Athlete-only ProfileManagerModal has zero SensorPlacementTier dropdown and hides Import from FIT on TCX',
      (tester) async {
        // With FIT loaded: Import from FIT visible
        final fitCtrl = await createController(
          bytes: longRunZipBytes,
          fileName: '24915433799.zip',
          fixture: SampleFixtureId.longRun24915433799,
        );
        await pumpWithCapturedErrors(
          tester,
          viewport: const Size(1200, 820),
          child: ProfileManagerModal(controller: fitCtrl),
        );
        final en = AppStrings.of(AppLocale.en);
        expect(find.text(en.profileModalTitle), findsOneWidget);
        expect(find.text(en.importFromFitBtn), findsOneWidget);
        expect(find.textContaining('91kg • 172cm • LT'), findsOneWidget);
        expect(find.byType(DropdownButton<SensorPlacementTier>), findsNothing);

        // With TCX loaded: Import from FIT hidden
        final tcxCtrl = await createController(
          bytes: tcxTrackZipBytes,
          fileName: '25136401457.zip',
          fixture: SampleFixtureId.tcxTrackRun25136401457,
        );
        await pumpWithCapturedErrors(
          tester,
          viewport: const Size(1200, 820),
          child: ProfileManagerModal(controller: tcxCtrl),
        );
        expect(find.text(en.importFromFitBtn), findsNothing);
        expect(find.byType(DropdownButton<SensorPlacementTier>), findsNothing);
      },
    );

    testWidgets(
      'TCX fixture 25136401457.zip renders degraded Tiers 1-4 cleanly across 4 viewports (EN & IT) with active GPS Inspector',
      (tester) async {
        for (final locale in [AppLocale.en, AppLocale.it]) {
          final s = AppStrings.of(locale);
          for (final (label, size) in viewports) {
            final ctrl = await createController(
              bytes: tcxTrackZipBytes,
              fileName: '25136401457.zip',
              fixture: SampleFixtureId.tcxTrackRun25136401457,
              locale: locale,
            );
            final errors = await pumpWithCapturedErrors(
              tester,
              viewport: size,
              child: DashboardScreen(controller: ctrl),
            );
            expect(
              errors,
              isEmpty,
              reason: 'TCX dashboard overflow at $label (${locale.code}): $errors',
            );

            expect(find.text('RunnerUp Pixel 11 Pro with barometer'), findsOneWidget);
            expect(find.text(s.hwHrUnspecified), findsOneWidget);
            expect(find.text(s.telemetryNoRdBadge), findsOneWidget);
            expect(find.byKey(const ValueKey('placement_unknown_warning_banner')), findsNothing);
            expect(find.byKey(const ValueKey('health_partial_telemetry_badge')), findsOneWidget);
            expect(find.byKey(const ValueKey('coach_partial_scope_note')), findsOneWidget);
            ctrl.setExpandedTier(DashboardTier.tier3);
            await tester.pumpAndSettle();
            expect(find.byKey(const ValueKey('telemetry_unavailable_card_chart2_stiffness')), findsOneWidget);
            expect(find.byKey(const ValueKey('telemetry_unavailable_card_chart3_gait_duty')), findsOneWidget);
            expect(find.byKey(const ValueKey('telemetry_unavailable_card_chart4_asymmetry')), findsOneWidget);
            expect(find.byKey(const ValueKey('telemetry_unavailable_card_chart7a_radar')), findsOneWidget);
            expect(find.text('${s.tcxLapsBtn} (27)'), findsWidgets);
            // Zero fake 0.00% asymmetry fallback
            expect(find.text('0.00%'), findsNothing);
          }
        }

        // Verify GPS Map Inspector opens cleanly on TCX Lap 1 with RD/Power chips disabled
        final inspCtrl = await createController(
          bytes: tcxTrackZipBytes,
          fileName: '25136401457.zip',
          fixture: SampleFixtureId.tcxTrackRun25136401457,
        );
        inspCtrl.openLapInspector(1);
        final errors = await pumpWithCapturedErrors(
          tester,
          viewport: const Size(1440, 900),
          child: DashboardScreen(controller: inspCtrl),
        );
        expect(errors, isEmpty);
        expect(find.byKey(const ValueKey('lap_inspector_desktop_drawer')), findsOneWidget);
        expect(find.byKey(const ValueKey('lap_inspector_fit_lap_btn')), findsOneWidget);
        expect(find.byKey(const ValueKey('lap_inspector_indoor_fallback')), findsNothing);
        expect(find.byKey(const ValueKey('lap_inspector_elevation_chart')), findsOneWidget);

        // Cadence overlay chip toggles cleanly; RD/Power overlay chips stay disabled
        await tester.tap(find.byKey(const ValueKey('lap_inspector_overlay_chip_cadence')));
        await tester.pumpAndSettle();
        expect(inspCtrl.activeLapOverlays, contains(LapOverlayMetric.cadence));

        final overlaysBefore = List<LapOverlayMetric>.from(inspCtrl.activeLapOverlays);
        for (final disabledMetric in ['power', 'gct', 'gctBalance', 'kLeg', 'hipDrivePercent']) {
          await tester.tap(
            find.byKey(ValueKey('lap_inspector_overlay_chip_$disabledMetric')),
          );
          await tester.pumpAndSettle();
          expect(inspCtrl.activeLapOverlays, equals(overlaysBefore));
        }
      },
    );

    testWidgets(
      'Empty state hides sample buttons while bundled TCX asset 25136401457.zip loads cleanly via controller',
      (tester) async {
        final ctrl = await createController();
        await pumpWithCapturedErrors(
          tester,
          viewport: const Size(1440, 900),
          child: DashboardScreen(controller: ctrl),
        );
        expect(find.byKey(const ValueKey('empty_state_sample_tcx_track')), findsNothing);

        await ctrl.loadSampleActivity(SampleFixtureId.tcxTrackRun25136401457);
        await tester.pumpAndSettle();

        expect(ctrl.analyzedActivity, isNotNull);
        expect(ctrl.analyzedActivity!.rawActivity.fileName, equals('25136401457_ACTIVITY.tcx'));
        expect(find.text('RunnerUp Pixel 11 Pro with barometer'), findsOneWidget);
      },
    );
  });
}
