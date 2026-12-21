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
    final tcxZipFile = File('test/fixtures/25136401457.zip');
    final invernalissimaZipFile = File('test/fixtures/invernalissima_2026.zip');
    expect(longRunZipFile.existsSync(), isTrue);
    expect(thresholdZipFile.existsSync(), isTrue);
    expect(tcxZipFile.existsSync(), isTrue);
    expect(invernalissimaZipFile.existsSync(), isTrue);

    final longRunBytes = longRunZipFile.readAsBytesSync();
    final thresholdBytes = thresholdZipFile.readAsBytesSync();
    final tcxBytes = tcxZipFile.readAsBytesSync();
    final invernalissimaBytes = invernalissimaZipFile.readAsBytesSync();

    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    const exporter = DiagnosticExporter();
    final profile = RunnerProfile.defaultReferenceProfile();

    // Baseline (Long Run Unfiltered)
    final longRunRaw = ingestor.ingestBytes(longRunBytes, fileName: '24915433799.zip');
    final longRunPrepared = analyzer.prepare(longRunRaw);
    final longRunBaseline = analyzer.analyzePrepared(longRunPrepared, profile);

    // 4th Fixture (Invernalissima 2026 Rolling Half Marathon — Sprint 16 TP-PLA)
    final invernalissimaRaw = ingestor.ingestBytes(
      invernalissimaBytes,
      fileName: 'invernalissima_2026.zip',
    );
    final invernalissimaPrepared = analyzer.prepare(invernalissimaRaw);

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

    // Scenario 7: 25136401457.zip (RunnerUp Smartphone TCX • 27 Laps • No RD)
    final tcxCtrl = AppController(storage: InMemoryStorageAdapter());
    await tcxCtrl.profileRepo.initialize();
    tcxCtrl.ingestAndAnalyzeBytes(
      tcxBytes,
      '25136401457.zip',
      sampleFixture: SampleFixtureId.tcxTrackRun25136401457,
    );
    final s7TcxTrackRun = tcxCtrl.analyzedActivity!;
    final tcxPrepared = tcxCtrl.preparedActivity!;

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
      DiagnosticScenarioReport(
        key: '25136401457_tcxTrackRun',
        title: 'Scenario 7: 25136401457.zip — TCX Smartphone Track Run (No RD, 27 Laps)',
        subtitle:
            'RunnerUp Pixel 11 Pro TCX with 27 track laps (~10.08 km), 5-pt GPS speed derivation, doubled single-leg cadence, and weight-renormalized 2/4 partial health pillars.',
        activity: s7TcxTrackRun,
        prepared: tcxPrepared,
      ),
    ];

    final jsonStr = exporter.toDualFixtureJson(
      longRunBaseline,
      scenarios,
      baselinePrepared: longRunPrepared,
      invernalissimaPrepared: invernalissimaPrepared,
    );
    final mdStr = exporter.toDualFixtureMarkdown(
      longRunBaseline,
      scenarios,
      baselinePrepared: longRunPrepared,
      invernalissimaPrepared: invernalissimaPrepared,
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
    expect(mdStr, contains('Default Runner'));
    expect(mdStr, contains('Overall Biomechanical Health'));
    expect(mdStr, contains('Morin (2005)'));
    expect(mdStr, contains('Auto 1 km Splits Table'));
    expect(mdStr, contains('Included Laps (Raw Activity Spans)'));
    expect(mdStr, contains('Long Endurance Run (LL)'));
    expect(jsonStr, contains('metricStatusZones'));
    expect(jsonStr, contains('lapPhaseFiltering'));
    expect(jsonStr, contains('detectedHardware'));
    expect(jsonStr, contains('sprint9HardwareAndTcxAudit'));
    expect(jsonStr, contains('sprint10PrecisionEditor'));
    expect(jsonStr, contains('sprint11Ergonomics'));
    expect(jsonStr, contains('sprint12ExplorerTracks'));
    expect(jsonStr, contains('sprint13PerLapRunType'));

    // Verify zero (orig) anywhere in report and zero Partial telemetry on full-RD FIT runs
    expect(mdStr, isNot(contains('(orig)')));
    expect(s1ActiveOnly.healthScores.isPartialTelemetry, isFalse);
    expect(s4DefaultUnfiltered.healthScores.isPartialTelemetry, isFalse);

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
      '25136401457_tcxTrackRun',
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

    // Sprint 9 tri-fixture hardware auto-detection & TCX audit assertions
    expect(mdStr, contains('Sprint 9 Hardware Auto-Detection'));
    final sprint9 =
        decoded['sprint9HardwareAndTcxAudit'] as Map<String, dynamic>;
    final s9Real = sprint9['realFixtures'] as Map<String, dynamic>;
    expect(
      s9Real.keys,
      containsAll(['24915433799_zip', '25271317917_zip', '25136401457_zip']),
    );

    final fLong = s9Real['24915433799_zip'] as Map<String, dynamic>;
    expect(fLong['primaryRecorder'], equals('Garmin Epix Pro (Gen 2) 47mm'));
    expect(fLong['overallScore'], equals(84));
    expect(fLong['audioHeadphonesExcluded'], isTrue);

    final fFenix = s9Real['25271317917_zip'] as Map<String, dynamic>;
    expect(fFenix['primaryRecorder'], equals('Garmin fēnix 8 AMOLED (47/51mm)'));
    expect(fFenix['inferredPlacementTier'], equals('tier1PelvicCoM'));
    expect(fFenix['placementConfidence'], equals('verified'));
    expect(fFenix['isStrydPower'], isFalse);
    expect(fFenix['audioHeadphonesExcluded'], isTrue);
    expect(fFenix['overallScore'], equals(71));

    final fTcx = s9Real['25136401457_zip'] as Map<String, dynamic>;
    expect(fTcx['primaryRecorder'], equals('RunnerUp Pixel 11 Pro with barometer'));
    expect(fTcx['hrSourceType'], equals('unspecified'));
    expect(fTcx['inferredPlacementTier'], isNull);
    expect(fTcx['placementConfidence'], equals('noRunningDynamics'));
    expect(fTcx['showPlacementUnknownWarning'], isFalse);
    expect(fTcx['springMassElasticity'], isNull);
    expect(fTcx['bilateralSymmetry'], isNull);
    expect(fTcx['availablePillarCount'], equals(2));
    expect(fTcx['lapsCount'], equals(27));
    expect(fTcx['hasValidGpsTrack'], isTrue);

    final s9Synth =
        sprint9['syntheticPlacementCounterTests'] as Map<String, dynamic>;
    expect(
      (s9Synth['fenix8PlusHrm200NoPod'] as Map<String, dynamic>)['inferredPlacementTier'],
      equals('tier4WristOnly'),
    );
    expect(
      (s9Synth['fenix8PlusHrmProPlus'] as Map<String, dynamic>)['inferredPlacementTier'],
      equals('tier2ThoracicStrap'),
    );
    expect(
      (s9Synth['strydFootpod'] as Map<String, dynamic>)['isStrydPower'],
      isTrue,
    );
    expect(
      (s9Synth['strippedDeviceInfoWithRd'] as Map<String, dynamic>)['showPlacementUnknownWarning'],
      isTrue,
    );

    // Sprint 10 tri-fixture invariance, local boundary shift & stopped-plateau audit assertions
    expect(mdStr, contains('Sprint 10 Precision Boundary Editing'));
    final sprint10 = decoded['sprint10PrecisionEditor'] as Map<String, dynamic>;
    final s10Tri = sprint10['triFixtureInvariance'] as Map<String, dynamic>;
    expect(
      s10Tri.keys,
      containsAll(['24915433799_zip', '25271317917_zip', '25136401457_zip']),
    );
    final s10Long = s10Tri['24915433799_zip'] as Map<String, dynamic>;
    expect(s10Long['overallScore'], equals(84));
    expect(s10Long['pillars'], equals([81, 85, 84, 86]));
    expect(s10Long['rdpApplied'], isTrue);

    final s10Thresh = s10Tri['25271317917_zip'] as Map<String, dynamic>;
    expect(s10Thresh['overallScore'], equals(71));
    expect(s10Thresh['includedLapIndices'], equals([2, 4, 6, 8]));
    expect(s10Thresh['avgPace'], equals('4:26 /km'));
    expect(s10Thresh['avgGapPace'], equals('4:26 /km'));
    expect(s10Thresh['avgHrBpm'] as double, closeTo(160.7, 0.2));

    final s10Tcx = s10Tri['25136401457_zip'] as Map<String, dynamic>;
    expect(s10Tcx['overallScore'], equals(83));
    expect(s10Tcx['availablePillarCount'], equals(2));
    expect(s10Tcx['isPartialTelemetry'], isTrue);

    final s10Shift =
        sprint10['localBoundaryShiftVerification'] as Map<String, dynamic>;
    final s10CaseA = s10Shift['caseA_lap2Target1800m'] as Map<String, dynamic>;
    expect(s10CaseA['lapCountUnchanged'], isTrue);
    expect(s10CaseA['nonAdjacentLapsBitInvariant'], isTrue);
    expect(s10CaseA['sumConservationDiffM'] as double, lessThan(0.01));

    final s10CaseB =
        s10Shift['caseB_lastLapTarget900m'] as Map<String, dynamic>;
    expect(s10CaseB['nonAdjacentLapsBitInvariant'], isTrue);
    expect(s10CaseB['min50mFloorClampedDistanceM'] as double, closeTo(50.0, 0.01));

    final s10Plateau =
        sprint10['stoppedPlateauEscapeCounterTest'] as Map<String, dynamic>;
    expect(s10Plateau['directLookupAtMidPlateauM'], equals(80.0));
    expect(s10Plateau['rightwardEscapeBoundaryM'] as double, greaterThan(80.0));
    expect(s10Plateau['leftwardEscapeBoundaryM'] as double, lessThan(80.0));

    // Sprint 11 Ergonomics, Elevation-First Track, Zoom Engine & Separated Pace/GAP Audit
    expect(mdStr, contains('Sprint 11 Ergonomics'));
    final sprint11 = decoded['sprint11Ergonomics'] as Map<String, dynamic>;
    final s11Scores =
        sprint11['triFixtureInvarianceScores'] as Map<String, dynamic>;
    expect(s11Scores['24915433799_zip'], equals(84));
    expect(s11Scores['25271317917_zip'], equals(71));
    expect(s11Scores['25136401457_zip'], equals(83));

    final s11Track =
        sprint11['lapEditorElevationFirst'] as Map<String, dynamic>;
    final s11LongTrack = s11Track['24915433799_zip'] as Map<String, dynamic>;
    expect(s11LongTrack['hasValidElevationStream'], isTrue);
    expect(s11LongTrack['cursorHasGradePercent'], isTrue);
    expect(
      (s11LongTrack['defaultToggles'] as Map<String, dynamic>),
      equals({'elevation': true, 'pace': false, 'hr': false}),
    );

    final s11ThreshTrack = s11Track['25271317917_zip'] as Map<String, dynamic>;
    expect(s11ThreshTrack['min12mFloorEnforced'], isTrue);
    expect(s11ThreshTrack['elevSpanPlotM'] as double, greaterThanOrEqualTo(12.0));

    final s11Indoor =
        sprint11['indoorFallbackCounterTest'] as Map<String, dynamic>;
    expect(s11Indoor['trackHasElevation'], isFalse);
    expect(s11Indoor['trackDefaultElevation'], isFalse);
    expect(s11Indoor['trackDefaultPace'], isTrue);
    expect(s11Indoor['inspectorGapAvailable'], isFalse);
    expect(s11Indoor['inspectorDefaultOverlays'], equals(['pace', 'heartRate']));

    final s11Inspector =
        sprint11['separatedPaceGapInspector'] as Map<String, dynamic>;
    expect(s11Inspector['outdoorDefaultOverlays'], equals(['pace', 'heartRate']));
    expect(s11Inspector['isUnifiedPaceGapPair'], isTrue);
    expect(
      s11Inspector['unifiedAxisSpanSecPerKm'] as double,
      greaterThanOrEqualTo(30.0),
    );
    expect(s11Inspector['climbGapStrictlyFasterThanPace'], isTrue);

    final s11Zoom = sprint11['zoomViewportEngine'] as Map<String, dynamic>;
    expect(s11Zoom['zoom1DFocalError'] as double, lessThan(1e-9));
    expect(s11Zoom['zoom2DAspectRatioPreserved'], isTrue);

    // Sprint 12 Tier 2 Chart 1 14-Track Free Selection, Max-2 FIFO & Tri-Fixture Invariance Audit
    expect(mdStr, contains('Sprint 12 Tier 2 Chart 1 Free 14-Track Selection'));
    expect(mdStr, contains('available=15/15'));
    expect(mdStr, contains('available=7/15'));
    expect(mdStr, isNot(contains('15/14')));
    expect(mdStr, isNot(contains('7/14')));
    final sprint12 = decoded['sprint12ExplorerTracks'] as Map<String, dynamic>;
    final s12Scores =
        sprint12['triFixtureInvarianceScores'] as Map<String, dynamic>;
    expect(s12Scores['24915433799_zip'], equals(84));
    expect(s12Scores['25271317917_zip'], equals(71));
    expect(s12Scores['25136401457_zip'], equals(83));

    final s12Fixtures =
        sprint12['fixtureTrackAvailability'] as Map<String, dynamic>;
    final s12Long = s12Fixtures['24915433799_zip'] as Map<String, dynamic>;
    expect(s12Long['availableCount'], equals(15));
    expect(s12Long['defaultTracks'], equals(['pace', 'heartRate']));
    expect(s12Long['defaultIsUnifiedPaceGap'], isFalse);

    final s12Thresh = s12Fixtures['25271317917_zip'] as Map<String, dynamic>;
    expect(s12Thresh['availableCount'], equals(15));
    expect(s12Thresh['elevationFloorSpanM'] as double, greaterThanOrEqualTo(12.0));

    final s12Tcx = s12Fixtures['25136401457_zip'] as Map<String, dynamic>;
    expect(s12Tcx['availableCount'], equals(7));
    expect(
      s12Tcx['unavailableTracks'],
      equals([
        'power',
        'reGap',
        'gct',
        'flightTime',
        'legStiffness',
        'verticalOscillation',
        'gctBalance',
        'hipDrivePercent',
      ]),
    );

    final s12Fifo =
        sprint12['max2FifoAndCrossDomainCheck'] as Map<String, dynamic>;
    expect(s12Fifo['fifoDefaultTapHr'], equals(['gap', 'heartRate']));
    expect(s12Fifo['fifoThenTapCadence'], equals(['heartRate', 'cadence']));
    expect(s12Fifo['deselectToZeroCount'], equals(0));
    expect(s12Fifo['gapHrIsUnified'], isFalse);
    expect(s12Fifo['gapHrLeftInverted'], isTrue);
    expect(s12Fifo['gapHrRightInverted'], isFalse);
    expect(s12Fifo['gctBalanceShowSymmetryRef50'], isTrue);
    expect(s12Fifo['gctBalanceMin'] as double, lessThanOrEqualTo(49.5));
    expect(s12Fifo['gctBalanceMax'] as double, greaterThanOrEqualTo(50.5));

    final s12Indoor =
        sprint12['indoorFallbackCounterTest'] as Map<String, dynamic>;
    expect(s12Indoor['hasValidElevation'], isFalse);
    expect(s12Indoor['gapMissingElevation'], isTrue);
    expect(s12Indoor['gradeMissingElevation'], isTrue);
    expect(s12Indoor['defaultTracks'], equals(['pace', 'heartRate']));

    // Sprint 13 Per-Lap Run Type & Hybrid Tier 1-4 Calibration Audit
    expect(mdStr, contains('Sprint 13 Per-Lap Run Type & Hybrid Tier 1'));
    final sprint13 = decoded['sprint13PerLapRunType'] as Map<String, dynamic>;
    final s13Tri = sprint13['triFixtureInvariance'] as Map<String, dynamic>;
    final s13Long = s13Tri['24915433799_zip'] as Map<String, dynamic>;
    expect(s13Long['runTypeMode'], equals('singleSession'));
    expect(s13Long['overall'], equals(84));
    expect(s13Long['spring'], equals(81));
    expect(s13Long['economy'], equals(85));
    expect(s13Long['symmetry'], equals(84));
    expect(s13Long['durability'], equals(86));

    final s13Active =
        s13Tri['25271317917_zip_activeOnly'] as Map<String, dynamic>;
    expect(s13Active['runTypeMode'], equals('singleSession'));
    expect(s13Active['overall'], equals(71));
    expect(s13Active['spring'], equals(67));
    expect(s13Active['economy'], equals(73));
    expect(s13Active['symmetry'], equals(62));
    expect(s13Active['durability'], equals(81));

    final s13Tcx = s13Tri['25136401457_zip_tcx'] as Map<String, dynamic>;
    expect(s13Tcx['runTypeMode'], equals('singleSession'));
    expect(s13Tcx['overall'], equals(83));
    expect(s13Tcx['spring'], isNull);
    expect(s13Tcx['economy'], equals(81));
    expect(s13Tcx['symmetry'], isNull);
    expect(s13Tcx['durability'], equals(85));

    final s13AllLaps =
        sprint13['intervalAllLapsPerLapAudit'] as Map<String, dynamic>;
    expect(s13AllLaps['runTypeMode'], equals('perLap'));
    expect(s13AllLaps['recommendedMode'], equals('perLap'));
    expect(s13AllLaps['isWorkBoutBfdi'], isTrue);
    expect(
      (s13AllLaps['distinctActiveRunTypes'] as List<dynamic>).length,
      greaterThanOrEqualTo(2),
    );
    expect(
      s13AllLaps['overall'] as int,
      greaterThanOrEqualTo(s13AllLaps['forcedSingleSessionOverallScore'] as int),
    );

    final s13Syn = sprint13['syntheticCounterTests'] as Map<String, dynamic>;
    expect(s13Syn['longRunGuardMode'], equals('singleSession'));
    expect(s13Syn['longRunRecommendedMode'], equals('singleSession'));
    expect(s13Syn['mixedIntervalRecommendedMode'], equals('perLap'));
    expect(s13Syn['standingRestIsRunningActive'], isFalse);
    expect(s13Syn['standingRestAutoRunType'], equals('recovery'));
    expect(s13Syn['standingRestActiveSamples'], equals(0));

    // Sprint 15 Smart Lap Division & Hip-vs-Leg Propulsion Audit
    expect(mdStr, contains('## 16. Sprint 15 Smart Lap Division'));
    final sprint15 =
        decoded['sprint15SmartLapsAndPropulsion'] as Map<String, dynamic>;
    final s15Inv = sprint15['triFixtureInvariance'] as Map<String, dynamic>;
    expect((s15Inv['24915433799_zip'] as Map<String, dynamic>)['overall'], equals(84));
    expect((s15Inv['24915433799_zip'] as Map<String, dynamic>)['prescriptionCount'], equals(0));
    expect((s15Inv['25271317917_zip_activeOnly'] as Map<String, dynamic>)['overall'], equals(71));
    expect((s15Inv['25136401457_zip_tcx'] as Map<String, dynamic>)['overall'], equals(83));

    final s15F1 = sprint15['feature1SmartLapDivision'] as Map<String, dynamic>;
    final s15Single = s15F1['24915433799_singleLap'] as Map<String, dynamic>;
    expect(s15Single['lapCount'], equals(1));
    expect(s15Single['conservationErrorM'] as double, lessThanOrEqualTo(0.01));
    final s15Split = s15F1['24915433799_splitByGrade'] as Map<String, dynamic>;
    expect(s15Split['status'], equals('created'));
    expect(s15Split['lapCount'] as int, greaterThan(1));
    expect(s15Split['conservationErrorM'] as double, lessThanOrEqualTo(0.01));
    expect(s15Split['minLapDistanceM'] as double, greaterThanOrEqualTo(50.0));
    expect(s15F1['25271317917_flatGuardStatus'], equals('flatCourseNoTransitions'));
    expect(s15F1['25136401457_flatGuardStatus'], equals('flatCourseNoTransitions'));
    expect(s15F1['indoorGuardStatus'], equals('noElevationStream'));

    final s15F2 = sprint15['feature2PropulsionAnalysis'] as Map<String, dynamic>;
    final s15Tcx = s15F2['25136401457_zip_tcx'] as Map<String, dynamic>;
    expect(s15Tcx['propulsionSummaryIsNull'], isTrue);
    expect(s15Tcx['nonNullLapCount'], equals(0));

    final s15Syn = sprint15['syntheticCounterTests'] as Map<String, dynamic>;
    expect(s15Syn['gradeConfounderPassed'], isTrue);
    expect(s15Syn['noPowerHasPowerFactor'], isFalse);
    expect(s15Syn['noPowerWeightSum'] as double, closeTo(1.0, 0.001));
    expect(s15Syn['steepSlopeContextFlag'], isTrue);
    expect(s15Syn['llmZeroDerivedPropulsionPassed'], isTrue);

    // Sprint 16 TP-PLA Topographic Auto-Lapping & 5-Tier Terrain Classification Audit
    expect(mdStr, contains('## 17. Sprint 16 TP-PLA Topographic Auto-Lapping'));
    final sprint16 =
        decoded['sprint16TpPlaTopographicAutoLapping'] as Map<String, dynamic>;
    final s16Inv = sprint16['triFixtureInvariance'] as Map<String, dynamic>;
    expect((s16Inv['24915433799_zip'] as Map<String, dynamic>)['overall'], equals(84));
    expect((s16Inv['24915433799_zip'] as Map<String, dynamic>)['prescriptionCount'], equals(0));
    expect((s16Inv['25271317917_zip_activeOnly'] as Map<String, dynamic>)['overall'], equals(71));
    expect((s16Inv['25136401457_zip_tcx'] as Map<String, dynamic>)['overall'], equals(83));
    expect(s16Inv['llmZeroLeakPassed'], isTrue);

    final s16Long = sprint16['longRun24915433799TpPla'] as Map<String, dynamic>;
    expect(s16Long['monotonicCountPassed'], isTrue);
    final s16Macro = s16Long['macro'] as Map<String, dynamic>;
    final s16Bal = s16Long['balanced'] as Map<String, dynamic>;
    final s16Det = s16Long['detailed'] as Map<String, dynamic>;
    expect(s16Macro['status'], equals('created'));
    expect(s16Bal['status'], equals('created'));
    expect(s16Det['status'], equals('created'));
    expect(s16Macro['lapCount'] as int, lessThanOrEqualTo(s16Bal['lapCount'] as int));
    expect(s16Bal['lapCount'] as int, lessThanOrEqualTo(s16Det['lapCount'] as int));
    expect(s16Bal['conservationErrorM'] as double, lessThanOrEqualTo(0.01));
    expect(s16Bal['minLapDistanceM'] as double, greaterThanOrEqualTo(50.0));
    expect((s16Bal['laps'] as List<dynamic>).length, equals(s16Bal['lapCount']));

    final s16Guards = sprint16['realFlatCourseGuards'] as Map<String, dynamic>;
    for (final fix in ['25271317917_zip', '25136401457_zip']) {
      final gMap = s16Guards[fix] as Map<String, dynamic>;
      for (final preset in ['macro', 'balanced', 'detailed']) {
        expect(gMap[preset], equals('flatCourseNoTransitions'));
      }
    }

    final s16Syn = sprint16['syntheticCounterTests'] as Map<String, dynamic>;
    expect(s16Syn['indoorGuardStatus'], equals('noElevationStream'));
    expect((s16Syn['barometricDrift15km12m'] as Map<String, dynamic>)['passed'], isTrue);
    expect((s16Syn['screenshotMorphology18km'] as Map<String, dynamic>)['passed'], isTrue);
    expect((s16Syn['sameSignKneeGentleToSteep'] as Map<String, dynamic>)['passed'], isTrue);
    final s16Matrix = s16Syn['terrainBoundaryMatrix'] as Map<String, dynamic>;
    expect(s16Matrix['steepClimb_3pct_150m_4_5m'], equals('steepClimb'));
    expect(s16Matrix['gentleClimb_1_5pct_300m_4_5m'], equals('gentleClimb'));
    expect(s16Matrix['gentleClimb_0_5pct_2000m_10m'], equals('gentleClimb'));
    expect(s16Matrix['shortGlitch_4pct_80m_3_2m'], equals('flat'));
    expect(s16Matrix['gentleDescent_neg0_5pct_2000m_neg10m'], equals('gentleDescent'));
    expect(s16Matrix['steepDescent_neg3pct_150m_neg4_5m'], equals('steepDescent'));
    expect(s16Matrix['indoorNoElevation'], isNull);

    // 4th fixture: invernalissima_2026.zip rolling half-marathon audit
    expect(mdStr, contains('`invernalissima_2026.zip` Real Half-Marathon'));
    final s16Inv26 = sprint16['invernalissima2026'] as Map<String, dynamic>;
    expect(s16Inv26['monotonicCountPassed'], isTrue);
    expect((s16Inv26['macro'] as Map<String, dynamic>)['lapCount'], equals(2));
    expect((s16Inv26['balanced'] as Map<String, dynamic>)['lapCount'], equals(7));
    expect((s16Inv26['detailed'] as Map<String, dynamic>)['lapCount'], equals(9));
    expect(
      ((s16Inv26['balanced'] as Map<String, dynamic>)['laps'] as List<dynamic>).length,
      equals(7),
    );
    expect(s13Syn['workBoutBfdiActivated'], isTrue);
    final s13Parity = s13Syn['singleSessionParity'] as Map<String, dynamic>;
    expect(s13Parity['absDiff'] as int, lessThanOrEqualTo(1));
    expect(s13Syn['auto1KmOverlapMappedCount'] as int, greaterThan(0));

    // Sprint 14 External LLM Deep-Analysis Prompt Export Audit
    expect(mdStr, contains('Sprint 14 External LLM Deep-Analysis Prompt Export'));
    final sprint14 = decoded['sprint14LlmPromptExport'] as Map<String, dynamic>;
    final s14Scores =
        sprint14['triFixtureInvarianceScores'] as Map<String, dynamic>;
    expect(s14Scores['24915433799_zip'], equals(84));
    expect(s14Scores['25271317917_zip_activeOnly'], equals(71));
    expect(s14Scores['25136401457_zip_tcx'], equals(83));
    expect(sprint14['zeroDerivedLeakPassed'], isTrue);
    expect(sprint14['zeroPrivacyLeakPassed'], isTrue);

    final s14Fixtures = sprint14['fixtures'] as Map<String, dynamic>;
    final s14Long = s14Fixtures['24915433799_zip'] as Map<String, dynamic>;
    expect(s14Long['autoBinWidthSec'], equals(20));
    expect(s14Long['full1HzRows'], equals(9068));
    expect(s14Long['lapCount'], equals(29));
    expect(s14Long['zeroDerivedLeakPassed'], isTrue);
    expect(s14Long['zeroPrivacyLeakPassed'], isTrue);

    final s14Active =
        s14Fixtures['25271317917_zip_activeOnly'] as Map<String, dynamic>;
    expect(s14Active['lapCount'], equals(10));
    expect(s14Active['uiIncludedLapCount'], equals(4));
    expect(s14Active['hasWorkoutPlan'], isTrue);

    final s14All =
        s14Fixtures['25271317917_zip_allLaps'] as Map<String, dynamic>;
    expect(s14All['lapCount'], equals(10));
    expect(s14All['uiIncludedLapCount'], equals(10));
    expect(s14All['hasWorkoutPlan'], isTrue);

    final s14Tcx = s14Fixtures['25136401457_zip_tcx'] as Map<String, dynamic>;
    expect(s14Tcx['autoBinWidthSec'], equals(10));
    expect(
      s14Tcx['triggeredCaveatIds'] as List<dynamic>,
      containsAll(['CAVEAT_NO_RD', 'CAVEAT_TCX_SPEED', 'CAVEAT_ALT_GPS', 'CAVEAT_HR_OPTICAL']),
    );

    // Sprint 17 Lap Inspector 15-Metric Parity, Pace + HR Defaults & 1D Zoom Audit (§18)
    expect(
      mdStr,
      contains('## 18. Sprint 17 Lap Inspector 15-Metric Parity'),
    );
    final sprint17 =
        decoded['sprint17LapInspectorParityDefaultsAndUx'] as Map<String, dynamic>;
    final s17Inv = sprint17['triFixtureInvariance'] as Map<String, dynamic>;
    expect((s17Inv['24915433799_zip'] as Map<String, dynamic>)['overall'], equals(84));
    expect((s17Inv['25271317917_zip_activeOnly'] as Map<String, dynamic>)['overall'], equals(71));
    expect((s17Inv['25136401457_zip_tcx'] as Map<String, dynamic>)['overall'], equals(83));
    expect((s17Inv['25136401457_zip_tcx'] as Map<String, dynamic>)['propulsionHipPct'], isNull);
    expect(s17Inv['llmZeroLeakPassed'], isTrue);

    final s17Parity =
        sprint17['lapInspector15MetricParity'] as Map<String, dynamic>;
    expect(s17Parity['canonicalOrderMatchesExplorer'], isTrue);
    expect(s17Parity['pauseGatingBelow180MsPassed'], isTrue);
    final s17Long = s17Parity['24915433799_zip'] as Map<String, dynamic>;
    expect(s17Long['enabledCount'], equals(15));
    expect(s17Long['chart1DefaultTracks'], equals(['pace', 'heartRate']));
    expect(s17Long['inspectorDefaultOverlays'], equals(['pace', 'heartRate']));
    final s17Thresh = s17Parity['25271317917_zip'] as Map<String, dynamic>;
    expect(s17Thresh['enabledCount'], equals(15));
    expect(s17Thresh['chart1DefaultTracks'], equals(['pace', 'heartRate']));
    expect(s17Thresh['inspectorDefaultOverlays'], equals(['pace', 'heartRate']));
    final s17Tcx = s17Parity['25136401457_zip'] as Map<String, dynamic>;
    expect(s17Tcx['enabledCount'], equals(7));
    expect(
      s17Tcx['disabledMetrics'],
      equals([
        'power',
        'reGap',
        'gct',
        'flightTime',
        'kLeg',
        'verticalOscillation',
        'gctBalance',
        'hipDrivePercent',
      ]),
    );
    final s17Indoor = s17Parity['indoorElevationGuard'] as Map<String, dynamic>;
    expect(s17Indoor['gapAvailable'], isFalse);
    expect(s17Indoor['gradeAvailable'], isFalse);
    expect(s17Indoor['efGapAvailable'], isTrue);
    expect(s17Indoor['reGapAvailable'], isTrue);

    final s17Fallbacks =
        sprint17['defaultFallbackChain6Steps'] as Map<String, dynamic>;
    for (final entry in s17Fallbacks.entries) {
      expect((entry.value as Map<String, dynamic>)['parity'], isTrue,
          reason: 'Fallback mismatch on ${entry.key}');
    }
    expect(
      (s17Fallbacks['outdoorWithHr'] as Map<String, dynamic>)['chart1'],
      equals(['pace', 'heartRate']),
    );
    expect(
      (s17Fallbacks['outdoorNoHr'] as Map<String, dynamic>)['chart1'],
      equals(['pace', 'gap']),
    );
    expect(
      (s17Fallbacks['indoorNoHr'] as Map<String, dynamic>)['chart1'],
      equals(['pace']),
    );
    expect(
      (s17Fallbacks['stationaryHrOnly'] as Map<String, dynamic>)['chart1'],
      equals(['heartRate']),
    );
    expect(
      (s17Fallbacks['gapOnly'] as Map<String, dynamic>)['chart1'],
      equals(['gap']),
    );
    expect(
      (s17Fallbacks['fallbackFirstAvailable'] as Map<String, dynamic>)['chart1'],
      equals(['power']),
    );
    expect(
      (s17Fallbacks['noneAvailable'] as Map<String, dynamic>)['chart1'],
      isEmpty,
    );

    final s17Zoom =
        sprint17['lapInspectorZoom16xAndScrubSync'] as Map<String, dynamic>;
    expect(s17Zoom['identity10MaxZoom'], equals(10.0));
    expect(s17Zoom['identity16MaxZoom'], equals(16.0));
    expect(s17Zoom['clampedMaxZoom'], equals(16.0));
    expect(s17Zoom['focalErrorAt3x'] as double, lessThan(1e-9));
    expect(s17Zoom['focalErrorAt16x'] as double, lessThan(1e-9));
    expect(s17Zoom['zoom3xScrubMappingError'] as double, lessThan(1e-9));
    expect(s17Zoom['beaconCoordsExactMatch'], isTrue);
  });
}
