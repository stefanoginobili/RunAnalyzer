import 'dart:math' as math;

import '../models/analyzed_activity.dart';
import '../models/explorer_metric.dart';
import '../models/sample_point.dart';

/// Stateless pure-Dart service powering Tier 2 Chart 1's 15 free individual
/// telemetry tracks, sensor-availability guards, Max-2 FIFO queue,
/// block-clamped rolling smoother, smart dual/unified Y-axis framing, and formatters.
class ExplorerTrackService {
  static const int maxActiveTracks = 2;
  static const double minActiveSpeedMs = 1.80;
  static const double minPaceSecPerKm = 150.0;
  static const double maxPaceSecPerKm = 600.0;
  static const double minGradePercent = -25.0;
  static const double maxGradePercent = 25.0;
  static const double halfWindowSec15s = 7.5;
  static const double minElevationSpanM = 12.0;

  const ExplorerTrackService();

  /// Returns `true` iff [activity] contains genuine non-zero/non-null elevation
  /// telemetry rather than indoor/treadmill null or zero-filled altitude.
  bool hasValidElevationStream(AnalyzedActivity activity) {
    final rawRecords = activity.rawActivity.records;
    if (rawRecords.isNotEmpty) {
      int finiteRawAltCount = 0;
      double minAlt = double.infinity;
      double maxAlt = double.negativeInfinity;
      bool hasNonZero = false;
      for (final r in rawRecords) {
        final alt = r.altitudeM;
        if (alt != null && alt.isFinite) {
          finiteRawAltCount++;
          if (alt < minAlt) minAlt = alt;
          if (alt > maxAlt) maxAlt = alt;
          if (alt.abs() > 1e-6) hasNonZero = true;
        }
      }
      return finiteRawAltCount >= 2 && ((maxAlt - minAlt) > 1e-6 || hasNonZero);
    }

    final active = activity.activeSamples;
    if (active.length < 2) return false;
    int finiteAltCount = 0;
    double minAlt = double.infinity;
    double maxAlt = double.negativeInfinity;
    bool hasNonZero = false;
    for (final s in active) {
      if (s.altitudeM.isFinite) {
        finiteAltCount++;
        if (s.altitudeM < minAlt) minAlt = s.altitudeM;
        if (s.altitudeM > maxAlt) maxAlt = s.altitudeM;
        if (s.altitudeM.abs() > 1e-6) hasNonZero = true;
      }
    }
    if (finiteAltCount < 2) return false;
    if ((maxAlt - minAlt) > 1e-6 || hasNonZero) return true;
    return activity.detectedHardware.streams.hasAltitude;
  }

  /// Resolves availability across all 15 [ExplorerMetric] tracks for [activity].
  Map<ExplorerMetric, ExplorerTrackAvailability> resolveAvailability(
    AnalyzedActivity activity,
  ) {
    final active = activity.activeSamples;
    final hasElev = hasValidElevationStream(activity);
    final result = <ExplorerMetric, ExplorerTrackAvailability>{};

    for (final metric in ExplorerMetric.values) {
      if (metric.requiresElevation && !hasElev) {
        result[metric] = ExplorerTrackAvailability(
          metric: metric,
          isAvailable: false,
          missingElevation: true,
          validSampleCount: 0,
        );
        continue;
      }

      if (metric == ExplorerMetric.hipDrivePercent) {
        int validCount = 0;
        if (activity.propulsionSummary != null) {
          for (final s in active) {
            final v = s.smoothedHipDrivePercent;
            if (v != null && v.isFinite) validCount++;
          }
        }
        result[metric] = ExplorerTrackAvailability(
          metric: metric,
          isAvailable: activity.propulsionSummary != null && validCount >= 2,
          missingElevation: false,
          validSampleCount: validCount,
        );
        continue;
      }

      int validCount = 0;
      for (final s in active) {
        if (_extractRawSampleValue(s, metric) != null) {
          validCount++;
        }
      }
      result[metric] = ExplorerTrackAvailability(
        metric: metric,
        isAvailable: validCount >= 2,
        missingElevation: false,
        validSampleCount: validCount,
      );
    }
    return Map.unmodifiable(result);
  }

  /// Deterministic default active tracks on fresh activity load (§20.2.2):
  /// `[pace, heartRate]` -> `[pace, gap]` -> `[pace]` -> `[heartRate]` ->
  /// `[gap]` -> first available metric -> `[]`.
  List<ExplorerMetric> defaultTracksFor(
    Map<ExplorerMetric, ExplorerTrackAvailability> availability,
  ) {
    bool avail(ExplorerMetric m) => availability[m]?.isAvailable == true;
    final hasPace = avail(ExplorerMetric.pace);
    final hasHr = avail(ExplorerMetric.heartRate);
    final hasGap = avail(ExplorerMetric.gap);
    if (hasPace && hasHr) {
      return const [ExplorerMetric.pace, ExplorerMetric.heartRate];
    }
    if (hasPace && hasGap) {
      return const [ExplorerMetric.pace, ExplorerMetric.gap];
    }
    if (hasPace) {
      return const [ExplorerMetric.pace];
    }
    if (hasHr) {
      return const [ExplorerMetric.heartRate];
    }
    if (hasGap) {
      return const [ExplorerMetric.gap];
    }
    for (final m in ExplorerMetric.values) {
      if (avail(m)) {
        return List.unmodifiable([m]);
      }
    }
    return const [];
  }

  /// Preserves still-available user selections across phase-filter or lap edits,
  /// pruning only lost streams. Keeps intentional `0`-track empty states unless
  /// [fallbackIfEmpty] is `true` or [current] was non-empty and lost every track.
  List<ExplorerMetric> reconcileSelection(
    List<ExplorerMetric> current,
    Map<ExplorerMetric, ExplorerTrackAvailability> availability, {
    bool fallbackIfEmpty = false,
  }) {
    final kept = <ExplorerMetric>[];
    for (final m in current) {
      if (availability[m]?.isAvailable == true && !kept.contains(m)) {
        kept.add(m);
        if (kept.length == maxActiveTracks) break;
      }
    }
    if (kept.isNotEmpty) {
      return List.unmodifiable(kept);
    }
    if (current.isNotEmpty || fallbackIfEmpty) {
      return defaultTracksFor(availability);
    }
    return const [];
  }

  /// Pure Max-2 FIFO toggle reducer (§15.2).
  /// - Tapping an unavailable chip is a strict no-op.
  /// - Tapping an active chip removes it (`2 -> 1`, `1 -> 0`).
  /// - Tapping an inactive chip with `< 2` active appends it.
  /// - Tapping a 3rd inactive chip evicts `current[0]` and appends `[current[1], tapped]`.
  List<ExplorerMetric> toggleTrackFifo(
    List<ExplorerMetric> current,
    ExplorerMetric tapped,
    Map<ExplorerMetric, ExplorerTrackAvailability> availability,
  ) {
    if (availability[tapped]?.isAvailable != true) {
      return List.unmodifiable(current);
    }
    if (current.contains(tapped)) {
      return List.unmodifiable(current.where((m) => m != tapped));
    }
    if (current.length < maxActiveTracks) {
      return List.unmodifiable([...current, tapped]);
    }
    return List.unmodifiable([current[1], tapped]);
  }

  /// True iff [activeTracks] contains both `pace` and `gap` in either order.
  bool isUnifiedPaceGapPair(List<ExplorerMetric> activeTracks) {
    return activeTracks.length == 2 &&
        activeTracks.contains(ExplorerMetric.pace) &&
        activeTracks.contains(ExplorerMetric.gap);
  }

  /// Extracts either raw (`1 Hz`) or discontinuity-clamped smoothed values
  /// (`15 s` / `30 s`) over [activeSamples] for [metric].
  List<double?> resolveSeriesValues({
    required List<SamplePoint> activeSamples,
    required ExplorerMetric metric,
    required bool useSmoothed,
    required bool hasValidElevation,
  }) {
    final n = activeSamples.length;
    if (n == 0) return const [];
    if (metric.requiresElevation && !hasValidElevation) {
      return List<double?>.filled(n, null);
    }

    if (!useSmoothed) {
      return List<double?>.generate(
        n,
        (i) => _extractRawSampleValue(activeSamples[i], metric),
        growable: false,
      );
    }

    if (_requiresOnTheFlyBlockSmoothing(metric)) {
      final raw = List<double?>.generate(
        n,
        (i) => _extractRawSampleValue(activeSamples[i], metric),
        growable: false,
      );
      return _applyBlockClampedRollingMean15s(
        activeSamples,
        raw,
        clampPace: metric == ExplorerMetric.gap,
      );
    }

    return List<double?>.generate(
      n,
      (i) => _extractSmoothedOrRawSampleValue(activeSamples[i], metric),
      growable: false,
    );
  }

  /// Computes zoom-invariant global Y-axis bounds for [metric] with §15.1
  /// minimum span guards, §15.3 `gctBalance` `[49.5, 50.5]` symmetry clamping,
  /// and `grade` zero-crossing flag.
  ExplorerAxisBounds computeAxisBounds(
    ExplorerMetric metric,
    List<double?> values,
  ) {
    if (metric == ExplorerMetric.hipDrivePercent) {
      return const ExplorerAxisBounds(
        min: 0.0,
        max: 100.0,
        range: 100.0,
        isInverted: false,
        showSymmetryRef50: true,
        showZeroRef: false,
      );
    }

    double dMin = double.infinity;
    double dMax = double.negativeInfinity;
    int count = 0;

    for (final v in values) {
      if (v != null && v.isFinite) {
        if (v < dMin) dMin = v;
        if (v > dMax) dMax = v;
        count++;
      }
    }

    if (count == 0) {
      if (metric == ExplorerMetric.gctBalance) {
        return const ExplorerAxisBounds(
          min: 49.5,
          max: 50.5,
          range: 1.0,
          isInverted: false,
          showSymmetryRef50: true,
          showZeroRef: false,
        );
      }
      if (metric.isInvertedAxis) {
        return const ExplorerAxisBounds(
          min: 240.0,
          max: 270.0,
          range: 30.0,
          isInverted: true,
        );
      }
      if (metric == ExplorerMetric.grade) {
        return const ExplorerAxisBounds(
          min: -1.0,
          max: 1.0,
          range: 2.0,
          isInverted: false,
          showZeroRef: true,
        );
      }
      return ExplorerAxisBounds(
        min: 0.0,
        max: metric.minAxisSpan,
        range: metric.minAxisSpan,
        isInverted: false,
      );
    }

    double axMin = dMin;
    double axMax = dMax;

    if (metric == ExplorerMetric.gctBalance) {
      axMin = math.min(axMin, 49.5);
      axMax = math.max(axMax, 50.5);
    }

    final span = math.max(0.0, axMax - axMin);
    if (span < metric.minAxisSpan) {
      final mid = 0.5 * (axMin + axMax);
      axMin = mid - 0.5 * metric.minAxisSpan;
      axMax = mid + 0.5 * metric.minAxisSpan;
      if (metric != ExplorerMetric.grade && axMin < 0.0) {
        axMin = 0.0;
        axMax = metric.minAxisSpan;
      }
    }

    if (metric == ExplorerMetric.gctBalance) {
      axMin = math.min(axMin, 49.5);
      axMax = math.max(axMax, 50.5);
    }

    final range = math.max(1e-6, axMax - axMin);
    return ExplorerAxisBounds(
      min: axMin,
      max: axMax,
      range: range,
      isInverted: metric.isInvertedAxis,
      showSymmetryRef50: metric == ExplorerMetric.gctBalance,
      showZeroRef:
          metric == ExplorerMetric.grade && axMin < 0.0 && axMax > 0.0,
    );
  }

  /// Computes shared union inverted bounds (`minSpan >= 30.0 s/km`) across
  /// `pace` and `gap` so terrain effort deltas remain physically faithful.
  ExplorerAxisBounds computeUnifiedPaceGapBounds(
    List<double?> paceValues,
    List<double?> gapValues,
  ) {
    double dMin = double.infinity;
    double dMax = double.negativeInfinity;
    int count = 0;

    for (final v in paceValues) {
      if (v != null && v.isFinite) {
        if (v < dMin) dMin = v;
        if (v > dMax) dMax = v;
        count++;
      }
    }
    for (final v in gapValues) {
      if (v != null && v.isFinite) {
        if (v < dMin) dMin = v;
        if (v > dMax) dMax = v;
        count++;
      }
    }

    if (count == 0) {
      return const ExplorerAxisBounds(
        min: 240.0,
        max: 270.0,
        range: 30.0,
        isInverted: true,
      );
    }

    double axMin = dMin;
    double axMax = dMax;
    final minSpan = ExplorerMetric.pace.minAxisSpan;
    if (axMax - axMin < minSpan) {
      final mid = 0.5 * (axMin + axMax);
      axMin = mid - 0.5 * minSpan;
      axMax = mid + 0.5 * minSpan;
      if (axMin < 0.0) {
        axMin = 0.0;
        axMax = minSpan;
      }
    }

    final range = math.max(minSpan, axMax - axMin);
    return ExplorerAxisBounds(
      min: axMin,
      max: axMax,
      range: range,
      isInverted: true,
    );
  }

  /// Computes elevation backdrop bounds with a strict `12.0 m` minimum span
  /// floor (`deltaPlot = max(12.0, 1.30 * (maxAlt - minAlt))`) per §14.1.2 & §15.3.
  ExplorerElevationBackdropBounds computeElevationBounds(
    List<SamplePoint> activeSamples,
    bool hasValidElevation,
  ) {
    if (!hasValidElevation || activeSamples.isEmpty) {
      return const ExplorerElevationBackdropBounds.indoor();
    }

    double zMin = double.infinity;
    double zMax = double.negativeInfinity;
    for (final s in activeSamples) {
      if (s.altitudeM.isFinite) {
        if (s.altitudeM < zMin) zMin = s.altitudeM;
        if (s.altitudeM > zMax) zMax = s.altitudeM;
      }
    }
    if (!zMin.isFinite || !zMax.isFinite) {
      return const ExplorerElevationBackdropBounds.indoor();
    }

    final deltaRaw = math.max(0.0, zMax - zMin);
    final deltaPlot = math.max(minElevationSpanM, 1.30 * deltaRaw);
    final zMid = 0.5 * (zMin + zMax);
    return ExplorerElevationBackdropBounds(
      hasValidElevation: true,
      minM: zMid - 0.5 * deltaPlot,
      maxM: zMid + 0.5 * deltaPlot,
      spanM: deltaPlot,
    );
  }

  /// Builds the precomputed [ExplorerRenderPlan] for `SynchronizedExplorerChart`
  /// so `_ExplorerChartPainter.paint()` executes in $O(N)$ without per-frame allocations.
  ExplorerRenderPlan buildRenderPlan({
    required AnalyzedActivity activity,
    required List<ExplorerMetric> activeTracks,
    required bool useSmoothed,
    Map<ExplorerMetric, ExplorerTrackAvailability>? availability,
  }) {
    final active = activity.activeSamples;
    final avail = availability ?? resolveAvailability(activity);
    final hasElev = hasValidElevationStream(activity);
    final sanitizedTracks = reconcileSelection(
      activeTracks,
      avail,
      fallbackIfEmpty: false,
    );
    final elevationBounds = computeElevationBounds(active, hasElev);

    if (sanitizedTracks.isEmpty) {
      return ExplorerRenderPlan(
        activeTracks: const [],
        isUnifiedPaceGap: false,
        leftSeries: null,
        rightSeries: null,
        leftAxisBounds: null,
        rightAxisBounds: null,
        elevationBounds: elevationBounds,
      );
    }

    if (isUnifiedPaceGapPair(sanitizedTracks)) {
      final paceValues = resolveSeriesValues(
        activeSamples: active,
        metric: ExplorerMetric.pace,
        useSmoothed: useSmoothed,
        hasValidElevation: hasElev,
      );
      final gapValues = resolveSeriesValues(
        activeSamples: active,
        metric: ExplorerMetric.gap,
        useSmoothed: useSmoothed,
        hasValidElevation: hasElev,
      );
      final unifiedBounds = computeUnifiedPaceGapBounds(paceValues, gapValues);
      return ExplorerRenderPlan(
        activeTracks: sanitizedTracks,
        isUnifiedPaceGap: true,
        leftSeries: ExplorerResolvedSeries(
          metric: ExplorerMetric.pace,
          values: paceValues,
          bounds: unifiedBounds,
        ),
        rightSeries: ExplorerResolvedSeries(
          metric: ExplorerMetric.gap,
          values: gapValues,
          bounds: unifiedBounds,
        ),
        leftAxisBounds: unifiedBounds,
        rightAxisBounds: null,
        elevationBounds: elevationBounds,
      );
    }

    final leftMetric = sanitizedTracks[0];
    final leftValues = resolveSeriesValues(
      activeSamples: active,
      metric: leftMetric,
      useSmoothed: useSmoothed,
      hasValidElevation: hasElev,
    );
    final leftBounds = computeAxisBounds(leftMetric, leftValues);
    final leftSeries = ExplorerResolvedSeries(
      metric: leftMetric,
      values: leftValues,
      bounds: leftBounds,
    );

    if (sanitizedTracks.length == 1) {
      return ExplorerRenderPlan(
        activeTracks: sanitizedTracks,
        isUnifiedPaceGap: false,
        leftSeries: leftSeries,
        rightSeries: null,
        leftAxisBounds: leftBounds,
        rightAxisBounds: null,
        elevationBounds: elevationBounds,
      );
    }

    final rightMetric = sanitizedTracks[1];
    final rightValues = resolveSeriesValues(
      activeSamples: active,
      metric: rightMetric,
      useSmoothed: useSmoothed,
      hasValidElevation: hasElev,
    );
    final rightBounds = computeAxisBounds(rightMetric, rightValues);
    final rightSeries = ExplorerResolvedSeries(
      metric: rightMetric,
      values: rightValues,
      bounds: rightBounds,
    );

    return ExplorerRenderPlan(
      activeTracks: sanitizedTracks,
      isUnifiedPaceGap: false,
      leftSeries: leftSeries,
      rightSeries: rightSeries,
      leftAxisBounds: leftBounds,
      rightAxisBounds: rightBounds,
      elevationBounds: elevationBounds,
    );
  }

  /// Formats a single sample value with unit for the live scrub readout strip.
  String formatValue(ExplorerMetric metric, double? value) {
    if (value == null || !value.isFinite) return '—';
    switch (metric) {
      case ExplorerMetric.pace:
      case ExplorerMetric.gap:
        final paceStr = _formatPaceMinSec(value);
        return paceStr == '—' ? '—' : '$paceStr /km';
      case ExplorerMetric.grade:
        final sign = value >= 0.0 ? '+' : '';
        return '$sign${value.toStringAsFixed(1)}%';
      case ExplorerMetric.heartRate:
        return '${value.round()} bpm';
      case ExplorerMetric.efGap:
        return '${value.toStringAsFixed(2)} m/min/bpm';
      case ExplorerMetric.power:
        return '${value.round()} W';
      case ExplorerMetric.reGap:
        return '${value.toStringAsFixed(2)} kg/N';
      case ExplorerMetric.cadence:
        return '${value.round()} spm';
      case ExplorerMetric.stepLength:
        return '${value.toStringAsFixed(2)} m';
      case ExplorerMetric.gct:
      case ExplorerMetric.flightTime:
        return '${value.round()} ms';
      case ExplorerMetric.legStiffness:
        return '${value.toStringAsFixed(2)} kN/m';
      case ExplorerMetric.verticalOscillation:
        return '${value.toStringAsFixed(1)} cm';
      case ExplorerMetric.gctBalance:
        return '${value.toStringAsFixed(1)}% L';
      case ExplorerMetric.hipDrivePercent:
        final hip = value.round().clamp(0, 100);
        return 'Hip $hip% / Leg ${100 - hip}%';
    }
  }

  /// Formats a compact Y-axis top/bottom tick label (unit sits in the axis header).
  String formatAxisTick(ExplorerMetric metric, double value) {
    if (!value.isFinite) return '—';
    switch (metric) {
      case ExplorerMetric.pace:
      case ExplorerMetric.gap:
        return _formatPaceMinSec(value);
      case ExplorerMetric.grade:
        final sign = value > 0.05 ? '+' : '';
        return '$sign${value.toStringAsFixed(1)}%';
      case ExplorerMetric.heartRate:
      case ExplorerMetric.power:
      case ExplorerMetric.cadence:
      case ExplorerMetric.gct:
      case ExplorerMetric.flightTime:
        return '${value.round()}';
      case ExplorerMetric.efGap:
      case ExplorerMetric.reGap:
      case ExplorerMetric.stepLength:
        return value.toStringAsFixed(2);
      case ExplorerMetric.legStiffness:
      case ExplorerMetric.verticalOscillation:
        return value.toStringAsFixed(1);
      case ExplorerMetric.gctBalance:
        return '${value.toStringAsFixed(1)}%';
      case ExplorerMetric.hipDrivePercent:
        return '${value.round()}%';
    }
  }

  static bool _requiresOnTheFlyBlockSmoothing(ExplorerMetric metric) {
    switch (metric) {
      case ExplorerMetric.gap:
      case ExplorerMetric.reGap:
      case ExplorerMetric.stepLength:
      case ExplorerMetric.flightTime:
      case ExplorerMetric.gctBalance:
        return true;
      case ExplorerMetric.pace:
      case ExplorerMetric.grade:
      case ExplorerMetric.heartRate:
      case ExplorerMetric.efGap:
      case ExplorerMetric.power:
      case ExplorerMetric.cadence:
      case ExplorerMetric.gct:
      case ExplorerMetric.legStiffness:
      case ExplorerMetric.verticalOscillation:
      case ExplorerMetric.hipDrivePercent:
        return false;
    }
  }

  static double? _extractRawSampleValue(SamplePoint s, ExplorerMetric metric) {
    switch (metric) {
      case ExplorerMetric.pace:
        if (!s.speedMs.isFinite || s.speedMs < minActiveSpeedMs) return null;
        if (!s.paceSecPerKm.isFinite || s.paceSecPerKm <= 0.0) return null;
        return s.paceSecPerKm
            .clamp(minPaceSecPerKm, maxPaceSecPerKm)
            .toDouble();
      case ExplorerMetric.gap:
        if (!s.speedMs.isFinite || s.speedMs < minActiveSpeedMs) return null;
        final g = s.gapPaceSecPerKm;
        if (g == null || !g.isFinite || g <= 0.0) return null;
        return g.clamp(minPaceSecPerKm, maxPaceSecPerKm).toDouble();
      case ExplorerMetric.grade:
        if (!s.gradePercent.isFinite) return null;
        return s.gradePercent
            .clamp(minGradePercent, maxGradePercent)
            .toDouble();
      case ExplorerMetric.heartRate:
        return _pickPositiveFinite(s.heartRateBpm);
      case ExplorerMetric.efGap:
        return _pickPositiveFinite(s.efficiencyFactorGap);
      case ExplorerMetric.power:
        return _pickNonNegativeFinite(s.powerWatts);
      case ExplorerMetric.reGap:
        return _pickPositiveFinite(s.gradeAdjustedRunningEffectiveness);
      case ExplorerMetric.cadence:
        return _pickPositiveFinite(s.cadenceSpm);
      case ExplorerMetric.stepLength:
        return _pickPositiveFinite(s.stepLengthM);
      case ExplorerMetric.gct:
        return _pickPositiveFinite(s.stanceTimeMs);
      case ExplorerMetric.flightTime:
        return _pickNonNegativeFinite(s.flightTimeMs);
      case ExplorerMetric.legStiffness:
        return _pickPositiveFinite(s.legStiffnessKNm);
      case ExplorerMetric.verticalOscillation:
        return _pickPositiveFinite(s.verticalOscillationCm);
      case ExplorerMetric.gctBalance:
        return _pickPositiveFinite(s.stanceTimeBalancePercent);
      case ExplorerMetric.hipDrivePercent:
        return _pickPositiveFinite(s.rawHipDrivePercent);
    }
  }

  static double? _extractSmoothedOrRawSampleValue(
    SamplePoint s,
    ExplorerMetric metric,
  ) {
    switch (metric) {
      case ExplorerMetric.pace:
        if (!s.speedMs.isFinite || s.speedMs < minActiveSpeedMs) return null;
        final p = _pickPositiveFinite(s.smoothedPaceSecPerKm) ??
            _pickPositiveFinite(s.paceSecPerKm);
        if (p == null) return null;
        return p.clamp(minPaceSecPerKm, maxPaceSecPerKm).toDouble();
      case ExplorerMetric.grade:
        return _extractRawSampleValue(s, ExplorerMetric.grade);
      case ExplorerMetric.heartRate:
        return _pickPositiveFinite(s.smoothedHeartRateBpm) ??
            _pickPositiveFinite(s.heartRateBpm);
      case ExplorerMetric.efGap:
        return _pickPositiveFinite(s.smoothedEfGap) ??
            _pickPositiveFinite(s.efficiencyFactorGap);
      case ExplorerMetric.power:
        return _pickNonNegativeFinite(s.smoothedPowerWatts) ??
            _pickNonNegativeFinite(s.powerWatts);
      case ExplorerMetric.cadence:
        return _pickPositiveFinite(s.smoothedCadenceSpm) ??
            _pickPositiveFinite(s.cadenceSpm);
      case ExplorerMetric.gct:
        return _pickPositiveFinite(s.smoothedStanceTimeMs) ??
            _pickPositiveFinite(s.stanceTimeMs);
      case ExplorerMetric.legStiffness:
        return _pickPositiveFinite(s.smoothedLegStiffnessKNm) ??
            _pickPositiveFinite(s.legStiffnessKNm);
      case ExplorerMetric.verticalOscillation:
        final smVo = _pickPositiveFinite(s.smoothedVerticalOscillationMm);
        return smVo != null
            ? smVo / 10.0
            : _pickPositiveFinite(s.verticalOscillationCm);
      case ExplorerMetric.hipDrivePercent:
        return _pickPositiveFinite(s.smoothedHipDrivePercent);
      case ExplorerMetric.gap:
      case ExplorerMetric.reGap:
      case ExplorerMetric.stepLength:
      case ExplorerMetric.flightTime:
      case ExplorerMetric.gctBalance:
        return _extractRawSampleValue(s, metric);
    }
  }

  static List<double?> _applyBlockClampedRollingMean15s(
    List<SamplePoint> activeSamples,
    List<double?> rawValues, {
    required bool clampPace,
  }) {
    final n = activeSamples.length;
    if (n == 0) return const [];

    final blockStarts = List<int>.filled(n, 0);
    final blockEnds = List<int>.filled(n, n - 1);
    int bStart = 0;
    for (int i = 1; i <= n; i++) {
      if (i == n || activeSamples[i].segmentId != activeSamples[bStart].segmentId) {
        final bEnd = i - 1;
        for (int k = bStart; k <= bEnd; k++) {
          blockStarts[k] = bStart;
          blockEnds[k] = bEnd;
        }
        bStart = i;
      }
    }

    final result = List<double?>.filled(n, null, growable: false);
    for (int i = 0; i < n; i++) {
      if (rawValues[i] == null) continue;
      final bLo = blockStarts[i];
      final bHi = blockEnds[i];
      final tI = activeSamples[i].elapsedSec;

      double sum = 0.0;
      int count = 0;

      for (int k = i; k >= bLo; k--) {
        if ((tI - activeSamples[k].elapsedSec) > halfWindowSec15s) break;
        final v = rawValues[k];
        if (v != null) {
          sum += v;
          count++;
        }
      }
      for (int k = i + 1; k <= bHi; k++) {
        if ((activeSamples[k].elapsedSec - tI) > halfWindowSec15s) break;
        final v = rawValues[k];
        if (v != null) {
          sum += v;
          count++;
        }
      }

      if (count > 0) {
        final mean = sum / count;
        result[i] = clampPace
            ? mean.clamp(minPaceSecPerKm, maxPaceSecPerKm).toDouble()
            : mean;
      }
    }
    return result;
  }

  static double? _pickPositiveFinite(double? v) =>
      (v != null && v.isFinite && v > 0.0) ? v : null;

  static double? _pickNonNegativeFinite(double? v) =>
      (v != null && v.isFinite && v >= 0.0) ? v : null;

  static String _formatPaceMinSec(double secPerKm) {
    if (!secPerKm.isFinite || secPerKm <= 0.0) return '—';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
