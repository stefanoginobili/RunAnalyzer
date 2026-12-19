import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/detected_hardware.dart';
import 'package:run_analyzer/domain/models/explorer_metric.dart';
import 'package:run_analyzer/domain/models/lap_inspector_data.dart';
import 'package:run_analyzer/domain/models/llm_prompt_export.dart';
import 'package:run_analyzer/domain/models/propulsion_analysis.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/sample_point.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/explorer_track_service.dart';
import 'package:run_analyzer/domain/services/lap_inspector_service.dart';
import 'package:run_analyzer/domain/services/llm_prompt_exporter.dart';
import 'package:run_analyzer/domain/services/propulsion_engine.dart';

SamplePoint _rdSample({
  required int index,
  required int segmentId,
  required double elapsedSec,
  double ori = 20.0,
  double vr = 7.0,
  double voMm = 76.0,
  double kLeg = 12.0,
  double gctMs = 235.0,
  double dfPct = 71.0,
  double gradePct = 0.0,
  double reGap = 0.78,
  double speedMs = 3.5,
  bool active = true,
}) {
  return SamplePoint(
    index: index,
    lapIndex: segmentId,
    segmentId: segmentId,
    timestamp: DateTime.utc(2026, 12, 19, 8, 0, 0)
        .add(Duration(seconds: elapsedSec.round())),
    elapsedSec: elapsedSec,
    distanceM: elapsedSec * speedMs,
    speedMs: speedMs,
    paceSecPerKm: 1000.0 / speedMs,
    altitudeM: 100.0,
    gradePercent: gradePct,
    cadenceSpm: 180.0,
    verticalOscillationMm: voMm,
    stanceTimeMs: gctMs,
    stepDutyFactorPercent: dfPct,
    verticalRatioPercent: vr,
    legStiffnessKNm: kLeg,
    overstridingRiskIndex: ori,
    gradeAdjustedRunningEffectiveness: reGap,
    isRunningActive: active,
  );
}

void main() {
  const ingestor = ActivityIngestor();
  const analyzer = ActivityAnalyzer();
  const engine = PropulsionEngine();
  const explorer = ExplorerTrackService();
  const llmExporter = LlmPromptExporter();
  final profile = RunnerProfile.defaultReferenceProfile();

  group('Sprint 15 TASK-79: Hip-Driven vs. Leg-Driven Propulsion Engine', () {
    test('Tri-fixture real calibration & strict Sprint 1-14 Tier 1 / Coach invariance', () {
      // 1. Long Run 24915433799.zip
      final longRaw = ingestor.ingestBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        fileName: '24915433799.zip',
      );
      final longPrep = analyzer.prepare(longRaw);
      final longAct = analyzer.analyzePrepared(longPrep, profile);

      expect(longAct.healthScores.overallScore, equals(84));
      expect(longAct.healthScores.springMassElasticity, equals(81));
      expect(longAct.healthScores.gaitPropulsionEconomy, equals(85));
      expect(longAct.healthScores.bilateralSymmetry, equals(84));
      expect(longAct.healthScores.cardiovascularNeuromuscularDurability, equals(86));
      expect(longAct.coachingPrescriptions, isEmpty);

      final longSum = longAct.propulsionSummary;
      expect(longSum, isNotNull);
      expect(longSum!.confidence, equals(PropulsionConfidence.high));
      expect(longSum.hipDrivePercent + longSum.legDrivePercent,
          closeTo(100.0, 1e-6));
      expect(longSum.hipDrivePercent, inInclusiveRange(55.0, 75.0));
      expect(longSum.validRollingSampleCount, greaterThan(100));

      // Verify cold-start L1-2 visibly lower than settled L16-24
      double meanRange(int a, int b) {
        final vals = longAct.includedLapSummaries
            .where((l) {
              final idx = l.originalLapIndex ?? l.splitIndex;
              return idx >= a && idx <= b && l.propulsion != null;
            })
            .map((l) => l.propulsion!.hipDrivePercent)
            .toList();
        return vals.reduce((x, y) => x + y) / vals.length;
      }

      final coldStart = meanRange(1, 2);
      final settled = meanRange(16, 24);
      final uphillL8 = longAct.includedLapSummaries
          .firstWhere((l) => (l.originalLapIndex ?? l.splitIndex) == 8)
          .propulsion!;
      expect(settled, greaterThan(coldStart + 10.0));
      expect(uphillL8.hipDrivePercent, greaterThan(50.0));
      expect(uphillL8.topDrivers.length, inInclusiveRange(2, 3));

      // 2. Fenix 8 Active-Only 25271317917.zip
      final threshRaw = ingestor.ingestBytes(
        File('test/fixtures/25271317917.zip').readAsBytesSync(),
        fileName: '25271317917.zip',
      );
      final threshAct = analyzer.analyze(threshRaw, profile);
      expect(threshAct.healthScores.overallScore, equals(71));
      final l4 = threshAct.includedLapSummaries
          .firstWhere((l) => (l.originalLapIndex ?? l.splitIndex) == 4)
          .propulsion!;
      final l6 = threshAct.includedLapSummaries
          .firstWhere((l) => (l.originalLapIndex ?? l.splitIndex) == 6)
          .propulsion!;
      final l8 = threshAct.includedLapSummaries
          .firstWhere((l) => (l.originalLapIndex ?? l.splitIndex) == 8)
          .propulsion!;
      expect(l8.hipDrivePercent, greaterThan(l6.hipDrivePercent));
      expect(l4.hipDrivePercent, lessThan(60.0));

      // 3. TCX 25136401457.zip (no Running Dynamics -> strict null)
      final tcxRaw = ingestor.ingestBytes(
        File('test/fixtures/25136401457.zip').readAsBytesSync(),
        fileName: '25136401457.zip',
      );
      final tcxAct = analyzer.analyze(tcxRaw, profile);
      expect(tcxAct.healthScores.overallScore, equals(83));
      expect(tcxAct.propulsionSummary, isNull);
      expect(
        tcxAct.includedLapSummaries.every((l) => l.propulsion == null),
        isTrue,
      );
      final tcxAvail = explorer.resolveAvailability(tcxAct);
      expect(tcxAvail[ExplorerMetric.hipDrivePercent]?.isAvailable, isFalse);
      expect(tcxAvail[ExplorerMetric.hipDrivePercent]?.missingElevation, isFalse);

      // 4. LlmPromptExporter Zero-Derived-Leak Counter-Test
      final pkg = llmExporter.export(
        activity: longAct,
        profile: profile,
        locale: AppLocale.en,
        granularity: LlmExportGranularity.auto,
        fullCleanedRecords: longPrep.fullCleanedRecords,
      );
      for (final banned in [
        'propulsion',
        'hipDrivePercent',
        'legDrivePercent',
        'terrainCategory',
        'Hip-Driven',
        'Leg-Driven',
        "Corsa d'Anca",
        'Corsa di Gamba',
      ]) {
        expect(
          pkg.text.contains(banned),
          isFalse,
          reason: 'LlmPromptExporter must not leak Sprint 15 derived term "$banned"',
        );
      }
    });

    test('Grade Confounder Counter-Test: 0% vs +4.0% uphill with expected stance shift keeps |ΔP_hip| <= 5 pp', () {
      final flat = engine.evaluateUnit(
        speedMs: 3.3,
        legLengthM: 0.80,
        bodyMassKg: 91.0,
        overstridingRiskIndex: 25.0,
        verticalRatioPercent: 7.6,
        verticalOscillationCm: 8.0,
        legStiffnessKNm: 11.2,
        stanceTimeMs: 245.0,
        stepDutyFactorPercent: 74.0,
        gradePercent: 0.0,
        gradeAdjustedRunningEffectiveness: 0.74,
        isStrydPower: false,
        confidence: PropulsionConfidence.high,
      )!;
      final uphill = engine.evaluateUnit(
        speedMs: 3.3,
        legLengthM: 0.80,
        bodyMassKg: 91.0,
        overstridingRiskIndex: 25.0,
        verticalRatioPercent: 7.6,
        verticalOscillationCm: 8.0,
        legStiffnessKNm: 11.2,
        stanceTimeMs: 257.0, // +12 ms
        stepDutyFactorPercent: 76.8, // +2.8%
        gradePercent: 4.0,
        gradeAdjustedRunningEffectiveness: 0.74,
        isStrydPower: false,
        confidence: PropulsionConfidence.high,
      )!;
      expect((uphill.hipDrivePercent - flat.hipDrivePercent).abs(),
          lessThanOrEqualTo(5.0));
    });

    test('No-Power 4-factor renormalization, Steep-Slope Guard (+10%), bounds [5,95], and Wrist-RD tier', () {
      // No-power 4-factor exact renormalization
      final noPower = engine.evaluateUnit(
        speedMs: 3.4,
        legLengthM: 0.80,
        bodyMassKg: 91.0,
        overstridingRiskIndex: 20.0,
        verticalRatioPercent: 7.0,
        verticalOscillationCm: 7.8,
        legStiffnessKNm: 11.6,
        stanceTimeMs: 238.0,
        stepDutyFactorPercent: 72.5,
        gradePercent: 0.0,
        gradeAdjustedRunningEffectiveness: null,
        isStrydPower: false,
        confidence: PropulsionConfidence.high,
      )!;
      expect(noPower.hasPowerFactor, isFalse);
      expect(noPower.effectiveWeights[PropulsionFactor.propulsionEffectiveness],
          equals(0.0));
      final wSum = noPower.effectiveWeights.values.reduce((a, b) => a + b);
      expect(wSum, closeTo(1.0, 1e-9));
      expect(noPower.effectiveWeights[PropulsionFactor.brakingCompactness],
          closeTo(0.30 / 0.90, 1e-6));

      // Steep-Slope Guard (+10%): w'_3 = 0.07 pre-normalization & flag true
      final steep = engine.evaluateUnit(
        speedMs: 3.0,
        legLengthM: 0.80,
        bodyMassKg: 91.0,
        overstridingRiskIndex: 25.0,
        verticalRatioPercent: 7.6,
        verticalOscillationCm: 8.0,
        legStiffnessKNm: 11.0,
        stanceTimeMs: 255.0,
        stepDutyFactorPercent: 76.0,
        gradePercent: 10.0,
        gradeAdjustedRunningEffectiveness: 0.73,
        isStrydPower: false,
        confidence: PropulsionConfidence.high,
      )!;
      expect(steep.isSteepSlopeContext, isTrue);
      expect(steep.effectiveWeights[PropulsionFactor.legStiffness],
          closeTo(0.07 / 0.87, 1e-6));

      // Extreme inputs stay clamped strictly inside [5.0, 95.0]
      final extremeHip = engine.evaluateUnit(
        speedMs: 4.5,
        legLengthM: 0.80,
        bodyMassKg: 70.0,
        overstridingRiskIndex: 0.0,
        verticalRatioPercent: 4.0,
        verticalOscillationCm: 5.0,
        legStiffnessKNm: 16.0,
        stanceTimeMs: 170.0,
        stepDutyFactorPercent: 60.0,
        gradePercent: 0.0,
        gradeAdjustedRunningEffectiveness: 1.05,
        isStrydPower: false,
        confidence: PropulsionConfidence.high,
      )!;
      expect(extremeHip.hipDrivePercent, inInclusiveRange(5.0, 95.0));
      expect(extremeHip.legDrivePercent, inInclusiveRange(5.0, 95.0));
      expect(extremeHip.patternBias, equals(PropulsionPatternBias.hipDriven));
      expect(extremeHip.topDrivers.length, inInclusiveRange(2, 3));

      // Wrist-only RD resolves estimatedWrist
      const wristHw = DetectedHardwareProfile(
        sourceFormat: ActivitySourceFormat.fit,
        primaryRecorder: DetectedDevice.unknownRecorder(),
        hrSourceType: HrSourceType.opticalWrist,
        inferredPlacementTier: SensorPlacementTier.tier4WristOnly,
        placementConfidence: DetectedPlacementConfidence.verified,
        placementReason: PlacementInferenceReason.wristRdCapableWatch,
        streams: TelemetryStreamAvailability(
          hasStanceTime: true,
          hasVerticalOscillation: true,
          hasVerticalRatio: true,
        ),
      );
      final wristSamples = [
        for (int i = 0; i < 6; i++)
          _rdSample(index: i, segmentId: 1, elapsedSec: i.toDouble()),
      ];
      expect(
        engine.resolveConfidence(hardware: wristHw, samples: wristSamples),
        equals(PropulsionConfidence.estimatedWrist),
      );
    });

    test('30s block-clamped rolling segmentId isolation & >= 5 sample guard', () {
      // Block 1: 6 Hip-strong samples (segmentId 1)
      // Block 2: 3 Leg-heavy samples (segmentId 2) -> < 5 samples must emit null
      final samples = <SamplePoint>[
        for (int i = 0; i < 6; i++)
          _rdSample(
            index: i,
            segmentId: 1,
            elapsedSec: i.toDouble(),
            ori: 10.0,
            vr: 6.2,
            kLeg: 14.0,
            gctMs: 210.0,
            dfPct: 68.0,
          ),
        for (int i = 0; i < 3; i++)
          _rdSample(
            index: 6 + i,
            segmentId: 2,
            elapsedSec: 6.0 + i,
            ori: 65.0,
            vr: 10.5,
            kLeg: 8.5,
            gctMs: 290.0,
            dfPct: 80.0,
          ),
      ];
      final annotated = engine.annotateSamplePropulsion(
        samples: samples,
        profile: profile,
        isStrydPower: false,
        hasValidElevationStream: true,
        confidence: PropulsionConfidence.high,
      );
      expect(annotated.validRollingCount, equals(6));
      for (int i = 0; i < 6; i++) {
        expect(annotated.samples[i].smoothedHipDrivePercent, isNotNull);
        expect(annotated.samples[i].smoothedHipDrivePercent!, greaterThan(60.0),
            reason: 'Segment 1 must never bleed into Segment 2');
      }
      for (int i = 6; i < 9; i++) {
        expect(annotated.samples[i].smoothedHipDrivePercent, isNull,
            reason: 'Block with < 5 valid active RD samples must emit null');
      }
    });

    test('ExplorerTrackService Track #15 fixed [0, 100] bounds, 50% ref line & formatter', () {
      final bounds = explorer.computeAxisBounds(
        ExplorerMetric.hipDrivePercent,
        const [58.0, 72.0],
      );
      expect(bounds.min, equals(0.0));
      expect(bounds.max, equals(100.0));
      expect(bounds.range, equals(100.0));
      expect(bounds.isInverted, isFalse);
      expect(bounds.showSymmetryRef50, isTrue);
      expect(bounds.showZeroRef, isFalse);
      expect(explorer.formatAxisTick(ExplorerMetric.hipDrivePercent, 50.0),
          equals('50%'));
      expect(explorer.formatValue(ExplorerMetric.hipDrivePercent, 68.4),
          equals('Hip 68% / Leg 32%'));
    });

    test('LapInspectorService exposes Hip Drive % overlay ([0, 100]) & propulsion summary on RD runs and disables on TCX', () {
      const inspector = LapInspectorService();
      final rawLong = ingestor.ingestBytes(
        File('test/fixtures/24915433799.zip').readAsBytesSync(),
        fileName: '24915433799.zip',
      );
      final prepLong = analyzer.prepare(rawLong);
      final actLong = analyzer.analyzePrepared(prepLong, profile);
      final lap8 = inspector.buildLapInspectorData(
        prepared: prepLong,
        activity: actLong,
        lapIndex: 8,
      )!;
      final hipStats = lap8.overlayStats[LapOverlayMetric.hipDrivePercent]!;
      expect(hipStats.isAvailable, isTrue);
      expect(hipStats.isInvertedAxis, isFalse);
      expect(hipStats.axisMin, equals(0.0));
      expect(hipStats.axisMax, equals(100.0));
      expect(hipStats.validCount, greaterThan(20));
      expect(lap8.terrain.propulsion, isNotNull);
      expect(lap8.terrain.propulsion!.hipDrivePercent, inInclusiveRange(55.0, 68.0));

      final rawTcx = ingestor.ingestBytes(
        File('test/fixtures/25136401457.zip').readAsBytesSync(),
        fileName: '25136401457.zip',
      );
      final prepTcx = analyzer.prepare(rawTcx);
      final actTcx = analyzer.analyzePrepared(prepTcx, profile);
      final tcxLap1 = inspector.buildLapInspectorData(
        prepared: prepTcx,
        activity: actTcx,
        lapIndex: 1,
      )!;
      expect(
        tcxLap1.overlayStats[LapOverlayMetric.hipDrivePercent]!.isAvailable,
        isFalse,
      );
      expect(tcxLap1.terrain.propulsion, isNull);
    });
  });
}
