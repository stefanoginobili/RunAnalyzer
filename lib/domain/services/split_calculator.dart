import 'dart:math' as math;

import '../models/editable_lap.dart';
import '../models/lap_filter_state.dart';
import '../models/raw_fit_activity.dart';
import '../models/runner_profile.dart';
import '../models/sample_point.dart';
import '../models/session_run_type.dart';
import '../models/split_summary.dart';
import 'activity_phase_filter_service.dart';
import 'propulsion_engine.dart';
import 'run_type_detector.dart';
import 'signal_cleaner.dart';

class SplitCalculator {
  const SplitCalculator();

  List<SplitSummary> computeAutoKmSplits(List<SamplePoint> samples) {
    final active = samples.where((s) => s.isRunningActive).toList();
    if (active.isEmpty) return const [];

    final splits = <SplitSummary>[];
    int splitIdx = 1;
    int startIndex = 0;
    double currentKmThreshold = 1000.0;

    for (int i = 0; i < active.length; i++) {
      final s = active[i];
      final crossedKm = s.distanceM >= currentKmThreshold;
      final isFinalSample = i == active.length - 1;
      if (crossedKm || isFinalSample) {
        final chunk = active.sublist(startIndex, i + 1);
        if (chunk.isNotEmpty) {
          final chunkDistM =
              math.max(0.0, chunk.last.distanceM - chunk.first.distanceM);
          final isTrailingSliver = !crossedKm &&
              isFinalSample &&
              splits.isNotEmpty &&
              chunkDistM < 50.0 &&
              chunk.length < 10;
          if (!isTrailingSliver) {
            splits.add(_aggregateChunk(
              chunk: chunk,
              splitIndex: splitIdx++,
              name: '${splitIdx - 1} km',
              isGarminLap: false,
            ));
          }
        }
        startIndex = i + 1;
        while (s.distanceM >= currentKmThreshold) {
          currentKmThreshold += 1000.0;
        }
      }
    }

    return splits;
  }

  /// Computes per-lap summaries strictly over [includedLaps] in O(N),
  /// preserving Raw Activity spans (startDistanceM/endDistanceM) for Tier 4
  /// and concatenated filtered spans (filteredStartDistanceM/filteredEndDistanceM)
  /// for Chart 1, while gracefully handling 0-active-sample standing laps.
  List<SplitSummary> computeIncludedLapSummaries({
    required List<SamplePoint> samples,
    required List<EditableLap> includedLaps,
    List<CleanedRecordData> fullCleaned = const [],
    List<ContiguousBlock> contiguousBlocks = const [],
  }) {
    if (includedLaps.isEmpty) {
      return computeAutoKmSplits(samples);
    }

    final samplesByLap = <int, List<SamplePoint>>{};
    for (final s in samples) {
      samplesByLap.putIfAbsent(s.lapIndex, () => []).add(s);
    }

    final segIdByLap = <int, int>{};
    for (final block in contiguousBlocks) {
      for (final lap in block.laps) {
        segIdByLap[lap.lapIndex] = block.segmentId;
      }
    }

    final result = <SplitSummary>[];
    double filtCursor = 0.0;
    int computedSegId = 0;
    int? prevLapIndex;

    for (final lap in includedLaps) {
      final lapDistM = lap.distanceM;
      final filtStart = filtCursor;
      final filtEnd = filtCursor + lapDistM;
      filtCursor = filtEnd;

      if (prevLapIndex == null || lap.lapIndex != prevLapIndex + 1) {
        computedSegId++;
      }
      prevLapIndex = lap.lapIndex;
      final segId = segIdByLap[lap.lapIndex] ?? computedSegId;

      final allLapSamples = samplesByLap[lap.lapIndex] ?? const [];
      final activeLapSamples =
          allLapSamples.where((s) => s.isRunningActive).toList();

      if (activeLapSamples.isNotEmpty) {
        result.add(_aggregateChunk(
          chunk: activeLapSamples,
          splitIndex: lap.lapIndex,
          name: 'Lap ${lap.lapIndex}',
          isGarminLap: true,
          originalLapIndex: lap.lapIndex,
          segmentId: segId,
          overrideStartDistanceM: lap.startDistanceM,
          overrideEndDistanceM: lap.endDistanceM,
          overrideFilteredStartDistanceM: filtStart,
          overrideFilteredEndDistanceM: filtEnd,
          overrideDistanceM: lapDistM,
          lapPhase: lap.phase,
        ));
      } else {
        // Standing or zero-active-sample lap: emit non-NaN summary without throwing
        final standingSummary = _buildNonActiveLapSummary(
          lap: lap,
          segmentId: segId,
          filteredStartDistanceM: filtStart,
          filteredEndDistanceM: filtEnd,
          lapSamples: allLapSamples,
          fullCleaned: fullCleaned,
        );
        result.add(standingSummary);
      }
    }

    return result;
  }

  SplitSummary _buildNonActiveLapSummary({
    required EditableLap lap,
    required int segmentId,
    required double filteredStartDistanceM,
    required double filteredEndDistanceM,
    required List<SamplePoint> lapSamples,
    required List<CleanedRecordData> fullCleaned,
  }) {
    double durationSec = 0.0;
    double? avgHr;
    double? avgPwr;
    double? avgCad;
    double avgGrade = 0.0;
    double gain = 0.0;
    double loss = 0.0;

    if (lapSamples.isNotEmpty) {
      durationSec = lapSamples.length >= 2
          ? math.max(
              1.0,
              lapSamples.last.rawElapsedSec - lapSamples.first.rawElapsedSec,
            )
          : 1.0;
      avgHr = _mean(lapSamples.map((s) => s.heartRateBpm));
      avgPwr = _mean(lapSamples.map((s) => s.powerWatts));
      avgCad = _mean(lapSamples.map((s) => s.cadenceSpm));
      avgGrade = _mean(lapSamples.map((s) => s.gradePercent)) ?? 0.0;
      for (int i = 1; i < lapSamples.length; i++) {
        final dz = lapSamples[i].altitudeM - lapSamples[i - 1].altitudeM;
        if (dz > 0) gain += dz;
        if (dz < 0) loss += dz.abs();
      }
    } else if (fullCleaned.isNotEmpty) {
      final owners = const ActivityPhaseFilterService()
          .assignRecordsToLaps([lap], fullCleaned);
      final owned = <CleanedRecordData>[
        for (int i = 0; i < fullCleaned.length; i++)
          if (owners[i] == lap.lapIndex) fullCleaned[i],
      ];
      if (owned.isNotEmpty) {
        durationSec = owned.length >= 2
            ? math.max(1.0, owned.last.elapsedSec - owned.first.elapsedSec)
            : 1.0;
        avgHr = _mean(owned.map((r) => r.heartRateBpm));
        avgPwr = _mean(owned.map((r) => r.powerWatts));
        avgCad = _mean(owned.map((r) => r.cadenceSpm));
        avgGrade = _mean(owned.map((r) => r.gradePercent)) ?? 0.0;
      }
    }

    final avgSpeed = durationSec > 0.0 && lap.distanceM > 0.0
        ? lap.distanceM / durationSec
        : 0.0;
    final avgPace = avgSpeed > 0.1 ? 1000.0 / avgSpeed : 0.0;

    return SplitSummary(
      splitIndex: lap.lapIndex,
      name: 'Lap ${lap.lapIndex}',
      isGarminLap: true,
      originalLapIndex: lap.lapIndex,
      segmentId: segmentId,
      startDistanceM: lap.startDistanceM,
      endDistanceM: lap.endDistanceM,
      filteredStartDistanceM: filteredStartDistanceM,
      filteredEndDistanceM: filteredEndDistanceM,
      distanceM: lap.distanceM,
      lapPhase: lap.phase,
      durationSec: durationSec,
      avgSpeedMs: avgSpeed,
      avgPaceSecPerKm: avgPace,
      avgGapSpeedMs: avgSpeed,
      avgGapPaceSecPerKm: avgPace,
      avgGradePercent: avgGrade,
      avgHeartRateBpm: avgHr,
      avgPowerWatts: avgPwr,
      avgCadenceSpm: avgCad,
      elevationGainM: gain,
      elevationLossM: loss,
      activeRunningSec: 0.0,
      activeSampleCount: 0,
    );
  }

  List<SplitSummary> computeGarminLaps(
    List<SamplePoint> samples,
    List<RawLap> rawLaps,
  ) {
    if (rawLaps.isEmpty) {
      return computeAutoKmSplits(samples);
    }

    final result = <SplitSummary>[];
    double cumDist = 0.0;
    for (int i = 0; i < rawLaps.length; i++) {
      final rawLap = rawLaps[i];
      final lapIdx = rawLap.lapIndex > 0 ? rawLap.lapIndex : (i + 1);

      List<SamplePoint> lapSamples = [];
      if (rawLap.startTime != null) {
        final lapEnd = rawLap.endTime ??
            rawLap.startTime!.add(
              Duration(
                milliseconds: (rawLap.totalElapsedTimeSec * 1000.0).round(),
              ),
            );
        lapSamples = samples
            .where((s) =>
                !s.timestamp.isBefore(rawLap.startTime!) &&
                !s.timestamp.isAfter(lapEnd) &&
                s.isRunningActive)
            .toList();
      }

      if (lapSamples.isEmpty) {
        final speed = rawLap.avgSpeedMs ?? 0.0;
        final paceSec = speed > 0.1 ? 1000.0 / speed : 0.0;
        final startD = cumDist;
        final endD = cumDist + rawLap.totalDistanceM;
        cumDist = endD;
        result.add(SplitSummary(
          splitIndex: lapIdx,
          name: 'Lap $lapIdx',
          isGarminLap: true,
          originalLapIndex: lapIdx,
          startDistanceM: startD,
          endDistanceM: endD,
          distanceM: rawLap.totalDistanceM,
          lapPhase: rawLap.phase,
          durationSec: rawLap.totalTimerTimeSec > 0
              ? rawLap.totalTimerTimeSec
              : rawLap.totalElapsedTimeSec,
          avgSpeedMs: speed,
          avgPaceSecPerKm: paceSec,
          avgGapSpeedMs: speed,
          avgGapPaceSecPerKm: paceSec,
          avgGradePercent: 0.0,
          avgHeartRateBpm: rawLap.avgHeartRateBpm,
          avgPowerWatts: rawLap.avgPowerWatts,
          avgCadenceSpm: rawLap.avgCadenceSpm,
          avgStepLengthM: rawLap.avgStepLengthMm != null
              ? rawLap.avgStepLengthMm! / 1000.0
              : null,
          avgStanceTimeMs: rawLap.avgStanceTimeMs,
          avgVerticalOscillationCm: rawLap.avgVerticalOscillationMm != null
              ? rawLap.avgVerticalOscillationMm! / 10.0
              : null,
          avgVerticalRatioPercent: rawLap.avgVerticalRatioPercent,
          avgStanceTimeBalancePercent: rawLap.avgStanceTimeBalancePercent,
          elevationGainM: rawLap.totalAscentM ?? 0.0,
          elevationLossM: rawLap.totalDescentM ?? 0.0,
        ));
      } else {
        cumDist = lapSamples.last.rawDistanceM;
        result.add(_aggregateChunk(
          chunk: lapSamples,
          splitIndex: lapIdx,
          name: 'Lap $lapIdx',
          isGarminLap: true,
          originalLapIndex: lapIdx,
          lapPhase: rawLap.phase,
        ));
      }
    }

    return result;
  }

  SplitSummary _aggregateChunk({
    required List<SamplePoint> chunk,
    required int splitIndex,
    required String name,
    required bool isGarminLap,
    int? originalLapIndex,
    int segmentId = 1,
    double? overrideStartDistanceM,
    double? overrideEndDistanceM,
    double? overrideFilteredStartDistanceM,
    double? overrideFilteredEndDistanceM,
    double? overrideDistanceM,
    LapPhase lapPhase = LapPhase.unknown,
  }) {
    final startDist = overrideStartDistanceM ?? chunk.first.rawDistanceM;
    final endDist = overrideEndDistanceM ?? chunk.last.rawDistanceM;
    final filtStartDist =
        overrideFilteredStartDistanceM ?? chunk.first.distanceM;
    final filtEndDist = overrideFilteredEndDistanceM ?? chunk.last.distanceM;
    final distM = overrideDistanceM ?? math.max(0.0, endDist - startDist);
    final rawElapsedSec = math.max(
      1.0,
      chunk.last.rawElapsedSec - chunk.first.rawElapsedSec,
    );

    double movingDistM = 0.0;
    double movingSec = 0.0;
    for (int i = 1; i < chunk.length; i++) {
      if (chunk[i].segmentId != chunk[i - 1].segmentId) continue;
      final dt = chunk[i].rawElapsedSec - chunk[i - 1].rawElapsedSec;
      if (dt > 0.0 && dt <= 3.0) {
        final dd = chunk[i].rawDistanceM - chunk[i - 1].rawDistanceM;
        if (dd >= 0.0) {
          movingDistM += dd;
          movingSec += dt;
        }
      }
    }

    final speedSamples =
        chunk.map((s) => s.speedMs).where((v) => v > 0.1).toList();
    final double avgSpeed;
    if (movingSec >= 5.0 && movingDistM > 5.0) {
      avgSpeed = movingDistM / movingSec;
    } else if (speedSamples.isNotEmpty) {
      avgSpeed = speedSamples.reduce((a, b) => a + b) / speedSamples.length;
    } else {
      avgSpeed = distM > 0 ? distM / rawElapsedSec : 0.0;
    }
    final durationSec = avgSpeed > 0.1
        ? (distM > 0 ? distM / avgSpeed : rawElapsedSec)
        : rawElapsedSec;
    final avgPaceSec = avgSpeed > 0.1 ? 1000.0 / avgSpeed : 0.0;

    final gcfValues = <double>[];
    for (final s in chunk) {
      if (s.gradeCostFactor != null) {
        gcfValues.add(s.gradeCostFactor!);
      } else if (s.gapSpeedMs != null && s.speedMs > 0.1) {
        gcfValues.add(s.gapSpeedMs! / s.speedMs);
      }
    }
    final avgGapSpeed = gcfValues.isNotEmpty
        ? avgSpeed * (gcfValues.reduce((a, b) => a + b) / gcfValues.length)
        : (_mean(chunk.map((s) => s.gapSpeedMs)) ?? avgSpeed);
    final avgGapPace = avgGapSpeed > 0.1 ? 1000.0 / avgGapSpeed : 0.0;
    final avgGrade = _mean(chunk.map((s) => s.gradePercent)) ?? 0.0;

    final avgHr = _mean(chunk.map((s) => s.heartRateBpm));
    final avgPwr = _mean(chunk.map((s) => s.powerWatts));
    final avgRe = _mean(chunk.map((s) => s.gradeAdjustedRunningEffectiveness));
    final avgCad = _mean(chunk.map((s) => s.cadenceSpm));
    final avgStepLenM = (_mean(chunk.map((s) => s.stepLengthMm)) ?? 0.0) / 1000.0;
    final avgGct = _mean(chunk.map((s) => s.stanceTimeMs));
    final avgTf = _mean(chunk.map((s) => s.flightTimeMs));
    final avgDf = _mean(chunk.map((s) => s.stepDutyFactorPercent));
    final avgVoCm =
        (_mean(chunk.map((s) => s.verticalOscillationMm)) ?? 0.0) / 10.0;
    final avgVr = _mean(chunk.map((s) => s.verticalRatioPercent));
    final avgBal = _mean(chunk.map((s) => s.stanceTimeBalancePercent));
    final avgKLeg = _mean(chunk.map((s) => s.legStiffnessKNm));
    final avgOri = _mean(chunk.map((s) => s.overstridingRiskIndex));
    final avgKVert = _mean(chunk.map((s) => s.verticalStiffnessKNm));
    final avgNormKLeg = _mean(chunk.map((s) => s.massNormalizedLegStiffness));
    final avgNormKVert =
        _mean(chunk.map((s) => s.massNormalizedVerticalStiffness));
    final avgPeakForceBw = _mean(chunk.map((s) => s.peakForceBw));
    final avgSef = _mean(chunk.map((s) => s.stanceElasticFractionPercent));
    final avgCMech =
        _mean(chunk.map((s) => s.specificMechanicalCostJPerKgPerM));
    final activeRdSampleCount =
        chunk.where(PropulsionEngine.isCompleteRdSample).length;

    double activeRunningSec = 0.0;
    for (int i = 0; i < chunk.length; i++) {
      if (i == 0 || chunk[i].segmentId != chunk[i - 1].segmentId) {
        activeRunningSec += 1.0;
      } else {
        activeRunningSec +=
            (chunk[i].rawElapsedSec - chunk[i - 1].rawElapsedSec)
                .clamp(0.0, 5.0);
      }
    }

    double gain = 0.0;
    double loss = 0.0;
    for (int i = 1; i < chunk.length; i++) {
      if (chunk[i].segmentId != chunk[i - 1].segmentId) continue;
      final dz = chunk[i].altitudeM - chunk[i - 1].altitudeM;
      if (dz > 0) gain += dz;
      if (dz < 0) loss += dz.abs();
    }

    return SplitSummary(
      splitIndex: splitIndex,
      name: name,
      isGarminLap: isGarminLap,
      originalLapIndex: originalLapIndex,
      segmentId: segmentId,
      startDistanceM: startDist,
      endDistanceM: endDist,
      filteredStartDistanceM: filtStartDist,
      filteredEndDistanceM: filtEndDist,
      distanceM: distM,
      lapPhase: lapPhase,
      durationSec: durationSec,
      avgSpeedMs: avgSpeed,
      avgPaceSecPerKm: avgPaceSec,
      avgGapSpeedMs: avgGapSpeed,
      avgGapPaceSecPerKm: avgGapPace,
      avgGradePercent: avgGrade,
      avgHeartRateBpm: avgHr,
      avgPowerWatts: avgPwr,
      avgRunningEffectiveness: avgRe,
      avgCadenceSpm: avgCad,
      avgStepLengthM: avgStepLenM > 0.0 ? avgStepLenM : null,
      avgStanceTimeMs: avgGct,
      avgFlightTimeMs: avgTf,
      avgStepDutyFactorPercent: avgDf,
      avgVerticalOscillationCm: avgVoCm > 0.0 ? avgVoCm : null,
      avgVerticalRatioPercent: avgVr,
      avgStanceTimeBalancePercent: avgBal,
      avgLegStiffnessKNm: avgKLeg,
      avgOverstridingRiskIndex: avgOri,
      elevationGainM: gain,
      elevationLossM: loss,
      activeRunningSec: activeRunningSec,
      activeSampleCount: chunk.length,
      avgVerticalStiffnessKNm: avgKVert,
      avgMassNormalizedLegStiffness: avgNormKLeg,
      avgMassNormalizedVerticalStiffness: avgNormKVert,
      avgPeakForceBw: avgPeakForceBw,
      avgStanceElasticFractionPercent: avgSef,
      avgSpecificMechanicalCostJPerKgPerM: avgCMech,
      activeRdSampleCount: activeRdSampleCount,
    );
  }

  /// Maps Auto-1km splits in Per-Lap mode to the effective run type of the
  /// included lap(s) with largest distance overlap (§16.5.1).
  List<SplitSummary> mapAutoKmSplitsToPerLapRunTypes({
    required List<SplitSummary> autoKmSplits,
    required List<SplitSummary> includedLapSummaries,
    required RunnerProfile profile,
    RunTypeDetector detector = const RunTypeDetector(),
  }) {
    if (autoKmSplits.isEmpty) return const [];
    return [
      for (final s in autoKmSplits)
        _mapSingleAutoKmSplit(
          split: s,
          includedLapSummaries: includedLapSummaries,
          profile: profile,
          detector: detector,
        ),
    ];
  }

  SplitSummary _mapSingleAutoKmSplit({
    required SplitSummary split,
    required List<SplitSummary> includedLapSummaries,
    required RunnerProfile profile,
    required RunTypeDetector detector,
  }) {
    final overlapByEffective = <SessionRunType, double>{};
    final overlapByAuto = <SessionRunType, double>{};
    final manualFlagByEffective = <SessionRunType, bool>{};
    double totalOverlap = 0.0;

    for (final lap in includedLapSummaries) {
      final overlap = math.max(
        0.0,
        math.min(split.filteredEndDistanceM, lap.filteredEndDistanceM) -
            math.max(split.filteredStartDistanceM, lap.filteredStartDistanceM),
      );
      if (overlap <= 1e-6) continue;
      totalOverlap += overlap;
      final effRt = lap.effectiveRunType ?? lap.autoDetectedRunType;
      if (effRt != null) {
        overlapByEffective[effRt] = (overlapByEffective[effRt] ?? 0.0) + overlap;
        if (lap.isRunTypeManualOverride) {
          manualFlagByEffective[effRt] = true;
        }
      }
      final autoRt = lap.autoDetectedRunType;
      if (autoRt != null) {
        overlapByAuto[autoRt] = (overlapByAuto[autoRt] ?? 0.0) + overlap;
      }
    }

    if (totalOverlap <= 1e-6 || overlapByEffective.isEmpty) {
      final fallback = detector.detectLapRunType(lap: split, profile: profile);
      return split.copyWithRunType(
        autoDetectedRunType: fallback,
        effectiveRunType: fallback,
        isRunTypeManualOverride: false,
      );
    }

    SessionRunType pickWinner(Map<SessionRunType, double> map) {
      SessionRunType? best;
      double bestDist = -1.0;
      for (final e in map.entries) {
        if (e.value > bestDist + 1e-6 ||
            ((e.value - bestDist).abs() <= 1e-6 &&
                best != null &&
                e.key.intensityOrder > best.intensityOrder)) {
          best = e.key;
          bestDist = e.value;
        }
      }
      return best ?? SessionRunType.easyAerobic;
    }

    final winningEffective = pickWinner(overlapByEffective);
    final winningAuto = overlapByAuto.isNotEmpty
        ? pickWinner(overlapByAuto)
        : winningEffective;
    final isManual = manualFlagByEffective[winningEffective] ?? false;

    return split.copyWithRunType(
      autoDetectedRunType: winningAuto,
      effectiveRunType: winningEffective,
      isRunTypeManualOverride: isManual,
    );
  }

  static double? _mean(Iterable<double?> values) {
    final valid = values.whereType<double>().toList();
    if (valid.isEmpty) return null;
    return valid.reduce((a, b) => a + b) / valid.length;
  }
}
