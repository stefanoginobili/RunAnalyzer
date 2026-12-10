import '../models/detected_hardware.dart';
import '../models/raw_fit_activity.dart';
import '../models/runner_profile.dart';
import 'fit_device_registry.dart';
import 'signal_cleaner.dart';

/// Stateless pure-Dart service that resolves recording device identity, filters out
/// non-running peripherals, classifies HR source provenance, and infers sensor placement tier.
class HardwareDetectionService {
  const HardwareDetectionService();

  DetectedHardwareProfile detect(RawFitActivity raw) {
    final streams = _scanStreams(raw.records);
    final primaryRecorder = _resolvePrimaryRecorder(raw);
    final externalSensors = _resolveExternalSensors(raw);
    final primaryHrSensor = _findPrimaryHrSensor(externalSensors);
    final hrSourceType = _classifyHrSource(
      raw: raw,
      streams: streams,
      primaryRecorder: primaryRecorder,
      primaryHrSensor: primaryHrSensor,
    );

    final hasStrydDevFields = _hasStrydDeveloperData(raw);
    final placement = _inferPlacement(
      raw: raw,
      streams: streams,
      primaryRecorder: primaryRecorder,
      externalSensors: externalSensors,
      hasStrydDevFields: hasStrydDevFields,
    );

    return DetectedHardwareProfile(
      sourceFormat: raw.sourceFormat,
      primaryRecorder: primaryRecorder,
      externalSensors: externalSensors,
      hrSourceType: hrSourceType,
      primaryHrSensor: primaryHrSensor,
      inferredPlacementTier: placement.tier,
      placementConfidence: placement.confidence,
      placementReason: placement.reason,
      isStrydPower: placement.isStrydPower,
      streams: streams,
    );
  }

  TelemetryStreamAvailability _scanStreams(List<RawRecord> records) {
    bool hasGps = false;
    bool hasAltitude = false;
    bool hasHeartRate = false;
    bool hasCadence = false;
    bool hasPower = false;
    bool hasStanceTime = false;
    bool hasVerticalOscillation = false;
    bool hasVerticalRatio = false;
    bool hasGctBalance = false;

    for (final r in records) {
      if (!hasGps && SignalCleaner.isCoordSane(r.latitudeDeg, r.longitudeDeg)) {
        hasGps = true;
      }
      if (!hasAltitude && r.altitudeM != null && r.altitudeM!.isFinite) {
        hasAltitude = true;
      }
      if (!hasHeartRate && r.heartRateBpm != null && r.heartRateBpm! > 0) {
        hasHeartRate = true;
      }
      if (!hasCadence && r.cadenceSpm != null && r.cadenceSpm! > 0) {
        hasCadence = true;
      }
      if (!hasPower && r.powerWatts != null && r.powerWatts! >= 0) {
        hasPower = true;
      }
      if (!hasStanceTime && r.stanceTimeMs != null && r.stanceTimeMs! > 0) {
        hasStanceTime = true;
      }
      if (!hasVerticalOscillation &&
          r.verticalOscillationMm != null &&
          r.verticalOscillationMm! > 0) {
        hasVerticalOscillation = true;
      }
      if (!hasVerticalRatio &&
          r.verticalRatioPercent != null &&
          r.verticalRatioPercent! > 0) {
        hasVerticalRatio = true;
      }
      if (!hasGctBalance &&
          r.stanceTimeBalancePercent != null &&
          r.stanceTimeBalancePercent! > 0) {
        hasGctBalance = true;
      }
    }

    return TelemetryStreamAvailability(
      hasGps: hasGps,
      hasAltitude: hasAltitude,
      hasHeartRate: hasHeartRate,
      hasCadence: hasCadence,
      hasPower: hasPower,
      hasStanceTime: hasStanceTime,
      hasVerticalOscillation: hasVerticalOscillation,
      hasVerticalRatio: hasVerticalRatio,
      hasGctBalance: hasGctBalance,
    );
  }

  DetectedDevice _resolvePrimaryRecorder(RawFitActivity raw) {
    RawDeviceInfo? dev0;
    for (final d in raw.devices) {
      if (d.deviceIndex == 0) {
        dev0 = d;
        break;
      }
    }

    if (raw.sourceFormat == ActivitySourceFormat.tcx) {
      final rawName = dev0?.productName ?? dev0?.sensorRoleName;
      final name = (rawName != null && rawName.trim().isNotEmpty)
          ? rawName.trim()
          : 'TCX Recording Device';
      final isPhone = (dev0?.isSmartphoneApp ?? false) ||
          FitDeviceRegistry.isSmartphoneAppName(name);
      return DetectedDevice(
        displayName: name,
        role: DetectedDeviceRole.primaryRecorder,
        protocol: SensorProtocol.internal,
        manufacturerId: dev0?.manufacturerId,
        manufacturerName: isPhone ? 'Smartphone / App' : null,
        productId: dev0?.productId,
        serialNumber: dev0?.serialNumber,
        softwareVersion: dev0?.softwareVersion,
        batteryLevelPercent: dev0?.batteryLevelPercent,
        batteryStatus: dev0?.batteryStatus,
        batteryVoltage: dev0?.batteryVoltage,
        isPrimaryRecorder: true,
        isSmartphone: isPhone,
      );
    }

    final fileId = raw.fileId;
    final mfg = dev0?.manufacturerId ?? fileId?.manufacturerId;
    final prod = dev0?.productId ?? fileId?.productId;
    final serial = dev0?.serialNumber ?? fileId?.serialNumber;
    final prodName = dev0?.productName ?? fileId?.productName;

    if (dev0 == null &&
        mfg == null &&
        prod == null &&
        (prodName == null || prodName.trim().isEmpty)) {
      return const DetectedDevice.unknownRecorder();
    }

    final displayName = FitDeviceRegistry.resolveDeviceDisplayName(
      manufacturerId: mfg,
      productId: prod,
      deviceType: dev0?.deviceType,
      sourceType: dev0?.sourceType,
      productName: prodName,
    );
    final isPhone = (dev0?.isSmartphoneApp ?? false) ||
        FitDeviceRegistry.isSmartphoneAppName(displayName);

    return DetectedDevice(
      displayName: displayName,
      role: DetectedDeviceRole.primaryRecorder,
      protocol: SensorProtocol.internal,
      manufacturerId: mfg,
      manufacturerName: FitDeviceRegistry.manufacturerName(mfg),
      productId: prod,
      serialNumber: serial,
      softwareVersion: dev0?.softwareVersion,
      batteryLevelPercent: dev0?.batteryLevelPercent,
      batteryStatus: dev0?.batteryStatus,
      batteryVoltage: dev0?.batteryVoltage,
      macAddressHex: dev0?.macAddressHex,
      antDeviceNumber: dev0?.antDeviceNumber,
      isPrimaryRecorder: true,
      isSmartphone: isPhone,
    );
  }

  List<DetectedDevice> _resolveExternalSensors(RawFitActivity raw) {
    final sensors = <DetectedDevice>[];
    final validPaired = raw.pairedSensors
        .where(
          (p) =>
              p.sensorTypeCode != 22 &&
              p.connectionType != 4 &&
              !FitDeviceRegistry.isAudioPeripheralName(p.friendlyName) &&
              !FitDeviceRegistry.isShoeOrGearName(p.friendlyName),
        )
        .toList();

    for (final d in raw.devices) {
      // Exclude primary recorder, internal bus components (sourceType == 5),
      // and running shoe gear sensors (deviceType == 21).
      if (d.deviceIndex == 0 || d.sourceType == 5 || d.deviceType == 21) {
        continue;
      }

      // Check ALL paired sensors first so audio peripherals (e.g., Shokz
      // headphones paired via BT Classic / sensorTypeCode 22) matching by MAC,
      // serial, ANT ID, or product ID are rejected even if device_info lacks a name.
      final anyPaired = _matchPairedSensor(d, raw.pairedSensors);
      if (anyPaired != null &&
          (anyPaired.sensorTypeCode == 22 ||
              anyPaired.connectionType == 4 ||
              FitDeviceRegistry.isAudioPeripheralName(anyPaired.friendlyName) ||
              FitDeviceRegistry.isShoeOrGearName(anyPaired.friendlyName))) {
        continue;
      }

      final paired = _matchPairedSensor(d, validPaired);
      final rawName = d.productName ?? d.sensorRoleName ?? paired?.friendlyName;
      if (FitDeviceRegistry.isAudioPeripheralName(rawName) ||
          FitDeviceRegistry.isShoeOrGearName(rawName) ||
          paired?.sensorTypeCode == 22 ||
          paired?.connectionType == 4) {
        continue;
      }

      final mfg = d.manufacturerId ?? paired?.manufacturerId;
      final prod = d.productId ?? paired?.productId;
      final serial = d.serialNumber ?? paired?.serialNumber;
      final swVer = d.softwareVersion ?? paired?.softwareVersion;
      final macHex = d.macAddressHex ?? paired?.macAddressHex;
      final antId = d.antDeviceNumber ?? paired?.antSensorId;

      final displayName = FitDeviceRegistry.resolveDeviceDisplayName(
        manufacturerId: mfg,
        productId: prod,
        deviceType: d.deviceType,
        sourceType: d.sourceType,
        productName: d.productName,
        friendlyName: paired?.friendlyName,
      );

      if (FitDeviceRegistry.isAudioPeripheralName(displayName) ||
          FitDeviceRegistry.isShoeOrGearName(displayName)) {
        continue;
      }

      final protocol = _resolveProtocol(d.sourceType, paired?.connectionType);
      final role = _resolveExternalRole(
        manufacturerId: mfg,
        productId: prod,
        deviceType: d.deviceType,
        sourceType: d.sourceType,
        displayName: displayName,
      );

      sensors.add(DetectedDevice(
        displayName: displayName,
        role: role,
        protocol: protocol,
        manufacturerId: mfg,
        manufacturerName: FitDeviceRegistry.manufacturerName(mfg),
        productId: prod,
        serialNumber: serial,
        softwareVersion: swVer,
        batteryLevelPercent: d.batteryLevelPercent,
        batteryStatus: d.batteryStatus,
        batteryVoltage: d.batteryVoltage,
        macAddressHex: macHex,
        antDeviceNumber: antId,
      ));
    }

    return sensors;
  }

  RawPairedSensorInfo? _matchPairedSensor(
    RawDeviceInfo d,
    List<RawPairedSensorInfo> pairedList,
  ) {
    for (final p in pairedList) {
      if (d.macAddressHex != null &&
          p.macAddressHex != null &&
          d.macAddressHex == p.macAddressHex) {
        return p;
      }
      if (d.serialNumber != null &&
          p.serialNumber != null &&
          d.serialNumber == p.serialNumber) {
        return p;
      }
      if (d.antDeviceNumber != null &&
          p.antSensorId != null &&
          d.antDeviceNumber == p.antSensorId) {
        return p;
      }
    }
    if (d.productId != null) {
      for (final p in pairedList) {
        if (p.productId == d.productId &&
            (d.manufacturerId == null ||
                p.manufacturerId == null ||
                d.manufacturerId == p.manufacturerId)) {
          return p;
        }
      }
    }
    return null;
  }

  SensorProtocol _resolveProtocol(int? sourceType, int? pairedConnectionType) {
    if (sourceType == 1 || pairedConnectionType == 1) {
      return SensorProtocol.antPlus;
    }
    if (sourceType == 3 || pairedConnectionType == 3) {
      return SensorProtocol.ble;
    }
    if (sourceType == 5) {
      return SensorProtocol.internal;
    }
    return SensorProtocol.unknown;
  }

  DetectedDeviceRole _resolveExternalRole({
    int? manufacturerId,
    int? productId,
    int? deviceType,
    int? sourceType,
    required String displayName,
  }) {
    if (FitDeviceRegistry.isPelvicRdPod(
      manufacturerId: manufacturerId,
      productId: productId,
      deviceType: deviceType,
      sourceType: sourceType,
      name: displayName,
    )) {
      return DetectedDeviceRole.runningDynamicsPod;
    }
    if (FitDeviceRegistry.isExternalHrStrap(
      manufacturerId: manufacturerId,
      productId: productId,
      deviceType: deviceType,
      sourceType: sourceType,
      name: displayName,
    )) {
      return DetectedDeviceRole.externalHrStrap;
    }
    if (FitDeviceRegistry.isFootpod(
      manufacturerId: manufacturerId,
      deviceType: deviceType,
      sourceType: sourceType,
      name: displayName,
    )) {
      return DetectedDeviceRole.footpod;
    }
    return DetectedDeviceRole.otherRunningSensor;
  }

  DetectedDevice? _findPrimaryHrSensor(List<DetectedDevice> externalSensors) {
    for (final s in externalSensors) {
      if (s.role == DetectedDeviceRole.externalHrStrap) {
        return s;
      }
    }
    return null;
  }

  HrSourceType _classifyHrSource({
    required RawFitActivity raw,
    required TelemetryStreamAvailability streams,
    required DetectedDevice primaryRecorder,
    required DetectedDevice? primaryHrSensor,
  }) {
    if (!streams.hasHeartRate) {
      return HrSourceType.none;
    }
    if (primaryHrSensor != null) {
      return HrSourceType.externalStrap;
    }
    final hasLocalOhr = raw.devices.any(
      (d) => d.sourceType == 5 && d.deviceType == 8,
    );
    final recorderIsKnownOhrWatch = raw.sourceFormat == ActivitySourceFormat.fit &&
        !primaryRecorder.isSmartphone &&
        FitDeviceRegistry.isKnownOhrWatch(
          manufacturerId: primaryRecorder.manufacturerId,
          productId: primaryRecorder.productId,
          name: primaryRecorder.displayName,
        );
    if (hasLocalOhr || recorderIsKnownOhrWatch) {
      return HrSourceType.opticalWrist;
    }
    return HrSourceType.unspecified;
  }

  bool _hasStrydDeveloperData(RawFitActivity raw) {
    for (final dev in raw.developerDataIds) {
      if (dev.manufacturerId == 265) return true;
      final appBytes = dev.applicationIdBytes;
      if (appBytes != null &&
          appBytes.length >= 4 &&
          appBytes[0] == 0x18 &&
          appBytes[1] == 0xFB &&
          appBytes[2] == 0x2C &&
          appBytes[3] == 0xF0) {
        return true;
      }
      for (final fieldName in dev.fieldNames) {
        final lower = fieldName.toLowerCase();
        if (lower.contains('stryd') ||
            lower.contains('leg spring stiffness') ||
            lower.contains('form power')) {
          return true;
        }
      }
    }
    for (final d in raw.devices) {
      if (d.sourceType != 5 &&
          FitDeviceRegistry.isStrydDevice(
            manufacturerId: d.manufacturerId,
            name: d.productName ?? d.sensorRoleName,
          )) {
        return true;
      }
    }
    return false;
  }

  ({
    SensorPlacementTier? tier,
    DetectedPlacementConfidence confidence,
    PlacementInferenceReason reason,
    bool isStrydPower,
  }) _inferPlacement({
    required RawFitActivity raw,
    required TelemetryStreamAvailability streams,
    required DetectedDevice primaryRecorder,
    required List<DetectedDevice> externalSensors,
    required bool hasStrydDevFields,
  }) {
    // Gate 0: Zero Running Dynamics telemetry
    if (!streams.hasRunningDynamics) {
      return (
        tier: null,
        confidence: DetectedPlacementConfidence.noRunningDynamics,
        reason: PlacementInferenceReason.noRunningDynamics,
        isStrydPower: hasStrydDevFields,
      );
    }

    // Priority 1: Waist / Pelvic RD Pod
    for (final s in externalSensors) {
      if (s.role == DetectedDeviceRole.runningDynamicsPod) {
        return (
          tier: SensorPlacementTier.tier1PelvicCoM,
          confidence: DetectedPlacementConfidence.verified,
          reason: PlacementInferenceReason.pelvicRdPod,
          isStrydPower: false,
        );
      }
    }

    // Priority 2: RD-Capable Thoracic Chest Strap (strictly excluding HR-only straps)
    for (final s in externalSensors) {
      if (s.role == DetectedDeviceRole.externalHrStrap &&
          FitDeviceRegistry.isRdCapableChestStrap(
            manufacturerId: s.manufacturerId,
            productId: s.productId,
            name: s.displayName,
          )) {
        return (
          tier: SensorPlacementTier.tier2ThoracicStrap,
          confidence: DetectedPlacementConfidence.verified,
          reason: PlacementInferenceReason.thoracicRdStrap,
          isStrydPower: false,
        );
      }
    }

    // Priority 3: Shoe-Mounted Footpod (Stryd / RunScribe / ANT+ SDM)
    final hasNonAmbiguousFootpod =
        externalSensors.any((s) => s.role == DetectedDeviceRole.footpod);
    if (hasStrydDevFields || hasNonAmbiguousFootpod) {
      final isStrydConfirmed = hasStrydDevFields ||
          externalSensors.any(
            (s) => FitDeviceRegistry.isStrydDevice(
              manufacturerId: s.manufacturerId,
              name: s.displayName,
            ),
          );
      return (
        tier: SensorPlacementTier.tier3Footpod,
        confidence: DetectedPlacementConfidence.verified,
        reason: isStrydConfirmed
            ? PlacementInferenceReason.footpodStryd
            : PlacementInferenceReason.footpodOther,
        isStrydPower: isStrydConfirmed,
      );
    }

    // Priority 4: Wrist-RD-Capable Watch with zero unrecognized external RD/SDM sensors
    final hasUnrecognizedExternalRd = externalSensors.any(
      (s) => s.role != DetectedDeviceRole.externalHrStrap,
    );
    final isWristCapable = !primaryRecorder.isSmartphone &&
        FitDeviceRegistry.isWristRdCapableWatch(
          manufacturerId: primaryRecorder.manufacturerId,
          productId: primaryRecorder.productId,
          name: primaryRecorder.displayName,
        );
    if (isWristCapable && !hasUnrecognizedExternalRd) {
      return (
        tier: SensorPlacementTier.tier4WristOnly,
        confidence: DetectedPlacementConfidence.verified,
        reason: PlacementInferenceReason.wristRdCapableWatch,
        isStrydPower: false,
      );
    }

    // Priority 5: Conservative Tier 4 fallback with mandatory Placement Unknown Warning
    return (
      tier: SensorPlacementTier.tier4WristOnly,
      confidence: DetectedPlacementConfidence.assumedUnknownFallback,
      reason: PlacementInferenceReason.unknownFallbackUnverified,
      isStrydPower: hasStrydDevFields,
    );
  }
}
