import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/data/tcx/tcx_parser.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/coaching_insight.dart';
import 'package:run_analyzer/domain/models/detected_hardware.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/fit_device_registry.dart';
import 'package:run_analyzer/domain/services/hardware_detection_service.dart';
import 'package:run_analyzer/domain/services/signal_cleaner.dart';
import 'package:run_analyzer/domain/services/virtual_coach.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';

RawFitActivity _syntheticFitWithDevices({
  required List<RawDeviceInfo> devices,
  List<RawPairedSensorInfo> pairedSensors = const [],
  List<RawDeveloperDataInfo> developerDataIds = const [],
  RawFileId? fileId,
  bool withRd = true,
  bool withHr = true,
  bool withPower = true,
  bool withCadence = true,
}) {
  final t0 = DateTime.utc(2026, 12, 10, 7, 30, 0);
  final records = [
    for (int i = 0; i < 40; i++)
      RawRecord(
        timestamp: t0.add(Duration(seconds: i)),
        distanceM: i * 3.5,
        speedMs: 3.5,
        heartRateBpm: withHr ? 152.0 : null,
        cadenceSpm: withCadence ? 176.0 : null,
        powerWatts: withPower ? 280.0 : null,
        stanceTimeMs: withRd ? 242.0 : null,
        verticalOscillationMm: withRd ? 84.0 : null,
        verticalRatioPercent: withRd ? 7.6 : null,
        stanceTimeBalancePercent: withRd ? 50.1 : null,
      ),
  ];
  return RawFitActivity(
    fileName: 'synthetic.fit',
    fileSizeBytes: 512,
    parsedAt: t0,
    sourceFormat: ActivitySourceFormat.fit,
    fileId: fileId,
    devices: devices,
    pairedSensors: pairedSensors,
    developerDataIds: developerDataIds,
    records: records,
  );
}

void main() {
  group('Sprint 9 — Hardware Auto-Detection, FIT Registry, & Placement Inference', () {
    const detector = HardwareDetectionService();

    test('FitDeviceRegistry resolves Epix Pro Gen 2 47mm, Fenix 8 AMOLED, unknown fallback, and excludes audio peripherals', () {
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(manufacturerId: 1, productId: 4313),
        equals('Garmin Epix Pro (Gen 2) 47mm'),
      );
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(manufacturerId: 1, productId: 4536),
        equals('Garmin fēnix 8 AMOLED (47/51mm)'),
      );
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(manufacturerId: 1, productId: 4606),
        equals('Garmin HRM 200'),
      );
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(manufacturerId: 1, productId: 2593),
        equals('Garmin Running Dynamics Pod'),
      );
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(manufacturerId: 1, productId: 4130),
        equals('Garmin HRM-Pro Plus'),
      );

      // Unknown Garmin product fallback
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(
          manufacturerId: 1,
          productId: 99999,
        ),
        equals('Garmin Device (ID 99999)'),
      );

      // Non-numeric friendly name wins for unknown IDs, whereas numeric friendly name
      // ("278951") defers to canonical registry name
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(
          manufacturerId: 1,
          productId: 2593,
          friendlyName: '278951',
        ),
        equals('Garmin Running Dynamics Pod'),
      );

      // Audio headphones / shoes / gear excluded strictly from externalSensors
      expect(
        FitDeviceRegistry.isAudioPeripheralName('OpenRun by Shokz'),
        isTrue,
      );
      expect(
        FitDeviceRegistry.isAudioPeripheralName('OpenRun by Shok'),
        isTrue,
      );
      final filteredHw = detector.detect(_syntheticFitWithDevices(
        devices: const [
          RawDeviceInfo(deviceIndex: 0, manufacturerId: 1, productId: 4536, sourceType: 5),
          RawDeviceInfo(deviceIndex: 2, manufacturerId: 1, productId: 2593, deviceType: 30, sourceType: 1),
          RawDeviceInfo(deviceIndex: 5, manufacturerId: 1, deviceType: 21, sourceType: 5, productName: 'Vaporfly Shoes'),
          RawDeviceInfo(deviceIndex: 6, sourceType: 3, deviceType: 22, macAddressHex: 'AABBCCDDEEFF'),
        ],
        pairedSensors: const [
          RawPairedSensorInfo(
            antSensorId: 0,
            friendlyName: 'OpenRun by Shokz',
            macAddressHex: 'AABBCCDDEEFF',
            sensorTypeCode: 22,
            connectionType: 4,
          ),
        ],
      ));
      expect(filteredHw.externalSensors.length, equals(1));
      expect(filteredHw.externalSensors.single.displayName, equals('Garmin Running Dynamics Pod'));
    });

    test('HR provenance follows strict 4-level hierarchy (external strap overrides local OHR)', () {
      // Level 1: External strap overrides local OHR deviceType == 8
      final hw1 = detector.detect(_syntheticFitWithDevices(devices: const [
        RawDeviceInfo(deviceIndex: 0, manufacturerId: 1, productId: 4536, sourceType: 5),
        RawDeviceInfo(deviceIndex: 1, manufacturerId: 1, deviceType: 8, sourceType: 5),
        RawDeviceInfo(deviceIndex: 3, manufacturerId: 1, productId: 4606, deviceType: 1, sourceType: 3),
      ]));
      expect(hw1.hrSourceType, equals(HrSourceType.externalStrap));
      expect(hw1.primaryHrSensor?.displayName, equals('Garmin HRM 200'));

      // Level 2: Optical wrist HR when no external strap
      final hw2 = detector.detect(_syntheticFitWithDevices(devices: const [
        RawDeviceInfo(deviceIndex: 0, manufacturerId: 1, productId: 4536, sourceType: 5),
        RawDeviceInfo(deviceIndex: 1, manufacturerId: 1, deviceType: 8, sourceType: 5),
      ]));
      expect(hw2.hrSourceType, equals(HrSourceType.opticalWrist));

      // Level 3: HR present without OHR watch/local metadata -> unspecified
      final hw3 = detector.detect(_syntheticFitWithDevices(
        devices: const [RawDeviceInfo(deviceIndex: 0, productName: 'Generic Recorder')],
        withRd: false,
      ));
      expect(hw3.hrSourceType, equals(HrSourceType.unspecified));

      // Level 4: No HR stream -> none
      final hw4 = detector.detect(_syntheticFitWithDevices(
        devices: const [RawDeviceInfo(deviceIndex: 0, manufacturerId: 1, productId: 4536, sourceType: 5)],
        withHr: false,
      ));
      expect(hw4.hrSourceType, equals(HrSourceType.none));
    });

    test('Gate 0 + 5-level Placement Inference & Counter-Tests (HRM 200 vs HRM-Pro Plus vs Stryd vs Stripped)', () {
      // Gate 0: No RD channels -> null tier, no warning
      final noRd = detector.detect(_syntheticFitWithDevices(
        devices: const [RawDeviceInfo(deviceIndex: 0, productName: 'RunnerUp Pixel 11 Pro', isSmartphoneApp: true)],
        withRd: false,
      ));
      expect(noRd.inferredPlacementTier, isNull);
      expect(noRd.placementConfidence, equals(DetectedPlacementConfidence.noRunningDynamics));
      expect(noRd.showPlacementUnknownWarning, isFalse);

      // Priority 1: Waist RD Pod -> Tier 1 CoM (Verified)
      final p1 = detector.detect(_syntheticFitWithDevices(devices: const [
        RawDeviceInfo(deviceIndex: 0, manufacturerId: 1, productId: 4536, sourceType: 5),
        RawDeviceInfo(deviceIndex: 2, manufacturerId: 1, productId: 2593, deviceType: 30, sourceType: 1),
      ]));
      expect(p1.inferredPlacementTier, equals(SensorPlacementTier.tier1PelvicCoM));
      expect(p1.placementConfidence, equals(DetectedPlacementConfidence.verified));
      expect(p1.isStrydPower, isFalse);

      // MANDATORY COUNTER-TEST: Fenix 8 + HR-only HRM 200 (NO RD Pod) + RD streams
      // MUST resolve to Tier 4 Wrist Verified (NOT Tier 2 Thoracic Strap!)
      final fenixPlusHrm200 = detector.detect(_syntheticFitWithDevices(devices: const [
        RawDeviceInfo(deviceIndex: 0, manufacturerId: 1, productId: 4536, sourceType: 5),
        RawDeviceInfo(deviceIndex: 3, manufacturerId: 1, productId: 4606, deviceType: 1, sourceType: 3),
      ]));
      expect(fenixPlusHrm200.inferredPlacementTier, equals(SensorPlacementTier.tier4WristOnly));
      expect(fenixPlusHrm200.placementConfidence, equals(DetectedPlacementConfidence.verified));
      expect(fenixPlusHrm200.placementReason, equals(PlacementInferenceReason.wristRdCapableWatch));
      expect(fenixPlusHrm200.isStrydPower, isFalse);

      // MANDATORY COUNTER-TEST: Fenix 8 + RD-capable HRM-Pro Plus -> Tier 2 Thoracic Strap (Verified)
      final hrmProPlus = detector.detect(_syntheticFitWithDevices(devices: const [
        RawDeviceInfo(deviceIndex: 0, manufacturerId: 1, productId: 4536, sourceType: 5),
        RawDeviceInfo(deviceIndex: 3, manufacturerId: 1, productId: 4130, deviceType: 120, sourceType: 1),
      ]));
      expect(hrmProPlus.inferredPlacementTier, equals(SensorPlacementTier.tier2ThoracicStrap));
      expect(hrmProPlus.placementConfidence, equals(DetectedPlacementConfidence.verified));
      expect(hrmProPlus.isStrydPower, isFalse);

      // Priority 3: Stryd Footpod -> Tier 3 Footpod (Verified) + isStrydPower = true
      final stryd = detector.detect(_syntheticFitWithDevices(devices: const [
        RawDeviceInfo(deviceIndex: 0, manufacturerId: 1, productId: 4536, sourceType: 5),
        RawDeviceInfo(deviceIndex: 4, manufacturerId: 265, deviceType: 124, sourceType: 1),
      ]));
      expect(stryd.inferredPlacementTier, equals(SensorPlacementTier.tier3Footpod));
      expect(stryd.placementConfidence, equals(DetectedPlacementConfidence.verified));
      expect(stryd.isStrydPower, isTrue);

      // Priority 5 MANDATORY COUNTER-TEST: Stripped device_info + RD streams -> Tier 4 Unknown Fallback Warning
      final stripped = detector.detect(_syntheticFitWithDevices(devices: const []));
      expect(stripped.inferredPlacementTier, equals(SensorPlacementTier.tier4WristOnly));
      expect(stripped.placementConfidence, equals(DetectedPlacementConfidence.assumedUnknownFallback));
      expect(stripped.showPlacementUnknownWarning, isTrue);
      expect(stripped.isStrydPower, isFalse);
    });

    test('Athlete-only RunnerProfile.fromJson silently ignores legacy hardware keys & omits them from toJson', () {
      final legacyJson = <String, dynamic>{
        'id': 'legacy-1',
        'name': 'Legacy Profile',
        'weightKg': 75.5,
        'heightCm': 178.0,
        'restingHr': 45,
        'maxHr': 188,
        'lthr': 170,
        'thresholdPaceSecPerKm': 260.0,
        'watchModel': 'Garmin Epix 2 Pro',
        'hrSensorModel': 'Garmin HRM-200',
        'dynamicsSensorModel': 'Garmin RD Pod',
        'sensorTier': 'tier2ThoracicStrap',
      };
      final parsed = RunnerProfile.fromJson(legacyJson);
      expect(parsed.name, equals('Legacy Profile'));
      expect(parsed.weightKg, equals(75.5));
      expect(parsed.heightCm, equals(178.0));

      final encoded = parsed.toJson();
      expect(encoded.containsKey('watchModel'), isFalse);
      expect(encoded.containsKey('hrSensorModel'), isFalse);
      expect(encoded.containsKey('dynamicsSensorModel'), isFalse);
      expect(encoded.containsKey('sensorTier'), isFalse);

      final def = RunnerProfile.defaultReferenceProfile();
      expect(def.name, equals('Default Runner'));
      expect(def.weightKg, equals(91.0));
      expect(def.heightCm, equals(172.0));
    });
  });

  group('Sprint 9 — Exact Real FIT Fixtures Invariance & Auto-Detection', () {
    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    final profile = RunnerProfile.defaultReferenceProfile();

    test('24915433799.zip auto-detects Epix Pro Gen 2 47mm + HRM 200 (BLE 50%) + RD Pod (ANT+) & exact 84/100 score', () {
      final bytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      final raw = ingestor.ingestBytes(bytes, fileName: '24915433799.zip');
      final analyzed = analyzer.analyze(raw, profile);
      final hw = analyzed.detectedHardware;

      expect(hw.primaryRecorder.displayName, equals('Garmin Epix Pro (Gen 2) 47mm'));
      expect(hw.primaryRecorder.productId, equals(4313));
      expect(hw.primaryHrSensor?.displayName, equals('Garmin HRM 200'));
      expect(hw.primaryHrSensor?.protocol, equals(SensorProtocol.ble));
      expect(hw.primaryHrSensor?.batteryLevelPercent, equals(50));
      expect(hw.primaryRdOrFootpodSensor?.displayName, equals('Garmin Running Dynamics Pod'));
      expect(hw.primaryRdOrFootpodSensor?.protocol, equals(SensorProtocol.antPlus));
      expect(hw.inferredPlacementTier, equals(SensorPlacementTier.tier1PelvicCoM));
      expect(hw.placementConfidence, equals(DetectedPlacementConfidence.verified));
      expect(hw.isStrydPower, isFalse);

      expect(analyzed.healthScores.overallScore, equals(84));
      expect(analyzed.healthScores.springMassElasticity, equals(81));
      expect(analyzed.healthScores.gaitPropulsionEconomy, equals(85));
      expect(analyzed.healthScores.bilateralSymmetry, equals(84));
      expect(analyzed.healthScores.cardiovascularNeuromuscularDurability, equals(86));
      expect(analyzed.healthScores.isPartialTelemetry, isFalse);
    });

    test('25271317917.zip Active-Only auto-detects Fenix 8 AMOLED (47/51mm), ignores OpenRun by Shokz, & exact 71/100 score', () async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      final ctrl = AppController(storage: InMemoryStorageAdapter());
      await ctrl.profileRepo.initialize();
      ctrl.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      final analyzed = ctrl.analyzedActivity!;
      final hw = analyzed.detectedHardware;
      expect(hw.primaryRecorder.displayName, equals('Garmin fēnix 8 AMOLED (47/51mm)'));
      expect(hw.primaryRecorder.productId, equals(4536));
      expect(hw.primaryHrSensor?.displayName, equals('Garmin HRM 200'));
      expect(hw.primaryRdOrFootpodSensor?.displayName, equals('Garmin Running Dynamics Pod'));
      expect(
        hw.externalSensors.any((d) => d.displayName.toLowerCase().contains('openrun')),
        isFalse,
      );
      expect(
        hw.externalSensors.any((d) => d.displayName.toLowerCase().contains('shokz')),
        isFalse,
      );
      expect(hw.inferredPlacementTier, equals(SensorPlacementTier.tier1PelvicCoM));
      expect(hw.placementConfidence, equals(DetectedPlacementConfidence.verified));
      expect(hw.isStrydPower, isFalse);
      expect(analyzed.healthScores.overallScore, equals(71));
      expect(analyzed.healthScores.isPartialTelemetry, isFalse);
    });
  });

  group('Sprint 9 — TCX Ingestion, 5-Point Speed Hygiene, Adaptive Active Gate & Renormalized Scores', () {
    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    final profile = RunnerProfile.defaultReferenceProfile();

    test('Real TCX fixture 25136401457.zip parses RunnerUp Pixel 11 Pro, 27 laps, ~10.08 km, and partial 2/4 health scores', () {
      final bytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
      final raw = ingestor.ingestBytes(bytes, fileName: '25136401457.zip');
      expect(raw.sourceFormat, equals(ActivitySourceFormat.tcx));
      expect(raw.laps.length, equals(27));
      expect(raw.devices.first.productName, equals('RunnerUp Pixel 11 Pro with barometer'));
      expect(raw.devices.first.isSmartphoneApp, isTrue);

      final analyzed = analyzer.analyze(raw, profile);
      final hw = analyzed.detectedHardware;
      expect(hw.primaryRecorder.displayName, equals('RunnerUp Pixel 11 Pro with barometer'));
      expect(hw.primaryRecorder.isSmartphone, isTrue);
      expect(hw.hrSourceType, equals(HrSourceType.unspecified));
      expect(hw.inferredPlacementTier, isNull);
      expect(hw.placementConfidence, equals(DetectedPlacementConfidence.noRunningDynamics));
      expect(hw.showPlacementUnknownWarning, isFalse);
      expect(hw.hasRunningDynamics, isFalse);

      expect(analyzed.editableLaps.length, equals(27));
      expect(analyzed.totalDistanceM, closeTo(10080.0, 200.0));
      expect(analyzed.hasValidGpsTrack, isTrue);
      expect(analyzed.avgCadenceSpm!, inInclusiveRange(155.0, 195.0));
      expect(analyzed.avgStepLengthM!, inInclusiveRange(0.85, 1.35));
      expect(analyzed.aerobicDecouplingPaHrPercent, isNotNull);
      expect(analyzed.aerobicDecouplingPaHrPercent!.isNaN, isFalse);

      // Strict nullable degraded health scoring (zero fake 80/100 defaults!)
      final hs = analyzed.healthScores;
      expect(hs.springMassElasticity, isNull);
      expect(hs.bilateralSymmetry, isNull);
      expect(hs.gaitPropulsionEconomy, isNotNull);
      expect(hs.economyDetail.scope, equals(PillarTelemetryScope.partialCadenceOnly));
      expect(hs.cardiovascularNeuromuscularDurability, isNotNull);
      expect(hs.durabilityDetail.scope, equals(PillarTelemetryScope.partialCardioOnly));
      expect(hs.availablePillarCount, equals(2));
      expect(hs.isPartialTelemetry, isTrue);
      expect(hs.overallScore, isNotNull);

      // Nullable PaceBucketSummary RD fields remain null rather than 0.0
      for (final b in analyzed.paceBuckets) {
        expect(b.avgStanceTimeMs, isNull);
        expect(b.avgLegStiffnessKNm, isNull);
        expect(b.avgVerticalRatioPercent, isNull);
      }

      // Scoped Virtual Coach pauses Rules 2-4 cleanly and uses cadence-only phrasing
      for (final p in analyzed.coachingPrescriptions) {
        expect(p.ruleId, anyOf(equals('rule1_overstriding'), equals('rule5_cardiac_drift')));
      }
    });

    test('TCX parser handles uncompressed XML, normalizeTcxCadence, 5-pt speed spike (>12 m/s) & >3s pause gap hygiene', () {
      expect(TcxParser.normalizeTcxCadence(88), equals(176.0));
      expect(TcxParser.normalizeTcxCadence(178), equals(178.0));
      expect(TcxParser.normalizeTcxCadence(30), isNull);
      expect(TcxParser.normalizeTcxCadence(250), isNull);

      const xml = '''\uFEFF<?xml version="1.0" encoding="UTF-8"?>
<TrainingCenterDatabase xmlns="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2">
  <Activities>
    <Activity Sport="Running">
      <Lap StartTime="2026-12-10T08:00:00Z">
        <TotalTimeSeconds>45</TotalTimeSeconds>
        <DistanceMeters>100.0</DistanceMeters>
        <Intensity>Active</Intensity>
        <Track>
          <Trackpoint><Time>2026-12-10T08:00:00Z</Time><DistanceMeters>0</DistanceMeters><HeartRateBpm><Value>145</Value></HeartRateBpm></Trackpoint>
          <Trackpoint><Time>2026-12-10T08:00:01Z</Time><DistanceMeters>3.5</DistanceMeters><HeartRateBpm><Value>146</Value></HeartRateBpm></Trackpoint>
          <Trackpoint><Time>2026-12-10T08:00:02Z</Time><DistanceMeters>7.0</DistanceMeters><HeartRateBpm><Value>146</Value></HeartRateBpm></Trackpoint>
          <Trackpoint><Time>2026-12-10T08:00:03Z</Time><DistanceMeters>10.5</DistanceMeters><HeartRateBpm><Value>147</Value></HeartRateBpm></Trackpoint>
          <Trackpoint><Time>2026-12-10T08:00:04Z</Time><DistanceMeters>35.0</DistanceMeters><HeartRateBpm><Value>148</Value></HeartRateBpm></Trackpoint>
          <Trackpoint><Time>2026-12-10T08:00:12Z</Time><DistanceMeters>35.0</DistanceMeters><HeartRateBpm><Value>130</Value></HeartRateBpm></Trackpoint>
          <Trackpoint><Time>2026-12-10T08:00:13Z</Time><DistanceMeters>38.5</DistanceMeters><HeartRateBpm><Value>142</Value></HeartRateBpm></Trackpoint>
          <Trackpoint><Time>2026-12-10T08:00:14Z</Time><DistanceMeters>42.0</DistanceMeters><HeartRateBpm><Value>144</Value></HeartRateBpm></Trackpoint>
          <Trackpoint><Time>2026-12-10T08:00:15Z</Time><DistanceMeters>45.5</DistanceMeters><HeartRateBpm><Value>145</Value></HeartRateBpm></Trackpoint>
        </Track>
      </Lap>
      <Creator><Name>RunnerUp &amp; Pixel 11</Name></Creator>
    </Activity>
  </Activities>
</TrainingCenterDatabase>''';

      final parsed = ingestor.ingestBytes(
        Uint8List.fromList(utf8.encode(xml)),
        fileName: 'uncompressed.tcx',
      );
      expect(parsed.sourceFormat, equals(ActivitySourceFormat.tcx));
      expect(parsed.devices.first.productName, equals('RunnerUp & Pixel 11'));
      expect(parsed.records.length, equals(9));
      // Record 4 had 24.5 m/s jump -> masked null or excluded cleanly from speed
      expect(parsed.records[4].speedMs == null || parsed.records[4].speedMs! <= 12.0, isTrue);
      // Record 5 after 8s pause sets speedMs = 0.0 cleanly
      expect(parsed.records[5].speedMs, equals(0.0));
      // Adaptive cadence-less Stage 2 active gate retains running points cleanly!
      final cleaned = const SignalCleaner().cleanRecords(parsed.records);
      expect(cleaned.any((r) => r.isRunningActive), isTrue);

      // Empty ZIP without .fit or .tcx throws FitIngestionException
      final emptyArchive = Archive()..addFile(ArchiveFile('readme.txt', 2, [65, 66]));
      final emptyZip = Uint8List.fromList(ZipEncoder().encode(emptyArchive)!);
      expect(
        () => ingestor.ingestBytes(emptyZip, fileName: 'empty.zip'),
        throwsA(isA<FitIngestionException>()),
      );
    });

    test('VirtualCoach Rule 1 adapts phrasing when ori == null and awards Optimal Cadence Economy strength', () {
      const coach = VirtualCoach();
      final lowCad = coach.evaluateRules(
        profile: profile,
        runType: SessionRunType.longRun,
        spm: 162.0,
        refSpm: 175.0,
        ori: null,
        locale: AppLocale.en,
      );
      expect(lowCad.length, equals(1));
      expect(lowCad.first.ruleId, equals('rule1_overstriding'));
      expect(lowCad.first.title, equals('Low Cadence Detected (Potential Overstriding)'));

      final strengths = coach.evaluateStrengths(
        profile: profile,
        runType: SessionRunType.longRun,
        spm: 176.0,
        refSpm: 175.0,
        ori: null,
        decouplingPaHr: 3.2,
        locale: AppLocale.en,
      );
      expect(strengths.any((st) => st.title == 'Optimal Cadence Economy'), isTrue);
    });

    test('Generated FIT SDK catalog resolves full Garmin products & manufacturers while preserving curated overrides', () {
      // Curated overrides stay exact
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(manufacturerId: 1, productId: 4313),
        equals('Garmin Epix Pro (Gen 2) 47mm'),
      );
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(manufacturerId: 1, productId: 4536),
        equals('Garmin fēnix 8 AMOLED (47/51mm)'),
      );
      // Full generated FIT SDK catalog entries resolve cleanly
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(manufacturerId: 1, productId: 4631),
        equals('Garmin fēnix 8 Pro'),
      );
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(manufacturerId: 1, productId: 4565),
        equals('Garmin Forerunner 970'),
      );
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(manufacturerId: 1, productId: 4953),
        equals('Garmin fēnix 9 Pro 47mm'),
      );
      expect(
        FitDeviceRegistry.manufacturerName(40),
        equals('Concept2'),
      );
      // Unknown future product still falls back cleanly without hardcoding Epix 2 Pro
      expect(
        FitDeviceRegistry.resolveDeviceDisplayName(manufacturerId: 1, productId: 99999),
        equals('Garmin Device (ID 99999)'),
      );
    });
  });
}
