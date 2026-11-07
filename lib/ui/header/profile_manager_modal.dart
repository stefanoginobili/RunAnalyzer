import 'package:flutter/material.dart';
import '../../domain/models/runner_profile.dart';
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
  late SensorPlacementTier _tier;

  @override
  void initState() {
    super.initState();
    _selectedProfile = widget.controller.activeProfile;
    _initControllers(_selectedProfile);
  }

  void _initControllers(RunnerProfile p) {
    _nameCtrl = TextEditingController(text: p.name);
    _weightCtrl = TextEditingController(text: p.weightKg.toStringAsFixed(1));
    _heightCtrl = TextEditingController(text: p.heightCm.toStringAsFixed(0));
    _legCtrl = TextEditingController(text: p.explicitLegLengthCm?.toStringAsFixed(1) ?? '');
    _restHrCtrl = TextEditingController(text: p.restingHr.toString());
    _maxHrCtrl = TextEditingController(text: p.maxHr.toString());
    _lthrCtrl = TextEditingController(text: p.lthr.toString());
    _paceCtrl = TextEditingController(text: p.thresholdPaceSecPerKm.toStringAsFixed(0));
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: LabTheme.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: LabTheme.border, width: 1.2),
      ),
      child: Container(
        width: 820,
        height: 600,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Modal Header
            Row(
              children: [
                const Icon(Icons.manage_accounts, color: LabTheme.primaryCyan, size: 24),
                const SizedBox(width: 10),
                const Text(
                  'RUNNER & HARDWARE PROFILE MANAGER',
                  style: TextStyle(
                    color: LabTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const Spacer(),
                if (widget.controller.rawActivity != null)
                  TextButton.icon(
                    icon: const Icon(Icons.file_download, size: 16, color: LabTheme.primaryCyan),
                    label: const Text('Import from Loaded FIT', style: TextStyle(color: LabTheme.primaryCyan, fontSize: 12)),
                    onPressed: () async {
                      await widget.controller.importProfileFromFit();
                      setState(() {
                        _selectedProfile = widget.controller.activeProfile;
                        _initControllers(_selectedProfile);
                      });
                    },
                  ),
                IconButton(
                  icon: const Icon(Icons.close, color: LabTheme.textSecondary),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(color: LabTheme.border, height: 24),

            // Main 2-column layout (Profile List on left, Form on right)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Left: Profile List & Actions
                  SizedBox(
                    width: 260,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('SAVED PROFILES', style: TextStyle(color: LabTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold)),
                            IconButton(
                              tooltip: 'Create New Profile',
                              icon: const Icon(Icons.add_circle, color: LabTheme.primaryCyan, size: 20),
                              onPressed: _createNewProfile,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView.separated(
                            itemCount: widget.controller.profiles.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 6),
                            itemBuilder: (ctx, idx) {
                              final p = widget.controller.profiles[idx];
                              final isSelected = p.id == _selectedProfile.id;
                              final isActive = p.id == widget.controller.activeProfile.id;

                              return InkWell(
                                onTap: () {
                                  setState(() {
                                    _selectedProfile = p;
                                    _initControllers(p);
                                  });
                                },
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: isSelected ? LabTheme.cardSurfaceLight : LabTheme.cardSurface,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isSelected ? LabTheme.primaryCyan : LabTheme.border,
                                      width: isSelected ? 1.4 : 0.8,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              p.name,
                                              style: TextStyle(
                                                color: isSelected ? LabTheme.primaryCyan : LabTheme.textPrimary,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12.5,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (isActive)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                              decoration: BoxDecoration(
                                                color: LabTheme.optimalGreenBg.withOpacity(0.5),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: const Text('ACTIVE', style: TextStyle(color: LabTheme.optimalGreen, fontSize: 8.5, fontWeight: FontWeight.bold)),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${p.weightKg.toStringAsFixed(0)}kg • ${p.heightCm.toStringAsFixed(0)}cm • L0: ${p.effectiveLegLengthM.toStringAsFixed(2)}m',
                                        style: const TextStyle(color: LabTheme.textMuted, fontSize: 10.5),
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

                  const VerticalDivider(color: LabTheme.border, width: 32),

                  // Right: Profile Edit Form
                  Expanded(
                    child: Form(
                      key: _formKey,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextFormField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(labelText: 'Profile Name'),
                              style: const TextStyle(color: LabTheme.textPrimary, fontSize: 13),
                            ),
                            const SizedBox(height: 14),

                            // Row: Weight & Height
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _weightCtrl,
                                    decoration: const InputDecoration(labelText: 'Body Mass (kg)'),
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: TextFormField(
                                    controller: _heightCtrl,
                                    decoration: const InputDecoration(labelText: 'Height (cm)'),
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: TextFormField(
                                    controller: _legCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Leg Length L0 (cm)',
                                      hintText: 'Blank = Winter 0.53*H',
                                    ),
                                    keyboardType: TextInputType.number,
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
                                    decoration: const InputDecoration(labelText: 'Resting HR (bpm)'),
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: TextFormField(
                                    controller: _maxHrCtrl,
                                    decoration: const InputDecoration(labelText: 'Max HR (bpm)'),
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: TextFormField(
                                    controller: _lthrCtrl,
                                    decoration: const InputDecoration(labelText: 'LTHR (bpm)'),
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: TextFormField(
                                    controller: _paceCtrl,
                                    decoration: const InputDecoration(labelText: 'Threshold Pace (s/km)'),
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),

                            // Hardware Sensor Tier Dropdown
                            const Text('SENSOR HARDWARE PLACEMENT TIER', style: TextStyle(color: LabTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold)),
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
                                  label: const Text('Save & Apply Live'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: LabTheme.optimalGreen,
                                    foregroundColor: Colors.black,
                                  ),
                                  onPressed: _saveAndApply,
                                ),
                                const SizedBox(width: 10),
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.copy, size: 16),
                                  label: const Text('Duplicate'),
                                  onPressed: () async {
                                    final dup = await widget.controller.duplicateProfile(_selectedProfile.id);
                                    if (dup != null && mounted) {
                                      setState(() {
                                        _selectedProfile = dup;
                                        _initControllers(dup);
                                      });
                                    }
                                  },
                                ),
                                const Spacer(),
                                if (widget.controller.profiles.length > 1)
                                  IconButton(
                                    tooltip: 'Delete Profile',
                                    icon: const Icon(Icons.delete_outline, color: LabTheme.actionRed),
                                    onPressed: () async {
                                      await widget.controller.deleteProfile(_selectedProfile.id);
                                      if (mounted) {
                                        setState(() {
                                          _selectedProfile = widget.controller.activeProfile;
                                          _initControllers(_selectedProfile);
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
  }

  void _createNewProfile() async {
    final newId = 'profile-${DateTime.now().millisecondsSinceEpoch}';
    final newProfile = RunnerProfile(
      id: newId,
      name: 'New Custom Runner',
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
      _initControllers(newProfile);
    });
  }

  void _saveAndApply() async {
    final double weight = double.tryParse(_weightCtrl.text) ?? _selectedProfile.weightKg;
    final double height = double.tryParse(_heightCtrl.text) ?? _selectedProfile.heightCm;
    final double? leg = _legCtrl.text.trim().isNotEmpty ? double.tryParse(_legCtrl.text) : null;
    final int restHr = int.tryParse(_restHrCtrl.text) ?? _selectedProfile.restingHr;
    final int maxHr = int.tryParse(_maxHrCtrl.text) ?? _selectedProfile.maxHr;
    final int lthr = int.tryParse(_lthrCtrl.text) ?? _selectedProfile.lthr;
    final double pace = double.tryParse(_paceCtrl.text) ?? _selectedProfile.thresholdPaceSecPerKm;

    final updated = _selectedProfile.copyWith(
      name: _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : _selectedProfile.name,
      weightKg: weight,
      heightCm: height,
      explicitLegLengthCm: leg,
      clearExplicitLegLength: leg == null,
      restingHr: restHr,
      maxHr: maxHr,
      lthr: lthr,
      thresholdPaceSecPerKm: pace,
      sensorTier: _tier,
    );

    await widget.controller.saveProfile(updated);
    await widget.controller.selectProfile(updated.id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }
}
