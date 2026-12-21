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


---

## Sprint 4 (`v1.3 Evolution`) Active Tasks

| Task ID | Req. Ref. | Title | Status | Assigned To |
| :--- | :--- | :--- | :--- | :--- |
| `TASK-16` | `US-20`, `US-24`, `Domain §7.1`, `Tech-Spec §7.2` | **FIT Structured Workout Parser (`workout` #26, `workout_step` #27, `lap` #19 phase/index/startTime), Dual Sample Asset Bundling & Zero-Value Sentinel Verification** | `DONE` | `developer` |
| `TASK-17` | `US-20`, `US-21`, `Domain §7.1–§7.2`, `Tech-Spec §7.3` | **Trim Domain Models (`ActivityTrimRange`, `TrimMode`, `TrimDetectionResult`, `LapPhase`) & Pure-Dart `TrimDetectorService` (Explicit FIT + Dual-Signal Heuristic + Anti-Fatigue Guard)** | `DONE` | `developer` |
| `TASK-18` | `US-23`, `US-24`, `Domain §7.3–§7.4`, `Tech-Spec §7.4–§7.5` | **Trimmed Analysis Pipeline (`PreparedRawActivity`, Re-Zeroed Coordinates, Strict Real/Partial-Lap `SplitCalculator`, Adaptive Gate & `Work-Bout Pa:Hr`, Structured `RunTypeDetector`) & Reactive `AppController`** | `DONE` | `developer` |
| `TASK-19` | `US-20`–`US-24`, `PRD §7.1`, `Domain §7.5`, `Tech-Spec §7.5` | **Sprint 4 Laboratory UI: Collapsible `ActivityTrimPanel` (GAP+HR Sparkline, Lap Phase Ribbon & Free-Range Dual Sliders), Suggestion Banner, Dual `Samples ▾` Menu, Tier 4 Partial-Lap Cells, Chart 5 Badges & `en`/`it` Glossary** | `DONE` | `developer` |
| `TASK-20` | `US-20`–`US-24`, `AGENTS.md §1.6`, `Tech-Spec §7.6` | **Sprint 4 Unit/Counter/Widget Test Suite (HR-Target, Anti-Fatigue Guard, Mid-Lap Alignment & Regression Tests), Dual-Fixture Diagnostic Reports & Golden Screenshots in Docker** | `DONE` | `developer` |

---

## Sprint 4 Task Specification Details

### `TASK-16` — FIT Structured Workout Parser (`workout` #26, `workout_step` #27, `lap` #19 phase/index/startTime), Dual Sample Asset Bundling & Zero-Value Sentinel Verification
- **Linked Requirements**: `US-20`, `US-24`, `Domain Guidelines §7.1`, `Tech-Spec §7.2`
- **Technical Goal**: Extend the pure-Dart FIT binary ingestion layer to decode structured workout metadata (`workout` #26, `workout_step` #27) and full `lap` (#19) identity/phase/timestamp fields (`message_index` #254, `start_time` #2, `timestamp` #253 as `endTime`, `intensity` #23, `lap_trigger` #24, `wkt_step_index` #71), bundle `test/fixtures/25271317917.zip` in `pubspec.yaml`, and lock zero-value sentinel integrity.
- **Involved Files / Modules**:
  - `pubspec.yaml` (register `test/fixtures/25271317917.zip` under `flutter: assets:`)
  - `lib/domain/models/raw_fit_activity.dart` (add `WorkoutTargetModality`, `LapPhase`, `RawWorkout`, `RawWorkoutStep`; extend `RawLap` and `RawFitActivity`)
  - `lib/data/fit/activity_ingestor.dart` (dispatch global msgs `26` & `27`; fix `_parseLap` `#2`/`#253`/`#254`/`#23`/`#24`/`#71`)
  - `lib/data/fit/fit_field_scaling.dart` (verify `isInvalidSentinel` zero-value safety for `uint16` #132 and `enum` #0)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Decode only the canonical FIT fields listed in Domain Guidelines §7.1.1; keep all new `RawLap`/`RawFitActivity` constructor parameters optional so zero existing callers break.
  - *Strategic Foresight*: Extract `WorkoutTargetModality` strictly from active steps (`intensity == 0`) while keeping phase detection 100% modality-agnostic across Pace, HR, Power, Cadence, Open, and Mixed workouts.
- **Technical Acceptance & Clean Code Criteria**:
  - [x] Zero Flutter UI imports in `lib/data/fit/` and `lib/domain/`.
  - [x] `FitFieldScaling.isInvalidSentinel(132, 0)` and `isInvalidSentinel(0, 0)` return `false`; `0xFFFF` and `0xFF` return `true`.
  - [x] Ingesting `test/fixtures/25271317917.zip` yields `workout.name == '4x1600m Threshold'`, `5` `workoutSteps`, `workoutTargetModality == WorkoutTargetModality.pace`, `10` laps with Lap 1 `intensity == 2` (`wktStepIndex == 0`), Lap 9 `intensity == 3` (`wktStepIndex == 4`), Lap 10 `intensity == 3` (`lapTrigger == 7`), and accurate `startTime`/`endTime` timestamps.

---

### `TASK-17` — Trim Domain Models (`ActivityTrimRange`, `TrimMode`, `TrimDetectionResult`, `LapPhase`) & Pure-Dart `TrimDetectorService` (Explicit FIT + Dual-Signal Heuristic + Anti-Fatigue Guard)
- **Linked Requirements**: `US-20`, `US-21`, `Domain Guidelines §7.1–§7.2`, `Tech-Spec §7.3`
- **Technical Goal**: Create the pure-Dart trim domain models and implement `TrimDetectorService` covering canonical raw-lap boundary resolution, $O(\log N)$ distance-to-time range projection, explicit FIT warm-up/cool-down detection (with post-cooldown trailing micro-lap absorption and core-block safety guardrail), and the 30s-binned dual-signal (GAP + HR) heuristic estimator with mandatory Anti-Fatigue Guard.
- **Involved Files / Modules**:
  - `lib/domain/models/activity_trim.dart` (new: `TrimMode`, `TrimConfidence`, `TrimReason`, `ResolvedRawLap`, `ActivityTrimRange`, `TrimDetectionResult`, `FullRunSparklinePoint`, `PreparedRawActivity`)
  - `lib/domain/services/biomechanics_engine.dart` (extract clean static `computeGapSpeed(double speedMs, double gradePercent)` helper shared with `TrimDetectorService`)
  - `lib/domain/services/trim_detector_service.dart` (new)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Pure synchronous deterministic Dart math with zero UI imports or async streams.
  - *Strategic Foresight*: Share `projectRangeFromDistance` between `TrimDetectorService`, `AppController`, and `ActivityTrimPanel` drag preview so distance $\leftrightarrow$ time projection is identical everywhere.
- **Technical Acceptance & Clean Code Criteria**:
  - [x] On `25271317917.zip`, `TrimDetectorService.detect` returns `TrimMode.autoExplicitFit` excluding Lap 1 (`~1.91 km`) and Laps 9–10 (`~2.28 km`), retaining Laps 2–8 (`~7.91 km`, `~65.4%`).
  - [x] On `24915433799.zip`, `TrimDetectorService.detect` returns `TrimMode.suggestedHeuristic` suggesting leading warm-up `~1.0–1.2 km` (`TrimConfidence.high`) and **no cool-down** (`hasHeuristicCooldown == false`, Anti-Fatigue Guard rejecting Laps 28–29).
  - [x] Enforces all §7.1.3 and §7.2.2 guardrails (modality-agnostic explicit detection, trailing doorstep micro-lap absorption, core-block preservation, 2-bin hysteresis, kinematic-only HR-absent fallback).

---

### `TASK-18` — Trimmed Analysis Pipeline (`PreparedRawActivity`, Re-Zeroed Coordinates, Strict Real/Partial-Lap `SplitCalculator`, Adaptive Gate & `Work-Bout Pa:Hr`, Structured `RunTypeDetector`) & Reactive `AppController`
- **Linked Requirements**: `US-23`, `US-24`, `Domain Guidelines §7.3–§7.4`, `Tech-Spec §7.4–§7.5`
- **Technical Goal**: Upgrade `ActivityAnalyzer`, `SamplePoint`, `SplitSummary`, `SplitCalculator`, `DurabilityEngine`, `RunTypeDetector`, `AnalyzedActivity`, and `AppController` so full-run cleaning runs once (`PreparedRawActivity`), trimming slices & re-zeros coordinates cleanly to `0.00 km` / `00:00` in `< 15 ms`, real FIT laps keep immutable `Lap N` identity + shifted spans + `Partial` flags + strict in-range 18-column recalculation, decoupling applies the Adaptive Warm-Up Gate ($G_{\text{eff}}$) and `Work-Bout Pa:Hr` isolation, `T1`/`T3` re-anchor dynamically, structured workouts classify accurately via Rules `0A`/`0B`, and `AppController` exposes dual-sample loading + reactive trim state.
- **Involved Files / Modules**:
  - `lib/domain/models/sample_point.dart` (add `rawDistanceM`)
  - `lib/domain/models/split_summary.dart` (add `originalLapIndex`, `originalDistanceM`, `isPartialStart`, `isPartialEnd`, `isPartial`, `lapPhase`)
  - `lib/domain/models/analyzed_activity.dart` (add trim metadata, `effectiveWarmupGateSec`, `isWorkBoutDecoupling`, `isShortDecouplingWindow`, `t1StartFrac`..`t3EndFrac`)
  - `lib/domain/services/split_calculator.dart` (real-lap intersection, immutable `Lap N`, `5 m` partial tolerance, strict in-range aggregation, re-zeroed `Auto 1 km Splits`)
  - `lib/domain/services/durability_engine.dart` (parameterized `T1`/`T3` fractions, `Work-Bout Pa:Hr` metadata)
  - `lib/domain/services/run_type_detector.dart` (Structured Active-Bout Rules `0A`/`0B`/`0C`)
  - `lib/domain/services/activity_analyzer.dart` (`prepare` + `analyzePrepared` + backward-compatible `analyze`)
  - `lib/state/app_controller.dart` (`SampleFixtureId`, dual `loadSampleActivity`, trim state & actions, manual `SessionRunType` override preservation)
- **Technical Acceptance & Clean Code Criteria**:
  - [x] Untrimmed `24915433799.zip` reproduces 100% identical Sprint 1–3 metrics, `longRun` classification, `G_eff = 600 s`, and `T1 [10–35%]` / `T3 [70–95%]`.
  - [x] Auto-trimmed `25271317917.zip` starts at `0.00 km` / `00:00`, preserves `Lap 2` through `Lap 8` with shifted ranges and phase tags, sets `G_eff = 0 s`, `isWorkBoutDecoupling = true`, `T1 [0–33%]` / `T3 [67–100%]`, and auto-classifies as `SessionRunType.tempoThreshold`.
  - [x] Manual trim cutting mid-lap retains immutable `Lap N`, sets `isPartialStart` / `isPartialEnd`, shifts `startDistanceM` / `endDistanceM`, and recalculates all 18 columns strictly from in-range active samples.

---

### `TASK-19` — Sprint 4 Laboratory UI: Collapsible `ActivityTrimPanel` (GAP+HR Sparkline, Lap Phase Ribbon & Free-Range Dual Sliders), Suggestion Banner, Dual `Samples ▾` Menu, Tier 4 Partial-Lap Cells, Chart 5 Badges & `en`/`it` Glossary
- **Linked Requirements**: `US-20`–`US-24`, `PRD §7.1`, `Domain Guidelines §7.5`, `Tech-Spec §7.5`
- **Technical Goal**: Build the complete Sprint 4 dark-laboratory trimming UI with 60 FPS drag preview, pointer-transparent tooltips (`US-13`), untruncated dual sample menu (`US-19`), Tier 4 real/partial-lap badges & shifted spans, Chart 5 & Tier 1 Adaptive Gate / `Work-Bout Pa:Hr` badges, and 100% English/Italian localization.
- **Involved Files / Modules**:
  - `lib/l10n/app_strings.dart` (all 31 canonical §7.5 trimming strings + dual sample labels)
  - `lib/ui/header/activity_trim_panel.dart` (new: collapsible strip, status pills, workout & modality chips, inline Heuristic Suggestion Banner, `CustomPaint` GAP+HR sparkline + FIT lap phase ribbon + continuous `RangeSlider` with zero lap snapping, 3-part live readout bar)
  - `lib/ui/header/activity_banner.dart` (synchronized `Core: X / Y km (Z%)` inline trim badge + optional `wkt_name` chip)
  - `lib/ui/header/top_control_bar.dart` (replace single sample button with untruncated `Samples ▾` / `Esempi ▾` `PopupMenuButton<SampleFixtureId>`)
  - `lib/ui/dashboard_screen.dart` (mount `ActivityTrimPanel` above `TIER 1` and dual sample quick-load buttons in Empty State)
  - `lib/ui/tier4_splits/splits_heatmap_table.dart` (`FIT Laps` immutable `Lap N`, shifted span, FIT phase pill, amber `Partial`/`Parziale` pill with pointer-transparent `MetricTooltip`)
  - `lib/ui/tier3_correlations/aerobic_decoupling_chart.dart` & `lib/ui/tier1_executive/kpi_cards_grid.dart` (Adaptive Warm-Up Gate, `Work-Bout Pa:Hr`, and `Short Window (< 10 min)` badges)
- **Technical Acceptance & Clean Code Criteria**:
  - [x] Free-range dual sliders move continuously (`0.01 km` precision, minimum core gap $\min(200\text{ m}, D_{\text{raw,total}})$) with zero lap snapping and 60 FPS preview before `onChangeEnd` recompute.
  - [x] Hovering any badge/tooltip inside `ActivityTrimPanel` or Tier 4 `Partial` pills never traps `PointerScrollEvent` (`US-13`).
  - [x] `Samples ▾` (`Esempi ▾`) popup menu displays full untruncated labels for both fixtures (`US-19`) and switches seamlessly.
  - [x] 100% bilingual (`EN` / `IT`) coverage matching Domain Guidelines §7.5 verbatim.

---

### `TASK-20` — Sprint 4 Unit/Counter/Widget Test Suite (HR-Target, Anti-Fatigue Guard, Mid-Lap Alignment & Regression Tests), Dual-Fixture Diagnostic Reports & Golden Screenshots in Docker
- **Linked Requirements**: `US-20`–`US-24`, `AGENTS.md §1.6`, `Tech-Spec §7.6`
- **Technical Goal**: Deliver exhaustive automated unit tests, counter-tests, widget interaction tests, updated dual-fixture diagnostic reports (`diagnostic-report.json` & `diagnostic-report.md`), and high-resolution Sprint 4 Golden PNG screenshots executed strictly inside Docker.
- **Involved Files / Modules**:
  - `test/unit/fit_ingestor_test.dart` (zero-value sentinel tests + `25271317917.zip` structured workout assertions)
  - `test/unit/activity_trimming_test.dart` (new: explicit FIT, HR-targeted counter-test, trailing micro-lap absorption, core-block guardrail, heuristic estimation, Anti-Fatigue Guard counter-test, genuine cool-down test, mid-lap partial-lap alignment counter-test proving `Lap 5` at `5 km` shifts to `2 km` after `3 km` trim + 18-column strict in-range recalculation, Adaptive Gate + `Work-Bout Pa:Hr` + `T1`/`T3` re-anchoring, structured `RunTypeDetector`, manual override preservation, Sprint 1–3 regression invariance)
  - `test/widget/activity_trimming_widget_test.dart` (new: `ActivityTrimPanel` flows, suggestion banner Apply/Dismiss, `Samples ▾` switching, Tier 4 `Partial` badge & `US-13` scroll propagation, `IT` translation)
  - `lib/domain/services/diagnostic_exporter.dart` (export trim metadata, detection results, real laps with `originalLapIndex`/`isPartial`/`lapPhase`, Adaptive Gate, `Work-Bout Pa:Hr`)
  - `test/reports/diagnostic_report_generator_test.dart` (dual-fixture quantitative verification for `24915433799.zip` + `25271317917.zip`, untrimmed vs trimmed + mid-lap partial-lap table)
  - `test/goldens/dashboard_screenshots_test.dart` (add Sprint 4 screenshots `10`–`14`)
  - `docs/04-reviews/screenshots/*`
- **Technical Acceptance & Clean Code Criteria**:
  - [x] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [x] `./scripts/test.sh` passes `100%` of unit, counter, widget, and regression tests inside Docker.
  - [x] `./scripts/generate-reports.sh` updates `diagnostic-report.json`, `diagnostic-report.md`, and all Golden PNG screenshots (`01`–`14`) inside Docker cleanly.


---

## Sprint 5 (`v1.4 Evolution`) Active Tasks

| Task ID | Req. Ref. | Title | Status | Assigned To |
| :--- | :--- | :--- | :--- | :--- |
| `TASK-21` | `US-25`, `US-27`, `US-28`, `Domain §8.1`, `Tech-Spec §8.1` | **Pure-Dart Editable Lap Models (`EditableLap`, `LapSource`) & `LapEditorService` (`fromFitLaps`, `fromAuto1Km` + `< 50 m` Absorption, Clamped Split/Merge/Move & `detectPhaseTrimRange`)** | `DONE` | `developer` |
| `TASK-22` | `US-25`, `US-28`, `US-29`, `Domain §8.2–§8.3`, `Tech-Spec §8.2` | **Unified Analysis Pipeline (`SplitCalculator.computeEditableLapsForTrim`, `ActivityAnalyzer`, `AnalyzedActivity.trimmedLaps`, Manual Phase Activation & `Apply Phase Trim` Gate) & Reactive `AppController`** | `DONE` | `developer` |
| `TASK-23` | `US-25`–`US-28`, `PRD §8.1`, `Domain §8.4`, `Tech-Spec §8.3` | **Dual-Lane `Activity Trim & Lap Editor` UI (`ActivityTrimPanel` + `LapEditorTrack`), Scoped Web Right-Click Suppression, Dark-Lab Context Menu, `FIT Laps`/`Auto 1 km` Reset & 23-Key `en`/`it` Glossary** | `DONE` | `developer` |
| `TASK-24` | `US-25`, `US-29`, `Domain §8.3.1`, `Tech-Spec §8.4` | **Unified Chart Sync: Chart 1 Vertical Dashed Lap Dividers & Decluttered `L2`/`L3` Tags, Charts 3 & 4 Unified `trimmedLaps` Binding & Tier 4 (`Chart 7B`) Toggle Removal + Sync Pill** | `DONE` | `developer` |
| `TASK-25` | `US-25`–`US-29`, `AGENTS.md §1.6`, `Tech-Spec §8.5` | **Sprint 5 Unit/Counter/Widget Test Suite (50 m Guardrail, Dominant Merge, Manual Phase Activation, Context Menu & Unified Sync), Scenario A/B Diagnostic Reports & Golden Screenshots (`15`–`18`) in Docker** | `DONE` | `developer` |

---

## Sprint 5 Task Specification Details

### `TASK-21` — Pure-Dart Editable Lap Models (`EditableLap`, `LapSource`) & `LapEditorService`
- **Linked Requirements**: `US-25`, `US-27`, `US-28`, `Domain Guidelines §8.1`, `Tech-Spec §8.1`
- **Technical Goal**: Implement the immutable full-run zero-gap `EditableLap` partition model (`LapSource`, `EditableLap`) and pure-Dart `LapEditorService` supporting `fromFitLaps` (with 0-lap fallback to `Auto 1 km`), `fromAuto1Km` (`< 50 m` trailing micro-sliver absorption + neutral `LapPhase.unknown`), `50.0 m`-guarded `addMarkerAt`, dominant-segment-inheriting `removeMarkerAt`, clamped `moveMarkerTo` (zero crossing), `setLapPhase`, and `detectPhaseTrimRange` (with §7.1.3 core-block safety guardrail).
- **Involved Files / Modules**:
  - `lib/domain/models/editable_lap.dart` (new)
  - `lib/domain/services/lap_editor_service.dart` (new)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Stateless `const` service operating purely on immutable `List<EditableLap>` with zero Flutter or storage dependencies.
  - *Strategic Foresight*: Expressing `detectPhaseTrimRange` directly over `List<EditableLap>` unifies explicit FIT warm-up/cool-down detection and user-labeled phase trimming under one canonical algorithm.
- **Technical Acceptance & Clean Code Criteria**:
  - [x] Zero Flutter UI imports in `lib/domain/`.
  - [x] Enforces $0.0 = b_0 < b_1 < \dots < b_K = D_{\text{raw,total}}$ and $\Delta d_{\min} = 50.0\text{ m}$ on every mutation.
  - [x] `fromAuto1Km` absorbs trailing slivers `< 50.0 m` and assigns `LapPhase.unknown`; `removeMarkerAt` applies dominant-segment phase inheritance (longer segment wins; tie preserves leading lap).

---

### `TASK-22` — Unified Analysis Pipeline & Reactive `AppController` Lap/Phase State
- **Linked Requirements**: `US-25`, `US-28`, `US-29`, `Domain Guidelines §8.2–§8.3`, `Tech-Spec §8.2`
- **Technical Goal**: Project full-run `editableLaps` through `SplitCalculator.computeEditableLapsForTrim` into canonical `AnalyzedActivity.trimmedLaps`, wire `trimmedLaps` uniformly into `RunTypeDetector` and `Work-Bout Pa:Hr`, support $G_{\text{eff}} = 0\text{ s}$ on `Apply Phase Trim` when excluded warm-up $\ge 180\text{ s}$, and expose strictly in-memory lap/phase mutations on `AppController`.
- **Involved Files / Modules**:
  - `lib/domain/services/split_calculator.dart` (add `computeEditableLapsForTrim`)
  - `lib/domain/models/analyzed_activity.dart` (add `editableLaps`, `lapSource`, `trimmedLaps`)
  - `lib/domain/services/activity_analyzer.dart` (accept `editableLaps`, `lapSource`, `isPhaseAlignedStartTrim`)
  - `lib/state/app_controller.dart` (`_editableLaps`, `_lapSource`, `availablePhaseTrimRange`, `canApplyPhaseTrim`, `resetLapsToFit`, `resetLapsToAuto1Km`, `addLapMarker`, `removeLapMarker`, `moveLapMarker`, `setLapPhase`, `applyPhaseTrim`)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep edited laps strictly in memory for the current session (zero `localStorage` serialization).
  - *Strategic Foresight*: Keep `AnalyzedActivity.garminLaps` equal to `trimmedLaps` and `autoKmSplits` populated so all Sprint 1–4 domain tests remain 100% invariant while all charts consume `trimmedLaps`.
- **Technical Acceptance & Clean Code Criteria**:
  - [x] Manually assigning `Active`+`Rest` phases on `24915433799.zip` activates `Work-Bout Pa:Hr` and structured `RunTypeDetector`; switching to `Auto 1 km` deactivates `Work-Bout Pa:Hr`.
  - [x] Manually assigning `Warm-Up`/`Cool-Down` never alters `_activeTrimRange`, while `canApplyPhaseTrim` turns `true` and `applyPhaseTrim()` sets $G_{\text{eff}} = 0\text{ s}$ when warm-up $\ge 180\text{ s}$.

---

### `TASK-23` — Dual-Lane `Activity Trim & Lap Editor` UI, Scoped Web Right-Click Suppression, Context Menu & Bilingual Glossary
- **Linked Requirements**: `US-25`–`US-28`, `PRD §8.1`, `Domain Guidelines §8.4`, `Tech-Spec §8.3`
- **Technical Goal**: Upgrade `ActivityTrimPanel` into the dual-lane `Activity Trim & Lap Editor` by extracting `LapEditorTrack` (`Top Lane 32 px` draggable pins + phase ribbon, `Middle 72 px` GAP/HR sparkline + vertical dashed drop-lines + localized legend, `Bottom Lane 32 px` continuous `RangeSlider` sharing `_kTrackHorizontalInset = 14.0`), add scoped `kIsWeb` native context-menu suppression, implement dark-laboratory right-click `showMenu` (segment split/phase & marker remove/left-right phase), add `FIT Laps`/`Auto 1 km` reset controls + `Apply Phase Trim`, and add all 23 canonical §8.4 `en`/`it` strings in `AppStrings`.
- **Involved Files / Modules**:
  - `lib/l10n/app_strings.dart` (all 23 canonical §8.4 localization keys including `GAP Speed`/`Passo GAP` and `Heart Rate`/`Freq. Cardiaca`)
  - `lib/ui/header/lap_editor_track.dart` (new: 3-band aligned track, 60 FPS clamped pin dragging + live boundary tooltip, scoped `BrowserContextMenu` Web suppression, dark-lab right-click `showMenu`)
  - `lib/ui/header/activity_trim_panel.dart` (upgraded header with source pill, `FIT Laps` & `Auto 1 km` reset buttons, `Apply Phase Trim` button, localized hint bar, mounting `LapEditorTrack`)
- **Technical Acceptance & Clean Code Criteria**:
  - [x] Top Lane pin drags move at 60 FPS strictly clamped to `[b_{k-1}+50 m, b_{k+1}-50 m]` with zero gesture collision against Bottom Lane trim sliders.
  - [x] Right-clicking segment vs interior marker opens the exact dark-lab context menu (`Add Lap Marker Here` disabled when `< 50 m` from edge; `Remove Marker` + Left/Right phase selectors on marker) without triggering native browser context menu on Web or throwing in VM tests.
  - [x] Preserves `US-13` non-blocking vertical trackpad scrolling and 100% `en`/`it` localization.

---

### `TASK-24` — Unified Dashboard Chart Propagation (Charts 1, 3, 4 & Tier 4 Chart 7B)
- **Linked Requirements**: `US-25`, `US-29`, `Domain Guidelines §8.3.1`, `Tech-Spec §8.4`
- **Technical Goal**: Synchronize Charts 1, 3, 4, and Tier 4 (`Chart 7B`) to consume `activity.trimmedLaps` as their sole split/lap source, add Chart 1 faint dashed vertical lap boundary dividers + decluttered `L2`/`L3` top annotations (`>= 28 px` guard), and remove the redundant `Auto 1 km | FIT Laps` toggle from `SplitsHeatmapTable` in favor of a read-only sync pill.
- **Involved Files / Modules**:
  - `lib/ui/tier4_splits/splits_heatmap_table.dart` (bind `activity.trimmedLaps`, replace toggle with read-only source pill + `Synced with Trim & Lap Editor` caption)
  - `lib/ui/tier2_timeseries/synchronized_explorer_chart.dart` (draw faint dashed vertical lap dividers + decluttered `L2`, `L3` top labels in both Distance and Time X-axis modes)
  - `lib/ui/tier3_correlations/gait_duty_ribbon_chart.dart` (bind `activity.trimmedLaps`, X-axis `L2`, `L3` / `*` partial labels, `shouldRepaint` check)
  - `lib/ui/tier3_correlations/gct_asymmetry_chart.dart` (bind `activity.trimmedLaps`, per-lap caption, X-axis `L2`, `L3` / `*` labels, `shouldRepaint` check)
- **Technical Acceptance & Clean Code Criteria**:
  - [x] Splitting, merging, moving a marker, or resetting (`FIT Laps` / `Auto 1 km`) updates Charts 1, 3, 4, 5, Tier 1, and Chart 7B in unison with exact matching `Lap N` indices.
  - [x] Chart 1 decluttering guard prevents overlapping `L*` labels on 29-lap runs while displaying all faint dashed lines cleanly.
  - [x] Chart 7B contains zero duplicate split-source toggle buttons.

---

### `TASK-25` — Sprint 5 Unit/Counter/Widget Test Suite, Scenario A/B Diagnostic Reports & Golden Screenshots (`15`–`18`) in Docker
- **Linked Requirements**: `US-25`–`US-29`, `AGENTS.md §1.6`, `Tech-Spec §8.5`
- **Technical Goal**: Deliver comprehensive unit tests, counter-tests, widget interaction tests, Scenario A/B dual-fixture diagnostic report updates, and Sprint 5 Golden PNG screenshots (`15`–`18`) executed strictly inside Docker, while updating any Sprint 4 widget test assertions impacted by the intentional `US-25`/`US-28` UI consolidation (`Activity Trim & Lap Editor` title, `Apply Phase Trim` button, and removal of Tier 4's redundant toggle).
- **Involved Files / Modules**:
  - `test/unit/lap_editor_test.dart` (new: 50 m guardrail, dominant-segment merge, `< 50 m` sliver absorption, `LapPhase.unknown`, manual phase `Work-Bout Pa:Hr` + `RunTypeDetector`, zero slider jump + `Apply Phase Trim` $G_{\text{eff}} = 0$, Scenarios A & B)
  - `test/widget/lap_editor_widget_test.dart` (new: dual-lane editor, `FIT Laps`/`Auto 1 km` reset, Tier 4 sync pill & toggle absence, secondary-tap context menus, pin drag, `Apply Phase Trim`, `US-13` scroll safety, `IT` translation)
  - `test/widget/activity_trimming_widget_test.dart` (update assertions for upgraded Sprint 5 title, `Apply Phase Trim` key, and unified Tier 4 header)
  - `lib/domain/services/diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart` (add Sprint 5 Scenarios A & B quantitative validation to `diagnostic-report.json` & `diagnostic-report.md`)
  - `test/goldens/dashboard_screenshots_test.dart` (add Golden PNGs `15`–`18` in `docs/04-reviews/screenshots/`)
- **Technical Acceptance & Clean Code Criteria**:
  - [x] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [x] `./scripts/test.sh` passes `100%` of unit, counter, widget, and regression tests inside Docker.
  - [x] `./scripts/generate-reports.sh` updates `diagnostic-report.json`, `diagnostic-report.md`, and all `18/18` Golden PNG screenshots (`01`–`18`) inside Docker cleanly.


---

## Sprint 6 (`RunAnalyzer v1.5 — Full Mobile & Responsive Web UI`) Tasks

| Task ID | Req. Ref. | Title | Status | Assigned To |
| :--- | :--- | :--- | :---: | :--- |
| `TASK-26` | `US-31`, `Tech-Spec §10.1–10.2` | **Viewport Hygiene, `Responsive` Helper, Adaptive `TopControlBar`, Scrolling `ActivityBanner` & Sprint 6 `AppStrings`** | `DONE` | `developer` |
| `TASK-27` | `US-32`, `Tech-Spec §10.3` | **Responsive `ProfileManagerModal` (Keyboard-Safe Mobile Sheet & `>= 900 px` Desktop Parity)** | `DONE` | `developer` |
| `TASK-28` | `US-33`, `Domain §9.3`, `Tech-Spec §10.4` | **Unified Touch-First Scientific Bottom Sheets (`MetricTooltip`, `ScientificHeaderTooltip`, `ChartInfoTooltip`)** | `DONE` | `developer` |
| `TASK-29` | `US-34`, `Domain §9.4`, `Tech-Spec §10.5` | **Responsive `ActivityTrimPanel`, Touch-Ergonomic `LapEditorTrack` & Dedicated `EditLapsSheet`** | `DONE` | `developer` |
| `TASK-30` | `US-35`, `Domain §9.1–9.2`, `Tech-Spec §10.6` | **Responsive Tiers 1–3, Mobile Chart Readability (Charts 1–7A) & Chart 1 Y-Axis Inversion Fix** | `DONE` | `developer` |
| `TASK-31` | `US-36`, `Domain §9.4`, `Tech-Spec §10.7` | **Tier 4 Frozen `SPLIT` Column, Multi-Viewport Zero-Overflow Test Suite & Sprint 6 Golden PNGs (`19`–`24`)** | `DONE` | `developer` |

---

### `TASK-26` — Viewport Hygiene, `Responsive` Helper, Adaptive `TopControlBar`, Scrolling `ActivityBanner` & Sprint 6 `AppStrings`
- **Linked Requirements**: `US-31`, `PRD §10.1, §10.4`, `Domain Guidelines §9.5`, `Tech-Spec §10.1–10.2`
- **Technical Goal**: Establish the centralized `Responsive` breakpoint helper, upgrade `web/index.html` viewport hygiene, wrap `DashboardScreen` in `SafeArea`, move `ActivityBanner` into the main scroll container on `< 1024 px` while keeping desktop pinned, make `TopControlBar` cleanly 2-row adaptive on `< 1024 px` with zero overflow in `EN` and `IT`, fix `ActivityBanner` narrow-screen badge wrapping, tighten mobile Empty State ergonomics, and add all 9 Sprint 6 `AppStrings` keys.
- **Involved Files / Modules**:
  - `web/index.html` (`viewport-fit=cover`, `theme-color`, `100dvh` with `100vh` fallback)
  - `lib/ui/common/responsive.dart` (new: `Responsive` breakpoints, `useTouchSheets`, `pagePadding`, `cardBodyPadding`)
  - `lib/l10n/app_strings.dart` (add all 9 Sprint 6 bilingual `en`/`it` keys from PRD §10.4)
  - `lib/ui/dashboard_screen.dart` (`SafeArea`, scrolling `ActivityBanner` on `< 1024 px`, pinned on `>= 1024 px`, responsive `pagePadding` and Empty State padding/44 px touch targets)
  - `lib/ui/header/top_control_bar.dart` (exact single-row on `>= 1024 px`; compact 2-row layout on `< 1024 px` with wrapping Auto/Manual badge + Reset sub-strip so Italian `"Rilevato Automaticamente"` never overflows `375 px`)
  - `lib/ui/header/activity_banner.dart` (responsive padding, remove stray `SizedBox` in `Wrap`, `Flexible` + ellipsis inside `_sensorBadge`, workout pill, and trim pill)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep `Responsive` as a single ~45-line static helper backed by `MediaQuery.sizeOf(context)` — zero external packages or `InheritedWidget` boilerplate.
  - *Strategic Foresight*: Centralizing `isMobile`/`isCompact`/`isDesktop`/`useTouchSheets` guarantees every Sprint 6 and future widget shares identical breakpoint transitions.
- **Technical Acceptance & Clean Code Criteria**:
  - [ ] Zero `RenderFlex` overflow at `375×812`, `812×375`, `768×1024`, and `1440×900` in both `EN` and `IT` (Empty State & loaded activities).
  - [ ] Desktop (`>= 1024 px`) `TopControlBar` and pinned `ActivityBanner` remain 100% visually unchanged.
  - [ ] All 9 Sprint 6 `AppStrings` keys match PRD §10.4 verbatim in `EN` and `IT`.

---

### `TASK-27` — Responsive `ProfileManagerModal` (Keyboard-Safe Mobile Sheet & `>= 900 px` Desktop Parity)
- **Linked Requirements**: `US-32`, `Tech-Spec §10.3`
- **Technical Goal**: Make `ProfileManagerModal` adapt seamlessly below `900 px` into a viewport-bounded, keyboard-safe sheet with a compact horizontal profile picker strip, responsive 2-column/1-column form rows, and a wrapped action bar while preserving the exact `860×620` Master-Detail `Dialog` at `>= 900 px`.
- **Involved Files / Modules**:
  - `lib/ui/header/profile_manager_modal.dart` (dual layout switch at `Responsive.profileModalDesktopMinWidth = 900.0`, `SafeArea` + `MediaQuery.viewInsetsOf(context).bottom` padding, horizontal profile chips + `+ New` strip, `_buildResponsiveFieldGrid`, wrapped header & action buttons)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep the existing `ProfileManagerModal(controller: controller)` constructor and `showDialog` call pattern intact so zero callers or tests need rewiring.
  - *Strategic Foresight*: Extracting `_buildResponsiveFieldGrid` keeps future profile fields automatically responsive across 1/2/3/4-column widths.
- **Technical Acceptance & Clean Code Criteria**:
  - [ ] At `>= 900 px` (including Golden `07` at `1000×800`), renders exact `860×620` Master-Detail layout.
  - [ ] At `375×812` and `768×1024` (with and without a loaded activity / `Import FIT`), renders with zero overflow and full `US-14` live-reanalysis reactivity on save, create, duplicate, and delete.

---

### `TASK-28` — Unified Touch-First Scientific Bottom Sheets (`MetricTooltip`, `ScientificHeaderTooltip`, `ChartInfoTooltip`)
- **Linked Requirements**: `US-33`, `Domain Guidelines §9.3`, `Tech-Spec §10.4`
- **Technical Goal**: Implement a single shared `showScientificBottomSheet` dark-lab modal bottom sheet helper used by all three scientific tooltip widgets on `< 1024 px` (retaining 100% of formulas, 3-zone thresholds, calibration drivers, and reading guides with zero truncation), clamp desktop hover popovers safely inside viewport width while preserving `US-13` `IgnorePointer` scroll safety, and add subtle mobile `ⓘ` tap cues to KPI cards and Health Score gauges.
- **Involved Files / Modules**:
  - `lib/ui/common/metric_tooltip.dart` (add `showScientificBottomSheet`, `isBottomSheet` mode on all 4 tooltip card widgets, `onTap` trigger on `< 1024 px` hiding any active hover portal, clamped desktop hover popover width)
  - `lib/ui/tier1_executive/kpi_cards_grid.dart` (subtle mobile `ⓘ` affordance on `< 1024 px`)
  - `lib/ui/tier1_executive/health_score_panel.dart` (subtle mobile `ⓘ` affordance on `< 1024 px`)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Reuse the exact 4 existing tooltip card widgets via an `isBottomSheet` flag rather than duplicating scientific content templates.
  - *Strategic Foresight*: Register only `onTap` (never drag recognizers) so vertical/horizontal touch scrolling stays 100% fluid across every card and table header.
- **Technical Acceptance & Clean Code Criteria**:
  - [ ] Tapping any KPI card, Health Score/Pillar gauge, `ⓘ How to read` guide, Tier 4 column header, or `Partial` badge on `< 1024 px` opens a scrollable bottom sheet (`<= 85%` viewport height) displaying 100% of Section 1, Section 2, and Section 3 (3 zones + Calibration Drivers) with `Close`/`Chiudi`, swipe-down, and tap-outside dismissal.
  - [ ] Desktop (`>= 1024 px`) hover popovers (`OverlayPortal` + `IgnorePointer`, `US-13`) and Golden `09` remain 100% unchanged.

---

### `TASK-29` — Responsive `ActivityTrimPanel`, Touch-Ergonomic `LapEditorTrack` & Dedicated `EditLapsSheet`
- **Linked Requirements**: `US-34`, `Domain Guidelines §9.4`, `Tech-Spec §10.5`
- **Technical Goal**: Make `ActivityTrimPanel` stack cleanly on mobile/compact viewports, upgrade `LapEditorTrack` with touch-ergonomic lane heights/pin hit targets, tap/long-press bottom action sheet, and localized touch hint bar, and create the new `EditLapsSheet` (`"Edit Laps"` / `"Modifica Lap"`) thumb-friendly list sheet delegating 100% of mutations to `AppController`.
- **Involved Files / Modules**:
  - `lib/ui/header/edit_laps_sheet.dart` (new: `showEditLapsSheet` & `EditLapsSheet` with `ListenableBuilder`, quick `FIT Laps`/`Auto 1 km`/`Apply Phase Trim` toolbar, scrollable `Lap 1..K` cards, 5-phase color chips, midpoint `Split` respecting `100 m` / `50 m` guardrail, `Merge ↓` with next)
  - `lib/ui/header/activity_trim_panel.dart` (stacked compact header `< 768 px`, new `Edit Laps` button `ValueKey('edit_laps_btn')`, stacked heuristic suggestion banner `< 600 px`, full-width `Analyzed Core Block` over `50%/50%` Start/End readout bar `< 600 px`)
  - `lib/ui/header/lap_editor_track.dart` (mobile lane heights `44 px`/`40 px`, `22 px` touch pin hit radius, `onLongPressStart` & `onTapUp` opening `_openTouchActionSheet` on `< 1024 px`, preserving desktop `onSecondaryTapDown` `showMenu`, dynamic `mobileLapEditorHintBar` vs `lapEditorHintBar`)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: `EditLapsSheet` performs zero domain math — every action invokes `AppController` directly (`addLapMarker`, `removeLapMarker`, `setLapPhase`, `resetLapsToFit`, `resetLapsToAuto1Km`, `applyPhaseTrim`).
  - *Strategic Foresight*: Keeping `EditLapsSheet` in its own dedicated file preserves Single Responsibility and clean maintainability.
- **Technical Acceptance & Clean Code Criteria**:
  - [ ] Zero overflow in `ActivityTrimPanel` across `375×812`, `812×375`, `768×1024`, and `1440×900` (`EN` & `IT`).
  - [ ] `EditLapsSheet` midpoint Split disables cleanly when `lap.distanceM < 100.0 m`; Merge and Phase mutations enforce all §8.1–8.3 invariants (zero forced trim-slider jumps, real-time sync across Tiers 1–4).
  - [ ] Desktop right-click context menu (`TASK-23`) and Sprint 5 desktop widget tests remain 100% green.

---

### `TASK-30` — Responsive Tiers 1–3, Mobile Chart Readability (Charts 1–7A) & Chart 1 Y-Axis Inversion Fix
- **Linked Requirements**: `US-35`, `Domain Guidelines §9.1–9.2`, `Tech-Spec §10.6`
- **Technical Goal**: Make `SectionCard` headers wrap wide trailing controls on `< 768 px`, upgrade Tier 1 ergonomics (2×2 Pillars, 2-col mobile KPI grid `>= 340 px`, wrapping Coach strength badges), fix Chart 1's §9.2 primary Y-axis min/max inversion and `gctBalance` `50%` shared-scale reference line, add Chart 1 external legend + non-hijacking touch crosshair scrubbing, implement §9.1.2 shared adaptive bar layout + horizontal scroll for Charts 3 & 4 (zero 29-lap clipping), rotate Chart 6 narrow pace labels, and upgrade Chart 7A to §9.1.4 quadrant-aware outer vertex anchoring.
- **Involved Files / Modules**:
  - `lib/ui/common/chart_layout.dart` (new: pure, unit-testable `AdaptiveBarLayout` & `computeAdaptiveBarLayout`)
  - `lib/ui/common/section_card.dart` (sub-row wrapping for `trailing` on `< 768 px`, 2-line wrapping title, `cardBodyPadding`)
  - `lib/ui/tier1_executive/health_score_panel.dart` (2×2 pillar grid on `< 520 px`)
  - `lib/ui/tier1_executive/kpi_cards_grid.dart` (2 cols `340–950 px`, 1 col `< 340 px`, 4 cols `> 950 px`; compact overflow-proof mobile card layout)
  - `lib/ui/tier1_executive/virtual_coach_panel.dart` (`Flexible` inside `_strengthBadge`)
  - `lib/ui/tier2_timeseries/synchronized_explorer_chart.dart` (pure `computeExplorerPrimaryAxisBounds` & `formatExplorerPrimaryAxisLabels`, §9.2 Y-axis fix + `gctBalance` `50%` shared-scale dashed line, externalized `Wrap` legend, `onTapDown` + `onHorizontalDrag*` touch scrubbing, `>= 36 px` mobile `L*` clearance)
  - `lib/ui/tier3_correlations/stiffness_scatter_chart.dart` (`runSpacing: 6` on `trailing` `Wrap`)
  - `lib/ui/tier3_correlations/gait_duty_ribbon_chart.dart` (adaptive bar layout + horizontal scroll + swipe cue, `Wrap` legend, mobile ORI dot `2.5 px`, first/last `L*` anchor guard)
  - `lib/ui/tier3_correlations/gct_asymmetry_chart.dart` (adaptive bar layout + horizontal scroll + swipe cue, stacked mobile summary header, full-width `50%` line + `L`/`R` cues, first/last `L*` anchor guard)
  - `lib/ui/tier3_correlations/aerobic_decoupling_chart.dart` (`Wrap` for `trailing` and bottom legend)
  - `lib/ui/tier3_correlations/pace_bucket_profile_chart.dart` (`-40°` rotated labels on `< 480 px` + collision thinning / horizontal scroll fallback, proper `shouldRepaint`)
  - `lib/ui/tier3_correlations/fatigue_drift_radar_chart.dart` (`Wrap` legend, §9.1.4 quadrant-aware outer vertex anchoring with 2-line soft wrap & `>= 76 px` side budget, proper `shouldRepaint`)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep all chart rendering on Flutter's native `CustomPaint` + `RepaintBoundary` with zero third-party charting dependencies.
  - *Strategic Foresight*: Extracting pure helpers (`computeExplorerPrimaryAxisBounds`, `formatExplorerPrimaryAxisLabels`, `computeAdaptiveBarLayout`) makes mathematical chart correctness directly unit-testable without brittle pixel assertions.
- **Technical Acceptance & Clean Code Criteria**:
  - [ ] Chart 1 displays `max` at top / `min` at bottom for all 6 non-pace tracks, faster pace at top for `paceGap`, and `50%` dashed line accurately positioned on the shared `gctBalance` scale.
  - [ ] Charts 3 & 4 render all 29 laps of `24915433799.zip` on `375 px` with zero right-edge clipping and localized swipe cue.
  - [ ] Charts 6 & 7A display zero overlapping or clipped labels in both `EN` and `IT` at `375 px`.
  - [ ] Chart 1 horizontal drag scrubs crosshair without blocking vertical page scroll.

---

### `TASK-31` — Tier 4 Frozen `SPLIT` Column, Multi-Viewport Zero-Overflow Test Suite & Sprint 6 Golden PNGs (`19`–`24`)
- **Linked Requirements**: `US-36`, `Domain Guidelines §9.4`, `AGENTS.md §1.6`, `Tech-Spec §10.7`
- **Technical Goal**: Upgrade `SplitsHeatmapTable` with a frozen left `SPLIT` column (`128 px`, right divider/shadow, strictly locked `40 px` heading & `52 px` data row heights) paired with horizontally scrollable Columns 2–18 (`Scrollbar` + swipe hint), and deliver the complete Sprint 6 unit, counter-test, multi-viewport zero-overflow widget test suite (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`) plus 6 new Golden PNG screenshots (`19`–`24`) inside Docker.
- **Involved Files / Modules**:
  - `lib/ui/tier4_splits/splits_heatmap_table.dart` (`StatefulWidget` with horizontal `ScrollController` + `Scrollbar`, `Wrap` trailing, frozen `tier4_frozen_split_column` + scrollable `tier4_metrics_scroll_view`, locked `40/52 px` heights, wrapping `_buildSplitCell` badges, localized `tier4_scroll_metrics_hint`)
  - `test/unit/responsive_charts_test.dart` (new: Chart 1 Y-axis ordering & `gctBalance` `50%` scale counter-tests, Charts 3 & 4 `computeAdaptiveBarLayout` zero-clipping & scroll-threshold tests)
  - `test/widget/mobile_responsive_widget_test.dart` (new: 4-viewport zero-overflow sweep across Empty State + both real fixtures in `EN` & `IT`, scrolling vs pinned `ActivityBanner`, touch bottom sheets, mobile `ProfileManagerModal`, `EditLapsSheet` split/guardrail/merge/phase + track long-press sheet, Chart 1 touch scrub, frozen `SPLIT` column scroll invariance)
  - `test/goldens/dashboard_screenshots_test.dart` (append Sprint 6 Golden PNGs `19`–`24` while keeping `01`–`18` regression-free)
- **Technical Acceptance & Clean Code Criteria**:
  - [ ] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [ ] `./scripts/test.sh` passes `100%` of existing `104` tests plus all new Sprint 6 unit, counter, and multi-viewport widget tests inside Docker.
  - [ ] `./scripts/generate-reports.sh` emits all `24/24` Golden PNGs (`01`–`24`) cleanly inside Docker with zero regressions to `01`–`18` or diagnostic reports.

---

## Sprint 7 (`RunAnalyzer v1.6 — Lap & Phase Filter Editor & Non-Contiguous Biomechanics`) Tasks

| Task ID | Req. Ref. | Title | Status | Assigned To |
| :--- | :--- | :--- | :---: | :--- |
| `TASK-32` | `US-37`, `US-39`, `Domain §10.1–10.3`, `Tech-Spec §11.1–11.2` | **Pure-Dart Phase Filter Models, `HeuristicWarmupDetector`, `ActivityPhaseFilterService` & Heuristic Lap Creation (`120 m` Snap + Consolidation)** | `DONE` | `developer` |
| `TASK-33` | `US-40`, `Domain §10.4–10.6`, `Tech-Spec §11.3` | **Discontinuity-Safe Non-Contiguous Analysis Engine (`ActivityAnalyzer`, `SplitCalculator`, `RunTypeDetector`, `DurabilityEngine`) & Reactive `AppController`** | `DONE` | `developer` |
| `TASK-34` | `US-37`, `US-38`, `US-39`, `Tech-Spec §11.4` | **2-Lane `ActivityPhaseFilterPanel` (Trim Sliders Removed), Present-Only Phase Chips, Dimmed/Hatched `LapEditorTrack`, `EditLapsSheet` Include Switch & `ActivityBanner`** | `DONE` | `developer` |
| `TASK-35` | `US-41`, `Domain §10.5.2, §10.7`, `Tech-Spec §11.5` | **Unified Non-Contiguous Discontinuity Rendering Across Charts 1–7A, Insufficient-Data Guardrails & Updated Bilingual Guides/Tooltips** | `DONE` | `developer` |
| `TASK-36` | `US-41`, `Domain §10.7.2`, `Tech-Spec §11.6` | **Tier 4 (`Chart 7B`) Synchronized Frozen-Column Table with Raw Spans, Slim Skipped-Lap Separator Rows & `Partial` Removal** | `DONE` | `developer` |
| `TASK-37` | `US-42`, `Domain §10.8`, `AGENTS.md §1.6`, `Tech-Spec §11.7` | **Sprint 7 Dual-Fixture Diagnostic Report, Full Docker Unit/Counter/Multi-Viewport Test Suite & Golden PNGs (`25`–`30`)** | `DONE` | `developer` |

---

### `TASK-32` — Pure-Dart Phase Filter Models, `HeuristicWarmupDetector`, `ActivityPhaseFilterService` & Heuristic Lap Creation (`120 m` Snap + Consolidation)
- **Linked Requirements**: `US-37`, `US-39`, `Domain Guidelines §10.1–10.3, §10.8.1`, `Tech-Spec §11.1–11.2`
- **Technical Goal**: Establish the pure-Dart Sprint 7 domain foundation by creating `lap_filter_state.dart`, `heuristic_phase_detection.dart`, `heuristic_warmup_detector.dart`, and `activity_phase_filter_service.dart`, extending `SamplePoint` and `SplitSummary` cleanly (removing `Partial` slicing fields), adding `applyHeuristicPhaseLaps` (`120.0 m` snap tolerance + single-block consolidation + `Unstructured` core preservation) to `LapEditorService`, and removing legacy `activity_trim.dart` & `trim_detector_service.dart`.
- **Involved Files / Modules**:
  - `lib/domain/models/lap_filter_state.dart` (new: `PhaseFilterGroup`, `LapFilterState`, `PhaseGroupSummary`, `ExclusionDiscontinuity`, `ContiguousBlock`, `SlicedRecordEntry`, `FilteredActivitySlice`, `FilterGuardrailReason`, `FilterMutationResult`)
  - `lib/domain/models/heuristic_phase_detection.dart` (new: `HeuristicConfidence`, `HeuristicSignalReason`, `ResolvedRawLap`, `FullRunSparklinePoint`, `HeuristicPhaseSuggestion`, `PreparedRawActivity`)
  - `lib/domain/services/heuristic_warmup_detector.dart` (new: migrated from `trim_detector_service.dart` retaining `resolveRawLapBoundaries`, `computeRawTotals`, and §7.2 dual-signal `GAP + HR` estimator + Anti-Fatigue Guard)
  - `lib/domain/services/activity_phase_filter_service.dart` (new: `defaultSelectedPhases` `D1`/`D2`/`D3`, tri-state `togglePhaseGroup`, `toggleLapOverride`, `applyPhaseMutationCoupling`, `shiftOverridesAfterSplit`/`Merge`, `computePhaseSummaries`, $O(N + K)$ half-open `sliceActivity`, §10.8.1 guardrails)
  - `lib/domain/services/lap_editor_service.dart` (remove `detectPhaseTrimRange`; add `applyHeuristicPhaseLaps`)
  - `lib/domain/models/sample_point.dart` (add `lapIndex`, `segmentId`, `rawElapsedSec`, `filteredDistanceM`/`filteredElapsedSec` getters)
  - `lib/domain/models/split_summary.dart` (remove `isPartialStart`/`isPartialEnd`/`isPartial`/`originalDistanceM`; add `filteredStartDistanceM`, `filteredEndDistanceM`, `segmentId`)
  - Delete `lib/domain/models/activity_trim.dart` & `lib/domain/services/trim_detector_service.dart`
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep `LapFilterState` strictly in-memory with a single `isIncluded(EditableLap)` predicate and flat `Set` + `Map<int, bool>` storage.
  - *Strategic Foresight*: Pre-computing `PhaseGroupSummary`, `ContiguousBlock`, and `ExclusionDiscontinuity` in a single $O(N + K)$ pass keeps both `ActivityAnalyzer` and every chart painter fast and allocation-light.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] `defaultSelectedPhases` selects `{ active }` on `25271317917.zip` (`4/10` laps, `6.38 km`) and all 29 `unstructured` laps on `24915433799.zip` (`28.90 km`).
  - [x] `applyHeuristicPhaseLaps` enforces `120.0 m` snap tolerance, consolidates leading Warm-Up / trailing Cool-Down into single laps, preserves core `Unstructured` phases, and yields `Lap 1 (Warm-Up 0.00–1.69 km)` + `Laps 2–29 (Unstructured)` on `24915433799.zip`.
  - [x] Half-open ownership prevents boundary sample double-counting; §10.8.1 guardrails cleanly reject deselecting the last active lap or isolating a `0 active` phase.
  - [x] Pure Dart only (zero Flutter imports in `lib/domain/`).

---

### `TASK-33` — Discontinuity-Safe Non-Contiguous Analysis Engine (`ActivityAnalyzer`, `SplitCalculator`, `RunTypeDetector`, `DurabilityEngine`) & Reactive `AppController`
- **Linked Requirements**: `US-40`, `Domain Guidelines §10.4–10.6`, `Tech-Spec §11.3`
- **Technical Goal**: Refactor `ActivityAnalyzer`, `BiomechanicsEngine`, `SplitCalculator`, `RunTypeDetector`, `DurabilityEngine`, `AnalyzedActivity`, and `AppController` to run 100% natively on `FilteredActivitySlice` and `LapFilterState` — eliminating phantom elevation climbs, cross-gap smoothing bleed, `Active`-only run-type misclassification, and legacy trim state while maintaining `< 15 ms` live recalculation.
- **Involved Files / Modules**:
  - `lib/domain/models/analyzed_activity.dart` (replace trim fields with `filterState`, `includedLaps`, `includedLapSummaries`, `contiguousBlocks`, `discontinuities`, `phaseSummaries`, raw totals, `preExcludedActiveSec`, `hasExcludedLeadingWarmup`, `heuristicSuggestion`, `workoutName`, `workoutTargetModality`, `decouplingSteadySamples`)
  - `lib/domain/services/biomechanics_engine.dart` (pass `lapIndex`, `segmentId`, `rawDistanceM`, `rawElapsedSec`)
  - `lib/domain/services/activity_analyzer.dart` (integrate `HeuristicWarmupDetector` & `ActivityPhaseFilterService`; `segmentId`-clamped elevation, allocation-free 15 s / 30 s rolling averages, and 30 s `NGP`; lap-filter-native $G_{\text{eff}}$ & `Work-Bout Pa:Hr`; concatenated `T1`/`T3` fractions)
  - `lib/domain/services/split_calculator.dart` (replace `computeEditableLapsForTrim` with $O(N)$ `computeIncludedLapSummaries` preserving raw + concatenated spans and zero-active-sample standing lap safety)
  - `lib/domain/services/run_type_detector.dart` (accept `fullEditableLaps`, `analyzedDistanceM`, `analyzedActiveSec`; `hasInterleavedRestInFullSession` + `isNonContiguousActiveBouts` for Rules `0A`/`0B`/`0C`; `segmentId`-clamped `NGP` & 30 s `CV_v`; Rule `1B` suprathreshold guard)
  - `lib/domain/services/durability_engine.dart` (concatenated `filteredDistanceM` `BFDI` with `>= 90` active samples & `>= 300.0 m` guardrail)
  - `lib/state/app_controller.dart` (remove legacy trim fields/mutators; implement `togglePhaseFilter`, `toggleLapInclusion`, `selectAllLaps`, `selectActiveOnly`, `applyHeuristicPhaseLaps`, `dismissHeuristicSuggestion`, `resetToFitLaps`, `resetToAuto1Km`, `splitLapAt`, `moveLapBoundary`, `removeLapBoundary`, `updateLapPhase`, `toggleFilterPanelExpanded`, `clearFilterFeedback`, `showHeuristicSuggestionBanner`)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep `AnalyzedActivity.garminLaps` referencing `includedLapSummaries` so Sprint 1–3 domain assertions stay invariant without duplicate computation.
  - *Strategic Foresight*: Storing `decouplingSteadySamples` on `AnalyzedActivity` guarantees Chart 5 and Tier 1 KPI 4.2 always evaluate the exact same filtered steady series with zero duplicated filtering in UI code.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] `25271317917.zip` default load yields `Active`-only `4/10` (`6.38 km`), `3` discontinuities, `tempoThreshold`, $G_{\text{eff}} = 0\text{ min}$, and `Work-Bout Pa:Hr ≈ 0.80%` (matching `Active + Rest` `7/10` parity).
  - [x] `24915433799.zip` default load preserves exact Sprint 1–6 baseline (`29/29`, `28.90 km`, `84/100`, `4.20%`, `BFDI 0.9`).
  - [x] Synthetic elevation jump & rolling-window counter-tests confirm `0.0 m` phantom gain and `0.0` cross-gap bleed across skipped laps.

---

### `TASK-34` — 2-Lane `ActivityPhaseFilterPanel` (Trim Sliders Removed), Present-Only Phase Chips, Dimmed/Hatched `LapEditorTrack`, `EditLapsSheet` Include Switch & `ActivityBanner`
- **Linked Requirements**: `US-37`, `US-38`, `US-39`, `PRD §11.1, §11.4`, `Domain Guidelines §10.7.2, §10.8.3`, `Tech-Spec §11.4`
- **Technical Goal**: Add all 31 Sprint 7 bilingual (`en`/`it`) localization keys to `AppStrings`, extract `lib/ui/common/discontinuity_painter.dart`, replace `ActivityTrimPanel` with `ActivityPhaseFilterPanel` (Present-Only Phase Filter Chips, guardrail banner, repurposed Heuristic Suggestion Banner, 2-tile Analyzed/Excluded summary bar), upgrade `LapEditorTrack` to 2 lanes with dimmed/hatched excluded laps (zero bottom `RangeSlider`) + per-lap Exclude/Include in desktop right-click and mobile touch menus, add thumb-friendly Include/Exclude switches to `EditLapsSheet`, and update `ActivityBanner` & `DashboardScreen`.
- **Involved Files / Modules**:
  - `lib/l10n/app_strings.dart` (add all 25 §10.8.3 keys + 6 PRD §11.4 keys in `EN` and `IT`; prune dead trim-slider/partial keys)
  - `lib/ui/common/discontinuity_painter.dart` (new: `paintDiscontinuityDivider` `║` + `paintDiagonalHatch`)
  - `lib/ui/header/activity_phase_filter_panel.dart` (new: replaces `activity_trim_panel.dart`)
  - Delete `lib/ui/header/activity_trim_panel.dart`
  - `lib/ui/header/lap_editor_track.dart` (remove Bottom-Lane `RangeSlider`; dimmed + diagonally hatched excluded laps across Top & Middle lanes; add `Exclude/Include Lap {N}` to desktop `showMenu` & mobile touch sheet; updated hint bar)
  - `lib/ui/header/edit_laps_sheet.dart` (add per-lap `Switch.adaptive` Include/Exclude `>= 44 px`, `Excluded`/`Escluso` badge, inline guardrail feedback, `Active Only`/`All Laps` toolbar)
  - `lib/ui/header/activity_banner.dart` (replace trim pill with `activity_banner_filter_pill` showing `phaseFilterSummaryBadge`)
  - `lib/ui/dashboard_screen.dart` (mount `ActivityPhaseFilterPanel`)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep `LapEditorTrack` strictly 2-lane with zero slider gesture arbitration complexity.
  - *Strategic Foresight*: Extracting `discontinuity_painter.dart` enforces a single crisp visual grammar (`║` + diagonal hatch) reused across `TASK-34` and `TASK-35`.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Zero `RangeSlider` widgets exist anywhere in the application.
  - [x] Present-Only Phase Chips wrap cleanly (`minHeight >= 36 px`), reflect partial overrides (`Active (3/4 • 4.78 km)`), and surface bilingual guardrail hints cleanly on blocked mutations.
  - [x] Excluded laps render dimmed + diagonally hatched in-place across both `LapEditorTrack` lanes on desktop and mobile (`375×812` through `1440×900`, zero overflow in `EN` & `IT`).

---

### `TASK-35` — Unified Non-Contiguous Discontinuity Rendering Across Charts 1–7A, Insufficient-Data Guardrails & Updated Bilingual Guides/Tooltips
- **Linked Requirements**: `US-41`, `Domain Guidelines §10.5.2, §10.6, §10.7`, `Tech-Spec §11.5`
- **Technical Goal**: Upgrade Chart 1 (`SynchronizedExplorerChart`) to Option A concatenated axis with hard `moveTo` breaks on traces and terrain polygons, `║` double-line discontinuity dividers, preserved `L*` tags, and Dual Analyzed+Raw crosshair readout; upgrade Charts 3 & 4 (`GaitDutyRibbonChart`, `GctAsymmetryChart`) with `║` dividers, dashed ORI discontinuity jumps, and `*` partial removal; upgrade Chart 5 (`AerobicDecouplingChart`) with broken `EF_GAP` strokes, `║` bout dividers, `Warm-Up Lap Excluded` gate badge, and `< 1 min` insufficient-data state; add `< 300 m / 90 s` guardrail badges on Charts 2/7A and KPI 4.2/4.3; and update all bilingual `ⓘ How to Read` guides and KPI tooltips.
- **Involved Files / Modules**:
  - `lib/ui/common/adaptive_lap_labels.dart` (remove `*` partial suffix)
  - `lib/ui/common/chart_layout.dart` (add optional `hasDiscontinuities` minimum gap breathing room preserving zero-clipping invariant)
  - `lib/ui/tier2_timeseries/synchronized_explorer_chart.dart` (hard `moveTo` breaks on elevation polygon, primary & secondary traces; `║` discontinuity dividers vs single contiguous dividers; Dual Analyzed+Raw crosshair readout with `Lap N (Phase)`)
  - `lib/ui/tier3_correlations/gait_duty_ribbon_chart.dart` (bind `includedLapSummaries`, `║` gap dividers, dashed/broken red ORI jumps across discontinuities)
  - `lib/ui/tier3_correlations/gct_asymmetry_chart.dart` (bind `includedLapSummaries`, `║` gap dividers between diverging bars)
  - `lib/ui/tier3_correlations/aerobic_decoupling_chart.dart` (bind `decouplingSteadySamples`, `< 1 min` empty state, `gateWarmupExcludedBadge`, broken `EF_GAP` strokes & `║` bout dividers with `L*` tags)
  - `lib/ui/tier3_correlations/stiffness_scatter_chart.dart` & `lib/ui/tier3_correlations/fatigue_drift_radar_chart.dart` (`< 300 m / 90 s` insufficient-distance badge when `BFDI == null`)
  - `lib/ui/tier1_executive/kpi_cards_grid.dart` (update KPI 4.2/4.3 sub-values for `Warm-Up Lap Excluded`, `Insufficient Data`, `Insufficient Distance`)
  - `lib/domain/services/chart_reading_guide_builder.dart` & `lib/domain/services/kpi_tooltip_builder.dart` (update Charts 1, 3, 4, 5, 7A, 7B guides & KPI 4.2/4.3 tooltips in `EN` & `IT`)
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Chart 1 breaks all strokes & terrain polygons cleanly across `segmentId` jumps, draws `║` dividers vs single faint contiguous dividers, and displays `Raw X.XX km` in the crosshair readout when prior laps are excluded.
  - [x] Chart 1 renders pixel-identically to Sprint 6 on 100%-included runs (`0` discontinuities).
  - [x] Charts 3, 4, and 5 display `║` discontinuity markers cleanly with zero bar clipping across `375 px` mobile and `1440 px` desktop viewports; Chart 3 draws dashed red ORI jumps across skipped laps.

---

### `TASK-36` — Tier 4 (`Chart 7B`) Synchronized Frozen-Column Table with Raw Spans, Slim Skipped-Lap Separator Rows & `Partial` Removal
- **Linked Requirements**: `US-41`, `Domain Guidelines §10.7.2`, `Tech-Spec §11.6`
- **Technical Goal**: Refactor `SplitsHeatmapTable` to a fixed-column-width synchronized frozen-column layout supporting exact mixed row heights (`40 px` header, `52 px` data rows, `28 px` slim full-width skipped-lap separator rows) with raw activity distance spans (`1.91 – 3.51 km`), zero `Partial` badges or `(orig)` notation, and filtered sync pill (`FIT Laps (4/10)` + `Synced with Lap & Phase Filter Editor`).
- **Involved Files / Modules**:
  - `lib/ui/tier4_splits/splits_heatmap_table.dart` (interleaved `_LapRowEntry` / `_DiscontinuityRowEntry` model, locked `40/52/28 px` heights, explicit 17-column width vector, frozen `tier4_frozen_split_column` with raw spans & `tier4_discontinuity_stub_*`, scrollable `tier4_metrics_scroll_view` with all 17 `ScientificHeaderTooltip` headers, 15 heatmap columns, and full-width `tier4_discontinuity_row_*` separator rows, `lapSourceFilteredBadge` + `lapSyncedFromFilterEditorHint`)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Explicit fixed-width `Container`/`Row` rows eliminate `DataTable`'s uniform-height limitation and intrinsic layout overhead in ~100 lines of crystal-clear Flutter layout code.
  - *Strategic Foresight*: Row height synchronization is enforced structurally by shared constants (`_kHeadingRowHeight`, `_kDataRowHeight`, `_kSeparatorRowHeight`), making frozen-column drift impossible even with arbitrary discontinuity counts.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Frozen `SPLIT` column stays locked on horizontal scroll with pixel-exact vertical alignment across header, data rows, and slim `28 px` skipped-lap separator rows (`⋯ 1 excluded lap • 0.53 km skipped ⋯`).
  - [x] Zero `Partial` badges or `(orig)` distance text remain; `SPLIT` cells display full-run `Lap N`, Phase pill, and raw span (`1.91 – 3.51 km`).
  - [x] All 18 column headers retain hover popovers (`>= 1024 px`) and touch bottom sheets (`< 1024 px`).

---

### `TASK-37` — Sprint 7 Dual-Fixture Diagnostic Report, Full Docker Unit/Counter/Multi-Viewport Test Suite & Golden PNGs (`25`–`30`)
- **Linked Requirements**: `US-42`, `Domain Guidelines §10.8`, `AGENTS.md §1.6`, `Tech-Spec §11.7`
- **Technical Goal**: Upgrade `DiagnosticExporter` and `diagnostic_report_generator_test.dart` to validate all 6 Sprint 7 quantitative scenarios, create comprehensive Sprint 7 unit/counter (`phase_filter_test.dart`) and multi-viewport widget (`phase_filter_widget_test.dart`) test suites, cleanly migrate legacy Sprint 4/5/6 tests and Goldens (`10`–`18`, `20`, `22`, `23`) off removed trim APIs, and emit the 6 new Sprint 7 Golden PNG screenshots (`25`–`30`) strictly inside Docker.
- **Involved Files / Modules**:
  - `lib/domain/services/diagnostic_exporter.dart` (replace `trimming` JSON/Markdown blocks with `lapPhaseFiltering`, remove `Partial`/`(orig)` columns, emit raw spans & discontinuity metadata)
  - `test/reports/diagnostic_report_generator_test.dart` (validate all 5 §10.8.2 fixture targets + `25271317917.zip` per-lap override excluding `Lap 2` $\rightarrow$ `3/10` `4.78 km`)
  - `test/unit/phase_filter_test.dart` (new: full §10.1–10.8 unit & counter-test suite)
  - `test/unit/lap_editor_test.dart` & `test/unit/activity_trimming_test.dart` (migrate off removed trim APIs; retain `HeuristicWarmupDetector` + `LapEditorService` regression coverage)
  - `test/widget/phase_filter_widget_test.dart` (new: 4-viewport zero-overflow sweep `375×812`/`812×375`/`768×1024`/`1440×900` in `EN`/`IT`, phase chips, guardrails, heuristic lap creation + revert, per-lap overrides, Chart 1 Dual readout, Tier 4 separator rows)
  - `test/widget/activity_trimming_widget_test.dart`, `test/widget/lap_editor_widget_test.dart`, `test/widget/mobile_responsive_widget_test.dart` (migrate assertions cleanly to Sprint 7 UI)
  - `test/goldens/dashboard_screenshots_test.dart` (migrate `10`–`18`, `20`, `22`, `23` to Sprint 7 APIs + append Sprint 7 Golden PNGs `25`–`30`)
- **Docker Verification Commands & DoD**:
  - [x] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [x] `./scripts/test.sh` passes `100%` of unit, counter, widget, and regression tests inside Docker.
  - [x] `./scripts/generate-reports.sh` updates `diagnostic-report.json`, `diagnostic-report.md`, and emits all `30/30` Golden PNGs (`01`–`30`, including Sprint 7 `25`–`30`) cleanly inside Docker.


---

## Sprint 8 — On-Demand Lap GPS Map & Elevation Inspector (`US-44` – `US-49`)

| Task ID | Title | Linked Stories | Status |
| :--- | :--- | :---: | :---: |
| `TASK-38` | Stage 1B GPS Hygiene (`SignalCleaner`), `GpsTrackQuality` Indoor Detection & Pure-Dart `WebMercatorProjection` | `US-44` | `DONE` |
| `TASK-39` | Pure-Dart `LapInspectorData` & `LapInspectorService` (3-Layer RDP Polylines, Terrain Identity, 3-Way Coloring, 7-Stream Smoothing, FIFO & Scrub Resolver) | `US-44`, `US-45` | `DONE` |
| `TASK-40` | Reactive `AppController` Inspector State, Sprint 8 Bilingual Copy (`EN`/`IT`), Tier 4 Clickable Rows & Responsive `LapInspectorHost` / `LapInspectorHeader` | `US-46`, `US-49` | `DONE` |
| `TASK-41` | Pure-Flutter Web Mercator `SlippyMapViewport`, Injectable `MapTileBuilder` (`Dark Matter`/`OSM`/`Topo` + Offline Test Tiles) & `LapGpsMapView` | `US-47` | `DONE` |
| `TASK-42` | `LapElevationOverlayChart` (`12.0 m` Floor, 7-Stream Max-2 FIFO Overlays) & 60 FPS `ValueNotifier` Chart-to-Map Scrub Synchronization | `US-48` | `DONE` |
| `TASK-43` | Sprint 8 Dual-Fixture Diagnostic Report Extension, Docker Unit/Widget Regression Suite & Golden Visual Evidence (`31`–`36`) | `US-49` | `DONE` |

---

### `TASK-38` — Stage 1B GPS Hygiene (`SignalCleaner`), `GpsTrackQuality` Indoor Detection & Pure-Dart `WebMercatorProjection`
- **Linked Requirements**: `US-44`, `Domain Guidelines §11.1.1–11.1.2`, `Tech-Spec §12.1–12.2.2`
- **Technical Goal**: Implement deterministic WGS-84 coordinate hygiene, kinematic teleport spike rejection, tunnel/pause track-break tagging, $\le 3\text{ s}$ GPS micro-gap interpolation, and `hasValidGpsTrack` indoor detection inside `SignalCleaner`, propagate GPS fields through `SamplePoint` / `PreparedRawActivity` / `AnalyzedActivity` with zero impact on Sprint 1–7 biomechanical outputs, and create the pure-Dart `WebMercatorProjection` helper.
- **Involved Files / Modules**:
  - `lib/domain/services/signal_cleaner.dart` (add `latitudeDeg`, `longitudeDeg`, `isGpsValid`, `isGpsTrackBreak` on `CleanedRecordData`; implement `isCoordSane`, `haversineDistanceM`, start-anchor consensus, sequential plausibility gate, tunnel re-anchor, $\le 3\text{ s}$ micro-gap interpolation, `evaluateGpsTrackQuality`)
  - `lib/domain/models/sample_point.dart` (add `latitudeDeg`, `longitudeDeg`, `isGpsValid = false`, `isGpsTrackBreak = false`)
  - `lib/domain/services/biomechanics_engine.dart` (propagate GPS fields into `SamplePoint`)
  - `lib/domain/models/lap_inspector_data.dart` (initial `GpsTrackQuality` model)
  - `lib/domain/models/heuristic_phase_detection.dart` (attach `GpsTrackQuality gpsTrackQuality` to `PreparedRawActivity`)
  - `lib/domain/models/analyzed_activity.dart` (attach `GpsTrackQuality gpsTrackQuality` + `hasValidGpsTrack` getter)
  - `lib/domain/services/activity_analyzer.dart` (evaluate `gpsTrackQuality` once in `prepare(...)` and pass GPS fields through `slicedCleaned` & `_applyRollingAverages`)
  - `lib/domain/services/web_mercator_projection.dart` (new: Pure-Dart EPSG:3857 projection, `GeoBounds`, `fitBounds` with `16%` padding & `80.0 m` floor, `bearingRad`)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep Stage 1B strictly additive inside `SignalCleaner` without touching any distance, speed, grade, or active-gating logic so Sprint 1–7 scores stay 100% invariant.
  - *Strategic Foresight*: Keeping `WebMercatorProjection` in pure Dart (`lib/domain/`) makes camera `fitBounds`, bearing math, and pixel projection directly unit-testable without Flutter bindings.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Rejects `(0.0, 0.0)` Null-Island, non-finite, out-of-range, and `500 m / 1 s` teleport spikes cleanly; sets `isGpsTrackBreak = true` on `dt > 10 s` re-anchors; interpolates $\le 3\text{ s}$ micro-gaps only.
  - [x] `hasValidGpsTrack == true` on `24915433799.zip` and `25271317917.zip`; `false` on GPS-less treadmill and `< 25 m` stationary indoor drift.
  - [x] Zero Flutter imports in `lib/domain/`; Sprint 1–7 baseline numbers (`84/100`, `71/100`) remain bit-identical.

---

### `TASK-39` — Pure-Dart `LapInspectorData` & `LapInspectorService` (3-Layer RDP Polylines, Terrain Identity, 3-Way Coloring, 7-Stream Smoothing, FIFO & Scrub Resolver)
- **Linked Requirements**: `US-44`, `US-45`, `Domain Guidelines §11.1.3–11.4.4`, `Tech-Spec §12.2.3`
- **Technical Goal**: Build the complete Pure-Dart domain model (`lap_inspector_data.dart`) and stateless service (`lap_inspector_service.dart`) powering the Lap GPS Map & Elevation Inspector: 3-layer lap polyline partitioning + render-only boundary stitch, dual-tier equirectangular RDP (`1.5 m` / `3.0 m`), directional chevrons & `< 15.0 m` closed-loop guard, exact `SplitSummary`-identical terrain summary + Stage 3 peak grades, 5-band Grade & Profile+RunType dynamic 5-band Pace classifiers + target bracket, `12.0 m` elevation framing floor, 7-stream lap-clamped smoothing with sensor-availability flags, Max-2 FIFO overlay reducer, and $O(\log N_k)$ distance scrub resolver with GPS interpolation & dropout fallback.
- **Involved Files / Modules**:
  - `lib/domain/models/lap_inspector_data.dart` (complete immutable data contracts: `MapTileStyle`, `MapRouteColorMode`, `LapOverlayMetric`, `GradeColorBand`, `PaceColorBand`, `GpsVertex`, `DirectionalChevron`, `LapRoutePolyline`, `LapTerrainSummary`, `LapProfileSample`, `LapOverlayStreamStats`, `LapScrubSnapshot`, `PaceColorTargetBracket`, `LapInspectorData`)
  - `lib/domain/services/lap_inspector_service.dart` (new: `buildLapInspectorData`, `simplifyPolylineRdp`, `classifyGradeBand`, `classifyPaceBand`, `buildPaceTargetBracket`, `toggleOverlayFifo`, `resolveScrub`)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Reuse `ActivityPhaseFilterService.assignRecordsToLaps` and `activity.samples` for included laps rather than re-running biomechanics.
  - *Strategic Foresight*: Pre-computing all 7 smoothed streams, min/max bounds, availability flags, and RDP-compressed polylines inside a single immutable `LapInspectorData` snapshot enables instant tab/overlay switching and zero allocation inside `CustomPainter.paint`.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Exact `±0.01` mathematical identity between `LapTerrainSummary` and `SplitSummary` (`+D`, `-D`, `Avg Grade`) across all 29 laps of `24915433799.zip` and all 10 laps of `25271317917.zip`, with `g_down <= avgGrade <= g_up` inside `[-30%, +30%]`.
  - [x] Selected laps `<= 1500` vertices render 100% un-simplified 1 Hz; `elevationPlotSpanM >= 12.0 m` on every lap; `paceGap` marks `isInvertedAxis == true` and `gct` marks `isInvertedAxis == false`.
  - [x] `toggleOverlayFifo` and `resolveScrub` are pure, $O(\log N_k)$, and NaN-free across missing-sensor and GPS-dropout edge cases.

---

### `TASK-40` — Reactive `AppController` Inspector State, Sprint 8 Bilingual Copy (`EN`/`IT`), Tier 4 Clickable Rows & Responsive `LapInspectorHost` / `LapInspectorHeader`
- **Linked Requirements**: `US-46`, `US-49` (l10n), `US-43` (scroll preservation), `PRD §12.1, §12.4`, `Domain Guidelines §11.6`, `Tech-Spec §12.3–12.4`
- **Technical Goal**: Add memoized Inspector state & mutators to `AppController` (without incrementing `analysisRevision`), implement all 54 Sprint 8 bilingual (`en`/`it`) localization keys in `AppStrings` + updated Tier 4 `ChartReadingGuideBuilder` copy, make Tier 4 (`SplitsHeatmapTable`) lap rows clickable with frozen `SPLIT` map-pin cue and synchronized hover/active row highlight, mount the non-destructive `Stack`-based responsive `LapInspectorHost` (Desktop Right-Side Drawer `>= 1024 px` / Mobile `DraggableScrollableSheet` `< 1024 px`) inside `DashboardScreen`, and build `LapInspectorHeader` (identity, phase pill, raw span, `◀ Prev / Next ▶` included-lap stepper, 6-tile KPI strip).
- **Involved Files / Modules**:
  - `lib/state/app_controller.dart` (add `inspectedLapIndex`, `mapTileStyle`, `mapColorMode`, `activeLapOverlays`, memoized `inspectedLapData`, `openLapInspector`, `closeLapInspector`, `stepInspectedLap`, `setMapTileStyle`, `setMapColorMode`, `toggleLapOverlay`, re-anchoring in `_runAnalyzePrepared` and reset in `ingestAndAnalyzeBytes`)
  - `lib/l10n/app_strings.dart` (add all 39 Domain §11.6 keys + 15 PRD §12.4 keys in `EN` and `IT`)
  - `lib/domain/services/chart_reading_guide_builder.dart` (update `'chart7b_splits_table'` guide in `EN` and `IT` to document clicking/tapping lap rows to open the GPS Map & Elevation Inspector)
  - `lib/ui/tier4_splits/splits_heatmap_table.dart` (clickable lap rows with pointer cursor, frozen `SPLIT` column `tier4_lap_map_cue_$lapIdx` icon + tooltip, synchronized hover & active-row highlight across frozen + scrolling panes)
  - `lib/ui/tier4_splits/lap_inspector/lap_inspector_header.dart` (new)
  - `lib/ui/tier4_splits/lap_inspector/lap_inspector_content.dart` (new: stateful coordinator owning local `ValueNotifier<double?> _scrubFraction`)
  - `lib/ui/tier4_splits/lap_inspector/lap_inspector_host.dart` (new: Desktop Right-Side Drawer + `Esc`/backdrop dismiss; Mobile/Tablet `DraggableScrollableSheet` with swipe-down & backdrop dismiss)
  - `lib/ui/dashboard_screen.dart` (wrap `SafeArea` child in persistent `Stack` mounting `LapInspectorHost` as sibling overlay so `dashboard_main_scroll_view` never resets scroll offset)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Declarative `Stack` overlay for both Desktop Drawer and Mobile `DraggableScrollableSheet` avoids imperative `Navigator` route synchronization bugs and guarantees instant viewport-resize continuity.
  - *Strategic Foresight*: Keeping `_scrubFraction` strictly inside `LapInspectorContent`'s local `ValueNotifier<double?>` guarantees scrubbing never triggers `AppController.notifyListeners()`.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Clicking/tapping any Tier 4 lap row opens the Inspector cleanly; clicking another row switches laps in-place; `dashboard_main_scroll_view` `ScrollController.offset` stays 100% invariant (`US-43`).
  - [x] `◀ Prev / Next ▶` steps strictly over included laps (`L2 → L4 → L6 → L8` in `Active`-Only mode) with disabled boundary states and zero RenderFlex overflows across `375×812` through `1440×900` in `EN` and `IT`.

---

### `TASK-41` — Pure-Flutter Web Mercator `SlippyMapViewport`, Injectable `MapTileBuilder` (`Dark Matter`/`OSM`/`Topo` + Offline Test Tiles) & `LapGpsMapView`
- **Linked Requirements**: `US-47`, `US-13` (scroll safety), `Domain Guidelines §11.1.2–11.1.4, §11.3`, `Tech-Spec §12.1, §12.4.2`
- **Technical Goal**: Implement the zero-dependency Pure-Flutter Web Mercator XYZ `SlippyMapViewport` (with `maxNativeZoom` over-zoom scaling for `Topo`, animated `fitBounds`, scroll-safe pan/pinch & modifier-gated wheel zoom, `RepaintBoundary` 3-layer route painter with dark halo/casing, `A`/`B` markers + `< 15.0 m` closed-loop offset guard, distance-spaced bearing chevrons, and `ValueListenableBuilder` 60 FPS scrub beacon), the injectable `LapMapTileProviderScope` + `defaultNetworkMapTileBuilder` + deterministic `offlineProceduralMapTileBuilder`, and `LapGpsMapView` (3-way tile selector, 3-way coloring selector, inline dynamic Grade/Pace legends, floating `Fit Lap`/`Fit Full Run` & `+`/`-` zoom controls, attribution badge, and Indoor/No-GPS fallback card).
- **Involved Files / Modules**:
  - `lib/ui/tier4_splits/lap_inspector/map_tile_provider.dart` (new)
  - `lib/ui/tier4_splits/lap_inspector/slippy_map_viewport.dart` (new)
  - `lib/ui/tier4_splits/lap_inspector/lap_gps_map_view.dart` (new)
  - `lib/ui/tier4_splits/lap_inspector/lap_inspector_content.dart` (wire `LapGpsMapView` + shared `_scrubFraction`)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Standard `Image.network` with zero custom HTTP headers avoids Flutter Web CORS preflight issues while leveraging native browser tile caching.
  - *Strategic Foresight*: `LapMapTileProviderScope` cleanly decouples real web raster tiles from offline Docker widget/Golden PNG test tiles without a single `if (kTest)` branch in production widgets.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] All 3 map layers (`Excluded` dashed slate, `Included Context` solid cyan/blue, `Selected` dark halo + colored core + `A`/`B` + chevrons) render crisply on `Dark Matter`, `OSM`, and `Topo` (including over-zoomed `z > 17` on `Topo`).
  - [x] Raw mouse-wheel / trackpad scrolling over the map never hijacks drawer/page scrolling (`US-13`).
  - [x] When `hasValidGpsTrack == false`, renders `lap_inspector_indoor_fallback` cleanly with zero tile requests.

---

### `TASK-42` — `LapElevationOverlayChart` (`12.0 m` Floor, 7-Stream Max-2 FIFO Overlays) & 60 FPS `ValueNotifier` Chart-to-Map Scrub Synchronization
- **Linked Requirements**: `US-48`, `Domain Guidelines §11.4`, `Tech-Spec §12.4.2`
- **Technical Goal**: Build `LapElevationOverlayChart` featuring the 7-stream interactive overlay chip bar (with Max-2 FIFO concurrency, Secondary legend range pill, and disabled sensor-unavailable chips + tooltips), compact live readout strip (`Lap Dist`, `Raw Dist`, `Alt`, `Grade`, active overlays), and `RepaintBoundary`-wrapped dual-axis `CustomPainter` (`12.0 m` floor Left Y-Axis elevation, Right Y-Axis Primary overlay with inverted `Pace & GAP` / standard `GCT`, Secondary dashed overlay), wired via `ValueNotifier<double?>` for zero-rebuild 60 FPS chart-to-map scrub synchronization (desktop hover + mobile horizontal drag without blocking vertical sheet scroll).
- **Involved Files / Modules**:
  - `lib/ui/tier4_splits/lap_inspector/lap_elevation_overlay_chart.dart` (new)
  - `lib/ui/tier4_splits/lap_inspector/lap_inspector_content.dart` (wire `LapElevationOverlayChart` + shared `_scrubFraction` with `LapGpsMapView`)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Omit vertical drag recognizers from the chart's `GestureDetector` (`onTapDown` + `onHorizontalDrag*` only) so mobile `DraggableScrollableSheet` vertical scrolling works natively without custom gesture arenas.
  - *Strategic Foresight*: Passing `repaint: scrubFraction` directly into the `CustomPainter` constructor repaints only the chart and beacon canvases on pointer motion, keeping frame times well under `4 ms`.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Flat track laps (`25271317917.zip` `Lap 2`) obey `>= 12.0 m` elevation axis span; `Pace & GAP` plots faster at top; `GCT` plots higher `ms` at top; `Grade` renders dashed `0.0%` reference line.
  - [x] Tapping a 3rd overlay chip drops the oldest active overlay (FIFO) and promotes Overlay #2 to Primary; missing-sensor chips are cleanly disabled.
  - [x] Hovering/horizontally dragging sweeps the chart crosshair, updates the readout strip, and moves the glowing concentric GPS beacon on the map in lockstep (gracefully hiding the beacon on GPS dropouts).

---

### `TASK-43` — Sprint 8 Dual-Fixture Diagnostic Report Extension, Docker Unit/Widget Regression Suite & Golden Visual Evidence (`31`–`36`)
- **Linked Requirements**: `US-49`, `Domain Guidelines §11.5`, `AGENTS.md §1.6`, `Tech-Spec §12.5`
- **Technical Goal**: Extend `DiagnosticExporter` and `diagnostic_report_generator_test.dart` with the `sprint8LapInspector` audit block, author comprehensive pure-Dart unit/counter tests (`lap_inspector_test.dart`) and offline-deterministic 4-viewport widget regression tests (`lap_inspector_widget_test.dart`), and append Sprint 8 Golden PNGs `31`–`36` to `dashboard_screenshots_test.dart` using `LapMapTileProviderScope(tileBuilder: offlineProceduralMapTileBuilder, ...)` — verified 100% inside Docker.
- **Involved Files / Modules**:
  - `lib/domain/services/diagnostic_exporter.dart` (add `sprint8LapInspector` JSON & Markdown sections auditing `gpsTrackQuality`, RDP stats, per-lap terrain & `zPlotSpanM` tables, dynamic Pace target brackets, and synthetic indoor/teleport checks)
  - `test/reports/diagnostic_report_generator_test.dart` (add Sprint 8 assertions verifying `±0.01` `SplitSummary` identity, `hasValidGpsTrack`, `Lap 2` `>= 12.0 m` floor, and Sprint 1–7 `84/100` & `71/100` invariance)
  - `test/unit/lap_inspector_test.dart` (new: full §11.1–11.5 unit & counter-test suite)
  - `test/widget/lap_inspector_widget_test.dart` (new: 4-viewport `375×812` / `812×375` / `768×1024` / `1440×900` zero-overflow sweep in `EN` & `IT`, Tier 4 tap + active highlight + `US-43` scroll preservation, `Prev`/`Next` stepping, 3-way tile/color toggles, Max-2 FIFO + disabled sensor chips, live scrub readout, `Esc`/backdrop dismiss, Indoor fallback)
  - `test/goldens/dashboard_screenshots_test.dart` (append Sprint 8 Golden PNGs `31`–`36` wrapped in `LapMapTileProviderScope` with offline procedural tiles)
- **Docker Verification Commands & DoD**:
  - [x] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [x] `./scripts/test.sh` passes `100%` of unit, counter, widget, and regression tests inside Docker with zero external network calls.
  - [x] `./scripts/generate-reports.sh` updates `diagnostic-report.json`, `diagnostic-report.md`, and emits all `36/36` Golden PNGs (`01`–`36`, including Sprint 8 `31`–`36`) cleanly inside Docker.

---

## Sprint 9 — Automatic Hardware & Sensor Placement Detection + TCX / Degraded-Telemetry Support (`US-51` – `US-56`)

| Task ID | Title | Linked Stories | Status |
| :--- | :--- | :---: | :---: |
| `TASK-44` | Offline FIT Hardware Registry, `mesg 0`/`23`/`147`/`206`/`207` Extraction, `DetectedHardwareProfile` & Deterministic 5-Level Placement Inference | `US-51`, `US-52` | `DONE` |
| `TASK-45` | Athlete-Only `RunnerProfile` Cleanup, Backward-Compatible Persistence & Streamlined `ProfileManagerModal` | `US-53` | `DONE` |
| `TASK-46` | Zero-Dependency `.tcx` & `.zip`-TCX Parser, 5-Point Smartphone-GPS Speed Hygiene, Adaptive Stage 2 Active Gate & 3-Sample Startup Asset/State | `US-54` | `DONE` |
| `TASK-47` | Weight-Renormalized Nullable 4-Pillar Health Scoring, Nullable `PaceBucketSummary`, Downstream `detectedHardware` Wiring & Scoped `VirtualCoach` | `US-52`, `US-55` | `DONE` |
| `TASK-48` | Sprint 9 Bilingual Localization (`EN`/`IT`), Truthful `ActivityBanner` Chips, `HardwareDetailsSheet` & Dismissible `PlacementWarningBanner` | `US-51`, `US-52`, `US-56` | `DONE` |
| `TASK-49` | Graceful Degraded-Telemetry Dashboard UX Across Tiers 1–4 (`HealthScorePanel`, `KpiCardsGrid`, `VirtualCoachPanel`, Charts 1–7B, `TelemetryUnavailableCard` & `TCX Laps`) | `US-54`, `US-55` | `DONE` |
| `TASK-50` | Tri-Fixture Diagnostic Report Extension, Full Docker Unit/Counter/4-Viewport Regression Suite & Sprint 9 Golden Visual Evidence (`37`–`42`) | `US-56` | `DONE` |

---

### `TASK-44` — Offline FIT Hardware Registry, `mesg 0`/`23`/`147`/`206`/`207` Extraction, `DetectedHardwareProfile` & Deterministic 5-Level Placement Inference
- **Linked Requirements**: `US-51`, `US-52`, `Domain Guidelines §12.1.2, §12.2`, `Tech-Spec §13.2`
- **Technical Goal**: Fix FIT `device_info` parsing (separating `f[1]` `device_type` from `f[25]` `source_type`, decoding battery/firmware/ANT ID/MAC, and deleting the hardcoded `'Garmin Epix 2 Pro'` fallback), decode `mesg 0` (`file_id`), `mesg 147` (friendly sensor names with strict Bluetooth audio exclusion `f[52]==22 || f[73]==4`), and `mesg 206`/`207` (`developer_data_id`/`field_description` for Stryd detection), and build the 100% offline Pure-Dart `FitDeviceRegistry`, `DetectedHardwareProfile` model, and `HardwareDetectionService` implementing the 4-level HR provenance hierarchy and Gate 0 + 5-level sensor placement auto-inference.
- **Involved Files / Modules**:
  - `lib/domain/models/detected_hardware.dart` (new: `ActivitySourceFormat`, `HrSourceType`, `DetectedPlacementConfidence`, `PlacementInferenceReason`, `SensorProtocol`, `DetectedDeviceRole`, `DetectedDevice`, `TelemetryStreamAvailability`, `DetectedHardwareProfile`)
  - `lib/domain/services/fit_device_registry.dart` (new: offline Garmin/Polar/COROS/Suunto/Wahoo/Apple/Stryd/RunScribe lookup tables, Wrist-RD & RD-strap capability flags, audio-peripheral blocklist)
  - `lib/domain/services/hardware_detection_service.dart` (new: `detect(RawFitActivity raw)` implementing peripheral filtering, 4-level HR provenance, and Gate 0 + 5-level placement inference)
  - `lib/domain/models/raw_fit_activity.dart` (add `sourceFormat`, `RawFileId`, `RawPairedSensorInfo`, `RawDeveloperDataInfo`, richer `RawDeviceInfo` fields)
  - `lib/data/fit/activity_ingestor.dart` (decode `mesg 0`, fixed `mesg 23` with snapshot merging, audio-filtered `mesg 147`, `mesg 206`/`207`; remove hardcoded Epix fallback)
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] `24915433799.zip` resolves `Garmin Epix Pro (Gen 2) 47mm` (`4313`) + `Garmin HRM 200` (`4606`) + `Garmin Running Dynamics Pod` (`2593`) $\implies$ `tier1PelvicCoM` (`verified`, `isStrydPower == false`).
  - [x] `25271317917.zip` resolves **`Garmin fēnix 8 AMOLED (47/51mm)`** (`4536`) + `Garmin HRM 200` (`4606`) + `Garmin Running Dynamics Pod` (`2593`) $\implies$ `tier1PelvicCoM` (`verified`), with **`OpenRun by Shokz` 100% excluded**.
  - [x] `fēnix 8 + HRM 200` without RD Pod + RD streams resolves `tier4WristOnly` (`verified`, NOT `tier2ThoracicStrap`); stripped `device_info` + RD resolves `tier4WristOnly` (`assumedUnknownFallback`).
  - [x] Zero Flutter imports in `lib/domain/`.

---

### `TASK-45` — Athlete-Only `RunnerProfile` Cleanup, Backward-Compatible Persistence & Streamlined `ProfileManagerModal`
- **Linked Requirements**: `US-53`, `Domain Guidelines §12.1.1`, `Tech-Spec §13.5.1`
- **Technical Goal**: Remove all static hardware and sensor-placement-tier fields (`watchModel`, `hrSensorModel`, `dynamicsSensorModel`, `sensorTier`) from `RunnerProfile` and `ProfileManagerModal`, rename the default reference profile to `'Default Runner'` (preserving exact reference physiology `91.0 kg`, `172 cm`, `L0 = 80.0 cm`, `40/165/180 bpm`, `4:35/km`), ensure `RunnerProfile.fromJson` silently ignores legacy persisted hardware keys, and gate `Import from Loaded FIT` strictly to `.fit` activities.
- **Involved Files / Modules**:
  - `lib/domain/models/runner_profile.dart`
  - `lib/ui/header/profile_manager_modal.dart`
  - `lib/data/repositories/profile_repository.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Zero references to `profile.watchModel`, `profile.hrSensorModel`, `profile.dynamicsSensorModel`, or `profile.sensorTier` remain anywhere in `lib/` or `test/`.
  - [x] Legacy persisted JSON containing `watchModel`/`sensorTier` deserializes cleanly into `RunnerProfile` with zero exceptions.
  - [x] `ProfileManagerModal` renders zero overflows across `375×812`, `768×1024`, and `1440×900` in `EN` and `IT`, and hides `Import from FIT` when a `.tcx` activity is loaded.

---

### `TASK-46` — Zero-Dependency `.tcx` & `.zip`-TCX Parser, 5-Point Smartphone-GPS Speed Hygiene, Adaptive Stage 2 Active Gate & 3-Sample Startup Asset/State
- **Linked Requirements**: `US-54`, `Domain Guidelines §12.3`, `Tech-Spec §13.3`
- **Technical Goal**: Implement zero-dependency pure-Dart `TcxParser` (trackpoints, `<Creator>`, `<Lap>` phases, single-leg cadence doubling, Haversine distance fallback, 5-point centered finite-difference speed with `> 12 m/s` spike masking and `> 3 s` pause boundary zeroing), extend `ActivityIngestor` & `WebFilePickerAdapter` for `.fit`/`.tcx`/`.zip`, upgrade `SignalCleaner` Stage 2 to the telemetry-adaptive active running gate, bundle `test/fixtures/25136401457.zip` in `pubspec.yaml`, and add the 3rd sample button to `AppController` and `DashboardScreen` Empty State.
- **Involved Files / Modules**:
  - `pubspec.yaml` (bundle `test/fixtures/25136401457.zip` under `flutter.assets:`, zero new dependencies)
  - `lib/data/tcx/tcx_parser.dart` (new)
  - `lib/data/fit/activity_ingestor.dart`
  - `lib/domain/services/signal_cleaner.dart`
  - `lib/platform/file_picker_adapter_web.dart`
  - `lib/state/app_controller.dart`
  - `lib/ui/dashboard_screen.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] `25136401457.zip` ingests cleanly with recorder `RunnerUp Pixel 11 Pro with barometer`, `27` laps, `~10.08 km`, plausible double-leg cadence (`~160–185 spm`), 5-pt derived speed (zero phantom stops), and `hasValidGpsTrack == true`.
  - [x] Synthetic cadence-less TCX/FIT ($v \ge 1.80\text{ m/s}$, `cadenceSpm == null`) retains active running samples cleanly.
  - [x] Both `.fit` fixtures (`24915433799.zip`, `25271317917.zip`) remain bit-identical across Stage 1–4 cleaning.

---

### `TASK-47` — Weight-Renormalized Nullable 4-Pillar Health Scoring, Nullable `PaceBucketSummary`, Downstream `detectedHardware` Wiring & Scoped `VirtualCoach`
- **Linked Requirements**: `US-52`, `US-55`, `Domain Guidelines §12.4.1–12.4.2`, `Tech-Spec §13.4`
- **Technical Goal**: Upgrade `HealthPillarScores` and `ThresholdEvaluator.computeHealthScores` to strict available-weight renormalization with nullable `int?` pillar/overall scores and `PillarScoreDetail` scope metadata (removing `null -> 80.0` and `bLPct == null -> 0.0`), make `PaceBucketSummary` RD/cadence/step fields nullable (`null` instead of `0.0`), wire `DetectedHardwareProfile` through `PreparedRawActivity`, `AnalyzedActivity`, `ActivityAnalyzer`, `KpiTooltipBuilder`, and `SplitTooltipBuilder`, and extend `VirtualCoach` for cadence-only Rule 1 & Optimal Cadence Economy strength in No-RD mode.
- **Involved Files / Modules**:
  - `lib/domain/models/coaching_insight.dart`
  - `lib/domain/services/threshold_evaluator.dart`
  - `lib/domain/models/heuristic_phase_detection.dart`
  - `lib/domain/models/analyzed_activity.dart`
  - `lib/domain/services/durability_engine.dart`
  - `lib/domain/services/activity_analyzer.dart`
  - `lib/domain/services/virtual_coach.dart`
  - `lib/domain/services/kpi_tooltip_builder.dart` & `lib/domain/services/split_tooltip_builder.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Exact Sprint 1–8 score invariance: `24915433799.zip` = **`84 / 100`** (`81/85/84/86`); `25271317917.zip` (`Active`-Only) = **`71 / 100`**.
  - [x] `25136401457.zip` evaluates `springMassElasticity == null`, `bilateralSymmetry == null`, live `gaitPropulsionEconomy` (`partialCadenceOnly`, `W = 0.20`), live `cardiovascularNeuromuscularDurability` (`partialCardioOnly`, `W = 0.40`), renormalized `overallScore`, and `availablePillarCount == 2`, with zero `NaN`s.
  - [x] `PaceBucketSummary` emits `null` (never `0.0`) for unavailable RD metrics on `25136401457.zip`.

---

### `TASK-48` — Sprint 9 Bilingual Localization (`EN`/`IT`), Truthful `ActivityBanner` Chips, `HardwareDetailsSheet` & Dismissible `PlacementWarningBanner`
- **Linked Requirements**: `US-51`, `US-52`, `US-56` (l10n), `PRD §13.1, §13.4`, `Domain Guidelines §12.2.2, §12.5.2`, `Tech-Spec §13.5–13.6`
- **Technical Goal**: Implement 100% of Sprint 9 bilingual (`EN`/`IT`) copy keys in `AppStrings`, build `HardwareDetailsSheet` (desktop centered dark-lab dialog / mobile modal bottom sheet) and dismissible amber `PlacementWarningBanner`, upgrade `ActivityBanner` to display truthful clickable hardware chips from `activity.detectedHardware`, and wire `PlacementWarningBanner` in `DashboardScreen`.
- **Involved Files / Modules**:
  - `lib/l10n/app_strings.dart`
  - `lib/ui/header/hardware_details_sheet.dart` (new)
  - `lib/ui/header/placement_warning_banner.dart` (new)
  - `lib/ui/header/activity_banner.dart`
  - `lib/ui/dashboard_screen.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] `25271317917.zip` banner displays `Garmin fēnix 8 AMOLED (47/51mm)`, `Garmin HRM 200`, `Garmin Running Dynamics Pod`, `Tier 1 CoM`, and **zero** `OpenRun by Shokz`; clicking opens `HardwareDetailsSheet` with ANT+/BLE, firmware, battery, and 8 stream pills.
  - [x] `PlacementWarningBanner` renders **only** on `assumedUnknownFallback`, dismisses cleanly while keeping the amber pill clickable in `ActivityBanner`, and never appears on `verified` or `noRunningDynamics` runs.
  - [x] Zero `RenderFlex` overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in both `EN` and `IT`.

---

### `TASK-49` — Graceful Degraded-Telemetry Dashboard UX Across Tiers 1–4 (`HealthScorePanel`, `KpiCardsGrid`, `VirtualCoachPanel`, Charts 1–7B, `TelemetryUnavailableCard` & `TCX Laps`)
- **Linked Requirements**: `US-54`, `US-55`, `Domain Guidelines §12.4.2`, `PRD §13.1`, `Tech-Spec §13.5.4–13.5.5`
- **Technical Goal**: Implement truthful, crash-free, zero-false-alarm Degraded-Telemetry UX across every dashboard tier for No-RD / No-Power / TCX sessions: reusable `TelemetryUnavailableCard`, nullable `HealthScorePanel` gauges + `Partial Telemetry (N/4 Pillars)` badge, neutral muted `N/A` KPI cards, scoped `VirtualCoachPanel` notice, disabled unavailable stream chips in Chart 1, `TelemetryUnavailableCard` on RD-only Charts 2/3/4/7A, clean Chart 5 (`EF_GAP` only) & Chart 6 (Cadence + Step Length, zero `0.0 ms` GCT), muted `—` RD/Power cells in Tier 4 (`SplitsHeatmapTable`), and format-aware `TCX Laps` vs `FIT Laps` labels across `ActivityPhaseFilterPanel`, `EditLapsSheet`, and Tier 4.
- **Involved Files / Modules**:
  - `lib/ui/common/telemetry_unavailable_card.dart` (new)
  - `lib/ui/tier1_executive/health_score_panel.dart`, `kpi_cards_grid.dart`, `virtual_coach_panel.dart`
  - `lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`
  - `lib/ui/tier3_correlations/stiffness_scatter_chart.dart`, `gait_duty_ribbon_chart.dart`, `gct_asymmetry_chart.dart`, `fatigue_drift_radar_chart.dart`, `aerobic_decoupling_chart.dart`, `pace_bucket_profile_chart.dart`
  - `lib/ui/tier4_splits/splits_heatmap_table.dart`
  - `lib/ui/header/activity_phase_filter_panel.dart`, `edit_laps_sheet.dart`
  - `lib/ui/dashboard_screen.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Loading `25136401457.zip` produces zero exceptions, zero `NaN`s, zero `0.0` fake RD cells/bars, zero `80/100` fake pillar scores, and zero red warning borders on missing RD/Power KPIs or table cells.
  - [x] Clicking any of the `27` TCX lap rows in Tier 4 opens Sprint 8's GPS Map & Elevation Inspector active on the 380 m track loop (`Grade`, `Pace & GAP`, `HR`, `Cadence` active; `Power`, `GCT`, `L/R Bal`, `k_leg` cleanly disabled).
  - [x] Full-telemetry `.fit` views (`24915433799.zip`, `25271317917.zip`) retain 100% visual & numerical fidelity.

---

### `TASK-50` — Tri-Fixture Diagnostic Report Extension, Full Docker Unit/Counter/4-Viewport Regression Suite & Sprint 9 Golden Visual Evidence (`37`–`42`)
- **Linked Requirements**: `US-56`, `Domain Guidelines §12.5`, `AGENTS.md §1.6`, `Tech-Spec §13.6`
- **Technical Goal**: Extend `DiagnosticExporter` and `diagnostic_report_generator_test.dart` to cover all 3 real fixtures (`24915433799.zip`, `25271317917.zip`, and `25136401457.zip`) plus synthetic placement-inference counter-test verdicts; author comprehensive Pure-Dart unit/counter tests (`hardware_and_tcx_test.dart`) and 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`) widget regression tests (`hardware_and_tcx_widget_test.dart`); migrate any legacy test assertions referencing removed `RunnerProfile` hardware fields; update `test/fixtures/README.md`; and append Sprint 9 Golden PNGs `37`–`42` to `dashboard_screenshots_test.dart` — verified 100% inside Docker.
- **Involved Files / Modules**:
  - `lib/domain/services/diagnostic_exporter.dart`
  - `test/fixtures/README.md`
  - `test/reports/diagnostic_report_generator_test.dart`
  - `test/unit/hardware_and_tcx_test.dart` (new)
  - `test/widget/hardware_and_tcx_widget_test.dart` (new)
  - `test/goldens/dashboard_screenshots_test.dart` (append PNGs `37`–`42`)
- **Docker Verification Commands & DoD**:
  - [x] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [x] `./scripts/test.sh` passes `100%` of existing and new Sprint 9 unit, counter, widget, and regression tests inside Docker with zero external network calls.
  - [x] `./scripts/generate-reports.sh` updates `diagnostic-report.json`, `diagnostic-report.md`, and emits all `42/42` Golden PNGs (`01`–`42`, including Sprint 9 `37`–`42`) cleanly inside Docker.

---

## Sprint 10 — Dedicated Lap, Phase & Map Editor Modal + Compact Dashboard Summary (`US-57` – `US-62`)

| Task ID | Title | Linked Stories | Status |
| :--- | :--- | :---: | :---: |
| `TASK-51` | Pure-Dart Precision Boundary Engine (`LapEditorService` Inverse Lookup, Plateau Escape, Local Shift, Parsers) & `LapEditorMapService` (`O(log M)` Beacon & Telemetry) | `US-57`, `US-60` | `DONE` |
| `TASK-52` | `AppController.applyLapEditorDraft` Atomic Commit API, Sprint 10 Bilingual Copy (`EN`/`IT`) & Compact Non-Expandable `ActivityLapSummaryBar` | `US-58`, `US-59`, `US-62` | `DONE` |
| `TASK-53` | Isolated `LapEditorDraftController` & Responsive `LapPhaseMapEditorModal` Shell (`Apply Changes` / `Cancel`, Phase Chips, Resets; Retiring `EditLapsSheet`) | `US-59` | `DONE` |
| `TASK-54` | Shared `SlippyTileCanvas` Extraction & Draft-Reactive Full-Run Read-Only `FullRunEditorMapView` (60 FPS Beacon, Basemaps, Zoom/`Fit All`, Indoor Fallback) | `US-60` | `DONE` |
| `TASK-55` | Upgraded Callback-Driven `LapEditorTrack` (Adjacent-Lap Duration+Distance Pin-Drag Tooltip & Live Hover Telemetry Strip) + `LapPrecisionListPane` | `US-61` | `DONE` |
| `TASK-56` | Legacy Widget/Golden Test Migration & Sprint 10 Pure-Dart Unit, Counter & 4-Viewport Widget Regression Suite | `US-62` | `DONE` |
| `TASK-57` | Tri-Fixture Diagnostic Invariance Audit (`DiagnosticExporter`) & Sprint 10 Golden Visual Evidence (`43`–`48`) inside Docker | `US-62` | `DONE` |

---

### `TASK-51` — Pure-Dart Precision Boundary Engine (`LapEditorService` Inverse Lookup, Plateau Escape, Local Shift, Parsers) & `LapEditorMapService` (`O(log M)` Beacon & Telemetry)
- **Linked Requirements**: `US-57`, `US-60`, `Domain Guidelines §13.1–13.2, §13.4`, `Tech-Spec §14.2`
- **Technical Goal**: Extend `LapEditorService` with `O(log M)` `interpolateDistanceAtElapsedSec`, deterministic stopped-plateau escape (`resolveDurationStepBoundaryM`), local single-lap boundary shift (`LapLengthBounds`, `computeLapLengthBounds`, `setLapDistanceM`, `setLapDurationSec`), and strict `parseDurationSec` / `parseDistanceKmToMeters` parsers; add `PreparedRawActivity.interpolateDistanceAtElapsedSec`; and create `lap_editor_map_data.dart` + `lap_editor_map_service.dart` for draft-reactive full-run GPS snapshots (`ε = 3.0 m` RDP `> 2500` vertices) and `O(log M)` beacon + 5 s smoothed cursor telemetry resolution (`±15 s / ±75 m` fallback).
- **Involved Files / Modules**:
  - `lib/domain/services/lap_editor_service.dart`
  - `lib/domain/models/heuristic_phase_detection.dart`
  - `lib/domain/models/lap_editor_map_data.dart` (new)
  - `lib/domain/services/lap_editor_map_service.dart` (new)
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Zero Flutter UI imports in `lib/domain/`; zero modifications to Sprint 1–9 biomechanical/scoring engines.
  - [x] `interpolateDistanceAtElapsedSec` is monotonic, finite, and deterministic across stopped plateaus; steppers escape plateaus cleanly.
  - [x] Case A (`1..N-1`) shifts only `b_i`, Case B (`N`) shifts only `b_{N-1}`, `N == 1` returns `canEditLength == false`, and `sum(D_k) == D_raw_total` (`±0.01 m`).

---

### `TASK-52` — `AppController.applyLapEditorDraft` Atomic Commit API, Sprint 10 Bilingual Copy (`EN`/`IT`) & Compact Non-Expandable `ActivityLapSummaryBar`
- **Linked Requirements**: `US-58`, `US-59`, `US-62`, `PRD §14.1, §14.4`, `Domain Guidelines §13.4.4`, `Tech-Spec §14.3, §14.5.1`
- **Technical Goal**: Add `AppController.applyLapEditorDraft(...)` committing a validated modal draft in a single `_runAnalyzePrepared()` + `notifyListeners()` pass; implement all Sprint 10 `EN`/`IT` keys in `AppStrings` (Domain §13.4.4 + PRD §14.4); build the compact non-expandable `ActivityLapSummaryBar` (source badge, included/total laps, distance/percentage, duration, slim `12 px` proportional visual phase strip with hatched exclusions, `Active Only`/`All Laps` presets, integrated heuristic suggestion banner, and primary `Edit Laps & Map` CTA); mount it in `DashboardScreen` and delete legacy `activity_phase_filter_panel.dart`.
- **Involved Files / Modules**:
  - `lib/state/app_controller.dart`
  - `lib/l10n/app_strings.dart`
  - `lib/ui/header/activity_lap_summary_bar.dart` (new)
  - `lib/ui/dashboard_screen.dart`
  - Delete `lib/ui/header/activity_phase_filter_panel.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] `ActivityLapSummaryBar` is strictly non-expandable and renders with zero RenderFlex overflow across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` and `IT`.
  - [x] `Active Only`, `All Laps`, and `Create & Exclude Phase Laps` apply cleanly while preserving `US-43` scroll offset.
  - [x] `applyLapEditorDraft` increments `analysisRevision` exactly once on valid draft and rejects §10.8.1 violations cleanly.

---

### `TASK-53` — Isolated `LapEditorDraftController` & Responsive `LapPhaseMapEditorModal` Shell (`Apply Changes` / `Cancel`, Phase Chips, Resets; Retiring `EditLapsSheet`)
- **Linked Requirements**: `US-59`, `PRD §14.1`, `Tech-Spec §14.5.2`
- **Technical Goal**: Build `LapEditorDraftController` isolating all draft lap/phase/filter edits and owning `ValueNotifier<double?> cursorDistanceM`; build the unified responsive `LapPhaseMapEditorModal` (Desktop `>= 1024 px` centered dark-lab dialog with 2-column split workspace; Tablet/Mobile `< 1024 px` full-screen responsive modal) with live draft header summary, `Unsaved Draft` badge, Present-Only Phase Chips, quick resets (`FIT`/`TCX Laps`, `Auto 1 km`, `Active Only`, `All Laps`), guardrail banner, and sticky `Cancel` / `Apply Changes` footer; wire `open_lap_editor_modal_btn` from `ActivityLapSummaryBar`; and delete legacy `edit_laps_sheet.dart`.
- **Involved Files / Modules**:
  - `lib/ui/header/lap_editor/lap_editor_draft_controller.dart` (new)
  - `lib/ui/header/lap_editor/lap_phase_map_editor_modal.dart` (new)
  - `lib/ui/header/activity_lap_summary_bar.dart` (wire `showLapPhaseMapEditorModal`)
  - Delete `lib/ui/header/edit_laps_sheet.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] All edits inside the modal trigger `0` `AppController` notifications/recalculations while open.
  - [x] `Cancel` / `×` / `Esc` discards all draft edits with unchanged `analysisRevision` and `US-43` scroll position; `Apply Changes` commits atomically in `1` recalculation.
  - [x] Zero RenderFlex overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` and `IT`.

---

### `TASK-54` — Shared `SlippyTileCanvas` Extraction & Draft-Reactive Full-Run Read-Only `FullRunEditorMapView` (60 FPS Beacon, Basemaps, Zoom/`Fit All`, Indoor Fallback)
- **Linked Requirements**: `US-60`, `US-13`, `Domain Guidelines §13.4`, `Tech-Spec §14.4`
- **Technical Goal**: Extract the reusable `SlippyTileCanvas` (`lib/ui/common/slippy_tile_canvas.dart`) from `SlippyMapViewport` (keeping Sprint 8's `SlippyMapViewport` 100% regression-free), and build `FullRunEditorMapView` rendering the full-run draft polylines (phase-colored solid included laps with dark casing + `+1.0 px` selected-lap spotlight, dashed slate excluded laps, `A`/`B` & interior boundary markers), the 60 FPS `ValueNotifier<double?>` cursor beacon painter, 3-way basemap switcher (`Dark Matter` / `OSM` / `Topo`), `+`/`-` Zoom, `Fit All`, local-processing attribution, and clean `"Indoor / No GPS Track"` fallback when `hasValidGpsTrack == false`.
- **Involved Files / Modules**:
  - `lib/ui/common/slippy_tile_canvas.dart` (new)
  - `lib/ui/tier4_splits/lap_inspector/slippy_map_viewport.dart` (delegate to `SlippyTileCanvas`)
  - `lib/ui/header/lap_editor/full_run_editor_map_view.dart` (new)
  - `lib/ui/header/lap_editor/lap_phase_map_editor_modal.dart` (mount `FullRunEditorMapView`)
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Hovering/dragging timeline repaints only the beacon layer (`RepaintBoundary` isolated) with zero polyline rebuilds.
  - [x] Raw mouse-wheel/trackpad scrolling over the map never traps modal scroll (`US-13`).
  - [x] Indoor/GPS-less activities render `lap_editor_map_indoor_fallback` with zero network tile requests.

---

### `TASK-55` — Upgraded Callback-Driven `LapEditorTrack` (Adjacent-Lap Duration+Distance Pin-Drag Tooltip & Live Hover Telemetry Strip) + `LapPrecisionListPane`
- **Linked Requirements**: `US-61`, `Domain Guidelines §13.2.3, §13.3`, `Tech-Spec §14.5.2–14.5.3`
- **Technical Goal**: Refactor `LapEditorTrack` to callback-driven props backed by `LapEditorDraftController`, upgrade its pin-drag tooltip to show both adjacent laps' individual `Duration • Distance km` (`L{k}: MM:SS • X.XX km | L{k+1}: MM:SS • X.XX km`) + `@ {km} ({elapsed})` context + Amber `50 m` clamp cue, add hover/scrub propagation into `cursorDistanceM` and the fixed-height zero-flicker Live Hover Telemetry Strip; build `LapPrecisionListPane` combining the pinned Precision Length Editor (`Duration` `MM:SS`/`H:MM:SS`/`sec` + `±1s`/`±5s` steppers; `Distance km` `.`/`,` + `±0.01`/`±0.05 km` steppers; bidirectional sync; `N == 1` disabled guard) with the integrated scrollable lap list (`1..N`, tap-to-select, phase pills, `Split`, `Merge ↓`, `>= 44 px` Include/Exclude switch).
- **Involved Files / Modules**:
  - `lib/ui/header/lap_editor_track.dart`
  - `lib/ui/header/lap_editor/lap_precision_list_pane.dart` (new)
  - `lib/ui/header/lap_editor/lap_phase_map_editor_modal.dart` (wire `LapEditorTrack` + `LapPrecisionListPane`)
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Pin drag displays adjacent-lap Duration + Distance tooltip and moves the map beacon in lockstep; hitting `50 m` highlights the clamped lap in Amber.
  - [x] Editing Duration or Distance (via input or steppers) updates the counterpart field, adjacent lap, timeline pin, and map boundary marker immediately; malformed inputs revert cleanly; `N == 1` disables length inputs with localized hint.
  - [x] Live Hover Telemetry Strip maintains fixed min-height with zero vertical layout flicker.

---

### `TASK-56` — Legacy Widget/Golden Test Migration & Sprint 10 Pure-Dart Unit, Counter & 4-Viewport Widget Regression Suite
- **Linked Requirements**: `US-62`, `Domain Guidelines §13.4.3`, `Tech-Spec §14.6`
- **Technical Goal**: Migrate existing widget tests referencing retired `ActivityPhaseFilterPanel` / `EditLapsSheet` to `ActivityLapSummaryBar` + `LapPhaseMapEditorModal`, and author comprehensive Sprint 10 Pure-Dart unit/counter tests (`lap_precision_editor_test.dart`) and 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`) widget regression tests (`lap_editor_modal_widget_test.dart`) running 100% offline inside Docker.
- **Involved Files / Modules**:
  - `test/unit/lap_precision_editor_test.dart` (new)
  - `test/widget/lap_editor_modal_widget_test.dart` (new)
  - `test/widget/phase_filter_widget_test.dart`, `test/widget/lap_editor_widget_test.dart`, `test/widget/activity_trimming_widget_test.dart`, `test/widget/mobile_responsive_widget_test.dart` (migrate cleanly)
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [x] `./scripts/test.sh` passes `100%` of existing and new Sprint 10 unit, counter, and 4-viewport widget tests inside Docker with zero external network calls.

---

### `TASK-57` — Tri-Fixture Diagnostic Invariance Audit (`DiagnosticExporter`) & Sprint 10 Golden Visual Evidence (`43`–`48`) inside Docker
- **Linked Requirements**: `US-62`, `Domain Guidelines §13.4.3`, `AGENTS.md §1.6`, `Tech-Spec §14.6`
- **Technical Goal**: Extend `DiagnosticExporter` and `diagnostic_report_generator_test.dart` with the `sprint10PrecisionEditor` audit block confirming bit-for-bit Sprint 1–9 tri-fixture invariance (`24915433799.zip` `84/100`, `25271317917.zip` `71/100`, `25136401457.zip` `2/4` pillars `83/100`) plus local-boundary-shift & stopped-plateau verification metrics; migrate legacy Golden PNG tests (`15`–`18`, `20`, `23`, `25`, `28`–`30`) cleanly; and append Sprint 10 Golden PNGs `43`–`48` wrapped in `LapMapTileProviderScope(tileBuilder: offlineProceduralMapTileBuilder, ...)` inside Docker.
- **Involved Files / Modules**:
  - `lib/domain/services/diagnostic_exporter.dart`
  - `test/reports/diagnostic_report_generator_test.dart`
  - `test/goldens/dashboard_screenshots_test.dart` (migrate affected legacy Goldens + append `43`–`48`)
- **Docker Verification Commands & DoD**:
  - [x] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [x] `./scripts/test.sh` passes `100%` inside Docker.
  - [x] `./scripts/generate-reports.sh` updates `diagnostic-report.json` / `diagnostic-report.md` and emits all `48/48` Golden PNGs (`01`–`48`, including Sprint 10 `43`–`48`) cleanly inside Docker.

---

## Sprint 11 — Elevation-First Lap Editor Timeline, Sticky Tier 4 Header, Unified Scroll-Safe Chart Zoom & Separated Pace/GAP Lap Inspector Overlays (`US-63` – `US-66`)

| Task ID | Title | Linked Stories | Status |
| :--- | :--- | :---: | :---: |
| `TASK-58` | Pure-Dart 1D/2D `ChartZoomViewport` Engine, Shared `ChartZoomToolbar` & `Ctrl`/`Cmd` Scroll-Safe Gesture Helpers + Sprint 11 Bilingual Keys (`EN`/`IT`) | `US-65`, `US-66` | `DONE` |
| `TASK-59` | Elevation-First `LapEditorTrack` (`LapTrackTelemetry` Domain Helper, Independent `Elevation`/`Pace`/`HR` Toggles, `12.0 m` Floor, Live Grade Strip, Indoor Fallback & `Ctrl`/`Cmd` Wheel Zoom) | `US-63`, `US-65` | `DONE` |
| `TASK-60` | Sticky 18-Column TIER 4 Header (`CustomScrollView` + `SliverSplitsHeatmapTable`, Zero-Drift Bidirectional Horizontal Sync, Non-Blocking Tooltips & Standalone Box Compatibility) | `US-64` | `DONE` |
| `TASK-61` | Unified Scroll-Safe Chart Zoom & Pan Across TIER 2 Chart 1 (1D) & TIER 3 Charts 2 (2D), 3, 4, 5 (1D) (Charts 6 & 7A Strictly Excluded) | `US-65` | `DONE` |
| `TASK-62` | Separated `Pace` & `GAP` Independent Overlays in Lap Detail Inspector (`LapOverlayMetric.pace`/`gap`, Unified Inverted Right Y-Axis Union Bounds, Max-2 FIFO & Indoor Fallback) | `US-66` | `DONE` |
| `TASK-63` | Sprint 11 Pure-Dart Unit/Counter Suite, 4-Viewport Widget Regression Suite, Legacy Test Migration, Tri-Fixture Diagnostic Invariance & Golden PNGs (`49`–`54`) inside Docker | `US-63`–`US-66` | `DONE` |

---

### `TASK-58` — Pure-Dart 1D/2D `ChartZoomViewport` Engine, Shared `ChartZoomToolbar` & `Ctrl`/`Cmd` Scroll-Safe Gesture Helpers + Sprint 11 Bilingual Keys (`EN`/`IT`)
- **Linked Requirements**: `US-65`, `US-66`, `US-13`, `Domain Guidelines §14.3.1, §14.5.2`, `PRD §15.3`, `Tech-Spec §15.2, §15.7`
- **Technical Goal**: Build the zero-dependency Pure-Dart `ChartZoomViewport1D` and `ChartZoomViewport2D` immutable viewport math models (`1.0×`–`10.0×` cursor-anchored focal zoom, clamped pan, step helpers), create the shared UI `ChartZoomToolbar`, `handleChartZoomPointerSignal` (`Ctrl`/`Cmd` modifier-gated so unmodified wheel never traps page/modal scroll), and `ChartZoomViewportBar`, and implement all 16 Sprint 11 bilingual (`EN`/`IT`) localization keys in `AppStrings`.
- **Involved Files / Modules**:
  - `lib/domain/models/chart_zoom_viewport.dart` (new — 0 Flutter imports)
  - `lib/ui/common/chart_zoom_controls.dart` (new: `ChartZoomToolbar`, `handleChartZoomPointerSignal`, `ChartZoomViewportBar`)
  - `lib/l10n/app_strings.dart` (add all 12 Domain §14.5.2 keys + 4 PRD §15.3 keys in `EN` and `IT`)
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [ ] Zero Flutter UI imports in `lib/domain/models/chart_zoom_viewport.dart`; `pubspec.yaml` untouched.
  - [ ] `ChartZoomToolbar` exposes `${keyPrefix}_zoom_out_btn`, `${keyPrefix}_zoom_badge`, `${keyPrefix}_zoom_in_btn`, `${keyPrefix}_zoom_reset_btn` with proper disabled states at `1.0×` and `10.0×`.
  - [ ] `handleChartZoomPointerSignal` returns `false` without registering on `pointerSignalResolver` whenever `!isControlPressed && !isMetaPressed`.

---

### `TASK-59` — Elevation-First `LapEditorTrack` (`LapTrackTelemetry` Domain Helper, Independent `Elevation`/`Pace`/`HR` Toggles, `12.0 m` Floor, Live Grade Strip, Indoor Fallback & `Ctrl`/`Cmd` Wheel Zoom)
- **Linked Requirements**: `US-63`, `US-65`, `US-13`, `Domain Guidelines §14.1, §14.3.2`, `Tech-Spec §15.3`
- **Technical Goal**: Create Pure-Dart `lap_track_telemetry.dart` (`LapTrackStreamAvailability`, `LapTrackToggleState.defaultFor`, `LapTrackGlobalSeries` with `12.0 m` elevation span floor, inverted Pace `>= 30 s/km`, HR `>= 10 bpm`), add Stage 3 smoothed `gradePercent` to `LapEditorCursorTelemetry` / `LapEditorMapService.resolveCursorTelemetry`, and refactor `LapEditorTrack` to render Elevation-first with 3 independent toggles (`Elevation`, `Pace`, `HR`), indoor fallback, upgraded altitude/grade hover strip, and the shared `ChartZoomViewport1D` + `Ctrl`/`Cmd` wheel zoom contract.
- **Involved Files / Modules**:
  - `lib/domain/models/lap_track_telemetry.dart` (new — 0 Flutter imports)
  - `lib/domain/models/lap_editor_map_data.dart` (add `double? gradePercent` to `LapEditorCursorTelemetry`)
  - `lib/domain/services/lap_editor_map_service.dart` (populate `gradePercent` in `resolveCursorTelemetry`)
  - `lib/ui/header/lap_editor_track.dart` (Elevation-first painter, `lap_track_toggle_elevation`/`pace`/`hr` chips, upgraded hover strip, `ChartZoomViewport1D`, `ChartZoomToolbar`, `ChartZoomViewportBar`, `Ctrl`/`Cmd` wheel)
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [ ] Outdoor runs open with `Elevation` ON (`#64748B` fill + `#94A3B8` ridge, `12.0 m` floor), `Pace` OFF, `HR` OFF; any `0..3` combination toggles cleanly on zoom-invariant global Y-axes.
  - [ ] Indoor / altitude-less runs disable `Elevation` with localized tooltip and auto-enable `Pace` (or `HR` if no Pace).
  - [ ] Hover strip displays `L{k} ({Phase})`, km, elapsed time, `{z} m`, `{+g.g%}`, Pace, and HR with zero vertical flicker.
  - [ ] Unmodified wheel scroll over `LapEditorTrack` bubbles to modal scroll; `Ctrl`/`Cmd` + wheel zooms (`1.0×`–`10.0×`); boundary pin drag always takes precedence over background pan.

---

### `TASK-60` — Sticky 18-Column TIER 4 Header (`CustomScrollView` + `SliverSplitsHeatmapTable`, Zero-Drift Bidirectional Horizontal Sync, Non-Blocking Tooltips & Standalone Box Compatibility)
- **Linked Requirements**: `US-64`, `US-13`, `US-16`, `US-43`, `Domain Guidelines §14.2`, `Tech-Spec §15.4`
- **Technical Goal**: Migrate `DashboardScreen`'s `dashboard_main_scroll_view` to `CustomScrollView` and implement `SliverSplitsHeatmapTable` (`SliverMainAxisGroup` + `SliverPersistentHeader(pinned: true)` for the 18-column header row) with a zero-dependency guarded bidirectional horizontal `ScrollController` sync pair between the pinned header (`tier4_header_horizontal_scroll`) and body (`tier4_metrics_scroll_view`), subtle pinned elevation shadow, non-blocking `ScientificHeaderTooltip` overlays, and 100% preserved standalone `SplitsHeatmapTable` box-widget compatibility for existing widget tests.
- **Involved Files / Modules**:
  - `lib/ui/dashboard_screen.dart`
  - `lib/ui/tier4_splits/splits_heatmap_table.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [ ] Scrolling down `24915433799.zip` (`29` rows) keeps `tier4_sticky_header_row` (frozen `SPLIT` + Columns 2–18) pinned at the top of the viewport with crisp bottom elevation shadow.
  - [ ] Horizontal scroll of header and body stays locked with `0.0 px` drift; all 18 `ScientificHeaderTooltip` triggers work cleanly while pinned without clipping or trapping wheel scroll.
  - [ ] `US-43` scroll-position preservation and all existing standalone `SplitsHeatmapTable` widget tests remain 100% green.

---

### `TASK-61` — Unified Scroll-Safe Chart Zoom & Pan Across TIER 2 Chart 1 (1D) & TIER 3 Charts 2 (2D), 3, 4, 5 (1D) (Charts 6 & 7A Strictly Excluded)
- **Linked Requirements**: `US-65`, `US-13`, `Domain Guidelines §14.3`, `Tech-Spec §15.5`
- **Technical Goal**: Integrate `ChartZoomViewport1D`/`ChartZoomViewport2D`, `ChartZoomToolbar`, `ChartZoomViewportBar`, `Ctrl`/`Cmd` + wheel zoom, 2-finger pinch, and clamped drag-to-pan across Tier 2 Chart 1 (`SynchronizedExplorerChart`), Tier 3 Chart 2 (`StiffnessScatterChart`, 2D uniform X+Y + dynamic X/Y ticks + clipped $T_1 \rightarrow T_3$ centroids/vector), Chart 3 (`GaitDutyRibbonChart`), Chart 4 (`GctAsymmetryChart`), and Chart 5 (`AerobicDecouplingChart`, preserving exact session-level H1/H2 & OLS regression without recomputation), while keeping Charts 6 & 7A strictly non-zoomable.
- **Involved Files / Modules**:
  - `lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`
  - `lib/ui/tier3_correlations/stiffness_scatter_chart.dart`
  - `lib/ui/tier3_correlations/gait_duty_ribbon_chart.dart`
  - `lib/ui/tier3_correlations/gct_asymmetry_chart.dart`
  - `lib/ui/tier3_correlations/aerobic_decoupling_chart.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [ ] All 5 charts render compact `-` / `1.0×` / `+` / `Reset` controls with zero RenderFlex overflow across `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` and `IT`.
  - [ ] Unmodified mouse-wheel scroll NEVER blocks page vertical scrolling; `Ctrl`/`Cmd` + wheel zooms anchored at cursor (`1.0×`–`10.0×`).
  - [ ] Chart 2 updates dynamic X/Y ticks and clips $T_1 \rightarrow T_3$ cleanly; Chart 5 keeps exact session-level H1/H2 & OLS regression; Charts 6 & 7A have zero zoom UI or listeners.

---

### `TASK-62` — Separated `Pace` & `GAP` Independent Overlays in Lap Detail Inspector (`LapOverlayMetric.pace`/`gap`, Unified Inverted Right Y-Axis Union Bounds, Max-2 FIFO & Indoor Fallback)
- **Linked Requirements**: `US-66`, `Domain Guidelines §14.4`, `Tech-Spec §15.6`
- **Technical Goal**: Replace composite `LapOverlayMetric.paceGap` with independent `LapOverlayMetric.pace` and `LapOverlayMetric.gap` across domain models, `LapInspectorService` (adding `isUnifiedPaceGapPair`, `computeUnifiedPaceGapStats`, `defaultOverlaysFor`), `AppController`, `AppStrings`, and `LapElevationOverlayChart`, enforcing a single unified inverted Right Y-Axis (`min span >= 30 s/km`) whenever `{pace, gap}` are both active, solid `#22D3EE` when `gap` is sole overlay, Max-2 FIFO concurrency, default `[pace, gap]` outdoor, and `[pace]` + disabled `GAP` indoor.
- **Involved Files / Modules**:
  - `lib/domain/models/lap_inspector_data.dart`
  - `lib/domain/services/lap_inspector_service.dart`
  - `lib/state/app_controller.dart`
  - `lib/l10n/app_strings.dart`
  - `lib/ui/tier4_splits/lap_inspector/lap_elevation_overlay_chart.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [ ] Zero references to removed `LapOverlayMetric.paceGap` remain in `lib/` or `test/`.
  - [ ] Outdoor laps open with `[pace, gap]` plotted on one unified inverted Right Y-Axis (`lap_inspector_unified_pace_axis_hint`), with GAP strictly above Pace on climbs.
  - [ ] Pairing `GAP + HR` or `Pace + Power` renders clean dual-axis framing with `[min–max unit]` secondary pill; 3rd chip triggers FIFO; indoor laps open with `[pace]` and disable `GAP` with `"Requires Elevation Data"` tooltip.

---

### `TASK-63` — Sprint 11 Pure-Dart Unit/Counter Suite, 4-Viewport Widget Regression Suite, Legacy Test Migration, Tri-Fixture Diagnostic Invariance & Golden PNGs (`49`–`54`) inside Docker
- **Linked Requirements**: `US-63`, `US-64`, `US-65`, `US-66`, `Domain Guidelines §14.5`, `AGENTS.md §1.6`, `Tech-Spec §15.7`
- **Technical Goal**: Migrate any legacy tests referencing `LapOverlayMetric.paceGap` or unmodified `LapEditorTrack` wheel zoom; author comprehensive Pure-Dart unit/counter tests (`test/unit/sprint11_ergonomics_test.dart`) and 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`) widget regression tests (`test/widget/sprint11_ergonomics_widget_test.dart`); extend `DiagnosticExporter` & `diagnostic_report_generator_test.dart` with the `sprint11Ergonomics` audit block confirming exact Sprint 1–10 tri-fixture invariance (`84/100`, `71/100`, `83/100`); and append Sprint 11 Golden PNGs `49`–`54` to `test/goldens/dashboard_screenshots_test.dart` — verified 100% inside Docker.
- **Involved Files / Modules**:
  - `test/unit/sprint11_ergonomics_test.dart` (new)
  - `test/widget/sprint11_ergonomics_widget_test.dart` (new)
  - `test/unit/lap_inspector_test.dart`, `test/widget/lap_inspector_widget_test.dart`, `test/widget/lap_editor_modal_widget_test.dart`
  - `lib/domain/services/diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart`
  - `test/goldens/dashboard_screenshots_test.dart`
- **Docker Verification Commands & DoD**:
  - [ ] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [ ] `./scripts/test.sh` passes `100%` of existing and new Sprint 11 unit, counter, and 4-viewport widget tests inside Docker with zero external network calls.
  - [ ] `./scripts/generate-reports.sh` updates `diagnostic-report.json` / `diagnostic-report.md` and emits all `54/54` Golden PNGs (`01`–`54`, including Sprint 11 `49`–`54`) cleanly inside Docker.


---

## Sprint 12 — Tier 2 Chart 1 Free Individual Track Selection, Max-2 FIFO & Smart Dual-Axis (`US-67` – `US-69`)

| Task ID | Title | Linked Stories | Status |
| :--- | :--- | :---: | :---: |
| `TASK-64` | Pure-Dart 14-Track `ExplorerMetric` Models & `ExplorerTrackService` (Block-Clamped Smoother, Availability, Max-2 FIFO, Continuity & Smart Dual/Unified Axis Framing) | `US-67` | `DONE` |
| `TASK-65` | Sprint 12 Bilingual Localization (`EN`/`IT`) in `AppStrings` & Updated Free-Explorer Chart 1 Reading Guide in `ChartReadingGuideBuilder` | `US-68`, `US-69` | `DONE` |
| `TASK-66` | Tier 2 Chart 1 (`SynchronizedExplorerChart`) Refactor — 14 Individual Chips (No Preset Bar), Smart Dual/Unified Y-Axis Painter, `50.0%` & `0.0%` Guards, `0`-Track Hint & Live Scrub Readout | `US-68` | `DONE` |
| `TASK-67` | Legacy Test Migration, Sprint 12 Pure-Dart Unit/Counter Suite, 4-Viewport Widget Regression Suite, Tri-Fixture Diagnostic Invariance & Golden PNGs (`55`–`58`) inside Docker | `US-67`–`US-69` | `DONE` |

---

### `TASK-64` — Pure-Dart 14-Track `ExplorerMetric` Models & `ExplorerTrackService` (Block-Clamped Smoother, Availability, Max-2 FIFO, Continuity & Smart Dual/Unified Axis Framing)
- **Linked Requirements**: `US-67`, `Domain Guidelines §15.1–15.3`, `Tech-Spec §16.2`
- **Technical Goal**: Create Pure-Dart `explorer_metric.dart` (14-value `ExplorerMetric` enum, `ExplorerTrackAvailability`, `ExplorerAxisBounds`, `ExplorerResolvedSeries`, `ExplorerElevationBackdropBounds`, `ExplorerRenderPlan`) and `explorer_track_service.dart` (elevation validity detector, raw + 15 s block-clamped rolling smoother respecting `segmentId` boundaries, sensor-availability resolver, default/indoor fallback & phase-filter continuity reconciler, Max-2 FIFO queue reducer, unified `{pace, gap}` union-bounds calculator, `gctBalance` `[49.5, 50.5]` & `grade` zero-crossing reference metadata, `12.0 m` elevation floor, and value/tick formatters).
- **Involved Files / Modules**:
  - `lib/domain/models/explorer_metric.dart` (new — 0 Flutter imports)
  - `lib/domain/services/explorer_track_service.dart` (new — 0 Flutter imports)
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Zero Flutter UI imports in `lib/domain/`; `pubspec.yaml` untouched.
  - [x] Block-clamped smoothing never averages across `segmentId` discontinuity boundaries.
  - [x] `{pace, gap}` in either `[pace, gap]` or `[gap, pace]` order merges onto a single unified inverted `leftAxisBounds` (`minSpan >= 30.0 s/km`) with `rightAxisBounds == null`.
  - [x] `gctBalance` enforces `[49.5, 50.5]` + `showSymmetryRef50 == true`; `grade` sets `showZeroRef = (min < 0 && max > 0)`; `0`-track empty state is cleanly represented.

---

### `TASK-65` — Sprint 12 Bilingual Localization (`EN`/`IT`) in `AppStrings` & Updated Free-Explorer Chart 1 Reading Guide in `ChartReadingGuideBuilder`
- **Linked Requirements**: `US-68`, `US-69`, `Domain Guidelines §15.4.2, §15.5.2`, `PRD §16.4`, `Tech-Spec §16.4`
- **Technical Goal**: Add all 19 Sprint 12 bilingual (`EN`/`IT`) copy keys and `explorerTrackLabel(ExplorerMetric)` helper to `AppStrings`, and update `ChartReadingGuideBuilder` `'chart1_explorer'` / `'chart1_timeseries'` with §15.4.2's free Max-2 explorer reading guide in both English and Italian.
- **Involved Files / Modules**:
  - `lib/l10n/app_strings.dart`
  - `lib/domain/services/chart_reading_guide_builder.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] All 19 keys in PRD §16.4 are implemented in both `EN` and `IT` with zero untranslated strings.
  - [x] Chart 1's Reading Guide accurately documents Max-2 FIFO selection, Left solid / Right dashed dual axes, unified inverted `Pace + GAP` scaling, classic pairings, and reading trend divergence rather than visual crossings.

---

### `TASK-66` — Tier 2 Chart 1 (`SynchronizedExplorerChart`) Refactor — 14 Individual Chips (No Preset Bar), Smart Dual/Unified Y-Axis Painter, `50.0%` & `0.0%` Guards, `0`-Track Hint & Live Scrub Readout
- **Linked Requirements**: `US-68`, `Domain Guidelines §15.1–15.4`, `PRD §16.1`, `Tech-Spec §16.3`
- **Technical Goal**: Retire `ExplorerTrackType` and the legacy 7-preset dropdown in `SynchronizedExplorerChart`; build the 14-chip individual toggle wrap (`chart1_track_chip_*`) + `Max 2 tracks` badge (`chart1_max_two_hint`) with strictly NO preset bar; wire cached `ExplorerRenderPlan` + new-file vs. phase-filter continuity; render smart Left solid / Right dashed dual Y-axes vs. unified inverted `Pace + GAP` Left Y-Axis (`chart1_unified_pace_gap_pill`), `min/km ↑ faster` / compact `↑ faster` cues, `50.0%` symmetry & `0.0%` grade reference lines, `0`-track elevation-only hint (`chart1_empty_tracks_hint`), and fixed-height dynamic scrub readout (`chart1_scrub_readout`) while preserving Distance/Time, Raw/Smoothed, `1.0×`–`10.0×` zoom, `12.0 m` Elevation backdrop, and `║` discontinuity breaks.
- **Involved Files / Modules**:
  - `lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Zero references to removed `ExplorerTrackType` remain in `lib/`; strictly zero preset buttons or preset rows rendered.
  - [x] Default load activates `[pace, gap]` on unified inverted Left Y-Axis (outdoor) or `[pace]` (indoor); tapping a 3rd chip triggers FIFO replacement; deselecting all shows pure Elevation backdrop + hint.
  - [x] Dashed secondary stroke renders visibly dashed; `50.0%` and `0.0%` reference lines anchor to their track's axis side; zero RenderFlex overflow across `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` and `IT`.

---

### `TASK-67` — Legacy Test Migration, Sprint 12 Pure-Dart Unit/Counter Suite, 4-Viewport Widget Regression Suite, Tri-Fixture Diagnostic Invariance & Golden PNGs (`55`–`58`) inside Docker
- **Linked Requirements**: `US-67`, `US-68`, `US-69`, `Domain Guidelines §15.5`, `AGENTS.md §1.6`, `Tech-Spec §16.5`
- **Technical Goal**: Migrate any legacy tests referencing `ExplorerTrackType` / old Chart 1 axis helpers; author Pure-Dart unit & counter-tests (`test/unit/sprint12_explorer_tracks_test.dart`) and 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`) widget regression tests (`test/widget/sprint12_explorer_tracks_widget_test.dart`); extend `DiagnosticExporter` & `diagnostic_report_generator_test.dart` with `sprint12ExplorerTracks` confirming exact Sprint 1–11 tri-fixture invariance (`84/100`, `71/100`, `83/100`); and append Sprint 12 Golden PNGs `55`–`58` to `test/goldens/dashboard_screenshots_test.dart` — verified 100% inside Docker.
- **Involved Files / Modules**:
  - `test/unit/sprint12_explorer_tracks_test.dart` (new)
  - `test/widget/sprint12_explorer_tracks_widget_test.dart` (new)
  - Legacy test files referencing `ExplorerTrackType` (migrate cleanly)
  - `lib/domain/services/diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart`
  - `test/goldens/dashboard_screenshots_test.dart` (append PNGs `55`–`58`)
- **Docker Verification Commands & DoD**:
  - [x] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [x] `./scripts/test.sh` passes `100%` of existing and new Sprint 12 unit, counter, and 4-viewport widget tests inside Docker with zero external network calls.
  - [x] `./scripts/generate-reports.sh` updates `diagnostic-report.json` / `diagnostic-report.md` and emits all `58/58` Golden PNGs (`01`–`58`, including Sprint 12 `55`–`58`) cleanly inside Docker.


---

## Sprint 13 — Per-Lap Run Type Evaluation, Smart Multi-Intensity Auto-Activation & Hybrid Tier 1–4 Calibration (`US-70` – `US-74`)

| Task ID | Title | Linked Stories | Status |
| :--- | :--- | :---: | :---: |
| `TASK-68` | Pure-Dart Per-Lap Run-Type Models, 5-Zone `detectLapRunType` / `detectPerLapRunTypes`, Smart Auto-Activation (`detectRecommendedRunTypeMode`), Split/Merge Reset & 2-Pass Sample `ORI`/Cadence Binding | `US-70` | `DONE` |
| `TASK-69` | Tier 1 Hybrid Per-Lap Calibration (`SplitSummary` Active Aggregates, Active-Time-Weighted Pillars 1–2, Work-Bout `BFDI` Isolation Guard, Per-Lap KPI Status Badges, `"Per-Lap Target"` Tooltips & Virtual Coach Composite Rules) | `US-71` | `DONE` |
| `TASK-70` | Header 7-Option Cyan `Per-Lap Run Type` Selector (`TopControlBar`), Non-Destructive `AppController` Mode State, `ActivityLapSummaryBar` Intensity Mix Pill & Upgraded Lap Editor Ergonomics (`LapEditorDraftController`, Always-Visible Dropdown, Stepper, Ribbon Labels & Reset) | `US-72` | `DONE` |
| `TASK-71` | Tier 4 Conditional `TYPE` / `TIPO` Column & Sticky-Header Sync (`SplitsHeatmapTable` / `SliverSplitsHeatmapTable`), `Auto 1 km` Overlap Mapping, Per-Lap Tooltips & Reading Guides, Per-Lap Lap Inspector (`LapGpsMapView` Fix) & Tier 2 Chart 1 Scrub Readout Coherence | `US-73` | `DONE` |
| `TASK-72` | Sprint 13 Bilingual Localization (`EN`/`IT`), Expanded Tri-Fixture + `All Laps (10/10)` Diagnostic Report, Pure-Dart Unit/Counter Suite, 4-Viewport Docker Widget Regression Suite & Golden PNGs (`59`–`63`) inside Docker | `US-74` | `DONE` |

---

### `TASK-68` — Pure-Dart Per-Lap Run-Type Models, 5-Zone `detectLapRunType` / `detectPerLapRunTypes`, Smart Auto-Activation (`detectRecommendedRunTypeMode`), Split/Merge Reset & 2-Pass Sample `ORI`/Cadence Binding
- **Linked Requirements**: `US-70`, `Domain Guidelines §16.1–§16.3`, `Tech-Spec §17.2–§17.3.2, §17.3.5`
- **Technical Goal**: Add `RunTypeMode` (`singleSession`, `perLap`) and `SessionRunType.intensityOrder` without mutating the 6 physiological zones; add `EditableLap.manualRunType` (with `clearManualRunType` in `copyWith`, `==`, `hashCode`) and run-type fields on `SplitSummary` & `AnalyzedActivity`; implement `RunTypeDetector.detectLapRunType`, fast O(N) `detectPerLapRunTypes`, and `detectRecommendedRunTypeMode` (Long Run Protection Guard + Conditions A & B); wire split/merge override reset & `setLapRunType`/`clearAllManualRunTypes` in `LapEditorService`; and upgrade `ActivityAnalyzer.analyzePrepared` to perform 2-pass per-lap sample binding for `BiomechanicsEngine.computeSamplePoint` (`ORI` & `referenceCadenceSpm`).
- **Involved Files / Modules**:
  - `lib/domain/models/session_run_type.dart`
  - `lib/domain/models/editable_lap.dart`
  - `lib/domain/models/split_summary.dart`
  - `lib/domain/models/analyzed_activity.dart`
  - `lib/domain/services/run_type_detector.dart`
  - `lib/domain/services/lap_editor_service.dart`
  - `lib/domain/services/activity_analyzer.dart`
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep `SessionRunType` strictly the 6 physiological intensity zones (`recovery`..`intervalSpeed`) so zero existing `switch` expressions or `RunTypeCoefficients` are polluted.
  - *Strategic Foresight*: Keep `EditableLap` free of profile-dependent auto-detected fields so switching `RunnerProfile` refreshes `Auto` lap classifications automatically without mutating user lap definitions.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Zero Flutter UI imports in `lib/domain/`; `pubspec.yaml` untouched.
  - [x] `detectLapRunType` never returns `SessionRunType.longRun`; enforces standing/walk EPOC guard (`activeSampleCount == 0 || avgSpeedMs < 1.80 || ifGap < 0.60 ⇒ recovery`) and 4-condition `isHrSteadyEligible` gate verbatim per §16.1.
  - [x] `detectRecommendedRunTypeMode` returns `singleSession` on `24915433799.zip` (`LL`), `25271317917.zip` default `Active`-Only (`CV`), and `25136401457.zip` (`RM`), and returns `perLap` on `25271317917.zip` `All Laps (10/10)` and synthetic multi-pace progression runs.
  - [x] Splitting a lap or merging two laps with differing overrides clears `manualRunType` to `null`; boundary moves & phase edits preserve `manualRunType`.
  - [x] In `perLap` mode, every sample's `ORI` and `referenceCadenceSpm` bind to its lap's `effectiveRunType`; in `singleSession` mode, all 3 fixtures remain 100% bit-for-bit identical to Sprints 1–12.

---

### `TASK-69` — Tier 1 Hybrid Per-Lap Calibration (`SplitSummary` Active Aggregates, Active-Time-Weighted Pillars 1–2, Work-Bout `BFDI` Isolation Guard, Per-Lap KPI Status Badges, `"Per-Lap Target"` Tooltips & Virtual Coach Composite Rules)
- **Linked Requirements**: `US-71`, `Domain Guidelines §16.4`, `Tech-Spec §17.2.3–§17.2.4, §17.3.3–§17.3.6`
- **Technical Goal**: Populate the 8 new per-lap active aggregates on `SplitSummary` in `SplitCalculator`; implement active-time-weighted Pillar 1 (`Spring-Mass`) & Pillar 2 (`Economy`) scoring (`computeHybridPerLapHealthScores`) and continuous per-metric KPI compliance status badges (`computePerLapKpiStatusZones`) in `ThresholdEvaluator`; add the §16.4.2 Work-Bout `BFDI` Isolation Guard in `ActivityAnalyzer`; wire per-lap composite VR/`normKLeg` thresholds and mean `referenceCadenceSpm` into `VirtualCoach`; and upgrade `KpiTooltipBuilder`, `KpiCardsGrid`, `HealthScorePanel`, and `VirtualCoachPanel` to display precomputed per-lap KPI badges and `"Per-Lap Target (CR • CL • CV)"` tooltips when `>= 2` distinct active run types exist.
- **Involved Files / Modules**:
  - `lib/domain/services/split_calculator.dart`
  - `lib/domain/services/threshold_evaluator.dart`
  - `lib/domain/services/activity_analyzer.dart`
  - `lib/domain/services/virtual_coach.dart`
  - `lib/domain/services/kpi_tooltip_builder.dart`
  - `lib/ui/tier1_executive/health_score_panel.dart`
  - `lib/ui/tier1_executive/kpi_cards_grid.dart`
  - `lib/ui/tier1_executive/virtual_coach_panel.dart`
  - `lib/ui/dashboard_screen.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Running-lap set $\mathcal{R}$ (`activeSampleCount > 0 && activeRunningSec > 0 && avgSpeedMs >= 1.80`) excludes standing/walking rests from distorting Pillar 1, Pillar 2, and KPI status badges.
  - [x] Work-Bout `BFDI` Isolation Guard activates whenever `incActiveLaps.length >= 2` alongside any included non-active phase (`warmup`/`rest`/`recovery`/`cooldown`), concatenating active work laps with `T1 = [0.00, 0.33]` and `T3 = [0.67, 1.00]`, without altering `Active`-only results.
  - [x] Intensity-dependent KPI tooltips display `Per-Lap Target ({codes})` / `Target Per-Lap ({codes})` when `perLap` mode has `>= 2` distinct active run types, exact single-type numeric ranges when `== 1`, and exact numeric bands on intensity-invariant KPIs.
  - [x] `singleSession` mode executes the exact Sprint 1–12 Tier 1 pipeline with zero numeric delta (`84/100`, `71/100`, `83/100`).

---

### `TASK-70` — Header 7-Option Cyan `Per-Lap Run Type` Selector (`TopControlBar`), Non-Destructive `AppController` Mode State, `ActivityLapSummaryBar` Intensity Mix Pill & Upgraded Lap Editor Ergonomics (`LapEditorDraftController`, Always-Visible Dropdown, Stepper, Ribbon Labels & Reset)
- **Linked Requirements**: `US-72`, `PRD §17.1`, `Domain Guidelines §16.2`, `Tech-Spec §17.4–§17.5`
- **Technical Goal**: Extend `AppController` with non-destructive `RunTypeMode` state (`setPerLapRunTypeMode`, `setManualRunType`, `resetRunTypeToAuto`, `applyLapEditorDraft(..., activatePerLapMode)`), upgrade `TopControlBar` with the 7-option Cyan/Green/Amber dropdown (`Icons.layers` + dynamic `Auto` recommendation badge + intensity-mix tooltip), add the Cyan intensity-mix pill (`lap_summary_per_lap_mix_pill`) to `ActivityLapSummaryBar`, inject `RunnerProfile` & `initialRunTypeMode` into `LapEditorDraftController` with single-pass memoized `detectPerLapRunTypes`, add the always-visible per-lap Run Type dropdown + GAP/HR context + `◀ Prev / Next ▶` lap stepper to `LapActionBottomSheet`, render `L2 • CV` labels (`visW >= 46 px`) & hover run type in `LapEditorTrack`, and add the conditional `Reset Lap Types (Auto)` button to `LapPhaseMapEditorModal`.
- **Involved Files / Modules**:
  - `lib/state/app_controller.dart`
  - `lib/ui/header/top_control_bar.dart`
  - `lib/ui/header/activity_lap_summary_bar.dart`
  - `lib/ui/header/lap_editor/lap_editor_draft_controller.dart`
  - `lib/ui/header/lap_editor/lap_action_bottom_sheet.dart`
  - `lib/ui/header/lap_editor/lap_phase_map_editor_modal.dart`
  - `lib/ui/header/lap_editor_track.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Switching `Per-Lap` ↔ `Single-Session` in `TopControlBar` is strictly non-destructive (preserves `EditableLap.manualRunType` edits); clicking **`All Laps`** on `25271317917.zip` auto-activates Cyan `Per-Lap Run Type (Auto)` and shows `Per-Lap: 4×CV • 4×CR • 2×CL` in `ActivityLapSummaryBar`.
  - [x] `LapActionBottomSheet` displays the per-lap dropdown in both `perLap` and `singleSession` modes (Green `Auto` vs. Amber manual items + GAP/HR context), steps cleanly via `◀ Prev / Next ▶` without closing while syncing map focus, and auto-activates `Per-Lap` mode on `Apply Changes` when a lap run type was modified in `singleSession` mode.
  - [x] `_TopLapRibbonPainter` shows `L{k} • {Code}` when `visW >= 46 px`, `LapPhaseMapEditorModal` shows `Reset Lap Types (Auto)` iff `>= 1` draft lap has a manual override, and all controls render with zero overflow across `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`.

---

### `TASK-71` — Tier 4 Conditional `TYPE` / `TIPO` Column & Sticky-Header Sync (`SplitsHeatmapTable` / `SliverSplitsHeatmapTable`), `Auto 1 km` Overlap Mapping, Per-Lap Tooltips & Reading Guides, Per-Lap Lap Inspector (`LapGpsMapView` Fix) & Tier 2 Chart 1 Scrub Readout Coherence
- **Linked Requirements**: `US-73`, `Domain Guidelines §16.5.1–§16.5.2`, `Tech-Spec §17.3.3, §17.3.6, §17.5`
- **Technical Goal**: Add the conditional `66 px` `TYPE` / `TIPO` column (first scrollable column after frozen `SPLIT`, visible strictly when `activity.isPerLapMode == true`) with dynamic sticky-header lock-step horizontal sync (`1278 px` vs. `1344 px`), Green `Auto` / Amber `Manual` short-code pills, per-row `effectiveRunType` grading (and muted standing-lap cells), and §16.5.1 `Auto 1 km` max-overlap mapping; upgrade `SplitTooltipBuilder` and `ChartReadingGuideBuilder` for Per-Lap mode; fix `LapInspectorService`, `LapInspectorHeader` (`Lap Target` badge), and `LapGpsMapView` (`runType: data.paceTargetBracket.runType` instead of `controller.activeRunType`); and append hovered lap short run-type code to Tier 2 Chart 1's scrub readout strip (`Lap 2 (Active • CV)`).
- **Involved Files / Modules**:
  - `lib/domain/services/split_calculator.dart` (`mapAutoKmSplitsToPerLapRunTypes`)
  - `lib/domain/services/split_tooltip_builder.dart`
  - `lib/domain/services/chart_reading_guide_builder.dart`
  - `lib/domain/models/lap_inspector_data.dart`
  - `lib/domain/services/lap_inspector_service.dart`
  - `lib/ui/tier4_splits/splits_heatmap_table.dart`
  - `lib/ui/tier4_splits/lap_inspector/lap_inspector_header.dart`
  - `lib/ui/tier4_splits/lap_inspector/lap_gps_map_view.dart`
  - `lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`
  - `lib/ui/tier3_correlations/stiffness_scatter_chart.dart`, `gait_duty_ribbon_chart.dart`, `fatigue_drift_radar_chart.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] `singleSession` mode renders the exact 18-column Tier 4 table (`1278 px`); `perLap` mode prepends `TYPE` / `TIPO` (`1344 px`) with `0.0 px` sticky-header horizontal scroll drift (`_StickySplitsHeaderDelegate.shouldRebuild` tracks `activity.runTypeMode`).
  - [x] `Auto 1 km` splits in `perLap` mode map cleanly via maximum distance overlap $\ell_k$ (higher-intensity tie-break).
  - [x] `LapGpsMapView` passes `data.paceTargetBracket.runType` to `SlippyMapViewport` and `LapInspectorHeader` renders the `Lap Target` (`Target Lap`) pill in `perLap` mode.
  - [x] Tier 2 Chart 1 scrub readout shows `Lap k (Phase • Code)` in `perLap` mode; all Reading Guides & Tier 4 column tooltips remain non-blocking (`US-13`) and scientifically accurate.

---

### `TASK-72` — Sprint 13 Bilingual Localization (`EN`/`IT`), Expanded Tri-Fixture + `All Laps (10/10)` Diagnostic Report, Pure-Dart Unit/Counter Suite, 4-Viewport Docker Widget Regression Suite & Golden PNGs (`59`–`63`) inside Docker
- **Linked Requirements**: `US-74`, `Domain Guidelines §16.5.3–§16.5.4`, `PRD §17.4`, `AGENTS.md §1.6`, `Tech-Spec §17.6`
- **Technical Goal**: Implement all 14 Sprint 13 `EN`/`IT` localization keys in `AppStrings`; extend `DiagnosticExporter` & `diagnostic_report_generator_test.dart` with the `sprint13PerLapRunType` audit block (default tri-fixture invariance + `25271317917.zip` `All Laps (10/10)` + §16.5.3 synthetic counter-tests); author exhaustive Pure-Dart unit & counter-tests (`test/unit/sprint13_per_lap_run_type_test.dart`) and 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`) widget regression tests (`test/widget/sprint13_per_lap_run_type_widget_test.dart`); and append Sprint 13 Golden PNGs `59`–`63` to `test/goldens/dashboard_screenshots_test.dart` — verified 100% inside Docker.
- **Involved Files / Modules**:
  - `lib/l10n/app_strings.dart`
  - `lib/domain/services/diagnostic_exporter.dart`
  - `test/unit/sprint13_per_lap_run_type_test.dart` (new)
  - `test/widget/sprint13_per_lap_run_type_widget_test.dart` (new)
  - `test/reports/diagnostic_report_generator_test.dart`
  - `test/goldens/dashboard_screenshots_test.dart` (append PNGs `59`–`63`)
- **Docker Verification Commands & DoD**:
  - [x] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [x] `./scripts/test.sh` passes `100%` of existing and new Sprint 13 unit, counter, and 4-viewport widget tests inside Docker with zero external network calls and `< 15 ms` re-analysis latency.
  - [x] `./scripts/generate-reports.sh` updates `diagnostic-report.json` / `diagnostic-report.md` (confirming exact `84/100`, `71/100`, `83/100` invariance + `All Laps 10/10` audit) and emits all `63/63` Golden PNGs (`01`–`63`, including Sprint 13 `59`–`63`) cleanly inside Docker.


---

## Sprint 14 — External LLM Deep-Analysis Prompt Export (`US-75` – `US-79`)

| Task ID | Title | Linked Stories | Status |
| :--- | :--- | :---: | :---: |
| `TASK-73` | Pure-Dart Models (`llm_prompt_export.dart`), Shared Stage-1 Masking Helper & Core Export Engine (`[CONTEXT]`, Privacy Redaction, `[WORKOUT_PLAN]`, 14-Rule `[SENSOR_CAVEATS]`, Bilingual 2-Phase `[INSTRUCTIONS]`) | `US-75`, `US-77` | `DONE` |
| `TASK-74` | All-Laps Aggregator (Standing/Recovery HRR Rule), Lap-Aligned Adaptive Binning (`Auto`/`10s`/`30s`/`Laps Only`), Dynamic Column Omission & Full 1 Hz Telemetry Serializer | `US-76` | `DONE` |
| `TASK-75` | Zero-Dependency Web/Stub `TextExportAdapter` (Clipboard + Safari/HTTP Fallback + Blob Download), `AppController` Memoization/Lazy 1 Hz Wiring & `AppStrings` Bilingual Copy | `US-78`, `US-79` | `DONE` |
| `TASK-76` | Responsive Footer `LlmPromptExportCard` (Strictly Below Tier 4 Only) & `LlmPromptPreviewDialog` (`Desktop 1440px` & `Mobile 375px`) | `US-78` | `DONE` |
| `TASK-77` | Tri-Fixture Verification Suite (Zero-Derived & Privacy-Leak Counter-Tests, 4-Viewport Widget Tests, Expanded `diagnostic-report.{json,md}` & Sprint 14 Golden PNGs `64`–`67` inside Docker) | `US-79` | `DONE` |

---

### `TASK-73` — Pure-Dart Models (`llm_prompt_export.dart`), Shared Stage-1 Masking Helper & Core Export Engine (`[CONTEXT]`, Privacy Redaction, `[WORKOUT_PLAN]`, 14-Rule `[SENSOR_CAVEATS]`, Bilingual 2-Phase `[INSTRUCTIONS]`)
- **Linked Requirements**: `US-75`, `US-77`, `Domain Guidelines §17.1, §17.4–§17.5`, `Tech-Spec §18.2–§18.4`
- **Technical Goal**: Create Pure-Dart `lib/domain/models/llm_prompt_export.dart` (`LlmExportGranularity`, `LlmExportMode`, `LlmExportCaveat`, `LlmPromptPackage`); extract canonical physiological bounds + `Stage1MaskedRecord` + `SignalCleaner.maskRawRecord(RawRecord)` in `lib/domain/services/signal_cleaner.dart` without altering Stages 1–4 behavior; and implement the core blocks of `LlmPromptExporter` (`lib/domain/services/llm_prompt_exporter.dart`): strict privacy redaction (no GPS coords, serials, MACs, ANT IDs, athlete name/ID, or directory paths), complete `[CONTEXT]` metadata (session, athlete with `leg_length_cm: not_measured` guard, hardware provenance, `power_source`, `altitude_source`, `available_streams`/`unavailable_streams`, 1-line `rr_intervals_count` summary), FIT-decoded `[WORKOUT_PLAN]`, all 14 deterministic `[SENSOR_CAVEATS]` rules in `EN`/`IT`, and the exact canonical bilingual 2-phase `[INSTRUCTIONS]` block.
- **Involved Files / Modules**:
  - `lib/domain/models/llm_prompt_export.dart` (new — 0 Flutter imports)
  - `lib/domain/services/signal_cleaner.dart` (extract `Stage1MaskedRecord` & `maskRawRecord`, zero analytical change)
  - `lib/domain/services/llm_prompt_exporter.dart` (new — 0 Flutter imports)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Use a single `StringBuffer` with deterministic plain-text section headers (`[INSTRUCTIONS]`..`[TELEMETRY]`) and compact English keys — zero templating or serialization libraries.
  - *Strategic Foresight*: Return structured metadata (`triggeredCaveatIds`, `availableStreams`, `unavailableStreams`, `effectiveBinWidthSec`) on `LlmPromptPackage` so downstream UI, diagnostic reports, and automated leak audits inspect properties directly.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Zero Flutter imports in `lib/domain/`; `pubspec.yaml` untouched.
  - [x] Zero RunAnalyzer or Garmin/Firstbeat derived metrics emitted in `[CONTEXT]` (no `GAP`, `k_leg`, `BFDI`, `ORI`, `Health Scores`, `Training Effect`, `Normalized Power`, `Calories`, `Coaching`, or `effectiveLegLengthM` fallback).
  - [x] Zero PII leaked (GPS coordinates, `RunnerProfile.id/name`, device serials, BLE MACs, ANT IDs, file directory paths stripped).
  - [x] All 14 `[SENSOR_CAVEATS]` triggers match §17.4.3 deterministically in both `EN` and `IT`; `[WORKOUT_PLAN]` decodes standard FIT duration/target scales and is cleanly omitted when absent.
  - [x] Exact verbatim §17.5.1 (`EN`) and §17.5.2 (`IT`) 2-phase `[INSTRUCTIONS]` blocks emitted based on `AppLocale`.

---

### `TASK-74` — All-Laps Aggregator (Standing/Recovery HRR Rule), Lap-Aligned Adaptive Binning (`Auto`/`10s`/`30s`/`Laps Only`), Dynamic Column Omission & Full 1 Hz Telemetry Serializer
- **Linked Requirements**: `US-76`, `Domain Guidelines §17.1.1, §17.2–§17.3`, `Tech-Spec §18.4.1, §18.4.3`
- **Technical Goal**: Complete `LlmPromptExporter` with the `[LAPS]` and `[TELEMETRY]` engines: partition all `rawActivity.records` across **all** `activity.editableLaps` (`1..K`) via `ActivityPhaseFilterService.assignRecordsToLaps` (reusing optional `fullCleanedRecords` for zero-cost `isRunningActive` lookup); emit all `K` laps with `ui_inc` (`1`/`0`), Sprint 13 `run_type` provenance (`{EnglishShortCode}(auto|man)`), decoded `trigger`/`wkt_step`, `elapsed_s`/`timer_s`/`pause_s`/`asc_m`/`desc_m`, and active-only vs. `0`-active-sample standing/recovery HRR aggregation; implement Mode A lap-boundary-aligned adaptive block binning (`Auto` 5-bracket table + `<= 180 s` short-interval fidelity guard + `10s`/`30s`/`Laps Only` + tail-sliver merge guard + pause accounting) and Mode B zero-smoothing/zero-interpolation Full 1 Hz serializer (`act` `1`/`0`); enforce standard physical units (`v_ms` 2 dec, `alt_m`/`bal_l` 1 dec, `sl_cm = mm / 10`, others integer), empty CSV cells (`""`) for masked sentinels, dynamic all-null & all-zero-`pause_s` column omission, and `estimatedTokens = ceil(text.length / 3.6)`.
- **Involved Files / Modules**:
  - `lib/domain/services/llm_prompt_exporter.dart`
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Reuse `ActivityPhaseFilterService.assignRecordsToLaps` and `HeuristicWarmupDetector.computeMonotonicDistances` verbatim so lap distance ownership never diverges from Tier 4.
  - *Strategic Foresight*: Keep column selection purely data-driven (presence bitmask over actual Stage-1-masked rows) so degraded TCX, treadmill, or HR-only files automatically emit minimal token-optimal CSVs.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Always exports all `1..K` `editableLaps` (including excluded warmup/rest/cooldown) with accurate `ui_inc` (`1`/`0`) and English Sprint 13 codes (`CR`/`CL`/`LL`/`RM`/`CV`/`INT`).
  - [x] Standing/walking `0`-active-sample laps and pure-pause bins preserve `v_ms` & `hr_bpm` (HRR) while emitting `""` for running-only biomechanics (`cad`, `pwr`, `gct`, `vo`, `bal_l`, `sl_cm`).
  - [x] Compact bins NEVER span lap boundaries, enforce tail-sliver merge (`< max(3.0s, W_k/3)`), omit `[TELEMETRY]` completely in `Laps Only`, and omit `pause_s` column when `0` across all bins (with `total_pause_s: 0` in `[CONTEXT]`).
  - [x] Full 1 Hz mode emits exact `N` rows (`9,068` on `24915433799.zip`) with Stage-1 sentinel masking to `""`, zero micro-gap interpolation, zero smoothing, and `act` (`1`/`0`).

---

### `TASK-75` — Zero-Dependency Web/Stub `TextExportAdapter` (Clipboard + Safari/HTTP Fallback + Blob Download), `AppController` Memoization/Lazy 1 Hz Wiring & `AppStrings` Bilingual Copy
- **Linked Requirements**: `US-78`, `US-79`, `PRD §18.4`, `Tech-Spec §18.5–§18.6, §18.7.4`
- **Technical Goal**: Implement zero-dependency conditional-import `lib/platform/text_export_adapter.dart`, `_web.dart` (synchronous user-gesture `navigator.clipboard.writeText` + `document.execCommand('copy')` hidden textarea fallback returning `false` on denial, plus UTF-8 `html.Blob` download with delayed URL revocation), and `_stub.dart` (test spy with configurable `shouldCopySucceed`/`shouldDownloadSucceed`); wire `TextExportAdapter`, `LlmPromptExporter`, `_llmExportGranularity`, memoized `compactLlmPromptPackage` (keyed on `_analysisRevision`, `_locale`, `_llmExportGranularity`), lazy `buildFull1HzLlmPromptPackage()`, `copyCompactLlmPrompt()`, and `downloadFull1HzLlmPrompt()` into `AppController`; and add all 20 Sprint 14 `EN`/`IT` localization keys and number formatters to `AppStrings`.
- **Involved Files / Modules**:
  - `lib/platform/text_export_adapter.dart` (new)
  - `lib/platform/text_export_adapter_web.dart` (new)
  - `lib/platform/text_export_adapter_stub.dart` (new)
  - `lib/state/app_controller.dart`
  - `lib/l10n/app_strings.dart`
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Zero new dependencies in `pubspec.yaml`; matches `file_picker_adapter*.dart` conditional-import style with `0` `dart analyze` warnings.
  - [x] `compactLlmPromptPackage` returns cached instance in `O(1)` across unrelated UI rebuilds/scrolls and invalidates automatically on profile, lap/filter, run-type, locale, granularity, or file changes.
  - [x] Full 1 Hz package is NEVER built during dashboard render or granularity changes — only lazily when `buildFull1HzLlmPromptPackage()` / `downloadFull1HzLlmPrompt()` is invoked.
  - [x] All 20 PRD §18.4 copy keys are localized in both `EN` and `IT` in `AppStrings`.

---

### `TASK-76` — Responsive Footer `LlmPromptExportCard` (Strictly Below Tier 4 Only) & `LlmPromptPreviewDialog` (`Desktop 1440px` & `Mobile 375px`)
- **Linked Requirements**: `US-78`, `Domain Guidelines §17.6.2`, `PRD §18.1, §18.3`, `Tech-Spec §18.7`
- **Technical Goal**: Build `LlmPromptExportCard` (`lib/ui/footer/llm_prompt_export_card.dart`) with `Privacy-Safe` & `Zero Derived Metrics` trust badges, 4-option granularity selector (`Auto ({Sec}s)`, `10s`, `30s`, `Laps Only`), monospace live token/row estimate, primary `Copy Compact Prompt` CTA (`~2.5 s` `Copied!` confirmation + snackbar + automatic fallback to Preview dialog when clipboard returns `false`), secondary `Download Full 1 Hz (.txt)` CTA + Code Interpreter hint, and tertiary `Preview` action; build `LlmPromptPreviewDialog` (`lib/ui/footer/llm_prompt_preview_dialog.dart`) with selectable monospace prompt viewer, conditional clipboard-blocked notice, and Copy/Download/Close actions; and mount `LlmPromptExportCard` as a `SliverToBoxAdapter` strictly **below** `SliverSplitsHeatmapTable` in `lib/ui/dashboard_screen.dart` with **zero** edits to `TopControlBar` or `ActivityBanner`.
- **Involved Files / Modules**:
  - `lib/ui/footer/llm_prompt_export_card.dart` (new)
  - `lib/ui/footer/llm_prompt_preview_dialog.dart` (new)
  - `lib/ui/dashboard_screen.dart` (append footer `SliverToBoxAdapter` strictly below Tier 4)
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] `ActivityBanner` and `TopControlBar` are 100% untouched (zero export button/link in header).
  - [x] All interactive controls expose canonical `ValueKey`s (`llm_export_*`) and enforce `>= 44 px` touch targets on mobile.
  - [x] Copy confirmation `Timer` is cancelled cleanly in `dispose()`; clipboard failure (`false`) automatically opens `LlmPromptPreviewDialog` with visible `llm_export_preview_fallback_banner`.
  - [x] Zero `RenderFlex` overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in both `EN` and `IT`.

---

### `TASK-77` — Tri-Fixture Verification Suite (Zero-Derived & Privacy-Leak Counter-Tests, 4-Viewport Widget Tests, Expanded `diagnostic-report.{json,md}` & Sprint 14 Golden PNGs `64`–`67` inside Docker)
- **Linked Requirements**: `US-79`, `Domain Guidelines §17.6.1`, `AGENTS.md §1.6`, `Tech-Spec §18.8`
- **Technical Goal**: Author exhaustive Pure-Dart unit & counter-tests (`test/unit/llm_prompt_exporter_test.dart`) covering Zero-Derived-Leak, Zero-Privacy-Leak, all 3 real fixtures (including `25271317917.zip` `Active`-Only vs. `All Laps`), all 14 caveats, Stage-1 sentinel masking, standing-rest HRR, all 5 `Auto` brackets + short-interval guard + tail-sliver merge, Full 1 Hz invariance, and `EN`/`IT` parity; author 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`) widget tests (`test/widget/llm_prompt_export_card_test.dart`) covering placement, granularity live updates, clipboard success & Safari/HTTP fallback modal, and Full 1 Hz download spy; expand `DiagnosticExporter` & `test/reports/diagnostic_report_generator_test.dart` with `sprint14LlmPromptExport` audit block; and append Sprint 14 Golden PNGs `64`–`67` to `test/goldens/dashboard_screenshots_test.dart` — verified 100% inside Docker.
- **Involved Files / Modules**:
  - `test/unit/llm_prompt_exporter_test.dart` (new)
  - `test/widget/llm_prompt_export_card_test.dart` (new)
  - `lib/domain/services/diagnostic_exporter.dart`
  - `test/reports/diagnostic_report_generator_test.dart`
  - `test/goldens/dashboard_screenshots_test.dart` (append PNGs `64`–`67`)
- **Docker Verification Commands & DoD**:
  - [x] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [x] `./scripts/test.sh` passes `100%` of existing and new Sprint 14 unit, counter, and 4-viewport widget tests inside Docker with zero external network calls.
  - [x] `./scripts/generate-reports.sh` updates `diagnostic-report.json` / `diagnostic-report.md` (confirming exact Sprint 1–13 invariance `84/100`, `71/100`, `83/100` + Sprint 14 tri-fixture prompt & leak audits) and emits all `67/67` Golden PNGs (`01`–`67`, including Sprint 14 `64`–`67`) cleanly inside Docker.


---

## Sprint 15 — Smart Lap Division (`Single Lap` & `Split by Grade`), Universal Terrain Slope Tags & Hip-Driven vs. Leg-Driven Propulsion Analysis (`US-80` – `US-84`)

| Task ID | Title | Linked Stories | Status |
| :--- | :--- | :---: | :---: |
| `TASK-78` | Pure-Dart Smart Lap Division (`Single Lap` + `Split by Grade` Macro-Slope FSM) & Universal `LapTerrainCategory` + Unit/Counter-Tests | `US-80` | `DONE` |
| `TASK-79` | Pure-Dart Hip-Driven vs. Leg-Driven Propulsion Engine (`PropulsionEngine`, 30s Rolling Track, `SplitSummary`/`AnalyzedActivity` Wiring, `ExplorerMetric.hipDrivePercent`) + Unit/Counter-Tests | `US-82` | `DONE` |
| `TASK-80` | Lap Editor Modal 2-Row Toolbar Upgrade (`Single Lap`, `Split by Grade`, Draft Info Banner, Elevation Sync & Font-Safe Terrain Slope Tags) + Bilingual Localization (`EN`/`IT`) | `US-81`, `US-84` | `DONE` |
| `TASK-81` | Multi-Tier Propulsion UI — Tier 3 Chart 8 (`HipVsLegPropulsionChart`), Tier 2 Chart 1 Track #15 (`Hip Drive %`), & Tier 4 Sticky `HIP/LEG` Column + Reading Guides & Tooltips | `US-83` | `DONE` |
| `TASK-82` | Sprint 15 Diagnostic Audit (`diagnostic-report.{json,md}`), 4-Viewport Docker Widget & Invariance Tests (`EN`/`IT`), & Golden Visual Evidence Suite (`68`–`72`) | `US-84` | `DONE` |

---

### `TASK-78` — Pure-Dart Smart Lap Division (`Single Lap` + `Split by Grade` Macro-Slope FSM) & Universal `LapTerrainCategory` + Unit/Counter-Tests
- **Linked Requirements**: `US-80`, `Domain Guidelines §18.1–§18.2`, `Tech-Spec §19.2`
- **Technical Goal**: Add `LapTerrainCategory` (`climb`, `flat`, `descent`) with `fromAvgGradePercent(...)` to `lib/domain/models/editable_lap.dart`; implement `GradeAutoSplitStatus`, `GradeAutoSplitResult`, `LapEditorService.collapseToSingleLap(...)`, and `LapEditorService.autoSplitByTerrainGrade(...)` in `lib/domain/services/lap_editor_service.dart` obeying the exact §18.2.1–§18.2.4 distance-domain `10 m` resampling grid, `100 m` centered macro-slope, 3-state Schmitt-trigger hysteresis FSM (`±2.0%` enter / `±1.0%` exit, direct crest/valley transitions), exact 4-pass post-processing pipeline (`< 150 m` bench bridge, `< 250 m` OR `< 6 m` bump absorption, second bench bridge, `< 150 m` boundary sliver merge & `50 m` interior floor), and indoor/flat-course non-destructive guards; and wire `terrainCategory` into `SplitSummary` and `LapTerrainSummary` (`LapInspectorService`).
- **Involved Files / Modules**:
  - `lib/domain/models/editable_lap.dart` (add `LapTerrainCategory`)
  - `lib/domain/services/lap_editor_service.dart` (add `GradeAutoSplitStatus`, `GradeAutoSplitResult`, `collapseToSingleLap`, `autoSplitByTerrainGrade`)
  - `lib/domain/models/split_summary.dart` (add `terrainCategory`)
  - `lib/domain/models/lap_inspector_data.dart` & `lib/domain/services/lap_inspector_service.dart` (add `LapTerrainSummary.terrainCategory`)
  - `test/unit/sprint15_smart_lap_division_test.dart` (new)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep a single `Balanced` default sensitivity (`±2% / ±1% / 250 m / 6 m`) with zero preset menus or threshold sliders; reuse `LapPhase.unknown` (`PhaseFilterGroup.unstructured`) instead of polluting `LapPhase` with terrain labels.
  - *Strategic Foresight*: Return a typed `GradeAutoSplitResult` carrying `status` and climb/flat/descent counts so controllers, banners, and diagnostic audits never guess why a split succeeded or preserved existing laps.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Zero Flutter imports in `lib/domain/`; `pubspec.yaml` unchanged.
  - [x] `collapseToSingleLap` emits 1 `EditableLap` spanning `[0.0, rawTotalDistanceM]` (`±0.01 m`), `LapPhase.unknown`, `manualRunType == null`, and is idempotent.
  - [x] `autoSplitByTerrainGrade` produces meaningful multi-lap climbs/flats/descents on `24915433799.zip` (every lap `>= 50 m`, conservation `<= 0.01 m`, all climb/descent laps `>= 250 m` & `>= 6 m` net vertical prominence) and triggers non-destructive `flatCourseNoTransitions` on `25271317917.zip` & `25136401457.zip`.
  - [x] Synthetic counter-tests verify indoor `noElevationStream`, sawtooth `< 150 m` brief-bench bridging (Passes 1 & 3), `< 250 m` / `< 6 m` micro-bump absorption (Pass 2), `< 150 m` tail sliver merge & `50 m` floor (Pass 4), and dynamic `LapTerrainCategory` (`>= +1.5%`, `<= -1.5%`, `null` indoors).

---

### `TASK-79` — Pure-Dart Hip-Driven vs. Leg-Driven Propulsion Engine (`PropulsionEngine`, 30s Rolling Track, `SplitSummary`/`AnalyzedActivity` Wiring, `ExplorerMetric.hipDrivePercent`) + Unit/Counter-Tests
- **Linked Requirements**: `US-82`, `Domain Guidelines §18.3`, `Tech-Spec §19.3`
- **Technical Goal**: Create `lib/domain/models/propulsion_analysis.dart` (`PropulsionConfidence`, `PropulsionPatternBias`, `PropulsionFactor`, `PropulsionDirection`, `PropulsionDriver`, `PropulsionEstimate`, `SessionPropulsionSummary`) and `lib/domain/services/propulsion_engine.dart` implementing the exact §18.3 5-factor grade-/speed-/anthropometry-compensated logistic model (`[5%, 95%]`), uphill grade credit $g_+$, steep-slope dampening (`|g| > 8%` $\implies w'_3 = 0.07$), 4-factor no-power renormalization, per-lap evaluation (`activeRdSampleCount >= 5`), active-time-weighted session summary, Top 2–3 deterministic driver attribution, and 30-second block-clamped rolling `smoothedHipDrivePercent` (`|t_q - t_i| <= 15.0 s`, `>= 5` valid active RD samples, zero cross-`segmentId` bleed); wire into `SamplePoint`, `SplitSummary` (`activeRdSampleCount`, `propulsion`), `SplitCalculator`, `AnalyzedActivity` (`propulsionSummary`), `ActivityAnalyzer`, `ExplorerMetric.hipDrivePercent` (#15), and `ExplorerTrackService` (fixed `[0, 100%]`, `showSymmetryRef50: true`, TCX disabled); update existing 14-track unit test counts to 15; and verify zero Tier 1 / Virtual Coach / `LlmPromptExporter` regressions.
- **Involved Files / Modules**:
  - `lib/domain/models/propulsion_analysis.dart` (new — 0 Flutter imports)
  - `lib/domain/services/propulsion_engine.dart` (new — 0 Flutter imports)
  - `lib/domain/models/sample_point.dart` (add `rawHipDrivePercent`, `smoothedHipDrivePercent`, preserve in `copyWith`)
  - `lib/domain/models/split_summary.dart` & `lib/domain/services/split_calculator.dart` (add `activeRdSampleCount`, `propulsion`)
  - `lib/domain/models/analyzed_activity.dart` & `lib/domain/services/activity_analyzer.dart` (add `propulsionSummary` & wire propulsion pass)
  - `lib/domain/models/explorer_metric.dart` & `lib/domain/services/explorer_track_service.dart` (add 15th track `hipDrivePercent`)
  - `test/unit/sprint15_propulsion_engine_test.dart` (new)
  - Existing `ExplorerTrackService` unit test(s) updated from `14` to `15` tracks
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep `PropulsionEngine` completely decoupled from `ThresholdEvaluator` and `VirtualCoach` so Tier 1 health scores and coach prescriptions remain 100% invariant by construction.
  - *Strategic Foresight*: Store structured `PropulsionDriver` objects (`factor`, `direction`, `signedContribution`, `observedValue`) and `effectiveWeights` on `PropulsionEstimate` so UI localization, Chart 8 tooltips, Tier 4 cell tooltips, and diagnostic audits stay clean and deterministic without recomputing equations in UI widgets.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Zero Flutter imports in `lib/domain/`; `ThresholdEvaluator`, `VirtualCoach`, and `LlmPromptExporter` untouched.
  - [x] Tri-fixture calibration verified: `24915433799.zip` (`~60–68%` session mean, cold-start L1–2 `< 50%`, settled L16–24 `~68–76%`, non-penalized uphill L8 `~58–65%`); `25271317917.zip` `Active`-Only (L4/L6 overstriding dip + L8 recovery); `25136401457.zip` TCX (`propulsionSummary == null`, all lap `propulsion == null`, Track #15 disabled).
  - [x] Synthetic counter-tests pass: Grade Confounder (`0%` vs `+4.0%` uphill `|ΔP_hip| <= 5 pp`), No-Power 4-factor renormalization (`sum == 1.0`), Steep-Slope Guard (`+10%` $\implies w'_3 = 0.07$ pre-norm & `isSteepSlopeContext == true`), Tier 4 Wrist-Only RD (`estimatedWrist`), 30 s block-clamped rolling `segmentId` isolation & `>= 5` sample guard, deterministic Top 2–3 driver ranking, `ExplorerTrackService` Track #15 (`[0, 100]`, `showSymmetryRef50 == true`, TCX disabled), and `LlmPromptExporter` zero-derived-leak verification.

---

### `TASK-80` — Lap Editor Modal 2-Row Toolbar Upgrade (`Single Lap`, `Split by Grade`, Draft Info Banner, Elevation Sync & Font-Safe Terrain Slope Tags) + Bilingual Localization (`EN`/`IT`)
- **Linked Requirements**: `US-81`, `US-84`, `Domain Guidelines §18.2.5 & §18.4.2`, `PRD §19.4`, `Tech-Spec §19.4.1 & §19.4.5`
- **Technical Goal**: Add all Sprint 15 bilingual (`EN`/`IT`) copy keys and propulsion/terrain formatters to `lib/l10n/app_strings.dart`; create the shared font-safe `TerrainSlopeBadge` widget (`lib/ui/common/terrain_slope_badge.dart` using strictly Material `Icon`s: `Icons.trending_up`, `Icons.trending_flat`, `Icons.trending_down`); extend `LapEditorDraftController` with `clearToSingleLap()`, `autoSplitByTerrainGrade()`, `hasValidElevationStream`, `isAlreadySingleUnstructuredLap`, dismissible/auto-clearing `infoBannerMessage`, `elevationEnsureRevision`, and live draft lap `terrainCategoryFor(lapIndex)`; add `ensureElevationRevision` sync to `LapEditorTrack`; upgrade `LapPhaseMapEditorModal` to the 2-row desktop toolbar (Row 1 Phase Chips, Row 2 `Laps:` generators `FIT/TCX` / `Auto 1 km` / `Single Lap` / `Split by Grade` + conditional quick filters) with non-blocking `lap_modal_info_banner`; and mount `TerrainSlopeBadge` in `LapActionBottomSheet` and `LapInspectorHeader`.
- **Involved Files / Modules**:
  - `lib/l10n/app_strings.dart` (all PRD §19.4 & §18.3.4 `EN`/`IT` keys & formatters)
  - `lib/ui/common/terrain_slope_badge.dart` (new — Material Icon font-safe badge)
  - `lib/ui/header/lap_editor/lap_editor_draft_controller.dart`
  - `lib/ui/header/lap_editor/lap_phase_map_editor_modal.dart`
  - `lib/ui/header/lap_editor_track.dart`
  - `lib/ui/header/lap_editor/lap_action_bottom_sheet.dart`
  - `lib/ui/tier4_splits/lap_inspector/lap_inspector_header.dart`
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Trigger `LapEditorTrack` elevation visibility via a single integer `ensureElevationRevision` prop rather than lifting all three trace toggles into the draft controller.
  - *Strategic Foresight*: Centralize terrain slope icons/colors in `TerrainSlopeBadge` so Lap Editor, Lap Inspector, and Chart 8 share one guaranteed font-safe visual language with zero missing-glyph `▯` risk.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Zero Unicode arrow characters (`↗`, `↘`, `→`) anywhere in UI or `CustomPainter` code; Material `Icon` widgets used exclusively for terrain badges.
  - [x] Desktop sticky header separates Row 1 (Phase Chips) and Row 2 (`Laps:` generators + quick filters) cleanly with zero crowding at `1024–1180 px` and clean wrapping at `375 px` in both `EN` and `IT`.
  - [x] `Single Lap` disables when already 1 unstructured full-run lap; `Split by Grade` disables (`opacity: 0.42`) indoors, shows non-blocking `lap_modal_info_banner` without overwriting laps on flat courses, and auto-enables `Elevation` trace + shows count banner on hills; both remain 100% draft-isolated & reversible via `Cancel`.
  - [x] `TerrainSlopeBadge` updates dynamically in `LapActionBottomSheet` and renders truthfully in `LapInspectorHeader` (hidden when `terrainCategory == null`).

---

### `TASK-81` — Multi-Tier Propulsion UI — Tier 3 Chart 8 (`HipVsLegPropulsionChart`), Tier 2 Chart 1 Track #15 (`Hip Drive %`), & Tier 4 Sticky `HIP/LEG` Column + Reading Guides & Tooltips
- **Linked Requirements**: `US-83`, `Domain Guidelines §18.3.5–§18.3.6`, `Tech-Spec §19.3.3 & §19.4.2–§19.4.4`
- **Technical Goal**: Build `lib/ui/tier3_correlations/hip_vs_leg_propulsion_chart.dart` (`TIER 3 • CHART 8`) featuring the top run-wide Teal/Amber 100% split bar + pattern bias pill + `PropulsionConfidence` badge, per-lap 100% stacked columns (`0–100%` Y-axis, `50%` dashed midline, `║` discontinuity seams, standing `N/A` slot, unified `1.0×–10.0×` `ChartZoomToolbar` + pan/pinch), interactive hover readout (`ChartHoverReadoutBar` + font-safe `TerrainSlopeBadge` + Top 2–3 driver chips + steep-slope pill), transparent kinematic-proxy disclaimer footer, and TCX `TelemetryUnavailableCard` fallback; mount Chart 8 in `DashboardScreen` right after `GctAsymmetryChart`; wire Track #15 (`Hip Drive %` Teal `#14B8A6`, `[0, 100%]`, `50.0%` dashed midline, localized `Hip X% / Leg Y%` scrub readout, TCX disabled chip) into `SynchronizedExplorerChart`; add the `98.0 px` `HIP/LEG` (`ANCA/GAMBA`) column right after `ORI` in `SplitsHeatmapTable` & `SliverSplitsHeatmapTable` (`kTotalMetricsWidth = 1376.0`, lock-step sticky header sync, non-punitive Teal/Neutral/Amber tinting, cell driver tooltip, muted `—` on no-RD/standing laps); and extend `SplitTooltipBuilder` (19th column) & `ChartReadingGuideBuilder` (`chart8_propulsion` + updated `chart1_explorer` & `chart7b_splits_table`).
- **Involved Files / Modules**:
  - `lib/ui/tier3_correlations/hip_vs_leg_propulsion_chart.dart` (new)
  - `lib/ui/dashboard_screen.dart` (mount `HipVsLegPropulsionChart` in Tier 3 right after `GctAsymmetryChart`)
  - `lib/ui/tier2_timeseries/synchronized_explorer_chart.dart` (Track #15 color `#14B8A6` & localized `Hip X% / Leg Y%` scrub readout)
  - `lib/ui/tier4_splits/splits_heatmap_table.dart` (`98.0 px` `HIP/LEG` column + non-punitive tinting + sticky header sync)
  - `lib/domain/services/split_tooltip_builder.dart` (19th column tooltip `HIP/LEG` / `ANCA/GAMBA`)
  - `lib/domain/services/chart_reading_guide_builder.dart` (`chart8_propulsion` + updates to `chart1_explorer` & `chart7b_splits_table`)
  - Any existing `SplitTooltipBuilder` / `SplitsHeatmapTable` unit tests updated from `18` to `19` columns
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Reuse `ChartZoomToolbar`, `ZoomedBarProjection`, `AdaptiveLapLabels`, `DiscontinuityPainter`, `ChartHoverReadoutBar`, `TelemetryUnavailableCard`, and `ExplorerAxisBounds.showSymmetryRef50` directly — zero custom zoom or tooltip boilerplate.
  - *Strategic Foresight*: Keep Chart 8 self-contained on `(activity, locale)` with zero `AppController` coupling, matching `GctAsymmetryChart` and `GaitDutyRibbonChart`.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] `DashboardScreen` Tier 1 (`HealthScorePanel`, `KpiCardsGrid`, `VirtualCoachPanel`) and existing Chart 1–7B badges are 100% untouched; Chart 8 is badged `TIER 3 • CHART 8`.
  - [x] Chart 8 renders stacked Teal/Amber columns, `50%` midline, `║` seams on `25271317917.zip` `Active`-Only, interactive hover Top 2–3 drivers + terrain tag + disclaimer, and `TelemetryUnavailableCard` on TCX `25136401457.zip`.
  - [x] Chart 1 exposes 15 pure chips (`Hip Drive %` / `Spinta Anca %`), pairs cleanly with `Grade`/`HR`/`GAP`, shows dashed `50.0%` line & `Hip X% / Leg Y%` scrub readout, and disables cleanly on TCX.
  - [x] Tier 4 `HIP/LEG` (`ANCA/GAMBA`) stays in `0.0 px` horizontal lock-step with sticky header in both `singleSession` (`1384 px`) and `perLap` (`1450 px`) modes, applies non-punitive Teal/Neutral/Amber tinting (never red), renders `—` on TCX/standing laps, and exposes its 3-section `ⓘ` tooltip.

---

### `TASK-82` — Sprint 15 Diagnostic Audit (`diagnostic-report.{json,md}`), 4-Viewport Docker Widget & Invariance Tests (`EN`/`IT`), & Golden Visual Evidence Suite (`68`–`72`)
- **Linked Requirements**: `US-84`, `Domain Guidelines §18.4`, `PRD §19.3`, `AGENTS.md §1.6`, `Tech-Spec §19.5`
- **Technical Goal**: Extend `DiagnosticExporter` (`lib/domain/services/diagnostic_exporter.dart`) and `test/reports/diagnostic_report_generator_test.dart` with the `sprint15SmartLapsAndPropulsion` audit block (updating Sprint 12 track-count assertions from `14` to `15` + `'hipDrivePercent'` on TCX, confirming exact Sprint 1–14 tri-fixture Tier 1 & Coach invariance `84/100`, `71/100`, `83/100`, auditing Feature 1 `Single Lap` / `Split by Grade` / Flat-Course Guard & Feature 2 tri-fixture calibration + synthetic counter-tests); author the 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`) Docker widget & invariance regression suite (`test/widget/sprint15_widget_test.dart`); and append Sprint 15 Golden PNGs `68`–`72` to `test/goldens/dashboard_screenshots_test.dart` — verified 100% inside Docker.
- **Involved Files / Modules**:
  - `lib/domain/services/diagnostic_exporter.dart` (add `sprint15SmartLapsAndPropulsion` JSON + Section `## 16.` Markdown)
  - `test/reports/diagnostic_report_generator_test.dart` (update Sprint 12 track count `14 -> 15` & add Sprint 15 assertions)
  - `test/widget/sprint15_widget_test.dart` (new — 4-viewport `EN`/`IT` widget & invariance tests)
  - `test/goldens/dashboard_screenshots_test.dart` (append Golden PNGs `68`–`72`)
- **Docker Verification Commands & DoD**:
  - [x] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [x] `./scripts/test.sh` passes `100%` of existing and new Sprint 15 unit, counter, invariance, and 4-viewport widget tests inside Docker with zero external network calls and zero `RenderFlex` overflows.
  - [x] `./scripts/generate-reports.sh` updates `docs/04-reviews/screenshots/diagnostic-report.{json,md}` (confirming exact Sprint 1–14 invariance `84/100`, `71/100`, `83/100` + complete Sprint 15 Feature 1 & Feature 2 audits) and emits all `72/72` Golden PNGs (`01`–`72`, including Sprint 15 `68`–`72`) with zero missing-glyph `▯` boxes cleanly inside Docker.


---

## Sprint 16 — `TP-PLA` Topographic Auto-Lapping, Contextual Granularity Presets & Universal 5-Tier Terrain Classification (`US-85` – `US-88`)

| Task ID | Title | Linked Stories | Status |
| :--- | :--- | :---: | :---: |
| `TASK-83` | Pure-Dart 5-Stage `TP-PLA` Topographic Auto-Lapping Engine (`GradeSplitGranularity`/`GradeSplitConfig`) & Universal 5-Tier Dual-Criteria `LapTerrainCategory` + Unit/Counter-Tests | `US-85` | `DONE` |
| `TASK-84` | Contextual Post-Split Granularity Banner (`Macro \| Balanced \| Detailed`), Universal 5-Tier Font-Safe Terrain Badges Across All 4 UI Surfaces & Sprint 16 Bilingual `AppStrings` (`EN`/`IT`) | `US-86`, `US-88` | `DONE` |
| `TASK-85` | Sprint 16 Diagnostic Report Extension (§17 in `DiagnosticExporter` & `diagnostic-report.{json,md}`) + 100% Sprint 1–15 Invariance Audit | `US-87` | `DONE` |
| `TASK-86` | 4-Viewport Docker Widget & Localization Regression Suite (`EN`/`IT`) + Refreshed Golden PNG `68` & New Golden PNGs `73`–`75` (`75/75`) | `US-88` | `DONE` |

---

### `TASK-83` — Pure-Dart 5-Stage `TP-PLA` Topographic Auto-Lapping Engine (`GradeSplitGranularity`/`GradeSplitConfig`) & Universal 5-Tier Dual-Criteria `LapTerrainCategory` + Unit/Counter-Tests
- **Linked Requirements**: `US-85`, `Domain Guidelines §19.1–§19.3`, `Tech-Spec §20.2–§20.3`
- **Technical Goal**: Upgrade `LapTerrainCategory` in `lib/domain/models/editable_lap.dart` to the 5-tier dual-criteria taxonomy (`steepClimb`, `gentleClimb`, `flat`, `gentleDescent`, `steepDescent`) with `classifyLapTerrainCategory({required double? avgGradePercent, required double distanceM, required bool hasValidElevationStream})`, `isClimb`/`isDescent`/`isFlat`, and font-safe `asciiPrefix`; update all domain callsites (`activity_analyzer.dart` `includedLapSummaries` & `autoSplits`, `lap_inspector_service.dart` `_buildTerrainSummary`); add `GradeSplitGranularity`, immutable 9-parameter `GradeSplitConfig` (`macro`, `balanced`, `detailed`), and 5-tier counts on `GradeAutoSplitResult` (retaining `climbCount`/`descentCount` convenience getters); replace the Sprint 15 Schmitt-trigger FSM inside `LapEditorService.autoSplitByTerrainGrade` with the exact 5-stage `TP-PLA` pipeline (10 m grid + dual zero-phase clamped Gaussian $\sigma=40/15\text{ m}$, flat pre-guard $\Delta z_{\text{raw}}<10\text{ m} \lor \Delta z_{\text{smooth}}<8\text{ m}$, 1D topological persistence crests/valleys + plateau/wobble pruning, constrained vertical-residual RDP `Flat↔Slope` & `Gentle↔Steep` knees, Stage 5 `±50 m` visual pin snap, tail sliver absorption, `50 m` floor, same-sign redundancy merge protecting primary crests/valleys, and final flat/barometric-drift guard); migrate `test/unit/sprint15_smart_lap_division_test.dart`; and author exhaustive pure-Dart unit & counter-tests in `test/unit/sprint16_tp_pla_auto_lapping_test.dart`.
- **Involved Files / Modules**:
  - `lib/domain/models/editable_lap.dart`
  - `lib/domain/services/lap_editor_service.dart`
  - `lib/domain/services/activity_analyzer.dart` (pass `distanceM` to `classifyLapTerrainCategory` only; zero scoring/propulsion changes)
  - `lib/domain/services/lap_inspector_service.dart` (pass `selectedLap.distanceM` to `classifyLapTerrainCategory` only)
  - `test/unit/sprint15_smart_lap_division_test.dart` (migrate to 5-tier `classifyLapTerrainCategory` & `TP-PLA` assertions)
  - `test/unit/sprint16_tp_pla_auto_lapping_test.dart` (new)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep `TP-PLA` in clean, small (< 55-line) deterministic helpers inside `LapEditorService` using zero external packages and zero stateful caches.
  - *Strategic Foresight*: Encapsulate all 9 preset parameters in `GradeSplitConfig` with default `granularity = GradeSplitGranularity.balanced` so callers remain backward-compatible while enabling 1-tap `Macro` / `Balanced` / `Detailed` switching and deterministic unit testing.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] Zero Flutter imports in `lib/domain/`; `pubspec.yaml`, `ThresholdEvaluator`, `VirtualCoach`, `PropulsionEngine`, and `LlmPromptExporter` are 100% untouched.
  - [x] On `24915433799.zip`: $N_{\text{macro}} \le N_{\text{balanced}} \le N_{\text{detailed}}$, `Balanced` yields `~6–14` clean laps (zero 5-sliver summit explosions, sustained climbs/descents tagged `Gentle Climb`/`Gentle Descent`), `Macro` yields `~6–8` laps, distance conservation error `<= 0.01 m`, every lap `>= 50.0 m`.
  - [x] Flat guards return `flatCourseNoTransitions` across all 3 granularities on `25271317917.zip` & `25136401457.zip`; indoor returns `noElevationStream`.
  - [x] Synthetic counter-tests pass: `15 km / +12 m` linear barometric drift $\to$ Stage 5 `flatCourseNoTransitions`; `18.0 km` §19.4.1 user-screenshot morphology fixture $\to$ exact `6` clean `Balanced` laps with pins within `±60 m` of `5.4, 8.1, 10.5, 11.4, 12.6 km` (zero overpass splits, zero hump slivers); `2.5 km +0.8% → 1.5 km +3.6%` same-sign knee $\to$ split at `2.5 km ± 60 m` (`gentleClimb` + `steepClimb`); all 5-tier `LapTerrainCategory` boundaries + `< 4 m` short-glitch $\to$ `flat`; 50 km synthetic profile executes in `< 5 ms`.

---

### `TASK-84` — Contextual Post-Split Granularity Banner (`Macro | Balanced | Detailed`), Universal 5-Tier Font-Safe Terrain Badges Across All 4 UI Surfaces & Sprint 16 Bilingual `AppStrings` (`EN`/`IT`)
- **Linked Requirements**: `US-86`, `US-88`, `Domain Guidelines §19.2–§19.4.2`, `PRD §20.1 & §20.4`, `Tech-Spec §20.4`
- **Technical Goal**: Implement all 15 canonical Sprint 16 `EN`/`IT` localization keys and granularity/terrain helpers in `lib/l10n/app_strings.dart`; upgrade `TerrainSlopeBadge` (`lib/ui/common/terrain_slope_badge.dart`) to all 5 §19.3 colors and font-safe Material icons (`#F97316` `Icons.keyboard_double_arrow_up`, `#FBBF24` `Icons.trending_up`, `#94A3B8` `Icons.trending_flat`, `#38BDF8` `Icons.trending_down`, `#818CF8` `Icons.keyboard_double_arrow_down`); update `LapEditorDraftController` with `activeGradeGranularity`, `showGradeGranularityControls`, DRY `_clearInfoBannerState()`, `autoSplitByTerrainGrade({GradeSplitGranularity granularity = GradeSplitGranularity.balanced})`, and `distanceM`-aware `terrainCategoryFor(lapIndex)`; upgrade `LapPhaseMapEditorModal._buildInfoBanner` to host the contextual 3-way `Macro | Balanced | Detailed` segmented pill (`lap_modal_grade_granularity_selector`, desktop inline row & mobile clean vertical wrap with `>= 32 px` touch targets) while keeping Row 2 toolbar completely clutter-free; and verify seamless 5-tier badge rendering across `LapActionBottomSheet`, `LapInspectorHeader`, Tier 3 Chart 8 (`HipVsLegPropulsionChart`, preserving §19.5 zero-flicker `chart8_drivers_slot`), and Tier 4 `SplitsHeatmapTable` `GRADE` column.
- **Involved Files / Modules**:
  - `lib/l10n/app_strings.dart`
  - `lib/ui/common/terrain_slope_badge.dart`
  - `lib/ui/header/lap_editor/lap_editor_draft_controller.dart`
  - `lib/ui/header/lap_editor/lap_phase_map_editor_modal.dart`
  - `lib/ui/header/lap_editor/lap_action_bottom_sheet.dart` (verify 5-tier badge wiring)
  - `lib/ui/tier4_splits/lap_inspector/lap_inspector_header.dart` (verify 5-tier badge wiring)
  - `lib/ui/tier3_correlations/hip_vs_leg_propulsion_chart.dart` (verify 5-tier badge wiring & zero-flicker slot)
  - `lib/ui/tier4_splits/splits_heatmap_table.dart` (verify 5-tier `_buildGradeCell` icon/color/tooltip wiring)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep Row 2 toolbar strictly 4 generator buttons (`FIT/TCX`, `Auto 1 km`, `Single Lap`, `Split by Grade`); render the granularity switcher strictly inside the contextual post-split confirmation banner so idle users see zero extra chrome.
  - *Strategic Foresight*: Centralize `_clearInfoBannerState()` in `LapEditorDraftController` so every manual edit or reset cleanly dismisses the contextual switcher without stale granularity indicators.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] All 15 §19.4.2 keys implemented in both `EN` and `IT`; zero raw Unicode arrows (`↗`, `↘`, `→`, `↑`, `↓`) in widgets or `CustomPainter`s.
  - [x] 1-click `Split by Grade` runs `Balanced`, auto-enables `Elevation` trace, and opens the contextual confirmation banner with `Macro | Balanced | Detailed` pills + localized tooltips; tapping another preset re-segments live; switching to a flat preset preserves draft laps non-destructively; manual edits, other generators, banner close, and `Cancel` cleanly clear/revert state.
  - [x] All 4 UI surfaces (`LapActionBottomSheet`, `LapInspectorHeader`, Chart 8 hover readout, Tier 4 `GRADE` column) render all 5 tiers accurately with zero `RenderFlex` overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` & `IT`.

---

### `TASK-85` — Sprint 16 Diagnostic Report Extension (§17 in `DiagnosticExporter` & `diagnostic-report.{json,md}`) + 100% Sprint 1–15 Invariance Audit
- **Linked Requirements**: `US-87`, `Domain Guidelines §19.4.1`, `Tech-Spec §20.5`
- **Technical Goal**: Extend `DiagnosticExporter` (`lib/domain/services/diagnostic_exporter.dart`) and `test/reports/diagnostic_report_generator_test.dart` with the `sprint16TpPlaTopographicAutoLapping` JSON block and Section `## 17.` Markdown report auditing: exact Sprint 1–15 tri-fixture invariance (`84/100` `62.43% Hip`, `71/100` `31.37% Hip`, `83/100` `2/4` pillars `propulsion=null`, LLM zero-leak parity); `24915433799.zip` `TP-PLA` results across `macro`, `balanced`, and `detailed` (lap counts, monotonicity, conservation error, min lap length, 5-tier distribution, and `Balanced` per-lap table); real flat-course guards on `25271317917.zip` & `25136401457.zip` across all 3 granularities; and synthetic counter-tests (indoor, `15 km/+12 m` barometric drift, `18.0 km` user-screenshot morphology `6`-lap fixture, same-sign knee, and 5-tier boundary matrix). Regenerate `docs/04-reviews/screenshots/diagnostic-report.{json,md}` inside Docker.
- **Involved Files / Modules**:
  - `lib/domain/services/diagnostic_exporter.dart`
  - `test/reports/diagnostic_report_generator_test.dart`
  - `docs/04-reviews/screenshots/diagnostic-report.json` (regenerated via Docker)
  - `docs/04-reviews/screenshots/diagnostic-report.md` (regenerated via Docker)
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [x] `diagnostic-report.json` and `diagnostic-report.md` contain complete Section `## 17.` outputs matching §19.4.1 with zero NaNs and exact Sprint 1–15 invariance (`84/100`, `71/100`, `83/100`).
  - [x] `test/reports/diagnostic_report_generator_test.dart` asserts all Sprint 16 real-fixture and synthetic counter-test invariants and passes 100% inside Docker.

---

### `TASK-86` — 4-Viewport Docker Widget & Localization Regression Suite (`EN`/`IT`) + Refreshed Golden PNG `68` & New Golden PNGs `73`–`75` (`75/75`)
- **Linked Requirements**: `US-88`, `Domain Guidelines §19.4.1`, `AGENTS.md §1.6`, `Tech-Spec §20.5`
- **Technical Goal**: Author comprehensive 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`) Docker widget & localization regression tests (`test/widget/sprint16_tp_pla_widget_test.dart`) verifying idle toolbar cleanliness, 1-click `Split by Grade` (`Balanced`), live `Macro | Balanced | Detailed` banner switching, flat-course preservation, `Cancel` reversibility, and 5-tier Material-icon badges across all 4 UI surfaces with zero `RenderFlex` overflows; update `test/widget/sprint15_widget_test.dart` if any assertion references removed 3-tier copy; refresh Golden PNG `68` (`68-sprint15-lap-editor-auto-grade-and-single-lap-desktop.png`) and append Sprint 16 Golden PNGs `73`–`75` in `test/goldens/dashboard_screenshots_test.dart`; and verify 100% green execution inside Docker.
- **Involved Files / Modules**:
  - `test/widget/sprint16_tp_pla_widget_test.dart` (new)
  - `test/widget/sprint15_widget_test.dart` (verify / migrate any 3-tier copy checks)
  - `test/goldens/dashboard_screenshots_test.dart` (refresh `68`, add `73`–`75`)
  - `docs/04-reviews/screenshots/68-sprint15-lap-editor-auto-grade-and-single-lap-desktop.png` (refreshed via Docker)
  - `docs/04-reviews/screenshots/73-sprint16-synthetic-screenshot-morphology-6-laps-desktop.png` (new via Docker)
  - `docs/04-reviews/screenshots/74-sprint16-italian-5tier-terrain-badges-and-granularity-desktop.png` (new via Docker)
  - `docs/04-reviews/screenshots/75-sprint16-mobile-portrait-granularity-banner-and-5tier-badges.png` (new via Docker)
- **Docker Verification Commands & DoD**:
  - [x] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [x] `./scripts/test.sh` passes `100%` of existing and new Sprint 16 unit, counter, invariance, and 4-viewport widget tests inside Docker with zero external network calls and zero `RenderFlex` overflows.
  - [x] `./scripts/generate-reports.sh` emits updated `diagnostic-report.{json,md}` and all `75/75` Golden PNGs (`01`–`75`, including refreshed `68` and new `73`–`75`) cleanly inside Docker with zero missing-glyph `▯` boxes.


---

## Sprint 17 — Lap Inspector 15-Metric Parity & 1D Zoom, Pace + Heart Rate Defaults, Immediate Upload Loading Feedback & Exclusive 4-Tier Dashboard Accordion (`US-89` – `US-93`)

| Task ID | Title | Linked Stories | Status |
| :--- | :--- | :---: | :---: |
| `TASK-87` | Pure-Dart Lap Inspector 15-Metric Canonical Parity (`LapOverlayMetric`, `LapProfileSample`, Lap-Clamped Smoothing, `v >= 1.80` Gating, `validCount >= 2`), Shared 6-Step `[pace, heartRate]` Defaults (`ExplorerTrackService` & `LapInspectorService`), `ChartZoomViewport1D` `16.0×` Limit & `AppController` Lazy Overlay Init + Unit/Counter-Tests | `US-89`, `US-90` | `DONE` |
| `TASK-88` | Lap Inspector Independent Scroll-Safe 1D Horizontal Zoom (`1.0×–16.0×`), Bottom-Anchored `ChartZoomViewportBar` + `ChartZoomToolbar`, Zoom-Aware GPS Beacon Scrub & Unified 15-Metric `explorerMetricColor` Palette in `LapElevationOverlayChart` | `US-89` | `DONE` |
| `TASK-89` | Immediate File Upload Loading Feedback (`FilePickerAdapter` Pre-Read `onFileSelected`, Web Cancel Cleanup, Injectable Paint-Frame Yield, Loading Card & Top Bar Spinner) & Exclusive 4-Tier Dashboard Accordion (`DashboardTier`, Interactive `TierSectionHeader`, Independent Footer & Preserved Sticky Tier 4) | `US-91`, `US-92` | `DONE` |
| `TASK-90` | Sprint 17 Bilingual Localization (`EN`/`IT`), Diagnostic Report §18 Audit (`diagnostic-report.{json,md}`), Legacy Test Migration, 4-Viewport Docker Widget Regression Suite & Golden Visual Evidence (`77`–`80`, `80/80` PNGs) | `US-93` | `DONE` |

---

### `TASK-87` — Pure-Dart Lap Inspector 15-Metric Parity, Shared 6-Step `[pace, heartRate]` Defaults, `ChartZoomViewport1D` `16.0×` Limit & `AppController` Lazy Overlay Init + Unit/Counter-Tests
- **Linked Requirements**: `US-89`, `US-90`, `Domain Guidelines §20.1.1 & §20.2`, `Tech-Spec §21.2`
- **Technical Goal**: Reorder and expand `LapOverlayMetric` in `lib/domain/models/lap_inspector_data.dart` to all `15` values in exact `ExplorerMetric` order with `requiresElevation` (`gap`/`grade` only) and add the 5 nullable 5 s smoothed fields (`smoothed5sEfGap`, `smoothed5sReGap`, `smoothed5sStepLengthM`, `smoothed5sFlightTimeMs`, `smoothed5sVerticalOscillationCm`) to `LapProfileSample` + `valueForMetric`; upgrade `LapInspectorService._buildProfileAndOverlayStats` to accept `hasValidElevationStream`, apply lap-clamped smoothing with `v >= 1.80 m/s` pause gating on all 6 speed-dependent streams (`pace`, `gap`, `efGap`, `reGap`, `stepLength`, `flightTime`), enforce `validCount >= 2` (both raw & resolved) across all 15 metrics, enforce exact §20.1.1 minimum axis spans (`0.15`, `0.05`, `0.10`, `15.0`, `1.0`, etc.), and implement the 6-step deterministic `defaultOverlaysFor` chain (`[pace, heartRate]` → `[pace, gap]` → `[pace]` → `[heartRate]` → `[gap]` → first available → `[]`); update `ExplorerTrackService.defaultTracksFor` to the identical 6-step chain; add optional `maxZoomLimit` (`default 10.0`, `maxLapInspectorZoom = 16.0`, `identity16`) to `ChartZoomViewport1D`; update `AppController` with `_hasInitializedLapOverlays` lazy initialization on fresh activity load (preserving user selections & intentional `0`-overlay empty state across lap switches); and author pure-Dart unit & counter-tests in `test/unit/sprint17_parity_zoom_defaults_test.dart`.
- **Involved Files / Modules**:
  - `lib/domain/models/lap_inspector_data.dart`
  - `lib/domain/services/lap_inspector_service.dart`
  - `lib/domain/services/explorer_track_service.dart`
  - `lib/domain/models/chart_zoom_viewport.dart`
  - `lib/state/app_controller.dart` (lazy `_hasInitializedLapOverlays` & `_reconcileLapOverlays`)
  - `test/unit/sprint17_parity_zoom_defaults_test.dart` (new)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Reuse `ChartZoomViewport1D` directly with an optional `maxZoomLimit` instead of duplicating a second viewport reducer; keep all biomechanical, scoring, coaching, propulsion, `TP-PLA`, and LLM export engines strictly untouched.
  - *Strategic Foresight*: Use `_hasInitializedLapOverlays` in `AppController` rather than hardcoding `[pace, heartRate]` on file load so every branch of the 6-step fallback chain (including outdoor no-HR → `[pace, gap]`) executes identically across `AppController` and `LapInspectorService`.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [ ] Zero Flutter imports in `lib/domain/`; `pubspec.yaml` unchanged; zero edits to Sprint 1–16 biomechanical/scoring/coaching/propulsion/TP-PLA/LLM engines.
  - [ ] All 15 `LapOverlayMetric` values match `ExplorerMetric` canonical order 1-to-1; `24915433799.zip` & `25271317917.zip` laps enable `15/15`, and `25136401457.zip` TCX laps enable exact `7/15` (`pace`, `gap`, `grade`, `heartRate`, `efGap`, `cadence`, `stepLength`) and disable `8/15`.
  - [ ] Stop/pause counter-test (`v < 1.80 m/s`) emits `null` for `pace`, `gap`, `efGap`, `reGap`, `stepLength`, `flightTime`; indoor/no-elevation counter-test disables ONLY `gap` and `grade` while keeping `efGap` and `reGap` enabled; all 6 default fallback branches pass identically on both `ExplorerTrackService` and `LapInspectorService`; `ChartZoomViewport1D.identity16` clamps cleanly to `[1.0, 16.0]` with `0.0` focal & scrub error while `ChartZoomViewport1D.identity` remains `10.0×`.

---

### `TASK-88` — Lap Inspector Independent Scroll-Safe 1D Horizontal Zoom (`1.0×–16.0×`), Bottom-Anchored Controls, Zoom-Aware GPS Scrub & Unified 15-Metric Palette in `LapElevationOverlayChart`
- **Linked Requirements**: `US-89`, `Domain Guidelines §20.1.1–§20.1.2`, `PRD §21.4 & §22.3`, `Tech-Spec §21.3`
- **Technical Goal**: Add optional `maxZoom` (default `10.0`) and `zoomHintTooltip` parameters to `ChartZoomToolbar` in `lib/ui/common/chart_zoom_controls.dart`; convert `LapElevationOverlayChart` (`lib/ui/tier4_splits/lap_inspector/lap_elevation_overlay_chart.dart`) to a `StatefulWidget` owning `ChartZoomViewport1D _viewport = ChartZoomViewport1D.identity16` that auto-resets to `1.0×` in `didUpdateWidget` whenever `widget.data.lapIndex != oldWidget.data.lapIndex`; adopt the unified 15-color `explorerMetricColor` palette across chips, strokes, crosshair dots, and readout tokens; wire all 5 new metrics (`efGap`, `reGap`, `stepLength`, `flightTime`, `verticalOscillation`) into chip tooltips, live scrub readout tokens, secondary `[min–max unit]` range pills, and Right Y-Axis tick labels; render bottom-anchored `ChartZoomViewportBar` (`lap_inspector_zoom_viewport_bar`) + right-aligned `ChartZoomToolbar` (`keyPrefix: 'lap_inspector_chart'`, `maxZoom: 16.0`, `zoomHintTooltip: s.lapInspectorZoomHint`) directly below the plot canvas; wire `handleChartZoomPointerSignal` (`Ctrl/⌘ + Scroll`, unmodified wheel bubbles cleanly to `lap_inspector_scroll_view`), `ChartPinchScaleGestureRecognizer`, `ChartSinglePointerHorizontalDragGestureRecognizer` (pan when zoomed, scrub at `1.0×`), and `TapGestureRecognizer` (tap-scrub at any zoom); map pointer X via `uLap = _viewport.fromViewportFraction(uPlot)` into `scrubFraction.value` so the GPS map beacon stays exact across `1.0×–16.0×` while chart zoom stays 100% independent of `LapGpsMapView` zoom; and clip `_LapElevationOverlayPainter` strictly inside `plotRect` with zoom-invariant global Y-axes and zoomed X-axis distance ticks.
- **Involved Files / Modules**:
  - `lib/ui/common/chart_zoom_controls.dart`
  - `lib/ui/tier4_splits/lap_inspector/lap_elevation_overlay_chart.dart`
  - `lib/l10n/app_strings.dart` (5 new overlay labels + `lapInspectorZoomHint` + 15-metric `lapInspectorOverlayLabel` switch)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep `_viewport` strictly local to `_LapElevationOverlayChartState` (zero `AppController` bloat) and reuse all existing `chart_zoom_controls.dart` widgets and gesture recognizers verbatim.
  - *Strategic Foresight*: Delegate Lap Inspector overlay colors cleanly to `explorerMetricColor` so any future theme tweak keeps Chart 1 and Lap Inspector 100% synchronized.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [ ] All 15 chips render in canonical `ExplorerMetric` order with identical accent colors and wrap with zero RenderFlex overflow across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` & `IT`.
  - [ ] Bottom-anchored `ChartZoomViewportBar` + `ChartZoomToolbar` support `1.0×–16.0×` via buttons, `Ctrl/⌘ + Scroll`, and 2-finger pinch; unmodified mouse wheel passes cleanly to `lap_inspector_scroll_view` (`US-13`).
  - [ ] Scrubbing at `3.0×` / `8.0×` / `16.0×` updates `scrubFraction` to exact `u_0 + u_plot / z` so GPS beacon and live readout match the zoomed sub-lap position; map zoom never changes chart zoom and vice versa; stepping `Prev`/`Next` lap resets chart zoom to `1.0×`; unified `{pace, gap}` inverted Right Y-Axis remains intact.

---

### `TASK-89` — Immediate File Upload Loading Feedback & Exclusive 4-Tier Dashboard Accordion
- **Linked Requirements**: `US-91`, `US-92`, `Domain Guidelines §20.3`, `PRD §22.3`, `Tech-Spec §21.4`
- **Technical Goal**: Extend `FilePickerAdapter.pickActivityFile({void Function(String fileName)? onFileSelected})` across `file_picker_adapter.dart`, `file_picker_adapter_web.dart` (invoking `onFileSelected?.call(file.name)` synchronously inside `uploadInput.onChange` before `reader.readAsArrayBuffer(file)` and handling DOM `cancel` event cleanup), and `file_picker_adapter_stub.dart`; upgrade `AppController` with `loadingFileName`, injectable `yieldFrame` (`32 ms` on `kIsWeb`, `Duration.zero` on Dart VM), `_beginActivityLoading` (setting `isLoading = true`, closing any open `LapInspectorHost`, notifying listeners), pre-parse paint-frame yield in both `pickAndLoadFile` and `loadSampleActivity`, and guaranteed `finally` reset; add `enum DashboardTier { tier1, tier2, tier3, tier4 }`, `expandedTier` (default `DashboardTier.tier1`, reset to `tier1` in `ingestAndAnalyzeBytes` only, preserved across all in-session edits), `isTierExpanded`, `toggleDashboardTier`, and `setExpandedTier` in `AppController`; upgrade `DashboardScreen` loading state (`activity_loading_indicator` dark-lab card with `CircularProgressIndicator`, `uploadLoadingTitle`, `uploadLoadingSubtitle`, optional `activity_loading_filename`) and `TopControlBar._buildUploadButton` (disabled compact `14 px` spinner + `uploadLoadingTopbarStatus` while `isLoading`); upgrade `TierSectionHeader` in `lib/ui/common/section_card.dart` into an accessible interactive accordion bar (`Semantics(button: true, expanded: isExpanded)`, hover cursor, active cyan border/tint, trailing chevron, localized tooltip); and wire Exclusive 4-Tier Accordion conditional mounting in `DashboardScreen` (`accordion_tier_header_tier1`..`tier4`, preserving `ActivityBanner`/`ActivityLapSummaryBar` above `TIER 1`, sticky `SliverSplitsHeatmapTable` when `TIER 4` is open, and permanently visible footer `LlmPromptExportCard` below `TIER 4`).
- **Involved Files / Modules**:
  - `lib/platform/file_picker_adapter.dart`
  - `lib/platform/file_picker_adapter_web.dart`
  - `lib/platform/file_picker_adapter_stub.dart`
  - `lib/state/app_controller.dart`
  - `lib/ui/common/section_card.dart`
  - `lib/ui/header/top_control_bar.dart`
  - `lib/ui/dashboard_screen.dart`
  - `lib/l10n/app_strings.dart` (loading + accordion `EN`/`IT` keys)
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Model exclusive accordion state as a single nullable `DashboardTier? _expandedTier` (`null` = all closed) rather than a `Map<DashboardTier, bool>` that could drift into multi-open states.
  - *Strategic Foresight*: Injectable `yieldFrame` on `AppController` guarantees real Web frame compositing before CPU-bound ZIP/FIT decoding while letting Docker widget tests deterministically pause mid-load to verify/screenshot the loading card and Top Bar spinner with zero flaky timers.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [ ] Selecting a file from Home Page CTA, Top Bar `Upload` button (empty or loaded), or `loadSampleActivity` immediately displays `activity_loading_indicator` and Top Bar `Loading…`/`Caricamento…` spinner before bytes finish parsing; canceling the picker leaves `isLoading == false`; corrupt files cleanly reset `isLoading` in `finally` and show the error banner; starting an upload closes any open Lap Inspector.
  - [ ] Exclusive 4-Tier Accordion starts with `TIER 1` expanded on fresh activity load, switches exclusively on header tap, allows collapsing all 4 TIERs (`expandedTier == null`), preserves `expandedTier` across profile/run-type/locale/lap/inspector actions, keeps `LlmPromptExportCard` permanently visible below `TIER 4`, and preserves sticky `SliverSplitsHeatmapTable` headers when `TIER 4` is expanded.
  - [ ] Zero RenderFlex overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in both `EN` and `IT` (including `TopControlBar` `Caricamento…` state on `375 px`).

---

### `TASK-90` — Sprint 17 Bilingual Localization (`EN`/`IT`), Diagnostic Report §18 Audit, Legacy Test Migration, 4-Viewport Docker Suite & Golden Visual Evidence (`77`–`80`)
- **Linked Requirements**: `US-93`, `Domain Guidelines §20.4`, `PRD §22.3–§22.4`, `AGENTS.md §1.6`, `Tech-Spec §21.5`
- **Technical Goal**: Verify 100% of §20.4.2 bilingual (`EN`/`IT`) copy keys in `lib/l10n/app_strings.dart`; extend `DiagnosticExporter` (`lib/domain/services/diagnostic_exporter.dart`) and `test/reports/diagnostic_report_generator_test.dart` with JSON key `sprint17LapInspectorParityDefaultsAndUx` and Markdown Section `## 18.` (updating Sprint 11/12 default assertions cleanly so Sprint 11 unified `{pace, gap}` audit tests `[pace, gap]` explicitly while reporting Sprint 17 `[pace, heartRate]` defaults); migrate any existing unit/widget/golden tests that either assert legacy `[pace, gap]` defaults, `10`-metric `LapOverlayMetric` counts, old `FilePickerAdapter` override signatures, or scroll `DashboardScreen` directly to collapsed Tier 2/3/4 sections (expanding the target tier cleanly via `setExpandedTier` or tapping `accordion_tier_header_tier*` without dropping any existing assertions); author the comprehensive 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`) Docker widget & interaction test suite (`test/widget/sprint17_ux_and_inspector_widget_test.dart`); and append Sprint 17 Golden PNGs `77`–`80` to `test/goldens/dashboard_screenshots_test.dart` — verified 100% inside Docker.
- **Involved Files / Modules**:
  - `lib/l10n/app_strings.dart` (audit all 15 §20.4.2 keys in `EN` & `IT`)
  - `lib/domain/services/diagnostic_exporter.dart` (add §18 JSON + Markdown; align Sprint 11/12 default audit references)
  - `test/reports/diagnostic_report_generator_test.dart`
  - Existing unit/widget/golden test files requiring clean migration for `[pace, heartRate]` defaults, `15` `LapOverlayMetric`s, `FilePickerAdapter` signature, or `TIER 1` default accordion state
  - `test/widget/sprint17_ux_and_inspector_widget_test.dart` (new — 4-viewport `EN`/`IT` suite)
  - `test/goldens/dashboard_screenshots_test.dart` (append Golden PNGs `77`–`80`; update Golden `54` to expand `TIER 4` cleanly)
  - `docs/04-reviews/screenshots/diagnostic-report.{json,md}` (regenerated via Docker)
  - `docs/04-reviews/screenshots/77-sprint17-exclusive-accordion-and-loading-desktop.png` (new via Docker)
  - `docs/04-reviews/screenshots/78-sprint17-chart1-pace-hr-and-lap-inspector-15metrics-zoom-desktop.png` (new via Docker)
  - `docs/04-reviews/screenshots/79-sprint17-italian-tcx-15metrics-guards-and-accordion-desktop.png` (new via Docker)
  - `docs/04-reviews/screenshots/80-sprint17-mobile-portrait-accordion-and-lap-inspector-zoom.png` (new via Docker)
- **Docker Verification Commands & DoD**:
  - [ ] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [ ] `./scripts/test.sh` passes `100%` of existing and new Sprint 17 unit, counter, invariance, and 4-viewport widget tests inside Docker with zero external network calls and zero `RenderFlex` overflows.
  - [ ] `./scripts/generate-reports.sh` emits updated `diagnostic-report.{json,md}` (confirming exact Sprint 1–16 tri-fixture invariance `84/100`, `71/100`, `83/100` + complete §18 audit) and all `80/80` Golden PNGs (`01`–`80`, including new `77`–`80`) cleanly inside Docker with zero missing-glyph `▯` boxes.


---

## Sprint 18 — Accordion UX Clarity: Explicit Expand/Collapse Signifiers, Plain-Language Tier Titles, Live Content-Preview Chips & Unified Visual Containment (`US-94` – `US-96`)

| Task ID | Title | Linked Stories | Status |
| :--- | :--- | :---: | :---: |
| `TASK-91` | Sprint 18 Bilingual Copy (`lib/l10n/app_strings.dart`, 23 PRD §23.4 Keys) & Upgraded `TierSectionHeader` (`Expand`/`Collapse` Pill, `4 px` Left Accent Stripe, Thematic Icons, Responsive Plain-Language Header + `TierPreviewChip`) + `TierAccordionBody` | `US-94`, `US-95`, `US-96` | `DONE` |
| `TASK-92` | `DashboardScreen` Unified Visual Containment (`TIER 1`–`TIER 3` `TierAccordionBody` + Live `Score`/`Coach`/`Laps` Chips, Strictly NO Quick-Jump Bar) & Flush `SliverSplitsHeatmapTable(attachedToAccordionHeader: true)` Sticky-Header Continuity | `US-95`, `US-96` | `DONE` |
| `TASK-93` | Sprint 18 4-Viewport Docker Regression Suite (`test/widget/sprint18_accordion_clarity_widget_test.dart`), Refreshed Golden PNGs `77`–`80`, New Golden PNG `81` (`81/81` PNGs) & Full Docker Verification | `US-94`, `US-95`, `US-96` | `DONE` |

---

### `TASK-91` — Sprint 18 Bilingual Copy (23 PRD §23.4 Keys) & Upgraded `TierSectionHeader`, `TierPreviewChip` + `TierAccordionBody`
- **Linked Requirements**: `US-94`, `US-95`, `US-96`, `PRD §23.3–§23.4`, `Tech-Spec §22.2 & §22.5`
- **Technical Goal**: Add all 23 canonical Sprint 18 `EN`/`IT` localization getters and helpers to `lib/l10n/app_strings.dart` (strictly zero raw Unicode arrows/triangles); introduce immutable `TierPreviewChip` and `TierAccordionBody` alongside the upgraded interactive `TierSectionHeader` in `lib/ui/common/section_card.dart` featuring the explicit bordered `Expand`/`Collapse` (`Apri`/`Chiudi`) action pill (`actionPillKey` + native `Icons.keyboard_arrow_down`/`up`), O(1) `ClipRRect` + `Stack` `4 px` left vertical accent stripe (bright cyan when expanded, muted when collapsed), optional thematic Material `leadingIcon`, full-contrast non-all-caps plain-language title (`14.5 px` desktop / `13.5 px` mobile), horizontal `Wrap` of `previewChips` visible both collapsed and expanded, crisp `InkWell` hover tint & `Semantics(button: true, expanded: isExpanded)`, and `attachToBody` square-bottom fusion when expanded.
- **Involved Files / Modules**:
  - `lib/l10n/app_strings.dart`
  - `lib/ui/common/section_card.dart`
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Keep all accordion header/body visual primitives co-located in `section_card.dart` with zero changes to `lib/domain/`, `AppController`, or `pubspec.yaml`.
  - *Strategic Foresight*: Use `ClipRRect` + `Stack(Positioned(left: 0, width: 4))` instead of `IntrinsicHeight` or non-uniform `Border` + `borderRadius` so multi-line `Wrap` chips lay out in single pass with zero Flutter border assertions across all viewports.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [ ] All 23 PRD §23.4 keys implemented verbatim in `EN` & `IT`; zero raw Unicode `▾`, `▴`, or `→` symbols anywhere in UI code.
  - [ ] Collapsed `TierSectionHeader` renders as a standalone `10 px` rounded card; expanded (`attachToBody: true`) renders rounded top / square bottom with zero gap and seamless `4 px` left cyan stripe into `TierAccordionBody`.
  - [ ] Mobile (`< 600 px`) stacks `[Icon + TIER N + Action Pill]` on Row 1 above full-width title and wrapped chips with zero `RenderFlex` overflow at `375×812`.

---

### `TASK-92` — `DashboardScreen` Unified Containment & Flush `SliverSplitsHeatmapTable` Sticky-Header Integration
- **Linked Requirements**: `US-95`, `US-96`, `PRD §23.3`, `Tech-Spec §22.3–§22.4`
- **Technical Goal**: Wire all 4 Sprint 18 `TierSectionHeader` instances in `lib/ui/dashboard_screen.dart` with thematic Material icons (`Icons.monitor_heart_outlined`, `Icons.show_chart`, `Icons.analytics_outlined`, `Icons.table_rows_outlined`), plain-language titles, live dynamic `TierPreviewChip` lists (`Score {N}/100` emphasized, `16 KPIs`, conditional `Virtual Coach` / `Virtual Coach ({C})`, `Multi-Metric Chart`, `Elevation`, `Click Lap -> Map`, `7 Charts` + 5 topics, live `{N} Laps` / `1 Lap` emphasized, `Heatmap Table`, `Lap Map & Profile`), `actionLabel` (`Expand`/`Collapse` | `Apri`/`Chiudi`), `actionPillKey` (`accordion_tier_action_pill_tier1`..`tier4`), and `attachToBody: tierNOpen`; wrap expanded `TIER 1`, `TIER 2`, and `TIER 3` children in `TierAccordionBody(key: ValueKey('accordion_tier_body_tier1..3'))` with strictly NO internal quick-jump summary bar; and add `bool attachedToAccordionHeader = false` to `SliverSplitsHeatmapTable` (`lib/ui/tier4_splits/splits_heatmap_table.dart`) so expanded `TIER 4` fuses flush onto all 3 slivers (top chrome, pinned sticky header, and rows) with matching `1.2 px` cyan border, continuous `4 px` left cyan stripe, and symmetric `+4.0 px` left padding maintaining `0.0 px` horizontal lock-step while preserving Sprint 11 sticky headers and permanently mounted footer `LlmPromptExportCard`.
- **Involved Files / Modules**:
  - `lib/ui/dashboard_screen.dart`
  - `lib/ui/tier4_splits/splits_heatmap_table.dart`
- **KISS / YAGNI vs. Strategic Foresight**:
  - *KISS*: Preserve `SliverSplitsHeatmapTable`'s proven `SliverMainAxisGroup` + `SliverPersistentHeader(pinned: true)` structure untouched; only parameterize outer chrome/stripe when `attachedToAccordionHeader == true`.
  - *Strategic Foresight*: Keep standalone `SplitsHeatmapTable` and default `attachedToAccordionHeader = false` 100% backward-compatible for all isolated widget/golden tests.
- **Technical Acceptance & Clean Code Criteria (DoD)**:
  - [ ] Zero edits in `lib/domain/` or `lib/state/app_controller.dart`; strictly NO internal quick-jump bar inside any expanded tier.
  - [ ] Live `Score {N}/100`, `Virtual Coach ({C})`, and `{N} Laps` / `1 Lap` chips update dynamically across fixtures and lap/phase filter edits in both collapsed and expanded states.
  - [ ] Expanded `TIER 4` renders flush with its header and preserves pinned sticky 18/19/20-column header and `0.0 px` column lock-step during vertical/horizontal scroll; `LlmPromptExportCard` remains permanently visible below `TIER 4`.

---

### `TASK-93` — Sprint 18 4-Viewport Docker Regression Suite, Refreshed Goldens `77`–`80` & New Golden `81` (`81/81` PNGs)
- **Linked Requirements**: `US-94`, `US-95`, `US-96`, `PRD §23.3`, `AGENTS.md §1.6`, `Tech-Spec §22.5`
- **Technical Goal**: Author comprehensive 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`) Docker widget regression tests in `test/widget/sprint18_accordion_clarity_widget_test.dart` covering `Expand`/`Collapse` (`Apri`/`Chiudi`) pills, plain-language titles, live dynamic chips (`Score 84/100` vs `83/100`, `Virtual Coach` vs `Virtual Coach ({C})`, `29 Laps` → `1 Lap`, `27 Lap` IT), unified `TierAccordionBody` framing (`TIER 1`–`TIER 3`), flush `TIER 4` sticky-header scroll pinning, zero quick-jump bar, permanently mounted `LlmPromptExportCard`, and zero `RenderFlex` overflows; verify all existing Sprint 1–17 tests pass; refresh Golden PNGs `77`–`80` and add Golden PNG `81` (`81-sprint18-accordion-clarity-tier3-and-tier4-containment-desktop.png`) in `test/goldens/dashboard_screenshots_test.dart` — verified 100% inside Docker.
- **Involved Files / Modules**:
  - `test/widget/sprint18_accordion_clarity_widget_test.dart` (new)
  - `test/goldens/dashboard_screenshots_test.dart` (refresh `77`–`80`, append `81`)
  - `docs/04-reviews/screenshots/77-sprint17-exclusive-accordion-and-loading-desktop.png` (refreshed via Docker)
  - `docs/04-reviews/screenshots/78-sprint17-chart1-pace-hr-and-lap-inspector-15metrics-zoom-desktop.png` (refreshed via Docker)
  - `docs/04-reviews/screenshots/79-sprint17-italian-tcx-15metrics-guards-and-accordion-desktop.png` (refreshed via Docker)
  - `docs/04-reviews/screenshots/80-sprint17-mobile-portrait-accordion-and-lap-inspector-zoom.png` (refreshed via Docker)
  - `docs/04-reviews/screenshots/81-sprint18-accordion-clarity-tier3-and-tier4-containment-desktop.png` (new via Docker)
- **Docker Verification Commands & DoD**:
  - [ ] `./scripts/analyze.sh` passes inside Docker with `0` errors and `0` warnings.
  - [ ] `./scripts/test.sh` passes `100%` of existing and new Sprint 18 4-viewport widget tests inside Docker with zero external network calls and zero `RenderFlex` overflows.
  - [ ] `./scripts/generate-reports.sh` passes and emits all `81/81` Golden PNGs (`01`–`81`, including refreshed `77`–`80` and new `81`) cleanly inside Docker with zero missing-glyph `▯` boxes and bit-for-bit Sprint 1–17 `diagnostic-report.{json,md}` invariance.
