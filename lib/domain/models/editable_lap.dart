import 'dart:math' as math;

import 'raw_fit_activity.dart';
import 'session_run_type.dart';

enum LapSource {
  fitOriginal,
  auto1Km,
  custom,
}

/// Universal 5-tier dual-criteria terrain slope classification (§19.3).
enum LapTerrainCategory {
  steepClimb,
  gentleClimb,
  flat,
  gentleDescent,
  steepDescent;

  bool get isClimb => this == steepClimb || this == gentleClimb;
  bool get isDescent => this == steepDescent || this == gentleDescent;
  bool get isFlat => this == flat;

  /// Pure-ASCII prefix for headless-safe CustomPainter / TextPainter canvases (§19.3).
  String get asciiPrefix {
    switch (this) {
      case LapTerrainCategory.steepClimb:
        return '++';
      case LapTerrainCategory.gentleClimb:
        return '+';
      case LapTerrainCategory.flat:
        return '=';
      case LapTerrainCategory.gentleDescent:
        return '-';
      case LapTerrainCategory.steepDescent:
        return '--';
    }
  }

  /// Convenience static forwarder to [classifyLapTerrainCategory].
  static LapTerrainCategory? classify({
    required double? avgGradePercent,
    required double distanceM,
    required bool hasValidElevationStream,
  }) =>
      classifyLapTerrainCategory(
        avgGradePercent: avgGradePercent,
        distanceM: distanceM,
        hasValidElevationStream: hasValidElevationStream,
      );
}

/// Evaluates the exact §19.3 5-tier dual-criteria terrain taxonomy using mean
/// grade (%) and sign-consistent net elevation displacement
/// `deltaZNetM = (avgGradePercent * distanceM) / 100.0`.
LapTerrainCategory? classifyLapTerrainCategory({
  required double? avgGradePercent,
  required double distanceM,
  required bool hasValidElevationStream,
}) {
  if (!hasValidElevationStream ||
      avgGradePercent == null ||
      !avgGradePercent.isFinite ||
      !distanceM.isFinite ||
      distanceM <= 0.0) {
    return null;
  }
  final deltaZNetM = (avgGradePercent * distanceM) / 100.0;
  if (avgGradePercent >= 3.0 && deltaZNetM >= 4.0) {
    return LapTerrainCategory.steepClimb;
  }
  if ((avgGradePercent >= 1.5 && deltaZNetM >= 4.0) ||
      (avgGradePercent >= 0.5 && deltaZNetM >= 10.0)) {
    return LapTerrainCategory.gentleClimb;
  }
  if (avgGradePercent <= -3.0 && deltaZNetM <= -4.0) {
    return LapTerrainCategory.steepDescent;
  }
  if ((avgGradePercent <= -1.5 && deltaZNetM <= -4.0) ||
      (avgGradePercent <= -0.5 && deltaZNetM <= -10.0)) {
    return LapTerrainCategory.gentleDescent;
  }
  return LapTerrainCategory.flat;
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
