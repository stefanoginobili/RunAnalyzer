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
/// KPI cards, Health Score gauges, chart reading guides, and Tier 4 column headers.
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
    backgroundColor: const Color(0xFF141923),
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

/// Helper to compute dynamic viewport edge clamping for desktop hover tooltips.
Offset _calculateClampedOffset(
  BuildContext context, {
  double tooltipWidth = 340.0,
  double defaultYOffset = 24.0,
}) {
  final renderBox = context.findRenderObject() as RenderBox?;
  if (renderBox == null || !renderBox.hasSize) return Offset(0, defaultYOffset);

  final globalPos = renderBox.localToGlobal(Offset.zero);
  final screenSize = MediaQuery.sizeOf(context);

  double dx = 0.0;
  // If tooltip right edge goes beyond screen width - 16
  if (globalPos.dx + tooltipWidth > screenSize.width - 16.0) {
    dx = (screenSize.width - 16.0) - (globalPos.dx + tooltipWidth);
  }
  // If tooltip left edge goes to the left of 16
  if (globalPos.dx + dx < 16.0) {
    dx = 16.0 - globalPos.dx;
  }

  return Offset(dx, defaultYOffset);
}

double _clampedPopoverWidth(BuildContext context, double preferredWidth) {
  final screenWidth = MediaQuery.sizeOf(context).width;
  return math.min(preferredWidth, math.max(220.0, screenWidth - 32.0));
}

/// Non-blocking pointer-transparent MetricTooltip using OverlayPortal + IgnorePointer
/// on desktop (>= 1024 px), plus tap-triggered scrollable bottom sheet on touch (< 1024 px).
class MetricTooltip extends StatefulWidget {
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

  @override
  State<MetricTooltip> createState() => _MetricTooltipState();
}

class _MetricTooltipState extends State<MetricTooltip> {
  final OverlayPortalController _portalController = OverlayPortalController();
  final LayerLink _layerLink = LayerLink();

  Widget _buildCard({required bool isBottomSheet}) {
    if (widget.spec != null) {
      return _KpiMetricTooltipCard(
        spec: widget.spec!,
        locale: widget.locale,
        isBottomSheet: isBottomSheet,
      );
    }
    return _SimpleMetricTooltipCard(
      title: widget.title,
      formula: widget.formula,
      explanation: widget.explanation,
      isBottomSheet: isBottomSheet,
    );
  }

  @override
  Widget build(BuildContext context) {
    final useTouch = Responsive.useTouchSheets(context);

    return CompositedTransformTarget(
      link: _layerLink,
      child: OverlayPortal(
        controller: _portalController,
        overlayChildBuilder: (context) {
          final width = _clampedPopoverWidth(context, 340.0);
          final clampedOffset = _calculateClampedOffset(
            context,
            tooltipWidth: width,
            defaultYOffset: -8.0,
          );

          return CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.topCenter,
            followerAnchor: Alignment.bottomCenter,
            offset: clampedOffset,
            child: IgnorePointer(
              ignoring: true,
              child: UnconstrainedBox(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: width,
                  child: _buildCard(isBottomSheet: false),
                ),
              ),
            ),
          );
        },
        child: MouseRegion(
          onEnter: (_) => _portalController.show(),
          onExit: (_) => _portalController.hide(),
          child: useTouch
              ? GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    _portalController.hide();
                    showScientificBottomSheet(
                      context: context,
                      locale: widget.locale,
                      content: _buildCard(isBottomSheet: true),
                    );
                  },
                  child: widget.child,
                )
              : widget.child,
        ),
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
      margin: const EdgeInsets.symmetric(horizontal: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.primaryCyan.withOpacity(0.4), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.6),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: content,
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

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title
        Row(
          children: [
            const Icon(Icons.analytics, size: 15, color: LabTheme.primaryCyan),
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

        // Section 3: 3-Zone Thresholds & Calibration Drivers
        Text(
          isIt ? '3. SOGLIE A 3 ZONE & PARAMETRI' : '3. 3-ZONE TARGETS & DRIVERS',
          style: const TextStyle(
            color: LabTheme.optimalGreen,
            fontWeight: FontWeight.bold,
            fontSize: 9.5,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 5),
        _buildZoneRow(
          dotColor: LabTheme.optimalGreen,
          label: isIt ? 'Ottimale:' : 'Optimal:',
          range: spec.optimalRange,
          fontSize: isBottomSheet ? 11 : 10,
        ),
        const SizedBox(height: 4),
        _buildZoneRow(
          dotColor: LabTheme.monitorAmber,
          label: isIt ? 'Monitorare:' : 'Monitor:',
          range: spec.monitorRange,
          fontSize: isBottomSheet ? 11 : 10,
        ),
        const SizedBox(height: 4),
        _buildZoneRow(
          dotColor: LabTheme.actionRed,
          label: isIt ? 'Intervento:' : 'Action Needed:',
          range: spec.actionNeededRange,
          fontSize: isBottomSheet ? 11 : 10,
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141923),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LabTheme.primaryCyan.withOpacity(0.5), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.75),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: body,
    );
  }
}

Widget _buildZoneRow({
  required Color dotColor,
  required String label,
  required String range,
  double fontSize = 10,
}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        margin: EdgeInsets.only(top: fontSize > 10.5 ? 5 : 4, right: 6),
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
      ),
      Text(
        label,
        style: TextStyle(
          color: dotColor,
          fontWeight: FontWeight.bold,
          fontSize: fontSize,
        ),
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          range,
          style: TextStyle(
            color: LabTheme.textPrimary,
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
            height: 1.35,
          ),
          softWrap: true,
        ),
      ),
    ],
  );
}

/// 3-part scientific header tooltip specifically engineered for Tier 4 (Chart 7B) columns.
/// Preserves desktop hover popovers (`>= 1024 px`) and opens scrollable bottom sheets on tap (`< 1024 px`).
class ScientificHeaderTooltip extends StatefulWidget {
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
  State<ScientificHeaderTooltip> createState() => _ScientificHeaderTooltipState();
}

class _ScientificHeaderTooltipState extends State<ScientificHeaderTooltip> {
  final OverlayPortalController _portalController = OverlayPortalController();
  final LayerLink _layerLink = LayerLink();

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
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

    return CompositedTransformTarget(
      link: _layerLink,
      child: OverlayPortal(
        controller: _portalController,
        overlayChildBuilder: (context) {
          final width = _clampedPopoverWidth(context, 340.0);
          final clampedOffset = _calculateClampedOffset(
            context,
            tooltipWidth: width,
            defaultYOffset: 26.0,
          );

          return CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: clampedOffset,
            child: IgnorePointer(
              ignoring: true,
              child: UnconstrainedBox(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: ScientificTooltipCard(
                    spec: spec,
                    locale: widget.locale,
                  ),
                ),
              ),
            ),
          );
        },
        child: MouseRegion(
          onEnter: (_) => _portalController.show(),
          onExit: (_) => _portalController.hide(),
          child: useTouch
              ? GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    _portalController.hide();
                    showScientificBottomSheet(
                      context: context,
                      locale: widget.locale,
                      content: ScientificTooltipCard(
                        spec: spec,
                        locale: widget.locale,
                        isBottomSheet: true,
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: headerLabel,
                  ),
                )
              : headerLabel,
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

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Row(
          children: [
            const Icon(Icons.science, size: 15, color: LabTheme.primaryCyan),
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

        // Section 3: Your Dynamic Target with 3 Zones
        Text(
          isIt ? '3. IL TUO TARGET DINAMICO' : '3. YOUR DYNAMIC TARGET',
          style: const TextStyle(
            color: LabTheme.optimalGreen,
            fontWeight: FontWeight.bold,
            fontSize: 9.5,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 5),
        if (spec.optimalRange.isNotEmpty) ...[
          _buildZoneRow(
            dotColor: LabTheme.optimalGreen,
            label: isIt ? 'Ottimale:' : 'Optimal:',
            range: spec.optimalRange,
            fontSize: isBottomSheet ? 11 : 10,
          ),
          const SizedBox(height: 4),
        ],
        if (spec.monitorRange.isNotEmpty) ...[
          _buildZoneRow(
            dotColor: LabTheme.monitorAmber,
            label: isIt ? 'Monitorare:' : 'Monitor:',
            range: spec.monitorRange,
            fontSize: isBottomSheet ? 11 : 10,
          ),
          const SizedBox(height: 4),
        ],
        if (spec.actionNeededRange.isNotEmpty) ...[
          _buildZoneRow(
            dotColor: LabTheme.actionRed,
            label: isIt ? 'Intervento:' : 'Action Needed:',
            range: spec.actionNeededRange,
            fontSize: isBottomSheet ? 11 : 10,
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
      width: _clampedPopoverWidth(context, 340.0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141923),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LabTheme.primaryCyan.withOpacity(0.5), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.75),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: body,
    );
  }
}

/// Educational "How to Read This Chart" Tooltip button for SectionCard headers.
class ChartInfoTooltip extends StatefulWidget {
  final ChartReadingGuideSpec spec;
  final AppLocale locale;

  const ChartInfoTooltip({
    super.key,
    required this.spec,
    this.locale = AppLocale.en,
  });

  @override
  State<ChartInfoTooltip> createState() => _ChartInfoTooltipState();
}

class _ChartInfoTooltipState extends State<ChartInfoTooltip> {
  final OverlayPortalController _portalController = OverlayPortalController();
  final LayerLink _layerLink = LayerLink();

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final isIt = widget.locale == AppLocale.it;
    final useTouch = Responsive.useTouchSheets(context);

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

    return CompositedTransformTarget(
      link: _layerLink,
      child: OverlayPortal(
        controller: _portalController,
        overlayChildBuilder: (context) {
          final width = _clampedPopoverWidth(context, 360.0);
          final clampedOffset = _calculateClampedOffset(
            context,
            tooltipWidth: width,
            defaultYOffset: 24.0,
          );

          return CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: clampedOffset,
            child: IgnorePointer(
              ignoring: true,
              child: UnconstrainedBox(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: ChartReadingGuideCard(
                    spec: spec,
                    locale: widget.locale,
                  ),
                ),
              ),
            ),
          );
        },
        child: MouseRegion(
          onEnter: (_) => _portalController.show(),
          onExit: (_) => _portalController.hide(),
          child: useTouch
              ? GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    _portalController.hide();
                    showScientificBottomSheet(
                      context: context,
                      locale: widget.locale,
                      content: ChartReadingGuideCard(
                        spec: spec,
                        locale: widget.locale,
                        isBottomSheet: true,
                      ),
                    );
                  },
                  child: badge,
                )
              : badge,
        ),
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

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header: Tier Badge + Title
        Row(
          children: [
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
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                spec.title.toUpperCase(),
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: isBottomSheet ? 13 : 11.5,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Divider(color: LabTheme.border, height: 1),
        const SizedBox(height: 10),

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
        const SizedBox(height: 4),
        Text(
          spec.whatItShows,
          style: TextStyle(
            color: LabTheme.textPrimary,
            fontSize: isBottomSheet ? 12 : 11,
            height: 1.38,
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
        const SizedBox(height: 4),
        Text(
          spec.howToReadIt,
          style: TextStyle(
            color: LabTheme.textSecondary,
            fontSize: isBottomSheet ? 12 : 11,
            height: 1.38,
          ),
          softWrap: true,
        ),
        const SizedBox(height: 10),

        // 3. Target & Interpretation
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
        const SizedBox(height: 4),
        Text(
          spec.targetAndInterpretation,
          style: TextStyle(
            color: LabTheme.optimalGreen,
            fontSize: isBottomSheet ? 11.5 : 10.5,
            fontWeight: FontWeight.w500,
            height: 1.38,
          ),
          softWrap: true,
        ),
      ],
    );

    if (isBottomSheet) {
      return SizedBox(width: double.infinity, child: body);
    }

    return Container(
      width: _clampedPopoverWidth(context, 360.0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
      child: body,
    );
  }
}
