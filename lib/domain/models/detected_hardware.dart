import 'runner_profile.dart';

enum ActivitySourceFormat {
  fit,
  tcx,
}

enum HrSourceType {
  externalStrap,
  opticalWrist,
  unspecified,
  none,
}

enum DetectedPlacementConfidence {
  verified,
  assumedUnknownFallback,
  noRunningDynamics,
}

enum PlacementInferenceReason {
  noRunningDynamics,
  pelvicRdPod,
  thoracicRdStrap,
  footpodStryd,
  footpodOther,
  wristRdCapableWatch,
  unknownFallbackUnverified,
}

enum SensorProtocol {
  antPlus,
  ble,
  internal,
  unknown,
}

enum DetectedDeviceRole {
  primaryRecorder,
  externalHrStrap,
  runningDynamicsPod,
  footpod,
  otherRunningSensor,
}

class DetectedDevice {
  final String displayName;
  final DetectedDeviceRole role;
  final SensorProtocol protocol;
  final int? manufacturerId;
  final String? manufacturerName;
  final int? productId;
  final int? serialNumber;
  final double? softwareVersion;
  final int? batteryLevelPercent;
  final int? batteryStatus;
  final double? batteryVoltage;
  final String? macAddressHex;
  final int? antDeviceNumber;
  final bool isPrimaryRecorder;
  final bool isSmartphone;

  const DetectedDevice({
    required this.displayName,
    required this.role,
    this.protocol = SensorProtocol.unknown,
    this.manufacturerId,
    this.manufacturerName,
    this.productId,
    this.serialNumber,
    this.softwareVersion,
    this.batteryLevelPercent,
    this.batteryStatus,
    this.batteryVoltage,
    this.macAddressHex,
    this.antDeviceNumber,
    this.isPrimaryRecorder = false,
    this.isSmartphone = false,
  });

  const DetectedDevice.unknownRecorder()
      : displayName = 'Unknown Recording Device',
        role = DetectedDeviceRole.primaryRecorder,
        protocol = SensorProtocol.internal,
        manufacturerId = null,
        manufacturerName = null,
        productId = null,
        serialNumber = null,
        softwareVersion = null,
        batteryLevelPercent = null,
        batteryStatus = null,
        batteryVoltage = null,
        macAddressHex = null,
        antDeviceNumber = null,
        isPrimaryRecorder = true,
        isSmartphone = false;
}

class TelemetryStreamAvailability {
  final bool hasGps;
  final bool hasAltitude;
  final bool hasHeartRate;
  final bool hasCadence;
  final bool hasPower;
  final bool hasStanceTime;
  final bool hasVerticalOscillation;
  final bool hasVerticalRatio;
  final bool hasGctBalance;

  const TelemetryStreamAvailability({
    this.hasGps = false,
    this.hasAltitude = false,
    this.hasHeartRate = false,
    this.hasCadence = false,
    this.hasPower = false,
    this.hasStanceTime = false,
    this.hasVerticalOscillation = false,
    this.hasVerticalRatio = false,
    this.hasGctBalance = false,
  });

  /// Running Dynamics telemetry strictly excludes single-channel cadence and derived step length.
  bool get hasRunningDynamics =>
      hasStanceTime ||
      hasVerticalOscillation ||
      hasVerticalRatio ||
      hasGctBalance;
}

class DetectedHardwareProfile {
  final ActivitySourceFormat sourceFormat;
  final DetectedDevice primaryRecorder;
  final List<DetectedDevice> externalSensors;
  final HrSourceType hrSourceType;
  final DetectedDevice? primaryHrSensor;
  final SensorPlacementTier? inferredPlacementTier;
  final DetectedPlacementConfidence placementConfidence;
  final PlacementInferenceReason placementReason;
  final bool isStrydPower;
  final TelemetryStreamAvailability streams;

  const DetectedHardwareProfile({
    required this.sourceFormat,
    required this.primaryRecorder,
    this.externalSensors = const [],
    required this.hrSourceType,
    this.primaryHrSensor,
    this.inferredPlacementTier,
    required this.placementConfidence,
    required this.placementReason,
    this.isStrydPower = false,
    this.streams = const TelemetryStreamAvailability(),
  });

  const DetectedHardwareProfile.empty()
      : sourceFormat = ActivitySourceFormat.fit,
        primaryRecorder = const DetectedDevice.unknownRecorder(),
        externalSensors = const [],
        hrSourceType = HrSourceType.none,
        primaryHrSensor = null,
        inferredPlacementTier = null,
        placementConfidence = DetectedPlacementConfidence.noRunningDynamics,
        placementReason = PlacementInferenceReason.noRunningDynamics,
        isStrydPower = false,
        streams = const TelemetryStreamAvailability();

  bool get hasRunningDynamics => streams.hasRunningDynamics;

  bool get showPlacementUnknownWarning =>
      placementConfidence == DetectedPlacementConfidence.assumedUnknownFallback;

  DetectedDevice? get primaryRdOrFootpodSensor {
    for (final s in externalSensors) {
      if (s.role == DetectedDeviceRole.runningDynamicsPod ||
          s.role == DetectedDeviceRole.footpod) {
        return s;
      }
    }
    return null;
  }
}
