import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/models/runner_profile.dart';
import '../../domain/models/session_run_type.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../domain/services/kpi_tooltip_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/metric_tooltip.dart';
import '../common/section_card.dart';
import '../common/status_badge.dart';
import '../theme/lab_theme.dart';

class HealthScorePanel extends StatelessWidget {
  final HealthPillarScores scores;
  final RunnerProfile profile;
  final SessionRunType runType;
  final bool isHillyCourse;
  final AppLocale locale;

  HealthScorePanel({
    super.key,
    required this.scores,
    RunnerProfile? profile,
    this.runType = SessionRunType.longRun,
    this.isHillyCourse = false,
    this.locale = AppLocale.en,
  }) : profile = profile ?? RunnerProfile.defaultReferenceProfile();

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(locale);
    const guideBuilder = ChartReadingGuideBuilder();
    final guide = guideBuilder.buildGuide(
      chartId: 'tier1_health',
      profile: profile,
      runType: runType,
      locale: locale,
      isHillyCourse: isHillyCourse,
    );

    return SectionCard(
      title: s.tier1Title,
      subtitle: s.tier1Subtitle,
      tierBadge: 'TIER 1 • PANEL 1A',
      readingGuide: guide,
      locale: locale,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 750;

          if (isNarrow) {
            return Column(
              children: [
                _buildOverallGauge(s),
                const SizedBox(height: 16),
                const Divider(color: LabTheme.border),
                const SizedBox(height: 16),
                _buildPillarGauges(s),
              ],
            );
          }

          return Row(
            children: [
              Expanded(flex: 3, child: _buildOverallGauge(s)),
              Container(width: 1, height: 110, color: LabTheme.border),
              const SizedBox(width: 24),
              Expanded(flex: 7, child: _buildPillarGauges(s)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildOverallGauge(AppStrings s) {
    final score = scores.overallScore;
    final zone = _zoneForScore(score);
    final color = _colorForScore(score);
    const kpiBuilder = KpiTooltipBuilder();
    final overallSpec = kpiBuilder.buildOverallHealthScore(
      profile: profile,
      runType: runType,
      locale: locale,
    );

    return MetricTooltip(
      spec: overallSpec,
      locale: locale,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 90,
                height: 90,
                child: CircularProgressIndicator(
                  value: score / 100.0,
                  strokeWidth: 8,
                  backgroundColor: LabTheme.border,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$score',
                    style: TextStyle(
                      color: color,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                    ),
                  ),
                  const Text(
                    '/ 100',
                    style: TextStyle(color: LabTheme.textMuted, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          StatusBadge(
            zone: zone,
            customLabel: '${s.overallForm}: ${zone == MetricStatusZone.optimal ? s.statusOptimal : (zone == MetricStatusZone.monitor ? s.statusMonitor : s.statusActionNeeded)}',
            locale: locale,
          ),
        ],
      ),
    );
  }

  Widget _buildPillarGauges(AppStrings s) {
    const kpiBuilder = KpiTooltipBuilder();
    final springParts = s.pillarSpringTitle.split(' ');
    final econParts = s.pillarEconomyTitle.split(' ');
    final symParts = s.pillarSymmetryTitle.split(' ');
    final durParts = s.pillarDurabilityTitle.split(' ');

    final springSpec = kpiBuilder.buildSpringMassPillar(
      profile: profile,
      runType: runType,
      locale: locale,
    );
    final econSpec = kpiBuilder.buildEconomyPillar(
      profile: profile,
      runType: runType,
      locale: locale,
    );
    final symSpec = kpiBuilder.buildSymmetryPillar(
      profile: profile,
      runType: runType,
      locale: locale,
    );
    final durSpec = kpiBuilder.buildDurabilityPillar(
      profile: profile,
      runType: runType,
      locale: locale,
      isHillyCourse: isHillyCourse,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _pillarItem(
          springParts.first,
          springParts.length > 1 ? springParts.sublist(1).join(' ') : '',
          scores.springMassElasticity,
          Icons.line_axis,
          springSpec,
        ),
        _pillarItem(
          econParts.first,
          econParts.length > 1 ? econParts.sublist(1).join(' ') : '',
          scores.gaitPropulsionEconomy,
          Icons.directions_run,
          econSpec,
        ),
        _pillarItem(
          symParts.first,
          symParts.length > 1 ? symParts.sublist(1).join(' ') : '',
          scores.bilateralSymmetry,
          Icons.balance,
          symSpec,
        ),
        _pillarItem(
          durParts.first,
          durParts.length > 1 ? durParts.sublist(1).join(' ') : '',
          scores.cardiovascularNeuromuscularDurability,
          Icons.battery_charging_full,
          durSpec,
        ),
      ],
    );
  }

  Widget _pillarItem(
    String line1,
    String line2,
    int score,
    IconData icon,
    MetricTooltipSpec spec,
  ) {
    final color = _colorForScore(score);

    return MetricTooltip(
      spec: spec,
      locale: locale,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 6),
          Text(
            '$score%',
            style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 60,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: score / 100.0,
                minHeight: 4,
                backgroundColor: LabTheme.border,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            line1,
            style: const TextStyle(color: LabTheme.textSecondary, fontSize: 10, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
          Text(
            line2,
            style: const TextStyle(color: LabTheme.textMuted, fontSize: 9.5),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  static MetricStatusZone _zoneForScore(int s) {
    if (s >= 80) return MetricStatusZone.optimal;
    if (s >= 65) return MetricStatusZone.monitor;
    return MetricStatusZone.actionNeeded;
  }

  static Color _colorForScore(int s) {
    if (s >= 80) return LabTheme.optimalGreen;
    if (s >= 65) return LabTheme.monitorAmber;
    return LabTheme.actionRed;
  }
}
