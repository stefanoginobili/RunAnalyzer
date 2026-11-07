import 'package:flutter/material.dart';
import '../theme/lab_theme.dart';

class MetricTooltip extends StatelessWidget {
  final String title;
  final String formula;
  final String explanation;
  final Widget child;

  const MetricTooltip({
    super.key,
    required this.title,
    required this.formula,
    required this.explanation,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      preferBelow: false,
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.primaryCyan.withOpacity(0.4), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      richMessage: TextSpan(
        children: [
          TextSpan(
            text: '$title\n',
            style: const TextStyle(
              color: LabTheme.primaryCyan,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          TextSpan(
            text: 'Formula: $formula\n\n',
            style: const TextStyle(
              color: LabTheme.accentIndigo,
              fontFamily: 'monospace',
              fontSize: 11,
            ),
          ),
          TextSpan(
            text: explanation,
            style: const TextStyle(
              color: LabTheme.textSecondary,
              fontSize: 11.5,
              height: 1.3,
            ),
          ),
        ],
      ),
      child: child,
    );
  }
}
