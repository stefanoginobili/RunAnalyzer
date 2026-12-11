import 'dart:math' as math;

import '../services/lap_editor_service.dart';
import '../services/signal_cleaner.dart';
import 'detected_hardware.dart';
import 'lap_inspector_data.dart';
import 'raw_fit_activity.dart';

enum HeuristicConfidence {
  high,
  medium,
  low,
}

enum HeuristicSignalReason {
  none,
  coupledPaceAndHr,
  paceGuided,
  hrGuided,
  kinematicFallback,
}

class ResolvedRawLap {
  final RawLap rawLap;
  final int originalLapIndex;
  final double rawStartDistanceM;
  final double rawEndDistanceM;
  final double rawStartElapsedSec;
  final double rawEndElapsedSec;
  final LapPhase resolvedPhase;

  const ResolvedRawLap({
    required this.rawLap,
    required this.originalLapIndex,
    required this.rawStartDistanceM,
    required this.rawEndDistanceM,
    required this.rawStartElapsedSec,
    required this.rawEndElapsedSec,
    required this.resolvedPhase,
  });

  double get rawDistanceM => math.max(0.0, rawEndDistanceM - rawStartDistanceM);
  double get rawDurationSec => math.max(0.0, rawEndElapsedSec - rawStartElapsedSec);
}

class FullRunSparklinePoint {
  final double distanceM;
  final double elapsedSec;
  final double activeSec;
  final double gapSpeedMs;
  final double? heartRateBpm;

  const FullRunSparklinePoint({
    required this.distanceM,
    required this.elapsedSec,
    required this.activeSec,
    required this.gapSpeedMs,
    this.heartRateBpm,
  });
}

class HeuristicPhaseSuggestion {
  final double? suggestedWarmupEndDistanceM;
  final double? suggestedCooldownStartDistanceM;
  final double rawTotalDistanceM;
  final double rawTotalElapsedSec;
  final double rawTotalActiveSec;
  final double warmupActiveSec;
  final double cooldownActiveSec;
  final HeuristicConfidence confidence;
  final HeuristicSignalReason startReason;
  final HeuristicSignalReason endReason;
  final String? workoutName;
  final WorkoutTargetModality workoutTargetModality;
  final bool hasSuggestedWarmup;
  final bool hasSuggestedCooldown;
  final bool antiFatigueGuardTriggered;
  final List<ResolvedRawLap> resolvedRawLaps;

  const HeuristicPhaseSuggestion({
    this.suggestedWarmupEndDistanceM,
    this.suggestedCooldownStartDistanceM,
    this.rawTotalDistanceM = 0.0,
    this.rawTotalElapsedSec = 0.0,
    this.rawTotalActiveSec = 0.0,
    this.warmupActiveSec = 0.0,
    this.cooldownActiveSec = 0.0,
    this.confidence = HeuristicConfidence.high,
    this.startReason = HeuristicSignalReason.none,
    this.endReason = HeuristicSignalReason.none,
    this.workoutName,
    this.workoutTargetModality = WorkoutTargetModality.none,
    this.hasSuggestedWarmup = false,
    this.hasSuggestedCooldown = false,
    this.antiFatigueGuardTriggered = false,
    this.resolvedRawLaps = const [],
  });

  bool get hasSuggestion => hasSuggestedWarmup || hasSuggestedCooldown;

  double get suggestedWarmupDistanceM =>
      hasSuggestedWarmup ? (suggestedWarmupEndDistanceM ?? 0.0) : 0.0;

  double get suggestedCooldownDistanceM =>
      hasSuggestedCooldown && suggestedCooldownStartDistanceM != null
          ? math.max(0.0, rawTotalDistanceM - suggestedCooldownStartDistanceM!)
          : 0.0;
}

class PreparedRawActivity {
  final RawFitActivity rawActivity;
  final List<CleanedRecordData> fullCleanedRecords;
  final HeuristicPhaseSuggestion heuristicSuggestion;
  final List<FullRunSparklinePoint> fullSparkline;
  final double rawTotalDistanceM;
  final double rawTotalElapsedSec;
  final double rawTotalActiveSec;
  final GpsTrackQuality gpsTrackQuality;
  final DetectedHardwareProfile detectedHardware;

  const PreparedRawActivity({
    required this.rawActivity,
    required this.fullCleanedRecords,
    required this.heuristicSuggestion,
    required this.fullSparkline,
    required this.rawTotalDistanceM,
    required this.rawTotalElapsedSec,
    required this.rawTotalActiveSec,
    this.gpsTrackQuality = const GpsTrackQuality.empty(),
    this.detectedHardware = const DetectedHardwareProfile.empty(),
  });

  List<ResolvedRawLap> get resolvedRawLaps => heuristicSuggestion.resolvedRawLaps;

  /// Returns interpolated cumulative elapsed seconds at raw [distanceM].
  double interpolateElapsedSecAtDistance(double distanceM) {
    return LapEditorService.interpolateElapsedSecAtDistance(
      fullCleanedRecords,
      distanceM,
    );
  }

  /// Returns interpolated raw distance (m) at cumulative [elapsedSec].
  double interpolateDistanceAtElapsedSec(double elapsedSec) {
    return LapEditorService.interpolateDistanceAtElapsedSec(
      fullCleanedRecords,
      elapsedSec,
    );
  }
}
