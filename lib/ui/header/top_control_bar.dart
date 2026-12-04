import 'package:flutter/material.dart';

import '../../domain/models/app_locale.dart';
import '../../domain/models/session_run_type.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../theme/lab_theme.dart';
import 'profile_manager_modal.dart';

class TopControlBar extends StatelessWidget {
  final AppController controller;

  const TopControlBar({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(controller.locale);
    final act = controller.analyzedActivity;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: const BoxDecoration(
        color: LabTheme.cardSurface,
        border: Border(bottom: BorderSide(color: LabTheme.border, width: 1)),
      ),
      child: Row(
        children: [
          // Brand Logo
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: LabTheme.primaryCyan.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: LabTheme.primaryCyan, width: 1.2),
                ),
                child: const Icon(Icons.show_chart, color: LabTheme.primaryCyan, size: 20),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.appTitle,
                    style: const TextStyle(
                      color: LabTheme.textPrimary,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      letterSpacing: 1.2,
                    ),
                  ),
                  Text(
                    s.appSubtitle,
                    style: const TextStyle(
                      color: LabTheme.primaryCyan,
                      fontWeight: FontWeight.w700,
                      fontSize: 9.5,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(width: 12),

          // Session Run Type Selector & Auto-Detect Badge (if activity loaded)
          if (act != null) ...[
            Container(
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
                  // Auto vs Manual Badge
                  Container(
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
                      controller.isRunTypeManualOverride ? s.manualOverrideBadge : s.autoDetectedBadge,
                      style: TextStyle(
                        color: controller.isRunTypeManualOverride ? LabTheme.monitorAmber : LabTheme.optimalGreen,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (controller.isRunTypeManualOverride) ...[
                    const SizedBox(width: 4),
                    InkWell(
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
                    ),
                  ],
                ],
              ),
            ),
          ],

          const Spacer(),

          // Language Switcher (EN | IT)
          Container(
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
          ),
          const SizedBox(width: 12),

          // Dual Samples Dropdown Menu (Untruncated US-19)
          PopupMenuButton<SampleFixtureId>(
            key: const ValueKey('samples_menu_button'),
            enabled: !controller.isLoading,
            color: LabTheme.cardSurfaceLight,
            constraints: const BoxConstraints(minWidth: 360, maxWidth: 640),
            onSelected: (fixture) => controller.loadSampleActivity(fixture),
            itemBuilder: (context) => [
              _sampleMenuItem(
                fixture: SampleFixtureId.longRun24915433799,
                label: s.sampleLongRunTitle,
                isActive: controller.activeSampleFixture ==
                    SampleFixtureId.longRun24915433799,
              ),
              _sampleMenuItem(
                fixture: SampleFixtureId.threshold4x1600m25271317917,
                label: s.sampleThresholdTitle,
                isActive: controller.activeSampleFixture ==
                    SampleFixtureId.threshold4x1600m25271317917,
              ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: LabTheme.primaryCyan.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: LabTheme.primaryCyan, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.flash_on,
                      size: 16, color: LabTheme.primaryCyan),
                  const SizedBox(width: 5),
                  Text(
                    s.samplesMenuBtn,
                    style: const TextStyle(
                      color: LabTheme.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.arrow_drop_down,
                      size: 18, color: LabTheme.primaryCyan),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Upload FIT/ZIP Button
          ElevatedButton.icon(
            onPressed: controller.isLoading ? null : () => controller.pickAndLoadFile(),
            icon: const Icon(Icons.upload_file, size: 16, color: Colors.white),
            label: Text(
              controller.locale.isItalian ? 'Carica' : 'Upload',
              style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: LabTheme.accentIndigo,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
          const SizedBox(width: 8),

          // Active Runner Profile Dropdown
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: LabTheme.cardSurfaceLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: LabTheme.border, width: 1),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: controller.activeProfile.id,
                dropdownColor: LabTheme.cardSurfaceLight,
                icon: const Icon(Icons.arrow_drop_down, color: LabTheme.primaryCyan),
                selectedItemBuilder: (context) {
                  return controller.profiles.map((p) {
                    return ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${p.name} (${p.weightKg.toStringAsFixed(0)}kg)',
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
            ),
          ),
          const SizedBox(width: 6),

          // Profile Manager Button
          IconButton(
            tooltip: s.profileTooltip,
            icon: const Icon(Icons.manage_accounts, color: LabTheme.textSecondary),
            onPressed: () {
              showDialog<void>(
                context: context,
                builder: (ctx) => ProfileManagerModal(controller: controller),
              );
            },
          ),
        ],
      ),
    );
  }

  PopupMenuItem<SampleFixtureId> _sampleMenuItem({
    required SampleFixtureId fixture,
    required String label,
    required bool isActive,
  }) {
    return PopupMenuItem<SampleFixtureId>(
      value: fixture,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isActive ? Icons.check_circle : Icons.directions_run,
            size: 16,
            color: isActive ? LabTheme.optimalGreen : LabTheme.primaryCyan,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: LabTheme.textPrimary,
                fontSize: 12.5,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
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
          color: isSelected ? LabTheme.primaryCyan.withOpacity(0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: isSelected ? Border.all(color: LabTheme.primaryCyan, width: 1) : null,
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
