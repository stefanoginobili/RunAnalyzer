import 'package:flutter/foundation.dart';

import '../../../domain/models/app_locale.dart';
import '../../../domain/models/detected_hardware.dart';
import '../../../domain/models/editable_lap.dart';
import '../../../domain/models/heuristic_phase_detection.dart';
import '../../../domain/models/lap_editor_map_data.dart';
import '../../../domain/models/lap_filter_state.dart';
import '../../../domain/models/lap_inspector_data.dart';
import '../../../domain/models/lap_track_telemetry.dart';
import '../../../domain/models/raw_fit_activity.dart';
import '../../../domain/models/runner_profile.dart';
import '../../../domain/models/session_run_type.dart';
import '../../../domain/services/activity_analyzer.dart';
import '../../../domain/services/lap_editor_map_service.dart';
import '../../../domain/services/lap_editor_service.dart';
import '../../../domain/services/run_type_detector.dart';
import '../../../l10n/app_strings.dart';
import '../../../state/app_controller.dart';

/// Isolated in-memory draft controller for `LapPhaseMapEditorModal` (§14.5.2).
/// Mutates only local modal state until explicitly committed via [commitToApp].
class LapEditorDraftController extends ChangeNotifier {
  final PreparedRawActivity prepared;
  final ActivityAnalyzer activityAnalyzer;
  final RunnerProfile profile;
  final AppLocale locale;
  final RunTypeMode initialRunTypeMode;
  final LapEditorMapService _mapService;

  final List<EditableLap> _initialLaps;
  final LapSource _initialSource;
  final LapFilterState _initialFilterState;

  List<EditableLap> _draftLaps;
  LapSource _draftSource;
  LapFilterState _draftFilterState;
  int? _selectedLapIndex;
  MapTileStyle _mapTileStyle;
  FilterGuardrailReason? _guardrailReason;
  String? _infoBannerMessage;
  GradeSplitGranularity? _activeGradeGranularity;
  bool _showGradeGranularityControls = false;
  int _elevationEnsureRevision = 0;
  int _draftRevision = 0;
  bool _lapRunTypeTouched = false;

  late final bool hasValidElevationStream =
      LapTrackStreamAvailability.fromPrepared(prepared).hasValidElevationStream;

  List<PhaseGroupSummary> _phaseSummaries = const [];
  Map<int, LapQuickDetection> _lapDetections = const {};
  Map<int, double> _draftLapAvgGrades = const {};
  LapEditorMapSnapshot _mapSnapshot = const LapEditorMapSnapshot.empty();

  /// Lightweight 60 FPS pointer/drag distance notifier driving map beacon & telemetry strip.
  final ValueNotifier<double?> cursorDistanceM = ValueNotifier<double?>(null);

  LapEditorDraftController({
    required this.prepared,
    required this.activityAnalyzer,
    required this.profile,
    required this.locale,
    this.initialRunTypeMode = RunTypeMode.singleSession,
    required List<EditableLap> initialLaps,
    required LapSource initialSource,
    required LapFilterState initialFilterState,
    required MapTileStyle initialMapTileStyle,
    int? initialSelectedLapIndex,
    LapEditorMapService mapService = const LapEditorMapService(),
  })  : _mapService = mapService,
        _initialLaps = List<EditableLap>.unmodifiable(initialLaps),
        _initialSource = initialSource,
        _initialFilterState = initialFilterState,
        _draftLaps = List<EditableLap>.unmodifiable(initialLaps),
        _draftSource = initialSource,
        _draftFilterState = initialFilterState,
        _mapTileStyle = initialMapTileStyle {
    _selectedLapIndex =
        initialSelectedLapIndex ?? _pickDefaultSelectedLap(_draftLaps, _draftFilterState);
    _recomputeMemoized();
  }

  factory LapEditorDraftController.fromAppController(
    AppController appController, {
    int? initialSelectedLapIndex,
  }) {
    final prepared = appController.preparedActivity;
    if (prepared == null) {
      throw StateError('Cannot create LapEditorDraftController without preparedActivity');
    }
    return LapEditorDraftController(
      prepared: prepared,
      activityAnalyzer: appController.activityAnalyzer,
      profile: appController.activeProfile,
      locale: appController.locale,
      initialRunTypeMode: appController.activeRunTypeMode,
      initialLaps: appController.editableLaps,
      initialSource: appController.lapSource,
      initialFilterState: appController.filterState,
      initialMapTileStyle: appController.mapTileStyle,
      initialSelectedLapIndex: initialSelectedLapIndex,
    );
  }

  List<EditableLap> get draftLaps => _draftLaps;
  LapSource get draftSource => _draftSource;
  LapFilterState get draftFilterState => _draftFilterState;
  int? get selectedLapIndex => _selectedLapIndex;
  MapTileStyle get mapTileStyle => _mapTileStyle;
  FilterGuardrailReason? get guardrailReason => _guardrailReason;
  String? get infoBannerMessage => _infoBannerMessage;
  GradeSplitGranularity? get activeGradeGranularity => _activeGradeGranularity;
  bool get showGradeGranularityControls => _showGradeGranularityControls;
  int get elevationEnsureRevision => _elevationEnsureRevision;
  List<PhaseGroupSummary> get phaseSummaries => _phaseSummaries;
  LapEditorMapSnapshot get mapSnapshot => _mapSnapshot;
  int get draftRevision => _draftRevision;
  double get rawTotalDistanceM => prepared.rawTotalDistanceM;
  ActivitySourceFormat get sourceFormat => prepared.rawActivity.sourceFormat;

  double? avgGradePercentFor(int lapIndex) => _draftLapAvgGrades[lapIndex];

  LapTerrainCategory? terrainCategoryFor(int lapIndex) {
    EditableLap? matched;
    for (final lap in _draftLaps) {
      if (lap.lapIndex == lapIndex) {
        matched = lap;
        break;
      }
    }
    if (matched == null) return null;
    return classifyLapTerrainCategory(
      avgGradePercent: _draftLapAvgGrades[lapIndex],
      distanceM: matched.distanceM,
      hasValidElevationStream: hasValidElevationStream,
    );
  }

  bool get isAlreadySingleUnstructuredLap =>
      _draftLaps.length == 1 &&
      _draftLaps.first.startDistanceM <= 1e-6 &&
      (_draftLaps.first.endDistanceM - rawTotalDistanceM).abs() <= 0.05 &&
      PhaseFilterGroup.fromLapPhase(_draftLaps.first.phase) ==
          PhaseFilterGroup.unstructured &&
      !isFiltered;

  bool get hasFitLaps =>
      prepared.resolvedRawLaps.any((l) => l.rawDistanceM > 1e-6);

  LapQuickDetection? lapDetectionFor(int lapIndex) => _lapDetections[lapIndex];

  SessionRunType autoDetectedRunTypeFor(int lapIndex) =>
      _lapDetections[lapIndex]?.autoDetectedRunType ??
      SessionRunType.easyAerobic;

  SessionRunType effectiveRunTypeFor(EditableLap lap) =>
      lap.manualRunType ?? autoDetectedRunTypeFor(lap.lapIndex);

  Map<int, SessionRunType> get effectiveLapRunTypes => {
        for (final lap in _draftLaps) lap.lapIndex: effectiveRunTypeFor(lap),
      };

  Set<int> get manualRunTypeLapIndices => {
        for (final lap in _draftLaps)
          if (lap.manualRunType != null) lap.lapIndex,
      };

  bool get hasAnyManualRunTypeOverride =>
      _draftLaps.any((l) => l.manualRunType != null);

  bool get _hasNetManualRunTypeDiffFromInitial {
    if (_draftLaps.length != _initialLaps.length) {
      return hasAnyManualRunTypeOverride;
    }
    for (int i = 0; i < _draftLaps.length; i++) {
      if (_draftLaps[i].manualRunType != _initialLaps[i].manualRunType) {
        return true;
      }
    }
    return false;
  }

  bool get didEditAnyLapRunType =>
      _lapRunTypeTouched &&
      hasAnyManualRunTypeOverride &&
      _hasNetManualRunTypeDiffFromInitial;

  bool get showPerLapLabelsOnRibbon =>
      initialRunTypeMode == RunTypeMode.perLap || hasAnyManualRunTypeOverride;

  bool get isDirty =>
      !listEquals(_draftLaps, _initialLaps) ||
      _draftSource != _initialSource ||
      _draftFilterState != _initialFilterState;

  bool get canApply {
    if (_draftLaps.isEmpty) return false;
    final reason = activityAnalyzer.phaseFilter.validateFilterState(
      candidate: _draftFilterState,
      editableLaps: _draftLaps,
      fullCleaned: prepared.fullCleanedRecords,
    );
    return reason == FilterGuardrailReason.none;
  }

  EditableLap? get selectedLap {
    final idx = _selectedLapIndex;
    if (idx == null) return null;
    for (final lap in _draftLaps) {
      if (lap.lapIndex == idx) return lap;
    }
    return null;
  }

  LapLengthBounds? boundsForLap(int lapIndex) {
    if (!_draftLaps.any((l) => l.lapIndex == lapIndex)) return null;
    return LapEditorService.computeLapLengthBounds(
      laps: _draftLaps,
      records: prepared.fullCleanedRecords,
      lapIndex: lapIndex,
    );
  }

  EditableLap? findLapAtDistance(double distanceM) {
    for (final lap in _draftLaps) {
      if (distanceM >= lap.startDistanceM - 1e-6 &&
          distanceM <= lap.endDistanceM + 1e-6) {
        return lap;
      }
    }
    return _draftLaps.isNotEmpty ? _draftLaps.last : null;
  }

  LapLengthBounds? get selectedLapBounds {
    final idx = _selectedLapIndex;
    if (idx == null) return null;
    return boundsForLap(idx);
  }

  int get includedLapCount {
    int count = 0;
    for (final lap in _draftLaps) {
      if (_draftFilterState.isIncluded(lap)) count++;
    }
    return count;
  }

  double get analyzedDistanceM {
    double sum = 0.0;
    for (final lap in _draftLaps) {
      if (_draftFilterState.isIncluded(lap)) sum += lap.distanceM;
    }
    return sum;
  }

  bool get isFiltered => includedLapCount < _draftLaps.length;

  bool get canSelectActiveOnly {
    final activeSummaries = _phaseSummaries
        .where((s) => s.group == PhaseFilterGroup.active && s.hasActiveTelemetry)
        .toList();
    if (activeSummaries.isEmpty) return false;
    const activeOnlyState = LapFilterState(
      selectedPhases: {PhaseFilterGroup.active},
    );
    return _draftFilterState != activeOnlyState;
  }

  LapEditorCursorTelemetry resolveTelemetryAt(double distanceM) {
    return LapEditorMapService.resolveCursorTelemetry(
      prepared: prepared,
      draftLaps: _draftLaps,
      draftFilterState: _draftFilterState,
      distanceM: distanceM,
    );
  }

  void setCursorDistance(double? distanceM) {
    if (cursorDistanceM.value != distanceM) {
      cursorDistanceM.value = distanceM;
    }
  }

  void selectLap(int? lapIndex) {
    if (_selectedLapIndex == lapIndex) return;
    _selectedLapIndex = lapIndex;
    notifyListeners();
  }

  void setMapTileStyle(MapTileStyle style) {
    if (_mapTileStyle == style) return;
    _mapTileStyle = style;
    notifyListeners();
  }

  void clearGuardrail() {
    if (_guardrailReason == null) return;
    _guardrailReason = null;
    notifyListeners();
  }

  void _clearInfoBannerState() {
    _infoBannerMessage = null;
    _activeGradeGranularity = null;
    _showGradeGranularityControls = false;
  }

  void clearInfoBanner() {
    if (_infoBannerMessage == null &&
        _activeGradeGranularity == null &&
        !_showGradeGranularityControls) {
      return;
    }
    _clearInfoBannerState();
    notifyListeners();
  }

  bool togglePhaseFilter(PhaseFilterGroup group) {
    _clearInfoBannerState();
    final res = activityAnalyzer.phaseFilter.togglePhaseGroup(
      current: _draftFilterState,
      group: group,
      editableLaps: _draftLaps,
      fullCleaned: prepared.fullCleanedRecords,
    );
    if (!res.accepted) {
      _guardrailReason = res.guardrailReason;
      notifyListeners();
      return false;
    }
    _draftFilterState = res.filterState;
    _guardrailReason = null;
    _commitDraftMutation();
    return true;
  }

  bool toggleLapInclusion(int lapIndex, {bool? forceInclude}) {
    _clearInfoBannerState();
    final res = activityAnalyzer.phaseFilter.toggleLapOverride(
      current: _draftFilterState,
      lapIndex: lapIndex,
      editableLaps: _draftLaps,
      fullCleaned: prepared.fullCleanedRecords,
      forceInclude: forceInclude,
    );
    if (!res.accepted) {
      _guardrailReason = res.guardrailReason;
      notifyListeners();
      return false;
    }
    _draftFilterState = res.filterState;
    _guardrailReason = null;
    _commitDraftMutation();
    return true;
  }

  void selectAllLaps() {
    _clearInfoBannerState();
    final allGroups = {
      for (final lap in _draftLaps) PhaseFilterGroup.fromLapPhase(lap.phase),
    };
    _draftFilterState = LapFilterState(selectedPhases: allGroups);
    _guardrailReason = null;
    _commitDraftMutation();
  }

  bool selectActiveOnly() {
    _clearInfoBannerState();
    const candidate = LapFilterState(
      selectedPhases: {PhaseFilterGroup.active},
    );
    final guardrail = activityAnalyzer.phaseFilter.validateFilterState(
      candidate: candidate,
      editableLaps: _draftLaps,
      fullCleaned: prepared.fullCleanedRecords,
    );
    if (guardrail != FilterGuardrailReason.none) {
      _guardrailReason = guardrail;
      notifyListeners();
      return false;
    }
    _draftFilterState = candidate;
    _guardrailReason = null;
    _commitDraftMutation();
    return true;
  }

  void resetToFitLaps() {
    _clearInfoBannerState();
    _draftLaps = List<EditableLap>.unmodifiable(
      activityAnalyzer.lapEditor.fromFitLaps(
        resolvedRawLaps: prepared.resolvedRawLaps,
        rawTotalDistanceM: prepared.rawTotalDistanceM,
      ),
    );
    _draftSource = hasFitLaps ? LapSource.fitOriginal : LapSource.auto1Km;
    _draftFilterState = activityAnalyzer.phaseFilter.defaultSelectedPhases(
      editableLaps: _draftLaps,
      fullCleaned: prepared.fullCleanedRecords,
    );
    _lapRunTypeTouched = false;
    _guardrailReason = null;
    _selectedLapIndex = _pickDefaultSelectedLap(_draftLaps, _draftFilterState);
    _commitDraftMutation();
  }

  void resetToAuto1Km() {
    _clearInfoBannerState();
    _draftLaps = List<EditableLap>.unmodifiable(
      activityAnalyzer.lapEditor.fromAuto1Km(
        rawTotalDistanceM: prepared.rawTotalDistanceM,
      ),
    );
    _draftSource = LapSource.auto1Km;
    _draftFilterState = const LapFilterState(
      selectedPhases: {PhaseFilterGroup.unstructured},
    );
    _lapRunTypeTouched = false;
    _guardrailReason = null;
    _selectedLapIndex = _pickDefaultSelectedLap(_draftLaps, _draftFilterState);
    _commitDraftMutation();
  }

  /// Collapses the draft partition into 1 full-run unstructured blank-canvas lap (§18.1).
  void clearToSingleLap() {
    if (isAlreadySingleUnstructuredLap) return;
    final single = activityAnalyzer.lapEditor.collapseToSingleLap(
      rawTotalDistanceM: prepared.rawTotalDistanceM,
    );
    if (single.isEmpty) return;
    _draftLaps = List<EditableLap>.unmodifiable(single);
    _draftSource = LapSource.custom;
    _draftFilterState = const LapFilterState(
      selectedPhases: {PhaseFilterGroup.unstructured},
    );
    _lapRunTypeTouched = false;
    _guardrailReason = null;
    _clearInfoBannerState();
    _selectedLapIndex = 1;
    _commitDraftMutation();
  }

  /// Runs 5-stage TP-PLA topographic auto-lapping in distance domain (§19.2).
  /// Non-destructive on flat outdoor courses and indoor/altitude-less runs.
  GradeAutoSplitResult autoSplitByTerrainGrade({
    GradeSplitGranularity granularity = GradeSplitGranularity.balanced,
  }) {
    final result = activityAnalyzer.lapEditor.autoSplitByTerrainGrade(
      fullCleaned: prepared.fullCleanedRecords,
      rawTotalDistanceM: prepared.rawTotalDistanceM,
      hasValidElevationStream: hasValidElevationStream,
      granularity: granularity,
    );
    switch (result.status) {
      case GradeAutoSplitStatus.noElevationStream:
        return result;
      case GradeAutoSplitStatus.flatCourseNoTransitions:
        _guardrailReason = null;
        _infoBannerMessage =
            AppStrings.of(locale).lapEditorAutoGradeFlatNotice;
        if (!_showGradeGranularityControls) {
          _activeGradeGranularity = null;
          _showGradeGranularityControls = false;
        }
        notifyListeners();
        return result;
      case GradeAutoSplitStatus.created:
        _draftLaps = List<EditableLap>.unmodifiable(result.laps);
        _draftSource = LapSource.custom;
        _draftFilterState = const LapFilterState(
          selectedPhases: {PhaseFilterGroup.unstructured},
        );
        _lapRunTypeTouched = false;
        _guardrailReason = null;
        _selectedLapIndex = 1;
        _elevationEnsureRevision++;
        _activeGradeGranularity = granularity;
        _showGradeGranularityControls = true;
        _infoBannerMessage = AppStrings.of(locale)
            .lapEditorAutoGradeApplied(result.laps.length, granularity);
        _commitDraftMutation();
        return result;
    }
  }

  void splitLapAt(double distanceM) {
    _clearInfoBannerState();
    int? targetLapIdx;
    for (final lap in _draftLaps) {
      if (distanceM >= lap.startDistanceM + LapEditorService.minLapDistanceM - 1e-6 &&
          distanceM <= lap.endDistanceM - LapEditorService.minLapDistanceM + 1e-6) {
        targetLapIdx = lap.lapIndex;
        break;
      }
    }
    final updated = activityAnalyzer.lapEditor.addMarkerAt(_draftLaps, distanceM);
    if (identical(updated, _draftLaps)) return;
    if (targetLapIdx != null) {
      _draftFilterState = activityAnalyzer.phaseFilter.shiftOverridesAfterSplit(
        current: _draftFilterState,
        beforeLaps: _draftLaps,
        splitLapIndex: targetLapIdx,
      );
      _selectedLapIndex = targetLapIdx;
    }
    _draftLaps = List<EditableLap>.unmodifiable(updated);
    _draftSource = LapSource.custom;
    _guardrailReason = null;
    _commitDraftMutation();
  }

  void updateLapRunType(int lapIndex, SessionRunType selected) {
    _clearInfoBannerState();
    final autoRt = autoDetectedRunTypeFor(lapIndex);
    final SessionRunType? manual = (selected == autoRt) ? null : selected;
    final updated = activityAnalyzer.lapEditor.setLapRunType(
      _draftLaps,
      lapIndex,
      manual,
    );
    if (listEquals(updated, _draftLaps)) return;
    _draftLaps = List<EditableLap>.unmodifiable(updated);
    _lapRunTypeTouched = true;
    _guardrailReason = null;
    _commitDraftMutation();
  }

  void resetAllLapRunTypesToAuto() {
    _clearInfoBannerState();
    final updated =
        activityAnalyzer.lapEditor.clearAllManualRunTypes(_draftLaps);
    _draftLaps = List<EditableLap>.unmodifiable(updated);
    _lapRunTypeTouched = false;
    _guardrailReason = null;
    _commitDraftMutation();
  }

  void moveLapBoundary(int markerIndex, double newDistanceM) {
    _clearInfoBannerState();
    final updated = activityAnalyzer.lapEditor.moveMarkerTo(
      _draftLaps,
      markerIndex,
      newDistanceM,
    );
    if (identical(updated, _draftLaps)) return;
    final guardrail = activityAnalyzer.phaseFilter.validateFilterState(
      candidate: _draftFilterState,
      editableLaps: updated,
      fullCleaned: prepared.fullCleanedRecords,
    );
    if (guardrail != FilterGuardrailReason.none) {
      _guardrailReason = guardrail;
      notifyListeners();
      return;
    }
    _draftLaps = List<EditableLap>.unmodifiable(updated);
    _draftSource = LapSource.custom;
    _guardrailReason = null;
    _commitDraftMutation();
  }

  void removeLapBoundary(int markerIndex) {
    _clearInfoBannerState();
    final updated =
        activityAnalyzer.lapEditor.removeMarkerAt(_draftLaps, markerIndex);
    if (identical(updated, _draftLaps)) return;
    _draftFilterState = activityAnalyzer.phaseFilter.shiftOverridesAfterMerge(
      current: _draftFilterState,
      beforeLaps: _draftLaps,
      afterLaps: updated,
      markerIndex: markerIndex,
      fullCleaned: prepared.fullCleanedRecords,
    );
    if (_selectedLapIndex != null && _selectedLapIndex! > markerIndex + 1) {
      _selectedLapIndex = _selectedLapIndex! - 1;
    }
    _draftLaps = List<EditableLap>.unmodifiable(updated);
    _draftSource = LapSource.custom;
    _guardrailReason = null;
    _ensureValidSelection();
    _commitDraftMutation();
  }

  void updateLapPhase(int lapIndex, LapPhase phase) {
    _clearInfoBannerState();
    EditableLap? beforeLap;
    for (final lap in _draftLaps) {
      if (lap.lapIndex == lapIndex) {
        beforeLap = lap;
        break;
      }
    }
    if (beforeLap == null) return;
    final updated =
        activityAnalyzer.lapEditor.setLapPhase(_draftLaps, lapIndex, phase);
    _draftFilterState = activityAnalyzer.phaseFilter.applyPhaseMutationCoupling(
      current: _draftFilterState,
      beforeLaps: _draftLaps,
      afterLaps: updated,
      mutatedLapIndex: lapIndex,
      oldPhase: beforeLap.phase,
      newPhase: phase,
      fullCleaned: prepared.fullCleanedRecords,
    );
    _draftLaps = List<EditableLap>.unmodifiable(updated);
    _draftSource = LapSource.custom;
    _guardrailReason = null;
    _commitDraftMutation();
  }

  bool setSelectedLapDistanceM(double targetDistanceM) {
    final idx = _selectedLapIndex;
    if (idx == null) return false;
    final updated = activityAnalyzer.lapEditor.setLapDistanceM(
      laps: _draftLaps,
      lapIndex: idx,
      targetDistanceM: targetDistanceM,
    );
    return _applyPrecisionBoundaryEdit(updated, idx);
  }

  bool setSelectedLapDurationSec(
    double targetDurationSec, {
    int stepperDeltaSign = 0,
  }) {
    final idx = _selectedLapIndex;
    if (idx == null) return false;
    final updated = activityAnalyzer.lapEditor.setLapDurationSec(
      laps: _draftLaps,
      records: prepared.fullCleanedRecords,
      lapIndex: idx,
      targetDurationSec: targetDurationSec,
      stepperDeltaSign: stepperDeltaSign,
    );
    return _applyPrecisionBoundaryEdit(updated, idx);
  }

  bool _applyPrecisionBoundaryEdit(
    List<EditableLap> updated,
    int editedLapIndex,
  ) {
    _clearInfoBannerState();
    if (identical(updated, _draftLaps)) {
      _draftRevision++;
      notifyListeners();
      return false;
    }
    final guardrail = activityAnalyzer.phaseFilter.validateFilterState(
      candidate: _draftFilterState,
      editableLaps: updated,
      fullCleaned: prepared.fullCleanedRecords,
    );
    if (guardrail != FilterGuardrailReason.none) {
      _guardrailReason = guardrail;
      _draftRevision++;
      notifyListeners();
      return false;
    }
    _draftLaps = List<EditableLap>.unmodifiable(updated);
    _draftSource = LapSource.custom;
    _guardrailReason = null;
    _syncBeaconToEditedBoundary(editedLapIndex);
    _commitDraftMutation();
    return true;
  }

  void _syncBeaconToEditedBoundary(int editedLapIndex) {
    final idx = _draftLaps.indexWhere((l) => l.lapIndex == editedLapIndex);
    if (idx == -1) return;
    final isLast = idx == _draftLaps.length - 1;
    setCursorDistance(
      isLast ? _draftLaps[idx].startDistanceM : _draftLaps[idx].endDistanceM,
    );
  }

  bool commitToApp(AppController appController) {
    if (!canApply) {
      _guardrailReason = activityAnalyzer.phaseFilter.validateFilterState(
        candidate: _draftFilterState,
        editableLaps: _draftLaps,
        fullCleaned: prepared.fullCleanedRecords,
      );
      notifyListeners();
      return false;
    }
    return appController.applyLapEditorDraft(
      editableLaps: _draftLaps,
      lapSource: _draftSource,
      filterState: _draftFilterState,
      mapTileStyle: _mapTileStyle,
      activatePerLapMode:
          didEditAnyLapRunType && initialRunTypeMode != RunTypeMode.perLap,
    );
  }

  void _ensureValidSelection() {
    if (_draftLaps.isEmpty) {
      _selectedLapIndex = null;
      return;
    }
    if (_selectedLapIndex == null ||
        !_draftLaps.any((l) => l.lapIndex == _selectedLapIndex)) {
      _selectedLapIndex = _pickDefaultSelectedLap(_draftLaps, _draftFilterState);
    }
  }

  void _commitDraftMutation() {
    _draftRevision++;
    _recomputeMemoized();
    notifyListeners();
  }

  void _recomputeMemoized() {
    final owners = activityAnalyzer.phaseFilter.assignRecordsToLaps(
      _draftLaps,
      prepared.fullCleanedRecords,
    );
    _phaseSummaries = activityAnalyzer.phaseFilter.computePhaseSummaries(
      editableLaps: _draftLaps,
      filterState: _draftFilterState,
      fullCleaned: prepared.fullCleanedRecords,
      precomputedOwners: owners,
    );
    _lapDetections = activityAnalyzer.runTypeDetector.detectPerLapRunTypes(
      editableLaps: _draftLaps,
      fullCleaned: prepared.fullCleanedRecords,
      profile: profile,
      precomputedOwners: owners,
    );
    _draftLapAvgGrades = _computeDraftLapAvgGrades(owners);
    _mapSnapshot = _mapService.buildFullRunSnapshot(
      prepared: prepared,
      draftLaps: _draftLaps,
      draftFilterState: _draftFilterState,
    );
  }

  Map<int, double> _computeDraftLapAvgGrades(List<int> owners) {
    if (!hasValidElevationStream) return const {};
    final records = prepared.fullCleanedRecords;
    final activeSum = <int, double>{};
    final activeCount = <int, int>{};
    final allSum = <int, double>{};
    final allCount = <int, int>{};

    for (int i = 0; i < records.length; i++) {
      final owner = owners[i];
      if (owner <= 0) continue;
      final g = records[i].gradePercent;
      if (!g.isFinite) continue;
      allSum[owner] = (allSum[owner] ?? 0.0) + g;
      allCount[owner] = (allCount[owner] ?? 0) + 1;
      if (records[i].isRunningActive) {
        activeSum[owner] = (activeSum[owner] ?? 0.0) + g;
        activeCount[owner] = (activeCount[owner] ?? 0) + 1;
      }
    }

    final result = <int, double>{};
    for (final lap in _draftLaps) {
      final idx = lap.lapIndex;
      final ac = activeCount[idx] ?? 0;
      if (ac > 0) {
        result[idx] = activeSum[idx]! / ac;
      } else {
        final tc = allCount[idx] ?? 0;
        if (tc > 0) {
          result[idx] = allSum[idx]! / tc;
        }
      }
    }
    return Map<int, double>.unmodifiable(result);
  }

  static int? _pickDefaultSelectedLap(
    List<EditableLap> laps,
    LapFilterState filterState,
  ) {
    if (laps.isEmpty) return null;
    for (final lap in laps) {
      if (filterState.isIncluded(lap)) return lap.lapIndex;
    }
    return laps.first.lapIndex;
  }

  @override
  void dispose() {
    cursorDistanceM.dispose();
    super.dispose();
  }
}
