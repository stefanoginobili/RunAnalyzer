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
