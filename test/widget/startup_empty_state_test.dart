import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/platform/file_picker_adapter.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';

class _FakeFilePickerAdapter implements FilePickerAdapter {
  final PickedActivityFile? fileToReturn;
  int pickCallCount = 0;

  _FakeFilePickerAdapter(this.fileToReturn);

  @override
  Future<PickedActivityFile?> pickActivityFile({
    void Function(String fileName)? onFileSelected,
  }) async {
    pickCallCount++;
    if (fileToReturn != null) {
      onFileSelected?.call(fileToReturn!.name);
    }
    return fileToReturn;
  }
}

void main() {
  group('US-30: Clean Empty Startup State', () {
    test('AppController.initialize() starts with no activity loaded and preserves default profile', () async {
      final controller = AppController();
      await controller.initialize(systemLanguageCode: 'en');

      expect(controller.isLoading, isFalse);
      expect(controller.errorMessage, isNull);
      expect(controller.rawActivity, isNull);
      expect(controller.preparedActivity, isNull);
      expect(controller.analyzedActivity, isNull);
      expect(controller.activeSampleFixture, isNull);

      final expectedDefault = RunnerProfile.defaultReferenceProfile();
      expect(controller.activeProfile.weightKg, equals(expectedDefault.weightKg));
      expect(controller.activeProfile.heightCm, equals(expectedDefault.heightCm));
      expect(controller.activeProfile.lthr, equals(expectedDefault.lthr));
    });

    testWidgets('Empty state renders primary Upload CTA and bilingual privacy notice without sample activity links', (tester) async {
      tester.view.physicalSize = const Size(1440, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = AppController();
      await controller.initialize(systemLanguageCode: 'en');

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      final en = AppStrings.of(AppLocale.en);
      expect(find.byKey(const ValueKey('samples_menu_button')), findsNothing);
      expect(find.text(en.noActivityTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('empty_state_upload_button')), findsOneWidget);
      expect(find.text(en.emptyStateUploadCta), findsOneWidget);
      expect(find.byKey(const ValueKey('empty_state_sample_long_run')), findsNothing);
      expect(find.byKey(const ValueKey('empty_state_sample_threshold')), findsNothing);
      expect(find.byKey(const ValueKey('empty_state_sample_tcx_track')), findsNothing);
      expect(find.text(en.emptyStateSamplesDivider), findsNothing);
      expect(find.byKey(const ValueKey('empty_state_privacy_notice')), findsOneWidget);
      expect(find.text(en.emptyStatePrivacyNotice), findsOneWidget);

      // Switch to Italian and verify localized empty-state copy & privacy notice
      await controller.setLocale(AppLocale.it);
      await tester.pumpAndSettle();

      final it = AppStrings.of(AppLocale.it);
      expect(find.text(it.noActivityTitle), findsOneWidget);
      expect(find.text(it.emptyStateUploadCta), findsOneWidget);
      expect(find.text(it.emptyStateSamplesDivider), findsNothing);
      expect(find.text(it.emptyStatePrivacyNotice), findsOneWidget);
    });

    testWidgets('Primary Upload CTA loads a .zip/.fit file and transitions to the dashboard', (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final zipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      final fakePicker = _FakeFilePickerAdapter(
        PickedActivityFile(name: '24915433799.zip', bytes: zipBytes),
      );

      final controller = AppController(filePicker: fakePicker);
      await controller.initialize(systemLanguageCode: 'en');

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.analyzedActivity, isNull);
      await tester.tap(find.byKey(const ValueKey('empty_state_upload_button')));
      await tester.pumpAndSettle();

      expect(fakePicker.pickCallCount, equals(1));
      expect(controller.analyzedActivity, isNotNull);
      expect(find.byKey(const ValueKey('empty_state_upload_button')), findsNothing);
      expect(find.text('TIER 1'), findsOneWidget);
    });

    testWidgets('Programmatic loadSampleActivity still loads bundled fixtures for testing while homepage stays sample-free', (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = AppController();
      await controller.initialize(systemLanguageCode: 'en');

      await tester.pumpWidget(
        MaterialApp(
          theme: LabTheme.darkTheme,
          home: DashboardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('empty_state_sample_threshold')), findsNothing);
      await controller.loadSampleActivity(
        SampleFixtureId.threshold4x1600m25271317917,
      );
      await tester.pumpAndSettle();

      expect(controller.analyzedActivity, isNotNull);
      expect(
        controller.activeSampleFixture,
        equals(SampleFixtureId.threshold4x1600m25271317917),
      );
      expect(find.byKey(const ValueKey('empty_state_upload_button')), findsNothing);
      expect(find.text('TIER 1'), findsOneWidget);
    });
  });
}
