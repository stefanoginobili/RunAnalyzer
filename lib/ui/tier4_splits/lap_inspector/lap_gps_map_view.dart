import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/models/app_locale.dart';
import '../../../domain/models/lap_inspector_data.dart';
import '../../../l10n/app_strings.dart';
import '../../../state/app_controller.dart';
import '../../common/responsive.dart';
import '../../theme/lab_theme.dart';
import 'slippy_map_viewport.dart';

/// Upper section of the On-Demand Lap Inspector containing the 3-way tile selector,
/// 3-way route coloring selector, interactive GPS SlippyMapViewport (or Indoor fallback),
/// floating Fit/Zoom controls, attribution badge, and dynamic Grade/Pace legends.
class LapGpsMapView extends StatefulWidget {
  final AppController controller;
  final LapInspectorData data;
  final ValueListenable<double?> scrubFraction;

  const LapGpsMapView({
    super.key,
    required this.controller,
    required this.data,
    required this.scrubFraction,
  });

  @override
  State<LapGpsMapView> createState() => _LapGpsMapViewState();
}

class _LapGpsMapViewState extends State<LapGpsMapView> {
  final SlippyMapController _mapController = SlippyMapController();
  bool _isFitFullRun = false;

  @override
  void didUpdateWidget(LapGpsMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.lapIndex != widget.data.lapIndex) {
      _isFitFullRun = false;
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final data = widget.data;
    final s = AppStrings.of(controller.locale);
    final isMobile = Responsive.isMobile(context);
    final mapHeight = isMobile ? 205.0 : 235.0;

    return Container(
      decoration: BoxDecoration(
        color: LabTheme.cardSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LabTheme.border),
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (data.hasValidGpsTrack) ...[
            _buildControlBars(s, controller),
            const SizedBox(height: 6),
            SizedBox(
              height: mapHeight,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: LabTheme.borderLight),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SlippyMapViewport(
                        data: data,
                        tileStyle: controller.mapTileStyle,
                        colorMode: controller.mapColorMode,
                        profile: controller.activeProfile,
                        runType: data.paceTargetBracket.runType,
                        scrubFraction: widget.scrubFraction,
                        controller: _mapController,
                      ),
                    ),
                    // Top-Right Camera Fit Toggle
                    Positioned(
                      top: 8,
                      right: 8,
                      child: _buildFitControls(s),
                    ),
                    // Bottom-Right +/- Zoom Controls
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: _buildZoomControls(s, isMobile),
                    ),
                    // Bottom-Left Attribution Badge
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: _buildAttributionBadge(controller.mapTileStyle),
                    ),
                  ],
                ),
              ),
            ),
            if (controller.mapColorMode != MapRouteColorMode.highlight) ...[
              const SizedBox(height: 8),
              _buildLegend(s, controller.locale),
            ],
          ] else
            _buildIndoorFallback(s, mapHeight),
        ],
      ),
    );
  }

  Widget _buildControlBars(AppStrings s, AppController controller) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // 3-Way Basemap Tile Style Selector
        Semantics(
          label: s.lapInspectorMapStyleAriaLabel,
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: LabTheme.background,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: LabTheme.border),
            ),
            child: Wrap(
              spacing: 2,
              runSpacing: 2,
              children: [
                for (final style in MapTileStyle.values)
                  Tooltip(
                    message: s.lapInspectorTileTooltip(style),
                    child: _SegmentedPillButton(
                      key: ValueKey('lap_inspector_tile_${style.name}'),
                      label: s.lapInspectorTileLabel(style),
                      isSelected: controller.mapTileStyle == style,
                      accentColor: LabTheme.primaryCyan,
                      onTap: () => controller.setMapTileStyle(style),
                    ),
                  ),
              ],
            ),
          ),
        ),
        // 3-Way Polyline Coloring Mode Selector
        Semantics(
          label: s.lapInspectorColorModeAriaLabel,
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: LabTheme.background,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: LabTheme.border),
            ),
            child: Wrap(
              spacing: 2,
              runSpacing: 2,
              children: [
                for (final mode in MapRouteColorMode.values)
                  _SegmentedPillButton(
                    key: ValueKey('lap_inspector_color_${mode.name}'),
                    label: s.lapInspectorColorModeLabel(mode),
                    isSelected: controller.mapColorMode == mode,
                    accentColor: LabTheme.optimalGreen,
                    onTap: () => controller.setMapColorMode(mode),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFitControls(AppStrings s) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: LabTheme.background.withOpacity(0.88),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: LabTheme.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SegmentedPillButton(
            key: const ValueKey('lap_inspector_fit_lap_btn'),
            label: s.lapInspectorFitLap,
            isSelected: !_isFitFullRun,
            accentColor: LabTheme.primaryCyan,
            onTap: () {
              setState(() => _isFitFullRun = false);
              _mapController.requestFitLap();
            },
          ),
          _SegmentedPillButton(
            key: const ValueKey('lap_inspector_fit_run_btn'),
            label: s.lapInspectorFitRun,
            isSelected: _isFitFullRun,
            accentColor: LabTheme.primaryCyan,
            onTap: () {
              setState(() => _isFitFullRun = true);
              _mapController.requestFitFullRun();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildZoomControls(AppStrings s, bool isMobile) {
    final btnSize = isMobile ? 40.0 : 32.0;
    return Container(
      decoration: BoxDecoration(
        color: LabTheme.background.withOpacity(0.88),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: LabTheme.borderLight),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: s.lapInspectorZoomInTooltip,
            child: InkWell(
              key: const ValueKey('lap_inspector_zoom_in_btn'),
              onTap: () => _mapController.requestZoomDelta(0.8),
              child: SizedBox(
                width: btnSize,
                height: btnSize,
                child: const Icon(
                  Icons.add,
                  size: 17,
                  color: LabTheme.textPrimary,
                ),
              ),
            ),
          ),
          Container(
            width: btnSize,
            height: 1,
            color: LabTheme.border,
          ),
          Tooltip(
            message: s.lapInspectorZoomOutTooltip,
            child: InkWell(
              key: const ValueKey('lap_inspector_zoom_out_btn'),
              onTap: () => _mapController.requestZoomDelta(-0.8),
              child: SizedBox(
                width: btnSize,
                height: btnSize,
                child: const Icon(
                  Icons.remove,
                  size: 17,
                  color: LabTheme.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttributionBadge(MapTileStyle style) {
    return Container(
      key: const ValueKey('lap_inspector_map_attribution'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: LabTheme.background.withOpacity(0.80),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        style.attributionText,
        style: const TextStyle(
          color: LabTheme.textSecondary,
          fontSize: 9.0,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildLegend(AppStrings s, AppLocale locale) {
    final mode = widget.controller.mapColorMode;
    final items = mode == MapRouteColorMode.grade
        ? <(Color, String)>[
            (const Color(0xFF3B82F6), s.lapInspectorGradeSteepDown),
            (const Color(0xFF06B6D4), s.lapInspectorGradeModDown),
            (const Color(0xFF10B981), s.lapInspectorGradeFlat),
            (const Color(0xFFF59E0B), s.lapInspectorGradeModUp),
            (const Color(0xFFEF4444), s.lapInspectorGradeSteepUp),
          ]
        : _buildPaceLegendItems(s, locale);

    return Wrap(
      key: ValueKey('lap_inspector_legend_${mode.name}'),
      spacing: 10,
      runSpacing: 4,
      children: [
        for (final (color, label) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  color: LabTheme.textSecondary,
                  fontSize: 10.0,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
      ],
    );
  }

  List<(Color, String)> _buildPaceLegendItems(AppStrings s, AppLocale locale) {
    final bracket = widget.data.paceTargetBracket;
    final targetText = s.lapInspectorPaceTarget(
      bracket.runType.shortLabel(locale),
      _formatPace(bracket.fastTargetPaceSecPerKm),
      _formatPace(bracket.slowTargetPaceSecPerKm),
    );
    return [
      (const Color(0xFF94A3B8), s.lapInspectorPaceStop),
      (const Color(0xFF38BDF8), s.lapInspectorPaceBelow),
      (const Color(0xFF10B981), targetText),
      (const Color(0xFFF59E0B), s.lapInspectorPaceBrisk),
      (const Color(0xFFF43F5E), s.lapInspectorPaceSurge),
    ];
  }

  Widget _buildIndoorFallback(AppStrings s, double height) {
    return Container(
      key: const ValueKey('lap_inspector_indoor_fallback'),
      constraints: BoxConstraints(minHeight: height * 0.65),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: LabTheme.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.borderLight),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: LabTheme.cardSurfaceLight,
              shape: BoxShape.circle,
              border: Border.all(color: LabTheme.borderLight),
            ),
            child: const Icon(
              Icons.location_off_outlined,
              size: 24,
              color: LabTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: LabTheme.cardSurfaceLight,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: LabTheme.borderLight),
            ),
            child: Text(
              s.lapInspectorIndoorBadge,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: LabTheme.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            s.lapInspectorIndoorSubtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: LabTheme.textSecondary,
              fontSize: 11.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  static String _formatPace(double secPerKm) {
    if (secPerKm <= 0.0 || !secPerKm.isFinite) return '-';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final sec = totalSec % 60;
    return '$m:${sec.toString().padLeft(2, '0')}';
  }
}

class _SegmentedPillButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;

  const _SegmentedPillButton({
    super.key,
    required this.label,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? accentColor.withOpacity(0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? accentColor : LabTheme.textSecondary,
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
