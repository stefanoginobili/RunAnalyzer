import 'package:flutter/material.dart';

import '../../domain/models/runner_profile.dart';
import '../../l10n/app_strings.dart';
import '../../state/app_controller.dart';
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

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final profiles = widget.controller.profiles;

        return Dialog(
          backgroundColor: LabTheme.background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: LabTheme.border, width: 1.2),
          ),
          child: Container(
            width: 860,
            height: 620,
            padding: const EdgeInsets.all(24),
            child: Column(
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
                    if (widget.controller.rawActivity != null)
                      TextButton.icon(
                        icon: const Icon(Icons.file_download, size: 16, color: LabTheme.primaryCyan),
                        label: Text(s.importFromFitBtn, style: const TextStyle(color: LabTheme.primaryCyan, fontSize: 12)),
                        onPressed: () async {
                          await widget.controller.importProfileFromFit();
                          setState(() {
                            _selectedProfile = widget.controller.activeProfile;
                            _syncControllersFromProfile(_selectedProfile);
                          });
                        },
                      ),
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
                              label: Text(s.newProfileBtn),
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
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: isSel ? LabTheme.cardSurfaceLight : Colors.transparent,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: isSel ? LabTheme.primaryCyan : LabTheme.border.withOpacity(0.5),
                                          width: isSel ? 1.2 : 0.8,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  p.name,
                                                  style: TextStyle(
                                                    color: isSel ? LabTheme.primaryCyan : LabTheme.textPrimary,
                                                    fontSize: 12.5,
                                                    fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${p.weightKg.toStringAsFixed(0)}kg • ${p.heightCm.toStringAsFixed(0)}cm • ${p.sensorTier.shortBadge}',
                                                  style: const TextStyle(color: LabTheme.textMuted, fontSize: 10),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (isActive)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: LabTheme.optimalGreenBg.withOpacity(0.3),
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
                          child: Form(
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
                                const SizedBox(height: 14),

                                // Anthropometrics
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: _weightCtrl,
                                        decoration: InputDecoration(labelText: s.weightLabel),
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _heightCtrl,
                                        decoration: InputDecoration(labelText: s.heightLabel),
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _legCtrl,
                                        decoration: InputDecoration(labelText: s.legLengthLabel),
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),

                                // Physiological Anchors
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: _restHrCtrl,
                                        decoration: InputDecoration(labelText: s.restingHrLabel),
                                        keyboardType: TextInputType.number,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _maxHrCtrl,
                                        decoration: InputDecoration(labelText: s.maxHrLabel),
                                        keyboardType: TextInputType.number,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _lthrCtrl,
                                        decoration: InputDecoration(labelText: s.lthrLabel),
                                        keyboardType: TextInputType.number,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _paceCtrl,
                                        decoration: InputDecoration(labelText: s.thresholdPaceLabel),
                                        keyboardType: TextInputType.text,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),

                                // Optional Threshold Power (rFTPw)
                                TextFormField(
                                  controller: _rftpCtrl,
                                  decoration: InputDecoration(
                                    labelText: s.rftpWattsLabel,
                                    prefixIcon: const Icon(Icons.bolt, size: 18),
                                  ),
                                  keyboardType: TextInputType.number,
                                ),
                                const SizedBox(height: 18),

                                // Hardware Sensor Tier Dropdown
                                Text(s.sensorTierLabel, style: const TextStyle(color: LabTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold)),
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
                                        return DropdownMenuItem(value: t, child: Text(t.displayName, style: const TextStyle(fontSize: 12.5)));
                                      }).toList(),
                                      onChanged: (val) {
                                        if (val != null) setState(() => _tier = val);
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),

                                // Action Buttons
                                Row(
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
                                    const SizedBox(width: 10),
                                    OutlinedButton.icon(
                                      icon: const Icon(Icons.copy, size: 16),
                                      label: Text(s.duplicateBtn),
                                      onPressed: () async {
                                        final dup = await widget.controller.duplicateProfile(_selectedProfile.id);
                                        if (dup != null && mounted) {
                                          setState(() {
                                            _selectedProfile = dup;
                                            _syncControllersFromProfile(dup);
                                          });
                                        }
                                      },
                                    ),
                                    const Spacer(),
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
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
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
    setState(() {
      _selectedProfile = newProfile;
      _syncControllersFromProfile(newProfile);
    });
  }

  void _saveAndApply() async {
    final double weight = _parseNormalizedDouble(_weightCtrl.text, _selectedProfile.weightKg);
    final double height = _parseNormalizedDouble(_heightCtrl.text, _selectedProfile.heightCm);
    final double? leg = _legCtrl.text.trim().isNotEmpty ? _parseNormalizedDouble(_legCtrl.text, 0.0) : null;
    final int restHr = int.tryParse(_restHrCtrl.text.trim()) ?? _selectedProfile.restingHr;
    final int maxHr = int.tryParse(_maxHrCtrl.text.trim()) ?? _selectedProfile.maxHr;
    final int lthr = int.tryParse(_lthrCtrl.text.trim()) ?? _selectedProfile.lthr;
    final double pace = _parsePaceInput(_paceCtrl.text, _selectedProfile.thresholdPaceSecPerKm);
    final double? rftp = _rftpCtrl.text.trim().isNotEmpty ? _parseNormalizedDouble(_rftpCtrl.text, 0.0) : null;

    final updated = _selectedProfile.copyWith(
      name: _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : _selectedProfile.name,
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
