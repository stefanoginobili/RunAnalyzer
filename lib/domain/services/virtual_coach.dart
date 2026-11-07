import '../models/coaching_insight.dart';

class VirtualCoach {
  const VirtualCoach();

  List<CoachingStrength> evaluateStrengths({
    double? bLPct,
    double? normKLeg,
    double? decouplingPaHr,
    double? ori,
    double? vrPct,
    double? reGap,
  }) {
    final strengths = <CoachingStrength>[];

    if (bLPct != null && (bLPct - 50.0).abs() <= 0.6) {
      strengths.add(CoachingStrength(
        title: 'Exceptional Bilateral Balance',
        description: 'Your ground contact time is virtually identical between left and right feet, minimizing unilateral joint shear.',
        metricHighlight: '${bLPct.toStringAsFixed(1)}% L / ${(100.0 - bLPct).toStringAsFixed(1)}% R',
      ));
    }

    if (normKLeg != null && normKLeg >= 0.15) {
      strengths.add(CoachingStrength(
        title: 'High Achilles Tendon Elasticity',
        description: 'Your leg spring behaves like a resilient carbon spring, returning substantial elastic strain energy on every contact.',
        metricHighlight: '${normKLeg.toStringAsFixed(3)} kN/m/kg',
      ));
    }

    if (ori != null && ori < 22.0) {
      strengths.add(CoachingStrength(
        title: 'Compact Non-Braking Footstrike',
        description: 'You land closely beneath your hips, avoiding excessive anterior foot placement and braking transients.',
        metricHighlight: 'ORI ${ori.toStringAsFixed(0)} / 100',
      ));
    }

    if (vrPct != null && vrPct < 8.0) {
      strengths.add(CoachingStrength(
        title: 'Economical Vertical Ratio',
        description: 'Minimal vertical displacement is wasted relative to forward step progression, conserving carbohydrate fuel.',
        metricHighlight: '${vrPct.toStringAsFixed(1)}% VR',
      ));
    }

    if (decouplingPaHr != null && decouplingPaHr < 3.5) {
      strengths.add(CoachingStrength(
        title: 'Solid Aerobic Cardiovascular Durability',
        description: 'Minimal cardiac drift between the first and second half of your run confirms well-developed slow-twitch mitochondrial density.',
        metricHighlight: 'Pa:Hr ${decouplingPaHr.toStringAsFixed(1)}%',
      ));
    }

    return strengths;
  }

  List<CoachingPrescription> evaluateRules({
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
  }) {
    final prescriptions = <CoachingPrescription>[];

    // Rule 1: Overstriding & Braking Mechanics
    final isOriElevated = ori != null && ori > 25.0;
    final isCadenceLow = (spm != null && refSpm != null && spm < refSpm - 6.0);
    if (isOriElevated || isCadenceLow) {
      final severity = (ori != null && ori > 50.0) ? MetricStatusZone.actionNeeded : MetricStatusZone.monitor;
      prescriptions.add(CoachingPrescription(
        ruleId: 'rule1_overstriding',
        title: 'Overstriding & Braking Mechanics Detected',
        severity: severity,
        diagnosis: 'Your step length is disproportionately long for your current pace while your cadence is low. '
            'This means your foot is touching down too far in front of your hips (Center of Mass), creating a mechanical '
            'braking impulse on every step that lengthens Ground Contact Time and increases load on the shins, knees (patellofemoral joint), and hamstrings.',
        mentalCues: [
          'Put your feet down underneath your hips, not out in front of your chest.',
          'Think "quick, light taps" like running over hot coals or thin ice.',
          'Lead forward from your ankles and sternum, letting your feet kiss the ground behind your knee line.',
        ],
        correctiveDrills: [
          'Metronome +5% Cadence Progression: Increase cadence by just +5% (+8 spm) at the same pace for 3 x 3 min intervals during easy runs.',
          'Wall Lean / Falling Starts (4 x 20 m): Initiate forward propulsion from ankle dorsiflexion rather than reaching with the swing leg.',
          'Fast-Leg / Low-Knee Claw Drill (3 x 30 m): Pull the foot actively backward prior to ground contact (hamstring pawing pre-activation).',
        ],
      ));
    }

    // Rule 2: Excessive Vertical Bounce & Poor Vertical Ratio
    final isVrHigh = vrPct != null && vrPct > 8.5;
    final isVoHigh = voCm != null && voCm > 9.5;
    if (isVrHigh || isVoHigh) {
      final severity = (vrPct != null && vrPct > 9.8) ? MetricStatusZone.actionNeeded : MetricStatusZone.monitor;
      prescriptions.add(CoachingPrescription(
        ruleId: 'rule2_vertical_bounce',
        title: 'Excessive Vertical Oscillation & Bounce Cost',
        severity: severity,
        diagnosis: 'You are spending too much metabolic energy pushing your body upward against gravity rather than forward down the road. '
            'High vertical oscillation increases peak landing impact forces (F_max) on the tibial shaft and plantar fascia without adding horizontal speed.',
        mentalCues: [
          'Imagine running beneath a low ceiling just 2 cm above your head—glide smoothly forward without touching it.',
          'Keep your gaze on the horizon and imagine your pelvis riding on level rails.',
          'Push the road backward behind you at toe-off instead of jumping upward.',
        ],
        correctiveDrills: [
          'Low-Amplitude Pogo Hops (3 x 20 s): Focus on crisp, stiff ankle contacts with minimal knee bend and horizontal projection.',
          'Glute Bridge to Single-Leg Hip Extension (3 x 12/side): Strengthen posterior chain hip extension so propulsion comes from the glutes rather than vertical calf bounding.',
        ],
      ));
    }

    // Rule 3: Compliant / Collapsing Leg Spring
    final isStiffnessLow = normKLeg != null && normKLeg < 0.13;
    final isStiffnessDecaying = deltaKLegPct != null && deltaKLegPct < -6.0;
    if (isStiffnessLow || isStiffnessDecaying) {
      final severity = (normKLeg != null && normKLeg < 0.11) ? MetricStatusZone.actionNeeded : MetricStatusZone.monitor;
      prescriptions.add(CoachingPrescription(
        ruleId: 'rule3_collapsing_leg_spring',
        title: 'Compliant / Collapsing Mid-Stance Leg Spring',
        severity: severity,
        diagnosis: 'During stance (or in the final third of your run), your leg spring is yielding too much under load—Ground Contact Time '
            'rises while Flight Time shrinks. Instead of snapping back like a stiff carbon leaf spring via the Achilles tendon, '
            'your ankle and knee flex excessively at mid-stance, forcing your muscles to burn extra oxygen to lift you back up.',
        mentalCues: [
          'Pre-tense your ankle just before your foot touches the ground (dorsiflexion pre-activation).',
          'Think "pop off the pavement"—spend as little time on the ground as possible without bouncing high.',
          'Stand tall through your hips at mid-stance; don\'t let your pelvis sink.',
        ],
        correctiveDrills: [
          'Ankle Ankling & Double-Contact Pogo Jumps (3 x 15 reps): Train stretch-shortening cycle (SSC) reflex stiffness in the soleus/gastrocnemius-Achilles complex.',
          'Heavy Slow Resistance (HSR) Bent-Knee (Soleus) & Straight-Leg Calf Raises (3 x 8–10 reps with 3s eccentric): Soleus supports up to 6–8x body weight during mid-stance and prevents GCT collapse under fatigue.',
        ],
      ));
    }

    // Rule 4: Left / Right Ground Contact Time Asymmetry
    final isAsymElevated = bLPct != null && (bLPct - 50.0).abs() > 0.8;
    final isFatigueShift = deltaAsymShift != null && deltaAsymShift > 0.4;
    if (isAsymElevated || isFatigueShift) {
      final longerFoot = (bLPct != null && bLPct > 50.0) ? 'Left' : 'Right';
      final deltaMsStr = deltaTcLR != null ? '${deltaTcLR.toStringAsFixed(1)} ms' : 'several milliseconds';
      final severity = (bLPct != null && (bLPct - 50.0).abs() > 1.8) ? MetricStatusZone.actionNeeded : MetricStatusZone.monitor;
      prescriptions.add(CoachingPrescription(
        ruleId: 'rule4_asymmetry',
        title: 'Bilateral Ground Contact Time Asymmetry ($longerFoot Lingering)',
        severity: severity,
        diagnosis: 'Your $longerFoot foot stays on the ground $deltaMsStr longer per step than the opposite side (or drifts further off-center as you fatigue). '
            'In biomechanics, the foot with the longer Ground Contact Time is frequently the limb experiencing reduced hip abductor (gluteus medius) stability, '
            'contralateral pelvic drop, or weaker ankle push-off stiffness—or it is compensating for pain/stiffness on the faster-clearing opposite leg.',
        mentalCues: [
          'Listen to the rhythm of your footsteps—make both feet sound equally crisp and symmetrical (tap-tap, not thud-tap).',
          'On the longer-contact side, focus on a snappier big-toe push-off and keeping your hip bone level at mid-stance.',
          'Check your arm swing: a shorter, tighter arm swing on one side drives a faster turnover on the opposite leg.',
        ],
        correctiveDrills: [
          'Single-Leg Stance Hip Hitch / Pelvic Drop Control (3 x 12/side on a step): Directly targets gluteus medius eccentric control during mid-stance.',
          'Single-Leg Romanian Deadlifts (SL-RDL) & Unilateral Calf Raises (3 x 10/side): Identify and equalize left-vs-right strength or endurance deficits.',
          'Hardware Verification Note: If asymmetry remains constant throughout the run without fatigue drift and you wear a waistband pod, verify it is centered exactly over your spine and check road camber slant.',
        ],
      ));
    }

    // Rule 5: High Cardiac Drift / Aerobic Decoupling
    // Evaluate both Pa:Hr and Pw:Hr, selecting the highest decoupling detected
    double? dec;
    String decLabel = '';
    if (decouplingPaHr != null && decouplingPwHr != null) {
      if (decouplingPwHr > decouplingPaHr) {
        dec = decouplingPwHr;
        decLabel = 'Pw:Hr ${decouplingPwHr.toStringAsFixed(1)}%';
      } else {
        dec = decouplingPaHr;
        decLabel = 'Pa:Hr ${decouplingPaHr.toStringAsFixed(1)}%';
      }
    } else if (decouplingPaHr != null) {
      dec = decouplingPaHr;
      decLabel = 'Pa:Hr ${decouplingPaHr.toStringAsFixed(1)}%';
    } else if (decouplingPwHr != null) {
      dec = decouplingPwHr;
      decLabel = 'Pw:Hr ${decouplingPwHr.toStringAsFixed(1)}%';
    }

    if (dec != null && dec > 3.5) {
      final severity = dec > 5.0 ? MetricStatusZone.actionNeeded : MetricStatusZone.monitor;
      prescriptions.add(CoachingPrescription(
        ruleId: 'rule5_cardiac_drift',
        title: 'Aerobic Decoupling & Cardiovascular Drift ($decLabel)',
        severity: severity,
        diagnosis: 'In the second half of your run, your Heart Rate climbed significantly relative to your Grade-Adjusted Pace/Power (efficiency dropped by ${dec.toStringAsFixed(1)}%). '
            'Your cardiovascular system had to pump more times per minute to produce the exact same mechanical output. '
            'This points to aerobic base fatigue (glycogen depletion in Type I slow-twitch fibers recruiting less-efficient Type IIa fibers) and/or dehydration-induced plasma volume loss.',
        mentalCues: [
          'Start the first 20% of your run 5–8 sec/km more conservatively to preserve slow-twitch fiber economy.',
          'Hydrate proactively on runs > 50 min (especially in warmer temperatures).',
          'When HR climbs late in the run, relax your shoulders, jaw, and hands and shorten your stride slightly rather than muscling through.',
        ],
        correctiveDrills: [
          'Extend Zone 2 Aerobic Volume: Build mitochondrial capillary density with steady runs kept strictly below your aerobic threshold (LT1 ~ 75–80% HR_max) until decoupling stays < 3.5%.',
          'Progression Long Runs: Practice holding form stiffness (k_leg) during the final 15 min of long runs.',
        ],
      ));
    }

    return prescriptions;
  }
}
