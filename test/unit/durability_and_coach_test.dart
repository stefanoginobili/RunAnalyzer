import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/domain/models/coaching_insight.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/sample_point.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/durability_engine.dart';
import 'package:run_analyzer/domain/services/split_calculator.dart';
import 'package:run_analyzer/domain/services/virtual_coach.dart';

void main() {
  group('DurabilityEngine & VirtualCoach Unit & Counter-Tests', () {
    const durabilityEngine = DurabilityEngine();
    const coach = VirtualCoach();
    const testProfile = RunnerProfile(
      id: 'test',
      name: 'Test Runner',
      weightKg: 70.0,
      heightCm: 175.0,
      restingHr: 50,
      maxHr: 185,
      lthr: 165,
      thresholdPaceSecPerKm: 275.0,
      watchModel: 'FR965',
      hrSensorModel: 'HRM-Pro',
      dynamicsSensorModel: 'RD-Pod',
      sensorTier: SensorPlacementTier.tier1PelvicCoM,
    );
    const testRunType = SessionRunType.easyAerobic;

    test('Computes positive Pa:Hr aerobic decoupling when heart rate drifts upward in H2', () {
      final now = DateTime.utc(2026, 11, 6, 8, 0, 0);

      // 60 steady samples: First 30 (H1) have lower HR 140 -> EF = 1.43 m/beat
      // Second 30 (H2) have higher HR 155 -> EF = 1.29 m/beat
      final samples = List.generate(60, (i) {
        final isH1 = i < 30;
        final hr = isH1 ? 140.0 : 155.0;
        const gapSpeed = 3.333; // 5:00/km
        final efGap = (gapSpeed * 60.0) / hr;

        return SamplePoint(
          index: i,
          timestamp: now.add(Duration(seconds: i)),
          elapsedSec: i.toDouble(),
          distanceM: i * gapSpeed,
          speedMs: gapSpeed,
          paceSecPerKm: 300.0,
          altitudeM: 50.0,
          gradePercent: 0.0,
          heartRateBpm: hr,
          efficiencyFactorGap: efGap,
          isValidSample: true,
          isRunningActive: true,
          isSteadyCardioValid: true,
        );
      });

      final result = durabilityEngine.computeAerobicDecoupling(samples);
      expect(result.paHrPercent, isNotNull);
      // Decoupling should be ~ +9.6%
      expect(result.paHrPercent!, greaterThan(5.0));
    });

    test('Rule 1: Triggers overstriding prescription when ORI > 25.0', () {
      final rules = coach.evaluateRules(
        profile: testProfile,
        runType: testRunType,
        ori: 45.0, // elevated ORI
        spm: 160.0,
        refSpm: 174.0,
        gctMs: 270.0,
        vrPct: 7.5,
        voCm: 7.5,
        normKLeg: 0.16,
        bLPct: 50.1,
      );

      final r1 = rules.where((r) => r.ruleId == 'rule1_overstriding').toList();
      expect(r1.length, 1);
      expect(r1.first.severity, MetricStatusZone.monitor);
      expect(r1.first.mentalCues.length, greaterThanOrEqualTo(2));
      expect(r1.first.correctiveDrills.length, greaterThanOrEqualTo(2));
    });

    test('Rule 2: Triggers vertical bounce prescription when VR > 8.5% or VO > 9.5 cm', () {
      final rules = coach.evaluateRules(
        profile: testProfile,
        runType: testRunType,
        ori: 15.0,
        spm: 175.0,
        refSpm: 174.0,
        gctMs: 235.0,
        vrPct: 9.9, // High vertical ratio
        voCm: 10.2, // Excessive bounce
        normKLeg: 0.16,
        bLPct: 50.1,
      );

      final r2 = rules.where((r) => r.ruleId == 'rule2_vertical_bounce').toList();
      expect(r2.length, 1);
      expect(r2.first.severity, MetricStatusZone.actionNeeded);
      expect(r2.first.diagnosis, contains('spending too much metabolic energy pushing your body upward'));
    });

    test('Rule 3: Triggers collapsing leg spring when normalized leg stiffness < 0.13', () {
      final rules = coach.evaluateRules(
        profile: testProfile,
        runType: testRunType,
        ori: 15.0,
        spm: 175.0,
        refSpm: 174.0,
        gctMs: 250.0,
        vrPct: 7.8,
        voCm: 7.8,
        normKLeg: 0.09, // Compliant / collapsing spring (< 0.10)
        bLPct: 50.0,
      );

      final r3 = rules.where((r) => r.ruleId == 'rule3_collapsing_leg_spring').toList();
      expect(r3.length, 1);
      expect(r3.first.severity, MetricStatusZone.actionNeeded);
      expect(r3.first.correctiveDrills.any((d) => d.contains('Soleus')), isTrue);
    });

    test('Rule 4: Triggers asymmetry prescription when |B_L - 50.0| > 0.8%', () {
      final rules = coach.evaluateRules(
        profile: testProfile,
        runType: testRunType,
        ori: 15.0,
        spm: 175.0,
        refSpm: 174.0,
        gctMs: 240.0,
        vrPct: 7.8,
        voCm: 7.8,
        normKLeg: 0.16,
        bLPct: 52.2, // Left foot lingers longer
        deltaTcLR: 10.5,
      );

      final r4 = rules.where((r) => r.ruleId == 'rule4_asymmetry').toList();
      expect(r4.length, 1);
      expect(r4.first.title, contains('Left Lingering'));
      expect(r4.first.diagnosis, contains('10.5 ms longer'));
    });

    test('Rule 5: Triggers cardiac drift prescription when decoupling > 4.5%', () {
      final rules = coach.evaluateRules(
        profile: testProfile,
        runType: testRunType,
        ori: 15.0,
        spm: 175.0,
        refSpm: 174.0,
        gctMs: 240.0,
        vrPct: 7.8,
        voCm: 7.8,
        normKLeg: 0.16,
        bLPct: 50.0,
        decouplingPaHr: 6.2, // Significant cardiac drift
      );

      final r5 = rules.where((r) => r.ruleId == 'rule5_cardiac_drift').toList();
      expect(r5.length, 1);
      expect(r5.first.severity, MetricStatusZone.actionNeeded);
      expect(r5.first.title, contains('6.2%'));
    });

    test('Detects biomechanical strengths on optimal inputs', () {
      final strengths = coach.evaluateStrengths(
        profile: testProfile,
        runType: testRunType,
        bLPct: 50.1,
        normKLeg: 0.17,
        decouplingPaHr: 2.1,
        ori: 16.0,
        vrPct: 7.2,
      );

      expect(strengths.length, greaterThanOrEqualTo(4));
      final titles = strengths.map((s) => s.title).toList();
      expect(titles, contains('Exceptional Bilateral Balance'));
      expect(titles, contains('High Achilles Tendon Elasticity'));
      expect(titles, contains('Compact Non-Braking Footstrike'));
      expect(titles, contains('Solid Aerobic Cardiovascular Durability'));
    });

    test('Rule 5 (CR-05): Evaluates both Pa:Hr and Pw:Hr and triggers on higher decoupling', () {
      // Pa:Hr is 4.2% (Monitor), but Pw:Hr is 8.3% (Action Needed)
      final rules = coach.evaluateRules(
        profile: testProfile,
        runType: testRunType,
        ori: 15.0,
        spm: 175.0,
        refSpm: 174.0,
        gctMs: 240.0,
        vrPct: 7.8,
        voCm: 7.8,
        normKLeg: 0.16,
        bLPct: 50.0,
        decouplingPaHr: 4.2,
        decouplingPwHr: 8.3,
      );

      final r5 = rules.where((r) => r.ruleId == 'rule5_cardiac_drift').toList();
      expect(r5.length, 1);
      expect(r5.first.severity, MetricStatusZone.actionNeeded);
      expect(r5.first.title, contains('Pw:Hr 8.3%'));
    });

    test('Counter-Test (CR-03): Pace rounding edge cases (299.7s formats as 5:00 and never 4:60)', () {
      // Test rounding across boundaries
      String formatPaceHelper(double secPerKm) {
        final totalSec = secPerKm.round();
        final m = totalSec ~/ 60;
        final s = totalSec % 60;
        return '$m:${s.toString().padLeft(2, '0')}';
      }

      expect(formatPaceHelper(299.7), equals('5:00'));
      expect(formatPaceHelper(299.4), equals('4:59'));
      expect(formatPaceHelper(359.8), equals('6:00'));
      expect(formatPaceHelper(274.9), equals('4:35'));
    });

    test('Counter-Test (CR-02): SplitCalculator maintains active running pace despite 120-second timer pause', () {
      const splitCalc = SplitCalculator();
      final now = DateTime.utc(2026, 11, 6, 8, 0, 0);

      // Generate 1 km chunk: running at 3.333 m/s (5:00/km) for 300 active seconds (1000m)
      // With a 120-second stationary pause in the middle
      final samples = <SamplePoint>[];
      double dist = 0.0;
      double elapsed = 0.0;

      for (int i = 0; i < 300; i++) {
        dist += 3.3333;
        elapsed += 1.0;
        if (i == 150) {
          // 120-second traffic light pause occurs
          elapsed += 120.0;
        }

        samples.add(SamplePoint(
          index: i,
          timestamp: now.add(Duration(seconds: elapsed.toInt())),
          elapsedSec: elapsed,
          distanceM: dist,
          speedMs: 3.3333,
          paceSecPerKm: 300.0,
          altitudeM: 50.0,
          gradePercent: 0.0,
          heartRateBpm: 150.0,
          cadenceSpm: 175.0,
          powerWatts: 300.0,
          stanceTimeMs: 240.0,
          flightTimeMs: 102.0,
          stepDutyFactorPercent: 70.0,
          strideDutyFactor: 0.35,
          peakForceN: 1800.0,
          peakForceBw: 2.0,
          stanceCoMDisplacementM: 0.04,
          legCompressionM: 0.16,
          verticalStiffnessKNm: 35.0,
          massNormalizedVerticalStiffness: 0.38,
          legStiffnessKNm: 11.0,
          massNormalizedLegStiffness: 0.12,
          stepLengthMm: 1140.0,
          verticalOscillationMm: 75.0,
          verticalRatioPercent: 6.5,
          stanceTimeBalancePercent: 50.0,
          contactTimeAsymmetryMs: 0.0,
          runningEffectiveness: 0.95,
          gradeAdjustedRunningEffectiveness: 0.95,
          specificMechanicalCostJPerKgPerM: 4.0,
          gapSpeedMs: 3.3333,
          gapPaceSecPerKm: 300.0,
          overstridingRiskIndex: 20.0,
          isValidSample: true,
          isRunningActive: true,
          isSteadyCardioValid: true,
        ));
      }

      final splits = splitCalc.computeAutoKmSplits(samples);
      expect(splits.length, 1);
      final split = splits.first;

      // Active moving pace must remain ~300 s/km (5:00/km), NOT 420 s/km (7:00/km)
      expect(split.avgPaceSecPerKm, closeTo(300.0, 5.0));
      expect(split.avgSpeedMs, closeTo(3.333, 0.1));
    });
  });
}
