import 'dart:math' as math;

import '../models/detected_hardware.dart';
import '../models/propulsion_analysis.dart';
import '../models/runner_profile.dart';
import '../models/sample_point.dart';
import '../models/split_summary.dart';

/// Stateless pure-Dart engine computing the Sprint 15 grade-, speed-, and
/// anthropometry-compensated Hip-Driven vs. Leg-Driven running propulsion model
/// (§18.3). Strictly decoupled from Tier 1 Health Scores and Virtual Coach.
class PropulsionEngine {
  static const double minRunningSpeedMs = 1.80;
  static const int minRdSampleCount = 5;
  static const double rollingHalfWindowSec = 15.0;
  static const double steepSlopeThresholdPercent = 8.0;
  static const double minDriverContribution = 0.04;
  static const int minDrivers = 2;
  static const int maxDrivers = 3;

  static const double _weightBraking = 0.30;
  static const double _weightProjection = 0.25;
  static const double _weightStiffness = 0.20;
  static const double _weightStiffnessSteep = 0.07;
  static const double _weightStance = 0.15;
  static const double _weightEffectiveness = 0.10;
  static const double _logisticSlope = 1.40;

  const PropulsionEngine();

  /// Returns `true` iff [s] is an active running sample carrying every
  /// Running Dynamics input required by the 5-factor propulsion equations.
  static bool isCompleteRdSample(SamplePoint s) {
    return s.isRunningActive &&
        s.speedMs.isFinite &&
        s.speedMs >= minRunningSpeedMs &&
        _isPosFinite(s.stanceTimeMs) &&
        _isPosFinite(s.verticalOscillationMm) &&
        _isPosFinite(s.cadenceSpm) &&
        _isPosFinite(s.legStiffnessKNm) &&
        _isPosFinite(s.verticalRatioPercent) &&
        _isPosFinite(s.stepDutyFactorPercent) &&
        s.overstridingRiskIndex != null &&
        s.overstridingRiskIndex!.isFinite;
  }

  /// Resolves sensor eligibility and confidence tier strictly from RD presence
  /// and hardware placement metadata (§18.3.1). Never infers from Cadence alone.
  PropulsionConfidence resolveConfidence({
    required DetectedHardwareProfile hardware,
    required List<SamplePoint> samples,
  }) {
    if (hardware.streams.hasRunningDynamics &&
        (!hardware.streams.hasStanceTime ||
            !hardware.streams.hasVerticalOscillation)) {
      return PropulsionConfidence.unavailable;
    }

    final hasCompleteRdSample = samples.any(isCompleteRdSample);
    if (!hasCompleteRdSample) {
      return PropulsionConfidence.unavailable;
    }

    if (hardware.placementConfidence ==
            DetectedPlacementConfidence.assumedUnknownFallback ||
        hardware.inferredPlacementTier == SensorPlacementTier.tier4WristOnly ||
        hardware.inferredPlacementTier == null) {
      return PropulsionConfidence.estimatedWrist;
    }
    return PropulsionConfidence.high;
  }

  /// Evaluates the exact §18.3.2–§18.3.4 5-factor standardized logistic model
  /// for a single sample or lap aggregate. Returns `null` on ineligible inputs.
  PropulsionEstimate? evaluateUnit({
    required double speedMs,
    required double legLengthM,
    required double bodyMassKg,
    required double overstridingRiskIndex,
    required double verticalRatioPercent,
    required double verticalOscillationCm,
    required double legStiffnessKNm,
    required double stanceTimeMs,
    required double stepDutyFactorPercent,
    required double gradePercent,
    double? gradeAdjustedRunningEffectiveness,
    required bool isStrydPower,
    required PropulsionConfidence confidence,
    bool includeDrivers = true,
  }) {
    if (confidence == PropulsionConfidence.unavailable) return null;
    if (!speedMs.isFinite || speedMs < minRunningSpeedMs) return null;
    if (!legLengthM.isFinite || legLengthM <= 0.1) return null;
    if (!bodyMassKg.isFinite || bodyMassKg <= 10.0) return null;
    if (!overstridingRiskIndex.isFinite ||
        !_isPosFinite(verticalRatioPercent) ||
        !_isPosFinite(verticalOscillationCm) ||
        !_isPosFinite(legStiffnessKNm) ||
        !_isPosFinite(stanceTimeMs) ||
        !_isPosFinite(stepDutyFactorPercent)) {
      return null;
    }

    final g = gradePercent.isFinite ? gradePercent : 0.0;
    final gPos = math.max(0.0, math.min(g, 10.0) - 1.5);
    final isSteep = g.abs() > steepSlopeThresholdPercent;

    // Factor 1: Anterior Braking & Stride Compactness
    final oriEff = math.max(0.0, overstridingRiskIndex - (1.5 * gPos));
    final s1 = ((25.0 - oriEff) / 15.0).clamp(-2.0, 2.0).toDouble();

    // Factor 2: Horizontal-vs-Vertical Projection Economy
    final vrNeutral =
        (10.4 - (0.85 * speedMs) - (0.12 * gPos)).clamp(5.8, 9.5).toDouble();
    final sVr = (vrNeutral - verticalRatioPercent) / 1.2;
    final sVo = (10.0 - (verticalOscillationCm / legLengthM)) / 1.8;
    final s2 = ((0.70 * sVr) + (0.30 * sVo)).clamp(-2.0, 2.0).toDouble();

    // Factor 3: Mass-Normalized Leg Spring Stiffness Elasticity
    final normKLeg = legStiffnessKNm / bodyMassKg;
    final kNeutral =
        (0.085 + (0.010 * speedMs)).clamp(0.105, 0.145).toDouble() -
            (0.0025 * gPos);
    final s3 = ((normKLeg - kNeutral) / 0.022).clamp(-2.0, 2.0).toDouble();

    // Factor 4: Stance Crispness & Duty Factor
    final tcNeutral =
        (325.0 - (24.0 * speedMs)) * math.sqrt(legLengthM / 0.85) +
            12.0 +
            (3.0 * gPos);
    final dfNeutral =
        (85.5 - (3.0 * speedMs)).clamp(68.0, 79.0).toDouble() + (0.70 * gPos);
    final s4 = (0.60 * ((tcNeutral - stanceTimeMs) / 16.0) +
            0.40 * ((dfNeutral - stepDutyFactorPercent) / 4.5))
        .clamp(-2.0, 2.0)
        .toDouble();

    // Factor 5: Mechanical Propulsion Effectiveness (optional)
    final hasPower = gradeAdjustedRunningEffectiveness != null &&
        gradeAdjustedRunningEffectiveness.isFinite &&
        gradeAdjustedRunningEffectiveness > 0.1;
    double? s5;
    if (hasPower) {
      final reNeutral = isStrydPower ? 0.94 : 0.73;
      s5 = ((gradeAdjustedRunningEffectiveness - reNeutral) / 0.06)
          .clamp(-2.0, 2.0)
          .toDouble();
    }

    // Dynamic weight renormalization + Steep-Slope Guard
    const rawW1 = _weightBraking;
    const rawW2 = _weightProjection;
    final rawW3 = isSteep ? _weightStiffnessSteep : _weightStiffness;
    const rawW4 = _weightStance;
    final rawW5 = hasPower ? _weightEffectiveness : 0.0;
    final wSum = rawW1 + rawW2 + rawW3 + rawW4 + rawW5;

    final wHat1 = rawW1 / wSum;
    final wHat2 = rawW2 / wSum;
    final wHat3 = rawW3 / wSum;
    final wHat4 = rawW4 / wSum;
    final wHat5 = rawW5 / wSum;

    final c1 = wHat1 * s1;
    final c2 = wHat2 * s2;
    final c3 = wHat3 * s3;
    final c4 = wHat4 * s4;
    final c5 = hasPower ? (wHat5 * s5!) : 0.0;

    final zHip = (c1 + c2 + c3 + c4 + c5).clamp(-2.0, 2.0).toDouble();
    final hipPct = (100.0 / (1.0 + math.exp(-_logisticSlope * zHip)))
        .clamp(5.0, 95.0)
        .toDouble();
    final legPct = 100.0 - hipPct;

    final effectiveWeights = Map<PropulsionFactor, double>.unmodifiable({
      PropulsionFactor.brakingCompactness: wHat1,
      PropulsionFactor.horizontalProjection: wHat2,
      PropulsionFactor.legStiffness: wHat3,
      PropulsionFactor.stanceCrispness: wHat4,
      PropulsionFactor.propulsionEffectiveness: wHat5,
    });

    final topDrivers = includeDrivers
        ? _rankTopDrivers([
            PropulsionDriver(
              factor: PropulsionFactor.brakingCompactness,
              direction:
                  c1 > 0.0 ? PropulsionDirection.hip : PropulsionDirection.leg,
              signedContribution: c1,
              observedValue: overstridingRiskIndex,
            ),
            PropulsionDriver(
              factor: PropulsionFactor.horizontalProjection,
              direction:
                  c2 > 0.0 ? PropulsionDirection.hip : PropulsionDirection.leg,
              signedContribution: c2,
              observedValue: verticalRatioPercent,
            ),
            PropulsionDriver(
              factor: PropulsionFactor.legStiffness,
              direction:
                  c3 > 0.0 ? PropulsionDirection.hip : PropulsionDirection.leg,
              signedContribution: c3,
              observedValue: legStiffnessKNm,
            ),
            PropulsionDriver(
              factor: PropulsionFactor.stanceCrispness,
              direction:
                  c4 > 0.0 ? PropulsionDirection.hip : PropulsionDirection.leg,
              signedContribution: c4,
              observedValue: stanceTimeMs,
            ),
            if (hasPower)
              PropulsionDriver(
                factor: PropulsionFactor.propulsionEffectiveness,
                direction: c5 > 0.0
                    ? PropulsionDirection.hip
                    : PropulsionDirection.leg,
                signedContribution: c5,
                observedValue: gradeAdjustedRunningEffectiveness,
              ),
          ])
        : const <PropulsionDriver>[];

    return PropulsionEstimate(
      hipDrivePercent: hipPct,
      legDrivePercent: legPct,
      logOddsZ: zHip,
      patternBias: PropulsionPatternBias.fromHipPercent(hipPct),
      confidence: confidence,
      hasPowerFactor: hasPower,
      isSteepSlopeContext: isSteep,
      topDrivers: topDrivers,
      effectiveWeights: effectiveWeights,
    );
  }

  /// Evaluates a single lap's [SplitSummary] strictly from its active running
  /// aggregates when `activeRdSampleCount >= 5` (§18.3.3).
  PropulsionEstimate? evaluateSplitSummary({
    required SplitSummary split,
    required RunnerProfile profile,
    required bool isStrydPower,
    required bool hasValidElevationStream,
    required PropulsionConfidence confidence,
  }) {
    if (confidence == PropulsionConfidence.unavailable ||
        !split.isRunningActiveLap ||
        split.activeRdSampleCount < minRdSampleCount) {
      return null;
    }

    final ori = split.avgOverstridingRiskIndex;
    final vr = split.avgVerticalRatioPercent;
    final voCm = split.avgVerticalOscillationCm;
    final kLeg = split.avgLegStiffnessKNm;
    final gct = split.avgStanceTimeMs;
    final df = split.avgStepDutyFactorPercent;
    if (ori == null ||
        vr == null ||
        voCm == null ||
        kLeg == null ||
        gct == null ||
        df == null) {
      return null;
    }

    return evaluateUnit(
      speedMs: split.avgSpeedMs,
      legLengthM: profile.effectiveLegLengthM,
      bodyMassKg: profile.weightKg,
      overstridingRiskIndex: ori,
      verticalRatioPercent: vr,
      verticalOscillationCm: voCm,
      legStiffnessKNm: kLeg,
      stanceTimeMs: gct,
      stepDutyFactorPercent: df,
      gradePercent: hasValidElevationStream ? split.avgGradePercent : 0.0,
      gradeAdjustedRunningEffectiveness: split.avgRunningEffectiveness,
      isStrydPower: isStrydPower,
      confidence: confidence,
      includeDrivers: true,
    );
  }

  /// Computes the active-time-weighted session propulsion split across
  /// included laps having non-null [SplitSummary.propulsion] (§18.3.3).
  SessionPropulsionSummary? summarizeSession({
    required List<SplitSummary> includedLapSummaries,
    required PropulsionConfidence confidence,
    required int validRollingSampleCount,
  }) {
    if (confidence == PropulsionConfidence.unavailable) return null;

    double weightedHipSum = 0.0;
    double weightSum = 0.0;
    int evaluatedCount = 0;
    bool anyPower = false;

    for (final lap in includedLapSummaries) {
      final est = lap.propulsion;
      if (est == null) continue;
      final weight =
          lap.activeRunningSec > 0.0 ? lap.activeRunningSec : lap.durationSec;
      if (weight <= 0.0) continue;
      weightedHipSum += weight * est.hipDrivePercent;
      weightSum += weight;
      evaluatedCount++;
      if (est.hasPowerFactor) anyPower = true;
    }

    if (evaluatedCount == 0 || weightSum <= 0.0) return null;

    final meanHip = (weightedHipSum / weightSum).clamp(5.0, 95.0).toDouble();
    return SessionPropulsionSummary(
      hipDrivePercent: meanHip,
      legDrivePercent: 100.0 - meanHip,
      patternBias: PropulsionPatternBias.fromHipPercent(meanHip),
      confidence: confidence,
      evaluatedLapCount: evaluatedCount,
      totalIncludedLapCount: includedLapSummaries.length,
      hasPowerFactor: anyPower,
      validRollingSampleCount: validRollingSampleCount,
    );
  }

  /// Single $O(N)$ pass attaching `rawHipDrivePercent` and 30-second
  /// `segmentId`-clamped rolling `smoothedHipDrivePercent` onto [samples]
  /// without mutating any existing sample field (§18.3.5).
  ({List<SamplePoint> samples, int validRollingCount}) annotateSamplePropulsion({
    required List<SamplePoint> samples,
    required RunnerProfile profile,
    required bool isStrydPower,
    required bool hasValidElevationStream,
    required PropulsionConfidence confidence,
  }) {
    final n = samples.length;
    if (n == 0 || confidence == PropulsionConfidence.unavailable) {
      return (samples: samples, validRollingCount: 0);
    }

    final rawValues = List<double?>.filled(n, null);
    final legLengthM = profile.effectiveLegLengthM;
    final bodyMassKg = profile.weightKg;

    for (int i = 0; i < n; i++) {
      final s = samples[i];
      if (!isCompleteRdSample(s)) continue;
      final voCm = s.verticalOscillationCm;
      if (voCm == null) continue;
      final est = evaluateUnit(
        speedMs: s.speedMs,
        legLengthM: legLengthM,
        bodyMassKg: bodyMassKg,
        overstridingRiskIndex: s.overstridingRiskIndex!,
        verticalRatioPercent: s.verticalRatioPercent!,
        verticalOscillationCm: voCm,
        legStiffnessKNm: s.legStiffnessKNm!,
        stanceTimeMs: s.stanceTimeMs!,
        stepDutyFactorPercent: s.stepDutyFactorPercent!,
        gradePercent: hasValidElevationStream ? s.gradePercent : 0.0,
        gradeAdjustedRunningEffectiveness: s.gradeAdjustedRunningEffectiveness,
        isStrydPower: isStrydPower,
        confidence: confidence,
        includeDrivers: false,
      );
      if (est != null) {
        rawValues[i] = est.hipDrivePercent;
      }
    }

    final smoothedValues =
        _applyBlockClampedRolling30s(samples, rawValues);
    int validRollingCount = 0;
    final out = List<SamplePoint>.generate(
      n,
      (i) {
        final sm = smoothedValues[i];
        if (sm != null && samples[i].isRunningActive) {
          validRollingCount++;
        }
        return samples[i].copyWith(
          rawHipDrivePercent: rawValues[i],
          smoothedHipDrivePercent: sm,
        );
      },
      growable: false,
    );
    return (samples: out, validRollingCount: validRollingCount);
  }

  List<double?> _applyBlockClampedRolling30s(
    List<SamplePoint> samples,
    List<double?> rawValues,
  ) {
    final n = samples.length;
    final blockStarts = List<int>.filled(n, 0);
    final blockEnds = List<int>.filled(n, n - 1);
    int bStart = 0;
    for (int i = 1; i <= n; i++) {
      if (i == n || samples[i].segmentId != samples[bStart].segmentId) {
        final bEnd = i - 1;
        for (int k = bStart; k <= bEnd; k++) {
          blockStarts[k] = bStart;
          blockEnds[k] = bEnd;
        }
        bStart = i;
      }
    }

    final smoothed = List<double?>.filled(n, null);
    for (int i = 0; i < n; i++) {
      if (rawValues[i] == null) continue;
      final bLo = blockStarts[i];
      final bHi = blockEnds[i];
      final tI = samples[i].elapsedSec;

      double sum = 0.0;
      int count = 0;

      for (int k = i; k >= bLo; k--) {
        if ((tI - samples[k].elapsedSec) > rollingHalfWindowSec) break;
        final v = rawValues[k];
        if (v != null) {
          sum += v;
          count++;
        }
      }
      for (int k = i + 1; k <= bHi; k++) {
        if ((samples[k].elapsedSec - tI) > rollingHalfWindowSec) break;
        final v = rawValues[k];
        if (v != null) {
          sum += v;
          count++;
        }
      }

      if (count >= minRdSampleCount) {
        smoothed[i] = (sum / count).clamp(5.0, 95.0).toDouble();
      }
    }
    return smoothed;
  }

  List<PropulsionDriver> _rankTopDrivers(List<PropulsionDriver> candidates) {
    final sorted = List<PropulsionDriver>.from(candidates)
      ..sort((a, b) {
        final magCmp = b.magnitude.compareTo(a.magnitude);
        if (magCmp != 0) return magCmp;
        return a.factor.index.compareTo(b.factor.index);
      });

    final qualifying =
        sorted.where((d) => d.magnitude >= minDriverContribution).toList();
    if (qualifying.length >= minDrivers) {
      return List.unmodifiable(qualifying.take(maxDrivers));
    }
    return List.unmodifiable(sorted.take(minDrivers));
  }

  static bool _isPosFinite(double? v) => v != null && v.isFinite && v > 0.0;
}
