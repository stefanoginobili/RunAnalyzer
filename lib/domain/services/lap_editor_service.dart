import 'dart:math' as math;

import '../models/activity_trim.dart';
import '../models/editable_lap.dart';
import '../models/raw_fit_activity.dart';
import 'signal_cleaner.dart';
import 'trim_detector_service.dart';

class LapEditorService {
  static const double minLapDistanceM = 50.0;

  const LapEditorService();

  List<EditableLap> fromFitLaps({
    required List<ResolvedRawLap> resolvedRawLaps,
    required double rawTotalDistanceM,
  }) {
    final positive =
        resolvedRawLaps.where((l) => l.rawDistanceM > 1e-6).toList();
    if (positive.isEmpty) {
      return fromAuto1Km(rawTotalDistanceM: rawTotalDistanceM);
    }

    final totalDist = rawTotalDistanceM > 0.0
        ? rawTotalDistanceM
        : positive.last.rawEndDistanceM;
    final out = <EditableLap>[];
    for (int i = 0; i < positive.length; i++) {
      final resolved = positive[i];
      final startDist = i == 0 ? 0.0 : out.last.endDistanceM;
      final rawEnd = resolved.rawEndDistanceM.clamp(startDist, totalDist).toDouble();
      final endDist =
          i == positive.length - 1 ? math.max(startDist, totalDist) : rawEnd;
      out.add(EditableLap(
        lapIndex: i + 1,
        startDistanceM: startDist,
        endDistanceM: endDist,
        phase: resolved.resolvedPhase,
        isPhaseManuallyEdited: false,
      ));
    }
    return out;
  }

  List<EditableLap> fromAuto1Km({required double rawTotalDistanceM}) {
    if (rawTotalDistanceM <= 0.0) return const [];

    final mMax = (rawTotalDistanceM / 1000.0).floor();
    final interior = <double>[
      for (int m = 1; m <= mMax; m++) 1000.0 * m,
    ];
    if (interior.isNotEmpty &&
        (rawTotalDistanceM - interior.last) < minLapDistanceM) {
      interior.removeLast();
    }

    final out = <EditableLap>[];
    double start = 0.0;
    int idx = 1;
    for (final boundary in interior) {
      out.add(EditableLap(
        lapIndex: idx++,
        startDistanceM: start,
        endDistanceM: boundary,
        phase: LapPhase.unknown,
        isPhaseManuallyEdited: false,
      ));
      start = boundary;
    }
    out.add(EditableLap(
      lapIndex: idx,
      startDistanceM: start,
      endDistanceM: rawTotalDistanceM,
      phase: LapPhase.unknown,
      isPhaseManuallyEdited: false,
    ));
    return out;
  }

  bool canAddMarkerAt(List<EditableLap> laps, double distanceM) {
    return _findSplitTargetIndex(laps, distanceM) != null;
  }

  List<EditableLap> addMarkerAt(List<EditableLap> laps, double distanceM) {
    final targetIdx = _findSplitTargetIndex(laps, distanceM);
    if (targetIdx == null) return laps;

    final target = laps[targetIdx];
    final clampedDist = distanceM
        .clamp(
          target.startDistanceM + minLapDistanceM,
          target.endDistanceM - minLapDistanceM,
        )
        .toDouble();

    final updated = <EditableLap>[
      ...laps.sublist(0, targetIdx),
      target.copyWith(endDistanceM: clampedDist),
      target.copyWith(startDistanceM: clampedDist),
      ...laps.sublist(targetIdx + 1),
    ];
    return _renumberSequentially(updated);
  }

  List<EditableLap> removeMarkerAt(List<EditableLap> laps, int markerIndex) {
    if (markerIndex < 0 || markerIndex >= laps.length - 1) {
      return laps;
    }

    final left = laps[markerIndex];
    final right = laps[markerIndex + 1];
    final takeRight = right.distanceM > left.distanceM;
    final merged = EditableLap(
      lapIndex: left.lapIndex,
      startDistanceM: left.startDistanceM,
      endDistanceM: right.endDistanceM,
      phase: takeRight ? right.phase : left.phase,
      isPhaseManuallyEdited:
          takeRight ? right.isPhaseManuallyEdited : left.isPhaseManuallyEdited,
    );

    final updated = <EditableLap>[
      ...laps.sublist(0, markerIndex),
      merged,
      ...laps.sublist(markerIndex + 2),
    ];
    return _renumberSequentially(updated);
  }

  List<EditableLap> moveMarkerTo(
    List<EditableLap> laps,
    int markerIndex,
    double newDistanceM,
  ) {
    if (markerIndex < 0 || markerIndex >= laps.length - 1) {
      return laps;
    }

    final left = laps[markerIndex];
    final right = laps[markerIndex + 1];
    final minAllowed = left.startDistanceM + minLapDistanceM;
    final maxAllowed = right.endDistanceM - minLapDistanceM;
    if (minAllowed > maxAllowed) {
      return laps;
    }

    final clamped = newDistanceM.clamp(minAllowed, maxAllowed).toDouble();
    if ((clamped - left.endDistanceM).abs() < 1e-9) {
      return laps;
    }

    final updated = List<EditableLap>.from(laps);
    updated[markerIndex] = left.copyWith(endDistanceM: clamped);
    updated[markerIndex + 1] = right.copyWith(startDistanceM: clamped);
    return updated;
  }

  List<EditableLap> setLapPhase(
    List<EditableLap> laps,
    int lapIndex,
    LapPhase phase,
  ) {
    return laps
        .map((lap) => lap.lapIndex == lapIndex
            ? lap.copyWith(phase: phase, isPhaseManuallyEdited: true)
            : lap)
        .toList();
  }

  ActivityTrimRange? detectPhaseTrimRange({
    required List<EditableLap> editableLaps,
    required List<CleanedRecordData> fullCleaned,
    TrimDetectorService trimDetector = const TrimDetectorService(),
  }) {
    if (editableLaps.isEmpty || fullCleaned.isEmpty) return null;

    final fullRange = trimDetector.fullRangeForCleaned(fullCleaned);
    final rawTotalDist = fullRange.rawTotalDistanceM > 0.0
        ? fullRange.rawTotalDistanceM
        : editableLaps.last.endDistanceM;
    if (rawTotalDist <= 0.0) return null;

    final kCount = editableLaps.length;
    int kWuCount = 0;
    while (kWuCount < kCount &&
        editableLaps[kWuCount].phase == LapPhase.warmup) {
      kWuCount++;
    }

    int kCdStartIdx = kCount;
    int idx = kCount - 1;
    while (idx >= 0 && editableLaps[idx].phase == LapPhase.cooldown) {
      kCdStartIdx = idx;
      idx--;
    }

    final hasWu = kWuCount >= 1;
    final hasCd = kCdStartIdx < kCount;
    if (!hasWu && !hasCd) return null;
    if (kWuCount >= kCdStartIdx) return null;

    final dStart = hasWu ? editableLaps[kWuCount - 1].endDistanceM : 0.0;
    final dEnd = hasCd ? editableLaps[kCdStartIdx].startDistanceM : rawTotalDist;
    if (dEnd <= dStart) return null;

    final dCore = dEnd - dStart;
    if (dCore < math.max(400.0, 0.15 * rawTotalDist)) {
      return null;
    }

    final projected = trimDetector.projectRangeFromDistance(
      fullCleaned: fullCleaned,
      startDistanceM: dStart,
      endDistanceM: dEnd,
    );
    if (projected.trimmedActiveSec < 120.0 || !projected.isTrimmed) {
      return null;
    }
    return projected;
  }

  int? _findSplitTargetIndex(List<EditableLap> laps, double distanceM) {
    for (int i = 0; i < laps.length; i++) {
      final lap = laps[i];
      if (distanceM >= lap.startDistanceM + minLapDistanceM - 1e-6 &&
          distanceM <= lap.endDistanceM - minLapDistanceM + 1e-6) {
        return i;
      }
    }
    return null;
  }

  List<EditableLap> _renumberSequentially(List<EditableLap> laps) {
    return [
      for (int i = 0; i < laps.length; i++) laps[i].copyWith(lapIndex: i + 1),
    ];
  }
}
