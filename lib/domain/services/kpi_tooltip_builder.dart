import 'dart:math' as math;

import '../models/app_locale.dart';
import '../models/detected_hardware.dart';
import '../models/runner_profile.dart';
import '../models/session_run_type.dart';
import 'threshold_evaluator.dart';

/// Specification model for rich 3-zone KPI & Pillar tooltips.
class MetricTooltipSpec {
  final String title;
  final String? formula;
  final String whatItIs;
  final String runningImpact;
  final String optimalRange;
  final String monitorRange;
  final String actionNeededRange;
  final String calibrationDrivers;

  const MetricTooltipSpec({
    required this.title,
    this.formula,
    required this.whatItIs,
    required this.runningImpact,
    required this.optimalRange,
    required this.monitorRange,
    required this.actionNeededRange,
    required this.calibrationDrivers,
  });

  /// Computed dynamic target string combining the 3 zones and calibration drivers.
  String get dynamicTarget =>
      '$optimalRange\n$monitorRange\n$actionNeededRange\n$calibrationDrivers';
}

/// Pure-Dart builder generating structured 3-zone tooltips for Tier 1
/// (5 Health Score & Pillar gauges + 16 KPI cards).
class KpiTooltipBuilder {
  final ThresholdEvaluator evaluator;

  const KpiTooltipBuilder({this.evaluator = const ThresholdEvaluator()});

  static String _shortCodes(AppLocale locale, List<SessionRunType> distinct) =>
      distinct.map((t) => t.shortLabel(locale)).join(' • ');

  static String _perLapTargetLabel(
    AppLocale locale,
    List<SessionRunType> distinct,
  ) {
    final codes = _shortCodes(locale, distinct);
    return locale == AppLocale.it
        ? 'Target Per-Lap ($codes)'
        : 'Per-Lap Target ($codes)';
  }

  static bool _isPerLapMulti(
    RunTypeMode runTypeMode,
    List<SessionRunType> distinctActiveRunTypes,
  ) =>
      runTypeMode == RunTypeMode.perLap && distinctActiveRunTypes.length >= 2;

  static SessionRunType _effectiveRt(
    SessionRunType fallback,
    RunTypeMode runTypeMode,
    List<SessionRunType> distinctActiveRunTypes,
  ) =>
      (runTypeMode == RunTypeMode.perLap && distinctActiveRunTypes.length == 1)
          ? distinctActiveRunTypes.first
          : fallback;

  static String _perLapOptSummary(
    AppLocale locale,
    List<SessionRunType> distinct,
  ) {
    final tag = _perLapTargetLabel(locale, distinct);
    return locale == AppLocale.it
        ? '$tag — Ogni lap nella propria zona ottimale (≥ 80/100)'
        : '$tag — Each lap graded in its own optimal zone (≥ 80/100)';
  }

  static String _perLapMonSummary(
    AppLocale locale,
    List<SessionRunType> distinct,
  ) {
    final tag = _perLapTargetLabel(locale, distinct);
    return locale == AppLocale.it
        ? '$tag — Conformità composita ponderata sul tempo attivo 55–79/100'
        : '$tag — Active-time weighted compliance 55–79/100';
  }

  static String _perLapActSummary(
    AppLocale locale,
    List<SessionRunType> distinct,
  ) {
    final tag = _perLapTargetLabel(locale, distinct);
    return locale == AppLocale.it
        ? '$tag — Conformità composita ponderata sul tempo attivo < 55/100'
        : '$tag — Active-time weighted compliance < 55/100';
  }

  // =========================================================================
  // HEALTH SCORE GAUGES (Overall + 4 Pillars)
  // =========================================================================

  MetricTooltipSpec buildOverallHealthScore({
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final rtDriver = isMulti
        ? _perLapTargetLabel(locale, distinctActiveRunTypes)
        : effectiveRt.label(locale);
    return MetricTooltipSpec(
      title: isIt ? 'Punteggio Globale di Salute' : 'Overall Biomechanical Health Score',
      formula: 'Overall = 0.28*S_spring + 0.27*S_economy + 0.20*S_symmetry + 0.25*S_durability',
      whatItIs: isIt
          ? 'Sintetizza 16 metriche di laboratorio in un punteggio composito (0–100) combinando Elasticità Massa-Molla (28%), Economia (27%), Simmetria (20%) e Durabilità (25%).'
          : 'Synthesizes 16 laboratory biomechanical and physiological metrics into a composite score (0–100) combining Spring-Mass (28%), Economy (27%), Symmetry (20%), and Durability (25%).',
      runningImpact: isIt
          ? 'Riflette l\'efficienza meccanica globale e la resistenza alla fatica neuromuscolare dell\'intera sessione.'
          : 'Reflects overall mechanical efficiency and neuromuscular fatigue resistance across the entire workout.',
      optimalRange: '80 – 100 / 100',
      monitorRange: '65 – 79 / 100',
      actionNeededRange: '< 65 / 100',
      calibrationDrivers: isIt
          ? 'Profilo (${profile.name}: m=${profile.weightKg.toStringAsFixed(0)} kg, L0=${(profile.effectiveLegLengthM * 100).toStringAsFixed(0)} cm, SAN=${profile.lthr} bpm, Ritmo Soglia=${_fmtPace(profile.thresholdPaceSecPerKm)}/km) + Tipo Corsa ($rtDriver)'
          : 'Profile (${profile.name}: m=${profile.weightKg.toStringAsFixed(0)} kg, L0=${(profile.effectiveLegLengthM * 100).toStringAsFixed(0)} cm, LTHR=${profile.lthr} bpm, Pace LT=${_fmtPace(profile.thresholdPaceSecPerKm)}/km) + Run Type ($rtDriver)',
    );
  }

  MetricTooltipSpec buildSpringMassPillar({
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final rtDriver = isMulti
        ? _perLapTargetLabel(locale, distinctActiveRunTypes)
        : effectiveRt.label(locale);
    return MetricTooltipSpec(
      title: isIt ? 'Pilastro 1: Elasticità Massa-Molla' : 'Pillar 1: Spring-Mass Elasticity',
      formula: 'S_spring = 0.40*S(k_leg) + 0.25*S(k_vert) + 0.20*S(t_c) + 0.15*S(t_f)',
      whatItIs: isIt
          ? 'Valuta la capacità del sistema muscolo-tendineo di immagazzinare e restituire energia elastica passiva come una molla in carbonio.'
          : 'Evaluates musculoskeletal tendon recoil efficiency in storing and returning passive kinetic energy under ground impact.',
      runningImpact: isIt
          ? 'Una rigidezza ottimale riduce il costo metabolico muscolare attivo e protegge le articolazioni dai cedimenti.'
          : 'High stiffness minimizes active muscular metabolic cost while shielding joints from compressive collapse.',
      optimalRange: '80 – 100 / 100',
      monitorRange: '65 – 79 / 100',
      actionNeededRange: '< 65 / 100',
      calibrationDrivers: isIt
          ? 'Massa Corporea (${profile.weightKg.toStringAsFixed(0)} kg), Lunghezza Gamba (${(profile.effectiveLegLengthM * 100).toStringAsFixed(0)} cm), Tipo Corsa ($rtDriver)'
          : 'Body Mass (${profile.weightKg.toStringAsFixed(0)} kg), Leg Length (${(profile.effectiveLegLengthM * 100).toStringAsFixed(0)} cm), Run Type ($rtDriver)',
    );
  }

  MetricTooltipSpec buildEconomyPillar({
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    DetectedHardwareProfile? hardware,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final sensorBadge = _placementDriverLabel(hardware, isIt);
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final rtDriver = isMulti
        ? _perLapTargetLabel(locale, distinctActiveRunTypes)
        : effectiveRt.label(locale);
    return MetricTooltipSpec(
      title: isIt ? 'Pilastro 2: Economia di Corsa e Propulsione' : 'Pillar 2: Gait & Propulsion Economy',
      formula: 'S_economy = 0.25*S(VR) + 0.25*S(ORI) + 0.20*S(SPM) + 0.15*S(DF) + 0.15*S(RE_GAP)',
      whatItIs: isIt
          ? 'Quantifica la frazione di energia meccanica convertita in reale avanzamento orizzontale rispetto agli sprechi di rimbalzo verticale e frenata anteriore.'
          : 'Quantifies mechanical power converted into true horizontal progression versus wasted vertical bounce and anterior braking shock.',
      runningImpact: isIt
          ? 'Un punteggio elevato indica un passo compatto con ridotto attrito di decelerazione al contatto.'
          : 'High score guarantees compact, non-braking stride mechanics with minimal deceleration braking impact.',
      optimalRange: '80 – 100 / 100',
      monitorRange: '65 – 79 / 100',
      actionNeededRange: '< 65 / 100',
      calibrationDrivers: isIt
          ? 'Lunghezza Gamba (${(profile.effectiveLegLengthM * 100).toStringAsFixed(0)} cm), Cadenza di Riferimento, Sensore ($sensorBadge), Tipo Corsa ($rtDriver)'
          : 'Leg Length (${(profile.effectiveLegLengthM * 100).toStringAsFixed(0)} cm), Reference Cadence, Sensor ($sensorBadge), Run Type ($rtDriver)',
    );
  }

  MetricTooltipSpec buildSymmetryPillar({
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    DetectedHardwareProfile? hardware,
  }) {
    final isIt = locale == AppLocale.it;
    final sensorBadge = _placementDriverLabel(hardware, isIt);
    return MetricTooltipSpec(
      title: isIt ? 'Pilastro 3: Simmetria Bilaterale' : 'Pillar 3: Bilateral Symmetry',
      formula: 'S_symmetry = 0.50*S(B_L) + 0.25*S(Δt_c,LR) + 0.25*S(Δ|AI_GCT|)',
      whatItIs: isIt
          ? 'Analizza l\'equilibrio di carico tra arto sinistro e destro e la comparsa di derive asimmetriche indotte da affaticamento nel finale di corsa.'
          : 'Evaluates bilateral loading symmetry between left and right legs alongside late-run fatigue-induced asymmetry drift.',
      runningImpact: isIt
          ? 'Un appoggio simmetrico previene sovraccarichi monolaterali a tendini, fascia plantare e ginocchio.'
          : 'Symmetric stance distribution prevents unilateral overuse injuries to tendons, plantar fascia, and knees.',
      optimalRange: '80 – 100 / 100',
      monitorRange: '65 – 79 / 100',
      actionNeededRange: '< 65 / 100',
      calibrationDrivers: isIt
          ? 'Posizionamento Sensore ($sensorBadge), Bilanciamento TCS Sin/Des, Deriva Fatica T1 vs T3'
          : 'Sensor Placement ($sensorBadge), Left/Right GCT Balance, T1 vs T3 Fatigue Shift',
    );
  }

  MetricTooltipSpec buildDurabilityPillar({
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    bool isHillyCourse = false,
  }) {
    final isIt = locale == AppLocale.it;
    return MetricTooltipSpec(
      title: isIt ? 'Pilastro 4: Tenuta Cardiovascolare e Meccanica' : 'Pillar 4: Cardiovascular & Durability Drift',
      formula: 'S_durability = 0.45*S(BFDI) + 0.40*S(Pa:Hr) + 0.15*S(Pw:Hr)',
      whatItIs: isIt
          ? 'Misura la resistenza alla degradazione biomeccanica (BFDI) e la stabilità cardiovascolare (disaccoppiamento Pa:Hr) nella seconda metà della seduta.'
          : 'Measures resistance to mechanical form breakdown (BFDI) and cardiovascular cardiac drift (Pa:Hr decoupling) in the second half of the run.',
      runningImpact: isIt
          ? 'Evidenzia la tenuta dei depositi di glicogeno, l\'efficacia dell\'idratazione e la resistenza neuromuscolare della molla.'
          : 'Reflects glycogen reserve stability, hydration efficacy, and neuromuscular resilience against late-run mechanical collapse.',
      optimalRange: '80 – 100 / 100',
      monitorRange: '65 – 79 / 100',
      actionNeededRange: '< 65 / 100',
      calibrationDrivers: isIt
          ? 'Tipo Corsa (${runType.label(locale)}), SAN FC (${profile.lthr} bpm), Dislivello Percorso (${isHillyCourse ? 'Collinare' : 'Regolare'})'
          : 'Run Type (${runType.label(locale)}), LTHR (${profile.lthr} bpm), Course Elevation Profile (${isHillyCourse ? 'Hilly' : 'Flat/Rolling'})',
    );
  }

  // =========================================================================
  // CATEGORY 1: SPRING-MASS MODEL (Cards 1.1 - 1.4)
  // =========================================================================

  MetricTooltipSpec buildLegStiffness({
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final m = profile.weightKg > 0 ? profile.weightKg : 91.0;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final coef = effectiveRt.coefficients;
    final optMin = m * coef.normKLegOptMin;
    final optMax = m * coef.normKLegOptMax;
    final warnMin = m * coef.normKLegWarnMin;

    return MetricTooltipSpec(
      title: isIt ? 'Rigidezza dell\'Arto (k_leg)' : 'Leg Stiffness (k_leg)',
      formula: 'k_leg = F_max / (1000 * ΔL)',
      whatItIs: isIt
          ? 'Rigidezza dell\'arto in appoggio modellato come una molla elastica lineare secondo la formulazione di Morin (2005).'
          : 'Overall leg spring stiffness modeled as a linear elastic spring during ground contact per Morin (2005).',
      runningImpact: isIt
          ? 'Valori elevati consentono un ritorno elastico passivo veloce, preservando energia metabolica a parità di velocità.'
          : 'Higher values return passive elastic energy like a carbon spring, saving metabolic glycogen at endurance pace.',
      optimalRange: isMulti
          ? _perLapOptSummary(locale, distinctActiveRunTypes)
          : '${optMin.toStringAsFixed(2)} – ${optMax.toStringAsFixed(2)} kN/m (${coef.normKLegOptMin.toStringAsFixed(3)}–${coef.normKLegOptMax.toStringAsFixed(3)} kN/m/kg)',
      monitorRange: isMulti
          ? _perLapMonSummary(locale, distinctActiveRunTypes)
          : '${warnMin.toStringAsFixed(2)} – ${optMin.toStringAsFixed(2)} kN/m (${coef.normKLegWarnMin.toStringAsFixed(3)}–${coef.normKLegOptMin.toStringAsFixed(3)} kN/m/kg)',
      actionNeededRange: isMulti
          ? _perLapActSummary(locale, distinctActiveRunTypes)
          : '< ${warnMin.toStringAsFixed(2)} kN/m (< ${coef.normKLegWarnMin.toStringAsFixed(3)} kN/m/kg)',
      calibrationDrivers: isIt
          ? 'Massa Corporea ($m kg), Lunghezza Gamba (${(profile.effectiveLegLengthM * 100).toStringAsFixed(0)} cm), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Tipo Corsa (${effectiveRt.label(locale)})'}'
          : 'Body Mass ($m kg), Leg Length (${(profile.effectiveLegLengthM * 100).toStringAsFixed(0)} cm), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Run Type (${effectiveRt.label(locale)})'}',
    );
  }

  MetricTooltipSpec buildVerticalStiffness({
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final m = profile.weightKg > 0 ? profile.weightKg : 91.0;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final coef = effectiveRt.coefficients;
    final optMin = m * coef.normKVertOptMin;
    final optMax = m * coef.normKVertOptMax;
    final warnMin = m * (coef.normKVertOptMin - 0.05);

    return MetricTooltipSpec(
      title: isIt ? 'Rigidezza Verticale (k_vert)' : 'Vertical Stiffness (k_vert)',
      formula: 'k_vert = F_max / (1000 * Δy_stance)',
      whatItIs: isIt
          ? 'Rigidezza verticale complessiva del baricentro corporeo che resiste all\'affossamento verso terra a metà appoggio.'
          : 'Global vertical stiffness resisting downward CoM displacement during stance phase.',
      runningImpact: isIt
          ? 'Previene il collasso dell\'arco di contatto al suolo e riduce il lavoro muscolare attivo per risalire.'
          : 'Prevents excessive downward dipping and lowers active concentric muscular work required to initiate flight.',
      optimalRange: isMulti
          ? _perLapOptSummary(locale, distinctActiveRunTypes)
          : '${optMin.toStringAsFixed(1)} – ${optMax.toStringAsFixed(1)} kN/m (${coef.normKVertOptMin.toStringAsFixed(3)}–${coef.normKVertOptMax.toStringAsFixed(3)} kN/m/kg)',
      monitorRange: isMulti
          ? _perLapMonSummary(locale, distinctActiveRunTypes)
          : '${warnMin.toStringAsFixed(1)} – ${optMin.toStringAsFixed(1)} kN/m (${(coef.normKVertOptMin - 0.05).toStringAsFixed(3)}–${coef.normKVertOptMin.toStringAsFixed(3)} kN/m/kg)',
      actionNeededRange: isMulti
          ? _perLapActSummary(locale, distinctActiveRunTypes)
          : '< ${warnMin.toStringAsFixed(1)} kN/m (< ${(coef.normKVertOptMin - 0.05).toStringAsFixed(3)} kN/m/kg)',
      calibrationDrivers: isIt
          ? 'Massa Corporea ($m kg), Rapporto Volo/Contatto (t_f/t_c), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Tipo Corsa (${effectiveRt.label(locale)})'}'
          : 'Body Mass ($m kg), Flight/Contact Ratio (t_f/t_c), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Run Type (${effectiveRt.label(locale)})'}',
    );
  }

  MetricTooltipSpec buildPeakForce({
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final m = profile.weightKg > 0 ? profile.weightKg : 91.0;
    final mg0 = m * 9.80665;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final bwBand = evaluator.getPeakForceBwBand(effectiveRt);
    final optMinN = (bwBand.optimalMin ?? 1.75) * mg0;
    final optMaxN = (bwBand.optimalMax ?? 2.54) * mg0;
    final warnMinN = (bwBand.monitorMin ?? 1.55) * mg0;
    final warnMaxN = (bwBand.monitorMax ?? 2.76) * mg0;

    return MetricTooltipSpec(
      title: isIt ? 'Picco Forza di Reazione (F_max)' : 'Peak Ground Reaction Force (F_max)',
      formula: 'F_max = m * g0 * (π/2) * (t_f / t_c + 1)',
      whatItIs: isIt
          ? 'Massima forza di reazione verticale al suolo applicata a metà appoggio calcolata tramite integrazione sinusoidale.'
          : 'Maximum vertical ground reaction force applied at mid-stance derived from Morin sinusoidal integration.',
      runningImpact: isIt
          ? 'Quantifica il carico d\'impatto scheletrico e l\'impulso di spinta necessario a sostenere la fase aerea.'
          : 'Quantifies musculoskeletal impact shock and vertical propulsion impulse required to sustain flight.',
      optimalRange: isMulti
          ? _perLapOptSummary(locale, distinctActiveRunTypes)
          : '${optMinN.toStringAsFixed(0)} – ${optMaxN.toStringAsFixed(0)} N (${bwBand.optimalMin!.toStringAsFixed(2)}–${bwBand.optimalMax!.toStringAsFixed(2)} BW)',
      monitorRange: isMulti
          ? _perLapMonSummary(locale, distinctActiveRunTypes)
          : (isIt
              ? '${warnMinN.toStringAsFixed(0)}–${optMinN.toStringAsFixed(0)} N (${bwBand.monitorMin!.toStringAsFixed(2)}–${bwBand.optimalMin!.toStringAsFixed(2)} BW) o ${optMaxN.toStringAsFixed(0)}–${warnMaxN.toStringAsFixed(0)} N (${bwBand.optimalMax!.toStringAsFixed(2)}–${bwBand.monitorMax!.toStringAsFixed(2)} BW)'
              : '${warnMinN.toStringAsFixed(0)}–${optMinN.toStringAsFixed(0)} N (${bwBand.monitorMin!.toStringAsFixed(2)}–${bwBand.optimalMin!.toStringAsFixed(2)} BW) or ${optMaxN.toStringAsFixed(0)}–${warnMaxN.toStringAsFixed(0)} N (${bwBand.optimalMax!.toStringAsFixed(2)}–${bwBand.monitorMax!.toStringAsFixed(2)} BW)'),
      actionNeededRange: isMulti
          ? _perLapActSummary(locale, distinctActiveRunTypes)
          : (isIt
              ? '< ${warnMinN.toStringAsFixed(0)} N (< ${bwBand.monitorMin!.toStringAsFixed(2)} BW) o > ${warnMaxN.toStringAsFixed(0)} N (> ${bwBand.monitorMax!.toStringAsFixed(2)} BW)'
              : '< ${warnMinN.toStringAsFixed(0)} N (< ${bwBand.monitorMin!.toStringAsFixed(2)} BW) or > ${warnMaxN.toStringAsFixed(0)} N (> ${bwBand.monitorMax!.toStringAsFixed(2)} BW)'),
      calibrationDrivers: isIt
          ? 'Massa Corporea ($m kg), Gravità (9.81 m/s²), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Tipo Corsa (${effectiveRt.label(locale)})'}, Rapporto t_f/t_c'
          : 'Body Mass ($m kg), Gravity (9.81 m/s²), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Run Type (${effectiveRt.label(locale)})'}, t_f/t_c Ratio',
    );
  }

  MetricTooltipSpec buildSef({
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    DetectedHardwareProfile? hardware,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final band = evaluator.getSefBand(effectiveRt);
    final optMin = band.optimalMin!;
    final optMax = band.optimalMax!;
    final warnMin = band.monitorMin!;
    final warnMax = band.monitorMax!;
    final sensorBadge = _placementDriverLabel(hardware, isIt);

    return MetricTooltipSpec(
      title: isIt ? 'Frazione Elastica in Appoggio (SEF)' : 'Stance Elastic Fraction (SEF)',
      formula: 'SEF = (Δy_meas - Δy_flight) / Δy_meas * 100',
      whatItIs: isIt
          ? 'Percentuale dell\'oscillazione verticale totale del baricentro assorbita e restituita dalla compressione elastica dell\'arto durante il contatto.'
          : 'Percentage of total vertical CoM oscillation absorbed and recycled by leg spring compression during contact.',
      runningImpact: isIt
          ? 'Valori equilibrati indicano un ottimo ritorno elastico senza rimbalzi aerei a parabola esagerata né strisciamento rasoterra.'
          : 'Balanced values guarantee optimal tendon recoil without ballistic excessive bounding or flat foot-dragging.',
      optimalRange: isMulti
          ? _perLapOptSummary(locale, distinctActiveRunTypes)
          : '${optMin.toStringAsFixed(1)}% – ${optMax.toStringAsFixed(1)}%',
      monitorRange: isMulti
          ? _perLapMonSummary(locale, distinctActiveRunTypes)
          : (isIt
              ? '${warnMin.toStringAsFixed(1)}%–${optMin.toStringAsFixed(1)}% o ${optMax.toStringAsFixed(1)}%–${warnMax.toStringAsFixed(1)}%'
              : '${warnMin.toStringAsFixed(1)}%–${optMin.toStringAsFixed(1)}% or ${optMax.toStringAsFixed(1)}%–${warnMax.toStringAsFixed(1)}%'),
      actionNeededRange: isMulti
          ? _perLapActSummary(locale, distinctActiveRunTypes)
          : (isIt
              ? '< ${warnMin.toStringAsFixed(1)}% o > ${warnMax.toStringAsFixed(1)}%'
              : '< ${warnMin.toStringAsFixed(1)}% or > ${warnMax.toStringAsFixed(1)}%'),
      calibrationDrivers: isIt
          ? '${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Tipo Corsa (${effectiveRt.label(locale)})'}, Tempo di Volo (t_f), Posizionamento ($sensorBadge)'
          : '${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Run Type (${effectiveRt.label(locale)})'}, Flight Time (t_f), Sensor Placement ($sensorBadge)',
    );
  }

  // =========================================================================
  // CATEGORY 2: TEMPORAL GAIT & CONTACT MECHANICS (Cards 2.1 - 2.4)
  // =========================================================================

  MetricTooltipSpec buildCadence({
    required RunnerProfile profile,
    required SessionRunType runType,
    required double speedMs,
    required AppLocale locale,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final band = evaluator.getCadenceBand(speedMs, profile, effectiveRt);
    final l0 = profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;
    final alphaL0 = math.sqrt(0.85 / l0);
    final ref = (152.0 + (6.5 * speedMs)) * alphaL0 + effectiveRt.coefficients.cadenceShiftSpm;

    return MetricTooltipSpec(
      title: isIt ? 'Cadenza di Corsa' : 'Running Cadence (SPM)',
      formula: 'SPM_ref = (152 + 6.5*v)*sqrt(0.85/L0) + ΔSPM_RT',
      whatItIs: isIt
          ? 'Frequenza complessiva dei passi al minuto (entrambi i piedi) confrontata con la curva antropometrica calibrata su gamba L0 e andatura.'
          : 'Total step turnover frequency (both feet) compared against anthropometrically scaled reference curve SPM_ref(v, L0, RT).',
      runningImpact: isIt
          ? 'Una cadenza adeguata riduce l\'overstriding e minimizza le forze frenanti sul ginocchio e sulla tibia.'
          : 'Optimal turnover frequency minimizes braking shock and tibial impact forces.',
      optimalRange: isMulti
          ? _perLapOptSummary(locale, distinctActiveRunTypes)
          : '${band.optimalMin!.toStringAsFixed(0)} – ${band.optimalMax!.toStringAsFixed(0)} spm (Ref: ${ref.toStringAsFixed(0)} spm)',
      monitorRange: isMulti
          ? _perLapMonSummary(locale, distinctActiveRunTypes)
          : (isIt
              ? '${band.monitorMin!.toStringAsFixed(0)}–${band.optimalMin!.toStringAsFixed(0)} spm o ${band.optimalMax!.toStringAsFixed(0)}–${band.monitorMax!.toStringAsFixed(0)} spm'
              : '${band.monitorMin!.toStringAsFixed(0)}–${band.optimalMin!.toStringAsFixed(0)} spm or ${band.optimalMax!.toStringAsFixed(0)}–${band.monitorMax!.toStringAsFixed(0)} spm'),
      actionNeededRange: isMulti
          ? _perLapActSummary(locale, distinctActiveRunTypes)
          : (isIt
              ? '< ${band.monitorMin!.toStringAsFixed(0)} spm o > ${band.monitorMax!.toStringAsFixed(0)} spm'
              : '< ${band.monitorMin!.toStringAsFixed(0)} spm or > ${band.monitorMax!.toStringAsFixed(0)} spm'),
      calibrationDrivers: isIt
          ? 'Lunghezza Gamba (${(l0 * 100).toStringAsFixed(0)} cm, α=${alphaL0.toStringAsFixed(3)}), Velocità Sessione (${_fmtSpeed(speedMs)}), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Tipo Corsa (${effectiveRt.label(locale)})'}'
          : 'Leg Length (${(l0 * 100).toStringAsFixed(0)} cm, α=${alphaL0.toStringAsFixed(3)}), Session Pace (${_fmtSpeed(speedMs)}), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Run Type (${effectiveRt.label(locale)})'}',
    );
  }

  MetricTooltipSpec buildGct({
    required RunnerProfile profile,
    required SessionRunType runType,
    required double speedMs,
    required AppLocale locale,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final band = evaluator.getGctBand(speedMs, profile, effectiveRt);
    final l0 = profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;
    final betaL0 = math.sqrt(l0 / 0.85);
    final ref = (325.0 - (24.0 * speedMs)) * betaL0;

    return MetricTooltipSpec(
      title: isIt ? 'Tempo di Contatto al Suolo (TCS / GCT)' : 'Ground Contact Time (GCT)',
      formula: 't_c,ref = (325 - 24*v)*sqrt(L0/0.85) + Δt_c,RT',
      whatItIs: isIt
          ? 'Tempo in millisecondi durante il quale il piede rimane a contatto con la superficie stradale.'
          : 'Duration in milliseconds during which the foot touches the road surface.',
      runningImpact: isIt
          ? 'Contatti rapidi preservano la velocità orizzontale riducendo la frenata dissipativa.'
          : 'Short ground contacts preserve horizontal momentum and reduce frictional deceleration.',
      optimalRange: isMulti
          ? _perLapOptSummary(locale, distinctActiveRunTypes)
          : '<= ${band.optimalMax!.toStringAsFixed(0)} ms (Ref: ${ref.toStringAsFixed(0)} ms)',
      monitorRange: isMulti
          ? _perLapMonSummary(locale, distinctActiveRunTypes)
          : '${band.optimalMax!.toStringAsFixed(0)} – ${band.monitorMax!.toStringAsFixed(0)} ms',
      actionNeededRange: isMulti
          ? _perLapActSummary(locale, distinctActiveRunTypes)
          : '> ${band.monitorMax!.toStringAsFixed(0)} ms',
      calibrationDrivers: isIt
          ? 'Lunghezza Gamba (${(l0 * 100).toStringAsFixed(0)} cm, β=${betaL0.toStringAsFixed(3)}), Velocità Sessione (${_fmtSpeed(speedMs)}), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Tipo Corsa (+${effectiveRt.coefficients.gctAllowanceMs.toStringAsFixed(0)} ms)'}'
          : 'Leg Length (${(l0 * 100).toStringAsFixed(0)} cm, β=${betaL0.toStringAsFixed(3)}), Session Pace (${_fmtSpeed(speedMs)}), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Run Type (+${effectiveRt.coefficients.gctAllowanceMs.toStringAsFixed(0)} ms)'}',
    );
  }

  MetricTooltipSpec buildFlightTime({
    required SessionRunType runType,
    required AppLocale locale,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final band = evaluator.getFlightTimeBand(effectiveRt);
    final optMin = band.optimalMin!;
    final warnMin = band.monitorMin!;

    return MetricTooltipSpec(
      title: isIt ? 'Tempo di Volo (t_f)' : 'Flight Time (t_f)',
      formula: 't_f = T_step - t_c',
      whatItIs: isIt
          ? 'Durata della fase aerea compresa tra lo stacco del piede e il contatto controlaterale.'
          : 'Duration in milliseconds spent in the air between toe-off and contralateral landing.',
      runningImpact: isIt
          ? 'Una fase di volo sufficiente garantisce ampiezza ed efficienza della falcata nelle andature medio-veloci.'
          : 'Adequate flight time provides stride amplitude and propulsion momentum at faster paces.',
      optimalRange: isMulti
          ? _perLapOptSummary(locale, distinctActiveRunTypes)
          : '>= ${optMin.toStringAsFixed(0)} ms',
      monitorRange: isMulti
          ? _perLapMonSummary(locale, distinctActiveRunTypes)
          : '${warnMin.toStringAsFixed(0)} – ${optMin.toStringAsFixed(0)} ms',
      actionNeededRange: isMulti
          ? _perLapActSummary(locale, distinctActiveRunTypes)
          : '< ${warnMin.toStringAsFixed(0)} ms',
      calibrationDrivers: isIt
          ? '${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Tipo Corsa (${effectiveRt.label(locale)})'}, Durata Passo (T_step), Tempo Contatto (t_c)'
          : '${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Run Type (${effectiveRt.label(locale)})'}, Step Period (T_step), Contact Time (t_c)',
    );
  }

  MetricTooltipSpec buildDutyFactor({
    required SessionRunType runType,
    required AppLocale locale,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final band = evaluator.getDutyFactorBand(effectiveRt);
    final optMax = band.optimalMax!;
    final warnMax = band.monitorMax!;

    return MetricTooltipSpec(
      title: isIt ? 'Duty Factor del Passo (DF%)' : 'Step Duty Factor (DF%)',
      formula: 'DF_step = t_c / (t_c + t_f) * 100',
      whatItIs: isIt
          ? 'Percentuale della durata totale del passo trascorsa a contatto con il terreno.'
          : 'Percentage of the step cycle period spent in ground contact.',
      runningImpact: isIt
          ? 'Distingue una vera corsa elastica (DF < 76.5%) da una camminata o trascinamento rasoterra (DF > 80%).'
          : 'Differentiates true spring running (DF < 76.5%) from grounded shuffle or walking (DF > 80%).',
      optimalRange: isMulti
          ? _perLapOptSummary(locale, distinctActiveRunTypes)
          : '58.0% – ${optMax.toStringAsFixed(1)}%',
      monitorRange: isMulti
          ? _perLapMonSummary(locale, distinctActiveRunTypes)
          : '${optMax.toStringAsFixed(1)}% – ${warnMax.toStringAsFixed(1)}% (o 54.0%–58.0%)',
      actionNeededRange: isMulti
          ? _perLapActSummary(locale, distinctActiveRunTypes)
          : '> ${warnMax.toStringAsFixed(1)}% (o < 54.0%)',
      calibrationDrivers: isIt
          ? '${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Tipo Corsa (${effectiveRt.label(locale)})'}, Rapporto t_c / T_step'
          : '${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Run Type (${effectiveRt.label(locale)})'}, Contact-to-Step Ratio (t_c / T_step)',
    );
  }

  // =========================================================================
  // CATEGORY 3: SPATIAL GAIT & ENERGY CONVERSION (Cards 3.1 - 3.4)
  // =========================================================================

  MetricTooltipSpec buildStepLength({
    required RunnerProfile profile,
    required SessionRunType runType,
    required double speedMs,
    required AppLocale locale,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final band = evaluator.getStepLengthBand(speedMs, profile, effectiveRt);
    final l0 = profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;
    final alphaL0 = math.sqrt(0.85 / l0);
    final spmRef = (152.0 + (6.5 * speedMs)) * alphaL0 + effectiveRt.coefficients.cadenceShiftSpm;
    final stepRef = spmRef > 0 ? (60.0 * speedMs) / spmRef : 1.0;

    return MetricTooltipSpec(
      title: isIt ? 'Lunghezza del Passo' : 'Step Length (L_step)',
      formula: 'L_step = (60 * v) / SPM',
      whatItIs: isIt
          ? 'Distanza orizzontale in metri percorsa ad ogni singolo passo, normalizzata rispetto alla gamba L0.'
          : 'Horizontal distance in meters covered per single step, scaled against leg length L0.',
      runningImpact: isIt
          ? 'Passi eccessivamente lunghi ad andature lente generano overstriding e forze di frenata contrarie all\'avanzamento.'
          : 'Excessive step length at slow paces causes severe anterior overstriding and braking deceleration.',
      optimalRange: isMulti
          ? _perLapOptSummary(locale, distinctActiveRunTypes)
          : '${band.optimalMin!.toStringAsFixed(2)} – ${band.optimalMax!.toStringAsFixed(2)} m (Ref: ${stepRef.toStringAsFixed(2)} m)',
      monitorRange: isMulti
          ? _perLapMonSummary(locale, distinctActiveRunTypes)
          : (isIt
              ? '${band.monitorMin!.toStringAsFixed(2)}–${band.optimalMin!.toStringAsFixed(2)} m o ${band.optimalMax!.toStringAsFixed(2)}–${band.monitorMax!.toStringAsFixed(2)} m'
              : '${band.monitorMin!.toStringAsFixed(2)}–${band.optimalMin!.toStringAsFixed(2)} m or ${band.optimalMax!.toStringAsFixed(2)}–${band.monitorMax!.toStringAsFixed(2)} m'),
      actionNeededRange: isMulti
          ? _perLapActSummary(locale, distinctActiveRunTypes)
          : (isIt
              ? '< ${band.monitorMin!.toStringAsFixed(2)} m o > ${band.monitorMax!.toStringAsFixed(2)} m'
              : '< ${band.monitorMin!.toStringAsFixed(2)} m or > ${band.monitorMax!.toStringAsFixed(2)} m'),
      calibrationDrivers: isIt
          ? 'Lunghezza Gamba (${(l0 * 100).toStringAsFixed(0)} cm), Statura (${profile.heightCm.toStringAsFixed(0)} cm), Velocità Sessione (${_fmtSpeed(speedMs)}), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Tipo Corsa (${effectiveRt.label(locale)})'}'
          : 'Leg Length (${(l0 * 100).toStringAsFixed(0)} cm), Height (${profile.heightCm.toStringAsFixed(0)} cm), Session Pace (${_fmtSpeed(speedMs)}), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Run Type (${effectiveRt.label(locale)})'}',
    );
  }

  MetricTooltipSpec buildVerticalRatio({
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    DetectedHardwareProfile? hardware,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final band = evaluator.getVerticalRatioBand(effectiveRt);
    final voBand = evaluator.getVerticalOscillationBand(profile, effectiveRt);
    final optMax = band.optimalMax!;
    final warnMax = band.monitorMax!;
    final sensorBadge = _placementDriverLabel(hardware, isIt);

    return MetricTooltipSpec(
      title: isIt ? 'Rapporto Verticale (VR%)' : 'Vertical Ratio (VR%)',
      formula: 'VR = (Δy / L_step) * 100',
      whatItIs: isIt
          ? 'Rapporto tra l\'oscillazione verticale del baricentro (Δy) e l\'avanzamento orizzontale del passo (L_step).'
          : 'Cost ratio of vertical CoM bounce (Δy) relative to forward step progression (L_step).',
      runningImpact: isIt
          ? 'Un rapporto basso (< 8.3%) garantisce che l\'energia sia usata per avanzare anziché sprecata nel rimbalzo.'
          : 'A lower ratio (< 8.3%) directs energy toward horizontal travel rather than wasted upward bouncing.',
      optimalRange: isMulti
          ? _perLapOptSummary(locale, distinctActiveRunTypes)
          : '<= ${optMax.toStringAsFixed(1)}% (Δy <= ${voBand.optimalMax!.toStringAsFixed(1)} cm)',
      monitorRange: isMulti
          ? _perLapMonSummary(locale, distinctActiveRunTypes)
          : '${optMax.toStringAsFixed(1)}% – ${warnMax.toStringAsFixed(1)}% (Δy: ${voBand.optimalMax!.toStringAsFixed(1)}–${voBand.monitorMax!.toStringAsFixed(1)} cm)',
      actionNeededRange: isMulti
          ? _perLapActSummary(locale, distinctActiveRunTypes)
          : '> ${warnMax.toStringAsFixed(1)}% (Δy > ${voBand.monitorMax!.toStringAsFixed(1)} cm)',
      calibrationDrivers: isIt
          ? 'Lunghezza Gamba (${(profile.effectiveLegLengthM * 100).toStringAsFixed(0)} cm), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Tipo Corsa (${effectiveRt.label(locale)})'}, Sensore ($sensorBadge)'
          : 'Leg Length (${(profile.effectiveLegLengthM * 100).toStringAsFixed(0)} cm), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Run Type (${effectiveRt.label(locale)})'}, Sensor Placement ($sensorBadge)',
    );
  }

  MetricTooltipSpec buildOri({
    required RunnerProfile profile,
    required SessionRunType runType,
    required double speedMs,
    required AppLocale locale,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final l0 = profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;
    final alphaL0 = math.sqrt(0.85 / l0);
    final spmRef = (152.0 + (6.5 * speedMs)) * alphaL0 + effectiveRt.coefficients.cadenceShiftSpm;

    return MetricTooltipSpec(
      title: isIt ? 'Indice Rischio Overstriding (ORI)' : 'Overstriding Risk Index (ORI)',
      formula: 'ORI = 100 * (0.45*Z_cad + 0.35*Z_step + 0.20*Z_df)',
      whatItIs: isIt
          ? 'Indice diagnostico calibrato che valuta se il contatto al suolo avviene troppo avanti rispetto al baricentro corporeo.'
          : 'Diagnostic index detecting anterior footstrike landing excessively ahead of the Center of Mass.',
      runningImpact: isIt
          ? 'Valori elevati (> 50) indicano forte decelerazione frenante e picchi di carico sulla tibia e sul ginocchio.'
          : 'High values (> 50) indicate severe braking impact shock and increased risk of tibial stress fractures.',
      optimalRange: '< 25 / 100 (${isIt ? 'Passo Compatto' : 'Compact Stride'})',
      monitorRange: '25 – 50 / 100 (${isIt ? 'Avanzamento Moderato' : 'Moderate Anterior Reach'})',
      actionNeededRange: '> 50 / 100 (${isIt ? 'Rischio Frenata Elevato' : 'High Braking Risk'})',
      calibrationDrivers: isMulti
          ? (isIt
              ? 'Lunghezza Gamba (${(l0 * 100).toStringAsFixed(0)} cm), ${_perLapTargetLabel(locale, distinctActiveRunTypes)}, Velocità (${_fmtSpeed(speedMs)})'
              : 'Leg Length (${(l0 * 100).toStringAsFixed(0)} cm), ${_perLapTargetLabel(locale, distinctActiveRunTypes)}, Speed (${_fmtSpeed(speedMs)})')
          : (isIt
              ? 'Lunghezza Gamba (${(l0 * 100).toStringAsFixed(0)} cm), Cadenza Rif (${spmRef.toStringAsFixed(0)} spm), Duty Factor Max (${effectiveRt.coefficients.dfOptMax.toStringAsFixed(1)}%), Velocità (${_fmtSpeed(speedMs)})'
              : 'Leg Length (${(l0 * 100).toStringAsFixed(0)} cm), Cadence Ref (${spmRef.toStringAsFixed(0)} spm), Duty Factor Max (${effectiveRt.coefficients.dfOptMax.toStringAsFixed(1)}%), Speed (${_fmtSpeed(speedMs)})'),
    );
  }

  MetricTooltipSpec buildRunningEffectiveness({
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    DetectedHardwareProfile? hardware,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final isStryd = hardware?.isStrydPower ?? false;
    final hasPower = hardware?.streams.hasPower ?? true;
    final isMulti = _isPerLapMulti(runTypeMode, distinctActiveRunTypes);
    final effectiveRt =
        _effectiveRt(runType, runTypeMode, distinctActiveRunTypes);
    final band = evaluator.getReBand(effectiveRt, isStrydPower: isStryd);
    final cMechBand = evaluator.getSpecificMechanicalCostBand(effectiveRt, isStrydPower: isStryd);
    final powerLabel = !hasPower
        ? (isIt ? 'Sensore Potenza Richiesto' : 'Power Sensor Required')
        : (isStryd ? 'Stryd Footpod' : 'Garmin Native Power');

    return MetricTooltipSpec(
      title: isIt ? 'Running Effectiveness (RE_GAP)' : 'Running Effectiveness (RE_GAP)',
      formula: 'RE_GAP = (m * v_GAP) / Power',
      whatItIs: isIt
          ? 'Efficienza meccanica di conversione dei Watt di potenza meccanica in velocità orizzontale corretta per la pendenza (GAP).'
          : 'Mechanical conversion efficiency of mechanical Watts into grade-adjusted forward velocity.',
      runningImpact: isIt
          ? 'Valori più alti indicano che meno Watt di spesa metabolica sono dispersi in oscillazioni o frenate.'
          : 'Higher values demonstrate that less mechanical power is wasted on vertical or braking vectors.',
      optimalRange: isMulti
          ? _perLapOptSummary(locale, distinctActiveRunTypes)
          : '>= ${band.optimalMin!.toStringAsFixed(2)} kg/N (<= ${cMechBand.optimalMax!.toStringAsFixed(2)} J/kg/m)',
      monitorRange: isMulti
          ? _perLapMonSummary(locale, distinctActiveRunTypes)
          : '${band.monitorMin!.toStringAsFixed(2)} – ${band.optimalMin!.toStringAsFixed(2)} kg/N (${cMechBand.optimalMax!.toStringAsFixed(2)}–${cMechBand.monitorMax!.toStringAsFixed(2)} J/kg/m)',
      actionNeededRange: isMulti
          ? _perLapActSummary(locale, distinctActiveRunTypes)
          : '< ${band.monitorMin!.toStringAsFixed(2)} kg/N (> ${cMechBand.monitorMax!.toStringAsFixed(2)} J/kg/m)',
      calibrationDrivers: isIt
          ? 'Massa Corporea (${profile.weightKg.toStringAsFixed(0)} kg), Sensore Potenza ($powerLabel), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'Velocità GAP (${effectiveRt.label(locale)})'}'
          : 'Body Mass (${profile.weightKg.toStringAsFixed(0)} kg), Power Sensor ($powerLabel), ${isMulti ? _perLapTargetLabel(locale, distinctActiveRunTypes) : 'GAP Speed (${effectiveRt.label(locale)})'}',
    );
  }

  // =========================================================================
  // CATEGORY 4: SYMMETRY & DURABILITY DRIFT (Cards 4.1 - 4.4)
  // =========================================================================

  MetricTooltipSpec buildGctBalance({
    required RunnerProfile profile,
    required AppLocale locale,
    DetectedHardwareProfile? hardware,
  }) {
    final isIt = locale == AppLocale.it;
    final sensorBadge = _placementDriverLabel(hardware, isIt);
    return MetricTooltipSpec(
      title: isIt ? 'Bilanciamento TCS (Sinistra / Destra)' : 'Ground Contact Time Balance (L / R)',
      formula: 'B_L = stance_time_balance',
      whatItIs: isIt
          ? 'Percentuale di ripartizione del tempo di contatto tra il piede sinistro e il piede destro.'
          : 'Percentage distribution of ground contact time between left and right feet.',
      runningImpact: isIt
          ? 'L\'appoggio simmetrico (50.0% / 50.0%) distribuisce lo stress meccanico uniformemente su entrambe le catene cinetiche.'
          : 'Symmetrical stance distribution balances mechanical loading evenly across both kinetic chains.',
      optimalRange: '49.2% – 50.8% L (Δtc <= 4.5 ms)',
      monitorRange: isIt
          ? '48.2%–49.2% o 50.8%–51.8% L (Δtc: 4.5–9.0 ms)'
          : '48.2%–49.2% or 50.8%–51.8% L (Δtc: 4.5–9.0 ms)',
      actionNeededRange: isIt
          ? '< 48.2% o > 51.8% L (Δtc > 9.0 ms)'
          : '< 48.2% or > 51.8% L (Δtc > 9.0 ms)',
      calibrationDrivers: isIt
          ? 'Posizionamento ($sensorBadge), Differenza Contatto Sin/Des (Δtc)'
          : 'Sensor Placement ($sensorBadge), Bilateral Contact Delta (Δtc)',
    );
  }

  MetricTooltipSpec buildAerobicDecoupling({
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    bool isHillyCourse = false,
  }) {
    final isIt = locale == AppLocale.it;
    final optMax = isHillyCourse ? 5.0 : runType.coefficients.decouplingOptMax;
    final warnMax = isHillyCourse ? 7.0 : runType.coefficients.decouplingWarnMax;

    return MetricTooltipSpec(
      title: isIt ? 'Disaccoppiamento Aerobico (Pa:Hr)' : 'Aerobic Decoupling (Pa:Hr)',
      formula: 'Decoupling = (EF_H1 - EF_H2) / EF_H1 * 100',
      whatItIs: isIt
          ? 'Incremento della frequenza cardiaca rispetto al passo regolato per la pendenza (GAP) tra la prima e la seconda metà della sessione.'
          : 'Rise in heart rate relative to grade-adjusted speed from Half 1 to Half 2.',
      runningImpact: isIt
          ? 'Un disaccoppiamento contenuto dimostra un\'eccellente tenuta della base aerobica mitocondriale e corretta idratazione.'
          : 'Low decoupling verifies robust mitochondrial aerobic durability and adequate hydration.',
      optimalRange: '<= ${optMax.toStringAsFixed(1)}%',
      monitorRange: '${optMax.toStringAsFixed(1)}% – ${warnMax.toStringAsFixed(1)}%',
      actionNeededRange: '> ${warnMax.toStringAsFixed(1)}%',
      calibrationDrivers: isIt
          ? 'Tipo Corsa (${runType.label(locale)}), SAN FC (${profile.lthr} bpm), Soglia Adattiva G_eff (0 min se Warm-Up >=3 min escluso; Work-Bout Pa:Hr su ripetute attive), Dislivello (${isHillyCourse ? 'Collinare' : 'Regolare'})'
          : 'Run Type (${runType.label(locale)}), Threshold HR (${profile.lthr} bpm), Adaptive Gate G_eff (0 min when Warm-Up >=3 min excluded; Work-Bout Pa:Hr on active intervals), Course (${isHillyCourse ? 'Hilly' : 'Flat/Rolling'})',
    );
  }

  MetricTooltipSpec buildBfdi({
    required SessionRunType runType,
    required AppLocale locale,
  }) {
    final isIt = locale == AppLocale.it;
    final optMax = runType.coefficients.bfdiOptMax;
    final warnMax = runType.coefficients.bfdiWarnMax;

    return MetricTooltipSpec(
      title: isIt ? 'Indice Deriva da Fatica (BFDI)' : 'Biomechanical Fatigue Drift (BFDI)',
      formula: 'BFDI = Iso-Pace T1 -> T3 Multi-Metric Drift',
      whatItIs: isIt
          ? 'Indice diagnostico multilivello che quantifica il degrado di rigidezza elastica, tempo di contatto e oscillazione verticale nell\'ultimo terzo di gara a parità di passo.'
          : 'Composite index quantifying degradation in leg stiffness, ground contact, and vertical bounce in the final third of the run.',
      runningImpact: isIt
          ? 'Un punteggio basso (< 25) garantisce che la tecnica di corsa rimanga stabile anche sotto affaticamento glicogenico.'
          : 'A low score (< 25) verifies that running economy and spring mechanics held rock-solid under glycogen depletion.',
      optimalRange: '< ${optMax.toStringAsFixed(0)} / 100',
      monitorRange: '${optMax.toStringAsFixed(0)} – ${warnMax.toStringAsFixed(0)} / 100',
      actionNeededRange: '> ${warnMax.toStringAsFixed(0)} / 100',
      calibrationDrivers: isIt
          ? 'Tipo Corsa (${runType.label(locale)}), Confronto Iso-Passo su Distanza Concatenata Analizzata (T1 vs T3 riancorati su lap filtrati, min 300 m / 90 s)'
          : 'Run Type (${runType.label(locale)}), Iso-Pace Comparison along Concatenated Analyzed Distance (T1 vs T3 re-anchored on filtered laps, min 300 m / 90 s)',
    );
  }

  MetricTooltipSpec buildAsymmetryShift({
    required AppLocale locale,
  }) {
    final isIt = locale == AppLocale.it;
    return MetricTooltipSpec(
      title: isIt ? 'Deriva Asimmetria da Fatica (Δ|AI_GCT|)' : 'Fatigue Asymmetry Drift (Δ|AI_GCT|)',
      formula: 'Δ|AI_GCT| = |B_L,T3 - 50| - |B_L,T1 - 50|',
      whatItIs: isIt
          ? 'Misura la variazione di sbilanciamento tra arto sinistro e destro tra l\'inizio (T1) e la fine (T3) della sessione.'
          : 'Measures change in left-to-right stance asymmetry from early run (T1) to late run (T3).',
      runningImpact: isIt
          ? 'Distingue una lieve asimmetria anatomica o di montaggio del sensore da un vero cedimento neuromuscolare di un singolo arto.'
          : 'Distinguishes static sensor pod offset from genuine late-run unilateral muscular fatigue.',
      optimalRange: '<= +0.40%',
      monitorRange: '+0.40% – +0.90%',
      actionNeededRange: '> +0.90%',
      calibrationDrivers: isIt
          ? 'Sbilanciamento Inizio Corsa (T1: 10–35%) vs Fine Corsa (T3: 70–95%)'
          : 'Early Run (T1: 10–35%) vs Late Run (T3: 70–95%) Bilateral Stance Shift',
    );
  }

  MetricTooltipSpec buildHealthPillarSpec({
    required String pillarId,
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    bool isHillyCourse = false,
    DetectedHardwareProfile? hardware,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    switch (pillarId) {
      case 'overall':
        return buildOverallHealthScore(
          profile: profile,
          runType: runType,
          locale: locale,
          runTypeMode: runTypeMode,
          distinctActiveRunTypes: distinctActiveRunTypes,
        );
      case 'springMass':
        return buildSpringMassPillar(
          profile: profile,
          runType: runType,
          locale: locale,
          runTypeMode: runTypeMode,
          distinctActiveRunTypes: distinctActiveRunTypes,
        );
      case 'economy':
        return buildEconomyPillar(
          profile: profile,
          runType: runType,
          locale: locale,
          hardware: hardware,
          runTypeMode: runTypeMode,
          distinctActiveRunTypes: distinctActiveRunTypes,
        );
      case 'symmetry':
        return buildSymmetryPillar(profile: profile, runType: runType, locale: locale, hardware: hardware);
      case 'durability':
        return buildDurabilityPillar(profile: profile, runType: runType, locale: locale, isHillyCourse: isHillyCourse);
      default:
        return buildOverallHealthScore(
          profile: profile,
          runType: runType,
          locale: locale,
          runTypeMode: runTypeMode,
          distinctActiveRunTypes: distinctActiveRunTypes,
        );
    }
  }

  MetricTooltipSpec buildKpiSpec({
    required String kpiId,
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    double speedMs = 3.1746,
    bool isHillyCourse = false,
    DetectedHardwareProfile? hardware,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    switch (kpiId) {
      case '1.1_kleg':
        return buildLegStiffness(profile: profile, runType: runType, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
      case '1.2_kvert':
        return buildVerticalStiffness(profile: profile, runType: runType, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
      case '1.3_peak_force':
        return buildPeakForce(profile: profile, runType: runType, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
      case '1.4_sef':
        return buildSef(profile: profile, runType: runType, locale: locale, hardware: hardware, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
      case '2.1_cadence':
        return buildCadence(profile: profile, runType: runType, speedMs: speedMs, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
      case '2.2_gct':
        return buildGct(profile: profile, runType: runType, speedMs: speedMs, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
      case '2.3_flight_time':
        return buildFlightTime(runType: runType, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
      case '2.4_step_duty_factor':
        return buildDutyFactor(runType: runType, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
      case '3.1_step_length':
        return buildStepLength(profile: profile, runType: runType, speedMs: speedMs, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
      case '3.2_vertical_ratio':
        return buildVerticalRatio(profile: profile, runType: runType, locale: locale, hardware: hardware, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
      case '3.3_ori':
        return buildOri(profile: profile, runType: runType, speedMs: speedMs, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
      case '3.4_re_gap':
        return buildRunningEffectiveness(profile: profile, runType: runType, locale: locale, hardware: hardware, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
      case '4.1_gct_balance':
        return buildGctBalance(profile: profile, locale: locale, hardware: hardware);
      case '4.2_aerobic_decoupling':
        return buildAerobicDecoupling(profile: profile, runType: runType, locale: locale, isHillyCourse: isHillyCourse);
      case '4.3_bfdi':
        return buildBfdi(runType: runType, locale: locale);
      case '4.4_asymmetry_shift':
        return buildAsymmetryShift(locale: locale);
      default:
        return buildLegStiffness(profile: profile, runType: runType, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctActiveRunTypes);
    }
  }

  static String _placementDriverLabel(DetectedHardwareProfile? hardware, bool isIt) {
    if (hardware == null) {
      return isIt ? 'Rilevato da File' : 'Auto-Detected';
    }
    final tier = hardware.inferredPlacementTier;
    if (tier == null) {
      return isIt ? 'Senza Running Dynamics' : 'No Running Dynamics';
    }
    if (hardware.placementConfidence == DetectedPlacementConfidence.assumedUnknownFallback) {
      return isIt ? 'Tier 4 Stimato (Fallback)' : 'Tier 4 Estimated (Fallback)';
    }
    switch (tier) {
      case SensorPlacementTier.tier1PelvicCoM:
        return isIt ? 'Tier 1 CoM (Verificato)' : 'Tier 1 CoM (Verified)';
      case SensorPlacementTier.tier2ThoracicStrap:
        return isIt ? 'Tier 2 Torace (Verificato)' : 'Tier 2 Chest (Verified)';
      case SensorPlacementTier.tier3Footpod:
        return isIt ? 'Tier 3 Footpod (Verificato)' : 'Tier 3 Footpod (Verified)';
      case SensorPlacementTier.tier4WristOnly:
        return isIt ? 'Tier 4 Polso (Verificato)' : 'Tier 4 Wrist (Verified)';
    }
  }

  static String _fmtPace(double secPerKm) {
    if (secPerKm <= 0.0 || secPerKm.isNaN || secPerKm.isInfinite) return '4:35';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  static String _fmtSpeed(double speedMs) {
    if (speedMs <= 0.1) return '5:15 /km';
    final secPerKm = 1000.0 / speedMs;
    return '${_fmtPace(secPerKm)} /km';
  }
}
