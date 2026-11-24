import '../domain/models/app_locale.dart';

class AppStrings {
  final AppLocale locale;

  const AppStrings(this.locale);

  static AppStrings of(AppLocale locale) => AppStrings(locale);

  bool get isIt => locale == AppLocale.it;

  // Header & Brand
  String get appTitle => 'RUNANALYZER';
  String get appSubtitle => isIt ? 'LABORATORIO BIOMECCANICO & COACH' : 'BIOMECHANICS & COACH LAB';
  String get loadSample => isIt ? 'Carica Esempio (24915433799.zip)' : 'Load Sample Run (24915433799.zip)';
  String get uploadFile => isIt ? 'Carica .FIT / .ZIP' : 'Upload .FIT / .ZIP';
  String get profileTooltip => isIt ? 'Gestione Profilo Atleta & Sensori' : 'Runner & Hardware Profile Manager';
  String get sessionRunType => isIt ? 'Tipologia Allenamento' : 'Session Run Type';
  String get autoDetectedBadge => isIt ? 'Rilevato Automaticamente' : 'Auto-Detected';
  String get manualOverrideBadge => isIt ? 'Selezionato Manualmente' : 'Manual Override';
  String get resetToAuto => isIt ? 'Ripristina Auto' : 'Reset to Auto';

  // Banner
  String get runningSession => isIt ? 'SESSIONE DI CORSA' : 'RUNNING SESSION';
  String get distance => isIt ? 'Distanza' : 'Distance';
  String get activeTime => isIt ? 'Tempo Attivo' : 'Active Time';
  String get avgPace => isIt ? 'Passo Medio' : 'Avg Pace';
  String get gradeAdjustedGap => isIt ? 'Passo Pendenza (GAP)' : 'Grade-Adjusted (GAP)';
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
      ? 'Heatmap a 18 colonne per chilometro con valutazione dinamica dei target'
      : '18-column multi-metric split heatmap and dynamic target evaluation';

  // Health Scores & Pillars
  String get tier1Title => isIt
      ? 'Tier 1 — Punteggi di Salute Biomeccanica e Fisiologica'
      : 'Tier 1 — Biomechanical & Physiological Health Scores';
  String get tier1Subtitle => isIt
      ? 'Punteggi compositi 0–100 di laboratorio che valutano economia meccanica e resilienza agli infortuni'
      : 'Holistic 0–100 laboratory composite scores evaluating mechanical economy and injury resilience';
  String get overallHealth => isIt ? 'Salute Biomeccanica Globale' : 'Overall Biomechanical Health';
  String get overallForm => isIt ? 'Forma Globale' : 'Overall Form';
  String get pillarSpringTitle => isIt ? 'Elasticita Massa-Molla' : 'Spring-Mass Elasticity';
  String get pillarEconomyTitle => isIt ? 'Economia Passo e Propulsione' : 'Gait & Propulsion Economy';
  String get pillarSymmetryTitle => isIt ? 'Simmetria Bilaterale' : 'Bilateral Symmetry';
  String get pillarDurabilityTitle => isIt ? 'Tenuta Cardiovascolare e Neuromuscolare' : 'Cardiovascular & Neuromuscular Durability';

  // Status Badges
  String get statusOptimal => isIt ? 'Ottimale' : 'Optimal';
  String get statusMonitor => isIt ? 'Monitorare' : 'Monitor';
  String get statusActionNeeded => isIt ? 'Intervento Richiesto' : 'Action Needed';

  // Virtual Coach
  String get virtualCoachTitle => isIt ? 'Virtual Running Coach — Diagnosi e Prescrizioni a 3 Livelli' : 'Tier 1 — 3-Layer Virtual Running Coach';
  String get virtualCoachSubtitle => isIt
      ? 'Prescrizioni biomeccaniche azionabili: Diagnosi Clinica -> Cue Mentali in Corsa -> Esercizi Correttivi'
      : 'Actionable biomechanical prescriptions: Plain-Language Diagnosis -> In-Run Mental Cues -> Corrective Drills';
  String get biomechanicalStrengths => isIt ? 'PUNTI DI FORZA BIOMECCANICI RILEVATI' : 'OBSERVED BIOMECHANICAL STRENGTHS';
  String get correctivePrescriptions => isIt ? 'PRESCRIZIONI CORRETTIVE PRIORITARIE' : 'PRIORITIZED CORRECTIVE PRESCRIPTIONS';
  String get diagnosisLabel => isIt ? '1. DIAGNOSI BIOMECCANICA' : '1. BIOMECHANICAL DIAGNOSIS';
  String get inRunCuesLabel => isIt ? '2. CUE MENTALI IN CORSA' : '2. IN-RUN MENTAL CUES';
  String get correctiveDrillsLabel => isIt ? '3. ESERCIZI CORRETTIVI E FORZA' : '3. CORRECTIVE DRILLS & STRENGTH';
  String get noPrescriptionsNeeded => isIt ? 'Nessun intervento correttivo prioritario: tutti i parametri sono nei target ottimali!' : 'No corrective actions required: all evaluated parameters are within optimal ranges!';

  // Chart Titles & Subtitles §5.7.B
  String get chart1Title => isIt ? 'Esploratore Serie Temporali Sincronizzate Multi-Traccia' : 'Multi-Stream Synchronized Time-Series Explorer';
  String get chart1Subtitle => isIt ? 'Tracce sincronizzate con profilo altimetrico, bande di soglia e crosshair coordinato' : 'Synchronized telemetry streams with elevation profile backdrop and crosshair';

  String get chart2Title => isIt ? 'Quadrante Meccanica Massa-Molla e Rigidezza (k_leg vs. TCS)' : 'Spring-Mass Mechanics & Stiffness Quadrant (k_leg vs. GCT)';
  String get chart2Subtitle => isIt ? 'Scatter plot k_leg vs TCS con centroidi Inizio (T1) vs Fine (T3) e vettore di deriva da fatica' : 'Scatter plot of k_leg vs. GCT with Early (T1) vs. Late (T3) fatigue drift vector';

  String get chart3Title => isIt ? 'Fasi del Passo, Duty Factor e Trend Overstriding (ORI)' : 'Gait Phase, Duty Factor Ribbon & Overstriding Trend';
  String get chart3Subtitle => isIt ? 'Ripartizione fase di contatto vs volo su ogni split e curva continua di rischio overstriding' : 'Contact vs flight phase breakdown per split with continuous overstriding risk';

  String get chart4Title => isIt ? 'Simmetria Bilaterale TCS (S/D) e Deriva Longitudinale' : 'Left / Right GCT Balance Gauge & Longitudinal Drift';
  String get chart4Subtitle => isIt ? 'Misuratore divergenza 50/50 e barre di simmetria per km per rilevare fatica neuromuscolare' : 'Symmetrical 50/50 balance gauge and split-by-split asymmetry progression';

  String get chart5Title => isIt ? 'Disaccoppiamento Aerobico e Regressione Efficiency Factor (EF)' : 'Aerobic Decoupling & Efficiency Factor (EF) Split Regression';
  String get chart5Subtitle => isIt ? 'Tracce EF_GAP ed EF_Power post-riscaldamento, medie H1 vs H2 e retta di regressione' : 'Post-warmup rolling EF_GAP and EF_Power traces, H1 vs H2 means and regression drift';

  String get chart6Title => isIt ? 'Profilo Biomeccanico Stratificato per Velocita (Fasce di Passo)' : 'Speed-Stratified Biomechanical Profile (Pace Buckets)';
  String get chart6Subtitle => isIt ? 'Metriche biomeccaniche raggruppate per fasce di passo rispetto alle curve teoriche ottimali' : 'Biomechanical metrics grouped into 15s/km pace buckets vs theoretical optimal curves';

  String get chart7aTitle => isIt ? 'Radar Deriva Biomeccanica da Fatica (Inizio T1 vs. Fine T3)' : 'Biomechanical Fatigue Drift Radar (Early T1 vs. Late T3)';
  String get chart7aSubtitle => isIt ? 'Confronto a parita di passo tra primo terzo (T1) e ultimo terzo (T3) su 6 assi biomeccanici' : 'Iso-pace comparison between First Third (T1) and Final Third (T3) across 6 biomechanical axes';

  String get chart7bTitle => isIt ? 'Tabella Heatmap Biomeccanica per Chilometro / Lap' : 'Per-Kilometer / Per-Lap Biomechanical Heatmap Table';
  String get chart7bSubtitle => isIt ? 'Tabella a 18 colonne con colorazione dinamica delle celle e tooltip scientifici a 3 sezioni' : '18-column biomechanical & physiological table with dynamic cell tinting and 3-part tooltips';

  // Splits Table Controls
  String get autoKmSplitsBtn => isIt ? 'Split Automatici 1 km' : 'Auto 1 km Splits';
  String recordedLapsBtn(int count) => isIt ? 'Lap Registrati FIT ($count)' : 'Recorded FIT Laps ($count)';

  // Chart Controls
  String get distanceAxis => isIt ? 'Distanza (km)' : 'Distance (km)';
  String get timeAxis => isIt ? 'Tempo (min)' : 'Time (min)';
  String get rawStream => isIt ? 'Grezzo 1 Hz' : 'Raw 1 Hz';
  String get smoothedStream => isIt ? 'Smussato' : 'Smoothed';

  // Tooltip Section Headers
  String get tooltipSection1 => isIt ? '1. COS\'È' : '1. WHAT IT IS';
  String get tooltipSection2 => isIt ? '2. IMPATTO SULLA CORSA' : '2. RUNNING IMPACT';
  String get tooltipSection3 => isIt ? '3. IL TUO TARGET DINAMICO' : '3. YOUR DYNAMIC TARGET';

  // Profile Manager Modal
  String get profileModalTitle => isIt ? 'GESTIONE PROFILI ATLETA & HARDWARE' : 'RUNNER & HARDWARE PROFILE MANAGER';
  String get importFromFitBtn => isIt ? 'Importa da FIT Caricato' : 'Import from Loaded FIT';
  String get profileNameLabel => isIt ? 'Nome Profilo' : 'Profile Name';
  String get weightLabel => isIt ? 'Peso Corporeo (kg)' : 'Body Mass (kg)';
  String get heightLabel => isIt ? 'Altezza (cm)' : 'Height (cm)';
  String get legLengthLabel => isIt ? 'Lunghezza Arto L0 (cm - opzionale)' : 'Leg Length L0 (cm - optional)';
  String get restingHrLabel => isIt ? 'FC a Riposo (bpm)' : 'Resting HR (bpm)';
  String get maxHrLabel => isIt ? 'FC Massima (bpm)' : 'Max HR (bpm)';
  String get lthrLabel => isIt ? 'Soglia Lattato SAN (bpm)' : 'LTHR (bpm)';
  String get thresholdPaceLabel => isIt ? 'Passo Soglia (mm:ss o s/km)' : 'Threshold Pace (mm:ss or s/km)';
  String get rftpWattsLabel => isIt ? 'Potenza Soglia rFTPw (W - opzionale)' : 'Threshold Power rFTPw (W - optional)';
  String get sensorTierLabel => isIt ? 'LIVELLO POSIZIONAMENTO SENSORE DINAMICHE' : 'SENSOR HARDWARE PLACEMENT TIER';
  String get saveAndApplyBtn => isIt ? 'Salva e Applica' : 'Save & Apply Live';
  String get duplicateBtn => isIt ? 'Duplica' : 'Duplicate';
  String get deleteProfileTooltip => isIt ? 'Elimina Profilo' : 'Delete Profile';
  String get newProfileBtn => isIt ? '+ Nuovo Profilo' : '+ New Profile';

  // Loading & Empty States
  String get loadingTitle => isIt ? 'Analisi Telemetria Corsa & Meccanica Massa-Molla in Corso...' : 'Analyzing Activity Telemetry & Spring-Mass Dynamics...';
  String get noActivityTitle => isIt ? 'NESSUNA ATTIVITA CARICATA' : 'NO ACTIVITY LOADED';
  String get noActivitySubtitle => isIt ? 'Carica un file Garmin .FIT o .ZIP, oppure carica l\'uscita di riferimento per iniziare.' : 'Upload a Garmin .FIT or .ZIP file, or load the built-in reference workout to begin.';
  String get loadSampleActivityBtn => isIt ? 'Carica Corsa di Prova (24915433799.zip)' : 'Load Sample Run (24915433799.zip)';

  // KPI Categories
  String get kpiCat1 => isIt ? '1. Modello Massa-Molla & Ritorno Elastico (Morin 2005)' : '1. Spring-Mass Model & Elastic Recoil (Morin 2005)';
  String get kpiCat2 => isIt ? '2. Dinamiche Temporali & Meccanica di Appoggio' : '2. Temporal Gait & Contact Mechanics';
  String get kpiCat3 => isIt ? '3. Dinamiche Spaziali, Rimbalzo Verticale & Economia' : '3. Spatial Gait, Vertical Bounce & Energy Conversion';
  String get kpiCat4 => isIt ? '4. Simmetria Bilaterale & Deriva di Durabilita' : '4. Bilateral Symmetry & Durability Drift';

  // KPI Card Titles
  String get kpiLegStiffness => isIt ? 'Rigidezza Arto (k_leg)' : 'Leg Stiffness (k_leg)';
  String get kpiVertStiffness => isIt ? 'Rigidezza Verticale (k_vert)' : 'Vertical Stiffness (k_vert)';
  String get kpiPeakForce => isIt ? 'Picco Forza vGRF (F_max)' : 'Peak vGRF (F_max)';
  String get kpiSef => isIt ? 'Frazione Elastica in Appoggio (SEF)' : 'Stance Elastic Fraction (SEF)';

  String get kpiCadence => isIt ? 'Cadenza di Corsa' : 'Running Cadence';
  String get kpiStepLength => isIt ? 'Lunghezza del Passo' : 'Step Length';
  String get kpiGapSpeed => isIt ? 'Velocita / Passo GAP' : 'Grade-Adjusted Pace (GAP)';
  String get kpiRunningEffectiveness => isIt ? 'Running Effectiveness (RE_GAP)' : 'Running Effectiveness (RE_GAP)';

  String get kpiGct => isIt ? 'Tempo Contatto al Suolo (TCS / GCT)' : 'Ground Contact Time (GCT)';
  String get kpiFlightTime => isIt ? 'Tempo di Volo (t_f)' : 'Flight Time (t_f)';
  String get kpiDutyFactor => isIt ? 'Step Duty Factor' : 'Step Duty Factor';
  String get kpiVerticalOscillation => isIt ? 'Oscillazione Verticale' : 'Vertical Oscillation';
  String get kpiVerticalRatio => isIt ? 'Rapporto Verticale (VR)' : 'Vertical Ratio (VR)';
  String get kpiOri => isIt ? 'Rischio Overstriding (ORI)' : 'Overstriding Risk Index (ORI)';

  String get kpiGctBalance => isIt ? 'Bilanciamento TCS (Sin/Des)' : 'L/R Stance Balance';
  String get kpiAsymShift => isIt ? 'Deriva Asimmetria da Fatica' : 'Fatigue Asymmetry Drift';
  String get kpiAerobicDecoupling => isIt ? 'Disaccoppiamento Aerobico (Pa:Hr)' : 'Aerobic Decoupling (Pa:Hr)';
  String get kpiBfdi => isIt ? 'Deriva Biomeccanica da Fatica (BFDI)' : 'Biomechanical Fatigue Drift (BFDI)';
}
