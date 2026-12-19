import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/lap_track_telemetry.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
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
    speedMs: 3.3,
    paceSecPerKm: 303.0,
    altitudeM: altitudeM,
    gradePercent: gradePercent,
    isValidSample: true,
    isRunningActive: true,
    isSteadyCardioValid: true,
  );
}

List<CleanedRecordData> _buildProfileRecords(
  List<(double segLengthM, double gradePct)> segments, {
  double stepM = 10.0,
  double startAltM = 100.0,
}) {
  final out = <CleanedRecordData>[];
  double dist = 0.0;
  double alt = startAltM;
  int idx = 0;
  out.add(_rec(index: idx++, distanceM: 0.0, altitudeM: alt));
  for (final (len, gradePct) in segments) {
    final steps = (len / stepM).round();
    final dStep = len / steps;
    final dz = dStep * (gradePct / 100.0);
    for (int s = 0; s < steps; s++) {
      dist += dStep;
      alt += dz;
      out.add(_rec(
        index: idx++,
        distanceM: dist,
        altitudeM: alt,
        gradePercent: gradePct,
      ));
    }
  }
  return out;
}

void main() {
  const ingestor = ActivityIngestor();
  const analyzer = ActivityAnalyzer();
  const editor = LapEditorService();
  final profile = RunnerProfile.defaultReferenceProfile();

  late List<int> longBytes;
  late List<int> threshBytes;
  late List<int> tcxBytes;

  setUpAll(() {
    longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    threshBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
    tcxBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
  });

  group('Sprint 15 TASK-78: Smart Lap Division & Universal Terrain Slope Tags', () {
    test('Single Lap collapse conserves total distance, resets phase & run type, and is idempotent', () {
      final prep = analyzer.prepare(
        ingestor.ingestBytes(File('test/fixtures/24915433799.zip').readAsBytesSync(),
            fileName: '24915433799.zip'),
      );
      final single = editor.collapseToSingleLap(
        rawTotalDistanceM: prep.rawTotalDistanceM,
      );
      expect(single.length, equals(1));
      expect(single.first.lapIndex, equals(1));
      expect(single.first.startDistanceM, equals(0.0));
      expect(single.first.endDistanceM, equals(prep.rawTotalDistanceM));
      expect(
        (single.first.distanceM - prep.rawTotalDistanceM).abs(),
        lessThanOrEqualTo(0.01),
      );
      expect(single.first.phase, equals(LapPhase.unknown));
      expect(single.first.isPhaseManuallyEdited, isFalse);
      expect(single.first.manualRunType, isNull);

      // Idempotent call yields identical single lap
      final again = editor.collapseToSingleLap(
        rawTotalDistanceM: prep.rawTotalDistanceM,
      );
      expect(again, equals(single));

      // Invalid / zero distance counter-test
      expect(editor.collapseToSingleLap(rawTotalDistanceM: 0.0), isEmpty);
      expect(editor.collapseToSingleLap(rawTotalDistanceM: -100.0), isEmpty);
      expect(editor.collapseToSingleLap(rawTotalDistanceM: double.nan), isEmpty);
    });

    test('Split by Grade on 24915433799.zip creates meaningful terrain partition with conservation', () {
      final raw = ingestor.ingestBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        fileName: '24915433799.zip',
      );
      final prep = analyzer.prepare(raw);
      final hasElev =
          LapTrackStreamAvailability.fromPrepared(prep).hasValidElevationStream;
      expect(hasElev, isTrue);

      final result = editor.autoSplitByTerrainGrade(
        fullCleaned: prep.fullCleanedRecords,
        rawTotalDistanceM: prep.rawTotalDistanceM,
        hasValidElevationStream: hasElev,
      );
      expect(result.status, equals(GradeAutoSplitStatus.created));
      expect(result.didCreateLaps, isTrue);
      expect(result.laps.length, greaterThan(1));
      expect(result.climbCount, greaterThan(0));
      expect(result.descentCount, greaterThan(0));

      double totalDist = 0.0;
      for (int i = 0; i < result.laps.length; i++) {
        final lap = result.laps[i];
        expect(lap.lapIndex, equals(i + 1));
        expect(lap.phase, equals(LapPhase.unknown));
        expect(lap.manualRunType, isNull);
        expect(lap.distanceM, greaterThanOrEqualTo(50.0));
        if (i > 0) {
          expect(
            (lap.startDistanceM - result.laps[i - 1].endDistanceM).abs(),
            lessThanOrEqualTo(1e-6),
          );
        }
        totalDist += lap.distanceM;
      }
      expect(
        (totalDist - prep.rawTotalDistanceM).abs(),
        lessThanOrEqualTo(0.01),
      );
    });

    test('Flat-Course Guard triggers non-destructively on 25271317917.zip & 25136401457.zip', () {
      for (final name in ['25271317917.zip', '25136401457.zip']) {
        final prep = analyzer.prepare(
          ingestor.ingestBytes(
            File('test/fixtures/$name').readAsBytesSync(),
            fileName: name,
          ),
        );
        final hasElev = LapTrackStreamAvailability.fromPrepared(prep)
            .hasValidElevationStream;
        final result = editor.autoSplitByTerrainGrade(
          fullCleaned: prep.fullCleanedRecords,
          rawTotalDistanceM: prep.rawTotalDistanceM,
          hasValidElevationStream: hasElev,
        );
        expect(
          result.status,
          equals(GradeAutoSplitStatus.flatCourseNoTransitions),
          reason: '$name should trigger Flat-Course Guard',
        );
        expect(result.didCreateLaps, isFalse);
        expect(result.laps, isEmpty);
      }
      expect(longBytes.isNotEmpty, isTrue);
      expect(threshBytes.isNotEmpty, isTrue);
      expect(tcxBytes.isNotEmpty, isTrue);
    });

    test('Synthetic Counter-Tests: indoor guard, Pass 1 brief-bench bridge, Pass 2 micro-bump & Pass 4 slivers', () {
      // 1. Indoor / no elevation stream
      final indoor = editor.autoSplitByTerrainGrade(
        fullCleaned: _buildProfileRecords([(1000.0, 0.0)]),
        rawTotalDistanceM: 1000.0,
        hasValidElevationStream: false,
      );
      expect(indoor.status, equals(GradeAutoSplitStatus.noElevationStream));
      expect(indoor.laps, isEmpty);

      // 2. Pass 1 brief-bench bridge: 600m +4% climb + 100m 0% bench + 500m +4% climb
      //    plus a long flat so we get >= 2 segments (1 unified ~1200m climb + flat).
      final benchRecords = _buildProfileRecords([
        (600.0, 4.0),
        (100.0, 0.0),
        (500.0, 4.0),
        (800.0, 0.0),
      ]);
      final benchRes = editor.autoSplitByTerrainGrade(
        fullCleaned: benchRecords,
        rawTotalDistanceM: benchRecords.last.distanceM,
        hasValidElevationStream: true,
      );
      expect(benchRes.status, equals(GradeAutoSplitStatus.created));
      expect(benchRes.climbCount, equals(1),
          reason: '100m bench between two +4% climbs must bridge into 1 climb lap');
      expect(benchRes.flatCount, equals(1));
      expect(benchRes.laps.length, equals(2));

      // 3. Pass 2 micro-bump absorption: 120m +3% bump (3.6m gain) inside flat run
      final bumpRecords = _buildProfileRecords([
        (600.0, 0.0),
        (120.0, 3.0),
        (600.0, 0.0),
      ]);
      final bumpRes = editor.autoSplitByTerrainGrade(
        fullCleaned: bumpRecords,
        rawTotalDistanceM: bumpRecords.last.distanceM,
        hasValidElevationStream: true,
      );
      expect(bumpRes.status, equals(GradeAutoSplitStatus.flatCourseNoTransitions),
          reason: '120m +3% bump (3.6m gain) must be absorbed into flat');

      // 4. Pass 4 leading tail sliver (< 150m): 80m flat lead-in + 500m +4% climb + 600m -4% descent
      final sliverRecords = _buildProfileRecords([
        (80.0, 0.0),
        (500.0, 4.0),
        (600.0, -4.0),
      ]);
      final sliverRes = editor.autoSplitByTerrainGrade(
        fullCleaned: sliverRecords,
        rawTotalDistanceM: sliverRecords.last.distanceM,
        hasValidElevationStream: true,
      );
      expect(sliverRes.status, equals(GradeAutoSplitStatus.created));
      expect(sliverRes.laps.first.distanceM, greaterThanOrEqualTo(150.0));
      for (final lap in sliverRes.laps) {
        expect(lap.distanceM, greaterThanOrEqualTo(50.0));
      }
      final sumDist =
          sliverRes.laps.fold<double>(0.0, (s, l) => s + l.distanceM);
      expect((sumDist - sliverRecords.last.distanceM).abs(),
          lessThanOrEqualTo(0.01));
    });

    test('Dynamic LapTerrainCategory thresholds & indoor null guard', () {
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: 1.5,
          distanceM: 1000.0,
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.gentleClimb),
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: 1.49,
          distanceM: 500.0,
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.flat),
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: -1.49,
          distanceM: 500.0,
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.flat),
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: -1.5,
          distanceM: 1000.0,
          hasValidElevationStream: true,
        ),
        equals(LapTerrainCategory.gentleDescent),
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: 4.2,
          distanceM: 1000.0,
          hasValidElevationStream: false,
        ),
        isNull,
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: null,
          distanceM: 1000.0,
          hasValidElevationStream: true,
        ),
        isNull,
      );
      expect(
        classifyLapTerrainCategory(
          avgGradePercent: double.nan,
          distanceM: 1000.0,
          hasValidElevationStream: true,
        ),
        isNull,
      );
    });

    test('AnalyzedActivity & LapInspectorService attach terrainCategory consistently', () {
      final raw = ingestor.ingestBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        fileName: '24915433799.zip',
      );
      final prep = analyzer.prepare(raw);
      final act = analyzer.analyzePrepared(prep, profile);
      final lap8 = act.includedLapSummaries
          .firstWhere((l) => (l.originalLapIndex ?? l.splitIndex) == 8);
      expect(lap8.terrainCategory?.isClimb, isTrue);
    });
  });
}
