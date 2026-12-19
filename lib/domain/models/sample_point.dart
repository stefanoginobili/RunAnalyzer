class SamplePoint {
  final int index;
  final int lapIndex;
  final int segmentId;
  final DateTime timestamp;
  final double elapsedSec;
  final double rawElapsedSec;
  final double distanceM;
  final double rawDistanceM;
  final double speedMs;
  final double paceSecPerKm;
  final double altitudeM;
  final double gradePercent;
  final double? latitudeDeg;
  final double? longitudeDeg;
  final bool isGpsValid;
  final bool isGpsTrackBreak;
  final double? heartRateBpm;
  final double? cadenceSpm;
  final double? powerWatts;
  final double? verticalOscillationMm;
  final double? stanceTimeMs;
  final double? flightTimeMs;
  final double? stepPeriodMs;
  final double? aerialToContactRatio;
  final double? stepDutyFactorPercent;
  final double? strideDutyFactor;
  final double? stanceTimeBalancePercent; // % Left
  final double? rightStanceTimeBalancePercent; // % Right
  final double? contactTimeAsymmetryMs;
  final double? asymmetryIndexPercent;
  final double? stepLengthMm;
  final double? heightNormalizedStepLength;
  final double? legNormalizedStepLength;
  final double? verticalRatioPercent;
  final double? peakForceN;
  final double? peakForceBw;
  final double? stanceCoMDisplacementM;
  final double? legCompressionM;
  final double? verticalStiffnessKNm;
  final double? massNormalizedVerticalStiffness;
  final double? legStiffnessKNm;
  final double? massNormalizedLegStiffness;
  final double? sensorVerticalStiffnessKNm;
  final double? gradeCostFactor;
  final double? gapSpeedMs;
  final double? gapPaceSecPerKm;
  final double? runningEffectiveness;
  final double? gradeAdjustedRunningEffectiveness;
  final double? specificMechanicalCostJPerKgPerM;
  final double? stanceElasticFractionPercent;
  final double? propulsionEfficiencyRatio;
  final double? dimensionlessLegStiffness;
  final double? referenceCadenceSpm;
  final double? stanceExcursionRatio;
  final double? overstridingRiskIndex;
  final double? efficiencyFactorGap;
  final double? efficiencyFactorPower;

  // Validity flags
  final bool isValidSample;
  final bool isRunningActive;
  final bool isSteadyCardioValid;

  // Smoothed streams (15s/30s rolling averages)
  final double? smoothedSpeedMs;
  final double? smoothedPaceSecPerKm;
  final double? smoothedHeartRateBpm;
  final double? smoothedPowerWatts;
  final double? smoothedCadenceSpm;
  final double? smoothedVerticalOscillationMm;
  final double? smoothedStanceTimeMs;
  final double? smoothedLegStiffnessKNm;
  final double? smoothedEfGap;
  final double? smoothedEfPower;
  final double? smoothedOri;
  // Sprint 15: Hip-Driven vs. Leg-Driven propulsion likelihood track
  final double? rawHipDrivePercent;
  final double? smoothedHipDrivePercent;

  const SamplePoint({
    required this.index,
    this.lapIndex = 1,
    this.segmentId = 1,
    required this.timestamp,
    required this.elapsedSec,
    double? rawElapsedSec,
    required this.distanceM,
    double? rawDistanceM,
    required this.speedMs,
    required this.paceSecPerKm,
    required this.altitudeM,
    required this.gradePercent,
    this.latitudeDeg,
    this.longitudeDeg,
    this.isGpsValid = false,
    this.isGpsTrackBreak = false,
    this.heartRateBpm,
    this.cadenceSpm,
    this.powerWatts,
    this.verticalOscillationMm,
    this.stanceTimeMs,
    this.flightTimeMs,
    this.stepPeriodMs,
    this.aerialToContactRatio,
    this.stepDutyFactorPercent,
    this.strideDutyFactor,
    this.stanceTimeBalancePercent,
    this.rightStanceTimeBalancePercent,
    this.contactTimeAsymmetryMs,
    this.asymmetryIndexPercent,
    this.stepLengthMm,
    this.heightNormalizedStepLength,
    this.legNormalizedStepLength,
    this.verticalRatioPercent,
    this.peakForceN,
    this.peakForceBw,
    this.stanceCoMDisplacementM,
    this.legCompressionM,
    this.verticalStiffnessKNm,
    this.massNormalizedVerticalStiffness,
    this.legStiffnessKNm,
    this.massNormalizedLegStiffness,
    this.sensorVerticalStiffnessKNm,
    this.gradeCostFactor,
    this.gapSpeedMs,
    this.gapPaceSecPerKm,
    this.runningEffectiveness,
    this.gradeAdjustedRunningEffectiveness,
    this.specificMechanicalCostJPerKgPerM,
    this.stanceElasticFractionPercent,
    this.propulsionEfficiencyRatio,
    this.dimensionlessLegStiffness,
    this.referenceCadenceSpm,
    this.stanceExcursionRatio,
    this.overstridingRiskIndex,
    this.efficiencyFactorGap,
    this.efficiencyFactorPower,
    this.isValidSample = true,
    this.isRunningActive = true,
    this.isSteadyCardioValid = false,
    this.smoothedSpeedMs,
    this.smoothedPaceSecPerKm,
    this.smoothedHeartRateBpm,
    this.smoothedPowerWatts,
    this.smoothedCadenceSpm,
    this.smoothedVerticalOscillationMm,
    this.smoothedStanceTimeMs,
    this.smoothedLegStiffnessKNm,
    this.smoothedEfGap,
    this.smoothedEfPower,
    this.smoothedOri,
    this.rawHipDrivePercent,
    this.smoothedHipDrivePercent,
  })  : rawDistanceM = rawDistanceM ?? distanceM,
        rawElapsedSec = rawElapsedSec ?? elapsedSec;

  double get filteredDistanceM => distanceM;
  double get filteredElapsedSec => elapsedSec;
  double? get verticalOscillationCm => verticalOscillationMm != null ? verticalOscillationMm! / 10.0 : null;
  double? get stepLengthM => stepLengthMm != null ? stepLengthMm! / 1000.0 : null;

  SamplePoint copyWith({
    double? distanceM,
    double? rawHipDrivePercent,
    double? smoothedHipDrivePercent,
  }) {
    return SamplePoint(
      index: index,
      lapIndex: lapIndex,
      segmentId: segmentId,
      timestamp: timestamp,
      elapsedSec: elapsedSec,
      rawElapsedSec: rawElapsedSec,
      distanceM: distanceM ?? this.distanceM,
      rawDistanceM: rawDistanceM,
      speedMs: speedMs,
      paceSecPerKm: paceSecPerKm,
      altitudeM: altitudeM,
      gradePercent: gradePercent,
      latitudeDeg: latitudeDeg,
      longitudeDeg: longitudeDeg,
      isGpsValid: isGpsValid,
      isGpsTrackBreak: isGpsTrackBreak,
      heartRateBpm: heartRateBpm,
      cadenceSpm: cadenceSpm,
      powerWatts: powerWatts,
      verticalOscillationMm: verticalOscillationMm,
      stanceTimeMs: stanceTimeMs,
      flightTimeMs: flightTimeMs,
      stepPeriodMs: stepPeriodMs,
      aerialToContactRatio: aerialToContactRatio,
      stepDutyFactorPercent: stepDutyFactorPercent,
      strideDutyFactor: strideDutyFactor,
      stanceTimeBalancePercent: stanceTimeBalancePercent,
      rightStanceTimeBalancePercent: rightStanceTimeBalancePercent,
      contactTimeAsymmetryMs: contactTimeAsymmetryMs,
      asymmetryIndexPercent: asymmetryIndexPercent,
      stepLengthMm: stepLengthMm,
      heightNormalizedStepLength: heightNormalizedStepLength,
      legNormalizedStepLength: legNormalizedStepLength,
      verticalRatioPercent: verticalRatioPercent,
      peakForceN: peakForceN,
      peakForceBw: peakForceBw,
      stanceCoMDisplacementM: stanceCoMDisplacementM,
      legCompressionM: legCompressionM,
      verticalStiffnessKNm: verticalStiffnessKNm,
      massNormalizedVerticalStiffness: massNormalizedVerticalStiffness,
      legStiffnessKNm: legStiffnessKNm,
      massNormalizedLegStiffness: massNormalizedLegStiffness,
      sensorVerticalStiffnessKNm: sensorVerticalStiffnessKNm,
      gradeCostFactor: gradeCostFactor,
      gapSpeedMs: gapSpeedMs,
      gapPaceSecPerKm: gapPaceSecPerKm,
      runningEffectiveness: runningEffectiveness,
      gradeAdjustedRunningEffectiveness: gradeAdjustedRunningEffectiveness,
      specificMechanicalCostJPerKgPerM: specificMechanicalCostJPerKgPerM,
      stanceElasticFractionPercent: stanceElasticFractionPercent,
      propulsionEfficiencyRatio: propulsionEfficiencyRatio,
      dimensionlessLegStiffness: dimensionlessLegStiffness,
      referenceCadenceSpm: referenceCadenceSpm,
      stanceExcursionRatio: stanceExcursionRatio,
      overstridingRiskIndex: overstridingRiskIndex,
      efficiencyFactorGap: efficiencyFactorGap,
      efficiencyFactorPower: efficiencyFactorPower,
      isValidSample: isValidSample,
      isRunningActive: isRunningActive,
      isSteadyCardioValid: isSteadyCardioValid,
      smoothedSpeedMs: smoothedSpeedMs,
      smoothedPaceSecPerKm: smoothedPaceSecPerKm,
      smoothedHeartRateBpm: smoothedHeartRateBpm,
      smoothedPowerWatts: smoothedPowerWatts,
      smoothedCadenceSpm: smoothedCadenceSpm,
      smoothedVerticalOscillationMm: smoothedVerticalOscillationMm,
      smoothedStanceTimeMs: smoothedStanceTimeMs,
      smoothedLegStiffnessKNm: smoothedLegStiffnessKNm,
      smoothedEfGap: smoothedEfGap,
      smoothedEfPower: smoothedEfPower,
      smoothedOri: smoothedOri,
      rawHipDrivePercent: rawHipDrivePercent ?? this.rawHipDrivePercent,
      smoothedHipDrivePercent:
          smoothedHipDrivePercent ?? this.smoothedHipDrivePercent,
    );
  }
}
