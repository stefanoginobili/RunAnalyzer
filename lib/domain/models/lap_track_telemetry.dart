import 'dart:math' as math;

import 'heuristic_phase_detection.dart';
import '../services/signal_cleaner.dart';

/// Pure-Dart availability flags for the three `LapEditorTrack` telemetry layers.
class LapTrackStreamAvailability {
  final bool hasValidElevationStream;
  final bool hasValidPaceStream;
  final bool hasValidHrStream;

  const LapTrackStreamAvailability({
    required this.hasValidElevationStream,
    required this.hasValidPaceStream,
    required this.hasValidHrStream,
  });

  factory LapTrackStreamAvailability.fromPrepared(PreparedRawActivity prepared) {
    final rawRecords = prepared.rawActivity.records;
    final cleaned = prepared.fullCleanedRecords;

    bool hasElevation = false;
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
      hasElevation = finiteRawAltCount >= 2 &&
          ((maxAlt - minAlt) > 1e-6 || hasNonZero);
    } else if (cleaned.length >= 2) {
      int finiteAltCount = 0;
      double minAlt = double.infinity;
      double maxAlt = double.negativeInfinity;
      bool hasNonZero = false;
      for (final r in cleaned) {
        if (r.altitudeM.isFinite) {
          finiteAltCount++;
          if (r.altitudeM < minAlt) minAlt = r.altitudeM;
          if (r.altitudeM > maxAlt) maxAlt = r.altitudeM;
          if (r.altitudeM.abs() > 1e-6) hasNonZero = true;
        }
      }
      hasElevation =
          finiteAltCount >= 2 && ((maxAlt - minAlt) > 1e-6 || hasNonZero);
    }

    int activePaceCount = 0;
    int validHrCount = 0;
    for (final r in cleaned) {
      if (r.speedMs.isFinite &&
          r.speedMs >= LapTrackGlobalSeries.minActiveSpeedMs &&
          r.paceSecPerKm.isFinite &&
          r.paceSecPerKm > 0.0) {
        activePaceCount++;
      }
      if (r.heartRateBpm != null &&
          r.heartRateBpm!.isFinite &&
          r.heartRateBpm! > 0.0) {
        validHrCount++;
      }
    }

    return LapTrackStreamAvailability(
      hasValidElevationStream: hasElevation,
      hasValidPaceStream: activePaceCount >= 2,
      hasValidHrStream: validHrCount >= 2,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LapTrackStreamAvailability &&
            other.hasValidElevationStream == hasValidElevationStream &&
            other.hasValidPaceStream == hasValidPaceStream &&
            other.hasValidHrStream == hasValidHrStream);
  }

  @override
  int get hashCode => Object.hash(
        hasValidElevationStream,
        hasValidPaceStream,
        hasValidHrStream,
      );
}

/// Independent toggle state (`0..3` active layers) for `LapEditorTrack`.
class LapTrackToggleState {
  final bool showElevation;
  final bool showPace;
  final bool showHr;

  const LapTrackToggleState({
    required this.showElevation,
    required this.showPace,
    required this.showHr,
  });

  /// Elevation-first default on outdoor runs; graceful Pace -> HR fallback on
  /// indoor / altitude-less runs (§14.1.1 & §14.1.3).
  factory LapTrackToggleState.defaultFor(LapTrackStreamAvailability avail) {
    if (avail.hasValidElevationStream) {
      return const LapTrackToggleState(
        showElevation: true,
        showPace: false,
        showHr: false,
      );
    }
    return LapTrackToggleState(
      showElevation: false,
      showPace: avail.hasValidPaceStream,
      showHr: !avail.hasValidPaceStream && avail.hasValidHrStream,
    );
  }

  LapTrackToggleState copyWith({
    bool? showElevation,
    bool? showPace,
    bool? showHr,
  }) {
    return LapTrackToggleState(
      showElevation: showElevation ?? this.showElevation,
      showPace: showPace ?? this.showPace,
      showHr: showHr ?? this.showHr,
    );
  }

  LapTrackToggleState reconcileWith(LapTrackStreamAvailability avail) {
    return LapTrackToggleState(
      showElevation: showElevation && avail.hasValidElevationStream,
      showPace: showPace && avail.hasValidPaceStream,
      showHr: showHr && avail.hasValidHrStream,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LapTrackToggleState &&
            other.showElevation == showElevation &&
            other.showPace == showPace &&
            other.showHr == showHr);
  }

  @override
  int get hashCode => Object.hash(showElevation, showPace, showHr);
}

/// Downsampled point in the global `LapEditorTrack` telemetry series.
class LapTrackSamplePoint {
  final double distanceM;
  final double? altitudeM;
  final double? paceSecPerKm;
  final double? heartRateBpm;

  const LapTrackSamplePoint({
    required this.distanceM,
    this.altitudeM,
    this.paceSecPerKm,
    this.heartRateBpm,
  });
}

/// Zoom-invariant global Y-axis bounds across the full raw run.
class LapTrackGlobalBounds {
  final double elevAxisMinM;
  final double elevAxisMaxM;
  final double paceAxisMinSecPerKm;
  final double paceAxisMaxSecPerKm;
  final double hrAxisMinBpm;
  final double hrAxisMaxBpm;

  const LapTrackGlobalBounds({
    required this.elevAxisMinM,
    required this.elevAxisMaxM,
    required this.paceAxisMinSecPerKm,
    required this.paceAxisMaxSecPerKm,
    required this.hrAxisMinBpm,
    required this.hrAxisMaxBpm,
  });

  const LapTrackGlobalBounds.empty()
      : elevAxisMinM = 0.0,
        elevAxisMaxM = LapTrackGlobalSeries.minElevationSpanM,
        paceAxisMinSecPerKm = 240.0,
        paceAxisMaxSecPerKm = 270.0,
        hrAxisMinBpm = 130.0,
        hrAxisMaxBpm = 170.0;
}

/// Cached full-run smoothed & downsampled telemetry series for `LapEditorTrack`.
class LapTrackGlobalSeries {
  static const int maxPoints = 800;
  static const double minElevationSpanM = 12.0;
  static const double minPaceSpanSecPerKm = 30.0;
  static const double minHrSpanBpm = 10.0;
  static const double minActiveSpeedMs = 1.80;

  final LapTrackStreamAvailability availability;
  final LapTrackGlobalBounds bounds;
  final List<LapTrackSamplePoint> points;

  const LapTrackGlobalSeries({
    required this.availability,
    required this.bounds,
    required this.points,
  });

  factory LapTrackGlobalSeries.fromPrepared(PreparedRawActivity prepared) {
    final avail = LapTrackStreamAvailability.fromPrepared(prepared);
    final records = prepared.fullCleanedRecords;
    final n = records.length;
    if (n == 0) {
      return LapTrackGlobalSeries(
        availability: avail,
        bounds: const LapTrackGlobalBounds.empty(),
        points: const [],
      );
    }

    double zMin = double.infinity;
    double zMax = double.negativeInfinity;
    double paceMin = double.infinity;
    double paceMax = double.negativeInfinity;
    double hrMin = double.infinity;
    double hrMax = double.negativeInfinity;

    final smoothedPaceAll = List<double?>.filled(n, null);
    final smoothedHrAll = List<double?>.filled(n, null);

    for (int j = 0; j < n; j++) {
      final r = records[j];
      if (avail.hasValidElevationStream && r.altitudeM.isFinite) {
        if (r.altitudeM < zMin) zMin = r.altitudeM;
        if (r.altitudeM > zMax) zMax = r.altitudeM;
      }

      if (avail.hasValidPaceStream && r.speedMs >= minActiveSpeedMs) {
        final lo5 = math.max(0, j - 2);
        final hi5 = math.min(n - 1, j + 2);
        double paceSum = 0.0;
        int paceCount = 0;
        for (int k = lo5; k <= hi5; k++) {
          final w = records[k];
          if (w.speedMs >= minActiveSpeedMs) {
            final p = w.paceSecPerKm > 0.0
                ? w.paceSecPerKm
                : (1000.0 / w.speedMs);
            if (p.isFinite && p > 0.0) {
              paceSum += p;
              paceCount++;
            }
          }
        }
        if (paceCount > 0) {
          final smPace = (paceSum / paceCount).clamp(150.0, 600.0).toDouble();
          smoothedPaceAll[j] = smPace;
          if (smPace < paceMin) paceMin = smPace;
          if (smPace > paceMax) paceMax = smPace;
        }
      }

      if (avail.hasValidHrStream) {
        final lo3 = math.max(0, j - 1);
        final hi3 = math.min(n - 1, j + 1);
        double hrSum = 0.0;
        int hrCount = 0;
        for (int k = lo3; k <= hi3; k++) {
          final hr = records[k].heartRateBpm;
          if (hr != null && hr.isFinite && hr > 0.0) {
            hrSum += hr;
            hrCount++;
          }
        }
        if (hrCount > 0) {
          final smHr = hrSum / hrCount;
          smoothedHrAll[j] = smHr;
          if (smHr < hrMin) hrMin = smHr;
          if (smHr > hrMax) hrMax = smHr;
        }
      }
    }

    final double elevAxisMin;
    final double elevAxisMax;
    if (avail.hasValidElevationStream && zMin.isFinite && zMax.isFinite) {
      final deltaZRaw = math.max(0.0, zMax - zMin);
      final deltaZPlot = math.max(minElevationSpanM, 1.30 * deltaZRaw);
      final zMid = 0.5 * (zMin + zMax);
      elevAxisMin = zMid - 0.5 * deltaZPlot;
      elevAxisMax = zMid + 0.5 * deltaZPlot;
    } else {
      elevAxisMin = 0.0;
      elevAxisMax = minElevationSpanM;
    }

    final (paceAxisMin, paceAxisMax) = _boundedSpan(
      avail.hasValidPaceStream && paceMin.isFinite && paceMax.isFinite,
      paceMin,
      paceMax,
      minSpan: minPaceSpanSecPerKm,
      factor: 1.15,
      fallbackMin: 240.0,
      fallbackMax: 270.0,
    );

    final (hrAxisMin, hrAxisMax) = _boundedSpan(
      avail.hasValidHrStream && hrMin.isFinite && hrMax.isFinite,
      hrMin,
      hrMax,
      minSpan: minHrSpanBpm,
      factor: 1.15,
      fallbackMin: 130.0,
      fallbackMax: 170.0,
    );

    final points = <LapTrackSamplePoint>[];
    if (n <= maxPoints) {
      for (int i = 0; i < n; i++) {
        points.add(_buildPoint(
          records[i],
          avail: avail,
          smPace: smoothedPaceAll[i],
          smHr: smoothedHrAll[i],
        ));
      }
    } else {
      int lastAdded = -1;
      for (int k = 0; k < maxPoints; k++) {
        final idx = ((k * (n - 1)) / (maxPoints - 1)).round().clamp(0, n - 1);
        if (idx == lastAdded) continue;
        lastAdded = idx;
        points.add(_buildPoint(
          records[idx],
          avail: avail,
          smPace: smoothedPaceAll[idx],
          smHr: smoothedHrAll[idx],
        ));
      }
    }

    return LapTrackGlobalSeries(
      availability: avail,
      bounds: LapTrackGlobalBounds(
        elevAxisMinM: elevAxisMin,
        elevAxisMaxM: elevAxisMax,
        paceAxisMinSecPerKm: paceAxisMin,
        paceAxisMaxSecPerKm: paceAxisMax,
        hrAxisMinBpm: hrAxisMin,
        hrAxisMaxBpm: hrAxisMax,
      ),
      points: points,
    );
  }

  static LapTrackSamplePoint _buildPoint(
    CleanedRecordData r, {
    required LapTrackStreamAvailability avail,
    required double? smPace,
    required double? smHr,
  }) {
    return LapTrackSamplePoint(
      distanceM: r.distanceM,
      altitudeM:
          avail.hasValidElevationStream && r.altitudeM.isFinite ? r.altitudeM : null,
      paceSecPerKm: smPace,
      heartRateBpm: smHr,
    );
  }

  static (double, double) _boundedSpan(
    bool hasData,
    double dMin,
    double dMax, {
    required double minSpan,
    required double factor,
    required double fallbackMin,
    required double fallbackMax,
  }) {
    if (!hasData) return (fallbackMin, fallbackMax);
    final rawSpan = math.max(0.0, dMax - dMin);
    final targetSpan = math.max(minSpan, rawSpan * factor);
    final mid = 0.5 * (dMin + dMax);
    double axMin = mid - 0.5 * targetSpan;
    double axMax = mid + 0.5 * targetSpan;
    if (axMin < 0.0) {
      axMin = 0.0;
      axMax = targetSpan;
    }
    return (axMin, axMax);
  }
}
