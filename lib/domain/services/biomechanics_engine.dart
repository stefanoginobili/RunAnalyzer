import 'dart:math' as math;

import '../models/runner_profile.dart';
import '../models/sample_point.dart';
import '../models/session_run_type.dart';
import 'signal_cleaner.dart';

class BiomechanicsEngine {
  static const double g0 = 9.80665; // Standard gravity m/s^2

  const BiomechanicsEngine();

  /// Minetti (2002) Grade Cost Factor C_r(i) / 3.6 clamped to [-30%, +30%].
  static double computeGradeCostFactor(double gradePercent) {
    final iClamped = (gradePercent / 100.0).clamp(-0.30, 0.30);
    final cr = 155.4 * math.pow(iClamped, 5) -
        30.4 * math.pow(iClamped, 4) -
        43.3 * math.pow(iClamped, 3) +
        46.3 * math.pow(iClamped, 2) +
        19.5 * iClamped +
        3.6;
    return cr / 3.6;
  }

  /// Minetti (2002) Grade-Adjusted Speed (m/s).
  static double computeGapSpeed(double speedMs, double gradePercent) {
    return speedMs * computeGradeCostFactor(gradePercent);
  }

  SamplePoint computeSamplePoint({
    required CleanedRecordData cleaned,
    required RunnerProfile profile,
    SessionRunType runType = SessionRunType.easyAerobic,
    SamplePoint? previousSample,
    double? rawDistanceM,
    double? rawElapsedSec,
    int lapIndex = 1,
    int segmentId = 1,
  }) {
    final m = profile.weightKg;
    final statureM = profile.heightM;
    final legLengthM = profile.effectiveLegLengthM;

    final v = cleaned.speedMs;
    final paceSec = cleaned.paceSecPerKm;
    final spm = cleaned.cadenceSpm;
    final gctMs = cleaned.stanceTimeMs;
    final gctBal = cleaned.stanceTimeBalancePercent;
    final voMm = cleaned.verticalOscillationMm;
    final stepLenMm = cleaned.stepLengthMm;
    final pwr = cleaned.powerWatts;
    final hr = cleaned.heartRateBpm;
    final gradePct = cleaned.gradePercent;

    // 1. Minetti Metabolic Cost of Transport & GAP
    final gcf = computeGradeCostFactor(gradePct);
    final gapSpeed = v * gcf;
    final gapPaceSec = gapSpeed > 0.1 ? 1000.0 / gapSpeed : 0.0;

    // 2. Temporal Gait (Step Period, Flight Time, Duty Factor)
    double? stepPeriodMs;
    double? flightTimeMs;
    double? acr;
    double? stepDutyFactorPct;
    double? strideDutyFactor;

    if (spm != null && spm > 0) {
      stepPeriodMs = 60000.0 / spm;
      if (gctMs != null) {
        flightTimeMs = math.max(0.0, stepPeriodMs - gctMs);
        if (gctMs > 0) {
          acr = flightTimeMs / gctMs;
          stepDutyFactorPct = (gctMs / (gctMs + flightTimeMs)) * 100.0;
          strideDutyFactor = gctMs / (2.0 * (gctMs + flightTimeMs));
        }
      }
    }

    // 3. Symmetry & Balance
    double? rightBal;
    double? deltaTcLR;
    double? aiGct;
    if (gctBal != null) {
      rightBal = 100.0 - gctBal;
      if (gctMs != null) {
        deltaTcLR = 2.0 * gctMs * (gctBal - 50.0).abs() / 100.0;
      }
      aiGct = 2.0 * (gctBal - 50.0);
    }

    // 4. Spatial & Stature-Normalized Step Length
    double? effectiveStepLenMm = stepLenMm;
    if (effectiveStepLenMm == null && spm != null && spm > 0 && v > 0) {
      // Fallback: L_step = (60 * v) / SPM
      effectiveStepLenMm = ((60.0 * v) / spm) * 1000.0;
    }
    double? normStepH;
    double? normStepL0;
    if (effectiveStepLenMm != null) {
      final stepLenM = effectiveStepLenMm / 1000.0;
      if (statureM > 0) normStepH = stepLenM / statureM;
      if (legLengthM > 0) normStepL0 = stepLenM / legLengthM;
    }

    // Vertical Ratio
    double? vrPct = cleaned.verticalRatioPercent;
    if (vrPct == null && voMm != null && effectiveStepLenMm != null && effectiveStepLenMm > 0) {
      vrPct = (voMm / effectiveStepLenMm) * 100.0;
    }

    // 5. Morin (2005) Sine-Wave Spring-Mass Model
    double? fMaxN;
    double? fMaxBw;
    double? deltaYStanceM;
    double? deltaLM;
    double? kVert;
    double? normKVert;
    double? kLeg;
    double? normKLeg;
    double? kVertSensor;

    if (gctMs != null && flightTimeMs != null && gctMs > 0 && m > 0) {
      final tcSec = gctMs / 1000.0;
      final tfSec = flightTimeMs / 1000.0;

      // F_max = m * g0 * (pi / 2) * (tf / tc + 1)
      fMaxN = m * g0 * (math.pi / 2.0) * ((tfSec / tcSec) + 1.0);
      fMaxBw = (math.pi / 2.0) * ((tfSec / tcSec) + 1.0);

      // Δy_stance = (F_max * tc^2) / (m * pi^2) - (g0 * tc^2) / 8
      deltaYStanceM = (fMaxN * tcSec * tcSec) / (m * math.pi * math.pi) - (g0 * tcSec * tcSec) / 8.0;

      if (deltaYStanceM > 0.001) {
        // k_vert = F_max / (1000 * Δy_stance) [kN/m]
        kVert = fMaxN / (1000.0 * deltaYStanceM);
        normKVert = kVert / m; // [kN/m/kg]
      }

      // ΔL = legLengthM - sqrt(legLengthM^2 - (v * tc / 2)^2) + Δy_stance
      final xBrake = (v * tcSec) / 2.0;
      final clampedBrake = math.min(xBrake, 0.95 * legLengthM);
      final legRadicand = math.max(0.0, (legLengthM * legLengthM) - (clampedBrake * clampedBrake));
      deltaLM = legLengthM - math.sqrt(legRadicand) + deltaYStanceM;

      if (deltaLM > 0.001) {
        // k_leg = F_max / (1000 * ΔL) [kN/m]
        kLeg = fMaxN / (1000.0 * deltaLM);
        normKLeg = kLeg / m; // [kN/m/kg]
      }

      // Sensor-derived vertical stiffness
      if (voMm != null) {
        final voM = voMm / 1000.0;
        final deltaYStanceSensor = math.max(0.015, voM - (g0 * tfSec * tfSec) / 8.0);
        kVertSensor = fMaxN / (1000.0 * deltaYStanceSensor);
      }
    }

    // 6. Running Effectiveness & Mechanical Cost
    double? re;
    double? reGap;
    double? cMech;
    if (pwr != null && pwr > 0 && m > 0) {
      re = (m * v) / pwr;
      reGap = (m * gapSpeed) / pwr;
      cMech = pwr / (m * math.max(0.1, v));
    }

    // 7. Advanced / "Unheard-Of" Metrics
    double? sefPct;
    if (voMm != null && flightTimeMs != null && voMm > 0) {
      final voM = voMm / 1000.0;
      final tfSec = flightTimeMs / 1000.0;
      final deltaYFlight = (g0 * tfSec * tfSec) / 8.0;
      sefPct = ((voM - deltaYFlight) / voM * 100.0).clamp(0.0, 100.0);
    }

    double? per;
    if (vrPct != null && vrPct > 0) {
      per = 50.0 / vrPct;
    }

    double? kLegDim;
    if (kLeg != null && m > 0 && legLengthM > 0) {
      // K_leg_tilde = (k_leg * 1000 * legLengthM) / (m * g0)
      kLegDim = (kLeg * 1000.0 * legLengthM) / (m * g0);
    }

    // Cadence-to-Stride & Calibrated Overstriding Risk Index (ORI) (§5.3.4 & §5.3.7)
    final alphaL0 = legLengthM > 0 ? math.sqrt(0.85 / legLengthM) : 1.0;
    final dSpmRt = runType.coefficients.cadenceShiftSpm;
    final refCadence = (152.0 + (6.5 * v)) * alphaL0 + dSpmRt;

    double? rStance;
    double? ori;
    if (gctMs != null && legLengthM > 0) {
      rStance = (v * (gctMs / 1000.0)) / legLengthM;
    }

    if (spm != null && effectiveStepLenMm != null && stepDutyFactorPct != null && legLengthM > 0) {
      final stepLenRatio = (effectiveStepLenMm / 1000.0) / legLengthM;
      final zCad = math.max(0.0, (refCadence - spm) / 15.0);
      final zStep = math.max(0.0, (stepLenRatio - (0.58 + 0.22 * v)) / 0.30);

      final dfMaxTarget = runType.coefficients.dfOptMax;
      final dfRef = dfMaxTarget + 6.0 - (2.0 * v);
      final zDf = math.max(0.0, (stepDutyFactorPct - dfRef) / 10.0);

      ori = math.min(100.0, 100.0 * (0.45 * zCad + 0.35 * zStep + 0.20 * zDf));
    }

    // 8. Efficiency Factors
    double? efGap;
    double? efPwr;
    if (hr != null && hr > 0) {
      efGap = (gapSpeed * 60.0) / hr; // meters/heartbeat
      if (pwr != null) {
        efPwr = pwr / hr; // W/bpm
      }
    }

    return SamplePoint(
      index: cleaned.index,
      lapIndex: lapIndex,
      segmentId: segmentId,
      timestamp: cleaned.timestamp,
      elapsedSec: cleaned.elapsedSec,
      rawElapsedSec: rawElapsedSec ?? cleaned.elapsedSec,
      distanceM: cleaned.distanceM,
      rawDistanceM: rawDistanceM ?? cleaned.distanceM,
      speedMs: v,
      paceSecPerKm: paceSec,
      altitudeM: cleaned.altitudeM,
      gradePercent: gradePct,
      latitudeDeg: cleaned.latitudeDeg,
      longitudeDeg: cleaned.longitudeDeg,
      isGpsValid: cleaned.isGpsValid,
      isGpsTrackBreak: cleaned.isGpsTrackBreak,
      heartRateBpm: hr,
      cadenceSpm: spm,
      powerWatts: pwr,
      verticalOscillationMm: voMm,
      stanceTimeMs: gctMs,
      flightTimeMs: flightTimeMs,
      stepPeriodMs: stepPeriodMs,
      aerialToContactRatio: acr,
      stepDutyFactorPercent: stepDutyFactorPct,
      strideDutyFactor: strideDutyFactor,
      stanceTimeBalancePercent: gctBal,
      rightStanceTimeBalancePercent: rightBal,
      contactTimeAsymmetryMs: deltaTcLR,
      asymmetryIndexPercent: aiGct,
      stepLengthMm: effectiveStepLenMm,
      heightNormalizedStepLength: normStepH,
      legNormalizedStepLength: normStepL0,
      verticalRatioPercent: vrPct,
      peakForceN: fMaxN,
      peakForceBw: fMaxBw,
      stanceCoMDisplacementM: deltaYStanceM,
      legCompressionM: deltaLM,
      verticalStiffnessKNm: kVert,
      massNormalizedVerticalStiffness: normKVert,
      legStiffnessKNm: kLeg,
      massNormalizedLegStiffness: normKLeg,
      sensorVerticalStiffnessKNm: kVertSensor,
      gradeCostFactor: gcf,
      gapSpeedMs: gapSpeed,
      gapPaceSecPerKm: gapPaceSec,
      runningEffectiveness: re,
      gradeAdjustedRunningEffectiveness: reGap,
      specificMechanicalCostJPerKgPerM: cMech,
      stanceElasticFractionPercent: sefPct,
      propulsionEfficiencyRatio: per,
      dimensionlessLegStiffness: kLegDim,
      referenceCadenceSpm: refCadence,
      stanceExcursionRatio: rStance,
      overstridingRiskIndex: ori,
      efficiencyFactorGap: efGap,
      efficiencyFactorPower: efPwr,
      isValidSample: cleaned.isValidSample,
      isRunningActive: cleaned.isRunningActive,
      isSteadyCardioValid: cleaned.isSteadyCardioValid,
    );
  }
}
