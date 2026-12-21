import '../domain/models/app_locale.dart';
import '../domain/models/detected_hardware.dart';
import '../domain/models/editable_lap.dart';
import '../domain/models/explorer_metric.dart';
import '../domain/models/heuristic_phase_detection.dart';
import '../domain/models/lap_filter_state.dart';
import '../domain/models/lap_inspector_data.dart';
import '../domain/models/propulsion_analysis.dart';
import '../domain/models/raw_fit_activity.dart';
import '../domain/models/runner_profile.dart';
import '../domain/models/session_run_type.dart';
import '../domain/services/lap_editor_service.dart';

class AppStrings {
  final AppLocale locale;

  const AppStrings(this.locale);

  static AppStrings of(AppLocale locale) => AppStrings(locale);

  bool get isIt => locale == AppLocale.it;

  // Header & Brand
  String get appTitle => 'RUNANALYZER';
  String get appSubtitle =>
      isIt ? 'LABORATORIO BIOMECCANICO & COACH' : 'BIOMECHANICS & COACH LAB';
  String get loadSample => isIt
      ? 'Carica Esempio (24915433799.zip)'
      : 'Load Sample Run (24915433799.zip)';
  String get uploadFile =>
      isIt ? 'Carica .FIT / .TCX / .ZIP' : 'Upload .FIT / .TCX / .ZIP';
  String get profileTooltip =>
      isIt ? 'Gestione Profilo Atleta' : 'Runner Profile Manager';
  String get sessionRunType =>
      isIt ? 'Tipologia Allenamento' : 'Session Run Type';
  String get autoDetectedBadge =>
      isIt ? 'Rilevato Automaticamente' : 'Auto-Detected';
  String get manualOverrideBadge =>
      isIt ? 'Selezionato Manualmente' : 'Manual Override';
  String get resetToAuto => isIt ? 'Ripristina Auto' : 'Reset to Auto';

  // Banner
  String get runningSession => isIt ? 'SESSIONE DI CORSA' : 'RUNNING SESSION';
  String get distance => isIt ? 'Distanza' : 'Distance';
  String get activeTime => isIt ? 'Tempo Attivo' : 'Active Time';
  String get avgPace => isIt ? 'Passo Medio' : 'Avg Pace';
  String get gradeAdjustedGap =>
      isIt ? 'Passo Pendenza (GAP)' : 'Grade-Adjusted (GAP)';
  String get elevation => isIt ? 'Dislivello' : 'Elevation';
  String get avgHr => isIt ? 'FC Media' : 'Avg HR';
  String get avgPower => isIt ? 'Potenza Media' : 'Avg Power';

  // Tier Section Headers
  String get tier1HeaderTitle => isIt
      ? 'Sintesi Esecutiva, 16 KPI & Virtual Running Coach'
      : 'Executive Summary, 16 KPIs & Virtual Running Coach';
  String get tier1HeaderSubtitle => isIt
      ? 'Punteggi di salute biomeccanica, indicatori di laboratorio e prescrizioni di coaching clinico'
      : 'Biomechanical health scores, multi-metric laboratory indicators, and automated coaching prescriptions';

  String get tier2HeaderTitle => isIt
      ? 'Esploratore Telemetria Sincronizzata Multi-Traccia (Grafico 1)'
      : 'Synchronized Multi-Stream Telemetry Explorer (Chart 1)';
  String get tier2HeaderSubtitle => isIt
      ? 'Telemetria continua ad alta risoluzione e dinamiche di passo sovrapposte all\'altimetria'
      : 'High-resolution continuous telemetry and pacing dynamics over terrain elevation';

  String get tier3HeaderTitle => isIt
      ? 'Correlazioni Biomeccaniche, Simmetria & Durabilità (Grafici 2–7A)'
      : 'Biomechanical Correlations, Symmetry & Durability Suite (Charts 2–7A)';
  String get tier3HeaderSubtitle => isIt
      ? 'Spazio delle fasi della rigidezza, bilanciamento bilaterale, disaccoppiamento e deriva da fatica'
      : '2D stiffness phase spaces, bilateral balance, metabolic decoupling, and late-run fatigue drift';

  String get tier4HeaderTitle => isIt
      ? 'Matrice Biomeccanica Granulare per Chilometro e Lap (Tabella 7B)'
      : 'Granular Per-Kilometer & Per-Lap Biomechanical Matrix (Chart 7B)';
  String get tier4HeaderSubtitle => isIt
      ? 'Heatmap a 19 colonne per chilometro con valutazione dinamica dei target'
      : '19-column multi-metric split heatmap and dynamic target evaluation';

  // Health Scores & Pillars
  String get tier1Title => isIt
      ? 'Tier 1 — Punteggi di Salute Biomeccanica e Fisiologica'
      : 'Tier 1 — Biomechanical & Physiological Health Scores';
  String get tier1Subtitle => isIt
      ? 'Punteggi compositi 0–100 di laboratorio che valutano economia meccanica e resilienza agli infortuni'
      : 'Holistic 0–100 laboratory composite scores evaluating mechanical economy and injury resilience';
  String get overallHealth =>
      isIt ? 'Salute Biomeccanica Globale' : 'Overall Biomechanical Health';
  String get overallForm => isIt ? 'Forma Globale' : 'Overall Form';
  String get pillarSpringTitle =>
      isIt ? 'Elasticita Massa-Molla' : 'Spring-Mass Elasticity';
  String get pillarEconomyTitle =>
      isIt ? 'Economia Passo e Propulsione' : 'Gait & Propulsion Economy';
  String get pillarSymmetryTitle =>
      isIt ? 'Simmetria Bilaterale' : 'Bilateral Symmetry';
  String get pillarDurabilityTitle => isIt
      ? 'Tenuta Cardiovascolare e Neuromuscolare'
      : 'Cardiovascular & Neuromuscular Durability';

  // Status Badges
  String get statusOptimal => isIt ? 'Ottimale' : 'Optimal';
  String get statusMonitor => isIt ? 'Monitorare' : 'Monitor';
  String get statusActionNeeded =>
      isIt ? 'Intervento Richiesto' : 'Action Needed';

  // Virtual Coach
  String get virtualCoachTitle => isIt
      ? 'Virtual Running Coach — Diagnosi e Prescrizioni a 3 Livelli'
      : 'Tier 1 — 3-Layer Virtual Running Coach';
  String get virtualCoachSubtitle => isIt
      ? 'Prescrizioni biomeccaniche azionabili: Diagnosi Clinica -> Cue Mentali in Corsa -> Esercizi Correttivi'
      : 'Actionable biomechanical prescriptions: Plain-Language Diagnosis -> In-Run Mental Cues -> Corrective Drills';
  String get biomechanicalStrengths => isIt
      ? 'PUNTI DI FORZA BIOMECCANICI RILEVATI'
      : 'OBSERVED BIOMECHANICAL STRENGTHS';
  String get correctivePrescriptions => isIt
      ? 'PRESCRIZIONI CORRETTIVE PRIORITARIE'
      : 'PRIORITIZED CORRECTIVE PRESCRIPTIONS';
  String get diagnosisLabel =>
      isIt ? '1. DIAGNOSI BIOMECCANICA' : '1. BIOMECHANICAL DIAGNOSIS';
  String get inRunCuesLabel =>
      isIt ? '2. CUE MENTALI IN CORSA' : '2. IN-RUN MENTAL CUES';
  String get correctiveDrillsLabel =>
      isIt ? '3. ESERCIZI CORRETTIVI E FORZA' : '3. CORRECTIVE DRILLS & STRENGTH';
  String get noPrescriptionsNeeded => isIt
      ? 'Nessun intervento correttivo prioritario: tutti i parametri sono nei target ottimali!'
      : 'No corrective actions required: all evaluated parameters are within optimal ranges!';

  // Chart Titles & Subtitles §5.7.B
  String get chart1Title => isIt
      ? 'Esploratore Serie Temporali Sincronizzate Multi-Traccia'
      : 'Multi-Stream Synchronized Time-Series Explorer';
  String get chart1Subtitle => isIt
      ? 'Tracce sincronizzate con profilo altimetrico, bande di soglia e crosshair coordinato'
      : 'Synchronized telemetry streams with elevation profile backdrop and crosshair';

  String get chart2Title => isIt
      ? 'Quadrante Meccanica Massa-Molla e Rigidezza (k_leg vs. TCS)'
      : 'Spring-Mass Mechanics & Stiffness Quadrant (k_leg vs. GCT)';
  String get chart2Subtitle => isIt
      ? 'Scatter plot k_leg vs TCS con centroidi Inizio (T1) vs Fine (T3) e vettore di deriva da fatica'
      : 'Scatter plot of k_leg vs. GCT with Early (T1) vs. Late (T3) fatigue drift vector';

  String get chart3Title => isIt
      ? 'Fasi del Passo, Duty Factor e Trend Overstriding (ORI)'
      : 'Gait Phase, Duty Factor Ribbon & Overstriding Trend';
  String get chart3Subtitle => isIt
      ? 'Ripartizione fase di contatto vs volo su ogni split e curva continua di rischio overstriding'
      : 'Contact vs flight phase breakdown per split with continuous overstriding risk';

  String get chart4Title => isIt
      ? 'Simmetria Bilaterale TCS (S/D) e Deriva Longitudinale'
      : 'Left / Right GCT Balance Gauge & Longitudinal Drift';
  String get chart4Subtitle => isIt
      ? 'Misuratore divergenza 50/50 e barre di simmetria per km per rilevare fatica neuromuscolare'
      : 'Symmetrical 50/50 balance gauge and split-by-split asymmetry progression';

  String get chart5Title => isIt
      ? 'Disaccoppiamento Aerobico e Regressione Efficiency Factor (EF)'
      : 'Aerobic Decoupling & Efficiency Factor (EF) Split Regression';
  String get chart5Subtitle => isIt
      ? 'Tracce EF_GAP ed EF_Power post-riscaldamento, medie H1 vs H2 e retta di regressione'
      : 'Post-warmup rolling EF_GAP and EF_Power traces, H1 vs H2 means and regression drift';

  String get chart6Title => isIt
      ? 'Profilo Biomeccanico Stratificato per Velocita (Fasce di Passo)'
      : 'Speed-Stratified Biomechanical Profile (Pace Buckets)';
  String get chart6Subtitle => isIt
      ? 'Metriche biomeccaniche raggruppate per fasce di passo rispetto alle curve teoriche ottimali'
      : 'Biomechanical metrics grouped into 15s/km pace buckets vs theoretical optimal curves';

  String get chart7aTitle => isIt
      ? 'Radar Deriva Biomeccanica da Fatica (Inizio T1 vs. Fine T3)'
      : 'Biomechanical Fatigue Drift Radar (Early T1 vs. Late T3)';
  String get chart7aSubtitle => isIt
      ? 'Confronto a parita di passo tra primo terzo (T1) e ultimo terzo (T3) su 6 assi biomeccanici'
      : 'Iso-pace comparison between First Third (T1) and Final Third (T3) across 6 biomechanical axes';

  String get chart7bTitle => isIt
      ? 'Tabella Heatmap Biomeccanica per Chilometro / Lap'
      : 'Per-Kilometer / Per-Lap Biomechanical Heatmap Table';
  String get chart7bSubtitle => isIt
      ? 'Tabella a 19 colonne con colorazione dinamica delle celle e tooltip scientifici a 3 sezioni'
      : '19-column biomechanical & physiological table with dynamic cell tinting and 3-part tooltips';

  // Splits Table Controls
  String get autoKmSplitsBtn =>
      isIt ? 'Split Automatici 1 km' : 'Auto 1 km Splits';
  String recordedLapsBtn(int count) =>
      isIt ? 'Lap Registrati FIT ($count)' : 'Recorded FIT Laps ($count)';

  // Chart Controls
  String get distanceAxis => isIt ? 'Distanza (km)' : 'Distance (km)';
  String get timeAxis => isIt ? 'Tempo (min)' : 'Time (min)';
  String get rawStream => isIt ? 'Grezzo 1 Hz' : 'Raw 1 Hz';
  String get smoothedStream => isIt ? 'Smussato' : 'Smoothed';

  // Tooltip Section Headers
  String get tooltipSection1 => isIt ? '1. COS\'È' : '1. WHAT IT IS';
  String get tooltipSection2 =>
      isIt ? '2. IMPATTO SULLA CORSA' : '2. RUNNING IMPACT';
  String get tooltipSection3 =>
      isIt ? '3. IL TUO TARGET DINAMICO' : '3. YOUR DYNAMIC TARGET';

  // Profile Manager Modal
  String get profileModalTitle =>
      isIt ? 'GESTIONE PROFILI ATLETA' : 'RUNNER PROFILE MANAGER';
  String get importFromFitBtn =>
      isIt ? 'Importa da FIT Caricato' : 'Import from Loaded FIT';
  String get profileNameLabel => isIt ? 'Nome Profilo' : 'Profile Name';
  String get weightLabel => isIt ? 'Peso Corporeo (kg)' : 'Body Mass (kg)';
  String get heightLabel => isIt ? 'Altezza (cm)' : 'Height (cm)';
  String get legLengthLabel => isIt
      ? 'Lunghezza Arto L0 (cm - opzionale)'
      : 'Leg Length L0 (cm - optional)';
  String get restingHrLabel =>
      isIt ? 'FC a Riposo (bpm)' : 'Resting HR (bpm)';
  String get maxHrLabel => isIt ? 'FC Massima (bpm)' : 'Max HR (bpm)';
  String get lthrLabel =>
      isIt ? 'Soglia Lattato SAN (bpm)' : 'LTHR (bpm)';
  String get thresholdPaceLabel => isIt
      ? 'Passo Soglia (mm:ss o s/km)'
      : 'Threshold Pace (mm:ss or s/km)';
  String get rftpWattsLabel => isIt
      ? 'Potenza Soglia rFTPw (W - opzionale)'
      : 'Threshold Power rFTPw (W - optional)';
  String get sensorTierLabel => isIt
      ? 'LIVELLO POSIZIONAMENTO SENSORE DINAMICHE'
      : 'SENSOR HARDWARE PLACEMENT TIER';
  String get saveAndApplyBtn =>
      isIt ? 'Salva e Applica' : 'Save & Apply Live';
  String get duplicateBtn => isIt ? 'Duplica' : 'Duplicate';
  String get deleteProfileTooltip =>
      isIt ? 'Elimina Profilo' : 'Delete Profile';
  String get newProfileBtn => isIt ? '+ Nuovo Profilo' : '+ New Profile';

  // Loading & Empty States
  String get loadingTitle => isIt
      ? 'Analisi Telemetria Corsa & Meccanica Massa-Molla in Corso...'
      : 'Analyzing Activity Telemetry & Spring-Mass Dynamics...';
  String get noActivityTitle =>
      isIt ? 'NESSUNA ATTIVITÀ CARICATA' : 'NO ACTIVITY LOADED';
  String get noActivitySubtitle => isIt
      ? 'Carica un tuo file attività .FIT, .TCX o .ZIP per avviare l\'analisi biomeccanica.'
      : 'Upload your .FIT, .TCX, or .ZIP activity file to start biomechanical analysis.';
  String get emptyStateUploadCta =>
      isIt ? 'Carica file .FIT / .TCX / .ZIP' : 'Upload .FIT / .TCX / .ZIP File';
  String get emptyStateSamplesDivider => isIt
      ? 'OPPURE SCEGLI UN ALLENAMENTO DI ESEMPIO'
      : 'OR CHOOSE A SAMPLE WORKOUT';
  String get emptyStatePrivacyNotice => isIt
      ? 'Elaborazione 100% locale nel browser — i tuoi file di attività non lasciano mai il tuo dispositivo.'
      : '100% local browser processing — your activity files never leave your device.';
  String get loadSampleActivityBtn => isIt
      ? 'Carica Corsa di Prova (24915433799.zip)'
      : 'Load Sample Run (24915433799.zip)';

  // KPI Categories
  String get kpiCat1 => isIt
      ? '1. Modello Massa-Molla & Ritorno Elastico (Morin 2005)'
      : '1. Spring-Mass Model & Elastic Recoil (Morin 2005)';
  String get kpiCat2 => isIt
      ? '2. Dinamiche Temporali & Meccanica di Appoggio'
      : '2. Temporal Gait & Contact Mechanics';
  String get kpiCat3 => isIt
      ? '3. Dinamiche Spaziali, Rimbalzo Verticale & Economia'
      : '3. Spatial Gait, Vertical Bounce & Energy Conversion';
  String get kpiCat4 => isIt
      ? '4. Simmetria Bilaterale & Deriva di Durabilita'
      : '4. Bilateral Symmetry & Durability Drift';

  // KPI Card Titles
  String get kpiLegStiffness =>
      isIt ? 'Rigidezza Arto (k_leg)' : 'Leg Stiffness (k_leg)';
  String get kpiVertStiffness =>
      isIt ? 'Rigidezza Verticale (k_vert)' : 'Vertical Stiffness (k_vert)';
  String get kpiPeakForce =>
      isIt ? 'Picco Forza vGRF (F_max)' : 'Peak vGRF (F_max)';
  String get kpiSef =>
      isIt ? 'Frazione Elastica in Appoggio (SEF)' : 'Stance Elastic Fraction (SEF)';

  String get kpiCadence => isIt ? 'Cadenza di Corsa' : 'Running Cadence';
  String get kpiStepLength => isIt ? 'Lunghezza del Passo' : 'Step Length';
  String get kpiGapSpeed =>
      isIt ? 'Velocita / Passo GAP' : 'Grade-Adjusted Pace (GAP)';
  String get kpiRunningEffectiveness =>
      isIt ? 'Running Effectiveness (RE_GAP)' : 'Running Effectiveness (RE_GAP)';

  String get kpiGct =>
      isIt ? 'Tempo Contatto al Suolo (TCS / GCT)' : 'Ground Contact Time (GCT)';
  String get kpiFlightTime =>
      isIt ? 'Tempo di Volo (t_f)' : 'Flight Time (t_f)';
  String get kpiDutyFactor => 'Step Duty Factor';
  String get kpiVerticalOscillation =>
      isIt ? 'Oscillazione Verticale' : 'Vertical Oscillation';
  String get kpiVerticalRatio =>
      isIt ? 'Rapporto Verticale (VR)' : 'Vertical Ratio (VR)';
  String get kpiOri =>
      isIt ? 'Rischio Overstriding (ORI)' : 'Overstriding Risk Index (ORI)';

  String get kpiGctBalance =>
      isIt ? 'Bilanciamento TCS (Sin/Des)' : 'L/R Stance Balance';
  String get kpiAsymShift =>
      isIt ? 'Deriva Asimmetria da Fatica' : 'Fatigue Asymmetry Drift';
  String get kpiAerobicDecoupling =>
      isIt ? 'Disaccoppiamento Aerobico (Pa:Hr)' : 'Aerobic Decoupling (Pa:Hr)';
  String get kpiBfdi =>
      isIt ? 'Deriva Biomeccanica da Fatica (BFDI)' : 'Biomechanical Fatigue Drift (BFDI)';

  // Sample Activity Labels (filename-free, clean compact list)
  String get samplesMenuBtn => isIt ? 'Esempi' : 'Samples';
  String get sampleLongRunTitle => isIt
      ? 'Lungo — 28,9 km'
      : 'Long Run — 28.9 km';
  String get sampleThresholdTitle => isIt
      ? '4x1600m Soglia — 12,1 km'
      : '4x1600m Threshold — 12.1 km';
  String get sampleTcxTrackTitle => isIt
      ? 'Corsa in Pista — 10,1 km'
      : 'Track Run — 10.1 km';
  String get sampleFormatFit => 'FIT';
  String get sampleFormatTcxNoRd => isIt ? 'TCX • Senza RD' : 'TCX • No RD';

  // Workout Modality Labels
  String get trimWorkoutTargetPace => isIt ? 'Target Passo' : 'Pace Target';
  String get trimWorkoutTargetHr =>
      isIt ? 'Target Frequenza Cardiaca' : 'Heart Rate Target';
  String get trimWorkoutTargetPower =>
      isIt ? 'Target Potenza' : 'Power Target';
  String get trimWorkoutTargetCadence =>
      isIt ? 'Target Cadenza' : 'Cadence Target';
  String get trimWorkoutTargetOpen => isIt ? 'Target Libero' : 'Open Target';
  String get trimWorkoutTargetMixed => isIt ? 'Target Misti' : 'Mixed Targets';

  String? workoutTargetLabel(WorkoutTargetModality modality) {
    switch (modality) {
      case WorkoutTargetModality.pace:
        return trimWorkoutTargetPace;
      case WorkoutTargetModality.heartRate:
        return trimWorkoutTargetHr;
      case WorkoutTargetModality.power:
        return trimWorkoutTargetPower;
      case WorkoutTargetModality.cadence:
        return trimWorkoutTargetCadence;
      case WorkoutTargetModality.open:
        return trimWorkoutTargetOpen;
      case WorkoutTargetModality.mixed:
        return trimWorkoutTargetMixed;
      case WorkoutTargetModality.none:
        return null;
    }
  }

  // Sprint 7 Canonical Phase Filter & Discontinuity Glossary (§10.8.3 & PRD §11.4)
  String get lapFilterEditorTitle =>
      isIt ? 'Editor Lap e Filtro Fasi' : 'Lap & Phase Filter Editor';
  String get phaseFilterBarLabel =>
      isIt ? 'Fasi Analizzate' : 'Analyzed Phases';
  String get phaseChipWarmup => isIt ? 'Riscaldamento' : 'Warm-Up';
  String get phaseChipActive => isIt ? 'Attivo' : 'Active';
  String get phaseChipRest => isIt ? 'Recupero' : 'Rest';
  String get phaseChipCooldown => isIt ? 'Defaticamento' : 'Cool-Down';
  String get phaseChipUnstructured =>
      isIt ? 'Non Strutturato' : 'Unstructured';
  String get phaseFilterAllLapsBtn => isIt ? 'Tutti i Lap' : 'All Laps';
  String get phaseFilterActiveOnlyBtn => isIt ? 'Solo Attivi' : 'Active Only';

  String phaseFilterSummaryBadge(
    int included,
    int total,
    String analyzedKm,
    String rawKm,
  ) =>
      isIt
          ? 'Analisi $included/$total lap • $analyzedKm su $rawKm km'
          : 'Analyzing $included/$total laps • $analyzedKm of $rawKm km';

  String get phaseFilterMinOneGuard => isIt
      ? 'Almeno 1 lap attivo deve rimanere incluso'
      : 'At least 1 active lap must remain included';

  String get phaseFilterNoActiveSamplesGuard => isIt
      ? 'La fase selezionata non contiene telemetria di corsa attiva'
      : 'Selected phase contains no active running telemetry';

  String lapCtxExcludeLap(int lapIndex) => isIt
      ? 'Escludi Lap $lapIndex dall\'Analisi'
      : 'Exclude Lap $lapIndex from Analysis';

  String lapCtxIncludeLap(int lapIndex) => isIt
      ? 'Includi Lap $lapIndex nell\'Analisi'
      : 'Include Lap $lapIndex in Analysis';

  String get lapExcludedBadge => isIt ? 'Escluso' : 'Excluded';

  String get heuristicCreateLapsBannerTitle => isIt
      ? 'Riscaldamento / Defaticamento Stimato Rilevato'
      : 'Estimated Warm-Up / Cool-Down Detected';

  String get heuristicCreateLapsApplyBtn => isIt
      ? 'Crea ed Escludi Lap di Fase'
      : 'Create & Exclude Phase Laps';

  String get heuristicCreateLapsDismissBtn => isIt ? 'Ignora' : 'Dismiss';

  String chartDiscontinuityTooltip(int skippedCount, String skippedKm) => isIt
      ? 'Salto: $skippedCount lap esclusi ($skippedKm km)'
      : 'Skipped gap: $skippedCount excluded lap(s) ($skippedKm km)';

  String chartCrosshairRawCoord(String rawKm) =>
      isIt ? 'Grezzo $rawKm km' : 'Raw $rawKm km';

  String tableSkippedLapsDivider(int skippedCount, String skippedKm) => isIt
      ? '$skippedCount lap ${skippedCount == 1 ? 'escluso' : 'esclusi'} • $skippedKm km ${skippedCount == 1 ? 'saltato' : 'saltati'}'
      : '$skippedCount excluded ${skippedCount == 1 ? 'lap' : 'laps'} • $skippedKm km skipped';

  String lapSourceFilteredBadge(LapSource source, int included, int total) =>
      lapSourceFilteredBadgeFor(source, included, total);

  String lapSourceFilteredBadgeFor(
    LapSource source,
    int included,
    int total, {
    ActivitySourceFormat format = ActivitySourceFormat.fit,
  }) =>
      '${_lapSourceBaseLabel(source, format: format)} ($included/$total)';

  String get gateWarmupExcludedBadge => isIt
      ? 'Soglia Riscaldamento: 0 min (Lap Riscaldamento Escluso)'
      : 'Warm-Up Gate: 0 min (Warm-Up Lap Excluded)';

  String get bfdiInsufficientDistanceBadge => isIt
      ? 'Distanza Insufficiente (< 300 m / 90 s)'
      : 'Insufficient Distance (< 300 m / 90 s)';

  String get decouplingInsufficientDataBadge => isIt
      ? 'Dati Insufficienti (< 1 min)'
      : 'Insufficient Data (< 1 min)';

  String get lapFilterEditorHintBar => isIt
      ? 'Trascina i pin in alto per spostare i lap • Clicca sul tracciato per dividere, unire, cambiare fase o escludere un lap'
      : 'Drag top pins to adjust laps • Click track to split, merge, label phase, or exclude lap';

  String get mobileLapFilterEditorHintBar => isIt
      ? 'Trascina i pin per spostare i lap • Tocca/tieni premuto o usa Modifica Lap per gestire fasi ed esclusioni'
      : 'Drag pins to move laps • Tap/long-press track or use Edit Laps to edit phases & exclusions';

  String get lapSyncedFromFilterEditorHint => isIt
      ? 'Sincronizzato con Editor Lap e Filtro Fasi'
      : 'Synced with Lap & Phase Filter Editor';

  String get phaseChipZeroActiveSuffix => isIt ? '0 attivi' : '0 active';

  String get filterAnalyzedTileLabel =>
      isIt ? 'Selezione Analizzata' : 'Analyzed Selection';

  String get filterExcludedTileLabel =>
      isIt ? 'Lap Esclusi' : 'Excluded Laps';

  String phaseFilterGroupLabel(PhaseFilterGroup group) {
    switch (group) {
      case PhaseFilterGroup.warmup:
        return phaseChipWarmup;
      case PhaseFilterGroup.active:
        return phaseChipActive;
      case PhaseFilterGroup.rest:
        return phaseChipRest;
      case PhaseFilterGroup.cooldown:
        return phaseChipCooldown;
      case PhaseFilterGroup.unstructured:
        return phaseChipUnstructured;
    }
  }

  String filterGuardrailMessage(FilterGuardrailReason reason) {
    switch (reason) {
      case FilterGuardrailReason.minOneActiveLapRequired:
        return phaseFilterMinOneGuard;
      case FilterGuardrailReason.selectedPhaseHasNoActiveTelemetry:
        return phaseFilterNoActiveSamplesGuard;
      case FilterGuardrailReason.none:
        return '';
    }
  }

  // Retained Shared Phase / Lap / Decoupling Keys
  String get lapPhaseWarmup => phaseChipWarmup;
  String get lapPhaseActive => phaseChipActive;
  String get lapPhaseRest => phaseChipRest;
  String get lapPhaseCooldown => phaseChipCooldown;
  String get lapPhaseNeutral => phaseChipUnstructured;

  String? lapPhaseLabel(LapPhase phase) {
    switch (phase) {
      case LapPhase.warmup:
        return lapPhaseWarmup;
      case LapPhase.active:
        return lapPhaseActive;
      case LapPhase.rest:
      case LapPhase.recovery:
        return lapPhaseRest;
      case LapPhase.cooldown:
        return lapPhaseCooldown;
      case LapPhase.interval:
      case LapPhase.other:
      case LapPhase.unknown:
        return null;
    }
  }

  String trimGateScaledBadge(String mins) => isIt
      ? 'Soglia Riscaldamento: $mins min (Adattata)'
      : 'Warm-Up Gate: $mins min (Adjusted)';

  String get trimWorkBoutDecouplingBadge =>
      isIt ? 'Pa:Hr Frazioni Attive' : 'Work-Bout Pa:Hr';

  String get trimShortWindowBadge =>
      isIt ? 'Finestra Breve (< 10 min)' : 'Short Window (< 10 min)';

  String heuristicConfidenceLabel(HeuristicConfidence confidence) {
    switch (confidence) {
      case HeuristicConfidence.high:
        return isIt ? 'Affidabilità Alta' : 'High Confidence';
      case HeuristicConfidence.medium:
        return isIt ? 'Affidabilità Media' : 'Medium Confidence';
      case HeuristicConfidence.low:
        return isIt
            ? 'Affidabilità Bassa (Solo Passo)'
            : 'Low Confidence (Pace-Only)';
    }
  }

  String heuristicReasonLabel(HeuristicSignalReason reason) {
    switch (reason) {
      case HeuristicSignalReason.coupledPaceAndHr:
        return isIt ? 'Passo GAP + FC Accoppiati' : 'Coupled GAP + HR';
      case HeuristicSignalReason.paceGuided:
        return isIt ? 'Guidato dal Passo GAP' : 'GAP Pace-Guided';
      case HeuristicSignalReason.hrGuided:
        return isIt ? 'Guidato dalla Frequenza Cardiaca' : 'HR-Guided';
      case HeuristicSignalReason.kinematicFallback:
        return isIt
            ? 'Stima Cinematica (Senza FC)'
            : 'Kinematic Estimate (No HR)';
      case HeuristicSignalReason.none:
        return isIt ? 'Nessuno' : 'None';
    }
  }

  String get trimAntiFatigueNote => isIt
      ? 'Deriva finale conservata (Guardia Anti-Fatica attiva)'
      : 'Late-run drift preserved (Anti-Fatigue Guard active)';

  String get lapSourceFitBtn => isIt ? 'Lap FIT' : 'FIT Laps';
  String get tcxLapsBtn => isIt ? 'Lap TCX' : 'TCX Laps';
  String lapSourceFitBtnFor(ActivitySourceFormat format) =>
      format == ActivitySourceFormat.tcx ? tcxLapsBtn : lapSourceFitBtn;
  String get lapSourceAuto1KmBtn => 'Auto 1 km';

  String _lapSourceBaseLabel(
    LapSource source, {
    ActivitySourceFormat format = ActivitySourceFormat.fit,
  }) {
    switch (source) {
      case LapSource.fitOriginal:
        return format == ActivitySourceFormat.tcx ? tcxLapsBtn : lapSourceFitBtn;
      case LapSource.auto1Km:
        return 'Auto 1 km';
      case LapSource.custom:
        return isIt ? 'Lap Personalizzati' : 'Custom Laps';
    }
  }

  String lapSourceBadge(LapSource source, int count) =>
      lapSourceBadgeFor(source, count);

  String lapSourceBadgeFor(
    LapSource source,
    int count, {
    ActivitySourceFormat format = ActivitySourceFormat.fit,
  }) =>
      '${_lapSourceBaseLabel(source, format: format)} ($count)';

  String lapCtxAddMarker(String km, String elapsed) => isIt
      ? 'Aggiungi Marcatore Lap Qui ($km km • $elapsed)'
      : 'Add Lap Marker Here ($km km • $elapsed)';

  String get lapCtxAddMarkerDisabled => isIt
      ? 'Troppo vicino al bordo (lap minimo 50 m)'
      : 'Too close to boundary (min 50 m lap)';

  String lapCtxRemoveMarker(int left, int right) => isIt
      ? 'Rimuovi Separatore (Unisci Lap $left e Lap $right)'
      : 'Remove Marker (Merge Lap $left & Lap $right)';

  String lapCtxChangePhaseHeader(int lapIndex) => isIt
      ? 'Imposta Fase per Lap $lapIndex'
      : 'Set Phase for Lap $lapIndex';

  String lapCtxChangePhaseLeft(int lapIndex) => isIt
      ? 'Imposta Fase per Lap $lapIndex (Sinistra)'
      : 'Set Phase for Lap $lapIndex (Left)';

  String lapCtxChangePhaseRight(int lapIndex) => isIt
      ? 'Imposta Fase per Lap $lapIndex (Destra)'
      : 'Set Phase for Lap $lapIndex (Right)';

  String lapDragTooltip(
    int left,
    int right,
    String km,
    String elapsed,
    String leftDur,
    String rightDur,
  ) =>
      'Lap $left / Lap $right: $km km • $elapsed (L$left: $leftDur | L$right: $rightDur)';

  String get trimLegendGapSpeed => isIt ? 'Passo GAP' : 'GAP Speed';
  String get trimLegendHeartRate => isIt ? 'Freq. Cardiaca' : 'Heart Rate';

  // Mobile & Responsive Web UI Keys (§10.4)
  String mobileChartSwipeLapsHint(int count) => isIt
      ? 'Scorri per vedere tutti i $count lap'
      : 'Swipe to inspect all $count laps';

  String get mobileTableScrollMetricsHint =>
      isIt ? 'Scorri metriche' : 'Scroll metrics';

  String get mobileExplorerTouchHint => isIt
      ? 'Tocca o trascina sul grafico per ispezionare'
      : 'Tap or drag chart to inspect';

  String get mobileEditLapsBtn => isIt ? 'Modifica Lap' : 'Edit Laps';

  String get mobileEditLapsTitle =>
      isIt ? 'Modifica Lap e Fasi' : 'Edit Laps & Phases';

  String get mobileSplitLapBtn => isIt ? 'Dividi' : 'Split';

  String get mobileMergeNextBtn => isIt ? 'Unisci' : 'Merge';

  String get mobileSheetCloseBtn => isIt ? 'Chiudi' : 'Close';

  // Sprint 8 On-Demand Lap GPS Map & Elevation Inspector (§11.6 & PRD §12.4)
  String lapInspectorTitle(int lapIndex) => isIt
      ? 'Lap $lapIndex — Mappa GPS e Altimetria'
      : 'Lap $lapIndex — GPS & Elevation Inspector';

  String get lapInspectorOpenTooltip => isIt
      ? 'Ispeziona Mappa GPS e Profilo Altimetrico del Lap'
      : 'Inspect Lap GPS Map & Elevation Profile';

  String get lapInspectorPrevLap =>
      isIt ? 'Lap Precedente' : 'Previous Lap';

  String get lapInspectorNextLap =>
      isIt ? 'Lap Successivo' : 'Next Lap';

  String get lapInspectorFitLap => isIt ? 'Centra Lap' : 'Fit Lap';

  String get lapInspectorFitRun => isIt ? 'Centra Corsa' : 'Fit Full Run';

  String get lapInspectorMapDark => isIt ? 'Mappa Scura' : 'Dark Map';

  String get lapInspectorMapLight => isIt ? 'Mappa Chiara' : 'Light Map';

  String get lapInspectorColorHighlight =>
      isIt ? 'Evidenziazione' : 'Clean Highlight';

  String get lapInspectorColorGrade => isIt ? 'Pendenza' : 'Grade / Slope';

  String get lapInspectorColorPace => isIt ? 'Passo' : 'Pace';

  String get lapInspectorElevGain =>
      isIt ? 'Dislivello + (+D)' : 'Elev Gain (+D)';

  String get lapInspectorElevLoss =>
      isIt ? 'Dislivello - (-D)' : 'Elev Loss (-D)';

  String get lapInspectorAvgGrade => isIt ? 'Pendenza Media' : 'Avg Grade';

  String get lapInspectorMaxUphill => isIt ? 'Salita Max' : 'Peak Uphill';

  String get lapInspectorMaxDownhill =>
      isIt ? 'Discesa Max' : 'Peak Downhill';

  String get lapInspectorProfileTitle => isIt
      ? 'Profilo Altimetrico e Metriche Sovrapposte'
      : 'Elevation Profile & Telemetry Overlays';

  String get lapInspectorOverlayLimitHint =>
      isIt ? 'Max 2 metriche' : 'Up to 2 overlays';

  String get lapInspectorOverlayGrade => isIt ? 'Pendenza' : 'Grade';

  String get lapInspectorOverlayHr =>
      isIt ? 'Freq. Cardiaca' : 'Heart Rate';

  String get lapInspectorOverlayPower => isIt ? 'Potenza' : 'Power';

  String get lapInspectorOverlayCadence => isIt ? 'Cadenza' : 'Cadence';

  String get lapInspectorOverlayGct => isIt ? 'TCS' : 'GCT';

  String get lapInspectorOverlayGctBalance =>
      isIt ? 'Bilanc. S/D' : 'L/R Balance';

  String get lapInspectorOverlayKleg =>
      isIt ? 'Rigidezza (k_leg)' : 'Leg Stiffness (k_leg)';

  String get lapInspectorIndoorBadge =>
      isIt ? 'Indoor / Nessuna Traccia GPS' : 'Indoor / No GPS Track';

  String get lapInspectorIndoorSubtitle => isIt
      ? 'Nessuna coordinata GPS outdoor valida — il profilo altimetrico e telemetrico resta disponibile qui sotto.'
      : 'No valid outdoor GPS coordinates found — elevation & telemetry profile remains available below.';

  String get lapInspectorGradeSteepDown =>
      isIt ? 'Discesa Ripida (< -4%)' : 'Steep Down (< -4%)';

  String get lapInspectorGradeModDown =>
      isIt ? 'Discesa (-4% / -1.5%)' : 'Down (-4% to -1.5%)';

  String get lapInspectorGradeFlat =>
      isIt ? 'Pianura (-1.5% / +1.5%)' : 'Flat (-1.5% to +1.5%)';

  String get lapInspectorGradeModUp =>
      isIt ? 'Salita (+1.5% / +4%)' : 'Up (+1.5% to +4%)';

  String get lapInspectorGradeSteepUp =>
      isIt ? 'Salita Ripida (> +4%)' : 'Steep Up (> +4%)';

  String get lapInspectorPaceStop => isIt ? 'Fermo / Lento' : 'Stop / Slow';

  String get lapInspectorPaceBelow => isIt ? 'Più Lento' : 'Slower';

  String lapInspectorPaceTarget(
    String runTypeShort,
    String fast,
    String slow,
  ) =>
      'Target ($runTypeShort: $fast–$slow /km)';

  String get lapInspectorPaceBrisk => isIt ? 'Brillante' : 'Brisk';

  String get lapInspectorPaceSurge => isIt ? 'Allungo' : 'Surge';

  String get lapInspectorScrubHint => isIt
      ? 'Passa o trascina sul profilo per scorrere la posizione GPS'
      : 'Hover or drag profile to scrub GPS position';

  String get lapInspectorSensorUnavailable => isIt
      ? 'Dati sensore non disponibili per questo lap'
      : 'Sensor data unavailable for this lap';

  String get lapInspectorTileDarkLabel => isIt ? 'Scura' : 'Dark';

  String get lapInspectorTileDarkTooltip => isIt
      ? 'OpenStreetMap Scuro (Tema Scuro)'
      : 'OpenStreetMap Dark (Dark Theme)';

  String get lapInspectorTileOsmLabel => 'OSM';

  String get lapInspectorTileOsmTooltip => isIt
      ? 'OpenStreetMap Standard (Strade e Punti di Riferimento)'
      : 'OpenStreetMap Standard (Streets & Landmarks)';

  String get lapInspectorTileTopoLabel => 'Topo';

  String get lapInspectorTileTopoTooltip => isIt
      ? 'OpenTopoMap (Curve di Livello, Rilievi e Sentieri)'
      : 'OpenTopoMap (Contours, Hills & Trails)';

  String get lapInspectorMapStyleAriaLabel =>
      isIt ? 'Stile Mappa' : 'Map Style';

  String get lapInspectorColorModeAriaLabel =>
      isIt ? 'Colorazione Traccia' : 'Route Coloring';

  String get lapInspectorZoomInTooltip => isIt ? 'Ingrandisci' : 'Zoom In';

  String get lapInspectorZoomOutTooltip => isIt ? 'Riduci' : 'Zoom Out';

  String get lapInspectorCloseTooltip =>
      isIt ? 'Chiudi Ispettore' : 'Close Inspector';

  String get lapInspectorLocalPrivacyNote => isIt
      ? 'Attività elaborata in locale • Mappe caricate su richiesta'
      : 'Activity parsed locally • Map tiles loaded on demand';

  String get lapInspectorReadoutLapDist => 'Lap';

  String get lapInspectorReadoutAlt => 'Alt';

  String get lapInspectorReadoutGrade => isIt ? 'Pend.' : 'Grade';

  String get lapInspectorReadoutHr => isIt ? 'FC' : 'HR';

  String get lapInspectorReadoutGctBalance => isIt ? 'S/D' : 'L/R';

  String lapInspectorTileLabel(MapTileStyle style) {
    switch (style) {
      case MapTileStyle.darkMatter:
        return lapInspectorTileDarkLabel;
      case MapTileStyle.osm:
        return lapInspectorTileOsmLabel;
      case MapTileStyle.topo:
        return lapInspectorTileTopoLabel;
    }
  }

  String lapInspectorTileTooltip(MapTileStyle style) {
    switch (style) {
      case MapTileStyle.darkMatter:
        return lapInspectorTileDarkTooltip;
      case MapTileStyle.osm:
        return lapInspectorTileOsmTooltip;
      case MapTileStyle.topo:
        return lapInspectorTileTopoTooltip;
    }
  }

  String lapInspectorColorModeLabel(MapRouteColorMode mode) {
    switch (mode) {
      case MapRouteColorMode.highlight:
        return lapInspectorColorHighlight;
      case MapRouteColorMode.grade:
        return lapInspectorColorGrade;
      case MapRouteColorMode.pace:
        return lapInspectorColorPace;
    }
  }

  String lapInspectorOverlayLabel(LapOverlayMetric metric) {
    switch (metric) {
      case LapOverlayMetric.pace:
        return lapInspectorOverlayPace;
      case LapOverlayMetric.gap:
        return lapInspectorOverlayGap;
      case LapOverlayMetric.grade:
        return lapInspectorOverlayGrade;
      case LapOverlayMetric.heartRate:
        return lapInspectorOverlayHr;
      case LapOverlayMetric.efGap:
        return lapInspectorOverlayEfGap;
      case LapOverlayMetric.power:
        return lapInspectorOverlayPower;
      case LapOverlayMetric.reGap:
        return lapInspectorOverlayReGap;
      case LapOverlayMetric.cadence:
        return lapInspectorOverlayCadence;
      case LapOverlayMetric.stepLength:
        return lapInspectorOverlayStepLength;
      case LapOverlayMetric.gct:
        return lapInspectorOverlayGct;
      case LapOverlayMetric.flightTime:
        return lapInspectorOverlayFlightTime;
      case LapOverlayMetric.kLeg:
        return lapInspectorOverlayKleg;
      case LapOverlayMetric.verticalOscillation:
        return lapInspectorOverlayVo;
      case LapOverlayMetric.gctBalance:
        return lapInspectorOverlayGctBalance;
      case LapOverlayMetric.hipDrivePercent:
        return explorerTrackHipDrive;
    }
  }

  String lapInspectorGradeBandLabel(GradeColorBand band) {
    switch (band) {
      case GradeColorBand.steepDownhill:
        return lapInspectorGradeSteepDown;
      case GradeColorBand.moderateDownhill:
        return lapInspectorGradeModDown;
      case GradeColorBand.flat:
        return lapInspectorGradeFlat;
      case GradeColorBand.moderateUphill:
        return lapInspectorGradeModUp;
      case GradeColorBand.steepUphill:
        return lapInspectorGradeSteepUp;
    }
  }

  // Sprint 9: Hardware Auto-Detection, Sensor Placement & Graceful TCX Degradation
  String get hwRecorderLabel => isIt ? 'Dispositivo' : 'Recorder';

  String hwHrOpticalWrist(String recorder) =>
      isIt ? 'FC Ottica da Polso ($recorder)' : 'Optical Wrist HR ($recorder)';

  String get hwHrUnspecified => isIt
      ? 'Frequenza Cardiaca (Sensore Non Specificato)'
      : 'Heart Rate (Source Unspecified)';

  String get hwHrNone => isIt ? 'Nessun Dato FC' : 'No HR Telemetry';

  String get hwPlacementVerified =>
      isIt ? 'Posizione Sensore Verificata' : 'Verified Sensor Placement';

  String get hwPlacementUnknownBadge => isIt
      ? 'Posizione Sensore Sconosciuta (Stima Conservativa)'
      : 'Sensor Placement Unknown (Estimated Fallback)';

  String get hwPlacementUnknownWarning => isIt
      ? 'Impossibile verificare la posizione del sensore Running Dynamics da questo file. Applicato fallback conservativo Tier 4 (Stimato) — interpreta con cautela Δy/VR/SEF, TCS e k_leg (bias ±5–15 ms varia k_leg ~6–9%), offset statico Bilanciamento S/D e soglie Potenza/RE_GAP.'
      : 'Running Dynamics sensor placement could not be verified from this file. Applying conservative Tier 4 (Estimated) fallback — interpret Δy/VR/SEF, GCT & k_leg (±5–15 ms bias shifts k_leg ~6–9%), static L/R Balance offset, and Power/RE_GAP thresholds with caution.';

  String get telemetryNoRdBadge =>
      isIt ? 'Senza Running Dynamics' : 'No Running Dynamics';

  String telemetryPartialPillarsBadge(int available) => isIt
      ? 'Telemetria Parziale ($available/4 Pilastri)'
      : 'Partial Telemetry ($available/4 Pillars)';

  String get telemetryPillarCadenceOnly =>
      isIt ? 'Parziale (Solo Cadenza)' : 'Partial (Cadence Only)';

  String get telemetryPillarCardioOnly =>
      isIt ? 'Parziale (Solo Cardio Pa:Hr)' : 'Partial (Cardio Pa:Hr Only)';

  String get telemetryPillarGeneric => isIt ? 'Parziale' : 'Partial';

  String get telemetryRequiresRd => isIt
      ? 'Richiede Sensore Running Dynamics'
      : 'Requires Running Dynamics Sensor';

  String get telemetryRequiresPower =>
      isIt ? 'Richiede Sensore Potenza' : 'Requires Power Sensor';

  String get coachPartialScopeNote => isIt
      ? 'Le regole biomeccaniche (Rigidezza, Rimbalzo Verticale, Simmetria S/D) richiedono un sensore Running Dynamics. Valutazione attiva su Cadenza e Tenuta Cardiovascolare (Pa:Hr).'
      : 'Biomechanical rules (Stiffness, Vertical Bounce, L/R Symmetry) require a Running Dynamics sensor. Evaluating Cadence & Cardiovascular Durability (Pa:Hr).';

  String get hwDetailsTitle => isIt
      ? 'Hardware e Telemetria Rilevati'
      : 'Detected Hardware & Telemetry';

  String get hwDetailsOpenTooltip => isIt
      ? 'Ispeziona dispositivo, sensori, protocollo e batteria rilevati'
      : 'Inspect detected device, sensors, protocol & battery details';

  String get hwDetailsFormatLabel => isIt ? 'Formato File' : 'Source Format';

  String get hwDetailsExternalSensorsTitle =>
      isIt ? 'Sensori di Corsa Esterni' : 'External Running Sensors';

  String get hwDetailsNoExternalSensors => isIt
      ? 'Nessun sensore di corsa esterno registrato nel file'
      : 'No external running sensors recorded in file';

  String get hwDetailsHrSourceTitle =>
      isIt ? 'Sorgente Frequenza Cardiaca' : 'Heart Rate Source';

  String get hwDetailsPlacementTitle =>
      isIt ? 'Posizionamento Running Dynamics' : 'Running Dynamics Placement';

  String get hwDetailsStreamsTitle =>
      isIt ? 'Tracce Telemetriche Disponibili' : 'Available Telemetry Streams';

  String get hwDetailsProtocolLabel => isIt ? 'Protocollo' : 'Protocol';

  String get hwDetailsFirmwareLabel => 'Firmware';

  String get hwDetailsBatteryLabel => isIt ? 'Batteria' : 'Battery';

  String get hwPlacementWarningDismiss => isIt ? 'Chiudi' : 'Dismiss';

  String get hwPlacementWarningDetailsBtn =>
      isIt ? 'Dettagli Hardware' : 'Details';

  String get chartUnavailableTitle => isIt
      ? 'Telemetria Non Disponibile per Questo File'
      : 'Telemetry Unavailable for This File';

  String get chartUnavailableRdBody => isIt
      ? 'Questo grafico richiede telemetria Running Dynamics (Tempo di Contatto, Oscillazione Verticale o Bilanciamento S/D) da un pod, fascia o orologio compatibile.'
      : 'This chart requires Running Dynamics telemetry (Ground Contact Time, Vertical Oscillation, or L/R Balance) from a compatible pod, chest strap, or watch.';

  String sourceFormatLabel(ActivitySourceFormat format) =>
      format == ActivitySourceFormat.fit
          ? 'Garmin / ANT+ .FIT'
          : 'Training Center XML (.TCX)';

  String hrSourceBannerLabel(DetectedHardwareProfile hw) {
    switch (hw.hrSourceType) {
      case HrSourceType.externalStrap:
        return hw.primaryHrSensor?.displayName ??
            (isIt ? 'Fascia Cardio Esterna' : 'External Chest Strap');
      case HrSourceType.opticalWrist:
        return hwHrOpticalWrist(hw.primaryRecorder.displayName);
      case HrSourceType.unspecified:
        return hwHrUnspecified;
      case HrSourceType.none:
        return hwHrNone;
    }
  }

  String placementTierShortLabel(SensorPlacementTier tier) {
    switch (tier) {
      case SensorPlacementTier.tier1PelvicCoM:
        return 'Tier 1 CoM';
      case SensorPlacementTier.tier2ThoracicStrap:
        return isIt ? 'Tier 2 Fascia' : 'Tier 2 Strap';
      case SensorPlacementTier.tier3Footpod:
        return 'Tier 3 Footpod';
      case SensorPlacementTier.tier4WristOnly:
        return isIt ? 'Tier 4 Polso' : 'Tier 4 Wrist';
    }
  }

  String placementBannerPill(DetectedHardwareProfile hw) {
    switch (hw.placementConfidence) {
      case DetectedPlacementConfidence.noRunningDynamics:
        return telemetryNoRdBadge;
      case DetectedPlacementConfidence.assumedUnknownFallback:
        return hwPlacementUnknownBadge;
      case DetectedPlacementConfidence.verified:
        final tier = hw.inferredPlacementTier;
        if (tier == null) return hwPlacementVerified;
        return '${placementTierShortLabel(tier)} (${isIt ? 'Verificato' : 'Verified'})';
    }
  }

  String placementReasonDescription(PlacementInferenceReason reason) {
    switch (reason) {
      case PlacementInferenceReason.noRunningDynamics:
        return isIt
            ? 'Nessun canale Running Dynamics (TCS, Oscillazione Verticale o Bilanciamento S/D) rilevato nel file.'
            : 'No Running Dynamics telemetry channels (GCT, Vertical Oscillation, or L/R Balance) present in file.';
      case PlacementInferenceReason.pelvicRdPod:
        return isIt
            ? 'Rilevato pod pelvico al baricentro (Garmin Running Dynamics Pod) — soglie biomeccaniche Tier 1 CoM verificate.'
            : 'Waist/pelvic CoM pod detected (Garmin Running Dynamics Pod) — Tier 1 CoM thresholds verified.';
      case PlacementInferenceReason.thoracicRdStrap:
        return isIt
            ? 'Rilevata fascia toracica con Running Dynamics integrato — soglie biomeccaniche Tier 2 verificate.'
            : 'Running Dynamics chest strap detected — Tier 2 thoracic thresholds verified.';
      case PlacementInferenceReason.footpodStryd:
        return isIt
            ? 'Rilevato footpod Stryd su scarpa — attive soglie di stiffness e potenza Stryd (Tier 3 Footpod).'
            : 'Shoe-mounted Stryd footpod detected — Tier 3 Footpod & calibrated Stryd Power thresholds active.';
      case PlacementInferenceReason.footpodOther:
        return isIt
            ? 'Rilevato footpod dinamico da scarpa (ANT+ SDM / RunScribe) — soglie Tier 3 verificate.'
            : 'Shoe-mounted dynamics footpod detected (ANT+ SDM / RunScribe) — Tier 3 Footpod thresholds verified.';
      case PlacementInferenceReason.wristRdCapableWatch:
        return isIt
            ? 'Nessun pod o fascia RD esterno: dinamiche di corsa misurate al polso dall\'orologio — soglie Tier 4 verificate.'
            : 'No external RD pod or RD strap present: wrist-derived Running Dynamics inferred from compatible watch (Tier 4 Verified).';
      case PlacementInferenceReason.unknownFallbackUnverified:
        return hwPlacementUnknownWarning;
    }
  }

  String sensorProtocolLabel(SensorProtocol protocol) {
    switch (protocol) {
      case SensorProtocol.antPlus:
        return 'ANT+';
      case SensorProtocol.ble:
        return 'BLE';
      case SensorProtocol.internal:
        return isIt ? 'Integrato' : 'Built-in';
      case SensorProtocol.unknown:
        return isIt ? 'Sconosciuto' : 'Unknown';
    }
  }

  String fitBatteryStatusLabel(int? status) {
    switch (status) {
      case 1:
        return isIt ? 'Nuova' : 'New';
      case 2:
        return isIt ? 'Buona' : 'Good';
      case 3:
        return 'OK';
      case 4:
        return isIt ? 'Bassa' : 'Low';
      case 5:
        return isIt ? 'Critica' : 'Critical';
      case 6:
        return isIt ? 'In carica' : 'Charging';
      default:
        return isIt ? 'Stato n/d' : 'Status n/a';
    }
  }

  String telemetryStreamLabel(String streamKey) {
    switch (streamKey) {
      case 'gps':
        return 'GPS';
      case 'altitude':
        return isIt ? 'Altitudine' : 'Altitude';
      case 'hr':
        return isIt ? 'FC' : 'HR';
      case 'cadence':
        return isIt ? 'Cadenza' : 'Cadence';
      case 'power':
        return isIt ? 'Potenza' : 'Power';
      case 'gct':
        return isIt ? 'TCS' : 'GCT';
      case 'vo':
        return isIt ? 'Osc. Vert.' : 'Vert. Osc.';
      case 'lr':
        return isIt ? 'Bilanc. S/D' : 'L/R Balance';
      default:
        return streamKey;
    }
  }

  // Tier 3 Interactive Cursor / Touch Inspection Hints
  String get tier3InspectHint => isIt
      ? 'Passa il cursore o trascina sul grafico per ispezionare i valori'
      : 'Hover, tap, or drag on the chart to inspect values';

  String get tier3InspectTapBarHint => isIt
      ? 'Passa il cursore o tocca una barra per ispezionare i valori'
      : 'Hover or tap a bar to inspect values';

  String get tier3InspectRadarHint => isIt
      ? 'Passa il cursore o tocca un asse del radar per confrontare T1 vs T3'
      : 'Hover or tap a radar axis to compare T1 vs T3 values';

  // Sprint 10: Compact Dashboard Summary Bar & Dedicated Lap, Phase & Map Editor Modal (§13.4.4 & §14.4)
  String get lapSummaryEditCta =>
      isIt ? 'Modifica Lap e Mappa' : 'Edit Laps & Map';

  String get lapModalTitle =>
      isIt ? 'Editor Lap, Fasi e Mappa' : 'Lap, Phase & Map Editor';

  String get lapModalApplyBtn =>
      isIt ? 'Applica Modifiche' : 'Apply Changes';

  String get lapModalCancelBtn => isIt ? 'Annulla' : 'Cancel';

  String get lapEditDurationLabel => isIt ? 'Durata' : 'Duration';

  String get lapEditDistanceLabel => isIt ? 'Distanza (km)' : 'Distance (km)';

  String get lapEditSingleLapHint => isIt
      ? 'Dividi prima questo lap per modificarne la lunghezza'
      : 'Split this lap first to adjust individual length';

  String get lapEditLocalShiftHint => isIt
      ? "Sposta il confine col lap successivo (l'ultimo lap sposta l'inizio)"
      : 'Adjusts boundary with next lap (last lap adjusts start boundary)';

  String get lapEditMinDistanceGuard => isIt
      ? 'La lunghezza minima di un lap è 50 m (0,05 km)'
      : 'Minimum lap length is 50 m (0.05 km)';

  String get lapMapHoverHint => isIt
      ? 'Passa sulla timeline o trascina un pin per vedere la posizione GPS'
      : 'Hover timeline or drag a pin to inspect GPS position';

  String get lapModalUnsavedBadge =>
      isIt ? 'Bozza Non Salvata' : 'Unsaved Draft';

  String lapSummaryIncludedCount(int included, int total) =>
      isIt ? '$included / $total lap' : '$included / $total laps';

  String lapModalDraftSummary(
    int included,
    int total,
    String analyzedKm,
    String rawKm,
  ) =>
      isIt
          ? 'Bozza: $included/$total lap • $analyzedKm / $rawKm km'
          : 'Draft: $included/$total laps • $analyzedKm / $rawKm km';

  String lapModalListTitle(int count) =>
      isIt ? 'Lap ($count)' : 'Laps ($count)';

  String lapModalPrecisionEditorTitle(int lapIndex) => isIt
      ? 'Lunghezza di Precisione — Lap $lapIndex'
      : 'Precision Length — Lap $lapIndex';

  String get lapModalSelectLapPrompt => isIt
      ? 'Seleziona un lap dalla lista per modificare durata o distanza'
      : 'Select a lap from the list to edit exact duration or distance';

  String get lapModalFitAllBtn => isIt ? 'Centra Tutto' : 'Fit All';

  String get lapModalResetSectionLabel => isIt ? 'Ripristina' : 'Reset';

  String get lapModalApplyGuardrail => isIt
      ? 'Mantieni almeno 1 lap attivo incluso per applicare le modifiche'
      : 'Keep at least 1 active lap included to apply changes';

  String get lapModalAltitudeLabel => 'Alt';

  String get lapModalElapsedLabel => isIt ? 'Tempo' : 'Time';

  String lapModalPinContextPrefix(String km, String elapsed) =>
      '@ $km km ($elapsed)';

  String lapDragAdjacentPrimary(
    int left,
    String leftDur,
    String leftKm,
    int right,
    String rightDur,
    String rightKm,
  ) =>
      'L$left: $leftDur • $leftKm km  |  L$right: $rightDur • $rightKm km';

  String get lapModalPaceStopLabel => isIt ? 'Fermo' : 'Stop';

  String get lapModalPaceLabel => isIt ? 'Passo' : 'Pace';

  String get lapModalGapLabel => 'GAP';

  String get lapModalHrUnit => 'bpm';

  String get lapModalIndoorSubtitle => isIt
      ? 'Nessuna coordinata GPS outdoor valida — timeline e modifica di lap e lunghezze restano pienamente operativi.'
      : 'No valid outdoor GPS coordinates found — timeline and lap/length editing remain fully operational.';

  String get lapModalDesktopHintBar => isIt
      ? 'Passa per GPS • Clicca/trascina i pin per centrare o spostare i confini • Clicca un lap per modificare, dividere, unire o regolare la durata'
      : 'Hover for GPS • Click/drag pins to focus or shift boundaries • Click a lap to edit, split, merge, or adjust length';

  String get lapModalMobileHintBar => isIt
      ? 'Tocca/trascina i pin per centrare o spostare i confini • Tocca un lap per modificare, dividere, unire o regolare la durata'
      : 'Tap/drag pins to focus or shift boundaries • Tap a lap to edit, split, merge, or adjust length';

  // Sprint 10 v1.9.3: Unified Centered Lap Action Bottom Sheet
  String get lapSheetIncludeInAnalysisLabel =>
      isIt ? "Includi nell'Analisi" : 'Include in Analysis';

  String get lapSheetPhaseSectionLabel => isIt ? 'Fase del Lap' : 'Lap Phase';

  String lapSheetSplitAtBtn(String km) =>
      isIt ? 'Dividi a\n$km km' : 'Split at\n$km km';

  String get lapSheetSplitMidpointBtn =>
      isIt ? 'Dividi a\npunto medio' : 'Split at\nmidpoint';

  String get lapSheetSplitTooShortHint =>
      isIt ? 'Dividi\n(< 100 m)' : 'Split\n(< 100 m)';

  String lapSheetMergeWithPrevBtn(int prevLapIndex) =>
      isIt ? 'Unisci a\nLap $prevLapIndex' : 'Merge with\nLap $prevLapIndex';

  String lapSheetMergeWithNextBtn(int current, int next) =>
      isIt ? 'Unisci a\nLap $next' : 'Merge with\nLap $next';

  // Sprint 10 v1.9.2: Zoomable & Pannable Timeline controls
  String get lapTimelineZoomInTooltip =>
      isIt ? 'Ingrandisci Timeline' : 'Zoom In Timeline';

  String get lapTimelineZoomOutTooltip =>
      isIt ? 'Riduci Timeline' : 'Zoom Out Timeline';

  String get lapTimelineZoomResetTooltip =>
      isIt ? 'Ripristina Zoom Timeline (1.0×)' : 'Reset Timeline Zoom (1.0×)';

  // Sprint 11 v1.10: Elevation-First Lap Track, Unified Chart Zoom & Separated Pace/GAP
  String get lapTrackToggleElevation => isIt ? 'Altimetria' : 'Elevation';

  String get lapTrackTogglePace => isIt ? 'Passo' : 'Pace';

  String get lapTrackToggleHr => isIt ? 'FC' : 'HR';

  String get lapTrackNoElevationTooltip => isIt
      ? 'Nessun Dato Altimetrico (Indoor / Tapis Roulant)'
      : 'No Elevation Data (Indoor / Treadmill)';

  String get lapTrackNoPaceTooltip =>
      isIt ? 'Nessun Dato Passo' : 'No Pace Data';

  String get lapTrackNoHrTooltip => isIt ? 'Nessun Dato FC' : 'No HR Data';

  String get lapTrackGradeLabel => isIt ? 'Pendenza' : 'Grade';

  String get chartZoomInTooltip => isIt ? 'Ingrandisci' : 'Zoom In';

  String get chartZoomOutTooltip => isIt ? 'Riduci' : 'Zoom Out';

  String get chartZoomResetTooltip =>
      isIt ? 'Ripristina Zoom (1.0×)' : 'Reset Zoom (1.0×)';

  String get chartZoomResetLabel => 'Reset';

  String get chartZoomCtrlWheelHint => isIt
      ? 'Ctrl/⌘ + Rotella per zoom • Trascina per spostare'
      : 'Ctrl/⌘ + Scroll to zoom • Drag to pan';

  String get lapInspectorOverlayPace => isIt ? 'Passo' : 'Pace';

  String get lapInspectorOverlayGap => 'GAP';

  String get lapInspectorOverlayGapNoElev =>
      isIt ? 'Richiede Dati Altimetrici' : 'Requires Elevation Data';

  String get lapInspectorUnifiedPaceAxisHint => isIt
      ? 'Asse Condiviso Passo/GAP (min/km)'
      : 'Shared Pace/GAP Axis (min/km)';

  // Sprint 12 v1.11: Tier 2 Chart 1 Free Individual Track Selection & Smart Dual-Axis
  String get explorerMaxTwoHint => isIt ? 'Max 2 tracce' : 'Max 2 tracks';

  String get explorerEmptyTracksHint => isIt
      ? 'Seleziona fino a 2 tracce da sovrapporre'
      : 'Select up to 2 tracks to overlay';

  String get explorerUnifiedPaceGapHint => isIt
      ? 'Asse Condiviso Passo/GAP (min/km)'
      : 'Shared Pace/GAP Axis (min/km)';

  String get explorerInvertedPaceCue =>
      isIt ? 'min/km ↑ più veloce' : 'min/km ↑ faster';

  String get explorerInvertedPaceCueCompact =>
      isIt ? '↑ più veloce' : '↑ faster';

  String get explorerTrackPace => isIt ? 'Passo' : 'Pace';

  String get explorerTrackGap => 'GAP';

  String get explorerTrackGrade => isIt ? 'Pendenza' : 'Grade';

  String get explorerTrackHr => isIt ? 'Freq. Cardiaca' : 'Heart Rate';

  String get explorerTrackEfGap => 'EF (GAP)';

  String get explorerTrackPower => isIt ? 'Potenza' : 'Power';

  String get explorerTrackReGap => 'RE (GAP)';

  String get explorerTrackCadence => isIt ? 'Cadenza' : 'Cadence';

  String get explorerTrackStepLength => isIt ? 'Falcata' : 'Step Length';

  String get explorerTrackGct => isIt ? 'TCS' : 'GCT';

  String get explorerTrackFlightTime => isIt ? 'Volo' : 'Flight Time';

  String get explorerTrackLegStiffness =>
      isIt ? 'Rigidezza (k_leg)' : 'Leg Stiffness';

  String get explorerTrackVo => isIt ? 'Osc. Verticale' : 'Vertical Osc.';

  String get explorerTrackGctBalance => isIt ? 'Bilanc. S/D' : 'L/R Balance';

  String get explorerSensorUnavailable => isIt
      ? 'Dati sensore non disponibili per questa attività'
      : 'Sensor data unavailable for this activity';

  String get explorerRequiresElevationTooltip =>
      isIt ? 'Richiede Dati Altimetrici' : 'Requires Elevation Data';

  String explorerTrackLabel(ExplorerMetric metric) {
    switch (metric) {
      case ExplorerMetric.pace:
        return explorerTrackPace;
      case ExplorerMetric.gap:
        return explorerTrackGap;
      case ExplorerMetric.grade:
        return explorerTrackGrade;
      case ExplorerMetric.heartRate:
        return explorerTrackHr;
      case ExplorerMetric.efGap:
        return explorerTrackEfGap;
      case ExplorerMetric.power:
        return explorerTrackPower;
      case ExplorerMetric.reGap:
        return explorerTrackReGap;
      case ExplorerMetric.cadence:
        return explorerTrackCadence;
      case ExplorerMetric.stepLength:
        return explorerTrackStepLength;
      case ExplorerMetric.gct:
        return explorerTrackGct;
      case ExplorerMetric.flightTime:
        return explorerTrackFlightTime;
      case ExplorerMetric.legStiffness:
        return explorerTrackLegStiffness;
      case ExplorerMetric.verticalOscillation:
        return explorerTrackVo;
      case ExplorerMetric.gctBalance:
        return explorerTrackGctBalance;
      case ExplorerMetric.hipDrivePercent:
        return explorerTrackHipDrive;
    }
  }

  // Sprint 13 v1.12: Per-Lap Run Type Evaluation & Hybrid Tier 1-4 Calibration
  String get runTypePerLap =>
      isIt ? 'Tipo Corsa per Lap' : 'Per-Lap Run Type';

  String get runTypePerLapShort => 'Per-Lap';

  String get runTypePerLapDesc => isIt
      ? 'Ogni lap valutato rispetto alla propria zona d\'intensità'
      : 'Each lap evaluated against its own intensity zone';

  String get runTypeAutoBadge => 'Auto';

  String get runTypeManualBadge => isIt ? 'Manuale' : 'Manual';

  String get kpiTargetPerLap =>
      isIt ? 'Target Per-Lap' : 'Per-Lap Target';

  String get tier4ColRunType => isIt ? 'TIPO' : 'TYPE';

  String get tier4ColRunTypeTooltip => isIt
      ? 'Tipo Corsa effettivo per questo lap (Verde = Auto, Ambra = Manuale)'
      : 'Effective Run Type for this lap (Green = Auto, Amber = Manual)';

  String get tier4HeaderPerLapHint => isIt
      ? 'Valutato per lap in base al Tipo Corsa di ciascun lap'
      : 'Evaluated per lap using each lap\'s Run Type';

  String get lapEditorRunTypeLabel =>
      isIt ? 'Tipo Corsa Lap' : 'Lap Run Type';

  String get lapEditorRunTypeAutoHint => isIt
      ? 'Rilevato automaticamente da GAP e FC stazionaria del lap'
      : 'Auto-detected from lap GAP & steady HR';

  String get lapEditorRunTypeAutoSwitchHint => isIt
      ? 'Modificare il tipo corsa di un lap attiva la modalità Per-Lap all\'applicazione'
      : 'Changing a lap\'s run type activates Per-Lap mode when you click Apply';

  String get lapEditorResetRunTypesBtn =>
      isIt ? 'Ripristina Tipi (Auto)' : 'Reset Lap Types (Auto)';

  String get lapInspectorPerLapBadge => isIt ? 'Target Lap' : 'Lap Target';

  String perLapSummaryMixPill(Map<SessionRunType, int> counts) {
    if (counts.isEmpty) return runTypePerLapShort;
    final parts = [
      for (final e in counts.entries)
        '${e.value}×${e.key.shortLabel(locale)}',
    ];
    return '$runTypePerLapShort: ${parts.join(' • ')}';
  }

  String perLapHeaderTooltip(
    Map<SessionRunType, int> counts, {
    required bool isAuto,
  }) {
    final modeTag = isAuto ? runTypeAutoBadge : runTypeManualBadge;
    final mix = counts.entries
        .map((e) => '${e.value}×${e.key.shortLabel(locale)}')
        .join(', ');
    if (mix.isEmpty) {
      return '$runTypePerLap ($modeTag) — $runTypePerLapDesc';
    }
    return isIt
        ? '$runTypePerLap ($modeTag) — $mix. Modifica i singoli lap nell\'Editor Lap.'
        : '$runTypePerLap ($modeTag) — $mix. Edit individual laps in Lap Editor.';
  }

  String lapEditorRunTypeTelemetryContext(
    double avgGapPaceSecPerKm,
    double? avgHrBpm,
    int activeSampleCount,
  ) {
    final String gapPart;
    if (activeSampleCount == 0 ||
        avgGapPaceSecPerKm <= 0.0 ||
        !avgGapPaceSecPerKm.isFinite) {
      gapPart = isIt ? 'Fermo / 0 attivi' : 'Standing / 0 active';
    } else {
      final totalSec = avgGapPaceSecPerKm.round();
      final m = totalSec ~/ 60;
      final s = totalSec % 60;
      gapPart = 'GAP $m:${s.toString().padLeft(2, '0')}/km';
    }
    final hrPart =
        avgHrBpm != null ? '${avgHrBpm.round()} bpm' : (isIt ? '— bpm' : '— bpm');
    return '$gapPart • $hrPart';
  }

  // Sprint 14 v1.13: External LLM Deep-Analysis Prompt Export
  String get llmExportCardTitle => isIt
      ? 'Analisi Approfondita con LLM Esterno'
      : 'Deep Analysis with External LLM';

  String get llmExportCardSubtitle => isIt
      ? 'Telemetria grezza imparziale, tutti i lap e note sensori — privacy-safe e ottimizzato per token'
      : 'Unbiased raw telemetry, all laps & sensor caveats — privacy-safe & token-optimized';

  String get llmExportResolutionLabel =>
      isIt ? 'Granularità Telemetria' : 'Telemetry Granularity';

  String llmExportResAuto(int sec) => 'Auto (${sec}s)';

  String get llmExportRes10s => '10s';

  String get llmExportRes30s => '30s';

  String get llmExportResLapsOnly => isIt ? 'Solo Lap' : 'Laps Only';

  String _formatThousands(int value) {
    final sep = isIt ? '.' : ',';
    final s = value.abs().toString();
    final buf = StringBuffer();
    if (value < 0) buf.write('-');
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) {
        buf.write(sep);
      }
      buf.write(s[i]);
    }
    return buf.toString();
  }

  String llmExportTokensEst(int tokens, int rows) {
    final tok = _formatThousands(tokens);
    final rowStr = _formatThousands(rows);
    return isIt
        ? '~$tok token • $rowStr righe'
        : '~$tok tokens • $rowStr rows';
  }

  String llmExportTokensLapsOnly(int tokens, int laps) {
    final tok = _formatThousands(tokens);
    return isIt ? '~$tok token • $laps lap' : '~$tok tokens • $laps laps';
  }

  String get llmExportCopyBtn =>
      isIt ? 'Copia Prompt Compatto' : 'Copy Compact Prompt';

  String get llmExportCopiedBtn => isIt ? 'Copiato!' : 'Copied!';

  String llmExportCopiedToast(int tokens) {
    final tok = _formatThousands(tokens);
    return isIt
        ? 'Prompt copiato negli appunti (~$tok token)'
        : 'Prompt copied to clipboard (~$tok tokens)';
  }

  String get llmExportDownload1HzBtn =>
      isIt ? 'Scarica Completo 1 Hz (.txt)' : 'Download Full 1 Hz (.txt)';

  String get llmExportDownload1HzHint => isIt
      ? 'Ideale da allegare a ChatGPT / Claude / Gemini con Code Interpreter'
      : 'Best for attaching to ChatGPT / Claude / Gemini Code Interpreter';

  String llmExportDownload1HzMetaHint(int rawRecords) {
    final approxKb = ((rawRecords * 56) / 1024.0).round();
    final recStr = _formatThousands(rawRecords);
    return isIt
        ? '$llmExportDownload1HzHint ($recStr righe, ~$approxKb KB)'
        : '$llmExportDownload1HzHint ($recStr rows, ~$approxKb KB)';
  }

  String get llmExportPrivacyBadge => isIt
      ? 'Privacy-Safe (Senza coordinate GPS, ID o nome)'
      : 'Privacy-Safe (No GPS coords, IDs, or name)';

  String get llmExportZeroDerivedBadge =>
      isIt ? 'Zero Dati Derivati' : 'Zero Derived Metrics';

  String get llmExportPreviewBtn => isIt ? 'Anteprima' : 'Preview';

  String get llmExportPreviewTitle =>
      isIt ? 'Anteprima Prompt LLM' : 'LLM Prompt Preview';

  String llmExportPreviewLapsChip(int count) =>
      isIt ? '$count lap' : '$count ${count == 1 ? 'lap' : 'laps'}';

  String llmExportPreviewCaveatsChip(int count) => isIt
      ? '$count ${count == 1 ? 'avvertenza' : 'avvertenze'}'
      : '$count ${count == 1 ? 'caveat' : 'caveats'}';

  String get llmExportClipboardFallbackHint => isIt
      ? 'La copia automatica negli appunti è stata bloccata dal browser. Seleziona e copia manualmente il prompt qui sotto.'
      : 'Automatic clipboard copy was blocked by the browser. Select and copy the prompt manually below.';

  String get llmExportCloseBtn => isIt ? 'Chiudi' : 'Close';

  // Sprint 15 v1.14: Smart Lap Division, Terrain Slope Tags & Propulsion Analysis
  String get lapModalLapsSectionLabel => isIt ? 'Lap' : 'Laps';

  String get lapEditorClearAllBtn => isIt ? 'Lap Unico' : 'Single Lap';

  String get lapEditorClearAllTooltip => isIt
      ? 'Unisci tutti i lap in 1 lap unico (tela bianca)'
      : 'Collapse all laps into 1 full-run lap (blank canvas)';

  String get lapEditorAlreadySingleLapTooltip => isIt
      ? 'Già un singolo lap sull\'intera corsa'
      : 'Already a single full-run lap';

  String get lapEditorAutoGradeBtn =>
      isIt ? 'Lap per Pendenza' : 'Split by Grade';

  String get lapEditorAutoGradeTooltip => isIt
      ? 'Dividi automaticamente su creste, valli e cambi di pendenza (Bilanciato)'
      : 'Auto-split laps at major crests, valleys & slope changes (Balanced)';

  String get lapEditorAutoGradeNoElevationTooltip => isIt
      ? 'Nessun Dato Altimetrico (Indoor / Tapis Roulant)'
      : 'No Elevation Data (Indoor / Treadmill)';

  String get lapEditorAutoGradeFlatNotice => isIt
      ? 'Nessuna variazione altimetrica significativa rilevata (Percorso pianeggiante)'
      : 'No significant elevation changes detected (Flat course)';

  String lapEditorAutoGradeApplied(
    int count, [
    GradeSplitGranularity granularity = GradeSplitGranularity.balanced,
  ]) {
    final gLabel = gradeGranularityLabel(granularity);
    return isIt
        ? 'Creati $count lap per pendenza ($gLabel)'
        : 'Created $count terrain laps ($gLabel)';
  }

  String get gradeGranularityMacro => 'Macro';
  String get gradeGranularityBalanced => isIt ? 'Bilanciato' : 'Balanced';
  String get gradeGranularityDetailed => isIt ? 'Dettagliato' : 'Detailed';

  String gradeGranularityLabel(GradeSplitGranularity granularity) {
    switch (granularity) {
      case GradeSplitGranularity.macro:
        return gradeGranularityMacro;
      case GradeSplitGranularity.balanced:
        return gradeGranularityBalanced;
      case GradeSplitGranularity.detailed:
        return gradeGranularityDetailed;
    }
  }

  String get gradeGranularityMacroHint =>
      isIt ? 'Solo grandi salite e discese' : 'Major climbs & descents only';
  String get gradeGranularityBalancedHint => isIt
      ? 'Creste, valli e cambi netti di pendenza'
      : 'Crests, valleys & clear slope changes';
  String get gradeGranularityDetailedHint => isIt
      ? 'Include salite brevi e ondulazioni'
      : 'Includes shorter hills & rolling undulations';

  String gradeGranularityHint(GradeSplitGranularity granularity) {
    switch (granularity) {
      case GradeSplitGranularity.macro:
        return gradeGranularityMacroHint;
      case GradeSplitGranularity.balanced:
        return gradeGranularityBalancedHint;
      case GradeSplitGranularity.detailed:
        return gradeGranularityDetailedHint;
    }
  }

  String get terrainTagSteepClimb => isIt ? 'Salita Ripida' : 'Steep Climb';
  String get terrainTagGentleClimb => isIt ? 'Salita Leggera' : 'Gentle Climb';
  String get terrainTagFlat => isIt ? 'Piano' : 'Flat';
  String get terrainTagGentleDescent =>
      isIt ? 'Discesa Leggera' : 'Gentle Descent';
  String get terrainTagSteepDescent =>
      isIt ? 'Discesa Ripida' : 'Steep Descent';

  String terrainTagLabel(LapTerrainCategory category) {
    switch (category) {
      case LapTerrainCategory.steepClimb:
        return terrainTagSteepClimb;
      case LapTerrainCategory.gentleClimb:
        return terrainTagGentleClimb;
      case LapTerrainCategory.flat:
        return terrainTagFlat;
      case LapTerrainCategory.gentleDescent:
        return terrainTagGentleDescent;
      case LapTerrainCategory.steepDescent:
        return terrainTagSteepDescent;
    }
  }

  String get propulsionChartTitle => isIt
      ? 'Corsa d\'Anca vs. Corsa di Gamba'
      : 'Hip-Driven vs. Leg-Driven Propulsion';

  String get propulsionChartSubtitle => isIt
      ? 'Stima per lap del pattern di propulsione compensata per pendenza (% Anca vs. % Gamba)'
      : 'Per-lap grade-compensated biomechanical propulsion pattern likelihood (Hip % vs. Leg %)';

  String get propulsionHipLabel => isIt ? 'Corsa d\'Anca' : 'Hip-Driven';
  String get propulsionLegLabel => isIt ? 'Corsa di Gamba' : 'Leg-Driven';
  String get propulsionBalancedLabel =>
      isIt ? 'Bilanciata / Mista' : 'Balanced / Hybrid';

  String get propulsionHipShort => isIt ? 'A' : 'H';
  String get propulsionLegShort => isIt ? 'G' : 'L';

  String get propulsionConfidenceHigh => isIt
      ? 'Alta Affidabilità (Sensore RD)'
      : 'High Confidence (CoM / RD Sensor)';

  String get propulsionConfidenceWrist =>
      isIt ? 'Stimato (RD da Polso)' : 'Estimated (Wrist RD)';

  String get propulsionDisclaimer => isIt
      ? 'Stima biomeccanica basata sulla cinematica Running Dynamics (non EMG diretta o analisi 3D).'
      : 'Biomechanical likelihood estimated from Running Dynamics kinematics (not direct EMG or 3D joint angles).';

  String get propulsionSteepSlopeNote => isIt
      ? 'Pendenza elevata (>8%): prevale la meccanica del terreno'
      : 'Steep slope (>8%): terrain mechanics dominate';

  String get propulsionDriversHeading => isIt
      ? 'Fattori Biomeccanici Principali'
      : 'Key Biomechanical Drivers';

  String get explorerTrackHipDrive =>
      isIt ? 'Spinta Anca %' : 'Hip Drive %';

  String get tier4ColHipLeg => isIt ? 'ANCA/GAMBA' : 'HIP/LEG';

  String get propulsionNoRdMsg => isIt
      ? 'Richiede Sensore Running Dynamics (TCS e Oscillazione Verticale)'
      : 'Requires Running Dynamics Sensor (GCT & Vertical Oscillation)';

  String get propulsionAvgGradeLabel => isIt ? 'Pend. Media' : 'Avg Grade';

  String get propulsionMeanLabel =>
      isIt ? 'Media Sessione' : 'Session Mean';

  String propulsionBiasLabel(PropulsionPatternBias bias) {
    switch (bias) {
      case PropulsionPatternBias.hipDriven:
        return propulsionHipLabel;
      case PropulsionPatternBias.balanced:
        return propulsionBalancedLabel;
      case PropulsionPatternBias.legDriven:
        return propulsionLegLabel;
    }
  }

  String propulsionConfidenceLabel(PropulsionConfidence confidence) {
    switch (confidence) {
      case PropulsionConfidence.high:
        return propulsionConfidenceHigh;
      case PropulsionConfidence.estimatedWrist:
        return propulsionConfidenceWrist;
      case PropulsionConfidence.unavailable:
        return propulsionNoRdMsg;
    }
  }

  String propulsionDriverTag(PropulsionDriver driver) {
    final isHip = driver.direction == PropulsionDirection.hip;
    switch (driver.factor) {
      case PropulsionFactor.brakingCompactness:
        final val = driver.observedValue.toStringAsFixed(0);
        if (isHip) {
          return isIt
              ? 'Falcata compatta (ORI $val)'
              : 'Compact stride (ORI $val)';
        }
        return isIt
            ? 'Frenata anteriore (ORI $val)'
            : 'Anterior braking (ORI $val)';
      case PropulsionFactor.horizontalProjection:
        final val = driver.observedValue.toStringAsFixed(1);
        if (isHip) {
          return isIt
              ? 'Spinta orizzontale (VR $val%)'
              : 'Horizontal glide (VR $val%)';
        }
        return isIt
            ? 'Rimbalzo verticale (VR $val%)'
            : 'Vertical bounce (VR $val%)';
      case PropulsionFactor.legStiffness:
        final val = driver.observedValue.toStringAsFixed(1);
        if (isHip) {
          return isIt
              ? 'Molla elastica ($val kN/m)'
              : 'Elastic spring ($val kN/m)';
        }
        return isIt
            ? 'Molla cedevole ($val kN/m)'
            : 'Yielding spring ($val kN/m)';
      case PropulsionFactor.stanceCrispness:
        final val = driver.observedValue.toStringAsFixed(0);
        if (isHip) {
          return isIt
              ? 'Appoggio reattivo (TCS $val ms)'
              : 'Crisp contact (GCT $val ms)';
        }
        return isIt
            ? 'Appoggio prolungato (TCS $val ms)'
            : 'Prolonged contact (GCT $val ms)';
      case PropulsionFactor.propulsionEffectiveness:
        final val = driver.observedValue.toStringAsFixed(2);
        if (isHip) {
          return isIt
              ? 'Alta efficacia (RE $val)'
              : 'High effectiveness (RE $val)';
        }
        return isIt
            ? 'Bassa efficacia (RE $val)'
            : 'Low effectiveness (RE $val)';
    }
  }

  String propulsionScrubReadout(double? hipPct) {
    if (hipPct == null || !hipPct.isFinite) return '—';
    final hip = hipPct.round().clamp(0, 100);
    final leg = 100 - hip;
    return isIt ? 'Anca $hip% / Gamba $leg%' : 'Hip $hip% / Leg $leg%';
  }

  // v1.15.1 Quick UX Enhancement: Direct Lap Inspector Access from Tier 2
  String explorerInspectLapBtn(int lapIndex) =>
      isIt ? 'Ispeziona Lap $lapIndex' : 'Inspect Lap $lapIndex';

  String explorerInspectLapShortBtn(int lapIndex) => 'Lap $lapIndex';

  String get explorerDesktopInspectHint => isIt
      ? 'Clicca un lap sul grafico per Mappa GPS e Altimetria'
      : 'Click any lap on chart for GPS & Elevation Inspector';

  String get explorerTouchInspectHint => isIt
      ? 'Tocca o trascina per scorrere • Tocca Lap per mappa e altimetria'
      : 'Tap or drag to scrub • Tap Lap button for GPS & elevation';

  // Sprint 17 (v1.16): Lap Inspector 15-Metric Parity, 1D Zoom, Loading UX & Exclusive Accordion (§20.4.2)
  String get lapInspectorOverlayEfGap => 'EF (GAP)';
  String get lapInspectorOverlayReGap => 'RE (GAP)';
  String get lapInspectorOverlayStepLength => isIt ? 'Falcata' : 'Step Length';
  String get lapInspectorOverlayFlightTime => isIt ? 'Volo' : 'Flight Time';
  String get lapInspectorOverlayVo => isIt ? 'Osc. Verticale' : 'Vertical Osc.';

  String get lapInspectorZoomHint => isIt
      ? 'Ctrl/⌘ + Rotella per zoom • Trascina per spostare'
      : 'Ctrl/⌘ + Scroll to zoom • Drag to pan';

  String get uploadLoadingTitle =>
      isIt ? 'Analisi attività in corso…' : 'Analyzing activity…';
  String get uploadLoadingSubtitle => isIt
      ? 'Lettura telemetria, pulizia segnali e calcolo biomeccanica'
      : 'Parsing telemetry, cleaning signals & computing biomechanics';
  String get uploadLoadingTopbarStatus => isIt ? 'Caricamento…' : 'Loading…';

  // Sprint 18 (PRD §23.4 — Accordion UX Clarity)
  String get accordionActionExpand => isIt ? 'Apri' : 'Expand';
  String get accordionActionCollapse => isIt ? 'Chiudi' : 'Collapse';

  String get accordionTier1PlainTitle => isIt
      ? 'Valutazione, 16 KPI e Virtual Coach'
      : 'Health Score, 16 KPIs & Virtual Coach';
  String get accordionTier2PlainTitle => isIt
      ? 'Andamento Corsa nel Tempo (15 Metriche)'
      : 'Run Telemetry Timeline (15 Metrics)';
  String get accordionTier3PlainTitle => isIt
      ? 'Analisi Biomeccanica, Simmetria e Fatica'
      : 'Biomechanics, Symmetry & Fatigue';
  String get accordionTier4PlainTitle => isIt
      ? 'Tabella Dettaglio per Lap e Chilometro'
      : 'Per-Lap & Per-Km Detailed Table';

  String accordionChipScore(int score) =>
      isIt ? 'Punteggio $score/100' : 'Score $score/100';
  String get accordionChip16Kpis => isIt ? '16 KPI' : '16 KPIs';
  String get accordionChipVirtualCoach => 'Virtual Coach';
  String accordionChipVirtualCoachCount(int count) => 'Virtual Coach ($count)';
  String get accordionChipMultiMetricChart =>
      isIt ? 'Grafico Multi-Metrica' : 'Multi-Metric Chart';
  String get accordionChipElevation => isIt ? 'Altimetria' : 'Elevation';
  String get accordionChipClickLapMap =>
      isIt ? 'Click su Lap -> Mappa' : 'Click Lap -> Map';
  String get accordionChip7Charts => isIt ? '7 Grafici' : '7 Charts';
  String get accordionChipStiffness => isIt ? 'Rigidità' : 'Stiffness';
  String get accordionChipLrSymmetry => isIt ? 'Simmetria S/D' : 'L/R Symmetry';
  String get accordionChipHipVsLeg => isIt ? 'Spinta Anca/Gamba' : 'Hip vs Leg';
  String get accordionChipDecoupling => isIt ? 'Deriva' : 'Decoupling';
  String get accordionChipFatigue => isIt ? 'Fatica' : 'Fatigue';
  String accordionChipLapsPlural(int count) =>
      isIt ? '$count Lap' : '$count Laps';
  String get accordionChipLapsSingular => '1 Lap';
  String accordionChipLaps(int count) =>
      count == 1 ? accordionChipLapsSingular : accordionChipLapsPlural(count);
  String get accordionChipHeatmapTable =>
      isIt ? 'Tabella Heatmap' : 'Heatmap Table';
  String get accordionChipLapMapProfile =>
      isIt ? 'Dettaglio & Mappa Lap' : 'Lap Map & Profile';

  String accordionTierHeadingBody(int tierIndex) {
    switch (tierIndex) {
      case 1:
        return accordionTier1PlainTitle;
      case 2:
        return accordionTier2PlainTitle;
      case 3:
        return accordionTier3PlainTitle;
      case 4:
        return accordionTier4PlainTitle;
      default:
        return '';
    }
  }

  String get accordionTier1Title => 'TIER 1 • ${accordionTierHeadingBody(1)}';
  String get accordionTier2Title => 'TIER 2 • ${accordionTierHeadingBody(2)}';
  String get accordionTier3Title => 'TIER 3 • ${accordionTierHeadingBody(3)}';
  String get accordionTier4Title => 'TIER 4 • ${accordionTierHeadingBody(4)}';

  String get accordionExpandHint =>
      isIt ? 'Tocca per espandere la sezione' : 'Tap to expand section';
  String get accordionCollapseHint =>
      isIt ? 'Tocca per comprimere la sezione' : 'Tap to collapse section';
}
