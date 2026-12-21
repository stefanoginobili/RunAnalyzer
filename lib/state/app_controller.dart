import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../data/fit/activity_ingestor.dart';
import '../data/repositories/profile_repository.dart';
import '../domain/models/analyzed_activity.dart';
import '../domain/models/app_locale.dart';
import '../domain/models/editable_lap.dart';
import '../domain/models/heuristic_phase_detection.dart';
import '../domain/models/lap_filter_state.dart';
import '../domain/models/lap_inspector_data.dart';
import '../domain/models/llm_prompt_export.dart';
import '../domain/models/raw_fit_activity.dart';
import '../domain/models/runner_profile.dart';
import '../domain/models/session_run_type.dart';
import '../domain/services/activity_analyzer.dart';
import '../domain/services/lap_editor_service.dart';
import '../domain/services/lap_inspector_service.dart';
import '../domain/services/llm_prompt_exporter.dart';
import '../platform/file_picker_adapter.dart';
import '../platform/storage_adapter.dart';
import '../platform/text_export_adapter.dart';

enum SampleFixtureId {
  longRun24915433799(
    assetPath: 'test/fixtures/24915433799.zip',
    fileName: '24915433799.zip',
  ),
  threshold4x1600m25271317917(
    assetPath: 'test/fixtures/25271317917.zip',
    fileName: '25271317917.zip',
  ),
  tcxTrackRun25136401457(
    assetPath: 'test/fixtures/25136401457.zip',
    fileName: '25136401457.zip',
  );

  final String assetPath;
  final String fileName;

  const SampleFixtureId({
    required this.assetPath,
    required this.fileName,
  });
}

/// Exclusive accordion tiers for the main dashboard scroll view (§21.4.2).
enum DashboardTier { tier1, tier2, tier3, tier4 }

class AppController extends ChangeNotifier {
  final ProfileRepository profileRepo;
  final ActivityIngestor activityIngestor;
  final ActivityAnalyzer activityAnalyzer;
  final FilePickerAdapter filePicker;
  final StorageAdapter _storage;
  final LapInspectorService _lapInspectorService;
  final LlmPromptExporter llmPromptExporter;
  final TextExportAdapter textExportAdapter;
  final Future<void> Function() _yieldFrame;

  RawFitActivity? _rawActivity;
  PreparedRawActivity? _preparedActivity;
  AnalyzedActivity? _analyzedActivity;
  bool _isLoading = false;
  String? _loadingFileName;
  String? _errorMessage;
  DashboardTier? _expandedTier = DashboardTier.tier1;

  // Sprint 2 & Sprint 13: Localization & Session/Per-Lap Run Type State
  AppLocale _locale = AppLocale.en;
  SessionRunType _activeRunType = SessionRunType.easyAerobic;
  SessionRunType _autoDetectedRunType = SessionRunType.easyAerobic;
  bool _isRunTypeManualOverride = false;
  RunTypeMode _activeRunTypeMode = RunTypeMode.singleSession;
  RunTypeMode _recommendedRunTypeMode = RunTypeMode.singleSession;
  bool _isRunTypeModeManualOverride = false;
  int _analysisRevision = 0;

  // Sprint 7: Lap & Phase Filter Session State (in-memory only)
  List<EditableLap> _editableLaps = const [];
  LapSource _lapSource = LapSource.fitOriginal;
  LapFilterState _filterState = const LapFilterState();
  bool _isHeuristicSuggestionDismissed = false;
  bool _isPlacementWarningDismissed = false;
  bool _isFilterPanelExpanded = false;
  FilterGuardrailReason? _filterFeedbackReason;
  SampleFixtureId? _activeSampleFixture;

  // UI Interactive Toggles
  bool _useDistanceXAxis = true;
  bool _useSmoothedStream = true;
  int? _hoveredSampleIndex;
  int _selectedScatterMode = 0;

  // Sprint 8: On-Demand Lap GPS Map & Elevation Inspector State (in-memory only)
  int? _inspectedLapIndex;
  MapTileStyle _mapTileStyle = MapTileStyle.darkMatter;
  MapRouteColorMode _mapColorMode = MapRouteColorMode.highlight;
  List<LapOverlayMetric> _activeLapOverlays = const [];
  bool _hasInitializedLapOverlays = false;
  LapInspectorData? _cachedInspectorData;
  int _cachedInspectorRevision = -1;
  int? _cachedInspectorLapIndex;

  // Sprint 14: External LLM Deep-Analysis Prompt Export State (memoized compact only)
  LlmExportGranularity _llmExportGranularity = LlmExportGranularity.auto;
  LlmPromptPackage? _cachedCompactLlmPackage;
  int _cachedLlmRevision = -1;
  AppLocale? _cachedLlmLocale;
  LlmExportGranularity? _cachedLlmGranularity;

  AppController({
    ProfileRepository? profileRepo,
    this.activityIngestor = const ActivityIngestor(),
    this.activityAnalyzer = const ActivityAnalyzer(),
    LapInspectorService lapInspectorService = const LapInspectorService(),
    this.llmPromptExporter = const LlmPromptExporter(),
    FilePickerAdapter? filePicker,
    StorageAdapter? storage,
    TextExportAdapter? textExportAdapter,
    Future<void> Function()? yieldFrame,
  })  : _storage = storage ?? StorageAdapter.create(),
        _lapInspectorService = lapInspectorService,
        textExportAdapter = textExportAdapter ?? TextExportAdapter.create(),
        _yieldFrame = yieldFrame ?? _defaultYieldFrame,
        profileRepo = profileRepo ?? ProfileRepository(storage: storage),
        filePicker = filePicker ?? FilePickerAdapter.create();

  static Future<void> _defaultYieldFrame() {
    if (kIsWeb) {
      return Future<void>.delayed(const Duration(milliseconds: 32));
    }
    return Future<void>.value();
  }

  RawFitActivity? get rawActivity => _rawActivity;
  PreparedRawActivity? get preparedActivity => _preparedActivity;
  AnalyzedActivity? get analyzedActivity => _analyzedActivity;
  bool get isLoading => _isLoading;
  String? get loadingFileName => _loadingFileName;
  String? get errorMessage => _errorMessage;
  DashboardTier? get expandedTier => _expandedTier;
  bool isTierExpanded(DashboardTier tier) => _expandedTier == tier;

  void toggleDashboardTier(DashboardTier tier) {
    _expandedTier = (_expandedTier == tier) ? null : tier;
    notifyListeners();
  }

  void setExpandedTier(DashboardTier? tier) {
    if (_expandedTier == tier) return;
    _expandedTier = tier;
    notifyListeners();
  }

  void _beginActivityLoading(String? fileName) {
    _isLoading = true;
    _loadingFileName = fileName;
    _errorMessage = null;
    _inspectedLapIndex = null;
    _cachedInspectorData = null;
    notifyListeners();
  }

  AppLocale get locale => _locale;
  SessionRunType get activeRunType => _activeRunType;
  SessionRunType get autoDetectedRunType => _autoDetectedRunType;
  bool get isRunTypeManualOverride => _isRunTypeManualOverride;
  RunTypeMode get activeRunTypeMode => _activeRunTypeMode;
  RunTypeMode get recommendedRunTypeMode => _recommendedRunTypeMode;
  bool get isRunTypeModeManualOverride => _isRunTypeModeManualOverride;
  bool get isPerLapRunTypeMode => _activeRunTypeMode == RunTypeMode.perLap;
  int get analysisRevision => _analysisRevision;

  List<EditableLap> get editableLaps => _editableLaps;
  LapSource get lapSource => _lapSource;
  LapFilterState get filterState => _filterState;
  bool get isHeuristicSuggestionDismissed => _isHeuristicSuggestionDismissed;
  bool get isPlacementWarningDismissed => _isPlacementWarningDismissed;
  bool get isFilterPanelExpanded => _isFilterPanelExpanded;
  FilterGuardrailReason? get filterFeedbackReason => _filterFeedbackReason;
  HeuristicPhaseSuggestion? get heuristicSuggestion =>
      _preparedActivity?.heuristicSuggestion;
  SampleFixtureId? get activeSampleFixture => _activeSampleFixture;

  bool get showHeuristicSuggestionBanner {
    final prepared = _preparedActivity;
    if (prepared == null || _isHeuristicSuggestionDismissed) return false;
    if (!prepared.heuristicSuggestion.hasSuggestion) return false;
    final hasWarmupOrCooldown = _editableLaps.any(
      (l) => l.phase == LapPhase.warmup || l.phase == LapPhase.cooldown,
    );
    return !hasWarmupOrCooldown;
  }

  bool get canSelectActiveOnly {
    final activity = _analyzedActivity;
    if (activity == null) return false;
    final activeSummaries = activity.phaseSummaries
        .where((s) => s.group == PhaseFilterGroup.active && s.hasActiveTelemetry)
        .toList();
    if (activeSummaries.isEmpty) return false;
    const activeOnlyState = LapFilterState(
      selectedPhases: {PhaseFilterGroup.active},
    );
    return _filterState != activeOnlyState;
  }

  bool get useDistanceXAxis => _useDistanceXAxis;
  bool get useSmoothedStream => _useSmoothedStream;
  int? get hoveredSampleIndex => _hoveredSampleIndex;
  int get selectedScatterMode => _selectedScatterMode;

  int? get inspectedLapIndex => _inspectedLapIndex;
  bool get isLapInspectorOpen => _inspectedLapIndex != null;
  MapTileStyle get mapTileStyle => _mapTileStyle;
  MapRouteColorMode get mapColorMode => _mapColorMode;
  List<LapOverlayMetric> get activeLapOverlays => _activeLapOverlays;

  LlmExportGranularity get llmExportGranularity => _llmExportGranularity;

  int get autoLlmBinWidthSec {
    final activity = _analyzedActivity;
    if (activity == null) return 10;
    return LlmPromptExporter.computeAutoBaseBinWidthSec(
      activity.rawTotalActiveSec,
    );
  }

  void setLlmExportGranularity(LlmExportGranularity granularity) {
    if (_llmExportGranularity == granularity) return;
    _llmExportGranularity = granularity;
    _cachedCompactLlmPackage = null;
    notifyListeners();
  }

  /// Returns the memoized compact LLM export package for the active state.
  LlmPromptPackage? get compactLlmPromptPackage {
    final activity = _analyzedActivity;
    if (activity == null) return null;
    if (_cachedCompactLlmPackage != null &&
        _cachedLlmRevision == _analysisRevision &&
        _cachedLlmLocale == _locale &&
        _cachedLlmGranularity == _llmExportGranularity) {
      return _cachedCompactLlmPackage;
    }
    final built = llmPromptExporter.export(
      activity: activity,
      profile: activeProfile,
      locale: _locale,
      granularity: _llmExportGranularity,
      mode: LlmExportMode.compact,
      fullCleanedRecords: _preparedActivity?.fullCleanedRecords,
    );
    _cachedCompactLlmPackage = built;
    _cachedLlmRevision = _analysisRevision;
    _cachedLlmLocale = _locale;
    _cachedLlmGranularity = _llmExportGranularity;
    return built;
  }

  /// Lazily builds the Full 1 Hz LLM package on demand (never cached permanently).
  LlmPromptPackage? buildFull1HzLlmPromptPackage() {
    final activity = _analyzedActivity;
    if (activity == null) return null;
    return llmPromptExporter.export(
      activity: activity,
      profile: activeProfile,
      locale: _locale,
      granularity: _llmExportGranularity,
      mode: LlmExportMode.full1Hz,
      fullCleanedRecords: _preparedActivity?.fullCleanedRecords,
    );
  }

  Future<bool> copyCompactLlmPrompt() {
    final pkg = compactLlmPromptPackage;
    if (pkg == null) return Future<bool>.value(false);
    return textExportAdapter.copyTextToClipboard(pkg.text);
  }

  Future<bool> downloadFull1HzLlmPrompt() async {
    final pkg = buildFull1HzLlmPromptPackage();
    if (pkg == null) return false;
    return textExportAdapter.downloadTextFile(
      fileName: pkg.fileName,
      content: pkg.text,
    );
  }

  LapInspectorData? get inspectedLapData {
    final lapIdx = _inspectedLapIndex;
    final prepared = _preparedActivity;
    final activity = _analyzedActivity;
    if (lapIdx == null || prepared == null || activity == null) {
      return null;
    }
    if (_cachedInspectorData != null &&
        _cachedInspectorRevision == _analysisRevision &&
        _cachedInspectorLapIndex == lapIdx) {
      return _cachedInspectorData;
    }
    final built = _lapInspectorService.buildLapInspectorData(
      prepared: prepared,
      activity: activity,
      lapIndex: lapIdx,
    );
    _cachedInspectorData = built;
    _cachedInspectorRevision = _analysisRevision;
    _cachedInspectorLapIndex = lapIdx;
    return built;
  }

  RunnerProfile get activeProfile => profileRepo.activeProfile;
  RunnerProfile get currentProfile => activeProfile;
  List<RunnerProfile> get profiles => profileRepo.profiles;

  Future<void> initialize({String? systemLanguageCode}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final storedLocale =
          await _storage.getString('run_analyzer.preferred_locale_v1');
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
      await _storage.setString(
        'run_analyzer.preferred_locale_v1',
        newLocale.code,
      );
      _analysisRevision++;
      reanalyze();
    }
  }

  void setPerLapRunTypeMode() {
    _activeRunTypeMode = RunTypeMode.perLap;
    _isRunTypeManualOverride = false;
    _isRunTypeModeManualOverride =
        (_recommendedRunTypeMode != RunTypeMode.perLap);
    _analysisRevision++;
    reanalyze();
  }

  void setManualRunType(SessionRunType runType) {
    _activeRunTypeMode = RunTypeMode.singleSession;
    _activeRunType = runType;
    _isRunTypeManualOverride = true;
    _isRunTypeModeManualOverride =
        (_recommendedRunTypeMode != RunTypeMode.singleSession);
    _analysisRevision++;
    reanalyze();
  }

  void resetRunTypeToAuto() {
    _isRunTypeManualOverride = false;
    _isRunTypeModeManualOverride = false;
    _activeRunTypeMode = _recommendedRunTypeMode;
    _activeRunType = _autoDetectedRunType;
    _analysisRevision++;
    reanalyze();
  }

  Future<void> loadSampleActivity([
    SampleFixtureId fixture = SampleFixtureId.longRun24915433799,
  ]) async {
    _beginActivityLoading(fixture.fileName);

    try {
      await _yieldFrame();
      final byteData = await rootBundle.load(fixture.assetPath);
      final bytes = byteData.buffer
          .asUint8List(byteData.offsetInBytes, byteData.lengthInBytes);
      ingestAndAnalyzeBytes(bytes, fixture.fileName, sampleFixture: fixture);
    } catch (e) {
      _errorMessage = 'Could not load bundled sample: $e';
    } finally {
      _isLoading = false;
      _loadingFileName = null;
      notifyListeners();
    }
  }

  Future<void> pickAndLoadFile() async {
    final picked = await filePicker.pickActivityFile(
      onFileSelected: _beginActivityLoading,
    );
    if (picked == null) {
      if (_isLoading || _loadingFileName != null) {
        _isLoading = false;
        _loadingFileName = null;
        notifyListeners();
      }
      return;
    }

    if (!_isLoading ||
        _loadingFileName != picked.name ||
        _inspectedLapIndex != null) {
      _beginActivityLoading(picked.name);
    }

    try {
      await _yieldFrame();
      ingestAndAnalyzeBytes(picked.bytes, picked.name);
    } catch (e) {
      _errorMessage = 'Failed to parse file "${picked.name}": $e';
    } finally {
      _isLoading = false;
      _loadingFileName = null;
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
      _isRunTypeManualOverride = false;
      _activeRunTypeMode = RunTypeMode.singleSession;
      _recommendedRunTypeMode = RunTypeMode.singleSession;
      _isRunTypeModeManualOverride = false;
      _isHeuristicSuggestionDismissed = false;
      _isPlacementWarningDismissed = false;
      _filterFeedbackReason = null;
      _hoveredSampleIndex = null;
      _expandedTier = DashboardTier.tier1;
      _inspectedLapIndex = null;
      _cachedInspectorData = null;
      _cachedInspectorRevision = -1;
      _cachedInspectorLapIndex = null;
      _activeLapOverlays = const [];
      _hasInitializedLapOverlays = false;
      _llmExportGranularity = LlmExportGranularity.auto;
      _cachedCompactLlmPackage = null;
      _cachedLlmRevision = -1;
      _cachedLlmLocale = null;
      _cachedLlmGranularity = null;

      final prepared = _preparedActivity!;
      final fullDist = prepared.rawTotalDistanceM;
      final hasPositiveFitLaps =
          prepared.resolvedRawLaps.any((l) => l.rawDistanceM > 1e-6);
      if (hasPositiveFitLaps) {
        _editableLaps = activityAnalyzer.lapEditor.fromFitLaps(
          resolvedRawLaps: prepared.resolvedRawLaps,
          rawTotalDistanceM: fullDist,
        );
        _lapSource = LapSource.fitOriginal;
      } else {
        _editableLaps = activityAnalyzer.lapEditor.fromAuto1Km(
          rawTotalDistanceM: fullDist,
        );
        _lapSource = LapSource.auto1Km;
      }

      _filterState = activityAnalyzer.phaseFilter.defaultSelectedPhases(
        editableLaps: _editableLaps,
        fullCleaned: prepared.fullCleanedRecords,
      );

      _runAnalyzePrepared();
      _isFilterPanelExpanded =
          (_analyzedActivity?.isFiltered ?? false) || showHeuristicSuggestionBanner;
    } catch (e) {
      _errorMessage = 'Error processing activity: $e';
    }
    notifyListeners();
  }

  bool togglePhaseFilter(PhaseFilterGroup group) {
    final prepared = _preparedActivity;
    if (prepared == null) return false;
    final res = activityAnalyzer.phaseFilter.togglePhaseGroup(
      current: _filterState,
      group: group,
      editableLaps: _editableLaps,
      fullCleaned: prepared.fullCleanedRecords,
    );
    if (!res.accepted) {
      _filterFeedbackReason = res.guardrailReason;
      notifyListeners();
      return false;
    }
    _filterState = res.filterState;
    _filterFeedbackReason = null;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
    return true;
  }

  bool toggleLapInclusion(int lapIndex, {bool? forceInclude}) {
    final prepared = _preparedActivity;
    if (prepared == null) return false;
    final res = activityAnalyzer.phaseFilter.toggleLapOverride(
      current: _filterState,
      lapIndex: lapIndex,
      editableLaps: _editableLaps,
      fullCleaned: prepared.fullCleanedRecords,
      forceInclude: forceInclude,
    );
    if (!res.accepted) {
      _filterFeedbackReason = res.guardrailReason;
      notifyListeners();
      return false;
    }
    _filterState = res.filterState;
    _filterFeedbackReason = null;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
    return true;
  }

  void selectAllLaps() {
    if (_preparedActivity == null) return;
    final allGroups = {
      for (final lap in _editableLaps) PhaseFilterGroup.fromLapPhase(lap.phase),
    };
    _filterState = LapFilterState(selectedPhases: allGroups);
    _filterFeedbackReason = null;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
  }

  void selectActiveOnly() {
    final prepared = _preparedActivity;
    if (prepared == null) return;
    const candidate = LapFilterState(
      selectedPhases: {PhaseFilterGroup.active},
    );
    final guardrail = activityAnalyzer.phaseFilter.validateFilterState(
      candidate: candidate,
      editableLaps: _editableLaps,
      fullCleaned: prepared.fullCleanedRecords,
    );
    if (guardrail != FilterGuardrailReason.none) {
      _filterFeedbackReason = guardrail;
      notifyListeners();
      return;
    }
    _filterState = candidate;
    _filterFeedbackReason = null;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
  }

  void applyHeuristicPhaseLaps() {
    final prepared = _preparedActivity;
    if (prepared == null) return;
    final suggestion = prepared.heuristicSuggestion;
    if (!suggestion.hasSuggestion) return;

    final updated = activityAnalyzer.lapEditor.applyHeuristicPhaseLaps(
      laps: _editableLaps,
      suggestion: suggestion,
      rawTotalDistanceM: prepared.rawTotalDistanceM,
      rawTotalActiveSec: prepared.rawTotalActiveSec,
      fullCleaned: prepared.fullCleanedRecords,
    );

    final summaries = activityAnalyzer.phaseFilter.computePhaseSummaries(
      editableLaps: updated,
      filterState: const LapFilterState(),
      fullCleaned: prepared.fullCleanedRecords,
    );
    final nonEmpty = {
      for (final s in summaries)
        if (s.hasActiveTelemetry) s.group,
    };
    final coreSelection = (nonEmpty.isNotEmpty
            ? nonEmpty
            : {
                for (final s in summaries) s.group,
              })
        .where((g) =>
            g != PhaseFilterGroup.warmup && g != PhaseFilterGroup.cooldown)
        .toSet();
    final nextSelected = coreSelection.isNotEmpty
        ? coreSelection
        : {
            for (final s in summaries)
              if (s.hasActiveTelemetry) s.group,
          };

    _editableLaps = updated;
    _lapSource = LapSource.custom;
    _filterState = LapFilterState(selectedPhases: nextSelected);
    _isHeuristicSuggestionDismissed = true;
    _filterFeedbackReason = null;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
  }

  void dismissHeuristicSuggestion() {
    _isHeuristicSuggestionDismissed = true;
    notifyListeners();
  }

  void dismissPlacementWarning() {
    _isPlacementWarningDismissed = true;
    notifyListeners();
  }

  void resetToFitLaps() {
    final prepared = _preparedActivity;
    if (prepared == null) return;
    final hasPositiveFitLaps =
        prepared.resolvedRawLaps.any((l) => l.rawDistanceM > 1e-6);
    _editableLaps = activityAnalyzer.lapEditor.fromFitLaps(
      resolvedRawLaps: prepared.resolvedRawLaps,
      rawTotalDistanceM: prepared.rawTotalDistanceM,
    );
    _lapSource = hasPositiveFitLaps ? LapSource.fitOriginal : LapSource.auto1Km;
    _filterState = activityAnalyzer.phaseFilter.defaultSelectedPhases(
      editableLaps: _editableLaps,
      fullCleaned: prepared.fullCleanedRecords,
    );
    _isHeuristicSuggestionDismissed = false;
    _filterFeedbackReason = null;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
  }

  void resetToAuto1Km() {
    final prepared = _preparedActivity;
    if (prepared == null) return;
    _editableLaps = activityAnalyzer.lapEditor.fromAuto1Km(
      rawTotalDistanceM: prepared.rawTotalDistanceM,
    );
    _lapSource = LapSource.auto1Km;
    _filterState = const LapFilterState(
      selectedPhases: {PhaseFilterGroup.unstructured},
    );
    _filterFeedbackReason = null;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
  }

  void splitLapAt(double distanceM) {
    final prepared = _preparedActivity;
    if (prepared == null) return;
    int? targetLapIdx;
    for (final lap in _editableLaps) {
      if (distanceM >= lap.startDistanceM + LapEditorService.minLapDistanceM - 1e-6 &&
          distanceM <= lap.endDistanceM - LapEditorService.minLapDistanceM + 1e-6) {
        targetLapIdx = lap.lapIndex;
        break;
      }
    }
    final updated = activityAnalyzer.lapEditor.addMarkerAt(_editableLaps, distanceM);
    if (identical(updated, _editableLaps)) return;
    if (targetLapIdx != null) {
      _filterState = activityAnalyzer.phaseFilter.shiftOverridesAfterSplit(
        current: _filterState,
        beforeLaps: _editableLaps,
        splitLapIndex: targetLapIdx,
      );
    }
    _commitEditableLaps(updated, LapSource.custom);
  }

  void moveLapBoundary(int markerIndex, double newDistanceM) {
    final prepared = _preparedActivity;
    if (prepared == null) return;
    final updated = activityAnalyzer.lapEditor
        .moveMarkerTo(_editableLaps, markerIndex, newDistanceM);
    if (identical(updated, _editableLaps)) return;
    final guardrail = activityAnalyzer.phaseFilter.validateFilterState(
      candidate: _filterState,
      editableLaps: updated,
      fullCleaned: prepared.fullCleanedRecords,
    );
    if (guardrail != FilterGuardrailReason.none) {
      _filterFeedbackReason = guardrail;
      notifyListeners();
      return;
    }
    _commitEditableLaps(updated, LapSource.custom);
  }

  void removeLapBoundary(int markerIndex) {
    final prepared = _preparedActivity;
    if (prepared == null) return;
    final updated =
        activityAnalyzer.lapEditor.removeMarkerAt(_editableLaps, markerIndex);
    if (identical(updated, _editableLaps)) return;
    _filterState = activityAnalyzer.phaseFilter.shiftOverridesAfterMerge(
      current: _filterState,
      beforeLaps: _editableLaps,
      afterLaps: updated,
      markerIndex: markerIndex,
      fullCleaned: prepared.fullCleanedRecords,
    );
    _commitEditableLaps(updated, LapSource.custom);
  }

  void updateLapPhase(int lapIndex, LapPhase phase) {
    final prepared = _preparedActivity;
    if (prepared == null) return;
    EditableLap? beforeLap;
    for (final lap in _editableLaps) {
      if (lap.lapIndex == lapIndex) {
        beforeLap = lap;
        break;
      }
    }
    if (beforeLap == null) return;
    final updated =
        activityAnalyzer.lapEditor.setLapPhase(_editableLaps, lapIndex, phase);
    _filterState = activityAnalyzer.phaseFilter.applyPhaseMutationCoupling(
      current: _filterState,
      beforeLaps: _editableLaps,
      afterLaps: updated,
      mutatedLapIndex: lapIndex,
      oldPhase: beforeLap.phase,
      newPhase: phase,
      fullCleaned: prepared.fullCleanedRecords,
    );
    _commitEditableLaps(updated, LapSource.custom);
  }

  void _commitEditableLaps(List<EditableLap> updated, LapSource source) {
    _editableLaps = updated;
    _lapSource = source;
    _filterFeedbackReason = null;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
  }

  /// Atomically commits a validated modal draft in ONE recalculation pass (§14.3).
  /// Returns true if accepted, false if rejected by §10.8.1 guardrail.
  bool applyLapEditorDraft({
    required List<EditableLap> editableLaps,
    required LapSource lapSource,
    required LapFilterState filterState,
    MapTileStyle? mapTileStyle,
    bool activatePerLapMode = false,
  }) {
    final prepared = _preparedActivity;
    if (prepared == null) return false;
    final guardrail = activityAnalyzer.phaseFilter.validateFilterState(
      candidate: filterState,
      editableLaps: editableLaps,
      fullCleaned: prepared.fullCleanedRecords,
    );
    if (guardrail != FilterGuardrailReason.none) {
      _filterFeedbackReason = guardrail;
      notifyListeners();
      return false;
    }

    _editableLaps = List<EditableLap>.unmodifiable(editableLaps);
    _lapSource = lapSource;
    _filterState = filterState;
    if (lapSource == LapSource.fitOriginal) {
      _isHeuristicSuggestionDismissed = false;
    }
    if (mapTileStyle != null) {
      _mapTileStyle = mapTileStyle;
    }
    if (activatePerLapMode) {
      _activeRunTypeMode = RunTypeMode.perLap;
      _isRunTypeManualOverride = false;
      _isRunTypeModeManualOverride = true;
    }
    _filterFeedbackReason = null;
    _hoveredSampleIndex = null;
    _runAnalyzePrepared();
    notifyListeners();
    return true;
  }

  void toggleFilterPanelExpanded() {
    _isFilterPanelExpanded = !_isFilterPanelExpanded;
    notifyListeners();
  }

  void clearFilterFeedback() {
    if (_filterFeedbackReason != null) {
      _filterFeedbackReason = null;
      notifyListeners();
    }
  }

  void reanalyze() {
    if (_preparedActivity != null) {
      _runAnalyzePrepared();
      notifyListeners();
    } else if (_rawActivity != null) {
      final SessionRunType? manualTypeArg = (_isRunTypeManualOverride &&
              (!_isRunTypeModeManualOverride ||
                  _activeRunTypeMode == RunTypeMode.singleSession))
          ? _activeRunType
          : null;
      final RunTypeMode? manualModeArg =
          _isRunTypeModeManualOverride ? _activeRunTypeMode : null;
      _analyzedActivity = activityAnalyzer.analyze(
        _rawActivity!,
        activeProfile,
        manualRunType: manualTypeArg,
        manualRunTypeMode: manualModeArg,
        locale: _locale,
      );
      _autoDetectedRunType = _analyzedActivity!.autoDetectedRunType;
      _recommendedRunTypeMode = _analyzedActivity!.recommendedRunTypeMode;
      _activeRunTypeMode = _analyzedActivity!.runTypeMode;
      _isRunTypeModeManualOverride =
          _analyzedActivity!.isRunTypeModeManualOverride;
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
    final SessionRunType? manualTypeArg = (_isRunTypeManualOverride &&
            (!_isRunTypeModeManualOverride ||
                _activeRunTypeMode == RunTypeMode.singleSession))
        ? _activeRunType
        : null;
    final RunTypeMode? manualModeArg =
        _isRunTypeModeManualOverride ? _activeRunTypeMode : null;
    _analyzedActivity = activityAnalyzer.analyzePrepared(
      _preparedActivity!,
      activeProfile,
      filterState: _filterState,
      editableLaps: _editableLaps,
      lapSource: _lapSource,
      manualRunType: manualTypeArg,
      manualRunTypeMode: manualModeArg,
      locale: _locale,
    );
    _autoDetectedRunType = _analyzedActivity!.autoDetectedRunType;
    _recommendedRunTypeMode = _analyzedActivity!.recommendedRunTypeMode;
    _activeRunTypeMode = _analyzedActivity!.runTypeMode;
    _isRunTypeModeManualOverride =
        _analyzedActivity!.isRunTypeModeManualOverride;
    if (!_isRunTypeManualOverride) {
      _activeRunType = _autoDetectedRunType;
    }
    _analysisRevision++;
    _cachedInspectorData = null;
    if (_inspectedLapIndex != null) {
      final included = _analyzedActivity?.includedLaps ?? const [];
      if (included.isEmpty) {
        _inspectedLapIndex = null;
      } else if (!included.any((l) => l.lapIndex == _inspectedLapIndex)) {
        EditableLap nearest = included.first;
        int bestDist = (nearest.lapIndex - _inspectedLapIndex!).abs();
        for (final candidate in included.skip(1)) {
          final dist = (candidate.lapIndex - _inspectedLapIndex!).abs();
          if (dist < bestDist) {
            bestDist = dist;
            nearest = candidate;
          }
        }
        _inspectedLapIndex = nearest.lapIndex;
      }
      if (_inspectedLapIndex != null) {
        _reconcileLapOverlays(inspectedLapData);
      }
    }
    _errorMessage = null;
  }

  /// Opens (or switches) the On-Demand Lap Inspector without incrementing [analysisRevision].
  void openLapInspector(int lapIndex) {
    final activity = _analyzedActivity;
    if (activity == null) return;
    final existsInIncluded =
        activity.includedLaps.any((l) => l.lapIndex == lapIndex);
    if (!existsInIncluded) return;
    if (_inspectedLapIndex == lapIndex) return;

    _inspectedLapIndex = lapIndex;
    _cachedInspectorData = null;
    _reconcileLapOverlays(inspectedLapData);
    notifyListeners();
  }

  void closeLapInspector() {
    if (_inspectedLapIndex == null) return;
    _inspectedLapIndex = null;
    _cachedInspectorData = null;
    notifyListeners();
  }

  void stepInspectedLap(int delta) {
    final activity = _analyzedActivity;
    final currentLapIdx = _inspectedLapIndex;
    if (activity == null || currentLapIdx == null) return;
    final included = activity.includedLaps;
    if (included.isEmpty) return;
    final pos = included.indexWhere((l) => l.lapIndex == currentLapIdx);
    if (pos == -1) return;
    final targetPos = (pos + delta).clamp(0, included.length - 1);
    if (targetPos == pos) return;
    openLapInspector(included[targetPos].lapIndex);
  }

  void setMapTileStyle(MapTileStyle style) {
    if (_mapTileStyle == style) return;
    _mapTileStyle = style;
    notifyListeners();
  }

  void setMapColorMode(MapRouteColorMode mode) {
    if (_mapColorMode == mode) return;
    _mapColorMode = mode;
    notifyListeners();
  }

  void toggleLapOverlay(LapOverlayMetric metric) {
    final data = inspectedLapData;
    if (data == null || data.overlayStats[metric]?.isAvailable != true) return;
    _hasInitializedLapOverlays = true;
    _activeLapOverlays = List.unmodifiable(
      LapInspectorService.toggleOverlayFifo(_activeLapOverlays, metric),
    );
    notifyListeners();
  }

  void _reconcileLapOverlays(LapInspectorData? data) {
    if (data == null) return;
    if (!_hasInitializedLapOverlays) {
      _activeLapOverlays = List.unmodifiable(
        LapInspectorService.defaultOverlaysFor(data),
      );
      _hasInitializedLapOverlays = true;
      return;
    }
    if (_activeLapOverlays.isEmpty) {
      return;
    }
    final retained = _activeLapOverlays
        .where((m) => data.overlayStats[m]?.isAvailable == true)
        .toList();
    if (retained.isNotEmpty) {
      _activeLapOverlays = List.unmodifiable(retained);
      return;
    }
    _activeLapOverlays = List.unmodifiable(
      LapInspectorService.defaultOverlaysFor(data),
    );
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
}
