import 'dart:math' as math;

import '../models/app_locale.dart';
import '../models/runner_profile.dart';
import '../models/session_run_type.dart';
import 'threshold_evaluator.dart';

/// Specification model for "How to Read This Chart" educational guides.
class ChartReadingGuideSpec {
  final String chartId;
  final String tierBadge;
  final String title;
  final String whatItShows;
  final String howToReadIt;
  final String targetAndInterpretation;

  const ChartReadingGuideSpec({
    required this.chartId,
    required this.tierBadge,
    required this.title,
    required this.whatItShows,
    required this.howToReadIt,
    required this.targetAndInterpretation,
  });
}

/// Pure-Dart builder generating structured educational guides for all 10 panels and charts.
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
  }) {
    final isIt = locale == AppLocale.it;
    final coef = runType.coefficients;
    final massKg = profile.weightKg.toStringAsFixed(0);
    final l0Cm = (profile.effectiveLegLengthM * 100.0).toStringAsFixed(0);
    final runTypeLabel = runType.label(locale);
    final lthr = profile.lthr;

    final klegOptMin = (profile.weightKg * coef.normKLegOptMin).toStringAsFixed(2);
    final klegOptMax = (profile.weightKg * coef.normKLegOptMax).toStringAsFixed(2);
    final klegWarnMin = (profile.weightKg * coef.normKLegWarnMin).toStringAsFixed(2);

    final gctBand = _evaluator.getGctBand(3.1746, profile, runType);
    final gctOptMax = (gctBand.optimalMax ?? 255.0).toStringAsFixed(0);
    final gctWarnMax = (gctBand.monitorMax ?? 273.0).toStringAsFixed(0);

    final hrOptMin = (coef.hrMinFactor * lthr).round();
    final hrOptMax = math.min(profile.maxHr, (coef.hrMaxFactor * lthr).round());

    final dfOptMax = coef.dfOptMax.toStringAsFixed(1);
    final dfWarnMax = coef.dfWarnMax.toStringAsFixed(1);

    final flightOptMin = coef.flightOptMinMs.toStringAsFixed(0);
    final flightWarnMin = coef.flightWarnMinMs.toStringAsFixed(0);

    final decOptMax = (isHillyCourse ? 5.0 : coef.decouplingOptMax).toStringAsFixed(1);
    final decWarnMax = (isHillyCourse ? 7.0 : coef.decouplingWarnMax).toStringAsFixed(1);

    final bfdiOptMax = coef.bfdiOptMax.toStringAsFixed(0);
    final bfdiWarnMax = coef.bfdiWarnMax.toStringAsFixed(0);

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
              ? 'L\'indicatore circolare a sinistra mostra l\'efficienza globale della sessione, mentre le 4 barre orizzontali indicano quale sistema biomeccanico rappresenta il tuo punto di forza o il tuo fattore limitante. Passa il mouse sui pilastri o sulle card KPI per visualizzare le soglie a 3 zone.'
              : 'The circular gauge on the left displays your overall session efficiency, while the 4 horizontal progress bars show which specific biomechanical system is your strongest asset or your primary limiter. Hover any pillar or KPI card to inspect its exact 3-zone thresholds.',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale: 80–100 (alto ritorno elastico, passo compatto non frenante, appoggio simmetrico, bassa deriva) | 🟡 Monitorare: 65–79 (lieve inefficienza meccanica o deriva finale) | 🔴 Intervento Richiesto: < 65 (importante dispersione energetica, sovraccarico frenante o asimmetria). Calibrato su ${profile.name} ($massKg kg, L0=$l0Cm cm) e $runTypeLabel.'
              : '🟢 Optimal: 80–100 (high elastic return, compact non-braking stride, symmetric contact, low drift) | 🟡 Monitor: 65–79 (mild mechanical inefficiency or late-run drift) | 🔴 Action Needed: < 65 (significant energy leak, braking overload, or asymmetry requiring corrective drills). Calibrated for ${profile.name} ($massKg kg, L0=$l0Cm cm) and $runTypeLabel.',
        );

      // 2. TIER 1 • PANEL 1B: Virtual Running Coach
      case 'tier1_coach':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 1 • PANEL 1B',
          title: isIt ? 'Virtual Running Coach — Diagnosi e Prescrizioni a 3 Livelli' : '3-Layer Virtual Running Coach',
          whatItShows: isIt
              ? 'Motore di coaching clinico automatizzato che valuta la sessione rispetto a 5 regole biomeccaniche (Overstriding, Rimbalzo Verticale, Cedevolezza della Molla, Asimmetria Bilaterale e Deriva Cardiaca) calibrate sui tuoi dati antropometrici e sul Tipo di Corsa.'
              : 'Automated clinical coaching engine that evaluates your session against 5 biomechanical rules (Overstriding, Vertical Bounce, Leg Spring Compliance, Bilateral Asymmetry, and Cardiac Drift) calibrated to your anthropometrics and selected Run Type.',
          howToReadIt: isIt
              ? 'I badge verdi in alto confermano i punti di forza biomeccanici in zona Ottimale. Se un parametro entra in zona Monitorare o Intervento, compare una scheda prescrittiva a 3 livelli: (1) Diagnosi Clinica, (2) Cue Mentali da applicare in corsa e (3) Esercizi Correttivi e di Forza.'
              : 'Green badges at the top confirm biomechanical strengths where your form is inside the Optimal zone. If any metric enters Monitor or Action Needed, a 3-layer prescription card appears below: (1) Plain-Language Diagnosis, (2) In-Run Mental Cues for your next workout, and (3) Corrective Drills & Strength Work.',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale: 0 schede correttive attivate (tutte le 5 regole nei range ottimali) | 🟡 Monitorare: Scheda ambra (applica i Cue Mentali nella prossima uscita) | 🔴 Intervento Richiesto: Scheda rossa prioritaria (inserisci gli esercizi correttivi e di forza 2–3 volte/settimana).'
              : '🟢 Optimal: 0 corrective cards triggered (all 5 biomechanical rules in optimal range) | 🟡 Monitor: Amber card (apply In-Run Mental Cues during your next run) | 🔴 Action Needed: Red priority card (integrate the prescribed plyometric/strength drills 2–3x/week).',
        );

      // 3. TIER 2 • CHART 1: Synchronized Explorer
      case 'chart1_explorer':
      case 'chart1_timeseries':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 2 • CHART 1',
          title: isIt ? 'Esploratore Serie Temporali Sincronizzate Multi-Traccia' : 'Multi-Stream Synchronized Time-Series Explorer',
          whatItShows: isIt
              ? 'Tracce longitudinali sincronizzate delle Metriche Primarie (GAP, Passo, Frequenza Cardiaca, Potenza, Cadenza) e della Biomeccanica Secondaria (Rigidezza k_leg, TCS, Oscillazione Verticale, Lunghezza Passo, Bilanciamento S/D) sovrapposte al profilo altimetrico del percorso.'
              : 'Synchronized longitudinal traces of Primary Metrics (GAP, Pace, Heart Rate, Power, Cadence) and Secondary Biomechanics (Leg Stiffness k_leg, GCT, Vertical Oscillation, Step Length, L/R Balance) plotted over a shaded terrain elevation profile.',
          howToReadIt: isIt
              ? 'Muovi il cursore orizzontalmente sul grafico per leggere i valori sincronizzati in ogni chilometro o minuto. Usa i selettori in alto per passare da Distanza (km) a Tempo (min), attivare lo smoothing mobile a 15s rispetto ai dati grezzi a 1 Hz e osservare l\'impatto delle salite (sfondo grigio) sulla meccanica.'
              : 'Move your cursor horizontally across the chart to inspect exact synchronized values at any kilometer or minute. Use the top chips to switch between Distance (km) and Time (min), toggle 15-second rolling smoothing vs. raw 1 Hz telemetry, and compare how hills (shaded grey backdrop) affect your mechanics.',
          targetAndInterpretation: isIt
              ? '🟢 Pattern Ottimale: Tracce di k_leg ($klegOptMin–$klegOptMax kN/m) e TCS (<=$gctOptMax ms) stabili e orizzontali anche nell\'ultimo terzo con FC entro $hrOptMin–$hrOptMax bpm | 🔴 Pattern Critico: Divergenza finale in cui FC e TCS salgono progressivamente mentre k_leg e Cadenza calano.'
              : '🟢 Optimal Pattern: Steady k_leg ($klegOptMin–$klegOptMax kN/m) and GCT (<=$gctOptMax ms) traces that remain horizontal in the final third while HR stays within $hrOptMin–$hrOptMax bpm | 🔴 Warning Pattern: Late-run divergence where HR and GCT climb steadily upward while k_leg and Cadence sag downward.',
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
          targetAndInterpretation: isIt
              ? '🟢 Ottimale: Nuvola e centroidi nel quadrante alto-destra (TCS <= $gctOptMax ms, k_leg >= $klegOptMin kN/m per $massKg kg) con vettore T1->T3 corto (calo Δk_leg < 4%) | 🟡 Monitorare: k_leg $klegWarnMin–$klegOptMin kN/m o TCS $gctOptMax–$gctWarnMax ms | 🔴 Intervento: Freccia orientata in basso a sinistra (calo Δk_leg > 6%, TCS > $gctWarnMax ms).'
              : '🟢 Optimal: Cloud and centroids inside the upper-right quadrant (GCT <= $gctOptMax ms, k_leg >= $klegOptMin kN/m for $massKg kg) with a short T1->T3 vector (Δk_leg drop < 4%) | 🟡 Monitor: k_leg $klegWarnMin–$klegOptMin kN/m or GCT $gctOptMax–$gctWarnMax ms | 🔴 Action Needed: Arrow pointing sharply down-left into the lower-left quadrant (Δk_leg drop > 6%, GCT > $gctWarnMax ms).',
        );

      // 5. TIER 3 • CHART 3: Gait Phase & Duty Factor Ribbon
      case 'chart3_gait_duty':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 3 • CHART 3',
          title: isIt ? 'Fasi del Passo, Duty Factor e Trend Overstriding (ORI)' : 'Gait Phase, Duty Factor Ribbon & Overstriding Trend',
          whatItShows: isIt
              ? 'Scomposizione chilometro per chilometro della durata totale del passo (T_step in ms, asse Y sinistro) tra Fase di Appoggio (t_c, barra blu inferiore) e Fase di Volo (t_f, barra ciano superiore), con sovrapposta la curva dell\'Indice di Rischio Overstriding (ORI 0–100, linea ambra, asse Y destro).'
              : 'Split-by-split stacked decomposition of the total step period (T_step in ms, left Y-axis) into Ground Contact Phase (t_c, blue bottom bar) and Aerial Flight Phase (t_f, cyan top bar), overlaid with the continuous Overstriding Risk Index curve (ORI 0–100, amber line, right Y-axis).',
          howToReadIt: isIt
              ? 'L\'altezza totale della barra è T_step = 60000 / SPM. Il rapporto tra barra blu e altezza totale è lo Step Duty Factor (DF_step%). Un\'impennata della linea ambra ORI segnala i chilometri in cui la cadenza è scesa e il passo si è allungato eccessivamente rispetto alla gamba (L0 = $l0Cm cm).'
              : 'Total bar height is T_step = 60000 / SPM. The ratio of the blue bar to total height is your Step Duty Factor (DF_step%). A rising amber ORI line indicates splits where cadence dropped and step reach lengthened relative to your leg length (L0 = $l0Cm cm).',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale ($runTypeLabel): Duty Factor <= $dfOptMax%, Tempo di Volo >= $flightOptMin ms e linea ORI < 25 | 🟡 Monitorare: Duty Factor $dfOptMax%–$dfWarnMax%, Volo $flightWarnMin–$flightOptMin ms o ORI 25–50 | 🔴 Intervento: Duty Factor > $dfWarnMax% o ORI > 50 (forte impatto frenante).'
              : '🟢 Optimal ($runTypeLabel): Duty Factor <= $dfOptMax%, Flight Time >= $flightOptMin ms, and amber ORI line < 25 | 🟡 Monitor: Duty Factor $dfOptMax%–$dfWarnMax%, Flight Time $flightWarnMin–$flightOptMin ms, or ORI 25–50 | 🔴 Action Needed: Duty Factor > $dfWarnMax% (shuffling) or ORI > 50 (high braking impact).',
        );

      // 6. TIER 3 • CHART 4: Bilateral Symmetry
      case 'chart4_asymmetry':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 3 • CHART 4',
          title: isIt ? 'Simmetria Bilaterale TCS (S/D) e Deriva Longitudinale' : 'Left / Right GCT Balance Gauge & Longitudinal Drift',
          whatItShows: isIt
              ? 'In alto: Indicatore di simmetria bilaterale media centrato su 50,0% Sin / 50,0% Des con differenza assoluta in millisecondi (Δt_c,LR). In basso: Grafico a barre divergenti per chilometro che mostra lo sbilanciamento verso Sinistra (>50%, barra in alto) o Destra (<50%, barra in basso).'
              : 'Top: Run-wide bilateral symmetry gauge centered at 50.0% Left / 50.0% Right with millisecond contact time delta (Δt_c,LR). Bottom: Split-by-split diverging bar chart showing directional Left (>50%, upward bar) vs. Right (<50%, downward bar) bias across every kilometer.',
          howToReadIt: isIt
              ? 'Confronta i primi chilometri con l\'ultimo terzo: uno scostamento piccolo e costante dal Km 1 al traguardo dipende spesso dalla pendenza trasversale della strada o dal posizionamento della clip del Pod, mentre barre che crescono progressivamente (diventando ambra/rosse) nel finale indicano un vero affaticamento neuromuscolare unilaterale.'
              : 'Compare the early splits against the final third: a small, constant offset from Km 1 to the finish often reflects road camber or waist-pod clip position, whereas bars that grow progressively taller (turning amber/red) in the final third reveal true unilateral neuromuscular fatigue.',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale: 49,2% – 50,8% Sin (Δtc <= 4,5 ms) e Deriva Fatica Δ|AI_GCT| <= +0,40% | 🟡 Monitorare: 48,2%–49,2% o 50,8%–51,8% Sin (Δtc 4,5–9,0 ms) o Deriva +0,40% a +0,90% | 🔴 Intervento: < 48,2% o > 51,8% Sin (Δtc > 9,0 ms) o Deriva > +0,90%.'
              : '🟢 Optimal: 49.2% – 50.8% L (Δtc <= 4.5 ms) and Fatigue Shift Δ|AI_GCT| <= +0.40% | 🟡 Monitor: 48.2%–49.2% or 50.8%–51.8% L (Δtc 4.5–9.0 ms) or Fatigue Shift +0.40% to +0.90% | 🔴 Action Needed: < 48.2% or > 51.8% L (Δtc > 9.0 ms) or Fatigue Shift > +0.90%.',
        );

      // 7. TIER 3 • CHART 5: Aerobic Decoupling
      case 'chart5_decoupling':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 3 • CHART 5',
          title: isIt ? 'Disaccoppiamento Aerobico e Regressione Efficiency Factor (EF)' : 'Aerobic Decoupling & Efficiency Factor (EF) Split Regression',
          whatItShows: isIt
              ? 'Serie temporale post-riscaldamento (dopo i primi 10 minuti) dell\'Efficiency Factor corretto per la pendenza (EF_GAP = (v_GAP * 60) / FC in metri percorsi per singolo battito cardiaco), con confronto tra Prima Metà (H1, linea orizzontale verde), Seconda Metà (H2, linea ambra) e retta di regressione della deriva.'
              : 'Post-warmup (after the 10-minute steady-state gate) time-series of Grade-Adjusted Efficiency Factor (EF_GAP = (v_GAP * 60) / HR in meters covered per heartbeat), comparing Half 1 (H1, green horizontal reference line) against Half 2 (H2, amber horizontal reference line) and the linear drift trendline.',
          howToReadIt: isIt
              ? 'Un EF_GAP più alto significa che percorri più metri a ogni battito. Se la linea tratteggiata H2 resta vicina alla linea H1, il sistema cardiovascolare ha mantenuto un\'economia stabile. Una pendenza negativa con H2 molto più bassa di H1 indica deriva cardiaca (FC in aumento a parità di GAP).'
              : 'Higher EF_GAP means your heart covers more ground per beat. If the H2 dashed line sits close to the H1 line, your cardiovascular system maintained steady economy. A downward-sloping trendline where H2 drops far below H1 indicates cardiac drift (HR rising for the same GAP).',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale ($runTypeLabel): Disaccoppiamento Pa:Hr <= $decOptMax% (ottima tenuta aerobica e idratazione) | 🟡 Monitorare: $decOptMax% – $decWarnMax% (moderata deriva cardiovascolare finale) | 🔴 Intervento: > $decWarnMax% (marcata deplezione di glicogeno o disidratazione; consolida il volume aerobico sotto SAN $lthr bpm).'
              : '🟢 Optimal ($runTypeLabel): Pa:Hr Decoupling <= $decOptMax% (strong mitochondrial durability and hydration) | 🟡 Monitor: $decOptMax% – $decWarnMax% (moderate late-run cardiovascular drift) | 🔴 Action Needed: > $decWarnMax% (significant glycogen depletion or dehydration; build Zone 2 volume below LTHR $lthr bpm).',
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
        );

      // 9. TIER 3 • CHART 7A: Fatigue Radar
      case 'chart7a_radar':
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 3 • CHART 7A',
          title: isIt ? 'Radar Deriva Biomeccanica da Fatica (Inizio T1 vs. Fine T3)' : 'Biomechanical Fatigue Drift Radar (Early T1 vs. Late T3)',
          whatItShows: isIt
              ? 'Radar esagonale a 6 assi che confronta a parità di passo e in quasi-pianura il Primo Terzo di corsa (T1: 10–35% della distanza, poligono verde) con l\'Ultimo Terzo (T3: 70–95%, poligono rosso) su: Rigidezza (k_leg), Tempo di Volo (t_f), Efficienza TCS (1/t_c), Economia Verticale (1/VR), Simmetria S/D ed Efficienza Aerobica (EF_GAP).'
              : '6-axis spider radar comparing iso-pace, quasi-flat mechanics in the First Third of the run (T1: 10–35% distance, green polygon) against the Final Third (T3: 70–95% distance, red polygon) across: Leg Stiffness (k_leg), Flight Time (t_f), GCT Efficiency (1/t_c), Vertical Economy (1/VR), L/R Symmetry, and Aerobic Efficiency (EF_GAP).',
          howToReadIt: isIt
              ? 'Ogni asse è normalizzato da 0 (centro = critico) a 100 (anello esterno = ottimale). Se il poligono rosso T3 si sovrappone o espande quello verde T1, la tua biomeccanica ha retto perfettamente alla fatica. Gli assi su cui il poligono rosso collassa verso il centro indicano il sistema meccanico che ha ceduto nel finale.'
              : 'Every axis is normalized from 0 (center = poor) to 100 (outer ring = optimal). When the red T3 polygon overlaps or expands outside the green T1 polygon, your neuromuscular form held rock-solid under fatigue. Any axis where the red polygon shrinks inward toward the center pinpoints the specific mechanical system that broke down late in the run.',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale ($runTypeLabel): Indice BFDI < $bfdiOptMax / 100 (poligono rosso T3 >= 95% dell\'area verde T1) | 🟡 Monitorare: BFDI $bfdiOptMax – $bfdiWarnMax / 100 (moderata contrazione interna su 1–2 assi) | 🔴 Intervento: BFDI > $bfdiWarnMax / 100 (marcato collasso finale del poligono).'
              : '🟢 Optimal ($runTypeLabel): Composite BFDI < $bfdiOptMax / 100 (T3 red polygon >= 95% of T1 green area) | 🟡 Monitor: BFDI $bfdiOptMax – $bfdiWarnMax / 100 (moderate inward shrinkage on 1–2 axes) | 🔴 Action Needed: BFDI > $bfdiWarnMax / 100 (pronounced late-run polygon collapse).',
        );

      // 10. TIER 4 • CHART 7B: Splits Heatmap Table
      case 'chart7b_splits_table':
      case 'chart7b_splits':
      default:
        return ChartReadingGuideSpec(
          chartId: chartId,
          tierBadge: 'TIER 4 • CHART 7B',
          title: isIt ? 'Tabella Heatmap Biomeccanica per Chilometro / Lap' : 'Per-Kilometer / Per-Lap Biomechanical Heatmap Table',
          whatItShows: isIt
              ? 'Matrice diagnostica granulare a 18 colonne chilometro per chilometro (o per lap FIT) che integra passo, GAP, pendenza, frequenza cardiaca, potenza, running effectiveness, parametri spazio-temporali del passo, simmetria bilaterale, rigidezza massa-molla e rischio overstriding.'
              : 'Granular 18-column split-by-split diagnostic matrix integrating pace, grade-adjusted pace (GAP), terrain slope, heart rate, power, running effectiveness, temporal/spatial gait parameters, bilateral symmetry, spring-mass stiffness, and overstriding risk for every kilometer or recorded FIT lap.',
          howToReadIt: isIt
              ? 'Scorri verticalmente una colonna per seguire l\'evoluzione della metrica dal Km 1 al traguardo, oppure leggi orizzontalmente una riga per capire cosa è accaduto in uno specifico chilometro. Ogni cella è colorata dinamicamente (Verde = Ottimale, Ambra = Monitorare, Rosso = Intervento) in base alla velocità di quello split. Passa il mouse sulle 18 intestazioni (ⓘ) per le soglie a 3 zone.'
              : 'Scan down any column to see how that metric evolved from Split 1 to the finish, or scan across a single row to diagnose why a specific kilometer felt hard. Every cell is dynamically color-tinted (Green = Optimal, Amber = Monitor, Red = Action Needed) evaluated at that split\'s exact speed and grade. Hover any of the 18 column headers (ⓘ) to view its 3-zone thresholds.',
          targetAndInterpretation: isIt
              ? '🟢 Ottimale: Righe prevalentemente verdi negli split regolari | 🟡 Monitorare: Celle ambra isolate su salite/discese ripide o negli ultimi chilometri | 🔴 Intervento: Sequenze di celle rosse su più split consecutivi (consulta i tooltip delle singole colonne per i parametri del profilo che determinano ciascuna soglia).'
              : '🟢 Optimal: Predominantly green rows across steady splits | 🟡 Monitor: Isolated amber cells on steep climbs/descents or final kilometers | 🔴 Action Needed: Clusters of red cells across consecutive splits (use the column header tooltips to see the exact profile and run-type parameters driving each threshold).',
        );
    }
  }
}
