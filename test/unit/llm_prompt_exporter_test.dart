import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/analyzed_activity.dart';
import 'package:run_analyzer/domain/models/app_locale.dart';
import 'package:run_analyzer/domain/models/detected_hardware.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/domain/models/llm_prompt_export.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/models/split_summary.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/llm_prompt_exporter.dart';
import 'package:run_analyzer/domain/services/signal_cleaner.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';

String _extractSection(String text, String tag) {
  final headerMatch = RegExp(
    '^${RegExp.escape(tag)}\\r?\$',
    multiLine: true,
  ).firstMatch(text);
  if (headerMatch == null) return '';
  final start = headerMatch.start;
  final nextHeader = RegExp(
    r'^\[[A-Z_]+\]\r?$',
    multiLine: true,
  ).firstMatch(text.substring(headerMatch.end));
  if (nextHeader == null) return text.substring(start);
  return text.substring(start, headerMatch.end + nextHeader.start);
}

List<String> _sectionCsvRows(String text, String tag) {
  final sec = _extractSection(text, tag);
  final lines = sec.split('\n').where((l) => l.isNotEmpty).toList();
  // lines[0]=tag, lines[1]=meta, lines[2]=units, lines[3]=header, lines[4+]=rows
  return lines.length > 4 ? lines.sublist(4) : const [];
}

String _sectionHeader(String text, String tag) {
  final sec = _extractSection(text, tag);
  final lines = sec.split('\n').where((l) => l.isNotEmpty).toList();
  return lines.length >= 4 ? lines[3] : '';
}

void _assertLapTimingInvariant(String prompt) {
  final header = _sectionHeader(prompt, '[LAPS]').split(',');
  final elapsedIdx = header.indexOf('elapsed_s');
  final timerIdx = header.indexOf('timer_s');
  final pauseIdx = header.indexOf('pause_s');
  expect(elapsedIdx, greaterThanOrEqualTo(0));
  expect(timerIdx, greaterThanOrEqualTo(0));
  expect(pauseIdx, greaterThanOrEqualTo(0));

  for (final row in _sectionCsvRows(prompt, '[LAPS]')) {
    final cols = row.split(',');
    final elapsedS = int.parse(cols[elapsedIdx]);
    final timerS = int.parse(cols[timerIdx]);
    final pauseS = int.parse(cols[pauseIdx]);
    expect(timerS, inInclusiveRange(0, elapsedS), reason: 'Row: $row');
    expect(timerS + pauseS, equals(elapsedS), reason: 'Row: $row');
  }
}

void _assertZeroDerivedLeaks(String prompt) {
  final dataBody = [
    _extractSection(prompt, '[CONTEXT]'),
    _extractSection(prompt, '[WORKOUT_PLAN]'),
    _extractSection(prompt, '[LAPS]'),
    _extractSection(prompt, '[TELEMETRY]'),
  ].join('\n').toLowerCase();

  const forbidden = [
    'health score',
    'bfdi',
    'k_leg',
    'k_vert',
    'v_ngp',
    're_gap',
    'c_mech',
    'pa:hr',
    'pw:hr',
    'training effect',
    'normalizedpower',
    'normalized power',
    'calories',
    'vertical ratio',
    'duty factor',
    'flight time',
    'coaching',
    'smoothed',
  ];
  for (final token in forbidden) {
    expect(dataBody.contains(token), isFalse, reason: 'Derived token leaked: $token');
  }
  for (final word in ['ori', 'gap', 'sef']) {
    expect(
      RegExp('\\b$word\\b').hasMatch(dataBody),
      isFalse,
      reason: 'Derived word leaked: $word',
    );
  }
}

void _assertZeroPrivacyLeaks(String prompt, RawFitActivity raw, RunnerProfile profile) {
  final lower = prompt.toLowerCase();
  for (final serial in ['3467387796', '3630688735', '3391373735']) {
    expect(prompt.contains(serial), isFalse, reason: 'Serial leaked: $serial');
  }
  expect(lower.contains('9d:a8:4b:84:75:c9'), isFalse, reason: 'MAC leaked');
  expect(lower.contains('default runner'), isFalse, reason: 'Default Runner leaked');
  expect(lower.contains('default-runner'), isFalse, reason: 'default-runner ID leaked');
  expect(lower.contains(profile.name.toLowerCase()), isFalse);
  expect(lower.contains(profile.id.toLowerCase()), isFalse);

  for (final d in raw.devices) {
    if (d.serialNumber != null && d.serialNumber! > 1000) {
      expect(prompt.contains(d.serialNumber.toString()), isFalse);
    }
    if (d.macAddressHex != null && d.macAddressHex!.isNotEmpty) {
      expect(lower.contains(d.macAddressHex!.toLowerCase()), isFalse);
    }
    if (d.antDeviceNumber != null && d.antDeviceNumber! > 1000) {
      expect(prompt.contains(d.antDeviceNumber.toString()), isFalse);
    }
  }

  final fileNameLine =
      RegExp(r'^file_name:\s*(.+)$', multiLine: true).firstMatch(prompt);
  expect(fileNameLine, isNotNull);
  final fileNameVal = fileNameLine!.group(1)!.trim();
  expect(fileNameVal.contains('/'), isFalse);
  expect(fileNameVal.contains(r'\'), isFalse);

  for (final r in raw.records) {
    if (r.latitudeDeg != null &&
        r.longitudeDeg != null &&
        r.latitudeDeg!.abs() > 1.0) {
      expect(prompt.contains(r.latitudeDeg!.toStringAsFixed(4)), isFalse);
      expect(prompt.contains(r.longitudeDeg!.toStringAsFixed(4)), isFalse);
      break;
    }
  }
}

RawFitActivity _buildSyntheticActivity({
  required int durationSec,
  String fileName = '/Users/alice/private/synth_run.fit',
  List<RawRecord>? customRecords,
  List<RawLap>? customLaps,
  RawUserProfile? userProfile,
  List<double> rrIntervalsMs = const [],
  double? latStart = 45.4642,
  double? lonStart = 9.1900,
  double speedMs = 3.3,
  double? heartRateBpm = 148.0,
  double? cadenceSpm = 176.0,
  double? powerWatts = 320.0,
  double? stanceTimeMs = 245.0,
  double? voMm = 78.0,
  double? balL = 49.8,
  double? stepLenMm = 1120.0,
  double? altM = 120.0,
  double? tempC,
  RawWorkout? workout,
  List<RawWorkoutStep> workoutSteps = const [],
  List<RawDeviceInfo> devices = const [],
  ActivitySourceFormat format = ActivitySourceFormat.fit,
}) {
  final t0 = DateTime.utc(2026, 12, 18, 7, 0, 0);
  final records = customRecords ??
      [
        for (int i = 0; i < durationSec; i++)
          RawRecord(
            timestamp: t0.add(Duration(seconds: i)),
            latitudeDeg: latStart != null ? latStart + i * 0.00002 : null,
            longitudeDeg: lonStart != null ? lonStart + i * 0.00002 : null,
            distanceM: i * speedMs,
            speedMs: speedMs,
            altitudeM: altM,
            heartRateBpm: heartRateBpm,
            cadenceSpm: cadenceSpm,
            powerWatts: powerWatts,
            stanceTimeMs: stanceTimeMs,
            verticalOscillationMm: voMm,
            stanceTimeBalancePercent: balL,
            stepLengthMm: stepLenMm,
            temperatureCelsius: tempC,
          ),
      ];
  final laps = customLaps ??
      [
        RawLap(
          lapIndex: 1,
          startTime: t0,
          endTime: t0.add(Duration(seconds: durationSec - 1)),
          totalElapsedTimeSec: durationSec.toDouble(),
          totalTimerTimeSec: durationSec.toDouble(),
          totalDistanceM: records.last.distanceM ?? 0.0,
          intensity: 0,
        ),
      ];
  return RawFitActivity(
    fileName: fileName,
    fileSizeBytes: 2048,
    parsedAt: t0,
    sourceFormat: format,
    records: records,
    laps: laps,
    userProfile: userProfile,
    rrIntervalsMs: rrIntervalsMs,
    workout: workout,
    workoutSteps: workoutSteps,
    devices: devices,
  );
}

void main() {
  const ingestor = ActivityIngestor();
  const analyzer = ActivityAnalyzer();
  const exporter = LlmPromptExporter();
  final defaultProfile = RunnerProfile.defaultReferenceProfile();

  group('Sprint 14 Real Tri-Fixture Audits (Zero-Derived & Privacy Redaction)', () {
    test('24915433799.zip: Auto 20s, 29 laps, caveats, Full 1Hz exact 9068 rows, zero leaks', () {
      final bytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      final raw = ingestor.ingestBytes(bytes, fileName: '24915433799.zip');
      final prepared = analyzer.prepare(raw);
      final act = analyzer.analyzePrepared(prepared, defaultProfile);

      final compactEn = exporter.export(
        activity: act,
        profile: defaultProfile,
        locale: AppLocale.en,
        granularity: LlmExportGranularity.auto,
        fullCleanedRecords: prepared.fullCleanedRecords,
      );
      final compactIt = exporter.export(
        activity: act,
        profile: defaultProfile,
        locale: AppLocale.it,
        granularity: LlmExportGranularity.auto,
        fullCleanedRecords: prepared.fullCleanedRecords,
      );
      final full1Hz = exporter.export(
        activity: act,
        profile: defaultProfile,
        locale: AppLocale.en,
        mode: LlmExportMode.full1Hz,
        fullCleanedRecords: prepared.fullCleanedRecords,
      );

      expect(compactEn.effectiveBinWidthSec, equals(20));
      expect(compactEn.lapCount, equals(29));
      expect(compactEn.rowCount, inInclusiveRange(420, 520));
      expect(compactEn.estimatedTokens, inInclusiveRange(7000, 14000));
      expect(_extractSection(compactEn.text, '[WORKOUT_PLAN]').isEmpty, isTrue);
      expect(
        compactEn.triggeredCaveatIds,
        containsAll([
          'CAVEAT_RD_TIER1_PELVIC',
          'CAVEAT_POWER_GARMIN',
          'CAVEAT_PROFILE_DEFAULT',
        ]),
      );
      expect(compactEn.fileName, equals('24915433799_ACTIVITY_llm_prompt.txt'));
      expect(full1Hz.fileName, equals('24915433799_ACTIVITY_llm_1hz_prompt.txt'));
      expect(full1Hz.rowCount, equals(raw.records.length));
      expect(full1Hz.rowCount, equals(9068));
      expect(_sectionCsvRows(full1Hz.text, '[TELEMETRY]').length, equals(9068));
      expect(_sectionHeader(full1Hz.text, '[TELEMETRY]'), endsWith(',act'));

      // Check pauses truthfully captured in compact header
      expect(_sectionHeader(compactEn.text, '[TELEMETRY]'), contains('pause_s'));

      // Bilingual 2-phase [INSTRUCTIONS] parity
      expect(compactEn.text, contains('PHASE 1 (INTAKE GATE'));
      expect(compactEn.text, contains('PHASE 2 (DEEP ANALYSIS'));
      expect(compactIt.text, contains('FASE 1 (RACCOLTA CONTESTO'));
      expect(compactIt.text, contains('FASE 2 (ANALISI APPROFONDITA'));
      // CSV headers stay compact English in Italian locale
      expect(_sectionHeader(compactIt.text, '[LAPS]'), contains('v_avg_ms'));
      expect(
        _sectionHeader(compactIt.text, '[TELEMETRY]'),
        contains('lap,t_s,dt_s,dist_m,v_ms'),
      );

      // Token formula check
      expect(compactEn.estimatedTokens, equals((compactEn.charCount / 3.6).ceil()));

      _assertLapTimingInvariant(compactEn.text);
      _assertLapTimingInvariant(full1Hz.text);
      _assertZeroDerivedLeaks(compactEn.text);
      _assertZeroDerivedLeaks(full1Hz.text);
      _assertZeroPrivacyLeaks(compactEn.text, raw, defaultProfile);
      _assertZeroPrivacyLeaks(compactIt.text, raw, defaultProfile);
      _assertZeroPrivacyLeaks(full1Hz.text, raw, defaultProfile);
    });

    test('25271317917.zip: Active-Only vs All Laps export all 10 laps with truthful ui_inc & [WORKOUT_PLAN]', () async {
      final bytes = File('test/fixtures/25271317917.zip').readAsBytesSync();
      final ctrl = AppController(storage: InMemoryStorageAdapter());
      await ctrl.profileRepo.initialize();
      ctrl.ingestAndAnalyzeBytes(
        bytes,
        '25271317917.zip',
        sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
      );

      final activePkg = ctrl.compactLlmPromptPackage!;
      final activeLapRows = _sectionCsvRows(activePkg.text, '[LAPS]');
      final activeHeader = _sectionHeader(activePkg.text, '[LAPS]').split(',');
      final uiIncCol = activeHeader.indexOf('ui_inc');
      final activeOnes = activeLapRows
          .where((r) => r.split(',')[uiIncCol] == '1')
          .length;

      expect(activePkg.lapCount, equals(10));
      expect(activeLapRows.length, equals(10));
      expect(activeOnes, equals(4));
      expect(activePkg.effectiveBinWidthSec, equals(10));
      expect(activePkg.text, contains('[WORKOUT_PLAN]'));
      expect(activePkg.text, contains('4x1600m Threshold'));
      _assertLapTimingInvariant(activePkg.text);
      _assertZeroDerivedLeaks(activePkg.text);
      _assertZeroPrivacyLeaks(activePkg.text, ctrl.rawActivity!, ctrl.activeProfile);

      // Switch to All Laps (Sprint 13 Per-Lap auto-activation!)
      ctrl.selectAllLaps();
      final allPkg = ctrl.compactLlmPromptPackage!;
      final allLapRows = _sectionCsvRows(allPkg.text, '[LAPS]');
      final allOnes = allLapRows
          .where((r) => r.split(',')[uiIncCol] == '1')
          .length;

      expect(allPkg.lapCount, equals(10));
      expect(allOnes, equals(10));
      expect(allPkg.text, contains('run_type_mode: perLap'));
      expect(allPkg.text, contains('CV(auto)'));
      expect(allPkg.text, contains('CR(auto)'));
      expect(allPkg.text, contains('CL(auto)'));
      _assertLapTimingInvariant(allPkg.text);
      _assertZeroDerivedLeaks(allPkg.text);
      _assertZeroPrivacyLeaks(allPkg.text, ctrl.rawActivity!, ctrl.activeProfile);
    });

    test('25136401457.zip (TCX): dynamic RD/power omission & 4 sensor caveats', () {
      final bytes = File('test/fixtures/25136401457.zip').readAsBytesSync();
      final raw = ingestor.ingestBytes(bytes, fileName: '25136401457.zip');
      final prepared = analyzer.prepare(raw);
      final act = analyzer.analyzePrepared(prepared, defaultProfile);

      final pkg = exporter.export(
        activity: act,
        profile: defaultProfile,
        locale: AppLocale.en,
        granularity: LlmExportGranularity.auto,
        fullCleanedRecords: prepared.fullCleanedRecords,
      );

      expect(pkg.effectiveBinWidthSec, equals(10));
      final lapsHdr = _sectionHeader(pkg.text, '[LAPS]');
      final telHdr = _sectionHeader(pkg.text, '[TELEMETRY]');
      for (final absent in ['pwr_w', 'pwr_avg', 'gct_avg', 'gct_ms', 'vo_avg', 'vo_mm', 'bal_l', 'sl_cm']) {
        expect(lapsHdr, isNot(contains(absent)));
        expect(telHdr, isNot(contains(absent)));
      }
      expect(
        pkg.unavailableStreams,
        containsAll(['power', 'stance_time', 'vertical_oscillation', 'gct_balance', 'step_length']),
      );
      expect(
        pkg.triggeredCaveatIds,
        containsAll([
          'CAVEAT_NO_RD',
          'CAVEAT_TCX_SPEED',
          'CAVEAT_ALT_GPS',
          'CAVEAT_HR_OPTICAL',
        ]),
      );
      _assertLapTimingInvariant(pkg.text);
      _assertZeroDerivedLeaks(pkg.text);
      _assertZeroPrivacyLeaks(pkg.text, raw, defaultProfile);
    });
  });

  group('Sprint 14 Synthetic Counter-Tests', () {
    test('Auto bin-width covers all 5 duration brackets + short-interval guard', () {
      expect(LlmPromptExporter.computeAutoBaseBinWidthSec(25 * 60), equals(5));
      expect(LlmPromptExporter.computeAutoBaseBinWidthSec(30 * 60), equals(5));
      expect(LlmPromptExporter.computeAutoBaseBinWidthSec(45 * 60), equals(10));
      expect(LlmPromptExporter.computeAutoBaseBinWidthSec(90 * 60), equals(15));
      expect(LlmPromptExporter.computeAutoBaseBinWidthSec(150 * 60), equals(20));
      expect(LlmPromptExporter.computeAutoBaseBinWidthSec(200 * 60), equals(30));

      // Short active lap (120s) inside a 120-min run (base 20s) clamps to 10s bins
      final t0 = DateTime.utc(2026, 12, 18, 7, 0, 0);
      final recs = <RawRecord>[];
      double dist = 0.0;
      for (int i = 0; i < 7200; i++) {
        recs.add(RawRecord(
          timestamp: t0.add(Duration(seconds: i)),
          distanceM: dist,
          speedMs: 3.3,
          heartRateBpm: 145.0,
          cadenceSpm: 176.0,
          altitudeM: 100.0,
        ));
        dist += 3.3;
      }
      final raw = RawFitActivity(
        fileName: 'long_with_short_rep.fit',
        fileSizeBytes: 100,
        parsedAt: t0,
        records: recs,
        laps: [
          RawLap(
            lapIndex: 1,
            startTime: t0,
            endTime: t0.add(const Duration(seconds: 7079)),
            totalElapsedTimeSec: 7080,
            totalTimerTimeSec: 7080,
            totalDistanceM: 7080 * 3.3,
            intensity: 4, // recovery/long
          ),
          RawLap(
            lapIndex: 2,
            startTime: t0.add(const Duration(seconds: 7080)),
            endTime: t0.add(const Duration(seconds: 7199)),
            totalElapsedTimeSec: 120,
            totalTimerTimeSec: 120,
            totalDistanceM: 120 * 3.3,
            intensity: 0, // active <= 180s -> clamped to 10s!
          ),
        ],
      );
      final act = analyzer.analyze(raw, defaultProfile);
      final pkg = exporter.export(activity: act, profile: defaultProfile, locale: AppLocale.en);
      expect(pkg.effectiveBinWidthSec, equals(20));

      final rows = _sectionCsvRows(pkg.text, '[TELEMETRY]');
      final lap2Rows = rows.where((r) => r.startsWith('2,')).toList();
      // 120s at 10s bin width = 12 bins (never 6 bins of 20s)
      expect(lap2Rows.length, equals(12));
    });

    test('Bins never cross lap boundaries, tail-sliver merges, Laps Only omits [TELEMETRY], zero-pause omits pause_s', () {
      final raw = _buildSyntheticActivity(durationSec: 63, tempC: null);
      final act = analyzer.analyze(
        raw,
        defaultProfile.copyWith(id: 'custom-id', name: 'Alice Runner'),
      );
      final pkg = exporter.export(
        activity: act,
        profile: act.profile,
        locale: AppLocale.en,
        granularity: LlmExportGranularity.s30,
      );

      // 63s with 30s bins -> [0..29], [30..59], sliver [60..62] (span 3s < max(3, 10)=10s) merges into bin 2!
      expect(_sectionCsvRows(pkg.text, '[TELEMETRY]').length, equals(2));
      expect(_sectionHeader(pkg.text, '[TELEMETRY]'), isNot(contains('pause_s')));
      expect(pkg.text, contains('total_pause_s: 0'));
      // File path sanitized
      expect(pkg.text, contains('file_name: synth_run.fit'));
      expect(pkg.text, isNot(contains('/Users/alice')));

      final lapsOnly = exporter.export(
        activity: act,
        profile: act.profile,
        locale: AppLocale.en,
        granularity: LlmExportGranularity.lapsOnly,
      );
      expect(_extractSection(lapsOnly.text, '[TELEMETRY]').isEmpty, isTrue);
      expect(lapsOnly.rowCount, equals(0));
      expect(lapsOnly.effectiveBinWidthSec, isNull);
    });

    test('Stage-1 sentinel masking emits empty CSV cell (never 0/null) & standing rest preserves HRR', () {
      final t0 = DateTime.utc(2026, 12, 18, 7, 0, 0);
      final recs = <RawRecord>[
        for (int i = 0; i < 60; i++)
          RawRecord(
            timestamp: t0.add(Duration(seconds: i)),
            distanceM: i * 3.5,
            speedMs: i == 10 ? 25.0 : 3.5, // sentinel speed > 12.0
            heartRateBpm: i == 11 ? 255.0 : 155.0, // sentinel HR > 230
            cadenceSpm: i == 12 ? 90.0 : 178.0, // sentinel cad < 110
            powerWatts: i == 13 ? 1500.0 : 350.0, // sentinel power > 1000
            stanceTimeMs: i == 14 ? 500.0 : 240.0, // sentinel GCT > 450
            verticalOscillationMm: i == 15 ? 220.0 : 76.0, // sentinel VO > 180
            stanceTimeBalancePercent: i == 16 ? 70.0 : 49.5, // sentinel bal > 60
            stepLengthMm: i == 17 ? 3000.0 : 1100.0, // sentinel stepLen > 2500
          ),
        // Standing rest lap (60s, speed 0.0, HR drops from 155 -> 120)
        for (int i = 60; i < 120; i++)
          RawRecord(
            timestamp: t0.add(Duration(seconds: i)),
            distanceM: 60 * 3.5,
            speedMs: 0.0,
            heartRateBpm: 155.0 - (i - 60) * 0.5,
            cadenceSpm: 0.0,
            powerWatts: 0.0,
            stanceTimeMs: 0.0,
          ),
      ];
      final raw = RawFitActivity(
        fileName: 'sentinel_and_rest.fit',
        fileSizeBytes: 512,
        parsedAt: t0,
        records: recs,
        laps: [
          RawLap(
            lapIndex: 1,
            startTime: t0,
            endTime: t0.add(const Duration(seconds: 59)),
            totalElapsedTimeSec: 60,
            totalTimerTimeSec: 60,
            totalDistanceM: 60 * 3.5,
            intensity: 0,
          ),
          RawLap(
            lapIndex: 2,
            startTime: t0.add(const Duration(seconds: 60)),
            endTime: t0.add(const Duration(seconds: 119)),
            totalElapsedTimeSec: 60,
            totalTimerTimeSec: 60,
            totalDistanceM: 0.0,
            intensity: 1,
          ),
        ],
      );
      final act = analyzer.analyze(raw, defaultProfile);
      final full1Hz = exporter.export(
        activity: act,
        profile: defaultProfile,
        locale: AppLocale.en,
        mode: LlmExportMode.full1Hz,
      );
      final rows = _sectionCsvRows(full1Hz.text, '[TELEMETRY]');
      final hdr = _sectionHeader(full1Hz.text, '[TELEMETRY]').split(',');

      expect(rows[10].split(',')[hdr.indexOf('v_ms')], equals(''));
      expect(rows[11].split(',')[hdr.indexOf('hr_bpm')], equals(''));
      expect(rows[12].split(',')[hdr.indexOf('cad_spm')], equals(''));
      expect(rows[13].split(',')[hdr.indexOf('pwr_w')], equals(''));
      expect(rows[14].split(',')[hdr.indexOf('gct_ms')], equals(''));
      expect(rows[15].split(',')[hdr.indexOf('vo_mm')], equals(''));
      expect(rows[16].split(',')[hdr.indexOf('bal_l')], equals(''));
      expect(rows[17].split(',')[hdr.indexOf('sl_cm')], equals(''));
      expect(full1Hz.text, contains('masked_sentinel_count:'));
      expect(full1Hz.text.contains(',null,'), isFalse);
      expect(full1Hz.text.contains(',N/A,'), isFalse);

      // Standing rest lap in [LAPS] preserves HR (HRR) and blanks running-only biomechanics
      final lapHdr = _sectionHeader(full1Hz.text, '[LAPS]').split(',');
      final lap2Cols = _sectionCsvRows(full1Hz.text, '[LAPS]')[1].split(',');
      expect(int.parse(lap2Cols[lapHdr.indexOf('hr_avg')]), inInclusiveRange(135, 145));
      expect(int.parse(lap2Cols[lapHdr.indexOf('hr_max')]), equals(155));
      expect(lap2Cols[lapHdr.indexOf('cad_avg')], equals(''));
      expect(lap2Cols[lapHdr.indexOf('pwr_avg')], equals(''));
      expect(lap2Cols[lapHdr.indexOf('gct_avg')], equals(''));
      expect(lap2Cols[lapHdr.indexOf('vo_avg')], equals(''));
      expect(lap2Cols[lapHdr.indexOf('bal_l')], equals(''));
      expect(lap2Cols[lapHdr.indexOf('sl_cm')], equals(''));
    });

    test('SignalCleaner.maskRawRecord reports exact masked count and leaves altitude null', () {
      final m = SignalCleaner.maskRawRecord(RawRecord(
        timestamp: DateTime.utc(2026),
        speedMs: -1.0,
        heartRateBpm: 300.0,
        cadenceSpm: 180.0,
        altitudeM: null,
      ));
      expect(m.speedMs, isNull);
      expect(m.heartRateBpm, isNull);
      expect(m.cadenceSpm, equals(180.0));
      expect(m.altitudeM, isNull);
      expect(m.maskedFieldCount, equals(2));
    });

    test('leg_length_cm unmeasured, rr_intervals summary & all 14 caveats trigger deterministically', () {
      // Base unmeasured profile + weight mismatch + default-runner + temp + indoor + no RD + TCX
      const unmeasuredProfile = RunnerProfile(
        id: 'default-runner',
        name: 'Default Runner',
        weightKg: 91.0,
        heightCm: 172.0,
        explicitLegLengthCm: null,
        restingHr: 40,
        maxHr: 180,
        lthr: 165,
        thresholdPaceSecPerKm: 275.0,
      );
      final raw = _buildSyntheticActivity(
        durationSec: 60,
        latStart: null,
        lonStart: null,
        stanceTimeMs: null,
        voMm: null,
        balL: null,
        stepLenMm: null,
        powerWatts: null,
        tempC: 24.5,
        userProfile: const RawUserProfile(weightKg: 82.0, ageYears: 38, gender: 1),
        rrIntervalsMs: const [820.0, 815.0, 830.0, 810.0],
        format: ActivitySourceFormat.tcx,
      );
      final act = analyzer.analyze(raw, unmeasuredProfile);
      final pkg = exporter.export(
        activity: act,
        profile: unmeasuredProfile,
        locale: AppLocale.en,
      );

      expect(pkg.text, contains('leg_length_cm: not_measured'));
      expect(pkg.text, contains('rr_intervals_count: 4'));
      expect(pkg.text, isNot(contains('820.0')));
      expect(
        pkg.triggeredCaveatIds,
        containsAll([
          'CAVEAT_NO_RD',
          'CAVEAT_TCX_SPEED',
          'CAVEAT_INDOOR_NO_GPS',
          'CAVEAT_TEMP_WRIST',
          'CAVEAT_PROFILE_DEFAULT',
          'CAVEAT_WEIGHT_MISMATCH',
          'CAVEAT_LEG_UNMEASURED',
          'CAVEAT_ALT_GPS',
        ]),
      );

      // Verify remaining RD placement tier caveats (tier2, tier3, tier4)
      final rawWithRd = _buildSyntheticActivity(durationSec: 40);
      final baseAct = analyzer.analyze(rawWithRd, unmeasuredProfile);
      for (final (tier, conf, expectedId) in [
        (SensorPlacementTier.tier2ThoracicStrap, DetectedPlacementConfidence.verified, 'CAVEAT_RD_TIER2_CHEST'),
        (SensorPlacementTier.tier3Footpod, DetectedPlacementConfidence.verified, 'CAVEAT_RD_TIER3_FOOTPOD'),
        (SensorPlacementTier.tier4WristOnly, DetectedPlacementConfidence.assumedUnknownFallback, 'CAVEAT_RD_TIER4_WRIST'),
      ]) {
        final modifiedHw = DetectedHardwareProfile(
          sourceFormat: ActivitySourceFormat.fit,
          primaryRecorder: const DetectedDevice(
            displayName: 'Test Watch',
            role: DetectedDeviceRole.primaryRecorder,
            manufacturerId: 1,
            manufacturerName: 'Garmin',
          ),
          hrSourceType: HrSourceType.opticalWrist,
          inferredPlacementTier: tier,
          placementConfidence: conf,
          placementReason: PlacementInferenceReason.wristRdCapableWatch,
          streams: const TelemetryStreamAvailability(
            hasHeartRate: true,
            hasPower: true,
            hasStanceTime: true,
          ),
        );
        final overridden = _copyWithHardware(baseAct, modifiedHw);
        final res = exporter.export(
          activity: overridden,
          profile: unmeasuredProfile,
          locale: AppLocale.it,
        );
        expect(res.triggeredCaveatIds, contains(expectedId));
        expect(res.triggeredCaveatIds, contains('CAVEAT_HR_OPTICAL'));
        expect(res.triggeredCaveatIds, contains('CAVEAT_POWER_GARMIN'));
      }
    });

    test('Lap-source custom/auto_1km trigger decoding & manual run-type provenance', () {
      final raw = _buildSyntheticActivity(durationSec: 60);
      final act = analyzer.analyze(raw, defaultProfile);
      final customAct = _copyWithHardware(
        act,
        act.detectedHardware,
        lapSource: LapSource.custom,
        editableLaps: const [
          EditableLap(
            lapIndex: 1,
            startDistanceM: 0.0,
            endDistanceM: 198.0,
            phase: LapPhase.active,
            manualRunType: SessionRunType.intervalSpeed,
          ),
        ],
        filterState: const LapFilterState(selectedPhases: {PhaseFilterGroup.active}),
        runTypeMode: RunTypeMode.perLap,
      );
      final pkg = exporter.export(
        activity: customAct,
        profile: defaultProfile,
        locale: AppLocale.en,
      );
      expect(pkg.text, contains(',custom,'));
      expect(pkg.text, contains('INT(man)'));
    });

    test('All-sentinel channels stay in unavailable_streams even if hardware flags them present', () {
      final raw = _buildSyntheticActivity(
        durationSec: 40,
        powerWatts: 1500.0, // 100% out-of-bounds (> 1000 W)
        stanceTimeMs: 900.0, // 100% out-of-bounds (> 450 ms)
        voMm: null,
        balL: null,
        stepLenMm: null,
      );
      final baseAct = analyzer.analyze(raw, defaultProfile);
      final flaggedAct = _copyWithHardware(
        baseAct,
        const DetectedHardwareProfile(
          sourceFormat: ActivitySourceFormat.fit,
          primaryRecorder: DetectedDevice(
            displayName: 'Test Watch',
            role: DetectedDeviceRole.primaryRecorder,
            manufacturerId: 1,
            manufacturerName: 'Garmin',
          ),
          hrSourceType: HrSourceType.externalStrap,
          inferredPlacementTier: SensorPlacementTier.tier1PelvicCoM,
          placementConfidence: DetectedPlacementConfidence.verified,
          placementReason: PlacementInferenceReason.pelvicRdPod,
          streams: TelemetryStreamAvailability(
            hasHeartRate: true,
            hasPower: true,
            hasStanceTime: true,
          ),
        ),
      );
      final pkg = exporter.export(
        activity: flaggedAct,
        profile: defaultProfile,
        locale: AppLocale.en,
      );
      expect(pkg.unavailableStreams, containsAll(['power', 'stance_time']));
      expect(pkg.availableStreams, isNot(contains('power')));
      expect(pkg.availableStreams, isNot(contains('stance_time')));
      expect(pkg.triggeredCaveatIds, contains('CAVEAT_NO_RD'));
      expect(pkg.triggeredCaveatIds, isNot(contains('CAVEAT_POWER_GARMIN')));
      expect(_sectionHeader(pkg.text, '[LAPS]'), isNot(contains('pwr_avg')));
      expect(_sectionHeader(pkg.text, '[TELEMETRY]'), isNot(contains('gct_ms')));
    });
  });
}

// Helper reusing real AnalyzedActivity fields without touching production classes
AnalyzedActivity _copyWithHardware(
  AnalyzedActivity base,
  DetectedHardwareProfile hw, {
  LapSource? lapSource,
  List<EditableLap>? editableLaps,
  LapFilterState? filterState,
  RunTypeMode? runTypeMode,
}) {
  return _cloneAnalyzed(
    base,
    hw: hw,
    lapSource: lapSource,
    editableLaps: editableLaps,
    filterState: filterState,
    runTypeMode: runTypeMode,
  );
}

AnalyzedActivity _cloneAnalyzed(
  AnalyzedActivity a, {
  required DetectedHardwareProfile hw,
  LapSource? lapSource,
  List<EditableLap>? editableLaps,
  LapFilterState? filterState,
  RunTypeMode? runTypeMode,
}) {
  return AnalyzedActivity(
    rawActivity: a.rawActivity,
    profile: a.profile,
    sessionRunType: a.sessionRunType,
    autoDetectedRunType: a.autoDetectedRunType,
    isRunTypeManualOverride: a.isRunTypeManualOverride,
    samples: a.samples,
    autoKmSplits: a.autoKmSplits,
    garminLaps: a.garminLaps,
    includedLapSummaries: const <SplitSummary>[],
    healthScores: a.healthScores,
    coachingStrengths: a.coachingStrengths,
    coachingPrescriptions: a.coachingPrescriptions,
    paceBuckets: a.paceBuckets,
    totalDistanceM: a.totalDistanceM,
    totalElapsedSec: a.totalElapsedSec,
    totalActiveSec: a.totalActiveSec,
    avgSpeedMs: a.avgSpeedMs,
    avgPaceSecPerKm: a.avgPaceSecPerKm,
    avgGapSpeedMs: a.avgGapSpeedMs,
    avgGapPaceSecPerKm: a.avgGapPaceSecPerKm,
    normalizedGradedSpeedMs: a.normalizedGradedSpeedMs,
    elevationGainM: a.elevationGainM,
    elevationLossM: a.elevationLossM,
    filterState: filterState ?? a.filterState,
    editableLaps: editableLaps ?? a.editableLaps,
    includedLaps: editableLaps ?? a.includedLaps,
    lapSource: lapSource ?? a.lapSource,
    gpsTrackQuality: a.gpsTrackQuality,
    detectedHardware: hw,
    runTypeMode: runTypeMode ?? a.runTypeMode,
    recommendedRunTypeMode: a.recommendedRunTypeMode,
    isRunTypeModeManualOverride: a.isRunTypeModeManualOverride,
    autoDetectedLapRunTypes: a.autoDetectedLapRunTypes,
  );
}
