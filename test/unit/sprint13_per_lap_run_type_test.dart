import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/heuristic_phase_detection.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/models/split_summary.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/chart_reading_guide_builder.dart';
import 'package:run_analyzer/domain/services/kpi_tooltip_builder.dart';
import 'package:run_analyzer/domain/services/lap_editor_service.dart';
import 'package:run_analyzer/domain/services/lap_inspector_service.dart';
import 'package:run_analyzer/domain/services/run_type_detector.dart';
import 'package:run_analyzer/domain/services/split_calculator.dart';
import 'package:run_analyzer/domain/services/split_tooltip_builder.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';
import 'package:run_analyzer/ui/header/lap_editor/lap_editor_draft_controller.dart';

SplitSummary _splitStub({
  int index = 1,
  LapPhase phase = LapPhase.active,
  double distanceM = 1000.0,
  double durationSec = 275.0,
  double avgSpeedMs = 3.636,
  double? avgGapSpeedMs,
  double? avgHrBpm = 155.0,
  int activeSampleCount = 275,
  SessionRunType? autoRunType,
  SessionRunType? effectiveRunType,
}) {
  final gapSpeed = avgGapSpeedMs ?? avgSpeedMs;
  final pace = avgSpeedMs > 0.1 ? 1000.0 / avgSpeedMs : 0.0;
  final gapPace = gapSpeed > 0.1 ? 1000.0 / gapSpeed : 0.0;
  return SplitSummary(
    splitIndex: index,
    originalLapIndex: index,
    name: 'Lap $index',
    isGarminLap: true,
    startDistanceM: (index - 1) * distanceM,
    endDistanceM: index * distanceM,
    filteredStartDistanceM: (index - 1) * distanceM,
    filteredEndDistanceM: index * distanceM,
    distanceM: distanceM,
    lapPhase: phase,
    durationSec: durationSec,
    avgSpeedMs: avgSpeedMs,
    avgPaceSecPerKm: pace,
    avgGapSpeedMs: gapSpeed,
    avgGapPaceSecPerKm: gapPace,
    avgGradePercent: 0.0,
    avgHeartRateBpm: avgHrBpm,
    activeSampleCount: activeSampleCount,
    activeRunningSec: activeSampleCount.toDouble(),
    autoDetectedRunType: autoRunType,
    effectiveRunType: effectiveRunType,
  );
}

RawFitActivity _buildSyntheticMixedInterval({bool includeStandingRest = true}) {
  final start = DateTime.utc(2026, 12, 17, 7, 0, 0);
  final records = <RawRecord>[];
  final laps = <RawLap>[];
  double d = 0.0;
  int sec = 0;

  void addSeg(
    int durSec,
    double v,
    double hr, {
    int intensity = 0,
    double cadence = 176.0,
  }) {
    final startSec = sec;
    final startD = d;
    final isRun = v >= 1.80;
    for (int i = 0; i < durSec; i++) {
      d += v;
      records.add(RawRecord(
        timestamp: start.add(Duration(seconds: sec++)),
        distanceM: d,
        speedMs: v,
        altitudeM: 30.0,
        heartRateBpm: hr,
        cadenceSpm: isRun ? cadence : null,
        stanceTimeMs: isRun ? 235.0 : null,
        verticalOscillationMm: isRun ? 84.0 : null,
        stepLengthMm: isRun ? (v * 60.0 / cadence) * 1000.0 : null,
        powerWatts: isRun ? 70.0 * 1.04 * v : null,
        stanceTimeBalancePercent: isRun ? 50.0 : null,
      ));
    }
    laps.add(RawLap(
      lapIndex: laps.length + 1,
      startTime: start.add(Duration(seconds: startSec)),
      endTime: start.add(Duration(seconds: sec - 1)),
      totalElapsedTimeSec: durSec.toDouble(),
      totalTimerTimeSec: durSec.toDouble(),
      totalDistanceM: d - startD,
      intensity: intensity,
    ));
  }

  addSeg(360, 2.85, 132.0, intensity: 2, cadence: 170.0); // L1 WU (CL)
  addSeg(420, 4.00, 170.0, intensity: 0, cadence: 184.0); // L2 Active (CV)
  if (includeStandingRest) {
    addSeg(60, 0.35, 165.0, intensity: 3); // L3 Standing Rest w/ EPOC HR
  } else {
    addSeg(180, 2.60, 145.0, intensity: 3, cadence: 168.0); // L3 Jog Rest (CR)
  }
  addSeg(420, 4.00, 172.0, intensity: 0, cadence: 184.0); // L4 Active (CV)
  addSeg(300, 2.65, 136.0, intensity: 4, cadence: 168.0); // L5 CD (CR)

  return RawFitActivity(
    fileName: includeStandingRest ? 'synth_stand.fit' : 'synth_jog.fit',
    fileSizeBytes: 2048,
    parsedAt: start,
    records: records,
    laps: laps,
  );
}

void main() {
  group('Sprint 13 (TASK-68..TASK-72): Per-Lap Run Type & Hybrid Calibration', () {
    late RawFitActivity longRunRaw;
    late RawFitActivity threshRaw;
    late RawFitActivity tcxRaw;
    late PreparedRawActivity longRunPrep;
    late PreparedRawActivity threshPrep;
    late PreparedRawActivity tcxPrep;

    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    const detector = RunTypeDetector();
    final refProfile = RunnerProfile.defaultReferenceProfile();

    setUpAll(() {
      longRunRaw = ingestor.ingestBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        fileName: '24915433799.zip',
      );
      threshRaw = ingestor.ingestBytes(
        File('test/fixtures/25271317917.zip').readAsBytesSync(),
        fileName: '25271317917.zip',
      );
      tcxRaw = ingestor.ingestBytes(
        File('test/fixtures/25136401457.zip').readAsBytesSync(),
        fileName: '25136401457.zip',
      );
      longRunPrep = analyzer.prepare(longRunRaw);
      threshPrep = analyzer.prepare(threshRaw);
      tcxPrep = analyzer.prepare(tcxRaw);
    });

    test('1. 100% Bit-for-Bit Default Tri-Fixture Invariance & Manual Toggle Roundtrip', () async {
      final longAct = analyzer.analyzePrepared(longRunPrep, refProfile);
      expect(longAct.runTypeMode, equals(RunTypeMode.singleSession));
      expect(longAct.recommendedRunTypeMode, equals(RunTypeMode.singleSession));
      expect(longAct.sessionRunType, equals(SessionRunType.longRun));
      expect(longAct.healthScores.overallScore, equals(84));
      expect(longAct.healthScores.springMassElasticity, equals(81));
      expect(longAct.healthScores.gaitPropulsionEconomy, equals(85));
      expect(longAct.healthScores.bilateralSymmetry, equals(84));
      expect(longAct.healthScores.cardiovascularNeuromuscularDurability, equals(86));

      final threshAct = analyzer.analyzePrepared(threshPrep, refProfile);
      expect(threshAct.runTypeMode, equals(RunTypeMode.singleSession));
      expect(threshAct.recommendedRunTypeMode, equals(RunTypeMode.singleSession));
      expect(threshAct.sessionRunType, equals(SessionRunType.tempoThreshold));
      expect(threshAct.healthScores.overallScore, equals(71));
      expect(threshAct.healthScores.springMassElasticity, equals(67));
      expect(threshAct.healthScores.gaitPropulsionEconomy, equals(73));
      expect(threshAct.healthScores.bilateralSymmetry, equals(62));
      expect(threshAct.healthScores.cardiovascularNeuromuscularDurability, equals(81));

      final tcxAct = analyzer.analyzePrepared(tcxPrep, refProfile);
      expect(tcxAct.runTypeMode, equals(RunTypeMode.singleSession));
      expect(tcxAct.recommendedRunTypeMode, equals(RunTypeMode.singleSession));
      expect(tcxAct.sessionRunType, equals(SessionRunType.marathonSteady));
      expect(tcxAct.healthScores.overallScore, equals(83));
      expect(tcxAct.healthScores.springMassElasticity, isNull);
      expect(tcxAct.healthScores.gaitPropulsionEconomy, equals(81));
      expect(tcxAct.healthScores.bilateralSymmetry, isNull);
      expect(tcxAct.healthScores.cardiovascularNeuromuscularDurability, equals(85));

      // Non-destructive roundtrip: toggle Long Run to Per-Lap then back to Auto
      final ctrl = AppController(storage: InMemoryStorageAdapter());
      await ctrl.initialize();
      ctrl.ingestAndAnalyzeBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        '24915433799.zip',
        sampleFixture: SampleFixtureId.longRun24915433799,
      );
      ctrl.setPerLapRunTypeMode();
      expect(ctrl.isPerLapRunTypeMode, isTrue);
      ctrl.resetRunTypeToAuto();
      expect(ctrl.isPerLapRunTypeMode, isFalse);
      expect(ctrl.analyzedActivity!.healthScores.overallScore, equals(84));
    });

    test('2. 25271317917.zip All Laps (10/10) Auto-Activates Per-Lap, Classifies & Isolates Work-Bout BFDI', () async {
      final ctrl = AppController(storage: InMemoryStorageAdapter());
      await ctrl.initialize();
      ctrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25271317917.zip').readAsBytesSync(),
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      expect(ctrl.analyzedActivity!.runTypeMode, equals(RunTypeMode.singleSession));

      ctrl.selectAllLaps();
      final allAct = ctrl.analyzedActivity!;
      expect(allAct.includedLaps.length, equals(10));
      expect(allAct.runTypeMode, equals(RunTypeMode.perLap));
      expect(allAct.recommendedRunTypeMode, equals(RunTypeMode.perLap));
      expect(allAct.isRunTypeModeManualOverride, isFalse);
      expect(allAct.isWorkBoutBfdi, isTrue);
      expect(allAct.distinctActiveLapRunTypes.length, greaterThanOrEqualTo(3));
      expect(allAct.healthScores.overallScore, equals(73));

      final byLap = <int, SplitSummary>{
        for (final s in allAct.includedLapSummaries)
          (s.originalLapIndex ?? s.splitIndex): s,
      };
      expect(byLap[2]!.effectiveRunType, equals(SessionRunType.tempoThreshold));
      expect(byLap[6]!.effectiveRunType, equals(SessionRunType.tempoThreshold));
      expect(byLap[8]!.effectiveRunType, equals(SessionRunType.tempoThreshold));
      expect(byLap[5]!.effectiveRunType, equals(SessionRunType.recovery));
      expect(byLap[7]!.effectiveRunType, equals(SessionRunType.recovery));
      for (int i = 1; i <= 10; i++) {
        expect(byLap[i]!.activeSampleCount, greaterThan(0));
      }

      // Contrast against forced single-session mode on identical 10 laps
      final forcedSingle = analyzer.analyzePrepared(
        ctrl.preparedActivity!,
        ctrl.activeProfile,
        editableLaps: allAct.editableLaps,
        filterState: allAct.filterState,
        manualRunTypeMode: RunTypeMode.singleSession,
      );
      expect(forcedSingle.healthScores.overallScore, equals(70));
      expect(
        allAct.healthScores.overallScore! > forcedSingle.healthScores.overallScore!,
        isTrue,
      );

      // Lap Inspector receives per-lap target & metadata
      final insp = const LapInspectorService().buildLapInspectorData(
        prepared: ctrl.preparedActivity!,
        activity: allAct,
        lapIndex: 5,
      )!;
      expect(insp.runTypeMode, equals(RunTypeMode.perLap));
      expect(insp.paceTargetBracket.runType, equals(SessionRunType.recovery));
      expect(insp.isRunTypeManualOverride, isFalse);

      // Performance check: warm single-pass detectPerLapRunTypes (<15 ms) & fast toggle
      detector.detectPerLapRunTypes(
        editableLaps: allAct.editableLaps,
        fullCleaned: ctrl.preparedActivity!.fullCleanedRecords,
        profile: ctrl.activeProfile,
      );
      final swDetect = Stopwatch()..start();
      detector.detectPerLapRunTypes(
        editableLaps: allAct.editableLaps,
        fullCleaned: ctrl.preparedActivity!.fullCleanedRecords,
        profile: ctrl.activeProfile,
      );
      swDetect.stop();
      expect(swDetect.elapsedMilliseconds, lessThan(15));

      ctrl.setManualRunType(SessionRunType.intervalSpeed);
      final swToggle = Stopwatch()..start();
      ctrl.setPerLapRunTypeMode();
      swToggle.stop();
      expect(swToggle.elapsedMilliseconds, lessThan(200));
    });

    test('3. detectLapRunType Decision Tree: Standing Guard, HR Gate, Minetti GAP & No longRun', () {
      const p = RunnerProfile(
        id: 'p1',
        name: 'Athlete',
        weightKg: 70.0,
        heightCm: 178.0,
        restingHr: 50,
        maxHr: 190,
        lthr: 170,
        thresholdPaceSecPerKm: 250.0, // v_LT = 4.00 m/s
      );

      // longRun is NEVER returned even on 25 km aerobic effort
      final longEasy = _splitStub(
        phase: LapPhase.active,
        distanceM: 25000.0,
        durationSec: 7500.0,
        avgSpeedMs: 3.33,
        avgHrBpm: 145.0,
      );
      final rtLong = detector.detectLapRunType(lap: longEasy, profile: p);
      expect(rtLong, isNot(equals(SessionRunType.longRun)));
      expect(rtLong, equals(SessionRunType.easyAerobic));

      // Standing / Walk-Rest Guard blocks EPOC HR = 175 bpm
      final standingEpoc = _splitStub(
        phase: LapPhase.rest,
        distanceM: 20.0,
        durationSec: 60.0,
        avgSpeedMs: 0.35,
        avgHrBpm: 175.0,
        activeSampleCount: 0,
      );
      expect(
        detector.detectLapRunType(lap: standingEpoc, profile: p),
        equals(SessionRunType.recovery),
      );

      // Deceleration / cooldown EPOC HR=168 does NOT promote recovery jog to CV/RM
      final prevFast = _splitStub(
        index: 1,
        phase: LapPhase.active,
        avgSpeedMs: 4.10, // IF = 1.025
        avgHrBpm: 174.0,
      );
      final slowCooldown = _splitStub(
        index: 2,
        phase: LapPhase.other,
        durationSec: 240.0,
        avgSpeedMs: 3.00, // IF = 0.75 < 0.78
        avgHrBpm: 168.0, // high EPOC carryover (0.988 LTHR)
      );
      expect(
        detector.detectLapRunType(
          lap: slowCooldown,
          previousLap: prevFast,
          profile: p,
        ),
        equals(SessionRunType.recovery),
      );

      // Uphill Minetti GAP beats slow ground speed: 3.10 m/s ground but 3.92 m/s GAP (IF=0.98) -> tempoThreshold
      final uphillTempo = _splitStub(
        phase: LapPhase.active,
        avgSpeedMs: 3.10,
        avgGapSpeedMs: 3.92,
        avgHrBpm: 164.0,
      );
      expect(
        detector.detectLapRunType(lap: uphillTempo, profile: p),
        equals(SessionRunType.tempoThreshold),
      );

      // Short adjacent-rest interval (IF = 1.02, 800m, 196s) -> intervalSpeed
      final interval800 = _splitStub(
        index: 2,
        phase: LapPhase.other,
        distanceM: 800.0,
        durationSec: 196.0,
        avgSpeedMs: 4.08, // IF = 1.02
        avgHrBpm: 162.0,
      );
      expect(
        detector.detectLapRunType(
          lap: interval800,
          nextLap: _splitStub(index: 3, phase: LapPhase.rest, avgSpeedMs: 2.5),
          profile: p,
        ),
        equals(SessionRunType.intervalSpeed),
      );
    });

    test('4. detectRecommendedRunTypeMode: Long Run Guard, Condition A, Condition B & Counter-Tests', () {
      const p = RunnerProfile(
        id: 'p1',
        name: 'Athlete',
        weightKg: 70.0,
        heightCm: 178.0,
        restingHr: 50,
        maxHr: 190,
        lthr: 170,
        thresholdPaceSecPerKm: 250.0,
      );

      // Single lap guard
      expect(
        detector.detectRecommendedRunTypeMode(
          autoDetectedSessionRunType: SessionRunType.tempoThreshold,
          includedLaps: [_splitStub()],
          profile: p,
        ),
        equals(RunTypeMode.singleSession),
      );

      // Long run protection guard even with Condition A + B!
      expect(
        detector.detectRecommendedRunTypeMode(
          autoDetectedSessionRunType: SessionRunType.longRun,
          includedLaps: [
            _splitStub(index: 1, phase: LapPhase.warmup, avgSpeedMs: 2.8, autoRunType: SessionRunType.recovery),
            _splitStub(index: 2, phase: LapPhase.active, avgSpeedMs: 3.9, autoRunType: SessionRunType.tempoThreshold),
          ],
          profile: p,
        ),
        equals(RunTypeMode.singleSession),
      );

      // Tiny 8% kick (< 15% qualifying threshold) -> stays singleSession
      expect(
        detector.detectRecommendedRunTypeMode(
          autoDetectedSessionRunType: SessionRunType.easyAerobic,
          includedLaps: [
            _splitStub(index: 1, phase: LapPhase.other, distanceM: 9200, avgSpeedMs: 3.3, autoRunType: SessionRunType.easyAerobic),
            _splitStub(index: 2, phase: LapPhase.other, distanceM: 800, avgSpeedMs: 4.3, autoRunType: SessionRunType.intervalSpeed),
          ],
          profile: p,
        ),
        equals(RunTypeMode.singleSession),
      );

      // Condition B progression/fartlek without phase tags -> triggers perLap
      expect(
        detector.detectRecommendedRunTypeMode(
          autoDetectedSessionRunType: SessionRunType.marathonSteady,
          includedLaps: [
            _splitStub(index: 1, phase: LapPhase.other, distanceM: 5000, avgSpeedMs: 3.35, autoRunType: SessionRunType.easyAerobic),
            _splitStub(index: 2, phase: LapPhase.other, distanceM: 5000, avgSpeedMs: 3.95, autoRunType: SessionRunType.tempoThreshold),
          ],
          profile: p,
        ),
        equals(RunTypeMode.perLap),
      );
    });

    test('5. LapEditorService Manual Override, Split Reset & Merge Equality Preservation', () {
      const editor = LapEditorService();
      final initial = [
        const EditableLap(lapIndex: 1, startDistanceM: 0, endDistanceM: 1000, phase: LapPhase.warmup),
        const EditableLap(lapIndex: 2, startDistanceM: 1000, endDistanceM: 2000, phase: LapPhase.active),
        const EditableLap(lapIndex: 3, startDistanceM: 2000, endDistanceM: 3000, phase: LapPhase.active),
      ];

      final withOverrides = editor.setLapRunType(
        editor.setLapRunType(initial, 1, SessionRunType.recovery),
        2,
        SessionRunType.intervalSpeed,
      );
      expect(withOverrides[0].manualRunType, equals(SessionRunType.recovery));
      expect(withOverrides[1].manualRunType, equals(SessionRunType.intervalSpeed));

      // Split Lap 2 at 1500m -> new L2 & L3 clear manualRunType, L1 & old L3 preserved
      final split = editor.addMarkerAt(withOverrides, 1500.0);
      expect(split.length, equals(4));
      expect(split[0].manualRunType, equals(SessionRunType.recovery));
      expect(split[1].manualRunType, isNull);
      expect(split[2].manualRunType, isNull);

      // Merge matching manualRunTypes -> preserves override; mismatching -> resets to null
      final mergedMismatch = editor.removeMarkerAt(withOverrides, 0);
      expect(mergedMismatch[0].manualRunType, isNull);

      final matching = editor.setLapRunType(withOverrides, 1, SessionRunType.intervalSpeed);
      final mergedMatch = editor.removeMarkerAt(matching, 0);
      expect(mergedMatch[0].manualRunType, equals(SessionRunType.intervalSpeed));

      final cleared = editor.clearAllManualRunTypes(matching);
      expect(cleared.every((l) => l.manualRunType == null), isTrue);
    });

    test('6. Hybrid Tier 1 Single-Session Parity, Standing-Rest Zero Weight, VO2max Lag & Sample ORI Binding', () {
      const p = RunnerProfile(
        id: 'syn',
        name: 'Synthetic',
        weightKg: 70.0,
        heightCm: 178.0,
        restingHr: 50,
        maxHr: 190,
        lthr: 170,
        thresholdPaceSecPerKm: 250.0,
      );

      // (A) Exact 0-1 pt Single-Session Parity on homogeneous multi-lap steady run
      final tSteady = DateTime.utc(2026, 12, 17, 6, 30, 0);
      final steadyRecs = <RawRecord>[];
      final steadyLaps = <RawLap>[];
      double sd = 0.0;
      for (int lap = 0; lap < 4; lap++) {
        final s0 = lap * 240;
        final d0 = sd;
        for (int i = 0; i < 240; i++) {
          const v = 3.55;
          sd += v;
          steadyRecs.add(RawRecord(
            timestamp: tSteady.add(Duration(seconds: s0 + i)),
            distanceM: sd,
            speedMs: v,
            altitudeM: 30.0,
            heartRateBpm: 152.0,
            cadenceSpm: 178.0,
            stanceTimeMs: 240.0,
            verticalOscillationMm: 82.0,
            stepLengthMm: (v * 60.0 / 178.0) * 1000.0,
            powerWatts: 70.0 * 1.04 * v,
            stanceTimeBalancePercent: 50.0,
          ));
        }
        steadyLaps.add(RawLap(
          lapIndex: lap + 1,
          startTime: tSteady.add(Duration(seconds: s0)),
          endTime: tSteady.add(Duration(seconds: s0 + 239)),
          totalElapsedTimeSec: 240.0,
          totalTimerTimeSec: 240.0,
          totalDistanceM: sd - d0,
          intensity: 0,
        ));
      }
      final steadyPrep = analyzer.prepare(RawFitActivity(
        fileName: 'steady_parity.fit',
        fileSizeBytes: 1024,
        parsedAt: tSteady,
        records: steadyRecs,
        laps: steadyLaps,
      ));
      final steadyPerLap = analyzer.analyzePrepared(
        steadyPrep,
        p,
        manualRunTypeMode: RunTypeMode.perLap,
      );
      final steadySingle = analyzer.analyzePrepared(
        steadyPrep,
        p,
        manualRunType: SessionRunType.marathonSteady,
        manualRunTypeMode: RunTypeMode.singleSession,
      );
      expect(
        (steadyPerLap.healthScores.overallScore! -
                steadySingle.healthScores.overallScore!)
            .abs(),
        lessThanOrEqualTo(1),
      );
      expect(
        steadyPerLap.healthScores.springMassElasticity,
        equals(steadySingle.healthScores.springMassElasticity),
      );

      // (B) Standing-Rest Zero-Weight Guard + Work-Bout BFDI Isolation
      final standRaw = _buildSyntheticMixedInterval(includeStandingRest: true);
      final standPrep = analyzer.prepare(standRaw);
      final unfiltered = LapFilterState(selectedPhases: PhaseFilterGroup.values.toSet());
      final standAct = analyzer.analyzePrepared(standPrep, p, filterState: unfiltered);
      expect(standAct.runTypeMode, equals(RunTypeMode.perLap));
      expect(standAct.isWorkBoutBfdi, isTrue);

      final withoutStandingFilter = LapFilterState(
        selectedPhases: PhaseFilterGroup.values.toSet(),
        lapInclusionOverrides: const {3: false},
      );
      final noStandAct = analyzer.analyzePrepared(
        standPrep,
        p,
        filterState: withoutStandingFilter,
      );
      expect(
        standAct.healthScores.springMassElasticity,
        equals(noStandAct.healthScores.springMassElasticity),
      );
      expect(
        standAct.healthScores.gaitPropulsionEconomy,
        equals(noStandAct.healthScores.gaitPropulsionEconomy),
      );

      // (C) Sample-level ORI & referenceCadenceSpm adapts on slow L1/L5 vs forced singleSession CV
      final standForcedCv = analyzer.analyzePrepared(
        standPrep,
        p,
        filterState: unfiltered,
        manualRunType: SessionRunType.tempoThreshold,
        manualRunTypeMode: RunTypeMode.singleSession,
      );
      final l1PerLap = standAct.samples.where((s) => s.lapIndex == 1 && s.isRunningActive).toList();
      final l1SingleCv = standForcedCv.samples.where((s) => s.lapIndex == 1 && s.isRunningActive).toList();
      expect(l1PerLap.first.referenceCadenceSpm, isNot(equals(l1SingleCv.first.referenceCadenceSpm)));

      // (D) Short 400m VO2max repeat (85s, IF=1.08, lagged rHr=0.86) -> intervalSpeed
      final vo2Lap = _splitStub(
        index: 2,
        phase: LapPhase.active,
        distanceM: 367.0,
        durationSec: 85.0,
        avgSpeedMs: 4.32, // IF = 1.08
        avgHrBpm: 146.0, // lagged 0.86 LTHR
      );
      expect(
        detector.detectLapRunType(lap: vo2Lap, profile: p),
        equals(SessionRunType.intervalSpeed),
      );

      // Auto-1km overlap mapping covers non-empty splits
      final mapped = const SplitCalculator().mapAutoKmSplitsToPerLapRunTypes(
        autoKmSplits: standAct.autoKmSplits,
        includedLapSummaries: standAct.includedLapSummaries,
        profile: p,
      );
      expect(mapped.isNotEmpty, isTrue);
      expect(mapped.every((s) => s.effectiveRunType != null), isTrue);

      // Tooltips, Guides & EN/IT Localization check
      const ttBuilder = SplitTooltipBuilder();
      final ttPerLap = ttBuilder.buildAllTooltips(
        activity: standAct,
        profile: p,
        runType: standAct.sessionRunType,
        locale: AppLocale.en,
        showGarminLaps: true,
        runTypeMode: standAct.runTypeMode,
        distinctActiveRunTypes: standAct.distinctActiveLapRunTypes,
      );
      expect(ttPerLap.length, equals(19));
      expect(
        ttPerLap.firstWhere((t) => t.shortHeaderLabel == 'GAP').optimalRange,
        contains('Evaluated per lap'),
      );
      expect(
        ttPerLap.firstWhere((t) => t.shortHeaderLabel == 'L / R BAL').optimalRange,
        equals('49.2% – 50.8% L (Δtc <= 4.5 ms)'),
      );
      final typeColEn = ttBuilder.buildRunTypeColumnTooltip(
        locale: AppLocale.en,
        distinctActiveRunTypes: standAct.distinctActiveLapRunTypes,
      );
      final typeColIt = ttBuilder.buildRunTypeColumnTooltip(
        locale: AppLocale.it,
        distinctActiveRunTypes: standAct.distinctActiveLapRunTypes,
      );
      expect(typeColEn.shortHeaderLabel, equals('TYPE'));
      expect(typeColIt.shortHeaderLabel, equals('TIPO'));

      final cadTip = const KpiTooltipBuilder().buildKpiSpec(
        kpiId: '2.1_cadence',
        profile: p,
        runType: standAct.sessionRunType,
        locale: AppLocale.it,
        speedMs: standAct.avgSpeedMs,
        runTypeMode: standAct.runTypeMode,
        distinctActiveRunTypes: standAct.distinctActiveLapRunTypes,
      );
      expect(cadTip.dynamicTarget, contains('Target Per-Lap'));
      final balTip = const KpiTooltipBuilder().buildKpiSpec(
        kpiId: '4.1_gct_balance',
        profile: p,
        runType: standAct.sessionRunType,
        locale: AppLocale.it,
        runTypeMode: standAct.runTypeMode,
        distinctActiveRunTypes: standAct.distinctActiveLapRunTypes,
      );
      expect(balTip.dynamicTarget, contains('50'));

      final guide = const ChartReadingGuideBuilder().buildGuide(
        chartId: 'tier1_health',
        profile: p,
        runType: standAct.sessionRunType,
        locale: AppLocale.en,
        isHillyCourse: false,
        runTypeMode: standAct.runTypeMode,
        distinctActiveRunTypes: standAct.distinctActiveLapRunTypes,
      );
      expect(guide.targetAndInterpretation, contains('Per-Lap'));

      for (final loc in [AppLocale.en, AppLocale.it]) {
        final str = AppStrings.of(loc);
        expect(str.runTypePerLap.isNotEmpty, isTrue);
        expect(str.tier4ColRunType.isNotEmpty, isTrue);
        expect(str.lapEditorResetRunTypesBtn.isNotEmpty, isTrue);
        expect(str.lapInspectorPerLapBadge.isNotEmpty, isTrue);
        expect(str.perLapSummaryMixPill(standAct.includedLapRunTypeCounts).isNotEmpty, isTrue);
      }
    });

    test('7. LapEditorDraftController Auto-Switch Positive & Counter-Tests (Revert to Auto & Split Clear)', () async {
      // Starting from 25271317917.zip Default Active-Only (singleSession)
      Future<AppController> createFreshDefaultCtrl() async {
        final c = AppController(storage: InMemoryStorageAdapter());
        await c.initialize();
        c.ingestAndAnalyzeBytes(
          File('test/fixtures/25271317917.zip').readAsBytesSync(),
          '25271317917.zip',
          sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
        );
        expect(c.isPerLapRunTypeMode, isFalse);
        return c;
      }

      // (1) Positive: Override L2 -> isDirty, didEditAnyLapRunType, showPerLapLabelsOnRibbon -> commit activates Per-Lap
      final ctrl1 = await createFreshDefaultCtrl();
      final draft1 = LapEditorDraftController.fromAppController(ctrl1);
      addTearDown(draft1.dispose);
      draft1.updateLapRunType(2, SessionRunType.recovery);
      expect(draft1.isDirty, isTrue);
      expect(draft1.didEditAnyLapRunType, isTrue);
      expect(draft1.showPerLapLabelsOnRibbon, isTrue);
      expect(draft1.commitToApp(ctrl1), isTrue);
      expect(ctrl1.isPerLapRunTypeMode, isTrue);
      expect(
        ctrl1.analyzedActivity!.editableLaps[1].manualRunType,
        equals(SessionRunType.recovery),
      );

      // (2) Counter-test (Revert to Auto): Override L2 then immediately revert back to Auto -> stays singleSession
      final ctrl2 = await createFreshDefaultCtrl();
      final draft2 = LapEditorDraftController.fromAppController(ctrl2);
      addTearDown(draft2.dispose);
      draft2.updateLapRunType(2, SessionRunType.recovery);
      expect(draft2.didEditAnyLapRunType, isTrue);
      draft2.updateLapRunType(2, draft2.autoDetectedRunTypeFor(2));
      expect(draft2.isDirty, isFalse);
      expect(draft2.hasAnyManualRunTypeOverride, isFalse);
      expect(draft2.didEditAnyLapRunType, isFalse);
      expect(draft2.showPerLapLabelsOnRibbon, isFalse);
      expect(draft2.commitToApp(ctrl2), isTrue);
      expect(ctrl2.isPerLapRunTypeMode, isFalse);

      // (3) Counter-test (Split Clears Override): Override L2 then split L2 -> clears override & stays singleSession
      final ctrl3 = await createFreshDefaultCtrl();
      final draft3 = LapEditorDraftController.fromAppController(ctrl3);
      addTearDown(draft3.dispose);
      draft3.updateLapRunType(2, SessionRunType.recovery);
      expect(draft3.hasAnyManualRunTypeOverride, isTrue);
      final lap2 = draft3.draftLaps.firstWhere((l) => l.lapIndex == 2);
      draft3.splitLapAt((lap2.startDistanceM + lap2.endDistanceM) / 2.0);
      expect(draft3.hasAnyManualRunTypeOverride, isFalse);
      expect(draft3.didEditAnyLapRunType, isFalse);
      expect(draft3.showPerLapLabelsOnRibbon, isFalse);
      expect(draft3.commitToApp(ctrl3), isTrue);
      expect(ctrl3.isPerLapRunTypeMode, isFalse);
    });
  });
}
