import 'dart:math' as math;

import '../services/signal_cleaner.dart';
import 'editable_lap.dart';
import 'raw_fit_activity.dart';

/// Canonical 5-group phase taxonomy used for filtering and visual grouping.
enum PhaseFilterGroup {
  warmup,
  active,
  rest,
  cooldown,
  unstructured;

  static PhaseFilterGroup fromLapPhase(LapPhase phase) {
    switch (phase) {
      case LapPhase.warmup:
        return PhaseFilterGroup.warmup;
      case LapPhase.active:
        return PhaseFilterGroup.active;
      case LapPhase.rest:
      case LapPhase.recovery:
        return PhaseFilterGroup.rest;
      case LapPhase.cooldown:
        return PhaseFilterGroup.cooldown;
      case LapPhase.interval:
      case LapPhase.other:
      case LapPhase.unknown:
        return PhaseFilterGroup.unstructured;
    }
  }
}

/// Hybrid two-level lap inclusion state: primary phase filter + per-lap overrides.
class LapFilterState {
  final Set<PhaseFilterGroup> selectedPhases;
  final Map<int, bool> lapInclusionOverrides;

  const LapFilterState({
    this.selectedPhases = const {},
    this.lapInclusionOverrides = const {},
  });

  factory LapFilterState.immutable({
    Set<PhaseFilterGroup> selectedPhases = const {},
    Map<int, bool> lapInclusionOverrides = const {},
  }) {
    return LapFilterState(
      selectedPhases: Set<PhaseFilterGroup>.unmodifiable(selectedPhases),
      lapInclusionOverrides:
          Map<int, bool>.unmodifiable(lapInclusionOverrides),
    );
  }

  /// Single canonical inclusion predicate consumed by all domain and UI layers.
  bool isIncluded(EditableLap lap) {
    final override = lapInclusionOverrides[lap.lapIndex];
    if (override != null) return override;
    return selectedPhases.contains(PhaseFilterGroup.fromLapPhase(lap.phase));
  }

  bool hasOverride(int lapIndex) => lapInclusionOverrides.containsKey(lapIndex);

  LapFilterState copyWith({
    Set<PhaseFilterGroup>? selectedPhases,
    Map<int, bool>? lapInclusionOverrides,
  }) {
    return LapFilterState(
      selectedPhases: selectedPhases ?? this.selectedPhases,
      lapInclusionOverrides: lapInclusionOverrides ?? this.lapInclusionOverrides,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! LapFilterState) return false;
    if (selectedPhases.length != other.selectedPhases.length ||
        !selectedPhases.containsAll(other.selectedPhases)) {
      return false;
    }
    if (lapInclusionOverrides.length != other.lapInclusionOverrides.length) {
      return false;
    }
    for (final entry in lapInclusionOverrides.entries) {
      if (other.lapInclusionOverrides[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAllUnordered(selectedPhases),
        Object.hashAllUnordered(
          lapInclusionOverrides.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

/// Pre-computed per-phase telemetry summary for UI phase filter chips.
class PhaseGroupSummary {
  final PhaseFilterGroup group;
  final int totalLaps;
  final int includedLaps;
  final double totalDistanceM;
  final double includedDistanceM;
  final int activeSampleCount;

  const PhaseGroupSummary({
    required this.group,
    required this.totalLaps,
    required this.includedLaps,
    required this.totalDistanceM,
    required this.includedDistanceM,
    required this.activeSampleCount,
  });

  bool get isAllIncluded => totalLaps > 0 && includedLaps == totalLaps;
  bool get isPartiallyIncluded => includedLaps > 0 && includedLaps < totalLaps;
  bool get isNoneIncluded => includedLaps == 0;
  bool get hasActiveTelemetry => activeSampleCount > 0;
}

/// Metadata describing an excluded lap gap between two included blocks.
class ExclusionDiscontinuity {
  final int afterLapIndex;
  final int beforeLapIndex;
  final int skippedLapCount;
  final double skippedDistanceM;
  final double filteredDistanceM;
  final double filteredElapsedSec;
  final int precedingSegmentId;
  final int followingSegmentId;

  const ExclusionDiscontinuity({
    required this.afterLapIndex,
    required this.beforeLapIndex,
    required this.skippedLapCount,
    required this.skippedDistanceM,
    required this.filteredDistanceM,
    required this.filteredElapsedSec,
    required this.precedingSegmentId,
    required this.followingSegmentId,
  });
}

/// Maximal chronologically contiguous sequence of included laps.
class ContiguousBlock {
  final int segmentId;
  final List<EditableLap> laps;
  final double rawStartDistanceM;
  final double rawEndDistanceM;
  final double filteredStartDistanceM;
  final double filteredEndDistanceM;
  final double rawStartElapsedSec;
  final double rawEndElapsedSec;
  final double filteredStartElapsedSec;
  final double filteredEndElapsedSec;
  final double activeSec;
  final int startSampleIndex;
  final int endSampleIndex;

  const ContiguousBlock({
    required this.segmentId,
    required this.laps,
    required this.rawStartDistanceM,
    required this.rawEndDistanceM,
    required this.filteredStartDistanceM,
    required this.filteredEndDistanceM,
    required this.rawStartElapsedSec,
    required this.rawEndElapsedSec,
    required this.filteredStartElapsedSec,
    required this.filteredEndElapsedSec,
    required this.activeSec,
    required this.startSampleIndex,
    required this.endSampleIndex,
  });

  double get distanceM => math.max(0.0, rawEndDistanceM - rawStartDistanceM);
  double get elapsedSec => math.max(0.0, rawEndElapsedSec - rawStartElapsedSec);
}

/// Cleaned telemetry record paired with ownership and concatenated coordinates.
class SlicedRecordEntry {
  final CleanedRecordData record;
  final int lapIndex;
  final int segmentId;
  final double rawDistanceM;
  final double rawElapsedSec;
  final double filteredDistanceM;
  final double filteredElapsedSec;

  const SlicedRecordEntry({
    required this.record,
    required this.lapIndex,
    required this.segmentId,
    required this.rawDistanceM,
    required this.rawElapsedSec,
    required this.filteredDistanceM,
    required this.filteredElapsedSec,
  });
}

/// Non-contiguous activity slice produced from editableLaps + LapFilterState.
class FilteredActivitySlice {
  final List<EditableLap> fullEditableLaps;
  final List<EditableLap> includedLaps;
  final List<ContiguousBlock> blocks;
  final List<ExclusionDiscontinuity> discontinuities;
  final List<PhaseGroupSummary> phaseSummaries;
  final List<SlicedRecordEntry> records;
  final double filteredDistanceM;
  final double filteredElapsedSec;
  final double filteredActiveSec;
  final double rawTotalDistanceM;
  final double rawTotalElapsedSec;
  final double rawTotalActiveSec;
  final double preExcludedActiveSec;
  final bool hasExcludedLeadingWarmup;
  final double postExcludedDistanceM;

  const FilteredActivitySlice({
    required this.fullEditableLaps,
    required this.includedLaps,
    required this.blocks,
    required this.discontinuities,
    required this.phaseSummaries,
    required this.records,
    required this.filteredDistanceM,
    required this.filteredElapsedSec,
    required this.filteredActiveSec,
    required this.rawTotalDistanceM,
    required this.rawTotalElapsedSec,
    required this.rawTotalActiveSec,
    required this.preExcludedActiveSec,
    required this.hasExcludedLeadingWarmup,
    required this.postExcludedDistanceM,
  });

  bool get isFiltered => includedLaps.length < fullEditableLaps.length;
  int get excludedLapCount =>
      math.max(0, fullEditableLaps.length - includedLaps.length);
  double get excludedDistanceM =>
      math.max(0.0, rawTotalDistanceM - filteredDistanceM);
  double get analyzedFraction => rawTotalDistanceM > 0.0
      ? (filteredDistanceM / rawTotalDistanceM).clamp(0.0, 1.0)
      : 1.0;
}

enum FilterGuardrailReason {
  none,
  minOneActiveLapRequired,
  selectedPhaseHasNoActiveTelemetry,
}

class FilterMutationResult {
  final LapFilterState filterState;
  final bool accepted;
  final FilterGuardrailReason guardrailReason;

  const FilterMutationResult({
    required this.filterState,
    required this.accepted,
    this.guardrailReason = FilterGuardrailReason.none,
  });
}
