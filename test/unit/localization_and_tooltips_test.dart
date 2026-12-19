import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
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

      // Sprint 7 §10.8.3 + PRD §11.4 Canonical Phase Filter & Discontinuity Glossary
      expect(en.lapFilterEditorTitle, equals('Lap & Phase Filter Editor'));
      expect(it.lapFilterEditorTitle, equals('Editor Lap e Filtro Fasi'));
      expect(en.phaseFilterBarLabel, equals('Analyzed Phases'));
      expect(it.phaseFilterBarLabel, equals('Fasi Analizzate'));
      expect(en.phaseChipWarmup, equals('Warm-Up'));
      expect(it.phaseChipWarmup, equals('Riscaldamento'));
      expect(en.phaseChipActive, equals('Active'));
      expect(it.phaseChipActive, equals('Attivo'));
      expect(en.phaseChipRest, equals('Rest'));
      expect(it.phaseChipRest, equals('Recupero'));
      expect(en.phaseChipCooldown, equals('Cool-Down'));
      expect(it.phaseChipCooldown, equals('Defaticamento'));
      expect(en.phaseChipUnstructured, equals('Unstructured'));
      expect(it.phaseChipUnstructured, equals('Non Strutturato'));
      expect(en.phaseFilterAllLapsBtn, equals('All Laps'));
      expect(it.phaseFilterAllLapsBtn, equals('Tutti i Lap'));
      expect(en.phaseFilterActiveOnlyBtn, equals('Active Only'));
      expect(it.phaseFilterActiveOnlyBtn, equals('Solo Attivi'));
      expect(
        en.phaseFilterSummaryBadge(4, 10, '6.38', '12.10'),
        equals('Analyzing 4/10 laps • 6.38 of 12.10 km'),
      );
      expect(
        it.phaseFilterSummaryBadge(4, 10, '6.38', '12.10'),
        equals('Analisi 4/10 lap • 6.38 su 12.10 km'),
      );
      expect(en.phaseFilterMinOneGuard, equals('At least 1 active lap must remain included'));
      expect(it.phaseFilterMinOneGuard, equals('Almeno 1 lap attivo deve rimanere incluso'));
      expect(
        en.phaseFilterNoActiveSamplesGuard,
        equals('Selected phase contains no active running telemetry'),
      );
      expect(
        it.phaseFilterNoActiveSamplesGuard,
        equals('La fase selezionata non contiene telemetria di corsa attiva'),
      );
      expect(en.lapCtxExcludeLap(2), equals('Exclude Lap 2 from Analysis'));
      expect(it.lapCtxExcludeLap(2), equals('Escludi Lap 2 dall\'Analisi'));
      expect(en.lapCtxIncludeLap(2), equals('Include Lap 2 in Analysis'));
      expect(it.lapCtxIncludeLap(2), equals('Includi Lap 2 in Analysis'.replaceAll('in Analysis', 'nell\'Analisi')));
      expect(en.lapExcludedBadge, equals('Excluded'));
      expect(it.lapExcludedBadge, equals('Escluso'));
      expect(
        en.heuristicCreateLapsBannerTitle,
        equals('Estimated Warm-Up / Cool-Down Detected'),
      );
      expect(
        it.heuristicCreateLapsBannerTitle,
        equals('Riscaldamento / Defaticamento Stimato Rilevato'),
      );
      expect(en.heuristicCreateLapsApplyBtn, equals('Create & Exclude Phase Laps'));
      expect(it.heuristicCreateLapsApplyBtn, equals('Crea ed Escludi Lap di Fase'));
      expect(en.heuristicCreateLapsDismissBtn, equals('Dismiss'));
      expect(it.heuristicCreateLapsDismissBtn, equals('Ignora'));
      expect(
        en.chartDiscontinuityTooltip(1, '0.49'),
        equals('Skipped gap: 1 excluded lap(s) (0.49 km)'),
      );
      expect(
        it.chartDiscontinuityTooltip(1, '0.49'),
        equals('Salto: 1 lap esclusi (0.49 km)'),
      );
      expect(en.chartCrosshairRawCoord('2.15'), equals('Raw 2.15 km'));
      expect(it.chartCrosshairRawCoord('2.15'), equals('Grezzo 2.15 km'));
      expect(
        en.tableSkippedLapsDivider(1, '0.49'),
        equals('1 excluded lap • 0.49 km skipped'),
      );
      expect(
        en.tableSkippedLapsDivider(2, '1.25'),
        equals('2 excluded laps • 1.25 km skipped'),
      );
      expect(
        it.tableSkippedLapsDivider(1, '0.49'),
        equals('1 lap escluso • 0.49 km saltato'),
      );
      expect(
        it.tableSkippedLapsDivider(2, '1.25'),
        equals('2 lap esclusi • 1.25 km saltati'),
      );
      expect(
        en.lapSourceFilteredBadge(LapSource.fitOriginal, 4, 10),
        equals('FIT Laps (4/10)'),
      );
      expect(
        it.lapSourceFilteredBadge(LapSource.fitOriginal, 4, 10),
        equals('Lap FIT (4/10)'),
      );
      expect(
        en.gateWarmupExcludedBadge,
        equals('Warm-Up Gate: 0 min (Warm-Up Lap Excluded)'),
      );
      expect(
        it.gateWarmupExcludedBadge,
        equals('Soglia Riscaldamento: 0 min (Lap Riscaldamento Escluso)'),
      );
      expect(
        en.bfdiInsufficientDistanceBadge,
        equals('Insufficient Distance (< 300 m / 90 s)'),
      );
      expect(
        it.bfdiInsufficientDistanceBadge,
        equals('Distanza Insufficiente (< 300 m / 90 s)'),
      );
      expect(en.decouplingInsufficientDataBadge, equals('Insufficient Data (< 1 min)'));
      expect(it.decouplingInsufficientDataBadge, equals('Dati Insufficienti (< 1 min)'));
      expect(
        en.lapFilterEditorHintBar,
        equals(
          'Drag top pins to adjust laps • Click track to split, merge, label phase, or exclude lap',
        ),
      );
      expect(
        it.lapFilterEditorHintBar,
        equals(
          'Trascina i pin in alto per spostare i lap • Clicca sul tracciato per dividere, unire, cambiare fase o escludere un lap',
        ),
      );
      expect(
        en.mobileLapFilterEditorHintBar,
        equals(
          'Drag pins to move laps • Tap/long-press track or use Edit Laps to edit phases & exclusions',
        ),
      );
      expect(
        it.mobileLapFilterEditorHintBar,
        equals(
          'Trascina i pin per spostare i lap • Tocca/tieni premuto o usa Modifica Lap per gestire fasi ed esclusioni',
        ),
      );
      expect(en.lapSyncedFromFilterEditorHint, equals('Synced with Lap & Phase Filter Editor'));
      expect(it.lapSyncedFromFilterEditorHint, equals('Sincronizzato con Editor Lap e Filtro Fasi'));
      expect(en.phaseChipZeroActiveSuffix, equals('0 active'));
      expect(it.phaseChipZeroActiveSuffix, equals('0 attivi'));
      expect(en.filterAnalyzedTileLabel, equals('Analyzed Selection'));
      expect(it.filterAnalyzedTileLabel, equals('Selezione Analizzata'));
      expect(en.filterExcludedTileLabel, equals('Excluded Laps'));
      expect(it.filterExcludedTileLabel, equals('Lap Esclusi'));
      expect(en.phaseFilterGroupLabel(PhaseFilterGroup.unstructured), equals('Unstructured'));
      expect(
        it.filterGuardrailMessage(FilterGuardrailReason.minOneActiveLapRequired),
        equals('Almeno 1 lap attivo deve rimanere incluso'),
      );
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
      expect(en.trimGateScaledBadge('3.5'), equals('Warm-Up Gate: 3.5 min (Adjusted)'));
      expect(it.trimGateScaledBadge('3.5'), equals('Soglia Riscaldamento: 3.5 min (Adattata)'));
      expect(en.trimWorkBoutDecouplingBadge, equals('Work-Bout Pa:Hr'));
      expect(it.trimWorkBoutDecouplingBadge, equals('Pa:Hr Frazioni Attive'));
      expect(en.trimShortWindowBadge, equals('Short Window (< 10 min)'));
      expect(it.trimShortWindowBadge, equals('Finestra Breve (< 10 min)'));
      expect(en.samplesMenuBtn, equals('Samples'));
      expect(it.samplesMenuBtn, equals('Esempi'));

      // Sprint 5 §8.4 + Sprint 7 Retained Lap Editor Glossary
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
      expect(
        en.lapCtxAddMarker('2.71', '12:45'),
        equals('Add Lap Marker Here (2.71 km • 12:45)'),
      );
      expect(
        it.lapCtxAddMarker('2.71', '12:45'),
        equals('Aggiungi Marcatore Lap Qui (2.71 km • 12:45)'),
      );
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
      expect(
        en.lapDragTooltip(1, 2, '1.91', '09:09', '09:09', '07:06'),
        equals('Lap 1 / Lap 2: 1.91 km • 09:09 (L1: 09:09 | L2: 07:06)'),
      );
      expect(
        it.lapDragTooltip(1, 2, '1.91', '09:09', '09:09', '07:06'),
        equals('Lap 1 / Lap 2: 1.91 km • 09:09 (L1: 09:09 | L2: 07:06)'),
      );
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

        // All 19 columns must be generated
        expect(specs.length, equals(19));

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

      final garminProfile = RunnerProfile.defaultReferenceProfile();
      final raw = ingestor.ingestBytes(bytes, fileName: '24915433799.zip');
      final analyzed = analyzer.analyze(raw, garminProfile);
      final strydRaw = RawFitActivity(
        fileName: raw.fileName,
        fileSizeBytes: raw.fileSizeBytes,
        parsedAt: raw.parsedAt,
        sourceFormat: raw.sourceFormat,
        fileId: raw.fileId,
        session: raw.session,
        laps: raw.laps,
        records: raw.records,
        devices: [
          ...raw.devices.where((d) => d.productId != 2593 && d.deviceType != 30),
          const RawDeviceInfo(
            deviceIndex: 9,
            manufacturerId: 265,
            productId: 1,
            sourceType: 1,
            deviceType: 124,
          ),
        ],
      );
      final strydAnalyzed = analyzer.analyze(strydRaw, garminProfile);

      final garminSpecs = builder.buildAllTooltips(
        activity: analyzed,
        profile: garminProfile,
        runType: SessionRunType.longRun,
        locale: AppLocale.en,
      );
      final strydSpecs = builder.buildAllTooltips(
        activity: strydAnalyzed,
        profile: garminProfile,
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
          expect(
            guide.symbolsLegend,
            isNotEmpty,
            reason: '$chartId (${locale.code}) must include symbols legend',
          );
          for (final entry in guide.symbolsLegend) {
            expect(entry.symbol, isNotEmpty);
            expect(entry.meaning, isNotEmpty);
          }
          if (chartId == 'chart7a_radar') {
            final symbols = guide.symbolsLegend.map((e) => e.symbol).toList();
            expect(symbols, containsAll(['BFDI', 'Δk_leg', 'Δt_c', 'ΔVR', 'Δ|AI_GCT|']));
          }
          if (chartId == 'chart7a_radar' && locale == AppLocale.en) {
            expect(
              guide.whatItShows,
              contains('Stiffness, Flight, GCT, Vertical Economy, Symmetry, and EF_GAP'),
            );
            expect(guide.whatItShows, isNot(contains('Rigidezza')));
            expect(guide.whatItShows, isNot(contains('Volo')));
          }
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

      final itSpecs = builder.buildAllTooltips(
        activity: analyzed,
        profile: profile,
        runType: SessionRunType.longRun,
        locale: AppLocale.it,
      );
      final itHipLeg = itSpecs.last;
      expect(itHipLeg.calibrationDrivers, contains('protezione pendenza >8%'));
      expect(itHipLeg.calibrationDrivers, isNot(contains('guarda pendenza')));
    });
  });
}
