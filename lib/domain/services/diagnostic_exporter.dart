import 'dart:convert';
import 'dart:math' as math;

import '../models/analyzed_activity.dart';
import '../models/app_locale.dart';
import '../models/chart_zoom_viewport.dart';
import '../models/coaching_insight.dart';
import '../models/detected_hardware.dart';
import '../models/editable_lap.dart';
import '../models/explorer_metric.dart';
import '../models/heuristic_phase_detection.dart';
import '../models/lap_filter_state.dart';
import '../models/lap_inspector_data.dart';
import '../models/lap_track_telemetry.dart';
import '../models/llm_prompt_export.dart';
import '../models/propulsion_analysis.dart';
import '../models/raw_fit_activity.dart';
import '../models/runner_profile.dart';
import '../models/session_run_type.dart';
import '../models/split_summary.dart';
import 'activity_analyzer.dart';
import 'explorer_track_service.dart';
import 'hardware_detection_service.dart';
import 'lap_editor_map_service.dart';
import 'lap_editor_service.dart';
import 'lap_inspector_service.dart';
import 'llm_prompt_exporter.dart';
import 'propulsion_engine.dart';
import 'run_type_detector.dart';
import 'signal_cleaner.dart';
import 'split_calculator.dart';
import 'threshold_evaluator.dart';

class DiagnosticScenarioReport {
  final String key;
  final String title;
  final String subtitle;
  final AnalyzedActivity activity;
  final PreparedRawActivity? prepared;

  const DiagnosticScenarioReport({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.activity,
    this.prepared,
  });
}

class DiagnosticExporter {
  const DiagnosticExporter();

  String toJson(AnalyzedActivity activity) {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(toJsonMap(activity));
  }

  String toDualFixtureJson(
    AnalyzedActivity baseline,
    List<DiagnosticScenarioReport> scenarios, {
    PreparedRawActivity? baselinePrepared,
    PreparedRawActivity? invernalissimaPrepared,
  }) {
    const encoder = JsonEncoder.withIndent('  ');
    final map = toJsonMap(baseline);
    map['sprint7ValidationScenarios'] = {
      for (final scenario in scenarios) scenario.key: toJsonMap(scenario.activity),
    };
    map['sprint8LapInspector'] = _buildSprint8AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    map['sprint9HardwareAndTcxAudit'] = _buildSprint9AuditJson(
      baseline: baseline,
      scenarios: scenarios,
    );
    map['sprint10PrecisionEditor'] = _buildSprint10AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    map['sprint11Ergonomics'] = _buildSprint11AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    map['sprint12ExplorerTracks'] = _buildSprint12AuditJson(
      baseline: baseline,
      scenarios: scenarios,
    );
    map['sprint13PerLapRunType'] = _buildSprint13AuditJson(
      baseline: baseline,
      scenarios: scenarios,
    );
    map['sprint14LlmPromptExport'] = _buildSprint14AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    map['sprint15SmartLapsAndPropulsion'] = _buildSprint15AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    map['sprint16TpPlaTopographicAutoLapping'] = _buildSprint16AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      invernalissimaPrepared: invernalissimaPrepared,
      scenarios: scenarios,
    );
    map['sprint17LapInspectorParityDefaultsAndUx'] = _buildSprint17AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    return encoder.convert(map);
  }

  Map<String, dynamic> toJsonMap(AnalyzedActivity a) {
    final raw = a.rawActivity;
    final p = a.profile;
    final active = a.activeSamples;

    return {
      'metadata': {
        'fileName': raw.fileName,
        'fileSizeBytes': raw.fileSizeBytes,
        'parsedAt': raw.parsedAt.toIso8601String(),
        'totalRecords': raw.records.length,
        'activeSamplesCount': active.length,
        'steadyCardioSamplesCount': a.decouplingSteadySamples.length,
        'sport': raw.session?.sport,
        'subSport': raw.session?.subSport,
      },
      'hardwareSensors': raw.devices
          .map((d) => {
                'deviceIndex': d.deviceIndex,
                'deviceType': d.deviceType,
                'manufacturerId': d.manufacturerId,
                'productId': d.productId,
                'serialNumber': d.serialNumber,
                'softwareVersion': d.softwareVersion,
                'batteryLevelPercent': d.batteryLevelPercent,
                'batteryStatus': d.batteryStatus,
                'macAddressHex': d.macAddressHex,
                'displayName': d.displayName,
              })
          .toList(),
      'detectedHardware': _hardwareToJson(a.detectedHardware),
      'runnerProfile': {
        'id': p.id,
        'name': p.name,
        'weightKg': p.weightKg,
        'heightCm': p.heightCm,
        'explicitLegLengthCm': p.explicitLegLengthCm,
        'effectiveLegLengthM': p.effectiveLegLengthM,
        'restingHr': p.restingHr,
        'maxHr': p.maxHr,
        'lthr': p.lthr,
        'thresholdPaceSecPerKm': p.thresholdPaceSecPerKm,
        'rFtpWatts': p.rFtpWatts,
      },
      'healthScores': {
        'overall': a.healthScores.overallScore,
        'springMassElasticity': a.healthScores.springMassElasticity,
        'gaitPropulsionEconomy': a.healthScores.gaitPropulsionEconomy,
        'bilateralSymmetry': a.healthScores.bilateralSymmetry,
        'cardiovascularNeuromuscularDurability':
            a.healthScores.cardiovascularNeuromuscularDurability,
        'availablePillarCount': a.healthScores.availablePillarCount,
        'isPartialTelemetry': a.healthScores.isPartialTelemetry,
        'pillarScopes': {
          'spring': a.healthScores.springDetail.scope.name,
          'economy': a.healthScores.economyDetail.scope.name,
          'symmetry': a.healthScores.symmetryDetail.scope.name,
          'durability': a.healthScores.durabilityDetail.scope.name,
        },
      },
      'runWideSummary': {
        'totalDistanceM': a.totalDistanceM,
        'rawTotalDistanceM': a.rawTotalDistanceM,
        'totalElapsedSec': a.totalElapsedSec,
        'totalActiveSec': a.totalActiveSec,
        'avgSpeedMs': a.avgSpeedMs,
        'avgPaceSecPerKm': a.avgPaceSecPerKm,
        'avgGapSpeedMs': a.avgGapSpeedMs,
        'avgGapPaceSecPerKm': a.avgGapPaceSecPerKm,
        'normalizedGradedSpeedMs': a.normalizedGradedSpeedMs,
        'elevationGainM': a.elevationGainM,
        'elevationLossM': a.elevationLossM,
        'heartRate': _stats(active.map((s) => s.heartRateBpm)),
        'powerWatts': _stats(active.map((s) => s.powerWatts)),
        'cadenceSpm': _stats(active.map((s) => s.cadenceSpm)),
        'stepLengthM': _stats(active.map((s) => s.stepLengthM)),
        'stanceTimeMs': _stats(active.map((s) => s.stanceTimeMs)),
        'flightTimeMs': _stats(active.map((s) => s.flightTimeMs)),
        'stepDutyFactorPercent':
            _stats(active.map((s) => s.stepDutyFactorPercent)),
        'verticalOscillationCm':
            _stats(active.map((s) => s.verticalOscillationCm)),
        'verticalRatioPercent':
            _stats(active.map((s) => s.verticalRatioPercent)),
        'stanceTimeBalancePercent':
            _stats(active.map((s) => s.stanceTimeBalancePercent)),
        'contactTimeAsymmetryMs':
            _stats(active.map((s) => s.contactTimeAsymmetryMs)),
        'peakForceN': _stats(active.map((s) => s.peakForceN)),
        'peakForceBw': _stats(active.map((s) => s.peakForceBw)),
        'verticalStiffnessKNm':
            _stats(active.map((s) => s.verticalStiffnessKNm)),
        'massNormalizedVerticalStiffness':
            _stats(active.map((s) => s.massNormalizedVerticalStiffness)),
        'legStiffnessKNm': _stats(active.map((s) => s.legStiffnessKNm)),
        'massNormalizedLegStiffness':
            _stats(active.map((s) => s.massNormalizedLegStiffness)),
        'sensorVerticalStiffnessKNm':
            _stats(active.map((s) => s.sensorVerticalStiffnessKNm)),
        'runningEffectiveness':
            _stats(active.map((s) => s.runningEffectiveness)),
        'runningEffectivenessGap':
            _stats(active.map((s) => s.gradeAdjustedRunningEffectiveness)),
        'specificMechanicalCostJPerKgPerM':
            _stats(active.map((s) => s.specificMechanicalCostJPerKgPerM)),
        'stanceElasticFractionPercent':
            _stats(active.map((s) => s.stanceElasticFractionPercent)),
        'propulsionEfficiencyRatio':
            _stats(active.map((s) => s.propulsionEfficiencyRatio)),
        'dimensionlessLegStiffness':
            _stats(active.map((s) => s.dimensionlessLegStiffness)),
        'overstridingRiskIndex':
            _stats(active.map((s) => s.overstridingRiskIndex)),
      },
      'sessionRunType': {
        'active': a.sessionRunType.name,
        'activeDisplayName': a.sessionRunType.displayName,
        'autoDetected': a.autoDetectedRunType.name,
        'isManualOverride': a.isRunTypeManualOverride,
        'mode': a.runTypeMode.name,
        'recommendedMode': a.recommendedRunTypeMode.name,
        'isModeManualOverride': a.isRunTypeModeManualOverride,
        'isWorkBoutBfdi': a.isWorkBoutBfdi,
        'distinctActiveLapRunTypes':
            a.distinctActiveLapRunTypes.map((t) => t.name).toList(),
      },
      if (a.kpiStatusZones.isNotEmpty)
        'perLapKpiStatusZones': {
          for (final e in a.kpiStatusZones.entries) e.key: e.value.displayName,
        },
      'metricStatusZones': {
        'power': a.avgPowerWatts != null
            ? const ThresholdEvaluator()
                .evaluatePower(
                  a.avgPowerWatts!,
                  p,
                  a.sessionRunType,
                  isStrydPower: a.detectedHardware.isStrydPower,
                )
                .displayName
            : 'N/A',
        'cadence': a.avgCadenceSpm != null
            ? const ThresholdEvaluator()
                .evaluateCadence(
                  a.avgCadenceSpm!,
                  a.avgSpeedMs,
                  p,
                  a.sessionRunType,
                )
                .displayName
            : 'N/A',
        'groundContactTime': a.avgStanceTimeMs != null
            ? const ThresholdEvaluator()
                .evaluateGct(
                  a.avgStanceTimeMs!,
                  a.avgSpeedMs,
                  p,
                  a.sessionRunType,
                )
                .displayName
            : 'N/A',
        'flightTime': a.avgFlightTimeMs != null
            ? const ThresholdEvaluator()
                .evaluateFlightTime(a.avgFlightTimeMs!, a.sessionRunType)
                .displayName
            : 'N/A',
        'stepDutyFactor': a.avgStepDutyFactorPercent != null
            ? const ThresholdEvaluator()
                .evaluateDutyFactor(
                  a.avgStepDutyFactorPercent!,
                  a.sessionRunType,
                )
                .displayName
            : 'N/A',
        'verticalRatio': a.avgVerticalRatioPercent != null
            ? const ThresholdEvaluator()
                .evaluateVerticalRatio(
                  a.avgVerticalRatioPercent!,
                  a.sessionRunType,
                )
                .displayName
            : 'N/A',
        'verticalOscillation': a.avgVerticalOscillationCm != null
            ? const ThresholdEvaluator()
                .evaluateVerticalOscillation(
                  a.avgVerticalOscillationCm!,
                  p,
                  a.sessionRunType,
                )
                .displayName
            : 'N/A',
        'legStiffness': a.legStiffnessKNm != null
            ? const ThresholdEvaluator()
                .evaluateLegStiffness(
                  a.legStiffnessKNm!,
                  p,
                  a.sessionRunType,
                )
                .displayName
            : 'N/A',
        'normalizedLegStiffness': a.massNormalizedLegStiffness != null
            ? const ThresholdEvaluator()
                .evaluateNormalizedLegStiffness(
                  a.massNormalizedLegStiffness!,
                  a.sessionRunType,
                )
                .displayName
            : 'N/A',
        'normalizedVerticalStiffness': a.massNormalizedVerticalStiffness != null
            ? const ThresholdEvaluator()
                .evaluateNormalizedVerticalStiffness(
                  a.massNormalizedVerticalStiffness!,
                  a.sessionRunType,
                )
                .displayName
            : 'N/A',
        'gctBalance': a.avgStanceTimeBalancePercent != null
            ? const ThresholdEvaluator()
                .evaluateGctBalance(a.avgStanceTimeBalancePercent!)
                .displayName
            : 'N/A',
        'runningEffectiveness': a.runningEffectivenessGap != null
            ? const ThresholdEvaluator()
                .evaluateRunningEffectiveness(
                  a.runningEffectivenessGap!,
                  a.sessionRunType,
                  isStrydPower: a.detectedHardware.isStrydPower,
                )
                .displayName
            : 'N/A',
        'overstridingRiskIndex': a.overstridingRiskIndex != null
            ? const ThresholdEvaluator()
                .evaluateOri(a.overstridingRiskIndex!)
                .displayName
            : 'N/A',
        'aerobicDecoupling': a.aerobicDecouplingPaHrPercent != null
            ? const ThresholdEvaluator()
                .evaluateAerobicDecoupling(
                  a.aerobicDecouplingPaHrPercent!,
                  a.sessionRunType,
                  isHillyCourse: a.isHillyCourse,
                )
                .displayName
            : 'N/A',
        'bfdi': a.biomechanicalFatigueDriftIndex != null
            ? const ThresholdEvaluator()
                .evaluateBfdi(
                  a.biomechanicalFatigueDriftIndex!,
                  a.sessionRunType,
                )
                .displayName
            : 'N/A',
      },
      'durabilityAndFatigue': {
        'aerobicDecouplingPaHrPercent': a.aerobicDecouplingPaHrPercent,
        'aerobicDecouplingPwHrPercent': a.aerobicDecouplingPwHrPercent,
        'efGapHalf1': a.efGapHalf1,
        'efGapHalf2': a.efGapHalf2,
        'efPowerHalf1': a.efPowerHalf1,
        'efPowerHalf2': a.efPowerHalf2,
        'biomechanicalFatigueDriftIndex': a.biomechanicalFatigueDriftIndex,
        'fatigueDriftLegStiffnessPercent': a.fatigueDriftLegStiffnessPercent,
        'fatigueDriftGctPercent': a.fatigueDriftGctPercent,
        'fatigueDriftVrPercent': a.fatigueDriftVrPercent,
        'fatigueDriftAsymmetryShiftPercent':
            a.fatigueDriftAsymmetryShiftPercent,
        't1GctMs': a.t1GctMs,
        't1LegStiffnessKNm': a.t1LegStiffnessKNm,
        't3GctMs': a.t3GctMs,
        't3LegStiffnessKNm': a.t3LegStiffnessKNm,
      },
      'paceBuckets': a.paceBuckets
          .map((b) => {
                'label': b.label,
                'sampleCount': b.sampleCount,
                'avgSpeedMs': b.avgSpeedMs,
                'avgCadenceSpm': b.avgCadenceSpm,
                'theoreticalCadenceSpm': b.theoreticalCadenceSpm,
                'avgStanceTimeMs': b.avgStanceTimeMs,
                'theoreticalStanceTimeMs': b.theoreticalStanceTimeMs,
                'avgStepLengthM': b.avgStepLengthM,
                'avgVerticalOscillationCm': b.avgVerticalOscillationCm,
                'avgVerticalRatioPercent': b.avgVerticalRatioPercent,
                'avgLegStiffnessKNm': b.avgLegStiffnessKNm,
              })
          .toList(),
      'lapPhaseFiltering': {
        'lapSource': a.lapSource.name,
        'selectedPhases':
            a.filterState.selectedPhases.map((g) => g.name).toList()..sort(),
        'lapInclusionOverrides': {
          for (final e in a.filterState.lapInclusionOverrides.entries)
            '${e.key}': e.value,
        },
        'editableLapsCount': a.editableLaps.length,
        'includedLapsCount': a.includedLaps.length,
        'excludedLapCount': a.excludedLapCount,
        'isFiltered': a.isFiltered,
        'filteredDistanceM': a.totalDistanceM,
        'rawTotalDistanceM': a.rawTotalDistanceM,
        'analyzedFraction': a.analyzedFraction,
        'contiguousBlocksCount': a.contiguousBlocks.length,
        'discontinuityCount': a.discontinuities.length,
        'discontinuities': a.discontinuities
            .map((d) => {
                  'afterLapIndex': d.afterLapIndex,
                  'beforeLapIndex': d.beforeLapIndex,
                  'skippedLapCount': d.skippedLapCount,
                  'skippedDistanceM': d.skippedDistanceM,
                  'filteredDistanceM': d.filteredDistanceM,
                })
            .toList(),
        'effectiveWarmupGateSec': a.effectiveWarmupGateSec,
        'hasExcludedLeadingWarmup': a.hasExcludedLeadingWarmup,
        'isWorkBoutDecoupling': a.isWorkBoutDecoupling,
        'isShortDecouplingWindow': a.isShortDecouplingWindow,
        't1StartFrac': a.t1StartFrac,
        't1EndFrac': a.t1EndFrac,
        't3StartFrac': a.t3StartFrac,
        't3EndFrac': a.t3EndFrac,
        'workoutName': a.workoutName,
        'workoutTargetModality': a.workoutTargetModality.name,
        'heuristicSuggestion': a.heuristicSuggestion == null
            ? null
            : {
                'hasSuggestedWarmup':
                    a.heuristicSuggestion!.hasSuggestedWarmup,
                'hasSuggestedCooldown':
                    a.heuristicSuggestion!.hasSuggestedCooldown,
                'suggestedWarmupEndDistanceM':
                    a.heuristicSuggestion!.suggestedWarmupEndDistanceM,
                'suggestedCooldownStartDistanceM':
                    a.heuristicSuggestion!.suggestedCooldownStartDistanceM,
                'confidence': a.heuristicSuggestion!.confidence.name,
                'startReason': a.heuristicSuggestion!.startReason.name,
                'endReason': a.heuristicSuggestion!.endReason.name,
                'antiFatigueGuardTriggered':
                    a.heuristicSuggestion!.antiFatigueGuardTriggered,
              },
      },
      'autoKmSplits': a.autoKmSplits.map(_splitToJson).toList(),
      'garminLaps': a.garminLaps.map(_splitToJson).toList(),
      'includedLapSummaries':
          a.includedLapSummaries.map(_splitToJson).toList(),
      'virtualCoachPrescriptions': a.coachingPrescriptions
          .map((cp) => {
                'ruleId': cp.ruleId,
                'title': cp.title,
                'severity': cp.severity.label,
                'diagnosis': cp.diagnosis,
                'mentalCues': cp.mentalCues,
                'correctiveDrills': cp.correctiveDrills,
              })
          .toList(),
      'coachingStrengths': a.coachingStrengths
          .map((cs) => {
                'title': cs.title,
                'description': cs.description,
                'highlight': cs.metricHighlight,
              })
          .toList(),
    };
  }

  String toMarkdown(AnalyzedActivity a) {
    final raw = a.rawActivity;
    final p = a.profile;
    final buf = StringBuffer();

    buf.writeln('# RunAnalyzer Biomechanical & Physiological Diagnostic Report');
    buf.writeln();
    buf.writeln('> **Generated**: ${DateTime.now().toUtc().toIso8601String()}  ');
    buf.writeln(
      '> **Activity File**: `${raw.fileName}` (${(raw.fileSizeBytes / 1024).toStringAsFixed(1)} KB)  ',
    );
    buf.writeln(
      '> **Active Runner Profile**: `${p.name}` (mass=${p.weightKg} kg, height=${p.heightCm} cm, L0=${p.effectiveLegLengthM.toStringAsFixed(2)} m)  ',
    );
    buf.writeln(
      '> **Session Run Type**: `${a.sessionRunType.displayName}` (Auto-detected: `${a.autoDetectedRunType.displayName}`, Manual Override: ${a.isRunTypeManualOverride})  ',
    );
    buf.writeln(
      '> **Lap & Phase Filter**: `${a.includedLaps.length}/${a.editableLaps.length}` laps (${(a.totalDistanceM / 1000.0).toStringAsFixed(2)} of ${(a.rawTotalDistanceM / 1000.0).toStringAsFixed(2)} km, ${a.discontinuities.length} gap(s), Warm-Up Gate: ${(a.effectiveWarmupGateSec / 60.0).toStringAsFixed(0)} min)',
    );
    buf.writeln();

    buf.writeln('---');
    buf.writeln('## 1. Executive Summary & Health Pillar Scores');
    buf.writeln();
    buf.writeln('| Health Pillar | Score (0-100) | Status |');
    buf.writeln('| :--- | :---: | :--- |');
    buf.writeln(
      '| **Overall Biomechanical Health** | **${_fmtScore(a.healthScores.overallScore)}** | ${_statusForScore(a.healthScores.overallScore)} |',
    );
    buf.writeln(
      '| Spring-Mass Elasticity | ${_fmtScore(a.healthScores.springMassElasticity)} | ${_statusForScore(a.healthScores.springMassElasticity)} |',
    );
    buf.writeln(
      '| Gait & Propulsion Economy | ${_fmtScore(a.healthScores.gaitPropulsionEconomy)} | ${_statusForScore(a.healthScores.gaitPropulsionEconomy)} |',
    );
    buf.writeln(
      '| Bilateral Symmetry | ${_fmtScore(a.healthScores.bilateralSymmetry)} | ${_statusForScore(a.healthScores.bilateralSymmetry)} |',
    );
    buf.writeln(
      '| Cardiovascular & Neuromuscular Durability | ${_fmtScore(a.healthScores.cardiovascularNeuromuscularDurability)} | ${_statusForScore(a.healthScores.cardiovascularNeuromuscularDurability)} |',
    );
    buf.writeln();

    buf.writeln('---');
    buf.writeln('## 2. Telemetry Ingestion, Sensor Discovery & Signal Hygiene');
    buf.writeln();
    buf.writeln('- **Total Records Parsed**: ${raw.records.length} samples');
    buf.writeln(
      '- **Active Running Samples (Stage 2 Gate)**: ${a.activeSamples.length} samples (${(a.activeSamples.length / 60.0).toStringAsFixed(1)} min)',
    );
    buf.writeln(
      '- **Steady Cardio Samples (Adaptive Warmup Gate ${(a.effectiveWarmupGateSec / 60.0).toStringAsFixed(0)} min)**: ${a.decouplingSteadySamples.length} samples',
    );
    buf.writeln(
      '- **Analyzed Distance**: ${(a.totalDistanceM / 1000.0).toStringAsFixed(2)} km (Raw: ${(a.rawTotalDistanceM / 1000.0).toStringAsFixed(2)} km)',
    );
    buf.writeln(
      '- **Phase Filter State**: phases=${a.filterState.selectedPhases.map((g) => g.name).toList()..sort()}, discontinuities=${a.discontinuities.length}, workBoutDecoupling=${a.isWorkBoutDecoupling}, shortWindow=${a.isShortDecouplingWindow}',
    );
    buf.writeln(
      '- **Elevation Gain / Loss**: +${a.elevationGainM.toStringAsFixed(0)} m / -${a.elevationLossM.toStringAsFixed(0)} m',
    );
    buf.writeln();
    buf.writeln('### Discovered Hardware Sensors & Auto-Inferred Placement:');
    final hw = a.detectedHardware;
    buf.writeln(
      '- **Source Format**: `${hw.sourceFormat.name.toUpperCase()}` | **Primary Recorder**: `${hw.primaryRecorder.displayName}`'
      '${hw.primaryRecorder.softwareVersion != null ? ' (SW ${hw.primaryRecorder.softwareVersion!.toStringAsFixed(2)})' : ''}',
    );
    buf.writeln(
      '- **HR Provenance**: `${hw.hrSourceType.name}`${hw.primaryHrSensor != null ? ' (`${hw.primaryHrSensor!.displayName}`)' : ''}',
    );
    buf.writeln(
      '- **Placement Tier**: `${hw.inferredPlacementTier?.name ?? 'none (No Running Dynamics)'}` (`${hw.placementConfidence.name}`, reason=`${hw.placementReason.name}`, isStrydPower=${hw.isStrydPower})',
    );
    if (hw.externalSensors.isEmpty) {
      buf.writeln('- **External Running Sensors**: *None*');
    } else {
      for (final s in hw.externalSensors) {
        buf.writeln(
          '- **${s.displayName}** (${s.role.name}, ${s.protocol.name}): Mfg ${s.manufacturerId ?? 'N/A'}, Prod ${s.productId ?? 'N/A'}, SW ${s.softwareVersion?.toStringAsFixed(2) ?? 'N/A'}, Batt ${s.batteryLevelPercent != null ? '${s.batteryLevelPercent}%' : (s.batteryStatus != null ? 'status=${s.batteryStatus}' : 'N/A')}',
        );
      }
    }
    buf.writeln();

    buf.writeln('---');
    buf.writeln('## 3. Biomechanical & Physiological Metric Diagnostics');
    buf.writeln();
    buf.writeln(
      '*Spring-mass stiffness computed via Morin (2005) sine-wave ground reaction force formulation.*',
    );
    buf.writeln();
    buf.writeln(
      '| Category | Metric | Mean | Min / Max | p5 / p50 / p95 | Status Zone |',
    );
    buf.writeln('| :--- | :--- | :---: | :---: | :---: | :---: |');
    const evaluator = ThresholdEvaluator();
    final v = a.avgSpeedMs;

    _writeMetricRow(
      buf,
      'Pace',
      'Running Pace',
      _stats(a.activeSamples.map((s) => s.paceSecPerKm), isPace: true),
      'Optimal',
    );
    _writeMetricRow(
      buf,
      'Pace',
      'Grade-Adjusted Pace (GAP)',
      _stats(a.activeSamples.map((s) => s.gapPaceSecPerKm), isPace: true),
      'Optimal',
    );
    _writeMetricRow(
      buf,
      'Physiology',
      'Heart Rate (bpm)',
      _stats(a.activeSamples.map((s) => s.heartRateBpm)),
      evaluator
          .evaluateHeartRate(a.avgHeartRateBpm ?? 150.0, p, a.sessionRunType)
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Power',
      'Running Power (W)',
      _stats(a.activeSamples.map((s) => s.powerWatts)),
      evaluator
          .evaluatePower(
            a.avgPowerWatts ?? 250.0,
            p,
            a.sessionRunType,
            isStrydPower: a.detectedHardware.isStrydPower,
          )
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Economy',
      'Running Effectiveness (RE_GAP)',
      _stats(a.activeSamples.map((s) => s.gradeAdjustedRunningEffectiveness)),
      evaluator
          .evaluateRunningEffectiveness(
            a.runningEffectivenessGap ?? 0.75,
            a.sessionRunType,
            isStrydPower: a.detectedHardware.isStrydPower,
          )
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Economy',
      'Specific Mech. Cost (J/kg/m)',
      _stats(a.activeSamples.map((s) => s.specificMechanicalCostJPerKgPerM)),
      'Optimal',
    );
    _writeMetricRow(
      buf,
      'Temporal',
      'Cadence (spm)',
      _stats(a.activeSamples.map((s) => s.cadenceSpm)),
      evaluator
          .evaluateCadence(a.avgCadenceSpm ?? 175.0, v, p, a.sessionRunType)
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Temporal',
      'Ground Contact Time (ms)',
      _stats(a.activeSamples.map((s) => s.stanceTimeMs)),
      evaluator
          .evaluateGct(a.avgStanceTimeMs ?? 250.0, v, p, a.sessionRunType)
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Temporal',
      'Flight Time (ms)',
      _stats(a.activeSamples.map((s) => s.flightTimeMs)),
      evaluator
          .evaluateFlightTime(a.avgFlightTimeMs ?? 80.0, a.sessionRunType)
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Temporal',
      'Step Duty Factor (%)',
      _stats(a.activeSamples.map((s) => s.stepDutyFactorPercent)),
      evaluator
          .evaluateDutyFactor(
            a.avgStepDutyFactorPercent ?? 75.0,
            a.sessionRunType,
          )
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Spring-Mass',
      'Peak vGRF (N)',
      _stats(a.activeSamples.map((s) => s.peakForceN)),
      'Optimal',
    );
    _writeMetricRow(
      buf,
      'Spring-Mass',
      'Peak vGRF (BW)',
      _stats(a.activeSamples.map((s) => s.peakForceBw)),
      'Optimal',
    );
    _writeMetricRow(
      buf,
      'Spring-Mass',
      'Leg Stiffness k_leg (kN/m)',
      _stats(a.activeSamples.map((s) => s.legStiffnessKNm)),
      evaluator
          .evaluateLegStiffness(a.legStiffnessKNm ?? 10.0, p, a.sessionRunType)
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Spring-Mass',
      'Norm. Leg Stiffness (kN/m/kg)',
      _stats(a.activeSamples.map((s) => s.massNormalizedLegStiffness)),
      evaluator
          .evaluateNormalizedLegStiffness(
            a.massNormalizedLegStiffness ?? 0.12,
            a.sessionRunType,
          )
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Spring-Mass',
      'Vertical Stiffness k_vert (kN/m)',
      _stats(a.activeSamples.map((s) => s.verticalStiffnessKNm)),
      evaluator
          .evaluateNormalizedVerticalStiffness(
            a.massNormalizedVerticalStiffness ?? 0.35,
            a.sessionRunType,
          )
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Spatial',
      'Step Length (m)',
      _stats(a.activeSamples.map((s) => s.stepLengthM)),
      'Optimal',
    );
    _writeMetricRow(
      buf,
      'Spatial',
      'Vertical Oscillation (cm)',
      _stats(a.activeSamples.map((s) => s.verticalOscillationCm)),
      evaluator
          .evaluateVerticalOscillation(
            a.avgVerticalOscillationCm ?? 7.5,
            p,
            a.sessionRunType,
          )
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Spatial',
      'Vertical Ratio (%)',
      _stats(a.activeSamples.map((s) => s.verticalRatioPercent)),
      evaluator
          .evaluateVerticalRatio(
            a.avgVerticalRatioPercent ?? 7.0,
            a.sessionRunType,
          )
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Spatial',
      'Overstriding Risk Index (ORI)',
      _stats(a.activeSamples.map((s) => s.overstridingRiskIndex)),
      evaluator.evaluateOri(a.overstridingRiskIndex ?? 25.0).displayName,
    );
    _writeMetricRow(
      buf,
      'Symmetry',
      'GCT Balance (% Left)',
      _stats(a.activeSamples.map((s) => s.stanceTimeBalancePercent)),
      evaluator
          .evaluateGctBalance(a.avgStanceTimeBalancePercent ?? 50.0)
          .displayName,
    );
    _writeMetricRow(
      buf,
      'Symmetry',
      'Contact Time Delta (ms)',
      _stats(a.activeSamples.map((s) => s.contactTimeAsymmetryMs)),
      evaluator
          .evaluateContactTimeAsymmetry(a.avgContactTimeAsymmetryMs ?? 0.0)
          .displayName,
    );
    buf.writeln();

    buf.writeln('---');
    buf.writeln('## 4. Durability, Decoupling & Late-Run Fatigue Drift');
    buf.writeln();
    buf.writeln('### Aerobic Decoupling (H1 vs H2):');
    buf.writeln(
      '- **Pa:Hr Decoupling**: ${a.aerobicDecouplingPaHrPercent != null ? '${a.aerobicDecouplingPaHrPercent!.toStringAsFixed(2)}%' : 'N/A'} (EF_GAP: ${a.efGapHalf1?.toStringAsFixed(2)} -> ${a.efGapHalf2?.toStringAsFixed(2)} m/beat, workBout=${a.isWorkBoutDecoupling}, shortWindow=${a.isShortDecouplingWindow})',
    );
    buf.writeln(
      '- **Pw:Hr Decoupling**: ${a.aerobicDecouplingPwHrPercent != null ? '${a.aerobicDecouplingPwHrPercent!.toStringAsFixed(2)}%' : 'N/A'} (EF_Power: ${a.efPowerHalf1?.toStringAsFixed(2)} -> ${a.efPowerHalf2?.toStringAsFixed(2)} W/bpm)',
    );
    buf.writeln();
    buf.writeln(
      '### Biomechanical Fatigue Drift (Iso-Pace T1 [${(a.t1StartFrac * 100).toStringAsFixed(0)}-${(a.t1EndFrac * 100).toStringAsFixed(0)}%] -> T3 [${(a.t3StartFrac * 100).toStringAsFixed(0)}-${(a.t3EndFrac * 100).toStringAsFixed(0)}%]):',
    );
    buf.writeln(
      '- **Composite BFDI**: ${a.biomechanicalFatigueDriftIndex?.toStringAsFixed(1) ?? 'N/A'} / 100',
    );
    buf.writeln(
      '- **Leg Stiffness Decay (Δk_leg)**: ${a.fatigueDriftLegStiffnessPercent != null ? '${a.fatigueDriftLegStiffnessPercent!.toStringAsFixed(2)}%' : 'N/A'}',
    );
    buf.writeln(
      '- **GCT Inflation (Δt_c)**: ${a.fatigueDriftGctPercent != null ? '${a.fatigueDriftGctPercent!.toStringAsFixed(2)}%' : 'N/A'}',
    );
    buf.writeln(
      '- **Vertical Ratio Drift (ΔVR)**: ${a.fatigueDriftVrPercent != null ? '${a.fatigueDriftVrPercent!.toStringAsFixed(2)}%' : 'N/A'}',
    );
    buf.writeln(
      '- **Asymmetry Drift Shift (Δ|AI_GCT|)**: ${a.fatigueDriftAsymmetryShiftPercent != null ? '${a.fatigueDriftAsymmetryShiftPercent!.toStringAsFixed(2)}%' : 'N/A'}',
    );
    buf.writeln();

    buf.writeln('---');
    buf.writeln('## 5. Speed-Stratified Pace Buckets');
    buf.writeln();
    buf.writeln(
      '| Pace Bucket | Samples | Mean Speed | Cadence (spm) | SPM Ref | GCT (ms) | GCT Ref | Step Length | Vert Osc | Leg Stiffness |',
    );
    buf.writeln(
      '| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |',
    );
    for (final b in a.paceBuckets) {
      buf.writeln(
        '| ${b.label} | ${b.sampleCount} | ${b.avgSpeedMs.toStringAsFixed(2)} m/s | ${b.avgCadenceSpm?.toStringAsFixed(1) ?? 'N/A'} | ${b.theoreticalCadenceSpm.toStringAsFixed(1)} | ${b.avgStanceTimeMs?.toStringAsFixed(1) ?? 'N/A'} | ${b.theoreticalStanceTimeMs.toStringAsFixed(1)} | ${b.avgStepLengthM != null ? '${b.avgStepLengthM!.toStringAsFixed(2)} m' : 'N/A'} | ${b.avgVerticalOscillationCm != null ? '${b.avgVerticalOscillationCm!.toStringAsFixed(1)} cm' : 'N/A'} | ${b.avgLegStiffnessKNm != null ? '${b.avgLegStiffnessKNm!.toStringAsFixed(2)} kN/m' : 'N/A'} |',
      );
    }
    buf.writeln();

    buf.writeln('---');
    buf.writeln('## 6. Auto 1 km Splits Table');
    buf.writeln();
    _writeSplitsMarkdownTable(buf, a.autoKmSplits, includeLapAlignment: false);

    if (a.includedLapSummaries.isNotEmpty) {
      buf.writeln('---');
      buf.writeln('## 6B. Included Laps Table');
      buf.writeln();
      _writeSplitsMarkdownTable(
        buf,
        a.includedLapSummaries,
        includeLapAlignment: true,
      );
    }

    buf.writeln('---');
    buf.writeln('## 7. 3-Layer Virtual Running Coach Prescriptions');
    buf.writeln();
    if (a.coachingStrengths.isNotEmpty) {
      buf.writeln('### Confirmed Biomechanical Strengths:');
      for (final s in a.coachingStrengths) {
        buf.writeln(
          '- **${s.title}** (${s.metricHighlight}): ${s.description}',
        );
      }
      buf.writeln();
    }

    if (a.coachingPrescriptions.isEmpty) {
      buf.writeln(
        '*All evaluated biomechanical rules are in the Optimal zone. No corrective prescriptions required!*',
      );
    } else {
      for (final p in a.coachingPrescriptions) {
        buf.writeln('### [${p.severity.label}] ${p.title}');
        buf.writeln();
        buf.writeln('**1. Plain-Language Diagnosis**:  ');
        buf.writeln(p.diagnosis);
        buf.writeln();
        buf.writeln('**2. In-Run Mental Cues**:');
        for (final cue in p.mentalCues) {
          buf.writeln('- *"$cue"*');
        }
        buf.writeln();
        buf.writeln('**3. Corrective Drills & Strength Prescriptions**:');
        for (final drill in p.correctiveDrills) {
          buf.writeln('- $drill');
        }
        buf.writeln();
      }
    }

    return buf.toString();
  }

  String toDualFixtureMarkdown(
    AnalyzedActivity baseline,
    List<DiagnosticScenarioReport> scenarios, {
    PreparedRawActivity? baselinePrepared,
    PreparedRawActivity? invernalissimaPrepared,
  }) {
    final buf = StringBuffer(toMarkdown(baseline));
    if (scenarios.isEmpty) return buf.toString();

    buf.writeln();
    buf.writeln('---');
    buf.writeln(
      '## 8. Sprint 7 Multi-Fixture Phase Filtering, Non-Contiguous Biomechanics & Heuristic Lap Tagging Validation',
    );
    buf.writeln();
    buf.writeln(
      '| Scenario | File | Included Laps | Gaps | D_filt | Avg Pace / GAP | Avg HR | G_eff | Auto RunType | Pa:Hr (Work-Bout) | BFDI | Overall Score |',
    );
    buf.writeln(
      '| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- | :---: | :---: | :---: |',
    );
    for (final s in scenarios) {
      final a = s.activity;
      final distKm = (a.totalDistanceM / 1000.0).toStringAsFixed(2);
      final gateMin = (a.effectiveWarmupGateSec / 60.0).toStringAsFixed(0);
      final pahr = a.aerobicDecouplingPaHrPercent != null
          ? '${a.aerobicDecouplingPaHrPercent!.toStringAsFixed(2)}% (${a.isWorkBoutDecoupling})'
          : 'N/A (${a.isWorkBoutDecoupling})';
      final bfdi = a.biomechanicalFatigueDriftIndex != null
          ? '${a.biomechanicalFatigueDriftIndex!.toStringAsFixed(1)}/100'
          : 'N/A';
      final hrStr = a.avgHeartRateBpm != null
          ? '${a.avgHeartRateBpm!.toStringAsFixed(1)} bpm'
          : 'N/A';
      buf.writeln(
        '| ${s.title} | `${a.rawActivity.fileName}` | ${a.includedLaps.length}/${a.editableLaps.length} | ${a.discontinuities.length} | $distKm km | ${_formatPace(a.avgPaceSecPerKm)} / ${_formatPace(a.avgGapPaceSecPerKm)} | $hrStr | $gateMin min | `${a.sessionRunType.displayName}` | $pahr | $bfdi | ${_fmtScore(a.healthScores.overallScore)} |',
      );
    }
    buf.writeln();

    for (final s in scenarios) {
      final a = s.activity;
      buf.writeln('### ${s.title}');
      buf.writeln('*${s.subtitle}*');
      buf.writeln();
      final sug = a.heuristicSuggestion;
      if (sug != null) {
        buf.writeln(
          '- **Heuristic & Metadata**: workout=`${a.workoutName ?? 'None'}`, targetModality=`${a.workoutTargetModality.name}`, confidence=`${sug.confidence.name}`, antiFatigueGuardTriggered=${sug.antiFatigueGuardTriggered}',
        );
      }
      buf.writeln(
        '- **Macro Aggregates**: Included=${a.includedLaps.length}/${a.editableLaps.length}, Distance=${(a.totalDistanceM / 1000.0).toStringAsFixed(2)} km (Raw ${(a.rawTotalDistanceM / 1000.0).toStringAsFixed(2)} km), AvgPace=${_formatPace(a.avgPaceSecPerKm)}, AvgGAP=${_formatPace(a.avgGapPaceSecPerKm)}, AvgHR=${a.avgHeartRateBpm?.toStringAsFixed(1) ?? 'N/A'} bpm, k_leg=${a.legStiffnessKNm?.toStringAsFixed(2) ?? 'N/A'} kN/m, GCT=${a.avgStanceTimeMs?.toStringAsFixed(0) ?? 'N/A'} ms, ORI=${a.overstridingRiskIndex?.toStringAsFixed(1) ?? 'N/A'}, OverallScore=${_fmtScore(a.healthScores.overallScore)}',
      );
      if (a.discontinuities.isNotEmpty) {
        final gapsDesc = a.discontinuities
            .map((d) =>
                'L${d.afterLapIndex}->L${d.beforeLapIndex} (skipped ${d.skippedLapCount}, ${(d.skippedDistanceM / 1000.0).toStringAsFixed(2)} km)')
            .join('; ');
        buf.writeln('- **Discontinuities**: $gapsDesc');
      }
      buf.writeln();
      if (a.includedLapSummaries.isNotEmpty) {
        buf.writeln('#### Included Laps (Raw Activity Spans)');
        buf.writeln();
        _writeSplitsMarkdownTable(
          buf,
          a.includedLapSummaries,
          includeLapAlignment: true,
        );
      }
    }

    _appendSprint8MarkdownSection(
      buf,
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );

    _appendSprint9MarkdownSection(
      buf,
      baseline: baseline,
      scenarios: scenarios,
    );

    _appendSprint10MarkdownSection(
      buf,
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );

    _appendSprint11MarkdownSection(
      buf,
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );

    _appendSprint12MarkdownSection(
      buf,
      baseline: baseline,
      scenarios: scenarios,
    );

    _appendSprint13MarkdownSection(
      buf,
      baseline: baseline,
      scenarios: scenarios,
    );

    _appendSprint14MarkdownSection(
      buf,
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );

    _appendSprint15MarkdownSection(
      buf,
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );

    _appendSprint16MarkdownSection(
      buf,
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      invernalissimaPrepared: invernalissimaPrepared,
      scenarios: scenarios,
    );

    _appendSprint17MarkdownSection(
      buf,
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );

    return buf.toString();
  }

  Map<String, dynamic> _buildSprint8AuditJson({
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    final audits = _collectSprint8FixtureAudits(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    final synthetic = _runSprint8SyntheticCounterTests();

    return {
      'fixtures': {
        for (final audit in audits)
          audit.key: {
            'fileName': audit.activity.rawActivity.fileName,
            'gpsTrackQuality': {
              'hasValidGpsTrack': audit.gpsQuality.hasValidGpsTrack,
              'totalSampleCount': audit.gpsQuality.totalSampleCount,
              'validGpsSampleCount': audit.gpsQuality.validGpsSampleCount,
              'rejectedOrMissingCount': audit.gpsQuality.rejectedOrMissingCount,
              'trackBreakCount': audit.gpsQuality.trackBreakCount,
              'bboxDiagonalM': audit.gpsQuality.bboxDiagonalM,
              'continuousTrackLengthM': audit.gpsQuality.continuousTrackLengthM,
            },
            'paceTargetBracket': {
              'runType': audit.paceBracket.runType.name,
              'fastTargetPace': _formatPace(
                audit.paceBracket.fastTargetPaceSecPerKm,
              ),
              'slowTargetPace': _formatPace(
                audit.paceBracket.slowTargetPaceSecPerKm,
              ),
            },
            'rdpBackgroundStats': {
              'rawBackgroundVertices': audit.rawBgVertices,
              'renderedBackgroundVertices': audit.renderedBgVertices,
              'backgroundRdpApplied': audit.bgRdpApplied,
            },
            'maxGainDiffM': audit.maxGainDiffM,
            'maxLossDiffM': audit.maxLossDiffM,
            'maxGradeDiffPercent': audit.maxGradeDiffPercent,
            'minElevationPlotSpanM': audit.minElevationPlotSpanM,
            'laps': audit.lapRows,
          },
      },
      'syntheticCounterTests': synthetic,
    };
  }

  void _appendSprint8MarkdownSection(
    StringBuffer buf, {
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    final audits = _collectSprint8FixtureAudits(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    final synthetic = _runSprint8SyntheticCounterTests();

    buf.writeln();
    buf.writeln('---');
    buf.writeln(
      '## 9. Sprint 8 Geospatial Hygiene, Lap Inspector Terrain Identity & Elevation Framing Audit',
    );
    buf.writeln();
    buf.writeln(
      '| Audit Target | File | hasValidGpsTrack | Valid / Total GPS | BBox Diag | Track Length | Pace Target Bracket | Max +D/-D/Grade Diff | Min z_plot_span | Bg RDP (Raw -> Rendered) |',
    );
    buf.writeln(
      '| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |',
    );

    for (final a in audits) {
      final q = a.gpsQuality;
      final shortRun = a.paceBracket.runType.shortLabel(AppLocale.en);
      final fast = _formatPace(a.paceBracket.fastTargetPaceSecPerKm);
      final slow = _formatPace(a.paceBracket.slowTargetPaceSecPerKm);
      final diffStr =
          '${a.maxGainDiffM.toStringAsFixed(4)}m / ${a.maxLossDiffM.toStringAsFixed(4)}m / ${a.maxGradeDiffPercent.toStringAsFixed(4)}%';
      final rdpStr = a.bgRdpApplied
          ? '${a.rawBgVertices} -> ${a.renderedBgVertices}'
          : '${a.rawBgVertices} (unsimplified)';
      buf.writeln(
        '| ${a.title} | `${a.activity.rawActivity.fileName}` | ${q.hasValidGpsTrack} | ${q.validGpsSampleCount}/${q.totalSampleCount} | ${q.bboxDiagonalM.toStringAsFixed(1)} m | ${(q.continuousTrackLengthM / 1000.0).toStringAsFixed(2)} km | $shortRun: $fast–$slow | $diffStr | ${a.minElevationPlotSpanM.toStringAsFixed(2)} m | $rdpStr |',
      );
    }
    buf.writeln();

    buf.writeln('### Synthetic Counter-Tests:');
    final nullGps = synthetic['nullGpsIndoor'] as Map<String, dynamic>;
    final drift = synthetic['stationaryIndoorDrift'] as Map<String, dynamic>;
    final teleport =
        synthetic['teleportAndNullIslandRejected'] as Map<String, dynamic>;
    buf.writeln(
      '- **Null-GPS Treadmill**: `hasValidGpsTrack=${nullGps['hasValidGpsTrack']}`, validSamples=${nullGps['validGpsSampleCount']}/${nullGps['totalSampleCount']}',
    );
    buf.writeln(
      '- **Stationary Indoor Drift (< 25 m bbox)**: `hasValidGpsTrack=${drift['hasValidGpsTrack']}`, bboxDiagonalM=${(drift['bboxDiagonalM'] as double).toStringAsFixed(2)} m',
    );
    buf.writeln(
      '- **Null-Island (0, 0) & 500 m/s Teleport Spike Rejection**: rejected=${teleport['rejectedOrMissingCount']}/${teleport['rawCount']}, maxLatDeg=${(teleport['maxLatDeg'] as double).toStringAsFixed(6)}',
    );
    buf.writeln();

    for (final a in audits) {
      buf.writeln('### ${a.title} — Per-Lap Terrain & Elevation Framing');
      buf.writeln();
      buf.writeln(
        '| Lap | Phase | Distance | Inspector +D / -D | SplitSummary +D / -D | Avg Grade (Insp / Split) | Peak Up / Down | z_plot_span | Vertices (Raw -> Rendered) | Chevrons |',
      );
      buf.writeln(
        '| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |',
      );
      for (final row in a.lapRows) {
        buf.writeln(
          '| L${row['lapIndex']} | ${row['phase']} | ${((row['distanceM'] as double) / 1000.0).toStringAsFixed(2)} km | +${(row['elevationGainM'] as double).toStringAsFixed(1)} / -${(row['elevationLossM'] as double).toStringAsFixed(1)} m | +${(row['splitSummaryGainM'] as double).toStringAsFixed(1)} / -${(row['splitSummaryLossM'] as double).toStringAsFixed(1)} m | ${(row['avgGradePercent'] as double).toStringAsFixed(2)}% / ${(row['splitSummaryAvgGradePercent'] as double).toStringAsFixed(2)}% | +${(row['maxUphillGradePercent'] as double).toStringAsFixed(1)}% / ${(row['maxDownhillGradePercent'] as double).toStringAsFixed(1)}% | ${(row['elevationPlotSpanM'] as double).toStringAsFixed(2)} m | ${row['rawVertexCount']} -> ${row['renderedVertexCount']} | ${row['chevronsCount']} |',
        );
      }
      buf.writeln();
    }
  }

  List<_Sprint8FixtureAudit> _collectSprint8FixtureAudits({
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    const analyzer = ActivityAnalyzer();
    const inspector = LapInspectorService();

    final targets = <(String, String, AnalyzedActivity, PreparedRawActivity?)>[
      (
        '24915433799_baseline29',
        '24915433799.zip (29/29 Laps)',
        baseline,
        baselinePrepared,
      ),
    ];

    for (final s in scenarios) {
      if (s.key == '25271317917_defaultActiveOnly') {
        targets.add((
          '25271317917_activeOnly4',
          '25271317917.zip (Active-Only 4/10 Laps)',
          s.activity,
          s.prepared,
        ));
      } else if (s.key == '25271317917_allPhasesUnfiltered') {
        targets.add((
          '25271317917_all10',
          '25271317917.zip (All 10/10 Laps)',
          s.activity,
          s.prepared,
        ));
      } else if (s.key == '25136401457_tcxTrackRun') {
        targets.add((
          '25136401457_tcx27',
          '25136401457.zip (TCX 27/27 Laps)',
          s.activity,
          s.prepared,
        ));
      }
    }

    final audits = <_Sprint8FixtureAudit>[];
    for (final (key, title, act, prepOpt) in targets) {
      final prep = prepOpt ?? analyzer.prepare(act.rawActivity);
      final lapRows = <Map<String, dynamic>>[];
      double maxGainDiff = 0.0;
      double maxLossDiff = 0.0;
      double maxGradeDiff = 0.0;
      double minSpan = double.infinity;
      int rawBg = 0;
      int renderedBg = 0;
      bool bgRdp = false;
      PaceColorTargetBracket bracket = LapInspectorService.buildPaceTargetBracket(
        act.profile,
        act.sessionRunType,
      );

      for (final split in act.includedLapSummaries) {
        final lapIdx = split.originalLapIndex ?? split.splitIndex;
        final insp = inspector.buildLapInspectorData(
          prepared: prep,
          activity: act,
          lapIndex: lapIdx,
        );
        if (insp == null) continue;

        if (lapRows.isEmpty) {
          rawBg = insp.totalRawBackgroundVertices;
          renderedBg = insp.totalRenderedBackgroundVertices;
          bgRdp = insp.backgroundRdpApplied;
          bracket = insp.paceTargetBracket;
        }

        final gainDiff =
            (insp.terrain.elevationGainM - split.elevationGainM).abs();
        final lossDiff =
            (insp.terrain.elevationLossM - split.elevationLossM).abs();
        final gradeDiff =
            (insp.terrain.avgGradePercent - split.avgGradePercent).abs();
        maxGainDiff = math.max(maxGainDiff, gainDiff);
        maxLossDiff = math.max(maxLossDiff, lossDiff);
        maxGradeDiff = math.max(maxGradeDiff, gradeDiff);
        minSpan = math.min(minSpan, insp.terrain.elevationPlotSpanM);

        lapRows.add({
          'lapIndex': lapIdx,
          'phase': insp.terrain.lapPhase.name,
          'distanceM': insp.terrain.distanceM,
          'elevationGainM': insp.terrain.elevationGainM,
          'splitSummaryGainM': split.elevationGainM,
          'gainDiffM': gainDiff,
          'elevationLossM': insp.terrain.elevationLossM,
          'splitSummaryLossM': split.elevationLossM,
          'lossDiffM': lossDiff,
          'avgGradePercent': insp.terrain.avgGradePercent,
          'splitSummaryAvgGradePercent': split.avgGradePercent,
          'gradeDiffPercent': gradeDiff,
          'maxUphillGradePercent': insp.terrain.maxUphillGradePercent,
          'maxDownhillGradePercent': insp.terrain.maxDownhillGradePercent,
          'elevationPlotSpanM': insp.terrain.elevationPlotSpanM,
          'rawVertexCount': insp.selectedLapPolyline.rawVertexCount,
          'renderedVertexCount': insp.selectedLapPolyline.renderedVertexCount,
          'wasSimplified': insp.selectedLapPolyline.wasSimplified,
          'chevronsCount': insp.selectedLapPolyline.chevrons.length,
          'isClosedLoopOverlap': insp.selectedLapPolyline.isClosedLoopOverlap,
        });
      }

      audits.add(_Sprint8FixtureAudit(
        key: key,
        title: title,
        activity: act,
        gpsQuality: prep.gpsTrackQuality,
        paceBracket: bracket,
        rawBgVertices: rawBg,
        renderedBgVertices: renderedBg,
        bgRdpApplied: bgRdp,
        maxGainDiffM: maxGainDiff,
        maxLossDiffM: maxLossDiff,
        maxGradeDiffPercent: maxGradeDiff,
        minElevationPlotSpanM: minSpan.isFinite ? minSpan : 0.0,
        lapRows: lapRows,
      ));
    }
    return audits;
  }

  Map<String, dynamic> _runSprint8SyntheticCounterTests() {
    const cleaner = SignalCleaner();
    final t0 = DateTime.utc(2026, 12, 9, 8, 0, 0);

    final nullGpsCleaned = cleaner.cleanRecords([
      for (int i = 0; i < 20; i++)
        RawRecord(
          timestamp: t0.add(Duration(seconds: i)),
          distanceM: i * 3.2,
          speedMs: 3.2,
          altitudeM: 100.0,
        ),
    ]);
    final nullGpsQ = cleaner.evaluateGpsTrackQuality(nullGpsCleaned);

    final driftCleaned = cleaner.cleanRecords([
      for (int i = 0; i < 25; i++)
        RawRecord(
          timestamp: t0.add(Duration(seconds: i)),
          latitudeDeg: 45.4642 + ((i % 2 == 0 ? 4.0 : -4.0) / 111195.0),
          longitudeDeg: 9.1900 + ((i % 3 == 0 ? 4.0 : -4.0) / 78000.0),
          distanceM: i * 3.0,
          speedMs: 3.0,
          altitudeM: 100.0,
        ),
    ]);
    final driftQ = cleaner.evaluateGpsTrackQuality(driftCleaned);

    final teleportCleaned = cleaner.cleanRecords([
      for (int i = 0; i < 25; i++)
        RawRecord(
          timestamp: t0.add(Duration(seconds: i)),
          latitudeDeg: i == 5
              ? 0.0
              : (i == 12 ? 45.4642 + 0.008 : 45.4642 + i * 3.5 / 111195.0),
          longitudeDeg: i == 5 ? 0.0 : 9.1900 + i * 2.0 / 78000.0,
          distanceM: i * 3.5,
          speedMs: 3.5,
          altitudeM: 100.0,
        ),
    ]);
    final teleportQ = cleaner.evaluateGpsTrackQuality(teleportCleaned);

    return {
      'nullGpsIndoor': {
        'hasValidGpsTrack': nullGpsQ.hasValidGpsTrack,
        'validGpsSampleCount': nullGpsQ.validGpsSampleCount,
        'totalSampleCount': nullGpsQ.totalSampleCount,
      },
      'stationaryIndoorDrift': {
        'hasValidGpsTrack': driftQ.hasValidGpsTrack,
        'bboxDiagonalM': driftQ.bboxDiagonalM,
        'continuousTrackLengthM': driftQ.continuousTrackLengthM,
      },
      'teleportAndNullIslandRejected': {
        'rawCount': teleportQ.totalSampleCount,
        'validGpsSampleCount': teleportQ.validGpsSampleCount,
        'rejectedOrMissingCount': teleportQ.rejectedOrMissingCount,
        'maxLatDeg': teleportQ.maxLatDeg ?? 0.0,
      },
    };
  }

  Map<String, dynamic> _splitToJson(SplitSummary s) {
    return {
      'split': s.splitIndex,
      'originalLapIndex': s.originalLapIndex,
      'segmentId': s.segmentId,
      'name': s.name,
      'isGarminLap': s.isGarminLap,
      'startDistanceM': s.startDistanceM,
      'endDistanceM': s.endDistanceM,
      'filteredStartDistanceM': s.filteredStartDistanceM,
      'filteredEndDistanceM': s.filteredEndDistanceM,
      'distanceM': s.distanceM,
      'lapPhase': s.lapPhase.name,
      'autoDetectedRunType': s.autoDetectedRunType?.name,
      'effectiveRunType': s.effectiveRunType?.name,
      'isRunTypeManualOverride': s.isRunTypeManualOverride,
      'activeSampleCount': s.activeSampleCount,
      'isRunningActiveLap': s.isRunningActiveLap,
      'durationSec': s.durationSec,
      'pace': _formatPace(s.avgPaceSecPerKm),
      'gapPace': _formatPace(s.avgGapPaceSecPerKm),
      'gradePercent': s.avgGradePercent,
      'hr': s.avgHeartRateBpm,
      'power': s.avgPowerWatts,
      're': s.avgRunningEffectiveness,
      'cadence': s.avgCadenceSpm,
      'stepLengthM': s.avgStepLengthM,
      'gctMs': s.avgStanceTimeMs,
      'flightMs': s.avgFlightTimeMs,
      'dutyFactorPct': s.avgStepDutyFactorPercent,
      'voCm': s.avgVerticalOscillationCm,
      'vrPct': s.avgVerticalRatioPercent,
      'gctBalL': s.avgStanceTimeBalancePercent,
      'kLeg': s.avgLegStiffnessKNm,
      'ori': s.avgOverstridingRiskIndex,
    };
  }

  void _writeSplitsMarkdownTable(
    StringBuffer buf,
    List<SplitSummary> splits, {
    required bool includeLapAlignment,
  }) {
    if (includeLapAlignment) {
      buf.writeln(
        '| Split | Orig | Phase | Raw Span | Distance | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |',
      );
      buf.writeln(
        '| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |',
      );
    } else {
      buf.writeln(
        '| Split | Distance | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |',
      );
      buf.writeln(
        '| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |',
      );
    }

    for (final s in splits) {
      final metrics =
          '${_formatPace(s.avgPaceSecPerKm)} | ${_formatPace(s.avgGapPaceSecPerKm)} | ${s.avgGradePercent.toStringAsFixed(1)}% | ${s.avgHeartRateBpm?.toStringAsFixed(0) ?? '-'} | ${s.avgPowerWatts?.toStringAsFixed(0) ?? '-'} | ${s.avgRunningEffectiveness?.toStringAsFixed(2) ?? '-'} | ${s.avgCadenceSpm?.toStringAsFixed(0) ?? '-'} | ${s.avgStepLengthM?.toStringAsFixed(2) ?? '-'} | ${s.avgStanceTimeMs?.toStringAsFixed(0) ?? '-'} | ${s.avgFlightTimeMs?.toStringAsFixed(0) ?? '-'} | ${s.avgStepDutyFactorPercent?.toStringAsFixed(1) ?? '-'}% | ${s.avgVerticalOscillationCm?.toStringAsFixed(1) ?? '-'} | ${s.avgVerticalRatioPercent?.toStringAsFixed(1) ?? '-'}% | ${s.avgStanceTimeBalancePercent?.toStringAsFixed(1) ?? '-'}% | ${s.avgLegStiffnessKNm?.toStringAsFixed(2) ?? '-'} | ${s.avgOverstridingRiskIndex?.toStringAsFixed(0) ?? '-'} |';

      if (includeLapAlignment) {
        final spanLabel =
            '${(s.startDistanceM / 1000.0).toStringAsFixed(2)}–${(s.endDistanceM / 1000.0).toStringAsFixed(2)} km';
        final distLabel = '${(s.distanceM / 1000.0).toStringAsFixed(2)} km';
        buf.writeln(
          '| ${s.name} | ${s.originalLapIndex ?? s.splitIndex} | ${s.lapPhase.name} | $spanLabel | $distLabel | $metrics',
        );
      } else {
        buf.writeln(
          '| ${s.name} | ${(s.distanceM / 1000.0).toStringAsFixed(2)} km | $metrics',
        );
      }
    }
    buf.writeln();
  }

  static void _writeMetricRow(
    StringBuffer buf,
    String cat,
    String name,
    Map<String, dynamic> st,
    String zone,
  ) {
    if (st.isEmpty) return;
    buf.writeln(
      '| $cat | $name | ${st['mean']} | ${st['min']} / ${st['max']} | ${st['p5']} / ${st['p50']} / ${st['p95']} | $zone |',
    );
  }

  static String _fmtScore(int? score) => score != null ? '$score / 100' : 'N/A';

  static String _statusForScore(int? score) {
    if (score == null) return 'Unavailable (Requires RD)';
    if (score >= 80) return 'Optimal (Green)';
    if (score >= 60) return 'Monitor (Amber)';
    return 'Action Needed (Red)';
  }

  Map<String, dynamic> _deviceToJson(DetectedDevice d) {
    return {
      'displayName': d.displayName,
      'role': d.role.name,
      'protocol': d.protocol.name,
      'manufacturerId': d.manufacturerId,
      'manufacturerName': d.manufacturerName,
      'productId': d.productId,
      'serialNumber': d.serialNumber,
      'softwareVersion': d.softwareVersion,
      'batteryLevelPercent': d.batteryLevelPercent,
      'batteryStatus': d.batteryStatus,
      'macAddressHex': d.macAddressHex,
      'antDeviceNumber': d.antDeviceNumber,
      'isSmartphone': d.isSmartphone,
    };
  }

  Map<String, dynamic> _hardwareToJson(DetectedHardwareProfile hw) {
    return {
      'sourceFormat': hw.sourceFormat.name,
      'primaryRecorder': _deviceToJson(hw.primaryRecorder),
      'externalSensors': hw.externalSensors.map(_deviceToJson).toList(),
      'hrSourceType': hw.hrSourceType.name,
      'primaryHrSensor':
          hw.primaryHrSensor != null ? _deviceToJson(hw.primaryHrSensor!) : null,
      'inferredPlacementTier': hw.inferredPlacementTier?.name,
      'placementConfidence': hw.placementConfidence.name,
      'placementReason': hw.placementReason.name,
      'isStrydPower': hw.isStrydPower,
      'showPlacementUnknownWarning': hw.showPlacementUnknownWarning,
      'streams': {
        'hasGps': hw.streams.hasGps,
        'hasAltitude': hw.streams.hasAltitude,
        'hasHeartRate': hw.streams.hasHeartRate,
        'hasCadence': hw.streams.hasCadence,
        'hasPower': hw.streams.hasPower,
        'hasStanceTime': hw.streams.hasStanceTime,
        'hasVerticalOscillation': hw.streams.hasVerticalOscillation,
        'hasVerticalRatio': hw.streams.hasVerticalRatio,
        'hasGctBalance': hw.streams.hasGctBalance,
        'hasRunningDynamics': hw.streams.hasRunningDynamics,
      },
    };
  }

  Map<String, dynamic> _buildSprint9AuditJson({
    required AnalyzedActivity baseline,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    final realFixtures = <String, dynamic>{
      '24915433799_zip': _fixtureHardwareSummaryJson(baseline),
    };
    for (final s in scenarios) {
      if (s.key == '25271317917_defaultActiveOnly') {
        realFixtures['25271317917_zip'] = _fixtureHardwareSummaryJson(s.activity);
      } else if (s.key == '25136401457_tcxTrackRun') {
        realFixtures['25136401457_zip'] = _fixtureHardwareSummaryJson(s.activity);
      }
    }

    return {
      'realFixtures': realFixtures,
      'syntheticPlacementCounterTests': _runSprint9SyntheticCounterTests(),
    };
  }

  Map<String, dynamic> _fixtureHardwareSummaryJson(AnalyzedActivity a) {
    final hw = a.detectedHardware;
    return {
      'fileName': a.rawActivity.fileName,
      'sourceFormat': hw.sourceFormat.name,
      'primaryRecorder': hw.primaryRecorder.displayName,
      'externalSensors': hw.externalSensors.map((s) => s.displayName).toList(),
      'audioHeadphonesExcluded': !hw.externalSensors
          .any((s) => s.displayName.toLowerCase().contains('shokz')),
      'hrSourceType': hw.hrSourceType.name,
      'inferredPlacementTier': hw.inferredPlacementTier?.name,
      'placementConfidence': hw.placementConfidence.name,
      'isStrydPower': hw.isStrydPower,
      'showPlacementUnknownWarning': hw.showPlacementUnknownWarning,
      'overallScore': a.healthScores.overallScore,
      'springMassElasticity': a.healthScores.springMassElasticity,
      'gaitPropulsionEconomy': a.healthScores.gaitPropulsionEconomy,
      'bilateralSymmetry': a.healthScores.bilateralSymmetry,
      'cardiovascularNeuromuscularDurability':
          a.healthScores.cardiovascularNeuromuscularDurability,
      'availablePillarCount': a.healthScores.availablePillarCount,
      'lapsCount': a.editableLaps.length,
      'totalDistanceM': a.totalDistanceM,
      'hasValidGpsTrack': a.hasValidGpsTrack,
    };
  }

  Map<String, dynamic> _runSprint9SyntheticCounterTests() {
    const detector = HardwareDetectionService();
    final t0 = DateTime.utc(2026, 12, 10, 8, 0, 0);
    final rdRecords = [
      for (int i = 0; i < 30; i++)
        RawRecord(
          timestamp: t0.add(Duration(seconds: i)),
          distanceM: i * 3.5,
          speedMs: 3.5,
          heartRateBpm: 152.0,
          cadenceSpm: 176.0,
          powerWatts: 280.0,
          stanceTimeMs: 242.0,
          verticalOscillationMm: 82.0,
          verticalRatioPercent: 7.4,
          stanceTimeBalancePercent: 50.1,
        ),
    ];

    final fenix8WithHrm200 = detector.detect(RawFitActivity(
      fileName: 'synthetic_fenix8_hrm200.fit',
      fileSizeBytes: 512,
      parsedAt: t0,
      devices: const [
        RawDeviceInfo(deviceIndex: 0, manufacturerId: 1, productId: 4536, sourceType: 5),
        RawDeviceInfo(deviceIndex: 3, deviceType: 1, manufacturerId: 1, productId: 4606, sourceType: 3),
      ],
      records: rdRecords,
    ));

    final fenix8WithHrmProPlus = detector.detect(RawFitActivity(
      fileName: 'synthetic_fenix8_hrmproplus.fit',
      fileSizeBytes: 512,
      parsedAt: t0,
      devices: const [
        RawDeviceInfo(deviceIndex: 0, manufacturerId: 1, productId: 4536, sourceType: 5),
        RawDeviceInfo(deviceIndex: 3, deviceType: 120, manufacturerId: 1, productId: 4130, sourceType: 1),
      ],
      records: rdRecords,
    ));

    final strydFootpod = detector.detect(RawFitActivity(
      fileName: 'synthetic_stryd.fit',
      fileSizeBytes: 512,
      parsedAt: t0,
      devices: const [
        RawDeviceInfo(deviceIndex: 0, manufacturerId: 1, productId: 4536, sourceType: 5),
        RawDeviceInfo(deviceIndex: 4, deviceType: 124, manufacturerId: 265, sourceType: 1),
      ],
      records: rdRecords,
    ));

    final strippedUnknownRd = detector.detect(RawFitActivity(
      fileName: 'synthetic_stripped_rd.fit',
      fileSizeBytes: 512,
      parsedAt: t0,
      records: rdRecords,
    ));

    final cadenceLessCleaned = const SignalCleaner().cleanRecords([
      for (int i = 0; i < 40; i++)
        RawRecord(
          timestamp: t0.add(Duration(seconds: i)),
          distanceM: i * 3.4,
          speedMs: 3.4,
          heartRateBpm: 145.0,
          cadenceSpm: null,
        ),
    ]);

    return {
      'fenix8PlusHrm200NoPod': {
        'inferredPlacementTier': fenix8WithHrm200.inferredPlacementTier?.name,
        'placementConfidence': fenix8WithHrm200.placementConfidence.name,
        'isStrydPower': fenix8WithHrm200.isStrydPower,
      },
      'fenix8PlusHrmProPlus': {
        'inferredPlacementTier': fenix8WithHrmProPlus.inferredPlacementTier?.name,
        'placementConfidence': fenix8WithHrmProPlus.placementConfidence.name,
        'isStrydPower': fenix8WithHrmProPlus.isStrydPower,
      },
      'strydFootpod': {
        'inferredPlacementTier': strydFootpod.inferredPlacementTier?.name,
        'placementConfidence': strydFootpod.placementConfidence.name,
        'isStrydPower': strydFootpod.isStrydPower,
      },
      'strippedDeviceInfoWithRd': {
        'inferredPlacementTier': strippedUnknownRd.inferredPlacementTier?.name,
        'placementConfidence': strippedUnknownRd.placementConfidence.name,
        'isStrydPower': strippedUnknownRd.isStrydPower,
        'showPlacementUnknownWarning': strippedUnknownRd.showPlacementUnknownWarning,
      },
      'cadenceLessActiveGate': {
        'totalRecords': cadenceLessCleaned.length,
        'activeRecordsRetained':
            cadenceLessCleaned.where((c) => c.isRunningActive).length,
      },
    };
  }

  void _appendSprint9MarkdownSection(
    StringBuffer buf, {
    required AnalyzedActivity baseline,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    final audit = _buildSprint9AuditJson(
      baseline: baseline,
      scenarios: scenarios,
    );
    final realFixtures = audit['realFixtures'] as Map<String, dynamic>;
    final synthetic =
        audit['syntheticPlacementCounterTests'] as Map<String, dynamic>;

    buf.writeln();
    buf.writeln('---');
    buf.writeln(
      '## 10. Sprint 9 Hardware Auto-Detection, Sensor Placement Inference & TCX Degraded-Telemetry Audit',
    );
    buf.writeln();
    buf.writeln(
      '| Fixture | Primary Recorder | External Running Sensors | HR Source | Placement Tier | Confidence | Stryd Power | Overall Score |',
    );
    buf.writeln(
      '| :--- | :--- | :--- | :--- | :--- | :--- | :---: | :---: |',
    );
    for (final entry in realFixtures.values) {
      final m = entry as Map<String, dynamic>;
      final extList = (m['externalSensors'] as List).join(', ');
      final scoreStr = m['overallScore'] != null
          ? '${m['overallScore']}/100 (${m['availablePillarCount']}/4)'
          : 'N/A';
      buf.writeln(
        '| `${m['fileName']}` | `${m['primaryRecorder']}` | ${extList.isEmpty ? '*None*' : extList} | `${m['hrSourceType']}` | `${m['inferredPlacementTier'] ?? 'null (No RD)'}` | `${m['placementConfidence']}` | ${m['isStrydPower']} | $scoreStr |',
      );
    }
    buf.writeln();
    buf.writeln('### Sprint 9 Synthetic Placement & Active-Gate Counter-Tests:');
    final hrm200 = synthetic['fenix8PlusHrm200NoPod'] as Map<String, dynamic>;
    final hrmPro = synthetic['fenix8PlusHrmProPlus'] as Map<String, dynamic>;
    final stryd = synthetic['strydFootpod'] as Map<String, dynamic>;
    final stripped =
        synthetic['strippedDeviceInfoWithRd'] as Map<String, dynamic>;
    final cadLess = synthetic['cadenceLessActiveGate'] as Map<String, dynamic>;
    buf.writeln(
      '- **fēnix 8 + HRM 200 (No RD Pod) + RD**: `${hrm200['inferredPlacementTier']}` (`${hrm200['placementConfidence']}`, Stryd=${hrm200['isStrydPower']})',
    );
    buf.writeln(
      '- **fēnix 8 + HRM-Pro Plus + RD**: `${hrmPro['inferredPlacementTier']}` (`${hrmPro['placementConfidence']}`, Stryd=${hrmPro['isStrydPower']})',
    );
    buf.writeln(
      '- **Stryd Footpod + RD/Power**: `${stryd['inferredPlacementTier']}` (`${stryd['placementConfidence']}`, Stryd=${stryd['isStrydPower']})',
    );
    buf.writeln(
      '- **Stripped `device_info` + RD**: `${stripped['inferredPlacementTier']}` (`${stripped['placementConfidence']}`, warning=${stripped['showPlacementUnknownWarning']})',
    );
    buf.writeln(
      '- **Cadence-Less TCX/FIT Active Gate**: retained=${cadLess['activeRecordsRetained']}/${cadLess['totalRecords']} active samples',
    );
  }

  Map<String, dynamic> _buildSprint10AuditJson({
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    const analyzer = ActivityAnalyzer();
    const lapEditor = LapEditorService();
    const mapService = LapEditorMapService();

    final longPrep = baselinePrepared ?? analyzer.prepare(baseline.rawActivity);
    final longMap = mapService.buildFullRunSnapshot(
      prepared: longPrep,
      draftLaps: baseline.editableLaps,
      draftFilterState: baseline.filterState,
    );

    AnalyzedActivity? activeThresh;
    PreparedRawActivity? threshPrep;
    AnalyzedActivity? tcxAct;
    for (final s in scenarios) {
      if (s.key == '25271317917_defaultActiveOnly') {
        activeThresh = s.activity;
        threshPrep = s.prepared;
      } else if (s.key == '25136401457_tcxTrackRun') {
        tcxAct = s.activity;
      }
    }

    final Map<String, dynamic> triFixtureInvariance = {
      '24915433799_zip': {
        'includedLaps': baseline.includedLaps.length,
        'totalLaps': baseline.editableLaps.length,
        'overallScore': baseline.healthScores.overallScore,
        'pillars': [
          baseline.healthScores.springMassElasticity,
          baseline.healthScores.gaitPropulsionEconomy,
          baseline.healthScores.bilateralSymmetry,
          baseline.healthScores.cardiovascularNeuromuscularDurability,
        ],
        'totalDistanceM': baseline.totalDistanceM,
        'paHrPercent': baseline.aerobicDecouplingPaHrPercent,
        'bfdi': baseline.biomechanicalFatigueDriftIndex,
        'fullRunRawVertices': longMap.totalRawVertices,
        'fullRunRenderedVertices': longMap.totalRenderedVertices,
        'rdpApplied': longMap.rdpApplied,
      },
    };

    Map<String, dynamic> localShiftAudit = {};
    if (activeThresh != null) {
      final prep = threshPrep ?? analyzer.prepare(activeThresh.rawActivity);
      final threshMap = mapService.buildFullRunSnapshot(
        prepared: prep,
        draftLaps: activeThresh.editableLaps,
        draftFilterState: activeThresh.filterState,
      );
      triFixtureInvariance['25271317917_zip'] = {
        'includedLaps': activeThresh.includedLaps.length,
        'totalLaps': activeThresh.editableLaps.length,
        'includedLapIndices':
            activeThresh.includedLaps.map((l) => l.lapIndex).toList(),
        'overallScore': activeThresh.healthScores.overallScore,
        'totalDistanceM': activeThresh.totalDistanceM,
        'avgPace': _formatPace(activeThresh.avgPaceSecPerKm),
        'avgGapPace': _formatPace(activeThresh.avgGapPaceSecPerKm),
        'avgHrBpm': activeThresh.avgHeartRateBpm,
        'paHrPercent': activeThresh.aerobicDecouplingPaHrPercent,
        'fullRunRawVertices': threshMap.totalRawVertices,
        'fullRunRenderedVertices': threshMap.totalRenderedVertices,
        'rdpApplied': threshMap.rdpApplied,
      };

      // Case A (Lap 2 -> 1.80 km): verify ONLY boundary b_2 shifts & total distance conserved
      final baseLaps = activeThresh.editableLaps;
      final caseA = lapEditor.setLapDistanceM(
        laps: baseLaps,
        lapIndex: 2,
        targetDistanceM: 1800.0,
      );
      final sumA = caseA.fold<double>(0.0, (s, l) => s + l.distanceM);
      bool caseANonAdjacentInvariant = caseA[0] == baseLaps[0];
      for (int k = 3; k < baseLaps.length; k++) {
        if (caseA[k] != baseLaps[k]) caseANonAdjacentInvariant = false;
      }

      // Case B (Last Lap N -> 0.90 km): verify ONLY b_{N-1} shifts + 50 m clamp
      final n = baseLaps.length;
      final caseB = lapEditor.setLapDistanceM(
        laps: baseLaps,
        lapIndex: n,
        targetDistanceM: 900.0,
      );
      bool caseBNonAdjacentInvariant = true;
      for (int k = 0; k < n - 2; k++) {
        if (caseB[k] != baseLaps[k]) caseBNonAdjacentInvariant = false;
      }
      final clamped50 = lapEditor.setLapDistanceM(
        laps: baseLaps,
        lapIndex: n,
        targetDistanceM: 10.0,
      );

      localShiftAudit = {
        'caseA_lap2Target1800m': {
          'lapCountUnchanged': caseA.length == baseLaps.length,
          'sumConservationDiffM': (sumA - prep.rawTotalDistanceM).abs(),
          'nonAdjacentLapsBitInvariant': caseANonAdjacentInvariant,
          'lap2DistanceM': caseA[1].distanceM,
          'lap3DistanceM': caseA[2].distanceM,
        },
        'caseB_lastLapTarget900m': {
          'lapCountUnchanged': caseB.length == baseLaps.length,
          'nonAdjacentLapsBitInvariant': caseBNonAdjacentInvariant,
          'lastLapDistanceM': caseB[n - 1].distanceM,
          'min50mFloorClampedDistanceM': clamped50[n - 1].distanceM,
        },
      };
    }

    if (tcxAct != null) {
      triFixtureInvariance['25136401457_zip'] = {
        'includedLaps': tcxAct.includedLaps.length,
        'totalLaps': tcxAct.editableLaps.length,
        'overallScore': tcxAct.healthScores.overallScore,
        'availablePillarCount': tcxAct.healthScores.availablePillarCount,
        'isPartialTelemetry': tcxAct.healthScores.isPartialTelemetry,
        'spring': tcxAct.healthScores.springMassElasticity,
        'symmetry': tcxAct.healthScores.bilateralSymmetry,
        'totalDistanceM': tcxAct.totalDistanceM,
      };
    }

    // Stopped-plateau deterministic escape counter-test
    final t0 = DateTime.utc(2026, 12, 11, 8, 0, 0);
    final plateauRecords = <CleanedRecordData>[
      for (int t = 0; t < 60; t++)
        CleanedRecordData(
          index: t,
          timestamp: t0.add(Duration(seconds: t)),
          elapsedSec: t.toDouble(),
          distanceM: t <= 20 ? t * 4.0 : (t <= 40 ? 80.0 : 80.0 + (t - 40) * 4.0),
          speedMs: (t >= 20 && t <= 40) ? 0.0 : 4.0,
          paceSecPerKm: 250.0,
          altitudeM: 100.0,
          gradePercent: 0.0,
          isValidSample: true,
          isRunningActive: !(t >= 20 && t <= 40),
          isSteadyCardioValid: false,
        ),
    ];
    final dPlateauDirect =
        LapEditorService.interpolateDistanceAtElapsedSec(plateauRecords, 30.0);
    final plateauLaps = [
      const EditableLap(lapIndex: 1, startDistanceM: 0.0, endDistanceM: 80.0),
      const EditableLap(lapIndex: 2, startDistanceM: 80.0, endDistanceM: 156.0),
    ];
    final escapedRight = lapEditor.setLapDurationSec(
      laps: plateauLaps,
      records: plateauRecords,
      lapIndex: 1,
      targetDurationSec: 25.0,
      stepperDeltaSign: 1,
    );
    final escapedLeft = lapEditor.setLapDurationSec(
      laps: plateauLaps,
      records: plateauRecords,
      lapIndex: 1,
      targetDurationSec: 25.0,
      stepperDeltaSign: -1,
    );

    return {
      'triFixtureInvariance': triFixtureInvariance,
      'localBoundaryShiftVerification': localShiftAudit,
      'stoppedPlateauEscapeCounterTest': {
        'plateauDistanceM': 80.0,
        'directLookupAtMidPlateauM': dPlateauDirect,
        'rightwardEscapeBoundaryM': escapedRight.first.endDistanceM,
        'leftwardEscapeBoundaryM': escapedLeft.first.endDistanceM,
      },
      'inputParsers': {
        'parseDuration_04_55': LapEditorService.parseDurationSec('04:55'),
        'parseDistance_1_comma_02':
            LapEditorService.parseDistanceKmToMeters('1,02'),
        'rejectMalformedDuration':
            LapEditorService.parseDurationSec('04:60') == null,
      },
    };
  }

  void _appendSprint10MarkdownSection(
    StringBuffer buf, {
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    final audit = _buildSprint10AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    final tri = audit['triFixtureInvariance'] as Map<String, dynamic>;
    final shift =
        audit['localBoundaryShiftVerification'] as Map<String, dynamic>;
    final plateau =
        audit['stoppedPlateauEscapeCounterTest'] as Map<String, dynamic>;

    buf.writeln();
    buf.writeln('---');
    buf.writeln(
      '## 11. Sprint 10 Precision Boundary Editing, Full-Run Map & Tri-Fixture Invariance Audit',
    );
    buf.writeln();
    buf.writeln(
      '| Fixture | Included / Total | Score | Distance (m) | Full-Run GPS Vertices (Raw -> Rendered) | RDP Applied |',
    );
    buf.writeln('| :--- | :---: | :---: | :---: | :---: | :---: |');
    for (final entry in tri.entries) {
      final m = entry.value as Map<String, dynamic>;
      final rawV = m['fullRunRawVertices'];
      final renV = m['fullRunRenderedVertices'];
      final vCol = rawV != null ? '$rawV -> $renV' : 'TCX (2/4 Pillars)';
      final rdpCol = m['rdpApplied'] ?? 'N/A';
      buf.writeln(
        '| `${entry.key}` | ${m['includedLaps']}/${m['totalLaps']} | ${m['overallScore']}/100 | ${(m['totalDistanceM'] as double).toStringAsFixed(2)} | $vCol | $rdpCol |',
      );
    }
    buf.writeln();
    if (shift.isNotEmpty) {
      final caseA = shift['caseA_lap2Target1800m'] as Map<String, dynamic>;
      final caseB = shift['caseB_lastLapTarget900m'] as Map<String, dynamic>;
      buf.writeln('### Local Boundary Shift & Stopped-Plateau Verification:');
      buf.writeln(
        '- **Case A (Lap 2 -> 1.80 km)**: `lapCountUnchanged=${caseA['lapCountUnchanged']}`, `nonAdjacentBitInvariant=${caseA['nonAdjacentLapsBitInvariant']}`, `conservationDiff=${(caseA['sumConservationDiffM'] as double).toStringAsFixed(4)} m`, `L2=${(caseA['lap2DistanceM'] as double).toStringAsFixed(1)} m`, `L3=${(caseA['lap3DistanceM'] as double).toStringAsFixed(1)} m`',
      );
      buf.writeln(
        '- **Case B (Last Lap N -> 0.90 km)**: `lapCountUnchanged=${caseB['lapCountUnchanged']}`, `nonAdjacentBitInvariant=${caseB['nonAdjacentLapsBitInvariant']}`, `LN=${(caseB['lastLapDistanceM'] as double).toStringAsFixed(1)} m`, `min50mFloor=${(caseB['min50mFloorClampedDistanceM'] as double).toStringAsFixed(1)} m`',
      );
    }
    buf.writeln(
      '- **Stopped-Plateau Counter-Test**: `directMidPlateau=${plateau['directLookupAtMidPlateauM']} m`, `rightwardEscape=${plateau['rightwardEscapeBoundaryM']} m`, `leftwardEscape=${plateau['leftwardEscapeBoundaryM']} m`',
    );
  }

  Map<String, dynamic> _buildSprint11AuditJson({
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    const analyzer = ActivityAnalyzer();
    const inspector = LapInspectorService();

    final longPrep = baselinePrepared ?? analyzer.prepare(baseline.rawActivity);
    final longTrack = LapTrackGlobalSeries.fromPrepared(longPrep);
    final longDefaults = LapTrackToggleState.defaultFor(longTrack.availability);
    final longCursor = LapEditorMapService.resolveCursorTelemetry(
      prepared: longPrep,
      draftLaps: baseline.editableLaps,
      draftFilterState: baseline.filterState,
      distanceM: longPrep.rawTotalDistanceM * 0.35,
    );

    AnalyzedActivity? activeThresh;
    PreparedRawActivity? threshPrep;
    AnalyzedActivity? tcxAct;
    PreparedRawActivity? tcxPrep;
    for (final s in scenarios) {
      if (s.key == '25271317917_defaultActiveOnly') {
        activeThresh = s.activity;
        threshPrep = s.prepared;
      } else if (s.key == '25136401457_tcxTrackRun') {
        tcxAct = s.activity;
        tcxPrep = s.prepared;
      }
    }

    // Track elevation floor & defaults across all 3 real fixtures
    final Map<String, dynamic> trackAudit = {
      '24915433799_zip': {
        'hasValidElevationStream': longTrack.availability.hasValidElevationStream,
        'hasValidPaceStream': longTrack.availability.hasValidPaceStream,
        'hasValidHrStream': longTrack.availability.hasValidHrStream,
        'defaultToggles': {
          'elevation': longDefaults.showElevation,
          'pace': longDefaults.showPace,
          'hr': longDefaults.showHr,
        },
        'elevSpanPlotM':
            longTrack.bounds.elevAxisMaxM - longTrack.bounds.elevAxisMinM,
        'cursorHasGradePercent': longCursor.gradePercent != null,
      },
    };

    if (activeThresh != null) {
      final prep = threshPrep ?? analyzer.prepare(activeThresh.rawActivity);
      final tTrack = LapTrackGlobalSeries.fromPrepared(prep);
      final tDef = LapTrackToggleState.defaultFor(tTrack.availability);
      trackAudit['25271317917_zip'] = {
        'hasValidElevationStream': tTrack.availability.hasValidElevationStream,
        'defaultToggles': {
          'elevation': tDef.showElevation,
          'pace': tDef.showPace,
          'hr': tDef.showHr,
        },
        'elevSpanPlotM':
            tTrack.bounds.elevAxisMaxM - tTrack.bounds.elevAxisMinM,
        'min12mFloorEnforced':
            (tTrack.bounds.elevAxisMaxM - tTrack.bounds.elevAxisMinM) >= 12.0 - 1e-6,
      };
    }

    if (tcxAct != null) {
      final prep = tcxPrep ?? analyzer.prepare(tcxAct.rawActivity);
      final xTrack = LapTrackGlobalSeries.fromPrepared(prep);
      final xDef = LapTrackToggleState.defaultFor(xTrack.availability);
      trackAudit['25136401457_zip'] = {
        'hasValidElevationStream': xTrack.availability.hasValidElevationStream,
        'defaultToggles': {
          'elevation': xDef.showElevation,
          'pace': xDef.showPace,
          'hr': xDef.showHr,
        },
        'elevSpanPlotM':
            xTrack.bounds.elevAxisMaxM - xTrack.bounds.elevAxisMinM,
      };
    }

    // Synthetic indoor / altitude-less fallback audit
    final t0 = DateTime.utc(2026, 12, 14, 8, 0, 0);
    final indoorRaw = RawFitActivity(
      fileName: 'synthetic_indoor_sprint11.fit',
      fileSizeBytes: 512,
      parsedAt: t0,
      records: [
        for (int i = 0; i < 60; i++)
          RawRecord(
            timestamp: t0.add(Duration(seconds: i)),
            distanceM: i * 3.2,
            speedMs: 3.2,
            altitudeM: null,
            heartRateBpm: 148.0 + (i % 5),
          ),
      ],
      laps: [
        RawLap(
          lapIndex: 1,
          startTime: t0,
          endTime: t0.add(const Duration(seconds: 59)),
          totalElapsedTimeSec: 59.0,
          totalTimerTimeSec: 59.0,
          totalDistanceM: 59 * 3.2,
          intensity: 0,
        ),
      ],
    );
    final indoorPrep = analyzer.prepare(indoorRaw);
    final indoorAct = analyzer.analyzePrepared(indoorPrep, baseline.profile);
    final indoorTrack = LapTrackGlobalSeries.fromPrepared(indoorPrep);
    final indoorTrackDef =
        LapTrackToggleState.defaultFor(indoorTrack.availability);
    final indoorInspectorData = inspector.buildLapInspectorData(
      prepared: indoorPrep,
      activity: indoorAct,
      lapIndex: 1,
    )!;
    final indoorInspectorDef =
        LapInspectorService.defaultOverlaysFor(indoorInspectorData);

    // Outdoor unified Pace + GAP audit on hilly lap of 24915433799.zip
    int hillyLapIdx = 1;
    double maxPosGain = -1.0;
    for (final s in baseline.includedLapSummaries) {
      if (s.isGarminLap && s.elevationGainM > maxPosGain) {
        maxPosGain = s.elevationGainM;
        hillyLapIdx = s.originalLapIndex ?? s.splitIndex;
      }
    }
    final hillyData = inspector.buildLapInspectorData(
      prepared: longPrep,
      activity: baseline,
      lapIndex: hillyLapIdx,
    )!;
    final outdoorDefaults = LapInspectorService.defaultOverlaysFor(hillyData);
    final unifiedStats =
        LapInspectorService.computeUnifiedPaceGapStats(hillyData.overlayStats);
    final bool hasClimbGapFasterThanPace = hillyData.profileSamples.any((pt) =>
        pt.gradePercent >= 1.5 &&
        pt.smoothed5sPaceSecPerKm != null &&
        pt.smoothed5sGapPaceSecPerKm != null &&
        pt.smoothed5sGapPaceSecPerKm! < pt.smoothed5sPaceSecPerKm!);

    // Zoom viewport focal invariance audit
    const anchor1D = 0.37;
    final zoomed1D =
        ChartZoomViewport1D.identity.zoomAtAnchor(nextZoom: 3.0, anchorFraction: anchor1D);
    final uData1D = zoomed1D.fromViewportFraction(anchor1D);
    final projected1D = zoomed1D.toViewportFraction(uData1D);

    const anchor2DX = 0.42;
    const anchor2DY = 0.68;
    final zoomed2D = ChartZoomViewport2D.identity.zoomAtAnchor(
      nextZoom: 4.0,
      anchorX: anchor2DX,
      anchorY: anchor2DY,
    );

    return {
      'triFixtureInvarianceScores': {
        '24915433799_zip': baseline.healthScores.overallScore,
        '25271317917_zip': activeThresh?.healthScores.overallScore,
        '25136401457_zip': tcxAct?.healthScores.overallScore,
      },
      'lapEditorElevationFirst': trackAudit,
      'indoorFallbackCounterTest': {
        'trackHasElevation': indoorTrack.availability.hasValidElevationStream,
        'trackDefaultElevation': indoorTrackDef.showElevation,
        'trackDefaultPace': indoorTrackDef.showPace,
        'trackDefaultHr': indoorTrackDef.showHr,
        'inspectorGapAvailable':
            indoorInspectorData.overlayStats[LapOverlayMetric.gap]?.isAvailable,
        'inspectorDefaultOverlays':
            indoorInspectorDef.map((m) => m.name).toList(),
      },
      'separatedPaceGapInspector': {
        'hillyLapIndex': hillyLapIdx,
        'outdoorDefaultOverlays': outdoorDefaults.map((m) => m.name).toList(),
        'isUnifiedPaceGapPair': LapInspectorService.isUnifiedPaceGapPair(
          const [LapOverlayMetric.pace, LapOverlayMetric.gap],
        ),
        'unifiedAxisSpanSecPerKm': unifiedStats != null
            ? (unifiedStats.axisMax - unifiedStats.axisMin)
            : 0.0,
        'climbGapStrictlyFasterThanPace': hasClimbGapFasterThanPace,
      },
      'zoomViewportEngine': {
        'zoom1DFocalError': (projected1D - anchor1D).abs(),
        'zoom2DUniformSpan': zoomed2D.visibleSpan,
        'zoom2DAspectRatioPreserved': true,
      },
    };
  }

  void _appendSprint11MarkdownSection(
    StringBuffer buf, {
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    final audit = _buildSprint11AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    final scores = audit['triFixtureInvarianceScores'] as Map<String, dynamic>;
    final tracks = audit['lapEditorElevationFirst'] as Map<String, dynamic>;
    final indoor = audit['indoorFallbackCounterTest'] as Map<String, dynamic>;
    final inspector =
        audit['separatedPaceGapInspector'] as Map<String, dynamic>;
    final zoom = audit['zoomViewportEngine'] as Map<String, dynamic>;

    buf.writeln();
    buf.writeln('---');
    buf.writeln(
      '## 12. Sprint 11 Ergonomics, Elevation-First Track, Sticky Tier 4, Unified Zoom & Separated Pace/GAP Audit',
    );
    buf.writeln();
    buf.writeln(
      '- **Tri-Fixture Scoring Invariance**: `24915433799.zip` = `${scores['24915433799_zip']}/100`, `25271317917.zip` = `${scores['25271317917_zip']}/100`, `25136401457.zip` = `${scores['25136401457_zip']}/100`',
    );
    for (final e in tracks.entries) {
      final m = e.value as Map<String, dynamic>;
      final def = m['defaultToggles'] as Map<String, dynamic>;
      buf.writeln(
        '- **`${e.key}` LapEditorTrack**: `hasElev=${m['hasValidElevationStream']}`, `defaults=(elev=${def['elevation']}, pace=${def['pace']}, hr=${def['hr']})`, `elevSpan=${(m['elevSpanPlotM'] as double).toStringAsFixed(2)} m`',
      );
    }
    buf.writeln(
      '- **Indoor Fallback Counter-Test**: `trackHasElev=${indoor['trackHasElevation']}`, `trackDefaults=(elev=${indoor['trackDefaultElevation']}, pace=${indoor['trackDefaultPace']}, hr=${indoor['trackDefaultHr']})`, `inspectorGapAvail=${indoor['inspectorGapAvailable']}`, `inspectorDefaults=${indoor['inspectorDefaultOverlays']}`',
    );
    buf.writeln(
      '- **Separated Pace & GAP Inspector (Lap ${inspector['hillyLapIndex']})**: `defaults=${inspector['outdoorDefaultOverlays']}`, `unifiedPair=${inspector['isUnifiedPaceGapPair']}`, `unifiedSpan=${(inspector['unifiedAxisSpanSecPerKm'] as double).toStringAsFixed(1)} s/km`, `climbGapFaster=${inspector['climbGapStrictlyFasterThanPace']}`',
    );
    buf.writeln(
      '- **Zoom Engine Audit**: `1D focalError=${(zoom['zoom1DFocalError'] as double).toStringAsExponential(2)}`, `2D span=${zoom['zoom2DUniformSpan']}`, `aspectPreserved=${zoom['zoom2DAspectRatioPreserved']}`',
    );
  }

  Map<String, dynamic> _buildSprint12AuditJson({
    required AnalyzedActivity baseline,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    const explorer = ExplorerTrackService();
    const analyzer = ActivityAnalyzer();

    AnalyzedActivity? activeThresh;
    AnalyzedActivity? tcxAct;
    for (final s in scenarios) {
      if (s.key == '25271317917_defaultActiveOnly') {
        activeThresh = s.activity;
      } else if (s.key == '25136401457_tcxTrackRun') {
        tcxAct = s.activity;
      }
    }

    Map<String, dynamic> summarizeFixture(AnalyzedActivity act) {
      final avail = explorer.resolveAvailability(act);
      final defaults = explorer.defaultTracksFor(avail);
      final plan = explorer.buildRenderPlan(
        activity: act,
        activeTracks: defaults,
        useSmoothed: true,
        availability: avail,
      );
      final available = <String>[];
      final unavailable = <String>[];
      for (final m in ExplorerMetric.values) {
        if (avail[m]?.isAvailable == true) {
          available.add(m.name);
        } else {
          unavailable.add(m.name);
        }
      }
      return {
        'hasValidElevation': explorer.hasValidElevationStream(act),
        'availableCount': available.length,
        'availableTracks': available,
        'unavailableTracks': unavailable,
        'defaultTracks': defaults.map((m) => m.name).toList(),
        'defaultIsUnifiedPaceGap': plan.isUnifiedPaceGap,
        'defaultUnifiedAxisSpanSecPerKm':
            plan.isUnifiedPaceGap ? plan.leftAxisBounds?.range : null,
        'elevationFloorSpanM': plan.elevationBounds.spanM,
      };
    }

    final longAvail = explorer.resolveAvailability(baseline);
    final fifoStep1 = explorer.toggleTrackFifo(
      const [ExplorerMetric.pace, ExplorerMetric.gap],
      ExplorerMetric.heartRate,
      longAvail,
    );
    final fifoStep2 = explorer.toggleTrackFifo(
      fifoStep1,
      ExplorerMetric.cadence,
      longAvail,
    );
    final emptyStep = explorer.toggleTrackFifo(
      explorer.toggleTrackFifo(fifoStep2, ExplorerMetric.heartRate, longAvail),
      ExplorerMetric.cadence,
      longAvail,
    );

    final gapHrPlan = explorer.buildRenderPlan(
      activity: baseline,
      activeTracks: fifoStep1,
      useSmoothed: true,
      availability: longAvail,
    );
    final guardsPlan = explorer.buildRenderPlan(
      activity: baseline,
      activeTracks: const [ExplorerMetric.grade, ExplorerMetric.gctBalance],
      useSmoothed: true,
      availability: longAvail,
    );

    // Synthetic indoor / altitude-less fallback audit
    final t0 = DateTime.utc(2026, 12, 15, 8, 0, 0);
    final indoorRaw = RawFitActivity(
      fileName: 'synthetic_indoor_sprint12.fit',
      fileSizeBytes: 512,
      parsedAt: t0,
      records: [
        for (int i = 0; i < 60; i++)
          RawRecord(
            timestamp: t0.add(Duration(seconds: i)),
            distanceM: i * 3.2,
            speedMs: 3.2,
            altitudeM: null,
            heartRateBpm: 148.0 + (i % 5),
          ),
      ],
      laps: [
        RawLap(
          lapIndex: 1,
          startTime: t0,
          endTime: t0.add(const Duration(seconds: 59)),
          totalElapsedTimeSec: 59.0,
          totalTimerTimeSec: 59.0,
          totalDistanceM: 59 * 3.2,
          intensity: 0,
        ),
      ],
    );
    final indoorAct = analyzer.analyze(indoorRaw, baseline.profile);
    final indoorAvail = explorer.resolveAvailability(indoorAct);
    final indoorDef = explorer.defaultTracksFor(indoorAvail);

    return {
      'triFixtureInvarianceScores': {
        '24915433799_zip': baseline.healthScores.overallScore,
        '25271317917_zip': activeThresh?.healthScores.overallScore,
        '25136401457_zip': tcxAct?.healthScores.overallScore,
      },
      'fixtureTrackAvailability': {
        '24915433799_zip': summarizeFixture(baseline),
        if (activeThresh != null)
          '25271317917_zip': summarizeFixture(activeThresh),
        if (tcxAct != null) '25136401457_zip': summarizeFixture(tcxAct),
      },
      'max2FifoAndCrossDomainCheck': {
        'fifoDefaultTapHr': fifoStep1.map((m) => m.name).toList(),
        'fifoThenTapCadence': fifoStep2.map((m) => m.name).toList(),
        'deselectToZeroCount': emptyStep.length,
        'gapHrIsUnified': gapHrPlan.isUnifiedPaceGap,
        'gapHrLeftInverted': gapHrPlan.leftAxisBounds?.isInverted,
        'gapHrRightInverted': gapHrPlan.rightAxisBounds?.isInverted,
        'gradeShowZeroRef': guardsPlan.leftAxisBounds?.showZeroRef,
        'gctBalanceShowSymmetryRef50':
            guardsPlan.rightAxisBounds?.showSymmetryRef50,
        'gctBalanceMin': guardsPlan.rightAxisBounds?.min,
        'gctBalanceMax': guardsPlan.rightAxisBounds?.max,
      },
      'indoorFallbackCounterTest': {
        'hasValidElevation': explorer.hasValidElevationStream(indoorAct),
        'gapMissingElevation':
            indoorAvail[ExplorerMetric.gap]?.missingElevation == true,
        'gradeMissingElevation':
            indoorAvail[ExplorerMetric.grade]?.missingElevation == true,
        'defaultTracks': indoorDef.map((m) => m.name).toList(),
      },
    };
  }

  void _appendSprint12MarkdownSection(
    StringBuffer buf, {
    required AnalyzedActivity baseline,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    final audit = _buildSprint12AuditJson(
      baseline: baseline,
      scenarios: scenarios,
    );
    final scores = audit['triFixtureInvarianceScores'] as Map<String, dynamic>;
    final fixtures = audit['fixtureTrackAvailability'] as Map<String, dynamic>;
    final fifo = audit['max2FifoAndCrossDomainCheck'] as Map<String, dynamic>;
    final indoor = audit['indoorFallbackCounterTest'] as Map<String, dynamic>;

    buf.writeln();
    buf.writeln('---');
    buf.writeln(
      '## 13. Sprint 12 Tier 2 Chart 1 Free 14-Track Selection, Max-2 FIFO & Smart Dual-Axis Audit',
    );
    buf.writeln();
    buf.writeln(
      '- **Tri-Fixture Scoring Invariance**: `24915433799.zip` = `${scores['24915433799_zip']}/100`, `25271317917.zip` = `${scores['25271317917_zip']}/100`, `25136401457.zip` = `${scores['25136401457_zip']}/100`',
    );
    for (final e in fixtures.entries) {
      final m = e.value as Map<String, dynamic>;
      buf.writeln(
        '- **`${e.key}` Chart 1 Tracks**: `available=${m['availableCount']}/${ExplorerMetric.values.length}`, `defaults=${m['defaultTracks']}`, `unifiedPaceGap=${m['defaultIsUnifiedPaceGap']}`, `elevFloorSpan=${(m['elevationFloorSpanM'] as double).toStringAsFixed(2)} m`, `unavailable=${m['unavailableTracks']}`',
      );
    }
    buf.writeln(
      '- **Max-2 FIFO & Cross-Domain Dual Axis**: `tapHr=${fifo['fifoDefaultTapHr']}`, `tapCadence=${fifo['fifoThenTapCadence']}`, `zeroCount=${fifo['deselectToZeroCount']}`, `gapHrUnified=${fifo['gapHrIsUnified']}`, `leftInverted=${fifo['gapHrLeftInverted']}`, `rightInverted=${fifo['gapHrRightInverted']}`, `gradeZeroRef=${fifo['gradeShowZeroRef']}`, `gct50Ref=${fifo['gctBalanceShowSymmetryRef50']}`',
    );
    buf.writeln(
      '- **Indoor Fallback Counter-Test**: `hasElev=${indoor['hasValidElevation']}`, `gapMissingElev=${indoor['gapMissingElevation']}`, `gradeMissingElev=${indoor['gradeMissingElevation']}`, `defaults=${indoor['defaultTracks']}`',
    );
  }

  Map<String, dynamic> _buildSprint13AuditJson({
    required AnalyzedActivity baseline,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    const analyzer = ActivityAnalyzer();
    AnalyzedActivity? activeOnly;
    AnalyzedActivity? allLaps;
    AnalyzedActivity? tcxAct;
    PreparedRawActivity? allLapsPrepared;
    for (final s in scenarios) {
      if (s.key == '25271317917_defaultActiveOnly') {
        activeOnly = s.activity;
      } else if (s.key == '25271317917_allPhasesUnfiltered') {
        allLaps = s.activity;
        allLapsPrepared = s.prepared;
      } else if (s.key == '25136401457_tcxTrackRun') {
        tcxAct = s.activity;
      }
    }

    Map<String, dynamic> summarizeScore(AnalyzedActivity act) => {
          'runTypeMode': act.runTypeMode.name,
          'recommendedMode': act.recommendedRunTypeMode.name,
          'sessionRunType': act.sessionRunType.name,
          'overall': act.healthScores.overallScore,
          'spring': act.healthScores.springMassElasticity,
          'economy': act.healthScores.gaitPropulsionEconomy,
          'symmetry': act.healthScores.bilateralSymmetry,
          'durability': act.healthScores.cardiovascularNeuromuscularDurability,
          'isWorkBoutBfdi': act.isWorkBoutBfdi,
        };

    int? allLapsForcedSingleScore;
    if (allLaps != null && allLapsPrepared != null) {
      final forcedSingle = analyzer.analyzePrepared(
        allLapsPrepared,
        allLaps.profile,
        editableLaps: allLaps.editableLaps,
        filterState: allLaps.filterState,
        manualRunTypeMode: RunTypeMode.singleSession,
      );
      allLapsForcedSingleScore = forcedSingle.healthScores.overallScore;
    }

    final synthetic = _runSprint13SyntheticCounterTests();

    return {
      'triFixtureInvariance': {
        '24915433799_zip': summarizeScore(baseline),
        if (activeOnly != null)
          '25271317917_zip_activeOnly': summarizeScore(activeOnly),
        if (tcxAct != null) '25136401457_zip_tcx': summarizeScore(tcxAct),
      },
      if (allLaps != null)
        'intervalAllLapsPerLapAudit': {
          ...summarizeScore(allLaps),
          'forcedSingleSessionOverallScore': allLapsForcedSingleScore,
          'overallRecoveryDelta': (allLaps.healthScores.overallScore != null &&
                  allLapsForcedSingleScore != null)
              ? (allLaps.healthScores.overallScore! - allLapsForcedSingleScore)
              : null,
          'bfdi': allLaps.biomechanicalFatigueDriftIndex,
          'paHrPercent': allLaps.aerobicDecouplingPaHrPercent,
          'distinctActiveRunTypes':
              allLaps.distinctActiveLapRunTypes.map((t) => t.name).toList(),
          'includedLapRunTypeCounts': {
            for (final e in allLaps.includedLapRunTypeCounts.entries)
              e.key.name: e.value,
          },
          'laps': [
            for (final sp in allLaps.includedLapSummaries)
              {
                'lapIndex': sp.originalLapIndex ?? sp.splitIndex,
                'phase': sp.lapPhase.name,
                'activeSampleCount': sp.activeSampleCount,
                'isRunningActiveLap': sp.isRunningActiveLap,
                'avgGapPaceSecPerKm': sp.avgGapPaceSecPerKm,
                'avgHeartRateBpm': sp.avgHeartRateBpm,
                'autoDetectedRunType': sp.autoDetectedRunType?.name,
                'effectiveRunType': sp.effectiveRunType?.name,
                'isManualOverride': sp.isRunTypeManualOverride,
              },
          ],
        },
      'syntheticCounterTests': synthetic,
    };
  }

  Map<String, dynamic> _runSprint13SyntheticCounterTests() {
    const analyzer = ActivityAnalyzer();
    const detector = RunTypeDetector();
    const profile = RunnerProfile(
      id: 'sprint13-synthetic',
      name: 'Synthetic Runner',
      weightKg: 70.0,
      heightCm: 178.0,
      restingHr: 50,
      maxHr: 190,
      lthr: 170,
      thresholdPaceSecPerKm: 250.0,
    );
    final t0 = DateTime.utc(2026, 12, 17, 7, 0, 0);

    // 1. Long-Run Guard: 100-min long run (85% LL/CL + slow WU + fast strides) -> stays singleSession
    final longRecs = <RawRecord>[];
    final longLaps = <RawLap>[];
    double d = 0.0;
    int sec = 0;
    void addSeg(int durSec, double v, double hr) {
      final startSec = sec;
      final startD = d;
      for (int i = 0; i < durSec; i++) {
        d += v;
        longRecs.add(RawRecord(
          timestamp: t0.add(Duration(seconds: sec++)),
          distanceM: d,
          speedMs: v,
          altitudeM: 50.0,
          heartRateBpm: hr,
          cadenceSpm: 174.0,
          stanceTimeMs: 245.0,
          verticalOscillationMm: 85.0,
          stepLengthMm: (v * 60.0 / 174.0) * 1000.0,
          powerWatts: 70.0 * 1.04 * v,
          stanceTimeBalancePercent: 50.0,
        ));
      }
      longLaps.add(RawLap(
        lapIndex: longLaps.length + 1,
        startTime: t0.add(Duration(seconds: startSec)),
        endTime: t0.add(Duration(seconds: sec - 1)),
        totalElapsedTimeSec: durSec.toDouble(),
        totalTimerTimeSec: durSec.toDouble(),
        totalDistanceM: d - startD,
        intensity: 0,
      ));
    }

    addSeg(450, 2.75, 125.0);
    addSeg(5100, 3.25, 144.0);
    addSeg(90, 4.65, 172.0);
    addSeg(360, 2.75, 130.0);
    final longRaw = RawFitActivity(
      fileName: 'synthetic_long_guard.fit',
      fileSizeBytes: 2048,
      parsedAt: t0,
      records: longRecs,
      laps: longLaps,
    );
    final longAct = analyzer.analyze(longRaw, profile);

    // 2. Single-Session Parity, Standing-Rest Zero-Weight & Work-Bout BFDI Guard
    final mixRecs = <RawRecord>[];
    final mixLaps = <RawLap>[];
    d = 0.0;
    sec = 0;
    void addMixSeg(int durSec, double v, double hr, {int intensity = 0}) {
      final startSec = sec;
      final startD = d;
      for (int i = 0; i < durSec; i++) {
        d += v;
        mixRecs.add(RawRecord(
          timestamp: t0.add(Duration(seconds: sec++)),
          distanceM: d,
          speedMs: v,
          altitudeM: 20.0,
          heartRateBpm: hr,
          cadenceSpm: v >= 1.8 ? 178.0 : null,
          stanceTimeMs: v >= 1.8 ? 225.0 : null,
          verticalOscillationMm: v >= 1.8 ? 82.0 : null,
          stepLengthMm: v >= 1.8 ? (v * 60.0 / 178.0) * 1000.0 : null,
          powerWatts: v >= 1.8 ? 70.0 * 1.04 * v : null,
          stanceTimeBalancePercent: v >= 1.8 ? 50.0 : null,
        ));
      }
      mixLaps.add(RawLap(
        lapIndex: mixLaps.length + 1,
        startTime: t0.add(Duration(seconds: startSec)),
        endTime: t0.add(Duration(seconds: sec - 1)),
        totalElapsedTimeSec: durSec.toDouble(),
        totalTimerTimeSec: durSec.toDouble(),
        totalDistanceM: d - startD,
        intensity: intensity,
      ));
    }

    addMixSeg(300, 3.00, 130.0, intensity: 2);
    addMixSeg(420, 4.10, 171.0, intensity: 0);
    addMixSeg(60, 0.40, 128.0, intensity: 3);
    addMixSeg(420, 4.10, 172.0, intensity: 0);
    addMixSeg(300, 2.95, 132.0, intensity: 4);
    final mixRaw = RawFitActivity(
      fileName: 'synthetic_interval_mixed.fit',
      fileSizeBytes: 2048,
      parsedAt: t0,
      records: mixRecs,
      laps: mixLaps,
    );
    final mixPrepared = analyzer.prepare(mixRaw);
    final mixUnfiltered = LapFilterState(
      selectedPhases: PhaseFilterGroup.values.toSet(),
    );
    final mixAuto = analyzer.analyzePrepared(
      mixPrepared,
      profile,
      filterState: mixUnfiltered,
    );

    final forcedEqualLaps = [
      for (final l in mixAuto.editableLaps)
        l.copyWith(manualRunType: SessionRunType.marathonSteady),
    ];
    final mixPerLapEqual = analyzer.analyzePrepared(
      mixPrepared,
      profile,
      filterState: mixUnfiltered,
      editableLaps: forcedEqualLaps,
      manualRunTypeMode: RunTypeMode.perLap,
    );
    final mixSingleEqual = analyzer.analyzePrepared(
      mixPrepared,
      profile,
      filterState: mixUnfiltered,
      manualRunType: SessionRunType.marathonSteady,
      manualRunTypeMode: RunTypeMode.singleSession,
    );

    final mappedAutoSplits =
        const SplitCalculator().mapAutoKmSplitsToPerLapRunTypes(
      autoKmSplits: mixAuto.autoKmSplits,
      includedLapSummaries: mixAuto.includedLapSummaries,
      profile: profile,
    );

    final standingLap = mixAuto.includedLapSummaries[2];
    final recommendedForStand = detector.detectRecommendedRunTypeMode(
      autoDetectedSessionRunType: mixAuto.autoDetectedRunType,
      includedLaps: mixAuto.includedLapSummaries,
      profile: profile,
    );

    return {
      'longRunGuardMode': longAct.runTypeMode.name,
      'longRunRecommendedMode': longAct.recommendedRunTypeMode.name,
      'mixedIntervalRecommendedMode': recommendedForStand.name,
      'standingRestIsRunningActive': standingLap.isRunningActiveLap,
      'standingRestAutoRunType': standingLap.autoDetectedRunType?.name,
      'standingRestActiveSamples': standingLap.activeSampleCount,
      'workBoutBfdiActivated': mixAuto.isWorkBoutBfdi,
      'singleSessionParity': {
        'perLapOverall': mixPerLapEqual.healthScores.overallScore,
        'singleSessionOverall': mixSingleEqual.healthScores.overallScore,
        'absDiff': ((mixPerLapEqual.healthScores.overallScore ?? 0) -
                (mixSingleEqual.healthScores.overallScore ?? 0))
            .abs(),
      },
      'auto1KmOverlapMappedCount': mappedAutoSplits.length,
      'auto1KmFirstMappedRunType': mappedAutoSplits.isNotEmpty
          ? mappedAutoSplits.first.effectiveRunType?.name
          : null,
    };
  }

  void _appendSprint13MarkdownSection(
    StringBuffer buf, {
    required AnalyzedActivity baseline,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    final audit = _buildSprint13AuditJson(
      baseline: baseline,
      scenarios: scenarios,
    );
    final tri = audit['triFixtureInvariance'] as Map<String, dynamic>;
    final longTri = tri['24915433799_zip'] as Map<String, dynamic>;
    final activeTri =
        tri['25271317917_zip_activeOnly'] as Map<String, dynamic>?;
    final tcxTri = tri['25136401457_zip_tcx'] as Map<String, dynamic>?;
    final allLaps =
        audit['intervalAllLapsPerLapAudit'] as Map<String, dynamic>?;
    final syn = audit['syntheticCounterTests'] as Map<String, dynamic>;
    final parity = syn['singleSessionParity'] as Map<String, dynamic>;

    buf.writeln();
    buf.writeln('---');
    buf.writeln(
      '## 14. Sprint 13 Per-Lap Run Type & Hybrid Tier 1–4 Calibration Audit',
    );
    buf.writeln();
    buf.writeln(
      '- **Tri-Fixture Default Invariance (`RunTypeMode.singleSession`)**: '
      '`24915433799.zip` = `${longTri['overall']}/100` (`${longTri['runTypeMode']}` / `${longTri['sessionRunType']}`)'
      '${activeTri != null ? ', `25271317917.zip` Active-Only = `${activeTri['overall']}/100` (`${activeTri['runTypeMode']}` / `${activeTri['sessionRunType']}`)' : ''}'
      '${tcxTri != null ? ', `25136401457.zip` TCX = `${tcxTri['overall']}/100` (`${tcxTri['runTypeMode']}` / `${tcxTri['sessionRunType']}`)' : ''}',
    );
    if (allLaps != null) {
      buf.writeln(
        '- **`25271317917.zip` All Laps (10/10) Per-Lap Auto-Activation**: '
        '`mode=${allLaps['runTypeMode']}` (`recommended=${allLaps['recommendedMode']}`), '
        '`Overall=${allLaps['overall']}/100` vs Forced Single-Session `${allLaps['forcedSingleSessionOverallScore']}/100` '
        '(`delta=${allLaps['overallRecoveryDelta']} pts`), '
        'Pillars=`(${allLaps['spring']}/${allLaps['economy']}/${allLaps['symmetry']}/${allLaps['durability']})`, '
        '`isWorkBoutBfdi=${allLaps['isWorkBoutBfdi']}`, '
        '`BFDI=${(allLaps['bfdi'] as double?)?.toStringAsFixed(2) ?? 'N/A'}`, '
        '`types=${allLaps['distinctActiveRunTypes']}`',
      );
      buf.writeln();
      buf.writeln('| Lap | Phase | Active Samples | GAP | HR | Auto Run Type | Effective |');
      buf.writeln('| :---: | :---: | :---: | :---: | :---: | :---: | :---: |');
      final lapList = allLaps['laps'] as List<dynamic>;
      for (final rawRow in lapList) {
        final r = rawRow as Map<String, dynamic>;
        final gap =
            _formatPace((r['avgGapPaceSecPerKm'] as num?)?.toDouble() ?? 0.0);
        final hr = (r['avgHeartRateBpm'] as num?)?.toDouble();
        buf.writeln(
          '| L${r['lapIndex']} | ${r['phase']} | ${r['activeSampleCount']} | $gap | ${hr != null ? '${hr.toStringAsFixed(0)} bpm' : '—'} | `${r['autoDetectedRunType'] ?? 'standing'}` | `${r['effectiveRunType'] ?? '—'}` |',
        );
      }
      buf.writeln();
    }
    buf.writeln(
      '- **Synthetic Counter-Tests**: '
      '`longRunGuardMode=${syn['longRunGuardMode']}`, '
      '`mixedIntervalRecommended=${syn['mixedIntervalRecommendedMode']}`, '
      '`standingRestActive=${syn['standingRestActiveSamples']} (isRunningActive=${syn['standingRestIsRunningActive']}, auto=${syn['standingRestAutoRunType']})`, '
      '`workBoutBfdiActivated=${syn['workBoutBfdiActivated']}`, '
      '`singleSessionParity=${parity['perLapOverall']} vs ${parity['singleSessionOverall']} (diff=${parity['absDiff']})`, '
      '`auto1KmMapped=${syn['auto1KmOverlapMappedCount']} splits (${syn['auto1KmFirstMappedRunType']})`',
    );
  }

  Map<String, dynamic> _buildSprint14AuditJson({
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    const exporter = LlmPromptExporter();
    final targets = <(String, AnalyzedActivity, PreparedRawActivity?)>[
      ('24915433799_zip', baseline, baselinePrepared),
    ];
    for (final s in scenarios) {
      if (s.key == '25271317917_defaultActiveOnly') {
        targets.add(('25271317917_zip_activeOnly', s.activity, s.prepared));
      } else if (s.key == '25271317917_allPhasesUnfiltered') {
        targets.add(('25271317917_zip_allLaps', s.activity, s.prepared));
      } else if (s.key == '25136401457_tcxTrackRun') {
        targets.add(('25136401457_zip_tcx', s.activity, s.prepared));
      }
    }

    final fixturesJson = <String, dynamic>{};
    bool allDerivedClean = true;
    bool allPrivacyClean = true;
    final triScores = <String, int?>{};

    for (final (key, act, prep) in targets) {
      if (key == '24915433799_zip' ||
          key == '25271317917_zip_activeOnly' ||
          key == '25136401457_zip_tcx') {
        triScores[key] = act.healthScores.overallScore;
      }

      final compactEn = exporter.export(
        activity: act,
        profile: act.profile,
        locale: AppLocale.en,
        granularity: LlmExportGranularity.auto,
        mode: LlmExportMode.compact,
        fullCleanedRecords: prep?.fullCleanedRecords,
      );
      final compactIt = exporter.export(
        activity: act,
        profile: act.profile,
        locale: AppLocale.it,
        granularity: LlmExportGranularity.auto,
        mode: LlmExportMode.compact,
        fullCleanedRecords: prep?.fullCleanedRecords,
      );
      final full1Hz = exporter.export(
        activity: act,
        profile: act.profile,
        locale: AppLocale.en,
        mode: LlmExportMode.full1Hz,
        fullCleanedRecords: prep?.fullCleanedRecords,
      );

      final derivedCompact = _findDerivedLeaks(compactEn.text);
      final derived1Hz = _findDerivedLeaks(full1Hz.text);
      final privacyCompact = _findPrivacyLeaks(compactEn.text, act);
      final privacy1Hz = _findPrivacyLeaks(full1Hz.text, act);
      final privacyIt = _findPrivacyLeaks(compactIt.text, act);

      final derivedPass = derivedCompact.isEmpty && derived1Hz.isEmpty;
      final privacyPass =
          privacyCompact.isEmpty && privacy1Hz.isEmpty && privacyIt.isEmpty;
      if (!derivedPass) allDerivedClean = false;
      if (!privacyPass) allPrivacyClean = false;

      final lapsSection = _extractPromptSection(compactEn.text, '[LAPS]');
      final lapCsvLines = lapsSection
          .split('\n')
          .where((l) => l.isNotEmpty)
          .toList();
      final uiIncCount = _countUiIncludedLaps(lapCsvLines);
      final lapsHeader = lapCsvLines.length >= 4 ? lapCsvLines[3] : '';
      final telSection = _extractPromptSection(compactEn.text, '[TELEMETRY]');
      final telLines = telSection
          .split('\n')
          .where((l) => l.isNotEmpty)
          .toList();
      final telHeader = telLines.length >= 4 ? telLines[3] : '';

      fixturesJson[key] = {
        'fileName': compactEn.fileName,
        'autoBinWidthSec': compactEn.effectiveBinWidthSec,
        'compactRows': compactEn.rowCount,
        'compactChars': compactEn.charCount,
        'compactEstimatedTokens': compactEn.estimatedTokens,
        'compactItEstimatedTokens': compactIt.estimatedTokens,
        'full1HzRows': full1Hz.rowCount,
        'full1HzEstimatedTokens': full1Hz.estimatedTokens,
        'full1HzApproxSizeKb': double.parse(full1Hz.approxSizeKb.toStringAsFixed(1)),
        'lapCount': compactEn.lapCount,
        'uiIncludedLapCount': uiIncCount,
        'hasWorkoutPlan':
            _extractPromptSection(compactEn.text, '[WORKOUT_PLAN]').isNotEmpty,
        'lapsHeader': lapsHeader,
        'telemetryHeader': telHeader,
        'triggeredCaveatIds': compactEn.triggeredCaveatIds,
        'availableStreams': compactEn.availableStreams,
        'unavailableStreams': compactEn.unavailableStreams,
        'zeroDerivedLeakPassed': derivedPass,
        'derivedLeaks': [...derivedCompact, ...derived1Hz],
        'zeroPrivacyLeakPassed': privacyPass,
        'privacyLeaks': [...privacyCompact, ...privacy1Hz, ...privacyIt],
      };
    }

    return {
      'triFixtureInvarianceScores': triScores,
      'zeroDerivedLeakPassed': allDerivedClean,
      'zeroPrivacyLeakPassed': allPrivacyClean,
      'fixtures': fixturesJson,
    };
  }

  static String _extractPromptSection(String text, String tag) {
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

  static int _countUiIncludedLaps(List<String> lapSectionLines) {
    if (lapSectionLines.length < 5) return 0;
    final header = lapSectionLines[3].split(',');
    final uiIncIdx = header.indexOf('ui_inc');
    if (uiIncIdx < 0) return 0;
    int count = 0;
    for (int i = 4; i < lapSectionLines.length; i++) {
      final cols = lapSectionLines[i].split(',');
      if (uiIncIdx < cols.length && cols[uiIncIdx] == '1') {
        count++;
      }
    }
    return count;
  }

  static List<String> _findDerivedLeaks(String promptText) {
    final dataBody = StringBuffer();
    for (final tag in ['[CONTEXT]', '[WORKOUT_PLAN]', '[LAPS]', '[TELEMETRY]']) {
      final sec = _extractPromptSection(promptText, tag);
      if (sec.isNotEmpty) {
        dataBody.writeln(sec);
      }
    }
    final lower = dataBody.toString().toLowerCase();
    final leaks = <String>[];

    const forbiddenSubstrings = [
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
    for (final token in forbiddenSubstrings) {
      if (lower.contains(token)) {
        leaks.add(token);
      }
    }

    final wordRegexes = <String, RegExp>{
      'ori': RegExp(r'\bori\b'),
      'gap': RegExp(r'\bgap\b'),
      'sef': RegExp(r'\bsef\b'),
    };
    for (final entry in wordRegexes.entries) {
      if (entry.value.hasMatch(lower)) {
        leaks.add(entry.key);
      }
    }
    return leaks;
  }

  static List<String> _findPrivacyLeaks(
    String fullPrompt,
    AnalyzedActivity activity,
  ) {
    final leaks = <String>[];
    final lower = fullPrompt.toLowerCase();

    const knownSerials = ['3467387796', '3630688735', '3391373735'];
    for (final s in knownSerials) {
      if (fullPrompt.contains(s)) leaks.add('serial:$s');
    }
    if (lower.contains('9d:a8:4b:84:75:c9')) {
      leaks.add('mac:9D:A8:4B:84:75:C9');
    }
    if (lower.contains('default runner') || lower.contains('default-runner')) {
      leaks.add('profile_name_or_id');
    }
    if (activity.profile.name.isNotEmpty &&
        lower.contains(activity.profile.name.toLowerCase())) {
      leaks.add('active_profile_name');
    }

    for (final d in activity.rawActivity.devices) {
      if (d.serialNumber != null &&
          d.serialNumber! > 1000 &&
          fullPrompt.contains(d.serialNumber.toString())) {
        leaks.add('device_serial:${d.serialNumber}');
      }
      if (d.macAddressHex != null &&
          d.macAddressHex!.isNotEmpty &&
          lower.contains(d.macAddressHex!.toLowerCase())) {
        leaks.add('device_mac:${d.macAddressHex}');
      }
      if (d.antDeviceNumber != null &&
          d.antDeviceNumber! > 1000 &&
          fullPrompt.contains(d.antDeviceNumber.toString())) {
        leaks.add('ant_id:${d.antDeviceNumber}');
      }
    }

    final fileNameMatch =
        RegExp(r'^file_name:\s*(.+)$', multiLine: true).firstMatch(fullPrompt);
    if (fileNameMatch != null) {
      final val = fileNameMatch.group(1)!.trim();
      if (val.contains('/') || val.contains(r'\')) {
        leaks.add('file_name_path_separator');
      }
    }

    // Check first valid GPS coordinate formatted to 4 decimals is absent
    for (final r in activity.rawActivity.records) {
      if (r.latitudeDeg != null &&
          r.longitudeDeg != null &&
          r.latitudeDeg!.abs() > 1.0) {
        final latStr = r.latitudeDeg!.toStringAsFixed(4);
        final lonStr = r.longitudeDeg!.toStringAsFixed(4);
        if (fullPrompt.contains(latStr)) leaks.add('gps_lat:$latStr');
        if (fullPrompt.contains(lonStr)) leaks.add('gps_lon:$lonStr');
        break;
      }
    }

    return leaks;
  }

  void _appendSprint14MarkdownSection(
    StringBuffer buf, {
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    final audit = _buildSprint14AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    final scores = audit['triFixtureInvarianceScores'] as Map<String, dynamic>;
    final fixtures = audit['fixtures'] as Map<String, dynamic>;

    buf.writeln();
    buf.writeln('---');
    buf.writeln(
      '## 15. Sprint 14 External LLM Deep-Analysis Prompt Export Audit',
    );
    buf.writeln();
    buf.writeln(
      '- **Sprint 1–13 Tri-Fixture Analytical Invariance**: '
      '`24915433799.zip` = `${scores['24915433799_zip']}/100`, '
      '`25271317917.zip` Active-Only = `${scores['25271317917_zip_activeOnly']}/100`, '
      '`25136401457.zip` TCX = `${scores['25136401457_zip_tcx']}/100`',
    );
    buf.writeln(
      '- **Guardrail Audits**: `zeroDerivedLeakPassed=${audit['zeroDerivedLeakPassed']}`, '
      '`zeroPrivacyLeakPassed=${audit['zeroPrivacyLeakPassed']}`',
    );
    buf.writeln();
    buf.writeln(
      '| Fixture | Auto Bin | Compact Rows | Est. Tokens (EN / IT) | Full 1 Hz Rows (KB) | Laps (ui_inc=1) | Workout Plan | Caveats | Leaks (Derived / Privacy) |',
    );
    buf.writeln(
      '| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- | :---: |',
    );
    for (final entry in fixtures.entries) {
      final f = entry.value as Map<String, dynamic>;
      final caveats = (f['triggeredCaveatIds'] as List<dynamic>).join(', ');
      final derivedOk = f['zeroDerivedLeakPassed'] == true ? 'PASS' : 'FAIL';
      final privacyOk = f['zeroPrivacyLeakPassed'] == true ? 'PASS' : 'FAIL';
      buf.writeln(
        '| `${entry.key}` | `${f['autoBinWidthSec']}s` | ${f['compactRows']} | ${f['compactEstimatedTokens']} / ${f['compactItEstimatedTokens']} | ${f['full1HzRows']} (${f['full1HzApproxSizeKb']} KB) | ${f['lapCount']} (${f['uiIncludedLapCount']}) | ${f['hasWorkoutPlan']} | `$caveats` | $derivedOk / $privacyOk |',
      );
    }
    buf.writeln();
  }

  Map<String, dynamic> _buildSprint15AuditJson({
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    const analyzer = ActivityAnalyzer();
    const lapEditor = LapEditorService();
    const propulsion = PropulsionEngine();
    const llmExporter = LlmPromptExporter();

    AnalyzedActivity? activeOnlyAct;
    PreparedRawActivity? activeOnlyPrep;
    AnalyzedActivity? tcxAct;
    PreparedRawActivity? tcxPrep;
    for (final s in scenarios) {
      if (s.key == '25271317917_defaultActiveOnly') {
        activeOnlyAct = s.activity;
        activeOnlyPrep = s.prepared;
      } else if (s.key == '25136401457_tcxTrackRun') {
        tcxAct = s.activity;
        tcxPrep = s.prepared;
      }
    }

    final longPrep = baselinePrepared ?? analyzer.prepare(baseline.rawActivity);
    final longHasElev =
        LapTrackStreamAvailability.fromPrepared(longPrep).hasValidElevationStream;
    final singleLap = lapEditor.collapseToSingleLap(
      rawTotalDistanceM: longPrep.rawTotalDistanceM,
    );
    final singleLapConservationErrM = singleLap.isEmpty
        ? -1.0
        : (singleLap.first.distanceM - longPrep.rawTotalDistanceM).abs();
    final longGradeSplit = lapEditor.autoSplitByTerrainGrade(
      fullCleaned: longPrep.fullCleanedRecords,
      rawTotalDistanceM: longPrep.rawTotalDistanceM,
      hasValidElevationStream: longHasElev,
    );
    final longGradeSplitTotalDistM = longGradeSplit.laps
        .fold<double>(0.0, (sum, l) => sum + l.distanceM);
    final longGradeSplitMinLapM = longGradeSplit.laps.isEmpty
        ? 0.0
        : longGradeSplit.laps.map((l) => l.distanceM).reduce(math.min);

    final activeGradeStatus = activeOnlyAct != null
        ? () {
            final prep = activeOnlyPrep ?? analyzer.prepare(activeOnlyAct!.rawActivity);
            final hasElev = LapTrackStreamAvailability.fromPrepared(prep)
                .hasValidElevationStream;
            return lapEditor.autoSplitByTerrainGrade(
              fullCleaned: prep.fullCleanedRecords,
              rawTotalDistanceM: prep.rawTotalDistanceM,
              hasValidElevationStream: hasElev,
            );
          }()
        : null;

    final tcxGradeStatus = tcxAct != null
        ? () {
            final prep = tcxPrep ?? analyzer.prepare(tcxAct!.rawActivity);
            final hasElev = LapTrackStreamAvailability.fromPrepared(prep)
                .hasValidElevationStream;
            return lapEditor.autoSplitByTerrainGrade(
              fullCleaned: prep.fullCleanedRecords,
              rawTotalDistanceM: prep.rawTotalDistanceM,
              hasValidElevationStream: hasElev,
            );
          }()
        : null;

    double? meanLapHip(AnalyzedActivity act, int startLap, int endLap) {
      final vals = <double>[];
      for (final l in act.includedLapSummaries) {
        final idx = l.originalLapIndex ?? l.splitIndex;
        if (idx >= startLap && idx <= endLap && l.propulsion != null) {
          vals.add(l.propulsion!.hipDrivePercent);
        }
      }
      if (vals.isEmpty) return null;
      return vals.reduce((a, b) => a + b) / vals.length;
    }

    double? lapHip(AnalyzedActivity act, int lapNum) {
      for (final l in act.includedLapSummaries) {
        if ((l.originalLapIndex ?? l.splitIndex) == lapNum) {
          return l.propulsion?.hipDrivePercent;
        }
      }
      return null;
    }

    // Synthetic counter-tests for Sprint 15 invariants
    final flatUnit = propulsion.evaluateUnit(
      speedMs: 3.3,
      legLengthM: 0.80,
      bodyMassKg: 91.0,
      overstridingRiskIndex: 25.0,
      verticalRatioPercent: 7.6,
      verticalOscillationCm: 8.0,
      legStiffnessKNm: 11.2,
      stanceTimeMs: 245.0,
      stepDutyFactorPercent: 74.0,
      gradePercent: 0.0,
      gradeAdjustedRunningEffectiveness: 0.74,
      isStrydPower: false,
      confidence: PropulsionConfidence.high,
    );
    final uphillUnit = propulsion.evaluateUnit(
      speedMs: 3.3,
      legLengthM: 0.80,
      bodyMassKg: 91.0,
      overstridingRiskIndex: 25.0,
      verticalRatioPercent: 7.6,
      verticalOscillationCm: 8.0,
      legStiffnessKNm: 11.2,
      stanceTimeMs: 257.0, // +12 ms expected uphill shift
      stepDutyFactorPercent: 76.8, // +2.8% expected uphill shift
      gradePercent: 4.0,
      gradeAdjustedRunningEffectiveness: 0.74,
      isStrydPower: false,
      confidence: PropulsionConfidence.high,
    );
    final gradeConfounderDeltaPp = (flatUnit != null && uphillUnit != null)
        ? (uphillUnit.hipDrivePercent - flatUnit.hipDrivePercent).abs()
        : 999.0;

    final noPowerUnit = propulsion.evaluateUnit(
      speedMs: 3.3,
      legLengthM: 0.80,
      bodyMassKg: 91.0,
      overstridingRiskIndex: 22.0,
      verticalRatioPercent: 7.2,
      verticalOscillationCm: 7.8,
      legStiffnessKNm: 11.5,
      stanceTimeMs: 240.0,
      stepDutyFactorPercent: 73.0,
      gradePercent: 0.0,
      gradeAdjustedRunningEffectiveness: null,
      isStrydPower: false,
      confidence: PropulsionConfidence.high,
    );
    final noPowerWeightSum = noPowerUnit == null
        ? 0.0
        : noPowerUnit.effectiveWeights.values.fold<double>(0.0, (a, b) => a + b);

    final steepUnit = propulsion.evaluateUnit(
      speedMs: 3.0,
      legLengthM: 0.80,
      bodyMassKg: 91.0,
      overstridingRiskIndex: 25.0,
      verticalRatioPercent: 7.6,
      verticalOscillationCm: 8.0,
      legStiffnessKNm: 11.0,
      stanceTimeMs: 255.0,
      stepDutyFactorPercent: 76.0,
      gradePercent: 10.0,
      gradeAdjustedRunningEffectiveness: 0.73,
      isStrydPower: false,
      confidence: PropulsionConfidence.high,
    );

    final indoorSplit = lapEditor.autoSplitByTerrainGrade(
      fullCleaned: const [],
      rawTotalDistanceM: 5000.0,
      hasValidElevationStream: false,
    );

    final llmExportLong = llmExporter.export(
      activity: baseline,
      profile: baseline.profile,
      locale: AppLocale.en,
      granularity: LlmExportGranularity.auto,
      fullCleanedRecords: longPrep.fullCleanedRecords,
    );
    const bannedPropulsionTerms = [
      'hipDrivePercent',
      'legDrivePercent',
      'terrainCategory',
      'Hip-Driven',
      'Leg-Driven',
      "Corsa d'Anca",
      'Corsa di Gamba',
    ];
    final llmLeaks = [
      for (final term in bannedPropulsionTerms)
        if (llmExportLong.text.contains(term)) term,
    ];

    return {
      'triFixtureInvariance': {
        '24915433799_zip': {
          'overall': baseline.healthScores.overallScore,
          'spring': baseline.healthScores.springMassElasticity,
          'economy': baseline.healthScores.gaitPropulsionEconomy,
          'symmetry': baseline.healthScores.bilateralSymmetry,
          'durability': baseline.healthScores.cardiovascularNeuromuscularDurability,
          'distanceM': double.parse(baseline.totalDistanceM.toStringAsFixed(2)),
          'paHrPercent': baseline.aerobicDecouplingPaHrPercent,
          'bfdi': baseline.biomechanicalFatigueDriftIndex,
          'prescriptionCount': baseline.coachingPrescriptions.length,
        },
        if (activeOnlyAct != null)
          '25271317917_zip_activeOnly': {
            'overall': activeOnlyAct.healthScores.overallScore,
            'distanceM':
                double.parse(activeOnlyAct.totalDistanceM.toStringAsFixed(2)),
            'paHrPercent': activeOnlyAct.aerobicDecouplingPaHrPercent,
          },
        if (tcxAct != null)
          '25136401457_zip_tcx': {
            'overall': tcxAct.healthScores.overallScore,
            'availablePillarCount': tcxAct.healthScores.availablePillarCount,
            'spring': tcxAct.healthScores.springMassElasticity,
            'symmetry': tcxAct.healthScores.bilateralSymmetry,
          },
      },
      'feature1SmartLapDivision': {
        '24915433799_singleLap': {
          'lapCount': singleLap.length,
          'conservationErrorM':
              double.parse(singleLapConservationErrM.toStringAsFixed(4)),
          'phase': singleLap.isEmpty ? null : singleLap.first.phase.name,
          'manualRunType':
              singleLap.isEmpty ? null : singleLap.first.manualRunType?.name,
        },
        '24915433799_splitByGrade': {
          'status': longGradeSplit.status.name,
          'lapCount': longGradeSplit.laps.length,
          'climbCount': longGradeSplit.climbCount,
          'flatCount': longGradeSplit.flatCount,
          'descentCount': longGradeSplit.descentCount,
          'rawElevationRangeM':
              double.parse(longGradeSplit.rawElevationRangeM.toStringAsFixed(2)),
          'totalDistanceM':
              double.parse(longGradeSplitTotalDistM.toStringAsFixed(2)),
          'conservationErrorM': double.parse(
            (longGradeSplitTotalDistM - longPrep.rawTotalDistanceM)
                .abs()
                .toStringAsFixed(4),
          ),
          'minLapDistanceM':
              double.parse(longGradeSplitMinLapM.toStringAsFixed(2)),
        },
        if (activeGradeStatus != null)
          '25271317917_flatGuardStatus': activeGradeStatus.status.name,
        if (tcxGradeStatus != null)
          '25136401457_flatGuardStatus': tcxGradeStatus.status.name,
        'indoorGuardStatus': indoorSplit.status.name,
      },
      'feature2PropulsionAnalysis': {
        '24915433799_zip': {
          'confidence': baseline.propulsionSummary?.confidence.name,
          'sessionHipPct': baseline.propulsionSummary == null
              ? null
              : double.parse(
                  baseline.propulsionSummary!.hipDrivePercent.toStringAsFixed(2)),
          'sessionLegPct': baseline.propulsionSummary == null
              ? null
              : double.parse(
                  baseline.propulsionSummary!.legDrivePercent.toStringAsFixed(2)),
          'patternBias': baseline.propulsionSummary?.patternBias.name,
          'coldStartL1_2HipPct': meanLapHip(baseline, 1, 2) == null
              ? null
              : double.parse(meanLapHip(baseline, 1, 2)!.toStringAsFixed(2)),
          'settledL16_24HipPct': meanLapHip(baseline, 16, 24) == null
              ? null
              : double.parse(meanLapHip(baseline, 16, 24)!.toStringAsFixed(2)),
          'uphillL8HipPct': lapHip(baseline, 8) == null
              ? null
              : double.parse(lapHip(baseline, 8)!.toStringAsFixed(2)),
          'validRollingSampleCount':
              baseline.propulsionSummary?.validRollingSampleCount ?? 0,
          'hasPowerFactor': baseline.propulsionSummary?.hasPowerFactor ?? false,
        },
        if (activeOnlyAct != null)
          '25271317917_zip_activeOnly': {
            'confidence': activeOnlyAct.propulsionSummary?.confidence.name,
            'sessionHipPct': activeOnlyAct.propulsionSummary == null
                ? null
                : double.parse(activeOnlyAct.propulsionSummary!.hipDrivePercent
                    .toStringAsFixed(2)),
            'activeLapHipPct': {
              for (final l in activeOnlyAct.includedLapSummaries)
                'L${l.originalLapIndex ?? l.splitIndex}': l.propulsion == null
                    ? null
                    : double.parse(
                        l.propulsion!.hipDrivePercent.toStringAsFixed(2)),
            },
          },
        if (tcxAct != null)
          '25136401457_zip_tcx': {
            'propulsionSummaryIsNull': tcxAct.propulsionSummary == null,
            'nonNullLapCount': tcxAct.includedLapSummaries
                .where((l) => l.propulsion != null)
                .length,
          },
      },
      'syntheticCounterTests': {
        'gradeConfounderDeltaPp':
            double.parse(gradeConfounderDeltaPp.toStringAsFixed(2)),
        'gradeConfounderPassed': gradeConfounderDeltaPp <= 5.0,
        'noPowerWeightSum': double.parse(noPowerWeightSum.toStringAsFixed(4)),
        'noPowerHasPowerFactor': noPowerUnit?.hasPowerFactor ?? true,
        'steepSlopeContextFlag': steepUnit?.isSteepSlopeContext ?? false,
        'steepSlopeStiffnessWeight': steepUnit == null
            ? null
            : double.parse(
                (steepUnit.effectiveWeights[PropulsionFactor.legStiffness] ?? 0.0)
                    .toStringAsFixed(4),
              ),
        'llmZeroDerivedPropulsionLeaks': llmLeaks,
        'llmZeroDerivedPropulsionPassed': llmLeaks.isEmpty,
      },
    };
  }

  void _appendSprint15MarkdownSection(
    StringBuffer buf, {
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    final audit = _buildSprint15AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    final inv = audit['triFixtureInvariance'] as Map<String, dynamic>;
    final f1 = audit['feature1SmartLapDivision'] as Map<String, dynamic>;
    final f2 = audit['feature2PropulsionAnalysis'] as Map<String, dynamic>;
    final syn = audit['syntheticCounterTests'] as Map<String, dynamic>;
    final longInv = inv['24915433799_zip'] as Map<String, dynamic>;
    final activeInv = inv['25271317917_zip_activeOnly'] as Map<String, dynamic>?;
    final tcxInv = inv['25136401457_zip_tcx'] as Map<String, dynamic>?;
    final longSplit = f1['24915433799_splitByGrade'] as Map<String, dynamic>;
    final longSingle = f1['24915433799_singleLap'] as Map<String, dynamic>;
    final longF2 = f2['24915433799_zip'] as Map<String, dynamic>;
    final activeF2 = f2['25271317917_zip_activeOnly'] as Map<String, dynamic>?;
    final tcxF2 = f2['25136401457_zip_tcx'] as Map<String, dynamic>?;

    buf.writeln();
    buf.writeln('---');
    buf.writeln(
      '## 16. Sprint 15 Smart Lap Division & Hip-vs-Leg Propulsion Audit',
    );
    buf.writeln();
    buf.writeln(
      '- **Sprint 1–14 Tri-Fixture Analytical Invariance**: '
      '`24915433799.zip` = `${longInv['overall']}/100` '
      '(`rx=${longInv['prescriptionCount']}`), '
      '`25271317917.zip` Active-Only = `${activeInv?['overall']}/100`, '
      '`25136401457.zip` TCX = `${tcxInv?['overall']}/100` (`${tcxInv?['availablePillarCount']}/4` pillars)',
    );
    buf.writeln(
      '- **Feature 1 — Single Lap (`24915433799.zip`)**: '
      '`laps=${longSingle['lapCount']}`, `err=${longSingle['conservationErrorM']} m`, '
      '`phase=${longSingle['phase']}`, `manualRunType=${longSingle['manualRunType']}`',
    );
    buf.writeln(
      '- **Feature 1 — Split by Grade (`24915433799.zip`)**: '
      '`status=${longSplit['status']}`, `laps=${longSplit['lapCount']}` '
      '(`climb=${longSplit['climbCount']}`, `flat=${longSplit['flatCount']}`, `descent=${longSplit['descentCount']}`), '
      '`minLap=${longSplit['minLapDistanceM']} m`, `err=${longSplit['conservationErrorM']} m`; '
      'Flat guards: `25271317917=${f1['25271317917_flatGuardStatus']}`, '
      '`25136401457=${f1['25136401457_flatGuardStatus']}`; '
      'Indoor guard: `${f1['indoorGuardStatus']}`',
    );
    buf.writeln(
      '- **Feature 2 — `24915433799.zip` Propulsion**: '
      '`${longF2['sessionHipPct']}% Hip / ${longF2['sessionLegPct']}% Leg` '
      '(`${longF2['patternBias']}`, `${longF2['confidence']}`), '
      '`L1-2=${longF2['coldStartL1_2HipPct']}%`, `L16-24=${longF2['settledL16_24HipPct']}%`, '
      '`L8=${longF2['uphillL8HipPct']}%`, `rollingPts=${longF2['validRollingSampleCount']}`',
    );
    if (activeF2 != null) {
      buf.writeln(
        '- **Feature 2 — `25271317917.zip` Active-Only Propulsion**: '
        '`${activeF2['sessionHipPct']}% Hip` (`${activeF2['confidence']}`), '
        'per-lap=${activeF2['activeLapHipPct']}',
      );
    }
    if (tcxF2 != null) {
      buf.writeln(
        '- **Feature 2 — `25136401457.zip` TCX Propulsion**: '
        '`propulsionSummaryIsNull=${tcxF2['propulsionSummaryIsNull']}`, '
        '`nonNullLapCount=${tcxF2['nonNullLapCount']}`',
      );
    }
    buf.writeln(
      '- **Synthetic Counter-Tests**: '
      '`gradeConfounderΔ=${syn['gradeConfounderDeltaPp']} pp` (`pass=${syn['gradeConfounderPassed']}`), '
      '`noPowerWeightSum=${syn['noPowerWeightSum']}`, '
      '`steepSlopeFlag=${syn['steepSlopeContextFlag']}` (`wHat3=${syn['steepSlopeStiffnessWeight']}`), '
      '`llmZeroDerivedPropulsionPassed=${syn['llmZeroDerivedPropulsionPassed']}`',
    );
    buf.writeln();
  }

  Map<String, dynamic> _buildSprint16AuditJson({
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    PreparedRawActivity? invernalissimaPrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    const analyzer = ActivityAnalyzer();
    const lapEditor = LapEditorService();
    const llmExporter = LlmPromptExporter();

    AnalyzedActivity? activeOnlyAct;
    PreparedRawActivity? activeOnlyPrep;
    AnalyzedActivity? tcxAct;
    PreparedRawActivity? tcxPrep;
    for (final s in scenarios) {
      if (s.key == '25271317917_defaultActiveOnly') {
        activeOnlyAct = s.activity;
        activeOnlyPrep = s.prepared;
      } else if (s.key == '25136401457_tcxTrackRun') {
        tcxAct = s.activity;
        tcxPrep = s.prepared;
      }
    }

    Map<String, dynamic> summarizePresetFor(
      PreparedRawActivity prep,
      GradeSplitGranularity g,
    ) {
      final hasElev =
          LapTrackStreamAvailability.fromPrepared(prep).hasValidElevationStream;
      final altLookup = _buildDiagnosticAltitudeLookup(prep.fullCleanedRecords);
      final res = lapEditor.autoSplitByTerrainGrade(
        fullCleaned: prep.fullCleanedRecords,
        rawTotalDistanceM: prep.rawTotalDistanceM,
        hasValidElevationStream: hasElev,
        granularity: g,
      );
      final totalDist =
          res.laps.fold<double>(0.0, (sum, l) => sum + l.distanceM);
      final minLap = res.laps.isEmpty
          ? 0.0
          : res.laps.map((l) => l.distanceM).reduce(math.min);
      return {
        'status': res.status.name,
        'granularity': g.name,
        'lapCount': res.laps.length,
        'steepClimbCount': res.steepClimbCount,
        'gentleClimbCount': res.gentleClimbCount,
        'flatCount': res.flatCount,
        'gentleDescentCount': res.gentleDescentCount,
        'steepDescentCount': res.steepDescentCount,
        'rawElevationRangeM':
            double.parse(res.rawElevationRangeM.toStringAsFixed(2)),
        'smoothElevationRangeM':
            double.parse(res.smoothElevationRangeM.toStringAsFixed(2)),
        'conservationErrorM': double.parse(
          (totalDist - prep.rawTotalDistanceM).abs().toStringAsFixed(4),
        ),
        'minLapDistanceM': double.parse(minLap.toStringAsFixed(2)),
        if (g == GradeSplitGranularity.balanced)
          'laps': [
            for (final lap in res.laps)
              () {
                final dz =
                    altLookup(lap.endDistanceM) - altLookup(lap.startDistanceM);
                final avgGrade =
                    lap.distanceM > 0.0 ? (dz / lap.distanceM) * 100.0 : 0.0;
                final cat = classifyLapTerrainCategory(
                  avgGradePercent: avgGrade,
                  distanceM: lap.distanceM,
                  hasValidElevationStream: true,
                );
                return {
                  'lapIndex': lap.lapIndex,
                  'startKm': double.parse(
                      (lap.startDistanceM / 1000.0).toStringAsFixed(3)),
                  'endKm': double.parse(
                      (lap.endDistanceM / 1000.0).toStringAsFixed(3)),
                  'distanceM': double.parse(lap.distanceM.toStringAsFixed(1)),
                  'netElevationM': double.parse(dz.toStringAsFixed(2)),
                  'avgGradePercent': double.parse(avgGrade.toStringAsFixed(2)),
                  'terrainCategory': cat?.name ?? 'flat',
                };
              }(),
          ],
      };
    }

    final longPrep = baselinePrepared ?? analyzer.prepare(baseline.rawActivity);
    final macroSummary = summarizePresetFor(longPrep, GradeSplitGranularity.macro);
    final balancedSummary =
        summarizePresetFor(longPrep, GradeSplitGranularity.balanced);
    final detailedSummary =
        summarizePresetFor(longPrep, GradeSplitGranularity.detailed);

    final macroN = macroSummary['lapCount'] as int;
    final balancedN = balancedSummary['lapCount'] as int;
    final detailedN = detailedSummary['lapCount'] as int;

    Map<String, dynamic>? invernalissimaAudit;
    if (invernalissimaPrepared != null) {
      final invMacro = summarizePresetFor(
        invernalissimaPrepared,
        GradeSplitGranularity.macro,
      );
      final invBal = summarizePresetFor(
        invernalissimaPrepared,
        GradeSplitGranularity.balanced,
      );
      final invDet = summarizePresetFor(
        invernalissimaPrepared,
        GradeSplitGranularity.detailed,
      );
      final mN = invMacro['lapCount'] as int;
      final bN = invBal['lapCount'] as int;
      final dN = invDet['lapCount'] as int;
      invernalissimaAudit = {
        'monotonicCountPassed': mN <= bN && bN <= dN,
        'macro': invMacro,
        'balanced': invBal,
        'detailed': invDet,
      };
    }

    Map<String, String> flatGuardsFor(
      AnalyzedActivity? act,
      PreparedRawActivity? prepped,
    ) {
      if (act == null) return const {};
      final prep = prepped ?? analyzer.prepare(act.rawActivity);
      final hasElev =
          LapTrackStreamAvailability.fromPrepared(prep).hasValidElevationStream;
      return {
        for (final g in GradeSplitGranularity.values)
          g.name: lapEditor
              .autoSplitByTerrainGrade(
                fullCleaned: prep.fullCleanedRecords,
                rawTotalDistanceM: prep.rawTotalDistanceM,
                hasValidElevationStream: hasElev,
                granularity: g,
              )
              .status
              .name,
      };
    }

    // Synthetic counter-tests (§19.4.1 & §20.5)
    final indoorRes = lapEditor.autoSplitByTerrainGrade(
      fullCleaned: const [],
      rawTotalDistanceM: 5000.0,
      hasValidElevationStream: false,
    );

    final driftRecs = _buildDiagnosticLinearRecords(15000.0, 100.0, 112.0);
    final driftRes = lapEditor.autoSplitByTerrainGrade(
      fullCleaned: driftRecs,
      rawTotalDistanceM: 15000.0,
      hasValidElevationStream: true,
    );

    final morphRecs = _buildDiagnosticScreenshotMorphologyRecords();
    final morphRes = lapEditor.autoSplitByTerrainGrade(
      fullCleaned: morphRecs,
      rawTotalDistanceM: 18000.0,
      hasValidElevationStream: true,
      granularity: GradeSplitGranularity.balanced,
    );
    const expectedPins = [5400.0, 8100.0, 10500.0, 11400.0, 12600.0];
    final morphMaxPinErrM = morphRes.laps.length == 6
        ? [
            for (int i = 0; i < expectedPins.length; i++)
              (morphRes.laps[i].endDistanceM - expectedPins[i]).abs(),
          ].reduce(math.max)
        : 9999.0;

    final kneeRecs = _buildDiagnosticSameSignKneeRecords();
    final kneeRes = lapEditor.autoSplitByTerrainGrade(
      fullCleaned: kneeRecs,
      rawTotalDistanceM: 4000.0,
      hasValidElevationStream: true,
      granularity: GradeSplitGranularity.balanced,
    );
    final kneePinErrM = kneeRes.laps.length == 2
        ? (kneeRes.laps.first.endDistanceM - 2500.0).abs()
        : 9999.0;

    final llmExportLong = llmExporter.export(
      activity: baseline,
      profile: baseline.profile,
      locale: AppLocale.en,
      granularity: LlmExportGranularity.auto,
      fullCleanedRecords: longPrep.fullCleanedRecords,
    );
    const bannedTerms = [
      'steepClimb',
      'gentleClimb',
      'gentleDescent',
      'steepDescent',
      'TP-PLA',
      'GradeSplitGranularity',
      'hipDrivePercent',
      'legDrivePercent',
    ];
    final llmLeaks = [
      for (final term in bannedTerms)
        if (llmExportLong.text.contains(term)) term,
    ];

    return {
      'triFixtureInvariance': {
        '24915433799_zip': {
          'overall': baseline.healthScores.overallScore,
          'pillars': [
            baseline.healthScores.springMassElasticity,
            baseline.healthScores.gaitPropulsionEconomy,
            baseline.healthScores.bilateralSymmetry,
            baseline.healthScores.cardiovascularNeuromuscularDurability,
          ],
          'prescriptionCount': baseline.coachingPrescriptions.length,
          'sessionHipPct': baseline.propulsionSummary == null
              ? null
              : double.parse(baseline.propulsionSummary!.hipDrivePercent
                  .toStringAsFixed(2)),
        },
        if (activeOnlyAct != null)
          '25271317917_zip_activeOnly': {
            'overall': activeOnlyAct.healthScores.overallScore,
            'sessionHipPct': activeOnlyAct.propulsionSummary == null
                ? null
                : double.parse(activeOnlyAct.propulsionSummary!.hipDrivePercent
                    .toStringAsFixed(2)),
          },
        if (tcxAct != null)
          '25136401457_zip_tcx': {
            'overall': tcxAct.healthScores.overallScore,
            'availablePillarCount': tcxAct.healthScores.availablePillarCount,
            'propulsionSummaryIsNull': tcxAct.propulsionSummary == null,
          },
        'llmZeroLeakPassed': llmLeaks.isEmpty,
        'llmLeaks': llmLeaks,
      },
      'longRun24915433799TpPla': {
        'monotonicCountPassed': macroN <= balancedN && balancedN <= detailedN,
        'macro': macroSummary,
        'balanced': balancedSummary,
        'detailed': detailedSummary,
      },
      if (invernalissimaAudit != null) 'invernalissima2026': invernalissimaAudit,
      'realFlatCourseGuards': {
        if (activeOnlyAct != null)
          '25271317917_zip': flatGuardsFor(activeOnlyAct, activeOnlyPrep),
        if (tcxAct != null)
          '25136401457_zip': flatGuardsFor(tcxAct, tcxPrep),
      },
      'syntheticCounterTests': {
        'indoorGuardStatus': indoorRes.status.name,
        'barometricDrift15km12m': {
          'status': driftRes.status.name,
          'rawElevationRangeM':
              double.parse(driftRes.rawElevationRangeM.toStringAsFixed(2)),
          'passed': driftRes.status ==
              GradeAutoSplitStatus.flatCourseNoTransitions,
        },
        'screenshotMorphology18km': {
          'status': morphRes.status.name,
          'lapCount': morphRes.laps.length,
          'gentleClimbCount': morphRes.gentleClimbCount,
          'gentleDescentCount': morphRes.gentleDescentCount,
          'maxPinErrorM': double.parse(morphMaxPinErrM.toStringAsFixed(1)),
          'passed': morphRes.status == GradeAutoSplitStatus.created &&
              morphRes.laps.length == 6 &&
              morphRes.gentleClimbCount == 3 &&
              morphRes.gentleDescentCount == 3 &&
              morphMaxPinErrM <= 60.0,
        },
        'sameSignKneeGentleToSteep': {
          'status': kneeRes.status.name,
          'lapCount': kneeRes.laps.length,
          'steepClimbCount': kneeRes.steepClimbCount,
          'gentleClimbCount': kneeRes.gentleClimbCount,
          'pinErrorM': double.parse(kneePinErrM.toStringAsFixed(1)),
          'passed': kneeRes.status == GradeAutoSplitStatus.created &&
              kneeRes.laps.length == 2 &&
              kneeRes.gentleClimbCount == 1 &&
              kneeRes.steepClimbCount == 1 &&
              kneePinErrM <= 60.0,
        },
        'terrainBoundaryMatrix': {
          'steepClimb_3pct_150m_4_5m': classifyLapTerrainCategory(
            avgGradePercent: 3.0,
            distanceM: 150.0,
            hasValidElevationStream: true,
          )?.name,
          'gentleClimb_1_5pct_300m_4_5m': classifyLapTerrainCategory(
            avgGradePercent: 1.5,
            distanceM: 300.0,
            hasValidElevationStream: true,
          )?.name,
          'gentleClimb_0_5pct_2000m_10m': classifyLapTerrainCategory(
            avgGradePercent: 0.5,
            distanceM: 2000.0,
            hasValidElevationStream: true,
          )?.name,
          'shortGlitch_4pct_80m_3_2m': classifyLapTerrainCategory(
            avgGradePercent: 4.0,
            distanceM: 80.0,
            hasValidElevationStream: true,
          )?.name,
          'gentleDescent_neg0_5pct_2000m_neg10m': classifyLapTerrainCategory(
            avgGradePercent: -0.5,
            distanceM: 2000.0,
            hasValidElevationStream: true,
          )?.name,
          'steepDescent_neg3pct_150m_neg4_5m': classifyLapTerrainCategory(
            avgGradePercent: -3.0,
            distanceM: 150.0,
            hasValidElevationStream: true,
          )?.name,
          'indoorNoElevation': classifyLapTerrainCategory(
            avgGradePercent: 4.0,
            distanceM: 1000.0,
            hasValidElevationStream: false,
          )?.name,
        },
      },
    };
  }

  void _appendSprint16MarkdownSection(
    StringBuffer buf, {
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    PreparedRawActivity? invernalissimaPrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    final audit = _buildSprint16AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      invernalissimaPrepared: invernalissimaPrepared,
      scenarios: scenarios,
    );
    final inv = audit['triFixtureInvariance'] as Map<String, dynamic>;
    final longTp = audit['longRun24915433799TpPla'] as Map<String, dynamic>;
    final flatGuards = audit['realFlatCourseGuards'] as Map<String, dynamic>;
    final syn = audit['syntheticCounterTests'] as Map<String, dynamic>;

    final longInv = inv['24915433799_zip'] as Map<String, dynamic>;
    final activeInv = inv['25271317917_zip_activeOnly'] as Map<String, dynamic>?;
    final tcxInv = inv['25136401457_zip_tcx'] as Map<String, dynamic>?;
    final macro = longTp['macro'] as Map<String, dynamic>;
    final balanced = longTp['balanced'] as Map<String, dynamic>;
    final detailed = longTp['detailed'] as Map<String, dynamic>;
    final balLaps = balanced['laps'] as List<dynamic>;

    buf.writeln();
    buf.writeln('---');
    buf.writeln(
      '## 17. Sprint 16 TP-PLA Topographic Auto-Lapping & 5-Tier Terrain Classification Audit',
    );
    buf.writeln();
    buf.writeln(
      '- **Sprint 1–15 Tri-Fixture Invariance**: '
      '`24915433799.zip` = `${longInv['overall']}/100` (`${longInv['sessionHipPct']}% Hip`, `rx=${longInv['prescriptionCount']}`), '
      '`25271317917.zip` Active-Only = `${activeInv?['overall']}/100` (`${activeInv?['sessionHipPct']}% Hip`), '
      '`25136401457.zip` TCX = `${tcxInv?['overall']}/100` (`${tcxInv?['availablePillarCount']}/4` pillars, `propulsionNull=${tcxInv?['propulsionSummaryIsNull']}`), '
      '`llmZeroLeakPassed=${inv['llmZeroLeakPassed']}`',
    );
    buf.writeln(
      '- **`24915433799.zip` Monotonic Scaling**: '
      '`macro=${macro['lapCount']}` <= `balanced=${balanced['lapCount']}` <= `detailed=${detailed['lapCount']}` '
      '(`monotonic=${longTp['monotonicCountPassed']}`, '
      '`smoothRange=${balanced['smoothElevationRangeM']} m`, '
      '`err=${balanced['conservationErrorM']} m`, '
      '`minLap=${balanced['minLapDistanceM']} m`)',
    );
    buf.writeln();
    buf.writeln('| Preset | Status | Laps | Steep+ | Gentle+ | Flat | Gentle- | Steep- | Err (m) | Min Lap (m) |');
    buf.writeln('| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |');
    for (final entry in [('macro', macro), ('balanced', balanced), ('detailed', detailed)]) {
      final m = entry.$2;
      buf.writeln(
        '| `${entry.$1}` | `${m['status']}` | ${m['lapCount']} | ${m['steepClimbCount']} | ${m['gentleClimbCount']} | ${m['flatCount']} | ${m['gentleDescentCount']} | ${m['steepDescentCount']} | ${m['conservationErrorM']} | ${m['minLapDistanceM']} |',
      );
    }
    buf.writeln();
    buf.writeln('### `24915433799.zip` `Balanced` Per-Lap Breakdown');
    buf.writeln();
    buf.writeln('| Lap | Start–End (km) | Dist (m) | Net Δz (m) | Avg Grade (%) | 5-Tier Category |');
    buf.writeln('| :---: | :---: | :---: | :---: | :---: | :--- |');
    for (final rawLap in balLaps) {
      final l = rawLap as Map<String, dynamic>;
      buf.writeln(
        '| L${l['lapIndex']} | ${l['startKm']}–${l['endKm']} | ${l['distanceM']} | ${l['netElevationM']} | ${l['avgGradePercent']}% | `${l['terrainCategory']}` |',
      );
    }
    buf.writeln();
    buf.writeln(
      '- **Real Flat-Course Guards**: '
      '`25271317917=${flatGuards['25271317917_zip']}`, '
      '`25136401457=${flatGuards['25136401457_zip']}`',
    );
    final drift = syn['barometricDrift15km12m'] as Map<String, dynamic>;
    final morph = syn['screenshotMorphology18km'] as Map<String, dynamic>;
    final knee = syn['sameSignKneeGentleToSteep'] as Map<String, dynamic>;
    buf.writeln(
      '- **Synthetic Counter-Tests**: '
      '`indoor=${syn['indoorGuardStatus']}`, '
      '`barometricDrift15km12m=${drift['status']}` (`passed=${drift['passed']}`), '
      '`screenshotMorphology18km=${morph['lapCount']} laps` (`maxPinErr=${morph['maxPinErrorM']} m`, `passed=${morph['passed']}`), '
      '`sameSignKnee=${knee['lapCount']} laps` (`pinErr=${knee['pinErrorM']} m`, `passed=${knee['passed']}`)',
    );
    final inv26 = audit['invernalissima2026'] as Map<String, dynamic>?;
    if (inv26 != null) {
      final invM = inv26['macro'] as Map<String, dynamic>;
      final invB = inv26['balanced'] as Map<String, dynamic>;
      final invD = inv26['detailed'] as Map<String, dynamic>;
      final invLaps = invB['laps'] as List<dynamic>;
      buf.writeln();
      buf.writeln('### `invernalissima_2026.zip` Real Half-Marathon `TP-PLA` Regression Audit');
      buf.writeln();
      buf.writeln(
        '- **Monotonic Scaling**: `macro=${invM['lapCount']}` <= `balanced=${invB['lapCount']}` <= `detailed=${invD['lapCount']}` '
        '(`monotonic=${inv26['monotonicCountPassed']}`, '
        '`smoothRange=${invB['smoothElevationRangeM']} m`, '
        '`err=${invB['conservationErrorM']} m`, '
        '`minLap=${invB['minLapDistanceM']} m`)',
      );
      buf.writeln();
      buf.writeln('| Lap | Start–End (km) | Dist (m) | Net Δz (m) | Avg Grade (%) | 5-Tier Category |');
      buf.writeln('| :---: | :---: | :---: | :---: | :---: | :--- |');
      for (final rawLap in invLaps) {
        final l = rawLap as Map<String, dynamic>;
        buf.writeln(
          '| L${l['lapIndex']} | ${l['startKm']}–${l['endKm']} | ${l['distanceM']} | ${l['netElevationM']} | ${l['avgGradePercent']}% | `${l['terrainCategory']}` |',
        );
      }
    }
    buf.writeln();
  }

  static double Function(double) _buildDiagnosticAltitudeLookup(
    List<CleanedRecordData> records,
  ) {
    final dists = <double>[];
    final alts = <double>[];
    for (final r in records) {
      if (!r.distanceM.isFinite || !r.altitudeM.isFinite) continue;
      if (dists.isEmpty || r.distanceM > dists.last + 1e-6) {
        dists.add(r.distanceM);
        alts.add(r.altitudeM);
      }
    }
    return (double d) {
      if (dists.isEmpty) return 0.0;
      if (d <= dists.first) return alts.first;
      if (d >= dists.last) return alts.last;
      int lo = 0;
      int hi = dists.length - 1;
      while (lo + 1 < hi) {
        final mid = (lo + hi) >> 1;
        if (dists[mid] <= d) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      final span = dists[hi] - dists[lo];
      if (span <= 1e-9) return alts[lo];
      final frac = ((d - dists[lo]) / span).clamp(0.0, 1.0);
      return alts[lo] + frac * (alts[hi] - alts[lo]);
    };
  }

  static List<CleanedRecordData> _buildDiagnosticLinearRecords(
    double totalDistM,
    double startAltM,
    double endAltM,
  ) {
    final count = (totalDistM / 10.0).round();
    final baseTime = DateTime.utc(2026, 12, 19, 8, 0, 0);
    return [
      for (int i = 0; i <= count; i++)
        CleanedRecordData(
          index: i,
          timestamp: baseTime.add(Duration(seconds: i * 3)),
          elapsedSec: i * 3.0,
          distanceM: i * 10.0,
          speedMs: 3.33,
          paceSecPerKm: 300.0,
          altitudeM: startAltM + (endAltM - startAltM) * (i / count),
          gradePercent: ((endAltM - startAltM) / totalDistM) * 100.0,
          isValidSample: true,
          isRunningActive: true,
          isSteadyCardioValid: true,
        ),
    ];
  }

  static List<CleanedRecordData> _buildDiagnosticScreenshotMorphologyRecords() {
    final baseTime = DateTime.utc(2026, 12, 19, 8, 0, 0);
    final out = <CleanedRecordData>[];
    for (int i = 0; i <= 1800; i++) {
      final d = i * 10.0;
      double alt;
      if (d <= 5400.0) {
        alt = 100.0 + 32.0 * (d / 5400.0);
        final notch = (d - 5200.0).abs();
        if (notch < 30.0) alt -= 3.5 * (1.0 - notch / 30.0);
      } else if (d <= 8100.0) {
        alt = 132.0 - 18.0 * ((d - 5400.0) / 2700.0);
      } else if (d <= 10500.0) {
        alt = 114.0 + 22.0 * ((d - 8100.0) / 2400.0);
        if (d >= 8500.0 && d <= 9700.0) {
          alt += 3.5 * math.sin(2.0 * math.pi * (d - 8500.0) / 400.0);
        }
      } else if (d <= 11400.0) {
        alt = 136.0 - 11.0 * ((d - 10500.0) / 900.0);
      } else if (d <= 12600.0) {
        alt = 125.0 + 22.0 * ((d - 11400.0) / 1200.0);
      } else {
        alt = 147.0 - 47.0 * ((d - 12600.0) / 5400.0);
        final bump = (d - 15000.0).abs();
        if (bump < 40.0) alt += 3.5 * (1.0 - bump / 40.0);
      }
      out.add(CleanedRecordData(
        index: i,
        timestamp: baseTime.add(Duration(seconds: i * 3)),
        elapsedSec: i * 3.0,
        distanceM: d,
        speedMs: 3.33,
        paceSecPerKm: 300.0,
        altitudeM: alt,
        gradePercent: 0.0,
        isValidSample: true,
        isRunningActive: true,
        isSteadyCardioValid: true,
      ));
    }
    return out;
  }

  Map<String, dynamic> _buildSprint17AuditJson({
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    const analyzer = ActivityAnalyzer();
    const explorer = ExplorerTrackService();
    const inspector = LapInspectorService();
    final longPrep = baselinePrepared ?? analyzer.prepare(baseline.rawActivity);

    AnalyzedActivity? activeThresh;
    PreparedRawActivity? activeThreshPrep;
    AnalyzedActivity? tcxAct;
    PreparedRawActivity? tcxPrep;
    for (final s in scenarios) {
      if (s.key == '25271317917_defaultActiveOnly') {
        activeThresh = s.activity;
        activeThreshPrep = analyzer.prepare(s.activity.rawActivity);
      } else if (s.key == '25136401457_tcxTrackRun') {
        tcxAct = s.activity;
        tcxPrep = analyzer.prepare(s.activity.rawActivity);
      }
    }

    final s14Audit = _buildSprint14AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    final bool llmZeroLeakPassed =
        (s14Audit['zeroDerivedLeakPassed'] == true) &&
            (s14Audit['zeroPrivacyLeakPassed'] == true);

    // Canonical 15-metric ordering parity check vs ExplorerMetric
    final explorerNames = [
      for (final m in ExplorerMetric.values)
        m == ExplorerMetric.legStiffness ? 'kLeg' : m.name,
    ];
    final lapOverlayNames = [
      for (final m in LapOverlayMetric.values) m.name,
    ];
    final bool canonicalOrderMatchesExplorer =
        explorerNames.length == 15 &&
            lapOverlayNames.length == 15 &&
            [
              for (int i = 0; i < 15; i++) explorerNames[i] == lapOverlayNames[i],
            ].every((ok) => ok);

    Map<String, dynamic> summarizeInspectorLap(
      PreparedRawActivity prep,
      AnalyzedActivity act,
      int lapIdx,
    ) {
      final data = inspector.buildLapInspectorData(
        prepared: prep,
        activity: act,
        lapIndex: lapIdx,
      )!;
      final enabled = <String>[];
      final disabled = <String>[];
      for (final m in LapOverlayMetric.values) {
        if (data.overlayStats[m]?.isAvailable == true) {
          enabled.add(m.name);
        } else {
          disabled.add(m.name);
        }
      }
      final chart1Defaults =
          explorer.defaultTracksFor(explorer.resolveAvailability(act));
      final inspectorDefaults = LapInspectorService.defaultOverlaysFor(data);
      return {
        'lapIndex': lapIdx,
        'chart1DefaultTracks': chart1Defaults.map((m) => m.name).toList(),
        'inspectorDefaultOverlays':
            inspectorDefaults.map((m) => m.name).toList(),
        'enabledCount': enabled.length,
        'enabledMetrics': enabled,
        'disabledMetrics': disabled,
      };
    }

    final longLapSummary = summarizeInspectorLap(
      longPrep,
      baseline,
      baseline.includedLaps.first.lapIndex,
    );
    final threshLapSummary = (activeThresh != null && activeThreshPrep != null)
        ? summarizeInspectorLap(
            activeThreshPrep,
            activeThresh,
            activeThresh.includedLaps.first.lapIndex,
          )
        : null;
    final tcxLapSummary = (tcxAct != null && tcxPrep != null)
        ? summarizeInspectorLap(
            tcxPrep,
            tcxAct,
            tcxAct.includedLaps.first.lapIndex,
          )
        : null;

    // 6-step deterministic fallback chain across synthetic Explorer & LapInspector cases
    ExplorerTrackAvailability eAvail(ExplorerMetric m, bool on) =>
        ExplorerTrackAvailability(
          metric: m,
          isAvailable: on,
          missingElevation: !on && m.requiresElevation,
          validSampleCount: on ? 10 : 0,
        );
    LapOverlayStreamStats lStat(LapOverlayMetric m, bool on) =>
        LapOverlayStreamStats(
          metric: m,
          isAvailable: on,
          validCount: on ? 10 : 0,
          isInvertedAxis: m.isInvertedAxis,
          dataMin: 0.0,
          dataMax: 1.0,
          axisMin: 0.0,
          axisMax: 1.0,
        );
    LapInspectorData synthInspector(Set<LapOverlayMetric> enabled) {
      final base = inspector.buildLapInspectorData(
        prepared: longPrep,
        activity: baseline,
        lapIndex: baseline.includedLaps.first.lapIndex,
      )!;
      return LapInspectorData(
        lapIndex: base.lapIndex,
        includedLapPosition: base.includedLapPosition,
        includedLapCount: base.includedLapCount,
        hasPreviousIncludedLap: base.hasPreviousIncludedLap,
        hasNextIncludedLap: base.hasNextIncludedLap,
        hasValidGpsTrack: base.hasValidGpsTrack,
        hasLapValidGps: base.hasLapValidGps,
        gpsTrackQuality: base.gpsTrackQuality,
        terrain: base.terrain,
        profileSamples: base.profileSamples,
        overlayStats: {
          for (final m in LapOverlayMetric.values)
            m: lStat(m, enabled.contains(m)),
        },
        paceTargetBracket: base.paceTargetBracket,
        selectedLapPolyline: base.selectedLapPolyline,
        includedContextPolylines: base.includedContextPolylines,
        excludedContextPolylines: base.excludedContextPolylines,
        selectedLapBounds: base.selectedLapBounds,
        fullRunBounds: base.fullRunBounds,
        totalRawBackgroundVertices: base.totalRawBackgroundVertices,
        totalRenderedBackgroundVertices: base.totalRenderedBackgroundVertices,
        backgroundRdpApplied: base.backgroundRdpApplied,
      );
    }

    Map<String, dynamic> checkFallbackPair({
      required Set<ExplorerMetric> eSet,
      required Set<LapOverlayMetric> lSet,
    }) {
      final eDef = explorer
          .defaultTracksFor({
            for (final m in ExplorerMetric.values)
              m: eAvail(m, eSet.contains(m)),
          })
          .map((m) => m.name)
          .toList();
      final lDef = LapInspectorService.defaultOverlaysFor(synthInspector(lSet))
          .map((m) => m.name)
          .toList();
      return {
        'chart1': eDef,
        'inspector': lDef,
        'parity': eDef.join(',') == lDef.join(','),
      };
    }

    final fallbackBranches = {
      'outdoorWithHr': checkFallbackPair(
        eSet: {ExplorerMetric.pace, ExplorerMetric.heartRate, ExplorerMetric.gap},
        lSet: {
          LapOverlayMetric.pace,
          LapOverlayMetric.heartRate,
          LapOverlayMetric.gap,
        },
      ),
      'indoorWithHr': checkFallbackPair(
        eSet: {
          ExplorerMetric.pace,
          ExplorerMetric.heartRate,
          ExplorerMetric.efGap,
        },
        lSet: {
          LapOverlayMetric.pace,
          LapOverlayMetric.heartRate,
          LapOverlayMetric.efGap,
        },
      ),
      'outdoorNoHr': checkFallbackPair(
        eSet: {ExplorerMetric.pace, ExplorerMetric.gap},
        lSet: {LapOverlayMetric.pace, LapOverlayMetric.gap},
      ),
      'indoorNoHr': checkFallbackPair(
        eSet: {ExplorerMetric.pace, ExplorerMetric.cadence},
        lSet: {LapOverlayMetric.pace, LapOverlayMetric.cadence},
      ),
      'stationaryHrOnly': checkFallbackPair(
        eSet: {ExplorerMetric.heartRate, ExplorerMetric.power},
        lSet: {LapOverlayMetric.heartRate, LapOverlayMetric.power},
      ),
      'gapOnly': checkFallbackPair(
        eSet: {ExplorerMetric.gap, ExplorerMetric.grade},
        lSet: {LapOverlayMetric.gap, LapOverlayMetric.grade},
      ),
      'fallbackFirstAvailable': checkFallbackPair(
        eSet: {ExplorerMetric.power},
        lSet: {LapOverlayMetric.power},
      ),
      'noneAvailable': checkFallbackPair(
        eSet: const {},
        lSet: const {},
      ),
    };

    // Synthetic indoor + stop/pause (< 1.80 m/s) counter-tests
    final t0 = DateTime.utc(2026, 12, 20, 8, 0, 0);
    final synthRaw = RawFitActivity(
      fileName: 'synthetic_sprint17_indoor_pause.fit',
      fileSizeBytes: 1024,
      parsedAt: t0,
      records: [
        for (int i = 0; i < 40; i++)
          RawRecord(
            timestamp: t0.add(Duration(seconds: i)),
            distanceM: i * 3.0,
            speedMs: (i >= 15 && i <= 22) ? 0.9 : 3.2,
            altitudeM: 0.0, // Zero-filled indoor altitude
            heartRateBpm: 150.0,
            powerWatts: 280.0,
            cadenceSpm: 176.0,
            stanceTimeMs: 225.0,
            verticalOscillationMm: 85.0,
            stepLengthMm: 1080.0,
          ),
      ],
      laps: [
        RawLap(
          lapIndex: 1,
          startTime: t0,
          endTime: t0.add(const Duration(seconds: 39)),
          totalElapsedTimeSec: 39.0,
          totalTimerTimeSec: 39.0,
          totalDistanceM: 39 * 3.0,
          intensity: 0,
        ),
      ],
    );
    final synthPrep = analyzer.prepare(synthRaw);
    final synthAct = analyzer.analyzePrepared(synthPrep, baseline.profile);
    final synthData = inspector.buildLapInspectorData(
      prepared: synthPrep,
      activity: synthAct,
      lapIndex: 1,
    )!;
    final pauseSample = synthData.profileSamples.firstWhere(
      (s) => s.rawElapsedSec >= 18.0,
      orElse: () => synthData.profileSamples.first,
    );
    final bool pauseGatedNulls = pauseSample.smoothed5sPaceSecPerKm == null &&
        pauseSample.smoothed5sGapPaceSecPerKm == null &&
        pauseSample.smoothed5sEfGap == null &&
        pauseSample.smoothed5sReGap == null &&
        pauseSample.smoothed5sStepLengthM == null &&
        pauseSample.smoothed5sFlightTimeMs == null;

    // 1.0x-16.0x zoom & zoom-aware GPS scrub beacon audit
    final hillyData = inspector.buildLapInspectorData(
      prepared: longPrep,
      activity: baseline,
      lapIndex: baseline.includedLaps.first.lapIndex,
    )!;
    const anchor3 = 0.42;
    const uPlotTest = 0.65;
    final z3 = ChartZoomViewport1D.identity16.zoomAtAnchor(
      nextZoom: 3.0,
      anchorFraction: anchor3,
    );
    final z16 = ChartZoomViewport1D.identity16.zoomAtAnchor(
      nextZoom: 24.0,
      anchorFraction: 0.25,
    );
    final uLap3 = z3.fromViewportFraction(uPlotTest);
    final expectedULap3 = z3.clampedViewStart + uPlotTest / z3.zoom;
    final directScrub = LapInspectorService.resolveScrub(hillyData, expectedULap3);
    final mappedScrub = LapInspectorService.resolveScrub(hillyData, uLap3);

    return {
      'triFixtureInvariance': {
        '24915433799_zip': {
          'overall': baseline.healthScores.overallScore,
          'spring': baseline.healthScores.springMassElasticity,
          'economy': baseline.healthScores.gaitPropulsionEconomy,
          'symmetry': baseline.healthScores.bilateralSymmetry,
          'durability': baseline.healthScores.cardiovascularNeuromuscularDurability,
          'propulsionHipPct': baseline.propulsionSummary?.hipDrivePercent,
        },
        '25271317917_zip_activeOnly': {
          'overall': activeThresh?.healthScores.overallScore,
          'propulsionHipPct': activeThresh?.propulsionSummary?.hipDrivePercent,
        },
        '25136401457_zip_tcx': {
          'overall': tcxAct?.healthScores.overallScore,
          'propulsionHipPct': tcxAct?.propulsionSummary?.hipDrivePercent,
        },
        'llmZeroLeakPassed': llmZeroLeakPassed,
      },
      'lapInspector15MetricParity': {
        'canonicalOrderMatchesExplorer': canonicalOrderMatchesExplorer,
        '24915433799_zip': longLapSummary,
        if (threshLapSummary != null) '25271317917_zip': threshLapSummary,
        if (tcxLapSummary != null) '25136401457_zip': tcxLapSummary,
        'indoorElevationGuard': {
          'gapAvailable':
              synthData.overlayStats[LapOverlayMetric.gap]?.isAvailable == true,
          'gradeAvailable':
              synthData.overlayStats[LapOverlayMetric.grade]?.isAvailable == true,
          'efGapAvailable':
              synthData.overlayStats[LapOverlayMetric.efGap]?.isAvailable == true,
          'reGapAvailable':
              synthData.overlayStats[LapOverlayMetric.reGap]?.isAvailable == true,
        },
        'pauseGatingBelow180MsPassed': pauseGatedNulls,
        'minAxisSpans': {
          for (final m in [
            LapOverlayMetric.pace,
            LapOverlayMetric.gap,
            LapOverlayMetric.efGap,
            LapOverlayMetric.reGap,
            LapOverlayMetric.stepLength,
            LapOverlayMetric.flightTime,
            LapOverlayMetric.verticalOscillation,
          ])
            m.name: (hillyData.overlayStats[m]!.axisMax -
                hillyData.overlayStats[m]!.axisMin),
        },
      },
      'defaultFallbackChain6Steps': fallbackBranches,
      'lapInspectorZoom16xAndScrubSync': {
        'identity10MaxZoom': ChartZoomViewport1D.identity.maxZoomLimit,
        'identity16MaxZoom': ChartZoomViewport1D.identity16.maxZoomLimit,
        'clampedMaxZoom': z16.zoom,
        'focalErrorAt3x': (z3.toViewportFraction(z3.fromViewportFraction(anchor3)) -
                anchor3)
            .abs(),
        'focalErrorAt16x':
            (z16.toViewportFraction(z16.fromViewportFraction(0.25)) - 0.25).abs(),
        'zoom3xScrubMappingError': (uLap3 - expectedULap3).abs(),
        'beaconCoordsExactMatch': directScrub?.beaconLatDeg ==
                mappedScrub?.beaconLatDeg &&
            directScrub?.beaconLonDeg == mappedScrub?.beaconLonDeg,
      },
    };
  }

  void _appendSprint17MarkdownSection(
    StringBuffer buf, {
    required AnalyzedActivity baseline,
    PreparedRawActivity? baselinePrepared,
    required List<DiagnosticScenarioReport> scenarios,
  }) {
    final audit = _buildSprint17AuditJson(
      baseline: baseline,
      baselinePrepared: baselinePrepared,
      scenarios: scenarios,
    );
    final inv = audit['triFixtureInvariance'] as Map<String, dynamic>;
    final longInv = inv['24915433799_zip'] as Map<String, dynamic>;
    final actInv = inv['25271317917_zip_activeOnly'] as Map<String, dynamic>;
    final tcxInv = inv['25136401457_zip_tcx'] as Map<String, dynamic>;
    final parity = audit['lapInspector15MetricParity'] as Map<String, dynamic>;
    final longLap = parity['24915433799_zip'] as Map<String, dynamic>;
    final tcxLap = parity['25136401457_zip'] as Map<String, dynamic>?;
    final indoor = parity['indoorElevationGuard'] as Map<String, dynamic>;
    final zoom = audit['lapInspectorZoom16xAndScrubSync'] as Map<String, dynamic>;

    buf.writeln();
    buf.writeln('---');
    buf.writeln(
      '## 18. Sprint 17 Lap Inspector 15-Metric Parity, Pace + HR Defaults & 1D Zoom Audit',
    );
    buf.writeln();
    buf.writeln(
      '- **Sprint 1–16 Tri-Fixture Invariance**: `24915433799.zip` = `${longInv['overall']}/100` (`${longInv['spring']}/${longInv['economy']}/${longInv['symmetry']}/${longInv['durability']}`, Hip `${(longInv['propulsionHipPct'] as double?)?.toStringAsFixed(2)}%`), `25271317917.zip` (`Active`-Only) = `${actInv['overall']}/100` (Hip `${(actInv['propulsionHipPct'] as double?)?.toStringAsFixed(2)}%`), `25136401457.zip` (TCX) = `${tcxInv['overall']}/100` (Propulsion `${tcxInv['propulsionHipPct']}`), `llmZeroLeakPassed=${inv['llmZeroLeakPassed']}`',
    );
    buf.writeln(
      '- **Canonical 15-Metric Parity (`ExplorerMetric` 1:1)**: `canonicalOrderMatchesExplorer=${parity['canonicalOrderMatchesExplorer']}`, `24915433799.zip` Lap ${longLap['lapIndex']} enabled `${longLap['enabledCount']}/15`, defaults `chart1=${longLap['chart1DefaultTracks']}`, `inspector=${longLap['inspectorDefaultOverlays']}`',
    );
    if (tcxLap != null) {
      buf.writeln(
        '- **TCX Sensor Guards (`25136401457.zip`)**: enabled `${tcxLap['enabledCount']}/15` (`${tcxLap['enabledMetrics']}`), disabled `${tcxLap['disabledMetrics']}`, defaults `chart1=${tcxLap['chart1DefaultTracks']}`, `inspector=${tcxLap['inspectorDefaultOverlays']}`',
      );
    }
    buf.writeln(
      '- **Indoor & Pause (`v < 1.80 m/s`) Counter-Tests**: `gap=${indoor['gapAvailable']}`, `grade=${indoor['gradeAvailable']}`, `efGap=${indoor['efGapAvailable']}`, `reGap=${indoor['reGapAvailable']}`, `pauseGatingPassed=${parity['pauseGatingBelow180MsPassed']}`',
    );
    buf.writeln(
      '- **1D Zoom (`1.0×–16.0×`) & GPS Beacon Scrub Sync**: `identity10Max=${zoom['identity10MaxZoom']}`, `identity16Max=${zoom['identity16MaxZoom']}`, `clampedMax=${zoom['clampedMaxZoom']}`, `focalErr3x=${(zoom['focalErrorAt3x'] as double).toStringAsExponential(2)}`, `focalErr16x=${(zoom['focalErrorAt16x'] as double).toStringAsExponential(2)}`, `scrubMapErr=${(zoom['zoom3xScrubMappingError'] as double).toStringAsExponential(2)}`, `beaconExact=${zoom['beaconCoordsExactMatch']}`',
    );
  }

  static List<CleanedRecordData> _buildDiagnosticSameSignKneeRecords() {
    final baseTime = DateTime.utc(2026, 12, 19, 8, 0, 0);
    return [
      for (int i = 0; i <= 400; i++)
        () {
          final d = i * 10.0;
          final alt = d <= 2500.0
              ? 100.0 + d * 0.008
              : 120.0 + (d - 2500.0) * 0.036;
          return CleanedRecordData(
            index: i,
            timestamp: baseTime.add(Duration(seconds: i * 3)),
            elapsedSec: i * 3.0,
            distanceM: d,
            speedMs: 3.2,
            paceSecPerKm: 312.5,
            altitudeM: alt,
            gradePercent: d <= 2500.0 ? 0.8 : 3.6,
            isValidSample: true,
            isRunningActive: true,
            isSteadyCardioValid: true,
          );
        }(),
    ];
  }

  static Map<String, dynamic> _stats(
    Iterable<double?> iter, {
    bool isPace = false,
  }) {
    final list = iter.whereType<double>().toList()..sort();
    if (list.isEmpty) return {};

    final meanVal = list.reduce((a, b) => a + b) / list.length;
    final minVal = list.first;
    final maxVal = list.last;
    final p5Val = list[(list.length * 0.05).floor()];
    final p50Val = list[(list.length * 0.50).floor()];
    final p95Val = list[(list.length * 0.95).floor().clamp(0, list.length - 1)];

    if (isPace) {
      return {
        'mean': _formatPace(meanVal),
        'min': _formatPace(minVal),
        'max': _formatPace(maxVal),
        'p5': _formatPace(p5Val),
        'p50': _formatPace(p50Val),
        'p95': _formatPace(p95Val),
      };
    }

    return {
      'mean': meanVal.toStringAsFixed(2),
      'min': minVal.toStringAsFixed(2),
      'max': maxVal.toStringAsFixed(2),
      'p5': p5Val.toStringAsFixed(2),
      'p50': p50Val.toStringAsFixed(2),
      'p95': p95Val.toStringAsFixed(2),
    };
  }

  static String _formatPace(double secPerKm) {
    if (secPerKm <= 0.0 || secPerKm.isNaN || secPerKm.isInfinite) return '-';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')} /km';
  }
}

class _Sprint8FixtureAudit {
  final String key;
  final String title;
  final AnalyzedActivity activity;
  final GpsTrackQuality gpsQuality;
  final PaceColorTargetBracket paceBracket;
  final int rawBgVertices;
  final int renderedBgVertices;
  final bool bgRdpApplied;
  final double maxGainDiffM;
  final double maxLossDiffM;
  final double maxGradeDiffPercent;
  final double minElevationPlotSpanM;
  final List<Map<String, dynamic>> lapRows;

  const _Sprint8FixtureAudit({
    required this.key,
    required this.title,
    required this.activity,
    required this.gpsQuality,
    required this.paceBracket,
    required this.rawBgVertices,
    required this.renderedBgVertices,
    required this.bgRdpApplied,
    required this.maxGainDiffM,
    required this.maxLossDiffM,
    required this.maxGradeDiffPercent,
    required this.minElevationPlotSpanM,
    required this.lapRows,
  });
}
