import 'package:flutter/material.dart';

import '../../../domain/models/lap_inspector_data.dart';
import '../../../l10n/app_strings.dart';
import '../../../state/app_controller.dart';
import '../../theme/lab_theme.dart';
import 'lap_elevation_overlay_chart.dart';
import 'lap_gps_map_view.dart';
import 'lap_inspector_header.dart';

/// Stateful Inspector body coordinator owning the local 60 FPS [ValueNotifier<double?>]
/// scrub fraction so scrubbing never calls `AppController.notifyListeners()`.
class LapInspectorContent extends StatefulWidget {
  final AppController controller;
  final LapInspectorData data;
  final ScrollController? scrollController;
  final bool showDragHandle;

  const LapInspectorContent({
    super.key,
    required this.controller,
    required this.data,
    this.scrollController,
    this.showDragHandle = false,
  });

  @override
  State<LapInspectorContent> createState() => _LapInspectorContentState();
}

class _LapInspectorContentState extends State<LapInspectorContent> {
  final ValueNotifier<double?> _scrubFraction = ValueNotifier<double?>(null);

  @override
  void didUpdateWidget(LapInspectorContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.lapIndex != widget.data.lapIndex) {
      _scrubFraction.value = null;
    }
  }

  @override
  void dispose() {
    _scrubFraction.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.controller.locale);

    final scrollableBody = SingleChildScrollView(
      key: const ValueKey('lap_inspector_scroll_view'),
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LapInspectorHeader(
            controller: widget.controller,
            data: widget.data,
          ),
          const SizedBox(height: 8),
          LapGpsMapView(
            controller: widget.controller,
            data: widget.data,
            scrubFraction: _scrubFraction,
          ),
          const SizedBox(height: 8),
          LapElevationOverlayChart(
            controller: widget.controller,
            data: widget.data,
            scrubFraction: _scrubFraction,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_outline,
                size: 13,
                color: LabTheme.optimalGreen,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  s.lapInspectorLocalPrivacyNote,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 10.0,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (!widget.showDragHandle) {
      return scrollableBody;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: LabTheme.cardSurface,
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: LabTheme.borderLight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
        const Divider(height: 1, color: LabTheme.border),
        Expanded(child: scrollableBody),
      ],
    );
  }
}
