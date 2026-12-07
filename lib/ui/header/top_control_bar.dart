import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/session_run_type.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';
import 'profile_manager_modal.dart';

class TopControlBar extends StatelessWidget {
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
      _buildLanguageSwitcher(),
      const SizedBox(width: 12),
      _buildUploadButton(compact: false),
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
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildBrandLogo(s, showSubtitle: true, compact: false),
                      if (hasActivity) ...[
                        const SizedBox(width: 12),
                        _buildDesktopRunTypeBar(s),
                      ],
                    ],
                  ),
                  const SizedBox(width: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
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
          children: [
            Expanded(
              child: _buildBrandLogo(
                s,
                showSubtitle: screenWidth >= 440,
                compact: isMobile,
              ),
            ),
            const SizedBox(width: 6),
            _buildLanguageSwitcher(),
            const SizedBox(width: 6),
            _buildUploadButton(compact: true),
            const SizedBox(width: 4),
            _buildProfileManagerButton(context, s, compact: true),
          ],
        ),
        const SizedBox(height: 6),
        // Row 2: Active Profile + Session Run Type + Wrapped Auto/Manual Status
        if (!hasActivity)
          _buildProfileDropdown(isCompact: true, isExpanded: true)
        else if (!isMobile && screenWidth >= 720)
          Row(
            children: [
              Expanded(
                flex: 4,
                child: _buildProfileDropdown(isCompact: true, isExpanded: true),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 5,
                child: _buildCompactRunTypeDropdown(isExpanded: true),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 0,
                child: _buildRunTypeStatusWrap(s),
              ),
            ],
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: _buildProfileDropdown(isCompact: true, isExpanded: true),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildCompactRunTypeDropdown(isExpanded: true),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _buildRunTypeStatusWrap(s),
        ],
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

  Widget _buildDesktopRunTypeBar(AppStrings s) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.directions_run, size: 14, color: LabTheme.primaryCyan),
          const SizedBox(width: 6),
          DropdownButtonHideUnderline(
            child: DropdownButton<SessionRunType>(
              value: controller.activeRunType,
              dropdownColor: LabTheme.cardSurfaceLight,
              icon: const Icon(Icons.arrow_drop_down, color: LabTheme.primaryCyan),
              selectedItemBuilder: (context) {
                return SessionRunType.values.map((rt) {
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        rt.label(controller.locale),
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
              items: SessionRunType.values.map((rt) {
                return DropdownMenuItem<SessionRunType>(
                  value: rt,
                  child: Text(
                    rt.label(controller.locale),
                    style: const TextStyle(
                      fontSize: 12,
                      color: LabTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }).toList(),
              onChanged: (rt) {
                if (rt != null) controller.setManualRunType(rt);
              },
            ),
          ),
          const SizedBox(width: 6),
          _buildRunTypeStatusBadge(s),
          if (controller.isRunTypeManualOverride) ...[
            const SizedBox(width: 4),
            _buildResetToAutoLink(s),
          ],
        ],
      ),
    );
  }

  Widget _buildCompactRunTypeDropdown({required bool isExpanded}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.border, width: 1),
      ),
      child: Row(
        children: [
          const Icon(Icons.directions_run, size: 14, color: LabTheme.primaryCyan),
          const SizedBox(width: 4),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<SessionRunType>(
                value: controller.activeRunType,
                isExpanded: isExpanded,
                isDense: true,
                dropdownColor: LabTheme.cardSurfaceLight,
                icon: const Icon(Icons.arrow_drop_down, color: LabTheme.primaryCyan, size: 20),
                selectedItemBuilder: (context) {
                  return SessionRunType.values.map((rt) {
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        rt.label(controller.locale),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: LabTheme.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }).toList();
                },
                items: SessionRunType.values.map((rt) {
                  return DropdownMenuItem<SessionRunType>(
                    value: rt,
                    child: Text(
                      rt.label(controller.locale),
                      style: const TextStyle(
                        fontSize: 12,
                        color: LabTheme.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (rt) {
                  if (rt != null) controller.setManualRunType(rt);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRunTypeStatusWrap(AppStrings s) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _buildRunTypeStatusBadge(s),
        if (controller.isRunTypeManualOverride) _buildResetToAutoLink(s),
      ],
    );
  }

  Widget _buildRunTypeStatusBadge(AppStrings s) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: controller.isRunTypeManualOverride
            ? LabTheme.monitorAmberBg.withOpacity(0.3)
            : LabTheme.optimalGreenBg.withOpacity(0.3),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: controller.isRunTypeManualOverride
              ? LabTheme.monitorAmber.withOpacity(0.6)
              : LabTheme.optimalGreen.withOpacity(0.6),
          width: 0.8,
        ),
      ),
      child: Text(
        controller.isRunTypeManualOverride
            ? s.manualOverrideBadge
            : s.autoDetectedBadge,
        style: TextStyle(
          color: controller.isRunTypeManualOverride
              ? LabTheme.monitorAmber
              : LabTheme.optimalGreen,
          fontSize: 9.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildResetToAutoLink(AppStrings s) {
    return InkWell(
      onTap: () => controller.resetRunTypeToAuto(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(
          s.resetToAuto,
          style: const TextStyle(
            color: LabTheme.primaryCyan,
            fontSize: 10,
            decoration: TextDecoration.underline,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageSwitcher() {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _langOption(AppLocale.en, 'EN'),
          _langOption(AppLocale.it, 'IT'),
        ],
      ),
    );
  }

  Widget _buildUploadButton({required bool compact}) {
    return ElevatedButton.icon(
      onPressed:
          controller.isLoading ? null : () => controller.pickAndLoadFile(),
      icon: Icon(
        Icons.upload_file,
        size: compact ? 15 : 16,
        color: Colors.white,
      ),
      label: Text(
        controller.locale.isItalian ? 'Carica' : 'Upload',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: LabTheme.accentIndigo,
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 8, vertical: 6)
            : const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        minimumSize: compact ? const Size(0, 32) : null,
        tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  Widget _buildProfileDropdown({
    required bool isCompact,
    bool isExpanded = false,
  }) {
    final dropdown = DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: controller.activeProfile.id,
        isExpanded: isExpanded,
        isDense: isCompact,
        dropdownColor: LabTheme.cardSurfaceLight,
        icon: Icon(
          Icons.arrow_drop_down,
          color: LabTheme.primaryCyan,
          size: isCompact ? 20 : 24,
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
              constraints: const BoxConstraints(maxWidth: 140),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 12, color: LabTheme.textPrimary),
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
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: isCompact ? 2 : 2),
      decoration: BoxDecoration(
        color: LabTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LabTheme.border, width: 1),
      ),
      child: isCompact
          ? Row(
              children: [
                const Icon(Icons.person_outline, size: 14, color: LabTheme.primaryCyan),
                const SizedBox(width: 4),
                Expanded(child: dropdown),
              ],
            )
          : dropdown,
    );
  }

  Widget _buildProfileManagerButton(
    BuildContext context,
    AppStrings s, {
    required bool compact,
  }) {
    return IconButton(
      tooltip: s.profileTooltip,
      constraints: compact
          ? const BoxConstraints(minWidth: 36, minHeight: 36)
          : null,
      padding: compact ? EdgeInsets.zero : null,
      icon: Icon(
        Icons.manage_accounts,
        color: LabTheme.textSecondary,
        size: compact ? 20 : 24,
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? LabTheme.primaryCyan.withOpacity(0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border:
              isSelected ? Border.all(color: LabTheme.primaryCyan, width: 1) : null,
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
