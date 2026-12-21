import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/services/chart_reading_guide_builder.dart';
import '../theme/lab_theme.dart';
import 'metric_tooltip.dart';
import 'responsive.dart';

class SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? tierBadge;
  final ChartReadingGuideSpec? readingGuide;
  final AppLocale locale;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const SectionCard({
    super.key,
    required this.title,
    this.subtitle,
    this.tierBadge,
    this.readingGuide,
    this.locale = AppLocale.en,
    this.trailing,
    required this.child,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final bodyPadding = padding ?? Responsive.cardBodyPadding(context);

    return Container(
      decoration: BoxDecoration(
        color: LabTheme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: LabTheme.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCardHeader(
            title: title,
            subtitle: subtitle,
            tierBadge: tierBadge,
            readingGuide: readingGuide,
            locale: locale,
            trailing: trailing,
          ),
          const Divider(height: 1, color: LabTheme.border),
          Padding(
            padding: bodyPadding,
            child: child,
          ),
        ],
      ),
    );
  }
}

/// Reusable header band of [SectionCard] shared by standard box cards and
/// sliver-pinned cards such as `SliverSplitsHeatmapTable`.
class SectionCardHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? tierBadge;
  final ChartReadingGuideSpec? readingGuide;
  final AppLocale locale;
  final Widget? trailing;

  const SectionCardHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.tierBadge,
    this.readingGuide,
    this.locale = AppLocale.en,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final useStackedHeader = !Responsive.isDesktop(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompactHeader =
            useStackedHeader || constraints.maxWidth < 880.0;
        return Padding(
          padding: isMobile
              ? const EdgeInsets.fromLTRB(12, 12, 12, 10)
              : const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: isCompactHeader
              ? _buildCompactHeader()
              : _buildDesktopHeader(constraints.maxWidth),
        );
      },
    );
  }

  Widget _buildDesktopHeader(double maxWidth) {
    final double maxTrailingWidth = maxWidth.isFinite
        ? (maxWidth - 460.0).clamp(180.0, maxWidth * 0.66).clamp(180.0, 960.0)
        : 960.0;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (tierBadge != null) ...[
                    Flexible(flex: 0, child: _buildTierBadge()),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      title.toUpperCase(),
                      style: const TextStyle(
                        color: LabTheme.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailing != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxTrailingWidth),
                child: trailing!,
              ),
            if (readingGuide != null) ...[
              if (trailing != null) const SizedBox(width: 8),
              ChartInfoTooltip(spec: readingGuide!, locale: locale),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildCompactHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (tierBadge != null) ...[
                    _buildTierBadge(),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    title.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: LabTheme.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
            if (readingGuide != null) ...[
              const SizedBox(width: 8),
              ChartInfoTooltip(spec: readingGuide!, locale: locale),
            ],
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(
            subtitle!,
            style: const TextStyle(
              color: LabTheme.textMuted,
              fontSize: 10.5,
              height: 1.3,
            ),
          ),
        ],
        if (trailing != null) ...[
          const SizedBox(height: 8),
          trailing!,
        ],
      ],
    );
  }

  Widget _buildTierBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: LabTheme.primaryCyan.withOpacity(0.18),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        tierBadge!,
        style: const TextStyle(
          color: LabTheme.primaryCyan,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// Compact dark-lab content-preview pill rendered inside [TierSectionHeader]
/// in both collapsed and expanded states (PRD §23.3 US-95).
class TierPreviewChip {
  final String label;
  final bool emphasized;

  const TierPreviewChip({
    required this.label,
    this.emphasized = false,
  });
}

/// Uniform interactive accordion header dividing the 4 major architectural tiers.
class TierSectionHeader extends StatelessWidget {
  final String tierNumber;
  final String title;
  final String? subtitle;
  final IconData? leadingIcon;
  final List<TierPreviewChip> previewChips;
  final String? actionLabel;
  final Key? actionPillKey;
  final bool attachToBody;
  final bool isExpanded;
  final VoidCallback? onTap;
  final String? tooltip;

  const TierSectionHeader({
    super.key,
    required this.tierNumber,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.previewChips = const [],
    this.actionLabel,
    this.actionPillKey,
    this.attachToBody = false,
    this.isExpanded = true,
    this.onTap,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final isInteractive = onTap != null;
    final headerRadius = attachToBody
        ? const BorderRadius.vertical(top: Radius.circular(10))
        : BorderRadius.circular(10);
    final bgColor = isExpanded
        ? Color.alphaBlend(
            LabTheme.primaryCyan.withOpacity(0.10),
            LabTheme.cardSurface,
          )
        : LabTheme.cardSurface;
    final borderColor = isExpanded
        ? LabTheme.primaryCyan.withOpacity(0.65)
        : LabTheme.borderLight;
    final double borderWidth = isExpanded ? 1.4 : 1.0;
    final stripeColor = isExpanded
        ? LabTheme.primaryCyan
        : LabTheme.primaryCyan.withOpacity(0.35);

    final Widget content = Container(
      padding: isMobile
          ? const EdgeInsets.fromLTRB(17, 10, 12, 11)
          : const EdgeInsets.fromLTRB(20, 12, 14, 12),
      color: isInteractive ? Colors.transparent : bgColor,
      child: isMobile
          ? _buildMobileContent(isInteractive)
          : _buildDesktopContent(isInteractive),
    );

    final Widget clickable = isInteractive
        ? Semantics(
            button: true,
            expanded: isExpanded,
            label: '$tierNumber • $title',
            child: Tooltip(
              message: tooltip ?? '',
              child: Material(
                color: bgColor,
                child: InkWell(
                  onTap: onTap,
                  hoverColor: LabTheme.primaryCyan.withOpacity(0.08),
                  splashColor: LabTheme.primaryCyan.withOpacity(0.12),
                  mouseCursor: SystemMouseCursors.click,
                  child: content,
                ),
              ),
            ),
          )
        : content;

    final margin = EdgeInsets.only(
      top: isMobile ? 10 : 12,
      bottom: 0,
    );

    return Padding(
      padding: margin,
      child: CustomPaint(
        foregroundPainter: AccordionFrameBorderPainter(
          radius: 10.0,
          borderColor: borderColor,
          borderWidth: borderWidth,
          mode: attachToBody
              ? AccordionFrameMode.topOpen
              : AccordionFrameMode.full,
          bottomDividerColor:
              attachToBody ? LabTheme.primaryCyan.withOpacity(0.25) : null,
        ),
        child: ClipRRect(
          borderRadius: headerRadius,
          child: Stack(
            children: [
              clickable,
              Positioned(
                left: 7.0,
                top: 10.0,
                bottom: 10.0,
                width: 3.5,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: stripeColor,
                      borderRadius: BorderRadius.circular(2.0),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopContent(bool isInteractive) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (leadingIcon != null) ...[
                    Icon(
                      leadingIcon,
                      size: 16,
                      color: isExpanded
                          ? LabTheme.primaryCyan
                          : LabTheme.primaryCyan.withOpacity(0.85),
                    ),
                    const SizedBox(width: 6),
                  ],
                  _buildTierPill(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: isExpanded ? Colors.white : LabTheme.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
              if (previewChips.isNotEmpty) ...[
                const SizedBox(height: 7),
                _buildPreviewChipsWrap(spacing: 6),
              ] else if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    color: LabTheme.textMuted,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (isInteractive) ...[
          const SizedBox(width: 12),
          _buildTrailingAction(),
        ],
      ],
    );
  }

  Widget _buildMobileContent(bool isInteractive) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (leadingIcon != null) ...[
              Icon(
                leadingIcon,
                size: 15,
                color: isExpanded
                    ? LabTheme.primaryCyan
                    : LabTheme.primaryCyan.withOpacity(0.85),
              ),
              const SizedBox(width: 6),
            ],
            _buildTierPill(),
            const Spacer(),
            if (isInteractive) _buildTrailingAction(),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: TextStyle(
            color: isExpanded ? Colors.white : LabTheme.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
            height: 1.22,
          ),
        ),
        if (previewChips.isNotEmpty) ...[
          const SizedBox(height: 6),
          _buildPreviewChipsWrap(spacing: 5),
        ] else if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(
            subtitle!,
            style: const TextStyle(
              color: LabTheme.textMuted,
              fontSize: 10.5,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTierPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: LabTheme.primaryCyan.withOpacity(isExpanded ? 0.22 : 0.14),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isExpanded
              ? LabTheme.primaryCyan
              : LabTheme.primaryCyan.withOpacity(0.55),
          width: 0.8,
        ),
      ),
      child: Text(
        tierNumber,
        style: const TextStyle(
          color: LabTheme.primaryCyan,
          fontWeight: FontWeight.w900,
          fontSize: 11,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _buildPreviewChipsWrap({required double spacing}) {
    return Wrap(
      spacing: spacing,
      runSpacing: 5,
      children: [
        for (final chip in previewChips) _buildPreviewChip(chip),
      ],
    );
  }

  Widget _buildPreviewChip(TierPreviewChip chip) {
    final fillColor = chip.emphasized
        ? LabTheme.primaryCyan.withOpacity(0.14)
        : LabTheme.background.withOpacity(0.75);
    final chipBorderColor = chip.emphasized
        ? LabTheme.primaryCyan.withOpacity(0.55)
        : LabTheme.borderLight.withOpacity(0.7);
    final textColor =
        chip.emphasized ? LabTheme.primaryCyan : LabTheme.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: chipBorderColor, width: 0.9),
      ),
      child: Text(
        chip.label,
        style: TextStyle(
          color: textColor,
          fontSize: 10.5,
          fontWeight: chip.emphasized ? FontWeight.w700 : FontWeight.w600,
          fontFeatures:
              chip.emphasized ? const [FontFeature.tabularFigures()] : null,
          height: 1.15,
        ),
      ),
    );
  }

  Widget _buildTrailingAction() {
    if (actionLabel == null) {
      return Icon(
        isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
        color: isExpanded ? LabTheme.primaryCyan : LabTheme.textMuted,
        size: 20,
      );
    }

    return Container(
      key: actionPillKey,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isExpanded
            ? LabTheme.primaryCyan.withOpacity(0.16)
            : LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isExpanded
              ? LabTheme.primaryCyan.withOpacity(0.65)
              : LabTheme.primaryCyan.withOpacity(0.45),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            actionLabel!,
            style: TextStyle(
              color: isExpanded ? LabTheme.primaryCyan : LabTheme.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
            color: LabTheme.primaryCyan,
            size: 16,
          ),
        ],
      ),
    );
  }
}

/// Unified framed body container visually joined to an expanded
/// [TierSectionHeader] for TIER 1, TIER 2, and TIER 3 (Tech-Spec §22.2.3).
class TierAccordionBody extends StatelessWidget {
  final Widget child;

  const TierAccordionBody({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final cyanBorder = LabTheme.primaryCyan.withOpacity(0.65);

    return CustomPaint(
      foregroundPainter: AccordionFrameBorderPainter(
        radius: 10.0,
        borderColor: cyanBorder,
        borderWidth: 1.4,
        mode: AccordionFrameMode.bottomOpen,
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)),
        child: Container(
          padding: isMobile
              ? const EdgeInsets.fromLTRB(10, 10, 10, 12)
              : const EdgeInsets.fromLTRB(14, 14, 14, 16),
          color: Color.alphaBlend(
            LabTheme.primaryCyan.withOpacity(0.03),
            LabTheme.background,
          ),
          child: child,
        ),
      ),
    );
  }
}

enum AccordionFrameMode { full, topOpen, bottomOpen }

/// Paints crisp, anti-aliased rounded border arcs inset by `borderWidth / 2`
/// so open-top / open-bottom accordion frames never suffer `ClipRRect` corner
/// clipping or jagged stroke intersections.
class AccordionFrameBorderPainter extends CustomPainter {
  final double radius;
  final Color borderColor;
  final double borderWidth;
  final AccordionFrameMode mode;
  final Color? bottomDividerColor;

  const AccordionFrameBorderPainter({
    required this.radius,
    required this.borderColor,
    required this.borderWidth,
    required this.mode,
    this.bottomDividerColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0.0 || size.height <= 0.0) return;

    final inset = borderWidth / 2.0;
    final left = inset;
    final top = inset;
    final right = size.width - inset;
    final bottom = size.height - inset;
    final maxR = (size.width < size.height ? size.width : size.height) / 2.0;
    final r = (radius - inset).clamp(0.0, maxR).toDouble();

    final paint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth
      ..isAntiAlias = true
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.round;

    switch (mode) {
      case AccordionFrameMode.full:
        final rect = Rect.fromLTRB(left, top, right, bottom);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(r)),
          paint,
        );
        break;
      case AccordionFrameMode.topOpen:
        final path = Path()
          ..moveTo(left, size.height)
          ..lineTo(left, top + r)
          ..arcToPoint(
            Offset(left + r, top),
            radius: Radius.circular(r),
            clockwise: true,
          )
          ..lineTo(right - r, top)
          ..arcToPoint(
            Offset(right, top + r),
            radius: Radius.circular(r),
            clockwise: true,
          )
          ..lineTo(right, size.height);
        canvas.drawPath(path, paint);
        if (bottomDividerColor != null) {
          final divPaint = Paint()
            ..color = bottomDividerColor!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0;
          final divY = size.height - 0.5;
          canvas.drawLine(
            Offset(left + inset, divY),
            Offset(right - inset, divY),
            divPaint,
          );
        }
        break;
      case AccordionFrameMode.bottomOpen:
        final path = Path()
          ..moveTo(left, 0.0)
          ..lineTo(left, bottom - r)
          ..arcToPoint(
            Offset(left + r, bottom),
            radius: Radius.circular(r),
            clockwise: false,
          )
          ..lineTo(right - r, bottom)
          ..arcToPoint(
            Offset(right, bottom - r),
            radius: Radius.circular(r),
            clockwise: false,
          )
          ..lineTo(right, 0.0);
        canvas.drawPath(path, paint);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant AccordionFrameBorderPainter oldDelegate) {
    return radius != oldDelegate.radius ||
        borderColor != oldDelegate.borderColor ||
        borderWidth != oldDelegate.borderWidth ||
        mode != oldDelegate.mode ||
        bottomDividerColor != oldDelegate.bottomDividerColor;
  }
}
