import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/coaching_insight.dart';
import '../../domain/models/runner_profile.dart';
import '../../domain/models/session_run_type.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../l10n/app_strings.dart';
import '../common/section_card.dart';
import '../common/status_badge.dart';
import '../theme/lab_theme.dart';

class VirtualCoachPanel extends StatelessWidget {
  final List<CoachingStrength> strengths;
  final List<CoachingPrescription> prescriptions;
  final RunnerProfile profile;
  final SessionRunType runType;
  final RunTypeMode runTypeMode;
  final List<SessionRunType> distinctActiveRunTypes;
  final bool isHillyCourse;
  final AppLocale locale;
  final bool hasRunningDynamics;

  VirtualCoachPanel({
    super.key,
    required this.strengths,
    required this.prescriptions,
    RunnerProfile? profile,
    this.runType = SessionRunType.longRun,
    this.runTypeMode = RunTypeMode.singleSession,
    this.distinctActiveRunTypes = const [],
    this.isHillyCourse = false,
    this.locale = AppLocale.en,
    this.hasRunningDynamics = true,
  }) : profile = profile ?? RunnerProfile.defaultReferenceProfile();

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(locale);
    const guideBuilder = ChartReadingGuideBuilder();
    final guide = guideBuilder.buildGuide(
      chartId: 'tier1_coach',
      profile: profile,
      runType: runType,
      locale: locale,
      isHillyCourse: isHillyCourse,
      runTypeMode: runTypeMode,
      distinctActiveRunTypes: distinctActiveRunTypes,
    );

    return SectionCard(
      title: s.virtualCoachTitle,
      subtitle: s.virtualCoachSubtitle,
      tierBadge: 'TIER 1 • PANEL 1B',
      readingGuide: guide,
      locale: locale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!hasRunningDynamics) ...[
            Container(
              key: const ValueKey('coach_partial_scope_note'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: LabTheme.primaryCyan.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: LabTheme.primaryCyan.withOpacity(0.45),
                  width: 0.9,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.info_outline,
                      size: 16,
                      color: LabTheme.primaryCyan,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.coachPartialScopeNote,
                      style: const TextStyle(
                        color: LabTheme.textSecondary,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          // Strengths Section
          if (strengths.isNotEmpty) ...[
            Text(
              s.biomechanicalStrengths,
              style: const TextStyle(
                color: LabTheme.optimalGreen,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: strengths.map((st) => _strengthBadge(st)).toList(),
            ),
            const SizedBox(height: 18),
            const Divider(color: LabTheme.border),
            const SizedBox(height: 14),
          ],

          // Prescriptions Section
          Text(
            s.correctivePrescriptions,
            style: const TextStyle(
              color: LabTheme.primaryCyan,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 10),
          if (prescriptions.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: LabTheme.optimalGreenBg.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: LabTheme.optimalGreen.withOpacity(0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle, color: LabTheme.optimalGreen, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      s.noPrescriptionsNeeded,
                      style: const TextStyle(color: LabTheme.textPrimary, fontSize: 13),
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: prescriptions.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (ctx, idx) => _prescriptionCard(prescriptions[idx], s),
            ),
        ],
      ),
    );
  }

  Widget _strengthBadge(CoachingStrength st) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: LabTheme.optimalGreenBg.withOpacity(0.25),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.optimalGreen.withOpacity(0.5), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified, size: 14, color: LabTheme.optimalGreen),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '${st.title} (${st.metricHighlight})',
              softWrap: true,
              style: const TextStyle(
                color: LabTheme.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _prescriptionCard(CoachingPrescription p, AppStrings s) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: p.severity == MetricStatusZone.actionNeeded
              ? LabTheme.actionRed.withOpacity(0.5)
              : LabTheme.monitorAmber.withOpacity(0.5),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Status Badge + Title
          Row(
            children: [
              StatusBadge(zone: p.severity, locale: locale),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  p.title,
                  style: const TextStyle(
                    color: LabTheme.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Layer 1: Plain-Language Diagnosis
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: LabTheme.background.withOpacity(0.6),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.medical_services_outlined, size: 16, color: LabTheme.primaryCyan),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: const TextStyle(fontFamily: 'Roboto'),
                      children: [
                        TextSpan(
                          text: '${s.diagnosisLabel}: ',
                          style: const TextStyle(color: LabTheme.primaryCyan, fontWeight: FontWeight.bold, fontSize: 12, fontFamily: 'Roboto'),
                        ),
                        TextSpan(
                          text: p.diagnosis,
                          style: const TextStyle(color: LabTheme.textPrimary, fontSize: 12, height: 1.35, fontFamily: 'Roboto'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Layer 2: In-Run Mental Cues
          Text(
            s.inRunCuesLabel,
            style: const TextStyle(color: LabTheme.textMuted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
          const SizedBox(height: 4),
          Column(
            children: p.mentalCues.map((cue) {
              return Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('• ', style: TextStyle(color: LabTheme.accentIndigo, fontWeight: FontWeight.bold)),
                    Expanded(
                      child: Text(
                        cue,
                        style: const TextStyle(color: LabTheme.textSecondary, fontSize: 11.5, fontStyle: FontStyle.italic),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 6),

          // Layer 3: Corrective Drills & Strength
          Text(
            s.correctiveDrillsLabel,
            style: const TextStyle(color: LabTheme.textMuted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
          const SizedBox(height: 4),
          Column(
            children: p.correctiveDrills.map((drill) {
              return Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('-> ', style: TextStyle(color: LabTheme.optimalGreen, fontWeight: FontWeight.bold, fontFamily: 'Roboto')),
                    Expanded(
                      child: Text(
                        drill,
                        style: const TextStyle(color: LabTheme.textPrimary, fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
