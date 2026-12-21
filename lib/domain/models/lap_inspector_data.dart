import 'editable_lap.dart';
import 'propulsion_analysis.dart';
import 'raw_fit_activity.dart';
import 'session_run_type.dart';

/// Full-run Stage 1B GPS track quality & outdoor/indoor classification summary.
class GpsTrackQuality {
  final bool hasValidGpsTrack;
  final int totalSampleCount;
  final int validGpsSampleCount;
  final int rejectedOrMissingCount;
  final int trackBreakCount;
  final double? minLatDeg;
  final double? maxLatDeg;
  final double? minLonDeg;
  final double? maxLonDeg;
  final double bboxDiagonalM;
  final double continuousTrackLengthM;

  const GpsTrackQuality({
    required this.hasValidGpsTrack,
    required this.totalSampleCount,
    required this.validGpsSampleCount,
    required this.rejectedOrMissingCount,
    required this.trackBreakCount,
    this.minLatDeg,
    this.maxLatDeg,
    this.minLonDeg,
    this.maxLonDeg,
    required this.bboxDiagonalM,
    required this.continuousTrackLengthM,
  });

  const GpsTrackQuality.empty()
      : hasValidGpsTrack = false,
        totalSampleCount = 0,
        validGpsSampleCount = 0,
        rejectedOrMissingCount = 0,
        trackBreakCount = 0,
        minLatDeg = null,
        maxLatDeg = null,
        minLonDeg = null,
        maxLonDeg = null,
        bboxDiagonalM = 0.0,
        continuousTrackLengthM = 0.0;
}

/// Supported Web Mercator XYZ basemap tile styles.
enum MapTileStyle {
  darkMatter,
  osm,
  topo;

  int get maxNativeZoom {
    switch (this) {
      case MapTileStyle.darkMatter:
      case MapTileStyle.osm:
        return 19;
      case MapTileStyle.topo:
        return 17;
    }
  }

  bool get isDarkBasemap => this == MapTileStyle.darkMatter;

  /// Whether production raster tiles are rendered through the client-side
  /// dark-mode color filter (used to theme standard OpenStreetMap tiles
  /// without requiring commercial third-party API keys).
  bool get usesDarkColorFilter => this == MapTileStyle.darkMatter;

  String get attributionText {
    switch (this) {
      case MapTileStyle.darkMatter:
      case MapTileStyle.osm:
        return '© OpenStreetMap contributors';
      case MapTileStyle.topo:
        return '© OpenStreetMap • © OpenTopoMap (CC-BY-SA)';
    }
  }

  String tileUrl(int z, int x, int y) {
    switch (this) {
      case MapTileStyle.darkMatter:
      case MapTileStyle.osm:
        return 'https://tile.openstreetmap.org/$z/$x/$y.png';
      case MapTileStyle.topo:
        const subdomains = ['a', 'b', 'c'];
        final s = subdomains[(x + y).abs() % subdomains.length];
        return 'https://$s.tile.opentopomap.org/$z/$x/$y.png';
    }
  }
}

/// Selected lap foreground polyline coloring semantics.
enum MapRouteColorMode {
  highlight,
  grade,
  pace,
}

/// Canonical 15 telemetry streams available for overlay onto the lap elevation
/// profile, ordered identically to `ExplorerMetric` (§20.1.1).
enum LapOverlayMetric {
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
  kLeg,
  verticalOscillation,
  gctBalance,
  hipDrivePercent;

  bool get isInvertedAxis =>
      this == LapOverlayMetric.pace || this == LapOverlayMetric.gap;

  /// Altitude-derived streams disabled on indoor / elevation-less workouts.
  bool get requiresElevation =>
      this == LapOverlayMetric.gap || this == LapOverlayMetric.grade;
}

/// Five Minetti-anchored physiological slope bands (§11.3.2).
enum GradeColorBand {
  steepDownhill,
  moderateDownhill,
  flat,
  moderateUphill,
  steepUphill,
}

/// Five Profile- & RunType-calibrated dynamic pace intensity bands (§11.3.3).
enum PaceColorBand {
  stopSlow,
  slowerThanTarget,
  onTarget,
  briskAboveTarget,
  fastSurge,
}

/// Geographic bounding box in WGS-84 decimal degrees.
class GeoBounds {
  final double minLatDeg;
  final double maxLatDeg;
  final double minLonDeg;
  final double maxLonDeg;
  final bool isEmpty;

  const GeoBounds({
    required this.minLatDeg,
    required this.maxLatDeg,
    required this.minLonDeg,
    required this.maxLonDeg,
  }) : isEmpty = false;

  const GeoBounds.empty()
      : minLatDeg = 0.0,
        maxLatDeg = 0.0,
        minLonDeg = 0.0,
        maxLonDeg = 0.0,
        isEmpty = true;

  double get centerLatDeg => 0.5 * (minLatDeg + maxLatDeg);
  double get centerLonDeg => 0.5 * (minLonDeg + maxLonDeg);
}

/// Cleaned geospatial vertex belonging to a lap route polyline.
class GpsVertex {
  final double latitudeDeg;
  final double longitudeDeg;
  final double rawElapsedSec;
  final double rawDistanceM;
  final double gradePercent;
  final double smoothed5sSpeedMs;
  final bool isGpsTrackBreak;
  final bool isRenderStitch;

  const GpsVertex({
    required this.latitudeDeg,
    required this.longitudeDeg,
    required this.rawElapsedSec,
    required this.rawDistanceM,
    required this.gradePercent,
    required this.smoothed5sSpeedMs,
    this.isGpsTrackBreak = false,
    this.isRenderStitch = false,
  });

  GpsVertex copyWith({
    double? latitudeDeg,
    double? longitudeDeg,
    double? rawElapsedSec,
    double? rawDistanceM,
    double? gradePercent,
    double? smoothed5sSpeedMs,
    bool? isGpsTrackBreak,
    bool? isRenderStitch,
  }) {
    return GpsVertex(
      latitudeDeg: latitudeDeg ?? this.latitudeDeg,
      longitudeDeg: longitudeDeg ?? this.longitudeDeg,
      rawElapsedSec: rawElapsedSec ?? this.rawElapsedSec,
      rawDistanceM: rawDistanceM ?? this.rawDistanceM,
      gradePercent: gradePercent ?? this.gradePercent,
      smoothed5sSpeedMs: smoothed5sSpeedMs ?? this.smoothed5sSpeedMs,
      isGpsTrackBreak: isGpsTrackBreak ?? this.isGpsTrackBreak,
      isRenderStitch: isRenderStitch ?? this.isRenderStitch,
    );
  }
}

/// Distance-spaced forward-bearing chevron marker along the selected lap.
class DirectionalChevron {
  final double latitudeDeg;
  final double longitudeDeg;
  final double bearingRad;

  const DirectionalChevron({
    required this.latitudeDeg,
    required this.longitudeDeg,
    required this.bearingRad,
  });
}

/// Partitioned, optionally RDP-simplified polyline data for one EditableLap.
class LapRoutePolyline {
  final int lapIndex;
  final LapPhase lapPhase;
  final bool isIncluded;
  final bool isSelected;
  final int rawVertexCount;
  final int renderedVertexCount;
  final bool wasSimplified;
  final List<List<GpsVertex>> subSegments;
  final List<DirectionalChevron> chevrons;
  final GpsVertex? startPin;
  final GpsVertex? endPin;
  final bool isClosedLoopOverlap;
  final double endBackwardTangentRad;

  const LapRoutePolyline({
    required this.lapIndex,
    required this.lapPhase,
    required this.isIncluded,
    required this.isSelected,
    required this.rawVertexCount,
    required this.renderedVertexCount,
    required this.wasSimplified,
    required this.subSegments,
    this.chevrons = const [],
    this.startPin,
    this.endPin,
    this.isClosedLoopOverlap = false,
    this.endBackwardTangentRad = 0.0,
  });

  bool get hasGpsGeometry =>
      subSegments.any((seg) => seg.isNotEmpty) &&
      startPin != null &&
      endPin != null;
}

/// Deterministic terrain & summary KPI snapshot for one EditableLap.
class LapTerrainSummary {
  final int lapIndex;
  final LapPhase lapPhase;
  final double rawStartDistanceM;
  final double rawEndDistanceM;
  final double distanceM;
  final double durationSec;
  final double avgPaceSecPerKm;
  final double avgGapPaceSecPerKm;
  final double? avgHeartRateBpm;
  final double elevationGainM;
  final double elevationLossM;
  final double netElevationChangeM;
  final double avgGradePercent;
  final double maxUphillGradePercent;
  final double maxDownhillGradePercent;
  final double minAltitudeM;
  final double maxAltitudeM;
  final double elevationAxisMinM;
  final double elevationAxisMaxM;
  final double elevationPlotSpanM;
  final LapTerrainCategory? terrainCategory;
  final PropulsionEstimate? propulsion;

  const LapTerrainSummary({
    required this.lapIndex,
    required this.lapPhase,
    required this.rawStartDistanceM,
    required this.rawEndDistanceM,
    required this.distanceM,
    required this.durationSec,
    required this.avgPaceSecPerKm,
    required this.avgGapPaceSecPerKm,
    this.avgHeartRateBpm,
    required this.elevationGainM,
    required this.elevationLossM,
    required this.netElevationChangeM,
    required this.avgGradePercent,
    required this.maxUphillGradePercent,
    required this.maxDownhillGradePercent,
    required this.minAltitudeM,
    required this.maxAltitudeM,
    required this.elevationAxisMinM,
    required this.elevationAxisMaxM,
    required this.elevationPlotSpanM,
    this.terrainCategory,
    this.propulsion,
  });
}

/// Single 1 Hz sample inside the inspected lap with lap-clamped light smoothing.
class LapProfileSample {
  final int indexInLap;
  final double lapDistanceM;
  final double rawDistanceM;
  final double rawElapsedSec;
  final double altitudeM;
  final double gradePercent;
  final double? latitudeDeg;
  final double? longitudeDeg;
  final bool isGpsValid;
  final bool isGpsTrackBreak;
  final bool isRunningActive;
  final double? smoothed5sSpeedMs;
  final double? smoothed5sPaceSecPerKm;
  final double? smoothed5sGapPaceSecPerKm;
  final double? smoothed3sHeartRateBpm;
  final double? smoothed5sEfGap;
  final double? smoothed5sPowerWatts;
  final double? smoothed5sReGap;
  final double? smoothed5sCadenceSpm;
  final double? smoothed5sStepLengthM;
  final double? smoothed5sStanceTimeMs;
  final double? smoothed5sFlightTimeMs;
  final double? smoothed5sLegStiffnessKNm;
  final double? smoothed5sVerticalOscillationCm;
  final double? smoothed5sStanceTimeBalancePercent; // % Left
  final double? smoothed30sHipDrivePercent;

  const LapProfileSample({
    required this.indexInLap,
    required this.lapDistanceM,
    required this.rawDistanceM,
    required this.rawElapsedSec,
    required this.altitudeM,
    required this.gradePercent,
    this.latitudeDeg,
    this.longitudeDeg,
    required this.isGpsValid,
    required this.isGpsTrackBreak,
    required this.isRunningActive,
    this.smoothed5sSpeedMs,
    this.smoothed5sPaceSecPerKm,
    this.smoothed5sGapPaceSecPerKm,
    this.smoothed3sHeartRateBpm,
    this.smoothed5sEfGap,
    this.smoothed5sPowerWatts,
    this.smoothed5sReGap,
    this.smoothed5sCadenceSpm,
    this.smoothed5sStepLengthM,
    this.smoothed5sStanceTimeMs,
    this.smoothed5sFlightTimeMs,
    this.smoothed5sLegStiffnessKNm,
    this.smoothed5sVerticalOscillationCm,
    this.smoothed5sStanceTimeBalancePercent,
    this.smoothed30sHipDrivePercent,
  });

  double? valueForMetric(LapOverlayMetric metric) {
    switch (metric) {
      case LapOverlayMetric.pace:
        return smoothed5sPaceSecPerKm;
      case LapOverlayMetric.gap:
        return smoothed5sGapPaceSecPerKm;
      case LapOverlayMetric.grade:
        return gradePercent;
      case LapOverlayMetric.heartRate:
        return smoothed3sHeartRateBpm;
      case LapOverlayMetric.efGap:
        return smoothed5sEfGap;
      case LapOverlayMetric.power:
        return smoothed5sPowerWatts;
      case LapOverlayMetric.reGap:
        return smoothed5sReGap;
      case LapOverlayMetric.cadence:
        return smoothed5sCadenceSpm;
      case LapOverlayMetric.stepLength:
        return smoothed5sStepLengthM;
      case LapOverlayMetric.gct:
        return smoothed5sStanceTimeMs;
      case LapOverlayMetric.flightTime:
        return smoothed5sFlightTimeMs;
      case LapOverlayMetric.kLeg:
        return smoothed5sLegStiffnessKNm;
      case LapOverlayMetric.verticalOscillation:
        return smoothed5sVerticalOscillationCm;
      case LapOverlayMetric.gctBalance:
        return smoothed5sStanceTimeBalancePercent;
      case LapOverlayMetric.hipDrivePercent:
        return smoothed30sHipDrivePercent;
    }
  }
}

/// Bounds, sensor availability, and axis orientation metadata for one overlay stream.
class LapOverlayStreamStats {
  final LapOverlayMetric metric;
  final bool isAvailable;
  final int validCount;
  final bool isInvertedAxis;
  final double dataMin;
  final double dataMax;
  final double axisMin;
  final double axisMax;

  const LapOverlayStreamStats({
    required this.metric,
    required this.isAvailable,
    required this.validCount,
    required this.isInvertedAxis,
    required this.dataMin,
    required this.dataMax,
    required this.axisMin,
    required this.axisMax,
  });
}

/// Dynamic Profile- & SessionRunType-calibrated target pace bracket in sec/km.
class PaceColorTargetBracket {
  final SessionRunType runType;
  final double thresholdPaceSecPerKm;
  final double fastTargetPaceSecPerKm;
  final double slowTargetPaceSecPerKm;

  const PaceColorTargetBracket({
    required this.runType,
    required this.thresholdPaceSecPerKm,
    required this.fastTargetPaceSecPerKm,
    required this.slowTargetPaceSecPerKm,
  });
}

/// Result of O(log N_k) chart-to-map scrub lookup at a normalized lap fraction.
class LapScrubSnapshot {
  final double normalizedFraction;
  final double lapDistanceM;
  final double rawDistanceM;
  final double rawElapsedSec;
  final LapProfileSample nearestSample;
  final bool hasBeacon;
  final double? beaconLatDeg;
  final double? beaconLonDeg;

  const LapScrubSnapshot({
    required this.normalizedFraction,
    required this.lapDistanceM,
    required this.rawDistanceM,
    required this.rawElapsedSec,
    required this.nearestSample,
    required this.hasBeacon,
    this.beaconLatDeg,
    this.beaconLonDeg,
  });
}

/// Immutable per-lap snapshot consumed by the Map & Elevation Inspector UI.
class LapInspectorData {
  final int lapIndex;
  final int includedLapPosition;
  final int includedLapCount;
  final bool hasPreviousIncludedLap;
  final bool hasNextIncludedLap;
  final bool hasValidGpsTrack;
  final bool hasLapValidGps;
  final GpsTrackQuality gpsTrackQuality;
  final LapTerrainSummary terrain;
  final List<LapProfileSample> profileSamples;
  final Map<LapOverlayMetric, LapOverlayStreamStats> overlayStats;
  final PaceColorTargetBracket paceTargetBracket;
  final LapRoutePolyline selectedLapPolyline;
  final List<LapRoutePolyline> includedContextPolylines;
  final List<LapRoutePolyline> excludedContextPolylines;
  final GeoBounds selectedLapBounds;
  final GeoBounds fullRunBounds;
  final int totalRawBackgroundVertices;
  final int totalRenderedBackgroundVertices;
  final bool backgroundRdpApplied;
  final RunTypeMode runTypeMode;
  final SessionRunType? autoDetectedRunType;
  final bool isRunTypeManualOverride;

  const LapInspectorData({
    required this.lapIndex,
    required this.includedLapPosition,
    required this.includedLapCount,
    required this.hasPreviousIncludedLap,
    required this.hasNextIncludedLap,
    required this.hasValidGpsTrack,
    required this.hasLapValidGps,
    required this.gpsTrackQuality,
    required this.terrain,
    required this.profileSamples,
    required this.overlayStats,
    required this.paceTargetBracket,
    required this.selectedLapPolyline,
    required this.includedContextPolylines,
    required this.excludedContextPolylines,
    required this.selectedLapBounds,
    required this.fullRunBounds,
    required this.totalRawBackgroundVertices,
    required this.totalRenderedBackgroundVertices,
    required this.backgroundRdpApplied,
    this.runTypeMode = RunTypeMode.singleSession,
    this.autoDetectedRunType,
    this.isRunTypeManualOverride = false,
  });
}
