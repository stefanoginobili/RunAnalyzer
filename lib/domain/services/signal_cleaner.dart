import 'dart:math' as math;

import '../models/lap_inspector_data.dart';
import '../models/raw_fit_activity.dart';

class CleanedRecordData {
  final int index;
  final DateTime timestamp;
  final double elapsedSec;
  final double distanceM;
  final double speedMs;
  final double paceSecPerKm;
  final double altitudeM;
  final double gradePercent;
  final double? latitudeDeg;
  final double? longitudeDeg;
  final bool isGpsValid;
  final bool isGpsTrackBreak;
  final double? heartRateBpm;
  final double? cadenceSpm;
  final double? powerWatts;
  final double? verticalOscillationMm;
  final double? stanceTimeMs;
  final double? stanceTimeBalancePercent;
  final double? stepLengthMm;
  final double? verticalRatioPercent;
  final bool isValidSample;
  final bool isRunningActive;
  final bool isSteadyCardioValid;

  const CleanedRecordData({
    required this.index,
    required this.timestamp,
    required this.elapsedSec,
    required this.distanceM,
    required this.speedMs,
    required this.paceSecPerKm,
    required this.altitudeM,
    required this.gradePercent,
    this.latitudeDeg,
    this.longitudeDeg,
    this.isGpsValid = false,
    this.isGpsTrackBreak = false,
    this.heartRateBpm,
    this.cadenceSpm,
    this.powerWatts,
    this.verticalOscillationMm,
    this.stanceTimeMs,
    this.stanceTimeBalancePercent,
    this.stepLengthMm,
    this.verticalRatioPercent,
    required this.isValidSample,
    required this.isRunningActive,
    required this.isSteadyCardioValid,
  });
}

class SignalCleaner {
  static const double earthRadiusM = 6371008.8;

  const SignalCleaner();

  /// WGS-84 coordinate sanity predicate excluding null/NaN/poles/FIT sentinels and Null-Island (0, 0).
  static bool isCoordSane(double? latDeg, double? lonDeg) {
    if (latDeg == null || lonDeg == null) return false;
    if (!latDeg.isFinite || !lonDeg.isFinite) return false;
    if (latDeg <= -90.0 || latDeg >= 90.0) return false;
    if (lonDeg < -180.0 || lonDeg > 180.0) return false;
    return latDeg.abs() > 1e-5 || lonDeg.abs() > 1e-5;
  }

  /// Great-circle Haversine surface distance in meters between two WGS-84 points.
  static double haversineDistanceM(
    double lat1Deg,
    double lon1Deg,
    double lat2Deg,
    double lon2Deg,
  ) {
    const degToRad = math.pi / 180.0;
    final dLat = (lat2Deg - lat1Deg) * degToRad;
    final dLon = (lon2Deg - lon1Deg) * degToRad;
    final lat1 = lat1Deg * degToRad;
    final lat2 = lat2Deg * degToRad;
    final sinHalfLat = math.sin(dLat / 2.0);
    final sinHalfLon = math.sin(dLon / 2.0);
    final a = (sinHalfLat * sinHalfLat) +
        math.cos(lat1) * math.cos(lat2) * (sinHalfLon * sinHalfLon);
    final c = 2.0 * math.asin(math.sqrt(a.clamp(0.0, 1.0)));
    return earthRadiusM * c;
  }

  static bool _isJumpPlausible(
    double lat1Deg,
    double lon1Deg,
    double lat2Deg,
    double lon2Deg,
    double dtSec,
  ) {
    final d = haversineDistanceM(lat1Deg, lon1Deg, lat2Deg, lon2Deg);
    return d <= math.max(18.0, 15.0 * math.max(1.0, dtSec));
  }

  /// Single-pass O(N) outdoor vs. indoor GPS track quality evaluator (§11.1.2).
  GpsTrackQuality evaluateGpsTrackQuality(
    List<CleanedRecordData> fullCleaned,
  ) {
    final total = fullCleaned.length;
    if (total == 0) {
      return const GpsTrackQuality.empty();
    }

    int validCount = 0;
    int trackBreakCount = 0;
    double? minLat;
    double? maxLat;
    double? minLon;
    double? maxLon;
    double continuousLengthM = 0.0;
    CleanedRecordData? prevValid;

    for (final r in fullCleaned) {
      if (!r.isGpsValid || r.latitudeDeg == null || r.longitudeDeg == null) {
        continue;
      }
      final lat = r.latitudeDeg!;
      final lon = r.longitudeDeg!;
      validCount++;
      if (r.isGpsTrackBreak) {
        trackBreakCount++;
      }

      minLat = minLat == null ? lat : math.min(minLat, lat);
      maxLat = maxLat == null ? lat : math.max(maxLat, lat);
      minLon = minLon == null ? lon : math.min(minLon, lon);
      maxLon = maxLon == null ? lon : math.max(maxLon, lon);

      if (prevValid != null && !r.isGpsTrackBreak) {
        continuousLengthM += haversineDistanceM(
          prevValid.latitudeDeg!,
          prevValid.longitudeDeg!,
          lat,
          lon,
        );
      }
      prevValid = r;
    }

    final bboxDiagonalM = (minLat != null &&
            maxLat != null &&
            minLon != null &&
            maxLon != null)
        ? haversineDistanceM(minLat, minLon, maxLat, maxLon)
        : 0.0;

    final hasValidTrack = validCount >= 10 &&
        bboxDiagonalM >= 25.0 &&
        continuousLengthM >= 50.0;

    return GpsTrackQuality(
      hasValidGpsTrack: hasValidTrack,
      totalSampleCount: total,
      validGpsSampleCount: validCount,
      rejectedOrMissingCount: total - validCount,
      trackBreakCount: trackBreakCount,
      minLatDeg: minLat,
      maxLatDeg: maxLat,
      minLonDeg: minLon,
      maxLonDeg: maxLon,
      bboxDiagonalM: bboxDiagonalM,
      continuousTrackLengthM: continuousLengthM,
    );
  }

  List<CleanedRecordData> cleanRecords(List<RawRecord> rawRecords) {
    if (rawRecords.isEmpty) return const [];

    final n = rawRecords.length;
    final firstTime = rawRecords.first.timestamp;

    // Stage 1: Sentinel & Bounds Masking
    final maskedSpeed = List<double?>.filled(n, null);
    final maskedHr = List<double?>.filled(n, null);
    final maskedCad = List<double?>.filled(n, null);
    final maskedGct = List<double?>.filled(n, null);
    final maskedGctBal = List<double?>.filled(n, null);
    final maskedVo = List<double?>.filled(n, null);
    final maskedStepLen = List<double?>.filled(n, null);
    final maskedPwr = List<double?>.filled(n, null);
    final maskedAlt = List<double>.filled(n, 0.0);
    final distList = List<double>.filled(n, 0.0);
    final elapsedSecList = List<double>.filled(n, 0.0);

    double lastKnownDist = 0.0;
    double lastKnownAlt = 0.0;

    for (int i = 0; i < n; i++) {
      final r = rawRecords[i];
      elapsedSecList[i] = r.timestamp.difference(firstTime).inMilliseconds / 1000.0;

      if (r.distanceM != null) {
        lastKnownDist = r.distanceM!;
      }
      distList[i] = lastKnownDist;

      if (r.altitudeM != null) {
        lastKnownAlt = r.altitudeM!;
      }
      maskedAlt[i] = lastKnownAlt;

      // Physiological bounds
      if (r.speedMs != null && r.speedMs! >= 0.0 && r.speedMs! <= 12.0) {
        maskedSpeed[i] = r.speedMs;
      }
      if (r.heartRateBpm != null && r.heartRateBpm! >= 35.0 && r.heartRateBpm! <= 230.0) {
        maskedHr[i] = r.heartRateBpm;
      }
      if (r.cadenceSpm != null && r.cadenceSpm! >= 110.0 && r.cadenceSpm! <= 240.0) {
        maskedCad[i] = r.cadenceSpm;
      }
      if (r.stanceTimeMs != null && r.stanceTimeMs! >= 120.0 && r.stanceTimeMs! <= 450.0) {
        maskedGct[i] = r.stanceTimeMs;
      }
      if (r.stanceTimeBalancePercent != null &&
          r.stanceTimeBalancePercent! >= 40.0 &&
          r.stanceTimeBalancePercent! <= 60.0) {
        maskedGctBal[i] = r.stanceTimeBalancePercent;
      }
      if (r.verticalOscillationMm != null &&
          r.verticalOscillationMm! >= 30.0 &&
          r.verticalOscillationMm! <= 180.0) {
        maskedVo[i] = r.verticalOscillationMm;
      }
      if (r.stepLengthMm != null && r.stepLengthMm! >= 400.0 && r.stepLengthMm! <= 2500.0) {
        maskedStepLen[i] = r.stepLengthMm;
      }
      if (r.powerWatts != null && r.powerWatts! >= 0.0 && r.powerWatts! <= 1000.0) {
        maskedPwr[i] = r.powerWatts;
      }
    }

    // Single-field micro-gap linear interpolation (<= 3s)
    _interpolateMicroGaps(maskedSpeed, 3);
    _interpolateMicroGaps(maskedHr, 3);
    _interpolateMicroGaps(maskedCad, 3);
    _interpolateMicroGaps(maskedGct, 3);
    _interpolateMicroGaps(maskedGctBal, 3);
    _interpolateMicroGaps(maskedVo, 3);
    _interpolateMicroGaps(maskedStepLen, 3);
    _interpolateMicroGaps(maskedPwr, 3);

    // Stage 1B: WGS-84 Coordinate Hygiene, Teleport Rejection & Micro-Gap Interpolation
    final gpsLat = List<double?>.filled(n, null);
    final gpsLon = List<double?>.filled(n, null);
    final gpsValid = List<bool>.filled(n, false);
    final gpsTrackBreak = List<bool>.filled(n, false);
    _cleanGpsCoordinates(
      rawRecords: rawRecords,
      elapsedSecList: elapsedSecList,
      gpsLat: gpsLat,
      gpsLon: gpsLon,
      gpsValid: gpsValid,
      gpsTrackBreak: gpsTrackBreak,
    );

    // Stage 2: Telemetry-Adaptive Active Running Gate & Pause Trimming (§13.3.3)
    final isRunningActive = List<bool>.filled(n, false);
    for (int i = 0; i < n; i++) {
      final v = maskedSpeed[i] ?? 0.0;
      final spm = maskedCad[i];
      final actType = rawRecords[i].activityType;
      // Active running: v >= 1.80 m/s (pace <= 9:15/km), spm >= 135 when present, non-walking
      final bool cadenceOk = (spm == null) || (spm >= 135.0);
      if (v >= 1.80 && cadenceOk && actType != 6) {
        isRunningActive[i] = true;
      }
    }

    // Trim 3s around pauses/stops (v < 0.5 or time gap > 3s)
    final pauseIndices = <int>{};
    for (int i = 0; i < n; i++) {
      final v = maskedSpeed[i] ?? 0.0;
      bool isPause = (v < 0.5);
      if (i > 0) {
        final dt = elapsedSecList[i] - elapsedSecList[i - 1];
        if (dt > 3.0) isPause = true;
      }
      if (isPause) {
        final t = elapsedSecList[i];
        // Scan backwards within 3 seconds
        for (int k = i; k >= 0; k--) {
          if (t - elapsedSecList[k] <= 3.0) {
            pauseIndices.add(k);
          } else {
            break;
          }
        }
        // Scan forwards within 3 seconds
        for (int k = i + 1; k < n; k++) {
          if (elapsedSecList[k] - t <= 3.0) {
            pauseIndices.add(k);
          } else {
            break;
          }
        }
      }
    }
    for (final pIdx in pauseIndices) {
      isRunningActive[pIdx] = false;
    }

    // Stage 3: Terrain Grade Computation & Smoothing (Clamped to [-30%, +30%])
    final smoothedGrade = List<double>.filled(n, 0.0);
    for (int i = 0; i < n; i++) {
      // Find window [i - 5, i + 5] expanding until Δd >= 30m or reaching ends
      int left = math.max(0, i - 5);
      int right = math.min(n - 1, i + 5);
      while ((distList[right] - distList[left] < 30.0) && (left > 0 || right < n - 1)) {
        if (left > 0) left--;
        if (right < n - 1) right++;
      }
      final deltaD = math.max(distList[right] - distList[left], 15.0);
      final deltaZ = maskedAlt[right] - maskedAlt[left];
      final grade = (deltaZ / deltaD) * 100.0;
      smoothedGrade[i] = grade.clamp(-30.0, 30.0);
    }

    // Stage 4: Steady Cardio Gate (Warm-up trimming)
    // Exclude first 600s (10 min) or 15% of total active time if < 40 min (2400s)
    double totalActiveSec = 0.0;
    for (int i = 0; i < n; i++) {
      if (isRunningActive[i]) {
        final dt = (i > 0) ? (elapsedSecList[i] - elapsedSecList[i - 1]).clamp(0.0, 5.0) : 1.0;
        totalActiveSec += dt;
      }
    }
    final warmupCutoffSec = (totalActiveSec >= 2400.0) ? 600.0 : (0.15 * totalActiveSec);

    double cumActiveSec = 0.0;
    final isSteadyCardio = List<bool>.filled(n, false);
    for (int i = 0; i < n; i++) {
      if (isRunningActive[i]) {
        final dt = (i > 0) ? (elapsedSecList[i] - elapsedSecList[i - 1]).clamp(0.0, 5.0) : 1.0;
        cumActiveSec += dt;
        if (cumActiveSec >= warmupCutoffSec) {
          isSteadyCardio[i] = true;
        }
      }
    }

    final result = <CleanedRecordData>[];
    for (int i = 0; i < n; i++) {
      final v = maskedSpeed[i] ?? 0.0;
      final paceSec = v > 0.1 ? 1000.0 / v : 0.0;
      final rawVr = rawRecords[i].verticalRatioPercent;

      result.add(CleanedRecordData(
        index: i,
        timestamp: rawRecords[i].timestamp,
        elapsedSec: elapsedSecList[i],
        distanceM: distList[i],
        speedMs: v,
        paceSecPerKm: paceSec,
        altitudeM: maskedAlt[i],
        gradePercent: smoothedGrade[i],
        latitudeDeg: gpsLat[i],
        longitudeDeg: gpsLon[i],
        isGpsValid: gpsValid[i],
        isGpsTrackBreak: gpsTrackBreak[i],
        heartRateBpm: maskedHr[i],
        cadenceSpm: maskedCad[i],
        powerWatts: maskedPwr[i],
        verticalOscillationMm: maskedVo[i],
        stanceTimeMs: maskedGct[i],
        stanceTimeBalancePercent: maskedGctBal[i],
        stepLengthMm: maskedStepLen[i],
        verticalRatioPercent: rawVr,
        isValidSample: true,
        isRunningActive: isRunningActive[i],
        isSteadyCardioValid: isSteadyCardio[i],
      ));
    }

    return result;
  }

  static void _cleanGpsCoordinates({
    required List<RawRecord> rawRecords,
    required List<double> elapsedSecList,
    required List<double?> gpsLat,
    required List<double?> gpsLon,
    required List<bool> gpsValid,
    required List<bool> gpsTrackBreak,
  }) {
    final n = rawRecords.length;
    final saneIndices = <int>[];
    for (int i = 0; i < n; i++) {
      final r = rawRecords[i];
      if (isCoordSane(r.latitudeDeg, r.longitudeDeg)) {
        saneIndices.add(i);
      }
    }
    if (saneIndices.isEmpty) return;

    // Start-Anchor Consensus: bypass isolated cold-lock glitches at start
    int startAnchorPos = -1;
    for (int k = 0; k < saneIndices.length; k++) {
      final currIdx = saneIndices[k];
      if (k == saneIndices.length - 1) {
        startAnchorPos = k;
        break;
      }
      final nextIdx = saneIndices[k + 1];
      final dt = elapsedSecList[nextIdx] - elapsedSecList[currIdx];
      if (_isJumpPlausible(
        rawRecords[currIdx].latitudeDeg!,
        rawRecords[currIdx].longitudeDeg!,
        rawRecords[nextIdx].latitudeDeg!,
        rawRecords[nextIdx].longitudeDeg!,
        dt,
      )) {
        startAnchorPos = k;
        break;
      }
    }
    if (startAnchorPos == -1) return;

    int anchorIdx = saneIndices[startAnchorPos];
    gpsLat[anchorIdx] = rawRecords[anchorIdx].latitudeDeg;
    gpsLon[anchorIdx] = rawRecords[anchorIdx].longitudeDeg;
    gpsValid[anchorIdx] = true;

    // Sequential Plausibility Gate & Tunnel/Pause Re-Anchoring
    for (int m = startAnchorPos + 1; m < saneIndices.length; m++) {
      final i = saneIndices[m];
      final currLat = rawRecords[i].latitudeDeg!;
      final currLon = rawRecords[i].longitudeDeg!;
      final dt = math.max(1.0, elapsedSecList[i] - elapsedSecList[anchorIdx]);
      final d = haversineDistanceM(
        gpsLat[anchorIdx]!,
        gpsLon[anchorIdx]!,
        currLat,
        currLon,
      );

      if (d <= math.max(18.0, 15.0 * dt)) {
        gpsLat[i] = currLat;
        gpsLon[i] = currLon;
        gpsValid[i] = true;
        gpsTrackBreak[i] = dt > 10.0 || d > 150.0;
        anchorIdx = i;
      } else if (dt > 10.0 && m + 1 < saneIndices.length) {
        final nextIdx = saneIndices[m + 1];
        final nextDt = elapsedSecList[nextIdx] - elapsedSecList[i];
        if (_isJumpPlausible(
          currLat,
          currLon,
          rawRecords[nextIdx].latitudeDeg!,
          rawRecords[nextIdx].longitudeDeg!,
          nextDt,
        )) {
          gpsLat[i] = currLat;
          gpsLon[i] = currLon;
          gpsValid[i] = true;
          gpsTrackBreak[i] = true;
          anchorIdx = i;
        }
      }
    }

    // Interior Micro-Gap Linear Interpolation (<= 3 samples, dt <= 4.0s, d <= 60.0m)
    int idx = 0;
    while (idx < n) {
      if (!gpsValid[idx]) {
        final gapStart = idx;
        while (idx < n && !gpsValid[idx]) {
          idx++;
        }
        final gapEnd = idx;
        final gapLen = gapEnd - gapStart;
        if (gapLen <= 3 && gapStart > 0 && gapEnd < n) {
          final s = gapStart - 1;
          final e = gapEnd;
          if (!gpsTrackBreak[e] &&
              (elapsedSecList[e] - elapsedSecList[s]) <= 4.0) {
            final sLat = gpsLat[s]!;
            final sLon = gpsLon[s]!;
            final eLat = gpsLat[e]!;
            final eLon = gpsLon[e]!;
            if (haversineDistanceM(sLat, sLon, eLat, eLon) <= 60.0) {
              for (int k = 0; k < gapLen; k++) {
                final t = (k + 1) / (gapLen + 1);
                gpsLat[gapStart + k] = sLat + (eLat - sLat) * t;
                gpsLon[gapStart + k] = sLon + (eLon - sLon) * t;
                gpsValid[gapStart + k] = true;
              }
            }
          }
        }
      } else {
        idx++;
      }
    }
  }

  static void _interpolateMicroGaps(List<double?> list, int maxGap) {
    int i = 0;
    while (i < list.length) {
      if (list[i] == null) {
        final int gapStart = i;
        while (i < list.length && list[i] == null) {
          i++;
        }
        final int gapEnd = i;
        final int gapLen = gapEnd - gapStart;
        if (gapLen <= maxGap && gapStart > 0 && gapEnd < list.length) {
          final vStart = list[gapStart - 1]!;
          final vEnd = list[gapEnd]!;
          for (int k = 0; k < gapLen; k++) {
            final t = (k + 1) / (gapLen + 1);
            list[gapStart + k] = vStart + (vEnd - vStart) * t;
          }
        }
      } else {
        i++;
      }
    }
  }
}
