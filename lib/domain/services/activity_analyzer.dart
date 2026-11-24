import 'dart:math' as math;

import '../models/analyzed_activity.dart';
import '../models/app_locale.dart';
import '../models/raw_fit_activity.dart';
import '../models/runner_profile.dart';
import '../models/sample_point.dart';
import '../models/session_run_type.dart';
import 'biomechanics_engine.dart';
import 'durability_engine.dart';
import 'run_type_detector.dart';
import 'signal_cleaner.dart';
import 'split_calculator.dart';
import 'threshold_evaluator.dart';
import 'virtual_coach.dart';

class ActivityAnalyzer {
  final SignalCleaner _signalCleaner;
  final BiomechanicsEngine _biomechanicsEngine;
  final DurabilityEngine _durabilityEngine;
  final SplitCalculator _splitCalculator;
  final ThresholdEvaluator _thresholdEvaluator;
  final VirtualCoach _virtualCoach;
  final RunTypeDetector _runTypeDetector;

  const ActivityAnalyzer({
    SignalCleaner signalCleaner = const SignalCleaner(),
    BiomechanicsEngine biomechanicsEngine = const BiomechanicsEngine(),
    DurabilityEngine durabilityEngine = const DurabilityEngine(),
    SplitCalculator splitCalculator = const SplitCalculator(),
    ThresholdEvaluator thresholdEvaluator = const ThresholdEvaluator(),
    VirtualCoach virtualCoach = const VirtualCoach(),
    RunTypeDetector runTypeDetector = const RunTypeDetector(),
  })  : _signalCleaner = signalCleaner,
        _biomechanicsEngine = biomechanicsEngine,
        _durabilityEngine = durabilityEngine,
        _splitCalculator = splitCalculator,
        _thresholdEvaluator = thresholdEvaluator,
        _virtualCoach = virtualCoach,
        _runTypeDetector = runTypeDetector;

  AnalyzedActivity analyze(
    RawFitActivity rawActivity,
    RunnerProfile profile, {
    SessionRunType? manualRunType,
    AppLocale locale = AppLocale.en,
  }) {
    final cleaned = _signalCleaner.cleanRecords(rawActivity.records);

    // Preliminary pass with default/fallback run type to detect actual run type
    final prelimSamples = <SamplePoint>[];
    SamplePoint? prevP;
    for (final c in cleaned) {
      final s = _biomechanicsEngine.computeSamplePoint(
        cleaned: c,
        profile: profile,
        runType: manualRunType ?? SessionRunType.easyAerobic,
        previousSample: prevP,
      );
      prelimSamples.add(s);
      prevP = s;
    }
    final prelimActive = prelimSamples.where((s) => s.isRunningActive).toList();
    final prelimLaps = _splitCalculator.computeGarminLaps(prelimSamples, rawActivity.laps);

    final autoDetectedRunType = _runTypeDetector.detectDefaultRunType(
      raw: rawActivity,
      activeSamples: prelimActive,
      laps: prelimLaps,
      profile: profile,
    );
    final activeRunType = manualRunType ?? autoDetectedRunType;
    final isManualOverride = manualRunType != null;

    // Full pass with calibrated activeRunType
    final initialSamples = <SamplePoint>[];
    SamplePoint? prev;
    for (final c in cleaned) {
      final s = _biomechanicsEngine.computeSamplePoint(
        cleaned: c,
        profile: profile,
        runType: activeRunType,
        previousSample: prev,
      );
      initialSamples.add(s);
      prev = s;
    }

    // Apply rolling averages (15s for primary streams, 30s for derived ratio streams)
    final samples = _applyRollingAverages(initialSamples);
    final active = samples.where((s) => s.isRunningActive).toList();

    // Splits
    final autoSplits = _splitCalculator.computeAutoKmSplits(samples);
    final garminLaps = _splitCalculator.computeGarminLaps(samples, rawActivity.laps);

    // Durability & Decoupling
    final steady = samples.where((s) => s.isSteadyCardioValid).toList();
    final decoupling = _durabilityEngine.computeAerobicDecoupling(steady);
    final fatigueDrift = _durabilityEngine.computeBiomechanicalFatigueDrift(samples);
    final paceBuckets = _durabilityEngine.computePaceBuckets(active);

    // Run-wide active aggregates
    final totalDist = active.isNotEmpty ? active.last.distanceM : 0.0;
    final totalElapsed = samples.isNotEmpty ? samples.last.elapsedSec : 0.0;
    final totalActiveSec = active.length.toDouble();

    final avgSpeed = _mean(active.map((s) => s.speedMs)) ?? 0.0;
    final avgPaceSec = avgSpeed > 0.1 ? 1000.0 / avgSpeed : 0.0;
    final avgGapSpeed = _mean(active.map((s) => s.gapSpeedMs)) ?? avgSpeed;
    final avgGapPaceSec = avgGapSpeed > 0.1 ? 1000.0 / avgGapSpeed : 0.0;

    // NGP: 30s rolling GAP raised to 4th power
    final ngpSpeed = _computeNgp(active);

    // Elevation gain / loss
    double gain = 0.0;
    double loss = 0.0;
    for (int i = 1; i < active.length; i++) {
      final dz = active[i].altitudeM - active[i - 1].altitudeM;
      if (dz > 0) gain += dz;
      if (dz < 0) loss += dz.abs();
    }

    final totalDistKm = totalDist / 1000.0;
    final isHillyCourse = totalDistKm > 1.0 ? (gain / totalDistKm >= 8.0) : false;

    final avgHr = _mean(active.map((s) => s.heartRateBpm));
    final maxHr = _max(active.map((s) => s.heartRateBpm));

    final avgPwr = _mean(active.map((s) => s.powerWatts));
    final maxPwr = _max(active.map((s) => s.powerWatts));
    final normPwr = rawActivity.session?.normalizedPowerWatts;

    final avgCad = _mean(active.map((s) => s.cadenceSpm));
    final maxCad = _max(active.map((s) => s.cadenceSpm));

    final avgStepLenM = (_mean(active.map((s) => s.stepLengthMm)) ?? 0.0) / 1000.0;
    final avgVoCm = (_mean(active.map((s) => s.verticalOscillationMm)) ?? 0.0) / 10.0;
    final avgVr = _mean(active.map((s) => s.verticalRatioPercent));

    final avgGct = _mean(active.map((s) => s.stanceTimeMs));
    final avgTf = _mean(active.map((s) => s.flightTimeMs));
    final avgDf = _mean(active.map((s) => s.stepDutyFactorPercent));
    final avgStrideDf = _mean(active.map((s) => s.strideDutyFactor));

    final avgGctBal = _mean(active.map((s) => s.stanceTimeBalancePercent));
    final avgDeltaTcLR = _mean(active.map((s) => s.contactTimeAsymmetryMs));

    final avgFMaxN = _mean(active.map((s) => s.peakForceN));
    final avgFMaxBw = _mean(active.map((s) => s.peakForceBw));
    final avgKVert = _mean(active.map((s) => s.verticalStiffnessKNm));
    final avgNormKVert = _mean(active.map((s) => s.massNormalizedVerticalStiffness));
    final avgKLeg = _mean(active.map((s) => s.legStiffnessKNm));
    final avgNormKLeg = _mean(active.map((s) => s.massNormalizedLegStiffness));
    final avgKVertSensor = _mean(active.map((s) => s.sensorVerticalStiffnessKNm));

    final avgRe = _mean(active.map((s) => s.runningEffectiveness));
    final avgReGap = _mean(active.map((s) => s.gradeAdjustedRunningEffectiveness));
    final avgCMech = _mean(active.map((s) => s.specificMechanicalCostJPerKgPerM));
    final avgSef = _mean(active.map((s) => s.stanceElasticFractionPercent));
    final avgPer = _mean(active.map((s) => s.propulsionEfficiencyRatio));
    final avgKLegDim = _mean(active.map((s) => s.dimensionlessLegStiffness));
    final avgOri = _mean(active.map((s) => s.overstridingRiskIndex));

    final isStryd = profile.sensorTier == SensorPlacementTier.tier3Footpod;

    // Health Pillar Scores (calibrated to profile + activeRunType)
    final healthScores = _thresholdEvaluator.computeHealthScores(
      profile: profile,
      runType: activeRunType,
      normKLeg: avgNormKLeg,
      normKVert: avgNormKVert,
      sefPct: avgSef,
      dfPct: avgDf,
      gctMs: avgGct,
      tfMs: avgTf,
      spm: avgCad,
      vrPct: avgVr,
      reGap: avgReGap,
      ori: avgOri,
      bLPct: avgGctBal,
      deltaTcLR: avgDeltaTcLR,
      deltaAsymShift: fatigueDrift.deltaAsymmetryShift,
      decouplingPaHr: decoupling.paHrPercent,
      decouplingPwHr: decoupling.pwHrPercent,
      bfdi: fatigueDrift.bfdi,
      avgSpeedMs: avgSpeed,
      isStrydPower: isStryd,
    );

    // Coaching Strengths & 3-Layer Prescriptions
    final strengths = _virtualCoach.evaluateStrengths(
      profile: profile,
      runType: activeRunType,
      locale: locale,
      bLPct: avgGctBal,
      normKLeg: avgNormKLeg,
      decouplingPaHr: decoupling.paHrPercent,
      ori: avgOri,
      vrPct: avgVr,
      reGap: avgReGap,
      isStrydPower: isStryd,
    );

    final l0 = profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;
    final refSpm = (152.0 + (6.5 * avgSpeed)) * math.sqrt(0.85 / l0) + activeRunType.coefficients.cadenceShiftSpm;
    final prescriptions = _virtualCoach.evaluateRules(
      profile: profile,
      runType: activeRunType,
      locale: locale,
      isHillyCourse: isHillyCourse,
      ori: avgOri,
      spm: avgCad,
      refSpm: refSpm,
      gctMs: avgGct,
      vrPct: avgVr,
      voCm: avgVoCm > 0.0 ? avgVoCm : null,
      normKLeg: avgNormKLeg,
      deltaKLegPct: fatigueDrift.deltaKLegPct,
      bLPct: avgGctBal,
      deltaTcLR: avgDeltaTcLR,
      deltaAsymShift: fatigueDrift.deltaAsymmetryShift,
      decouplingPaHr: decoupling.paHrPercent,
      decouplingPwHr: decoupling.pwHrPercent,
    );

    return AnalyzedActivity(
      rawActivity: rawActivity,
      profile: profile,
      sessionRunType: activeRunType,
      autoDetectedRunType: autoDetectedRunType,
      isRunTypeManualOverride: isManualOverride,
      samples: samples,
      autoKmSplits: autoSplits,
      garminLaps: garminLaps,
      healthScores: healthScores,
      coachingStrengths: strengths,
      coachingPrescriptions: prescriptions,
      paceBuckets: paceBuckets,
      totalDistanceM: totalDist,
      totalElapsedSec: totalElapsed,
      totalActiveSec: totalActiveSec,
      avgSpeedMs: avgSpeed,
      avgPaceSecPerKm: avgPaceSec,
      avgGapSpeedMs: avgGapSpeed,
      avgGapPaceSecPerKm: avgGapPaceSec,
      normalizedGradedSpeedMs: ngpSpeed,
      elevationGainM: gain,
      elevationLossM: loss,
      avgHeartRateBpm: avgHr,
      maxHeartRateBpm: maxHr,
      avgPowerWatts: avgPwr,
      maxPowerWatts: maxPwr,
      normalizedPowerWatts: normPwr,
      avgCadenceSpm: avgCad,
      maxCadenceSpm: maxCad,
      avgStepLengthM: avgStepLenM > 0.0 ? avgStepLenM : null,
      avgVerticalOscillationCm: avgVoCm > 0.0 ? avgVoCm : null,
      avgVerticalRatioPercent: avgVr,
      avgStanceTimeMs: avgGct,
      avgFlightTimeMs: avgTf,
      avgStepDutyFactorPercent: avgDf,
      avgStrideDutyFactor: avgStrideDf,
      avgStanceTimeBalancePercent: avgGctBal,
      avgContactTimeAsymmetryMs: avgDeltaTcLR,
      peakForceN: avgFMaxN,
      peakForceBw: avgFMaxBw,
      verticalStiffnessKNm: avgKVert,
      massNormalizedVerticalStiffness: avgNormKVert,
      legStiffnessKNm: avgKLeg,
      massNormalizedLegStiffness: avgNormKLeg,
      sensorVerticalStiffnessKNm: avgKVertSensor,
      runningEffectiveness: avgRe,
      runningEffectivenessGap: avgReGap,
      specificMechanicalCostJPerKgPerM: avgCMech,
      stanceElasticFractionPercent: avgSef,
      propulsionEfficiencyRatio: avgPer,
      dimensionlessLegStiffness: avgKLegDim,
      overstridingRiskIndex: avgOri,
      aerobicDecouplingPaHrPercent: decoupling.paHrPercent,
      aerobicDecouplingPwHrPercent: decoupling.pwHrPercent,
      efGapHalf1: decoupling.efGapHalf1,
      efGapHalf2: decoupling.efGapHalf2,
      efPowerHalf1: decoupling.efPowerHalf1,
      efPowerHalf2: decoupling.efPowerHalf2,
      biomechanicalFatigueDriftIndex: fatigueDrift.bfdi,
      fatigueDriftLegStiffnessPercent: fatigueDrift.deltaKLegPct,
      fatigueDriftGctPercent: fatigueDrift.deltaGctPct,
      fatigueDriftVrPercent: fatigueDrift.deltaVrPct,
      fatigueDriftAsymmetryShiftPercent: fatigueDrift.deltaAsymmetryShift,
      t1GctMs: fatigueDrift.t1GctMs,
      t1LegStiffnessKNm: fatigueDrift.t1LegStiffnessKNm,
      t3GctMs: fatigueDrift.t3GctMs,
      t3LegStiffnessKNm: fatigueDrift.t3LegStiffnessKNm,
    );
  }

  static List<SamplePoint> _applyRollingAverages(List<SamplePoint> rawList) {
    final n = rawList.length;
    final result = <SamplePoint>[];

    for (int i = 0; i < n; i++) {
      final s = rawList[i];

      // 15s centered rolling window [i - 7, i + 7]
      final start15 = math.max(0, i - 7);
      final end15 = math.min(n - 1, i + 7);
      final win15 = rawList.sublist(start15, end15 + 1);

      // 30s centered rolling window [i - 15, i + 15]
      final start30 = math.max(0, i - 15);
      final end30 = math.min(n - 1, i + 15);
      final win30 = rawList.sublist(start30, end30 + 1);

      final smSpeed = _mean(win15.map((w) => w.speedMs)) ?? s.speedMs;
      final smPace = smSpeed > 0.1 ? 1000.0 / smSpeed : 0.0;
      final smHr = _mean(win15.map((w) => w.heartRateBpm));
      final smPwr = _mean(win15.map((w) => w.powerWatts));
      final smCad = _mean(win15.map((w) => w.cadenceSpm));
      final smVo = _mean(win15.map((w) => w.verticalOscillationMm));
      final smGct = _mean(win15.map((w) => w.stanceTimeMs));

      final smKLeg = _mean(win30.map((w) => w.legStiffnessKNm));
      final smEfGap = _mean(win30.map((w) => w.efficiencyFactorGap));
      final smEfPwr = _mean(win30.map((w) => w.efficiencyFactorPower));
      final smOri = _mean(win30.map((w) => w.overstridingRiskIndex));

      result.add(SamplePoint(
        index: s.index,
        timestamp: s.timestamp,
        elapsedSec: s.elapsedSec,
        distanceM: s.distanceM,
        speedMs: s.speedMs,
        paceSecPerKm: s.paceSecPerKm,
        altitudeM: s.altitudeM,
        gradePercent: s.gradePercent,
        heartRateBpm: s.heartRateBpm,
        cadenceSpm: s.cadenceSpm,
        powerWatts: s.powerWatts,
        verticalOscillationMm: s.verticalOscillationMm,
        stanceTimeMs: s.stanceTimeMs,
        flightTimeMs: s.flightTimeMs,
        stepPeriodMs: s.stepPeriodMs,
        aerialToContactRatio: s.aerialToContactRatio,
        stepDutyFactorPercent: s.stepDutyFactorPercent,
        strideDutyFactor: s.strideDutyFactor,
        stanceTimeBalancePercent: s.stanceTimeBalancePercent,
        rightStanceTimeBalancePercent: s.rightStanceTimeBalancePercent,
        contactTimeAsymmetryMs: s.contactTimeAsymmetryMs,
        asymmetryIndexPercent: s.asymmetryIndexPercent,
        stepLengthMm: s.stepLengthMm,
        heightNormalizedStepLength: s.heightNormalizedStepLength,
        legNormalizedStepLength: s.legNormalizedStepLength,
        verticalRatioPercent: s.verticalRatioPercent,
        peakForceN: s.peakForceN,
        peakForceBw: s.peakForceBw,
        stanceCoMDisplacementM: s.stanceCoMDisplacementM,
        legCompressionM: s.legCompressionM,
        verticalStiffnessKNm: s.verticalStiffnessKNm,
        massNormalizedVerticalStiffness: s.massNormalizedVerticalStiffness,
        legStiffnessKNm: s.legStiffnessKNm,
        massNormalizedLegStiffness: s.massNormalizedLegStiffness,
        sensorVerticalStiffnessKNm: s.sensorVerticalStiffnessKNm,
        gradeCostFactor: s.gradeCostFactor,
        gapSpeedMs: s.gapSpeedMs,
        gapPaceSecPerKm: s.gapPaceSecPerKm,
        runningEffectiveness: s.runningEffectiveness,
        gradeAdjustedRunningEffectiveness: s.gradeAdjustedRunningEffectiveness,
        specificMechanicalCostJPerKgPerM: s.specificMechanicalCostJPerKgPerM,
        stanceElasticFractionPercent: s.stanceElasticFractionPercent,
        propulsionEfficiencyRatio: s.propulsionEfficiencyRatio,
        dimensionlessLegStiffness: s.dimensionlessLegStiffness,
        referenceCadenceSpm: s.referenceCadenceSpm,
        stanceExcursionRatio: s.stanceExcursionRatio,
        overstridingRiskIndex: s.overstridingRiskIndex,
        efficiencyFactorGap: s.efficiencyFactorGap,
        efficiencyFactorPower: s.efficiencyFactorPower,
        isValidSample: s.isValidSample,
        isRunningActive: s.isRunningActive,
        isSteadyCardioValid: s.isSteadyCardioValid,
        smoothedSpeedMs: smSpeed,
        smoothedPaceSecPerKm: smPace,
        smoothedHeartRateBpm: smHr,
        smoothedPowerWatts: smPwr,
        smoothedCadenceSpm: smCad,
        smoothedVerticalOscillationMm: smVo,
        smoothedStanceTimeMs: smGct,
        smoothedLegStiffnessKNm: smKLeg,
        smoothedEfGap: smEfGap,
        smoothedEfPower: smEfPwr,
        smoothedOri: smOri,
      ));
    }

    return result;
  }

  static double _computeNgp(List<SamplePoint> activeSamples) {
    if (activeSamples.isEmpty) return 0.0;
    double sum4th = 0.0;
    int count = 0;
    for (int i = 0; i < activeSamples.length; i++) {
      final start = math.max(0, i - 15);
      final end = math.min(activeSamples.length - 1, i + 15);
      final win = activeSamples.sublist(start, end + 1);
      final avgGap = _mean(win.map((w) => w.gapSpeedMs)) ?? activeSamples[i].speedMs;
      sum4th += math.pow(avgGap, 4);
      count++;
    }
    if (count == 0) return 0.0;
    return math.pow(sum4th / count, 0.25).toDouble();
  }

  static double? _mean(Iterable<double?> values) {
    final valid = values.whereType<double>().toList();
    if (valid.isEmpty) return null;
    return valid.reduce((a, b) => a + b) / valid.length;
  }

  static double? _max(Iterable<double?> values) {
    final valid = values.whereType<double>().toList();
    if (valid.isEmpty) return null;
    return valid.reduce(math.max);
  }
}
