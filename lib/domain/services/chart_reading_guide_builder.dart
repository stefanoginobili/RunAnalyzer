import 'dart:math' as math;

import '../models/app_locale.dart';
import '../models/runner_profile.dart';
import '../models/session_run_type.dart';
import 'threshold_evaluator.dart';

/// A single symbol/abbreviation glossary entry displayed inside a chart's
/// "How to Read" educational guide.
class ChartSymbolLegendItem {
  final String symbol;
  final String meaning;

  const ChartSymbolLegendItem({
    required this.symbol,
    required this.meaning,
  });
}

/// Specification model for "How to Read This Chart" educational guides.
class ChartReadingGuideSpec {
  final String chartId;
  final String tierBadge;
  final String title;
  final String whatItShows;
  final String howToReadIt;
  final String targetAndInterpretation;
  final List<ChartSymbolLegendItem> symbolsLegend;

  const ChartReadingGuideSpec({
    required this.chartId,
    required this.tierBadge,
    required this.title,
    required this.whatItShows,
    required this.howToReadIt,
    required this.targetAndInterpretation,
    this.symbolsLegend = const [],
  });
}

/// Pure-Dart builder generating structured educational guides for all 11 panels and charts.
class ChartReadingGuideBuilder {
  final ThresholdEvaluator _evaluator;

  const ChartReadingGuideBuilder({ThresholdEvaluator evaluator = const ThresholdEvaluator()})
      : _evaluator = evaluator;

  ChartReadingGuideSpec buildGuide({
    required String chartId,
    required RunnerProfile profile,
    required SessionRunType runType,
    required AppLocale locale,
    bool isHillyCourse = false,
    RunTypeMode runTypeMode = RunTypeMode.singleSession,
    List<SessionRunType> distinctActiveRunTypes = const [],
  }) {
    final isIt = locale == AppLocale.it;
    final isPerLap = runTypeMode == RunTypeMode.perLap;
    final isPerLapMulti = isPerLap && distinctActiveRunTypes.length >= 2;
    final effectiveRt = (isPerLap && distinctActiveRunTypes.length == 1)
        ? distinctActiveRunTypes.first
        : runType;
    final coef = effectiveRt.coefficients;
    final massKg = profile.weightKg.toStringAsFixed(0);
    final l0Cm = (profile.effectiveLegLengthM * 100.0).toStringAsFixed(0);
    final runTypeLabel = effectiveRt.label(locale);
    final codes =
        distinctActiveRunTypes.map((t) => t.shortLabel(locale)).join(' • ');
    final perLapTag = codes.isNotEmpty
        ? (isIt ? 'Target Per-Lap ($codes)' : 'Per-Lap Target ($codes)')
        : (isIt ? 'Target Per-Lap' : 'Per-Lap Target');
    final calibrationLabel = isPerLapMulti ? perLapTag : runTypeLabel;
    final lthr = profile.lthr;

    final klegOptMin = (profile.weightKg * coef.normKLegOptMin).toStringAsFixed(2);
    final klegOptMax = (profile.weightKg * coef.normKLegOptMax).toStringAsFixed(2);
    final klegWarnMin = (profile.weightKg * coef.normKLegWarnMin).toStringAsFixed(2);

    final gctBand = _evaluator.getGctBand(3.1746, profile, effectiveRt);
    final gctOptMax = (gctBand.optimalMax ?? 255.0).toStringAsFixed(0);
    final gctWarnMax = (gctBand.monitorMax ?? 273.0).toStringAsFixed(0);

    final hrOptMin = (coef.hrMinFactor * lthr).round();
    final hrOptMax = math.min(profile.maxHr, (coef.hrMaxFactor * lthr).round());

    final dfOptMax = coef.dfOptMax.toStringAsFixed(1);
    final dfWarnMax = coef.dfWarnMax.toStringAsFixed(1);

    final flightOptMin = coef.flightOptMinMs.toStringAsFixed(0);
    final flightWarnMin = coef.flightWarnMinMs.toStringAsFixed(0);

    final decOptMax = (isHillyCourse ? 5.0 : runType.coefficients.decouplingOptMax).toStringAsFixed(1);
    final decWarnMax = (isHillyCourse ? 7.0 : runType.coefficients.decouplingWarnMax).toStringAsFixed(1);

    switch (chartId) {
      // 1. TIER 1 • PANEL 1A: Health Scores
      case 'tier1_health':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 1 • PANEL 1A',
          title: isIt ? 'Punteggi di Salute Biomeccanica e Fisiologica' : 'Biomechanical & Physiological Health Scores',
          whatItShows: isIt
              ? 'Sintetizza le 16 metriche biomeccaniche e fisiologiche di laboratorio in un Punteggio Globale di Salute (0–100) e 4 pilastri pesati: Elasticità Massa-Molla (28%), Economia di Passo e Propulsione (27%), Tenuta Cardiovascolare e Neuromuscolare (25%) e Simmetria Bilaterale (20%).'
              : 'Synthesizes 16 laboratory biomechanical and physiological metrics into an Overall Health Score (0–100) and 4 weighted domain pillars: Spring-Mass Elasticity (28%), Gait & Propulsion Economy (27%), Cardiovascular & Neuromuscular Durability (25%), and Bilateral Symmetry (20%).',
          howToReadIt: isIt
              ? 'L\'indicatore circolare a sinistra mostra l\'efficienza globale della sessione, mentre le 4 barre orizzontali indicano quale sistema biomeccanico rappresenta il tuo punto di forza o il tuo fattore limitante. Clicca sui pilastri o sulle card KPI per visualizzare le soglie a 3 zone.'
              : 'The circular gauge on the left displays your overall session efficiency, while the 4 horizontal progress bars show which specific biomechanical system is your strongest asset or your primary limiter. Click or tap any pillar or KPI card to inspect its exact 3-zone thresholds.',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale: 80–100 (alto ritorno elastico, passo compatto non frenante, appoggio simmetrico, bassa deriva) | 🟡 Monitorare: 65–79 (lieve inefficienza meccanica o deriva finale) | 🔴 Intervento Richiesto: < 65 (importante dispersione energetica, sovraccarico frenante o asimmetria). Calibrato su ${profile.name} ($massKg kg, L0=$l0Cm cm) e $calibrationLabel.'
              : '🟢 Optimal: 80–100 (high elastic return, compact non-braking stride, symmetric contact, low drift) | 🟡 Monitor: 65–79 (mild mechanical inefficiency or late-run drift) | 🔴 Action Needed: < 65 (significant energy leak, braking overload, or asymmetry requiring corrective drills). Calibrated for ${profile.name} ($massKg kg, L0=$l0Cm cm) and $calibrationLabel.',
          symbolsLegend: [
            ChartSymbolLegendItem(
              symbol: 'L0',
              meaning: isIt
                  ? 'Lunghezza effettiva dell\'arto (~0,53 × statura, cm)'
                  : 'Effective leg length (~0.53 × stature, cm)',
            ),
            ChartSymbolLegendItem(
              symbol: 'k_leg',
              meaning: isIt
                  ? 'Rigidezza elastica dell\'arto (modello massa-molla, kN/m)'
                  : 'Leg spring stiffness (spring-mass elasticity, kN/m)',
            ),
            ChartSymbolLegendItem(
              symbol: 'Pa:Hr',
              meaning: isIt
                  ? 'Disaccoppiamento aerobico Passo/FC tra prima e seconda metà (%)'
                  : 'Pace-to-HR aerobic decoupling between 1st and 2nd half (%)',
            ),
            ChartSymbolLegendItem(
              symbol: 'RD',
              meaning: isIt
                  ? 'Sensore Running Dynamics (fascia toracica o pod per TCS/VO/S-D)'
                  : 'Running Dynamics sensor (strap or pod measuring GCT/VO/L-R)',
            ),
          ],
        );

      // 2. TIER 1 • PANEL 1B: Virtual Running Coach
      case 'tier1_coach':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 1 • PANEL 1B',
          title: isIt ? 'Virtual Running Coach — Diagnosi e Prescrizioni a 3 Livelli' : '3-Layer Virtual Running Coach',
          whatItShows: isIt
              ? 'Motore di coaching clinico automatizzato che valuta la sessione rispetto a 5 regole biomeccaniche (Overstriding, Rimbalzo Verticale, Cedevolezza della Molla, Asimmetria Bilaterale e Deriva Cardiaca) calibrate sui tuoi dati antropometrici e su $calibrationLabel.'
              : 'Automated clinical coaching engine that evaluates your session against 5 biomechanical rules (Overstriding, Vertical Bounce, Leg Spring Compliance, Bilateral Asymmetry, and Cardiac Drift) calibrated to your anthropometrics and $calibrationLabel.',
          howToReadIt: isIt
              ? 'I badge verdi in alto confermano i punti di forza biomeccanici in zona Ottimale. Se un parametro entra in zona Monitorare o Intervento, compare una scheda prescrittiva a 3 livelli: (1) Diagnosi Clinica, (2) Cue Mentali da applicare in corsa e (3) Esercizi Correttivi e di Forza.'
              : 'Green badges at the top confirm biomechanical strengths where your form is inside the Optimal zone. If any metric enters Monitor or Action Needed, a 3-layer prescription card appears below: (1) Plain-Language Diagnosis, (2) In-Run Mental Cues for your next workout, and (3) Corrective Drills & Strength Work.',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale: 0 schede correttive attivate (tutte le 5 regole nei range ottimali) | 🟡 Monitorare: Scheda ambra (applica i Cue Mentali nella prossima uscita) | 🔴 Intervento Richiesto: Scheda rossa prioritaria (inserisci gli esercizi correttivi e di forza 2–3 volte/settimana).'
              : '🟢 Optimal: 0 corrective cards triggered (all 5 biomechanical rules in optimal range) | 🟡 Monitor: Amber card (apply In-Run Mental Cues during your next run) | 🔴 Action Needed: Red priority card (integrate the prescribed plyometric/strength drills 2–3x/week).',
          symbolsLegend: [
            ChartSymbolLegendItem(
              symbol: 'ORI',
              meaning: isIt
                  ? 'Indice di Rischio Overstriding (0–100, rischio frenata)'
                  : 'Overstriding Risk Index (0–100 braking impact risk)',
            ),
            ChartSymbolLegendItem(
              symbol: 'VR',
              meaning: isIt
                  ? 'Rapporto Verticale (oscillazione verticale ÷ lunghezza passo, %)'
                  : 'Vertical Ratio (vertical bounce ÷ step length, %)',
            ),
            ChartSymbolLegendItem(
              symbol: 'k_leg',
              meaning: isIt
                  ? 'Rigidezza elastica dell\'arto in appoggio (kN/m)'
                  : 'Leg spring stiffness under stance load (kN/m)',
            ),
            ChartSymbolLegendItem(
              symbol: 'Pa:Hr',
              meaning: isIt
                  ? 'Disaccoppiamento aerobico Passo/Frequenza Cardiaca (%)'
                  : 'Pace-to-Heart-Rate aerobic decoupling (%)',
            ),
            ChartSymbolLegendItem(
              symbol: 'Δ|AI_GCT|',
              meaning: isIt
                  ? 'Deriva dell\'asimmetria bilaterale TCS tra inizio e fine corsa (%)'
                  : 'Shift in bilateral GCT asymmetry from early to late run (%)',
            ),
          ],
        );

      // 3. TIER 2 • CHART 1: Synchronized Explorer
      case 'chart1_explorer':
      case 'chart1_timeseries':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 2 • CHART 1',
          title: isIt
              ? 'Esploratore Serie Temporali Sincronizzate Multi-Traccia'
              : 'Multi-Stream Synchronized Time-Series Explorer',
          whatItShows: isIt
              ? 'Seleziona 1 o 2 tracce qualsiasi da sovrapporre al profilo altimetrico (toccando una 3ª traccia viene sostituita la meno recente). La Traccia 1 usa l\'asse Y sinistro colorato (linea continua) e la Traccia 2 l\'asse Y destro (linea tratteggiata); selezionando insieme Passo e GAP, i due segnali condividono automaticamente un unico asse invertito (min/km, più veloce in alto) per mostrare il reale costo della pendenza.'
              : 'Select any 1 or 2 tracks to overlay atop the shaded elevation profile (tapping a 3rd track replaces the oldest). Track 1 plots on the color-coded Left Y-axis (solid line) and Track 2 on the Right Y-axis (dashed line); when Pace and GAP are paired, they automatically merge onto one shared inverted scale (min/km, faster at top) so the vertical gap reflects true hill cost.',
          howToReadIt: isIt
              ? 'Coppie classiche: GAP + Freq. Cardiaca (deriva cardiaca), Cadenza + Falcata (meccanica della velocità), Freq. Cardiaca + Rigidezza (accoppiamento fatica). Confrontando unità diverse, osserva l\'andamento e la divergenza delle curve nel tempo, non il punto in cui si incrociano visivamente. Muovi il cursore o scorri sul grafico per leggere coordinata analizzata e distanza grezza originale${isPerLap ? ' insieme al codice Tipo Corsa del lap (es. Lap 2 • CV)' : ''}; escludendo dei lap, le curve si interrompono nettamente con divisori doppi (||).'
              : 'Classic pairings: GAP + Heart Rate (cardiac drift), Cadence + Step Length (speed mechanics), Heart Rate + Leg Stiffness (fatigue coupling). When comparing two unrelated units, focus on how trends rise, fall, or diverge over time—not on where the two lines visually cross. Move your cursor or scrub horizontally to inspect the analyzed coordinate and original raw distance${isPerLap ? ' plus each lap\'s Run Type tag (e.g., Lap 2 • CV)' : ''}; when warm-up or rest laps are excluded, traces break cleanly with double-line discontinuity dividers (||).',
          targetAndInterpretation: isPerLapMulti
              ? (isIt
                  ? '🟢 Pattern Ottimale ($perLapTag): Tracce di k_leg e TCS coerenti con la zona di ciascun lap senza deriva eccessiva nelle frazioni attive | 🔴 Pattern Critico: Calo progressivo di k_leg o salita di TCS/FC tra ripetute successive a pari intensità.'
                  : '🟢 Optimal Pattern ($perLapTag): k_leg and GCT traces track each lap\'s intensity zone cleanly across work and recovery phases | 🔴 Warning Pattern: Progressive k_leg drop or upward GCT/HR drift across matched-intensity repeats.')
              : (isIt
                  ? '🟢 Pattern Ottimale: Tracce di k_leg ($klegOptMin–$klegOptMax kN/m) e TCS (<=$gctOptMax ms) stabili e orizzontali anche nell\'ultimo terzo con FC entro $hrOptMin–$hrOptMax bpm | 🔴 Pattern Critico: Divergenza finale in cui FC e TCS salgono progressivamente mentre k_leg e Cadenza calano.'
                  : '🟢 Optimal Pattern: Steady k_leg ($klegOptMin–$klegOptMax kN/m) and GCT (<=$gctOptMax ms) traces that remain horizontal in the final third while HR stays within $hrOptMin–$hrOptMax bpm | 🔴 Warning Pattern: Late-run divergence where HR and GCT climb steadily upward while k_leg and Cadence sag downward.'),
          symbolsLegend: [
            ChartSymbolLegendItem(
              symbol: 'GAP',
              meaning: isIt
                  ? 'Passo Equivalente in Piano corretto per la pendenza (min/km, più veloce in alto)'
                  : 'Grade-Adjusted Pace (flat-equivalent effort pace, min/km, faster at top)',
            ),
            ChartSymbolLegendItem(
              symbol: isIt ? 'FC / HR' : 'HR',
              meaning: isIt
                  ? 'Frequenza Cardiaca istantanea o mediata (bpm)'
                  : 'Heart Rate (beats per minute, bpm)',
            ),
            ChartSymbolLegendItem(
              symbol: 'EF (GAP)',
              meaning: isIt
                  ? 'Efficiency Factor corretto per pendenza (m/min/bpm)'
                  : 'Grade-Adjusted Efficiency Factor (m/min/bpm)',
            ),
            ChartSymbolLegendItem(
              symbol: 'RE (GAP)',
              meaning: isIt
                  ? 'Efficacia di Corsa corretta per pendenza (velocità ÷ potenza/kg, kg/N)'
                  : 'Grade-Adjusted Running Effectiveness (graded speed ÷ W/kg, kg/N)',
            ),
            ChartSymbolLegendItem(
              symbol: isIt ? 'TCS / GCT' : 'GCT',
              meaning: isIt
                  ? 'Tempo di Contatto al Suolo per singolo passo (ms)'
                  : 'Ground Contact Time per step (ms)',
            ),
            ChartSymbolLegendItem(
              symbol: 'k_leg',
              meaning: isIt
                  ? 'Rigidezza Elastica dell\'Arto inferiore (kN/m)'
                  : 'Leg Spring Stiffness (kN/m)',
            ),
            ChartSymbolLegendItem(
              symbol: isIt ? 'S/D (L/R Bal)' : 'L/R Bal',
              meaning: isIt
                  ? 'Bilanciamento percentuale del contatto Sinistro / Destro (%)'
                  : 'Left / Right Ground Contact Time Balance (%)',
            ),
            ChartSymbolLegendItem(
              symbol: isIt ? 'Spinta Anca %' : 'Hip Drive %',
              meaning: isIt
                  ? 'Stima mobile 30 s della propulsione Corsa d\'Anca % (scala fissa 0–100%, linea 50%)'
                  : '30 s rolling estimated Hip-Driven propulsion likelihood (fixed 0–100% scale, 50% midline)',
            ),
            ChartSymbolLegendItem(
              symbol: '||',
              meaning: isIt
                  ? 'Divisore di discontinuità: indica uno o più lap esclusi dal filtro fasi'
                  : 'Discontinuity divider marking excluded laps (e.g., warm-up/rest)',
            ),
          ],
        );

      // 4. TIER 3 • CHART 2: Spring-Mass Quadrant
      case 'chart2_stiffness':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 3 • CHART 2',
          title: isIt ? 'Quadrante Meccanica Massa-Molla e Rigidezza (k_leg vs. TCS)' : 'Spring-Mass Mechanics & Stiffness Quadrant (k_leg vs. GCT)',
          whatItShows: isIt
              ? 'Spazio delle fasi biomeccanico 2D che mette in relazione il Tempo di Contatto al Suolo (asse X, invertito con contatti più rapidi a destra) e la Rigidezza dell\'Arto k_leg (asse Y, in kN/m), con i baricentri di Inizio Corsa (T1: 10–35%) e Fine Corsa (T3: 70–95%) uniti dal Vettore di Deriva da Fatica.'
              : '2D biomechanical phase space plotting Ground Contact Time (X-axis, inverted so shorter/faster contact is to the right) against Leg Spring Stiffness k_leg (Y-axis, in kN/m), with Early Run (T1: 10–35%) and Late Run (T3: 70–95%) centroids connected by a Fatigue Drift Vector.',
          howToReadIt: isIt
              ? 'Ogni punto è un campione attivo colorato per velocità. Il quadrante in alto a destra rappresenta una corsa elastica e reattiva (\'Molla Tendinea Reattiva\'); il quadrante in basso a sinistra indica un appoggio lungo e cedevole. Osserva direzione e lunghezza della freccia dal centroide verde T1 al centroide rosso T3.'
              : 'Each dot is an active running sample colored by speed. The upper-right quadrant represents high-stiffness, fast-recoil elastic running (\'Reactive Tendon Spring\'); the lower-left quadrant represents long-contact, compliant yielding (\'Compliant / Collapsing\'). Watch the direction and length of the arrow from the green T1 centroid to the red T3 centroid.',
          targetAndInterpretation: isPerLapMulti
              ? (isIt
                  ? '🟢 Ottimale ($perLapTag): Nuvola e centroidi nel quadrante alto-destra rispetto al target composito per lap ($massKg kg) con vettore T1->T3 corto (calo Δk_leg < 4%) | 🟡 Monitorare: Moderato ammorbidimento della molla o TCS esteso tra le frazioni | 🔴 Intervento: Freccia orientata in basso a sinistra (calo Δk_leg > 6% nelle frazioni attive).'
                  : '🟢 Optimal ($perLapTag): Cloud and centroids inside the upper-right quadrant under composite per-lap calibration ($massKg kg) with a short T1->T3 vector (Δk_leg drop < 4%) | 🟡 Monitor: Moderate spring softening or longer GCT across bouts | 🔴 Action Needed: Arrow pointing sharply down-left into the lower-left quadrant (Δk_leg drop > 6% across work bouts).')
              : (isIt
                  ? '🟢 Ottimale: Nuvola e centroidi nel quadrante alto-destra (TCS <= $gctOptMax ms, k_leg >= $klegOptMin kN/m per $massKg kg) con vettore T1->T3 corto (calo Δk_leg < 4%) | 🟡 Monitorare: k_leg $klegWarnMin–$klegOptMin kN/m o TCS $gctOptMax–$gctWarnMax ms | 🔴 Intervento: Freccia orientata in basso a sinistra (calo Δk_leg > 6%, TCS > $gctWarnMax ms).'
                  : '🟢 Optimal: Cloud and centroids inside the upper-right quadrant (GCT <= $gctOptMax ms, k_leg >= $klegOptMin kN/m for $massKg kg) with a short T1->T3 vector (Δk_leg drop < 4%) | 🟡 Monitor: k_leg $klegWarnMin–$klegOptMin kN/m or GCT $gctOptMax–$gctWarnMax ms | 🔴 Action Needed: Arrow pointing sharply down-left into the lower-left quadrant (Δk_leg drop > 6%, GCT > $gctWarnMax ms).'),
          symbolsLegend: [
            ChartSymbolLegendItem(
              symbol: 'k_leg',
              meaning: isIt
                  ? 'Rigidezza Elastica dell\'Arto (modello massa-molla Morin 2005, kN/m)'
                  : 'Leg Spring Stiffness (Morin 2005 spring-mass model, kN/m)',
            ),
            ChartSymbolLegendItem(
              symbol: isIt ? 'TCS' : 'GCT',
              meaning: isIt
                  ? 'Tempo di Contatto al Suolo (ms; minore = appoggio più reattivo)'
                  : 'Ground Contact Time (ms; shorter = faster reactive contact)',
            ),
            ChartSymbolLegendItem(
              symbol: 'VR',
              meaning: isIt
                  ? 'Rapporto Verticale (oscillazione verticale ÷ lunghezza passo, %)'
                  : 'Vertical Ratio (vertical oscillation ÷ step length, %)',
            ),
            ChartSymbolLegendItem(
              symbol: 'T1 / T3',
              meaning: isIt
                  ? 'Centroidi Inizio Corsa (Fresco) vs Fine Corsa (Affaticato) a pari passo'
                  : 'Early-Run (Fresh) vs. Late-Run (Fatigued) iso-pace centroids',
            ),
            ChartSymbolLegendItem(
              symbol: 'Δk_leg',
              meaning: isIt
                  ? 'Variazione % della rigidezza dell\'arto da T1 a T3'
                  : 'Percentage change in leg stiffness from T1 to T3',
            ),
          ],
        );

      // 5. TIER 3 • CHART 3: Gait Phase & Duty Factor Ribbon
      case 'chart3_gait_duty':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 3 • CHART 3',
          title: isIt ? 'Fasi del Passo, Duty Factor e Trend Overstriding (ORI)' : 'Gait Phase, Duty Factor Ribbon & Overstriding Trend',
          whatItShows: isIt
              ? 'Scomposizione per lap incluso della durata totale del passo (T_step in ms, asse Y sinistro) tra Fase di Appoggio (t_c, barra blu inferiore) e Fase di Volo (t_f, barra ciano superiore), con la curva dell\'Indice di Rischio Overstriding (ORI 0–100, linea rossa, asse Y destro)${isPerLap ? ' calibrata per ogni singolo lap' : ''}.'
              : 'Included-lap stacked decomposition of the total step period (T_step in ms, left Y-axis) into Ground Contact Phase (t_c, blue bottom bar) and Aerial Flight Phase (t_f, cyan top bar), overlaid with the Overstriding Risk Index curve (ORI 0–100, red line, right Y-axis)${isPerLap ? ' calibrated per lap' : ''}.',
          howToReadIt: isIt
              ? 'L\'altezza totale della barra è T_step = 60000 / SPM e il rapporto blu/totale è lo Step Duty Factor (DF_step%). I divisori verticali doppi (║) e i salti tratteggiati rossi della curva ORI segnalano i lap esclusi (es. recuperi o riscaldamento) senza interrompere la numerazione originale L*.'
              : 'Total bar height is T_step = 60000 / SPM and the blue-to-total ratio is your Step Duty Factor (DF_step%). Paired double-line dividers (║) and dashed red ORI jumps mark excluded laps (e.g., interleaved Rest or Warm-Up) while preserving full-run L* lap numbers.',
          targetAndInterpretation: isPerLapMulti
              ? (isIt
                  ? '🟢 Ottimale ($perLapTag): Duty Factor e Tempo di Volo coerenti con la zona d\'intensità di ciascun lap e linea ORI < 25 senza falsi picchi su riscaldamento/recuperi | 🟡 Monitorare: ORI 25–50 o DF% al limite della zona del lap | 🔴 Intervento: ORI > 50 (forte impatto frenante).'
                  : '🟢 Optimal ($perLapTag): Duty Factor and Flight Time match each lap\'s intensity zone with amber ORI line < 25 and zero phantom spikes on warm-up/recovery | 🟡 Monitor: ORI 25–50 or borderline per-lap DF% | 🔴 Action Needed: ORI > 50 (high braking impact).')
              : (isIt
                  ? '🟢 Ottimale ($runTypeLabel): Duty Factor <= $dfOptMax%, Tempo di Volo >= $flightOptMin ms e linea ORI < 25 | 🟡 Monitorare: Duty Factor $dfOptMax%–$dfWarnMax%, Volo $flightWarnMin–$flightOptMin ms o ORI 25–50 | 🔴 Intervento: Duty Factor > $dfWarnMax% o ORI > 50 (forte impatto frenante).'
                  : '🟢 Optimal ($runTypeLabel): Duty Factor <= $dfOptMax%, Flight Time >= $flightOptMin ms, and amber ORI line < 25 | 🟡 Monitor: Duty Factor $dfOptMax%–$dfWarnMax%, Flight Time $flightWarnMin–$flightOptMin ms, or ORI 25–50 | 🔴 Action Needed: Duty Factor > $dfWarnMax% (shuffling) or ORI > 50 (high braking impact).'),
          symbolsLegend: [
            ChartSymbolLegendItem(
              symbol: 't_c',
              meaning: isIt
                  ? 'Tempo di Contatto al Suolo / Fase di Appoggio (ms)'
                  : 'Ground Contact Time / Stance Phase duration (ms)',
            ),
            ChartSymbolLegendItem(
              symbol: 't_f',
              meaning: isIt
                  ? 'Tempo di Volo aereo tra stacco e appoggio successivo (ms)'
                  : 'Aerial Flight Time between push-off and next landing (ms)',
            ),
            ChartSymbolLegendItem(
              symbol: 'T_step',
              meaning: isIt
                  ? 'Durata totale del passo (t_c + t_f = 60000 / SPM, ms)'
                  : 'Total step period (t_c + t_f = 60000 / SPM, ms)',
            ),
            ChartSymbolLegendItem(
              symbol: 'DF%',
              meaning: isIt
                  ? 'Step Duty Factor: quota del passo trascorsa a terra (t_c / T_step)'
                  : 'Step Duty Factor: percentage of each step spent on the ground',
            ),
            ChartSymbolLegendItem(
              symbol: 'ORI',
              meaning: isIt
                  ? 'Overstriding Risk Index (0–100): indice di rischio frenata anteriore'
                  : 'Overstriding Risk Index (0–100): braking & over-reaching score',
            ),
            ChartSymbolLegendItem(
              symbol: '║',
              meaning: isIt
                  ? 'Divisore di discontinuità tra lap non contigui (lap esclusi)'
                  : 'Discontinuity divider between non-contiguous laps (skipped laps)',
            ),
          ],
        );

      // 6. TIER 3 • CHART 4: Bilateral Symmetry
      case 'chart4_asymmetry':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 3 • CHART 4',
          title: isIt ? 'Simmetria Bilaterale TCS (S/D) e Deriva Longitudinale' : 'Left / Right GCT Balance Gauge & Longitudinal Drift',
          whatItShows: isIt
              ? 'In alto: Indicatore di simmetria bilaterale media centrato su 50,0% Sin / 50,0% Des con differenza assoluta in millisecondi (Δt_c,LR). In basso: Grafico a barre divergenti per ogni lap incluso con divisori doppi (║) in corrispondenza dei lap esclusi.'
              : 'Top: Run-wide bilateral symmetry gauge centered at 50.0% Left / 50.0% Right with millisecond contact time delta (Δt_c,LR). Bottom: Diverging bar chart across included laps showing Left (>50%, upward) vs. Right (<50%, downward) bias with double-line dividers (║) where laps were skipped.',
          howToReadIt: isIt
              ? 'Confronta i primi lap inclusi con l\'ultimo terzo: uno scostamento piccolo e costante dipende spesso dalla pendenza stradale o dal posizionamento del pod, mentre barre che crescono nel finale (o lungo ripetute successive separate da ║) indicano affaticamento neuromuscolare unilaterale.'
              : 'Compare early included laps against late laps: a small, constant offset often reflects road camber or pod placement, whereas bars that grow progressively taller late in the run (or across later bouts separated by ║) reveal genuine unilateral neuromuscular fatigue.',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale: 49,2% – 50,8% Sin (Δtc <= 4,5 ms) e Deriva Fatica Δ|AI_GCT| <= +0,40% | 🟡 Monitorare: 48,2%–49,2% o 50,8%–51,8% Sin (Δtc 4,5–9,0 ms) o Deriva +0,40% a +0,90% | 🔴 Intervento: < 48,2% o > 51,8% Sin (Δtc > 9,0 ms) o Deriva > +0,90%.'
              : '🟢 Optimal: 49.2% – 50.8% L (Δtc <= 4.5 ms) and Fatigue Shift Δ|AI_GCT| <= +0.40% | 🟡 Monitor: 48.2%–49.2% or 50.8%–51.8% L (Δtc 4.5–9.0 ms) or Fatigue Shift +0.40% to +0.90% | 🔴 Action Needed: < 48.2% or > 51.8% L (Δtc > 9.0 ms) or Fatigue Shift > +0.90%.',
          symbolsLegend: [
            ChartSymbolLegendItem(
              symbol: isIt ? 'L / R (S / D)' : 'L / R',
              meaning: isIt
                  ? 'Quota percentuale di contatto piede Sinistro vs Destro (50,0% = simmetrico)'
                  : 'Left vs. Right foot percentage of contact time (50.0% = symmetric)',
            ),
            ChartSymbolLegendItem(
              symbol: 'Δtc',
              meaning: isIt
                  ? 'Differenza assoluta di tempo di contatto tra Sinistra e Destra (ms)'
                  : 'Absolute Left-Right ground contact time difference (ms)',
            ),
            ChartSymbolLegendItem(
              symbol: 'Δ|AI_GCT|',
              meaning: isIt
                  ? 'Deriva dell\'indice di asimmetria tra inizio T1 e fine T3 (%)'
                  : 'Shift in absolute GCT asymmetry index from T1 to T3 (%)',
            ),
            ChartSymbolLegendItem(
              symbol: '║',
              meaning: isIt
                  ? 'Divisore di discontinuità dove sono stati esclusi dei lap'
                  : 'Discontinuity divider marking excluded laps',
            ),
          ],
        );

      // 7. TIER 3 • CHART 5: Aerobic Decoupling
      case 'chart5_decoupling':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 3 • CHART 5',
          title: isIt ? 'Disaccoppiamento Aerobico e Regressione Efficiency Factor (EF)' : 'Aerobic Decoupling & Efficiency Factor (EF) Split Regression',
          whatItShows: isIt
              ? 'Serie temporale concatenata post-riscaldamento (dopo soglia adattiva G_eff = 0–10 min; azzerata automaticamente se i lap Warm-Up iniziali >= 3 min sono esclusi) dell\'Efficiency Factor (EF_GAP), con confronto tra Prima Metà (H1) e Seconda Metà (H2) e isolamento automatico Pa:Hr Frazioni Attive.'
              : 'Post-warmup (adaptive gate G_eff = 0–10 min; automatically zeroed when leading Warm-Up laps >= 3 min are excluded) concatenated time-series of Efficiency Factor (EF_GAP), comparing Half 1 (H1) vs. Half 2 (H2) with automatic Work-Bout Pa:Hr isolation and ║ bout dividers.',
          howToReadIt: isIt
              ? 'Un EF_GAP più alto significa più metri percorsi per battito. Negli allenamenti intervallati la traccia si interrompe nettamente ai divisori ║ tra le frazioni attive (L2, L4, L6, L8) escludendo i recuperi lenti: se H2 resta vicina a H1 la tenuta aerobica è ottima.'
              : 'Higher EF_GAP means more ground covered per heartbeat. In interval sessions the trace breaks cleanly at ║ bout dividers (L2, L4, L6, L8), isolating pure work bouts from slow recovery jogs: if H2 stays close to H1, cardiovascular durability is strong.',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale (${runType.label(locale)}): Disaccoppiamento Pa:Hr <= $decOptMax% (ottima tenuta aerobica e idratazione) | 🟡 Monitorare: $decOptMax% – $decWarnMax% (moderata deriva cardiovascolare finale) | 🔴 Intervento: > $decWarnMax% (marcata deplezione di glicogeno o disidratazione; consolida il volume aerobico sotto SAN $lthr bpm).'
              : '🟢 Optimal (${runType.label(locale)}): Pa:Hr Decoupling <= $decOptMax% (strong mitochondrial durability and hydration) | 🟡 Monitor: $decOptMax% – $decWarnMax% (moderate late-run cardiovascular drift) | 🔴 Action Needed: > $decWarnMax% (significant glycogen depletion or dehydration; build Zone 2 volume below LTHR $lthr bpm).',
          symbolsLegend: [
            ChartSymbolLegendItem(
              symbol: 'EF_GAP',
              meaning: isIt
                  ? 'Efficiency Factor corretto per pendenza: metri percorsi per battito (m/beat)'
                  : 'Grade-Adjusted Efficiency Factor: graded meters covered per heartbeat',
            ),
            ChartSymbolLegendItem(
              symbol: 'Pa:Hr',
              meaning: isIt
                  ? 'Disaccoppiamento Aerobico: calo % di EF_GAP tra prima metà H1 e seconda H2'
                  : 'Aerobic Decoupling: % drop in EF_GAP from Half 1 (H1) to Half 2 (H2)',
            ),
            ChartSymbolLegendItem(
              symbol: 'H1 / H2',
              meaning: isIt
                  ? 'Media EF_GAP della Prima Metà vs Seconda Metà della finestra stabile'
                  : 'First Half vs. Second Half mean EF_GAP of the steady window',
            ),
            ChartSymbolLegendItem(
              symbol: 'GAP',
              meaning: isIt
                  ? 'Passo Equivalente in Piano corretto per la pendenza (min/km)'
                  : 'Grade-Adjusted Pace (flat-equivalent pace, min/km)',
            ),
            ChartSymbolLegendItem(
              symbol: 'G_eff',
              meaning: isIt
                  ? 'Soglia di riscaldamento esclusa prima di misurare la deriva (0–10 min)'
                  : 'Effective warm-up gate skipped before measuring drift (0–10 min)',
            ),
            ChartSymbolLegendItem(
              symbol: isIt ? 'SAN' : 'LTHR',
              meaning: isIt
                  ? 'Soglia Anaerobica Cardiaca dell\'atleta (bpm)'
                  : 'Lactate Threshold Heart Rate (bpm)',
            ),
          ],
        );

      // 8. TIER 3 • CHART 6: Pace Buckets
      case 'chart6_pace_buckets':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 3 • CHART 6',
          title: isIt ? 'Profilo Biomeccanico Stratificato per Velocità (Fasce di Passo)' : 'Speed-Stratified Biomechanical Profile (Pace Buckets)',
          whatItShows: isIt
              ? 'Raggruppa i campioni attivi di corsa in fasce di passo da 15 sec/km (dalla più lenta a sinistra alla più veloce a destra) e confronta la Cadenza media osservata (linea continua blu, asse Y sinistro) e la Rigidezza k_leg (linea ambra, asse Y destro) con la curva teorica di cadenza ottimale SPM_ref(v, L0) (linea tratteggiata verde).'
              : 'Groups all active running samples into 15 sec/km pace buckets (from slowest on the left to fastest on the right) and compares your observed mean Cadence (solid blue line, left Y-axis) and Leg Stiffness k_leg (amber line, right Y-axis) against your theoretical anthropometric optimal cadence curve SPM_ref(v, L0) (dashed green line).',
          howToReadIt: isIt
              ? 'Verifica se la linea blu della Cadenza segue parallelamente o supera la curva verde tratteggiata all\'aumentare della velocità. Se alle alte velocità la linea blu si appiattisce e k_leg scende, stai cercando velocità allungando eccessivamente la falcata anziché aumentare frequenza e reattività.'
              : 'Check whether your solid blue Cadence line tracks parallel to or above the dashed green reference curve as you speed up. If the blue line flattens out at faster paces while k_leg drops, you are generating speed by over-reaching with your stride rather than spinning a faster, stiffer turnover.',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale: Cadenza osservata entro -5 / +12 pam rispetto alla curva verde (SPM_ref = (152 + 6.5v)sqrt(0.85/L0) + ΔSPM_RT) e k_leg >= $klegOptMin kN/m nelle fasce aerobiche | 🟡 Monitorare: Cadenza 5–11 pam sotto il riferimento | 🔴 Intervento: Cadenza > 11 pam sotto la curva teorica.'
              : '🟢 Optimal: Observed Cadence stays within -5 to +12 spm of the dashed green curve (SPM_ref = (152 + 6.5v)sqrt(0.85/L0) + ΔSPM_RT) and k_leg stays >= $klegOptMin kN/m across endurance pace buckets | 🟡 Monitor: Cadence 5–11 spm below reference | 🔴 Action Needed: Cadence > 11 spm below reference curve.',
          symbolsLegend: [
            ChartSymbolLegendItem(
              symbol: 'SPM',
              meaning: isIt
                  ? 'Passi al Minuto (cadenza effettiva di corsa)'
                  : 'Steps Per Minute (observed running cadence)',
            ),
            ChartSymbolLegendItem(
              symbol: 'SPM_ref(v)',
              meaning: isIt
                  ? 'Cadenza teorica ottimale in funzione di velocità v e lunghezza arto L0'
                  : 'Theoretical optimal cadence curve based on speed v and leg length L0',
            ),
            ChartSymbolLegendItem(
              symbol: 'ΔSPM',
              meaning: isIt
                  ? 'Scostamento tra la cadenza osservata e SPM_ref nella fascia (spm)'
                  : 'Difference between observed cadence and SPM_ref in the bucket (spm)',
            ),
            ChartSymbolLegendItem(
              symbol: isIt ? 'TCS' : 'GCT',
              meaning: isIt
                  ? 'Tempo di Contatto al Suolo medio nella fascia di passo (ms)'
                  : 'Mean Ground Contact Time within the pace bucket (ms)',
            ),
            ChartSymbolLegendItem(
              symbol: 'L',
              meaning: isIt
                  ? 'Lunghezza passo derivata (60 · v / SPM, m)'
                  : 'Derived step length (60 · v / SPM, m)',
            ),
            ChartSymbolLegendItem(
              symbol: 'k_leg',
              meaning: isIt
                  ? 'Rigidezza Elastica dell\'Arto media nella fascia (kN/m)'
                  : 'Mean Leg Spring Stiffness in the pace bucket (kN/m)',
            ),
          ],
        );

      // 9. TIER 3 • CHART 7A: Fatigue Radar
      case 'chart7a_radar':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 3 • CHART 7A',
          title: isIt ? 'Radar Deriva Biomeccanica da Fatica (Inizio T1 vs. Fine T3)' : 'Biomechanical Fatigue Drift Radar (Early T1 vs. Late T3)',
          whatItShows: isIt
              ? 'Radar esagonale a 6 assi che confronta a parità di passo e in quasi-pianura i blocchi inclusi Iniziali (T1: 0–33% se pre-esclusi >=3 min, altrimenti 10–35%) vs Finali (T3: 67–100% se post-esclusi >=300 m, altrimenti 70–95%) lungo la distanza concatenata analizzata (minimo 300 m / 90 s; isolamento automatico BFDI frazioni attive se presenti fasi non attive).'
              : '6-axis spider radar comparing iso-pace, quasi-flat mechanics along concatenated analyzed distance between Early (T1: 0–33% if >=3 min pre-excluded, else 10–35%) and Late (T3: 67–100% if >=300 m post-excluded, else 70–95%) windows across Stiffness, Flight, GCT, Vertical Economy, Symmetry, and EF_GAP (min 300 m / 90 s; automatic Work-Bout BFDI isolation when non-active phases are included).',
          howToReadIt: isIt
              ? 'Ogni asse è normalizzato da 0 (centro = critico) a 100 (anello esterno = ottimale). Se il poligono rosso T3 si sovrappone o espande quello verde T1, la tua biomeccanica ha retto perfettamente alla fatica. Gli assi su cui il poligono rosso collassa verso il centro indicano il sistema meccanico che ha ceduto nel finale.'
              : 'Every axis is normalized from 0 (center = poor) to 100 (outer ring = optimal). When the red T3 polygon overlaps or expands outside the green T1 polygon, your neuromuscular form held rock-solid under fatigue. Any axis where the red polygon shrinks inward toward the center pinpoints the specific mechanical system that broke down late in the run.',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale (${runType.label(locale)}${isPerLapMulti ? ' • $perLapTag' : ''}): Indice BFDI < ${runType.coefficients.bfdiOptMax.toStringAsFixed(0)} / 100 (poligono rosso T3 >= 95% dell\'area verde T1) | 🟡 Monitorare: BFDI ${runType.coefficients.bfdiOptMax.toStringAsFixed(0)} – ${runType.coefficients.bfdiWarnMax.toStringAsFixed(0)} / 100 (moderata contrazione interna su 1–2 assi) | 🔴 Intervento: BFDI > ${runType.coefficients.bfdiWarnMax.toStringAsFixed(0)} / 100 (marcato collasso finale del poligono).'
              : '🟢 Optimal (${runType.label(locale)}${isPerLapMulti ? ' • $perLapTag' : ''}): Composite BFDI < ${runType.coefficients.bfdiOptMax.toStringAsFixed(0)} / 100 (T3 red polygon >= 95% of T1 green area) | 🟡 Monitor: BFDI ${runType.coefficients.bfdiOptMax.toStringAsFixed(0)} – ${runType.coefficients.bfdiWarnMax.toStringAsFixed(0)} / 100 (moderate inward shrinkage on 1–2 axes) | 🔴 Action Needed: BFDI > ${runType.coefficients.bfdiWarnMax.toStringAsFixed(0)} / 100 (pronounced late-run polygon collapse).',
          symbolsLegend: [
            ChartSymbolLegendItem(
              symbol: 'BFDI',
              meaning: isIt
                  ? 'Biomechanical Fatigue Drift Index (0–100): indice globale di deriva da fatica (più basso = meglio)'
                  : 'Biomechanical Fatigue Drift Index (0–100): composite fatigue breakdown score (lower = better)',
            ),
            ChartSymbolLegendItem(
              symbol: 'T1 / T3',
              meaning: isIt
                  ? 'Finestre iso-passo Inizio Corsa (T1, fresco) vs Fine Corsa (T3, affaticato)'
                  : 'Early-Run (T1, fresh) vs. Late-Run (T3, fatigued) iso-pace windows',
            ),
            ChartSymbolLegendItem(
              symbol: 'Δk_leg',
              meaning: isIt
                  ? 'Variazione % Rigidezza Arto T1->T3 (negativo = perdita elasticità)'
                  : 'Leg Stiffness % change T1->T3 (negative = spring softening)',
            ),
            ChartSymbolLegendItem(
              symbol: 'Δt_c',
              meaning: isIt
                  ? 'Variazione % Tempo di Contatto T1->T3 (positivo = appoggio più lento)'
                  : 'Ground Contact Time % change T1->T3 (positive = slower contact)',
            ),
            ChartSymbolLegendItem(
              symbol: 'ΔVR',
              meaning: isIt
                  ? 'Variazione % Rapporto Verticale T1->T3 (positivo = più rimbalzo verticale)'
                  : 'Vertical Ratio % change T1->T3 (positive = more wasted bounce)',
            ),
            ChartSymbolLegendItem(
              symbol: 'Δ|AI_GCT|',
              meaning: isIt
                  ? 'Deriva dell\'asimmetria bilaterale TCS tra T1 e T3 (%)'
                  : 'Shift in bilateral GCT asymmetry magnitude from T1 to T3 (%)',
            ),
          ],
        );

      // 10. TIER 3 • CHART 8: Hip-Driven vs. Leg-Driven Propulsion
      case 'chart8_propulsion':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 3 • CHART 8',
          title: isIt
              ? 'Corsa d\'Anca vs. Corsa di Gamba'
              : 'Hip-Driven vs. Leg-Driven Propulsion',
          whatItShows: isIt
              ? 'Distribuzione percentuale stimata per lap tra propulsione Corsa d\'Anca (barra inferiore teal) e Corsa di Gamba (barra superiore ambra), compensata per velocità, statura/gamba e pendenza (modello a 5 fattori: ORI, VR/VO, k_leg, TCS/DF e RE_GAP opzionale). Stima cinematica — non EMG diretta né angoli articolari 3D.'
              : 'Per-lap 100% stacked likelihood estimate contrasting Hip-Driven propulsion (bottom teal segment) against Leg-Driven propulsion (top amber segment), compensated for speed, anthropometry, and terrain grade (5-factor model: ORI, VR/VO, k_leg, GCT/DF, and optional RE_GAP). Kinematic likelihood estimate — not direct EMG or 3D joint capture.',
          howToReadIt: isIt
              ? 'Passa il cursore o tocca una barra per leggere % Anca / % Gamba, il tag terreno (Salita/Piano/Discesa), i 2–3 fattori biomeccanici principali e l\'eventuale avviso per pendenze >8%. La linea tratteggiata al 50% segna l\'equilibrio; i divisori doppi (║) marcano i lap esclusi. I lap fermi senza dati RD mostrano uno slot N/A.'
              : 'Hover or tap any lap column to inspect exact Hip % / Leg %, the terrain slope tag (Climb/Flat/Descent), the Top 2–3 biomechanical drivers, and the steep-slope note (>8%). The dashed 50% midline marks equilibrium; paired double-line dividers (║) mark excluded laps. Standing laps with <5 RD samples show a muted N/A slot.',
          targetAndInterpretation: isIt
              ? 'Teal (>= 58% Anca): spinta posteriore compatta ed economica | Neutro (42%–58%): profilo Bilanciato / Misto | Ambra (<= 42% Gamba): maggiore frenata anteriore, rimbalzo verticale o cedimento in discesa/fatica. Metrica informativa: non modifica il Punteggio di Salute (0–100) né le prescrizioni del Coach.'
              : 'Teal (>= 58% Hip): compact posterior-chain horizontal propulsion | Neutral (42%–58%): Balanced / Hybrid pattern | Amber (<= 42% Leg): anterior braking reach, vertical bounce, or yielding under fatigue/downhill load. Informational only: does not affect the 0–100 Health Score or Virtual Coach prescriptions.',
          symbolsLegend: [
            ChartSymbolLegendItem(
              symbol: isIt ? 'Anca / Gamba' : 'Hip / Leg',
              meaning: isIt
                  ? 'Probabilità complementare (Anca% + Gamba% = 100%, limitata a 5–95%)'
                  : 'Complementary pattern likelihood (Hip% + Leg% = 100%, clamped 5–95%)',
            ),
            ChartSymbolLegendItem(
              symbol: '50%',
              meaning: isIt
                  ? 'Linea tratteggiata di equilibrio neutro tra i due pattern'
                  : 'Dashed neutral equilibrium midline between the two patterns',
            ),
            ChartSymbolLegendItem(
              symbol: '║',
              meaning: isIt
                  ? 'Divisore di discontinuità tra lap non contigui (lap esclusi)'
                  : 'Discontinuity divider between non-contiguous laps (skipped laps)',
            ),
            ChartSymbolLegendItem(
              symbol: isIt ? 'RD Polso' : 'Wrist RD',
              meaning: isIt
                  ? 'Badge ambra che segnala stima basata su sensore al polso o non verificato'
                  : 'Amber badge indicating reduced confidence from wrist-only or unverified RD',
            ),
          ],
        );

      // 11. TIER 4 • CHART 7B: Splits Heatmap Table
      case 'chart7b_splits_table':
      case 'chart7b_splits':
      default:
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 4 • CHART 7B',
          title: isIt ? 'Tabella Heatmap Biomeccanica per Chilometro / Lap' : 'Per-Kilometer / Per-Lap Biomechanical Heatmap Table',
          whatItShows: isIt
              ? 'Matrice diagnostica granulare a ${isPerLap ? '20' : '19'} colonne sincronizzata con Editor Lap e Filtro Fasi: mostra ${isPerLap ? 'la colonna dedicata TIPO (Auto verde / Manuale ambra) accanto a SPLIT, ' : ''}i lap inclusi con intervallo chilometrico grezzo originale (es. 1.91 – 3.51 km), la colonna informativa ANCA/GAMBA dopo ORI, righe separatrici compatte per i lap esclusi e accesso diretto su ogni riga all\'Ispettore Mappa GPS e Altimetria.'
              : 'Granular ${isPerLap ? '20' : '19'}-column diagnostic matrix synchronized with the Lap & Phase Filter Editor: displays ${isPerLap ? 'the dedicated TYPE column (Green Auto / Amber Manual) beside SPLIT, ' : ''}included laps with their exact raw activity spans (e.g., 1.91 – 3.51 km), the informational HIP/LEG column after ORI, slim skipped-lap separator rows for excluded laps, and click-to-open access to the On-Demand Lap GPS Map & Elevation Inspector.',
          howToReadIt: isIt
              ? 'La colonna sinistra SPLIT rimane fissa durante lo scorrimento orizzontale delle ${isPerLap ? '19 colonne (inclusa TIPO)' : '18 metriche'}. ${isPerLap ? 'Ogni riga è valutata rispetto al proprio Tipo Corsa effettivo. ' : ''}Clicca o tocca qualsiasi riga lap (o l\'icona mappa nella colonna SPLIT) per aprire la mappa GPS 3-layer e il profilo altimetrico con metriche sovrapposte; le righe grigie tratteggiate segnalano i lap esclusi e le intestazioni (ⓘ) mostrano le soglie dinamiche.'
              : 'The frozen left SPLIT column stays locked as you scroll across the ${isPerLap ? '19 scrollable columns (including TYPE)' : '18 biomechanical columns'}. ${isPerLap ? 'Every row is graded against its own effective Run Type. ' : ''}Click or tap any lap row (or the map icon cue in the SPLIT column) to open the 3-layer GPS map and elevation/telemetry profile inspector; slim muted divider rows indicate excluded laps and column headers (ⓘ) detail dynamic 3-zone thresholds.',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale: Righe prevalentemente verdi negli split regolari | 🟡 Monitorare: Celle ambra isolate su salite/discese ripide o negli ultimi chilometri | 🔴 Intervento: Sequenze di celle rosse su più split consecutivi (consulta i tooltip delle singole colonne per i parametri del profilo che determinano ciascuna soglia).'
              : '🟢 Optimal: Predominantly green rows across steady splits | 🟡 Monitor: Isolated amber cells on steep climbs/descents or final kilometers | 🔴 Action Needed: Clusters of red cells across consecutive splits (use the column header tooltips to see the exact profile and run-type parameters driving each threshold).',
          symbolsLegend: [
            ChartSymbolLegendItem(
              symbol: 'GAP',
              meaning: isIt
                  ? 'Passo Equivalente in Piano corretto per la pendenza (min/km)'
                  : 'Grade-Adjusted Pace (flat-equivalent effort pace, min/km)',
            ),
            ChartSymbolLegendItem(
              symbol: isIt ? 'FC / SPM' : 'HR / SPM',
              meaning: isIt
                  ? 'Frequenza Cardiaca (bpm) e Cadenza (passi al minuto)'
                  : 'Heart Rate (bpm) and Cadence (steps per minute)',
            ),
            ChartSymbolLegendItem(
              symbol: isIt ? 'TCS / t_f' : 'GCT / t_f',
              meaning: isIt
                  ? 'Tempo di Contatto al Suolo (ms) e Tempo di Volo (ms)'
                  : 'Ground Contact Time (ms) and Flight Time (ms)',
            ),
            ChartSymbolLegendItem(
              symbol: 'DF%',
              meaning: isIt
                  ? 'Step Duty Factor (% del passo trascorso a contatto col suolo)'
                  : 'Step Duty Factor (% of step spent on the ground)',
            ),
            ChartSymbolLegendItem(
              symbol: 'VR / VO',
              meaning: isIt
                  ? 'Rapporto Verticale (%) e Oscillazione Verticale (cm)'
                  : 'Vertical Ratio (%) and Vertical Oscillation (cm)',
            ),
            ChartSymbolLegendItem(
              symbol: 'k_leg / RE',
              meaning: isIt
                  ? 'Rigidezza Arto (kN/m) ed Efficacia di Corsa (kg/N)'
                  : 'Leg Stiffness (kN/m) and Running Effectiveness (kg/N)',
            ),
            ChartSymbolLegendItem(
              symbol: isIt ? 'ORI / S-D' : 'ORI / L-R',
              meaning: isIt
                  ? 'Indice Rischio Overstriding (0–100) e Bilanciamento TCS (%)'
                  : 'Overstriding Risk Index (0–100) and L/R GCT Balance (%)',
            ),
          ],
        );
    }
  }
}
