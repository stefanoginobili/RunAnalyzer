import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/models/editable_lap.dart';
import '../../../domain/models/lap_filter_state.dart';
import '../../../domain/models/raw_fit_activity.dart';
import '../../../domain/models/session_run_type.dart';
import '../../../domain/services/lap_editor_service.dart';
import '../../../l10n/app_strings.dart';
import '../../common/map_route_painting.dart';
import '../../common/terrain_slope_badge.dart';
import '../../theme/lab_theme.dart';
import 'lap_editor_draft_controller.dart';

/// Opens the unified centered dark-lab Bottom Sheet for editing a tapped lap
/// inside `LapPhaseMapEditorModal` (v1.9.3 / §14.7).
Future<void> showLapActionBottomSheet(
  BuildContext context, {
  required LapEditorDraftController draft,
  required double clickedDistanceM,
  void Function(EditableLap lap)? onStepLap,
}) {
  final laps = draft.draftLaps;
  final tappedLap = draft.findLapAtDistance(clickedDistanceM);
  final targetLapIndex =
      tappedLap?.lapIndex ?? (laps.isNotEmpty ? laps.first.lapIndex : 1);
  draft.selectLap(targetLapIndex);
  draft.setCursorDistance(clickedDistanceM);

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: false,
    useSafeArea: true,
    barrierColor: Colors.black.withOpacity(0.42),
    backgroundColor: const Color(0xFF141923),
    clipBehavior: Clip.antiAlias,
    constraints: const BoxConstraints(maxWidth: 620),
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      side: BorderSide(
        color: LabTheme.primaryCyan.withOpacity(0.45),
        width: 1.2,
      ),
    ),
    builder: (ctx) {
      final viewportH = MediaQuery.sizeOf(ctx).height;
      final maxSheetHeight =
          viewportH >= 700.0 ? viewportH * 0.84 : viewportH * 0.90;
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxSheetHeight),
          child: LapActionBottomSheet(
            draft: draft,
            clickedDistanceM: clickedDistanceM,
            initialLapIndex: targetLapIndex,
            onStepLap: onStepLap,
          ),
        ),
      );
    },
  );
}

/// Unified, immediately-synced dark-lab Lap Bottom Sheet providing:
/// Include/Exclude switch, 5-Phase pills, Per-Lap Run Type selector,
/// Precision Length inputs & steppers, and Split/Merge controls.
class LapActionBottomSheet extends StatefulWidget {
  final LapEditorDraftController draft;
  final double clickedDistanceM;
  final int initialLapIndex;
  final void Function(EditableLap lap)? onStepLap;

  const LapActionBottomSheet({
    super.key,
    required this.draft,
    required this.clickedDistanceM,
    required this.initialLapIndex,
    this.onStepLap,
  });

  @override
  State<LapActionBottomSheet> createState() => _LapActionBottomSheetState();
}

class _LapActionBottomSheetState extends State<LapActionBottomSheet> {
  final TextEditingController _durationCtrl = TextEditingController();
  final TextEditingController _distanceCtrl = TextEditingController();
  final FocusNode _durationFocus = FocusNode();
  final FocusNode _distanceFocus = FocusNode();

  late int _currentLapIndex;
  int _syncedRevision = -1;
  int? _syncedTargetLapIndex;

  @override
  void initState() {
    super.initState();
    _currentLapIndex = widget.initialLapIndex;
    widget.draft.addListener(_onDraftChanged);
    _durationFocus.addListener(_onDurationFocusChanged);
    _distanceFocus.addListener(_onDistanceFocusChanged);
    _syncFieldsFromDraft(force: true);
  }

  @override
  void didUpdateWidget(covariant LapActionBottomSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.draft != widget.draft) {
      oldWidget.draft.removeListener(_onDraftChanged);
      widget.draft.addListener(_onDraftChanged);
    }
    if (oldWidget.initialLapIndex != widget.initialLapIndex) {
      _currentLapIndex = widget.initialLapIndex;
    }
    _syncFieldsFromDraft(force: true);
  }

  @override
  void dispose() {
    widget.draft.removeListener(_onDraftChanged);
    _durationFocus.removeListener(_onDurationFocusChanged);
    _distanceFocus.removeListener(_onDistanceFocusChanged);
    _durationFocus.dispose();
    _distanceFocus.dispose();
    _durationCtrl.dispose();
    _distanceCtrl.dispose();
    super.dispose();
  }

  int _resolveTargetLapIndex() {
    final laps = widget.draft.draftLaps;
    if (laps.isEmpty) return 1;
    for (final l in laps) {
      if (l.lapIndex == _currentLapIndex) return l.lapIndex;
    }
    return laps.first.lapIndex;
  }

  void _stepToLap(int delta) {
    final laps = widget.draft.draftLaps;
    if (laps.length < 2) return;
    final currentIdx = _resolveTargetLapIndex();
    final pos = laps.indexWhere((l) => l.lapIndex == currentIdx);
    if (pos == -1) return;
    final nextPos = (pos + delta).clamp(0, laps.length - 1);
    if (nextPos == pos) return;
    final targetLap = laps[nextPos];
    setState(() {
      _currentLapIndex = targetLap.lapIndex;
    });
    widget.draft.selectLap(targetLap.lapIndex);
    widget.draft.setCursorDistance(
      0.5 * (targetLap.startDistanceM + targetLap.endDistanceM),
    );
    widget.onStepLap?.call(targetLap);
    _syncFieldsFromDraft(force: true);
  }

  void _onDraftChanged() {
    if (!mounted) return;
    _syncFieldsFromDraft();
  }

  void _syncFieldsFromDraft({bool force = false}) {
    final targetIdx = _resolveTargetLapIndex();
    final rev = widget.draft.draftRevision;
    if (!force &&
        targetIdx == _syncedTargetLapIndex &&
        rev == _syncedRevision) {
      return;
    }
    _syncedTargetLapIndex = targetIdx;
    _syncedRevision = rev;

    final bounds = widget.draft.boundsForLap(targetIdx);
    if (bounds == null) {
      _durationCtrl.text = '';
      _distanceCtrl.text = '';
      return;
    }
    if (force || !_durationFocus.hasFocus) {
      _durationCtrl.text =
          LapEditorService.formatClockDuration(bounds.currentDurationSec);
    }
    if (force || !_distanceFocus.hasFocus) {
      _distanceCtrl.text = (bounds.currentDistanceM / 1000.0).toStringAsFixed(2);
    }
  }

  void _onDurationFocusChanged() {
    if (!_durationFocus.hasFocus) {
      _submitDuration(_durationCtrl.text);
    }
  }

  void _onDistanceFocusChanged() {
    if (!_distanceFocus.hasFocus) {
      _submitDistance(_distanceCtrl.text);
    }
  }

  void _submitDuration(String raw) {
    final targetIdx = _resolveTargetLapIndex();
    widget.draft.selectLap(targetIdx);
    final bounds = widget.draft.boundsForLap(targetIdx);
    if (bounds == null || !bounds.canEditLength) {
      _syncFieldsFromDraft(force: true);
      return;
    }
    final parsed = LapEditorService.parseDurationSec(raw);
    if (parsed == null) {
      _durationCtrl.text =
          LapEditorService.formatClockDuration(bounds.currentDurationSec);
      return;
    }
    widget.draft.setSelectedLapDurationSec(parsed);
    _syncFieldsFromDraft(force: true);
  }

  void _submitDistance(String raw) {
    final targetIdx = _resolveTargetLapIndex();
    widget.draft.selectLap(targetIdx);
    final bounds = widget.draft.boundsForLap(targetIdx);
    if (bounds == null || !bounds.canEditLength) {
      _syncFieldsFromDraft(force: true);
      return;
    }
    final parsedM = LapEditorService.parseDistanceKmToMeters(raw);
    if (parsedM == null) {
      _distanceCtrl.text = (bounds.currentDistanceM / 1000.0).toStringAsFixed(2);
      return;
    }
    widget.draft.setSelectedLapDistanceM(parsedM);
    _syncFieldsFromDraft(force: true);
  }

  void _stepDuration(double deltaSec) {
    final targetIdx = _resolveTargetLapIndex();
    widget.draft.selectLap(targetIdx);
    final bounds = widget.draft.boundsForLap(targetIdx);
    if (bounds == null || !bounds.canEditLength) return;
    final target = math.max(1.0, bounds.currentDurationSec + deltaSec);
    widget.draft.setSelectedLapDurationSec(
      target,
      stepperDeltaSign: deltaSec > 0 ? 1 : -1,
    );
    _syncFieldsFromDraft(force: true);
  }

  void _stepDistance(double deltaM) {
    final targetIdx = _resolveTargetLapIndex();
    widget.draft.selectLap(targetIdx);
    final bounds = widget.draft.boundsForLap(targetIdx);
    if (bounds == null || !bounds.canEditLength) return;
    final targetM = (bounds.currentDistanceM + deltaM)
        .clamp(bounds.minDistanceM, bounds.maxDistanceM)
        .toDouble();
    widget.draft.setSelectedLapDistanceM(targetM);
    _syncFieldsFromDraft(force: true);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.draft,
      builder: (context, _) {
        final draft = widget.draft;
        final s = AppStrings.of(draft.locale);
        final laps = draft.draftLaps;
        if (laps.isEmpty) {
          return const SizedBox.shrink();
        }

        final guardrail = draft.guardrailReason;

        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
                child: _buildGrabHandleRow(context, s),
              ),
              const Divider(height: 1, color: LabTheme.border),
              Flexible(
                child: SingleChildScrollView(
                  key: const ValueKey('lap_action_bottom_sheet'),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (guardrail != null &&
                          guardrail != FilterGuardrailReason.none) ...[
                        _buildGuardrailBanner(s, guardrail),
                        const SizedBox(height: 10),
                      ],
                      _buildLapBody(context, s, draft),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGrabHandleRow(BuildContext context, AppStrings s) {
    return Row(
      children: [
        const Expanded(child: SizedBox.shrink()),
        Container(
          width: 38,
          height: 4,
          decoration: BoxDecoration(
            color: LabTheme.borderLight,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const ValueKey('lap_action_sheet_close_btn'),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLapBody(
    BuildContext context,
    AppStrings s,
    LapEditorDraftController draft,
  ) {
    final laps = draft.draftLaps;
    final targetIdx = _resolveTargetLapIndex();
    final lapPos = math.max(
      0,
      laps.indexWhere((l) => l.lapIndex == targetIdx),
    );
    final lap = laps[lapPos];
    final bounds = draft.boundsForLap(lap.lapIndex);
    final isIncluded = draft.draftFilterState.isIncluded(lap);
    final durStr = _lapClockDuration(draft, lap);
    final phaseColor = MapRoutePainting.phaseColor(lap.phase);
    final phaseLabel = s.lapPhaseLabel(lap.phase) ?? s.lapPhaseNeutral;

    final bool canSplitAtClick = widget.clickedDistanceM >=
            lap.startDistanceM + LapEditorService.minLapDistanceM - 1e-6 &&
        widget.clickedDistanceM <=
            lap.endDistanceM - LapEditorService.minLapDistanceM + 1e-6 &&
        const LapEditorService().canAddMarkerAt(laps, widget.clickedDistanceM);
    final double mid = (lap.startDistanceM + lap.endDistanceM) / 2.0;
    final bool canSplitMid =
        lap.distanceM >= (2.0 * LapEditorService.minLapDistanceM) &&
            const LapEditorService().canAddMarkerAt(laps, mid);
    final double? splitTarget = canSplitAtClick
        ? widget.clickedDistanceM
        : (canSplitMid ? mid : null);
    final String splitLabel;
    if (canSplitAtClick) {
      splitLabel = s.lapSheetSplitAtBtn(_fmtKm(widget.clickedDistanceM));
    } else if (canSplitMid) {
      splitLabel = s.lapSheetSplitMidpointBtn;
    } else {
      splitLabel = s.lapSheetSplitTooShortHint;
    }

    final bool canMergePrev = lapPos > 0;
    final bool canMergeNext = lapPos < laps.length - 1;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Identity Header: Lap N + phase + length + ◀ Prev / Next ▶ stepper
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Lap ${lap.lapIndex}',
                    key: const ValueKey('lap_action_sheet_title'),
                    style: const TextStyle(
                      color: LabTheme.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: phaseColor.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: phaseColor.withOpacity(0.75)),
                    ),
                    child: Text(
                      phaseLabel,
                      style: TextStyle(
                        color: phaseColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (draft.terrainCategoryFor(lap.lapIndex) != null)
                    TerrainSlopeBadge(
                      key: const ValueKey('lap_sheet_terrain_badge'),
                      category: draft.terrainCategoryFor(lap.lapIndex)!,
                      locale: draft.locale,
                      avgGradePercent: draft.avgGradePercentFor(lap.lapIndex),
                      compact: true,
                    ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: LabTheme.background,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: LabTheme.border),
                    ),
                    child: Text(
                      '$durStr • ${_fmtKm(lap.distanceM)} km',
                      style: const TextStyle(
                        color: LabTheme.primaryCyan,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${_fmtKm(lap.startDistanceM)}–${_fmtKm(lap.endDistanceM)} km',
                    style: const TextStyle(
                      color: LabTheme.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _buildLapStepper(
              lapPos: lapPos,
              totalLaps: laps.length,
              canPrev: lapPos > 0,
              canNext: lapPos < laps.length - 1,
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Include / Exclude Switch Card
        _buildIncludeSwitchRow(
          s: s,
          draft: draft,
          lap: lap,
          isIncluded: isIncluded,
        ),
        const SizedBox(height: 8),

        // 5-Phase Pill Selector
        Text(
          s.lapSheetPhaseSectionLabel,
          style: const TextStyle(
            color: LabTheme.textMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        _buildPhaseSelectorWrap(s: s, draft: draft, lap: lap),
        const SizedBox(height: 8),

        // Always-Visible Per-Lap Run Type Selector (§16.1 & PRD §17.1)
        _buildPerLapRunTypeSection(s: s, draft: draft, lap: lap),
        const SizedBox(height: 8),

        // Precision Single-Lap Length Card
        if (bounds != null)
          _buildPrecisionEditorCard(
            s: s,
            draft: draft,
            targetLap: lap,
            bounds: bounds,
          ),
        const SizedBox(height: 10),

        // Centered Balanced 2-Line Merge-Prev / Split / Merge-Next Action Bar
        Center(
          child: IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (canMergePrev) ...[
                  Flexible(
                    child: OutlinedButton(
                      key: const ValueKey('lap_sheet_merge_prev_btn'),
                      onPressed: () {
                        draft.removeLapBoundary(lapPos - 1);
                        Navigator.of(context).pop();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: LabTheme.monitorAmber,
                        side: BorderSide(
                          color: LabTheme.monitorAmber.withOpacity(0.65),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.merge_type, size: 15),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              s.lapSheetMergeWithPrevBtn(
                                laps[lapPos - 1].lapIndex,
                              ),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                height: 1.22,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: OutlinedButton(
                    key: const ValueKey('lap_sheet_split_btn'),
                    onPressed: splitTarget != null
                        ? () {
                            draft.splitLapAt(splitTarget);
                            Navigator.of(context).pop();
                          }
                        : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: LabTheme.primaryCyan,
                      disabledForegroundColor:
                          LabTheme.textMuted.withOpacity(0.55),
                      side: BorderSide(
                        color: splitTarget != null
                            ? LabTheme.primaryCyan.withOpacity(0.65)
                            : LabTheme.border,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.call_split, size: 15),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            splitLabel,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              height: 1.22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (canMergeNext) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: OutlinedButton(
                      key: const ValueKey('lap_sheet_merge_next_btn'),
                      onPressed: () {
                        draft.removeLapBoundary(lapPos);
                        Navigator.of(context).pop();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: LabTheme.monitorAmber,
                        side: BorderSide(
                          color: LabTheme.monitorAmber.withOpacity(0.65),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.merge_type, size: 15),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              s.lapSheetMergeWithNextBtn(
                                lap.lapIndex,
                                laps[lapPos + 1].lapIndex,
                              ),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                height: 1.22,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildIncludeSwitchRow({
    required AppStrings s,
    required LapEditorDraftController draft,
    required EditableLap lap,
    required bool isIncluded,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isIncluded
              ? LabTheme.optimalGreen.withOpacity(0.45)
              : LabTheme.border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isIncluded
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            size: 16,
            color: isIncluded ? LabTheme.optimalGreen : LabTheme.textMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  s.lapSheetIncludeInAnalysisLabel,
                  style: const TextStyle(
                    color: LabTheme.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (!isIncluded)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: LabTheme.border.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      s.lapExcludedBadge,
                      style: const TextStyle(
                        color: LabTheme.textMuted,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Center(
              child: Switch.adaptive(
                key: ValueKey('lap_sheet_include_switch_${lap.lapIndex}'),
                value: isIncluded,
                activeColor: LabTheme.optimalGreen,
                onChanged: (next) => draft.toggleLapInclusion(
                  lap.lapIndex,
                  forceInclude: next,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhaseSelectorWrap({
    required AppStrings s,
    required LapEditorDraftController draft,
    required EditableLap lap,
  }) {
    final options = <(LapPhase, String, Color)>[
      (LapPhase.warmup, s.lapPhaseWarmup, LabTheme.monitorAmber),
      (LapPhase.active, s.lapPhaseActive, LabTheme.optimalGreen),
      (LapPhase.rest, s.lapPhaseRest, LabTheme.accentIndigo),
      (LapPhase.cooldown, s.lapPhaseCooldown, LabTheme.accentPurple),
      (LapPhase.unknown, s.lapPhaseNeutral, LabTheme.textSecondary),
    ];

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (phase, label, color) in options)
          _buildPhaseChip(
            draft: draft,
            lapIndex: lap.lapIndex,
            phase: phase,
            label: label,
            color: color,
            isSelected: _isSamePhaseGroup(lap.phase, phase),
          ),
      ],
    );
  }

  Widget _buildLapStepper({
    required int lapPos,
    required int totalLaps,
    required bool canPrev,
    required bool canNext,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            key: const ValueKey('lap_sheet_prev_lap_btn'),
            onTap: canPrev ? () => _stepToLap(-1) : null,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
              child: Icon(
                Icons.chevron_left,
                size: 16,
                color: canPrev
                    ? LabTheme.primaryCyan
                    : LabTheme.textMuted.withOpacity(0.4),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '${lapPos + 1} / $totalLaps',
              key: const ValueKey('lap_sheet_lap_counter'),
              style: const TextStyle(
                color: LabTheme.textPrimary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          InkWell(
            key: const ValueKey('lap_sheet_next_lap_btn'),
            onTap: canNext ? () => _stepToLap(1) : null,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
              child: Icon(
                Icons.chevron_right,
                size: 16,
                color: canNext
                    ? LabTheme.primaryCyan
                    : LabTheme.textMuted.withOpacity(0.4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerLapRunTypeSection({
    required AppStrings s,
    required LapEditorDraftController draft,
    required EditableLap lap,
  }) {
    final autoRt = draft.autoDetectedRunTypeFor(lap.lapIndex);
    final effectiveRt = lap.manualRunType ?? autoRt;
    final isManual = lap.manualRunType != null;
    final det = draft.lapDetectionFor(lap.lapIndex);
    final telemetryHint = det != null
        ? s.lapEditorRunTypeTelemetryContext(
            det.avgGapPaceSecPerKm,
            det.avgHeartRateBpm,
            det.activeSampleCount,
          )
        : '';

    final accentColor =
        isManual ? LabTheme.monitorAmber : LabTheme.optimalGreen;
    final bgColor = isManual
        ? LabTheme.monitorAmberBg.withOpacity(0.22)
        : LabTheme.optimalGreenBg.withOpacity(0.22);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              s.lapEditorRunTypeLabel,
              style: const TextStyle(
                color: LabTheme.textMuted,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (telemetryHint.isNotEmpty) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  telemetryHint,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: LabTheme.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: accentColor.withOpacity(0.65), width: 1),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<SessionRunType>(
              key: const ValueKey('lap_sheet_run_type_dropdown'),
              value: effectiveRt,
              isExpanded: true,
              isDense: true,
              dropdownColor: LabTheme.cardSurfaceLight,
              icon: Icon(
                Icons.arrow_drop_down,
                color: accentColor,
                size: 20,
              ),
              selectedItemBuilder: (context) {
                return SessionRunType.values.map((rt) {
                  return Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: accentColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          rt.label(draft.locale),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: accentColor.withOpacity(0.55),
                            width: 0.7,
                          ),
                        ),
                        child: Text(
                          isManual
                              ? s.runTypeManualBadge
                              : s.runTypeAutoBadge,
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList();
              },
              items: SessionRunType.values.map((rt) {
                final isAutoItem = rt == autoRt;
                final itemColor = isAutoItem
                    ? LabTheme.optimalGreen
                    : LabTheme.monitorAmber;
                return DropdownMenuItem<SessionRunType>(
                  key: ValueKey('lap_sheet_run_type_option_${rt.id}'),
                  value: rt,
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: itemColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          rt.label(draft.locale),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: itemColor,
                            fontWeight: isAutoItem
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      if (isAutoItem) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: LabTheme.optimalGreenBg.withOpacity(0.35),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: LabTheme.optimalGreen.withOpacity(0.55),
                              width: 0.7,
                            ),
                          ),
                          child: Text(
                            s.runTypeAutoBadge,
                            style: const TextStyle(
                              color: LabTheme.optimalGreen,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
              onChanged: (selected) {
                if (selected != null) {
                  draft.updateLapRunType(lap.lapIndex, selected);
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 4),
        if (draft.initialRunTypeMode == RunTypeMode.singleSession)
          Text(
            s.lapEditorRunTypeAutoSwitchHint,
            key: const ValueKey('lap_sheet_per_lap_auto_switch_hint'),
            style: const TextStyle(
              color: LabTheme.primaryCyan,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          )
        else
          Text(
            s.lapEditorRunTypeAutoHint,
            key: const ValueKey('lap_sheet_per_lap_auto_hint'),
            style: const TextStyle(
              color: LabTheme.textMuted,
              fontSize: 10,
            ),
          ),
      ],
    );
  }

  Widget _buildPrecisionEditorCard({
    required AppStrings s,
    required LapEditorDraftController draft,
    required EditableLap targetLap,
    required LapLengthBounds bounds,
  }) {
    final laps = draft.draftLaps;
    final bool canEdit = bounds.canEditLength;
    final bool canShrinkDist =
        canEdit && bounds.currentDistanceM > bounds.minDistanceM + 0.1;
    final bool canGrowDist =
        canEdit && bounds.currentDistanceM < bounds.maxDistanceM - 0.1;
    final bool canShrinkDur = canEdit &&
        bounds.currentDistanceM > bounds.minDistanceM + 0.1 &&
        bounds.currentDurationSec > bounds.minDurationSec + 0.05;
    final bool canGrowDur = canEdit &&
        bounds.currentDistanceM < bounds.maxDistanceM - 0.1 &&
        bounds.currentDurationSec < bounds.maxDurationSec - 0.05;
    final bool atMinFloor = canEdit &&
        (bounds.currentDistanceM <= bounds.minDistanceM + 0.1 ||
            bounds.currentDistanceM >= bounds.maxDistanceM - 0.1);

    // Adjacent pair summary when N >= 2 so both neighboring laps' live lengths remain clear.
    String? adjacentPairText;
    if (canEdit &&
        bounds.markerIndex >= 0 &&
        bounds.markerIndex + 1 < laps.length) {
      final left = laps[bounds.markerIndex];
      final right = laps[bounds.markerIndex + 1];
      adjacentPairText = s.lapDragAdjacentPrimary(
        left.lapIndex,
        _lapClockDuration(draft, left),
        _fmtKm(left.distanceM),
        right.lapIndex,
        _lapClockDuration(draft, right),
        _fmtKm(right.distanceM),
      );
    }

    return Container(
      key: const ValueKey('lap_precision_editor_card'),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LabTheme.primaryCyan.withOpacity(0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.lapModalPrecisionEditorTitle(targetLap.lapIndex),
            style: const TextStyle(
              color: LabTheme.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            canEdit ? s.lapEditLocalShiftHint : s.lapEditSingleLapHint,
            key: canEdit
                ? const ValueKey('lap_edit_local_shift_hint')
                : const ValueKey('lap_edit_single_lap_hint'),
            style: TextStyle(
              color: canEdit ? LabTheme.textSecondary : LabTheme.monitorAmber,
              fontSize: 10.5,
              fontWeight: canEdit ? FontWeight.w500 : FontWeight.w600,
            ),
          ),
          if (adjacentPairText != null) ...[
            const SizedBox(height: 5),
            Container(
              key: const ValueKey('lap_sheet_adjacent_summary'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: LabTheme.background,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: atMinFloor
                      ? LabTheme.monitorAmber.withOpacity(0.75)
                      : LabTheme.border,
                ),
              ),
              child: Text(
                adjacentPairText,
                style: TextStyle(
                  color: atMinFloor
                      ? LabTheme.monitorAmber
                      : LabTheme.primaryCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 9),

          // Duration Input + ±1s / ±5s Steppers
          _buildPrecisionControlRow(
            label: s.lapEditDurationLabel,
            fieldKey: const ValueKey('lap_edit_duration_field'),
            controller: _durationCtrl,
            focusNode: _durationFocus,
            enabled: canEdit,
            onSubmitted: _submitDuration,
            steppers: [
              _StepperSpec(
                key: const ValueKey('lap_edit_dur_minus_5'),
                label: '-5s',
                enabled: canShrinkDur,
                onTap: () => _stepDuration(-5.0),
              ),
              _StepperSpec(
                key: const ValueKey('lap_edit_dur_minus_1'),
                label: '-1s',
                enabled: canShrinkDur,
                onTap: () => _stepDuration(-1.0),
              ),
              _StepperSpec(
                key: const ValueKey('lap_edit_dur_plus_1'),
                label: '+1s',
                enabled: canGrowDur,
                onTap: () => _stepDuration(1.0),
              ),
              _StepperSpec(
                key: const ValueKey('lap_edit_dur_plus_5'),
                label: '+5s',
                enabled: canGrowDur,
                onTap: () => _stepDuration(5.0),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Distance (km) Input + ±0.01 / ±0.05 km Steppers
          _buildPrecisionControlRow(
            label: s.lapEditDistanceLabel,
            fieldKey: const ValueKey('lap_edit_distance_field'),
            controller: _distanceCtrl,
            focusNode: _distanceFocus,
            enabled: canEdit,
            onSubmitted: _submitDistance,
            steppers: [
              _StepperSpec(
                key: const ValueKey('lap_edit_dist_minus_50'),
                label: '-0.05',
                enabled: canShrinkDist,
                onTap: () => _stepDistance(-50.0),
              ),
              _StepperSpec(
                key: const ValueKey('lap_edit_dist_minus_10'),
                label: '-0.01',
                enabled: canShrinkDist,
                onTap: () => _stepDistance(-10.0),
              ),
              _StepperSpec(
                key: const ValueKey('lap_edit_dist_plus_10'),
                label: '+0.01',
                enabled: canGrowDist,
                onTap: () => _stepDistance(10.0),
              ),
              _StepperSpec(
                key: const ValueKey('lap_edit_dist_plus_50'),
                label: '+0.05',
                enabled: canGrowDist,
                onTap: () => _stepDistance(50.0),
              ),
            ],
          ),

          if (atMinFloor) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 13,
                  color: LabTheme.monitorAmber,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    s.lapEditMinDistanceGuard,
                    style: const TextStyle(
                      color: LabTheme.monitorAmber,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPrecisionControlRow({
    required String label,
    required Key fieldKey,
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool enabled,
    required void Function(String) onSubmitted,
    required List<_StepperSpec> steppers,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: LabTheme.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              width: 92,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: LabTheme.background,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: !enabled
                      ? LabTheme.border.withOpacity(0.5)
                      : (focusNode.hasFocus
                          ? LabTheme.primaryCyan
                          : LabTheme.borderLight),
                  width: focusNode.hasFocus ? 1.3 : 1.0,
                ),
              ),
              child: TextField(
                key: fieldKey,
                controller: controller,
                focusNode: focusNode,
                enabled: enabled,
                maxLines: 1,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.done,
                onSubmitted: onSubmitted,
                style: TextStyle(
                  color: enabled ? LabTheme.textPrimary : LabTheme.textMuted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
                decoration: const InputDecoration(
                  isCollapsed: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 8),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                ),
              ),
            ),
            for (final sp in steppers)
              SizedBox(
                height: 30,
                child: OutlinedButton(
                  key: sp.key,
                  onPressed: sp.enabled ? sp.onTap : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: LabTheme.primaryCyan,
                    disabledForegroundColor:
                        LabTheme.textMuted.withOpacity(0.45),
                    side: BorderSide(
                      color: sp.enabled
                          ? LabTheme.borderLight
                          : LabTheme.border.withOpacity(0.4),
                    ),
                    backgroundColor: LabTheme.background,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: Text(
                    sp.label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildGuardrailBanner(AppStrings s, FilterGuardrailReason reason) {
    return Container(
      key: const ValueKey('lap_action_sheet_guardrail_banner'),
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
            onTap: widget.draft.clearGuardrail,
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

  Widget _buildPhaseChip({
    required LapEditorDraftController draft,
    required int lapIndex,
    required LapPhase phase,
    required String label,
    required Color color,
    required bool isSelected,
  }) {
    return InkWell(
      key: ValueKey('lap_sheet_phase_${lapIndex}_${phase.name}'),
      onTap: () => draft.updateLapPhase(lapIndex, phase),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withOpacity(0.22)
              : LabTheme.background.withOpacity(0.65),
          borderRadius: BorderRadius.circular(14),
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
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 4),
              Icon(Icons.check, size: 11, color: color),
            ],
          ],
        ),
      ),
    );
  }

  static String _lapClockDuration(
    LapEditorDraftController draft,
    EditableLap lap,
  ) {
    final tStart =
        draft.prepared.interpolateElapsedSecAtDistance(lap.startDistanceM);
    final tEnd =
        draft.prepared.interpolateElapsedSecAtDistance(lap.endDistanceM);
    return LapEditorService.formatClockDuration(math.max(0.0, tEnd - tStart));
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

  static String _fmtKm(double meters) => (meters / 1000.0).toStringAsFixed(2);
}

class _StepperSpec {
  final Key key;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _StepperSpec({
    required this.key,
    required this.label,
    required this.enabled,
    required this.onTap,
  });
}
