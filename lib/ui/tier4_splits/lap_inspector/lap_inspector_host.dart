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
    return Stack(
      children: [
        GestureDetector(
          key: const ValueKey('lap_inspector_backdrop'),
          behavior: HitTestBehavior.opaque,
          onTap: controller.closeLapInspector,
          child: Container(color: Colors.black.withOpacity(0.50)),
        ),
        NotificationListener<DraggableScrollableNotification>(
          onNotification: (notification) {
            if (notification.extent <= 0.38) {
              controller.closeLapInspector();
            }
            return false;
          },
          child: DraggableScrollableSheet(
            key: const ValueKey('lap_inspector_mobile_sheet'),
            initialChildSize: 0.86,
            minChildSize: 0.35,
            maxChildSize: 0.96,
            snap: true,
            snapSizes: const [0.86, 0.96],
            builder: (context, sheetScrollController) {
              return Material(
                color: const Color(0xFF0F172A),
                shape: RoundedRectangleBorder(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(16)),
                  side: BorderSide(
                    color: LabTheme.primaryCyan.withOpacity(0.45),
                    width: 1.2,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: SafeArea(
                  top: false,
                  child: LapInspectorContent(
                    controller: controller,
                    data: data,
                    scrollController: sheetScrollController,
                    showDragHandle: true,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
