import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../data/fit/activity_ingestor.dart';
import '../data/repositories/profile_repository.dart';
import '../domain/models/activity_trim.dart';
import '../domain/models/analyzed_activity.dart';
import '../domain/models/app_locale.dart';
import '../domain/models/editable_lap.dart';
import '../domain/models/raw_fit_activity.dart';
import '../domain/models/runner_profile.dart';
import '../domain/models/session_run_type.dart';
import '../domain/services/activity_analyzer.dart';
import '../platform/file_picker_adapter.dart';
import '../platform/storage_adapter.dart';

enum SampleFixtureId {
  longRun24915433799(
    assetPath: 'test/fixtures/24915433799.zip',
    fileName: '24915433799.zip',
  ),
  threshold4x1600m25271317917(
    assetPath: 'test/fixtures/25271317917.zip',
    fileName: '25271317917.zip',
  );

  final String assetPath;
  final String fileName;

  const SampleFixtureId({
    required this.assetPath,
    required this.fileName,
  });
}

class AppController extends ChangeNotifier {
  final ProfileRepository profileRepo;
  final ActivityIngestor activityIngestor;
  final ActivityAnalyzer activityAnalyzer;
  final FilePickerAdapter filePicker;
  final StorageAdapter _storage;

  RawFitActivity? _rawActivity;
  PreparedRawActivity? _preparedActivity;
  AnalyzedActivity? _analyzedActivity;
  bool _isLoading = false;
  String? _errorMessage;

  // Sprint 2: Localization & Session Run Type State
  AppLocale _locale = AppLocale.en;
  SessionRunType _activeRunType = SessionRunType.easyAerobic;
  SessionRunType _autoDetectedRunType = SessionRunType.easyAerobic;
  bool _isRunTypeManualOverride = false;
  int _analysisRevision = 0;

  // Sprint 4: Activity Trimming & Dual Sample State
  ActivityTrimRange? _activeTrimRange;
  TrimMode _trimMode = TrimMode.untrimmed;
  bool _isTrimSuggestionDismissed = false;
  bool _isTrimPanelExpanded = false;
  SampleFixtureId? _activeSampleFixture;

  // Sprint 5: In-Memory Editable Lap & Phase Session State
  List<EditableLap> _editableLaps = const [];
  LapSource _lapSource = LapSource.fitOriginal;
  bool _isPhaseAlignedStartTrim = false;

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
    StorageAdapter? storage,
  })  : _storage = storage ?? StorageAdapter.create(),
        profileRepo = profileRepo ?? ProfileRepository(storage: storage),
        filePicker = filePicker ?? FilePickerAdapter.create();

  RawFitActivity? get rawActivity => _rawActivity;
  PreparedRawActivity? get preparedActivity => _preparedActivity;
  AnalyzedActivity? get analyzedActivity => _analyzedActivity;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  AppLocale get locale => _locale;
  SessionRunType get activeRunType => _activeRunType;
  SessionRunType get autoDetectedRunType => _autoDetectedRunType;
  bool get isRunTypeManualOverride => _isRunTypeManualOverride;
  int get analysisRevision => _analysisRevision;

  ActivityTrimRange? get activeTrimRange => _activeTrimRange;
  TrimMode get trimMode => _trimMode;
  bool get isTrimSuggestionDismissed => _isTrimSuggestionDismissed;
  bool get isTrimPanelExpanded => _isTrimPanelExpanded;
  TrimDetectionResult? get trimDetection => _preparedActivity?.trimDetection;
  SampleFixtureId? get activeSampleFixture => _activeSampleFixture;

  List<EditableLap> get editableLaps => _editableLaps;
  LapSource get lapSource => _lapSource;

  ActivityTrimRange? get availablePhaseTrimRange {
    final prepared = _preparedActivity;
    if (prepared == null) return null;
    if (_lapSource == LapSource.fitOriginal &&
        prepared.trimDetection.hasExplicitFitTrim &&
        prepared.trimDetection.explicitFitRange != null &&
        _editableLaps.every((l) => !l.isPhaseManuallyEdited)) {
      return prepared.trimDetection.explicitFitRange;
    }
    return activityAnalyzer.lapEditor.detectPhaseTrimRange(
      editableLaps: _editableLaps,
      fullCleaned: prepared.fullCleanedRecords,
      trimDetector: activityAnalyzer.trimDetector,
    );
  }

  bool get canApplyPhaseTrim {
    final candidate = availablePhaseTrimRange;
    final active = _activeTrimRange;
    if (candidate == null || active == null) return false;
    return (candidate.startDistanceM - active.startDistanceM).abs() > 5.0 ||
        (candidate.endDistanceM - active.endDistanceM).abs() > 5.0;
  }

  bool get useDistanceXAxis => _useDistanceXAxis;
  bool get useSmoothedStream => _useSmoothedStream;
  int? get hoveredSampleIndex => _hoveredSampleIndex;
  int get selectedScatterMode => _selectedScatterMode;
  bool get showGarminLapsInTable => _showGarminLapsInTable;

  RunnerProfile get activeProfile => profileRepo.activeProfile;
  RunnerProfile get currentProfile => activeProfile;
  List<RunnerProfile> get profiles => profileRepo.profiles;

  Future<void> initialize({String? systemLanguageCode}) async {
    _isLoading = true;
    notifyListeners();

    try {
      // 1. Resolve Locale (localStorage -> system language -> 'en')
      final storedLocale = await _storage.getString('run_analyzer.preferred_locale_v1');
      if (storedLocale != null && storedLocale.isNotEmpty) {
        _locale = AppLocale.fromCode(storedLocale);
      } else if (systemLanguageCode != null) {
        _locale = AppLocale.fromCode(systemLanguageCode);
      } else {
        try {
          final sysLang = PlatformDispatcher.instance.locale.languageCode;
          _locale = AppLocale.fromCode(sysLang);
        } catch (_) {
          _locale = AppLocale.en;
        }
      }

      await profileRepo.initialize();
    } catch (e) {
      _errorMessage = 'Initialization error: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setLocale(AppLocale newLocale) async {
    if (_locale != newLocale) {
      _locale = newLocale;
      await _storage.setString('run_analyzer.preferred_locale_v1', newLocale.code);
      _analysisRevision++;
      reanalyze();
    }
  }

  void setManualRunType(SessionRunType runType) {
    _activeRunType = runType;
    _isRunTypeManualOverride = true;
    _analysisRevision++;
    reanalyze();
  }

  void resetRunTypeToAuto() {
    _isRunTypeManualOverride = false;
    _activeRunType = _autoDetectedRunType;
    _analysisRevision++;
    reanalyze();
  }

  Future<void> loadSampleActivity([
    SampleFixtureId fixture = SampleFixtureId.longRun24915433799,
  ]) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final byteData = await rootBundle.load(fixture.assetPath);
      final bytes = byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes);
      ingestAndAnalyzeBytes(bytes, fixture.fileName, sampleFixture: fixture);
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

  void ingestAndAnalyzeBytes(
    Uint8List bytes,
    String fileName, {
    SampleFixtureId? sampleFixture,
  }) {
    try {
      _rawActivity = activityIngestor.ingestBytes(bytes, fileName: fileName);
      _preparedActivity = activityAnalyzer.prepare(_rawActivity!);
      _activeSampleFixture = sampleFixture;
      _isRunTypeManualOverride = false; // Reset to auto-detection on new file
      _isTrimSuggestionDismissed = false;
      _hoveredSampleIndex = null;

      final det = _preparedActivity!.trimDetection;
      final fullDist = _preparedActivity!.fullRange.rawTotalDistanceM;
      final hasPositiveFitLaps =
          det.resolvedRawLaps.any((l) => l.rawDistanceM > 1e-6);
      if (hasPositiveFitLaps) {
        _editableLaps = activityAnalyzer.lapEditor.fromFitLaps(
          resolvedRawLaps: det.resolvedRawLaps,
          rawTotalDistanceM: fullDist,
        );
        _lapSource = LapSource.fitOriginal;
      } else {
        _editableLaps = activityAnalyzer.lapEditor.fromAuto1Km(
          rawTotalDistanceM: fullDist,
        );
        _lapSource = LapSource.auto1Km;
      }

      if (det.hasExplicitFitTrim && det.explicitFitRange != null) {
        _activeTrimRange = det.explicitFitRange!;
        _trimMode = TrimMode.autoExplicitFit;
        _isPhaseAlignedStartTrim = det.hasExplicitWarmup;
        _isTrimPanelExpanded = true;
      } else if (det.hasHeuristicSuggestion && det.heuristicRange != null) {
        _activeTrimRange = _preparedActivity!.fullRange;
        _trimMode = TrimMode.suggestedHeuristic;
        _isPhaseAlignedStartTrim = false;
        _isTrimPanelExpanded = true;
      } else {
        _activeTrimRange = _preparedActivity!.fullRange;
        _trimMode = TrimMode.untrimmed;
        _isPhaseAlignedStartTrim = false;
        _isTrimPanelExpanded = false;
      }

      _runAnalyzePrepared();
    } catch (e) {
      _errorMessage = 'Error processing activity: $e';
    }
    notifyListeners();
  }

  void applySuggestedTrim() {
    final suggested = _preparedActivity?.trimDetection.heuristicRange;
    if (_preparedActivity == null || suggested == null) return;
    _activeTrimRange = suggested;
    _trimMode = TrimMode.appliedHeuristic;
    _isPhaseAlignedStartTrim = false;
    _isTrimSuggestionDismissed = false;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
  }

  void dismissTrimSuggestion() {
    _isTrimSuggestionDismissed = true;
    if (_trimMode == TrimMode.suggestedHeuristic && _preparedActivity != null) {
      _trimMode = TrimMode.untrimmed;
      _isPhaseAlignedStartTrim = false;
      _runAnalyzePrepared();
    }
    notifyListeners();
  }

  void reapplyExplicitFitTrim() {
    final explicit = _preparedActivity?.trimDetection.explicitFitRange;
    if (_preparedActivity == null || explicit == null) return;
    _activeTrimRange = explicit;
    _trimMode = TrimMode.autoExplicitFit;
    _isPhaseAlignedStartTrim = _preparedActivity!.trimDetection.hasExplicitWarmup;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
  }

  void applyPhaseTrim() {
    final prepared = _preparedActivity;
    final target = availablePhaseTrimRange;
    if (prepared == null || target == null) return;

    final explicit = prepared.trimDetection.explicitFitRange;
    final matchesFit = explicit != null &&
        _lapSource == LapSource.fitOriginal &&
        (explicit.startDistanceM - target.startDistanceM).abs() <= 5.0 &&
        (explicit.endDistanceM - target.endDistanceM).abs() <= 5.0;

    _activeTrimRange = target;
    _isPhaseAlignedStartTrim = target.startDistanceM > 5.0;
    _trimMode = matchesFit ? TrimMode.autoExplicitFit : TrimMode.manual;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
  }

  void resetTrimToFull() {
    final prepared = _preparedActivity;
    if (prepared == null) return;
    _activeTrimRange = prepared.fullRange;
    _isPhaseAlignedStartTrim = false;
    if (prepared.trimDetection.hasHeuristicSuggestion && !_isTrimSuggestionDismissed) {
      _trimMode = TrimMode.suggestedHeuristic;
    } else {
      _trimMode = TrimMode.untrimmed;
    }
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
  }

  void setManualTrimRange(double startM, double endM) {
    final prepared = _preparedActivity;
    if (prepared == null) return;
    final projected = activityAnalyzer.trimDetector.projectRangeFromDistance(
      fullCleaned: prepared.fullCleanedRecords,
      startDistanceM: startM,
      endDistanceM: endM,
    );
    _activeTrimRange = projected;
    _isPhaseAlignedStartTrim = false;
    if (!projected.isTrimmed) {
      if (prepared.trimDetection.hasHeuristicSuggestion && !_isTrimSuggestionDismissed) {
        _trimMode = TrimMode.suggestedHeuristic;
      } else {
        _trimMode = TrimMode.untrimmed;
      }
    } else {
      _trimMode = TrimMode.manual;
    }
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
  }

  void resetLapsToFit() {
    final prepared = _preparedActivity;
    if (prepared == null) return;
    final det = prepared.trimDetection;
    final fullDist = prepared.fullRange.rawTotalDistanceM;
    final hasPositiveFitLaps =
        det.resolvedRawLaps.any((l) => l.rawDistanceM > 1e-6);
    final updated = activityAnalyzer.lapEditor.fromFitLaps(
      resolvedRawLaps: det.resolvedRawLaps,
      rawTotalDistanceM: fullDist,
    );
    _commitEditableLaps(
      updated,
      hasPositiveFitLaps ? LapSource.fitOriginal : LapSource.auto1Km,
    );
  }

  void resetLapsToAuto1Km() {
    final prepared = _preparedActivity;
    if (prepared == null) return;
    final updated = activityAnalyzer.lapEditor.fromAuto1Km(
      rawTotalDistanceM: prepared.fullRange.rawTotalDistanceM,
    );
    _commitEditableLaps(updated, LapSource.auto1Km);
  }

  void addLapMarker(double distanceM) {
    if (_preparedActivity == null) return;
    final updated = activityAnalyzer.lapEditor.addMarkerAt(_editableLaps, distanceM);
    if (identical(updated, _editableLaps)) return;
    _commitEditableLaps(updated, LapSource.custom);
  }

  void removeLapMarker(int markerIndex) {
    if (_preparedActivity == null) return;
    final updated =
        activityAnalyzer.lapEditor.removeMarkerAt(_editableLaps, markerIndex);
    if (identical(updated, _editableLaps)) return;
    _commitEditableLaps(updated, LapSource.custom);
  }

  void moveLapMarker(int markerIndex, double newDistanceM) {
    if (_preparedActivity == null) return;
    final updated = activityAnalyzer.lapEditor
        .moveMarkerTo(_editableLaps, markerIndex, newDistanceM);
    if (identical(updated, _editableLaps)) return;
    _commitEditableLaps(updated, LapSource.custom);
  }

  void setLapPhase(int lapIndex, LapPhase phase) {
    if (_preparedActivity == null) return;
    final updated =
        activityAnalyzer.lapEditor.setLapPhase(_editableLaps, lapIndex, phase);
    _commitEditableLaps(updated, LapSource.custom);
  }

  void _commitEditableLaps(List<EditableLap> updated, LapSource source) {
    _editableLaps = updated;
    _lapSource = source;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
  }

  void toggleTrimPanelExpanded() {
    _isTrimPanelExpanded = !_isTrimPanelExpanded;
    notifyListeners();
  }

  void reanalyze() {
    if (_preparedActivity != null) {
      _runAnalyzePrepared();
      notifyListeners();
    } else if (_rawActivity != null) {
      _analyzedActivity = activityAnalyzer.analyze(
        _rawActivity!,
        activeProfile,
        manualRunType: _isRunTypeManualOverride ? _activeRunType : null,
        locale: _locale,
      );
      _autoDetectedRunType = _analyzedActivity!.autoDetectedRunType;
      if (!_isRunTypeManualOverride) {
        _activeRunType = _autoDetectedRunType;
      }
      _analysisRevision++;
      notifyListeners();
    } else {
      notifyListeners();
    }
  }

  void _runAnalyzePrepared() {
    if (_preparedActivity == null) return;
    _analyzedActivity = activityAnalyzer.analyzePrepared(
      _preparedActivity!,
      activeProfile,
      trimRange: _activeTrimRange,
      trimMode: _trimMode,
      manualRunType: _isRunTypeManualOverride ? _activeRunType : null,
      locale: _locale,
      editableLaps: _editableLaps,
      lapSource: _lapSource,
      isPhaseAlignedStartTrim: _isPhaseAlignedStartTrim,
    );
    _autoDetectedRunType = _analyzedActivity!.autoDetectedRunType;
    if (!_isRunTypeManualOverride) {
      _activeRunType = _autoDetectedRunType;
    }
    _analysisRevision++;
    _errorMessage = null;
  }

  Future<void> selectProfile(String profileId) async {
    await profileRepo.selectProfile(profileId);
    _analysisRevision++;
    reanalyze();
  }

  Future<void> saveProfile(RunnerProfile profile) async {
    await profileRepo.updateProfile(profile);
    _analysisRevision++;
    reanalyze();
  }

  Future<void> saveAndActivateProfile(RunnerProfile profile) async {
    await profileRepo.updateProfile(profile);
    await profileRepo.selectProfile(profile.id);
    _analysisRevision++;
    reanalyze();
  }

  Future<void> createProfile(RunnerProfile profile) async {
    await profileRepo.createProfile(profile);
    _analysisRevision++;
    reanalyze();
  }

  Future<RunnerProfile?> duplicateProfile(String profileId) async {
    final dup = await profileRepo.duplicateProfile(profileId);
    _analysisRevision++;
    reanalyze();
    return dup;
  }

  Future<bool> deleteProfile(String profileId) async {
    final res = await profileRepo.deleteProfile(profileId);
    _analysisRevision++;
    reanalyze();
    return res;
  }

  Future<void> importProfileFromFit() async {
    if (_rawActivity != null) {
      await profileRepo.importFromFit(_rawActivity!);
      _analysisRevision++;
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
