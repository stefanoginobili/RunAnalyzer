import 'package:flutter/material.dart';

/// Canonical Sprint 6 responsive breakpoints and spacing utilities.
/// Backed by [MediaQuery.sizeOf] so soft-keyboard `viewInsets` animations do
/// not trigger spurious layout-tier rebuilds.
class Responsive {
  const Responsive._();

  static const double mobileBreakpoint = 600.0;
  static const double compactBreakpoint = 768.0;
  static const double profileModalDesktopMinWidth = 900.0;
  static const double desktopBreakpoint = 1024.0;

  static double widthOf(BuildContext context) => MediaQuery.sizeOf(context).width;

  static bool isMobile(BuildContext context) =>
      widthOf(context) < mobileBreakpoint;

  static bool isTablet(BuildContext context) {
    final w = widthOf(context);
    return w >= mobileBreakpoint && w < desktopBreakpoint;
  }

  static bool isDesktop(BuildContext context) =>
      widthOf(context) >= desktopBreakpoint;

  static bool isCompact(BuildContext context) =>
      widthOf(context) < compactBreakpoint;

  static bool useTouchSheets(BuildContext context) =>
      widthOf(context) < desktopBreakpoint;

  static EdgeInsets pagePadding(BuildContext context) {
    if (isMobile(context)) {
      return const EdgeInsets.symmetric(horizontal: 12, vertical: 12);
    }
    if (isTablet(context)) {
      return const EdgeInsets.symmetric(horizontal: 16, vertical: 14);
    }
    return const EdgeInsets.symmetric(horizontal: 20, vertical: 16);
  }

  static EdgeInsets cardBodyPadding(BuildContext context) {
    return isMobile(context)
        ? const EdgeInsets.all(12)
        : const EdgeInsets.all(16);
  }
}
