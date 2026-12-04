import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/activity_trim.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/trim_detector_service.dart';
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
  group('Sprint 4 (TASK-16/17/18): Activity Trimming, Auto Detection & Real-Lap Alignment', () {
    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    const trimDetector = TrimDetectorService();
    final defaultProfile = RunnerProfile.defaultReferenceProfile();

    late Uint8List thresholdZipBytes;
    late Uint8List longRunZipBytes;

    setUpAll(() {
      thresholdZipBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      longRunZipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    });

    group('1. Explicit FIT Auto-Trim (25271317917.zip) & Modality-Agnostic Counter-Tests', () {
      test('Explicit FIT detector auto-trims 25271317917.zip (excludes WU Lap 1 + CD Laps 9-10)', () {
        final raw = ingestor.ingestBytes(thresholdZipBytes, fileName: '25271317917.zip');
        final prepared = analyzer.prepare(raw);
        final det = prepared.trimDetection;

        expect(det.recommendedInitialMode, equals(TrimMode.autoExplicitFit));
        expect(det.hasExplicitFitTrim, isTrue);
        expect(det.hasExplicitWarmup, isTrue);
        expect(det.hasExplicitCooldown, isTrue);
        expect(det.confidence, equals(TrimConfidence.high));
        expect(det.workoutName, equals('4x1600m Threshold'));
        expect(det.workoutTargetModality, equals(WorkoutTargetModality.pace));

        final exp = det.explicitFitRange!;
        expect(exp.startDistanceM, closeTo(1913.5, 25.0));
        expect(exp.endDistanceM, closeTo(9821.0, 25.0));
        expect(exp.trimmedDistanceM, closeTo(7907.5, 40.0));
        expect(exp.coreFraction, closeTo(0.654, 0.02));

        // Downstream trimmed analysis
        final analyzed = analyzer.analyzePrepared(
          prepared,
          defaultProfile,
          trimRange: exp,
          trimMode: TrimMode.autoExplicitFit,
        );

        expect(analyzed.isTrimmed, isTrue);
        expect(analyzed.trimMode, equals(TrimMode.autoExplicitFit));
        expect(analyzed.samples.first.distanceM, closeTo(0.0, 5.0));
        expect(analyzed.samples.first.elapsedSec, closeTo(0.0, 2.0));
        expect(analyzed.totalDistanceM, closeTo(7907.5, 40.0));

        // Real laps 2..8 preserved with immutable identities & shifted coordinates
        expect(analyzed.garminLaps.length, equals(7));
        expect(
          analyzed.garminLaps.map((l) => l.originalLapIndex).toList(),
          equals([2, 3, 4, 5, 6, 7, 8]),
        );
        expect(
          analyzed.garminLaps.map((l) => l.name).toList(),
          equals(['Lap 2', 'Lap 3', 'Lap 4', 'Lap 5', 'Lap 6', 'Lap 7', 'Lap 8']),
        );
        expect(analyzed.garminLaps.first.startDistanceM, closeTo(0.0, 1.0));
        expect(analyzed.garminLaps.last.endDistanceM, closeTo(exp.trimmedDistanceM, 2.0));
        expect(analyzed.garminLaps.every((l) => !l.isPartial), isTrue);
        expect(analyzed.garminLaps[0].lapPhase, equals(LapPhase.active));
        expect(analyzed.garminLaps[1].lapPhase, equals(LapPhase.rest));

        // Adaptive gate & Work-Bout Pa:Hr & T1/T3 re-anchoring
        expect(analyzed.effectiveWarmupGateSec, equals(0.0));
        expect(analyzed.isWorkBoutDecoupling, isTrue);
        expect(analyzed.isShortDecouplingWindow, isFalse);
        expect(analyzed.t1StartFrac, equals(0.0));
        expect(analyzed.t1EndFrac, equals(0.33));
        expect(analyzed.t3StartFrac, equals(0.67));
        expect(analyzed.t3EndFrac, equals(1.0));

        // Structured RunTypeDetector rules 0A/0B
        expect(analyzed.autoDetectedRunType, equals(SessionRunType.tempoThreshold));

        // Counter-check: slower threshold profile (5:00/km) classifies exact same workout as intervalSpeed
        final slowerProfile = defaultProfile.copyWith(id: 'slow', thresholdPaceSecPerKm: 300.0);
        final analyzedSlower = analyzer.analyzePrepared(
          prepared,
          slowerProfile,
          trimRange: exp,
          trimMode: TrimMode.autoExplicitFit,
        );
        expect(analyzedSlower.autoDetectedRunType, equals(SessionRunType.intervalSpeed));
      });

      test('Counter-Test: HR-targeted structured workout (target_type = 1) auto-trims identically', () {
        final start = DateTime.utc(2026, 12, 2, 8, 0, 0);
        final raw = _buildSyntheticRun(
          durationSec: 2100,
          speedAt: (t) => (t < 600 || t >= 1500) ? 2.8 : 3.7,
          hrAt: (t) => (t < 600) ? 132.0 : (t >= 1500 ? 135.0 : 162.0),
          workout: const RawWorkout(name: 'HR Cruise Test', sport: 1, numValidSteps: 4),
          workoutSteps: const [
            RawWorkoutStep(messageIndex: 0, targetType: 2, intensity: 2), // WU open
            RawWorkoutStep(messageIndex: 1, targetType: 1, intensity: 0), // Active HR target
            RawWorkoutStep(messageIndex: 2, targetType: 1, intensity: 1), // Rest HR target
            RawWorkoutStep(messageIndex: 3, targetType: 2, intensity: 3), // CD open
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

        final prepared = analyzer.prepare(raw);
        final det = prepared.trimDetection;

        expect(det.workoutTargetModality, equals(WorkoutTargetModality.heartRate));
        expect(det.recommendedInitialMode, equals(TrimMode.autoExplicitFit));
        expect(det.hasExplicitWarmup, isTrue);
        expect(det.hasExplicitCooldown, isTrue);

        final analyzed = analyzer.analyzePrepared(
          prepared,
          defaultProfile,
          trimRange: det.explicitFitRange,
          trimMode: TrimMode.autoExplicitFit,
        );
        expect(analyzed.garminLaps.map((l) => l.originalLapIndex), equals([2, 3, 4]));
      });

      test('Counter-Test: Post-cooldown doorstep trailing micro-lap is absorbed, while large active trailing lap is kept', () {
        final start = DateTime.utc(2026, 12, 2, 8, 0, 0);
        final rawWithMicro = _buildSyntheticRun(
          durationSec: 1600,
          speedAt: (t) => 3.4,
          hrAt: (t) => 150.0,
          laps: [
            RawLap(
              lapIndex: 1,
              messageIndex: 0,
              startTime: start,
              endTime: start.add(const Duration(seconds: 300)),
              totalElapsedTimeSec: 300.0,
              totalDistanceM: 1020.0,
              intensity: 2, // warmup
            ),
            RawLap(
              lapIndex: 2,
              messageIndex: 1,
              startTime: start.add(const Duration(seconds: 300)),
              endTime: start.add(const Duration(seconds: 900)),
              totalElapsedTimeSec: 600.0,
              totalDistanceM: 2040.0,
              intensity: 0, // active core
            ),
            RawLap(
              lapIndex: 3,
              messageIndex: 2,
              startTime: start.add(const Duration(seconds: 900)),
              endTime: start.add(const Duration(seconds: 1500)),
              totalElapsedTimeSec: 600.0,
              totalDistanceM: 2040.0,
              intensity: 3, // cooldown
            ),
            RawLap(
              lapIndex: 4,
              messageIndex: 3,
              startTime: start.add(const Duration(seconds: 1500)),
              endTime: start.add(const Duration(seconds: 1600)),
              totalElapsedTimeSec: 100.0, // < 180s
              totalDistanceM: 340.0, // < 500m
              intensity: 5, // neutral default interval intensity
              lapTrigger: 7, // session_end
              wktStepIndex: null,
            ),
          ],
        );

        final prepMicro = analyzer.prepare(rawWithMicro);
        expect(prepMicro.trimDetection.recommendedInitialMode, equals(TrimMode.autoExplicitFit));
        expect(prepMicro.trimDetection.hasExplicitCooldown, isTrue);
        // Should end right at start of Lap 3 (~3060m), absorbing BOTH Lap 3 and Lap 4
        expect(prepMicro.trimDetection.explicitFitRange!.endDistanceM, closeTo(3060.0, 20.0));

        // Negative counter-test: if final lap is explicit active (intensity == 0), do NOT absorb as cooldown!
        final rawActiveEnd = _buildSyntheticRun(
          durationSec: 1600,
          speedAt: (t) => 3.4,
          hrAt: (t) => 150.0,
          laps: [
            rawWithMicro.laps[0],
            rawWithMicro.laps[1],
            rawWithMicro.laps[2],
            RawLap(
              lapIndex: 4,
              messageIndex: 3,
              startTime: start.add(const Duration(seconds: 1500)),
              endTime: start.add(const Duration(seconds: 1600)),
              totalElapsedTimeSec: 100.0,
              totalDistanceM: 340.0,
              intensity: 0, // explicit active
              lapTrigger: 7,
              wktStepIndex: null,
            ),
          ],
        );
        final prepActiveEnd = analyzer.prepare(rawActiveEnd);
        expect(prepActiveEnd.trimDetection.hasExplicitCooldown, isFalse);
      });

      test('Counter-Test: Core-block safety guardrail rejects all-warmup or zero-core files and never treats auto-1km intensity=5 as warmup', () {
        final start = DateTime.utc(2026, 12, 2, 8, 0, 0);
        // All-warmup malformed file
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
        final prepAllWu = analyzer.prepare(allWarmup);
        expect(prepAllWu.trimDetection.hasExplicitFitTrim, isFalse);
        expect(prepAllWu.trimDetection.recommendedInitialMode, equals(TrimMode.untrimmed));

        // Garmin auto-1km laps (intensity == 5) must NOT trigger explicit FIT trim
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
        final prepAutoInt = analyzer.prepare(autoInterval);
        expect(prepAutoInt.trimDetection.hasExplicitFitTrim, isFalse);
      });
    });

    group('2. Dual-Signal Heuristic Estimator & Anti-Fatigue Guard', () {
      test('24915433799.zip suggests leading warm-up (high confidence) and Anti-Fatigue Guard rejects Laps 28-29', () {
        final raw = ingestor.ingestBytes(longRunZipBytes, fileName: '24915433799.zip');
        final prepared = analyzer.prepare(raw);
        final det = prepared.trimDetection;

        expect(det.hasExplicitFitTrim, isFalse);
        expect(det.recommendedInitialMode, equals(TrimMode.suggestedHeuristic));
        expect(det.hasHeuristicSuggestion, isTrue);
        expect(det.hasHeuristicWarmup, isTrue);
        expect(det.hasHeuristicCooldown, isFalse);
        expect(det.antiFatigueGuardTriggered, isTrue);
        expect(det.confidence, equals(TrimConfidence.high));
        expect(det.startReason, equals(TrimReason.coupledPaceAndHr));
        expect(det.heuristicRange!.startDistanceM, inInclusiveRange(900.0, 2000.0));
        expect(det.heuristicRange!.excludedEndDistanceM, closeTo(0.0, 1.0));
      });

      test('Counter-Test: Anti-Fatigue Guard strictly rejects late-run pace fade with elevated HR', () {
        // 30-min steady run (3.5 m/s, HR 152) followed by 4-min fatigue fade (3.10 m/s = -11%, HR 160 = +8 bpm above late core)
        final raw = _buildSyntheticRun(
          durationSec: 2040,
          speedAt: (t) => t < 1800 ? 3.50 : 3.10,
          hrAt: (t) => t < 1800 ? 152.0 : 160.0,
        );
        final prepared = analyzer.prepare(raw);
        final det = prepared.trimDetection;

        expect(det.hasHeuristicCooldown, isFalse);
        expect(det.antiFatigueGuardTriggered, isTrue);
      });

      test('Positive Dual-Signal Test: Genuine HR-dropping cool-down and warm-up are both detected', () {
        // 4 min easy warm-up (2.9 m/s, HR 128) -> 22 min steady core (3.6 m/s, HR 156) -> 4 min genuine cool-down (2.8 m/s, HR 132)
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
        final det = prepared.trimDetection;

        expect(det.recommendedInitialMode, equals(TrimMode.suggestedHeuristic));
        expect(det.hasHeuristicWarmup, isTrue);
        expect(det.hasHeuristicCooldown, isTrue);
        expect(det.confidence, equals(TrimConfidence.high));
        expect(det.heuristicRange!.startDistanceM, inInclusiveRange(600.0, 800.0));
        expect(det.heuristicRange!.excludedEndDistanceM, inInclusiveRange(550.0, 800.0));
      });

      test('Counter-Test: Kinematic-only fallback operates when HR is absent (low confidence) and short runs (<20min) yield no suggestion', () {
        final rawNoHr = _buildSyntheticRun(
          durationSec: 1800,
          speedAt: (t) {
            if (t < 240) return 2.90; // -19%
            if (t >= 1560) return 2.85; // -21%
            return 3.60;
          },
          hrAt: (_) => null,
        );
        final prepNoHr = analyzer.prepare(rawNoHr);
        expect(prepNoHr.trimDetection.recommendedInitialMode, equals(TrimMode.suggestedHeuristic));
        expect(prepNoHr.trimDetection.confidence, equals(TrimConfidence.low));
        expect(prepNoHr.trimDetection.startReason, equals(TrimReason.kinematicFallback));
        expect(prepNoHr.trimDetection.endReason, equals(TrimReason.kinematicFallback));

        // Short run < 1200s -> no suggestion
        final shortRun = _buildSyntheticRun(
          durationSec: 900,
          speedAt: (t) => t < 200 ? 2.6 : 3.6,
          hrAt: (t) => t < 200 ? 120.0 : 158.0,
        );
        final prepShort = analyzer.prepare(shortRun);
        expect(prepShort.trimDetection.hasHeuristicSuggestion, isFalse);
        expect(prepShort.trimDetection.recommendedInitialMode, equals(TrimMode.untrimmed));
      });
    });

    group('3. Strict Real-Lap Alignment, Mid-Lap Partial-Lap & 18-Column Recalculation', () {
      test('Counter-Test: Lap 5 at 5.00-6.00 km keeps immutable "Lap 5" identity and shifts to 2.00-3.00 km after 3.00 km trim', () {
        // 7 km run at steady 3.5 m/s (~2000s total), laps: Lap 1 [0-2km], Lap 2 [2-3km], Lap 3 [3-4km], Lap 4 [4-5km], Lap 5 [5-6km], Lap 6 [6-7km]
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

        final prepared = analyzer.prepare(raw);
        // Trim 3.002 km (within 5.0 m tolerance of 3.000 km boundary!)
        final trim3Km = trimDetector.projectRangeFromDistance(
          fullCleaned: prepared.fullCleanedRecords,
          startDistanceM: 3002.0,
          endDistanceM: prepared.fullRange.rawTotalDistanceM,
        );
        final analyzed = analyzer.analyzePrepared(
          prepared,
          defaultProfile,
          trimRange: trim3Km,
          trimMode: TrimMode.manual,
        );

        // Laps 1 & 2 completely excluded; Laps 3, 4, 5, 6 preserved with immutable names
        expect(
          analyzed.garminLaps.map((l) => l.name).toList(),
          equals(['Lap 3', 'Lap 4', 'Lap 5', 'Lap 6']),
        );

        final lap5 = analyzed.garminLaps.firstWhere((l) => l.originalLapIndex == 5);
        expect(lap5.name, equals('Lap 5'));
        expect(lap5.startDistanceM, closeTo(1998.0, 10.0));
        expect(lap5.endDistanceM, closeTo(2998.0, 10.0));
        expect(lap5.distanceM, closeTo(1000.0, 5.0));

        // 5.0 m GPS tolerance ensures Lap 3 (trimmed by 2.0 m <= 5.0 m) is NOT falsely flagged Partial
        final lap3 = analyzed.garminLaps.firstWhere((l) => l.originalLapIndex == 3);
        expect(lap3.isPartial, isFalse);
      });

      test('Counter-Test: Mid-lap cut (3.40-5.60 km) flags Partial start/end and recalculates all 18 columns strictly from in-range active samples', () {
        // Construct 7 km run @ 1 Hz with exact 4.0 m/s or distinct per-segment speeds so we know exact raw distances:
        // Use t=0..1750s with constant 4.0 m/s -> 7000 m, EXCEPT make [3000..3400m] slow/heavy and [3400..4000m] fast/crisp!
        // At 4.0 m/s, 1s = 4.0m. Let's make [0..3000m] = 750s @ 4.0m/s,
        // [3000..3400m] = 144s @ 2.778m/s (6:00/km, HR 125, cad 156, gct 300, pwr 240, vo 96),
        // [3400..4000m] = 150s @ 4.000m/s (4:10/km, HR 174, cad 190, gct 218, pwr 420, vo 72),
        // [4000..7000m] = 750s @ 4.000m/s (4:10/km, HR 170, cad 186, gct 225, pwr 400, vo 74).
        const totalSec = 750 + 144 + 150 + 750; // 1794s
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
        final midTrim = trimDetector.projectRangeFromDistance(
          fullCleaned: prepared.fullCleanedRecords,
          startDistanceM: 3400.0,
          endDistanceM: 5600.0,
        );
        final analyzed = analyzer.analyzePrepared(
          prepared,
          defaultProfile,
          trimRange: midTrim,
          trimMode: TrimMode.manual,
        );

        // Expect Laps 4, 5, 6 preserved
        expect(analyzed.garminLaps.map((l) => l.name), equals(['Lap 4', 'Lap 5', 'Lap 6']));

        final lap4 = analyzed.garminLaps[0];
        expect(lap4.originalLapIndex, equals(4));
        expect(lap4.isPartialStart, isTrue);
        expect(lap4.isPartialEnd, isFalse);
        expect(lap4.isPartial, isTrue);
        expect(lap4.startDistanceM, closeTo(0.0, 2.0));
        expect(lap4.endDistanceM, closeTo(600.0, 5.0));
        expect(lap4.distanceM, closeTo(600.0, 5.0));
        expect(lap4.originalDistanceM, closeTo(1000.0, 5.0));

        // Strict in-range 18-column recalculation (must match [3400..4000] fast segment, NOT 3000..3400 or raw summary!)
        expect(lap4.avgSpeedMs, closeTo(4.00, 0.08));
        expect(lap4.avgPaceSecPerKm, closeTo(250.0, 5.0));
        expect(lap4.avgGapPaceSecPerKm, closeTo(250.0, 5.0));
        expect(lap4.avgGradePercent, closeTo(0.0, 0.2));
        expect(lap4.avgHeartRateBpm!, closeTo(174.0, 1.5));
        expect(lap4.avgPowerWatts!, closeTo(420.0, 5.0));
        expect(lap4.avgRunningEffectiveness!, isNotNull);
        expect(lap4.avgCadenceSpm!, closeTo(190.0, 1.5));
        expect(lap4.avgStepLengthM!, closeTo((60.0 * 4.0 / 190.0), 0.03));
        expect(lap4.avgStanceTimeMs!, closeTo(218.0, 2.0));
        expect(lap4.avgFlightTimeMs!, closeTo((60000.0 / 190.0) - 218.0, 3.0));
        expect(lap4.avgStepDutyFactorPercent!, isNotNull);
        expect(lap4.avgVerticalOscillationCm!, closeTo(7.2, 0.2));
        expect(lap4.avgVerticalRatioPercent!, isNotNull);
        expect(lap4.avgStanceTimeBalancePercent!, closeTo(50.0, 0.2));
        expect(lap4.avgLegStiffnessKNm, isNotNull);
        expect(lap4.avgOverstridingRiskIndex, isNotNull);

        final lap5 = analyzed.garminLaps[1];
        expect(lap5.isPartial, isFalse);
        expect(lap5.startDistanceM, closeTo(600.0, 5.0));
        expect(lap5.endDistanceM, closeTo(1600.0, 5.0));

        final lap6 = analyzed.garminLaps[2];
        expect(lap6.isPartialStart, isFalse);
        expect(lap6.isPartialEnd, isTrue);
        expect(lap6.isPartial, isTrue);
        expect(lap6.startDistanceM, closeTo(1600.0, 5.0));
        expect(lap6.endDistanceM, closeTo(2200.0, 5.0));
        expect(lap6.distanceM, closeTo(600.0, 5.0));

        // Auto 1 km splits re-zero from 0.00 km (2.20 km -> 3 splits: 1 km, 2 km, 3 km [0.20 km])
        expect(analyzed.autoKmSplits.length, equals(3));
        expect(analyzed.autoKmSplits.first.startDistanceM, closeTo(0.0, 6.0));
        expect(analyzed.autoKmSplits.last.distanceM, greaterThan(150.0));
      });

      test('Counter-Test: projectRangeFromDistance enforces 200 m minimum core width and Auto 1 km splits drop trailing micro-slivers', () {
        // 1015 m run -> 1 km split + 15 m (~5 samples) micro-sliver that MUST be dropped
        final rawSliver = _buildSyntheticRun(
          durationSec: 340,
          speedAt: (_) => 3.0, // 339 * 3.0 = 1017 m
          hrAt: (_) => 145.0,
        );
        final prepSliver = analyzer.prepare(rawSliver);
        final analyzedSliver = analyzer.analyzePrepared(prepSliver, defaultProfile);
        expect(analyzedSliver.autoKmSplits.length, equals(1));
        expect(analyzedSliver.autoKmSplits.first.name, equals('1 km'));

        // Minimum core width clamp: requesting 50 m range clamps cleanly to 200 m minimum
        final clamped = trimDetector.projectRangeFromDistance(
          fullCleaned: prepSliver.fullCleanedRecords,
          startDistanceM: 400.0,
          endDistanceM: 450.0,
        );
        expect(clamped.trimmedDistanceM, closeTo(200.0, 1e-6));
      });
    });

    group('4. Adaptive Gate, Work-Bout Pa:Hr, AppController Reactivity & Sprint 1-3 Regression Invariance', () {
      test('Adaptive Gate branches + Short Window qualifier + Work-Bout Pa:Hr excluding rest jog HR drops', () {
        // Build structured interval session: 10-min warmup -> 3x (5 min active @ 4.0m/s + 3 min rest @ 2.5m/s where HR plunges to 112 bpm)
        final start = DateTime.utc(2026, 12, 2, 8, 0, 0);
        // Segments:
        // [0..600s]: WU @ 2.8m/s (1680m), HR=130
        // [600..900s]: Active 1 @ 4.0m/s (1200m), HR=160
        // [900..1080s]: Rest 1 @ 2.5m/s (450m), HR=115
        // [1080..1380s]: Active 2 @ 4.0m/s (1200m), HR=160
        // [1380..1560s]: Rest 2 @ 2.5m/s (450m), HR=115
        // [1560..1860s]: Active 3 @ 4.0m/s (1200m), HR=166 (drift in final active bout)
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
        final exp = prepared.trimDetection.explicitFitRange!;
        final autoTrimmed = analyzer.analyzePrepared(
          prepared,
          defaultProfile,
          trimRange: exp,
          trimMode: TrimMode.autoExplicitFit,
        );

        expect(autoTrimmed.effectiveWarmupGateSec, equals(0.0));
        expect(autoTrimmed.isWorkBoutDecoupling, isTrue);
        expect(autoTrimmed.isShortDecouplingWindow, isFalse);
        // Work bouts alone: H1 HR ~ 160, H2 HR ~ 163 => mild positive decoupling (~1.8%..3.5%), NOT negative/corrupted by 115 bpm rest!
        expect(autoTrimmed.aerobicDecouplingPaHrPercent, isNotNull);
        expect(autoTrimmed.aerobicDecouplingPaHrPercent!, greaterThan(0.0));
        expect(autoTrimmed.aerobicDecouplingPaHrPercent!, lessThan(5.0));

        // Manual partial start trim (300s from start -> G_base ~ 279s, so G_eff = 0.0; try 120s start trim -> G_eff ~ 159s)
        final partialStartTrim = trimDetector.projectRangeFromDistance(
          fullCleaned: prepared.fullCleanedRecords,
          startDistanceM: 336.0, // ~120s
          endDistanceM: prepared.fullRange.rawTotalDistanceM,
        );
        final manualPartial = analyzer.analyzePrepared(
          prepared,
          defaultProfile,
          trimRange: partialStartTrim,
          trimMode: TrimMode.manual,
        );
        expect(manualPartial.effectiveWarmupGateSec, inInclusiveRange(120.0, 200.0));

        // Short window (< 600s post-gate) sets isShortDecouplingWindow = true
        final shortTrim = trimDetector.projectRangeFromDistance(
          fullCleaned: prepared.fullCleanedRecords,
          startDistanceM: 1680.0,
          endDistanceM: 2880.0, // only ~300s core
        );
        final shortAnalyzed = analyzer.analyzePrepared(
          prepared,
          defaultProfile,
          trimRange: shortTrim,
          trimMode: TrimMode.manual,
        );
        expect(shortAnalyzed.isShortDecouplingWindow, isTrue);
      });

      test('AppController preserves manual SessionRunType override across trim edits & preserves trim across profile/locale changes', () async {
        final controller = AppController(storage: InMemoryStorageAdapter());
        await controller.profileRepo.initialize();

        // 1. Ingest structured 25271317917.zip -> auto-applies explicit FIT trim
        controller.ingestAndAnalyzeBytes(
          thresholdZipBytes,
          '25271317917.zip',
          sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
        );

        expect(controller.trimMode, equals(TrimMode.autoExplicitFit));
        expect(controller.isTrimPanelExpanded, isTrue);
        expect(controller.activeRunType, equals(SessionRunType.tempoThreshold));

        // 2. Manual RunType override survives resetTrimToFull, setManualTrimRange, and reapplyExplicitFitTrim
        controller.setManualRunType(SessionRunType.intervalSpeed);
        expect(controller.isRunTypeManualOverride, isTrue);
        expect(controller.activeRunType, equals(SessionRunType.intervalSpeed));

        controller.resetTrimToFull();
        expect(controller.trimMode, equals(TrimMode.untrimmed));
        expect(controller.isRunTypeManualOverride, isTrue);
        expect(controller.activeRunType, equals(SessionRunType.intervalSpeed));

        controller.setManualTrimRange(2000.0, 9000.0);
        expect(controller.trimMode, equals(TrimMode.manual));
        expect(controller.isRunTypeManualOverride, isTrue);
        expect(controller.activeRunType, equals(SessionRunType.intervalSpeed));

        controller.reapplyExplicitFitTrim();
        expect(controller.trimMode, equals(TrimMode.autoExplicitFit));
        expect(controller.isRunTypeManualOverride, isTrue);
        expect(controller.activeRunType, equals(SessionRunType.intervalSpeed));

        // 3. Active trim survives profile edit and locale switch
        final savedTrim = controller.activeTrimRange!;
        await controller.saveAndActivateProfile(
          controller.activeProfile.copyWith(weightKg: 75.0),
        );
        expect(controller.activeTrimRange, equals(savedTrim));
        expect(controller.trimMode, equals(TrimMode.autoExplicitFit));
        expect(controller.analyzedActivity!.profile.weightKg, equals(75.0));

        await controller.setLocale(AppLocale.it);
        expect(controller.activeTrimRange, equals(savedTrim));
        expect(controller.trimMode, equals(TrimMode.autoExplicitFit));
        expect(controller.locale, equals(AppLocale.it));

        // 4. Switching to unstructured 24915433799.zip resets override & sets suggestedHeuristic untrimmed
        controller.ingestAndAnalyzeBytes(
          longRunZipBytes,
          '24915433799.zip',
          sampleFixture: SampleFixtureId.longRun24915433799,
        );
        expect(controller.isRunTypeManualOverride, isFalse);
        expect(controller.trimMode, equals(TrimMode.suggestedHeuristic));
        expect(controller.analyzedActivity!.isTrimmed, isFalse);
        expect(controller.activeRunType, equals(SessionRunType.longRun));

        // Applying suggestion transitions to appliedHeuristic and trims start
        controller.applySuggestedTrim();
        expect(controller.trimMode, equals(TrimMode.appliedHeuristic));
        expect(controller.analyzedActivity!.isTrimmed, isTrue);

        // Resetting & dismissing transitions to untrimmed
        controller.resetTrimToFull();
        expect(controller.trimMode, equals(TrimMode.suggestedHeuristic));
        controller.dismissTrimSuggestion();
        expect(controller.trimMode, equals(TrimMode.untrimmed));
        expect(controller.isTrimSuggestionDismissed, isTrue);
      });

      test('Sprint 1-3 Regression Invariance: Untrimmed 24915433799.zip reproduces exact baseline metrics', () {
        final raw = ingestor.ingestBytes(longRunZipBytes, fileName: '24915433799.zip');
        final analyzed = analyzer.analyze(raw, defaultProfile);

        expect(analyzed.isTrimmed, isFalse);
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
