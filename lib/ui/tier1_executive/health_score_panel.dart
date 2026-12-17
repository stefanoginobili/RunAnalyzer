import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/models/detected_hardware.dart';
import '../../domain/models/runner_profile.dart';
import '../../domain/models/session_run_type.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../domain/services/kpi_tooltip_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/metric_tooltip.dart';
import '../common/responsive.dart';
import '../common/section_card.dart';
import '../common/status_badge.dart';
import '../theme/lab_theme.dart';

class HealthScorePanel extends StatelessWidget {
  final HealthPillarScores scores;
  final RunnerProfile profile;
  final DetectedHardwareProfile? hardware;
  final SessionRunType runType;
  final RunTypeMode runTypeMode;
  final List<SessionRunType> distinctActiveRunTypes;
  final bool isHillyCourse;
  final AppLocale locale;

  HealthScorePanel({
    super.key,
    required this.scores,
    RunnerProfile? profile,
    this.hardware,
    this.runType = SessionRunType.longRun,
    this.runTypeMode = RunTypeMode.singleSession,
    this.distinctActiveRunTypes = const [],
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
      runTypeMode: runTypeMode,
      distinctActiveRunTypes: distinctActiveRunTypes,
    );
    final useTouch = Responsive.useTouchSheets(context);

    return SectionCard(
      title: s.tier1Title,
      subtitle: s.tier1Subtitle,
      tierBadge: 'TIER 1 • PANEL 1A',
      readingGuide: guide,
      locale: locale,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 750;
          final isTwoByTwo = constraints.maxWidth < 520;

          if (isNarrow) {
            return Column(
              children: [
                _buildOverallGauge(s, showTouchCue: useTouch),
                const SizedBox(height: 16),
                const Divider(color: LabTheme.border),
                const SizedBox(height: 16),
                _buildPillarGauges(
                  s,
                  isTwoByTwo: isTwoByTwo,
                  showTouchCue: useTouch,
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(
                flex: 3,
                child: _buildOverallGauge(s, showTouchCue: useTouch),
              ),
              Container(width: 1, height: 110, color: LabTheme.border),
              const SizedBox(width: 24),
              Expanded(
                flex: 7,
                child: _buildPillarGauges(
                  s,
                  isTwoByTwo: false,
                  showTouchCue: useTouch,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildOverallGauge(AppStrings s, {required bool showTouchCue}) {
    final int? score = scores.overallScore;
    final Color color =
        score != null ? _colorForScore(score) : LabTheme.textMuted;
    const kpiBuilder = KpiTooltipBuilder();
    final overallSpec = kpiBuilder.buildOverallHealthScore(
      profile: profile,
      runType: runType,
      locale: locale,
      runTypeMode: runTypeMode,
      distinctActiveRunTypes: distinctActiveRunTypes,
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
                  value: score != null ? score / 100.0 : 0.0,
                  strokeWidth: 8,
                  backgroundColor: LabTheme.border,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    score != null ? '$score' : 'N/A',
                    style: TextStyle(
                      color: color,
                      fontSize: score != null ? 28 : 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                    ),
                  ),
                  if (score != null)
                    const Text(
                      '/ 100',
                      style: TextStyle(
                        color: LabTheme.textMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: score != null
                    ? _overallStatusBadge(s, score)
                    : Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: LabTheme.cardSurfaceLight,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: LabTheme.borderLight),
                        ),
                        child: Text(
                          s.telemetryRequiresRd,
                          style: const TextStyle(
                            color: LabTheme.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
              ),
              if (showTouchCue) ...[
                const SizedBox(width: 5),
                Icon(
                  Icons.info_outline,
                  size: 11,
                  color: LabTheme.primaryCyan.withOpacity(0.75),
                ),
              ],
            ],
          ),
          if (scores.isPartialTelemetry && score != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const ValueKey('health_partial_telemetry_badge'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: LabTheme.primaryCyan.withOpacity(0.12),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: LabTheme.primaryCyan.withOpacity(0.45),
                  width: 0.8,
                ),
              ),
              child: Text(
                s.telemetryPartialPillarsBadge(scores.availablePillarCount),
                style: const TextStyle(
                  color: LabTheme.primaryCyan,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _overallStatusBadge(AppStrings s, int score) {
    final zone = _zoneForScore(score);
    return StatusBadge(
      zone: zone,
      customLabel:
          '${s.overallForm}: ${zone == MetricStatusZone.optimal ? s.statusOptimal : (zone == MetricStatusZone.monitor ? s.statusMonitor : s.statusActionNeeded)}',
      locale: locale,
    );
  }

  Widget _buildPillarGauges(
    AppStrings s, {
    required bool isTwoByTwo,
    required bool showTouchCue,
  }) {
    const kpiBuilder = KpiTooltipBuilder();
    final springParts = s.pillarSpringTitle.split(' ');
    final econParts = s.pillarEconomyTitle.split(' ');
    final symParts = s.pillarSymmetryTitle.split(' ');
    final durParts = s.pillarDurabilityTitle.split(' ');

    final springSpec = kpiBuilder.buildSpringMassPillar(
      profile: profile,
      runType: runType,
      locale: locale,
      runTypeMode: runTypeMode,
      distinctActiveRunTypes: distinctActiveRunTypes,
    );
    final econSpec = kpiBuilder.buildEconomyPillar(
      profile: profile,
      runType: runType,
      locale: locale,
      hardware: hardware,
      runTypeMode: runTypeMode,
      distinctActiveRunTypes: distinctActiveRunTypes,
    );
    final symSpec = kpiBuilder.buildSymmetryPillar(
      profile: profile,
      runType: runType,
      locale: locale,
      hardware: hardware,
    );
    final durSpec = kpiBuilder.buildDurabilityPillar(
      profile: profile,
      runType: runType,
      locale: locale,
      isHillyCourse: isHillyCourse,
    );

    final springItem = _pillarItem(
      s,
      springParts.first,
      springParts.length > 1 ? springParts.sublist(1).join(' ') : '',
      scores.springDetail,
      Icons.line_axis,
      springSpec,
      showTouchCue: showTouchCue,
    );
    final econItem = _pillarItem(
      s,
      econParts.first,
      econParts.length > 1 ? econParts.sublist(1).join(' ') : '',
      scores.economyDetail,
      Icons.directions_run,
      econSpec,
      showTouchCue: showTouchCue,
    );
    final symItem = _pillarItem(
      s,
      symParts.first,
      symParts.length > 1 ? symParts.sublist(1).join(' ') : '',
      scores.symmetryDetail,
      Icons.balance,
      symSpec,
      showTouchCue: showTouchCue,
    );
    final durItem = _pillarItem(
      s,
      durParts.first,
      durParts.length > 1 ? durParts.sublist(1).join(' ') : '',
      scores.durabilityDetail,
      Icons.battery_charging_full,
      durSpec,
      showTouchCue: showTouchCue,
    );

    if (isTwoByTwo) {
      return Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: springItem),
              const SizedBox(width: 10),
              Expanded(child: econItem),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: symItem),
              const SizedBox(width: 10),
              Expanded(child: durItem),
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: springItem),
        const SizedBox(width: 8),
        Expanded(child: econItem),
        const SizedBox(width: 8),
        Expanded(child: symItem),
        const SizedBox(width: 8),
        Expanded(child: durItem),
      ],
    );
  }

  Widget _pillarItem(
    AppStrings s,
    String line1,
    String line2,
    PillarScoreDetail detail,
    IconData icon,
    MetricTooltipSpec spec, {
    required bool showTouchCue,
  }) {
    final int? score = detail.score;
    final color = score != null ? _colorForScore(score) : LabTheme.textMuted;
    final String? scopeNote;
    switch (detail.scope) {
      case PillarTelemetryScope.full:
        scopeNote = null;
      case PillarTelemetryScope.partialCadenceOnly:
        scopeNote = s.telemetryPillarCadenceOnly;
      case PillarTelemetryScope.partialCardioOnly:
        scopeNote = s.telemetryPillarCardioOnly;
      case PillarTelemetryScope.partialGeneric:
        scopeNote = s.telemetryPillarGeneric;
      case PillarTelemetryScope.unavailable:
        scopeNote = s.telemetryRequiresRd;
    }

    return MetricTooltip(
      spec: spec,
      locale: locale,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                score != null ? '$score%' : 'N/A',
                style: TextStyle(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (showTouchCue) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.info_outline,
                  size: 11,
                  color: LabTheme.primaryCyan.withOpacity(0.75),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 60,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: score != null ? score / 100.0 : 0.0,
                minHeight: 4,
                backgroundColor: LabTheme.border,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            line1,
            style: const TextStyle(
              color: LabTheme.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          Text(
            line2,
            style: const TextStyle(color: LabTheme.textMuted, fontSize: 9.5),
            textAlign: TextAlign.center,
          ),
          if (scopeNote != null) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: score == null
                    ? LabTheme.cardSurfaceLight
                    : LabTheme.primaryCyan.withOpacity(0.1),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: score == null
                      ? LabTheme.border
                      : LabTheme.primaryCyan.withOpacity(0.35),
                  width: 0.7,
                ),
              ),
              child: Text(
                scopeNote,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: score == null
                      ? LabTheme.textMuted
                      : LabTheme.primaryCyan,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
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
