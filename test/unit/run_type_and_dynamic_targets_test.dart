import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/coaching_insight.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/run_type_detector.dart';
import 'package:run_analyzer/domain/services/threshold_evaluator.dart';

void main() {
  group('TASK-06 / TASK-10: SessionRunType Auto-Detection & Worked Table §5.5 Verification', () {
    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    const detector = RunTypeDetector();
    const evaluator = ThresholdEvaluator();
    final profile = RunnerProfile.defaultReferenceProfile();

    late Uint8List zipBytes;

    setUpAll(() {
      final file = File('test/fixtures/24915433799.zip');
      expect(file.existsSync(), isTrue);
      zipBytes = file.readAsBytesSync();
    });

    test('Decision Tree accurately auto-detects reference workout (24915433799.zip) as longRun', () {
      final raw = ingestor.ingestBytes(zipBytes, fileName: '24915433799.zip');
      final analyzed = analyzer.analyze(raw, profile);

      final detected = detector.detectDefaultRunType(
        raw: raw,
        activeSamples: analyzed.activeSamples,
        laps: analyzed.garminLaps,
        profile: profile,
      );
      expect(detected, equals(SessionRunType.longRun));
    });

    test('Full End-to-End Activity Analysis tags autoDetectedRunType and sessionRunType as longRun', () {
      final raw = ingestor.ingestBytes(zipBytes, fileName: '24915433799.zip');
      final analyzed = analyzer.analyze(raw, profile);

      expect(analyzed.autoDetectedRunType, equals(SessionRunType.longRun));
      expect(analyzed.sessionRunType, equals(SessionRunType.longRun));
      expect(analyzed.isRunTypeManualOverride, isFalse);
    });

    test('Course Elevation Gain triggers hilly course detection (8.34 m/km >= 8.0 m/km)', () {
      final raw = ingestor.ingestBytes(zipBytes, fileName: '24915433799.zip');
      final analyzed = analyzer.analyze(raw, profile);

      expect(analyzed.isHillyCourse, isTrue);
    });

    test('Worked Verification Table §5.5 reproduces exact status zones on reference fixture', () {
      final raw = ingestor.ingestBytes(zipBytes, fileName: '24915433799.zip');
      final analyzed = analyzer.analyze(raw, profile);

      final v = analyzed.avgSpeedMs;
      final rt = analyzed.sessionRunType;

      // 1. Cadence: 173.2 spm -> Optimal / Upper Monitor border (ref target is [173.2, 190.2])
      final cadZone = evaluator.evaluateCadence(analyzed.avgCadenceSpm!, v, profile, rt);
      expect(cadZone, isIn([MetricStatusZone.optimal, MetricStatusZone.monitor]));

      // 2. GCT: 259.7 ms -> Monitor (tcRef + dTc = 255.4 ms)
      final gctZone = evaluator.evaluateGct(analyzed.avgStanceTimeMs!, v, profile, rt);
      expect(gctZone, equals(MetricStatusZone.monitor));

      // 3. Leg Stiffness: 10.81 kN/m -> Optimal (target floor 91 * 0.115 = 10.47 kN/m)
      final kLegZone = evaluator.evaluateLegStiffness(analyzed.legStiffnessKNm!, profile, rt);
      expect(kLegZone, equals(MetricStatusZone.optimal));

      // 4. Running Effectiveness: 0.75 kg/N (Garmin Native Power) -> Optimal (target >= 0.73 kg/N)
      final reZone = evaluator.evaluateRunningEffectiveness(analyzed.runningEffectivenessGap!, rt, isStrydPower: false);
      expect(reZone, equals(MetricStatusZone.optimal));

      // 4b. Garmin Native Power: 395.64 W -> Optimal (349 - 402 W for long_run with m=91, vLT=3.636, cSensor=1.32)
      final powerBand = evaluator.getPowerBand(profile, rt, isStrydPower: false);
      expect(powerBand.optimalMin, closeTo(349.4, 0.5));
      expect(powerBand.optimalMax, closeTo(401.9, 0.5));
      final powerZone = evaluator.evaluatePower(analyzed.avgPowerWatts!, profile, rt, isStrydPower: false);
      expect(powerZone, equals(MetricStatusZone.optimal));

      // 5. Overstriding Risk Index (ORI): ~12.4 -> Optimal (< 25.0)
      final oriZone = evaluator.evaluateOri(analyzed.overstridingRiskIndex!);
      expect(oriZone, equals(MetricStatusZone.optimal));

      // 6. Pa:Hr Aerobic Decoupling: 4.20% on hilly course -> Optimal (<= 5.0%)
      final paHrZone = evaluator.evaluatePaHr(analyzed.aerobicDecouplingPaHrPercent!, isHillyCourse: analyzed.isHillyCourse);
      expect(paHrZone, equals(MetricStatusZone.optimal));

      // 7. GCT Balance: 50.1% -> Optimal (|50.1 - 50.0| <= 0.8%)
      final balZone = evaluator.evaluateGctBalance(analyzed.avgStanceTimeBalancePercent!);
      expect(balZone, equals(MetricStatusZone.optimal));
    });

    test('Continuous Health Scores match expected calibrated ranges §5.4 & Worked Table §5.5', () {
      final raw = ingestor.ingestBytes(zipBytes, fileName: '24915433799.zip');
      final analyzed = analyzer.analyze(raw, profile);

      final scores = analyzed.healthScores;
      // Spring-Mass Elasticity: expected ~85
      expect(scores.springMassElasticity, inInclusiveRange(80, 90));

      // Gait & Propulsion Economy: expected ~78 - 85
      expect(scores.gaitPropulsionEconomy, inInclusiveRange(74, 88));

      // Bilateral Symmetry: expected ~84 (Worked Table §5.5)
      expect(scores.bilateralSymmetry, inInclusiveRange(80, 90));

      // Cardiovascular & Neuromuscular Durability: expected ~88
      expect(scores.cardiovascularNeuromuscularDurability, inInclusiveRange(84, 94));

      // Overall Composite Health Score: expected ~86
      expect(scores.overallScore, inInclusiveRange(83, 90));
    });

    test('Master Scaling Matrix §5.2.1 confirms distinct targets across all 6 run types', () {
      for (final type in SessionRunType.values) {
        final coef = type.coefficients;
        expect(coef.ifMin, lessThan(coef.ifMax));
        expect(coef.hrMinFactor, lessThan(coef.hrMaxFactor));
        expect(coef.powerMinFactor, lessThan(coef.powerMaxFactor));
      }

      // Interval speed has higher cadence shift and lower GCT allowance than Recovery
      expect(
        SessionRunType.intervalSpeed.coefficients.cadenceShiftSpm,
        greaterThan(SessionRunType.recovery.coefficients.cadenceShiftSpm),
      );
      expect(
        SessionRunType.intervalSpeed.coefficients.gctAllowanceMs,
        lessThan(SessionRunType.recovery.coefficients.gctAllowanceMs),
      );
    });
  });
}
