enum MetricStatusZone {
  optimal,
  monitor,
  actionNeeded,
}

extension MetricStatusZoneExtension on MetricStatusZone {
  String get label {
    switch (this) {
      case MetricStatusZone.optimal:
        return 'Optimal';
      case MetricStatusZone.monitor:
        return 'Monitor';
      case MetricStatusZone.actionNeeded:
        return 'Action Needed';
    }
  }

  String get displayName => label;
}

enum PillarTelemetryScope {
  full,
  partialCadenceOnly,
  partialCardioOnly,
  partialGeneric,
  unavailable,
}

class PillarScoreDetail {
  final int? score;
  final double availableWeightFraction;
  final PillarTelemetryScope scope;

  const PillarScoreDetail({
    required this.score,
    required this.availableWeightFraction,
    required this.scope,
  });

  bool get isAvailable => score != null;
  bool get isPartial => isAvailable && availableWeightFraction < 0.999;
}

class HealthPillarScores {
  final int? overallScore; // 0..100 or null when 0 pillars available
  final int? springMassElasticity; // 20..100 or null
  final int? gaitPropulsionEconomy; // 20..100 or null
  final int? bilateralSymmetry; // 20..100 or null
  final int? cardiovascularNeuromuscularDurability; // 20..100 or null
  final PillarScoreDetail springDetail;
  final PillarScoreDetail economyDetail;
  final PillarScoreDetail symmetryDetail;
  final PillarScoreDetail durabilityDetail;

  HealthPillarScores({
    required this.overallScore,
    required this.springMassElasticity,
    required this.gaitPropulsionEconomy,
    required this.bilateralSymmetry,
    required this.cardiovascularNeuromuscularDurability,
    PillarScoreDetail? springDetail,
    PillarScoreDetail? economyDetail,
    PillarScoreDetail? symmetryDetail,
    PillarScoreDetail? durabilityDetail,
  })  : springDetail = springDetail ?? _defaultDetail(springMassElasticity),
        economyDetail = economyDetail ?? _defaultDetail(gaitPropulsionEconomy),
        symmetryDetail = symmetryDetail ?? _defaultDetail(bilateralSymmetry),
        durabilityDetail =
            durabilityDetail ?? _defaultDetail(cardiovascularNeuromuscularDurability);

  static PillarScoreDetail _defaultDetail(int? score) {
    if (score == null) {
      return const PillarScoreDetail(
        score: null,
        availableWeightFraction: 0.0,
        scope: PillarTelemetryScope.unavailable,
      );
    }
    return PillarScoreDetail(
      score: score,
      availableWeightFraction: 1.0,
      scope: PillarTelemetryScope.full,
    );
  }

  int get availablePillarCount {
    int count = 0;
    if (springMassElasticity != null) count++;
    if (gaitPropulsionEconomy != null) count++;
    if (bilateralSymmetry != null) count++;
    if (cardiovascularNeuromuscularDurability != null) count++;
    return count;
  }

  bool get isPartialTelemetry => availablePillarCount < 4;
}

class CoachingStrength {
  final String title;
  final String description;
  final String metricHighlight;

  const CoachingStrength({
    required this.title,
    required this.description,
    required this.metricHighlight,
  });
}

class CoachingPrescription {
  final String ruleId;
  final String title;
  final MetricStatusZone severity;
  final String diagnosis; // Layer 1: Plain-language diagnosis
  final List<String> mentalCues; // Layer 2: In-run mental cues
  final List<String> correctiveDrills; // Layer 3: Drills & strength training

  const CoachingPrescription({
    required this.ruleId,
    required this.title,
    required this.severity,
    required this.diagnosis,
    required this.mentalCues,
    required this.correctiveDrills,
  });
}
