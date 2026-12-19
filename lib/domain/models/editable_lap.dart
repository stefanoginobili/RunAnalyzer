import 'dart:math' as math;

import 'raw_fit_activity.dart';
import 'session_run_type.dart';

enum LapSource {
  fitOriginal,
  auto1Km,
  custom,
}

/// Dynamic macro-terrain slope classification evaluated from mean lap grade (%).
enum LapTerrainCategory {
  climb,
  flat,
  descent;

  static const double climbThresholdPercent = 1.5;
  static const double descentThresholdPercent = -1.5;

  /// Dynamically classifies a lap from its mean grade (%) when a valid
  /// elevation stream exists; returns `null` on indoor/altitude-less runs.
  static LapTerrainCategory? fromAvgGradePercent(
    double? avgGradePercent, {
    required bool hasValidElevationStream,
  }) {
    if (!hasValidElevationStream ||
        avgGradePercent == null ||
        !avgGradePercent.isFinite) {
      return null;
    }
    if (avgGradePercent >= climbThresholdPercent) {
      return LapTerrainCategory.climb;
    }
    if (avgGradePercent <= descentThresholdPercent) {
      return LapTerrainCategory.descent;
    }
    return LapTerrainCategory.flat;
  }
}

class EditableLap {
  final int lapIndex;
  final double startDistanceM;
  final double endDistanceM;
  final LapPhase phase;
  final bool isPhaseManuallyEdited;
  final SessionRunType? manualRunType;

  const EditableLap({
    required this.lapIndex,
    required this.startDistanceM,
    required this.endDistanceM,
    this.phase = LapPhase.unknown,
    this.isPhaseManuallyEdited = false,
    this.manualRunType,
  });

  double get distanceM => math.max(0.0, endDistanceM - startDistanceM);

  EditableLap copyWith({
    int? lapIndex,
    double? startDistanceM,
    double? endDistanceM,
    LapPhase? phase,
    bool? isPhaseManuallyEdited,
    SessionRunType? manualRunType,
    bool clearManualRunType = false,
  }) {
    return EditableLap(
      lapIndex: lapIndex ?? this.lapIndex,
      startDistanceM: startDistanceM ?? this.startDistanceM,
      endDistanceM: endDistanceM ?? this.endDistanceM,
      phase: phase ?? this.phase,
      isPhaseManuallyEdited:
          isPhaseManuallyEdited ?? this.isPhaseManuallyEdited,
      manualRunType:
          clearManualRunType ? null : (manualRunType ?? this.manualRunType),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EditableLap &&
        other.lapIndex == lapIndex &&
        other.startDistanceM == startDistanceM &&
        other.endDistanceM == endDistanceM &&
        other.phase == phase &&
        other.isPhaseManuallyEdited == isPhaseManuallyEdited &&
        other.manualRunType == manualRunType;
  }

  @override
  int get hashCode => Object.hash(
        lapIndex,
        startDistanceM,
        endDistanceM,
        phase,
        isPhaseManuallyEdited,
        manualRunType,
      );
}
