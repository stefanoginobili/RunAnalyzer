import 'dart:math' as math;

import 'raw_fit_activity.dart';

enum LapSource {
  fitOriginal,
  auto1Km,
  custom,
}

class EditableLap {
  final int lapIndex;
  final double startDistanceM;
  final double endDistanceM;
  final LapPhase phase;
  final bool isPhaseManuallyEdited;

  const EditableLap({
    required this.lapIndex,
    required this.startDistanceM,
    required this.endDistanceM,
    this.phase = LapPhase.unknown,
    this.isPhaseManuallyEdited = false,
  });

  double get distanceM => math.max(0.0, endDistanceM - startDistanceM);

  EditableLap copyWith({
    int? lapIndex,
    double? startDistanceM,
    double? endDistanceM,
    LapPhase? phase,
    bool? isPhaseManuallyEdited,
  }) {
    return EditableLap(
      lapIndex: lapIndex ?? this.lapIndex,
      startDistanceM: startDistanceM ?? this.startDistanceM,
      endDistanceM: endDistanceM ?? this.endDistanceM,
      phase: phase ?? this.phase,
      isPhaseManuallyEdited: isPhaseManuallyEdited ?? this.isPhaseManuallyEdited,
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
        other.isPhaseManuallyEdited == isPhaseManuallyEdited;
  }

  @override
  int get hashCode => Object.hash(
        lapIndex,
        startDistanceM,
        endDistanceM,
        phase,
        isPhaseManuallyEdited,
      );
}
