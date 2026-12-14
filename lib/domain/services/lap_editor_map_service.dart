import 'dart:math' as math;

import '../models/editable_lap.dart';
import '../models/heuristic_phase_detection.dart';
import '../models/lap_editor_map_data.dart';
import '../models/lap_filter_state.dart';
import '../models/lap_inspector_data.dart';
import '../models/lap_track_telemetry.dart';
import '../models/raw_fit_activity.dart';
import 'activity_phase_filter_service.dart';
import 'biomechanics_engine.dart';
import 'lap_inspector_service.dart';
import 'signal_cleaner.dart';

/// Pure-Dart builder for draft-reactive full-run GPS snapshots and O(log M)
/// cursor beacon + 5s smoothed telemetry resolution in the Lap Editor Modal.
class LapEditorMapService {
  static const int fullRunRdpThresholdCount = 2500;
  static const double fullRunRdpEpsilonM = 3.0;
  static const double minActiveSpeedMs = 1.80;

  const LapEditorMapService();

  /// Builds a lightweight full-run [LapEditorMapSnapshot] for [draftLaps] & [draftFilterState].
  LapEditorMapSnapshot buildFullRunSnapshot({
    required PreparedRawActivity prepared,
    required List<EditableLap> draftLaps,
    required LapFilterState draftFilterState,
  }) {
    final fullCleaned = prepared.fullCleanedRecords;
    if (!prepared.gpsTrackQuality.hasValidGpsTrack ||
        draftLaps.isEmpty ||
        fullCleaned.isEmpty) {
      return const LapEditorMapSnapshot.empty();
    }

    final owners = const ActivityPhaseFilterService()
        .assignRecordsToLaps(draftLaps, fullCleaned);
    final cleanedIndicesByLap = <int, List<int>>{};
    for (int i = 0; i < fullCleaned.length; i++) {
      final owner = owners[i];
      if (owner > 0) {
        cleanedIndicesByLap.putIfAbsent(owner, () => []).add(i);
      }
    }

    final rawVerticesByLap = <int, List<GpsVertex>>{};
    int totalRawVertices = 0;
    double? minLat;
    double? maxLat;
    double? minLon;
    double? maxLon;
    GpsVertex? startPin;
    GpsVertex? endPin;

    for (final lap in draftLaps) {
      final indices = cleanedIndicesByLap[lap.lapIndex] ?? const <int>[];
      final verts = LapInspectorService.extractLapVertices(indices, fullCleaned);
      rawVerticesByLap[lap.lapIndex] = verts;
      totalRawVertices += verts.length;
      if (verts.isNotEmpty) {
        startPin ??= verts.first;
        endPin = verts.last;
        for (final v in verts) {
          minLat = minLat == null ? v.latitudeDeg : math.min(minLat, v.latitudeDeg);
          maxLat = maxLat == null ? v.latitudeDeg : math.max(maxLat, v.latitudeDeg);
          minLon = minLon == null ? v.longitudeDeg : math.min(minLon, v.longitudeDeg);
          maxLon = maxLon == null ? v.longitudeDeg : math.max(maxLon, v.longitudeDeg);
        }
      }
    }

    final bool applyRdp = totalRawVertices > fullRunRdpThresholdCount;
    final segments = <LapEditorPhaseSegment>[];
    int totalRenderedVertices = 0;

    for (int i = 0; i < draftLaps.length; i++) {
      final lap = draftLaps[i];
      final rawVerts = rawVerticesByLap[lap.lapIndex] ?? const <GpsVertex>[];
      final prevVerts = i > 0
          ? (rawVerticesByLap[draftLaps[i - 1].lapIndex] ?? const <GpsVertex>[])
          : null;
      final stitched =
          LapInspectorService.stitchLeadingLapVertex(rawVerts, prevVerts);
      final rawSubSegs = LapInspectorService.splitOnTrackBreaks(stitched);

      final finalSubSegs = <List<GpsVertex>>[];
      for (final seg in rawSubSegs) {
        final List<GpsVertex> outSeg;
        if (!applyRdp || seg.length <= 2) {
          outSeg = seg;
        } else if (seg.first.isRenderStitch && seg.length > 2) {
          outSeg = [
            seg.first,
            ...LapInspectorService.simplifyPolylineRdp(
              seg.sublist(1),
              fullRunRdpEpsilonM,
            ),
          ];
        } else {
          outSeg = LapInspectorService.simplifyPolylineRdp(
            seg,
            fullRunRdpEpsilonM,
          );
        }
        finalSubSegs.add(outSeg);
        for (final v in outSeg) {
          if (!v.isRenderStitch) totalRenderedVertices++;
        }
      }

      segments.add(LapEditorPhaseSegment(
        lapIndex: lap.lapIndex,
        phase: lap.phase,
        isIncluded: draftFilterState.isIncluded(lap),
        subSegments: finalSubSegs,
      ));
    }

    final interiorPins = <LapEditorBoundaryPin>[];
    for (int i = 0; i < draftLaps.length - 1; i++) {
      final left = draftLaps[i];
      final right = draftLaps[i + 1];
      final pt = resolveGpsAtDistance(fullCleaned, left.endDistanceM);
      if (pt != null) {
        interiorPins.add(LapEditorBoundaryPin(
          markerIndex: i,
          leftLapIndex: left.lapIndex,
          rightLapIndex: right.lapIndex,
          distanceM: left.endDistanceM,
          latDeg: pt.latDeg,
          lonDeg: pt.lonDeg,
        ));
      }
    }

    final bounds = (minLat != null &&
            maxLat != null &&
            minLon != null &&
            maxLon != null)
        ? GeoBounds(
            minLatDeg: minLat,
            maxLatDeg: maxLat,
            minLonDeg: minLon,
            maxLonDeg: maxLon,
          )
        : const GeoBounds.empty();

    return LapEditorMapSnapshot(
      hasValidGpsTrack: !bounds.isEmpty,
      fullRunBounds: bounds,
      segments: segments,
      startPin: startPin,
      endPin: endPin,
      interiorBoundaryPins: interiorPins,
      rdpApplied: applyRdp && totalRenderedVertices < totalRawVertices,
      totalRawVertices: totalRawVertices,
      totalRenderedVertices: totalRenderedVertices,
    );
  }

  /// Computes the tight WGS-84 [GeoBounds] spanning all vertices belonging to
  /// [lapIndices] in [snapshot], or `null` when unavailable (indoor / empty).
  static GeoBounds? boundsForLaps(
    LapEditorMapSnapshot snapshot,
    Set<int> lapIndices,
  ) {
    if (!snapshot.hasValidGpsTrack ||
        lapIndices.isEmpty ||
        snapshot.segments.isEmpty) {
      return null;
    }
    double? minLat;
    double? maxLat;
    double? minLon;
    double? maxLon;
    for (final seg in snapshot.segments) {
      if (!lapIndices.contains(seg.lapIndex)) continue;
      for (final sub in seg.subSegments) {
        for (final v in sub) {
          if (v.isRenderStitch) continue;
          minLat =
              minLat == null ? v.latitudeDeg : math.min(minLat, v.latitudeDeg);
          maxLat =
              maxLat == null ? v.latitudeDeg : math.max(maxLat, v.latitudeDeg);
          minLon = minLon == null
              ? v.longitudeDeg
              : math.min(minLon, v.longitudeDeg);
          maxLon = maxLon == null
              ? v.longitudeDeg
              : math.max(maxLon, v.longitudeDeg);
        }
      }
    }
    if (minLat == null ||
        maxLat == null ||
        minLon == null ||
        maxLon == null) {
      return null;
    }
    final bounds = GeoBounds(
      minLatDeg: minLat,
      maxLatDeg: maxLat,
      minLonDeg: minLon,
      maxLonDeg: maxLon,
    );
    return bounds.isEmpty ? null : bounds;
  }

  /// Resolves WGS-84 coordinates at [distanceM] in O(log M) with sub-second
  /// linear interpolation and ±15.0 s / ±75.0 m nearest-valid GPS fallback (§13.4.2).
  static ({double latDeg, double lonDeg})? resolveGpsAtDistance(
    List<CleanedRecordData> records,
    double distanceM,
  ) {
    if (records.isEmpty || !distanceM.isFinite) return null;

    final (:lo, :hi, :nearestIdx) =
        _findBoundingIndicesByDistance(records, distanceM);
    final rLo = records[lo];
    final rHi = records[hi];
    final nearest = records[nearestIdx];

    if (lo != hi &&
        rLo.isGpsValid &&
        rHi.isGpsValid &&
        rLo.latitudeDeg != null &&
        rLo.longitudeDeg != null &&
        rHi.latitudeDeg != null &&
        rHi.longitudeDeg != null &&
        !rHi.isGpsTrackBreak &&
        (rHi.elapsedSec - rLo.elapsedSec) <= 4.0 &&
        rHi.distanceM > rLo.distanceM) {
      final alpha =
          ((distanceM - rLo.distanceM) / (rHi.distanceM - rLo.distanceM))
              .clamp(0.0, 1.0);
      return (
        latDeg: rLo.latitudeDeg! + (rHi.latitudeDeg! - rLo.latitudeDeg!) * alpha,
        lonDeg:
            rLo.longitudeDeg! + (rHi.longitudeDeg! - rLo.longitudeDeg!) * alpha,
      );
    }

    if (nearest.isGpsValid &&
        nearest.latitudeDeg != null &&
        nearest.longitudeDeg != null) {
      return (latDeg: nearest.latitudeDeg!, lonDeg: nearest.longitudeDeg!);
    }

    CleanedRecordData? bestCandidate;
    double bestDistDelta = double.infinity;

    for (int offset = 1; offset < records.length; offset++) {
      final left = nearestIdx - offset;
      final right = nearestIdx + offset;
      bool leftInWindow = false;
      bool rightInWindow = false;

      if (left >= 0) {
        final c = records[left];
        final dt = (c.elapsedSec - nearest.elapsedSec).abs();
        final dd = (c.distanceM - distanceM).abs();
        if (dt <= 15.0 || dd <= 75.0) {
          leftInWindow = true;
          if (c.isGpsValid && c.latitudeDeg != null && c.longitudeDeg != null) {
            if (dd < bestDistDelta) {
              bestDistDelta = dd;
              bestCandidate = c;
            }
          }
        }
      }

      if (right < records.length) {
        final c = records[right];
        final dt = (c.elapsedSec - nearest.elapsedSec).abs();
        final dd = (c.distanceM - distanceM).abs();
        if (dt <= 15.0 || dd <= 75.0) {
          rightInWindow = true;
          if (c.isGpsValid && c.latitudeDeg != null && c.longitudeDeg != null) {
            if (dd < bestDistDelta) {
              bestDistDelta = dd;
              bestCandidate = c;
            }
          }
        }
      }

      if (!leftInWindow && !rightInWindow) break;
    }

    if (bestCandidate != null) {
      return (
        latDeg: bestCandidate.latitudeDeg!,
        lonDeg: bestCandidate.longitudeDeg!,
      );
    }
    return null;
  }

  /// Resolves full live hover telemetry (lap, phase, elapsed, alt, 5s Pace/GAP, HR, beacon).
  static LapEditorCursorTelemetry resolveCursorTelemetry({
    required PreparedRawActivity prepared,
    required List<EditableLap> draftLaps,
    required LapFilterState draftFilterState,
    required double distanceM,
  }) {
    final totalDist = prepared.rawTotalDistanceM;
    final clampedDist = distanceM.isFinite
        ? distanceM.clamp(0.0, math.max(0.0, totalDist)).toDouble()
        : 0.0;

    EditableLap? containingLap;
    for (final lap in draftLaps) {
      if (clampedDist >= lap.startDistanceM - 1e-6 &&
          clampedDist <= lap.endDistanceM + 1e-6) {
        containingLap = lap;
        break;
      }
    }
    containingLap ??= draftLaps.isNotEmpty ? draftLaps.last : null;

    final int lapIndex = containingLap?.lapIndex ?? 1;
    final LapPhase lapPhase = containingLap?.phase ?? LapPhase.unknown;
    final bool isIncluded =
        containingLap != null ? draftFilterState.isIncluded(containingLap) : true;
    final double elapsedSec =
        prepared.interpolateElapsedSecAtDistance(clampedDist);

    final records = prepared.fullCleanedRecords;
    if (records.isEmpty) {
      return LapEditorCursorTelemetry(
        distanceM: clampedDist,
        elapsedSec: elapsedSec,
        lapIndex: lapIndex,
        lapPhase: lapPhase,
        isIncluded: isIncluded,
        hasBeacon: false,
      );
    }

    final (:lo, :hi, :nearestIdx) =
        _findBoundingIndicesByDistance(records, clampedDist);
    final rLo = records[lo];
    final rHi = records[hi];
    final nearest = records[nearestIdx];

    final bool hasAltStream =
        LapTrackStreamAvailability.fromPrepared(prepared)
            .hasValidElevationStream;
    double? altitudeM;
    double? gradePercent;
    if (hasAltStream) {
      if (lo != hi && rHi.distanceM > rLo.distanceM) {
        final alpha =
            ((clampedDist - rLo.distanceM) / (rHi.distanceM - rLo.distanceM))
                .clamp(0.0, 1.0);
        altitudeM = rLo.altitudeM + (rHi.altitudeM - rLo.altitudeM) * alpha;
        gradePercent =
            rLo.gradePercent + (rHi.gradePercent - rLo.gradePercent) * alpha;
      } else {
        altitudeM = nearest.altitudeM;
        gradePercent = nearest.gradePercent;
      }
    }

    final lo5 = math.max(0, nearestIdx - 2);
    final hi5 = math.min(records.length - 1, nearestIdx + 2);
    double paceSum = 0.0;
    int paceCount = 0;
    double gapSum = 0.0;
    int gapCount = 0;
    for (int k = lo5; k <= hi5; k++) {
      final w = records[k];
      if (w.speedMs >= minActiveSpeedMs) {
        final pace = w.paceSecPerKm > 0.0 ? w.paceSecPerKm : (1000.0 / w.speedMs);
        paceSum += pace;
        paceCount++;
        final gapSpeed =
            BiomechanicsEngine.computeGapSpeed(w.speedMs, w.gradePercent);
        if (gapSpeed > 0.1) {
          gapSum += 1000.0 / gapSpeed;
          gapCount++;
        }
      }
    }

    final double? smoothedPace = nearest.speedMs >= minActiveSpeedMs && paceCount > 0
        ? (paceSum / paceCount).clamp(150.0, 600.0)
        : null;
    final double? smoothedGap = nearest.speedMs >= minActiveSpeedMs && gapCount > 0
        ? (gapSum / gapCount).clamp(150.0, 600.0)
        : null;

    double? hr = nearest.heartRateBpm;
    if (hr == null && lo != hi) {
      hr = rLo.heartRateBpm ?? rHi.heartRateBpm;
    }

    final beacon = prepared.gpsTrackQuality.hasValidGpsTrack
        ? resolveGpsAtDistance(records, clampedDist)
        : null;

    return LapEditorCursorTelemetry(
      distanceM: clampedDist,
      elapsedSec: elapsedSec,
      lapIndex: lapIndex,
      lapPhase: lapPhase,
      isIncluded: isIncluded,
      altitudeM: altitudeM,
      gradePercent: gradePercent,
      smoothed5sPaceSecPerKm: smoothedPace,
      smoothed5sGapSecPerKm: smoothedGap,
      heartRateBpm: hr,
      hasBeacon: beacon != null,
      beaconLatDeg: beacon?.latDeg,
      beaconLonDeg: beacon?.lonDeg,
    );
  }

  static ({int lo, int hi, int nearestIdx}) _findBoundingIndicesByDistance(
    List<CleanedRecordData> records,
    double distanceM,
  ) {
    if (records.length == 1) {
      return (lo: 0, hi: 0, nearestIdx: 0);
    }
    if (distanceM <= records.first.distanceM) {
      return (lo: 0, hi: 1, nearestIdx: 0);
    }
    if (distanceM >= records.last.distanceM) {
      final last = records.length - 1;
      return (lo: last - 1, hi: last, nearestIdx: last);
    }

    int low = 0;
    int high = records.length - 1;
    while (low + 1 < high) {
      final mid = (low + high) >> 1;
      if (records[mid].distanceM <= distanceM) {
        low = mid;
      } else {
        high = mid;
      }
    }
    final dLo = (distanceM - records[low].distanceM).abs();
    final dHi = (records[high].distanceM - distanceM).abs();
    return (lo: low, hi: high, nearestIdx: dLo <= dHi ? low : high);
  }
}
