import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/services/biomechanics_engine.dart';
import 'package:run_analyzer/domain/services/signal_cleaner.dart';

void main() {
  group('BiomechanicsEngine Pure-Dart Mathematical Verification', () {
    const engine = BiomechanicsEngine();
    final defaultProfile = RunnerProfile.defaultReferenceProfile(); // 91 kg, 172 cm, L0 = 80 cm

    test('Exact verification of Morin (2005) Spring-Mass formulas', () {
      final sampleTime = DateTime.utc(2026, 11, 6, 8, 0, 0);
      const speed = 3.636; // 4:35/km pace (v_LT)
      const spm = 175.0; // Cadence
      const tcMs = 240.0; // Ground contact time in ms
      const voMm = 85.0; // Vertical oscillation 8.5 cm

      final cleaned = CleanedRecordData(
        index: 0,
        timestamp: sampleTime,
        elapsedSec: 100.0,
        distanceM: 363.6,
        speedMs: speed,
        paceSecPerKm: 275.0,
        altitudeM: 50.0,
        gradePercent: 0.0, // flat
        heartRateBpm: 155.0,
        cadenceSpm: spm,
        powerWatts: 340.0,
        verticalOscillationMm: voMm,
        stanceTimeMs: tcMs,
        stanceTimeBalancePercent: 50.4,
        stepLengthMm: 1246.0,
        verticalRatioPercent: null,
        isValidSample: true,
        isRunningActive: true,
        isSteadyCardioValid: true,
      );

      final pt = engine.computeSamplePoint(cleaned: cleaned, profile: defaultProfile);

      // 1. Temporal parameters
      const expectedStepPeriodMs = 60000.0 / spm; // ~342.86 ms
      const expectedTfMs = expectedStepPeriodMs - tcMs; // ~102.86 ms
      expect(pt.stepPeriodMs, closeTo(expectedStepPeriodMs, 0.01));
      expect(pt.flightTimeMs, closeTo(expectedTfMs, 0.01));

      // Duty Factor
      const expectedDfStep = (tcMs / (tcMs + expectedTfMs)) * 100.0;
      const expectedDfStride = tcMs / (2.0 * (tcMs + expectedTfMs));
      expect(pt.stepDutyFactorPercent, closeTo(expectedDfStep, 0.01));
      expect(pt.strideDutyFactor, closeTo(expectedDfStride, 0.01));

      // 2. Morin F_max
      const tcSec = tcMs / 1000.0;
      const tfSec = expectedTfMs / 1000.0;
      final expectedFMax = defaultProfile.weightKg * BiomechanicsEngine.g0 * (math.pi / 2.0) * ((tfSec / tcSec) + 1.0);
      expect(pt.peakForceN, closeTo(expectedFMax, 0.1));
      expect(pt.peakForceBw, closeTo(expectedFMax / (defaultProfile.weightKg * BiomechanicsEngine.g0), 0.01));

      // 3. Morin Δy_stance
      final expectedDeltaYStance = (expectedFMax * tcSec * tcSec) / (defaultProfile.weightKg * math.pi * math.pi) -
          (BiomechanicsEngine.g0 * tcSec * tcSec) / 8.0;
      expect(pt.stanceCoMDisplacementM, closeTo(expectedDeltaYStance, 0.001));

      // 4. Morin k_vert
      final expectedKVert = expectedFMax / (1000.0 * expectedDeltaYStance);
      expect(pt.verticalStiffnessKNm, closeTo(expectedKVert, 0.1));
      expect(pt.massNormalizedVerticalStiffness, closeTo(expectedKVert / defaultProfile.weightKg, 0.001));

      // 5. Morin ΔL & k_leg
      final l0 = defaultProfile.effectiveLegLengthM; // 0.80 m
      const xBrake = (speed * tcSec) / 2.0;
      final expectedDeltaL = l0 - math.sqrt((l0 * l0) - (xBrake * xBrake)) + expectedDeltaYStance;
      final expectedKLeg = expectedFMax / (1000.0 * expectedDeltaL);
      expect(pt.legCompressionM, closeTo(expectedDeltaL, 0.001));
      expect(pt.legStiffnessKNm, closeTo(expectedKLeg, 0.1));
      expect(pt.massNormalizedLegStiffness, closeTo(expectedKLeg / defaultProfile.weightKg, 0.001));

      // 6. Sensor-derived k_vert,sensor
      const deltaYStanceSensor = (voMm / 1000.0) - (BiomechanicsEngine.g0 * tfSec * tfSec) / 8.0;
      final expectedKVertSensor = expectedFMax / (1000.0 * deltaYStanceSensor);
      expect(pt.sensorVerticalStiffnessKNm, closeTo(expectedKVertSensor, 0.2));
    });

    test('Exact verification of Minetti (2002) GAP model', () {
      final sampleTime = DateTime.utc(2026, 11, 6, 8, 0, 0);

      // On level terrain (grade = 0.0%), GCF = 1.0 and GAP = speed
      final flatRecord = CleanedRecordData(
        index: 0,
        timestamp: sampleTime,
        elapsedSec: 10.0,
        distanceM: 30.0,
        speedMs: 3.0,
        paceSecPerKm: 333.3,
        altitudeM: 100.0,
        gradePercent: 0.0,
        isValidSample: true,
        isRunningActive: true,
        isSteadyCardioValid: true,
      );
      final flatPt = engine.computeSamplePoint(cleaned: flatRecord, profile: defaultProfile);
      expect(flatPt.gradeCostFactor, closeTo(1.0, 0.001));
      expect(flatPt.gapSpeedMs, closeTo(3.0, 0.001));

      // On uphill terrain (grade = +8.0%, i = 0.08), energy cost rises -> GCF > 1.0 and GAP pace is faster than actual pace
      final uphillRecord = CleanedRecordData(
        index: 1,
        timestamp: sampleTime,
        elapsedSec: 20.0,
        distanceM: 60.0,
        speedMs: 3.0,
        paceSecPerKm: 333.3,
        altitudeM: 102.4,
        gradePercent: 8.0,
        isValidSample: true,
        isRunningActive: true,
        isSteadyCardioValid: true,
      );
      final uphillPt = engine.computeSamplePoint(cleaned: uphillRecord, profile: defaultProfile);
      expect(uphillPt.gradeCostFactor!, greaterThan(1.0));
      expect(uphillPt.gapSpeedMs!, greaterThan(3.0));
      expect(uphillPt.gapPaceSecPerKm!, lessThan(333.3)); // Faster grade-adjusted pace
    });

    // COUNTER-TESTS
    group('Counter-Tests: Profile Sensitivity & Physical Invariants', () {
      test('Counter-Test: Mass change (91kg -> 70kg) scales absolute F_max, k_vert, k_leg proportionally while keeping normalized stiffness invariant', () {
        final sampleTime = DateTime.utc(2026, 11, 6, 8, 0, 0);
        final cleaned = CleanedRecordData(
          index: 0,
          timestamp: sampleTime,
          elapsedSec: 10.0,
          distanceM: 35.0,
          speedMs: 3.5,
          paceSecPerKm: 285.7,
          altitudeM: 50.0,
          gradePercent: 0.0,
          cadenceSpm: 172.0,
          stanceTimeMs: 245.0,
          verticalOscillationMm: 80.0,
          powerWatts: 300.0,
          isValidSample: true,
          isRunningActive: true,
          isSteadyCardioValid: true,
        );

        final profile91 = defaultProfile; // 91 kg
        final profile70 = defaultProfile.copyWith(weightKg: 70.0); // 70 kg

        final pt91 = engine.computeSamplePoint(cleaned: cleaned, profile: profile91);
        final pt70 = engine.computeSamplePoint(cleaned: cleaned, profile: profile70);

        // Absolute force and stiffness scale with mass ratio 70 / 91
        const ratio = 70.0 / 91.0;
        expect(pt70.peakForceN!, closeTo(pt91.peakForceN! * ratio, 0.5));
        expect(pt70.verticalStiffnessKNm!, closeTo(pt91.verticalStiffnessKNm! * ratio, 0.1));
        expect(pt70.legStiffnessKNm!, closeTo(pt91.legStiffnessKNm! * ratio, 0.1));

        // Mass-normalized stiffness MUST be invariant!
        expect(pt70.massNormalizedVerticalStiffness!, closeTo(pt91.massNormalizedVerticalStiffness!, 0.0001));
        expect(pt70.massNormalizedLegStiffness!, closeTo(pt91.massNormalizedLegStiffness!, 0.0001));
      });

      test('Counter-Test: Leg length change (explicit 80cm vs Winter 0.53*172 = 91.16cm) alters leg compression and leg stiffness', () {
        final sampleTime = DateTime.utc(2026, 11, 6, 8, 0, 0);
        final cleaned = CleanedRecordData(
          index: 0,
          timestamp: sampleTime,
          elapsedSec: 10.0,
          distanceM: 35.0,
          speedMs: 3.5,
          paceSecPerKm: 285.7,
          altitudeM: 50.0,
          gradePercent: 0.0,
          cadenceSpm: 172.0,
          stanceTimeMs: 245.0,
          stepLengthMm: 1220.0,
          verticalOscillationMm: 80.0,
          isValidSample: true,
          isRunningActive: true,
          isSteadyCardioValid: true,
        );

        final profileExplicit80 = defaultProfile; // explicit L0 = 80 cm
        final profileWinter = defaultProfile.copyWith(clearExplicitLegLength: true); // L0 = 0.53 * 1.72 = 0.9116 m

        expect(profileExplicit80.effectiveLegLengthM, 0.80);
        expect(profileWinter.effectiveLegLengthM, closeTo(0.9116, 0.001));

        final pt80 = engine.computeSamplePoint(cleaned: cleaned, profile: profileExplicit80);
        final ptWinter = engine.computeSamplePoint(cleaned: cleaned, profile: profileWinter);

        // Longer leg length results in slightly different leg compression and leg stiffness
        expect(ptWinter.legCompressionM, isNot(equals(pt80.legCompressionM)));
        expect(ptWinter.legStiffnessKNm, isNot(equals(pt80.legStiffnessKNm)));
        expect(ptWinter.legNormalizedStepLength, isNot(equals(pt80.legNormalizedStepLength)));
      });
    });
  });
}
