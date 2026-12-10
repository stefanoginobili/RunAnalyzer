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
      return Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: 680.0),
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
        ),
      );
    },
  );
}

/// Resolves [targetContext]'s bounding box in [overlayContext] coordinates so
/// hover popovers always clamp accurately against the real viewport edges.
Rect? _resolveTargetRect(
  BuildContext targetContext,
  BuildContext overlayContext,
) {
  final targetBox = targetContext.findRenderObject() as RenderBox?;
  if (targetBox == null || !targetBox.hasSize || !targetBox.attached) {
    return null;
  }
  final overlayBox = overlayContext.findRenderObject() as RenderBox?;
  if (overlayBox != null && overlayBox.hasSize && overlayBox.attached) {
    final topLeft = targetBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    return topLeft & targetBox.size;
  }
  final topLeft = targetBox.localToGlobal(Offset.zero);
  return topLeft & targetBox.size;
}

/// Viewport-clamped SingleChildLayoutDelegate that measures the actual tooltip
/// width and height and guarantees the popover never overflows left, right,
/// top, or bottom of the viewport.
class _ViewportClampedPopoverDelegate extends SingleChildLayoutDelegate {
  final Rect targetRect;
  final bool preferAbove;
  final bool preferAlignRight;
  final double preferredWidth;
  final double margin;
  final double gap;

  const _ViewportClampedPopoverDelegate({
    required this.targetRect,
    required this.preferAbove,
    this.preferAlignRight = false,
    required this.preferredWidth,
    this.margin = 12.0,
    this.gap = 8.0,
  });

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final double maxW = math.max(
      200.0,
      math.min(preferredWidth, constraints.maxWidth - (margin * 2.0)),
    );
    final double maxH = math.max(120.0, constraints.maxHeight - (margin * 2.0));
    return BoxConstraints(
      minWidth: 0.0,
      maxWidth: maxW,
      minHeight: 0.0,
      maxHeight: maxH,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    // Horizontal placement: align right edge with target when requested (or
    // when target sits in the right half of the viewport), otherwise center on
    // the target, then strictly clamp inside [margin, size.width - margin].
    final double rawX = (preferAlignRight || targetRect.center.dx > size.width * 0.55)
        ? (targetRect.right - childSize.width)
        : (targetRect.center.dx - (childSize.width / 2.0));
    final double maxX = math.max(margin, size.width - childSize.width - margin);
    final double x = rawX.clamp(margin, maxX).toDouble();

    // Vertical placement: flip automatically between below/above based on
    // available viewport space, then strictly clamp inside [margin, size.height - margin].
    final double spaceBelow = size.height - targetRect.bottom - gap - margin;
    final double spaceAbove = targetRect.top - gap - margin;
    final bool fitsBelow = childSize.height <= spaceBelow;
    final bool fitsAbove = childSize.height <= spaceAbove;

    final bool placeAbove;
    if (preferAbove) {
      placeAbove = fitsAbove || (!fitsBelow && spaceAbove >= spaceBelow);
    } else {
      placeAbove = !fitsBelow && (fitsAbove || spaceAbove > spaceBelow);
    }

    final double rawY = placeAbove
        ? (targetRect.top - gap - childSize.height)
        : (targetRect.bottom + gap);
    final double maxY = math.max(margin, size.height - childSize.height - margin);
    final double y = rawY.clamp(margin, maxY).toDouble();

    return Offset(x, y);
  }

  @override
  bool shouldRelayout(covariant _ViewportClampedPopoverDelegate oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.preferAbove != preferAbove ||
        oldDelegate.preferAlignRight != preferAlignRight ||
        oldDelegate.preferredWidth != preferredWidth ||
        oldDelegate.margin != margin ||
        oldDelegate.gap != gap;
  }
}

double _clampedPopoverWidth(BuildContext context, double preferredWidth) {
  final screenWidth = MediaQuery.sizeOf(context).width;
  return math.min(preferredWidth, math.max(220.0, screenWidth - 24.0));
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
    final targetContext = context;
    final useTouch = Responsive.useTouchSheets(context);

    return OverlayPortal(
      controller: _portalController,
      overlayChildBuilder: (overlayContext) {
        final targetRect = _resolveTargetRect(targetContext, overlayContext);
        if (targetRect == null) return const SizedBox.shrink();

        return IgnorePointer(
          ignoring: true,
          child: CustomSingleChildLayout(
            delegate: _ViewportClampedPopoverDelegate(
              targetRect: targetRect,
              preferAbove: true,
              preferredWidth: 340.0,
              margin: 12.0,
              gap: 8.0,
            ),
            child: _buildCard(isBottomSheet: false),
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
      child: SingleChildScrollView(child: body),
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

  @override
  Widget build(BuildContext context) {
    final targetContext = context;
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

    return OverlayPortal(
      controller: _portalController,
      overlayChildBuilder: (overlayContext) {
        final targetRect = _resolveTargetRect(targetContext, overlayContext);
        if (targetRect == null) return const SizedBox.shrink();

        return IgnorePointer(
          ignoring: true,
          child: CustomSingleChildLayout(
            delegate: _ViewportClampedPopoverDelegate(
              targetRect: targetRect,
              preferAbove: false,
              preferAlignRight: widget.isRightmost,
              preferredWidth: 340.0,
              margin: 12.0,
              gap: 8.0,
            ),
            child: ScientificTooltipCard(
              spec: spec,
              locale: widget.locale,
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
      child: SingleChildScrollView(child: body),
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

  void _openScrollableGuide(BuildContext context) {
    _portalController.hide();
    showScientificBottomSheet(
      context: context,
      locale: widget.locale,
      content: ChartReadingGuideCard(
        spec: widget.spec,
        locale: widget.locale,
        isBottomSheet: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final targetContext = context;
    final spec = widget.spec;
    final isIt = widget.locale == AppLocale.it;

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

    return OverlayPortal(
      controller: _portalController,
      overlayChildBuilder: (overlayContext) {
        final targetRect = _resolveTargetRect(targetContext, overlayContext);
        if (targetRect == null) return const SizedBox.shrink();

        return IgnorePointer(
          ignoring: true,
          child: CustomSingleChildLayout(
            delegate: _ViewportClampedPopoverDelegate(
              targetRect: targetRect,
              preferAbove: false,
              preferAlignRight: true,
              preferredWidth: 440.0,
              margin: 12.0,
              gap: 8.0,
            ),
            child: ChartReadingGuideCard(
              spec: spec,
              locale: widget.locale,
            ),
          ),
        );
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _portalController.show(),
        onExit: (_) => _portalController.hide(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _openScrollableGuide(context),
          child: badge,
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
        const SizedBox(height: 8),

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
        const SizedBox(height: 8),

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
        const SizedBox(height: 3),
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

        // 4. Symbols & Abbreviations Legend
        if (spec.symbolsLegend.isNotEmpty) ...[
          const SizedBox(height: 9),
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
          const SizedBox(height: 5),
          for (final item in spec.symbolsLegend)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: LabTheme.cardSurfaceLight,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: LabTheme.accentIndigo.withOpacity(0.45),
                        width: 0.7,
                      ),
                    ),
                    child: Text(
                      item.symbol,
                      style: TextStyle(
                        color: LabTheme.primaryCyan,
                        fontSize: isBottomSheet ? 10 : 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 1),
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
                  ),
                ],
              ),
            ),
        ],

        if (!isBottomSheet) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.open_in_full,
                size: 10,
                color: LabTheme.textMuted,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  isIt
                      ? 'Clicca "Come leggere" per aprire la guida completa scorrevole'
                      : 'Click "How to read" to open the full scrollable guide',
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 9,
                    fontStyle: FontStyle.italic,
                  ),
                ),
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
      key: ValueKey('chart_reading_guide_popover_${spec.chartId}'),
      width: _clampedPopoverWidth(context, 440.0),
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
