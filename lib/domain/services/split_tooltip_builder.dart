import 'dart:math' as math;

import '../models/analyzed_activity.dart';
import '../models/app_locale.dart';
import '../models/detected_hardware.dart';
import '../models/runner_profile.dart';
import '../models/session_run_type.dart';
import 'threshold_evaluator.dart';

class SplitColumnTooltipSpec {
  final int columnIndex;
  final String shortHeaderLabel;
  final String fullTitle;
  final String whatItIs;
  final String runningImpact;
  final String optimalRange;
  final String monitorRange;
  final String actionNeededRange;
  final String calibrationDrivers;
  final String dynamicTarget;

  SplitColumnTooltipSpec({
    required this.columnIndex,
    required this.shortHeaderLabel,
    required this.fullTitle,
    required this.whatItIs,
    required this.runningImpact,
    required this.optimalRange,
    required this.monitorRange,
    required this.actionNeededRange,
    required this.calibrationDrivers,
    String? dynamicTarget,
  }) : dynamicTarget = dynamicTarget ??
            '$optimalRange\n$monitorRange\n$actionNeededRange\n$calibrationDrivers';
}

class SplitTooltipBuilder {
  final ThresholdEvaluator _evaluator;

  const SplitTooltipBuilder({ThresholdEvaluator evaluator = const ThresholdEvaluator()})
      : _evaluator = evaluator;

  List<SplitColumnTooltipSpec> buildAllTooltips({
    required AnalyzedActivity activity,
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    bool showGarminLaps = false,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final uniqueSortedTypes = distinctActiveRunTypes.toSet().toList()
      ..sort((a, b) => a.intensityOrder.compareTo(b.intensityOrder));
    final bool isMultiPerLap =
        runTypeMode == RunTypeMode.perLap && uniqueSortedTypes.length >= 2;
    final SessionRunType effectiveSingleType =
        (runTypeMode == RunTypeMode.perLap && uniqueSortedTypes.length == 1)
            ? uniqueSortedTypes.first
            : runType;
    final coef = effectiveSingleType.coefficients;
    final hardware = activity.detectedHardware;
    final isStryd = hardware.isStrydPower;
    final placementLabel = _placementLabel(hardware, isIt);

    final n = showGarminLaps ? activity.garminLaps.length : activity.autoKmSplits.length;
    final t1End = math.max(1, (n * 0.35).round());
    final t3Start = math.min(n, (n * 0.70).round() + 1);
    final totalDistKm = (activity.totalDistanceM / 1000.0).toStringAsFixed(2);
    final runTypeLabel = isMultiPerLap
        ? uniqueSortedTypes.map((t) => t.shortLabel(locale)).join(' • ')
        : effectiveSingleType.label(locale);
    final l0M = profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;
    final l0Cm = (l0M * 100.0).toStringAsFixed(0);
    final massKg = profile.weightKg.toStringAsFixed(0);

    final paceLT = profile.thresholdPaceSecPerKm > 0.1 ? profile.thresholdPaceSecPerKm : 275.0;
    final paceLTStr = _formatPace(paceLT);
    final paceOptFastStr = _formatPace(paceLT / coef.ifMax);
    final paceOptSlowStr = _formatPace(paceLT / coef.ifMin);
    final paceWarnFastStr = _formatPace(paceLT / (coef.ifMax + coef.deltaIfWarn));
    final paceWarnSlowStr = _formatPace(paceLT / math.max(0.40, coef.ifMin - coef.deltaIfWarn));

    final ifMinPct = (coef.ifMin * 100.0).toStringAsFixed(0);
    final ifMaxPct = (coef.ifMax * 100.0).toStringAsFixed(0);

    final lthr = profile.lthr;
    final hrOptMin = (coef.hrMinFactor * lthr).round();
    final hrOptMax = math.min(profile.maxHr, (coef.hrMaxFactor * lthr).round());
    final hrWarnMin = math.max(profile.restingHr, ((coef.hrMinFactor - coef.deltaHrWarn) * lthr).round());
    final hrWarnMax = math.min(profile.maxHr, ((coef.hrMaxFactor + coef.deltaHrWarn) * lthr).round());

    final vLT = profile.thresholdSpeedMs > 0.1 ? profile.thresholdSpeedMs : (1000.0 / 275.0);
    final cSensor = isStryd ? 1.04 : 1.32;
    final pLT = profile.rFtpWatts != null ? profile.rFtpWatts!.toDouble() : (cSensor * profile.weightKg * vLT);
    final pOptMin = (coef.powerMinFactor * pLT).round();
    final pOptMax = (coef.powerMaxFactor * pLT).round();
    final pWarnMin = ((coef.powerMinFactor - 0.05) * pLT).round();
    final pWarnMax = ((coef.powerMaxFactor + 0.05) * pLT).round();
    final wkgOptMin = ((coef.powerMinFactor * pLT) / profile.weightKg).toStringAsFixed(2);
    final wkgOptMax = ((coef.powerMaxFactor * pLT) / profile.weightKg).toStringAsFixed(2);
    final sensorPowerType = isStryd ? 'Stryd Footpod' : 'Garmin Native Power';

    final reBand = _evaluator.getReBand(effectiveSingleType, isStrydPower: isStryd);
    final reOptMin = reBand.optimalMin?.toStringAsFixed(2) ?? '0.73';
    final reWarnMin = reBand.monitorMin?.toStringAsFixed(2) ?? '0.67';
    final cmechOptMax = isStryd ? '1.05' : (effectiveSingleType == SessionRunType.marathonSteady ? '1.38' : '1.40');
    final cmechWarnMax = isStryd ? '1.14' : '1.52';

    final avgSpeed = activity.avgSpeedMs > 0.1 ? activity.avgSpeedMs : 3.1746;
    final splitPaceStr = _formatPace(activity.avgPaceSecPerKm);

    final cadBand = _evaluator.getCadenceBand(avgSpeed, profile, effectiveSingleType);
    final spmRef = (152.0 + (6.5 * avgSpeed)) * math.sqrt(0.85 / l0M) + coef.cadenceShiftSpm;
    final cadOptMin = (cadBand.optimalMin ?? 170.0).toStringAsFixed(1);
    final cadOptMax = (cadBand.optimalMax ?? 190.0).toStringAsFixed(1);
    final cadWarnMin = (cadBand.monitorMin ?? 165.0).toStringAsFixed(1);
    final cadWarnMax = (cadBand.monitorMax ?? 196.0).toStringAsFixed(1);
    final cadRefStr = spmRef.toStringAsFixed(1);

    final stepBand = _evaluator.getStepLengthBand(avgSpeed, profile, effectiveSingleType);
    final stepRef = spmRef > 0 ? (60.0 * avgSpeed) / spmRef : 1.0;
    final stepOptMin = (stepBand.optimalMin ?? 0.95).toStringAsFixed(2);
    final stepOptMax = (stepBand.optimalMax ?? 1.15).toStringAsFixed(2);
    final stepWarnMin = (stepBand.monitorMin ?? 0.90).toStringAsFixed(2);
    final stepWarnMax = (stepBand.monitorMax ?? 1.20).toStringAsFixed(2);
    final stepRefStr = stepRef.toStringAsFixed(2);

    final gctBand = _evaluator.getGctBand(avgSpeed, profile, effectiveSingleType);
    final gctOptMax = (gctBand.optimalMax ?? 255.0).toStringAsFixed(1);
    final gctWarnMax = (gctBand.monitorMax ?? 273.0).toStringAsFixed(1);
    final refGct = (325.0 - (24.0 * avgSpeed)) * math.sqrt(l0M / 0.85);

    final flightOptMin = coef.flightOptMinMs.toStringAsFixed(0);
    final flightWarnMin = coef.flightWarnMinMs.toStringAsFixed(0);

    final dfOptMax = coef.dfOptMax.toStringAsFixed(1);
    final dfWarnMax = coef.dfWarnMax.toStringAsFixed(1);

    final voBand = _evaluator.getVerticalOscillationBand(profile, effectiveSingleType);
    final voOptMax = voBand.optimalMax?.toStringAsFixed(1) ?? '8.7';
    final voWarnMax = voBand.monitorMax?.toStringAsFixed(1) ?? '10.2';

    final vrOptMax = coef.vrOptMax.toStringAsFixed(1);
    final vrWarnMax = coef.vrWarnMax.toStringAsFixed(1);

    final klegOptMin = (profile.weightKg * coef.normKLegOptMin).toStringAsFixed(2);
    final klegOptMax = (profile.weightKg * coef.normKLegOptMax).toStringAsFixed(2);
    final klegWarnMin = (profile.weightKg * coef.normKLegWarnMin).toStringAsFixed(2);
    final normKlegMin = coef.normKLegOptMin.toStringAsFixed(3);
    final normKlegMax = coef.normKLegOptMax.toStringAsFixed(3);
    final normKlegWarnMin = coef.normKLegWarnMin.toStringAsFixed(3);

    final rawSpecs = [
      // 1. SPLIT
      SplitColumnTooltipSpec(
        columnIndex: 0,
        shortHeaderLabel: 'SPLIT',
        fullTitle: isIt ? 'Indice Split / Lap' : 'Split / Lap Index',
        whatItIs: isIt
            ? 'Indice progressivo del chilometro (split da 1 km) o del lap registrato durante l\'allenamento.'
            : 'Sequential index of the 1 km split or manual/programmed workout lap.',
        runningImpact: isIt
            ? 'Permette di seguire l\'evoluzione longitudinale della sessione e individuare il chilometro esatto in cui ritmo, pendenza o fatica neuromuscolare hanno modificato la biomeccanica.'
            : 'Allows you to track longitudinal progression and pinpoint the exact kilometer where pacing, terrain grade, or neuromuscular fatigue altered your mechanics.',
        optimalRange: isIt ? 'Inizio Corsa (T1: Split 1–$t1End): Riferimento Fresco' : 'T1 Early (Splits 1–$t1End): Fresh Baseline',
        monitorRange: isIt ? 'Metà Corsa (T2: Split ${t1End + 1}–${t3Start - 1}): Andatura Regolare' : 'T2 Middle (Splits ${t1End + 1}–${t3Start - 1}): Steady State',
        actionNeededRange: isIt ? 'Fine Corsa (T3: Split $t3Start–$n): Monitora Deriva da Fatica' : 'T3 Late (Splits $t3Start–$n): Watch for Fatigue Drift',
        calibrationDrivers: isIt ? 'Split Totali: $n, Tipo Corsa: $runTypeLabel' : 'Total Splits: $n, Run Type: $runTypeLabel',
      ),

      // 2. DIST
      SplitColumnTooltipSpec(
        columnIndex: 1,
        shortHeaderLabel: 'DIST',
        fullTitle: isIt ? 'Distanza Frazione (km)' : 'Split Distance (km)',
        whatItIs: isIt
            ? 'Distanza orizzontale attiva percorsa durante lo split o il lap, espressa in chilometri (km).'
            : 'Active horizontal ground distance covered during the split or lap, in kilometers (km).',
        runningImpact: isIt
            ? 'Distingue gli split standard da 1,00 km dalle frazioni finali parziali o dalle ripetute a distanza variabile.'
            : 'Identifies standard 1.00 km auto-splits versus partial final splits or variable-distance interval bouts.',
        optimalRange: isIt ? '0,95 – 1,05 km (Auto-Split Standard da 1 km)' : '0.95 – 1.05 km (Standard 1 km Split)',
        monitorRange: isIt ? '0,50 – 0,95 km o 1,05 – 2,00 km (Lap Personalizzato o Frazione)' : '0.50 – 0.95 km or 1.05 – 2.00 km (Custom / Interval Lap)',
        actionNeededRange: isIt ? '< 0,50 km (Frazione Breve o Allungo)' : '< 0.50 km (Short Bout / Stride)',
        calibrationDrivers: isIt ? 'Distanza Totale Sessione: $totalDistKm km ($runTypeLabel)' : 'Total Session Distance: $totalDistKm km ($runTypeLabel)',
      ),

      // 3. PACE
      SplitColumnTooltipSpec(
        columnIndex: 2,
        shortHeaderLabel: 'PACE',
        fullTitle: isIt ? 'Passo Reale al Suolo (min/km)' : 'Ground Pace (min/km)',
        whatItIs: isIt
            ? 'Passo reale di corsa al suolo in minuti e secondi al chilometro (min/km), inversamente proporzionale alla velocità orizzontale (1000 / v).'
            : 'Actual GPS ground running pace in minutes and seconds per kilometer (min/km), inversely proportional to horizontal speed (1000 / v).',
        runningImpact: isIt
            ? 'Misura primaria della velocità esterna di corsa; è fortemente influenzata dalle pendenze (salite/discese) e dal vento.'
            : 'Primary measure of external running speed; strongly influenced by uphill/downhill gradients and wind.',
        optimalRange: '$paceOptFastStr – $paceOptSlowStr /km',
        monitorRange: '$paceWarnFastStr–$paceOptFastStr o $paceOptSlowStr–$paceWarnSlowStr /km',
        actionNeededRange: '< $paceWarnFastStr o > $paceWarnSlowStr /km',
        calibrationDrivers: isIt
            ? 'Ritmo Soglia LT=$paceLTStr/km, Tipo Corsa=$runTypeLabel ($ifMinPct%–$ifMaxPct% v_LT)'
            : 'Threshold Pace LT=$paceLTStr/km, Run Type=$runTypeLabel ($ifMinPct%–$ifMaxPct% v_LT)',
      ),

      // 4. GAP
      SplitColumnTooltipSpec(
        columnIndex: 3,
        shortHeaderLabel: 'GAP',
        fullTitle: isIt ? 'Passo Pendenza Minetti (GAP)' : 'Grade-Adjusted Pace (GAP)',
        whatItIs: isIt
            ? 'Passo Regolato per la Pendenza (min/km) calcolato con il modello metabolico di Minetti (2002) Cr(i): indica il passo equivalente in pianura a parità di costo energetico.'
            : 'Grade-Adjusted Pace (min/km) computed via the Minetti (2002) metabolic energy cost polynomial Cr(i): the equivalent flat-road pace requiring the same metabolic energy expenditure.',
        runningImpact: isIt
            ? 'Neutralizza l\'effetto di salite e discese per valutare la reale regolarità dello sforzo metabolico su percorsi ondulati.'
            : 'Neutralizes hills so you can judge true physiological pacing discipline across climbs and descents without terrain bias.',
        optimalRange: '$paceOptFastStr – $paceOptSlowStr /km',
        monitorRange: '$paceWarnFastStr–$paceOptFastStr o $paceOptSlowStr–$paceWarnSlowStr /km',
        actionNeededRange: '< $paceWarnFastStr o > $paceWarnSlowStr /km',
        calibrationDrivers: isIt
            ? 'Ritmo Soglia LT=$paceLTStr/km, Tipo Corsa=$runTypeLabel, Modello Pendenza Minetti C_r(i)'
            : 'Threshold Pace LT=$paceLTStr/km, Run Type=$runTypeLabel, Minetti Grade Model C_r(i)',
      ),

      // 5. GRADE
      SplitColumnTooltipSpec(
        columnIndex: 4,
        shortHeaderLabel: 'GRADE',
        fullTitle: isIt ? 'Pendenza Media (%)' : 'Average Grade (%)',
        whatItIs: isIt
            ? 'Pendenza media del terreno g = (Δquota / Δdistanza) * 100 nello split (+% salita, -% discesa).'
            : 'Mean terrain slope g = (Δaltitude / Δdistance) * 100 over the split (+% uphill, -% downhill).',
        runningImpact: isIt
            ? 'La salita accorcia naturalmente la falcata, aumenta il duty factor e il costo metabolico; la discesa accentua le forze eccentriche di frenata (F_max).'
            : 'Uphill grades naturally shorten step length, increase duty factor, and raise metabolic power; steep downhills increase eccentric braking peak forces (F_max).',
        optimalRange: isIt ? '-1,5% a +1,5% (Pianeggiante)' : '-1.5% to +1.5% (Flat / Quasi-Flat)',
        monitorRange: isIt ? '-3,5% a -1,5% o +1,5% a +3,5% (Ondulato)' : '-3.5% to -1.5% or +1.5% to +3.5% (Rolling)',
        actionNeededRange: isIt ? '< -3,5% (Discesa Ripida) o > +3,5% (Salita Ripida)' : '< -3.5% (Steep Downhill) or > +3.5% (Steep Climb)',
        calibrationDrivers: isIt ? 'Altimetria Barometrica + Filtro Mobile Distanza (>=30 m)' : 'Barometric Altitude + GPS Distance Smoothing Window (>=30 m)',
      ),

      // 6. HR
      SplitColumnTooltipSpec(
        columnIndex: 5,
        shortHeaderLabel: 'HR',
        fullTitle: isIt ? 'Frequenza Cardiaca Media (bpm)' : 'Average Heart Rate (bpm)',
        whatItIs: isIt
            ? 'Frequenza cardiaca media in battiti al minuto (bpm) registrata durante lo split.'
            : 'Mean cardiac contraction frequency in beats per minute (bpm) during the split.',
        runningImpact: isIt
            ? 'Riflette il carico cardiovascolare interno. Una deriva verso l\'alto a parità di GAP segnala disidratazione o deplezione di glicogeno nelle fibre lente.'
            : 'Reflects internal cardiovascular strain. Progressive upward drift at constant GAP indicates dehydration or slow-twitch glycogen depletion.',
        optimalRange: '$hrOptMin – $hrOptMax bpm',
        monitorRange: '$hrWarnMin–$hrOptMin o $hrOptMax–$hrWarnMax bpm',
        actionNeededRange: '< $hrWarnMin o > $hrWarnMax bpm',
        calibrationDrivers: isIt
            ? 'SAN FC=$lthr bpm, FC Max=${profile.maxHr} bpm, FC Riposo=${profile.restingHr} bpm, Tipo Corsa=$runTypeLabel'
            : 'LTHR=$lthr bpm, Max HR=${profile.maxHr} bpm, Rest HR=${profile.restingHr} bpm, Run Type=$runTypeLabel',
      ),

      // 7. POWER
      SplitColumnTooltipSpec(
        columnIndex: 6,
        shortHeaderLabel: 'POWER',
        fullTitle: isIt ? 'Potenza Meccanica Esterna (W)' : 'Mechanical Running Power (W)',
        whatItIs: isIt
            ? 'Potenza meccanica esterna di corsa in Watt (W), che integra propulsione orizzontale, lavoro verticale contro la gravità e dislivello.'
            : 'External mechanical running power output in Watts (W), integrating horizontal propulsion, vertical oscillation work, and grade potential energy.',
        runningImpact: isIt
            ? 'Fornisce una misura istantanea del lavoro meccanico erogato senza il ritardo fisiologico tipico della frequenza cardiaca.'
            : 'Provides an instantaneous measure of mechanical output with zero physiological lag on hills or surges.',
        optimalRange: '$pOptMin – $pOptMax W ($wkgOptMin–$wkgOptMax W/kg)',
        monitorRange: '$pWarnMin–$pOptMin o $pOptMax–$pWarnMax W',
        actionNeededRange: '< $pWarnMin o > $pWarnMax W',
        calibrationDrivers: isIt
            ? 'Massa Corporea m=$massKg kg, Potenza Soglia P_LT=${pLT.toStringAsFixed(0)} W ($sensorPowerType), Tipo Corsa=$runTypeLabel'
            : 'Body Mass m=$massKg kg, Threshold Power P_LT=${pLT.toStringAsFixed(0)} W ($sensorPowerType), Run Type=$runTypeLabel',
      ),

      // 8. RE_GAP
      SplitColumnTooltipSpec(
        columnIndex: 7,
        shortHeaderLabel: 'RE_GAP',
        fullTitle: isIt ? 'Running Effectiveness GAP (kg/N)' : 'Running Effectiveness GAP (kg/N)',
        whatItIs: isIt
            ? 'Running Effectiveness corretta per la pendenza RE_GAP = (m * v_GAP) / P in kg/N (m/s di velocità generati per ogni W/kg di potenza).'
            : 'Grade-Adjusted Running Effectiveness RE_GAP = (m * v_GAP) / P in kg/N (m/s of grade-adjusted speed generated per W/kg of power).',
        runningImpact: isIt
            ? 'Quantifica l\'efficienza con cui la tua biomeccanica converte i Watt meccanici in velocità di avanzamento. Più è alta, minore è l\'energia sprecata.'
            : 'Quantifies how efficiently your biomechanics convert mechanical Watts into forward speed. Higher RE means less wasted vertical or braking work.',
        optimalRange: '>= $reOptMin kg/N (<= $cmechOptMax J/kg/m)',
        monitorRange: '$reWarnMin – $reOptMin kg/N',
        actionNeededRange: '< $reWarnMin kg/N (> $cmechWarnMax J/kg/m)',
        calibrationDrivers: isIt
            ? 'Massa Corporea m=$massKg kg, Sensore Potenza ($sensorPowerType), Velocità GAP Split'
            : 'Body Mass m=$massKg kg, Power Sensor ($sensorPowerType), Split GAP Speed',
      ),

      // 9. CADENCE
      SplitColumnTooltipSpec(
        columnIndex: 8,
        shortHeaderLabel: 'CADENCE',
        fullTitle: isIt ? 'Cadenza Totale (pam / spm)' : 'Total Running Cadence (spm)',
        whatItIs: isIt
            ? 'Frequenza totale dei passi di entrambi i piedi in passi al minuto (pam / spm).'
            : 'Total step rate of both feet in steps per minute (spm).',
        runningImpact: isIt
            ? 'Una cadenza adeguata alla lunghezza dell\'arto avvicina l\'appoggio al baricentro, riducendo l\'impulso frenante e i carichi articolari su ginocchia e tibie.'
            : 'Higher cadence closer to your leg-length natural frequency places foot strike closer to your Center of Mass, reducing braking impulse and peak joint loading.',
        optimalRange: '$cadOptMin – $cadOptMax spm (Ref: $cadRefStr spm)',
        monitorRange: '$cadWarnMin–$cadOptMin o $cadOptMax–$cadWarnMax spm',
        actionNeededRange: '< $cadWarnMin o > $cadWarnMax spm',
        calibrationDrivers: isIt
            ? 'Lunghezza Gamba L0=$l0Cm cm, Andatura Split ($splitPaceStr/km), Tipo Corsa=$runTypeLabel'
            : 'Leg Length L0=$l0Cm cm, Split Pace ($splitPaceStr/km), Run Type=$runTypeLabel',
      ),

      // 10. STEP L
      SplitColumnTooltipSpec(
        columnIndex: 9,
        shortHeaderLabel: 'STEP L',
        fullTitle: isIt ? 'Ampiezza del Passo (m)' : 'Step Length (m)',
        whatItIs: isIt
            ? 'Distanza orizzontale coperta tra l\'appoggio di un piede e il successivo appoggio del piede opposto in metri (L_step = 60 * v / SPM).'
            : 'Horizontal distance covered from one foot strike to the opposite foot strike in meters (L_step = 60 * v / SPM).',
        runningImpact: isIt
            ? 'L\'ampiezza del passo deve nascere dalla spinta posteriore dell\'anca, non allungando il piede davanti al bacino in fase di atterraggio (overstriding).'
            : 'Step length should grow via backward hip extension push-off, not by reaching the front foot ahead of the pelvis (overstriding).',
        optimalRange: '$stepOptMin – $stepOptMax m (Ref: $stepRefStr m)',
        monitorRange: '$stepWarnMin–$stepOptMin o $stepOptMax–$stepWarnMax m',
        actionNeededRange: isIt
            ? '< $stepWarnMin o > $stepWarnMax m (Rischio Overstriding)'
            : '< $stepWarnMin or > $stepWarnMax m (Overstriding Reach)',
        calibrationDrivers: isIt
            ? 'Lunghezza Gamba L0=$l0Cm cm, Statura H=${profile.heightCm.toStringAsFixed(0)} cm, Andatura Split ($splitPaceStr/km)'
            : 'Leg Length L0=$l0Cm cm, Height H=${profile.heightCm.toStringAsFixed(0)} cm, Split Pace ($splitPaceStr/km)',
      ),

      // 11. GCT
      SplitColumnTooltipSpec(
        columnIndex: 10,
        shortHeaderLabel: 'GCT',
        fullTitle: isIt ? 'Tempo Contatto al Suolo (ms)' : 'Ground Contact Time (ms)',
        whatItIs: isIt
            ? 'Tempo di Contatto al Suolo (t_c) in millisecondi (ms): durata della fase di appoggio di ciascun piede ad ogni passo.'
            : 'Ground Contact Time (t_c) in milliseconds (ms): duration each foot remains in contact with the ground per step.',
        runningImpact: isIt
            ? 'Un TCS ridotto indica un\'ottima reattività elastica della caviglia; un suo aumento nel finale di corsa è il primo segnale di affaticamento neuromuscolare.'
            : 'Shorter GCT reflects crisp ankle stiffness and fast stretch-shortening recoil; rising GCT late in a run signals neuromuscular fatigue.',
        optimalRange: '<= $gctOptMax ms (Ref: ${refGct.toStringAsFixed(0)} ms)',
        monitorRange: '$gctOptMax – $gctWarnMax ms',
        actionNeededRange: '> $gctWarnMax ms',
        calibrationDrivers: isIt
            ? 'Lunghezza Gamba L0=$l0Cm cm, Andatura Split ($splitPaceStr/km), Tipo Corsa=$runTypeLabel'
            : 'Leg Length L0=$l0Cm cm, Split Pace ($splitPaceStr/km), Run Type=$runTypeLabel',
      ),

      // 12. FLIGHT
      SplitColumnTooltipSpec(
        columnIndex: 11,
        shortHeaderLabel: 'FLIGHT',
        fullTitle: isIt ? 'Tempo di Volo (ms)' : 'Flight Time (ms)',
        whatItIs: isIt
            ? 'Durata della fase aerea (t_f = T_step - t_c) in millisecondi (ms) tra lo stacco di un piede e l\'atterraggio dell\'altro.'
            : 'Aerial phase duration (t_f = T_step - t_c) in milliseconds (ms) where neither foot touches the ground.',
        runningImpact: isIt
            ? 'Un buon tempo di volo orizzontale deriva dalla restituzione gratuita di energia elastica del tendine d\'Achille anziché da lavoro muscolare extra.'
            : 'Sustained horizontal flight time comes from effective elastic recoil of the Achilles and plantar fascia rather than muscular effort.',
        optimalRange: '>= $flightOptMin ms',
        monitorRange: '$flightWarnMin – $flightOptMin ms',
        actionNeededRange: '< $flightWarnMin ms',
        calibrationDrivers: isIt
            ? 'Tipo Corsa=$runTypeLabel, Durata Passo T_step, Tempo Contatto t_c'
            : 'Run Type=$runTypeLabel, Step Period T_step, Ground Contact Time t_c',
      ),

      // 13. DUTY F
      SplitColumnTooltipSpec(
        columnIndex: 12,
        shortHeaderLabel: 'DUTY F',
        fullTitle: isIt ? 'Step Duty Factor (%)' : 'Step Duty Factor (%)',
        whatItIs: isIt
            ? 'Step Duty Factor DF_step = (t_c / T_step) * 100: percentuale della durata del passo trascorsa a contatto col suolo rispetto alla fase di volo.'
            : 'Step Duty Factor DF_step = (t_c / T_step) * 100: percentage of each step cycle spent on the ground versus in the air.',
        runningImpact: isIt
            ? 'Un Duty Factor contenuto indica una corsa elastica e reattiva; valori oltre il 78–80% segnalano una corsa "seduta" e schiacciata a terra.'
            : 'Lower Duty Factor indicates an elastic, spring-like gait; values creeping above 78–80% indicate a heavy, ground-bound "shuffling" stride.',
        optimalRange: '58.0% – $dfOptMax%',
        monitorRange: '$dfOptMax% – $dfWarnMax%',
        actionNeededRange: isIt ? '> $dfWarnMax% (Passo Schiacciato / Shuffling)' : '> $dfWarnMax% (Ground-Bound Shuffling)',
        calibrationDrivers: isIt ? 'Tipo Corsa=$runTypeLabel, Rapporto Contatto/Passo (t_c / T_step)' : 'Run Type=$runTypeLabel, Contact-to-Step Ratio (t_c / T_step)',
      ),

      // 14. V.OSC
      SplitColumnTooltipSpec(
        columnIndex: 13,
        shortHeaderLabel: 'V.OSC',
        fullTitle: isIt ? 'Oscillazione Verticale (cm)' : 'Vertical Oscillation (cm)',
        whatItIs: isIt
            ? 'Oscillazione Verticale (Δy) in centimetri (cm): escursione verticale del Centro di Massa ad ogni passo.'
            : 'Vertical Oscillation (Δy) in centimeters (cm): peak-to-trough vertical bounce of your Center of Mass on each step.',
        runningImpact: isIt
            ? 'Una minima escursione carica la molla dell\'arto, ma un rimbalzo eccessivo spreca ossigeno contro la gravità e aumenta i picchi d\'impatto.'
            : 'Some vertical motion is needed to load the leg spring, but excessive bounce wastes oxygen fighting gravity and amplifies landing shock.',
        optimalRange: '5.8 – $voOptMax cm',
        monitorRange: '$voOptMax – $voWarnMax cm',
        actionNeededRange: '> $voWarnMax cm',
        calibrationDrivers: isIt
            ? 'Lunghezza Gamba L0=$l0Cm cm, Tipo Corsa=$runTypeLabel, Posizionamento ($placementLabel)'
            : 'Leg Length L0=$l0Cm cm, Run Type=$runTypeLabel, Sensor Placement ($placementLabel)',
      ),

      // 15. V.RATIO
      SplitColumnTooltipSpec(
        columnIndex: 14,
        shortHeaderLabel: 'V.RATIO',
        fullTitle: isIt ? 'Rapporto Verticale (%)' : 'Vertical Ratio (%)',
        whatItIs: isIt
            ? 'Rapporto Verticale VR = (Δy / L_step) * 100: rapporto percentuale tra oscillazione verticale e lunghezza del passo.'
            : 'Vertical Ratio VR = (Δy / L_step) * 100: vertical bounce expressed as a percentage of horizontal step length.',
        runningImpact: isIt
            ? 'Indice diretto dell\'economia geometrica di corsa: più è basso, maggiore è la quota di energia indirizzata in avanti anziché verso l\'alto.'
            : 'Direct index of geometric propulsion economy: lower VR means a higher fraction of your effort propels you forward rather than upward.',
        optimalRange: '<= $vrOptMax%',
        monitorRange: '$vrOptMax% – $vrWarnMax%',
        actionNeededRange: '> $vrWarnMax%',
        calibrationDrivers: isIt
            ? 'Tipo Corsa=$runTypeLabel, Oscillazione Verticale Δy / Lunghezza Passo L_step'
            : 'Run Type=$runTypeLabel, Vertical Oscillation Δy / Step Length L_step',
      ),

      // 16. L / R BAL
      SplitColumnTooltipSpec(
        columnIndex: 15,
        shortHeaderLabel: 'L / R BAL',
        fullTitle: isIt ? 'Bilanciamento TCS (Sin/Des %)' : 'GCT Balance (Left/Right %)',
        whatItIs: isIt
            ? 'Ripartizione percentuale del Tempo di Contatto al Suolo tra piede Sinistro e Destro (B_L% / B_R%), dove 50,0% / 50,0% indica simmetria perfetta.'
            : 'Left vs. Right Ground Contact Time distribution (B_L% / B_R%), where 50.0% / 50.0% represents perfect bilateral symmetry.',
        runningImpact: isIt
            ? 'Scostamenti > 0,8% (o una deriva progressiva con la fatica) rivelano asimmetrie di stabilità dell\'anca, spinta della caviglia o compensi antalgici.'
            : 'Deviations > 0.8% (or progressive drift under fatigue) reveal unilateral hip abductor weakness, ankle stiffness deficit, or antalgic compensation.',
        optimalRange: '49.2% – 50.8% L (Δtc <= 4.5 ms)',
        monitorRange: '48.2%–49.2% o 50.8%–51.8% L (Δtc: 4.5–9.0 ms)',
        actionNeededRange: '< 48.2% o > 51.8% L (Δtc > 9.0 ms)',
        calibrationDrivers: isIt
            ? 'Posizionamento ($placementLabel), Bilanciamento Tempo Contatto Bilaterale'
            : 'Sensor Placement ($placementLabel), Bilateral Stance Time Balance',
      ),

      // 17. k_leg
      SplitColumnTooltipSpec(
        columnIndex: 16,
        shortHeaderLabel: 'k_leg',
        fullTitle: isIt ? 'Rigidezza Molla Arto (kN/m)' : 'Leg Spring Stiffness (kN/m)',
        whatItIs: isIt
            ? 'Rigidezza della molla dell\'arto inferiore k_leg = F_max / ΔL (Morin, 2005) in kN/m: resistenza meccanica della gamba alla compressione in appoggio.'
            : 'Morin (2005) Leg Spring Stiffness k_leg = F_max / ΔL in kN/m: mechanical resistance of your lower limb to compression during stance.',
        runningImpact: isIt
            ? 'Una rigidezza adeguata alla tua massa corporea ($massKg kg) massimizza il ritorno elastico gratuito del complesso soleo-Achilleo, riducendo il consumo di ossigeno.'
            : 'Higher stiffness scaled to your body mass ($massKg kg) enables rapid elastic energy storage and return in the Achilles/soleus complex, lowering oxygen cost.',
        optimalRange: '$klegOptMin – $klegOptMax kN/m ($normKlegMin–$normKlegMax kN/m/kg)',
        monitorRange: '$klegWarnMin – $klegOptMin kN/m ($normKlegWarnMin–$normKlegMin kN/m/kg)',
        actionNeededRange: '< $klegWarnMin kN/m (< $normKlegWarnMin kN/m/kg)',
        calibrationDrivers: isIt
            ? 'Massa Corporea m=$massKg kg, Lunghezza Gamba L0=$l0Cm cm, Tipo Corsa=$runTypeLabel'
            : 'Body Mass m=$massKg kg, Leg Length L0=$l0Cm cm, Run Type=$runTypeLabel',
      ),

      // 18. ORI
      SplitColumnTooltipSpec(
        columnIndex: 17,
        shortHeaderLabel: 'ORI',
        fullTitle: isIt ? 'Rischio Overstriding (ORI 0–100)' : 'Overstriding Risk Index (ORI 0–100)',
        whatItIs: isIt
            ? 'Indice di Rischio Overstriding (punteggio 0–100) che combina deficit di cadenza, ampiezza del passo rispetto alla gamba (L_step/L0) ed eccesso di duty factor.'
            : 'Overstriding Risk Index (0–100 composite score) combining cadence deficit, leg-normalized step reach (L_step/L0), and stance duty factor excess.',
        runningImpact: isIt
            ? 'Valori > 25 indicano che il piede atterra troppo avanti rispetto al bacino, generando un impulso frenante su tibia e ginocchio ad ogni appoggio.'
            : 'Scores > 25 warn that your foot is landing ahead of your hips, creating a braking shockwave through the tibia and knee on every step.',
        optimalRange: '< 25 / 100 (${isIt ? 'Passo Compatto' : 'Compact Stride'})',
        monitorRange: '25 – 50 / 100 (${isIt ? 'Avanzamento Moderato' : 'Moderate Anterior Reach'})',
        actionNeededRange: '> 50 / 100 (${isIt ? 'Rischio Frenata Elevato' : 'High Braking Overstriding Risk'})',
        calibrationDrivers: isIt
            ? 'Lunghezza Gamba L0=$l0Cm cm, Cadenza Rif ($cadRefStr spm), Duty Factor Max ($dfOptMax%)'
            : 'Leg Length L0=$l0Cm cm, Cadence Ref ($cadRefStr spm), Duty Factor Max ($dfOptMax%)',
      ),

      // 19. HIP/LEG (Informational — intensity-invariant, zero Health Score effect)
      SplitColumnTooltipSpec(
        columnIndex: 18,
        shortHeaderLabel: isIt ? 'ANCA/GAMBA' : 'HIP/LEG',
        fullTitle: isIt
            ? 'Corsa d\'Anca vs. Corsa di Gamba (%)'
            : 'Hip-Driven vs. Leg-Driven Propulsion (%)',
        whatItIs: isIt
            ? 'Stima della probabilità di propulsione Corsa d\'Anca vs. Corsa di Gamba ricavata dalla cinematica Running Dynamics del centro di massa (ORI, VR, k_leg, TCS, RE_GAP), compensata per velocità, antropometria e pendenza.'
            : 'Estimated Hip-Driven ("Corsa d\'Anca") vs. Leg-Driven ("Corsa di Gamba") propulsion pattern likelihood derived from CoM Running Dynamics kinematics (ORI, VR, k_leg, GCT, RE_GAP), compensated for speed, anthropometry, and grade.',
        runningImpact: isIt
            ? 'Una quota più alta d\'Anca riflette spinta posteriore compatta ed orizzontale; uno spostamento verso Gamba segnala frenata anteriore, rimbalzo verticale o cedimento in discesa/fatica.'
            : 'Higher Hip % reflects compact posterior-chain horizontal propulsion; shifts toward Leg % indicate anterior braking reach, vertical bounce, or knee-dominant yielding under fatigue or downhill load.',
        optimalRange: isIt
            ? '>= 58% Corsa d\'Anca (Teal informativo)'
            : '>= 58% Hip-Driven Bias (Informational Teal)',
        monitorRange: isIt
            ? '42% – 58% Bilanciata / Mista (Neutro)'
            : '42% – 58% Balanced / Hybrid (Neutral)',
        actionNeededRange: isIt
            ? '<= 42% Corsa di Gamba (Ambra informativo — proxy cinematico, non EMG)'
            : '<= 42% Leg-Driven Bias (Informational Amber — kinematic proxy, not EMG)',
        calibrationDrivers: isIt
            ? 'Informativo (non influisce sul Punteggio di Salute 0–100 o sul Coach) • Compensazione pendenza + protezione pendenza >8%'
            : 'Informational only (does not affect the 0–100 Health Score or Coach) • Grade-compensated + >8% steep-slope guard',
      ),
    ];

    if (!isMultiPerLap) {
      return rawSpecs;
    }

    return [
      for (final spec in rawSpecs)
        _decoratePerLapTooltip(
          spec: spec,
          types: uniqueSortedTypes,
          profile: profile,
          isStryd: isStryd,
          paceLT: paceLT,
          lthr: lthr,
          pLT: pLT,
          vLT: vLT,
          locale: locale,
        ),
    ];
  }

  /// Dedicated spec for the conditional Tier 4 `TYPE` / `TIPO` column rendered in Per-Lap mode.
  SplitColumnTooltipSpec buildRunTypeColumnTooltip({
    required AppLocale locale,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final sorted = distinctActiveRunTypes.toSet().toList()
      ..sort((a, b) => a.intensityOrder.compareTo(b.intensityOrder));
    final codes = sorted.isEmpty
        ? 'CL, CR, CV'
        : sorted.map((t) => t.shortLabel(locale)).join(', ');
    return SplitColumnTooltipSpec(
      columnIndex: 1,
      shortHeaderLabel: isIt ? 'TIPO' : 'TYPE',
      fullTitle: isIt
          ? 'Tipo Corsa per Lap (Auto / Manuale)'
          : 'Per-Lap Run Type (Auto / Manual)',
      whatItIs: isIt
          ? 'Codice dell\'intensità effettiva assegnata a ciascuna riga (lap o split 1 km) per calibrare tutte le soglie metaboliche e biomeccaniche.'
          : 'Effective workout-intensity code assigned to each row (lap or 1 km split) to calibrate its physiological and biomechanical target bands.',
      runningImpact: isIt
          ? 'Evita che il riscaldamento lento o i recuperi vengano penalizzati dalle soglie delle ripetute veloci, isolando la vera meccanica di lavoro.'
          : 'Prevents slow warm-ups or recovery jogs from being penalized by fast interval targets while isolating true work-bout mechanics.',
      optimalRange: isIt
          ? 'Badge Verde (Auto): rilevato automaticamente da GAP del lap e FC stazionaria ($codes)'
          : 'Green Pill (Auto): auto-detected from lap GAP & steady-state HR ($codes)',
      monitorRange: isIt
          ? 'Badge Ambra (Manuale): sovrascritto manualmente nell\'Editor Lap'
          : 'Amber Pill (Manual): manually overridden in the Lap Editor',
      actionNeededRange: isIt
          ? 'Clicca su una riga per aprire l\'Ispettore Lap con il Target Lap dedicato'
          : 'Tap any row to open the Lap Inspector calibrated to that Lap Target',
      calibrationDrivers: isIt
          ? 'Rilevamento GAP + %SAN FC per lap (modificabile nell\'Editor Lap)'
          : 'Per-lap GAP + %LTHR steady-state classifier (editable in Lap Editor)',
    );
  }

  SplitColumnTooltipSpec _decoratePerLapTooltip({
    required SplitColumnTooltipSpec spec,
    required List<SessionRunType> types,
    required RunnerProfile profile,
    required bool isStryd,
    required double paceLT,
    required int lthr,
    required double pLT,
    required double vLT,
    required AppLocale locale,
  }) {
    final isIt = locale == AppLocale.it;
    final headerHint = isIt
        ? 'Valutato per lap in base al Tipo Corsa di ciascun lap'
        : 'Evaluated per lap using each lap\'s Run Type';
    final codes = types.map((t) => t.shortLabel(locale)).join(', ');

    String? perLapOptimal;
    switch (spec.shortHeaderLabel) {
      case 'PACE':
      case 'GAP':
        perLapOptimal = types.map((t) {
          final c = t.coefficients;
          return '${t.shortLabel(locale)} ${_formatPace(paceLT / c.ifMax)}–${_formatPace(paceLT / c.ifMin)}';
        }).join(' • ');
        break;
      case 'HR':
        perLapOptimal = types.map((t) {
          final c = t.coefficients;
          final lo = (c.hrMinFactor * lthr).round();
          final hi = math.min(profile.maxHr, (c.hrMaxFactor * lthr).round());
          return '${t.shortLabel(locale)} $lo–$hi bpm';
        }).join(' • ');
        break;
      case 'POWER':
        perLapOptimal = types.map((t) {
          final c = t.coefficients;
          final lo = (c.powerMinFactor * pLT).round();
          final hi = (c.powerMaxFactor * pLT).round();
          return '${t.shortLabel(locale)} $lo–$hi W';
        }).join(' • ');
        break;
      case 'RE_GAP':
        perLapOptimal = types.map((t) {
          final b = _evaluator.getReBand(t, isStrydPower: isStryd);
          return '${t.shortLabel(locale)} >=${(b.optimalMin ?? 0.73).toStringAsFixed(2)}';
        }).join(' • ');
        break;
      case 'CADENCE':
        perLapOptimal = types.map((t) {
          final c = t.coefficients;
          final sp = vLT * ((c.ifMin + c.ifMax) * 0.5);
          final b = _evaluator.getCadenceBand(sp, profile, t);
          return '${t.shortLabel(locale)} ${(b.optimalMin ?? 170).round()}–${(b.optimalMax ?? 190).round()}';
        }).join(' • ');
        break;
      case 'STEP L':
        perLapOptimal = types.map((t) {
          final c = t.coefficients;
          final sp = vLT * ((c.ifMin + c.ifMax) * 0.5);
          final b = _evaluator.getStepLengthBand(sp, profile, t);
          return '${t.shortLabel(locale)} ${(b.optimalMin ?? 0.95).toStringAsFixed(2)}–${(b.optimalMax ?? 1.15).toStringAsFixed(2)}m';
        }).join(' • ');
        break;
      case 'GCT':
        perLapOptimal = types.map((t) {
          final c = t.coefficients;
          final sp = vLT * ((c.ifMin + c.ifMax) * 0.5);
          final b = _evaluator.getGctBand(sp, profile, t);
          return '${t.shortLabel(locale)} <=${(b.optimalMax ?? 255).round()}ms';
        }).join(' • ');
        break;
      case 'FLIGHT':
        perLapOptimal = types
            .map((t) =>
                '${t.shortLabel(locale)} >=${t.coefficients.flightOptMinMs.round()}ms')
            .join(' • ');
        break;
      case 'DUTY F':
        perLapOptimal = types
            .map((t) =>
                '${t.shortLabel(locale)} <=${t.coefficients.dfOptMax.toStringAsFixed(1)}%')
            .join(' • ');
        break;
      case 'V.OSC':
        perLapOptimal = types.map((t) {
          final b = _evaluator.getVerticalOscillationBand(profile, t);
          return '${t.shortLabel(locale)} <=${(b.optimalMax ?? 8.7).toStringAsFixed(1)}cm';
        }).join(' • ');
        break;
      case 'V.RATIO':
        perLapOptimal = types
            .map((t) =>
                '${t.shortLabel(locale)} <=${t.coefficients.vrOptMax.toStringAsFixed(1)}%')
            .join(' • ');
        break;
      case 'k_leg':
        perLapOptimal = types.map((t) {
          final c = t.coefficients;
          final lo = (profile.weightKg * c.normKLegOptMin).toStringAsFixed(1);
          final hi = (profile.weightKg * c.normKLegOptMax).toStringAsFixed(1);
          return '${t.shortLabel(locale)} $lo–$hi';
        }).join(' • ');
        break;
      default:
        // Intensity-invariant columns (SPLIT, DIST, GRADE, L / R BAL, ORI)
        return spec;
    }

    return SplitColumnTooltipSpec(
      columnIndex: spec.columnIndex,
      shortHeaderLabel: spec.shortHeaderLabel,
      fullTitle: spec.fullTitle,
      whatItIs: spec.whatItIs,
      runningImpact: spec.runningImpact,
      optimalRange: '$headerHint: $perLapOptimal',
      monitorRange: isIt
          ? 'Fascia monitor calcolata in base al Tipo Corsa effettivo della riga ($codes)'
          : 'Monitor band computed per row using that lap\'s effective Run Type ($codes)',
      actionNeededRange: isIt
          ? 'Fuori soglia per il Tipo Corsa specifico del lap (colonna TIPO)'
          : 'Outside threshold for that lap\'s specific Run Type (TYPE column)',
      calibrationDrivers: isIt
          ? 'Modalità Per-Lap ($codes) — Ogni lap usa la propria zona di intensità'
          : 'Per-Lap Mode ($codes) — Each lap evaluated against its own intensity zone',
    );
  }

  static String _placementLabel(DetectedHardwareProfile hardware, bool isIt) {
    final tier = hardware.inferredPlacementTier;
    if (tier == null) {
      return isIt ? 'Senza Running Dynamics' : 'No Running Dynamics';
    }
    if (hardware.placementConfidence ==
        DetectedPlacementConfidence.assumedUnknownFallback) {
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

  static String _formatPace(double secPerKm) {
    if (secPerKm <= 0.0 || secPerKm.isNaN || secPerKm.isInfinite) return '-';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
