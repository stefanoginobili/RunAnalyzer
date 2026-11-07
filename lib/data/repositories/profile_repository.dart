import 'dart:convert';
import '../../domain/models/raw_fit_activity.dart';
import '../../domain/models/runner_profile.dart';
import '../../platform/storage_adapter.dart';

class ProfileRepository {
  final StorageAdapter _storage;
  List<RunnerProfile> _profiles = [];
  String _activeProfileId = '';

  ProfileRepository({StorageAdapter? storage})
      : _storage = storage ?? StorageAdapter.create();

  List<RunnerProfile> get profiles => List.unmodifiable(_profiles);

  RunnerProfile get activeProfile {
    final found = _profiles.firstWhere(
      (p) => p.id == _activeProfileId,
      orElse: () => _profiles.isNotEmpty ? _profiles.first : RunnerProfile.defaultReferenceProfile(),
    );
    return found;
  }

  Future<void> initialize() async {
    final storedProfilesJson = await _storage.getString('runanalyzer_profiles');
    final storedActiveId = await _storage.getString('runanalyzer_active_profile_id');

    if (storedProfilesJson != null && storedProfilesJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(storedProfilesJson) as List<dynamic>;
        _profiles = decoded
            .map((item) => RunnerProfile.fromJson(item as Map<String, dynamic>))
            .toList();
      } catch (_) {
        _profiles = [];
      }
    }

    if (_profiles.isEmpty) {
      final defaultProfile = RunnerProfile.defaultReferenceProfile();
      _profiles = [defaultProfile];
      _activeProfileId = defaultProfile.id;
      await _persist();
    } else {
      _activeProfileId = storedActiveId ?? _profiles.first.id;
      if (!_profiles.any((p) => p.id == _activeProfileId)) {
        _activeProfileId = _profiles.first.id;
      }
    }
  }

  Future<void> selectProfile(String id) async {
    if (_profiles.any((p) => p.id == id)) {
      _activeProfileId = id;
      await _storage.setString('runanalyzer_active_profile_id', _activeProfileId);
    }
  }

  Future<RunnerProfile> createProfile(RunnerProfile profile) async {
    _profiles.add(profile);
    _activeProfileId = profile.id;
    await _persist();
    return profile;
  }

  Future<RunnerProfile> updateProfile(RunnerProfile profile) async {
    final idx = _profiles.indexWhere((p) => p.id == profile.id);
    if (idx >= 0) {
      _profiles[idx] = profile;
    } else {
      _profiles.add(profile);
    }
    await _persist();
    return profile;
  }

  Future<RunnerProfile?> duplicateProfile(String sourceId) async {
    final source = _profiles.firstWhere((p) => p.id == sourceId, orElse: () => activeProfile);
    final newId = 'profile-${DateTime.now().millisecondsSinceEpoch}';
    final duplicated = source.copyWith(
      id: newId,
      name: '${source.name} (Copy)',
    );
    _profiles.add(duplicated);
    _activeProfileId = newId;
    await _persist();
    return duplicated;
  }

  Future<bool> deleteProfile(String id) async {
    if (_profiles.length <= 1) {
      return false; // Cannot delete the sole remaining profile
    }
    _profiles.removeWhere((p) => p.id == id);
    if (_activeProfileId == id) {
      _activeProfileId = _profiles.first.id;
    }
    await _persist();
    return true;
  }

  Future<RunnerProfile> importFromFit(RawFitActivity activity, {String? customName}) async {
    final user = activity.userProfile;
    final zones = activity.zonesTarget;

    final base = RunnerProfile.defaultReferenceProfile();
    final newId = 'profile-fit-${DateTime.now().millisecondsSinceEpoch}';

    final imported = base.copyWith(
      id: newId,
      name: customName ?? 'FIT Import (${activity.fileName})',
      weightKg: user?.weightKg ?? base.weightKg,
      heightCm: user?.heightM != null ? user!.heightM! * 100.0 : base.heightCm,
      restingHr: user?.restingHeartRateBpm?.toInt() ?? base.restingHr,
      maxHr: zones?.maxHeartRateBpm?.toInt() ?? base.maxHr,
      lthr: zones?.thresholdHeartRateBpm?.toInt() ?? base.lthr,
      rFtpWatts: zones?.functionalThresholdPowerWatts ?? base.rFtpWatts,
    );

    return createProfile(imported);
  }

  Future<void> _persist() async {
    final encoded = jsonEncode(_profiles.map((p) => p.toJson()).toList());
    await _storage.setString('runanalyzer_profiles', encoded);
    await _storage.setString('runanalyzer_active_profile_id', _activeProfileId);
  }
}
