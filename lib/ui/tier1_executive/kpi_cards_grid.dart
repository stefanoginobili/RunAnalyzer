import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/app_locale.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/services/kpi_tooltip_builder.dart';
import '../../domain/services/threshold_evaluator.dart';
import '../../l10n/app_strings.dart';
import '../common/metric_tooltip.dart';
import '../common/responsive.dart';
import '../common/status_badge.dart';
import '../theme/lab_theme.dart';

class KpiCardsGrid extends StatelessWidget {
  final AnalyzedActivity activity;
  final ThresholdEvaluator evaluator;
  final AppLocale locale;

  const KpiCardsGrid({
    super.key,
    required this.activity,
    this.evaluator = const ThresholdEvaluator(),
    this.locale = AppLocale.en,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(locale);
    final v = activity.avgSpeedMs;
    final profile = activity.profile;
    final runType = activity.sessionRunType;
    final runTypeMode = activity.runTypeMode;
    final distinctRunTypes = activity.distinctActiveLapRunTypes;
    final hardware = activity.detectedHardware;
    final streams = hardware.streams;
    final isStryd = hardware.isStrydPower;
    final hasRd = hardware.hasRunningDynamics;
    final hasPower = streams.hasPower || activity.avgPowerWatts != null;
    final kpi = KpiTooltipBuilder(evaluator: evaluator);

    MetricStatusZone resolveZone(
      String kpiKey,
      MetricStatusZone Function() fallback,
    ) {
      if (activity.isPerLapMode) {
        return activity.kpiStatusZones[kpiKey] ?? fallback();
      }
      return fallback();
    }

    final cadBand = evaluator.getCadenceBand(v, profile, runType);
    String cadRef = cadBand.optimalMin != null && cadBand.optimalMax != null
        ? ((cadBand.optimalMin! + cadBand.optimalMax!) / 2.0).toStringAsFixed(0)
        : '178';
    if (activity.isPerLapMode && distinctRunTypes.length >= 2) {
      final refVals = activity.activeSamples
          .map((pt) => pt.referenceCadenceSpm)
          .whereType<double>()
          .toList();
      if (refVals.isNotEmpty) {
        final meanRef = refVals.reduce((a, b) => a + b) / refVals.length;
        cadRef = meanRef.toStringAsFixed(0);
      }
    }
    final gctBand = evaluator.getGctBand(v, profile, runType);
    final gctRef = (gctBand.optimalMax != null ? (gctBand.optimalMax! - runType.coefficients.gctAllowanceMs) : 241.0).toStringAsFixed(0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _categoryHeader(s.kpiCat1),
        const SizedBox(height: 8),
        _buildGrid(context, [
          // 1.1 Leg Stiffness
          _kpiCard(
            context: context,
            spec: kpi.buildLegStiffness(profile: profile, runType: runType, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctRunTypes),
            value: activity.legStiffnessKNm != null ? '${activity.legStiffnessKNm!.toStringAsFixed(2)} kN/m' : 'N/A',
            subValue: activity.massNormalizedLegStiffness != null ? '${activity.massNormalizedLegStiffness!.toStringAsFixed(3)} kN/m/kg' : '',
            zone: activity.legStiffnessKNm != null ? resolveZone('legStiffness', () => evaluator.evaluateLegStiffness(activity.legStiffnessKNm!, profile, runType)) : MetricStatusZone.optimal,
            unavailablePill: activity.legStiffnessKNm == null ? s.telemetryRequiresRd : null,
          ),
          // 1.2 Vertical Stiffness
          _kpiCard(
            context: context,
            spec: kpi.buildVerticalStiffness(profile: profile, runType: runType, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctRunTypes),
            value: activity.verticalStiffnessKNm != null ? '${activity.verticalStiffnessKNm!.toStringAsFixed(1)} kN/m' : 'N/A',
            subValue: activity.massNormalizedVerticalStiffness != null ? '${activity.massNormalizedVerticalStiffness!.toStringAsFixed(3)} kN/m/kg' : '',
            zone: activity.verticalStiffnessKNm != null ? resolveZone('verticalStiffness', () => evaluator.evaluateVerticalStiffness(activity.verticalStiffnessKNm!, profile, runType)) : MetricStatusZone.optimal,
            unavailablePill: activity.verticalStiffnessKNm == null ? s.telemetryRequiresRd : null,
          ),
          // 1.3 Peak vGRF
          _kpiCard(
            context: context,
            spec: kpi.buildPeakForce(profile: profile, runType: runType, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctRunTypes),
            value: activity.peakForceN != null ? '${activity.peakForceN!.toStringAsFixed(0)} N' : 'N/A',
            subValue: activity.peakForceBw != null ? '${activity.peakForceBw!.toStringAsFixed(2)} BW' : '',
            zone: activity.peakForceBw != null ? resolveZone('peakForce', () => evaluator.evaluatePeakForceBw(activity.peakForceBw!, runType)) : MetricStatusZone.optimal,
            unavailablePill: activity.peakForceN == null ? s.telemetryRequiresRd : null,
          ),
          // 1.4 Stance Elastic Fraction (SEF)
          _kpiCard(
            context: context,
            spec: kpi.buildSef(profile: profile, runType: runType, locale: locale, hardware: hardware, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctRunTypes),
            value: activity.stanceElasticFractionPercent != null ? '${activity.stanceElasticFractionPercent!.toStringAsFixed(1)}%' : 'N/A',
            subValue: activity.stanceElasticFractionPercent != null ? (s.isIt ? 'Ritorno Passivo' : 'Passive Recoil') : '',
            zone: activity.stanceElasticFractionPercent != null ? resolveZone('sef', () => evaluator.evaluateStanceElasticFraction(activity.stanceElasticFractionPercent!, runType)) : MetricStatusZone.optimal,
            unavailablePill: activity.stanceElasticFractionPercent == null ? s.telemetryRequiresRd : null,
          ),
        ]),
        const SizedBox(height: 16),

        _categoryHeader(s.kpiCat2),
        const SizedBox(height: 8),
        _buildGrid(context, [
          // 2.1 Cadence
          _kpiCard(
            context: context,
            spec: kpi.buildCadence(profile: profile, runType: runType, speedMs: v, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctRunTypes),
            value: activity.avgCadenceSpm != null ? '${activity.avgCadenceSpm!.toStringAsFixed(0)} spm' : 'N/A',
            subValue: activity.avgCadenceSpm != null ? 'Ref: $cadRef spm' : '',
            zone: activity.avgCadenceSpm != null ? resolveZone('cadence', () => evaluator.evaluateCadence(activity.avgCadenceSpm!, v, profile, runType)) : MetricStatusZone.optimal,
            unavailablePill: activity.avgCadenceSpm == null ? (s.isIt ? 'Nessuna Cadenza' : 'No Cadence') : null,
          ),
          // 2.2 Ground Contact Time (GCT)
          _kpiCard(
            context: context,
            spec: kpi.buildGct(profile: profile, runType: runType, speedMs: v, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctRunTypes),
            value: activity.avgStanceTimeMs != null ? '${activity.avgStanceTimeMs!.toStringAsFixed(0)} ms' : 'N/A',
            subValue: activity.avgStanceTimeMs != null ? 'Ref: $gctRef ms' : '',
            zone: activity.avgStanceTimeMs != null ? resolveZone('gct', () => evaluator.evaluateGct(activity.avgStanceTimeMs!, v, profile, runType)) : MetricStatusZone.optimal,
            unavailablePill: activity.avgStanceTimeMs == null ? s.telemetryRequiresRd : null,
          ),
          // 2.3 Flight Time
          _kpiCard(
            context: context,
            spec: kpi.buildFlightTime(runType: runType, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctRunTypes),
            value: activity.avgFlightTimeMs != null ? '${activity.avgFlightTimeMs!.toStringAsFixed(0)} ms' : 'N/A',
            subValue: activity.avgStrideDutyFactor != null ? 'Stride DF: ${activity.avgStrideDutyFactor!.toStringAsFixed(2)}' : '',
            zone: activity.avgFlightTimeMs != null ? resolveZone('flightTime', () => evaluator.evaluateFlightTime(activity.avgFlightTimeMs!, runType)) : MetricStatusZone.optimal,
            unavailablePill: activity.avgFlightTimeMs == null ? s.telemetryRequiresRd : null,
          ),
          // 2.4 Step Duty Factor
          _kpiCard(
            context: context,
            spec: kpi.buildDutyFactor(runType: runType, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctRunTypes),
            value: activity.avgStepDutyFactorPercent != null ? '${activity.avgStepDutyFactorPercent!.toStringAsFixed(1)}%' : 'N/A',
            subValue: activity.avgStepDutyFactorPercent != null ? (s.isIt ? 'Appoggio Singolo' : 'Single-Limb Stance') : '',
            zone: activity.avgStepDutyFactorPercent != null ? resolveZone('dutyFactor', () => evaluator.evaluateDutyFactor(activity.avgStepDutyFactorPercent!, runType)) : MetricStatusZone.optimal,
            unavailablePill: activity.avgStepDutyFactorPercent == null ? s.telemetryRequiresRd : null,
          ),
        ]),
        const SizedBox(height: 16),

        _categoryHeader(s.kpiCat3),
        const SizedBox(height: 8),
        _buildGrid(context, [
          // 3.1 Step Length
          _kpiCard(
            context: context,
            spec: kpi.buildStepLength(profile: profile, runType: runType, speedMs: v, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctRunTypes),
            value: activity.avgStepLengthM != null ? '${activity.avgStepLengthM!.toStringAsFixed(2)} m' : 'N/A',
            subValue: activity.avgStepLengthM != null && profile.effectiveLegLengthM > 0 ? 'L / L0: ${(activity.avgStepLengthM! / profile.effectiveLegLengthM).toStringAsFixed(2)}' : '',
            zone: activity.avgStepLengthM != null ? resolveZone('stepLength', () => evaluator.evaluateStepLength(activity.avgStepLengthM!, v, profile, runType)) : MetricStatusZone.optimal,
            unavailablePill: activity.avgStepLengthM == null ? (s.isIt ? 'Nessuna Cadenza' : 'No Cadence') : null,
          ),
          // 3.2 Vertical Ratio
          _kpiCard(
            context: context,
            spec: kpi.buildVerticalRatio(profile: profile, runType: runType, locale: locale, hardware: hardware, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctRunTypes),
            value: activity.avgVerticalRatioPercent != null ? '${activity.avgVerticalRatioPercent!.toStringAsFixed(1)}%' : 'N/A',
            subValue: activity.avgVerticalOscillationCm != null ? '${activity.avgVerticalOscillationCm!.toStringAsFixed(1)} cm bounce' : '',
            zone: activity.avgVerticalRatioPercent != null ? resolveZone('verticalRatio', () => evaluator.evaluateVerticalRatio(activity.avgVerticalRatioPercent!, runType)) : MetricStatusZone.optimal,
            unavailablePill: activity.avgVerticalRatioPercent == null ? s.telemetryRequiresRd : null,
          ),
          // 3.3 ORI
          _kpiCard(
            context: context,
            spec: kpi.buildOri(profile: profile, runType: runType, speedMs: v, locale: locale, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctRunTypes),
            value: activity.overstridingRiskIndex != null ? '${activity.overstridingRiskIndex!.toStringAsFixed(0)} / 100' : 'N/A',
            subValue: activity.overstridingRiskIndex != null
                ? (activity.overstridingRiskIndex! < 25 ? (s.isIt ? 'Basso Rischio Frenata' : 'Low Braking Risk') : (s.isIt ? 'Frenata Elevata' : 'Elevated Braking'))
                : '',
            zone: activity.overstridingRiskIndex != null ? evaluator.evaluateOri(activity.overstridingRiskIndex!) : MetricStatusZone.optimal,
            unavailablePill: activity.overstridingRiskIndex == null ? s.telemetryRequiresRd : null,
          ),
          // 3.4 Running Effectiveness
          _kpiCard(
            context: context,
            spec: kpi.buildRunningEffectiveness(profile: profile, runType: runType, locale: locale, hardware: hardware, runTypeMode: runTypeMode, distinctActiveRunTypes: distinctRunTypes),
            value: activity.runningEffectivenessGap != null ? '${activity.runningEffectivenessGap!.toStringAsFixed(2)} kg/N' : 'N/A',
            subValue: activity.specificMechanicalCostJPerKgPerM != null ? '${activity.specificMechanicalCostJPerKgPerM!.toStringAsFixed(2)} J/kg/m' : '',
            zone: activity.runningEffectivenessGap != null ? resolveZone('runningEffectiveness', () => evaluator.evaluateRunningEffectiveness(activity.runningEffectivenessGap!, runType, isStrydPower: isStryd)) : MetricStatusZone.optimal,
            unavailablePill: activity.runningEffectivenessGap == null ? (!hasPower ? s.telemetryRequiresPower : s.telemetryRequiresRd) : null,
          ),
        ]),
        const SizedBox(height: 16),

        _categoryHeader(s.kpiCat4),
        const SizedBox(height: 8),
        _buildGrid(context, [
          // 4.1 GCT Balance
          _kpiCard(
            context: context,
            spec: kpi.buildGctBalance(profile: profile, locale: locale, hardware: hardware),
            value: activity.avgStanceTimeBalancePercent != null ? '${activity.avgStanceTimeBalancePercent!.toStringAsFixed(1)}% L / ${(100.0 - activity.avgStanceTimeBalancePercent!).toStringAsFixed(1)}% R' : 'N/A',
            subValue: activity.avgContactTimeAsymmetryMs != null ? 'Δtc: ${activity.avgContactTimeAsymmetryMs!.toStringAsFixed(1)} ms' : '',
            zone: activity.avgStanceTimeBalancePercent != null ? evaluator.evaluateGctBalance(activity.avgStanceTimeBalancePercent!) : MetricStatusZone.optimal,
            unavailablePill: activity.avgStanceTimeBalancePercent == null ? s.telemetryRequiresRd : null,
          ),
          // 4.2 Aerobic Decoupling
          _kpiCard(
            context: context,
            spec: kpi.buildAerobicDecoupling(
              profile: profile,
              runType: runType,
              locale: locale,
              isHillyCourse: activity.isHillyCourse,
            ),
            value: activity.hasInsufficientDecouplingData || !streams.hasHeartRate
                ? 'N/A'
                : '${activity.aerobicDecouplingPaHrPercent!.toStringAsFixed(1)}%',
            subValue: streams.hasHeartRate ? _decouplingSubValue(s) : '',
            zone: activity.hasInsufficientDecouplingData || !streams.hasHeartRate
                ? MetricStatusZone.monitor
                : evaluator.evaluateAerobicDecoupling(
                    activity.aerobicDecouplingPaHrPercent!,
                    runType,
                    isHillyCourse: activity.isHillyCourse,
                  ),
            unavailablePill: !streams.hasHeartRate ? s.hwHrNone : null,
          ),
          // 4.3 BFDI
          _kpiCard(
            context: context,
            spec: kpi.buildBfdi(runType: runType, locale: locale),
            value: !hasRd || activity.hasInsufficientBfdiData
                ? 'N/A'
                : '${activity.biomechanicalFatigueDriftIndex!.toStringAsFixed(0)} / 100',
            subValue: !hasRd
                ? ''
                : (activity.hasInsufficientBfdiData
                    ? s.bfdiInsufficientDistanceBadge
                    : (activity.fatigueDriftLegStiffnessPercent != null
                        ? 'Δk_leg: ${activity.fatigueDriftLegStiffnessPercent!.toStringAsFixed(1)}%'
                        : '')),
            zone: !hasRd || activity.hasInsufficientBfdiData
                ? MetricStatusZone.monitor
                : evaluator.evaluateBfdi(
                    activity.biomechanicalFatigueDriftIndex!,
                    runType,
                  ),
            unavailablePill: !hasRd ? s.telemetryRequiresRd : null,
          ),
          // 4.4 Fatigue Asymmetry Shift
          _kpiCard(
            context: context,
            spec: kpi.buildAsymmetryShift(locale: locale),
            value: activity.fatigueDriftAsymmetryShiftPercent != null
                ? '${activity.fatigueDriftAsymmetryShiftPercent!.toStringAsFixed(2)}%'
                : 'N/A',
            subValue: activity.fatigueDriftAsymmetryShiftPercent != null
                ? (s.isIt ? 'Deriva T1 vs T3' : 'T1 vs T3 Shift')
                : (hasRd && activity.hasInsufficientBfdiData
                    ? s.bfdiInsufficientDistanceBadge
                    : ''),
            zone: activity.fatigueDriftAsymmetryShiftPercent != null
                ? evaluator.evaluateAsymmetryShift(
                    activity.fatigueDriftAsymmetryShiftPercent!,
                  )
                : MetricStatusZone.monitor,
            unavailablePill: activity.fatigueDriftAsymmetryShiftPercent == null
                ? (hasRd
                    ? (activity.hasInsufficientBfdiData
                        ? s.bfdiInsufficientDistanceBadge
                        : s.telemetryRequiresRd)
                    : s.telemetryRequiresRd)
                : null,
          ),
        ]),
      ],
    );
  }

  String _decouplingSubValue(AppStrings s) {
    if (activity.hasInsufficientDecouplingData) {
      return s.decouplingInsufficientDataBadge;
    }
    final parts = <String>[];
    if (activity.aerobicDecouplingPwHrPercent != null) {
      parts.add('Pw:Hr: ${activity.aerobicDecouplingPwHrPercent!.toStringAsFixed(1)}%');
    }
    if (activity.isWorkBoutDecoupling) {
      parts.add(s.trimWorkBoutDecouplingBadge);
    } else if (activity.isShortDecouplingWindow) {
      parts.add(s.trimShortWindowBadge);
    } else if (activity.hasExcludedLeadingWarmup &&
        activity.effectiveWarmupGateSec <= 1.0) {
      parts.add(s.gateWarmupExcludedBadge);
    } else if (activity.effectiveWarmupGateSec <= 1.0) {
      parts.add(s.isIt ? 'Soglia Risc.: 0 min' : 'Gate: 0 min');
    }
    return parts.join(' • ');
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

  Widget _buildGrid(BuildContext context, List<Widget> cards) {
    final isMobile = Responsive.isMobile(context);
    final spacing = isMobile ? 8.0 : 12.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 950
            ? 4
            : (constraints.maxWidth >= 340 ? 2 : 1);
        final itemWidth =
            (constraints.maxWidth - ((crossAxisCount - 1) * spacing)) /
                crossAxisCount;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards
              .map((c) => SizedBox(width: itemWidth, child: c))
              .toList(),
        );
      },
    );
  }

  Widget _kpiCard({
    required BuildContext context,
    required MetricTooltipSpec spec,
    required String value,
    required String subValue,
    required MetricStatusZone zone,
    String? unavailablePill,
  }) {
    final isMobile = Responsive.isMobile(context);
    final useTouch = Responsive.useTouchSheets(context);
    final bool isUnavailable = unavailablePill != null;
    final Color valueColor =
        isUnavailable ? LabTheme.textMuted : LabTheme.textPrimary;
    final String effectiveSubValue =
        (isUnavailable && subValue == unavailablePill) ? '' : subValue;

    return MetricTooltip(
      spec: spec,
      locale: locale,
      child: Container(
        padding: EdgeInsets.all(isMobile ? 10 : 12),
        decoration: BoxDecoration(
          color: LabTheme.cardSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: LabTheme.border, width: 1),
        ),
        child: isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          spec.title,
                          style: const TextStyle(
                            color: LabTheme.textSecondary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (useTouch) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.info_outline,
                          size: 11,
                          color: LabTheme.primaryCyan.withOpacity(0.75),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: valueColor,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (isUnavailable)
                    _unavailableChip(unavailablePill)
                  else
                    StatusBadge(zone: zone, locale: locale),
                  if (effectiveSubValue.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      effectiveSubValue,
                      style: const TextStyle(
                        color: LabTheme.textMuted,
                        fontSize: 9.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          spec.title,
                          style: const TextStyle(
                            color: LabTheme.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (useTouch) ...[
                        Icon(
                          Icons.info_outline,
                          size: 11,
                          color: LabTheme.primaryCyan.withOpacity(0.75),
                        ),
                        if (!isUnavailable) const SizedBox(width: 6),
                      ],
                      if (!isUnavailable)
                        StatusBadge(zone: zone, locale: locale),
                    ],
                  ),
                  SizedBox(height: isUnavailable ? 6 : 8),
                  Text(
                    value,
                    style: TextStyle(
                      color: valueColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  if (isUnavailable) ...[
                    const SizedBox(height: 4),
                    _unavailableChip(unavailablePill),
                    if (effectiveSubValue.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        effectiveSubValue,
                        style: const TextStyle(
                          color: LabTheme.textMuted,
                          fontSize: 10,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ] else ...[
                    const SizedBox(height: 2),
                    Text(
                      effectiveSubValue,
                      style: const TextStyle(
                        color: LabTheme.textMuted,
                        fontSize: 10,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _unavailableChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: LabTheme.borderLight, width: 0.8),
      ),
      child: Text(
        label,
        softWrap: true,
        style: const TextStyle(
          color: LabTheme.textMuted,
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          height: 1.25,
        ),
      ),
    );
  }
}
