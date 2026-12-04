import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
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

      // Sprint 4 §7.5 + Sprint 5 §8.4 Trimming & Lap Editor Glossary
      expect(en.trimPanelTitle, equals('Activity Trim & Lap Editor'));
      expect(it.trimPanelTitle, equals('Editor Taglio e Lap Attività'));
      expect(en.trimStartLabel, equals('Start Trim (Warm-Up Excluded)'));
      expect(it.trimStartLabel, equals('Taglio Iniziale (Riscaldamento Escluso)'));
      expect(en.trimEndLabel, equals('End Trim (Cool-Down Excluded)'));
      expect(it.trimEndLabel, equals('Taglio Finale (Defaticamento Escluso)'));
      expect(en.trimCoreWindowLabel, equals('Analyzed Core Block'));
      expect(it.trimCoreWindowLabel, equals('Blocco Centrale Analizzato'));
      expect(en.trimFullActivityLabel, equals('Full Activity'));
      expect(it.trimFullActivityLabel, equals('Intera Attività'));
      expect(en.trimModeUntrimmed, equals('Untrimmed (Full Run)'));
      expect(it.trimModeUntrimmed, equals('Non Tagliata (Corsa Completa)'));
      expect(en.trimModeAutoFit, equals('FIT Workout Auto-Trim'));
      expect(it.trimModeAutoFit, equals('Taglio Auto Allenamento FIT'));
      expect(en.trimModeSuggested, equals('Trim Suggested'));
      expect(it.trimModeSuggested, equals('Taglio Suggerito'));
      expect(en.trimModeHeuristicApplied, equals('Suggested Trim Applied'));
      expect(it.trimModeHeuristicApplied, equals('Taglio Stimato Applicato'));
      expect(en.trimModeManual, equals('Manual Trim'));
      expect(it.trimModeManual, equals('Taglio Manuale'));
      expect(en.trimSuggestionBannerTitle, equals('Estimated Warm-Up / Cool-Down Detected'));
      expect(it.trimSuggestionBannerTitle, equals('Riscaldamento / Defaticamento Stimato Rilevato'));
      expect(en.trimSuggestionApplyBtn, equals('Apply Suggested Trim'));
      expect(it.trimSuggestionApplyBtn, equals('Applica Taglio Suggerito'));
      expect(en.trimSuggestionDismissBtn, equals('Dismiss'));
      expect(it.trimSuggestionDismissBtn, equals('Ignora'));
      expect(en.trimResetFullBtn, equals('View Full Activity'));
      expect(it.trimResetFullBtn, equals('Mostra Intera Attività'));
      expect(en.trimReapplyFitBtn, equals('Re-Apply FIT Trim'));
      expect(it.trimReapplyFitBtn, equals('Riapplica Taglio FIT'));
      expect(en.trimWorkoutTargetPace, equals('Pace Target'));
      expect(it.trimWorkoutTargetPace, equals('Target Passo'));
      expect(en.trimWorkoutTargetHr, equals('Heart Rate Target'));
      expect(it.trimWorkoutTargetHr, equals('Target Frequenza Cardiaca'));
      expect(en.trimWorkoutTargetPower, equals('Power Target'));
      expect(it.trimWorkoutTargetPower, equals('Target Potenza'));
      expect(en.trimWorkoutTargetOpen, equals('Open Target'));
      expect(it.trimWorkoutTargetOpen, equals('Target Libero'));
      expect(en.trimWorkoutTargetMixed, equals('Mixed Targets'));
      expect(it.trimWorkoutTargetMixed, equals('Target Misti'));
      expect(en.trimLapPartialBadge, equals('Partial'));
      expect(it.trimLapPartialBadge, equals('Parziale'));
      expect(en.trimLapPartialStartTooltip('0.60', '1.00'), equals('Partial lap (trimmed at start): 0.60 km of 1.00 km'));
      expect(it.trimLapPartialStartTooltip('0.60', '1.00'), equals('Lap parziale (tagliato all\'inizio): 0.60 km su 1.00 km'));
      expect(en.trimLapPartialEndTooltip('0.50', '1.00'), equals('Partial lap (trimmed at end): 0.50 km of 1.00 km'));
      expect(it.trimLapPartialEndTooltip('0.50', '1.00'), equals('Lap parziale (tagliato alla fine): 0.50 km su 1.00 km'));
      expect(en.trimLapPhaseWarmup, equals('Warm-Up'));
      expect(it.trimLapPhaseWarmup, equals('Riscaldamento'));
      expect(en.trimLapPhaseActive, equals('Active'));
      expect(it.trimLapPhaseActive, equals('Attivo'));
      expect(en.trimLapPhaseRest, equals('Rest'));
      expect(it.trimLapPhaseRest, equals('Recupero'));
      expect(en.trimLapPhaseCooldown, equals('Cool-Down'));
      expect(it.trimLapPhaseCooldown, equals('Defaticamento'));
      expect(en.trimGateBypassedBadge, equals('Warm-Up Gate: 0 min (Already Trimmed)'));
      expect(it.trimGateBypassedBadge, equals('Soglia Riscaldamento: 0 min (Già Escluso)'));
      expect(en.trimGateScaledBadge('3.5'), equals('Warm-Up Gate: 3.5 min (Adjusted)'));
      expect(it.trimGateScaledBadge('3.5'), equals('Soglia Riscaldamento: 3.5 min (Adattata)'));
      expect(en.trimWorkBoutDecouplingBadge, equals('Work-Bout Pa:Hr'));
      expect(it.trimWorkBoutDecouplingBadge, equals('Pa:Hr Frazioni Attive'));
      expect(en.trimShortWindowBadge, equals('Short Window (< 10 min)'));
      expect(it.trimShortWindowBadge, equals('Finestra Breve (< 10 min)'));
      expect(en.samplesMenuBtn, equals('Samples'));
      expect(it.samplesMenuBtn, equals('Esempi'));

      // Sprint 5 §8.4 Canonical Lap Editor Glossary (23 keys)
      expect(en.trimLapEditorTitle, equals('Activity Trim & Lap Editor'));
      expect(it.trimLapEditorTitle, equals('Editor Taglio e Lap Attività'));
      expect(en.lapSourceFitBtn, equals('FIT Laps'));
      expect(it.lapSourceFitBtn, equals('Lap FIT'));
      expect(en.lapSourceAuto1KmBtn, equals('Auto 1 km'));
      expect(it.lapSourceAuto1KmBtn, equals('Auto 1 km'));
      expect(en.lapSourceBadge(LapSource.fitOriginal, 7), equals('FIT Laps (7)'));
      expect(it.lapSourceBadge(LapSource.fitOriginal, 7), equals('Lap FIT (7)'));
      expect(en.lapSourceBadge(LapSource.auto1Km, 13), equals('Auto 1 km (13)'));
      expect(it.lapSourceBadge(LapSource.auto1Km, 13), equals('Auto 1 km (13)'));
      expect(en.lapSourceBadge(LapSource.custom, 8), equals('Custom Laps (8)'));
      expect(it.lapSourceBadge(LapSource.custom, 8), equals('Lap Personalizzati (8)'));
      expect(en.lapEditorHintBar, equals('Drag top pins to adjust laps • Right-click track to add, remove, or label phases'));
      expect(it.lapEditorHintBar, equals('Trascina i pin in alto per spostare i lap • Clic destro per aggiungere, rimuovere o cambiare fase'));
      expect(en.lapCtxAddMarker('2.71'), equals('Add Lap Marker Here (2.71 km)'));
      expect(it.lapCtxAddMarker('2.71'), equals('Aggiungi Separatore Lap qui (2.71 km)'));
      expect(en.lapCtxAddMarkerDisabled, equals('Too close to boundary (min 50 m lap)'));
      expect(it.lapCtxAddMarkerDisabled, equals('Troppo vicino al bordo (lap minimo 50 m)'));
      expect(en.lapCtxRemoveMarker(1, 2), equals('Remove Marker (Merge Lap 1 & Lap 2)'));
      expect(it.lapCtxRemoveMarker(1, 2), equals('Rimuovi Separatore (Unisci Lap 1 e Lap 2)'));
      expect(en.lapCtxChangePhaseHeader(2), equals('Set Phase for Lap 2'));
      expect(it.lapCtxChangePhaseHeader(2), equals('Imposta Fase per Lap 2'));
      expect(en.lapCtxChangePhaseLeft(1), equals('Set Phase for Lap 1 (Left)'));
      expect(it.lapCtxChangePhaseLeft(1), equals('Imposta Fase per Lap 1 (Sinistra)'));
      expect(en.lapCtxChangePhaseRight(2), equals('Set Phase for Lap 2 (Right)'));
      expect(it.lapCtxChangePhaseRight(2), equals('Imposta Fase per Lap 2 (Destra)'));
      expect(en.lapPhaseWarmup, equals('Warm-Up'));
      expect(it.lapPhaseWarmup, equals('Riscaldamento'));
      expect(en.lapPhaseActive, equals('Active'));
      expect(it.lapPhaseActive, equals('Attivo'));
      expect(en.lapPhaseRest, equals('Rest'));
      expect(it.lapPhaseRest, equals('Recupero'));
      expect(en.lapPhaseCooldown, equals('Cool-Down'));
      expect(it.lapPhaseCooldown, equals('Defaticamento'));
      expect(en.lapPhaseNeutral, equals('Unstructured'));
      expect(it.lapPhaseNeutral, equals('Non Strutturato'));
      expect(en.lapApplyPhaseTrimBtn, equals('Apply Phase Trim'));
      expect(it.lapApplyPhaseTrimBtn, equals('Applica Taglio Fasi'));
      expect(en.lapDragTooltip(1, 2, '1.91'), equals('Lap 1 / Lap 2 boundary: 1.91 km'));
      expect(it.lapDragTooltip(1, 2, '1.91'), equals('Confine Lap 1 / Lap 2: 1.91 km'));
      expect(en.lapSyncedFromEditorHint, equals('Synced with Trim & Lap Editor'));
      expect(it.lapSyncedFromEditorHint, equals('Sincronizzato con Editor Taglio e Lap'));
      expect(en.trimLegendGapSpeed, equals('GAP Speed'));
      expect(it.trimLegendGapSpeed, equals('Passo GAP'));
      expect(en.trimLegendHeartRate, equals('Heart Rate'));
      expect(it.trimLegendHeartRate, equals('Freq. Cardiaca'));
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
