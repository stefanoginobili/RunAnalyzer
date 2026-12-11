import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/domain/models/lap_inspector_data.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/lap_editor_map_service.dart';
import 'package:run_analyzer/domain/services/lap_editor_service.dart';
import 'package:run_analyzer/domain/services/signal_cleaner.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';

RawFitActivity _buildPlateauAndGpsActivity({
  int sampleCount = 180,
  bool withStoppedPlateau = true,
  bool withGps = true,
  int tunnelStartSec = -1,
  int tunnelEndSec = -1,
  int lapCount = 3,
}) {
  final start = DateTime.utc(2026, 12, 11, 7, 30, 0);
  final records = <RawRecord>[];
  double dist = 0.0;

  for (int t = 0; t < sampleCount; t++) {
    final inPlateau = withStoppedPlateau && t >= 60 && t <= 90;
    final v = inPlateau ? 0.0 : 4.0;
    if (t > 0 && !inPlateau) {
      dist += v;
    }
    final inTunnel = tunnelStartSec >= 0 && t >= tunnelStartSec && t <= tunnelEndSec;
    final hasValidCoord = withGps && !inTunnel;

    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: t)),
      distanceM: dist,
      speedMs: v,
      altitudeM: 120.0 + (t * 0.05),
      gradePercent: 0.0,
      latitudeDeg: hasValidCoord ? 45.4642 + (dist / 111195.0) : null,
      longitudeDeg: hasValidCoord ? 9.1900 + (dist / 78000.0) * 0.35 : null,
      heartRateBpm: 148.0 + (t % 10),
      cadenceSpm: inPlateau ? 0.0 : 176.0,
      powerWatts: inPlateau ? 0.0 : 310.0,
      stanceTimeMs: inPlateau ? null : 240.0,
      verticalOscillationMm: inPlateau ? null : 80.0,
      stepLengthMm: inPlateau ? null : 1200.0,
      stanceTimeBalancePercent: inPlateau ? null : 50.0,
    ));
  }

  final laps = <RawLap>[];
  final perLapDist = dist / lapCount;
  for (int k = 0; k < lapCount; k++) {
    final tStart = (sampleCount * k) ~/ lapCount;
    final tEnd = k == lapCount - 1 ? sampleCount - 1 : ((sampleCount * (k + 1)) ~/ lapCount);
    laps.add(RawLap(
      lapIndex: k + 1,
      startTime: start.add(Duration(seconds: tStart)),
      endTime: start.add(Duration(seconds: tEnd)),
      totalElapsedTimeSec: (tEnd - tStart).toDouble(),
      totalTimerTimeSec: (tEnd - tStart).toDouble(),
      totalDistanceM: perLapDist,
      intensity: k == 1 ? 0 : 2,
    ));
  }

  return RawFitActivity(
    fileName: withGps ? 'synthetic_gps_plateau.fit' : 'synthetic_indoor.fit',
    fileSizeBytes: 1024,
    parsedAt: start,
    records: records,
    laps: laps,
  );
}

void main() {
  group('TASK-51 / TASK-56: Sprint 10 Pure-Dart Precision Boundary & Map Engine', () {
    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    const lapEditor = LapEditorService();
    const mapService = LapEditorMapService();

    late Uint8List longRunBytes;
    late Uint8List thresholdBytes;

    setUpAll(() {
      longRunBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      thresholdBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
    });

    group('1. Inverse Time-to-Distance Lookup & Stopped-Plateau Escape', () {
      test('interpolateDistanceAtElapsedSec is monotonic, finite, clamps bounds & handles duplicate timestamps', () {
        final raw = ingestor.ingestBytes(thresholdBytes, fileName: '25271317917.zip');
        final prep = analyzer.prepare(raw);
        final recs = prep.fullCleanedRecords;

        expect(LapEditorService.interpolateDistanceAtElapsedSec(const [], 10.0), equals(0.0));
        expect(
          LapEditorService.interpolateDistanceAtElapsedSec(recs, -50.0),
          equals(recs.first.distanceM),
        );
        expect(
          LapEditorService.interpolateDistanceAtElapsedSec(recs, double.nan),
          equals(recs.first.distanceM),
        );
        expect(
          LapEditorService.interpolateDistanceAtElapsedSec(recs, prep.rawTotalElapsedSec + 999.0),
          equals(recs.last.distanceM),
        );

        double prev = -1.0;
        for (int s = 0; s <= prep.rawTotalElapsedSec.ceil(); s += 15) {
          final d = prep.interpolateDistanceAtElapsedSec(s.toDouble());
          expect(d.isFinite, isTrue);
          expect(d, greaterThanOrEqualTo(prev));
          prev = d;
        }

        // Duplicate timestamps at t=10.0 advance deterministically without division by zero
        final t0 = DateTime.utc(2026, 12, 11, 8, 0, 0);
        final dupCleaned = [
          CleanedRecordData(
            index: 0,
            timestamp: t0,
            elapsedSec: 0.0,
            distanceM: 0.0,
            speedMs: 3.5,
            paceSecPerKm: 285.0,
            altitudeM: 100.0,
            gradePercent: 0.0,
            isValidSample: true,
            isRunningActive: true,
            isSteadyCardioValid: false,
          ),
          CleanedRecordData(
            index: 1,
            timestamp: t0.add(const Duration(seconds: 10)),
            elapsedSec: 10.0,
            distanceM: 35.0,
            speedMs: 3.5,
            paceSecPerKm: 285.0,
            altitudeM: 100.0,
            gradePercent: 0.0,
            isValidSample: true,
            isRunningActive: true,
            isSteadyCardioValid: false,
          ),
          CleanedRecordData(
            index: 2,
            timestamp: t0.add(const Duration(seconds: 10)),
            elapsedSec: 10.0,
            distanceM: 40.0,
            speedMs: 3.5,
            paceSecPerKm: 285.0,
            altitudeM: 100.0,
            gradePercent: 0.0,
            isValidSample: true,
            isRunningActive: true,
            isSteadyCardioValid: false,
          ),
          CleanedRecordData(
            index: 3,
            timestamp: t0.add(const Duration(seconds: 20)),
            elapsedSec: 20.0,
            distanceM: 80.0,
            speedMs: 4.0,
            paceSecPerKm: 250.0,
            altitudeM: 100.0,
            gradePercent: 0.0,
            isValidSample: true,
            isRunningActive: true,
            isSteadyCardioValid: false,
          ),
        ];
        final dAt10 = LapEditorService.interpolateDistanceAtElapsedSec(dupCleaned, 10.0);
        expect(dAt10, equals(40.0));
        expect(LapEditorService.interpolateDistanceAtElapsedSec(dupCleaned, 15.0), closeTo(60.0, 1e-6));
      });

      test('Counter-Test: Stopped plateau returns constant d_stop on direct entry & escapes cleanly on steppers', () {
        final raw = _buildPlateauAndGpsActivity(sampleCount: 180, withStoppedPlateau: true, lapCount: 3);
        final prep = analyzer.prepare(raw);
        final recs = prep.fullCleanedRecords;

        // Plateau spans t = 60..90 at constant distance 236.0 m
        final dAt60 = prep.interpolateDistanceAtElapsedSec(60.0);
        final dAt75 = prep.interpolateDistanceAtElapsedSec(75.0);
        final dAt89 = prep.interpolateDistanceAtElapsedSec(89.0);
        expect(dAt75, equals(dAt60));
        expect(dAt89, equals(dAt60));

        // Place boundary b_1 exactly at the start of the stopped plateau (236.0 m)
        final laps = [
          EditableLap(lapIndex: 1, startDistanceM: 0.0, endDistanceM: dAt60, phase: LapPhase.warmup),
          EditableLap(lapIndex: 2, startDistanceM: dAt60, endDistanceM: 450.0, phase: LapPhase.active),
          EditableLap(lapIndex: 3, startDistanceM: 450.0, endDistanceM: prep.rawTotalDistanceM, phase: LapPhase.cooldown),
        ];

        // Direct numeric target inside plateau [60..90] yields no boundary freeze invention
        final directTarget = lapEditor.setLapDurationSec(
          laps: laps,
          records: recs,
          lapIndex: 1,
          targetDurationSec: 75.0,
          stepperDeltaSign: 0,
        );
        expect(directTarget[0].endDistanceM, equals(dAt60));

        // Rightward stepper (+5s, escapeDirection = +1) escapes past the 30s stop cleanly!
        final escapedRight = lapEditor.setLapDurationSec(
          laps: laps,
          records: recs,
          lapIndex: 1,
          targetDurationSec: 65.0,
          stepperDeltaSign: 1,
        );
        expect(escapedRight[0].endDistanceM, greaterThan(dAt60));
        expect(escapedRight[1].startDistanceM, equals(escapedRight[0].endDistanceM));

        // Leftward stepper (-5s, escapeDirection = -1) when boundary is inside plateau also escapes leftward!
        final escapedLeft = lapEditor.setLapDurationSec(
          laps: laps,
          records: recs,
          lapIndex: 1,
          targetDurationSec: 65.0,
          stepperDeltaSign: -1,
        );
        // Wait: 65s is inside plateau -> d == dAt60 -> escapeDir -1 -> steps before dAt60!
        expect(escapedLeft[0].endDistanceM, lessThan(dAt60));

        // Case B (Last Lap N): boundary b_2 placed at plateau dAt60; shrinking Lap N (-5s) escapes rightward!
        final caseBLaps = [
          const EditableLap(lapIndex: 1, startDistanceM: 0.0, endDistanceM: 120.0, phase: LapPhase.warmup),
          EditableLap(lapIndex: 2, startDistanceM: 120.0, endDistanceM: dAt60, phase: LapPhase.active),
          EditableLap(lapIndex: 3, startDistanceM: dAt60, endDistanceM: prep.rawTotalDistanceM, phase: LapPhase.cooldown),
        ];
        final boundsLap3 = LapEditorService.computeLapLengthBounds(
          laps: caseBLaps,
          records: recs,
          lapIndex: 3,
        );
        final shrunkLap3 = lapEditor.setLapDurationSec(
          laps: caseBLaps,
          records: recs,
          lapIndex: 3,
          targetDurationSec: boundsLap3.currentDurationSec - 5.0,
          stepperDeltaSign: -1,
        );
        expect(shrunkLap3[2].startDistanceM, greaterThan(dAt60));
      });
    });

    group('2. Local Boundary Shift Equations (Case A / Case B / N==1 Guard) & Input Parsers', () {
      test('Case A (1..N-1) shifts ONLY b_i, preserves non-adjacent laps & conserves total distance', () {
        final raw = ingestor.ingestBytes(thresholdBytes, fileName: '25271317917.zip');
        final prep = analyzer.prepare(raw);
        final baseLaps = lapEditor.fromFitLaps(
          resolvedRawLaps: prep.resolvedRawLaps,
          rawTotalDistanceM: prep.rawTotalDistanceM,
        );

        // Edit Lap 2 distance to 1800.0 m -> moves ONLY b_2 (between Lap 2 & Lap 3)
        final shifted = lapEditor.setLapDistanceM(
          laps: baseLaps,
          lapIndex: 2,
          targetDistanceM: 1800.0,
        );
        expect(shifted.length, equals(baseLaps.length));
        expect(shifted[0], equals(baseLaps[0])); // Lap 1 untouched
        expect(shifted[1].startDistanceM, equals(baseLaps[1].startDistanceM));
        expect(shifted[1].distanceM, closeTo(1800.0, 0.01));
        expect(shifted[2].startDistanceM, equals(shifted[1].endDistanceM));
        expect(shifted[2].endDistanceM, equals(baseLaps[2].endDistanceM));
        for (int k = 3; k < baseLaps.length; k++) {
          expect(shifted[k], equals(baseLaps[k])); // Laps 4..N bit-for-bit invariant
        }
        final sumM = shifted.fold<double>(0.0, (s, l) => s + l.distanceM);
        expect(sumM, closeTo(prep.rawTotalDistanceM, 0.01));

        // Edit Lap 2 duration to 400 s -> moves ONLY b_2
        final durShifted = lapEditor.setLapDurationSec(
          laps: baseLaps,
          records: prep.fullCleanedRecords,
          lapIndex: 2,
          targetDurationSec: 400.0,
        );
        expect(durShifted[0], equals(baseLaps[0]));
        for (int k = 3; k < baseLaps.length; k++) {
          expect(durShifted[k], equals(baseLaps[k]));
        }
        final boundsAfter = LapEditorService.computeLapLengthBounds(
          laps: durShifted,
          records: prep.fullCleanedRecords,
          lapIndex: 2,
        );
        expect(boundsAfter.currentDurationSec, closeTo(400.0, 1.5));
      });

      test('Case B (Last Lap N) shifts ONLY start boundary b_{N-1} & enforces 50 m clamping', () {
        final raw = ingestor.ingestBytes(thresholdBytes, fileName: '25271317917.zip');
        final prep = analyzer.prepare(raw);
        final baseLaps = lapEditor.fromFitLaps(
          resolvedRawLaps: prep.resolvedRawLaps,
          rawTotalDistanceM: prep.rawTotalDistanceM,
        );
        final n = baseLaps.length;

        // Shrink/grow Last Lap N to 900.0 m -> ONLY b_{N-1} changes
        final shifted = lapEditor.setLapDistanceM(
          laps: baseLaps,
          lapIndex: n,
          targetDistanceM: 900.0,
        );
        for (int k = 0; k < n - 2; k++) {
          expect(shifted[k], equals(baseLaps[k]));
        }
        expect(shifted[n - 1].endDistanceM, equals(prep.rawTotalDistanceM));
        expect(shifted[n - 1].distanceM, closeTo(900.0, 0.01));
        expect(shifted[n - 2].endDistanceM, equals(shifted[n - 1].startDistanceM));

        // Counter-test: Requesting 5.0 m clamps strictly to minLapDistanceM (50.0 m)
        final clampedMin = lapEditor.setLapDistanceM(
          laps: baseLaps,
          lapIndex: n,
          targetDistanceM: 5.0,
        );
        expect(clampedMin[n - 1].distanceM, closeTo(50.0, 0.01));
        expect(clampedMin[n - 2].distanceM, greaterThanOrEqualTo(50.0));

        // Counter-test: Requesting huge distance clamps so Lap N-1 >= 50.0 m
        final clampedMax = lapEditor.setLapDistanceM(
          laps: baseLaps,
          lapIndex: n,
          targetDistanceM: 999999.0,
        );
        expect(clampedMax[n - 2].distanceM, closeTo(50.0, 0.01));
      });

      test('Counter-Test: Single-Lap (N == 1) disables length editing & preserves bounds safely', () {
        final raw = _buildPlateauAndGpsActivity(sampleCount: 100, withStoppedPlateau: false, lapCount: 1);
        final prep = analyzer.prepare(raw);
        final singleLap = [
          EditableLap(
            lapIndex: 1,
            startDistanceM: 0.0,
            endDistanceM: prep.rawTotalDistanceM,
            phase: LapPhase.unknown,
          ),
        ];

        final bounds = LapEditorService.computeLapLengthBounds(
          laps: singleLap,
          records: prep.fullCleanedRecords,
          lapIndex: 1,
        );
        expect(bounds.canEditLength, isFalse);
        expect(bounds.markerIndex, equals(-1));

        final afterDist = lapEditor.setLapDistanceM(
          laps: singleLap,
          lapIndex: 1,
          targetDistanceM: 200.0,
        );
        expect(identical(afterDist, singleLap), isTrue);

        final afterDur = lapEditor.setLapDurationSec(
          laps: singleLap,
          records: prep.fullCleanedRecords,
          lapIndex: 1,
          targetDurationSec: 50.0,
        );
        expect(identical(afterDur, singleLap), isTrue);
      });

      test('Strict input parsers handle MM:SS, H:MM:SS, seconds, dot/comma km & reject malformed inputs', () {
        expect(LapEditorService.parseDurationSec('04:55'), equals(295.0));
        expect(LapEditorService.parseDurationSec(' 1:02:15 '), equals(3735.0));
        expect(LapEditorService.parseDurationSec('295'), equals(295.0));
        expect(LapEditorService.parseDurationSec('0'), equals(0.0));
        expect(LapEditorService.parseDurationSec('-5'), isNull);
        expect(LapEditorService.parseDurationSec('04:60'), isNull);
        expect(LapEditorService.parseDurationSec('1:60:00'), isNull);
        expect(LapEditorService.parseDurationSec('abc'), isNull);
        expect(LapEditorService.parseDurationSec(''), isNull);
        expect(LapEditorService.parseDurationSec('1:02:03:04'), isNull);

        expect(LapEditorService.parseDistanceKmToMeters('1.02'), closeTo(1020.0, 1e-6));
        expect(LapEditorService.parseDistanceKmToMeters(' 1,02 '), closeTo(1020.0, 1e-6));
        expect(LapEditorService.parseDistanceKmToMeters('0.05'), closeTo(50.0, 1e-6));
        expect(LapEditorService.parseDistanceKmToMeters('0'), isNull);
        expect(LapEditorService.parseDistanceKmToMeters('-1.2'), isNull);
        expect(LapEditorService.parseDistanceKmToMeters('abc'), isNull);
        expect(LapEditorService.parseDistanceKmToMeters('1e3'), isNull);
        expect(LapEditorService.parseDistanceKmToMeters('NaN'), isNull);
      });
    });

    group('3. Full-Run Map Snapshot, O(log M) Beacon, Fallbacks & Atomic Controller Commit', () {
      test('LapEditorMapService applies RDP > 2500 vertices, preserves <= 2500, & resolves ±15s/±75m + tunnel hide', () {
        final longRaw = ingestor.ingestBytes(longRunBytes, fileName: '24915433799.zip');
        final longPrep = analyzer.prepare(longRaw);
        final longLaps = lapEditor.fromFitLaps(
          resolvedRawLaps: longPrep.resolvedRawLaps,
          rawTotalDistanceM: longPrep.rawTotalDistanceM,
        );
        final longSnap = mapService.buildFullRunSnapshot(
          prepared: longPrep,
          draftLaps: longLaps,
          draftFilterState: const LapFilterState(selectedPhases: {PhaseFilterGroup.unstructured}),
        );
        expect(longSnap.hasValidGpsTrack, isTrue);
        expect(longSnap.totalRawVertices, greaterThan(2500));
        expect(longSnap.rdpApplied, isTrue);
        expect(longSnap.totalRenderedVertices, lessThan(longSnap.totalRawVertices));
        expect(longSnap.interiorBoundaryPins.length, equals(longLaps.length - 1));

        // Short GPS run <= 2500 vertices -> un-simplified, short GPS gap resolves via ±15s/±75m, long tunnel returns null
        final shortGapRaw = _buildPlateauAndGpsActivity(
          sampleCount: 180,
          withStoppedPlateau: false,
          withGps: true,
          tunnelStartSec: 30,
          tunnelEndSec: 38, // 9s gap (< 15s) -> fallback resolves!
          lapCount: 3,
        );
        final shortPrep = analyzer.prepare(shortGapRaw);
        final shortLaps = lapEditor.fromFitLaps(
          resolvedRawLaps: shortPrep.resolvedRawLaps,
          rawTotalDistanceM: shortPrep.rawTotalDistanceM,
        );
        final shortSnap = mapService.buildFullRunSnapshot(
          prepared: shortPrep,
          draftLaps: shortLaps,
          draftFilterState: const LapFilterState(selectedPhases: {PhaseFilterGroup.active}),
        );
        expect(shortSnap.hasValidGpsTrack, isTrue);
        expect(shortSnap.totalRawVertices, lessThanOrEqualTo(2500));
        expect(shortSnap.rdpApplied, isFalse);

        final gapTelemetry = LapEditorMapService.resolveCursorTelemetry(
          prepared: shortPrep,
          draftLaps: shortLaps,
          draftFilterState: const LapFilterState(selectedPhases: {PhaseFilterGroup.active}),
          distanceM: 34 * 4.0, // inside 9s GPS gap
        );
        expect(gapTelemetry.hasBeacon, isTrue);
        expect(gapTelemetry.smoothed5sPaceSecPerKm, isNotNull);
        expect(gapTelemetry.smoothed5sGapSecPerKm, isNotNull);

        // Long tunnel (> 15s and > 75m without valid GPS) hides beacon cleanly
        final tunnelRaw = _buildPlateauAndGpsActivity(
          sampleCount: 200,
          withStoppedPlateau: false,
          withGps: true,
          tunnelStartSec: 40,
          tunnelEndSec: 120,
          lapCount: 3,
        );
        final tunnelPrep = analyzer.prepare(tunnelRaw);
        final midTunnelPt = LapEditorMapService.resolveGpsAtDistance(
          tunnelPrep.fullCleanedRecords,
          80 * 4.0,
        );
        expect(midTunnelPt, isNull);

        // Indoor GPS-less activity returns empty snapshot
        final indoorRaw = _buildPlateauAndGpsActivity(withGps: false, withStoppedPlateau: false);
        final indoorPrep = analyzer.prepare(indoorRaw);
        final indoorSnap = mapService.buildFullRunSnapshot(
          prepared: indoorPrep,
          draftLaps: lapEditor.fromAuto1Km(rawTotalDistanceM: indoorPrep.rawTotalDistanceM),
          draftFilterState: const LapFilterState(selectedPhases: {PhaseFilterGroup.unstructured}),
        );
        expect(indoorSnap.hasValidGpsTrack, isFalse);
        expect(indoorSnap.segments, isEmpty);
        expect(LapEditorMapService.boundsForLaps(indoorSnap, {1}), isNull);
      });

      test('LapEditorMapService.boundsForLaps computes tight single-lap, union pair, and empty/indoor nulls', () {
        final raw = ingestor.ingestBytes(longRunBytes, fileName: '24915433799.zip');
        final prep = analyzer.prepare(raw);
        final laps = lapEditor.fromFitLaps(
          resolvedRawLaps: prep.resolvedRawLaps,
          rawTotalDistanceM: prep.rawTotalDistanceM,
        );
        final snap = mapService.buildFullRunSnapshot(
          prepared: prep,
          draftLaps: laps,
          draftFilterState: const LapFilterState(selectedPhases: {PhaseFilterGroup.unstructured}),
        );

        final b1 = LapEditorMapService.boundsForLaps(snap, {1});
        final b2 = LapEditorMapService.boundsForLaps(snap, {2});
        final bPair = LapEditorMapService.boundsForLaps(snap, {1, 2});

        expect(b1, isNotNull);
        expect(b2, isNotNull);
        expect(bPair, isNotNull);
        expect(bPair!.minLatDeg, closeTo(math.min(b1!.minLatDeg, b2!.minLatDeg), 1e-7));
        expect(bPair.maxLatDeg, closeTo(math.max(b1.maxLatDeg, b2.maxLatDeg), 1e-7));
        expect(bPair.minLonDeg, closeTo(math.min(b1.minLonDeg, b2.minLonDeg), 1e-7));
        expect(bPair.maxLonDeg, closeTo(math.max(b1.maxLonDeg, b2.maxLonDeg), 1e-7));
        // Tight single lap covers strictly smaller area than full 29-lap marathon long run
        expect(
          b2.maxLatDeg - b2.minLatDeg,
          lessThan(snap.fullRunBounds.maxLatDeg - snap.fullRunBounds.minLatDeg),
        );

        expect(LapEditorMapService.boundsForLaps(snap, const {}), isNull);
        expect(LapEditorMapService.boundsForLaps(snap, {999}), isNull);
      });

      test('AppController.applyLapEditorDraft commits atomically in 1 revision & rejects §10.8.1 violation', () async {
        final controller = AppController(storage: InMemoryStorageAdapter());
        await controller.profileRepo.initialize();
        controller.ingestAndAnalyzeBytes(
          thresholdBytes,
          '25271317917.zip',
          sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
        );

        final revBefore = controller.analysisRevision;
        final lapsBefore = controller.editableLaps;
        final shifted = lapEditor.setLapDistanceM(
          laps: lapsBefore,
          lapIndex: 2,
          targetDistanceM: 1700.0,
        );

        // Counter-test: empty filter state fails §10.8.1 guardrail & leaves state unchanged
        final rejected = controller.applyLapEditorDraft(
          editableLaps: shifted,
          lapSource: LapSource.custom,
          filterState: const LapFilterState(selectedPhases: {}),
        );
        expect(rejected, isFalse);
        expect(controller.analysisRevision, equals(revBefore));
        expect(controller.editableLaps, equals(lapsBefore));
        expect(controller.filterFeedbackReason, equals(FilterGuardrailReason.minOneActiveLapRequired));

        // Valid draft commits in exactly ONE analysisRevision increment
        final accepted = controller.applyLapEditorDraft(
          editableLaps: shifted,
          lapSource: LapSource.custom,
          filterState: const LapFilterState(selectedPhases: {PhaseFilterGroup.active}),
          mapTileStyle: MapTileStyle.topo,
        );
        expect(accepted, isTrue);
        expect(controller.analysisRevision, equals(revBefore + 1));
        expect(controller.lapSource, equals(LapSource.custom));
        expect(controller.mapTileStyle, equals(MapTileStyle.topo));
        expect(controller.editableLaps[1].distanceM, closeTo(1700.0, 0.01));
      });
    });
  });
}
