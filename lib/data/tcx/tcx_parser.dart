import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../domain/models/detected_hardware.dart';
import '../../domain/models/raw_fit_activity.dart';
import '../../domain/services/fit_device_registry.dart';
import '../../domain/services/signal_cleaner.dart';
import '../fit/activity_ingestor.dart';

/// Zero-dependency pure-Dart Garmin Training Center XML v2 (`.tcx`) parser.
class TcxParser {
  const TcxParser();

  static double? normalizeTcxCadence(double? raw) {
    if (raw == null || !raw.isFinite) return null;
    if (raw > 40.0 && raw <= 125.0) return raw * 2.0;
    if (raw > 125.0 && raw <= 240.0) return raw;
    return null;
  }

  /// Checks if uncompressed bytes appear to be an XML/TCX document (ignoring optional UTF-8 BOM & leading whitespace).
  static bool looksLikeTcxXml(Uint8List bytes) {
    if (bytes.length < 10) return false;
    int start = 0;
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      start = 3;
    }
    while (start < bytes.length &&
        (bytes[start] == 0x20 ||
            bytes[start] == 0x09 ||
            bytes[start] == 0x0A ||
            bytes[start] == 0x0D)) {
      start++;
    }
    if (start >= bytes.length || bytes[start] != 0x3C) return false; // '<'
    final end = math.min(bytes.length, start + 64);
    final head = ascii.decode(bytes.sublist(start, end), allowInvalid: true).toLowerCase();
    return head.startsWith('<?xml') || head.startsWith('<trainingcenterdatabase');
  }

  RawFitActivity parse(
    Uint8List bytes, {
    String fileName = 'activity.tcx',
    int? fileSizeBytes,
  }) {
    String xml = utf8.decode(bytes, allowMalformed: true);
    if (xml.startsWith('\uFEFF')) {
      xml = xml.substring(1);
    }

    if (!xml.toLowerCase().contains('<trainingcenterdatabase')) {
      throw const FitIngestionException(
        'Invalid TCX file: missing <TrainingCenterDatabase> root element',
      );
    }

    final creator = _extractCreator(xml);
    final rawLaps = <RawLap>[];
    final mutableTrackpoints = <_MutableTcxPoint>[];

    // Scan <Lap ...>...</Lap> blocks in document order
    int scanPos = 0;
    int lapIndex = 1;
    while (true) {
      final lapStart = _findOpenTag(xml, 'Lap', scanPos);
      if (lapStart == null) break;
      final lapEnd = _findCloseTag(xml, 'Lap', lapStart.contentStart);
      if (lapEnd == null) break;

      final lapAttrStartTime = _extractAttribute(lapStart.tagHeader, 'StartTime');
      final lapBody = xml.substring(lapStart.contentStart, lapEnd.tagStart);
      final lap = _parseLapBlock(
        lapBody: lapBody,
        lapIndex: lapIndex,
        startTimeAttr: lapAttrStartTime,
        outTrackpoints: mutableTrackpoints,
      );
      rawLaps.add(lap);
      lapIndex++;
      scanPos = lapEnd.tagEnd;
    }

    // Fallback: if <Trackpoint> exists outside <Lap>, extract directly
    if (mutableTrackpoints.isEmpty) {
      _extractTrackpointsFromSlice(xml, mutableTrackpoints);
    }

    if (mutableTrackpoints.isEmpty) {
      throw const FitIngestionException(
        'TCX file contains zero valid <Trackpoint> records',
      );
    }

    // Synthesize cumulative distance if missing, then derive 5-pt speed where <Speed> is absent
    _ensureCumulativeDistance(mutableTrackpoints);
    _deriveMissingSpeeds5Point(mutableTrackpoints);

    final records = <RawRecord>[
      for (final pt in mutableTrackpoints)
        RawRecord(
          timestamp: pt.timestamp,
          latitudeDeg: pt.latitudeDeg,
          longitudeDeg: pt.longitudeDeg,
          distanceM: pt.distanceM,
          speedMs: pt.speedMs,
          altitudeM: pt.altitudeM,
          heartRateBpm: pt.heartRateBpm,
          cadenceSpm: pt.cadenceSpm,
          powerWatts: pt.powerWatts,
        ),
    ];

    final session = _buildSession(rawLaps, records);
    final devices = <RawDeviceInfo>[
      if (creator.name != null && creator.name!.isNotEmpty)
        RawDeviceInfo(
          deviceIndex: 0,
          sourceType: 5,
          productName: creator.name,
          softwareVersion: creator.version,
          isSmartphoneApp: FitDeviceRegistry.isSmartphoneAppName(creator.name),
        ),
    ];

    return RawFitActivity(
      fileName: fileName,
      fileSizeBytes: fileSizeBytes ?? bytes.length,
      parsedAt: DateTime.now().toUtc(),
      sourceFormat: ActivitySourceFormat.tcx,
      session: session,
      laps: rawLaps,
      records: records,
      devices: devices,
    );
  }

  ({String? name, double? version}) _extractCreator(String xml) {
    final creatorBlock = _extractFirstElementBody(xml, 'Creator');
    if (creatorBlock != null) {
      final name = _extractSimpleText(creatorBlock, 'Name');
      final ver = _extractVersionNumber(creatorBlock);
      if (name != null && name.isNotEmpty) {
        return (name: name, version: ver);
      }
    }
    final authorBlock = _extractFirstElementBody(xml, 'Author');
    if (authorBlock != null) {
      final name = _extractSimpleText(authorBlock, 'Name');
      final ver = _extractVersionNumber(authorBlock);
      if (name != null && name.isNotEmpty) {
        return (name: name, version: ver);
      }
    }
    return (name: null, version: null);
  }

  double? _extractVersionNumber(String block) {
    final verBlock = _extractFirstElementBody(block, 'Version');
    if (verBlock == null) return null;
    final maj = _extractSimpleText(verBlock, 'VersionMajor');
    final min = _extractSimpleText(verBlock, 'VersionMinor');
    if (maj == null) return null;
    final majInt = int.tryParse(maj);
    if (majInt == null) return null;
    final minInt = int.tryParse(min ?? '0') ?? 0;
    return double.tryParse('$majInt.$minInt');
  }

  RawLap _parseLapBlock({
    required String lapBody,
    required int lapIndex,
    required String? startTimeAttr,
    required List<_MutableTcxPoint> outTrackpoints,
  }) {
    final startCount = outTrackpoints.length;

    // Extract trackpoints from <Track>...</Track> blocks within this lap
    int trackScan = 0;
    while (true) {
      final trackOpen = _findOpenTag(lapBody, 'Track', trackScan);
      if (trackOpen == null) break;
      final trackClose = _findCloseTag(lapBody, 'Track', trackOpen.contentStart);
      if (trackClose == null) break;
      final trackSlice = lapBody.substring(trackOpen.contentStart, trackClose.tagStart);
      _extractTrackpointsFromSlice(trackSlice, outTrackpoints);
      trackScan = trackClose.tagEnd;
    }

    // Header & footer parts outside <Track>...</Track> hold lap summary scalars
    final nonTrackBuf = StringBuffer();
    int cursor = 0;
    int scanTrack = 0;
    while (true) {
      final tOpen = _findOpenTag(lapBody, 'Track', scanTrack);
      if (tOpen == null) break;
      final tClose = _findCloseTag(lapBody, 'Track', tOpen.contentStart);
      if (tClose == null) break;
      nonTrackBuf.write(lapBody.substring(cursor, tOpen.tagStart));
      cursor = tClose.tagEnd;
      scanTrack = tClose.tagEnd;
    }
    if (cursor < lapBody.length) {
      nonTrackBuf.write(lapBody.substring(cursor));
    }
    final headerSlice = nonTrackBuf.toString();

    final parsedStart = startTimeAttr != null ? DateTime.tryParse(startTimeAttr)?.toUtc() : null;
    final totalTimeSec = _parseDouble(_extractSimpleText(headerSlice, 'TotalTimeSeconds')) ?? 0.0;
    final distanceM = _parseDouble(_extractSimpleText(headerSlice, 'DistanceMeters')) ?? 0.0;
    final avgHrBody = _extractFirstElementBody(headerSlice, 'AverageHeartRateBpm');
    final maxHrBody = _extractFirstElementBody(headerSlice, 'MaximumHeartRateBpm');
    final avgHr = avgHrBody != null ? _parseDouble(_extractSimpleText(avgHrBody, 'Value')) : null;
    final maxHr = maxHrBody != null ? _parseDouble(_extractSimpleText(maxHrBody, 'Value')) : null;

    final intensityRaw = _extractSimpleText(headerSlice, 'Intensity')?.toLowerCase();
    final int intensity = intensityRaw == 'resting' ? 1 : 0;

    final avgSpeed = _parseDouble(_extractSimpleText(headerSlice, 'AvgSpeed'));
    final rawAvgCad = _parseDouble(
      _extractSimpleText(headerSlice, 'AvgRunCadence') ??
          _extractSimpleText(headerSlice, 'Cadence'),
    );
    final avgCad = normalizeTcxCadence(rawAvgCad);

    final lapPts = outTrackpoints.sublist(startCount);
    final DateTime? startTime =
        parsedStart ?? (lapPts.isNotEmpty ? lapPts.first.timestamp : null);
    DateTime? endTime;
    double effectiveElapsed = totalTimeSec;
    if (effectiveElapsed <= 0.0 && lapPts.length >= 2) {
      effectiveElapsed = lapPts.last.timestamp.difference(lapPts.first.timestamp).inMilliseconds / 1000.0;
    }
    if (startTime != null && effectiveElapsed > 0.0) {
      endTime = startTime.add(Duration(milliseconds: (effectiveElapsed * 1000.0).round()));
    } else if (lapPts.isNotEmpty) {
      endTime = lapPts.last.timestamp;
    }

    double effectiveDistance = distanceM;
    if (effectiveDistance <= 0.0 && lapPts.length >= 2) {
      final firstD = lapPts.first.distanceM;
      final lastD = lapPts.last.distanceM;
      if (firstD != null && lastD != null && lastD >= firstD) {
        effectiveDistance = lastD - firstD;
      }
    }

    return RawLap(
      lapIndex: lapIndex,
      messageIndex: lapIndex - 1,
      startTime: startTime,
      endTime: endTime,
      totalElapsedTimeSec: effectiveElapsed,
      totalTimerTimeSec: effectiveElapsed,
      totalDistanceM: effectiveDistance,
      intensity: intensity,
      avgSpeedMs: avgSpeed,
      avgHeartRateBpm: avgHr,
      maxHeartRateBpm: maxHr,
      avgCadenceSpm: avgCad,
    );
  }

  void _extractTrackpointsFromSlice(
    String slice,
    List<_MutableTcxPoint> out,
  ) {
    int pos = 0;
    while (true) {
      final open = _findOpenTag(slice, 'Trackpoint', pos);
      if (open == null) break;
      final close = _findCloseTag(slice, 'Trackpoint', open.contentStart);
      if (close == null) break;
      final body = slice.substring(open.contentStart, close.tagStart);
      final pt = _parseTrackpointBody(body);
      if (pt != null) {
        out.add(pt);
      }
      pos = close.tagEnd;
    }
  }

  _MutableTcxPoint? _parseTrackpointBody(String body) {
    DateTime? ts;
    double? lat;
    double? lon;
    double? alt;
    double? dist;
    double? hr;
    double? rawCad;
    double? speed;
    double? watts;

    bool inPosition = false;
    bool inHr = false;

    int i = 0;
    final len = body.length;
    while (i < len) {
      final lt = body.indexOf('<', i);
      if (lt < 0) break;
      final gt = body.indexOf('>', lt + 1);
      if (gt < 0) break;

      final tagRaw = body.substring(lt + 1, gt).trim();
      i = gt + 1;
      if (tagRaw.isEmpty || tagRaw.startsWith('!') || tagRaw.startsWith('?')) {
        continue;
      }

      if (tagRaw.startsWith('/')) {
        final closeLocal = _localTagName(tagRaw.substring(1));
        if (closeLocal == 'position') inPosition = false;
        if (closeLocal == 'heartratebpm') inHr = false;
        continue;
      }

      final isSelfClosing = tagRaw.endsWith('/');
      final local = _localTagName(tagRaw);
      if (isSelfClosing) continue;

      if (local == 'position') {
        inPosition = true;
        continue;
      }
      if (local == 'heartratebpm') {
        inHr = true;
        continue;
      }
      if (local == 'extensions' || local == 'tpx') {
        continue;
      }

      // Leaf scalar tags
      final nextLt = body.indexOf('<', i);
      if (nextLt < 0) break;
      final valueStr = _unescapeXml(body.substring(i, nextLt).trim());

      switch (local) {
        case 'time':
          ts = DateTime.tryParse(valueStr)?.toUtc();
          break;
        case 'latitudedegrees':
          if (inPosition || lat == null) lat = _parseDouble(valueStr);
          break;
        case 'longitudedegrees':
          if (inPosition || lon == null) lon = _parseDouble(valueStr);
          break;
        case 'altitudemeters':
          alt = _parseDouble(valueStr);
          break;
        case 'distancemeters':
          dist = _parseDouble(valueStr);
          break;
        case 'value':
          if (inHr) hr = _parseDouble(valueStr);
          break;
        case 'runcadence':
        case 'cadence':
          rawCad ??= _parseDouble(valueStr);
          break;
        case 'speed':
          speed = _parseDouble(valueStr);
          break;
        case 'watts':
          watts = _parseDouble(valueStr);
          break;
      }
    }

    if (ts == null) return null;

    return _MutableTcxPoint(
      timestamp: ts,
      latitudeDeg: lat,
      longitudeDeg: lon,
      altitudeM: alt,
      distanceM: dist,
      heartRateBpm: hr,
      cadenceSpm: normalizeTcxCadence(rawCad),
      speedMs: speed,
      powerWatts: watts,
    );
  }

  void _ensureCumulativeDistance(List<_MutableTcxPoint> pts) {
    final hasAnyDist = pts.any((p) => p.distanceM != null);
    if (!hasAnyDist) {
      double cum = 0.0;
      double? prevLat;
      double? prevLon;
      for (final pt in pts) {
        if (SignalCleaner.isCoordSane(pt.latitudeDeg, pt.longitudeDeg)) {
          if (prevLat != null && prevLon != null) {
            cum += SignalCleaner.haversineDistanceM(
              prevLat,
              prevLon,
              pt.latitudeDeg!,
              pt.longitudeDeg!,
            );
          }
          prevLat = pt.latitudeDeg;
          prevLon = pt.longitudeDeg;
        }
        pt.distanceM = cum;
      }
      return;
    }

    // Forward-fill & GPS-fill any occasional null distanceM holes
    double lastDist = 0.0;
    double? prevLat;
    double? prevLon;
    for (final pt in pts) {
      if (pt.distanceM != null) {
        lastDist = math.max(lastDist, pt.distanceM!);
        pt.distanceM = lastDist;
      } else {
        if (prevLat != null &&
            prevLon != null &&
            SignalCleaner.isCoordSane(pt.latitudeDeg, pt.longitudeDeg)) {
          lastDist += SignalCleaner.haversineDistanceM(
            prevLat,
            prevLon,
            pt.latitudeDeg!,
            pt.longitudeDeg!,
          );
        }
        pt.distanceM = lastDist;
      }
      if (SignalCleaner.isCoordSane(pt.latitudeDeg, pt.longitudeDeg)) {
        prevLat = pt.latitudeDeg;
        prevLon = pt.longitudeDeg;
      }
    }
  }

  void _deriveMissingSpeeds5Point(List<_MutableTcxPoint> pts) {
    final n = pts.length;
    if (n == 0) return;
    if (pts.every((p) => p.speedMs != null)) return;

    final tSec = List<double>.filled(n, 0.0);
    final t0 = pts.first.timestamp;
    for (int i = 0; i < n; i++) {
      tSec[i] = pts[i].timestamp.difference(t0).inMilliseconds / 1000.0;
    }

    // Partition into contiguous temporal blocks broken where dt > 3.0s or dt <= 0
    final blockIds = List<int>.filled(n, 0);
    final blockLo = List<int>.filled(n, 0);
    final blockHi = List<int>.filled(n, n - 1);
    int curBlock = 0;
    int startIdx = 0;
    for (int i = 1; i <= n; i++) {
      final isBreak = (i == n) ||
          ((tSec[i] - tSec[i - 1]) > 3.0) ||
          ((tSec[i] - tSec[i - 1]) <= 0.0);
      if (isBreak) {
        final endIdx = i - 1;
        for (int k = startIdx; k <= endIdx; k++) {
          blockIds[k] = curBlock;
          blockLo[k] = startIdx;
          blockHi[k] = endIdx;
        }
        curBlock++;
        startIdx = i;
      }
    }

    // Detect single-interval GPS jumps where raw Δd / Δt > 12.0 m/s
    final isSpike = List<bool>.filled(n, false);
    for (int i = 1; i < n; i++) {
      if (blockIds[i] != blockIds[i - 1]) continue;
      final dt = tSec[i] - tSec[i - 1];
      if (dt > 0.0) {
        final dd = (pts[i].distanceM ?? 0.0) - (pts[i - 1].distanceM ?? 0.0);
        if (dd / dt > 12.0) {
          isSpike[i] = true;
        }
      }
    }

    for (int i = 0; i < n; i++) {
      if (pts[i].speedMs != null) continue;
      if (isSpike[i]) {
        pts[i].speedMs = null;
        continue;
      }

      final bLo = blockLo[i];
      final bHi = blockHi[i];

      // Sample immediately following a >3.0s pause/dropout gets v=0.0 for Stage 2 pause trimming
      if (i == bLo && i > 0) {
        pts[i].speedMs = 0.0;
        continue;
      }

      int left = math.max(bLo, i - 2);
      int right = math.min(bHi, i + 2);
      while (left < i && isSpike[left]) {
        left++;
      }
      while (right > i && isSpike[right]) {
        right--;
      }

      final dt = tSec[right] - tSec[left];
      if (dt <= 0.0) {
        pts[i].speedMs = null;
        continue;
      }

      final dd = math.max(0.0, (pts[right].distanceM ?? 0.0) - (pts[left].distanceM ?? 0.0));
      final v = dd / dt;
      pts[i].speedMs = v > 12.0 ? null : v;
    }
  }

  RawSession _buildSession(List<RawLap> laps, List<RawRecord> records) {
    final double totalDist = laps.isNotEmpty
        ? laps.fold<double>(0.0, (sum, l) => sum + l.totalDistanceM)
        : (records.last.distanceM ?? 0.0);
    final double totalElapsed = laps.isNotEmpty
        ? laps.fold<double>(0.0, (sum, l) => sum + l.totalElapsedTimeSec)
        : (records.length >= 2
            ? records.last.timestamp.difference(records.first.timestamp).inMilliseconds / 1000.0
            : 0.0);

    return RawSession(
      startTime: records.first.timestamp,
      totalElapsedTimeSec: totalElapsed,
      totalTimerTimeSec: totalElapsed,
      totalDistanceM: totalDist,
      sport: 1, // Running
    );
  }

  static _OpenTag? _findOpenTag(String xml, String localName, int startIndex) {
    final targetLower = localName.toLowerCase();
    int pos = startIndex;
    while (pos < xml.length) {
      final lt = xml.indexOf('<', pos);
      if (lt < 0) return null;
      final gt = xml.indexOf('>', lt + 1);
      if (gt < 0) return null;
      final header = xml.substring(lt + 1, gt).trim();
      if (!header.startsWith('/') &&
          !header.startsWith('!') &&
          !header.startsWith('?')) {
        final local = _localTagName(header);
        if (local == targetLower && !header.endsWith('/')) {
          return _OpenTag(
            tagStart: lt,
            contentStart: gt + 1,
            tagHeader: header,
          );
        }
      }
      pos = gt + 1;
    }
    return null;
  }

  static _CloseTag? _findCloseTag(String xml, String localName, int startIndex) {
    final targetLower = localName.toLowerCase();
    int pos = startIndex;
    int depth = 1;
    while (pos < xml.length) {
      final lt = xml.indexOf('<', pos);
      if (lt < 0) return null;
      final gt = xml.indexOf('>', lt + 1);
      if (gt < 0) return null;
      final header = xml.substring(lt + 1, gt).trim();
      if (header.startsWith('!') || header.startsWith('?')) {
        pos = gt + 1;
        continue;
      }
      if (header.startsWith('/')) {
        final local = _localTagName(header.substring(1));
        if (local == targetLower) {
          depth--;
          if (depth == 0) {
            return _CloseTag(tagStart: lt, tagEnd: gt + 1);
          }
        }
      } else if (!header.endsWith('/')) {
        final local = _localTagName(header);
        if (local == targetLower) {
          depth++;
        }
      }
      pos = gt + 1;
    }
    return null;
  }

  static String? _extractFirstElementBody(String xml, String localName) {
    final open = _findOpenTag(xml, localName, 0);
    if (open == null) return null;
    final close = _findCloseTag(xml, localName, open.contentStart);
    if (close == null) return null;
    return xml.substring(open.contentStart, close.tagStart);
  }

  static String? _extractSimpleText(String xml, String localName) {
    final body = _extractFirstElementBody(xml, localName);
    if (body == null) return null;
    final trimmed = _unescapeXml(body.trim());
    return trimmed.isEmpty ? null : trimmed;
  }

  static String? _extractAttribute(String tagHeader, String attrName) {
    final match = RegExp(
      '$attrName\\s*=\\s*["\']([^"\']*)["\']',
      caseSensitive: false,
    ).firstMatch(tagHeader);
    if (match == null) return null;
    return _unescapeXml(match.group(1) ?? '');
  }

  static String _localTagName(String rawTagHeader) {
    int end = 0;
    while (end < rawTagHeader.length) {
      final ch = rawTagHeader.codeUnitAt(end);
      if (ch == 0x20 || ch == 0x09 || ch == 0x0A || ch == 0x0D || ch == 0x2F) {
        break;
      }
      end++;
    }
    final full = rawTagHeader.substring(0, end);
    final colon = full.indexOf(':');
    final local = colon >= 0 ? full.substring(colon + 1) : full;
    return local.toLowerCase();
  }

  static String _unescapeXml(String input) {
    if (!input.contains('&')) return input;
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'");
  }

  static double? _parseDouble(String? text) {
    if (text == null || text.isEmpty) return null;
    final parsed = double.tryParse(text.trim());
    if (parsed == null || !parsed.isFinite) return null;
    return parsed;
  }
}

class _OpenTag {
  final int tagStart;
  final int contentStart;
  final String tagHeader;

  const _OpenTag({
    required this.tagStart,
    required this.contentStart,
    required this.tagHeader,
  });
}

class _CloseTag {
  final int tagStart;
  final int tagEnd;

  const _CloseTag({
    required this.tagStart,
    required this.tagEnd,
  });
}

class _MutableTcxPoint {
  final DateTime timestamp;
  final double? latitudeDeg;
  final double? longitudeDeg;
  final double? altitudeM;
  double? distanceM;
  final double? heartRateBpm;
  final double? cadenceSpm;
  double? speedMs;
  final double? powerWatts;

  _MutableTcxPoint({
    required this.timestamp,
    this.latitudeDeg,
    this.longitudeDeg,
    this.altitudeM,
    this.distanceM,
    this.heartRateBpm,
    this.cadenceSpm,
    this.speedMs,
    this.powerWatts,
  });
}
