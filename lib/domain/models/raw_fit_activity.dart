class RawRecord {
  final DateTime timestamp;
  final double? latitudeDeg;
  final double? longitudeDeg;
  final double? distanceM;
  final double? speedMs;
  final double? altitudeM;
  final double? gradePercent;
  final double? heartRateBpm;
  final double? cadenceSpm; // Step rate (both feet): 2 * (cadence + fractional/128)
  final double? powerWatts;
  final double? accumulatedPowerJoules;
  final double? verticalOscillationMm;
  final double? stanceTimePercent;
  final double? stanceTimeMs;
  final int? activityType;
  final double? verticalRatioPercent;
  final double? stanceTimeBalancePercent; // % Left
  final double? stepLengthMm;
  final double? temperatureCelsius;

  const RawRecord({
    required this.timestamp,
    this.latitudeDeg,
    this.longitudeDeg,
    this.distanceM,
    this.speedMs,
    this.altitudeM,
    this.gradePercent,
    this.heartRateBpm,
    this.cadenceSpm,
    this.powerWatts,
    this.accumulatedPowerJoules,
    this.verticalOscillationMm,
    this.stanceTimePercent,
    this.stanceTimeMs,
    this.activityType,
    this.verticalRatioPercent,
    this.stanceTimeBalancePercent,
    this.stepLengthMm,
    this.temperatureCelsius,
  });
}

class RawLap {
  final int lapIndex;
  final DateTime? startTime;
  final double totalElapsedTimeSec;
  final double totalTimerTimeSec;
  final double totalDistanceM;
  final double? avgSpeedMs;
  final double? maxSpeedMs;
  final double? avgHeartRateBpm;
  final double? maxHeartRateBpm;
  final double? avgCadenceSpm;
  final double? maxCadenceSpm;
  final double? avgPowerWatts;
  final double? maxPowerWatts;
  final double? avgVerticalOscillationMm;
  final double? avgStanceTimeMs;
  final double? avgStanceTimeBalancePercent;
  final double? avgStepLengthMm;
  final double? avgVerticalRatioPercent;
  final double? totalAscentM;
  final double? totalDescentM;

  const RawLap({
    required this.lapIndex,
    this.startTime,
    this.totalElapsedTimeSec = 0.0,
    this.totalTimerTimeSec = 0.0,
    this.totalDistanceM = 0.0,
    this.avgSpeedMs,
    this.maxSpeedMs,
    this.avgHeartRateBpm,
    this.maxHeartRateBpm,
    this.avgCadenceSpm,
    this.maxCadenceSpm,
    this.avgPowerWatts,
    this.maxPowerWatts,
    this.avgVerticalOscillationMm,
    this.avgStanceTimeMs,
    this.avgStanceTimeBalancePercent,
    this.avgStepLengthMm,
    this.avgVerticalRatioPercent,
    this.totalAscentM,
    this.totalDescentM,
  });
}

class RawSession {
  final DateTime? startTime;
  final double totalElapsedTimeSec;
  final double totalTimerTimeSec;
  final double totalDistanceM;
  final double? totalAscentM;
  final double? totalDescentM;
  final int? totalCaloriesKcal;
  final double? avgSpeedMs;
  final double? maxSpeedMs;
  final double? avgHeartRateBpm;
  final double? maxHeartRateBpm;
  final double? avgCadenceSpm;
  final double? maxCadenceSpm;
  final double? avgPowerWatts;
  final double? maxPowerWatts;
  final double? normalizedPowerWatts;
  final double? avgVerticalOscillationMm;
  final double? avgStanceTimeMs;
  final double? avgStanceTimePercent;
  final double? avgStanceTimeBalancePercent;
  final double? avgVerticalRatioPercent;
  final double? avgStepLengthMm;
  final double? aerobicTrainingEffect;
  final double? anaerobicTrainingEffect;
  final int? sport;
  final int? subSport;

  const RawSession({
    this.startTime,
    this.totalElapsedTimeSec = 0.0,
    this.totalTimerTimeSec = 0.0,
    this.totalDistanceM = 0.0,
    this.totalAscentM,
    this.totalDescentM,
    this.totalCaloriesKcal,
    this.avgSpeedMs,
    this.maxSpeedMs,
    this.avgHeartRateBpm,
    this.maxHeartRateBpm,
    this.avgCadenceSpm,
    this.maxCadenceSpm,
    this.avgPowerWatts,
    this.maxPowerWatts,
    this.normalizedPowerWatts,
    this.avgVerticalOscillationMm,
    this.avgStanceTimeMs,
    this.avgStanceTimePercent,
    this.avgStanceTimeBalancePercent,
    this.avgVerticalRatioPercent,
    this.avgStepLengthMm,
    this.aerobicTrainingEffect,
    this.anaerobicTrainingEffect,
    this.sport,
    this.subSport,
  });
}

class RawDeviceInfo {
  final int? deviceIndex;
  final int? deviceType;
  final int? manufacturerId;
  final int? productId;
  final int? serialNumber;
  final double? softwareVersion;
  final int? batteryStatus;
  final int? sourceType;
  final String? sensorRoleName;

  const RawDeviceInfo({
    this.deviceIndex,
    this.deviceType,
    this.manufacturerId,
    this.productId,
    this.serialNumber,
    this.softwareVersion,
    this.batteryStatus,
    this.sourceType,
    this.sensorRoleName,
  });

  String get displayName {
    if (sensorRoleName != null && sensorRoleName!.isNotEmpty) {
      return sensorRoleName!;
    }
    if (deviceType == 120) return 'Heart Rate Strap (ANT+)';
    if (deviceType == 124) return 'Running Dynamics Pod / Footpod';
    if (manufacturerId == 1) return 'Garmin Device (Product $productId)';
    return 'Sensor #${deviceIndex ?? 0} (Type $deviceType)';
  }
}

class RawUserProfile {
  final double? weightKg;
  final double? heightM;
  final int? gender;
  final int? ageYears;
  final double? restingHeartRateBpm;

  const RawUserProfile({
    this.weightKg,
    this.heightM,
    this.gender,
    this.ageYears,
    this.restingHeartRateBpm,
  });
}

class RawZonesTarget {
  final double? maxHeartRateBpm;
  final double? thresholdHeartRateBpm;
  final double? functionalThresholdPowerWatts;

  const RawZonesTarget({
    this.maxHeartRateBpm,
    this.thresholdHeartRateBpm,
    this.functionalThresholdPowerWatts,
  });
}

class RawFitActivity {
  final String fileName;
  final int fileSizeBytes;
  final DateTime parsedAt;
  final RawSession? session;
  final List<RawLap> laps;
  final List<RawRecord> records;
  final List<RawDeviceInfo> devices;
  final RawUserProfile? userProfile;
  final RawZonesTarget? zonesTarget;
  final List<double> rrIntervalsMs;

  const RawFitActivity({
    required this.fileName,
    required this.fileSizeBytes,
    required this.parsedAt,
    this.session,
    this.laps = const [],
    this.records = const [],
    this.devices = const [],
    this.userProfile,
    this.zonesTarget,
    this.rrIntervalsMs = const [],
  });

  bool get hasHeartRate => records.any((r) => r.heartRateBpm != null);
  bool get hasPower => records.any((r) => r.powerWatts != null);
  bool get hasCadence => records.any((r) => r.cadenceSpm != null);
  bool get hasRunningDynamics => records.any((r) => r.stanceTimeMs != null || r.verticalOscillationMm != null);
  bool get hasGctBalance => records.any((r) => r.stanceTimeBalancePercent != null);
}
