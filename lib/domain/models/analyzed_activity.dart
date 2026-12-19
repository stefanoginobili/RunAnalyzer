import 'dart:math' as math;

import 'coaching_insight.dart';
import 'detected_hardware.dart';
import 'editable_lap.dart';
import 'heuristic_phase_detection.dart';
import 'lap_filter_state.dart';
import 'lap_inspector_data.dart';
import 'propulsion_analysis.dart';
import 'raw_fit_activity.dart';
import 'runner_profile.dart';
import 'sample_point.dart';
import 'session_run_type.dart';
import 'split_summary.dart';

class PaceBucketSummary {
  final String label; // e.g. "5:15 - 5:30"
  final double minPaceSecPerKm;
  final double maxPaceSecPerKm;
  final int sampleCount;
  final double avgSpeedMs;
  final double? avgCadenceSpm;
  final double theoreticalCadenceSpm; // SPM_ref(v)
  final double? avgStanceTimeMs;
  final double theoreticalStanceTimeMs; // tc,ref(v)
  final double? avgStepLengthM;
  final double? avgVerticalOscillationCm;
  final double? avgVerticalRatioPercent;
  final double? avgLegStiffnessKNm;

  const PaceBucketSummary({
    required this.label,
    required this.minPaceSecPerKm,
    required this.maxPaceSecPerKm,
    required this.sampleCount,
    required this.avgSpeedMs,
    this.avgCadenceSpm,
    required this.theoreticalCadenceSpm,
    this.avgStanceTimeMs,
    required this.theoreticalStanceTimeMs,
    this.avgStepLengthM,
    this.avgVerticalOscillationCm,
    this.avgVerticalRatioPercent,
    this.avgLegStiffnessKNm,
  });
}

class AnalyzedActivity {
  final RawFitActivity rawActivity;
  final RunnerProfile profile;
  final SessionRunType sessionRunType;
  final SessionRunType autoDetectedRunType;
  final bool isRunTypeManualOverride;

  final List<SamplePoint> samples;
  final List<SplitSummary> autoKmSplits;
  final List<SplitSummary> garminLaps;
  final List<SplitSummary> includedLapSummaries;
  final HealthPillarScores healthScores;
  final List<CoachingStrength> coachingStrengths;
  final List<CoachingPrescription> coachingPrescriptions;
  final List<PaceBucketSummary> paceBuckets;

  // Macro Summary Aggregates (Strictly over included laps)
  final double totalDistanceM;
  final double totalElapsedSec;
  final double totalActiveSec;
  final double avgSpeedMs;
  final double avgPaceSecPerKm;
  final double avgGapSpeedMs;
  final double avgGapPaceSecPerKm;
  final double normalizedGradedSpeedMs; // v_NGP
  final double elevationGainM;
  final double elevationLossM;

  final double? avgHeartRateBpm;
  final double? maxHeartRateBpm;
  final double? avgPowerWatts;
  final double? maxPowerWatts;
  final double? normalizedPowerWatts;
  final double? avgCadenceSpm;
  final double? maxCadenceSpm;
  final double? avgStepLengthM;
  final double? avgVerticalOscillationCm;
  final double? avgVerticalRatioPercent;
  final double? avgStanceTimeMs;
  final double? avgFlightTimeMs;
  final double? avgStepDutyFactorPercent;
  final double? avgStrideDutyFactor;
  final double? avgStanceTimeBalancePercent;
  final double? avgContactTimeAsymmetryMs;

  final double? peakForceN;
  final double? peakForceBw;
  final double? verticalStiffnessKNm;
  final double? massNormalizedVerticalStiffness;
  final double? legStiffnessKNm;
  final double? massNormalizedLegStiffness;
  final double? sensorVerticalStiffnessKNm;

  final double? runningEffectiveness;
  final double? runningEffectivenessGap;
  final double? specificMechanicalCostJPerKgPerM;
  final double? stanceElasticFractionPercent;
  final double? propulsionEfficiencyRatio;
  final double? dimensionlessLegStiffness;
  final double? overstridingRiskIndex;

  // Durability & Decoupling
  final double? aerobicDecouplingPaHrPercent;
  final double? aerobicDecouplingPwHrPercent;
  final double? efGapHalf1;
  final double? efGapHalf2;
  final double? efPowerHalf1;
  final double? efPowerHalf2;
  final List<SamplePoint> decouplingSteadySamples;

  // Biomechanical Fatigue Drift (T1 vs T3 Iso-Pace)
  final double? biomechanicalFatigueDriftIndex; // BFDI 0..100
  final double? fatigueDriftLegStiffnessPercent; // Δk_leg %
  final double? fatigueDriftGctPercent; // Δt_c %
  final double? fatigueDriftVrPercent; // ΔVR %
  final double? fatigueDriftAsymmetryShiftPercent; // Δ|AI_GCT|

  // T1 & T3 Centroids for Scatter Plot
  final double? t1GctMs;
  final double? t1LegStiffnessKNm;
  final double? t3GctMs;
  final double? t3LegStiffnessKNm;

  // Sprint 7: Lap & Phase Filtering + Non-Contiguous Discontinuity Metadata
  final LapFilterState filterState;
  final List<EditableLap> editableLaps;
  final List<EditableLap> includedLaps;
  final LapSource lapSource;
  final List<ContiguousBlock> contiguousBlocks;
  final List<ExclusionDiscontinuity> discontinuities;
  final List<PhaseGroupSummary> phaseSummaries;
  final double rawTotalDistanceM;
  final double rawTotalElapsedSec;
  final double rawTotalActiveSec;
  final double preExcludedActiveSec;
  final bool hasExcludedLeadingWarmup;
  final HeuristicPhaseSuggestion? heuristicSuggestion;
  final String? workoutName;
  final WorkoutTargetModality workoutTargetModality;

  final double effectiveWarmupGateSec;
  final bool isWorkBoutDecoupling;
  final bool isShortDecouplingWindow;
  final double t1StartFrac;
  final double t1EndFrac;
  final double t3StartFrac;
  final double t3EndFrac;
  final GpsTrackQuality gpsTrackQuality;
  final DetectedHardwareProfile detectedHardware;

  // Sprint 13: Per-Lap Run Type mode & Hybrid Tier 1 calibration state
  final RunTypeMode runTypeMode;
  final RunTypeMode recommendedRunTypeMode;
  final bool isRunTypeModeManualOverride;
  final Map<int, SessionRunType> autoDetectedLapRunTypes;
  final Map<String, MetricStatusZone> kpiStatusZones;
  final bool isWorkBoutBfdi;

  // Sprint 15: Session Hip-Driven vs. Leg-Driven summary (null on no-RD/TCX)
  final SessionPropulsionSummary? propulsionSummary;

  const AnalyzedActivity({
    required this.rawActivity,
    required this.profile,
    required this.sessionRunType,
    required this.autoDetectedRunType,
    this.isRunTypeManualOverride = false,
    required this.samples,
    required this.autoKmSplits,
    required this.garminLaps,
    List<SplitSummary>? includedLapSummaries,
    required this.healthScores,
    required this.coachingStrengths,
    required this.coachingPrescriptions,
    required this.paceBuckets,
    required this.totalDistanceM,
    required this.totalElapsedSec,
    required this.totalActiveSec,
    required this.avgSpeedMs,
    required this.avgPaceSecPerKm,
    required this.avgGapSpeedMs,
    required this.avgGapPaceSecPerKm,
    required this.normalizedGradedSpeedMs,
    required this.elevationGainM,
    required this.elevationLossM,
    this.avgHeartRateBpm,
    this.maxHeartRateBpm,
    this.avgPowerWatts,
    this.maxPowerWatts,
    this.normalizedPowerWatts,
    this.avgCadenceSpm,
    this.maxCadenceSpm,
    this.avgStepLengthM,
    this.avgVerticalOscillationCm,
    this.avgVerticalRatioPercent,
    this.avgStanceTimeMs,
    this.avgFlightTimeMs,
    this.avgStepDutyFactorPercent,
    this.avgStrideDutyFactor,
    this.avgStanceTimeBalancePercent,
    this.avgContactTimeAsymmetryMs,
    this.peakForceN,
    this.peakForceBw,
    this.verticalStiffnessKNm,
    this.massNormalizedVerticalStiffness,
    this.legStiffnessKNm,
    this.massNormalizedLegStiffness,
    this.sensorVerticalStiffnessKNm,
    this.runningEffectiveness,
    this.runningEffectivenessGap,
    this.specificMechanicalCostJPerKgPerM,
    this.stanceElasticFractionPercent,
    this.propulsionEfficiencyRatio,
    this.dimensionlessLegStiffness,
    this.overstridingRiskIndex,
    this.aerobicDecouplingPaHrPercent,
    this.aerobicDecouplingPwHrPercent,
    this.efGapHalf1,
    this.efGapHalf2,
    this.efPowerHalf1,
    this.efPowerHalf2,
    this.decouplingSteadySamples = const [],
    this.biomechanicalFatigueDriftIndex,
    this.fatigueDriftLegStiffnessPercent,
    this.fatigueDriftGctPercent,
    this.fatigueDriftVrPercent,
    this.fatigueDriftAsymmetryShiftPercent,
    this.t1GctMs,
    this.t1LegStiffnessKNm,
    this.t3GctMs,
    this.t3LegStiffnessKNm,
    this.filterState = const LapFilterState(),
    this.editableLaps = const [],
    this.includedLaps = const [],
    this.lapSource = LapSource.fitOriginal,
    this.contiguousBlocks = const [],
    this.discontinuities = const [],
    this.phaseSummaries = const [],
    double? rawTotalDistanceM,
    double? rawTotalElapsedSec,
    double? rawTotalActiveSec,
    this.preExcludedActiveSec = 0.0,
    this.hasExcludedLeadingWarmup = false,
    this.heuristicSuggestion,
    this.workoutName,
    this.workoutTargetModality = WorkoutTargetModality.none,
    this.effectiveWarmupGateSec = 600.0,
    this.isWorkBoutDecoupling = false,
    this.isShortDecouplingWindow = false,
    this.t1StartFrac = 0.10,
    this.t1EndFrac = 0.35,
    this.t3StartFrac = 0.70,
    this.t3EndFrac = 0.95,
    this.gpsTrackQuality = const GpsTrackQuality.empty(),
    this.detectedHardware = const DetectedHardwareProfile.empty(),
    this.runTypeMode = RunTypeMode.singleSession,
    this.recommendedRunTypeMode = RunTypeMode.singleSession,
    this.isRunTypeModeManualOverride = false,
    this.autoDetectedLapRunTypes = const {},
    this.kpiStatusZones = const {},
    this.isWorkBoutBfdi = false,
    this.propulsionSummary,
  })  : includedLapSummaries = includedLapSummaries ?? garminLaps,
        rawTotalDistanceM = rawTotalDistanceM ?? totalDistanceM,
        rawTotalElapsedSec = rawTotalElapsedSec ?? totalElapsedSec,
        rawTotalActiveSec = rawTotalActiveSec ?? totalActiveSec;

  bool get isFiltered =>
      editableLaps.isNotEmpty && includedLaps.length < editableLaps.length;

  int get excludedLapCount =>
      math.max(0, editableLaps.length - includedLaps.length);

  double get excludedDistanceM =>
      math.max(0.0, rawTotalDistanceM - totalDistanceM);

  double get analyzedFraction => rawTotalDistanceM > 0.0
      ? (totalDistanceM / rawTotalDistanceM).clamp(0.0, 1.0)
      : 1.0;

  bool get hasDiscontinuities => discontinuities.isNotEmpty;

  bool get hasValidGpsTrack => gpsTrackQuality.hasValidGpsTrack;

  bool get hasInsufficientDecouplingData =>
      decouplingSteadySamples.length < 60 ||
      aerobicDecouplingPaHrPercent == null;

  bool get hasInsufficientBfdiData => biomechanicalFatigueDriftIndex == null;

  List<SamplePoint> get activeSamples =>
      samples.where((s) => s.isRunningActive).toList();
  List<SamplePoint> get steadyCardioSamples =>
      samples.where((s) => s.isSteadyCardioValid).toList();

  bool get isHillyCourse =>
      (elevationGainM /
          (totalDistanceM > 0 ? (totalDistanceM / 1000.0) : 1.0)) >=
      8.0;

  bool get isPerLapMode => runTypeMode == RunTypeMode.perLap;

  List<SessionRunType> get distinctActiveLapRunTypes {
    final runningTypes = includedLapSummaries
        .where((l) => l.isRunningActiveLap)
        .map((l) => l.effectiveRunType)
        .whereType<SessionRunType>()
        .toSet();
    final source = runningTypes.isNotEmpty
        ? runningTypes
        : includedLapSummaries
            .map((l) => l.effectiveRunType)
            .whereType<SessionRunType>()
            .toSet();
    final list = source.toList()
      ..sort((a, b) => a.intensityOrder.compareTo(b.intensityOrder));
    return list;
  }

  Map<SessionRunType, int> get includedLapRunTypeCounts {
    final counts = <SessionRunType, int>{};
    for (final summary in includedLapSummaries) {
      final rt = summary.effectiveRunType;
      if (rt != null) {
        counts[rt] = (counts[rt] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return const {};
    final entries = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        if (byCount != 0) return byCount;
        return b.key.intensityOrder.compareTo(a.key.intensityOrder);
      });
    return Map<SessionRunType, int>.fromEntries(entries);
  }

  double? get avgRightStanceTimeBalancePercent =>
      avgStanceTimeBalancePercent != null
          ? 100.0 - avgStanceTimeBalancePercent!
          : null;
}
