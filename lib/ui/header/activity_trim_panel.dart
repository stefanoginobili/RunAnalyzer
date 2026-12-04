import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/activity_trim.dart';
import '../../domain/models/editable_lap.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../theme/lab_theme.dart';
import 'lap_editor_track.dart';

class ActivityTrimPanel extends StatefulWidget {
  final AppController controller;

  const ActivityTrimPanel({
    super.key,
    required this.controller,
  });

  @override
  State<ActivityTrimPanel> createState() => _ActivityTrimPanelState();
}

class _ActivityTrimPanelState extends State<ActivityTrimPanel> {
  RangeValues? _dragValues;
  PreparedRawActivity? _lastPrepared;
  int _lastRevision = -1;

  @override
  void didUpdateWidget(covariant ActivityTrimPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller.preparedActivity != _lastPrepared ||
        widget.controller.analysisRevision != _lastRevision) {
      _lastPrepared = widget.controller.preparedActivity;
      _lastRevision = widget.controller.analysisRevision;
      _dragValues = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final prepared = controller.preparedActivity;
    final activeRange = controller.activeTrimRange;
    final det = controller.trimDetection;

    if (prepared == null || activeRange == null || det == null) {
      return const SizedBox.shrink();
    }

    _lastPrepared = prepared;
    _lastRevision = controller.analysisRevision;

    final s = AppStrings.of(controller.locale);
    final rawTotalDist = math.max(1.0, activeRange.rawTotalDistanceM);
    final minGap = math.min(200.0, activeRange.rawTotalDistanceM);

    final RangeValues sliderValues = _dragValues ??
        RangeValues(
          activeRange.startDistanceM.clamp(0.0, rawTotalDist),
          activeRange.endDistanceM.clamp(0.0, rawTotalDist),
        );

    final ActivityTrimRange previewRange = _dragValues != null
        ? controller.activityAnalyzer.trimDetector.projectRangeFromDistance(
            fullCleaned: prepared.fullCleanedRecords,
            startDistanceM: sliderValues.start,
            endDistanceM: sliderValues.end,
          )
        : activeRange;

    final modeColor = _colorForTrimMode(controller.trimMode);
    final sourceColor = _colorForLapSource(controller.lapSource);
    final modalityLabel = s.workoutTargetLabel(det.workoutTargetModality);
    final bool canApplyPhaseTrim = controller.canApplyPhaseTrim;
    final bool hasFitLaps =
        det.resolvedRawLaps.any((l) => l.rawDistanceM > 1e-6);

    return Container(
      key: const ValueKey('activity_trim_panel'),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: LabTheme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: previewRange.isTrimmed
              ? LabTheme.primaryCyan.withOpacity(0.45)
              : LabTheme.border,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header strip (always visible)
          InkWell(
            onTap: () => controller.toggleTrimPanelExpanded(),
            borderRadius: BorderRadius.vertical(
              top: const Radius.circular(12),
              bottom: Radius.circular(controller.isTrimPanelExpanded ? 0 : 12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.content_cut,
                    size: 16,
                    color: LabTheme.primaryCyan,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Text(
                          s.trimLapEditorTitle,
                          style: const TextStyle(
                            color: LabTheme.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        _pillBadge(
                          key: const ValueKey('lap_source_badge'),
                          label: s.lapSourceBadge(
                            controller.lapSource,
                            controller.editableLaps.length,
                          ),
                          color: sourceColor,
                        ),
                        _pillBadge(
                          label: s.trimModeLabel(controller.trimMode),
                          color: modeColor,
                        ),
                        if (det.workoutName != null &&
                            det.workoutName!.isNotEmpty)
                          _pillBadge(
                            label: det.workoutName!,
                            color: LabTheme.accentIndigo,
                            icon: Icons.fitness_center,
                          ),
                        if (modalityLabel != null)
                          _pillBadge(
                            label: modalityLabel,
                            color: LabTheme.optimalGreen,
                          ),
                        if (!controller.isTrimPanelExpanded)
                          _pillBadge(
                            label: s.trimCoreSummaryChip(
                              _fmtKm(previewRange.trimmedDistanceM),
                              _fmtKm(previewRange.rawTotalDistanceM),
                              (previewRange.coreFraction * 100).round(),
                            ),
                            color: LabTheme.textSecondary,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      // Lap Source Reset Control Group (FIT Laps | Auto 1 km)
                      if (hasFitLaps)
                        _buildSourceResetButton(
                          buttonKey: const ValueKey('lap_source_fit_btn'),
                          label: s.lapSourceFitBtn,
                          isSelected:
                              controller.lapSource == LapSource.fitOriginal,
                          onPressed: () {
                            setState(() => _dragValues = null);
                            controller.resetLapsToFit();
                          },
                        ),
                      _buildSourceResetButton(
                        buttonKey: const ValueKey('lap_source_auto1km_btn'),
                        label: s.lapSourceAuto1KmBtn,
                        isSelected: controller.lapSource == LapSource.auto1Km,
                        onPressed: () {
                          setState(() => _dragValues = null);
                          controller.resetLapsToAuto1Km();
                        },
                      ),
                      if (canApplyPhaseTrim)
                        OutlinedButton.icon(
                          key: const ValueKey('apply_phase_trim_btn'),
                          onPressed: () {
                            setState(() => _dragValues = null);
                            controller.applyPhaseTrim();
                          },
                          icon: const Icon(Icons.auto_fix_high, size: 14),
                          label: Text(
                            s.lapApplyPhaseTrimBtn,
                            style: const TextStyle(fontSize: 11),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: LabTheme.primaryCyan,
                            side: BorderSide(
                              color: LabTheme.primaryCyan.withOpacity(0.6),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      if (activeRange.isTrimmed)
                        OutlinedButton.icon(
                          key: const ValueKey('view_full_activity_btn'),
                          onPressed: () {
                            setState(() => _dragValues = null);
                            controller.resetTrimToFull();
                          },
                          icon: const Icon(Icons.unfold_more, size: 14),
                          label: Text(
                            s.trimResetFullBtn,
                            style: const TextStyle(fontSize: 11),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: LabTheme.textPrimary,
                            side: const BorderSide(color: LabTheme.borderLight),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      IconButton(
                        key: const ValueKey('trim_panel_toggle_btn'),
                        onPressed: () => controller.toggleTrimPanelExpanded(),
                        icon: Icon(
                          controller.isTrimPanelExpanded
                              ? Icons.expand_less
                              : Icons.expand_more,
                          color: LabTheme.textSecondary,
                          size: 20,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Collapsible Body
          if (controller.isTrimPanelExpanded) ...[
            const Divider(height: 1, color: LabTheme.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Inline Dismissible Heuristic Suggestion Banner
                  if (controller.trimMode == TrimMode.suggestedHeuristic &&
                      !controller.isTrimSuggestionDismissed &&
                      det.heuristicRange != null) ...[
                    _buildHeuristicSuggestionBanner(
                      s: s,
                      det: det,
                      suggestion: det.heuristicRange!,
                      controller: controller,
                    ),
                    const SizedBox(height: 12),
                  ],

                  // 2. Dual-Lane Interactive Trim & Lap Editor Track
                  LapEditorTrack(
                    controller: controller,
                    prepared: prepared,
                    previewRange: previewRange,
                    sliderValues: sliderValues,
                    rawTotalDist: rawTotalDist,
                    minGap: minGap,
                    onSliderChanged: (next) {
                      final clamped = _clampSliderValues(
                        next,
                        sliderValues,
                        rawTotalDist,
                        minGap,
                      );
                      setState(() => _dragValues = clamped);
                    },
                    onSliderChangeEnd: (finalVals) {
                      final clamped = _clampSliderValues(
                        finalVals,
                        sliderValues,
                        rawTotalDist,
                        minGap,
                      );
                      setState(() => _dragValues = null);
                      controller.setManualTrimRange(clamped.start, clamped.end);
                    },
                  ),

                  const SizedBox(height: 10),

                  // 3. Live 3-Part Numeric Readout Bar
                  _buildNumericReadoutBar(s: s, previewRange: previewRange),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  RangeValues _clampSliderValues(
    RangeValues next,
    RangeValues prev,
    double rawTotalDist,
    double minGap,
  ) {
    double start = next.start.clamp(0.0, rawTotalDist);
    double end = next.end.clamp(0.0, rawTotalDist);
    if (end - start < minGap) {
      if ((start - prev.start).abs() > (end - prev.end).abs()) {
        start = (end - minGap).clamp(0.0, rawTotalDist);
      } else {
        end = (start + minGap).clamp(0.0, rawTotalDist);
      }
    }
    return RangeValues(start, end);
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
        foregroundColor: isSelected ? LabTheme.primaryCyan : LabTheme.textSecondary,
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

  Widget _buildHeuristicSuggestionBanner({
    required AppStrings s,
    required TrimDetectionResult det,
    required ActivityTrimRange suggestion,
    required AppController controller,
  }) {
    final wuSpan = det.hasHeuristicWarmup
        ? '${s.trimLapPhaseWarmup}: 0.00–${_fmtKm(suggestion.startDistanceM)} km (${_fmtDuration(suggestion.startElapsedSec)})'
        : null;
    final cdSpan = det.hasHeuristicCooldown
        ? '${s.trimLapPhaseCooldown}: ${_fmtKm(suggestion.endDistanceM)}–${_fmtKm(suggestion.rawTotalDistanceM)} km (${_fmtDuration(suggestion.excludedEndElapsedSec)})'
        : null;
    final spansSummary = [if (wuSpan != null) wuSpan, if (cdSpan != null) cdSpan].join('  •  ');
    final primaryReason = det.startReason != TrimReason.none
        ? det.startReason
        : det.endReason;

    return Container(
      key: const ValueKey('heuristic_suggestion_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: LabTheme.monitorAmberBg.withOpacity(0.18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LabTheme.monitorAmber.withOpacity(0.55)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(Icons.auto_fix_high, color: LabTheme.monitorAmber, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      s.trimSuggestionBannerTitle,
                      style: const TextStyle(
                        color: LabTheme.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    _pillBadge(
                      label: s.trimConfidenceLabel(det.confidence),
                      color: det.confidence == TrimConfidence.high
                          ? LabTheme.optimalGreen
                          : (det.confidence == TrimConfidence.medium
                              ? LabTheme.monitorAmber
                              : LabTheme.textSecondary),
                    ),
                    _pillBadge(
                      label: s.trimReasonLabel(primaryReason),
                      color: LabTheme.primaryCyan,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  det.antiFatigueGuardTriggered && !det.hasHeuristicCooldown
                      ? '$spansSummary  •  ${s.trimAntiFatigueNote}'
                      : spansSummary,
                  style: const TextStyle(
                    color: LabTheme.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Wrap(
            spacing: 8,
            children: [
              ElevatedButton(
                key: const ValueKey('apply_suggested_trim_btn'),
                onPressed: () {
                  setState(() => _dragValues = null);
                  controller.applySuggestedTrim();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: LabTheme.monitorAmber,
                  foregroundColor: Colors.black,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  s.trimSuggestionApplyBtn,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
              TextButton(
                key: const ValueKey('dismiss_suggested_trim_btn'),
                onPressed: () {
                  setState(() => _dragValues = null);
                  controller.dismissTrimSuggestion();
                },
                style: TextButton.styleFrom(
                  foregroundColor: LabTheme.textSecondary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  s.trimSuggestionDismissBtn,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNumericReadoutBar({
    required AppStrings s,
    required ActivityTrimRange previewRange,
  }) {
    final pct = (previewRange.coreFraction * 100.0).round();
    final startKm = _fmtKm(previewRange.startDistanceM);
    final endKm = _fmtKm(previewRange.endDistanceM);
    final totalKm = _fmtKm(previewRange.rawTotalDistanceM);
    final coreKm = _fmtKm(previewRange.trimmedDistanceM);
    final excludedEndKm = _fmtKm(previewRange.excludedEndDistanceM);

    return Row(
      children: [
        Expanded(
          child: _readoutTile(
            label: s.trimStartLabel,
            primary: '0.00 -> $startKm km',
            secondary: previewRange.excludedStartDistanceM > 1.0
                ? '-$startKm km  (${_fmtDuration(previewRange.startElapsedSec)})'
                : '00:00',
            color: previewRange.excludedStartDistanceM > 1.0
                ? LabTheme.monitorAmber
                : LabTheme.textSecondary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: _readoutTile(
            label: s.trimCoreWindowLabel,
            primary: '$coreKm / $totalKm km ($pct%)',
            secondary:
                '${_fmtDuration(previewRange.trimmedElapsedSec)}  •  $startKm – $endKm km',
            color: LabTheme.primaryCyan,
            highlight: true,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _readoutTile(
            label: s.trimEndLabel,
            primary: '$endKm -> $totalKm km',
            secondary: previewRange.excludedEndDistanceM > 1.0
                ? '-$excludedEndKm km  (${_fmtDuration(previewRange.excludedEndElapsedSec)})'
                : '00:00',
            color: previewRange.excludedEndDistanceM > 1.0
                ? LabTheme.accentPurple
                : LabTheme.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _readoutTile({
    required String label,
    required String primary,
    required String secondary,
    required Color color,
    bool highlight = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: highlight
            ? LabTheme.primaryCyan.withOpacity(0.08)
            : LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: highlight ? LabTheme.primaryCyan.withOpacity(0.45) : LabTheme.border,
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
          ),
          Text(
            secondary,
            style: const TextStyle(
              color: LabTheme.textSecondary,
              fontSize: 10.5,
            ),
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
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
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

  static Color _colorForTrimMode(TrimMode mode) {
    switch (mode) {
      case TrimMode.autoExplicitFit:
        return LabTheme.primaryCyan;
      case TrimMode.suggestedHeuristic:
        return LabTheme.monitorAmber;
      case TrimMode.appliedHeuristic:
        return LabTheme.optimalGreen;
      case TrimMode.manual:
        return LabTheme.accentIndigo;
      case TrimMode.untrimmed:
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
