import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/models/runner_profile.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../common/responsive.dart';
import '../theme/lab_theme.dart';

class ProfileManagerModal extends StatefulWidget {
  final AppController controller;

  const ProfileManagerModal({super.key, required this.controller});

  @override
  State<ProfileManagerModal> createState() => _ProfileManagerModalState();
}

class _ProfileManagerModalState extends State<ProfileManagerModal> {
  late RunnerProfile _selectedProfile;
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameCtrl;
  late TextEditingController _weightCtrl;
  late TextEditingController _heightCtrl;
  late TextEditingController _legCtrl;
  late TextEditingController _restHrCtrl;
  late TextEditingController _maxHrCtrl;
  late TextEditingController _lthrCtrl;
  late TextEditingController _paceCtrl;
  late TextEditingController _rftpCtrl;
  late SensorPlacementTier _tier;

  @override
  void initState() {
    super.initState();
    _selectedProfile = widget.controller.activeProfile;
    _nameCtrl = TextEditingController();
    _weightCtrl = TextEditingController();
    _heightCtrl = TextEditingController();
    _legCtrl = TextEditingController();
    _restHrCtrl = TextEditingController();
    _maxHrCtrl = TextEditingController();
    _lthrCtrl = TextEditingController();
    _paceCtrl = TextEditingController();
    _rftpCtrl = TextEditingController();
    _syncControllersFromProfile(_selectedProfile);
  }

  void _syncControllersFromProfile(RunnerProfile p) {
    _nameCtrl.text = p.name;
    _weightCtrl.text = p.weightKg.toStringAsFixed(1);
    _heightCtrl.text = p.heightCm.toStringAsFixed(0);
    _legCtrl.text = p.explicitLegLengthCm?.toStringAsFixed(1) ?? '';
    _restHrCtrl.text = p.restingHr.toString();
    _maxHrCtrl.text = p.maxHr.toString();
    _lthrCtrl.text = p.lthr.toString();
    _paceCtrl.text = _formatPace(p.thresholdPaceSecPerKm);
    _rftpCtrl.text = p.rFtpWatts != null ? p.rFtpWatts!.toStringAsFixed(0) : '';
    _tier = p.sensorTier;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _weightCtrl.dispose();
    _heightCtrl.dispose();
    _legCtrl.dispose();
    _restHrCtrl.dispose();
    _maxHrCtrl.dispose();
    _lthrCtrl.dispose();
    _paceCtrl.dispose();
    _rftpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.controller.locale);
    final screenSize = MediaQuery.sizeOf(context);
    final isDesktopModal =
        screenSize.width >= Responsive.profileModalDesktopMinWidth;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final profiles = widget.controller.profiles;

        if (isDesktopModal) {
          final clampedHeight = math.min(620.0, screenSize.height - 48.0);
          return Dialog(
            backgroundColor: LabTheme.background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: LabTheme.border, width: 1.2),
            ),
            child: Container(
              width: 860,
              height: clampedHeight,
              padding: const EdgeInsets.all(24),
              child: _buildDesktopBody(context, s, profiles),
            ),
          );
        }

        final isMobile = Responsive.isMobile(context);
        final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
        final safePad = MediaQuery.paddingOf(context);
        final maxDialogHeight = math.max(
          220.0,
          screenSize.height -
              viewInsetsBottom -
              safePad.vertical -
              (isMobile ? 20.0 : 36.0),
        );

        return SafeArea(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            padding: EdgeInsets.only(bottom: viewInsetsBottom),
            child: MediaQuery.removeViewInsets(
              context: context,
              removeBottom: true,
              child: Dialog(
                backgroundColor: LabTheme.background,
                insetPadding: EdgeInsets.all(isMobile ? 8 : 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: LabTheme.border, width: 1.2),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 680,
                    maxHeight: maxDialogHeight,
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(isMobile ? 14 : 20),
                    child: _buildMobileBody(
                      context,
                      s,
                      profiles,
                      screenWidth: screenSize.width,
                      isMobile: isMobile,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDesktopBody(
    BuildContext context,
    AppStrings s,
    List<RunnerProfile> profiles,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Modal Header
        Row(
          children: [
            const Icon(Icons.manage_accounts, color: LabTheme.primaryCyan, size: 24),
            const SizedBox(width: 10),
            Text(
              s.profileModalTitle,
              style: const TextStyle(
                color: LabTheme.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            const Spacer(),
            if (widget.controller.rawActivity != null) _buildImportFitButton(s),
            const SizedBox(width: 10),
            IconButton(
              icon: const Icon(Icons.close, color: LabTheme.textSecondary),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Divider(color: LabTheme.border, height: 1),
        const SizedBox(height: 16),

        // Main Content (Master-Detail)
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left: Profile List (30% width)
              SizedBox(
                width: 250,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(
                        s.newProfileBtn.replaceFirst(RegExp(r'^\+\s*'), ''),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: LabTheme.primaryCyan.withOpacity(0.15),
                        foregroundColor: LabTheme.primaryCyan,
                        elevation: 0,
                        side: const BorderSide(color: LabTheme.primaryCyan, width: 1),
                      ),
                      onPressed: _createNewProfile,
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.separated(
                        itemCount: profiles.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (ctx, i) {
                          final p = profiles[i];
                          final isSel = p.id == _selectedProfile.id;
                          final isActive =
                              p.id == widget.controller.activeProfile.id;

                          return InkWell(
                            onTap: () {
                              setState(() {
                                _selectedProfile = p;
                                _syncControllersFromProfile(p);
                              });
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? LabTheme.cardSurfaceLight
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSel
                                      ? LabTheme.primaryCyan
                                      : LabTheme.border.withOpacity(0.5),
                                  width: isSel ? 1.2 : 0.8,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.name,
                                          style: TextStyle(
                                            color: isSel
                                                ? LabTheme.primaryCyan
                                                : LabTheme.textPrimary,
                                            fontSize: 12.5,
                                            fontWeight: isSel
                                                ? FontWeight.bold
                                                : FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${p.weightKg.toStringAsFixed(0)}kg • ${p.heightCm.toStringAsFixed(0)}cm • ${p.sensorTier.shortBadge}',
                                          style: const TextStyle(
                                            color: LabTheme.textMuted,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isActive)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: LabTheme.optimalGreenBg
                                            .withOpacity(0.3),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        s.statusOptimal.toUpperCase(),
                                        style: const TextStyle(
                                          color: LabTheme.optimalGreen,
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Container(width: 1, color: LabTheme.border),
              const SizedBox(width: 24),

              // Right: Profile Form Details (70% width)
              Expanded(
                child: SingleChildScrollView(
                  child: _buildProfileForm(s, profiles, isCompact: false),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMobileBody(
    BuildContext context,
    AppStrings s,
    List<RunnerProfile> profiles, {
    required double screenWidth,
    required bool isMobile,
  }) {
    final hasActivity = widget.controller.rawActivity != null;
    final showInlineImport = hasActivity && screenWidth >= 520;
    final showToolbarImport = hasActivity && screenWidth < 520;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Responsive Header
        Row(
          children: [
            const Icon(
              Icons.manage_accounts,
              color: LabTheme.primaryCyan,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                s.profileModalTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: LabTheme.textPrimary,
                  fontSize: isMobile ? 13.5 : 15,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            if (showInlineImport) ...[
              const SizedBox(width: 8),
              _buildImportFitButton(s),
            ],
            IconButton(
              icon: const Icon(Icons.close, color: LabTheme.textSecondary),
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        if (showToolbarImport) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: _buildImportFitButton(s, compact: true),
          ),
        ],
        const SizedBox(height: 10),
        const Divider(color: LabTheme.border, height: 1),
        const SizedBox(height: 10),

        // Horizontal Profile Picker Strip + New Button
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.add, size: 15),
                label: Text(
                  s.newProfileBtn.replaceFirst(RegExp(r'^\+\s*'), ''),
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: LabTheme.primaryCyan.withOpacity(0.14),
                  foregroundColor: LabTheme.primaryCyan,
                  side: const BorderSide(color: LabTheme.primaryCyan, width: 1),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: _createNewProfile,
              ),
              const SizedBox(width: 8),
              for (final p in profiles) ...[
                _buildProfileChip(p),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Scrollable Profile Form
        Flexible(
          child: SingleChildScrollView(
            child: _buildProfileForm(s, profiles, isCompact: true),
          ),
        ),
      ],
    );
  }

  Widget _buildProfileChip(RunnerProfile p) {
    final isSel = p.id == _selectedProfile.id;
    final isActive = p.id == widget.controller.activeProfile.id;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedProfile = p;
          _syncControllersFromProfile(p);
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isSel ? LabTheme.cardSurfaceLight : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSel ? LabTheme.primaryCyan : LabTheme.border,
            width: isSel ? 1.2 : 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isActive) ...[
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: LabTheme.optimalGreen,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 210),
              child: Text(
                '${p.name} (${p.weightKg.toStringAsFixed(0)}kg)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isSel ? LabTheme.primaryCyan : LabTheme.textPrimary,
                  fontSize: 11.5,
                  fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImportFitButton(AppStrings s, {bool compact = false}) {
    return TextButton.icon(
      icon: const Icon(Icons.file_download, size: 15, color: LabTheme.primaryCyan),
      label: Text(
        s.importFromFitBtn,
        style: TextStyle(
          color: LabTheme.primaryCyan,
          fontSize: compact ? 11.5 : 12,
        ),
      ),
      style: TextButton.styleFrom(
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
            : null,
        minimumSize: compact ? const Size(0, 32) : null,
        tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
      ),
      onPressed: () async {
        await widget.controller.importProfileFromFit();
        if (!mounted) return;
        setState(() {
          _selectedProfile = widget.controller.activeProfile;
          _syncControllersFromProfile(_selectedProfile);
        });
      },
    );
  }

  Widget _buildProfileForm(
    AppStrings s,
    List<RunnerProfile> profiles, {
    required bool isCompact,
  }) {
    final gap = isCompact ? 12.0 : 14.0;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Name Field
          TextFormField(
            controller: _nameCtrl,
            decoration: InputDecoration(
              labelText: s.profileNameLabel,
              prefixIcon: const Icon(Icons.person, size: 18),
            ),
          ),
          SizedBox(height: gap),

          // Anthropometrics (responsive 3-col / 2-col / 1-col)
          _buildResponsiveFieldGrid([
            TextFormField(
              controller: _weightCtrl,
              decoration: InputDecoration(labelText: s.weightLabel),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            TextFormField(
              controller: _heightCtrl,
              decoration: InputDecoration(labelText: s.heightLabel),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            TextFormField(
              controller: _legCtrl,
              decoration: InputDecoration(labelText: s.legLengthLabel),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ]),
          SizedBox(height: gap),

          // Physiological Anchors (responsive 4-col / 2-col / 1-col)
          _buildResponsiveFieldGrid([
            TextFormField(
              controller: _restHrCtrl,
              decoration: InputDecoration(labelText: s.restingHrLabel),
              keyboardType: TextInputType.number,
            ),
            TextFormField(
              controller: _maxHrCtrl,
              decoration: InputDecoration(labelText: s.maxHrLabel),
              keyboardType: TextInputType.number,
            ),
            TextFormField(
              controller: _lthrCtrl,
              decoration: InputDecoration(labelText: s.lthrLabel),
              keyboardType: TextInputType.number,
            ),
            TextFormField(
              controller: _paceCtrl,
              decoration: InputDecoration(labelText: s.thresholdPaceLabel),
              keyboardType: TextInputType.text,
            ),
          ]),
          SizedBox(height: gap),

          // Optional Threshold Power (rFTPw)
          TextFormField(
            controller: _rftpCtrl,
            decoration: InputDecoration(
              labelText: s.rftpWattsLabel,
              prefixIcon: const Icon(Icons.bolt, size: 18),
            ),
            keyboardType: TextInputType.number,
          ),
          SizedBox(height: isCompact ? 14 : 18),

          // Hardware Sensor Tier Dropdown
          Text(
            s.sensorTierLabel,
            style: const TextStyle(
              color: LabTheme.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: LabTheme.cardSurfaceLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: LabTheme.border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<SensorPlacementTier>(
                value: _tier,
                isExpanded: true,
                dropdownColor: LabTheme.cardSurfaceLight,
                items: SensorPlacementTier.values.map((t) {
                  return DropdownMenuItem(
                    value: t,
                    child: Text(
                      t.displayName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _tier = val);
                },
              ),
            ),
          ),
          SizedBox(height: isCompact ? 18 : 24),

          // Wrapped Action Bar
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ElevatedButton.icon(
                    icon: const Icon(Icons.check, size: 16),
                    label: Text(s.saveAndApplyBtn),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: LabTheme.optimalGreen,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: _saveAndApply,
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.copy, size: 16),
                    label: Text(s.duplicateBtn),
                    onPressed: () async {
                      final dup = await widget.controller
                          .duplicateProfile(_selectedProfile.id);
                      if (dup != null && mounted) {
                        setState(() {
                          _selectedProfile = dup;
                          _syncControllersFromProfile(dup);
                        });
                      }
                    },
                  ),
                ],
              ),
              if (profiles.length > 1)
                IconButton(
                  tooltip: s.deleteProfileTooltip,
                  icon: const Icon(Icons.delete_outline, color: LabTheme.actionRed),
                  onPressed: () async {
                    await widget.controller.deleteProfile(_selectedProfile.id);
                    if (mounted) {
                      setState(() {
                        _selectedProfile = widget.controller.activeProfile;
                        _syncControllersFromProfile(_selectedProfile);
                      });
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildResponsiveFieldGrid(List<Widget> fields) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        if (w >= 520.0) {
          return Row(
            children: [
              for (int i = 0; i < fields.length; i++) ...[
                if (i > 0) const SizedBox(width: 14),
                Expanded(child: fields[i]),
              ],
            ],
          );
        }
        if (w >= 300.0) {
          final rows = <Widget>[];
          for (int i = 0; i < fields.length; i += 2) {
            if (i > 0) rows.add(const SizedBox(height: 12));
            if (i + 1 < fields.length) {
              rows.add(
                Row(
                  children: [
                    Expanded(child: fields[i]),
                    const SizedBox(width: 10),
                    Expanded(child: fields[i + 1]),
                  ],
                ),
              );
            } else {
              rows.add(fields[i]);
            }
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < fields.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              fields[i],
            ],
          ],
        );
      },
    );
  }

  void _createNewProfile() async {
    final newId = 'profile-${DateTime.now().millisecondsSinceEpoch}';
    final newProfile = RunnerProfile(
      id: newId,
      name: 'Custom Runner',
      weightKg: 70.0,
      heightCm: 175.0,
      restingHr: 50,
      maxHr: 185,
      lthr: 168,
      thresholdPaceSecPerKm: 270.0,
      watchModel: 'Garmin Epix 2 Pro',
      hrSensorModel: 'Garmin HRM-200 Chest Strap',
      dynamicsSensorModel: 'Garmin Running Dynamics Pod',
      sensorTier: SensorPlacementTier.tier1PelvicCoM,
    );
    await widget.controller.createProfile(newProfile);
    if (!mounted) return;
    setState(() {
      _selectedProfile = newProfile;
      _syncControllersFromProfile(newProfile);
    });
  }

  void _saveAndApply() async {
    final double weight =
        _parseNormalizedDouble(_weightCtrl.text, _selectedProfile.weightKg);
    final double height =
        _parseNormalizedDouble(_heightCtrl.text, _selectedProfile.heightCm);
    final double? leg = _legCtrl.text.trim().isNotEmpty
        ? _parseNormalizedDouble(_legCtrl.text, 0.0)
        : null;
    final int restHr =
        int.tryParse(_restHrCtrl.text.trim()) ?? _selectedProfile.restingHr;
    final int maxHr =
        int.tryParse(_maxHrCtrl.text.trim()) ?? _selectedProfile.maxHr;
    final int lthr =
        int.tryParse(_lthrCtrl.text.trim()) ?? _selectedProfile.lthr;
    final double pace =
        _parsePaceInput(_paceCtrl.text, _selectedProfile.thresholdPaceSecPerKm);
    final double? rftp = _rftpCtrl.text.trim().isNotEmpty
        ? _parseNormalizedDouble(_rftpCtrl.text, 0.0)
        : null;

    final updated = _selectedProfile.copyWith(
      name: _nameCtrl.text.trim().isNotEmpty
          ? _nameCtrl.text.trim()
          : _selectedProfile.name,
      weightKg: weight,
      heightCm: height,
      explicitLegLengthCm: (leg != null && leg > 0.0) ? leg : null,
      clearExplicitLegLength: leg == null || leg <= 0.0,
      restingHr: restHr,
      maxHr: maxHr,
      lthr: lthr,
      thresholdPaceSecPerKm: pace,
      rFtpWatts: (rftp != null && rftp > 0.0) ? rftp : null,
      clearRFtpWatts: rftp == null || rftp <= 0.0,
      sensorTier: _tier,
    );

    await widget.controller.saveAndActivateProfile(updated);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  double _parseNormalizedDouble(String text, double fallback) {
    final clean = text.trim().replaceAll(',', '.');
    return double.tryParse(clean) ?? fallback;
  }

  double _parsePaceInput(String text, double fallback) {
    final clean = text.trim();
    if (clean.contains(':')) {
      final parts = clean.split(':');
      if (parts.length == 2) {
        final m = int.tryParse(parts[0].trim()) ?? 0;
        final s = double.tryParse(parts[1].trim().replaceAll(',', '.')) ?? 0.0;
        if (m > 0 || s > 0) return (m * 60.0) + s;
      }
    }
    final parsed = double.tryParse(clean.replaceAll(',', '.'));
    if (parsed != null && parsed > 0.0) return parsed;
    return fallback;
  }

  static String _formatPace(double secPerKm) {
    if (secPerKm <= 0.0 || secPerKm.isNaN || secPerKm.isInfinite) return '4:35';
    final totalSec = secPerKm.round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
