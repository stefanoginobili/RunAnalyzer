import 'dart:typed_data';
import 'package:archive/archive.dart';

import '../../domain/models/raw_fit_activity.dart';
import 'fit_binary_decoder.dart';
import 'fit_field_scaling.dart';

class FitIngestionException implements Exception {
  final String message;
  const FitIngestionException(this.message);

  @override
  String toString() => 'FitIngestionException: $message';
}

class ActivityIngestor {
  const ActivityIngestor();

  RawFitActivity ingestBytes(Uint8List bytes, {String fileName = 'activity.fit'}) {
    if (bytes.length < 12) {
      throw const FitIngestionException('File is too small to be a valid FIT or ZIP file (< 12 bytes)');
    }

    Uint8List fitBytes;
    String effectiveFileName = fileName;

    // Check ZIP magic: 0x50, 0x4B, 0x03, 0x04 ("PK\x03\x04")
    if (bytes[0] == 0x50 && bytes[1] == 0x4B && bytes[2] == 0x03 && bytes[3] == 0x04) {
      try {
        final archive = ZipDecoder().decodeBytes(bytes);
        ArchiveFile? fitEntry;
        for (final file in archive) {
          if (file.isFile && file.name.toLowerCase().endsWith('.fit')) {
            fitEntry = file;
            break;
          }
        }
        if (fitEntry == null) {
          throw const FitIngestionException('ZIP archive does not contain any .fit activity files');
        }
        fitBytes = Uint8List.fromList(fitEntry.content as List<int>);
        effectiveFileName = fitEntry.name;
      } catch (e) {
        if (e is FitIngestionException) rethrow;
        throw FitIngestionException('Failed to decompress ZIP archive: $e');
      }
    } else {
      fitBytes = bytes;
    }

    final decoder = FitBinaryDecoder(fitBytes);
    final messages = decoder.decode();

    final records = <RawRecord>[];
    final laps = <RawLap>[];
    RawSession? session;
    RawWorkout? workout;
    final workoutSteps = <RawWorkoutStep>[];
    final devices = <RawDeviceInfo>[];
    RawUserProfile? userProfile;
    RawZonesTarget? zonesTarget;
    final rrIntervals = <double>[];

    int lapCounter = 1;

    for (final msg in messages) {
      switch (msg.globalMsgNum) {
        case 20: // record
          final rec = _parseRecord(msg.fields);
          if (rec != null) {
            records.add(rec);
          }
          break;
        case 19: // lap
          final lap = _parseLap(msg.fields, lapCounter++);
          if (lap != null) {
            laps.add(lap);
          }
          break;
        case 18: // session
          session ??= _parseSession(msg.fields);
          break;
        case 26: // workout
          workout ??= _parseWorkout(msg.fields);
          break;
        case 27: // workout_step
          final step = _parseWorkoutStep(msg.fields, workoutSteps.length);
          if (step != null) {
            workoutSteps.add(step);
          }
          break;
        case 23: // device_info
          final dev = _parseDeviceInfo(msg.fields);
          if (dev != null) {
            devices.add(dev);
          }
          break;
        case 3: // user_profile
          userProfile ??= _parseUserProfile(msg.fields);
          break;
        case 7: // zones_target
          zonesTarget ??= _parseZonesTarget(msg.fields);
          break;
        case 78: // hrv
          final rrs = _parseHrv(msg.fields);
          rrIntervals.addAll(rrs);
          break;
      }
    }

    // Deduplicate physical hardware devices
    final uniqueDevices = <RawDeviceInfo>[];
    final seenRoles = <String>{};
    for (final d in devices) {
      // Filter out internal hardware buses without product, serial or identified role
      if (d.productId == null && d.serialNumber == null && d.sensorRoleName == null) {
        continue;
      }
      final name = d.displayName;
      if (seenRoles.add(name)) {
        uniqueDevices.add(d);
      }
    }

    return RawFitActivity(
      fileName: effectiveFileName,
      fileSizeBytes: bytes.length,
      parsedAt: DateTime.now().toUtc(),
      session: session,
      laps: laps,
      records: records,
      devices: uniqueDevices,
      userProfile: userProfile,
      zonesTarget: zonesTarget,
      rrIntervalsMs: rrIntervals,
      workout: workout,
      workoutSteps: workoutSteps,
    );
  }

  RawRecord? _parseRecord(Map<int, dynamic> f) {
    final rawTs = f[253];
    if (rawTs == null || rawTs is! int) return null;
    final timestamp = FitFieldScaling.decodeTimestamp(rawTs);

    final rawLat = f[0];
    final rawLong = f[1];
    final rawDist = f[5];
    final rawSpeed = f[73] ?? f[6];
    final rawAlt = f[78] ?? f[2];
    final rawGrade = f[9];
    final rawHr = f[3];
    final rawCad = f[4];
    final rawFracCad = f[53];
    final rawPwr = f[7];
    final rawAccPwr = f[29];
    final rawVo = f[39];
    final rawStp = f[40];
    final rawSt = f[41];
    final rawActType = f[42];
    final rawVr = f[83];
    final rawStb = f[84];
    final rawStepLen = f[85];
    final rawTemp = f[13];

    double? cadence;
    if (rawCad != null && rawCad is int) {
      final frac = (rawFracCad is int) ? rawFracCad : null;
      cadence = FitFieldScaling.decodeCadence(rawCad, frac);
    }

    return RawRecord(
      timestamp: timestamp,
      latitudeDeg: (rawLat is int) ? FitFieldScaling.decodeSemicircles(rawLat) : null,
      longitudeDeg: (rawLong is int) ? FitFieldScaling.decodeSemicircles(rawLong) : null,
      distanceM: (rawDist is int) ? FitFieldScaling.decodeDistance(rawDist) : null,
      speedMs: (rawSpeed is int) ? FitFieldScaling.decodeSpeed(rawSpeed) : null,
      altitudeM: (rawAlt is int) ? FitFieldScaling.decodeAltitude(rawAlt) : null,
      gradePercent: (rawGrade is int) ? FitFieldScaling.decodeGrade(rawGrade) : null,
      heartRateBpm: (rawHr is num) ? rawHr.toDouble() : null,
      cadenceSpm: cadence,
      powerWatts: (rawPwr is num) ? rawPwr.toDouble() : null,
      accumulatedPowerJoules: (rawAccPwr is num) ? rawAccPwr.toDouble() : null,
      verticalOscillationMm: (rawVo is int) ? FitFieldScaling.decodeVerticalOscillation(rawVo) : null,
      stanceTimePercent: (rawStp is int) ? FitFieldScaling.decodeStanceTimePercent(rawStp) : null,
      stanceTimeMs: (rawSt is int) ? FitFieldScaling.decodeStanceTime(rawSt) : null,
      activityType: (rawActType is int) ? rawActType : null,
      verticalRatioPercent: (rawVr is int) ? FitFieldScaling.decodeVerticalRatio(rawVr) : null,
      stanceTimeBalancePercent: (rawStb is int) ? FitFieldScaling.decodeStanceTimeBalance(rawStb) : null,
      stepLengthMm: (rawStepLen is int) ? FitFieldScaling.decodeStepLength(rawStepLen) : null,
      temperatureCelsius: (rawTemp is num) ? rawTemp.toDouble() : null,
    );
  }

  RawLap? _parseLap(Map<int, dynamic> f, int sequentialFallbackIndex) {
    final messageIndex = f[254] is int ? f[254] as int : null;
    final lapIndex = messageIndex != null ? messageIndex + 1 : sequentialFallbackIndex;
    final rawStartTs = f[2];
    final rawEndTs = f[253];
    final totalElapsed = (f[7] is num) ? (f[7] as num) / 1000.0 : 0.0;
    final totalTimer = (f[8] is num) ? (f[8] as num) / 1000.0 : 0.0;
    final totalDist = (f[9] is num) ? (f[9] as num) / 100.0 : 0.0;

    DateTime? startTime = (rawStartTs is int) ? FitFieldScaling.decodeTimestamp(rawStartTs) : null;
    DateTime? endTime = (rawEndTs is int) ? FitFieldScaling.decodeTimestamp(rawEndTs) : null;

    if (startTime != null) {
      // Some Garmin devices write the activity start timestamp into lap field #253 for every lap.
      // When #253 is missing or not strictly after startTime, derive true lap endTime from startTime + totalElapsed.
      if ((endTime == null || !endTime.isAfter(startTime)) && totalElapsed > 0.0) {
        endTime = startTime.add(Duration(milliseconds: (totalElapsed * 1000.0).round()));
      }
    } else if (endTime != null) {
      startTime = endTime.subtract(Duration(milliseconds: (totalElapsed * 1000.0).round()));
    }

    final rawAvgSpeed = f[110] ?? f[13];
    final rawMaxSpeed = f[111] ?? f[14];
    final rawAvgCad = f[17];
    final rawMaxCad = f[18];

    // In session/lap summaries, Garmin cadence may be total SPM or strides/min
    double? avgCadence;
    if (rawAvgCad is num) {
      avgCadence = rawAvgCad <= 125 ? rawAvgCad.toDouble() * 2.0 : rawAvgCad.toDouble();
    }
    double? maxCadence;
    if (rawMaxCad is num) {
      maxCadence = rawMaxCad <= 125 ? rawMaxCad.toDouble() * 2.0 : rawMaxCad.toDouble();
    }

    return RawLap(
      lapIndex: lapIndex,
      messageIndex: messageIndex,
      startTime: startTime,
      endTime: endTime,
      totalElapsedTimeSec: totalElapsed,
      totalTimerTimeSec: totalTimer,
      totalDistanceM: totalDist,
      intensity: (f[23] is int) ? f[23] as int : null,
      lapTrigger: (f[24] is int) ? f[24] as int : null,
      wktStepIndex: (f[71] is int) ? f[71] as int : null,
      avgSpeedMs: (rawAvgSpeed is num) ? (rawAvgSpeed / 1000.0) : null,
      maxSpeedMs: (rawMaxSpeed is num) ? (rawMaxSpeed / 1000.0) : null,
      avgHeartRateBpm: (f[15] is num) ? (f[15] as num).toDouble() : null,
      maxHeartRateBpm: (f[16] is num) ? (f[16] as num).toDouble() : null,
      avgCadenceSpm: avgCadence,
      maxCadenceSpm: maxCadence,
      avgPowerWatts: (f[19] is num) ? (f[19] as num).toDouble() : null,
      maxPowerWatts: (f[20] is num) ? (f[20] as num).toDouble() : null,
      totalAscentM: (f[21] is num) ? (f[21] as num).toDouble() : null,
      totalDescentM: (f[22] is num) ? (f[22] as num).toDouble() : null,
      avgVerticalOscillationMm: (f[77] is num) ? (f[77] as num) / 10.0 : null,
      avgStanceTimeMs: (f[79] is num) ? (f[79] as num) / 10.0 : null,
      avgVerticalRatioPercent: (f[80] is num) ? (f[80] as num) / 100.0 : null,
      avgStanceTimeBalancePercent: (f[81] is num) ? (f[81] as num) / 100.0 : null,
      avgStepLengthMm: (f[82] is num) ? (f[82] as num) / 10.0 : null,
    );
  }

  RawWorkout? _parseWorkout(Map<int, dynamic> f) {
    final rawName = f[8];
    final name = (rawName is String && rawName.isNotEmpty) ? rawName : null;
    final sport = f[4] is int ? f[4] as int : null;
    final numValidSteps = f[6] is int ? f[6] as int : null;
    if (name == null && sport == null && numValidSteps == null) {
      return null;
    }
    return RawWorkout(
      name: name,
      sport: sport,
      numValidSteps: numValidSteps,
    );
  }

  RawWorkoutStep? _parseWorkoutStep(Map<int, dynamic> f, int fallbackIndex) {
    final messageIndex = f[254] is int ? f[254] as int : fallbackIndex;
    final rawName = f[0];
    return RawWorkoutStep(
      messageIndex: messageIndex,
      stepName: (rawName is String && rawName.isNotEmpty) ? rawName : null,
      durationType: f[1] is int ? f[1] as int : null,
      durationValue: f[2] is int ? f[2] as int : null,
      targetType: f[3] is int ? f[3] as int : null,
      targetValue: f[4] is int ? f[4] as int : null,
      customTargetValueLow: f[5] is int ? f[5] as int : null,
      customTargetValueHigh: f[6] is int ? f[6] as int : null,
      intensity: f[7] is int ? f[7] as int : null,
    );
  }

  RawSession? _parseSession(Map<int, dynamic> f) {
    final rawTs = f[253];
    final startTime = (rawTs is int) ? FitFieldScaling.decodeTimestamp(rawTs) : null;
    final totalElapsed = (f[7] is num) ? (f[7] as num) / 1000.0 : 0.0;
    final totalTimer = (f[8] is num) ? (f[8] as num) / 1000.0 : 0.0;
    final totalDist = (f[9] is num) ? (f[9] as num) / 100.0 : 0.0;

    final rawAvgSpeed = f[124] ?? f[14];
    final rawMaxSpeed = f[125] ?? f[15];
    final rawAvgCad = f[18];
    final rawMaxCad = f[19];

    double? avgCadence;
    if (rawAvgCad is num) {
      avgCadence = rawAvgCad <= 125 ? rawAvgCad.toDouble() * 2.0 : rawAvgCad.toDouble();
    }
    double? maxCadence;
    if (rawMaxCad is num) {
      maxCadence = rawMaxCad <= 125 ? rawMaxCad.toDouble() * 2.0 : rawMaxCad.toDouble();
    }

    return RawSession(
      startTime: startTime,
      totalElapsedTimeSec: totalElapsed,
      totalTimerTimeSec: totalTimer,
      totalDistanceM: totalDist,
      totalAscentM: (f[22] is num) ? (f[22] as num).toDouble() : null,
      totalDescentM: (f[23] is num) ? (f[23] as num).toDouble() : null,
      totalCaloriesKcal: (f[11] is num) ? (f[11] as num).toInt() : null,
      avgSpeedMs: (rawAvgSpeed is num) ? (rawAvgSpeed / 1000.0) : null,
      maxSpeedMs: (rawMaxSpeed is num) ? (rawMaxSpeed / 1000.0) : null,
      avgHeartRateBpm: (f[16] is num) ? (f[16] as num).toDouble() : null,
      maxHeartRateBpm: (f[17] is num) ? (f[17] as num).toDouble() : null,
      avgCadenceSpm: avgCadence,
      maxCadenceSpm: maxCadence,
      avgPowerWatts: (f[20] is num) ? (f[20] as num).toDouble() : null,
      maxPowerWatts: (f[21] is num) ? (f[21] as num).toDouble() : null,
      normalizedPowerWatts: (f[34] is num) ? (f[34] as num).toDouble() : null,
      avgVerticalOscillationMm: (f[89] is num) ? (f[89] as num) / 10.0 : null,
      avgStanceTimePercent: (f[90] is num) ? (f[90] as num) / 100.0 : null,
      avgStanceTimeMs: (f[91] is num) ? (f[91] as num) / 10.0 : null,
      avgVerticalRatioPercent: (f[92] is num) ? (f[92] as num) / 100.0 : null,
      avgStanceTimeBalancePercent: (f[93] is num) ? (f[93] as num) / 100.0 : null,
      avgStepLengthMm: (f[94] is num) ? (f[94] as num) / 10.0 : null,
      aerobicTrainingEffect: (f[24] is num) ? (f[24] as num) / 10.0 : null,
      anaerobicTrainingEffect: (f[25] is num) ? (f[25] as num) / 10.0 : null,
      sport: (f[5] is int) ? f[5] as int : null,
      subSport: (f[6] is int) ? f[6] as int : null,
    );
  }

  RawDeviceInfo? _parseDeviceInfo(Map<int, dynamic> f) {
    final devIdx = f[0] as int?;
    final devType = (f[1] ?? f[25]) as int?;
    final mfg = f[2] as int?;
    final serial = f[3] as int?;
    final prod = f[4] as int?;
    final swVer = (f[5] is num) ? (f[5] as num) / 100.0 : null;
    final batt = f[11] as int?;
    final src = f[25] as int?;

    String? role;
    if (prod == 2593 || devType == 124 || devType == 30) {
      role = 'Garmin Running Dynamics Pod (Waist CoM Tier 1)';
    } else if (prod == 4606 || devType == 120 || (mfg == 1 && prod == 4606)) {
      role = 'Garmin HRM-200 Chest Strap';
    } else if (prod == 4313 || prod == 3865 || devIdx == 0) {
      role = 'Garmin Epix 2 Pro';
    }

    return RawDeviceInfo(
      deviceIndex: devIdx,
      deviceType: devType,
      manufacturerId: mfg,
      productId: prod,
      serialNumber: serial,
      softwareVersion: swVer,
      batteryStatus: batt,
      sourceType: src,
      sensorRoleName: role,
    );
  }

  RawUserProfile? _parseUserProfile(Map<int, dynamic> f) {
    final gender = f[1] as int?;
    final age = f[2] as int?;
    final height = (f[3] is num) ? (f[3] as num) / 100.0 : null;
    final weight = (f[4] is num) ? (f[4] as num) / 10.0 : null;
    final restHr = (f[5] is num) ? (f[5] as num).toDouble() : null;

    if (height == null && weight == null && restHr == null) return null;

    return RawUserProfile(
      gender: gender,
      ageYears: age,
      heightM: height,
      weightKg: weight,
      restingHeartRateBpm: restHr,
    );
  }

  RawZonesTarget? _parseZonesTarget(Map<int, dynamic> f) {
    final maxHr = (f[1] is num) ? (f[1] as num).toDouble() : null;
    final lthr = (f[2] is num) ? (f[2] as num).toDouble() : null;
    final ftp = (f[3] is num) ? (f[3] as num).toDouble() : null;

    if (maxHr == null && lthr == null && ftp == null) return null;

    return RawZonesTarget(
      maxHeartRateBpm: maxHr,
      thresholdHeartRateBpm: lthr,
      functionalThresholdPowerWatts: ftp,
    );
  }

  List<double> _parseHrv(Map<int, dynamic> f) {
    final list = <double>[];
    final raw = f[0];
    if (raw is List) {
      for (final item in raw) {
        if (item is num && item > 0 && item < 5000) {
          list.add(item.toDouble());
        }
      }
    } else if (raw is num && raw > 0 && raw < 5000) {
      list.add(raw.toDouble());
    }
    return list;
  }
}
