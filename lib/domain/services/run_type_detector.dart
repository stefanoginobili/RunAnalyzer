import 'dart:math' as math;

import '../models/editable_lap.dart';
import '../models/raw_fit_activity.dart';
import '../models/runner_profile.dart';
import '../models/sample_point.dart';
import '../models/session_run_type.dart';
import '../models/split_summary.dart';
import 'activity_phase_filter_service.dart';
import 'biomechanics_engine.dart';
import 'signal_cleaner.dart';

class LapQuickDetection {
  final int lapIndex;
  final SessionRunType autoDetectedRunType;
  final double avgGapPaceSecPerKm;
  final double? avgHeartRateBpm;
  final int activeSampleCount;

  const LapQuickDetection({
    required this.lapIndex,
    required this.autoDetectedRunType,
    required this.avgGapPaceSecPerKm,
    this.avgHeartRateBpm,
    required this.activeSampleCount,
  });
}

class RunTypeDetector {
  const RunTypeDetector();

  /// Classifies an individual lap into strictly one of the 5 physiological
  /// intensity zones ({recovery, easyAerobic, marathonSteady, tempoThreshold,
  /// intervalSpeed}), never returning [SessionRunType.longRun] (§16.1).
  SessionRunType detectLapRunType({
    required SplitSummary lap,
    SplitSummary? previousLap,
    SplitSummary? nextLap,
    required RunnerProfile profile,
  }) {
    final vLt = profile.thresholdSpeedMs > 0.1
        ? profile.thresholdSpeedMs
        : (1000.0 / 275.0);
    final lthr = profile.lthr > 0 ? profile.lthr.toDouble() : 165.0;

    double lapIfGap(SplitSummary s) {
      final vGap = s.avgGapSpeedMs > 0.1 ? s.avgGapSpeedMs : s.avgSpeedMs;
      return vGap / vLt;
    }

    final ifGap = lapIfGap(lap);

    // Standing / Walk-Rest Guard (§16.1.2): block EPOC HR carryover
    if (lap.activeSampleCount == 0 || lap.avgSpeedMs < 1.80 || ifGap < 0.60) {
      return SessionRunType.recovery;
    }

    final isNonSteadyPhase = lap.lapPhase == LapPhase.warmup ||
        lap.lapPhase == LapPhase.rest ||
        lap.lapPhase == LapPhase.recovery ||
        lap.lapPhase == LapPhase.cooldown;
    final bool isHrSteadyEligible = lap.avgHeartRateBpm != null &&
        lap.durationSec >= 180.0 &&
        !isNonSteadyPhase &&
        (previousLap == null || (lapIfGap(previousLap) - ifGap) < 0.12);

    final rHr = lap.avgHeartRateBpm != null ? (lap.avgHeartRateBpm! / lthr) : 0.0;

    bool isRestOrSlower(SplitSummary? adj) {
      if (adj == null) return false;
      if (adj.lapPhase == LapPhase.rest || adj.lapPhase == LapPhase.recovery) {
        return true;
      }
      return (ifGap - lapIfGap(adj)) >= 0.15;
    }

    final hasAdjacentSlowerRestLap =
        isRestOrSlower(previousLap) || isRestOrSlower(nextLap);

    // 1. intervalSpeed (INT / RIP)
    if (ifGap >= 1.04 ||
        (ifGap >= 1.01 &&
            lap.distanceM <= 1200.0 &&
            lap.durationSec <= 300.0 &&
            (lap.lapPhase == LapPhase.active || hasAdjacentSlowerRestLap))) {
      return SessionRunType.intervalSpeed;
    }

    // 2. tempoThreshold (CV)
    if (ifGap >= 0.96 || (isHrSteadyEligible && ifGap >= 0.93 && rHr >= 0.95)) {
      return SessionRunType.tempoThreshold;
    }

    // 3. marathonSteady (RM)
    if (ifGap >= 0.88 ||
        (isHrSteadyEligible && ifGap >= 0.85 && rHr >= 0.87 && rHr < 0.95)) {
      return SessionRunType.marathonSteady;
    }

    // 4. recovery (CR)
    if (lap.lapPhase == LapPhase.rest || lap.lapPhase == LapPhase.recovery) {
      if (ifGap < 0.80) {
        return SessionRunType.recovery;
      }
    } else {
      if (ifGap < 0.78 && (!isHrSteadyEligible || rHr < 0.80)) {
        return SessionRunType.recovery;
      }
    }

    // 5. easyAerobic (CL) fallback
    return SessionRunType.easyAerobic;
  }

  /// Single O(N) pass computing auto-detected run type, GAP pace, and mean HR
  /// across ALL [editableLaps] while preserving full-activity neighbor context.
  Map<int, LapQuickDetection> detectPerLapRunTypes({
    required List<EditableLap> editableLaps,
    required List<CleanedRecordData> fullCleaned,
    required RunnerProfile profile,
    List<int>? precomputedOwners,
  }) {
    if (editableLaps.isEmpty) return const {};

    final k = editableLaps.length;
    final posByLapIndex = <int, int>{
      for (int i = 0; i < k; i++) editableLaps[i].lapIndex: i,
    };

    final activeCount = List<int>.filled(k, 0);
    final activeSec = List<double>.filled(k, 0.0);
    final movingDistM = List<double>.filled(k, 0.0);
    final movingSec = List<double>.filled(k, 0.0);
    final speedSum = List<double>.filled(k, 0.0);
    final speedCount = List<int>.filled(k, 0);
    final gcfSum = List<double>.filled(k, 0.0);
    final activeHrSum = List<double>.filled(k, 0.0);
    final activeHrCount = List<int>.filled(k, 0);
    final firstActiveElapsed = List<double>.filled(k, 0.0);
    final lastActiveElapsed = List<double>.filled(k, 0.0);
    final prevActiveDist = List<double>.filled(k, 0.0);

    final allCount = List<int>.filled(k, 0);
    final firstAllElapsed = List<double>.filled(k, 0.0);
    final lastAllElapsed = List<double>.filled(k, 0.0);
    final allHrSum = List<double>.filled(k, 0.0);
    final allHrCount = List<int>.filled(k, 0);

    final owners = precomputedOwners ??
        const ActivityPhaseFilterService()
            .assignRecordsToLaps(editableLaps, fullCleaned);

    for (int i = 0; i < fullCleaned.length; i++) {
      final pos = posByLapIndex[owners[i]];
      if (pos == null) continue;
      final r = fullCleaned[i];

      if (allCount[pos] == 0) {
        firstAllElapsed[pos] = r.elapsedSec;
      }
      lastAllElapsed[pos] = r.elapsedSec;
      allCount[pos]++;
      if (r.heartRateBpm != null) {
        allHrSum[pos] += r.heartRateBpm!;
        allHrCount[pos]++;
      }

      if (!r.isRunningActive) continue;

      if (activeCount[pos] == 0) {
        firstActiveElapsed[pos] = r.elapsedSec;
        activeSec[pos] += 1.0;
      } else {
        final dt = r.elapsedSec - lastActiveElapsed[pos];
        activeSec[pos] += dt.clamp(0.0, 5.0);
        if (dt > 0.0 && dt <= 3.0) {
          final dd = r.distanceM - prevActiveDist[pos];
          if (dd >= 0.0) {
            movingDistM[pos] += dd;
            movingSec[pos] += dt;
          }
        }
      }
      lastActiveElapsed[pos] = r.elapsedSec;
      prevActiveDist[pos] = r.distanceM;
      activeCount[pos]++;

      if (r.speedMs > 0.1) {
        speedSum[pos] += r.speedMs;
        speedCount[pos]++;
      }
      gcfSum[pos] += BiomechanicsEngine.computeGradeCostFactor(r.gradePercent);
      if (r.heartRateBpm != null) {
        activeHrSum[pos] += r.heartRateBpm!;
        activeHrCount[pos]++;
      }
    }

    final stubs = <SplitSummary>[];
    for (int pos = 0; pos < k; pos++) {
      final lap = editableLaps[pos];
      final distM = lap.distanceM;
      final actN = activeCount[pos];

      if (actN > 0) {
        final rawElapsed = math.max(
          1.0,
          lastActiveElapsed[pos] - firstActiveElapsed[pos],
        );
        final double avgSpeed;
        if (movingSec[pos] >= 5.0 && movingDistM[pos] > 5.0) {
          avgSpeed = movingDistM[pos] / movingSec[pos];
        } else if (speedCount[pos] > 0) {
          avgSpeed = speedSum[pos] / speedCount[pos];
        } else {
          avgSpeed = distM > 0.0 ? distM / rawElapsed : 0.0;
        }
        final durationSec = avgSpeed > 0.1
            ? (distM > 0.0 ? distM / avgSpeed : rawElapsed)
            : rawElapsed;
        final avgPace = avgSpeed > 0.1 ? 1000.0 / avgSpeed : 0.0;
        final meanGcf = gcfSum[pos] / actN;
        final avgGapSpeed = meanGcf > 0.0 ? avgSpeed * meanGcf : avgSpeed;
        final avgGapPace = avgGapSpeed > 0.1 ? 1000.0 / avgGapSpeed : 0.0;
        final avgHr = activeHrCount[pos] > 0
            ? activeHrSum[pos] / activeHrCount[pos]
            : null;

        stubs.add(SplitSummary(
          splitIndex: lap.lapIndex,
          name: 'Lap ${lap.lapIndex}',
          isGarminLap: true,
          originalLapIndex: lap.lapIndex,
          startDistanceM: lap.startDistanceM,
          endDistanceM: lap.endDistanceM,
          distanceM: distM,
          lapPhase: lap.phase,
          durationSec: durationSec,
          avgSpeedMs: avgSpeed,
          avgPaceSecPerKm: avgPace,
          avgGapSpeedMs: avgGapSpeed,
          avgGapPaceSecPerKm: avgGapPace,
          avgGradePercent: 0.0,
          avgHeartRateBpm: avgHr,
          activeRunningSec: activeSec[pos],
          activeSampleCount: actN,
        ));
      } else {
        final durationSec = allCount[pos] >= 2
            ? math.max(1.0, lastAllElapsed[pos] - firstAllElapsed[pos])
            : (allCount[pos] == 1 ? 1.0 : 0.0);
        final avgSpeed =
            durationSec > 0.0 && distM > 0.0 ? distM / durationSec : 0.0;
        final avgPace = avgSpeed > 0.1 ? 1000.0 / avgSpeed : 0.0;
        final avgHr =
            allHrCount[pos] > 0 ? allHrSum[pos] / allHrCount[pos] : null;
        stubs.add(SplitSummary(
          splitIndex: lap.lapIndex,
          name: 'Lap ${lap.lapIndex}',
          isGarminLap: true,
          originalLapIndex: lap.lapIndex,
          startDistanceM: lap.startDistanceM,
          endDistanceM: lap.endDistanceM,
          distanceM: distM,
          lapPhase: lap.phase,
          durationSec: durationSec,
          avgSpeedMs: avgSpeed,
          avgPaceSecPerKm: avgPace,
          avgGapSpeedMs: avgSpeed,
          avgGapPaceSecPerKm: avgPace,
          avgGradePercent: 0.0,
          avgHeartRateBpm: avgHr,
          activeRunningSec: 0.0,
          activeSampleCount: 0,
        ));
      }
    }

    final result = <int, LapQuickDetection>{};
    for (int pos = 0; pos < k; pos++) {
      final stub = stubs[pos];
      final detected = detectLapRunType(
        lap: stub,
        previousLap: pos > 0 ? stubs[pos - 1] : null,
        nextLap: pos + 1 < k ? stubs[pos + 1] : null,
        profile: profile,
      );
      result[stub.splitIndex] = LapQuickDetection(
        lapIndex: stub.splitIndex,
        autoDetectedRunType: detected,
        avgGapPaceSecPerKm: stub.avgGapPaceSecPerKm,
        avgHeartRateBpm: stub.avgHeartRateBpm,
        activeSampleCount: stub.activeSampleCount,
      );
    }
    return result;
  }

  /// Smart Multi-Intensity Auto-Activation (§16.2.1).
  RunTypeMode detectRecommendedRunTypeMode({
    required SessionRunType autoDetectedSessionRunType,
    required List<SplitSummary> includedLaps,
    required RunnerProfile profile,
  }) {
    // 1. Minimum Lap Guard
    if (includedLaps.length < 2) {
      return RunTypeMode.singleSession;
    }

    // 2. Long Run Protection Guard
    if (autoDetectedSessionRunType == SessionRunType.longRun) {
      return RunTypeMode.singleSession;
    }

    // 3. Condition A — Mixed Structural Phases
    final hasActive = includedLaps.any((l) => l.lapPhase == LapPhase.active);
    final hasNonActive = includedLaps.any((l) =>
        l.lapPhase == LapPhase.warmup ||
        l.lapPhase == LapPhase.rest ||
        l.lapPhase == LapPhase.recovery ||
        l.lapPhase == LapPhase.cooldown);
    if (hasActive && hasNonActive) {
      return RunTypeMode.perLap;
    }

    // 4. Condition B — Qualifying Multi-Intensity Heterogeneity
    final posLaps = <SplitSummary>[];
    final posIndices = <int>[];
    double totalDist = 0.0;
    for (int i = 0; i < includedLaps.length; i++) {
      final l = includedLaps[i];
      if (l.distanceM > 0.0) {
        posLaps.add(l);
        posIndices.add(i);
        totalDist += l.distanceM;
      }
    }
    if (posLaps.length < 2 || totalDist <= 0.0) {
      return RunTypeMode.singleSession;
    }

    final vLt = profile.thresholdSpeedMs > 0.1
        ? profile.thresholdSpeedMs
        : (1000.0 / 275.0);
    final distByType = <SessionRunType, double>{};
    final runIfWeightedByType = <SessionRunType, double>{};
    final runDistByType = <SessionRunType, double>{};
    final allIfWeightedByType = <SessionRunType, double>{};

    for (int idx = 0; idx < posLaps.length; idx++) {
      final l = posLaps[idx];
      final origIdx = posIndices[idx];
      final autoType = l.autoDetectedRunType ??
          detectLapRunType(
            lap: l,
            previousLap: origIdx > 0 ? includedLaps[origIdx - 1] : null,
            nextLap: origIdx + 1 < includedLaps.length
                ? includedLaps[origIdx + 1]
                : null,
            profile: profile,
          );
      final vGap = l.avgGapSpeedMs > 0.1 ? l.avgGapSpeedMs : l.avgSpeedMs;
      final ifGap = vGap / vLt;

      distByType[autoType] = (distByType[autoType] ?? 0.0) + l.distanceM;
      allIfWeightedByType[autoType] =
          (allIfWeightedByType[autoType] ?? 0.0) + (ifGap * l.distanceM);
      if (l.avgSpeedMs >= 1.80 && l.durationSec >= 15.0) {
        runIfWeightedByType[autoType] =
            (runIfWeightedByType[autoType] ?? 0.0) + (ifGap * l.distanceM);
        runDistByType[autoType] =
            (runDistByType[autoType] ?? 0.0) + l.distanceM;
      }
    }

    final maxDomainDist = distByType.values.reduce(math.max);
    final fSecondary = 1.0 - (maxDomainDist / totalDist);
    if (fSecondary < 0.20) {
      return RunTypeMode.singleSession;
    }

    final qualifying = <SessionRunType>[
      for (final e in distByType.entries)
        if ((e.value / totalDist) >= 0.15) e.key,
    ];
    if (qualifying.length < 2) {
      return RunTypeMode.singleSession;
    }

    double minMeanIf = double.infinity;
    double maxMeanIf = -double.infinity;
    for (final t in qualifying) {
      final rDist = runDistByType[t] ?? 0.0;
      final meanIf = rDist > 0.0
          ? (runIfWeightedByType[t]! / rDist)
          : (allIfWeightedByType[t]! / distByType[t]!);
      if (meanIf < minMeanIf) minMeanIf = meanIf;
      if (meanIf > maxMeanIf) maxMeanIf = meanIf;
    }

    final deltaIfQualifying = maxMeanIf - minMeanIf;
    if (deltaIfQualifying >= 0.14) {
      return RunTypeMode.perLap;
    }
    return RunTypeMode.singleSession;
  }

  SessionRunType detectDefaultRunType({
    required RawFitActivity raw,
    required List<SamplePoint> activeSamples,
    required List<SplitSummary> laps,
    required RunnerProfile profile,
    List<EditableLap> fullEditableLaps = const [],
    double? analyzedDistanceM,
    double? analyzedActiveSec,
  }) {
    if (activeSamples.isEmpty) {
      return SessionRunType.easyAerobic;
    }

    final vLT = profile.thresholdSpeedMs > 0.1
        ? profile.thresholdSpeedMs
        : (1000.0 / 275.0);
    final lthr = profile.lthr > 0 ? profile.lthr.toDouble() : 165.0;

    final totalActiveSec = analyzedActiveSec ?? activeSamples.length.toDouble();
    final tMin = totalActiveSec / 60.0;
    final distM = analyzedDistanceM ??
        math.max(0.0, activeSamples.last.distanceM - activeSamples.first.distanceM);
    final distKm = distM / 1000.0;

    // Step 2 (Top): Discontinuity-aware Structured Active-Bout Rules 0A / 0B / 0C (§10.4.3)
    final activeWorkLaps =
        laps.where((l) => l.lapPhase == LapPhase.active).toList();
    final restRecoveryLaps = laps
        .where((l) =>
            l.lapPhase == LapPhase.rest || l.lapPhase == LapPhase.recovery)
        .toList();

    bool hasInterleavedRestInFullSession = restRecoveryLaps.isNotEmpty;
    if (!hasInterleavedRestInFullSession &&
        activeWorkLaps.length >= 2 &&
        fullEditableLaps.isNotEmpty) {
      final minActiveIdx = activeWorkLaps
          .map((l) => l.originalLapIndex ?? l.splitIndex)
          .reduce(math.min);
      final maxActiveIdx = activeWorkLaps
          .map((l) => l.originalLapIndex ?? l.splitIndex)
          .reduce(math.max);
      hasInterleavedRestInFullSession = fullEditableLaps.any((lap) =>
          lap.lapIndex > minActiveIdx &&
          lap.lapIndex < maxActiveIdx &&
          (lap.phase == LapPhase.rest || lap.phase == LapPhase.recovery));
    }

    final isNonContiguousActiveBouts = activeWorkLaps.length >= 2 &&
        activeWorkLaps.map((l) => l.segmentId).toSet().length >= 2;

    if (activeWorkLaps.length >= 2 &&
        (hasInterleavedRestInFullSession || isNonContiguousActiveBouts)) {
      double totalWeight = 0.0;
      double weightedGapSpeedSum = 0.0;
      double hrWeight = 0.0;
      double weightedHrSum = 0.0;
      double totalBoutDistM = 0.0;

      for (final lap in activeWorkLaps) {
        final w = lap.distanceM > 0.0
            ? lap.distanceM
            : (lap.durationSec > 0.0 && lap.avgSpeedMs > 0.0
                ? lap.durationSec * lap.avgSpeedMs
                : 1.0);
        final gapV =
            lap.avgGapSpeedMs > 0.1 ? lap.avgGapSpeedMs : lap.avgSpeedMs;
        weightedGapSpeedSum += gapV * w;
        totalWeight += w;
        totalBoutDistM += lap.distanceM;
        if (lap.avgHeartRateBpm != null) {
          weightedHrSum += lap.avgHeartRateBpm! * w;
          hrWeight += w;
        }
      }

      final vGapWork =
          totalWeight > 0.0 ? weightedGapSpeedSum / totalWeight : 0.0;
      final ifWork = vGapWork / vLT;
      final rHrWork = hrWeight > 0.0 ? (weightedHrSum / hrWeight) / lthr : 0.82;
      final meanBoutDistM = totalBoutDistM / activeWorkLaps.length;

      // Rule 0A
      if (ifWork >= 1.04 || (meanBoutDistM <= 1200.0 && ifWork >= 1.01)) {
        return SessionRunType.intervalSpeed;
      }
      // Rule 0B
      if ((ifWork >= 0.95 && ifWork < 1.04) ||
          (ifWork >= 0.92 && rHrWork >= 0.94)) {
        return SessionRunType.tempoThreshold;
      }
      // Rule 0C: fall through to Rules 2-6 evaluated on work-bout IF & HR
      return _evaluateRules2To6(
        distKm: distKm,
        tMin: tMin,
        ifGap: ifWork,
        rHr: rHrWork,
      );
    }

    final gapSpeeds = activeSamples
        .map((s) => s.gapSpeedMs)
        .whereType<double>()
        .where((v) => v > 0.1)
        .toList();
    final defaultSpeeds = activeSamples
        .map((s) => s.speedMs)
        .where((v) => v > 0.1)
        .toList();
    final avgGapSpeed = gapSpeeds.isNotEmpty
        ? gapSpeeds.reduce((a, b) => a + b) / gapSpeeds.length
        : (defaultSpeeds.isNotEmpty
            ? defaultSpeeds.reduce((a, b) => a + b) / defaultSpeeds.length
            : 3.0);

    final ifGap = avgGapSpeed / vLT;

    // Discontinuity-clamped NGP (§10.4.2)
    final ngpSpeed = _computeNgp(activeSamples);
    final vi = avgGapSpeed > 0.05 ? ngpSpeed / avgGapSpeed : 1.0;

    // Heart rate ratio
    final hrValues =
        activeSamples.map((s) => s.heartRateBpm).whereType<double>().toList();
    final avgHr = hrValues.isNotEmpty
        ? hrValues.reduce((a, b) => a + b) / hrValues.length
        : null;
    final rHr = avgHr != null ? avgHr / lthr : 0.82;

    // Discontinuity-clamped 30s rolling speed CV (§10.4.2)
    final speeds30s = <double>[];
    int blockStart = 0;
    while (blockStart < activeSamples.length) {
      final segId = activeSamples[blockStart].segmentId;
      int blockEnd = blockStart;
      while (blockEnd + 1 < activeSamples.length &&
          activeSamples[blockEnd + 1].segmentId == segId) {
        blockEnd++;
      }
      for (int i = blockStart; i <= blockEnd; i += 15) {
        final end = math.min(blockEnd + 1, i + 30);
        double sum = 0.0;
        for (int k = i; k < end; k++) {
          sum += activeSamples[k].speedMs;
        }
        final len = end - i;
        if (len > 0) {
          speeds30s.add(sum / len);
        }
      }
      blockStart = blockEnd + 1;
    }

    double cvSpeed = 0.0;
    if (speeds30s.length > 2) {
      final meanSpeed = speeds30s.reduce((a, b) => a + b) / speeds30s.length;
      if (meanSpeed > 0.1) {
        final variance = speeds30s
                .map((s) => math.pow(s - meanSpeed, 2))
                .reduce((a, b) => a + b) /
            speeds30s.length;
        cvSpeed = math.sqrt(variance) / meanSpeed;
      }
    }

    // 95th percentile speed
    final sortedSpeeds = activeSamples.map((s) => s.speedMs).toList()..sort();
    final p95Idx =
        (sortedSpeeds.length * 0.95).clamp(0, sortedSpeeds.length - 1).toInt();
    final vP95 = sortedSpeeds[p95Idx];
    final ifP95 = vP95 / vLT;

    // Bimodal laps check
    int bimodalLaps = 0;
    if (laps.length >= 4) {
      int workLaps = 0;
      int recLaps = 0;
      for (final l in laps) {
        if (l.avgSpeedMs >= 1.03 * vLT) workLaps++;
        if (l.avgSpeedMs <= 0.82 * vLT) recLaps++;
      }
      bimodalLaps = math.min(workLaps, recLaps);
    }

    // Decision Tree Step 2: Ordered Top-to-Bottom + Rule 1B suprathreshold guard (§10.4.3)
    if ((cvSpeed >= 0.14 && ifP95 >= 1.04) ||
        (vi >= 1.06 && ifP95 >= 1.04) ||
        (bimodalLaps >= 3) ||
        (ifGap >= 1.06 && tMin <= 25.0)) {
      return SessionRunType.intervalSpeed;
    }

    return _evaluateRules2To6(
      distKm: distKm,
      tMin: tMin,
      ifGap: ifGap,
      rHr: rHr,
    );
  }

  SessionRunType _evaluateRules2To6({
    required double distKm,
    required double tMin,
    required double ifGap,
    required double rHr,
  }) {
    // 2. long_run
    if ((distKm >= 16.0 || tMin >= 75.0) && (ifGap < 0.96)) {
      return SessionRunType.longRun;
    }

    // 3. tempo_threshold
    if (ifGap >= 0.96 || (ifGap >= 0.93 && rHr >= 0.95)) {
      return SessionRunType.tempoThreshold;
    }

    // 4. marathon_steady
    if ((ifGap >= 0.88 && ifGap < 0.96) ||
        (ifGap >= 0.85 && rHr >= 0.87 && rHr < 0.95)) {
      return SessionRunType.marathonSteady;
    }

    // 5. recovery
    if (ifGap < 0.78 && rHr < 0.78 && tMin <= 55.0) {
      return SessionRunType.recovery;
    }

    // 6. easy_aerobic (default fallback)
    return SessionRunType.easyAerobic;
  }

  static double _computeNgp(List<SamplePoint> activeSamples) {
    final n = activeSamples.length;
    if (n == 0) return 0.0;

    final blockStarts = List<int>.filled(n, 0);
    final blockEnds = List<int>.filled(n, n - 1);
    int bStart = 0;
    for (int i = 1; i <= n; i++) {
      if (i == n || activeSamples[i].segmentId != activeSamples[bStart].segmentId) {
        final bEnd = i - 1;
        for (int k = bStart; k <= bEnd; k++) {
          blockStarts[k] = bStart;
          blockEnds[k] = bEnd;
        }
        bStart = i;
      }
    }

    double sum4th = 0.0;
    for (int i = 0; i < n; i++) {
      final start = math.max(blockStarts[i], i - 15);
      final end = math.min(blockEnds[i], i + 15);
      double gapSum = 0.0;
      for (int k = start; k <= end; k++) {
        gapSum += activeSamples[k].gapSpeedMs ?? activeSamples[k].speedMs;
      }
      final avgGap = gapSum / (end - start + 1);
      sum4th += math.pow(avgGap, 4);
    }
    return math.pow(sum4th / n, 0.25).toDouble();
  }
}
