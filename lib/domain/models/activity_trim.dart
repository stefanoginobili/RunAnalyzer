import 'dart:math' as math;

import '../services/signal_cleaner.dart';
import 'raw_fit_activity.dart';

enum TrimMode {
  untrimmed,
  autoExplicitFit,
  suggestedHeuristic,
  appliedHeuristic,
  manual,
}

enum TrimConfidence {
  high,
  medium,
  low,
}

enum TrimReason {
  none,
  explicitFitWorkout,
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

class ActivityTrimRange {
  final double startDistanceM;
  final double endDistanceM;
  final double rawTotalDistanceM;
  final double startElapsedSec;
  final double endElapsedSec;
  final double rawTotalElapsedSec;
  final double startActiveSec;
  final double endActiveSec;
  final double rawTotalActiveSec;

  const ActivityTrimRange({
    required this.startDistanceM,
    required this.endDistanceM,
    required this.rawTotalDistanceM,
    required this.startElapsedSec,
    required this.endElapsedSec,
    required this.rawTotalElapsedSec,
    required this.startActiveSec,
    required this.endActiveSec,
    required this.rawTotalActiveSec,
  });

  factory ActivityTrimRange.full({
    required double rawTotalDistanceM,
    required double rawTotalElapsedSec,
    required double rawTotalActiveSec,
  }) {
    return ActivityTrimRange(
      startDistanceM: 0.0,
      endDistanceM: rawTotalDistanceM,
      rawTotalDistanceM: rawTotalDistanceM,
      startElapsedSec: 0.0,
      endElapsedSec: rawTotalElapsedSec,
      rawTotalElapsedSec: rawTotalElapsedSec,
      startActiveSec: 0.0,
      endActiveSec: rawTotalActiveSec,
      rawTotalActiveSec: rawTotalActiveSec,
    );
  }

  double get trimmedDistanceM => math.max(0.0, endDistanceM - startDistanceM);
  double get trimmedElapsedSec => math.max(0.0, endElapsedSec - startElapsedSec);
  double get trimmedActiveSec => math.max(0.0, endActiveSec - startActiveSec);
  double get excludedStartDistanceM => math.max(0.0, startDistanceM);
  double get excludedEndDistanceM => math.max(0.0, rawTotalDistanceM - endDistanceM);
  double get excludedEndElapsedSec => math.max(0.0, rawTotalElapsedSec - endElapsedSec);
  double get coreFraction =>
      rawTotalDistanceM > 0.0 ? (trimmedDistanceM / rawTotalDistanceM).clamp(0.0, 1.0) : 1.0;

  bool get isTrimmed => excludedStartDistanceM > 1.0 || excludedEndDistanceM > 1.0;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ActivityTrimRange &&
        other.startDistanceM == startDistanceM &&
        other.endDistanceM == endDistanceM &&
        other.rawTotalDistanceM == rawTotalDistanceM &&
        other.startElapsedSec == startElapsedSec &&
        other.endElapsedSec == endElapsedSec &&
        other.rawTotalElapsedSec == rawTotalElapsedSec &&
        other.startActiveSec == startActiveSec &&
        other.endActiveSec == endActiveSec &&
        other.rawTotalActiveSec == rawTotalActiveSec;
  }

  @override
  int get hashCode => Object.hash(
        startDistanceM,
        endDistanceM,
        rawTotalDistanceM,
        startElapsedSec,
        endElapsedSec,
        rawTotalElapsedSec,
        startActiveSec,
        endActiveSec,
        rawTotalActiveSec,
      );
}

class TrimDetectionResult {
  final TrimMode recommendedInitialMode;
  final ActivityTrimRange? explicitFitRange;
  final ActivityTrimRange? heuristicRange;
  final TrimConfidence confidence;
  final TrimReason startReason;
  final TrimReason endReason;
  final String? workoutName;
  final WorkoutTargetModality workoutTargetModality;
  final bool hasExplicitWarmup;
  final bool hasExplicitCooldown;
  final bool hasHeuristicWarmup;
  final bool hasHeuristicCooldown;
  final bool antiFatigueGuardTriggered;
  final List<ResolvedRawLap> resolvedRawLaps;

  const TrimDetectionResult({
    this.recommendedInitialMode = TrimMode.untrimmed,
    this.explicitFitRange,
    this.heuristicRange,
    this.confidence = TrimConfidence.high,
    this.startReason = TrimReason.none,
    this.endReason = TrimReason.none,
    this.workoutName,
    this.workoutTargetModality = WorkoutTargetModality.none,
    this.hasExplicitWarmup = false,
    this.hasExplicitCooldown = false,
    this.hasHeuristicWarmup = false,
    this.hasHeuristicCooldown = false,
    this.antiFatigueGuardTriggered = false,
    this.resolvedRawLaps = const [],
  });

  bool get hasExplicitFitTrim => explicitFitRange != null;
  bool get hasHeuristicSuggestion => heuristicRange != null;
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

class PreparedRawActivity {
  final RawFitActivity rawActivity;
  final List<CleanedRecordData> fullCleanedRecords;
  final TrimDetectionResult trimDetection;
  final List<FullRunSparklinePoint> fullSparkline;
  final ActivityTrimRange fullRange;

  const PreparedRawActivity({
    required this.rawActivity,
    required this.fullCleanedRecords,
    required this.trimDetection,
    required this.fullSparkline,
    required this.fullRange,
  });
}
