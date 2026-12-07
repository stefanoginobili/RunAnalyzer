import 'dart:math' as math;

import '../models/editable_lap.dart';
import '../models/raw_fit_activity.dart';
import '../models/runner_profile.dart';
import '../models/sample_point.dart';
import '../models/session_run_type.dart';
import '../models/split_summary.dart';

class RunTypeDetector {
  const RunTypeDetector();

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
