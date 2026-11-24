enum SensorPlacementTier {
  tier1PelvicCoM,
  tier2ThoracicStrap,
  tier3Footpod,
  tier4WristOnly,
}

extension SensorPlacementTierExtension on SensorPlacementTier {
  String get displayName {
    switch (this) {
      case SensorPlacementTier.tier1PelvicCoM:
        return 'Tier 1 — Waist / Pelvic CoM (Gold Standard)';
      case SensorPlacementTier.tier2ThoracicStrap:
        return 'Tier 2 — Chest / Thoracic Strap';
      case SensorPlacementTier.tier3Footpod:
        return 'Tier 3 — Footpod / Shoe Sensor';
      case SensorPlacementTier.tier4WristOnly:
        return 'Tier 4 — Wrist-Only Optical / Wearable';
    }
  }

  String get shortBadge {
    switch (this) {
      case SensorPlacementTier.tier1PelvicCoM:
        return 'Tier 1 CoM (High Confidence)';
      case SensorPlacementTier.tier2ThoracicStrap:
        return 'Tier 2 Chest (High Confidence)';
      case SensorPlacementTier.tier3Footpod:
        return 'Tier 3 Footpod (Moderate)';
      case SensorPlacementTier.tier4WristOnly:
        return 'Tier 4 Wrist (Estimated)';
    }
  }
}

class RunnerProfile {
  final String id;
  final String name;
  final double weightKg;
  final double heightCm;
  final double? explicitLegLengthCm;
  final int restingHr;
  final int maxHr;
  final int lthr;
  final double thresholdPaceSecPerKm; // 275.0 = 4:35/km
  final double? rFtpWatts;
  final String watchModel;
  final String hrSensorModel;
  final String dynamicsSensorModel;
  final SensorPlacementTier sensorTier;

  const RunnerProfile({
    required this.id,
    required this.name,
    required this.weightKg,
    required this.heightCm,
    this.explicitLegLengthCm,
    required this.restingHr,
    required this.maxHr,
    required this.lthr,
    required this.thresholdPaceSecPerKm,
    this.rFtpWatts,
    required this.watchModel,
    required this.hrSensorModel,
    required this.dynamicsSensorModel,
    required this.sensorTier,
  });

  double get heightM => heightCm / 100.0;

  /// Effective standing leg length L0 (in meters):
  /// Uses explicit measurement if configured, otherwise falls back to Winter (2009) model: 0.530 * H.
  double get effectiveLegLengthM {
    if (explicitLegLengthCm != null && explicitLegLengthCm! > 0) {
      return explicitLegLengthCm! / 100.0;
    }
    return 0.530 * heightM;
  }

  double get thresholdSpeedMs => 1000.0 / thresholdPaceSecPerKm;

  static RunnerProfile defaultReferenceProfile() {
    return const RunnerProfile(
      id: 'default-epix2pro-hrm200-rdpod',
      name: 'Default Runner (Epix 2 Pro + HRM-200 + RD Pod)',
      weightKg: 91.0,
      heightCm: 172.0,
      explicitLegLengthCm: 80.0,
      restingHr: 40,
      maxHr: 180,
      lthr: 165,
      thresholdPaceSecPerKm: 275.0, // 4:35 /km
      rFtpWatts: null,
      watchModel: 'Garmin Epix 2 Pro',
      hrSensorModel: 'Garmin HRM-200 Chest Strap',
      dynamicsSensorModel: 'Garmin Running Dynamics Pod',
      sensorTier: SensorPlacementTier.tier1PelvicCoM,
    );
  }

  RunnerProfile copyWith({
    String? id,
    String? name,
    double? weightKg,
    double? heightCm,
    double? explicitLegLengthCm,
    bool clearExplicitLegLength = false,
    int? restingHr,
    int? maxHr,
    int? lthr,
    double? thresholdPaceSecPerKm,
    double? rFtpWatts,
    bool clearRFtpWatts = false,
    String? watchModel,
    String? hrSensorModel,
    String? dynamicsSensorModel,
    SensorPlacementTier? sensorTier,
  }) {
    return RunnerProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      weightKg: weightKg ?? this.weightKg,
      heightCm: heightCm ?? this.heightCm,
      explicitLegLengthCm: clearExplicitLegLength ? null : (explicitLegLengthCm ?? this.explicitLegLengthCm),
      restingHr: restingHr ?? this.restingHr,
      maxHr: maxHr ?? this.maxHr,
      lthr: lthr ?? this.lthr,
      thresholdPaceSecPerKm: thresholdPaceSecPerKm ?? this.thresholdPaceSecPerKm,
      rFtpWatts: clearRFtpWatts ? null : (rFtpWatts ?? this.rFtpWatts),
      watchModel: watchModel ?? this.watchModel,
      hrSensorModel: hrSensorModel ?? this.hrSensorModel,
      dynamicsSensorModel: dynamicsSensorModel ?? this.dynamicsSensorModel,
      sensorTier: sensorTier ?? this.sensorTier,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'weightKg': weightKg,
      'heightCm': heightCm,
      'explicitLegLengthCm': explicitLegLengthCm,
      'restingHr': restingHr,
      'maxHr': maxHr,
      'lthr': lthr,
      'thresholdPaceSecPerKm': thresholdPaceSecPerKm,
      'rFtpWatts': rFtpWatts,
      'watchModel': watchModel,
      'hrSensorModel': hrSensorModel,
      'dynamicsSensorModel': dynamicsSensorModel,
      'sensorTier': sensorTier.index,
    };
  }

  factory RunnerProfile.fromJson(Map<String, dynamic> json) {
    return RunnerProfile(
      id: json['id'] as String? ?? 'profile-${DateTime.now().millisecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Runner Profile',
      weightKg: (json['weightKg'] as num?)?.toDouble() ?? 91.0,
      heightCm: (json['heightCm'] as num?)?.toDouble() ?? 172.0,
      explicitLegLengthCm: (json['explicitLegLengthCm'] as num?)?.toDouble(),
      restingHr: (json['restingHr'] as num?)?.toInt() ?? 40,
      maxHr: (json['maxHr'] as num?)?.toInt() ?? 180,
      lthr: (json['lthr'] as num?)?.toInt() ?? 165,
      thresholdPaceSecPerKm: (json['thresholdPaceSecPerKm'] as num?)?.toDouble() ?? 275.0,
      rFtpWatts: (json['rFtpWatts'] as num?)?.toDouble(),
      watchModel: json['watchModel'] as String? ?? 'Garmin Epix 2 Pro',
      hrSensorModel: json['hrSensorModel'] as String? ?? 'Garmin HRM-200 Chest Strap',
      dynamicsSensorModel: json['dynamicsSensorModel'] as String? ?? 'Garmin Running Dynamics Pod',
      sensorTier: SensorPlacementTier.values[json['sensorTier'] as int? ?? 0],
    );
  }
}
