import 'package:flutter/material.dart';

import '../state/app_controller.dart';
import 'header/activity_banner.dart';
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

        return Scaffold(
          body: Column(
            children: [
              // Persistent Top Control Bar
              TopControlBar(controller: controller),

              // Activity Banner
              if (act != null) ActivityBanner(activity: act),

              // Main Dashboard Scrollable Area
              Expanded(
                child: controller.isLoading
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: LabTheme.primaryCyan),
                            SizedBox(height: 16),
                            Text(
                              'Analyzing Activity Telemetry & Spring-Mass Dynamics...',
                              style: TextStyle(color: LabTheme.primaryCyan, fontSize: 13),
                            ),
                          ],
                        ),
                      )
                    : (act == null
                        ? _buildEmptyState()
                        : SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (controller.errorMessage != null)
                                  _buildErrorBanner(controller.errorMessage!),

                                // TIER 1: Executive & Virtual Coach
                                HealthScorePanel(scores: act.healthScores),
                                const SizedBox(height: 16),
                                KpiCardsGrid(activity: act),
                                const SizedBox(height: 16),
                                VirtualCoachPanel(
                                  strengths: act.coachingStrengths,
                                  prescriptions: act.coachingPrescriptions,
                                ),
                                const SizedBox(height: 20),

                                // TIER 2: Time-Series Explorer (Chart 1)
                                SynchronizedExplorerChart(activity: act, controller: controller),
                                const SizedBox(height: 20),

                                // TIER 3: Biomechanical Correlations & Durability Suite
                                StiffnessScatterChart(activity: act),
                                const SizedBox(height: 16),
                                GaitDutyRibbonChart(activity: act),
                                const SizedBox(height: 16),
                                GctAsymmetryChart(activity: act),
                                const SizedBox(height: 16),
                                AerobicDecouplingChart(activity: act),
                                const SizedBox(height: 16),
                                PaceBucketProfileChart(activity: act),
                                const SizedBox(height: 16),
                                FatigueDriftRadarChart(activity: act),
                                const SizedBox(height: 20),

                                // TIER 4: Splits & Lap Heatmap Table (Chart 7b)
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

  Widget _buildEmptyState() {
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
              const Text(
                'NO ACTIVITY LOADED',
                style: TextStyle(color: LabTheme.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Upload a Garmin .FIT or .ZIP file, or load the built-in reference workout to begin.',
                textAlign: TextAlign.center,
                style: TextStyle(color: LabTheme.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                icon: const Icon(Icons.flash_on),
                label: const Text('Load Sample Run (24915433799.zip)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: LabTheme.primaryCyan,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                onPressed: () => controller.loadSampleActivity(),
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
