# Technical Backlog & Developer Specifications — RunAnalyzer v1

> **Created by**: `tech-lead`  
> **Executed by**: `developer`  
> **Sprint**: `Sprint 1 (Complete v1 Vertical Delivery)`

Allowed task statuses: `TODO` | `IN_PROGRESS` | `IN_REVIEW` | `CHANGES_REQUESTED` | `DONE`

---

## Active Tasks

| Task ID | Req. Ref. | Title | Status | Assigned To |
| :--- | :--- | :--- | :--- | :--- |
| `TASK-01` | `US-01`, `Tech-Spec §1, §4.5` | **Docker Infrastructure, Flutter Web Skeleton & Automation Scripts (`scripts/`)** | `DONE` | `developer` |
| `TASK-02` | `US-01`, `Domain §1.1–1.2` | **Pure-Dart `.fit` & `.zip` Binary Decoder, Scale/Offset Verifier & Hardware Discovery** | `DONE` | `developer` |
| `TASK-03` | `US-02`, `US-03`, `US-04`, `Domain §1.3, §2, §3, §4.1–4.2` | **4-Stage Signal Cleaner, Multi-Profile Biomechanics Engine & 3-Layer Virtual Coach** | `DONE` | `developer` |
| `TASK-04` | `US-03`, `US-05`, `US-06`, `US-07`, `US-08`, `PRD §3` | **4-Tier Dark Laboratory Dashboard, Multi-Profile CRUD UI & 7 Custom Charts** | `DONE` | `developer` |
| `TASK-05` | `US-09`, `Tech-Spec §2, §4.5` | **Diagnostic Reports (`json`/`md`) & High-Res Screenshot Generation (`docs/04-reviews/screenshots/`)** | `DONE` | `developer` |

---

## Task Specification Details

### `TASK-01` — Docker Infrastructure, Flutter Web Skeleton & Automation Scripts (`scripts/`)
- **Linked Requirements**: `US-01`, `AGENTS.md §1.5`, `Tech-Spec §1, §4.5`
- **Technical Goal**: Establish the 100% Dockerized Flutter Web environment, `pubspec.yaml` (registering `test/fixtures/24915433799.zip` as a bundled asset), strict `analysis_options.yaml`, and reusable shell scripts in `scripts/` so zero tools are ever executed on the host OS.
- **Involved Files / Modules**:
  - `Dockerfile`, `docker-compose.yml`, `.dockerignore`
  - `pubspec.yaml`, `analysis_options.yaml`, `web/index.html`, `web/manifest.json`
  - `scripts/docker-shell.sh`, `scripts/analyze.sh`, `scripts/test.sh`, `scripts/generate-reports.sh`, `scripts/build-and-serve.sh`
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Use an official/proven Flutter SDK base image for build/test and `nginx:alpine` for the production web runtime stage. Keep dependencies in `pubspec.yaml` strictly limited to `archive` and `flutter_lints` (using clean Dart conditional imports for Web `localStorage` and file picking).
  - *Strategic Foresight*: Configure font loading in the test harness so Flutter Golden PNG screenshots render all typography, axis labels, and KPI numbers legibly inside Docker without blank tofu boxes.
- **Technical Acceptance & Clean Code Criteria**:
  - [ ] All scripts in `scripts/` are executable (`chmod +x`) and run cleanly inside Docker.
  - [ ] `scripts/analyze.sh` runs `dart analyze` with zero warnings or errors.
  - [ ] `test/fixtures/24915433799.zip` is declared under `flutter: assets:` in `pubspec.yaml`.

---

### `TASK-02` — Pure-Dart `.fit` & `.zip` Binary Decoder, Scale/Offset Verifier & Hardware Discovery
- **Linked Requirements**: `US-01`, `Domain Guidelines §1.1, §1.2`
- **Technical Goal**: Implement a rock-solid, self-contained Pure-Dart `.fit` and `.zip` binary ingestion layer (`lib/data/fit/`) that extracts `session` (#18), `lap` (#19), `record` (#20), `device_info` (#23), `user_profile` (#3), `zones_target` (#7), and `hrv` (#78) messages from [`test/fixtures/24915433799.zip`](../../test/fixtures/24915433799.zip) and raw `.fit` files with verified scale/offset conversions.
- **Involved Files / Modules**:
  - `lib/data/fit/fit_binary_decoder.dart`
  - `lib/data/fit/fit_field_scaling.dart`
  - `lib/data/fit/activity_ingestor.dart`
  - `lib/domain/models/raw_fit_activity.dart`
  - `test/unit/fit_ingestor_test.dart`
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Decode only the FIT message numbers and fields needed for running telemetry and sensor discovery while safely skipping unknown message definitions and developer fields.
  - *Strategic Foresight*: Return a clean, immutable `RawFitActivity` DTO and hardware sensor metadata list so future file formats or external sensor developer fields can be mapped into `RawFitActivity` without changing a single line of `lib/domain/services/`.
- **Technical Acceptance & Clean Code Criteria**:
  - [ ] Zero Flutter UI imports (`package:flutter/...`) in `lib/data/fit/` and `lib/domain/`.
  - [ ] Parses `test/fixtures/24915433799.zip` in memory and verifies physical ranges on all streams (speed in $\text{m/s}$, distance in $\text{m}$, altitude in $\text{m}$, HR in $\text{bpm}$, total cadence in $\text{SPM} = 2 \times (\text{cadence} + \text{fractional}/128)$, GCT in $\text{ms}$, GCT balance in $\%$, vertical oscillation in $\text{mm}$, step length in $\text{mm}$, power in $\text{W}$).
  - [ ] Positive unit tests AND **counter-tests** in `test/unit/fit_ingestor_test.dart` (corrupted ZIP bytes, ZIP without `.fit`, truncated FIT header, sentinel values `0xFF`/`0xFFFF`/`0xFFFFFFFF`, scale/offset bounds assertions that fail if any field is off by $10\times$).

---

### `TASK-03` — 4-Stage Signal Cleaner, Multi-Profile Biomechanics Engine & 3-Layer Virtual Coach
- **Linked Requirements**: `US-02`, `US-03`, `US-04`, `US-05`, `Domain Guidelines §1.3, §2, §3, §4.1, §4.2`
- **Technical Goal**: Implement the pure-Dart scientific domain engine (`lib/domain/services/`) covering the 4-stage signal hygiene pipeline, Multi-Profile anthropometric/physiological calibration (defaulting to $m = 91.0\text{ kg}, H = 172.0\text{ cm}, L_0 = 80.0\text{ cm}, \text{HR}_{\text{rest}} = 40, \text{HR}_{\text{max}} = 180, \text{LTHR} = 165, v_{\text{LT}} = 4\text{:}35\text{/km}$), all standard & "unheard-of" formulas, 1 km & Lap split calculations, speed-contextualized thresholds, and the 3-Layer Virtual Coach rulebook.
- **Involved Files / Modules**:
  - `lib/domain/models/runner_profile.dart`, `lib/domain/models/sample_point.dart`, `lib/domain/models/split_summary.dart`, `lib/domain/models/coaching_insight.dart`, `lib/domain/models/analyzed_activity.dart`
  - `lib/domain/services/signal_cleaner.dart`
  - `lib/domain/services/biomechanics_engine.dart`
  - `lib/domain/services/durability_engine.dart`
  - `lib/domain/services/split_calculator.dart`
  - `lib/domain/services/threshold_evaluator.dart`
  - `lib/domain/services/virtual_coach.dart`
  - `lib/domain/services/activity_analyzer.dart`
  - `lib/data/repositories/profile_repository.dart`
  - `test/unit/signal_cleaner_test.dart`, `test/unit/biomechanics_engine_test.dart`, `test/unit/durability_and_coach_test.dart`, `test/unit/profile_reactivity_test.dart`
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Pure synchronous functions operating on immutable models. No unnecessary async streams inside math services.
  - *Strategic Foresight*: `ActivityAnalyzer.analyze(RawFitActivity raw, RunnerProfile profile)` must be stateless and repeatable so switching `RunnerProfile` or toggling explicit $L_0 = 80\text{ cm}$ vs Winter $0.53 H$ recomputes the entire `AnalyzedActivity` instantaneously without re-parsing the `.fit` file.
- **Technical Acceptance & Clean Code Criteria**:
  - [ ] Exact implementation of all formulas in Domain Guidelines §1.3, §2.1–2.5, §3.1–3.5, and §4.1–4.2 (including Morin's $F_{\max}, \Delta y_{\text{stance}}, k_{\text{vert}}, \tilde{k}_{\text{vert}}, \Delta L, k_{\text{leg}}, \tilde{k}_{\text{leg}}, k_{\text{vert,sensor}}$, Minetti's 5th-order $C_r(i)$, $\text{GAP}$, $\text{NGP}$, $RE$, $RE_{\text{GAP}}$, $C_{\text{mech}}$, $\text{SEF}$, $\text{PER}$, $\tilde{K}_{\text{leg}}$, $\text{SPM}_{\text{ref}}(v)$, $R_{\text{stance}}$, $\text{ORI}$, post-warmup $H_1/H_2$ $Pa:Hr$ & $Pw:Hr$ decoupling, and Iso-Pace $T_1 \rightarrow T_3$ $\text{BFDI}$).
  - [ ] Comprehensive unit tests + **counter-tests** verifying that changing body mass ($91\text{ kg} \rightarrow 70\text{ kg}$) scales absolute $F_{\max}, k_{\text{vert}}, k_{\text{leg}}, RE$ proportionally while keeping mass-normalized $\tilde{k}_{\text{vert}}, \tilde{k}_{\text{leg}}$ invariant; changing $L_0$ ($80\text{ cm} \rightarrow 91.16\text{ cm}$) updates $\Delta L, k_{\text{leg}}, L_{\text{step}}/L_0, \text{ORI}$; and synthetic overstriding/bounce/asymmetry/drift inputs deterministically trigger Rules 1–5.

---

### `TASK-04` — 4-Tier Dark Laboratory Dashboard, Multi-Profile CRUD UI & 7 Custom Charts
- **Linked Requirements**: `US-01`, `US-03`, `US-05`, `US-06`, `US-07`, `US-08`, `PRD §3`
- **Technical Goal**: Build the complete Flutter Web user interface (`lib/state/`, `lib/ui/`) featuring the high-contrast Dark Sports Lab aesthetic, Top Control Bar (file upload + one-click sample loader + active profile selector), Multi-Profile Manager Modal/Drawer, Tier 1 Executive Summary & 3-Layer Virtual Coach Panel, Tier 2 Synchronized Multi-Metric Time-Series Explorer (Chart 1), Tier 3 Biomechanical Correlation & Durability Suite (Charts 2, 3, 4, 5, 6, 7a), and Tier 4 Per-Kilometer & Lap Heatmap Table (Chart 7b).
- **Involved Files / Modules**:
  - `lib/main.dart`, `lib/state/app_controller.dart`
  - `lib/platform/*`
  - `lib/ui/theme/lab_theme.dart`, `lib/ui/common/*`, `lib/ui/header/*`
  - `lib/ui/tier1_executive/*`, `lib/ui/tier2_timeseries/*`, `lib/ui/tier3_correlations/*`, `lib/ui/tier4_splits/*`, `lib/ui/dashboard_screen.dart`
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Use clean, modular `CustomPainter` widgets with shared coordinate transform helpers rather than heavy external chart packages.
  - *Strategic Foresight*: Wrap each chart in a `RepaintBoundary` and isolate crosshair hover updates via a dedicated `ValueNotifier<int?>` so pointer scrubbing never triggers full-page widget rebuilds.
- **Technical Acceptance & Clean Code Criteria**:
  - [ ] Automatically loads bundled `test/fixtures/24915433799.zip` on startup AND provides a prominent `"Load Sample Run (24915433799.zip)"` button + `.fit`/`.zip` file picker.
  - [ ] Multi-Profile Manager supports Create, Edit, Duplicate, Delete, Switch, and "Import from FIT File" with live recalculation across all 4 Tiers.
  - [ ] All 7 charts (`Chart 1` through `Chart 7b`) render clear titles, units, axes, legends, threshold zones, and data traces with zero layout overflow warnings.

---

### `TASK-05` — Diagnostic Reports (`json`/`md`) & High-Res Screenshot Generation (`docs/04-reviews/screenshots/`)
- **Linked Requirements**: `US-09`, `AGENTS.md §1.6`, `Tech-Spec §2, §4.5`
- **Technical Goal**: Implement the automated report exporter and Golden screenshot test suite so `scripts/generate-reports.sh` populates `docs/04-reviews/screenshots/` with `diagnostic-report.json`, `diagnostic-report.md`, and high-resolution `*.png` screenshots of all dashboard tiers and charts evaluated on `test/fixtures/24915433799.zip` with the Default Reference Runner Profile ($91\text{ kg}, 172\text{ cm}, L_0 = 80\text{ cm}$).
- **Involved Files / Modules**:
  - `lib/domain/services/diagnostic_exporter.dart`
  - `test/reports/diagnostic_report_generator_test.dart`
  - `test/goldens/dashboard_screenshots_test.dart`
  - `docs/04-reviews/screenshots/diagnostic-report.json`
  - `docs/04-reviews/screenshots/diagnostic-report.md`
  - `docs/04-reviews/screenshots/*.png`
- **Technical Acceptance & Clean Code Criteria**:
  - [ ] `diagnostic-report.json` and `diagnostic-report.md` include: File & Session Metadata, Detected Hardware Sensors (`device_info`), Active Runner Profile parameters, Signal Hygiene Stage 1–4 sample counts, Complete Run-Wide Biomechanical & Physiological Summary (mean, std, min, max, p5, p50, p95, status zone), $H_1$ vs $H_2$ Cardiac Drift breakdown, Iso-Pace $T_1$ vs $T_3$ Fatigue Drift breakdown, Pace Bucket table, Auto 1 km Splits & Recorded Laps tables, and Triggered 3-Layer Virtual Coach Prescriptions.
  - [ ] All PNG screenshots in `docs/04-reviews/screenshots/*.png` render legible text, accurate numbers, and rich visual charts at desktop resolution (`1600px` width).


---

## Sprint 2 (`v1.1 Evolution`) Active Tasks

| Task ID | Req. Ref. | Title | Status | Assigned To |
| :--- | :--- | :--- | :--- | :--- |
| `TASK-06` | `US-11`, `Domain §5.1–§5.5`, `Tech-Spec §5.2` | **Session Run-Type Taxonomy, Auto-Detector (`detectDefaultRunType`) & Dynamic Profile+Run-Type Target Engine** | `DONE` | `developer` |
| `TASK-07` | `US-10`, `Domain §5.6–§5.7`, `Tech-Spec §5.1` | **Bilingual Localization Engine (`en` / `it`), Browser Locale Auto-Detection, `localStorage` Persistence & Top-Bar Switcher** | `DONE` | `developer` |
| `TASK-08` | `US-12`, `Domain §5.6`, `Tech-Spec §5.3` | **Tier 4 (`Chart 7B`) 18-Column Header 3-Part Scientific Tooltips & Dynamic Cell Heatmap Coloring** | `DONE` | `developer` |
| `TASK-09` | `US-13`, `US-14`, `Tech-Spec §5.4–§5.5` | **Root-Cause UX Fixes: Non-Blocking Trackpad Scroll Over Tooltips (`US-13`) & Instant Reactive UI Auto-Refresh (`US-14`)** | `DONE` | `developer` |
| `TASK-10` | `US-10`–`US-14`, `AGENTS.md §1.6` | **Sprint 2 Unit/Counter/Widget Test Suite & Updated Diagnostic Reports / Golden Screenshots (`docs/04-reviews/screenshots/`)** | `DONE` | `developer` |

---

## Sprint 2 Task Specification Details

### `TASK-06` — Session Run-Type Taxonomy, Auto-Detector (`detectDefaultRunType`) & Dynamic Profile+Run-Type Target Engine
- **Linked Requirements**: `US-11`, `Domain Guidelines §5.1–§5.5`, `Tech-Spec §5.2`
- **Technical Goal**: Implement the 6 canonical `SessionRunType` categories (`recovery`, `easyAerobic`, `longRun`, `marathonSteady`, `tempoThreshold`, `intervalSpeed`), the deterministic `RunTypeDetector.detectDefaultRunType` decision tree (§5.1.2), the Master Run-Type Scaling Coefficient Matrix (§5.2.1), and all dynamic target/status/score equations (§5.3–§5.5) in pure Dart (`lib/domain/`).
- **Involved Files / Modules**:
  - `lib/domain/models/session_run_type.dart` (new)
  - `lib/domain/models/analyzed_activity.dart` (add `sessionRunType`, `autoDetectedRunType`, `isRunTypeManualOverride`, dynamic target bands)
  - `lib/domain/services/run_type_detector.dart` (new)
  - `lib/domain/services/biomechanics_engine.dart` (update $\text{SPM}_{\text{ref}}(v, L_0, RT)$ and calibrated $\text{ORI}$ per §5.3.4 & §5.3.7)
  - `lib/domain/services/threshold_evaluator.dart` (upgrade all evaluation methods & 4-Pillar/Overall Health Score interpolation per §5.3 & §5.4)
  - `lib/domain/services/virtual_coach.dart` (calibrate Rules 1–5 to `(profile, runType)` + hilly-course $Pa:Hr$ weighting per §5.3.8)
  - `lib/domain/services/activity_analyzer.dart`
  - `lib/state/app_controller.dart`, `lib/ui/header/top_control_bar.dart`, `lib/ui/header/activity_banner.dart`
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep the Master Scaling Matrix as a `const` table directly on `SessionRunType` — zero external config parsing overhead.
  - *Strategic Foresight*: Parameterize `ActivityAnalyzer.analyze(RawFitActivity raw, RunnerProfile profile, {SessionRunType? manualRunType, AppLocale locale = AppLocale.en})` so switching Run Type or Profile recomputes all targets, scores, and coaching cards in `< 15 ms`.
- **Technical Acceptance & Clean Code Criteria**:
  - [x] Zero Flutter UI imports in `lib/domain/`.
  - [x] `24915433799.zip` + Default Reference Profile ($91\text{ kg}, 172\text{ cm}, L_0 = 80\text{ cm}, \text{LTHR} = 165, \text{Pace}_{\text{LT}} = 4\text{:}35\text{/km}$) auto-detects as `SessionRunType.longRun` and reproduces every status classification in the Domain Expert's Worked Numerical Verification Table (§5.5): `Pace/GAP` = `Optimal`, `HR` (`153.6 bpm`) = `Monitor`, `Power` (`395.6 W`) = `Optimal`, `RE_GAP` (`0.75 kg/N` Garmin) = `Optimal`, `Cadence` (`178.4 spm`) = `Optimal`, `Step Length` (`1.07 m`) = `Optimal`, `GCT` (`259.7 ms`) = `Monitor`, `Flight Time` (`76.9 ms`) = `Optimal`, `Duty Factor` (`77.2%`) = `Monitor`, `k_leg` (`10.81 kN/m`) = `Optimal`, `k_vert` (`33.98 kN/m`) = `Optimal`, `Vert. Osc.` (`7.40 cm`) = `Optimal`, `Vert. Ratio` (`6.72%`) = `Optimal`, `ORI` (`~12.4`) = `Optimal`, `GCT Balance` (`49.3%`) = `Optimal`, `Pa:Hr` (`4.20%`) = `Optimal`, `BFDI` (`0.9`) = `Optimal`.
  - [x] Top Control Bar / Activity Banner includes the interactive `SessionRunType` dropdown, `Auto-Detected` vs. `Manual Override` badge, and one-click `Reset to Auto` button.

---

### `TASK-07` — Bilingual Localization Engine (`en` / `it`), Browser Locale Auto-Detection, `localStorage` Persistence & Top-Bar Switcher
- **Linked Requirements**: `US-10`, `Domain Guidelines §5.6–§5.7`, `Tech-Spec §5.1`
- **Technical Goal**: Implement full English (`en`) and Italian (`it`) localization across 100% of the application with startup resolution (`localStorage['run_analyzer.preferred_locale_v1']` $\rightarrow$ browser/system locale $\rightarrow$ `'en'`) and a segmented `EN` | `IT` switcher in the Top Control Bar.
- **Involved Files / Modules**:
  - `lib/domain/models/app_locale.dart` (new)
  - `lib/l10n/app_strings.dart` (new)
  - `lib/domain/services/virtual_coach.dart` (bilingual `en`/`it` strengths & Rules 1–5 per §4.2 & §5.7.C)
  - `lib/state/app_controller.dart`
  - All widgets in `lib/ui/header/`, `lib/ui/tier1_executive/`, `lib/ui/tier2_timeseries/`, `lib/ui/tier3_correlations/`, `lib/ui/tier4_splits/`, `lib/ui/common/`, and `lib/ui/dashboard_screen.dart`
- **Technical Acceptance & Clean Code Criteria**:
  - [x] Startup checks `run_analyzer.preferred_locale_v1` in `StorageAdapter`; if absent, checks system/browser language code (`'it'` $\rightarrow$ `AppLocale.it`, else `AppLocale.en`).
  - [x] Toggling `EN` | `IT` in `TopControlBar` persists the choice to `run_analyzer.preferred_locale_v1` and immediately translates every header, badge, KPI card, tooltip, Virtual Coach card, chart title/subtitle/legend/axis, Tier 4 column header/tooltip, and Profile Manager Modal without reloading the page.

---

### `TASK-08` — Tier 4 (`Chart 7B`) 18-Column Header 3-Part Scientific Tooltips & Dynamic Cell Heatmap Coloring
- **Linked Requirements**: `US-12`, `Domain Guidelines §5.6`, `Tech-Spec §5.3`
- **Technical Goal**: Equip all 18 column headers of `SplitsHeatmapTable` (`Chart 7B`) with interactive 3-section scientific tooltips (`1. What It Is / Cos'è`, `2. Running Impact / Impatto sulla Corsa`, `3. Your Dynamic Target / Il Tuo Target Dinamico`) live-interpolated for the active `RunnerProfile` and `SessionRunType`, and update all table cells to use the dynamic threshold engine.
- **Involved Files / Modules**:
  - `lib/domain/services/split_tooltip_builder.dart` (new)
  - `lib/ui/common/metric_tooltip.dart`
  - `lib/ui/tier4_splits/splits_heatmap_table.dart`
- **Technical Acceptance & Clean Code Criteria**:
  - [x] Every single one of the 18 columns in `SplitsHeatmapTable` renders a localized header with an `ⓘ` indicator and interactive 3-part scientific popover matching Domain Guidelines §5.6 verbatim in both `en` and `it`.
  - [x] Section 3 (`Your Dynamic Target` / `Il Tuo Target Dinamico`) dynamically interpolates the active Runner Profile's name, mass ($m$), leg length ($L_0$), LTHR, threshold pace, and active `SessionRunType` target ranges.

---

### `TASK-09` — Root-Cause UX Fixes: Non-Blocking Trackpad Scroll Over Tooltips (`US-13`) & Instant Reactive UI Auto-Refresh (`US-14`)
- **Linked Requirements**: `US-13`, `US-14`, `Tech-Spec §5.4–§5.5`
- **Technical Goal**: Eliminate both client-reported UX bugs by (1) replacing blocking `Tooltip` widgets with a pointer-transparent `OverlayPortal` + `IgnorePointer` tooltip architecture that never intercepts `PointerScrollEvent`, and (2) fixing `CustomPainter.shouldRepaint`, `ProfileManagerModal` controller/input handling, `analysisRevision` widget keying, and Web file upload reactivity.
- **Involved Files / Modules**:
  - `lib/ui/common/metric_tooltip.dart`
  - `lib/ui/dashboard_screen.dart`
  - `lib/state/app_controller.dart`
  - `lib/ui/header/profile_manager_modal.dart`
  - `lib/platform/file_picker_adapter_web.dart`
  - `lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`
  - `lib/ui/tier3_correlations/*.dart`
- **Technical Acceptance & Clean Code Criteria**:
  - [x] Hovering over any KPI card, Pillar gauge, or Tier 4 column header tooltip while sending `PointerScrollEvent` (two-finger trackpad scroll / mouse wheel) scrolls `DashboardScreen`'s main vertical `SingleChildScrollView` smoothly without any blockage.
  - [x] Uploading a `.fit`/`.zip` file or clicking `"Load Sample Run"` immediately updates all 4 tiers and charts.
  - [x] Creating, editing (including comma decimals or `mm:ss` threshold pace), duplicating, deleting, or switching a profile in `ProfileManagerModal` immediately updates all KPIs, Health Scores, Virtual Coach cards, Charts 1–7a, and Chart 7b cells/tooltips in real time.

---

### `TASK-10` — Sprint 2 Unit/Counter/Widget Test Suite & Updated Diagnostic Reports / Golden Screenshots (`docs/04-reviews/screenshots/`)
- **Linked Requirements**: `US-10`–`US-14`, `AGENTS.md §1.6`
- **Technical Goal**: Write comprehensive positive unit tests, counter-tests, and widget tests for all Sprint 2 features (`RunTypeDetector`, `DynamicTargetEngine` Worked Verification Table §5.5, `AppLocale` resolution & `en`/`it` translations, 18-column `SplitTooltipBuilder`, trackpad `PointerScrollEvent` propagation over active tooltips, and reactive UI auto-refresh on file upload & profile edit), and regenerate `diagnostic-report.json`, `diagnostic-report.md`, and all `*.png` screenshots inside Docker.
- **Involved Files / Modules**:
  - `test/unit/run_type_and_dynamic_targets_test.dart` (new)
  - `test/unit/localization_and_tooltips_test.dart` (new)
  - `test/widget/ux_scroll_and_reactivity_test.dart` (new)
  - `lib/domain/services/diagnostic_exporter.dart` (include `autoDetectedRunType`, `activeRunType`, and dynamic target bands in exported JSON/MD)
  - `test/reports/diagnostic_report_generator_test.dart`
  - `test/goldens/dashboard_screenshots_test.dart`
  - `docs/04-reviews/screenshots/*`
- **Technical Acceptance & Clean Code Criteria**:
  - [x] `scripts/analyze.sh` passes with 0 warnings and 0 errors inside Docker.
  - [x] `scripts/test.sh` passes 100% of unit, counter, and widget tests inside Docker.
  - [x] `scripts/generate-reports.sh` updates `diagnostic-report.json`, `diagnostic-report.md`, and all `docs/04-reviews/screenshots/*.png` inside Docker reflecting the calibrated Sprint 2 (`v1.1`) metrics, `long_run` auto-detection, and UI enhancements.


---

## Sprint 3 (`v1.2 Evolution`) Active Tasks

| Task ID | Req. Ref. | Title | Status | Assigned To |
| :--- | :--- | :--- | :--- | :--- |
| `TASK-11` | `US-15`, `Domain §6.1`, `Tech-Spec §6.1` | **Tier 1 KPI Cards (16) & Health Pillar Gauges (5): Full 3-Zone Threshold Breakdown, Calibration Drivers & `Peak vGRF`/`SEF` Evaluators** | `DONE` | `developer` |
| `TASK-12` | `US-16`, `Domain §6.2`, `Tech-Spec §6.1–§6.2` | **Tier 4 (`Chart 7B`) 18-Column Tooltips: `UnconstrainedBox` Multi-Line Wrapping Fix, Viewport Clamping & Full 3-Zone Breakdown** | `DONE` | `developer` |
| `TASK-13` | `US-17`, `Domain §6.3`, `Tech-Spec §6.3` | **Educational "How to Read This Chart" (`ⓘ`) 3-Section Tooltips Across All 10 Panels & Charts (`Tiers 1–4`)** | `DONE` | `developer` |
| `TASK-14` | `US-18`, `US-19`, `Tech-Spec §6.4` | **Uniform 4-Tier Section Banners (`TIER 1`–`TIER 4`), `SectionCard` Tier Badges & Untruncated Top-Bar Dropdown Menus** | `DONE` | `developer` |
| `TASK-15` | `US-15`–`US-19`, `AGENTS.md §1.6` | **Sprint 3 Unit/Widget/Layout Verification Tests & Updated Diagnostic Reports / Golden Screenshots (`docs/04-reviews/screenshots/`)** | `DONE` | `developer` |

---

## Sprint 3 Task Specification Details

### `TASK-11` — Tier 1 KPI Cards (16) & Health Pillar Gauges (5): Full 3-Zone Threshold Breakdown, Calibration Drivers & `Peak vGRF`/`SEF` Evaluators
- **Linked Requirements**: `US-15`, `Domain Guidelines §6.1.1–§6.1.2`, `Tech-Spec §6.1`
- **Technical Goal**: Formalize the 3-zone evaluators for `Peak vGRF` ($F_{\max}$) and `Stance Elastic Fraction` ($\text{SEF}\%$) in `ThresholdEvaluator`, create the pure-Dart `KpiTooltipBuilder` (`lib/domain/services/kpi_tooltip_builder.dart`), and upgrade all 16 KPI Cards in `KpiCardsGrid` and the Overall + 4 Pillar gauges in `HealthScorePanel` so hovering any gauge or KPI card displays: (1) Definition & Formula, (2) Running Impact, (3) 🟢 `Optimal` / 🟡 `Monitor` / 🔴 `Action Needed` ranges, and (4) ⚙️ `Calibration Drivers` (`Determinato da`).
- **Involved Files / Modules**:
  - `lib/domain/services/threshold_evaluator.dart` (add `getPeakForceBwBand`, `getPeakForceNBand`, `evaluatePeakForceBw`, `getSefBand`, `evaluateStanceElasticFraction`)
  - `lib/domain/services/kpi_tooltip_builder.dart` (new)
  - `lib/ui/common/metric_tooltip.dart` (upgrade `MetricTooltip` to render the 3-zone breakdown & calibration drivers)
  - `lib/ui/tier1_executive/kpi_cards_grid.dart`
  - `lib/ui/tier1_executive/health_score_panel.dart`
- **Technical Acceptance & Clean Code Criteria**:
  - [x] Zero Flutter UI imports in `lib/domain/`.
  - [x] `Peak vGRF` and `SEF` KPI cards use `evaluator.evaluatePeakForceBw` and `evaluator.evaluateStanceElasticFraction` instead of hardcoded `MetricStatusZone.optimal`.
  - [x] All 16 KPI cards and all 5 Health Score / Pillar gauges display the 3-zone (`Optimal`, `Monitor`, `Action Needed`) ranges and `Calibration Drivers` in both `en` and `it` matching Domain Guidelines §6.1.2.

---

### `TASK-12` — Tier 4 (`Chart 7B`) 18-Column Tooltips: `UnconstrainedBox` Multi-Line Wrapping Fix, Viewport Clamping & Full 3-Zone Breakdown
- **Linked Requirements**: `US-16`, `Domain Guidelines §6.2`, `Tech-Spec §6.1–§6.2`
- **Technical Goal**: Fix the `DataTable` narrow-column constraint inheritance bug in `ScientificHeaderTooltip` by wrapping the `OverlayPortal` follower child in `UnconstrainedBox` + `SizedBox(width: 340)` with dynamic viewport edge clamping, and upgrade all 18 columns in `SplitTooltipBuilder` to include explicit 🟢 `Optimal`, 🟡 `Monitor`, 🔴 `Action Needed`, and ⚙️ `Calibration Drivers` fields.
- **Involved Files / Modules**:
  - `lib/domain/services/split_tooltip_builder.dart`
  - `lib/ui/common/metric_tooltip.dart`
  - `lib/ui/tier4_splits/splits_heatmap_table.dart`
- **Technical Acceptance & Clean Code Criteria**:
  - [x] `ScientificHeaderTooltip` wraps `ScientificTooltipCard` in `UnconstrainedBox` + `SizedBox(width: 340)` and dynamically clamps horizontal offset via `RenderBox.localToGlobal` + `MediaQuery.sizeOf(context)` so the tooltip is always `340px` wide, wraps all text onto multiple lines (`softWrap: true`), and never clips outside the viewport on any column (`0` through `17`).
  - [x] Every `SplitColumnTooltipSpec` exposes `optimalRange`, `monitorRange`, `actionNeededRange`, and `calibrationDrivers` per Domain Guidelines §6.2 in both `en` and `it`, rendered with color-coded zone rows inside `ScientificTooltipCard`.

---

### `TASK-13` — Educational "How to Read This Chart" (`ⓘ`) 3-Section Tooltips Across All 10 Panels & Charts (`Tiers 1–4`)
- **Linked Requirements**: `US-17`, `Domain Guidelines §6.3`, `Tech-Spec §6.3`
- **Technical Goal**: Create `ChartReadingGuideBuilder` (`lib/domain/services/chart_reading_guide_builder.dart`) implementing all 10 bilingual 3-section chart/panel guides from Domain Guidelines §6.3, and integrate a non-blocking `ChartInfoTooltip` (`ⓘ How to read` / `ⓘ Come leggere`) into `SectionCard` across Tiers 1, 2, 3, and 4.
- **Involved Files / Modules**:
  - `lib/domain/services/chart_reading_guide_builder.dart` (new)
  - `lib/ui/common/metric_tooltip.dart` (add `ChartInfoTooltip`)
  - `lib/ui/common/section_card.dart`
  - `lib/ui/tier1_executive/health_score_panel.dart`, `lib/ui/tier1_executive/virtual_coach_panel.dart`
  - `lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`
  - `lib/ui/tier3_correlations/*.dart` (all 6 correlation/durability charts)
  - `lib/ui/tier4_splits/splits_heatmap_table.dart`
- **Technical Acceptance & Clean Code Criteria**:
  - [x] All 10 `SectionCard` instances (`HealthScorePanel`, `VirtualCoachPanel`, `SynchronizedExplorerChart`, `StiffnessScatterChart`, `GaitDutyRibbonChart`, `GctAsymmetryChart`, `AerobicDecouplingChart`, `PaceBucketProfileChart`, `FatigueDriftRadarChart`, `SplitsHeatmapTable`) display the interactive `ⓘ How to read` / `ⓘ Come leggere` trigger and render the 3-section guide (`1. What It Shows`, `2. How to Read It`, `3. Target & Interpretation`) with live-interpolated profile/run-type targets.

---

### `TASK-14` — Uniform 4-Tier Section Banners (`TIER 1`–`TIER 4`), `SectionCard` Tier Badges & Untruncated Top-Bar Dropdown Menus
- **Linked Requirements**: `US-18`, `US-19`, `Tech-Spec §6.4`
- **Technical Goal**: Add uniform `TierSectionHeader` banners (`TIER 1`, `TIER 2`, `TIER 3`, `TIER 4`) in `DashboardScreen` plus `tierBadge` chips in `SectionCard`, and refactor both `DropdownButton`s in `TopControlBar` (`SessionRunType` and `RunnerProfile`) to use `selectedItemBuilder` while removing narrow `ConstrainedBox` truncation from open popup menu items.
- **Involved Files / Modules**:
  - `lib/ui/common/section_card.dart`
  - `lib/ui/dashboard_screen.dart`
  - `lib/ui/header/top_control_bar.dart`
  - `lib/l10n/app_strings.dart`
- **Technical Acceptance & Clean Code Criteria**:
  - [x] `DashboardScreen` renders uniform `TIER 1`, `TIER 2`, `TIER 3`, and `TIER 4` section banners and `SectionCard` badges in both `en` and `it`.
  - [x] Opening the `SessionRunType` dropdown or `RunnerProfile` dropdown in `TopControlBar` displays every menu option in full without `TextOverflow.ellipsis` truncation, while `selectedItemBuilder` keeps the closed top bar compact and overflow-free.

---

### `TASK-15` — Sprint 3 Unit/Widget/Layout Verification Tests & Updated Diagnostic Reports / Golden Screenshots (`docs/04-reviews/screenshots/`)
- **Linked Requirements**: `US-15`–`US-19`, `AGENTS.md §1.6`
- **Technical Goal**: Write unit, counter, and widget tests verifying the 3-zone KPI/Pillar/Split tooltips, `Peak vGRF` and `SEF` 3-zone evaluators, `UnconstrainedBox` `340px` tooltip layout width inside `DataTable`, all 10 `ChartReadingGuideBuilder` specs, uniform `TIER 1`–`TIER 4` headers, and untruncated `TopControlBar` dropdown popup items; regenerate `diagnostic-report.json`, `diagnostic-report.md`, and all Golden PNG screenshots inside Docker.
- **Involved Files / Modules**:
  - `test/unit/localization_and_tooltips_test.dart`
  - `test/widget/ux_scroll_and_reactivity_test.dart`
  - `test/goldens/dashboard_screenshots_test.dart`
  - `docs/04-reviews/screenshots/*`
- **Technical Acceptance & Clean Code Criteria**:
  - [x] `./scripts/analyze.sh` passes with 0 errors and 0 warnings inside Docker.
  - [x] `./scripts/test.sh` passes 100% of unit, counter, widget, and golden tests inside Docker (including an explicit widget layout assertion that `ScientificTooltipCard` inside `SplitsHeatmapTable` renders with `size.width == 340.0` and zero overflow).
  - [x] `./scripts/generate-reports.sh` updates `diagnostic-report.json`, `diagnostic-report.md`, and all screenshots (`01` through `09`, with `09-tier4-column-tooltip-preview.png` demonstrating the `340px` multi-line 3-zone tooltip and `01`/`08` showing the uniform `TIER 1`–`TIER 4` headers and `ⓘ How to read` badges).
