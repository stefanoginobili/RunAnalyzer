import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/heuristic_phase_detection.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';

RawFitActivity _buildSyntheticRun({
  required int durationSec,
  required double Function(int sec) speedAt,
  required double? Function(int sec) hrAt,
  double Function(int sec)? cadenceAt,
  double Function(int sec)? gctAt,
  double Function(int sec)? powerAt,
  double Function(int sec)? voAt,
  double Function(int sec)? stepLenAt,
  List<RawLap> laps = const [],
  RawWorkout? workout,
  List<RawWorkoutStep> workoutSteps = const [],
}) {
  final start = DateTime.utc(2026, 12, 2, 8, 0, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int t = 0; t < durationSec; t++) {
    final v = speedAt(t);
    if (t > 0) dist += v;
    final cad = cadenceAt?.call(t) ?? 176.0;
    final sl = stepLenAt?.call(t) ?? ((60.0 * v / cad) * 1000.0);
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: t)),
      distanceM: dist,
      speedMs: v,
      altitudeM: 100.0,
      gradePercent: 0.0,
      heartRateBpm: hrAt(t),
      cadenceSpm: cad,
      powerWatts: powerAt?.call(t) ?? (v * 95.0),
      stanceTimeMs: gctAt?.call(t) ?? 245.0,
      verticalOscillationMm: voAt?.call(t) ?? 78.0,
      stepLengthMm: sl,
      stanceTimeBalancePercent: 50.0,
    ));
  }
  return RawFitActivity(
    fileName: 'synthetic.fit',
    fileSizeBytes: 1024,
    parsedAt: start,
    records: records,
    laps: laps,
    workout: workout,
    workoutSteps: workoutSteps,
  );
}

void main() {
  group('Sprint 4 -> Sprint 7 Migrated Pipeline: Phase Filtering, Heuristic Warm-Up & Real-Lap Alignment', () {
    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    final defaultProfile = RunnerProfile.defaultReferenceProfile();

    late Uint8List thresholdZipBytes;
    late Uint8List longRunZipBytes;

    setUpAll(() {
      thresholdZipBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      longRunZipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    });

    group('1. Explicit FIT Phase Filtering (25271317917.zip) & Modality-Agnostic Counter-Tests', () {
      test('Default Active-only filtering isolates 4 work repeats (L2, L4, L6, L8) & toggling Rest reproduces core L2-L8', () {
        final raw = ingestor.ingestBytes(thresholdZipBytes, fileName: '25271317917.zip');
        final analyzed = analyzer.analyze(raw, defaultProfile);

        // Sprint 7 Default Rule D1: Active-only (Laps 2, 4, 6, 8)
        expect(analyzed.isFiltered, isTrue);
        expect(analyzed.filterState.selectedPhases, equals({PhaseFilterGroup.active}));
        expect(analyzed.workoutName, equals('4x1600m Threshold'));
        expect(analyzed.workoutTargetModality, equals(WorkoutTargetModality.pace));
        expect(analyzed.totalDistanceM, closeTo(6382.0, 40.0));
        expect(analyzed.samples.first.filteredDistanceM, closeTo(0.0, 5.0));
        expect(analyzed.samples.first.filteredElapsedSec, closeTo(0.0, 2.0));

        // 4 Active laps with 3 discontinuity gaps across skipped Rest laps (3, 5, 7)
        expect(analyzed.includedLapSummaries.length, equals(4));
        expect(
          analyzed.includedLapSummaries.map((l) => l.originalLapIndex).toList(),
          equals([2, 4, 6, 8]),
        );
        expect(
          analyzed.includedLapSummaries.map((l) => l.name).toList(),
          equals(['Lap 2', 'Lap 4', 'Lap 6', 'Lap 8']),
        );
        expect(analyzed.discontinuities.length, equals(3));
        expect(analyzed.contiguousBlocks.length, equals(4));

        // Adaptive gate & Work-Bout Pa:Hr & T1/T3 re-anchoring
        expect(analyzed.hasExcludedLeadingWarmup, isTrue);
        expect(analyzed.effectiveWarmupGateSec, equals(0.0));
        expect(analyzed.isWorkBoutDecoupling, isTrue);
        expect(analyzed.isShortDecouplingWindow, isFalse);
        expect(analyzed.t1StartFrac, equals(0.0));
        expect(analyzed.t1EndFrac, equals(0.33));
        expect(analyzed.t3StartFrac, equals(0.67));
        expect(analyzed.t3EndFrac, equals(1.0));
        expect(analyzed.autoDetectedRunType, equals(SessionRunType.tempoThreshold));

        // Adding Rest restores contiguous 7.91 km L2..L8 core
        final withRest = analyzer.analyze(
          raw,
          defaultProfile,
          filterState: const LapFilterState(
            selectedPhases: {PhaseFilterGroup.active, PhaseFilterGroup.rest},
          ),
        );
        expect(withRest.includedLapSummaries.length, equals(7));
        expect(
          withRest.includedLapSummaries.map((l) => l.originalLapIndex).toList(),
          equals([2, 3, 4, 5, 6, 7, 8]),
        );
        expect(withRest.discontinuities, isEmpty);
        expect(withRest.totalDistanceM, closeTo(7907.5, 40.0));
        expect(withRest.isWorkBoutDecoupling, isTrue);

        // Slower threshold profile (5:00/km) classifies exact same Active work bouts as intervalSpeed
        final slowerProfile = defaultProfile.copyWith(id: 'slow', thresholdPaceSecPerKm: 300.0);
        final analyzedSlower = analyzer.analyze(raw, slowerProfile);
        expect(analyzedSlower.autoDetectedRunType, equals(SessionRunType.intervalSpeed));
      });

      test('Counter-Test: HR-targeted structured workout (target_type = 1) filters identically to Active bouts', () {
        final start = DateTime.utc(2026, 12, 2, 8, 0, 0);
        final raw = _buildSyntheticRun(
          durationSec: 2100,
          speedAt: (t) => (t < 600 || t >= 1500) ? 2.8 : 3.7,
          hrAt: (t) => (t < 600) ? 132.0 : (t >= 1500 ? 135.0 : 162.0),
          workout: const RawWorkout(name: 'HR Cruise Test', sport: 1, numValidSteps: 4),
          workoutSteps: const [
            RawWorkoutStep(messageIndex: 0, targetType: 2, intensity: 2),
            RawWorkoutStep(messageIndex: 1, targetType: 1, intensity: 0),
            RawWorkoutStep(messageIndex: 2, targetType: 1, intensity: 1),
            RawWorkoutStep(messageIndex: 3, targetType: 2, intensity: 3),
          ],
          laps: [
            RawLap(
              lapIndex: 1,
              messageIndex: 0,
              startTime: start,
              endTime: start.add(const Duration(seconds: 600)),
              totalElapsedTimeSec: 600.0,
              totalDistanceM: 1680.0,
              intensity: 2,
              wktStepIndex: 0,
            ),
            RawLap(
              lapIndex: 2,
              messageIndex: 1,
              startTime: start.add(const Duration(seconds: 600)),
              endTime: start.add(const Duration(seconds: 1000)),
              totalElapsedTimeSec: 400.0,
              totalDistanceM: 1480.0,
              intensity: 0,
              wktStepIndex: 1,
            ),
            RawLap(
              lapIndex: 3,
              messageIndex: 2,
              startTime: start.add(const Duration(seconds: 1000)),
              endTime: start.add(const Duration(seconds: 1120)),
              totalElapsedTimeSec: 120.0,
              totalDistanceM: 336.0,
              intensity: 1,
              wktStepIndex: 2,
            ),
            RawLap(
              lapIndex: 4,
              messageIndex: 3,
              startTime: start.add(const Duration(seconds: 1120)),
              endTime: start.add(const Duration(seconds: 1500)),
              totalElapsedTimeSec: 380.0,
              totalDistanceM: 1406.0,
              intensity: 0,
              wktStepIndex: 1,
            ),
            RawLap(
              lapIndex: 5,
              messageIndex: 4,
              startTime: start.add(const Duration(seconds: 1500)),
              endTime: start.add(const Duration(seconds: 2100)),
              totalElapsedTimeSec: 600.0,
              totalDistanceM: 1680.0,
              intensity: 3,
              wktStepIndex: 3,
            ),
          ],
        );

        final analyzedActive = analyzer.analyze(raw, defaultProfile);
        expect(analyzedActive.workoutTargetModality, equals(WorkoutTargetModality.heartRate));
        expect(
          analyzedActive.includedLapSummaries.map((l) => l.originalLapIndex),
          equals([2, 4]),
        );

        final analyzedCore = analyzer.analyze(
          raw,
          defaultProfile,
          filterState: const LapFilterState(
            selectedPhases: {PhaseFilterGroup.active, PhaseFilterGroup.rest},
          ),
        );
        expect(
          analyzedCore.includedLapSummaries.map((l) => l.originalLapIndex),
          equals([2, 3, 4]),
        );
      });

      test('Counter-Test: All-warmup files never empty out under default filter and intensity=5 stays Unstructured', () {
        final start = DateTime.utc(2026, 12, 2, 8, 0, 0);
        final allWarmup = _buildSyntheticRun(
          durationSec: 900,
          speedAt: (t) => 3.0,
          hrAt: (t) => 140.0,
          laps: [
            RawLap(
              lapIndex: 1,
              startTime: start,
              endTime: start.add(const Duration(seconds: 450)),
              totalElapsedTimeSec: 450.0,
              totalDistanceM: 1350.0,
              intensity: 2,
            ),
            RawLap(
              lapIndex: 2,
              startTime: start.add(const Duration(seconds: 450)),
              endTime: start.add(const Duration(seconds: 900)),
              totalElapsedTimeSec: 450.0,
              totalDistanceM: 1350.0,
              intensity: 3,
            ),
          ],
        );
        final analyzedAllWu = analyzer.analyze(allWarmup, defaultProfile);
        expect(analyzedAllWu.includedLapSummaries.length, equals(2));
        expect(analyzedAllWu.isFiltered, isFalse);

        // Garmin auto-1km laps (intensity == 5) map to Unstructured and keep all laps included
        final autoInterval = _buildSyntheticRun(
          durationSec: 900,
          speedAt: (t) => 3.2,
          hrAt: (t) => 148.0,
          laps: List.generate(3, (k) {
            return RawLap(
              lapIndex: k + 1,
              startTime: start.add(Duration(seconds: k * 300)),
              endTime: start.add(Duration(seconds: (k + 1) * 300)),
              totalElapsedTimeSec: 300.0,
              totalDistanceM: 960.0,
              intensity: 5,
            );
          }),
        );
        final analyzedAutoInt = analyzer.analyze(autoInterval, defaultProfile);
        expect(
          analyzedAutoInt.filterState.selectedPhases,
          equals({PhaseFilterGroup.unstructured}),
        );
        expect(analyzedAutoInt.includedLapSummaries.length, equals(3));
      });
    });

    group('2. Dual-Signal Heuristic Warm-Up/Cool-Down Detector & Anti-Fatigue Guard', () {
      test('24915433799.zip suggests leading warm-up (high confidence) and Anti-Fatigue Guard rejects Laps 28-29', () {
        final raw = ingestor.ingestBytes(longRunZipBytes, fileName: '24915433799.zip');
        final prepared = analyzer.prepare(raw);
        final suggestion = prepared.heuristicSuggestion;

        expect(suggestion.hasSuggestion, isTrue);
        expect(suggestion.hasSuggestedWarmup, isTrue);
        expect(suggestion.hasSuggestedCooldown, isFalse);
        expect(suggestion.antiFatigueGuardTriggered, isTrue);
        expect(suggestion.confidence, equals(HeuristicConfidence.high));
        expect(suggestion.startReason, equals(HeuristicSignalReason.coupledPaceAndHr));
        expect(suggestion.suggestedWarmupEndDistanceM, inInclusiveRange(900.0, 2000.0));
        expect(suggestion.suggestedCooldownDistanceM, closeTo(0.0, 1.0));
      });

      test('Counter-Test: Anti-Fatigue Guard strictly rejects late-run pace fade with elevated HR', () {
        final raw = _buildSyntheticRun(
          durationSec: 2040,
          speedAt: (t) => t < 1800 ? 3.50 : 3.10,
          hrAt: (t) => t < 1800 ? 152.0 : 160.0,
        );
        final prepared = analyzer.prepare(raw);
        final suggestion = prepared.heuristicSuggestion;

        expect(suggestion.hasSuggestedCooldown, isFalse);
        expect(suggestion.antiFatigueGuardTriggered, isTrue);
      });

      test('Positive Dual-Signal Test: Genuine HR-dropping cool-down and warm-up are both detected', () {
        final raw = _buildSyntheticRun(
          durationSec: 1800,
          speedAt: (t) {
            if (t < 240) return 2.90;
            if (t >= 1560) return 2.80;
            return 3.60;
          },
          hrAt: (t) {
            if (t < 240) return 128.0 + (t / 240.0) * 6.0;
            if (t >= 1560) return 150.0 - ((t - 1560) / 240.0) * 24.0;
            return 156.0;
          },
        );
        final prepared = analyzer.prepare(raw);
        final suggestion = prepared.heuristicSuggestion;

        expect(suggestion.hasSuggestion, isTrue);
        expect(suggestion.hasSuggestedWarmup, isTrue);
        expect(suggestion.hasSuggestedCooldown, isTrue);
        expect(suggestion.confidence, equals(HeuristicConfidence.high));
        expect(suggestion.suggestedWarmupEndDistanceM, inInclusiveRange(600.0, 800.0));
        expect(suggestion.suggestedCooldownDistanceM, inInclusiveRange(550.0, 800.0));
      });

      test('Counter-Test: Kinematic-only fallback operates when HR is absent (low confidence) and short runs (<20min) yield no suggestion', () {
        final rawNoHr = _buildSyntheticRun(
          durationSec: 1800,
          speedAt: (t) {
            if (t < 240) return 2.90;
            if (t >= 1560) return 2.85;
            return 3.60;
          },
          hrAt: (_) => null,
        );
        final prepNoHr = analyzer.prepare(rawNoHr);
        expect(prepNoHr.heuristicSuggestion.hasSuggestion, isTrue);
        expect(prepNoHr.heuristicSuggestion.confidence, equals(HeuristicConfidence.low));
        expect(prepNoHr.heuristicSuggestion.startReason, equals(HeuristicSignalReason.kinematicFallback));
        expect(prepNoHr.heuristicSuggestion.endReason, equals(HeuristicSignalReason.kinematicFallback));

        // Short run < 1200s -> no suggestion
        final shortRun = _buildSyntheticRun(
          durationSec: 900,
          speedAt: (t) => t < 200 ? 2.6 : 3.6,
          hrAt: (t) => t < 200 ? 120.0 : 158.0,
        );
        final prepShort = analyzer.prepare(shortRun);
        expect(prepShort.heuristicSuggestion.hasSuggestion, isFalse);
      });
    });

    group('3. Exact Lap Exclusion, Raw Spans & 18-Column Recalculation', () {
      test('Counter-Test: Excluding Warm-Up Laps 1-2 preserves immutable "Lap 5" raw span 4-5 km and concatenated filtered span', () {
        final raw = _buildSyntheticRun(
          durationSec: 2001,
          speedAt: (_) => 3.5,
          hrAt: (_) => 152.0,
          laps: const [
            RawLap(lapIndex: 1, totalDistanceM: 2000.0, totalElapsedTimeSec: 571.4),
            RawLap(lapIndex: 2, totalDistanceM: 1000.0, totalElapsedTimeSec: 285.7),
            RawLap(lapIndex: 3, totalDistanceM: 1000.0, totalElapsedTimeSec: 285.7),
            RawLap(lapIndex: 4, totalDistanceM: 1000.0, totalElapsedTimeSec: 285.7),
            RawLap(lapIndex: 5, totalDistanceM: 1000.0, totalElapsedTimeSec: 285.7),
            RawLap(lapIndex: 6, totalDistanceM: 1000.0, totalElapsedTimeSec: 285.7),
          ],
        );

        final analyzed = analyzer.analyze(
          raw,
          defaultProfile,
          filterState: const LapFilterState(
            selectedPhases: {PhaseFilterGroup.unstructured},
            lapInclusionOverrides: {1: false, 2: false},
          ),
        );

        expect(
          analyzed.includedLapSummaries.map((l) => l.name).toList(),
          equals(['Lap 3', 'Lap 4', 'Lap 5', 'Lap 6']),
        );

        final lap5 = analyzed.includedLapSummaries.firstWhere((l) => l.originalLapIndex == 5);
        expect(lap5.name, equals('Lap 5'));
        // Raw activity span preserved (~5.00 - 6.00 km) while filtered coordinate is ~2.00 - 3.00 km
        expect(lap5.startDistanceM, closeTo(5000.0, 15.0));
        expect(lap5.endDistanceM, closeTo(6000.0, 15.0));
        expect(lap5.filteredStartDistanceM, closeTo(2000.0, 15.0));
        expect(lap5.filteredEndDistanceM, closeTo(3000.0, 15.0));
        expect(lap5.distanceM, closeTo(1000.0, 5.0));
      });

      test('Counter-Test: Split + per-lap exclusion recalculates all 18 columns strictly from included active samples', () {
        // [0..3000m] = 750s @ 4.0m/s,
        // [3000..3400m] = 144s @ 2.778m/s (HR 125, cad 156, gct 300, pwr 240, vo 96),
        // [3400..4000m] = 150s @ 4.000m/s (HR 174, cad 190, gct 218, pwr 420, vo 72),
        // [4000..7000m] = 750s @ 4.000m/s (HR 170, cad 186, gct 225, pwr 400, vo 74).
        const totalSec = 750 + 144 + 150 + 750;
        final raw = _buildSyntheticRun(
          durationSec: totalSec,
          speedAt: (t) => (t >= 750 && t < 894) ? 2.778 : 4.000,
          hrAt: (t) {
            if (t >= 750 && t < 894) return 125.0;
            if (t >= 894 && t < 1044) return 174.0;
            return 170.0;
          },
          cadenceAt: (t) => (t >= 750 && t < 894) ? 156.0 : (t < 1044 ? 190.0 : 186.0),
          gctAt: (t) => (t >= 750 && t < 894) ? 300.0 : (t < 1044 ? 218.0 : 225.0),
          powerAt: (t) => (t >= 750 && t < 894) ? 240.0 : (t < 1044 ? 420.0 : 400.0),
          voAt: (t) => (t >= 750 && t < 894) ? 96.0 : (t < 1044 ? 72.0 : 74.0),
          laps: const [
            RawLap(lapIndex: 1, totalDistanceM: 1000.0, totalElapsedTimeSec: 250.0),
            RawLap(lapIndex: 2, totalDistanceM: 1000.0, totalElapsedTimeSec: 250.0),
            RawLap(lapIndex: 3, totalDistanceM: 1000.0, totalElapsedTimeSec: 250.0),
            // Misleading untrimmed rawLap summary fields (must NEVER be copied verbatim!)
            RawLap(
              lapIndex: 4,
              totalDistanceM: 1000.0,
              totalElapsedTimeSec: 294.0,
              avgSpeedMs: 3.20,
              avgHeartRateBpm: 148.0,
              avgCadenceSpm: 170.0,
              avgStanceTimeMs: 265.0,
              avgPowerWatts: 310.0,
            ),
            RawLap(lapIndex: 5, totalDistanceM: 1000.0, totalElapsedTimeSec: 250.0),
            RawLap(lapIndex: 6, totalDistanceM: 1000.0, totalElapsedTimeSec: 250.0),
            RawLap(lapIndex: 7, totalDistanceM: 1000.0, totalElapsedTimeSec: 250.0),
          ],
        );

        final prepared = analyzer.prepare(raw);
        final rawLaps = analyzer.lapEditor.fromFitLaps(
          resolvedRawLaps: prepared.resolvedRawLaps,
          rawTotalDistanceM: prepared.rawTotalDistanceM,
        );
        // Split original Lap 4 at 3400 m -> [3000..3400] becomes Lap 4 (excluded), [3400..4000] becomes Lap 5 (included)
        final splitLaps = analyzer.lapEditor.addMarkerAt(rawLaps, 3400.0);
        final analyzed = analyzer.analyzePrepared(
          prepared,
          defaultProfile,
          editableLaps: splitLaps,
          lapSource: LapSource.custom,
          filterState: const LapFilterState(
            selectedPhases: {PhaseFilterGroup.unstructured},
            lapInclusionOverrides: {1: false, 2: false, 3: false, 4: false, 8: false},
          ),
        );

        expect(
          analyzed.includedLapSummaries.map((l) => l.name),
          equals(['Lap 5', 'Lap 6', 'Lap 7']),
        );

        final fastSplit = analyzed.includedLapSummaries[0];
        expect(fastSplit.startDistanceM, closeTo(3400.0, 5.0));
        expect(fastSplit.endDistanceM, closeTo(4000.0, 5.0));
        expect(fastSplit.filteredStartDistanceM, closeTo(0.0, 2.0));
        expect(fastSplit.distanceM, closeTo(600.0, 5.0));

        // Strict in-range 18-column recalculation (must match [3400..4000] fast segment, NOT 3000..3400 or raw summary!)
        expect(fastSplit.avgSpeedMs, closeTo(4.00, 0.08));
        expect(fastSplit.avgPaceSecPerKm, closeTo(250.0, 5.0));
        expect(fastSplit.avgGapPaceSecPerKm, closeTo(250.0, 5.0));
        expect(fastSplit.avgGradePercent, closeTo(0.0, 0.2));
        expect(fastSplit.avgHeartRateBpm!, closeTo(174.0, 1.5));
        expect(fastSplit.avgPowerWatts!, closeTo(420.0, 5.0));
        expect(fastSplit.avgRunningEffectiveness!, isNotNull);
        expect(fastSplit.avgCadenceSpm!, closeTo(190.0, 1.5));
        expect(fastSplit.avgStepLengthM!, closeTo((60.0 * 4.0 / 190.0), 0.03));
        expect(fastSplit.avgStanceTimeMs!, closeTo(218.0, 2.0));
        expect(fastSplit.avgFlightTimeMs!, closeTo((60000.0 / 190.0) - 218.0, 3.0));
        expect(fastSplit.avgStepDutyFactorPercent!, isNotNull);
        expect(fastSplit.avgVerticalOscillationCm!, closeTo(7.2, 0.2));
        expect(fastSplit.avgVerticalRatioPercent!, isNotNull);
        expect(fastSplit.avgStanceTimeBalancePercent!, closeTo(50.0, 0.2));
        expect(fastSplit.avgLegStiffnessKNm, isNotNull);
        expect(fastSplit.avgOverstridingRiskIndex, isNotNull);

        expect(analyzed.autoKmSplits.length, greaterThanOrEqualTo(2));
      });
    });

    group('4. Adaptive Gate, Work-Bout Pa:Hr, AppController Reactivity & Sprint 1-3 Regression Invariance', () {
      test('Adaptive Gate branches + Short Window qualifier + Work-Bout Pa:Hr excluding rest jog HR drops', () {
        final start = DateTime.utc(2026, 12, 2, 8, 0, 0);
        // [0..600s]: WU @ 2.8m/s (1680m), HR=130
        // [600..900s]: Active 1 @ 4.0m/s (1200m), HR=160
        // [900..1080s]: Rest 1 @ 2.5m/s (450m), HR=115
        // [1080..1380s]: Active 2 @ 4.0m/s (1200m), HR=160
        // [1380..1560s]: Rest 2 @ 2.5m/s (450m), HR=115
        // [1560..1860s]: Active 3 @ 4.0m/s (1200m), HR=166
        final raw = _buildSyntheticRun(
          durationSec: 1860,
          speedAt: (t) {
            if (t < 600) return 2.8;
            if ((t >= 900 && t < 1080) || (t >= 1380 && t < 1560)) return 2.5;
            return 4.0;
          },
          hrAt: (t) {
            if (t < 600) return 130.0;
            if ((t >= 900 && t < 1080) || (t >= 1380 && t < 1560)) return 115.0;
            if (t >= 1560) return 166.0;
            return 160.0;
          },
          laps: [
            RawLap(lapIndex: 1, startTime: start, endTime: start.add(const Duration(seconds: 600)), totalElapsedTimeSec: 600, totalDistanceM: 1680, intensity: 2),
            RawLap(lapIndex: 2, startTime: start.add(const Duration(seconds: 600)), endTime: start.add(const Duration(seconds: 900)), totalElapsedTimeSec: 300, totalDistanceM: 1200, intensity: 0),
            RawLap(lapIndex: 3, startTime: start.add(const Duration(seconds: 900)), endTime: start.add(const Duration(seconds: 1080)), totalElapsedTimeSec: 180, totalDistanceM: 450, intensity: 1),
            RawLap(lapIndex: 4, startTime: start.add(const Duration(seconds: 1080)), endTime: start.add(const Duration(seconds: 1380)), totalElapsedTimeSec: 300, totalDistanceM: 1200, intensity: 0),
            RawLap(lapIndex: 5, startTime: start.add(const Duration(seconds: 1380)), endTime: start.add(const Duration(seconds: 1560)), totalElapsedTimeSec: 180, totalDistanceM: 450, intensity: 1),
            RawLap(lapIndex: 6, startTime: start.add(const Duration(seconds: 1560)), endTime: start.add(const Duration(seconds: 1860)), totalElapsedTimeSec: 300, totalDistanceM: 1200, intensity: 0),
          ],
        );

        final prepared = analyzer.prepare(raw);
        final activeOnly = analyzer.analyzePrepared(prepared, defaultProfile);

        expect(activeOnly.effectiveWarmupGateSec, equals(0.0));
        expect(activeOnly.isWorkBoutDecoupling, isTrue);
        expect(activeOnly.isShortDecouplingWindow, isFalse);
        expect(activeOnly.aerobicDecouplingPaHrPercent, isNotNull);
        expect(activeOnly.aerobicDecouplingPaHrPercent!, greaterThan(0.0));
        expect(activeOnly.aerobicDecouplingPaHrPercent!, lessThan(5.0));

        // Partial leading warmup exclusion (~120 s split off L1) -> G_eff scales cleanly (~159 s)
        final rawLaps = analyzer.lapEditor.fromFitLaps(
          resolvedRawLaps: prepared.resolvedRawLaps,
          rawTotalDistanceM: prepared.rawTotalDistanceM,
        );
        final splitWarmup = analyzer.lapEditor.addMarkerAt(rawLaps, 336.0);
        final partialWarmupIncluded = analyzer.analyzePrepared(
          prepared,
          defaultProfile,
          editableLaps: splitWarmup,
          lapSource: LapSource.custom,
          filterState: const LapFilterState(
            selectedPhases: {
              PhaseFilterGroup.warmup,
              PhaseFilterGroup.active,
              PhaseFilterGroup.rest,
            },
            lapInclusionOverrides: {1: false},
          ),
        );
        expect(
          partialWarmupIncluded.effectiveWarmupGateSec,
          inInclusiveRange(120.0, 220.0),
        );

        // Single 5-min Active lap -> short window (< 600 s steady active)
        final singleActive = analyzer.analyzePrepared(
          prepared,
          defaultProfile,
          filterState: const LapFilterState(
            selectedPhases: {PhaseFilterGroup.active},
            lapInclusionOverrides: {4: false, 6: false},
          ),
        );
        expect(singleActive.isShortDecouplingWindow, isTrue);
      });

      test('AppController preserves manual SessionRunType override & filter state across profile/locale changes', () async {
        final controller = AppController(storage: InMemoryStorageAdapter());
        await controller.profileRepo.initialize();

        controller.ingestAndAnalyzeBytes(
          thresholdZipBytes,
          '25271317917.zip',
          sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
        );

        expect(controller.filterState.selectedPhases, equals({PhaseFilterGroup.active}));
        expect(controller.isFilterPanelExpanded, isTrue);
        expect(controller.activeRunType, equals(SessionRunType.tempoThreshold));

        // Manual RunType override survives filter mutations
        controller.setManualRunType(SessionRunType.intervalSpeed);
        expect(controller.isRunTypeManualOverride, isTrue);
        expect(controller.activeRunType, equals(SessionRunType.intervalSpeed));

        controller.selectAllLaps();
        expect(controller.analyzedActivity!.isFiltered, isFalse);
        expect(controller.isRunTypeManualOverride, isTrue);
        expect(controller.activeRunType, equals(SessionRunType.intervalSpeed));

        controller.selectActiveOnly();
        expect(controller.filterState.selectedPhases, equals({PhaseFilterGroup.active}));
        expect(controller.isRunTypeManualOverride, isTrue);
        expect(controller.activeRunType, equals(SessionRunType.intervalSpeed));

        // Active filter survives profile edit and locale switch
        final savedFilter = controller.filterState;
        await controller.saveAndActivateProfile(
          controller.activeProfile.copyWith(weightKg: 75.0),
        );
        expect(controller.filterState, equals(savedFilter));
        expect(controller.analyzedActivity!.profile.weightKg, equals(75.0));

        await controller.setLocale(AppLocale.it);
        expect(controller.filterState, equals(savedFilter));
        expect(controller.locale, equals(AppLocale.it));

        // Switching to unstructured 24915433799.zip resets override & shows heuristic suggestion banner
        controller.ingestAndAnalyzeBytes(
          longRunZipBytes,
          '24915433799.zip',
          sampleFixture: SampleFixtureId.longRun24915433799,
        );
        expect(controller.isRunTypeManualOverride, isFalse);
        expect(controller.analyzedActivity!.isFiltered, isFalse);
        expect(controller.showHeuristicSuggestionBanner, isTrue);
        expect(controller.activeRunType, equals(SessionRunType.longRun));

        // Create & Exclude Phase Laps applies heuristic consolidation + excludes Warm-Up
        controller.applyHeuristicPhaseLaps();
        expect(controller.analyzedActivity!.isFiltered, isTrue);
        expect(controller.analyzedActivity!.effectiveWarmupGateSec, equals(0.0));

        // Revert back to FIT Laps and dismiss banner cleanly
        controller.resetToFitLaps();
        expect(controller.analyzedActivity!.isFiltered, isFalse);
        controller.dismissHeuristicSuggestion();
        expect(controller.isHeuristicSuggestionDismissed, isTrue);
        expect(controller.showHeuristicSuggestionBanner, isFalse);
      });

      test('Sprint 1-3 Regression Invariance: Unfiltered 24915433799.zip reproduces exact baseline metrics', () {
        final raw = ingestor.ingestBytes(longRunZipBytes, fileName: '24915433799.zip');
        final analyzed = analyzer.analyze(raw, defaultProfile);

        expect(analyzed.isFiltered, isFalse);
        expect(analyzed.sessionRunType, equals(SessionRunType.longRun));
        expect(analyzed.autoDetectedRunType, equals(SessionRunType.longRun));
        expect(analyzed.effectiveWarmupGateSec, equals(600.0));
        expect(analyzed.isWorkBoutDecoupling, isFalse);
        expect(analyzed.t1StartFrac, equals(0.10));
        expect(analyzed.t1EndFrac, equals(0.35));
        expect(analyzed.t3StartFrac, equals(0.70));
        expect(analyzed.t3EndFrac, equals(0.95));

        expect(analyzed.avgPaceSecPerKm, closeTo(313.4, 0.5));
        expect(analyzed.avgHeartRateBpm!, closeTo(153.6, 0.2));
        expect(analyzed.legStiffnessKNm!, closeTo(10.81, 0.1));
        expect(analyzed.aerobicDecouplingPaHrPercent!, closeTo(4.20, 0.1));
        expect(analyzed.biomechanicalFatigueDriftIndex!, closeTo(0.9, 0.3));
        expect(analyzed.healthScores.overallScore, inInclusiveRange(83, 90));
      });
    });
  });
}
