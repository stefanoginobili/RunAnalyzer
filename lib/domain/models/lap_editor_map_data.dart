import 'lap_inspector_data.dart';
import 'raw_fit_activity.dart';

/// Interior lap boundary GPS marker inside the Full-Run Lap Editor Map.
class LapEditorBoundaryPin {
  final int markerIndex;
  final int leftLapIndex;
  final int rightLapIndex;
  final double distanceM;
  final double latDeg;
  final double lonDeg;

  const LapEditorBoundaryPin({
    required this.markerIndex,
    required this.leftLapIndex,
    required this.rightLapIndex,
    required this.distanceM,
    required this.latDeg,
    required this.lonDeg,
  });
}

/// Draft phase-colored polyline segment for a single [EditableLap].
class LapEditorPhaseSegment {
  final int lapIndex;
  final LapPhase phase;
  final bool isIncluded;
  final List<List<GpsVertex>> subSegments;

  const LapEditorPhaseSegment({
    required this.lapIndex,
    required this.phase,
    required this.isIncluded,
    required this.subSegments,
  });
}

/// Lightweight full-run GPS map snapshot synchronized with the modal's local draft.
class LapEditorMapSnapshot {
  final bool hasValidGpsTrack;
  final GeoBounds fullRunBounds;
  final List<LapEditorPhaseSegment> segments;
  final GpsVertex? startPin;
  final GpsVertex? endPin;
  final List<LapEditorBoundaryPin> interiorBoundaryPins;
  final bool rdpApplied;
  final int totalRawVertices;
  final int totalRenderedVertices;

  const LapEditorMapSnapshot({
    required this.hasValidGpsTrack,
    required this.fullRunBounds,
    required this.segments,
    this.startPin,
    this.endPin,
    required this.interiorBoundaryPins,
    required this.rdpApplied,
    required this.totalRawVertices,
    required this.totalRenderedVertices,
  });

  const LapEditorMapSnapshot.empty()
      : hasValidGpsTrack = false,
        fullRunBounds = const GeoBounds.empty(),
        segments = const [],
        startPin = null,
        endPin = null,
        interiorBoundaryPins = const [],
        rdpApplied = false,
        totalRawVertices = 0,
        totalRenderedVertices = 0;
}

/// Interpolated 60 FPS cursor telemetry & GPS beacon resolution for the editor modal.
class LapEditorCursorTelemetry {
  final double distanceM;
  final double elapsedSec;
  final int lapIndex;
  final LapPhase lapPhase;
  final bool isIncluded;
  final double? altitudeM;
  final double? gradePercent;
  final double? smoothed5sPaceSecPerKm;
  final double? smoothed5sGapSecPerKm;
  final double? heartRateBpm;
  final bool hasBeacon;
  final double? beaconLatDeg;
  final double? beaconLonDeg;

  const LapEditorCursorTelemetry({
    required this.distanceM,
    required this.elapsedSec,
    required this.lapIndex,
    required this.lapPhase,
    required this.isIncluded,
    this.altitudeM,
    this.gradePercent,
    this.smoothed5sPaceSecPerKm,
    this.smoothed5sGapSecPerKm,
    this.heartRateBpm,
    required this.hasBeacon,
    this.beaconLatDeg,
    this.beaconLonDeg,
  });
}
