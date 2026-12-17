import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/models/editable_lap.dart';
import '../../domain/models/heuristic_phase_detection.dart';
import '../../domain/models/lap_filter_state.dart';
import '../../domain/services/lap_editor_service.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/discontinuity_painter.dart';
import '../common/map_route_painting.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';
import 'lap_editor/lap_phase_map_editor_modal.dart';

/// Compact, strictly non-expandable dashboard summary bar replacing the bulky
/// inline `ActivityPhaseFilterPanel` (§14.1.1 & §14.5.1).
class ActivityLapSummaryBar extends StatelessWidget {
  final AppController controller;

  const ActivityLapSummaryBar({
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
    final sourceFormat = activity.rawActivity.sourceFormat;
    final sourceColor = _colorForLapSource(controller.lapSource);
    final modalityLabel = s.workoutTargetLabel(activity.workoutTargetModality);
    final isMobile = Responsive.isMobile(context);
    final pct = (activity.analyzedFraction * 100.0).round();
    final includedCount = activity.includedLaps.length;
    final totalCount = activity.editableLaps.length;

    final metadataWrap = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        _pillBadge(
          key: const ValueKey('lap_source_badge'),
          label: activity.isFiltered
              ? s.lapSourceFilteredBadgeFor(
                  controller.lapSource,
                  includedCount,
                  totalCount,
                  format: sourceFormat,
                )
              : s.lapSourceBadgeFor(
                  controller.lapSource,
                  totalCount,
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
        if (activity.isPerLapMode &&
            activity.includedLapRunTypeCounts.isNotEmpty)
          _pillBadge(
            key: const ValueKey('lap_summary_per_lap_mix_pill'),
            label: s.perLapSummaryMixPill(activity.includedLapRunTypeCounts),
            color: LabTheme.primaryCyan,
            icon: Icons.layers,
          ),
        _pillBadge(
          key: const ValueKey('lap_summary_included_count'),
          label: s.lapSummaryIncludedCount(includedCount, totalCount),
          color: activity.isFiltered
              ? LabTheme.primaryCyan
              : LabTheme.textSecondary,
        ),
        Text(
          '${_fmtKm(activity.totalDistanceM)} / ${_fmtKm(activity.rawTotalDistanceM)} km • $pct%',
          key: const ValueKey('lap_summary_distance_pct'),
          style: const TextStyle(
            color: LabTheme.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          LapEditorService.formatClockDuration(activity.totalElapsedSec),
          key: const ValueKey('lap_summary_duration'),
          style: const TextStyle(
            color: LabTheme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );

    final actionButtons = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              minimumSize: Size(0, isMobile ? 38 : 34),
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              minimumSize: Size(0, isMobile ? 38 : 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ElevatedButton.icon(
          key: const ValueKey('open_lap_editor_modal_btn'),
          onPressed: () => showLapPhaseMapEditorModal(context, controller),
          icon: const Icon(Icons.tune, size: 15),
          label: Text(
            s.lapSummaryEditCta,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: LabTheme.primaryCyan,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            minimumSize: Size(0, isMobile ? 40 : 34),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );

    return Container(
      key: const ValueKey('activity_lap_summary_bar'),
      margin: const EdgeInsets.only(bottom: 16),
      padding: isMobile
          ? const EdgeInsets.fromLTRB(12, 10, 12, 10)
          : const EdgeInsets.fromLTRB(16, 11, 16, 11),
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
          LayoutBuilder(
            builder: (context, constraints) {
              final useCompact =
                  !Responsive.isDesktop(context) || constraints.maxWidth < 860.0;
              if (useCompact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    metadataWrap,
                    const SizedBox(height: 8),
                    actionButtons,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: metadataWrap),
                  const SizedBox(width: 12),
                  actionButtons,
                ],
              );
            },
          ),
          const SizedBox(height: 9),
          // Slim 12 px proportional visual phase strip
          SizedBox(
            key: const ValueKey('lap_summary_phase_strip'),
            height: 12,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: CustomPaint(
                painter: _CompactPhaseStripPainter(
                  laps: activity.editableLaps,
                  filterState: activity.filterState,
                  rawTotalDistanceM: math.max(1.0, activity.rawTotalDistanceM),
                ),
              ),
            ),
          ),
          if (controller.filterFeedbackReason != null &&
              controller.filterFeedbackReason != FilterGuardrailReason.none) ...[
            const SizedBox(height: 8),
            _buildGuardrailBanner(
              s: s,
              reason: controller.filterFeedbackReason!,
              onDismiss: controller.clearFilterFeedback,
            ),
          ],
          if (controller.showHeuristicSuggestionBanner) ...[
            const SizedBox(height: 10),
            _buildHeuristicSuggestionBanner(
              s: s,
              suggestion: prepared.heuristicSuggestion,
              isMobile: isMobile,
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: LabTheme.actionRedBg.withOpacity(0.28),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.actionRed.withOpacity(0.65)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 15,
            color: LabTheme.actionRed,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              s.filterGuardrailMessage(reason),
              style: const TextStyle(
                color: LabTheme.textPrimary,
                fontSize: 11,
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

  Widget _buildHeuristicSuggestionBanner({
    required AppStrings s,
    required HeuristicPhaseSuggestion suggestion,
    required bool isMobile,
  }) {
    final wuEnd = suggestion.suggestedWarmupEndDistanceM;
    final cdStart = suggestion.suggestedCooldownStartDistanceM;
    final wuSpan = suggestion.hasSuggestedWarmup && wuEnd != null
        ? '${s.lapPhaseWarmup}: 0.00–${_fmtKm(wuEnd)} km (${LapEditorService.formatClockDuration(suggestion.warmupActiveSec)})'
        : null;
    final cdSpan = suggestion.hasSuggestedCooldown && cdStart != null
        ? '${s.lapPhaseCooldown}: ${_fmtKm(cdStart)}–${_fmtKm(suggestion.rawTotalDistanceM)} km (${LapEditorService.formatClockDuration(suggestion.cooldownActiveSec)})'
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
        horizontal: isMobile ? 11 : 13,
        vertical: 9,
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
                        size: 17,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(child: infoColumn),
                  ],
                ),
                const SizedBox(height: 8),
                actionsWrap,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Icon(
                  Icons.auto_fix_high,
                  color: LabTheme.monitorAmber,
                  size: 17,
                ),
                const SizedBox(width: 9),
                Expanded(child: infoColumn),
                const SizedBox(width: 12),
                actionsWrap,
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

  static String _fmtKm(double meters) => (meters / 1000.0).toStringAsFixed(2);
}

class _CompactPhaseStripPainter extends CustomPainter {
  final List<EditableLap> laps;
  final LapFilterState filterState;
  final double rawTotalDistanceM;

  const _CompactPhaseStripPainter({
    required this.laps,
    required this.filterState,
    required this.rawTotalDistanceM,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 1 || h <= 1 || laps.isEmpty || rawTotalDistanceM <= 0) return;

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = LabTheme.background,
    );

    for (final lap in laps) {
      final x0 = (lap.startDistanceM / rawTotalDistanceM).clamp(0.0, 1.0) * w;
      final x1 = (lap.endDistanceM / rawTotalDistanceM).clamp(0.0, 1.0) * w;
      if (x1 - x0 <= 0.5) continue;

      final isExcluded = !filterState.isIncluded(lap);
      final baseColor = MapRoutePainting.phaseColor(lap.phase);
      final rect = Rect.fromLTRB(x0 + 0.5, 0, math.max(x0 + 1.0, x1 - 0.5), h);

      canvas.drawRect(
        rect,
        Paint()..color = baseColor.withOpacity(isExcluded ? 0.28 : 0.85),
      );

      if (isExcluded) {
        paintDiagonalHatch(
          canvas,
          rect,
          color: LabTheme.textMuted.withOpacity(0.38),
          spacing: 5.0,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CompactPhaseStripPainter oldDelegate) {
    return oldDelegate.laps != laps ||
        oldDelegate.filterState != filterState ||
        oldDelegate.rawTotalDistanceM != rawTotalDistanceM;
  }
}
