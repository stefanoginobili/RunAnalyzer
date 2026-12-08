import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show BrowserContextMenu;

import '../../domain/models/editable_lap.dart';
import '../../domain/models/heuristic_phase_detection.dart';
import '../../domain/models/lap_filter_state.dart';
import '../../domain/models/raw_fit_activity.dart';
import '../../domain/services/lap_editor_service.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/discontinuity_painter.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';

class LapEditorTrack extends StatefulWidget {
  final AppController controller;
  final PreparedRawActivity prepared;
  final double rawTotalDist;

  const LapEditorTrack({
    super.key,
    required this.controller,
    required this.prepared,
    required this.rawTotalDist,
  });

  @override
  State<LapEditorTrack> createState() => _LapEditorTrackState();
}

class _LapEditorTrackState extends State<LapEditorTrack> {
  static const double _kTrackHorizontalInset = 14.0;
  static const double _kPinHitRadiusPx = 11.0;

  int? _pendingDragMarkerIndex;
  int? _draggingMarkerIndex;
  double? _draggingMarkerDistanceM;
  int? _hoveredMarkerIndex;
  bool _webContextMenuDisabled = false;

  void _disableWebContextMenu() {
    if (kIsWeb && !_webContextMenuDisabled) {
      _webContextMenuDisabled = true;
      BrowserContextMenu.disableContextMenu().catchError((_) {});
    }
  }

  void _enableWebContextMenu() {
    if (kIsWeb && _webContextMenuDisabled) {
      _webContextMenuDisabled = false;
      BrowserContextMenu.enableContextMenu().catchError((_) {});
    }
  }

  @override
  void didUpdateWidget(covariant LapEditorTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.prepared != oldWidget.prepared) {
      _pendingDragMarkerIndex = null;
      _draggingMarkerIndex = null;
      _draggingMarkerDistanceM = null;
      _hoveredMarkerIndex = null;
    } else if (_draggingMarkerIndex != null &&
        _draggingMarkerIndex! >= widget.controller.editableLaps.length - 1) {
      _draggingMarkerIndex = null;
      _draggingMarkerDistanceM = null;
    }
  }

  @override
  void dispose() {
    _enableWebContextMenu();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final s = AppStrings.of(controller.locale);
    final isMobile = Responsive.isMobile(context);
    final useTouch = Responsive.useTouchSheets(context);
    final double topLaneHeight = isMobile ? 44.0 : 32.0;
    final double pinHitRadius = useTouch ? 22.0 : _kPinHitRadiusPx;
    final baseLaps = controller.editableLaps;
    final filterState = controller.filterState;
    final previewLaps = (_draggingMarkerIndex != null &&
            _draggingMarkerDistanceM != null)
        ? const LapEditorService().moveMarkerTo(
            baseLaps,
            _draggingMarkerIndex!,
            _draggingMarkerDistanceM!,
          )
        : baseLaps;

    final bool hasPhases = previewLaps.any((l) =>
        l.phase == LapPhase.warmup ||
        l.phase == LapPhase.active ||
        l.phase == LapPhase.rest ||
        l.phase == LapPhase.recovery ||
        l.phase == LapPhase.cooldown);

    return MouseRegion(
      onEnter: (_) => _disableWebContextMenu(),
      onExit: (_) => _enableWebContextMenu(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            key: const ValueKey('lap_editor_2lane_track'),
            decoration: BoxDecoration(
              color: LabTheme.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: LabTheme.border),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final innerWidth = math.max(
                  1.0,
                  constraints.maxWidth - (2.0 * _kTrackHorizontalInset),
                );
                final dragIdx = _draggingMarkerIndex;
                final dragDist = _draggingMarkerDistanceM;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Top Lane (44 px mobile / 32 px desktop): Phase Ribbon + Draggable Pins + In-Place Dimmed/Hatched Exclusions
                    SizedBox(
                      height: topLaneHeight,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: MouseRegion(
                              cursor: (_draggingMarkerIndex != null ||
                                      _hoveredMarkerIndex != null)
                                  ? SystemMouseCursors.resizeLeftRight
                                  : SystemMouseCursors.basic,
                              onHover: (e) {
                                if (_draggingMarkerIndex != null) return;
                                final hit = _findHitMarkerIndex(
                                  e.localPosition.dx,
                                  baseLaps,
                                  innerWidth,
                                  widget.rawTotalDist,
                                  hitRadius: pinHitRadius,
                                );
                                if (hit != _hoveredMarkerIndex) {
                                  setState(() => _hoveredMarkerIndex = hit);
                                }
                              },
                              onExit: (_) {
                                if (_hoveredMarkerIndex != null) {
                                  setState(() => _hoveredMarkerIndex = null);
                                }
                              },
                              child: GestureDetector(
                                key: const ValueKey('lap_editor_top_lane'),
                                behavior: HitTestBehavior.opaque,
                                onHorizontalDragDown: (d) {
                                  _pendingDragMarkerIndex = _findHitMarkerIndex(
                                    d.localPosition.dx,
                                    baseLaps,
                                    innerWidth,
                                    widget.rawTotalDist,
                                    hitRadius: pinHitRadius,
                                  );
                                },
                                onHorizontalDragStart: (d) {
                                  final hit = _pendingDragMarkerIndex ??
                                      _findHitMarkerIndex(
                                        d.localPosition.dx,
                                        baseLaps,
                                        innerWidth,
                                        widget.rawTotalDist,
                                        hitRadius: pinHitRadius,
                                      );
                                  _pendingDragMarkerIndex = null;
                                  if (hit != null &&
                                      hit >= 0 &&
                                      hit < baseLaps.length - 1) {
                                    setState(() {
                                      _draggingMarkerIndex = hit;
                                      _draggingMarkerDistanceM =
                                          baseLaps[hit].endDistanceM;
                                    });
                                  }
                                },
                                onHorizontalDragUpdate: (d) {
                                  final mIdx = _draggingMarkerIndex;
                                  if (mIdx == null ||
                                      mIdx < 0 ||
                                      mIdx >= baseLaps.length - 1) {
                                    return;
                                  }
                                  final rawDist = _dxToDistance(
                                    d.localPosition.dx,
                                    innerWidth,
                                    widget.rawTotalDist,
                                  );
                                  final left = baseLaps[mIdx];
                                  final right = baseLaps[mIdx + 1];
                                  final minD = left.startDistanceM +
                                      LapEditorService.minLapDistanceM;
                                  final maxD = right.endDistanceM -
                                      LapEditorService.minLapDistanceM;
                                  final clamped = (minD <= maxD)
                                      ? rawDist.clamp(minD, maxD).toDouble()
                                      : left.endDistanceM;
                                  setState(() {
                                    _draggingMarkerDistanceM = clamped;
                                  });
                                },
                                onHorizontalDragEnd: (_) {
                                  _pendingDragMarkerIndex = null;
                                  final mIdx = _draggingMarkerIndex;
                                  final dist = _draggingMarkerDistanceM;
                                  setState(() {
                                    _draggingMarkerIndex = null;
                                    _draggingMarkerDistanceM = null;
                                  });
                                  if (mIdx != null && dist != null) {
                                    controller.moveLapBoundary(mIdx, dist);
                                  }
                                },
                                onHorizontalDragCancel: () {
                                  _pendingDragMarkerIndex = null;
                                  setState(() {
                                    _draggingMarkerIndex = null;
                                    _draggingMarkerDistanceM = null;
                                  });
                                },
                                onSecondaryTapDown: (d) => _openContextMenu(
                                  context: context,
                                  details: d,
                                  laps: baseLaps,
                                  filterState: filterState,
                                  innerWidth: innerWidth,
                                  hitRadius: pinHitRadius,
                                ),
                                onTapUp: useTouch
                                    ? (d) {
                                        if (_draggingMarkerIndex == null) {
                                          _openTouchActionSheet(
                                            context: context,
                                            localDx: d.localPosition.dx,
                                            laps: baseLaps,
                                            filterState: filterState,
                                            innerWidth: innerWidth,
                                            hitRadius: 12.0,
                                          );
                                        }
                                      }
                                    : null,
                                onLongPressStart: useTouch
                                    ? (d) => _openTouchActionSheet(
                                          context: context,
                                          localDx: d.localPosition.dx,
                                          laps: baseLaps,
                                          filterState: filterState,
                                          innerWidth: innerWidth,
                                          hitRadius: 12.0,
                                        )
                                    : null,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: _kTrackHorizontalInset,
                                    vertical: 3,
                                  ),
                                  child: RepaintBoundary(
                                    child: CustomPaint(
                                      painter: _TopLapRibbonPainter(
                                        laps: previewLaps,
                                        filterState: filterState,
                                        rawTotalDistanceM: widget.rawTotalDist,
                                        highlightedMarkerIndex:
                                            dragIdx ?? _hoveredMarkerIndex,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (dragIdx != null &&
                              dragDist != null &&
                              dragIdx + 1 < baseLaps.length)
                            () {
                              final leftLap = baseLaps[dragIdx];
                              final rightLap = baseLaps[dragIdx + 1];
                              final boundarySec = widget.prepared
                                  .interpolateElapsedSecAtDistance(dragDist);
                              final leftStartSec = widget.prepared
                                  .interpolateElapsedSecAtDistance(
                                leftLap.startDistanceM,
                              );
                              final rightEndSec = widget.prepared
                                  .interpolateElapsedSecAtDistance(
                                rightLap.endDistanceM,
                              );
                              final leftDurSec =
                                  math.max(0.0, boundarySec - leftStartSec);
                              final rightDurSec =
                                  math.max(0.0, rightEndSec - boundarySec);
                              return _buildPinDragTooltip(
                                label: s.lapDragTooltip(
                                  leftLap.lapIndex,
                                  rightLap.lapIndex,
                                  _fmtKm(dragDist),
                                  LapEditorService.formatClockDuration(
                                    boundarySec,
                                  ),
                                  LapEditorService.formatClockDuration(
                                    leftDurSec,
                                  ),
                                  LapEditorService.formatClockDuration(
                                    rightDurSec,
                                  ),
                                ),
                                centerDx: _distanceToDx(
                                  dragDist,
                                  innerWidth,
                                  widget.rawTotalDist,
                                ),
                                maxWidth: constraints.maxWidth,
                              );
                            }(),
                        ],
                      ),
                    ),

                    const Divider(height: 1, color: LabTheme.border),

                    // 2. Middle Lane (72 px): Full-Run GAP+HR Sparkline + Boundary Drop-Lines + Dimmed/Hatched Exclusion Shading
                    SizedBox(
                      height: 72,
                      child: GestureDetector(
                        key: const ValueKey('lap_editor_middle_band'),
                        behavior: HitTestBehavior.opaque,
                        onSecondaryTapDown: (d) => _openContextMenu(
                          context: context,
                          details: d,
                          laps: baseLaps,
                          filterState: filterState,
                          innerWidth: innerWidth,
                          hitRadius: pinHitRadius,
                        ),
                        onTapUp: useTouch
                            ? (d) => _openTouchActionSheet(
                                  context: context,
                                  localDx: d.localPosition.dx,
                                  laps: baseLaps,
                                  filterState: filterState,
                                  innerWidth: innerWidth,
                                  hitRadius: 8.0,
                                )
                            : null,
                        onLongPressStart: useTouch
                            ? (d) => _openTouchActionSheet(
                                  context: context,
                                  localDx: d.localPosition.dx,
                                  laps: baseLaps,
                                  filterState: filterState,
                                  innerWidth: innerWidth,
                                  hitRadius: 8.0,
                                )
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: _kTrackHorizontalInset,
                            vertical: 4,
                          ),
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _MiddleSparklinePainter(
                                sparkline: widget.prepared.fullSparkline,
                                laps: previewLaps,
                                filterState: filterState,
                                rawTotalDistanceM: widget.rawTotalDist,
                                highlightedMarkerIndex:
                                    dragIdx ?? _hoveredMarkerIndex,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 6),

          // Localized Legend + Interaction Hint Bar
          Wrap(
            spacing: 14,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _legendItem(LabTheme.primaryCyan, s.trimLegendGapSpeed),
              _legendItem(LabTheme.actionRed, s.trimLegendHeartRate),
              if (hasPhases) ...[
                _legendItem(LabTheme.monitorAmber, s.lapPhaseWarmup),
                _legendItem(LabTheme.optimalGreen, s.lapPhaseActive),
                _legendItem(LabTheme.accentIndigo, s.lapPhaseRest),
                _legendItem(LabTheme.accentPurple, s.lapPhaseCooldown),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(
                Icons.touch_app,
                size: 12,
                color: LabTheme.textMuted,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  useTouch ? s.mobileLapFilterEditorHintBar : s.lapFilterEditorHintBar,
                  key: const ValueKey('lap_editor_hint_bar'),
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPinDragTooltip({
    required String label,
    required double centerDx,
    required double maxWidth,
  }) {
    final double pillMaxW = math.max(120.0, math.min(maxWidth - 8.0, 420.0));
    final double estWidth = math.min(pillMaxW, label.length * 6.2 + 24.0);
    final double left = (centerDx - estWidth / 2.0)
        .clamp(4.0, math.max(4.0, maxWidth - estWidth - 4.0))
        .toDouble();
    final double availableRight = math.max(100.0, maxWidth - left - 4.0);
    return Positioned(
      top: -26,
      left: left,
      child: IgnorePointer(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: math.min(pillMaxW, availableRight),
          ),
          child: Container(
            key: const ValueKey('lap_pin_drag_tooltip'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: LabTheme.cardSurface,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: LabTheme.primaryCyan),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.45),
                  blurRadius: 6,
                ),
              ],
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: LabTheme.primaryCyan,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openTouchActionSheet({
    required BuildContext context,
    required double localDx,
    required List<EditableLap> laps,
    required LapFilterState filterState,
    required double innerWidth,
    required double hitRadius,
  }) async {
    if (laps.isEmpty || widget.rawTotalDist <= 0.0) return;

    final s = AppStrings.of(widget.controller.locale);
    final distanceM = _dxToDistance(localDx, innerWidth, widget.rawTotalDist);
    final hitMarkerIdx = _findHitMarkerIndex(
      localDx,
      laps,
      innerWidth,
      widget.rawTotalDist,
      hitRadius: hitRadius,
    );

    await showModalBottomSheet<void>(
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
      builder: (ctx) {
        final maxHeight = MediaQuery.sizeOf(ctx).height * 0.80;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(child: SizedBox.shrink()),
                      Container(
                        width: 36,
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
                            key: const ValueKey('touch_lap_sheet_close_btn'),
                            onPressed: () => Navigator.of(ctx).pop(),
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
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (hitMarkerIdx != null) ...[
                    OutlinedButton.icon(
                      key: const ValueKey('touch_sheet_remove_marker_btn'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        widget.controller.removeLapBoundary(hitMarkerIdx);
                      },
                      icon: const Icon(
                        Icons.delete_sweep,
                        size: 17,
                        color: LabTheme.actionRed,
                      ),
                      label: Text(
                        s.lapCtxRemoveMarker(
                          laps[hitMarkerIdx].lapIndex,
                          laps[hitMarkerIdx + 1].lapIndex,
                        ),
                        style: const TextStyle(
                          color: LabTheme.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        side: BorderSide(
                          color: LabTheme.actionRed.withOpacity(0.55),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildTouchToggleIncludeButton(
                      ctx: ctx,
                      s: s,
                      lap: laps[hitMarkerIdx],
                      isIncluded: filterState.isIncluded(laps[hitMarkerIdx]),
                    ),
                    const SizedBox(height: 8),
                    _buildTouchToggleIncludeButton(
                      ctx: ctx,
                      s: s,
                      lap: laps[hitMarkerIdx + 1],
                      isIncluded:
                          filterState.isIncluded(laps[hitMarkerIdx + 1]),
                    ),
                    const SizedBox(height: 14),
                    _buildTouchPhaseSection(
                      ctx: ctx,
                      s: s,
                      header:
                          s.lapCtxChangePhaseLeft(laps[hitMarkerIdx].lapIndex),
                      lap: laps[hitMarkerIdx],
                    ),
                    const SizedBox(height: 14),
                    _buildTouchPhaseSection(
                      ctx: ctx,
                      s: s,
                      header: s.lapCtxChangePhaseRight(
                        laps[hitMarkerIdx + 1].lapIndex,
                      ),
                      lap: laps[hitMarkerIdx + 1],
                    ),
                  ] else ...[
                    Builder(
                      builder: (_) {
                        final canAdd = const LapEditorService()
                            .canAddMarkerAt(laps, distanceM);
                        final elapsedText =
                            LapEditorService.formatClockDuration(
                          widget.prepared
                              .interpolateElapsedSecAtDistance(distanceM),
                        );
                        return OutlinedButton.icon(
                          key: const ValueKey('touch_sheet_add_marker_btn'),
                          onPressed: canAdd
                              ? () {
                                  Navigator.of(ctx).pop();
                                  widget.controller.splitLapAt(distanceM);
                                }
                              : null,
                          icon: Icon(
                            canAdd
                                ? Icons.add_location_alt_outlined
                                : Icons.block,
                            size: 17,
                            color: canAdd
                                ? LabTheme.primaryCyan
                                : LabTheme.textMuted,
                          ),
                          label: Text(
                            canAdd
                                ? s.lapCtxAddMarker(
                                    _fmtKm(distanceM),
                                    elapsedText,
                                  )
                                : s.lapCtxAddMarkerDisabled,
                            style: TextStyle(
                              color: canAdd
                                  ? LabTheme.textPrimary
                                  : LabTheme.textMuted,
                              fontSize: 12.5,
                              fontWeight: canAdd
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            side: BorderSide(
                              color: canAdd
                                  ? LabTheme.primaryCyan.withOpacity(0.55)
                                  : LabTheme.border,
                            ),
                          ),
                        );
                      },
                    ),
                    if (_findContainingLap(laps, distanceM) != null) ...[
                      const SizedBox(height: 10),
                      _buildTouchToggleIncludeButton(
                        ctx: ctx,
                        s: s,
                        lap: _findContainingLap(laps, distanceM)!,
                        isIncluded: filterState.isIncluded(
                          _findContainingLap(laps, distanceM)!,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildTouchPhaseSection(
                        ctx: ctx,
                        s: s,
                        header: s.lapCtxChangePhaseHeader(
                          _findContainingLap(laps, distanceM)!.lapIndex,
                        ),
                        lap: _findContainingLap(laps, distanceM)!,
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTouchToggleIncludeButton({
    required BuildContext ctx,
    required AppStrings s,
    required EditableLap lap,
    required bool isIncluded,
  }) {
    final color = isIncluded ? LabTheme.monitorAmber : LabTheme.optimalGreen;
    return OutlinedButton.icon(
      key: ValueKey('touch_sheet_toggle_include_${lap.lapIndex}'),
      onPressed: () {
        Navigator.of(ctx).pop();
        widget.controller.toggleLapInclusion(lap.lapIndex);
      },
      icon: Icon(
        isIncluded ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        size: 17,
        color: color,
      ),
      label: Text(
        isIncluded
            ? s.lapCtxExcludeLap(lap.lapIndex)
            : s.lapCtxIncludeLap(lap.lapIndex),
        style: const TextStyle(
          color: LabTheme.textPrimary,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        side: BorderSide(color: color.withOpacity(0.55)),
      ),
    );
  }

  Widget _buildTouchPhaseSection({
    required BuildContext ctx,
    required AppStrings s,
    required String header,
    required EditableLap lap,
  }) {
    final options = <(LapPhase, String, Color)>[
      (LapPhase.warmup, s.lapPhaseWarmup, LabTheme.monitorAmber),
      (LapPhase.active, s.lapPhaseActive, LabTheme.optimalGreen),
      (LapPhase.rest, s.lapPhaseRest, LabTheme.accentIndigo),
      (LapPhase.cooldown, s.lapPhaseCooldown, LabTheme.accentPurple),
      (LapPhase.unknown, s.lapPhaseNeutral, LabTheme.textSecondary),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          header,
          style: const TextStyle(
            color: LabTheme.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (phase, label, color) in options)
              InkWell(
                key: ValueKey('touch_sheet_phase_${lap.lapIndex}_${phase.name}'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  widget.controller.updateLapPhase(lap.lapIndex, phase);
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _isSamePhaseGroup(lap.phase, phase)
                        ? color.withOpacity(0.22)
                        : LabTheme.cardSurfaceLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _isSamePhaseGroup(lap.phase, phase)
                          ? color
                          : LabTheme.border,
                      width: _isSamePhaseGroup(lap.phase, phase) ? 1.2 : 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        label,
                        style: const TextStyle(
                          color: LabTheme.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_isSamePhaseGroup(lap.phase, phase)) ...[
                        const SizedBox(width: 5),
                        Icon(Icons.check, size: 13, color: color),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _openContextMenu({
    required BuildContext context,
    required TapDownDetails details,
    required List<EditableLap> laps,
    required LapFilterState filterState,
    required double innerWidth,
    double hitRadius = _kPinHitRadiusPx,
  }) async {
    if (laps.isEmpty || widget.rawTotalDist <= 0.0) return;

    final s = AppStrings.of(widget.controller.locale);
    final overlayBox =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlayBox == null) return;

    final localDx = details.localPosition.dx;
    final distanceM = _dxToDistance(localDx, innerWidth, widget.rawTotalDist);
    final hitMarkerIdx = _findHitMarkerIndex(
      localDx,
      laps,
      innerWidth,
      widget.rawTotalDist,
      hitRadius: hitRadius,
    );

    final items = <PopupMenuEntry<VoidCallback>>[];

    if (hitMarkerIdx != null) {
      final leftLap = laps[hitMarkerIdx];
      final rightLap = laps[hitMarkerIdx + 1];
      items.add(
        PopupMenuItem<VoidCallback>(
          key: const ValueKey('ctx_remove_marker_item'),
          height: 36,
          value: () => widget.controller.removeLapBoundary(hitMarkerIdx),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.delete_sweep, size: 16, color: LabTheme.actionRed),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  s.lapCtxRemoveMarker(leftLap.lapIndex, rightLap.lapIndex),
                  style: const TextStyle(
                    color: LabTheme.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      items.add(_buildToggleIncludeMenuItem(
        s: s,
        lap: leftLap,
        isIncluded: filterState.isIncluded(leftLap),
      ));
      items.add(_buildToggleIncludeMenuItem(
        s: s,
        lap: rightLap,
        isIncluded: filterState.isIncluded(rightLap),
      ));
      items.add(const PopupMenuDivider(height: 8));
      items.addAll(_buildPhaseMenuEntries(
        s: s,
        header: s.lapCtxChangePhaseLeft(leftLap.lapIndex),
        lap: leftLap,
      ));
      items.add(const PopupMenuDivider(height: 8));
      items.addAll(_buildPhaseMenuEntries(
        s: s,
        header: s.lapCtxChangePhaseRight(rightLap.lapIndex),
        lap: rightLap,
      ));
    } else {
      final canAdd = const LapEditorService().canAddMarkerAt(laps, distanceM);
      final elapsedText = LapEditorService.formatClockDuration(
        widget.prepared.interpolateElapsedSecAtDistance(distanceM),
      );
      items.add(
        PopupMenuItem<VoidCallback>(
          key: const ValueKey('ctx_add_marker_item'),
          enabled: canAdd,
          height: 36,
          value: canAdd ? () => widget.controller.splitLapAt(distanceM) : null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                canAdd ? Icons.add_location_alt_outlined : Icons.block,
                size: 16,
                color: canAdd ? LabTheme.primaryCyan : LabTheme.textMuted,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  canAdd
                      ? s.lapCtxAddMarker(_fmtKm(distanceM), elapsedText)
                      : s.lapCtxAddMarkerDisabled,
                  style: TextStyle(
                    color: canAdd ? LabTheme.textPrimary : LabTheme.textMuted,
                    fontSize: 12,
                    fontWeight: canAdd ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      final targetLap = _findContainingLap(laps, distanceM);
      if (targetLap != null) {
        items.add(_buildToggleIncludeMenuItem(
          s: s,
          lap: targetLap,
          isIncluded: filterState.isIncluded(targetLap),
        ));
        items.add(const PopupMenuDivider(height: 8));
        items.addAll(_buildPhaseMenuEntries(
          s: s,
          header: s.lapCtxChangePhaseHeader(targetLap.lapIndex),
          lap: targetLap,
        ));
      }
    }

    final position = RelativeRect.fromRect(
      details.globalPosition & const Size(1, 1),
      Offset.zero & overlayBox.size,
    );

    final selectedAction = await showMenu<VoidCallback>(
      context: context,
      position: position,
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 460),
      color: LabTheme.cardSurface,
      elevation: 10,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: LabTheme.borderLight),
      ),
      items: items,
    );
    selectedAction?.call();
  }

  PopupMenuItem<VoidCallback> _buildToggleIncludeMenuItem({
    required AppStrings s,
    required EditableLap lap,
    required bool isIncluded,
  }) {
    final color = isIncluded ? LabTheme.monitorAmber : LabTheme.optimalGreen;
    return PopupMenuItem<VoidCallback>(
      key: ValueKey('ctx_toggle_include_lap_${lap.lapIndex}'),
      height: 36,
      value: () => widget.controller.toggleLapInclusion(lap.lapIndex),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isIncluded
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              isIncluded
                  ? s.lapCtxExcludeLap(lap.lapIndex)
                  : s.lapCtxIncludeLap(lap.lapIndex),
              style: const TextStyle(
                color: LabTheme.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<PopupMenuEntry<VoidCallback>> _buildPhaseMenuEntries({
    required AppStrings s,
    required String header,
    required EditableLap lap,
  }) {
    final options = <(LapPhase, String, Color)>[
      (LapPhase.warmup, s.lapPhaseWarmup, LabTheme.monitorAmber),
      (LapPhase.active, s.lapPhaseActive, LabTheme.optimalGreen),
      (LapPhase.rest, s.lapPhaseRest, LabTheme.accentIndigo),
      (LapPhase.cooldown, s.lapPhaseCooldown, LabTheme.accentPurple),
      (LapPhase.unknown, s.lapPhaseNeutral, LabTheme.textSecondary),
    ];

    return [
      PopupMenuItem<VoidCallback>(
        enabled: false,
        height: 24,
        child: Text(
          header,
          style: const TextStyle(
            color: LabTheme.textMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      for (final (phase, label, color) in options)
        PopupMenuItem<VoidCallback>(
          key: ValueKey('ctx_phase_${lap.lapIndex}_${phase.name}'),
          height: 32,
          value: () => widget.controller.updateLapPhase(lap.lapIndex, phase),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: LabTheme.textPrimary,
                    fontSize: 12,
                  ),
                ),
              ),
              if (_isSamePhaseGroup(lap.phase, phase))
                const Icon(
                  Icons.check,
                  size: 14,
                  color: LabTheme.primaryCyan,
                ),
            ],
          ),
        ),
    ];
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

  static EditableLap? _findContainingLap(
    List<EditableLap> laps,
    double distanceM,
  ) {
    for (final lap in laps) {
      if (distanceM >= lap.startDistanceM - 1e-6 &&
          distanceM <= lap.endDistanceM + 1e-6) {
        return lap;
      }
    }
    return laps.isNotEmpty ? laps.last : null;
  }

  static double _dxToDistance(
    double localDx,
    double innerWidth,
    double rawTotalDist,
  ) {
    return ((localDx - _kTrackHorizontalInset) / innerWidth)
            .clamp(0.0, 1.0) *
        rawTotalDist;
  }

  static double _distanceToDx(
    double distM,
    double innerWidth,
    double rawTotalDist,
  ) {
    if (rawTotalDist <= 0.0) return _kTrackHorizontalInset;
    return _kTrackHorizontalInset +
        ((distM / rawTotalDist).clamp(0.0, 1.0) * innerWidth);
  }

  static int? _findHitMarkerIndex(
    double localDx,
    List<EditableLap> laps,
    double innerWidth,
    double rawTotalDist, {
    double hitRadius = _kPinHitRadiusPx,
  }) {
    if (laps.length < 2 || rawTotalDist <= 0.0) return null;
    int? bestIdx;
    double bestDistPx = hitRadius + 0.01;
    for (int i = 0; i < laps.length - 1; i++) {
      final pinDx =
          _distanceToDx(laps[i].endDistanceM, innerWidth, rawTotalDist);
      final delta = (localDx - pinDx).abs();
      if (delta < bestDistPx) {
        bestDistPx = delta;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: LabTheme.textMuted, fontSize: 10),
        ),
      ],
    );
  }

  static String _fmtKm(double meters) => (meters / 1000.0).toStringAsFixed(2);
}

Color _lapPhaseColor(LapPhase phase) {
  switch (phase) {
    case LapPhase.warmup:
      return LabTheme.monitorAmber;
    case LapPhase.active:
      return LabTheme.optimalGreen;
    case LapPhase.rest:
    case LapPhase.recovery:
      return LabTheme.accentIndigo;
    case LapPhase.cooldown:
      return LabTheme.accentPurple;
    case LapPhase.interval:
    case LapPhase.other:
    case LapPhase.unknown:
      return LabTheme.cardSurfaceLight;
  }
}

class _TopLapRibbonPainter extends CustomPainter {
  final List<EditableLap> laps;
  final LapFilterState filterState;
  final double rawTotalDistanceM;
  final int? highlightedMarkerIndex;

  _TopLapRibbonPainter({
    required this.laps,
    required this.filterState,
    required this.rawTotalDistanceM,
    this.highlightedMarkerIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 1 || h <= 4 || rawTotalDistanceM <= 0 || laps.isEmpty) return;

    // 1. Contiguous Phase-Colored Lap Segments with In-Place Dimmed/Hatched Exclusions
    for (final lap in laps) {
      final x0 = (lap.startDistanceM / rawTotalDistanceM).clamp(0.0, 1.0) * w;
      final x1 = (lap.endDistanceM / rawTotalDistanceM).clamp(0.0, 1.0) * w;
      final segW = x1 - x0;
      if (segW <= 0.5) continue;

      final isNeutral = lap.phase == LapPhase.unknown ||
          lap.phase == LapPhase.interval ||
          lap.phase == LapPhase.other;
      final isExcluded = !filterState.isIncluded(lap);

      final baseColor = _lapPhaseColor(lap.phase);
      final double opacity = isNeutral
          ? (isExcluded ? 0.28 : 0.90)
          : (isExcluded ? 0.26 : 0.72);

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(x0 + 0.5, 2, x1 - 0.5, h - 2),
        const Radius.circular(3),
      );
      canvas.drawRRect(rect, Paint()..color = baseColor.withOpacity(opacity));

      if (isExcluded) {
        canvas.save();
        canvas.clipRRect(rect);
        paintDiagonalHatch(
          canvas,
          rect.outerRect,
          color: LabTheme.textMuted.withOpacity(0.28),
          spacing: 6.0,
        );
        canvas.restore();
      }

      canvas.drawRRect(
        rect,
        Paint()
          ..color = isNeutral
              ? LabTheme.borderLight.withOpacity(isExcluded ? 0.30 : 0.55)
              : baseColor.withOpacity(isExcluded ? 0.40 : 0.90)
          ..strokeWidth = 0.8
          ..style = PaintingStyle.stroke,
      );

      if (segW >= 24.0) {
        final tp = TextPainter(
          text: TextSpan(
            text: 'L${lap.lapIndex}',
            style: TextStyle(
              color: isExcluded ? LabTheme.textMuted : Colors.white,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              fontFamily: 'Roboto',
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        if (tp.width <= segW - 6.0) {
          tp.paint(
            canvas,
            Offset(x0 + (segW - tp.width) / 2, (h - tp.height) / 2),
          );
        }
      }
    }

    // 2. Interior Draggable Boundary Pins
    for (int i = 0; i < laps.length - 1; i++) {
      final bx =
          (laps[i].endDistanceM / rawTotalDistanceM).clamp(0.0, 1.0) * w;
      final isActive = highlightedMarkerIndex == i;
      final pinColor = isActive ? LabTheme.primaryCyan : Colors.white;

      canvas.drawLine(
        Offset(bx, 1),
        Offset(bx, h - 1),
        Paint()
          ..color = pinColor.withOpacity(isActive ? 1.0 : 0.75)
          ..strokeWidth = isActive ? 2.2 : 1.4,
      );

      final handleRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(bx, h / 2),
          width: isActive ? 8.0 : 6.0,
          height: isActive ? 16.0 : 12.0,
        ),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(
        handleRect,
        Paint()..color = isActive ? LabTheme.primaryCyan : LabTheme.cardSurface,
      );
      canvas.drawRRect(
        handleRect,
        Paint()
          ..color = pinColor
          ..strokeWidth = 1.2
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TopLapRibbonPainter oldDelegate) {
    return oldDelegate.laps != laps ||
        oldDelegate.filterState != filterState ||
        oldDelegate.rawTotalDistanceM != rawTotalDistanceM ||
        oldDelegate.highlightedMarkerIndex != highlightedMarkerIndex;
  }
}

class _MiddleSparklinePainter extends CustomPainter {
  final List<FullRunSparklinePoint> sparkline;
  final List<EditableLap> laps;
  final LapFilterState filterState;
  final double rawTotalDistanceM;
  final int? highlightedMarkerIndex;

  _MiddleSparklinePainter({
    required this.sparkline,
    required this.laps,
    required this.filterState,
    required this.rawTotalDistanceM,
    this.highlightedMarkerIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 1 || h <= 6 || rawTotalDistanceM <= 0) return;

    // 1. Synchronized Faint Dashed Lap Boundary Drop-Lines
    for (int i = 0; i < laps.length - 1; i++) {
      final bx =
          (laps[i].endDistanceM / rawTotalDistanceM).clamp(0.0, 1.0) * w;
      final isActive = highlightedMarkerIndex == i;
      final dropPaint = Paint()
        ..color = isActive
            ? LabTheme.primaryCyan.withOpacity(0.85)
            : LabTheme.textSecondary.withOpacity(0.28)
        ..strokeWidth = isActive ? 1.4 : 0.9;
      const double dash = 3.5;
      const double gap = 3.5;
      double y = 0.0;
      while (y < h) {
        canvas.drawLine(
          Offset(bx, y),
          Offset(bx, math.min(h, y + dash)),
          dropPaint,
        );
        y += dash + gap;
      }
    }

    // 2. Normalized Full-Run GAP Speed & Heart Rate Sparklines
    const double padY = 4.0;
    final double plotH = math.max(8.0, h - (2.0 * padY));

    if (sparkline.length >= 2) {
      final gapVals = sparkline.map((p) => p.gapSpeedMs).toList();
      final minGap = math.max(1.2, gapVals.reduce(math.min) * 0.94);
      final maxGap = math.max(minGap + 0.5, gapVals.reduce(math.max) * 1.04);

      final gapPath = Path();
      for (int i = 0; i < sparkline.length; i++) {
        final p = sparkline[i];
        final x = (p.distanceM / rawTotalDistanceM).clamp(0.0, 1.0) * w;
        final normY =
            ((p.gapSpeedMs - minGap) / (maxGap - minGap)).clamp(0.0, 1.0);
        final y = padY + plotH * (1.0 - normY);
        if (i == 0) {
          gapPath.moveTo(x, y);
        } else {
          gapPath.lineTo(x, y);
        }
      }
      canvas.drawPath(
        gapPath,
        Paint()
          ..color = LabTheme.primaryCyan.withOpacity(0.92)
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke,
      );

      final hrVals =
          sparkline.map((p) => p.heartRateBpm).whereType<double>().toList();
      if (hrVals.length >= 2) {
        final minHr = math.max(60.0, hrVals.reduce(math.min) - 5.0);
        final maxHr = math.max(minHr + 10.0, hrVals.reduce(math.max) + 4.0);
        final hrPath = Path();
        bool started = false;
        for (final p in sparkline) {
          if (p.heartRateBpm == null) continue;
          final x = (p.distanceM / rawTotalDistanceM).clamp(0.0, 1.0) * w;
          final normY =
              ((p.heartRateBpm! - minHr) / (maxHr - minHr)).clamp(0.0, 1.0);
          final y = padY + plotH * (1.0 - normY);
          if (!started) {
            hrPath.moveTo(x, y);
            started = true;
          } else {
            hrPath.lineTo(x, y);
          }
        }
        canvas.drawPath(
          hrPath,
          Paint()
            ..color = LabTheme.actionRed.withOpacity(0.85)
            ..strokeWidth = 1.4
            ..style = PaintingStyle.stroke,
        );
      }
    }

    // 3. In-Place Dimmed + Diagonal Hatched Shading over Excluded Laps
    final maskPaint = Paint()..color = Colors.black.withOpacity(0.55);
    for (final lap in laps) {
      if (filterState.isIncluded(lap)) continue;
      final x0 = (lap.startDistanceM / rawTotalDistanceM).clamp(0.0, 1.0) * w;
      final x1 = (lap.endDistanceM / rawTotalDistanceM).clamp(0.0, 1.0) * w;
      if (x1 - x0 <= 0.5) continue;
      final rect = Rect.fromLTRB(x0, 0, x1, h);
      canvas.drawRect(rect, maskPaint);
      paintDiagonalHatch(
        canvas,
        rect,
        color: LabTheme.textMuted.withOpacity(0.20),
        spacing: 7.0,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiddleSparklinePainter oldDelegate) {
    return oldDelegate.sparkline != sparkline ||
        oldDelegate.laps != laps ||
        oldDelegate.filterState != filterState ||
        oldDelegate.rawTotalDistanceM != rawTotalDistanceM ||
        oldDelegate.highlightedMarkerIndex != highlightedMarkerIndex;
  }
}
