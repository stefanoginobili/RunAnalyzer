import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/session_run_type.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';
import 'profile_manager_modal.dart';

class _HeaderRunTypeOption {
  final RunTypeMode mode;
  final SessionRunType? runType;

  const _HeaderRunTypeOption.perLap()
      : mode = RunTypeMode.perLap,
        runType = null;

  const _HeaderRunTypeOption.single(SessionRunType this.runType)
      : mode = RunTypeMode.singleSession;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is _HeaderRunTypeOption &&
        other.mode == mode &&
        other.runType == runType;
  }

  @override
  int get hashCode => Object.hash(mode, runType);
}

class TopControlBar extends StatelessWidget {
  static const double _kDesktopControlHeight = 36.0;
  static const double _kCompactControlHeight = 34.0;

  final AppController controller;

  const TopControlBar({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(controller.locale);
    final act = controller.analyzedActivity;
    final isDesktop = Responsive.isDesktop(context);
    final isMobile = Responsive.isMobile(context);
    final screenWidth = Responsive.widthOf(context);

    return Container(
      padding: isDesktop
          ? const EdgeInsets.symmetric(horizontal: 20, vertical: 10)
          : EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16, vertical: 8),
      decoration: const BoxDecoration(
        color: LabTheme.cardSurface,
        border: Border(bottom: BorderSide(color: LabTheme.border, width: 1)),
      ),
      child: isDesktop
          ? _buildDesktopBar(context, s, hasActivity: act != null)
          : _buildCompactBar(
              context,
              s,
              hasActivity: act != null,
              isMobile: isMobile,
              screenWidth: screenWidth,
            ),
    );
  }

  Widget _buildDesktopBar(
    BuildContext context,
    AppStrings s, {
    required bool hasActivity,
  }) {
    final trailingItems = <Widget>[
      _buildLanguageSwitcher(compact: false),
      const SizedBox(width: 10),
      _buildUploadButton(s, compact: false),
      const SizedBox(width: 8),
      _buildProfileDropdown(isCompact: false),
      const SizedBox(width: 6),
      _buildProfileManagerButton(context, s, compact: false),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        return SizedBox(
          width: constraints.maxWidth,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildBrandLogo(s, showSubtitle: true, compact: false),
                      if (hasActivity) ...[
                        const SizedBox(width: 14),
                        _buildRunTypeDropdown(s, isCompact: false),
                      ],
                    ],
                  ),
                  const SizedBox(width: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: trailingItems,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompactBar(
    BuildContext context,
    AppStrings s, {
    required bool hasActivity,
    required bool isMobile,
    required double screenWidth,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Row 1: Brand, EN|IT, Upload, Profile Manager
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: _buildBrandLogo(
                s,
                showSubtitle: screenWidth >= 440,
                compact: isMobile,
              ),
            ),
            const SizedBox(width: 6),
            _buildLanguageSwitcher(compact: true),
            const SizedBox(width: 6),
            _buildUploadButton(s, compact: true),
            const SizedBox(width: 4),
            _buildProfileManagerButton(context, s, compact: true),
          ],
        ),
        const SizedBox(height: 6),
        // Row 2: Active Profile + Color-Coded Session Run Type
        if (!hasActivity)
          _buildProfileDropdown(isCompact: true, isExpanded: true)
        else
          Row(
            children: [
              Expanded(
                flex: 4,
                child: _buildProfileDropdown(isCompact: true, isExpanded: true),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 5,
                child: _buildRunTypeDropdown(
                  s,
                  isCompact: true,
                  isExpanded: true,
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildBrandLogo(
    AppStrings s, {
    required bool showSubtitle,
    required bool compact,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.all(compact ? 5 : 6),
          decoration: BoxDecoration(
            color: LabTheme.primaryCyan.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: LabTheme.primaryCyan, width: 1.2),
          ),
          child: Icon(
            Icons.show_chart,
            color: LabTheme.primaryCyan,
            size: compact ? 18 : 20,
          ),
        ),
        SizedBox(width: compact ? 8 : 10),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s.appTitle,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  color: LabTheme.textPrimary,
                  fontWeight: FontWeight.w900,
                  fontSize: compact ? 14.5 : 16,
                  letterSpacing: compact ? 0.9 : 1.2,
                ),
              ),
              if (showSubtitle)
                Text(
                  s.appSubtitle,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: const TextStyle(
                    color: LabTheme.primaryCyan,
                    fontWeight: FontWeight.w700,
                    fontSize: 9.5,
                    letterSpacing: 0.8,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRunTypeDropdown(
    AppStrings s, {
    required bool isCompact,
    bool isExpanded = false,
  }) {
    final autoType = controller.autoDetectedRunType;
    final isPerLap = controller.isPerLapRunTypeMode;
    final recommendedMode = controller.recommendedRunTypeMode;
    final isManualSingle = !isPerLap && controller.isRunTypeManualOverride;
    final Color accentColor = isPerLap
        ? LabTheme.primaryCyan
        : (isManualSingle ? LabTheme.monitorAmber : LabTheme.optimalGreen);
    final Color bgColor = isPerLap
        ? LabTheme.primaryCyan.withOpacity(0.14)
        : (isManualSingle
            ? LabTheme.monitorAmberBg.withOpacity(0.24)
            : LabTheme.optimalGreenBg.withOpacity(0.24));
    final Color borderColor = accentColor.withOpacity(0.6);
    final double height =
        isCompact ? _kCompactControlHeight : _kDesktopControlHeight;

    final counts =
        controller.analyzedActivity?.includedLapRunTypeCounts ?? const {};
    final String tooltipMessage;
    if (isPerLap) {
      tooltipMessage = s.perLapHeaderTooltip(
        counts,
        isAuto: !controller.isRunTypeModeManualOverride,
      );
    } else if (isManualSingle) {
      tooltipMessage =
          '${s.manualOverrideBadge} (${s.autoDetectedBadge}: ${autoType.label(controller.locale)})';
    } else {
      tooltipMessage = s.autoDetectedBadge;
    }

    final options = <_HeaderRunTypeOption>[
      const _HeaderRunTypeOption.perLap(),
      for (final rt in SessionRunType.values) _HeaderRunTypeOption.single(rt),
    ];
    final selectedValue = isPerLap
        ? const _HeaderRunTypeOption.perLap()
        : _HeaderRunTypeOption.single(controller.activeRunType);

    final dropdown = DropdownButtonHideUnderline(
      child: DropdownButton<_HeaderRunTypeOption>(
        value: selectedValue,
        isExpanded: isExpanded,
        isDense: true,
        dropdownColor: LabTheme.cardSurfaceLight,
        icon: Icon(
          Icons.arrow_drop_down,
          color: accentColor,
          size: 20,
        ),
        selectedItemBuilder: (context) {
          return options.map((opt) {
            final label = opt.mode == RunTypeMode.perLap
                ? s.runTypePerLap
                : opt.runType!.label(controller.locale);
            final text = Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isCompact ? 11.5 : 12,
                color: accentColor,
                fontWeight: FontWeight.w700,
              ),
            );
            if (isExpanded) {
              return Align(alignment: Alignment.centerLeft, child: text);
            }
            return ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 195),
              child: Align(alignment: Alignment.centerLeft, child: text),
            );
          }).toList();
        },
        items: options.map((opt) {
          final isPerLapOpt = opt.mode == RunTypeMode.perLap;
          final isRecommendedAuto = isPerLapOpt
              ? recommendedMode == RunTypeMode.perLap
              : (recommendedMode == RunTypeMode.singleSession &&
                  opt.runType == autoType);
          final Color itemColor = isPerLapOpt
              ? LabTheme.primaryCyan
              : (isRecommendedAuto
                  ? LabTheme.optimalGreen
                  : LabTheme.monitorAmber);
          final String label = isPerLapOpt
              ? s.runTypePerLap
              : opt.runType!.label(controller.locale);

          return DropdownMenuItem<_HeaderRunTypeOption>(
            key: ValueKey(
              isPerLapOpt
                  ? 'run_type_option_per_lap'
                  : 'run_type_option_${opt.runType!.id}',
            ),
            value: opt,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isPerLapOpt)
                  Icon(Icons.layers, size: 13, color: itemColor)
                else
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: itemColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: itemColor,
                      fontWeight: (isRecommendedAuto || isPerLapOpt)
                          ? FontWeight.w700
                          : FontWeight.w600,
                    ),
                  ),
                ),
                if (isRecommendedAuto) ...[
                  const SizedBox(width: 6),
                  Container(
                    key: ValueKey(
                      isPerLapOpt
                          ? 'run_type_auto_badge_per_lap'
                          : 'run_type_auto_badge_${opt.runType!.id}',
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: LabTheme.optimalGreenBg.withOpacity(0.35),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: LabTheme.optimalGreen.withOpacity(0.55),
                        width: 0.7,
                      ),
                    ),
                    child: Text(
                      s.runTypeAutoBadge,
                      style: const TextStyle(
                        color: LabTheme.optimalGreen,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        }).toList(),
        onChanged: (opt) {
          if (opt == null) return;
          if (opt.mode == RunTypeMode.perLap) {
            if (recommendedMode == RunTypeMode.perLap) {
              controller.resetRunTypeToAuto();
            } else {
              controller.setPerLapRunTypeMode();
            }
          } else {
            final rt = opt.runType!;
            if (recommendedMode == RunTypeMode.singleSession &&
                rt == controller.autoDetectedRunType) {
              controller.resetRunTypeToAuto();
            } else {
              controller.setManualRunType(rt);
            }
          }
        },
      ),
    );

    return Tooltip(
      message: tooltipMessage,
      child: Container(
        key: const ValueKey('run_type_dropdown_container'),
        height: height,
        padding: EdgeInsets.symmetric(horizontal: isCompact ? 8 : 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Row(
          mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              isPerLap ? Icons.layers : Icons.directions_run,
              size: 14,
              color: accentColor,
            ),
            SizedBox(width: isCompact ? 5 : 6),
            if (isExpanded) Expanded(child: dropdown) else dropdown,
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageSwitcher({required bool compact}) {
    final double height =
        compact ? _kCompactControlHeight : _kDesktopControlHeight;
    return Container(
      height: height,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _langOption(AppLocale.en, 'EN'),
          _langOption(AppLocale.it, 'IT'),
        ],
      ),
    );
  }

  Widget _buildUploadButton(AppStrings s, {required bool compact}) {
    final double height =
        compact ? _kCompactControlHeight : _kDesktopControlHeight;
    final isLoading = controller.isLoading;
    final labelText = Text(
      isLoading
          ? s.uploadLoadingTopbarStatus
          : (controller.locale.isItalian ? 'Carica' : 'Upload'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11.5,
        fontWeight: FontWeight.bold,
      ),
    );
    final button = SizedBox(
      key: const ValueKey('top_bar_upload_button'),
      height: height,
      child: ElevatedButton.icon(
        onPressed: isLoading ? null : () => controller.pickAndLoadFile(),
        icon: isLoading
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2.0,
                  color: Colors.white,
                ),
              )
            : Icon(
                Icons.upload_file,
                size: compact ? 15 : 16,
                color: Colors.white,
              ),
        label: compact
            ? FittedBox(fit: BoxFit.scaleDown, child: labelText)
            : labelText,
        style: ElevatedButton.styleFrom(
          backgroundColor: LabTheme.accentIndigo,
          disabledBackgroundColor: LabTheme.accentIndigo.withOpacity(0.55),
          disabledForegroundColor: Colors.white,
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
          minimumSize: Size(0, height),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
    if (compact && isLoading) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 148),
        child: button,
      );
    }
    return button;
  }

  Widget _buildProfileDropdown({
    required bool isCompact,
    bool isExpanded = false,
  }) {
    final double height =
        isCompact ? _kCompactControlHeight : _kDesktopControlHeight;
    final dropdown = DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: controller.activeProfile.id,
        isExpanded: isExpanded,
        isDense: true,
        dropdownColor: LabTheme.cardSurfaceLight,
        icon: const Icon(
          Icons.arrow_drop_down,
          color: LabTheme.primaryCyan,
          size: 20,
        ),
        selectedItemBuilder: (context) {
          return controller.profiles.map((p) {
            final label = '${p.name} (${p.weightKg.toStringAsFixed(0)}kg)';
            if (isExpanded) {
              return Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: isCompact ? 11.5 : 12,
                    color: LabTheme.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }
            return ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 155),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: LabTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            );
          }).toList();
        },
        items: controller.profiles.map((p) {
          return DropdownMenuItem<String>(
            value: p.id,
            child: Text(
              '${p.name} (${p.weightKg.toStringAsFixed(0)}kg)',
              style: const TextStyle(fontSize: 12, color: LabTheme.textPrimary),
            ),
          );
        }).toList(),
        onChanged: (id) {
          if (id != null) controller.selectProfile(id);
        },
      ),
    );

    return Container(
      key: const ValueKey('profile_dropdown_container'),
      height: height,
      padding: EdgeInsets.symmetric(horizontal: isCompact ? 8 : 10),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.border, width: 1),
      ),
      child: Row(
        mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(
            Icons.person_outline,
            size: 14,
            color: LabTheme.primaryCyan,
          ),
          SizedBox(width: isCompact ? 5 : 6),
          if (isExpanded) Expanded(child: dropdown) else dropdown,
        ],
      ),
    );
  }

  Widget _buildProfileManagerButton(
    BuildContext context,
    AppStrings s, {
    required bool compact,
  }) {
    final double size =
        compact ? _kCompactControlHeight : _kDesktopControlHeight;
    return IconButton(
      tooltip: s.profileTooltip,
      constraints: BoxConstraints.tightFor(width: size, height: size),
      padding: EdgeInsets.zero,
      icon: Icon(
        Icons.manage_accounts,
        color: LabTheme.textSecondary,
        size: compact ? 20 : 22,
      ),
      onPressed: () {
        showDialog<void>(
          context: context,
          builder: (ctx) => ProfileManagerModal(controller: controller),
        );
      },
    );
  }

  Widget _langOption(AppLocale targetLocale, String label) {
    final isSelected = controller.locale == targetLocale;
    return InkWell(
      onTap: () => controller.setLocale(targetLocale),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? LabTheme.primaryCyan.withOpacity(0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: isSelected
              ? Border.all(color: LabTheme.primaryCyan, width: 1)
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? LabTheme.primaryCyan : LabTheme.textSecondary,
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
