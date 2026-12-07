import 'raw_fit_activity.dart';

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
  })  : filteredStartDistanceM = filteredStartDistanceM ?? startDistanceM,
        filteredEndDistanceM = filteredEndDistanceM ?? endDistanceM;

  double? get avgRightStanceTimeBalancePercent =>
      avgStanceTimeBalancePercent != null
          ? 100.0 - avgStanceTimeBalancePercent!
          : null;
}
