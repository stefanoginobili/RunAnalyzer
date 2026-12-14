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

/// Uniform Tier section header dividing the major architectural tiers in the dashboard.
class TierSectionHeader extends StatelessWidget {
  final String tierNumber;
  final String title;
  final String? subtitle;

  const TierSectionHeader({
    super.key,
    required this.tierNumber,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    return Container(
      margin: EdgeInsets.only(top: isMobile ? 16 : 24, bottom: 12),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 14,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color: LabTheme.cardSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: LabTheme.primaryCyan.withOpacity(0.35),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: LabTheme.primaryCyan.withOpacity(0.2),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: LabTheme.primaryCyan, width: 0.8),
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
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: isMobile ? 11.5 : 12.5,
                    letterSpacing: 0.6,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 1),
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
        ],
      ),
    );
  }
}
