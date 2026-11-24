import 'coaching_insight.dart';

class DynamicTargetBand {
  final double? optimalMin;
  final double? optimalMax;
  final double? monitorMin;
  final double? monitorMax;
  final String unit;
  final bool isHigherBetter;
  final bool isLowerBetter;

  const DynamicTargetBand({
    this.optimalMin,
    this.optimalMax,
    this.monitorMin,
    this.monitorMax,
    this.unit = '',
    this.isHigherBetter = false,
    this.isLowerBetter = false,
  });

  MetricStatusZone evaluate(double value) {
    if (isLowerBetter && optimalMax != null) {
      if (value <= optimalMax!) return MetricStatusZone.optimal;
      if (monitorMax != null && value <= monitorMax!) return MetricStatusZone.monitor;
      return MetricStatusZone.actionNeeded;
    }

    if (isHigherBetter && optimalMin != null) {
      if (value >= optimalMin!) return MetricStatusZone.optimal;
      if (monitorMin != null && value >= monitorMin!) return MetricStatusZone.monitor;
      return MetricStatusZone.actionNeeded;
    }

    // Two-sided band
    if (optimalMin != null && optimalMax != null) {
      if (value >= optimalMin! && value <= optimalMax!) return MetricStatusZone.optimal;
      final mMin = monitorMin ?? optimalMin!;
      final mMax = monitorMax ?? optimalMax!;
      if (value >= mMin && value <= mMax) return MetricStatusZone.monitor;
      return MetricStatusZone.actionNeeded;
    }

    return MetricStatusZone.optimal;
  }

  String formatOptimal({int precision = 1}) {
    if (isLowerBetter && optimalMax != null) {
      return '<= ${optimalMax!.toStringAsFixed(precision)}${unit.isNotEmpty ? ' $unit' : ''}';
    }
    if (isHigherBetter && optimalMin != null) {
      return '>= ${optimalMin!.toStringAsFixed(precision)}${unit.isNotEmpty ? ' $unit' : ''}';
    }
    if (optimalMin != null && optimalMax != null) {
      return '${optimalMin!.toStringAsFixed(precision)} – ${optimalMax!.toStringAsFixed(precision)}${unit.isNotEmpty ? ' $unit' : ''}';
    }
    return 'Optimal';
  }
}
