import 'dart:math' as math;

import '../models/analyzed_activity.dart';
import '../models/sample_point.dart';

class DurabilityDecouplingResult {
  final double? paHrPercent;
  final double? pwHrPercent;
  final double? efGapHalf1;
  final double? efGapHalf2;
  final double? efPowerHalf1;
  final double? efPowerHalf2;

  const DurabilityDecouplingResult({
    this.paHrPercent,
    this.pwHrPercent,
    this.efGapHalf1,
    this.efGapHalf2,
    this.efPowerHalf1,
    this.efPowerHalf2,
  });
}

class FatigueDriftResult {
  final double? bfdi; // 0..100
  final double? deltaKLegPct;
  final double? deltaGctPct;
  final double? deltaVrPct;
  final double? deltaAsymmetryShift;
  final double? t1GctMs;
  final double? t1LegStiffnessKNm;
  final double? t3GctMs;
  final double? t3LegStiffnessKNm;

  const FatigueDriftResult({
    this.bfdi,
    this.deltaKLegPct,
    this.deltaGctPct,
    this.deltaVrPct,
    this.deltaAsymmetryShift,
    this.t1GctMs,
    this.t1LegStiffnessKNm,
    this.t3GctMs,
    this.t3LegStiffnessKNm,
  });
}

class DurabilityEngine {
  const DurabilityEngine();

  DurabilityDecouplingResult computeAerobicDecoupling(List<SamplePoint> steadySamples) {
    if (steadySamples.length < 60) {
      return const DurabilityDecouplingResult();
    }

    final mid = steadySamples.length ~/ 2;
    final half1 = steadySamples.sublist(0, mid);
    final half2 = steadySamples.sublist(mid);

    final efGapH1Vals = half1.map((s) => s.efficiencyFactorGap).whereType<double>().toList();
    final efGapH2Vals = half2.map((s) => s.efficiencyFactorGap).whereType<double>().toList();
    final efPwrH1Vals = half1.map((s) => s.efficiencyFactorPower).whereType<double>().toList();
    final efPwrH2Vals = half2.map((s) => s.efficiencyFactorPower).whereType<double>().toList();

    double? paHr;
    double? efGap1;
    double? efGap2;
    if (efGapH1Vals.isNotEmpty && efGapH2Vals.isNotEmpty) {
      efGap1 = efGapH1Vals.reduce((a, b) => a + b) / efGapH1Vals.length;
      efGap2 = efGapH2Vals.reduce((a, b) => a + b) / efGapH2Vals.length;
      if (efGap1 > 0.001) {
        paHr = ((efGap1 - efGap2) / efGap1) * 100.0;
      }
    }

    double? pwHr;
    double? efPwr1;
    double? efPwr2;
    if (efPwrH1Vals.isNotEmpty && efPwrH2Vals.isNotEmpty) {
      efPwr1 = efPwrH1Vals.reduce((a, b) => a + b) / efPwrH1Vals.length;
      efPwr2 = efPwrH2Vals.reduce((a, b) => a + b) / efPwrH2Vals.length;
      if (efPwr1 > 0.001) {
        pwHr = ((efPwr1 - efPwr2) / efPwr1) * 100.0;
      }
    }

    return DurabilityDecouplingResult(
      paHrPercent: paHr,
      pwHrPercent: pwHr,
      efGapHalf1: efGap1,
      efGapHalf2: efGap2,
      efPowerHalf1: efPwr1,
      efPowerHalf2: efPwr2,
    );
  }

  FatigueDriftResult computeBiomechanicalFatigueDrift(
    List<SamplePoint> allSamples, {
    double? totalFilteredDistanceM,
    double t1StartFrac = 0.10,
    double t1EndFrac = 0.35,
    double t3StartFrac = 0.70,
    double t3EndFrac = 0.95,
  }) {
    final active = allSamples.where((s) => s.isRunningActive).toList();
    if (active.length < 90) {
      return const FatigueDriftResult();
    }

    final totalDist = totalFilteredDistanceM ?? active.last.filteredDistanceM;
    if (totalDist < 300.0) {
      return const FatigueDriftResult();
    }

    // Parameterized T1 & T3 concatenated filtered-distance windows (§10.6)
    final t1DistMin = t1StartFrac * totalDist;
    final t1DistMax = t1EndFrac * totalDist;
    final t3DistMin = t3StartFrac * totalDist;
    final t3DistMax = t3EndFrac * totalDist;

    final t1Raw = active
        .where((s) =>
            s.filteredDistanceM >= t1DistMin &&
            s.filteredDistanceM <= t1DistMax)
        .toList();
    final t3Raw = active
        .where((s) =>
            s.filteredDistanceM >= t3DistMin &&
            s.filteredDistanceM <= t3DistMax)
        .toList();

    if (t1Raw.isEmpty || t3Raw.isEmpty) {
      return const FatigueDriftResult();
    }

    // Calculate median active speed
    final speeds = active.map((s) => s.speedMs).toList()..sort();
    final medianSpeed = speeds[speeds.length ~/ 2];

    // Filter to iso-pace / quasi-flat: |grade| <= 2.5% and speed within ±10% of median
    final t1Filtered = t1Raw.where((s) => s.gradePercent.abs() <= 2.5 && (s.speedMs - medianSpeed).abs() <= (0.10 * medianSpeed)).toList();
    final t3Filtered = t3Raw.where((s) => s.gradePercent.abs() <= 2.5 && (s.speedMs - medianSpeed).abs() <= (0.10 * medianSpeed)).toList();

    final t1 = t1Filtered.length >= 20 ? t1Filtered : t1Raw;
    final t3 = t3Filtered.length >= 20 ? t3Filtered : t3Raw;

    final t1KLeg = _mean(t1.map((s) => s.legStiffnessKNm));
    final t3KLeg = _mean(t3.map((s) => s.legStiffnessKNm));

    final t1Gct = _mean(t1.map((s) => s.stanceTimeMs));
    final t3Gct = _mean(t3.map((s) => s.stanceTimeMs));

    final t1Vr = _mean(t1.map((s) => s.verticalRatioPercent));
    final t3Vr = _mean(t3.map((s) => s.verticalRatioPercent));

    final t1Bal = _mean(t1.map((s) => s.stanceTimeBalancePercent));
    final t3Bal = _mean(t3.map((s) => s.stanceTimeBalancePercent));

    double? deltaKLeg;
    if (t1KLeg != null && t3KLeg != null && t1KLeg > 0) {
      deltaKLeg = ((t3KLeg - t1KLeg) / t1KLeg) * 100.0;
    }

    double? deltaGct;
    if (t1Gct != null && t3Gct != null && t1Gct > 0) {
      deltaGct = ((t3Gct - t1Gct) / t1Gct) * 100.0;
    }

    double? deltaVr;
    if (t1Vr != null && t3Vr != null && t1Vr > 0) {
      deltaVr = ((t3Vr - t1Vr) / t1Vr) * 100.0;
    }

    double? deltaAsym;
    if (t1Bal != null && t3Bal != null) {
      deltaAsym = (t3Bal - 50.0).abs() - (t1Bal - 50.0).abs();
    }

    double? bfdi;
    if (deltaKLeg != null || deltaGct != null || deltaVr != null || deltaAsym != null) {
      final kComp = 5.0 * math.max(0.0, -(deltaKLeg ?? 0.0));
      final gctComp = 5.0 * math.max(0.0, deltaGct ?? 0.0);
      final vrComp = 3.0 * math.max(0.0, deltaVr ?? 0.0);
      final asymComp = 15.0 * math.max(0.0, deltaAsym ?? 0.0);
      bfdi = math.min(100.0, kComp + gctComp + vrComp + asymComp);
    }

    return FatigueDriftResult(
      bfdi: bfdi,
      deltaKLegPct: deltaKLeg,
      deltaGctPct: deltaGct,
      deltaVrPct: deltaVr,
      deltaAsymmetryShift: deltaAsym,
      t1GctMs: t1Gct,
      t1LegStiffnessKNm: t1KLeg,
      t3GctMs: t3Gct,
      t3LegStiffnessKNm: t3KLeg,
    );
  }

  List<PaceBucketSummary> computePaceBuckets(List<SamplePoint> activeSamples) {
    if (activeSamples.isEmpty) return const [];

    // Group into 15s buckets (e.g. 240-255, 255-270, 270-285, etc.)
    final bucketMap = <int, List<SamplePoint>>{};
    for (final s in activeSamples) {
      if (s.paceSecPerKm >= 180.0 && s.paceSecPerKm <= 600.0) {
        final bucketIndex = (s.paceSecPerKm / 15.0).floor();
        bucketMap.putIfAbsent(bucketIndex, () => []).add(s);
      }
    }

    final sortedKeys = bucketMap.keys.toList()..sort();
    final summaries = <PaceBucketSummary>[];

    for (final key in sortedKeys) {
      final list = bucketMap[key]!;
      if (list.length < 5) continue; // Skip sparse buckets

      final minPaceSec = key * 15.0;
      final maxPaceSec = (key + 1) * 15.0;

      final label = '${_secToMmSs(minPaceSec)} - ${_secToMmSs(maxPaceSec)}';
      final avgSpeed = list.map((s) => s.speedMs).reduce((a, b) => a + b) / list.length;
      final avgCad = _mean(list.map((s) => s.cadenceSpm));
      final avgGct = _mean(list.map((s) => s.stanceTimeMs));
      final meanStepMm = _mean(list.map((s) => s.stepLengthMm));
      final avgStepM = meanStepMm != null ? meanStepMm / 1000.0 : null;
      final meanVoMm = _mean(list.map((s) => s.verticalOscillationMm));
      final avgVoCm = meanVoMm != null ? meanVoMm / 10.0 : null;
      final avgVr = _mean(list.map((s) => s.verticalRatioPercent));
      final avgKLeg = _mean(list.map((s) => s.legStiffnessKNm));

      final theoCad = 152.0 + (6.5 * avgSpeed);
      final theoGct = 325.0 - (24.0 * avgSpeed);

      summaries.add(PaceBucketSummary(
        label: label,
        minPaceSecPerKm: minPaceSec,
        maxPaceSecPerKm: maxPaceSec,
        sampleCount: list.length,
        avgSpeedMs: avgSpeed,
        avgCadenceSpm: avgCad,
        theoreticalCadenceSpm: theoCad,
        avgStanceTimeMs: avgGct,
        theoreticalStanceTimeMs: theoGct,
        avgStepLengthM: avgStepM,
        avgVerticalOscillationCm: avgVoCm,
        avgVerticalRatioPercent: avgVr,
        avgLegStiffnessKNm: avgKLeg,
      ));
    }

    return summaries;
  }

  static double? _mean(Iterable<double?> values) {
    final valid = values.whereType<double>().toList();
    if (valid.isEmpty) return null;
    return valid.reduce((a, b) => a + b) / valid.length;
  }

  static String _secToMmSs(double sec) {
    if (sec.isNaN || sec.isInfinite || sec <= 0) return '0:00';
    final totalSec = sec.round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
