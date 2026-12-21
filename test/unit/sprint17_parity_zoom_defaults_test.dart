import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/chart_zoom_viewport.dart';
import 'package:run_analyzer/domain/models/explorer_metric.dart';
import 'package:run_analyzer/domain/models/heuristic_phase_detection.dart';
import 'package:run_analyzer/domain/models/lap_inspector_data.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/explorer_track_service.dart';
import 'package:run_analyzer/domain/services/lap_inspector_service.dart';
import 'package:run_analyzer/platform/file_picker_adapter.dart';
import 'package:run_analyzer/state/app_controller.dart';

class _ControlledFilePicker implements FilePickerAdapter {
  final Future<PickedActivityFile?> Function(
    void Function(String fileName)? onFileSelected,
  ) handler;

  _ControlledFilePicker(this.handler);

  @override
  Future<PickedActivityFile?> pickActivityFile({
    void Function(String fileName)? onFileSelected,
  }) =>
      handler(onFileSelected);
}

RawFitActivity _buildSyntheticFit({
  required String fileName,
  required List<RawRecord> records,
  required List<RawLap> laps,
}) {
  return RawFitActivity(
    fileName: fileName,
    fileSizeBytes: records.length * 64,
    parsedAt: DateTime.utc(2026, 12, 20, 9, 0, 0),
    records: records,
    laps: laps,
  );
}

ExplorerTrackAvailability _eAvail(ExplorerMetric m, bool on) =>
    ExplorerTrackAvailability(
      metric: m,
      isAvailable: on,
      missingElevation: !on && m.requiresElevation,
      validSampleCount: on ? 12 : 0,
    );

LapOverlayStreamStats _lStat(LapOverlayMetric m, bool on) =>
    LapOverlayStreamStats(
      metric: m,
      isAvailable: on,
      validCount: on ? 12 : 0,
      isInvertedAxis: m.isInvertedAxis,
      dataMin: 0.0,
      dataMax: 1.0,
      axisMin: 0.0,
      axisMax: 1.0,
    );

LapInspectorData _withOverlayStats(
  LapInspectorData base,
  Set<LapOverlayMetric> enabled,
) {
  return LapInspectorData(
    lapIndex: base.lapIndex,
    includedLapPosition: base.includedLapPosition,
    includedLapCount: base.includedLapCount,
    hasPreviousIncludedLap: base.hasPreviousIncludedLap,
    hasNextIncludedLap: base.hasNextIncludedLap,
    hasValidGpsTrack: base.hasValidGpsTrack,
    hasLapValidGps: base.hasLapValidGps,
    gpsTrackQuality: base.gpsTrackQuality,
    terrain: base.terrain,
    profileSamples: base.profileSamples,
    overlayStats: {
      for (final m in LapOverlayMetric.values) m: _lStat(m, enabled.contains(m)),
    },
    paceTargetBracket: base.paceTargetBracket,
    selectedLapPolyline: base.selectedLapPolyline,
    includedContextPolylines: base.includedContextPolylines,
    excludedContextPolylines: base.excludedContextPolylines,
    selectedLapBounds: base.selectedLapBounds,
    fullRunBounds: base.fullRunBounds,
    totalRawBackgroundVertices: base.totalRawBackgroundVertices,
    totalRenderedBackgroundVertices: base.totalRenderedBackgroundVertices,
    backgroundRdpApplied: base.backgroundRdpApplied,
  );
}

void main() {
  const ingestor = ActivityIngestor();
  const analyzer = ActivityAnalyzer();
  const explorer = ExplorerTrackService();
  const inspector = LapInspectorService();
  final profile = RunnerProfile.defaultReferenceProfile();

  late Uint8List longBytes;
  late Uint8List threshBytes;
  late Uint8List tcxBytes;
  late PreparedRawActivity longPrep;
  late var longAct = analyzer.analyzePrepared(longPrep, profile);
  late PreparedRawActivity threshPrep;
  late var threshAct = analyzer.analyzePrepared(threshPrep, profile);
  late PreparedRawActivity tcxPrep;
  late var tcxAct = analyzer.analyzePrepared(tcxPrep, profile);

  setUpAll(() {
    longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
    threshBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
    tcxBytes = File('test/fixtures/25136401457.zip').readAsBytesSync();

    longPrep = analyzer.prepare(
      ingestor.ingestBytes(longBytes, fileName: '24915433799.zip'),
    );
    longAct = analyzer.analyzePrepared(longPrep, profile);

    threshPrep = analyzer.prepare(
      ingestor.ingestBytes(threshBytes, fileName: '25271317917.zip'),
    );
    threshAct = analyzer.analyzePrepared(threshPrep, profile);

    tcxPrep = analyzer.prepare(
      ingestor.ingestBytes(tcxBytes, fileName: '25136401457.zip'),
    );
    tcxAct = analyzer.analyzePrepared(tcxPrep, profile);
  });

  group('Sprint 17 TASK-87: Canonical 15-Metric Lap Inspector Parity', () {
    test('LapOverlayMetric matches ExplorerMetric 1-to-1 order, inversion & elevation guards', () {
      expect(LapOverlayMetric.values.length, equals(15));
      expect(ExplorerMetric.values.length, equals(15));
      for (int i = 0; i < 15; i++) {
        final lm = LapOverlayMetric.values[i];
        final em = ExplorerMetric.values[i];
        final expectedName = em == ExplorerMetric.legStiffness ? 'kLeg' : em.name;
        expect(lm.name, equals(expectedName));
        expect(lm.isInvertedAxis, equals(em.isInvertedAxis));
        expect(lm.requiresElevation, equals(em.requiresElevation));
      }
      expect(
        LapOverlayMetric.values.where((m) => m.requiresElevation).toList(),
        equals([LapOverlayMetric.gap, LapOverlayMetric.grade]),
      );
    });

    test('Real fixtures: 15/15 FIT RD+Power enabled; TCX enables exact 7/15 and disables 8/15', () {
      final longData = inspector.buildLapInspectorData(
        prepared: longPrep,
        activity: longAct,
        lapIndex: 1,
      )!;
      expect(
        longData.overlayStats.values.where((s) => s.isAvailable).length,
        equals(15),
      );
      expect(
        LapInspectorService.defaultOverlaysFor(longData),
        equals([LapOverlayMetric.pace, LapOverlayMetric.heartRate]),
      );
      expect(
        explorer.defaultTracksFor(explorer.resolveAvailability(longAct)),
        equals([ExplorerMetric.pace, ExplorerMetric.heartRate]),
      );

      final threshWorkLap = threshAct.includedLaps.first.lapIndex;
      final threshData = inspector.buildLapInspectorData(
        prepared: threshPrep,
        activity: threshAct,
        lapIndex: threshWorkLap,
      )!;
      expect(
        threshData.overlayStats.values.where((s) => s.isAvailable).length,
        equals(15),
      );

      final tcxData = inspector.buildLapInspectorData(
        prepared: tcxPrep,
        activity: tcxAct,
        lapIndex: 1,
      )!;
      final tcxEnabled = [
        for (final m in LapOverlayMetric.values)
          if (tcxData.overlayStats[m]?.isAvailable == true) m,
      ];
      final tcxDisabled = [
        for (final m in LapOverlayMetric.values)
          if (tcxData.overlayStats[m]?.isAvailable != true) m,
      ];
      expect(
        tcxEnabled,
        equals([
          LapOverlayMetric.pace,
          LapOverlayMetric.gap,
          LapOverlayMetric.grade,
          LapOverlayMetric.heartRate,
          LapOverlayMetric.efGap,
          LapOverlayMetric.cadence,
          LapOverlayMetric.stepLength,
        ]),
      );
      expect(
        tcxDisabled,
        equals([
          LapOverlayMetric.power,
          LapOverlayMetric.reGap,
          LapOverlayMetric.gct,
          LapOverlayMetric.flightTime,
          LapOverlayMetric.kLeg,
          LapOverlayMetric.verticalOscillation,
          LapOverlayMetric.gctBalance,
          LapOverlayMetric.hipDrivePercent,
        ]),
      );
      expect(
        LapInspectorService.defaultOverlaysFor(tcxData),
        equals([LapOverlayMetric.pace, LapOverlayMetric.heartRate]),
      );
    });

    test('Lap-clamped smoothing prevents cross-lap bleed & enforces v >= 1.80 m/s pause gating', () {
      final t0 = DateTime.utc(2026, 12, 20, 8, 0, 0);
      final records = <RawRecord>[
        for (int i = 0; i < 40; i++)
          RawRecord(
            timestamp: t0.add(Duration(seconds: i)),
            distanceM: i < 19 ? i * 3.0 : 57.0 + (i - 19) * 3.5,
            speedMs: (i >= 8 && i <= 11) ? 0.8 : (i < 19 ? 3.0 : 3.5),
            altitudeM: 100.0 + i * 0.1,
            heartRateBpm: i < 19 ? 140.0 : 180.0,
            powerWatts: i < 19 ? 220.0 : 340.0,
            cadenceSpm: i < 19 ? 170.0 : 188.0,
            stanceTimeMs: i < 19 ? 240.0 : 200.0,
            verticalOscillationMm: i < 19 ? 90.0 : 75.0,
            stepLengthMm: i < 19 ? 1050.0 : 1150.0,
            stanceTimeBalancePercent: 50.2,
          ),
      ];
      final prep = analyzer.prepare(
        _buildSyntheticFit(
          fileName: 'two_lap_bleed_and_pause.fit',
          records: records,
          laps: [
            RawLap(
              lapIndex: 1,
              startTime: t0,
              endTime: t0.add(const Duration(seconds: 19)),
              totalElapsedTimeSec: 19.0,
              totalTimerTimeSec: 19.0,
              totalDistanceM: 57.0,
              intensity: 0,
            ),
            RawLap(
              lapIndex: 2,
              startTime: t0.add(const Duration(seconds: 19)),
              endTime: t0.add(const Duration(seconds: 39)),
              totalElapsedTimeSec: 20.0,
              totalTimerTimeSec: 20.0,
              totalDistanceM: 70.0,
              intensity: 0,
            ),
          ],
        ),
      );
      final act = analyzer.analyzePrepared(prep, profile);
      final lap1 = inspector.buildLapInspectorData(
        prepared: prep,
        activity: act,
        lapIndex: 1,
      )!;
      final lap2 = inspector.buildLapInspectorData(
        prepared: prep,
        activity: act,
        lapIndex: 2,
      )!;

      // Lap 1 tail must never bleed lap 2 HR (180) or power (340)
      expect(lap1.profileSamples.last.smoothed3sHeartRateBpm, closeTo(140.0, 0.01));
      expect(lap1.profileSamples.last.smoothed5sPowerWatts, closeTo(220.0, 0.01));
      expect(lap2.profileSamples.first.smoothed3sHeartRateBpm, closeTo(180.0, 0.01));
      expect(lap2.profileSamples.first.smoothed5sPowerWatts, closeTo(340.0, 0.01));

      // Pause sample (i=9, speed=0.8 m/s < 1.80) emits null for all 6 speed-gated streams
      final pause = lap1.profileSamples.firstWhere((s) => s.rawElapsedSec == 9.0);
      expect(pause.smoothed5sPaceSecPerKm, isNull);
      expect(pause.smoothed5sGapPaceSecPerKm, isNull);
      expect(pause.smoothed5sEfGap, isNull);
      expect(pause.smoothed5sReGap, isNull);
      expect(pause.smoothed5sStepLengthM, isNull);
      expect(pause.smoothed5sFlightTimeMs, isNull);

      // Un-gated streams remain finite during the stop
      expect(pause.smoothed3sHeartRateBpm, closeTo(140.0, 0.01));
      expect(pause.smoothed5sPowerWatts, closeTo(220.0, 0.01));
      expect(pause.smoothed5sCadenceSpm, closeTo(170.0, 0.01));
      expect(pause.smoothed5sStanceTimeMs, closeTo(240.0, 0.01));
      expect(pause.smoothed5sVerticalOscillationCm, closeTo(9.0, 0.01));
      expect(pause.smoothed5sStanceTimeBalancePercent, closeTo(50.2, 0.01));
    });

    test('Indoor null & zero-filled altitude disable ONLY gap/grade while keeping efGap/reGap enabled', () {
      for (final zeroFilled in [false, true]) {
        final t0 = DateTime.utc(2026, 12, 20, 8, 0, 0);
        final prep = analyzer.prepare(
          _buildSyntheticFit(
            fileName: zeroFilled ? 'indoor_zero.fit' : 'indoor_null.fit',
            records: [
              for (int i = 0; i < 30; i++)
                RawRecord(
                  timestamp: t0.add(Duration(seconds: i)),
                  distanceM: i * 3.2,
                  speedMs: 3.2,
                  altitudeM: zeroFilled ? 0.0 : null,
                  heartRateBpm: 152.0,
                  powerWatts: 270.0,
                  cadenceSpm: 176.0,
                  stanceTimeMs: 225.0,
                  verticalOscillationMm: 82.0,
                  stepLengthMm: 1090.0,
                ),
            ],
            laps: [
              RawLap(
                lapIndex: 1,
                startTime: t0,
                endTime: t0.add(const Duration(seconds: 29)),
                totalElapsedTimeSec: 29.0,
                totalTimerTimeSec: 29.0,
                totalDistanceM: 29 * 3.2,
                intensity: 0,
              ),
            ],
          ),
        );
        final act = analyzer.analyzePrepared(prep, profile);
        final data = inspector.buildLapInspectorData(
          prepared: prep,
          activity: act,
          lapIndex: 1,
        )!;
        expect(data.overlayStats[LapOverlayMetric.gap]!.isAvailable, isFalse);
        expect(data.overlayStats[LapOverlayMetric.grade]!.isAvailable, isFalse);
        expect(data.overlayStats[LapOverlayMetric.efGap]!.isAvailable, isTrue);
        expect(data.overlayStats[LapOverlayMetric.reGap]!.isAvailable, isTrue);
        expect(
          LapInspectorService.defaultOverlaysFor(data),
          equals([LapOverlayMetric.pace, LapOverlayMetric.heartRate]),
        );
      }
    });

    test('Single-point smearing counter-test & exact §20.1.1 minimum axis spans', () {
      final t0 = DateTime.utc(2026, 12, 20, 8, 0, 0);
      final prep = analyzer.prepare(
        _buildSyntheticFit(
          fileName: 'single_point_and_flat_spans.fit',
          records: [
            for (int i = 0; i < 20; i++)
              RawRecord(
                timestamp: t0.add(Duration(seconds: i)),
                distanceM: i * 3.2,
                speedMs: 3.2,
                altitudeM: 50.0 + i * 0.05,
                // Single valid HR/Power/GCT/VO sample at i=10 must NOT smear to >=2
                heartRateBpm: i == 10 ? 150.0 : null,
                powerWatts: i == 10 ? 250.0 : null,
                cadenceSpm: 176.0,
                stanceTimeMs: i == 10 ? 220.0 : null,
                verticalOscillationMm: i == 10 ? 80.0 : null,
                stepLengthMm: 1090.0,
                stanceTimeBalancePercent: 50.0,
              ),
          ],
          laps: [
            RawLap(
              lapIndex: 1,
              startTime: t0,
              endTime: t0.add(const Duration(seconds: 19)),
              totalElapsedTimeSec: 19.0,
              totalTimerTimeSec: 19.0,
              totalDistanceM: 19 * 3.2,
              intensity: 0,
            ),
          ],
        ),
      );
      final act = analyzer.analyzePrepared(prep, profile);
      final data = inspector.buildLapInspectorData(
        prepared: prep,
        activity: act,
        lapIndex: 1,
      )!;

      // Single-point metrics must be unavailable despite 3s/5s smoothing window
      for (final m in [
        LapOverlayMetric.heartRate,
        LapOverlayMetric.efGap,
        LapOverlayMetric.power,
        LapOverlayMetric.reGap,
        LapOverlayMetric.gct,
        LapOverlayMetric.flightTime,
        LapOverlayMetric.kLeg,
        LapOverlayMetric.verticalOscillation,
      ]) {
        expect(data.overlayStats[m]!.isAvailable, isFalse, reason: '$m smeared!');
        expect(data.overlayStats[m]!.validCount, equals(0));
      }

      // Constant multi-point streams honor exact §20.1.1 minimum axis spans
      double span(LapOverlayMetric m) =>
          data.overlayStats[m]!.axisMax - data.overlayStats[m]!.axisMin;
      expect(span(LapOverlayMetric.pace), closeTo(30.0, 1e-6));
      expect(span(LapOverlayMetric.gap), closeTo(30.0, 1e-6));
      expect(span(LapOverlayMetric.cadence), closeTo(10.0, 1e-6));
      expect(span(LapOverlayMetric.stepLength), closeTo(0.10, 1e-6));
      expect(data.overlayStats[LapOverlayMetric.grade]!.axisMin, lessThanOrEqualTo(-3.0));
      expect(data.overlayStats[LapOverlayMetric.grade]!.axisMax, greaterThanOrEqualTo(3.0));
      expect(data.overlayStats[LapOverlayMetric.gctBalance]!.axisMin, lessThanOrEqualTo(49.5));
      expect(data.overlayStats[LapOverlayMetric.gctBalance]!.axisMax, greaterThanOrEqualTo(50.5));

      // Second synthetic run covering constant efGap/reGap/flightTime/VO/hr/power/gct/kLeg
      final fullPrep = analyzer.prepare(
        _buildSyntheticFit(
          fileName: 'constant_all_spans.fit',
          records: [
            for (int i = 0; i < 20; i++)
              RawRecord(
                timestamp: t0.add(Duration(seconds: i)),
                distanceM: i * 3.2,
                speedMs: 3.2,
                altitudeM: 50.0,
                heartRateBpm: 150.0,
                powerWatts: 280.0,
                cadenceSpm: 176.0,
                stanceTimeMs: 220.0,
                verticalOscillationMm: 80.0,
                stepLengthMm: 1090.0,
                stanceTimeBalancePercent: 50.0,
              ),
          ],
          laps: [
            RawLap(
              lapIndex: 1,
              startTime: t0,
              endTime: t0.add(const Duration(seconds: 19)),
              totalElapsedTimeSec: 19.0,
              totalTimerTimeSec: 19.0,
              totalDistanceM: 19 * 3.2,
              intensity: 0,
            ),
          ],
        ),
      );
      final fullData = inspector.buildLapInspectorData(
        prepared: fullPrep,
        activity: analyzer.analyzePrepared(fullPrep, profile),
        lapIndex: 1,
      )!;
      double fSpan(LapOverlayMetric m) =>
          fullData.overlayStats[m]!.axisMax - fullData.overlayStats[m]!.axisMin;
      expect(fSpan(LapOverlayMetric.heartRate), closeTo(10.0, 1e-6));
      expect(fSpan(LapOverlayMetric.efGap), closeTo(0.15, 1e-6));
      expect(fSpan(LapOverlayMetric.power), closeTo(30.0, 1e-6));
      expect(fSpan(LapOverlayMetric.reGap), closeTo(0.05, 1e-6));
      expect(fSpan(LapOverlayMetric.gct), closeTo(20.0, 1e-6));
      expect(fSpan(LapOverlayMetric.flightTime), closeTo(15.0, 1e-6));
      expect(fSpan(LapOverlayMetric.kLeg), closeTo(2.0, 1e-6));
      expect(fSpan(LapOverlayMetric.verticalOscillation), closeTo(1.0, 1e-6));
    });
  });

  group('Sprint 17 TASK-87: Shared 6-Step Default Fallback Chain', () {
    test('All 6 fallback branches plus empty match identically across Chart 1 and Lap Inspector', () {
      final base = inspector.buildLapInspectorData(
        prepared: longPrep,
        activity: longAct,
        lapIndex: 1,
      )!;

      final cases = <(String, Set<ExplorerMetric>, Set<LapOverlayMetric>, List<String>)>[
        (
          '1. outdoor with HR -> [pace, heartRate]',
          {ExplorerMetric.pace, ExplorerMetric.heartRate, ExplorerMetric.gap},
          {LapOverlayMetric.pace, LapOverlayMetric.heartRate, LapOverlayMetric.gap},
          ['pace', 'heartRate'],
        ),
        (
          '2. outdoor no HR -> [pace, gap]',
          {ExplorerMetric.pace, ExplorerMetric.gap},
          {LapOverlayMetric.pace, LapOverlayMetric.gap},
          ['pace', 'gap'],
        ),
        (
          '3. indoor no HR -> [pace]',
          {ExplorerMetric.pace, ExplorerMetric.power},
          {LapOverlayMetric.pace, LapOverlayMetric.power},
          ['pace'],
        ),
        (
          '4. stationary HR-only -> [heartRate]',
          {ExplorerMetric.heartRate, ExplorerMetric.cadence},
          {LapOverlayMetric.heartRate, LapOverlayMetric.cadence},
          ['heartRate'],
        ),
        (
          '5. gap-only -> [gap]',
          {ExplorerMetric.gap, ExplorerMetric.grade},
          {LapOverlayMetric.gap, LapOverlayMetric.grade},
          ['gap'],
        ),
        (
          '6a. first available -> [power]',
          {ExplorerMetric.power, ExplorerMetric.gct},
          {LapOverlayMetric.power, LapOverlayMetric.gct},
          ['power'],
        ),
        (
          '6b. none available -> []',
          const {},
          const {},
          const [],
        ),
      ];

      for (final (label, eSet, lSet, expected) in cases) {
        final eDefaults = explorer
            .defaultTracksFor({
              for (final m in ExplorerMetric.values) m: _eAvail(m, eSet.contains(m)),
            })
            .map((m) => m.name)
            .toList();
        final lDefaults =
            LapInspectorService.defaultOverlaysFor(_withOverlayStats(base, lSet))
                .map((m) => m.name)
                .toList();
        expect(eDefaults, equals(expected), reason: 'Chart 1 failed: $label');
        expect(lDefaults, equals(expected), reason: 'Inspector failed: $label');
      }

      // Unified {pace, gap} axis still activates in either order when user pairs them
      expect(
        LapInspectorService.isUnifiedPaceGapPair(
          const [LapOverlayMetric.pace, LapOverlayMetric.gap],
        ),
        isTrue,
      );
      expect(
        LapInspectorService.isUnifiedPaceGapPair(
          const [LapOverlayMetric.gap, LapOverlayMetric.pace],
        ),
        isTrue,
      );
      expect(
        explorer.isUnifiedPaceGapPair(
          const [ExplorerMetric.gap, ExplorerMetric.pace],
        ),
        isTrue,
      );
    });
  });

  group('Sprint 17 TASK-87: ChartZoomViewport1D 16.0x & Scrub Sync', () {
    test('identity stays capped at 10.0x while identity16 reaches 16.0x with exact focal & scrub math', () {
      final v10 = ChartZoomViewport1D.identity.zoomAtAnchor(
        nextZoom: 25.0,
        anchorFraction: 0.4,
      );
      expect(v10.zoom, equals(10.0));
      expect(v10.canZoomIn, isFalse);
      expect(v10.reset(), equals(ChartZoomViewport1D.identity));
      expect(v10.reset().maxZoomLimit, equals(10.0));

      final v16 = ChartZoomViewport1D.identity16.zoomAtAnchor(
        nextZoom: 25.0,
        anchorFraction: 0.35,
      );
      expect(v16.zoom, equals(16.0));
      expect(v16.visibleSpan, closeTo(1.0 / 16.0, 1e-12));
      expect(v16.canZoomIn, isFalse);
      expect(v16.reset(), equals(ChartZoomViewport1D.identity16));
      expect(v16.reset().maxZoomLimit, equals(16.0));

      // Pan bounds strictly clamped to [0.0, 1 - 1/16]
      expect(v16.panByNormalizedDelta(50.0).clampedViewStart, equals(0.0));
      expect(
        v16.panByNormalizedDelta(-50.0).clampedViewStart,
        closeTo(15.0 / 16.0, 1e-12),
      );

      // Focal invariance & exact zoom-aware GPS scrub mapping at 3x / 8x / 16x
      final data = inspector.buildLapInspectorData(
        prepared: longPrep,
        activity: longAct,
        lapIndex: 1,
      )!;
      for (final targetZoom in [3.0, 8.0, 16.0]) {
        const anchor = 0.37;
        final vp = ChartZoomViewport1D.identity16.zoomAtAnchor(
          nextZoom: targetZoom,
          anchorFraction: anchor,
        );
        final uAnchor = vp.fromViewportFraction(anchor);
        expect(vp.toViewportFraction(uAnchor), closeTo(anchor, 1e-12));

        const uPlot = 0.62;
        final uLap = vp.fromViewportFraction(uPlot);
        final expectedULap = vp.clampedViewStart + uPlot / vp.zoom;
        expect(uLap, closeTo(expectedULap, 1e-12));

        final mapped = LapInspectorService.resolveScrub(data, uLap)!;
        final direct = LapInspectorService.resolveScrub(data, expectedULap)!;
        expect(mapped.beaconLatDeg, equals(direct.beaconLatDeg));
        expect(mapped.beaconLonDeg, equals(direct.beaconLonDeg));
      }
    });
  });

  group('Sprint 17 TASK-87 & TASK-89: AppController Lifecycle', () {
    test('Lazy lap overlay init preserves custom selection & intentional 0-overlay empty state', () {
      final ctrl = AppController();
      ctrl.ingestAndAnalyzeBytes(longBytes, '24915433799.zip');
      expect(ctrl.activeLapOverlays, isEmpty);

      // First open lazily initializes [pace, heartRate] via defaultOverlaysFor
      ctrl.openLapInspector(1);
      expect(
        ctrl.activeLapOverlays,
        equals([LapOverlayMetric.pace, LapOverlayMetric.heartRate]),
      );

      // User changes selection -> stepping laps preserves selection
      ctrl.toggleLapOverlay(LapOverlayMetric.cadence);
      expect(
        ctrl.activeLapOverlays,
        equals([LapOverlayMetric.heartRate, LapOverlayMetric.cadence]),
      );
      ctrl.stepInspectedLap(1);
      expect(
        ctrl.activeLapOverlays,
        equals([LapOverlayMetric.heartRate, LapOverlayMetric.cadence]),
      );

      // User clears to intentional 0-overlay empty state -> stepping laps preserves []
      ctrl.toggleLapOverlay(LapOverlayMetric.heartRate);
      ctrl.toggleLapOverlay(LapOverlayMetric.cadence);
      expect(ctrl.activeLapOverlays, isEmpty);
      ctrl.stepInspectedLap(1);
      expect(ctrl.activeLapOverlays, isEmpty);

      // Loading a new activity resets lazy init back to fresh defaults
      ctrl.ingestAndAnalyzeBytes(tcxBytes, '25136401457.zip');
      ctrl.openLapInspector(1);
      expect(
        ctrl.activeLapOverlays,
        equals([LapOverlayMetric.pace, LapOverlayMetric.heartRate]),
      );
    });

    test('Immediate onFileSelected loading, cancel safety, read-error cleanup, corrupt error & Lap Inspector close', () async {
      // 1. Cancel picker leaves isLoading == false
      final cancelCtrl = AppController(
        filePicker: _ControlledFilePicker((_) async => null),
      );
      await cancelCtrl.pickAndLoadFile();
      expect(cancelCtrl.isLoading, isFalse);
      expect(cancelCtrl.loadingFileName, isNull);

      // 2. File selected fires loading BEFORE bytes complete AND closes open Lap Inspector
      final readCompleter = Completer<PickedActivityFile?>();
      final yieldCompleter = Completer<void>();
      final ctrl = AppController(
        filePicker: _ControlledFilePicker((onFileSelected) {
          onFileSelected?.call('long_run.zip');
          return readCompleter.future;
        }),
        yieldFrame: () => yieldCompleter.future,
      );
      ctrl.ingestAndAnalyzeBytes(longBytes, '24915433799.zip');
      ctrl.openLapInspector(1);
      expect(ctrl.isLapInspectorOpen, isTrue);

      final loadFuture = ctrl.pickAndLoadFile();
      expect(ctrl.isLoading, isTrue);
      expect(ctrl.loadingFileName, equals('long_run.zip'));
      expect(ctrl.isLapInspectorOpen, isFalse);

      readCompleter.complete(
        PickedActivityFile(name: 'long_run.zip', bytes: longBytes),
      );
      await Future<void>.delayed(Duration.zero);
      // Still loading while yieldFrame awaits flush
      expect(ctrl.isLoading, isTrue);
      yieldCompleter.complete();
      await loadFuture;
      expect(ctrl.isLoading, isFalse);
      expect(ctrl.loadingFileName, isNull);
      expect(ctrl.analyzedActivity, isNotNull);

      // 3. FileReader error (onFileSelected fired then null returned) resets isLoading
      final readErrCtrl = AppController(
        filePicker: _ControlledFilePicker((onFileSelected) async {
          onFileSelected?.call('broken_read.fit');
          return null;
        }),
        yieldFrame: () async {},
      );
      await readErrCtrl.pickAndLoadFile();
      expect(readErrCtrl.isLoading, isFalse);
      expect(readErrCtrl.loadingFileName, isNull);

      // 4. Corrupt bytes reset isLoading in finally and populate errorMessage
      final corruptCtrl = AppController(
        filePicker: _ControlledFilePicker((onFileSelected) async {
          onFileSelected?.call('corrupt.fit');
          return PickedActivityFile(
            name: 'corrupt.fit',
            bytes: Uint8List.fromList([1, 2, 3, 4, 5]),
          );
        }),
        yieldFrame: () async {},
      );
      await corruptCtrl.pickAndLoadFile();
      expect(corruptCtrl.isLoading, isFalse);
      expect(corruptCtrl.loadingFileName, isNull);
      expect(corruptCtrl.errorMessage, isNotNull);
    });

    test('Exclusive 4-Tier Accordion starts at tier1, toggles off to null, switches exclusively & survives in-session edits', () async {
      final ctrl = AppController();
      ctrl.ingestAndAnalyzeBytes(longBytes, '24915433799.zip');
      expect(ctrl.expandedTier, equals(DashboardTier.tier1));
      expect(ctrl.isTierExpanded(DashboardTier.tier1), isTrue);
      expect(ctrl.isTierExpanded(DashboardTier.tier2), isFalse);

      // Exclusive switch to tier3
      ctrl.toggleDashboardTier(DashboardTier.tier3);
      expect(ctrl.expandedTier, equals(DashboardTier.tier3));
      expect(ctrl.isTierExpanded(DashboardTier.tier1), isFalse);
      expect(ctrl.isTierExpanded(DashboardTier.tier3), isTrue);

      // Toggle active tier off -> all collapsed (null)
      ctrl.toggleDashboardTier(DashboardTier.tier3);
      expect(ctrl.expandedTier, isNull);

      // Set tier4 and verify in-session edits preserve tier4
      ctrl.setExpandedTier(DashboardTier.tier4);
      await ctrl.setLocale(AppLocale.it);
      ctrl.setManualRunType(SessionRunType.tempoThreshold);
      ctrl.openLapInspector(1);
      ctrl.closeLapInspector();
      ctrl.resetRunTypeToAuto();
      expect(ctrl.expandedTier, equals(DashboardTier.tier4));

      // Fresh activity load resets accordion back to tier1
      ctrl.ingestAndAnalyzeBytes(tcxBytes, '25136401457.zip');
      expect(ctrl.expandedTier, equals(DashboardTier.tier1));
    });
  });
}
