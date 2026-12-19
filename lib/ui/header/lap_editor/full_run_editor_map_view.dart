import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/models/lap_editor_map_data.dart';
import '../../../domain/models/lap_inspector_data.dart';
import '../../../domain/services/lap_editor_map_service.dart';
import '../../../domain/services/signal_cleaner.dart';
import '../../../l10n/app_strings.dart';
import '../../common/map_route_painting.dart';
import '../../common/responsive.dart';
import '../../common/slippy_tile_canvas.dart';
import '../../theme/lab_theme.dart';
import 'lap_editor_draft_controller.dart';

/// Draft-reactive full-run read-only GPS map for `LapPhaseMapEditorModal` (§13.4 & §14.4).
class FullRunEditorMapView extends StatefulWidget {
  final LapEditorDraftController draft;
  final SlippyMapController? mapController;

  const FullRunEditorMapView({
    super.key,
    required this.draft,
    this.mapController,
  });

  @override
  State<FullRunEditorMapView> createState() => _FullRunEditorMapViewState();
}

class _FullRunEditorMapViewState extends State<FullRunEditorMapView> {
  late SlippyMapController _mapController;
  late bool _ownsController;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  void _initController() {
    if (widget.mapController != null) {
      _mapController = widget.mapController!;
      _ownsController = false;
    } else {
      _mapController = SlippyMapController();
      _ownsController = true;
    }
  }

  @override
  void didUpdateWidget(covariant FullRunEditorMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mapController != widget.mapController) {
      if (_ownsController) {
        _mapController.dispose();
      }
      _initController();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _mapController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final snapshot = draft.mapSnapshot;
    final s = AppStrings.of(draft.locale);
    final isMobile = Responsive.isMobile(context);

    if (!snapshot.hasValidGpsTrack) {
      return Container(
        key: const ValueKey('lap_editor_map_indoor_fallback'),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        decoration: BoxDecoration(
          color: LabTheme.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: LabTheme.borderLight),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                  size: 22,
                  color: LabTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: LabTheme.cardSurfaceLight,
                  borderRadius: BorderRadius.circular(6),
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
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(
                  s.lapModalIndoorSubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: LabTheme.textSecondary,
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      key: const ValueKey('lap_editor_map_view'),
      decoration: BoxDecoration(
        color: LabTheme.background,
        borderRadius: BorderRadius.circular(10),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LabTheme.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxAttrWidth = (constraints.maxWidth - 62.0).clamp(80.0, 520.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              SlippyTileCanvas(
                initialBounds: snapshot.fullRunBounds,
                fitResetToken: draft.prepared.rawActivity.fileName,
                fitPrimaryBounds: () => snapshot.fullRunBounds,
                fitFullRunBounds: () => snapshot.fullRunBounds,
                tileStyle: draft.mapTileStyle,
                controller: _mapController,
                routePainterBuilder: (zoom, topLeftWorldX, topLeftWorldY) =>
                    _FullRunDraftRoutePainter(
                  snapshot: snapshot,
                  selectedLapIndex: draft.selectedLapIndex,
                  zoom: zoom,
                  topLeftWorldX: topLeftWorldX,
                  topLeftWorldY: topLeftWorldY,
                ),
                beaconPainterBuilder: (zoom, topLeftWorldX, topLeftWorldY) =>
                    _FullRunCursorBeaconPainter(
                  records: draft.prepared.fullCleanedRecords,
                  cursorDistanceM: draft.cursorDistanceM,
                  zoom: zoom,
                  topLeftWorldX: topLeftWorldX,
                  topLeftWorldY: topLeftWorldY,
                ),
              ),
              // Top-Left Basemap Style Switcher
              Positioned(
                top: 8,
                left: 8,
                child: _buildStyleSwitcher(s, draft),
              ),
              // Top-Right Fit All Button
              Positioned(
                top: 8,
                right: 8,
                child: _buildFitAllButton(s),
              ),
              // Bottom-Right +/- Zoom Controls
              Positioned(
                bottom: 8,
                right: 8,
                child: _buildZoomControls(s, isMobile),
              ),
              // Bottom-Left Attribution & Local Privacy Note
              Positioned(
                bottom: 8,
                left: 8,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxAttrWidth),
                  child: Container(
                    key: const ValueKey('lap_editor_map_attribution'),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: LabTheme.background.withOpacity(0.84),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: LabTheme.border),
                    ),
                    child: Text(
                      isMobile
                          ? draft.mapTileStyle.attributionText
                          : '${draft.mapTileStyle.attributionText} • ${s.lapInspectorLocalPrivacyNote}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: LabTheme.textSecondary,
                        fontSize: 9.0,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStyleSwitcher(AppStrings s, LapEditorDraftController draft) {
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
          for (final style in MapTileStyle.values)
            Tooltip(
              message: s.lapInspectorTileTooltip(style),
              child: InkWell(
                key: ValueKey('lap_editor_map_style_${style.name}'),
                borderRadius: BorderRadius.circular(5),
                onTap: () => draft.setMapTileStyle(style),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: draft.mapTileStyle == style
                        ? LabTheme.primaryCyan.withOpacity(0.20)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    s.lapInspectorTileLabel(style),
                    style: TextStyle(
                      color: draft.mapTileStyle == style
                          ? LabTheme.primaryCyan
                          : LabTheme.textSecondary,
                      fontSize: 10.5,
                      fontWeight: draft.mapTileStyle == style
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFitAllButton(AppStrings s) {
    return InkWell(
      key: const ValueKey('lap_editor_map_fit_all'),
      borderRadius: BorderRadius.circular(7),
      onTap: () => _mapController.requestFitFullRun(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: LabTheme.background.withOpacity(0.88),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: LabTheme.borderLight),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.fit_screen_outlined,
              size: 13,
              color: LabTheme.primaryCyan,
            ),
            const SizedBox(width: 4),
            Text(
              s.lapModalFitAllBtn,
              style: const TextStyle(
                color: LabTheme.textPrimary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildZoomControls(AppStrings s, bool isMobile) {
    final btnSize = isMobile ? 38.0 : 30.0;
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
              key: const ValueKey('lap_editor_map_zoom_in'),
              onTap: () => _mapController.requestZoomDelta(0.8),
              child: SizedBox(
                width: btnSize,
                height: btnSize,
                child: const Icon(
                  Icons.add,
                  size: 16,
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
              key: const ValueKey('lap_editor_map_zoom_out'),
              onTap: () => _mapController.requestZoomDelta(-0.8),
              child: SizedBox(
                width: btnSize,
                height: btnSize,
                child: const Icon(
                  Icons.remove,
                  size: 16,
                  color: LabTheme.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FullRunDraftRoutePainter extends CustomPainter {
  final LapEditorMapSnapshot snapshot;
  final int? selectedLapIndex;
  final double zoom;
  final double topLeftWorldX;
  final double topLeftWorldY;

  const _FullRunDraftRoutePainter({
    required this.snapshot,
    required this.selectedLapIndex,
    required this.zoom,
    required this.topLeftWorldX,
    required this.topLeftWorldY,
  });

  Offset _project(double latDeg, double lonDeg) =>
      MapRoutePainting.projectLatLon(
        latDeg,
        lonDeg,
        zoom: zoom,
        topLeftWorldX: topLeftWorldX,
        topLeftWorldY: topLeftWorldY,
      );

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Excluded draft laps — muted dashed slate
    final excludedPaint = Paint()
      ..color = const Color(0xFF64748B).withOpacity(0.38)
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final seg in snapshot.segments) {
      if (seg.isIncluded) continue;
      for (final sub in seg.subSegments) {
        MapRoutePainting.drawDashedPolyline(
          canvas,
          sub,
          excludedPaint,
          zoom: zoom,
          topLeftWorldX: topLeftWorldX,
          topLeftWorldY: topLeftWorldY,
        );
      }
    }

    // 2. Included draft laps — dark casing + solid phase color (+1.0 px spotlight on selected lap)
    for (final seg in snapshot.segments) {
      if (!seg.isIncluded) continue;
      final isSelected = seg.lapIndex == selectedLapIndex;
      final casingPaint = Paint()
        ..color = LabTheme.background.withOpacity(0.85)
        ..strokeWidth = isSelected ? 7.4 : 6.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final corePaint = Paint()
        ..color = MapRoutePainting.phaseColor(seg.phase)
        ..strokeWidth = isSelected ? 4.8 : 3.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      for (final sub in seg.subSegments) {
        MapRoutePainting.drawSolidPolyline(
          canvas,
          sub,
          casingPaint,
          zoom: zoom,
          topLeftWorldX: topLeftWorldX,
          topLeftWorldY: topLeftWorldY,
        );
        MapRoutePainting.drawSolidPolyline(
          canvas,
          sub,
          corePaint,
          zoom: zoom,
          topLeftWorldX: topLeftWorldX,
          topLeftWorldY: topLeftWorldY,
        );
      }
    }

    // If selected lap is excluded, gently spotlight it with solid thin casing so user still sees where it lies
    if (selectedLapIndex != null) {
      for (final seg in snapshot.segments) {
        if (seg.lapIndex == selectedLapIndex && !seg.isIncluded) {
          final spotlightPaint = Paint()
            ..color = Colors.white.withOpacity(0.55)
            ..strokeWidth = 3.0
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round;
          for (final sub in seg.subSegments) {
            MapRoutePainting.drawSolidPolyline(
              canvas,
              sub,
              spotlightPaint,
              zoom: zoom,
              topLeftWorldX: topLeftWorldX,
              topLeftWorldY: topLeftWorldY,
            );
          }
          break;
        }
      }
    }

    // 3. Interior lap boundary markers
    for (final pin in snapshot.interiorBoundaryPins) {
      final pos = _project(pin.latDeg, pin.lonDeg);
      final touchesSelected = selectedLapIndex != null &&
          (pin.leftLapIndex == selectedLapIndex ||
              pin.rightLapIndex == selectedLapIndex);
      final r = touchesSelected ? 4.8 : 3.6;
      canvas.drawCircle(
        pos,
        r + 1.4,
        Paint()..color = LabTheme.background,
      );
      canvas.drawCircle(
        pos,
        r,
        Paint()
          ..color = touchesSelected
              ? LabTheme.primaryCyan
              : Colors.white.withOpacity(0.92),
      );
    }

    // 4. Start (A) & Finish (B) markers
    final startPin = snapshot.startPin;
    final endPin = snapshot.endPin;
    Offset? posA;
    if (startPin != null) {
      posA = _project(startPin.latitudeDeg, startPin.longitudeDeg);
      MapRoutePainting.drawPinBadge(
        canvas,
        posA,
        'A',
        LabTheme.optimalGreen,
        radius: 10.0,
      );
    }
    if (endPin != null) {
      var posB = _project(endPin.latitudeDeg, endPin.longitudeDeg);
      if (posA != null && (posB - posA).distance < 20.0) {
        posB += const Offset(14.0, -10.0);
      }
      MapRoutePainting.drawPinBadge(
        canvas,
        posB,
        'B',
        LabTheme.actionRed,
        radius: 10.0,
      );
    }
  }

  @override
  bool shouldRepaint(_FullRunDraftRoutePainter oldDelegate) {
    return snapshot != oldDelegate.snapshot ||
        selectedLapIndex != oldDelegate.selectedLapIndex ||
        zoom != oldDelegate.zoom ||
        topLeftWorldX != oldDelegate.topLeftWorldX ||
        topLeftWorldY != oldDelegate.topLeftWorldY;
  }
}

class _FullRunCursorBeaconPainter extends CustomPainter {
  final List<CleanedRecordData> records;
  final ValueListenable<double?> cursorDistanceM;
  final double zoom;
  final double topLeftWorldX;
  final double topLeftWorldY;

  _FullRunCursorBeaconPainter({
    required this.records,
    required this.cursorDistanceM,
    required this.zoom,
    required this.topLeftWorldX,
    required this.topLeftWorldY,
  }) : super(repaint: cursorDistanceM);

  @override
  void paint(Canvas canvas, Size size) {
    final distM = cursorDistanceM.value;
    if (distM == null) return;
    final pt = LapEditorMapService.resolveGpsAtDistance(records, distM);
    if (pt == null) return;
    final center = MapRoutePainting.projectLatLon(
      pt.latDeg,
      pt.lonDeg,
      zoom: zoom,
      topLeftWorldX: topLeftWorldX,
      topLeftWorldY: topLeftWorldY,
    );
    MapRoutePainting.drawCursorBeacon(canvas, center);
  }

  @override
  bool shouldRepaint(_FullRunCursorBeaconPainter oldDelegate) {
    return records != oldDelegate.records ||
        cursorDistanceM != oldDelegate.cursorDistanceM ||
        zoom != oldDelegate.zoom ||
        topLeftWorldX != oldDelegate.topLeftWorldX ||
        topLeftWorldY != oldDelegate.topLeftWorldY;
  }
}
