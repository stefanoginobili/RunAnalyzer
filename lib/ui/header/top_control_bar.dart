import 'package:flutter/material.dart';
import '../../state/app_controller.dart';
import '../theme/lab_theme.dart';
import 'profile_manager_modal.dart';

class TopControlBar extends StatelessWidget {
  final AppController controller;

  const TopControlBar({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'RUNANALYZER',
                    style: TextStyle(
                      color: LabTheme.textPrimary,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      letterSpacing: 1.2,
                    ),
                  ),
                  Text(
                    'BIOMECHANICS & COACH LAB',
                    style: TextStyle(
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
          const Spacer(),

          // Load Sample Run Button
          OutlinedButton.icon(
            onPressed: controller.isLoading ? null : () => controller.loadSampleActivity(),
            icon: const Icon(Icons.flash_on, size: 16, color: LabTheme.primaryCyan),
            label: const Text(
              'Load Sample Run (24915433799.zip)',
              style: TextStyle(color: LabTheme.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: LabTheme.primaryCyan, width: 1),
              backgroundColor: LabTheme.primaryCyan.withOpacity(0.08),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
          const SizedBox(width: 10),

          // Upload FIT/ZIP Button
          ElevatedButton.icon(
            onPressed: controller.isLoading ? null : () => controller.pickAndLoadFile(),
            icon: const Icon(Icons.upload_file, size: 16, color: Colors.white),
            label: const Text(
              'Upload .FIT / .ZIP',
              style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: LabTheme.accentIndigo,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
          const SizedBox(width: 16),

          // Active Runner Profile Dropdown
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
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
          const SizedBox(width: 8),

          // Profile Manager Button
          IconButton(
            tooltip: 'Runner & Hardware Profile Manager',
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
}
