import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/analyzed_activity.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/coaching_insight.dart';
import 'package:run_analyzer/domain/models/detected_hardware.dart';
import 'package:run_analyzer/domain/models/explorer_metric.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/sample_point.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/chart_reading_guide_builder.dart';
import 'package:run_analyzer/domain/services/explorer_track_service.dart';
import 'package:run_analyzer/l10n/app_strings.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';

RawFitActivity _buildSyntheticIndoorRaw({
  required bool hasPace,
  required bool hasHr,
  bool zeroFilledAltitude = false,
}) {
  final start = DateTime.utc(2026, 12, 15, 7, 0, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int i = 0; i < 60; i++) {
    final speed = hasPace ? 3.2 : 0.8;
    if (i > 0) dist += speed;
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: i)),
      distanceM: dist,
      speedMs: speed,
      altitudeM: zeroFilledAltitude ? 0.0 : null,
      heartRateBpm: hasHr ? (145.0 + (i % 6)) : null,
      cadenceSpm: hasPace ? 174.0 : null,
    ));
  }
  return RawFitActivity(
    fileName: zeroFilledAltitude ? 'indoor_zero_alt.fit' : 'indoor_null_alt.fit',
    fileSizeBytes: 512,
    parsedAt: start,
    records: records,
    laps: [
      RawLap(
        lapIndex: 1,
        startTime: start,
        endTime: start.add(const Duration(seconds: 59)),
        totalElapsedTimeSec: 59.0,
        totalTimerTimeSec: 59.0,
        totalDistanceM: dist,
        intensity: 0,
      ),
    ],
  );
}

AnalyzedActivity _wrapSyntheticSamples(
  List<SamplePoint> samples, {
  bool hasAltitudeStream = false,
}) {
  final start = DateTime.utc(2026, 12, 15, 8, 0, 0);
  final raw = RawFitActivity(
    fileName: 'synthetic.fit',
    fileSizeBytes: 256,
    parsedAt: start,
    records: const [],
    laps: const [],
  );
  return AnalyzedActivity(
    rawActivity: raw,
    profile: RunnerProfile.defaultReferenceProfile(),
    sessionRunType: SessionRunType.easyAerobic,
    autoDetectedRunType: SessionRunType.easyAerobic,
    samples: samples,
    autoKmSplits: const [],
    garminLaps: const [],
    healthScores: HealthPillarScores(
      overallScore: 80,
      springMassElasticity: 80,
      gaitPropulsionEconomy: 80,
      bilateralSymmetry: 80,
      cardiovascularNeuromuscularDurability: 80,
    ),
    coachingStrengths: const [],
    coachingPrescriptions: const [],
    paceBuckets: const [],
    totalDistanceM: 100.0,
    totalElapsedSec: 30.0,
    totalActiveSec: 30.0,
    avgSpeedMs: 3.3,
    avgPaceSecPerKm: 303.0,
    avgGapSpeedMs: 3.3,
    avgGapPaceSecPerKm: 303.0,
    normalizedGradedSpeedMs: 3.3,
    elevationGainM: 0.0,
    elevationLossM: 0.0,
    detectedHardware: DetectedHardwareProfile(
      sourceFormat: ActivitySourceFormat.fit,
      primaryRecorder: const DetectedDevice.unknownRecorder(),
      externalSensors: const [],
      hrSourceType: HrSourceType.opticalWrist,
      placementConfidence: DetectedPlacementConfidence.noRunningDynamics,
      placementReason: PlacementInferenceReason.noRunningDynamics,
      isStrydPower: false,
      streams: TelemetryStreamAvailability(hasAltitude: hasAltitudeStream),
    ),
  );
}

void main() {
  group('Sprint 12 (TASK-64 / TASK-65 / TASK-67): Pure-Dart 14-Track Explorer Unit & Counter-Tests', () {
    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    const service = ExplorerTrackService();
    final profile = RunnerProfile.defaultReferenceProfile();

    late AnalyzedActivity longRunAct;
    late AnalyzedActivity threshActiveAct;
    late AnalyzedActivity tcxAct;

    setUpAll(() async {
      final longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      longRunAct = analyzer.analyze(
        ingestor.ingestBytes(longBytes, fileName: '24915433799.zip'),
        profile,
      );

      final threshCtrl = AppController(storage: InMemoryStorageAdapter());
      await threshCtrl.profileRepo.initialize();
      threshCtrl.ingestAndAnalyzeBytes(
        File('test/fixtures/25271317917.zip').readAsBytesSync(),
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      threshActiveAct = threshCtrl.analyzedActivity!;

      final tcxBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
      tcxAct = analyzer.analyze(
        ingestor.ingestBytes(tcxBytes, fileName: '25136401457.zip'),
        profile,
      );
    });

    test('Pure-Dart Domain Guard: zero Flutter imports in Sprint 12 domain files & legacy ExplorerTrackType removed', () {
      final modelSrc =
          File('lib/domain/models/explorer_metric.dart').readAsStringSync();
      final serviceSrc =
          File('lib/domain/services/explorer_track_service.dart').readAsStringSync();
      final chartSrc =
          File('lib/ui/tier2_timeseries/synchronized_explorer_chart.dart')
              .readAsStringSync();

      expect(modelSrc.contains('package:flutter/'), isFalse);
      expect(serviceSrc.contains('package:flutter/'), isFalse);
      expect(chartSrc.contains('ExplorerTrackType'), isFalse);
      expect(chartSrc.contains('DropdownButton'), isFalse);
    });

    test('Canonical 15-Track ExplorerMetric enum metadata, minAxisSpan & inversion flags', () {
      expect(ExplorerMetric.values.length, equals(15));
      expect(
        ExplorerMetric.values.map((m) => m.name).toList(),
        equals([
          'pace',
          'gap',
          'grade',
          'heartRate',
          'efGap',
          'power',
          'reGap',
          'cadence',
          'stepLength',
          'gct',
          'flightTime',
          'legStiffness',
          'verticalOscillation',
          'gctBalance',
          'hipDrivePercent',
        ]),
      );

      for (final m in ExplorerMetric.values) {
        expect(m.isInvertedAxis, equals(m == ExplorerMetric.pace || m == ExplorerMetric.gap));
        expect(m.requiresElevation, equals(m == ExplorerMetric.gap || m == ExplorerMetric.grade));
        expect(m.unit, isNotEmpty);
        expect(m.minAxisSpan, greaterThan(0.0));
      }
      expect(ExplorerMetric.pace.minAxisSpan, equals(30.0));
      expect(ExplorerMetric.gap.minAxisSpan, equals(30.0));
      expect(ExplorerMetric.grade.minAxisSpan, equals(2.0));
      expect(ExplorerMetric.heartRate.minAxisSpan, equals(10.0));
      expect(ExplorerMetric.efGap.minAxisSpan, equals(0.15));
      expect(ExplorerMetric.power.minAxisSpan, equals(20.0));
      expect(ExplorerMetric.reGap.minAxisSpan, equals(0.05));
      expect(ExplorerMetric.cadence.minAxisSpan, equals(6.0));
      expect(ExplorerMetric.stepLength.minAxisSpan, equals(0.10));
      expect(ExplorerMetric.gct.minAxisSpan, equals(15.0));
      expect(ExplorerMetric.flightTime.minAxisSpan, equals(15.0));
      expect(ExplorerMetric.legStiffness.minAxisSpan, equals(1.0));
      expect(ExplorerMetric.verticalOscillation.minAxisSpan, equals(1.0));
      expect(ExplorerMetric.gctBalance.minAxisSpan, equals(1.0));
      expect(ExplorerMetric.hipDrivePercent.minAxisSpan, equals(100.0));
    });

    test('Tri-fixture sensor-availability matrix & indoor zero-filled altitude counter-test', () {
      // 1. Long Run 24915433799.zip: all 15 tracks available
      final longAvail = service.resolveAvailability(longRunAct);
      expect(
        longAvail.values.where((a) => a.isAvailable).length,
        equals(15),
      );
      expect(
        service.defaultTracksFor(longAvail),
        equals([ExplorerMetric.pace, ExplorerMetric.heartRate]),
      );

      // 2. Fenix 8 Active-Only 25271317917.zip: all 15 tracks available, 3 discontinuities
      final threshAvail = service.resolveAvailability(threshActiveAct);
      expect(
        threshAvail.values.where((a) => a.isAvailable).length,
        equals(15),
      );
      expect(threshActiveAct.discontinuities.length, equals(3));

      // 3. TCX 25136401457.zip: RD & Power cleanly unavailable; Speed, Elevation, HR, Cadence, StepLength available
      final tcxAvail = service.resolveAvailability(tcxAct);
      for (final m in [
        ExplorerMetric.pace,
        ExplorerMetric.gap,
        ExplorerMetric.grade,
        ExplorerMetric.heartRate,
        ExplorerMetric.efGap,
        ExplorerMetric.cadence,
        ExplorerMetric.stepLength,
      ]) {
        expect(tcxAvail[m]?.isAvailable, isTrue, reason: '$m should be available on TCX');
      }
      for (final m in [
        ExplorerMetric.power,
        ExplorerMetric.reGap,
        ExplorerMetric.gct,
        ExplorerMetric.flightTime,
        ExplorerMetric.legStiffness,
        ExplorerMetric.verticalOscillation,
        ExplorerMetric.gctBalance,
        ExplorerMetric.hipDrivePercent,
      ]) {
        expect(tcxAvail[m]?.isAvailable, isFalse, reason: '$m must be disabled on TCX');
        expect(tcxAvail[m]?.missingElevation, isFalse);
      }

      // 4. Indoor null-altitude & zero-filled altitude counter-tests
      for (final zeroFilled in [false, true]) {
        final indoorAct = analyzer.analyze(
          _buildSyntheticIndoorRaw(
            hasPace: true,
            hasHr: true,
            zeroFilledAltitude: zeroFilled,
          ),
          profile,
        );
        expect(service.hasValidElevationStream(indoorAct), isFalse);
        final avail = service.resolveAvailability(indoorAct);
        expect(avail[ExplorerMetric.gap]?.isAvailable, isFalse);
        expect(avail[ExplorerMetric.gap]?.missingElevation, isTrue);
        expect(avail[ExplorerMetric.grade]?.isAvailable, isFalse);
        expect(avail[ExplorerMetric.grade]?.missingElevation, isTrue);
        expect(avail[ExplorerMetric.pace]?.isAvailable, isTrue);
        expect(avail[ExplorerMetric.heartRate]?.isAvailable, isTrue);
        expect(
          service.defaultTracksFor(avail),
          equals([ExplorerMetric.pace, ExplorerMetric.heartRate]),
        );
      }

      // 5. HR-only indoor fallback when pace unavailable
      final t0 = DateTime.utc(2026, 12, 15, 7, 30, 0);
      final hrOnlyIndoor = _wrapSyntheticSamples([
        for (int i = 0; i < 10; i++)
          SamplePoint(
            index: i,
            timestamp: t0.add(Duration(seconds: i)),
            elapsedSec: i.toDouble(),
            distanceM: 0.0,
            speedMs: 0.0,
            paceSecPerKm: 0.0,
            altitudeM: 0.0,
            gradePercent: 0.0,
            heartRateBpm: 145.0 + i,
            isRunningActive: true,
          ),
      ]);
      final hrOnlyAvail = service.resolveAvailability(hrOnlyIndoor);
      expect(hrOnlyAvail[ExplorerMetric.pace]?.isAvailable, isFalse);
      expect(hrOnlyAvail[ExplorerMetric.heartRate]?.isAvailable, isTrue);
      expect(
        service.defaultTracksFor(hrOnlyAvail),
        equals([ExplorerMetric.heartRate]),
      );
    });

    test('All 14 raw & smoothed resolvers + block-clamped 15s smoothing never leaks across segmentId gaps', () {
      // Verify all 14 tracks resolve smoothly on 24915433799.zip
      for (final metric in ExplorerMetric.values) {
        final raw = service.resolveSeriesValues(
          activeSamples: longRunAct.activeSamples,
          metric: metric,
          useSmoothed: false,
          hasValidElevation: true,
        );
        final smooth = service.resolveSeriesValues(
          activeSamples: longRunAct.activeSamples,
          metric: metric,
          useSmoothed: true,
          hasValidElevation: true,
        );
        expect(raw.length, equals(longRunAct.activeSamples.length));
        expect(smooth.length, equals(longRunAct.activeSamples.length));
        expect(raw.whereType<double>().length, greaterThanOrEqualTo(2));
        expect(smooth.whereType<double>().length, greaterThanOrEqualTo(2));
      }

      // Counter-Test: 2 contiguous-timestamp segments with sharp step change across segmentId 1 -> 2
      final t0 = DateTime.utc(2026, 12, 15, 9, 0, 0);
      final segSamples = <SamplePoint>[
        for (int i = 0; i < 10; i++)
          SamplePoint(
            index: i,
            lapIndex: 1,
            segmentId: 1,
            timestamp: t0.add(Duration(seconds: i)),
            elapsedSec: i.toDouble(),
            distanceM: i * 3.5,
            speedMs: 3.5,
            paceSecPerKm: 285.0,
            altitudeM: 100.0,
            gradePercent: 1.0,
            gapPaceSecPerKm: 260.0,
            gradeAdjustedRunningEffectiveness: 0.85,
            stepLengthMm: 1000.0,
            flightTimeMs: 90.0,
            stanceTimeBalancePercent: 49.6,
          ),
        for (int i = 10; i < 20; i++)
          SamplePoint(
            index: i,
            lapIndex: 3,
            segmentId: 2,
            timestamp: t0.add(Duration(seconds: i)),
            elapsedSec: i.toDouble(), // Contiguous concatenated elapsedSec!
            distanceM: i * 3.5,
            speedMs: 3.5,
            paceSecPerKm: 285.0,
            altitudeM: 100.0,
            gradePercent: 1.0,
            gapPaceSecPerKm: 340.0,
            gradeAdjustedRunningEffectiveness: 1.05,
            stepLengthMm: 1300.0,
            flightTimeMs: 130.0,
            stanceTimeBalancePercent: 51.4,
          ),
      ];

      final gapSmooth = service.resolveSeriesValues(
        activeSamples: segSamples,
        metric: ExplorerMetric.gap,
        useSmoothed: true,
        hasValidElevation: true,
      );
      final reSmooth = service.resolveSeriesValues(
        activeSamples: segSamples,
        metric: ExplorerMetric.reGap,
        useSmoothed: true,
        hasValidElevation: true,
      );
      final stepSmooth = service.resolveSeriesValues(
        activeSamples: segSamples,
        metric: ExplorerMetric.stepLength,
        useSmoothed: true,
        hasValidElevation: true,
      );
      final flightSmooth = service.resolveSeriesValues(
        activeSamples: segSamples,
        metric: ExplorerMetric.flightTime,
        useSmoothed: true,
        hasValidElevation: true,
      );
      final balSmooth = service.resolveSeriesValues(
        activeSamples: segSamples,
        metric: ExplorerMetric.gctBalance,
        useSmoothed: true,
        hasValidElevation: true,
      );

      // Boundary samples 9 (end of seg 1) and 10 (start of seg 2) must stay 100% isolated!
      expect(gapSmooth[9], closeTo(260.0, 1e-9));
      expect(gapSmooth[10], closeTo(340.0, 1e-9));
      expect(reSmooth[9], closeTo(0.85, 1e-9));
      expect(reSmooth[10], closeTo(1.05, 1e-9));
      expect(stepSmooth[9], closeTo(1.00, 1e-9));
      expect(stepSmooth[10], closeTo(1.30, 1e-9));
      expect(flightSmooth[9], closeTo(90.0, 1e-9));
      expect(flightSmooth[10], closeTo(130.0, 1e-9));
      expect(balSmooth[9], closeTo(49.6, 1e-9));
      expect(balSmooth[10], closeTo(51.4, 1e-9));

      // Counter-Test: active speed < 1.80 m/s returns null for pace & gap; clamping [150, 600] & [-25, +25]
      final clampSamples = <SamplePoint>[
        SamplePoint(
          index: 0,
          timestamp: t0,
          elapsedSec: 0,
          distanceM: 0,
          speedMs: 1.50, // Walking/paused -> must be null for pace & gap
          paceSecPerKm: 666.0,
          gapPaceSecPerKm: 666.0,
          altitudeM: 100.0,
          gradePercent: 40.0, // Clamped to +25.0
        ),
        SamplePoint(
          index: 1,
          timestamp: t0.add(const Duration(seconds: 1)),
          elapsedSec: 1,
          distanceM: 5,
          speedMs: 8.0,
          paceSecPerKm: 120.0, // Clamped to 150.0
          gapPaceSecPerKm: 700.0, // Clamped to 600.0
          altitudeM: 100.0,
          gradePercent: -40.0, // Clamped to -25.0
        ),
      ];
      final paceClamp = service.resolveSeriesValues(
        activeSamples: clampSamples,
        metric: ExplorerMetric.pace,
        useSmoothed: false,
        hasValidElevation: true,
      );
      final gapClamp = service.resolveSeriesValues(
        activeSamples: clampSamples,
        metric: ExplorerMetric.gap,
        useSmoothed: false,
        hasValidElevation: true,
      );
      final gradeClamp = service.resolveSeriesValues(
        activeSamples: clampSamples,
        metric: ExplorerMetric.grade,
        useSmoothed: true,
        hasValidElevation: true,
      );
      expect(paceClamp[0], isNull);
      expect(paceClamp[1], equals(150.0));
      expect(gapClamp[0], isNull);
      expect(gapClamp[1], equals(600.0));
      expect(gradeClamp, equals([25.0, -25.0]));
    });

    test('Max-2 FIFO queue, 0-track deselection, unavailable no-op & phase-filter continuity pruning', () {
      final avail = service.resolveAvailability(tcxAct);
      var queue = service.defaultTracksFor(avail);
      expect(queue, equals([ExplorerMetric.pace, ExplorerMetric.heartRate]));

      // Tap GAP onto [pace, heartRate] -> evicts pace -> [heartRate, gap]
      queue = service.toggleTrackFifo(queue, ExplorerMetric.gap, avail);
      expect(queue, equals([ExplorerMetric.heartRate, ExplorerMetric.gap]));

      // Tap unavailable track (gctBalance on TCX) -> strict no-op
      queue = service.toggleTrackFifo(queue, ExplorerMetric.gctBalance, avail);
      expect(queue, equals([ExplorerMetric.heartRate, ExplorerMetric.gap]));

      // Tap 3rd available track (cadence) -> [gap, cadence]
      queue = service.toggleTrackFifo(queue, ExplorerMetric.cadence, avail);
      expect(queue, equals([ExplorerMetric.gap, ExplorerMetric.cadence]));

      // Deselect gap -> [cadence]
      queue = service.toggleTrackFifo(queue, ExplorerMetric.gap, avail);
      expect(queue, equals([ExplorerMetric.cadence]));

      // Deselect cadence -> [] (0-track empty state)
      queue = service.toggleTrackFifo(queue, ExplorerMetric.cadence, avail);
      expect(queue, isEmpty);

      // Reconcile preserves intentional 0-track empty state unless fallbackIfEmpty == true
      expect(service.reconcileSelection(const [], avail), isEmpty);
      expect(
        service.reconcileSelection(const [], avail, fallbackIfEmpty: true),
        equals([ExplorerMetric.pace, ExplorerMetric.heartRate]),
      );

      // Reconcile prunes lost track while preserving still-valid track
      expect(
        service.reconcileSelection(
          const [ExplorerMetric.cadence, ExplorerMetric.power],
          avail,
        ),
        equals([ExplorerMetric.cadence]),
      );
      // Falls back cleanly when ALL previously selected tracks became unavailable
      expect(
        service.reconcileSelection(
          const [ExplorerMetric.power, ExplorerMetric.gct],
          avail,
        ),
        equals([ExplorerMetric.pace, ExplorerMetric.heartRate]),
      );
    });

    test('Smart Dual-Axis vs Unified {pace, gap} framing, gctBalance [49.5, 50.5], grade zero-line & 12m elevation floor', () {
      final avail = service.resolveAvailability(longRunAct);

      // Unified {pace, gap} works identically in BOTH [pace, gap] and [gap, pace] order
      final planForward = service.buildRenderPlan(
        activity: longRunAct,
        activeTracks: const [ExplorerMetric.pace, ExplorerMetric.gap],
        useSmoothed: true,
        availability: avail,
      );
      final planReversed = service.buildRenderPlan(
        activity: longRunAct,
        activeTracks: const [ExplorerMetric.gap, ExplorerMetric.pace],
        useSmoothed: true,
        availability: avail,
      );
      for (final plan in [planForward, planReversed]) {
        expect(plan.isUnifiedPaceGap, isTrue);
        expect(plan.leftSeries?.metric, equals(ExplorerMetric.pace));
        expect(plan.rightSeries?.metric, equals(ExplorerMetric.gap));
        expect(plan.leftAxisBounds, isNotNull);
        expect(plan.leftAxisBounds!.isInverted, isTrue);
        expect(plan.leftAxisBounds!.range, greaterThanOrEqualTo(30.0));
        expect(plan.rightAxisBounds, isNull);
        expect(plan.leftSeries?.bounds, equals(plan.rightSeries?.bounds));
      }
      expect(planForward.leftAxisBounds, equals(planReversed.leftAxisBounds));

      // Counter-Test: unified union bounds cover BOTH streams even when gap is faster than pace
      final unified = service.computeUnifiedPaceGapBounds(
        const [310.0, 320.0],
        const [270.0, 280.0],
      );
      expect(unified.min, lessThanOrEqualTo(270.0));
      expect(unified.max, greaterThanOrEqualTo(320.0));
      expect(unified.range, greaterThanOrEqualTo(50.0));
      expect(unified.isInverted, isTrue);

      // Cross-domain GAP + Heart Rate: distinct dual axes, inverted Left vs non-inverted Right
      final crossPlan = service.buildRenderPlan(
        activity: threshActiveAct,
        activeTracks: const [ExplorerMetric.gap, ExplorerMetric.heartRate],
        useSmoothed: true,
      );
      expect(crossPlan.isUnifiedPaceGap, isFalse);
      expect(crossPlan.leftAxisBounds?.isInverted, isTrue);
      expect(crossPlan.rightAxisBounds?.isInverted, isFalse);
      expect(crossPlan.elevationBounds.spanM, greaterThanOrEqualTo(12.0));

      // Zero-track plan
      final emptyPlan = service.buildRenderPlan(
        activity: longRunAct,
        activeTracks: const [],
        useSmoothed: true,
        availability: avail,
      );
      expect(emptyPlan.activeTracks, isEmpty);
      expect(emptyPlan.leftSeries, isNull);
      expect(emptyPlan.rightSeries, isNull);
      expect(emptyPlan.leftAxisBounds, isNull);
      expect(emptyPlan.rightAxisBounds, isNull);
      expect(emptyPlan.elevationBounds.hasValidElevation, isTrue);

      // Grade zero-line predicate: climbing-only = false, straddling zero = true
      final climbBounds =
          service.computeAxisBounds(ExplorerMetric.grade, const [2.0, 6.5]);
      expect(climbBounds.showZeroRef, isFalse);
      final rollingBounds =
          service.computeAxisBounds(ExplorerMetric.grade, const [-3.2, 4.8]);
      expect(rollingBounds.showZeroRef, isTrue);

      // GCT Balance [49.5, 50.5] clamping
      final balBounds =
          service.computeAxisBounds(ExplorerMetric.gctBalance, const [50.0, 50.2]);
      expect(balBounds.min, equals(49.5));
      expect(balBounds.max, equals(50.5));
      expect(balBounds.showSymmetryRef50, isTrue);

      // Synthetic 12.0 m elevation floor counter-test on flat course
      final flatSamples = [
        SamplePoint(
          index: 0,
          timestamp: DateTime.utc(2026),
          elapsedSec: 0,
          distanceM: 0,
          speedMs: 3.5,
          paceSecPerKm: 285,
          altitudeM: 50.0,
          gradePercent: 0.0,
        ),
        SamplePoint(
          index: 1,
          timestamp: DateTime.utc(2026).add(const Duration(seconds: 1)),
          elapsedSec: 1,
          distanceM: 3.5,
          speedMs: 3.5,
          paceSecPerKm: 285,
          altitudeM: 51.0,
          gradePercent: 0.0,
        ),
      ];
      final elevFlat = service.computeElevationBounds(flatSamples, true);
      expect(elevFlat.spanM, equals(12.0));
      expect(elevFlat.minM, lessThan(50.0));
      expect(elevFlat.maxM, greaterThan(51.0));
      expect(
        _wrapSyntheticSamples(flatSamples).activeSamples.length,
        equals(2),
      );
    });

    test('Sprint 12 Bilingual Localization (EN/IT), Value Formatters & Reading Guide Contract', () {
      final en = AppStrings.of(AppLocale.en);
      final it = AppStrings.of(AppLocale.it);

      expect(en.explorerMaxTwoHint, equals('Max 2 tracks'));
      expect(it.explorerMaxTwoHint, equals('Max 2 tracce'));
      expect(en.explorerEmptyTracksHint, equals('Select up to 2 tracks to overlay'));
      expect(it.explorerEmptyTracksHint, equals('Seleziona fino a 2 tracce da sovrapporre'));
      expect(en.explorerUnifiedPaceGapHint, equals('Shared Pace/GAP Axis (min/km)'));
      expect(it.explorerUnifiedPaceGapHint, equals('Asse Condiviso Passo/GAP (min/km)'));
      expect(en.explorerInvertedPaceCue, equals('min/km ↑ faster'));
      expect(it.explorerInvertedPaceCue, equals('min/km ↑ più veloce'));
      expect(en.explorerInvertedPaceCueCompact, equals('↑ faster'));
      expect(it.explorerInvertedPaceCueCompact, equals('↑ più veloce'));
      expect(en.explorerSensorUnavailable, isNotEmpty);
      expect(it.explorerSensorUnavailable, isNotEmpty);
      expect(en.explorerRequiresElevationTooltip, equals('Requires Elevation Data'));
      expect(it.explorerRequiresElevationTooltip, equals('Richiede Dati Altimetrici'));

      for (final m in ExplorerMetric.values) {
        expect(en.explorerTrackLabel(m), isNotEmpty);
        expect(it.explorerTrackLabel(m), isNotEmpty);
      }

      // Formatters
      expect(service.formatValue(ExplorerMetric.pace, 304.0), equals('5:04 /km'));
      expect(service.formatValue(ExplorerMetric.grade, 2.4), equals('+2.4%'));
      expect(service.formatValue(ExplorerMetric.grade, -1.3), equals('-1.3%'));
      expect(service.formatValue(ExplorerMetric.heartRate, 156.2), equals('156 bpm'));
      expect(service.formatValue(ExplorerMetric.efGap, 1.284), equals('1.28 m/min/bpm'));
      expect(service.formatValue(ExplorerMetric.power, 285.0), equals('285 W'));
      expect(service.formatValue(ExplorerMetric.reGap, 0.92), equals('0.92 kg/N'));
      expect(service.formatValue(ExplorerMetric.cadence, 174.0), equals('174 spm'));
      expect(service.formatValue(ExplorerMetric.stepLength, 1.14), equals('1.14 m'));
      expect(service.formatValue(ExplorerMetric.gct, 248.0), equals('248 ms'));
      expect(service.formatValue(ExplorerMetric.flightTime, 95.0), equals('95 ms'));
      expect(service.formatValue(ExplorerMetric.legStiffness, 11.4), equals('11.40 kN/m'));
      expect(service.formatValue(ExplorerMetric.verticalOscillation, 8.6), equals('8.6 cm'));
      expect(service.formatValue(ExplorerMetric.gctBalance, 50.2), equals('50.2% L'));
      expect(service.formatValue(ExplorerMetric.pace, null), equals('—'));

      // Updated Reading Guide reflects free Max-2 explorer in EN & IT
      const guideBuilder = ChartReadingGuideBuilder();
      for (final chartId in ['chart1_explorer', 'chart1_timeseries']) {
        final gEn = guideBuilder.buildGuide(
          chartId: chartId,
          profile: profile,
          runType: SessionRunType.longRun,
          locale: AppLocale.en,
        );
        expect(gEn.whatItShows, contains('1 or 2 tracks'));
        expect(gEn.whatItShows, contains('Pace and GAP'));
        expect(gEn.whatItShows, contains('faster at top'));
        expect(gEn.whatItShows, isNot(contains('↑')));
        expect(gEn.howToReadIt, contains('GAP + Heart Rate'));
        expect(gEn.howToReadIt, contains('||'));
        expect(gEn.howToReadIt, isNot(contains('║')));
        expect(gEn.symbolsLegend.any((item) => item.symbol == '||'), isTrue);
        expect(gEn.symbolsLegend.any((item) => item.symbol.contains('║')), isFalse);

        final gIt = guideBuilder.buildGuide(
          chartId: chartId,
          profile: profile,
          runType: SessionRunType.longRun,
          locale: AppLocale.it,
        );
        expect(gIt.whatItShows, contains('1 o 2 tracce'));
        expect(gIt.whatItShows, contains('Passo e GAP'));
        expect(gIt.whatItShows, contains('più veloce in alto'));
        expect(gIt.whatItShows, isNot(contains('↑')));
        expect(gIt.howToReadIt, contains('GAP + Freq. Cardiaca'));
        expect(gIt.howToReadIt, contains('||'));
        expect(gIt.howToReadIt, isNot(contains('║')));
      }
    });
  });
}
