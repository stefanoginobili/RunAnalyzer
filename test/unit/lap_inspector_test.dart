import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/data/fit/fit_field_scaling.dart';
import 'package:run_analyzer/domain/models/lap_inspector_data.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/lap_inspector_service.dart';
import 'package:run_analyzer/domain/services/signal_cleaner.dart';
import 'package:run_analyzer/domain/services/web_mercator_projection.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';

RawFitActivity _buildSyntheticGpsRun({
  required int count,
  double stepMeters = 3.5,
  double baseLat = 45.4642,
  double baseLon = 9.1900,
  double? Function(int i)? latOverride,
  double? Function(int i)? lonOverride,
  int Function(int i)? elapsedSecOverride,
  double? Function(int i)? altitudeOverride,
  double? Function(int i)? hrOverride,
  double? Function(int i)? powerOverride,
  double? Function(int i)? gctOverride,
  double? Function(int i)? cadenceOverride,
}) {
  final start = DateTime.utc(2026, 12, 9, 8, 0, 0);
  const metersPerDegLat = 111195.0;
  final metersPerDegLon = 111195.0 * math.cos(baseLat * math.pi / 180.0);

  final records = <RawRecord>[];
  double dist = 0.0;
  for (int i = 0; i < count; i++) {
    final tSec = elapsedSecOverride != null ? elapsedSecOverride(i) : i;
    if (i > 0) {
      final dt = math.max(
        1,
        tSec - (elapsedSecOverride != null ? elapsedSecOverride(i - 1) : i - 1),
      );
      dist += stepMeters * dt;
    }
    final defaultLat = baseLat + (i * stepMeters * 0.4) / metersPerDegLat;
    final defaultLon = baseLon + (i * stepMeters * 0.9) / metersPerDegLon;

    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: tSec)),
      latitudeDeg: latOverride != null ? latOverride(i) : defaultLat,
      longitudeDeg: lonOverride != null ? lonOverride(i) : defaultLon,
      distanceM: dist,
      speedMs: stepMeters,
      altitudeM: altitudeOverride != null ? altitudeOverride(i) : 120.0 + (i % 5) * 0.1,
      heartRateBpm: hrOverride != null ? hrOverride(i) : 152.0,
      cadenceSpm: cadenceOverride != null ? cadenceOverride(i) : 176.0,
      powerWatts: powerOverride != null ? powerOverride(i) : 290.0,
      stanceTimeMs: gctOverride != null ? gctOverride(i) : 242.0,
      verticalOscillationMm: 80.0,
      stepLengthMm: 1180.0,
    ));
  }

  final totalDist = dist;
  final totalSec = elapsedSecOverride != null
      ? elapsedSecOverride(count - 1).toDouble()
      : (count - 1).toDouble();

  return RawFitActivity(
    fileName: 'synthetic_gps.fit',
    fileSizeBytes: 2048,
    parsedAt: start,
    records: records,
    laps: [
      RawLap(
        lapIndex: 1,
        startTime: start,
        endTime: start.add(Duration(seconds: totalSec.round())),
        totalElapsedTimeSec: totalSec,
        totalTimerTimeSec: totalSec,
        totalDistanceM: totalDist,
        intensity: 0,
      ),
    ],
  );
}

void main() {
  group('TASK-38 / TASK-39: Stage 1B GPS Hygiene, Projection & LapInspectorService Tests', () {
    const cleaner = SignalCleaner();
    const analyzer = ActivityAnalyzer();
    const inspectorService = LapInspectorService();
    const ingestor = ActivityIngestor();
    final profile = RunnerProfile.defaultReferenceProfile();

    late Uint8List longRunBytes;
    late Uint8List thresholdBytes;

    setUpAll(() {
      longRunBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      thresholdBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
    });

    test('Stage 1B: isCoordSane rejects Null-Island, NaN, out-of-bounds, and FIT 0x7FFFFFFF sentinel', () {
      expect(SignalCleaner.isCoordSane(null, 9.19), isFalse);
      expect(SignalCleaner.isCoordSane(45.46, null), isFalse);
      expect(SignalCleaner.isCoordSane(double.nan, 9.19), isFalse);
      expect(SignalCleaner.isCoordSane(45.46, double.infinity), isFalse);
      expect(SignalCleaner.isCoordSane(90.0, 9.19), isFalse);
      expect(SignalCleaner.isCoordSane(-90.0, 9.19), isFalse);
      expect(SignalCleaner.isCoordSane(45.46, 180.5), isFalse);
      expect(SignalCleaner.isCoordSane(45.46, -180.5), isFalse);
      expect(
        SignalCleaner.isCoordSane(
          FitFieldScaling.decodeSemicircles(0x7FFFFFFF),
          9.19,
        ),
        isFalse,
      );
      // Null-Island exclusion
      expect(SignalCleaner.isCoordSane(0.0, 0.0), isFalse);
      expect(SignalCleaner.isCoordSane(1e-6, -1e-6), isFalse);

      // Valid WGS-84 coordinates including prime meridian crossing
      expect(SignalCleaner.isCoordSane(45.4642, 9.1900), isTrue);
      expect(SignalCleaner.isCoordSane(51.5007, 0.0), isTrue);
    });

    test('Stage 1B Counter-Test: Start-anchor consensus, 500 m/s teleport rejection, tunnel break & <=3s micro-gap', () {
      final raw = _buildSyntheticGpsRun(
        count: 35,
        elapsedSecOverride: (i) => i >= 20 ? i + 25 : i, // 25s tunnel gap at i=20
        latOverride: (i) {
          const base = 45.4642;
          const stepLat = 3.5 / 111195.0;
          if (i == 0) return base + 0.02; // Cold-lock glitch ~2.2 km away at i=0
          if (i == 5) return base + 0.005; // 500m+ teleport spike at i=5 (interpolated cleanly inside <=3s)
          if (i == 6) return 0.0; // Null-Island glitch at i=6
          if (i == 10 || i == 11) return null; // 2-sample (<= 3s) micro-gap
          if (i == 14) return base + 0.006; // Teleport spike inside >3s missing block -> stays rejected
          if (i >= 15 && i <= 17) return null; // 4-sample (> 3s) long dropout
          if (i >= 20) {
            return base + (i + 15) * stepLat; // Re-anchored smoothly on other side of tunnel
          }
          return base + i * stepLat;
        },
        lonOverride: (i) {
          const base = 9.1900;
          const stepLon = 2.0 / (111195.0 * 0.701);
          if (i == 6) return 0.0;
          if (i == 10 || i == 11) return null;
          if (i >= 15 && i <= 17) return null;
          if (i >= 20) return base + (i + 15) * stepLon;
          return base + i * stepLon;
        },
      );

      final cleaned = cleaner.cleanRecords(raw.records);
      // Cold-lock glitch at i=0 rejected cleanly
      expect(cleaned[0].isGpsValid, isFalse);
      expect(cleaned[0].latitudeDeg, isNull);

      // Start-anchor consensus accepts i=1
      expect(cleaned[1].isGpsValid, isTrue);

      // Mid-run 500m teleport spike at i=5 & Null-Island at i=6 rejected (replaced by clean <=3s chord, NOT +0.005 spike)
      expect(cleaned[5].latitudeDeg!, lessThan(45.4650));
      expect(cleaned[6].latitudeDeg!, greaterThan(45.4640));

      // <= 3s micro-gap (indices 10, 11) interpolated smoothly
      expect(cleaned[10].isGpsValid, isTrue);
      expect(cleaned[11].isGpsValid, isTrue);
      expect(cleaned[10].latitudeDeg, isNotNull);

      // Teleport + > 3s gap (indices 14..17) stays rejected & NOT interpolated
      for (int k = 14; k <= 17; k++) {
        expect(cleaned[k].isGpsValid, isFalse);
        expect(cleaned[k].latitudeDeg, isNull);
      }

      // Tunnel re-anchor at i=20 accepted with isGpsTrackBreak = true
      expect(cleaned[20].isGpsValid, isTrue);
      expect(cleaned[20].isGpsTrackBreak, isTrue);

      final quality = cleaner.evaluateGpsTrackQuality(cleaned);
      expect(quality.hasValidGpsTrack, isTrue);
      expect(quality.trackBreakCount, greaterThanOrEqualTo(1));
      // Bounds must NOT be polluted by i=0 (+0.02 deg) or i=5 (+0.005 deg)
      expect(quality.maxLatDeg!, lessThan(45.47));
    });

    test('Stage 1B Indoor Counter-Tests: GPS-less treadmill & < 25m stationary drift yield hasValidGpsTrack == false', () {
      final treadmillRaw = _buildSyntheticGpsRun(
        count: 40,
        latOverride: (_) => null,
        lonOverride: (_) => null,
      );
      final treadmillPrepared = analyzer.prepare(treadmillRaw);
      expect(treadmillPrepared.gpsTrackQuality.hasValidGpsTrack, isFalse);
      expect(treadmillPrepared.gpsTrackQuality.validGpsSampleCount, equals(0));

      // Stationary indoor GPS drift oscillating inside ~10m box (< 25m bbox threshold)
      final driftRaw = _buildSyntheticGpsRun(
        count: 30,
        latOverride: (i) => 45.4642 + ((i % 2 == 0 ? 4.0 : -4.0) / 111195.0),
        lonOverride: (i) => 9.1900 + ((i % 3 == 0 ? 4.0 : -4.0) / 78000.0),
      );
      final driftPrepared = analyzer.prepare(driftRaw);
      expect(driftPrepared.gpsTrackQuality.bboxDiagonalM, lessThan(25.0));
      expect(driftPrepared.gpsTrackQuality.hasValidGpsTrack, isFalse);
    });

    test('Dual-Tier RDP: <=1500 vertices un-simplified, 2000-vertex lap simplified at 1.5m, boundary stitch & WebMercator fitBounds', () {
      // 1. Selected lap <= 1500 stays 100% un-simplified
      final shortRaw = _buildSyntheticGpsRun(count: 120);
      final shortPrepared = analyzer.prepare(shortRaw);
      final shortAnalyzed = analyzer.analyzePrepared(shortPrepared, profile);
      final shortInspector = inspectorService.buildLapInspectorData(
        prepared: shortPrepared,
        activity: shortAnalyzed,
        lapIndex: 1,
      )!;
      expect(shortInspector.selectedLapPolyline.wasSimplified, isFalse);
      expect(
        shortInspector.selectedLapPolyline.renderedVertexCount,
        equals(shortInspector.selectedLapPolyline.rawVertexCount),
      );

      // 2. Synthetic 2000-point lap triggers 1.5m RDP pinning A and B
      final longLapRaw = _buildSyntheticGpsRun(
        count: 2000,
        latOverride: (i) =>
            45.4642 + (i * 3.0 / 111195.0) + math.sin(i * 0.05) * 0.00008,
      );
      final longPrepared = analyzer.prepare(longLapRaw);
      final longAnalyzed = analyzer.analyzePrepared(longPrepared, profile);
      final longInspector = inspectorService.buildLapInspectorData(
        prepared: longPrepared,
        activity: longAnalyzed,
        lapIndex: 1,
      )!;
      expect(longInspector.selectedLapPolyline.wasSimplified, isTrue);
      expect(longInspector.selectedLapPolyline.renderedVertexCount, lessThan(2000));
      expect(
        longInspector.selectedLapPolyline.subSegments.first.first.latitudeDeg,
        closeTo(longInspector.selectedLapPolyline.startPin!.latitudeDeg, 1e-9),
      );
      expect(
        longInspector.selectedLapPolyline.subSegments.last.last.latitudeDeg,
        closeTo(longInspector.selectedLapPolyline.endPin!.latitudeDeg, 1e-9),
      );

      // 3. WebMercatorProjection fitBounds enforces 80.0m min span floor & round-trip
      final tinyFit = WebMercatorProjection.fitBounds(
        bounds: const GeoBounds(
          minLatDeg: 45.46420,
          maxLatDeg: 45.46425,
          minLonDeg: 9.19000,
          maxLonDeg: 9.19005,
        ),
        viewportWidthPx: 480,
        viewportHeightPx: 260,
      );
      expect(tinyFit.zoom, lessThanOrEqualTo(19.0));
      expect(tinyFit.zoom, greaterThan(15.0));

      final px = WebMercatorProjection.latLonToWorldPixel(45.4642, 9.1900, 16.0);
      final geo = WebMercatorProjection.worldPixelToLatLon(px.x, px.y, 16.0);
      expect(geo.latDeg, closeTo(45.4642, 1e-5));
      expect(geo.lonDeg, closeTo(9.1900, 1e-5));
    });

    test('Real Fixtures Audit: Sprint 1-7 Invariance, ±0.01 SplitSummary Identity across all 29+10 laps, RDP & 12m Track Floor', () async {
      // Fixture 1: 24915433799.zip (29 Laps Hilly Long Run)
      final longRaw = ingestor.ingestBytes(longRunBytes, fileName: '24915433799.zip');
      final longPrep = analyzer.prepare(longRaw);
      final longAct = analyzer.analyzePrepared(longPrep, profile);

      expect(longAct.hasValidGpsTrack, isTrue);
      expect(longAct.healthScores.overallScore, equals(84));
      expect(longAct.totalDistanceM / 1000.0, closeTo(28.90, 0.02));
      expect(longAct.aerobicDecouplingPaHrPercent!, closeTo(4.20, 0.05));

      for (final split in longAct.includedLapSummaries) {
        final lapIdx = split.originalLapIndex ?? split.splitIndex;
        final insp = inspectorService.buildLapInspectorData(
          prepared: longPrep,
          activity: longAct,
          lapIndex: lapIdx,
        )!;
        expect(insp.terrain.elevationGainM, closeTo(split.elevationGainM, 0.01));
        expect(insp.terrain.elevationLossM, closeTo(split.elevationLossM, 0.01));
        expect(insp.terrain.avgGradePercent, closeTo(split.avgGradePercent, 0.01));
        expect(
          insp.terrain.maxDownhillGradePercent,
          lessThanOrEqualTo(insp.terrain.avgGradePercent + 1e-9),
        );
        expect(
          insp.terrain.avgGradePercent,
          lessThanOrEqualTo(insp.terrain.maxUphillGradePercent + 1e-9),
        );
        expect(insp.terrain.maxDownhillGradePercent, greaterThanOrEqualTo(-30.0));
        expect(insp.terrain.maxUphillGradePercent, lessThanOrEqualTo(30.0));
        expect(insp.terrain.elevationPlotSpanM, greaterThanOrEqualTo(12.0));
        expect(insp.selectedLapPolyline.wasSimplified, isFalse);
        expect(insp.backgroundRdpApplied, isTrue);
        expect(
          insp.totalRenderedBackgroundVertices,
          lessThan(insp.totalRawBackgroundVertices),
        );
      }

      // Fixture 2: 25271317917.zip (4x1600m Structured Track)
      final threshCtrl = AppController(storage: InMemoryStorageAdapter());
      await threshCtrl.profileRepo.initialize();
      threshCtrl.ingestAndAnalyzeBytes(
        thresholdBytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );
      final threshActive = threshCtrl.analyzedActivity!;
      expect(threshActive.hasValidGpsTrack, isTrue);
      expect(threshActive.healthScores.overallScore, equals(71));
      expect(threshActive.totalDistanceM / 1000.0, closeTo(6.38, 0.02));
      expect(threshActive.aerobicDecouplingPaHrPercent!, closeTo(0.80, 0.05));

      // Check Lap 2 flat track floor & 3-layer hierarchy & closed-loop overlap
      final revBeforeOpen = threshCtrl.analysisRevision;
      threshCtrl.openLapInspector(2);
      expect(threshCtrl.analysisRevision, equals(revBeforeOpen));
      final lap2Data = threshCtrl.inspectedLapData!;
      expect(lap2Data.includedLapPosition, equals(1));
      expect(lap2Data.includedLapCount, equals(4));
      expect(lap2Data.hasPreviousIncludedLap, isFalse);
      expect(lap2Data.hasNextIncludedLap, isTrue);
      expect(lap2Data.terrain.elevationPlotSpanM, greaterThanOrEqualTo(12.0));
      expect(lap2Data.includedContextPolylines.length, equals(3)); // L4, L6, L8
      expect(lap2Data.excludedContextPolylines.length, equals(6)); // L1,3,5,7,9,10
      expect(lap2Data.selectedLapPolyline.chevrons, isNotEmpty);
      expect(lap2Data.selectedLapPolyline.isClosedLoopOverlap, isTrue);
      expect(
        lap2Data.selectedLapPolyline.subSegments.first.first.isRenderStitch,
        isTrue,
      );

      // Stepping across non-contiguous included laps: L2 -> L4 -> L6 -> L8 with zero re-analysis
      threshCtrl.stepInspectedLap(1);
      expect(threshCtrl.inspectedLapIndex, equals(4));
      threshCtrl.stepInspectedLap(1);
      expect(threshCtrl.inspectedLapIndex, equals(6));
      threshCtrl.stepInspectedLap(1);
      expect(threshCtrl.inspectedLapIndex, equals(8));
      expect(threshCtrl.inspectedLapData!.hasNextIncludedLap, isFalse);
      expect(threshCtrl.analysisRevision, equals(revBeforeOpen));

      // Check All-10-Lap ±0.01 identity on 25271317917.zip
      threshCtrl.selectAllLaps();
      final threshAll = threshCtrl.analyzedActivity!;
      final threshPrep = threshCtrl.preparedActivity!;
      for (final split in threshAll.includedLapSummaries) {
        final lapIdx = split.originalLapIndex ?? split.splitIndex;
        final insp = inspectorService.buildLapInspectorData(
          prepared: threshPrep,
          activity: threshAll,
          lapIndex: lapIdx,
        )!;
        expect(insp.terrain.elevationGainM, closeTo(split.elevationGainM, 0.01));
        expect(insp.terrain.elevationLossM, closeTo(split.elevationLossM, 0.01));
        expect(insp.terrain.avgGradePercent, closeTo(split.avgGradePercent, 0.01));
      }
      // Verify L/R GCT Balance overlay framing on real 4x1600m track fixture (25271317917.zip)
      final trackLap2 = inspectorService.buildLapInspectorData(
        prepared: threshPrep,
        activity: threshAll,
        lapIndex: 2,
      )!;
      final gctBalStats = trackLap2.overlayStats[LapOverlayMetric.gctBalance]!;
      expect(gctBalStats.isAvailable, isTrue);
      expect(gctBalStats.isInvertedAxis, isFalse);
      expect(gctBalStats.axisMin, lessThanOrEqualTo(49.5));
      expect(gctBalStats.axisMax, greaterThanOrEqualTo(50.5));
    });

    test('Coloring Bands, Dynamic Pace Brackets, Axis Orientations, FIFO Reducer, Sensor Flags & Scrub Resolver', () {
      // 1. Grade 5-band classification
      expect(LapInspectorService.classifyGradeBand(-4.5), GradeColorBand.steepDownhill);
      expect(LapInspectorService.classifyGradeBand(-4.0), GradeColorBand.moderateDownhill);
      expect(LapInspectorService.classifyGradeBand(-1.5), GradeColorBand.flat);
      expect(LapInspectorService.classifyGradeBand(1.5), GradeColorBand.flat);
      expect(LapInspectorService.classifyGradeBand(2.5), GradeColorBand.moderateUphill);
      expect(LapInspectorService.classifyGradeBand(4.1), GradeColorBand.steepUphill);

      // 2. Profile + SessionRunType dynamic Pace target brackets & band classification
      final cvBracket = LapInspectorService.buildPaceTargetBracket(
        profile,
        SessionRunType.tempoThreshold,
      );
      expect(cvBracket.fastTargetPaceSecPerKm.round(), equals(264)); // 4:24 /km
      expect(cvBracket.slowTargetPaceSecPerKm.round(), equals(286)); // 4:46 /km

      final llBracket = LapInspectorService.buildPaceTargetBracket(
        profile,
        SessionRunType.longRun,
      );
      expect(llBracket.fastTargetPaceSecPerKm.round(), equals(302)); // 5:02 /km
      expect(llBracket.slowTargetPaceSecPerKm.round(), equals(344)); // 5:44 /km

      expect(
        LapInspectorService.classifyPaceBand(1.5, profile, SessionRunType.tempoThreshold),
        PaceColorBand.stopSlow,
      );
      expect(
        LapInspectorService.classifyPaceBand(3.75, profile, SessionRunType.tempoThreshold),
        PaceColorBand.onTarget, // ~4:26 /km inside CV target
      );

      // 3. Max-2 FIFO overlay reducer
      var overlays = <LapOverlayMetric>[
        LapOverlayMetric.pace,
        LapOverlayMetric.gap,
      ];
      overlays = LapInspectorService.toggleOverlayFifo(
        overlays,
        LapOverlayMetric.heartRate,
      );
      expect(overlays, [LapOverlayMetric.gap, LapOverlayMetric.heartRate]);
      overlays = LapInspectorService.toggleOverlayFifo(
        overlays,
        LapOverlayMetric.kLeg,
      );
      expect(overlays, [LapOverlayMetric.heartRate, LapOverlayMetric.kLeg]);
      overlays = LapInspectorService.toggleOverlayFifo(
        overlays,
        LapOverlayMetric.heartRate,
      );
      expect(overlays, [LapOverlayMetric.kLeg]);

      // 4. Missing-sensor availability + axis orientations + scrub GPS dropout fallback
      // 80s run with GPS dropout at i=15..65 (center i=40 is 25s / 87.5m from both anchors -> hides beacon)
      // plus 6s short dropout at i=4..9? Let's test i=70..75 (6s <= 15s -> nearest-valid fallback!)
      final missingSensorRaw = _buildSyntheticGpsRun(
        count: 85,
        hrOverride: (_) => null,
        powerOverride: (_) => null,
        gctOverride: (_) => null,
        latOverride: (i) =>
            ((i >= 15 && i <= 65) || (i >= 70 && i <= 75))
                ? null
                : 45.4642 + (i * 3.5 / 111195.0),
        lonOverride: (i) =>
            ((i >= 15 && i <= 65) || (i >= 70 && i <= 75))
                ? null
                : 9.1900 + (i * 3.5 / 78000.0),
      );
      final prep = analyzer.prepare(missingSensorRaw);
      final act = analyzer.analyzePrepared(prep, profile);
      final data = inspectorService.buildLapInspectorData(
        prepared: prep,
        activity: act,
        lapIndex: 1,
      )!;

      expect(data.overlayStats[LapOverlayMetric.pace]!.isInvertedAxis, isTrue);
      expect(data.overlayStats[LapOverlayMetric.gap]!.isInvertedAxis, isTrue);
      expect(data.overlayStats[LapOverlayMetric.gct]!.isInvertedAxis, isFalse);
      expect(data.overlayStats[LapOverlayMetric.heartRate]!.isAvailable, isFalse);
      expect(data.overlayStats[LapOverlayMetric.power]!.isAvailable, isFalse);
      expect(data.overlayStats[LapOverlayMetric.gct]!.isAvailable, isFalse);
      expect(data.overlayStats[LapOverlayMetric.gctBalance]!.isAvailable, isFalse);
      expect(data.overlayStats[LapOverlayMetric.kLeg]!.isAvailable, isFalse);
      expect(data.overlayStats[LapOverlayMetric.cadence]!.isAvailable, isTrue);
      expect(data.overlayStats[LapOverlayMetric.grade]!.isAvailable, isTrue);
      expect(data.overlayStats[LapOverlayMetric.grade]!.axisMin, lessThanOrEqualTo(-3.0));
      expect(data.overlayStats[LapOverlayMetric.grade]!.axisMax, greaterThanOrEqualTo(3.0));

      // Scrub at start interpolates GPS smoothly
      final startSnap = LapInspectorService.resolveScrub(data, 0.02)!;
      expect(startSnap.hasBeacon, isTrue);
      expect(startSnap.beaconLatDeg, isNotNull);

      // Scrub inside short 6s dropout (i=72, within ±15s / ±75m) resolves nearest valid anchor
      final shortGapSnap = LapInspectorService.resolveScrub(data, 72 / 84)!;
      expect(shortGapSnap.hasBeacon, isTrue);
      expect(shortGapSnap.beaconLatDeg, isNotNull);

      // Scrub at center of 51s dropout (i=40, >15s & >75m from edges) hides beacon cleanly
      final middleSnap = LapInspectorService.resolveScrub(data, 40 / 84)!;
      expect(middleSnap.hasBeacon, isFalse);
      expect(middleSnap.nearestSample.altitudeM.isFinite, isTrue);
    });

    test('MapTileStyle endpoints are 100% API-key-free (no CARTO basemaps)', () {
      for (final style in MapTileStyle.values) {
        final url = style.tileUrl(15, 17238, 11706);
        expect(url.toLowerCase(), isNot(contains('cartocdn')));
        expect(url.toLowerCase(), isNot(contains('carto.com')));
        expect(url.toLowerCase(), isNot(contains('apikey')));
      }
      expect(
        MapTileStyle.darkMatter.tileUrl(15, 17238, 11706),
        equals('https://tile.openstreetmap.org/15/17238/11706.png'),
      );
      expect(MapTileStyle.darkMatter.usesDarkColorFilter, isTrue);
      expect(MapTileStyle.darkMatter.attributionText, equals('© OpenStreetMap contributors'));
      expect(MapTileStyle.osm.usesDarkColorFilter, isFalse);
      expect(MapTileStyle.topo.usesDarkColorFilter, isFalse);
    });
  });
}
