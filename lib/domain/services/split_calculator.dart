import 'dart:math' as math;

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
      if (s.distanceM >= currentKmThreshold || i == active.length - 1) {
        final chunk = active.sublist(startIndex, i + 1);
        if (chunk.isNotEmpty) {
          splits.add(_aggregateChunk(
            chunk: chunk,
            splitIndex: splitIdx++,
            name: '${splitIdx - 1} km',
            isGarminLap: false,
          ));
        }
        startIndex = i + 1;
        currentKmThreshold += 1000.0;
      }
    }

    return splits;
  }

  List<SplitSummary> computeGarminLaps(List<SamplePoint> samples, List<RawLap> rawLaps) {
    if (rawLaps.isEmpty) {
      return computeAutoKmSplits(samples);
    }

    final result = <SplitSummary>[];
    for (int i = 0; i < rawLaps.length; i++) {
      final rawLap = rawLaps[i];
      final lapIdx = i + 1;

      // Find samples matching this lap's time window or distance
      List<SamplePoint> lapSamples = [];
      if (rawLap.startTime != null) {
        final lapEnd = rawLap.startTime!.add(Duration(seconds: rawLap.totalElapsedTimeSec.round()));
        lapSamples = samples.where((s) => !s.timestamp.isBefore(rawLap.startTime!) && !s.timestamp.isAfter(lapEnd) && s.isRunningActive).toList();
      }

      if (lapSamples.isEmpty) {
        // Fallback to rawLap values
        final speed = rawLap.avgSpeedMs ?? 0.0;
        final paceSec = speed > 0.1 ? 1000.0 / speed : 0.0;
        result.add(SplitSummary(
          splitIndex: lapIdx,
          name: 'Lap $lapIdx',
          isGarminLap: true,
          startDistanceM: 0.0,
          endDistanceM: rawLap.totalDistanceM,
          distanceM: rawLap.totalDistanceM,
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
  }) {
    final startDist = chunk.first.distanceM;
    final endDist = chunk.last.distanceM;
    final distM = math.max(0.0, endDist - startDist);
    final rawElapsedSec = math.max(1.0, chunk.last.elapsedSec - chunk.first.elapsedSec);

    // Compute active running speed from sample speeds to prevent timer/stop pauses from corrupting split pace
    final speedSamples = chunk.map((s) => s.speedMs).whereType<double>().where((v) => v > 0.1).toList();
    final avgSpeed = speedSamples.isNotEmpty
        ? speedSamples.reduce((a, b) => a + b) / speedSamples.length
        : (distM > 0 ? distM / rawElapsedSec : 0.0);
    final durationSec = avgSpeed > 0.1 ? (distM > 0 ? distM / avgSpeed : rawElapsedSec) : rawElapsedSec;
    final avgPaceSec = avgSpeed > 0.1 ? 1000.0 / avgSpeed : 0.0;

    final avgGapSpeed = _mean(chunk.map((s) => s.gapSpeedMs)) ?? avgSpeed;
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
      startDistanceM: startDist,
      endDistanceM: endDist,
      distanceM: distM,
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
