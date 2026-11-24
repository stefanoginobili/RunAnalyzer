import 'dart:math' as math;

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
  }) {
    if (activeSamples.isEmpty) {
      return SessionRunType.easyAerobic;
    }

    final vLT = profile.thresholdSpeedMs > 0.1 ? profile.thresholdSpeedMs : (1000.0 / 275.0);
    final lthr = profile.lthr > 0 ? profile.lthr.toDouble() : 165.0;

    final totalActiveSec = activeSamples.length.toDouble();
    final tMin = totalActiveSec / 60.0;
    final distKm = (activeSamples.last.distanceM - activeSamples.first.distanceM) / 1000.0;

    final gapSpeeds = activeSamples.map((s) => s.gapSpeedMs).whereType<double>().where((v) => v > 0.1).toList();
    final defaultSpeeds = activeSamples.map((s) => s.speedMs).whereType<double>().where((v) => v > 0.1).toList();
    final avgGapSpeed = gapSpeeds.isNotEmpty
        ? gapSpeeds.reduce((a, b) => a + b) / gapSpeeds.length
        : (defaultSpeeds.isNotEmpty ? defaultSpeeds.reduce((a, b) => a + b) / defaultSpeeds.length : 3.0);

    final ifGap = avgGapSpeed / vLT;

    // NGP
    final ngpSpeed = _computeNgp(activeSamples);
    final vi = avgGapSpeed > 0.05 ? ngpSpeed / avgGapSpeed : 1.0;

    // Heart rate ratio
    final hrValues = activeSamples.map((s) => s.heartRateBpm).whereType<double>().toList();
    final avgHr = hrValues.isNotEmpty ? hrValues.reduce((a, b) => a + b) / hrValues.length : null;
    final rHr = avgHr != null ? avgHr / lthr : 0.82; // Fallback to easy aerobic HR ratio

    // 30s rolling speed CV
    final speeds30s = <double>[];
    for (int i = 0; i < activeSamples.length; i += 15) {
      final end = math.min(activeSamples.length, i + 30);
      final sub = activeSamples.sublist(i, end);
      if (sub.isNotEmpty) {
        final m = sub.map((s) => s.speedMs).reduce((a, b) => a + b) / sub.length;
        speeds30s.add(m);
      }
    }
    double cvSpeed = 0.0;
    if (speeds30s.length > 2) {
      final meanSpeed = speeds30s.reduce((a, b) => a + b) / speeds30s.length;
      if (meanSpeed > 0.1) {
        final variance = speeds30s.map((s) => math.pow(s - meanSpeed, 2)).reduce((a, b) => a + b) / speeds30s.length;
        cvSpeed = math.sqrt(variance) / meanSpeed;
      }
    }

    // 95th percentile speed
    final sortedSpeeds = activeSamples.map((s) => s.speedMs).toList()..sort();
    final p95Idx = (sortedSpeeds.length * 0.95).clamp(0, sortedSpeeds.length - 1).toInt();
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

    // Decision Tree Step 2: Ordered Top-to-Bottom
    // 1. interval_speed
    if ((cvSpeed >= 0.14 && ifP95 >= 1.04) || (vi >= 1.06 && ifP95 >= 1.04) || (bimodalLaps >= 3)) {
      return SessionRunType.intervalSpeed;
    }

    // 2. long_run
    if ((distKm >= 16.0 || tMin >= 75.0) && (ifGap < 0.96)) {
      return SessionRunType.longRun;
    }

    // 3. tempo_threshold
    if (ifGap >= 0.96 || (ifGap >= 0.93 && rHr >= 0.95)) {
      return SessionRunType.tempoThreshold;
    }

    // 4. marathon_steady
    if ((ifGap >= 0.88 && ifGap < 0.96) || (ifGap >= 0.85 && rHr >= 0.87 && rHr < 0.95)) {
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
    if (activeSamples.isEmpty) return 0.0;
    double sum4th = 0.0;
    int count = 0;
    for (int i = 0; i < activeSamples.length; i++) {
      final start = math.max(0, i - 15);
      final end = math.min(activeSamples.length - 1, i + 15);
      final win = activeSamples.sublist(start, end + 1);
      final avgGap = win.map((w) => w.gapSpeedMs ?? w.speedMs).reduce((a, b) => a + b) / win.length;
      sum4th += math.pow(avgGap, 4);
      count++;
    }
    if (count == 0) return 0.0;
    return math.pow(sum4th / count, 0.25).toDouble();
  }
}
