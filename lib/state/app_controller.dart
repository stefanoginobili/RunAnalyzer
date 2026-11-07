import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../data/fit/activity_ingestor.dart';
import '../data/repositories/profile_repository.dart';
import '../domain/models/analyzed_activity.dart';
import '../domain/models/raw_fit_activity.dart';
import '../domain/models/runner_profile.dart';
import '../domain/services/activity_analyzer.dart';
import '../platform/file_picker_adapter.dart';

class AppController extends ChangeNotifier {
  final ProfileRepository profileRepo;
  final ActivityIngestor activityIngestor;
  final ActivityAnalyzer activityAnalyzer;
  final FilePickerAdapter filePicker;

  RawFitActivity? _rawActivity;
  AnalyzedActivity? _analyzedActivity;
  bool _isLoading = false;
  String? _errorMessage;

  // UI Interactive Toggles
  bool _useDistanceXAxis = true;
  bool _useSmoothedStream = true;
  int? _hoveredSampleIndex;
  int _selectedScatterMode = 0; // 0: GCT vs k_leg, 1: Cadence vs GCT, 2: Pace vs VR, 3: Grade vs k_leg
  bool _showGarminLapsInTable = false;

  AppController({
    ProfileRepository? profileRepo,
    this.activityIngestor = const ActivityIngestor(),
    this.activityAnalyzer = const ActivityAnalyzer(),
    FilePickerAdapter? filePicker,
  })  : profileRepo = profileRepo ?? ProfileRepository(),
        filePicker = filePicker ?? FilePickerAdapter.create();

  RawFitActivity? get rawActivity => _rawActivity;
  AnalyzedActivity? get analyzedActivity => _analyzedActivity;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  bool get useDistanceXAxis => _useDistanceXAxis;
  bool get useSmoothedStream => _useSmoothedStream;
  int? get hoveredSampleIndex => _hoveredSampleIndex;
  int get selectedScatterMode => _selectedScatterMode;
  bool get showGarminLapsInTable => _showGarminLapsInTable;

  RunnerProfile get activeProfile => profileRepo.activeProfile;
  List<RunnerProfile> get profiles => profileRepo.profiles;

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    try {
      await profileRepo.initialize();
      await loadSampleActivity();
    } catch (e) {
      _errorMessage = 'Initialization error: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadSampleActivity() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final byteData = await rootBundle.load('test/fixtures/24915433799.zip');
      final bytes = byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes);
      ingestAndAnalyzeBytes(bytes, '24915433799.zip');
    } catch (e) {
      _errorMessage = 'Could not load bundled sample: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> pickAndLoadFile() async {
    final picked = await filePicker.pickActivityFile();
    if (picked == null) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      ingestAndAnalyzeBytes(picked.bytes, picked.name);
    } catch (e) {
      _errorMessage = 'Failed to parse file "${picked.name}": $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void ingestAndAnalyzeBytes(Uint8List bytes, String fileName) {
    try {
      _rawActivity = activityIngestor.ingestBytes(bytes, fileName: fileName);
      _analyzedActivity = activityAnalyzer.analyze(_rawActivity!, activeProfile);
      _errorMessage = null;
    } catch (e) {
      _errorMessage = 'Error processing activity: $e';
    }
    notifyListeners();
  }

  void reanalyze() {
    if (_rawActivity != null) {
      _analyzedActivity = activityAnalyzer.analyze(_rawActivity!, activeProfile);
      notifyListeners();
    }
  }

  Future<void> selectProfile(String profileId) async {
    await profileRepo.selectProfile(profileId);
    reanalyze();
  }

  Future<void> saveProfile(RunnerProfile profile) async {
    await profileRepo.updateProfile(profile);
    reanalyze();
  }

  Future<void> createProfile(RunnerProfile profile) async {
    await profileRepo.createProfile(profile);
    reanalyze();
  }

  Future<RunnerProfile?> duplicateProfile(String profileId) async {
    final dup = await profileRepo.duplicateProfile(profileId);
    reanalyze();
    return dup;
  }

  Future<bool> deleteProfile(String profileId) async {
    final res = await profileRepo.deleteProfile(profileId);
    reanalyze();
    return res;
  }

  Future<void> importProfileFromFit() async {
    if (_rawActivity != null) {
      await profileRepo.importFromFit(_rawActivity!);
      reanalyze();
    }
  }

  void setHoveredIndex(int? idx) {
    if (_hoveredSampleIndex != idx) {
      _hoveredSampleIndex = idx;
      notifyListeners();
    }
  }

  void toggleXAxis(bool useDistance) {
    _useDistanceXAxis = useDistance;
    notifyListeners();
  }

  void toggleSmoothing(bool useSmoothed) {
    _useSmoothedStream = useSmoothed;
    notifyListeners();
  }

  void setScatterMode(int mode) {
    _selectedScatterMode = mode;
    notifyListeners();
  }

  void toggleLapTable(bool showGarminLaps) {
    _showGarminLapsInTable = showGarminLaps;
    notifyListeners();
  }
}
