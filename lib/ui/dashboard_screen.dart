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
import 'tier3_correlations/hip_vs_leg_propulsion_chart.dart';
import 'tier3_correlations/pace_bucket_profile_chart.dart';
import 'tier3_correlations/stiffness_scatter_chart.dart';
import 'tier4_splits/lap_inspector/lap_inspector_host.dart';
import 'tier4_splits/splits_heatmap_table.dart';

class DashboardScreen extends StatefulWidget {
  final AppController controller;

  const DashboardScreen({super.key, required this.controller});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final Map<DashboardTier, GlobalKey> _tierHeaderKeys = {
    for (final tier in DashboardTier.values) tier: GlobalKey(),
  };

  AppController get controller => widget.controller;

  void _handleTierTap(DashboardTier tier) {
    final wasOpen = controller.isTierExpanded(tier);
    controller.toggleDashboardTier(tier);
    if (!wasOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final headerContext = _tierHeaderKeys[tier]?.currentContext;
        if (headerContext == null) return;
        Scrollable.ensureVisible(
          headerContext,
          alignment: 0.0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      });
    }
  }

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
                          ? _buildLoadingState(context, s)
                          : (act == null
                              ? _buildEmptyState(context, s)
                              : Builder(
                                  builder: (context) {
                                    final pagePad =
                                        Responsive.pagePadding(context);
                                    final tier1Open = controller
                                        .isTierExpanded(DashboardTier.tier1);
                                    final tier2Open = controller
                                        .isTierExpanded(DashboardTier.tier2);
                                    final tier3Open = controller
                                        .isTierExpanded(DashboardTier.tier3);
                                    final tier4Open = controller
                                        .isTierExpanded(DashboardTier.tier4);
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

                                                    // TIER 1: Executive & Virtual Coach (Exclusive Accordion)
                                                    KeyedSubtree(
                                                      key: _tierHeaderKeys[
                                                          DashboardTier.tier1],
                                                      child: TierSectionHeader(
                                                        key: const ValueKey(
                                                          'accordion_tier_header_tier1',
                                                        ),
                                                        tierNumber: 'TIER 1',
                                                        leadingIcon: Icons
                                                            .monitor_heart_outlined,
                                                        title: s
                                                            .accordionTier1PlainTitle,
                                                        previewChips: [
                                                          if (act.healthScores
                                                                  .overallScore !=
                                                              null)
                                                            TierPreviewChip(
                                                              label: s
                                                                  .accordionChipScore(
                                                                act.healthScores
                                                                    .overallScore!,
                                                              ),
                                                              emphasized: true,
                                                            ),
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChip16Kpis,
                                                          ),
                                                          TierPreviewChip(
                                                            label: act
                                                                    .coachingPrescriptions
                                                                    .isEmpty
                                                                ? s.accordionChipVirtualCoach
                                                                : s.accordionChipVirtualCoachCount(
                                                                    act.coachingPrescriptions
                                                                        .length,
                                                                  ),
                                                          ),
                                                        ],
                                                        actionLabel: tier1Open
                                                            ? s.accordionActionCollapse
                                                            : s.accordionActionExpand,
                                                        actionPillKey:
                                                            const ValueKey(
                                                          'accordion_tier_action_pill_tier1',
                                                        ),
                                                        attachToBody: tier1Open,
                                                        isExpanded: tier1Open,
                                                        tooltip: tier1Open
                                                            ? s.accordionCollapseHint
                                                            : s.accordionExpandHint,
                                                        onTap: () =>
                                                            _handleTierTap(
                                                          DashboardTier.tier1,
                                                        ),
                                                      ),
                                                    ),
                                                    if (tier1Open) ...[
                                                      TierAccordionBody(
                                                        key: const ValueKey(
                                                          'accordion_tier_body_tier1',
                                                        ),
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .stretch,
                                                          children: [
                                                            HealthScorePanel(
                                                              scores: act
                                                                  .healthScores,
                                                              locale: locale,
                                                              profile:
                                                                  act.profile,
                                                              hardware: act
                                                                  .detectedHardware,
                                                              runType: act
                                                                  .sessionRunType,
                                                              runTypeMode: act
                                                                  .runTypeMode,
                                                              distinctActiveRunTypes:
                                                                  act.distinctActiveLapRunTypes,
                                                              isHillyCourse: act
                                                                  .isHillyCourse,
                                                            ),
                                                            const SizedBox(
                                                              height: 16,
                                                            ),
                                                            KpiCardsGrid(
                                                              activity: act,
                                                              locale: locale,
                                                            ),
                                                            const SizedBox(
                                                              height: 16,
                                                            ),
                                                            VirtualCoachPanel(
                                                              strengths: act
                                                                  .coachingStrengths,
                                                              prescriptions: act
                                                                  .coachingPrescriptions,
                                                              locale: locale,
                                                              profile:
                                                                  act.profile,
                                                              runType: act
                                                                  .sessionRunType,
                                                              runTypeMode: act
                                                                  .runTypeMode,
                                                              distinctActiveRunTypes:
                                                                  act.distinctActiveLapRunTypes,
                                                              isHillyCourse: act
                                                                  .isHillyCourse,
                                                              hasRunningDynamics:
                                                                  act.detectedHardware
                                                                      .hasRunningDynamics,
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(height: 4),
                                                    ],

                                                    // TIER 2: Time-Series Explorer (Chart 1)
                                                    KeyedSubtree(
                                                      key: _tierHeaderKeys[
                                                          DashboardTier.tier2],
                                                      child: TierSectionHeader(
                                                        key: const ValueKey(
                                                          'accordion_tier_header_tier2',
                                                        ),
                                                        tierNumber: 'TIER 2',
                                                        leadingIcon:
                                                            Icons.show_chart,
                                                        title: s
                                                            .accordionTier2PlainTitle,
                                                        previewChips: [
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChipMultiMetricChart,
                                                          ),
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChipElevation,
                                                          ),
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChipClickLapMap,
                                                          ),
                                                        ],
                                                        actionLabel: tier2Open
                                                            ? s.accordionActionCollapse
                                                            : s.accordionActionExpand,
                                                        actionPillKey:
                                                            const ValueKey(
                                                          'accordion_tier_action_pill_tier2',
                                                        ),
                                                        attachToBody: tier2Open,
                                                        isExpanded: tier2Open,
                                                        tooltip: tier2Open
                                                            ? s.accordionCollapseHint
                                                            : s.accordionExpandHint,
                                                        onTap: () =>
                                                            _handleTierTap(
                                                          DashboardTier.tier2,
                                                        ),
                                                      ),
                                                    ),
                                                    if (tier2Open) ...[
                                                      TierAccordionBody(
                                                        key: const ValueKey(
                                                          'accordion_tier_body_tier2',
                                                        ),
                                                        child:
                                                            SynchronizedExplorerChart(
                                                          activity: act,
                                                          controller:
                                                              controller,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 4),
                                                    ],

                                                    // TIER 3: Biomechanical Correlations & Durability Suite
                                                    KeyedSubtree(
                                                      key: _tierHeaderKeys[
                                                          DashboardTier.tier3],
                                                      child: TierSectionHeader(
                                                        key: const ValueKey(
                                                          'accordion_tier_header_tier3',
                                                        ),
                                                        tierNumber: 'TIER 3',
                                                        leadingIcon: Icons
                                                            .analytics_outlined,
                                                        title: s
                                                            .accordionTier3PlainTitle,
                                                        previewChips: [
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChip7Charts,
                                                          ),
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChipStiffness,
                                                          ),
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChipLrSymmetry,
                                                          ),
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChipHipVsLeg,
                                                          ),
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChipDecoupling,
                                                          ),
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChipFatigue,
                                                          ),
                                                        ],
                                                        actionLabel: tier3Open
                                                            ? s.accordionActionCollapse
                                                            : s.accordionActionExpand,
                                                        actionPillKey:
                                                            const ValueKey(
                                                          'accordion_tier_action_pill_tier3',
                                                        ),
                                                        attachToBody: tier3Open,
                                                        isExpanded: tier3Open,
                                                        tooltip: tier3Open
                                                            ? s.accordionCollapseHint
                                                            : s.accordionExpandHint,
                                                        onTap: () =>
                                                            _handleTierTap(
                                                          DashboardTier.tier3,
                                                        ),
                                                      ),
                                                    ),
                                                    if (tier3Open) ...[
                                                      TierAccordionBody(
                                                        key: const ValueKey(
                                                          'accordion_tier_body_tier3',
                                                        ),
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .stretch,
                                                          children: [
                                                            StiffnessScatterChart(
                                                              activity: act,
                                                              locale: locale,
                                                            ),
                                                            const SizedBox(
                                                              height: 16,
                                                            ),
                                                            GaitDutyRibbonChart(
                                                              activity: act,
                                                              locale: locale,
                                                            ),
                                                            const SizedBox(
                                                              height: 16,
                                                            ),
                                                            GctAsymmetryChart(
                                                              activity: act,
                                                              locale: locale,
                                                            ),
                                                            const SizedBox(
                                                              height: 16,
                                                            ),
                                                            HipVsLegPropulsionChart(
                                                              activity: act,
                                                              locale: locale,
                                                            ),
                                                            const SizedBox(
                                                              height: 16,
                                                            ),
                                                            AerobicDecouplingChart(
                                                              activity: act,
                                                              locale: locale,
                                                            ),
                                                            const SizedBox(
                                                              height: 16,
                                                            ),
                                                            PaceBucketProfileChart(
                                                              activity: act,
                                                              locale: locale,
                                                            ),
                                                            const SizedBox(
                                                              height: 16,
                                                            ),
                                                            FatigueDriftRadarChart(
                                                              activity: act,
                                                              locale: locale,
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(height: 4),
                                                    ],

                                                    // TIER 4: Splits & Lap Heatmap Table (Chart 7b)
                                                    KeyedSubtree(
                                                      key: _tierHeaderKeys[
                                                          DashboardTier.tier4],
                                                      child: TierSectionHeader(
                                                        key: const ValueKey(
                                                          'accordion_tier_header_tier4',
                                                        ),
                                                        tierNumber: 'TIER 4',
                                                        leadingIcon: Icons
                                                            .table_rows_outlined,
                                                        title: s
                                                            .accordionTier4PlainTitle,
                                                        previewChips: [
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChipLaps(
                                                              act.includedLapSummaries
                                                                  .length,
                                                            ),
                                                            emphasized: true,
                                                          ),
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChipHeatmapTable,
                                                          ),
                                                          TierPreviewChip(
                                                            label: s
                                                                .accordionChipLapMapProfile,
                                                          ),
                                                        ],
                                                        actionLabel: tier4Open
                                                            ? s.accordionActionCollapse
                                                            : s.accordionActionExpand,
                                                        actionPillKey:
                                                            const ValueKey(
                                                          'accordion_tier_action_pill_tier4',
                                                        ),
                                                        attachToBody: tier4Open,
                                                        isExpanded: tier4Open,
                                                        tooltip: tier4Open
                                                            ? s.accordionCollapseHint
                                                            : s.accordionExpandHint,
                                                        onTap: () =>
                                                            _handleTierTap(
                                                          DashboardTier.tier4,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (tier4Open)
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
                                              attachedToAccordionHeader: true,
                                            ),
                                          ),
                                        SliverToBoxAdapter(
                                          child: Padding(
                                            padding: EdgeInsets.fromLTRB(
                                              pagePad.left,
                                              tier4Open ? 0 : 16,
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

  Widget _buildLoadingState(BuildContext context, AppStrings s) {
    final isMobile = Responsive.isMobile(context);
    final fileName = controller.loadingFileName;

    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            key: const ValueKey('activity_loading_indicator'),
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 20 : 28,
              vertical: isMobile ? 24 : 30,
            ),
            decoration: BoxDecoration(
              color: LabTheme.cardSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: LabTheme.primaryCyan.withOpacity(0.45),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(
                    color: LabTheme.primaryCyan,
                    strokeWidth: 3.0,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  s.uploadLoadingTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: LabTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  s.uploadLoadingSubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: LabTheme.textSecondary,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
                if (fileName != null && fileName.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: LabTheme.background,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: LabTheme.border),
                    ),
                    child: Text(
                      fileName,
                      key: const ValueKey('activity_loading_filename'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: LabTheme.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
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
