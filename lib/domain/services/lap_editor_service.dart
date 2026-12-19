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

/// Contextual granularity presets for the 5-Stage TP-PLA engine (§19.2).
enum GradeSplitGranularity {
  macro,
  balanced,
  detailed,
}

/// Immutable parameter bundle encapsulating all 9 §19.2 TP-PLA constants.
class GradeSplitConfig {
  final GradeSplitGranularity granularity;
  final double alpha; // Adaptive span ratio
  final double prominenceFloorM; // P_min (m)
  final double prominenceCapM; // P_max (m)
  final double kneeResidualFactor; // E_knee = kneeResidualFactor * eps_z
  final double minLegLengthM; // L_min (m)
  final double flatToSlopeGradeDeltaPct; // Delta g_flatToSlope (%)
  final double sameSignGradeDeltaPct; // Delta g_sameSign (%)
  final double sameSignMergeGradeDeltaPct; // Delta g_merge (%)
  final double tailSliverMaxDistanceM; // L_tail (m)

  const GradeSplitConfig({
    required this.granularity,
    required this.alpha,
    required this.prominenceFloorM,
    required this.prominenceCapM,
    required this.kneeResidualFactor,
    required this.minLegLengthM,
    required this.flatToSlopeGradeDeltaPct,
    required this.sameSignGradeDeltaPct,
    required this.sameSignMergeGradeDeltaPct,
    required this.tailSliverMaxDistanceM,
  });

  static const GradeSplitConfig macro = GradeSplitConfig(
    granularity: GradeSplitGranularity.macro,
    alpha: 0.18,
    prominenceFloorM: 15.0,
    prominenceCapM: 40.0,
    kneeResidualFactor: 1.25,
    minLegLengthM: 400.0,
    flatToSlopeGradeDeltaPct: 1.0,
    sameSignGradeDeltaPct: 2.0,
    sameSignMergeGradeDeltaPct: 1.5,
    tailSliverMaxDistanceM: 300.0,
  );

  static const GradeSplitConfig balanced = GradeSplitConfig(
    granularity: GradeSplitGranularity.balanced,
    alpha: 0.10,
    prominenceFloorM: 8.0,
    prominenceCapM: 25.0,
    kneeResidualFactor: 1.00,
    minLegLengthM: 250.0,
    flatToSlopeGradeDeltaPct: 0.8,
    sameSignGradeDeltaPct: 1.4,
    sameSignMergeGradeDeltaPct: 1.0,
    tailSliverMaxDistanceM: 200.0,
  );

  static const GradeSplitConfig detailed = GradeSplitConfig(
    granularity: GradeSplitGranularity.detailed,
    alpha: 0.06,
    prominenceFloorM: 5.0,
    prominenceCapM: 15.0,
    kneeResidualFactor: 0.85,
    minLegLengthM: 150.0,
    flatToSlopeGradeDeltaPct: 0.6,
    sameSignGradeDeltaPct: 1.0,
    sameSignMergeGradeDeltaPct: 0.7,
    tailSliverMaxDistanceM: 120.0,
  );

  static GradeSplitConfig forGranularity(GradeSplitGranularity g) {
    switch (g) {
      case GradeSplitGranularity.macro:
        return macro;
      case GradeSplitGranularity.balanced:
        return balanced;
      case GradeSplitGranularity.detailed:
        return detailed;
    }
  }
}

/// Outcome status of 5-stage TP-PLA topographic auto-lapping (§19.2).
enum GradeAutoSplitStatus {
  created,
  flatCourseNoTransitions,
  noElevationStream,
}

/// Typed result emitted by [LapEditorService.autoSplitByTerrainGrade].
class GradeAutoSplitResult {
  final GradeAutoSplitStatus status;
  final GradeSplitGranularity granularity;
  final List<EditableLap> laps;
  final int steepClimbCount;
  final int gentleClimbCount;
  final int flatCount;
  final int gentleDescentCount;
  final int steepDescentCount;
  final double rawElevationRangeM;
  final double smoothElevationRangeM;

  const GradeAutoSplitResult({
    required this.status,
    this.granularity = GradeSplitGranularity.balanced,
    required this.laps,
    this.steepClimbCount = 0,
    this.gentleClimbCount = 0,
    this.flatCount = 0,
    this.gentleDescentCount = 0,
    this.steepDescentCount = 0,
    this.rawElevationRangeM = 0.0,
    this.smoothElevationRangeM = 0.0,
  });

  bool get didCreateLaps => status == GradeAutoSplitStatus.created;
  int get climbCount => steepClimbCount + gentleClimbCount;
  int get descentCount => steepDescentCount + gentleDescentCount;
}

class _TpPlaBoundary {
  int gridIndex;
  final bool isPrimaryExtremum;
  final bool isCrest;

  _TpPlaBoundary({
    required this.gridIndex,
    this.isPrimaryExtremum = false,
    this.isCrest = false,
  });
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

  // Sprint 16: 5-Stage TP-PLA topographic auto-lapping constants (§19.2 & §20.3)
  static const double gradeGridStepM = 10.0;
  static const double gradeMacroGaussianSigmaM = 40.0;
  static const double gradeSnapGaussianSigmaM = 15.0;
  static const double flatCourseMinRawElevationRangeM = 10.0;
  static const double flatCourseMinSmoothElevationRangeM = 8.0;
  static const int visualPinSnapMaxOffsetNodes = 5;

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

  /// Segments [fullCleaned] strictly in the distance domain using the 5-stage
  /// zero-phase Topographic-Persistence & Piecewise-Linear Auto-Lapping
  /// (`TP-PLA`) engine (§19.2 & §20.3).
  GradeAutoSplitResult autoSplitByTerrainGrade({
    required List<CleanedRecordData> fullCleaned,
    required double rawTotalDistanceM,
    required bool hasValidElevationStream,
    GradeSplitGranularity granularity = GradeSplitGranularity.balanced,
  }) {
    if (!hasValidElevationStream ||
        fullCleaned.length < 2 ||
        !rawTotalDistanceM.isFinite ||
        rawTotalDistanceM < minLapDistanceM) {
      return GradeAutoSplitResult(
        status: GradeAutoSplitStatus.noElevationStream,
        granularity: granularity,
        laps: const [],
      );
    }

    // Stage 1: Clean elevation profile, 10 m uniform grid & zero-phase Gaussians
    final profileBundle = _buildElevationProfile(fullCleaned);
    final profile = profileBundle.nodes;
    final rawRangeM = profileBundle.rawRangeM;
    if (profile.length < 2 || rawRangeM < flatCourseMinRawElevationRangeM) {
      return GradeAutoSplitResult(
        status: GradeAutoSplitStatus.flatCourseNoTransitions,
        granularity: granularity,
        laps: const [],
        rawElevationRangeM: rawRangeM,
      );
    }

    final grid = _buildUniformDistanceGrid(rawTotalDistanceM);
    final zRaw = _resampleUniformProfile(profile, grid);
    final zMacro = _gaussianSmoothClamped(zRaw, gradeMacroGaussianSigmaM);
    final zSnap = _gaussianSmoothClamped(zRaw, gradeSnapGaussianSigmaM);
    final smoothRangeM = _elevationRange(zMacro);

    // Stage 2: Flat pre-guard & adaptive vertical prominence scale
    if (smoothRangeM < flatCourseMinSmoothElevationRangeM) {
      return GradeAutoSplitResult(
        status: GradeAutoSplitStatus.flatCourseNoTransitions,
        granularity: granularity,
        laps: const [],
        rawElevationRangeM: rawRangeM,
        smoothElevationRangeM: smoothRangeM,
      );
    }

    final config = GradeSplitConfig.forGranularity(granularity);
    final epsilonZ = (config.alpha * smoothRangeM)
        .clamp(config.prominenceFloorM, config.prominenceCapM)
        .toDouble();
    final eKnee = config.kneeResidualFactor * epsilonZ;

    // Stage 3: Primary structural crests & valleys via 1D persistence
    final anchors = _extractPrimaryPersistenceAnchors(zMacro, epsilonZ);

    // Stage 4: Secondary slope-knee breakpoints within monotonic spans
    final boundaries = <_TpPlaBoundary>[anchors.first];
    for (int r = 0; r < anchors.length - 1; r++) {
      final spanKnees = _findSlopeKneesRecursive(
        u: anchors[r].gridIndex,
        v: anchors[r + 1].gridIndex,
        grid: grid,
        zMacro: zMacro,
        eKnee: eKnee,
        config: config,
      );
      for (final kneeIdx in spanKnees) {
        boundaries.add(_TpPlaBoundary(gridIndex: kneeIdx));
      }
      boundaries.add(anchors[r + 1]);
    }

    // Stage 5: Visual pin snap, sliver protection, redundancy merge & final guard
    _snapPrimaryExtremaToVisual(boundaries, zSnap);
    _absorbBoundaryTailSlivers(boundaries, grid, zMacro, epsilonZ, config);
    _enforceHardMinLapFloor(boundaries, grid);
    _cleanupSameSignRedundancy(boundaries, grid, profile, config);

    return _emitTpPlaResult(
      boundaries: boundaries,
      grid: grid,
      profile: profile,
      rawTotalDistanceM: rawTotalDistanceM,
      granularity: granularity,
      rawRangeM: rawRangeM,
      smoothRangeM: smoothRangeM,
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

  List<double> _resampleUniformProfile(
    List<_ElevationNode> profile,
    List<double> grid,
  ) {
    return [
      for (final d in grid) _interpolateAltitude(profile, d),
    ];
  }

  List<double> _gaussianSmoothClamped(List<double> values, double sigmaM) {
    final n = values.length;
    if (n <= 1 || sigmaM <= 0.0) return List<double>.from(values);

    final radius = (3.0 * sigmaM / gradeGridStepM).ceil();
    final denom = 2.0 * sigmaM * sigmaM;
    final kernel = List<double>.filled(2 * radius + 1, 0.0);
    double weightSum = 0.0;
    for (int k = -radius; k <= radius; k++) {
      final dist = gradeGridStepM * k;
      final w = math.exp(-(dist * dist) / denom);
      kernel[k + radius] = w;
      weightSum += w;
    }
    for (int i = 0; i < kernel.length; i++) {
      kernel[i] /= weightSum;
    }

    final smoothed = List<double>.filled(n, 0.0);
    for (int j = 0; j < n; j++) {
      double acc = 0.0;
      for (int k = -radius; k <= radius; k++) {
        final idx = (j + k).clamp(0, n - 1);
        acc += kernel[k + radius] * values[idx];
      }
      smoothed[j] = acc;
    }
    return smoothed;
  }

  double _elevationRange(List<double> values) {
    if (values.isEmpty) return 0.0;
    double minZ = double.infinity;
    double maxZ = double.negativeInfinity;
    for (final z in values) {
      if (z < minZ) minZ = z;
      if (z > maxZ) maxZ = z;
    }
    return (minZ.isFinite && maxZ.isFinite) ? math.max(0.0, maxZ - minZ) : 0.0;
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

  List<_TpPlaBoundary> _extractPrimaryPersistenceAnchors(
    List<double> zMacro,
    double epsilonZ,
  ) {
    final lastIdx = zMacro.length - 1;
    final extrema = _collectAlternatingExtrema(zMacro);

    while (extrema.length >= 4) {
      int minPairStart = 1;
      double minExcursion = double.infinity;
      for (int p = 1; p <= extrema.length - 3; p++) {
        final excursion =
            (zMacro[extrema[p + 1]] - zMacro[extrema[p]]).abs();
        if (excursion < minExcursion) {
          minExcursion = excursion;
          minPairStart = p;
        }
      }
      if (minExcursion >= epsilonZ) break;
      extrema.removeRange(minPairStart, minPairStart + 2);
    }

    while (extrema.length >= 3) {
      final lead = (zMacro[extrema[1]] - zMacro[extrema[0]]).abs();
      final next = (zMacro[extrema[2]] - zMacro[extrema[1]]).abs();
      if (lead < epsilonZ && lead < next) {
        extrema.removeAt(1);
      } else {
        break;
      }
    }

    while (extrema.length >= 3) {
      final k = extrema.length;
      final trail = (zMacro[extrema[k - 1]] - zMacro[extrema[k - 2]]).abs();
      final prev = (zMacro[extrema[k - 2]] - zMacro[extrema[k - 3]]).abs();
      if (trail < epsilonZ && trail < prev) {
        extrema.removeAt(k - 2);
      } else {
        break;
      }
    }

    return [
      _TpPlaBoundary(gridIndex: 0),
      for (int r = 1; r < extrema.length - 1; r++)
        _TpPlaBoundary(
          gridIndex: extrema[r],
          isPrimaryExtremum: true,
          isCrest: zMacro[extrema[r]] > zMacro[extrema[r - 1]],
        ),
      _TpPlaBoundary(gridIndex: lastIdx),
    ];
  }

  List<int> _collectAlternatingExtrema(List<double> z) {
    final n = z.length;
    if (n <= 2) return [0, math.max(0, n - 1)];

    final extrema = <int>[0];
    bool? lastIsMax;
    int i = 1;
    while (i < n - 1) {
      int end = i;
      while (end + 1 < n - 1 && (z[end + 1] - z[i]).abs() <= 1e-12) {
        end++;
      }
      final val = z[i];
      final isMax = val > z[i - 1] && val > z[end + 1];
      final isMin = val < z[i - 1] && val < z[end + 1];
      if (isMax || isMin) {
        final mid = (i + end) ~/ 2;
        if (lastIsMax != null && lastIsMax == isMax) {
          final prevIdx = extrema.last;
          if (isMax ? val > z[prevIdx] : val < z[prevIdx]) {
            extrema[extrema.length - 1] = mid;
          }
        } else {
          extrema.add(mid);
          lastIsMax = isMax;
        }
      }
      i = end + 1;
    }
    extrema.add(n - 1);
    return extrema;
  }

  List<int> _findSlopeKneesRecursive({
    required int u,
    required int v,
    required List<double> grid,
    required List<double> zMacro,
    required double eKnee,
    required GradeSplitConfig config,
  }) {
    final spanM = grid[v] - grid[u];
    if (spanM < 2.0 * config.minLegLengthM) return const [];

    int wStar = -1;
    double maxDelta = -1.0;
    final zU = zMacro[u];
    final dzTotal = zMacro[v] - zU;
    for (int w = u + 1; w < v; w++) {
      final leftM = grid[w] - grid[u];
      final rightM = grid[v] - grid[w];
      if (leftM < config.minLegLengthM || rightM < config.minLegLengthM) {
        continue;
      }
      final chordZ = zU + (leftM / spanM) * dzTotal;
      final residual = (zMacro[w] - chordZ).abs();
      if (residual > maxDelta) {
        maxDelta = residual;
        wStar = w;
      }
    }
    if (wStar == -1 || maxDelta < eKnee) return const [];

    final leftM = grid[wStar] - grid[u];
    final rightM = grid[v] - grid[wStar];
    final gL = ((zMacro[wStar] - zU) / leftM) * 100.0;
    final gR = ((zMacro[v] - zMacro[wStar]) / rightM) * 100.0;
    final catL = classifyLapTerrainCategory(
      avgGradePercent: gL,
      distanceM: leftM,
      hasValidElevationStream: true,
    );
    final catR = classifyLapTerrainCategory(
      avgGradePercent: gR,
      distanceM: rightM,
      hasValidElevationStream: true,
    );
    final gradeDelta = (gL - gR).abs();
    final isFlatSlopeKnee = (catL == LapTerrainCategory.flat) !=
            (catR == LapTerrainCategory.flat) &&
        gradeDelta >= config.flatToSlopeGradeDeltaPct;
    final isSameSignKnee = gradeDelta >= config.sameSignGradeDeltaPct;
    if (!isFlatSlopeKnee && !isSameSignKnee) return const [];

    return [
      ..._findSlopeKneesRecursive(
        u: u,
        v: wStar,
        grid: grid,
        zMacro: zMacro,
        eKnee: eKnee,
        config: config,
      ),
      wStar,
      ..._findSlopeKneesRecursive(
        u: wStar,
        v: v,
        grid: grid,
        zMacro: zMacro,
        eKnee: eKnee,
        config: config,
      ),
    ];
  }

  void _snapPrimaryExtremaToVisual(
    List<_TpPlaBoundary> boundaries,
    List<double> zSnap,
  ) {
    for (int q = 1; q < boundaries.length - 1; q++) {
      final cur = boundaries[q];
      if (!cur.isPrimaryExtremum) continue;
      final minAllowed = math.max(
        cur.gridIndex - visualPinSnapMaxOffsetNodes,
        boundaries[q - 1].gridIndex + visualPinSnapMaxOffsetNodes,
      );
      final maxAllowed = math.min(
        cur.gridIndex + visualPinSnapMaxOffsetNodes,
        boundaries[q + 1].gridIndex - visualPinSnapMaxOffsetNodes,
      );
      if (minAllowed > maxAllowed) continue;

      int bestIdx = minAllowed;
      double bestZ = zSnap[minAllowed];
      for (int j = minAllowed + 1; j <= maxAllowed; j++) {
        final isBetter = cur.isCrest ? zSnap[j] > bestZ : zSnap[j] < bestZ;
        if (isBetter) {
          bestZ = zSnap[j];
          bestIdx = j;
        }
      }
      cur.gridIndex = bestIdx;
    }
  }

  void _absorbBoundaryTailSlivers(
    List<_TpPlaBoundary> boundaries,
    List<double> grid,
    List<double> zMacro,
    double epsilonZ,
    GradeSplitConfig config,
  ) {
    while (boundaries.length >= 3) {
      final d = grid[boundaries[1].gridIndex] - grid[boundaries[0].gridIndex];
      final dz =
          (zMacro[boundaries[1].gridIndex] - zMacro[boundaries[0].gridIndex])
              .abs();
      if (d < config.tailSliverMaxDistanceM && dz < epsilonZ) {
        boundaries.removeAt(1);
      } else {
        break;
      }
    }
    while (boundaries.length >= 3) {
      final n = boundaries.length;
      final d = grid[boundaries[n - 1].gridIndex] -
          grid[boundaries[n - 2].gridIndex];
      final dz = (zMacro[boundaries[n - 1].gridIndex] -
              zMacro[boundaries[n - 2].gridIndex])
          .abs();
      if (d < config.tailSliverMaxDistanceM && dz < epsilonZ) {
        boundaries.removeAt(n - 2);
      } else {
        break;
      }
    }
  }

  void _enforceHardMinLapFloor(
    List<_TpPlaBoundary> boundaries,
    List<double> grid,
  ) {
    while (boundaries.length >= 3) {
      int shortSeg = -1;
      for (int i = 0; i < boundaries.length - 1; i++) {
        final dist =
            grid[boundaries[i + 1].gridIndex] - grid[boundaries[i].gridIndex];
        if (dist < minLapDistanceM) {
          shortSeg = i;
          break;
        }
      }
      if (shortSeg == -1) break;

      if (shortSeg == 0) {
        boundaries.removeAt(1);
      } else if (shortSeg == boundaries.length - 2) {
        boundaries.removeAt(boundaries.length - 2);
      } else {
        final leftB = boundaries[shortSeg];
        final rightB = boundaries[shortSeg + 1];
        if (leftB.isPrimaryExtremum != rightB.isPrimaryExtremum) {
          boundaries.removeAt(leftB.isPrimaryExtremum ? shortSeg + 1 : shortSeg);
        } else {
          final leftLen =
              grid[leftB.gridIndex] - grid[boundaries[shortSeg - 1].gridIndex];
          final rightLen =
              grid[boundaries[shortSeg + 2].gridIndex] - grid[rightB.gridIndex];
          boundaries.removeAt(leftLen >= rightLen ? shortSeg : shortSeg + 1);
        }
      }
    }
  }

  void _cleanupSameSignRedundancy(
    List<_TpPlaBoundary> boundaries,
    List<double> grid,
    List<_ElevationNode> profile,
    GradeSplitConfig config,
  ) {
    bool changed = true;
    while (changed && boundaries.length >= 3) {
      changed = false;
      for (int q = 1; q < boundaries.length - 1; q++) {
        if (boundaries[q].isPrimaryExtremum) continue;
        final prevM = grid[boundaries[q - 1].gridIndex];
        final midM = grid[boundaries[q].gridIndex];
        final nextM = grid[boundaries[q + 1].gridIndex];
        final dPrev = midM - prevM;
        final dNext = nextM - midM;
        final gPrev = dPrev > 0.0
            ? ((_interpolateAltitude(profile, midM) -
                        _interpolateAltitude(profile, prevM)) /
                    dPrev) *
                100.0
            : 0.0;
        final gNext = dNext > 0.0
            ? ((_interpolateAltitude(profile, nextM) -
                        _interpolateAltitude(profile, midM)) /
                    dNext) *
                100.0
            : 0.0;
        final catPrev = classifyLapTerrainCategory(
          avgGradePercent: gPrev,
          distanceM: dPrev,
          hasValidElevationStream: true,
        );
        final catNext = classifyLapTerrainCategory(
          avgGradePercent: gNext,
          distanceM: dNext,
          hasValidElevationStream: true,
        );
        if (catPrev == catNext &&
            (gPrev - gNext).abs() < config.sameSignMergeGradeDeltaPct) {
          boundaries.removeAt(q);
          changed = true;
          break;
        }
      }
    }
  }

  GradeAutoSplitResult _emitTpPlaResult({
    required List<_TpPlaBoundary> boundaries,
    required List<double> grid,
    required List<_ElevationNode> profile,
    required double rawTotalDistanceM,
    required GradeSplitGranularity granularity,
    required double rawRangeM,
    required double smoothRangeM,
  }) {
    final segCount = boundaries.length - 1;
    final laps = <EditableLap>[];
    int steepClimbCount = 0;
    int gentleClimbCount = 0;
    int flatCount = 0;
    int gentleDescentCount = 0;
    int steepDescentCount = 0;

    for (int i = 0; i < segCount; i++) {
      final startM = i == 0 ? 0.0 : laps.last.endDistanceM;
      final endM =
          i == segCount - 1 ? rawTotalDistanceM : grid[boundaries[i + 1].gridIndex];
      final distM = endM - startM;
      final avgGrade = distM > 0.0
          ? ((_interpolateAltitude(profile, endM) -
                      _interpolateAltitude(profile, startM)) /
                  distM) *
              100.0
          : 0.0;
      final cat = classifyLapTerrainCategory(
            avgGradePercent: avgGrade,
            distanceM: distM,
            hasValidElevationStream: true,
          ) ??
          LapTerrainCategory.flat;
      switch (cat) {
        case LapTerrainCategory.steepClimb:
          steepClimbCount++;
        case LapTerrainCategory.gentleClimb:
          gentleClimbCount++;
        case LapTerrainCategory.flat:
          flatCount++;
        case LapTerrainCategory.gentleDescent:
          gentleDescentCount++;
        case LapTerrainCategory.steepDescent:
          steepDescentCount++;
      }
      laps.add(EditableLap(
        lapIndex: i + 1,
        startDistanceM: startM,
        endDistanceM: endM,
        phase: LapPhase.unknown,
        isPhaseManuallyEdited: false,
        manualRunType: null,
      ));
    }

    if (laps.length <= 1 || flatCount == laps.length) {
      return GradeAutoSplitResult(
        status: GradeAutoSplitStatus.flatCourseNoTransitions,
        granularity: granularity,
        laps: const [],
        rawElevationRangeM: rawRangeM,
        smoothElevationRangeM: smoothRangeM,
      );
    }

    return GradeAutoSplitResult(
      status: GradeAutoSplitStatus.created,
      granularity: granularity,
      laps: List.unmodifiable(laps),
      steepClimbCount: steepClimbCount,
      gentleClimbCount: gentleClimbCount,
      flatCount: flatCount,
      gentleDescentCount: gentleDescentCount,
      steepDescentCount: steepDescentCount,
      rawElevationRangeM: rawRangeM,
      smoothElevationRangeM: smoothRangeM,
    );
  }
}
