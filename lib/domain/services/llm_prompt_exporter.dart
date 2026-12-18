import 'dart:math' as math;

import '../models/analyzed_activity.dart';
import '../models/app_locale.dart';
import '../models/detected_hardware.dart';
import '../models/editable_lap.dart';
import '../models/llm_prompt_export.dart';
import '../models/raw_fit_activity.dart';
import '../models/runner_profile.dart';
import '../models/session_run_type.dart';
import '../models/split_summary.dart';
import 'activity_phase_filter_service.dart';
import 'heuristic_warmup_detector.dart';
import 'signal_cleaner.dart';

class LlmPromptExporter {
  final SignalCleaner _signalCleaner;
  final ActivityPhaseFilterService _phaseFilter;

  const LlmPromptExporter({
    SignalCleaner signalCleaner = const SignalCleaner(),
    ActivityPhaseFilterService phaseFilter = const ActivityPhaseFilterService(),
  })  : _signalCleaner = signalCleaner,
        _phaseFilter = phaseFilter;

  /// Resolves the deterministic §17.2.2 Auto base bin width in seconds.
  static int computeAutoBaseBinWidthSec(double totalActiveSec) {
    final activeMin = totalActiveSec / 60.0;
    if (activeMin <= 30.0) return 5;
    if (activeMin <= 60.0) return 10;
    if (activeMin <= 105.0) return 15;
    if (activeMin <= 180.0) return 20;
    return 30;
  }

  /// Strips directory prefixes, control chars, and unsafe characters from [rawName].
  static String sanitizeBaseName(String rawName) {
    final stripped = rawName.split(RegExp(r'[/\\]')).last.trim();
    final safe = stripped.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final collapsed = safe.replaceAll(RegExp(r'_+'), '_').replaceAll(RegExp(r'^\.+'), '');
    return collapsed.isEmpty ? 'activity' : collapsed;
  }

  /// Builds the export download filename (`{stem}_llm_1hz_prompt.txt` or `_llm_prompt.txt`).
  static String buildDownloadFileName(
    String rawFileName, {
    required LlmExportMode mode,
  }) {
    final base = sanitizeBaseName(rawFileName);
    final stem = base.replaceAll(
      RegExp(r'\.(fit|tcx|zip)$', caseSensitive: false),
      '',
    );
    final finalStem = stem.isEmpty ? 'activity' : stem;
    return mode == LlmExportMode.full1Hz
        ? '${finalStem}_llm_1hz_prompt.txt'
        : '${finalStem}_llm_prompt.txt';
  }

  LlmPromptPackage export({
    required AnalyzedActivity activity,
    required RunnerProfile profile,
    required AppLocale locale,
    LlmExportGranularity granularity = LlmExportGranularity.auto,
    LlmExportMode mode = LlmExportMode.compact,
    List<CleanedRecordData>? fullCleanedRecords,
  }) {
    final raw = activity.rawActivity;
    final rawRecords = raw.records;
    final n = rawRecords.length;

    final List<CleanedRecordData> cleaned = (fullCleanedRecords != null &&
            fullCleanedRecords.length == n)
        ? fullCleanedRecords
        : _signalCleaner.cleanRecords(rawRecords);

    // Stage-1 raw masking without smoothing, gap interpolation, or altitude coercion
    int maskedSentinelCount = 0;
    int activeSampleCount = 0;
    final maskedRecords = List<Stage1MaskedRecord>.generate(n, (i) {
      final m = SignalCleaner.maskRawRecord(rawRecords[i]);
      maskedSentinelCount += m.maskedFieldCount;
      if (cleaned[i].isRunningActive) {
        activeSampleCount++;
      }
      return m;
    }, growable: false);

    final rawDists = HeuristicWarmupDetector.computeMonotonicDistances(cleaned);
    final double rawTotalDistM = rawDists.isNotEmpty
        ? rawDists.last
        : activity.rawTotalDistanceM;
    final double rawTotalElapsedS = cleaned.isNotEmpty
        ? cleaned.last.elapsedSec
        : activity.rawTotalElapsedSec;
    final double rawTotalActiveS = activity.rawTotalActiveSec > 0.0
        ? activity.rawTotalActiveSec
        : _computeActiveSecFromCleaned(cleaned);

    // Temperature stats from raw records within plausible ambient/wrist range
    final tempStats = _computeTempStats(rawRecords);

    // Resolve stream coverage on actual Stage-1-masked telemetry
    final coverage = _computeStreamCoverage(
      activity: activity,
      maskedRecords: maskedRecords,
      hasTemp: tempStats != null,
    );

    // Partition all records across ALL editableLaps (1..K)
    final bool hasSyntheticFallbackLap = activity.editableLaps.isEmpty;
    final List<EditableLap> allLaps = hasSyntheticFallbackLap
        ? [
            EditableLap(
              lapIndex: 1,
              startDistanceM: 0.0,
              endDistanceM: rawTotalDistM,
              phase: LapPhase.unknown,
            ),
          ]
        : activity.editableLaps;

    final owners = _assignAllRecords(
      laps: allLaps,
      cleaned: cleaned,
      rawDists: rawDists,
    );

    final recordsByLap = <int, List<int>>{
      for (final lap in allLaps) lap.lapIndex: <int>[],
    };
    for (int i = 0; i < n; i++) {
      final list = recordsByLap[owners[i]];
      if (list != null) {
        list.add(i);
      }
    }

    // Aggregate [LAPS] rows across ALL K laps
    final lapRows = _buildLapRows(
      activity: activity,
      allLaps: allLaps,
      hasSyntheticFallbackLap: hasSyntheticFallbackLap,
      cleaned: cleaned,
      maskedRecords: maskedRecords,
      recordsByLap: recordsByLap,
      hasAlt: coverage.hasAltitude,
    );

    int? totalAscentM;
    int? totalDescentM;
    if (coverage.hasAltitude) {
      totalAscentM = lapRows.fold<int>(0, (s, r) => s + (r.ascM ?? 0));
      totalDescentM = lapRows.fold<int>(0, (s, r) => s + (r.descM ?? 0));
    }

    // Determine effective bin width and build [TELEMETRY] before writing [CONTEXT]
    final int? effectiveBinWidthSec = _resolveEffectiveBinWidth(
      mode: mode,
      granularity: granularity,
      rawTotalActiveS: rawTotalActiveS,
    );

    List<_CompactTelemetryBin> compactBins = const [];
    int totalCompactPauseS = 0;
    if (mode == LlmExportMode.compact && effectiveBinWidthSec != null) {
      compactBins = _buildCompactBins(
        allLaps: allLaps,
        recordsByLap: recordsByLap,
        cleaned: cleaned,
        maskedRecords: maskedRecords,
        rawDists: rawDists,
        granularity: granularity,
        baseBinWidthSec: effectiveBinWidthSec,
        lapElapsedByIndex: {
          for (final r in lapRows) r.lapIndex: r.elapsedS.toDouble(),
        },
      );
      totalCompactPauseS = compactBins.fold<int>(0, (s, b) => s + b.pauseS);
    }

    // Hardware classification & 14-rule caveats
    final hw = activity.detectedHardware;
    final altitudeSource = _classifyAltitudeSource(hw, coverage.hasAltitude);
    final powerSource = _classifyPowerSource(hw, coverage.hasPower);
    final caveats = _evaluateCaveats(
      activity: activity,
      profile: profile,
      hw: hw,
      coverage: coverage,
      altitudeSource: altitudeSource,
      locale: locale,
    );

    final sanitizedFileName = sanitizeBaseName(raw.fileName);
    final downloadFileName = buildDownloadFileName(raw.fileName, mode: mode);

    final buf = StringBuffer();
    // 1. [INSTRUCTIONS]
    buf.writeln(_instructionsBlock(locale));
    buf.writeln();

    // 2. [CONTEXT]
    _writeContextBlock(
      buf: buf,
      activity: activity,
      profile: profile,
      hw: hw,
      sanitizedFileName: sanitizedFileName,
      rawTotalDistM: rawTotalDistM,
      rawTotalElapsedS: rawTotalElapsedS,
      rawTotalActiveS: rawTotalActiveS,
      totalAscentM: totalAscentM,
      totalDescentM: totalDescentM,
      tempStats: tempStats,
      rawRecordCount: n,
      activeSampleCount: activeSampleCount,
      maskedSentinelCount: maskedSentinelCount,
      altitudeSource: altitudeSource,
      powerSource: powerSource,
      coverage: coverage,
      showZeroPauseNote:
          mode == LlmExportMode.compact &&
          effectiveBinWidthSec != null &&
          totalCompactPauseS == 0,
    );
    buf.writeln();

    // 3. [SENSOR_CAVEATS]
    _writeCaveatsBlock(buf, caveats);
    buf.writeln();

    // 4. [WORKOUT_PLAN] (omitted when absent)
    if (raw.workout != null || raw.workoutSteps.isNotEmpty) {
      _writeWorkoutPlanBlock(buf, raw);
      buf.writeln();
    }

    // 5. [LAPS]
    _writeLapsBlock(buf, lapRows);

    // 6. [TELEMETRY] (omitted in compact + lapsOnly)
    int rowCount = 0;
    if (mode == LlmExportMode.compact && effectiveBinWidthSec != null) {
      buf.writeln();
      _writeCompactTelemetryBlock(
        buf: buf,
        bins: compactBins,
        includePauseCol: totalCompactPauseS > 0,
        binWidthLabel: granularity == LlmExportGranularity.auto
            ? 'auto_base_${effectiveBinWidthSec}s'
            : '${effectiveBinWidthSec}s',
      );
      rowCount = compactBins.length;
    } else if (mode == LlmExportMode.full1Hz) {
      buf.writeln();
      _writeFull1HzTelemetryBlock(
        buf: buf,
        owners: owners,
        cleaned: cleaned,
        maskedRecords: maskedRecords,
        rawDists: rawDists,
      );
      rowCount = n;
    }

    final text = buf.toString();
    final charCount = text.length;
    final estimatedTokens = (charCount / 3.6).ceil();

    return LlmPromptPackage(
      text: text,
      charCount: charCount,
      estimatedTokens: estimatedTokens,
      rowCount: rowCount,
      lapCount: lapRows.length,
      effectiveBinWidthSec: effectiveBinWidthSec,
      fileName: downloadFileName,
      mode: mode,
      granularity: granularity,
      triggeredCaveatIds: List<String>.unmodifiable(
        caveats.map((c) => c.id),
      ),
      availableStreams: List<String>.unmodifiable(coverage.availableStreams),
      unavailableStreams: List<String>.unmodifiable(coverage.unavailableStreams),
    );
  }

  List<int> _assignAllRecords({
    required List<EditableLap> laps,
    required List<CleanedRecordData> cleaned,
    required List<double> rawDists,
  }) {
    final owners = _phaseFilter.assignRecordsToLaps(laps, cleaned);
    if (laps.isEmpty) return owners;
    final firstIdx = laps.first.lapIndex;
    final lastIdx = laps.last.lapIndex;
    final firstStart = laps.first.startDistanceM;
    for (int i = 0; i < owners.length; i++) {
      if (owners[i] <= 0) {
        owners[i] = rawDists[i] <= firstStart ? firstIdx : lastIdx;
      }
    }
    return owners;
  }

  static int? _resolveEffectiveBinWidth({
    required LlmExportMode mode,
    required LlmExportGranularity granularity,
    required double rawTotalActiveS,
  }) {
    if (mode == LlmExportMode.full1Hz) return 1;
    switch (granularity) {
      case LlmExportGranularity.auto:
        return computeAutoBaseBinWidthSec(rawTotalActiveS);
      case LlmExportGranularity.s10:
        return 10;
      case LlmExportGranularity.s30:
        return 30;
      case LlmExportGranularity.lapsOnly:
        return null;
    }
  }

  static double _computeActiveSecFromCleaned(List<CleanedRecordData> cleaned) {
    double total = 0.0;
    for (int i = 0; i < cleaned.length; i++) {
      if (!cleaned[i].isRunningActive) continue;
      final dt = i > 0
          ? (cleaned[i].elapsedSec - cleaned[i - 1].elapsedSec).clamp(0.0, 5.0)
          : 1.0;
      total += dt;
    }
    return total;
  }

  static _TempStats? _computeTempStats(List<RawRecord> rawRecords) {
    double? minT;
    double? maxT;
    double sumT = 0.0;
    int count = 0;
    for (final r in rawRecords) {
      final t = r.temperatureCelsius;
      if (t == null || !t.isFinite || t < -30.0 || t > 60.0) continue;
      minT = minT == null ? t : math.min(minT, t);
      maxT = maxT == null ? t : math.max(maxT, t);
      sumT += t;
      count++;
    }
    if (count == 0) return null;
    return _TempStats(
      minC: minT!,
      avgC: sumT / count,
      maxC: maxT!,
    );
  }

  static _StreamCoverage _computeStreamCoverage({
    required AnalyzedActivity activity,
    required List<Stage1MaskedRecord> maskedRecords,
    required bool hasTemp,
  }) {
    bool hasAnyRawAlt = false;
    bool hasAnyHr = false;
    bool hasAnyCad = false;
    bool hasAnyPwr = false;
    bool hasAnyGct = false;
    bool hasAnyVo = false;
    bool hasAnyBal = false;
    bool hasAnyStepLen = false;

    for (final m in maskedRecords) {
      if (m.altitudeM != null) hasAnyRawAlt = true;
      if (m.heartRateBpm != null) hasAnyHr = true;
      if (m.cadenceSpm != null) hasAnyCad = true;
      if (m.powerWatts != null) hasAnyPwr = true;
      if (m.stanceTimeMs != null) hasAnyGct = true;
      if (m.verticalOscillationMm != null) hasAnyVo = true;
      if (m.stanceTimeBalancePercent != null) hasAnyBal = true;
      if (m.stepLengthMm != null) hasAnyStepLen = true;
    }

    final hasRawData = maskedRecords.isNotEmpty;
    final streams = activity.detectedHardware.streams;
    final hasGps = activity.hasValidGpsTrack;
    final hasAltitude = hasRawData ? hasAnyRawAlt : streams.hasAltitude;
    final hasHeartRate = hasRawData ? hasAnyHr : streams.hasHeartRate;
    final hasCadence = hasRawData ? hasAnyCad : streams.hasCadence;
    final hasPower = hasRawData ? hasAnyPwr : streams.hasPower;
    final hasStanceTime = hasRawData ? hasAnyGct : streams.hasStanceTime;
    final hasVo = hasRawData ? hasAnyVo : streams.hasVerticalOscillation;
    final hasBalance = hasRawData ? hasAnyBal : streams.hasGctBalance;
    final hasRd = hasRawData
        ? (hasAnyGct || hasAnyVo || hasAnyBal)
        : streams.hasRunningDynamics;

    final entries = <(String, bool)>[
      ('gps_track', hasGps),
      ('altitude', hasAltitude),
      ('heart_rate', hasHeartRate),
      ('cadence', hasCadence),
      ('power', hasPower),
      ('stance_time', hasStanceTime),
      ('vertical_oscillation', hasVo),
      ('gct_balance', hasBalance),
      ('step_length', hasAnyStepLen),
      ('temperature', hasTemp),
    ];

    return _StreamCoverage(
      hasAltitude: hasAltitude,
      hasHeartRate: hasHeartRate,
      hasPower: hasPower,
      hasRunningDynamics: hasRd,
      hasTemperature: hasTemp,
      availableStreams: [
        for (final (name, present) in entries)
          if (present) name,
      ],
      unavailableStreams: [
        for (final (name, present) in entries)
          if (!present) name,
      ],
    );
  }

  static String _classifyAltitudeSource(
    DetectedHardwareProfile hw,
    bool hasAltitude,
  ) {
    if (!hasAltitude) return 'none';
    if (hw.sourceFormat == ActivitySourceFormat.fit &&
        !hw.primaryRecorder.isSmartphone &&
        hw.primaryRecorder.manufacturerId == 1) {
      return 'barometric';
    }
    return 'gps_or_unverified';
  }

  static String _classifyPowerSource(
    DetectedHardwareProfile hw,
    bool hasPower,
  ) {
    if (!hasPower) return 'none';
    if (hw.isStrydPower) return 'Stryd Footpod';
    if (hw.primaryRecorder.manufacturerId == 1) {
      return 'Garmin Native (wrist/RD-pod model)';
    }
    return 'External / Native (non-Stryd)';
  }

  List<LlmExportCaveat> _evaluateCaveats({
    required AnalyzedActivity activity,
    required RunnerProfile profile,
    required DetectedHardwareProfile hw,
    required _StreamCoverage coverage,
    required String altitudeSource,
    required AppLocale locale,
  }) {
    final isIt = locale == AppLocale.it;
    final out = <LlmExportCaveat>[];

    if (coverage.hasHeartRate &&
        (hw.hrSourceType == HrSourceType.opticalWrist ||
            hw.hrSourceType == HrSourceType.unspecified)) {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_HR_OPTICAL',
        message: isIt
            ? 'La FC proviene da sensore ottico al polso PPG (o sorgente non verificata): soggetta a cadence lock (~170-185 bpm), cali da vasocostrizione al freddo e ritardo di 10-20 s sulle ripetute brevi.'
            : 'HR is optical wrist PPG (or unverified source): susceptible to cadence lock (~170-185 bpm plateaus), cold vasoconstriction dropouts, and 10-20 s lag on short intervals.',
      ));
    }

    if (coverage.hasRunningDynamics &&
        hw.inferredPlacementTier == SensorPlacementTier.tier1PelvicCoM) {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_RD_TIER1_PELVIC',
        message: isIt
            ? 'Dinamiche di corsa misurate al centro di massa pelvico (RD Pod Gold Standard). Un posizionamento decentrato della clip su pantaloncini larghi può introdurre un offset statico nel bilanciamento S/D del tempo di contatto.'
            : 'Running Dynamics measured at Pelvic CoM (Gold Standard RD Pod). Off-center clip placement on loose shorts can introduce a static L/R GCT balance offset.',
      ));
    }

    if (coverage.hasRunningDynamics &&
        hw.inferredPlacementTier == SensorPlacementTier.tier2ThoracicStrap) {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_RD_TIER2_CHEST',
        message: isIt
            ? 'Dinamiche di corsa misurate tramite fascia toracica (alta affidabilità). L\'oscillazione verticale tende a risultare ~0.5-1.0 cm più alta rispetto al sensore pelvico per l\'inclinazione del busto.'
            : 'Running Dynamics measured via Thoracic Chest Strap (High Confidence). Vertical Oscillation typically reads ~0.5-1.0 cm higher than Pelvic CoM due to torso pitch.',
      ));
    }

    if (coverage.hasRunningDynamics &&
        hw.inferredPlacementTier == SensorPlacementTier.tier3Footpod) {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_RD_TIER3_FOOTPOD',
        message: isIt
            ? 'Sensore footpod (es. Stryd): alta precisione di passo, distanza, potenza e tempo di contatto; il montaggio su un solo piede non fornisce bilanciamento bilaterale S/D.'
            : 'Footpod sensor (e.g., Stryd): high pace, distance, power, and GCT precision; single-foot mounting provides no bilateral L/R GCT balance.',
      ));
    }

    if (coverage.hasRunningDynamics &&
        (hw.inferredPlacementTier == SensorPlacementTier.tier4WristOnly ||
            hw.placementConfidence ==
                DetectedPlacementConfidence.assumedUnknownFallback)) {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_RD_TIER4_WRIST',
        message: isIt
            ? 'Dinamiche di corsa stimate dall\'oscillazione del polso (o posizionamento non verificato): minore precisione di tempo di contatto e oscillazione verticale, nessun bilanciamento S/D, sensibile ai movimenti del braccio (controllo orologio, borracce, gel).'
            : 'Running Dynamics estimated from wrist arm-swing (or unverified placement): lower GCT/VO precision, no L/R balance, sensitive to watch checks or holding bottles/gels.',
      ));
    }

    if (!coverage.hasRunningDynamics) {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_NO_RD',
        message: isIt
            ? 'I canali delle dinamiche di corsa (GCT, VO, bilanciamento S/D) sono assenti in questo file. Non stimarli o inventarli.'
            : 'Running Dynamics channels (GCT, VO, L/R Balance) are absent in this file. Do NOT infer or fabricate them.',
      ));
    }

    if (coverage.hasPower &&
        !hw.isStrydPower &&
        hw.primaryRecorder.manufacturerId == 1) {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_POWER_GARMIN',
        message: isIt
            ? 'La potenza di corsa è Garmin Native (legge ~15-25% in più rispetto a Stryd/watt ciclistici). Non confrontare W o W/kg grezzi con i riferimenti Stryd.'
            : 'Running Power is Garmin Native (reads ~15-25% higher than Stryd/cycling watts). Do NOT benchmark raw W or W/kg against Stryd norms.',
      ));
    }

    if (altitudeSource == 'gps_or_unverified') {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_ALT_GPS',
        message: isIt
            ? 'L\'altimetria è derivata da GPS (o barometro non verificato): le variazioni di micropendenza e il dislivello cumulato presentano rumore elevato.'
            : 'Altitude is GPS-derived (or unverified barometer): micro-grade variations and cumulative ascent/descent carry elevated noise.',
      ));
    }

    if (hw.sourceFormat == ActivitySourceFormat.tcx) {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_TCX_SPEED',
        message: isIt
            ? 'La sorgente è un file .tcx: la velocità è differenziata da GPS (maggiore jitter su finestre brevi) e i metadati dei sensori ANT+/BLE e le dinamiche di corsa sono assenti.'
            : 'Source is .tcx: speed is GPS-differentiated (higher short-window jitter) and ANT+/BLE sensor metadata and Running Dynamics are absent.',
      ));
    }

    if (!activity.gpsTrackQuality.hasValidGpsTrack) {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_INDOOR_NO_GPS',
        message: isIt
            ? 'Nessuna traccia GPS outdoor valida rilevata (indoor/tapis roulant o GPS disattivato): passo e distanza dipendono dalla calibrazione inerziale e la meccanica su tapis roulant altera GCT, VO e rigidezza.'
            : 'No valid outdoor GPS track detected (indoor/treadmill or GPS-off): speed and distance rely on inertial calibration, and treadmill belt mechanics alter GCT, VO, and stiffness.',
      ));
    }

    if (coverage.hasTemperature) {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_TEMP_WRIST',
        message: isIt
            ? 'La temperatura del dispositivo proviene da un termistore al polso sovrastimato di +5 C / +12 C rispetto all\'aria reale per il calore cutaneo. Non diagnosticare stress termico dalla sola temperatura del dispositivo.'
            : 'Device temperature is from a wrist-worn thermistor biased +5 C to +12 C above true ambient air temperature due to skin heat. Never diagnose heat stress from device temperature alone.',
      ));
    }

    if (profile.id == 'default-runner') {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_PROFILE_DEFAULT',
        message: isIt
            ? 'Il profilo atleta usa valori predefiniti di segnaposto: conferma peso reale, altezza e soglie FC/passo in Fase 1 prima di basarti su calcoli dipendenti da massa o zone.'
            : 'Athlete profile uses an unconfigured default placeholder: confirm actual weight, height, and HR/pace thresholds in Phase 1 before relying on mass/zone-dependent math.',
      ));
    }

    final fitWeight = activity.rawActivity.userProfile?.weightKg;
    if (fitWeight != null && (profile.weightKg - fitWeight).abs() >= 2.0) {
      final pKg = profile.weightKg.toStringAsFixed(1);
      final fKg = fitWeight.toStringAsFixed(1);
      out.add(LlmExportCaveat(
        id: 'CAVEAT_WEIGHT_MISMATCH',
        message: isIt
            ? 'Il peso configurato nel profilo ($pKg kg) differisce dal peso nel file FIT ($fKg kg); conferma la massa corporea reale in Fase 1.'
            : 'Configured profile weight ($pKg kg) differs from FIT file user profile weight ($fKg kg); confirm true body mass in Phase 1.',
      ));
    }

    if (profile.explicitLegLengthCm == null ||
        profile.explicitLegLengthCm! <= 0) {
      out.add(LlmExportCaveat(
        id: 'CAVEAT_LEG_UNMEASURED',
        message: isIt
            ? 'La lunghezza gamba (L0) non è misurata esplicitamente; se calcoli la rigidezza della gamba secondo Morin (2005), usa la stima antropometrica di Winter L0 = 0.530 x H dichiarandola come stima.'
            : 'Standing leg length (L0) is not explicitly measured; if computing Morin (2005) spring-mass leg stiffness, use Winter\'s anthropometric estimate L0 = 0.530 x H and state it as an estimate.',
      ));
    }

    return out;
  }

  void _writeContextBlock({
    required StringBuffer buf,
    required AnalyzedActivity activity,
    required RunnerProfile profile,
    required DetectedHardwareProfile hw,
    required String sanitizedFileName,
    required double rawTotalDistM,
    required double rawTotalElapsedS,
    required double rawTotalActiveS,
    required int? totalAscentM,
    required int? totalDescentM,
    required _TempStats? tempStats,
    required int rawRecordCount,
    required int activeSampleCount,
    required int maskedSentinelCount,
    required String altitudeSource,
    required String powerSource,
    required _StreamCoverage coverage,
    required bool showZeroPauseNote,
  }) {
    final raw = activity.rawActivity;
    final startUtc =
        raw.session?.startTime ?? (raw.records.isNotEmpty ? raw.records.first.timestamp : null);
    final totalElapsedInt = rawTotalElapsedS.round();
    final activeRunningInt = rawTotalActiveS.round();
    final pausedNonRunningInt = math.max(0, totalElapsedInt - activeRunningInt);
    final runTypeProvenance =
        activity.isRunTypeManualOverride ? 'manual' : 'auto';
    final runTypeShort = activity.sessionRunType.shortLabel(AppLocale.en);
    final rec = hw.primaryRecorder;
    final recSw = rec.softwareVersion != null
        ? rec.softwareVersion!.toStringAsFixed(2)
        : 'unknown';
    final externalSensorsText = hw.externalSensors.isEmpty
        ? 'none'
        : hw.externalSensors.map((s) {
            final sw = s.softwareVersion != null
                ? ', sw=${s.softwareVersion!.toStringAsFixed(2)}'
                : '';
            return '${s.displayName} (${s.role.name}, ${s.protocol.name}$sw)';
          }).join('; ');
    final legText = (profile.explicitLegLengthCm != null &&
            profile.explicitLegLengthCm! > 0)
        ? profile.explicitLegLengthCm!.toStringAsFixed(1)
        : 'not_measured';
    final rftpText = profile.rFtpWatts != null && profile.rFtpWatts! > 0
        ? '${profile.rFtpWatts!.round()}'
        : 'not_set';
    final ageText = raw.userProfile?.ageYears?.toString() ?? 'not_in_file';
    final sexText = _decodeGender(raw.userProfile?.gender);
    final hrSensorName = hw.primaryHrSensor?.displayName ?? 'none';

    buf.writeln('[CONTEXT]');
    buf.writeln('file_name: $sanitizedFileName');
    buf.writeln('source_format: ${hw.sourceFormat.name.toUpperCase()}');
    buf.writeln('start_time_utc: ${startUtc?.toUtc().toIso8601String() ?? 'not_recorded'}');
    buf.writeln('sport: ${_decodeSport(raw.session?.sport)}');
    buf.writeln('sub_sport: ${_decodeSubSport(raw.session?.subSport)}');
    buf.writeln('outdoor_gps: ${activity.hasValidGpsTrack}');
    buf.writeln('gps_track_breaks: ${activity.gpsTrackQuality.trackBreakCount}');
    buf.writeln('total_distance_m: ${rawTotalDistM.round()}');
    buf.writeln('total_elapsed_s: $totalElapsedInt');
    buf.writeln('active_running_s: $activeRunningInt');
    buf.writeln('paused_or_non_running_s: $pausedNonRunningInt');
    buf.writeln('total_ascent_m: ${totalAscentM ?? 'not_recorded'}');
    buf.writeln('total_descent_m: ${totalDescentM ?? 'not_recorded'}');
    buf.writeln('run_type_mode: ${activity.runTypeMode.name}');
    buf.writeln('session_run_type: $runTypeShort ($runTypeProvenance)');
    buf.writeln('lap_source: ${activity.lapSource.name}');
    if (tempStats != null) {
      buf.writeln(
        'temp_c: min=${tempStats.minC.toStringAsFixed(1)}, avg=${tempStats.avgC.toStringAsFixed(1)}, max=${tempStats.maxC.toStringAsFixed(1)} (wrist_device_sensor)',
      );
    }
    buf.writeln('raw_record_count: $rawRecordCount');
    buf.writeln('active_sample_count: $activeSampleCount');
    buf.writeln('masked_sentinel_count: $maskedSentinelCount');
    if (showZeroPauseNote) {
      buf.writeln('total_pause_s: 0');
    }
    if (raw.rrIntervalsMs.isNotEmpty) {
      buf.writeln(
        'rr_intervals_count: ${raw.rrIntervalsMs.length} (raw stream omitted for token optimization; unfiltered R-R requires ectopic artifact cleaning before HRV/DFA-a1 analysis)',
      );
    }

    // Athlete profile (strictly redacted: no id, no name, no derived leg fallback)
    buf.writeln('weight_kg: ${profile.weightKg.toStringAsFixed(1)}');
    buf.writeln('height_cm: ${profile.heightCm.toStringAsFixed(1)}');
    buf.writeln('leg_length_cm: $legText');
    buf.writeln('resting_hr_bpm: ${profile.restingHr}');
    buf.writeln('max_hr_bpm: ${profile.maxHr}');
    buf.writeln('lthr_bpm: ${profile.lthr}');
    buf.writeln(
      'threshold_pace_s_per_km: ${profile.thresholdPaceSecPerKm.round()} (${_formatPaceCompact(profile.thresholdPaceSecPerKm)}/km)',
    );
    buf.writeln('rftp_w: $rftpText');
    buf.writeln('age_years: $ageText');
    buf.writeln('sex: $sexText');

    // Hardware & provenance (strictly redacted: no serial, MAC, ANT ID, battery)
    buf.writeln(
      'primary_recorder: ${rec.displayName} (mfr=${rec.manufacturerName ?? 'unknown'}, sw=$recSw, smartphone=${rec.isSmartphone})',
    );
    buf.writeln('external_sensors: $externalSensorsText');
    buf.writeln('hr_source_type: ${hw.hrSourceType.name} (sensor=$hrSensorName)');
    buf.writeln('rd_placement_tier: ${hw.inferredPlacementTier?.name ?? 'none'}');
    buf.writeln('placement_confidence: ${hw.placementConfidence.name}');
    buf.writeln('placement_reason: ${hw.placementReason.name}');
    buf.writeln('power_source: $powerSource');
    buf.writeln('altitude_source: $altitudeSource');
    buf.writeln('available_streams: ${coverage.availableStreams.join(', ')}');
    buf.writeln(
      'unavailable_streams: ${coverage.unavailableStreams.isEmpty ? 'none' : coverage.unavailableStreams.join(', ')}',
    );
  }

  static void _writeCaveatsBlock(
    StringBuffer buf,
    List<LlmExportCaveat> caveats,
  ) {
    buf.writeln('[SENSOR_CAVEATS]');
    if (caveats.isEmpty) {
      buf.writeln('- none');
      return;
    }
    for (final c in caveats) {
      buf.writeln('- [${c.id}] ${c.message}');
    }
  }

  static void _writeWorkoutPlanBlock(StringBuffer buf, RawFitActivity raw) {
    buf.writeln('[WORKOUT_PLAN]');
    buf.writeln('workout_name: ${_sanitizeInlineText(raw.workout?.name ?? 'unnamed')}');
    buf.writeln('target_modality: ${raw.workoutTargetModality.name}');
    if (raw.workoutSteps.isEmpty) return;

    buf.writeln(
      'step_idx,step_name,phase,duration_type,duration_val,target_type,target_val,target_low,target_high',
    );
    for (final step in raw.workoutSteps) {
      final durDecoded = _decodeWorkoutDuration(step);
      final tgtDecoded = _decodeWorkoutTarget(step);
      buf.writeln([
        step.messageIndex,
        _csvEscape(step.stepName ?? ''),
        step.phase.name,
        durDecoded.$1,
        _csvEscape(durDecoded.$2),
        tgtDecoded.$1,
        _csvEscape(tgtDecoded.$2),
        tgtDecoded.$3,
        tgtDecoded.$4,
      ].join(','));
    }
  }

  static (String, String) _decodeWorkoutDuration(RawWorkoutStep step) {
    final t = step.durationType;
    final v = step.durationValue;
    switch (t) {
      case 0:
        return ('time', v != null ? '${(v / 1000.0).round()}s' : '');
      case 1:
        return ('distance', v != null ? '${(v / 100.0).round()}m' : '');
      case 2:
        return ('hr_less_than', _decodeHrBoundWithUnit(v));
      case 3:
        return ('hr_greater_than', _decodeHrBoundWithUnit(v));
      case 4:
        return ('calories', v != null ? '${v}kcal' : '');
      case 5:
        return ('open', '');
      case 6:
        return (
          'repeat_until_steps_cmplt',
          'from_step=${v ?? ''};reps=${step.targetValue ?? ''}',
        );
      case 28:
        return ('lap_press', '');
      case null:
        return ('', '');
      default:
        return ('code_$t', v != null ? '$v' : '');
    }
  }

  static (String, String, String, String) _decodeWorkoutTarget(
    RawWorkoutStep step,
  ) {
    final t = step.targetType;
    final tv = step.targetValue;
    final low = step.customTargetValueLow;
    final high = step.customTargetValueHigh;
    final hasCustom = low != null || high != null;

    switch (t) {
      case 0:
        if (hasCustom) {
          return (
            'speed',
            '',
            low != null ? (low / 1000.0).toStringAsFixed(2) : '',
            high != null ? (high / 1000.0).toStringAsFixed(2) : '',
          );
        }
        return (
          'speed',
          (tv != null && tv > 0) ? 'zone_$tv' : '',
          '',
          '',
        );
      case 1:
        if (hasCustom) {
          return (
            'heart_rate',
            '',
            _decodeHrBound(low),
            _decodeHrBound(high),
          );
        }
        return (
          'heart_rate',
          (tv != null && tv > 0) ? 'zone_$tv' : '',
          '',
          '',
        );
      case 2:
        return ('open', '', '', '');
      case 3:
        if (hasCustom) {
          return (
            'cadence',
            '',
            low != null ? '$low' : '',
            high != null ? '$high' : '',
          );
        }
        return (
          'cadence',
          (tv != null && tv > 0) ? 'zone_$tv' : '',
          '',
          '',
        );
      case 4:
        if (hasCustom) {
          return (
            'power',
            '',
            _decodePowerBound(low),
            _decodePowerBound(high),
          );
        }
        return (
          'power',
          (tv != null && tv > 0) ? 'zone_$tv' : '',
          '',
          '',
        );
      case null:
        return ('', '', '', '');
      default:
        return (
          'code_$t',
          (tv != null && tv > 0) ? '$tv' : '',
          low != null ? '$low' : '',
          high != null ? '$high' : '',
        );
    }
  }

  static String _decodeHrBound(int? v) {
    if (v == null) return '';
    return v > 100 ? '${v - 100}' : '$v%max';
  }

  static String _decodeHrBoundWithUnit(int? v) {
    if (v == null) return '';
    return v > 100 ? '${v - 100}bpm' : '$v%max';
  }

  static String _decodePowerBound(int? v) {
    if (v == null) return '';
    return v > 1000 ? '${v - 1000}' : '$v%ftp';
  }

  List<_ExportLapRow> _buildLapRows({
    required AnalyzedActivity activity,
    required List<EditableLap> allLaps,
    required bool hasSyntheticFallbackLap,
    required List<CleanedRecordData> cleaned,
    required List<Stage1MaskedRecord> maskedRecords,
    required Map<int, List<int>> recordsByLap,
    required bool hasAlt,
  }) {
    final raw = activity.rawActivity;
    final bool alignFitLaps = activity.lapSource == LapSource.fitOriginal &&
        !hasSyntheticFallbackLap &&
        allLaps.length == raw.laps.length;

    final includedSummaryByIdx = <int, SplitSummary>{
      for (final s in activity.includedLapSummaries)
        if (s.originalLapIndex != null) s.originalLapIndex!: s,
    };

    final rows = <_ExportLapRow>[];
    for (int i = 0; i < allLaps.length; i++) {
      final lap = allLaps[i];
      final indices = recordsByLap[lap.lapIndex] ?? const <int>[];
      final activeIndices = [
        for (final idx in indices)
          if (cleaned[idx].isRunningActive) idx,
      ];

      int elapsedS;
      if (alignFitLaps && raw.laps[i].totalElapsedTimeSec > 0.0) {
        elapsedS = raw.laps[i].totalElapsedTimeSec.round();
      } else if (indices.isNotEmpty) {
        elapsedS = math.max(
          0,
          (cleaned[indices.last].elapsedSec -
                  cleaned[indices.first].elapsedSec +
                  1.0)
              .round(),
        );
      } else {
        elapsedS = 0;
      }

      double timerSec = 0.0;
      for (final idx in activeIndices) {
        final dt = idx > 0
            ? (cleaned[idx].elapsedSec - cleaned[idx - 1].elapsedSec)
                .clamp(0.0, 5.0)
            : 1.0;
        timerSec += dt;
      }
      final timerS = timerSec.round().clamp(0, elapsedS);
      final pauseS = math.max(0, elapsedS - timerS);

      int? ascM;
      int? descM;
      if (hasAlt) {
        double asc = 0.0;
        double desc = 0.0;
        double? prevAlt;
        for (final idx in indices) {
          final a = maskedRecords[idx].altitudeM;
          if (a != null) {
            if (prevAlt != null) {
              final dAlt = a - prevAlt;
              if (dAlt > 0) {
                asc += dAlt;
              } else if (dAlt < 0) {
                desc += -dAlt;
              }
            }
            prevAlt = a;
          }
        }
        ascM = asc.round();
        descM = desc.round();
      }

      final bool hasActive = activeIndices.isNotEmpty;
      final cardioPool = hasActive ? activeIndices : indices;
      final vAvg = _meanOf(cardioPool, (idx) => maskedRecords[idx].speedMs);
      final vMax = _maxOf(cardioPool, (idx) => maskedRecords[idx].speedMs);
      final hrAvg = _meanOf(cardioPool, (idx) => maskedRecords[idx].heartRateBpm);
      final hrMax = _maxOf(cardioPool, (idx) => maskedRecords[idx].heartRateBpm);

      final cadAvg =
          hasActive ? _meanOf(activeIndices, (idx) => maskedRecords[idx].cadenceSpm) : null;
      final cadMax =
          hasActive ? _maxOf(activeIndices, (idx) => maskedRecords[idx].cadenceSpm) : null;
      final pwrAvg =
          hasActive ? _meanOf(activeIndices, (idx) => maskedRecords[idx].powerWatts) : null;
      final pwrMax =
          hasActive ? _maxOf(activeIndices, (idx) => maskedRecords[idx].powerWatts) : null;
      final gctAvg =
          hasActive ? _meanOf(activeIndices, (idx) => maskedRecords[idx].stanceTimeMs) : null;
      final voAvg = hasActive
          ? _meanOf(activeIndices, (idx) => maskedRecords[idx].verticalOscillationMm)
          : null;
      final balLAvg = hasActive
          ? _meanOf(activeIndices, (idx) => maskedRecords[idx].stanceTimeBalancePercent)
          : null;
      final slMmAvg =
          hasActive ? _meanOf(activeIndices, (idx) => maskedRecords[idx].stepLengthMm) : null;

      final bool isIncluded =
          hasSyntheticFallbackLap ? true : activity.filterState.isIncluded(lap);
      final summary = includedSummaryByIdx[lap.lapIndex];
      final SessionRunType rt;
      final bool isManualRt;
      if (summary != null && summary.effectiveRunType != null) {
        rt = summary.effectiveRunType!;
        isManualRt = summary.isRunTypeManualOverride;
      } else {
        rt = lap.manualRunType ??
            activity.autoDetectedLapRunTypes[lap.lapIndex] ??
            activity.sessionRunType;
        isManualRt = lap.manualRunType != null;
      }
      final runTypeLabel =
          '${rt.shortLabel(AppLocale.en)}(${isManualRt ? 'man' : 'auto'})';

      final String trigger;
      final int? wktStep;
      if (alignFitLaps) {
        trigger = _decodeLapTrigger(raw.laps[i].lapTrigger);
        wktStep = raw.laps[i].wktStepIndex;
      } else if (activity.lapSource == LapSource.auto1Km) {
        trigger = 'auto_1km';
        wktStep = null;
      } else {
        trigger = 'custom';
        wktStep = null;
      }

      rows.add(_ExportLapRow(
        lapIndex: lap.lapIndex,
        phase: lap.phase.name,
        runType: runTypeLabel,
        uiInc: isIncluded ? 1 : 0,
        trigger: trigger,
        wktStep: wktStep,
        startM: lap.startDistanceM.round(),
        distM: lap.distanceM.round(),
        elapsedS: elapsedS,
        timerS: timerS,
        pauseS: pauseS,
        ascM: ascM,
        descM: descM,
        vAvgMs: vAvg,
        vMaxMs: vMax,
        hrAvg: hrAvg,
        hrMax: hrMax,
        cadAvg: cadAvg,
        cadMax: cadMax,
        pwrAvg: pwrAvg,
        pwrMax: pwrMax,
        gctAvg: gctAvg,
        voAvg: voAvg,
        balL: balLAvg,
        slCm: slMmAvg != null ? slMmAvg / 10.0 : null,
      ));
    }

    return rows;
  }

  static void _writeLapsBlock(StringBuffer buf, List<_ExportLapRow> rows) {
    final hasWktStep = rows.any((r) => r.wktStep != null);
    final hasAsc = rows.any((r) => r.ascM != null);
    final hasDesc = rows.any((r) => r.descM != null);
    final hasHr = rows.any((r) => r.hrAvg != null || r.hrMax != null);
    final hasCad = rows.any((r) => r.cadAvg != null || r.cadMax != null);
    final hasPwr = rows.any((r) => r.pwrAvg != null || r.pwrMax != null);
    final hasGct = rows.any((r) => r.gctAvg != null);
    final hasVo = rows.any((r) => r.voAvg != null);
    final hasBal = rows.any((r) => r.balL != null);
    final hasSl = rows.any((r) => r.slCm != null);

    buf.writeln('[LAPS]');
    buf.writeln('count: ${rows.length}');
    buf.writeln(
      'units: start_m/dist_m/asc_m/desc_m=m, elapsed_s/timer_s/pause_s=s, v_*=m/s, hr_*=bpm, cad_*=spm, pwr_*=W, gct_avg=ms, vo_avg=mm, bal_l=%Left, sl_cm=cm',
    );

    final headers = <String>[
      'lap',
      'phase',
      'run_type',
      'ui_inc',
      'trigger',
      if (hasWktStep) 'wkt_step',
      'start_m',
      'dist_m',
      'elapsed_s',
      'timer_s',
      'pause_s',
      if (hasAsc) 'asc_m',
      if (hasDesc) 'desc_m',
      'v_avg_ms',
      'v_max_ms',
      if (hasHr) 'hr_avg',
      if (hasHr) 'hr_max',
      if (hasCad) 'cad_avg',
      if (hasCad) 'cad_max',
      if (hasPwr) 'pwr_avg',
      if (hasPwr) 'pwr_max',
      if (hasGct) 'gct_avg',
      if (hasVo) 'vo_avg',
      if (hasBal) 'bal_l',
      if (hasSl) 'sl_cm',
    ];
    buf.writeln(headers.join(','));

    for (final r in rows) {
      final vals = <String>[
        '${r.lapIndex}',
        r.phase,
        r.runType,
        '${r.uiInc}',
        r.trigger,
        if (hasWktStep) _fmtInt(r.wktStep?.toDouble()),
        '${r.startM}',
        '${r.distM}',
        '${r.elapsedS}',
        '${r.timerS}',
        '${r.pauseS}',
        if (hasAsc) _fmtInt(r.ascM?.toDouble()),
        if (hasDesc) _fmtInt(r.descM?.toDouble()),
        _fmtFixed(r.vAvgMs, 2),
        _fmtFixed(r.vMaxMs, 2),
        if (hasHr) _fmtInt(r.hrAvg),
        if (hasHr) _fmtInt(r.hrMax),
        if (hasCad) _fmtInt(r.cadAvg),
        if (hasCad) _fmtInt(r.cadMax),
        if (hasPwr) _fmtInt(r.pwrAvg),
        if (hasPwr) _fmtInt(r.pwrMax),
        if (hasGct) _fmtInt(r.gctAvg),
        if (hasVo) _fmtInt(r.voAvg),
        if (hasBal) _fmtFixed(r.balL, 1),
        if (hasSl) _fmtInt(r.slCm),
      ];
      buf.writeln(vals.join(','));
    }
  }

  List<_CompactTelemetryBin> _buildCompactBins({
    required List<EditableLap> allLaps,
    required Map<int, List<int>> recordsByLap,
    required List<CleanedRecordData> cleaned,
    required List<Stage1MaskedRecord> maskedRecords,
    required List<double> rawDists,
    required LlmExportGranularity granularity,
    required int baseBinWidthSec,
    required Map<int, double> lapElapsedByIndex,
  }) {
    final bins = <_CompactTelemetryBin>[];
    double? prevBinEndElapsedSec;

    for (final lap in allLaps) {
      final indices = recordsByLap[lap.lapIndex] ?? const <int>[];
      if (indices.isEmpty) continue;

      final lapElapsed = lapElapsedByIndex[lap.lapIndex] ??
          (cleaned[indices.last].elapsedSec - cleaned[indices.first].elapsedSec + 1.0);
      final int wK;
      if (granularity == LlmExportGranularity.auto &&
          (lap.phase == LapPhase.active || lap.phase == LapPhase.interval) &&
          lapElapsed <= 180.0) {
        wK = math.min(baseBinWidthSec, 10);
      } else {
        wK = baseBinWidthSec;
      }

      // Partition records within this lap strictly (bins NEVER cross lap boundaries)
      final lapGroups = <List<int>>[];
      var current = <int>[];
      for (final idx in indices) {
        if (current.isEmpty ||
            (cleaned[idx].elapsedSec - cleaned[current.first].elapsedSec) >= wK) {
          current = <int>[idx];
          lapGroups.add(current);
        } else {
          current.add(idx);
        }
      }

      // Tail-Sliver Merge Guard: merge trailing sliver < max(3.0, W_k / 3.0)
      if (lapGroups.length >= 2) {
        final last = lapGroups.last;
        final lastSpan =
            (cleaned[last.last].elapsedSec - cleaned[last.first].elapsedSec) + 1.0;
        final minTailSpan = math.max(3.0, wK / 3.0);
        if (lastSpan < minTailSpan) {
          lapGroups[lapGroups.length - 2].addAll(last);
          lapGroups.removeLast();
        }
      }

      for (final group in lapGroups) {
        final firstElapsed = cleaned[group.first].elapsedSec;
        final lastElapsed = cleaned[group.last].elapsedSec;
        final int dtS = prevBinEndElapsedSec == null
            ? math.max(1, (lastElapsed - firstElapsed + 1.0).round())
            : math.max(1, (lastElapsed - prevBinEndElapsedSec).round());
        prevBinEndElapsedSec = lastElapsed;

        double pauseSec = 0.0;
        for (final idx in group) {
          if (idx > 0) {
            final dt = cleaned[idx].elapsedSec - cleaned[idx - 1].elapsedSec;
            if (dt > 3.0) {
              pauseSec += dt - 1.0;
              if (!cleaned[idx].isRunningActive) {
                pauseSec += 1.0;
              }
            } else if (!cleaned[idx].isRunningActive) {
              pauseSec += dt > 0.0 ? dt : 1.0;
            }
          } else if (!cleaned[idx].isRunningActive) {
            pauseSec += 1.0;
          }
        }
        final int pauseS = pauseSec.round().clamp(0, dtS);

        final activeInBin = [
          for (final idx in group)
            if (cleaned[idx].isRunningActive) idx,
        ];
        final hasActive = activeInBin.isNotEmpty;
        final cardioPool = hasActive ? activeInBin : group;

        final slMm = hasActive
            ? _meanOf(activeInBin, (idx) => maskedRecords[idx].stepLengthMm)
            : null;

        bins.add(_CompactTelemetryBin(
          lapIndex: lap.lapIndex,
          tS: lastElapsed.round(),
          dtS: dtS,
          distM: rawDists[group.last].round(),
          vMs: _meanOf(cardioPool, (idx) => maskedRecords[idx].speedMs),
          altM: _meanOf(group, (idx) => maskedRecords[idx].altitudeM),
          hrBpm: _meanOf(cardioPool, (idx) => maskedRecords[idx].heartRateBpm),
          cadSpm: hasActive
              ? _meanOf(activeInBin, (idx) => maskedRecords[idx].cadenceSpm)
              : null,
          pwrW: hasActive
              ? _meanOf(activeInBin, (idx) => maskedRecords[idx].powerWatts)
              : null,
          gctMs: hasActive
              ? _meanOf(activeInBin, (idx) => maskedRecords[idx].stanceTimeMs)
              : null,
          voMm: hasActive
              ? _meanOf(
                  activeInBin,
                  (idx) => maskedRecords[idx].verticalOscillationMm,
                )
              : null,
          balL: hasActive
              ? _meanOf(
                  activeInBin,
                  (idx) => maskedRecords[idx].stanceTimeBalancePercent,
                )
              : null,
          slCm: slMm != null ? slMm / 10.0 : null,
          pauseS: pauseS,
        ));
      }
    }

    return bins;
  }

  static void _writeCompactTelemetryBlock({
    required StringBuffer buf,
    required List<_CompactTelemetryBin> bins,
    required bool includePauseCol,
    required String binWidthLabel,
  }) {
    final hasAlt = bins.any((b) => b.altM != null);
    final hasHr = bins.any((b) => b.hrBpm != null);
    final hasCad = bins.any((b) => b.cadSpm != null);
    final hasPwr = bins.any((b) => b.pwrW != null);
    final hasGct = bins.any((b) => b.gctMs != null);
    final hasVo = bins.any((b) => b.voMm != null);
    final hasBal = bins.any((b) => b.balL != null);
    final hasSl = bins.any((b) => b.slCm != null);

    buf.writeln('[TELEMETRY]');
    buf.writeln('mode: compact ($binWidthLabel, rows=${bins.length})');
    buf.writeln(
      'units: t_s/dt_s/pause_s=s, dist_m=m, v_ms=m/s, alt_m=m, hr_bpm=bpm, cad_spm=spm, pwr_w=W, gct_ms=ms, vo_mm=mm, bal_l=%Left, sl_cm=cm',
    );

    final headers = <String>[
      'lap',
      't_s',
      'dt_s',
      'dist_m',
      'v_ms',
      if (hasAlt) 'alt_m',
      if (hasHr) 'hr_bpm',
      if (hasCad) 'cad_spm',
      if (hasPwr) 'pwr_w',
      if (hasGct) 'gct_ms',
      if (hasVo) 'vo_mm',
      if (hasBal) 'bal_l',
      if (hasSl) 'sl_cm',
      if (includePauseCol) 'pause_s',
    ];
    buf.writeln(headers.join(','));

    for (final b in bins) {
      final vals = <String>[
        '${b.lapIndex}',
        '${b.tS}',
        '${b.dtS}',
        '${b.distM}',
        _fmtFixed(b.vMs, 2),
        if (hasAlt) _fmtFixed(b.altM, 1),
        if (hasHr) _fmtInt(b.hrBpm),
        if (hasCad) _fmtInt(b.cadSpm),
        if (hasPwr) _fmtInt(b.pwrW),
        if (hasGct) _fmtInt(b.gctMs),
        if (hasVo) _fmtInt(b.voMm),
        if (hasBal) _fmtFixed(b.balL, 1),
        if (hasSl) _fmtInt(b.slCm),
        if (includePauseCol) '${b.pauseS}',
      ];
      buf.writeln(vals.join(','));
    }
  }

  static void _writeFull1HzTelemetryBlock({
    required StringBuffer buf,
    required List<int> owners,
    required List<CleanedRecordData> cleaned,
    required List<Stage1MaskedRecord> maskedRecords,
    required List<double> rawDists,
  }) {
    final hasAlt = maskedRecords.any((m) => m.altitudeM != null);
    final hasHr = maskedRecords.any((m) => m.heartRateBpm != null);
    final hasCad = maskedRecords.any((m) => m.cadenceSpm != null);
    final hasPwr = maskedRecords.any((m) => m.powerWatts != null);
    final hasGct = maskedRecords.any((m) => m.stanceTimeMs != null);
    final hasVo = maskedRecords.any((m) => m.verticalOscillationMm != null);
    final hasBal = maskedRecords.any((m) => m.stanceTimeBalancePercent != null);
    final hasSl = maskedRecords.any((m) => m.stepLengthMm != null);

    buf.writeln('[TELEMETRY]');
    buf.writeln('mode: full_1hz (stage1_masked_only, rows=${maskedRecords.length})');
    buf.writeln(
      'units: t_s=s, dist_m=m, v_ms=m/s, alt_m=m, hr_bpm=bpm, cad_spm=spm, pwr_w=W, gct_ms=ms, vo_mm=mm, bal_l=%Left, sl_cm=cm, act=1/0',
    );

    final headers = <String>[
      'lap',
      't_s',
      'dist_m',
      'v_ms',
      if (hasAlt) 'alt_m',
      if (hasHr) 'hr_bpm',
      if (hasCad) 'cad_spm',
      if (hasPwr) 'pwr_w',
      if (hasGct) 'gct_ms',
      if (hasVo) 'vo_mm',
      if (hasBal) 'bal_l',
      if (hasSl) 'sl_cm',
      'act',
    ];
    buf.writeln(headers.join(','));

    for (int i = 0; i < maskedRecords.length; i++) {
      final m = maskedRecords[i];
      final slCm = m.stepLengthMm != null ? m.stepLengthMm! / 10.0 : null;
      final vals = <String>[
        '${owners[i] > 0 ? owners[i] : 1}',
        '${cleaned[i].elapsedSec.round()}',
        '${rawDists[i].round()}',
        _fmtFixed(m.speedMs, 2),
        if (hasAlt) _fmtFixed(m.altitudeM, 1),
        if (hasHr) _fmtInt(m.heartRateBpm),
        if (hasCad) _fmtInt(m.cadenceSpm),
        if (hasPwr) _fmtInt(m.powerWatts),
        if (hasGct) _fmtInt(m.stanceTimeMs),
        if (hasVo) _fmtInt(m.verticalOscillationMm),
        if (hasBal) _fmtFixed(m.stanceTimeBalancePercent, 1),
        if (hasSl) _fmtInt(slCm),
        cleaned[i].isRunningActive ? '1' : '0',
      ];
      buf.writeln(vals.join(','));
    }
  }

  static double? _meanOf(List<int> indices, double? Function(int idx) getter) {
    double sum = 0.0;
    int count = 0;
    for (final idx in indices) {
      final v = getter(idx);
      if (v != null && v.isFinite) {
        sum += v;
        count++;
      }
    }
    return count > 0 ? sum / count : null;
  }

  static double? _maxOf(List<int> indices, double? Function(int idx) getter) {
    double? best;
    for (final idx in indices) {
      final v = getter(idx);
      if (v != null && v.isFinite) {
        best = best == null ? v : math.max(best, v);
      }
    }
    return best;
  }

  static String _fmtFixed(double? v, int decimals) {
    if (v == null || !v.isFinite) return '';
    return v.toStringAsFixed(decimals);
  }

  static String _fmtInt(double? v) {
    if (v == null || !v.isFinite) return '';
    return v.round().toString();
  }

  static String _formatPaceCompact(double secPerKm) {
    if (secPerKm <= 0.0 || !secPerKm.isFinite) return '0:00';
    final total = secPerKm.round();
    final m = total ~/ 60;
    final s = total % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  static String _decodeSport(int? sport) {
    switch (sport) {
      case 0:
        return 'generic';
      case 1:
      case null:
        return 'running';
      case 2:
        return 'cycling';
      case 5:
        return 'swimming';
      case 11:
        return 'walking';
      case 17:
        return 'hiking';
      default:
        return 'code_$sport';
    }
  }

  static String _decodeSubSport(int? subSport) {
    switch (subSport) {
      case 0:
      case null:
        return 'generic';
      case 1:
        return 'treadmill';
      case 2:
        return 'street';
      case 3:
        return 'trail';
      case 4:
        return 'track';
      case 6:
        return 'indoor_cycling';
      case 17:
        return 'virtual_activity';
      default:
        return 'code_$subSport';
    }
  }

  static String _decodeGender(int? gender) {
    switch (gender) {
      case 0:
        return 'female';
      case 1:
        return 'male';
      default:
        return 'not_in_file';
    }
  }

  static String _decodeLapTrigger(int? trigger) {
    switch (trigger) {
      case 0:
        return 'manual';
      case 1:
        return 'time';
      case 2:
        return 'distance';
      case 3:
        return 'pos_start';
      case 4:
        return 'pos_lap';
      case 5:
        return 'pos_waypoint';
      case 6:
        return 'pos_marked';
      case 7:
        return 'session_end';
      case 8:
        return 'fitness_equip';
      default:
        return 'other';
    }
  }

  static String _sanitizeInlineText(String raw) {
    return raw.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
  }

  static String _csvEscape(String raw) {
    final clean = _sanitizeInlineText(raw);
    if (clean.contains(',') || clean.contains('"')) {
      return '"${clean.replaceAll('"', '""')}"';
    }
    return clean;
  }

  static String _instructionsBlock(AppLocale locale) {
    if (locale == AppLocale.it) {
      return _instructionsIt;
    }
    return _instructionsEn;
  }

  static const String _instructionsEn = '''[INSTRUCTIONS]
ROLE: Act as an expert Exercise Physiologist, Running Biomechanics Specialist, and Endurance Running Coach.
OUTPUT LANGUAGE: Write ALL responses strictly in English.

DATA INTEGRITY: The dataset below contains ONLY raw/Stage-1-cleaned physical telemetry, lap structure, workout targets (if present), athlete parameters, and hardware provenance. Zero pre-computed biomechanical scores or verdicts are included so your analysis remains 100% independent.

MANDATORY 2-PHASE PROTOCOL:
- PHASE 1 (INTAKE GATE — DO NOT ANALYZE YET):
  1. Silently inspect all [CONTEXT], [SENSOR_CAVEATS], [WORKOUT_PLAN], [LAPS], and [TELEMETRY] data first.
  2. DO NOT produce the run analysis yet.
  3. Ask ONE concise, numbered list of AT MOST 6 to 8 high-leverage, targeted questions covering ONLY external context missing from the file and relevant to this specific run:
     - Session goal / training block / target race & date;
     - Overall RPE (1–10) and primary limiter (cardiovascular/breathing vs. muscular/legs);
     - Real ambient weather (air temperature, humidity, wind), running surface, road camber, and course geometry;
     - Footwear model & category (e.g., carbon-plated supershoe vs. daily trainer vs. trail) and wear state;
     - Pre-run readiness (sleep quality, accumulated training load/fatigue);
     - In-run fueling & hydration (carbs/h, fluids, electrolytes — ask especially if duration > 60 min);
     - Any pain, tightness, unilateral injury history, or intentional form cue practiced;
     - Any specific anomalies observed in the data (e.g., long pauses, pace/HR drops, or unverified profile values).
  4. Explicitly tell the runner they may answer briefly and skip any question they do not know. Cap intake to ONE question round unless the runner raises a critical injury/medical concern.

- PHASE 2 (DEEP ANALYSIS — ONLY AFTER THE RUNNER REPLIES):
  1. COMPUTATION RULE: If you have access to Python / Code Execution, parse the CSV tables programmatically to compute exact derived physiological and biomechanical metrics (e.g., Grade-Adjusted Pace, Morin 2005 vertical & leg spring stiffness, aerobic decoupling Pa:Hr / Pw:Hr, speed/grade-stratified mechanics, iso-pace early-vs-late fatigue drift, HR recovery on rest laps). If you do NOT have code execution, NEVER fabricate fake decimal precision—rely strictly on verifiable lap-to-lap and time-series patterns.
  2. SENSOR HONESTY: Strictly respect every caveat in [SENSOR_CAVEATS] and NEVER invent, estimate, or comment on metrics listed in unavailable_streams.
  3. DELIVERABLE STRUCTURE:
     a) Executive Summary & Goal/Workout Compliance;
     b) Pacing, Topography & Cardiovascular/Metabolic Response (HR kinetics, cardiac drift, HRR if intervals);
     c) Running Biomechanics & Neuromuscular Fatigue Evolution (contextualized by speed, grade, shoes, and sensor tier);
     d) Actionable Coaching Plan: Key Strengths + Top 2–3 Root-Cause Weaknesses with (1) Plain-language diagnosis, (2) In-run mental cues, and (3) Targeted drills, strength, or training adjustments.''';

  static const String _instructionsIt = '''[INSTRUCTIONS]
RUOLO: Agisci come Fisiologo dell'Esercizio, Specialista in Biomeccanica della Corsa e Running Coach di livello avanzato.
LINGUA DI OUTPUT: Scrivi TUTTE le risposte rigorosamente in italiano.

INTEGRITÀ DEI DATI: Il dataset sottostante contiene ESCLUSIVAMENTE telemetria fisica grezza/ripulita (Stage 1), struttura dei lap, obiettivi dell'allenamento (se presenti), profilo atleta e provenienza hardware. Non è incluso alcun punteggio o verdetto biomeccanico pre-calcolato, affinché la tua analisi sia indipendente al 100%.

PROTOCOLLO OBBLIGATORIO IN 2 FASI:
- FASE 1 (RACCOLTA CONTESTO — NON ESEGUIRE ANCORA L'ANALISI):
  1. Analizza silenziosamente tutti i blocchi [CONTEXT], [SENSOR_CAVEATS], [WORKOUT_PLAN], [LAPS] e [TELEMETRY].
  2. NON fornire ancora l'analisi della corsa.
  3. Poni UN SOLO elenco numerato e conciso di MASSIMO 6–8 domande mirate ad alto impatto, riguardanti ESCLUSIVAMENTE il contesto esterno non presente nel file e rilevante per questa specifica sessione:
     - Obiettivo della seduta / blocco di allenamento / gara target e data;
     - RPE complessivo (1–10) e fattore limitante principale (respiro/cardio vs. fatica muscolare/gambe);
     - Meteo reale (temperatura aria, umidità, vento), fondo/superficie, pendenza laterale della strada (camber) e tipologia di percorso;
     - Modello e categoria di scarpe (es. piastra in carbonio vs. daily trainer vs. trail) e stato di usura;
     - Stato di recupero pre-corsa (qualità del sonno, carico settimanale/fatica accumulata);
     - Integrazione e idratazione in corsa (carboidrati/ora, liquidi, elettroliti — chiedi soprattutto se durata > 60 min);
     - Eventuali dolori, fastidi, storico infortuni monolaterali o accorgimenti tecnici provati intenzionalmente;
     - Eventuali anomalie specifiche osservate nei dati (es. pause prolungate, cali improvvisi di passo/FC o dati profilo da confermare).
  4. Specifica chiaramente all'atleta che può rispondere in modo sintetico e saltare qualsiasi domanda di cui non conosce la risposta. Limita la raccolta a UN SOLO turno di domande, salvo emergano criticità fisiche/infortuni rilevanti.

- FASE 2 (ANALISI APPROFONDITA — SOLO DOPO LA RISPOSTA DELL'ATLETA):
  1. REGOLA DI CALCOLO: Se disponi di un ambiente Python / Code Execution, analizza programmaticamente le tabelle CSV per calcolare con esattezza le metriche fisiologiche e biomeccaniche derivate (es. Passo Aggiustato per Pendenza/GAP, rigidezza verticale e della gamba secondo Morin 2005, deriva/disaccoppiamento aerobico Pa:Hr e Pw:Hr, meccanica stratificata per velocità/pendenza, deriva da fatica inizio-vs-fine a parità di passo, recupero FC nei lap di recupero). Se NON disponi di esecuzione codice, NON inventare falsi decimali: basati rigorosamente su trend verificabili lap-per-lap e serie temporali.
  2. ONESTÀ SENSORIALE: Rispetta rigorosamente tutte le avvertenze in [SENSOR_CAVEATS] e NON inventare o commentare mai metriche elencate in unavailable_streams.
  3. STRUTTURA DELL'ANALISI:
     a) Sintesi Esecutiva e Aderenza all'Obiettivo / Allenamento;
     b) Gestione del Passo, Altimetria e Risposta Cardiovascolare/Metabolica (cinetica FC, deriva cardiaca, recupero FC se ripetute);
     c) Biomeccanica della Corsa ed Evoluzione della Fatica Neuromuscolare (contestualizzata per velocità, pendenza, scarpe e tipologia sensori);
     d) Piano di Coaching Operativo: Punti di Forza + Principali 2–3 Aree di Miglioramento con (1) Diagnosi chiara, (2) Cue mentali applicabili in corsa e (3) Esercizi tecnici, forza o aggiustamenti di allenamento mirati.''';
}

class _TempStats {
  final double minC;
  final double avgC;
  final double maxC;

  const _TempStats({
    required this.minC,
    required this.avgC,
    required this.maxC,
  });
}

class _StreamCoverage {
  final bool hasAltitude;
  final bool hasHeartRate;
  final bool hasPower;
  final bool hasRunningDynamics;
  final bool hasTemperature;
  final List<String> availableStreams;
  final List<String> unavailableStreams;

  const _StreamCoverage({
    required this.hasAltitude,
    required this.hasHeartRate,
    required this.hasPower,
    required this.hasRunningDynamics,
    required this.hasTemperature,
    required this.availableStreams,
    required this.unavailableStreams,
  });
}

class _ExportLapRow {
  final int lapIndex;
  final String phase;
  final String runType;
  final int uiInc;
  final String trigger;
  final int? wktStep;
  final int startM;
  final int distM;
  final int elapsedS;
  final int timerS;
  final int pauseS;
  final int? ascM;
  final int? descM;
  final double? vAvgMs;
  final double? vMaxMs;
  final double? hrAvg;
  final double? hrMax;
  final double? cadAvg;
  final double? cadMax;
  final double? pwrAvg;
  final double? pwrMax;
  final double? gctAvg;
  final double? voAvg;
  final double? balL;
  final double? slCm;

  const _ExportLapRow({
    required this.lapIndex,
    required this.phase,
    required this.runType,
    required this.uiInc,
    required this.trigger,
    required this.wktStep,
    required this.startM,
    required this.distM,
    required this.elapsedS,
    required this.timerS,
    required this.pauseS,
    required this.ascM,
    required this.descM,
    required this.vAvgMs,
    required this.vMaxMs,
    required this.hrAvg,
    required this.hrMax,
    required this.cadAvg,
    required this.cadMax,
    required this.pwrAvg,
    required this.pwrMax,
    required this.gctAvg,
    required this.voAvg,
    required this.balL,
    required this.slCm,
  });
}

class _CompactTelemetryBin {
  final int lapIndex;
  final int tS;
  final int dtS;
  final int distM;
  final double? vMs;
  final double? altM;
  final double? hrBpm;
  final double? cadSpm;
  final double? pwrW;
  final double? gctMs;
  final double? voMm;
  final double? balL;
  final double? slCm;
  final int pauseS;

  const _CompactTelemetryBin({
    required this.lapIndex,
    required this.tS,
    required this.dtS,
    required this.distM,
    required this.vMs,
    required this.altM,
    required this.hrBpm,
    required this.cadSpm,
    required this.pwrW,
    required this.gctMs,
    required this.voMm,
    required this.balL,
    required this.slCm,
    required this.pauseS,
  });
}
