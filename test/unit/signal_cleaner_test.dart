import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/services/signal_cleaner.dart';

void main() {
  group('SignalCleaner 4-Stage Hygiene Pipeline Tests', () {
    const cleaner = SignalCleaner();

    test('Stage 1: Filters out-of-bounds spikes while preserving sibling fields', () {
      final now = DateTime.utc(2026, 11, 6, 8, 0, 0);
      final rawRecords = [
        RawRecord(
          timestamp: now,
          distanceM: 10.0,
          speedMs: 3.5,
          heartRateBpm: 155.0,
          cadenceSpm: 175.0,
          stanceTimeMs: 240.0,
        ),
        RawRecord(
          timestamp: now.add(const Duration(seconds: 1)),
          distanceM: 13.5,
          speedMs: 3.5,
          heartRateBpm: 280.0, // Absurd physiological spike > 230 bpm!
          cadenceSpm: 175.0,
          stanceTimeMs: 240.0,
        ),
        RawRecord(
          timestamp: now.add(const Duration(seconds: 2)),
          distanceM: 17.0,
          speedMs: 3.5,
          heartRateBpm: 157.0,
          cadenceSpm: 175.0,
          stanceTimeMs: 240.0,
        ),
      ];

      final cleaned = cleaner.cleanRecords(rawRecords);
      expect(cleaned.length, 3);
      expect(cleaned[0].heartRateBpm, 155.0);
      // Sample 1 had HR 280 (out of bounds), so Stage 1 masked it and then interpolated between 155 and 157 -> 156.0!
      expect(cleaned[1].heartRateBpm, 156.0);
      // Sibling speed must remain intact
      expect(cleaned[1].speedMs, 3.5);
    });

    test('Stage 1 Counter-Test: Long dropout (> 3s) is NOT interpolated', () {
      final now = DateTime.utc(2026, 11, 6, 8, 0, 0);
      final rawRecords = [
        RawRecord(timestamp: now, speedMs: 3.5, heartRateBpm: 150.0, cadenceSpm: 170.0),
        RawRecord(timestamp: now.add(const Duration(seconds: 1)), speedMs: 3.5, heartRateBpm: null, cadenceSpm: 170.0),
        RawRecord(timestamp: now.add(const Duration(seconds: 2)), speedMs: 3.5, heartRateBpm: null, cadenceSpm: 170.0),
        RawRecord(timestamp: now.add(const Duration(seconds: 3)), speedMs: 3.5, heartRateBpm: null, cadenceSpm: 170.0),
        RawRecord(timestamp: now.add(const Duration(seconds: 4)), speedMs: 3.5, heartRateBpm: null, cadenceSpm: 170.0), // 4s gap > 3s
        RawRecord(timestamp: now.add(const Duration(seconds: 5)), speedMs: 3.5, heartRateBpm: 155.0, cadenceSpm: 170.0),
      ];

      final cleaned = cleaner.cleanRecords(rawRecords);
      // Samples in the 4s gap must remain null
      expect(cleaned[1].heartRateBpm, isNull);
      expect(cleaned[2].heartRateBpm, isNull);
      expect(cleaned[3].heartRateBpm, isNull);
      expect(cleaned[4].heartRateBpm, isNull);
    });

    test('Stage 2: Active running gate correctly identifies running vs walking vs stops', () {
      final now = DateTime.utc(2026, 11, 6, 8, 0, 0);
      final rawRecords = [
        // Valid running: v = 3.2 m/s, spm = 172
        RawRecord(timestamp: now, speedMs: 3.2, cadenceSpm: 172.0, distanceM: 10.0),
        // Slow walk: v = 1.3 m/s < 1.80 m/s
        RawRecord(timestamp: now.add(const Duration(seconds: 10)), speedMs: 1.3, cadenceSpm: 110.0, distanceM: 20.0),
        // Low cadence shuffle: v = 2.0 m/s, spm = 120 < 135
        RawRecord(timestamp: now.add(const Duration(seconds: 20)), speedMs: 2.0, cadenceSpm: 120.0, distanceM: 40.0),
        // Explicit walking activity type = 6
        RawRecord(timestamp: now.add(const Duration(seconds: 30)), speedMs: 2.5, cadenceSpm: 150.0, activityType: 6, distanceM: 65.0),
      ];

      final cleaned = cleaner.cleanRecords(rawRecords);
      expect(cleaned[0].isRunningActive, isTrue);
      expect(cleaned[1].isRunningActive, isFalse);
      expect(cleaned[2].isRunningActive, isFalse);
      expect(cleaned[3].isRunningActive, isFalse);
    });

    test('Stage 3: Grade smoothing clamps extreme spikes to [-30%, +30%]', () {
      final now = DateTime.utc(2026, 11, 6, 8, 0, 0);
      final rawRecords = List.generate(20, (i) {
        return RawRecord(
          timestamp: now.add(Duration(seconds: i)),
          distanceM: i * 3.0,
          altitudeM: i == 10 ? 500.0 : 100.0, // Absurd barometric glitch +400m over 3m!
          speedMs: 3.0,
          cadenceSpm: 165.0,
        );
      });

      final cleaned = cleaner.cleanRecords(rawRecords);
      for (final c in cleaned) {
        expect(c.gradePercent, greaterThanOrEqualTo(-30.0));
        expect(c.gradePercent, lessThanOrEqualTo(30.0));
      }
    });
  });
}
