import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/detected_hardware.dart';
import '../../l10n/app_strings.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';

Future<void> showHardwareDetailsDialogOrSheet(
  BuildContext context, {
  required DetectedHardwareProfile hardware,
  AppLocale locale = AppLocale.en,
}) {
  if (Responsive.isDesktop(context)) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        key: const ValueKey('hardware_details_dialog'),
        backgroundColor: LabTheme.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: LabTheme.borderLight, width: 1),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: _HardwareDetailsContent(
            hardware: hardware,
            locale: locale,
            isBottomSheet: false,
            onClose: () => Navigator.of(ctx).pop(),
          ),
        ),
      ),
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: LabTheme.cardSurface,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      side: BorderSide(color: LabTheme.borderLight, width: 1),
    ),
    builder: (ctx) => ConstrainedBox(
      key: const ValueKey('hardware_details_sheet'),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
      ),
      child: SafeArea(
        top: false,
        child: _HardwareDetailsContent(
          hardware: hardware,
          locale: locale,
          isBottomSheet: true,
          onClose: () => Navigator.of(ctx).pop(),
        ),
      ),
    ),
  );
}

class _HardwareDetailsContent extends StatelessWidget {
  final DetectedHardwareProfile hardware;
  final AppLocale locale;
  final bool isBottomSheet;
  final VoidCallback onClose;

  const _HardwareDetailsContent({
    required this.hardware,
    required this.locale,
    required this.isBottomSheet,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(locale);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isBottomSheet)
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 2),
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
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 10, 12),
          child: Row(
            children: [
              const Icon(
                Icons.memory,
                size: 20,
                color: LabTheme.primaryCyan,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  s.hwDetailsTitle,
                  style: const TextStyle(
                    color: LabTheme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('hardware_details_close_btn'),
                onPressed: onClose,
                tooltip: s.hwPlacementWarningDismiss,
                icon: const Icon(Icons.close, color: LabTheme.textSecondary),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: LabTheme.border),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildRecorderSection(s),
                const SizedBox(height: 12),
                _buildExternalSensorsSection(s),
                const SizedBox(height: 12),
                _buildHrAndPlacementSection(s),
                const SizedBox(height: 12),
                _buildStreamMatrixSection(s),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecorderSection(AppStrings s) {
    final rec = hardware.primaryRecorder;
    return _sectionBox(
      title: s.hwRecorderLabel,
      icon: rec.isSmartphone ? Icons.smartphone : Icons.watch,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rec.displayName,
            style: const TextStyle(
              color: LabTheme.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _metaChip(
                '${s.hwDetailsFormatLabel}: ${s.sourceFormatLabel(hardware.sourceFormat)}',
              ),
              if (rec.manufacturerName != null &&
                  rec.manufacturerName!.isNotEmpty)
                _metaChip(rec.manufacturerName!),
              if (rec.productId != null)
                _metaChip('Product ID ${rec.productId}'),
              if (rec.softwareVersion != null)
                _metaChip(
                  '${s.hwDetailsFirmwareLabel} ${rec.softwareVersion!.toStringAsFixed(2)}',
                ),
              if (rec.batteryLevelPercent != null)
                _metaChip(
                  '${s.hwDetailsBatteryLabel}: ${rec.batteryLevelPercent}%',
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExternalSensorsSection(AppStrings s) {
    final sensors = hardware.externalSensors;
    return _sectionBox(
      title: s.hwDetailsExternalSensorsTitle,
      icon: Icons.sensors,
      child: sensors.isEmpty
          ? Text(
              s.hwDetailsNoExternalSensors,
              style: const TextStyle(
                color: LabTheme.textMuted,
                fontSize: 12,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 0; i < sensors.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _buildExternalSensorRow(s, sensors[i]),
                ],
              ],
            ),
    );
  }

  Widget _buildExternalSensorRow(AppStrings s, DetectedDevice dev) {
    final protocolLabel = s.sensorProtocolLabel(dev.protocol);
    final batteryParts = <String>[];
    if (dev.batteryLevelPercent != null) {
      batteryParts.add('${dev.batteryLevelPercent}%');
    }
    if (dev.batteryStatus != null && dev.batteryStatus != 7) {
      batteryParts.add(s.fitBatteryStatusLabel(dev.batteryStatus));
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: LabTheme.cardSurface.withOpacity(0.75),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.border.withOpacity(0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                dev.role == DetectedDeviceRole.externalHrStrap
                    ? Icons.monitor_heart
                    : Icons.directions_run,
                size: 14,
                color: LabTheme.primaryCyan,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  dev.displayName,
                  style: const TextStyle(
                    color: LabTheme.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: LabTheme.primaryCyan.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(4),
                  border:
                      Border.all(color: LabTheme.primaryCyan.withOpacity(0.4)),
                ),
                child: Text(
                  protocolLabel,
                  style: const TextStyle(
                    color: LabTheme.primaryCyan,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (dev.productId != null)
                _metaChip('ID ${dev.productId}'),
              if (dev.softwareVersion != null)
                _metaChip(
                  '${s.hwDetailsFirmwareLabel} ${dev.softwareVersion!.toStringAsFixed(2)}',
                ),
              if (batteryParts.isNotEmpty)
                _metaChip(
                  '${s.hwDetailsBatteryLabel}: ${batteryParts.join(' • ')}',
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHrAndPlacementSection(AppStrings s) {
    final conf = hardware.placementConfidence;
    final Color pillColor;
    final Color pillBg;
    switch (conf) {
      case DetectedPlacementConfidence.verified:
        pillColor = LabTheme.optimalGreen;
        pillBg = LabTheme.optimalGreenBg;
      case DetectedPlacementConfidence.assumedUnknownFallback:
        pillColor = LabTheme.monitorAmber;
        pillBg = LabTheme.monitorAmberBg;
      case DetectedPlacementConfidence.noRunningDynamics:
        pillColor = LabTheme.textSecondary;
        pillBg = LabTheme.cardSurface;
    }

    return _sectionBox(
      title: s.hwDetailsPlacementTitle,
      icon: Icons.accessibility_new,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${s.hwDetailsHrSourceTitle}: ${s.hrSourceBannerLabel(hardware)}',
            style: const TextStyle(
              color: LabTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: pillBg.withOpacity(0.32),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: pillColor.withOpacity(0.65), width: 0.9),
            ),
            child: Text(
              s.placementBannerPill(hardware),
              style: TextStyle(
                color: pillColor,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            s.placementReasonDescription(hardware.placementReason),
            style: TextStyle(
              color: conf == DetectedPlacementConfidence.assumedUnknownFallback
                  ? LabTheme.monitorAmber
                  : LabTheme.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStreamMatrixSection(AppStrings s) {
    final streams = hardware.streams;
    final items = <(String, bool)>[
      ('gps', streams.hasGps),
      ('altitude', streams.hasAltitude),
      ('hr', streams.hasHeartRate),
      ('cadence', streams.hasCadence),
      ('power', streams.hasPower),
      ('gct', streams.hasStanceTime),
      ('vo', streams.hasVerticalOscillation),
      ('lr', streams.hasGctBalance),
    ];

    return _sectionBox(
      title: s.hwDetailsStreamsTitle,
      icon: Icons.ssid_chart,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item in items)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: item.$2
                    ? LabTheme.optimalGreenBg.withOpacity(0.28)
                    : LabTheme.cardSurface.withOpacity(0.6),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: item.$2
                      ? LabTheme.optimalGreen.withOpacity(0.55)
                      : LabTheme.border,
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    item.$2 ? Icons.check_circle : Icons.remove_circle_outline,
                    size: 13,
                    color: item.$2 ? LabTheme.optimalGreen : LabTheme.textMuted,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    s.telemetryStreamLabel(item.$1),
                    style: TextStyle(
                      color:
                          item.$2 ? LabTheme.textPrimary : LabTheme.textMuted,
                      fontSize: 11,
                      fontWeight: item.$2 ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _sectionBox({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight.withOpacity(0.55),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LabTheme.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: LabTheme.primaryCyan),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _metaChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: LabTheme.cardSurface,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: LabTheme.border, width: 0.8),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: LabTheme.textSecondary,
          fontSize: 10.5,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
