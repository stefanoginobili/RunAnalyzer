import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../state/app_controller.dart';
import 'common/section_card.dart';
import 'header/activity_banner.dart';
import 'header/activity_trim_panel.dart';
import 'header/top_control_bar.dart';
import 'theme/lab_theme.dart';
import 'tier1_executive/health_score_panel.dart';
import 'tier1_executive/kpi_cards_grid.dart';
import 'tier1_executive/virtual_coach_panel.dart';
import 'tier2_timeseries/synchronized_explorer_chart.dart';
import 'tier3_correlations/aerobic_decoupling_chart.dart';
import 'tier3_correlations/fatigue_drift_radar_chart.dart';
import 'tier3_correlations/gait_duty_ribbon_chart.dart';
import 'tier3_correlations/gct_asymmetry_chart.dart';
import 'tier3_correlations/pace_bucket_profile_chart.dart';
import 'tier3_correlations/stiffness_scatter_chart.dart';
import 'tier4_splits/splits_heatmap_table.dart';

class DashboardScreen extends StatelessWidget {
  final AppController controller;

  const DashboardScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final act = controller.analyzedActivity;
        final locale = controller.locale;
        final s = AppStrings.of(locale);

        return Scaffold(
          key: ValueKey('dashboard-rev-${controller.analysisRevision}-${locale.name}'),
          body: Column(
            children: [
              // Persistent Top Control Bar
              TopControlBar(controller: controller),

              // Activity Banner
              if (act != null) ActivityBanner(activity: act, locale: locale),

              // Main Dashboard Scrollable Area
              Expanded(
                child: controller.isLoading
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(color: LabTheme.primaryCyan),
                            const SizedBox(height: 16),
                            Text(
                              s.loadingTitle,
                              style: const TextStyle(color: LabTheme.primaryCyan, fontSize: 13),
                            ),
                          ],
                        ),
                      )
                    : (act == null
                        ? _buildEmptyState(s)
                        : SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (controller.errorMessage != null)
                                  _buildErrorBanner(controller.errorMessage!),

                                // Sprint 4: Collapsible Activity Trimming Panel directly above TIER 1
                                ActivityTrimPanel(controller: controller),

                                // TIER 1: Executive & Virtual Coach
                                TierSectionHeader(
                                  tierNumber: 'TIER 1',
                                  title: s.tier1HeaderTitle,
                                  subtitle: s.tier1HeaderSubtitle,
                                ),
                                const SizedBox(height: 12),
                                HealthScorePanel(
                                  scores: act.healthScores,
                                  locale: locale,
                                  profile: act.profile,
                                  runType: act.sessionRunType,
                                  isHillyCourse: act.isHillyCourse,
                                ),
                                const SizedBox(height: 16),
                                KpiCardsGrid(activity: act, locale: locale),
                                const SizedBox(height: 16),
                                VirtualCoachPanel(
                                  strengths: act.coachingStrengths,
                                  prescriptions: act.coachingPrescriptions,
                                  locale: locale,
                                  profile: act.profile,
                                  runType: act.sessionRunType,
                                  isHillyCourse: act.isHillyCourse,
                                ),
                                const SizedBox(height: 24),

                                // TIER 2: Time-Series Explorer (Chart 1)
                                TierSectionHeader(
                                  tierNumber: 'TIER 2',
                                  title: s.tier2HeaderTitle,
                                  subtitle: s.tier2HeaderSubtitle,
                                ),
                                const SizedBox(height: 12),
                                SynchronizedExplorerChart(activity: act, controller: controller),
                                const SizedBox(height: 24),

                                // TIER 3: Biomechanical Correlations & Durability Suite
                                TierSectionHeader(
                                  tierNumber: 'TIER 3',
                                  title: s.tier3HeaderTitle,
                                  subtitle: s.tier3HeaderSubtitle,
                                ),
                                const SizedBox(height: 12),
                                StiffnessScatterChart(activity: act, locale: locale),
                                const SizedBox(height: 16),
                                GaitDutyRibbonChart(activity: act, locale: locale),
                                const SizedBox(height: 16),
                                GctAsymmetryChart(activity: act, locale: locale),
                                const SizedBox(height: 16),
                                AerobicDecouplingChart(activity: act, locale: locale),
                                const SizedBox(height: 16),
                                PaceBucketProfileChart(activity: act, locale: locale),
                                const SizedBox(height: 16),
                                FatigueDriftRadarChart(activity: act, locale: locale),
                                const SizedBox(height: 24),

                                // TIER 4: Splits & Lap Heatmap Table (Chart 7b)
                                TierSectionHeader(
                                  tierNumber: 'TIER 4',
                                  title: s.tier4HeaderTitle,
                                  subtitle: s.tier4HeaderSubtitle,
                                ),
                                const SizedBox(height: 12),
                                SplitsHeatmapTable(activity: act, controller: controller),
                                const SizedBox(height: 32),
                              ],
                            ),
                          )),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(AppStrings s) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (controller.errorMessage != null)
                _buildErrorBanner(controller.errorMessage!),
              Icon(Icons.directions_run, size: 64, color: LabTheme.primaryCyan.withOpacity(0.4)),
              const SizedBox(height: 16),
              Text(
                s.noActivityTitle,
                style: const TextStyle(color: LabTheme.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                s.noActivitySubtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: LabTheme.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  ElevatedButton.icon(
                    icon: const Icon(Icons.flash_on),
                    label: Text(s.sampleLongRunTitle),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: LabTheme.primaryCyan,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    ),
                    onPressed: () => controller.loadSampleActivity(
                      SampleFixtureId.longRun24915433799,
                    ),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.timer, color: LabTheme.primaryCyan),
                    label: Text(
                      s.sampleThresholdTitle,
                      style: const TextStyle(color: LabTheme.textPrimary),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: LabTheme.primaryCyan),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    ),
                    onPressed: () => controller.loadSampleActivity(
                      SampleFixtureId.threshold4x1600m25271317917,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String error) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: LabTheme.actionRedBg.withOpacity(0.4),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.actionRed),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: LabTheme.actionRed, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(error, style: const TextStyle(color: LabTheme.textPrimary, fontSize: 12.5))),
        ],
      ),
    );
  }
}
