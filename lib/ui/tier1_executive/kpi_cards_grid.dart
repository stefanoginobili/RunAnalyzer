import 'package:flutter/material.dart';
import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/services/threshold_evaluator.dart';
import '../common/metric_tooltip.dart';
import '../common/status_badge.dart';
import '../theme/lab_theme.dart';

class KpiCardsGrid extends StatelessWidget {
  final AnalyzedActivity activity;
  final ThresholdEvaluator evaluator;

  const KpiCardsGrid({
    super.key,
    required this.activity,
    this.evaluator = const ThresholdEvaluator(),
  });

  @override
  Widget build(BuildContext context) {
    final v = activity.avgSpeedMs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _categoryHeader('1. Spring-Mass Model & Elastic Recoil (Morin 2005)'),
        const SizedBox(height: 8),
        _buildGrid([
          _kpiCard(
            title: 'Leg Stiffness (k_leg)',
            value: activity.legStiffnessKNm != null ? '${activity.legStiffnessKNm!.toStringAsFixed(2)} kN/m' : '-',
            subValue: activity.massNormalizedLegStiffness != null ? '${activity.massNormalizedLegStiffness!.toStringAsFixed(3)} kN/m/kg' : '',
            zone: activity.massNormalizedLegStiffness != null ? evaluator.evaluateNormalizedLegStiffness(activity.massNormalizedLegStiffness!) : MetricStatusZone.optimal,
            formula: 'k_leg = F_max / (1000 * ΔL)',
            explanation: 'Quantifies leg spring compression under impact. Higher values return passive elastic energy like a carbon spring.',
          ),
          _kpiCard(
            title: 'Vertical Stiffness (k_vert)',
            value: activity.verticalStiffnessKNm != null ? '${activity.verticalStiffnessKNm!.toStringAsFixed(1)} kN/m' : '-',
            subValue: activity.massNormalizedVerticalStiffness != null ? '${activity.massNormalizedVerticalStiffness!.toStringAsFixed(3)} kN/m/kg' : '',
            zone: activity.massNormalizedVerticalStiffness != null ? evaluator.evaluateNormalizedVerticalStiffness(activity.massNormalizedVerticalStiffness!) : MetricStatusZone.optimal,
            formula: 'k_vert = F_max / (1000 * Δy_stance)',
            explanation: 'Overall vertical spring stiffness resisting gravity during stance phase.',
          ),
          _kpiCard(
            title: 'Peak vGRF (F_max)',
            value: activity.peakForceN != null ? '${activity.peakForceN!.toStringAsFixed(0)} N' : '-',
            subValue: activity.peakForceBw != null ? '${activity.peakForceBw!.toStringAsFixed(2)} BW' : '',
            zone: MetricStatusZone.optimal,
            formula: 'F_max = m * g0 * (π/2) * (t_f / t_c + 1)',
            explanation: 'Maximum vertical ground reaction force applied at mid-stance.',
          ),
          _kpiCard(
            title: 'Stance Elastic Fraction (SEF)',
            value: activity.stanceElasticFractionPercent != null ? '${activity.stanceElasticFractionPercent!.toStringAsFixed(1)}%' : '-',
            subValue: 'Passive Recoil',
            zone: MetricStatusZone.optimal,
            formula: 'SEF = (Δy_meas - Δy_flight) / Δy_meas * 100',
            explanation: 'Percentage of total vertical oscillation occurring during stance leg spring compression.',
          ),
        ]),
        const SizedBox(height: 16),

        _categoryHeader('2. Temporal Gait & Contact Mechanics'),
        const SizedBox(height: 8),
        _buildGrid([
          _kpiCard(
            title: 'Cadence (Total SPM)',
            value: activity.avgCadenceSpm != null ? '${activity.avgCadenceSpm!.toStringAsFixed(0)} spm' : '-',
            subValue: 'Ref: ${(152.0 + 6.5 * v).toStringAsFixed(0)} spm',
            zone: activity.avgCadenceSpm != null ? evaluator.evaluateCadence(activity.avgCadenceSpm!, v) : MetricStatusZone.optimal,
            formula: 'SPM = 2 * (cadence + fractional / 128)',
            explanation: 'Total step turnover frequency (both feet) compared against speed-adjusted reference curve SPM_ref(v).',
          ),
          _kpiCard(
            title: 'Ground Contact Time (t_c)',
            value: activity.avgStanceTimeMs != null ? '${activity.avgStanceTimeMs!.toStringAsFixed(0)} ms' : '-',
            subValue: 'Ref: ${(325.0 - 24.0 * v).toStringAsFixed(0)} ms',
            zone: activity.avgStanceTimeMs != null ? evaluator.evaluateGct(activity.avgStanceTimeMs!, v) : MetricStatusZone.optimal,
            formula: 't_c = stance_time',
            explanation: 'Duration the foot touches the road. Shorter contact times preserve forward kinetic momentum.',
          ),
          _kpiCard(
            title: 'Flight Time (t_f)',
            value: activity.avgFlightTimeMs != null ? '${activity.avgFlightTimeMs!.toStringAsFixed(0)} ms' : '-',
            subValue: activity.avgStrideDutyFactor != null ? 'Stride DF: ${activity.avgStrideDutyFactor!.toStringAsFixed(2)}' : '',
            zone: activity.avgFlightTimeMs != null ? evaluator.evaluateFlightTime(activity.avgFlightTimeMs!) : MetricStatusZone.optimal,
            formula: 't_f = T_step - t_c',
            explanation: 'Time spent in the air between toe-off and contralateral touchdown.',
          ),
          _kpiCard(
            title: 'Step Duty Factor (DF_step)',
            value: activity.avgStepDutyFactorPercent != null ? '${activity.avgStepDutyFactorPercent!.toStringAsFixed(1)}%' : '-',
            subValue: 'Single-Limb Stance',
            zone: activity.avgStepDutyFactorPercent != null ? evaluator.evaluateDutyFactor(activity.avgStepDutyFactorPercent!) : MetricStatusZone.optimal,
            formula: 'DF_step = t_c / (t_c + t_f) * 100',
            explanation: 'Portion of the step period spent in ground contact. Normal range: 62%–74%.',
          ),
        ]),
        const SizedBox(height: 16),

        _categoryHeader('3. Spatial Dynamics, Vertical Bounce & Overstriding'),
        const SizedBox(height: 8),
        _buildGrid([
          _kpiCard(
            title: 'Step Length (L_step)',
            value: activity.avgStepLengthM != null ? '${activity.avgStepLengthM!.toStringAsFixed(2)} m' : '-',
            subValue: 'L / L0: ${(activity.avgStepLengthM != null && activity.profile.effectiveLegLengthM > 0 ? (activity.avgStepLengthM! / activity.profile.effectiveLegLengthM).toStringAsFixed(2) : '-')}',
            zone: MetricStatusZone.optimal,
            formula: 'L_step = (60 * v) / SPM',
            explanation: 'Distance travelled in meters per single step, normalized to runner leg length L0.',
          ),
          _kpiCard(
            title: 'Vertical Ratio (VR)',
            value: activity.avgVerticalRatioPercent != null ? '${activity.avgVerticalRatioPercent!.toStringAsFixed(1)}%' : '-',
            subValue: activity.avgVerticalOscillationCm != null ? '${activity.avgVerticalOscillationCm!.toStringAsFixed(1)} cm bounce' : '',
            zone: activity.avgVerticalRatioPercent != null ? evaluator.evaluateVerticalRatio(activity.avgVerticalRatioPercent!) : MetricStatusZone.optimal,
            formula: 'VR = (Δy / L_step) * 100',
            explanation: 'Cost of bouncing upward relative to forward step progression. Optimal is below 8.2%.',
          ),
          _kpiCard(
            title: 'Overstriding Risk (ORI)',
            value: activity.overstridingRiskIndex != null ? '${activity.overstridingRiskIndex!.toStringAsFixed(0)} / 100' : '-',
            subValue: activity.overstridingRiskIndex != null && activity.overstridingRiskIndex! < 25 ? 'Low Braking Risk' : 'Elevated Braking',
            zone: activity.overstridingRiskIndex != null ? evaluator.evaluateOri(activity.overstridingRiskIndex!) : MetricStatusZone.optimal,
            formula: 'ORI = 100 * (0.45*Z_cad + 0.35*Z_step + 0.20*Z_df)',
            explanation: 'Composite index identifying footstrike landing excessively anterior to the Center of Mass.',
          ),
          _kpiCard(
            title: 'Running Effectiveness (RE_GAP)',
            value: activity.runningEffectivenessGap != null ? '${activity.runningEffectivenessGap!.toStringAsFixed(2)} kg/N' : '-',
            subValue: activity.specificMechanicalCostJPerKgPerM != null ? '${activity.specificMechanicalCostJPerKgPerM!.toStringAsFixed(2)} J/kg/m' : '',
            zone: activity.runningEffectivenessGap != null ? evaluator.evaluateRunningEffectiveness(activity.runningEffectivenessGap!) : MetricStatusZone.optimal,
            formula: 'RE_GAP = (m * v_GAP) / Power',
            explanation: 'Mechanical efficiency converting running power into forward velocity. Elite runners achieve >= 0.98 kg/N.',
          ),
        ]),
        const SizedBox(height: 16),

        _categoryHeader('4. Bilateral Symmetry & Durability Decoupling'),
        const SizedBox(height: 8),
        _buildGrid([
          _kpiCard(
            title: 'GCT Balance (L / R)',
            value: activity.avgStanceTimeBalancePercent != null ? '${activity.avgStanceTimeBalancePercent!.toStringAsFixed(1)}% L / ${(100.0 - activity.avgStanceTimeBalancePercent!).toStringAsFixed(1)}% R' : '-',
            subValue: activity.avgContactTimeAsymmetryMs != null ? 'Δtc: ${activity.avgContactTimeAsymmetryMs!.toStringAsFixed(1)} ms' : '',
            zone: activity.avgStanceTimeBalancePercent != null ? evaluator.evaluateGctBalance(activity.avgStanceTimeBalancePercent!) : MetricStatusZone.optimal,
            formula: 'B_L = stance_time_balance',
            explanation: 'Ground contact time distribution between left and right feet. Perfectly symmetrical is 50.0% / 50.0%.',
          ),
          _kpiCard(
            title: 'Aerobic Decoupling (Pa:Hr)',
            value: activity.aerobicDecouplingPaHrPercent != null ? '${activity.aerobicDecouplingPaHrPercent!.toStringAsFixed(1)}%' : '-',
            subValue: activity.aerobicDecouplingPwHrPercent != null ? 'Pw:Hr: ${activity.aerobicDecouplingPwHrPercent!.toStringAsFixed(1)}%' : '',
            zone: activity.aerobicDecouplingPaHrPercent != null ? evaluator.evaluateAerobicDecoupling(activity.aerobicDecouplingPaHrPercent!) : MetricStatusZone.optimal,
            formula: 'Decoupling = (EF_H1 - EF_H2) / EF_H1 * 100',
            explanation: 'Rise in heart rate relative to grade-adjusted speed from Half 1 to Half 2. Below 3.5% indicates resilient aerobic durability.',
          ),
          _kpiCard(
            title: 'Biomechanical Fatigue (BFDI)',
            value: activity.biomechanicalFatigueDriftIndex != null ? '${activity.biomechanicalFatigueDriftIndex!.toStringAsFixed(0)} / 100' : '-',
            subValue: activity.fatigueDriftLegStiffnessPercent != null ? 'Δk_leg: ${activity.fatigueDriftLegStiffnessPercent!.toStringAsFixed(1)}%' : '',
            zone: activity.biomechanicalFatigueDriftIndex != null ? evaluator.evaluateBfdi(activity.biomechanicalFatigueDriftIndex!) : MetricStatusZone.optimal,
            formula: 'BFDI = Iso-Pace T1 -> T3 Multi-Metric Drift',
            explanation: 'Quantifies degradation in leg stiffness, contact time, and vertical bounce in the final third of the run.',
          ),
          _kpiCard(
            title: 'Asymmetry Fatigue Shift',
            value: activity.fatigueDriftAsymmetryShiftPercent != null ? '${activity.fatigueDriftAsymmetryShiftPercent!.toStringAsFixed(2)}%' : '0.00%',
            subValue: 'T1 vs T3 Shift',
            zone: activity.fatigueDriftAsymmetryShiftPercent != null ? evaluator.evaluateAsymmetryShift(activity.fatigueDriftAsymmetryShiftPercent!) : MetricStatusZone.optimal,
            formula: 'Δ|AI_GCT| = |B_L,T3 - 50| - |B_L,T1 - 50|',
            explanation: 'Distinguishes static sensor pod offset from genuine late-run neuromuscular fatigue drift.',
          ),
        ]),
      ],
    );
  }

  Widget _categoryHeader(String title) {
    return Text(
      title.toUpperCase(),
      style: const TextStyle(
        color: LabTheme.primaryCyan,
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
      ),
    );
  }

  Widget _buildGrid(List<Widget> cards) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 950
            ? 4
            : (constraints.maxWidth > 650 ? 2 : 1);
        final itemWidth = (constraints.maxWidth - ((crossAxisCount - 1) * 12)) / crossAxisCount;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: cards.map((c) => SizedBox(width: itemWidth, child: c)).toList(),
        );
      },
    );
  }

  Widget _kpiCard({
    required String title,
    required String value,
    required String subValue,
    required MetricStatusZone zone,
    required String formula,
    required String explanation,
  }) {
    return MetricTooltip(
      title: title,
      formula: formula,
      explanation: explanation,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: LabTheme.cardSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: LabTheme.border, width: 0.8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(color: LabTheme.textSecondary, fontSize: 11, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                StatusBadge(zone: zone),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                color: LabTheme.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subValue,
              style: const TextStyle(color: LabTheme.textMuted, fontSize: 10.5),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
