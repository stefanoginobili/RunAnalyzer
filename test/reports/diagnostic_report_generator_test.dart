import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/activity_trim.dart';
import 'package:run_analyzer/domain/models/editable_lap.dart';
import 'package:run_analyzer/domain/models/raw_fit_activity.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/models/session_run_type.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/diagnostic_exporter.dart';
import 'package:run_analyzer/domain/services/lap_editor_service.dart';
import 'package:run_analyzer/domain/services/trim_detector_service.dart';

void main() {
  test('Generates dual-fixture Sprint 4 diagnostic-report.json and diagnostic-report.md', () {
    final longRunZipFile = File('test/fixtures/24915433799.zip');
    final thresholdZipFile = File('test/fixtures/25271317917.zip');
    expect(longRunZipFile.existsSync(), isTrue);
    expect(thresholdZipFile.existsSync(), isTrue);

    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    const trimDetector = TrimDetectorService();
    const exporter = DiagnosticExporter();

    // Default Reference Runner Profile: 91 kg, 172 cm, L0 = 80 cm
    final profile = RunnerProfile.defaultReferenceProfile();

    // Fixture 1: 24915433799.zip (Long Run, 28.91 km)
    final longRunRaw = ingestor.ingestBytes(
      longRunZipFile.readAsBytesSync(),
      fileName: '24915433799.zip',
    );
    final longRunPrepared = analyzer.prepare(longRunRaw);

    // 1A. Baseline untrimmed (preserves 100% Sprint 1-3 invariants)
    final longRunBaseline = analyzer.analyzePrepared(
      longRunPrepared,
      profile,
      trimRange: longRunPrepared.fullRange,
      trimMode: TrimMode.suggestedHeuristic,
    );

    // 1B. Heuristic suggestion applied (~1.69 km warm-up, Anti-Fatigue Guard rejects trailing laps)
    final longRunHeuristicApplied = analyzer.analyzePrepared(
      longRunPrepared,
      profile,
      trimRange: longRunPrepared.trimDetection.heuristicRange!,
      trimMode: TrimMode.appliedHeuristic,
    );

    // 1C. Manual Mid-Lap Trim (3.40 km - 10.50 km) verifying Partial-Lap & 18-col recalculation
    final longRunMidLapRange = trimDetector.projectRangeFromDistance(
      fullCleaned: longRunPrepared.fullCleanedRecords,
      startDistanceM: 3400.0,
      endDistanceM: 10500.0,
    );
    final longRunMidLap = analyzer.analyzePrepared(
      longRunPrepared,
      profile,
      trimRange: longRunMidLapRange,
      trimMode: TrimMode.manual,
    );

    // 1D. Manual 3.00 km Start Trim verifying clean boundary alignment
    final longRunStart3KmRange = trimDetector.projectRangeFromDistance(
      fullCleaned: longRunPrepared.fullCleanedRecords,
      startDistanceM: 3000.0,
      endDistanceM: longRunPrepared.fullRange.rawTotalDistanceM,
    );
    final longRunStart3Km = analyzer.analyzePrepared(
      longRunPrepared,
      profile,
      trimRange: longRunStart3KmRange,
      trimMode: TrimMode.manual,
    );

    // Fixture 2: 25271317917.zip (4x1600m Threshold, 12.10 km structured workout)
    final thresholdRaw = ingestor.ingestBytes(
      thresholdZipFile.readAsBytesSync(),
      fileName: '25271317917.zip',
    );
    final thresholdPrepared = analyzer.prepare(thresholdRaw);

    // 2A. Auto-Explicit FIT Trimmed (Laps 2-8, 7.91 km, G_eff = 0, Work-Bout Pa:Hr)
    final thresholdAutoTrimmed = analyzer.analyzePrepared(
      thresholdPrepared,
      profile,
      trimRange: thresholdPrepared.trimDetection.explicitFitRange!,
      trimMode: TrimMode.autoExplicitFit,
    );

    // 2B. Untrimmed Full Activity comparison (Laps 1-10, 12.10 km, G_eff = 600s)
    final thresholdUntrimmed = analyzer.analyzePrepared(
      thresholdPrepared,
      profile,
      trimRange: thresholdPrepared.fullRange,
      trimMode: TrimMode.untrimmed,
    );

    // Sprint 5 Scenario A: Split Lap 2 mid-repeat at 2.71 km & Auto 1 km switch
    const lapEditor = LapEditorService();
    final thresholdFitLaps = lapEditor.fromFitLaps(
      resolvedRawLaps: thresholdPrepared.trimDetection.resolvedRawLaps,
      rawTotalDistanceM: thresholdPrepared.fullRange.rawTotalDistanceM,
    );
    final thresholdSplit2710Laps = lapEditor.addMarkerAt(thresholdFitLaps, 2710.0);
    final thresholdSplitAnalyzed = analyzer.analyzePrepared(
      thresholdPrepared,
      profile,
      trimRange: thresholdPrepared.trimDetection.explicitFitRange!,
      trimMode: TrimMode.autoExplicitFit,
      editableLaps: thresholdSplit2710Laps,
      lapSource: LapSource.custom,
    );

    final thresholdAuto1KmLaps = lapEditor.fromAuto1Km(
      rawTotalDistanceM: thresholdPrepared.fullRange.rawTotalDistanceM,
    );
    final thresholdAuto1KmAnalyzed = analyzer.analyzePrepared(
      thresholdPrepared,
      profile,
      trimRange: thresholdPrepared.trimDetection.explicitFitRange!,
      trimMode: TrimMode.autoExplicitFit,
      editableLaps: thresholdAuto1KmLaps,
      lapSource: LapSource.auto1Km,
    );

    // Sprint 5 Scenario B: 24915433799.zip merge Lap 1+2 -> tag Warm-Up -> Apply Phase Trim
    var longRunEditedLaps = lapEditor.fromFitLaps(
      resolvedRawLaps: longRunPrepared.trimDetection.resolvedRawLaps,
      rawTotalDistanceM: longRunPrepared.fullRange.rawTotalDistanceM,
    );
    longRunEditedLaps = lapEditor.removeMarkerAt(longRunEditedLaps, 0);
    longRunEditedLaps = lapEditor.setLapPhase(longRunEditedLaps, 1, LapPhase.warmup);
    final longRunPhaseTrimRange = lapEditor.detectPhaseTrimRange(
      editableLaps: longRunEditedLaps,
      fullCleaned: longRunPrepared.fullCleanedRecords,
      trimDetector: trimDetector,
    )!;
    final longRunScenarioB = analyzer.analyzePrepared(
      longRunPrepared,
      profile,
      trimRange: longRunPhaseTrimRange,
      trimMode: TrimMode.manual,
      editableLaps: longRunEditedLaps,
      lapSource: LapSource.custom,
      isPhaseAlignedStartTrim: true,
    );

    final scenarios = [
      DiagnosticScenarioReport(
        key: '25271317917_autoExplicitFitTrimmed',
        title: '25271317917.zip — Auto-Explicit FIT Trim (Laps 2–8 Core)',
        subtitle:
            '4x1600m Threshold structured workout (Pace target); excludes Lap 1 WU and Laps 9–10 CD/doorstep.',
        activity: thresholdAutoTrimmed,
      ),
      DiagnosticScenarioReport(
        key: '25271317917_sprint5ScenarioA_midRepeatSplit2710',
        title: 'Sprint 5 Scenario A1: 25271317917.zip — Mid-Repeat Split of Lap 2 at 2.71 km',
        subtitle:
            'Splits 1600 m Lap 2 into 2 x ~800 m Active halves (Custom Laps 11 raw / 8 trimmed: Lap 2–9) with unified Chart 1/3/4/7B sync.',
        activity: thresholdSplitAnalyzed,
      ),
      DiagnosticScenarioReport(
        key: '25271317917_sprint5ScenarioA_auto1KmSource',
        title: 'Sprint 5 Scenario A2: 25271317917.zip — Auto 1 km Unified Source Switch',
        subtitle:
            'Switches full run to 13 neutral LapPhase.unknown 1 km laps projected onto [1.91, 9.82] km; deactivates Work-Bout Pa:Hr cleanly.',
        activity: thresholdAuto1KmAnalyzed,
      ),
      DiagnosticScenarioReport(
        key: '25271317917_untrimmedBaseline',
        title: '25271317917.zip — Untrimmed Full Activity Comparison',
        subtitle:
            'Full 12.10 km session including Warm-Up and Cool-Down for pre/post-trim comparison.',
        activity: thresholdUntrimmed,
      ),
      DiagnosticScenarioReport(
        key: '24915433799_sprint5ScenarioB_mergedWarmupPhaseTrim',
        title: 'Sprint 5 Scenario B: 24915433799.zip — Merge Lap 1+2 & Apply Warm-Up Phase Trim',
        subtitle:
            'Merges Lap 1+2 (29 -> 28 laps), assigns Warm-Up to merged 2.00 km Lap 1, and applies Phase Trim with G_eff = 0 s.',
        activity: longRunScenarioB,
      ),
      DiagnosticScenarioReport(
        key: '24915433799_heuristicSuggestionApplied',
        title: '24915433799.zip — Applied Heuristic Suggestion (Long Run)',
        subtitle:
            'Dual-signal GAP+HR trims ~1.69 km warm-up; Anti-Fatigue Guard prevents trimming fatigued Laps 28–29.',
        activity: longRunHeuristicApplied,
      ),
      DiagnosticScenarioReport(
        key: '24915433799_manualMidLap3400To10500',
        title: '24915433799.zip — Manual Mid-Lap Trim (3.40 – 10.50 km)',
        subtitle:
            'Mid-lap cut verifying Partial Lap 4 (0.60 / 1.00 km at 0.00–0.60 km) and Full Lap 5 (1.00 km at 0.60–1.60 km).',
        activity: longRunMidLap,
      ),
      DiagnosticScenarioReport(
        key: '24915433799_startTrim3000',
        title: '24915433799.zip — Clean Boundary Start Trim (3.00 km – End)',
        subtitle:
            'Exact lap-boundary trim verifying shifted zeroed distances and partial-lap tolerance.',
        activity: longRunStart3Km,
      ),
    ];

    final jsonStr = exporter.toDualFixtureJson(longRunBaseline, scenarios);
    final mdStr = exporter.toDualFixtureMarkdown(longRunBaseline, scenarios);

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
    expect(mdStr, contains('Garmin Running Dynamics Pod (Waist CoM Tier 1)'));
    expect(mdStr, contains('Garmin HRM-200 Chest Strap'));
    expect(mdStr, contains('Garmin Epix 2 Pro'));
    expect(mdStr, contains('Long Endurance Run (LL)'));
    expect(jsonStr, contains('metricStatusZones'));
    expect(jsonStr, contains('sessionRunType'));
    expect(jsonStr, contains('longRun'));

    // Sprint 4 & Sprint 5 Dual-Fixture JSON & Domain Assertions
    final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
    final scenarioMap =
        decoded['sprint4ValidationScenarios'] as Map<String, dynamic>;
    expect(scenarioMap.keys, contains('25271317917_autoExplicitFitTrimmed'));
    expect(scenarioMap.keys, contains('25271317917_sprint5ScenarioA_midRepeatSplit2710'));
    expect(scenarioMap.keys, contains('25271317917_sprint5ScenarioA_auto1KmSource'));
    expect(scenarioMap.keys, contains('25271317917_untrimmedBaseline'));
    expect(scenarioMap.keys, contains('24915433799_sprint5ScenarioB_mergedWarmupPhaseTrim'));
    expect(scenarioMap.keys, contains('24915433799_heuristicSuggestionApplied'));
    expect(scenarioMap.keys, contains('24915433799_manualMidLap3400To10500'));
    expect(scenarioMap.keys, contains('24915433799_startTrim3000'));

    expect(thresholdSplitAnalyzed.trimmedLaps.length, equals(8));
    expect(thresholdAuto1KmAnalyzed.isWorkBoutDecoupling, isFalse);
    expect(longRunScenarioB.editableLaps.length, equals(28));
    expect(longRunScenarioB.effectiveWarmupGateSec, equals(0.0));
    expect(longRunScenarioB.trimmedLaps.first.originalLapIndex, equals(2));

    expect(longRunBaseline.effectiveWarmupGateSec, equals(600.0));
    expect(longRunPrepared.trimDetection.antiFatigueGuardTriggered, isTrue);
    expect(longRunHeuristicApplied.trimRange!.excludedStartDistanceM,
        inInclusiveRange(1400.0, 2000.0));
    expect(longRunHeuristicApplied.trimRange!.excludedEndDistanceM,
        lessThan(10.0));

    final lap4Mid = longRunMidLap.garminLaps.firstWhere((l) => l.originalLapIndex == 4);
    final lap5Mid = longRunMidLap.garminLaps.firstWhere((l) => l.originalLapIndex == 5);
    expect(lap4Mid.isPartial, isTrue);
    expect(lap4Mid.isPartialStart, isTrue);
    expect(lap4Mid.startDistanceM, closeTo(0.0, 2.0));
    expect(lap4Mid.endDistanceM, closeTo(600.0, 25.0));
    expect(lap4Mid.distanceM, closeTo(600.0, 25.0));
    expect(lap5Mid.isPartial, isFalse);
    expect(lap5Mid.startDistanceM, closeTo(600.0, 25.0));
    expect(lap5Mid.endDistanceM, closeTo(1600.0, 25.0));

    final rawLap4Start = longRunPrepared.trimDetection.resolvedRawLaps
        .firstWhere((l) => l.originalLapIndex == 4)
        .rawStartDistanceM;
    final rawLap5Start = longRunPrepared.trimDetection.resolvedRawLaps
        .firstWhere((l) => l.originalLapIndex == 5)
        .rawStartDistanceM;
    final lap4At3Km = longRunStart3Km.garminLaps.firstWhere((l) => l.originalLapIndex == 4);
    final lap5At3Km = longRunStart3Km.garminLaps.firstWhere((l) => l.originalLapIndex == 5);
    expect(lap4At3Km.isPartial, isFalse);
    expect(lap4At3Km.startDistanceM, closeTo(rawLap4Start - 3000.0, 2.0));
    expect(lap5At3Km.startDistanceM, closeTo(rawLap5Start - 3000.0, 2.0));

    expect(thresholdAutoTrimmed.trimDetection?.workoutName, equals('4x1600m Threshold'));
    expect(thresholdAutoTrimmed.garminLaps.map((l) => l.originalLapIndex).toList(),
        equals([2, 3, 4, 5, 6, 7, 8]));
    expect(thresholdAutoTrimmed.effectiveWarmupGateSec, equals(0.0));
    expect(thresholdAutoTrimmed.isWorkBoutDecoupling, isTrue);
    expect(thresholdAutoTrimmed.sessionRunType, equals(SessionRunType.tempoThreshold));
  });
}
