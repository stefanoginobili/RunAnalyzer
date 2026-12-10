import 'package:flutter/material.dart';

import '../../domain/models/detected_hardware.dart';
import '../../domain/models/editable_lap.dart';
import '../../domain/models/lap_filter_state.dart';
import '../../domain/models/raw_fit_activity.dart';
import '../../domain/services/lap_editor_service.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../theme/lab_theme.dart';

/// Opens the thumb-friendly full-run Lap & Phase Filter Editor bottom sheet.
Future<void> showEditLapsSheet(
  BuildContext context,
  AppController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFF141923),
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      side: BorderSide(
        color: LabTheme.primaryCyan.withOpacity(0.45),
        width: 1.2,
      ),
    ),
    builder: (ctx) => EditLapsSheet(controller: controller),
  );
}

class EditLapsSheet extends StatelessWidget {
  final AppController controller;

  const EditLapsSheet({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = AppStrings.of(controller.locale);
        final laps = controller.editableLaps;
        final prepared = controller.preparedActivity;
        final activity = controller.analyzedActivity;
        final hasFitLaps = prepared != null &&
            prepared.resolvedRawLaps.any((l) => l.rawDistanceM > 1e-6);
        final sourceColor = _colorForLapSource(controller.lapSource);
        final isFiltered = activity?.isFiltered ?? false;
        final feedbackReason = controller.filterFeedbackReason;

        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Drag Handle + Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: LabTheme.borderLight,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(
                            Icons.format_list_bulleted,
                            color: LabTheme.primaryCyan,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  s.mobileEditLapsTitle,
                                  style: const TextStyle(
                                    color: LabTheme.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Container(
                                  key: const ValueKey('edit_laps_source_badge'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: sourceColor.withOpacity(0.14),
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: sourceColor.withOpacity(0.5),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Text(
                                    isFiltered && activity != null
                                        ? s.lapSourceFilteredBadgeFor(
                                            controller.lapSource,
                                            activity.includedLaps.length,
                                            laps.length,
                                            format:
                                                activity.rawActivity.sourceFormat,
                                          )
                                        : s.lapSourceBadgeFor(
                                            controller.lapSource,
                                            laps.length,
                                            format: activity?.rawActivity
                                                    .sourceFormat ??
                                                ActivitySourceFormat.fit,
                                          ),
                                    style: TextStyle(
                                      color: sourceColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton.icon(
                            key: const ValueKey('edit_laps_close_btn'),
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.close,
                              size: 16,
                              color: LabTheme.primaryCyan,
                            ),
                            label: Text(
                              s.mobileSheetCloseBtn,
                              style: const TextStyle(
                                color: LabTheme.primaryCyan,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Quick Reset & Phase Filter Toolbar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (hasFitLaps)
                        _toolbarButton(
                          key: const ValueKey('edit_laps_fit_btn'),
                          label: s.lapSourceFitBtnFor(
                            activity?.rawActivity.sourceFormat ??
                                ActivitySourceFormat.fit,
                          ),
                          isSelected:
                              controller.lapSource == LapSource.fitOriginal,
                          onPressed: () => controller.resetToFitLaps(),
                        ),
                      _toolbarButton(
                        key: const ValueKey('edit_laps_auto1km_btn'),
                        label: s.lapSourceAuto1KmBtn,
                        isSelected: controller.lapSource == LapSource.auto1Km,
                        onPressed: () => controller.resetToAuto1Km(),
                      ),
                      if (controller.canSelectActiveOnly)
                        OutlinedButton.icon(
                          key: const ValueKey('edit_laps_active_only_btn'),
                          onPressed: () => controller.selectActiveOnly(),
                          icon: const Icon(Icons.bolt, size: 14),
                          label: Text(
                            s.phaseFilterActiveOnlyBtn,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: LabTheme.optimalGreen,
                            side: BorderSide(
                              color: LabTheme.optimalGreen.withOpacity(0.65),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            minimumSize: const Size(0, 34),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      if (isFiltered)
                        OutlinedButton.icon(
                          key: const ValueKey('edit_laps_all_laps_btn'),
                          onPressed: () => controller.selectAllLaps(),
                          icon: const Icon(Icons.select_all, size: 14),
                          label: Text(
                            s.phaseFilterAllLapsBtn,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: LabTheme.textPrimary,
                            side: const BorderSide(color: LabTheme.borderLight),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            minimumSize: const Size(0, 34),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                    ],
                  ),
                ),

                if (feedbackReason != null &&
                    feedbackReason != FilterGuardrailReason.none)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Container(
                      key: const ValueKey('edit_laps_guardrail_banner'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: LabTheme.actionRedBg.withOpacity(0.28),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: LabTheme.actionRed.withOpacity(0.65),
                        ),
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
                              s.filterGuardrailMessage(feedbackReason),
                              style: const TextStyle(
                                color: LabTheme.textPrimary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: controller.clearFilterFeedback,
                            child: const Icon(
                              Icons.close,
                              size: 15,
                              color: LabTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                const Divider(height: 1, color: LabTheme.border),

                // Scrollable Full-Run Lap Cards
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    itemCount: laps.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (ctx, index) {
                      final lap = laps[index];
                      return _buildLapCard(
                        lap: lap,
                        index: index,
                        laps: laps,
                        s: s,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLapCard({
    required EditableLap lap,
    required int index,
    required List<EditableLap> laps,
    required AppStrings s,
  }) {
    final bool isIncluded = controller.filterState.isIncluded(lap);
    final bool isExcluded = !isIncluded;
    final mid = (lap.startDistanceM + lap.endDistanceM) / 2.0;
    final canSplit = lap.distanceM >= (2.0 * LapEditorService.minLapDistanceM) &&
        const LapEditorService().canAddMarkerAt(laps, mid);
    final canMergeNext = index < laps.length - 1;

    final phaseOptions = <(LapPhase, String, Color)>[
      (LapPhase.warmup, s.lapPhaseWarmup, LabTheme.monitorAmber),
      (LapPhase.active, s.lapPhaseActive, LabTheme.optimalGreen),
      (LapPhase.rest, s.lapPhaseRest, LabTheme.accentIndigo),
      (LapPhase.cooldown, s.lapPhaseCooldown, LabTheme.accentPurple),
      (LapPhase.unknown, s.lapPhaseNeutral, LabTheme.textSecondary),
    ];

    return Container(
      key: ValueKey('edit_laps_card_${lap.lapIndex}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isExcluded
            ? LabTheme.cardSurface.withOpacity(0.55)
            : LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isExcluded
              ? LabTheme.border.withOpacity(0.6)
              : LabTheme.borderLight,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top row: Lap #, Distance Span, Length, Excluded Badge & Thumb-Friendly Include Switch (>= 44 px)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Lap ${lap.lapIndex}',
                      style: TextStyle(
                        color: isExcluded
                            ? LabTheme.textSecondary
                            : LabTheme.primaryCyan,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${_fmtKm(lap.startDistanceM)} – ${_fmtKm(lap.endDistanceM)} km',
                      style: const TextStyle(
                        color: LabTheme.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: LabTheme.background,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: LabTheme.border),
                      ),
                      child: Text(
                        '${_fmtKm(lap.distanceM)} km',
                        style: const TextStyle(
                          color: LabTheme.textPrimary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isExcluded)
                      Container(
                        key: ValueKey('edit_laps_excluded_badge_${lap.lapIndex}'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: LabTheme.border.withOpacity(0.35),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          s.lapExcludedBadge,
                          style: const TextStyle(
                            color: LabTheme.textMuted,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                child: Center(
                  child: Switch.adaptive(
                    key: ValueKey('edit_laps_include_switch_${lap.lapIndex}'),
                    value: isIncluded,
                    activeColor: LabTheme.optimalGreen,
                    onChanged: (next) => controller.toggleLapInclusion(
                      lap.lapIndex,
                      forceInclude: next,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 5-Phase Color-Coded Pill Selector
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (phase, label, color) in phaseOptions)
                _buildPhaseChip(
                  lapIndex: lap.lapIndex,
                  phase: phase,
                  label: label,
                  color: color,
                  isSelected: _isSamePhaseGroup(lap.phase, phase),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // Split at Midpoint & Merge with Next
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                key: ValueKey('edit_laps_split_${lap.lapIndex}'),
                onPressed: canSplit ? () => controller.splitLapAt(mid) : null,
                icon: const Icon(Icons.call_split, size: 15),
                label: Text(
                  s.mobileSplitLapBtn,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: LabTheme.primaryCyan,
                  disabledForegroundColor: LabTheme.textMuted.withOpacity(0.5),
                  side: BorderSide(
                    color: canSplit
                        ? LabTheme.primaryCyan.withOpacity(0.6)
                        : LabTheme.border.withOpacity(0.5),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              if (canMergeNext)
                OutlinedButton.icon(
                  key: ValueKey('edit_laps_merge_${lap.lapIndex}'),
                  onPressed: () => controller.removeLapBoundary(index),
                  icon: const Icon(Icons.merge_type, size: 15),
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.mobileMergeNextBtn,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(Icons.arrow_downward, size: 13),
                    ],
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: LabTheme.monitorAmber,
                    side: BorderSide(
                      color: LabTheme.monitorAmber.withOpacity(0.6),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhaseChip({
    required int lapIndex,
    required LapPhase phase,
    required String label,
    required Color color,
    required bool isSelected,
  }) {
    return InkWell(
      key: ValueKey('edit_laps_phase_${lapIndex}_${phase.name}'),
      onTap: () => controller.updateLapPhase(lapIndex, phase),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withOpacity(0.22)
              : LabTheme.background.withOpacity(0.65),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? color : LabTheme.border,
            width: isSelected ? 1.2 : 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : LabTheme.textSecondary,
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 4),
              Icon(Icons.check, size: 12, color: color),
            ],
          ],
        ),
      ),
    );
  }

  Widget _toolbarButton({
    required Key key,
    required String label,
    required bool isSelected,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton(
      key: key,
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        minimumSize: const Size(0, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        ),
      ),
    );
  }

  static bool _isSamePhaseGroup(LapPhase current, LapPhase candidate) {
    if (candidate == LapPhase.rest) {
      return current == LapPhase.rest || current == LapPhase.recovery;
    }
    if (candidate == LapPhase.unknown) {
      return current == LapPhase.unknown ||
          current == LapPhase.interval ||
          current == LapPhase.other;
    }
    return current == candidate;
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
