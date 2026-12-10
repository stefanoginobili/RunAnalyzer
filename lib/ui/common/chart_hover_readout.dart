import 'package:flutter/material.dart';

import '../theme/lab_theme.dart';

/// A single key-value metric item rendered inside [ChartHoverReadoutBar].
class ChartReadoutToken {
  final String label;
  final String value;
  final Color color;
  final Key? valueKey;

  const ChartReadoutToken({
    required this.label,
    required this.value,
    this.color = LabTheme.primaryCyan,
    this.valueKey,
  });
}

/// Shared live cursor/touch readout strip used across Tier 3 analytical charts.
///
/// Always occupies a consistent compact height to prevent vertical layout shift
/// when the pointer enters or exits the chart canvas.
class ChartHoverReadoutBar extends StatelessWidget {
  final Key? barKey;
  final String idleHint;
  final List<ChartReadoutToken> tokens;
  final bool isCompact;

  const ChartHoverReadoutBar({
    super.key,
    this.barKey,
    required this.idleHint,
    required this.tokens,
    this.isCompact = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool isActive = tokens.isNotEmpty;

    return Container(
      key: barKey,
      alignment: Alignment.centerLeft,
      constraints: BoxConstraints(minHeight: isCompact ? 48.0 : 34.0),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 12,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isActive
              ? LabTheme.primaryCyan.withOpacity(0.45)
              : LabTheme.border,
        ),
      ),
      child: isActive
          ? Wrap(
              spacing: isCompact ? 10 : 14,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final t in tokens) _buildToken(t),
              ],
            )
          : Row(
              children: [
                const Icon(
                  Icons.touch_app_outlined,
                  size: 13,
                  color: LabTheme.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    idleHint,
                    style: const TextStyle(
                      color: LabTheme.textMuted,
                      fontSize: 10.5,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildToken(ChartReadoutToken token) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (token.label.isNotEmpty)
          Text(
            '${token.label}: ',
            style: const TextStyle(
              color: LabTheme.textMuted,
              fontSize: 10.5,
            ),
          ),
        Flexible(
          child: Text(
            token.value,
            key: token.valueKey,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: token.color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

/// Formats pace in seconds per kilometer as `m:ss/km` (or `-` if invalid).
String formatChartPace(double? secPerKm) {
  if (secPerKm == null || secPerKm <= 0.0 || !secPerKm.isFinite) return '-';
  final totalSec = secPerKm.round();
  final m = totalSec ~/ 60;
  final s = totalSec % 60;
  return '$m:${s.toString().padLeft(2, '0')}/km';
}
