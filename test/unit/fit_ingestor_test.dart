import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/data/fit/fit_binary_decoder.dart';
import 'package:run_analyzer/data/fit/fit_field_scaling.dart';

void main() {
  group('Fit Ingestor & Protocol Decoder Tests', () {
    late Uint8List realFixtureBytes;

    setUpAll(() {
      final file = File('test/fixtures/24915433799.zip');
      expect(file.existsSync(), isTrue, reason: 'test/fixtures/24915433799.zip must exist');
      realFixtureBytes = file.readAsBytesSync();
    });

    test('Successfully ingests real Garmin 24915433799.zip activity archive', () {
      const ingestor = ActivityIngestor();
      final activity = ingestor.ingestBytes(realFixtureBytes, fileName: '24915433799.zip');

      expect(activity.fileName, contains('.fit'));
      expect(activity.records.length, greaterThan(1000));
      expect(activity.session, isNotNull);
      expect(activity.laps.length, greaterThanOrEqualTo(1));
      expect(activity.devices.length, greaterThanOrEqualTo(1));

      // Check stream availability
      expect(activity.hasHeartRate, isTrue);
      expect(activity.hasCadence, isTrue);
      expect(activity.hasRunningDynamics, isTrue);
      expect(activity.hasGctBalance, isTrue);

      // Verify physical ranges on decoded streams
      final activeRecords = activity.records.where((r) => r.speedMs != null && r.speedMs! > 1.5).toList();
      expect(activeRecords.isNotEmpty, isTrue);

      for (final r in activeRecords.take(50)) {
        if (r.speedMs != null) {
          expect(FitFieldScaling.isPhysicallyPlausible('speedMs', r.speedMs!), isTrue,
              reason: 'Speed out of plausible bounds: ${r.speedMs}');
        }
        if (r.heartRateBpm != null) {
          expect(FitFieldScaling.isPhysicallyPlausible('heartRateBpm', r.heartRateBpm!), isTrue,
              reason: 'HR out of plausible bounds: ${r.heartRateBpm}');
        }
        if (r.cadenceSpm != null) {
          expect(FitFieldScaling.isPhysicallyPlausible('cadenceSpm', r.cadenceSpm!), isTrue,
              reason: 'Cadence out of plausible bounds: ${r.cadenceSpm}');
        }
        if (r.stanceTimeMs != null) {
          expect(FitFieldScaling.isPhysicallyPlausible('stanceTimeMs', r.stanceTimeMs!), isTrue,
              reason: 'GCT out of plausible bounds: ${r.stanceTimeMs}');
        }
        if (r.verticalOscillationMm != null) {
          expect(FitFieldScaling.isPhysicallyPlausible('verticalOscillationMm', r.verticalOscillationMm!), isTrue,
              reason: 'Vertical oscillation out of plausible bounds: ${r.verticalOscillationMm}');
        }
        if (r.stanceTimeBalancePercent != null) {
          expect(FitFieldScaling.isPhysicallyPlausible('stanceTimeBalancePercent', r.stanceTimeBalancePercent!), isTrue,
              reason: 'GCT balance out of plausible bounds: ${r.stanceTimeBalancePercent}');
        }
      }
    });

    test('Discovers hardware sensors: Epix 2 Pro, HRM-200, and Running Dynamics Pod', () {
      const ingestor = ActivityIngestor();
      final activity = ingestor.ingestBytes(realFixtureBytes, fileName: '24915433799.zip');

      final displayNames = activity.devices.map((d) => d.displayName).toList();
      expect(displayNames, contains('Garmin Epix 2 Pro'));
      expect(displayNames, contains('Garmin HRM-200 Chest Strap'));
      expect(displayNames, contains('Garmin Running Dynamics Pod (Waist CoM Tier 1)'));
    });

    // COUNTER-TESTS
    group('Counter-Tests & Corrupted Input Handling', () {
      const ingestor = ActivityIngestor();

      test('Counter-Test: Buffer too small (< 12 bytes) throws FitIngestionException', () {
        final tinyBytes = Uint8List.fromList([1, 2, 3, 4]);
        expect(() => ingestor.ingestBytes(tinyBytes), throwsA(isA<FitIngestionException>()));
      });

      test('Counter-Test: Corrupted ZIP archive bytes throws FitIngestionException', () {
        // ZIP magic bytes "PK\x03\x04" followed by garbage
        final corruptedZip = Uint8List.fromList([0x50, 0x4B, 0x03, 0x04, 0xAA, 0xBB, 0xCC, 0xDD, 0x11, 0x22, 0x33, 0x44]);
        expect(() => ingestor.ingestBytes(corruptedZip), throwsA(isA<FitIngestionException>()));
      });

      test('Counter-Test: Missing .FIT magic signature in non-zip buffer throws FitDecodingException', () {
        final fakeFitHeader = Uint8List(24);
        fakeFitHeader[0] = 14; // header size
        fakeFitHeader[8] = 0x58; // 'X' instead of '.'
        fakeFitHeader[9] = 0x59; // 'Y' instead of 'F'
        fakeFitHeader[10] = 0x5A; // 'Z' instead of 'I'
        fakeFitHeader[11] = 0x57; // 'W' instead of 'T'
        expect(() => ingestor.ingestBytes(fakeFitHeader), throwsA(isA<FitDecodingException>()));
      });

      test('Counter-Test: FIT invalid sentinel integers are detected correctly', () {
        expect(FitFieldScaling.isInvalidSentinel(0, 0xFF), isTrue); // enum
        expect(FitFieldScaling.isInvalidSentinel(2, 0xFF), isTrue); // uint8
        expect(FitFieldScaling.isInvalidSentinel(1, 0x7F), isTrue); // sint8
        expect(FitFieldScaling.isInvalidSentinel(131, 0x7FFF), isTrue); // sint16
        expect(FitFieldScaling.isInvalidSentinel(132, 0xFFFF), isTrue); // uint16
        expect(FitFieldScaling.isInvalidSentinel(133, 0x7FFFFFFF), isTrue); // sint32
        expect(FitFieldScaling.isInvalidSentinel(134, 0xFFFFFFFF), isTrue); // uint32
        expect(FitFieldScaling.isInvalidSentinel(10, 0), isTrue); // uint8z
        expect(FitFieldScaling.isInvalidSentinel(139, 0), isTrue); // uint16z

        // Valid values must NOT be marked sentinel
        expect(FitFieldScaling.isInvalidSentinel(2, 150), isFalse);
        expect(FitFieldScaling.isInvalidSentinel(132, 2450), isFalse);
        expect(FitFieldScaling.isInvalidSentinel(134, 100000), isFalse);
      });

      test('Counter-Test: 10x Scale Anomaly Detector catches unscaled or misplaced scales', () {
        // E.g., unscaled speed 3500 mm/s instead of 3.5 m/s
        expect(FitFieldScaling.isPhysicallyPlausible('speedMs', 3500.0), isFalse);
        expect(FitFieldScaling.isPhysicallyPlausible('speedMs', 3.5), isTrue);

        // Unscaled stance time 2450 (0.1 ms) instead of 245.0 ms
        expect(FitFieldScaling.isPhysicallyPlausible('stanceTimeMs', 2450.0), isFalse);
        expect(FitFieldScaling.isPhysicallyPlausible('stanceTimeMs', 245.0), isTrue);

        // Unscaled vertical oscillation 850 (0.1 mm) instead of 85.0 mm
        expect(FitFieldScaling.isPhysicallyPlausible('verticalOscillationMm', 850.0), isFalse);
        expect(FitFieldScaling.isPhysicallyPlausible('verticalOscillationMm', 85.0), isTrue);

        // Unscaled balance 5080 (0.01 %) instead of 50.8%
        expect(FitFieldScaling.isPhysicallyPlausible('stanceTimeBalancePercent', 5080.0), isFalse);
        expect(FitFieldScaling.isPhysicallyPlausible('stanceTimeBalancePercent', 50.8), isTrue);
      });

      test('Counter-Test: 8-byte uint64 / sint64 fields decode without calling getUint64 (Web JS compatibility)', () {
        // Build a minimal valid FIT file with 1 definition message (globalMsgNum 23, 1 field of 8-byte uint64z = 143)
        // and 1 data message containing an 8-byte value.
        final bytes = Uint8List.fromList([
          // 14-byte FIT header
          14, // header size
          0x10, // protocol version
          0x08, 0x08, // profile version
          18, 0, 0, 0, // data size = 18 bytes (9-byte def + 9-byte data)
          0x2E, 0x46, 0x49, 0x54, // ".FIT"
          0x00, 0x00, // CRC
          // Definition message (local 0, global 23, 1 field: fieldNum=10, size=8, baseType=143 uint64z)
          0x40, // definition header
          0x00, // reserved
          0x00, // little endian
          23, 0, // globalMsgNum = 23
          1, // 1 field
          10, 8, 143, // field #10, 8 bytes, uint64z
          // Data message (local 0, 8 bytes payload: lo=0x01020304, hi=0x00000001)
          0x00,
          0x04, 0x03, 0x02, 0x01, 0x01, 0x00, 0x00, 0x00,
          // 2-byte trailing CRC
          0x00, 0x00,
        ]);

        final decoder = FitBinaryDecoder(bytes);
        final messages = decoder.decode();
        expect(messages.length, equals(1));
        expect(messages.first.globalMsgNum, equals(23));
        expect(messages.first.fields[10], equals((1 * 4294967296) + 0x01020304));
      });
    });
  });
}
