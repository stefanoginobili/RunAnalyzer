import 'dart:math' as math;

import '../models/analyzed_activity.dart';
import '../models/app_locale.dart';
import '../models/coaching_insight.dart';
import '../models/editable_lap.dart';
import '../models/heuristic_phase_detection.dart';
import '../models/lap_filter_state.dart';
import '../models/lap_track_telemetry.dart';
import '../models/raw_fit_activity.dart';
import '../models/runner_profile.dart';
import '../models/sample_point.dart';
import '../models/session_run_type.dart';
import '../models/split_summary.dart';
import 'activity_phase_filter_service.dart';
import 'biomechanics_engine.dart';
import 'durability_engine.dart';
import 'hardware_detection_service.dart';
import 'heuristic_warmup_detector.dart';
import 'lap_editor_service.dart';
import 'propulsion_engine.dart';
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
  final HeuristicWarmupDetector _heuristicDetector;
  final ActivityPhaseFilterService _phaseFilterService;
  final LapEditorService _lapEditorService;
  final PropulsionEngine _propulsionEngine;

  const ActivityAnalyzer({
    SignalCleaner signalCleaner = const SignalCleaner(),
    BiomechanicsEngine biomechanicsEngine = const BiomechanicsEngine(),
    DurabilityEngine durabilityEngine = const DurabilityEngine(),
    SplitCalculator splitCalculator = const SplitCalculator(),
    ThresholdEvaluator thresholdEvaluator = const ThresholdEvaluator(),
    VirtualCoach virtualCoach = const VirtualCoach(),
    RunTypeDetector runTypeDetector = const RunTypeDetector(),
    HeuristicWarmupDetector heuristicDetector = const HeuristicWarmupDetector(),
    ActivityPhaseFilterService phaseFilterService =
        const ActivityPhaseFilterService(),
    LapEditorService lapEditorService = const LapEditorService(),
    PropulsionEngine propulsionEngine = const PropulsionEngine(),
  })  : _signalCleaner = signalCleaner,
        _biomechanicsEngine = biomechanicsEngine,
        _durabilityEngine = durabilityEngine,
        _splitCalculator = splitCalculator,
        _thresholdEvaluator = thresholdEvaluator,
        _virtualCoach = virtualCoach,
        _runTypeDetector = runTypeDetector,
        _heuristicDetector = heuristicDetector,
        _phaseFilterService = phaseFilterService,
        _lapEditorService = lapEditorService,
        _propulsionEngine = propulsionEngine;

  HeuristicWarmupDetector get heuristicDetector => _heuristicDetector;
  ActivityPhaseFilterService get phaseFilter => _phaseFilterService;
  LapEditorService get lapEditor => _lapEditorService;
  RunTypeDetector get runTypeDetector => _runTypeDetector;

  PreparedRawActivity prepare(RawFitActivity rawActivity) {
    final detectedHardware = const HardwareDetectionService().detect(rawActivity);
    final fullCleaned = _signalCleaner.cleanRecords(rawActivity.records);
    final gpsTrackQuality =
        _signalCleaner.evaluateGpsTrackQuality(fullCleaned);
    final suggestion = _heuristicDetector.detect(
      raw: rawActivity,
      fullCleaned: fullCleaned,
    );
    final totals = _heuristicDetector.computeRawTotals(fullCleaned);
    final fullSparkline = _buildSparkline(fullCleaned);

    return PreparedRawActivity(
      rawActivity: rawActivity,
      fullCleanedRecords: fullCleaned,
      heuristicSuggestion: suggestion,
      fullSparkline: fullSparkline,
      rawTotalDistanceM: totals.distanceM,
      rawTotalElapsedSec: totals.elapsedSec,
      rawTotalActiveSec: totals.activeSec,
      gpsTrackQuality: gpsTrackQuality,
      detectedHardware: detectedHardware,
    );
  }

  AnalyzedActivity analyze(
    RawFitActivity rawActivity,
    RunnerProfile profile, {
    LapFilterState? filterState,
    List<EditableLap>? editableLaps,
    LapSource? lapSource,
    SessionRunType? manualRunType,
    RunTypeMode? manualRunTypeMode,
    AppLocale locale = AppLocale.en,
  }) {
    final prepared = prepare(rawActivity);
    return analyzePrepared(
      prepared,
      profile,
      filterState: filterState,
      editableLaps: editableLaps,
      lapSource: lapSource,
      manualRunType: manualRunType,
      manualRunTypeMode: manualRunTypeMode,
      locale: locale,
    );
  }

  AnalyzedActivity analyzePrepared(
    PreparedRawActivity prepared,
    RunnerProfile profile, {
    LapFilterState? filterState,
    List<EditableLap>? editableLaps,
    LapSource? lapSource,
    SessionRunType? manualRunType,
    RunTypeMode? manualRunTypeMode,
    AppLocale locale = AppLocale.en,
  }) {
    final rawActivity = prepared.rawActivity;
    final hasPositiveFitLaps =
        prepared.resolvedRawLaps.any((l) => l.rawDistanceM > 1e-6);

    final List<EditableLap> effectiveEditableLaps;
    final LapSource effectiveLapSource;
    if (editableLaps != null) {
      effectiveEditableLaps = editableLaps;
      effectiveLapSource = lapSource ?? LapSource.fitOriginal;
    } else {
      effectiveEditableLaps = _lapEditorService.fromFitLaps(
        resolvedRawLaps: prepared.resolvedRawLaps,
        rawTotalDistanceM: prepared.rawTotalDistanceM,
      );
      effectiveLapSource =
          hasPositiveFitLaps ? LapSource.fitOriginal : LapSource.auto1Km;
    }

    final effectiveFilterState = filterState ??
        _phaseFilterService.defaultSelectedPhases(
          editableLaps: effectiveEditableLaps,
          fullCleaned: prepared.fullCleanedRecords,
        );

    final slice = _phaseFilterService.sliceActivity(
      editableLaps: effectiveEditableLaps,
      filterState: effectiveFilterState,
      fullCleaned: prepared.fullCleanedRecords,
    );

    // Lap-filter-native Adaptive Warm-Up Gate G_eff (§10.5.1)
    final gBase = math.min(600.0, 0.15 * slice.rawTotalActiveSec);
    final double gEff;
    if (slice.hasExcludedLeadingWarmup && slice.preExcludedActiveSec >= 180.0) {
      gEff = 0.0;
    } else if (slice.preExcludedActiveSec > 0.0) {
      gEff = math.min(
        math.max(0.0, gBase - slice.preExcludedActiveSec),
        0.25 * slice.filteredActiveSec,
      );
    } else {
      gEff = math.min(600.0, 0.15 * slice.filteredActiveSec);
    }

    // Build concatenated cleaned records while respecting segmentId boundaries
    final slicedCleaned = <CleanedRecordData>[];
    double cumFiltActive = 0.0;
    int? prevSegId;
    CleanedRecordData? prevRecordInBlock;
    for (int idx = 0; idx < slice.records.length; idx++) {
      final entry = slice.records[idx];
      final r = entry.record;
      if (entry.segmentId != prevSegId) {
        prevSegId = entry.segmentId;
        prevRecordInBlock = null;
      }
      if (r.isRunningActive) {
        final dt = prevRecordInBlock == null
            ? 1.0
            : (r.elapsedSec - prevRecordInBlock.elapsedSec).clamp(0.0, 5.0);
        cumFiltActive += dt;
      }
      prevRecordInBlock = r;

      final isSteady = r.isRunningActive && (cumFiltActive >= gEff);
      slicedCleaned.add(CleanedRecordData(
        index: idx,
        timestamp: r.timestamp,
        elapsedSec: entry.filteredElapsedSec,
        distanceM: entry.filteredDistanceM,
        speedMs: r.speedMs,
        paceSecPerKm: r.paceSecPerKm,
        altitudeM: r.altitudeM,
        gradePercent: r.gradePercent,
        latitudeDeg: r.latitudeDeg,
        longitudeDeg: r.longitudeDeg,
        isGpsValid: r.isGpsValid,
        isGpsTrackBreak: r.isGpsTrackBreak,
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

    // Preliminary pass to resolve session run type
    final prelimSamples = <SamplePoint>[];
    SamplePoint? prevP;
    int? prevPrelimSeg;
    for (int i = 0; i < slicedCleaned.length; i++) {
      final entry = slice.records[i];
      if (entry.segmentId != prevPrelimSeg) {
        prevP = null;
        prevPrelimSeg = entry.segmentId;
      }
      final s = _biomechanicsEngine.computeSamplePoint(
        cleaned: slicedCleaned[i],
        profile: profile,
        runType: manualRunType ?? SessionRunType.easyAerobic,
        previousSample: prevP,
        rawDistanceM: entry.rawDistanceM,
        rawElapsedSec: entry.rawElapsedSec,
        lapIndex: entry.lapIndex,
        segmentId: entry.segmentId,
      );
      prelimSamples.add(s);
      prevP = s;
    }

    final prelimActive = prelimSamples.where((s) => s.isRunningActive).toList();
    final prelimLaps = _splitCalculator.computeIncludedLapSummaries(
      samples: prelimSamples,
      includedLaps: slice.includedLaps,
      fullCleaned: prepared.fullCleanedRecords,
      contiguousBlocks: slice.blocks,
    );

    final autoDetectedRunType = _runTypeDetector.detectDefaultRunType(
      raw: rawActivity,
      activeSamples: prelimActive,
      laps: prelimLaps,
      profile: profile,
      fullEditableLaps: effectiveEditableLaps,
      analyzedDistanceM: slice.filteredDistanceM,
      analyzedActiveSec: slice.filteredActiveSec,
    );
    final activeRunType = manualRunType ?? autoDetectedRunType;
    final isManualOverride = manualRunType != null;

    // Sprint 13: Per-lap auto-detection & smart multi-intensity auto-activation
    final lapDetections = _runTypeDetector.detectPerLapRunTypes(
      editableLaps: effectiveEditableLaps,
      fullCleaned: prepared.fullCleanedRecords,
      profile: profile,
    );
    final autoDetectedLapRunTypes = <int, SessionRunType>{
      for (final e in lapDetections.entries) e.key: e.value.autoDetectedRunType,
    };
    final effectivePerLapByIndex = <int, SessionRunType>{
      for (final lap in effectiveEditableLaps)
        lap.lapIndex: lap.manualRunType ??
            autoDetectedLapRunTypes[lap.lapIndex] ??
            autoDetectedRunType,
    };

    final annotatedPrelimLaps = <SplitSummary>[
      for (final l in prelimLaps)
        l.copyWithRunType(
          autoDetectedRunType:
              autoDetectedLapRunTypes[l.originalLapIndex ?? l.splitIndex],
        ),
    ];
    final recommendedRunTypeMode = _runTypeDetector.detectRecommendedRunTypeMode(
      autoDetectedSessionRunType: autoDetectedRunType,
      includedLaps: annotatedPrelimLaps,
      profile: profile,
    );

    final RunTypeMode activeRunTypeMode;
    final bool isRunTypeModeManualOverride;
    if (manualRunTypeMode != null) {
      activeRunTypeMode = manualRunTypeMode;
      isRunTypeModeManualOverride = manualRunTypeMode != recommendedRunTypeMode;
    } else if (manualRunType != null) {
      activeRunTypeMode = RunTypeMode.singleSession;
      isRunTypeModeManualOverride =
          recommendedRunTypeMode != RunTypeMode.singleSession;
    } else {
      activeRunTypeMode = recommendedRunTypeMode;
      isRunTypeModeManualOverride = false;
    }

    // Full biomechanics pass calibrated to activeRunType (or per-lap effective run type)
    final initialSamples = <SamplePoint>[];
    SamplePoint? prev;
    int? prevFullSeg;
    for (int i = 0; i < slicedCleaned.length; i++) {
      final entry = slice.records[i];
      if (entry.segmentId != prevFullSeg) {
        prev = null;
        prevFullSeg = entry.segmentId;
      }
      final sampleRunType = activeRunTypeMode == RunTypeMode.perLap
          ? (effectivePerLapByIndex[entry.lapIndex] ?? activeRunType)
          : activeRunType;
      final s = _biomechanicsEngine.computeSamplePoint(
        cleaned: slicedCleaned[i],
        profile: profile,
        runType: sampleRunType,
        previousSample: prev,
        rawDistanceM: entry.rawDistanceM,
        rawElapsedSec: entry.rawElapsedSec,
        lapIndex: entry.lapIndex,
        segmentId: entry.segmentId,
      );
      initialSamples.add(s);
      prev = s;
    }

    // Discontinuity-clamped rolling averages (15s / 30s strictly inside segmentId)
    final baseSamples = _applyRollingAverages(initialSamples);
    final hasValidElevationStream =
        LapTrackStreamAvailability.fromPrepared(prepared)
            .hasValidElevationStream;
    final propulsionConfidence = _propulsionEngine.resolveConfidence(
      hardware: prepared.detectedHardware,
      samples: baseSamples,
    );
    final annotatedPropulsion = _propulsionEngine.annotateSamplePropulsion(
      samples: baseSamples,
      profile: profile,
      isStrydPower: prepared.detectedHardware.isStrydPower,
      hasValidElevationStream: hasValidElevationStream,
      confidence: propulsionConfidence,
    );
    final samples = annotatedPropulsion.samples;
    final active = samples.where((s) => s.isRunningActive).toList();

    final rawAutoSplits = _splitCalculator.computeAutoKmSplits(samples);
    final rawIncludedLapSummaries = _splitCalculator.computeIncludedLapSummaries(
      samples: samples,
      includedLaps: slice.includedLaps,
      fullCleaned: prepared.fullCleanedRecords,
      contiguousBlocks: slice.blocks,
    );

    final isStryd = prepared.detectedHardware.isStrydPower;
    final editableLapByIndex = <int, EditableLap>{
      for (final lap in effectiveEditableLaps) lap.lapIndex: lap,
    };
    final includedLapSummaries = <SplitSummary>[
      for (final sp in rawIncludedLapSummaries)
        () {
          final lapIdx = sp.originalLapIndex ?? sp.splitIndex;
          final edLap = editableLapByIndex[lapIdx];
          final autoRt =
              autoDetectedLapRunTypes[lapIdx] ?? autoDetectedRunType;
          final effectiveRt = activeRunTypeMode == RunTypeMode.perLap
              ? (effectivePerLapByIndex[lapIdx] ?? autoRt)
              : activeRunType;
          final isRowManual = activeRunTypeMode == RunTypeMode.perLap
              ? (edLap?.manualRunType != null)
              : isManualOverride;
          final withRunType = sp.copyWithRunType(
            autoDetectedRunType: autoRt,
            effectiveRunType: effectiveRt,
            isRunTypeManualOverride: isRowManual,
          );
          final terrain = classifyLapTerrainCategory(
            avgGradePercent: withRunType.avgGradePercent,
            distanceM: withRunType.distanceM,
            hasValidElevationStream: hasValidElevationStream,
          );
          final propulsion = _propulsionEngine.evaluateSplitSummary(
            split: withRunType,
            profile: profile,
            isStrydPower: isStryd,
            hasValidElevationStream: hasValidElevationStream,
            confidence: propulsionConfidence,
          );
          return withRunType.copyWithAnalysis(
            terrainCategory: terrain,
            propulsion: propulsion,
          );
        }(),
    ];

    final propulsionSummary = _propulsionEngine.summarizeSession(
      includedLapSummaries: includedLapSummaries,
      confidence: propulsionConfidence,
      validRollingSampleCount: annotatedPropulsion.validRollingCount,
    );

    final mappedAutoSplits = activeRunTypeMode == RunTypeMode.perLap
        ? _splitCalculator.mapAutoKmSplitsToPerLapRunTypes(
            autoKmSplits: rawAutoSplits,
            includedLapSummaries: includedLapSummaries,
            profile: profile,
            detector: _runTypeDetector,
          )
        : rawAutoSplits;
    final autoSplits = <SplitSummary>[
      for (final sp in mappedAutoSplits)
        sp.copyWithAnalysis(
          terrainCategory: classifyLapTerrainCategory(
            avgGradePercent: sp.avgGradePercent,
            distanceM: sp.distanceM,
            hasValidElevationStream: hasValidElevationStream,
          ),
          propulsion: _propulsionEngine.evaluateSplitSummary(
            split: sp,
            profile: profile,
            isStrydPower: isStryd,
            hasValidElevationStream: hasValidElevationStream,
            confidence: propulsionConfidence,
          ),
        ),
    ];

    // Work-Bout Pa:Hr isolation (§10.5.2)
    final incActiveLaps =
        includedLapSummaries.where((l) => l.lapPhase == LapPhase.active).toList();
    final incRestLaps = includedLapSummaries
        .where((l) =>
            l.lapPhase == LapPhase.rest || l.lapPhase == LapPhase.recovery)
        .toList();

    bool hasInterleavedRestInFullSession = incRestLaps.isNotEmpty;
    if (!hasInterleavedRestInFullSession &&
        incActiveLaps.length >= 2 &&
        effectiveEditableLaps.isNotEmpty) {
      final minActiveIdx = incActiveLaps
          .map((l) => l.originalLapIndex ?? l.splitIndex)
          .reduce(math.min);
      final maxActiveIdx = incActiveLaps
          .map((l) => l.originalLapIndex ?? l.splitIndex)
          .reduce(math.max);
      hasInterleavedRestInFullSession = effectiveEditableLaps.any((lap) =>
          lap.lapIndex > minActiveIdx &&
          lap.lapIndex < maxActiveIdx &&
          (lap.phase == LapPhase.rest || lap.phase == LapPhase.recovery));
    }

    final isWorkBoutDecoupling =
        (incActiveLaps.length >= 2 && incRestLaps.isNotEmpty) ||
            (incActiveLaps.length >= 2 &&
                (hasInterleavedRestInFullSession || slice.blocks.length >= 2));

    var steady = samples.where((s) => s.isSteadyCardioValid).toList();
    if (incActiveLaps.length >= 2 && incRestLaps.isNotEmpty) {
      final activeWorkLapIndices = {
        for (final lap in incActiveLaps) lap.originalLapIndex ?? lap.splitIndex,
      };
      steady =
          steady.where((s) => activeWorkLapIndices.contains(s.lapIndex)).toList();
    }

    double steadyActiveSec = 0.0;
    for (int i = 0; i < steady.length; i++) {
      final dt = (i == 0 || steady[i].segmentId != steady[i - 1].segmentId)
          ? 1.0
          : (steady[i].rawElapsedSec - steady[i - 1].rawElapsedSec)
              .clamp(0.0, 5.0);
      steadyActiveSec += dt;
    }
    final isShortDecouplingWindow = steadyActiveSec < 600.0;
    final decoupling = _durabilityEngine.computeAerobicDecoupling(steady);

    // Concatenated T1/T3 fatigue drift windows (§10.6) + Work-Bout BFDI Guard (§16.4.2)
    final double t1StartFrac = slice.preExcludedActiveSec >= 180.0 ? 0.0 : 0.10;
    final double t1EndFrac = slice.preExcludedActiveSec >= 180.0 ? 0.33 : 0.35;
    final double t3StartFrac =
        slice.postExcludedDistanceM >= 300.0 ? 0.67 : 0.70;
    final double t3EndFrac = slice.postExcludedDistanceM >= 300.0 ? 1.00 : 0.95;

    final hasNonActiveIncluded = includedLapSummaries.any((l) =>
        l.lapPhase == LapPhase.warmup ||
        l.lapPhase == LapPhase.rest ||
        l.lapPhase == LapPhase.recovery ||
        l.lapPhase == LapPhase.cooldown);
    final bool isWorkBoutBfdi =
        incActiveLaps.length >= 2 && hasNonActiveIncluded;

    final FatigueDriftResult fatigueDrift;
    if (isWorkBoutBfdi) {
      final workStartDistByLap = <int, double>{};
      final workRawStartByLap = <int, double>{};
      double workDistCursor = 0.0;
      for (final l in incActiveLaps) {
        final lapIdx = l.originalLapIndex ?? l.splitIndex;
        workStartDistByLap[lapIdx] = workDistCursor;
        workRawStartByLap[lapIdx] = l.startDistanceM;
        workDistCursor += l.distanceM;
      }
      final workOnlySamples = <SamplePoint>[
        for (final s in samples)
          if (workStartDistByLap.containsKey(s.lapIndex))
            s.copyWith(
              distanceM: workStartDistByLap[s.lapIndex]! +
                  math.max(0.0, s.rawDistanceM - workRawStartByLap[s.lapIndex]!),
            ),
      ];
      fatigueDrift = _durabilityEngine.computeBiomechanicalFatigueDrift(
        workOnlySamples,
        totalFilteredDistanceM: workDistCursor,
        t1StartFrac: 0.0,
        t1EndFrac: 0.33,
        t3StartFrac: 0.67,
        t3EndFrac: 1.00,
      );
    } else {
      fatigueDrift = _durabilityEngine.computeBiomechanicalFatigueDrift(
        samples,
        totalFilteredDistanceM: slice.filteredDistanceM,
        t1StartFrac: t1StartFrac,
        t1EndFrac: t1EndFrac,
        t3StartFrac: t3StartFrac,
        t3EndFrac: t3EndFrac,
      );
    }
    final paceBuckets = _durabilityEngine.computePaceBuckets(active);

    // Discontinuity-safe aggregates (§10.4.2)
    final totalDist = slice.filteredDistanceM;
    final totalElapsed = slice.filteredElapsedSec;
    final totalActiveSec = slice.filteredActiveSec;

    double movingDistM = 0.0;
    double movingSec = 0.0;
    for (int i = 1; i < active.length; i++) {
      if (active[i].segmentId != active[i - 1].segmentId) continue;
      final dt = active[i].rawElapsedSec - active[i - 1].rawElapsedSec;
      if (dt > 0.0 && dt <= 3.0) {
        final dd = active[i].rawDistanceM - active[i - 1].rawDistanceM;
        if (dd >= 0.0) {
          movingDistM += dd;
          movingSec += dt;
        }
      }
    }

    final double avgSpeed;
    if (movingSec >= 5.0 && movingDistM > 5.0) {
      avgSpeed = movingDistM / movingSec;
    } else {
      avgSpeed = _mean(active.map((s) => s.speedMs)) ?? 0.0;
    }
    final avgPaceSec = avgSpeed > 0.1 ? 1000.0 / avgSpeed : 0.0;

    final meanGradeFactor = _mean(active.map((s) => s.gradeCostFactor));
    final double avgGapSpeed;
    if (meanGradeFactor != null && meanGradeFactor > 0.0) {
      avgGapSpeed = avgSpeed * meanGradeFactor;
    } else {
      avgGapSpeed = _mean(active.map((s) => s.gapSpeedMs)) ?? avgSpeed;
    }
    final avgGapPace = avgGapSpeed > 0.1 ? 1000.0 / avgGapSpeed : 0.0;

    final ngpSpeed = _computeNgp(active);

    double gain = 0.0;
    double loss = 0.0;
    for (int i = 1; i < active.length; i++) {
      if (active[i].segmentId != active[i - 1].segmentId) continue;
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

    final l0 =
        profile.effectiveLegLengthM > 0.1 ? profile.effectiveLegLengthM : 0.80;
    final refSpm = (152.0 + (6.5 * avgSpeed)) * math.sqrt(0.85 / l0) +
        activeRunType.coefficients.cadenceShiftSpm;

    final HealthPillarScores healthScores;
    final Map<String, MetricStatusZone> kpiStatusZones;
    final List<CoachingStrength> strengths;
    final List<CoachingPrescription> prescriptions;

    if (activeRunTypeMode == RunTypeMode.singleSession) {
      healthScores = _thresholdEvaluator.computeHealthScores(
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
      kpiStatusZones = const {};

      strengths = _virtualCoach.evaluateStrengths(
        profile: profile,
        runType: activeRunType,
        locale: locale,
        bLPct: avgGctBal,
        normKLeg: avgNormKLeg,
        decouplingPaHr: decoupling.paHrPercent,
        ori: avgOri,
        vrPct: avgVr,
        reGap: avgReGap,
        spm: avgCad,
        refSpm: refSpm,
        isStrydPower: isStryd,
      );

      prescriptions = _virtualCoach.evaluateRules(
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
    } else {
      healthScores = _thresholdEvaluator.computeHybridPerLapHealthScores(
        profile: profile,
        includedLapSummaries: includedLapSummaries,
        fallbackRunType: autoDetectedRunType,
        bLPct: avgGctBal,
        deltaTcLR: avgDeltaTcLR,
        deltaAsymShift: fatigueDrift.deltaAsymmetryShift,
        decouplingPaHr: decoupling.paHrPercent,
        decouplingPwHr: decoupling.pwHrPercent,
        bfdi: fatigueDrift.bfdi,
        isStrydPower: isStryd,
        fallbackNormKLeg: avgNormKLeg,
        fallbackNormKVert: avgNormKVert,
        fallbackSefPct: avgSef,
        fallbackDfPct: avgDf,
        fallbackGctMs: avgGct,
        fallbackTfMs: avgTf,
        fallbackSpm: avgCad,
        fallbackVrPct: avgVr,
        fallbackReGap: avgReGap,
        fallbackOri: avgOri,
        fallbackAvgSpeedMs: avgSpeed,
      );
      kpiStatusZones = _thresholdEvaluator.computePerLapKpiStatusZones(
        includedLapSummaries: includedLapSummaries,
        profile: profile,
        isStrydPower: isStryd,
        fallbackRunType: autoDetectedRunType,
      );

      final runningLaps =
          includedLapSummaries.where((l) => l.isRunningActiveLap).toList();
      double? overrideVrOptMax;
      double? overrideVrWarnMax;
      double? overrideNormKLegOptMin;
      double? overrideNormKLegWarnMin;
      if (runningLaps.isNotEmpty) {
        final totalActiveTime =
            runningLaps.fold<double>(0.0, (sum, l) => sum + l.activeRunningSec);
        if (totalActiveTime > 0.0) {
          double vrOpt = 0.0;
          double vrWarn = 0.0;
          double kLegOpt = 0.0;
          double kLegWarn = 0.0;
          for (final l in runningLaps) {
            final w = l.activeRunningSec / totalActiveTime;
            final coef = (l.effectiveRunType ?? autoDetectedRunType).coefficients;
            vrOpt += w * coef.vrOptMax;
            vrWarn += w * coef.vrWarnMax;
            kLegOpt += w * coef.normKLegOptMin;
            kLegWarn += w * coef.normKLegWarnMin;
          }
          overrideVrOptMax = vrOpt;
          overrideVrWarnMax = vrWarn;
          overrideNormKLegOptMin = kLegOpt;
          overrideNormKLegWarnMin = kLegWarn;
        }
      }

      final perLapRefSpm =
          _mean(active.map((s) => s.referenceCadenceSpm)) ?? refSpm;

      strengths = _virtualCoach.evaluateStrengths(
        profile: profile,
        runType: autoDetectedRunType,
        locale: locale,
        bLPct: avgGctBal,
        normKLeg: avgNormKLeg,
        decouplingPaHr: decoupling.paHrPercent,
        ori: avgOri,
        vrPct: avgVr,
        reGap: avgReGap,
        spm: avgCad,
        refSpm: perLapRefSpm,
        isStrydPower: isStryd,
        overrideVrOptMax: overrideVrOptMax,
        overrideNormKLegOptMin: overrideNormKLegOptMin,
      );

      prescriptions = _virtualCoach.evaluateRules(
        profile: profile,
        runType: autoDetectedRunType,
        locale: locale,
        isHillyCourse: isHillyCourse,
        ori: avgOri,
        spm: avgCad,
        refSpm: perLapRefSpm,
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
        overrideVrOptMax: overrideVrOptMax,
        overrideVrWarnMax: overrideVrWarnMax,
        overrideNormKLegOptMin: overrideNormKLegOptMin,
        overrideNormKLegWarnMin: overrideNormKLegWarnMin,
      );
    }

    return AnalyzedActivity(
      rawActivity: rawActivity,
      profile: profile,
      sessionRunType: activeRunType,
      autoDetectedRunType: autoDetectedRunType,
      isRunTypeManualOverride: isManualOverride,
      runTypeMode: activeRunTypeMode,
      recommendedRunTypeMode: recommendedRunTypeMode,
      isRunTypeModeManualOverride: isRunTypeModeManualOverride,
      autoDetectedLapRunTypes: autoDetectedLapRunTypes,
      kpiStatusZones: kpiStatusZones,
      isWorkBoutBfdi: isWorkBoutBfdi,
      samples: samples,
      autoKmSplits: autoSplits,
      garminLaps: includedLapSummaries,
      includedLapSummaries: includedLapSummaries,
      filterState: effectiveFilterState,
      editableLaps: effectiveEditableLaps,
      includedLaps: slice.includedLaps,
      lapSource: effectiveLapSource,
      contiguousBlocks: slice.blocks,
      discontinuities: slice.discontinuities,
      phaseSummaries: slice.phaseSummaries,
      rawTotalDistanceM: slice.rawTotalDistanceM,
      rawTotalElapsedSec: slice.rawTotalElapsedSec,
      rawTotalActiveSec: slice.rawTotalActiveSec,
      preExcludedActiveSec: slice.preExcludedActiveSec,
      hasExcludedLeadingWarmup: slice.hasExcludedLeadingWarmup,
      heuristicSuggestion: prepared.heuristicSuggestion,
      workoutName: rawActivity.workout?.name,
      workoutTargetModality: rawActivity.workoutTargetModality,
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
      avgGapPaceSecPerKm: avgGapPace,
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
      decouplingSteadySamples: steady,
      biomechanicalFatigueDriftIndex: fatigueDrift.bfdi,
      fatigueDriftLegStiffnessPercent: fatigueDrift.deltaKLegPct,
      fatigueDriftGctPercent: fatigueDrift.deltaGctPct,
      fatigueDriftVrPercent: fatigueDrift.deltaVrPct,
      fatigueDriftAsymmetryShiftPercent: fatigueDrift.deltaAsymmetryShift,
      t1GctMs: fatigueDrift.t1GctMs,
      t1LegStiffnessKNm: fatigueDrift.t1LegStiffnessKNm,
      t3GctMs: fatigueDrift.t3GctMs,
      t3LegStiffnessKNm: fatigueDrift.t3LegStiffnessKNm,
      effectiveWarmupGateSec: gEff,
      isWorkBoutDecoupling: isWorkBoutDecoupling,
      isShortDecouplingWindow: isShortDecouplingWindow,
      t1StartFrac: t1StartFrac,
      t1EndFrac: t1EndFrac,
      t3StartFrac: t3StartFrac,
      t3EndFrac: t3EndFrac,
      gpsTrackQuality: prepared.gpsTrackQuality,
      detectedHardware: prepared.detectedHardware,
      propulsionSummary: propulsionSummary,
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
      final repIdx =
          p == maxPoints - 1 ? n - 1 : (p == 0 ? 0 : (start + end) ~/ 2);

      double gapSum = 0.0;
      int gapCount = 0;
      double hrSum = 0.0;
      int hrCount = 0;
      for (int k = start; k < end; k++) {
        final r = fullCleaned[k];
        if (r.isRunningActive || r.speedMs > 0.5) {
          gapSum +=
              BiomechanicsEngine.computeGapSpeed(r.speedMs, r.gradePercent);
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

  /// Discontinuity-clamped, allocation-free 15s and 30s rolling averages (§10.4.2).
  static List<SamplePoint> _applyRollingAverages(List<SamplePoint> rawList) {
    final n = rawList.length;
    if (n == 0) return const [];

    final blockStarts = List<int>.filled(n, 0);
    final blockEnds = List<int>.filled(n, n - 1);
    int bStart = 0;
    for (int i = 1; i <= n; i++) {
      if (i == n || rawList[i].segmentId != rawList[bStart].segmentId) {
        final bEnd = i - 1;
        for (int k = bStart; k <= bEnd; k++) {
          blockStarts[k] = bStart;
          blockEnds[k] = bEnd;
        }
        bStart = i;
      }
    }

    final result = List<SamplePoint>.filled(n, rawList.first, growable: false);

    for (int i = 0; i < n; i++) {
      final s = rawList[i];
      final bLo = blockStarts[i];
      final bHi = blockEnds[i];

      // 15s centered rolling window clamped to [bLo, bHi]
      final start15 = math.max(bLo, i - 7);
      final end15 = math.min(bHi, i + 7);
      double speedSum = 0.0;
      int speedCount = 0;
      double hrSum = 0.0;
      int hrCount = 0;
      double pwrSum = 0.0;
      int pwrCount = 0;
      double cadSum = 0.0;
      int cadCount = 0;
      double voSum = 0.0;
      int voCount = 0;
      double gctSum = 0.0;
      int gctCount = 0;

      for (int k = start15; k <= end15; k++) {
        final w = rawList[k];
        speedSum += w.speedMs;
        speedCount++;
        if (w.heartRateBpm != null) {
          hrSum += w.heartRateBpm!;
          hrCount++;
        }
        if (w.powerWatts != null) {
          pwrSum += w.powerWatts!;
          pwrCount++;
        }
        if (w.cadenceSpm != null) {
          cadSum += w.cadenceSpm!;
          cadCount++;
        }
        if (w.verticalOscillationMm != null) {
          voSum += w.verticalOscillationMm!;
          voCount++;
        }
        if (w.stanceTimeMs != null) {
          gctSum += w.stanceTimeMs!;
          gctCount++;
        }
      }

      final smSpeed = speedCount > 0 ? speedSum / speedCount : s.speedMs;
      final smPace = smSpeed > 0.1 ? 1000.0 / smSpeed : 0.0;
      final smHr = hrCount > 0 ? hrSum / hrCount : null;
      final smPwr = pwrCount > 0 ? pwrSum / pwrCount : null;
      final smCad = cadCount > 0 ? cadSum / cadCount : null;
      final smVo = voCount > 0 ? voSum / voCount : null;
      final smGct = gctCount > 0 ? gctSum / gctCount : null;

      // 30s centered rolling window clamped to [bLo, bHi]
      final start30 = math.max(bLo, i - 15);
      final end30 = math.min(bHi, i + 15);
      double kLegSum = 0.0;
      int kLegCount = 0;
      double efGapSum = 0.0;
      int efGapCount = 0;
      double efPwrSum = 0.0;
      int efPwrCount = 0;
      double oriSum = 0.0;
      int oriCount = 0;

      for (int k = start30; k <= end30; k++) {
        final w = rawList[k];
        if (w.legStiffnessKNm != null) {
          kLegSum += w.legStiffnessKNm!;
          kLegCount++;
        }
        if (w.efficiencyFactorGap != null) {
          efGapSum += w.efficiencyFactorGap!;
          efGapCount++;
        }
        if (w.efficiencyFactorPower != null) {
          efPwrSum += w.efficiencyFactorPower!;
          efPwrCount++;
        }
        if (w.overstridingRiskIndex != null) {
          oriSum += w.overstridingRiskIndex!;
          oriCount++;
        }
      }

      result[i] = SamplePoint(
        index: s.index,
        lapIndex: s.lapIndex,
        segmentId: s.segmentId,
        timestamp: s.timestamp,
        elapsedSec: s.elapsedSec,
        rawElapsedSec: s.rawElapsedSec,
        distanceM: s.distanceM,
        rawDistanceM: s.rawDistanceM,
        speedMs: s.speedMs,
        paceSecPerKm: s.paceSecPerKm,
        altitudeM: s.altitudeM,
        gradePercent: s.gradePercent,
        latitudeDeg: s.latitudeDeg,
        longitudeDeg: s.longitudeDeg,
        isGpsValid: s.isGpsValid,
        isGpsTrackBreak: s.isGpsTrackBreak,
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
        smoothedLegStiffnessKNm: kLegCount > 0 ? kLegSum / kLegCount : null,
        smoothedEfGap: efGapCount > 0 ? efGapSum / efGapCount : null,
        smoothedEfPower: efPwrCount > 0 ? efPwrSum / efPwrCount : null,
        smoothedOri: oriCount > 0 ? oriSum / oriCount : null,
      );
    }

    return result;
  }

  /// Discontinuity-clamped 30s NGP across all included active samples (§10.4.2).
  static double _computeNgp(List<SamplePoint> activeSamples) {
    final n = activeSamples.length;
    if (n == 0) return 0.0;

    final blockStarts = List<int>.filled(n, 0);
    final blockEnds = List<int>.filled(n, n - 1);
    int bStart = 0;
    for (int i = 1; i <= n; i++) {
      if (i == n ||
          activeSamples[i].segmentId != activeSamples[bStart].segmentId) {
        final bEnd = i - 1;
        for (int k = bStart; k <= bEnd; k++) {
          blockStarts[k] = bStart;
          blockEnds[k] = bEnd;
        }
        bStart = i;
      }
    }

    double sum4th = 0.0;
    for (int i = 0; i < n; i++) {
      final start = math.max(blockStarts[i], i - 15);
      final end = math.min(blockEnds[i], i + 15);
      double gapSum = 0.0;
      for (int k = start; k <= end; k++) {
        gapSum += activeSamples[k].gapSpeedMs ?? activeSamples[k].speedMs;
      }
      final avgGap = gapSum / (end - start + 1);
      sum4th += math.pow(avgGap, 4);
    }
    return math.pow(sum4th / n, 0.25).toDouble();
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
