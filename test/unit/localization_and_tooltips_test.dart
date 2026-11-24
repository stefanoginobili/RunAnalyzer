import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/chart_reading_guide_builder.dart';
import 'package:run_analyzer/domain/services/kpi_tooltip_builder.dart';
import 'package:run_analyzer/domain/services/split_tooltip_builder.dart';
import 'package:run_analyzer/l10n/app_strings.dart';

void main() {
  group('TASK-07 / TASK-08: Localization & 18-Column Scientific Tooltips Unit Tests', () {
    test('AppLocale resolution handles direct codes, sub-locales and language fallback', () {
      expect(AppLocale.fromCode('en'), equals(AppLocale.en));
      expect(AppLocale.fromCode('en-US'), equals(AppLocale.en));
      expect(AppLocale.fromCode('it'), equals(AppLocale.it));
      expect(AppLocale.fromCode('it_IT'), equals(AppLocale.it));
      expect(AppLocale.fromCode('it-CH'), equals(AppLocale.it));
      // Unknown / unsupported codes fallback to English
      expect(AppLocale.fromCode('de'), equals(AppLocale.en));
      expect(AppLocale.fromCode('es-ES'), equals(AppLocale.en));
      expect(AppLocale.fromCode(null), equals(AppLocale.en));
    });

    test('AppStrings contains non-empty Italian and English translations for all UI keys', () {
      final en = AppStrings.of(AppLocale.en);
      final it = AppStrings.of(AppLocale.it);

      expect(en.isIt, isFalse);
      expect(it.isIt, isTrue);

      expect(en.appTitle, isNotEmpty);
      expect(it.appTitle, isNotEmpty);
      expect(en.tier1Title, isNotEmpty);
      expect(it.tier1Title, isNotEmpty);
      expect(en.chart1Title, isNotEmpty);
      expect(it.chart1Title, isNotEmpty);
      expect(en.chart2Title, isNotEmpty);
      expect(it.chart2Title, isNotEmpty);
      expect(en.chart7bTitle, isNotEmpty);
      expect(it.chart7bTitle, isNotEmpty);

      expect(en.statusOptimal, equals('Optimal'));
      expect(it.statusOptimal, equals('Ottimale'));
      expect(en.statusMonitor, equals('Monitor'));
      expect(it.statusMonitor, equals('Monitorare'));
      expect(en.statusActionNeeded, equals('Action Needed'));
      expect(it.statusActionNeeded, equals('Intervento Richiesto'));

      expect(en.tooltipSection1, equals('1. WHAT IT IS'));
      expect(it.tooltipSection1, equals('1. COS\'È'));
      expect(en.tooltipSection2, equals('2. RUNNING IMPACT'));
      expect(it.tooltipSection2, equals('2. IMPATTO SULLA CORSA'));
      expect(en.tooltipSection3, equals('3. YOUR DYNAMIC TARGET'));
      expect(it.tooltipSection3, equals('3. IL TUO TARGET DINAMICO'));
    });

    test('SplitTooltipBuilder generates all 18 columns with 3 sections in both English and Italian', () {
      final zipFile = File('test/fixtures/24915433799.zip');
      expect(zipFile.existsSync(), isTrue);
      final bytes = zipFile.readAsBytesSync();

      const ingestor = ActivityIngestor();
      const analyzer = ActivityAnalyzer();
      final profile = RunnerProfile.defaultReferenceProfile();
      final raw = ingestor.ingestBytes(bytes, fileName: '24915433799.zip');
      final analyzed = analyzer.analyze(raw, profile);

      const builder = SplitTooltipBuilder();

      for (final locale in [AppLocale.en, AppLocale.it]) {
        final specs = builder.buildAllTooltips(
          activity: analyzed,
          profile: profile,
          runType: SessionRunType.longRun,
          locale: locale,
        );

        // All 18 columns must be generated
        expect(specs.length, equals(18));

        for (final spec in specs) {
          expect(spec.shortHeaderLabel, isNotEmpty);
          expect(spec.fullTitle, isNotEmpty);
          expect(spec.whatItIs, isNotEmpty);
          expect(spec.runningImpact, isNotEmpty);
          expect(spec.dynamicTarget, isNotEmpty);

          expect(spec.dynamicTarget.length, greaterThan(20));
        }
      }
    });

    test('SplitTooltipBuilder dynamically adapts Running Effectiveness targets for Garmin vs Stryd', () {
      final zipFile = File('test/fixtures/24915433799.zip');
      final bytes = zipFile.readAsBytesSync();

      const ingestor = ActivityIngestor();
      const analyzer = ActivityAnalyzer();
      const builder = SplitTooltipBuilder();

      final garminProfile = RunnerProfile.defaultReferenceProfile(); // Tier 1 CoM
      final strydProfile = RunnerProfile.defaultReferenceProfile().copyWith(
        sensorTier: SensorPlacementTier.tier3Footpod,
      );

      final raw = ingestor.ingestBytes(bytes, fileName: '24915433799.zip');
      final analyzed = analyzer.analyze(raw, garminProfile);

      final garminSpecs = builder.buildAllTooltips(
        activity: analyzed,
        profile: garminProfile,
        runType: SessionRunType.longRun,
        locale: AppLocale.en,
      );
      final strydSpecs = builder.buildAllTooltips(
        activity: analyzed,
        profile: strydProfile,
        runType: SessionRunType.longRun,
        locale: AppLocale.en,
      );

      final garminRe = garminSpecs.firstWhere((s) => s.shortHeaderLabel == 'RE_GAP');
      final strydRe = strydSpecs.firstWhere((s) => s.shortHeaderLabel == 'RE_GAP');

      expect(garminRe.dynamicTarget, contains('0.73'));
      expect(strydRe.dynamicTarget, contains('0.95'));
      expect(garminRe.dynamicTarget, contains('Garmin Native Power'));
      expect(strydRe.dynamicTarget, contains('Stryd Footpod'));
    });

    test('KpiTooltipBuilder generates 3-zone specs for all 5 health scores and 16 KPI cards in EN and IT', () {
      const builder = KpiTooltipBuilder();
      final profile = RunnerProfile.defaultReferenceProfile();

      for (final locale in [AppLocale.en, AppLocale.it]) {
        // 5 Health Score / Pillar Specs
        for (final pillarId in ['overall', 'springMass', 'economy', 'symmetry', 'durability']) {
          final spec = builder.buildHealthPillarSpec(
            pillarId: pillarId,
            profile: profile,
            runType: SessionRunType.longRun,
            locale: locale,
          );
          expect(spec.title, isNotEmpty);
          expect(spec.formula, isNotEmpty);
          expect(spec.whatItIs, isNotEmpty);
          expect(spec.runningImpact, isNotEmpty);
          expect(spec.optimalRange, isNotEmpty);
          expect(spec.monitorRange, isNotEmpty);
          expect(spec.actionNeededRange, isNotEmpty);
          expect(spec.calibrationDrivers, isNotEmpty);
        }

        // 16 KPI Specs
        final kpiIds = [
          '1.1_kleg', '1.2_kvert', '1.3_peak_force', '1.4_sef',
          '2.1_cadence', '2.2_gct', '2.3_flight_time', '2.4_step_duty_factor',
          '3.1_step_length', '3.2_vertical_ratio', '3.3_ori', '3.4_re_gap',
          '4.1_gct_balance', '4.2_aerobic_decoupling', '4.3_bfdi', '4.4_asymmetry_shift',
        ];

        for (final kpiId in kpiIds) {
          final spec = builder.buildKpiSpec(
            kpiId: kpiId,
            profile: profile,
            runType: SessionRunType.longRun,
            locale: locale,
          );
          expect(spec.title, isNotEmpty);
          expect(spec.formula, isNotEmpty);
          expect(spec.whatItIs, isNotEmpty);
          expect(spec.runningImpact, isNotEmpty);
          expect(spec.optimalRange, isNotEmpty);
          expect(spec.monitorRange, isNotEmpty);
          expect(spec.actionNeededRange, isNotEmpty);
          expect(spec.calibrationDrivers, isNotEmpty);
        }
      }
    });

    test('ChartReadingGuideBuilder generates educational guides for all 10 panels and charts in EN and IT', () {
      const builder = ChartReadingGuideBuilder();
      final profile = RunnerProfile.defaultReferenceProfile();

      final chartIds = [
        'tier1_health',
        'tier1_coach',
        'chart1_timeseries',
        'chart2_stiffness',
        'chart3_gait_duty',
        'chart4_asymmetry',
        'chart5_decoupling',
        'chart6_pace_buckets',
        'chart7a_radar',
        'chart7b_splits',
      ];

      for (final locale in [AppLocale.en, AppLocale.it]) {
        for (final chartId in chartIds) {
          final guide = builder.buildGuide(
            chartId: chartId,
            profile: profile,
            runType: SessionRunType.longRun,
            locale: locale,
            isHillyCourse: false,
          );
          expect(guide.chartId, equals(chartId));
          expect(guide.tierBadge, isNotEmpty);
          expect(guide.title, isNotEmpty);
          expect(guide.whatItShows, isNotEmpty);
          expect(guide.howToReadIt, isNotEmpty);
          expect(guide.targetAndInterpretation, isNotEmpty);
        }
      }
    });

    test('SplitTooltipBuilder produces 3-zone color ranges and calibration drivers for all 18 columns', () {
      final zipFile = File('test/fixtures/24915433799.zip');
      final bytes = zipFile.readAsBytesSync();

      const ingestor = ActivityIngestor();
      const analyzer = ActivityAnalyzer();
      final profile = RunnerProfile.defaultReferenceProfile();
      final raw = ingestor.ingestBytes(bytes, fileName: '24915433799.zip');
      final analyzed = analyzer.analyze(raw, profile);

      const builder = SplitTooltipBuilder();
      final specs = builder.buildAllTooltips(
        activity: analyzed,
        profile: profile,
        runType: SessionRunType.longRun,
        locale: AppLocale.en,
      );

      for (final spec in specs) {
        expect(spec.optimalRange, isNotEmpty);
        expect(spec.monitorRange, isNotEmpty);
        expect(spec.actionNeededRange, isNotEmpty);
        expect(spec.calibrationDrivers, isNotEmpty);
      }
    });
  });
}
