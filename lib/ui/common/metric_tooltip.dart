import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../domain/services/kpi_tooltip_builder.dart';
import '../../domain/services/split_tooltip_builder.dart';
import '../../l10n/app_strings.dart';
import '../theme/lab_theme.dart';
import 'responsive.dart';

/// Shared dark-lab scrollable modal bottom sheet for all scientific tooltips,
/// KPI cards, Health Score gauges, chart reading guides, and Tier 4 column headers
/// across all viewports (desktop, tablet, and mobile).
Future<void> showScientificBottomSheet({
  required BuildContext context,
  required Widget content,
  required AppLocale locale,
}) {
  final s = AppStrings.of(locale);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 680.0),
    backgroundColor: const Color(0xFF141923),
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      side: BorderSide(
        color: LabTheme.primaryCyan.withOpacity(0.45),
        width: 1.2,
      ),
    ),
    builder: (ctx) {
      final maxHeight = MediaQuery.sizeOf(ctx).height * 0.85;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
                child: Row(
                  children: [
                    const Expanded(child: SizedBox.shrink()),
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: LabTheme.borderLight,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          key: const ValueKey('scientific_sheet_close_btn'),
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(
                            Icons.close,
                            size: 16,
                            color: LabTheme.primaryCyan,
                          ),
                          label: Text(
                            s.mobileSheetCloseBtn,
                            style: const TextStyle(
                              color: LabTheme.primaryCyan,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: LabTheme.border),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  child: content,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

double _clampedCardWidth(BuildContext context, double preferredWidth) {
  final screenWidth = MediaQuery.sizeOf(context).width;
  return math.min(preferredWidth, math.max(220.0, screenWidth - 24.0));
}

/// Shared lightweight headerless 2-column table container used for both
/// Target & Interpretation zones and Symbols & Abbreviations legends.
Widget _buildLightweightTooltipTable({
  Key? tableKey,
  required List<TableRow> rows,
}) {
  return ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: Container(
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight.withOpacity(0.28),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: LabTheme.border.withOpacity(0.45),
          width: 0.7,
        ),
      ),
      child: Table(
        key: tableKey,
        columnWidths: const {
          0: IntrinsicColumnWidth(),
          1: FlexColumnWidth(),
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder.symmetric(
          inside: BorderSide(
            color: LabTheme.border.withOpacity(0.32),
            width: 0.6,
          ),
        ),
        children: rows,
      ),
    ),
  );
}

/// Structured row model for the Target & Interpretation table.
class _ZoneTableEntry {
  final Color dotColor;
  final String label;
  final String description;

  const _ZoneTableEntry({
    required this.dotColor,
    required this.label,
    required this.description,
  });
}

TableRow _buildZoneTableRow({
  required _ZoneTableEntry entry,
  required bool isBottomSheet,
}) {
  final double labelFontSize = isBottomSheet ? 11 : 10;
  final double descFontSize = isBottomSheet ? 11.5 : 10;
  final double vPad = isBottomSheet ? 6.0 : 4.5;

  return TableRow(
    children: [
      Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isBottomSheet ? 9 : 8,
          vertical: vPad,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: entry.dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              entry.label,
              style: TextStyle(
                color: entry.dotColor,
                fontWeight: FontWeight.w700,
                fontSize: labelFontSize,
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isBottomSheet ? 10 : 8,
          vertical: vPad,
        ),
        child: Text(
          entry.description,
          style: TextStyle(
            color: LabTheme.textPrimary,
            fontSize: descFontSize,
            fontWeight: FontWeight.w500,
            height: 1.32,
          ),
          softWrap: true,
        ),
      ),
    ],
  );
}

/// Parses pipe-delimited `🟢 ... | 🟡 ... | 🔴 ...` reading guide target strings
/// into clean structured rows for tabular presentation.
List<_ZoneTableEntry> _parseReadingGuideTargetZones(String raw) {
  final segments = raw
      .split('|')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  final rows = <_ZoneTableEntry>[];

  for (final seg in segments) {
    Color dotColor = LabTheme.primaryCyan;
    String cleaned = seg;
    if (cleaned.startsWith('🟢')) {
      dotColor = LabTheme.optimalGreen;
      cleaned = cleaned.substring('🟢'.length).trim();
    } else if (cleaned.startsWith('🟡')) {
      dotColor = LabTheme.monitorAmber;
      cleaned = cleaned.substring('🟡'.length).trim();
    } else if (cleaned.startsWith('🔴')) {
      dotColor = LabTheme.actionRed;
      cleaned = cleaned.substring('🔴'.length).trim();
    }

    final colonIdx = cleaned.indexOf(':');
    if (colonIdx <= 0) {
      rows.add(_ZoneTableEntry(
        dotColor: dotColor,
        label: '•',
        description: cleaned,
      ));
      continue;
    }

    String rawLabel = cleaned.substring(0, colonIdx).trim();
    String desc = cleaned.substring(colonIdx + 1).trim();

    // Move parenthetical run-type qualifiers out of the narrow zone column
    // (e.g. "Ottimale (Lungo / Lunghissimo (LL))" -> label "Ottimale", desc prefix)
    final parenIdx = rawLabel.indexOf('(');
    if (parenIdx > 0) {
      final qualifier = rawLabel.substring(parenIdx).trim();
      rawLabel = rawLabel.substring(0, parenIdx).trim();
      desc = '$qualifier — $desc';
    }

    rows.add(_ZoneTableEntry(
      dotColor: dotColor,
      label: rawLabel,
      description: desc,
    ));
  }

  return rows;
}

/// Click-triggered scientific MetricTooltip for KPI cards and Health Score gauges.
/// Never triggers on mouse-over; always opens the unified scrollable bottom sheet.
class MetricTooltip extends StatelessWidget {
  final String title;
  final String formula;
  final String explanation;
  final MetricTooltipSpec? spec;
  final AppLocale locale;
  final Widget child;

  const MetricTooltip({
    super.key,
    this.title = '',
    this.formula = '',
    this.explanation = '',
    this.spec,
    this.locale = AppLocale.en,
    required this.child,
  });

  Widget _buildCard({required bool isBottomSheet}) {
    if (spec != null) {
      return _KpiMetricTooltipCard(
        spec: spec!,
        locale: locale,
        isBottomSheet: isBottomSheet,
      );
    }
    return _SimpleMetricTooltipCard(
      title: title,
      formula: formula,
      explanation: explanation,
      isBottomSheet: isBottomSheet,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showScientificBottomSheet(
          context: context,
          locale: locale,
          content: _buildCard(isBottomSheet: true),
        ),
        child: child,
      ),
    );
  }
}

class _SimpleMetricTooltipCard extends StatelessWidget {
  final String title;
  final String formula;
  final String explanation;
  final bool isBottomSheet;

  const _SimpleMetricTooltipCard({
    required this.title,
    required this.formula,
    required this.explanation,
    this.isBottomSheet = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: LabTheme.primaryCyan,
            fontWeight: FontWeight.bold,
            fontSize: isBottomSheet ? 14 : 12.5,
          ),
        ),
        const SizedBox(height: 4),
        if (formula.isNotEmpty) ...[
          Text(
            'Formula: $formula',
            style: TextStyle(
              color: LabTheme.accentIndigo,
              fontFamily: 'Roboto',
              fontSize: isBottomSheet ? 11.5 : 10.5,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Text(
          explanation,
          style: TextStyle(
            color: LabTheme.textSecondary,
            fontSize: isBottomSheet ? 12.5 : 11,
            height: 1.4,
          ),
          softWrap: true,
        ),
      ],
    );

    if (isBottomSheet) {
      return SizedBox(width: double.infinity, child: content);
    }

    return Container(
      width: _clampedCardWidth(context, 340.0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: LabTheme.primaryCyan.withOpacity(0.45),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.6),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SingleChildScrollView(child: content),
    );
  }
}

class _KpiMetricTooltipCard extends StatelessWidget {
  final MetricTooltipSpec spec;
  final AppLocale locale;
  final bool isBottomSheet;

  const _KpiMetricTooltipCard({
    required this.spec,
    required this.locale,
    this.isBottomSheet = false,
  });

  @override
  Widget build(BuildContext context) {
    final isIt = locale == AppLocale.it;
    final zoneEntries = [
      _ZoneTableEntry(
        dotColor: LabTheme.optimalGreen,
        label: isIt ? 'Ottimale' : 'Optimal',
        description: spec.optimalRange,
      ),
      _ZoneTableEntry(
        dotColor: LabTheme.monitorAmber,
        label: isIt ? 'Monitorare' : 'Monitor',
        description: spec.monitorRange,
      ),
      _ZoneTableEntry(
        dotColor: LabTheme.actionRed,
        label: isIt ? 'Intervento' : 'Action Needed',
        description: spec.actionNeededRange,
      ),
    ];

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.analytics, size: 15, color: LabTheme.primaryCyan),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                spec.title.toUpperCase(),
                style: TextStyle(
                  color: LabTheme.primaryCyan,
                  fontWeight: FontWeight.w900,
                  fontSize: isBottomSheet ? 13 : 11.5,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
        if (spec.formula != null && spec.formula!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Formula: ${spec.formula!}',
            style: TextStyle(
              color: LabTheme.accentIndigo,
              fontFamily: 'Roboto',
              fontSize: isBottomSheet ? 11 : 10,
            ),
          ),
        ],
        const SizedBox(height: 8),
        const Divider(color: LabTheme.border, height: 1),
        const SizedBox(height: 8),

        // Section 1: What It Is
        Text(
          isIt ? '1. COS\'È' : '1. WHAT IT IS',
          style: const TextStyle(
            color: LabTheme.textMuted,
            fontWeight: FontWeight.bold,
            fontSize: 9.5,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          spec.whatItIs,
          style: TextStyle(
            color: LabTheme.textPrimary,
            fontSize: isBottomSheet ? 12 : 11,
            height: 1.38,
          ),
          softWrap: true,
        ),
        const SizedBox(height: 10),

        // Section 2: Running Impact
        Text(
          isIt ? '2. IMPATTO SULLA CORSA' : '2. RUNNING IMPACT',
          style: const TextStyle(
            color: LabTheme.monitorAmber,
            fontWeight: FontWeight.bold,
            fontSize: 9.5,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          spec.runningImpact,
          style: TextStyle(
            color: LabTheme.textSecondary,
            fontSize: isBottomSheet ? 12 : 11,
            height: 1.38,
          ),
          softWrap: true,
        ),
        const SizedBox(height: 10),

        // Section 3: 3-Zone Thresholds & Calibration Drivers (Tabular)
        Text(
          isIt ? '3. SOGLIE A 3 ZONE & PARAMETRI' : '3. 3-ZONE TARGETS & DRIVERS',
          style: const TextStyle(
            color: LabTheme.optimalGreen,
            fontWeight: FontWeight.bold,
            fontSize: 9.5,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 6),
        _buildLightweightTooltipTable(
          rows: [
            for (final e in zoneEntries)
              _buildZoneTableRow(entry: e, isBottomSheet: isBottomSheet),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1.5, right: 5),
              child: Icon(Icons.tune, size: 12, color: LabTheme.textMuted),
            ),
            Expanded(
              child: Text(
                '${isIt ? 'Determinato da: ' : 'Drivers: '}${spec.calibrationDrivers}',
                style: TextStyle(
                  color: LabTheme.textMuted,
                  fontSize: isBottomSheet ? 10.5 : 9.5,
                  fontStyle: FontStyle.italic,
                  height: 1.35,
                ),
                softWrap: true,
              ),
            ),
          ],
        ),
      ],
    );

    if (isBottomSheet) {
      return SizedBox(width: double.infinity, child: body);
    }

    return Container(
      width: _clampedCardWidth(context, 340.0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141923),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: LabTheme.primaryCyan.withOpacity(0.5),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.75),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SingleChildScrollView(child: body),
    );
  }
}

/// Click-triggered 3-part scientific header tooltip for Tier 4 (Chart 7B) columns.
/// Never triggers on mouse-over; always opens the unified scrollable bottom sheet.
class ScientificHeaderTooltip extends StatelessWidget {
  final SplitColumnTooltipSpec spec;
  final AppLocale locale;
  final bool isRightmost;

  const ScientificHeaderTooltip({
    super.key,
    required this.spec,
    required this.locale,
    this.isRightmost = false,
  });

  @override
  Widget build(BuildContext context) {
    final useTouch = Responsive.useTouchSheets(context);

    final headerLabel = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            spec.shortHeaderLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: LabTheme.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Icon(
          Icons.info_outline,
          size: 11,
          color: LabTheme.primaryCyan.withOpacity(0.9),
        ),
      ],
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showScientificBottomSheet(
          context: context,
          locale: locale,
          content: ScientificTooltipCard(
            spec: spec,
            locale: locale,
            isBottomSheet: true,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: useTouch ? 6 : 4),
          child: headerLabel,
        ),
      ),
    );
  }
}

class ScientificTooltipCard extends StatelessWidget {
  final SplitColumnTooltipSpec spec;
  final AppLocale locale;
  final bool isBottomSheet;

  const ScientificTooltipCard({
    super.key,
    required this.spec,
    required this.locale,
    this.isBottomSheet = false,
  });

  @override
  Widget build(BuildContext context) {
    final isIt = locale == AppLocale.it;
    final zoneEntries = <_ZoneTableEntry>[
      if (spec.optimalRange.isNotEmpty)
        _ZoneTableEntry(
          dotColor: LabTheme.optimalGreen,
          label: isIt ? 'Ottimale' : 'Optimal',
          description: spec.optimalRange,
        ),
      if (spec.monitorRange.isNotEmpty)
        _ZoneTableEntry(
          dotColor: LabTheme.monitorAmber,
          label: isIt ? 'Monitorare' : 'Monitor',
          description: spec.monitorRange,
        ),
      if (spec.actionNeededRange.isNotEmpty)
        _ZoneTableEntry(
          dotColor: LabTheme.actionRed,
          label: isIt ? 'Intervento' : 'Action Needed',
          description: spec.actionNeededRange,
        ),
    ];

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.science, size: 15, color: LabTheme.primaryCyan),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                spec.fullTitle.toUpperCase(),
                style: TextStyle(
                  color: LabTheme.primaryCyan,
                  fontWeight: FontWeight.w900,
                  fontSize: isBottomSheet ? 13 : 11.5,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Divider(color: LabTheme.border, height: 1),
        const SizedBox(height: 8),

        // Section 1: What It Is
        Text(
          isIt ? '1. COS\'È' : '1. WHAT IT IS',
          style: const TextStyle(
            color: LabTheme.textMuted,
            fontWeight: FontWeight.bold,
            fontSize: 9.5,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          spec.whatItIs,
          style: TextStyle(
            color: LabTheme.textPrimary,
            fontSize: isBottomSheet ? 12 : 11,
            height: 1.38,
          ),
          softWrap: true,
        ),
        const SizedBox(height: 10),

        // Section 2: Running Impact
        Text(
          isIt ? '2. IMPATTO SULLA CORSA' : '2. RUNNING IMPACT',
          style: const TextStyle(
            color: LabTheme.monitorAmber,
            fontWeight: FontWeight.bold,
            fontSize: 9.5,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          spec.runningImpact,
          style: TextStyle(
            color: LabTheme.textSecondary,
            fontSize: isBottomSheet ? 12 : 11,
            height: 1.38,
          ),
          softWrap: true,
        ),
        const SizedBox(height: 10),

        // Section 3: Your Dynamic Target with 3 Zones (Tabular)
        Text(
          isIt ? '3. IL TUO TARGET DINAMICO' : '3. YOUR DYNAMIC TARGET',
          style: const TextStyle(
            color: LabTheme.optimalGreen,
            fontWeight: FontWeight.bold,
            fontSize: 9.5,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 6),
        if (zoneEntries.isNotEmpty) ...[
          _buildLightweightTooltipTable(
            rows: [
              for (final e in zoneEntries)
                _buildZoneTableRow(entry: e, isBottomSheet: isBottomSheet),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1.5, right: 5),
              child: Icon(Icons.tune, size: 12, color: LabTheme.textMuted),
            ),
            Expanded(
              child: Text(
                '${isIt ? 'Determinato da: ' : 'Drivers: '}${spec.calibrationDrivers}',
                style: TextStyle(
                  color: LabTheme.textMuted,
                  fontSize: isBottomSheet ? 10.5 : 9.5,
                  fontStyle: FontStyle.italic,
                  height: 1.35,
                ),
                softWrap: true,
              ),
            ),
          ],
        ),
      ],
    );

    if (isBottomSheet) {
      return SizedBox(width: double.infinity, child: body);
    }

    return Container(
      width: _clampedCardWidth(context, 340.0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141923),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: LabTheme.primaryCyan.withOpacity(0.5),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.75),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SingleChildScrollView(child: body),
    );
  }
}

/// Click-triggered "How to Read This Chart" guide button for SectionCard headers.
/// Never triggers on mouse-over; always opens the unified scrollable bottom sheet.
class ChartInfoTooltip extends StatelessWidget {
  final ChartReadingGuideSpec spec;
  final AppLocale locale;

  const ChartInfoTooltip({
    super.key,
    required this.spec,
    this.locale = AppLocale.en,
  });

  @override
  Widget build(BuildContext context) {
    final isIt = locale == AppLocale.it;

    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: LabTheme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: LabTheme.primaryCyan.withOpacity(0.4),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.info_outline,
            size: 11,
            color: LabTheme.primaryCyan,
          ),
          const SizedBox(width: 4),
          Text(
            isIt ? 'Come leggere' : 'How to read',
            style: const TextStyle(
              color: LabTheme.primaryCyan,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showScientificBottomSheet(
          context: context,
          locale: locale,
          content: ChartReadingGuideCard(
            spec: spec,
            locale: locale,
            isBottomSheet: true,
          ),
        ),
        child: badge,
      ),
    );
  }
}

class ChartReadingGuideCard extends StatelessWidget {
  final ChartReadingGuideSpec spec;
  final AppLocale locale;
  final bool isBottomSheet;

  const ChartReadingGuideCard({
    super.key,
    required this.spec,
    required this.locale,
    this.isBottomSheet = false,
  });

  @override
  Widget build(BuildContext context) {
    final isIt = locale == AppLocale.it;
    final targetZones = _parseReadingGuideTargetZones(
      spec.targetAndInterpretation,
    );

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header: Tier Badge stacked above full-width Title
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: LabTheme.primaryCyan.withOpacity(0.18),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            spec.tierBadge,
            style: const TextStyle(
              color: LabTheme.primaryCyan,
              fontWeight: FontWeight.bold,
              fontSize: 9,
              letterSpacing: 0.6,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          spec.title.toUpperCase(),
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: isBottomSheet ? 13 : 11.5,
            letterSpacing: 0.4,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 8),
        const Divider(color: LabTheme.border, height: 1),
        const SizedBox(height: 8),

        // 1. What It Shows
        Text(
          isIt ? '1. COSA RIPORTA' : '1. WHAT IT SHOWS',
          style: const TextStyle(
            color: LabTheme.primaryCyan,
            fontWeight: FontWeight.bold,
            fontSize: 9.5,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          spec.whatItShows,
          style: TextStyle(
            color: LabTheme.textPrimary,
            fontSize: isBottomSheet ? 12 : 10.5,
            height: 1.35,
          ),
          softWrap: true,
        ),
        const SizedBox(height: 10),

        // 2. How to Read It
        Text(
          isIt ? '2. COME LEGGERLO' : '2. HOW TO READ IT',
          style: const TextStyle(
            color: LabTheme.monitorAmber,
            fontWeight: FontWeight.bold,
            fontSize: 9.5,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          spec.howToReadIt,
          style: TextStyle(
            color: LabTheme.textSecondary,
            fontSize: isBottomSheet ? 12 : 10.5,
            height: 1.35,
          ),
          softWrap: true,
        ),
        const SizedBox(height: 10),

        // 3. Target & Interpretation (Headerless lightweight table)
        Text(
          isIt
              ? '3. VALORI TARGET E INTERPRETAZIONE'
              : '3. TARGET & INTERPRETATION',
          style: const TextStyle(
            color: LabTheme.optimalGreen,
            fontWeight: FontWeight.bold,
            fontSize: 9.5,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 6),
        if (targetZones.isNotEmpty)
          _buildLightweightTooltipTable(
            tableKey: ValueKey('chart_guide_target_table_${spec.chartId}'),
            rows: [
              for (final entry in targetZones)
                _buildZoneTableRow(
                  entry: entry,
                  isBottomSheet: isBottomSheet,
                ),
            ],
          )
        else
          Text(
            spec.targetAndInterpretation,
            style: TextStyle(
              color: LabTheme.optimalGreen,
              fontSize: isBottomSheet ? 11.5 : 10,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
            softWrap: true,
          ),

        // 4. Symbols & Abbreviations Legend (Headerless lightweight table)
        if (spec.symbolsLegend.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Divider(color: LabTheme.border, height: 1),
          const SizedBox(height: 8),
          Text(
            isIt
                ? '4. LEGENDA SIGLE E SIMBOLI'
                : '4. SYMBOLS & ABBREVIATIONS',
            style: const TextStyle(
              color: LabTheme.accentIndigo,
              fontWeight: FontWeight.bold,
              fontSize: 9.5,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 6),
          _buildLightweightTooltipTable(
            tableKey: ValueKey('chart_guide_legend_table_${spec.chartId}'),
            rows: [
              for (final item in spec.symbolsLegend)
                TableRow(
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isBottomSheet ? 9 : 8,
                        vertical: isBottomSheet ? 5.5 : 4.5,
                      ),
                      child: Text(
                        item.symbol,
                        style: TextStyle(
                          color: LabTheme.primaryCyan,
                          fontSize: isBottomSheet ? 10.5 : 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isBottomSheet ? 10 : 8,
                        vertical: isBottomSheet ? 5.5 : 4.5,
                      ),
                      child: Text(
                        item.meaning,
                        style: TextStyle(
                          color: LabTheme.textSecondary,
                          fontSize: isBottomSheet ? 11.5 : 10,
                          height: 1.3,
                        ),
                        softWrap: true,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ],
    );

    if (isBottomSheet) {
      return SizedBox(width: double.infinity, child: body);
    }

    return Container(
      width: _clampedCardWidth(context, 440.0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141923),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: LabTheme.primaryCyan.withOpacity(0.6),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.8),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SingleChildScrollView(child: body),
    );
  }
}
