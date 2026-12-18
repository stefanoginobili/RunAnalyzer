import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../state/app_controller.dart';
import 'common/responsive.dart';
import 'common/section_card.dart';
import 'footer/llm_prompt_export_card.dart';
import 'header/activity_banner.dart';
import 'header/activity_lap_summary_bar.dart';
import 'header/hardware_details_sheet.dart';
import 'header/placement_warning_banner.dart';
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
import 'tier4_splits/lap_inspector/lap_inspector_host.dart';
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

        final inspectedData =
            controller.isLapInspectorOpen ? controller.inspectedLapData : null;

        return Scaffold(
          body: SafeArea(
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Persistent Top Control Bar
                    TopControlBar(controller: controller),

                    // Main Dashboard Scrollable Area
                    Expanded(
                      child: controller.isLoading
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const CircularProgressIndicator(
                                    color: LabTheme.primaryCyan,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    s.loadingTitle,
                                    style: const TextStyle(
                                      color: LabTheme.primaryCyan,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : (act == null
                              ? _buildEmptyState(context, s)
                              : Builder(
                                  builder: (context) {
                                    final pagePad =
                                        Responsive.pagePadding(context);
                                    return CustomScrollView(
                                      key: const ValueKey(
                                        'dashboard_main_scroll_view',
                                      ),
                                      cacheExtent: 12000.0,
                                      slivers: [
                                        SliverToBoxAdapter(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              ActivityBanner(
                                                activity: act,
                                                locale: locale,
                                              ),
                                              if (act.detectedHardware
                                                      .showPlacementUnknownWarning &&
                                                  !controller
                                                      .isPlacementWarningDismissed)
                                                Padding(
                                                  padding: EdgeInsets.fromLTRB(
                                                    pagePad.left,
                                                    10,
                                                    pagePad.right,
                                                    0,
                                                  ),
                                                  child: PlacementWarningBanner(
                                                    hardware:
                                                        act.detectedHardware,
                                                    locale: locale,
                                                    onOpenDetails: () =>
                                                        showHardwareDetailsDialogOrSheet(
                                                      context,
                                                      hardware:
                                                          act.detectedHardware,
                                                      locale: locale,
                                                    ),
                                                    onDismiss: () => controller
                                                        .dismissPlacementWarning(),
                                                  ),
                                                ),
                                              Padding(
                                                padding: EdgeInsets.fromLTRB(
                                                  pagePad.left,
                                                  pagePad.top,
                                                  pagePad.right,
                                                  0,
                                                ),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .stretch,
                                                  children: [
                                                    if (controller
                                                            .errorMessage !=
                                                        null)
                                                      _buildErrorBanner(
                                                        controller
                                                            .errorMessage!,
                                                      ),

                                                    // Sprint 10: Compact Non-Expandable Lap Summary Bar directly above TIER 1
                                                    ActivityLapSummaryBar(
                                                      controller: controller,
                                                    ),

                                                    // TIER 1: Executive & Virtual Coach
                                                    TierSectionHeader(
                                                      tierNumber: 'TIER 1',
                                                      title: s.tier1HeaderTitle,
                                                      subtitle:
                                                          s.tier1HeaderSubtitle,
                                                    ),
                                                    const SizedBox(height: 12),
                                                    HealthScorePanel(
                                                      scores: act.healthScores,
                                                      locale: locale,
                                                      profile: act.profile,
                                                      hardware:
                                                          act.detectedHardware,
                                                      runType:
                                                          act.sessionRunType,
                                                      runTypeMode:
                                                          act.runTypeMode,
                                                      distinctActiveRunTypes: act
                                                          .distinctActiveLapRunTypes,
                                                      isHillyCourse:
                                                          act.isHillyCourse,
                                                    ),
                                                    const SizedBox(height: 16),
                                                    KpiCardsGrid(
                                                      activity: act,
                                                      locale: locale,
                                                    ),
                                                    const SizedBox(height: 16),
                                                    VirtualCoachPanel(
                                                      strengths:
                                                          act.coachingStrengths,
                                                      prescriptions: act
                                                          .coachingPrescriptions,
                                                      locale: locale,
                                                      profile: act.profile,
                                                      runType:
                                                          act.sessionRunType,
                                                      runTypeMode:
                                                          act.runTypeMode,
                                                      distinctActiveRunTypes: act
                                                          .distinctActiveLapRunTypes,
                                                      isHillyCourse:
                                                          act.isHillyCourse,
                                                      hasRunningDynamics: act
                                                          .detectedHardware
                                                          .hasRunningDynamics,
                                                    ),
                                                    const SizedBox(height: 24),

                                                    // TIER 2: Time-Series Explorer (Chart 1)
                                                    TierSectionHeader(
                                                      tierNumber: 'TIER 2',
                                                      title: s.tier2HeaderTitle,
                                                      subtitle:
                                                          s.tier2HeaderSubtitle,
                                                    ),
                                                    const SizedBox(height: 12),
                                                    SynchronizedExplorerChart(
                                                      activity: act,
                                                      controller: controller,
                                                    ),
                                                    const SizedBox(height: 24),

                                                    // TIER 3: Biomechanical Correlations & Durability Suite
                                                    TierSectionHeader(
                                                      tierNumber: 'TIER 3',
                                                      title: s.tier3HeaderTitle,
                                                      subtitle:
                                                          s.tier3HeaderSubtitle,
                                                    ),
                                                    const SizedBox(height: 12),
                                                    StiffnessScatterChart(
                                                      activity: act,
                                                      locale: locale,
                                                    ),
                                                    const SizedBox(height: 16),
                                                    GaitDutyRibbonChart(
                                                      activity: act,
                                                      locale: locale,
                                                    ),
                                                    const SizedBox(height: 16),
                                                    GctAsymmetryChart(
                                                      activity: act,
                                                      locale: locale,
                                                    ),
                                                    const SizedBox(height: 16),
                                                    AerobicDecouplingChart(
                                                      activity: act,
                                                      locale: locale,
                                                    ),
                                                    const SizedBox(height: 16),
                                                    PaceBucketProfileChart(
                                                      activity: act,
                                                      locale: locale,
                                                    ),
                                                    const SizedBox(height: 16),
                                                    FatigueDriftRadarChart(
                                                      activity: act,
                                                      locale: locale,
                                                    ),
                                                    const SizedBox(height: 24),

                                                    // TIER 4: Splits & Lap Heatmap Table (Chart 7b)
                                                    TierSectionHeader(
                                                      tierNumber: 'TIER 4',
                                                      title: s.tier4HeaderTitle,
                                                      subtitle:
                                                          s.tier4HeaderSubtitle,
                                                    ),
                                                    const SizedBox(height: 12),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        SliverPadding(
                                          padding: EdgeInsets.fromLTRB(
                                            pagePad.left,
                                            0,
                                            pagePad.right,
                                            20,
                                          ),
                                          sliver: SliverSplitsHeatmapTable(
                                            activity: act,
                                            controller: controller,
                                          ),
                                        ),
                                        SliverToBoxAdapter(
                                          child: Padding(
                                            padding: EdgeInsets.fromLTRB(
                                              pagePad.left,
                                              0,
                                              pagePad.right,
                                              pagePad.bottom + 32,
                                            ),
                                            child: LlmPromptExportCard(
                                              controller: controller,
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                )),
                    ),
                  ],
                ),
                if (inspectedData != null)
                  LapInspectorHost(
                    controller: controller,
                    data: inspectedData,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context, AppStrings s) {
    final isMobile = Responsive.isMobile(context);

    return Center(
      child: SingleChildScrollView(
        padding: isMobile
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
            : const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Container(
            padding: isMobile
                ? const EdgeInsets.symmetric(horizontal: 16, vertical: 24)
                : const EdgeInsets.symmetric(horizontal: 32, vertical: 36),
            decoration: BoxDecoration(
              color: LabTheme.cardSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: LabTheme.border, width: 1.2),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controller.errorMessage != null)
                  _buildErrorBanner(controller.errorMessage!),
                Container(
                  padding: EdgeInsets.all(isMobile ? 12 : 16),
                  decoration: BoxDecoration(
                    color: LabTheme.primaryCyan.withOpacity(0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: LabTheme.primaryCyan.withOpacity(0.5),
                      width: 1.2,
                    ),
                  ),
                  child: Icon(
                    Icons.directions_run,
                    size: isMobile ? 34 : 40,
                    color: LabTheme.primaryCyan,
                  ),
                ),
                SizedBox(height: isMobile ? 16 : 20),
                Text(
                  s.noActivityTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: LabTheme.textPrimary,
                    fontSize: isMobile ? 18 : 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  s.noActivitySubtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: LabTheme.textSecondary,
                    fontSize: isMobile ? 13 : 13.5,
                    height: 1.45,
                  ),
                ),
                SizedBox(height: isMobile ? 22 : 28),
                ElevatedButton.icon(
                  key: const ValueKey('empty_state_upload_button'),
                  icon: const Icon(Icons.upload_file, size: 20),
                  label: Text(
                    s.emptyStateUploadCta,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: LabTheme.primaryCyan,
                    foregroundColor: Colors.black,
                    minimumSize: const Size(0, 44),
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 20 : 28,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => controller.pickAndLoadFile(),
                ),
                SizedBox(height: isMobile ? 22 : 28),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Expanded(
                      child: Divider(color: LabTheme.border, thickness: 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isMobile ? 220 : 340,
                        ),
                        child: Text(
                          s.emptyStateSamplesDivider,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: LabTheme.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Divider(color: LabTheme.border, thickness: 1),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildEmptyStateSampleLink(
                        key: const ValueKey('empty_state_sample_long_run'),
                        icon: Icons.flash_on_outlined,
                        title: s.sampleLongRunTitle,
                        formatTag: s.sampleFormatFit,
                        isMobile: isMobile,
                        onPressed: () => controller.loadSampleActivity(
                          SampleFixtureId.longRun24915433799,
                        ),
                      ),
                      _buildEmptyStateSampleLink(
                        key: const ValueKey('empty_state_sample_threshold'),
                        icon: Icons.timer_outlined,
                        title: s.sampleThresholdTitle,
                        formatTag: s.sampleFormatFit,
                        isMobile: isMobile,
                        onPressed: () => controller.loadSampleActivity(
                          SampleFixtureId.threshold4x1600m25271317917,
                        ),
                      ),
                      _buildEmptyStateSampleLink(
                        key: const ValueKey('empty_state_sample_tcx_track'),
                        icon: Icons.route_outlined,
                        title: s.sampleTcxTrackTitle,
                        formatTag: s.sampleFormatTcxNoRd,
                        isMobile: isMobile,
                        onPressed: () => controller.loadSampleActivity(
                          SampleFixtureId.tcxTrackRun25136401457,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: isMobile ? 18 : 24),
                Container(
                  key: const ValueKey('empty_state_privacy_notice'),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: LabTheme.optimalGreenBg.withOpacity(0.22),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: LabTheme.optimalGreen.withOpacity(0.35),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: LabTheme.optimalGreen,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          s.emptyStatePrivacyNotice,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: LabTheme.textSecondary,
                            fontSize: 11.5,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyStateSampleLink({
    required Key key,
    required IconData icon,
    required String title,
    required String formatTag,
    required bool isMobile,
    required VoidCallback onPressed,
  }) {
    return TextButton(
      key: key,
      onPressed: onPressed,
      style: ButtonStyle(
        minimumSize: const MaterialStatePropertyAll(Size(0, 44)),
        padding: MaterialStatePropertyAll(
          EdgeInsets.symmetric(
            horizontal: isMobile ? 10 : 12,
            vertical: 8,
          ),
        ),
        shape: MaterialStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        backgroundColor: const MaterialStatePropertyAll(Colors.transparent),
        overlayColor: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.pressed)) {
            return LabTheme.primaryCyan.withOpacity(0.14);
          }
          if (states.contains(MaterialState.hovered) ||
              states.contains(MaterialState.focused)) {
            return LabTheme.primaryCyan.withOpacity(0.08);
          }
          return Colors.transparent;
        }),
        foregroundColor: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.hovered) ||
              states.contains(MaterialState.focused)) {
            return LabTheme.primaryCyan;
          }
          return LabTheme.textSecondary;
        }),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 15,
            color: LabTheme.textMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                fontSize: isMobile ? 12.5 : 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            formatTag,
            style: const TextStyle(
              color: LabTheme.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right,
            size: 15,
            color: LabTheme.textMuted.withOpacity(0.65),
          ),
        ],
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
