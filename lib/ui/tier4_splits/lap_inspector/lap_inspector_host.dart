import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/lap_inspector_data.dart';
import '../../../state/app_controller.dart';
import '../../common/responsive.dart';
import '../../theme/lab_theme.dart';
import 'lap_inspector_content.dart';

/// Responsive On-Demand Inspector shell mounted declaratively in [DashboardScreen]'s Stack:
/// - Desktop (`>= 1024 px`): non-blocking right-side drawer (`480–540 px`) with Esc/backdrop dismiss.
/// - Mobile / Tablet (`< 1024 px`): dark-lab `DraggableScrollableSheet` (`0.86`..`0.96`).
class LapInspectorHost extends StatelessWidget {
  final AppController controller;
  final LapInspectorData data;

  const LapInspectorHost({
    super.key,
    required this.controller,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);
    final screenW = MediaQuery.sizeOf(context).width;

    return Positioned.fill(
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape):
              controller.closeLapInspector,
        },
        child: Focus(
          autofocus: true,
          child: isDesktop
              ? _buildDesktopDrawer(screenW)
              : _buildMobileSheet(),
        ),
      ),
    );
  }

  Widget _buildDesktopDrawer(double screenW) {
    final drawerWidth = (screenW * 0.38).clamp(480.0, 540.0);

    return Stack(
      children: [
        GestureDetector(
          key: const ValueKey('lap_inspector_backdrop'),
          behavior: HitTestBehavior.opaque,
          onTap: controller.closeLapInspector,
          child: Container(color: Colors.black.withOpacity(0.32)),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            key: const ValueKey('lap_inspector_desktop_drawer'),
            width: drawerWidth,
            height: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              border: Border(
                left: BorderSide(
                  color: LabTheme.primaryCyan.withOpacity(0.45),
                  width: 1.5,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.55),
                  blurRadius: 24,
                  offset: const Offset(-6, 0),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: LapInspectorContent(
                controller: controller,
                data: data,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileSheet() {
    return _LapInspectorMobileSheet(
      controller: controller,
      data: data,
    );
  }
}

class _LapInspectorMobileSheet extends StatefulWidget {
  final AppController controller;
  final LapInspectorData data;

  const _LapInspectorMobileSheet({
    required this.controller,
    required this.data,
  });

  @override
  State<_LapInspectorMobileSheet> createState() =>
      _LapInspectorMobileSheetState();
}

class _LapInspectorMobileSheetState extends State<_LapInspectorMobileSheet> {
  static const double _kInitialSize = 0.86;
  static const double _kMinSize = 0.35;
  static const double _kMaxSize = 0.96;
  static const double _kDismissExtentThreshold = 0.38;
  static const double _kHandleDragDismissThreshold = 0.52;

  late final DraggableScrollableController _sheetController;
  bool _closeDispatched = false;

  @override
  void initState() {
    super.initState();
    _sheetController = DraggableScrollableController();
  }

  @override
  void dispose() {
    _sheetController.dispose();
    super.dispose();
  }

  void _dismissSheet() {
    if (_closeDispatched) return;
    _closeDispatched = true;
    widget.controller.closeLapInspector();
  }

  void _onHandleDragUpdate(DragUpdateDetails details, double parentHeight) {
    if (_closeDispatched || !_sheetController.isAttached || parentHeight <= 0) {
      return;
    }
    final nextSize = (_sheetController.size - details.delta.dy / parentHeight)
        .clamp(_kMinSize, _kMaxSize)
        .toDouble();
    _sheetController.jumpTo(nextSize);
    if (nextSize <= _kDismissExtentThreshold) {
      _dismissSheet();
    }
  }

  void _onHandleDragEnd(DragEndDetails details) {
    if (_closeDispatched || !mounted || !_sheetController.isAttached) return;
    final velocity = details.primaryVelocity ?? 0.0;
    final currentSize = _sheetController.size;
    if (velocity > 320.0 || currentSize <= _kHandleDragDismissThreshold) {
      _dismissSheet();
      return;
    }
    final double targetSize;
    if (velocity < -320.0) {
      targetSize = _kMaxSize;
    } else {
      targetSize = currentSize >= 0.91 ? _kMaxSize : _kInitialSize;
    }
    _sheetController.animateTo(
      targetSize,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final parentHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height;
        return Stack(
          children: [
            GestureDetector(
              key: const ValueKey('lap_inspector_backdrop'),
              behavior: HitTestBehavior.opaque,
              onTap: _dismissSheet,
              child: Container(color: Colors.black.withOpacity(0.55)),
            ),
            NotificationListener<DraggableScrollableNotification>(
              onNotification: (notification) {
                if (notification.extent <= _kDismissExtentThreshold) {
                  _dismissSheet();
                }
                return false;
              },
              child: DraggableScrollableSheet(
                key: const ValueKey('lap_inspector_mobile_sheet'),
                controller: _sheetController,
                initialChildSize: _kInitialSize,
                minChildSize: _kMinSize,
                maxChildSize: _kMaxSize,
                snap: true,
                snapSizes: const [_kInitialSize, _kMaxSize],
                builder: (context, sheetScrollController) {
                  return Material(
                    color: const Color(0xFF0F172A),
                    shape: RoundedRectangleBorder(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                      side: BorderSide(
                        color: LabTheme.primaryCyan.withOpacity(0.45),
                        width: 1.2,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SafeArea(
                      top: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          MouseRegion(
                            cursor: SystemMouseCursors.grab,
                            child: GestureDetector(
                              key: const ValueKey(
                                'lap_inspector_drag_handle_bar',
                              ),
                              behavior: HitTestBehavior.opaque,
                              onVerticalDragUpdate: (d) =>
                                  _onHandleDragUpdate(d, parentHeight),
                              onVerticalDragEnd: _onHandleDragEnd,
                              child: Container(
                                color: LabTheme.cardSurface,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Center(
                                  child: Container(
                                    key: const ValueKey(
                                      'lap_inspector_drag_handle',
                                    ),
                                    width: 38,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: LabTheme.borderLight,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const Divider(height: 1, color: LabTheme.border),
                          Expanded(
                            child: LapInspectorContent(
                              controller: widget.controller,
                              data: widget.data,
                              scrollController: sheetScrollController,
                              showDragHandle: false,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
