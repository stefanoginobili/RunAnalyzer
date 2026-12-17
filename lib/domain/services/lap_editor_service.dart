import 'dart:math' as math;

import '../models/editable_lap.dart';
import '../models/heuristic_phase_detection.dart';
import '../models/raw_fit_activity.dart';
import '../models/session_run_type.dart';
import 'heuristic_warmup_detector.dart';
import 'signal_cleaner.dart';

/// Legal distance, duration, and boundary shift bounds for a single [EditableLap].
class LapLengthBounds {
  final bool canEditLength;
  final bool isLastLap;
  final int markerIndex;
  final double minBoundaryM;
  final double maxBoundaryM;
  final double minDistanceM;
  final double maxDistanceM;
  final double minDurationSec;
  final double maxDurationSec;
  final double currentDistanceM;
  final double currentDurationSec;
  final double startElapsedSec;
  final double endElapsedSec;

  const LapLengthBounds({
    required this.canEditLength,
    required this.isLastLap,
    required this.markerIndex,
    required this.minBoundaryM,
    required this.maxBoundaryM,
    required this.minDistanceM,
    required this.maxDistanceM,
    required this.minDurationSec,
    required this.maxDurationSec,
    required this.currentDistanceM,
    required this.currentDurationSec,
    required this.startElapsedSec,
    required this.endElapsedSec,
  });
}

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

  /// O(log M) inverse lookup mapping cumulative elapsed time (sec) to raw
  /// activity distance (m) along monotonically non-decreasing [records].
  static double interpolateDistanceAtElapsedSec(
    List<CleanedRecordData> records,
    double targetElapsedSec,
  ) {
    if (records.isEmpty) return 0.0;
    if (targetElapsedSec.isNaN) return records.first.distanceM;
    if (targetElapsedSec <= records.first.elapsedSec) {
      return records.first.distanceM;
    }
    if (targetElapsedSec >= records.last.elapsedSec) {
      return records.last.distanceM;
    }

    int lo = 0;
    int hi = records.length - 1;
    while (lo + 1 < hi) {
      final mid = (lo + hi) >> 1;
      if (records[mid].elapsedSec <= targetElapsedSec) {
        lo = mid;
      } else {
        hi = mid;
      }
    }

    final t0 = records[lo].elapsedSec;
    final t1 = records[hi].elapsedSec;
    final d0 = records[lo].distanceM;
    final d1 = records[hi].distanceM;
    final span = t1 - t0;
    if (span <= 1e-9) return d1;

    final frac = ((targetElapsedSec - t0) / span).clamp(0.0, 1.0);
    return d0 + frac * (d1 - d0);
  }

  /// Resolves a boundary distance from [targetRawElapsedSec] while deterministically
  /// escaping stopped/paused zero-distance plateaus when triggered by a stepper.
  static double resolveDurationStepBoundaryM({
    required List<CleanedRecordData> records,
    required double currentBoundaryM,
    required double targetRawElapsedSec,
    required int escapeDirection,
    required double minBoundaryM,
    required double maxBoundaryM,
  }) {
    final lo = math.min(minBoundaryM, maxBoundaryM);
    final hi = math.max(minBoundaryM, maxBoundaryM);
    if (records.isEmpty || !targetRawElapsedSec.isFinite) {
      return currentBoundaryM.clamp(lo, hi).toDouble();
    }

    final d = interpolateDistanceAtElapsedSec(records, targetRawElapsedSec);
    if (escapeDirection != 0 && (d - currentBoundaryM).abs() <= 1e-6) {
      if (escapeDirection > 0 && currentBoundaryM < hi - 1e-6) {
        for (final r in records) {
          if (r.distanceM > currentBoundaryM + 1e-6) {
            return r.distanceM.clamp(lo, hi).toDouble();
          }
        }
      } else if (escapeDirection < 0 && currentBoundaryM > lo + 1e-6) {
        for (int i = records.length - 1; i >= 0; i--) {
          final r = records[i];
          if (r.distanceM < currentBoundaryM - 1e-6) {
            return r.distanceM.clamp(lo, hi).toDouble();
          }
        }
      }
    }
    return d.clamp(lo, hi).toDouble();
  }

  /// Computes local boundary shift bounds for [lapIndex] under the 50 m guardrail.
  static LapLengthBounds computeLapLengthBounds({
    required List<EditableLap> laps,
    required List<CleanedRecordData> records,
    required int lapIndex,
  }) {
    final idx = laps.indexWhere((l) => l.lapIndex == lapIndex);
    if (idx == -1) {
      return const LapLengthBounds(
        canEditLength: false,
        isLastLap: false,
        markerIndex: -1,
        minBoundaryM: 0.0,
        maxBoundaryM: 0.0,
        minDistanceM: 0.0,
        maxDistanceM: 0.0,
        minDurationSec: 0.0,
        maxDurationSec: 0.0,
        currentDistanceM: 0.0,
        currentDurationSec: 0.0,
        startElapsedSec: 0.0,
        endElapsedSec: 0.0,
      );
    }

    final lap = laps[idx];
    final tauStart = interpolateElapsedSecAtDistance(records, lap.startDistanceM);
    final tauEnd = interpolateElapsedSecAtDistance(records, lap.endDistanceM);
    final currentDist = lap.distanceM;
    final currentDur = math.max(0.0, tauEnd - tauStart);
    final isLast = idx == laps.length - 1;

    if (laps.length < 2) {
      return LapLengthBounds(
        canEditLength: false,
        isLastLap: isLast,
        markerIndex: -1,
        minBoundaryM: lap.startDistanceM,
        maxBoundaryM: lap.endDistanceM,
        minDistanceM: currentDist,
        maxDistanceM: currentDist,
        minDurationSec: currentDur,
        maxDurationSec: currentDur,
        currentDistanceM: currentDist,
        currentDurationSec: currentDur,
        startElapsedSec: tauStart,
        endElapsedSec: tauEnd,
      );
    }

    final int markerIndex = isLast ? idx - 1 : idx;
    final left = laps[markerIndex];
    final right = laps[markerIndex + 1];
    final minB = left.startDistanceM + minLapDistanceM;
    final maxB = right.endDistanceM - minLapDistanceM;

    if (minB > maxB) {
      final currentB = isLast ? lap.startDistanceM : lap.endDistanceM;
      return LapLengthBounds(
        canEditLength: false,
        isLastLap: isLast,
        markerIndex: markerIndex,
        minBoundaryM: currentB,
        maxBoundaryM: currentB,
        minDistanceM: currentDist,
        maxDistanceM: currentDist,
        minDurationSec: currentDur,
        maxDurationSec: currentDur,
        currentDistanceM: currentDist,
        currentDurationSec: currentDur,
        startElapsedSec: tauStart,
        endElapsedSec: tauEnd,
      );
    }

    final double minD;
    final double maxD;
    final double minDur;
    final double maxDur;
    final tMinB = interpolateElapsedSecAtDistance(records, minB);
    final tMaxB = interpolateElapsedSecAtDistance(records, maxB);

    if (!isLast) {
      minD = minB - lap.startDistanceM;
      maxD = maxB - lap.startDistanceM;
      final rawMaxDur = math.max(1.0, tMaxB - tauStart);
      minDur = math.min(rawMaxDur, math.max(1.0, tMinB - tauStart));
      maxDur = math.max(minDur, rawMaxDur);
    } else {
      minD = lap.endDistanceM - maxB;
      maxD = lap.endDistanceM - minB;
      final rawMaxDur = math.max(1.0, tauEnd - tMinB);
      minDur = math.min(rawMaxDur, math.max(1.0, tauEnd - tMaxB));
      maxDur = math.max(minDur, rawMaxDur);
    }

    return LapLengthBounds(
      canEditLength: true,
      isLastLap: isLast,
      markerIndex: markerIndex,
      minBoundaryM: minB,
      maxBoundaryM: maxB,
      minDistanceM: minD,
      maxDistanceM: maxD,
      minDurationSec: minDur,
      maxDurationSec: maxDur,
      currentDistanceM: currentDist,
      currentDurationSec: currentDur,
      startElapsedSec: tauStart,
      endElapsedSec: tauEnd,
    );
  }

  /// Parses `MM:SS`, `H:MM:SS`, or non-negative integer seconds; returns `null` on invalid input.
  static double? parseDurationSec(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    if (!trimmed.contains(':')) {
      if (!RegExp(r'^\d+$').hasMatch(trimmed)) return null;
      final sec = int.tryParse(trimmed);
      return sec?.toDouble();
    }

    final parts = trimmed.split(':');
    if (parts.length == 2) {
      if (!RegExp(r'^\d+$').hasMatch(parts[0]) ||
          !RegExp(r'^\d{2}$').hasMatch(parts[1])) {
        return null;
      }
      final mins = int.tryParse(parts[0]);
      final secs = int.tryParse(parts[1]);
      if (mins == null || secs == null || secs >= 60) return null;
      return (mins * 60 + secs).toDouble();
    }

    if (parts.length == 3) {
      if (!RegExp(r'^\d+$').hasMatch(parts[0]) ||
          !RegExp(r'^\d{2}$').hasMatch(parts[1]) ||
          !RegExp(r'^\d{2}$').hasMatch(parts[2])) {
        return null;
      }
      final hours = int.tryParse(parts[0]);
      final mins = int.tryParse(parts[1]);
      final secs = int.tryParse(parts[2]);
      if (hours == null ||
          mins == null ||
          secs == null ||
          mins >= 60 ||
          secs >= 60) {
        return null;
      }
      return (hours * 3600 + mins * 60 + secs).toDouble();
    }

    return null;
  }

  /// Parses decimal kilometers (`.` or `,`) into positive finite meters; returns `null` if invalid.
  static double? parseDistanceKmToMeters(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    if (!RegExp(r'^\d+(?:\.\d*)?$|^\.\d+$').hasMatch(normalized)) return null;
    final km = double.tryParse(normalized);
    if (km == null || !km.isFinite || km <= 0.0) return null;
    return km * 1000.0;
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
      target.copyWith(endDistanceM: clampedDist, clearManualRunType: true),
      target.copyWith(startDistanceM: clampedDist, clearManualRunType: true),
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
    final mergedManualRunType =
        (left.manualRunType == right.manualRunType) ? left.manualRunType : null;
    final merged = EditableLap(
      lapIndex: left.lapIndex,
      startDistanceM: left.startDistanceM,
      endDistanceM: right.endDistanceM,
      phase: takeRight ? right.phase : left.phase,
      isPhaseManuallyEdited:
          takeRight ? right.isPhaseManuallyEdited : left.isPhaseManuallyEdited,
      manualRunType: mergedManualRunType,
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

  /// Adjusts only the local boundary of [lapIndex] to target [targetDistanceM]
  /// (Case A: end boundary for 1..N-1; Case B: start boundary for N).
  List<EditableLap> setLapDistanceM({
    required List<EditableLap> laps,
    required int lapIndex,
    required double targetDistanceM,
  }) {
    if (laps.length < 2 || !targetDistanceM.isFinite) return laps;
    final idx = laps.indexWhere((l) => l.lapIndex == lapIndex);
    if (idx == -1) return laps;

    final isLast = idx == laps.length - 1;
    final markerIndex = isLast ? idx - 1 : idx;
    final lap = laps[idx];
    final newBoundary = isLast
        ? lap.endDistanceM - targetDistanceM
        : lap.startDistanceM + targetDistanceM;
    return moveMarkerTo(laps, markerIndex, newBoundary);
  }

  /// Adjusts only the local boundary of [lapIndex] to match [targetDurationSec]
  /// using inverse lookup and deterministic stopped-plateau escape.
  List<EditableLap> setLapDurationSec({
    required List<EditableLap> laps,
    required List<CleanedRecordData> records,
    required int lapIndex,
    required double targetDurationSec,
    int stepperDeltaSign = 0,
  }) {
    if (laps.length < 2 || !targetDurationSec.isFinite) return laps;
    final bounds = computeLapLengthBounds(
      laps: laps,
      records: records,
      lapIndex: lapIndex,
    );
    if (!bounds.canEditLength) return laps;

    final idx = laps.indexWhere((l) => l.lapIndex == lapIndex);
    final lap = laps[idx];
    final double tauRaw;
    final int escapeDir;
    final double currentBoundaryM;
    if (!bounds.isLastLap) {
      tauRaw = bounds.startElapsedSec + targetDurationSec;
      escapeDir = stepperDeltaSign;
      currentBoundaryM = lap.endDistanceM;
    } else {
      tauRaw = bounds.endElapsedSec - targetDurationSec;
      escapeDir = -stepperDeltaSign;
      currentBoundaryM = lap.startDistanceM;
    }

    final newBoundary = resolveDurationStepBoundaryM(
      records: records,
      currentBoundaryM: currentBoundaryM,
      targetRawElapsedSec: tauRaw,
      escapeDirection: escapeDir,
      minBoundaryM: bounds.minBoundaryM,
      maxBoundaryM: bounds.maxBoundaryM,
    );
    return moveMarkerTo(laps, bounds.markerIndex, newBoundary);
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

  List<EditableLap> setLapRunType(
    List<EditableLap> laps,
    int lapIndex,
    SessionRunType? manualRunType,
  ) {
    return laps
        .map((lap) => lap.lapIndex == lapIndex
            ? lap.copyWith(
                manualRunType: manualRunType,
                clearManualRunType: manualRunType == null,
              )
            : lap)
        .toList();
  }

  List<EditableLap> clearAllManualRunTypes(List<EditableLap> laps) {
    return laps
        .map((lap) => lap.manualRunType != null
            ? lap.copyWith(clearManualRunType: true)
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
          manualRunType: lap.manualRunType,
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
