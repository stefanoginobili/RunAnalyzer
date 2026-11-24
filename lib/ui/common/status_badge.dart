import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/coaching_insight.dart';
import '../theme/lab_theme.dart';

class StatusBadge extends StatelessWidget {
  final MetricStatusZone zone;
  final String? customLabel;
  final AppLocale locale;

  const StatusBadge({
    super.key,
    required this.zone,
    this.customLabel,
    this.locale = AppLocale.en,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    Color border;

    String text;
    if (customLabel != null) {
      text = customLabel!;
    } else {
      switch (zone) {
        case MetricStatusZone.optimal:
          text = locale == AppLocale.it ? 'Ottimale' : 'Optimal';
          break;
        case MetricStatusZone.monitor:
          text = locale == AppLocale.it ? 'Monitorare' : 'Monitor';
          break;
        case MetricStatusZone.actionNeeded:
          text = locale == AppLocale.it ? 'Intervento' : 'Action Needed';
          break;
      }
    }

    switch (zone) {
      case MetricStatusZone.optimal:
        bg = LabTheme.optimalGreenBg.withOpacity(0.4);
        fg = LabTheme.optimalGreen;
        border = LabTheme.optimalGreen.withOpacity(0.6);
        break;
      case MetricStatusZone.monitor:
        bg = LabTheme.monitorAmberBg.withOpacity(0.4);
        fg = LabTheme.monitorAmber;
        border = LabTheme.monitorAmber.withOpacity(0.6);
        break;
      case MetricStatusZone.actionNeeded:
        bg = LabTheme.actionRedBg.withOpacity(0.4);
        fg = LabTheme.actionRed;
        border = LabTheme.actionRed.withOpacity(0.6);
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border, width: 0.8),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: fg,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
