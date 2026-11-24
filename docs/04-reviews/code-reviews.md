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
