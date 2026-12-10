import '../services/fit_device_registry.dart';
import 'detected_hardware.dart';

enum WorkoutTargetModality {
  pace,
  heartRate,
  power,
  cadence,
  open,
  mixed,
  none;

  static WorkoutTargetModality fromFitTargetType(int? targetType) {
    switch (targetType) {
      case 0:
        return WorkoutTargetModality.pace;
      case 1:
        return WorkoutTargetModality.heartRate;
      case 2:
        return WorkoutTargetModality.open;
      case 3:
        return WorkoutTargetModality.cadence;
      case 4:
        return WorkoutTargetModality.power;
      case null:
        return WorkoutTargetModality.none;
      default:
        return WorkoutTargetModality.open;
    }
  }
}

enum LapPhase {
  warmup,
  active,
  rest,
  recovery,
  cooldown,
  interval,
  other,
  unknown;

  static LapPhase fromFitIntensity(int? intensity) {
    switch (intensity) {
      case 0:
        return LapPhase.active;
      case 1:
        return LapPhase.rest;
      case 2:
        return LapPhase.warmup;
      case 3:
        return LapPhase.cooldown;
      case 4:
        return LapPhase.recovery;
      case 5:
        return LapPhase.interval;
      case 6:
        return LapPhase.other;
      default:
        return LapPhase.unknown;
    }
  }
}

class RawWorkout {
  final String? name;
  final int? sport;
  final int? numValidSteps;

  const RawWorkout({
    this.name,
    this.sport,
    this.numValidSteps,
  });
}

class RawWorkoutStep {
  final int messageIndex;
  final String? stepName;
  final int? durationType;
  final int? durationValue;
  final int? targetType;
  final int? targetValue;
  final int? customTargetValueLow;
  final int? customTargetValueHigh;
  final int? intensity;

  const RawWorkoutStep({
    required this.messageIndex,
    this.stepName,
    this.durationType,
    this.durationValue,
    this.targetType,
    this.targetValue,
    this.customTargetValueLow,
    this.customTargetValueHigh,
    this.intensity,
  });

  LapPhase get phase => LapPhase.fromFitIntensity(intensity);
}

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
  final int? messageIndex;
  final DateTime? startTime;
  final DateTime? endTime;
  final double totalElapsedTimeSec;
  final double totalTimerTimeSec;
  final double totalDistanceM;
  final int? intensity;
  final int? lapTrigger;
  final int? wktStepIndex;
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
    this.messageIndex,
    this.startTime,
    this.endTime,
    this.totalElapsedTimeSec = 0.0,
    this.totalTimerTimeSec = 0.0,
    this.totalDistanceM = 0.0,
    this.intensity,
    this.lapTrigger,
    this.wktStepIndex,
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

  LapPhase get phase => LapPhase.fromFitIntensity(intensity);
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

class RawFileId {
  final int? type;
  final int? manufacturerId;
  final int? productId;
  final int? serialNumber;
  final String? productName;

  const RawFileId({
    this.type,
    this.manufacturerId,
    this.productId,
    this.serialNumber,
    this.productName,
  });
}

class RawPairedSensorInfo {
  final int? antSensorId;
  final String? friendlyName;
  final int? productId;
  final int? manufacturerId;
  final double? softwareVersion;
  final String? macAddressHex;
  final int? sensorTypeCode;
  final int? connectionType;
  final int? serialNumber;

  const RawPairedSensorInfo({
    this.antSensorId,
    this.friendlyName,
    this.productId,
    this.manufacturerId,
    this.softwareVersion,
    this.macAddressHex,
    this.sensorTypeCode,
    this.connectionType,
    this.serialNumber,
  });
}

class RawDeveloperDataInfo {
  final int developerDataIndex;
  final int? manufacturerId;
  final List<int>? applicationIdBytes;
  final List<String> fieldNames;

  const RawDeveloperDataInfo({
    required this.developerDataIndex,
    this.manufacturerId,
    this.applicationIdBytes,
    this.fieldNames = const [],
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
  final int? batteryLevelPercent;
  final double? batteryVoltage;
  final int? sourceType;
  final int? antDeviceNumber;
  final String? macAddressHex;
  final String? productName;
  final String? sensorRoleName;
  final bool isSmartphoneApp;

  const RawDeviceInfo({
    this.deviceIndex,
    this.deviceType,
    this.manufacturerId,
    this.productId,
    this.serialNumber,
    this.softwareVersion,
    this.batteryStatus,
    this.batteryLevelPercent,
    this.batteryVoltage,
    this.sourceType,
    this.antDeviceNumber,
    this.macAddressHex,
    this.productName,
    this.sensorRoleName,
    this.isSmartphoneApp = false,
  });

  String get displayName {
    if (sensorRoleName != null && sensorRoleName!.isNotEmpty) {
      return sensorRoleName!;
    }
    return FitDeviceRegistry.resolveDeviceDisplayName(
      manufacturerId: manufacturerId,
      productId: productId,
      deviceType: deviceType,
      sourceType: sourceType,
      productName: productName,
    );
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
  final ActivitySourceFormat sourceFormat;
  final RawFileId? fileId;
  final RawSession? session;
  final List<RawLap> laps;
  final List<RawRecord> records;
  final List<RawDeviceInfo> devices;
  final List<RawPairedSensorInfo> pairedSensors;
  final List<RawDeveloperDataInfo> developerDataIds;
  final RawUserProfile? userProfile;
  final RawZonesTarget? zonesTarget;
  final List<double> rrIntervalsMs;
  final RawWorkout? workout;
  final List<RawWorkoutStep> workoutSteps;

  const RawFitActivity({
    required this.fileName,
    required this.fileSizeBytes,
    required this.parsedAt,
    this.sourceFormat = ActivitySourceFormat.fit,
    this.fileId,
    this.session,
    this.laps = const [],
    this.records = const [],
    this.devices = const [],
    this.pairedSensors = const [],
    this.developerDataIds = const [],
    this.userProfile,
    this.zonesTarget,
    this.rrIntervalsMs = const [],
    this.workout,
    this.workoutSteps = const [],
  });

  RawWorkoutStep? workoutStepByIndex(int? idx) {
    if (idx == null) return null;
    for (final step in workoutSteps) {
      if (step.messageIndex == idx) {
        return step;
      }
    }
    return null;
  }

  WorkoutTargetModality get workoutTargetModality {
    final activeSteps = workoutSteps.where((s) => s.intensity == 0).toList();
    if (activeSteps.isEmpty) {
      return WorkoutTargetModality.none;
    }
    final modalities = <WorkoutTargetModality>{};
    for (final step in activeSteps) {
      if (step.targetType != null) {
        modalities.add(WorkoutTargetModality.fromFitTargetType(step.targetType));
      }
    }
    if (modalities.isEmpty) return WorkoutTargetModality.none;
    if (modalities.length == 1) return modalities.first;
    return WorkoutTargetModality.mixed;
  }

  bool get hasHeartRate => records.any((r) => r.heartRateBpm != null);
  bool get hasPower => records.any((r) => r.powerWatts != null);
  bool get hasCadence => records.any((r) => r.cadenceSpm != null);
  bool get hasRunningDynamics => records.any((r) => r.stanceTimeMs != null || r.verticalOscillationMm != null);
  bool get hasGctBalance => records.any((r) => r.stanceTimeBalancePercent != null);
}
