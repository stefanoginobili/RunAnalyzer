import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/lap_filter_state.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/diagnostic_exporter.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';
import 'package:run_analyzer/state/app_controller.dart';

void main() {
  test('Generates Sprint 7 dual-fixture diagnostic-report.json and diagnostic-report.md (all 6 scenarios)', () async {
    final longRunZipFile = File('test/fixtures/24915433799.zip');
    final thresholdZipFile = File('test/fixtures/25271317917.zip');
    expect(longRunZipFile.existsSync(), isTrue);
    expect(thresholdZipFile.existsSync(), isTrue);

    final longRunBytes = longRunZipFile.readAsBytesSync();
    final thresholdBytes = thresholdZipFile.readAsBytesSync();

    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    const exporter = DiagnosticExporter();
    final profile = RunnerProfile.defaultReferenceProfile();

    // Baseline (Long Run Unfiltered)
    final longRunRaw = ingestor.ingestBytes(longRunBytes, fileName: '24915433799.zip');
    final longRunPrepared = analyzer.prepare(longRunRaw);
    final longRunBaseline = analyzer.analyzePrepared(longRunPrepared, profile);

    // Scenario 1: 25271317917.zip Default (Active Only: L2, L4, L6, L8)
    final threshCtrl = AppController(storage: InMemoryStorageAdapter());
    await threshCtrl.profileRepo.initialize();
    threshCtrl.ingestAndAnalyzeBytes(
      thresholdBytes,
      '25271317917.zip',
      sampleFixture: SampleFixtureId.threshold4x1600m25271317917,
    );
    final s1ActiveOnly = threshCtrl.analyzedActivity!;
    final threshPrepared = threshCtrl.preparedActivity!;

    // Scenario 2: 25271317917.zip Active + Rest (L2-L8 Core)
    threshCtrl.togglePhaseFilter(PhaseFilterGroup.rest);
    final s2ActivePlusRest = threshCtrl.analyzedActivity!;

    // Scenario 3: 25271317917.zip All Phases (L1-L10 Unfiltered)
    threshCtrl.selectAllLaps();
    final s3AllPhases = threshCtrl.analyzedActivity!;

    // Scenario 6: 25271317917.zip Active-Only + Per-Lap Override excluding Lap 2 (L4, L6, L8)
    threshCtrl.selectActiveOnly();
    threshCtrl.toggleLapInclusion(2, forceInclude: false);
    final s6PerLapExclLap2 = threshCtrl.analyzedActivity!;

    // Scenario 4 & 5: 24915433799.zip Default Unfiltered & Heuristic Warm-Up Excluded
    final longCtrl = AppController(storage: InMemoryStorageAdapter());
    await longCtrl.profileRepo.initialize();
    longCtrl.ingestAndAnalyzeBytes(
      longRunBytes,
      '24915433799.zip',
      sampleFixture: SampleFixtureId.longRun24915433799,
    );
    final s4DefaultUnfiltered = longCtrl.analyzedActivity!;

    longCtrl.applyHeuristicPhaseLaps();
    final s5HeuristicWarmupExcluded = longCtrl.analyzedActivity!;

    final scenarios = [
      DiagnosticScenarioReport(
        key: '25271317917_defaultActiveOnly',
        title: 'Scenario 1: 25271317917.zip — Default Active Only (L2, L4, L6, L8)',
        subtitle:
            'Default Rule D1 excludes WU (L1), Rest (L3, L5, L7) & CD (L9-L10); 4/10 laps, 3 non-contiguous gaps, G_eff = 0 s, Work-Bout Pa:Hr.',
        activity: s1ActiveOnly,
        prepared: threshPrepared,
      ),
      DiagnosticScenarioReport(
        key: '25271317917_activePlusRestCore',
        title: 'Scenario 2: 25271317917.zip — Active + Rest Core (L2–L8)',
        subtitle:
            'Toggling Rest ON restores contiguous L2-L8 core (7/10 laps, 0 gaps, 7.91 km) with Work-Bout Pa:Hr parity.',
        activity: s2ActivePlusRest,
        prepared: threshPrepared,
      ),
      DiagnosticScenarioReport(
        key: '25271317917_allPhasesUnfiltered',
        title: 'Scenario 3: 25271317917.zip — All Phases Unfiltered (L1–L10)',
        subtitle:
            'All Laps preset restores full 12.10 km session (10/10 laps, 0 gaps, scaled warm-up gate).',
        activity: s3AllPhases,
        prepared: threshPrepared,
      ),
      DiagnosticScenarioReport(
        key: '24915433799_defaultUnfiltered',
        title: 'Scenario 4: 24915433799.zip — Default Unfiltered Baseline (L1–L29)',
        subtitle:
            'Rule D3 preserves full 28.90 km Long Run (29/29 Unstructured laps, G_eff = 10 min, Sprint 1-3 exact parity).',
        activity: s4DefaultUnfiltered,
        prepared: longCtrl.preparedActivity,
      ),
      DiagnosticScenarioReport(
        key: '24915433799_heuristicWarmupExcluded',
        title: 'Scenario 5: 24915433799.zip — Heuristic Warm-Up Created & Excluded',
        subtitle:
            'Create & Exclude Phase Laps consolidates Lap 1 Warm-Up (~0-1.69 km excluded), preserves Unstructured core (~27.21 km) & sets G_eff = 0 s.',
        activity: s5HeuristicWarmupExcluded,
        prepared: longCtrl.preparedActivity,
      ),
      DiagnosticScenarioReport(
        key: '25271317917_perLapOverrideExclLap2',
        title: 'Scenario 6: 25271317917.zip — Per-Lap Override Excluding Lap 2 (L4, L6, L8)',
        subtitle:
            'Hybrid filter combines Active phase + manual exclusion of Lap 2 (3/10 laps, 2 gaps, 4.78 km).',
        activity: s6PerLapExclLap2,
        prepared: threshPrepared,
      ),
    ];

    final jsonStr = exporter.toDualFixtureJson(
      longRunBaseline,
      scenarios,
      baselinePrepared: longRunPrepared,
    );
    final mdStr = exporter.toDualFixtureMarkdown(
      longRunBaseline,
      scenarios,
      baselinePrepared: longRunPrepared,
    );

    final outputDir = Directory('docs/04-reviews/screenshots');
    if (!outputDir.existsSync()) {
      outputDir.createSync(recursive: true);
    }

    final jsonFile = File('docs/04-reviews/screenshots/diagnostic-report.json');
    jsonFile.writeAsStringSync(jsonStr);

    final mdFile = File('docs/04-reviews/screenshots/diagnostic-report.md');
    mdFile.writeAsStringSync(mdStr);

    expect(jsonFile.existsSync(), isTrue);
    expect(mdFile.existsSync(), isTrue);
    expect(jsonFile.lengthSync(), greaterThan(5000));
    expect(mdFile.lengthSync(), greaterThan(3000));

    // Sprint 1-3 regression assertions
    expect(mdStr, contains('24915433799'));
    expect(mdStr, contains('Default Runner (Epix 2 Pro + HRM-200 + RD Pod)'));
    expect(mdStr, contains('Overall Biomechanical Health'));
    expect(mdStr, contains('Morin (2005)'));
    expect(mdStr, contains('Auto 1 km Splits Table'));
    expect(mdStr, contains('Included Laps (Raw Activity Spans)'));
    expect(mdStr, contains('Long Endurance Run (LL)'));
    expect(jsonStr, contains('metricStatusZones'));
    expect(jsonStr, contains('lapPhaseFiltering'));

    // Verify zero Partial / (orig) anywhere in Sprint 7 report
    expect(mdStr, isNot(contains('(orig)')));
    expect(mdStr, isNot(contains('Partial')));

    final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
    final scenarioMap =
        decoded['sprint7ValidationScenarios'] as Map<String, dynamic>;
    expect(scenarioMap.keys, containsAll([
      '25271317917_defaultActiveOnly',
      '25271317917_activePlusRestCore',
      '25271317917_allPhasesUnfiltered',
      '24915433799_defaultUnfiltered',
      '24915433799_heuristicWarmupExcluded',
      '25271317917_perLapOverrideExclLap2',
    ]));

    // Scenario 1 assertions
    expect(s1ActiveOnly.includedLaps.map((l) => l.lapIndex).toList(), equals([2, 4, 6, 8]));
    expect(s1ActiveOnly.discontinuities.length, equals(3));
    expect(s1ActiveOnly.totalDistanceM, closeTo(6382.0, 40.0));
    expect(s1ActiveOnly.avgPaceSecPerKm, closeTo(266.0, 2.0));
    expect(s1ActiveOnly.avgGapPaceSecPerKm, closeTo(266.0, 2.0));
    expect(s1ActiveOnly.effectiveWarmupGateSec, equals(0.0));
    expect(s1ActiveOnly.sessionRunType, equals(SessionRunType.tempoThreshold));
    expect(s1ActiveOnly.isWorkBoutDecoupling, isTrue);
    expect(s1ActiveOnly.aerobicDecouplingPaHrPercent!, closeTo(0.80, 0.25));

    // Scenario 2 assertions
    expect(s2ActivePlusRest.includedLaps.map((l) => l.lapIndex).toList(), equals([2, 3, 4, 5, 6, 7, 8]));
    expect(s2ActivePlusRest.discontinuities, isEmpty);
    expect(s2ActivePlusRest.totalDistanceM, closeTo(7908.0, 40.0));
    expect(s2ActivePlusRest.healthScores.overallScore, inInclusiveRange(66, 75));

    // Scenario 3 assertions
    expect(s3AllPhases.includedLaps.length, equals(10));
    expect(s3AllPhases.discontinuities, isEmpty);
    expect(s3AllPhases.totalDistanceM, closeTo(12100.0, 40.0));
    expect(s3AllPhases.effectiveWarmupGateSec, inInclusiveRange(500.0, 600.0));

    // Scenario 4 assertions
    expect(s4DefaultUnfiltered.includedLaps.length, equals(29));
    expect(s4DefaultUnfiltered.discontinuities, isEmpty);
    expect(s4DefaultUnfiltered.totalDistanceM, closeTo(28900.0, 40.0));
    expect(s4DefaultUnfiltered.effectiveWarmupGateSec, equals(600.0));
    expect(s4DefaultUnfiltered.aerobicDecouplingPaHrPercent!, closeTo(4.20, 0.1));
    expect(s4DefaultUnfiltered.biomechanicalFatigueDriftIndex!, closeTo(0.9, 0.3));
    expect(s4DefaultUnfiltered.healthScores.overallScore, inInclusiveRange(82, 87));

    // Scenario 5 assertions
    expect(s5HeuristicWarmupExcluded.isFiltered, isTrue);
    expect(s5HeuristicWarmupExcluded.editableLaps.first.phase, equals(LapPhase.warmup));
    expect(
      PhaseFilterGroup.fromLapPhase(s5HeuristicWarmupExcluded.editableLaps.last.phase),
      equals(PhaseFilterGroup.unstructured),
    );
    expect(s5HeuristicWarmupExcluded.totalDistanceM, closeTo(27210.0, 120.0));
    expect(s5HeuristicWarmupExcluded.effectiveWarmupGateSec, equals(0.0));
    expect(s5HeuristicWarmupExcluded.heuristicSuggestion?.antiFatigueGuardTriggered, isTrue);

    // Scenario 6 assertions
    expect(s6PerLapExclLap2.includedLaps.map((l) => l.lapIndex).toList(), equals([4, 6, 8]));
    expect(s6PerLapExclLap2.discontinuities.length, equals(2));
    expect(s6PerLapExclLap2.totalDistanceM, closeTo(4785.0, 40.0));
    expect(s6PerLapExclLap2.avgPaceSecPerKm, closeTo(266.0, 2.0));
    expect(s6PerLapExclLap2.avgGapPaceSecPerKm, closeTo(266.0, 2.0));

    // Sprint 8 Geospatial & Lap Inspector audit assertions
    expect(mdStr, contains('Sprint 8 Geospatial Hygiene'));
    final sprint8 = decoded['sprint8LapInspector'] as Map<String, dynamic>;
    final fixtures = sprint8['fixtures'] as Map<String, dynamic>;
    expect(
      fixtures.keys,
      containsAll([
        '24915433799_baseline29',
        '25271317917_activeOnly4',
        '25271317917_all10',
      ]),
    );

    final longAudit = fixtures['24915433799_baseline29'] as Map<String, dynamic>;
    expect(
      (longAudit['gpsTrackQuality'] as Map<String, dynamic>)['hasValidGpsTrack'],
      isTrue,
    );
    expect(longAudit['maxGainDiffM'] as double, lessThanOrEqualTo(0.01));
    expect(longAudit['maxLossDiffM'] as double, lessThanOrEqualTo(0.01));
    expect(longAudit['maxGradeDiffPercent'] as double, lessThanOrEqualTo(0.01));
    expect(longAudit['minElevationPlotSpanM'] as double, greaterThanOrEqualTo(12.0));
    expect((longAudit['laps'] as List).length, equals(29));
    final longBracket = longAudit['paceTargetBracket'] as Map<String, dynamic>;
    expect(longBracket['fastTargetPace'], equals('5:02 /km'));
    expect(longBracket['slowTargetPace'], equals('5:44 /km'));

    final threshAllAudit = fixtures['25271317917_all10'] as Map<String, dynamic>;
    expect(
      (threshAllAudit['gpsTrackQuality'] as Map<String, dynamic>)['hasValidGpsTrack'],
      isTrue,
    );
    expect(threshAllAudit['maxGainDiffM'] as double, lessThanOrEqualTo(0.01));
    expect(threshAllAudit['maxLossDiffM'] as double, lessThanOrEqualTo(0.01));
    expect(threshAllAudit['maxGradeDiffPercent'] as double, lessThanOrEqualTo(0.01));
    expect(threshAllAudit['minElevationPlotSpanM'] as double, greaterThanOrEqualTo(12.0));
    expect((threshAllAudit['laps'] as List).length, equals(10));

    final threshActiveAudit =
        fixtures['25271317917_activeOnly4'] as Map<String, dynamic>;
    final cvBracket = threshActiveAudit['paceTargetBracket'] as Map<String, dynamic>;
    expect(cvBracket['fastTargetPace'], equals('4:24 /km'));
    expect(cvBracket['slowTargetPace'], equals('4:46 /km'));

    final synthetic = sprint8['syntheticCounterTests'] as Map<String, dynamic>;
    expect(
      (synthetic['nullGpsIndoor'] as Map<String, dynamic>)['hasValidGpsTrack'],
      isFalse,
    );
    expect(
      (synthetic['stationaryIndoorDrift'] as Map<String, dynamic>)['hasValidGpsTrack'],
      isFalse,
    );
  });
}
