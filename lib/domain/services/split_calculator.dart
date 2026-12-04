import 'dart:math' as math;

import '../models/activity_trim.dart';
import '../models/editable_lap.dart';
import '../models/raw_fit_activity.dart';
import '../models/sample_point.dart';
import '../models/split_summary.dart';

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
          final chunkDistM = math.max(0.0, chunk.last.distanceM - chunk.first.distanceM);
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

  List<SplitSummary> computeEditableLapsForTrim(
    List<SamplePoint> trimmedSamples,
    List<EditableLap> editableLaps,
    ActivityTrimRange trimRange,
  ) {
    if (editableLaps.isEmpty) {
      return computeAutoKmSplits(trimmedSamples);
    }

    final result = <SplitSummary>[];
    for (final lap in editableLaps) {
      final dIntStart = math.max(lap.startDistanceM, trimRange.startDistanceM);
      final dIntEnd = math.min(lap.endDistanceM, trimRange.endDistanceM);
      if (dIntEnd - dIntStart <= 1.0) {
        continue;
      }

      final lapSamples = trimmedSamples
          .where((s) =>
              s.isRunningActive &&
              s.rawDistanceM >= dIntStart - 1e-6 &&
              s.rawDistanceM <= dIntEnd + 1e-6)
          .toList();
      if (lapSamples.isEmpty) {
        continue;
      }

      final shiftedStartM = math.max(0.0, dIntStart - trimRange.startDistanceM);
      final shiftedEndM = math.max(shiftedStartM, dIntEnd - trimRange.startDistanceM);
      final lapDistM = math.max(0.0, shiftedEndM - shiftedStartM);
      final isPartialStart = trimRange.startDistanceM > lap.startDistanceM + 5.0;
      final isPartialEnd = trimRange.endDistanceM < lap.endDistanceM - 5.0;

      result.add(_aggregateChunk(
        chunk: lapSamples,
        splitIndex: lap.lapIndex,
        name: 'Lap ${lap.lapIndex}',
        isGarminLap: true,
        originalLapIndex: lap.lapIndex,
        originalDistanceM: lap.distanceM,
        overrideStartDistanceM: shiftedStartM,
        overrideEndDistanceM: shiftedEndM,
        overrideDistanceM: lapDistM,
        isPartialStart: isPartialStart,
        isPartialEnd: isPartialEnd,
        lapPhase: lap.phase,
      ));
    }

    return result;
  }

  List<SplitSummary> computeGarminLapsForTrim(
    List<SamplePoint> trimmedSamples,
    List<ResolvedRawLap> resolvedLaps,
    ActivityTrimRange trimRange,
  ) {
    if (resolvedLaps.isEmpty) {
      return computeAutoKmSplits(trimmedSamples);
    }
    final editable = [
      for (final resolved in resolvedLaps)
        EditableLap(
          lapIndex: resolved.originalLapIndex,
          startDistanceM: resolved.rawStartDistanceM,
          endDistanceM: resolved.rawEndDistanceM,
          phase: resolved.resolvedPhase,
        ),
    ];
    return computeEditableLapsForTrim(trimmedSamples, editable, trimRange);
  }

  List<SplitSummary> computeGarminLaps(List<SamplePoint> samples, List<RawLap> rawLaps) {
    if (rawLaps.isEmpty) {
      return computeAutoKmSplits(samples);
    }

    final result = <SplitSummary>[];
    for (int i = 0; i < rawLaps.length; i++) {
      final rawLap = rawLaps[i];
      final lapIdx = rawLap.lapIndex > 0 ? rawLap.lapIndex : (i + 1);

      // Find samples matching this lap's time window
      List<SamplePoint> lapSamples = [];
      if (rawLap.startTime != null) {
        final lapEnd = rawLap.endTime ??
            rawLap.startTime!.add(Duration(milliseconds: (rawLap.totalElapsedTimeSec * 1000.0).round()));
        lapSamples = samples
            .where((s) =>
                !s.timestamp.isBefore(rawLap.startTime!) &&
                !s.timestamp.isAfter(lapEnd) &&
                s.isRunningActive)
            .toList();
      }

      if (lapSamples.isEmpty) {
        // Fallback to rawLap values
        final speed = rawLap.avgSpeedMs ?? 0.0;
        final paceSec = speed > 0.1 ? 1000.0 / speed : 0.0;
        result.add(SplitSummary(
          splitIndex: lapIdx,
          name: 'Lap $lapIdx',
          isGarminLap: true,
          originalLapIndex: lapIdx,
          startDistanceM: 0.0,
          endDistanceM: rawLap.totalDistanceM,
          distanceM: rawLap.totalDistanceM,
          originalDistanceM: rawLap.totalDistanceM,
          lapPhase: rawLap.phase,
          durationSec: rawLap.totalTimerTimeSec > 0 ? rawLap.totalTimerTimeSec : rawLap.totalElapsedTimeSec,
          avgSpeedMs: speed,
          avgPaceSecPerKm: paceSec,
          avgGapSpeedMs: speed,
          avgGapPaceSecPerKm: paceSec,
          avgGradePercent: 0.0,
          avgHeartRateBpm: rawLap.avgHeartRateBpm,
          avgPowerWatts: rawLap.avgPowerWatts,
          avgCadenceSpm: rawLap.avgCadenceSpm,
          avgStepLengthM: rawLap.avgStepLengthMm != null ? rawLap.avgStepLengthMm! / 1000.0 : null,
          avgStanceTimeMs: rawLap.avgStanceTimeMs,
          avgVerticalOscillationCm: rawLap.avgVerticalOscillationMm != null ? rawLap.avgVerticalOscillationMm! / 10.0 : null,
          avgVerticalRatioPercent: rawLap.avgVerticalRatioPercent,
          avgStanceTimeBalancePercent: rawLap.avgStanceTimeBalancePercent,
          elevationGainM: rawLap.totalAscentM ?? 0.0,
          elevationLossM: rawLap.totalDescentM ?? 0.0,
        ));
      } else {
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
    double? originalDistanceM,
    double? overrideStartDistanceM,
    double? overrideEndDistanceM,
    double? overrideDistanceM,
    bool isPartialStart = false,
    bool isPartialEnd = false,
    LapPhase lapPhase = LapPhase.unknown,
  }) {
    final startDist = overrideStartDistanceM ?? chunk.first.distanceM;
    final endDist = overrideEndDistanceM ?? chunk.last.distanceM;
    final distM = overrideDistanceM ?? math.max(0.0, endDist - startDist);
    final rawElapsedSec = math.max(1.0, chunk.last.elapsedSec - chunk.first.elapsedSec);

    // Compute active running speed from continuous moving distance / active moving time
    // (excluding timer pauses dt > 3s) so split pace matches true GPS distance progression
    // while remaining 100% immune to stop/pause inflation.
    double movingDistM = 0.0;
    double movingSec = 0.0;
    for (int i = 1; i < chunk.length; i++) {
      final dt = chunk[i].elapsedSec - chunk[i - 1].elapsedSec;
      if (dt > 0.0 && dt <= 3.0) {
        final dd = chunk[i].distanceM - chunk[i - 1].distanceM;
        if (dd >= 0.0) {
          movingDistM += dd;
          movingSec += dt;
        }
      }
    }

    final speedSamples = chunk.map((s) => s.speedMs).where((v) => v > 0.1).toList();
    final double avgSpeed;
    if (movingSec >= 5.0 && movingDistM > 5.0) {
      avgSpeed = movingDistM / movingSec;
    } else if (speedSamples.isNotEmpty) {
      avgSpeed = speedSamples.reduce((a, b) => a + b) / speedSamples.length;
    } else {
      avgSpeed = distM > 0 ? distM / rawElapsedSec : 0.0;
    }
    final durationSec = avgSpeed > 0.1 ? (distM > 0 ? distM / avgSpeed : rawElapsedSec) : rawElapsedSec;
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
    final avgVoCm = (_mean(chunk.map((s) => s.verticalOscillationMm)) ?? 0.0) / 10.0;
    final avgVr = _mean(chunk.map((s) => s.verticalRatioPercent));
    final avgBal = _mean(chunk.map((s) => s.stanceTimeBalancePercent));
    final avgKLeg = _mean(chunk.map((s) => s.legStiffnessKNm));
    final avgOri = _mean(chunk.map((s) => s.overstridingRiskIndex));

    double gain = 0.0;
    double loss = 0.0;
    for (int i = 1; i < chunk.length; i++) {
      final dz = chunk[i].altitudeM - chunk[i - 1].altitudeM;
      if (dz > 0) gain += dz;
      if (dz < 0) loss += dz.abs();
    }

    return SplitSummary(
      splitIndex: splitIndex,
      name: name,
      isGarminLap: isGarminLap,
      originalLapIndex: originalLapIndex,
      startDistanceM: startDist,
      endDistanceM: endDist,
      distanceM: distM,
      originalDistanceM: originalDistanceM ?? distM,
      isPartialStart: isPartialStart,
      isPartialEnd: isPartialEnd,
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
    );
  }

  static double? _mean(Iterable<double?> values) {
    final valid = values.whereType<double>().toList();
    if (valid.isEmpty) return null;
    return valid.reduce((a, b) => a + b) / valid.length;
  }
}
