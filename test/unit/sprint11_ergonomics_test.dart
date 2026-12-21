import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/chart_zoom_viewport.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/domain/models/lap_inspector_data.dart';
import 'package:run_analyzer/domain/models/lap_track_telemetry.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/lap_editor_map_service.dart';
import 'package:run_analyzer/domain/services/lap_editor_service.dart';
import 'package:run_analyzer/domain/services/lap_inspector_service.dart';
import 'package:run_analyzer/l10n/app_strings.dart';

RawFitActivity _buildSyntheticIndoor({
  required bool hasPace,
  required bool hasHr,
}) {
  final start = DateTime.utc(2026, 12, 14, 7, 0, 0);
  final records = <RawRecord>[];
  double dist = 0.0;
  for (int i = 0; i < 60; i++) {
    final speed = hasPace ? 3.2 : 0.8;
    if (i > 0) dist += speed;
    records.add(RawRecord(
      timestamp: start.add(Duration(seconds: i)),
      distanceM: dist,
      speedMs: speed,
      altitudeM: null,
      heartRateBpm: hasHr ? (145.0 + (i % 6)) : null,
      cadenceSpm: hasPace ? 174.0 : null,
    ));
  }
  return RawFitActivity(
    fileName: 'synthetic_indoor.fit',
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

void main() {
  group('Sprint 11 (TASK-58 / TASK-59 / TASK-62 / TASK-63): Pure-Dart Ergonomics Unit & Counter-Tests', () {
    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    const lapEditor = LapEditorService();
    const inspector = LapInspectorService();
    final profile = RunnerProfile.defaultReferenceProfile();

    test('Pure-Dart Domain Architecture Guard: zero Flutter imports in new Sprint 11 domain models', () {
      final zoomFile =
          File('lib/domain/models/chart_zoom_viewport.dart').readAsStringSync();
      final telemetryFile =
          File('lib/domain/models/lap_track_telemetry.dart').readAsStringSync();
      expect(zoomFile.contains('package:flutter/'), isFalse);
      expect(telemetryFile.contains('package:flutter/'), isFalse);
    });

    group('1. ChartZoomViewport1D & ChartZoomViewport2D Focal Math & Clamping', () {
      test('1D focal zoom preserves cursor coordinate, clamps [1.0, 10.0], snaps on zoom-out < 1.02 & escapes 1.0 on micro zoom-in', () {
        var vp = ChartZoomViewport1D.identity;
        expect(vp.isZoomed, isFalse);
        expect(vp.canZoomIn, isTrue);
        expect(vp.canZoomOut, isFalse);

        // Anchor invariance across steps
        const anchor = 0.37;
        final dataAtAnchorBefore = vp.fromViewportFraction(anchor);
        vp = vp.zoomAtAnchor(nextZoom: 3.2, anchorFraction: anchor);
        expect(vp.isZoomed, isTrue);
        expect(vp.zoom, closeTo(3.2, 1e-9));
        expect(vp.fromViewportFraction(anchor), closeTo(dataAtAnchorBefore, 1e-9));
        expect(vp.toViewportFraction(dataAtAnchorBefore), closeTo(anchor, 1e-9));

        // Upper zoom clamp at 10.0x
        final maxVp = vp.zoomAtAnchor(nextZoom: 25.0, anchorFraction: 0.5);
        expect(maxVp.zoom, equals(ChartZoomViewport1D.maxZoom));
        expect(maxVp.canZoomIn, isFalse);
        expect(maxVp.viewEnd, lessThanOrEqualTo(1.0 + 1e-9));

        // Pan bounds clamp cleanly without overscroll
        final pannedLeft = vp.panByNormalizedDelta(5.0);
        expect(pannedLeft.clampedViewStart, equals(0.0));
        final pannedRight = vp.panByNormalizedDelta(-5.0);
        expect(pannedRight.viewEnd, closeTo(1.0, 1e-9));

        // Counter-test: panning at 1.0x is a strict no-op
        expect(
          ChartZoomViewport1D.identity.panByNormalizedDelta(-0.4),
          equals(ChartZoomViewport1D.identity),
        );

        // Counter-test: micro zoom-in from 1.0x (1.012x) escapes 1.0x; zooming out <= 1.02x snaps back to 1.0x
        final escaped = ChartZoomViewport1D.identity.zoomAtAnchor(nextZoom: 1.012);
        expect(escaped.isZoomed, isTrue);
        expect(escaped.zoom, closeTo(1.012, 1e-9));

        final snapped = vp.zoomAtAnchor(nextZoom: 1.015);
        expect(snapped, equals(ChartZoomViewport1D.identity));
        expect(snapped.isZoomed, isFalse);
      });

      test('2D uniform zoom preserves correlation aspect (z_x == z_y), focal X/Y invariance & clamped 2D pan', () {
        var vp = ChartZoomViewport2D.identity;
        const ax = 0.28;
        const ay = 0.74;
        final xBefore = vp.fromViewportX(ax);
        final yBefore = vp.fromViewportY(ay);

        vp = vp.zoomAtAnchor(nextZoom: 4.0, anchorX: ax, anchorY: ay);
        expect(vp.zoom, equals(4.0));
        expect(vp.visibleSpan, closeTo(0.25, 1e-9));
        expect(vp.fromViewportX(ax), closeTo(xBefore, 1e-9));
        expect(vp.fromViewportY(ay), closeTo(yBefore, 1e-9));
        expect(vp.toViewportX(xBefore), closeTo(ax, 1e-9));
        expect(vp.toViewportY(yBefore), closeTo(ay, 1e-9));

        final clamped = vp.panByNormalizedDelta(-10.0, 10.0);
        expect(clamped.viewEndX, closeTo(1.0, 1e-9));
        expect(clamped.clampedViewStartY, equals(0.0));
        expect(clamped.reset(), equals(ChartZoomViewport2D.identity));
      });
    });

    group('2. Elevation-First LapTrackTelemetry, 12.0m Floor, Grade & Indoor Fallbacks', () {
      test('Outdoor hilly & flat-track fixtures obey Elevation-first default, 12.0m floor & smoothed gradePercent', () {
        final longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
        final longPrep = analyzer.prepare(
          ingestor.ingestBytes(longBytes, fileName: '24915433799.zip'),
        );
        final longSeries = LapTrackGlobalSeries.fromPrepared(longPrep);
        expect(longSeries.availability.hasValidElevationStream, isTrue);
        expect(longSeries.availability.hasValidPaceStream, isTrue);
        expect(longSeries.availability.hasValidHrStream, isTrue);

        final longDef = LapTrackToggleState.defaultFor(longSeries.availability);
        expect(longDef.showElevation, isTrue);
        expect(longDef.showPace, isFalse);
        expect(longDef.showHr, isFalse);

        final longSpan =
            longSeries.bounds.elevAxisMaxM - longSeries.bounds.elevAxisMinM;
        expect(longSpan, greaterThan(12.0));
        expect(longSeries.points.length, lessThanOrEqualTo(LapTrackGlobalSeries.maxPoints));
        expect(
          longSeries.bounds.paceAxisMaxSecPerKm -
              longSeries.bounds.paceAxisMinSecPerKm,
          greaterThanOrEqualTo(30.0 - 1e-6),
        );

        final longLaps = lapEditor.fromFitLaps(
          resolvedRawLaps: longPrep.resolvedRawLaps,
          rawTotalDistanceM: longPrep.rawTotalDistanceM,
        );
        final cursor = LapEditorMapService.resolveCursorTelemetry(
          prepared: longPrep,
          draftLaps: longLaps,
          draftFilterState: const LapFilterState(
            selectedPhases: {PhaseFilterGroup.unstructured},
          ),
          distanceM: longPrep.rawTotalDistanceM * 0.4,
        );
        expect(cursor.altitudeM, isNotNull);
        expect(cursor.gradePercent, isNotNull);

        // Flat track 25271317917.zip: 12.0 m vertical span floor prevents noise amplification
        final threshBytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
        final threshPrep = analyzer.prepare(
          ingestor.ingestBytes(threshBytes, fileName: '25271317917.zip'),
        );
        final threshSeries = LapTrackGlobalSeries.fromPrepared(threshPrep);
        expect(threshSeries.availability.hasValidElevationStream, isTrue);
        expect(
          threshSeries.bounds.elevAxisMaxM - threshSeries.bounds.elevAxisMinM,
          greaterThanOrEqualTo(12.0 - 1e-6),
        );
      });

      test('Counter-Test: Indoor / altitude-less runs disable Elevation, auto-enable Pace (or HR) & set cursor gradePercent to null', () {
        final indoorPacePrep = analyzer.prepare(
          _buildSyntheticIndoor(hasPace: true, hasHr: true),
        );
        final availPace = LapTrackStreamAvailability.fromPrepared(indoorPacePrep);
        expect(availPace.hasValidElevationStream, isFalse);
        expect(availPace.hasValidPaceStream, isTrue);
        expect(availPace.hasValidHrStream, isTrue);

        final defPace = LapTrackToggleState.defaultFor(availPace);
        expect(defPace.showElevation, isFalse);
        expect(defPace.showPace, isTrue);
        expect(defPace.showHr, isFalse);

        final reconciled = const LapTrackToggleState(
          showElevation: true,
          showPace: true,
          showHr: true,
        ).reconcileWith(availPace);
        expect(reconciled.showElevation, isFalse);
        expect(reconciled.showPace, isTrue);
        expect(reconciled.showHr, isTrue);

        final indoorCursor = LapEditorMapService.resolveCursorTelemetry(
          prepared: indoorPacePrep,
          draftLaps: lapEditor.fromAuto1Km(
            rawTotalDistanceM: indoorPacePrep.rawTotalDistanceM,
          ),
          draftFilterState: const LapFilterState(
            selectedPhases: {PhaseFilterGroup.unstructured},
          ),
          distanceM: indoorPacePrep.rawTotalDistanceM * 0.5,
        );
        expect(indoorCursor.altitudeM, isNull);
        expect(indoorCursor.gradePercent, isNull);

        // HR-only fallback when neither Elevation nor Pace is valid
        final indoorHrOnlyPrep = analyzer.prepare(
          _buildSyntheticIndoor(hasPace: false, hasHr: true),
        );
        final availHrOnly =
            LapTrackStreamAvailability.fromPrepared(indoorHrOnlyPrep);
        expect(availHrOnly.hasValidElevationStream, isFalse);
        expect(availHrOnly.hasValidPaceStream, isFalse);
        expect(availHrOnly.hasValidHrStream, isTrue);

        final defHrOnly = LapTrackToggleState.defaultFor(availHrOnly);
        expect(defHrOnly.showElevation, isFalse);
        expect(defHrOnly.showPace, isFalse);
        expect(defHrOnly.showHr, isTrue);
      });
    });

    group('3. Separated Pace & GAP Independent Overlays in LapInspectorService', () {
      test('Unified Pace+GAP axis union, climb GAP < Pace fidelity, FIFO & indoor [pace, heartRate] fallback', () {
        expect(LapOverlayMetric.values.length, equals(15));
        expect(LapOverlayMetric.pace.isInvertedAxis, isTrue);
        expect(LapOverlayMetric.gap.isInvertedAxis, isTrue);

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
          LapInspectorService.isUnifiedPaceGapPair(
            const [LapOverlayMetric.pace, LapOverlayMetric.heartRate],
          ),
          isFalse,
        );

        final longBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
        final longPrep = analyzer.prepare(
          ingestor.ingestBytes(longBytes, fileName: '24915433799.zip'),
        );
        final longAct = analyzer.analyzePrepared(longPrep, profile);

        int hillyLapIdx = 1;
        double maxGain = -1.0;
        for (final s in longAct.includedLapSummaries) {
          if (s.isGarminLap && s.elevationGainM > maxGain) {
            maxGain = s.elevationGainM;
            hillyLapIdx = s.originalLapIndex ?? s.splitIndex;
          }
        }
        final hillyData = inspector.buildLapInspectorData(
          prepared: longPrep,
          activity: longAct,
          lapIndex: hillyLapIdx,
        )!;
        expect(
          LapInspectorService.defaultOverlaysFor(hillyData),
          equals([LapOverlayMetric.pace, LapOverlayMetric.heartRate]),
        );

        final unified =
            LapInspectorService.computeUnifiedPaceGapStats(hillyData.overlayStats)!;
        expect(unified.isInvertedAxis, isTrue);
        expect(unified.axisMax - unified.axisMin, greaterThanOrEqualTo(30.0 - 1e-6));
        expect(
          unified.dataMin,
          lessThanOrEqualTo(hillyData.overlayStats[LapOverlayMetric.gap]!.dataMin + 1e-6),
        );
        expect(
          unified.dataMax,
          greaterThanOrEqualTo(hillyData.overlayStats[LapOverlayMetric.pace]!.dataMax - 1e-6),
        );

        // Verify climbs show GAP strictly faster (smaller sec/km -> higher on inverted axis) than Pace
        final climbSamples = hillyData.profileSamples.where((p) =>
            p.gradePercent >= 1.5 &&
            p.smoothed5sPaceSecPerKm != null &&
            p.smoothed5sGapPaceSecPerKm != null);
        expect(climbSamples, isNotEmpty);
        for (final c in climbSamples) {
          expect(c.smoothed5sGapPaceSecPerKm!, lessThan(c.smoothed5sPaceSecPerKm!));
        }

        // Indoor run disables GAP/grade while keeping pace & HR (and EF) available
        final indoorPrep = analyzer.prepare(
          _buildSyntheticIndoor(hasPace: true, hasHr: true),
        );
        final indoorAct = analyzer.analyzePrepared(indoorPrep, profile);
        final indoorData = inspector.buildLapInspectorData(
          prepared: indoorPrep,
          activity: indoorAct,
          lapIndex: 1,
        )!;
        expect(indoorData.overlayStats[LapOverlayMetric.gap]!.isAvailable, isFalse);
        expect(indoorData.overlayStats[LapOverlayMetric.grade]!.isAvailable, isFalse);
        expect(indoorData.overlayStats[LapOverlayMetric.pace]!.isAvailable, isTrue);
        expect(indoorData.overlayStats[LapOverlayMetric.heartRate]!.isAvailable, isTrue);
        expect(indoorData.overlayStats[LapOverlayMetric.efGap]!.isAvailable, isTrue);
        expect(
          LapInspectorService.defaultOverlaysFor(indoorData),
          equals([LapOverlayMetric.pace, LapOverlayMetric.heartRate]),
        );
      });
    });

    group('4. Bilingual Parity (EN & IT) for All 16 Sprint 11 Keys', () {
      test('All 16 Sprint 11 localization strings are non-empty and properly localized', () {
        final en = AppStrings.of(AppLocale.en);
        final it = AppStrings.of(AppLocale.it);

        expect(en.lapTrackToggleElevation, equals('Elevation'));
        expect(it.lapTrackToggleElevation, equals('Altimetria'));
        expect(en.lapTrackTogglePace, equals('Pace'));
        expect(it.lapTrackTogglePace, equals('Passo'));
        expect(en.lapTrackToggleHr, equals('HR'));
        expect(it.lapTrackToggleHr, equals('FC'));
        expect(en.lapTrackNoElevationTooltip, contains('Indoor'));
        expect(it.lapTrackNoElevationTooltip, contains('Tapis Roulant'));
        expect(en.lapTrackNoPaceTooltip, equals('No Pace Data'));
        expect(it.lapTrackNoPaceTooltip, equals('Nessun Dato Passo'));
        expect(en.lapTrackNoHrTooltip, equals('No HR Data'));
        expect(it.lapTrackNoHrTooltip, equals('Nessun Dato FC'));
        expect(en.lapTrackGradeLabel, equals('Grade'));
        expect(it.lapTrackGradeLabel, equals('Pendenza'));
        expect(en.chartZoomInTooltip, equals('Zoom In'));
        expect(it.chartZoomInTooltip, equals('Ingrandisci'));
        expect(en.chartZoomOutTooltip, equals('Zoom Out'));
        expect(it.chartZoomOutTooltip, equals('Riduci'));
        expect(en.chartZoomResetTooltip, equals('Reset Zoom (1.0×)'));
        expect(it.chartZoomResetTooltip, equals('Ripristina Zoom (1.0×)'));
        expect(en.chartZoomResetLabel, equals('Reset'));
        expect(it.chartZoomResetLabel, equals('Reset'));
        expect(en.chartZoomCtrlWheelHint, contains('Ctrl/⌘'));
        expect(it.chartZoomCtrlWheelHint, contains('Ctrl/⌘'));
        expect(en.lapInspectorOverlayPace, equals('Pace'));
        expect(it.lapInspectorOverlayPace, equals('Passo'));
        expect(en.lapInspectorOverlayGap, equals('GAP'));
        expect(it.lapInspectorOverlayGap, equals('GAP'));
        expect(en.lapInspectorOverlayGapNoElev, equals('Requires Elevation Data'));
        expect(it.lapInspectorOverlayGapNoElev, equals('Richiede Dati Altimetrici'));
        expect(en.lapInspectorUnifiedPaceAxisHint, equals('Shared Pace/GAP Axis (min/km)'));
        expect(it.lapInspectorUnifiedPaceAxisHint, equals('Asse Condiviso Passo/GAP (min/km)'));
        expect(en.lapInspectorOverlayLabel(LapOverlayMetric.pace), equals('Pace'));
        expect(it.lapInspectorOverlayLabel(LapOverlayMetric.gap), equals('GAP'));
      });
    });
  });
}
