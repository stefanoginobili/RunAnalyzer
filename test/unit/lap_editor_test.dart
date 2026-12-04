import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/lap_editor_service.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';

RawFitActivity _buildSyntheticNoLapRun({
  required int durationSec,
  required double speedMs,
}) {
  final start = DateTime.utc(2026, 12, 3, 8, 0, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int t = 0; t < durationSec; t++) {
    if (t > 0) dist += speedMs;
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: t)),
      distanceM: dist,
      speedMs: speedMs,
      altitudeM: 100.0,
      gradePercent: 0.0,
      heartRateBpm: 150.0,
      cadenceSpm: 178.0,
      powerWatts: 340.0,
      stanceTimeMs: 245.0,
      verticalOscillationMm: 78.0,
      stepLengthMm: (60.0 * speedMs / 178.0) * 1000.0,
      stanceTimeBalancePercent: 50.0,
    ));
  }
  return RawFitActivity(
    fileName: 'nolaps.fit',
    fileSizeBytes: 512,
    parsedAt: start,
    records: records,
    laps: const [],
  );
}

void main() {
  group('Sprint 5 (TASK-21/22): Editable Laps, LapEditorService & Unified Pipeline', () {
    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    const lapEditor = LapEditorService();

    late Uint8List thresholdZipBytes;
    late Uint8List longRunZipBytes;

    setUpAll(() {
      thresholdZipBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      longRunZipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    });

    group('1. Pure-Dart Partition Invariants, Fallbacks & Sliver Absorption', () {
      test('fromFitLaps builds gapless partition on both real fixtures & falls back to Auto 1 km when 0 FIT laps', () {
        final thresholdRaw =
            ingestor.ingestBytes(thresholdZipBytes, fileName: '25271317917.zip');
        final thresholdPrep = analyzer.prepare(thresholdRaw);
        final thresholdLaps = lapEditor.fromFitLaps(
          resolvedRawLaps: thresholdPrep.trimDetection.resolvedRawLaps,
          rawTotalDistanceM: thresholdPrep.fullRange.rawTotalDistanceM,
        );

        expect(thresholdLaps.length, equals(10));
        expect(thresholdLaps.first.startDistanceM, equals(0.0));
        expect(
          thresholdLaps.last.endDistanceM,
          equals(thresholdPrep.fullRange.rawTotalDistanceM),
        );
        for (int i = 0; i < thresholdLaps.length; i++) {
          expect(thresholdLaps[i].lapIndex, equals(i + 1));
          expect(thresholdLaps[i].isPhaseManuallyEdited, isFalse);
          if (i > 0) {
            expect(
              thresholdLaps[i].startDistanceM,
              equals(thresholdLaps[i - 1].endDistanceM),
            );
          }
        }
        expect(thresholdLaps[0].phase, equals(LapPhase.warmup));
        expect(thresholdLaps[1].phase, equals(LapPhase.active));
        expect(thresholdLaps[2].phase, equals(LapPhase.rest));
        expect(thresholdLaps[8].phase, equals(LapPhase.cooldown));

        // Counter-test: 0 FIT laps fallback cleanly to Auto 1 km with LapPhase.unknown
        final noLapRaw = _buildSyntheticNoLapRun(durationSec: 800, speedMs: 4.0);
        final noLapPrep = analyzer.prepare(noLapRaw);
        final noLapAnalyzed = analyzer.analyzePrepared(
          noLapPrep,
          RunnerProfile.defaultReferenceProfile(),
        );
        expect(noLapAnalyzed.lapSource, equals(LapSource.auto1Km));
        expect(noLapAnalyzed.editableLaps.length, equals(4)); // 3196 m -> 1k, 2k, 3k, 3.196k
        expect(
          noLapAnalyzed.editableLaps.every((l) => l.phase == LapPhase.unknown),
          isTrue,
        );
      });

      test('fromAuto1Km absorbs trailing micro-slivers < 50 m & assigns neutral LapPhase.unknown', () {
        // 10,018 m -> trailing 18 m < 50 m absorbed into Lap 10
        final lapsAbsorbed = lapEditor.fromAuto1Km(rawTotalDistanceM: 10018.0);
        expect(lapsAbsorbed.length, equals(10));
        expect(lapsAbsorbed.last.lapIndex, equals(10));
        expect(lapsAbsorbed.last.startDistanceM, equals(9000.0));
        expect(lapsAbsorbed.last.endDistanceM, equals(10018.0));
        expect(lapsAbsorbed.every((l) => l.phase == LapPhase.unknown), isTrue);

        // 10,050 m -> trailing 50.0 m >= 50 m preserved as Lap 11
        final lapsPreserved = lapEditor.fromAuto1Km(rawTotalDistanceM: 10050.0);
        expect(lapsPreserved.length, equals(11));
        expect(lapsPreserved.last.startDistanceM, equals(10000.0));
        expect(lapsPreserved.last.endDistanceM, equals(10050.0));

        // 28,900.38 m -> trailing 900.38 m >= 50 m preserved as 29 laps
        final longAuto = lapEditor.fromAuto1Km(rawTotalDistanceM: 28900.38);
        expect(longAuto.length, equals(29));
        expect(longAuto.last.endDistanceM, equals(28900.38));
      });
    });

    group('2. 50 m Guardrails, Zero Crossing & Dominant-Segment Phase Merge Counter-Tests', () {
      test('Counter-Test: 50 m minimum guardrail blocks near-boundary split & clamps marker movement', () {
        final laps = [
          const EditableLap(
            lapIndex: 1,
            startDistanceM: 0.0,
            endDistanceM: 1000.0,
            phase: LapPhase.warmup,
          ),
          const EditableLap(
            lapIndex: 2,
            startDistanceM: 1000.0,
            endDistanceM: 1120.0,
            phase: LapPhase.active,
          ),
          const EditableLap(
            lapIndex: 3,
            startDistanceM: 1120.0,
            endDistanceM: 2000.0,
            phase: LapPhase.rest,
          ),
        ];

        // Inside Lap 2 [1000..1120]: < 50 m from either end is blocked
        expect(lapEditor.canAddMarkerAt(laps, 1049.0), isFalse);
        expect(lapEditor.canAddMarkerAt(laps, 1071.0), isFalse);
        expect(identical(lapEditor.addMarkerAt(laps, 1049.0), laps), isTrue);

        // At 1060 m (>= 50 m from both ends): allowed & inherits LapPhase.active
        expect(lapEditor.canAddMarkerAt(laps, 1060.0), isTrue);
        final split = lapEditor.addMarkerAt(laps, 1060.0);
        expect(split.length, equals(4));
        expect(split[1].startDistanceM, equals(1000.0));
        expect(split[1].endDistanceM, equals(1060.0));
        expect(split[2].startDistanceM, equals(1060.0));
        expect(split[2].endDistanceM, equals(1120.0));
        expect(split[1].phase, equals(LapPhase.active));
        expect(split[2].phase, equals(LapPhase.active));
        expect(split.map((l) => l.lapIndex).toList(), equals([1, 2, 3, 4]));

        // Sub-100 m lap cannot be split anywhere
        const tinyLaps = [
          EditableLap(lapIndex: 1, startDistanceM: 0.0, endDistanceM: 90.0),
        ];
        expect(lapEditor.canAddMarkerAt(tinyLaps, 45.0), isFalse);

        // Moving marker 0 (between 0 and 1120) is strictly clamped to [50.0, 1070.0] -> never crosses!
        final movedLow = lapEditor.moveMarkerTo(laps, 0, -250.0);
        expect(movedLow[0].endDistanceM, equals(50.0));
        expect(movedLow[1].startDistanceM, equals(50.0));

        final movedHigh = lapEditor.moveMarkerTo(laps, 0, 1500.0);
        expect(movedHigh[0].endDistanceM, equals(1070.0));
        expect(movedHigh[1].startDistanceM, equals(1070.0));
        expect(movedHigh[1].distanceM, equals(50.0));
      });

      test('Counter-Test: removeMarkerAt applies dominant-segment inheritance, leading tie-break & outer anchor immutability', () {
        // 1600 m Active + 200 m Rest -> Active
        const leftDominant = [
          EditableLap(lapIndex: 1, startDistanceM: 0.0, endDistanceM: 1600.0, phase: LapPhase.active),
          EditableLap(lapIndex: 2, startDistanceM: 1600.0, endDistanceM: 1800.0, phase: LapPhase.rest),
        ];
        final mergedLeftDom = lapEditor.removeMarkerAt(leftDominant, 0);
        expect(mergedLeftDom.length, equals(1));
        expect(mergedLeftDom.first.phase, equals(LapPhase.active));
        expect(mergedLeftDom.first.distanceM, equals(1800.0));

        // 200 m Rest + 1600 m Active -> Active
        const rightDominant = [
          EditableLap(lapIndex: 1, startDistanceM: 0.0, endDistanceM: 200.0, phase: LapPhase.rest),
          EditableLap(lapIndex: 2, startDistanceM: 200.0, endDistanceM: 1800.0, phase: LapPhase.active),
        ];
        final mergedRightDom = lapEditor.removeMarkerAt(rightDominant, 0);
        expect(mergedRightDom.length, equals(1));
        expect(mergedRightDom.first.phase, equals(LapPhase.active));

        // Exact tie: 1000 m Warm-Up + 1000 m Cool-Down -> preserves leading Warm-Up
        const tieLaps = [
          EditableLap(lapIndex: 1, startDistanceM: 0.0, endDistanceM: 1000.0, phase: LapPhase.warmup),
          EditableLap(lapIndex: 2, startDistanceM: 1000.0, endDistanceM: 2000.0, phase: LapPhase.cooldown),
        ];
        final mergedTie = lapEditor.removeMarkerAt(tieLaps, 0);
        expect(mergedTie.length, equals(1));
        expect(mergedTie.first.phase, equals(LapPhase.warmup));

        // Outer anchors (markerIndex -1 and laps.length - 1) cannot be removed
        expect(identical(lapEditor.removeMarkerAt(tieLaps, -1), tieLaps), isTrue);
        expect(identical(lapEditor.removeMarkerAt(tieLaps, 1), tieLaps), isTrue);
      });
    });

    group('3. Downstream Activation, Zero Forced Jump & Real-Fixture Scenarios A & B', () {
      test('Counter-Test: Manual Active+Rest phases unlock Work-Bout Pa:Hr & RunTypeDetector on 24915433799.zip', () async {
        final controller = AppController(storage: InMemoryStorageAdapter());
        await controller.profileRepo.initialize();
        controller.ingestAndAnalyzeBytes(
          longRunZipBytes,
          '24915433799.zip',
          sampleFixture: SampleFixtureId.longRun24915433799,
        );

        final initialAnalyzed = controller.analyzedActivity!;
        expect(initialAnalyzed.isWorkBoutDecoupling, isFalse);
        expect(initialAnalyzed.autoDetectedRunType, equals(SessionRunType.longRun));

        // Assign manual Active/Rest phases on Laps 5..9
        controller.setLapPhase(5, LapPhase.active);
        controller.setLapPhase(6, LapPhase.rest);
        controller.setLapPhase(7, LapPhase.active);
        controller.setLapPhase(8, LapPhase.rest);
        controller.setLapPhase(9, LapPhase.active);

        final withManualBouts = controller.analyzedActivity!;
        expect(controller.lapSource, equals(LapSource.custom));
        expect(withManualBouts.isWorkBoutDecoupling, isTrue);
        expect(
          withManualBouts.aerobicDecouplingPaHrPercent,
          isNot(equals(initialAnalyzed.aerobicDecouplingPaHrPercent)),
        );

        // Switching to Auto 1 km resets phases to unknown and cleanly deactivates Work-Bout Pa:Hr
        controller.resetLapsToAuto1Km();
        expect(controller.lapSource, equals(LapSource.auto1Km));
        expect(controller.analyzedActivity!.isWorkBoutDecoupling, isFalse);
        expect(
          controller.editableLaps.every((l) => l.phase == LapPhase.unknown),
          isTrue,
        );
      });

      test('Counter-Test: Manual Warm-Up triggers zero slider jump, exposes Apply Phase Trim & sets G_eff = 0 s', () async {
        final controller = AppController(storage: InMemoryStorageAdapter());
        await controller.profileRepo.initialize();
        controller.ingestAndAnalyzeBytes(
          longRunZipBytes,
          '24915433799.zip',
          sampleFixture: SampleFixtureId.longRun24915433799,
        );

        final trimBefore = controller.activeTrimRange!;
        expect(trimBefore.isTrimmed, isFalse);
        expect(controller.canApplyPhaseTrim, isFalse);

        // Core-block safety guardrail: tagging ALL laps Warm-Up must NOT offer trim
        final prep = controller.preparedActivity!;
        final allWarmup = controller.editableLaps
            .map((l) => l.copyWith(phase: LapPhase.warmup))
            .toList();
        expect(
          lapEditor.detectPhaseTrimRange(
            editableLaps: allWarmup,
            fullCleaned: prep.fullCleanedRecords,
            trimDetector: analyzer.trimDetector,
          ),
          isNull,
        );

        // Scenario B: Merge Lap 1 + Lap 2 -> 28 laps, tag Lap 1 as Warm-Up (~2.00 km, >= 180s)
        controller.removeLapMarker(0);
        expect(controller.editableLaps.length, equals(28));
        controller.setLapPhase(1, LapPhase.warmup);

        // Zero forced slider jump invariant!
        expect(controller.activeTrimRange, equals(trimBefore));
        expect(controller.activeTrimRange!.isTrimmed, isFalse);
        expect(controller.canApplyPhaseTrim, isTrue);
        expect(
          controller.availablePhaseTrimRange!.startDistanceM,
          closeTo(2004.0, 20.0),
        );

        // User-triggered Apply Phase Trim -> excludes 2.00 km leading WU and zeroes G_eff
        controller.applyPhaseTrim();
        expect(controller.activeTrimRange!.isTrimmed, isTrue);
        expect(controller.activeTrimRange!.startDistanceM, closeTo(2004.0, 20.0));
        expect(controller.analyzedActivity!.effectiveWarmupGateSec, equals(0.0));
        expect(controller.analyzedActivity!.trimmedLaps.first.name, equals('Lap 2'));
        expect(controller.analyzedActivity!.trimmedLaps.first.originalLapIndex, equals(2));
        expect(controller.analyzedActivity!.trimmedLaps.first.startDistanceM, closeTo(0.0, 2.0));
        expect(controller.canApplyPhaseTrim, isFalse);
      });

      test('Scenario A (25271317917.zip): Mid-repeat split of Lap 2 -> Auto 1 km -> FIT Laps restore', () async {
        final controller = AppController(storage: InMemoryStorageAdapter());
        await controller.profileRepo.initialize();
        controller.ingestAndAnalyzeBytes(
          thresholdZipBytes,
          '25271317917.zip',
          sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
        );

        // Initial auto-trimmed state: 10 raw FIT laps, 7 trimmed laps (Lap 2..8), Work-Bout Pa:Hr active
        final initAct = controller.analyzedActivity!;
        expect(controller.lapSource, equals(LapSource.fitOriginal));
        expect(controller.editableLaps.length, equals(10));
        expect(initAct.trimmedLaps.length, equals(7));
        expect(initAct.isWorkBoutDecoupling, isTrue);
        final initPaHr = initAct.aerobicDecouplingPaHrPercent!;
        expect(initPaHr, closeTo(0.80, 0.25));
        expect(initAct.sessionRunType, equals(SessionRunType.tempoThreshold));

        // Step 1: Split Lap 2 mid-repeat at 2.71 km (~800 m into 1600 m Active repeat)
        final lap2Orig = controller.editableLaps[1];
        const splitDistM = 2710.0;
        expect(splitDistM, inExclusiveRange(lap2Orig.startDistanceM, lap2Orig.endDistanceM));
        controller.addLapMarker(splitDistM);

        final splitAct = controller.analyzedActivity!;
        expect(controller.lapSource, equals(LapSource.custom));
        expect(controller.editableLaps.length, equals(11));
        expect(splitAct.trimmedLaps.length, equals(8));
        expect(
          splitAct.trimmedLaps.map((l) => l.name).toList(),
          equals(['Lap 2', 'Lap 3', 'Lap 4', 'Lap 5', 'Lap 6', 'Lap 7', 'Lap 8', 'Lap 9']),
        );
        expect(splitAct.trimmedLaps[0].lapPhase, equals(LapPhase.active));
        expect(splitAct.trimmedLaps[1].lapPhase, equals(LapPhase.active));
        expect(splitAct.trimmedLaps[0].distanceM, closeTo(796.5, 20.0));
        expect(splitAct.trimmedLaps[1].distanceM, closeTo(804.0, 20.0));
        expect(splitAct.trimmedLaps[0].avgHeartRateBpm, isNotNull);
        expect(splitAct.trimmedLaps[1].avgHeartRateBpm, isNotNull);
        expect(splitAct.isWorkBoutDecoupling, isTrue);

        // Step 2: Switch to Auto 1 km across active trim [1.91, 9.82] km
        // 25271317917.zip raw total distance is ~12.10 km (> 12,050 m) -> 13 uniform Auto 1 km laps
        controller.resetLapsToAuto1Km();
        final autoAct = controller.analyzedActivity!;
        expect(controller.lapSource, equals(LapSource.auto1Km));
        expect(controller.editableLaps.length, equals(13));
        expect(autoAct.isWorkBoutDecoupling, isFalse);
        expect(autoAct.trimmedLaps.first.originalLapIndex, equals(2));
        expect(autoAct.trimmedLaps.first.isPartialStart, isTrue);
        expect(autoAct.trimmedLaps.first.startDistanceM, closeTo(0.0, 1.0));
        expect(autoAct.trimmedLaps.last.originalLapIndex, equals(10));
        expect(autoAct.trimmedLaps.last.isPartialEnd, isTrue);

        // Also test live moveLapMarker on Lap 2/3 split boundary
        controller.resetLapsToFit();
        controller.addLapMarker(splitDistM);
        controller.moveLapMarker(1, 2800.0);
        expect(controller.editableLaps[1].endDistanceM, closeTo(2800.0, 0.1));
        expect(controller.editableLaps[2].startDistanceM, closeTo(2800.0, 0.1));
        controller.resetLapsToFit();
        final restoredAct = controller.analyzedActivity!;
        expect(controller.lapSource, equals(LapSource.fitOriginal));
        expect(controller.editableLaps.length, equals(10));
        expect(restoredAct.trimmedLaps.length, equals(7));
        expect(
          restoredAct.trimmedLaps.map((l) => l.name).toList(),
          equals(['Lap 2', 'Lap 3', 'Lap 4', 'Lap 5', 'Lap 6', 'Lap 7', 'Lap 8']),
        );
        expect(restoredAct.isWorkBoutDecoupling, isTrue);
        expect(restoredAct.aerobicDecouplingPaHrPercent!, closeTo(initPaHr, 0.01));
      });
    });
  });
}
