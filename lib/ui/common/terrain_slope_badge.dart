import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/editable_lap.dart';
import '../../l10n/app_strings.dart';

/// Shared font-safe 5-tier terrain slope badge rendering strictly Material
/// icons (`keyboard_double_arrow_up`, `trending_up`, `trending_flat`,
/// `trending_down`, `keyboard_double_arrow_down`) with zero raw Unicode arrow
/// glyphs so headless Docker PNGs never show `▯` boxes (§19.3).
class TerrainSlopeBadge extends StatelessWidget {
  final LapTerrainCategory category;
  final AppLocale locale;
  final double? avgGradePercent;
  final bool compact;

  const TerrainSlopeBadge({
    super.key,
    required this.category,
    required this.locale,
    this.avgGradePercent,
    this.compact = false,
  });

  static IconData iconFor(LapTerrainCategory category) {
    switch (category) {
      case LapTerrainCategory.steepClimb:
        return Icons.keyboard_double_arrow_up;
      case LapTerrainCategory.gentleClimb:
        return Icons.trending_up;
      case LapTerrainCategory.flat:
        return Icons.trending_flat;
      case LapTerrainCategory.gentleDescent:
        return Icons.trending_down;
      case LapTerrainCategory.steepDescent:
        return Icons.keyboard_double_arrow_down;
    }
  }

  static Color colorFor(LapTerrainCategory category) {
    switch (category) {
      case LapTerrainCategory.steepClimb:
        return const Color(0xFFF97316); // Vivid Coral-Orange
      case LapTerrainCategory.gentleClimb:
        return const Color(0xFFFBBF24); // Warm Amber
      case LapTerrainCategory.flat:
        return const Color(0xFF94A3B8); // Muted Slate
      case LapTerrainCategory.gentleDescent:
        return const Color(0xFF38BDF8); // Sky Cyan
      case LapTerrainCategory.steepDescent:
        return const Color(0xFF818CF8); // Bright Indigo
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(locale);
    final color = colorFor(category);
    final label = s.terrainTagLabel(category);
    final gradeText = _formatSignedGrade(avgGradePercent);
    final text = gradeText != null ? '$label $gradeText' : label;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5.5 : 7.0,
        vertical: compact ? 1.5 : 2.5,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: color.withOpacity(0.55),
          width: 0.85,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            iconFor(category),
            size: compact ? 12.0 : 13.5,
            color: color,
          ),
          const SizedBox(width: 3.5),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: compact ? 9.5 : 10.0,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String? _formatSignedGrade(double? avgGradePercent) {
    if (avgGradePercent == null || !avgGradePercent.isFinite) return null;
    final rounded = avgGradePercent.abs() < 0.05 ? 0.0 : avgGradePercent;
    final sign = rounded > 0.0 ? '+' : '';
    return '($sign${rounded.toStringAsFixed(1)}%)';
  }
}
