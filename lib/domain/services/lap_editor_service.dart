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

/// Outcome status of distance-domain macro-slope auto-lapping (§18.2).
enum GradeAutoSplitStatus {
  created,
  flatCourseNoTransitions,
  noElevationStream,
}

/// Typed result emitted by [LapEditorService.autoSplitByTerrainGrade].
class GradeAutoSplitResult {
  final GradeAutoSplitStatus status;
  final List<EditableLap> laps;
  final int climbCount;
  final int flatCount;
  final int descentCount;
  final double rawElevationRangeM;

  const GradeAutoSplitResult({
    required this.status,
    required this.laps,
    this.climbCount = 0,
    this.flatCount = 0,
    this.descentCount = 0,
    this.rawElevationRangeM = 0.0,
  });

  bool get didCreateLaps => status == GradeAutoSplitStatus.created;
}

enum _SlopeState {
  climb,
  flat,
  descent,
}

class _SlopeSegment {
  final _SlopeState state;
  final double startM;
  final double endM;

  const _SlopeSegment({
    required this.state,
    required this.startM,
    required this.endM,
  });

  double get distanceM => endM - startM;
}

class _ElevationNode {
  final double distanceM;
  final double altitudeM;

  const _ElevationNode(this.distanceM, this.altitudeM);
}

class LapEditorService {
  static const double minLapDistanceM = 50.0;
  static const double heuristicSnapToleranceM = 120.0;
  static const double minHeuristicPhaseDistanceM = 500.0;

  // Sprint 15: Distance-domain macro-slope auto-lapping defaults (§18.2)
  static const double gradeGridStepM = 10.0;
  static const double gradeWindowHalfM = 50.0;
  static const double gradeMinWindowSpanM = 20.0;
  static const double gradeClampPercent = 30.0;
  static const double gradeEnterThresholdPercent = 2.0;
  static const double gradeExitThresholdPercent = 1.0;
  static const double benchBridgeMaxDistanceM = 150.0;
  static const double minHillDistanceM = 250.0;
  static const double minHillNetElevationM = 6.0;
  static const double boundarySliverMaxDistanceM = 150.0;
  static const double flatCourseMinElevationRangeM = 8.0;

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

  /// Collapses any partition into 1 full-run unstructured blank-canvas lap (§18.1).
  List<EditableLap> collapseToSingleLap({required double rawTotalDistanceM}) {
    if (!rawTotalDistanceM.isFinite || rawTotalDistanceM <= 0.0) {
      return const [];
    }
    return [
      EditableLap(
        lapIndex: 1,
        startDistanceM: 0.0,
        endDistanceM: rawTotalDistanceM,
        phase: LapPhase.unknown,
        isPhaseManuallyEdited: false,
        manualRunType: null,
      ),
    ];
  }

  /// Segments [fullCleaned] strictly in the distance domain using a 100 m
  /// centered macro-slope, 3-state Schmitt-trigger hysteresis FSM, and the
  /// exact 4-pass post-processing pipeline (§18.2.1–§18.2.4).
  GradeAutoSplitResult autoSplitByTerrainGrade({
    required List<CleanedRecordData> fullCleaned,
    required double rawTotalDistanceM,
    required bool hasValidElevationStream,
  }) {
    if (!hasValidElevationStream ||
        fullCleaned.length < 2 ||
        !rawTotalDistanceM.isFinite ||
        rawTotalDistanceM < minLapDistanceM) {
      return const GradeAutoSplitResult(
        status: GradeAutoSplitStatus.noElevationStream,
        laps: [],
      );
    }

    final profileBundle = _buildElevationProfile(fullCleaned);
    final profile = profileBundle.nodes;
    final rawRangeM = profileBundle.rawRangeM;
    if (profile.length < 2 || rawRangeM < flatCourseMinElevationRangeM) {
      return GradeAutoSplitResult(
        status: GradeAutoSplitStatus.flatCourseNoTransitions,
        laps: const [],
        rawElevationRangeM: rawRangeM,
      );
    }

    final grid = _buildUniformDistanceGrid(rawTotalDistanceM);
    final macroGrades = _computeMacroGrades(
      profile: profile,
      grid: grid,
      totalDistanceM: rawTotalDistanceM,
    );
    var segments = _classifySlopeHysteresis(
      grid: grid,
      macroGrades: macroGrades,
      totalDistanceM: rawTotalDistanceM,
    );

    // Exact 4-pass post-processing pipeline (§18.2.3)
    segments = _bridgeBriefBenches(segments); // Pass 1
    segments = _absorbSubThresholdBumps(segments, profile); // Pass 2
    segments = _bridgeBriefBenches(segments); // Pass 3
    segments = _mergeBoundarySliversAndFloor(segments, rawTotalDistanceM); // Pass 4

    if (segments.length <= 1) {
      return GradeAutoSplitResult(
        status: GradeAutoSplitStatus.flatCourseNoTransitions,
        laps: const [],
        rawElevationRangeM: rawRangeM,
      );
    }

    int climbCount = 0;
    int flatCount = 0;
    int descentCount = 0;
    final laps = <EditableLap>[];
    for (int i = 0; i < segments.length; i++) {
      final seg = segments[i];
      switch (seg.state) {
        case _SlopeState.climb:
          climbCount++;
        case _SlopeState.flat:
          flatCount++;
        case _SlopeState.descent:
          descentCount++;
      }
      final startM = i == 0 ? 0.0 : laps.last.endDistanceM;
      final endM = i == segments.length - 1 ? rawTotalDistanceM : seg.endM;
      laps.add(EditableLap(
        lapIndex: i + 1,
        startDistanceM: startM,
        endDistanceM: endM,
        phase: LapPhase.unknown,
        isPhaseManuallyEdited: false,
        manualRunType: null,
      ));
    }

    return GradeAutoSplitResult(
      status: GradeAutoSplitStatus.created,
      laps: List.unmodifiable(laps),
      climbCount: climbCount,
      flatCount: flatCount,
      descentCount: descentCount,
      rawElevationRangeM: rawRangeM,
    );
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

  ({List<_ElevationNode> nodes, double rawRangeM}) _buildElevationProfile(
    List<CleanedRecordData> fullCleaned,
  ) {
    final nodes = <_ElevationNode>[];
    double minZ = double.infinity;
    double maxZ = double.negativeInfinity;
    double? groupDist;
    double groupAltSum = 0.0;
    int groupCount = 0;

    void flushGroup() {
      if (groupDist != null && groupCount > 0) {
        final meanAlt = groupAltSum / groupCount;
        nodes.add(_ElevationNode(groupDist, meanAlt));
        if (meanAlt < minZ) minZ = meanAlt;
        if (meanAlt > maxZ) maxZ = meanAlt;
      }
    }

    for (final r in fullCleaned) {
      if (!r.altitudeM.isFinite || !r.distanceM.isFinite) continue;
      if (groupDist == null) {
        groupDist = r.distanceM;
        groupAltSum = r.altitudeM;
        groupCount = 1;
      } else if ((r.distanceM - groupDist).abs() < 1e-6) {
        groupAltSum += r.altitudeM;
        groupCount++;
      } else if (r.distanceM > groupDist) {
        flushGroup();
        groupDist = r.distanceM;
        groupAltSum = r.altitudeM;
        groupCount = 1;
      }
    }
    flushGroup();

    final rawRangeM =
        (minZ.isFinite && maxZ.isFinite) ? math.max(0.0, maxZ - minZ) : 0.0;
    return (nodes: nodes, rawRangeM: rawRangeM);
  }

  List<double> _buildUniformDistanceGrid(double totalDistanceM) {
    final jMax = (totalDistanceM / gradeGridStepM).ceil();
    final grid = <double>[];
    for (int j = 0; j <= jMax; j++) {
      final d = math.min(j * gradeGridStepM, totalDistanceM);
      if (grid.isEmpty || (d - grid.last) > 1e-9) {
        grid.add(d);
      }
    }
    if (grid.isEmpty) {
      grid.add(0.0);
    }
    if (grid.last < totalDistanceM) {
      grid[grid.length - 1] = totalDistanceM;
    }
    return grid;
  }

  List<double> _computeMacroGrades({
    required List<_ElevationNode> profile,
    required List<double> grid,
    required double totalDistanceM,
  }) {
    final grades = List<double>.filled(grid.length, 0.0);
    for (int j = 0; j < grid.length; j++) {
      final d = grid[j];
      final dL = math.max(0.0, d - gradeWindowHalfM);
      final dR = math.min(totalDistanceM, d + gradeWindowHalfM);
      final span = dR - dL;
      if (span >= gradeMinWindowSpanM) {
        final zL = _interpolateAltitude(profile, dL);
        final zR = _interpolateAltitude(profile, dR);
        grades[j] = (((zR - zL) / span) * 100.0)
            .clamp(-gradeClampPercent, gradeClampPercent)
            .toDouble();
      }
    }
    return grades;
  }

  double _interpolateAltitude(List<_ElevationNode> profile, double distanceM) {
    if (distanceM <= profile.first.distanceM) return profile.first.altitudeM;
    if (distanceM >= profile.last.distanceM) return profile.last.altitudeM;

    int lo = 0;
    int hi = profile.length - 1;
    while (lo + 1 < hi) {
      final mid = (lo + hi) >> 1;
      if (profile[mid].distanceM <= distanceM) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final a = profile[lo];
    final b = profile[hi];
    final span = b.distanceM - a.distanceM;
    if (span <= 1e-9) return a.altitudeM;
    final frac = ((distanceM - a.distanceM) / span).clamp(0.0, 1.0);
    return a.altitudeM + frac * (b.altitudeM - a.altitudeM);
  }

  List<_SlopeSegment> _classifySlopeHysteresis({
    required List<double> grid,
    required List<double> macroGrades,
    required double totalDistanceM,
  }) {
    _SlopeState current = _initialSlopeState(macroGrades.first);
    double runStart = 0.0;
    final segments = <_SlopeSegment>[];

    for (int j = 1; j < grid.length; j++) {
      final next = _nextSlopeState(current, macroGrades[j]);
      if (next != current) {
        final boundary = grid[j];
        if (boundary > runStart) {
          segments.add(_SlopeSegment(
            state: current,
            startM: runStart,
            endM: boundary,
          ));
          runStart = boundary;
        }
        current = next;
      }
    }

    if (totalDistanceM > runStart) {
      segments.add(_SlopeSegment(
        state: current,
        startM: runStart,
        endM: totalDistanceM,
      ));
    }
    return _mergeAdjacentStates(segments);
  }

  _SlopeState _initialSlopeState(double gradePct) {
    if (gradePct >= gradeEnterThresholdPercent) return _SlopeState.climb;
    if (gradePct <= -gradeEnterThresholdPercent) return _SlopeState.descent;
    return _SlopeState.flat;
  }

  _SlopeState _nextSlopeState(_SlopeState state, double gradePct) {
    switch (state) {
      case _SlopeState.flat:
        if (gradePct >= gradeEnterThresholdPercent) return _SlopeState.climb;
        if (gradePct <= -gradeEnterThresholdPercent) return _SlopeState.descent;
        return _SlopeState.flat;
      case _SlopeState.climb:
        if (gradePct <= -gradeEnterThresholdPercent) return _SlopeState.descent;
        if (gradePct <= gradeExitThresholdPercent) return _SlopeState.flat;
        return _SlopeState.climb;
      case _SlopeState.descent:
        if (gradePct >= gradeEnterThresholdPercent) return _SlopeState.climb;
        if (gradePct >= -gradeExitThresholdPercent) return _SlopeState.flat;
        return _SlopeState.descent;
    }
  }

  List<_SlopeSegment> _bridgeBriefBenches(List<_SlopeSegment> input) {
    var segs = _mergeAdjacentStates(input);
    bool changed = true;
    while (changed) {
      changed = false;
      for (int i = 1; i < segs.length - 1; i++) {
        final cur = segs[i];
        final prev = segs[i - 1];
        final next = segs[i + 1];
        if (cur.state == _SlopeState.flat &&
            cur.distanceM < benchBridgeMaxDistanceM &&
            prev.state == next.state) {
          final updated = <_SlopeSegment>[
            ...segs.sublist(0, i - 1),
            _SlopeSegment(
              state: prev.state,
              startM: prev.startM,
              endM: next.endM,
            ),
            ...segs.sublist(i + 2),
          ];
          segs = _mergeAdjacentStates(updated);
          changed = true;
          break;
        }
      }
    }
    return segs;
  }

  List<_SlopeSegment> _absorbSubThresholdBumps(
    List<_SlopeSegment> input,
    List<_ElevationNode> profile,
  ) {
    final relabeled = <_SlopeSegment>[];
    for (final seg in input) {
      if (seg.state == _SlopeState.flat) {
        relabeled.add(seg);
        continue;
      }
      final netElev = (_interpolateAltitude(profile, seg.endM) -
              _interpolateAltitude(profile, seg.startM))
          .abs();
      if (seg.distanceM < minHillDistanceM || netElev < minHillNetElevationM) {
        relabeled.add(_SlopeSegment(
          state: _SlopeState.flat,
          startM: seg.startM,
          endM: seg.endM,
        ));
      } else {
        relabeled.add(seg);
      }
    }
    return _mergeAdjacentStates(relabeled);
  }

  List<_SlopeSegment> _mergeBoundarySliversAndFloor(
    List<_SlopeSegment> input,
    double totalDistanceM,
  ) {
    var segs = _mergeAdjacentStates(input);

    while (segs.length >= 2 && segs.first.distanceM < boundarySliverMaxDistanceM) {
      final second = segs[1];
      segs = _mergeAdjacentStates([
        _SlopeSegment(state: second.state, startM: 0.0, endM: second.endM),
        ...segs.sublist(2),
      ]);
    }

    while (segs.length >= 2 && segs.last.distanceM < boundarySliverMaxDistanceM) {
      final prev = segs[segs.length - 2];
      segs = _mergeAdjacentStates([
        ...segs.sublist(0, segs.length - 2),
        _SlopeSegment(
          state: prev.state,
          startM: prev.startM,
          endM: totalDistanceM,
        ),
      ]);
    }

    while (segs.length >= 2) {
      int shortIdx = -1;
      for (int i = 1; i < segs.length - 1; i++) {
        if (segs[i].distanceM < minLapDistanceM) {
          shortIdx = i;
          break;
        }
      }
      if (shortIdx == -1) break;

      final left = segs[shortIdx - 1];
      final cur = segs[shortIdx];
      final right = segs[shortIdx + 1];
      if (left.distanceM >= right.distanceM) {
        segs = _mergeAdjacentStates([
          ...segs.sublist(0, shortIdx - 1),
          _SlopeSegment(state: left.state, startM: left.startM, endM: cur.endM),
          ...segs.sublist(shortIdx + 1),
        ]);
      } else {
        segs = _mergeAdjacentStates([
          ...segs.sublist(0, shortIdx),
          _SlopeSegment(
            state: right.state,
            startM: cur.startM,
            endM: right.endM,
          ),
          ...segs.sublist(shortIdx + 2),
        ]);
      }
    }

    return segs;
  }

  List<_SlopeSegment> _mergeAdjacentStates(List<_SlopeSegment> input) {
    if (input.isEmpty) return const [];
    final out = <_SlopeSegment>[input.first];
    for (int i = 1; i < input.length; i++) {
      final prev = out.last;
      final cur = input[i];
      if (cur.state == prev.state) {
        out[out.length - 1] = _SlopeSegment(
          state: prev.state,
          startM: prev.startM,
          endM: cur.endM,
        );
      } else {
        out.add(cur);
      }
    }
    return out;
  }
}
