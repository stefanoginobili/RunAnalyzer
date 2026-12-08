import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/heuristic_phase_detection.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/activity_phase_filter_service.dart';
import 'package:run_analyzer/domain/services/durability_engine.dart';
import 'package:run_analyzer/domain/services/lap_editor_service.dart';
import 'package:run_analyzer/domain/services/signal_cleaner.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';

RawFitActivity _buildContinuousSynthetic({
  required int durationSec,
  required double Function(int sec) speedAt,
  double Function(int sec)? altitudeAt,
  double Function(int sec)? hrAt,
  double Function(int sec)? gradeAt,
  List<RawLap> laps = const [],
  RawWorkout? workout,
}) {
  final start = DateTime.utc(2026, 12, 7, 7, 0, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int t = 0; t < durationSec; t++) {
    final v = speedAt(t);
    if (t > 0) dist += v;
    final cad = v > 0.5 ? 178.0 : 0.0;
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: t)),
      distanceM: dist,
      speedMs: v,
      altitudeM: altitudeAt?.call(t) ?? 100.0,
      gradePercent: gradeAt?.call(t) ?? 0.0,
      heartRateBpm: hrAt?.call(t) ?? 155.0,
      cadenceSpm: cad,
      powerWatts: v > 0.5 ? v * 95.0 : 0.0,
      stanceTimeMs: v > 0.5 ? 240.0 : null,
      verticalOscillationMm: v > 0.5 ? 78.0 : null,
      stepLengthMm: cad > 0.0 ? (60.0 * v / cad) * 1000.0 : null,
      stanceTimeBalancePercent: v > 0.5 ? 50.0 : null,
    ));
  }
  return RawFitActivity(
    fileName: 'sprint7_synth.fit',
    fileSizeBytes: 1024,
    parsedAt: start,
    records: records,
    laps: laps,
    workout: workout,
  );
}

void main() {
  group('Sprint 7 (TASK-32 & TASK-33): Phase Filter Service, Discontinuity Math & Guardrails', () {
    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    const filterService = ActivityPhaseFilterService();
    const lapEditor = LapEditorService();
    const durability = DurabilityEngine();
    final defaultProfile = RunnerProfile.defaultReferenceProfile();

    late Uint8List thresholdZipBytes;
    late Uint8List longRunZipBytes;

    setUpAll(() {
      thresholdZipBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      longRunZipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    });

    group('1. PhaseFilterGroup Mapping, Present-Only Summaries & Default Rules D1/D2/D3', () {
      test('PhaseFilterGroup collapses rest & recovery cleanly and emits canonical Present-Only summaries', () {
        expect(PhaseFilterGroup.fromLapPhase(LapPhase.warmup), equals(PhaseFilterGroup.warmup));
        expect(PhaseFilterGroup.fromLapPhase(LapPhase.active), equals(PhaseFilterGroup.active));
        expect(PhaseFilterGroup.fromLapPhase(LapPhase.rest), equals(PhaseFilterGroup.rest));
        expect(PhaseFilterGroup.fromLapPhase(LapPhase.recovery), equals(PhaseFilterGroup.rest));
        expect(PhaseFilterGroup.fromLapPhase(LapPhase.cooldown), equals(PhaseFilterGroup.cooldown));
        expect(PhaseFilterGroup.fromLapPhase(LapPhase.unknown), equals(PhaseFilterGroup.unstructured));

        // 25271317917.zip has Warm-Up, Active, Rest, Cool-Down (NO Unstructured)
        final raw = ingestor.ingestBytes(thresholdZipBytes, fileName: '25271317917.zip');
        final analyzed = analyzer.analyze(raw, defaultProfile);
        expect(
          analyzed.phaseSummaries.map((s) => s.group).toList(),
          equals([
            PhaseFilterGroup.warmup,
            PhaseFilterGroup.active,
            PhaseFilterGroup.rest,
            PhaseFilterGroup.cooldown,
          ]),
        );

        // Rule D1 defaults to {active} -> 4/10 laps (~6.38 km) with 3 discontinuity gaps
        expect(analyzed.filterState.selectedPhases, equals({PhaseFilterGroup.active}));
        expect(analyzed.includedLapSummaries.length, equals(4));
        expect(analyzed.totalDistanceM, closeTo(6382.0, 40.0));
        expect(analyzed.discontinuities.length, equals(3));

        // 24915433799.zip has only Unstructured -> Rule D3 leaves all 29/29 (~28.90 km) included
        final longRaw = ingestor.ingestBytes(longRunZipBytes, fileName: '24915433799.zip');
        final longAnalyzed = analyzer.analyze(longRaw, defaultProfile);
        expect(
          longAnalyzed.phaseSummaries.map((s) => s.group).toList(),
          equals([PhaseFilterGroup.unstructured]),
        );
        expect(longAnalyzed.includedLapSummaries.length, equals(29));
        expect(longAnalyzed.rawTotalDistanceM, closeTo(28900.0, 30.0));
        expect(longAnalyzed.healthScores.overallScore, inInclusiveRange(83, 86));
      });

      test('Rule D2 defaults Semi-Structured runs (Unstructured core + Warm-Up/Cool-Down) to {unstructured}', () {
        final start = DateTime.utc(2026, 12, 7, 7, 0, 0);
        final raw = _buildContinuousSynthetic(
          durationSec: 1200,
          speedAt: (_) => 3.5,
          laps: [
            RawLap(lapIndex: 1, startTime: start, endTime: start.add(const Duration(seconds: 180)), totalElapsedTimeSec: 180, totalDistanceM: 630, intensity: 2),
            RawLap(lapIndex: 2, startTime: start.add(const Duration(seconds: 180)), endTime: start.add(const Duration(seconds: 1020)), totalElapsedTimeSec: 840, totalDistanceM: 2940, intensity: 5),
            RawLap(lapIndex: 3, startTime: start.add(const Duration(seconds: 1020)), endTime: start.add(const Duration(seconds: 1200)), totalElapsedTimeSec: 180, totalDistanceM: 630, intensity: 3),
          ],
        );

        final analyzed = analyzer.analyze(raw, defaultProfile);
        expect(
          analyzed.filterState.selectedPhases,
          equals({PhaseFilterGroup.unstructured}),
        );
        expect(
          analyzed.includedLapSummaries.map((l) => l.originalLapIndex).toList(),
          equals([2]),
        );
        expect(analyzed.hasExcludedLeadingWarmup, isTrue);
        expect(analyzed.effectiveWarmupGateSec, equals(0.0));
      });
    });

    group('2. Tri-State Phase Chips, Per-Lap Overrides & Structural Key Shifting', () {
      test('Per-lap override excluding Lap 2 produces 3/10 (4.78 km), partial Active (3/4), and tri-state recovery', () async {
        final controller = AppController(storage: InMemoryStorageAdapter());
        await controller.profileRepo.initialize();
        controller.ingestAndAnalyzeBytes(
          thresholdZipBytes,
          '25271317917.zip',
          sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
        );

        // Exclude Lap 2 individually
        final ok = controller.toggleLapInclusion(2, forceInclude: false);
        expect(ok, isTrue);

        final a = controller.analyzedActivity!;
        expect(
          a.includedLapSummaries.map((l) => l.originalLapIndex).toList(),
          equals([4, 6, 8]),
        );
        expect(a.totalDistanceM, closeTo(4785.0, 40.0));
        expect(a.discontinuities.length, equals(2));

        final activeSummary = a.phaseSummaries.firstWhere((s) => s.group == PhaseFilterGroup.active);
        expect(activeSummary.isPartiallyIncluded, isTrue);
        expect(activeSummary.includedLaps, equals(3));
        expect(activeSummary.totalLaps, equals(4));

        // Counter-test: Clicking partial Active chip promotes to ALL (4/4) and clears per-lap overrides in group
        controller.togglePhaseFilter(PhaseFilterGroup.active);
        expect(
          controller.analyzedActivity!.includedLapSummaries.map((l) => l.originalLapIndex).toList(),
          equals([2, 4, 6, 8]),
        );
        expect(controller.filterState.lapInclusionOverrides, isEmpty);

        // Toggle Rest ON while Lap 2 is individually excluded -> 6/10
        controller.toggleLapInclusion(2, forceInclude: false);
        controller.togglePhaseFilter(PhaseFilterGroup.rest);
        expect(
          controller.analyzedActivity!.includedLapSummaries.map((l) => l.originalLapIndex).toList(),
          equals([3, 4, 5, 6, 7, 8]),
        );
        expect(controller.analyzedActivity!.discontinuities, isEmpty);
      });

      test('Counter-Test: Split shifts downstream overrides by +1 and Merge applies dominant-lap inheritance', () async {
        final controller = AppController(storage: InMemoryStorageAdapter());
        await controller.profileRepo.initialize();
        controller.ingestAndAnalyzeBytes(
          thresholdZipBytes,
          '25271317917.zip',
          sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
        );

        // Individually exclude Lap 8 (4th repeat), then split Lap 2 (2nd lap) at 2710 m
        controller.toggleLapInclusion(8, forceInclude: false);
        expect(controller.filterState.lapInclusionOverrides[8], isFalse);

        controller.splitLapAt(2710.0);
        // Lap 8 shifted to Lap 9, staying excluded! Split halves 2 & 3 stay included!
        expect(controller.filterState.lapInclusionOverrides.containsKey(8), isFalse);
        expect(controller.filterState.lapInclusionOverrides[9], isFalse);
        expect(
          controller.analyzedActivity!.includedLapSummaries.map((l) => l.originalLapIndex).toList(),
          equals([2, 3, 5, 7]),
        );

        // Merge boundary 2 (between new Lap 3 [800m Active] and Lap 4 [500m Rest]):
        // Dominant side is Lap 3 (800 m Active, included), so merged Lap 3 is Active & included,
        // and excluded Lap 9 shifts down to Lap 8!
        controller.removeLapBoundary(2);
        expect(controller.filterState.lapInclusionOverrides[8], isFalse);
        expect(controller.editableLaps[2].phase, equals(LapPhase.active));
      });
    });

    group('3. Heuristic Warm-Up Lap Creation (120 m Snap Tolerance & Consolidation)', () {
      test('Counter-Test: applyHeuristicPhaseLaps snaps <= 120 m boundaries and splits > 120 m boundaries cleanly', () {
        const suggestionWithin = HeuristicPhaseSuggestion(
          suggestedWarmupEndDistanceM: 1115.0, // 115 m from 1000 m boundary (<= 120 m)
          rawTotalDistanceM: 10000.0,
          rawTotalElapsedSec: 3000.0,
          rawTotalActiveSec: 3000.0,
          warmupActiveSec: 350.0,
          hasSuggestedWarmup: true,
        );
        final laps10 = lapEditor.fromAuto1Km(rawTotalDistanceM: 10000.0);
        final snapped = lapEditor.applyHeuristicPhaseLaps(
          laps: laps10,
          suggestion: suggestionWithin,
          rawTotalDistanceM: 10000.0,
          rawTotalActiveSec: 3000.0,
        );
        // Snapped to 1000 m -> Lap count stays 10, NO extra fragment created!
        expect(snapped.length, equals(10));
        expect(snapped[0].endDistanceM, closeTo(1000.0, 0.1));
        expect(snapped[0].phase, equals(LapPhase.warmup));
        expect(snapped[1].phase, equals(LapPhase.unknown));

        // Counter-test A: 125 m (> 120 m) from 1000 m boundary splits Lap 2 at 1125 m & consolidates [0..1125] into 1 WU lap
        const suggestionOutside1125 = HeuristicPhaseSuggestion(
          suggestedWarmupEndDistanceM: 1125.0,
          rawTotalDistanceM: 10000.0,
          rawTotalElapsedSec: 3000.0,
          rawTotalActiveSec: 3000.0,
          warmupActiveSec: 355.0,
          hasSuggestedWarmup: true,
        );
        final consolidatedOut = lapEditor.applyHeuristicPhaseLaps(
          laps: laps10,
          suggestion: suggestionOutside1125,
          rawTotalDistanceM: 10000.0,
          rawTotalActiveSec: 3000.0,
        );
        expect(consolidatedOut.length, equals(10));
        expect(consolidatedOut[0].endDistanceM, closeTo(1125.0, 0.1));
        expect(consolidatedOut[0].phase, equals(LapPhase.warmup));
        expect(consolidatedOut[1].startDistanceM, closeTo(1125.0, 0.1));
        expect(consolidatedOut[1].endDistanceM, closeTo(2000.0, 0.1));
        expect(consolidatedOut[1].phase, equals(LapPhase.unknown));

        // Counter-test B: 700 m (300 m > 120 m inside Lap 1) splits Lap 1 -> 11 laps
        const suggestionSplitL1 = HeuristicPhaseSuggestion(
          suggestedWarmupEndDistanceM: 700.0,
          rawTotalDistanceM: 10000.0,
          rawTotalElapsedSec: 3000.0,
          rawTotalActiveSec: 3000.0,
          warmupActiveSec: 210.0,
          hasSuggestedWarmup: true,
        );
        final splitL1Out = lapEditor.applyHeuristicPhaseLaps(
          laps: laps10,
          suggestion: suggestionSplitL1,
          rawTotalDistanceM: 10000.0,
          rawTotalActiveSec: 3000.0,
        );
        expect(splitL1Out.length, equals(11));
        expect(splitL1Out[0].endDistanceM, closeTo(700.0, 0.1));
        expect(splitL1Out[0].phase, equals(LapPhase.warmup));
        expect(splitL1Out[1].endDistanceM, closeTo(1000.0, 0.1));
        expect(splitL1Out[1].phase, equals(LapPhase.unknown));
      });

      test('24915433799.zip Create & Exclude Phase Laps consolidates Warm-Up, preserves Unstructured core & zeroes G_eff', () async {
        final controller = AppController(storage: InMemoryStorageAdapter());
        await controller.profileRepo.initialize();
        controller.ingestAndAnalyzeBytes(
          longRunZipBytes,
          '24915433799.zip',
          sampleFixture: SampleFixtureId.longRun24915433799,
        );

        controller.applyHeuristicPhaseLaps();
        final after = controller.analyzedActivity!;
        expect(after.isFiltered, isTrue);
        expect(controller.editableLaps.first.phase, equals(LapPhase.warmup));
        expect(controller.editableLaps.first.endDistanceM, closeTo(1690.0, 120.0));
        // Anti-Fatigue Guard prevented any Cool-Down tagging at end -> remains Unstructured group
        expect(
          PhaseFilterGroup.fromLapPhase(controller.editableLaps.last.phase),
          equals(PhaseFilterGroup.unstructured),
        );
        expect(after.effectiveWarmupGateSec, equals(0.0));
        expect(after.hasExcludedLeadingWarmup, isTrue);
        expect(after.totalDistanceM, closeTo(27210.0, 120.0));

        // 1-click resetToFitLaps reverts completely to 29/29 unfiltered baseline
        controller.resetToFitLaps();
        expect(controller.editableLaps.length, equals(29));
        expect(controller.analyzedActivity!.isFiltered, isFalse);
        expect(controller.analyzedActivity!.effectiveWarmupGateSec, equals(600.0));
      });
    });

    group('4. Discontinuity-Safe Non-Contiguous Biomechanics & Guardrails Counter-Tests', () {
      test('Counter-Test: +50 m altitude jump & speed step across excluded gap produce zero phantom ascent & zero bleed', () {
        final start = DateTime.utc(2026, 12, 7, 7, 0, 0);
        // Lap 1 [0..300s]: 3.0 m/s, altitude 100 m
        // Lap 2 [300..600s]: excluded rest, altitude steps 100 -> 150 m (+50 m phantom rise!)
        // Lap 3 [600..900s]: 5.0 m/s, altitude constant 150 m
        final raw = _buildContinuousSynthetic(
          durationSec: 900,
          speedAt: (t) => t < 300 ? 3.0 : (t < 600 ? 2.0 : 5.0),
          altitudeAt: (t) {
            if (t < 300) return 100.0;
            if (t < 450) return 100.0 + ((t - 300) / 150.0) * 50.0;
            return 150.0;
          },
          laps: [
            RawLap(lapIndex: 1, startTime: start, endTime: start.add(const Duration(seconds: 300)), totalElapsedTimeSec: 300, totalDistanceM: 900, intensity: 0),
            RawLap(lapIndex: 2, startTime: start.add(const Duration(seconds: 300)), endTime: start.add(const Duration(seconds: 600)), totalElapsedTimeSec: 300, totalDistanceM: 600, intensity: 1),
            RawLap(lapIndex: 3, startTime: start.add(const Duration(seconds: 600)), endTime: start.add(const Duration(seconds: 900)), totalElapsedTimeSec: 300, totalDistanceM: 1500, intensity: 0),
          ],
        );

        final analyzed = analyzer.analyze(raw, defaultProfile);
        expect(analyzed.discontinuities.length, equals(1));
        expect(analyzed.elevationGainM, closeTo(0.0, 0.01));

        // Verify boundary records of segment 2 do NOT bleed 3.0 m/s from segment 1 into smoothed speed
        final seg2First = analyzed.samples.firstWhere((s) => s.segmentId == 2);
        expect(seg2First.gapSpeedMs ?? seg2First.speedMs, closeTo(5.0, 0.1));

        // Half-open boundary ownership: sum of lap distances == totalDistanceM with zero double-counting
        final sumLapDist = analyzed.includedLapSummaries
            .fold<double>(0.0, (acc, l) => acc + l.distanceM);
        expect(sumLapDist, closeTo(analyzed.totalDistanceM, 6.0));
      });

      test('Counter-Test: RunTypeDetector Active-only detects 6x800m as intervalSpeed & Rest-only as easyAerobic', () {
        final start = DateTime.utc(2026, 12, 7, 7, 0, 0);
        // Default threshold speed ~3.636 m/s (4:35/km); 4.10 m/s -> IF = 1.127 (>= 1.04) across 6x800m (~195s bouts)
        final laps = <RawLap>[
          RawLap(lapIndex: 1, startTime: start, endTime: start.add(const Duration(seconds: 300)), totalElapsedTimeSec: 300, totalDistanceM: 840, intensity: 2),
        ];
        int cursorSec = 300;
        for (int rep = 0; rep < 6; rep++) {
          laps.add(RawLap(
            lapIndex: laps.length + 1,
            startTime: start.add(Duration(seconds: cursorSec)),
            endTime: start.add(Duration(seconds: cursorSec + 195)),
            totalElapsedTimeSec: 195.0,
            totalDistanceM: 800.0,
            intensity: 0,
          ));
          cursorSec += 195;
          if (rep < 5) {
            laps.add(RawLap(
              lapIndex: laps.length + 1,
              startTime: start.add(Duration(seconds: cursorSec)),
              endTime: start.add(Duration(seconds: cursorSec + 120)),
              totalElapsedTimeSec: 120.0,
              totalDistanceM: 300.0,
              intensity: 1,
            ));
            cursorSec += 120;
          }
        }

        final raw6x800 = _buildContinuousSynthetic(
          durationSec: cursorSec,
          speedAt: (t) {
            if (t < 300) return 2.8;
            final rel = (t - 300) % 315;
            return rel < 195 ? 4.10 : 2.50;
          },
          hrAt: (t) => t < 300 ? 130.0 : (((t - 300) % 315) < 195 ? 172.0 : 128.0),
          laps: laps,
        );

        final intervalAnalyzed = analyzer.analyze(raw6x800, defaultProfile);
        expect(intervalAnalyzed.autoDetectedRunType, equals(SessionRunType.intervalSpeed));

        // Counter-test: 25271317917.zip Active-only -> tempoThreshold; Rest-only -> easyAerobic/recovery
        final threshRaw = ingestor.ingestBytes(thresholdZipBytes, fileName: '25271317917.zip');
        final threshActive = analyzer.analyze(threshRaw, defaultProfile);
        expect(threshActive.autoDetectedRunType, equals(SessionRunType.tempoThreshold));

        final threshRestOnly = analyzer.analyze(
          threshRaw,
          defaultProfile,
          filterState: const LapFilterState(selectedPhases: {PhaseFilterGroup.rest}),
        );
        expect(threshRestOnly.isWorkBoutDecoupling, isFalse);
        expect(
          threshRestOnly.autoDetectedRunType,
          anyOf(equals(SessionRunType.easyAerobic), equals(SessionRunType.recovery)),
        );
      });

      test('Counter-Test: BFDI < 90 active samples / < 300 m, Decoupling < 60 steady samples & empty/standing guardrails', () {
        final start = DateTime.utc(2026, 12, 7, 7, 0, 0);
        // Very short active bout (50s @ 4.0 m/s = 200 m -> < 90 samples, < 300 m, < 60 steady samples)
        final microRaw = _buildContinuousSynthetic(
          durationSec: 150,
          speedAt: (t) => t < 100 ? 2.8 : 4.0,
          laps: [
            RawLap(lapIndex: 1, startTime: start, endTime: start.add(const Duration(seconds: 100)), totalElapsedTimeSec: 100, totalDistanceM: 280, intensity: 2),
            RawLap(lapIndex: 2, startTime: start.add(const Duration(seconds: 100)), endTime: start.add(const Duration(seconds: 150)), totalElapsedTimeSec: 50, totalDistanceM: 200, intensity: 0),
          ],
        );

        final microAnalyzed = analyzer.analyze(
          microRaw,
          defaultProfile,
          filterState: const LapFilterState(
            selectedPhases: {PhaseFilterGroup.active},
          ),
        );
        expect(microAnalyzed.hasInsufficientBfdiData, isTrue);
        expect(microAnalyzed.biomechanicalFatigueDriftIndex, isNull);
        expect(microAnalyzed.hasInsufficientDecouplingData, isTrue);
        expect(microAnalyzed.aerobicDecouplingPaHrPercent, isNull);

        // Direct DurabilityEngine counter-test for BFDI >= 90 active & >= 300 m
        final tinySamples = microAnalyzed.samples.take(60).toList();
        final bfdiTiny = durability.computeBiomechanicalFatigueDrift(tinySamples);
        expect(bfdiTiny.bfdi, isNull);

        // Zero-active-sample standing lap (< 1.80 m/s gate, > 0 GPS drift distance so Rest lap exists)
        final standingRaw = _buildContinuousSynthetic(
          durationSec: 200,
          speedAt: (t) => t < 100 ? 3.5 : 0.6,
          laps: [
            RawLap(lapIndex: 1, startTime: start, endTime: start.add(const Duration(seconds: 100)), totalElapsedTimeSec: 100, totalDistanceM: 350, intensity: 0),
            RawLap(lapIndex: 2, startTime: start.add(const Duration(seconds: 100)), endTime: start.add(const Duration(seconds: 200)), totalElapsedTimeSec: 100, totalDistanceM: 60, intensity: 1),
          ],
        );
        final standingPrep = analyzer.prepare(standingRaw);
        final standingLaps = lapEditor.fromFitLaps(
          resolvedRawLaps: standingPrep.resolvedRawLaps,
          rawTotalDistanceM: standingPrep.rawTotalDistanceM,
        );

        // Deselecting Active while only standing Rest remains must be rejected!
        final rejectStanding = filterService.togglePhaseGroup(
          current: const LapFilterState(selectedPhases: {PhaseFilterGroup.active}),
          group: PhaseFilterGroup.active,
          editableLaps: standingLaps,
          fullCleaned: standingPrep.fullCleanedRecords,
        );
        expect(rejectStanding.accepted, isFalse);
        expect(
          rejectStanding.guardrailReason,
          equals(FilterGuardrailReason.minOneActiveLapRequired),
        );

        // Selecting standing Rest alone must reject with selectedPhaseHasNoActiveTelemetry!
        final selectStandingOnly = filterService.validateFilterState(
          candidate: const LapFilterState(selectedPhases: {PhaseFilterGroup.rest}),
          editableLaps: standingLaps,
          fullCleaned: standingPrep.fullCleanedRecords,
        );
        expect(
          selectStandingOnly,
          equals(FilterGuardrailReason.selectedPhaseHasNoActiveTelemetry),
        );

        // Single-lap + zero-active standing summary stays finite with zero NaN & avgSpeedMs == 0.0
        final bothIncluded = analyzer.analyzePrepared(
          standingPrep,
          defaultProfile,
          editableLaps: standingLaps,
          filterState: const LapFilterState(
            selectedPhases: {PhaseFilterGroup.active, PhaseFilterGroup.rest},
          ),
        );
        expect(bothIncluded.includedLapSummaries.length, equals(2));
        expect(bothIncluded.includedLapSummaries[1].distanceM.isFinite, isTrue);
        expect(bothIncluded.includedLapSummaries[1].avgSpeedMs.isNaN, isFalse);
        expect(bothIncluded.includedLapSummaries[1].avgSpeedMs, closeTo(0.6, 0.05));
        expect(bothIncluded.includedLapSummaries[1].avgStanceTimeMs, isNull);
      });

      test('Counter-Test (DREV-07-F1 Mean Value Theorem): Track-Mode run-wide Avg Pace/GAP stays strictly bounded by included lap paces (4:26 /km)', () async {
        final threshRaw = ingestor.ingestBytes(thresholdZipBytes, fileName: '25271317917.zip');
        final activeOnly = analyzer.analyze(threshRaw, defaultProfile);

        final lapPaces = activeOnly.includedLapSummaries
            .map((l) => l.avgPaceSecPerKm)
            .toList();
        final minLapPace = lapPaces.reduce(math.min);
        final maxLapPace = lapPaces.reduce(math.max);

        // Scenario 1 (Active-Only): ~266 s/km (4:26 /km), bounded by [min(lapPace)-0.5, max(lapPace)+0.5]
        expect(activeOnly.avgPaceSecPerKm, inInclusiveRange(minLapPace - 0.5, maxLapPace + 0.5));
        expect(activeOnly.avgPaceSecPerKm, closeTo(266.0, 2.0));
        expect(activeOnly.avgGapPaceSecPerKm, closeTo(266.0, 2.0));
        // Negative counter-assertion: must NOT revert to enhanced_speed mean (~259 s/km = 4:19 /km)
        expect(activeOnly.avgPaceSecPerKm, greaterThan(263.0));

        // Scenario 6 (Per-Lap Override excluding Lap 2 -> L4, L6, L8)
        final ctrl = AppController(storage: InMemoryStorageAdapter());
        await ctrl.profileRepo.initialize();
        ctrl.ingestAndAnalyzeBytes(
          thresholdZipBytes,
          '25271317917.zip',
          sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
        );
        ctrl.toggleLapInclusion(2, forceInclude: false);
        final s6 = ctrl.analyzedActivity!;
        final s6LapPaces = s6.includedLapSummaries.map((l) => l.avgPaceSecPerKm).toList();
        expect(
          s6.avgPaceSecPerKm,
          inInclusiveRange(s6LapPaces.reduce(math.min) - 0.5, s6LapPaces.reduce(math.max) + 0.5),
        );
        expect(s6.avgPaceSecPerKm, closeTo(266.0, 2.0));
        expect(s6.avgGapPaceSecPerKm, closeTo(266.0, 2.0));

        // Long Run Baseline invariance check
        final longRaw = ingestor.ingestBytes(longRunZipBytes, fileName: '24915433799.zip');
        final longAnalyzed = analyzer.analyze(longRaw, defaultProfile);
        expect(longAnalyzed.healthScores.overallScore, equals(84));
        expect(longAnalyzed.aerobicDecouplingPaHrPercent!, closeTo(4.20, 0.1));
        expect(longAnalyzed.biomechanicalFatigueDriftIndex!, closeTo(0.9, 0.3));
      });
    });

    group('5. US-43 Distance-to-Elapsed-Time Interpolation & Clock Formatting Counter-Tests', () {
      CleanedRecordData rec(int idx, double distM, double sec) => CleanedRecordData(
            index: idx,
            timestamp: DateTime.utc(2026, 12, 8).add(Duration(seconds: sec.round())),
            elapsedSec: sec,
            distanceM: distM,
            speedMs: 4.0,
            paceSecPerKm: 250.0,
            altitudeM: 100.0,
            gradePercent: 0.0,
            isValidSample: true,
            isRunningActive: true,
            isSteadyCardioValid: true,
          );

      test('interpolateElapsedSecAtDistance handles empty, clamped bounds, exact hits, midpoint interpolation & flat spans', () {
        expect(LapEditorService.interpolateElapsedSecAtDistance(const [], 500.0), equals(0.0));

        final records = [
          rec(0, 100.0, 25.0),
          rec(1, 1000.0, 250.0),
          rec(2, 2000.0, 550.0),
          rec(3, 2000.0, 600.0), // stationary flat distance pause!
          rec(4, 3000.0, 900.0),
        ];

        // Below minimum & above maximum clamp cleanly
        expect(LapEditorService.interpolateElapsedSecAtDistance(records, 0.0), equals(25.0));
        expect(LapEditorService.interpolateElapsedSecAtDistance(records, 5000.0), equals(900.0));

        // Exact endpoints
        expect(LapEditorService.interpolateElapsedSecAtDistance(records, 1000.0), equals(250.0));
        expect(LapEditorService.interpolateElapsedSecAtDistance(records, 3000.0), equals(900.0));

        // Midpoint & quarter interpolation between 1000 m (250s) and 2000 m (550s)
        expect(LapEditorService.interpolateElapsedSecAtDistance(records, 1500.0), closeTo(400.0, 1e-6));
        expect(LapEditorService.interpolateElapsedSecAtDistance(records, 1250.0), closeTo(325.0, 1e-6));

        // Exact hit at flat span d == 2000.0 & micro-span <= 1e-6 never divide by zero / never NaN
        final atFlat = LapEditorService.interpolateElapsedSecAtDistance(records, 2000.0);
        expect(atFlat.isFinite, isTrue);
        expect(atFlat, equals(550.0));
        final microSpanRecords = [
          rec(0, 1000.0, 250.0),
          rec(1, 2000.0, 550.0),
          rec(2, 2000.0 + 1e-7, 600.0),
        ];
        expect(
          LapEditorService.interpolateElapsedSecAtDistance(
            microSpanRecords,
            2000.0 + 5e-8,
          ),
          equals(550.0),
        );

        // Real-fixture PreparedRawActivity integration
        final rawThresh = ingestor.ingestBytes(thresholdZipBytes, fileName: '25271317917.zip');
        final prepThresh = analyzer.prepare(rawThresh);
        final lap1EndM = prepThresh.resolvedRawLaps.first.rawEndDistanceM;
        expect(
          prepThresh.interpolateElapsedSecAtDistance(lap1EndM),
          inInclusiveRange(500.0, 700.0),
        );

        final rawLong = ingestor.ingestBytes(longRunZipBytes, fileName: '24915433799.zip');
        final prepLong = analyzer.prepare(rawLong);
        expect(
          LapEditorService.formatClockDuration(
            prepLong.interpolateElapsedSecAtDistance(20000.0),
          ),
          startsWith('1:'), // >= 1 hour formatted H:MM:SS!
        );
      });

      test('formatClockDuration switches cleanly between MM:SS and H:MM:SS and handles invalid inputs', () {
        expect(LapEditorService.formatClockDuration(-5.0), equals('00:00'));
        expect(LapEditorService.formatClockDuration(double.nan), equals('00:00'));
        expect(LapEditorService.formatClockDuration(0.0), equals('00:00'));
        expect(LapEditorService.formatClockDuration(549.0), equals('09:09'));
        expect(LapEditorService.formatClockDuration(1035.0), equals('17:15'));
        expect(LapEditorService.formatClockDuration(3599.0), equals('59:59'));
        expect(LapEditorService.formatClockDuration(3600.0), equals('1:00:00'));
        expect(LapEditorService.formatClockDuration(3912.0), equals('1:05:12'));
      });
    });
  });
}
