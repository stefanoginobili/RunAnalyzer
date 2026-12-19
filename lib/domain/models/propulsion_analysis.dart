/// Confidence tier for the estimated Hip-Driven vs. Leg-Driven propulsion model (§18.3.1).
enum PropulsionConfidence {
  high,
  estimatedWrist,
  unavailable,
}

/// Dominant running propulsion pattern bias classification (§18.3.3).
enum PropulsionPatternBias {
  hipDriven,
  balanced,
  legDriven;

  static const double hipDrivenMinPercent = 58.0;
  static const double legDrivenMaxPercent = 42.0;

  static PropulsionPatternBias fromHipPercent(double hipDrivePercent) {
    if (hipDrivePercent >= hipDrivenMinPercent) {
      return PropulsionPatternBias.hipDriven;
    }
    if (hipDrivePercent <= legDrivenMaxPercent) {
      return PropulsionPatternBias.legDriven;
    }
    return PropulsionPatternBias.balanced;
  }
}

/// Five standardized biomechanical factors contributing to propulsion likelihood (§18.3.2).
enum PropulsionFactor {
  brakingCompactness, // j = 1 (ORI)
  horizontalProjection, // j = 2 (VR + VO/L0)
  legStiffness, // j = 3 (k_leg / m)
  stanceCrispness, // j = 4 (GCT + DF_step)
  propulsionEffectiveness, // j = 5 (RE_GAP, optional)
}

/// Direction of a single factor's pull in log-odds space.
enum PropulsionDirection {
  hip,
  leg,
}

/// Single ranked biomechanical driver explaining a lap's propulsion estimate (§18.3.4).
class PropulsionDriver {
  final PropulsionFactor factor;
  final PropulsionDirection direction;
  final double signedContribution;
  final double observedValue;

  const PropulsionDriver({
    required this.factor,
    required this.direction,
    required this.signedContribution,
    required this.observedValue,
  });

  double get magnitude => signedContribution.abs();
}

/// Immutable per-lap or per-unit propulsion likelihood estimate (§18.3.2–§18.3.4).
class PropulsionEstimate {
  final double hipDrivePercent;
  final double legDrivePercent;
  final double logOddsZ;
  final PropulsionPatternBias patternBias;
  final PropulsionConfidence confidence;
  final bool hasPowerFactor;
  final bool isSteepSlopeContext;
  final List<PropulsionDriver> topDrivers;
  final Map<PropulsionFactor, double> effectiveWeights;

  const PropulsionEstimate({
    required this.hipDrivePercent,
    required this.legDrivePercent,
    required this.logOddsZ,
    required this.patternBias,
    required this.confidence,
    required this.hasPowerFactor,
    required this.isSteepSlopeContext,
    this.topDrivers = const [],
    this.effectiveWeights = const {},
  });
}

/// Active-time-weighted session summary for Chart 8's top split bar (§18.3.3).
class SessionPropulsionSummary {
  final double hipDrivePercent;
  final double legDrivePercent;
  final PropulsionPatternBias patternBias;
  final PropulsionConfidence confidence;
  final int evaluatedLapCount;
  final int totalIncludedLapCount;
  final bool hasPowerFactor;
  final int validRollingSampleCount;

  const SessionPropulsionSummary({
    required this.hipDrivePercent,
    required this.legDrivePercent,
    required this.patternBias,
    required this.confidence,
    required this.evaluatedLapCount,
    required this.totalIncludedLapCount,
    required this.hasPowerFactor,
    this.validRollingSampleCount = 0,
  });
}
