import 'editable_lap.dart';
import 'propulsion_analysis.dart';
import 'raw_fit_activity.dart';
import 'session_run_type.dart';

class SplitSummary {
  final int splitIndex;
  final String name;
  final bool isGarminLap;
  final int? originalLapIndex;
  final int segmentId;
  final double startDistanceM;
  final double endDistanceM;
  final double filteredStartDistanceM;
  final double filteredEndDistanceM;
  final double distanceM;
  final LapPhase lapPhase;
  final double durationSec;
  final double avgSpeedMs;
  final double avgPaceSecPerKm;
  final double avgGapSpeedMs;
  final double avgGapPaceSecPerKm;
  final double avgGradePercent;
  final double? avgHeartRateBpm;
  final double? avgPowerWatts;
  final double? avgRunningEffectiveness;
  final double? avgCadenceSpm;
  final double? avgStepLengthM;
  final double? avgStanceTimeMs;
  final double? avgFlightTimeMs;
  final double? avgStepDutyFactorPercent;
  final double? avgVerticalOscillationCm;
  final double? avgVerticalRatioPercent;
  final double? avgStanceTimeBalancePercent; // % Left
  final double? avgLegStiffnessKNm;
  final double? avgOverstridingRiskIndex;
  final double elevationGainM;
  final double elevationLossM;

  // Sprint 13: Exact per-lap active aggregates & per-lap run-type metadata
  final double activeRunningSec;
  final int activeSampleCount;
  final double? avgVerticalStiffnessKNm;
  final double? avgMassNormalizedLegStiffness;
  final double? avgMassNormalizedVerticalStiffness;
  final double? avgPeakForceBw;
  final double? avgStanceElasticFractionPercent;
  final double? avgSpecificMechanicalCostJPerKgPerM;
  final SessionRunType? autoDetectedRunType;
  final SessionRunType? effectiveRunType;
  final bool isRunTypeManualOverride;

  // Sprint 15: Dynamic terrain slope tag & Hip-vs-Leg propulsion estimate
  final int activeRdSampleCount;
  final LapTerrainCategory? terrainCategory;
  final PropulsionEstimate? propulsion;

  const SplitSummary({
    required this.splitIndex,
    required this.name,
    this.isGarminLap = false,
    this.originalLapIndex,
    this.segmentId = 1,
    required this.startDistanceM,
    required this.endDistanceM,
    double? filteredStartDistanceM,
    double? filteredEndDistanceM,
    required this.distanceM,
    this.lapPhase = LapPhase.unknown,
    required this.durationSec,
    required this.avgSpeedMs,
    required this.avgPaceSecPerKm,
    required this.avgGapSpeedMs,
    required this.avgGapPaceSecPerKm,
    required this.avgGradePercent,
    this.avgHeartRateBpm,
    this.avgPowerWatts,
    this.avgRunningEffectiveness,
    this.avgCadenceSpm,
    this.avgStepLengthM,
    this.avgStanceTimeMs,
    this.avgFlightTimeMs,
    this.avgStepDutyFactorPercent,
    this.avgVerticalOscillationCm,
    this.avgVerticalRatioPercent,
    this.avgStanceTimeBalancePercent,
    this.avgLegStiffnessKNm,
    this.avgOverstridingRiskIndex,
    this.elevationGainM = 0.0,
    this.elevationLossM = 0.0,
    this.activeRunningSec = 0.0,
    this.activeSampleCount = 0,
    this.avgVerticalStiffnessKNm,
    this.avgMassNormalizedLegStiffness,
    this.avgMassNormalizedVerticalStiffness,
    this.avgPeakForceBw,
    this.avgStanceElasticFractionPercent,
    this.avgSpecificMechanicalCostJPerKgPerM,
    this.autoDetectedRunType,
    this.effectiveRunType,
    this.isRunTypeManualOverride = false,
    this.activeRdSampleCount = 0,
    this.terrainCategory,
    this.propulsion,
  })  : filteredStartDistanceM = filteredStartDistanceM ?? startDistanceM,
        filteredEndDistanceM = filteredEndDistanceM ?? endDistanceM;

  bool get isRunningActiveLap =>
      activeSampleCount > 0 && activeRunningSec > 0.0 && avgSpeedMs >= 1.80;

  double? get avgRightStanceTimeBalancePercent =>
      avgStanceTimeBalancePercent != null
          ? 100.0 - avgStanceTimeBalancePercent!
          : null;

  SplitSummary copyWithRunType({
    SessionRunType? autoDetectedRunType,
    SessionRunType? effectiveRunType,
    bool? isRunTypeManualOverride,
  }) {
    return SplitSummary(
      splitIndex: splitIndex,
      name: name,
      isGarminLap: isGarminLap,
      originalLapIndex: originalLapIndex,
      segmentId: segmentId,
      startDistanceM: startDistanceM,
      endDistanceM: endDistanceM,
      filteredStartDistanceM: filteredStartDistanceM,
      filteredEndDistanceM: filteredEndDistanceM,
      distanceM: distanceM,
      lapPhase: lapPhase,
      durationSec: durationSec,
      avgSpeedMs: avgSpeedMs,
      avgPaceSecPerKm: avgPaceSecPerKm,
      avgGapSpeedMs: avgGapSpeedMs,
      avgGapPaceSecPerKm: avgGapPaceSecPerKm,
      avgGradePercent: avgGradePercent,
      avgHeartRateBpm: avgHeartRateBpm,
      avgPowerWatts: avgPowerWatts,
      avgRunningEffectiveness: avgRunningEffectiveness,
      avgCadenceSpm: avgCadenceSpm,
      avgStepLengthM: avgStepLengthM,
      avgStanceTimeMs: avgStanceTimeMs,
      avgFlightTimeMs: avgFlightTimeMs,
      avgStepDutyFactorPercent: avgStepDutyFactorPercent,
      avgVerticalOscillationCm: avgVerticalOscillationCm,
      avgVerticalRatioPercent: avgVerticalRatioPercent,
      avgStanceTimeBalancePercent: avgStanceTimeBalancePercent,
      avgLegStiffnessKNm: avgLegStiffnessKNm,
      avgOverstridingRiskIndex: avgOverstridingRiskIndex,
      elevationGainM: elevationGainM,
      elevationLossM: elevationLossM,
      activeRunningSec: activeRunningSec,
      activeSampleCount: activeSampleCount,
      avgVerticalStiffnessKNm: avgVerticalStiffnessKNm,
      avgMassNormalizedLegStiffness: avgMassNormalizedLegStiffness,
      avgMassNormalizedVerticalStiffness: avgMassNormalizedVerticalStiffness,
      avgPeakForceBw: avgPeakForceBw,
      avgStanceElasticFractionPercent: avgStanceElasticFractionPercent,
      avgSpecificMechanicalCostJPerKgPerM: avgSpecificMechanicalCostJPerKgPerM,
      autoDetectedRunType: autoDetectedRunType ?? this.autoDetectedRunType,
      effectiveRunType: effectiveRunType ?? this.effectiveRunType,
      isRunTypeManualOverride:
          isRunTypeManualOverride ?? this.isRunTypeManualOverride,
      activeRdSampleCount: activeRdSampleCount,
      terrainCategory: terrainCategory,
      propulsion: propulsion,
    );
  }

  SplitSummary copyWithAnalysis({
    LapTerrainCategory? terrainCategory,
    PropulsionEstimate? propulsion,
  }) {
    return SplitSummary(
      splitIndex: splitIndex,
      name: name,
      isGarminLap: isGarminLap,
      originalLapIndex: originalLapIndex,
      segmentId: segmentId,
      startDistanceM: startDistanceM,
      endDistanceM: endDistanceM,
      filteredStartDistanceM: filteredStartDistanceM,
      filteredEndDistanceM: filteredEndDistanceM,
      distanceM: distanceM,
      lapPhase: lapPhase,
      durationSec: durationSec,
      avgSpeedMs: avgSpeedMs,
      avgPaceSecPerKm: avgPaceSecPerKm,
      avgGapSpeedMs: avgGapSpeedMs,
      avgGapPaceSecPerKm: avgGapPaceSecPerKm,
      avgGradePercent: avgGradePercent,
      avgHeartRateBpm: avgHeartRateBpm,
      avgPowerWatts: avgPowerWatts,
      avgRunningEffectiveness: avgRunningEffectiveness,
      avgCadenceSpm: avgCadenceSpm,
      avgStepLengthM: avgStepLengthM,
      avgStanceTimeMs: avgStanceTimeMs,
      avgFlightTimeMs: avgFlightTimeMs,
      avgStepDutyFactorPercent: avgStepDutyFactorPercent,
      avgVerticalOscillationCm: avgVerticalOscillationCm,
      avgVerticalRatioPercent: avgVerticalRatioPercent,
      avgStanceTimeBalancePercent: avgStanceTimeBalancePercent,
      avgLegStiffnessKNm: avgLegStiffnessKNm,
      avgOverstridingRiskIndex: avgOverstridingRiskIndex,
      elevationGainM: elevationGainM,
      elevationLossM: elevationLossM,
      activeRunningSec: activeRunningSec,
      activeSampleCount: activeSampleCount,
      avgVerticalStiffnessKNm: avgVerticalStiffnessKNm,
      avgMassNormalizedLegStiffness: avgMassNormalizedLegStiffness,
      avgMassNormalizedVerticalStiffness: avgMassNormalizedVerticalStiffness,
      avgPeakForceBw: avgPeakForceBw,
      avgStanceElasticFractionPercent: avgStanceElasticFractionPercent,
      avgSpecificMechanicalCostJPerKgPerM: avgSpecificMechanicalCostJPerKgPerM,
      autoDetectedRunType: autoDetectedRunType,
      effectiveRunType: effectiveRunType,
      isRunTypeManualOverride: isRunTypeManualOverride,
      activeRdSampleCount: activeRdSampleCount,
      terrainCategory: terrainCategory ?? this.terrainCategory,
      propulsion: propulsion ?? this.propulsion,
    );
  }
}
