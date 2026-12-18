import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/platform/text_export_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/dashboard_screen.dart';
import 'package:run_analyzer/ui/footer/llm_prompt_export_card.dart';
import 'package:run_analyzer/ui/header/activity_banner.dart';
import 'package:run_analyzer/ui/header/top_control_bar.dart';
import 'package:run_analyzer/ui/theme/lab_theme.dart';

Future<AppController> _createLoadedController({
  required StubTextExportAdapter exportAdapter,
  String fixturePath = 'test/fixtures/24915433799.zip',
  String fileName = '24915433799.zip',
  AppLocale locale = AppLocale.en,
}) async {
  final ctrl = AppController(
    storage: InMemoryStorageAdapter(),
    textExportAdapter: exportAdapter,
  );
  await ctrl.initialize(systemLanguageCode: locale.code);
  ctrl.ingestAndAnalyzeBytes(
    File(fixturePath).readAsBytesSync(),
    fileName,
    sampleFixture: SampleFixtureId.longRun24915433799,
  );
  return ctrl;
}

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: LabTheme.darkTheme,
    home: child,
  );
}

void main() {
  group('Sprint 14 LlmPromptExportCard 4-Viewport Responsive Tests (EN & IT)', () {
    const viewports = <Size>[
      Size(375, 812),
      Size(812, 375),
      Size(768, 1024),
      Size(1440, 900),
    ];

    for (final locale in AppLocale.values) {
      for (final vp in viewports) {
        testWidgets(
          'Zero overflow at ${vp.width.toInt()}x${vp.height.toInt()} (${locale.code})',
          (tester) async {
            tester.view.physicalSize = vp;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final exportSpy = StubTextExportAdapter();
            final ctrl = await _createLoadedController(
              exportAdapter: exportSpy,
              locale: locale,
            );

            await tester.pumpWidget(
              _wrap(
                Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: LlmPromptExportCard(controller: ctrl),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.byKey(const ValueKey('llm_export_footer_card')), findsOneWidget);
            expect(find.byKey(const ValueKey('llm_export_privacy_badge')), findsOneWidget);
            expect(find.byKey(const ValueKey('llm_export_zero_derived_badge')), findsOneWidget);
            expect(find.byKey(const ValueKey('llm_export_copy_btn')), findsOneWidget);
            expect(find.byKey(const ValueKey('llm_export_download_1hz_btn')), findsOneWidget);
            expect(find.byKey(const ValueKey('llm_export_preview_btn')), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });

  group('Sprint 14 Placement, Granularity, Clipboard Fallback & Download Spy', () {
    testWidgets('Footer-only placement: zero export buttons in TopControlBar or ActivityBanner', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final exportSpy = StubTextExportAdapter();
      final ctrl = await _createLoadedController(exportAdapter: exportSpy);

      await tester.pumpWidget(_wrap(DashboardScreen(controller: ctrl)));
      await tester.pumpAndSettle();

      // Zero export controls in header
      expect(
        find.descendant(
          of: find.byType(TopControlBar),
          matching: find.byKey(const ValueKey('llm_export_copy_btn')),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(ActivityBanner),
          matching: find.byKey(const ValueKey('llm_export_copy_btn')),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(ActivityBanner),
          matching: find.textContaining('LLM'),
        ),
        findsNothing,
      );

      // Footer card is present inside DashboardScreen below Tier 4
      final cardFinder = find.byKey(const ValueKey('llm_export_footer_card'));
      await tester.scrollUntilVisible(
        cardFinder,
        800,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(cardFinder, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Granularity switching updates live token estimate without re-analyzing', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final exportSpy = StubTextExportAdapter();
      final ctrl = await _createLoadedController(exportAdapter: exportSpy);
      final initialRevision = ctrl.analysisRevision;

      await tester.pumpWidget(
        _wrap(Scaffold(body: SingleChildScrollView(child: LlmPromptExportCard(controller: ctrl)))),
      );
      await tester.pumpAndSettle();

      final autoPkg = ctrl.compactLlmPromptPackage!;
      expect(identical(ctrl.compactLlmPromptPackage, autoPkg), isTrue); // O(1) cache hit

      await tester.tap(find.byKey(const ValueKey('llm_export_granularity_10s')));
      await tester.pumpAndSettle();
      final s10Pkg = ctrl.compactLlmPromptPackage!;
      expect(s10Pkg.rowCount, greaterThan(autoPkg.rowCount));
      expect(ctrl.analysisRevision, equals(initialRevision));

      await tester.tap(find.byKey(const ValueKey('llm_export_granularity_30s')));
      await tester.pumpAndSettle();
      final s30Pkg = ctrl.compactLlmPromptPackage!;
      expect(s30Pkg.rowCount, lessThan(autoPkg.rowCount));

      await tester.tap(find.byKey(const ValueKey('llm_export_granularity_laps_only')));
      await tester.pumpAndSettle();
      final lapsPkg = ctrl.compactLlmPromptPackage!;
      expect(lapsPkg.rowCount, equals(0));
      expect(
        RegExp(r'^\[TELEMETRY\]$', multiLine: true).hasMatch(lapsPkg.text),
        isFalse,
      );
      expect(ctrl.analysisRevision, equals(initialRevision));
    });

    testWidgets('Clipboard success shows toast & Copied! confirmation; clipboard failure opens Preview fallback modal', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final successSpy = StubTextExportAdapter(shouldCopySucceed: true);
      final ctrl = await _createLoadedController(exportAdapter: successSpy);

      await tester.pumpWidget(
        _wrap(Scaffold(body: SingleChildScrollView(child: LlmPromptExportCard(controller: ctrl)))),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('llm_export_copy_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(successSpy.copyCallCount, equals(1));
      expect(successSpy.lastCopiedText, contains('[INSTRUCTIONS]'));
      expect(find.text('Copied!'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);

      // Pump past reset timer to verify clean timer lifecycle
      await tester.pump(const Duration(milliseconds: 2600));
      expect(find.text('Copy Compact Prompt'), findsOneWidget);

      // Now simulate Safari / insecure-HTTP clipboard denial
      successSpy.shouldCopySucceed = false;
      await tester.tap(find.byKey(const ValueKey('llm_export_copy_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('llm_export_preview_dialog')), findsOneWidget);
      expect(find.byKey(const ValueKey('llm_export_preview_fallback_banner')), findsOneWidget);
      expect(find.byKey(const ValueKey('llm_export_preview_text')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('llm_export_preview_close_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('llm_export_preview_dialog')), findsNothing);
    });

    testWidgets('Download Full 1 Hz (.txt) lazily builds 9068-row file & locale switch updates IT UI', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final spy = StubTextExportAdapter();
      final ctrl = await _createLoadedController(exportAdapter: spy);

      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: ListenableBuilder(
              listenable: ctrl,
              builder: (_, __) => SingleChildScrollView(
                child: LlmPromptExportCard(controller: ctrl),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(spy.downloadCallCount, equals(0));
      await tester.tap(find.byKey(const ValueKey('llm_export_download_1hz_btn')));
      await tester.pumpAndSettle();

      expect(spy.downloadCallCount, equals(1));
      expect(spy.lastDownloadedFileName, equals('24915433799_ACTIVITY_llm_1hz_prompt.txt'));
      expect(spy.lastDownloadedContent, contains('mode: full_1hz (stage1_masked_only, rows=9068)'));

      await ctrl.setLocale(AppLocale.it);
      await tester.pumpAndSettle();
      expect(find.text('Analisi Approfondita con LLM Esterno'), findsOneWidget);
      expect(find.text('Copia Prompt Compatto'), findsOneWidget);
      expect(find.text('Scarica Completo 1 Hz (.txt)'), findsOneWidget);
      expect(find.text('Zero Dati Derivati'), findsOneWidget);
    });

    testWidgets('Preview modal localizes lap & caveat chips in Italian on TCX fixture (27 lap / avvertenze)', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final spy = StubTextExportAdapter();
      final ctrl = await _createLoadedController(
        exportAdapter: spy,
        fixturePath: 'test/fixtures/25136401457.zip',
        fileName: '25136401457.zip',
        locale: AppLocale.it,
      );

      await tester.pumpWidget(
        _wrap(Scaffold(body: SingleChildScrollView(child: LlmPromptExportCard(controller: ctrl)))),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('llm_export_preview_btn')));
      await tester.pumpAndSettle();

      expect(find.text('27 lap'), findsOneWidget);
      expect(find.text('5 avvertenze'), findsOneWidget);
      expect(find.textContaining('caveats'), findsNothing);
    });
  });
}
