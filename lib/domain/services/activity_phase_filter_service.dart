import 'dart:math' as math;

import '../models/editable_lap.dart';
import '../models/lap_filter_state.dart';
import '../models/raw_fit_activity.dart';
import 'heuristic_warmup_detector.dart';
import 'signal_cleaner.dart';

/// Pure-Dart phase filtering, guardrail validation, override coupling,
/// and O(N + K) half-open non-contiguous activity slicing engine.
class ActivityPhaseFilterService {
  const ActivityPhaseFilterService();

  /// Assigns each cleaned record to at most one EditableLap in O(N + K) using
  /// half-open [start, end) ownership (closed on the final lap K).
  List<int> assignRecordsToLaps(
    List<EditableLap> editableLaps,
    List<CleanedRecordData> fullCleaned,
  ) {
    final n = fullCleaned.length;
    if (n == 0 || editableLaps.isEmpty) {
      return List<int>.filled(n, 0);
    }

    final dists = HeuristicWarmupDetector.computeMonotonicDistances(fullCleaned);
    final owners = List<int>.filled(n, 0);
    final kCount = editableLaps.length;
    final firstStart = editableLaps.first.startDistanceM - 1e-6;
    final lastEnd = editableLaps.last.endDistanceM + 1e-6;

    int lapCursor = 0;
    for (int i = 0; i < n; i++) {
      final d = dists[i];
      if (d < firstStart || d > lastEnd) {
        continue;
      }
      while (lapCursor < kCount - 1 &&
          d >= editableLaps[lapCursor].endDistanceM) {
        lapCursor++;
      }
      if (lapCursor == kCount - 1) {
        if (d >= editableLaps[lapCursor].startDistanceM - 1e-6 &&
            d <= editableLaps[lapCursor].endDistanceM + 1e-6) {
          owners[i] = editableLaps[lapCursor].lapIndex;
        }
      } else if (d >= editableLaps[lapCursor].startDistanceM - 1e-6 &&
          d < editableLaps[lapCursor].endDistanceM) {
        owners[i] = editableLaps[lapCursor].lapIndex;
      }
    }
    return owners;
  }

  /// Evaluates Rules D1 / D2 / D3 (§10.1.3) deterministically.
  LapFilterState defaultSelectedPhases({
    required List<EditableLap> editableLaps,
    required List<CleanedRecordData> fullCleaned,
  }) {
    if (editableLaps.isEmpty) {
      return const LapFilterState();
    }

    final owners = assignRecordsToLaps(editableLaps, fullCleaned);
    final lapGroupByIndex = <int, PhaseFilterGroup>{
      for (final lap in editableLaps)
        lap.lapIndex: PhaseFilterGroup.fromLapPhase(lap.phase),
    };

    final totalLapsByGroup = <PhaseFilterGroup, int>{};
    final totalDistByGroup = <PhaseFilterGroup, double>{};
    final activeSamplesByGroup = <PhaseFilterGroup, int>{};
    final activeSecByGroup = <PhaseFilterGroup, double>{};

    double rawTotalDist = 0.0;
    for (final lap in editableLaps) {
      final g = PhaseFilterGroup.fromLapPhase(lap.phase);
      totalLapsByGroup[g] = (totalLapsByGroup[g] ?? 0) + 1;
      totalDistByGroup[g] = (totalDistByGroup[g] ?? 0.0) + lap.distanceM;
      rawTotalDist += lap.distanceM;
    }

    for (int i = 0; i < fullCleaned.length; i++) {
      final lapIdx = owners[i];
      if (lapIdx <= 0) continue;
      final r = fullCleaned[i];
      if (!r.isRunningActive) continue;
      final g = lapGroupByIndex[lapIdx];
      if (g == null) continue;
      final dt = i > 0
          ? (r.elapsedSec - fullCleaned[i - 1].elapsedSec).clamp(0.0, 5.0)
          : 1.0;
      activeSamplesByGroup[g] = (activeSamplesByGroup[g] ?? 0) + 1;
      activeSecByGroup[g] = (activeSecByGroup[g] ?? 0.0) + dt;
    }

    final presentGroups = <PhaseFilterGroup>[
      for (final g in PhaseFilterGroup.values)
        if ((totalLapsByGroup[g] ?? 0) > 0) g,
    ];
    final nonEmptyGroups = <PhaseFilterGroup>[
      for (final g in presentGroups)
        if ((activeSamplesByGroup[g] ?? 0) >= 1) g,
    ];

    // Rule D1: Structured Workout (Active Present & Qualifying)
    if (nonEmptyGroups.contains(PhaseFilterGroup.active)) {
      final dActive = totalDistByGroup[PhaseFilterGroup.active] ?? 0.0;
      final tActive = activeSecByGroup[PhaseFilterGroup.active] ?? 0.0;
      final qualifies = nonEmptyGroups.length == 1 ||
          (dActive >= math.max(400.0, 0.15 * rawTotalDist) &&
              tActive >= 120.0);
      if (qualifies) {
        return const LapFilterState(selectedPhases: {PhaseFilterGroup.active});
      }
    }

    // Rule D2: Semi-Structured Run (Unstructured Core with Warm-Up / Cool-Down)
    final hasWuOrCd = presentGroups.contains(PhaseFilterGroup.warmup) ||
        presentGroups.contains(PhaseFilterGroup.cooldown);
    if (nonEmptyGroups.contains(PhaseFilterGroup.unstructured) && hasWuOrCd) {
      final dUnstr = totalDistByGroup[PhaseFilterGroup.unstructured] ?? 0.0;
      final tUnstr = activeSecByGroup[PhaseFilterGroup.unstructured] ?? 0.0;
      if (dUnstr >= math.max(400.0, 0.15 * rawTotalDist) && tUnstr >= 120.0) {
        return const LapFilterState(
          selectedPhases: {PhaseFilterGroup.unstructured},
        );
      }
    }

    // Rule D3: Pure Unstructured / Fallback
    final selected = nonEmptyGroups.isNotEmpty ? nonEmptyGroups : presentGroups;
    return LapFilterState(selectedPhases: selected.toSet());
  }

  /// Computes Present-Only PhaseGroupSummary chips in canonical order.
  List<PhaseGroupSummary> computePhaseSummaries({
    required List<EditableLap> editableLaps,
    required LapFilterState filterState,
    required List<CleanedRecordData> fullCleaned,
    List<int>? precomputedOwners,
  }) {
    if (editableLaps.isEmpty) return const [];

    final owners =
        precomputedOwners ?? assignRecordsToLaps(editableLaps, fullCleaned);
    final activeCountByLap = <int, int>{};
    for (int i = 0; i < fullCleaned.length; i++) {
      final lapIdx = owners[i];
      if (lapIdx > 0 && fullCleaned[i].isRunningActive) {
        activeCountByLap[lapIdx] = (activeCountByLap[lapIdx] ?? 0) + 1;
      }
    }

    final totalLaps = <PhaseFilterGroup, int>{};
    final includedLaps = <PhaseFilterGroup, int>{};
    final totalDist = <PhaseFilterGroup, double>{};
    final includedDist = <PhaseFilterGroup, double>{};
    final activeSamples = <PhaseFilterGroup, int>{};

    for (final lap in editableLaps) {
      final g = PhaseFilterGroup.fromLapPhase(lap.phase);
      final inc = filterState.isIncluded(lap);
      totalLaps[g] = (totalLaps[g] ?? 0) + 1;
      totalDist[g] = (totalDist[g] ?? 0.0) + lap.distanceM;
      activeSamples[g] =
          (activeSamples[g] ?? 0) + (activeCountByLap[lap.lapIndex] ?? 0);
      if (inc) {
        includedLaps[g] = (includedLaps[g] ?? 0) + 1;
        includedDist[g] = (includedDist[g] ?? 0.0) + lap.distanceM;
      }
    }

    return [
      for (final g in PhaseFilterGroup.values)
        if ((totalLaps[g] ?? 0) > 0)
          PhaseGroupSummary(
            group: g,
            totalLaps: totalLaps[g]!,
            includedLaps: includedLaps[g] ?? 0,
            totalDistanceM: totalDist[g] ?? 0.0,
            includedDistanceM: includedDist[g] ?? 0.0,
            activeSampleCount: activeSamples[g] ?? 0,
          ),
    ];
  }

  /// Tri-state phase chip click semantics (§10.3 & §10.8.1).
  FilterMutationResult togglePhaseGroup({
    required LapFilterState current,
    required PhaseFilterGroup group,
    required List<EditableLap> editableLaps,
    required List<CleanedRecordData> fullCleaned,
  }) {
    final groupLaps = editableLaps
        .where((l) => PhaseFilterGroup.fromLapPhase(l.phase) == group)
        .toList();
    if (groupLaps.isEmpty) {
      return FilterMutationResult(filterState: current, accepted: true);
    }

    final groupLapIndices = {for (final l in groupLaps) l.lapIndex};
    final allCurrentlyIncluded = groupLaps.every(current.isIncluded);

    final nextOverrides = Map<int, bool>.from(current.lapInclusionOverrides)
      ..removeWhere((lapIdx, _) => groupLapIndices.contains(lapIdx));
    final nextSelected = Set<PhaseFilterGroup>.from(current.selectedPhases);

    if (allCurrentlyIncluded) {
      nextSelected.remove(group);
    } else {
      nextSelected.add(group);
    }

    final candidate = LapFilterState(
      selectedPhases: nextSelected,
      lapInclusionOverrides: nextOverrides,
    );
    final guardrail = _validateFilterState(
      candidate: candidate,
      editableLaps: editableLaps,
      fullCleaned: fullCleaned,
    );
    if (guardrail != FilterGuardrailReason.none) {
      return FilterMutationResult(
        filterState: current,
        accepted: false,
        guardrailReason: guardrail,
      );
    }
    return FilterMutationResult(filterState: candidate, accepted: true);
  }

  /// Hybrid per-lap inclusion override toggle (§10.3 & §10.8.1).
  FilterMutationResult toggleLapOverride({
    required LapFilterState current,
    required int lapIndex,
    required List<EditableLap> editableLaps,
    required List<CleanedRecordData> fullCleaned,
    bool? forceInclude,
  }) {
    EditableLap? targetLap;
    for (final lap in editableLaps) {
      if (lap.lapIndex == lapIndex) {
        targetLap = lap;
        break;
      }
    }
    if (targetLap == null) {
      return FilterMutationResult(filterState: current, accepted: true);
    }

    final group = PhaseFilterGroup.fromLapPhase(targetLap.phase);
    final targetIncluded = forceInclude ?? !current.isIncluded(targetLap);
    final phaseDefault = current.selectedPhases.contains(group);
    final nextOverrides = Map<int, bool>.from(current.lapInclusionOverrides);
    if (targetIncluded == phaseDefault) {
      nextOverrides.remove(lapIndex);
    } else {
      nextOverrides[lapIndex] = targetIncluded;
    }

    final candidate = current.copyWith(lapInclusionOverrides: nextOverrides);
    final guardrail = _validateFilterState(
      candidate: candidate,
      editableLaps: editableLaps,
      fullCleaned: fullCleaned,
    );
    if (guardrail != FilterGuardrailReason.none) {
      return FilterMutationResult(
        filterState: current,
        accepted: false,
        guardrailReason: guardrail,
      );
    }
    return FilterMutationResult(filterState: candidate, accepted: true);
  }

  /// Interactive phase-mutation coupling (§10.1.4).
  LapFilterState applyPhaseMutationCoupling({
    required LapFilterState current,
    required List<EditableLap> beforeLaps,
    required List<EditableLap> afterLaps,
    required int mutatedLapIndex,
    required LapPhase oldPhase,
    required LapPhase newPhase,
    required List<CleanedRecordData> fullCleaned,
  }) {
    final pOld = PhaseFilterGroup.fromLapPhase(oldPhase);
    final pNew = PhaseFilterGroup.fromLapPhase(newPhase);

    final nextOverrides = Map<int, bool>.from(current.lapInclusionOverrides)
      ..remove(mutatedLapIndex);
    final nextSelected = Set<PhaseFilterGroup>.from(current.selectedPhases);

    final oldStillPresent =
        afterLaps.any((l) => PhaseFilterGroup.fromLapPhase(l.phase) == pOld);
    if (!oldStillPresent) {
      nextSelected.remove(pOld);
    }

    final wasPNewPresent =
        beforeLaps.any((l) => PhaseFilterGroup.fromLapPhase(l.phase) == pNew);
    if (!wasPNewPresent) {
      if (pNew == PhaseFilterGroup.warmup ||
          pNew == PhaseFilterGroup.cooldown ||
          pNew == PhaseFilterGroup.rest) {
        nextSelected.remove(pNew);
      } else {
        nextSelected.add(pNew);
      }
    }

    var candidate = LapFilterState(
      selectedPhases: nextSelected,
      lapInclusionOverrides: nextOverrides,
    );
    if (_validateFilterState(
          candidate: candidate,
          editableLaps: afterLaps,
          fullCleaned: fullCleaned,
        ) !=
        FilterGuardrailReason.none) {
      nextSelected.add(pNew);
      candidate = LapFilterState(
        selectedPhases: nextSelected,
        lapInclusionOverrides: nextOverrides,
      );
    }
    return candidate;
  }

  /// Shifts per-lap overrides after splitting `targetLapIndex` into `k` and `k+1`.
  LapFilterState shiftOverridesAfterSplit({
    required LapFilterState current,
    required List<EditableLap> beforeLaps,
    required int splitLapIndex,
  }) {
    EditableLap? targetLap;
    for (final lap in beforeLaps) {
      if (lap.lapIndex == splitLapIndex) {
        targetLap = lap;
        break;
      }
    }
    if (targetLap == null) return current;

    final wasIncluded = current.isIncluded(targetLap);
    final group = PhaseFilterGroup.fromLapPhase(targetLap.phase);
    final phaseDefault = current.selectedPhases.contains(group);

    final nextOverrides = <int, bool>{};
    for (final entry in current.lapInclusionOverrides.entries) {
      if (entry.key < splitLapIndex) {
        nextOverrides[entry.key] = entry.value;
      } else if (entry.key > splitLapIndex) {
        nextOverrides[entry.key + 1] = entry.value;
      }
    }
    if (wasIncluded != phaseDefault) {
      nextOverrides[splitLapIndex] = wasIncluded;
      nextOverrides[splitLapIndex + 1] = wasIncluded;
    }

    return current.copyWith(lapInclusionOverrides: nextOverrides);
  }

  /// Shifts per-lap overrides after merging `markerIndex` (`k`) & `markerIndex + 1` (`k+1`).
  LapFilterState shiftOverridesAfterMerge({
    required LapFilterState current,
    required List<EditableLap> beforeLaps,
    required List<EditableLap> afterLaps,
    required int markerIndex,
    required List<CleanedRecordData> fullCleaned,
  }) {
    if (markerIndex < 0 || markerIndex >= beforeLaps.length - 1) {
      return current;
    }

    final left = beforeLaps[markerIndex];
    final right = beforeLaps[markerIndex + 1];
    final takeRight = right.distanceM > left.distanceM;
    final dominant = takeRight ? right : left;
    final dominantIncluded = current.isIncluded(dominant);
    final mergedGroup = PhaseFilterGroup.fromLapPhase(dominant.phase);
    final mergedLapIndex = left.lapIndex;

    final remainingGroups = {
      for (final l in afterLaps) PhaseFilterGroup.fromLapPhase(l.phase),
    };
    final nextSelected = Set<PhaseFilterGroup>.from(current.selectedPhases)
      ..removeWhere((g) => !remainingGroups.contains(g));

    final nextOverrides = <int, bool>{};
    for (final entry in current.lapInclusionOverrides.entries) {
      if (entry.key < mergedLapIndex) {
        nextOverrides[entry.key] = entry.value;
      } else if (entry.key > mergedLapIndex + 1) {
        nextOverrides[entry.key - 1] = entry.value;
      }
    }
    final phaseDefault = nextSelected.contains(mergedGroup);
    if (dominantIncluded != phaseDefault) {
      nextOverrides[mergedLapIndex] = dominantIncluded;
    }

    var candidate = LapFilterState(
      selectedPhases: nextSelected,
      lapInclusionOverrides: nextOverrides,
    );
    if (_validateFilterState(
          candidate: candidate,
          editableLaps: afterLaps,
          fullCleaned: fullCleaned,
        ) !=
        FilterGuardrailReason.none) {
      nextSelected.add(mergedGroup);
      nextOverrides.remove(mergedLapIndex);
      candidate = LapFilterState(
        selectedPhases: nextSelected,
        lapInclusionOverrides: nextOverrides,
      );
    }
    return candidate;
  }

  /// Validates that moving a lap boundary preserves at least 1 included active sample (§10.8.1).
  FilterGuardrailReason validateFilterState({
    required LapFilterState candidate,
    required List<EditableLap> editableLaps,
    required List<CleanedRecordData> fullCleaned,
  }) {
    return _validateFilterState(
      candidate: candidate,
      editableLaps: editableLaps,
      fullCleaned: fullCleaned,
    );
  }

  FilterGuardrailReason _validateFilterState({
    required LapFilterState candidate,
    required List<EditableLap> editableLaps,
    required List<CleanedRecordData> fullCleaned,
  }) {
    final includedIndices = <int>{};
    for (final lap in editableLaps) {
      if (candidate.isIncluded(lap)) {
        includedIndices.add(lap.lapIndex);
      }
    }
    if (includedIndices.isEmpty) {
      return FilterGuardrailReason.minOneActiveLapRequired;
    }

    if (fullCleaned.isEmpty) {
      return FilterGuardrailReason.none;
    }

    final owners = assignRecordsToLaps(editableLaps, fullCleaned);
    int rawActive = 0;
    int includedActive = 0;
    for (int i = 0; i < fullCleaned.length; i++) {
      if (!fullCleaned[i].isRunningActive) continue;
      rawActive++;
      if (includedIndices.contains(owners[i])) {
        includedActive++;
      }
    }

    if (rawActive > 0 && includedActive == 0) {
      return FilterGuardrailReason.selectedPhaseHasNoActiveTelemetry;
    }
    return FilterGuardrailReason.none;
  }

  /// Partitions included laps into maximal ContiguousBlocks and produces
  /// discontinuity-safe concatenated coordinates in O(N + K).
  FilteredActivitySlice sliceActivity({
    required List<EditableLap> editableLaps,
    required LapFilterState filterState,
    required List<CleanedRecordData> fullCleaned,
  }) {
    final owners = assignRecordsToLaps(editableLaps, fullCleaned);
    final dists = HeuristicWarmupDetector.computeMonotonicDistances(fullCleaned);
    final cumActive = HeuristicWarmupDetector.computeCumulativeActiveSec(fullCleaned);

    final rawTotalDist = editableLaps.isNotEmpty
        ? editableLaps.last.endDistanceM
        : (dists.isNotEmpty ? dists.last : 0.0);
    final rawTotalElapsed =
        fullCleaned.isNotEmpty ? fullCleaned.last.elapsedSec : 0.0;
    final rawTotalActive = cumActive.isNotEmpty ? cumActive.last : 0.0;

    final phaseSummaries = computePhaseSummaries(
      editableLaps: editableLaps,
      filterState: filterState,
      fullCleaned: fullCleaned,
      precomputedOwners: owners,
    );

    var includedLaps = <EditableLap>[
      for (final lap in editableLaps)
        if (filterState.isIncluded(lap)) lap,
    ];
    if (includedLaps.isEmpty && editableLaps.isNotEmpty) {
      includedLaps = [editableLaps.first];
    }

    if (includedLaps.isEmpty) {
      return FilteredActivitySlice(
        fullEditableLaps: editableLaps,
        includedLaps: const [],
        blocks: const [],
        discontinuities: const [],
        phaseSummaries: phaseSummaries,
        records: const [],
        filteredDistanceM: 0.0,
        filteredElapsedSec: 0.0,
        filteredActiveSec: 0.0,
        rawTotalDistanceM: rawTotalDist,
        rawTotalElapsedSec: rawTotalElapsed,
        rawTotalActiveSec: rawTotalActive,
        preExcludedActiveSec: 0.0,
        hasExcludedLeadingWarmup: false,
        postExcludedDistanceM: 0.0,
      );
    }

    // Group included laps into maximal contiguous blocks (k_{r+1} == k_r + 1)
    final lapGroups = <List<EditableLap>>[];
    for (final lap in includedLaps) {
      if (lapGroups.isEmpty ||
          lap.lapIndex != lapGroups.last.last.lapIndex + 1) {
        lapGroups.add([lap]);
      } else {
        lapGroups.last.add(lap);
      }
    }

    final lapToSegmentId = <int, int>{};
    for (int bIdx = 0; bIdx < lapGroups.length; bIdx++) {
      final segId = bIdx + 1;
      for (final lap in lapGroups[bIdx]) {
        lapToSegmentId[lap.lapIndex] = segId;
      }
    }

    // Bucket record indices per segment in a single O(N) pass
    final recordsBySegment = <int, List<int>>{
      for (int bIdx = 0; bIdx < lapGroups.length; bIdx++) bIdx + 1: <int>[],
    };

    final k1 = includedLaps.first.lapIndex;
    final km = includedLaps.last.lapIndex;
    double preExcludedActiveSec = 0.0;

    for (int i = 0; i < fullCleaned.length; i++) {
      final ownerLap = owners[i];
      if (ownerLap <= 0) continue;
      if (ownerLap < k1 && fullCleaned[i].isRunningActive) {
        final dt = i > 0
            ? (fullCleaned[i].elapsedSec - fullCleaned[i - 1].elapsedSec)
                .clamp(0.0, 5.0)
            : 1.0;
        preExcludedActiveSec += dt;
      }
      final segId = lapToSegmentId[ownerLap];
      if (segId != null) {
        recordsBySegment[segId]!.add(i);
      }
    }

    final hasExcludedLeadingWarmup = editableLaps
        .any((l) => l.lapIndex < k1 && l.phase == LapPhase.warmup);
    double postExcludedDist = 0.0;
    for (final lap in editableLaps) {
      if (lap.lapIndex > km) {
        postExcludedDist += lap.distanceM;
      }
    }

    final blocks = <ContiguousBlock>[];
    final discontinuities = <ExclusionDiscontinuity>[];
    final slicedRecords = <SlicedRecordEntry>[];

    double filtDistCursor = 0.0;
    double filtElapsedCursor = 0.0;
    double totalFiltActiveSec = 0.0;

    for (int bIdx = 0; bIdx < lapGroups.length; bIdx++) {
      final segId = bIdx + 1;
      final groupLaps = lapGroups[bIdx];
      final rawStartDist = groupLaps.first.startDistanceM;
      final rawEndDist = groupLaps.last.endDistanceM;
      final blockDist = math.max(0.0, rawEndDist - rawStartDist);

      final rawStartElapsed = rawStartDist <= 1e-6
          ? 0.0
          : HeuristicWarmupDetector.lookupByDistance(
              fullCleaned,
              dists,
              cumActive,
              rawStartDist,
            ).$1;
      final rawEndElapsed = rawEndDist >= rawTotalDist - 1e-6 && fullCleaned.isNotEmpty
          ? fullCleaned.last.elapsedSec
          : HeuristicWarmupDetector.lookupByDistance(
              fullCleaned,
              dists,
              cumActive,
              rawEndDist,
            ).$1;
      final blockElapsed = math.max(0.0, rawEndElapsed - rawStartElapsed);

      if (bIdx > 0) {
        final prevBlock = blocks.last;
        final afterLap = prevBlock.laps.last.lapIndex;
        final beforeLap = groupLaps.first.lapIndex;
        discontinuities.add(ExclusionDiscontinuity(
          afterLapIndex: afterLap,
          beforeLapIndex: beforeLap,
          skippedLapCount: beforeLap - afterLap - 1,
          skippedDistanceM: math.max(0.0, rawStartDist - prevBlock.rawEndDistanceM),
          filteredDistanceM: filtDistCursor,
          filteredElapsedSec: filtElapsedCursor,
          precedingSegmentId: prevBlock.segmentId,
          followingSegmentId: segId,
        ));
      }

      final startSampleIdx = slicedRecords.length;
      final segRecordIndices = recordsBySegment[segId] ?? const [];
      double blockActiveSec = 0.0;

      for (int pos = 0; pos < segRecordIndices.length; pos++) {
        final rIdx = segRecordIndices[pos];
        final r = fullCleaned[rIdx];
        if (r.isRunningActive) {
          final dt = pos == 0
              ? 1.0
              : (r.elapsedSec - fullCleaned[segRecordIndices[pos - 1]].elapsedSec)
                  .clamp(0.0, 5.0);
          blockActiveSec += dt;
        }
        final localDist = math.max(0.0, r.distanceM - rawStartDist);
        final localElapsed = math.max(0.0, r.elapsedSec - rawStartElapsed);
        slicedRecords.add(SlicedRecordEntry(
          record: r,
          lapIndex: owners[rIdx],
          segmentId: segId,
          rawDistanceM: r.distanceM,
          rawElapsedSec: r.elapsedSec,
          filteredDistanceM: filtDistCursor + localDist,
          filteredElapsedSec: filtElapsedCursor + localElapsed,
        ));
      }
      final endSampleIdx =
          segRecordIndices.isEmpty ? startSampleIdx : slicedRecords.length - 1;

      blocks.add(ContiguousBlock(
        segmentId: segId,
        laps: groupLaps,
        rawStartDistanceM: rawStartDist,
        rawEndDistanceM: rawEndDist,
        filteredStartDistanceM: filtDistCursor,
        filteredEndDistanceM: filtDistCursor + blockDist,
        rawStartElapsedSec: rawStartElapsed,
        rawEndElapsedSec: rawEndElapsed,
        filteredStartElapsedSec: filtElapsedCursor,
        filteredEndElapsedSec: filtElapsedCursor + blockElapsed,
        activeSec: blockActiveSec,
        startSampleIndex: startSampleIdx,
        endSampleIndex: endSampleIdx,
      ));

      filtDistCursor += blockDist;
      filtElapsedCursor += blockElapsed;
      totalFiltActiveSec += blockActiveSec;
    }

    return FilteredActivitySlice(
      fullEditableLaps: editableLaps,
      includedLaps: includedLaps,
      blocks: blocks,
      discontinuities: discontinuities,
      phaseSummaries: phaseSummaries,
      records: slicedRecords,
      filteredDistanceM: filtDistCursor,
      filteredElapsedSec: filtElapsedCursor,
      filteredActiveSec: totalFiltActiveSec,
      rawTotalDistanceM: rawTotalDist,
      rawTotalElapsedSec: rawTotalElapsed,
      rawTotalActiveSec: rawTotalActive,
      preExcludedActiveSec: preExcludedActiveSec,
      hasExcludedLeadingWarmup: hasExcludedLeadingWarmup,
      postExcludedDistanceM: postExcludedDist,
    );
  }
}
