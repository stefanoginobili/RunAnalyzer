import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/chart_zoom_viewport.dart';
import '../../l10n/app_strings.dart';
import '../theme/lab_theme.dart';

/// Compact dark-lab zoom toolbar shared across Tier 2 Chart 1, Tier 3 Charts 2–5,
/// and `LapEditorTrack`.
class ChartZoomToolbar extends StatelessWidget {
  final String keyPrefix;
  final double zoom;
  final double maxZoom;
  final String? zoomHintTooltip;
  final AppLocale locale;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onReset;
  final bool compact;

  const ChartZoomToolbar({
    super.key,
    required this.keyPrefix,
    required this.zoom,
    this.maxZoom = ChartZoomViewport1D.maxZoom,
    this.zoomHintTooltip,
    required this.locale,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onReset,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(locale);
    final bool canZoomOut = zoom > 1.0001;
    final bool canZoomIn = zoom < maxZoom - 1e-4;
    final double hPad = compact ? 5.0 : 6.0;
    final double vPad = compact ? 3.0 : 4.0;
    final double badgeHPad = compact ? 6.0 : 7.0;

    return Container(
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: LabTheme.borderLight),
      ),
      child: Material(
        color: Colors.transparent,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(
              message: s.chartZoomOutTooltip,
              child: InkWell(
                key: ValueKey('${keyPrefix}_zoom_out_btn'),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(6),
                ),
                onTap: canZoomOut ? onZoomOut : null,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
                  child: Icon(
                    Icons.remove,
                    size: 13,
                    color: canZoomOut
                        ? LabTheme.textPrimary
                        : LabTheme.textMuted.withOpacity(0.45),
                  ),
                ),
              ),
            ),
            Container(width: 1, height: 14, color: LabTheme.border),
            Tooltip(
              message: zoomHintTooltip ?? s.chartZoomCtrlWheelHint,
              child: Padding(
                key: ValueKey('${keyPrefix}_zoom_badge'),
                padding: EdgeInsets.symmetric(
                  horizontal: badgeHPad,
                  vertical: vPad,
                ),
                child: Text(
                  '${zoom.toStringAsFixed(1)}×',
                  style: TextStyle(
                    color: canZoomOut
                        ? LabTheme.primaryCyan
                        : LabTheme.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            Container(width: 1, height: 14, color: LabTheme.border),
            Tooltip(
              message: s.chartZoomInTooltip,
              child: InkWell(
                key: ValueKey('${keyPrefix}_zoom_in_btn'),
                onTap: canZoomIn ? onZoomIn : null,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
                  child: Icon(
                    Icons.add,
                    size: 13,
                    color: canZoomIn
                        ? LabTheme.textPrimary
                        : LabTheme.textMuted.withOpacity(0.45),
                  ),
                ),
              ),
            ),
            Container(width: 1, height: 14, color: LabTheme.border),
            Tooltip(
              message: s.chartZoomResetTooltip,
              child: InkWell(
                key: ValueKey('${keyPrefix}_zoom_reset_btn'),
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(6),
                ),
                onTap: canZoomOut ? onReset : null,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: badgeHPad,
                    vertical: vPad,
                  ),
                  child: Text(
                    s.chartZoomResetLabel,
                    style: TextStyle(
                      color: canZoomOut
                          ? LabTheme.primaryCyan
                          : LabTheme.textMuted.withOpacity(0.50),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mandatory `Ctrl`/`Cmd` + mouse-wheel zoom helper enforcing `US-13` scroll safety.
///
/// Unmodified pointer wheel events return `false` immediately without registering
/// on [GestureBinding.instance.pointerSignalResolver], so dashboard and modal
/// vertical scrolling never gets trapped.
bool handleChartZoomPointerSignal({
  required PointerSignalEvent event,
  required double currentZoom,
  required Rect plotBounds,
  required void Function(double nextZoom, double anchorX, double anchorY) onZoom,
}) {
  if (event is! PointerScrollEvent) return false;
  final isModifierHeld = HardwareKeyboard.instance.isControlPressed ||
      HardwareKeyboard.instance.isMetaPressed;
  if (!isModifierHeld) return false;
  if (event.scrollDelta.dy.abs() < 0.01) return false;
  if (plotBounds.width <= 0.0 || plotBounds.height <= 0.0) return false;

  GestureBinding.instance.pointerSignalResolver.register(
    event,
    (PointerSignalEvent resolved) {
      if (resolved is! PointerScrollEvent) return;
      final clampedDy =
          resolved.scrollDelta.dy.clamp(-120.0, 120.0).toDouble();
      final factor = math.exp(-clampedDy * 0.0012);
      final anchorX =
          ((resolved.localPosition.dx - plotBounds.left) / plotBounds.width)
              .clamp(0.0, 1.0)
              .toDouble();
      final anchorY =
          ((plotBounds.bottom - resolved.localPosition.dy) / plotBounds.height)
              .clamp(0.0, 1.0)
              .toDouble();
      onZoom(currentZoom * factor, anchorX, anchorY);
    },
  );
  return true;
}

/// Permanently reserves a `4.0 px` height slot (zero layout flicker between
/// `1.0×` and `> 1.0×`) and renders a cyan-accented viewport thumb when zoomed.
class ChartZoomViewportBar extends StatelessWidget {
  final Key? indicatorKey;
  final bool isZoomed;
  final double startFraction;
  final double widthFraction;

  const ChartZoomViewportBar({
    super.key,
    this.indicatorKey,
    required this.isZoomed,
    required this.startFraction,
    required this.widthFraction,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 4.0,
      child: isZoomed
          ? Container(
              key: indicatorKey,
              decoration: BoxDecoration(
                color: LabTheme.cardSurfaceLight,
                borderRadius: BorderRadius.circular(2.0),
                border: Border.all(
                  color: LabTheme.border.withOpacity(0.6),
                  width: 0.5,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2.0),
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _ChartViewportThumbPainter(
                      startFraction: startFraction,
                      widthFraction: widthFraction,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}

class _ChartViewportThumbPainter extends CustomPainter {
  final double startFraction;
  final double widthFraction;

  const _ChartViewportThumbPainter({
    required this.startFraction,
    required this.widthFraction,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final left = startFraction.clamp(0.0, 1.0) * size.width;
    final width = widthFraction.clamp(0.02, 1.0) * size.width;
    final clampedLeft = math.min(left, math.max(0.0, size.width - width));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(clampedLeft, 0, width, size.height),
        const Radius.circular(2.0),
      ),
      Paint()..color = LabTheme.primaryCyan.withOpacity(0.85),
    );
  }

  @override
  bool shouldRepaint(covariant _ChartViewportThumbPainter oldDelegate) {
    return oldDelegate.startFraction != startFraction ||
        oldDelegate.widthFraction != widthFraction;
  }
}

/// Horizontal drag recognizer tracking a single pointer and yielding cleanly
/// when a second pointer arrives so 2-finger pinch-to-zoom can take over.
class ChartSinglePointerHorizontalDragGestureRecognizer
    extends HorizontalDragGestureRecognizer {
  ChartSinglePointerHorizontalDragGestureRecognizer({super.debugOwner});

  final Set<int> _tracked = <int>{};
  bool _accepted = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_tracked.isNotEmpty) {
      if (!_accepted) {
        resolve(GestureDisposition.rejected);
      }
      return;
    }
    _tracked.add(event.pointer);
    super.addAllowedPointer(event);
  }

  @override
  void acceptGesture(int pointer) {
    _accepted = true;
    super.acceptGesture(pointer);
  }

  @override
  void rejectGesture(int pointer) {
    _tracked.remove(pointer);
    super.rejectGesture(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _tracked.clear();
    _accepted = false;
    super.didStopTrackingLastPointer(pointer);
  }
}

/// 2D pan recognizer tracking a single pointer when zoomed (`ChartZoomViewport2D`)
/// and yielding cleanly when a second pointer arrives for pinch-to-zoom.
class ChartSinglePointerPanGestureRecognizer extends PanGestureRecognizer {
  ChartSinglePointerPanGestureRecognizer({super.debugOwner});

  final Set<int> _tracked = <int>{};
  bool _accepted = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_tracked.isNotEmpty) {
      if (!_accepted) {
        resolve(GestureDisposition.rejected);
      }
      return;
    }
    _tracked.add(event.pointer);
    super.addAllowedPointer(event);
  }

  @override
  void acceptGesture(int pointer) {
    _accepted = true;
    super.acceptGesture(pointer);
  }

  @override
  void rejectGesture(int pointer) {
    _tracked.remove(pointer);
    super.rejectGesture(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _tracked.clear();
    _accepted = false;
    super.didStopTrackingLastPointer(pointer);
  }
}

/// Scale recognizer restricted to multi-finger pinch (or trackpad pan-zoom) so
/// 1-finger horizontal drags and vertical page scrolling preserve normal arena behavior.
class ChartPinchScaleGestureRecognizer extends ScaleGestureRecognizer {
  ChartPinchScaleGestureRecognizer({super.debugOwner});

  final Set<int> _pointers = <int>{};
  final Set<int> _panZoomPointers = <int>{};

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _pointers.add(event.pointer);
    super.addAllowedPointer(event);
  }

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    _panZoomPointers.add(event.pointer);
    super.addAllowedPointerPanZoom(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _pointers.remove(event.pointer);
    } else if (event is PointerPanZoomEndEvent) {
      _panZoomPointers.remove(event.pointer);
    }
    super.handleEvent(event);
  }

  @override
  void rejectGesture(int pointer) {
    _pointers.remove(pointer);
    _panZoomPointers.remove(pointer);
    super.rejectGesture(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointers.clear();
    _panZoomPointers.clear();
    super.didStopTrackingLastPointer(pointer);
  }

  @override
  void resolve(GestureDisposition disposition) {
    if (disposition == GestureDisposition.accepted &&
        _pointers.length < 2 &&
        _panZoomPointers.isEmpty) {
      return;
    }
    super.resolve(disposition);
  }
}
