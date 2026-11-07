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

class HealthPillarScores {
  final int overallScore; // 0..100
  final int springMassElasticity; // 0..100
  final int gaitPropulsionEconomy; // 0..100
  final int bilateralSymmetry; // 0..100
  final int cardiovascularNeuromuscularDurability; // 0..100

  const HealthPillarScores({
    required this.overallScore,
    required this.springMassElasticity,
    required this.gaitPropulsionEconomy,
    required this.bilateralSymmetry,
    required this.cardiovascularNeuromuscularDurability,
  });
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
