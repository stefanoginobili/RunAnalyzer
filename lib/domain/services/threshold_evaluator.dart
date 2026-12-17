import 'dart:math' as math;

import '../models/coaching_insight.dart';
import '../models/dynamic_target_band.dart';
import '../models/runner_profile.dart';
import '../models/session_run_type.dart';
import '../models/split_summary.dart';

class ThresholdEvaluator {
  const ThresholdEvaluator();

  // 1. Pace & GAP
  MetricStatusZone evaluatePace(double paceSecPerKm, RunnerProfile profile, SessionRunType runType) {
    if (paceSecPerKm <= 0.0) return MetricStatusZone.optimal;
    final speed = 1000.0 / paceSecPerKm;
    return evaluateSpeed(speed, profile, runType);
  }

  MetricStatusZone evaluateSpeed(double speedMs, RunnerProfile profile, SessionRunType runType) {
    final vLT = profile.thresholdSpeedMs > 0.1 ? profile.thresholdSpeedMs : (1000.0 / 275.0);
    final coef = runType.coefficients;
    final vOptMin = coef.ifMin * vLT;
    final vOptMax = coef.ifMax * vLT;
    final vWarnMin = (coef.ifMin - coef.deltaIfWarn) * vLT;
    final vWarnMax = (coef.ifMax + coef.deltaIfWarn) * vLT;

    if (speedMs >= vOptMin && speedMs <= vOptMax) return MetricStatusZone.optimal;
    if (speedMs >= vWarnMin && speedMs <= vWarnMax) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  DynamicTargetBand getPaceBand(RunnerProfile profile, SessionRunType runType) {
    final paceLT = profile.thresholdPaceSecPerKm > 0.1 ? profile.thresholdPaceSecPerKm : 275.0;
    final coef = runType.coefficients;
    final optFast = paceLT / coef.ifMax;
    final optSlow = paceLT / coef.ifMin;
    final warnFast = paceLT / (coef.ifMax + coef.deltaIfWarn);
    final warnSlow = paceLT / (coef.ifMin - coef.deltaIfWarn);
    return DynamicTargetBand(
      optimalMin: optFast,
      optimalMax: optSlow,
      monitorMin: warnFast,
      monitorMax: warnSlow,
      unit: '/km',
    );
  }

  // 2. Heart Rate
  MetricStatusZone evaluateHeartRate(double hrBpm, RunnerProfile profile, SessionRunType runType) {
    final band = getHeartRateBand(profile, runType);
    return band.evaluate(hrBpm);
  }

  DynamicTargetBand getHeartRateBand(RunnerProfile profile, SessionRunType runType) {
    final lthr = profile.lthr > 0 ? profile.lthr.toDouble() : 165.0;
    final maxHr = profile.maxHr > 0 ? profile.maxHr.toDouble() : 180.0;
    final coef = runType.coefficients;

    final optMin = (coef.hrMinFactor * lthr).roundToDouble();
    final optMax = math.min(maxHr, (coef.hrMaxFactor * lthr).roundToDouble());
    final warnMin = ((coef.hrMinFactor - coef.deltaHrWarn) * lthr).roundToDouble();
    final warnMax = math.min(maxHr, ((coef.hrMaxFactor + coef.deltaHrWarn) * lthr).roundToDouble());

    return DynamicTargetBand(
      optimalMin: optMin,
      optimalMax: optMax,
      monitorMin: warnMin,
      monitorMax: warnMax,
      unit: 'bpm',
    );
  }

  // 3. Power
  MetricStatusZone evaluatePower(
    double powerWatts,
    RunnerProfile profile,
    SessionRunType runType, {
    bool isStrydPower = false,
  }) {
    final band = getPowerBand(profile, runType, isStrydPower: isStrydPower);
    return band.evaluate(powerWatts);
  }

  DynamicTargetBand getPowerBand(
    RunnerProfile profile,
    SessionRunType runType, {
    bool isStrydPower = false,
  }) {
    final m = profile.weightKg > 0 ? profile.weightKg : 91.0;
    final vLT = profile.thresholdSpeedMs > 0.1 ? profile.thresholdSpeedMs : (1000.0 / 275.0);
    final cSensor = isStrydPower ? 1.04 : 1.32;
    final pLT = profile.rFtpWatts != null ? profile.rFtpWatts!.toDouble() : (cSensor * m * vLT);
    final coef = runType.coefficients;

    final optMin = coef.powerMinFactor * pLT;
    final optMax = coef.powerMaxFactor * pLT;
    final warnMin = (coef.powerMinFactor - 0.05) * pLT;
    final warnMax = (coef.powerMaxFactor + 0.05) * pLT;

    return DynamicTargetBand(
      optimalMin: optMin,
      optimalMax: optMax,
      monitorMin: warnMin,
      monitorMax: warnMax,
      unit: 'W',
    );
  }

  // 4. Running Effectiveness
  MetricStatusZone evaluateRunningEffectiveness(
    double reGap,
    SessionRunType runType, {
    bool isStrydPower = false,
  }) {
    if (isStrydPower) {
      if (reGap >= 0.95) return MetricStatusZone.optimal;
      if (reGap >= 0.88) return MetricStatusZone.monitor;
      return MetricStatusZone.actionNeeded;
    } else {
      // Garmin Native Power
      double optFloor = 0.73;
      if (runType == SessionRunType.marathonSteady) {
        optFloor = 0.74;
      } else if (runType == SessionRunType.tempoThreshold || runType == SessionRunType.intervalSpeed) {
        optFloor = 0.75;
      }
      if (reGap >= optFloor) return MetricStatusZone.optimal;
      if (reGap >= 0.67) return MetricStatusZone.monitor;
      return MetricStatusZone.actionNeeded;
    }
  }

  DynamicTargetBand getReBand(SessionRunType runType, {bool isStrydPower = false}) {
    if (isStrydPower) {
      return const DynamicTargetBand(
        optimalMin: 0.95,
        monitorMin: 0.88,
        unit: 'kg/N',
        isHigherBetter: true,
      );
    }
    double optFloor = 0.73;
    if (runType == SessionRunType.marathonSteady) {
      optFloor = 0.74;
    } else if (runType == SessionRunType.tempoThreshold || runType == SessionRunType.intervalSpeed) {
      optFloor = 0.75;
    }
    return DynamicTargetBand(
      optimalMin: optFloor,
      monitorMin: 0.67,
      unit: 'kg/N',
      isHigherBetter: true,
    );
  }

  DynamicTargetBand getSpecificMechanicalCostBand(
    SessionRunType runType, {
    bool isStrydPower = false,
  }) {
    if (isStrydPower) {
      return const DynamicTargetBand(
        optimalMax: 1.05,
        monitorMax: 1.14,
        unit: 'J/kg/m',
        isLowerBetter: true,
      );
    }
    double optCeil = 1.40;
    if (runType == SessionRunType.marathonSteady) {
      optCeil = 1.38;
    } else if (runType == SessionRunType.tempoThreshold || runType == SessionRunType.intervalSpeed) {
      optCeil = 1.36;
    }
    return DynamicTargetBand(
      optimalMax: optCeil,
      monitorMax: 1.52,
      unit: 'J/kg/m',
      isLowerBetter: true,
    );
  }

  // 5. Specific Mechanical Cost
  MetricStatusZone evaluateSpecificMechanicalCost(
    double cMech,
    SessionRunType runType, {
    bool isStrydPower = false,
  }) {
    final band = getSpecificMechanicalCostBand(runType, isStrydPower: isStrydPower);
    return band.evaluate(cMech);
  }

  // 6. Cadence
  MetricStatusZone evaluateCadence(
    double spm,
    double speedMs,
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final band = getCadenceBand(speedMs, profile, runType);
    return band.evaluate(spm);
  }

  DynamicTargetBand getCadenceBand(
    double speedMs,
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final l0 = profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;
    final alphaL0 = math.sqrt(0.85 / l0);
    final dSpm = runType.coefficients.cadenceShiftSpm;
    final spmRef = (152.0 + (6.5 * speedMs)) * alphaL0 + dSpm;

    return DynamicTargetBand(
      optimalMin: spmRef - 5.0,
      optimalMax: spmRef + 12.0,
      monitorMin: spmRef - 11.0,
      monitorMax: spmRef + 18.0,
      unit: 'spm',
    );
  }

  // 7. Step Length
  MetricStatusZone evaluateStepLength(
    double stepLenM,
    double speedMs,
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final band = getStepLengthBand(speedMs, profile, runType);
    return band.evaluate(stepLenM);
  }

  DynamicTargetBand getStepLengthBand(
    double speedMs,
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final l0 = profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;
    final alphaL0 = math.sqrt(0.85 / l0);
    final dSpm = runType.coefficients.cadenceShiftSpm;
    final spmRef = (152.0 + (6.5 * speedMs)) * alphaL0 + dSpm;
    final stepRef = spmRef > 0 ? (60.0 * speedMs) / spmRef : 1.0;

    return DynamicTargetBand(
      optimalMin: 0.92 * stepRef,
      optimalMax: 1.05 * stepRef,
      monitorMin: 0.85 * stepRef,
      monitorMax: 1.12 * stepRef,
      unit: 'm',
    );
  }

  // 8. Ground Contact Time
  MetricStatusZone evaluateGct(
    double gctMs,
    double speedMs,
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final band = getGctBand(speedMs, profile, runType);
    return band.evaluate(gctMs);
  }

  DynamicTargetBand getGctBand(
    double speedMs,
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final l0 = profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;
    final betaL0 = math.sqrt(l0 / 0.85);
    final tcRef = (325.0 - (24.0 * speedMs)) * betaL0;
    final dTc = runType.coefficients.gctAllowanceMs;

    return DynamicTargetBand(
      optimalMax: tcRef + dTc,
      monitorMax: tcRef + dTc + 18.0,
      unit: 'ms',
      isLowerBetter: true,
    );
  }

  // 9. Flight Time
  MetricStatusZone evaluateFlightTime(double tfMs, SessionRunType runType) {
    final band = getFlightTimeBand(runType);
    return band.evaluate(tfMs);
  }

  DynamicTargetBand getFlightTimeBand(SessionRunType runType) {
    final coef = runType.coefficients;
    return DynamicTargetBand(
      optimalMin: coef.flightOptMinMs,
      monitorMin: coef.flightWarnMinMs,
      unit: 'ms',
      isHigherBetter: true,
    );
  }

  // 10. Step Duty Factor
  MetricStatusZone evaluateDutyFactor(double dfPct, SessionRunType runType) {
    final band = getDutyFactorBand(runType);
    return band.evaluate(dfPct);
  }

  DynamicTargetBand getDutyFactorBand(SessionRunType runType) {
    final coef = runType.coefficients;
    return DynamicTargetBand(
      optimalMin: 55.0,
      optimalMax: coef.dfOptMax,
      monitorMin: 50.0,
      monitorMax: coef.dfWarnMax,
      unit: '%',
    );
  }

  // 11. Vertical Oscillation
  MetricStatusZone evaluateVerticalOscillation(
    double voCm,
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final band = getVerticalOscillationBand(profile, runType);
    return band.evaluate(voCm);
  }

  DynamicTargetBand getVerticalOscillationBand(
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final l0 = profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;
    final optMax = 9.2 * (l0 / 0.85);
    final warnMax = 10.8 * (l0 / 0.85);
    return DynamicTargetBand(
      optimalMin: 5.8,
      optimalMax: optMax,
      monitorMin: 5.0,
      monitorMax: warnMax,
      unit: 'cm',
    );
  }

  // 12. Vertical Ratio
  MetricStatusZone evaluateVerticalRatio(double vrPct, SessionRunType runType) {
    final band = getVerticalRatioBand(runType);
    return band.evaluate(vrPct);
  }

  DynamicTargetBand getVerticalRatioBand(SessionRunType runType) {
    final coef = runType.coefficients;
    return DynamicTargetBand(
      optimalMax: coef.vrOptMax,
      monitorMax: coef.vrWarnMax,
      unit: '%',
      isLowerBetter: true,
    );
  }

  // 13. Leg Stiffness
  MetricStatusZone evaluateLegStiffness(
    double kLegKNm,
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final band = getLegStiffnessBand(profile, runType);
    return band.evaluate(kLegKNm);
  }

  DynamicTargetBand getLegStiffnessBand(
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final m = profile.weightKg > 0 ? profile.weightKg : 91.0;
    final coef = runType.coefficients;
    return DynamicTargetBand(
      optimalMin: m * coef.normKLegOptMin,
      optimalMax: m * coef.normKLegOptMax,
      monitorMin: m * coef.normKLegWarnMin,
      monitorMax: m * (coef.normKLegOptMax + 0.03),
      unit: 'kN/m',
    );
  }

  MetricStatusZone evaluateNormalizedLegStiffness(double normKLeg, SessionRunType runType) {
    final coef = runType.coefficients;
    if (normKLeg >= coef.normKLegOptMin) return MetricStatusZone.optimal;
    if (normKLeg >= coef.normKLegWarnMin) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  // 14. Vertical Stiffness
  MetricStatusZone evaluateVerticalStiffness(
    double kVertKNm,
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final band = getVerticalStiffnessBand(profile, runType);
    return band.evaluate(kVertKNm);
  }

  DynamicTargetBand getVerticalStiffnessBand(
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final m = profile.weightKg > 0 ? profile.weightKg : 91.0;
    final coef = runType.coefficients;
    return DynamicTargetBand(
      optimalMin: m * coef.normKVertOptMin,
      optimalMax: m * coef.normKVertOptMax,
      monitorMin: m * (coef.normKVertOptMin - 0.05),
      monitorMax: m * (coef.normKVertOptMax + 0.08),
      unit: 'kN/m',
    );
  }

  MetricStatusZone evaluateNormalizedVerticalStiffness(double normKVert, SessionRunType runType) {
    final coef = runType.coefficients;
    if (normKVert >= coef.normKVertOptMin) return MetricStatusZone.optimal;
    if (normKVert >= coef.normKVertOptMin - 0.05) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  // Peak Ground Reaction Force (F_max)
  DynamicTargetBand getPeakForceBwBand(SessionRunType runType) {
    final ifMid = runType.coefficients.ifMid;
    const optMin = 1.75;
    final optMax = 2.45 + (0.10 * ifMid);
    const warnMin = 1.55;
    final warnMax = optMax + 0.22;
    return DynamicTargetBand(
      optimalMin: optMin,
      optimalMax: optMax,
      monitorMin: warnMin,
      monitorMax: warnMax,
      unit: 'BW',
    );
  }

  DynamicTargetBand getPeakForceNBand(RunnerProfile profile, SessionRunType runType) {
    final m = profile.weightKg > 0 ? profile.weightKg : 91.0;
    final mg0 = m * 9.80665;
    final bwBand = getPeakForceBwBand(runType);
    return DynamicTargetBand(
      optimalMin: (bwBand.optimalMin ?? 1.75) * mg0,
      optimalMax: (bwBand.optimalMax ?? 2.54) * mg0,
      monitorMin: (bwBand.monitorMin ?? 1.55) * mg0,
      monitorMax: (bwBand.monitorMax ?? 2.76) * mg0,
      unit: 'N',
    );
  }

  MetricStatusZone evaluatePeakForceBw(double bw, SessionRunType runType) {
    return getPeakForceBwBand(runType).evaluate(bw);
  }

  MetricStatusZone evaluatePeakForceN(double forceN, RunnerProfile profile, SessionRunType runType) {
    return getPeakForceNBand(profile, runType).evaluate(forceN);
  }

  // Stance Elastic Fraction (SEF)
  DynamicTargetBand getSefBand(SessionRunType runType) {
    final ifMid = runType.coefficients.ifMid;
    final optMin = 84.0 - (6.0 * math.max(0.0, ifMid - 0.80));
    const optMax = 95.5;
    final warnMin = optMin - 6.0;
    const warnMax = 97.5;
    return DynamicTargetBand(
      optimalMin: optMin,
      optimalMax: optMax,
      monitorMin: warnMin,
      monitorMax: warnMax,
      unit: '%',
    );
  }

  MetricStatusZone evaluateStanceElasticFraction(double sefPct, SessionRunType runType) {
    return getSefBand(runType).evaluate(sefPct);
  }

  // 15. Bilateral Symmetry
  MetricStatusZone evaluateGctBalance(double bLPct) {
    final dev = (bLPct - 50.0).abs();
    if (dev <= 0.8) return MetricStatusZone.optimal;
    if (dev <= 1.8) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateContactTimeAsymmetry(double deltaTcLRMs) {
    if (deltaTcLRMs <= 4.5) return MetricStatusZone.optimal;
    if (deltaTcLRMs <= 9.0) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateAsymmetryShift(double shiftPct) {
    if (shiftPct <= 0.4) return MetricStatusZone.optimal;
    if (shiftPct <= 0.9) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  // 16. Aerobic Decoupling & Durability
  MetricStatusZone evaluateAerobicDecoupling(double decouplingPct, SessionRunType runType, {bool isHillyCourse = false}) {
    return evaluatePaHr(decouplingPct, runType: runType, isHillyCourse: isHillyCourse);
  }

  MetricStatusZone evaluatePaHr(
    double decouplingPct, {
    SessionRunType runType = SessionRunType.easyAerobic,
    bool isHillyCourse = false,
  }) {
    final optMax = isHillyCourse ? 5.0 : runType.coefficients.decouplingOptMax;
    final warnMax = isHillyCourse ? 7.0 : runType.coefficients.decouplingWarnMax;
    if (decouplingPct <= optMax) return MetricStatusZone.optimal;
    if (decouplingPct <= warnMax) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateOri(double ori) {
    if (ori < 25.0) return MetricStatusZone.optimal;
    if (ori <= 50.0) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  MetricStatusZone evaluateBfdi(double bfdi, SessionRunType runType) {
    final coef = runType.coefficients;
    if (bfdi <= coef.bfdiOptMax) return MetricStatusZone.optimal;
    if (bfdi <= coef.bfdiWarnMax) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  // Continuous Sub-Score interpolation S(M_j) in [20, 100], returning null when metric is unavailable
  double? _scoreSubMetric({
    required double? value,
    required double optMin,
    required double optMax,
    required double warnMin,
    required double warnMax,
    bool isLowerBetter = false,
    bool isHigherBetter = false,
  }) {
    if (value == null) return null;

    if (isLowerBetter) {
      if (value <= optMax) {
        // Optimal: [80, 100]
        final norm = (optMax - value).clamp(0.0, optMax);
        return (80.0 + (norm / (optMax > 0 ? optMax : 1.0)) * 20.0).clamp(80.0, 100.0);
      } else if (value <= warnMax) {
        // Monitor: [55, 79]
        final ratio = (value - optMax) / (warnMax - optMax > 0 ? (warnMax - optMax) : 1.0);
        return (79.0 - ratio * 24.0).clamp(55.0, 79.0);
      } else {
        // Action Needed: [20, 54]
        final excess = (value - warnMax) / (warnMax > 0 ? warnMax : 1.0);
        return (54.0 - excess * 30.0).clamp(20.0, 54.0);
      }
    }

    if (isHigherBetter) {
      if (value >= optMin) {
        // Optimal: [80, 100]
        final bonus = (value - optMin) / (optMin > 0 ? optMin : 1.0);
        return (80.0 + bonus * 20.0).clamp(80.0, 100.0);
      } else if (value >= warnMin) {
        // Monitor: [55, 79]
        final ratio = (optMin - value) / (optMin - warnMin > 0 ? (optMin - warnMin) : 1.0);
        return (79.0 - ratio * 24.0).clamp(55.0, 79.0);
      } else {
        // Action Needed: [20, 54]
        final deficit = (warnMin - value) / (warnMin > 0 ? warnMin : 1.0);
        return (54.0 - deficit * 30.0).clamp(20.0, 54.0);
      }
    }

    // Two-sided
    if (value >= optMin && value <= optMax) {
      final center = (optMin + optMax) / 2.0;
      final halfWidth = (optMax - optMin) / 2.0;
      final dev = (value - center).abs() / (halfWidth > 0 ? halfWidth : 1.0);
      return (100.0 - dev * 20.0).clamp(80.0, 100.0);
    } else if (value >= warnMin && value <= warnMax) {
      if (value < optMin) {
        final ratio = (optMin - value) / (optMin - warnMin > 0 ? (optMin - warnMin) : 1.0);
        return (79.0 - ratio * 24.0).clamp(55.0, 79.0);
      } else {
        final ratio = (value - optMax) / (warnMax - optMax > 0 ? (warnMax - optMax) : 1.0);
        return (79.0 - ratio * 24.0).clamp(55.0, 79.0);
      }
    } else {
      return 40.0;
    }
  }

  ({double? continuousScore, double availableWeightFraction})
      _aggregatePillarContinuous(List<(double?, double)> terms) {
    double wSum = 0.0;
    double weightedSum = 0.0;
    for (final (subScore, weight) in terms) {
      if (subScore != null) {
        wSum += weight;
        weightedSum += weight * subScore;
      }
    }
    if (wSum <= 0.0) {
      return (continuousScore: null, availableWeightFraction: 0.0);
    }
    return (
      continuousScore: (weightedSum / wSum).clamp(20.0, 100.0),
      availableWeightFraction: wSum.clamp(0.0, 1.0),
    );
  }

  ({int? score, double availableWeightFraction}) _aggregatePillar(
    List<(double?, double)> terms,
  ) {
    final cont = _aggregatePillarContinuous(terms);
    if (cont.continuousScore == null) {
      return (score: null, availableWeightFraction: 0.0);
    }
    return (
      score: cont.continuousScore!.round().clamp(20, 100),
      availableWeightFraction: cont.availableWeightFraction,
    );
  }

  ({double? continuousScore, double availableWeightFraction})
      _computeSpringContinuous({
    required RunnerProfile profile,
    required SessionRunType runType,
    required double avgSpeedMs,
    double? normKLeg,
    double? normKVert,
    double? gctMs,
    double? tfMs,
  }) {
    final coef = runType.coefficients;
    final l0 =
        profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;
    final betaL0 = math.sqrt(l0 / 0.85);
    final tcRef = (325.0 - (24.0 * avgSpeedMs)) * betaL0;

    final sKLeg = _scoreSubMetric(
      value: normKLeg,
      optMin: coef.normKLegOptMin,
      optMax: coef.normKLegOptMax,
      warnMin: coef.normKLegWarnMin,
      warnMax: coef.normKLegOptMax + 0.05,
      isHigherBetter: true,
    );
    final sKVert = _scoreSubMetric(
      value: normKVert,
      optMin: coef.normKVertOptMin,
      optMax: coef.normKVertOptMax,
      warnMin: coef.normKVertOptMin - 0.05,
      warnMax: coef.normKVertOptMax + 0.08,
      isHigherBetter: true,
    );
    final sGct = _scoreSubMetric(
      value: gctMs,
      optMin: 180.0,
      optMax: tcRef + coef.gctAllowanceMs,
      warnMin: 150.0,
      warnMax: tcRef + coef.gctAllowanceMs + 18.0,
      isLowerBetter: true,
    );
    final sTf = _scoreSubMetric(
      value: tfMs,
      optMin: coef.flightOptMinMs,
      optMax: 160.0,
      warnMin: coef.flightWarnMinMs,
      warnMax: 200.0,
      isHigherBetter: true,
    );
    return _aggregatePillarContinuous([
      (sKLeg, 0.40),
      (sKVert, 0.25),
      (sGct, 0.20),
      (sTf, 0.15),
    ]);
  }

  ({
    double? continuousScore,
    double availableWeightFraction,
    bool isCadenceOnly,
  }) _computeEconomyContinuous({
    required RunnerProfile profile,
    required SessionRunType runType,
    required double avgSpeedMs,
    double? vrPct,
    double? ori,
    double? spm,
    double? dfPct,
    double? reGap,
    bool isStrydPower = false,
  }) {
    final coef = runType.coefficients;
    final l0 =
        profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;

    final sVr = _scoreSubMetric(
      value: vrPct,
      optMin: 4.5,
      optMax: coef.vrOptMax,
      warnMin: 3.5,
      warnMax: coef.vrWarnMax,
      isLowerBetter: true,
    );
    final sOri = _scoreSubMetric(
      value: ori,
      optMin: 0.0,
      optMax: 25.0,
      warnMin: 0.0,
      warnMax: 50.0,
      isLowerBetter: true,
    );
    final spmRef =
        (152.0 + (6.5 * avgSpeedMs)) * math.sqrt(0.85 / l0) + coef.cadenceShiftSpm;
    final sSpm = _scoreSubMetric(
      value: spm,
      optMin: spmRef - 5.0,
      optMax: spmRef + 12.0,
      warnMin: spmRef - 11.0,
      warnMax: spmRef + 18.0,
    );
    final sDf = _scoreSubMetric(
      value: dfPct,
      optMin: 55.0,
      optMax: coef.dfOptMax,
      warnMin: 50.0,
      warnMax: coef.dfWarnMax,
      isLowerBetter: true,
    );
    final reOptMin = isStrydPower
        ? 0.95
        : (runType == SessionRunType.marathonSteady ? 0.74 : 0.73);
    final reWarnMin = isStrydPower ? 0.88 : 0.67;
    final sRe = _scoreSubMetric(
      value: reGap,
      optMin: reOptMin,
      optMax: 1.20,
      warnMin: reWarnMin,
      warnMax: 1.30,
      isHigherBetter: true,
    );
    final agg = _aggregatePillarContinuous([
      (sVr, 0.25),
      (sOri, 0.25),
      (sSpm, 0.20),
      (sDf, 0.15),
      (sRe, 0.15),
    ]);
    final isCadenceOnly = sSpm != null &&
        sVr == null &&
        sOri == null &&
        sDf == null &&
        sRe == null;
    return (
      continuousScore: agg.continuousScore,
      availableWeightFraction: agg.availableWeightFraction,
      isCadenceOnly: isCadenceOnly,
    );
  }

  PillarScoreDetail _buildSymmetryDetail({
    double? bLPct,
    double? deltaTcLR,
    double? deltaAsymShift,
  }) {
    final double? devBal = bLPct != null ? (bLPct - 50.0).abs() : null;
    final sBL = _scoreSubMetric(
      value: devBal,
      optMin: 0.0,
      optMax: 0.8,
      warnMin: 0.0,
      warnMax: 1.8,
      isLowerBetter: true,
    );
    final sDeltaTc = _scoreSubMetric(
      value: deltaTcLR,
      optMin: 0.0,
      optMax: 4.5,
      warnMin: 0.0,
      warnMax: 9.0,
      isLowerBetter: true,
    );
    final sAsymShift = _scoreSubMetric(
      value: deltaAsymShift,
      optMin: 0.0,
      optMax: 0.4,
      warnMin: 0.0,
      warnMax: 0.9,
      isLowerBetter: true,
    );
    final symmetryAgg = _aggregatePillar([
      (sBL, 0.50),
      (sDeltaTc, 0.25),
      (sAsymShift, 0.25),
    ]);
    return PillarScoreDetail(
      score: symmetryAgg.score,
      availableWeightFraction: symmetryAgg.availableWeightFraction,
      scope: symmetryAgg.score == null
          ? PillarTelemetryScope.unavailable
          : (symmetryAgg.availableWeightFraction >= 0.999
              ? PillarTelemetryScope.full
              : PillarTelemetryScope.partialGeneric),
    );
  }

  PillarScoreDetail _buildDurabilityDetail({
    required SessionRunType runType,
    double? decouplingPaHr,
    double? decouplingPwHr,
    double? bfdi,
  }) {
    final coef = runType.coefficients;
    final sBfdi = _scoreSubMetric(
      value: bfdi,
      optMin: 0.0,
      optMax: coef.bfdiOptMax,
      warnMin: 0.0,
      warnMax: coef.bfdiWarnMax,
      isLowerBetter: true,
    );
    final sPaHr = _scoreSubMetric(
      value: decouplingPaHr,
      optMin: 0.0,
      optMax: coef.decouplingOptMax,
      warnMin: 0.0,
      warnMax: coef.decouplingWarnMax,
      isLowerBetter: true,
    );
    final sPwHr = _scoreSubMetric(
      value: decouplingPwHr,
      optMin: 0.0,
      optMax: coef.decouplingOptMax,
      warnMin: 0.0,
      warnMax: coef.decouplingWarnMax,
      isLowerBetter: true,
    );
    final durabilityAgg = _aggregatePillar([
      (sBfdi, 0.45),
      (sPaHr, 0.40),
      (sPwHr, 0.15),
    ]);
    final PillarTelemetryScope durabilityScope;
    if (durabilityAgg.score == null) {
      durabilityScope = PillarTelemetryScope.unavailable;
    } else if (durabilityAgg.availableWeightFraction >= 0.999) {
      durabilityScope = PillarTelemetryScope.full;
    } else if (sPaHr != null && sBfdi == null && sPwHr == null) {
      durabilityScope = PillarTelemetryScope.partialCardioOnly;
    } else {
      durabilityScope = PillarTelemetryScope.partialGeneric;
    }
    return PillarScoreDetail(
      score: durabilityAgg.score,
      availableWeightFraction: durabilityAgg.availableWeightFraction,
      scope: durabilityScope,
    );
  }

  int? _computeOverallScore(
    PillarScoreDetail springDetail,
    PillarScoreDetail economyDetail,
    PillarScoreDetail symmetryDetail,
    PillarScoreDetail durabilityDetail,
  ) {
    double pillarWeightSum = 0.0;
    double pillarWeightedSum = 0.0;
    for (final (pScore, pWeight) in [
      (springDetail.score, 0.28),
      (economyDetail.score, 0.27),
      (symmetryDetail.score, 0.20),
      (durabilityDetail.score, 0.25),
    ]) {
      if (pScore != null) {
        pillarWeightSum += pWeight;
        pillarWeightedSum += pWeight * pScore;
      }
    }
    return pillarWeightSum > 0.0
        ? (pillarWeightedSum / pillarWeightSum).round().clamp(0, 100)
        : null;
  }

  HealthPillarScores computeHealthScores({
    required RunnerProfile profile,
    required SessionRunType runType,
    double? normKLeg,
    double? normKVert,
    double? sefPct,
    double? dfPct,
    double? gctMs,
    double? tfMs,
    double? spm,
    double? vrPct,
    double? reGap,
    double? ori,
    double? bLPct,
    double? deltaTcLR,
    double? deltaAsymShift,
    double? decouplingPaHr,
    double? decouplingPwHr,
    double? bfdi,
    double avgSpeedMs = 3.2,
    bool isStrydPower = false,
  }) {
    // 1. Spring-Mass Elasticity (S_spring) §5.4: 0.40 k_leg + 0.25 k_vert + 0.20 tc + 0.15 tf
    final springCont = _computeSpringContinuous(
      profile: profile,
      runType: runType,
      avgSpeedMs: avgSpeedMs,
      normKLeg: normKLeg,
      normKVert: normKVert,
      gctMs: gctMs,
      tfMs: tfMs,
    );
    final springScore = springCont.continuousScore?.round().clamp(20, 100);
    final springDetail = PillarScoreDetail(
      score: springScore,
      availableWeightFraction: springCont.availableWeightFraction,
      scope: springScore == null
          ? PillarTelemetryScope.unavailable
          : (springCont.availableWeightFraction >= 0.999
              ? PillarTelemetryScope.full
              : PillarTelemetryScope.partialGeneric),
    );

    // 2. Gait & Propulsion Economy (S_economy) §5.4: 0.25 VR + 0.25 ORI + 0.20 SPM + 0.15 DF + 0.15 RE_GAP
    final econCont = _computeEconomyContinuous(
      profile: profile,
      runType: runType,
      avgSpeedMs: avgSpeedMs,
      vrPct: vrPct,
      ori: ori,
      spm: spm,
      dfPct: dfPct,
      reGap: reGap,
      isStrydPower: isStrydPower,
    );
    final econScore = econCont.continuousScore?.round().clamp(20, 100);
    final PillarTelemetryScope economyScope;
    if (econScore == null) {
      economyScope = PillarTelemetryScope.unavailable;
    } else if (econCont.availableWeightFraction >= 0.999) {
      economyScope = PillarTelemetryScope.full;
    } else if (econCont.isCadenceOnly) {
      economyScope = PillarTelemetryScope.partialCadenceOnly;
    } else {
      economyScope = PillarTelemetryScope.partialGeneric;
    }
    final economyDetail = PillarScoreDetail(
      score: econScore,
      availableWeightFraction: econCont.availableWeightFraction,
      scope: economyScope,
    );

    // 3. Bilateral Symmetry (S_symmetry) §5.4
    final symmetryDetail = _buildSymmetryDetail(
      bLPct: bLPct,
      deltaTcLR: deltaTcLR,
      deltaAsymShift: deltaAsymShift,
    );

    // 4. Durability (S_durability) §5.4
    final durabilityDetail = _buildDurabilityDetail(
      runType: runType,
      decouplingPaHr: decouplingPaHr,
      decouplingPwHr: decouplingPwHr,
      bfdi: bfdi,
    );

    // 5. Overall Health Score §12.4.1
    final overall = _computeOverallScore(
      springDetail,
      economyDetail,
      symmetryDetail,
      durabilityDetail,
    );

    return HealthPillarScores(
      overallScore: overall,
      springMassElasticity: springDetail.score,
      gaitPropulsionEconomy: economyDetail.score,
      bilateralSymmetry: symmetryDetail.score,
      cardiovascularNeuromuscularDurability: durabilityDetail.score,
      springDetail: springDetail,
      economyDetail: economyDetail,
      symmetryDetail: symmetryDetail,
      durabilityDetail: durabilityDetail,
    );
  }

  /// Hybrid Per-Lap Health Score calibration (§16.4.1–16.4.2):
  /// Pillars 1 & 2 aggregate active-time-weighted per-lap compliance over running
  /// laps R; Pillar 3 stays session-level; Pillar 4 evaluates against
  /// [fallbackRunType] (autoDetectedSessionRunType).
  HealthPillarScores computeHybridPerLapHealthScores({
    required RunnerProfile profile,
    required List<SplitSummary> includedLapSummaries,
    required SessionRunType fallbackRunType,
    double? bLPct,
    double? deltaTcLR,
    double? deltaAsymShift,
    double? decouplingPaHr,
    double? decouplingPwHr,
    double? bfdi,
    bool isStrydPower = false,
    double? fallbackNormKLeg,
    double? fallbackNormKVert,
    double? fallbackSefPct,
    double? fallbackDfPct,
    double? fallbackGctMs,
    double? fallbackTfMs,
    double? fallbackSpm,
    double? fallbackVrPct,
    double? fallbackReGap,
    double? fallbackOri,
    double fallbackAvgSpeedMs = 3.2,
  }) {
    final runningLaps =
        includedLapSummaries.where((l) => l.isRunningActiveLap).toList();
    if (runningLaps.isEmpty) {
      return computeHealthScores(
        profile: profile,
        runType: fallbackRunType,
        normKLeg: fallbackNormKLeg,
        normKVert: fallbackNormKVert,
        sefPct: fallbackSefPct,
        dfPct: fallbackDfPct,
        gctMs: fallbackGctMs,
        tfMs: fallbackTfMs,
        spm: fallbackSpm,
        vrPct: fallbackVrPct,
        reGap: fallbackReGap,
        ori: fallbackOri,
        bLPct: bLPct,
        deltaTcLR: deltaTcLR,
        deltaAsymShift: deltaAsymShift,
        decouplingPaHr: decouplingPaHr,
        decouplingPwHr: decouplingPwHr,
        bfdi: bfdi,
        avgSpeedMs: fallbackAvgSpeedMs,
        isStrydPower: isStrydPower,
      );
    }

    double springWeightSum = 0.0;
    double springWeightedScore = 0.0;
    double springWeightedAvail = 0.0;

    double econWeightSum = 0.0;
    double econWeightedScore = 0.0;
    double econWeightedAvail = 0.0;
    bool allEconCadenceOnly = true;

    for (final lap in runningLaps) {
      final tk = lap.activeRunningSec;
      final rt = lap.effectiveRunType ?? lap.autoDetectedRunType ?? fallbackRunType;

      final springLap = _computeSpringContinuous(
        profile: profile,
        runType: rt,
        avgSpeedMs: lap.avgSpeedMs,
        normKLeg: lap.avgMassNormalizedLegStiffness,
        normKVert: lap.avgMassNormalizedVerticalStiffness,
        gctMs: lap.avgStanceTimeMs,
        tfMs: lap.avgFlightTimeMs,
      );
      if (springLap.continuousScore != null) {
        springWeightSum += tk;
        springWeightedScore += tk * springLap.continuousScore!;
        springWeightedAvail += tk * springLap.availableWeightFraction;
      }

      final econLap = _computeEconomyContinuous(
        profile: profile,
        runType: rt,
        avgSpeedMs: lap.avgSpeedMs,
        vrPct: lap.avgVerticalRatioPercent,
        ori: lap.avgOverstridingRiskIndex,
        spm: lap.avgCadenceSpm,
        dfPct: lap.avgStepDutyFactorPercent,
        reGap: lap.avgRunningEffectiveness,
        isStrydPower: isStrydPower,
      );
      if (econLap.continuousScore != null) {
        econWeightSum += tk;
        econWeightedScore += tk * econLap.continuousScore!;
        econWeightedAvail += tk * econLap.availableWeightFraction;
        if (!econLap.isCadenceOnly) {
          allEconCadenceOnly = false;
        }
      }
    }

    final int? springScore = springWeightSum > 0.0
        ? (springWeightedScore / springWeightSum).round().clamp(20, 100)
        : null;
    final double springAvail = springWeightSum > 0.0
        ? (springWeightedAvail / springWeightSum).clamp(0.0, 1.0)
        : 0.0;
    final springDetail = PillarScoreDetail(
      score: springScore,
      availableWeightFraction: springAvail,
      scope: springScore == null
          ? PillarTelemetryScope.unavailable
          : (springAvail >= 0.999
              ? PillarTelemetryScope.full
              : PillarTelemetryScope.partialGeneric),
    );

    final int? econScore = econWeightSum > 0.0
        ? (econWeightedScore / econWeightSum).round().clamp(20, 100)
        : null;
    final double econAvail = econWeightSum > 0.0
        ? (econWeightedAvail / econWeightSum).clamp(0.0, 1.0)
        : 0.0;
    final PillarTelemetryScope econScope;
    if (econScore == null) {
      econScope = PillarTelemetryScope.unavailable;
    } else if (econAvail >= 0.999) {
      econScope = PillarTelemetryScope.full;
    } else if (allEconCadenceOnly) {
      econScope = PillarTelemetryScope.partialCadenceOnly;
    } else {
      econScope = PillarTelemetryScope.partialGeneric;
    }
    final economyDetail = PillarScoreDetail(
      score: econScore,
      availableWeightFraction: econAvail,
      scope: econScope,
    );

    final symmetryDetail = _buildSymmetryDetail(
      bLPct: bLPct,
      deltaTcLR: deltaTcLR,
      deltaAsymShift: deltaAsymShift,
    );
    final durabilityDetail = _buildDurabilityDetail(
      runType: fallbackRunType,
      decouplingPaHr: decouplingPaHr,
      decouplingPwHr: decouplingPwHr,
      bfdi: bfdi,
    );
    final overall = _computeOverallScore(
      springDetail,
      economyDetail,
      symmetryDetail,
      durabilityDetail,
    );

    return HealthPillarScores(
      overallScore: overall,
      springMassElasticity: springDetail.score,
      gaitPropulsionEconomy: economyDetail.score,
      bilateralSymmetry: symmetryDetail.score,
      cardiovascularNeuromuscularDurability: durabilityDetail.score,
      springDetail: springDetail,
      economyDetail: economyDetail,
      symmetryDetail: symmetryDetail,
      durabilityDetail: durabilityDetail,
    );
  }

  double? _scoreBand(double? value, DynamicTargetBand band) {
    if (value == null) return null;
    if (band.isLowerBetter && band.optimalMax != null && band.monitorMax != null) {
      return _scoreSubMetric(
        value: value,
        optMin: 0.0,
        optMax: band.optimalMax!,
        warnMin: 0.0,
        warnMax: band.monitorMax!,
        isLowerBetter: true,
      );
    }
    if (band.isHigherBetter && band.optimalMin != null && band.monitorMin != null) {
      return _scoreSubMetric(
        value: value,
        optMin: band.optimalMin!,
        optMax: band.optimalMin! * 2.0,
        warnMin: band.monitorMin!,
        warnMax: band.optimalMin! * 2.0,
        isHigherBetter: true,
      );
    }
    if (band.optimalMin != null && band.optimalMax != null) {
      return _scoreSubMetric(
        value: value,
        optMin: band.optimalMin!,
        optMax: band.optimalMax!,
        warnMin: band.monitorMin ?? band.optimalMin!,
        warnMax: band.monitorMax ?? band.optimalMax!,
      );
    }
    return null;
  }

  /// Continuous [20.0, 100.0] per-metric compliance score for a single lap [lap]
  /// evaluated against [profile] and [runType] (§16.4.3).
  double? scoreMetricValueForLap({
    required String metricKey,
    required SplitSummary lap,
    required RunnerProfile profile,
    required SessionRunType runType,
    bool isStrydPower = false,
  }) {
    final vLt = profile.thresholdSpeedMs > 0.1
        ? profile.thresholdSpeedMs
        : (1000.0 / 275.0);
    final coef = runType.coefficients;

    switch (metricKey) {
      case 'legStiffness':
        return _scoreBand(
          lap.avgLegStiffnessKNm,
          getLegStiffnessBand(profile, runType),
        );
      case 'verticalStiffness':
        return _scoreBand(
          lap.avgVerticalStiffnessKNm,
          getVerticalStiffnessBand(profile, runType),
        );
      case 'peakForce':
        return _scoreBand(
          lap.avgPeakForceBw,
          getPeakForceBwBand(runType),
        );
      case 'sef':
        return _scoreBand(
          lap.avgStanceElasticFractionPercent,
          getSefBand(runType),
        );
      case 'cadence':
        return _scoreBand(
          lap.avgCadenceSpm,
          getCadenceBand(lap.avgSpeedMs, profile, runType),
        );
      case 'gct':
        return _scoreBand(
          lap.avgStanceTimeMs,
          getGctBand(lap.avgSpeedMs, profile, runType),
        );
      case 'flightTime':
        return _scoreBand(
          lap.avgFlightTimeMs,
          getFlightTimeBand(runType),
        );
      case 'dutyFactor':
        return _scoreBand(
          lap.avgStepDutyFactorPercent,
          getDutyFactorBand(runType),
        );
      case 'stepLength':
        return _scoreBand(
          lap.avgStepLengthM,
          getStepLengthBand(lap.avgSpeedMs, profile, runType),
        );
      case 'verticalRatio':
        return _scoreBand(
          lap.avgVerticalRatioPercent,
          getVerticalRatioBand(runType),
        );
      case 'runningEffectiveness':
        return _scoreBand(
          lap.avgRunningEffectiveness,
          getReBand(runType, isStrydPower: isStrydPower),
        );
      case 'specificMechanicalCost':
        return _scoreBand(
          lap.avgSpecificMechanicalCostJPerKgPerM,
          getSpecificMechanicalCostBand(runType, isStrydPower: isStrydPower),
        );
      case 'pace':
        if (lap.avgSpeedMs <= 0.1) return null;
        return _scoreSubMetric(
          value: lap.avgSpeedMs,
          optMin: coef.ifMin * vLt,
          optMax: coef.ifMax * vLt,
          warnMin: (coef.ifMin - coef.deltaIfWarn) * vLt,
          warnMax: (coef.ifMax + coef.deltaIfWarn) * vLt,
        );
      case 'gap':
        final vGap = lap.avgGapSpeedMs > 0.1 ? lap.avgGapSpeedMs : lap.avgSpeedMs;
        if (vGap <= 0.1) return null;
        return _scoreSubMetric(
          value: vGap,
          optMin: coef.ifMin * vLt,
          optMax: coef.ifMax * vLt,
          warnMin: (coef.ifMin - coef.deltaIfWarn) * vLt,
          warnMax: (coef.ifMax + coef.deltaIfWarn) * vLt,
        );
      case 'heartRate':
        return _scoreBand(
          lap.avgHeartRateBpm,
          getHeartRateBand(profile, runType),
        );
      case 'power':
        return _scoreBand(
          lap.avgPowerWatts,
          getPowerBand(profile, runType, isStrydPower: isStrydPower),
        );
      default:
        return null;
    }
  }

  static const List<String> perLapKpiMetricKeys = [
    'legStiffness',
    'verticalStiffness',
    'peakForce',
    'sef',
    'cadence',
    'gct',
    'flightTime',
    'dutyFactor',
    'stepLength',
    'verticalRatio',
    'runningEffectiveness',
    'specificMechanicalCost',
    'pace',
    'gap',
    'heartRate',
    'power',
  ];

  /// Active-time-weighted per-lap compliance status zones across running laps R
  /// for all 16 intensity-dependent Tier 1 KPI cards (§16.4.3).
  Map<String, MetricStatusZone> computePerLapKpiStatusZones({
    required List<SplitSummary> includedLapSummaries,
    required RunnerProfile profile,
    required bool isStrydPower,
    SessionRunType fallbackRunType = SessionRunType.easyAerobic,
  }) {
    final runningLaps =
        includedLapSummaries.where((l) => l.isRunningActiveLap).toList();
    if (runningLaps.isEmpty) return const {};

    final zones = <String, MetricStatusZone>{};
    for (final key in perLapKpiMetricKeys) {
      double wSum = 0.0;
      double weightedSum = 0.0;
      for (final lap in runningLaps) {
        final rt =
            lap.effectiveRunType ?? lap.autoDetectedRunType ?? fallbackRunType;
        final score = scoreMetricValueForLap(
          metricKey: key,
          lap: lap,
          profile: profile,
          runType: rt,
          isStrydPower: isStrydPower,
        );
        if (score != null) {
          final tk = lap.activeRunningSec;
          wSum += tk;
          weightedSum += tk * score;
        }
      }
      if (wSum > 0.0) {
        final barS = weightedSum / wSum;
        if (barS >= 80.0) {
          zones[key] = MetricStatusZone.optimal;
        } else if (barS >= 55.0) {
          zones[key] = MetricStatusZone.monitor;
        } else {
          zones[key] = MetricStatusZone.actionNeeded;
        }
      }
    }
    return zones;
  }
}
