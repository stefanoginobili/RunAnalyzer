import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../../domain/services/kpi_tooltip_builder.dart';
import '../../domain/services/split_tooltip_builder.dart';
import '../theme/lab_theme.dart';

/// Helper to compute dynamic viewport edge clamping for tooltips.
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

/// Non-blocking pointer-transparent MetricTooltip using OverlayPortal + IgnorePointer.
/// Upgraded in Sprint 3 to accept MetricTooltipSpec, UnconstrainedBox + 340px width and 3-zone breakdown.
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

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: OverlayPortal(
        controller: _portalController,
        overlayChildBuilder: (context) {
          final clampedOffset = _calculateClampedOffset(
            context,
            tooltipWidth: 340.0,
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
                  width: 340,
                  child: widget.spec != null
                      ? _KpiMetricTooltipCard(spec: widget.spec!, locale: widget.locale)
                      : _SimpleMetricTooltipCard(
                          title: widget.title,
                          formula: widget.formula,
                          explanation: widget.explanation,
                        ),
                ),
              ),
            ),
          );
        },
        child: MouseRegion(
          onEnter: (_) => _portalController.show(),
          onExit: (_) => _portalController.hide(),
          child: widget.child,
        ),
      ),
    );
  }
}

class _SimpleMetricTooltipCard extends StatelessWidget {
  final String title;
  final String formula;
  final String explanation;

  const _SimpleMetricTooltipCard({
    required this.title,
    required this.formula,
    required this.explanation,
  });

  @override
  Widget build(BuildContext context) {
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: LabTheme.primaryCyan,
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 4),
          if (formula.isNotEmpty) ...[
            Text(
              'Formula: $formula',
              style: const TextStyle(
                color: LabTheme.accentIndigo,
                fontFamily: 'Roboto',
                fontSize: 10.5,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            explanation,
            style: const TextStyle(
              color: LabTheme.textSecondary,
              fontSize: 11,
              height: 1.35,
            ),
            softWrap: true,
          ),
        ],
      ),
    );
  }
}

class _KpiMetricTooltipCard extends StatelessWidget {
  final MetricTooltipSpec spec;
  final AppLocale locale;

  const _KpiMetricTooltipCard({
    required this.spec,
    required this.locale,
  });

  @override
  Widget build(BuildContext context) {
    final isIt = locale == AppLocale.it;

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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Row(
            children: [
              const Icon(Icons.analytics, size: 14, color: LabTheme.primaryCyan),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  spec.title.toUpperCase(),
                  style: const TextStyle(
                    color: LabTheme.primaryCyan,
                    fontWeight: FontWeight.w900,
                    fontSize: 11.5,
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
              style: const TextStyle(
                color: LabTheme.accentIndigo,
                fontFamily: 'Roboto',
                fontSize: 10,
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
            style: const TextStyle(
              color: LabTheme.textPrimary,
              fontSize: 11,
              height: 1.35,
            ),
            softWrap: true,
          ),
          const SizedBox(height: 8),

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
            style: const TextStyle(
              color: LabTheme.textSecondary,
              fontSize: 11,
              height: 1.35,
            ),
            softWrap: true,
          ),
          const SizedBox(height: 8),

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
          ),
          const SizedBox(height: 3),
          _buildZoneRow(
            dotColor: LabTheme.monitorAmber,
            label: isIt ? 'Monitorare:' : 'Monitor:',
            range: spec.monitorRange,
          ),
          const SizedBox(height: 3),
          _buildZoneRow(
            dotColor: LabTheme.actionRed,
            label: isIt ? 'Intervento:' : 'Action Needed:',
            range: spec.actionNeededRange,
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('⚙️ ', style: TextStyle(fontSize: 9.5)),
              Expanded(
                child: Text(
                  '${isIt ? 'Determinato da: ' : 'Drivers: '}${spec.calibrationDrivers}',
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 9.5,
                    fontStyle: FontStyle.italic,
                    height: 1.3,
                  ),
                  softWrap: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _buildZoneRow({
  required Color dotColor,
  required String label,
  required String range,
}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        margin: const EdgeInsets.only(top: 4, right: 6),
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
      ),
      Text(
        label,
        style: TextStyle(
          color: dotColor,
          fontWeight: FontWeight.bold,
          fontSize: 10,
        ),
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          range,
          style: const TextStyle(
            color: LabTheme.textPrimary,
            fontSize: 10,
            fontWeight: FontWeight.w500,
            height: 1.3,
          ),
          softWrap: true,
        ),
      ),
    ],
  );
}

/// 3-part scientific header tooltip specifically engineered for Tier 4 (Chart 7B) columns.
/// Features UnconstrainedBox + 340px width, dynamic viewport edge clamping, and full 3-zone breakdown.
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

    return CompositedTransformTarget(
      link: _layerLink,
      child: OverlayPortal(
        controller: _portalController,
        overlayChildBuilder: (context) {
          final clampedOffset = _calculateClampedOffset(
            context,
            tooltipWidth: 340.0,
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
                  width: 340,
                  child: ScientificTooltipCard(spec: spec, locale: widget.locale),
                ),
              ),
            ),
          );
        },
        child: MouseRegion(
          onEnter: (_) => _portalController.show(),
          onExit: (_) => _portalController.hide(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                spec.shortHeaderLabel,
                style: const TextStyle(
                  color: LabTheme.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 3),
              const Text(
                'ⓘ',
                style: TextStyle(
                  color: LabTheme.primaryCyan,
                  fontSize: 9.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ScientificTooltipCard extends StatelessWidget {
  final SplitColumnTooltipSpec spec;
  final AppLocale locale;

  const ScientificTooltipCard({
    super.key,
    required this.spec,
    required this.locale,
  });

  @override
  Widget build(BuildContext context) {
    final isIt = locale == AppLocale.it;

    return Container(
      width: 340,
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              const Icon(Icons.science, size: 14, color: LabTheme.primaryCyan),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  spec.fullTitle.toUpperCase(),
                  style: const TextStyle(
                    color: LabTheme.primaryCyan,
                    fontWeight: FontWeight.w900,
                    fontSize: 11.5,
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
            style: const TextStyle(
              color: LabTheme.textPrimary,
              fontSize: 11,
              height: 1.35,
            ),
            softWrap: true,
          ),
          const SizedBox(height: 8),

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
            style: const TextStyle(
              color: LabTheme.textSecondary,
              fontSize: 11,
              height: 1.35,
            ),
            softWrap: true,
          ),
          const SizedBox(height: 8),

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
            ),
            const SizedBox(height: 3),
          ],
          if (spec.monitorRange.isNotEmpty) ...[
            _buildZoneRow(
              dotColor: LabTheme.monitorAmber,
              label: isIt ? 'Monitorare:' : 'Monitor:',
              range: spec.monitorRange,
            ),
            const SizedBox(height: 3),
          ],
          if (spec.actionNeededRange.isNotEmpty) ...[
            _buildZoneRow(
              dotColor: LabTheme.actionRed,
              label: isIt ? 'Intervento:' : 'Action Needed:',
              range: spec.actionNeededRange,
            ),
            const SizedBox(height: 6),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('⚙️ ', style: TextStyle(fontSize: 9.5)),
              Expanded(
                child: Text(
                  '${isIt ? 'Determinato da: ' : 'Drivers: '}${spec.calibrationDrivers}',
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 9.5,
                    fontStyle: FontStyle.italic,
                    height: 1.3,
                  ),
                  softWrap: true,
                ),
              ),
            ],
          ),
        ],
      ),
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

    return CompositedTransformTarget(
      link: _layerLink,
      child: OverlayPortal(
        controller: _portalController,
        overlayChildBuilder: (context) {
          final clampedOffset = _calculateClampedOffset(
            context,
            tooltipWidth: 360.0,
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
                  width: 360,
                  child: ChartReadingGuideCard(spec: spec, locale: widget.locale),
                ),
              ),
            ),
          );
        },
        child: MouseRegion(
          onEnter: (_) => _portalController.show(),
          onExit: (_) => _portalController.hide(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: LabTheme.cardSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: LabTheme.primaryCyan.withOpacity(0.4), width: 0.8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'ⓘ',
                  style: TextStyle(
                    color: LabTheme.primaryCyan,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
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
          ),
        ),
      ),
    );
  }
}

class ChartReadingGuideCard extends StatelessWidget {
  final ChartReadingGuideSpec spec;
  final AppLocale locale;

  const ChartReadingGuideCard({
    super.key,
    required this.spec,
    required this.locale,
  });

  @override
  Widget build(BuildContext context) {
    final isIt = locale == AppLocale.it;

    return Container(
      width: 360,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF141923),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LabTheme.primaryCyan.withOpacity(0.6), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.8),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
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
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 11.5,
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
            style: const TextStyle(
              color: LabTheme.textPrimary,
              fontSize: 11,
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
          const SizedBox(height: 4),
          Text(
            spec.howToReadIt,
            style: const TextStyle(
              color: LabTheme.textSecondary,
              fontSize: 11,
              height: 1.35,
            ),
            softWrap: true,
          ),
          const SizedBox(height: 10),

          // 3. Target & Interpretation
          Text(
            isIt ? '3. VALORI TARGET E INTERPRETAZIONE' : '3. TARGET & INTERPRETATION',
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
            style: const TextStyle(
              color: LabTheme.optimalGreen,
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
            softWrap: true,
          ),
        ],
      ),
    );
  }
}
