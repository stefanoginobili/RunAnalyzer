import 'dart:math' as math;

import '../models/editable_lap.dart';
import '../models/heuristic_phase_detection.dart';
import '../models/raw_fit_activity.dart';
import 'heuristic_warmup_detector.dart';
import 'signal_cleaner.dart';

class LapEditorService {
  static const double minLapDistanceM = 50.0;
  static const double heuristicSnapToleranceM = 120.0;
  static const double minHeuristicPhaseDistanceM = 500.0;

  const LapEditorService();

  /// O(log N) binary-search + linear interpolation lookup mapping raw activity
  /// distance (m) to cumulative elapsed time (sec) along sorted [records].
  static double interpolateElapsedSecAtDistance(
    List<CleanedRecordData> records,
    double distanceM,
  ) {
    if (records.isEmpty) return 0.0;
    if (distanceM <= records.first.distanceM) return records.first.elapsedSec;
    if (distanceM >= records.last.distanceM) return records.last.elapsedSec;

    int lo = 0;
    int hi = records.length - 1;
    while (lo + 1 < hi) {
      final mid = (lo + hi) >> 1;
      if (records[mid].distanceM < distanceM) {
        lo = mid;
      } else {
        hi = mid;
      }
    }

    final d0 = records[lo].distanceM;
    final d1 = records[hi].distanceM;
    final t0 = records[lo].elapsedSec;
    final t1 = records[hi].elapsedSec;
    final span = d1 - d0;
    if (span.abs() <= 1e-6) return t0;

    final frac = ((distanceM - d0) / span).clamp(0.0, 1.0);
    return t0 + frac * (t1 - t0);
  }

  /// Formats elapsed or split duration cleanly: `MM:SS` under 1 hour, `H:MM:SS` at >= 1 hour.
  static String formatClockDuration(double sec) {
    if (!sec.isFinite || sec <= 0.0) return '00:00';
    final total = sec.round();
    final hours = total ~/ 3600;
    final mins = (total % 3600) ~/ 60;
    final secs = total % 60;
    if (hours > 0) {
      return '$hours:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  List<EditableLap> fromFitLaps({
    required List<ResolvedRawLap> resolvedRawLaps,
    required double rawTotalDistanceM,
  }) {
    final positive =
        resolvedRawLaps.where((l) => l.rawDistanceM > 1e-6).toList();
    if (positive.isEmpty) {
      return fromAuto1Km(rawTotalDistanceM: rawTotalDistanceM);
    }

    final totalDist = rawTotalDistanceM > 0.0
        ? rawTotalDistanceM
        : positive.last.rawEndDistanceM;
    final out = <EditableLap>[];
    for (int i = 0; i < positive.length; i++) {
      final resolved = positive[i];
      final startDist = i == 0 ? 0.0 : out.last.endDistanceM;
      final rawEnd =
          resolved.rawEndDistanceM.clamp(startDist, totalDist).toDouble();
      final endDist =
          i == positive.length - 1 ? math.max(startDist, totalDist) : rawEnd;
      out.add(EditableLap(
        lapIndex: i + 1,
        startDistanceM: startDist,
        endDistanceM: endDist,
        phase: resolved.resolvedPhase,
        isPhaseManuallyEdited: false,
      ));
    }
    return out;
  }

  List<EditableLap> fromAuto1Km({required double rawTotalDistanceM}) {
    if (rawTotalDistanceM <= 0.0) return const [];

    final mMax = (rawTotalDistanceM / 1000.0).floor();
    final interior = <double>[
      for (int m = 1; m <= mMax; m++) 1000.0 * m,
    ];
    if (interior.isNotEmpty &&
        (rawTotalDistanceM - interior.last) < minLapDistanceM) {
      interior.removeLast();
    }

    final out = <EditableLap>[];
    double start = 0.0;
    int idx = 1;
    for (final boundary in interior) {
      out.add(EditableLap(
        lapIndex: idx++,
        startDistanceM: start,
        endDistanceM: boundary,
        phase: LapPhase.unknown,
        isPhaseManuallyEdited: false,
      ));
      start = boundary;
    }
    out.add(EditableLap(
      lapIndex: idx,
      startDistanceM: start,
      endDistanceM: rawTotalDistanceM,
      phase: LapPhase.unknown,
      isPhaseManuallyEdited: false,
    ));
    return out;
  }

  bool canAddMarkerAt(List<EditableLap> laps, double distanceM) {
    return _findSplitTargetIndex(laps, distanceM) != null;
  }

  List<EditableLap> addMarkerAt(List<EditableLap> laps, double distanceM) {
    final targetIdx = _findSplitTargetIndex(laps, distanceM);
    if (targetIdx == null) return laps;

    final target = laps[targetIdx];
    final clampedDist = distanceM
        .clamp(
          target.startDistanceM + minLapDistanceM,
          target.endDistanceM - minLapDistanceM,
        )
        .toDouble();

    final updated = <EditableLap>[
      ...laps.sublist(0, targetIdx),
      target.copyWith(endDistanceM: clampedDist),
      target.copyWith(startDistanceM: clampedDist),
      ...laps.sublist(targetIdx + 1),
    ];
    return _renumberSequentially(updated);
  }

  List<EditableLap> removeMarkerAt(List<EditableLap> laps, int markerIndex) {
    if (markerIndex < 0 || markerIndex >= laps.length - 1) {
      return laps;
    }

    final left = laps[markerIndex];
    final right = laps[markerIndex + 1];
    final takeRight = right.distanceM > left.distanceM;
    final merged = EditableLap(
      lapIndex: left.lapIndex,
      startDistanceM: left.startDistanceM,
      endDistanceM: right.endDistanceM,
      phase: takeRight ? right.phase : left.phase,
      isPhaseManuallyEdited:
          takeRight ? right.isPhaseManuallyEdited : left.isPhaseManuallyEdited,
    );

    final updated = <EditableLap>[
      ...laps.sublist(0, markerIndex),
      merged,
      ...laps.sublist(markerIndex + 2),
    ];
    return _renumberSequentially(updated);
  }

  List<EditableLap> moveMarkerTo(
    List<EditableLap> laps,
    int markerIndex,
    double newDistanceM,
  ) {
    if (markerIndex < 0 || markerIndex >= laps.length - 1) {
      return laps;
    }

    final left = laps[markerIndex];
    final right = laps[markerIndex + 1];
    final minAllowed = left.startDistanceM + minLapDistanceM;
    final maxAllowed = right.endDistanceM - minLapDistanceM;
    if (minAllowed > maxAllowed) {
      return laps;
    }

    final clamped = newDistanceM.clamp(minAllowed, maxAllowed).toDouble();
    if ((clamped - left.endDistanceM).abs() < 1e-9) {
      return laps;
    }

    final updated = List<EditableLap>.from(laps);
    updated[markerIndex] = left.copyWith(endDistanceM: clamped);
    updated[markerIndex + 1] = right.copyWith(startDistanceM: clamped);
    return updated;
  }

  List<EditableLap> setLapPhase(
    List<EditableLap> laps,
    int lapIndex,
    LapPhase phase,
  ) {
    return laps
        .map((lap) => lap.lapIndex == lapIndex
            ? lap.copyWith(phase: phase, isPhaseManuallyEdited: true)
            : lap)
        .toList();
  }

  /// Applies heuristic Warm-Up / Cool-Down detection (§10.2) by snapping within
  /// 120.0 m to nearby interior boundaries when core-block rules hold,
  /// consolidating leading Warm-Up / trailing Cool-Down into single laps, and
  /// preserving all core interior boundaries & original phases (e.g. Unstructured).
  List<EditableLap> applyHeuristicPhaseLaps({
    required List<EditableLap> laps,
    required HeuristicPhaseSuggestion suggestion,
    required double rawTotalDistanceM,
    required double rawTotalActiveSec,
    List<CleanedRecordData>? fullCleaned,
  }) {
    if (laps.isEmpty || !suggestion.hasSuggestion || rawTotalDistanceM <= 0.0) {
      return laps;
    }

    final interior = <double>[
      for (int i = 0; i < laps.length - 1; i++) laps[i].endDistanceM,
    ];

    final List<double>? dists = fullCleaned != null && fullCleaned.isNotEmpty
        ? HeuristicWarmupDetector.computeMonotonicDistances(fullCleaned)
        : null;
    final List<double>? cumActive = fullCleaned != null && fullCleaned.isNotEmpty
        ? HeuristicWarmupDetector.computeCumulativeActiveSec(fullCleaned)
        : null;

    bool satisfiesCore(double startM, double endM) {
      final coreDist = endM - startM;
      if (coreDist < math.max(2000.0, 0.50 * rawTotalDistanceM)) {
        return false;
      }
      if (rawTotalActiveSec <= 0.0) return true;
      final double coreActiveSec;
      if (fullCleaned != null && dists != null && cumActive != null) {
        final sAct = startM <= 1e-6
            ? 0.0
            : HeuristicWarmupDetector.lookupByDistance(
                fullCleaned,
                dists,
                cumActive,
                startM,
              ).$2;
        final eAct = endM >= rawTotalDistanceM - 1e-6
            ? cumActive.last
            : HeuristicWarmupDetector.lookupByDistance(
                fullCleaned,
                dists,
                cumActive,
                endM,
              ).$2;
        coreActiveSec = math.max(0.0, eAct - sAct);
      } else {
        coreActiveSec = rawTotalActiveSec * (coreDist / rawTotalDistanceM);
      }
      return coreActiveSec >= math.max(900.0, 0.50 * rawTotalActiveSec);
    }

    double? dStarWu;
    if (suggestion.hasSuggestedWarmup &&
        suggestion.suggestedWarmupEndDistanceM != null) {
      final dWu = suggestion.suggestedWarmupEndDistanceM!;
      final rawCdEnd = suggestion.hasSuggestedCooldown &&
              suggestion.suggestedCooldownStartDistanceM != null
          ? suggestion.suggestedCooldownStartDistanceM!
          : rawTotalDistanceM;
      double? nearest;
      double bestDelta = double.infinity;
      for (final b in interior) {
        final delta = (dWu - b).abs();
        if (delta < bestDelta) {
          bestDelta = delta;
          nearest = b;
        }
      }
      if (nearest != null &&
          bestDelta <= heuristicSnapToleranceM &&
          nearest >= minHeuristicPhaseDistanceM &&
          nearest < rawCdEnd - minLapDistanceM &&
          satisfiesCore(nearest, rawCdEnd)) {
        dStarWu = nearest;
      } else {
        dStarWu = dWu;
      }
    }

    final effectiveStart = dStarWu ?? 0.0;
    double? dStarCd;
    if (suggestion.hasSuggestedCooldown &&
        suggestion.suggestedCooldownStartDistanceM != null) {
      final dCd = suggestion.suggestedCooldownStartDistanceM!;
      double? nearest;
      double bestDelta = double.infinity;
      for (final b in interior) {
        final delta = (dCd - b).abs();
        if (delta < bestDelta) {
          bestDelta = delta;
          nearest = b;
        }
      }
      if (nearest != null &&
          bestDelta <= heuristicSnapToleranceM &&
          (rawTotalDistanceM - nearest) >= minHeuristicPhaseDistanceM &&
          nearest > effectiveStart + minLapDistanceM &&
          satisfiesCore(effectiveStart, nearest)) {
        dStarCd = nearest;
      } else {
        dStarCd = dCd;
      }
    }

    final effectiveEnd = dStarCd ?? rawTotalDistanceM;
    if (effectiveEnd - effectiveStart < minLapDistanceM) {
      return laps;
    }

    final updated = <EditableLap>[];
    if (dStarWu != null && dStarWu > 1e-6) {
      updated.add(EditableLap(
        lapIndex: 1,
        startDistanceM: 0.0,
        endDistanceM: dStarWu,
        phase: LapPhase.warmup,
        isPhaseManuallyEdited: true,
      ));
    }

    for (final lap in laps) {
      final segStart = math.max(lap.startDistanceM, effectiveStart);
      final segEnd = math.min(lap.endDistanceM, effectiveEnd);
      if (segEnd - segStart > 1e-6) {
        updated.add(EditableLap(
          lapIndex: 0,
          startDistanceM: segStart,
          endDistanceM: segEnd,
          phase: lap.phase,
          isPhaseManuallyEdited: lap.isPhaseManuallyEdited,
        ));
      }
    }

    if (dStarCd != null && (rawTotalDistanceM - dStarCd) > 1e-6) {
      updated.add(EditableLap(
        lapIndex: 0,
        startDistanceM: dStarCd,
        endDistanceM: rawTotalDistanceM,
        phase: LapPhase.cooldown,
        isPhaseManuallyEdited: true,
      ));
    }

    return _renumberSequentially(updated);
  }

  int? _findSplitTargetIndex(List<EditableLap> laps, double distanceM) {
    for (int i = 0; i < laps.length; i++) {
      final lap = laps[i];
      if (distanceM >= lap.startDistanceM + minLapDistanceM - 1e-6 &&
          distanceM <= lap.endDistanceM - minLapDistanceM + 1e-6) {
        return i;
      }
    }
    return null;
  }

  List<EditableLap> _renumberSequentially(List<EditableLap> laps) {
    return [
      for (int i = 0; i < laps.length; i++) laps[i].copyWith(lapIndex: i + 1),
    ];
  }
}
