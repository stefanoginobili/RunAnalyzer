import 'dart:math' as math;

import '../models/activity_trim.dart';
import '../models/analyzed_activity.dart';
import '../models/app_locale.dart';
import '../models/editable_lap.dart';
import '../models/raw_fit_activity.dart';
import '../models/runner_profile.dart';
import '../models/sample_point.dart';
import '../models/session_run_type.dart';
import 'biomechanics_engine.dart';
import 'durability_engine.dart';
import 'lap_editor_service.dart';
import 'run_type_detector.dart';
import 'signal_cleaner.dart';
import 'split_calculator.dart';
import 'threshold_evaluator.dart';
import 'trim_detector_service.dart';
import 'virtual_coach.dart';

class ActivityAnalyzer {
  final SignalCleaner _signalCleaner;
  final BiomechanicsEngine _biomechanicsEngine;
  final DurabilityEngine _durabilityEngine;
  final SplitCalculator _splitCalculator;
  final ThresholdEvaluator _thresholdEvaluator;
  final VirtualCoach _virtualCoach;
  final RunTypeDetector _runTypeDetector;
  final TrimDetectorService _trimDetectorService;
  final LapEditorService _lapEditorService;

  const ActivityAnalyzer({
    SignalCleaner signalCleaner = const SignalCleaner(),
    BiomechanicsEngine biomechanicsEngine = const BiomechanicsEngine(),
    DurabilityEngine durabilityEngine = const DurabilityEngine(),
    SplitCalculator splitCalculator = const SplitCalculator(),
    ThresholdEvaluator thresholdEvaluator = const ThresholdEvaluator(),
    VirtualCoach virtualCoach = const VirtualCoach(),
    RunTypeDetector runTypeDetector = const RunTypeDetector(),
    TrimDetectorService trimDetectorService = const TrimDetectorService(),
    LapEditorService lapEditorService = const LapEditorService(),
  })  : _signalCleaner = signalCleaner,
        _biomechanicsEngine = biomechanicsEngine,
        _durabilityEngine = durabilityEngine,
        _splitCalculator = splitCalculator,
        _thresholdEvaluator = thresholdEvaluator,
        _virtualCoach = virtualCoach,
        _runTypeDetector = runTypeDetector,
        _trimDetectorService = trimDetectorService,
        _lapEditorService = lapEditorService;

  TrimDetectorService get trimDetector => _trimDetectorService;
  LapEditorService get lapEditor => _lapEditorService;

  PreparedRawActivity prepare(RawFitActivity rawActivity) {
    final fullCleaned = _signalCleaner.cleanRecords(rawActivity.records);
    final trimDetection = _trimDetectorService.detect(
      raw: rawActivity,
      fullCleaned: fullCleaned,
    );
    final fullRange = _trimDetectorService.fullRangeForCleaned(fullCleaned);
    final fullSparkline = _buildSparkline(fullCleaned);

    return PreparedRawActivity(
      rawActivity: rawActivity,
      fullCleanedRecords: fullCleaned,
      trimDetection: trimDetection,
      fullSparkline: fullSparkline,
      fullRange: fullRange,
    );
  }

  AnalyzedActivity analyze(
    RawFitActivity rawActivity,
    RunnerProfile profile, {
    ActivityTrimRange? trimRange,
    TrimMode? trimMode,
    SessionRunType? manualRunType,
    AppLocale locale = AppLocale.en,
    List<EditableLap>? editableLaps,
    LapSource lapSource = LapSource.fitOriginal,
    bool isPhaseAlignedStartTrim = false,
  }) {
    final prepared = prepare(rawActivity);
    return analyzePrepared(
      prepared,
      profile,
      trimRange: trimRange,
      trimMode: trimMode,
      manualRunType: manualRunType,
      locale: locale,
      editableLaps: editableLaps,
      lapSource: lapSource,
      isPhaseAlignedStartTrim: isPhaseAlignedStartTrim,
    );
  }

  AnalyzedActivity analyzePrepared(
    PreparedRawActivity prepared,
    RunnerProfile profile, {
    ActivityTrimRange? trimRange,
    TrimMode? trimMode,
    SessionRunType? manualRunType,
    AppLocale locale = AppLocale.en,
    List<EditableLap>? editableLaps,
    LapSource lapSource = LapSource.fitOriginal,
    bool isPhaseAlignedStartTrim = false,
  }) {
    final rawActivity = prepared.rawActivity;
    final effectiveRange = trimRange ?? prepared.fullRange;
    final effectiveMode = trimMode ??
        (effectiveRange.isTrimmed
            ? TrimMode.manual
            : (prepared.trimDetection.recommendedInitialMode == TrimMode.suggestedHeuristic
                ? TrimMode.suggestedHeuristic
                : TrimMode.untrimmed));

    final hasPositiveFitLaps =
        prepared.trimDetection.resolvedRawLaps.any((l) => l.rawDistanceM > 1e-6);
    final List<EditableLap> effectiveEditableLaps;
    final LapSource effectiveLapSource;
    if (editableLaps != null) {
      effectiveEditableLaps = editableLaps;
      effectiveLapSource = lapSource;
    } else {
      effectiveEditableLaps = _lapEditorService.fromFitLaps(
        resolvedRawLaps: prepared.trimDetection.resolvedRawLaps,
        rawTotalDistanceM: prepared.fullRange.rawTotalDistanceM,
      );
      effectiveLapSource =
          hasPositiveFitLaps ? LapSource.fitOriginal : LapSource.auto1Km;
    }

    final List<CleanedRecordData> rawSlice;
    if (!effectiveRange.isTrimmed) {
      rawSlice = prepared.fullCleanedRecords;
    } else {
      rawSlice = prepared.fullCleanedRecords
          .where((r) =>
              r.distanceM >= effectiveRange.startDistanceM - 1e-6 &&
              r.distanceM <= effectiveRange.endDistanceM + 1e-6)
          .toList();
    }

    // Total trimmed active seconds for Adaptive Warm-Up Gate G_eff (§7.4.1 & §8.2.3)
    double trimmedActiveCumTotal = 0.0;
    for (int i = 0; i < rawSlice.length; i++) {
      if (rawSlice[i].isRunningActive) {
        final dt = i > 0
            ? (rawSlice[i].elapsedSec - rawSlice[i - 1].elapsedSec).clamp(0.0, 5.0)
            : 1.0;
        trimmedActiveCumTotal += dt;
      }
    }

    final gBase = math.min(600.0, 0.15 * prepared.fullRange.rawTotalActiveSec);
    final double gEff;
    if ((effectiveMode == TrimMode.autoExplicitFit ||
            isPhaseAlignedStartTrim) &&
        effectiveRange.startActiveSec >= 180.0) {
      gEff = 0.0;
    } else if (effectiveRange.startActiveSec > 0.0) {
      gEff = math.min(
        math.max(0.0, gBase - effectiveRange.startActiveSec),
        0.25 * trimmedActiveCumTotal,
      );
    } else {
      gEff = math.min(600.0, 0.15 * trimmedActiveCumTotal);
    }
    final isShortDecouplingWindow = (trimmedActiveCumTotal - gEff) < 600.0;

    // Re-zero coordinates cleanly to 0.00 km / 00:00 while retaining rawDistanceM
    final slicedCleaned = <CleanedRecordData>[];
    final rawDistances = <double>[];
    double cumTrimmedActive = 0.0;
    for (int idx = 0; idx < rawSlice.length; idx++) {
      final r = rawSlice[idx];
      if (r.isRunningActive) {
        final dt = idx > 0
            ? (r.elapsedSec - rawSlice[idx - 1].elapsedSec).clamp(0.0, 5.0)
            : 1.0;
        cumTrimmedActive += dt;
      }
      final isSteady = r.isRunningActive && (cumTrimmedActive >= gEff);
      rawDistances.add(r.distanceM);
      slicedCleaned.add(CleanedRecordData(
        index: idx,
        timestamp: r.timestamp,
        elapsedSec: math.max(0.0, r.elapsedSec - effectiveRange.startElapsedSec),
        distanceM: math.max(0.0, r.distanceM - effectiveRange.startDistanceM),
        speedMs: r.speedMs,
        paceSecPerKm: r.paceSecPerKm,
        altitudeM: r.altitudeM,
        gradePercent: r.gradePercent,
        heartRateBpm: r.heartRateBpm,
        cadenceSpm: r.cadenceSpm,
        powerWatts: r.powerWatts,
        verticalOscillationMm: r.verticalOscillationMm,
        stanceTimeMs: r.stanceTimeMs,
        stanceTimeBalancePercent: r.stanceTimeBalancePercent,
        stepLengthMm: r.stepLengthMm,
        verticalRatioPercent: r.verticalRatioPercent,
        isValidSample: r.isValidSample,
        isRunningActive: r.isRunningActive,
        isSteadyCardioValid: isSteady,
      ));
    }

    // Preliminary pass with default/fallback run type to detect actual run type
    final prelimSamples = <SamplePoint>[];
    SamplePoint? prevP;
    for (int i = 0; i < slicedCleaned.length; i++) {
      final s = _biomechanicsEngine.computeSamplePoint(
        cleaned: slicedCleaned[i],
        profile: profile,
        runType: manualRunType ?? SessionRunType.easyAerobic,
        previousSample: prevP,
        rawDistanceM: rawDistances[i],
      );
      prelimSamples.add(s);
      prevP = s;
    }
    final prelimActive = prelimSamples.where((s) => s.isRunningActive).toList();
    final prelimLaps = _splitCalculator.computeEditableLapsForTrim(
      prelimSamples,
      effectiveEditableLaps,
      effectiveRange,
    );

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
    for (int i = 0; i < slicedCleaned.length; i++) {
      final s = _biomechanicsEngine.computeSamplePoint(
        cleaned: slicedCleaned[i],
        profile: profile,
        runType: activeRunType,
        previousSample: prev,
        rawDistanceM: rawDistances[i],
      );
      initialSamples.add(s);
      prev = s;
    }

    // Apply rolling averages (15s for primary streams, 30s for derived ratio streams)
    final samples = _applyRollingAverages(initialSamples);
    final active = samples.where((s) => s.isRunningActive).toList();

    // Canonical unified trimmed laps + backward-compatible auto splits
    final autoSplits = _splitCalculator.computeAutoKmSplits(samples);
    final trimmedLaps = _splitCalculator.computeEditableLapsForTrim(
      samples,
      effectiveEditableLaps,
      effectiveRange,
    );

    // Durability & Decoupling (Work-Bout Pa:Hr isolation for structured sessions)
    final activeWorkLaps =
        trimmedLaps.where((l) => l.lapPhase == LapPhase.active).toList();
    final restRecoveryLaps = trimmedLaps
        .where((l) =>
            l.lapPhase == LapPhase.rest || l.lapPhase == LapPhase.recovery)
        .toList();
    final isWorkBoutDecoupling =
        activeWorkLaps.length >= 2 && restRecoveryLaps.isNotEmpty;

    var steady = samples.where((s) => s.isSteadyCardioValid).toList();
    if (isWorkBoutDecoupling) {
      steady = steady
          .where((s) => activeWorkLaps.any((lap) =>
              s.distanceM >= lap.startDistanceM - 1e-6 &&
              s.distanceM <= lap.endDistanceM + 1e-6))
          .toList();
    }
    final decoupling = _durabilityEngine.computeAerobicDecoupling(steady);

    // Re-anchored T1/T3 fatigue drift windows (§7.4.2)
    final double t1StartFrac = effectiveRange.startActiveSec >= 180.0 ? 0.0 : 0.10;
    final double t1EndFrac = effectiveRange.startActiveSec >= 180.0 ? 0.33 : 0.35;
    final double t3StartFrac =
        effectiveRange.excludedEndDistanceM >= 300.0 ? 0.67 : 0.70;
    final double t3EndFrac =
        effectiveRange.excludedEndDistanceM >= 300.0 ? 1.00 : 0.95;

    final fatigueDrift = _durabilityEngine.computeBiomechanicalFatigueDrift(
      samples,
      t1StartFrac: t1StartFrac,
      t1EndFrac: t1EndFrac,
      t3StartFrac: t3StartFrac,
      t3EndFrac: t3EndFrac,
    );
    final paceBuckets = _durabilityEngine.computePaceBuckets(active);

    // Run-wide active aggregates
    final totalDist = effectiveRange.isTrimmed
        ? effectiveRange.trimmedDistanceM
        : (active.isNotEmpty ? active.last.distanceM : 0.0);
    final totalElapsed = effectiveRange.isTrimmed
        ? effectiveRange.trimmedElapsedSec
        : (samples.isNotEmpty ? samples.last.elapsedSec : 0.0);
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
      garminLaps: trimmedLaps,
      trimmedLaps: trimmedLaps,
      editableLaps: effectiveEditableLaps,
      lapSource: effectiveLapSource,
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
      trimRange: effectiveRange,
      trimMode: effectiveMode,
      trimDetection: prepared.trimDetection,
      effectiveWarmupGateSec: gEff,
      isWorkBoutDecoupling: isWorkBoutDecoupling,
      isShortDecouplingWindow: isShortDecouplingWindow,
      t1StartFrac: t1StartFrac,
      t1EndFrac: t1EndFrac,
      t3StartFrac: t3StartFrac,
      t3EndFrac: t3EndFrac,
    );
  }

  static List<FullRunSparklinePoint> _buildSparkline(
    List<CleanedRecordData> fullCleaned,
  ) {
    final n = fullCleaned.length;
    if (n == 0) return const [];

    final cumActive = List<double>.filled(n, 0.0);
    double totalActive = 0.0;
    for (int i = 0; i < n; i++) {
      if (fullCleaned[i].isRunningActive) {
        final dt = i > 0
            ? (fullCleaned[i].elapsedSec - fullCleaned[i - 1].elapsedSec)
                .clamp(0.0, 5.0)
            : 1.0;
        totalActive += dt;
      }
      cumActive[i] = totalActive;
    }

    const maxPoints = 280;
    if (n <= maxPoints) {
      return [
        for (int i = 0; i < n; i++)
          FullRunSparklinePoint(
            distanceM: fullCleaned[i].distanceM,
            elapsedSec: fullCleaned[i].elapsedSec,
            activeSec: cumActive[i],
            gapSpeedMs: BiomechanicsEngine.computeGapSpeed(
              fullCleaned[i].speedMs,
              fullCleaned[i].gradePercent,
            ),
            heartRateBpm: fullCleaned[i].heartRateBpm,
          ),
      ];
    }

    final points = <FullRunSparklinePoint>[];
    for (int p = 0; p < maxPoints; p++) {
      final start = (p * n) ~/ maxPoints;
      final end = math.max(start + 1, ((p + 1) * n) ~/ maxPoints);
      final repIdx = p == maxPoints - 1 ? n - 1 : (p == 0 ? 0 : (start + end) ~/ 2);

      double gapSum = 0.0;
      int gapCount = 0;
      double hrSum = 0.0;
      int hrCount = 0;
      for (int k = start; k < end; k++) {
        final r = fullCleaned[k];
        if (r.isRunningActive || r.speedMs > 0.5) {
          gapSum += BiomechanicsEngine.computeGapSpeed(r.speedMs, r.gradePercent);
          gapCount++;
        }
        if (r.heartRateBpm != null) {
          hrSum += r.heartRateBpm!;
          hrCount++;
        }
      }

      final rep = fullCleaned[repIdx];
      final avgGap = gapCount > 0
          ? gapSum / gapCount
          : BiomechanicsEngine.computeGapSpeed(rep.speedMs, rep.gradePercent);
      points.add(FullRunSparklinePoint(
        distanceM: rep.distanceM,
        elapsedSec: rep.elapsedSec,
        activeSec: cumActive[repIdx],
        gapSpeedMs: avgGap,
        heartRateBpm: hrCount > 0 ? hrSum / hrCount : rep.heartRateBpm,
      ));
    }
    return points;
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
        rawDistanceM: s.rawDistanceM,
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
