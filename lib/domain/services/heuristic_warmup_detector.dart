import 'dart:math' as math;

import '../models/heuristic_phase_detection.dart';
import '../models/raw_fit_activity.dart';
import 'biomechanics_engine.dart';
import 'signal_cleaner.dart';

class _ActiveBin {
  final int index;
  final double dStart;
  final double dEnd;
  final double tauStart;
  final double tauEnd;
  final double vGap;
  final double? hr;

  const _ActiveBin({
    required this.index,
    required this.dStart,
    required this.dEnd,
    required this.tauStart,
    required this.tauEnd,
    required this.vGap,
    this.hr,
  });

  double get tauMidMin => (0.5 * (tauStart + tauEnd)) / 60.0;
}

enum _WarmupRuleHit { none, coupled, paceGuided, hrGuided, kinematic }

enum _CooldownRuleHit { none, coupled, hrGuided, jogDown, kinematic }

class RawActivityTotals {
  final double distanceM;
  final double elapsedSec;
  final double activeSec;

  const RawActivityTotals({
    required this.distanceM,
    required this.elapsedSec,
    required this.activeSec,
  });
}

/// Retains §7.2's 30s active-bin GAP+HR estimator, Anti-Fatigue Guard,
/// and raw FIT lap boundary resolution for Sprint 7 heuristic lap tagging.
class HeuristicWarmupDetector {
  const HeuristicWarmupDetector();

  RawActivityTotals computeRawTotals(List<CleanedRecordData> fullCleaned) {
    if (fullCleaned.isEmpty) {
      return const RawActivityTotals(
        distanceM: 0.0,
        elapsedSec: 0.0,
        activeSec: 0.0,
      );
    }
    final dists = computeMonotonicDistances(fullCleaned);
    final cumActive = computeCumulativeActiveSec(fullCleaned);
    return RawActivityTotals(
      distanceM: dists.last,
      elapsedSec: fullCleaned.last.elapsedSec,
      activeSec: cumActive.last,
    );
  }

  List<ResolvedRawLap> resolveRawLapBoundaries(
    RawFitActivity raw,
    List<CleanedRecordData> fullCleaned,
  ) {
    if (raw.laps.isEmpty) return const [];

    final dists = computeMonotonicDistances(fullCleaned);
    final rawTotalDist = dists.isNotEmpty
        ? dists.last
        : raw.laps.fold<double>(0.0, (sum, l) => sum + l.totalDistanceM);
    final rawTotalElapsed = fullCleaned.isNotEmpty
        ? fullCleaned.last.elapsedSec
        : raw.laps.fold<double>(0.0, (sum, l) => sum + l.totalElapsedTimeSec);

    final bool canUseTimestamps = fullCleaned.isNotEmpty &&
        raw.laps.every((l) => l.endTime != null) &&
        !raw.laps.first.endTime!.isBefore(
            fullCleaned.first.timestamp.subtract(const Duration(seconds: 5))) &&
        !raw.laps.first.endTime!.isAfter(
            fullCleaned.last.timestamp.add(const Duration(seconds: 120)));

    final resolved = <ResolvedRawLap>[];
    double prevEndDist = 0.0;
    double prevEndElapsed = 0.0;

    for (int k = 0; k < raw.laps.length; k++) {
      final lap = raw.laps[k];
      final originalLapIndex = lap.lapIndex > 0 ? lap.lapIndex : (k + 1);
      final double startDist = k == 0 ? 0.0 : prevEndDist;
      final double startElapsed = k == 0 ? 0.0 : prevEndElapsed;

      double endDist;
      double endElapsed;

      if (canUseTimestamps && lap.endTime != null) {
        final tsLookup = _lookupByTimestamp(fullCleaned, dists, lap.endTime!);
        endDist = tsLookup.$1.clamp(startDist, rawTotalDist);
        endElapsed = tsLookup.$2.clamp(startElapsed, rawTotalElapsed);
        if (k == raw.laps.length - 1 && (rawTotalDist - endDist).abs() <= 25.0) {
          endDist = rawTotalDist;
          endElapsed = rawTotalElapsed;
        }
      } else {
        final dur = lap.totalElapsedTimeSec > 0
            ? lap.totalElapsedTimeSec
            : lap.totalTimerTimeSec;
        endDist = (startDist + lap.totalDistanceM).clamp(startDist, rawTotalDist);
        endElapsed = (startElapsed + dur).clamp(startElapsed, rawTotalElapsed);
      }

      final phase = _resolveLapPhase(raw, lap);
      resolved.add(ResolvedRawLap(
        rawLap: lap,
        originalLapIndex: originalLapIndex,
        rawStartDistanceM: startDist,
        rawEndDistanceM: endDist,
        rawStartElapsedSec: startElapsed,
        rawEndElapsedSec: endElapsed,
        resolvedPhase: phase,
      ));

      prevEndDist = endDist;
      prevEndElapsed = endElapsed;
    }

    return resolved;
  }

  HeuristicPhaseSuggestion detect({
    required RawFitActivity raw,
    required List<CleanedRecordData> fullCleaned,
  }) {
    final resolvedLaps = resolveRawLapBoundaries(raw, fullCleaned);
    final totals = computeRawTotals(fullCleaned);

    final baseNoSuggestion = HeuristicPhaseSuggestion(
      rawTotalDistanceM: totals.distanceM,
      rawTotalElapsedSec: totals.elapsedSec,
      rawTotalActiveSec: totals.activeSec,
      confidence: HeuristicConfidence.high,
      workoutName: raw.workout?.name,
      workoutTargetModality: raw.workoutTargetModality,
      resolvedRawLaps: resolvedLaps,
    );

    if (fullCleaned.isEmpty ||
        totals.activeSec < 1200.0 ||
        totals.distanceM < 3000.0) {
      return baseNoSuggestion;
    }

    final bins = _build30sActiveBins(fullCleaned);
    if (bins.length < 10) {
      return baseNoSuggestion;
    }

    final activeTotal = fullCleaned.where((r) => r.isRunningActive).length;
    final activeWithHr = fullCleaned
        .where((r) => r.isRunningActive && r.heartRateBpm != null)
        .length;
    bool hasValidHr = activeTotal > 0 && (activeWithHr / activeTotal) >= 0.70;

    final mCount = bins.length;
    final coreStart = (0.25 * mCount).floor().clamp(0, mCount - 1);
    final coreEnd = (0.75 * mCount).ceil().clamp(coreStart + 1, mCount);
    final lateStart = (0.55 * mCount).floor().clamp(0, mCount - 1);
    final lateEnd = (0.78 * mCount).ceil().clamp(lateStart + 1, mCount);

    final coreSpeeds = [for (int j = coreStart; j < coreEnd; j++) bins[j].vGap];
    final lateSpeeds = [for (int j = lateStart; j < lateEnd; j++) bins[j].vGap];
    final vCore = _median(coreSpeeds);
    final sigmaV = math.max(0.08, 1.4826 * _mad(coreSpeeds, vCore));
    final vLate = _median(lateSpeeds);

    double hCore = 0.0;
    double sigmaH = 3.0;
    double hLate = 0.0;
    if (hasValidHr) {
      final coreHrs = [
        for (int j = coreStart; j < coreEnd; j++)
          if (bins[j].hr != null) bins[j].hr!,
      ];
      final lateHrs = [
        for (int j = lateStart; j < lateEnd; j++)
          if (bins[j].hr != null) bins[j].hr!,
      ];
      if (coreHrs.isEmpty || lateHrs.isEmpty) {
        hasValidHr = false;
      } else {
        hCore = _median(coreHrs);
        sigmaH = math.max(3.0, 1.4826 * _mad(coreHrs, hCore));
        hLate = _median(lateHrs);
      }
    }

    final rawTotalActive = totals.activeSec;
    final rawTotalDist = totals.distanceM;
    final tauWuMax = math.min(1200.0, 0.25 * rawTotalActive);
    final dWuMax = math.min(3500.0, 0.25 * rawTotalDist);
    final tauCdMax = math.min(1200.0, 0.25 * rawTotalActive);
    final dCdMax = math.min(3500.0, 0.25 * rawTotalDist);

    // Leading Warm-Up Classification (§7.2.3)
    final wuHorizonBins = <_ActiveBin>[];
    for (final b in bins) {
      if (b.tauEnd <= tauWuMax && b.dEnd <= dWuMax) {
        wuHorizonBins.add(b);
      } else {
        break;
      }
    }

    final wuHits = List<_WarmupRuleHit>.filled(
      wuHorizonBins.length,
      _WarmupRuleHit.none,
    );
    for (int j = 0; j < wuHorizonBins.length; j++) {
      final b = wuHorizonBins[j];
      final deltaV = vCore > 0.0 ? (vCore - b.vGap) / vCore : 0.0;
      if (hasValidHr && b.hr != null) {
        final deltaH = hCore - b.hr!;
        final rule1 = deltaV >= 0.035 && deltaH >= 6.0;
        final rule2 = deltaV >= 0.070 && deltaH >= 2.0;
        final rule3 =
            deltaH >= math.max(12.0, 2.2 * sigmaH) && b.vGap <= 1.02 * vCore;
        if (rule1) {
          wuHits[j] = _WarmupRuleHit.coupled;
        } else if (rule2) {
          wuHits[j] = _WarmupRuleHit.paceGuided;
        } else if (rule3) {
          wuHits[j] = _WarmupRuleHit.hrGuided;
        }
      } else {
        if (deltaV >= 0.060 && b.vGap <= (vCore - 1.2 * sigmaV)) {
          wuHits[j] = _WarmupRuleHit.kinematic;
        }
      }
    }

    int wuStopIdx = wuHorizonBins.length;
    int consecFalseWu = 0;
    for (int j = 0; j < wuHorizonBins.length; j++) {
      if (wuHits[j] != _WarmupRuleHit.none) {
        consecFalseWu = 0;
      } else {
        consecFalseWu++;
        if (consecFalseWu == 2) {
          wuStopIdx = j - 1;
          break;
        }
      }
    }
    while (wuStopIdx > 0 && wuHits[wuStopIdx - 1] == _WarmupRuleHit.none) {
      wuStopIdx--;
    }

    bool acceptedWu = false;
    double dWu = 0.0;
    HeuristicSignalReason startReason = HeuristicSignalReason.none;
    bool wuHasCoupled = false;
    bool wuHasDualAgreement = false;
    if (wuStopIdx > 0) {
      final lastWuBin = wuHorizonBins[wuStopIdx - 1];
      if (lastWuBin.tauEnd >= 180.0 || lastWuBin.dEnd >= 500.0) {
        acceptedWu = true;
        dWu = lastWuBin.dEnd;
        final activeHits = wuHits.sublist(0, wuStopIdx);
        wuHasCoupled = activeHits.any((h) => h == _WarmupRuleHit.coupled);
        final hasPace = activeHits.any((h) => h == _WarmupRuleHit.paceGuided);
        final hasHr = activeHits.any((h) => h == _WarmupRuleHit.hrGuided);
        wuHasDualAgreement = wuHasCoupled || (hasPace && hasHr);
        if (wuHasCoupled || (hasPace && hasHr)) {
          startReason = HeuristicSignalReason.coupledPaceAndHr;
        } else if (hasPace) {
          startReason = HeuristicSignalReason.paceGuided;
        } else if (hasHr) {
          startReason = HeuristicSignalReason.hrGuided;
        } else {
          startReason = HeuristicSignalReason.kinematicFallback;
        }
      }
    }

    // Trailing Cool-Down Classification + Mandatory Anti-Fatigue Guard (§7.2.4)
    int cdHorizonStart = mCount;
    for (int j = mCount - 1; j >= 0; j--) {
      final b = bins[j];
      if ((rawTotalActive - b.tauStart) <= tauCdMax &&
          (rawTotalDist - b.dStart) <= dCdMax) {
        cdHorizonStart = j;
      } else {
        break;
      }
    }

    final cdLen = mCount - cdHorizonStart;
    final cdHits = List<_CooldownRuleHit>.filled(cdLen, _CooldownRuleHit.none);
    bool antiFatigueGuardTriggered = false;

    for (int offset = cdLen - 1; offset >= 0; offset--) {
      final j = cdHorizonStart + offset;
      final b = bins[j];
      final deltaV = vLate > 0.0 ? (vLate - b.vGap) / vLate : 0.0;

      if (hasValidHr && b.hr != null) {
        final deltaH = hLate - b.hr!;
        final hSlope = _trailingHrSlopeBpmPerMin(bins, j);

        if (deltaH <= 2.0) {
          final extremeJogDown = deltaV >= 0.18 && hSlope < -1.5;
          if (!extremeJogDown) {
            if (deltaV >= 0.050) {
              antiFatigueGuardTriggered = true;
            }
            cdHits[offset] = _CooldownRuleHit.none;
            continue;
          } else {
            cdHits[offset] = _CooldownRuleHit.jogDown;
            continue;
          }
        }

        final rule1 =
            deltaV >= 0.060 && deltaH >= math.max(5.0, 1.2 * sigmaH);
        final rule2 =
            deltaH >= math.max(10.0, 2.0 * sigmaH) && deltaV >= 0.030;
        final rule3 = deltaV >= 0.140 && deltaH >= 2.0 && hSlope < 0.0;
        if (rule1) {
          cdHits[offset] = _CooldownRuleHit.coupled;
        } else if (rule2) {
          cdHits[offset] = _CooldownRuleHit.hrGuided;
        } else if (rule3) {
          cdHits[offset] = _CooldownRuleHit.jogDown;
        }
      } else {
        if (deltaV >= 0.120 && b.vGap <= (vLate - 2.0 * sigmaV)) {
          cdHits[offset] = _CooldownRuleHit.kinematic;
        }
      }
    }

    bool acceptedCd = false;
    double dCd = rawTotalDist;
    HeuristicSignalReason endReason = HeuristicSignalReason.none;
    bool cdHasCoupled = false;
    bool cdHasDualAgreement = false;

    if (cdLen > 0 && cdHits.last != _CooldownRuleHit.none) {
      int cdStartOffset = 0;
      int consecFalseCd = 0;
      for (int offset = cdLen - 1; offset >= 0; offset--) {
        if (cdHits[offset] != _CooldownRuleHit.none) {
          consecFalseCd = 0;
        } else {
          consecFalseCd++;
          if (consecFalseCd == 2) {
            cdStartOffset = offset + 2;
            break;
          }
        }
      }
      while (cdStartOffset < cdLen &&
          cdHits[cdStartOffset] == _CooldownRuleHit.none) {
        cdStartOffset++;
      }

      if (cdStartOffset < cdLen) {
        final firstCdBin = bins[cdHorizonStart + cdStartOffset];
        if ((rawTotalActive - firstCdBin.tauStart) >= 180.0 ||
            (rawTotalDist - firstCdBin.dStart) >= 500.0) {
          acceptedCd = true;
          dCd = firstCdBin.dStart;
          final activeHits = cdHits.sublist(cdStartOffset);
          cdHasCoupled = activeHits.any((h) => h == _CooldownRuleHit.coupled);
          final hasHr = activeHits.any((h) => h == _CooldownRuleHit.hrGuided);
          final hasJog = activeHits.any((h) => h == _CooldownRuleHit.jogDown);
          cdHasDualAgreement = cdHasCoupled || (hasHr && hasJog);
          if (cdHasCoupled || (hasHr && hasJog)) {
            endReason = HeuristicSignalReason.coupledPaceAndHr;
          } else if (hasHr) {
            endReason = HeuristicSignalReason.hrGuided;
          } else if (hasJog) {
            endReason = HeuristicSignalReason.paceGuided;
          } else {
            endReason = HeuristicSignalReason.kinematicFallback;
          }
        }
      }
    }

    if (!acceptedWu && !acceptedCd) {
      return HeuristicPhaseSuggestion(
        rawTotalDistanceM: rawTotalDist,
        rawTotalElapsedSec: totals.elapsedSec,
        rawTotalActiveSec: rawTotalActive,
        confidence:
            hasValidHr ? HeuristicConfidence.high : HeuristicConfidence.low,
        workoutName: raw.workout?.name,
        workoutTargetModality: raw.workoutTargetModality,
        antiFatigueGuardTriggered: antiFatigueGuardTriggered,
        resolvedRawLaps: resolvedLaps,
      );
    }

    // Enforce Minimum Preserved Core Block (§7.2.2)
    final double candStart = acceptedWu ? dWu : 0.0;
    final double candEnd = acceptedCd ? dCd : rawTotalDist;
    if (candStart >= candEnd) {
      return HeuristicPhaseSuggestion(
        rawTotalDistanceM: rawTotalDist,
        rawTotalElapsedSec: totals.elapsedSec,
        rawTotalActiveSec: rawTotalActive,
        confidence: HeuristicConfidence.low,
        workoutName: raw.workout?.name,
        workoutTargetModality: raw.workoutTargetModality,
        antiFatigueGuardTriggered: antiFatigueGuardTriggered,
        resolvedRawLaps: resolvedLaps,
      );
    }

    final dists = computeMonotonicDistances(fullCleaned);
    final cumActive = computeCumulativeActiveSec(fullCleaned);
    final startActive = acceptedWu
        ? lookupByDistance(fullCleaned, dists, cumActive, candStart).$2
        : 0.0;
    final endActive = acceptedCd
        ? lookupByDistance(fullCleaned, dists, cumActive, candEnd).$2
        : rawTotalActive;

    final coreDist = candEnd - candStart;
    final coreActiveSec = math.max(0.0, endActive - startActive);
    final minCoreSec = math.max(900.0, 0.50 * rawTotalActive);
    final minCoreDist = math.max(2000.0, 0.50 * rawTotalDist);

    if (coreActiveSec < minCoreSec || coreDist < minCoreDist) {
      return HeuristicPhaseSuggestion(
        rawTotalDistanceM: rawTotalDist,
        rawTotalElapsedSec: totals.elapsedSec,
        rawTotalActiveSec: rawTotalActive,
        confidence: HeuristicConfidence.low,
        workoutName: raw.workout?.name,
        workoutTargetModality: raw.workoutTargetModality,
        antiFatigueGuardTriggered: antiFatigueGuardTriggered,
        resolvedRawLaps: resolvedLaps,
      );
    }

    final HeuristicConfidence confidence;
    if (!hasValidHr) {
      confidence = HeuristicConfidence.low;
    } else if ((acceptedWu && wuHasDualAgreement) ||
        (acceptedCd && cdHasDualAgreement)) {
      confidence = HeuristicConfidence.high;
    } else {
      confidence = HeuristicConfidence.medium;
    }

    return HeuristicPhaseSuggestion(
      suggestedWarmupEndDistanceM: acceptedWu ? candStart : null,
      suggestedCooldownStartDistanceM: acceptedCd ? candEnd : null,
      rawTotalDistanceM: rawTotalDist,
      rawTotalElapsedSec: totals.elapsedSec,
      rawTotalActiveSec: rawTotalActive,
      warmupActiveSec: acceptedWu ? startActive : 0.0,
      cooldownActiveSec:
          acceptedCd ? math.max(0.0, rawTotalActive - endActive) : 0.0,
      confidence: confidence,
      startReason:
          acceptedWu ? startReason : HeuristicSignalReason.none,
      endReason: acceptedCd ? endReason : HeuristicSignalReason.none,
      workoutName: raw.workout?.name,
      workoutTargetModality: raw.workoutTargetModality,
      hasSuggestedWarmup: acceptedWu,
      hasSuggestedCooldown: acceptedCd,
      antiFatigueGuardTriggered: antiFatigueGuardTriggered,
      resolvedRawLaps: resolvedLaps,
    );
  }

  static LapPhase _resolveLapPhase(RawFitActivity raw, RawLap lap) {
    final intensity = lap.intensity;
    if (intensity != null && intensity >= 0 && intensity <= 4) {
      return LapPhase.fromFitIntensity(intensity);
    }
    if (lap.wktStepIndex != null) {
      final step = raw.workoutStepByIndex(lap.wktStepIndex);
      if (step != null &&
          step.intensity != null &&
          step.intensity! >= 0 &&
          step.intensity! <= 4) {
        return LapPhase.fromFitIntensity(step.intensity);
      }
    }
    return LapPhase.fromFitIntensity(intensity);
  }

  static List<_ActiveBin> _build30sActiveBins(
    List<CleanedRecordData> fullCleaned,
  ) {
    final activeIndices = <int>[];
    for (int i = 0; i < fullCleaned.length; i++) {
      if (fullCleaned[i].isRunningActive) {
        activeIndices.add(i);
      }
    }
    if (activeIndices.isEmpty) return const [];

    final dists = computeMonotonicDistances(fullCleaned);
    final cumActive = computeCumulativeActiveSec(fullCleaned);

    final bins = <_ActiveBin>[];
    int cursor = 0;
    int binIdx = 0;

    while (cursor < activeIndices.length) {
      final startIdx = activeIndices[cursor];
      final double tau0 =
          cursor == 0 ? 0.0 : cumActive[activeIndices[cursor - 1]];
      final double d0 =
          cursor == 0 ? 0.0 : dists[activeIndices[cursor - 1]];

      final gapSpeeds = <double>[];
      final hrs = <double>[];

      double binDuration = 0.0;
      int endCursor = cursor;

      while (endCursor < activeIndices.length) {
        final rIdx = activeIndices[endCursor];
        final r = fullCleaned[rIdx];
        final dt = rIdx > 0
            ? (r.elapsedSec - fullCleaned[rIdx - 1].elapsedSec).clamp(0.0, 5.0)
            : 1.0;
        binDuration += dt;
        gapSpeeds.add(BiomechanicsEngine.computeGapSpeed(r.speedMs, r.gradePercent));
        if (r.heartRateBpm != null) {
          hrs.add(r.heartRateBpm!);
        }
        endCursor++;
        if (binDuration >= 30.0) {
          break;
        }
      }

      if (binDuration < 10.0 && bins.isNotEmpty && endCursor == activeIndices.length) {
        final prev = bins.removeLast();
        final lastIdx = activeIndices[endCursor - 1];
        final prevDur = math.max(1.0, prev.tauEnd - prev.tauStart);
        final totalDur = prevDur + binDuration;
        final mergedSpeed =
            (prev.vGap * prevDur + _mean(gapSpeeds) * binDuration) / totalDur;
        final mergedHr = hrs.isNotEmpty && prev.hr != null
            ? (prev.hr! * prevDur + _mean(hrs) * binDuration) / totalDur
            : (prev.hr ?? (hrs.isNotEmpty ? _mean(hrs) : null));
        bins.add(_ActiveBin(
          index: prev.index,
          dStart: prev.dStart,
          dEnd: dists[lastIdx],
          tauStart: prev.tauStart,
          tauEnd: cumActive[lastIdx],
          vGap: mergedSpeed,
          hr: mergedHr,
        ));
        break;
      }

      final lastIdx = activeIndices[endCursor - 1];
      bins.add(_ActiveBin(
        index: binIdx++,
        dStart: startIdx == 0 ? 0.0 : d0,
        dEnd: dists[lastIdx],
        tauStart: tau0,
        tauEnd: cumActive[lastIdx],
        vGap: _mean(gapSpeeds),
        hr: hrs.isNotEmpty ? _mean(hrs) : null,
      ));
      cursor = endCursor;
    }

    return bins;
  }

  static double _trailingHrSlopeBpmPerMin(List<_ActiveBin> bins, int fromIndex) {
    final start = math.min(fromIndex, math.max(0, bins.length - 2));
    final pts = <(double, double)>[];
    for (int k = start; k < bins.length; k++) {
      final hr = bins[k].hr;
      if (hr != null) {
        pts.add((bins[k].tauMidMin, hr));
      }
    }
    if (pts.length < 2) return 0.0;

    final meanT = pts.fold<double>(0.0, (s, p) => s + p.$1) / pts.length;
    final meanH = pts.fold<double>(0.0, (s, p) => s + p.$2) / pts.length;
    double num = 0.0;
    double den = 0.0;
    for (final p in pts) {
      final dt = p.$1 - meanT;
      num += dt * (p.$2 - meanH);
      den += dt * dt;
    }
    if (den <= 1e-9) return 0.0;
    return num / den;
  }

  static List<double> computeMonotonicDistances(
    List<CleanedRecordData> fullCleaned,
  ) {
    final n = fullCleaned.length;
    final dists = List<double>.filled(n, 0.0);
    double prev = 0.0;
    for (int i = 0; i < n; i++) {
      final d = fullCleaned[i].distanceM;
      if (d > prev) prev = d;
      dists[i] = prev;
    }
    return dists;
  }

  static List<double> computeCumulativeActiveSec(
    List<CleanedRecordData> fullCleaned,
  ) {
    final n = fullCleaned.length;
    final cum = List<double>.filled(n, 0.0);
    double total = 0.0;
    for (int i = 0; i < n; i++) {
      if (fullCleaned[i].isRunningActive) {
        final dt = i > 0
            ? (fullCleaned[i].elapsedSec - fullCleaned[i - 1].elapsedSec)
                .clamp(0.0, 5.0)
            : 1.0;
        total += dt;
      }
      cum[i] = total;
    }
    return cum;
  }

  static (double, double) lookupByDistance(
    List<CleanedRecordData> fullCleaned,
    List<double> dists,
    List<double> cumActive,
    double targetDist,
  ) {
    final n = fullCleaned.length;
    if (n == 0) return (0.0, 0.0);
    if (targetDist <= dists.first) {
      return (fullCleaned.first.elapsedSec, cumActive.first);
    }
    if (targetDist >= dists.last) {
      return (fullCleaned.last.elapsedSec, cumActive.last);
    }

    int lo = 0;
    int hi = n - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (dists[mid] < targetDist) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final idx = lo;
    if (idx == 0) {
      return (fullCleaned[0].elapsedSec, cumActive[0]);
    }
    final d0 = dists[idx - 1];
    final d1 = dists[idx];
    final span = d1 - d0;
    final frac = span > 1e-9 ? ((targetDist - d0) / span).clamp(0.0, 1.0) : 0.0;
    final elapsed = fullCleaned[idx - 1].elapsedSec +
        frac * (fullCleaned[idx].elapsedSec - fullCleaned[idx - 1].elapsedSec);
    final active = cumActive[idx - 1] +
        frac * (cumActive[idx] - cumActive[idx - 1]);
    return (elapsed, active);
  }

  static (double, double) _lookupByTimestamp(
    List<CleanedRecordData> fullCleaned,
    List<double> dists,
    DateTime targetTs,
  ) {
    final n = fullCleaned.length;
    if (n == 0) return (0.0, 0.0);
    final targetMs = targetTs.millisecondsSinceEpoch;
    final firstMs = fullCleaned.first.timestamp.millisecondsSinceEpoch;
    final lastMs = fullCleaned.last.timestamp.millisecondsSinceEpoch;
    if (targetMs <= firstMs) {
      return (dists.first, fullCleaned.first.elapsedSec);
    }
    if (targetMs >= lastMs) {
      return (dists.last, fullCleaned.last.elapsedSec);
    }

    int lo = 0;
    int hi = n - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (fullCleaned[mid].timestamp.millisecondsSinceEpoch < targetMs) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final idx = lo;
    if (idx == 0) {
      return (dists[0], fullCleaned[0].elapsedSec);
    }
    final t0 = fullCleaned[idx - 1].timestamp.millisecondsSinceEpoch;
    final t1 = fullCleaned[idx].timestamp.millisecondsSinceEpoch;
    final span = t1 - t0;
    final frac = span > 0 ? ((targetMs - t0) / span).clamp(0.0, 1.0) : 0.0;
    final dist = dists[idx - 1] + frac * (dists[idx] - dists[idx - 1]);
    final elapsed = fullCleaned[idx - 1].elapsedSec +
        frac * (fullCleaned[idx].elapsedSec - fullCleaned[idx - 1].elapsedSec);
    return (dist, elapsed);
  }

  static double _mean(List<double> values) {
    if (values.isEmpty) return 0.0;
    return values.reduce((a, b) => a + b) / values.length;
  }

  static double _median(List<double> values) {
    if (values.isEmpty) return 0.0;
    final sorted = List<double>.from(values)..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) {
      return sorted[mid];
    }
    return 0.5 * (sorted[mid - 1] + sorted[mid]);
  }

  static double _mad(List<double> values, double med) {
    if (values.isEmpty) return 0.0;
    final deviations = values.map((v) => (v - med).abs()).toList();
    return _median(deviations);
  }
}
