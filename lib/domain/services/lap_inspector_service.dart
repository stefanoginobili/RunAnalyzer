import 'dart:math' as math;

import '../models/analyzed_activity.dart';
import '../models/editable_lap.dart';
import '../models/heuristic_phase_detection.dart';
import '../models/lap_filter_state.dart';
import '../models/lap_inspector_data.dart';
import '../models/lap_track_telemetry.dart';
import '../models/runner_profile.dart';
import '../models/sample_point.dart';
import '../models/session_run_type.dart';
import '../models/split_summary.dart';
import 'activity_phase_filter_service.dart';
import 'biomechanics_engine.dart';
import 'propulsion_engine.dart';
import 'signal_cleaner.dart';
import 'web_mercator_projection.dart';

/// Pure-Dart geospatial, terrain-summary, 3-way coloring, 15-stream lap-clamped
/// smoothing, and O(log N_k) distance-scrub engine for the On-Demand Lap Inspector.
class LapInspectorService {
  static const double selectedRdpThresholdCount = 1500;
  static const double selectedRdpEpsilonM = 1.5;
  static const int backgroundRdpThresholdCount = 2500;
  static const double backgroundRdpEpsilonM = 3.0;
  static const double minElevationPlotSpanM = 12.0;
  static const double closedLoopOverlapThresholdM = 15.0;

  const LapInspectorService();

  /// Builds a complete immutable [LapInspectorData] snapshot for [lapIndex].
  LapInspectorData? buildLapInspectorData({
    required PreparedRawActivity prepared,
    required AnalyzedActivity activity,
    required int lapIndex,
  }) {
    EditableLap? selectedLap;
    for (final lap in activity.editableLaps) {
      if (lap.lapIndex == lapIndex) {
        selectedLap = lap;
        break;
      }
    }
    if (selectedLap == null) return null;

    final fullCleaned = prepared.fullCleanedRecords;
    final owners = const ActivityPhaseFilterService()
        .assignRecordsToLaps(activity.editableLaps, fullCleaned);
    final cleanedIndicesByLap = <int, List<int>>{};
    for (int i = 0; i < fullCleaned.length; i++) {
      final owner = owners[i];
      if (owner > 0) {
        cleanedIndicesByLap.putIfAbsent(owner, () => []).add(i);
      }
    }

    final samplesByLap = <int, List<SamplePoint>>{};
    for (final s in activity.samples) {
      samplesByLap.putIfAbsent(s.lapIndex, () => []).add(s);
    }

    SplitSummary? matchingSummary;
    for (final summary in activity.includedLapSummaries) {
      if ((summary.originalLapIndex ?? summary.splitIndex) == lapIndex) {
        matchingSummary = summary;
        break;
      }
    }

    final SessionRunType? autoDetectedRunType = activity.isPerLapMode
        ? (activity.autoDetectedLapRunTypes[lapIndex] ??
            matchingSummary?.autoDetectedRunType ??
            activity.sessionRunType)
        : activity.autoDetectedLapRunTypes[lapIndex];
    final SessionRunType effectiveLapRunType = activity.isPerLapMode
        ? (matchingSummary?.effectiveRunType ??
            selectedLap.manualRunType ??
            autoDetectedRunType ??
            activity.sessionRunType)
        : activity.sessionRunType;
    final bool isRunTypeManualOverride = activity.isPerLapMode &&
        (selectedLap.manualRunType != null ||
            (matchingSummary?.isRunTypeManualOverride ?? false));

    final selectedIndices = cleanedIndicesByLap[lapIndex] ?? const <int>[];
    final hasValidElevationStream =
        LapTrackStreamAvailability.fromPrepared(prepared)
            .hasValidElevationStream;
    final selectedLapSamples = _resolveLapSamples(
      lapIndex: lapIndex,
      activity: activity,
      lapRunType: effectiveLapRunType,
      samplesByLap: samplesByLap,
      cleanedIndices: selectedIndices,
      fullCleaned: fullCleaned,
      hasValidElevationStream: hasValidElevationStream,
    );

    final terrain = _buildTerrainSummary(
      selectedLap: selectedLap,
      allLapSamples: selectedLapSamples,
      matchingSummary: matchingSummary,
      hasValidElevationStream: hasValidElevationStream,
    );

    final profileBundle = _buildProfileAndOverlayStats(
      selectedLap: selectedLap,
      allLapSamples: selectedLapSamples,
      hasValidElevationStream: hasValidElevationStream,
      hasPropulsionData: activity.propulsionSummary != null,
    );

    final polylinesBundle = _buildRoutePolylines(
      editableLaps: activity.editableLaps,
      filterState: activity.filterState,
      cleanedIndicesByLap: cleanedIndicesByLap,
      fullCleaned: fullCleaned,
      selectedLapIndex: lapIndex,
      selectedLapDistanceM: terrain.distanceM,
    );

    final includedPosZeroBased = activity.includedLaps
        .indexWhere((l) => l.lapIndex == lapIndex);
    final includedPos = includedPosZeroBased >= 0 ? includedPosZeroBased + 1 : 0;
    final includedCount = activity.includedLaps.length;

    return LapInspectorData(
      lapIndex: lapIndex,
      includedLapPosition: includedPos,
      includedLapCount: includedCount,
      hasPreviousIncludedLap: includedPos > 1,
      hasNextIncludedLap: includedPos >= 1 && includedPos < includedCount,
      hasValidGpsTrack: prepared.gpsTrackQuality.hasValidGpsTrack,
      hasLapValidGps: polylinesBundle.selectedPolyline.hasGpsGeometry,
      gpsTrackQuality: prepared.gpsTrackQuality,
      terrain: terrain,
      profileSamples: profileBundle.samples,
      overlayStats: profileBundle.stats,
      paceTargetBracket: buildPaceTargetBracket(
        activity.profile,
        effectiveLapRunType,
      ),
      selectedLapPolyline: polylinesBundle.selectedPolyline,
      includedContextPolylines: polylinesBundle.includedContextPolylines,
      excludedContextPolylines: polylinesBundle.excludedContextPolylines,
      selectedLapBounds: polylinesBundle.selectedBounds,
      fullRunBounds: polylinesBundle.fullRunBounds,
      totalRawBackgroundVertices: polylinesBundle.totalRawBackgroundVertices,
      totalRenderedBackgroundVertices:
          polylinesBundle.totalRenderedBackgroundVertices,
      backgroundRdpApplied: polylinesBundle.backgroundRdpApplied,
      runTypeMode: activity.runTypeMode,
      autoDetectedRunType: autoDetectedRunType,
      isRunTypeManualOverride: isRunTypeManualOverride,
    );
  }

  /// Classifies a segment midpoint grade across the 5 Minetti slope bands (§11.3.2).
  static GradeColorBand classifyGradeBand(double midpointGradePercent) {
    if (midpointGradePercent < -4.0) return GradeColorBand.steepDownhill;
    if (midpointGradePercent < -1.5) return GradeColorBand.moderateDownhill;
    if (midpointGradePercent <= 1.5) return GradeColorBand.flat;
    if (midpointGradePercent <= 4.0) return GradeColorBand.moderateUphill;
    return GradeColorBand.steepUphill;
  }

  /// Classifies 5s smoothed speed against [profile] LT speed & [runType] zones (§11.3.3).
  static PaceColorBand classifyPaceBand(
    double smoothed5sSpeedMs,
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final c = runType.coefficients;
    final vLt = profile.thresholdSpeedMs;
    final intensityFactor = vLt > 0.0 ? smoothed5sSpeedMs / vLt : 0.0;
    if (smoothed5sSpeedMs < 1.80 ||
        intensityFactor < c.ifMin - (2.0 * c.deltaIfWarn)) {
      return PaceColorBand.stopSlow;
    }
    if (intensityFactor < c.ifMin) {
      return PaceColorBand.slowerThanTarget;
    }
    if (intensityFactor <= c.ifMax) {
      return PaceColorBand.onTarget;
    }
    if (intensityFactor <= c.ifMax + c.deltaIfWarn) {
      return PaceColorBand.briskAboveTarget;
    }
    return PaceColorBand.fastSurge;
  }

  /// Computes the active target pace bracket (`fast..slow sec/km`) for [profile] & [runType].
  static PaceColorTargetBracket buildPaceTargetBracket(
    RunnerProfile profile,
    SessionRunType runType,
  ) {
    final c = runType.coefficients;
    final vLt = profile.thresholdSpeedMs;
    final fastSpeed = vLt * c.ifMax;
    final slowSpeed = vLt * c.ifMin;
    return PaceColorTargetBracket(
      runType: runType,
      thresholdPaceSecPerKm: profile.thresholdPaceSecPerKm,
      fastTargetPaceSecPerKm: fastSpeed > 0.1 ? 1000.0 / fastSpeed : 0.0,
      slowTargetPaceSecPerKm: slowSpeed > 0.1 ? 1000.0 / slowSpeed : 0.0,
    );
  }

  /// Pure Max-2 FIFO overlay reducer (§11.4.3).
  static List<LapOverlayMetric> toggleOverlayFifo(
    List<LapOverlayMetric> current,
    LapOverlayMetric tapped, {
    int maxOverlays = 2,
  }) {
    if (maxOverlays <= 0) return const [];
    if (current.contains(tapped)) {
      return [
        for (final m in current)
          if (m != tapped) m,
      ];
    }
    if (current.length < maxOverlays) {
      return [...current, tapped];
    }
    return [
      ...current.sublist(current.length - maxOverlays + 1),
      tapped,
    ];
  }

  /// True iff exactly `{pace, gap}` are active simultaneously and must share
  /// the unified inverted Right Y-Axis (§14.4.2).
  static bool isUnifiedPaceGapPair(List<LapOverlayMetric> activeOverlays) {
    return activeOverlays.length == 2 &&
        activeOverlays.contains(LapOverlayMetric.pace) &&
        activeOverlays.contains(LapOverlayMetric.gap);
  }

  /// Computes union inverted Right Y-Axis bounds (`minSpan >= 30.0 s/km`)
  /// across active `pace` and `gap` streams so climbs show GAP strictly above Pace.
  static LapOverlayStreamStats? computeUnifiedPaceGapStats(
    Map<LapOverlayMetric, LapOverlayStreamStats> overlayStats,
  ) {
    final paceStats = overlayStats[LapOverlayMetric.pace];
    final gapStats = overlayStats[LapOverlayMetric.gap];
    if (paceStats == null ||
        gapStats == null ||
        !paceStats.isAvailable ||
        !gapStats.isAvailable) {
      return null;
    }
    final dMin = math.min(paceStats.dataMin, gapStats.dataMin);
    final dMax = math.max(paceStats.dataMax, gapStats.dataMax);
    final rawSpan = math.max(0.0, dMax - dMin);
    final targetSpan = math.max(30.0, rawSpan * 1.16);
    final mid = 0.5 * (dMin + dMax);
    double axMin = mid - (0.5 * targetSpan);
    double axMax = mid + (0.5 * targetSpan);
    if (axMin < 0.0) {
      axMin = 0.0;
      axMax = targetSpan;
    }
    return LapOverlayStreamStats(
      metric: LapOverlayMetric.pace,
      isAvailable: true,
      validCount: math.max(paceStats.validCount, gapStats.validCount),
      isInvertedAxis: true,
      dataMin: dMin,
      dataMax: dMax,
      axisMin: axMin,
      axisMax: axMax,
    );
  }

  /// Resolves default active overlays for [data] using the canonical 6-step
  /// deterministic fallback chain (§20.2.2):
  /// `[pace, heartRate]` -> `[pace, gap]` -> `[pace]` -> `[heartRate]` ->
  /// `[gap]` -> first available metric -> `[]`.
  static List<LapOverlayMetric> defaultOverlaysFor(LapInspectorData data) {
    bool avail(LapOverlayMetric m) => data.overlayStats[m]?.isAvailable == true;
    final hasPace = avail(LapOverlayMetric.pace);
    final hasHr = avail(LapOverlayMetric.heartRate);
    final hasGap = avail(LapOverlayMetric.gap);
    if (hasPace && hasHr) {
      return const [LapOverlayMetric.pace, LapOverlayMetric.heartRate];
    }
    if (hasPace && hasGap) {
      return const [LapOverlayMetric.pace, LapOverlayMetric.gap];
    }
    if (hasPace) {
      return const [LapOverlayMetric.pace];
    }
    if (hasHr) {
      return const [LapOverlayMetric.heartRate];
    }
    if (hasGap) {
      return const [LapOverlayMetric.gap];
    }
    for (final m in LapOverlayMetric.values) {
      if (avail(m)) {
        return [m];
      }
    }
    return const [];
  }

  /// Equirectangular Ramer-Douglas-Peucker simplification preserving endpoints (§11.1.4).
  static List<GpsVertex> simplifyPolylineRdp(
    List<GpsVertex> segment,
    double epsilonMeters,
  ) {
    final n = segment.length;
    if (n <= 2 || epsilonMeters <= 0.0) return List<GpsVertex>.from(segment);

    double latSum = 0.0;
    for (final v in segment) {
      latSum += v.latitudeDeg;
    }
    final meanLatRad = (latSum / n) * math.pi / 180.0;
    final cosMeanLat = math.cos(meanLatRad);
    final originLat = segment.first.latitudeDeg;
    final originLon = segment.first.longitudeDeg;
    const degToRad = math.pi / 180.0;

    final xs = List<double>.filled(n, 0.0);
    final ys = List<double>.filled(n, 0.0);
    for (int i = 0; i < n; i++) {
      xs[i] = SignalCleaner.earthRadiusM *
          cosMeanLat *
          ((segment[i].longitudeDeg - originLon) * degToRad);
      ys[i] = SignalCleaner.earthRadiusM *
          ((segment[i].latitudeDeg - originLat) * degToRad);
    }

    final keep = List<bool>.filled(n, false);
    keep[0] = true;
    keep[n - 1] = true;

    final stack = <(int, int)>[(0, n - 1)];
    while (stack.isNotEmpty) {
      final (start, end) = stack.removeLast();
      if (end - start <= 1) continue;

      final ax = xs[start];
      final ay = ys[start];
      final dx = xs[end] - ax;
      final dy = ys[end] - ay;
      final lenSq = (dx * dx) + (dy * dy);

      double maxDist = -1.0;
      int maxIdx = -1;
      for (int i = start + 1; i < end; i++) {
        final px = xs[i] - ax;
        final py = ys[i] - ay;
        final double dist;
        if (lenSq <= 1e-9) {
          dist = math.sqrt((px * px) + (py * py));
        } else {
          final t = ((px * dx + py * dy) / lenSq).clamp(0.0, 1.0);
          final projX = t * dx;
          final projY = t * dy;
          final ex = px - projX;
          final ey = py - projY;
          dist = math.sqrt((ex * ex) + (ey * ey));
        }
        if (dist > maxDist) {
          maxDist = dist;
          maxIdx = i;
        }
      }

      if (maxDist > epsilonMeters && maxIdx != -1) {
        keep[maxIdx] = true;
        stack.add((start, maxIdx));
        stack.add((maxIdx, end));
      }
    }

    return [
      for (int i = 0; i < n; i++)
        if (keep[i]) segment[i],
    ];
  }

  /// O(log N_k) binary-search scrub lookup with sub-second GPS interpolation & ±15s/±75m fallback (§11.4.4).
  static LapScrubSnapshot? resolveScrub(
    LapInspectorData data,
    double normalizedFraction,
  ) {
    final samples = data.profileSamples;
    if (samples.isEmpty) return null;

    final u = normalizedFraction.clamp(0.0, 1.0).toDouble();
    final targetLocal = u * data.terrain.distanceM;
    final targetRaw = data.terrain.rawStartDistanceM + targetLocal;

    final int lo;
    final int hi;
    final int nearestIdx;

    if (samples.length == 1) {
      lo = 0;
      hi = 0;
      nearestIdx = 0;
    } else if (targetRaw <= samples.first.rawDistanceM) {
      lo = 0;
      hi = 1;
      nearestIdx = 0;
    } else if (targetRaw >= samples.last.rawDistanceM) {
      lo = samples.length - 2;
      hi = samples.length - 1;
      nearestIdx = samples.length - 1;
    } else {
      int low = 0;
      int high = samples.length - 1;
      while (low + 1 < high) {
        final mid = (low + high) >> 1;
        if (samples[mid].rawDistanceM <= targetRaw) {
          low = mid;
        } else {
          high = mid;
        }
      }
      lo = low;
      hi = high;
      final dLo = (targetRaw - samples[lo].rawDistanceM).abs();
      final dHi = (samples[hi].rawDistanceM - targetRaw).abs();
      nearestIdx = dLo <= dHi ? lo : hi;
    }

    final sLo = samples[lo];
    final sHi = samples[hi];
    final nearest = samples[nearestIdx];

    bool hasBeacon = false;
    double? beaconLat;
    double? beaconLon;

    if (lo != hi &&
        sLo.isGpsValid &&
        sHi.isGpsValid &&
        sLo.latitudeDeg != null &&
        sLo.longitudeDeg != null &&
        sHi.latitudeDeg != null &&
        sHi.longitudeDeg != null &&
        !sHi.isGpsTrackBreak &&
        (sHi.rawElapsedSec - sLo.rawElapsedSec) <= 4.0 &&
        sHi.rawDistanceM > sLo.rawDistanceM) {
      final alpha = ((targetRaw - sLo.rawDistanceM) /
              (sHi.rawDistanceM - sLo.rawDistanceM))
          .clamp(0.0, 1.0);
      beaconLat =
          sLo.latitudeDeg! + (sHi.latitudeDeg! - sLo.latitudeDeg!) * alpha;
      beaconLon =
          sLo.longitudeDeg! + (sHi.longitudeDeg! - sLo.longitudeDeg!) * alpha;
      hasBeacon = true;
    } else if (nearest.isGpsValid &&
        nearest.latitudeDeg != null &&
        nearest.longitudeDeg != null) {
      beaconLat = nearest.latitudeDeg;
      beaconLon = nearest.longitudeDeg;
      hasBeacon = true;
    } else {
      LapProfileSample? bestCandidate;
      double bestDistDelta = double.infinity;

      for (int offset = 1; offset < samples.length; offset++) {
        final left = nearestIdx - offset;
        final right = nearestIdx + offset;
        bool leftInWindow = false;
        bool rightInWindow = false;

        if (left >= 0) {
          final c = samples[left];
          final dt = (c.rawElapsedSec - nearest.rawElapsedSec).abs();
          final dd = (c.rawDistanceM - nearest.rawDistanceM).abs();
          if (dt <= 15.0 || dd <= 75.0) {
            leftInWindow = true;
            if (c.isGpsValid && c.latitudeDeg != null && c.longitudeDeg != null) {
              final dTarget = (c.rawDistanceM - targetRaw).abs();
              if (dTarget < bestDistDelta) {
                bestDistDelta = dTarget;
                bestCandidate = c;
              }
            }
          }
        }

        if (right < samples.length) {
          final c = samples[right];
          final dt = (c.rawElapsedSec - nearest.rawElapsedSec).abs();
          final dd = (c.rawDistanceM - nearest.rawDistanceM).abs();
          if (dt <= 15.0 || dd <= 75.0) {
            rightInWindow = true;
            if (c.isGpsValid && c.latitudeDeg != null && c.longitudeDeg != null) {
              final dTarget = (c.rawDistanceM - targetRaw).abs();
              if (dTarget < bestDistDelta) {
                bestDistDelta = dTarget;
                bestCandidate = c;
              }
            }
          }
        }

        if (!leftInWindow && !rightInWindow) break;
      }

      if (bestCandidate != null) {
        beaconLat = bestCandidate.latitudeDeg;
        beaconLon = bestCandidate.longitudeDeg;
        hasBeacon = true;
      }
    }

    return LapScrubSnapshot(
      normalizedFraction: u,
      lapDistanceM: targetLocal,
      rawDistanceM: targetRaw,
      rawElapsedSec: nearest.rawElapsedSec,
      nearestSample: nearest,
      hasBeacon: hasBeacon,
      beaconLatDeg: beaconLat,
      beaconLonDeg: beaconLon,
    );
  }

  List<SamplePoint> _resolveLapSamples({
    required int lapIndex,
    required AnalyzedActivity activity,
    required SessionRunType lapRunType,
    required Map<int, List<SamplePoint>> samplesByLap,
    required List<int> cleanedIndices,
    required List<CleanedRecordData> fullCleaned,
    required bool hasValidElevationStream,
  }) {
    final existing = samplesByLap[lapIndex];
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    if (cleanedIndices.isEmpty) return const [];

    const engine = BiomechanicsEngine();
    final computed = <SamplePoint>[];
    SamplePoint? prev;
    for (final idx in cleanedIndices) {
      final r = fullCleaned[idx];
      final s = engine.computeSamplePoint(
        cleaned: r,
        profile: activity.profile,
        runType: lapRunType,
        previousSample: prev,
        rawDistanceM: r.distanceM,
        rawElapsedSec: r.elapsedSec,
        lapIndex: lapIndex,
      );
      computed.add(s);
      prev = s;
    }
    if (activity.propulsionSummary != null) {
      const propulsionEngine = PropulsionEngine();
      return propulsionEngine
          .annotateSamplePropulsion(
            samples: computed,
            profile: activity.profile,
            confidence: activity.propulsionSummary!.confidence,
            isStrydPower: activity.detectedHardware.isStrydPower,
            hasValidElevationStream: hasValidElevationStream,
          )
          .samples;
    }
    return computed;
  }

  LapTerrainSummary _buildTerrainSummary({
    required EditableLap selectedLap,
    required List<SamplePoint> allLapSamples,
    required SplitSummary? matchingSummary,
    required bool hasValidElevationStream,
  }) {
    final activeSamples =
        allLapSamples.where((s) => s.isRunningActive).toList();
    final metricSamples =
        activeSamples.isNotEmpty ? activeSamples : allLapSamples;

    double gain = 0.0;
    double loss = 0.0;
    for (int i = 1; i < metricSamples.length; i++) {
      final dz = metricSamples[i].altitudeM - metricSamples[i - 1].altitudeM;
      if (dz > 0) gain += dz;
      if (dz < 0) loss += dz.abs();
    }

    double gradeSum = 0.0;
    double maxUphill = metricSamples.isNotEmpty
        ? metricSamples.first.gradePercent
        : 0.0;
    double maxDownhill = metricSamples.isNotEmpty
        ? metricSamples.first.gradePercent
        : 0.0;
    for (final s in metricSamples) {
      gradeSum += s.gradePercent;
      if (s.gradePercent > maxUphill) maxUphill = s.gradePercent;
      if (s.gradePercent < maxDownhill) maxDownhill = s.gradePercent;
    }
    final avgGrade =
        metricSamples.isNotEmpty ? gradeSum / metricSamples.length : 0.0;

    double minAlt = 0.0;
    double maxAlt = 0.0;
    if (allLapSamples.isNotEmpty) {
      minAlt = allLapSamples.first.altitudeM;
      maxAlt = allLapSamples.first.altitudeM;
      for (final s in allLapSamples) {
        if (s.altitudeM < minAlt) minAlt = s.altitudeM;
        if (s.altitudeM > maxAlt) maxAlt = s.altitudeM;
      }
    }
    final zMid = 0.5 * (minAlt + maxAlt);
    final deltaPlot = math.max(minElevationPlotSpanM, 1.30 * (maxAlt - minAlt));
    final elevAxisMin = zMid - (0.5 * deltaPlot);
    final elevAxisMax = zMid + (0.5 * deltaPlot);

    final double durationSec;
    final double avgPace;
    final double avgGap;
    final double? avgHr;
    if (matchingSummary != null) {
      durationSec = matchingSummary.durationSec;
      avgPace = matchingSummary.avgPaceSecPerKm;
      avgGap = matchingSummary.avgGapPaceSecPerKm;
      avgHr = matchingSummary.avgHeartRateBpm;
      gain = matchingSummary.elevationGainM;
      loss = matchingSummary.elevationLossM;
    } else {
      final speedFallback = _computeFallbackPaceAndDuration(
        lap: selectedLap,
        metricSamples: metricSamples,
      );
      durationSec = speedFallback.durationSec;
      avgPace = speedFallback.avgPaceSecPerKm;
      avgGap = speedFallback.avgGapPaceSecPerKm;
      avgHr = _mean(metricSamples.map((s) => s.heartRateBpm));
    }

    final resolvedAvgGrade = matchingSummary?.avgGradePercent ?? avgGrade;
    return LapTerrainSummary(
      lapIndex: selectedLap.lapIndex,
      lapPhase: selectedLap.phase,
      rawStartDistanceM: selectedLap.startDistanceM,
      rawEndDistanceM: selectedLap.endDistanceM,
      distanceM: selectedLap.distanceM,
      durationSec: durationSec,
      avgPaceSecPerKm: avgPace,
      avgGapPaceSecPerKm: avgGap,
      avgHeartRateBpm: avgHr,
      elevationGainM: gain,
      elevationLossM: loss,
      netElevationChangeM: gain - loss,
      avgGradePercent: resolvedAvgGrade,
      maxUphillGradePercent: maxUphill.clamp(-30.0, 30.0),
      maxDownhillGradePercent: maxDownhill.clamp(-30.0, 30.0),
      minAltitudeM: minAlt,
      maxAltitudeM: maxAlt,
      elevationAxisMinM: elevAxisMin,
      elevationAxisMaxM: elevAxisMax,
      elevationPlotSpanM: elevAxisMax - elevAxisMin,
      terrainCategory: classifyLapTerrainCategory(
        avgGradePercent: resolvedAvgGrade,
        distanceM: selectedLap.distanceM,
        hasValidElevationStream: hasValidElevationStream,
      ),
      propulsion: matchingSummary?.propulsion,
    );
  }

  ({double durationSec, double avgPaceSecPerKm, double avgGapPaceSecPerKm})
      _computeFallbackPaceAndDuration({
    required EditableLap lap,
    required List<SamplePoint> metricSamples,
  }) {
    if (metricSamples.isEmpty) {
      return (durationSec: 0.0, avgPaceSecPerKm: 0.0, avgGapPaceSecPerKm: 0.0);
    }
    final rawElapsed = math.max(
      1.0,
      metricSamples.last.rawElapsedSec - metricSamples.first.rawElapsedSec,
    );
    double movingDistM = 0.0;
    double movingSec = 0.0;
    for (int i = 1; i < metricSamples.length; i++) {
      final dt =
          metricSamples[i].rawElapsedSec - metricSamples[i - 1].rawElapsedSec;
      if (dt > 0.0 && dt <= 3.0) {
        final dd =
            metricSamples[i].rawDistanceM - metricSamples[i - 1].rawDistanceM;
        if (dd >= 0.0) {
          movingDistM += dd;
          movingSec += dt;
        }
      }
    }
    final validSpeeds =
        metricSamples.map((s) => s.speedMs).where((v) => v > 0.1).toList();
    final double avgSpeed;
    if (movingSec >= 5.0 && movingDistM > 5.0) {
      avgSpeed = movingDistM / movingSec;
    } else if (validSpeeds.isNotEmpty) {
      avgSpeed = validSpeeds.reduce((a, b) => a + b) / validSpeeds.length;
    } else {
      avgSpeed = lap.distanceM > 0.0 ? lap.distanceM / rawElapsed : 0.0;
    }
    final duration = avgSpeed > 0.1
        ? (lap.distanceM > 0.0 ? lap.distanceM / avgSpeed : rawElapsed)
        : rawElapsed;
    final gcfMean = _mean(metricSamples.map((s) => s.gradeCostFactor));
    final avgGapSpeed =
        gcfMean != null && gcfMean > 0.0 ? avgSpeed * gcfMean : avgSpeed;

    return (
      durationSec: duration,
      avgPaceSecPerKm: avgSpeed > 0.1 ? 1000.0 / avgSpeed : 0.0,
      avgGapPaceSecPerKm: avgGapSpeed > 0.1 ? 1000.0 / avgGapSpeed : 0.0,
    );
  }

  ({
    List<LapProfileSample> samples,
    Map<LapOverlayMetric, LapOverlayStreamStats> stats,
  }) _buildProfileAndOverlayStats({
    required EditableLap selectedLap,
    required List<SamplePoint> allLapSamples,
    required bool hasValidElevationStream,
    required bool hasPropulsionData,
  }) {
    final n = allLapSamples.length;
    if (n == 0) {
      return (
        samples: const [],
        stats: {
          for (final m in LapOverlayMetric.values)
            m: LapOverlayStreamStats(
              metric: m,
              isAvailable: false,
              validCount: 0,
              isInvertedAxis: m.isInvertedAxis,
              dataMin: 0.0,
              dataMax: 0.0,
              axisMin: 0.0,
              axisMax: 1.0,
            ),
        },
      );
    }

    final profileSamples = <LapProfileSample>[];
    int paceRawCount = 0;
    int gapRawCount = 0;
    int gradeRawCount = 0;
    int hrRawCount = 0;
    int efGapRawCount = 0;
    int pwrRawCount = 0;
    int reGapRawCount = 0;
    int cadRawCount = 0;
    int stepLenRawCount = 0;
    int gctRawCount = 0;
    int flightRawCount = 0;
    int kLegRawCount = 0;
    int voRawCount = 0;
    int gctBalRawCount = 0;
    int hipDriveRawCount = 0;

    final paceVals = <double>[];
    final gapVals = <double>[];
    final gradeVals = <double>[];
    final hrVals = <double>[];
    final efGapVals = <double>[];
    final pwrVals = <double>[];
    final reGapVals = <double>[];
    final cadVals = <double>[];
    final stepLenVals = <double>[];
    final gctVals = <double>[];
    final flightVals = <double>[];
    final kLegVals = <double>[];
    final voVals = <double>[];
    final gctBalVals = <double>[];
    final hipDriveVals = <double>[];

    bool isRunningSpeed(SamplePoint pt) =>
        pt.speedMs.isFinite && pt.speedMs >= 1.80;
    bool isPosFinite(double? v) => v != null && v.isFinite && v > 0.0;
    bool isNonNegFinite(double? v) => v != null && v.isFinite && v >= 0.0;

    for (int j = 0; j < n; j++) {
      final s = allLapSamples[j];
      final sampleRunning = isRunningSpeed(s);
      if (sampleRunning) {
        if (s.paceSecPerKm.isFinite && s.paceSecPerKm > 0.0) paceRawCount++;
        if (isPosFinite(s.gapPaceSecPerKm)) gapRawCount++;
        if (isPosFinite(s.efficiencyFactorGap)) efGapRawCount++;
        if (isPosFinite(s.gradeAdjustedRunningEffectiveness)) reGapRawCount++;
        if (isPosFinite(s.stepLengthM)) stepLenRawCount++;
        if (isNonNegFinite(s.flightTimeMs)) flightRawCount++;
      }
      if (s.gradePercent.isFinite) gradeRawCount++;
      if (isPosFinite(s.heartRateBpm)) hrRawCount++;
      if (isNonNegFinite(s.powerWatts)) pwrRawCount++;
      if (isPosFinite(s.cadenceSpm)) cadRawCount++;
      if (isPosFinite(s.stanceTimeMs)) gctRawCount++;
      if (isPosFinite(s.legStiffnessKNm)) kLegRawCount++;
      if (isPosFinite(s.verticalOscillationCm)) voRawCount++;
      if (isPosFinite(s.stanceTimeBalancePercent)) gctBalRawCount++;
      if (hasPropulsionData &&
          s.smoothedHipDrivePercent != null &&
          s.smoothedHipDrivePercent!.isFinite) {
        hipDriveRawCount++;
      }

      final lo5 = math.max(0, j - 2);
      final hi5 = math.min(n - 1, j + 2);
      double speedSum = 0.0;
      int speedCount = 0;
      double paceSum = 0.0;
      int paceCount = 0;
      double gapSum = 0.0;
      int gapCount = 0;
      double efGapSum = 0.0;
      int efGapCount = 0;
      double pwrSum = 0.0;
      int pwrCount = 0;
      double reGapSum = 0.0;
      int reGapCount = 0;
      double cadSum = 0.0;
      int cadCount = 0;
      double stepLenSum = 0.0;
      int stepLenCount = 0;
      double gctSum = 0.0;
      int gctCount = 0;
      double flightSum = 0.0;
      int flightCount = 0;
      double kLegSum = 0.0;
      int kLegCount = 0;
      double voSum = 0.0;
      int voCount = 0;
      double gctBalSum = 0.0;
      int gctBalCount = 0;

      for (int k = lo5; k <= hi5; k++) {
        final w = allLapSamples[k];
        if (w.speedMs.isFinite) {
          speedSum += w.speedMs;
          speedCount++;
        }
        if (isRunningSpeed(w)) {
          if (w.paceSecPerKm.isFinite && w.paceSecPerKm > 0.0) {
            paceSum += w.paceSecPerKm;
            paceCount++;
          }
          if (isPosFinite(w.gapPaceSecPerKm)) {
            gapSum += w.gapPaceSecPerKm!;
            gapCount++;
          }
          if (isPosFinite(w.efficiencyFactorGap)) {
            efGapSum += w.efficiencyFactorGap!;
            efGapCount++;
          }
          if (isPosFinite(w.gradeAdjustedRunningEffectiveness)) {
            reGapSum += w.gradeAdjustedRunningEffectiveness!;
            reGapCount++;
          }
          if (isPosFinite(w.stepLengthM)) {
            stepLenSum += w.stepLengthM!;
            stepLenCount++;
          }
          if (isNonNegFinite(w.flightTimeMs)) {
            flightSum += w.flightTimeMs!;
            flightCount++;
          }
        }
        if (isNonNegFinite(w.powerWatts)) {
          pwrSum += w.powerWatts!;
          pwrCount++;
        }
        if (isPosFinite(w.cadenceSpm)) {
          cadSum += w.cadenceSpm!;
          cadCount++;
        }
        if (isPosFinite(w.stanceTimeMs)) {
          gctSum += w.stanceTimeMs!;
          gctCount++;
        }
        if (isPosFinite(w.legStiffnessKNm)) {
          kLegSum += w.legStiffnessKNm!;
          kLegCount++;
        }
        if (isPosFinite(w.verticalOscillationCm)) {
          voSum += w.verticalOscillationCm!;
          voCount++;
        }
        if (isPosFinite(w.stanceTimeBalancePercent)) {
          gctBalSum += w.stanceTimeBalancePercent!;
          gctBalCount++;
        }
      }

      final lo3 = math.max(0, j - 1);
      final hi3 = math.min(n - 1, j + 1);
      double hrSum = 0.0;
      int hrCount = 0;
      for (int k = lo3; k <= hi3; k++) {
        final hr = allLapSamples[k].heartRateBpm;
        if (isPosFinite(hr)) {
          hrSum += hr!;
          hrCount++;
        }
      }

      final smSpeed = speedCount > 0 ? speedSum / speedCount : s.speedMs;
      final double? smPace = sampleRunning && paceCount > 0
          ? (paceSum / paceCount).clamp(150.0, 600.0).toDouble()
          : null;
      final double? smGap = sampleRunning && gapCount > 0
          ? (gapSum / gapCount).clamp(150.0, 600.0).toDouble()
          : null;
      final double clampedGrade = s.gradePercent.isFinite
          ? s.gradePercent.clamp(-30.0, 30.0).toDouble()
          : 0.0;
      final double? smHr = hrCount > 0 ? hrSum / hrCount : null;
      final double? smEfGap =
          sampleRunning && efGapCount > 0 ? efGapSum / efGapCount : null;
      final double? smPwr = pwrCount > 0 ? pwrSum / pwrCount : null;
      final double? smReGap =
          sampleRunning && reGapCount > 0 ? reGapSum / reGapCount : null;
      final double? smCad = cadCount > 0 ? cadSum / cadCount : null;
      final double? smStepLen =
          sampleRunning && stepLenCount > 0 ? stepLenSum / stepLenCount : null;
      final double? smGct = gctCount > 0 ? gctSum / gctCount : null;
      final double? smFlight =
          sampleRunning && flightCount > 0 ? flightSum / flightCount : null;
      final double? smKLeg = kLegCount > 0 ? kLegSum / kLegCount : null;
      final double? smVo = voCount > 0 ? voSum / voCount : null;
      final double? smGctBal = gctBalCount > 0 ? gctBalSum / gctBalCount : null;
      final double? smHipDrive =
          hasPropulsionData ? s.smoothedHipDrivePercent : null;

      if (smPace != null) paceVals.add(smPace);
      if (smGap != null) gapVals.add(smGap);
      if (s.gradePercent.isFinite) gradeVals.add(clampedGrade);
      if (smHr != null) hrVals.add(smHr);
      if (smEfGap != null) efGapVals.add(smEfGap);
      if (smPwr != null) pwrVals.add(smPwr);
      if (smReGap != null) reGapVals.add(smReGap);
      if (smCad != null) cadVals.add(smCad);
      if (smStepLen != null) stepLenVals.add(smStepLen);
      if (smGct != null) gctVals.add(smGct);
      if (smFlight != null) flightVals.add(smFlight);
      if (smKLeg != null) kLegVals.add(smKLeg);
      if (smVo != null) voVals.add(smVo);
      if (smGctBal != null) gctBalVals.add(smGctBal);
      if (smHipDrive != null && smHipDrive.isFinite) {
        hipDriveVals.add(smHipDrive);
      }

      profileSamples.add(LapProfileSample(
        indexInLap: j,
        lapDistanceM: math.max(0.0, s.rawDistanceM - selectedLap.startDistanceM),
        rawDistanceM: s.rawDistanceM,
        rawElapsedSec: s.rawElapsedSec,
        altitudeM: s.altitudeM,
        gradePercent: clampedGrade,
        latitudeDeg: s.latitudeDeg,
        longitudeDeg: s.longitudeDeg,
        isGpsValid: s.isGpsValid,
        isGpsTrackBreak: s.isGpsTrackBreak,
        isRunningActive: s.isRunningActive,
        smoothed5sSpeedMs: smSpeed,
        smoothed5sPaceSecPerKm: smPace,
        smoothed5sGapPaceSecPerKm: smGap,
        smoothed3sHeartRateBpm: smHr,
        smoothed5sEfGap: smEfGap,
        smoothed5sPowerWatts: smPwr,
        smoothed5sReGap: smReGap,
        smoothed5sCadenceSpm: smCad,
        smoothed5sStepLengthM: smStepLen,
        smoothed5sStanceTimeMs: smGct,
        smoothed5sFlightTimeMs: smFlight,
        smoothed5sLegStiffnessKNm: smKLeg,
        smoothed5sVerticalOscillationCm: smVo,
        smoothed5sStanceTimeBalancePercent: smGctBal,
        smoothed30sHipDrivePercent: smHipDrive,
      ));
    }

    final stats = <LapOverlayMetric, LapOverlayStreamStats>{
      LapOverlayMetric.pace: _buildBoundedStats(
        metric: LapOverlayMetric.pace,
        isAvailable: paceRawCount >= 2 && paceVals.length >= 2,
        rawCount: paceRawCount,
        values: paceVals,
        minSpan: 30.0,
        clampNonNegative: true,
      ),
      LapOverlayMetric.gap: _buildBoundedStats(
        metric: LapOverlayMetric.gap,
        isAvailable: hasValidElevationStream &&
            gapRawCount >= 2 &&
            gapVals.length >= 2,
        rawCount: gapRawCount,
        values: gapVals,
        minSpan: 30.0,
        clampNonNegative: true,
      ),
      LapOverlayMetric.grade: _buildGradeStats(
        isAvailable: hasValidElevationStream &&
            gradeRawCount >= 2 &&
            gradeVals.length >= 2,
        values: gradeVals,
      ),
      LapOverlayMetric.heartRate: _buildBoundedStats(
        metric: LapOverlayMetric.heartRate,
        isAvailable: hrRawCount >= 2 && hrVals.length >= 2,
        rawCount: hrRawCount,
        values: hrVals,
        minSpan: 10.0,
        clampNonNegative: true,
      ),
      LapOverlayMetric.efGap: _buildBoundedStats(
        metric: LapOverlayMetric.efGap,
        isAvailable: efGapRawCount >= 2 && efGapVals.length >= 2,
        rawCount: efGapRawCount,
        values: efGapVals,
        minSpan: 0.15,
        clampNonNegative: true,
      ),
      LapOverlayMetric.power: _buildBoundedStats(
        metric: LapOverlayMetric.power,
        isAvailable: pwrRawCount >= 2 && pwrVals.length >= 2,
        rawCount: pwrRawCount,
        values: pwrVals,
        minSpan: 30.0,
        clampNonNegative: true,
      ),
      LapOverlayMetric.reGap: _buildBoundedStats(
        metric: LapOverlayMetric.reGap,
        isAvailable: reGapRawCount >= 2 && reGapVals.length >= 2,
        rawCount: reGapRawCount,
        values: reGapVals,
        minSpan: 0.05,
        clampNonNegative: true,
      ),
      LapOverlayMetric.cadence: _buildBoundedStats(
        metric: LapOverlayMetric.cadence,
        isAvailable: cadRawCount >= 2 && cadVals.length >= 2,
        rawCount: cadRawCount,
        values: cadVals,
        minSpan: 10.0,
        clampNonNegative: true,
      ),
      LapOverlayMetric.stepLength: _buildBoundedStats(
        metric: LapOverlayMetric.stepLength,
        isAvailable: stepLenRawCount >= 2 && stepLenVals.length >= 2,
        rawCount: stepLenRawCount,
        values: stepLenVals,
        minSpan: 0.10,
        clampNonNegative: true,
      ),
      LapOverlayMetric.gct: _buildBoundedStats(
        metric: LapOverlayMetric.gct,
        isAvailable: gctRawCount >= 2 && gctVals.length >= 2,
        rawCount: gctRawCount,
        values: gctVals,
        minSpan: 20.0,
        clampNonNegative: true,
      ),
      LapOverlayMetric.flightTime: _buildBoundedStats(
        metric: LapOverlayMetric.flightTime,
        isAvailable: flightRawCount >= 2 && flightVals.length >= 2,
        rawCount: flightRawCount,
        values: flightVals,
        minSpan: 15.0,
        clampNonNegative: true,
      ),
      LapOverlayMetric.kLeg: _buildBoundedStats(
        metric: LapOverlayMetric.kLeg,
        isAvailable: kLegRawCount >= 2 && kLegVals.length >= 2,
        rawCount: kLegRawCount,
        values: kLegVals,
        minSpan: 2.0,
        clampNonNegative: true,
      ),
      LapOverlayMetric.verticalOscillation: _buildBoundedStats(
        metric: LapOverlayMetric.verticalOscillation,
        isAvailable: voRawCount >= 2 && voVals.length >= 2,
        rawCount: voRawCount,
        values: voVals,
        minSpan: 1.0,
        clampNonNegative: true,
      ),
      LapOverlayMetric.gctBalance: _buildGctBalanceStats(
        isAvailable: gctBalRawCount >= 2 && gctBalVals.length >= 2,
        rawCount: gctBalRawCount,
        values: gctBalVals,
      ),
      LapOverlayMetric.hipDrivePercent: _buildHipDriveStats(
        isAvailable: hasPropulsionData &&
            hipDriveRawCount >= 2 &&
            hipDriveVals.length >= 2,
        values: hipDriveVals,
      ),
    };

    return (samples: profileSamples, stats: stats);
  }

  static LapOverlayStreamStats _buildGradeStats({
    required bool isAvailable,
    required List<double> values,
  }) {
    if (!isAvailable || values.length < 2) {
      return const LapOverlayStreamStats(
        metric: LapOverlayMetric.grade,
        isAvailable: false,
        validCount: 0,
        isInvertedAxis: false,
        dataMin: 0.0,
        dataMax: 0.0,
        axisMin: -3.0,
        axisMax: 3.0,
      );
    }
    final dMin = values.reduce(math.min);
    final dMax = values.reduce(math.max);
    final pad = math.max(0.2, (dMax - dMin) * 0.08);
    return LapOverlayStreamStats(
      metric: LapOverlayMetric.grade,
      isAvailable: true,
      validCount: values.length,
      isInvertedAxis: false,
      dataMin: dMin,
      dataMax: dMax,
      axisMin: math.min(-3.0, dMin - pad),
      axisMax: math.max(3.0, dMax + pad),
    );
  }

  static LapOverlayStreamStats _buildGctBalanceStats({
    required bool isAvailable,
    required int rawCount,
    required List<double> values,
  }) {
    if (!isAvailable || values.length < 2) {
      return const LapOverlayStreamStats(
        metric: LapOverlayMetric.gctBalance,
        isAvailable: false,
        validCount: 0,
        isInvertedAxis: false,
        dataMin: 50.0,
        dataMax: 50.0,
        axisMin: 49.5,
        axisMax: 50.5,
      );
    }
    final dMin = values.reduce(math.min);
    final dMax = values.reduce(math.max);
    final pad = math.max(0.15, (dMax - dMin) * 0.12);
    return LapOverlayStreamStats(
      metric: LapOverlayMetric.gctBalance,
      isAvailable: true,
      validCount: rawCount,
      isInvertedAxis: false,
      dataMin: dMin,
      dataMax: dMax,
      axisMin: math.min(49.5, dMin - pad),
      axisMax: math.max(50.5, dMax + pad),
    );
  }

  static LapOverlayStreamStats _buildHipDriveStats({
    required bool isAvailable,
    required List<double> values,
  }) {
    if (!isAvailable || values.length < 2) {
      return const LapOverlayStreamStats(
        metric: LapOverlayMetric.hipDrivePercent,
        isAvailable: false,
        validCount: 0,
        isInvertedAxis: false,
        dataMin: 50.0,
        dataMax: 50.0,
        axisMin: 0.0,
        axisMax: 100.0,
      );
    }
    final dMin = values.reduce(math.min);
    final dMax = values.reduce(math.max);
    return LapOverlayStreamStats(
      metric: LapOverlayMetric.hipDrivePercent,
      isAvailable: true,
      validCount: values.length,
      isInvertedAxis: false,
      dataMin: dMin,
      dataMax: dMax,
      axisMin: 0.0,
      axisMax: 100.0,
    );
  }

  static LapOverlayStreamStats _buildBoundedStats({
    required LapOverlayMetric metric,
    required bool isAvailable,
    required int rawCount,
    required List<double> values,
    required double minSpan,
    bool clampNonNegative = false,
  }) {
    if (!isAvailable || values.length < 2) {
      return LapOverlayStreamStats(
        metric: metric,
        isAvailable: false,
        validCount: 0,
        isInvertedAxis: metric.isInvertedAxis,
        dataMin: 0.0,
        dataMax: 0.0,
        axisMin: 0.0,
        axisMax: minSpan,
      );
    }
    final dMin = values.reduce(math.min);
    final dMax = values.reduce(math.max);
    final rawSpan = dMax - dMin;
    final targetSpan = math.max(minSpan, rawSpan * 1.12);
    final mid = 0.5 * (dMin + dMax);
    double axMin = mid - (0.5 * targetSpan);
    double axMax = mid + (0.5 * targetSpan);
    if (clampNonNegative && axMin < 0.0) {
      axMin = 0.0;
      axMax = targetSpan;
    }
    return LapOverlayStreamStats(
      metric: metric,
      isAvailable: true,
      validCount: rawCount,
      isInvertedAxis: metric.isInvertedAxis,
      dataMin: dMin,
      dataMax: dMax,
      axisMin: axMin,
      axisMax: axMax,
    );
  }

  ({
    LapRoutePolyline selectedPolyline,
    List<LapRoutePolyline> includedContextPolylines,
    List<LapRoutePolyline> excludedContextPolylines,
    GeoBounds selectedBounds,
    GeoBounds fullRunBounds,
    int totalRawBackgroundVertices,
    int totalRenderedBackgroundVertices,
    bool backgroundRdpApplied,
  }) _buildRoutePolylines({
    required List<EditableLap> editableLaps,
    required LapFilterState filterState,
    required Map<int, List<int>> cleanedIndicesByLap,
    required List<CleanedRecordData> fullCleaned,
    required int selectedLapIndex,
    required double selectedLapDistanceM,
  }) {
    final rawVerticesByLap = <int, List<GpsVertex>>{};
    int totalRawBgVertices = 0;

    for (final lap in editableLaps) {
      final indices = cleanedIndicesByLap[lap.lapIndex] ?? const <int>[];
      final rawVertices = extractLapVertices(indices, fullCleaned);
      rawVerticesByLap[lap.lapIndex] = rawVertices;
      if (lap.lapIndex != selectedLapIndex) {
        totalRawBgVertices += rawVertices.length;
      }
    }

    final applyBgRdp = totalRawBgVertices > backgroundRdpThresholdCount;

    LapRoutePolyline? selectedPolyline;
    final includedContext = <LapRoutePolyline>[];
    final excludedContext = <LapRoutePolyline>[];
    int totalRenderedBgVertices = 0;

    double? fullMinLat;
    double? fullMaxLat;
    double? fullMinLon;
    double? fullMaxLon;
    double? selMinLat;
    double? selMaxLat;
    double? selMinLon;
    double? selMaxLon;

    for (int i = 0; i < editableLaps.length; i++) {
      final lap = editableLaps[i];
      final rawVerts = rawVerticesByLap[lap.lapIndex] ?? const <GpsVertex>[];
      final isSelected = lap.lapIndex == selectedLapIndex;
      final isIncluded = filterState.isIncluded(lap);

      for (final v in rawVerts) {
        fullMinLat = fullMinLat == null
            ? v.latitudeDeg
            : math.min(fullMinLat, v.latitudeDeg);
        fullMaxLat = fullMaxLat == null
            ? v.latitudeDeg
            : math.max(fullMaxLat, v.latitudeDeg);
        fullMinLon = fullMinLon == null
            ? v.longitudeDeg
            : math.min(fullMinLon, v.longitudeDeg);
        fullMaxLon = fullMaxLon == null
            ? v.longitudeDeg
            : math.max(fullMaxLon, v.longitudeDeg);
        if (isSelected) {
          selMinLat = selMinLat == null
              ? v.latitudeDeg
              : math.min(selMinLat, v.latitudeDeg);
          selMaxLat = selMaxLat == null
              ? v.latitudeDeg
              : math.max(selMaxLat, v.latitudeDeg);
          selMinLon = selMinLon == null
              ? v.longitudeDeg
              : math.min(selMinLon, v.longitudeDeg);
          selMaxLon = selMaxLon == null
              ? v.longitudeDeg
              : math.max(selMaxLon, v.longitudeDeg);
        }
      }

      final startPin = rawVerts.isNotEmpty ? rawVerts.first : null;
      final endPin = rawVerts.isNotEmpty ? rawVerts.last : null;

      // Render-only leading boundary stitch with E_{k-1} (§11.1.3)
      final stitched = stitchLeadingLapVertex(
        rawVerts,
        i > 0 ? rawVerticesByLap[editableLaps[i - 1].lapIndex] : null,
      );

      final rawSubSegments = splitOnTrackBreaks(stitched);
      final List<DirectionalChevron> chevrons;
      final bool isClosedLoopOverlap;
      final double endBackwardTangentRad;

      if (isSelected) {
        final unsimplifiedNoStitch = splitOnTrackBreaks(rawVerts);
        chevrons = _buildDirectionalChevrons(
          unsimplifiedNoStitch,
          selectedLapDistanceM,
        );
        if (startPin != null && endPin != null) {
          isClosedLoopOverlap = SignalCleaner.haversineDistanceM(
                startPin.latitudeDeg,
                startPin.longitudeDeg,
                endPin.latitudeDeg,
                endPin.longitudeDeg,
              ) <
              closedLoopOverlapThresholdM;
          endBackwardTangentRad = _computeEndBackwardTangent(rawVerts);
        } else {
          isClosedLoopOverlap = false;
          endBackwardTangentRad = 0.0;
        }
      } else {
        chevrons = const [];
        isClosedLoopOverlap = false;
        endBackwardTangentRad = 0.0;
      }

      final bool simplifyThisLap = isSelected
          ? rawVerts.length > selectedRdpThresholdCount
          : applyBgRdp;
      final double epsilon =
          isSelected ? selectedRdpEpsilonM : backgroundRdpEpsilonM;

      final finalSubSegments = <List<GpsVertex>>[];
      int renderedCount = 0;
      for (final seg in rawSubSegments) {
        final List<GpsVertex> outSeg;
        if (!simplifyThisLap || seg.length <= 2) {
          outSeg = seg;
        } else if (seg.first.isRenderStitch && seg.length > 2) {
          outSeg = [
            seg.first,
            ...simplifyPolylineRdp(seg.sublist(1), epsilon),
          ];
        } else {
          outSeg = simplifyPolylineRdp(seg, epsilon);
        }
        finalSubSegments.add(outSeg);
        for (final v in outSeg) {
          if (!v.isRenderStitch) renderedCount++;
        }
      }

      final polyline = LapRoutePolyline(
        lapIndex: lap.lapIndex,
        lapPhase: lap.phase,
        isIncluded: isIncluded,
        isSelected: isSelected,
        rawVertexCount: rawVerts.length,
        renderedVertexCount: renderedCount,
        wasSimplified: simplifyThisLap && renderedCount < rawVerts.length,
        subSegments: finalSubSegments,
        chevrons: chevrons,
        startPin: startPin,
        endPin: endPin,
        isClosedLoopOverlap: isClosedLoopOverlap,
        endBackwardTangentRad: endBackwardTangentRad,
      );

      if (isSelected) {
        selectedPolyline = polyline;
      } else {
        totalRenderedBgVertices += renderedCount;
        if (isIncluded) {
          includedContext.add(polyline);
        } else {
          excludedContext.add(polyline);
        }
      }
    }

    final fullBounds = (fullMinLat != null &&
            fullMaxLat != null &&
            fullMinLon != null &&
            fullMaxLon != null)
        ? GeoBounds(
            minLatDeg: fullMinLat,
            maxLatDeg: fullMaxLat,
            minLonDeg: fullMinLon,
            maxLonDeg: fullMaxLon,
          )
        : const GeoBounds.empty();

    final selectedBounds = (selMinLat != null &&
            selMaxLat != null &&
            selMinLon != null &&
            selMaxLon != null)
        ? GeoBounds(
            minLatDeg: selMinLat,
            maxLatDeg: selMaxLat,
            minLonDeg: selMinLon,
            maxLonDeg: selMaxLon,
          )
        : fullBounds;

    return (
      selectedPolyline: selectedPolyline!,
      includedContextPolylines: includedContext,
      excludedContextPolylines: excludedContext,
      selectedBounds: selectedBounds,
      fullRunBounds: fullBounds,
      totalRawBackgroundVertices: totalRawBgVertices,
      totalRenderedBackgroundVertices: totalRenderedBgVertices,
      backgroundRdpApplied: applyBgRdp,
    );
  }

  /// Extracts valid WGS-84 polyline vertices with 5s smoothed speed for a lap's record indices.
  static List<GpsVertex> extractLapVertices(
    List<int> indices,
    List<CleanedRecordData> fullCleaned,
  ) {
    final n = indices.length;
    if (n == 0) return const [];

    final smoothed5sSpeed = List<double>.filled(n, 0.0);
    for (int j = 0; j < n; j++) {
      final lo = math.max(0, j - 2);
      final hi = math.min(n - 1, j + 2);
      double sum = 0.0;
      for (int k = lo; k <= hi; k++) {
        sum += fullCleaned[indices[k]].speedMs;
      }
      smoothed5sSpeed[j] = sum / (hi - lo + 1);
    }

    final vertices = <GpsVertex>[];
    for (int j = 0; j < n; j++) {
      final r = fullCleaned[indices[j]];
      if (!r.isGpsValid || r.latitudeDeg == null || r.longitudeDeg == null) {
        continue;
      }
      vertices.add(GpsVertex(
        latitudeDeg: r.latitudeDeg!,
        longitudeDeg: r.longitudeDeg!,
        rawElapsedSec: r.elapsedSec,
        rawDistanceM: r.distanceM,
        gradePercent: r.gradePercent,
        smoothed5sSpeedMs: smoothed5sSpeed[j],
        isGpsTrackBreak: r.isGpsTrackBreak,
      ));
    }
    return vertices;
  }

  /// Prepends a render-only stitch vertex from the previous lap's tail when contiguous (§11.1.3).
  static List<GpsVertex> stitchLeadingLapVertex(
    List<GpsVertex> rawVerts,
    List<GpsVertex>? prevRawVerts,
  ) {
    final stitched = List<GpsVertex>.from(rawVerts);
    if (rawVerts.isNotEmpty && prevRawVerts != null && prevRawVerts.isNotEmpty) {
      final prevLast = prevRawVerts.last;
      final currFirst = rawVerts.first;
      final dt = currFirst.rawElapsedSec - prevLast.rawElapsedSec;
      final d = SignalCleaner.haversineDistanceM(
        prevLast.latitudeDeg,
        prevLast.longitudeDeg,
        currFirst.latitudeDeg,
        currFirst.longitudeDeg,
      );
      if (!currFirst.isGpsTrackBreak && dt <= 3.0 && d <= 45.0) {
        stitched.insert(
          0,
          prevLast.copyWith(isRenderStitch: true, isGpsTrackBreak: false),
        );
      }
    }
    return stitched;
  }

  /// Splits [vertices] into contiguous sub-segments across GPS track breaks.
  static List<List<GpsVertex>> splitOnTrackBreaks(List<GpsVertex> vertices) {
    if (vertices.isEmpty) return const [];
    final segments = <List<GpsVertex>>[<GpsVertex>[vertices.first]];
    for (int i = 1; i < vertices.length; i++) {
      final v = vertices[i];
      if (v.isGpsTrackBreak) {
        segments.add(<GpsVertex>[v]);
      } else {
        segments.last.add(v);
      }
    }
    return segments;
  }

  static List<DirectionalChevron> _buildDirectionalChevrons(
    List<List<GpsVertex>> subSegments,
    double lapDistanceM,
  ) {
    double totalGpsLen = 0.0;
    for (final seg in subSegments) {
      for (int i = 1; i < seg.length; i++) {
        totalGpsLen += SignalCleaner.haversineDistanceM(
          seg[i - 1].latitudeDeg,
          seg[i - 1].longitudeDeg,
          seg[i].latitudeDeg,
          seg[i].longitudeDeg,
        );
      }
    }
    if (totalGpsLen < 85.0) return const [];

    final effectiveLen = lapDistanceM > 0.0 ? lapDistanceM : totalGpsLen;
    final stepM = (effectiveLen / 6.0).clamp(120.0, 350.0);
    final chevrons = <DirectionalChevron>[];

    double cumDist = 0.0;
    double nextTarget = math.max(40.0, stepM);

    for (final seg in subSegments) {
      for (int i = 1; i < seg.length; i++) {
        final a = seg[i - 1];
        final b = seg[i];
        final segDist = SignalCleaner.haversineDistanceM(
          a.latitudeDeg,
          a.longitudeDeg,
          b.latitudeDeg,
          b.longitudeDeg,
        );
        if (segDist <= 0.1) continue;

        final segStartDist = cumDist;
        final segEndDist = cumDist + segDist;

        while (nextTarget <= segEndDist) {
          if (nextTarget >= 40.0 && nextTarget <= totalGpsLen - 40.0) {
            final t = ((nextTarget - segStartDist) / segDist).clamp(0.0, 1.0);
            final lat = a.latitudeDeg + (b.latitudeDeg - a.latitudeDeg) * t;
            final lon = a.longitudeDeg + (b.longitudeDeg - a.longitudeDeg) * t;
            final bearing = WebMercatorProjection.bearingRad(
              a.latitudeDeg,
              a.longitudeDeg,
              b.latitudeDeg,
              b.longitudeDeg,
            );
            chevrons.add(DirectionalChevron(
              latitudeDeg: lat,
              longitudeDeg: lon,
              bearingRad: bearing,
            ));
          }
          nextTarget += stepM;
        }
        cumDist = segEndDist;
      }
    }
    return chevrons;
  }

  static double _computeEndBackwardTangent(List<GpsVertex> rawVerts) {
    if (rawVerts.length < 2) return 0.0;
    final end = rawVerts.last;
    for (int i = rawVerts.length - 2; i >= 0; i--) {
      final prev = rawVerts[i];
      if (SignalCleaner.haversineDistanceM(
            prev.latitudeDeg,
            prev.longitudeDeg,
            end.latitudeDeg,
            end.longitudeDeg,
          ) >=
          0.5) {
        return WebMercatorProjection.bearingRad(
          end.latitudeDeg,
          end.longitudeDeg,
          prev.latitudeDeg,
          prev.longitudeDeg,
        );
      }
    }
    return 0.0;
  }

  static double? _mean(Iterable<double?> values) {
    final list = values.whereType<double>().toList();
    if (list.isEmpty) return null;
    return list.reduce((a, b) => a + b) / list.length;
  }
}
