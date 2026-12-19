/// Canonical 15 individual telemetry tracks selectable in Tier 2 Chart 1
/// (`SynchronizedExplorerChart`), ordered in 3 domain groups:
/// Speed & Terrain -> Cardio & Power -> Biomechanics & Spring-Mass.
enum ExplorerMetric {
  pace,
  gap,
  grade,
  heartRate,
  efGap,
  power,
  reGap,
  cadence,
  stepLength,
  gct,
  flightTime,
  legStiffness,
  verticalOscillation,
  gctBalance,
  hipDrivePercent;

  /// Pace and GAP plot faster (lower sec/km) toward the top of the Y-axis.
  bool get isInvertedAxis =>
      this == ExplorerMetric.pace || this == ExplorerMetric.gap;

  /// Altitude-derived streams disabled on indoor / elevation-less workouts.
  bool get requiresElevation =>
      this == ExplorerMetric.gap || this == ExplorerMetric.grade;

  String get unit {
    switch (this) {
      case ExplorerMetric.pace:
      case ExplorerMetric.gap:
        return 'min/km';
      case ExplorerMetric.grade:
        return '%';
      case ExplorerMetric.heartRate:
        return 'bpm';
      case ExplorerMetric.efGap:
        return 'm/min/bpm';
      case ExplorerMetric.power:
        return 'W';
      case ExplorerMetric.reGap:
        return 'kg/N';
      case ExplorerMetric.cadence:
        return 'spm';
      case ExplorerMetric.stepLength:
        return 'm';
      case ExplorerMetric.gct:
      case ExplorerMetric.flightTime:
        return 'ms';
      case ExplorerMetric.legStiffness:
        return 'kN/m';
      case ExplorerMetric.verticalOscillation:
        return 'cm';
      case ExplorerMetric.gctBalance:
        return '% L';
      case ExplorerMetric.hipDrivePercent:
        return '%';
    }
  }

  /// Minimum Y-axis span guard preventing noise amplification on flat streams.
  double get minAxisSpan {
    switch (this) {
      case ExplorerMetric.pace:
      case ExplorerMetric.gap:
        return 30.0;
      case ExplorerMetric.grade:
        return 2.0;
      case ExplorerMetric.heartRate:
        return 10.0;
      case ExplorerMetric.efGap:
        return 0.15;
      case ExplorerMetric.power:
        return 20.0;
      case ExplorerMetric.reGap:
        return 0.05;
      case ExplorerMetric.cadence:
        return 6.0;
      case ExplorerMetric.stepLength:
        return 0.10;
      case ExplorerMetric.gct:
      case ExplorerMetric.flightTime:
        return 15.0;
      case ExplorerMetric.legStiffness:
      case ExplorerMetric.verticalOscillation:
      case ExplorerMetric.gctBalance:
        return 1.0;
      case ExplorerMetric.hipDrivePercent:
        return 100.0;
    }
  }
}

/// Sensor availability and validity count for one [ExplorerMetric].
class ExplorerTrackAvailability {
  final ExplorerMetric metric;
  final bool isAvailable;
  final bool missingElevation;
  final int validSampleCount;

  const ExplorerTrackAvailability({
    required this.metric,
    required this.isAvailable,
    required this.missingElevation,
    required this.validSampleCount,
  });

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ExplorerTrackAvailability &&
            other.metric == metric &&
            other.isAvailable == isAvailable &&
            other.missingElevation == missingElevation &&
            other.validSampleCount == validSampleCount);
  }

  @override
  int get hashCode =>
      Object.hash(metric, isAvailable, missingElevation, validSampleCount);
}

/// Zoom-invariant global Y-axis bounds for one series or unified `{pace, gap}`.
class ExplorerAxisBounds {
  final double min;
  final double max;
  final double range;
  final bool isInverted;
  final bool showSymmetryRef50;
  final bool showZeroRef;

  const ExplorerAxisBounds({
    required this.min,
    required this.max,
    required this.range,
    this.isInverted = false,
    this.showSymmetryRef50 = false,
    this.showZeroRef = false,
  });

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ExplorerAxisBounds &&
            other.min == min &&
            other.max == max &&
            other.range == range &&
            other.isInverted == isInverted &&
            other.showSymmetryRef50 == showSymmetryRef50 &&
            other.showZeroRef == showZeroRef);
  }

  @override
  int get hashCode => Object.hash(
        min,
        max,
        range,
        isInverted,
        showSymmetryRef50,
        showZeroRef,
      );
}

/// Resolved telemetry values and Y-axis bounds for one active Chart 1 trace.
class ExplorerResolvedSeries {
  final ExplorerMetric metric;
  final List<double?> values;
  final ExplorerAxisBounds bounds;

  const ExplorerResolvedSeries({
    required this.metric,
    required this.values,
    required this.bounds,
  });
}

/// Elevation backdrop framing with a `12.0 m` minimum span floor (§14.1.2 & §15.3).
class ExplorerElevationBackdropBounds {
  final bool hasValidElevation;
  final double minM;
  final double maxM;
  final double spanM;

  const ExplorerElevationBackdropBounds({
    required this.hasValidElevation,
    required this.minM,
    required this.maxM,
    required this.spanM,
  });

  const ExplorerElevationBackdropBounds.indoor()
      : hasValidElevation = false,
        minM = 0.0,
        maxM = 12.0,
        spanM = 12.0;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ExplorerElevationBackdropBounds &&
            other.hasValidElevation == hasValidElevation &&
            other.minM == minM &&
            other.maxM == maxM &&
            other.spanM == spanM);
  }

  @override
  int get hashCode => Object.hash(hasValidElevation, minM, maxM, spanM);
}

/// Precomputed immutable render snapshot consumed by `_ExplorerChartPainter`.
class ExplorerRenderPlan {
  final List<ExplorerMetric> activeTracks;
  final bool isUnifiedPaceGap;
  final ExplorerResolvedSeries? leftSeries;
  final ExplorerResolvedSeries? rightSeries;
  final ExplorerAxisBounds? leftAxisBounds;
  final ExplorerAxisBounds? rightAxisBounds;
  final ExplorerElevationBackdropBounds elevationBounds;

  const ExplorerRenderPlan({
    required this.activeTracks,
    required this.isUnifiedPaceGap,
    required this.leftSeries,
    required this.rightSeries,
    required this.leftAxisBounds,
    required this.rightAxisBounds,
    required this.elevationBounds,
  });
}
