import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/lap_track_telemetry.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/lap_editor_service.dart';
import 'package:run_analyzer/domain/services/signal_cleaner.dart';

CleanedRecordData _rec({
  required int index,
  required double distanceM,
  required double altitudeM,
  double gradePercent = 0.0,
}) {
  return CleanedRecordData(
    index: index,
    timestamp: DateTime.utc(2026, 12, 19, 8, 0, 0).add(Duration(seconds: index)),
    elapsedSec: index.toDouble(),
    distanceM: distanceM,
    speedMs: 3.33,
    paceSecPerKm: 300.0,
    altitudeM: altitudeM,
    gradePercent: gradePercent,
    isValidSample: true,
    isRunningActive: true,
    isSteadyCardioValid: true,
  );
}

List<CleanedRecordData> _buildScreenshotMorphologyRecords() {
  final out = <CleanedRecordData>[];
  for (int i = 0; i <= 1800; i++) {
    final d = i * 10.0;
    double alt;
    if (d <= 5400.0) {
      alt = 100.0 + 32.0 * (d / 5400.0);
      final notch = (d - 5200.0).abs();
      if (notch < 30.0) alt -= 3.5 * (1.0 - notch / 30.0);
    } else if (d <= 8100.0) {
      alt = 132.0 - 18.0 * ((d - 5400.0) / 2700.0);
    } else if (d <= 10500.0) {
      alt = 114.0 + 22.0 * ((d - 8100.0) / 2400.0);
      if (d >= 8500.0 && d <= 9700.0) {
        alt += 3.5 * math.sin(2.0 * math.pi * (d - 8500.0) / 400.0);
      }
    } else if (d <= 11400.0) {
      alt = 136.0 - 11.0 * ((d - 10500.0) / 900.0);
    } else if (d <= 12600.0) {
      alt = 125.0 + 22.0 * ((d - 11400.0) / 1200.0);
    } else {
      alt = 147.0 - 47.0 * ((d - 12600.0) / 5400.0);
      final bump = (d - 15000.0).abs();
      if (bump < 40.0) alt += 3.5 * (1.0 - bump / 40.0);
    }
    out.add(_rec(index: i, distanceM: d, altitudeM: alt));
  }
  return out;
}

double _interpolateRawAlt(List<CleanedRecordData> records, double d) {
  if (d <= records.first.distanceM) return records.first.altitudeM;
  if (d >= records.last.distanceM) return records.last.altitudeM;
  int lo = 0;
  int hi = records.length - 1;
  while (lo + 1 < hi) {
    final mid = (lo + hi) >> 1;
    if (records[mid].distanceM <= d) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  final span = records[hi].distanceM - records[lo].distanceM;
  if (span <= 1e-9) return records[lo].altitudeM;
  final frac = ((d - records[lo].distanceM) / span).clamp(0.0, 1.0);
  return records[lo].altitudeM + frac * (records[hi].altitudeM - records[lo].altitudeM);
}

void main() {
  const ingestor = ActivityIngestor();
  const analyzer = ActivityAnalyzer();
  const editor = LapEditorService();

  group('Sprint 16 TASK-83: 5-Stage TP-PLA & 5-Tier LapTerrainCategory', () {
    test('GradeSplitConfig enforces exact §19.2 monotonic preset constants', () {
      const m = GradeSplitConfig.macro;
      const b = GradeSplitConfig.balanced;
      const d = GradeSplitConfig.detailed;

      expect(m.alpha, equals(0.18));
      expect(b.alpha, equals(0.10));
      expect(d.alpha, equals(0.06));
      expect(m.prominenceFloorM, equals(15.0));
      expect(b.prominenceFloorM, equals(8.0));
      expect(d.prominenceFloorM, equals(5.0));
      expect(m.prominenceCapM, equals(40.0));
      expect(b.prominenceCapM, equals(25.0));
      expect(d.prominenceCapM, equals(15.0));
      expect(m.kneeResidualFactor, equals(1.25));
      expect(b.kneeResidualFactor, equals(1.00));
      expect(d.kneeResidualFactor, equals(0.85));
      expect(m.minLegLengthM, equals(400.0));
      expect(b.minLegLengthM, equals(250.0));
      expect(d.minLegLengthM, equals(150.0));
      expect(m.flatToSlopeGradeDeltaPct, equals(1.0));
      expect(b.flatToSlopeGradeDeltaPct, equals(0.8));
      expect(d.flatToSlopeGradeDeltaPct, equals(0.6));
      expect(m.sameSignGradeDeltaPct, equals(2.0));
      expect(b.sameSignGradeDeltaPct, equals(1.4));
      expect(d.sameSignGradeDeltaPct, equals(1.0));
      expect(m.sameSignMergeGradeDeltaPct, equals(1.5));
      expect(b.sameSignMergeGradeDeltaPct, equals(1.0));
      expect(d.sameSignMergeGradeDeltaPct, equals(0.7));
      expect(m.tailSliverMaxDistanceM, equals(300.0));
      expect(b.tailSliverMaxDistanceM, equals(200.0));
      expect(d.tailSliverMaxDistanceM, equals(120.0));
    });

    test('5-tier dual-criteria LapTerrainCategory boundaries & ASCII prefixes', () {
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: 3.0,
          distanceM: 150.0, // +4.5 m
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.steepClimb),
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: 1.5,
          distanceM: 300.0, // +4.5 m
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.gentleClimb),
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: 0.5,
          distanceM: 2000.0, // +10.0 m
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.gentleClimb),
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: 0.5,
          distanceM: 1900.0, // +9.5 m < 10.0 m
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.flat),
      );
      // Short glitch counter-test: +4% for 80 m = +3.2 m < 4.0 m -> flat
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: 4.0,
          distanceM: 80.0,
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.flat),
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: -0.5,
          distanceM: 2000.0, // -10.0 m
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.gentleDescent),
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: -1.5,
          distanceM: 300.0, // -4.5 m
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.gentleDescent),
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: -3.0,
          distanceM: 150.0, // -4.5 m
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.steepDescent),
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: -4.0,
          distanceM: 80.0, // -3.2 m
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.flat),
      );
      expect(LapTerrainCategory.steepClimb.isClimb, isTrue);
      expect(LapTerrainCategory.gentleClimb.isClimb, isTrue);
      expect(LapTerrainCategory.flat.isFlat, isTrue);
      expect(LapTerrainCategory.gentleDescent.isDescent, isTrue);
      expect(LapTerrainCategory.steepDescent.isDescent, isTrue);
      expect(LapTerrainCategory.steepClimb.asciiPrefix, equals('++'));
      expect(LapTerrainCategory.gentleClimb.asciiPrefix, equals('+'));
      expect(LapTerrainCategory.flat.asciiPrefix, equals('='));
      expect(LapTerrainCategory.gentleDescent.asciiPrefix, equals('-'));
      expect(LapTerrainCategory.steepDescent.asciiPrefix, equals('--'));
      expect(
        LapTerrainCategory.classify(
          avgGradePercent: 3.5,
          distanceM: 200.0,
          hasValidElevationStream: false,
        ),
        isNull,
      );
    });

    test('24915433799.zip TP-PLA satisfies monotonic counts, quality bar & conservation', () {
      final raw = ingestor.ingestBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        fileName: '24915433799.zip',
      );
      final prep = analyzer.prepare(raw);
      final hasElev =
          LapTrackStreamAvailability.fromPrepared(prep).hasValidElevationStream;

      final macro = editor.autoSplitByTerrainGrade(
        fullCleaned: prep.fullCleanedRecords,
        rawTotalDistanceM: prep.rawTotalDistanceM,
        hasValidElevationStream: hasElev,
        granularity: GradeSplitGranularity.macro,
      );
      final balanced = editor.autoSplitByTerrainGrade(
        fullCleaned: prep.fullCleanedRecords,
        rawTotalDistanceM: prep.rawTotalDistanceM,
        hasValidElevationStream: hasElev,
        granularity: GradeSplitGranularity.balanced,
      );
      final detailed = editor.autoSplitByTerrainGrade(
        fullCleaned: prep.fullCleanedRecords,
        rawTotalDistanceM: prep.rawTotalDistanceM,
        hasValidElevationStream: hasElev,
        granularity: GradeSplitGranularity.detailed,
      );

      for (final res in [macro, balanced, detailed]) {
        expect(res.status, equals(GradeAutoSplitStatus.created));
        final totalDist =
            res.laps.fold<double>(0.0, (s, l) => s + l.distanceM);
        expect(
          (totalDist - prep.rawTotalDistanceM).abs(),
          lessThanOrEqualTo(0.01),
        );
        for (final lap in res.laps) {
          expect(lap.distanceM, greaterThanOrEqualTo(50.0));
          expect(lap.phase, equals(LapPhase.unknown));
          expect(lap.manualRunType, isNull);
        }
        expect(
          res.steepClimbCount +
              res.gentleClimbCount +
              res.flatCount +
              res.gentleDescentCount +
              res.steepDescentCount,
          equals(res.laps.length),
        );
      }

      expect(macro.laps.length, lessThanOrEqualTo(balanced.laps.length));
      expect(balanced.laps.length, lessThanOrEqualTo(detailed.laps.length));
      expect(macro.laps.length, inInclusiveRange(6, 10));
      expect(balanced.laps.length, inInclusiveRange(6, 14));
      expect(balanced.climbCount, greaterThan(0));
      expect(balanced.descentCount, greaterThan(0));
    });

    test('Flat-course guards hold across all 3 presets on 25271317917.zip & 25136401457.zip', () {
      for (final name in ['25271317917.zip', '25136401457.zip']) {
        final prep = analyzer.prepare(
          ingestor.ingestBytes(
            File('test/fixtures/$name').readAsBytesSync(),
            fileName: name,
          ),
        );
        final hasElev = LapTrackStreamAvailability.fromPrepared(prep)
            .hasValidElevationStream;
        for (final g in GradeSplitGranularity.values) {
          final res = editor.autoSplitByTerrainGrade(
            fullCleaned: prep.fullCleanedRecords,
            rawTotalDistanceM: prep.rawTotalDistanceM,
            hasValidElevationStream: hasElev,
            granularity: g,
          );
          expect(
            res.status,
            equals(GradeAutoSplitStatus.flatCourseNoTransitions),
            reason: '$name at ${g.name} must stay flat non-destructively',
          );
          expect(res.laps, isEmpty);
        }
      }
    });

    test('Slow barometric drift (15 km / +12 m linear) triggers Stage 5 final flat guard', () {
      final recs = [
        for (int i = 0; i <= 1500; i++)
          _rec(
            index: i,
            distanceM: i * 10.0,
            altitudeM: 100.0 + 12.0 * (i / 1500.0),
            gradePercent: 0.08,
          ),
      ];
      final res = editor.autoSplitByTerrainGrade(
        fullCleaned: recs,
        rawTotalDistanceM: 15000.0,
        hasValidElevationStream: true,
      );
      expect(res.rawElevationRangeM, closeTo(12.0, 0.01));
      expect(res.status, equals(GradeAutoSplitStatus.flatCourseNoTransitions));
      expect(res.laps, isEmpty);
    });

    test('User-screenshot morphology (18.0 km) produces exact 6 clean Balanced laps within ±60 m', () {
      final recs = _buildScreenshotMorphologyRecords();
      final res = editor.autoSplitByTerrainGrade(
        fullCleaned: recs,
        rawTotalDistanceM: 18000.0,
        hasValidElevationStream: true,
        granularity: GradeSplitGranularity.balanced,
      );
      expect(res.status, equals(GradeAutoSplitStatus.created));
      expect(res.laps.length, equals(6));
      expect(res.gentleClimbCount, equals(3));
      expect(res.gentleDescentCount, equals(3));
      expect(res.flatCount, equals(0));

      const expectedPins = [5400.0, 8100.0, 10500.0, 11400.0, 12600.0];
      const expectedCats = [
        LapTerrainCategory.gentleClimb,
        LapTerrainCategory.gentleDescent,
        LapTerrainCategory.gentleClimb,
        LapTerrainCategory.gentleDescent,
        LapTerrainCategory.gentleClimb,
        LapTerrainCategory.gentleDescent,
      ];
      for (int i = 0; i < expectedPins.length; i++) {
        expect(
          (res.laps[i].endDistanceM - expectedPins[i]).abs(),
          lessThanOrEqualTo(60.0),
          reason: 'Pin ${i + 1} drifted from ${expectedPins[i]} m',
        );
      }
      for (int i = 0; i < res.laps.length; i++) {
        final lap = res.laps[i];
        final dz = _interpolateRawAlt(recs, lap.endDistanceM) -
            _interpolateRawAlt(recs, lap.startDistanceM);
        final avgGrade = (dz / lap.distanceM) * 100.0;
        expect(
          classifyLapTerrainCategory(
            avgGradePercent: avgGrade,
            distanceM: lap.distanceM,
            hasValidElevationStream: true,
          ),
          equals(expectedCats[i]),
        );
      }
    });

    test('Same-sign knee (2.5 km +0.8% -> 1.5 km +3.6%) splits at 2.5 km ± 60 m into gentle + steep climb', () {
      final recs = [
        for (int i = 0; i <= 400; i++)
          _rec(
            index: i,
            distanceM: i * 10.0,
            altitudeM: i * 10.0 <= 2500.0
                ? 100.0 + i * 10.0 * 0.008
                : 120.0 + (i * 10.0 - 2500.0) * 0.036,
            gradePercent: i * 10.0 <= 2500.0 ? 0.8 : 3.6,
          ),
      ];
      final res = editor.autoSplitByTerrainGrade(
        fullCleaned: recs,
        rawTotalDistanceM: 4000.0,
        hasValidElevationStream: true,
        granularity: GradeSplitGranularity.balanced,
      );
      expect(res.status, equals(GradeAutoSplitStatus.created));
      expect(res.laps.length, equals(2));
      expect(res.gentleClimbCount, equals(1));
      expect(res.steepClimbCount, equals(1));
      expect((res.laps.first.endDistanceM - 2500.0).abs(), lessThanOrEqualTo(60.0));
    });

    test('50 km synthetic profile executes well under 50 ms budget (target < 5 ms warm)', () {
      final recs = [
        for (int i = 0; i <= 5000; i++)
          _rec(
            index: i,
            distanceM: i * 10.0,
            altitudeM: 100.0 + 40.0 * math.sin(i * 10.0 / 1200.0),
          ),
      ];
      // Warmup
      editor.autoSplitByTerrainGrade(
        fullCleaned: recs,
        rawTotalDistanceM: 50000.0,
        hasValidElevationStream: true,
      );
      final sw = Stopwatch()..start();
      final res = editor.autoSplitByTerrainGrade(
        fullCleaned: recs,
        rawTotalDistanceM: 50000.0,
        hasValidElevationStream: true,
      );
      sw.stop();
      expect(res.status, equals(GradeAutoSplitStatus.created));
      // Generous CI threshold (25 ms) for headless Docker containers
      expect(sw.elapsedMilliseconds, lessThan(25));
    });

    test('Plateau extremum & leading/trailing wobble pruning behave cleanly', () {
      // Flat summit plateau between climb and descent
      final plateauRecs = [
        for (int i = 0; i <= 200; i++)
          () {
            final d = i * 10.0;
            final double alt;
            if (d < 800.0) {
              alt = 100.0 + d * 0.04; // +32 m
            } else if (d <= 1000.0) {
              alt = 132.0; // flat crest plateau
            } else {
              alt = 132.0 - (d - 1000.0) * 0.032; // -32 m
            }
            return _rec(index: i, distanceM: d, altitudeM: alt);
          }(),
      ];
      final res = editor.autoSplitByTerrainGrade(
        fullCleaned: plateauRecs,
        rawTotalDistanceM: 2000.0,
        hasValidElevationStream: true,
      );
      expect(res.status, equals(GradeAutoSplitStatus.created));
      expect(res.laps.length, equals(2));
      expect(res.climbCount, equals(1));
      expect(res.descentCount, equals(1));
      // Pin sits near plateau center (~900 m)
      expect((res.laps.first.endDistanceM - 900.0).abs(), lessThanOrEqualTo(60.0));
    });

    test('invernalissima_2026.zip real half-marathon regression (macro=2, balanced=7, detailed=9 & ±0.50% false-flat parity)', () {
      final raw = ingestor.ingestBytes(
        File('test/fixtures/invernalissima_2026.zip').readAsBytesSync(),
        fileName: 'invernalissima_2026.zip',
      );
      final prep = analyzer.prepare(raw);
      final hasElev =
          LapTrackStreamAvailability.fromPrepared(prep).hasValidElevationStream;
      expect(hasElev, isTrue);

      final macro = editor.autoSplitByTerrainGrade(
        fullCleaned: prep.fullCleanedRecords,
        rawTotalDistanceM: prep.rawTotalDistanceM,
        hasValidElevationStream: hasElev,
        granularity: GradeSplitGranularity.macro,
      );
      final balanced = editor.autoSplitByTerrainGrade(
        fullCleaned: prep.fullCleanedRecords,
        rawTotalDistanceM: prep.rawTotalDistanceM,
        hasValidElevationStream: hasElev,
        granularity: GradeSplitGranularity.balanced,
      );
      final detailed = editor.autoSplitByTerrainGrade(
        fullCleaned: prep.fullCleanedRecords,
        rawTotalDistanceM: prep.rawTotalDistanceM,
        hasValidElevationStream: hasElev,
        granularity: GradeSplitGranularity.detailed,
      );

      for (final res in [macro, balanced, detailed]) {
        expect(res.status, equals(GradeAutoSplitStatus.created));
        final sumDist =
            res.laps.fold<double>(0.0, (sum, l) => sum + l.distanceM);
        expect(
          (sumDist - prep.rawTotalDistanceM).abs(),
          lessThanOrEqualTo(0.01),
        );
        for (final lap in res.laps) {
          expect(lap.distanceM, greaterThanOrEqualTo(50.0));
          expect(lap.phase, equals(LapPhase.unknown));
          expect(lap.manualRunType, isNull);
        }
      }

      expect(macro.laps.length, equals(2));
      expect(balanced.laps.length, equals(7));
      expect(detailed.laps.length, equals(9));
      expect(macro.laps.length, lessThanOrEqualTo(balanced.laps.length));
      expect(balanced.laps.length, lessThanOrEqualTo(detailed.laps.length));

      LapTerrainCategory? catFor(EditableLap lap) {
        final dz = _interpolateRawAlt(prep.fullCleanedRecords, lap.endDistanceM) -
            _interpolateRawAlt(prep.fullCleanedRecords, lap.startDistanceM);
        final avgGrade = (dz / lap.distanceM) * 100.0;
        return classifyLapTerrainCategory(
          avgGradePercent: avgGrade,
          distanceM: lap.distanceM,
          hasValidElevationStream: true,
        );
      }

      // Macro: 0.00-14.93 km flat, 14.93-21.28 km gentleDescent
      expect(macro.laps[0].endDistanceM, closeTo(14930.0, 50.0));
      expect(catFor(macro.laps[0]), equals(LapTerrainCategory.flat));
      expect(catFor(macro.laps[1]), equals(LapTerrainCategory.gentleDescent));

      // Balanced 7 laps: exact boundary & ±0.50% false-flat parity
      const expectedBalEnds = [
        6510.0,
        9350.0,
        10810.0,
        12440.0,
        13380.0,
        14930.0,
      ];
      const expectedBalCats = [
        LapTerrainCategory.flat,
        LapTerrainCategory.flat,
        LapTerrainCategory.gentleClimb,
        LapTerrainCategory.flat,
        LapTerrainCategory.gentleDescent,
        LapTerrainCategory.gentleClimb,
        LapTerrainCategory.gentleDescent,
      ];
      for (int i = 0; i < expectedBalEnds.length; i++) {
        expect(
          balanced.laps[i].endDistanceM,
          closeTo(expectedBalEnds[i], 50.0),
          reason: 'Balanced pin ${i + 1} drifted unexpectedly',
        );
      }
      for (int i = 0; i < balanced.laps.length; i++) {
        expect(
          catFor(balanced.laps[i]),
          equals(expectedBalCats[i]),
          reason: 'Balanced L${i + 1} terrain category mismatch',
        );
      }
    });
  });
}
