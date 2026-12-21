# Technical Code Reviews — RunAnalyzer

> **Reviewer**: `tech-lead` (Technical Lead, Architect & Code Reviewer)  
> **Reviewed Agent**: `developer`

---

## Sprint 1 — Code Review Cycle 1 (`TASK-01` through `TASK-05`)

- **Date**: 2026-11-07
- **Verdict**: `CHANGES_REQUESTED`
- **Tasks Reviewed**: `TASK-01`, `TASK-02`, `TASK-03`, `TASK-04`, `TASK-05`

### 1. What Went Well (Strengths)
- **Zero-Host-Pollution Docker Pipeline (`TASK-01`)**: Clean multi-stage `Dockerfile`, `docker-compose.yml`, and `scripts/*.sh` wrappers. `dart analyze` reports 0 warnings/errors and all 32 tests run inside Docker.
- **Pure-Dart FIT & ZIP Ingestion (`TASK-02`)**: `FitBinaryDecoder`, `FitFieldScaling`, and `ActivityIngestor` cleanly parse `test/fixtures/24915433799.zip` (9,068 records) with zero Flutter UI imports and solid sentinel/bounds counter-tests.
- **Core Mathematical Engine & Profile Reactivity (`TASK-03`)**: Morin (2005) spring-mass equations, Minetti (2002) 5th-order polynomial GAP, and Multi-Profile reactivity ($91\text{ kg}$ vs $70\text{ kg}$, $L_0 = 80\text{ cm}$ vs Winter $0.53H$) are well-structured and backed by unit counter-tests.

### 2. Mandatory Changes Requested (`CHANGES_REQUESTED`)
1. **`[CR-01]` CustomPainter Font Family (`Ahem` Tofu Blocks) & Unicode Glyph Fixes (`lib/ui/`)**: Add `fontFamily: 'Roboto'` to all `TextStyle` instances inside `CustomPainter` classes, replace unsupported unicode arrows (`→`, `▲`) with ASCII equivalents, and expand screenshot heights for `02-tier1-executive-and-coach.png` and `05-tier3-asymmetry-decoupling-fatigue.png`.
2. **`[CR-02]` Split Pace Calculation During Timer Pauses (`lib/domain/services/split_calculator.dart`)**: Compute split `avgSpeed` from active running samples so timer pauses do not inflate split paces (`7 km` and `13 km`).
3. **`[CR-03]` Pace Rounding Edge Case (`4:60 /km` -> `5:00 /km`)**: Round total seconds before computing minutes and seconds.
4. **`[CR-04]` Dynamic Threshold Status Zones in `DiagnosticExporter`**: Evaluate `ThresholdEvaluator` dynamically instead of hardcoding `'Optimal'`.
5. **`[CR-05]` Virtual Coach Rule 5 Decoupling Evaluation**: Evaluate `max(Pa:Hr, Pw:Hr)` so high power-to-HR decoupling (`Pw:Hr = 8.26%`) is properly flagged.
6. **`[CR-06]` Hardware Sensor Identification & Deduplication**: Map Garmin Product `2593` to `Garmin Running Dynamics Pod (Waist CoM Tier 1)`, `Prod 4606` to `Garmin HRM-200 Chest Strap`, and deduplicate `Prod 4313` (`Garmin Epix 2 Pro`).
7. **`[CR-07]` Dual-Stream Overlay & Y-Axis Labels in Chart 1**: Plot both primary and secondary paired streams with Y-axis bounds in `SynchronizedExplorerChart`.

---

## Sprint 1 — Code Review Cycle 2 (`TASK-01` through `TASK-05`)

- **Date**: 2026-11-07
- **Verdict**: `APPROVED`
- **Tasks Approved**: `TASK-01` (`DONE`), `TASK-02` (`DONE`), `TASK-03` (`DONE`), `TASK-04` (`DONE`), `TASK-05` (`DONE`)

### Verification Summary
- **Static Analysis (`./scripts/analyze.sh` in Docker)**: `0 errors, 0 warnings`.
- **Automated Test Suite (`./scripts/test.sh` in Docker)**: `35/35 tests passing` (including 3 new regression/counter-tests for split timer pauses, `299.7s -> 5:00` pace rounding, and dual `Pa:Hr`/`Pw:Hr` decoupling coaching triggers).
- **Visual & Diagnostic Inspection (`docs/04-reviews/screenshots/`)**:
  - [`diagnostic-report.json`](./screenshots/diagnostic-report.json) and [`diagnostic-report.md`](./screenshots/diagnostic-report.md) accurately report the 3 hardware sensors (`Epix 2 Pro`, `HRM-200 Chest Strap`, `Running Dynamics Pod [Waist CoM Tier 1]`), dynamic status zones, corrected active split paces, and all 3 triggered Virtual Coach prescriptions.
  - All 7 screenshots ([`01-full-dashboard-overview.png`](./screenshots/01-full-dashboard-overview.png) through [`07-profile-manager-modal.png`](./screenshots/07-profile-manager-modal.png)) render crisp `Roboto` typography, dual-stream overlays in Chart 1, complete 3-Layer Coach cards in Tier 1, and the full 6-axis radar polygon in Chart 7a.


---

## Sprint 2 — Code Review Cycle 1 (`TASK-06` through `TASK-10`)
- **Date**: 2026-11-07
- **Reviewer**: Tech Lead (`tech-lead`)
- **Scope**: Sprint 2 (`RunAnalyzer v1.1 Evolution`) — `US-10` through `US-14` (`TASK-06` to `TASK-10`)
- **Verdict**: `CHANGES_REQUESTED`

### 1. Architectural & Clean Code Verification (`lib/AGENTS.md`)
- **Pure Dart Domain Isolation (`lib/domain/`)**: **PASS**. Zero `package:flutter` or `dart:ui` imports exist anywhere in `lib/domain/`.
- **Dynamic Target Engine & Run Type Auto-Detection (`TASK-06`)**: **PASS (with 2 surgical fixes below)**. `SessionRunType`, `RunTypeDetector.detectDefaultRunType`, and the Master Scaling Coefficient Matrix in `ThresholdEvaluator` and `VirtualCoach` faithfully implement Domain Guidelines §5.1–§5.4.
- **Tier 4 (`Chart 7B`) 18-Column Scientific Tooltips (`TASK-07`)**: **PASS**. `SplitTooltipBuilder` provides complete bilingual (`en`/`it`) definitions, formulas, and live-interpolated target ranges for all 18 columns (`#`, `Dist`, `Time`, `Pace`, `GAP`, `HR`, `Power`, `Cadence`, `Step Len`, `GCT`, `Flight`, `DF%`, `VO`, `VR%`, `k_leg`, `k_vert`, `RE_GAP`, `L/R Bal`).
- **Bilingual Localization `EN`/`IT` (`TASK-08`)**: **PASS**. `AppLocale`, `AppStrings`, browser locale auto-detection, and `localStorage` persistence (`run_analyzer.preferred_locale_v1`) are cleanly implemented.
- **Non-Blocking Trackpad Scroll Over Tooltips (`TASK-09` / `US-13`)**: **PASS**. `MetricTooltip` uses `MouseRegion` + `OverlayPortal` + `IgnorePointer(ignoring: true)` with Zero Material `Tooltip` widgets in `lib/ui/`, verified by widget tests.
- **Instant Reactive UI Auto-Refresh (`TASK-10` / `US-14`)**: **PASS**. `AppController.analysisRevision`, `KeyedSubtree(key: ValueKey('dashboard_rev_${controller.analysisRevision}_${controller.locale.code}'))`, `_ExplorerChartPainter.shouldRepaint`, and `ProfileManagerModal` controller lifecycle/decimal parsing are cleanly implemented and verified by widget tests.

### 2. Required Surgical Fixes Before Approval
1. **`[CR-S2-01]` (`lib/domain/models/runner_profile.dart` & `lib/ui/header/profile_manager_modal.dart`) — Fix Default Reference Profile `rFtpWatts` to `null` for Sensor-Aware Garmin Power (§5.3.1 & Worked Table §5.5)**:
   - `RunnerProfile.defaultReferenceProfile()` currently hardcodes `rFtpWatts: 340.0` (Stryd baseline), which overrides the sensor-calibrated Garmin Native formula $P_{\text{LT,Garmin}} = 1.32 \times 91.0 \times 3.6364 = 436.8\text{ W}$ in `ThresholdEvaluator.getPowerBand`. As a result, `diagnostic-report.md` evaluates `395.64 W` as `Action Needed` instead of `Optimal` (`349 – 402 W` for `long_run` per Worked Verification Table §5.5).
   - **Action**: Change `rFtpWatts: 340.0` to `rFtpWatts: null` in `RunnerProfile.defaultReferenceProfile()`, add `bool clearRFtpWatts = false` in `RunnerProfile.copyWith`, and pass `clearRFtpWatts: rFtp == null` when saving in `ProfileManagerModal._saveChanges()`. Add an explicit assertion in `test/unit/run_type_and_dynamic_targets_test.dart` verifying that `evaluatePower(395.64, defaultProfile, SessionRunType.longRun)` returns `MetricStatusZone.optimal` (`349–402 W`).
2. **`[CR-S2-02]` (`lib/domain/services/threshold_evaluator.dart` & `lib/domain/services/activity_analyzer.dart`) — Pass Actual `avgCadenceSpm` into Pillar 2 Health Score (§5.4.1)**:
   - In `ThresholdEvaluator.computeHealthScores` (lines 598–605), `_scoreSubMetric` for `sSpm` passes `value: spmRef` (comparing reference cadence against itself) instead of the runner's actual cadence.
   - **Action**: Add `double? spm` parameter to `ThresholdEvaluator.computeHealthScores`, score `value: spm` against `[spmRef - 5.0, spmRef + 12.0]`, and pass `spm: avgCad` in `ActivityAnalyzer.analyze`.
3. **`[CR-S2-03]` (`lib/domain/services/diagnostic_exporter.dart` & `lib/ui/tier1_executive/kpi_cards_grid.dart`) — Fix Contact Time Asymmetry Evaluator Call & Sequential KPI Category Numbering (`1, 2, 3, 4`)**:
   - In `DiagnosticExporter.toMarkdown` (line 263), replace `evaluator.evaluateAsymmetryShift((a.avgContactTimeAsymmetryMs ?? 0.0) / 10.0)` with `evaluator.evaluateContactTimeAsymmetry(a.avgContactTimeAsymmetryMs ?? 0.0)`. In `DiagnosticExporter.toJsonMap` (lines 108–122), pass `isHillyCourse: a.isHillyCourse` to `evaluateAerobicDecoupling` and include `power` and `bfdi` in `metricStatusZones`.
   - In `KpiCardsGrid` (`lib/ui/tier1_executive/kpi_cards_grid.dart`) / `AppStrings`, align the KPI category order and numbering so the 4 sections read sequentially `1.`, `2.`, `3.`, `4.` instead of `1.`, `3.`, `2.`, `4.`.
   - Re-run `./scripts/analyze.sh`, `./scripts/test.sh`, and `./scripts/generate-reports.sh` inside Docker so `diagnostic-report.json`, `diagnostic-report.md`, and the 9 golden screenshots reflect these fixes.


---

## Sprint 2 — Code Review Cycle 2 (`TASK-06` through `TASK-10`)
- **Date**: 2026-11-07
- **Reviewer**: Tech Lead (`tech-lead`)
- **Scope**: Verification of surgical fixes `[CR-S2-01]`, `[CR-S2-02]`, and `[CR-S2-03]` + Docker test/analyzer/report regeneration
- **Verdict**: `APPROVED`

### 1. Resolution of Cycle 1 Findings
- **`[CR-S2-01]` (`RunnerProfile.defaultReferenceProfile()` & Sensor-Aware Power Band)**: **RESOLVED**. `rFtpWatts` is now `null` by default (with `clearRFtpWatts` support in `copyWith`), deriving $P_{\text{LT,Garmin}} = 436.8\text{ W}$ (`349 – 402 W` for `long_run`) and classifying `395.64 W` as `Optimal` in `diagnostic-report.md` and `diagnostic-report.json`, matching Worked Verification Table §5.5.
- **`[CR-S2-02]` (`ThresholdEvaluator.computeHealthScores` Cadence Sub-Score)**: **RESOLVED**. `computeHealthScores` now accepts `double? spm` and evaluates actual `avgCadenceSpm` against `[spmRef - 5.0, spmRef + 12.0]`.
- **`[CR-S2-03]` (`DiagnosticExporter` & `KpiCardsGrid` Sequential Category Numbering)**: **RESOLVED**. `DiagnosticExporter` uses `evaluateContactTimeAsymmetry` and passes `isHillyCourse: a.isHillyCourse`, and `KpiCardsGrid` renders categories sequentially (`1.`, `2.`, `3.`, `4.`), confirmed visually in `08-italian-dashboard-overview.png`.

### 2. Quality Gate Summary
- **Static Analysis (`./scripts/analyze.sh` in Docker)**: 0 errors, 0 warnings.
- **Automated Test Suite (`./scripts/test.sh` in Docker)**: 52/52 tests passing (unit, counter, widget, and golden screenshot tests).
- **Diagnostic & Visual Evidence (`./scripts/generate-reports.sh` in Docker)**: `diagnostic-report.json`, `diagnostic-report.md`, and all 9 screenshots (`01` through `09`) in `docs/04-reviews/screenshots/` are up-to-date and verified.
- **Backlog Status**: `TASK-06`, `TASK-07`, `TASK-08`, `TASK-09`, and `TASK-10` are `DONE`.


---

## Sprint 3 — Code Review Cycle 1 (`TASK-11` through `TASK-15`)
- **Date**: 2026-11-24
- **Reviewer**: Tech Lead (`tech-lead`)
- **Scope**: Sprint 3 (`RunAnalyzer v1.2 — 3-Zone Threshold Transparency, Chart Reading Guides & UX Polish`) — `US-15` through `US-19` (`TASK-11` to `TASK-15`)
- **Verdict**: `APPROVED`

### 1. Architectural & Clean Code Verification (`lib/AGENTS.md`)
- **Pure-Dart Domain Isolation (`lib/domain/`)**: **PASS**. Zero `package:flutter` or `dart:ui` imports exist anywhere in `lib/domain/`. `KpiTooltipBuilder`, `SplitTooltipBuilder`, `ChartReadingGuideBuilder`, and `ThresholdEvaluator` are 100% pure Dart.
- **Tier 1 Full 3-Zone Threshold Breakdown & Calibration Drivers (`TASK-11` / `US-15`)**: **PASS**. `ThresholdEvaluator` implements the canonical 3-zone equations for `Peak vGRF` ($F_{\max}$ in $\text{N}$ and $\text{BW}$) and `Stance Elastic Fraction` ($\text{SEF}\%$) per Domain Guidelines §6.1.1. `KpiTooltipBuilder` equips all 5 Health Score / Pillar gauges and all 16 Tier 1 KPI cards with 🟢 `Optimal`, 🟡 `Monitor`, 🔴 `Action Needed`, and ⚙️ `Calibration Drivers` in both `en` and `it`.
- **Tier 4 (`Chart 7B`) `UnconstrainedBox` 340px Wrapping Fix & 18-Column 3-Zone Breakdown (`TASK-12` / `US-16`)**: **PASS**. `ScientificHeaderTooltip` wraps its `OverlayPortal` follower child in `IgnorePointer` + `UnconstrainedBox` + `SizedBox(width: 340)` with dynamic viewport clamping (`_calculateClampedOffset`), preventing `DataTable`'s narrow column header `leaderSize` constraints from squashing or clipping the tooltip. Visually confirmed in `09-tier4-column-tooltip-preview.png` and verified by widget layout assertion (`size.width == 340.0`).
- **Educational "How to Read This Chart" Guides Across All 10 Panels & Charts (`TASK-13` / `US-17`)**: **PASS**. `ChartReadingGuideBuilder` and `ChartInfoTooltip` (`ⓘ How to read` / `ⓘ Come leggere`) are integrated into all 10 `SectionCard` instances across Tiers 1–4 with live-interpolated profile and run-type targets.
- **Uniform 4-Tier Visual Hierarchy & Untruncated Header Dropdowns (`TASK-14` / `US-18`, `US-19`)**: **PASS**. `DashboardScreen` renders uniform `TierSectionHeader` banners (`TIER 1` through `TIER 4`) and `SectionCard` tier badges (`TIER 1 • PANEL 1A` through `TIER 4 • CHART 7B`). `TopControlBar` uses `selectedItemBuilder` on both `SessionRunType` and `RunnerProfile` dropdowns so open popup menu items render their full text without truncation.

### 2. Quality Gate Summary (`TASK-15`)
- **Static Analysis (`./scripts/analyze.sh` in Docker)**: 0 errors, 0 warnings.
- **Automated Test Suite (`./scripts/test.sh` in Docker)**: 57/57 tests passing (`100%` pass rate across unit, counter, widget layout, scroll propagation, reactivity, and golden screenshot tests).
- **Diagnostic & Visual Evidence (`./scripts/generate-reports.sh` in Docker)**: `diagnostic-report.json`, `diagnostic-report.md`, and all 9 high-resolution screenshots (`01` through `09`) in `docs/04-reviews/screenshots/` are regenerated and verified.
- **Backlog Status**: `TASK-11`, `TASK-12`, `TASK-13`, `TASK-14`, and `TASK-15` are `DONE`.


---

## Sprint 4 — Code Review Cycle 1 (`CREV-04`: `TASK-16` through `TASK-20`)
- **Date**: 2026-12-03
- **Reviewer**: Tech Lead (`tech-lead`)
- **Scope**: Sprint 4 (`RunAnalyzer v1.3 Evolution — Activity Trimming, Auto Warm-Up/Cool-Down Detection & Strict Real-Lap Alignment`) — `US-20` through `US-24` (`TASK-16` to `TASK-20`)
- **Verdict**: `APPROVED`

### 1. Architectural & Clean Code Verification (`lib/AGENTS.md`)
- **Pure-Dart Domain & Ingestion Isolation (`lib/data/`, `lib/domain/`)**: **PASS**. Zero `package:flutter` or `dart:ui` imports exist anywhere in `lib/data/` or `lib/domain/`.
- **FIT Structured Workout Parser & Sentinel Zero-Value Safety (`TASK-16` / `US-20`, `US-24`)**: **PASS**. `ActivityIngestor` cleanly decodes `workout` (#26), `workout_step` (#27), and full `lap` (#19) identity/phase/timestamp metadata (`message_index` #254, `start_time` #2, `timestamp` #253 as `endTime` with Garmin fallback guard, `intensity` #23, `lap_trigger` #24, `wkt_step_index` #71). `FitFieldScaling.isInvalidSentinel` zero-value safety (`uint16` #132 and `enum` #0 preserve `0`) is locked by counter-tests, and `test/fixtures/25271317917.zip` is registered cleanly in `pubspec.yaml`.
- **Pure-Dart `TrimDetectorService` & Models (`TASK-17` / `US-20`, `US-21`)**: **PASS**. `ActivityTrimRange`, `TrimMode`, `TrimDetectionResult`, `ResolvedRawLap`, and `PreparedRawActivity` cleanly encapsulate trimming state. `TrimDetectorService` shares `BiomechanicsEngine.computeGapSpeed` (DRY), faithfully implements modality-agnostic §7.1 explicit FIT detection (contiguous warm-up/cool-down aggregation, post-cooldown trailing micro-lap absorption, core-block safety guardrail) and §7.2 30s-binned dual-signal (GAP+HR) heuristic estimation (robust median/MAD core & late-core baselines, 2-bin hysteresis, kinematic-only fallback, and mandatory Anti-Fatigue Guard). Empirically verified on both `25271317917.zip` (`autoExplicitFit`, `1.91 km` WU + `2.28 km` CD $\rightarrow$ `7.91 km` core) and `24915433799.zip` (`suggestedHeuristic`, leading WU `1.69 km`, `High Confidence`, Anti-Fatigue Guard preserving Laps 28–29).
- **Trimmed Analysis Pipeline & Reactive State (`TASK-18` / `US-23`, `US-24`)**: **PASS**. `ActivityAnalyzer.prepare` caches one-time full-run `SignalCleaner` output, `TrimDetectionResult`, and downsampled `<= 280`-point `FullRunSparklinePoint` series, while `analyzePrepared` slices & re-zeros coordinates cleanly to `0.00 km` / `00:00` (retaining `SamplePoint.rawDistanceM` for exact raw-lap intersection). `SplitCalculator.computeGarminLapsForTrim` enforces immutable `Lap N` identity, shifted trimmed spans, `5.0 m` partial-lap tolerance (`isPartialStart`/`isPartialEnd`), and strict 18-column in-range active-sample recalculation. Adaptive Warm-Up Gate ($G_{\text{eff}}$), `Work-Bout Pa:Hr` isolation, re-anchored `T1`/`T3` windows, and upgraded structured `RunTypeDetector` (Rules `0A`/`0B`/`0C` classifying `25271317917.zip` as `tempoThreshold`) match Domain Guidelines §7.4 exactly. `AppController` cleanly handles `SampleFixtureId` dual loading, preserves manual `SessionRunType` override across trim edits, and preserves active trim across profile/locale changes.
- **Laboratory UI, Interactivity & Visual Inspection (`TASK-19` / `US-20`–`US-24`)**: **PASS**.
  - Visual inspection of screenshots `10-sprint4-auto-trim-4x1600m-overview.png` through `14-sprint4-trimming-italian-ui.png` confirms zero layout clipping, crisp typography, aligned GAP+HR sparklines with top FIT lap phase ribbons, smooth translucent excluded overlays, continuous `RangeSlider` (`divisions: null`, zero lap snapping, 60 FPS local drag preview), clean inline Heuristic Suggestion Banner, untruncated `Samples ▾` (`Esempi ▾`) popup menu (`US-19`), synchronized `ActivityBanner` core chip, Tier 4 real/partial-lap badges with pointer-transparent `MetricTooltip` (`US-13`), Chart 5 Adaptive Gate & `Work-Bout Pa:Hr` badges, and complete Italian (`IT`) localization of all 31 canonical §7.5 glossary keys.
  - *Minor non-blocking polish observation*: Sparkline mini-legend labels `'GAP Speed'` / `'Heart Rate'` in `lib/ui/header/activity_trim_panel.dart` (lines 503–504) remain in English in `IT` mode; safe to leave or localize opportunistically in a future pass.

### 2. Quality Gate Summary (`TASK-20`)
- **Static Analysis (`./scripts/analyze.sh` in Docker)**: `0 errors, 0 warnings`.
- **Automated Test Suite (`./scripts/test.sh` in Docker)**: `84/84 tests passing` (`100%` pass rate across all Sprint 1–4 unit, counter-test, widget, scroll propagation, reactivity, and golden tests — including HR-target structured workout, trailing micro-lap absorption, core-block guardrail, Anti-Fatigue Guard, mid-lap partial-lap alignment & 18-column recalculation, and Sprint 1–3 regression invariance).
- **Diagnostic & Visual Evidence (`./scripts/generate-reports.sh` in Docker)**: Dual-fixture `diagnostic-report.json`, `diagnostic-report.md`, and all `14/14` Golden PNG screenshots (`01` through `14`) in `docs/04-reviews/screenshots/` are regenerated and verified.
- **Backlog Status**: `TASK-16`, `TASK-17`, `TASK-18`, `TASK-19`, and `TASK-20` are `DONE`.


---

## Sprint 5 — Code Review Cycle 1 (`CREV-05`: `TASK-21` through `TASK-25`)
- **Date**: 2026-12-03
- **Reviewer**: Tech Lead (`tech-lead`)
- **Scope**: Sprint 5 (`RunAnalyzer v1.4 Evolution — Interactive Trim & Lap Editor & Unified Single Source of Truth for Laps & Phases`) — `US-25` through `US-29` (`TASK-21` to `TASK-25`)
- **Verdict**: `APPROVED`

### 1. Architectural & Clean Code Verification (`lib/AGENTS.md`)
- **Pure-Dart Domain Isolation (`lib/data/`, `lib/domain/`)**: **PASS**. Zero `package:flutter` or `dart:ui` imports exist anywhere in `lib/data/` or `lib/domain/` (`0` matches).
- **Editable Lap Models & `LapEditorService` (`TASK-21` / `US-25`, `US-26`, `US-28`)**: **PASS**. `LapSource` (`fitOriginal`, `auto1Km`, `custom`) and immutable `EditableLap` cleanly model contiguous full-run lap partitions ($0.0 = b_0 < b_1 < \dots < b_K = D_{\text{raw,total}}$). `LapEditorService` enforces the `50.0 m` minimum lap guardrail on `canAddMarkerAt`/`addMarkerAt`, strictly clamps `moveMarkerTo` to $[b_{k-1} + 50, b_{k+1} - 50]$ (zero boundary crossing), enforces dominant-segment phase inheritance with leading-lap tie-break and sequential renumbering on `removeMarkerAt`, handles `0`-lap FIT fallback and `< 50.0 m` trailing micro-sliver absorption with neutral `LapPhase.unknown` on `fromAuto1Km`, and exposes `detectPhaseTrimRange` reusing `TrimDetectorService` and the §7.1.3 core-block safety guardrail.
- **Unified Analysis Pipeline & In-Memory `AppController` (`TASK-22` / `US-27`, `US-28`, `US-29`)**: **PASS**. `SplitCalculator.computeEditableLapsForTrim` projects any `List<EditableLap>` onto the active trim window with immutable `Lap N` numbering, shifted re-zeroed distances, `5.0 m` partial-lap tolerance, and strict in-range 18-column recalculation (`computeGarminLapsForTrim` cleanly delegates to it with zero duplication). `ActivityAnalyzer.analyzePrepared` propagates canonical `trimmedLaps` into `RunTypeDetector`, `Work-Bout Pa:Hr`, and `AnalyzedActivity` while preserving Sprint 1–4 backward compatibility and zeroing the Adaptive Warm-Up Gate ($G_{\text{eff}} = 0\text{ s}$) when `Apply Phase Trim` trims a leading warm-up $\ge 180\text{ s}$. `AppController` keeps all lap edits strictly in-memory (`_editableLaps`, `_lapSource`, `_isPhaseAlignedStartTrim`), ensures zero forced slider jump on `setLapPhase`, and exposes reactive `availablePhaseTrimRange` / `canApplyPhaseTrim`.
- **Dual-Lane `Activity Trim & Lap Editor` & Context Menu (`TASK-23` / `US-25`–`US-28`)**: **PASS**. `LapEditorTrack` aligns all three vertical bands (`Top Lane 32 px` draggable boundary pins & phase ribbon, `Middle Band 72 px` GAP+HR sparklines with faint dashed lap drop-lines & trim masks, `Bottom Lane 32 px` continuous `RangeSlider` with `divisions: null`) via shared `_kTrackHorizontalInset = 14.0`, supports 60 FPS local pin dragging with live clamped boundary tooltips, suppresses the native web context menu cleanly only inside the track `MouseRegion` on `kIsWeb` (with safe teardown in `dispose()`), preserves vertical mouse-wheel scrolling (`US-13`), and renders a crisp dark-lab right-click `showMenu` for boundary markers and lap segments (disabling `< 50 m` splits cleanly). `ActivityTrimPanel` adds `FIT Laps` / `Auto 1 km` resets, live `LapSource` badge, and dynamic `Apply Phase Trim`. All 23 canonical §8.4 `en`/`it` strings are implemented verbatim in `AppStrings` (and our Sprint 4 `CREV-04` polish note for localizing `'GAP Speed'`/`'Heart Rate'` is resolved).
- **Unified Chart Propagation & Visual Inspection (`TASK-24` / `US-29`)**: **PASS**.
  - Chart 1 (`SynchronizedExplorerChart`) renders faint dashed vertical lap dividers synchronized via binary search on `activeSamples` (`(idx / (n - 1)) * w`) with `>= 28.0 px` horizontal label decluttering (`L2`, `L3`, ...) and compares `trimmedLaps` in `shouldRepaint`.
  - Charts 3 & 4 (`GaitDutyRibbonChart`, `GctAsymmetryChart`) consume `activity.trimmedLaps`, display `L{n}{*}` tags, and compare `splits` in `shouldRepaint`.
  - Tier 4 (`SplitsHeatmapTable`) removes the redundant split-mode toggle and displays the read-only `tier4_lap_source_pill` + `Synced with Trim & Lap Editor` hint.
  - Visual inspection of Golden PNG screenshots `15-sprint5-dual-lane-trim-lap-editor.png` through `18-sprint5-lap-editor-italian-ui.png` confirms razor-sharp dual-lane pixel alignment, zero clipping or overlapping labels, accurate mid-repeat split synchronization (`L2`–`L9` across Charts 1, 3, 4, and 7B), crisp dark-lab right-click context menu with phase checkmark & visible `Apply Phase Trim` button, and 100% localized Italian UI.

### 2. Quality Gate Summary (`TASK-25`)
- **Static Analysis (`./scripts/analyze.sh` in Docker)**: `0 errors, 0 warnings`.
- **Automated Test Suite (`./scripts/test.sh` in Docker)**: `100/100 tests passing` (`100%` pass rate across all Sprint 1–5 unit, counter-test, widget interaction, drag/context-menu, scroll-propagation, Italian localization, and regression suites).
- **Diagnostic & Visual Evidence (`./scripts/generate-reports.sh` in Docker)**: Dual-fixture `diagnostic-report.json`, `diagnostic-report.md` (including Sprint 5 Scenarios A1, A2, and B), and all `18/18` Golden PNG screenshots (`01` through `18`) in `docs/04-reviews/screenshots/` are regenerated and verified.
- **Backlog Status**: `TASK-21`, `TASK-22`, `TASK-23`, `TASK-24`, and `TASK-25` are `DONE`.


---

## `CREV-06` — Sprint 6 (`RunAnalyzer v1.5` Full Mobile & Responsive Web UI — Round 1)
- **Date**: 2026-12-07
- **Reviewer**: `tech-lead`
- **Scope**: `TASK-26` through `TASK-31` (`US-31`–`US-36`)
- **Verdict**: `CHANGES_REQUESTED`

### Findings
- **Architecture, Clean Code & Tests (`121/121` passing, `0` analyzer warnings)**: **PASS**. Centralized `Responsive` (`MediaQuery.sizeOf`), pure Chart 1 §9.2 axis/scale helpers, shared `AdaptiveBarLayout` + `paintAdaptiveLapLabels`, `EditLapsSheet` delegating 100% to `AppController`, dual-`DataTable` frozen `SPLIT` column with proper `ScrollController` disposal, and zero desktop regressions (`01-full-dashboard-overview.png`).
- **Visual QA Findings Requiring Quick Polish Before Domain Review**:
  1. Replace unsupported Unicode `→`, `↓`, and `⚙️` glyphs (rendering as `☒` tofu boxes in PNGs `21`, `22`, `23`) with crisp Material vector `Icon`s (`Icons.arrow_forward`, `Icons.arrow_downward`, `Icons.tune`).
  2. Reorder PNG `20` (`test/goldens/dashboard_screenshots_test.dart`) so `KpiCardsGrid` appears between `HealthScorePanel` and `VirtualCoachPanel` and is visibly rendered in frame alongside the 2×2 Pillars and Virtual Coach (`US-36` AC #3).
  3. Fix duplicate `+ + Nuovo Profilo` label in `ProfileManagerModal`, bound profile chip width with ellipsis, and add a horizontal scroll cue on `PaceBucketProfileChart` when `needsScroll == true`.


---

## `CREV-06` — Sprint 6 (`RunAnalyzer v1.5` Full Mobile & Responsive Web UI)
- **Date**: 2026-12-07
- **Reviewer**: `tech-lead`
- **Scope**: `TASK-26` through `TASK-31` (`US-31`–`US-36`)
- **Verdict**: `APPROVED` *(Round 1: `CHANGES_REQUESTED` → Round 2: `APPROVED`)*

### 1. Architectural, Clean Code & Visual Review Summary
- **Centralized Responsive System & App Shell (`TASK-26` / `US-31`)**: **PASS**. `web/index.html` adds `viewport-fit=cover`, `theme-color: #0b0f19`, and `height: 100dvh` with `100vh` fallback. `lib/ui/common/responsive.dart` centralizes all breakpoints (`Mobile < 600`, `Compact < 768`, `ProfileModalDesktop >= 900`, `Desktop >= 1024`, `useTouchSheets < 1024`) via `MediaQuery.sizeOf(context)` without soft-keyboard rebuild churn. `DashboardScreen` wraps in `SafeArea`, scrolls `ActivityBanner` inside `SingleChildScrollView` on `< 1024 px` while preserving pinned desktop placement (`>= 1024 px`), and sizes Empty State touch targets to `>= 44 px`. `TopControlBar` adapts cleanly into 2 rows on `< 1024 px` with a dedicated wrapping status strip so long Italian badges (`"Rilevato Automaticamente"`, `"Selezionato Manualmente"`) never overflow at `375 px`.
- **Responsive `ProfileManagerModal` (`TASK-27` / `US-32`)**: **PASS**. Preserves exact `860×620` desktop Master-Detail `Dialog` on `>= 900 px` (`07-profile-manager-modal.png`) and adapts below `900 px` into a `SafeArea` + keyboard-safe (`AnimatedPadding` + `MediaQuery.removeViewInsets`) sheet with horizontal profile chips (`maxWidth: 210` + ellipsis), single `+ New Profile` / `+ Nuovo Profilo` CTA, responsive 2-col/1-col form grid, and wrapped live-apply action bar (`23-sprint6-mobile-edit-laps-and-profile-sheets.png`).
- **Unified Touch-First Scientific Bottom Sheets (`TASK-28` / `US-33`, Domain §9.3)**: **PASS**. `lib/ui/common/metric_tooltip.dart` unifies `MetricTooltip`, `ScientificHeaderTooltip`, and `ChartInfoTooltip` via `showScientificBottomSheet` (`<= 85%` height, `Close`/`Chiudi` button, swipe-down & scrim dismiss) reusing all 4 tooltip cards with `isBottomSheet: true` for 100% zero-truncation 3-zone + Calibration Drivers retention (`22-sprint6-mobile-portrait-tier4-frozen-and-sheet.png`). Registers only `onTap` on `< 1024 px` (zero scroll interception) while keeping desktop `OverlayPortal` + `IgnorePointer` (`US-13`) hover popovers clamped inside viewport width.
- **Responsive Trim & Lap Editor + `EditLapsSheet` (`TASK-29` / `US-34`)**: **PASS**. `ActivityTrimPanel` stacks headers (`< 768 px`), heuristic suggestion banners (`< 600 px`), and readout bars (`Core Block` over `50%/50%` Start/End on `< 600 px`). `LapEditorTrack` expands mobile touch lanes (`44 px` / `40 px`), `22 px` pin drag hit radius, tap/long-press bottom action sheets (preserving desktop right-click `showMenu`), and dynamic touch hint copy. `lib/ui/header/edit_laps_sheet.dart` provides full-run `Lap 1..K` phase chips, midpoint `Split` obeying the `50.0 m` (`>= 100.0 m`) guardrail, and `Merge ↓`, delegating 100% of mutations to `AppController` so all §8.1–8.3 invariants remain intact.
- **Responsive Tiers 1–3, Charts 1–7A & Chart 1 Y-Axis Fix (`TASK-30` / `US-35`, Domain §9.1–9.2)**: **PASS**. `SectionCard` wraps `trailing` into a clean sub-row on `< 768 px`; `HealthScorePanel` renders a 2×2 pillar grid on `< 520 px`; `KpiCardsGrid` renders a crisp 2-column mobile grid (`>= 340 px`) with subtle `ⓘ` cues (`20-sprint6-mobile-portrait-tier1-trim-coach.png`); `VirtualCoachPanel` wraps strength badges in `Flexible`. Chart 1 fixes §9.2 primary Y-axis label ordering across all 6 non-pace tracks, plots `gctBalance`'s dashed `50.0%` reference line on the shared expanded `[49.5, 50.5]` scale, externalizes the series legend above the canvas, adds non-hijacking `onTapDown`/`onHorizontalDrag*` scrubbing, and enforces `>= 36 px` mobile `L*` clearance. Shared `lib/ui/common/chart_layout.dart` + `adaptive_lap_labels.dart` drive Charts 3 & 4 two-tier adaptive horizontal scroll with zero right-edge $T_3$ bar clipping on 29-lap runs; Chart 6 rotates narrow pace labels `-40°` with swipe cue; Chart 7A renders §9.1.4 quadrant-aware outer vertex labels with zero overlap (`21-sprint6-mobile-portrait-charts-tier2-tier3.png`).
- **Tier 4 Frozen `SPLIT` Column & Verification Suite (`TASK-31` / `US-36`, Domain §9.4)**: **PASS**. `SplitsHeatmapTable` locks `headingRowHeight: 40.0` and `dataRowMin/MaxHeight: 52.0` across a frozen `128 px` `SPLIT` column (`tier4_frozen_split_column`) and horizontally scrollable Columns 2–18 (`tier4_metrics_scroll_view`) with properly disposed `ScrollController` and visible `Scrollbar`. Pure domain/data layers (`lib/domain/`, `lib/data/`) remain 100% Flutter-free.
- **Round 1 → Round 2 Visual Polish Verified**: All unsupported Unicode `→`, `↓`, and `⚙️` glyphs replaced with crisp Material vector icons (`Icons.arrow_forward`, `Icons.arrow_downward`, `Icons.tune` — zero tofu boxes across all 24 PNGs); PNG `20` reordered to showcase `2×2 Pillars`, `2-col KPI Grid`, and `Virtual Coach` together; duplicate `+ + Nuovo Profilo` fixed; Chart 6 horizontal swipe cue added.

### 2. Quality Gate Summary (`TASK-26`–`TASK-31`)
- **Static Analysis (`./scripts/analyze.sh` in Docker)**: `0 errors, 0 warnings`.
- **Automated Test Suite (`./scripts/test.sh` in Docker)**: `121 / 121` tests passing (`100%` pass rate — all `104` Sprint 1–5 tests preserved + `17` new Sprint 6 unit, counter, and 4-viewport zero-overflow/interaction tests across `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`).
- **Diagnostic & Visual Evidence (`./scripts/generate-reports.sh` in Docker)**: `diagnostic-report.json`, `diagnostic-report.md`, and all `24 / 24` Golden PNG screenshots (`01` through `24`) regenerated and visually verified (`01` & `07` desktop parity intact; `19`–`24` mobile/tablet/landscape crisp and overflow-free).
- **Backlog Status**: `TASK-26`, `TASK-27`, `TASK-28`, `TASK-29`, `TASK-30`, and `TASK-31` are `DONE`.


---

## `CREV-07` — Sprint 7 (`RunAnalyzer v1.6` Lap & Phase Filter Editor & Non-Contiguous Biomechanics — Round 1)
- **Date**: 2026-12-08
- **Reviewer**: `tech-lead`
- **Scope**: `TASK-32` through `TASK-37` (`US-37`–`US-42`)
- **Verdict**: `CHANGES_REQUESTED`

### Findings
- **Architecture, Domain Math, Clean Code & Tests (`138 / 138` passing, `0` analyzer warnings)**: **PASS**. Pure-Dart `lib/domain/` isolation (`0` Flutter imports); legacy `ActivityTrimRange` / `TrimDetectorService` / `ActivityTrimPanel` / `RangeSlider` / `Partial` slicing cleanly deleted; canonical `PhaseFilterGroup` & `LapFilterState.isIncluded` single source of truth; `O(N + K)` half-open ownership and `segmentId`-clamped elevation, rolling smoothing, `NGP`, and `CV_v`; full-session `hasInterleavedRestInFullSession` + Rule `1B` classification; lap-filter-native $G_{\text{eff}}$ and `Work-Bout Pa:Hr`; concatenated `T1`/`T3` `BFDI` (`>= 90` active samples & `>= 300 m`); 2-lane dimmed/hatched `LapEditorTrack`; Chart 1/3/4/5 hard breaks and `║` discontinuity dividers; Tier 4 frozen `SPLIT` column with raw spans; and all 6 Sprint 7 diagnostic scenarios matching Domain §10.8.2 targets.
- **Visual & Localization Defects Requiring Quick Fix Before Domain Review**:
  1. Replace unsupported Unicode `⋯` (`U+22EF`, rendering as `▯` tofu boxes in Golden PNGs `27` & `29`) in `lib/ui/tier4_splits/splits_heatmap_table.dart:461` with standard Roboto glyphs (`•••` or `—`), and add proper EN/IT singular/plural grammar to `AppStrings.tableSkippedLapsDivider` (`lib/l10n/app_strings.dart:402-406`).
  2. Fix hardcoded English `'laps'` and singular `'1 laps'` in `ActivityPhaseFilterPanel` summary tiles (`lib/ui/header/activity_phase_filter_panel.dart:648,659`, visible in PNGs `28` & `29`) with localized EN/IT singular/plural nouns.
  3. Fix Italian axis names accidentally left in the English `ChartReadingGuideBuilder` `chart7a_radar` guide (`lib/domain/services/chart_reading_guide_builder.dart:217`).
  4. *(Optional Polish)* Pass precomputed record owners into `computePhaseSummaries` inside `ActivityPhaseFilterService.sliceActivity` (`lib/domain/services/activity_phase_filter_service.dart:480-495`) for single-pass `O(N + K)` execution, and remove legacy `showGarminLapsInTable`/`toggleLapTable` in `lib/state/app_controller.dart` if unreferenced by tests.


---

## `CREV-07` — Sprint 7 (`RunAnalyzer v1.6` Lap & Phase Filter Editor & Non-Contiguous Biomechanics — Round 2)
- **Date**: 2026-12-08
- **Reviewer**: `tech-lead`
- **Scope**: `TASK-32` through `TASK-37` (`US-37`–`US-42`)
- **Verdict**: `APPROVED` *(Round 1: `CHANGES_REQUESTED` → Round 2: `APPROVED`)*

### 1. Architectural, Clean Code & Visual Review Summary
- **Pure-Dart Phase-Filtering Models & Services (`TASK-32` / `US-37`, `US-38`, `US-40`, Domain §10.1–10.3)**: **PASS**. Zero Flutter/UI imports across `lib/domain/` and `lib/data/`. Legacy `activity_trim.dart`, `trim_detector_service.dart`, `activity_trim_panel.dart`, bottom `RangeSlider`, and `Partial` mid-lap slicing are completely removed. `PhaseFilterGroup`, `LapFilterState` (single source of truth via `isIncluded`), `PhaseGroupSummary`, `ExclusionDiscontinuity`, `ContiguousBlock`, and `FilteredActivitySlice` provide clean, immutable value models. `ActivityPhaseFilterService` implements $O(N + K)$ single-pass half-open sample ownership (`precomputedOwners`), `D1`/`D2`/`D3` default selection, tri-state `togglePhaseGroup`, per-lap `toggleLapOverride`, interactive phase-mutation coupling (`applyPhaseMutationCoupling`), `split`/`merge` override key shifting, and §10.8.1 guardrails. `LapEditorService.applyHeuristicPhaseLaps` cleanly reuses `HeuristicWarmupDetector` (§7.2 `GAP + HR` + Anti-Fatigue Guard) with `120.0 m` boundary snap tolerance, single-block consolidation, and `Unstructured` core preservation.
- **Discontinuity-Safe Analysis Engine, Split Calculator & `AppController` (`TASK-33` / `US-39`, `US-41`, Domain §10.4–10.6)**: **PASS**. `ActivityAnalyzer` clamps elevation gain/loss, 15 s / 30 s rolling averages, and 30 s `NGP` strictly within `segmentId` boundaries (zero cross-gap spikes), preserves lap-filter-native $G_{\text{eff}}$ (`0 s` when leading warm-up $\ge 180\text{ s}$ is excluded) and `Work-Bout Pa:Hr` (exposing `decouplingSteadySamples`), and maintains 100% baseline parity on unmodified unstructured runs (`24915433799.zip`: `29/29`, `28.90 km`, `84/100`). `RunTypeDetector` preserves full-session `hasInterleavedRestInFullSession` + `isNonContiguousActiveBouts` + Rule `1B` and clamps 30 s `CV_v` within contiguous blocks. `DurabilityEngine` computes `BFDI` along concatenated `filteredDistanceM` with `>= 90` active samples & `>= 300 m` guardrails. `SplitCalculator.computeIncludedLapSummaries` emits raw + concatenated spans with zero `Partial` badges and safe `_buildNonActiveLapSummary` fallback for standing laps. `AppController` cleanly wires all Sprint 7 reactive mutations, guardrail feedback surfacing, and removes legacy dead code (`showGarminLapsInTable` / `toggleLapTable`).
- **Lap & Phase Filter Editor UI & `EditLapsSheet` (`TASK-34` / `US-37`, `US-38`, `US-40`, `US-42`)**: **PASS**. `ActivityPhaseFilterPanel` replaces `ActivityTrimPanel` with Present-Only Phase Filter Chips (checked/mixed/unchecked + locked single-group state), contextual `Active Only` / `All Laps` pills, single-click `Create & Exclude Phase Laps` heuristic banner, and inline guardrail banner. `LapEditorTrack` renders a crisp 2-lane timeline (zero bottom trim sliders) with dimmed/diagonal-hatched excluded laps across both lanes and desktop right-click + mobile bottom-sheet `Exclude/Include Lap {N}` actions. `EditLapsSheet` adds per-lap `Switch.adaptive` (`minHeight: 44 px`), `Excluded` badge, and inline guardrail banner. `ActivityBanner` displays the live filter pill.
- **Non-Contiguous Charts 1, 3, 4, 5 & Tier 4 Table (`TASK-35` & `TASK-36` / `US-39`, `US-41`, `US-42`, Domain §10.7)**: **PASS**. Shared `lib/ui/common/discontinuity_painter.dart` powers crisp `║` double-line discontinuity dividers and diagonal hatching. Chart 1 (`SynchronizedExplorerChart`) implements Option A concatenated X-axis with hard `moveTo` path breaks across elevation, primary, and secondary traces, `║` vs single dividers, and Dual Analyzed+Raw crosshair readout (`Raw X.XX km` / `Grezzo X.XX km`). Charts 3 & 4 (`GaitDutyRibbonChart`, `GctAsymmetryChart`) render `║` dividers and dashed red ORI jump connectors with full-run `L*` numbering. Chart 5 (`AerobicDecouplingChart`) plots broken `EF_GAP` strokes, `║` bout dividers, `L*` tags, `< 1 min` guardrail notice, and `Warm-Up Gate: 0 min (Warm-Up Lap Excluded)`. Tier 4 (`SplitsHeatmapTable`) locks synchronized `40/52/28 px` row heights and fixed `1278 px` column widths across a frozen `SPLIT` column (raw spans, zero `Partial`) and slim skipped-lap separator rows. All `ⓘ How to Read` guides and KPI tooltips are updated in `EN` & `IT`.
- **Round 1 → Round 2 Visual & Localization Polish Verified**: Replaced unsupported `⋯` with Roboto-native `— ... —` in Tier 4 separator rows (zero tofu boxes across all 30 PNGs), fixed EN/IT singular/plural grammar in `tableSkippedLapsDivider` and `ActivityPhaseFilterPanel` summary tiles (`1 lap`, `4/10 lap`, `3 salti`, `— 1 lap escluso • 0.53 km saltato —`), fixed English `chart7a_radar` guide copy, and wired single-pass `precomputedOwners` in `sliceActivity`.

### 2. Quality Gate Summary (`TASK-32`–`TASK-37`)
- **Static Analysis (`./scripts/analyze.sh` in Docker)**: `0 errors, 0 warnings`.
- **Automated Test Suite (`./scripts/test.sh` in Docker)**: `138 / 138` tests passing (`100%` pass rate — full Sprint 1–6 regression + comprehensive Sprint 7 unit/counter tests and 4-viewport zero-overflow widget tests across `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`).
- **Diagnostic & Visual Evidence (`./scripts/generate-reports.sh` in Docker)**: Dual-fixture `diagnostic-report.json`, `diagnostic-report.md` (all 6 Sprint 7 quantitative scenarios verified against Domain §10.8.2), and all `30 / 30` Golden PNG screenshots (`01` through `30`) regenerated and visually verified (`25`–`30` crisp, overflow-free, and 100% localized).
- **Backlog Status**: `TASK-32`, `TASK-33`, `TASK-34`, `TASK-35`, `TASK-36`, and `TASK-37` are `DONE`.


### 3. Post-Domain-Review Addendum (`DREV-07-F1`) — `APPROVED`
- **Scope**: Unified run-wide `avgSpeed` / `avgGapSpeed` in `lib/domain/services/activity_analyzer.dart:351-380` with `SplitCalculator._aggregateChunk`'s `segmentId`-clamped `movingDistM / movingSec` + `mean(gradeCostFactor)` formula (fixing Garmin Track-Mode `enhanced_speed` vs. distance divergence from `4:19 /km` → `4:26 /km` on Scenario 1 and `4:25 /km` on Scenario 6 while preserving exact Long Run baseline parity `84/100`), fixed Italian `Metà` accents in `lib/ui/tier3_correlations/aerobic_decoupling_chart.dart:189,193`, and added Mean Value Theorem regression counter-test in `test/unit/phase_filter_test.dart:497-538`.
- **Re-Verified Docker Gates**: `./scripts/analyze.sh` (`0` issues), `./scripts/test.sh` (`139 / 139` passing), `./scripts/generate-reports.sh` (`30 / 30` Golden PNGs + diagnostic reports).


---

## `CREV-08` — Patch Release `v1.6.1` (`US-43`: Scroll Position Preservation & Elapsed-Time Lap Tooltips)
- **Date**: 2026-12-08
- **Reviewer**: `tech-lead`
- **Scope**: `v1.6.1` (`US-43`) — Dashboard scroll preservation, `CustomPainter`/hover reactivity audit, $O(\log N)$ distance-to-elapsed-time interpolation, and extended lap pin-drag & context-menu/touch-sheet elapsed-time tooltips
- **Verdict**: `APPROVED`

### 1. Code, Reactivity & Visual Verification
- **Scroll Preservation (`lib/ui/dashboard_screen.dart`)**: **PASS**. Removed the destructive `Scaffold` `ValueKey('dashboard-rev-...')` and anchored `SingleChildScrollView` with stable `ValueKey('dashboard_main_scroll_view')`, retaining scroll position across phase filter toggles, lap phase edits, pin drags, and EN/IT locale switches.
- **Reactivity & `shouldRepaint` Audit**: **PASS**. `SynchronizedExplorerChart.didUpdateWidget` safely resets out-of-range `hoveredSampleIndex` via post-frame callback; `_DecouplingPainter.shouldRepaint` checks `steadySamples` reference/length + `ef1`/`ef2`; all 9 dashboard `CustomPainter`s verified to repaint reactively without `Scaffold` teardown.
- **Pure-Dart Elapsed-Time Interpolation & UI Tooltips**: **PASS**. `LapEditorService.interpolateElapsedSecAtDistance` ($O(\log N)$ binary search + linear interpolation with flat-span `<= 1e-6` protection) and `formatClockDuration` (`MM:SS` / `H:MM:SS`) remain 100% Flutter-free and exposed cleanly via `PreparedRawActivity`. `LapEditorTrack` renders the extended pin-drag tooltip with clamped mobile/desktop width (`ConstrainedBox` + `TextOverflow.ellipsis`) and displays elapsed time in both desktop right-click and mobile touch-sheet `"Add Lap Marker Here"` actions (`EN` & `IT`). Visual check of `17-sprint5-context-menu-and-phase-trim.png` confirms crisp `Add Lap Marker Here (1.10 km • 06:03)` output.

### 2. Quality Gate Summary (`v1.6.1`)
- **Static Analysis (`./scripts/analyze.sh` in Docker)**: `0 errors, 0 warnings`.
- **Automated Test Suite (`./scripts/test.sh` in Docker)**: `143 / 143` tests passing (`100%` pass rate — includes new `US-43` interpolation/clock counter-tests, multi-mutation scroll-preservation & hover-safety widget test, and `375×812` mobile touch-sheet + pin-drag clamp test).
- **Diagnostic & Visual Evidence (`./scripts/generate-reports.sh` in Docker)**: `30 / 30` Golden PNGs regenerated cleanly.


---

## `CREV-09` — Sprint 8 (`v1.7 Evolution`: On-Demand Lap GPS Map & Elevation Inspector, `TASK-38`–`TASK-43`)
- **Date**: 2026-12-09
- **Reviewer**: `tech-lead`
- **Scope**: `US-44`–`US-49` (`TASK-38`–`TASK-43`) — Stage 1B GPS Hygiene (`SignalCleaner`), Pure-Dart `WebMercatorProjection` & `LapInspectorService`, Memoized `AppController` Inspector State, Purpose-Built Pure-Flutter `SlippyMapViewport` + `LapMapTileProviderScope` (`Dark Matter`/`OSM`/`Topo` + Offline Procedural Tiles), `LapElevationOverlayChart`, Tier 4 Clickable Rows, Responsive Desktop Drawer / Mobile Sheet (`US-43` scroll-safe), Dual-Fixture Diagnostic Audit & Golden PNGs `31`–`36`
- **Verdict**: `CHANGES_REQUESTED`

### 1. Strengths & Verified Passing Gates
- **Architecture & Zero Bloat (`pubspec.yaml`, `lib/domain/`)**: **PASS**. Zero new runtime dependencies; `0` Flutter imports in `lib/domain/`; `WebMercatorProjection` + `SlippyMapViewport` implement clean fractional zoom and `maxNativeZoom = 17` over-zoom scaling for `OpenTopoMap` (`z = 17` scaled smoothly up to `z = 19`).
- **Stage 1B GPS Hygiene & Geospatial Fidelity**: **PASS**. Null-Island `(0, 0)`, non-finite/out-of-bounds, start cold-lock glitches, and `500 m / 1 s` teleport spikes are rejected cleanly; tunnel/pause re-anchors emit `isGpsTrackBreak = true`; $\le 3\text{ s}$ micro-gaps interpolate cleanly; outdoor vs. indoor detection (`hasValidGpsTrack`) passes all real & synthetic counter-tests; `±0.01` `SplitSummary` mathematical identity holds across all `29 + 10` laps while preserving exact Sprint 1–7 baseline scores (`84 / 100` & `71 / 100`).
- **Reactivity, Performance & `US-43` Scroll Preservation**: **PASS**. Opening/stepping/closing the Inspector never increments `analysisRevision` and preserves exact `dashboard_main_scroll_view` scroll offset; live scrubbing is isolated to a local `ValueNotifier<double?>` with `RepaintBoundary`-wrapped chart and beacon `CustomPainter`s.
- **Docker Verification & Visual Evidence (`31`–`36`)**: `./scripts/analyze.sh` (`0` issues), `./scripts/test.sh` (`159 / 159` passing across 4 viewports in `EN` & `IT` with zero network I/O), and `./scripts/generate-reports.sh` (`36 / 36` Golden PNGs) all execute cleanly inside Docker.

### 2. Actionable Items Required Before Approval
1. **Claim Modifier-Gated Wheel Zoom (`lib/ui/tier4_splits/lap_inspector/slippy_map_viewport.dart:236-280`)**: Inside `if (isModifierHeld)` (`Ctrl`/`Cmd` + wheel), register the zoom handler with `GestureBinding.instance.pointerSignalResolver.register(event, ...)` so modifier-zooming over the map does not simultaneously scroll the parent drawer (keep `!isModifierHeld` returning early with zero registration to preserve `US-13` raw-scroll safety). Also guard `math.max(0.01, details.scale)` on line `195`.
2. **Fix Masked Secondary Overlay Dashed Swatch (`lib/ui/tier4_splits/lap_elevation_overlay_chart.dart:234-255`)**: Remove the solid bottom `BoxDecoration` border that currently paints over the 2-dash `Row` (visible in Golden PNGs `31`, `34`, `35`, `36`), rendering a crisp dashed `- -` indicator matching the dashed secondary curve.
3. **Localize `'Pace / GAP'` and `'HR'` Readout Tokens (`lib/ui/tier4_splits/lap_elevation_overlay_chart.dart:361-375`)**: Replace hardcoded `'Pace / GAP'` and `'HR'` in `_buildOverlayReadoutToken` with localized `AppStrings` labels so Italian (`IT`) scrub readouts display `Passo / GAP` (or `Passo e GAP`) and `FC` cleanly (caught in Golden PNG `34`).
4. **Remove `dynamic` Parameter in Domain Service (`lib/domain/services/lap_inspector_service.dart:911`)**: Strongly type `_buildRoutePolylines`'s `filterState` parameter as `LapFilterState` instead of `dynamic`.


### 3. Round 2 Re-Verification & Final Verdict (`2026-12-09`)
- **Fix 1 — Modifier-Gated Wheel Zoom (`slippy_map_viewport.dart`, `lap_inspector_widget_test.dart`)**: **VERIFIED**. `GestureBinding.instance.pointerSignalResolver.register` cleanly claims `Ctrl`/`Cmd` + wheel zoom without scrolling the parent drawer (`!mounted` guarded; `math.max(0.01, details.scale)` pinch guard), while raw wheel/trackpad scrolling remains unclaimed (`US-13`). Verified by dual raw-scroll + `Ctrl+wheel` counter-test.
- **Fix 2 — Secondary Overlay Dashed Chip Indicator (`lap_elevation_overlay_chart.dart`)**: **VERIFIED**. Removed the solid bottom border; Golden PNGs `31`, `34`, `35`, and `36` confirm a crisp dashed `- -` indicator matching the dashed secondary trace.
- **Fix 3 — Localized Readout Tokens (`app_strings.dart`, `lap_elevation_overlay_chart.dart`)**: **VERIFIED**. Added `lapInspectorReadoutPaceGap` (`Pace / GAP` / `Passo / GAP`) and `lapInspectorReadoutHr` (`HR` / `FC`); refreshed Golden PNG `34` confirms 100% authentic Italian live scrub readout.
- **Fix 4 — Strict Typing in Domain Service (`lap_inspector_service.dart`)**: **VERIFIED**. Replaced `dynamic` with `LapFilterState`.
- **Docker Quality Gates**: `./scripts/analyze.sh` (`0` errors, `0` warnings), `./scripts/test.sh` (`159 / 159` passing), `./scripts/generate-reports.sh` (`36 / 36` Golden PNGs + updated `diagnostic-report.{json,md}`).
- **Final Verdict (`CREV-09`)**: **`APPROVED`** — Ready for Pre-Demo Domain Validation (`DREV-08`).

---

## `CREV-10` — Sprint 9 (`v1.8 Evolution`: Automatic Hardware & Sensor Placement Detection + TCX / Degraded-Telemetry Support, `TASK-44`–`TASK-50`)
- **Date**: 2026-12-10
- **Reviewer**: `tech-lead`
- **Scope**: `US-51`–`US-56` (`TASK-44`–`TASK-50`) — Offline FIT Hardware Registry (`mesg 0`/`23`/`147`/`206`/`207` extraction & peripheral filtering), Deterministic Gate 0 + 5-Level Sensor Placement Auto-Inference, Athlete-Only `RunnerProfile` & `ProfileManagerModal`, Zero-Dependency Pure-Dart `TcxParser` + 5-Point Speed Hygiene + Adaptive Stage 2 Active Gate, Weight-Renormalized Nullable 4-Pillar Health Scoring, Scoped `VirtualCoach`, `HardwareDetailsSheet`, Dismissible `PlacementWarningBanner`, Degraded-Telemetry Tiers 1–4 UX (`TelemetryUnavailableCard`, `TCX Laps`), Tri-Fixture Diagnostic Audit & Golden PNGs `37`–`42`
- **Verdict**: `APPROVED`

### 1. Architectural, Clean Code & Visual Review Summary
- **Zero-Dependency Stack & Strict Layer Purity (`pubspec.yaml`, `lib/domain/`)**: **PASS**. `pubspec.yaml` preserves strictly `flutter` and `archive: ^3.6.1` (zero external XML or hardware dependencies) while bundling `test/fixtures/25136401457.zip` cleanly for the 3rd Empty State sample button. All domain models and services (`detected_hardware.dart`, `fit_device_registry.dart`, `hardware_detection_service.dart`, `runner_profile.dart`, `coaching_insight.dart`, `analyzed_activity.dart`, `threshold_evaluator.dart`, `signal_cleaner.dart`, `diagnostic_exporter.dart`) maintain `0` `package:flutter/` and `0` `lib/data/` imports per `lib/AGENTS.md`.
- **FIT Metadata Extraction, Offline Registry & Placement Inference (`TASK-44`, `US-51`, `US-52`)**: **PASS**. `ActivityIngestor` cleanly fixes `device_type` (`f[1]`) vs. `source_type` (`f[25]`), decodes `mesg 0` (`file_id`), multi-snapshot `mesg 23` (`device_info` merging firmware, battery %, battery status, ANT+/BLE protocol), audio-filtered `mesg 147` (`f[52]==22 || f[73]==4` plus audio keyword blocklist), and `mesg 206`/`207` (Stryd developer-field detection), completely removing the legacy hardcoded `'Garmin Epix 2 Pro'` fallback. `HardwareDetectionService` accurately resolves `24915433799.zip` (`Garmin Epix Pro (Gen 2) 47mm` `4313` + `HRM 200` `BLE 50%` + `RD Pod` `ANT+` $\to$ `tier1PelvicCoM` `verified`) and `25271317917.zip` (**`Garmin fēnix 8 AMOLED (47/51mm)`** `4536` + `HRM 200` + `RD Pod` $\to$ `tier1PelvicCoM` `verified`, with **`OpenRun by Shokz` 100% excluded**), and passes every Gate 0 + 5-level placement counter-test (including `fēnix 8 + HRM 200` without RD Pod $\to$ `tier4WristOnly` `verified`, `HRM-Pro Plus` $\to$ `tier2ThoracicStrap` `verified`, `Stryd` $\to$ `tier3Footpod` `isStrydPower=true`, and stripped `device_info` + RD $\to$ `tier4WristOnly` `assumedUnknownFallback` warning).
- **Athlete-Only `RunnerProfile` & `ProfileManagerModal` (`TASK-45`, `US-53`)**: **PASS**. Static hardware and `sensorTier` fields are completely removed from `RunnerProfile`, `toJson`, and `ProfileManagerModal` (zero `DropdownButton<SensorPlacementTier>` remaining). Default profile renamed cleanly to `'Default Runner'` with identical reference physiology (`91.0 kg`, `172 cm`, `L0 = 80.0 cm`, `40/165/180 bpm`, `LT 4:35 /km`). `RunnerProfile.fromJson` silently ignores legacy persisted hardware keys, and `Import from Loaded FIT` is strictly gated to `ActivitySourceFormat.fit`.
- **Zero-Dependency `TcxParser`, 5-Point Speed Hygiene & Adaptive Active Gate (`TASK-46`, `US-54`)**: **PASS**. `lib/data/tcx/tcx_parser.dart` implements a fast, pure-Dart tag scanner with UTF-8 BOM stripping, XML entity unescaping, `<Creator>` / `<Author>` extraction, `<Lap>` intensity mapping, `normalizeTcxCadence` single-leg doubling, Haversine cumulative distance fallback, and 5-point centered finite-difference speed with `> 12.0 m/s` spike masking and `> 3.0 s` pause-boundary zeroing. `SignalCleaner` Stage 2 enforces the telemetry-adaptive active gate (`cadenceOk = spm == null || spm >= 135.0`) without altering full-cadence `.fit` cleaning. `WebFilePickerAdapter` accepts `.fit,.tcx,.zip`. `25136401457.zip` ingests cleanly with `RunnerUp Pixel 11 Pro with barometer`, `27` laps, `10.08 km`, `hasValidGpsTrack == true` (`3162/3162` valid GPS points), and `0.0000 m / 0.0000%` Sprint 8 Inspector-vs-SplitSummary identity across all 27 laps.
- **Weight-Renormalized Nullable Scoring, Scoped Coach & Degraded-Telemetry UI (`TASK-47`–`TASK-49`, `US-55`)**: **PASS**. `ThresholdEvaluator` eliminates `null -> 80.0` and `bLPct == null -> 0.0` placeholders in favor of strict available-weight renormalization with `PillarScoreDetail` scope metadata, preserving bit-for-bit Sprint 1–8 scores (`84/100` on `24915433799.zip`, `71/100` on `25271317917.zip`) while scoring `25136401457.zip` truthfully (`83/100`, `2/4` pillars: `Spring == null`, `Symmetry == null`, `Economy == 81%` `Cadence Only`, `Durability == 85%` `Cardio Pa:Hr Only`). `PaceBucketSummary` emits `null` rather than `0.0` for missing RD fields. `VirtualCoach` scopes Rule 1 copy cleanly when `ori == null`, awards `Optimal Cadence Economy` in No-RD mode, and displays `coach_partial_scope_note`. `ActivityBanner`, `HardwareDetailsSheet` (preserving `US-43` scroll offset), dismissible amber `PlacementWarningBanner`, `TelemetryUnavailableCard` (Charts 2/3/4/7A), disabled unavailable Chart 1 tracks, neutral muted `N/A` KPI cards (fixing legacy KPI 4.4 `0.00%` placeholder), muted `—` Tier 4 cells, and `TCX Laps (27)` labels all operate cleanly with zero overflow across 4 viewports in `EN` and `IT`.
- **Golden Visual Evidence Audit (`37`–`42`)**: **PASS**. All 6 Sprint 9 Golden PNGs (`37-sprint9-fenix8-autodetect-and-hardware-popover.png` through `42-sprint9-mobile-portrait-hardware-and-tcx.png`) verified visually: crisp typography, high dark-lab contrast, zero clipping or overflow, accurate Italian (`IT`) translations, truthful `Garmin fēnix 8 AMOLED (47/51mm)` identification, clear amber fallback warning, and clean TCX degraded-telemetry + Sprint 8 GPS track loop rendering. *(Non-blocking polish note: desktop `KpiCardsGrid` `_unavailableChip` intentionally ellipses `"Requires Running Dyn..."` at `120 px` to protect long KPI titles like `Peak Ground Reaction Force (F_max)`, while full text is shown in Health Gauges, `TelemetryUnavailableCard`, and metric tooltips.)*

### 2. Quality Gate Summary (`TASK-44`–`TASK-50`)
- **Static Analysis (`./scripts/analyze.sh` in Docker)**: `0 errors, 0 warnings`.
- **Automated Test Suite (`./scripts/test.sh` in Docker)**: `181 / 181` tests passing (`100%` pass rate — full Sprint 1–8 regression + `test/unit/hardware_and_tcx_test.dart` + 4-viewport `EN`/`IT` `test/widget/hardware_and_tcx_widget_test.dart` across `375×812`, `812×375`, `768×1024`, `1440×900` with zero network I/O).
- **Diagnostic & Visual Evidence (`./scripts/generate-reports.sh` in Docker)**: Tri-fixture `diagnostic-report.json` & `diagnostic-report.md` (Section 10 auditing all 3 real fixtures + 5 synthetic placement/active-gate counter-tests) and all `42 / 42` Golden PNGs (`01`–`42`) regenerated cleanly inside Docker.
- **Backlog Status**: `TASK-44`, `TASK-45`, `TASK-46`, `TASK-47`, `TASK-48`, `TASK-49`, and `TASK-50` are `DONE`.
- **Final Verdict (`CREV-10`)**: **`APPROVED`** — Ready for Pre-Demo Domain Validation (`DREV-09`).

---

## `CREV-11` — Sprint 10 (`RunAnalyzer v1.9` — Dedicated Lap, Phase & Map Editor Modal + Compact Dashboard Summary, `TASK-51` – `TASK-57`)

- **Reviewer**: `tech-lead`
- **Date**: 2026-12-11
- **Scope**: `TASK-51` (`LapEditorService` inverse lookup, stopped-plateau escape, local single-lap shift, parsers & `LapEditorMapService`), `TASK-52` (`AppController.applyLapEditorDraft`, Sprint 10 `EN`/`IT` localization & compact `ActivityLapSummaryBar`), `TASK-53` (`LapEditorDraftController` & responsive `LapPhaseMapEditorModal`, retiring `EditLapsSheet`), `TASK-54` (shared `SlippyTileCanvas` + `MapRoutePainting` & `FullRunEditorMapView`), `TASK-55` (callback-driven `LapEditorTrack` adjacent-lap tooltip + hover telemetry strip & `LapPrecisionListPane`), `TASK-56` (legacy widget test migration + Sprint 10 unit/counter & 4-viewport widget suite), `TASK-57` (tri-fixture invariance diagnostic audit & Golden PNGs `43`–`48`).
- **Docker Verification**:
  - `./scripts/analyze.sh`: **`0` errors, `0` warnings**.
  - `./scripts/test.sh`: **`204 / 204` passing tests** (100% offline inside Docker; includes `test/unit/lap_precision_editor_test.dart`, `test/widget/lap_editor_modal_widget_test.dart` across `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`, and migrated legacy widget suites).
  - `./scripts/generate-reports.sh`: updated `diagnostic-report.{json,md}` and emitted all **`48 / 48` Golden PNGs (`01`–`48`)** cleanly inside Docker.

### Architectural & Clean Code Inspection

1. **Zero New Dependencies & Strict Domain Purity (`PASS`)**:
   - `pubspec.yaml` remains strictly `flutter` + `archive: ^3.6.1`.
   - Zero `package:flutter` imports in `lib/domain/` (`lap_editor_service.dart`, `heuristic_phase_detection.dart`, `lap_editor_map_data.dart`, `lap_editor_map_service.dart`).
   - Zero modifications to Sprint 1–9 biomechanical, physiological, threshold, or scoring engines (`24915433799.zip` `84/100`, `25271317917.zip` `71/100`, `25136401457.zip` `2/4` pillars `83/100` bit-for-bit invariant).
2. **Precision Boundary Engine & Stopped-Plateau Escape (`PASS`)**:
   - `LapEditorService.interpolateDistanceAtElapsedSec` implements clean `O(log M)` binary search with NaN/boundary clamps and duplicate-timestamp safety.
   - `resolveDurationStepBoundaryM` handles direct entry vs. signed stepper escape cleanly; `setLapDistanceM` and `setLapDurationSec` delegate to `moveMarkerTo` so the `50.0 m` guardrail, Case A/B locality, and exact distance conservation live in a single canonical path.
   - `parseDurationSec` and `parseDistanceKmToMeters` enforce strict regex/range validation and return `null` on malformed input for clean UI revert.
3. **Atomic Draft Isolation & 60 FPS Beacon Decoupling (`PASS`)**:
   - `AppController.applyLapEditorDraft` validates §10.8.1 guardrails first and commits `_editableLaps`, `_lapSource`, `_filterState`, and `_mapTileStyle` in a single `_runAnalyzePrepared()` + `notifyListeners()` pass.
   - `LapEditorDraftController` isolates all in-modal mutations cleanly (`0` dashboard recalculations while open; `Cancel` discards without touching `AppController`), memoizes `phaseSummaries` and `LapEditorMapSnapshot` only on structural/filter mutations, and exposes `ValueNotifier<double?> cursorDistanceM` for zero-rebuild 60 FPS beacon & telemetry-strip updates.
4. **DRY Shared Slippy Map & Responsive UI Craft (`PASS`)**:
   - Extracting `lib/ui/common/slippy_tile_canvas.dart` and `lib/ui/common/map_route_painting.dart` eliminates duplication between Sprint 8's `SlippyMapViewport` and Sprint 10's `FullRunEditorMapView` while preserving `US-13` scroll-safety, HiDPI `selectTileZoom`, Topo over-zoom, `RepaintBoundary` layer isolation, and `LapMapTileProviderScope` offline test tile injection.
   - `ActivityLapSummaryBar` replaces `ActivityPhaseFilterPanel` cleanly as a non-expandable summary bar with a slim `12 px` hatched phase strip, quick presets, integrated heuristic banner, and `Edit Laps & Map` CTA.
   - Legacy `lib/ui/header/activity_phase_filter_panel.dart` and `lib/ui/header/edit_laps_sheet.dart` are cleanly retired with zero dead references.
5. **Visual Evidence Inspection (`43`–`48`, `PASS`)**:
   - Visually inspected all 6 Sprint 10 Golden PNGs (`43`–`48`): crisp typography, dark-lab hierarchy, clear adjacent-lap pin-drag tooltip (`L2: 07:32 • 1.41 km | L3: 03:14 • 0.59 km` + `@ 2.41 km (13:05)`), synchronized glowing GPS beacon & boundary markers, clean `"Indoor / No GPS Track"` fallback, complete `IT` localization, and zero-overflow `390×844` mobile portrait ergonomics.

### Final Verdict (`CREV-11`)
- **Final Verdict (`CREV-11`)**: **`APPROVED`** — Ready for Pre-Demo Domain Validation (`DREV-10`).

---

## `CREV-12` — Sprint 11 (`RunAnalyzer v1.10`: Elevation-First Lap Editor Timeline, Sticky Tier 4 Header, Unified Scroll-Safe Chart Zoom & Separated Pace/GAP Lap Inspector Overlays)

- **Reviewer**: `tech-lead`
- **Date**: 2026-12-14
- **Tasks Reviewed**: `TASK-58`, `TASK-59`, `TASK-60`, `TASK-61`, `TASK-62`, `TASK-63` (`US-63`–`US-66`)
- **Docker Verification**:
  - `./scripts/analyze.sh`: `0` errors, `0` warnings.
  - `./scripts/test.sh`: `223 / 223` tests passing (including `sprint11_ergonomics_test.dart`, `sprint11_ergonomics_widget_test.dart` 4-viewport `EN`/`IT` sweep, and migrated Sprint 8–10 tests; zero external network calls).
  - `./scripts/generate-reports.sh`: Updated `diagnostic-report.{json,md}` (confirming bit-for-bit Sprint 1–10 tri-fixture invariance: `84/100`, `71/100`, `83/100`) and emitted `54 / 54` Golden PNGs (`01`–`54`, including Sprint 11 `49`–`54`).

### Detailed Inspection Findings

1. **Zero Dependencies & Pure-Dart Domain Isolation (`pubspec.yaml`, `lib/domain/`)**:
   - `pubspec.yaml` remains strictly `flutter` + `archive` (`0` new packages).
   - `lib/domain/models/chart_zoom_viewport.dart` and `lib/domain/models/lap_track_telemetry.dart` contain `0` Flutter imports (guarded by an automated unit test in `test/unit/sprint11_ergonomics_test.dart`).
2. **Shared Zoom/Viewport Engine (`chart_zoom_viewport.dart`, `chart_zoom_controls.dart`)**:
   - `ChartZoomViewport1D` & `ChartZoomViewport2D` implement clean, immutable, cursor-anchored focal zoom (`1.0×`–`10.0×`), `< 1.02` snap-reset on zoom-out (while allowing micro zoom-in from `1.0×`), uniform 2D scaling (`z_x == z_y`), and strictly clamped pan bounds.
   - `handleChartZoomPointerSignal` checks `HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed` and returns `false` without registering on `pointerSignalResolver` when unmodified — guaranteeing `US-13` scroll-safety across all 6 zoomable surfaces.
   - `ChartZoomViewportBar` permanently reserves `4.0 px` (zero layout flicker), and dedicated single-pointer vs. multi-finger pinch recognizers prevent gesture-arena conflicts.
3. **Elevation-First `LapEditorTrack` (`lap_track_telemetry.dart`, `lap_editor_track.dart`, `lap_editor_map_service.dart`)**:
   - `LapTrackStreamAvailability.fromPrepared` inspects `rawActivity.records` for true altitude presence (avoiding `SignalCleaner`'s `0.0` fallback trap), defaulting outdoor runs to `Elevation ON / Pace OFF / HR OFF` and indoor runs to `Elevation disabled` + `Pace`/`HR` auto-fallback.
   - `LapTrackGlobalSeries` caches downsampled (`<= 800` pts) smoothed streams once per `PreparedRawActivity` with global zoom-invariant bounds (`12.0 m` elevation floor, `30 s/km` inverted Pace floor, `10 bpm` HR floor).
   - Live hover telemetry strip displays `Altitude (m)` and Stage 3 smoothed `Grade (%)` cleanly with fixed min-height, and wheel zoom enforces the unified `Ctrl`/`Cmd` modifier contract.
4. **Sticky 18-Column TIER 4 Header (`dashboard_screen.dart`, `splits_heatmap_table.dart`)**:
   - `DashboardScreen` mounts `SliverSplitsHeatmapTable` inside `CustomScrollView(key: ValueKey('dashboard_main_scroll_view'))` using `SliverMainAxisGroup` + `SliverPersistentHeader(pinned: true)` (`tier4_sticky_header_row`).
   - `_SplitsHeatmapTableMixin` shares 100% of row/cell/heatmap logic cleanly between `SliverSplitsHeatmapTable` and standalone `SplitsHeatmapTable` (zero duplication, 100% backward compatibility for isolated widget tests).
   - Guarded bidirectional `_headerHorizontalController` ↔ `_bodyHorizontalController` sync + post-frame alignment check guarantees `0.0 px` horizontal drift with zero external packages; `ScientificHeaderTooltip` overlays render above all slivers without z-index clipping or scroll trapping.
5. **Tier 2 & Tier 3 Chart Zoom Integration (`US-65`)**:
   - Chart 1 (`SynchronizedExplorerChart`), Chart 2 (`StiffnessScatterChart` — uniform 2D X+Y with dynamic visible X/Y ticks and clipped $T_1 \rightarrow T_3$ centroids/vector), Charts 3 & 4 (`GaitDutyRibbonChart`, `GctAsymmetryChart` — preserving mobile horizontal scroll at `1.0×` and `50.0%` reference line), and Chart 5 (`AerobicDecouplingChart` — preserving exact session-level H1/H2 & OLS regression without recomputation, cleanly clipped) all integrate the shared zoom engine cleanly.
   - Charts 6 (`PaceBucketProfileChart`) and 7A (`FatigueDriftRadarChart`) remain strictly non-zoomable.
6. **Separated `Pace` & `GAP` Lap Inspector Overlays (`US-66`)**:
   - Composite `LapOverlayMetric.paceGap` cleanly replaced with independent `LapOverlayMetric.pace` and `LapOverlayMetric.gap` across domain, state, l10n, UI, and tests.
   - `LapInspectorService.computeUnifiedPaceGapStats` enforces a single unified inverted Right Y-Axis (`minSpan >= 30.0 s/km`) whenever `{pace, gap}` are both active, solid `#22D3EE` when `gap` is sole overlay, Max-2 FIFO replacement, default `[pace, gap]` outdoor, and `[pace]` + disabled `GAP` (`Requires Elevation Data`) indoor.

- **Final Verdict (`CREV-12`)**: **`APPROVED`** — Ready for Pre-Demo Domain Validation (`DREV-11`).


---

## `CREV-13` — Sprint 12 (`RunAnalyzer v1.11`): Tier 2 Chart 1 Free Individual Track Selection, Max-2 FIFO & Smart Dual-Axis (`TASK-64` – `TASK-67`)

- **Reviewer**: `tech-lead`
- **Date**: 2026-12-15
- **Linked Tasks**: `TASK-64`, `TASK-65`, `TASK-66`, `TASK-67` (`US-67` – `US-69`)
- **Docker Verification**:
  - `./scripts/analyze.sh`: **`0` errors, `0` warnings**
  - `./scripts/test.sh`: **`237 / 237` passing tests** (`118` unit + `60` widget + `1` report + `58` golden)
  - `./scripts/generate-reports.sh`: Updated `diagnostic-report.{json,md}` confirming exact Sprint 1–11 tri-fixture invariance (`24915433799.zip` `84/100`, `25271317917.zip` `71/100`, `25136401457.zip` `83/100` `2/4 Pillars`) and emitted all **`58 / 58` Golden PNGs** (`55`–`58` newly added and visually audited).
- **Verdict**: **`APPROVED`**

### Detailed Inspection Findings

1. **Pure-Dart Domain Engine (`lib/domain/models/explorer_metric.dart`, `lib/domain/services/explorer_track_service.dart`)**:
   - **Layer Purity**: Strictly `0` Flutter imports; `pubspec.yaml` remains untouched (`flutter` + `archive: ^3.6.1`).
   - **14-Track Catalog & Block-Clamped Smoother**: All 14 `ExplorerMetric` tracks are ordered canonically (`pace` → `gctBalance`) with exact `unit`, `isInvertedAxis`, `requiresElevation`, and `minAxisSpan` guards. `_applyBlockClampedRollingMean15s` strictly isolates contiguous `segmentId` blocks (zero smoothing leakage across excluded-lap discontinuities).
   - **Sensor Availability & Indoor Detection**: `hasValidElevationStream` accurately detects both `null` and zero-filled indoor altitudes, disabling `gap` and `grade` (`missingElevation: true`) and falling back cleanly to `[pace]` → `[heartRate]`.
   - **Max-2 FIFO & Smart Axis Framing**: `toggleTrackFifo`, `defaultTracksFor`, `reconcileSelection` (preserving intentional `0`-track empty states while pruning lost tracks), unified `{pace, gap}` union bounds in both `[pace, gap]` and `[gap, pace]` order (`minSpan >= 30.0 s/km`, `rightAxisBounds == null`), `gctBalance` `[49.5, 50.5]` clamping (`showSymmetryRef50: true`), `grade` `showZeroRef = (min < 0 && max > 0)`, and the `12.0 m` elevation backdrop floor are mathematically exact.

2. **Tier 2 Chart 1 UI Refactor (`lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`)**:
   - **Clean Retirement & Zero Preset Clutter**: `ExplorerTrackType` and the legacy `DropdownButton` are completely removed; all 14 individual toggle chips (`chart1_track_chip_*`) + `Max 2 tracks` badge (`chart1_max_two_hint`) render with strictly NO preset bar.
   - **Performance & Lifecycle Hygiene**: `ExplorerRenderPlan` is cached in state and rebuilt only on `activity`, `_activeTracks`, or `useSmoothedStream` changes (zero rolling-mean allocations inside `paint()`). New-file load vs. phase-filter/lap-edit continuity is cleanly distinguished via `!identical(widget.activity.rawActivity, oldWidget.activity.rawActivity)`.
   - **Visual Craft & Guardrails**: Pure-Flutter `_appendDashedPolyline` renders crisp `[5.0, 3.0]` dashed secondary strokes; `_paintAxisHeader` draws a crisp vector up-arrow for `min/km ↑ faster` / `↑ faster` avoiding missing-glyph boxes; dynamic `leftGuardX`/`rightGuardX` prevent `L*` lap labels from colliding with axis headers; `50.0%` and `0%` reference lines anchor cleanly to their track's axis side; `0`-track empty state shows the passive Elevation backdrop + `IgnorePointer` hint (`chart1_empty_tracks_hint`); Distance/Time, Raw/Smoothed, `1.0×`–`10.0×` `Ctrl`/`Cmd` + wheel zoom, and `║` discontinuity dividers remain 100% intact.

3. **Bilingual Parity & Reading Guide (`lib/l10n/app_strings.dart`, `lib/domain/services/chart_reading_guide_builder.dart`)**:
   - All 19 Sprint 12 keys (`PRD §16.4`) and `explorerTrackLabel(ExplorerMetric)` are implemented in both `EN` and `IT`.
   - Chart 1's Reading Guide accurately reflects Domain Guidelines §15.4.2 in both `EN` and `IT`.

4. **Test Coverage & Golden Evidence (`test/unit/sprint12_explorer_tracks_test.dart`, `test/widget/sprint12_explorer_tracks_widget_test.dart`, PNGs `55`–`58`)**:
   - Comprehensive unit & counter-tests verify every pure-Dart invariant (`segmentId` isolation, speed/grade clamping, indoor null & zero-filled altitude, FIFO eviction, reversed `[gap, pace]` unification, `50.0%`/`0%`/`12.0 m` guards).
   - 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`) `EN`/`IT` widget tests confirm zero `RenderFlex` overflows, zero preset widgets, disabled TCX chips, `0`-track hint, phase-filter continuity, and `Ctrl`/`Cmd`-only scroll-safe wheel zoom.
   - Visual inspection of Golden PNGs `55`–`58` confirms crisp dark-lab rendering across desktop unified `Pace + GAP`, cross-domain `GAP + HR` with `║` breaks & `Grade + L/R Balance`, Italian TCX sensor guards + Reading Guide, and `390×844` mobile portrait.

### Non-Blocking Observations
- None blocking. In `57-sprint12-chart1-italian-and-tcx-sensor-guards.png`, the headless test Roboto font renders Unicode `↑` inside the Reading Guide body text as a fallback glyph box (standard browser fonts on Web render `↑` natively, and the chart canvas already uses a crisp vector arrow).

### Decision
**`APPROVED`** — Ready for **Phase 4 Pre-Demo Domain Review (`DREV-12`)** by `domain-expert`.


---

## `CREV-14` — Sprint 13 (`RunAnalyzer v1.12`): Per-Lap Run Type Evaluation, Smart Multi-Intensity Auto-Activation & Hybrid Tier 1–4 Calibration (`TASK-68` – `TASK-72`)

- **Reviewer**: `tech-lead`
- **Date**: 2026-12-17
- **Linked Tasks**: `TASK-68`, `TASK-69`, `TASK-70`, `TASK-71`, `TASK-72` (`US-70` – `US-74`)
- **Review Rounds**: 2 (Round 1: `CHANGES_REQUESTED` on `LapEditorDraftController._lapRunTypeTouched` revert-to-Auto / split-clear edge case + missing counter-tests; Round 2: `APPROVED`)
- **Docker Verification**:
  - `./scripts/analyze.sh`: **`0` errors, `0` warnings**
  - `./scripts/test.sh`: **`251 / 251` passing tests** (`0` failures, `0` skipped)
  - `./scripts/generate-reports.sh`: Updated `diagnostic-report.{json,md}` (including Section 14 Sprint 13 audit) confirming exact Sprint 1–12 default tri-fixture invariance (`24915433799.zip` `84/100`, `25271317917.zip` Active-Only `71/100`, `25136401457.zip` TCX `83/100` `2/4 Pillars`) and emitted all **`63 / 63` Golden PNGs** (`59`–`63` newly added and visually audited alongside updated `17`, `18`, `44`, `46`, `47`).
- **Verdict**: **`APPROVED`**

### Detailed Inspection Findings

1. **Pure-Dart Domain Architecture & Layer Purity (`TASK-68`)**:
   - Strictly **`0` Flutter imports** across `lib/domain/` and **`0` new `pubspec.yaml` dependencies**.
   - `SessionRunType` remains strictly the 6 physiological intensity zones (`recovery`..`intervalSpeed`) with deterministic `intensityOrder` (`0..5`), cleanly decoupled from scope via `enum RunTypeMode { singleSession, perLap }`.
   - `EditableLap.manualRunType` remains profile-independent (`clearManualRunType` flag, equality & hashCode updated). `LapEditorService` correctly resets both children to `null` on split (`addMarkerAt`), preserves overrides on merge iff `left.manualRunType == right.manualRunType` (`removeMarkerAt`), preserves overrides on boundary/phase edits, and clears newly synthesized heuristic Warm-Up/Cool-Down laps.
   - `RunTypeDetector` implements the exact 5-zone `detectLapRunType` decision tree (never returning `longRun`, standing/walk-rest guard blocking EPOC HR, 4-condition `isHrSteadyEligible` gate, `hasAdjacentSlowerRestLap`, Minetti GAP priority), single-pass O(N) `detectPerLapRunTypes` with `precomputedOwners`, and `detectRecommendedRunTypeMode` (minimum lap guard, Long Run protection guard, Condition A mixed phases, Condition B qualifying heterogeneity).

2. **Hybrid Tier 1 Calibration, Work-Bout `BFDI` Guard & Sample Binding (`TASK-69`)**:
   - `SplitSummary` & `SplitCalculator` accurately compute discontinuity-safe `activeRunningSec`, `activeSampleCount`, all 6 additional active spring-mass/efficiency aggregates, `isRunningActiveLap`, and §16.5.1 `mapAutoKmSplitsToPerLapRunTypes` with max distance overlap and higher `intensityOrder` tie-breaking.
   - `ActivityAnalyzer` executes a clean 2-pass pipeline: `singleSession` runs the exact unmodified Sprint 1–12 code path (`84/100`, `71/100`, `83/100`), while `perLap` binds sample-level `ORI`/`referenceCadenceSpm` to each lap's effective run type, evaluates Tier 1 Pillars 1–2 via active-time-weighted compliance (`ThresholdEvaluator.computeHybridPerLapHealthScores`), precomputes 16-metric `kpiStatusZones` (`computePerLapKpiStatusZones`), isolates Work-Bout `BFDI` across concatenated active-work bouts when non-active phases are included (`isWorkBoutBfdi = true` on `25271317917.zip` All Laps → `73/100` vs. forced single-session `70/100`), and passes composite active-time-weighted VR/`normKLeg` thresholds & mean `refSpm` into `VirtualCoach`.
   - `KpiTooltipBuilder`, `SplitTooltipBuilder`, and `ChartReadingGuideBuilder` cleanly format multi-intensity `Per-Lap Target` / `Target Per-Lap` summaries while keeping intensity-invariant metrics (`GCT Balance`, `Asymmetry Shift`, `ORI`, `Pa:Hr`, `BFDI`) strictly numeric.

3. **Header Mode Control, Non-Destructive State & Lap Editor UX (`TASK-70`)**:
   - `TopControlBar` renders the unified 7-option dropdown (`Per-Lap Run Type` Cyan + 6 `SessionRunType` Green/Amber items with a single `Auto` badge on the recommended option), backed by non-destructive `AppController` mode switching that preserves `EditableLap.manualRunType` overrides across `Per-Lap ↔ Single-Session` round-trips and auto-re-evaluates on `All Laps` / phase-filter edits.
   - `ActivityLapSummaryBar` displays the Cyan intensity-mix pill (`Per-Lap: 3×CV • 3×RM • 2×CR • 1×INT • 1×CL`) cleanly in Per-Lap mode.
   - `LapEditorDraftController` injects `RunnerProfile` and shares a single `precomputedOwners` array across `computePhaseSummaries` and `detectPerLapRunTypes` (`< 15 ms` verified). Following Round 1 review, `_hasNetManualRunTypeDiffFromInitial` ensures `didEditAnyLapRunType`, `showPerLapLabelsOnRibbon`, and `commitToApp(activatePerLapMode: ...)` never spuriously flip `singleSession` to `perLap` when an override is reverted back to `Auto` (`isDirty == false`) or cleared by a lap split.
   - `LapActionBottomSheet` mounts the always-visible Green/Amber per-lap dropdown with live `GAP • HR` context and `◀ Prev / Next ▶` stepper; `LapEditorTrack` renders `L2 • CV` / `L4 • CV*` labels in `_TopLapRibbonPainter` and hover-strip run-type chips; `LapPhaseMapEditorModal` shows `Reset Lap Types (Auto)` whenever manual overrides exist.

4. **Tier 4 Conditional `TYPE`/`TIPO` Column, Sticky Sync & Per-Lap Inspector/Chart 1 Coherence (`TASK-71`)**:
   - `SplitsHeatmapTable` and `SliverSplitsHeatmapTable` conditionally insert the `66.0 px` `TYPE`/`TIPO` column right after `SPLIT` in Per-Lap mode (`1344.0 px` vs. `1278.0 px`), evaluating each row's 15 dynamic heatmap cells against `sp.effectiveRunType` with muted pace cells on standing laps and `ScientificHeaderTooltip` alignment intact. `_StickySplitsHeaderDelegate.shouldRebuild` checks `activity`, `showRunTypeCol`, and `metricTooltips` with post-frame horizontal offset clamping.
   - `LapInspectorService`, `LapInspectorHeader`, and `LapGpsMapView` (`runType: data.paceTargetBracket.runType`, repainted cleanly in `_LapRoutePainter.shouldRepaint`) calibrate pace coloring and display the `Lap Target: CR (Auto)` / `Target Lap: CR (Auto)` badge.
   - `SynchronizedExplorerChart` appends the active lap's short run-type code to the live scrub readout (`Lap 2 (Active • CV)`).

5. **Bilingual Parity, Diagnostic Audit, Tests & Golden Visual Evidence (`TASK-72`)**:
   - All Sprint 13 `EN`/`IT` localization strings in `lib/l10n/app_strings.dart` are accurate and concise.
   - `test/unit/sprint13_per_lap_run_type_test.dart` (7 comprehensive unit/counter-test suites including `LapEditorDraftController` revert-to-Auto & split-clear counter-tests) and `test/widget/sprint13_per_lap_run_type_widget_test.dart` (4-viewport `375×812`, `812×375`, `768×1024`, `1440×900` `EN`/`IT` zero-overflow sweeps & end-to-end interactive flows) provide thorough regression protection.
   - Visual audit of Golden PNGs `59`–`63` (plus updated `17`, `18`, `44`, `46`, `47`) confirms zero overflows, crisp dark-lab contrast, and exact column alignment.

### Non-Blocking Observations
- None blocking. `s.chart7bSubtitle` still reads `"18-column ..."` / `"Tabella a 18 colonne ..."` when the conditional 19th `TYPE`/`TIPO` column is active in Per-Lap mode; noted for future copy polish.

### Decision
**`APPROVED`** — Ready for **Phase 4 Pre-Demo Domain Review (`DREV-13`)** by `domain-expert`.


---

## `CREV-15` — Sprint 14 (`RunAnalyzer v1.13`): External LLM Deep-Analysis Prompt Export (`TASK-73` – `TASK-77`)

- **Reviewer**: `tech-lead`
- **Date**: 2026-12-18
- **Linked Tasks**: `TASK-73`, `TASK-74`, `TASK-75`, `TASK-76`, `TASK-77` (`US-75` – `US-79`)
- **Review Rounds**: Round 1 (`CHANGES_REQUESTED`) → Round 2 (`APPROVED`)
- **Verdict**: **`APPROVED`**

### Summary of Positive Findings
1. **Pure-Dart Purity & Zero New Dependencies**: `0` Flutter imports in `lib/domain/models/llm_prompt_export.dart` and `lib/domain/services/llm_prompt_exporter.dart`; `pubspec.yaml` remains strictly `flutter` + `archive`.
2. **DRY Stage-1 Hygiene & Invariance**: `SignalCleaner.maskRawRecord` cleanly shares physiological bounds without modifying Stages 1–4; Sprint 1–13 tri-fixture scores remain bit-for-bit invariant (`84/100`, `71/100`, `83/100`).
3. **Zero-Derived & Privacy Redaction**: All 3 real fixtures pass Zero-Derived-Leak and Zero-Privacy-Leak audits; all 14 caveats, FIT workout decoding, standing-rest HRR, lap-aligned binning, short-interval guard, tail-sliver merge, and Full 1 Hz zero-interpolation export work cleanly.
4. **Web Platform Seam, Memoization & Footer Placement**: `WebTextExportAdapter` preserves Safari user-gesture semantics (`navigator.clipboard.writeText` before any `await`), provides `execCommand('copy')` fallback for non-HTTPS LAN Docker hosts, returns `false` cleanly on denial, and uses `html.Blob` with 2 s delayed URL revocation. `AppController` memoizes compact packages in `O(1)` and builds Full 1 Hz strictly lazily on click. `DashboardScreen` places `LlmPromptExportCard` strictly below `SliverSplitsHeatmapTable` with zero changes to `TopControlBar` or `ActivityBanner`, and `_copiedResetTimer` is properly disposed.

### Blocking Issues Requiring Fixes Before Approval
1. **Physical Invariant Violation in `[LAPS]` (`timer_s > elapsed_s`)** (`lib/domain/services/llm_prompt_exporter.dart:918-942`, visible in PNG `65`):
   - On `25271317917.zip`, Laps 2 (`429 / 430`), 3 (`180 / 181`), and 9 (`600 / 601`) emit `timer_s = elapsed_s + 1`.
   - **Action**: Clamp `final timerS = timerSec.round().clamp(0, elapsedS);` so `0 <= timer_s <= elapsed_s` and `timer_s + pause_s == elapsed_s` hold universally, and add a tri-fixture unit test assertion.
2. **Untranslated English Metadata Chips in Italian `LlmPromptPreviewDialog`** (`lib/ui/footer/llm_prompt_preview_dialog.dart:160-167`, visible in PNG `66`):
   - Hardcoded `'${pkg.lapCount} lap...'` and `'${pkg.triggeredCaveatIds.length} caveat...'` render `27 laps` and `5 caveats` inside the Italian `Anteprima Prompt LLM` modal, violating `US-79` AC #1.
   - **Action**: Add `llmExportPreviewLapsChip` and `llmExportPreviewCaveatsChip` to `lib/l10n/app_strings.dart`, wire them into `LlmPromptPreviewDialog`, verify in `test/widget/llm_prompt_export_card_test.dart`, and regenerate Golden PNGs `65` & `66`.
3. **Recommended Polish (`lib/domain/services/llm_prompt_exporter.dart:383-393`)**: Base `available_streams` / `unavailable_streams` strictly on Stage-1-masked coverage (`hasAny*`) when `maskedRecords.isNotEmpty` so all-sentinel channels cannot appear in `available_streams` while omitted from CSV headers.

### Decision
**`CHANGES_REQUESTED`** — Return to `developer` for surgical Round 2 fixes, Docker test re-run, and Golden PNG `65`–`66` refresh.


### Round 2 Re-Review & Approval (`2026-12-18`)
- **Docker Verification (Round 2)**:
  - `./scripts/analyze.sh`: **`0` errors, `0` warnings** (`No issues found!`)
  - `./scripts/test.sh`: **`281 / 281` passing tests** (`0` failures, `0` skipped)
  - `./scripts/generate-reports.sh`: Refreshed `diagnostic-report.{json,md}` (exact Sprint 1–13 invariance `84/100`, `71/100`, `83/100` + Sprint 14 `zeroDerivedLeakPassed=true`, `zeroPrivacyLeakPassed=true`) and emitted all **`67 / 67` Golden PNGs** (`64`–`67` visually audited).
- **Verified Fixes**:
  1. `lib/domain/services/llm_prompt_exporter.dart:943-944`: Clamped `timerS = timerSec.round().clamp(0, elapsedS)`, enforcing `0 <= timer_s <= elapsed_s` and `timer_s + pause_s == elapsed_s` across every lap (confirmed visually in refreshed PNG `65` and programmatically via `_assertLapTimingInvariant` in `test/unit/llm_prompt_exporter_test.dart`).
  2. `lib/l10n/app_strings.dart:1549-1554` & `lib/ui/footer/llm_prompt_preview_dialog.dart:160-167`: Added localized `llmExportPreviewLapsChip` / `llmExportPreviewCaveatsChip` (confirmed `27 lap` and `5 avvertenze` in refreshed Italian PNG `66` and covered in `test/widget/llm_prompt_export_card_test.dart`).
  3. `lib/domain/services/llm_prompt_exporter.dart:383-396`: `_computeStreamCoverage` derives presence strictly from Stage-1-masked records when `maskedRecords.isNotEmpty`.

### Final Decision (`CREV-15`)
**`APPROVED`** — Ready for **Phase 4 Pre-Demo Domain Review (`DREV-14`)** by `domain-expert`.


---

## `CREV-16` — Sprint 15 (`RunAnalyzer v1.14`): Smart Lap Division, Universal Terrain Slope Tags & Hip-Driven vs. Leg-Driven Propulsion Analysis (`TASK-78` – `TASK-82`)

- **Reviewer**: `tech-lead`
- **Date**: 2026-12-19
- **Linked Tasks**: `TASK-78`, `TASK-79`, `TASK-80`, `TASK-81`, `TASK-82` (`US-80` – `US-84`)
- **Review Rounds**: Round 1 (`CHANGES_REQUESTED`) → Round 2 (`APPROVED`)
- **Verdict**: **`APPROVED`**

### Summary of Positive Findings
1. **Pure-Dart Domain Purity & Strict Invariance**:
   - `0` Flutter / `dart:ui` imports across all new and modified files in `lib/domain/`.
   - `pubspec.yaml`, `threshold_evaluator.dart`, `virtual_coach.dart`, `health_score_panel.dart`, `kpi_cards_grid.dart`, `virtual_coach_panel.dart`, `top_control_bar.dart`, `activity_banner.dart`, `app_controller.dart`, and `llm_prompt_exporter.dart` remain **100% untouched**.
   - Exact Sprint 1–14 tri-fixture Tier 1 & Coach invariance confirmed (`24915433799.zip`: `84/100`, `0` prescriptions; `25271317917.zip` `Active`-Only: `71/100`; `25136401457.zip` TCX: `83/100`, `2/4` pillars), plus `LlmPromptExporter` zero-derived-propulsion-leak regression test passing.
2. **Feature 1 — Smart Lap Division & Universal Terrain Slope Tags (`TASK-78`, `TASK-80`)**:
   - `LapEditorService.collapseToSingleLap` and `autoSplitByTerrainGrade` implement §18.1–§18.2 verbatim: distance-domain `10 m` uniform grid, `100 m` centered macro-slope, 3-state Schmitt-trigger hysteresis FSM (`±2.0%` / `±1.0%`, direct crest/valley transitions), exact 4-pass post-processing pipeline (`< 150 m` bench bridge, `< 250 m` OR `< 6 m` bump absorption, second bench bridge, `< 150 m` boundary sliver merge & `50 m` floor), indoor `noElevationStream` guard, and non-destructive `flatCourseNoTransitions` guard (`24915433799.zip`: `23` terrain laps, `6` climbs / `12` flats / `5` descents, `minLap=320.0 m`, `0.0 m` error; `25271317917.zip` & `25136401457.zip`: flat-course guard triggered cleanly).
   - `LapEditorDraftController` preserves atomic draft isolation, auto-clears `infoBannerMessage` on subsequent mutations, and bumps `elevationEnsureRevision` to ensure `Elevation` visibility on `LapEditorTrack`.
   - `TerrainSlopeBadge` uses strictly Material `Icon` widgets (`Icons.trending_up`, `Icons.trending_flat`, `Icons.trending_down`) with zero raw Unicode arrows (`0` missing-glyph `▯` boxes across PNGs `68`–`72`).
3. **Feature 2 — Hip-Driven vs. Leg-Driven Propulsion Engine & Multi-Tier UI (`TASK-79`, `TASK-81`)**:
   - `PropulsionEngine` implements every §18.3 equation verbatim: uphill grade credit $g_+$, 5 standardized factor scores, steep-slope guard (`|g| > 8%` $\implies w'_3 = 0.07$ pre-norm, `wHat3 = 0.0805`), 4-factor no-power renormalization (`sum = 1.0`), calibrated sigmoid `[5%, 95%]`, Top 2–3 deterministic driver attribution, and 30 s `segmentId`-clamped rolling smoothing (`>= 5` active RD samples).
   - Real-fixture calibration matches §18.4.1 expectations: `24915433799.zip` (`62.43% Hip / 37.57% Leg`, `L1–2 = 36.36%`, `L16–24 = 69.83%`, non-penalized uphill `L8 = 58.7%`, `9,012` rolling pts), `25271317917.zip` `Active`-Only (`31.37% Hip`, `L2: 34.38%`, `L4: 25.99%`, `L6: 25.28%`, `L8: 39.79%` recovery), `25136401457.zip` TCX (`null` across all surfaces).
   - `HipVsLegPropulsionChart` (`TIER 3 • CHART 8`), `SynchronizedExplorerChart` Track #15 (`Hip Drive %`, fixed `[0, 100%]`, dashed `50.0%` Teal line, localized `Hip X% / Leg Y%` readout), and `SplitsHeatmapTable` `98.0 px` `HIP/LEG` (`ANCA/GAMBA`) column (`kTotalMetricsWidth = 1376.0`, lock-step sticky header, non-punitive Teal/Neutral/Amber tinting) pass all 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`) `EN`/`IT` tests with zero overflows.

### Blocking Issues Requiring Fixes Before Approval
1. **Impossible `available=15/14` Denominator in `diagnostic-report.md`** (`lib/domain/services/diagnostic_exporter.dart:2338`, visible in `docs/04-reviews/screenshots/diagnostic-report.md:534-536`):
   - `_appendSprint12MarkdownSection` hardcodes `/14` after `m['availableCount']`, emitting `available=15/14` on `24915433799_zip` and `25271317917_zip` and `available=7/14` on `25136401457_zip` now that `ExplorerMetric.values.length == 15`.
   - **Action**: Replace `/14` with `/${ExplorerMetric.values.length}` in `_appendSprint12MarkdownSection` (line 2338) and refresh `diagnostic-report.{json,md}`.
2. **Untranslated English Stream Chips in Italian Chart 8 Fallback & Italian Typo in `HIP/LEG` Tooltip** (`lib/ui/tier3_correlations/hip_vs_leg_propulsion_chart.dart:208` & `lib/domain/services/split_tooltip_builder.dart:514`, visible in PNG `71`):
   - `HipVsLegPropulsionChart` passes hardcoded English `missingStreams: const ['GCT', 'Vertical Oscillation']` to `TelemetryUnavailableCard`, rendering English chips inside the Italian UI (`Telemetria Non Disponibile per Questo File`), violating `US-84` AC #1.
   - `SplitTooltipBuilder` line 514 contains an Italian typo: `'... + guarda pendenza >8%'` instead of `'... + protezione pendenza >8%'` (or `'guardia pendenza >8%'`).
   - **Action**: Localize `missingStreams` in `HipVsLegPropulsionChart` (`s.isIt ? const ['TCS', 'Oscillazione Verticale'] : const ['GCT', 'Vertical Oscillation']`) and fix the typo in `SplitTooltipBuilder:514`.
3. **Incomplete Italian TCX Visual Evidence in Golden PNG `71`** (`test/goldens/dashboard_screenshots_test.dart`):
   - `PRD §19.3 US-84 AC #4` specifies that `71-sprint15-italian-tcx-guards-and-flat-notice-desktop.png` must visually verify **all four** Italian TCX guards: Chart 8 `TelemetryUnavailableCard`, disabled `Spinta Anca %` chip in Chart 1, **muted `—` `ANCA/GAMBA` column in Tier 4**, and Lap Editor `Lap per Pendenza` flat-course inline notice. Currently PNG `71` omits the Tier 4 `ANCA/GAMBA` muted `—` slice.
   - **Action**: Include a compact TCX `SplitsHeatmapTable` strip scrolled to the rightmost `ANCA/GAMBA` column (showing muted `—` cells) in Golden test `71`, then re-run `./scripts/analyze.sh`, `./scripts/test.sh`, and `./scripts/generate-reports.sh` inside Docker.

### Decision
**`CHANGES_REQUESTED`** — Return to `developer` for surgical Round 2 fixes, Docker verification re-run, and refreshed `diagnostic-report.md` + Golden PNG `71`.


### Round 2 Re-Review & Approval (`2026-12-19`)
- **Docker Verification (Round 2)**:
  - `./scripts/analyze.sh`: **`0` errors, `0` warnings** (`No issues found!`)
  - `./scripts/test.sh`: **`302 / 302` passing tests** (`0` failures, `0` skipped)
  - `./scripts/generate-reports.sh`: Refreshed `diagnostic-report.{json,md}` (exact Sprint 1–14 invariance `84/100`, `71/100`, `83/100` + complete Sprint 15 Feature 1 & Feature 2 audits) and emitted all **`72 / 72` Golden PNGs** (`68`–`72` visually audited).
- **Verified Fixes**:
  1. `lib/domain/services/diagnostic_exporter.dart:2338` & `docs/04-reviews/screenshots/diagnostic-report.md:534-536`: Replaced hardcoded `/14` with `/${ExplorerMetric.values.length}` (`available=15/15` on `24915433799_zip` and `25271317917_zip`; `available=7/15` on `25136401457_zip`), guarded by a regression assertion in `test/reports/diagnostic_report_generator_test.dart`.
  2. `lib/ui/tier3_correlations/hip_vs_leg_propulsion_chart.dart:208-210` & `lib/domain/services/split_tooltip_builder.dart:514`: Localized Chart 8 `TelemetryUnavailableCard` stream chips (`TCS`, `Oscillazione Verticale` in `IT`) and corrected the Italian `HIP/LEG` tooltip copy to `protezione pendenza >8%`, covered by unit & widget assertions.
  3. `test/goldens/dashboard_screenshots_test.dart` & `docs/04-reviews/screenshots/71-sprint15-italian-tcx-guards-and-flat-notice-desktop.png`: Refreshed Italian TCX Golden PNG `71` visually confirms all four required Italian TCX guards (`TelemetryUnavailableCard` with localized `TCS` / `Oscillazione Verticale`, disabled `Spinta Anca %` chip in Chart 1, Tier 4 `ANCA/GAMBA ⓘ` column displaying muted `—` cells, and Lap Editor `Lap per Pendenza` non-destructive flat-course notice) with zero overflows and zero missing-glyph `▯` boxes.

### Final Decision (`CREV-16`)
**`APPROVED`** — Ready for **Phase 4 Pre-Demo Domain Review (`DREV-15`)** by `domain-expert`.


---

## `CREV-17` — Sprint 16 (`RunAnalyzer v1.15`): 5-Stage `TP-PLA` Topographic Auto-Lapping, Contextual Granularity Banner & Universal 5-Tier Terrain Classification (`TASK-83` – `TASK-86`)

- **Reviewer**: `tech-lead`
- **Review Date**: `2026-12-19`
- **Scope**: `TASK-83`, `TASK-84`, `TASK-85`, `TASK-86` (`US-85` – `US-88`)
- **Final Verdict**: **`APPROVED`** *(Round 1 `CHANGES_REQUESTED` → Round 2 `APPROVED`)*

### 1. Automated Docker Verification Summary
- **Static Analysis (`./scripts/analyze.sh`)**: `No issues found!` (`0` errors, `0` warnings).
- **Test Suite (`./scripts/test.sh`)**: **`321 / 321` All tests passed!** (4-viewport `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`, zero `RenderFlex` overflows, zero external network calls).
- **Diagnostic Reports & Visual Goldens (`./scripts/generate-reports.sh`)**: `1/1` diagnostic report generator (`diagnostic-report.{json,md}` §17) + **`75 / 75`** Golden PNGs (`01`–`75`, including refreshed `68` and new `73`–`75`).
- **Domain Isolation & Zero-New-Dependencies Check**: `grep -rn "package:flutter" lib/domain/` → `0` matches; `pubspec.yaml` untouched (`flutter` + `archive` only).

### 2. Technical & Clean Code Audit
1. **5-Stage `TP-PLA` Engine (`lib/domain/services/lap_editor_service.dart`, `TASK-83`)**:
   - Exact adherence to `domain-guidelines.md` §19.2 and `tech-spec.md` §20.3 across clean, single-responsibility pure-Dart helpers: Stage 1 uniform `10.0 m` grid + boundary-clamped zero-phase Gaussian smoothing ($\sigma=40.0\text{ m}$ macro, $\sigma=15.0\text{ m}$ visual snap); Stage 2 indoor & flat pre-guards ($\Delta z_{\text{raw}} < 10.0\text{ m} \lor \Delta z_{\text{smooth}} < 8.0\text{ m}$) + immutable 9-parameter `GradeSplitConfig` (`macro`, `balanced`, `detailed`); Stage 3 1D topological persistence with plateau-midpoint handling and leading/trailing wobble pruning; Stage 4 constrained vertical-residual RDP (`Flat ↔ Slope` & same-sign `Gentle ↔ Steep` knees); Stage 5 `±50 m` visual pin snapping, tail sliver absorption, hard `50.0 m` floor, same-sign redundancy merge strictly protecting primary crests/valleys, and final flat/barometric-drift guard.
   - Real-fixture results on `24915433799.zip`: **`macro=6 <= balanced=13 <= detailed=28`** (`monotonic=true`, `err=0.0 m`, `minLap=380.0 m`), completely eliminating Sprint 15's 23-lap twin summit sliver clusters while truthfully tagging sustained `5–6 km` climbs/descents as `gentleClimb`/`gentleDescent`.
   - Real flat guards (`25271317917.zip` & `25136401457.zip`): `flatCourseNoTransitions` across all 3 presets.
   - Synthetic counter-tests: `15 km / +12 m` linear barometric drift (`flatCourseNoTransitions`), `18.0 km` user-screenshot morphology (exact **`6` laps**, `maxPinErr=10.0 m`, zero overpass splits, zero rolling-hump slivers), `2.5 km +0.8% → 1.5 km +3.6%` same-sign knee (`2` laps, `pinErr=10.0 m`), plateau extremum, and `50 km` performance well under budget.
2. **Universal 5-Tier `LapTerrainCategory` & Callsites (`lib/domain/models/editable_lap.dart`, `activity_analyzer.dart`, `lap_inspector_service.dart`, `lap_editor_draft_controller.dart`, `terrain_slope_badge.dart`, `app_strings.dart`, `TASK-83`/`TASK-84`)**:
   - Exact §19.3 dual-criteria equations ($\bar{g}_k$ + $\Delta z_{\text{net},k} = (\bar{g}_k \cdot D_k)/100.0$) and font-safe `asciiPrefix` (`++`, `+`, `=`, `-`, `--`). All 4 production callsites pass `distanceM` cleanly.
   - All 15 canonical §19.4.2 `EN`/`IT` localization keys match verbatim; zero raw Unicode arrows; all 4 UI surfaces (`LapActionBottomSheet`, `LapInspectorHeader`, Tier 3 Chart 8 hover readout preserving §19.5 zero-flicker slot, and Tier 4 `GRADE` column) render native Material icons (`keyboard_double_arrow_up`, `trending_up`, `trending_flat`, `trending_down`, `keyboard_double_arrow_down`) with zero `▯` missing glyphs.
3. **Contextual Post-Split Granularity Banner & Draft State (`lap_editor_draft_controller.dart`, `lap_phase_map_editor_modal.dart`, `TASK-84`)**:
   - Row 2 toolbar remains strictly 4 generators (`FIT/TCX`, `Auto 1 km`, `Single Lap`, `Split by Grade`) with zero idle clutter; DRY `_clearInfoBannerState()` clears contextual controls cleanly across all 14 non-grade draft mutations; `Cancel` reverts atomically.
4. **Sprint 1–15 Analytical & Scoring Invariance (`diagnostic-report.md` §17, `TASK-85`)**:
   - Confirmed exact bit-for-bit parity: `24915433799.zip` = `84/100` (`62.43% Hip`, `rx=0`), `25271317917.zip` Active-Only = `71/100` (`31.37% Hip`), `25136401457.zip` TCX = `83/100` (`2/4` pillars, `propulsionNull=true`), `llmZeroLeakPassed=true`.

### 3. Round 1 Findings & Round 2 Resolution
1. **Granularity Pill Vertical Alignment (`lap_phase_map_editor_modal.dart` `_buildGranularityPill`)**: Round 1 noted top-aligned pill labels inside `minHeight: 32.0` containers across PNGs `68`/`73`/`74`/`75`. Fixed cleanly in Round 2 using `Center(widthFactor: 1.0, child: Text(...))` with horizontal padding `10.0`; visually re-verified pixel-centered on refreshed PNGs `68` and `75`.
2. **Non-Destructive Banner Preset-Switch Flat Fallback Test (`test/widget/sprint16_tp_pla_widget_test.dart`)**: Round 1 requested regression coverage for switching from an active `Balanced` banner to `Macro` when `Macro` yields `flatCourseNoTransitions`. Added dedicated widget test `'Banner preset-switch flat fallback preserves draft laps, active granularity & open controls (CREV-17)'` (lines `361–467`), bringing total passing Docker tests to **`321 / 321`**.

**Handoff**: Sprint 16 Loop 1 (`tech-lead` ↔ `developer`) is **`APPROVED`** and ready for Loop 2 Pre-Demo Domain Validation (**`DREV-16`**).


---

## `CREV-18` — Sprint 17 (`RunAnalyzer v1.16`): Lap Inspector 15-Metric Parity & 1D Zoom, Pace + HR Defaults, Immediate Upload Loading Feedback & Exclusive 4-Tier Dashboard Accordion (`TASK-87` – `TASK-90`)

- **Reviewer**: `tech-lead`
- **Review Date**: `2026-12-20`
- **Scope**: `TASK-87`, `TASK-88`, `TASK-89`, `TASK-90` (`US-89` – `US-93`)
- **Round 1 Verdict**: **`CHANGES_REQUESTED`**

### 1. Automated Docker Verification Summary (Round 1)
- **Static Analysis (`./scripts/analyze.sh`)**: `No issues found!` (`0` errors, `0` warnings).
- **Test Suite (`./scripts/test.sh`)**: **`347 / 347` All tests passed!** across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` & `IT` with zero `RenderFlex` overflows.
- **Diagnostic Reports & Visual Goldens (`./scripts/generate-reports.sh`)**: `diagnostic-report.{json,md}` §18 generated + `80 / 80` Golden PNGs (`01`–`80`, including `77`–`80`).
- **Pure-Dart Isolation & Zero-New-Dependencies Check**: `0` Flutter imports in `lib/domain/`; `pubspec.yaml` unchanged (`flutter` + `archive` only); zero edits to Sprint 1–16 biomechanical/scoring/coaching/propulsion/TP-PLA/LLM engines.

### 2. Verified Technical & Clean Code Strengths
1. **Lap Inspector 15-Metric Parity & Shared 6-Step Defaults (`TASK-87`)**: `LapOverlayMetric` matches `ExplorerMetric` 1-to-1 (`15` values, `requiresElevation` strictly on `gap`/`grade`); `LapProfileSample` adds the 5 smoothed fields with exhaustive `valueForMetric`; `LapInspectorService._buildProfileAndOverlayStats` enforces lap-clamped smoothing, `v >= 1.80 m/s` pause gating, raw+resolved `validCount >= 2` (preventing single-point smearing), exact §20.1.1 minimum spans, and unified `hasValidElevationStream` guard; `ExplorerTrackService.defaultTracksFor` & `LapInspectorService.defaultOverlaysFor` share the exact 6-step `[pace, heartRate]` fallback chain; `ChartZoomViewport1D` parameterizes `maxZoomLimit` (`10.0×` default / `16.0×` `identity16`); `AppController` uses lazy `_hasInitializedLapOverlays` initialization preserving custom selections and intentional `0`-overlay states across lap switches.
2. **Independent `1.0×–16.0×` 1D Zoom & Unified Palette (`TASK-88`)**: `ChartZoomToolbar` accepts optional `maxZoom` & `zoomHintTooltip`; stateful `LapElevationOverlayChart` delegates colors to `explorerMetricColor`, renders bottom-anchored `ChartZoomViewportBar` + right-aligned `ChartZoomToolbar`, enforces scroll-safe `Ctrl/⌘ + Scroll`, 2-finger pinch, clamped drag-pan, zoom-aware scrub mapping $u_{\text{lap}} = u_0 + u_{\text{plot}}/z$, clipped painter projection with dynamic zoomed X-axis ticks, zoom-invariant global Y-axes, and auto-reset to `1.0×` on lap change (visually verified crystal-clear on Golden PNGs `78` & `80`).
3. **Immediate Upload Loading Feedback & Exclusive 4-Tier Accordion (`TASK-89`)**: `WebFilePickerAdapter` invokes `onFileSelected?.call(file.name)` synchronously before `reader.readAsArrayBuffer` and cleans up on DOM `cancel`; `AppController` injects `yieldFrame` (`32 ms` on `kIsWeb`, microtask on VM), closes any open Lap Inspector on upload start, resets safely in `finally`, and manages `DashboardTier? _expandedTier` (`tier1` on fresh load, exclusive switch, toggle-off to `null`, preserved across in-session edits); `TierSectionHeader` provides full `Semantics(button: true, expanded: isExpanded)`, active cyan styling, and chevrons; `DashboardScreen` preserves sticky `SliverSplitsHeatmapTable` when `TIER 4` is open and keeps `LlmPromptExportCard` permanently mounted below `TIER 4`.
4. **Unit & 4-Viewport Widget Coverage (`TASK-87`, `TASK-90`)**: Exhaustive pure-Dart counter-tests (`test/unit/sprint17_parity_zoom_defaults_test.dart`) and 4-viewport `EN`/`IT` widget tests (`test/widget/sprint17_ux_and_inspector_widget_test.dart`).

### 3. Round 1 Blocking Issues Requiring Fixes Before Approval
1. **Swapped Pillar Order in §18 Markdown (`lib/domain/services/diagnostic_exporter.dart:4251-4258, 4345` → `diagnostic-report.md:638`)**: Prints `81/84/86/85` (`spring/symmetry/durability/economy`) instead of canonical Pillar 1–4 order `81/85/84/86` (`spring/economy/symmetry/durability`). Reorder JSON keys and Markdown interpolation and regenerate `diagnostic-report.{json,md}`.
2. **Golden PNG `77` Missing Collapsed `TIER 2`–`TIER 4` Headers & Footer `LlmPromptExportCard` (`test/goldens/dashboard_screenshots_test.dart`)**: Left half sits at top of `TIER 1`, pushing collapsed `TIER 2`–`TIER 4` headers and `LlmPromptExportCard` off-screen (`US-93 AC #4`). Split the right panel vertically (top = loading card + Top Bar `Loading…`; bottom = scrolled dashboard showing collapsed `TIER 2`–`TIER 4` headers with chevrons + permanently mounted `LlmPromptExportCard`).
3. **Golden PNG `79` Missing Italian `TIER 2`–`TIER 4` Accordion Headers & Italian Loading Feedback (`test/goldens/dashboard_screenshots_test.dart`)**: Currently omits Italian `Analisi attività in corso…` loading feedback and `TIER 2`–`TIER 4` Italian headers (`US-93 AC #4`). Recompose PNG `79` into a clean 2-column Italian TCX showcase (left top = all 4 Italian accordion headers; left bottom = Italian loading state `Analisi attività in corso…` + Top Bar `Caricamento…`; right = Italian TCX `LapInspectorContent` showing `7/15` enabled / `8/15` disabled chips + bottom-anchored zoom bar).

### Round 1 Decision
**`CHANGES_REQUESTED`** — Return to `developer` for surgical Round 2 fixes, Docker re-verification, and refreshed `diagnostic-report.{json,md}` + Golden PNGs `77` & `79`.


### 4. Round 2 Re-Review & Approval (`2026-12-21`)
- **Docker Verification (Round 2)**:
  - `./scripts/analyze.sh`: **`0` errors, `0` warnings** (`No issues found!`)
  - `./scripts/test.sh`: **`347 / 347` All tests passed!** (`0` failures, `0` skipped, across `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`)
  - `./scripts/generate-reports.sh`: Refreshed `diagnostic-report.{json,md}` §18 and emitted all **`80 / 80` Golden PNGs** (`01`–`80`, including refreshed `77` & `79`).
- **Verified Round 2 Fixes**:
  1. `lib/domain/services/diagnostic_exporter.dart:4251-4258, 4345` & `docs/04-reviews/screenshots/diagnostic-report.md:638`: Reordered Pillar 1–4 JSON keys & Markdown summary to canonical `spring/economy/symmetry/durability` (`81/85/84/86`, Hip `62.43%`).
  2. `docs/04-reviews/screenshots/77-sprint17-exclusive-accordion-and-loading-desktop.png`: Visually confirmed `TIER 1` expanded by default (left), immediate upload loading view (`Loading…` + `Analyzing activity…`, top-right), and collapsed `TIER 1`–`TIER 4` headers with down-chevrons above permanently mounted `LlmPromptExportCard` (bottom-right) with zero overflow or clipping.
  3. `docs/04-reviews/screenshots/79-sprint17-italian-tcx-15metrics-guards-and-accordion-desktop.png`: Visually confirmed Italian `TIER 1`–`TIER 4` accordion headers (top-left), Italian loading feedback (`Caricamento…` + `Analisi attività in corso…`, bottom-left), and Italian TCX `LapInspectorContent` (`7/15` enabled incl. `EF (GAP)` & `Falcata`, `8/15` disabled, plus bottom-anchored zoom toolbar on right) with zero overflow, clipping, or `▯` boxes.

### Final Decision (`CREV-18`)
**`APPROVED`** — Sprint 17 Loop 1 (`tech-lead` ↔ `developer`) is **`APPROVED`** and ready for **Phase 4 [Loop 2 — Part A]: Pre-Demo Domain Validation (`DREV-17`)** by `domain-expert`.


---

## `CREV-19` — Sprint 18 (`RunAnalyzer v1.17`): Accordion UX Clarity — Explicit Expand/Collapse Signifiers, Plain-Language Tier Titles, Live Content-Preview Chips & Unified Visual Containment (`TASK-91` – `TASK-93`)

- **Reviewer**: `tech-lead`
- **Review Date**: `2026-12-21`
- **Scope**: `TASK-91`, `TASK-92`, `TASK-93` (`US-94` – `US-96`)
- **Final Verdict**: **`APPROVED`** *(First-Pass Approval)*

### 1. Automated Docker Verification Summary
- **Static Analysis (`./scripts/analyze.sh`)**: `No issues found!` (`0` errors, `0` warnings).
- **Test Suite (`./scripts/test.sh`)**: **`352 / 352` All tests passed!** across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` & `IT` with zero `RenderFlex` overflows and zero external network calls.
- **Diagnostic Reports & Visual Goldens (`./scripts/generate-reports.sh`)**: Bit-for-bit Sprint 1–17 `diagnostic-report.{json,md}` invariance (`84/100` `81/85/84/86`, `71/100`, `83/100`) + **`81 / 81` Golden PNGs** (`77`–`80` refreshed + new `81`).
- **Pure-UI Isolation Check**: `0` Sprint 18 modifications to `lib/domain/`, `lib/state/app_controller.dart`, or `pubspec.yaml` (`flutter` + `archive` only).

### 2. Technical, Clean Code & Visual Audit
1. **Bilingual Copy & Font-Safety (`lib/l10n/app_strings.dart`, `TASK-91`)**:
   - All 23 canonical PRD §23.4 keys verified verbatim in both `EN` and `IT` (`Expand`/`Collapse` | `Apri`/`Chiudi`, plain-language titles, live `Score {N}/100`, `Virtual Coach` / `Virtual Coach ({C})`, `{N} Laps` / `1 Lap`, `Click Lap -> Map` / `Click su Lap -> Mappa`) with zero raw Unicode `▾`, `▴`, or `→` symbols.
2. **`TierSectionHeader`, `TierPreviewChip` & `TierAccordionBody` (`lib/ui/common/section_card.dart`, `TASK-91`)**:
   - Uses O(1) `ClipRRect` + `Stack(Positioned(left: 0, width: 4.0))` for the `4 px` left vertical accent stripe (bright cyan when expanded, muted when collapsed) — zero non-uniform border assertions and zero `IntrinsicHeight` overhead.
   - Explicit bordered `Expand`/`Collapse` (`Apri`/`Chiudi`) action pill (`accordion_tier_action_pill_tier1..4`) with native Material `Icons.keyboard_arrow_down`/`up`, hover tint, `SystemMouseCursors.click`, and `Semantics(button: true, expanded: isExpanded)`.
   - Clean responsive `< 600 px` layout places `[Icon + TIER N badge]` left and `[Action Pill]` right on Row 1 above full-width title and wrapped preview chips (zero squeezing at `375×812`).
3. **`DashboardScreen` & Flush `SliverSplitsHeatmapTable` Containment (`lib/ui/dashboard_screen.dart`, `lib/ui/tier4_splits/splits_heatmap_table.dart`, `TASK-92`)**:
   - Expanded `TIER 1`–`TIER 3` fuse seamlessly (`0 px` gap) into `TierAccordionBody` (`accordion_tier_body_tier1..3`) with unbroken `4 px` left cyan stripes and strictly **NO** internal quick-jump summary bar; `LlmPromptExportCard` remains permanently mounted below `TIER 4`.
   - `SliverSplitsHeatmapTable(attachedToAccordionHeader: true)` connects all 3 slivers (top chrome, pinned sticky header, and rows) flush to the expanded `TIER 4` header with continuous `4 px` left cyan stripe and symmetric `+4.0 px` left padding, preserving Sprint 11 sticky headers at `0.0 px` horizontal lock-step (asserted `< 0.01 px` in `test/widget/sprint18_accordion_clarity_widget_test.dart`).
4. **Visual Golden Verification (`docs/04-reviews/screenshots/77`–`81`, `TASK-93`)**:
   - Visually audited refreshed PNGs `77`–`80` and new `81-sprint18-accordion-clarity-tier3-and-tier4-containment-desktop.png`: unmistakable interactive affordances, crisp typography & live chips (`Score 84/100`, `Punteggio 83/100`, `29 Laps`, `27 Lap`), unbroken `TIER 1`–`TIER 4` containment frames, clean mobile portrait wrapping (`390×844`), and zero clipping, overflow, or `▯` boxes.

### Final Decision (`CREV-19`)
**`APPROVED`** — Sprint 18 Loop 1 (`tech-lead` ↔ `developer`) is **`APPROVED`** and ready for **Phase 4 [Loop 2 — Part A]: Pre-Demo Domain & Visual Review (`DREV-18`)**.
