import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/models/editable_lap.dart';
import '../../../domain/models/lap_filter_state.dart';
import '../../../domain/services/lap_editor_map_service.dart';
import '../../../domain/services/lap_editor_service.dart';
import '../../../l10n/app_strings.dart';
import '../../../state/app_controller.dart';
import '../../common/responsive.dart';
import '../../common/slippy_tile_canvas.dart';
import '../../theme/lab_theme.dart';
import '../lap_editor_track.dart';
import 'full_run_editor_map_view.dart';
import 'lap_action_bottom_sheet.dart';
import 'lap_editor_draft_controller.dart';

/// Opens the dedicated, isolated-draft Lap, Phase & Map Editor modal (§14.1.2 & §14.5.2).
/// Returns `true` if changes were applied, `false`/`null` if cancelled.
Future<bool?> showLapPhaseMapEditorModal(
  BuildContext context,
  AppController controller, {
  int? initialSelectedLapIndex,
}) {
  if (controller.preparedActivity == null || controller.analyzedActivity == null) {
    return Future.value(null);
  }
  return showDialog<bool>(
    context: context,
    useRootNavigator: false,
    barrierDismissible: true,
    barrierColor: Colors.black.withOpacity(0.74),
    builder: (ctx) {
      final size = MediaQuery.sizeOf(ctx);
      final isDesktop =
          size.width >= Responsive.desktopBreakpoint && size.height >= 520.0;
      return Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: isDesktop
            ? const EdgeInsets.symmetric(horizontal: 24, vertical: 20)
            : EdgeInsets.zero,
        child: isDesktop
            ? ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 1180,
                  maxHeight: math.max(480.0, size.height * 0.90),
                ),
                child: LapPhaseMapEditorModal(
                  controller: controller,
                  initialSelectedLapIndex: initialSelectedLapIndex,
                ),
              )
            : SizedBox(
                width: size.width,
                height: size.height,
                child: SafeArea(
                  child: LapPhaseMapEditorModal(
                    controller: controller,
                    initialSelectedLapIndex: initialSelectedLapIndex,
                  ),
                ),
              ),
      );
    },
  );
}

/// Unified responsive modal editing local draft lap boundaries, phases,
/// exclusions, and precision lengths with a 60 FPS synchronized full-run GPS map.
class LapPhaseMapEditorModal extends StatefulWidget {
  final AppController controller;
  final LapEditorDraftController? externalDraft;
  final int? initialSelectedLapIndex;

  const LapPhaseMapEditorModal({
    super.key,
    required this.controller,
    this.externalDraft,
    this.initialSelectedLapIndex,
  });

  @override
  State<LapPhaseMapEditorModal> createState() => _LapPhaseMapEditorModalState();
}

class _LapPhaseMapEditorModalState extends State<LapPhaseMapEditorModal> {
  late final LapEditorDraftController _draft;
  late final bool _ownsDraft;
  final SlippyMapController _mapController = SlippyMapController();

  @override
  void initState() {
    super.initState();
    if (widget.externalDraft != null) {
      _draft = widget.externalDraft!;
      _ownsDraft = false;
    } else {
      _draft = LapEditorDraftController.fromAppController(
        widget.controller,
        initialSelectedLapIndex: widget.initialSelectedLapIndex,
      );
      _ownsDraft = true;
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    if (_ownsDraft) {
      _draft.dispose();
    }
    super.dispose();
  }

  void _handleCancel() {
    Navigator.of(context).maybePop(false);
  }

  void _handleApply() {
    final committed = _draft.commitToApp(widget.controller);
    if (committed) {
      Navigator.of(context).maybePop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(_draft.locale);

    return ListenableBuilder(
      listenable: _draft,
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final size = MediaQuery.sizeOf(context);
            final effectiveW = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : size.width;
            final effectiveH = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : size.height;
            final isDesktopWorkspace =
                effectiveW >= Responsive.desktopBreakpoint && effectiveH >= 520.0;
            final isShortLandscape = effectiveH < 520.0;

            return Material(
              key: const ValueKey('lap_phase_map_editor_modal'),
              color: const Color(0xFF0F172A),
              shape: RoundedRectangleBorder(
                borderRadius: isDesktopWorkspace
                    ? BorderRadius.circular(14)
                    : BorderRadius.zero,
                side: isDesktopWorkspace
                    ? BorderSide(
                        color: LabTheme.primaryCyan.withOpacity(0.45),
                        width: 1.2,
                      )
                    : BorderSide.none,
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildStickyHeader(
                    s: s,
                    isDesktopWorkspace: isDesktopWorkspace,
                    isShortLandscape: isShortLandscape,
                  ),
                  const Divider(height: 1, color: LabTheme.border),
                  Expanded(
                    child: isDesktopWorkspace
                        ? _buildDesktopBody()
                        : _buildCompactBody(
                            s: s,
                            isShortLandscape: isShortLandscape,
                          ),
                  ),
                  const Divider(height: 1, color: LabTheme.border),
                  _buildStickyFooter(s),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStickyHeader({
    required AppStrings s,
    required bool isDesktopWorkspace,
    required bool isShortLandscape,
  }) {
    final summaryText = s.lapModalDraftSummary(
      _draft.includedLapCount,
      _draft.draftLaps.length,
      _fmtKm(_draft.analyzedDistanceM),
      _fmtKm(_draft.rawTotalDistanceM),
    );

    return Container(
      padding: EdgeInsets.fromLTRB(
        isDesktopWorkspace ? 18 : 12,
        isShortLandscape ? 6 : 10,
        isDesktopWorkspace ? 12 : 8,
        isShortLandscape ? 6 : 10,
      ),
      color: LabTheme.cardSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.map_outlined,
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
                      s.lapModalTitle,
                      style: TextStyle(
                        color: LabTheme.textPrimary,
                        fontSize: isDesktopWorkspace ? 15 : 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (isDesktopWorkspace || !isShortLandscape)
                      Container(
                        key: const ValueKey('lap_modal_draft_summary_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: LabTheme.background,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: LabTheme.border),
                        ),
                        child: Text(
                          summaryText,
                          style: const TextStyle(
                            color: LabTheme.textSecondary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (_draft.isDirty)
                      Container(
                        key: const ValueKey('lap_modal_unsaved_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: LabTheme.monitorAmberBg.withOpacity(0.45),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: LabTheme.monitorAmber.withOpacity(0.8),
                            width: 0.9,
                          ),
                        ),
                        child: Text(
                          s.lapModalUnsavedBadge,
                          style: const TextStyle(
                            color: LabTheme.monitorAmber,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey('lap_modal_close_btn'),
                onPressed: _handleCancel,
                tooltip: s.lapModalCancelBtn,
                icon: const Icon(
                  Icons.close,
                  size: 19,
                  color: LabTheme.textSecondary,
                ),
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              ),
            ],
          ),
          if (isDesktopWorkspace) ...[
            const SizedBox(height: 8),
            _buildToolbarAndPhaseChips(s, isDesktopWorkspace: true),
            if (_draft.guardrailReason != null &&
                _draft.guardrailReason != FilterGuardrailReason.none) ...[
              const SizedBox(height: 8),
              _buildGuardrailBanner(s, _draft.guardrailReason!),
            ],
            if (_draft.infoBannerMessage != null) ...[
              const SizedBox(height: 8),
              _buildInfoBanner(
                s,
                _draft.infoBannerMessage!,
                isDesktopWorkspace: true,
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildDesktopBody() {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: FullRunEditorMapView(
              draft: _draft,
              mapController: _mapController,
            ),
          ),
          const SizedBox(height: 10),
          _buildTimeline(),
        ],
      ),
    );
  }

  Widget _buildCompactBody({
    required AppStrings s,
    required bool isShortLandscape,
  }) {
    final mapHeight = isShortLandscape ? 165.0 : 250.0;
    return SingleChildScrollView(
      key: const ValueKey('lap_modal_scroll_body'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildToolbarAndPhaseChips(s, isDesktopWorkspace: false),
          if (_draft.guardrailReason != null &&
              _draft.guardrailReason != FilterGuardrailReason.none) ...[
            const SizedBox(height: 8),
            _buildGuardrailBanner(s, _draft.guardrailReason!),
          ],
          if (_draft.infoBannerMessage != null) ...[
            const SizedBox(height: 8),
            _buildInfoBanner(
              s,
              _draft.infoBannerMessage!,
              isDesktopWorkspace: false,
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            height: mapHeight,
            child: FullRunEditorMapView(
              draft: _draft,
              mapController: _mapController,
            ),
          ),
          const SizedBox(height: 10),
          _buildTimeline(),
        ],
      ),
    );
  }

  Widget _buildTimeline() {
    return LapEditorTrack(
      locale: _draft.locale,
      prepared: _draft.prepared,
      rawTotalDist: _draft.rawTotalDistanceM,
      laps: _draft.draftLaps,
      filterState: _draft.draftFilterState,
      selectedLapIndex: _draft.selectedLapIndex,
      cursorDistanceM: _draft.cursorDistanceM,
      lapEffectiveRunTypes: _draft.effectiveLapRunTypes,
      manualRunTypeLapIndices: _draft.manualRunTypeLapIndices,
      showPerLapCodes: _draft.showPerLapLabelsOnRibbon,
      ensureElevationRevision: _draft.elevationEnsureRevision,
      onMoveLapBoundary: _draft.moveLapBoundary,
      onTimelineTap: _handleTimelineTap,
    );
  }

  void _handleTimelineTap(double distanceM, int? hitMarkerIndex) {
    final laps = _draft.draftLaps;
    if (hitMarkerIndex != null &&
        hitMarkerIndex >= 0 &&
        hitMarkerIndex + 1 < laps.length) {
      final leftLap = laps[hitMarkerIndex];
      final rightLap = laps[hitMarkerIndex + 1];
      final focusBounds = LapEditorMapService.boundsForLaps(
        _draft.mapSnapshot,
        {leftLap.lapIndex, rightLap.lapIndex},
      );
      if (focusBounds != null) {
        _mapController.requestFitBounds(focusBounds);
      }
      _draft.setCursorDistance(leftLap.endDistanceM);
      return;
    }

    final tappedLap = _draft.findLapAtDistance(distanceM);
    if (tappedLap != null) {
      _draft.selectLap(tappedLap.lapIndex);
      final focusBounds = LapEditorMapService.boundsForLaps(
        _draft.mapSnapshot,
        {tappedLap.lapIndex},
      );
      if (focusBounds != null) {
        _mapController.requestFitBounds(focusBounds);
      }
    }

    showLapActionBottomSheet(
      context,
      draft: _draft,
      clickedDistanceM: distanceM,
      onStepLap: (lap) {
        final focusBounds = LapEditorMapService.boundsForLaps(
          _draft.mapSnapshot,
          {lap.lapIndex},
        );
        if (focusBounds != null) {
          _mapController.requestFitBounds(focusBounds);
        }
      },
    );
  }

  Widget _buildToolbarAndPhaseChips(
    AppStrings s, {
    required bool isDesktopWorkspace,
  }) {
    final summaries = _draft.phaseSummaries;
    final isSinglePhase = summaries.length == 1;

    final chips = Wrap(
      key: const ValueKey('phase_filter_chips_bar'),
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final summary in summaries)
          _buildPhaseChip(
            s: s,
            summary: summary,
            isSinglePhase: isSinglePhase,
          ),
      ],
    );

    final isSingleUnstructured = _draft.isAlreadySingleUnstructuredLap;
    final hasElev = _draft.hasValidElevationStream;

    final lapGenerators = Wrap(
      key: const ValueKey('lap_modal_generators_bar'),
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '${s.lapModalLapsSectionLabel}:',
          style: const TextStyle(
            color: LabTheme.textMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (_draft.hasFitLaps)
          _resetButton(
            key: const ValueKey('lap_modal_fit_btn'),
            label: s.lapSourceFitBtnFor(_draft.sourceFormat),
            isSelected: _draft.draftSource == LapSource.fitOriginal,
            onPressed: _draft.resetToFitLaps,
          ),
        _resetButton(
          key: const ValueKey('lap_modal_auto1km_btn'),
          label: s.lapSourceAuto1KmBtn,
          isSelected: _draft.draftSource == LapSource.auto1Km,
          onPressed: _draft.resetToAuto1Km,
        ),
        Tooltip(
          message: isSingleUnstructured
              ? s.lapEditorAlreadySingleLapTooltip
              : s.lapEditorClearAllTooltip,
          child: OutlinedButton.icon(
            key: const ValueKey('lap_modal_clear_all_btn'),
            onPressed: isSingleUnstructured ? null : _draft.clearToSingleLap,
            icon: const Icon(Icons.layers_clear_outlined, size: 13),
            label: Text(
              s.lapEditorClearAllBtn,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: LabTheme.textSecondary,
              disabledForegroundColor: LabTheme.textMuted.withOpacity(0.45),
              side: BorderSide(
                color: isSingleUnstructured
                    ? LabTheme.border
                    : LabTheme.borderLight,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        Opacity(
          opacity: hasElev ? 1.0 : 0.42,
          child: Tooltip(
            message: hasElev
                ? s.lapEditorAutoGradeTooltip
                : s.lapEditorAutoGradeNoElevationTooltip,
            child: OutlinedButton.icon(
              key: const ValueKey('lap_modal_auto_grade_btn'),
              onPressed: hasElev
                  ? () => _draft.autoSplitByTerrainGrade()
                  : null,
              icon: const Icon(Icons.terrain_outlined, size: 13),
              label: Text(
                s.lapEditorAutoGradeBtn,
                style:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFF59E0B),
                disabledForegroundColor: LabTheme.textMuted,
                side: BorderSide(
                  color: hasElev
                      ? const Color(0xFFF59E0B).withOpacity(0.65)
                      : LabTheme.border,
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
        ),
        if (_draft.canSelectActiveOnly)
          OutlinedButton.icon(
            key: const ValueKey('lap_modal_active_only_btn'),
            onPressed: _draft.selectActiveOnly,
            icon: const Icon(Icons.bolt, size: 13),
            label: Text(
              s.phaseFilterActiveOnlyBtn,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: LabTheme.optimalGreen,
              side: BorderSide(color: LabTheme.optimalGreen.withOpacity(0.65)),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        if (_draft.isFiltered)
          OutlinedButton.icon(
            key: const ValueKey('lap_modal_all_laps_btn'),
            onPressed: _draft.selectAllLaps,
            icon: const Icon(Icons.select_all, size: 13),
            label: Text(
              s.phaseFilterAllLapsBtn,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: LabTheme.textPrimary,
              side: const BorderSide(color: LabTheme.borderLight),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        if (_draft.hasAnyManualRunTypeOverride)
          OutlinedButton.icon(
            key: const ValueKey('lap_modal_reset_run_types_btn'),
            onPressed: _draft.resetAllLapRunTypesToAuto,
            icon: const Icon(Icons.auto_fix_high, size: 13),
            label: Text(
              s.lapEditorResetRunTypesBtn,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: LabTheme.monitorAmber,
              side: BorderSide(color: LabTheme.monitorAmber.withOpacity(0.65)),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        chips,
        SizedBox(height: isDesktopWorkspace ? 6 : 8),
        lapGenerators,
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
        onTap: () => _draft.togglePhaseFilter(summary.group),
        borderRadius: BorderRadius.circular(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32.0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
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
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: active ? color : color.withOpacity(0.45),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    '$label ($countText$zeroActiveSuffix)',
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(
                      color: active ? Colors.white : LabTheme.textMuted,
                      fontSize: 10.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (isSinglePhase) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.lock_outline, size: 11, color: color),
                ] else if (summary.isPartiallyIncluded) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.remove, size: 12, color: color),
                ] else if (summary.isAllIncluded) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.check, size: 12, color: color),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _resetButton({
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
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        minimumSize: const Size(0, 32),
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

  Widget _buildGuardrailBanner(AppStrings s, FilterGuardrailReason reason) {
    return Container(
      key: const ValueKey('lap_modal_guardrail_banner'),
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
            onTap: _draft.clearGuardrail,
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

  Widget _buildInfoBanner(
    AppStrings s,
    String message, {
    required bool isDesktopWorkspace,
  }) {
    final showSelector = _draft.showGradeGranularityControls;
    final closeBtn = InkWell(
      key: const ValueKey('lap_modal_info_banner_close_btn'),
      onTap: _draft.clearInfoBanner,
      borderRadius: BorderRadius.circular(12),
      child: const Padding(
        padding: EdgeInsets.all(2),
        child: Icon(
          Icons.close,
          size: 15,
          color: LabTheme.textSecondary,
        ),
      ),
    );

    final selector = showSelector ? _buildGranularitySelector(s) : null;

    return Container(
      key: const ValueKey('lap_modal_info_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: LabTheme.primaryCyan.withOpacity(0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.primaryCyan.withOpacity(0.55)),
      ),
      child: isDesktopWorkspace || selector == null
          ? Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 15,
                  color: LabTheme.primaryCyan,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    message,
                    style: const TextStyle(
                      color: LabTheme.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (selector != null) ...[
                  const SizedBox(width: 10),
                  selector,
                  const SizedBox(width: 8),
                ],
                closeBtn,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 15,
                      color: LabTheme.primaryCyan,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        message,
                        style: const TextStyle(
                          color: LabTheme.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    closeBtn,
                  ],
                ),
                const SizedBox(height: 6),
                selector,
              ],
            ),
    );
  }

  Widget _buildGranularitySelector(AppStrings s) {
    final active = _draft.activeGradeGranularity;
    return Wrap(
      key: const ValueKey('lap_modal_grade_granularity_selector'),
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final g in GradeSplitGranularity.values)
          _buildGranularityPill(s, g, isActive: active == g),
      ],
    );
  }

  Widget _buildGranularityPill(
    AppStrings s,
    GradeSplitGranularity granularity, {
    required bool isActive,
  }) {
    const accent = Color(0xFFFBBF24);
    return Tooltip(
      message: s.gradeGranularityHint(granularity),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('grade_granularity_btn_${granularity.name}'),
          onTap: () => _draft.autoSplitByTerrainGrade(granularity: granularity),
          borderRadius: BorderRadius.circular(6),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32.0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: isActive
                    ? accent.withOpacity(0.22)
                    : LabTheme.background.withOpacity(0.70),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isActive ? accent.withOpacity(0.85) : LabTheme.border,
                  width: isActive ? 1.1 : 0.85,
                ),
              ),
              child: Center(
                widthFactor: 1.0,
                child: Text(
                  s.gradeGranularityLabel(granularity),
                  style: TextStyle(
                    color: isActive ? accent : LabTheme.textSecondary,
                    fontSize: 10.5,
                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStickyFooter(AppStrings s) {
    final bool canApply = _draft.canApply;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: LabTheme.cardSurface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!canApply) ...[
            Text(
              s.lapModalApplyGuardrail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: LabTheme.actionRed,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton(
                key: const ValueKey('lap_modal_cancel_btn'),
                onPressed: _handleCancel,
                style: OutlinedButton.styleFrom(
                  foregroundColor: LabTheme.textSecondary,
                  side: const BorderSide(color: LabTheme.borderLight),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  minimumSize: const Size(0, 38),
                ),
                child: Text(
                  s.lapModalCancelBtn,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ElevatedButton.icon(
                key: const ValueKey('lap_modal_apply_btn'),
                onPressed: canApply ? _handleApply : null,
                icon: const Icon(Icons.check, size: 16),
                label: Text(
                  s.lapModalApplyBtn,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: LabTheme.primaryCyan,
                  foregroundColor: Colors.black,
                  disabledBackgroundColor: LabTheme.border,
                  disabledForegroundColor: LabTheme.textMuted,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  minimumSize: const Size(0, 38),
                ),
              ),
            ],
          ),
        ],
      ),
    );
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
        return LabTheme.primaryCyan;
    }
  }

  static String _fmtKm(double meters) => (meters / 1000.0).toStringAsFixed(2);
}
