import 'dart:convert';
import 'dart:math' as math;

import '../models/analyzed_activity.dart';
import '../models/app_locale.dart';
import '../models/coaching_insight.dart';
import '../models/heuristic_phase_detection.dart';
import '../models/lap_inspector_data.dart';
import '../models/raw_fit_activity.dart';
import '../models/runner_profile.dart';
import '../models/split_summary.dart';
import 'activity_analyzer.dart';
import 'lap_inspector_service.dart';
import 'signal_cleaner.dart';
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
                'displayName': d.displayName,
              })
          .toList(),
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
        'watchModel': p.watchModel,
        'hrSensorModel': p.hrSensorModel,
        'dynamicsSensorModel': p.dynamicsSensorModel,
        'sensorTier': p.sensorTier.displayName,
      },
      'healthScores': {
        'overall': a.healthScores.overallScore,
        'springMassElasticity': a.healthScores.springMassElasticity,
        'gaitPropulsionEconomy': a.healthScores.gaitPropulsionEconomy,
        'bilateralSymmetry': a.healthScores.bilateralSymmetry,
        'cardiovascularNeuromuscularDurability':
            a.healthScores.cardiovascularNeuromuscularDurability,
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
      },
      'metricStatusZones': {
        'power': const ThresholdEvaluator()
            .evaluatePower(
              a.avgPowerWatts ?? 250.0,
              p,
              a.sessionRunType,
              isStrydPower: p.sensorTier == SensorPlacementTier.tier3Footpod,
            )
            .displayName,
        'cadence': const ThresholdEvaluator()
            .evaluateCadence(
              a.avgCadenceSpm ?? 175.0,
              a.avgSpeedMs,
              p,
              a.sessionRunType,
            )
            .displayName,
        'groundContactTime': const ThresholdEvaluator()
            .evaluateGct(
              a.avgStanceTimeMs ?? 250.0,
              a.avgSpeedMs,
              p,
              a.sessionRunType,
            )
            .displayName,
        'flightTime': const ThresholdEvaluator()
            .evaluateFlightTime(a.avgFlightTimeMs ?? 80.0, a.sessionRunType)
            .displayName,
        'stepDutyFactor': const ThresholdEvaluator()
            .evaluateDutyFactor(
              a.avgStepDutyFactorPercent ?? 75.0,
              a.sessionRunType,
            )
            .displayName,
        'verticalRatio': const ThresholdEvaluator()
            .evaluateVerticalRatio(
              a.avgVerticalRatioPercent ?? 7.0,
              a.sessionRunType,
            )
            .displayName,
        'verticalOscillation': const ThresholdEvaluator()
            .evaluateVerticalOscillation(
              a.avgVerticalOscillationCm ?? 7.5,
              p,
              a.sessionRunType,
            )
            .displayName,
        'legStiffness': const ThresholdEvaluator()
            .evaluateLegStiffness(
              a.legStiffnessKNm ?? 10.0,
              p,
              a.sessionRunType,
            )
            .displayName,
        'normalizedLegStiffness': const ThresholdEvaluator()
            .evaluateNormalizedLegStiffness(
              a.massNormalizedLegStiffness ?? 0.12,
              a.sessionRunType,
            )
            .displayName,
        'normalizedVerticalStiffness': const ThresholdEvaluator()
            .evaluateNormalizedVerticalStiffness(
              a.massNormalizedVerticalStiffness ?? 0.35,
              a.sessionRunType,
            )
            .displayName,
        'gctBalance': const ThresholdEvaluator()
            .evaluateGctBalance(a.avgStanceTimeBalancePercent ?? 50.0)
            .displayName,
        'runningEffectiveness': const ThresholdEvaluator()
            .evaluateRunningEffectiveness(
              a.runningEffectivenessGap ?? 0.75,
              a.sessionRunType,
              isStrydPower: p.sensorTier == SensorPlacementTier.tier3Footpod,
            )
            .displayName,
        'overstridingRiskIndex': const ThresholdEvaluator()
            .evaluateOri(a.overstridingRiskIndex ?? 25.0)
            .displayName,
        'aerobicDecoupling': const ThresholdEvaluator()
            .evaluateAerobicDecoupling(
              a.aerobicDecouplingPaHrPercent ?? 0.0,
              a.sessionRunType,
              isHillyCourse: a.isHillyCourse,
            )
            .displayName,
        'bfdi': const ThresholdEvaluator()
            .evaluateBfdi(
              a.biomechanicalFatigueDriftIndex ?? 0.0,
              a.sessionRunType,
            )
            .displayName,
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
      '| **Overall Biomechanical Health** | **${a.healthScores.overallScore} / 100** | ${_statusForScore(a.healthScores.overallScore)} |',
    );
    buf.writeln(
      '| Spring-Mass Elasticity | ${a.healthScores.springMassElasticity} / 100 | ${_statusForScore(a.healthScores.springMassElasticity)} |',
    );
    buf.writeln(
      '| Gait & Propulsion Economy | ${a.healthScores.gaitPropulsionEconomy} / 100 | ${_statusForScore(a.healthScores.gaitPropulsionEconomy)} |',
    );
    buf.writeln(
      '| Bilateral Symmetry | ${a.healthScores.bilateralSymmetry} / 100 | ${_statusForScore(a.healthScores.bilateralSymmetry)} |',
    );
    buf.writeln(
      '| Cardiovascular & Neuromuscular Durability | ${a.healthScores.cardiovascularNeuromuscularDurability} / 100 | ${_statusForScore(a.healthScores.cardiovascularNeuromuscularDurability)} |',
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
    buf.writeln('### Discovered Hardware Sensors:');
    if (raw.devices.isEmpty) {
      buf.writeln('*No device_info records discovered (degraded mode).*');
    } else {
      for (final d in raw.devices) {
        buf.writeln(
          '- **${d.displayName}**: DevType ${d.deviceType}, Mfg ${d.manufacturerId}, Prod ${d.productId}, SN ${d.serialNumber ?? 'N/A'}, SW ${d.softwareVersion ?? 'N/A'}',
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
            isStrydPower: p.sensorTier == SensorPlacementTier.tier3Footpod,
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
            isStrydPower: p.sensorTier == SensorPlacementTier.tier3Footpod,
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
        '| ${b.label} | ${b.sampleCount} | ${b.avgSpeedMs.toStringAsFixed(2)} m/s | ${b.avgCadenceSpm.toStringAsFixed(1)} | ${b.theoreticalCadenceSpm.toStringAsFixed(1)} | ${b.avgStanceTimeMs.toStringAsFixed(1)} | ${b.theoreticalStanceTimeMs.toStringAsFixed(1)} | ${b.avgStepLengthM.toStringAsFixed(2)} m | ${b.avgVerticalOscillationCm.toStringAsFixed(1)} cm | ${b.avgLegStiffnessKNm.toStringAsFixed(2)} kN/m |',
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
        '| ${s.title} | `${a.rawActivity.fileName}` | ${a.includedLaps.length}/${a.editableLaps.length} | ${a.discontinuities.length} | $distKm km | ${_formatPace(a.avgPaceSecPerKm)} / ${_formatPace(a.avgGapPaceSecPerKm)} | $hrStr | $gateMin min | `${a.sessionRunType.displayName}` | $pahr | $bfdi | ${a.healthScores.overallScore}/100 |',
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
        '- **Macro Aggregates**: Included=${a.includedLaps.length}/${a.editableLaps.length}, Distance=${(a.totalDistanceM / 1000.0).toStringAsFixed(2)} km (Raw ${(a.rawTotalDistanceM / 1000.0).toStringAsFixed(2)} km), AvgPace=${_formatPace(a.avgPaceSecPerKm)}, AvgGAP=${_formatPace(a.avgGapPaceSecPerKm)}, AvgHR=${a.avgHeartRateBpm?.toStringAsFixed(1) ?? 'N/A'} bpm, k_leg=${a.legStiffnessKNm?.toStringAsFixed(2) ?? 'N/A'} kN/m, GCT=${a.avgStanceTimeMs?.toStringAsFixed(0) ?? 'N/A'} ms, ORI=${a.overstridingRiskIndex?.toStringAsFixed(1) ?? 'N/A'}, OverallScore=${a.healthScores.overallScore}/100',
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

  static String _statusForScore(int score) {
    if (score >= 80) return 'Optimal (Green)';
    if (score >= 60) return 'Monitor (Amber)';
    return 'Action Needed (Red)';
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
