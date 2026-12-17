import '../models/app_locale.dart';
import '../models/coaching_insight.dart';
import '../models/runner_profile.dart';
import '../models/session_run_type.dart';

class VirtualCoach {
  const VirtualCoach();

  List<CoachingStrength> evaluateStrengths({
    required RunnerProfile profile,
    required SessionRunType runType,
    AppLocale locale = AppLocale.en,
    double? bLPct,
    double? normKLeg,
    double? decouplingPaHr,
    double? ori,
    double? vrPct,
    double? reGap,
    double? spm,
    double? refSpm,
    bool isStrydPower = false,
    double? overrideVrOptMax,
    double? overrideNormKLegOptMin,
  }) {
    final strengths = <CoachingStrength>[];
    final isIt = locale == AppLocale.it;
    final coef = runType.coefficients;
    final vrOptMax = overrideVrOptMax ?? coef.vrOptMax;
    final normKLegOptMin = overrideNormKLegOptMin ?? coef.normKLegOptMin;

    // 1. Bilateral Balance
    if (bLPct != null && (bLPct - 50.0).abs() <= 0.6) {
      strengths.add(CoachingStrength(
        title: isIt ? 'Bilanciamento Bilaterale Eccezionale' : 'Exceptional Bilateral Balance',
        description: isIt
            ? 'Il tuo tempo di contatto al suolo e praticamente identico tra piede sinistro e destro, minimizzando i carichi asimmetrici sulle articolazioni.'
            : 'Your ground contact time is virtually identical between left and right feet, minimizing unilateral joint shear.',
        metricHighlight: '${bLPct.toStringAsFixed(1)}% L / ${(100.0 - bLPct).toStringAsFixed(1)}% R',
      ));
    }

    // 2. High Leg Spring Stiffness
    if (normKLeg != null && normKLeg >= normKLegOptMin) {
      strengths.add(CoachingStrength(
        title: isIt ? 'Elevata Elasticita del Tendine d\'Achille' : 'High Achilles Tendon Elasticity',
        description: isIt
            ? 'La molla del tuo arto inferiore si comporta come una lamina in carbonio resiliente, restituendo una notevole quota di energia elastica gratuita ad ogni appoggio.'
            : 'Your leg spring behaves like a resilient carbon spring, returning substantial elastic strain energy on every contact.',
        metricHighlight: '${normKLeg.toStringAsFixed(3)} kN/m/kg',
      ));
    }

    // 3. Compact Non-Braking Footstrike
    if (ori != null && ori < 20.0) {
      strengths.add(CoachingStrength(
        title: isIt ? 'Appoggio Compatto Senza Impulso Frenante' : 'Compact Non-Braking Footstrike',
        description: isIt
            ? 'Atterri molto vicino alla proiezione a terra del tuo baricentro (bacino), evitando l\'overstriding e le violente onde d\'urto frenanti.'
            : 'You land closely beneath your hips, avoiding excessive anterior foot placement and braking transients.',
        metricHighlight: 'ORI ${ori.toStringAsFixed(0)} / 100',
      ));
    }

    // 4. Economical Vertical Ratio
    if (vrPct != null && vrPct <= vrOptMax) {
      strengths.add(CoachingStrength(
        title: isIt ? 'Rapporto Verticale Molto Economico' : 'Economical Vertical Ratio',
        description: isIt
            ? 'Sprechi pochissima energia verso l\'alto rispetto all\'avanzamento orizzontale del passo, risparmiando preziose scorte di glicogeno.'
            : 'Minimal vertical displacement is wasted relative to forward step progression, conserving carbohydrate fuel.',
        metricHighlight: '${vrPct.toStringAsFixed(1)}% VR',
      ));
    }

    // 5. Aerobic Durability
    if (decouplingPaHr != null && decouplingPaHr <= coef.decouplingOptMax) {
      strengths.add(CoachingStrength(
        title: isIt ? 'Solida Tenuta Aerobica Cardiovascolare' : 'Solid Aerobic Cardiovascular Durability',
        description: isIt
            ? 'La deriva cardiaca minima tra la prima e la seconda meta della seduta conferma un\'ottima densita mitocondriale nelle fibre a contrazione lenta.'
            : 'Minimal cardiac drift between the first and second half of your run confirms well-developed slow-twitch mitochondrial density.',
        metricHighlight: 'Pa:Hr ${decouplingPaHr.toStringAsFixed(1)}%',
      ));
    }

    // 6. Cadence-Only Strength (No-RD mode when ORI is unavailable)
    if (ori == null &&
        spm != null &&
        refSpm != null &&
        spm >= refSpm - 5.0 &&
        spm <= refSpm + 12.0) {
      strengths.add(CoachingStrength(
        title: isIt ? 'Economia di Cadenza Ottimale' : 'Optimal Cadence Economy',
        description: isIt
            ? 'La tua frequenza dei passi rientra nella finestra antropometrica ottimale per la lunghezza dell\'arto e l\'andatura attuale, limitando l\'overstriding.'
            : 'Your step turnover matches the optimal anthropometric target for your leg length and current pace, limiting anterior overstriding.',
        metricHighlight: '${spm.toStringAsFixed(0)} spm',
      ));
    }

    return strengths;
  }

  List<CoachingPrescription> evaluateRules({
    required RunnerProfile profile,
    required SessionRunType runType,
    AppLocale locale = AppLocale.en,
    bool isHillyCourse = false,
    double? ori,
    double? spm,
    double? refSpm,
    double? gctMs,
    double? vrPct,
    double? voCm,
    double? normKLeg,
    double? deltaKLegPct,
    double? bLPct,
    double? deltaTcLR,
    double? deltaAsymShift,
    double? decouplingPaHr,
    double? decouplingPwHr,
    double? overrideVrOptMax,
    double? overrideVrWarnMax,
    double? overrideNormKLegOptMin,
    double? overrideNormKLegWarnMin,
  }) {
    final prescriptions = <CoachingPrescription>[];
    final isIt = locale == AppLocale.it;
    final coef = runType.coefficients;
    final vrOptMax = overrideVrOptMax ?? coef.vrOptMax;
    final vrWarnMax = overrideVrWarnMax ?? coef.vrWarnMax;
    final normKLegOptMin = overrideNormKLegOptMin ?? coef.normKLegOptMin;
    final normKLegWarnMin = overrideNormKLegWarnMin ?? coef.normKLegWarnMin;
    final l0 = profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;

    // Rule 1: Overstriding & Braking Mechanics (with Cadence-Only wording when ORI == null)
    final isOriElevated = ori != null && ori > 25.0;
    final isCadenceLow = (spm != null && refSpm != null && spm < refSpm - 6.0);
    if (isOriElevated || isCadenceLow) {
      final severity = (ori != null && ori > 50.0) ? MetricStatusZone.actionNeeded : MetricStatusZone.monitor;
      final bool isCadenceOnlyDiagnosis = isCadenceLow && ori == null;
      prescriptions.add(CoachingPrescription(
        ruleId: 'rule1_overstriding',
        title: isCadenceOnlyDiagnosis
            ? (isIt ? 'Cadenza Bassa Rilevata (Possibile Overstriding)' : 'Low Cadence Detected (Potential Overstriding)')
            : (isIt ? 'Rilevato Overstriding e Meccanica Frenante' : 'Overstriding & Braking Mechanics Detected'),
        severity: severity,
        diagnosis: isCadenceOnlyDiagnosis
            ? (isIt
                ? 'La tua cadenza media (${spm.toStringAsFixed(0)} spm) è inferiore al riferimento antropometrico (${refSpm.toStringAsFixed(0)} spm per L0=${(l0 * 100).toStringAsFixed(0)} cm). '
                    'Una cadenza ridotta a parità di passo tende ad allungare la falcata oltre il baricentro, aumentando il rischio di overstriding e carico articolare.'
                : 'Your average cadence (${spm.toStringAsFixed(0)} spm) is below the anthropometric reference (${refSpm.toStringAsFixed(0)} spm for L0=${(l0 * 100).toStringAsFixed(0)} cm). '
                    'Lower step turnover at a given pace requires longer steps that tend to land ahead of your hips, increasing potential braking load on shins and knees.')
            : (isIt
                ? 'La lunghezza del passo e eccessiva rispetto al ritmo attuale e alla lunghezza del tuo arto inferiore (${(l0 * 100).toStringAsFixed(0)} cm), mentre la cadenza e inferiore al target ottimale. '
                    'Il piede atterra troppo avanti rispetto al baricentro (bacino), generando ad ogni appoggio un impulso frenante che prolunga il Tempo di Contatto al Suolo e sovraccarica tibie, articolazione femoro-rotulea e ischiocrurali.'
                : 'Your step length is disproportionately long for your current pace while your cadence is low. '
                    'This means your foot is touching down too far in front of your hips (Center of Mass), creating a mechanical '
                    'braking impulse on every step that lengthens Ground Contact Time and increases load on the shins, knees (patellofemoral joint), and hamstrings.'),
        mentalCues: isIt
            ? [
                'Poggia i piedi sotto il bacino, non davanti al petto.',
                'Pensa a tocchi rapidi e leggeri come se corressi su carboni ardenti.',
                'Guida l\'avanzamento dalle caviglie e dallo sterno, lasciando che il piede tocchi terra dietro la linea del ginocchio.',
              ]
            : [
                'Put your feet down underneath your hips, not out in front of your chest.',
                'Think "quick, light taps" like running over hot coals or thin ice.',
                'Lead forward from your ankles and sternum, letting your feet kiss the ground behind your knee line.',
              ],
        correctiveDrills: isIt
            ? [
                'Progressione Cadenza +5% con Metronomo: Aumenta la cadenza del +5% (~ +8 pam) a parita di passo per 3 x 3 min durante le corse lente.',
                'Wall Lean / Partenze in Caduta (4 x 20 m): Inizia la propulsione dalla dorsiflessione di caviglia senza allungare la gamba in avanti.',
                'Fast-Leg / Griffe a Ginocchio Basso (3 x 30 m): Richiama attivamente il piede all\'indietro prima del contatto al suolo.',
              ]
            : [
                'Metronome +5% Cadence Progression: Increase cadence by just +5% (+8 spm) at the same pace for 3 x 3 min intervals during easy runs.',
                'Wall Lean / Falling Starts (4 x 20 m): Initiate forward propulsion from ankle dorsiflexion rather than reaching with the swing leg.',
                'Fast-Leg / Low-Knee Claw Drill (3 x 30 m): Pull the foot actively backward prior to ground contact (hamstring pawing pre-activation).',
              ],
      ));
    }

    // Rule 2: Excessive Vertical Bounce & Poor Vertical Ratio
    final voOptMax = 9.2 * (l0 / 0.85);
    final isVrHigh = vrPct != null && vrPct > vrOptMax;
    final isVoHigh = voCm != null && voCm > voOptMax;
    if (isVrHigh || isVoHigh) {
      final severity = (vrPct != null && vrPct > vrWarnMax) ? MetricStatusZone.actionNeeded : MetricStatusZone.monitor;
      prescriptions.add(CoachingPrescription(
        ruleId: 'rule2_vertical_bounce',
        title: isIt ? 'Eccessiva Oscillazione Verticale e Dispersione Energetica' : 'Excessive Vertical Oscillation & Bounce Cost',
        severity: severity,
        diagnosis: isIt
            ? 'Stai spendendo troppa energia metabolica per spingere il corpo verso l\'alto contro la gravita anziche in avanti. '
                'L\'elevata oscillazione verticale aumenta le forze di picco all\'impatto (F_max) su tibia e fascia plantare senza incrementare la velocita orizzontale.'
            : 'You are spending too much metabolic energy pushing your body upward against gravity rather than forward down the road. '
                'High vertical oscillation increases peak landing impact forces (F_max) on the tibial shaft and plantar fascia without adding horizontal speed.',
        mentalCues: isIt
            ? [
                'Immagina di correre sotto un soffitto basso a soli 2 cm dalla testa—scivola in avanti senza sfiorarlo.',
                'Mantieni lo sguardo all\'orizzonte e immagina il bacino scorrere su due binari paralleli al suolo.',
                'Spingi l\'asfalto dietro di te in fase di stacco anziche saltare verso l\'alto.',
              ]
            : [
                'Imagine running beneath a low ceiling just 2 cm above your head—glide smoothly forward without touching it.',
                'Keep your gaze on the horizon and imagine your pelvis riding on level rails.',
                'Push the road backward behind you at toe-off instead of jumping upward.',
              ],
        correctiveDrills: isIt
            ? [
                'Pogo Hops a Bassa Ampiezza (3 x 20 s): Contatti rapidi e rigidi di caviglia con minimo piegamento del ginocchio e proiezione orizzontale.',
                'Ponte Glutei Monopodalico (3 x 12/lato): Rinforza l\'estensione d\'anca della catena posteriore per spingere in avanti anziche rimbalzare coi polpacci.',
              ]
            : [
                'Low-Amplitude Pogo Hops (3 x 20 s): Focus on crisp, stiff ankle contacts with minimal knee bend and horizontal projection.',
                'Glute Bridge to Single-Leg Hip Extension (3 x 12/side): Strengthen posterior chain hip extension so propulsion comes from the glutes rather than vertical calf bounding.',
              ],
      ));
    }

    // Rule 3: Compliant / Collapsing Leg Spring
    final isStiffnessLow = normKLeg != null && normKLeg < normKLegOptMin;
    final isStiffnessDecaying = deltaKLegPct != null && deltaKLegPct < -6.0;
    if (isStiffnessLow || isStiffnessDecaying) {
      final severity = (normKLeg != null && normKLeg < normKLegWarnMin) ? MetricStatusZone.actionNeeded : MetricStatusZone.monitor;
      prescriptions.add(CoachingPrescription(
        ruleId: 'rule3_collapsing_leg_spring',
        title: isIt ? 'Molla dell\'Arto Cedevole in Fase di Appoggio' : 'Compliant / Collapsing Mid-Stance Leg Spring',
        severity: severity,
        diagnosis: isIt
            ? 'Durante la fase di appoggio (o nell\'ultimo terzo della corsa), la molla dell\'arto inferiore cede eccessivamente sotto il carico corporeo (${profile.weightKg.toStringAsFixed(0)} kg)—il Tempo di Contatto al Suolo sale mentre il Tempo di Volo si riduce. '
                'Caviglia e ginocchio flettono troppo a meta appoggio, costringendo i muscoli a consumare piu ossigeno per risollevarti.'
            : 'During stance (or in the final third of your run), your leg spring is yielding too much under load—Ground Contact Time '
                'rises while Flight Time shrinks. Instead of snapping back like a stiff carbon leaf spring via the Achilles tendon, '
                'your ankle and knee flex excessively at mid-stance, forcing your muscles to burn extra oxygen to lift you back up.',
        mentalCues: isIt
            ? [
                'Pre-attiva la caviglia un istante prima di toccare terra (dorsiflessione attiva).',
                'Pensa a rimbalzare via dall\'asfalto—resta a terra il minor tempo possibile senza saltare in alto.',
                'Resta alto col bacino a meta appoggio; non lasciarti "sedere" sull\'anca.',
              ]
            : [
                'Pre-tense your ankle just before your foot touches the ground (dorsiflession pre-activation).',
                'Think "pop off the pavement"—spend as little time on the ground as possible without bouncing high.',
                'Stand tall through your hips at mid-stance; don\'t let your pelvis sink.',
              ],
        correctiveDrills: isIt
            ? [
                'Ankling & Pogo Jumps a Doppio Contatto (3 x 15 rip): Allena il riflesso di stiramento-accorciamento (SSC) del complesso soleo-gastrocnemio-Achille.',
                'Calf Raise Pesanti a Ginocchio Flesso (Soleo) e Teso (3 x 8–10 rip con 3s eccentrica): Il soleo sostiene fino a 6–8x il peso corporeo a meta appoggio e previene il collasso del TCS.',
              ]
            : [
                'Ankle Ankling & Double-Contact Pogo Jumps (3 x 15 reps): Train stretch-shortening cycle (SSC) reflex stiffness in the soleus/gastrocnemius-Achilles complex.',
                'Heavy Slow Resistance (HSR) Bent-Knee (Soleus) & Straight-Leg Calf Raises (3 x 8–10 reps with 3s eccentric): Soleus supports up to 6–8x body weight during mid-stance and prevents GCT collapse under fatigue.',
              ],
      ));
    }

    // Rule 4: Left / Right Ground Contact Time Asymmetry
    final isAsymElevated = bLPct != null && (bLPct - 50.0).abs() > 0.8;
    final isFatigueShift = deltaAsymShift != null && deltaAsymShift > 0.4;
    if (isAsymElevated || isFatigueShift) {
      final longerFootEn = (bLPct != null && bLPct > 50.0) ? 'Left' : 'Right';
      final longerFootIt = (bLPct != null && bLPct > 50.0) ? 'Sinistro' : 'Destro';
      final deltaMsStrEn = deltaTcLR != null ? '${deltaTcLR.toStringAsFixed(1)} ms' : 'several milliseconds';
      final deltaMsStrIt = deltaTcLR != null ? '${deltaTcLR.toStringAsFixed(1)} ms' : 'diversi millisecondi';
      final severity = (bLPct != null && (bLPct - 50.0).abs() > 1.8) ? MetricStatusZone.actionNeeded : MetricStatusZone.monitor;
      prescriptions.add(CoachingPrescription(
        ruleId: 'rule4_asymmetry',
        title: isIt
            ? 'Asimmetria Bilaterale TCS (Piede $longerFootIt Piu a Lungo a Terra)'
            : 'Bilateral Ground Contact Time Asymmetry ($longerFootEn Lingering)',
        severity: severity,
        diagnosis: isIt
            ? 'Il tuo piede $longerFootIt rimane a terra $deltaMsStrIt piu a lungo ad ogni passo rispetto al controlaterale (o peggiora con la fatica). '
                'Il lato con maggior tempo di contatto presenta tipicamente minore stabilita degli abduttori d\'anca (gluteo medio) o minore reattivita elastica di caviglia, oppure compensa una rigidita sull\'arto opposto.'
            : 'Your $longerFootEn foot stays on the ground $deltaMsStrEn longer per step than the opposite side (or drifts further off-center as you fatigue). '
                'In biomechanics, the foot with the longer Ground Contact Time is frequently the limb experiencing reduced hip abductor (gluteus medius) stability, '
                'contralateral pelvic drop, or weaker ankle push-off stiffness—or it is compensating for pain/stiffness on the faster-clearing opposite leg.',
        mentalCues: isIt
            ? [
                'Ascolta il ritmo dei passi—rendi il suono dei due piedi identico e simmetrico (tap-tap, non thud-tap).',
                'Sul lato piu lento, concentrati su una spinta finale rapida dell\'alluce e sul mantenere il bacino in bolla.',
                'Controlla l\'oscillazione delle braccia: un movimento piu compatto del braccio opposto velocizza lo stacco del piede.',
              ]
            : [
                'Listen to the rhythm of your footsteps—make both feet sound equally crisp and symmetrical (tap-tap, not thud-tap).',
                'On the longer-contact side, focus on a snappier big-toe push-off and keeping your hip bone level at mid-stance.',
                'Check your arm swing: a shorter, tighter arm swing on one side drives a faster turnover on the opposite leg.',
              ],
        correctiveDrills: isIt
            ? [
                'Hip Hitch / Controllo Caduta Pelvica su Gradino (3 x 12/lato): Rinforzo specifico eccentrico del gluteo medio in appoggio monopodalico.',
                'Stacco Rumeno Monopodalico (SL-RDL) & Calf Raise Unilaterali (3 x 10/lato): Riduce i deficit di forza ed elasticita tra arto sinistro e destro.',
                'Verifica Hardware: Se l\'asimmetria resta costante per tutta l\'uscita senza deriva da fatica e indossi un pod alla cintura, verifica che sia centrato sulla colonna ed esamina la pendenza a schiena d\'asino della strada.',
              ]
            : [
                'Single-Leg Stance Hip Hitch / Pelvic Drop Control (3 x 12/side on a step): Directly targets gluteus medius eccentric control during mid-stance.',
                'Single-Leg Romanian Deadlifts (SL-RDL) & Unilateral Calf Raises (3 x 10/side): Identify and equalize left-vs-right strength or endurance deficits.',
                'Hardware Verification Note: If asymmetry remains constant throughout the run without fatigue drift and you wear a waistband pod, verify it is centered exactly over your spine and check road camber slant.',
              ],
      ));
    }

    // Rule 5: High Cardiac Drift / Aerobic Decoupling §5.3.8
    // On hilly courses (elevation gain >= 8 m/km), Pa:Hr is the primary indicator.
    double? primaryDecoupling;
    String decLabel = '';
    if (isHillyCourse) {
      primaryDecoupling = decouplingPaHr ?? decouplingPwHr;
      if (decouplingPaHr != null) {
        decLabel = 'Pa:Hr ${decouplingPaHr.toStringAsFixed(1)}%';
      } else if (decouplingPwHr != null) {
        decLabel = 'Pw:Hr ${decouplingPwHr.toStringAsFixed(1)}%';
      }
    } else {
      if (decouplingPaHr != null && decouplingPwHr != null) {
        if (decouplingPwHr > decouplingPaHr) {
          primaryDecoupling = decouplingPwHr;
          decLabel = 'Pw:Hr ${decouplingPwHr.toStringAsFixed(1)}%';
        } else {
          primaryDecoupling = decouplingPaHr;
          decLabel = 'Pa:Hr ${decouplingPaHr.toStringAsFixed(1)}%';
        }
      } else if (decouplingPaHr != null) {
        primaryDecoupling = decouplingPaHr;
        decLabel = 'Pa:Hr ${decouplingPaHr.toStringAsFixed(1)}%';
      } else if (decouplingPwHr != null) {
        primaryDecoupling = decouplingPwHr;
        decLabel = 'Pw:Hr ${decouplingPwHr.toStringAsFixed(1)}%';
      }
    }

    if (primaryDecoupling != null && primaryDecoupling > coef.decouplingOptMax) {
      final severity = primaryDecoupling > coef.decouplingWarnMax ? MetricStatusZone.actionNeeded : MetricStatusZone.monitor;
      prescriptions.add(CoachingPrescription(
        ruleId: 'rule5_cardiac_drift',
        title: isIt
            ? 'Disaccoppiamento Aerobico e Deriva Cardiovascolare ($decLabel)'
            : 'Aerobic Decoupling & Cardiovascular Drift ($decLabel)',
        severity: severity,
        diagnosis: isIt
            ? 'Nella seconda meta della sessione, la Frequenza Cardiaca e salita sensibilmente rispetto al Passo Regolato per la Pendenza (l\'efficienza e calata del ${primaryDecoupling.toStringAsFixed(1)}%). '
                'L\'apparato cardiovascolare ha dovuto aumentare i battiti per sostenere lo stesso output meccanico, segnale di affaticamento delle fibre lente di Tipo I e/o perdita di volume plasmatico per sudorazione.'
            : 'In the second half of your run, your Heart Rate climbed significantly relative to your Grade-Adjusted Pace/Power (efficiency dropped by ${primaryDecoupling.toStringAsFixed(1)}%). '
                'Your cardiovascular system had to pump more times per minute to produce the exact same mechanical output. '
                'This points to aerobic base fatigue (glycogen depletion in Type I slow-twitch fibers recruiting less-efficient Type IIa fibers) and/or dehydration-induced plasma volume loss.',
        mentalCues: isIt
            ? [
                'Parti nei primi 20% della corsa 5–8 sec/km piu prudente per preservare il glicogeno delle fibre lente.',
                'Idratati in modo proattivo nelle uscite > 50 min (specialmente con temperatura > 18°C).',
                'Quando la FC sale nel finale, rilassa spalle, mandibola e mani e accorcia leggermente il passo.',
              ]
            : [
                'Start the first 20% of your run 5–8 sec/km more conservatively to preserve slow-twitch fiber economy.',
                'Hydrate proactively on runs > 50 min (especially in warmer temperatures).',
                'When HR climbs late in the run, relax your shoulders, jaw, and hands and shorten your stride slightly rather than muscling through.',
              ],
        correctiveDrills: isIt
            ? [
                'Volume Aerobico in Zona 2 (Corsa Lenta / Lungo): Sviluppa la densita mitocondriale e capillare correndo sotto la prima soglia ventilatoria (LT1) finche il disaccoppiamento resta sotto i target ottimali.',
                'Lunghi Progressivi: Allena il mantenimento della rigidezza elastica (k_leg) negli ultimi 15 min del lungo.',
              ]
            : [
                'Extend Zone 2 Aerobic Volume: Build mitochondrial capillary density with steady runs kept strictly below your aerobic threshold (LT1 ~ 75–80% HR_max) until decoupling stays within optimal targets.',
                'Progression Long Runs: Practice holding form stiffness (k_leg) during the final 15 min of long runs.',
              ],
      ));
    }

    return prescriptions;
  }
}
