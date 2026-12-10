import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/analyzed_activity.dart';
import '../../domain/models/editable_lap.dart';
import '../../domain/models/heuristic_phase_detection.dart';
import '../../domain/models/lap_filter_state.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';
import 'edit_laps_sheet.dart';
import 'lap_editor_track.dart';

class ActivityPhaseFilterPanel extends StatelessWidget {
  final AppController controller;

  const ActivityPhaseFilterPanel({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final prepared = controller.preparedActivity;
    final activity = controller.analyzedActivity;
    if (prepared == null || activity == null) {
      return const SizedBox.shrink();
    }

    final s = AppStrings.of(controller.locale);
    final rawTotalDist = math.max(1.0, activity.rawTotalDistanceM);
    final sourceColor = _colorForLapSource(controller.lapSource);
    final modalityLabel = s.workoutTargetLabel(activity.workoutTargetModality);
    final hasFitLaps =
        prepared.resolvedRawLaps.any((l) => l.rawDistanceM > 1e-6);
    final isMobile = Responsive.isMobile(context);

    final sourceFormat = activity.rawActivity.sourceFormat;
    final actionButtons = <Widget>[
      if (hasFitLaps)
        _buildSourceResetButton(
          buttonKey: const ValueKey('lap_source_fit_btn'),
          label: s.lapSourceFitBtnFor(sourceFormat),
          isSelected: controller.lapSource == LapSource.fitOriginal,
          onPressed: () => controller.resetToFitLaps(),
        ),
      _buildSourceResetButton(
        buttonKey: const ValueKey('lap_source_auto1km_btn'),
        label: s.lapSourceAuto1KmBtn,
        isSelected: controller.lapSource == LapSource.auto1Km,
        onPressed: () => controller.resetToAuto1Km(),
      ),
      OutlinedButton.icon(
        key: const ValueKey('edit_laps_btn'),
        onPressed: () => showEditLapsSheet(context, controller),
        icon: const Icon(Icons.format_list_bulleted, size: 14),
        label: Text(
          s.mobileEditLapsBtn,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: LabTheme.primaryCyan,
          side: BorderSide(color: LabTheme.primaryCyan.withOpacity(0.55)),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      if (controller.canSelectActiveOnly)
        OutlinedButton.icon(
          key: const ValueKey('phase_filter_active_only_btn'),
          onPressed: () => controller.selectActiveOnly(),
          icon: const Icon(Icons.bolt, size: 14),
          label: Text(
            s.phaseFilterActiveOnlyBtn,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: LabTheme.optimalGreen,
            side: BorderSide(color: LabTheme.optimalGreen.withOpacity(0.65)),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      if (activity.isFiltered)
        OutlinedButton.icon(
          key: const ValueKey('phase_filter_all_laps_btn'),
          onPressed: () => controller.selectAllLaps(),
          icon: const Icon(Icons.select_all, size: 14),
          label: Text(
            s.phaseFilterAllLapsBtn,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: LabTheme.textPrimary,
            side: const BorderSide(color: LabTheme.borderLight),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
    ];

    final toggleBtn = IconButton(
      key: const ValueKey('filter_panel_toggle_btn'),
      onPressed: () => controller.toggleFilterPanelExpanded(),
      icon: Icon(
        controller.isFilterPanelExpanded
            ? Icons.expand_less
            : Icons.expand_more,
        color: LabTheme.textSecondary,
        size: 20,
      ),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(),
    );

    final titleAndPills = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        Text(
          s.lapFilterEditorTitle,
          style: const TextStyle(
            color: LabTheme.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        _pillBadge(
          key: const ValueKey('lap_source_badge'),
          label: activity.isFiltered
              ? s.lapSourceFilteredBadgeFor(
                  controller.lapSource,
                  activity.includedLaps.length,
                  activity.editableLaps.length,
                  format: sourceFormat,
                )
              : s.lapSourceBadgeFor(
                  controller.lapSource,
                  controller.editableLaps.length,
                  format: sourceFormat,
                ),
          color: sourceColor,
        ),
        if (activity.workoutName != null && activity.workoutName!.isNotEmpty)
          _pillBadge(
            label: activity.workoutName!,
            color: LabTheme.accentIndigo,
            icon: Icons.fitness_center,
          ),
        if (modalityLabel != null)
          _pillBadge(
            label: modalityLabel,
            color: LabTheme.optimalGreen,
          ),
        _pillBadge(
          key: const ValueKey('phase_filter_summary_badge'),
          label: s.phaseFilterSummaryBadge(
            activity.includedLaps.length,
            activity.editableLaps.length,
            _fmtKm(activity.totalDistanceM),
            _fmtKm(activity.rawTotalDistanceM),
          ),
          color: activity.isFiltered
              ? LabTheme.primaryCyan
              : LabTheme.textSecondary,
        ),
      ],
    );

    return Container(
      key: const ValueKey('activity_phase_filter_panel'),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: LabTheme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: activity.isFiltered
              ? LabTheme.primaryCyan.withOpacity(0.45)
              : LabTheme.border,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header strip (always visible)
          LayoutBuilder(
            builder: (context, constraints) {
              final useCompactHeader =
                  !Responsive.isDesktop(context) || constraints.maxWidth < 860.0;
              return InkWell(
                onTap: () => controller.toggleFilterPanelExpanded(),
                borderRadius: BorderRadius.vertical(
                  top: const Radius.circular(12),
                  bottom: Radius.circular(
                    controller.isFilterPanelExpanded ? 0 : 12,
                  ),
                ),
                child: Padding(
                  padding: isMobile
                      ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
                      : const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                  child: useCompactHeader
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 2),
                                  child: Icon(
                                    Icons.tune,
                                    size: 16,
                                    color: LabTheme.primaryCyan,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: titleAndPills),
                                const SizedBox(width: 8),
                                toggleBtn,
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: actionButtons,
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            const Icon(
                              Icons.tune,
                              size: 16,
                              color: LabTheme.primaryCyan,
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: titleAndPills),
                            const SizedBox(width: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                ...actionButtons,
                                toggleBtn,
                              ],
                            ),
                          ],
                        ),
                ),
              );
            },
          ),

          // Collapsible Body
          if (controller.isFilterPanelExpanded) ...[
            const Divider(height: 1, color: LabTheme.border),
            Padding(
              padding: isMobile
                  ? const EdgeInsets.fromLTRB(12, 10, 12, 12)
                  : const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Inline Guardrail Feedback Banner
                  if (controller.filterFeedbackReason != null &&
                      controller.filterFeedbackReason !=
                          FilterGuardrailReason.none) ...[
                    _buildGuardrailBanner(
                      s: s,
                      reason: controller.filterFeedbackReason!,
                      onDismiss: controller.clearFilterFeedback,
                    ),
                    const SizedBox(height: 10),
                  ],

                  // 2. Present-Only Phase Filter Chips Bar
                  _buildPhaseFilterChipsBar(
                    s: s,
                    summaries: activity.phaseSummaries,
                  ),
                  const SizedBox(height: 10),

                  // 3. Repurposed Heuristic Suggestion Banner (Create & Exclude Phase Laps)
                  if (controller.showHeuristicSuggestionBanner) ...[
                    _buildHeuristicSuggestionBanner(
                      s: s,
                      suggestion: prepared.heuristicSuggestion,
                      isMobile: isMobile,
                    ),
                    const SizedBox(height: 12),
                  ],

                  // 4. 2-Lane Interactive Lap & Phase Editor Track (Trim Sliders Removed)
                  LapEditorTrack(
                    controller: controller,
                    prepared: prepared,
                    rawTotalDist: rawTotalDist,
                  ),

                  const SizedBox(height: 10),

                  // 5. Compact 2-Tile Analyzed vs. Excluded Summary Bar
                  _buildSummaryTilesBar(
                    s: s,
                    activity: activity,
                    isMobile: isMobile,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGuardrailBanner({
    required AppStrings s,
    required FilterGuardrailReason reason,
    required VoidCallback onDismiss,
  }) {
    return Container(
      key: const ValueKey('phase_filter_guardrail_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: LabTheme.actionRedBg.withOpacity(0.28),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.actionRed.withOpacity(0.65)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 16,
            color: LabTheme.actionRed,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              s.filterGuardrailMessage(reason),
              style: const TextStyle(
                color: LabTheme.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          InkWell(
            onTap: onDismiss,
            child: const Icon(
              Icons.close,
              size: 15,
              color: LabTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhaseFilterChipsBar({
    required AppStrings s,
    required List<PhaseGroupSummary> summaries,
  }) {
    final bool isSinglePhase = summaries.length == 1;

    return Wrap(
      key: const ValueKey('phase_filter_chips_bar'),
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.filter_alt_outlined,
              size: 13,
              color: LabTheme.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              '${s.phaseFilterBarLabel}:',
              style: const TextStyle(
                color: LabTheme.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        for (final summary in summaries)
          _buildPhaseChip(
            s: s,
            summary: summary,
            isSinglePhase: isSinglePhase,
          ),
      ],
    );
  }

  Widget _buildPhaseChip({
    required AppStrings s,
    required PhaseGroupSummary summary,
    required bool isSinglePhase,
  }) {
    final color = _colorForPhaseGroup(summary.group);
    final label = s.phaseFilterGroupLabel(summary.group);
    final bool active = summary.isAllIncluded || summary.isPartiallyIncluded;
    final String countText = summary.isPartiallyIncluded
        ? '${summary.includedLaps}/${summary.totalLaps} • ${_fmtKm(summary.includedDistanceM)} km'
        : '${summary.totalLaps} • ${_fmtKm(summary.totalDistanceM)} km';
    final String zeroActiveSuffix =
        summary.hasActiveTelemetry ? '' : ' • ${s.phaseChipZeroActiveSuffix}';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('phase_chip_${summary.group.name}'),
        onTap: () => controller.togglePhaseFilter(summary.group),
        borderRadius: BorderRadius.circular(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36.0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: active
                  ? color.withOpacity(0.18)
                  : LabTheme.background.withOpacity(0.75),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: active ? color.withOpacity(0.85) : LabTheme.border,
                width: active ? 1.2 : 0.9,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: active ? color : color.withOpacity(0.45),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '$label ($countText$zeroActiveSuffix)',
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(
                      color: active ? Colors.white : LabTheme.textMuted,
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (isSinglePhase) ...[
                  const SizedBox(width: 5),
                  Icon(Icons.lock_outline, size: 12, color: color),
                ] else if (summary.isPartiallyIncluded) ...[
                  const SizedBox(width: 5),
                  Icon(Icons.remove, size: 13, color: color),
                ] else if (summary.isAllIncluded) ...[
                  const SizedBox(width: 5),
                  Icon(Icons.check, size: 13, color: color),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeuristicSuggestionBanner({
    required AppStrings s,
    required HeuristicPhaseSuggestion suggestion,
    required bool isMobile,
  }) {
    final wuEnd = suggestion.suggestedWarmupEndDistanceM;
    final cdStart = suggestion.suggestedCooldownStartDistanceM;
    final wuSpan = suggestion.hasSuggestedWarmup && wuEnd != null
        ? '${s.lapPhaseWarmup}: 0.00–${_fmtKm(wuEnd)} km (${_fmtDuration(suggestion.warmupActiveSec)})'
        : null;
    final cdSpan = suggestion.hasSuggestedCooldown && cdStart != null
        ? '${s.lapPhaseCooldown}: ${_fmtKm(cdStart)}–${_fmtKm(suggestion.rawTotalDistanceM)} km (${_fmtDuration(suggestion.cooldownActiveSec)})'
        : null;
    final spansSummary =
        [if (wuSpan != null) wuSpan, if (cdSpan != null) cdSpan].join('  •  ');
    final primaryReason = suggestion.startReason != HeuristicSignalReason.none
        ? suggestion.startReason
        : suggestion.endReason;

    final infoColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              s.heuristicCreateLapsBannerTitle,
              style: const TextStyle(
                color: LabTheme.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            _pillBadge(
              label: s.heuristicConfidenceLabel(suggestion.confidence),
              color: suggestion.confidence == HeuristicConfidence.high
                  ? LabTheme.optimalGreen
                  : (suggestion.confidence == HeuristicConfidence.medium
                      ? LabTheme.monitorAmber
                      : LabTheme.textSecondary),
            ),
            _pillBadge(
              label: s.heuristicReasonLabel(primaryReason),
              color: LabTheme.primaryCyan,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          suggestion.antiFatigueGuardTriggered &&
                  !suggestion.hasSuggestedCooldown
              ? '$spansSummary  •  ${s.trimAntiFatigueNote}'
              : spansSummary,
          style: const TextStyle(
            color: LabTheme.textSecondary,
            fontSize: 11.5,
          ),
        ),
      ],
    );

    final actionsWrap = Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        ElevatedButton(
          key: const ValueKey('apply_heuristic_phase_laps_btn'),
          onPressed: () => controller.applyHeuristicPhaseLaps(),
          style: ElevatedButton.styleFrom(
            backgroundColor: LabTheme.monitorAmber,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            s.heuristicCreateLapsApplyBtn,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ),
        TextButton(
          key: const ValueKey('dismiss_heuristic_suggestion_btn'),
          onPressed: () => controller.dismissHeuristicSuggestion(),
          style: TextButton.styleFrom(
            foregroundColor: LabTheme.textSecondary,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            s.heuristicCreateLapsDismissBtn,
            style: const TextStyle(fontSize: 11),
          ),
        ),
      ],
    );

    return Container(
      key: const ValueKey('heuristic_suggestion_banner'),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 14,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: LabTheme.monitorAmberBg.withOpacity(0.18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LabTheme.monitorAmber.withOpacity(0.55)),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.auto_fix_high,
                        color: LabTheme.monitorAmber,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: infoColumn),
                  ],
                ),
                const SizedBox(height: 10),
                actionsWrap,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Icon(
                  Icons.auto_fix_high,
                  color: LabTheme.monitorAmber,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(child: infoColumn),
                const SizedBox(width: 12),
                actionsWrap,
              ],
            ),
    );
  }

  Widget _buildSummaryTilesBar({
    required AppStrings s,
    required AnalyzedActivity activity,
    required bool isMobile,
  }) {
    final pct = (activity.analyzedFraction * 100.0).round();
    final includedCount = activity.includedLaps.length;
    final excludedCount = activity.excludedLapCount;
    final analyzedLapWord =
        s.isIt ? 'lap' : (includedCount == 1 ? 'lap' : 'laps');
    final excludedLapWord =
        s.isIt ? 'lap' : (excludedCount == 1 ? 'lap' : 'laps');
    final gapsCount = activity.discontinuities.length;
    final gapsWord = s.isIt
        ? (gapsCount == 1 ? 'salto' : 'salti')
        : (gapsCount == 1 ? 'gap' : 'gaps');

    final analyzedTile = _readoutTile(
      key: const ValueKey('filter_analyzed_summary_tile'),
      label: s.filterAnalyzedTileLabel,
      primary:
          '$includedCount/${activity.editableLaps.length} $analyzedLapWord • ${_fmtKm(activity.totalDistanceM)} / ${_fmtKm(activity.rawTotalDistanceM)} km ($pct%)',
      secondary:
          '${_fmtDuration(activity.totalElapsedSec)}  •  $gapsCount $gapsWord',
      color: LabTheme.primaryCyan,
      highlight: true,
    );

    final excludedTile = _readoutTile(
      key: const ValueKey('filter_excluded_summary_tile'),
      label: s.filterExcludedTileLabel,
      primary:
          '$excludedCount $excludedLapWord • ${_fmtKm(activity.excludedDistanceM)} km',
      secondary: activity.isFiltered
          ? s.phaseFilterSummaryBadge(
              activity.includedLaps.length,
              activity.editableLaps.length,
              _fmtKm(activity.totalDistanceM),
              _fmtKm(activity.rawTotalDistanceM),
            )
          : (s.isIt ? 'Nessun lap escluso' : 'No excluded laps'),
      color: activity.isFiltered ? LabTheme.monitorAmber : LabTheme.textSecondary,
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          analyzedTile,
          const SizedBox(height: 8),
          excludedTile,
        ],
      );
    }

    return Row(
      children: [
        Expanded(flex: 2, child: analyzedTile),
        const SizedBox(width: 10),
        Expanded(flex: 1, child: excludedTile),
      ],
    );
  }

  Widget _buildSourceResetButton({
    required Key buttonKey,
    required String label,
    required bool isSelected,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton(
      key: buttonKey,
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: isSelected
            ? LabTheme.primaryCyan.withOpacity(0.14)
            : Colors.transparent,
        foregroundColor:
            isSelected ? LabTheme.primaryCyan : LabTheme.textSecondary,
        side: BorderSide(
          color: isSelected
              ? LabTheme.primaryCyan.withOpacity(0.75)
              : LabTheme.borderLight,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        ),
      ),
    );
  }

  Widget _readoutTile({
    Key? key,
    required String label,
    required String primary,
    required String secondary,
    required Color color,
    bool highlight = false,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: highlight
            ? LabTheme.primaryCyan.withOpacity(0.08)
            : LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color:
              highlight ? LabTheme.primaryCyan.withOpacity(0.45) : LabTheme.border,
          width: 0.9,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              color: LabTheme.textMuted,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            primary,
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            secondary,
            style: const TextStyle(
              color: LabTheme.textSecondary,
              fontSize: 10.5,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _pillBadge({
    Key? key,
    required String label,
    required Color color,
    IconData? icon,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withOpacity(0.5), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Color _colorForLapSource(LapSource source) {
    switch (source) {
      case LapSource.fitOriginal:
        return LabTheme.optimalGreen;
      case LapSource.auto1Km:
        return LabTheme.accentIndigo;
      case LapSource.custom:
        return LabTheme.monitorAmber;
    }
  }

  static Color _colorForPhaseGroup(PhaseFilterGroup group) {
    switch (group) {
      case PhaseFilterGroup.warmup:
        return LabTheme.monitorAmber;
      case PhaseFilterGroup.active:
        return LabTheme.optimalGreen;
      case PhaseFilterGroup.rest:
        return LabTheme.accentIndigo;
      case PhaseFilterGroup.cooldown:
        return LabTheme.accentPurple;
      case PhaseFilterGroup.unstructured:
        return LabTheme.textSecondary;
    }
  }

  static String _fmtKm(double meters) => (meters / 1000.0).toStringAsFixed(2);

  static String _fmtDuration(double sec) {
    final total = sec.round().clamp(0, 864000);
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}
