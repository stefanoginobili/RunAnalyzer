# Technical Specifications & Architecture — RunAnalyzer v1

> **Author**: `tech-lead` (Technical Lead, Architect & Code Reviewer)  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Target Platform**: 100% Dockerized Flutter Web Application  
> **Reference Inputs**: [`docs/01-product/prd.md`](../01-product/prd.md), [`docs/01-product/domain-guidelines.md`](../01-product/domain-guidelines.md), [`test/fixtures/24915433799.zip`](../../test/fixtures/24915433799.zip)

---

## 1. Architectural Philosophy: Pragmatic KISS/YAGNI + Strategic Foresight

Our architecture balances **simplicity and zero bloat (KISS / YAGNI)** with **targeted structural seams (Strategic Foresight)** so that Sprint 1 delivers a rock-solid, blazing-fast laboratory-grade Single-Activity Analyzer while keeping future expansion paths effortless:

| Architectural Decision | KISS / YAGNI (Keep Minimal Today) | Strategic Foresight (Targeted Seam Today) |
| :--- | :--- | :--- |
| **`.fit` & `.zip` Ingestion** | Self-contained, deterministic **Pure-Dart FIT Binary Protocol Decoder** (`lib/data/fit/`) + `archive` package for `.zip` extraction. Zero fragile third-party FIT packages that mis-scale Running Dynamics fields or break on Flutter Web. | Clean `ActivityIngestionService` interface returning an immutable `RawFitActivity` DTO. Future support for `.tcx`/`.gpx`, multi-file batch import, or Strava/Garmin API streams plugs into the same DTO without touching the domain engine. |
| **Domain Calculation Engine** | 100% **Pure Dart (`lib/domain/`)** with **zero Flutter UI imports** (`package:flutter/...` is strictly forbidden in `lib/domain/` and `lib/data/fit/`). Synchronous, deterministic execution over typed arrays/lists. | Strict separation between **`RawFitActivity`** (parsed once on file upload) and **`AnalyzedActivity`** (computed dynamically from `RawFitActivity` + `RunnerProfile`). Changing a Runner Profile (`91 kg`, `172 cm`, `L0 = 80 cm`, etc.) recalculates all metrics in `< 15 ms` without re-parsing the binary `.fit` file. |
| **State Management** | Native Flutter **`ChangeNotifier` / `ValueNotifier` + `ListenableBuilder`** (`AppController` & `ProfileRepository`). Zero code-generation bloat (`freezed`/`build_runner` avoided), zero heavy external state frameworks. | Decoupled `ProfileRepository` interface backed by browser `localStorage` (`shared_preferences` or web storage adapter + in-memory fallback for tests) pre-seeded with the client's Default Reference Profile. |
| **Chart Rendering Engine** | Purpose-built, high-FPS **`CustomPainter` scientific canvas charts (`lib/ui/charts/`)** with shared geometry/scale helpers. External chart libraries struggle with inverted GCT axes, $T_1 \rightarrow T_3$ centroid vectors, 6-axis radar polygons, and synchronized multi-track crosshairs. | Unified `ChartTheme` and `ViewportSyncController` (`ValueNotifier<int?>` hovered sample index) so hovering on any track in Tier 2 immediately synchronizes readouts across all tracks at 60 FPS using `RepaintBoundary`. |
| **Docker & Verification Pipeline** | Single unified `Dockerfile` (multi-stage: `dev-test` stage with Flutter SDK + headless Chromium/fonts and `prod-web` stage with `nginx:alpine`) orchestrated via clean `scripts/*.sh` wrappers. | Pure-Dart CLI & test harness (`test/diagnostic_report_generator_test.dart` & `test/golden_screenshots_test.dart`) that generates both `diagnostic-report.json`/`diagnostic-report.md` and high-resolution `*.png` screenshots inside Docker. |

---

## 2. Technology Stack & Package Dependencies (`pubspec.yaml`)

To maximize stability, compilation speed inside Docker, and Web compatibility, dependencies are intentionally minimal:

- **SDK Constraints**: `sdk: '>=3.2.0 <4.0.0'` (compatible with stable Flutter Docker images).
- **Runtime Dependencies**:
  - `flutter` (SDK)
  - `archive: ^3.4.10` (or `^3.6.0` — pure Dart in-memory `.zip` decompression via `ZipDecoder().decodeBytes(bytes)`).
  - Clean conditional imports (`lib/platform/file_picker_adapter.dart` + `storage_adapter.dart`) using standard Dart Web APIs and in-memory test stubs so the app has **zero native plugin compilation friction** in Docker and tests.
- **Dev Dependencies**:
  - `flutter_test` (SDK)
  - `flutter_lints: ^3.0.0`
- **Bundled Flutter Assets (`pubspec.yaml`)**:
  - `test/fixtures/24915433799.zip` MUST be registered under `flutter: assets:` so the web app can load the built-in reference workout on startup or via the **"Load Sample Run (`24915433799.zip`)"** button using `rootBundle.load('test/fixtures/24915433799.zip')`.

---

## 3. Directory & Module Structure

```text
RunAnalyzer/
├── Dockerfile                          # Multi-stage Docker build (flutter-sdk test/build -> nginx:alpine web server)
├── docker-compose.yml                  # Container definitions for dev/test/build/serve
├── pubspec.yaml                        # Minimal dependencies + bundled test/fixtures/24915433799.zip asset
├── analysis_options.yaml               # Strict Dart analyzer rules (zero warnings policy)
├── scripts/                            # 100% Dockerized automation scripts (Zero Host Pollution)
│   ├── docker-shell.sh                 # Helper to run arbitrary commands inside the Flutter Docker image
│   ├── analyze.sh                      # Runs `dart analyze` & `flutter pub get` inside Docker
│   ├── test.sh                         # Runs full unit, counter-test & widget suite inside Docker
│   ├── generate-reports.sh             # Generates diagnostic-report.json/.md + *.png screenshots in docs/04-reviews/screenshots/
│   └── build-and-serve.sh              # Builds production Flutter Web image and starts container on port 8080
├── web/
│   ├── index.html                      # Dark-mode scientific loader + viewport metadata
│   └── manifest.json
├── lib/
│   ├── AGENTS.md                       # Clean Code & Flutter guidelines
│   ├── main.dart                       # App entry point, dark-mode theme, and sample auto-load bootstrap
│   ├── platform/                       # Cross-platform Web/VM abstractions (conditional imports)
│   │   ├── storage_adapter.dart        # Key-value persistence interface (Web localStorage vs In-Memory test)
│   │   ├── storage_adapter_web.dart
│   │   ├── storage_adapter_stub.dart
│   │   ├── file_picker_adapter.dart    # Browser file picker / dropzone vs test stub
│   │   ├── file_picker_adapter_web.dart
│   │   └── file_picker_adapter_stub.dart
│   ├── data/                           # Binary Ingestion & Persistence (Pure Dart — zero Flutter UI imports)
│   │   ├── fit/
│   │   │   ├── fit_binary_decoder.dart # Complete FIT binary protocol parser (Header, Def/Data msgs, Dev fields, CRC)
│   │   │   ├── fit_field_scaling.dart  # Canonical FIT scale/offset conversions + physical bounds sentinel verifier
│   │   │   └── activity_ingestor.dart  # Handles both .fit and .zip Uint8List buffers -> RawFitActivity
│   │   └── repositories/
│   │       └── profile_repository.dart # CRUD persistence for RunnerProfile list + pre-seeded Default Profile
│   ├── domain/                         # Scientific & Coaching Engine (100% Pure Dart — zero Flutter imports)
│   │   ├── models/
│   │   │   ├── runner_profile.dart     # Anthropometrics (m, H, L0), HR/Pace anchors, SensorPlacementTier
│   │   │   ├── raw_fit_activity.dart   # Immutable parsed messages: session, laps, records, device_info, user_profile, hrv
│   │   │   ├── sample_point.dart       # Cleaned + derived 1 Hz telemetry sample (Stages 1–4 + Morin/Minetti/ORI)
│   │   │   ├── split_summary.dart      # 1 km auto-split and recorded FIT lap biomechanical aggregates
│   │   │   ├── coaching_insight.dart   # 3-Layer Coaching Prescription & Health Pillar scores
│   │   │   └── analyzed_activity.dart  # Complete computed analytical state ready for UI & JSON/MD export
│   │   ├── services/
│   │   │   ├── signal_cleaner.dart     # 4-Stage Pipeline: Sentinels, Active Running Gate, Grade Smoothing, Rolling Windows
│   │   │   ├── biomechanics_engine.dart# Morin Spring-Mass, Minetti GAP/NGP, RE/C_mech, Duty Factor, Asymmetry, ORI
│   │   │   ├── durability_engine.dart  # Post-warmup Pa:Hr & Pw:Hr Decoupling, Iso-Pace T1->T3 BFDI, Pace Buckets
│   │   │   ├── split_calculator.dart   # 1 km Auto-Splits & Recorded FIT Laps aggregator
│   │   │   ├── threshold_evaluator.dart# Speed-contextualized Optimal / Monitor / Action Needed grading + Health Scores
│   │   │   ├── virtual_coach.dart      # Rules 1–5 evaluator + 3-Layer Prescription generator + Strengths detector
│   │   │   ├── activity_analyzer.dart  # Orchestrator: (RawFitActivity, RunnerProfile) -> AnalyzedActivity
│   │   │   └── diagnostic_exporter.dart# Pure-Dart formatter exporting AnalyzedActivity to JSON & Markdown reports
│   ├── state/
│   │   └── app_controller.dart         # ChangeNotifier managing RawFitActivity, RunnerProfiles, ActiveProfile, UI toggles
│   └── ui/                             # Flutter Web Presentation Layer
│       ├── theme/
│       │   └── lab_theme.dart          # High-contrast Dark Sports Lab palette, typography, semantic zone colors
│       ├── common/
│       │   ├── status_badge.dart       # Optimal (Emerald) / Monitor (Amber) / Action Needed (Coral) pill badges
│       │   ├── metric_tooltip.dart     # Scientific formula + plain-English hover/expand explainer
│       │   └── section_card.dart       # Reusable dark laboratory glass panel
│       ├── header/
│       │   ├── top_control_bar.dart    # File Dropzone/Picker, "Load Sample Run" button, Active Profile Selector
│       │   ├── activity_banner.dart    # Macro summary + Detected Hardware Sensor Badges + Confidence Tier
│       │   └── profile_manager_modal.dart # Multi-Profile CRUD Drawer/Dialog + one-click FIT profile import
│       ├── tier1_executive/
│       │   ├── health_score_panel.dart # Overall Score (0-100) + 4 Pillar Sub-Score gauges
│       │   ├── kpi_cards_grid.dart     # Categorized KPI cards (Pace/Power, Gait, Spring-Mass, Spatial, Symmetry/Durability)
│       │   └── virtual_coach_panel.dart# Strengths badges + 3-Layer Prescription Cards (Diagnosis, Cues, Drills)
│       ├── tier2_timeseries/
│       │   └── synchronized_explorer_chart.dart # Chart 1: Distance/Time & Raw/Smoothed toggles, Elevation backdrop, multi-track CustomPainter + crosshair
│       ├── tier3_correlations/
│       │   ├── stiffness_scatter_chart.dart     # Chart 2: GCT vs k_leg scatter + T1->T3 Fatigue Drift Vector + mode switcher
│       │   ├── gait_duty_ribbon_chart.dart      # Chart 3: Stacked Stance (t_c) vs Flight (t_f) + Duty Factor & ORI trend
│       │   ├── gct_asymmetry_chart.dart         # Chart 4: Symmetrical 50/50 L/R gauge + 1 km longitudinal split drift bars
│       │   ├── aerobic_decoupling_chart.dart    # Chart 5: Post-warmup EF_GAP & EF_Power + H1/H2 mean lines + drift regression
│       │   ├── pace_bucket_profile_chart.dart   # Chart 6: 0:15/km speed-stratified buckets vs SPM_ref(v) and t_c,ref(v)
│       │   └── fatigue_drift_radar_chart.dart   # Chart 7a: 6-axis T1 vs T3 normalized radar polygon + BFDI component deltas
│       ├── tier4_splits/
│       │   └── splits_heatmap_table.dart        # Chart 7b: 18-column Auto 1 km Splits / Recorded Laps speed-tinted heatmap table
│       └── dashboard_screen.dart       # Responsive 4-Tier scrollable laboratory workspace
└── test/
    ├── fixtures/
    │   └── 24915433799.zip             # Primary real Garmin activity fixture (contains 24915433799_ACTIVITY.fit)
    ├── unit/
    │   ├── fit_ingestor_test.dart      # Positive + counter-tests for .zip/.fit binary parsing, scale/offset & corrupted bytes
    │   ├── signal_cleaner_test.dart    # Positive + counter-tests for Stage 1-4 hygiene, sentinels, active gate, grade clamp
    │   ├── biomechanics_engine_test.dart # Exact mathematical verification of Morin, Minetti, Duty Factor, ORI + counter-tests
    │   ├── durability_and_coach_test.dart# Verification of Pa:Hr, Pw:Hr, T1->T3 BFDI, Rules 1-5 + counter-tests
    │   └── profile_reactivity_test.dart # Verifies Multi-Profile CRUD and instant recalculation (e.g. 91kg vs 70kg, L0=80cm vs fallback)
    ├── reports/
    │   └── diagnostic_report_generator_test.dart # Generates docs/04-reviews/screenshots/diagnostic-report.{json,md}
    └── goldens/
        └── dashboard_screenshots_test.dart       # Renders full dashboard & individual charts to docs/04-reviews/screenshots/*.png
```

---

## 4. Deep-Dive Technical Specifications

### 4.1 Pure-Dart `.fit` & `.zip` Binary Ingestion (`lib/data/fit/`)
Third-party Dart FIT parsers often fail on Developer Data fields, compressed timestamp headers, or Running Dynamics scale factors (`stance_time`, `vertical_oscillation`, `stance_time_balance`, `step_length`). Writing a clean, self-contained **FIT Protocol Binary Decoder (`fit_binary_decoder.dart`)** in ~300 lines of pure Dart gives us 100% deterministic control:

1. **ZIP Archive Unpacking (`activity_ingestor.dart`)**:
   - Inspects the first 4 magic bytes of the `Uint8List`:
     - If `0x50 0x4B 0x03 0x04` (`PK\x03\x04` ZIP header), decompresses in memory via `ZipDecoder().decodeBytes(bytes)` and selects the first entry ending in `.fit` (case-insensitive). Throws a descriptive `FitIngestionException` if no `.fit` entry exists or if the archive is corrupted.
     - Otherwise, validates the FIT file header (`.FIT` ASCII magic at bytes `8..11`).
2. **FIT Binary Protocol State Machine (`fit_binary_decoder.dart`)**:
   - Supports standard 14-byte and 12-byte FIT file headers and chained FIT files.
   - Parses **Definition Messages** (normal header bit `7 = 0`, bit `6 = 1`, with optional Developer Data flag bit `5 = 1`): records endianness (`0` = little-endian, `1` = big-endian), Global Message Number, field definitions (`fieldDefNum`, `size`, `baseType`), and skips/reads Developer Data definitions cleanly.
   - Parses **Data Messages** (normal header bit `7 = 0`, bit `6 = 0`) and **Compressed Timestamp Headers** (bit `7 = 1`, local message type in bits `5..6`, 5-bit time offset in bits `0..4`).
   - Filters out FIT base-type invalid sentinel values **before** scaling:
     - `enum` (`0xFF`), `sint8` (`0x7F`), `uint8` (`0xFF`), `sint16` (`0x7FFF`), `uint16` (`0xFFFF`), `sint32` (`0x7FFFFFFF`), `uint32` (`0xFFFFFFFF`), `uint8z` (`0x00`), `uint16z` (`0x0000`), `uint32z` (`0x00000000`).
3. **Explicit Scale/Offset Table & Physical Bounds Verification (`fit_field_scaling.dart`)**:
   - Applies exact conversions from Domain Guidelines §1.1:
     - `timestamp` (#253): `FIT_EPOCH_OFFSET_SEC = 631065600` (`1989-12-31T00:00:00Z`) $\rightarrow$ `DateTime.fromMillisecondsSinceEpoch((raw + 631065600) * 1000, isUtc: true)`.
     - `position_lat` (#0), `position_long` (#1): `raw * (180.0 / 2147483648.0)` degrees.
     - `distance` (#5): `raw / 100.0` meters (`m`).
     - `enhanced_speed` (#73) / `speed` (#6): `raw / 1000.0` `m/s`.
     - `enhanced_altitude` (#78) / `altitude` (#2): `(raw / 5.0) - 500.0` meters (`m`).
     - `grade` (#9): `raw / 100.0` `%`.
     - `heart_rate` (#3): `raw.toDouble()` `bpm`.
     - `cadence` (#4) + `fractional_cadence` (#53): `totalSpm = 2.0 * (cadence + (fractionalCadence / 128.0))` `spm`.
     - `power` (#7): `raw.toDouble()` `W`; `accumulated_power` (#29): `raw.toDouble()` `J`.
     - `vertical_oscillation` (#39): `raw / 10.0` `mm` (and `cm = mm / 10.0`, `m = mm / 1000.0`).
     - `stance_time_percent` (#40): `raw / 100.0` `%`.
     - `stance_time` (#41): `raw / 10.0` `ms` (and `s = ms / 1000.0`).
     - `activity_type` (#42): `raw` enum (`1` = Running, `6` = Walking).
     - `vertical_ratio` (#83): `raw / 100.0` `%`.
     - `stance_time_balance` (#84): `raw / 100.0` `% Left`.
     - `step_length` (#85): `raw / 10.0` `mm` (and `m = mm / 1000.0`).
     - `temperature` (#13): `raw.toDouble()` `°C`.
   - Extracts `session` (#18), `lap` (#19), `record` (#20), `device_info` (#23), `user_profile` (#3), `zones_target` (#7), and `hrv` (#78) messages into an immutable `RawFitActivity`.

---

### 4.2 4-Stage Signal Hygiene Pipeline (`lib/domain/services/signal_cleaner.dart`)
Implements Domain Guidelines §1.3 without mutating the original `RawFitActivity`:
1. **Stage 1 (Sentinel & Physiological Bounds Masking + $\le 3\text{s}$ Micro-Gap Interpolation)**:
   - Enforces bounds per field: $v \in [0.0, 12.0]\text{ m/s}$, $\text{HR} \in [35, 230]\text{ bpm}$, $\text{SPM} \in [110, 240]\text{ spm}$, $t_c \in [120, 450]\text{ ms}$, $B_L \in [40.0\%, 60.0\%]$, $\Delta y \in [30, 180]\text{ mm}$, $L_{\text{step}} \in [400, 2500]\text{ mm}$, $P \in [0, 1000]\text{ W}$.
   - Out-of-bounds values on individual fields are nulled out for that field without discarding valid sibling fields on the same timestamp.
   - Single-field dropouts of $\le 3$ consecutive seconds surrounded by valid running samples are linearly interpolated; gaps $> 3\text{s}$ remain `null`.
2. **Stage 2 (Active Running Gate & 3s Pause Boundary Trimming)**:
   - `isRunningActive = (v >= 1.80) && (spm >= 135.0) && (activityType != 6)`.
   - Any sample within $\pm 3\text{ seconds}$ of a stop/pause event ($v < 0.5\text{ m/s}$ or timestamp gap $> 3\text{s}$) has `isRunningActive` set to `false` so deceleration/acceleration transients never pollute biomechanical means or regressions.
3. **Stage 3 (Smoothed Terrain Grade $g_i$)**:
   - Uses a centered window ($t - 5\text{s}$ to $t + 5\text{s}$, expanding until $\Delta d \ge 30.0\text{ m}$ if needed, with denominator $\max(\Delta d, 15.0\text{ m})$) over `enhanced_altitude` and `distance`, clamped to $[-30.0\%, +30.0\%]$.
4. **Stage 4 (Dual Time-Series & 10-Min Warm-Up Gate)**:
   - Computes 15s centered rolling averages for primary kinematic streams and 30s rolling averages for derived ratio streams ($\text{EF}_{\text{GAP}}, \text{EF}_{\text{Power}}, RE_{\text{GAP}}, k_{\text{leg}}, v_{\text{GAP},30\text{s}}$).
   - Marks `isSteadyCardioValid = isRunningActive && (elapsedActiveSec >= warmupCutoffSec)` where `warmupCutoffSec = totalActiveDurationSec >= 2400 ? 600.0 : 0.15 * totalActiveDurationSec`.

---

### 4.3 Multi-Profile Engine & Default Calibration (`lib/domain/models/runner_profile.dart`)
1. **Default Reference Profile (Pre-Seeded on First Launch)**:
   - `id`: `'default-epix2pro-hrm200-rdpod'`
   - `name`: `'Default Runner (Epix 2 Pro + HRM-200 + RD Pod)'`
   - `weightKg`: `91.0`
   - `heightCm`: `172.0` (`heightM = 1.72`)
   - `explicitLegLengthCm`: `80.0` (`effectiveLegLengthM = 0.80`; if `explicitLegLengthCm == null`, falls back to `0.530 * heightM`)
   - `restingHr`: `40`, `maxHr`: `180`, `lthr`: `165`, `thresholdPaceSecPerKm`: `275.0` (`4:35 /km`, $v_{\text{LT}} \approx 3.636\text{ m/s}$)
   - `watchModel`: `'Garmin Epix 2 Pro'`
   - `hrSensorModel`: `'Garmin HRM-200 Chest Strap'`
   - `dynamicsSensorModel`: `'Garmin Running Dynamics Pod'`
   - `sensorTier`: `SensorPlacementTier.tier1PelvicCoM`
2. **Hardware Auto-Discovery (`device_info` #23)**:
   - Parses all `device_info` records to list active sensors (Watch head unit, ANT+/BLE HR strap, Running Dynamics Pod / Footpod), firmware versions, and battery status, and determines whether external CoM Running Dynamics and ECG HR are present in the `.fit` file.
3. **Instant Reactive Recalculation**:
   - `AppController.selectProfile(profileId)` or `AppController.saveProfile(updatedProfile)` immediately invokes `ActivityAnalyzer.analyze(rawActivity, activeProfile)` and notifies listeners, updating every KPI card, coaching prescription, split table cell, and chart in real time.

---

### 4.4 High-Performance Custom Chart Architecture (`lib/ui/charts/`)
All 7 charts specified in the PRD and Domain Guidelines are implemented using modular Flutter `CustomPainter` canvases wrapped in `RepaintBoundary` and `MouseRegion` / `GestureDetector` for smooth 60 FPS interactivity on Flutter Web:
- **Chart 1 (`SynchronizedExplorerChart`)**: Supports X-axis toggle (`Distance km` vs `Active Time min`), stream toggle (`15s/30s Smoothed` vs `1 Hz Raw`), shaded terrain elevation & grade backdrop, multi-track selector (up to 3 simultaneous synchronized sub-panels with Optimal/Monitor/Action Needed background bands), and a shared vertical crosshair with live multi-metric readout header.
- **Chart 2 (`StiffnessScatterChart`)**: Plots active sample points colored by Pace/GAP, inverted GCT X-axis ($t_c\text{ ms}$, shorter/faster to the right) vs $k_{\text{leg}}$ / $\tilde{k}_{\text{leg}}$, overlays **Early Run ($T_1$) vs Late Run ($T_3$) centroids** connected by a bold **Fatigue Drift Vector Arrow**, and provides a mode selector pill bar (`GCT vs Leg Stiffness`, `Cadence vs GCT`, `Pace vs Vertical Ratio`, `Grade vs Leg Stiffness`).
- **Chart 3 (`GaitDutyRibbonChart`)**: Stacked horizontal/vertical bar breakdown of Stance ($t_c\text{ ms}$) vs Flight ($t_f\text{ ms}$) across 1 km splits alongside continuous $DF_{\text{step}}\%$ and Overstriding Risk ($\text{ORI}$) curves.
- **Chart 4 (`GctAsymmetryChart`)**: Top symmetrical diverging gauge centered at $50.0\% / 50.0\%$ showing $B_L\% / B_R\%$ and $\Delta t_{c,LR}\text{ ms}$; bottom 1 km split diverging bar chart highlighting static pod offset vs progressive fatigue drift ($\Delta B_{L,\text{fatigue}}$).
- **Chart 5 (`AerobicDecouplingChart`)**: Post-warmup rolling $\text{EF}_{\text{GAP}}$ ($\text{m/beat}$) and $\text{EF}_{\text{Power}}$ ($\text{W/bpm}$) traces, shaded Half 1 ($H_1$) and Half 2 ($H_2$) horizontal mean lines, ordinary least squares (OLS) linear drift trendline, and $Pa:Hr\%$ / $Pw:Hr\%$ callout badges.
- **Chart 6 (`PaceBucketProfileChart`)**: Groups active samples into $0\text{:}15\text{/km}$ pace buckets and plots actual mean Cadence, GCT, Step Length, Vertical Oscillation, and Leg Stiffness against theoretical speed-adjusted curves ($\text{SPM}_{\text{ref}}(v) = 152 + 6.5v$ and $t_{c,\text{ref}}(v) = 325 - 24v$).
- **Chart 7a (`FatigueDriftRadarChart`)**: 6-axis hexagonal radar polygon comparing normalized $T_1$ ($10\%\text{–}35\%$ iso-pace) vs $T_3$ ($70\%\text{–}95\%$ iso-pace) across *Leg Stiffness ($k_{\text{leg}}$), Flight Time ($t_f$), GCT Efficiency ($1/t_c$), Vertical Economy ($1/\text{VR}$), L/R Symmetry, and Aerobic Efficiency ($\text{EF}$)*, paired with component delta pills ($\Delta k_{\text{leg}}\%, \Delta t_c\%, \Delta \text{VR}\%, \Delta |AI_{\text{GCT}}|, \text{BFDI}$).
- **Chart 7b (`SplitsHeatmapTable`)**: Interactive toggle between **Auto 1 km Splits** and **Recorded `.fit` Laps** displaying all 18 columns with speed-contextualized color-tinted cells.

---

### 4.5 Docker Infrastructure & Pre-Demo Validation Artifacts (`docs/04-reviews/screenshots/`)
1. **Zero Host Pollution Rule**:
   - All commands run via Docker (`Dockerfile` + `scripts/*.sh`).
   - Mounts workspace volume `/app` and caches pub packages in a named Docker volume so subsequent test/analyze runs execute in seconds.
2. **Automated Diagnostic Report (`diagnostic-report.json` & `diagnostic-report.md`)**:
   - Generated by `test/reports/diagnostic_report_generator_test.dart` (invoked by `scripts/generate-reports.sh`).
   - Runs `ActivityIngestor` + `ActivityAnalyzer` on `test/fixtures/24915433799.zip` using the Default Reference Runner Profile ($m = 91\text{ kg}, H = 172\text{ cm}, L_0 = 80\text{ cm}$) and writes complete, human- and machine-auditable reports to `docs/04-reviews/screenshots/diagnostic-report.json` and `docs/04-reviews/screenshots/diagnostic-report.md`.
3. **Automated Visual Screenshots (`docs/04-reviews/screenshots/*.png`)**:
   - Generated inside Docker by `test/goldens/dashboard_screenshots_test.dart` (configured with bundled Roboto/Inter test font loader so text labels, numbers, and axes render crisply in PNG outputs):
     - `01-full-dashboard-overview.png`
     - `02-tier1-executive-and-coach.png`
     - `03-tier2-timeseries-explorer.png`
     - `04-tier3-stiffness-and-gait-charts.png`
     - `05-tier3-asymmetry-decoupling-fatigue.png`
     - `06-tier4-splits-heatmap-table.png`
     - `07-profile-manager-modal.png`


---

## 5. Sprint 2 (v1.1 Evolution) — Architecture & Technical Specifications

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-10` (Bilingual `en`/`it` Localization), `US-11` (`SessionRunType` Auto-Detector & Dynamic Profile+Run-Type Target Engine), `US-12` (Tier 4 18-Column Scientific Tooltips), `US-13` (Non-Blocking Trackpad Scroll Over Tooltips), `US-14` (Reactive UI Auto-Refresh on File Upload & Profile CRUD).

### 5.1 Bilingual Localization Architecture (`en` / `it`) (`US-10`)

To keep dependencies zero-bloat (KISS/YAGNI) while guaranteeing 100% reactive bilingual switching across all UI widgets, charts, tooltips, and coaching rules (Strategic Foresight), localization is implemented in pure Dart/Flutter without external codegen:

1. **Core Models & Dictionary (`lib/domain/models/app_locale.dart` & `lib/l10n/app_strings.dart`)**:
   - `enum AppLocale { en, it }` placed in `lib/domain/models/app_locale.dart` (Pure Dart — zero Flutter UI imports) so both `lib/domain/services/` (`VirtualCoach`, `ThresholdEvaluator`, `SplitTooltipBuilder`, `DiagnosticExporter`) and `lib/ui/` can format localized scientific strings and coaching prescriptions deterministically.
   - `AppStrings` (`lib/l10n/app_strings.dart`): Strongly-typed, exhaustive bilingual dictionary providing instant synchronous lookups (`AppStrings.of(AppLocale locale)`) for:
     - Top Control Bar, Language Switcher (`EN` | `IT`), Session Run-Type Selector labels & badges (`Auto-Detected` / `Rilevato Automaticamente`, `Manual Override` / `Selezionato Manualmente`, `Reset to Auto` / `Ripristina Auto`).
     - Activity Banner labels, Sensor Hardware Badges, and Confidence Tier descriptions.
     - Tier 1 Health Score Panel, 4 Pillar names (`Spring-Mass Elasticity` / `Elasticità Massa-Molla`, etc.), Status Badges (`Optimal` / `Ottimale`, `Monitor` / `Monitorare`, `Action Needed` / `Intervento Richiesto`), all 16 KPI Card titles, formulas, subtitles, and explanations.
     - Tier 1 Virtual Running Coach: Biomechanical Strengths and all 5 Rules (Layer 1 Diagnosis, Layer 2 In-Run Mental Cues, Layer 3 Corrective Drills) in both English (§4.2) and Italian (§5.7.C).
     - Tier 2 & Tier 3: All 7 Chart titles, subtitles, axis labels, mode toggles, in-canvas legends, and crosshair readouts (§5.7.B).
     - Tier 4 (`Chart 7B`): All 18 column headers and 3-section scientific tooltip templates (§5.6).
     - Profile Manager Modal: All form labels, hints, buttons, and validation messages.
2. **Startup Locale Resolution & Persistence (`AppController` + `StorageAdapter`)**:
   - Persistence key in `localStorage`: `'run_analyzer.preferred_locale_v1'` (`'en'` or `'it'`).
   - Startup resolution order in `AppController.initialize()`:
     1. Read `await storage.getString('run_analyzer.preferred_locale_v1')`. If `'it'` or `'en'`, activate it.
     2. Otherwise, inspect `PlatformDispatcher.instance.locale.languageCode.toLowerCase()` (injected cleanly via an optional `systemLanguageCode` parameter for deterministic unit/widget testing). If it starts with `'it'`, select `AppLocale.it`; otherwise default to `AppLocale.en`.
   - `AppController.setLocale(AppLocale locale)` updates `_locale`, persists `'en'`/`'it'` to `'run_analyzer.preferred_locale_v1'`, re-runs `reanalyze()` so domain-generated coaching prescriptions/strengths reflect the active language, increments `analysisRevision`, and calls `notifyListeners()`.

---

### 5.2 `SessionRunType` Taxonomy, Auto-Detection & Dynamic Target Engine (`US-11`)

All mathematical models from Domain Guidelines §5.1–§5.5 are implemented in `lib/domain/` (100% Pure Dart):

1. **`SessionRunType` Enum (`lib/domain/models/session_run_type.dart`)**:
   - Values: `recovery`, `easyAerobic`, `longRun`, `marathonSteady`, `tempoThreshold`, `intervalSpeed`.
   - Exposes localized labels (`label(AppLocale)`), short codes, physiological domain descriptions, and the exact **Master Run-Type Scaling Coefficient Matrix (`RunTypeCoefficients`)** from Domain Guidelines §5.2.1:
     - `ifMin`, `ifMax`, `ifMid`, `deltaIfWarn`
     - `hrMinFactor`, `hrMaxFactor`, `deltaHrWarn`
     - `powerMinFactor`, `powerMaxFactor`
     - `cadenceShiftSpm` ($\Delta\text{SPM}_{RT}$)
     - `gctAllowanceMs` ($\Delta t_{c,RT}$)
     - `dfOptMax`, `dfWarnMax`
     - `flightOptMinMs`, `flightWarnMinMs`
     - `normKLegOptMin`, `normKLegOptMax`, `normKLegWarnMin`
     - `normKVertOptMin`, `normKVertOptMax`
     - `vrOptMax`, `vrWarnMax`
     - `decouplingOptMax`, `decouplingWarnMax`
     - `bfdiOptMax`, `bfdiWarnMax`

2. **Deterministic Auto-Detection Service (`lib/domain/services/run_type_detector.dart`)**:
   - `SessionRunType detectDefaultRunType(RawFitActivity raw, List<SamplePoint> activeSamples, List<SplitSummary> laps, RunnerProfile profile)` implements the exact 2-step feature vector & 6-rule ordered decision tree from Domain Guidelines §5.1.2:
     - Computes $T_{\min}$, $D_{\text{km}}$, $\overline{v}_{\text{GAP}}$, $v_{\text{NGP}}$, $IF_{\text{GAP}} = \overline{v}_{\text{GAP}} / v_{\text{LT}}$, $VI = v_{\text{NGP}} / \overline{v}_{\text{GAP}}$, $R_{\text{HR}} = \overline{\text{HR}} / \text{LTHR}$, 30s rolling speed $CV_v = \sigma(v_{30\text{s}}) / \mu(v_{30\text{s}})$, 95th-percentile speed ratio $IF_{p95} = v_{p95} / v_{\text{LT}}$, and bimodal work/rest lap count.
     - Evaluates top-to-bottom: `intervalSpeed` $\rightarrow$ `longRun` $\rightarrow$ `tempoThreshold` $\rightarrow$ `marathonSteady` $\rightarrow$ `recovery` $\rightarrow$ `easyAerobic`.
     - Deterministically classifies `test/fixtures/24915433799.zip` with the Default Reference Profile ($v_{\text{LT}} = 3.6364\text{ m/s}$, $\text{LTHR} = 165\text{ bpm}$) as `SessionRunType.longRun` ($D_{\text{km}} = 28.90 \ge 16.0$, $T_{\min} = 150.2 \ge 75.0$, $IF_{\text{GAP}} = 0.873 < 0.96$).
   - **Auto vs. Manual Override State in `AppController`**:
     - `SessionRunType _activeRunType` + `SessionRunType _autoDetectedRunType` + `bool _isRunTypeManualOverride = false`.
     - Loading a new activity resets `_isRunTypeManualOverride = false` and uses `_autoDetectedRunType`.
     - Editing/switching a profile while `_isRunTypeManualOverride == false` re-evaluates `detectDefaultRunType` against the new profile's $v_{\text{LT}}$ and $\text{LTHR}$.
     - User can manually select any `SessionRunType` (`setManualRunType(SessionRunType)`) or click `resetRunTypeToAuto()`.

3. **Dynamic Profile + Run-Type Target Engine (`lib/domain/services/threshold_evaluator.dart` & `lib/domain/models/dynamic_target_band.dart`)**:
   - Upgrades `ThresholdEvaluator` and `BiomechanicsEngine` to accept `(RunnerProfile profile, SessionRunType runType, {required bool isStrydPower})` and compute all equations in Domain Guidelines §5.3–§5.5:
     - **Anthropometric Scaling Factors**: $\alpha_{L_0} = \sqrt{0.85 / L_0}$ and $\beta_{L_0} = \sqrt{L_0 / 0.85}$ (for Default Profile $L_0 = 0.80\text{ m}$: $\alpha_{L_0} = 1.0308$, $\beta_{L_0} = 0.9701$).
     - **Target Pace & GAP Band (§5.3.1)**: $v_{\text{opt}} \in [IF_{\min} v_{\text{LT}}, IF_{\max} v_{\text{LT}}]$, $\text{Pace}_{\text{opt}} \in [\text{Pace}_{\text{LT}} / IF_{\max}, \text{Pace}_{\text{LT}} / IF_{\min}]$.
     - **Target HR Band (§5.3.2)**: $\text{HR}_{\text{opt}} \in [\text{round}(h_{\min}\text{LTHR}), \min(\text{HR}_{\max}, \text{round}(h_{\max}\text{LTHR}))]$.
     - **Sensor-Aware Power & $RE_{\text{GAP}}$ / $C_{\text{mech}}$ (§5.3.3)**:
       - $P_{\text{LT}} = \text{rFTPw} ?? (c_{\text{sensor}} \cdot m \cdot v_{\text{LT}})$ where $c_{\text{sensor}} = 1.32\text{ J/kg/m}$ for Garmin Native Power ($P_{\text{LT}} = 436.8\text{ W}$ for Default Profile) and $1.04\text{ J/kg/m}$ for Stryd.
       - Garmin Native Power $RE_{\text{GAP}}$ thresholds: `Optimal` $\ge 0.73\text{ kg/N}$ ($\ge 0.74$ for `marathonSteady`, $\ge 0.75$ for `tempoThreshold`/`intervalSpeed`), `Monitor` $0.67\text{–}0.73\text{ kg/N}$, `Action Needed` $< 0.67\text{ kg/N}$.
     - **Anthropometric & Run-Type Scaled Cadence & Step Length (§5.3.4)**:
       - $\text{SPM}_{\text{ref}}(v, L_0, RT) = (152.0 + 6.5 v)\sqrt{0.85 / L_0} + \Delta\text{SPM}_{RT}$.
       - `Optimal`: $[\text{SPM}_{\text{ref}} - 5.0, \text{SPM}_{\text{ref}} + 12.0]$; `Monitor`: $[\text{SPM}_{\text{ref}} - 11.0, \text{SPM}_{\text{ref}} - 5.0) \cup (\text{SPM}_{\text{ref}} + 12.0, \text{SPM}_{\text{ref}} + 18.0]$.
       - $L_{\text{step,ref}}(v, L_0, RT) = 60 v / \text{SPM}_{\text{ref}}(v, L_0, RT)$; `Optimal`: $[0.92 L_{\text{step,ref}}, 1.05 L_{\text{step,ref}}]$.
     - **Ground Contact Time, Flight Time & Duty Factor (§5.3.5)**:
       - $t_{c,\text{ref}}(v, L_0) = (325.0 - 24.0 v)\sqrt{L_0 / 0.85}$.
       - `Optimal`: $t_c \le t_{c,\text{ref}} + \Delta t_{c,RT}$; `Monitor`: $(t_{c,\text{ref}} + \Delta t_{c,RT}, t_{c,\text{ref}} + \Delta t_{c,RT} + 18.0\text{ ms}]$.
     - **Mass & Run-Type Scaled Stiffness ($k_{\text{leg}}, k_{\text{vert}}$) & $F_{\max}$ (§5.3.6)**:
       - $k_{\text{leg,opt}} \in [m \cdot \tilde{k}_{\min}(RT), m \cdot \tilde{k}_{\max}(RT)]$, $k_{\text{leg,warn,min}} = m \cdot \tilde{k}_{\text{warn,min}}(RT)$.
     - **Leg-Length Scaled Vertical Oscillation ($\Delta y$), Vertical Ratio ($\text{VR}\%$) & Calibrated $\text{ORI}$ (§5.3.7)**:
       - $\Delta y_{\text{opt,max}} = 9.2 (L_0 / 0.85)\text{ cm}$, $\Delta y_{\text{warn,max}} = 10.8 (L_0 / 0.85)\text{ cm}$.
       - Calibrated $\text{ORI}$ uses $Z_{\text{cad}} = \max(0, (\text{SPM}_{\text{ref}}(v, L_0, RT) - \text{SPM}) / 15.0)$, $Z_{\text{step}} = \max(0, ((L_{\text{step}}/L_0) - (0.58 + 0.22 v)) / 0.30)$, and $Z_{\text{df}} = \max(0, (DF_{\text{step}} - (DF_{\text{opt,max}}(RT) + 6.0 - 2.0 v)) / 10.0)$ (producing $\text{ORI} \approx 12.4$ `Optimal` on `24915433799.zip` under `longRun`).
     - **Hilly-Course Durability Weighting & Dynamic 4-Pillar Health Scores (§5.3.8 & §5.4)**:
       - Implements continuous piece-wise linear sub-score interpolation $S(M_j; \mathcal{P}, RT) \in [20, 100]$ (`Optimal` $\rightarrow [80, 100]$, `Monitor` $\rightarrow [55, 79]$, `Action Needed` $\rightarrow [20, 54]$) and exact Pillar weights ($S_{\text{spring}}, S_{\text{economy}}, S_{\text{symmetry}}, S_{\text{durability}}, S_{\text{overall}}$) from §5.4.
       - In `VirtualCoach.evaluateRules`, Rule 1–5 triggers use the dynamic `(profile, runType)` thresholds (and on hilly courses with elevation gain $\ge 8\text{ m/km}$, Rule 5 evaluates $Pa:Hr\%$ against $Dec_{\text{opt,max}}(RT)$ as primary indicator so `24915433799.zip` at $Pa:Hr = 4.20\% \le 5.0\%$ is recognized as `Optimal` for `longRun`).

---

### 5.3 Tier 4 (`Chart 7B`) 18-Column Header Scientific Tooltips (`US-12`)

1. **Specification Builder (`lib/domain/services/split_tooltip_builder.dart`)**:
   - Pure-Dart service generating an immutable list of 18 `SplitColumnTooltipSpec` objects (`columnIndex`, `shortHeaderLabel`, `fullTitle`, `whatItIs`, `runningImpact`, `dynamicTarget`) in the active `AppLocale` (`en` or `it`).
   - Populates all template placeholders from Domain Guidelines §5.6 (`{N}`, `{RunTypeLabel}`, `{T1_end}`, `{T3_start}`, `{TotalDistanceKm}`, `{ProfileName}`, `{PaceLT}`, `{PaceOptFast}`, `{PaceOptSlow}`, `{IF_min_pct}`, `{IF_max_pct}`, `{HR_min_pct}`, `{HR_max_pct}`, `{LTHR}`, `{HROptMin}`, `{HROptMax}`, `{MassKg}`, `{PowerOptMin}`, `{PowerOptMax}`, `{WkgOptMin}`, `{WkgOptMax}`, `{SensorPowerType}`, `{REOptMin}`, `{REWarnMin}`, `{L0_cm}`, `{SplitPace}`, `{CadOptMin}`, `{CadOptMax}`, `{CadRef}`, `{StepOptMin}`, `{StepOptMax}`, `{StepRef}`, `{GCTOptMax}`, `{GCTWarnMax}`, `{FlightOptMin}`, `{FlightWarnMin}`, `{DFOptMax}`, `{DFWarnMax}`, `{VOOptMax}`, `{VOWarnMax}`, `{VROptMax}`, `{VRWarnMax}`, `{KlegOptMin}`, `{KlegOptMax}`, `{NormKlegMin}`, `{NormKlegMax}`) using the live `AnalyzedActivity`, `RunnerProfile`, and `SessionRunType`.
2. **All 18 Table Cells Color-Tinted by Dynamic Thresholds**:
   - Upgrades `SplitsHeatmapTable` so all speed/intensity-evaluatable columns (`Pace`, `GAP`, `HR`, `Power`, `RE_GAP`, `Cadence`, `Step Length`, `GCT`, `Flight Time`, `Duty Factor`, `Vert. Osc.`, `Vert. Ratio`, `L/R Bal`, `k_leg`, `ORI`) are dynamically evaluated per split speed $v_{\text{split}}$ (or $v_{\text{GAP,split}}$) against $(\mathcal{P}, RT)$.

---

### 5.4 Non-Blocking Tooltip Overlay & Trackpad Scroll Fix (`US-13`)

1. **Replacement of Blocking Material `Tooltip` (`lib/ui/common/metric_tooltip.dart`)**:
   - Replaces Flutter's `Tooltip` widget with `MetricTooltip` / `ScientificHeaderTooltip` backed by `CompositedTransformTarget` + `OverlayPortal` + `CompositedTransformFollower`.
   - **Strict Pointer Transparency**: The floating popover card inside the `OverlayPortal.overlayChildBuilder` is wrapped in `IgnorePointer(ignoring: true)`. Because the overlay ignores all pointer hit-tests, two-finger trackpad scroll (`PointerScrollEvent`) and mouse-wheel signals pass straight through to the underlying `SingleChildScrollView` in `DashboardScreen`.
   - **Zero Gesture Arena Contention**: The trigger widget uses a pure `MouseRegion` (`onEnter` / `onExit`) plus an optional tap toggle on the `ⓘ` icon without registering any vertical drag recognizer.
   - **Viewport Edge Clamping**: Automatically flips above/below or shifts horizontally so 3-section scientific tooltips on rightmost columns (`k_leg`, `ORI`) never clip off-screen.

---

### 5.5 Deterministic Reactive UI Auto-Refresh Fix (`US-14`)

1. **Monotonic `analysisRevision` Counter in `AppController`**:
   - Adds `int _analysisRevision = 0; int get analysisRevision => _analysisRevision;` to `AppController`.
   - Incremented on every `ingestAndAnalyzeBytes`, `reanalyze`, `selectProfile`, `saveProfile`, `createProfile`, `duplicateProfile`, `deleteProfile`, `importProfileFromFit`, `setManualRunType`, `resetRunTypeToAuto`, and `setLocale`.
2. **Chart `CustomPainter.shouldRepaint` & Widget Keying**:
   - `DashboardScreen` keys the analytical content subtree with `ValueKey('dashboard-rev-${controller.analysisRevision}-${controller.locale.name}')`.
   - Every `CustomPainter` (`_ExplorerChartPainter`, `_ScatterPainter`, `_GaitDutyPainter`, `_SplitAsymmetryPainter`, `_DecouplingPainter`, `_PaceBucketPainter`, `_RadarPainter`) explicitly compares `oldDelegate.activity != activity` (and `oldDelegate.locale != locale` / `oldDelegate.activeSamples != activeSamples`) in `shouldRepaint`.
3. **`ProfileManagerModal` Reactive Refactor (`lib/ui/header/profile_manager_modal.dart`)**:
   - Wraps the modal body in `ListenableBuilder(listenable: widget.controller, ...)` so profile list changes reflect immediately.
   - Reuses and updates existing `TextEditingController.text` values via a safe `_syncControllersFromProfile(RunnerProfile p)` helper instead of leaking un-disposed controllers on every selection change.
   - Normalizes comma decimal separators (`_weightCtrl.text.replaceAll(',', '.')`) and supports both `mm:ss` (`4:35`) and seconds (`275`) in the Threshold Pace input field so user edits never silently fail `double.tryParse`.
   - Clicking **Save & Apply Live** updates and selects the profile atomically in a single `saveAndActivateProfile(updated)` call on `AppController`, triggers `reanalyze()`, increments `analysisRevision`, and immediately repaints all 4 dashboard tiers behind and upon closing the dialog.
4. **Hardened Web File Picker (`lib/platform/file_picker_adapter_web.dart`)**:
   - Handles `Uint8List`, `ByteBuffer`, `List<int>`, and JS `ArrayBuffer` results reliably, defers `uploadInput.remove()` until after the `Completer` resolves, and ensures `AppController.pickAndLoadFile()` always triggers `ingestAndAnalyzeBytes` $\rightarrow$ `detectDefaultRunType` $\rightarrow$ `analysisRevision++` $\rightarrow$ `notifyListeners()`.


---

## 6. Sprint 3 (`v1.2 Evolution`) Architecture — 3-Zone Threshold Transparency, Chart Reading Guides & UX Polish (`US-15` – `US-19`)

### 6.1 Unified 3-Zone (`Optimal` / `Monitor` / `Action Needed`) + Calibration Drivers Tooltip Architecture (`US-15`, `US-16`)

1. **Newly Formalized 3-Zone Evaluators in `ThresholdEvaluator` (`lib/domain/services/threshold_evaluator.dart`)**:
   - **Peak Vertical Ground Reaction Force ($F_{\max}$ in $\text{N}$ and $\text{BW}$, Domain Guidelines §6.1.1)**:
     - $\text{BW}_{\text{opt,min}} = 1.75$, $\text{BW}_{\text{opt,max}}(RT) = 2.45 + 0.10 \cdot IF_{\text{mid}}(RT)$.
     - $\text{BW}_{\text{warn,min}} = 1.55$, $\text{BW}_{\text{warn,max}}(RT) = \text{BW}_{\text{opt,max}}(RT) + 0.22$.
     - Force in Newtons scales via $F_{\max,\text{zone}} = m \cdot 9.80665 \cdot \text{BW}_{\text{zone}}$.
     - Adds `DynamicTargetBand getPeakForceBwBand(SessionRunType runType)`, `DynamicTargetBand getPeakForceNBand(RunnerProfile profile, SessionRunType runType)`, and `MetricStatusZone evaluatePeakForceBw(double bw, SessionRunType runType)`.
   - **Stance Elastic Fraction ($\text{SEF}\%$, Domain Guidelines §6.1.1)**:
     - $\text{SEF}_{\text{opt,min}}(RT) = 84.0 - 6.0 \cdot \max(0.0, IF_{\text{mid}}(RT) - 0.80)$, $\text{SEF}_{\text{opt,max}} = 95.5\%$.
     - $\text{SEF}_{\text{warn,min}}(RT) = \text{SEF}_{\text{opt,min}}(RT) - 6.0\%$, $\text{SEF}_{\text{warn,max}} = 97.5\%$.
     - Adds `DynamicTargetBand getSefBand(SessionRunType runType)` and `MetricStatusZone evaluateStanceElasticFraction(double sefPct, SessionRunType runType)`.

2. **Rich 3-Zone Tooltip Specification Model (`lib/domain/services/kpi_tooltip_builder.dart` & `SplitColumnTooltipSpec`)**:
   - Introduces an immutable pure-Dart `MetricTooltipSpec` (used by all **5 Health Score / Pillar gauges** in `HealthScorePanel` and all **16 KPI cards** in `KpiCardsGrid`) and upgrades `SplitColumnTooltipSpec` (used by all **18 columns** in `SplitsHeatmapTable`):
     - `String title` (and `shortHeaderLabel` for table columns)
     - `String? formula`
     - `String whatItIs` (`1. WHAT IT IS` / `1. COS'È`)
     - `String runningImpact` (`2. RUNNING IMPACT` / `2. IMPATTO SULLA CORSA`)
     - `String optimalRange` (🟢 `Optimal` / `Ottimale` exact dynamic range)
     - `String monitorRange` (🟡 `Monitor` / `Monitorare` exact dynamic range)
     - `String actionNeededRange` (🔴 `Action Needed` / `Intervento Richiesto` exact dynamic range)
     - `String calibrationDrivers` (⚙️ `Determined by` / `Determinato da`: explicit profile & session parameters driving the calculation)
     - Retains a computed `String get dynamicTarget` getter combining `optimalRange`, `monitorRange`, `actionNeededRange`, and `calibrationDrivers` for backward compatibility with existing unit tests.

3. **Pure-Dart Tier 1 Tooltip Builder (`lib/domain/services/kpi_tooltip_builder.dart`)**:
   - `KpiTooltipBuilder` generates localized (`en`/`it`) `MetricTooltipSpec` instances for:
     - **Overall Biomechanical Health Score** + **4 Pillars** (`springMass`, `economy`, `symmetry`, `durability`) with their exact sub-metric weightings and `80–100` (`Optimal`), `65–79` (`Monitor`), `< 65` (`Action Needed`) bands (§6.1.2).
     - **All 16 Tier 1 KPI Cards** (`1.1 k_leg`, `1.2 k_vert`, `1.3 Peak vGRF`, `1.4 SEF`, `2.1 Cadence`, `2.2 GCT`, `2.3 Flight Time`, `2.4 Step Duty Factor`, `3.1 Step Length`, `3.2 Vertical Ratio`, `3.3 ORI`, `3.4 RE_GAP`, `4.1 GCT Balance`, `4.2 Aerobic Decoupling`, `4.3 BFDI`, `4.4 Fatigue Asymmetry Shift`) matching the exact equations and worked numbers in Domain Guidelines §6.1.2.

---

### 6.2 `UnconstrainedBox` + Viewport-Clamped 340px Tooltip Layout Fix (`US-16`)

1. **Root-Cause Elimination in `MetricTooltip` & `ScientificHeaderTooltip` (`lib/ui/common/metric_tooltip.dart`)**:
   - Inside `OverlayPortal.overlayChildBuilder`, `CompositedTransformFollower` passes the target widget's layout size (`leaderSize`) as tight/bounded constraints to its child. When the target is a narrow `DataColumn` header (`40–60px`), any child `Container(width: 320)` is squashed to `40–60px`.
   - **Mandatory Layout Structure**:
     ```dart
     CompositedTransformFollower(
       link: _layerLink,
       showWhenUnlinked: false,
       targetAnchor: targetAnchor,
       followerAnchor: followerAnchor,
       offset: clampedOffset,
       child: IgnorePointer(
         ignoring: true,
         child: UnconstrainedBox(
           alignment: Alignment.topLeft,
           child: SizedBox(
             width: 340,
             child: ScientificTooltipCard(...),
           ),
         ),
       ),
     )
     ```
   - Because `UnconstrainedBox` strips the narrow `leaderSize` constraint from `CompositedTransformFollower` and `SizedBox(width: 340)` supplies an exact `340px` tight width to `ScientificTooltipCard`, every `Text(..., softWrap: true)` inside the tooltip wraps cleanly across multiple lines with zero horizontal compression or clipping.
2. **Dynamic Viewport Edge Clamping**:
   - Before showing/building the follower, inspect the trigger's `RenderBox` global position (`box.localToGlobal(Offset.zero)`) and `MediaQuery.sizeOf(context)`:
     - Compute horizontal shift `dx` so `globalX + dx` stays within `[12.0, viewportWidth - 352.0]`.
     - Compute vertical anchor (`above` vs `below`) so tooltips near the bottom of the viewport flip upward automatically if needed.

---

### 6.3 Educational "How to Read This Chart" System (`US-17`)

1. **Domain Model & Builder (`lib/domain/services/chart_reading_guide_builder.dart`)**:
   - Pure-Dart `ChartReadingGuideSpec` model containing:
     - `String chartId` (`tier1_health`, `tier1_coach`, `chart1_explorer`, `chart2_stiffness`, `chart3_gait_duty`, `chart4_asymmetry`, `chart5_decoupling`, `chart6_pace_buckets`, `chart7a_radar`, `chart7b_splits_table`)
     - `String tierBadge` (e.g., `'TIER 1 • PANEL 1A'`, `'TIER 2 • CHART 1'`, `'TIER 3 • CHART 2'`, `'TIER 4 • CHART 7B'`)
     - `String title`
     - `String whatItShows` (`1. WHAT IT SHOWS` / `1. COSA RIPORTA`)
     - `String howToReadIt` (`2. HOW TO READ IT` / `2. COME LEGGERLO`)
     - `String targetAndInterpretation` (`3. TARGET & INTERPRETATION` / `3. VALORI TARGET E INTERPRETAZIONE`)
   - `ChartReadingGuideBuilder` interpolates the live `RunnerProfile` ($m, L_0, \text{LTHR}$) and `SessionRunType` thresholds (`{KlegOptMin}`, `{KlegOptMax}`, `{GCTOptMax}`, `{HROptMin}`, `{HROptMax}`, `{DFOptMax}`, `{FlightOptMin}`, `{DecOptMax}`, `{DecWarnMax}`, `{BFDIOptMax}`, `{BFDIWarnMax}`) into all 10 guides from Domain Guidelines §6.3 in both `en` and `it`.
2. **`ChartInfoTooltip` Integration in `SectionCard` (`lib/ui/common/section_card.dart`)**:
   - `SectionCard` accepts optional `String? tierBadge` and `ChartReadingGuideSpec? readingGuide`.
   - Renders a subtle interactive pill button (`ⓘ How to read` / `ⓘ Come leggere`) right next to the section title that triggers a `360px`-wide non-blocking (`IgnorePointer` + `UnconstrainedBox`) 3-section reading guide popover.

---

### 6.4 Uniform 4-Tier Visual Hierarchy (`US-18`) & Header Dropdown Sizing (`US-19`)

1. **Uniform `TierSectionHeader` Banners (`lib/ui/common/section_card.dart` & `lib/ui/dashboard_screen.dart`)**:
   - `DashboardScreen` renders 4 consistent `TierSectionHeader` dividers above each tier in `en` and `it`:
     - **`TIER 1`** — *Executive Summary, 16 KPIs & Virtual Running Coach* / *Sintesi Esecutiva, 16 KPI & Virtual Running Coach*
     - **`TIER 2`** — *Synchronized Multi-Stream Telemetry Explorer (Chart 1)* / *Esploratore Telemetria Sincronizzata Multi-Traccia (Grafico 1)*
     - **`TIER 3`** — *Biomechanical Correlations, Symmetry & Durability Suite (Charts 2–7A)* / *Correlazioni Biomeccaniche, Simmetria & Durabilità (Grafici 2–7A)*
     - **`TIER 4`** — *Granular Per-Kilometer & Per-Lap Biomechanical Matrix (Chart 7B)* / *Matrice Biomeccanica Granulare per Chilometro e Lap (Tabella 7B)*
   - Every `SectionCard` also displays its `tierBadge` pill (`TIER 1 • PANEL 1A`, `TIER 1 • PANEL 1B`, `TIER 2 • CHART 1`, `TIER 3 • CHART 2` ... `TIER 3 • CHART 7A`, `TIER 4 • CHART 7B`).
2. **Untruncated Dropdown Menus in `TopControlBar` (`lib/ui/header/top_control_bar.dart`, `US-19`)**:
   - Both `DropdownButton<SessionRunType>` and `DropdownButton<String>` (Runner Profile) remove `ConstrainedBox` and `TextOverflow.ellipsis` from `DropdownMenuItem` children so open popup items display their full labels without truncation, while using `selectedItemBuilder` with a clean `ConstrainedBox(maxWidth: 220)` for the closed header bar button.


---

## 7. Sprint 4 (`v1.3 Evolution`) Architecture — Activity Trimming, Auto Warm-Up/Cool-Down Detection & Strict Real-Lap Alignment (`US-20` – `US-24`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-20` (FIT Structured Workout Parsing & `TrimMode.autoExplicitFit`), `US-21` (Dual-Signal 30s-Binned Heuristic Estimator + Anti-Fatigue Guard & `TrimMode.suggestedHeuristic`), `US-22` (Collapsible `ActivityTrimPanel` with Free-Range Dual Sliders & Live GAP+HR Sparkline), `US-23` (Strict Real-Lap Alignment, Partial Lap Preservation & Re-Zeroed Coordinates), `US-24` (Adaptive Warm-Up Gate $G_{\text{eff}}$, `Work-Bout Pa:Hr`, Re-Anchored `T1`/`T3`, Structured `RunTypeDetector`, Dual `Samples ▾` Quick-Load & Dual-Fixture Evidence).

### 7.1 Pragmatic KISS/YAGNI vs. Strategic Foresight (Sprint 4)

| Architectural Decision | KISS / YAGNI (Keep Minimal Today) | Strategic Foresight (Targeted Seam Today) |
| :--- | :--- | :--- |
| **Pre-Computed Full-Run Cache (`PreparedRawActivity`)** | Run `SignalCleaner.cleanRecords` + `TrimDetectorService.detect` synchronously in pure Dart without isolate/worker overhead. | Decouple one-time full-run cleaning (`PreparedRawActivity`: `fullCleanedRecords`, `trimDetection`, `fullSparkline`) from repeatable trimmed slicing (`ActivityAnalyzer.analyzePrepared`). Prevents grade edge distortion at trim cuts and guarantees `< 15 ms` recompute on slider release, profile edit, or run-type change. |
| **Dual-Thumb Free-Range Slider** | Native Flutter `RangeSlider` (`divisions: null`) overlaid directly on a `RepaintBoundary`-wrapped `CustomPaint` GAP+HR sparkline + lap-phase ribbon. | Isolate 60 FPS drag preview (`_dragValues` + $O(\log N)$ binary-search time projection) inside `ActivityTrimPanel` state, committing full 4-tier analysis on `onChangeEnd` with zero lap snapping. |
| **Dual Sample Fixture Loader** | Bundled `SampleFixtureId` enum mapping to `pubspec.yaml` assets (`24915433799.zip` & `25271317917.zip`). | Clean `PopupMenuButton<SampleFixtureId>` seam in `TopControlBar` (`Samples ▾` / `Esempi ▾`) and Empty State, trivially extensible to future benchmark runs without cluttering the header. |

---

### 7.2 FIT Structured Workout Parser, Raw Model Extensions & Asset Bundling (`US-20`, `US-24`)

1. **Flutter Asset Registration (`pubspec.yaml`)**:
   - Register both built-in fixtures under `flutter: assets:`:
     ```yaml
     assets:
       - test/fixtures/24915433799.zip
       - test/fixtures/25271317917.zip
     ```
2. **Zero-Value Sentinel Integrity (`lib/data/fit/fit_field_scaling.dart`)**:
   - In FIT protocol, `message_index` (#254) and `wkt_step_index` (#71) use base type `uint16` (`132`, invalid sentinel `0xFFFF`), while `intensity`, `target_type`, `duration_type`, and `lap_trigger` use `enum` (`0`, invalid sentinel `0xFF`).
   - `FitFieldScaling.isInvalidSentinel` **must never** reject `0` for `uint16` (`132`) or `enum` (`0`) — `0` is valid (`step 0`, `lap 0`, `intensity = active`, `target_type = pace`, `lap_trigger = manual`). Only `uint8z` (`10`), `uint16z` (`139`), and `uint32z` (`140`) treat `0` as invalid.
3. **New & Extended Pure-Dart Raw Models (`lib/domain/models/raw_fit_activity.dart`)**:
   - `enum WorkoutTargetModality { pace, heartRate, power, cadence, open, mixed, none }` with static mapper from FIT `target_type` (`0 -> pace`, `1 -> heartRate`, `2 -> open`, `3 -> cadence`, `4 -> power`).
   - `enum LapPhase { warmup, active, rest, recovery, cooldown, interval, other, unknown }` with static mapper `LapPhase.fromFitIntensity(int? intensity)` (`0 -> active`, `1 -> rest`, `2 -> warmup`, `3 -> cooldown`, `4 -> recovery`, `5 -> interval`, `6 -> other`, `null -> unknown`).
   - `class RawWorkout`: `final String? name` (`wkt_name` #8), `final int? sport` (`sport` #4), `final int? numValidSteps` (`num_valid_steps` #6).
   - `class RawWorkoutStep`: `final int messageIndex` (#254, 0-based), `final String? stepName` (#0), `final int? durationType` (#1), `final int? durationValue` (#2), `final int? targetType` (#3), `final int? targetValue` (#4), `final int? customTargetValueLow` (#5), `final int? customTargetValueHigh` (#6), `final int? intensity` (#7), plus `LapPhase get phase`.
   - **Extended `RawLap`** (preserving 100% backward compatibility with Sprint 1–3 constructors):
     - `final int lapIndex;` — immutable 1-based display index: `(f[254] is int) ? (f[254] as int) + 1 : sequentialFallbackIndex`.
     - `final int? messageIndex;` — raw 0-based `f[254]`.
     - `final DateTime? startTime;` — **decoded from field `#2` (`start_time`)**, falling back to `endTime - totalElapsedTimeSec` if `#2` is absent (fixes Sprint 1–3 bug where `#253` end-timestamp was used as `startTime`).
     - `final DateTime? endTime;` — decoded from field `#253` (`timestamp`).
     - `final int? intensity;` (`f[23]`), `final int? lapTrigger;` (`f[24]`), `final int? wktStepIndex;` (`f[71]`).
   - **Extended `RawFitActivity`**:
     - Adds `final RawWorkout? workout;` (global msg `#26`) and `final List<RawWorkoutStep> workoutSteps;` (global msg `#27`).
     - Exposes `RawWorkoutStep? workoutStepByIndex(int? idx)` and `WorkoutTargetModality get workoutTargetModality` computed strictly across active steps (`intensity == 0`) per Domain Guidelines §7.1.2.
4. **Decoder Dispatch (`lib/data/fit/activity_ingestor.dart`)**:
   - Add `case 26:` (`_parseWorkout`) and `case 27:` (`_parseWorkoutStep`) to `ActivityIngestor.ingestBytes`.
   - Upgrade `_parseLap` to extract `#254`, `#2`, `#253`, `#23`, `#24`, `#71`.

---

### 7.3 Trim Domain Models & `TrimDetectorService` (`US-20`, `US-21`)

1. **Pure-Dart Trim Models (`lib/domain/models/activity_trim.dart`)**:
   - `enum TrimMode { untrimmed, autoExplicitFit, suggestedHeuristic, appliedHeuristic, manual }`
   - `enum TrimConfidence { high, medium, low }`
   - `enum TrimReason { none, explicitFitWorkout, coupledPaceAndHr, paceGuided, hrGuided, kinematicFallback }`
   - `class ResolvedRawLap`: immutable record-aligned lap span (`rawLap`, immutable `originalLapIndex`, `rawStartDistanceM`, `rawEndDistanceM`, `rawStartElapsedSec`, `rawEndElapsedSec`, `resolvedPhase`).
   - `class ActivityTrimRange`: canonical continuous distance trim window (`startDistanceM`, `endDistanceM`, `rawTotalDistanceM`) paired with exact record-projected elapsed & active time bounds (`startElapsedSec`, `endElapsedSec`, `rawTotalElapsedSec`, `startActiveSec`, `endActiveSec`, `rawTotalActiveSec`), getters (`trimmedDistanceM`, `trimmedElapsedSec`, `trimmedActiveSec`, `excludedStartDistanceM`, `excludedEndDistanceM`, `excludedEndElapsedSec`, `coreFraction`, `isTrimmed`), factory `ActivityTrimRange.full(...)`, and value equality.
   - `class TrimDetectionResult`: immutable detection snapshot (`recommendedInitialMode`, `explicitFitRange`, `heuristicRange`, `confidence`, `startReason`, `endReason`, `workoutName`, `workoutTargetModality`, `hasExplicitWarmup`, `hasExplicitCooldown`, `hasHeuristicWarmup`, `hasHeuristicCooldown`, `antiFatigueGuardTriggered`, `resolvedRawLaps`, getters `hasExplicitFitTrim` & `hasHeuristicSuggestion`).
   - `class FullRunSparklinePoint`: lightweight immutable point (`distanceM`, `elapsedSec`, `activeSec`, `gapSpeedMs`, `heartRateBpm`) downsampled to `<= 280` points for 60 FPS mini backdrop painting.
   - `class PreparedRawActivity`: one-time pre-computed ingestion bundle (`rawActivity`, `fullCleanedRecords`, `trimDetection`, `fullSparkline`, `fullRange`).

2. **Pure-Dart `TrimDetectorService` (`lib/domain/services/trim_detector_service.dart`)**:
   - **`resolveRawLapBoundaries(RawFitActivity raw, List<CleanedRecordData> fullCleaned)`**:
     - Maps each `RawLap` to monotonic cumulative distance bounds `[rawStartDistanceM, rawEndDistanceM]` and `[rawStartElapsedSec, rawEndElapsedSec]`: aligns `lap.startTime`/`lap.endTime` against cleaned record timestamps when present and valid (chaining adjacent laps monotonically `d_lapStart[k] = d_lapEnd[k-1]` clamped to `[0, D_raw_total]`), with clean fallback to cumulative `rawLap.totalDistanceM` for synthetic/timestamp-less laps.
     - Resolves `LapPhase`: `lap.intensity` (`2`=`warmup`, `3`=`cooldown`, `0`=`active`, `1`=`rest`, `4`=`recovery`) $\rightarrow$ fallback to `workoutStep[wktStepIndex].intensity` when `lap.intensity` is absent or `5`/`6` $\rightarrow$ `LapPhase.interval` for default auto-lap `intensity == 5` (never treated as warmup/cooldown).
   - **`projectRangeFromDistance({required List<CleanedRecordData> fullCleaned, required double startDistanceM, required double endDistanceM})`**:
     - Enforces $0 \le d_{\text{start}} < d_{\text{end}} \le D_{\text{raw,total}}$ and minimum core width $\min(200.0\text{ m}, D_{\text{raw,total}})$.
     - Uses $O(\log N)$ binary search + linear interpolation on `fullCleaned` to compute exact `startElapsedSec`, `endElapsedSec`, `startActiveSec`, and `endActiveSec`.
   - **`detect({required RawFitActivity raw, required List<CleanedRecordData> fullCleaned})`**:
     - **Pass 1 — Explicit FIT Detector (§7.1, modality-agnostic)**:
       - Scans maximal contiguous leading `warmup` prefix ($k_{\text{wu}}$) and maximal contiguous trailing `cooldown` suffix ($k_{\text{cd}}$).
       - Applies **Post-Cooldown Trailing Micro-Lap Rule**: absorbs final lap $L_K$ if `lapTrigger == 7` (`session_end`), `wktStepIndex == null`, `intensity` $\notin \{0,1,2,3\}$, duration $< 180\text{ s}$ or distance $< 500\text{ m}$, and $L_{K-1}$ resolved to `cooldown`.
       - Enforces **Core-Block Safety Guardrail**: `(k_wu >= 1 || k_cd <= K)`, `k_wu < k_cd - 1`, $D_{\text{core}} \ge \max(400.0, 0.15 \cdot D_{\text{raw,total}})$, $T_{\text{core}} \ge 120.0\text{ s}$. If satisfied, returns `TrimMode.autoExplicitFit`.
     - **Pass 2 — Dual-Signal 30s-Binned Heuristic Estimator (§7.2, suggestion-only)**:
       - Runs only when Pass 1 finds no explicit trim AND $T_{\text{raw,active}} \ge 1200\text{ s}$ AND $D_{\text{raw,total}} \ge 3000\text{ m}$.
       - Uses static `BiomechanicsEngine.computeGapSpeed(speedMs, gradePercent)` to bin active samples into non-overlapping 30s active bins $b_1 \dots b_M$.
       - Computes robust median/MAD baselines over $C_{\text{core}} = [25\%, 75\%]$ ($\sigma_v \ge 0.08$, $\sigma_h \ge 3.0$) and $C_{\text{late}} = [55\%, 78\%]$.
       - Evaluates forward warm-up rules (§7.2.3) and backward cool-down rules (§7.2.4) within horizons $\min(1200\text{ s}, 0.25 T_{\text{raw,active}})$ & $\min(3500\text{ m}, 0.25 D_{\text{raw,total}})$ with 2-bin (`60 s`) hysteresis, trailing OLS HR slope $\dot{h}_j$, and **Mandatory Anti-Fatigue Guard** (rejecting $\Delta h_{\text{cd}}(j) \le 2.0\text{ bpm}$ unless $\delta_{v,\text{cd}}(j) \ge 0.18 \land \dot{h}_j < -1.5\text{ bpm/min}$, setting `antiFatigueGuardTriggered = true`).
       - Enforces minimum phase ($\ge 180\text{ s}$ or $\ge 500\text{ m}$) and minimum preserved core ($\ge \max(900\text{ s}, 0.50 T_{\text{raw,active}})$ and $\ge \max(2000\text{ m}, 0.50 D_{\text{raw,total}})$).
       - Assigns `TrimConfidence` (`high` = dual-signal agreement, `medium` = single strong signal with HR, `low` = HR-absent kinematic fallback) and returns `TrimMode.suggestedHeuristic` (full activity stays untrimmed until user accepts).

---

### 7.4 Trimmed Analysis Pipeline & Downstream Recalculation (`US-23`, `US-24`)

1. **`SamplePoint` Raw Distance Preservation (`lib/domain/models/sample_point.dart`)**:
   - Add `final double rawDistanceM;` (defaults to `distanceM` when not supplied) alongside canonical re-zeroed `distanceM` and `elapsedSec`.
   - All charts (`Charts 1–7B`) continue reading `sample.distanceM` and `sample.elapsedSec`, automatically starting cleanly at `0.00 km` / `00:00` with zero per-chart offset math, while `SplitCalculator` and `DurabilityEngine` match samples unambiguously to raw lap intersections using `sample.rawDistanceM`.
2. **Two-Phase `ActivityAnalyzer` (`lib/domain/services/activity_analyzer.dart`)**:
   - `PreparedRawActivity prepare(RawFitActivity rawActivity)`: runs `SignalCleaner.cleanRecords` once, `TrimDetectorService.detect` once, and builds downsampled `fullSparkline` (`<= 280` points).
   - `AnalyzedActivity analyzePrepared(PreparedRawActivity prepared, RunnerProfile profile, {ActivityTrimRange? trimRange, TrimMode? trimMode, SessionRunType? manualRunType, AppLocale locale = AppLocale.en})`:
     1. Slices `prepared.fullCleanedRecords` to $d_{\text{trimStart}} \le r.\text{distanceM} \le d_{\text{trimEnd}}$ and re-zeros `distanceM` (`r.distanceM - d_trimStart`) and `elapsedSec` (`r.elapsedSec - t_trimStart`) while retaining `rawDistanceM = r.distanceM`.
     2. Computes **Adaptive Warm-Up Gate ($G_{\text{eff}}$)** per §7.4.1 and re-flags `isSteadyCardioValid = isRunningActive && (cumTrimmedActiveSec >= gEff)`. Sets `isShortDecouplingWindow = (T'_active - gEff) < 600.0`.
     3. Computes preliminary samples + trimmed `garminLaps` $\rightarrow$ runs upgraded `RunTypeDetector.detectDefaultRunType` (using `activeRunType = manualRunType ?? autoDetectedRunType`).
     4. Runs full `BiomechanicsEngine` + 15s/30s rolling averages on the sliced stream.
     5. Computes `autoKmSplits` (re-zeroed from `0.00 km`) and `garminLaps` (strict real-lap alignment & partial-lap preservation).
     6. Computes `DurabilityEngine`:
        - **Work-Bout `Pa:Hr` Isolation**: if trimmed `garminLaps` contain $\ge 2$ `LapPhase.active` laps and $\ge 1$ `LapPhase.rest`/`LapPhase.recovery` lap, filters `steadyCardioSamples` strictly to samples inside active-lap intersections before calling `computeAerobicDecoupling`, setting `isWorkBoutDecoupling = true`.
        - **Re-Anchored `T1`/`T3` Windows**: passes `t1StartFrac = trimRange.startActiveSec >= 180.0 ? 0.0 : 0.10`, `t1EndFrac = trimRange.startActiveSec >= 180.0 ? 0.33 : 0.35`, `t3StartFrac = trimRange.excludedEndDistanceM >= 300.0 ? 0.67 : 0.70`, `t3EndFrac = trimRange.excludedEndDistanceM >= 300.0 ? 1.00 : 0.95` to `computeBiomechanicalFatigueDrift`.
     7. Computes macro totals (`totalDistanceM = trimRange.trimmedDistanceM`, `totalElapsedSec = trimRange.trimmedElapsedSec`, `totalActiveSec = active.length`), `HealthPillarScores`, and `VirtualCoach` prescriptions on the trimmed telemetry.
   - Legacy `analyze(RawFitActivity raw, RunnerProfile profile, ...)` delegates to `analyzePrepared(prepare(raw), profile, ...)` with untrimmed default when `trimRange == null`, preserving **100% Sprint 1–3 regression invariance**.
3. **Strict Real-Lap & Partial-Lap `SplitCalculator` (`lib/domain/services/split_calculator.dart` & `lib/domain/models/split_summary.dart`)**:
   - Extend `SplitSummary` with `originalLapIndex` (`int?`), `originalDistanceM` (`double`), `isPartialStart` (`bool`), `isPartialEnd` (`bool`), `bool get isPartial => isPartialStart || isPartialEnd`, and `LapPhase lapPhase`.
   - `computeGarminLapsForTrim(List<SamplePoint> trimmedSamples, List<ResolvedRawLap> resolvedLaps, ActivityTrimRange trimRange)`:
     - Intersects each `ResolvedRawLap` with $[d_{\text{trimStart}}, d_{\text{trimEnd}}]$: $d_{\text{intStart}} = \max(d_{\text{lapStart}}, d_{\text{trimStart}})$, $d_{\text{intEnd}} = \min(d_{\text{lapEnd}}, d_{\text{trimEnd}})$.
     - Excludes lap iff $d_{\text{intEnd}} - d_{\text{intStart}} \le 1.0\text{ m}$ or zero in-range active samples exist.
     - Retains immutable `originalLapIndex = resolved.originalLapIndex` and `name = 'Lap ${resolved.originalLapIndex}'` (never renumbered).
     - Sets shifted `startDistanceM = d_intStart - d_trimStart`, `endDistanceM = d_intEnd - d_trimStart`, `distanceM = d_intEnd - d_intStart`, `originalDistanceM = d_lapEnd - d_lapStart`.
     - Computes `isPartialStart = d_trimStart > d_lapStart + 5.0` and `isPartialEnd = d_trimEnd < d_lapEnd - 5.0` ($5.0\text{ m}$ tolerance).
     - Aggregates all 18 columns strictly from in-range active running samples (`_aggregateChunk`) — never copying untrimmed FIT lap summary fields.
   - `computeAutoKmSplits(List<SamplePoint> trimmedSamples)`: partitions from `0.0 m` in `1000.0 m` increments, dropping only a trailing micro-sliver if `distM < 50.0 && chunk.length < 10`.
4. **Upgraded Structured `RunTypeDetector` (`lib/domain/services/run_type_detector.dart`)**:
   - Prepends **Structured Active-Bout Rules `0A`/`0B`/`0C`** (§7.4.3): when `laps` contain $\ge 2$ `LapPhase.active` laps and $\ge 1$ `LapPhase.rest`/`LapPhase.recovery` lap, evaluates distance-weighted work-bout $IF_{\text{work}}$ and $R_{\text{HR,work}}$ (`Rule 0A -> intervalSpeed`, `Rule 0B -> tempoThreshold`, `Rule 0C -> Rules 2–6`). Unstructured activities fall through cleanly to existing Rules 1–6.
5. **Extended `AnalyzedActivity` (`lib/domain/models/analyzed_activity.dart`)**:
   - Adds `trimRange`, `trimMode`, `trimDetection`, `effectiveWarmupGateSec`, `isWorkBoutDecoupling`, `isShortDecouplingWindow`, `t1StartFrac`, `t1EndFrac`, `t3StartFrac`, `t3EndFrac`.

---

### 7.5 Reactive State Management & Sprint 4 UI Architecture (`US-20` – `US-24`)

1. **Reactive State in `AppController` (`lib/state/app_controller.dart`)**:
   - Introduces `enum SampleFixtureId { longRun24915433799, threshold4x1600m25271317917 }` with `assetPath` & `fileName`. `loadSampleActivity([SampleFixtureId fixture = SampleFixtureId.longRun24915433799])` maintains 100% backward compatibility.
   - Manages `_preparedActivity`, `_activeTrimRange`, `_trimMode`, `_isTrimSuggestionDismissed`, `_isTrimPanelExpanded`.
   - On `ingestAndAnalyzeBytes`: prepares once $\rightarrow$ resets `_isRunTypeManualOverride = false` & `_isTrimSuggestionDismissed = false` $\rightarrow$ auto-applies `explicitFitRange` (`TrimMode.autoExplicitFit`, panel expanded) OR loads untrimmed with `TrimMode.suggestedHeuristic` (panel expanded) OR loads `TrimMode.untrimmed` (panel collapsed) $\rightarrow$ resets `_hoveredSampleIndex = null` $\rightarrow$ increments `_analysisRevision` $\rightarrow$ `notifyListeners()`.
   - Exposes trim actions: `applySuggestedTrim()`, `dismissTrimSuggestion()`, `reapplyExplicitFitTrim()`, `resetTrimToFull()`, `setManualTrimRange(double startM, double endM)`, `toggleTrimPanelExpanded()`.
   - Preserves `_isRunTypeManualOverride` across trim adjustments; preserves `_activeTrimRange` across profile edits and locale toggles.
2. **Collapsible `ActivityTrimPanel` (`lib/ui/header/activity_trim_panel.dart`)**:
   - Placed directly above `TIER 1` inside `DashboardScreen`'s scrollable `Column` (right below `ActivityBanner`).
   - Renders: (a) Compact header row with `TrimMode` status pill, optional `wkt_name` & `WorkoutTargetModality` chips, quick-action buttons (`View Full Activity`, `Re-Apply FIT Trim`), and collapse chevron; (b) Dismissible inline Heuristic Suggestion Banner (amber/cyan callout with confidence pill, detected spans, `Apply Suggested Trim`, `Dismiss`); (c) `76 px` mini telemetry strip (`RepaintBoundary` + `CustomPaint` plotting top `6 px` color-coded FIT Lap Phase Ribbon, full-run GAP cyan sparkline, HR coral/amber sparkline, and translucent excluded overlays) directly underneath a continuous `RangeSlider` (`divisions: null`, zero lap snapping, minimum gap $\min(200\text{ m}, D_{\text{raw,total}})$); (d) Live 3-part numeric readout bar (`Start Trim`, `Analyzed Core Block` with `%`, `End Trim`).
   - Local `_dragValues` state drives 60 FPS visual/numeric preview during `onChanged`; `onChangeEnd` commits `controller.setManualTrimRange(...)`.
3. **Synchronized Header, Tier 3 & Tier 4 Upgrades**:
   - **`TopControlBar` & Empty State (`lib/ui/header/top_control_bar.dart`, `lib/ui/dashboard_screen.dart`)**: Replace single sample button with an untruncated `PopupMenuButton<SampleFixtureId>` (`Samples ▾` / `Esempi ▾`) offering both `Long Run — 28.9 km (24915433799.zip)` and `4x1600m Threshold — 12.1 km (25271317917.zip)` (`US-19`).
   - **`ActivityBanner` (`lib/ui/header/activity_banner.dart`)**: Displays inline core trim pill (`Core: 7.91 / 12.10 km (65%)`) and optional `wkt_name` chip when trimmed.
   - **`SplitsHeatmapTable` (`lib/ui/tier4_splits/splits_heatmap_table.dart`)**: In `FIT Laps` view, `SPLIT` cell displays immutable `Lap N`, color-coded FIT phase pill (`Warm-Up`/`Active`/`Rest`/`Cool-Down`), amber `Partial` (`Parziale`) pill wrapped in pointer-transparent `MetricTooltip` (`US-13`), and secondary shifted distance span (`0.00 – 1.60 km`).
   - **`AerobicDecouplingChart` & `KpiCardsGrid`**: Render Adaptive Warm-Up Gate pill (`Warm-Up Gate: 0 min (Already Trimmed)` / `Warm-Up Gate: {Mins} min (Adjusted)`), `Work-Bout Pa:Hr` pill, and `Short Window (< 10 min)` qualifier.
   - **`AppStrings` (`lib/l10n/app_strings.dart`)**: Implements all 31 canonical `en` / `it` strings from Domain Guidelines §7.5 plus dual sample labels.

---

### 7.6 Test, Counter-Test & Dual-Fixture Evidence Plan (`US-20` – `US-24`)

1. **Unit & Counter-Test Suite (`test/unit/fit_ingestor_test.dart` & `test/unit/activity_trimming_test.dart`)**:
   - FIT sentinel zero-value verification (`uint16` `0` valid vs `0xFFFF` invalid; `enum` `0` valid vs `0xFF` invalid) + real parsing assertions on `25271317917.zip`.
   - Explicit FIT auto-trim on `25271317917.zip` (`1.91 km` WU + `2.28 km` CD $\rightarrow$ `7.91 km` core, `Laps 2–8`, `tempoThreshold`, $G_{\text{eff}} = 0$, `Work-Bout Pa:Hr`).
   - **Counter-Tests**: (1) HR-targeted structured workout (`target_type = 1`) auto-trims identically; (2) Post-cooldown doorstep trailing micro-lap absorption (`lapTrigger = 7`, `wktStepIndex = null`, `< 500 m`); (3) Core-block safety guardrail rejects all-warmup malformed file; (4) Anti-Fatigue Guard rejects late-run endurance pace fade with elevated HR (`24915433799.zip` + synthetic counter-test); (5) Genuine HR-dropping cool-down accepted; (6) Mid-lap partial-lap alignment proving `Lap 5` at `5.00–6.00 km` shifts to `2.00–3.00 km` after `3.00 km` trim with immutable `Lap 5` label, and cutting mid-lap sets `isPartialStart`/`isPartialEnd` and recalculates all 18 columns strictly from in-range samples; (7) Untrimmed `24915433799.zip` preserves 100% Sprint 1–3 invariance; (8) Manual `SessionRunType` override survives trim changes.
2. **Widget & Interaction Tests (`test/widget/activity_trimming_widget_test.dart`)**:
   - Verifies auto-trimmed `25271317917.zip` UX (`View Full Activity` $\leftrightarrow$ `Re-Apply FIT Trim`), `24915433799.zip` Heuristic Suggestion Banner (`Apply Suggested Trim` / `Dismiss`), untruncated `Samples ▾` menu switching, Tier 4 `Partial` badge + pointer-transparent tooltip (`US-13` scroll propagation), and `IT` bilingual translation.
3. **Dual-Fixture Diagnostic Reports & Golden Screenshots in Docker (`docs/04-reviews/screenshots/`)**:
   - Upgrade `DiagnosticExporter` & `test/reports/diagnostic_report_generator_test.dart` to report both `24915433799.zip` (untrimmed + heuristic detection + manual mid-lap partial-lap proof) and `25271317917.zip` (auto-trimmed vs untrimmed + real `Lap 2–8` alignment + `Work-Bout Pa:Hr` + `tempo_threshold`).
   - Add Sprint 4 Golden PNG captures (`10-sprint4-auto-trim-4x1600m-overview.png`, `11-sprint4-4x1600m-fit-laps-table.png`, `12-sprint4-heuristic-suggestion-longrun.png`, `13-sprint4-manual-midlap-partial-trim.png`, `14-sprint4-trimming-italian-ui.png`).


---

## 8. Sprint 5 (`v1.4 Evolution`) Architecture — Interactive Trim & Lap Editor & Unified Single Source of Truth (`US-25` – `US-29`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-25` (Full-Run `EditableLap` Model & Dual `FIT Laps`/`Auto 1 km` Reset Controls), `US-26` (Dual-Lane Interactive Track with Top Drag Pins & Bottom Trim Sliders), `US-27` (Scoped Web Right-Click Suppression & Dark-Lab Context Menu), `US-28` (Uniform Manual Phase Activation & Non-Intrusive `Apply Phase Trim`), `US-29` (Real-Time Unified Chart 1/3/4/5/7B Sync & Sprint 5 Evidence Suite).

### 8.1 Pure-Dart Editable Lap Models & `LapEditorService` (`US-25`, `US-27`, `US-28`)

All lap editing and partition invariants live strictly in `lib/domain/` (100% Pure Dart — zero Flutter UI imports):

1. **Models (`lib/domain/models/editable_lap.dart`)**:
   - `enum LapSource { fitOriginal, auto1Km, custom }`
   - `class EditableLap` (immutable value type with `copyWith`, `==`, `hashCode`):
     - `final int lapIndex;` (1-based sequential index `1..K` across `[0.0, D_raw_total]`)
     - `final double startDistanceM;` ($b_{k-1}$)
     - `final double endDistanceM;` ($b_k$)
     - `final LapPhase phase;` (`warmup`, `active`, `rest`, `recovery`, `cooldown`, `interval`, `other`, `unknown`)
     - `final bool isPhaseManuallyEdited;` (default `false`)
     - Getter `double get distanceM => math.max(0.0, endDistanceM - startDistanceM);`
2. **Service (`lib/domain/services/lap_editor_service.dart`)**:
   - `static const double minLapDistanceM = 50.0;`
   - **`fromFitLaps({required List<ResolvedRawLap> resolvedRawLaps, required double rawTotalDistanceM})`**:
     - Builds a contiguous zero-gap full-run partition (`0.0 = b_0 < ... < b_K = D_raw_total`) restoring every lap's original resolved `.fit` phase (`isPhaseManuallyEdited = false`).
     - If `resolvedRawLaps` has `0` positive-distance laps, falls back automatically to `fromAuto1Km(rawTotalDistanceM: rawTotalDistanceM)` (§8.1.2).
   - **`fromAuto1Km({required double rawTotalDistanceM})`**:
     - Places interior markers at $1000.0 \cdot m$ for $m = 1 \dots \lfloor D_{\text{raw,total}} / 1000.0 \rfloor$.
     - **Trailing Micro-Sliver Absorption**: drops final boundary $b_M$ if $M \ge 1$ and $(D_{\text{raw,total}} - b_M) < 50.0\text{ m}$.
     - Assigns neutral **`LapPhase.unknown`** (`isPhaseManuallyEdited = false`) to every lap so switching to `Auto 1 km` never falsely triggers `Work-Bout Pa:Hr` or structured Rule `0A`/`0B`.
   - **`canAddMarkerAt(List<EditableLap> laps, double distanceM)`** & **`addMarkerAt(List<EditableLap> laps, double distanceM)`**:
     - Permitted iff $d_{\text{new}} \in [b_{k-1} + 50.0,\; b_k - 50.0]$ inside containing lap $E_k$ (requiring $b_k - b_{k-1} \ge 100.0\text{ m}$).
     - Splits $E_k$ into `[b_{k-1}, d_new]` and `[d_new, b_k]` (both inheriting `E_k.phase` & `E_k.isPhaseManuallyEdited`) and renumbers sequentially `1..K+1`.
   - **`removeMarkerAt(List<EditableLap> laps, int markerIndex)`**:
     - Removes interior boundary `markerIndex` ($0 \le \text{markerIndex} < K - 1$; outer anchors $b_0, b_K$ are immutable).
     - Merges `left = laps[markerIndex]` and `right = laps[markerIndex + 1]` using **Dominant-Segment Phase Inheritance**: `right.distanceM > left.distanceM ? right.phase : left.phase` (exact tie preserves leading `left.phase`), then renumbers `1..K-1`.
   - **`moveMarkerTo(List<EditableLap> laps, int markerIndex, double newDistanceM)`**:
     - Strictly clamps `newDistanceM` to `[b_{k-1} + 50.0, b_{k+1} - 50.0]` (zero marker crossing; safe no-op if a pre-existing degenerate lap pair has `minAllowed > maxAllowed`), resizing `left.endDistanceM` and `right.startDistanceM` while preserving phases and indices `1..K`.
   - **`setLapPhase(List<EditableLap> laps, int lapIndex, LapPhase phase)`**:
     - Updates target lap's `phase` and sets `isPhaseManuallyEdited = true` without altering boundaries or trim range.
   - **`detectPhaseTrimRange({required List<EditableLap> editableLaps, required List<CleanedRecordData> fullCleaned, TrimDetectorService trimDetector = const TrimDetectorService()})`**:
     - Scans contiguous leading `LapPhase.warmup` prefix and trailing `LapPhase.cooldown` suffix over `editableLaps`, enforces the §7.1.3 core-block safety guardrail ($\ge 1$ core lap, $D_{\text{core}} \ge \max(400.0, 0.15 \cdot D_{\text{raw,total}})$, $T_{\text{core}} \ge 120.0\text{ s}$), and returns the projected `ActivityTrimRange` (or `null`).

---

### 8.2 Unified Analysis Pipeline & Reactive `AppController` Contract (`US-25`, `US-28`, `US-29`)

1. **Single Projection Pipeline (`SplitCalculator.computeEditableLapsForTrim`)**:
   - Slices `List<EditableLap> editableLaps` against `[trimRange.startDistanceM, trimRange.endDistanceM]`:
     - Excludes lap iff $d_{\text{intEnd}} - d_{\text{intStart}} \le 1.0\text{ m}$ or zero in-range active running samples exist.
     - Preserves sequential full-run `lapIndex` (`Lap N`, never renumbered to `Lap 1`), shifted re-zeroed span `[startDistanceM, endDistanceM]`, `originalDistanceM`, `5.0 m` tolerance `isPartialStart`/`isPartialEnd`, `lapPhase`, and strictly recalculates all **18 columns** from in-range active running samples (`_aggregateChunk`).
2. **`ActivityAnalyzer.analyzePrepared` & `AnalyzedActivity`**:
   - Accepts optional `List<EditableLap>? editableLaps`, `LapSource lapSource = LapSource.fitOriginal`, and `bool isPhaseAlignedStartTrim = false`.
   - When `editableLaps == null`, defaults to `LapEditorService().fromFitLaps(...)` for 100% backward compatibility with Sprint 1–4 unit tests.
   - Computes canonical `trimmedLaps = _splitCalculator.computeEditableLapsForTrim(samples, effectiveEditableLaps, effectiveRange)`.
   - Feeds `trimmedLaps` identically into:
     - **Structured `RunTypeDetector` (§7.4.3 Rules `0A`/`0B`/`0C`)** — activated whenever `trimmedLaps` contains $\ge 2$ `active` + $\ge 1$ `rest`/`recovery` lap (FIT-originated or user-assigned) and `!isRunTypeManualOverride`.
     - **Structured `Work-Bout Pa:Hr` Isolation (§7.4.1)** — activated identically on FIT or manual `active`+`rest` laps; cleanly deactivated when switching to `Auto 1 km` (`LapPhase.unknown`) or clearing rest/active phases.
   - **Adaptive Warm-Up Gate ($G_{\text{eff}}$)**: sets $G_{\text{eff}} = 0.0\text{ s}$ whenever `(effectiveMode == TrimMode.autoExplicitFit || isPhaseAlignedStartTrim) && effectiveRange.startActiveSec >= 180.0` (so clicking `Apply Phase Trim` after manually labeling a $\ge 3\text{ min}$ leading `Warm-Up` zeros the warm-up gate cleanly).
   - **`AnalyzedActivity`** exposes `final List<EditableLap> editableLaps`, `final LapSource lapSource`, and `final List<SplitSummary> trimmedLaps` (while keeping `garminLaps` equal to `trimmedLaps` and `autoKmSplits` populated for Sprint 1–4 report/test invariance).
3. **In-Memory Session State in `AppController` (`lib/state/app_controller.dart`)**:
   - Strictly in-memory session state (zero `StorageAdapter` persistence; reset on reload or new activity load): `_editableLaps`, `_lapSource`, `_isPhaseAlignedStartTrim`.
   - Exposes getters `editableLaps`, `lapSource`, `availablePhaseTrimRange`, and `bool get canApplyPhaseTrim` (`availablePhaseTrimRange != null` and differs from active trim start or end by `> 5.0 m`).
   - Exposes atomic mutations: `resetLapsToFit()`, `resetLapsToAuto1Km()`, `addLapMarker(double distanceM)`, `removeLapMarker(int markerIndex)`, `moveLapMarker(int markerIndex, double newDistanceM)`, `setLapPhase(int lapIndex, LapPhase phase)` (**never** alters `_activeTrimRange`), and `applyPhaseTrim()` (applies `availablePhaseTrimRange`, sets `_isPhaseAlignedStartTrim`, sets `TrimMode.autoExplicitFit` when matching FIT explicit range else `TrimMode.manual`, reanalyzes). Keeps `reapplyExplicitFitTrim()` compatible for existing unit tests.

---

### 8.3 Dual-Lane `Activity Trim & Lap Editor` UI & Web Context Menu Suppression (`US-26`, `US-27`)

1. **Modular Track Extraction (`lib/ui/header/lap_editor_track.dart`)**:
   - Encapsulates the 3 vertically stacked bands sharing a single horizontal inset constant (`_kTrackHorizontalInset = 14.0`) so distance-to-pixel mapping aligns **pixel-for-pixel** across all 3 bands:
     1. **Top Lane (`32 px`)**: `CustomPaint` renders contiguous phase-colored lap segments, decluttered inline `L1`, `L2` labels (when segment width $\ge 24\text{ px}$), and draggable interior boundary pins (`11.0 px` hit radius, `SystemMouseCursors.resizeLeftRight`, 60 FPS local drag state `_draggingMarkerIndex`/`_draggingMarkerDistanceM` strictly clamped to `[b_{k-1} + 50 m, b_{k+1} - 50 m]`, floating live tooltip `Lap K / Lap K+1 boundary: X.XX km`, committing `controller.moveLapMarker` on `onHorizontalDragEnd`).
     2. **Middle Band (`72 px`)**: `RepaintBoundary` + `CustomPaint` plots normalized full-run GAP (cyan) and HR (coral/red) sparklines, faint vertical dashed lap boundary drop-lines synchronized live during Top Lane drags, and translucent excluded trim masks. Renders fully localized legend (`GAP Speed` / `Passo GAP`, `Heart Rate` / `Freq. Cardiaca`).
     3. **Bottom Lane (`32 px`)**: Isolated continuous `RangeSlider` (`divisions: null`, `overlayRadius: 14.0`, zero lap snapping, 60 FPS `_dragValues` preview, committing `controller.setManualTrimRange` on `onChangeEnd`).
   - Below the Bottom Lane: compact bilingual interaction hint bar (`Drag top pins to adjust laps • Right-click track to add, remove, or label phases`).
2. **Scoped Flutter Web Native Context Menu Suppression**:
   - Wrap the editor track in a `MouseRegion` calling `BrowserContextMenu.disableContextMenu()` on `onEnter` and `BrowserContextMenu.enableContextMenu()` on `onExit` and `dispose()`, strictly guarded by `if (kIsWeb)` and `.catchError((_) {})`.
   - Suppresses native browser right-click cleanly on Web over the editor canvas, preserves native browser right-click/text-selection everywhere else on the page, and never throws `MissingPluginException` under VM `flutter test`.
3. **Dark-Lab Right-Click Context Menu (`showMenu` on `onSecondaryTapDown`)**:
   - Active on both Top Lane and Middle Sparkline bands:
     - **Hit interior marker `b_k` ($\le 11\text{ px}$)**: `Remove Marker (Merge Lap {Left} & Lap {Right})` + `Set Phase for Lap {Left} (Left)` + `Set Phase for Lap {Right} (Right)` (5 phase options: `Warm-Up`, `Active`, `Rest`, `Cool-Down`, `Unstructured` with color dots and active checkmark).
     - **Hit segment away from markers**: `Add Lap Marker Here ({Km} km)` (disabled with `Too close to boundary (min 50 m lap)` if `!canAddMarkerAt`) + `Set Phase for Lap {LapIndex}` (5 phase options).
4. **Header Upgrades in `ActivityTrimPanel` (`lib/ui/header/activity_trim_panel.dart`)**:
   - Title upgraded to `Activity Trim & Lap Editor` (`Editor Taglio e Lap Attività`).
   - Adds live source pill (`FIT Laps (N)` / `Auto 1 km (N)` / `Custom Laps (N)`), two quick-reset buttons (`FIT Laps`, `Auto 1 km`), and dynamic `Apply Phase Trim` (`Applica Taglio Fasi`) button shown whenever `controller.canApplyPhaseTrim == true`.

---

### 8.4 Unified Dashboard Chart Propagation (`US-25`, `US-29`)

1. **Tier 4 — `SplitsHeatmapTable` (`lib/ui/tier4_splits/splits_heatmap_table.dart`)**:
   - Binds directly to `activity.trimmedLaps`. Removes the redundant `Auto 1 km Splits | Recorded FIT Laps` segmented toggle and renders a read-only source pill (`FIT Laps (N)` / `Auto 1 km (N)` / `Custom Laps (N)`) + `Synced with Trim & Lap Editor` caption.
2. **Tier 2 — `SynchronizedExplorerChart` (`lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`, Chart 1)**:
   - Passes `activity.trimmedLaps` into `_ExplorerChartPainter` (checked in `shouldRepaint`).
   - Projects each interior lap boundary `lap.endDistanceM` to the matching index in `activeSamples` (`x = (idx / (n - 1)) * w`) so vertical dashed lines (`LabTheme.textSecondary.withOpacity(0.22)`) align pixel-for-pixel with telemetry traces and crosshair in **both** Distance and Time X-axis modes.
   - Paints compact `L2`, `L3`, ... top tags with a **`>= 28.0 px` horizontal decluttering guard** so dense 29-lap runs never overlap text.
3. **Tier 3 — `GaitDutyRibbonChart` (Chart 3) & `GctAsymmetryChart` (Chart 4)**:
   - Switch data binding from `activity.autoKmSplits` to `activity.trimmedLaps`, render decluttered `L2`, `L3` (`*` suffix for partial laps) X-axis tags, update Chart 4 subtitle to per-lap phrasing, and compare `oldDelegate.splits != splits` in `shouldRepaint`.
4. **Localization (`lib/l10n/app_strings.dart`)**:
   - Implements all 23 canonical bilingual (`en` / `it`) keys from Domain Guidelines §8.4.

---

### 8.5 Test, Counter-Test & Sprint 5 Evidence Plan (`US-25` – `US-29`)

1. **Unit & Counter-Test Suite (`test/unit/lap_editor_test.dart`)**:
   - `fromFitLaps` & `0`-lap fallback to `Auto 1 km`; `fromAuto1Km` `< 50 m` trailing micro-sliver absorption (`10,018 m` $\rightarrow$ `10` laps, `28,900 m` $\rightarrow$ `29` laps) & `LapPhase.unknown` verification.
   - **Counter-Tests**: (1) `50 m` minimum guardrail blocks `addMarkerAt` inside `< 50 m` of boundary and clamps `moveMarkerTo` strictly inside `[b_{k-1}+50, b_{k+1}-50]` (zero marker crossing); (2) `removeMarkerAt` dominant-segment phase inheritance (`1600 m Active` + `200 m Rest` $\rightarrow$ `Active`; exact tie preserves leading lap phase) and outer anchor immutability; (3) Manual `Active`+`Rest` labeling on unstructured `24915433799.zip` activates `Work-Bout Pa:Hr` & structured `RunTypeDetector`, while resetting to `Auto 1 km` deactivates `Work-Bout Pa:Hr`; (4) Manually setting `Warm-Up` never moves `_activeTrimRange` (zero forced jump), exposes `canApplyPhaseTrim == true`, and clicking `applyPhaseTrim()` sets $G_{\text{eff}} = 0.0\text{ s}$ for $\ge 180\text{ s}$ warm-up; (5) Scenario A (`25271317917.zip` mid-repeat `Lap 2` split at `2.71 km` $\rightarrow$ `8` trimmed laps, `Auto 1 km` switch $\rightarrow$ `Work-Bout Pa:Hr = false`, `FIT Laps` reset $\rightarrow$ exact restore) and Scenario B (`24915433799.zip` merge `Lap 1+2` $\rightarrow$ `28` laps + `Warm-Up` phase).
2. **Widget & Interaction Tests (`test/widget/lap_editor_widget_test.dart`)**:
   - Verifies Dual-Lane `Activity Trim & Lap Editor` rendering, `FIT Laps` / `Auto 1 km` reset buttons, Tier 4 toggle removal & read-only source pill (`Synced with Trim & Lap Editor`), right-click (`onSecondaryTapDown`) segment menu (`Add Lap Marker Here` + phase options) & marker menu (`Remove Marker` + left/right phase controls), top pin drag commit, `Apply Phase Trim` appearance & click, `US-13` scroll propagation, and full Italian (`IT`) translation.
3. **Dual-Fixture Reports & Golden Screenshots (`15`–`18`) in Docker**:
   - Append Sprint 5 Scenario A & B tables to `diagnostic-report.md` & `diagnostic-report.json`.
   - Capture Golden PNGs `15-sprint5-dual-lane-trim-lap-editor.png`, `16-sprint5-mid-repeat-split-unified-sync.png`, `17-sprint5-context-menu-and-phase-trim.png`, and `18-sprint5-lap-editor-italian-ui.png`.

---

## 9. CI/CD & Multi-Architecture Docker Hub Release Pipeline

### 9.1 Multi-Stage Multi-Arch Dockerfile Architecture (`Dockerfile`)

To publish a single unified multi-architecture OCI/Docker image supporting both 64-bit x86 (`linux/amd64`) and 64-bit ARM (`linux/arm64`) without incurring slow or unstable QEMU emulation during Dart/Flutter compilation, `Dockerfile` is structured into 4 stages:

1. **`flutter-base` (`FROM --platform=$BUILDPLATFORM ghcr.io/cirruslabs/flutter:stable`)**: Executes natively on the builder host (`linux/amd64` on GitHub Actions `ubuntu-latest`, `linux/arm64` on Apple Silicon local machines). Copies `pubspec.yaml` and pre-caches dependencies via `flutter pub get`.
2. **`dev-test` (`FROM flutter-base`)**: Installs golden screenshot rendering fonts (`fonts-roboto`, `fonts-dejavu-core`, `fontconfig`, `unzip`) and copies the repository for 100% Dockerized static analysis, unit/widget tests, and golden generation (`docker-compose.yml` and `scripts/*.sh`).
3. **`web-builder` (`FROM flutter-base`)**: Compiles the architecture-independent Flutter Web release bundle (`flutter build web --release`) once natively on `$BUILDPLATFORM` without installing test-only font packages.
4. **`prod-web` (`FROM nginx:alpine`)**: Built without `--platform=$BUILDPLATFORM`, so Docker Buildx targets every requested architecture (`linux/amd64` and `linux/arm64`), copies `nginx.conf` and `/app/build/web`, and publishes a unified multi-arch manifest list.

### 9.2 Manual GitHub Actions Release Workflow (`.github/workflows/docker-publish.yml`)

- **Trigger**: Strictly manual via `workflow_dispatch` with two boolean inputs:
  - `push_latest` (default: `true`): also tags and pushes `:latest` alongside the immutable UTC timestamp tag.
  - `run_checks` (default: `true`): runs `dart analyze --fatal-warnings && flutter test` inside the `dev-test` Docker container prior to publishing.
- **Deterministic UTC Tagging (`yyyyMMdd.sssss`)**:
  - Computed atomically from a single UTC Unix epoch (`NOW_EPOCH=$(date -u +%s)`) to prevent midnight rollover race conditions:
    - `DATE_PART`: `date -u -d "@${NOW_EPOCH}" +%Y%m%d`
    - `PADDED_SECONDS`: `printf '%05d' $(( NOW_EPOCH % 86400 ))` (5-digit zero-padded seconds since `00:00:00 UTC`, range `00000`–`86399`).
- **2-Job Least-Privilege Isolation & Dedicated `release` Environment**:
  - **`quality-gate`** (runs when `run_checks == true`): has zero access to Docker Hub credentials; blocks publishing if static analysis or tests fail.
  - **`build-and-push`** (attached to GitHub Environment **`release`**): validates explicit configuration and fails fast if any required value is missing (no fallback/default repository name is permitted):
    - **Environment Variables** (`release`): `DOCKERHUB_USERNAME` (Docker Hub username) and `DOCKERHUB_REPOSITORY` (explicit repository name, e.g., `runanalyzer` or `org/runanalyzer`).
    - **Environment Secrets** (`release`): `DOCKERHUB_TOKEN` (Docker Hub Personal Access Token scoped to **Read & Write**; account passwords must never be used).
  - Uses `docker/build-push-action@v7` with `platforms: linux/amd64,linux/arm64`, `target: prod-web`, `--build-arg BUILD_VERSION=${{ steps.meta.outputs.version_tag }}`, GitHub Actions layer caching (`type=gha`), OCI image labels, and a Markdown Job Summary.

### 9.3 Static Asset Cache-Busting & Forced Cross-Build Reload Architecture

To prevent browsers and reverse proxies from serving stale JavaScript bundles, fonts, manifests, or fixtures across deployments:

1. **Deterministic Build-Versioned Asset Prefix (`scripts/cache-bust-web.sh`)**:
   - Executed in the `web-builder` stage of `Dockerfile` immediately after `flutter build web --release`.
   - Computes a deterministic 12-character SHA-256 content hash over all compiled files in `build/web/` (optionally prefixed with `ARG BUILD_VERSION`, e.g., `20261207.12345-<hash>` in CI releases) to produce `BUILD_ID`.
   - Relocates all static build artifacts (`flutter_bootstrap.js`, `main.dart.js`, deferred chunks, `flutter.js`, `assets/`, `canvaskit/`, `icons/`, and versioned copies of `favicon.*`) under `v/<BUILD_ID>/`.
   - Stamps `index.html` (`<meta name="runanalyzer-build-id" content="<BUILD_ID>">` and `v/<BUILD_ID>/...` asset links), `manifest.json` (versioned icon paths for both `"purpose": "any"` and full-bleed `"purpose": "maskable"` 192x192/512x512 Android adaptive icons while keeping `"start_url": "."` and omitting `"orientation"` so installed Android Chrome WebAPKs stay on `SCREEN_ORIENTATION_UNSPECIFIED` and obey OS portrait/landscape rotation lock), and `version.json` (`"build_id":"<BUILD_ID>"`).
   - Places a self-healing legacy shim at `/flutter_bootstrap.js` so pre-migration browsers holding an older cached `index.html` automatically trigger a one-time cache-busted reload.
2. **Custom Flutter Web Bootstrap (`web/flutter_bootstrap.js`)**:
   - Reads `<meta name="runanalyzer-build-id">` at runtime and configures `_flutter.loader.load({ config: { entrypointBaseUrl: 'v/<BUILD_ID>/', assetBase: 'v/<BUILD_ID>/', ... } })` (and `canvasKitBaseUrl` when local CanvasKit is enabled). Falls back seamlessly to unversioned root paths in local dev builds where `__BUILD_ID__` is unstamped.
3. **Strict Nginx Caching Split (`nginx.conf`)**:
   - `location ^~ /v/`: `try_files $uri =404;` with `Cache-Control: public, max-age=31536000, immutable` (never falls back to `index.html` on missing old-build assets; 404 responses are never cached as immutable).
   - `index.html`, `version.json`, `manifest.json`, `flutter_service_worker.js`, legacy `/flutter_bootstrap.js`, and SPA fallback routes (`location /`): strictly non-cacheable (`Cache-Control: no-store, no-cache, must-revalidate, proxy-revalidate, max-age=0`, `Pragma: no-cache`, `Expires: 0`).
   - Enables `gzip` compression for JS, JSON, CSS, SVG, HTML, and WASM payloads.
4. **Client-Side Stale-Build Reload Guard (`web/index.html`)**:
   - Fetches `version.json?_=<timestamp>` with `cache: 'no-store'` on initial load and on `pageshow` (`event.persisted` bfcache restores), and hooks `<script onerror>` on `flutter_bootstrap.js`.
   - If the deployed `build_id` differs from `<meta name="runanalyzer-build-id">` (or bootstrap fails to load), unregisters any legacy service workers, purges Cache Storage entries, and triggers a loop-safe (`sessionStorage`-guarded) cache-busted reload via `window.location.replace(...)` (cleaning up the `_cb` query param after load).


---

## 10. Sprint 6 (`v1.5 Evolution`) Architecture — Full Mobile & Responsive Web UI (`US-31` – `US-36`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-31` (Viewport Hygiene, Responsive App Shell, Adaptive `TopControlBar` & Scrolling `ActivityBanner`), `US-32` (Responsive `ProfileManagerModal`), `US-33` (Unified Touch-First Scientific Bottom Sheets), `US-34` (Responsive `ActivityTrimPanel`, Touch-Ergonomic `LapEditorTrack` & Dedicated `EditLapsSheet`), `US-35` (Responsive Tiers 1–3, Chart 1–7A Mobile Readability & Chart 1 Y-Axis Inversion Fix), `US-36` (Tier 4 Frozen `SPLIT` Column, Multi-Viewport Zero-Overflow Test Suite & Golden PNGs `19`–`24`).

### 10.1 Pragmatic Responsive Breakpoint System (`lib/ui/common/responsive.dart`)

To eliminate scattered viewport magic numbers across 18 UI widgets while staying strictly KISS/YAGNI (zero external responsive packages), introduce a tiny, allocation-free helper class **`Responsive`** in `lib/ui/common/responsive.dart` backed by `MediaQuery.sizeOf(context)` (preventing unnecessary widget rebuilds when soft-keyboard `viewInsets` animate):

- **Canonical Constants**:
  - `static const double mobileBreakpoint = 600.0;` (`Mobile`: `width < 600.0`)
  - `static const double compactBreakpoint = 768.0;` (`Compact` headers/cards: `width < 768.0`)
  - `static const double profileModalDesktopMinWidth = 900.0;` (preserves exact `860×620` Master-Detail `Dialog` on `>= 900 px`, including Golden `07` at `1000×800`)
  - `static const double desktopBreakpoint = 1024.0;` (`Tablet / Landscape Phone`: `600.0 <= width < 1024.0`; `Desktop`: `width >= 1024.0`)
- **Static Query Helpers**:
  - `static double widthOf(BuildContext context) => MediaQuery.sizeOf(context).width;`
  - `static bool isMobile(BuildContext context) => widthOf(context) < mobileBreakpoint;`
  - `static bool isTablet(BuildContext context) => widthOf(context) >= mobileBreakpoint && widthOf(context) < desktopBreakpoint;`
  - `static bool isDesktop(BuildContext context) => widthOf(context) >= desktopBreakpoint;`
  - `static bool isCompact(BuildContext context) => widthOf(context) < compactBreakpoint;`
  - `static bool useTouchSheets(BuildContext context) => widthOf(context) < desktopBreakpoint;`
  - `static EdgeInsets pagePadding(BuildContext context)`:
    - `isMobile`: `EdgeInsets.symmetric(horizontal: 12, vertical: 12)`
    - `isTablet`: `EdgeInsets.symmetric(horizontal: 16, vertical: 14)`
    - `isDesktop`: `EdgeInsets.symmetric(horizontal: 20, vertical: 16)` *(100% identical to v1.4.2 desktop)*
  - `static EdgeInsets cardBodyPadding(BuildContext context)`:
    - `isMobile`: `EdgeInsets.all(12)` *(reclaims `+8 px` horizontal chart plot width on `375 px`)*
    - `>= 600 px`: `EdgeInsets.all(16)` *(preserves v1.4.2 desktop)*

---

### 10.2 Viewport Hygiene, Responsive Shell, `TopControlBar` & `ActivityBanner` (`US-31`)

1. **Web Viewport & Safe-Area Hygiene (`web/index.html`)**:
   - Update `<meta name="viewport">` to include `viewport-fit=cover`.
   - Add `<meta name="color-scheme" content="dark">`, `<meta name="theme-color" content="#0b0f19">`, and `html { color-scheme: dark; background-color: #0b0f19; height: 100%; }` matching `LabTheme.background`, paired with `"theme_color": "#0b0f19"` / `"background_color": "#0b0f19"` in `web/manifest.json` and `color: LabTheme.background` on `MaterialApp` (`lib/main.dart`) so Flutter Web's `setApplicationSwitcherDescription` never overwrites `<meta name="theme-color">` with `LabTheme.primaryCyan` (`#0EA5E9`) and Android WebAPKs render uniform `#0b0f19` top status and bottom gesture navigation bars.
   - Update `#loading-indicator` height to `height: 100vh; height: 100dvh;` (progressive fallback for mobile Safari/Chrome dynamic address bars).
2. **`DashboardScreen` (`lib/ui/dashboard_screen.dart`)**:
   - Wrap `Scaffold.body` in `SafeArea(child: Stack(children: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, ...), ...]))`.
   - **All Viewports (`v1.7.2` / `US-50`)**: `ActivityBanner` is mounted unconditionally **inside** the main `SingleChildScrollView` as the top edge-to-edge child immediately above `Padding(padding: Responsive.pagePadding(context), child: Column(...))` so it scrolls naturally (non-sticky) across mobile, tablet, and desktop viewports while maximizing vertical reading space for Tiers 1–4.
   - **Responsive Empty State (`_buildEmptyState(BuildContext context, AppStrings s)`)**:
     - Reduces outer scroll padding (`EdgeInsets.symmetric(horizontal: 12, vertical: 16)`) and card inner padding (`EdgeInsets.symmetric(horizontal: 16, vertical: 24)`) on `< 600 px`.
     - Ensures `empty_state_upload_button`, `empty_state_sample_long_run`, and `empty_state_sample_threshold` have `minimumSize: const Size(0, 44)` touch targets.
3. **Adaptive `TopControlBar` (`lib/ui/header/top_control_bar.dart`)**:
   - **Desktop (`>= 1024 px`)**: Preserves the exact existing single-row `Row` layout untouched.
   - **Mobile & Tablet (`< 1024 px`)**: Renders a compact 2-row `Column` (`padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16, vertical: 8)`):
     - **Row 1**: Compact Brand Logo (`Icons.show_chart` + `s.appTitle`; hides `s.appSubtitle` on `< 440 px` to prevent crowding) + `Spacer()` + compact `EN | IT` pill + compact `Upload`/`Carica` button (`padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6)`) + Profile Manager `IconButton` (`constraints: BoxConstraints(minWidth: 36, minHeight: 36)`).
     - **Row 2 (`SizedBox(height: 6)`)**:
       - When `act == null`: Full-width active `RunnerProfile` dropdown (`isExpanded: true`).
       - When `act != null`:
         - `Row` pairing `Expanded(child: _buildProfileDropdown(isCompact: true))` + `SizedBox(width: 8)` + `Expanded(child: _buildRunTypeDropdown(isCompact: true))` (both using `isExpanded: true` and `overflow: TextOverflow.ellipsis`).
         - Immediately below on `< 600 px` (or inline on `600–1023 px`), a compact `Wrap(spacing: 6, runSpacing: 4)` renders the full localized `autoDetectedBadge` / `manualOverrideBadge` pill (crucial for long Italian strings such as `"Rilevato Automaticamente"` / `"Selezionato Manualmente"`) + optional `resetToAuto` link, guaranteeing **zero `RenderFlex` overflow at `375 px` in both `EN` and `IT`**.
4. **Full-Width Overflow-Proof `ActivityBanner` (`lib/ui/header/activity_banner.dart`, updated `v1.7.2` / `US-50`)**:
   - Enforces `width: double.infinity` and `LayoutBuilder`-driven responsive padding (`horizontal: 12, vertical: 10` on `< 600 px`; `horizontal: 16, vertical: 12` on `600–1023 px`; `horizontal: 20, vertical: 14` on `>= 1024 px`).
   - On wide viewports (`>= 1024 px`), splits session identity (left `Expanded(Wrap)`) from hardware sensor badges (right-aligned `ConstrainedBox(Wrap)`), separated by a `1 px` `LabTheme.border` divider from a full-width proportional-flex `Row` (`ValueKey('activity_banner_wide_metrics_row')`) of dark-lab macro metric tiles (`FittedBox(fit: BoxFit.scaleDown)` values).
   - Wraps `Text` inside `_sensorBadge`, workout name pill, and filter summary pill in `Flexible(child: Text(..., overflow: TextOverflow.ellipsis, maxLines: 1))`.
   - On `< 1024 px`, keeps the compact wrapped callout ribbon (`spacing: 14/20`, `runSpacing: 8/10`) with zero overflow.
5. **Sprint 6 Localization Keys (`lib/l10n/app_strings.dart`)**:
   - Add all 9 canonical bilingual (`en`/`it`) keys from PRD §10.4 / Domain Guidelines §9.5: `mobileChartSwipeLapsHint(int count)`, `mobileTableScrollMetricsHint`, `mobileExplorerTouchHint`, `mobileEditLapsBtn`, `mobileEditLapsTitle`, `mobileSplitLapBtn`, `mobileMergeNextBtn`, `mobileLapEditorHintBar`, `mobileSheetCloseBtn`.

---

### 10.3 Responsive `ProfileManagerModal` (`US-32`)

Upgrade `lib/ui/header/profile_manager_modal.dart` while keeping the exact constructor signature `ProfileManagerModal({required AppController controller})` and `showDialog` invocation compatible across `TopControlBar` and Golden Test `07`:

1. **Desktop Parity (`screenWidth >= 900.0`)**:
   - Preserves the exact `860 × 620` side-by-side Master-Detail `Dialog` (clamping height via `math.min(620.0, screenSize.height - 48.0)` so short landscape windows never overflow).
2. **Mobile / Tablet Adaptive Sheet (`screenWidth < 900.0`)**:
   - Renders a viewport-bounded `Dialog` (`insetPadding: EdgeInsets.all(isMobile ? 8 : 16)`) wrapped in `SafeArea` with `AnimatedPadding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), ...)` so opening the mobile soft keyboard scrolls form fields smoothly above the keyboard without clipping.
   - **Header**: `Icon` + `Expanded(Text(s.profileModalTitle, maxLines: 2, overflow: TextOverflow.ellipsis))` + `Close` `IconButton`; when `widget.controller.rawActivity != null`, renders `Import from FIT` as a compact button in the header (on `>= 520 px`) or cleanly in the top toolbar strip below the header (on `< 520 px`) so `375 px` never overflows.
   - **Top Profile Picker Strip** (replaces `250 px` left sidebar): Horizontal `SingleChildScrollView(scrollDirection: Axis.horizontal)` of selectable dark-lab profile chips (name + weight + green active indicator) paired with a compact `+ New` button (`s.newProfileBtn`).
   - **Responsive Form Grid (`_buildResponsiveFieldGrid`)**: Uses `LayoutBuilder` over form width:
     - `>= 520 px`: single horizontal `Row` (preserves desktop 3-col Anthropometrics & 4-col Physiological Anchors).
     - `300 – 519 px`: clean **2-column** `Row` pairs (`10 px` gap).
     - `< 300 px`: **1-column** stacked `Column`.
   - **Wrapped Action Bar**: Uses `Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center)` for `Save & Apply Live`, `Duplicate`, and `Delete` (preserving 100% `US-14` live-reanalysis reactivity).

---

### 10.4 Unified Touch-First Scientific Bottom Sheets (`US-33`, Domain §9.3)

Refactor `lib/ui/common/metric_tooltip.dart` around a single DRY helper while preserving 100% of desktop `US-13` pointer-transparent hover semantics:

1. **Shared Helper `showScientificBottomSheet`**:
   ```dart
   Future<void> showScientificBottomSheet({
     required BuildContext context,
     required Widget content,
     required AppLocale locale,
   })
   ```
   - Presents `showModalBottomSheet<void>(isScrollControlled: true, useSafeArea: true, backgroundColor: const Color(0xFF141923), shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16)), side: BorderSide(color: LabTheme.primaryCyan.withOpacity(0.45), width: 1.2)))`.
   - Caps height at `MediaQuery.sizeOf(ctx).height * 0.85` with a top drag handle (`36×4 px`), a top-right `Close` / `Chiudi` button (`ValueKey('scientific_sheet_close_btn')`, `s.mobileSheetCloseBtn`), and `Flexible(child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(16, 4, 16, 20), child: content))`.
   - Dismissible via swipe-down, tap-outside scrim, or `Close` / `Chiudi` button.
2. **Card Reuse with Zero-Truncation §9.3 Fidelity**:
   - Add `final bool isBottomSheet;` (default `false`) to `_SimpleMetricTooltipCard`, `_KpiMetricTooltipCard`, `ScientificTooltipCard`, and `ChartReadingGuideCard`.
   - `isBottomSheet == false` (Desktop hover): Retains exact v1.4.2 hover styling (`OverlayPortal` + `IgnorePointer(ignoring: true)`), clamping popover width safely via `math.min(340.0 / 360.0, MediaQuery.sizeOf(context).width - 32.0)`.
   - `isBottomSheet == true` (Touch sheet): Renders full width (`double.infinity`) with flat styling (no nested card border/shadow) and **100% verbatim retention** of Header + Formula, Section 1, Section 2, and Section 3 (all 3 dynamic zones `Optimal`/`Monitor`/`Action Needed` + `Calibration Drivers`, or `Target & Interpretation`).
3. **Dual-Input Triggering across All 3 Widgets (`MetricTooltip`, `ScientificHeaderTooltip`, `ChartInfoTooltip`)**:
   - On `Responsive.useTouchSheets(context)` (`< 1024 px`), wraps the child in `GestureDetector(behavior: HitTestBehavior.opaque, onTap: () { _portalController.hide(); showScientificBottomSheet(...); })` — registering **only** `onTap` (never drag recognizers) so vertical/horizontal scrolling is never intercepted.
   - Keeps `MouseRegion` active so desktop (`>= 1024 px`) and mouse-attached tablets retain non-blocking hover popovers (`US-13`).
4. **Subtle Mobile Tap Cue**:
   - On `< 1024 px`, `KpiCardsGrid._kpiCard` and `HealthScorePanel` (overall & pillar gauges) render a compact cyan `ⓘ` cue (`fontSize: 10`, `0.75` opacity) signaling tappability cleanly.

---

### 10.5 Responsive Trim & Lap Editor, Touch Action Sheet & `EditLapsSheet` (`US-34`)

1. **Responsive `ActivityTrimPanel` (`lib/ui/header/activity_trim_panel.dart`)**:
   - **Header (`Responsive.isCompact(context)`, `< 768 px`)**: Stacks vertically: Top `Row` with cut icon + `Expanded(Wrap(title + badges))` + `trim_panel_toggle_btn`, followed by a dedicated `Wrap(spacing: 6, runSpacing: 6)` action bar containing `FIT Laps`, `Auto 1 km`, **`Edit Laps` (`ValueKey('edit_laps_btn')`)**, `Apply Phase Trim` (conditional), and `View Full Activity` (conditional). Desktop (`>= 768 px`) retains the single-row header with `Edit Laps` seamlessly included.
   - **Heuristic Suggestion Banner (`< 600 px`)**: Stacks `Apply Suggested Trim` & `Dismiss` (`Wrap`) underneath the rationale text.
   - **3-Part Numeric Readout Bar (`< 600 px`)**: Places highlighted `Analyzed Core Block` full-width on top, and `Start Trim` / `End Trim` in a `50% / 50%` `Row` below (`>= 600 px` preserves existing 3-column `Row`).
2. **Touch-Ergonomic `LapEditorTrack` (`lib/ui/header/lap_editor_track.dart`)**:
   - Responsive lane geometry (still sharing `_kTrackHorizontalInset = 14.0` pixel-for-pixel across all 3 bands):
     - Top Lane height: `isMobile ? 44.0 : 32.0`
     - Middle Sparkline Band height: `72.0`
     - Bottom `RangeSlider` Lane height: `isMobile ? 40.0 : 32.0` (`enabledThumbRadius: isMobile ? 9.5 : 7.5`)
     - Pin hit radius passed into `_findHitMarkerIndex`: `useTouch ? 22.0 : 11.0`
   - **Touch Bottom Action Sheet**: On `Responsive.useTouchSheets(context)` (`< 1024 px`), attaches `onLongPressStart` and `onTapUp` (which fires only when not dragging a pin) on both `lap_editor_top_lane` and `lap_editor_middle_band` to invoke `_openTouchActionSheet(context, localDx, baseLaps, innerWidth)` (`showModalBottomSheet` exposing the exact parity actions: `Remove Marker (Merge Lap X & Y)` + Left/Right phase chip selectors when hitting an interior marker, or `Add Lap Marker Here ({Km} km)` + target lap phase chip selector when tapping a segment). Desktop right-click `onSecondaryTapDown` -> `showMenu` remains 100% unchanged.
   - **Dynamic Hint Bar**: Renders `s.mobileLapEditorHintBar` on `< 1024 px` and preserves `s.lapEditorHintBar` on `>= 1024 px`.
3. **New Dedicated `EditLapsSheet` (`lib/ui/header/edit_laps_sheet.dart`)**:
   - Exported helper `Future<void> showEditLapsSheet(BuildContext context, AppController controller)` opening a dark-lab `showModalBottomSheet` (`isScrollControlled: true`, `useSafeArea: true`, max height `88%`).
   - Built inside `ListenableBuilder(listenable: controller, ...)` so mutations reflect live without closing the sheet.
   - **Header & Quick Toolbar**: Drag handle, `s.mobileEditLapsTitle`, live `lapSourceBadge`, `s.mobileSheetCloseBtn`, plus `FIT Laps`, `Auto 1 km`, and conditional `Apply Phase Trim` buttons.
   - **Scrollable Full-Run Lap List (`ListView.separated`)**: For each `EditableLap` (`Lap 1 .. Lap K`):
     - Displays `Lap N`, raw span (`start – end km`), length (`X.XX km`), and subtle dimmed badge if outside current trim window.
     - Thumb-friendly 5-phase color-coded pill selector (`Warm-Up`, `Active`, `Rest`, `Cool-Down`, `Unstructured`) calling `controller.setLapPhase(lap.lapIndex, phase)`.
     - **Split at Midpoint** button (`ValueKey('edit_laps_split_${lap.lapIndex}')`, `s.mobileSplitLapBtn`): computes `mid = (lap.startDistanceM + lap.endDistanceM) / 2.0`; enabled iff `lap.distanceM >= 100.0` (`2 * LapEditorService.minLapDistanceM`) and `const LapEditorService().canAddMarkerAt(laps, mid)`; calls `controller.addLapMarker(mid)`.
     - **Merge with Next** button (`ValueKey('edit_laps_merge_${lap.lapIndex}')`, `s.mobileMergeNextBtn`): shown for `index < laps.length - 1`; calls `controller.removeLapMarker(index)`.
   - **Domain Invariant Guarantee**: Delegates 100% of mutations to `AppController`, preserving every §8.1–8.3 invariant (zero-gap partition, `50.0 m` guardrail, dominant-segment phase inheritance, zero forced trim-slider jumps, session-only memory, real-time sync across Tiers 1–4).

---

### 10.6 Responsive Tiers 1–3, Chart Readability (`Charts 1–7A`) & Chart 1 Axis Fix (`US-35`, Domain §9.1–9.2)

1. **Responsive `SectionCard` (`lib/ui/common/section_card.dart`)**:
   - On `Responsive.isCompact(context)` (`< 768 px`): renders `tierBadge` + wrapping `title` (`maxLines: 2`) + `subtitle` on the left with `ChartInfoTooltip` on the top-right; places `trailing` (if non-null) in a dedicated full-width sub-row (`SizedBox(height: 8)`) directly below the title row. Uses `Responsive.cardBodyPadding(context)` when default padding is supplied. Desktop (`>= 768 px`) stays 100% unchanged.
2. **Tier 1 Responsive Ergonomics**:
   - **`HealthScorePanel`**: Renders the 4 pillars as a **2×2 grid** (`Column` of two `Row`s with `Expanded` pillar tiles) when `constraints.maxWidth < 520` (preserves 4-across `Row` on `>= 520 px`).
   - **`KpiCardsGrid`**: Sets `crossAxisCount = constraints.maxWidth > 950 ? 4 : (constraints.maxWidth >= 340 ? 2 : 1)` with `spacing: isMobile ? 8 : 12`. On `< 600 px`, uses compact card layout (`padding: 10`, title + subtle `ⓘ` on Row 1, value at `15.5 px` on Row 2, `StatusBadge` + `subValue` cleanly below) so both English and Italian 2-column cards never clip or overflow at `375 px`.
   - **`VirtualCoachPanel`**: Wraps `_strengthBadge` text inside `Flexible(child: Text(..., softWrap: true))`.
3. **Chart 1 (`lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`)**:
   - **Externalized Series Legend (§9.1.1)**: Removes top-center canvas legend (`tpLegend`); renders a `Wrap(spacing: 14, runSpacing: 4, alignment: WrapAlignment.center)` above the canvas displaying solid primary / dashed secondary swatches + track names, plus `s.mobileExplorerTouchHint` on `< 1024 px`. Adds `runSpacing: 6` to `trailing` `Wrap`.
   - **Pure Testable Axis Helpers & §9.2 Scientific Fix**:
     - `ExplorerAxisBounds computeExplorerPrimaryAxisBounds(ExplorerTrackType trackType, List<double> validValues)`: for `gctBalance`, expands bounds to `min = math.min(rawMin, 49.5)` and `max = math.max(rawMax, 50.5)` so `50.0%` always lies within the primary scale; for all other tracks, uses `[rawMin, rawMax]`.
     - `(String topLabel, String bottomLabel) formatExplorerPrimaryAxisLabels(ExplorerTrackType trackType, double minPrimary, double maxPrimary)`: returns `(_formatPace(minPrimary), _formatPace(maxPrimary))` for `paceGap` (faster pace at top), and **`(maxPrimary.toStringAsFixed(1), minPrimary.toStringAsFixed(1))`** for all 6 non-pace tracks (`heartRate`, `powerRe`, `cadenceStep`, `gctFlight`, `stiffnessVo`, `gctBalance`).
     - **`gctBalance` `50%` Reference Line**: Plots the dashed horizontal `50.0%` reference line directly on the shared primary scale (`y50 = h * 0.12 + (1.0 - (50.0 - minVal) / range) * (h * 0.72)`) with a right-aligned `'50.0%'` label, bypassing the independent secondary min/max loop.
   - **Touch Crosshair Scrubbing (`US-35`)**: Wraps canvas in `GestureDetector(onTapDown: ..., onHorizontalDragStart: ..., onHorizontalDragUpdate: ...)` inside `MouseRegion` — deliberately omitting `onVerticalDrag*` / `onPan*` so vertical page scrolling is never hijacked. Responsive height: `isMobile ? 230.0 : 280.0`.
   - **Responsive `L*` Decluttering Guard**: Passes `isCompactWidth: constraints.maxWidth < 600.0` to `_ExplorerChartPainter`, applying `minTagClearance = isCompactWidth ? 36.0 : 28.0` at `y = 22.0` with `>= 44.0 px` left/right safe margins.
4. **Shared Adaptive Bar Chart Geometry (`lib/ui/common/chart_layout.dart`) for Charts 3 & 4 (§9.1.2)**:
   - Pure, unit-testable `AdaptiveBarLayout computeAdaptiveBarLayout({required int count, required double viewportWidth, required bool isMobile, double desktopSideMargin = 24.0})`:
     - `sideMargin = isMobile ? 14.0 : desktopSideMargin`, `minBarWidth = 7.0`, `minGap = 2.0`, `minPitch = 9.0`, `scrollBarWidth = 10.0`, `scrollGap = 3.0` (`scrollPitch = 13.0 px/split`).
     - If `2 * sideMargin + count * minPitch - minGap <= viewportWidth`: `needsScroll = false`, `canvasWidth = viewportWidth`, `gap = isMobile ? (count > 12 ? 2.5 : 4.0) : 4.0`, `barWidth = math.max(minBarWidth, ((viewportWidth - 2 * sideMargin) - math.max(0, count - 1) * gap) / count)`.
     - Else: `needsScroll = true`, `barWidth = 10.0`, `gap = 3.0`, `canvasWidth = math.max(viewportWidth, 2 * sideMargin + count * barWidth + math.max(0, count - 1) * gap)`.
     - Guarantees clinical invariant `sideMargin + count * barWidth + (count - 1) * gap + sideMargin <= canvasWidth + 0.01` (zero late-run $T_3$ bar clipping).
   - **Chart 3 (`GaitDutyRibbonChart`) & Chart 4 (`GctAsymmetryChart`)**: Wrap `CustomPaint` in `SingleChildScrollView(scrollDirection: Axis.horizontal)` whenever `layout.needsScroll == true` with localized swipe hint `s.mobileChartSwipeLapsHint(splits.length)`; convert Chart 3 legend `Row` to `Wrap`; scale Chart 3 ORI dot radius to `isMobile ? 2.5 : 3.5`; stack Chart 4's top Bilateral Balance summary (`LEFT FOOT` + `RIGHT FOOT` row above centered `StatusBadge`) on `< 600 px` and add subtle `L`/`R` polarity markers at the `50.0%` center line; ensure X-axis `L*` labels preserve both first (`0`) and last (`n - 1`) lap anchors with `>= 5.0 px` clearance.
5. **Charts 2, 5, 6 & 7A**:
   - **Chart 2 (`StiffnessScatterChart`)**: Adds `runSpacing: 6` to `trailing` `Wrap`.
   - **Chart 5 (`AerobicDecouplingChart`)**: Converts `trailing` `Row` and bottom legend `Row` to `Wrap`.
   - **Chart 6 (`PaceBucketProfileChart`)**: On `constraints.maxWidth < 480`, uses `height: 245`, `sideMargin: 16`, and paints X-axis bucket labels rotated `-40°` (`-40 * math.pi / 180.0`) with `>= 4.0 px` horizontal pitch guard (thinning to every 2nd bucket preserving first/last if pitch `< 26 px`, or horizontal scrolling at `48 px/bucket` if `n * 44 + 32 > w`). Fixes `shouldRepaint` to compare `buckets` and `isCompact`.
   - **Chart 7A (`FatigueDriftRadarChart`)**: Converts bottom legend `Row` to `Wrap`; sets mobile canvas height to `250.0 px`; implements §9.1.4 **Quadrant-Aware Outer Vertex Anchoring** (`sideBudget = isMobile ? 76.0 : 96.0`, `radius = math.min((w/2) - sideBudget, (h/2) - 28).clamp(48.0, 90.0)`, top/bottom centered above/below vertex, right vertices left-aligned at `pt.dx + 8` bounded to right edge, left vertices right-aligned at `pt.dx - 8` bounded to left edge, `maxLines: 2` soft wrap). Fixes `shouldRepaint` field comparison.

---

### 10.7 Tier 4 Frozen `SPLIT` Column (`US-36`, Domain §9.4) & Verification Suite (`19`–`24`)

1. **Frozen Column 1 (`SPLIT`) in `SplitsHeatmapTable` (`lib/ui/tier4_splits/splits_heatmap_table.dart`)**:
   - Upgrade to `StatefulWidget` owning a single `ScrollController _horizontalScrollController` (disposed cleanly) for a visible horizontal `Scrollbar(thumbVisibility: true)`.
   - Convert `SectionCard.trailing` `Row` to `Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center)`.
   - Lock exact shared geometry constants across both tables so vertical alignment never drifts across all `N` rows:
     - `static const double _kHeadingRowHeight = 40.0;`
     - `static const double _kDataRowHeight = 52.0;` (`dataRowMinHeight == dataRowMaxHeight == 52.0`)
     - `static const double _kFrozenColWidth = 128.0;`
   - Render optional localized swipe cue (`ValueKey('tier4_scroll_metrics_hint')`, `s.mobileTableScrollMetricsHint`) right-aligned above the table on `< 1024 px`.
   - Render `Row(crossAxisAlignment: CrossAxisAlignment.start)` containing:
     1. **Left Frozen Pane (`ValueKey('tier4_frozen_split_column')`, `width: _kFrozenColWidth`)**: Decorated with crisp right divider (`Border(right: BorderSide(color: LabTheme.borderLight, width: 1.2))`) and subtle right elevation shadow. Renders a 1-column `DataTable` for Column 1 (`SPLIT`) with `ScientificHeaderTooltip(spec: tooltips.first)` and `_buildSplitCell(sp, s)` inside `SizedBox(width: _kFrozenColWidth - 16)`. Inside `_buildSplitCell`, use a compact `Wrap(spacing: 4, runSpacing: 2)` for `Lap N` + Phase pill + tappable `Partial` `MetricTooltip` badge above `$startKm – $endKm km` so even `Lap 29 + Active + Partial` fits cleanly inside `128 px` with zero horizontal overflow.
     2. **Right Horizontally Scrollable Pane (`Expanded`)**: `Scrollbar` + `SingleChildScrollView(key: const ValueKey('tier4_metrics_scroll_view'), scrollDirection: Axis.horizontal)` wrapping a 17-column `DataTable` (`DIST` through `ORI`, Columns 2–18) with identical `_kHeadingRowHeight` / `_kDataRowHeight` and all 17 `ScientificHeaderTooltip` headers + 15 heatmap columns intact.
2. **Sprint 6 Unit, Counter-Test & Multi-Viewport Overflow Test Suite**:
   - **`test/unit/responsive_charts_test.dart` (new)**:
     - Chart 1 primary Y-axis label ordering across all 7 `ExplorerTrackType` tracks (`paceGap` faster-on-top vs 6 non-pace max-on-top).
     - Chart 1 `gctBalance` counter-test proving bounds expand to include `[49.5, 50.5]` and `50.0%` reference line never pins to the bottom edge.
     - Charts 3 & 4 `computeAdaptiveBarLayout` verification proving `29` laps on `327 px` activates `needsScroll == true`, `barWidth >= 7.0`, `pitch >= 12.0`, and zero right-edge clipping (`sideMargin + N*w + (N-1)*g + sideMargin <= canvasWidth + 0.01`), while `7` laps fits without scrolling.
   - **`test/widget/mobile_responsive_widget_test.dart` (new)**:
     - Multi-viewport zero-overflow harness capturing `FlutterError.onError` across **`375×812`**, **`812×375`**, **`768×1024`**, and **`1440×900`** for Empty State, `24915433799.zip` (29 laps), and `25271317917.zip` (4x1600m) in both **`EN`** and **`IT`**.
     - Interaction & counter-tests: scrolling vs pinned `ActivityBanner` placement (`< 1024` vs `>= 1024`), touch bottom sheets for `MetricTooltip` / `ChartInfoTooltip` / `ScientificHeaderTooltip` (verifying 3-zone text & `Close`/`Chiudi`), mobile `ProfileManagerModal` zero-overflow & live weight reactivity, `EditLapsSheet` split / disabled `< 100 m` split counter-test / merge / phase edit with zero slider jump, long-press track touch bottom action sheet, Chart 1 touch crosshair scrubbing, and Tier 4 frozen `SPLIT` column staying fixed (`dx` invariant) during horizontal scroll of `tier4_metrics_scroll_view`.
3. **Sprint 6 Responsive Golden Screenshot Suite (`19`–`24`) in `test/goldens/dashboard_screenshots_test.dart`**:
   - Preserves existing desktop PNGs `01`–`18` regression-free and adds 6 Sprint 6 PNGs emitted automatically by `./scripts/generate-reports.sh` inside Docker:
     - `19-sprint6-mobile-portrait-empty-and-header.png` (`390×844`)
     - `20-sprint6-mobile-portrait-tier1-trim-coach.png` (`390×1480` showcasing scrolling `ActivityBanner`, responsive `ActivityTrimPanel`, 2×2 Pillars, 2-col KPIs, Virtual Coach at exact `390 px` mobile width)
     - `21-sprint6-mobile-portrait-charts-tier2-tier3.png` (`390×1680` on `24915433799.zip` 29 laps: Chart 1 fixed Y-axis + external legend, Charts 3 & 4 scrollable with zero clipping, Chart 6 rotated labels, Chart 7A quadrant-anchored radar)
     - `22-sprint6-mobile-portrait-tier4-frozen-and-sheet.png` (`390×844` showing Tier 4 frozen `SPLIT` column scrolled horizontally + tap-triggered 3-zone Scientific Bottom Sheet)
     - `23-sprint6-mobile-edit-laps-and-profile-sheets.png` (side-by-side dual `MediaQuery(size: Size(390, 844))` frames in Italian `IT`: `EditLapsSheet` on left + Mobile `ProfileManagerModal` on right)
     - `24-sprint6-mobile-landscape-and-tablet.png` (stacked dual `MediaQuery` frames: `812×375` mobile landscape on top + `768×1024` tablet below)

---

## 11. Sprint 7 (`v1.6 Evolution`) Architecture — Lap & Phase Filter Editor & Non-Contiguous Biomechanics (`US-37` – `US-42`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-37` (Canonical 5-Group `PhaseFilterGroup`, Present-Only Filter Chips, `D1`/`D2`/`D3` Smart Defaults & Guardrails), `US-38` (2-Lane `Lap & Phase Filter Editor`, Trim Sliders Removed, Dimmed/Hatched Track & Hybrid Per-Lap Overrides), `US-39` (Repurposed Heuristic Warm-Up / Cool-Down → Editable Consolidated Phase Laps), `US-40` (Discontinuity-Safe Non-Contiguous `ActivityAnalyzer`, `RunTypeDetector`, `G_eff`, `Work-Bout Pa:Hr` & Concatenated `BFDI`), `US-41` (Unified Non-Contiguous Discontinuity Rendering Across Charts 1–7B & Updated Guides), `US-42` (Dual-Fixture Diagnostic Report, Full Docker Regression Suite & Golden PNGs `25`–`30`).

---

### 11.1 Pure-Dart Domain Models & Legacy Trim Removal (`US-37`, `US-38`, `US-39`)

Sprint 7 eliminates continuous start/end trim ranges (`ActivityTrimRange`, `TrimMode`) and mid-lap `Partial` cuts completely — leaving zero dead trim abstractions in `lib/domain/`. All models remain 100% Pure Dart (zero Flutter UI imports) and immutable.

#### 11.1.1 File Layout & Migration Map

| Action | File Path | Purpose |
| :--- | :--- | :--- |
| **CREATE** | `lib/domain/models/lap_filter_state.dart` | `PhaseFilterGroup`, `LapFilterState`, `PhaseGroupSummary`, `ExclusionDiscontinuity`, `ContiguousBlock`, `SlicedRecordEntry`, `FilteredActivitySlice`, `FilterGuardrailReason`, `FilterMutationResult` |
| **CREATE** | `lib/domain/models/heuristic_phase_detection.dart` | Replaces `activity_trim.dart`: `HeuristicConfidence`, `HeuristicSignalReason`, `ResolvedRawLap`, `FullRunSparklinePoint`, `HeuristicPhaseSuggestion`, `PreparedRawActivity` |
| **CREATE** | `lib/domain/services/heuristic_warmup_detector.dart` | Replaces `trim_detector_service.dart`: retains `resolveRawLapBoundaries`, `computeRawTotals`, and verbatim §7.2 30 s `GAP + HR` estimator + Anti-Fatigue Guard |
| **CREATE** | `lib/domain/services/activity_phase_filter_service.dart` | Pure-Dart filter & slicing engine (`defaultSelectedPhases`, `togglePhaseGroup`, `toggleLapOverride`, `applyPhaseMutationCoupling`, `shiftOverridesAfterSplit`/`Merge`, `computePhaseSummaries`, `sliceActivity`) |
| **DELETE** | `lib/domain/models/activity_trim.dart` | Superseded by `lap_filter_state.dart` + `heuristic_phase_detection.dart` |
| **DELETE** | `lib/domain/services/trim_detector_service.dart` | Superseded by `heuristic_warmup_detector.dart` + `activity_phase_filter_service.dart` |
| **MODIFY** | `lib/domain/models/sample_point.dart` | Add `lapIndex`, `segmentId`, `rawElapsedSec`, and `filteredDistanceM`/`filteredElapsedSec` aliases |
| **MODIFY** | `lib/domain/models/split_summary.dart` | Remove `isPartialStart`, `isPartialEnd`, `isPartial`, `originalDistanceM`; add `filteredStartDistanceM`, `filteredEndDistanceM`, `segmentId` while keeping `startDistanceM`/`endDistanceM` as **Raw Activity Distance Spans** |
| **MODIFY** | `lib/domain/models/analyzed_activity.dart` | Remove `trimRange`, `trimMode`, `trimDetection`, `isTrimmed`; add `filterState`, `includedLaps`, `includedLapSummaries`, `contiguousBlocks`, `discontinuities`, `phaseSummaries`, `rawTotalDistanceM`/`ElapsedSec`/`ActiveSec`, `preExcludedActiveSec`, `hasExcludedLeadingWarmup`, `heuristicSuggestion`, `workoutName`, `workoutTargetModality`, `decouplingSteadySamples` |
| **MODIFY** | `lib/domain/services/lap_editor_service.dart` | Remove `detectPhaseTrimRange`; add `applyHeuristicPhaseLaps` (`120.0 m` snap tolerance + single-block consolidation + `Unstructured` core preservation) |

#### 11.1.2 Core Data Contracts (`lib/domain/models/lap_filter_state.dart`)

1. **`PhaseFilterGroup`** (declared in exact canonical display order):
   ```dart
   enum PhaseFilterGroup {
     warmup,
     active,
     rest,
     cooldown,
     unstructured;

     static PhaseFilterGroup fromLapPhase(LapPhase phase) {
       switch (phase) {
         case LapPhase.warmup:
           return PhaseFilterGroup.warmup;
         case LapPhase.active:
           return PhaseFilterGroup.active;
         case LapPhase.rest:
         case LapPhase.recovery:
           return PhaseFilterGroup.rest;
         case LapPhase.cooldown:
           return PhaseFilterGroup.cooldown;
         case LapPhase.interval:
         case LapPhase.other:
         case LapPhase.unknown:
           return PhaseFilterGroup.unstructured;
       }
     }
   }
   ```
2. **`LapFilterState`** (Hybrid Two-Level Inclusion Model, §10.3):
   - `final Set<PhaseFilterGroup> selectedPhases;` (unmodifiable set)
   - `final Map<int, bool> lapInclusionOverrides;` (unmodifiable map keyed by 1-based full-run `lapIndex`: `true` = force-include, `false` = force-exclude, absent = inherit from `selectedPhases`)
   - **Single Canonical Inclusion Predicate** consumed by every domain service and UI widget:
     ```dart
     bool isIncluded(EditableLap lap) =>
         lapInclusionOverrides[lap.lapIndex] ??
         selectedPhases.contains(PhaseFilterGroup.fromLapPhase(lap.phase));
     ```
   - `bool hasOverride(int lapIndex) => lapInclusionOverrides.containsKey(lapIndex);`
3. **`PhaseGroupSummary`** (pre-computed in domain so UI chips perform zero sample scans in `build()`):
   - `group`, `totalLaps`, `includedLaps`, `totalDistanceM`, `includedDistanceM`, `activeSampleCount`
   - Getters: `isAllIncluded`, `isPartiallyIncluded`, `isNoneIncluded`, `hasActiveTelemetry` (`activeSampleCount > 0`).
4. **`ExclusionDiscontinuity` & `ContiguousBlock` & `FilteredActivitySlice`**:
   - **`ExclusionDiscontinuity`**: `afterLapIndex` ($k_r$), `beforeLapIndex` ($k_{r+1} > k_r + 1$), `skippedLapCount` ($k_{r+1} - k_r - 1$), `skippedDistanceM` ($d_{\text{start},k_{r+1}} - d_{\text{end},k_r}$), `filteredDistanceM`, `filteredElapsedSec`, `precedingSegmentId`, `followingSegmentId`.
   - **`ContiguousBlock`**: `segmentId` (1-based `1..C`), `laps`, `rawStartDistanceM`, `rawEndDistanceM`, `filteredStartDistanceM`, `filteredEndDistanceM`, `rawStartElapsedSec`, `rawEndElapsedSec`, `filteredStartElapsedSec`, `filteredEndElapsedSec`, `activeSec`, `startSampleIndex`, `endSampleIndex`.
   - **`SlicedRecordEntry`**: pairs `CleanedRecordData record` with `lapIndex`, `segmentId`, `rawDistanceM`, `rawElapsedSec`, `filteredDistanceM`, `filteredElapsedSec`.
   - **`FilteredActivitySlice`**: aggregates `fullEditableLaps`, `includedLaps`, `blocks`, `discontinuities`, `phaseSummaries`, `records`, `filteredDistanceM`, `filteredElapsedSec`, `filteredActiveSec`, `rawTotalDistanceM`, `rawTotalElapsedSec`, `rawTotalActiveSec`, `preExcludedActiveSec` ($\tau_{\text{preExcluded}}$ across $\mathcal{L}_{\text{pre}}$), `hasExcludedLeadingWarmup`, `postExcludedDistanceM` ($D_{\text{postExcluded}}$ across $\mathcal{L}_{\text{post}}$), and getters `isFiltered`, `excludedLapCount`, `excludedDistanceM`, `analyzedFraction`.
5. **Guardrail Result Types**:
   - `enum FilterGuardrailReason { none, minOneActiveLapRequired, selectedPhaseHasNoActiveTelemetry }`
   - `class FilterMutationResult { final LapFilterState filterState; final bool accepted; final FilterGuardrailReason guardrailReason; }`
6. **`SamplePoint` & `SplitSummary` Extensions**:
   - `SamplePoint` adds `final int lapIndex` (default `1`), `final int segmentId` (default `1`), `final double rawElapsedSec` (defaults to `elapsedSec`), and exposes `double get filteredDistanceM => distanceM;` and `double get filteredElapsedSec => elapsedSec;` (zero memory duplication while making raw vs. concatenated coordinates self-documenting).
   - `SplitSummary` removes `isPartialStart`, `isPartialEnd`, `isPartial`, `originalDistanceM`; retains `startDistanceM`/`endDistanceM` as **Raw Activity Distance Span** (`1.91 – 3.51 km` for Tier 4); adds `filteredStartDistanceM`, `filteredEndDistanceM` (concatenated span for Chart 1), and `segmentId` (default `1`).

---

### 11.2 `ActivityPhaseFilterService`, `HeuristicWarmupDetector` & `LapEditorService` Contracts (`US-37`, `US-38`, `US-39`)

#### 11.2.1 `ActivityPhaseFilterService` (`lib/domain/services/activity_phase_filter_service.dart`)

1. **Half-Open Ownership & `O(N + K)` Two-Pointer Record Assignment**:
   - Assigns each `CleanedRecordData r` at monotonic `r.distanceM` to at most one `EditableLap E_k` ($1 \le k \le K$):
     - For $1 \le k < K$: $d_{\text{start},k} \le r.\text{distanceM} < d_{\text{end},k}$ (with `-1e-6` guard on $k = 1$ start `0.0`).
     - For $k = K$: $d_{\text{start},K} \le r.\text{distanceM} \le d_{\text{end},K} + 1\text{e-}6$.
   - Uses a single linear cursor over sorted records so per-lap active sample counts, `phaseSummaries`, and `sliceActivity` run in $O(N + K)$ with zero nested $O(N \cdot K)$ filters.
2. **`defaultSelectedPhases` (`D1` / `D2` / `D3`, §10.1.3)**:
   - Evaluates top-to-bottom over `editableLaps` + `fullCleaned`:
     - Let $\mathcal{P}_{\text{nonEmpty}} = \{ P \in \mathcal{P}_{\text{present}} : \text{activeSamples}(P) \ge 1 \}$.
     - **Rule D1**: If `active` $\in \mathcal{P}_{\text{nonEmpty}}$ AND (`P_nonEmpty.length == 1` OR ($D_{\text{active}} \ge \max(400.0,\; 0.15 \cdot D_{\text{raw,total}})$ AND $T_{\text{active}} \ge 120.0$)) $\implies$ `LapFilterState(selectedPhases: { PhaseFilterGroup.active })`.
     - **Rule D2**: Else if `unstructured` $\in \mathcal{P}_{\text{nonEmpty}}$ AND (`warmup` $\in \mathcal{P}_{\text{present}}$ OR `cooldown` $\in \mathcal{P}_{\text{present}}$) AND ($D_{\text{unstr}} \ge \max(400.0,\; 0.15 \cdot D_{\text{raw,total}})$ AND $T_{\text{unstr}} \ge 120.0$) $\implies$ `LapFilterState(selectedPhases: { PhaseFilterGroup.unstructured })`.
     - **Rule D3**: Else $\implies$ `LapFilterState(selectedPhases: P_nonEmpty.isNotEmpty ? P_nonEmpty : P_present)` (100% unfiltered baseline invariance on `24915433799.zip` and `Auto 1 km`).
3. **Tri-State `togglePhaseGroup` (§10.3 & §10.8.1)**:
   - Strips all entries in `current.lapInclusionOverrides` belonging to laps of `group`.
   - If **all** laps of `group` were effectively included $\implies$ proposes removing `group` from `selectedPhases`; validates §10.8.1 guardrail (`_validateFilterState`):
     - If `0` laps remain included $\implies$ rejects with `FilterGuardrailReason.minOneActiveLapRequired`.
     - If $\ge 1$ lap remains included, raw activity has $> 0$ active samples, yet included laps contain `0` active running samples (e.g., user attempted to isolate a standing `Rest` phase) $\implies$ rejects with `FilterGuardrailReason.selectedPhaseHasNoActiveTelemetry`.
   - If **none** OR **partial** laps of `group` were included $\implies$ adds `group` to `selectedPhases` (selecting 100% of `group` laps).
4. **Per-Lap `toggleLapOverride` (§10.3 & §10.8.1)**:
   - Computes `targetIncluded = forceInclude ?? !current.isIncluded(lap)`.
   - Canonicalizes overrides: if `targetIncluded == current.selectedPhases.contains(group)`, removes `lapIndex` from `lapInclusionOverrides`; else sets `lapInclusionOverrides[lapIndex] = targetIncluded`.
   - Runs `_validateFilterState`; blocks excluding the last qualifying active lap cleanly with `FilterGuardrailReason.minOneActiveLapRequired` (or `selectedPhaseHasNoActiveTelemetry`).
5. **Interactive Phase-Mutation Coupling `applyPhaseMutationCoupling` (§10.1.4)**:
   - Clears `mutatedLapIndex` from `lapInclusionOverrides`.
   - Prunes `pOld` from `selectedPhases` if zero laps remain in `pOld`.
   - If `pNew` was **not** present before the edit: initializes `warmup`/`cooldown`/`rest` as **excluded** (auto-including only if excluding violates §10.8.1) and initializes `active`/`unstructured` as **included**.
   - If `pNew` **was** already present: preserves `pNew`'s membership in `selectedPhases` (auto-including only if moving `Lap k` into an excluded phase would leave `0` active samples).
6. **Structural Override Key Shifting (`shiftOverridesAfterSplit` & `shiftOverridesAfterMerge`, §10.3)**:
   - **Split `Lap k` (`targetIdx = k - 1`)**: both new halves (`k` and `k + 1`) inherit `Lap k`'s effective inclusion state (recording overrides iff `effIncluded != phaseDefault`); every existing override key `j > k` shifts to `j + 1`.
   - **Merge `Lap k` & `Lap k + 1` (`markerIndex = k - 1`)**: merged `Lap k` inherits dominant segment's effective inclusion state (`right.distanceM > left.distanceM ? right : left`, tie → `left`); every override key `j > k + 1` shifts to `j - 1`; prunes any emptied phase from `selectedPhases` and enforces §10.8.1 guardrail.
7. **`sliceActivity`**:
   - Partitions `includedLaps` into maximal `ContiguousBlock`s (`k_{r+1} == k_r + 1`), emitting an `ExclusionDiscontinuity` whenever `k_{r+1} > k_r + 1`.
   - Computes concatenated coordinates per record inside block $\mathcal{B}_c$:
     - $d_{\text{filt},i} = \sum_{u < c} D_{\mathcal{B}_u} + (r.\text{distanceM} - d_{\text{blockStart},c})$
     - $\tau_{\text{filt},i} = \sum_{u < c} T_{\mathcal{B}_u} + (r.\text{elapsedSec} - t_{\text{blockStart},c})$
   - Computes `filteredDistanceM` strictly as $\sum_{E_k \in \mathcal{L}_{\text{inc}}} (d_{\text{end},k} - d_{\text{start},k})$, `filteredElapsedSec` as $\sum_c T_{\mathcal{B}_c}$, and `filteredActiveSec` summing clamped per-record `dt` strictly inside each block (first record of each block uses `dt = 1.0 s`).

#### 11.2.2 `HeuristicWarmupDetector` & `LapEditorService.applyHeuristicPhaseLaps` (`US-39`, §10.2)

1. **`HeuristicWarmupDetector` (`lib/domain/services/heuristic_warmup_detector.dart`)**:
   - Retains §7.2's exact 30-second active-bin dual-signal `GAP + HR` estimator, 2-bin hysteresis, Minimum Preserved Core Block ($\ge \max(900\text{ s}, 50\%\text{ time})$ and $\ge \max(2000\text{ m}, 50\%\text{ dist})$), and **Mandatory Anti-Fatigue Guard** verbatim, returning `HeuristicPhaseSuggestion`.
   - Retains `resolveRawLapBoundaries` and `computeRawTotals` verbatim.
2. **`LapEditorService.applyHeuristicPhaseLaps`** (`heuristicSnapToleranceM = 120.0`, `minHeuristicPhaseDistanceM = 500.0`):
   - Resolves $d^*_{\text{wu}}$ (if `suggestion.hasSuggestedWarmup`): snaps to nearest existing interior boundary $b_{\text{near}}$ iff $|d_{\text{wu}} - b_{\text{near}}| \le 120.0\text{ m}$, $b_{\text{near}} \ge 500.0\text{ m}$, and §7.2.2 core preservation holds; else splits the enclosing lap at $d_{\text{wu}}$.
   - Resolves $d^*_{\text{cd}}$ symmetrically (if `suggestion.hasSuggestedCooldown`).
   - **Single-Block Consolidation**: removes all interior markers strictly inside $(0.0,\; d^*_{\text{wu}})$ into a single `Lap 1` (`LapPhase.warmup`, `isPhaseManuallyEdited: true`), and removes all interior markers strictly inside $(d^*_{\text{cd}},\; D_{\text{raw,total}})$ into a single trailing `Lap K'` (`LapPhase.cooldown`, `isPhaseManuallyEdited: true`).
   - **Core Phase Preservation Invariant**: every lap inside $[d^*_{\text{wu}},\; d^*_{\text{cd}}]$ keeps its existing interior boundaries and original `phase` (remaining `Unstructured` — **never** promoted to `Active`).
   - Renumbers sequentially `1..K'`. On `24915433799.zip`, produces `Lap 1 (Warm-Up: 0.00–1.69 km)` + `Laps 2–29 (Unstructured: 1.69–28.90 km)` (`28/29` included = `27.21 km`).

---

### 11.3 Discontinuity-Safe Analysis Engine & Reactive `AppController` (`US-40`)

#### 11.3.1 Discontinuity-Safe `ActivityAnalyzer`, `SplitCalculator`, `RunTypeDetector` & `DurabilityEngine`

1. **`ActivityAnalyzer.analyzePrepared` (`lib/domain/services/activity_analyzer.dart`)**:
   - Accepts `PreparedRawActivity prepared`, `RunnerProfile profile`, optional `LapFilterState? filterState`, `List<EditableLap>? editableLaps`, `LapSource lapSource = LapSource.fitOriginal`, `SessionRunType? manualRunType`, `AppLocale locale = AppLocale.en`.
   - When `editableLaps == null` or `filterState == null`, defaults deterministically via `LapEditorService.fromFitLaps` and `ActivityPhaseFilterService.defaultSelectedPhases` (preserving clean Pure-Dart testability).
   - **Lap-Filter-Native Adaptive Warm-Up Gate ($G_{\text{eff}}$, §10.5.1)**:
     - `gBase = math.min(600.0, 0.15 * slice.rawTotalActiveSec)`
     - If `slice.hasExcludedLeadingWarmup && slice.preExcludedActiveSec >= 180.0` $\implies G_{\text{eff}} = 0.0\text{ s}$.
     - Else if `slice.preExcludedActiveSec > 0.0` $\implies G_{\text{eff}} = \min(\max(0.0,\; G_{\text{base}} - \tau_{\text{preExcluded}}),\; 0.25 \cdot T_{\text{filt,active}})$.
     - Else ($k_1 = 1$) $\implies G_{\text{eff}} = \min(600.0,\; 0.15 \cdot T_{\text{filt,active}})$ (exact Sprint 1–6 invariance).
   - **Biomechanics Pass**: Resets `previousSample = null` on every `segmentId` transition; tags every `SamplePoint` with `lapIndex`, `segmentId`, `rawDistanceM`, `rawElapsedSec`, `distanceM = filteredDistanceM`, `elapsedSec = filteredElapsedSec`.
   - **Discontinuity-Safe, Allocation-Free Rolling Averages (`_applyRollingAverages`)**:
     - Pre-computes `[blockStart[segId], blockEnd[segId]]` bounds in $O(N)$.
     - Clamps 15 s (`[i - 7, i + 7]`) and 30 s (`[i - 15, i + 15]`) windows strictly inside `[blockStart, blockEnd]` using direct index loops (zero `List.sublist` GC churn inside loops).
   - **Discontinuity-Safe Elevation & $v_{\text{NGP}}$**:
     - Accumulates `elevationGainM` / `elevationLossM` strictly when `active[i].segmentId == active[i - 1].segmentId` (zero phantom elevation climbs across skipped laps).
     - Computes 30 s rolling GAP for $v_{\text{NGP}}$ strictly clamped within each `segmentId` block, then takes the global 4th-power root across all included active samples.
   - **Totals & Averages**: Uses `slice.filteredDistanceM`, `slice.filteredElapsedSec`, `slice.filteredActiveSec` (never `last.rawDistanceM - first.rawDistanceM`).
2. **`SplitCalculator.computeIncludedLapSummaries` (`lib/domain/services/split_calculator.dart`)**:
   - Groups `samples` by `s.lapIndex` in a single $O(N)$ pass (already half-open owned — zero boundary double-counting).
   - Emits one `SplitSummary` per `EditableLap` in `slice.includedLaps` with raw `startDistanceM`/`endDistanceM` (for Tier 4), concatenated `filteredStartDistanceM`/`filteredEndDistanceM` (for Chart 1), and `segmentId`.
   - If an included lap has `0` active running samples (e.g., user explicitly includes standing `Rest` alongside `Active`), emits a clean zero-speed/non-NaN `SplitSummary` using its raw records' duration & HR without throwing.
3. **Upgraded `RunTypeDetector` (`lib/domain/services/run_type_detector.dart`, §10.4.3)**:
   - Accepts `fullEditableLaps`, `analyzedDistanceM`, and `analyzedActiveSec` alongside `activeSamples`, `laps` (`includedLapSummaries`), and `profile`.
   - Computes:
     - `hasInterleavedRestInFullSession`: `true` iff either any included lap is `rest`/`recovery`, OR $\exists$ two included `active` laps $E_{k_a}, E_{k_b}$ ($k_a < k_b$) with at least one `rest`/`recovery` lap $E_r \in \texttt{fullEditableLaps}$ ($k_a < r < k_b$).
     - `isNonContiguousActiveBouts`: `incActiveLaps.length >= 2` AND distinct `segmentId`s among `incActiveLaps` $\ge 2$.
   - Triggers Structured Rules `0A`/`0B`/`0C` whenever `incActiveLaps.length >= 2 && (hasInterleavedRestInFullSession || isNonContiguousActiveBouts)`.
   - Clamps internal 30 s `_computeNgp` and 30 s `CV_v` bins strictly within each `segmentId` block.
   - Adds **Rule 1B**: `if (ifGap >= 1.06 && tMin <= 25.0) return SessionRunType.intervalSpeed;`.
4. **Lap-Filter-Native `Work-Bout Pa:Hr` & Concatenated `BFDI` (`durability_engine.dart`, §10.5–10.6)**:
   - Sets `isWorkBoutDecoupling = true` whenever `(incActiveLaps.length >= 2 && incRestLaps.isNotEmpty)` OR `(incActiveLaps.length >= 2 && (hasInterleavedRestInFullSession || slice.blocks.length >= 2))`.
   - Filters `decouplingSteadySamples` to `activeWorkLapIndices.contains(s.lapIndex)` when mixed `Active + Rest` are included, and stores `decouplingSteadySamples` directly on `AnalyzedActivity` so Chart 5 renders the exact sample set used by `DurabilityEngine`.
   - Enforces `steady.length >= 60` (`null` ⇒ `Insufficient Data (< 1 min)`) and `steadyActiveSec < 600.0` (`isShortDecouplingWindow = true`).
   - Computes `BFDI` on concatenated `s.filteredDistanceM` with `t1 = [0.00, 0.33]` if `preExcludedActiveSec >= 180.0` else `[0.10, 0.35]`, and `t3 = [0.67, 1.00]` if `postExcludedDistanceM >= 300.0` else `[0.70, 0.95]`; upgrades minimum guardrail to **`active.length >= 90 && totalFilteredDist >= 300.0`** (`null` ⇒ `Insufficient Distance (< 300 m / 90 s)`).

#### 11.3.2 Reactive `AppController` Contract (`lib/state/app_controller.dart`)

- **Session State** (in-memory only; zero `StorageAdapter` persistence for lap/filter edits):
  - `List<EditableLap> _editableLaps`, `LapSource _lapSource`, `LapFilterState _filterState`, `bool _isHeuristicSuggestionDismissed`, `bool _isFilterPanelExpanded`, `FilterGuardrailReason? _filterFeedbackReason`.
- **On File Load (`ingestAndAnalyzeBytes`)**:
  - Builds `_editableLaps` (`FIT Laps`, falling back to `Auto 1 km` if 0 positive FIT laps).
  - Computes `_filterState = _phaseFilterService.defaultSelectedPhases(...)` (`D1`/`D2`/`D3`).
  - Sets `_isFilterPanelExpanded = _analyzedActivity!.isFiltered || showHeuristicSuggestionBanner`.
- **Canonical Reactive Mutations** (all clear `_filterFeedbackReason` on accepted mutation and trigger synchronous `< 15 ms` `_runAnalyzePrepared()` + `notifyListeners()`):
  - `bool togglePhaseFilter(PhaseFilterGroup group)` — sets `_filterFeedbackReason` and returns `false` if blocked by §10.8.1 guardrail.
  - `bool toggleLapInclusion(int lapIndex, {bool? forceInclude})` — sets `_filterFeedbackReason` and returns `false` if blocked by §10.8.1 guardrail.
  - `void selectAllLaps()` — selects all present phases and clears `lapInclusionOverrides`.
  - `void selectActiveOnly()` — sets `selectedPhases = { PhaseFilterGroup.active }` and clears overrides (no-op if no active running samples in `Active`).
  - `void applyHeuristicPhaseLaps()` — invokes `LapEditorService.applyHeuristicPhaseLaps`, sets `LapSource.custom`, clears overrides, sets `selectedPhases = P_nonEmpty \ { warmup, cooldown }`, and dismisses the banner.
  - `void dismissHeuristicSuggestion()` — sets `_isHeuristicSuggestionDismissed = true`.
  - `void resetToFitLaps()` — restores FIT laps, clears overrides, re-evaluates `defaultSelectedPhases`, resets `_isHeuristicSuggestionDismissed = false`.
  - `void resetToAuto1Km()` — builds neutral `Auto 1 km` laps, clears overrides, selects `{ PhaseFilterGroup.unstructured }`.
  - `void splitLapAt(double distanceM)` — splits via `LapEditorService.addMarkerAt`, shifts overrides via `shiftOverridesAfterSplit`, sets `LapSource.custom`.
  - `void moveLapBoundary(int markerIndex, double newDistanceM)` — resizes adjacent laps via `LapEditorService.moveMarkerTo` (`50.0 m` clamped), validates §10.8.1 guardrail (no-op if moving empties all active samples), sets `LapSource.custom`.
  - `void removeLapBoundary(int markerIndex)` — merges via `LapEditorService.removeMarkerAt`, shifts overrides via `shiftOverridesAfterMerge`, sets `LapSource.custom`.
  - `void updateLapPhase(int lapIndex, LapPhase phase)` — updates phase via `LapEditorService.setLapPhase`, applies `applyPhaseMutationCoupling`, sets `LapSource.custom`.
  - `void toggleFilterPanelExpanded()` & `void clearFilterFeedback()`.

---

### 11.4 Responsive `ActivityPhaseFilterPanel`, 2-Lane `LapEditorTrack`, `EditLapsSheet` & `ActivityBanner` (`US-37`, `US-38`, `US-39`)

1. **`ActivityPhaseFilterPanel` (`lib/ui/header/activity_phase_filter_panel.dart`, replacing `activity_trim_panel.dart`)**:
   - Mounted directly above Tier 1 in `DashboardScreen` (`ValueKey('activity_phase_filter_panel')`).
   - **Header Strip** (single-row on `>= 860 px`; stacked title + wrapped action bar on `< 860 px` / mobile):
     - `Icons.tune` + `s.lapFilterEditorTitle` (`Lap & Phase Filter Editor` / `Editor Lap e Filtro Fasi`).
     - Live source & inclusion badge (`ValueKey('lap_source_badge')`): `s.lapSourceFilteredBadge(...)` when filtered (`FIT Laps (4/10)`), else `s.lapSourceBadge(...)` (`FIT Laps (29)`).
     - Workout name & target modality pills (when present).
     - Summary badge (`ValueKey('phase_filter_summary_badge')`): `s.phaseFilterSummaryBadge(included, total, analyzedKm, rawKm)`.
     - Actions: `FIT Laps` (`lap_source_fit_btn`), `Auto 1 km` (`lap_source_auto1km_btn`), `Edit Laps` (`edit_laps_btn`), conditional `Active Only` (`phase_filter_active_only_btn`), conditional `All Laps` (`phase_filter_all_laps_btn`), collapse toggle (`filter_panel_toggle_btn`).
   - **Collapsible Body**:
     1. **Inline Guardrail Feedback Pill** (`ValueKey('phase_filter_guardrail_banner')`, shown when `controller.filterFeedbackReason != null`): non-intrusive amber/red bar displaying `s.phaseFilterMinOneGuard` or `s.phaseFilterNoActiveSamplesGuard` with close icon.
     2. **Present-Only Phase Filter Chips Bar (`ValueKey('phase_filter_chips_bar')`)**:
        - Label `s.phaseFilterBarLabel` + `Wrap(spacing: 8, runSpacing: 6)` over `activity.phaseSummaries` (canonical order).
        - Each chip (`ValueKey('phase_chip_${summary.group.name}')`, `minHeight: 36.0`) displays semantic dot + localized name + telemetry:
          - Full/none: `Active (4 • 6.38 km)`
          - Partial override: `Active (3/4 • 4.78 km)` with indeterminate dash icon
          - Zero active samples: appends `• ${s.phaseChipZeroActiveSuffix}`
          - Single-phase activity (`phaseSummaries.length == 1`): renders locked-on check/lock cue.
     3. **Repurposed Heuristic Suggestion Banner (`ValueKey('heuristic_suggestion_banner')`)**:
        - Shown iff `controller.showHeuristicSuggestionBanner`.
        - Displays `s.heuristicCreateLapsBannerTitle`, confidence + signal pills, detected span(s), Anti-Fatigue Guard note, **`Create & Exclude Phase Laps`** (`ValueKey('apply_heuristic_phase_laps_btn')`), and **`Dismiss`** (`ValueKey('dismiss_heuristic_suggestion_btn')`).
     4. **2-Lane `LapEditorTrack` (`lib/ui/header/lap_editor_track.dart`)**:
        - **Bottom-Lane `RangeSlider` removed completely** (zero trim-slider props or gesture lanes).
        - **Top Lane (`32 px` desktop / `44 px` mobile)**: Contiguous phase ribbon + draggable interior boundary pins (`50.0 m` min separation, `11 px` desktop / `22 px` touch hit radius). Excluded laps render dimmed (`0.28` opacity) with diagonal hatch overlay (`paintDiagonalHatch`) clipped to the lap `RRect`.
        - **Middle Lane (`72 px`)**: Normalized full-run `GAP + HR` sparkline + vertical dashed boundary drop-lines + matching **dimmed dark overlay (`Colors.black.withOpacity(0.55)`) + diagonal hatch** strictly over every excluded lap span `[x0, x1]`.
        - Updated bilingual micro-legend and hint bar (`s.lapFilterEditorHintBar` desktop / `s.mobileLapFilterEditorHintBar` touch).
        - **Per-Lap Override Menu Parity**: Both Desktop Right-Click `showMenu` and Mobile Tap/Long-Press Bottom Action Sheet expose **`Exclude Lap {N} from Analysis` / `Include Lap {N} in Analysis`** (`ValueKey('ctx_toggle_include_lap_${lap.lapIndex}')` / `ValueKey('touch_sheet_toggle_include_${lap.lapIndex}')`) on segments and Left/Right laps on markers.
     5. **Compact 2-Tile Analyzed vs. Excluded Summary Bar**:
        - Desktop: `Row` (`flex: 2` highlighted `Analyzed Selection` tile + `flex: 1` `Excluded Laps` tile).
        - Mobile (`< 600 px`): Compact stacked `Column` (zero overflow at `375 px`).
2. **Upgraded `EditLapsSheet` (`lib/ui/header/edit_laps_sheet.dart`)**:
   - Toolbar exposes `FIT Laps`, `Auto 1 km`, conditional `Active Only`, conditional `All Laps` (no `Apply Phase Trim`).
   - Renders inline guardrail feedback banner if `controller.filterFeedbackReason != null` while inside the sheet.
   - Each lap card adds a thumb-friendly **Include/Exclude `Switch.adaptive` (`ValueKey('edit_laps_include_switch_${lap.lapIndex}')`, `minHeight: 44 px`)**, replaces `Outside trim` with **`Excluded` (`Escluso`)** badge + muted styling, and keeps 5-phase chips, midpoint `Split` (`>= 100 m`), and `Merge ↓` live-synced.
3. **Upgraded `ActivityBanner` (`lib/ui/header/activity_banner.dart`)**:
   - Replaces `activity_banner_trim_pill` with `ValueKey('activity_banner_filter_pill')` (`Icons.filter_alt`) showing `s.phaseFilterSummaryBadge(...)` whenever `activity.isFiltered == true`.

---

### 11.5 Unified Non-Contiguous Discontinuity Rendering Across Charts 1–7A & Updated Guides (`US-41`)

1. **Shared Painter Utility (`lib/ui/common/discontinuity_painter.dart`)**:
   - `paintDiscontinuityDivider(Canvas canvas, {required double x, required double topY, required double bottomY, Color? lineColor, Color? gapFillColor})`: paints a `3.5 px` dark vertical channel (`LabTheme.background.withOpacity(0.85)`) flanked by paired `1.1 px` dashed lines at `x - 1.75` and `x + 1.75` (`LabTheme.textSecondary.withOpacity(0.48)`, `4 px` dash / `3 px` gap) so `║` discontinuity breaks are visually identical across Charts 1, 3, 4, and 5.
   - `paintDiagonalHatch(Canvas canvas, Rect rect, {Color? color, double spacing = 7.0})`: clips to `rect` and draws subtle `-45°` hatch lines for excluded laps on `LapEditorTrack`.
2. **Chart 1 (`lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`, Option A — §10.7.1)**:
   - Plots strictly on concatenated analyzed axis (`filteredDistanceM` / `filteredElapsedSec`).
   - **Hard `moveTo` Stroke Breaks**:
     - Shaded elevation backdrop renders one closed sub-polygon per contiguous `segmentId` block (dropping cleanly to `y = h` at the last sample of block `c` and restarting at `y = h` at the first sample of block `c + 1`).
     - Primary & Secondary traces issue `path.moveTo(x, y)` whenever `activeSamples[i].segmentId != prevSegmentId` (zero cross-gap bridging ramps).
   - **Discontinuity vs. Contiguous Dividers**:
     - For each interior lap transition `(laps[j], laps[j + 1])`, locates the exact transition index in `activeSamples` (first sample with `lapIndex >= laps[j + 1].originalLapIndex`) — accurate in **both** `Distance` and `Time` X-axis modes.
     - Calls `paintDiscontinuityDivider` (`║`) when `laps[j + 1].originalLapIndex > laps[j].originalLapIndex + 1` (or `segmentId` changes), else draws single faint dashed line (`0.20` opacity).
     - Preserves full-run `L*` top tags (`L2`, `L4`, `L6`, `L8`) obeying §9.1.1 clearance (`>= 28 px` desktop / `>= 36 px` mobile `< 600 px`).
   - **Dual Analyzed + Raw Crosshair Readout**:
     - Displays `Lap ${s.lapIndex} (${phaseLabel})` + analyzed X coordinate; whenever `(s.rawDistanceM - s.filteredDistanceM).abs() > 5.0`, appends `(${strings.chartCrosshairRawCoord(rawKm)})` on both desktop hover and mobile touch scrubbing.
3. **Charts 3 & 4 (`gait_duty_ribbon_chart.dart`, `gct_asymmetry_chart.dart`, `adaptive_lap_labels.dart`, `chart_layout.dart`)**:
   - Bind `activity.includedLapSummaries`.
   - `adaptive_lap_labels.dart` removes `*` partial suffix completely (`'L$lapNum'`).
   - Extend `computeAdaptiveBarLayout(..., bool hasDiscontinuities = false)`: when `hasDiscontinuities == true`, ensures `gap >= 6.0` (both fit and scroll modes) so the `3.5 px` `║` divider centered at `xGap = sideMargin + i * pitch + barWidth + (gap / 2.0)` never collides with adjacent bars while preserving the zero-clipping invariant.
   - Chart 3 paints the red ORI polyline **solid** between contiguous laps and **dashed** (`3 px` dash / `3 px` gap, `0.65` opacity) across every non-contiguous gap.
4. **Chart 5 (`aerobic_decoupling_chart.dart`)**:
   - Consumes `activity.decouplingSteadySamples`.
   - When `activity.hasInsufficientDecouplingData` (`steady.length < 60` or `paHr == null`), displays a clean dark-lab notice with `s.decouplingInsufficientDataBadge` instead of `0.0%`.
   - Breaks `EF_GAP` stroke (`moveTo`) on every `segmentId` change and paints `paintDiscontinuityDivider` (`║`) + compact top bout tags (`L2`, `L4`, `L6`, `L8`) alongside `H1`/`H2` means and global OLS trendline.
   - Displays `s.gateWarmupExcludedBadge` (`Warm-Up Gate: 0 min (Warm-Up Lap Excluded)`) when `activity.hasExcludedLeadingWarmup && activity.effectiveWarmupGateSec <= 1.0`.
5. **Charts 2, 7A & KPI Cards 4.2/4.3**:
   - Chart 7A renders `s.bfdiInsufficientDistanceBadge` when `activity.hasInsufficientBfdiData` (`biomechanicalFatigueDriftIndex == null`), and Chart 2 omits the `T1→T3` vector with a compact badge when `t1GctMs == null || t3GctMs == null`.
   - `KpiCardsGrid` surfaces `s.decouplingInsufficientDataBadge` / `s.bfdiInsufficientDistanceBadge` / `s.gateWarmupExcludedBadge` cleanly when applicable.
6. **Updated Bilingual Copy & Guides (`app_strings.dart`, `chart_reading_guide_builder.dart`, `kpi_tooltip_builder.dart`)**:
   - Implements all 25 canonical keys from Domain §10.8.3 + all 6 UX hint keys from PRD §11.4 (31 bilingual `en`/`it` keys total) and updates Chart 1, 3, 4, 5, 7A, 7B `ⓘ How to Read` guides and KPI 4.2/4.3 tooltips to document lap-phase filtering and `║` discontinuity dividers (zero leftover trim-slider copy).

---

### 11.6 Tier 4 (`Chart 7B`) Synchronized Frozen-Column Table with Skipped-Lap Separators (`US-41`)

To guarantee **pixel-exact vertical alignment** between the frozen Column 1 (`SPLIT`) and horizontally scrollable Columns 2–18 (`DIST`–`ORI`) across mixed row heights (`40 px` header, `52 px` data rows, **`28 px` slim discontinuity separator rows**) without Flutter `DataTable`'s uniform-row-height limitation, refactor `SplitsHeatmapTable` (`lib/ui/tier4_splits/splits_heatmap_table.dart`) cleanly:

1. **Interleaved Row Model**:
   - Build `List<_SplitTableEntry>` iterating `activity.includedLapSummaries`: insert a `_DiscontinuityRowEntry(discontinuity)` immediately before `splits[i]` whenever `i > 0 && splits[i].originalLapIndex > splits[i - 1].originalLapIndex + 1`.
2. **Locked Shared Heights & Explicit Column Widths**:
   - `_kHeadingRowHeight = 40.0`, `_kDataRowHeight = 52.0`, `_kSeparatorRowHeight = 28.0`, `_kFrozenColWidth = 132.0`.
   - Explicit 17-column width vector `_kMetricColWidths` (e.g., `DIST: 58`, `PACE: 66`, `GAP: 66`, `GRADE: 62`, `HR: 68`, `POWER: 68`, `RE_GAP: 66`, `CAD: 72`, `STEP: 68`, `GCT: 66`, `FLIGHT: 66`, `DF: 66`, `V.OSC: 68`, `V.RAT: 68`, `BAL: 76`, `k_leg: 70`, `ORI: 56`; total fixed width `_kTotalMetricsWidth = 1134.0 px`) used identically for the header row and every data row — eliminating `DataTable` intrinsic multi-pass overhead.
3. **Frozen Left Column (`ValueKey('tier4_frozen_split_column')`)**:
   - Header (`40 px`): `ScientificHeaderTooltip(spec: splitTooltip)`.
   - Data row (`52 px`): `Lap N` + color-coded Phase pill + **Raw Activity Distance Span** (`1.91 – 3.51 km`); `Partial` badge and `(orig)` notation **removed completely**.
   - Discontinuity Separator row (`28 px`, `ValueKey('tier4_discontinuity_stub_${d.afterLapIndex}_${d.beforeLapIndex}')`): muted dark-lab strip displaying vertical `║` accent + `– ${d.skippedLapCount} lap`.
4. **Horizontally Scrollable Right Pane (`ValueKey('tier4_metrics_scroll_view')`)**:
   - Header (`40 px`): 17 `ScientificHeaderTooltip` headers (`DIST` through `ORI`).
   - Data row (`52 px`): 17 cells retaining all 15 color-coded heatmap cells (`Optimal`/`Monitor`/`Action Needed`).
   - Discontinuity Separator row (`28 px`, `ValueKey('tier4_discontinuity_row_${d.afterLapIndex}_${d.beforeLapIndex}')`): single full-width (`_kTotalMetricsWidth`) muted dashed-border strip centered/left-aligned with `⋯ ${s.tableSkippedLapsDivider(d.skippedLapCount, skippedKm)} ⋯`.
5. **Header Sync Pill**:
   - Renders `s.lapSourceFilteredBadge(...)` (`FIT Laps (4/10)`) when `activity.isFiltered`, else `s.lapSourceBadge(...)` (`FIT Laps (29)`), paired with `s.lapSyncedFromFilterEditorHint` (`Synced with Lap & Phase Filter Editor` / `Sincronizzato con Editor Lap e Filtro Fasi`).

---

### 11.7 Verification, Test Migration & Sprint 7 Visual Evidence Plan (`US-42`, Docker-Only)

All verification executes strictly inside Docker (`./scripts/analyze.sh`, `./scripts/test.sh`, `./scripts/generate-reports.sh`).

1. **New Unit & Counter-Test Suite (`test/unit/phase_filter_test.dart` + updated `test/unit/lap_editor_test.dart` & `test/unit/activity_trimming_test.dart`)**:
   - `PhaseFilterGroup` mapping & Present-Only canonical ordering; `defaultSelectedPhases` Rules `D1` (`25271317917.zip` $\rightarrow$ `{active}` `4/10` `6.38 km`), `D2`, `D3` (`24915433799.zip` $\rightarrow$ `29/29` `28.90 km` `84/100` invariance).
   - Interactive phase-mutation coupling (newly introduced `warmup`/`rest`/`cooldown` auto-excluded; `active`/`unstructured` auto-included; pre-existing state preserved; empty old phase pruned).
   - Hybrid tri-state phase chip clicks & per-lap overrides (`Lap 2` excluded $\rightarrow$ `3/10` `4.78 km` `Active (3/4)`); structural `split`/`merge` override key shifting (+1 / -1, dominant-segment inheritance).
   - `applyHeuristicPhaseLaps`: `120.0 m` snap tolerance counter-test (snaps at `<= 120 m`, splits at `> 120 m`), single-block consolidation (`24915433799.zip` $\rightarrow$ `Lap 1 Warm-Up 0.00–1.69 km` + `Laps 2–29 Unstructured` = `28/29` `27.21 km`, Anti-Fatigue Guard preserves `L28–L29`), and 1-click `resetToFitLaps()` revert.
   - Discontinuity-safe mathematics counter-tests: synthetic 2-block run with `50 m` altitude jump across skipped middle lap proves **zero phantom elevation gain**; synthetic speed step across skipped gap proves **zero cross-gap 15 s / 30 s rolling bleed** and exact clamped `NGP`/`CV_v`; half-open ownership proves **zero boundary sample double-counting**.
   - `RunTypeDetector` `Active`-only counter-tests: `25271317917.zip` `Active`-only $\rightarrow$ `tempoThreshold`; synthetic `6x800m` `Active`-only ($IF_{\text{work}} \ge 1.04$) $\rightarrow$ `intervalSpeed`; Rule `1B` suprathreshold guard; `Rest`-only (`L3, L5, L7`) $\rightarrow$ `easyAerobic`/`recovery` (`isWorkBoutDecoupling == false`).
   - Adaptive $G_{\text{eff}}$ & `Work-Bout Pa:Hr` invariance (`~0.80%` identical between `Active`-only and `Active + Rest` on `25271317917.zip`); concatenated `T1`/`T3` `BFDI` (`>= 90` active samples & `>= 300 m` guardrail); `< 60` steady samples decoupling guardrail; non-empty active & zero-active-sample standing phase guardrails; single-lap inspection.
2. **Multi-Viewport Zero-Overflow & Interaction Widget Tests (`test/widget/phase_filter_widget_test.dart` + migrated `activity_trimming_widget_test.dart`, `lap_editor_widget_test.dart`, `mobile_responsive_widget_test.dart`)**:
   - Zero `FlutterError` / `RenderFlex` overflow across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` and `IT` (Empty State, `24915433799.zip`, `25271317917.zip` `Active`-only & `All Laps`, heuristic-applied state).
   - Verifies zero `RangeSlider` widgets exist anywhere, phase chip toggling + guardrail banner on last-active deselect, `Create & Exclude Phase Laps` + `FIT Laps` revert, desktop right-click & mobile `EditLapsSheet` per-lap Include/Exclude switch, Chart 1 Dual Analyzed+Raw crosshair readout, and Tier 4 synchronized frozen `SPLIT` column + skipped-lap separator rows (`tier4_discontinuity_row_*`).
3. **Upgraded Dual-Fixture Diagnostic Report (`diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart`)**:
   - Reports all 6 Sprint 7 scenarios in `diagnostic-report.json` & `diagnostic-report.md` (5 targets from §10.8.2 + `25271317917.zip` per-lap override excluding `Lap 2` $\rightarrow$ `3/10` `4.78 km`), verifying every quantitative target via automated `expect(...)` assertions.
4. **Golden Screenshot Suite (`test/goldens/dashboard_screenshots_test.dart`, `01`–`30`)**:
   - Migrates existing Sprint 4/5/6 tests (`10`–`18`, `20`, `22`, `23`) off removed trim APIs (`setManualTrimRange`, `resetTrimToFull`, `ActivityTrimPanel`) onto `ActivityPhaseFilterPanel` (`selectAllLaps`, `toggleLapInclusion`, `applyHeuristicPhaseLaps`) so all `01`–`24` render cleanly without errors.
   - Appends the 6 new Sprint 7 Golden PNGs emitted automatically by `./scripts/generate-reports.sh`:
     - `25-sprint7-active-only-filter-editor-and-tier1.png` (`1440 px`)
     - `26-sprint7-noncontiguous-charts-discontinuities.png` (`1440 px`)
     - `27-sprint7-tier4-table-and-perlap-override.png` (`1440 px`)
     - `28-sprint7-heuristic-lap-creation-longrun.png` (`1440 px`)
     - `29-sprint7-italian-phase-filter-ui.png` (`1440 px`)
     - `30-sprint7-mobile-phase-filter-and-edit-laps.png` (`390 px` mobile portrait frames)


---

## 12. Sprint 8 (`v1.7 Evolution`) Architecture — On-Demand Lap GPS Map & Elevation Inspector (`US-44` – `US-49`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-44` (Stage 1B GPS Hygiene, Teleport Rejection, `hasValidGpsTrack` Indoor Detection & Dual-Tier RDP Track Pipeline), `US-45` (Exact Lap Terrain Summary, 3-Way Polyline Coloring, `12.0 m` Elevation Framing, 7-Stream Lap Smoothing, Max-2 FIFO Reducer & $O(\log N_k)$ Scrub Resolver), `US-46` (Tier 4 Clickable Rows, Frozen Map Cue, Active Highlight & Responsive Inspector Shell with `US-43` Scroll Preservation), `US-47` (Purpose-Built Pure-Flutter Web Mercator Slippy Map, 3-Way Tile Switcher `Dark Matter`/`OSM`/`Topo`, 3-Layer Route Hierarchy, Camera Controls & Indoor Fallback), `US-48` (`LapElevationOverlayChart`, Max-2 FIFO Overlays & 60 FPS Live Chart-to-Map Scrub Synchronization), `US-49` (Bilingual `EN`/`IT` Copy, Dual-Fixture Diagnostic Report Extension, Offline-Deterministic Docker Regression Suite & Golden PNGs `31`–`36`).

---

### 12.1 Architectural Decision — Map Rendering Engine for Dockerized Flutter Web

#### Decision: Purpose-Built Pure-Flutter Web Mercator (EPSG:3857) XYZ Slippy Map Engine (Zero New `pubspec.yaml` Dependencies)

After inspecting `Dockerfile` (`FROM --platform=$BUILDPLATFORM ghcr.io/cirruslabs/flutter:stable AS flutter-base`) and `pubspec.yaml` (strictly `flutter` + `archive: ^3.6.1`), RunAnalyzer v1.7 **rejects** adding `flutter_map` + `latlong2` + transitive HTTP/tile-provider packages and implements a lean, self-contained **Web Mercator XYZ Slippy Map Engine** (`lib/domain/services/web_mercator_projection.dart` + `lib/ui/tier4_splits/lap_inspector/slippy_map_viewport.dart` + `map_tile_provider.dart`).

| Criterion | `flutter_map` + `latlong2` | Purpose-Built Pure-Flutter Slippy Map *(Selected)* |
| :--- | :--- | :--- |
| **Rolling `flutter:stable` Docker Stability** | Frequent major breaking changes (v6 → v7 → v8) + transitive `http` / `logger` / `proj4dart` churn | **Zero external dependencies** (`pubspec.yaml` unchanged; 100% immune to package churn) |
| **Scroll Safety (`US-13`)** | Registers internal `PointerScrollEvent` listeners that trap wheel/trackpad scrolling unless patched across versions | **Structurally scroll-safe**: zero raw wheel listener; raw mouse-wheel & trackpad always scroll parent drawer/page |
| **OpenTopoMap High-Zoom (`z > 17`) & HiDPI Sharpness** | Requires extra tile-layer over-zoom config or returns HTTP 404 holes on zoomed 400 m track ovals | **Built-in HiDPI-aware tile zoom & native over-zoom**: fetches at `tileZ = (zoom + (dpr >= 1.5 ? 0.25 : 0.0)).ceil().clamp(0, style.maxNativeZoom)` with `FilterQuality.high` so 256 px tiles are never upscaled above `1.0x` on standard or Retina displays while over-zooming `Topo` cleanly from `z = 17` to `z = 19` |
| **60 FPS Scrub Performance** | Layer widget rebuilds on marker updates | **Zero-rebuild `RepaintBoundary` isolation**: tile grid, 3-layer route `CustomPainter`, and `ValueListenableBuilder<double?>` beacon are fully decoupled |
| **Docker Offline Golden PNG & Widget Tests** | Requires mocking `http.Client` / custom `TileProvider` image codecs | **1-line `LapMapTileProviderScope` `InheritedWidget`** injecting deterministic procedural cartographic tiles (`Dark Matter`, `OSM`, `Topo`) with **0 network I/O** |

#### Tile Endpoints, Over-Zoom Bounds & Browser Web Policy

| `MapTileStyle` | URL Template | Subdomains | `maxNativeZoom` | Attribution Credit |
| :--- | :--- | :---: | :---: | :--- |
| `darkMatter` *(Default — Client-Side Dark OSM)* | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` + `ColorFilter.matrix(darkOsmColorMatrix)` | *(canonical single HTTP/2 host; 100% API-key-free)* | `19` | `© OpenStreetMap contributors` |
| `osm` | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` | *(canonical single HTTP/2 host)* | `19` | `© OpenStreetMap contributors` |
| `topo` | `https://{s}.tile.opentopomap.org/{z}/{x}/{y}.png` | `a, b, c` (`(x + y).abs() % 3`) | `17` *(over-zooms cleanly to `19`)* | `© OpenStreetMap • © OpenTopoMap (CC-BY-SA)` |

> **v1.7.1 API-Key-Free Dark Basemap Policy**: CARTO basemaps (`basemaps.cartocdn.com`) now enforce API keys and return `"API KEY REQUIRED"` watermarks on unauthenticated requests. To keep RunAnalyzer 100% self-contained and API-key-free, `MapTileStyle.darkMatter` fetches standard OpenStreetMap tiles (`tile.openstreetmap.org`) and applies a GPU-accelerated client-side `ColorFiltered(colorFilter: ColorFilter.matrix(darkOsmColorMatrix))` (`invert(100%)` + `hue-rotate(180deg)` + dark-slate contrast/navy lift) inside `defaultNetworkMapTileBuilder`, sharing the browser's OSM tile cache for instantaneous `Dark` ↔ `OSM` switching.

- **Flutter Web CORS & `User-Agent` Compliance**: Browser `<img>` / `fetch` security forbids overriding `User-Agent`, and attaching custom headers triggers CORS preflight failures on public XYZ tile servers. The production `defaultNetworkMapTileBuilder` therefore uses standard `Image.network(url, fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium, errorBuilder: ...)` so the browser sends its genuine `User-Agent`/`Referer`, leverages native HTTP caching, requests tiles strictly on demand when the Inspector opens on an outdoor run (`hasValidGpsTrack == true`), and renders a clean themed fallback grid tile if offline or rate-limited.
- **Deterministic Offline Test Seam (`map_tile_provider.dart`)**:
  - Exports `typedef MapTileBuilder = Widget Function(BuildContext context, int z, int x, int y, MapTileStyle style);`
  - Exports `LapMapTileProviderScope` (`InheritedWidget`) holding `MapTileBuilder tileBuilder` (defaults to `defaultNetworkMapTileBuilder` in production).
  - Exports `offlineProceduralMapTileBuilder` — a pure `CustomPaint` cartographic tile generator keyed by `(z, x, y, style)` rendering unmistakable, zero-flicker stylized tiles for `darkMatter` (dark slate grid, arterial roads, waterways), `osm` (crisp light urban roads, green parks, rivers), and `topo` (warm terrain base, elevation contour arcs, hillshading, trail dashes) inside Docker widget and Golden PNG tests.

---

### 12.2 Pure-Dart Domain Models & Services (`lib/domain/` — Zero Flutter Imports)

#### 12.2.1 File Layout & Modification Map

| Action | File Path | Purpose |
| :--- | :--- | :--- |
| **CREATE** | `lib/domain/services/web_mercator_projection.dart` | Pure-Dart EPSG:3857 projection (`latLonToWorldPixel`, `worldPixelToLatLon`, `fitBounds` with `16%` padding & `80.0 m` floor, forward bearing `bearingRad`) |
| **CREATE** | `lib/domain/models/lap_inspector_data.dart` | Immutable domain models (`GpsTrackQuality`, `MapTileStyle`, `MapRouteColorMode`, `LapOverlayMetric`, `GradeColorBand`, `PaceColorBand`, `GpsVertex`, `DirectionalChevron`, `LapRoutePolyline`, `LapTerrainSummary`, `LapProfileSample`, `LapOverlayStreamStats`, `LapScrubSnapshot`, `PaceColorTargetBracket`, `LapInspectorData`) |
| **CREATE** | `lib/domain/services/lap_inspector_service.dart` | Pure-Dart geospatial & lap telemetry service (3-layer polyline partitioning + stitch, dual-tier RDP, exact terrain summary, Grade/Pace band classifiers, `12.0 m` framing, 7-stream lap smoothing, Max-2 FIFO reducer, $O(\log N_k)$ scrub resolver) |
| **MODIFY** | `lib/domain/services/signal_cleaner.dart` | Add Stage 1B GPS hygiene (`latitudeDeg`, `longitudeDeg`, `isGpsValid`, `isGpsTrackBreak` on `CleanedRecordData`; `isCoordSane`, `haversineDistanceM`, start-anchor consensus, teleport rejection, tunnel/pause re-anchor, $\le 3\text{ s}$ micro-gap interpolation, `evaluateGpsTrackQuality`) |
| **MODIFY** | `lib/domain/models/sample_point.dart` | Add `latitudeDeg`, `longitudeDeg`, `isGpsValid = false`, `isGpsTrackBreak = false` |
| **MODIFY** | `lib/domain/services/biomechanics_engine.dart` | Pass `latitudeDeg`, `longitudeDeg`, `isGpsValid`, `isGpsTrackBreak` through `computeSamplePoint` |
| **MODIFY** | `lib/domain/models/heuristic_phase_detection.dart` | Add `GpsTrackQuality gpsTrackQuality` (default `const GpsTrackQuality.empty()`) to `PreparedRawActivity` |
| **MODIFY** | `lib/domain/models/analyzed_activity.dart` | Add `GpsTrackQuality gpsTrackQuality` (default `const GpsTrackQuality.empty()`) + `bool get hasValidGpsTrack => gpsTrackQuality.hasValidGpsTrack` |
| **MODIFY** | `lib/domain/services/activity_analyzer.dart` | Compute `gpsTrackQuality` once in `prepare(...)`, propagate GPS fields into `slicedCleaned`, `_applyRollingAverages`, and `AnalyzedActivity` (zero impact on Sprint 1–7 numerical outputs) |

#### 12.2.2 Stage 1B GPS Hygiene & Indoor Detection (`lib/domain/services/signal_cleaner.dart`)

Implement strictly inside `SignalCleaner.cleanRecords` as an additive Stage 1B pass over `rawRecords` (never altering `distanceM`, `speedMs`, `isRunningActive`, or `gradePercent` so Sprint 1–7 metrics remain 100% bit-identical):

1. **Public Pure Helpers**:
   - `static const double earthRadiusM = 6371008.8;`
   - `static bool isCoordSane(double? latDeg, double? lonDeg)`:
     `latDeg != null && lonDeg != null && latDeg.isFinite && lonDeg.isFinite && latDeg > -90.0 && latDeg < 90.0 && lonDeg >= -180.0 && lonDeg <= 180.0 && (latDeg.abs() > 1e-5 || lonDeg.abs() > 1e-5)`
   - `static double haversineDistanceM(double lat1, double lon1, double lat2, double lon2)`: exact Haversine formula with `earthRadiusM`.
   - `static bool _isJumpPlausible(double lat1, double lon1, double lat2, double lon2, double dtSec)`:
     `haversineDistanceM(lat1, lon1, lat2, lon2) <= math.max(18.0, 15.0 * math.max(1.0, dtSec))`
2. **Start-Anchor Consensus & Sequential Plausibility Gate (§11.1.1)**:
   - Collect indices of all sane raw points `saneIndices`.
   - Find first index `k` in `saneIndices` such that either `k == saneIndices.length - 1` or `_isJumpPlausible(p[saneIndices[k]], p[saneIndices[k+1]], dt)`. Accept it as initial anchor `anchorIdx = saneIndices[k]`.
   - For each subsequent `i = saneIndices[m]`:
     - Let `dt = math.max(1.0, elapsedSecList[i] - elapsedSecList[anchorIdx])` and `d = haversineDistanceM(anchor, p_i)`.
     - **Accept (Continuous)**: If `d <= math.max(18.0, 15.0 * dt)` $\implies$ `gpsValid[i] = true`, `gpsTrackBreak[i] = (dt > 10.0 || d > 150.0)`, `anchorIdx = i`.
     - **Re-Anchor After Pause / Tunnel**: Else if `dt > 10.0` AND `m + 1 < saneIndices.length` AND `_isJumpPlausible(p_i, p[saneIndices[m+1]], elapsed[next] - elapsed[i])` $\implies$ `gpsValid[i] = true`, `gpsTrackBreak[i] = true`, `anchorIdx = i`.
     - **Reject (Teleport Spike)**: Else leave `gpsLat[i] = null`, `gpsLon[i] = null`, `gpsValid[i] = false`, keeping `anchorIdx` unchanged.
3. **Interior Micro-Gap Interpolation ($\le 3\text{ s}$)**:
   - Scan runs of `1..3` consecutive indices `[gapStart, gapEnd)` where `gpsValid == false`, bounded by valid anchors `s = gapStart - 1` and `e = gapEnd`.
   - If `!gpsTrackBreak[e]` AND `(elapsedSecList[e] - elapsedSecList[s]) <= 4.0` AND `haversineDistanceM(p_s, p_e) <= 60.0`: linearly interpolate `lat` and `lon` by `(k + 1) / (gapLen + 1)` and mark `gpsValid[gapStart + k] = true` (leaving `gpsTrackBreak = false`). Gaps $> 3$ samples remain `null`.
4. **Deterministic Outdoor vs. Indoor Detection (`evaluateGpsTrackQuality`, §11.1.2)**:
   - Single $O(N)$ pass over `fullCleaned`: counts `validGpsSampleCount`, `trackBreakCount`, tracks `[minLat, maxLat, minLon, maxLon]`, sums `continuousTrackLengthM` across consecutive valid pairs where `!curr.isGpsTrackBreak`, computes `bboxDiagonalM = haversineDistanceM(minLat, minLon, maxLat, maxLon)`, and evaluates:
     ```dart
     final hasValidGpsTrack = validCount >= 10 &&
         bboxDiagonalM >= 25.0 &&
         continuousTrackLengthM >= 50.0;
     ```

#### 12.2.3 `LapInspectorService` (`lib/domain/services/lap_inspector_service.dart`)

Stateless `const LapInspectorService()` exposing pure, deterministic, unit-testable methods:

1. **`buildLapInspectorData({required PreparedRawActivity prepared, required AnalyzedActivity activity, required int lapIndex}) -> LapInspectorData?`**:
   - Locates `EditableLap` for `lapIndex` in `activity.editableLaps` (returns `null` if missing).
   - **Single-Source Ownership (§11.1.3)**: Calls `const ActivityPhaseFilterService().assignRecordsToLaps(activity.editableLaps, prepared.fullCleanedRecords)` once in $O(N + K)$ to bucket `CleanedRecordData` by `lapIndex`.
   - **Lap `SamplePoint` Sequence**: For included laps, slices `activity.samples` where `s.lapIndex == lapIndex` ($O(N)$, zero recomputation). If called on an excluded lap (e.g., domain tests), computes `BiomechanicsEngine.computeSamplePoint` on that lap's `CleanedRecordData` slice.
   - **Exact Terrain & Elevation Summary (§11.2)**:
     - Defines `metricSamples = activeLapSamples.isNotEmpty ? activeLapSamples : allLapSamples`.
     - Accumulates `elevationGainM` and `elevationLossM` strictly over consecutive pairs of `metricSamples` (matching `SplitCalculator._aggregateChunk` & `_buildNonActiveLapSummary` verbatim to guarantee `±0.01 m` identity with Tier 4 `SplitSummary`).
     - Computes `avgGradePercent` as arithmetic mean of Stage 3 `gradePercent` over `metricSamples` (`±0.01%` identity with `SplitSummary.avgGradePercent`), `maxUphillGradePercent = max(gradePercent)`, `maxDownhillGradePercent = min(gradePercent)` (enforcing `g_down <= avgGrade <= g_up` inside `[-30.0, +30.0]`), and `minAltitudeM` / `maxAltitudeM` over `allLapSamples`.
     - Copies `avgPaceSecPerKm`, `avgGapPaceSecPerKm`, `avgHeartRateBpm`, and `durationSec` directly from the matching `SplitSummary` when included (or aggregates identically if excluded).
   - **Lap-Local Elevation Framing (§11.4.1)**:
     - `zMid = 0.5 * (minAlt + maxAlt)`, `deltaPlot = math.max(12.0, 1.30 * (maxAlt - minAlt))`, `elevationAxisMinM = zMid - deltaPlot / 2.0`, `elevationAxisMaxM = zMid + deltaPlot / 2.0`.
   - **7-Stream Lap-Clamped Smoothing (§11.4.2)**:
     - Over `allLapSamples` ($0 \le j < N_k$):
       - **5 s centered window** `[max(0, j - 2), min(N_k - 1, j + 2)]`: averages non-null values for `speedMs` (active `v >= 1.80` for Pace & GAP, clamped `[150.0, 600.0] s/km`; `null` on paused stops to break stroke cleanly), `powerWatts`, `cadenceSpm`, `stanceTimeMs`, `legStiffnessKNm`.
       - **3 s centered window** `[max(0, j - 1), min(N_k - 1, j + 1)]`: averages non-null `heartRateBpm`.
       - **Direct Stage 3**: uses `s.gradePercent` directly (zero double-smoothing).
     - Computes `LapOverlayStreamStats` for each of the 7 `LapOverlayMetric` values (`isAvailable = nonNullCount > 0`, `isInvertedAxis = (metric == LapOverlayMetric.paceGap)`, enforcing minimum vertical axis spans: `grade: [-3, +3]` centered/spanning 0, `paceGap: >= 30 s/km`, `heartRate: >= 10 bpm`, `power: >= 30 W`, `cadence: >= 10 spm`, `gct: >= 20 ms`, `kLeg: >= 2.0 kN/m`).
   - **3-Layer Polyline Partitioning, Boundary Stitch & Dual-Tier RDP (§11.1.3–11.1.4)**:
     - For each `EditableLap E_k`: extracts valid GPS vertices, splits into sub-polylines on `isGpsTrackBreak == true`, and for $k > 1$ prepends `E_{k-1}`'s last valid GPS vertex as a render-only leading vertex (`isRenderStitch = true`) iff `!first.isGpsTrackBreak && (first.elapsedSec - prevLast.elapsedSec) <= 3.0 && haversine(prevLast, first) <= 45.0`.
     - **Dual-Tier RDP** (`simplifyPolylineRdp(List<GpsVertex> segment, double epsilonMeters)` using local equirectangular projection around segment mean latitude $\bar{\phi}$: $\Delta x = R_\oplus \cos\bar{\phi}\cdot\Delta\lambda$, $\Delta y = R_\oplus\cdot\Delta\phi$):
       - **Selected Lap**: un-simplified 1 Hz if `rawVertexCount <= 1500`; otherwise RDP with `epsilon = 1.5 m` per track-break sub-segment (always pinning `A`, `B`, and break endpoints).
       - **Background Laps (Excluded + Included Non-Selected)**: if summed raw background vertices `> 2500`, applies per-sub-segment RDP with `epsilon = 3.0 m` (pinning first/last valid vertices).
     - **Closed-Loop Guard & Directional Chevrons (§11.3.1)**:
       - Computes `isClosedLoopOverlap = (startPoint != null && endPoint != null && haversine(start, end) < 15.0)` and `endBackwardTangentRad` from the last distinct vertex pair before `B`.
       - Walks selected lap's un-simplified valid sub-segments accumulating geodesic distance; emits a `DirectionalChevron(lat, lon, bearingRad)` every $\Delta s = \text{clamp}(D_{\text{lap}} / 6.0,\; 120.0,\; 350.0)\text{ m}$ skipping within `40.0 m` of `A` and `B`.
2. **Pure Polyline Color Classifiers (§11.3.2–11.3.3)**:
   - `static GradeColorBand classifyGradeBand(double midpointGradePercent)`:
     - `< -4.0` → `steepDownhill`; `< -1.5` → `moderateDownhill`; `<= 1.5` → `flat`; `<= 4.0` → `moderateUphill`; `> 4.0` → `steepUphill`.
   - `static PaceColorBand classifyPaceBand(double smoothed5sSpeedMs, RunnerProfile profile, SessionRunType runType)`:
     - Let $v_{\text{LT}} = 1000.0 / \text{profile.thresholdPaceSecPerKm}$, `c = runType.coefficients`, $IF = \tilde{v} / v_{\text{LT}}$:
     - `smoothed5sSpeedMs < 1.80 || IF < c.ifMin - 2.0 * c.deltaIfWarn` → `stopSlow`
     - `IF < c.ifMin` → `slowerThanTarget`
     - `IF <= c.ifMax` → `onTarget`
     - `IF <= c.ifMax + c.deltaIfWarn` → `briskAboveTarget`
     - `else` → `fastSurge`
   - `static PaceColorTargetBracket buildPaceTargetBracket(RunnerProfile profile, SessionRunType runType)`:
     - `fastTargetPaceSecPerKm = 1000.0 / (vLt * c.ifMax)`
     - `slowTargetPaceSecPerKm = 1000.0 / (vLt * c.ifMin)`
3. **Pure Max-2 FIFO Overlay Reducer (§11.4.3)**:
   - `static List<LapOverlayMetric> toggleOverlayFifo(List<LapOverlayMetric> current, LapOverlayMetric tapped, {int maxOverlays = 2})`:
     - If `current.contains(tapped)` $\implies$ return `[...current]..remove(tapped)` (if Primary is removed while Secondary exists, Secondary naturally promotes to index `0`).
     - If `current.length < maxOverlays` $\implies$ return `[...current, tapped]`.
     - Else $\implies$ return `[...current.sublist(current.length - maxOverlays + 1), tapped]` (drops oldest at index `0`, promotes index `1` to Primary, inserts `tapped` as Secondary).
4. **Pure $O(\log N_k)$ Distance Scrub Resolver (§11.4.4)**:
   - `static LapScrubSnapshot? resolveScrub(LapInspectorData data, double normalizedFraction)`:
     - Clamps `u = normalizedFraction.clamp(0.0, 1.0)`, computes `targetLocal = u * data.terrain.distanceM`, `targetRaw = data.terrain.rawStartDistanceM + targetLocal`.
     - Binary searches `data.profileSamples` on `rawDistanceM` to locate bounding indices `(lo, hi)` and nearest sample `nearest`.
     - **Smooth GPS Interpolation**: If `lo != hi`, both `sLo.isGpsValid && sHi.isGpsValid`, `!sHi.isGpsTrackBreak`, `(sHi.rawElapsedSec - sLo.rawElapsedSec) <= 4.0`, and `sHi.rawDistanceM > sLo.rawDistanceM`: linearly interpolates `(lat, lon)` with `alpha = ((targetRaw - sLo.rawDistanceM) / (sHi.rawDistanceM - sLo.rawDistanceM)).clamp(0.0, 1.0)`.
     - **Nearest-Valid Fallback**: Else if `nearest.isGpsValid`, uses `(nearest.latitudeDeg, nearest.longitudeDeg)`; else scans outward symmetrically from `nearest` within `±15.0 s` OR `±75.0 m` inside `data.profileSamples`; if none found, sets `hasBeacon = false` (beacon hides cleanly while chart crosshair & readout remain active).

---

### 12.3 Reactive State Management in `AppController` & `US-43` Scroll-Preservation Contract

Extend `lib/state/app_controller.dart` with lightweight, memoized Inspector state (in-memory only; zero `StorageAdapter` persistence):

1. **Session State Fields & Memoization**:
   - `int? _inspectedLapIndex;` (`null` when closed; 1-based `EditableLap.lapIndex` when open)
   - `MapTileStyle _mapTileStyle = MapTileStyle.darkMatter;`
   - `MapRouteColorMode _mapColorMode = MapRouteColorMode.highlight;`
   - `List<LapOverlayMetric> _activeLapOverlays = const [LapOverlayMetric.paceGap];`
   - `final LapInspectorService _lapInspectorService;`
   - Memoization cache: `LapInspectorData? _cachedInspectorData; int _cachedInspectorRevision = -1; int? _cachedInspectorLapIndex;`
   - Getter `LapInspectorData? get inspectedLapData`: returns cached instance if `_inspectedLapIndex != null && _cachedInspectorRevision == _analysisRevision && _cachedInspectorLapIndex == _inspectedLapIndex`, else computes via `_lapInspectorService.buildLapInspectorData(...)` and caches.
2. **Inspector Mutators (Zero Re-Analysis, Zero `analysisRevision` Increment)**:
   - `void openLapInspector(int lapIndex)`: validates `lapIndex` exists in `_analyzedActivity.includedLaps`, sets `_inspectedLapIndex = lapIndex`, prunes any active overlay unavailable in the newly inspected lap only if needed (or retains valid selections cleanly; falls back to `[LapOverlayMetric.paceGap]` only if active list becomes empty on open), calls `notifyListeners()`.
   - `void closeLapInspector()`: if `_inspectedLapIndex != null`, sets `_inspectedLapIndex = null`, `_cachedInspectorData = null`, calls `notifyListeners()`.
   - `void stepInspectedLap(int delta)`: finds current position `idx` inside `_analyzedActivity.includedLaps`, computes `next = (idx + delta).clamp(0, included.length - 1)`, calls `openLapInspector(included[next].lapIndex)`.
   - `void setMapTileStyle(MapTileStyle style)` / `void setMapColorMode(MapRouteColorMode mode)`: updates field and calls `notifyListeners()`.
   - `void toggleLapOverlay(LapOverlayMetric metric)`: checks `inspectedLapData?.overlayStats[metric]?.isAvailable == true` (no-op if sensor unavailable), applies `LapInspectorService.toggleOverlayFifo(_activeLapOverlays, metric)`, calls `notifyListeners()`.
3. **Lifecycle Coupling with Activity Load & Live Re-Analysis**:
   - Inside `ingestAndAnalyzeBytes(...)`: resets `_inspectedLapIndex = null`, `_cachedInspectorData = null`, `_activeLapOverlays = const [LapOverlayMetric.paceGap]`.
   - Inside `_runAnalyzePrepared()`: invalidates `_cachedInspectorData = null`; if `_inspectedLapIndex != null`:
     - If `_analyzedActivity!.includedLaps.any((l) => l.lapIndex == _inspectedLapIndex)`: keeps `_inspectedLapIndex` open (recomputing dynamic Pace bracket, `k_leg`, phase pill, and localized strings reactively).
     - Else if `_analyzedActivity!.includedLaps.isNotEmpty`: re-anchors `_inspectedLapIndex` to the included lap with minimum `(l.lapIndex - _inspectedLapIndex!).abs()`.
     - Else: closes (`_inspectedLapIndex = null`).
4. **60 FPS Scrub Isolation & `US-43` Scroll Preservation Guarantee**:
   - **Never** store live scrub fraction on `AppController`. `LapInspectorContent` owns a local `final ValueNotifier<double?> _scrubFraction = ValueNotifier<double?>(null);` (reset to `null` in `didUpdateWidget` whenever `data.lapIndex` changes).
   - `DashboardScreen` wraps its `Scaffold.body` `SafeArea` child in a persistent `Stack`:
     - Child 0: the **exact existing `Column(crossAxisAlignment: CrossAxisAlignment.stretch)` (`TopControlBar` + `Expanded(child: SingleChildScrollView(key: ValueKey('dashboard_main_scroll_view'), ...))` containing scrolling `ActivityBanner` + dashboard tiers)** — mounted at the exact same widget-tree position regardless of whether `controller.isLapInspectorOpen` is `true` or `false`.
     - Child 1: `if (controller.isLapInspectorOpen && controller.inspectedLapData != null) LapInspectorHost(controller: controller, data: controller.inspectedLapData!)`.
   - Because opening, switching, stepping, or closing the Inspector neither increments `_analysisRevision` nor mutates the element tree of `dashboard_main_scroll_view`, `ScrollController.offset` is **mathematically invariant (`0.0 px` drift)** across all Inspector interactions on both desktop and mobile.

---

### 12.4 Responsive UI Component Architecture (`lib/ui/tier4_splits/lap_inspector/` & `SplitsHeatmapTable`)

#### 12.4.1 Modular UI File Layout

| File Path | Responsibility |
| :--- | :--- |
| `lib/ui/tier4_splits/lap_inspector/map_tile_provider.dart` | `MapTileBuilder`, `LapMapTileProviderScope` (`InheritedWidget`), `defaultNetworkMapTileBuilder`, `offlineProceduralMapTileBuilder` |
| `lib/ui/tier4_splits/lap_inspector/slippy_map_viewport.dart` | Pure-Flutter Web Mercator XYZ tile viewport, `maxNativeZoom` over-zoom scaling, animated `fitBounds`, scroll-safe pan/pinch + modifier-gated wheel zoom, `RepaintBoundary` 3-layer route `CustomPainter` + `ValueListenableBuilder` 60 FPS scrub beacon |
| `lib/ui/tier4_splits/lap_inspector/lap_inspector_header.dart` | Identity (`Lap N`, Phase Pill, Raw Span, Close `×`), sequential `◀ Prev / Next ▶` included-lap stepper (`i / M`), responsive 6-tile KPI strip (`Pace`, `GAP`, `Avg HR`, `+D / -D`, `Avg Grade`, `Peak Uphill / Downhill`) |
| `lib/ui/tier4_splits/lap_inspector/lap_gps_map_view.dart` | 3-way tile selector (`Dark Matter`/`OSM`/`Topo`), 3-way color selector (`Clean Highlight`/`Grade`/`Pace`), inline Grade/Pace dynamic legends, `SlippyMapViewport` with floating `Fit Lap`/`Fit Full Run`, `+`/`-` zoom buttons, attribution badge, and Indoor/No-GPS fallback card |
| `lib/ui/tier4_splits/lap_inspector/lap_elevation_overlay_chart.dart` | 7-stream overlay chip bar (disabled states + tooltips + `Up to 2 overlays` hint), live `ValueListenableBuilder` readout strip, `RepaintBoundary` dual-axis `CustomPainter` (`12.0 m` Left Y-Axis elevation, Right Y-Axis Primary overlay, Secondary dashed overlay + range pill), scroll-safe hover & horizontal-drag scrub |
| `lib/ui/tier4_splits/lap_inspector/lap_inspector_content.dart` | Stateful coordinator owning `ValueNotifier<double?> _scrubFraction`, composing Header + Map View + Elevation/Overlay Chart + privacy footer inside desktop `SingleChildScrollView` or mobile sheet's `ScrollController` |
| `lib/ui/tier4_splits/lap_inspector/lap_inspector_host.dart` | Responsive overlay shell: Desktop (`>= 1024 px`) non-blocking right-side drawer (`480–540 px` wide, backdrop click + `Esc` dismiss); Mobile/Tablet (`< 1024 px`) `DraggableScrollableSheet` (`0.86` initial, `0.96` max, drag handle, swipe-down & backdrop dismiss) |

#### 12.4.2 Key Widget & Interaction Details

1. **Desktop Right-Side Drawer (`>= 1024 px`) vs. Mobile/Tablet Sheet (`< 1024 px`) (`lap_inspector_host.dart`)**:
   - Wrapped in `CallbackShortcuts(bindings: {const SingleActivator(LogicalKeyboardKey.escape): controller.closeLapInspector}, child: Focus(autofocus: true, ...))`.
   - **Desktop (`Responsive.isDesktop(context)`)**: Translucent scrim (`Colors.black.withOpacity(0.32)`, `ValueKey('lap_inspector_backdrop')`, `onTap: controller.closeLapInspector`) + right-aligned container (`ValueKey('lap_inspector_desktop_drawer')`, `width: (screenW * 0.38).clamp(480.0, 540.0)`, surface `#0F172A`, left border `LabTheme.primaryCyan.withOpacity(0.45)`, subtle drop shadow) hosting `LapInspectorContent`.
   - **Mobile & Tablet (`< 1024 px`)**: Scrim (`Colors.black.withOpacity(0.50)`, `ValueKey('lap_inspector_backdrop')`) + `NotificationListener<DraggableScrollableNotification>` (auto-closing when `extent <= 0.38`) wrapping `DraggableScrollableSheet(key: const ValueKey('lap_inspector_mobile_sheet'), initialChildSize: 0.86, minChildSize: 0.35, maxChildSize: 0.96, snap: true, snapSizes: const [0.86, 0.96])` with `16 px` top rounded corners, centered `36×4 px` drag handle, and `LapInspectorContent(scrollController: sheetScrollController)`.
2. **Map Visuals & Scroll Safety (`slippy_map_viewport.dart` & `lap_gps_map_view.dart`)**:
   - **3-Layer Route Painter** (`_LapRoutePainter`):
     - Layer 1 (Excluded): `#64748B` at `0.40` alpha, `2.2 px`, dashed `[6.0, 4.0]`.
     - Layer 2 (Included Non-Selected): `style == MapTileStyle.darkMatter ? Color(0xFF38BDF8) : Color(0xFF0284C7)` at `0.52` alpha, `2.8 px` solid.
     - Layer 3 (Selected Lap): First paints continuous dark outer halo/casing (`#0B0F19`, `0.88` alpha, `8.0 px`, `StrokeCap.round`, `StrokeJoin.round`), then paints `4.8 px` colored foreground (`Clean Highlight` phase accent / `Grade` 5-band / `Pace` 5-band), then draws rotated white directional chevrons (`➤`, `#0B0F19` `1.6 px` stroke + `#FFFFFF` fill) along `data.selectedLapPolyline.chevrons`, then paints circular `22 px` Start **`A`** (`#10B981`) and End **`B`** (`#EF4444`) badges (offsetting `B` by `14.0 px` along `endBackwardTangentRad` whenever `isClosedLoopOverlap == true`).
   - **Live Scrub Beacon Painter** (`_ScrubBeaconPainter`, `repaint: scrubFraction`): resolves `LapInspectorService.resolveScrub(data, u)`, projects `(beaconLatDeg, beaconLonDeg)` to pixel `(px, py)`, and paints outer `#0B0F19` halo (`radius 7.5 px`), active accent ring (`radius 6.0 px`), and bright `#FFFFFF` core (`radius 3.0 px`).
   - **Scroll-Safe Gesture Handling (`US-13`)**:
     - `GestureDetector(behavior: HitTestBehavior.opaque, onScaleStart: ..., onScaleUpdate: ...)` handles 1-finger drag-pan and 2-finger pinch-zoom strictly inside the map `ClipRect`.
     - `Listener(onPointerSignal: ...)` inspects `PointerScrollEvent` and **only** zooms if `HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed`; plain mouse-wheel and two-finger trackpad scrolling are **ignored** so they bubble unobstructed to the parent `Scrollable`.
     - Floating controls: `Fit Lap` (`lap_inspector_fit_lap_btn`), `Fit Full Run` (`lap_inspector_fit_run_btn`), Zoom In `+` (`lap_inspector_zoom_in_btn`), Zoom Out `-` (`lap_inspector_zoom_out_btn`), and attribution pill (`lap_inspector_map_attribution`).
3. **`LapElevationOverlayChart` (`lap_elevation_overlay_chart.dart`)**:
   - **Zero-Overflow Chip Bar**: `Wrap(spacing: 6, runSpacing: 6)` of all 7 `LapOverlayMetric` chips (`ValueKey('lap_inspector_overlay_chip_${metric.name}')`). Primary active chip shows solid color dot; Secondary active chip shows dashed indicator + live physical min–max range pill (e.g., `HR: 154–166 bpm`); unavailable chips (`!stats.isAvailable`) render at `0.38` opacity with `Tooltip(message: s.lapInspectorSensorUnavailable)` and null `onTap`.
   - **Chart Canvas (`RepaintBoundary` + `CustomPaint(repaint: scrubFraction)`)**:
     - Plots shaded elevation terrain polygon (`#64748B` `0.24` fill + `#94A3B8` `1.5 px` ridge) against `elevationAxisMinM..elevationAxisMaxM` (Left Y-Axis, `m`, guaranteed `>= 12.0 m` span).
     - Plots Overlay #1 on Right Y-Axis (solid `2.0 px` stroke + colored top/bottom labels; `paceGap` draws solid Cyan Pace + dashed Sky GAP with **inverted** axis; `grade` draws dashed `0.0%` horizontal reference line).
     - Plots Overlay #2 on its own independent `[axisMin, axisMax]` range as a dashed `[5, 3]` `1.8 px` stroke.
     - **Scroll-Safe Touch Scrub**: `MouseRegion(onHover, onExit)` + `GestureDetector(onTapDown, onHorizontalDragStart, onHorizontalDragUpdate, onHorizontalDragEnd)` — strictly **no** vertical drag recognizers so mobile vertical sheet scrolling works seamlessly.
4. **Tier 4 (`SplitsHeatmapTable`) Updates (`lib/ui/tier4_splits/splits_heatmap_table.dart`)**:
   - Local `int? _hoveredLapIndex` synchronizes hover tint across frozen Column 1 (`tier4_lap_row_frozen_$lapIdx`) and scrolling Columns 2–18 (`tier4_lap_row_metrics_$lapIdx`).
   - Active inspected row (`controller.inspectedLapIndex == lapIdx`) renders `LabTheme.primaryCyan.withOpacity(0.14)` background + `3.0 px` left `LabTheme.primaryCyan` indicator on frozen Column 1.
   - `_buildSplitCell` adds a compact `14 px` `Icons.map_outlined` cue (`ValueKey('tier4_lap_map_cue_$lapIdx')`) wrapped in `Tooltip(message: s.lapInspectorOpenTooltip)` inside the frozen `SPLIT` cell (widening `_kFrozenColWidth` cleanly to `140.0` so `Lap 29 + Phase + Pin` never truncates in `EN` or `IT`).
   - Updates `ChartReadingGuideBuilder` `'chart7b_splits_table'` copy in `EN` and `IT` to document clicking/tapping any lap row to open the On-Demand Lap GPS Map & Elevation Inspector.
   - Implements 100% of canonical bilingual keys from Domain Guidelines §11.6 (`39` keys) + PRD §12.4 (`15` keys) in `lib/l10n/app_strings.dart`.

---

### 12.5 Diagnostic Exporter, Automated Docker Test Suite & Golden Visual Evidence (`31`–`36`)

All checks execute strictly inside Docker (`./scripts/analyze.sh`, `./scripts/test.sh`, `./scripts/generate-reports.sh`) with zero host dependencies and zero external network calls during tests:

1. **Pure-Dart Unit & Counter-Tests (`test/unit/lap_inspector_test.dart`)**:
   - **Stage 1B GPS Hygiene**: `isCoordSane` rejects `null`, `NaN`, `±90°`, `0x7FFFFFFF`-derived out-of-bounds, and `(0.0, 0.0)` Null-Island; start-anchor consensus ignores cold-lock glitch at `i = 0`; sequential gate rejects `500 m / 1 s` teleport spike without distorting track bounds; tunnel/pause `dt > 10 s` sets `isGpsTrackBreak = true` on valid re-anchor; $\le 3\text{ s}$ micro-gap interpolates smoothly while `> 3 s` gap stays `null`.
   - **Indoor vs. Outdoor Detection**: `24915433799.zip` and `25271317917.zip` evaluate `hasValidGpsTrack == true`; synthetic GPS-less treadmill (`null` coords) and stationary indoor GPS drift (`d_bbox = 12 m < 25 m`) evaluate `hasValidGpsTrack == false`.
   - **Dual-Tier RDP & Boundary Stitch**: Selected lap `<= 1500` stays 100% un-simplified; synthetic `2000`-point lap simplifies with `1.5 m` tolerance pinning `A`/`B`/track breaks; marathon background `> 2500` compresses with `3.0 m` tolerance; boundary stitch connects adjacent laps cleanly without double-counting telemetry.
   - **Exact `SplitSummary` Identity**: Across all 29 laps of `24915433799.zip` and all 10 laps of `25271317917.zip`, verifies `Inspector.elevationGainM == SplitSummary.elevationGainM` (`±0.01 m`), `Inspector.elevationLossM == SplitSummary.elevationLossM` (`±0.01 m`), `Inspector.avgGradePercent == SplitSummary.avgGradePercent` (`±0.01%`), and `g_down <= avgGrade <= g_up` inside `[-30%, +30%]`.
   - **Coloring, Framing, FIFO & Scrub**: Verifies all 5 Minetti Grade bands, Profile + `SessionRunType` dynamic Pace bands (`CV` `4:24–4:46 /km` vs `LL` `5:02–5:44 /km`), `12.0 m` elevation span floor on flat track `Lap 2` (`25271317917.zip`), inverted `paceGap` vs standard `gct` axis orientation, Max-2 FIFO overlay replacement, sensor-unavailable `isAvailable == false` flags, $O(\log N_k)$ scrub interpolation + GPS dropout nearest-valid fallback, and `WebMercatorProjection.fitBounds` (`80.0 m` floor, `z <= 19`).
   - **Zero Sprint 1–7 Regression**: Verifies `24915433799.zip` (`84 / 100`) and `25271317917.zip` (`71 / 100`) remain bit-identical.
2. **Offline-Deterministic Multi-Viewport Widget & Interaction Tests (`test/widget/lap_inspector_widget_test.dart`)**:
   - Wrapped in `LapMapTileProviderScope(tileBuilder: offlineProceduralMapTileBuilder, ...)`.
   - Verifies zero `FlutterError` / `RenderFlex` overflows across **`375×812`**, **`812×375`**, **`768×1024`**, and **`1440×900`** in both **`EN`** and **`IT`**.
   - Verifies Tier 4 row tap opens desktop drawer (`>= 1024 px`) / mobile `DraggableScrollableSheet` (`< 1024 px`), highlights active row across frozen & scrolling panes, preserves exact `dashboard_main_scroll_view` `ScrollController.offset` (`US-43`) across open/step/close, steps `Prev`/`Next` across non-contiguous included laps (`L2 → L4 → L6 → L8`), switches `Dark Matter`/`OSM`/`Topo` & `Clean Highlight`/`Grade`/`Pace`, enforces Max-2 FIFO overlay chip toggling & disables missing-sensor chips, updates live scrub readout on hover/horizontal drag, dismisses on `Esc`/backdrop/Close, and renders the bilingual `"Indoor / No GPS Track"` fallback card on a GPS-less activity while keeping the elevation/overlay chart interactive.
3. **Dual-Fixture Diagnostic Report Extension (`lib/domain/services/diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart`)**:
   - Appends `sprint8LapInspector` section to `diagnostic-report.json` and `diagnostic-report.md` auditing `gpsTrackQuality`, RDP compression ratios, full per-lap terrain & `zPlotSpanM` tables for `24915433799.zip` and `25271317917.zip`, `PaceColorTargetBracket` outputs, and synthetic indoor/teleport counter-test outcomes.
4. **Sprint 8 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/31`–`36`)**:
   - Appended to `test/goldens/dashboard_screenshots_test.dart` using `LapMapTileProviderScope(tileBuilder: offlineProceduralMapTileBuilder, ...)` and emitted automatically by `./scripts/generate-reports.sh`:
     - `31-sprint8-desktop-lap-inspector-hilly-grade.png` (`1440×900`)
     - `32-sprint8-desktop-track-4x1600m-pace-layers.png` (`1440×900`)
     - `33-sprint8-map-styles-topo-and-osm.png` (`1440×900`)
     - `34-sprint8-italian-inspector-overlays-and-scrub.png` (`1440×900`)
     - `35-sprint8-mobile-portrait-inspector-sheet.png` (`390×844`)
     - `36-sprint8-indoor-no-gps-fallback.png` (`1440×900`)

---

## 13. Sprint 9 (`v1.8 Evolution`) Architecture — Automatic Hardware & Sensor Placement Detection + TCX / Degraded-Telemetry Support (`US-51` – `US-56`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-51` (Offline FIT Hardware Registry, `mesg 0`/`23`/`147`/`206`/`207` Extraction, Peripheral Filtering, HR Provenance & `HardwareDetailsSheet`), `US-52` (Gate 0 + 5-Level Deterministic Sensor Placement Auto-Inference & Mandatory `PlacementWarningBanner`), `US-53` (Athlete-Only `RunnerProfile` Cleanup & Backward-Compatible `ProfileManagerModal`), `US-54` (Zero-Dependency Pure-Dart `.tcx` / `.zip`-TCX Ingestion, 5-Point Smartphone-GPS Speed Hygiene, Adaptive Stage 2 Active Gate & 3-Sample Startup UX), `US-55` (Weight-Renormalized Nullable 4-Pillar Health Scoring, Nullable `PaceBucketSummary`, Scoped `VirtualCoach` & Degraded-Telemetry Tiers 1–4 UX), `US-56` (Sprint 9 `EN`/`IT` Localization, Tri-Fixture Diagnostic Report, 4-Viewport Docker Test Suite & Golden PNGs `37`–`42`).

---

### 13.1 Architectural Decisions & Zero-Dependency Principles

1. **Zero New `pubspec.yaml` Dependencies**:
   - `pubspec.yaml` retains strictly `flutter` and `archive: ^3.6.1`.
   - **TCX XML v2 Parsing (`lib/data/tcx/tcx_parser.dart`)**: Implemented as a lightweight, zero-dependency, single-pass pure-Dart tag-scanning parser (handles UTF-8 BOM stripping, XML entity unescaping, namespace-agnostic `<*RunCadence>`/`<*Speed>`/`<*Watts>`, `<Creator>`, `<Lap>`, and `<Trackpoint>` in `< 15 ms` on Dart Web without external `xml` package bloat).
   - **Bundled 3rd Sample Asset**: Add `- test/fixtures/25136401457.zip` to `flutter.assets:` in `pubspec.yaml`.
2. **Strict Layer Purity (`lib/AGENTS.md`)**:
   - `lib/domain/` maintains **zero** `package:flutter/` and **zero** `lib/data/` imports.
   - `FitDeviceRegistry` and `HardwareDetectionService` live inside `lib/domain/services/` as 100% offline, stateless pure-Dart services operating strictly on `RawFitActivity` metadata (`fileId`, `devices`, `pairedSensors`, `developerDataIds`, `records`).
3. **Single Source of Hardware Ownership**:
   - All hardware identity, HR source provenance, `SensorPlacementTier`, `DetectedPlacementConfidence`, and `isStrydPower` are owned exclusively by per-activity `DetectedHardwareProfile` (computed once inside `ActivityAnalyzer.prepare(...)` and attached to both `PreparedRawActivity` and `AnalyzedActivity`).
   - `RunnerProfile` becomes strictly athlete-intrinsic (anthropometrics & physiological anchors only); `fromJson` silently ignores legacy persisted hardware keys for 100% browser `localStorage` compatibility.
4. **Bit-for-Bit Sprint 1–8 Invariance**:
   - Full-telemetry `.fit` fixtures (`24915433799.zip` `84/100` and `25271317917.zip` `71/100`) remain numerically identical to Sprint 8 while fixing the reported `Garmin Epix 2 Pro` → **`Garmin fēnix 8 AMOLED (47/51mm)`** bug on `25271317917.zip` and excluding Bluetooth audio (`OpenRun by Shokz`).

---

### 13.2 Pure-Dart Hardware Models, FIT Metadata Extraction & Offline Registry (`US-51`, `US-52`)

#### 13.2.1 File Layout & Migration Map

| Action | File Path | Responsibility |
| :--- | :--- | :--- |
| **CREATE** | `lib/domain/models/detected_hardware.dart` | `ActivitySourceFormat`, `HrSourceType`, `DetectedPlacementConfidence`, `PlacementInferenceReason`, `SensorProtocol`, `DetectedDeviceRole`, `DetectedDevice`, `TelemetryStreamAvailability`, `DetectedHardwareProfile` |
| **CREATE** | `lib/domain/services/fit_device_registry.dart` | 100% offline manufacturer/product/RD-capability/wrist-RD lookup tables & audio-peripheral blocklist |
| **CREATE** | `lib/domain/services/hardware_detection_service.dart` | Stateless pure-Dart hardware resolver, 4-level HR provenance classifier, and Gate 0 + 5-level sensor placement auto-inference engine |
| **CREATE** | `lib/data/tcx/tcx_parser.dart` | Zero-dependency pure-Dart TCX XML v2 parser + single-leg cadence doubling + 5-point centered smartphone-GPS speed derivation |
| **MODIFY** | `lib/domain/models/raw_fit_activity.dart` | Add `ActivitySourceFormat sourceFormat`, `RawFileId? fileId`, `List<RawPairedSensorInfo> pairedSensors`, `List<RawDeveloperDataInfo> developerDataIds`; extend `RawDeviceInfo` (`batteryLevelPercent`, `batteryVoltage`, `antDeviceNumber`, `macAddressHex`, `productName`, `isSmartphoneApp`); remove hardcoded `'Garmin Epix 2 Pro'` assumptions |
| **MODIFY** | `lib/data/fit/activity_ingestor.dart` | Dispatch `.fit` / `.tcx` / `.zip` (`.fit` first, then `.tcx`); decode `mesg 0` (`file_id`), fixed `mesg 23` (`device_info`: separate `f[1]` `device_type` from `f[25]` `source_type` + `f[10]`/`f[21]`/`f[24]`/`f[27]`/`f[29]`/`f[32]`), `mesg 147` (paired friendly names with audio exclusion `f[52]==22 \|\| f[73]==4`), `mesg 206`/`207` (`field_description`/`developer_data_id` for Stryd detection); merge start/end `device_info` snapshots cleanly |
| **MODIFY** | `lib/domain/models/runner_profile.dart` | Remove `watchModel`, `hrSensorModel`, `dynamicsSensorModel`, `sensorTier`; rename default profile to `'Default Runner'`; keep `SensorPlacementTier` enum & backward-compatible `fromJson` |
| **MODIFY** | `lib/domain/models/coaching_insight.dart` | Add `PillarTelemetryScope`, `PillarScoreDetail`; make `HealthPillarScores` scores nullable (`int?`) + add `availablePillarCount`, `isPartialTelemetry`, and 4 `PillarScoreDetail` fields |
| **MODIFY** | `lib/domain/models/analyzed_activity.dart` | Attach `DetectedHardwareProfile detectedHardware`; make `PaceBucketSummary` RD/cadence/step fields nullable (`double?`) |
| **MODIFY** | `lib/domain/models/heuristic_phase_detection.dart` | Attach `DetectedHardwareProfile detectedHardware` to `PreparedRawActivity` |

#### 13.2.2 FIT Message Decoding Upgrades (`lib/data/fit/activity_ingestor.dart`)

1. **`mesg 0` (`file_id`) → `RawFileId`**:
   - Decodes `f[1]` (`manufacturerId`), `f[2]` (`productId`), `f[3]` (`serialNumber`), `f[8]` (`productName` if present). Provides authoritative primary-recorder fallback when `device_info` lacks `device_index == 0`.
2. **`mesg 23` (`device_info`) → `RawDeviceInfo` (Bug Fix)**:
   - **Fixes legacy bug** where `f[25]` (`source_type`) was coalesced into `deviceType`: parse `deviceType = f[1] as int?` and `sourceType = f[25] as int?` strictly separately.
   - Extract `deviceIndex = f[0]`, `manufacturerId = f[2]`, `serialNumber = f[3]`, `productId = f[4]`, `softwareVersion = (f[5] is num) ? f[5] / 100.0 : null`, `batteryVoltage = (f[10] is num) ? f[10] / 256.0 : null`, `batteryStatus = f[11] as int?`, `antDeviceNumber = (f[21] ?? f[24]) as int?`, `productName = f[27] as String?`, `macAddressHex` from non-`0xFF` bytes of `f[29]`, and `batteryLevelPercent = (f[32] is int && f[32] <= 100) ? f[32] : null`.
   - **Remove legacy hardcoded `'Garmin Epix 2 Pro'`** completely.
   - **Rich Snapshot Merge**: Garmin watches emit `device_info` at activity start and end (battery % often appears in the later message). Deduplicate by key `(deviceIndex, sourceType, deviceType, manufacturerId, productId, serialNumber ?? antDeviceNumber)` while preserving the richest non-null `softwareVersion`, `batteryLevelPercent`, `batteryStatus`, `batteryVoltage`, `macAddressHex`, and `productName` across snapshots, and retaining `sourceType == 5 && deviceType == 8` (`local_device_type == 8` OHR) so `HardwareDetectionService` can verify optical wrist HR.
3. **`mesg 147` (Garmin Paired Sensor Metadata) → `RawPairedSensorInfo`** *(binary-verified against real fixtures `24915433799.zip` and `25271317917.zip`)*:
   - Decodes `antSensorId = f[0] as int?` (matches `device_info` `f[24]`), `friendlyName = f[2] as String?`, `productId = f[32] as int?`, `manufacturerId = f[33] as int?`, `softwareVersion = (f[34] is num) ? f[34] / 100.0 : null`, `macAddressHex` from non-`0xFF` bytes of `f[50]` (matches `device_info` `f[29]`), `sensorTypeCode = f[52] as int?`, `connectionType = f[73] as int?`, `serialNumber = f[97] as int?`.
   - **Hard Audio Filter**: Immediately skip any `mesg 147` record where `sensorTypeCode == 22 || connectionType == 4` or `FitDeviceRegistry.isAudioPeripheralName(friendlyName)` is `true` (guarantees `OpenRun by Shokz` and all Bluetooth headphones are dropped at ingestion).
4. **`mesg 207` (`developer_data_id`) & `mesg 206` (`field_description`) → `RawDeveloperDataInfo`**:
   - Decodes `developerDataIndex = f[3]`, `manufacturerId = f[2]`, `applicationIdBytes = f[1]`, and attaches matching `field_description` field names (`f[3]`) so `HardwareDetectionService` can confirm Stryd developer fields (`manufacturerId == 265`, Stryd UUID prefix, or field name matching `stryd`/`leg spring stiffness`/`form power`) unambiguously.

#### 13.2.3 Offline Registry (`lib/domain/services/fit_device_registry.dart`)

1. **Manufacturers Map**: `1: 'Garmin'`, `15: 'Dynastream'`, `23: 'Suunto'`, `32: 'Wahoo Fitness'`, `113: 'RunScribe'`, `123: 'Polar'`, `255: 'Apple'`, `265: 'Stryd'`, `294: 'COROS'`, `312: 'Zwift'`.
2. **Garmin Primary Recorders & Wrist-RD Capability Flag (`GarminProductSpec { name, isWristRdCapable, isRdCapableStrap, isWaistRdPod, isHrOnlyStrap }`)**:
   - **Watches**:
     - `4312`: `Garmin Epix Pro (Gen 2) 42mm` (`wristRd: true`)
     - `4313`: `Garmin Epix Pro (Gen 2) 47mm` (`wristRd: true`) *(matches `24915433799.zip`)*
     - `4314`: `Garmin Epix Pro (Gen 2) 51mm` (`wristRd: true`)
     - `3943`: `Garmin Epix (Gen 2)` (`wristRd: true`)
     - `4532`: `Garmin fēnix 8 Solar (47mm)` (`wristRd: true`)
     - `4533`: `Garmin fēnix 8 Solar (51mm)` (`wristRd: true`)
     - `4534`: `Garmin fēnix 8 AMOLED (43mm)` (`wristRd: true`)
     - `4536`: `Garmin fēnix 8 AMOLED (47/51mm)` (`wristRd: true`) *(matches `25271317917.zip`)*
     - `4666`: `Garmin fēnix E` (`wristRd: true`)
     - `3905`/`3906`/`3907`: `Garmin fēnix 7S / 7 / 7X` (`wristRd: true`); `4374`/`4375`/`4376`: `Garmin fēnix 7S / 7 / 7X Pro` (`wristRd: true`)
     - `3990`/`3991`/`3992`/`3993`: `Garmin Forerunner 255 / 255S / Music` (`wristRd: true`); `4257`/`4258`: `Garmin Forerunner 265 / 265S` (`wristRd: true`)
     - `4024`: `Garmin Forerunner 955` (`wristRd: true`); `4315`: `Garmin Forerunner 965` (`wristRd: true`); `4570`/`4571`: `Garmin Forerunner 570 / 970` (`wristRd: true`)
     - `4341`: `Garmin Enduro 2` (`wristRd: true`); `4575`: `Garmin Enduro 3` (`wristRd: true`)
     - `4135`/`4535`: `Garmin tactix 7 Pro / 8` (`wristRd: true`); `4105`: `Garmin MARQ (Gen 2)` (`wristRd: true`); `4260`/`4600`: `Garmin Venu 3 / 4` (`wristRd: true`); `4585`: `Garmin Instinct 3` (`wristRd: true`)
   - **External Running Sensors**:
     - `2593`: `Garmin Running Dynamics Pod` (`isWaistRdPod: true`)
     - `4606`: `Garmin HRM 200` (`isHrOnlyStrap: true`, **`isRdCapableStrap: false`** — critical HRM-200 guard!)
     - `3299`: `Garmin HRM-Dual` (`isHrOnlyStrap: true`, `isRdCapableStrap: false`)
     - `1752`, `2327`: `Garmin HRM-Run` (`isRdCapableStrap: true`)
     - `1743`: `Garmin HRM-Tri` (`isRdCapableStrap: true`)
     - `3300`: `Garmin HRM-Pro` (`isRdCapableStrap: true`)
     - `4130`: `Garmin HRM-Pro Plus` (`isRdCapableStrap: true`)
     - `4440`: `Garmin HRM-Fit` (`isRdCapableStrap: true`)
     - `4607`: `Garmin HRM 600` (`isRdCapableStrap: true`)
   - **Third-Party Recognition Helpers**:
     - RD-capable thoracic chest straps by name/product: `TICKR X`.
     - Wrist-RD-capable non-Garmin watches: Polar `Vantage V3`, `Grit X2 Pro`; Apple Watch `Series 8+`/`Ultra`.
     - Unknown ID formatting: `'{Manufacturer} Device (ID $productId)'` (or `'Unknown Recording Device'` if both unknown) — **never** a hardcoded watch name.
   - **Internal Bus Filter**: Exclude `sourceType == 5` (`local`) entries with `deviceIndex != 0` from user-facing `externalSensors` (GNSS, barometer, radio, sensor hub, optical HR), while reading `sourceType == 5 && deviceType == 8` internally for `HrSourceType.opticalWrist`.

#### 13.2.4 `HardwareDetectionService.detect(RawFitActivity raw)` Contract

1. **Stream Availability Scan** (single $O(N)$ pass over `raw.records`):
   - Populates `TelemetryStreamAvailability` (`hasGps`, `hasAltitude`, `hasHeartRate`, `hasCadence`, `hasPower`, `hasStanceTime`, `hasVerticalOscillation`, `hasVerticalRatio`, `hasGctBalance`).
   - `hasRunningDynamics = hasStanceTime || hasVerticalOscillation || hasVerticalRatio || hasGctBalance` *(strictly excludes cadence & derived step length)*.
2. **Primary Recorder Resolution**:
   - `.tcx`: Uses `raw.devices.firstWhere((d) => d.deviceIndex == 0)` (`productName` verbatim, e.g. `RunnerUp Pixel 11 Pro with barometer`, `isSmartphoneApp: true` when name matches smartphone/app patterns such as `RunnerUp`, `Pixel`, `iPhone`, `Android`, `Strava`, `Runkeeper`, `Samsung`, `Galaxy`).
   - `.fit`: Resolves `device_info` `deviceIndex == 0` merged with `raw.fileId`, looked up via `FitDeviceRegistry`.
3. **External Running Sensor Resolution & Friendly-Name Enrichment**:
   - Matches external HR straps (`sourceType == 1 && deviceType == 120`, `sourceType == 3 && deviceType == 1`, or known HRM product ID) and external RD/footpods (`prod == 2593`, `sourceType == 1 && deviceType == 30`, `sourceType == 1 && deviceType == 124`, Stryd `mfg == 265`, RunScribe `mfg == 113`), enriching generic names with non-audio `raw.pairedSensors` entries (matching via `macAddressHex`, `serialNumber`, `antDeviceNumber`, or `productId`) while strictly rejecting headphones/shoes/internal bus chips.
4. **4-Level HR Provenance Classification (§12.1.2)**:
   - Level 1: External HR strap present $\implies$ `HrSourceType.externalStrap` (always overrides `local_device_type == 8`).
   - Level 2: `hasHeartRate && (hasLocalOhr || recorderIsKnownOhrWatch)` $\implies$ `HrSourceType.opticalWrist`.
   - Level 3: `hasHeartRate` (e.g., `.tcx` or stripped `.fit`) $\implies$ `HrSourceType.unspecified`.
   - Level 4: `!hasHeartRate` $\implies$ `HrSourceType.none`.
5. **Gate 0 + Strict 5-Level Placement Inference (§12.2.1)**:
   - Compute `hasStrydDevFields` from `raw.developerDataIds` or Stryd `mfg == 265` device.
   - **Gate 0**: If `!streams.hasRunningDynamics` $\implies$ `inferredPlacementTier: null`, `placementConfidence: noRunningDynamics`, `isStrydPower: hasStrydDevFields`, `reason: noRunningDynamics`.
   - **Priority 1**: Waist/pelvic RD Pod (`mfg == 1 && prod == 2593`, or ANT+ `sourceType == 1 && deviceType == 30`, or pelvic pod name) $\implies$ `tier1PelvicCoM`, `verified`, `isStrydPower: false`, `reason: pelvicRdPod`.
   - **Priority 2**: RD-capable chest strap (`isRdCapableStrap == true` or `TICKR X`; explicitly excluding `HRM 200` `4606`, `HRM-Dual` `3299`, Polar H10, standard TICKR) $\implies$ `tier2ThoracicStrap`, `verified`, `isStrydPower: false`, `reason: thoracicRdStrap`.
   - **Priority 3**: Footpod (Stryd `mfg == 265`/dev fields, RunScribe `mfg == 113`, or ANT+ SDM `sourceType == 1 && deviceType == 124`) $\implies$ `tier3Footpod`, `verified`, `isStrydPower: isStrydConfirmed`, `reason: isStrydConfirmed ? footpodStryd : footpodOther`.
   - **Priority 4**: Primary recorder is confirmed Wrist-RD-capable watch AND no unrecognized external RD/SDM sensor is present $\implies$ `tier4WristOnly`, `verified`, `isStrydPower: false`, `reason: wristRdCapableWatch`.
   - **Priority 5**: All Priorities 1–4 unmatched $\implies$ `tier4WristOnly`, **`assumedUnknownFallback`**, `isStrydPower: hasStrydDevFields`, `reason: unknownFallbackUnverified`.

---

### 13.3 Pure-Dart TCX Ingestion, 5-Point Speed Hygiene & Adaptive Stage 2 Gate (`US-54`)

#### 13.3.1 Unified Archive & Format Dispatch (`lib/data/fit/activity_ingestor.dart`)

- `ingestBytes(Uint8List bytes, {String fileName = 'activity.fit'})`:
  1. If ZIP magic (`0x50 0x4B 0x03 0x04`): search entries for `.fit` first (case-insensitive); if none, search for `.tcx` (case-insensitive). If neither found, throw `FitIngestionException('ZIP archive does not contain any .fit or .tcx activity files')`.
  2. For uncompressed bytes:
     - Check FIT signature (`(b[0] == 12 || b[0] == 14) && b[8..11] == ".FIT"`).
     - Else check TCX/XML signature (strip optional UTF-8 BOM `EF BB BF`, trim leading ASCII whitespace, check prefix `<?xml` or `<TrainingCenterDatabase` case-insensitively).
  3. Route `.tcx` payload to `const TcxParser().parse(tcxBytes, fileName: effectiveFileName, fileSizeBytes: bytes.length)`.
- Update `lib/platform/file_picker_adapter_web.dart`: `uploadInput.accept = '.fit,.tcx,.zip';`.

#### 13.3.2 Zero-Dependency `TcxParser` (`lib/data/tcx/tcx_parser.dart`)

1. **Fast Tag-Scanning Extraction**:
   - Decodes UTF-8 (`allowMalformed: true`), strips UTF-8 BOM, unescapes standard XML entities.
   - Extracts `<Creator>` (`<Name>` verbatim, e.g., `RunnerUp Pixel 11 Pro with barometer`; `<VersionMajor>.<VersionMinor>` when present; falls back to `<Author><Name>` if `<Creator>` is absent).
   - Iterates all `<Lap ...>` blocks in document order:
     - Parses `StartTime` attribute, `<TotalTimeSeconds>`, `<DistanceMeters>`, `<AverageHeartRateBpm><Value>`, `<MaximumHeartRateBpm><Value>`, `<Intensity>` (`Active` $\to 0$, `Resting` $\to 1$), optional `<*AvgSpeed>`, optional `<*AvgRunCadence>`.
     - Iterates all `<Trackpoint>` elements inside `<Track>`: parses `<Time>` (ISO-8601 UTC), `<Position><LatitudeDegrees>` / `<LongitudeDegrees>`, `<AltitudeMeters>`, `<DistanceMeters>`, `<HeartRateBpm><Value>`, namespace-agnostic `<*RunCadence>`, `<*Speed>`, `<*Watts>`.
   - **Single-Leg `RunCadence` Normalization (§12.3.2)**:
     - `double? normalizeTcxCadence(double? raw)`: if `raw > 40.0 && raw <= 125.0` return `raw * 2.0`; if `raw > 125.0 && raw <= 240.0` return `raw`; else `null`.
2. **Haversine Distance Fallback & 5-Point Centered Smartphone-GPS Speed Derivation (§12.3.3)**:
   - If trackpoints lack `<DistanceMeters>`, synthesize monotonic cumulative distance via `SignalCleaner.haversineDistanceM` between consecutive `SignalCleaner.isCoordSane` fixes.
   - When `<Speed>` is absent:
     - Partition trackpoints into contiguous temporal blocks broken wherever $\Delta t_i = t_i - t_{i-1} > 3.0\text{ s}$ or $\Delta t_i \le 0$.
     - Detect single-interval GPS jumps where raw $\Delta d / \Delta t > 12.0\text{ m/s}$: mask `speedMs = null` at spike indices so Stage 1 micro-gap interpolation bridges cleanly.
     - For each non-spike sample $i$ inside contiguous block $[B_{\text{lo}}, B_{\text{hi}}]$:
       - If $i == B_{\text{lo}}$ and $i > 0$ (immediately after a $> 3.0\text{ s}$ pause/dropout): set `speedMs = 0.0` (preserves Stage 2 $\pm 3\text{ s}$ pause trimming).
       - Else set `left = math.max(B_lo, i - 2)`, `right = math.min(B_hi, i + 2)` (clamped inside block; requires `t[right] > t[left]`):
         $$v_i = \frac{\max(0.0,\; d_{\text{right}} - d_{\text{left}})}{t_{\text{right}} - t_{\text{left}}}$$
         masking to `null` if $v_i > 12.0\text{ m/s}$.
3. **Output Contract**: Emits standard `RawFitActivity` with `sourceFormat: ActivitySourceFormat.tcx`, populated `session`, `laps`, `records`, and primary recorder `RawDeviceInfo(deviceIndex: 0, productName: creatorName, softwareVersion: ver, isSmartphoneApp: ...)`.

#### 13.3.3 Telemetry-Adaptive Stage 2 Active Gate (`lib/domain/services/signal_cleaner.dart`)

- Update Stage 2 active gate in `SignalCleaner.cleanRecords`:
  ```dart
  final v = maskedSpeed[i] ?? 0.0;
  final spm = maskedCad[i];
  final actType = rawRecords[i].activityType;
  final bool cadenceOk = (spm == null) || (spm >= 135.0);
  if (v >= 1.80 && cadenceOk && actType != 6) {
    isRunningActive[i] = true;
  }
  ```
- Preserves exact Sprint 1–8 behavior on every record carrying cadence (`v >= 1.80 && spm >= 135.0 && actType != 6`), while allowing cadence-less TCX/FIT files (or `> 3 s` cadence dropouts) to retain valid running segments (`v >= 1.80 && actType != 6`) with $\pm 3\text{ s}$ pause trimming fully intact.

---

### 13.4 Weight-Renormalized Nullable Health Scoring, Nullable `PaceBucketSummary` & Scoped `VirtualCoach` (`US-52`, `US-55`)

1. **Nullable `HealthPillarScores` (`lib/domain/models/coaching_insight.dart`)**:
   - Define `enum PillarTelemetryScope { full, partialCadenceOnly, partialCardioOnly, partialGeneric, unavailable }` and immutable `PillarScoreDetail { final int? score; final double availableWeightFraction; final PillarTelemetryScope scope; bool get isAvailable; bool get isPartial; }`.
   - `HealthPillarScores`: `overallScore` (`int?`), `springMassElasticity` (`int?`), `gaitPropulsionEconomy` (`int?`), `bilateralSymmetry` (`int?`), `cardiovascularNeuromuscularDurability` (`int?`), plus `springDetail`, `economyDetail`, `symmetryDetail`, `durabilityDetail`, `availablePillarCount` (`0..4`), and `bool get isPartialTelemetry => availablePillarCount < 4;`.
2. **Strict Available-Weight Renormalization (`lib/domain/services/threshold_evaluator.dart`)**:
   - Change `_scoreSubMetric(...)` return type from `double` to `double?` returning **`null`** when `value == null` (permanently removing the `80.0` placeholder).
   - Change `devBal` to `final double? devBal = bLPct != null ? (bLPct - 50.0).abs() : null;` (permanently removing the `bLPct == null -> 0.0` placeholder).
   - Implement `_aggregatePillar(List<(double?, double)> terms)`:
     - Accumulates `wSum` and `weightedSum` strictly over non-null terms.
     - If `wSum <= 0.0`: returns `(score: null, availableWeightFraction: 0.0)`.
     - Else: returns `(score: (weightedSum / wSum).round().clamp(20, 100), availableWeightFraction: wSum.clamp(0.0, 1.0))`.
   - Assign canonical `PillarTelemetryScope`:
     - `economy`: `full` if `W >= 0.999`; `partialCadenceOnly` if only `spm != null`; `partialGeneric` if `0 < W < 0.999`; `unavailable` if `W == 0`.
     - `durability`: `full` if `W >= 0.999`; `partialCardioOnly` if `decouplingPaHr != null && bfdi == null && decouplingPwHr == null`; `partialGeneric` if `0 < W < 0.999`; `unavailable` if `W == 0`.
     - `spring` & `symmetry`: `full` / `partialGeneric` / `unavailable`.
   - Overall score renormalizes strictly over non-null pillars using `[0.28, 0.27, 0.20, 0.25]` (`null` when `availablePillarCount == 0`).
3. **Downstream `detectedHardware` Ownership**:
   - `ActivityAnalyzer.analyzePrepared`: reads `final isStryd = prepared.detectedHardware.isStrydPower;` (zero reads of `profile.sensorTier`).
   - `KpiTooltipBuilder`, `SplitTooltipBuilder`, `KpiCardsGrid`: accept `DetectedHardwareProfile? hardware` (or `isStrydPower` + `placementTier` + `placementConfidence`) instead of `profile.sensorTier`.
4. **Nullable `PaceBucketSummary` (`lib/domain/models/analyzed_activity.dart` & `durability_engine.dart`)**:
   - Change `avgCadenceSpm`, `avgStanceTimeMs`, `avgStepLengthM`, `avgVerticalOscillationCm`, `avgVerticalRatioPercent`, `avgLegStiffnessKNm` to `double?` (`null` when bucket has zero valid samples — never `0.0`).
5. **Scoped `VirtualCoach` (`lib/domain/services/virtual_coach.dart`)**:
   - `evaluateStrengths`: accepts optional `double? spm`, `double? refSpm`; when `ori == null && spm != null && refSpm != null && spm >= refSpm - 5.0 && spm <= refSpm + 12.0`, emits **`Optimal Cadence Economy`** / **`Economia di Cadenza Ottimale`** (`'${spm.toStringAsFixed(0)} spm'`). Leaves full-RD `.fit` strength badges 100% invariant.
   - `evaluateRules`: in Rule 1, when `isCadenceLow && ori == null`, uses cadence-focused diagnosis text (without claiming measured GCT prolongation) while preserving exact Sprint 1–8 Rule 1 wording whenever `ori != null`. Rules 2, 3, and 4 remain cleanly skipped when RD metrics are `null`.

---

### 13.5 Athlete-Only `RunnerProfile`, `AppController` Extensions & Responsive UI Architecture (`US-51` – `US-55`)

1. **Athlete-Only `RunnerProfile` & `ProfileManagerModal` (`US-53`)**:
   - `lib/domain/models/runner_profile.dart`: remove `watchModel`, `hrSensorModel`, `dynamicsSensorModel`, `sensorTier` fields/params/`toJson` keys; default profile `name: 'Default Runner'`, `id: 'default-runner'` (preserving exact `91.0 kg`, `172 cm`, `L0 = 80.0 cm`, `40/165/180 bpm`, `275.0 s/km`); `fromJson` silently ignores unknown/legacy keys.
   - `lib/ui/header/profile_manager_modal.dart`: remove `_tier` state and Sensor Placement Tier dropdown; update profile list subtitle to `'${p.weightKg.toStringAsFixed(0)}kg • ${p.heightCm.toStringAsFixed(0)}cm • LT ${_formatPace(p.thresholdPaceSecPerKm)}/km'`; display `Import from Loaded FIT` only when `widget.controller.rawActivity?.sourceFormat == ActivitySourceFormat.fit`.
2. **`AppController` Extensions (`lib/state/app_controller.dart`)**:
   - Add 3rd enum value to `SampleFixtureId`:
     ```dart
     tcxTrackRun25136401457(
       assetPath: 'test/fixtures/25136401457.zip',
       fileName: '25136401457.zip',
     )
     ```
   - Add session-only `bool _isPlacementWarningDismissed = false;` (reset to `false` inside `ingestAndAnalyzeBytes`), getter `isPlacementWarningDismissed`, and `void dismissPlacementWarning()`.
3. **New Header Widgets (`lib/ui/header/`)**:
   - **`lib/ui/header/hardware_details_sheet.dart`** (`showHardwareDetailsDialogOrSheet`):
     - Desktop (`>= 1024 px`): dark-lab centered `Dialog` (`maxWidth: 520`, `ValueKey('hardware_details_dialog')`).
     - Mobile/Tablet (`< 1024 px`): `showModalBottomSheet` (`isScrollControlled: true`, `useSafeArea: true`, max height `85%`, `ValueKey('hardware_details_sheet')`).
     - Displays 4 structured dark-lab sections: (1) Source Format & Primary Recorder (model, manufacturer, firmware, battery), (2) External Running Sensors (`ANT+`/`BLE` badge, firmware, battery %/status; zero audio/gear/internal bus), (3) HR Source & RD Placement Inference (confidence badge, localized `PlacementInferenceReason`, full amber caveat when `assumedUnknownFallback`), (4) 8-Stream Availability Matrix (`GPS`, `Altitude`, `HR`, `Cadence`, `Power`, `GCT`, `Vert. Osc.`, `L/R Balance`).
   - **`lib/ui/header/placement_warning_banner.dart`** (`PlacementWarningBanner`, `ValueKey('placement_unknown_warning_banner')`):
     - Mounted in `DashboardScreen` directly below `ActivityBanner` (inside `dashboard_main_scroll_view`) iff `act.detectedHardware.showPlacementUnknownWarning && !controller.isPlacementWarningDismissed`.
     - Displays amber warning strip with full §12.2.2 localized text, `Details` action opening `showHardwareDetailsDialogOrSheet`, and `Dismiss` action.
   - **`lib/ui/header/activity_banner.dart`**:
     - Replaces static `profile.watchModel`/`hrSensorModel`/`sensorTier` badges with clickable `ValueKey('activity_banner_hardware_cluster')` sourced from `activity.detectedHardware` (watch vs. smartphone icon, HR source chip, conditional external RD/footpod chip, verified/amber-warning/no-RD confidence pill + subtle `ⓘ` affordance), preserving `US-50` wide-viewport full-width layout and mobile wrapping.
4. **3-Sample Empty State & Format-Aware Lap Labels (`US-54`)**:
   - `DashboardScreen._buildEmptyState`: adds `OutlinedButton.icon(key: const ValueKey('empty_state_sample_tcx_track'), ...)` loading `SampleFixtureId.tcxTrackRun25136401457` inside the responsive `Wrap` (`minimumSize: Size(0, 44)`).
   - `ActivityPhaseFilterPanel`, `EditLapsSheet`, and `SplitsHeatmapTable`: pass `activity.rawActivity.sourceFormat` to `AppStrings` so `.tcx` activities display `TCX Laps` / `Lap TCX` (and `.fit` preserves `FIT Laps` / `Lap FIT`).
5. **Degraded-Telemetry UI Components (`US-55`)**:
   - **`lib/ui/common/telemetry_unavailable_card.dart`**: Reusable compact dark-lab callout (`ValueKey('telemetry_unavailable_card_$chartId')`) preserving `SectionCard` headers & `ⓘ How to read` guides across Charts 2, 3, 4, and 7A when Running Dynamics streams are absent.
   - **`HealthScorePanel`**: Handles nullable `int?` overall & pillar scores; displays muted ring + `N/A` + `s.telemetryRequiresRd` for unavailable pillars; displays calm `s.telemetryPartialPillarsBadge(scores.availablePillarCount)` pill on Overall gauge when `isPartialTelemetry`; displays scope sub-label (`s.telemetryPillarCadenceOnly` / `s.telemetryPillarCardioOnly`) on partial pillars.
   - **`KpiCardsGrid`**: Renders neutral muted `N/A` + slate pill (`s.telemetryRequiresRd` / `s.telemetryRequiresPower`) for any missing RD/Power KPI (eliminating KPI 4.4's legacy `'0.00%'` fallback and all green/red false badges on missing metrics).
   - **`VirtualCoachPanel`**: Displays calm informational banner (`ValueKey('coach_partial_scope_note')`) with `s.coachPartialScopeNote` when `!hasRunningDynamics`.
   - **`SynchronizedExplorerChart` (Chart 1)**: Disables unavailable `ExplorerTrackType` chips cleanly with localized tooltips and auto-resets `_selectedTrack` to `ExplorerTrackType.paceGap` if active activity lacks the previously selected track.
   - **`AerobicDecouplingChart` (Chart 5)**: Remains 100% active on `EF_GAP` / `Pa:Hr` when `hasPower == false` (zero `Pw:Hr` UI noise).
   - **`PaceBucketProfileChart` (Chart 6)**: Plots active Cadence bars + theoretical `SPM_ref(v)` line cleanly when RD fields are `null`; hides `Mean GCT (ms)` legend entry when `buckets.every((b) => b.avgStanceTimeMs == null)` and displays derived Step Length summary cleanly.
   - **`SplitsHeatmapTable` (Chart 7B)**: Renders neutral muted `—` cells (zero `0.0`, zero red/green heatmap tint) for unavailable RD/Power columns while keeping all 27 TCX lap rows clickable into Sprint 8's GPS Map & Elevation Inspector.

---

### 13.6 Localization, Tri-Fixture Diagnostic Report, Docker Test Suite & Golden Visual Evidence (`37`–`42`) (`US-56`)

1. **Bilingual Coverage (`lib/l10n/app_strings.dart`)**:
   - Implement 100% of Domain Guidelines §12.5.2 (14 keys) + PRD §13.4 (22 keys) + localized `PlacementInferenceReason` messages in both `EN` and `IT`.
2. **Pure-Dart Unit & Counter-Tests (`test/unit/hardware_and_tcx_test.dart`)**:
   - FIT offline registry (`4313` Epix Pro Gen 2 47mm, `4536` fēnix 8 AMOLED, unknown ID fallback, `mesg 147` friendly-name enrichment, audio exclusion `f[52]==22`/`f[73]==4`/`OpenRun by Shokz`).
   - All 4 HR provenance levels (`externalStrap` overriding `local_device_type == 8`, `opticalWrist`, `unspecified`, `none`).
   - Gate 0 + all 5 placement-inference priorities including mandatory counter-tests: `fēnix 8 + HRM 200` without RD Pod $\implies$ `tier4WristOnly` `verified`; `fēnix 8 + HRM-Pro Plus` $\implies$ `tier2ThoracicStrap` `verified`; Stryd $\implies$ `tier3Footpod` `isStrydPower=true`; stripped `device_info` + RD $\implies$ `tier4WristOnly` `assumedUnknownFallback` (`showPlacementUnknownWarning == true`).
   - Backward-compatible `RunnerProfile.fromJson` ignoring legacy hardware/tier JSON keys.
   - TCX & ZIP-TCX ingestion on `test/fixtures/25136401457.zip` (`RunnerUp Pixel 11 Pro with barometer`, 27 laps, ~10.08 km, double-leg cadence, 5-pt speed hygiene rejecting `> 12 m/s` spike & preserving `> 3 s` pause zeros, `hasValidGpsTrack == true`, `inferredPlacementTier == null`).
   - Cadence-less TCX/FIT active-gate counter-test ($v \ge 1.80\text{ m/s}$, `cadenceSpm == null` retains active samples).
   - Weight-renormalized nullable 4-pillar health scoring: exact `84/100` (`24915433799.zip`) and `71/100` (`25271317917.zip`) invariance + `25136401457.zip` (`2/4` partial telemetry, `Spring == null`, `Symmetry == null`, zero `NaN`s).
3. **4-Viewport Widget & Interaction Tests (`test/widget/hardware_and_tcx_widget_test.dart`)**:
   - Zero `RenderFlex` overflows across **`375×812`**, **`812×375`**, **`768×1024`**, and **`1440×900`** in both **`EN`** and **`IT`** covering:
     - `25271317917.zip` (`Garmin fēnix 8 AMOLED (47/51mm)`, zero `OpenRun by Shokz`, `HardwareDetailsSheet` open/close preserving `US-43` scroll offset).
     - Synthetic stripped-`device_info` RD activity (`PlacementWarningBanner` visible, dismissible, re-inspectable via amber banner pill).
     - Athlete-only `ProfileManagerModal` (zero sensor-tier dropdown; `Import from FIT` hidden on TCX).
     - 3-sample Empty State (`empty_state_sample_tcx_track` loads `25136401457.zip`).
     - `25136401457.zip` degraded dashboard (`Partial Telemetry (2/4 Pillars)`, muted `N/A` KPIs, scoped Coach, `TelemetryUnavailableCard` on Charts 2/3/4/7A, active Charts 1/5/6, `TCX Laps (27)` muted `—` cells, and Sprint 8 GPS Map Inspector active with disabled RD/Power chips).
4. **Tri-Fixture Diagnostic Report (`lib/domain/services/diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart`)**:
   - Extend `diagnostic-report.json` and `diagnostic-report.md` with full `detectedHardware` metadata across all 3 real fixtures (`24915433799.zip`, `25271317917.zip`, and **`25136401457.zip`**) plus synthetic placement-inference counter-test verdicts.
5. **Sprint 9 Golden Visual Evidence (`docs/04-reviews/screenshots/37`–`42`)**:
   - Append PNGs `37`–`42` to `test/goldens/dashboard_screenshots_test.dart` (using offline procedural tiles for GPS Inspector frames) emitted via `./scripts/generate-reports.sh` inside Docker:
     - `37-sprint9-fenix8-autodetect-and-hardware-popover.png` (`1440×900`)
     - `38-sprint9-unknown-placement-warning-fallback.png` (`1440×900`)
     - `39-sprint9-tcx-degraded-tier1-and-coach.png` (`1440×900`)
     - `40-sprint9-tcx-charts-table-and-gps-inspector.png` (`1440×900`)
     - `41-sprint9-italian-hardware-profile-and-tcx.png` (`1440×900`)
     - `42-sprint9-mobile-portrait-hardware-and-tcx.png` (`390×844`)

---

## 14. Sprint 10 (`v1.9 Evolution`) Architecture — Dedicated Lap, Phase & Map Editor Modal + Compact Dashboard Summary (`US-57` – `US-62`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-57` (`LapEditorService` `O(log M)` inverse lookup, deterministic stopped-plateau escape, local single-lap boundary shift engine & strict duration/distance parsers), `US-58` (compact non-expandable `ActivityLapSummaryBar` replacing inline `ActivityPhaseFilterPanel`), `US-59` (`LapEditorDraftController` + responsive `LapPhaseMapEditorModal` with atomic `Apply Changes` / `Cancel` & `AppController.applyLapEditorDraft`, retiring `EditLapsSheet`), `US-60` (shared `SlippyTileCanvas` + draft-reactive full-run read-only GPS map with 60 FPS `ValueNotifier<double?>` cursor beacon & indoor fallback), `US-61` (upgraded callback-driven `LapEditorTrack` with adjacent-lap Duration + Distance pin-drag tooltip + fixed-height hover telemetry strip + `LapPrecisionListPane`), `US-62` (bilingual `EN`/`IT` localization, tri-fixture invariance audit, legacy widget/golden migration, 4-viewport Docker test suite & Golden PNGs `43`–`48`).

---

### 14.1 Architectural Philosophy & Non-Negotiable Constraints

1. **Zero New `pubspec.yaml` Dependencies**: Remains strictly `flutter` + `archive`. All map rendering, RDP simplification, binary-search interpolation, and numeric parsing use existing Pure-Dart and Flutter primitives.
2. **Zero Flutter UI Imports in `lib/domain/`**: Every new mathematical, geospatial, and input-parsing API lives in Pure Dart inside `lib/domain/`.
3. **100% Dockerized Execution**: All static analysis (`./scripts/analyze.sh`), unit/widget tests (`./scripts/test.sh`), diagnostic exports, and Golden PNGs (`./scripts/generate-reports.sh`) execute strictly inside Docker with zero external network I/O.
4. **KISS / YAGNI + Strategic Foresight**:
   - *KISS*: Keep draft editing strictly in-memory inside `LapEditorDraftController` (created on modal open, disposed on close) and reuse existing `LapEditorService` and `ActivityPhaseFilterService` rules with zero duplicated filter logic.
   - *Strategic Foresight*: Extract a thin reusable **`SlippyTileCanvas`** (`lib/ui/common/slippy_tile_canvas.dart`) from `SlippyMapViewport` so both Sprint 8's On-Demand Lap Inspector and Sprint 10's Full-Run Editor Map share one Web Mercator tile grid, HiDPI `selectTileZoom`, Topo over-zoom, `US-13` scroll-safety, and `LapMapTileProviderScope` offline test tile injection—zero duplicated slippy-map plumbing.
   - *60 FPS Decoupling*: Propagate timeline cursor/drag position (`double? cursorDistanceM`) strictly through a `ValueNotifier<double?>` so pointer hover and pin dragging repaint **only** the map beacon `CustomPainter` and the compact telemetry strip—never rebuilding polylines or the modal widget tree.
   - *Strict Sprint 1–9 Invariance*: Zero modifications to `SignalCleaner`, `BiomechanicsEngine`, `ThresholdEvaluator`, `DurabilityEngine`, `RunTypeDetector`, or `VirtualCoach`.

---

### 14.2 Pure-Dart Domain APIs (`US-57`, `US-60`)

#### 14.2.1 `LapEditorService` Extensions (`lib/domain/services/lap_editor_service.dart`)

Add the following Pure-Dart data models and methods (reusing `minLapDistanceM = 50.0`):

1. **Value Objects**:
   ```dart
   class LapLengthBounds {
     final bool canEditLength; // false when laps.length < 2
     final bool isLastLap;
     final int markerIndex; // i-1 for Case A (1..N-1), N-2 for Case B (i==N), -1 if N<2
     final double minBoundaryM;
     final double maxBoundaryM;
     final double minDistanceM; // 50.0
     final double maxDistanceM;
     final double minDurationSec; // max(1.0, ...)
     final double maxDurationSec;
     final double currentDistanceM;
     final double currentDurationSec;
     final double startElapsedSec;
     final double endElapsedSec;
     const LapLengthBounds({...});
   }
   ```
2. **Inverse Time-to-Distance Lookup (`O(log M)`, §13.1.1)**:
   ```dart
   static double interpolateDistanceAtElapsedSec(
     List<CleanedRecordData> records,
     double targetElapsedSec,
   )
   ```
   - Clamps cleanly: `0.0` if `records.isEmpty`; `records.first.distanceM` if `targetElapsedSec <= records.first.elapsedSec`; `records.last.distanceM` if `targetElapsedSec >= records.last.elapsedSec`.
   - Binary-searches for the greatest index `j` (`0 <= j <= M - 2`) with `records[j].elapsedSec <= targetElapsedSec` (advancing past duplicate timestamps so `t_{j+1} > t_j` whenever possible).
   - Linearly interpolates `d_j + ((t - t_j) / (t_{j+1} - t_j)) * (d_{j+1} - d_j)` when `t_{j+1} > t_j`, else `d_{j+1}`. Guaranteed continuous, finite, and monotonically non-decreasing.
   - Expose convenience wrapper `PreparedRawActivity.interpolateDistanceAtElapsedSec(double elapsedSec)` in `lib/domain/models/heuristic_phase_detection.dart`.
3. **Deterministic Stopped-Plateau Escape (`§13.1.2`)**:
   ```dart
   static double resolveDurationStepBoundaryM({
     required List<CleanedRecordData> records,
     required double currentBoundaryM,
     required double targetRawElapsedSec,
     required int escapeDirection, // +1 rightward, -1 leftward, 0 direct entry
     required double minBoundaryM,
     required double maxBoundaryM,
   })
   ```
   - Evaluates `d = interpolateDistanceAtElapsedSec(records, targetRawElapsedSec)`.
   - If `escapeDirection != 0` AND `(d - currentBoundaryM).abs() <= 1e-6`:
     - If `escapeDirection > 0` and `currentBoundaryM < maxBoundaryM - 1e-6`: scan forward to the first `r` with `r.distanceM > currentBoundaryM + 1e-6`, returning `r.distanceM.clamp(minBoundaryM, maxBoundaryM)`.
     - If `escapeDirection < 0` and `currentBoundaryM > minBoundaryM + 1e-6`: scan backward to the last `r` with `r.distanceM < currentBoundaryM - 1e-6`, returning `r.distanceM.clamp(minBoundaryM, maxBoundaryM)`.
   - Otherwise returns `d.clamp(minBoundaryM, maxBoundaryM)`.
4. **Local Single-Lap Boundary Shift (`§13.2.1–13.2.2`)**:
   - `LapLengthBounds computeLapLengthBounds({required List<EditableLap> laps, required List<CleanedRecordData> records, required int lapIndex})`
   - `List<EditableLap> setLapDistanceM({required List<EditableLap> laps, required int lapIndex, required double targetDistanceM})`:
     - If `laps.length < 2` or invalid `lapIndex` or `!targetDistanceM.isFinite`: returns `laps` unchanged.
     - **Case A (`1 <= lapIndex < N`)**: `markerIndex = lapIndex - 1`, `newBoundary = b_{i-1} + targetDistanceM`, delegates to `moveMarkerTo(laps, markerIndex, newBoundary)`.
     - **Case B (`lapIndex == N`)**: `markerIndex = N - 2`, `newBoundary = b_N - targetDistanceM`, delegates to `moveMarkerTo(laps, markerIndex, newBoundary)`.
   - `List<EditableLap> setLapDurationSec({required List<EditableLap> laps, required List<CleanedRecordData> records, required int lapIndex, required double targetDurationSec, int stepperDeltaSign = 0})`:
     - **Case A (`1 <= lapIndex < N`)**: `tauRaw = tau_{i-1} + targetDurationSec`, `escapeDir = stepperDeltaSign`.
     - **Case B (`lapIndex == N`)**: `tauRaw = tau_N - targetDurationSec`, `escapeDir = -stepperDeltaSign` (growing Lap `N` shifts `b_{N-1}` leftward; shrinking shifts `b_{N-1}` rightward).
     - Resolves `newBoundary` via `resolveDurationStepBoundaryM` and delegates to `moveMarkerTo`.
5. **Strict Input Parsers (`§13.2.3`)**:
   - `static double? parseDurationSec(String raw)`: accepts trimmed `MM:SS`, `H:MM:SS`, or non-negative integer seconds (`295`); rejects negative values, seconds `>= 60` in colon form, minutes `>= 60` in `H:MM:SS`, or non-numeric garbage (returns `null`).
   - `static double? parseDistanceKmToMeters(String raw)`: trims whitespace, normalizes `,` → `.`, parses `double.tryParse`; returns `km * 1000.0` iff finite and `> 0.0`, else `null`.

#### 14.2.2 Full-Run Editor Map Snapshot & `O(log M)` Cursor Telemetry (`lib/domain/models/lap_editor_map_data.dart` + `lib/domain/services/lap_editor_map_service.dart`)

Dedicated lightweight models decoupled from `LapInspectorData` so draft polylines rebuild in `< 2 ms` on any lap/phase mutation:

1. **Models (`lib/domain/models/lap_editor_map_data.dart`)**:
   - `LapEditorBoundaryPin`: `markerIndex`, `leftLapIndex`, `rightLapIndex`, `distanceM`, `latDeg`, `lonDeg`.
   - `LapEditorPhaseSegment`: `lapIndex`, `phase`, `isIncluded`, `List<List<GpsVertex>> subSegments`.
   - `LapEditorMapSnapshot`: `hasValidGpsTrack`, `GeoBounds fullRunBounds`, `List<LapEditorPhaseSegment> segments`, `GpsVertex? startPin`, `GpsVertex? endPin`, `List<LapEditorBoundaryPin> interiorBoundaryPins`, `bool rdpApplied`, `int totalRawVertices`, `int totalRenderedVertices`.
   - `LapEditorCursorTelemetry`: `distanceM`, `elapsedSec`, `lapIndex`, `LapPhase lapPhase`, `bool isIncluded`, `double? altitudeM`, `double? smoothed5sPaceSecPerKm`, `double? smoothed5sGapSecPerKm`, `double? heartRateBpm`, `bool hasBeacon`, `double? beaconLatDeg`, `double? beaconLonDeg`.
2. **Service (`lib/domain/services/lap_editor_map_service.dart`)**:
   - `LapEditorMapSnapshot buildFullRunSnapshot({required PreparedRawActivity prepared, required List<EditableLap> draftLaps, required LapFilterState draftFilterState})`:
     - Uses `prepared.gpsTrackQuality.hasValidGpsTrack` (§11.1.2). When `false`, returns an empty indoor snapshot immediately.
     - Assigns cleaned records to `draftLaps` in `O(N + K)` via `ActivityPhaseFilterService.assignRecordsToLaps`.
     - Applies §11.1.4 RDP simplification (`ε = 3.0 m` via `LapInspectorService.simplifyPolylineRdp`) when total valid GPS vertices `> 2500`; un-simplified when `<= 2500`.
     - Stitches consecutive included/excluded lap endpoints for render-only visual continuity without mutating ownership.
     - Resolves `startPin`, `endPin`, and each interior boundary pin `b_k` (`1 <= k < N`) via `resolveGpsAtDistance`.
   - `static ({double latDeg, double lonDeg})? resolveGpsAtDistance(List<CleanedRecordData> records, double distanceM)`:
     - `O(log M)` binary search on `distanceM` for bounding indices `(j, j + 1)` and nearest index `j*`.
     - Sub-second linear interpolation when both `r_j` and `r_{j+1}` have `isGpsValid == true`, `!r_{j+1}.isGpsTrackBreak`, `(t_{j+1} - t_j) <= 4.0`, and `d_{j+1} > d_j`.
     - Else if `r_{j*}.isGpsValid`, returns `(r_{j*}.latitudeDeg!, r_{j*}.longitudeDeg!)`.
     - Else scans outward from `j*` for the nearest `isGpsValid == true` sample satisfying `|t_q - t_{j*}| <= 15.0` OR `|d_q - distanceM| <= 75.0`. Returns `null` if none exists (long tunnel → hide beacon cleanly).
   - `static LapEditorCursorTelemetry resolveCursorTelemetry({required PreparedRawActivity prepared, required List<EditableLap> draftLaps, required LapFilterState draftFilterState, required double distanceM})`:
     - Resolves containing `EditableLap`, `elapsedSec`, interpolated `altitudeM`, `heartRateBpm`, 5-second centered smoothed `Pace` & `GAP` (`null` when `v < 1.80 m/s`), and beacon coordinates from `resolveGpsAtDistance` in `O(log M)`.

---

### 14.3 `AppController` Atomic Commit API (`lib/state/app_controller.dart`)

Add a single atomic commit method while preserving all existing single-action mutators (used by `ActivityLapSummaryBar` quick presets and existing unit tests):

```dart
/// Atomically commits a validated modal draft in ONE recalculation pass.
/// Returns true if accepted, false if rejected by §10.8.1 guardrail.
bool applyLapEditorDraft({
  required List<EditableLap> editableLaps,
  required LapSource lapSource,
  required LapFilterState filterState,
  MapTileStyle? mapTileStyle,
})
```

- Validates `activityAnalyzer.phaseFilter.validateFilterState(candidate: filterState, editableLaps: editableLaps, fullCleaned: prepared.fullCleanedRecords)`. If non-`none`, sets `_filterFeedbackReason` and returns `false` without mutating committed state.
- Otherwise sets `_editableLaps = List.unmodifiable(editableLaps)`, `_lapSource = lapSource`, `_filterState = filterState`, updates `_mapTileStyle` if provided, clears `_filterFeedbackReason` and `_hoveredSampleIndex`, invokes `_runAnalyzePrepared()` **exactly once** (incrementing `analysisRevision` once), and calls `notifyListeners()` **once**.
- `DashboardScreen` never rebuilds or recalculates while the modal is open; `Cancel` never touches `AppController` (`0` recalculations, unchanged `analysisRevision`, preserved `US-43` scroll offset).

---

### 14.4 Shared Slippy Map Architecture (`US-60`)

1. **Extract `SlippyTileCanvas` (`lib/ui/common/slippy_tile_canvas.dart`)**:
   - Houses the Web Mercator XYZ tile viewport, `AnimationController` `fitBounds` / `zoomDelta` camera handling, HiDPI `selectTileZoom`, `Topo` over-zoom (`maxNativeZoom = 17` → `19`), `US-13` scroll-safe `Listener` (modifier-gated wheel zoom; raw wheel bubbles to parent scrollable), scale/pan gesture anchoring, and `LapMapTileProviderScope.of(context)`.
   - Exposes `SlippyMapController` (shared between Sprint 8 and Sprint 10) and two `RepaintBoundary`-wrapped painter callbacks:
     - `CustomPainter Function(double zoom, double topLeftWorldX, double topLeftWorldY) routePainterBuilder`
     - `CustomPainter Function(double zoom, double topLeftWorldX, double topLeftWorldY)? beaconPainterBuilder`
2. **Sprint 8 `SlippyMapViewport` (`lib/ui/tier4_splits/lap_inspector/slippy_map_viewport.dart`)**:
   - Thin wrapper over `SlippyTileCanvas` supplying `_LapRoutePainter` and `_ScrubBeaconPainter` — 100% behavior & pixel parity with Sprint 8.
3. **Sprint 10 `FullRunEditorMapView` (`lib/ui/header/lap_editor/full_run_editor_map_view.dart`)**:
   - Renders `Indoor / No GPS Track` fallback pane (`ValueKey('lap_editor_map_indoor_fallback')`, zero tile requests) when `!snapshot.hasValidGpsTrack`.
   - When outdoor GPS is valid, mounts `SlippyTileCanvas` (`initialBounds: snapshot.fullRunBounds`) with:
     - `_FullRunDraftRoutePainter`: draws excluded segments dashed slate (`#64748B`, `0.38` opacity, `2.2 px`, `[6, 4]`), included segments solid phase-colored (`3.8 px` core over `6.4 px` `#0B0F19` casing; `+1.0 px` core spotlight when `seg.lapIndex == selectedLapIndex`), Start (`A`) / Finish (`B`) circular pins, and compact interior lap boundary dots (`b_k`).
     - `_FullRunCursorBeaconPainter(repaint: cursorDistanceM)`: resolves `LapEditorMapService.resolveGpsAtDistance` on `cursorDistanceM.value` and paints the glowing concentric cyan/white beacon at 60 FPS without rebuilding the route layer.
   - Floating dark-lab overlay controls: 3-way basemap selector (`Dark Matter` / `OSM` / `Topo`, `ValueKey('lap_editor_map_style_${style.name}')`), `+` / `-` Zoom (`lap_editor_map_zoom_in` / `lap_editor_map_zoom_out`), `Fit All` (`lap_editor_map_fit_all`), and compact local-processing attribution pill.

---

### 14.5 Compact Dashboard Summary Bar & Dedicated Modal UI Architecture (`US-58`, `US-59`, `US-61`)

#### 14.5.1 `ActivityLapSummaryBar` (`lib/ui/header/activity_lap_summary_bar.dart`, replacing `ActivityPhaseFilterPanel`)

- Mounted on `DashboardScreen` directly below `ActivityBanner` / `PlacementWarningBanner` (`ValueKey('activity_lap_summary_bar')`).
- **Strictly Non-Expandable** (no collapse chevron, no inline `LapEditorTrack`).
- **Top Row / Compact Responsive Layout** (`Row` on `>= 860 px`; stacked `Column` on `< 860 px`):
  - Source badge (`ValueKey('lap_source_badge')`), optional `workoutName` & `workoutTargetModality` pills, included/total laps (`4 / 10 laps`), analyzed distance & percentage (`6.38 / 12.10 km • 53%`), analyzed duration (`28:18`).
  - Action cluster: conditional **`Active Only`** (`ValueKey('phase_filter_active_only_btn')`), conditional **`All Laps`** (`ValueKey('phase_filter_all_laps_btn')`), and prominent cyan primary button **`Edit Laps & Map`** / **`Modifica Lap e Mappa`** (`ValueKey('open_lap_editor_modal_btn')`) invoking `showLapPhaseMapEditorModal(context, controller)`.
- **Slim Proportional Visual Phase Strip** (`ValueKey('lap_summary_phase_strip')`, height `12 px`): `CustomPaint` spanning `[0.0, D_raw_total]` colored by each lap's canonical §10.1.1 phase color with excluded laps dimmed (`0.28` opacity) + `paintDiagonalHatch`.
- **Integrated Heuristic Warm-Up / Cool-Down Banner** (`ValueKey('heuristic_suggestion_banner')`): rendered cleanly inside the card footer when `controller.showHeuristicSuggestionBanner == true` (`apply_heuristic_phase_laps_btn` + `dismiss_heuristic_suggestion_btn`), preserving 1-click heuristic lap creation without expanding an inline editor.

#### 14.5.2 `LapEditorDraftController` & `LapPhaseMapEditorModal` (`lib/ui/header/lap_editor/`)

| File | Responsibility |
| :--- | :--- |
| `lib/ui/header/lap_editor/lap_editor_draft_controller.dart` | Isolated `ChangeNotifier` owning cloned `draftLaps`, `draftSource`, `draftFilterState`, `selectedLapIndex`, `mapTileStyle`, `guardrailReason`, `isDirty`, `canApply`, memoized `phaseSummaries`, memoized `LapEditorMapSnapshot`, and `ValueNotifier<double?> cursorDistanceM`. |
| `lib/ui/header/lap_editor/lap_phase_map_editor_modal.dart` | `showLapPhaseMapEditorModal(context, controller)` + responsive modal shell (`ValueKey('lap_phase_map_editor_modal')`). Desktop (`>= 1024 px`): centered `Dialog` (`maxWidth: 1280`, `height: 90%` viewport) with 2-column split workspace (`flex: 6` Map + Timeline+Telemetry \| `flex: 4` Precision Editor + Lap List). Tablet/Mobile (`< 1024 px`): full-screen dark-lab modal stacking Map (`220 px` portrait / `150 px` landscape) → Timeline+Telemetry → Precision Editor → Lap List. Sticky header (title, live draft summary, `Unsaved Draft` badge when dirty, `×`) + Present-Only Phase Chips + quick resets (`FIT`/`TCX Laps`, `Auto 1 km`, `Active Only`, `All Laps`) + guardrail banner + sticky footer (`Cancel` `lap_modal_cancel_btn` & `Apply Changes` `lap_modal_apply_btn`). |
| `lib/ui/header/lap_editor/full_run_editor_map_view.dart` | Draft-reactive full-run GPS map over `SlippyTileCanvas` + 60 FPS beacon + basemap/zoom/`Fit All` + indoor fallback. |
| `lib/ui/header/lap_editor/lap_precision_list_pane.dart` | Pinned Precision Single-Lap Numeric Editor (`Duration` `TextField` + `±1s`/`±5s` steppers; `Distance (km)` `TextField` + `±0.01`/`±0.05 km` steppers; bidirectional sync; `N == 1` disabled guard; auto-disabled bound steppers) + scrollable integrated Lap List (`1..N`, tap-to-select highlight, phase pills, `Split`, `Merge ↓`, thumb-friendly `>= 44 px` Include/Exclude `Switch.adaptive`). |

#### 14.5.3 Upgraded Callback-Driven `LapEditorTrack` (`lib/ui/header/lap_editor_track.dart`)

- Decoupled from direct `AppController` mutations: accepts `locale`, `prepared`, `rawTotalDist`, `laps`, `filterState`, `selectedLapIndex`, `ValueNotifier<double?>? cursorDistanceM`, and typed callbacks (`onSplitLapAt`, `onMoveLapBoundary`, `onRemoveLapBoundary`, `onUpdateLapPhase`, `onToggleLapInclusion`, `onSelectLap`).
- **Upgraded Pin-Drag Tooltip (`ValueKey('lap_pin_drag_tooltip')`, §13.3.1)**:
  - Two-line dark-lab floating pill clamped inside track width:
    - Line 1 (primary): `L{k}: {MM:SS} • {D_k} km  |  L{k+1}: {MM:SS} • {D_{k+1}} km` (clamped adjacent lap highlighted in Amber `#F59E0B` when within `0.1 m` of `50.0 m` floor).
    - Line 2 (context): `@ {b_k_km} km ({tau_k_fmt})`.
  - Updates `cursorDistanceM.value = clamped` continuously during horizontal drag so the GPS map beacon moves in lockstep with the pin.
- **Hover / Scrub Propagation & Fixed-Height Live Telemetry Strip (`ValueKey('lap_editor_hover_telemetry_strip')`, §13.3.2)**:
  - `MouseRegion.onHover` / `onExit` on both Top and Middle lanes (plus horizontal scrub on Middle lane for touch) updates `cursorDistanceM.value` without calling `setState` on the parent modal.
  - `ValueListenableBuilder<double?>` beneath the track renders a fixed-min-height (`minHeight: 34 px` desktop / `48 px` mobile) readout strip displaying `L{k} ({Phase})` (+ `Excluded`), `{km} km`, `{elapsed}`, `Alt {z} m`, `Pace` & `GAP`, `HR` (`bpm` when available), or `s.lapMapHoverHint` when `null`.

---

### 14.6 Legacy File Retirement, Test Migration & Verification Plan (`US-62`, Docker-Only)

1. **Retired Files**:
   - Delete `lib/ui/header/activity_phase_filter_panel.dart` (replaced by `lib/ui/header/activity_lap_summary_bar.dart`).
   - Delete `lib/ui/header/edit_laps_sheet.dart` (replaced by `lib/ui/header/lap_editor/lap_phase_map_editor_modal.dart`).
2. **Legacy Widget & Golden Test Migration Matrix**:
   - `test/widget/phase_filter_widget_test.dart`, `test/widget/lap_editor_widget_test.dart`, `test/widget/activity_trimming_widget_test.dart`, `test/widget/mobile_responsive_widget_test.dart`: update assertions targeting inline `ActivityPhaseFilterPanel` / `EditLapsSheet` to interact via `ActivityLapSummaryBar` (`open_lap_editor_modal_btn` → `LapPhaseMapEditorModal` → `lap_modal_apply_btn` / `lap_modal_cancel_btn`) while preserving 100% of Sprint 4–9 behavioral coverage.
   - `test/goldens/dashboard_screenshots_test.dart`: migrate Goldens `15`–`18`, `20`, `23`, `25`, `28`–`30` off removed `ActivityPhaseFilterPanel` / `EditLapsSheet` keys so all `01`–`42` remain green and regression-free, wrapped in `LapMapTileProviderScope(tileBuilder: offlineProceduralMapTileBuilder, ...)` wherever the new modal opens.
3. **New Sprint 10 Unit & Counter-Test Suite (`test/unit/lap_precision_editor_test.dart`)**:
   - `interpolateDistanceAtElapsedSec`: monotonicity, clamping, duplicate-timestamp handling, zero NaN/Infinity.
   - Stopped-plateau counter-test: constant `d_stop` on direct time entry; rightward and leftward stepper escape on `±1s` / `±5s`.
   - Case A (`1..N-1` end boundary shift) & Case B (`N` start boundary shift): exact conservation `sum(D_k) == D_raw_total` (`±0.01 m`), non-adjacent lap bit-for-bit invariance, `50.0 m` clamping, `N == 1` disabled guard.
   - Input parsers (`MM:SS`, `H:MM:SS`, integer seconds, `.` & `,` km, malformed rejection).
   - `LapEditorMapService`: RDP threshold (`> 2500` vs `<= 2500`), `O(log M)` `resolveGpsAtDistance` sub-second interpolation, `±15 s / ±75 m` fallback, long-tunnel `null` hide, indoor `hasValidGpsTrack == false`.
   - `AppController.applyLapEditorDraft`: single `analysisRevision` increment, §10.8.1 rejection invariance.
4. **New Sprint 10 4-Viewport Widget Suite (`test/widget/lap_editor_modal_widget_test.dart`)**:
   - Zero `RenderFlex` overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` and `IT`.
   - Verifies `ActivityLapSummaryBar` renders non-expandable with visual phase strip, `Active Only`/`All Laps`, heuristic banner, and `Edit Laps & Map` CTA.
   - Verifies `Cancel` produces `0` dashboard recalculations (`analysisRevision` unchanged) and preserves `US-43` scroll offset; `Apply Changes` commits in `1` recalculation.
   - Verifies numeric Duration/Distance inputs + steppers bidirectional sync, malformed-input revert, `N == 1` disabled guard, pin-drag tooltip displaying adjacent `Duration • Distance km`, hover telemetry strip updates, and `"Indoor / No GPS Track"` fallback on GPS-less fixture.
5. **Tri-Fixture Diagnostic Invariance (`lib/domain/services/diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart`)**:
   - Adds `sprint10PrecisionEditor` audit block confirming bit-for-bit Sprint 1–9 invariance across `24915433799.zip` (`84/100`), `25271317917.zip` (`71/100`), and `25136401457.zip` (`2/4` pillars, `83/100`) plus local boundary shift & stopped-plateau verification metrics.
6. **Sprint 10 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/43`–`48`)**:
   - `43-sprint10-compact-dashboard-summary-bar.png` (`1440×900`)
   - `44-sprint10-desktop-modal-map-timeline-and-numeric.png` (`1440×900`)
   - `45-sprint10-pin-drag-tooltip-and-local-shift.png` (`1440×900`)
   - `46-sprint10-indoor-no-gps-modal-fallback.png` (`1440×900`)
   - `47-sprint10-italian-modal-and-summary-bar.png` (`1440×900`)
   - `48-sprint10-mobile-portrait-summary-and-modal.png` (`390×844`)

---

### 14.7 `v1.9.1` Architectural Refinement — Full-Width Map + Timeline Modal & Unified `LapActionBottomSheet` (`2026-12-11`)

1. **Retired Component**: Delete `lib/ui/header/lap_editor/lap_precision_list_pane.dart` (the persistent 30-lap list sidebar).
2. **Streamlined `LapPhaseMapEditorModal` (`lib/ui/header/lap_editor/lap_phase_map_editor_modal.dart`)**:
   - Single-column full-width layout across Desktop (`maxWidth: 1180 px`, `maxHeight: 90%` viewport) and Tablet/Mobile (full-screen): Sticky Header + Phase Chips & Quick Resets → **Full-Width `FullRunEditorMapView`** (`Expanded` on desktop, responsive height on mobile) → **Full-Width `LapEditorTrack` + Live Hover Telemetry Strip** → Sticky Footer (`Cancel` / `Apply Changes`).
3. **Unified Centered `LapActionBottomSheet` (`lib/ui/header/lap_editor/lap_action_bottom_sheet.dart`)**:
   - Invoked identically on Desktop, Tablet, and Mobile via `showModalBottomSheet(..., isScrollControlled: true, useRootNavigator: false, constraints: const BoxConstraints(maxWidth: 620))` whenever the user clicks/taps either lane of `LapEditorTrack`.
   - Wraps its body in `ListenableBuilder(listenable: draft, ...)` so precision steppers (`±1s`/`±5s`, `±0.01`/`±0.05 km`), phase pills, and include/exclude switches update the draft, timeline, and background GPS map live (also updating `draft.setCursorDistance(boundaryM)` on boundary edits so the beacon tracks the edited cut).
   - **Lap Mode (`hitMarkerIndex == null`)**: Include/Exclude `Switch.adaptive`, 5-Phase pills, Precision Length editor (`Duration` + `Distance (km)` + steppers, local boundary shift, `N == 1` guard), Split button (exact clicked `distanceM` when `canAddMarkerAt` holds, else midpoint fallback when `lap.distanceM >= 2 * minLapDistanceM`), and Merge-with-next button (when `lapIndex < laps.length`).
   - **Separator Mode (`hitMarkerIndex != null`)**: Remove Separator / Merge `Lap k` + `Lap k+1` button (auto-pops sheet), Precision Boundary editor adjusting `Lap k` (moving `b_k`) while displaying live `L{k}` & `L{k+1}` Duration + Distance, and compact Include/Exclude + Phase controls for both `Lap k` and `Lap k+1`.
4. **Simplified `LapEditorTrack` (`lib/ui/header/lap_editor_track.dart`)**:
   - Replaces its internal desktop `showMenu` + mobile `_openTouchActionSheet` branches with a single clean callback `onTimelineTap(double distanceM, int? hitMarkerIndex)` wired by `LapPhaseMapEditorModal` to `showLapActionBottomSheet(...)`.

---

### 14.8 `v1.9.2` Technical Refinement — Map Focus Bounds, Merge Previous & Timeline Zoom/Pan (`2026-12-11`)

1. **`SlippyMapController.requestFitBounds(GeoBounds bounds)` (`lib/ui/common/slippy_tile_canvas.dart`)**:
   - Adds `GeoBounds? _pendingFitBounds` + `int _fitBoundsRequestCount` and `requestFitBounds(GeoBounds bounds)` so `SlippyTileCanvas` smoothly animates (`_animateFitBounds`) to any arbitrary geographic bounding box (single lap or adjacent lap pair), without resetting camera state when the bottom sheet closes.
2. **`LapEditorMapService.boundsForLaps(LapEditorMapSnapshot snapshot, Set<int> lapIndices)` (`lib/domain/services/lap_editor_map_service.dart`)**:
   - Pure-Dart helper computing the tight WGS-84 `GeoBounds` across all vertices of the requested lap indices (returning `null` if no valid GPS vertices exist in those laps, falling back safely to no camera move).
   - `LapPhaseMapEditorModal` passes a shared `SlippyMapController` to `FullRunEditorMapView` and triggers `_mapController.requestFitBounds(bounds)` in `_handleTimelineTap` for `{lap.lapIndex}` (Lap tap) or `{leftLap.lapIndex, rightLap.lapIndex}` (Boundary marker tap).
3. **Merge Previous in `LapActionBottomSheet` (`lib/ui/header/lap_editor/lap_action_bottom_sheet.dart`)**:
   - Adds `lap_sheet_merge_prev_btn` (when `lap.lapIndex > 1`, calling `draft.removeLapBoundary(lap.lapIndex - 2)` and closing the sheet) alongside `lap_sheet_merge_next_btn` and `lap_sheet_split_btn`.
4. **Zoomable & Pannable `LapEditorTrack` (`lib/ui/header/lap_editor_track.dart`)**:
   - Tracks `_zoomFactor` (`1.0` to `10.0`) and `_viewStartM` (`0.0` to `rawTotalDist - visibleSpanM`), mapping `[viewStartM, viewStartM + visibleSpanM]` cleanly to `[0, innerWidth]` across both `_TopLapRibbonPainter` and `_MiddleSparklinePainter` (with clipping to the visible window so off-screen laps/sparklines render cleanly).
   - **Mouse-Wheel Zoom**: `Listener.onPointerSignal` (`PointerScrollEvent`) anchored at `localPosition.dx` adjusts `_zoomFactor` and `_viewStartM` smoothly; registers with `pointerSignalResolver` when consuming zoom so it doesn't scroll the modal behind.
   - **Touch Pinch-to-Zoom & Pan**: Uses scale/drag gesture handling so 2-finger pinch zooms anchored at focal point, single-pointer drag on a pin moves the boundary pin, and single-pointer horizontal drag outside pins pans `_viewStartM` when `_zoomFactor > 1.0`.
   - **Compact Zoom Toolbar + Viewport Indicator**: Adds `-` (`lap_timeline_zoom_out_btn`), `1.0×` reset pill (`lap_timeline_zoom_reset_btn`), and `+` (`lap_timeline_zoom_in_btn`) plus a slim `4 px` horizontal position bar when `_zoomFactor > 1.0`.

---

### 14.9 `v1.9.3` Simplification — Single-Mode `LapActionBottomSheet` & Marker Focus-Only Tap (`2026-12-11`)

- **`LapPhaseMapEditorModal._handleTimelineTap`**: When `hitMarkerIndex != null`, computes `LapEditorMapService.boundsForLaps(snapshot, {leftLap.lapIndex, rightLap.lapIndex})`, calls `_mapController.requestFitBounds(bounds)`, updates `_draft.setCursorDistance(leftLap.endDistanceM)`, and returns without opening a bottom sheet.
- **`LapActionBottomSheet`**: Simplified to single-mode (Lap-only), removing Mode B (`hitMarkerIndex`, `_buildBoundaryModeBody`, `_buildCompactLapControls`) and rendering centered symmetric `Merge Prev` • `Split` • `Merge Next` buttons.
- **`LapEditorTrack`**: Permanently reserves the `4 px` viewport indicator height slot and applies smooth delta-proportional wheel zoom (`math.exp(-clampedDy * 0.0012)`).

---

## 15. Sprint 11 (`v1.10 Evolution`) Architecture — Elevation-First Lap Editor Timeline, Sticky Tier 4 Header, Unified Scroll-Safe Chart Zoom & Separated Pace/GAP Lap Inspector Overlays (`US-63` – `US-66`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-63` (Elevation-first `LapEditorTrack` with independent `Elevation`/`Pace`/`HR` toggles, global `12.0 m` span floor, upgraded Altitude/Grade live hover strip & indoor fallback), `US-64` (Sticky 18-column TIER 4 `SplitsHeatmapTable` header via `CustomScrollView` + `SliverMainAxisGroup` + zero-drift bidirectional horizontal scroll sync & non-blocking `ScientificHeaderTooltip` overlays, with standalone box-widget test compatibility), `US-65` (Pure-Dart 1D/2D `ChartZoomViewport` engine + shared `ChartZoomToolbar`/`ChartZoomScrollSafeListener` with mandatory `Ctrl`/`Cmd` + wheel across Tier 2 Chart 1, Tier 3 Charts 2–5, and `LapEditorTrack`, explicitly excluding Charts 6 & 7A), `US-66` (Separated `LapOverlayMetric.pace` & `LapOverlayMetric.gap` with unified inverted Right Y-Axis union bounds, bilingual `EN`/`IT` parity, tri-fixture invariance audit, 4-viewport Docker regression suite & Golden PNGs `49`–`54`).

---

### 15.1 Architectural Philosophy & Non-Negotiable Constraints

1. **Zero New `pubspec.yaml` Dependencies**: Strictly `flutter` + `archive`. All 1D/2D focal zoom math, bidirectional horizontal scroll synchronization, sliver sticky headers, and telemetry framing use Pure-Dart and standard Flutter primitives.
2. **Zero Flutter UI Imports in `lib/domain/`**: Every zoom viewport state reducer, stream-availability/toggle resolver, global elevation framing calculation, unified `Pace + GAP` axis union calculator, and cursor grade telemetry lookup lives strictly in Pure Dart inside `lib/domain/`.
3. **100% Dockerized Execution**: All static analysis (`./scripts/analyze.sh`), unit/widget tests (`./scripts/test.sh`), diagnostic exports, and Golden PNG generation (`./scripts/generate-reports.sh`) execute strictly inside Docker with zero external network I/O.
4. **KISS / YAGNI + Strategic Foresight**:
   - *KISS*: Keep zoom state local to each chart widget (`StatefulWidget`, auto-reset on `activity` or scatter-mode change) rather than polluting `AppController` with ephemeral viewport state. Keep bidirectional horizontal scroll sync in a tiny ~35-line guarded listener pair (zero external `linked_scroll_controller` package).
   - *Strategic Foresight*: Centralizing focal-zoom math (`lib/domain/models/chart_zoom_viewport.dart`) and the scroll-safe modifier-gated wheel + toolbar UI (`lib/ui/common/chart_zoom_controls.dart`) eliminates 6 duplicated gesture/clamping implementations and enforces one identical `US-13` scroll-safety contract across Tier 2, Tier 3, and `LapEditorTrack`.
   - *Strict Sprint 1–10 Invariance*: Zero modifications to `SignalCleaner`, `BiomechanicsEngine`, `ThresholdEvaluator`, `DurabilityEngine`, `RunTypeDetector`, `SplitCalculator`, or `VirtualCoach`. All 3 real fixtures (`84/100`, `71/100`, `83/100`) remain bit-for-bit identical.

---

### 15.2 Shared Reusable Zoom & Viewport Engine (`US-65`)

#### 15.2.1 Pure-Dart Immutable Viewport Math (`lib/domain/models/chart_zoom_viewport.dart`, 0 Flutter imports)

Provide two small, immutable value classes sharing canonical bounds (`minZoom = 1.0`, `maxZoom = 10.0`, `stepFactor = 1.35`, `snapResetThreshold = 1.02`):

1. **`ChartZoomViewport1D`** (used by Chart 1, Chart 3, Chart 4, Chart 5, and `LapEditorTrack`):
   - Fields: `final double zoom;` (`[1.0, 10.0]`), `final double viewStart;` (normalized origin in `[0.0, 1.0 - 1.0 / zoom]`).
   - Constants & Getters: `static const ChartZoomViewport1D identity = ChartZoomViewport1D();`, `bool get isZoomed => zoom > 1.0001;`, `double get visibleSpan => 1.0 / zoom;`, `double get viewEnd => (viewStart + visibleSpan).clamp(0.0, 1.0);`, `bool get canZoomIn => zoom < maxZoom - 1e-4;`, `bool get canZoomOut => isZoomed;`.
   - Pure Reducers:
     - `ChartZoomViewport1D zoomAtAnchor({required double nextZoom, double anchorFraction = 0.5})`: clamps `nextZoom` to `[1.0, 10.0]`, snaps to `1.0` when zooming out below `1.02`, and computes cursor-anchored origin:
       `nextStart = (viewStart + anchor * (1/zoom - 1/snappedZoom)).clamp(0.0, 1.0 - 1/snappedZoom)` (`0.0` when `!isZoomed`).
     - `ChartZoomViewport1D zoomIn({double anchorFraction = 0.5})` → `zoomAtAnchor(nextZoom: zoom * stepFactor, anchorFraction: anchorFraction)`.
     - `ChartZoomViewport1D zoomOut({double anchorFraction = 0.5})` → `zoomAtAnchor(nextZoom: zoom / stepFactor, anchorFraction: anchorFraction)`.
     - `ChartZoomViewport1D panByNormalizedDelta(double deltaViewportFraction)`: shifts `viewStart` by `-deltaViewportFraction * visibleSpan`, strictly clamped to `[0.0, 1.0 - visibleSpan]` (no-op when `!isZoomed`).
     - `ChartZoomViewport1D reset() => identity;`
   - Projection Helpers:
     - `double toViewportFraction(double globalFraction) => (globalFraction - viewStart) * zoom;` (maps `[viewStart, viewEnd]` → `[0.0, 1.0]`).
     - `double fromViewportFraction(double viewportFraction) => (viewStart + viewportFraction.clamp(0.0, 1.0) * visibleSpan).clamp(0.0, 1.0);`
2. **`ChartZoomViewport2D`** (used by Chart 2 `StiffnessScatterChart` — uniform $z_x = z_y = z$):
   - Fields: `final double zoom;` (`[1.0, 10.0]`), `final double viewStartX;`, `final double viewStartY;` (both normalized `[0.0, 1.0 - 1.0 / zoom]` in screen-left→right and screen-bottom→top data space).
   - Identical `zoomAtAnchor({required double nextZoom, double anchorX = 0.5, double anchorY = 0.5})`, `zoomIn`, `zoomOut`, `panByNormalizedDelta(double dxViewportFrac, double dyViewportFrac)`, `reset()`, `toViewportX`, `toViewportY`, `fromViewportX`, `fromViewportY`, preserving uniform correlation aspect ratio (`z_x == z_y`).

#### 15.2.2 Shared Scroll-Safe UI Toolbar & Gesture Helpers (`lib/ui/common/chart_zoom_controls.dart`)

1. **`ChartZoomToolbar`** (`StatelessWidget`):
   - Props: `required String keyPrefix`, `required double zoom`, `required AppLocale locale`, `required VoidCallback onZoomIn`, `required VoidCallback onZoomOut`, `required VoidCallback onReset`, `bool compact = false`.
   - Renders a sleek dark-lab bordered pill row:
     - `-` button (`ValueKey('${keyPrefix}_zoom_out_btn')`, disabled at `1.0×`, tooltip `s.chartZoomOutTooltip`).
     - Monospace live readout (`ValueKey('${keyPrefix}_zoom_badge')`, e.g. `'${zoom.toStringAsFixed(1)}×'`, wrapped in `Tooltip(message: s.chartZoomCtrlWheelHint)`).
     - `+` button (`ValueKey('${keyPrefix}_zoom_in_btn')`, disabled at `10.0×`, tooltip `s.chartZoomInTooltip`).
     - `Reset` button (`ValueKey('${keyPrefix}_zoom_reset_btn')`, label `s.chartZoomResetLabel`, muted/disabled when `zoom <= 1.0001`, tooltip `s.chartZoomResetTooltip`).
2. **Mandatory `Ctrl`/`Cmd` Wheel Helper (`handleChartZoomPointerSignal`)**:
   - Checks `final isModifierHeld = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed;`.
   - **Strict `US-13` Rule**: If `!isModifierHeld` or `event is! PointerScrollEvent` or `event.scrollDelta.dy.abs() < 0.01`, returns `false` immediately **without** registering with `pointerSignalResolver` — unmodified mouse-wheel scrolling always bubbles cleanly to the dashboard or modal vertical scrollable.
   - When modifier is held: registers with `GestureBinding.instance.pointerSignalResolver`, computes smooth exponential factor `math.exp(-event.scrollDelta.dy.clamp(-120.0, 120.0) * 0.0012)`, and invokes the caller's anchor callback with normalized `(anchorX, anchorY)`.
3. **`ChartZoomViewportBar`** (`StatelessWidget`):
   - Permanently reserves a `4.0 px` height slot (zero layout flicker between `1.0×` and `> 1.0×`). When `viewport.isZoomed`, paints a crisp cyan-accented thumb (`startFraction = viewport.viewStart`, `widthFraction = viewport.visibleSpan.clamp(0.02, 1.0)`) via `RepaintBoundary` + `CustomPaint`.

---

### 15.3 Elevation-First `LapEditorTrack` Architecture (`US-63` & `US-65`)

#### 15.3.1 Pure-Dart Stream Availability, Toggle Resolution & Global Framing (`lib/domain/models/lap_track_telemetry.dart`, 0 Flutter imports)

Because `SignalCleaner` defaults missing altitude to `0.0` in `CleanedRecordData`, stream availability MUST inspect `prepared.rawActivity.records` when non-empty (falling back to `prepared.fullCleanedRecords` only in synthetic tests with empty `rawActivity.records`):

1. **`LapTrackStreamAvailability`**:
   - `final bool hasValidElevationStream;` (`>= 2` finite non-null `altitudeM` samples in raw records; or when raw records empty, `>= 2` finite `altitudeM` samples with non-zero variance or non-zero values).
   - `final bool hasValidPaceStream;` (`>= 2` active running records with `speedMs >= 1.80` and finite `paceSecPerKm`).
   - `final bool hasValidHrStream;` (`>= 2` finite positive `heartRateBpm` samples).
   - Factory `LapTrackStreamAvailability.fromPrepared(PreparedRawActivity prepared)`.
2. **`LapTrackToggleState`**:
   - Fields: `final bool showElevation;`, `final bool showPace;`, `final bool showHr;`.
   - Factory `LapTrackToggleState.defaultFor(LapTrackStreamAvailability avail)`:
     - Outdoor (`avail.hasValidElevationStream == true`): `(showElevation: true, showPace: false, showHr: false)`.
     - Indoor / Treadmill (`avail.hasValidElevationStream == false`): `(showElevation: false, showPace: avail.hasValidPaceStream, showHr: !avail.hasValidPaceStream && avail.hasValidHrStream)`.
   - Immutable `copyWith(...)` and `reconcileWith(LapTrackStreamAvailability avail)` (clamps unavailable layers to `false`).
3. **`LapTrackGlobalSeries` & `LapTrackGlobalBounds`**:
   - Pure-Dart builder `LapTrackGlobalSeries.fromPrepared(PreparedRawActivity prepared)` (computed once per `PreparedRawActivity`, cached in `_LapEditorTrackState` — zero smoothing inside `paint()`):
     - Downsamples `prepared.fullCleanedRecords` to `<= 800` evenly spaced points preserving distance, `altitudeM` (when `hasValidElevationStream`), 5 s centered smoothed `paceSecPerKm` (`null` when `speedMs < 1.80` for stop breaks, clamped `[150, 600]`), and 3 s centered smoothed `heartRateBpm`.
     - **Global Elevation Axis (`12.0 m` Floor, §14.1.2)**:
       `deltaZPlot = math.max(12.0, 1.30 * (zMax - zMin))`, `elevAxisMin = zMid - deltaZPlot / 2`, `elevAxisMax = zMid + deltaZPlot / 2`.
     - **Global Pace Axis (Inverted, `>= 30 s/km` Floor)**:
       `paceSpan = math.max(30.0, 1.15 * (paceMax - paceMin))`, centered on `paceMid`, clamped non-negative.
     - **Global HR Axis (`>= 10 bpm` Floor)**:
       `hrSpan = math.max(10.0, 1.15 * (hrMax - hrMin))`, centered on `hrMid`, clamped non-negative.
4. **Smoothed Grade in `LapEditorCursorTelemetry` (`lib/domain/models/lap_editor_map_data.dart` & `lap_editor_map_service.dart`)**:
   - Add `final double? gradePercent;` to `LapEditorCursorTelemetry`.
   - Populate in `LapEditorMapService.resolveCursorTelemetry` from Stage 3 smoothed `gradePercent` on `prepared.fullCleanedRecords` (set to `null` when `!LapTrackStreamAvailability.fromPrepared(prepared).hasValidElevationStream` so indoor runs display `—`).

#### 15.3.2 Upgraded `LapEditorTrack` (`lib/ui/header/lap_editor_track.dart`)

- Migrates internal `_zoomFactor`/`_viewStartM` to `ChartZoomViewport1D` (`_viewport`), replaces unmodified wheel zoom with `handleChartZoomPointerSignal` (**mandatory `Ctrl`/`Cmd` + wheel**), and mounts `ChartZoomToolbar(keyPrefix: 'lap_timeline', ...)` + `ChartZoomViewportBar`.
- Caches `_availability`, `_toggles` (`LapTrackToggleState.defaultFor(_availability)`), and `_series` (`LapTrackGlobalSeries.fromPrepared(widget.prepared)`), resetting cleanly in `didUpdateWidget` when `widget.prepared` changes.
- **Independent Telemetry Toggle Strip** (above/alongside the zoom toolbar, wrapping cleanly on `< 600 px`):
  - `Elevation` (`ValueKey('lap_track_toggle_elevation')`, disabled with `s.lapTrackNoElevationTooltip` when `!_availability.hasValidElevationStream`).
  - `Pace` (`ValueKey('lap_track_toggle_pace')`, disabled with `s.lapTrackNoPaceTooltip` when `!_availability.hasValidPaceStream`).
  - `HR` (`ValueKey('lap_track_toggle_hr')`, disabled with `s.lapTrackNoHrTooltip` when `!_availability.hasValidHrStream`).
- **Upgraded `_MiddleTelemetryPainter`** (replacing GAP+HR-only `_MiddleSparklinePainter`):
  - Renders active layers in strict visual back-to-front order on their zoom-invariant global Y-axes:
    1. `Elevation` (if ON & available): filled `#64748B` (`0.26` opacity) + `1.5 px` `#94A3B8` ridge stroke.
    2. `Pace` (if ON & available): solid `1.6 px` `#0EA5E9` (inverted: faster at top), `moveTo` break across stops (`pace == null`).
    3. `HR` (if ON & available): solid `1.5 px` `#EF4444` (standard: higher at top).
  - Preserves vertical dashed lap boundary drop-lines and dimmed/diagonally hatched excluded-lap overlays.
- **Upgraded Live Hover Telemetry Strip (`ValueKey('lap_editor_hover_telemetry_strip')`, §14.1.4)**:
  - Displays: `L{k} ({PhaseLabel})` (+ `Excluded`), `{d_raw_km} km`, `{elapsed}`, **`{z_m} m`** (`1` decimal or `—`), **`{+g.g%}`** (`s.lapTrackGradeLabel`, or `—`), `Pace {mm:ss}/km`, and `{hr} bpm` (or `—`).

---

### 15.4 Sticky 18-Column TIER 4 Header Architecture (`US-64`)

#### 15.4.1 `CustomScrollView` + `SliverMainAxisGroup` + `SliverPersistentHeader`

1. **`DashboardScreen` (`lib/ui/dashboard_screen.dart`)**:
   - Replaces `SingleChildScrollView(key: const ValueKey('dashboard_main_scroll_view'), child: ...)` with **`CustomScrollView(key: const ValueKey('dashboard_main_scroll_view'), slivers: [...])`**:
     - `SliverToBoxAdapter`: `ActivityBanner` + optional `PlacementWarningBanner` + `Padding` wrapping `ErrorBanner`, `ActivityLapSummaryBar`, TIER 1, TIER 2, TIER 3, and TIER 4 `TierSectionHeader`.
     - `SliverPadding(padding: EdgeInsets.fromLTRB(pagePad.left, 0, pagePad.right, 32), sliver: SliverSplitsHeatmapTable(activity: act, controller: controller))`!
   - Preserves `US-43` scroll-position anchoring (`CustomScrollView` maintains its `ScrollPosition` identically across `AppController` updates) and preserves all existing test finders targeting `ValueKey('dashboard_main_scroll_view')`.
2. **`SliverSplitsHeatmapTable` + Standalone `SplitsHeatmapTable` (`lib/ui/tier4_splits/splits_heatmap_table.dart`)**:
   - Extract shared row-building and header-building helpers into a shared mixin/controller class so **zero** table cell or heatmap logic is duplicated.
   - **Zero-Drift Bidirectional Horizontal Scroll Sync (0 External Packages)**:
     - Owns two `ScrollController`s: `_headerHorizontalController` and `_bodyHorizontalController`, linked via a guarded listener (`bool _isSyncingHorizontal = false`).
     - Guarantees `0.0 px` sub-pixel drift whether the user scrolls the body (`tier4_metrics_scroll_view`), drags the scrollbar, or scrolls the sticky header horizontally.
   - **`SliverSplitsHeatmapTable`** returns a `SliverMainAxisGroup(slivers: [...])`:
     1. **Card Top Chrome (`SliverToBoxAdapter`)**: Top rounded card border, `TIER 4 • CHART 7B` badge, title, subtitle, `ChartInfoTooltip`, trailing `tier4_lap_source_pill` + `tier4_synced_hint`, and mobile `tier4_scroll_metrics_hint`.
     2. **Sticky 18-Column Header (`SliverPersistentHeader(pinned: true, delegate: _StickySplitsHeaderDelegate(...))`)**:
        - `minExtent = maxExtent = _kHeadingRowHeight` (`40.0 px`).
        - Keyed with `ValueKey('tier4_sticky_header_row')`.
        - Renders the frozen `SPLIT` column header (`108.0 px`, `LabTheme.cardSurfaceLight`, right border/shadow) + `Expanded` `SingleChildScrollView(key: const ValueKey('tier4_header_horizontal_scroll'), controller: _headerHorizontalController, scrollDirection: Axis.horizontal, ...)` containing Columns 2–18 (`1278.0 px`) with all 17 `ScientificHeaderTooltip` widgets.
        - Adds subtle bottom elevation shadow and crisp bottom divider whenever `overlapsContent == true`.
     3. **Table Body + Bottom Card Chrome (`SliverToBoxAdapter`)**:
        - Renders frozen `SPLIT` body rows (`tier4_frozen_split_column`) + `Expanded` `Scrollbar(controller: _bodyHorizontalController, thumbVisibility: true, child: SingleChildScrollView(key: const ValueKey('tier4_metrics_scroll_view'), controller: _bodyHorizontalController, scrollDirection: Axis.horizontal, ...))` containing Columns 2–18 body rows and discontinuity separator rows, closed with the card's bottom border and rounded corners.
   - **Non-Blocking Tooltips (`US-13`, `US-16`)**: `ScientificHeaderTooltip` opens in the root `Overlay` / modal bottom sheet above all slivers (zero z-index clipping) and never intercepts vertical or horizontal wheel scrolling.
   - **Standalone Test Compatibility**: `SplitsHeatmapTable` remains a drop-in `StatefulWidget` box widget using the exact same shared builders so any standalone widget test pumping `SplitsHeatmapTable` outside a `CustomScrollView` continues passing without modification.

---

### 15.5 Tier 2 & Tier 3 Chart Zoom Integration (`US-65`)

| Chart Widget | File | Viewport | `keyPrefix` | Scientific & Rendering Contract |
| :--- | :--- | :---: | :---: | :--- |
| **Chart 1** (`SynchronizedExplorerChart`) | `lib/ui/tier2_timeseries/synchronized_explorer_chart.dart` | `ChartZoomViewport1D` | `chart1` | Global Y-axis bounds over all `activeSamples`; `canvas.clipRect` on elevation backdrop, primary/secondary traces, lap dividers & crosshair; scrub maps `dx/w` via `viewport.fromViewportFraction`; when `isZoomed`, horizontal drag pans (hover/tap still scrubs); when `!isZoomed`, horizontal drag scrubs as before; `ChartZoomToolbar` in `SectionCard.trailing` + `ChartZoomViewportBar` below canvas. |
| **Chart 2** (`StiffnessScatterChart`) | `lib/ui/tier3_correlations/stiffness_scatter_chart.dart` | `ChartZoomViewport2D` | `chart2` | Uniform 2D zoom (`z_x == z_y`) over global P2–P98 `_ScatterPlotData`; dynamic X (`left/mid/right`, respecting `invertX` in mode 0) and Y (`min/mid/max`) axis tick labels computed from visible `[visMin, visMax]`; `canvas.clipRect(rect)` clips all dots, $T_1$/$T_3$ centroids, and $T_1 \rightarrow T_3$ drift vector; 2D pan active only when `viewport.isZoomed` (never traps vertical page scroll at `1.0×`); resets on `activity` or `_mode` change. |
| **Chart 3** (`GaitDutyRibbonChart`) | `lib/ui/tier3_correlations/gait_duty_ribbon_chart.dart` | `ChartZoomViewport1D` | `chart3` | Global Y-axis (`100%` stacked stance/flight + `0–100` ORI); when `viewport.isZoomed`, projects discrete bars across viewport width (`pitchZoomed = basePitch * zoom`, shifted by `-viewStart * basePlotWidth`) clipped to plot rect with adaptive `L*` labels, `║` discontinuity dividers, dashed ORI jumps & hover highlight; when `!viewport.isZoomed`, retains Sprint 6 `layout.needsScroll` mobile horizontal scroll verbatim; `ChartZoomToolbar` in `SectionCard.trailing` + `ChartZoomViewportBar`. |
| **Chart 4** (`GctAsymmetryChart`) | `lib/ui/tier3_correlations/gct_asymmetry_chart.dart` | `ChartZoomViewport1D` | `chart4` | Global Y-axis (`±2.5%` around `50.0%` reference line); identical zoomed bar projection & clipping as Chart 3 preserving full-width `50.0%` line, `L`/`R` markers, adaptive `L*` labels, `║` dividers & hover highlight; retains Sprint 6 mobile horizontal scroll when `!viewport.isZoomed`; `ChartZoomToolbar` in `SectionCard.trailing` + `ChartZoomViewportBar`. |
| **Chart 5** (`AerobicDecouplingChart`) | `lib/ui/tier3_correlations/aerobic_decoupling_chart.dart` | `ChartZoomViewport1D` | `chart5` | Global Y-axis (`minEf`, `maxEf`), session-level `H1`/`H2` means (`ef1`, `ef2`), session-level midpoint (`(n - 1) / 2.0`), and session-level OLS `(slope, intercept)` computed over **all** `steadySamples` (never recomputed on zoomed subset); projected through `viewport.toViewportFraction` and clipped strictly to plot rect `[20, w - 20]`; `ChartZoomToolbar` in `SectionCard.trailing` + `ChartZoomViewportBar`. |
| **Charts 6 & 7A** | `pace_bucket_profile_chart.dart`, `fatigue_drift_radar_chart.dart` | **None** | — | Strictly excluded per §14.3.2: zero zoom controls, zero zoom listeners. |

---

### 15.6 Separated `Pace` & `GAP` Independent Overlays in Lap Detail Inspector (`US-66`)

1. **Domain Model (`lib/domain/models/lap_inspector_data.dart`)**:
   - Replace `LapOverlayMetric.paceGap` with `LapOverlayMetric.pace` and `LapOverlayMetric.gap` (`9` values total: `grade`, `pace`, `gap`, `heartRate`, `power`, `cadence`, `gct`, `gctBalance`, `kLeg`).
   - `bool get isInvertedAxis => this == LapOverlayMetric.pace || this == LapOverlayMetric.gap;`
   - `LapProfileSample.valueForMetric`: `pace => smoothed5sPaceSecPerKm`, `gap => smoothed5sGapPaceSecPerKm`.
2. **Domain Service (`lib/domain/services/lap_inspector_service.dart`)**:
   - Build independent `LapOverlayStreamStats` for `pace` (`isAvailable: activeSpeedCount > 0 && paceVals.isNotEmpty`, `minSpan: 30.0`) and `gap` (`isAvailable: hasAltitude && activeSpeedCount > 0 && gapVals.isNotEmpty`, `minSpan: 30.0`).
   - Add pure-Dart static helpers:
     - `static bool isUnifiedPaceGapPair(List<LapOverlayMetric> activeOverlays)`: `true` iff `activeOverlays.length == 2` and contains both `pace` and `gap`.
     - `static LapOverlayStreamStats? computeUnifiedPaceGapStats(Map<LapOverlayMetric, LapOverlayStreamStats> overlayStats)`: computes union `[min(p_pace, p_gap), max(p_pace, p_gap)]` with `minSpan >= 30.0 s/km`, `isInvertedAxis = true`, and clean `8%` vertical padding (non-negative clamped).
     - `static List<LapOverlayMetric> defaultOverlaysFor(LapInspectorData data)`: returns `[pace, gap]` if both available, else `[pace]` if `pace` available, else first available metric or `const []`.
3. **State (`lib/state/app_controller.dart`)**:
   - Default `_activeLapOverlays = const [LapOverlayMetric.pace, LapOverlayMetric.gap]` (initial and in `ingestAndAnalyzeBytes`).
   - Update `_pruneUnavailableOverlays(LapInspectorData? data)` so when a lap has no elevation (indoor), `gap` is pruned cleanly leaving `[pace]`, and when all active overlays are unavailable, falls back to `LapInspectorService.defaultOverlaysFor(data)`.
4. **UI (`lib/ui/tier4_splits/lap_inspector/lap_elevation_overlay_chart.dart`)**:
   - Renders all `9` chips (`lap_inspector_overlay_chip_${metric.name}`).
   - Disabled `gap` chip displays `Tooltip(message: s.lapInspectorOverlayGapNoElev)`.
   - When `LapInspectorService.isUnifiedPaceGapPair(activeOverlays)`:
     - Plots `pace` (solid `2.0 px` `#0EA5E9`) and `gap` (dashed `[5, 3]` `2.0 px` `#38BDF8`) against the **single unified inverted Right Y-Axis** (`computeUnifiedPaceGapStats`).
     - Displays a compact `ValueKey('lap_inspector_unified_pace_axis_hint')` badge (`s.lapInspectorUnifiedPaceAxisHint`) and omits independent secondary range pills on the second chip.
   - When `gap` is the sole active overlay (`activeOverlays == [gap]`), plots solid `2.0 px` `#22D3EE` (per Domain §14.4.1).
   - When one of `{pace, gap}` is paired with another metric (e.g., `GAP + HR`, `Pace + Power`), applies standard dual-axis rendering (Primary owns Right Y-Axis; Secondary uses independent auto-scaled dashed curve + `[min–max unit]` range pill).
   - Updates scrub crosshair dots & active readout strip to format `Pace` and `GAP` independently using the unified axis Y-position when both are active.

---

### 15.7 Localization, Test Strategy, Tri-Fixture Invariance & Golden Visual Evidence (`49`–`54`)

1. **Bilingual Keys (`lib/l10n/app_strings.dart`)**:
   - Add all 12 canonical keys from Domain Guidelines §14.5.2 plus 4 PRD §15.3 keys in both `EN` and `IT`.
   - Remove dead `LapOverlayMetric.paceGap` references across `app_strings.dart`, `lap_elevation_overlay_chart.dart`, and existing Sprint 8–10 tests.
2. **Pure-Dart Unit & Counter-Tests (`test/unit/sprint11_ergonomics_test.dart`)**:
   - `ChartZoomViewport1D` & `ChartZoomViewport2D` focal invariance, clamping, snap-to-reset, pan bounds, 2D aspect.
   - `LapTrackStreamAvailability`, `LapTrackToggleState.defaultFor`, `LapTrackGlobalSeries` (`12.0 m` floor), `gradePercent`.
   - `LapInspectorService` independent `pace`/`gap`, `computeUnifiedPaceGapStats`, `defaultOverlaysFor`, Max-2 FIFO.
3. **4-Viewport Widget & Interaction Tests (`test/widget/sprint11_ergonomics_widget_test.dart`)**:
   - Zero `RenderFlex` overflows across `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`.
   - Scroll-safety counter-test (`US-13`, `US-65`), sticky Tier 4 header sync + non-blocking tooltips (`US-64`), Elevation-first `LapEditorTrack` + indoor fallback (`US-63`), separated `Pace`/`GAP` + FIFO (`US-66`), Charts 6 & 7A exclusion.
4. **Tri-Fixture Diagnostic Invariance (`lib/domain/services/diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart`)**:
   - Add `sprint11Ergonomics` audit block confirming exact Sprint 1–10 invariance (`84/100`, `71/100`, `83/100`).
5. **Sprint 11 Golden Visual Evidence (`docs/04-reviews/screenshots/49`–`54`, `test/goldens/dashboard_screenshots_test.dart`)**.


---

## 16. Sprint 12 (`v1.11 Evolution`) Architecture — Tier 2 Chart 1 Free Individual Track Selection, Max-2 FIFO & Smart Dual-Axis (`US-67` – `US-69`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-67` (Pure-Dart 14-track `ExplorerMetric` catalog, block-clamped rolling smoother, sensor-availability resolver, Max-2 FIFO queue, load/continuity defaults & smart dual/unified Y-axis framing engine), `US-68` (Refactor of `SynchronizedExplorerChart` replacing the 7-preset `ExplorerTrackType` dropdown with 14 individual toggleable chips, strictly NO preset bar, smart Left solid / Right dashed dual Y-axis vs. unified inverted `Pace + GAP` axis, `min/km ↑ faster` cues, `50.0%` symmetry & `0.0%` grade reference guards, `0`-track elevation-only hint, live dynamic scrub readout & updated Reading Guide), `US-69` (Sprint 12 `EN`/`IT` localization, legacy test migration, Pure-Dart unit/counter suite, 4-viewport Docker widget regression suite, tri-fixture invariance audit & Golden PNGs `55`–`58`).

---

### 16.1 Architectural Philosophy & Non-Negotiable Constraints

1. **Zero New `pubspec.yaml` Dependencies**: Strictly `flutter` + `archive`. All 14-track smoothing, availability scanning, FIFO state reduction, axis framing, and dashed polyline rendering use Pure-Dart and standard Flutter primitives.
2. **Strict Layer Purity (`lib/AGENTS.md`)**: `lib/domain/` maintains **zero** `package:flutter/` imports. All track metadata, block-clamped smoothing, sensor availability, FIFO queue transitions, axis bounds, and value formatting live in `lib/domain/models/explorer_metric.dart` and `lib/domain/services/explorer_track_service.dart`. Color mapping (`Color explorerMetricColor(ExplorerMetric)`) lives in the UI layer.
3. **KISS / YAGNI + Strategic Foresight**:
   - *KISS*: Keep Chart 1's active track list (`List<ExplorerMetric> _activeTracks`) local to `_SynchronizedExplorerChartState` (matching Chart 1's local `_viewport` zoom state and avoiding unnecessary `AppController` bloat).
   - *Strategic Foresight*: Precompute a single immutable `ExplorerRenderPlan` whenever `widget.activity`, `_activeTracks`, or `useSmoothed` changes so `_ExplorerChartPainter.paint()` stays strictly $O(N)$ with zero smoothing allocations per hover/scrub frame. Use `!identical(widget.activity.rawActivity, oldWidget.activity.rawActivity)` to distinguish a **new file load** (reset to default `[pace, gap]` / indoor fallback) from **phase filtering or lap editing on the same file** (preserve user-selected tracks, pruning only tracks that lose valid samples).
4. **Bit-for-Bit Sprint 1–11 Invariance**: Zero modifications to `SignalCleaner`, `BiomechanicsEngine`, `ThresholdEvaluator`, `DurabilityEngine`, `RunTypeDetector`, `SplitCalculator`, or `VirtualCoach`. All 3 real fixtures (`24915433799.zip` `84/100`, `25271317917.zip` `71/100`, `25136401457.zip` `83/100`) remain bit-for-bit identical.

---

### 16.2 Pure-Dart Domain Models & Service (`US-67`, 0 Flutter Imports)

#### 16.2.1 `lib/domain/models/explorer_metric.dart`

1. **`enum ExplorerMetric`** (14 values in canonical 3-group domain order: Speed & Terrain → Cardio & Power → Biomechanics & Spring-Mass):
   - `pace`, `gap`, `grade`, `heartRate`, `efGap`, `power`, `reGap`, `cadence`, `stepLength`, `gct`, `flightTime`, `legStiffness`, `verticalOscillation`, `gctBalance`.
   - Pure-Dart metadata getters on `ExplorerMetric`:
     - `bool get isInvertedAxis => this == ExplorerMetric.pace || this == ExplorerMetric.gap;`
     - `bool get requiresElevation => this == ExplorerMetric.gap || this == ExplorerMetric.grade;`
     - `String get unit`: `'min/km'` (`pace`, `gap`), `'%'` (`grade`), `'bpm'` (`heartRate`), `'m/min/bpm'` (`efGap`), `'W'` (`power`), `'kg/N'` (`reGap`), `'spm'` (`cadence`), `'m'` (`stepLength`), `'ms'` (`gct`, `flightTime`), `'kN/m'` (`legStiffness`), `'cm'` (`verticalOscillation`), `'% L'` (`gctBalance`).
     - `double get minAxisSpan`: `30.0` (`pace`, `gap`), `2.0` (`grade`), `10.0` (`heartRate`), `0.15` (`efGap`), `20.0` (`power`), `0.05` (`reGap`), `6.0` (`cadence`), `0.10` (`stepLength`), `15.0` (`gct`, `flightTime`), `1.0` (`legStiffness`, `verticalOscillation`, `gctBalance`).
2. **Immutable Value Models**:
   - `ExplorerTrackAvailability`: `final ExplorerMetric metric; final bool isAvailable; final bool missingElevation; final int validSampleCount;`
   - `ExplorerAxisBounds`: `final double min; final double max; final double range; final bool isInverted; final bool showSymmetryRef50; final bool showZeroRef;`
   - `ExplorerResolvedSeries`: `final ExplorerMetric metric; final List<double?> values; final ExplorerAxisBounds bounds;`
   - `ExplorerElevationBackdropBounds`: `final bool hasValidElevation; final double minM; final double maxM; final double spanM;`
   - `ExplorerRenderPlan`:
     - `final List<ExplorerMetric> activeTracks;` (`0..2`)
     - `final bool isUnifiedPaceGap;`
     - `final ExplorerResolvedSeries? leftSeries;`
     - `final ExplorerResolvedSeries? rightSeries;`
     - `final ExplorerAxisBounds? leftAxisBounds;` (unified union bounds when `isUnifiedPaceGap == true`)
     - `final ExplorerAxisBounds? rightAxisBounds;` (`null` when `activeTracks.length <= 1` or `isUnifiedPaceGap == true`)
     - `final ExplorerElevationBackdropBounds elevationBounds;`

#### 16.2.2 `lib/domain/services/explorer_track_service.dart`

Stateless pure-Dart service (`const ExplorerTrackService()` or static helpers):

1. **Elevation Validity (`hasValidElevationStream(AnalyzedActivity activity)`)**:
   - Mirrors Sprint 11's `LapTrackStreamAvailability` rule: inspects `activity.rawActivity.records` when non-empty (`>= 2` finite non-null `altitudeM` samples), falling back to `activity.detectedHardware.streams.hasAltitude` / finite non-zero `activeSamples` variance in synthetic tests so indoor runs with zero-filled `altitudeM = 0.0` truthfully return `false`.
2. **Raw Extraction & Block-Clamped Rolling Smoothing (`resolveSeriesValues`)**:
   - **Active Speed & Domain Clamping (§15.1)**:
     - `pace`: active $v \ge 1.80\text{ m/s}$, finite `> 0`, clamped `[150.0, 600.0] s/km`.
     - `gap`: requires `hasValidElevation`, active $v \ge 1.80\text{ m/s}$, finite `> 0`, clamped `[150.0, 600.0] s/km`.
     - `grade`: requires `hasValidElevation`, Stage 3 `gradePercent` clamped `[-25.0, +25.0]%` (direct in both Raw and Smoothed modes — zero double-smoothing).
     - `stepLength`: `s.stepLengthM` (`stepLengthMm / 1000.0`); `verticalOscillation`: `s.verticalOscillationCm` (`verticalOscillationMm / 10.0`).
   - **Smoothed Mode (`useSmoothed == true`)**:
     - Reuses existing block-clamped pre-smoothed `SamplePoint` fields where available (`smoothedPaceSecPerKm`, `smoothedHeartRateBpm`, `smoothedEfGap`, `smoothedPowerWatts`, `smoothedCadenceSpm`, `smoothedStanceTimeMs`, `smoothedLegStiffnessKNm`, `smoothedVerticalOscillationMm / 10.0`, falling back to raw if null).
     - For `gap`, `reGap`, `stepLength`, `flightTime`, and `gctBalance`, applies a **15 s centered block-clamped rolling mean** (`halfWindowSec = 7.5` over `s.elapsedSec`, strictly bounded inside identical `s.segmentId` contiguous blocks so there is **zero smoothing across excluded-lap discontinuity gaps** per §10.4.2).
3. **Sensor-Availability Map (`resolveAvailability(AnalyzedActivity activity)`)**:
   - Evaluates all 14 `ExplorerMetric` values over `activity.activeSamples`; `isAvailable = validSampleCount >= 2` (and `hasValidElevation` for `gap` and `grade`, setting `missingElevation = true` when unavailable due to missing altitude).
4. **Max-2 FIFO Queue, Defaults & Continuity (§15.2)**:
   - `defaultTracksFor(availability)`: `[pace, gap]` if both available → `[pace]` if `pace` available → `[heartRate]` if `heartRate` available → `[firstAvailable]` → `const []`.
   - `reconcileSelection(current, availability, {bool fallbackIfEmpty = false})`: keeps still-available tracks in order; falls back to `defaultTracksFor(availability)` only if `current` was non-empty and all selected tracks became unavailable (or `fallbackIfEmpty == true`), preserving an intentional `0`-track empty selection cleanly.
   - `toggleTrackFifo(current, tapped, availability)`: ignores unavailable chips; removes `tapped` if already active (`2 → 1` or `1 → 0`); appends if `current.length < 2`; otherwise evicts `current[0]` and returns `[current[1], tapped]`.
5. **Smart Dual-Axis & Unified `{pace, gap}` Framing (`buildRenderPlan`)**:
   - `isUnifiedPaceGapPair(activeTracks)`: `true` iff `activeTracks.length == 2` and contains both `pace` and `gap` (in either `[pace, gap]` or `[gap, pace]` order).
   - `computeAxisBounds(metric, values)`:
     - Computes global `[minVal, maxVal]` over all finite non-null samples (zoom-invariant per §14.3.2).
     - Enforces `metric.minAxisSpan` centered on midpoint (clamping `min >= 0.0` for non-`grade` metrics).
     - For `gctBalance`: clamps `min <= 49.5` and `max >= 50.5`, sets `showSymmetryRef50 = true`.
     - For `grade`: sets `showZeroRef = (min < 0.0 && max > 0.0)`.
   - `computeUnifiedPaceGapBounds(paceValues, gapValues)`: computes union `[min(p_pace, p_gap), max(p_pace, p_gap)]` with `minSpan >= 30.0 s/km` and `isInverted = true`.
   - `computeElevationBounds(activeSamples, hasValidElevation)`: enforces `12.0 m` minimum span floor (`deltaPlot = math.max(12.0, 1.30 * (maxAlt - minAlt))`) per §14.1.2 & §15.3.
   - When `isUnifiedPaceGap == true`: assigns `pace` to `leftSeries` (solid `#0EA5E9`) and `gap` to `rightSeries` (dashed `#38BDF8`) both referencing the single `leftAxisBounds = unifiedBounds`, and sets `rightAxisBounds = null` so the Right Y-Axis is suppressed.
6. **Value & Tick Formatters**:
   - `formatValue(ExplorerMetric metric, double? value)` and `formatAxisTick(ExplorerMetric metric, double value)` for consistent scrub readout and Y-axis formatting (`m:ss` for `pace`/`gap`, signed `+2.4%` for `grade`, `156 bpm`, `1.28 m/min/bpm`, `285 W`, `0.92 kg/N`, `174 spm`, `1.14 m`, `248 ms`, `95 ms`, `11.40 kN/m`, `8.6 cm`, `50.2% L`, or `—`).

---

### 16.3 Tier 2 Chart 1 UI Refactor Plan (`lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`, `US-68`)

1. **Retirement of Legacy 7-Preset Model**:
   - Remove `ExplorerTrackType`, `ExplorerTrackTypeExtension`, the legacy `DropdownButton<ExplorerTrackType>`, and old `computeExplorerPrimaryAxisBounds` / `formatExplorerPrimaryAxisLabels` helpers.
   - Strictly **NO** preset bar, preset dropdown, or quick-pair shortcut strip anywhere in Chart 1.
2. **Accent Color Palette (`explorerMetricColor(ExplorerMetric)`)**:
   - `pace`: `#0EA5E9` (Primary Cyan), `gap`: `#38BDF8` (Sky; `#22D3EE` when sole active track), `grade`: `#A3E635` (Lime-400, high contrast over slate elevation backdrop), `heartRate`: `#EF4444` (Action Red), `efGap`: `#F472B6` (Pink-400), `power`: `#F59E0B` (Monitor Amber), `reGap`: `#FB923C` (Orange-400), `cadence`: `#6366F1` (Accent Indigo), `stepLength`: `#818CF8` (Indigo-400), `gct`: `#8B5CF6` (Accent Purple), `flightTime`: `#C084FC` (Purple-400), `legStiffness`: `#10B981` (Optimal Green), `verticalOscillation`: `#34D399` (Emerald-400), `gctBalance`: `#2DD4BF` (Teal-400).
3. **Header & 14-Chip Selector Layout**:
   - **`SectionCard.trailing`**: Retains X-Axis toggle (`Distance`/`Time`), Smoothing toggle (`Smoothed`/`Raw`), and `ChartZoomToolbar(keyPrefix: 'chart1', ...)`.
   - **14-Chip Wrap (`ValueKey('chart1_track_chips_wrap')`)**: Renders all 14 `ExplorerMetric.values` chips (`ValueKey('chart1_track_chip_${metric.name}')`) plus the compact `Max 2 tracks` / `Max 2 tracce` badge (`ValueKey('chart1_max_two_hint')`).
     - Active Left / Track 1 chip displays a solid stroke swatch; active Right / Track 2 chip displays a dashed stroke swatch; inactive available chips display a subtle colored dot; unavailable chips render at `0.38` opacity with `Tooltip` (`s.explorerRequiresElevationTooltip` vs. `s.explorerSensorUnavailable`) and null `onTap`.
   - **Unified-Axis Pill (`ValueKey('chart1_unified_pace_gap_pill')`)**: Shown cleanly below/beside the chips whenever `renderPlan.isUnifiedPaceGap == true` (`s.explorerUnifiedPaceGapHint`).
4. **Fixed-Height Dynamic Scrub Readout (`ValueKey('chart1_scrub_readout')`)**:
   - Displays `Lap {k} ({PhaseLabel})` • Analyzed Coordinate (`{km} km` or `{MM:SS}`) • `Raw {RawKm} km` (when leading laps excluded, `ValueKey('chart1_crosshair_coord')`) • Altitude (`{z_m} m` if `hasValidElevation`).
   - Appends each active track's localized label and formatted value in its exact accent color (or Altitude + Smoothed Grade `{+g.g%}` when `activeTracks.isEmpty`).
5. **Canvas & `_ExplorerChartPainter` Upgrades**:
   - **Elevation Backdrop**: Passive shaded `#64748B` (`0.20` fill) + `#94A3B8` (`1.0 px` ridge) framed by `renderPlan.elevationBounds` (`12.0 m` floor) with hard `segmentId` breaks.
   - **`0`-Track Empty State**: Renders pure Elevation backdrop + lap dividers + centered non-intrusive pill (`ValueKey('chart1_empty_tracks_hint')`, `s.explorerEmptyTracksHint`).
   - **Traces & Dashed Path Rendering**:
     - Left trace (`leftSeries`): solid `2.0 px` stroke with hard `moveTo` breaks on `segmentId` changes or `null` gaps.
     - Right trace (`rightSeries`): dashed `[5.0, 3.0]` `1.8 px` stroke (`2.0 px` `#38BDF8` for `GAP` in unified mode) via pure-Flutter segment dashing helper (zero `path_drawing` package).
   - **Reference Guardrails**:
     - **`50.0%` Symmetry Line (`gctBalance`)**: Horizontal dashed line in `gctBalance`'s accent color (`0.55` opacity) + `50.0%` label anchored to `gctBalance`'s Y-axis side (`Left` or `Right`).
     - **`0.0%` Flat-Terrain Line (`grade`)**: Whenever `bounds.showZeroRef == true`, subtle horizontal dashed line in `grade`'s accent color (`0.40` opacity) + `0%` tick anchored to `grade`'s Y-axis side.
   - **Color-Coded Left & Right Y-Axes & Direction Cues**:
     - Left Y-Axis: top/bottom ticks + unit header (showing `s.explorerInvertedPaceCue` or compact `s.explorerInvertedPaceCueCompact` on `< 600 px` whenever `leftAxisBounds.isInverted`) in Left track's accent color.
     - Right Y-Axis (rendered only when `rightAxisBounds != null`, suppressed for `0`/`1` tracks and unified `{pace, gap}`): top/bottom ticks + unit header (with inverted cue if `rightAxisBounds.isInverted`) in Right track's accent color.
   - **Preserved Controls**: X-axis Distance/Time, Raw/Smoothed, `1.0×`–`10.0×` `Ctrl`/`Cmd` + wheel zoom & clamped pan with Global Y-Axis Framing, `ChartZoomViewportBar`, touch scrub, and `║` discontinuity dividers remain 100% intact.

---

### 16.4 Bilingual Copy & Reading Guide Updates (`US-68`, `US-69`)

1. **`lib/l10n/app_strings.dart`**:
   - Add all 19 Sprint 12 localization getters matching PRD §16.4 (`explorerMaxTwoHint`, `explorerEmptyTracksHint`, `explorerUnifiedPaceGapHint`, `explorerInvertedPaceCue`, `explorerInvertedPaceCueCompact`, all 14 `explorerTrack*` labels, `explorerSensorUnavailable`, `explorerRequiresElevationTooltip`) plus `String explorerTrackLabel(ExplorerMetric metric)` switch helper.
2. **`lib/domain/services/chart_reading_guide_builder.dart`**:
   - Update `'chart1_explorer'` / `'chart1_timeseries'` `howToReadIt` / `whatItShows` copy in `EN` and `IT` to incorporate Domain Guidelines §15.4.2 verbatim (free 1–2 track Max-2 FIFO selection, Left solid vs. Right dashed axes, automatic unified inverted `Pace + GAP` scale, classic cross-domain pairings, and reading trend divergence rather than visual crossings on unrelated units).

---

### 16.5 Testing, Legacy Migration, Tri-Fixture Invariance & Golden Visual Evidence (`55`–`58`)

1. **Legacy Test Migration**:
   - Update any existing tests referencing removed `ExplorerTrackType`, `computeExplorerPrimaryAxisBounds`, or `formatExplorerPrimaryAxisLabels` (e.g., `test/unit/mobile_chart_axis_test.dart`, `test/widget/mobile_responsive_widget_test.dart`, `test/widget/hardware_and_tcx_widget_test.dart`, `test/widget/sprint11_ergonomics_widget_test.dart`, `test/goldens/dashboard_screenshots_test.dart`) to target `ExplorerMetric`, `ExplorerTrackService`, and `chart1_track_chip_*`.
2. **Pure-Dart Unit & Counter-Tests (`test/unit/sprint12_explorer_tracks_test.dart`)**:
   - All 14 `ExplorerMetric` raw & block-clamped smoothed resolvers (verifying zero smoothing across `segmentId` discontinuity breaks).
   - Sensor-availability matrix across `24915433799.zip` (all 14 available), `25136401457.zip` TCX (RD & Power tracks cleanly unavailable), and synthetic indoor activity (`gap` & `grade` unavailable with `missingElevation == true`, defaulting to `[pace]`).
   - Max-2 FIFO queue (`[A, B]` + tap `C` → `[B, C]`; tap `B` → `[C]`; tap `C` → `[]` zero-track state; tapping unavailable chip is a no-op).
   - Phase-filter continuity pruning (`reconcileSelection` retains valid user tracks and prunes lost tracks).
   - Smart dual-axis & unified `{pace, gap}` union bounds in both `[pace, gap]` and `[gap, pace]` order (`minSpan >= 30.0`, `rightAxisBounds == null`), `gctBalance` `[49.5, 50.5]` clamping (`showSymmetryRef50 == true`), `grade` `showZeroRef` (climbing-only `false` vs. straddling zero `true`), and `12.0 m` elevation backdrop floor.
3. **4-Viewport Widget & Interaction Tests (`test/widget/sprint12_explorer_tracks_widget_test.dart`)**:
   - Zero `RenderFlex` overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in both `EN` and `IT`.
   - Asserts all 14 `chart1_track_chip_*` chips + `chart1_max_two_hint` present and **zero** legacy `DropdownButton<ExplorerTrackType>` / preset bars.
   - Verifies default `[pace, gap]` unified pill (`chart1_unified_pace_gap_pill`), cross-domain `GAP + HR` dual-axis switching via FIFO, `0`-track empty elevation hint (`chart1_empty_tracks_hint`), TCX disabled RD chips, updated Reading Guide copy, and full compatibility with Distance/Time, Raw/Smoothed, `Ctrl`/`Cmd` + wheel zoom, and `║` discontinuity breaks.
4. **Tri-Fixture Diagnostic Invariance (`lib/domain/services/diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart`)**:
   - Add `sprint12ExplorerTracks` audit block confirming exact Sprint 1–11 tri-fixture invariance (`84/100`, `71/100`, `83/100`) and reporting 14-track availability counts per fixture.
5. **Sprint 12 Golden Visual Evidence (`docs/04-reviews/screenshots/55`–`58`, `test/goldens/dashboard_screenshots_test.dart`)**:
   - `55-sprint12-chart1-default-pace-gap-unified-axis.png` (`1440×900`)
   - `56-sprint12-chart1-cross-domain-dual-axis-and-guards.png` (`1440×900`)
   - `57-sprint12-chart1-italian-and-tcx-sensor-guards.png` (`1440×900`)
   - `58-sprint12-chart1-mobile-portrait-free-tracks.png` (`390×844`)


---

## 17. Sprint 13 (`v1.12 Evolution`) Architecture — Per-Lap Run Type Evaluation, Smart Multi-Intensity Auto-Activation & Hybrid Tier 1–4 Calibration (`US-70` – `US-74`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-70` (Pure-Dart `RunTypeMode`, 5-zone `detectLapRunType` / `detectPerLapRunTypes`, smart multi-intensity auto-activation `detectRecommendedRunTypeMode`, `EditableLap.manualRunType` split/merge reset semantics, and 2-pass sample-level `ORI`/`referenceCadenceSpm` binding), `US-71` (Extended `SplitSummary` active aggregates, active-time-weighted Tier 1 Pillars 1–2, Work-Bout `BFDI` Isolation Guard, continuous per-metric compliance KPI status badges, `"Per-Lap Target"` KPI tooltips, and per-lap Virtual Coach rules), `US-72` (`TopControlBar` 7-option Cyan/Green/Amber dropdown, non-destructive `AppController` mode state, `ActivityLapSummaryBar` intensity mix pill, `LapEditorDraftController` with `RunnerProfile` injection + live memoized auto-detection + auto-switch to `perLap` on `Apply`, `LapActionBottomSheet` always-visible per-lap dropdown + `◀ Prev / Next ▶` stepper, `LapEditorTrack` `_TopLapRibbonPainter` `L2 • CV` labels, and `LapPhaseMapEditorModal` `Reset Lap Types (Auto)` button), `US-73` (Tier 4 conditional `TYPE`/`TIPO` column with sticky-header lock-step sync, `Auto 1 km` max-overlap mapping, per-lap `SplitTooltipBuilder` & `ChartReadingGuideBuilder`, per-lap `LapInspectorService` / `LapInspectorHeader` / `LapGpsMapView` fix, and Tier 2 Chart 1 scrub readout coherence), `US-74` (Sprint 13 `EN`/`IT` localization, expanded tri-fixture + `All Laps (10/10)` diagnostic report, Pure-Dart unit/counter suite, 4-viewport Docker widget regression suite & Golden PNGs `59`–`63`).

---

### 17.1 Architectural Philosophy & Non-Negotiable Constraints

1. **Zero New `pubspec.yaml` Dependencies**: Strictly `flutter` + `archive`. All per-lap classification, multi-intensity mode detection, active-time-weighted compliance scoring, max-overlap split mapping, and UI components use Pure-Dart and standard Flutter widgets.
2. **Strict Layer Purity (`lib/AGENTS.md`)**: `lib/domain/` maintains **zero** `package:flutter/` imports. All new models, detection trees, compliance scorers, overlap mappers, and tooltip/guide builders reside in `lib/domain/`.
3. **KISS / YAGNI + Strategic Foresight**:
   - *KISS*: Keep `SessionRunType` strictly the **6 physiological intensity zones** (`recovery`..`intervalSpeed`) with total exhaustive `coefficients` switches—**never** add a 7th `perLap` value to `SessionRunType`. Model scope separately via `enum RunTypeMode { singleSession, perLap }`.
   - *Strategic Foresight*:
     - Keep `EditableLap` **profile-independent** (`SessionRunType? manualRunType` only; never cache derived auto-detection on `EditableLap`) so switching `RunnerProfile` recomputes all `Auto` lap types cleanly while preserving explicit overrides.
     - Precompute `kpiStatusZones` inside `ActivityAnalyzer` (pure Dart, once per analysis revision) so `KpiCardsGrid` remains a thin, allocation-free stateless view.
     - Share a single `precomputedOwners` array inside `LapEditorDraftController._recomputeMemoized()` across `computePhaseSummaries` and `detectPerLapRunTypes` to keep draft recomputes `< 0.5 ms` and total `ActivityAnalyzer.analyzePrepared` latency strictly `< 15 ms`.
4. **Bit-for-Bit Sprint 1–12 Default Tri-Fixture Invariance**:
   - In `RunTypeMode.singleSession`, every downstream calculation executes the exact Sprint 1–12 pipeline with zero numeric delta:
     - `24915433799.zip` (`29/29`): `singleSession (Auto: LL)` → **`84 / 100`** (`81/85/84/86`).
     - `25271317917.zip` (Default `Active`-Only `L2, L4, L6, L8`): `singleSession (Auto: CV)` → **`71 / 100`** (`67/73/62/81`).
     - `25136401457.zip` (TCX `27/27`): `singleSession (Auto: RM)` → **`83 / 100`** (`N/A, 81, N/A, 85`).

---

### 17.2 Pure-Dart Domain Models (`lib/domain/models/`, 0 Flutter Imports)

#### 17.2.1 `lib/domain/models/session_run_type.dart`
- Retain all 6 `SessionRunType` enum values unchanged.
- Add `enum RunTypeMode { singleSession, perLap }`.
- Add deterministic intensity ordering getter on `SessionRunType` (used for §16.5.1 max-overlap tie-breaking and canonical tooltip code ordering):
  - `int get intensityOrder` → `recovery: 0, easyAerobic: 1, longRun: 2, marathonSteady: 3, tempoThreshold: 4, intervalSpeed: 5`.

#### 17.2.2 `lib/domain/models/editable_lap.dart`
- Add `final SessionRunType? manualRunType;` (default `null` = `Auto`).
- Upgrade `copyWith`:
  ```dart
  EditableLap copyWith({
    int? lapIndex,
    double? startDistanceM,
    double? endDistanceM,
    LapPhase? phase,
    bool? isPhaseManuallyEdited,
    SessionRunType? manualRunType,
    bool clearManualRunType = false,
  })
  ```
  resolving `manualRunType: clearManualRunType ? null : (manualRunType ?? this.manualRunType)` so choosing the Green `Auto` item in `LapActionBottomSheet` or splitting/merging can explicitly clear overrides back to `null`.
- Include `manualRunType` in `operator ==` and `hashCode` so `LapEditorDraftController.isDirty` (`!listEquals(_draftLaps, _initialLaps)`) automatically detects per-lap run-type edits.

#### 17.2.3 `lib/domain/models/split_summary.dart`
- Add exact per-lap active aggregates required by §16.1.2 and §16.4.1–16.4.3 (all defaulted/nullable for 100% backward compatibility):
  - `final double activeRunningSec;` (default `0.0`)
  - `final int activeSampleCount;` (default `0`)
  - `final double? avgVerticalStiffnessKNm;`
  - `final double? avgMassNormalizedLegStiffness;`
  - `final double? avgMassNormalizedVerticalStiffness;`
  - `final double? avgPeakForceBw;`
  - `final double? avgStanceElasticFractionPercent;`
  - `final double? avgSpecificMechanicalCostJPerKgPerM;`
- Add per-lap run-type metadata:
  - `final SessionRunType? autoDetectedRunType;`
  - `final SessionRunType? effectiveRunType;`
  - `final bool isRunTypeManualOverride;` (default `false`)
- Add convenience getter matching §16.4.1 running-lap set $\mathcal{R}$:
  - `bool get isRunningActiveLap => activeSampleCount > 0 && activeRunningSec > 0.0 && avgSpeedMs >= 1.80;`
- Add `SplitSummary copyWithRunType({SessionRunType? autoDetectedRunType, SessionRunType? effectiveRunType, bool? isRunTypeManualOverride})` helper for clean immutable annotation in `SplitCalculator`.

#### 17.2.4 `lib/domain/models/analyzed_activity.dart`
- Add fields (all optional with backward-compatible defaults):
  - `final RunTypeMode runTypeMode;` (default `RunTypeMode.singleSession`)
  - `final RunTypeMode recommendedRunTypeMode;` (default `RunTypeMode.singleSession`)
  - `final bool isRunTypeModeManualOverride;` (default `false`)
  - `final Map<int, SessionRunType> autoDetectedLapRunTypes;` (default `const {}`, keyed by `lapIndex` across all `editableLaps`)
  - `final Map<String, MetricStatusZone> kpiStatusZones;` (default `const {}`, canonical KPI keys defined in §17.3.4)
  - `final bool isWorkBoutBfdi;` (default `false`)
- Add computed getters:
  - `bool get isPerLapMode => runTypeMode == RunTypeMode.perLap;`
  - `List<SessionRunType> get distinctActiveLapRunTypes`: sorted unique `effectiveRunType` values across running included laps (`isRunningActiveLap`), falling back to all `includedLapSummaries`, ordered by `intensityOrder`.
  - `Map<SessionRunType, int> get includedLapRunTypeCounts`: counts of each `effectiveRunType` across `includedLapSummaries`, sorted by descending count then descending `intensityOrder` (drives `ActivityLapSummaryBar`'s `Per-Lap: 4×CV • 4×CR • 2×CL` pill and `TopControlBar`'s tooltip).

#### 17.2.5 `lib/domain/models/lap_inspector_data.dart`
- Add fields to `LapInspectorData` (backward-compatible defaults):
  - `final RunTypeMode runTypeMode;` (default `RunTypeMode.singleSession`)
  - `final SessionRunType? autoDetectedRunType;`
  - `final bool isRunTypeManualOverride;` (default `false`)
- `paceTargetBracket.runType` carries the authoritative `effectiveRunType` for the inspected lap so `LapInspectorHeader` and `LapGpsMapView` consume one single source of truth.

---

### 17.3 Pure-Dart Domain Services (`lib/domain/services/`, 0 Flutter Imports)

#### 17.3.1 Per-Lap Detection & Smart Auto-Activation (`lib/domain/services/run_type_detector.dart`, `US-70`)
Add three deterministic methods alongside existing `detectDefaultRunType`:

1. **`SessionRunType detectLapRunType({required SplitSummary lap, SplitSummary? previousLap, SplitSummary? nextLap, required RunnerProfile profile})`** (§16.1.1–16.1.3):
   - Output domain is strictly `{recovery, easyAerobic, marathonSteady, tempoThreshold, intervalSpeed}` — **never** returns `SessionRunType.longRun`.
   - `vLt = profile.thresholdSpeedMs > 0.1 ? profile.thresholdSpeedMs : (1000.0 / 275.0)`; `lthr = profile.lthr > 0 ? profile.lthr.toDouble() : 165.0`.
   - `vGap = lap.avgGapSpeedMs > 0.1 ? lap.avgGapSpeedMs : lap.avgSpeedMs`; `ifGap = vGap / vLt`.
   - **Standing / Walk-Rest Guard**: if `lap.activeSampleCount == 0 || lap.avgSpeedMs < 1.80 || ifGap < 0.60`, immediately return `SessionRunType.recovery`.
   - **`isHrSteadyEligible` 4-Condition Gate**:
     1. `lap.avgHeartRateBpm != null`
     2. `lap.durationSec >= 180.0`
     3. `lap.lapPhase` not in `{LapPhase.warmup, LapPhase.rest, LapPhase.recovery, LapPhase.cooldown}`
     4. `previousLap == null || (ifPrev - ifGap) < 0.12` (where `ifPrev` uses `previousLap.avgGapSpeedMs > 0.1 ? previousLap.avgGapSpeedMs : previousLap.avgSpeedMs` divided by `vLt`).
   - **`hasAdjacentSlowerRestLap`**: `true` if `previousLap` or `nextLap` has `lapPhase ∈ {rest, recovery}` OR `(ifGap - ifAdj) >= 0.15`.
   - **Ordered Decision Tree**:
     1. `intervalSpeed`: `ifGap >= 1.04` OR `(ifGap >= 1.01 && lap.distanceM <= 1200.0 && lap.durationSec <= 300.0 && (lap.lapPhase == LapPhase.active || hasAdjacentSlowerRestLap))`.
     2. `tempoThreshold`: `ifGap >= 0.96` OR `(isHrSteadyEligible && ifGap >= 0.93 && rHr >= 0.95)`.
     3. `marathonSteady`: `ifGap >= 0.88` OR `(isHrSteadyEligible && ifGap >= 0.85 && rHr >= 0.87 && rHr < 0.95)`.
     4. `recovery`: if `lap.lapPhase == LapPhase.rest || lap.lapPhase == LapPhase.recovery` → `ifGap < 0.80`; else → `ifGap < 0.78 && (!isHrSteadyEligible || rHr < 0.80)`.
     5. Fallback: `easyAerobic`.

2. **`Map<int, LapQuickDetection> detectPerLapRunTypes({required List<EditableLap> editableLaps, required List<CleanedRecordData> fullCleaned, required RunnerProfile profile, List<int>? precomputedOwners})`**:
   - Small immutable value class `LapQuickDetection`: `final int lapIndex; final SessionRunType autoDetectedRunType; final double avgGapPaceSecPerKm; final double? avgHeartRateBpm; final int activeSampleCount;`.
   - Single O(N) pass over `fullCleaned` using `owners = precomputedOwners ?? const ActivityPhaseFilterService().assignRecordsToLaps(editableLaps, fullCleaned)`: aggregates per-lap moving speed, Minetti `BiomechanicsEngine.computeGapSpeed`, `durationSec`, `activeRunningSec`, `activeSampleCount`, and mean `heartRateBpm` into lightweight `SplitSummary` stubs across ALL `editableLaps` (preserving full-activity neighbor context `(prev, next)` even when adjacent laps are excluded in the filter), then classifies each via `detectLapRunType`.
   - Shared identically by `ActivityAnalyzer.analyzePrepared` and `LapEditorDraftController._recomputeMemoized()`.

3. **`RunTypeMode detectRecommendedRunTypeMode({required SessionRunType autoDetectedSessionRunType, required List<SplitSummary> includedLaps, required RunnerProfile profile})`** (§16.2.1):
   - **Minimum Lap Guard**: if `includedLaps.length < 2` → `RunTypeMode.singleSession`.
   - **Long Run Protection Guard**: if `autoDetectedSessionRunType == SessionRunType.longRun` → `RunTypeMode.singleSession`.
   - **Condition A (Mixed Structural Phases)**: `hasActive && hasNonActive` where `hasActive = includedLaps.any((l) => l.lapPhase == LapPhase.active)` and `hasNonActive = includedLaps.any((l) => l.lapPhase == LapPhase.warmup || l.lapPhase == LapPhase.rest || l.lapPhase == LapPhase.recovery || l.lapPhase == LapPhase.cooldown)`.
   - **Condition B (Qualifying Multi-Intensity Heterogeneity)**:
     - Filter positive-distance laps (`l.distanceM > 0`), `totalDist = sum(distanceM)`.
     - Accumulate `distByType[t]` grouped by each lap's **auto-detected** `autoDetectedRunType` (computed via `detectLapRunType` if null).
     - `fSecondary = 1.0 - max(distByType.values) / totalDist`.
     - Qualifying domains $\mathcal{Q} = \{t \mid distByType[t] / totalDist \ge 0.15\}$.
     - For each $t \in \mathcal{Q}$, compute distance-weighted mean $\overline{\text{IF}}_{\text{GAP},t}$ across running laps in $t$ satisfying `avgSpeedMs >= 1.80 && durationSec >= 15.0` (if a qualifying domain has only shorter/standing laps, compute its distance-weighted mean over all positive-distance laps in $t$ so standing recovery domains still contribute accurate `IF_GAP`).
     - `deltaIfQualifying = maxMeanIf - minMeanIf`.
     - Trigger Condition B iff `Q.length >= 2 && fSecondary >= 0.20 && deltaIfQualifying >= 0.14`.
   - Return `(condA || condB) ? RunTypeMode.perLap : RunTypeMode.singleSession`.

#### 17.3.2 Lap Editor Mutation & Override Semantics (`lib/domain/services/lap_editor_service.dart`, `US-70`)
- **`addMarkerAt`** (Split): explicitly pass `clearManualRunType: true` on **both** newly formed child laps (§16.1.4).
- **`removeMarkerAt`** (Merge): `mergedManualRunType = (left.manualRunType == right.manualRunType) ? left.manualRunType : null;` (§16.1.4).
- **`moveMarkerTo`, `setLapDistanceM`, `setLapDurationSec`, `setLapPhase`**: preserve `manualRunType` via `copyWith`.
- **`fromFitLaps`, `fromAuto1Km`**: construct fresh laps with `manualRunType: null`.
- **`applyHeuristicPhaseLaps`**: newly synthesized leading Warm-Up & trailing Cool-Down laps get `manualRunType: null`; untouched interior core laps copy `lap.manualRunType`.
- Add pure mutators:
  - `List<EditableLap> setLapRunType(List<EditableLap> laps, int lapIndex, SessionRunType? manualRunType)`
  - `List<EditableLap> clearAllManualRunTypes(List<EditableLap> laps)`

#### 17.3.3 Extended `SplitCalculator` & `Auto 1 km` Overlap Mapping (`lib/domain/services/split_calculator.dart`, `US-71`, `US-73`)
- In `_aggregateChunk`:
  - Compute `activeSampleCount = chunk.length` and discontinuity-safe `activeRunningSec` (summing `(chunk[i].rawElapsedSec - chunk[i - 1].rawElapsedSec).clamp(0.0, 5.0)` inside identical `segmentId`, `1.0` for first sample in segment).
  - Compute and store `avgVerticalStiffnessKNm`, `avgMassNormalizedLegStiffness`, `avgMassNormalizedVerticalStiffness`, `avgPeakForceBw`, `avgStanceElasticFractionPercent`, and `avgSpecificMechanicalCostJPerKgPerM`.
- In `_buildNonActiveLapSummary`: emit `activeSampleCount: 0, activeRunningSec: 0.0`.
- Add **`List<SplitSummary> mapAutoKmSplitsToPerLapRunTypes({required List<SplitSummary> autoKmSplits, required List<SplitSummary> includedLapSummaries, required RunnerProfile profile, RunTypeDetector detector = const RunTypeDetector()})`** (§16.5.1):
  - For each 1 km split $s$, accumulate overlap $\ell_k = \max(0.0, \min(s.\text{filteredEndDistanceM}, l.\text{filteredEndDistanceM}) - \max(s.\text{filteredStartDistanceM}, l.\text{filteredStartDistanceM}))$ by `l.effectiveRunType` across `includedLapSummaries`.
  - Assign the `SessionRunType` with maximum total overlap distance (tie-break: higher `intensityOrder`; fallback when total overlap $\le 0$: `detector.detectLapRunType(lap: s, profile: profile)`), setting `isRunTypeManualOverride` to `true` if any contributing max-overlap lap in that winning type was manually overridden.

#### 17.3.4 Hybrid Tier 1 Scoring & Continuous KPI Compliance (`lib/domain/services/threshold_evaluator.dart`, `US-71`)
- Add continuous `[20.0, 100.0]` per-metric scoring helper `double? scoreMetricValueForLap(...)` reusing `_scoreSubMetric(...)` against each metric's exact `DynamicTargetBand` (for `pace`, `gap`, `hr`, `power`, `reGap`, `cMech`, `cadence`, `stepLength`, `gct`, `flightTime`, `dutyFactor`, `vr`, `kLeg`, `kVert`, `peakForceBw`, `sef`).
- Add **`HealthPillarScores computeHybridPerLapHealthScores(...)`** (§16.4.1–16.4.2):
  - Filter running laps $\mathcal{R} = \text{includedLapSummaries.where((l) => l.isRunningActiveLap)}$. If $\mathcal{R}$ is empty, delegate to `computeHealthScores(..., runType: fallbackRunType)`.
  - For each $k \in \mathcal{R}$ with weight $t_k = l.\text{activeRunningSec}$:
    - Compute Pillar 1 (`Spring`: `0.40 k_leg + 0.25 k_vert + 0.20 t_c + 0.15 t_f`) and Pillar 2 (`Economy`: `0.25 VR + 0.25 ORI + 0.20 SPM + 0.15 DF + 0.15 RE_GAP`) continuous scores against `(profile, l.effectiveRunType!, l.avgSpeedMs)`.
  - Compute active-time-weighted Pillar 1 & Pillar 2 means (`round().clamp(20, 100)`) and derive `PillarTelemetryScope` (`full`, `partialCadenceOnly`, `partialGeneric`, `unavailable`) identically from available metric fractions across $\mathcal{R}$.
  - Keep Pillar 3 (`Bilateral Symmetry`) session-level (intensity-invariant) and Pillar 4 (`Durability`: `BFDI` + `Pa:Hr` + `Pw:Hr`) evaluated against `autoDetectedSessionRunType`.
  - Compute Overall Score via exact §12.4.1 available-weight renormalization over `[0.28, 0.27, 0.20, 0.25]`.
- Add **`Map<String, MetricStatusZone> computePerLapKpiStatusZones({required List<SplitSummary> includedLapSummaries, required RunnerProfile profile, required bool isStrydPower})`** (§16.4.3):
  - Computes active-time-weighted compliance $\bar{s}_M \in [20, 100]$ across $k \in \mathcal{R}$ for canonical KPI keys: `'legStiffness'`, `'verticalStiffness'`, `'peakForce'`, `'sef'`, `'cadence'`, `'gct'`, `'flightTime'`, `'dutyFactor'`, `'stepLength'`, `'verticalRatio'`, `'runningEffectiveness'`, `'specificMechanicalCost'`, `'pace'`, `'gap'`, `'heartRate'`, `'power'`.
  - Maps $\bar{s}_M \ge 80.0 \to \texttt{optimal}$, $55.0 \le \bar{s}_M < 80.0 \to \texttt{monitor}$, $< 55.0 \to \texttt{actionNeeded}$.

#### 17.3.5 `ActivityAnalyzer` 2-Pass Pipeline & Work-Bout `BFDI` Guard (`lib/domain/services/activity_analyzer.dart`, `US-70`, `US-71`)
- Expose `RunTypeDetector get runTypeDetector => _runTypeDetector;`.
- Extend `analyze` & `analyzePrepared` with optional `RunTypeMode? manualRunTypeMode` (default `null`).
- **Execution Flow**:
  1. Preliminary pass builds `prelimSamples` & `prelimLaps`, computes session-level `autoDetectedRunType`.
  2. Run `_runTypeDetector.detectPerLapRunTypes(editableLaps: effectiveEditableLaps, fullCleaned: prepared.fullCleanedRecords, profile: profile)` once to obtain `autoDetectedLapRunTypes` across all editable laps (with full neighbor context).
  3. Resolve each lap's candidate per-lap run type: `effectivePerLapByIndex[lap.lapIndex] = lap.manualRunType ?? autoDetectedLapRunTypes[lap.lapIndex] ?? autoDetectedRunType`.
  4. Annotate `prelimLaps` with `autoDetectedRunType` and evaluate `recommendedRunTypeMode = _runTypeDetector.detectRecommendedRunTypeMode(autoDetectedSessionRunType: autoDetectedRunType, includedLaps: annotatedPrelimLaps, profile: profile)`.
  5. Resolve active mode:
     - If `manualRunTypeMode != null` → `activeRunTypeMode = manualRunTypeMode`, `isRunTypeModeManualOverride = (manualRunTypeMode != recommendedRunTypeMode)`.
     - Else if `manualRunType != null` → `activeRunTypeMode = RunTypeMode.singleSession`, `isRunTypeModeManualOverride = (recommendedRunTypeMode != RunTypeMode.singleSession)`.
     - Else → `activeRunTypeMode = recommendedRunTypeMode`, `isRunTypeModeManualOverride = false`.
  6. **Full Biomechanics Pass (§16.3)**: For each record `i`, pass `sampleRunType = activeRunTypeMode == RunTypeMode.perLap ? (effectivePerLapByIndex[entry.lapIndex] ?? activeRunType) : activeRunType` into `_biomechanicsEngine.computeSamplePoint(...)`.
  7. Compute `includedLapSummaries` annotated with `autoDetectedRunType`, `effectiveRunType` (`activeRunTypeMode == RunTypeMode.perLap ? effectivePerLapByIndex[lapIdx] : activeRunType`), and `isRunTypeManualOverride` (`activeRunTypeMode == RunTypeMode.perLap ? lap.manualRunType != null : isManualOverride`). Compute `autoSplits` (applying `mapAutoKmSplitsToPerLapRunTypes` when `activeRunTypeMode == RunTypeMode.perLap`).
  8. **Work-Bout `BFDI` Isolation Guard (§16.4.2)**:
     - Let `hasNonActiveIncluded = includedLapSummaries.any((l) => l.lapPhase == LapPhase.warmup || l.lapPhase == LapPhase.rest || l.lapPhase == LapPhase.recovery || l.lapPhase == LapPhase.cooldown);`.
     - Whenever `incActiveLaps.length >= 2 && hasNonActiveIncluded`:
       - Filter `samples` to `activeWorkLapIndices`, remap cumulative `distanceM` (`filteredDistanceM`) continuously across active-work bouts (clamping jumps across `segmentId`/`lapIndex` discontinuities), and call `_durabilityEngine.computeBiomechanicalFatigueDrift(workOnlySamples, totalFilteredDistanceM: workOnlyTotalDist, t1StartFrac: 0.0, t1EndFrac: 0.33, t3StartFrac: 0.67, t3EndFrac: 1.00)`, setting `isWorkBoutBfdi = true`.
     - Otherwise execute the exact Sprint 1–12 `computeBiomechanicalFatigueDrift` call (`isWorkBoutBfdi = false`), guaranteeing 100% invariance on `24915433799.zip`, `25271317917.zip` `Active`-Only, and `25136401457.zip`.
  9. **Tier 1 Hybrid vs. Single-Session Dispatch**:
     - If `activeRunTypeMode == RunTypeMode.singleSession`: execute the exact unchanged Sprint 1–12 `computeHealthScores`, `evaluateStrengths`, and `evaluateRules` calls (`kpiStatusZones: const {}`).
     - If `activeRunTypeMode == RunTypeMode.perLap`:
       - Compute `healthScores = _thresholdEvaluator.computeHybridPerLapHealthScores(...)`.
       - Compute `kpiStatusZones = _thresholdEvaluator.computePerLapKpiStatusZones(...)`.
       - Compute active-sample mean `refSpm = _mean(active.map((s) => s.referenceCadenceSpm)) ?? fallbackRefSpm`, plus active-time-weighted composite VR & `normKLeg` limits over running laps $\mathcal{R}$ (`overrideVrOptMax`, `overrideVrWarnMax`, `overrideNormKLegOptMin`, `overrideNormKLegWarnMin`), and pass into `VirtualCoach.evaluateStrengths` & `evaluateRules` (§16.4.4).

#### 17.3.6 `VirtualCoach`, Tooltip Builders, `LapInspectorService` & `DiagnosticExporter`
1. **`VirtualCoach` (`lib/domain/services/virtual_coach.dart`, `US-71`)**:
   - Add optional named overrides `double? overrideVrOptMax`, `double? overrideVrWarnMax`, `double? overrideNormKLegOptMin`, `double? overrideNormKLegWarnMin` to `evaluateStrengths` and `evaluateRules` (defaulting to `coef.*` when null).
2. **`KpiTooltipBuilder` (`lib/domain/services/kpi_tooltip_builder.dart`, `US-71`)**:
   - Add optional `RunTypeMode runTypeMode = RunTypeMode.singleSession` and `List<SessionRunType> distinctActiveRunTypes = const []` to intensity-dependent builders and pillar builders.
   - When `runTypeMode == RunTypeMode.perLap && distinctActiveRunTypes.length >= 2`, format `Per-Lap Target (${codes})` / `Target Per-Lap (${codes})` (e.g., `Per-Lap Target (CR • CL • CV)`) in the target ranges & calibration drivers; when `distinctActiveRunTypes.length == 1`, evaluate against that single `SessionRunType`; intensity-invariant KPIs (`GCT Balance`, `Asymmetry Shift`, `VO`, `ORI`, `Pa:Hr`, `BFDI`) always render exact numeric bands.
3. **`SplitTooltipBuilder` (`lib/domain/services/split_tooltip_builder.dart`, `US-73`)**:
   - Add `SplitColumnTooltipSpec buildRunTypeColumnTooltip({required AppLocale locale, required List<SessionRunType> distinctActiveRunTypes})` for the conditional `TYPE` / `TIPO` column.
   - Extend `buildAllTooltips(...)` with optional `RunTypeMode runTypeMode = RunTypeMode.singleSession` and `List<SessionRunType> distinctActiveRunTypes = const []`. When `runTypeMode == RunTypeMode.perLap && distinctActiveRunTypes.length >= 2`, intensity-dependent columns (`PACE`, `GAP`, `HR`, `POWER`, `RE_GAP`, `CADENCE`, `STEP L`, `GCT`, `FLIGHT`, `DUTY F`, `V.OSC`, `V.RATIO`, `k_leg`) display `tier4_header_per_lap_hint` + compact per-type optimal range summary across `distinctActiveRunTypes` (e.g., `CR: 5:44–6:33 | CL: 5:12–5:52 | CV: 4:24–4:46 /km`).
4. **`ChartReadingGuideBuilder` (`lib/domain/services/chart_reading_guide_builder.dart`, `US-73`)**:
   - Add optional `RunTypeMode runTypeMode = RunTypeMode.singleSession` and `List<SessionRunType> distinctActiveRunTypes = const []`. Update calibration-driver and interpretation wording on `tier1_health`, `tier1_coach`, `chart1_explorer`, `chart2_stiffness`, `chart3_gait_duty`, `chart7a_radar`, and `chart7b_splits_table` when `runTypeMode == RunTypeMode.perLap`.
5. **`LapInspectorService` (`lib/domain/services/lap_inspector_service.dart`, `US-73`)**:
   - Resolve `lapRunType = activity.isPerLapMode ? (matchingSummary?.effectiveRunType ?? selectedLap.manualRunType ?? activity.autoDetectedLapRunTypes[lapIndex] ?? activity.sessionRunType) : activity.sessionRunType`.
   - Pass `lapRunType` into `_resolveLapSamples` and `buildPaceTargetBracket(activity.profile, lapRunType)`.
   - Populate `runTypeMode: activity.runTypeMode`, `autoDetectedRunType: matchingSummary?.autoDetectedRunType ?? activity.autoDetectedLapRunTypes[lapIndex]`, and `isRunTypeManualOverride: activity.isPerLapMode ? (selectedLap.manualRunType != null) : activity.isRunTypeManualOverride` on `LapInspectorData`.
6. **`DiagnosticExporter` (`lib/domain/services/diagnostic_exporter.dart`, `US-74`)**:
   - Extend `sessionRunType` JSON & Markdown header with `runTypeMode`, `recommendedRunTypeMode`, `isRunTypeModeManualOverride`, `distinctActiveLapRunTypes`, and `durabilityAndFatigue.isWorkBoutBfdi`.
   - Extend `_splitToJson` & `_writeSplitsMarkdownTable` with `autoDetectedRunType`, `effectiveRunType`, `isRunTypeManualOverride`, `activeRunningSec`, `activeSampleCount`.
   - Add `sprint13PerLapRunType` audit block in `toDualFixtureJson` verifying: (1) all 3 default fixture invariance invariants, (2) `25271317917.zip` **`All Laps (10/10)`** smart auto-activation (`perLap`), per-lap detected types (`L1..L10`), Hybrid Tier 1 pillar/overall scores, Work-Bout `BFDI`, and (3) §16.5.3 synthetic counter-test verdicts.

---

### 17.4 State Management (`AppController` & `LapEditorDraftController`, `US-72`)

#### 17.4.1 `AppController` (`lib/state/app_controller.dart`)
- Add state fields:
  - `RunTypeMode _activeRunTypeMode = RunTypeMode.singleSession;`
  - `RunTypeMode _recommendedRunTypeMode = RunTypeMode.singleSession;`
  - `bool _isRunTypeModeManualOverride = false;`
- Expose getters: `activeRunTypeMode`, `recommendedRunTypeMode`, `isRunTypeModeManualOverride`, `bool get isPerLapRunTypeMode => _activeRunTypeMode == RunTypeMode.perLap`.
- Non-destructive mode actions:
  - `void setPerLapRunTypeMode()`: sets `_activeRunTypeMode = RunTypeMode.perLap`, `_isRunTypeManualOverride = false`, `_isRunTypeModeManualOverride = (_recommendedRunTypeMode != RunTypeMode.perLap)`, calls `reanalyze()`. Preserves all `EditableLap.manualRunType` overrides.
  - `void setManualRunType(SessionRunType runType)`: sets `_activeRunTypeMode = RunTypeMode.singleSession`, `_activeRunType = runType`, `_isRunTypeManualOverride = true`, `_isRunTypeModeManualOverride = (_recommendedRunTypeMode != RunTypeMode.singleSession)`, calls `reanalyze()`. Does **not** erase `_editableLaps`'s `manualRunType` overrides (non-destructive round-trip back to `perLap`).
  - `void resetRunTypeToAuto()`: clears `_isRunTypeManualOverride = false`, `_isRunTypeModeManualOverride = false`, calls `reanalyze()` (restoring `recommendedRunTypeMode` and `autoDetectedRunType`).
- In `_runAnalyzePrepared()`:
  - Pass `manualRunTypeMode: _isRunTypeModeManualOverride ? _activeRunTypeMode : null` and `manualRunType: (_isRunTypeManualOverride && (!_isRunTypeModeManualOverride || _activeRunTypeMode == RunTypeMode.singleSession)) ? _activeRunType : null`.
  - Sync `_recommendedRunTypeMode = _analyzedActivity!.recommendedRunTypeMode` and `_activeRunTypeMode = _analyzedActivity!.runTypeMode`.
  - **Smart Re-Evaluation on Filter/Lap Edits**: Because `_isRunTypeModeManualOverride` starts `false` on new file load (`ingestAndAnalyzeBytes`), clicking **`All Laps`** on `25271317917.zip` automatically re-evaluates `recommendedRunTypeMode` and transitions the dashboard into `RunTypeMode.perLap (Auto)`!
- Extend `applyLapEditorDraft({..., bool activatePerLapMode = false})`:
  - When `activatePerLapMode == true`: sets `_activeRunTypeMode = RunTypeMode.perLap`, `_isRunTypeManualOverride = false`, `_isRunTypeModeManualOverride = true` (reconciled against the newly computed `_recommendedRunTypeMode` inside `_runAnalyzePrepared()` so if the draft naturally qualifies as `Auto`, `_isRunTypeModeManualOverride` cleans up to `false`).

#### 17.4.2 `LapEditorDraftController` (`lib/ui/header/lap_editor/lap_editor_draft_controller.dart`)
- Add required constructor parameters: `required this.profile` (`RunnerProfile`) and `this.initialRunTypeMode = RunTypeMode.singleSession` (wired in `LapEditorDraftController.fromAppController` from `appController.activeProfile` and `appController.activeRunTypeMode`).
- Memoize `Map<int, LapQuickDetection> _lapDetections = const {};` inside `_recomputeMemoized()`, sharing a single `final owners = activityAnalyzer.phaseFilter.assignRecordsToLaps(_draftLaps, prepared.fullCleanedRecords);` across `computePhaseSummaries(..., precomputedOwners: owners)` and `activityAnalyzer.runTypeDetector.detectPerLapRunTypes(..., precomputedOwners: owners)`.
- Expose helpers:
  - `LapQuickDetection? lapDetectionFor(int lapIndex)`
  - `SessionRunType autoDetectedRunTypeFor(int lapIndex)`
  - `SessionRunType effectiveRunTypeFor(EditableLap lap) => lap.manualRunType ?? autoDetectedRunTypeFor(lap.lapIndex);`
  - `Map<int, SessionRunType> get effectiveLapRunTypes`
  - `Set<int> get manualRunTypeLapIndices`
  - `bool get hasAnyManualRunTypeOverride => _draftLaps.any((l) => l.manualRunType != null);`
  - `bool get didEditAnyLapRunType`: `true` if any lap's `manualRunType` differs from `_initialLaps` (tracked cleanly via a boolean flag `_lapRunTypeTouched` set by `updateLapRunType`, reset on `resetToFitLaps`/`resetToAuto1Km`/`resetAllLapRunTypesToAuto`).
  - `bool get showPerLapLabelsOnRibbon => initialRunTypeMode == RunTypeMode.perLap || hasAnyManualRunTypeOverride || _lapRunTypeTouched;`
- Add mutators:
  - `void updateLapRunType(int lapIndex, SessionRunType selected)`: resolves `manual = (selected == autoDetectedRunTypeFor(lapIndex)) ? null : selected`, applies `activityAnalyzer.lapEditor.setLapRunType(_draftLaps, lapIndex, manual)`, sets `_lapRunTypeTouched = true`, commits draft mutation.
  - `void resetAllLapRunTypesToAuto()`: applies `activityAnalyzer.lapEditor.clearAllManualRunTypes(_draftLaps)`, sets `_lapRunTypeTouched = false`, commits draft mutation.
- In `commitToApp(AppController appController)`: passes `activatePerLapMode: _lapRunTypeTouched && initialRunTypeMode != RunTypeMode.perLap`.

---

### 17.5 UI & Ergonomics Architecture (`US-72`, `US-73`)

1. **`TopControlBar` (`lib/ui/header/top_control_bar.dart`)**:
   - Bind the Run Type dropdown to a lightweight sealed/value option (`_HeaderRunTypeOption` covering `PerLap` + all 6 `SessionRunType` values — 7 items total).
   - **Closed Trigger Pill (`ValueKey('run_type_dropdown_container')`)**:
     - `isPerLap`: **Cyan** (`LabTheme.primaryCyan`), `Icons.layers`, label `s.runTypePerLap`.
     - Single-session Auto: **Green** (`LabTheme.optimalGreen`), `Icons.directions_run`.
     - Single-session Manual: **Amber** (`LabTheme.monitorAmber`), `Icons.directions_run`.
   - **Open Menu Items**: The single option matching `controller.recommendedRunTypeMode == RunTypeMode.perLap` (the `Per-Lap` item) OR `controller.recommendedRunTypeMode == RunTypeMode.singleSession && rt == controller.autoDetectedRunType` displays the Green **`Auto`** badge (`s.runTypeAutoBadge`); `Per-Lap` option uses Cyan accent (or Green dot + `Auto` pill when recommended), non-auto single-session types render in Amber.
   - **Tooltip**: In `perLap` mode, displays active intensity mix (e.g., `Per-Lap Run Type — 4×CV, 4×CR, 2×CL. Edit individual laps in Lap Editor.`).
2. **`ActivityLapSummaryBar` (`lib/ui/header/activity_lap_summary_bar.dart`)**:
   - When `activity.isPerLapMode`, render a compact Cyan pill (`ValueKey('lap_summary_per_lap_mix_pill')`, `Icons.layers`) summarizing `activity.includedLapRunTypeCounts` (e.g., `Per-Lap: 4×CV • 4×CR • 2×CL`) inside `metadataWrap`.
3. **`LapActionBottomSheet` (`lib/ui/header/lap_editor/lap_action_bottom_sheet.dart`)**:
   - Maintain mutable `int _currentLapIndex` in `_LapActionBottomSheetState` (initialized from `widget.initialLapIndex`, updated safely if laps shrink) and accept optional `void Function(EditableLap lap)? onStepLap` callback from `LapPhaseMapEditorModal` so stepping pans the background GPS map cleanly.
   - **Header `◀ Prev / Next ▶` Lap Stepper**: Renders compact `lap_sheet_prev_lap_btn`, `lap_sheet_lap_counter` (`Lap k / N`), and `lap_sheet_next_lap_btn` inside the header row, syncing `_draft.selectLap(target)`, precision `Duration`/`Distance` inputs, and map bounds without closing the sheet.
   - **Always-Visible Per-Lap Run Type Selector**: Placed directly below the 5-Phase Pill Selector (`ValueKey('lap_sheet_run_type_dropdown')`).
     - Shows `s.lapEditorRunTypeLabel` + compact telemetry sub-label (`GAP 4:25/km • 161 bpm` from `draft.lapDetectionFor(lap.lapIndex)`).
     - Dropdown lists all 6 `SessionRunType.values`: `autoType` in **Green + `Auto` badge**, all other 5 (including `longRun (LL)`) in **Amber**; closed border/tint matches Green (`Auto`) vs. Amber (`Manual`).
     - When `draft.initialRunTypeMode == RunTypeMode.singleSession`, displays a subtle muted info hint (`s.lapEditorRunTypeAutoSwitchHint`).
4. **`LapEditorTrack` (`lib/ui/header/lap_editor_track.dart`) & `LapPhaseMapEditorModal` (`lib/ui/header/lap_editor/lap_phase_map_editor_modal.dart`)**:
   - Pass `lapEffectiveRunTypes: _draft.effectiveLapRunTypes`, `manualRunTypeLapIndices: _draft.manualRunTypeLapIndices`, and `showPerLapCodes: _draft.showPerLapLabelsOnRibbon` to `LapEditorTrack`.
   - `_TopLapRibbonPainter`: when `showPerLapCodes && visW >= 46.0`, paint `'L${lap.lapIndex} • ${rt.shortLabel(locale)}'` (falling back to `'L${lap.lapIndex}'` when `24.0 <= visW < 46.0`).
   - Live hover telemetry strip appends resolved run-type short code + `Auto`/`Manual` badge when `showPerLapCodes == true`.
   - `LapPhaseMapEditorModal` toolbar renders conditional `OutlinedButton` (`ValueKey('lap_modal_reset_run_types_btn')`, `s.lapEditorResetRunTypesBtn`) whenever `_draft.hasAnyManualRunTypeOverride == true`.
5. **Tier 1 (`HealthScorePanel`, `KpiCardsGrid`, `VirtualCoachPanel`)**:
   - `KpiCardsGrid`: for each intensity-dependent KPI card, read zone from `activity.isPerLapMode ? (activity.kpiStatusZones[key] ?? fallbackZone) : evaluator.evaluate*(...)`; pass `runTypeMode: activity.runTypeMode` and `distinctActiveRunTypes: activity.distinctActiveLapRunTypes` into `KpiTooltipBuilder`.
   - `HealthScorePanel` & `VirtualCoachPanel`: accept optional `RunTypeMode runTypeMode = RunTypeMode.singleSession` and `List<SessionRunType> distinctActiveRunTypes = const []` (wired in `DashboardScreen`), forwarding to `KpiTooltipBuilder` and `ChartReadingGuideBuilder`.
6. **Tier 4 (`SplitsHeatmapTable` & `SliverSplitsHeatmapTable`, `lib/ui/tier4_splits/splits_heatmap_table.dart`)**:
   - Compute dynamic column widths in `_SplitsHeatmapTableMixin`:
     - `static const double kRunTypeColWidth = 66.0;`
     - `static List<double> metricColWidths(bool showRunTypeCol)` → prepends `kRunTypeColWidth` before `DIST` strictly when `showRunTypeCol == true`.
     - `static double totalMetricsWidth(bool showRunTypeCol)` → `showRunTypeCol ? 1344.0 : 1278.0`.
   - Pass `showRunTypeCol = activity.isPerLapMode` to both `_StickySplitsHeaderDelegate` (included in `shouldRebuild` alongside `activity.runTypeMode`!) and `buildMetricsBodyColumn` for `0.0 px` lock-step horizontal sync.
   - `TYPE` cell (`ValueKey('tier4_lap_run_type_pill_$lapIdx')`): renders Green (`Auto`) or Amber (`Manual`) pill with `effectiveRt.shortLabel(locale)` wrapped in non-blocking `Tooltip` (`'${effectiveRt.label(locale)} (${isManual ? s.runTypeManualBadge : s.runTypeAutoBadge})'`).
   - All metric cells in row $k$ grade against `final rowRunType = sp.effectiveRunType ?? controller.activeRunType;`; when `sp.activeSampleCount == 0` (standing rest lap), render `_mutedDashCell()` for unavailable biomechanics (`pace`/`gap` also un-tinted when `avgSpeedMs < 1.80`) so standing rests never flash false red.
7. **Lap Detail Inspector (`LapInspectorHeader` & `LapGpsMapView`)**:
   - `LapInspectorHeader`: when `data.runTypeMode == RunTypeMode.perLap`, render Green (`Auto`) / Amber (`Manual`) badge (`ValueKey('lap_inspector_run_type_pill')`) showing `'${s.lapInspectorPerLapBadge}: ${rt.shortLabel(locale)} (${isManual ? s.runTypeManualBadge : s.runTypeAutoBadge})'` next to `lap_inspector_phase_pill`, and pass `data.paceTargetBracket.runType` to any KPI target context.
   - `LapGpsMapView` (`lib/ui/tier4_splits/lap_inspector/lap_gps_map_view.dart:87`): **mandatory fix** — pass `runType: data.paceTargetBracket.runType` (instead of `controller.activeRunType`) to `SlippyMapViewport` so Pace-colored GPS route polylines and legend brackets reflect the inspected lap's exact run type!
8. **Tier 2 Chart 1 (`SynchronizedExplorerChart`) & Tier 3**:
   - In `_buildScrubReadoutStrip`, build `lapRunTypeByIndex` from `act.includedLapSummaries`; when `act.isPerLapMode`, append short code to the hovered context label: `'Lap ${hoveredSample.lapIndex} ($hoveredPhaseLabel • ${rt.shortLabel(locale)})'`.
   - Pass `runTypeMode: act.runTypeMode` and `distinctActiveRunTypes: act.distinctActiveLapRunTypes` to `ChartReadingGuideBuilder` across Tier 2 & Tier 3 charts.

---

### 17.6 Localization, Testing, Tri-Fixture Invariance & Golden Evidence (`59`–`63`)

1. **Bilingual Keys (`lib/l10n/app_strings.dart`)**:
   - Add all 14 Sprint 13 `EN`/`IT` localization keys from PRD §17.4 (`runTypePerLap`, `runTypePerLapShort`, `runTypePerLapDesc`, `runTypeAutoBadge`, `runTypeManualBadge`, `kpiTargetPerLap`, `tier4ColRunType`, `tier4ColRunTypeTooltip`, `tier4HeaderPerLapHint`, `lapEditorRunTypeLabel`, `lapEditorRunTypeAutoHint`, `lapEditorRunTypeAutoSwitchHint`, `lapEditorResetRunTypesBtn`, `lapInspectorPerLapBadge`) plus helper formatters for the intensity mix pill and header tooltip.
2. **Pure-Dart Unit & Counter-Tests (`test/unit/sprint13_per_lap_run_type_test.dart`)**:
   - §16.1 per-lap decision tree: never auto-detects `longRun`, standing/walk `158 bpm` EPOC rest → `recovery`, short 400 m `85 s` lagged-HR VO2max repeat → `intervalSpeed`, 4-condition `isHrSteadyEligible` gate, rest/recovery `< 0.80` vs float recovery `>= 0.80`.
   - §16.2 auto-activation: `24915433799.zip` (`singleSession / LL`), `25271317917.zip` default `Active`-Only (`singleSession / CV`), `25271317917.zip` `All Laps (10/10)` (`perLap / Auto`), `25136401457.zip` (`singleSession / RM`), synthetic multi-pace Progression Run (`5 km CL + 5 km CV`, `Unstructured`) → `perLap` via Condition B.
   - §16.1.4 split/merge override reset & boundary-move preservation; §16.3 per-sample `ORI`/`referenceCadenceSpm` binding; §16.4 Hybrid Tier 1 active-time weighting, Work-Bout `BFDI` isolation, KPI status badge compliance, `"Per-Lap Target"` tooltips, Virtual Coach composite limits; §16.5.1 `Auto 1 km` max-overlap mapping.
3. **4-Viewport Widget & Interaction Tests (`test/widget/sprint13_per_lap_run_type_widget_test.dart`)**:
   - Zero `RenderFlex` overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in both `EN` & `IT`.
   - Verifies Cyan `Per-Lap` header pill + Green `Auto` badge, `ActivityLapSummaryBar` mix pill, `LapActionBottomSheet` always-visible dropdown + `◀ Prev / Next ▶` stepper + Uniform→Per-Lap auto-switch on `Apply` + `Reset Lap Types (Auto)`, Tier 4 conditional `TYPE`/`TIPO` column + sticky-header sync + Per-Lap header tooltips, Lap Inspector `Lap Target` badge + GPS pace bracket, and Chart 1 scrub readout `Lap k (Phase • Code)`.
4. **Golden Visual Evidence (`docs/04-reviews/screenshots/59`–`63`, `test/goldens/dashboard_screenshots_test.dart`)**:
   - `59-sprint13-per-lap-auto-activated-header-and-tier1.png` (`1440×900`)
   - `60-sprint13-lap-editor-per-lap-dropdown-stepper-and-ribbon.png` (`1440×900`)
   - `61-sprint13-tier4-type-col-tooltip-inspector-and-chart1.png` (`1440×900`)
   - `62-sprint13-italian-per-lap-localization.png` (`1440×900`)
   - `63-sprint13-mobile-portrait-per-lap.png` (`390×844`)


---

## 18. Sprint 14 (`v1.13`) — External LLM Deep-Analysis Prompt Export Architecture (`US-75` – `US-79`)

Sprint 14 adds an unbiased, privacy-redacted, token-optimized **External LLM Deep-Analysis Prompt Export** module strictly below Tier 4 (`SliverSplitsHeatmapTable`), grounded in [`docs/01-product/domain-guidelines.md`](../01-product/domain-guidelines.md) §17 and [`docs/01-product/prd.md`](../01-product/prd.md) §18. It adds **zero** new `pubspec.yaml` dependencies and preserves **100% bit-for-bit Sprint 1–13 analytical invariance**.

### 18.1 Architectural Philosophy: KISS/YAGNI vs. Strategic Foresight

| Design Seam | KISS / YAGNI (Keep Minimal Today) | Strategic Foresight (Targeted Seam Today) |
| :--- | :--- | :--- |
| **Pure-Dart Export Engine** | Single deterministic service `LlmPromptExporter` (`lib/domain/services/llm_prompt_exporter.dart`, `0` Flutter imports) rendering plain-text 6-section envelope (`[INSTRUCTIONS]`, `[CONTEXT]`, `[SENSOR_CAVEATS]`, `[WORKOUT_PLAN]`, `[LAPS]`, `[TELEMETRY]`) using `StringBuffer`. Zero template libraries, zero JSON-LD bloat. | Clean immutable `LlmPromptPackage` DTO with `triggeredCaveatIds`, `availableStreams`, `unavailableStreams`, `effectiveBinWidthSec`, and `estimatedTokens` so UI badges, `DiagnosticExporter`, and counter-tests inspect metadata programmatically without regex-parsing UI text. |
| **DRY Stage-1 Hygiene** | Extract static physiological bounds + `SignalCleaner.maskRawRecord(RawRecord)` helper so `LlmPromptExporter` and `SignalCleaner.cleanRecords` share one single source of truth with **zero** changes to Sprint 1–13 analytics. | Accept optional `List<CleanedRecordData>? fullCleanedRecords` in `LlmPromptExporter.export(...)` so `AppController` reuses `PreparedRawActivity.fullCleanedRecords` (`O(1)` lookup of Stage-2 `isRunningActive` & monotonic `rawDistanceM`), while standalone callers/tests can pass only `AnalyzedActivity` + `RunnerProfile`. |
| **Zero-Dependency Web Export** | Match the codebase's existing `dart:html` conditional-import pattern (`lib/platform/text_export_adapter.dart` + `_web.dart` + `_stub.dart`) for clipboard copy (`navigator.clipboard` + synchronous `execCommand('copy')` fallback) and Blob `.txt` download. | Return `Future<bool>` from `copyTextToClipboard` and inject `TextExportAdapter` into `AppController` so Safari/HTTP clipboard denials cleanly trigger `LlmPromptPreviewDialog` in manual-copy fallback mode and widget tests run 100% deterministically with zero browser DOM dependency. |
| **Memoization & Lazy 1 Hz** | Cache **only** the active compact `LlmPromptPackage` in `AppController` keyed on `(_analysisRevision, _locale, _llmExportGranularity)` — zero recomputation during scroll or hover. | Generate Full 1 Hz (`LlmExportMode.full1Hz`, 9,000–14,400 rows) strictly **lazily on click** inside `downloadFull1HzLlmPrompt()` without retaining a multi-hundred-KB string in RAM. |

---

### 18.2 Pure-Dart Domain Models (`lib/domain/models/llm_prompt_export.dart`)

Strictly **0 Flutter imports** (`lib/domain/`).

```dart
enum LlmExportGranularity {
  auto,
  s10,
  s30,
  lapsOnly,
}

enum LlmExportMode {
  compact,
  full1Hz,
}

class LlmExportCaveat {
  final String id;      // Canonical §17.4.3 ID, e.g. 'CAVEAT_POWER_GARMIN'
  final String message; // Localized EN or IT warning text

  const LlmExportCaveat({
    required this.id,
    required this.message,
  });
}

class LlmPromptPackage {
  final String text;
  final int charCount;
  final int estimatedTokens; // ceil(charCount / 3.6) per §17.2.4
  final int rowCount;        // 0 in lapsOnly mode; bin count in compact; record count in full1Hz
  final int lapCount;        // Always all editableLaps (1..K)
  final int? effectiveBinWidthSec; // Base bin width (5/10/15/20/30) in compact; 1 in full1Hz; null in lapsOnly
  final String fileName;     // '{sanitizedBaseName}_llm_1hz_prompt.txt' (or compact variant)
  final LlmExportMode mode;
  final LlmExportGranularity granularity;
  final List<String> triggeredCaveatIds;
  final List<String> availableStreams;
  final List<String> unavailableStreams;

  const LlmPromptPackage({
    required this.text,
    required this.charCount,
    required this.estimatedTokens,
    required this.rowCount,
    required this.lapCount,
    required this.effectiveBinWidthSec,
    required this.fileName,
    required this.mode,
    required this.granularity,
    this.triggeredCaveatIds = const [],
    this.availableStreams = const [],
    this.unavailableStreams = const [],
  });

  /// Approximate UTF-8 payload size in KB for UI display on Full 1 Hz download hints.
  double get approxSizeKb => charCount / 1024.0;
}
```

---

### 18.3 Shared Stage-1 Masking Helper (`lib/domain/services/signal_cleaner.dart`)

To satisfy §17.2.1 (**zero micro-gap interpolation** and **zero rolling smoothing** in Full 1 Hz & Compact raw exports) without duplicating physiological bounds constants or altering Sprint 1–13 analytics:

1. Expose canonical static bounds constants on `SignalCleaner`:
   - `minSpeedMs = 0.0`, `maxSpeedMs = 12.0`
   - `minHrBpm = 35.0`, `maxHrBpm = 230.0`
   - `minCadenceSpm = 110.0`, `maxCadenceSpm = 240.0`
   - `minStanceTimeMs = 120.0`, `maxStanceTimeMs = 450.0`
   - `minStanceBalancePct = 40.0`, `maxStanceBalancePct = 60.0`
   - `minVerticalOscillationMm = 30.0`, `maxVerticalOscillationMm = 180.0`
   - `minStepLengthMm = 400.0`, `maxStepLengthMm = 2500.0`
   - `minPowerWatts = 0.0`, `maxPowerWatts = 1000.0`
2. Add lightweight value class `Stage1MaskedRecord` and pure static helper:
   - `static Stage1MaskedRecord maskRawRecord(RawRecord r)` returning the 8 physiologically masked nullable fields (`speedMs`, `heartRateBpm`, `cadenceSpm`, `stanceTimeMs`, `stanceTimeBalancePercent`, `verticalOscillationMm`, `stepLengthMm`, `powerWatts`), raw nullable `altitudeM` (never coerced to `0.0`), and `int maskedFieldCount` (number of non-null raw values rejected as out-of-bounds/sentinels on this record).
3. Update `SignalCleaner.cleanRecords` Stage 1 loop to delegate its 8 range checks to `maskRawRecord(r)`, preserving **100% bit-for-bit identical** output for Stages 1–4.

---

### 18.4 Pure-Dart Export Service (`lib/domain/services/llm_prompt_exporter.dart`)

Strictly **0 Flutter imports**. Single entry point:

```dart
class LlmPromptExporter {
  final SignalCleaner _signalCleaner;
  final ActivityPhaseFilterService _phaseFilter;

  const LlmPromptExporter({
    SignalCleaner signalCleaner = const SignalCleaner(),
    ActivityPhaseFilterService phaseFilter = const ActivityPhaseFilterService(),
  })  : _signalCleaner = signalCleaner,
        _phaseFilter = phaseFilter;

  LlmPromptPackage export({
    required AnalyzedActivity activity,
    required RunnerProfile profile,
    required AppLocale locale,
    LlmExportGranularity granularity = LlmExportGranularity.auto,
    LlmExportMode mode = LlmExportMode.compact,
    List<CleanedRecordData>? fullCleanedRecords,
  });
}
```

#### 18.4.1 Strict Input Alignment & Record Ownership
1. **Cleaned Alignment**: Use `fullCleanedRecords` directly when non-null and `fullCleanedRecords.length == activity.rawActivity.records.length`; otherwise compute `_signalCleaner.cleanRecords(activity.rawActivity.records)`.
2. **Stage-1 Raw Masking**: Map every `rawActivity.records[i]` through `SignalCleaner.maskRawRecord(r)` (zero micro-gap interpolation, zero smoothing) and sum `maskedFieldCount` into `masked_sentinel_count`. Pair each index `i` with `cleaned[i].isRunningActive`, `cleaned[i].elapsedSec`, and monotonic `rawDist[i]` (`HeuristicWarmupDetector.computeMonotonicDistances(cleaned)`).
3. **All-Laps Ownership**: Partition all records `0..N-1` across **all** `activity.editableLaps` (`1..K`) via `_phaseFilter.assignRecordsToLaps(activity.editableLaps, cleaned)` (exact §10.4.1 half-open `[start, end)`, closed on lap `K`). If `editableLaps` is empty (synthetic edge case), synthesize a single fallback lap `1` spanning `[0, rawTotalDistanceM]`.

#### 18.4.2 Privacy Redaction & Sanitization (§17.4.1)
- **`sanitizeBaseName(String rawName)`**: Strip any `/` or `\` directory prefixes, remove control characters, keep safe filename characters `[A-Za-z0-9._-]`. For download filename, strip trailing `.fit`/`.tcx`/`.zip` (case-insensitive) and append `_llm_1hz_prompt.txt` (or `_llm_prompt.txt` if compact).
- **Strict Redaction**: Never serialize `latitudeDeg`, `longitudeDeg`, `GpsTrackQuality.minLatDeg/maxLatDeg/minLonDeg/maxLonDeg`, `RunnerProfile.id`, `RunnerProfile.name`, `RawFileId.serialNumber`, `RawDeviceInfo.serialNumber/macAddressHex/antDeviceNumber/battery*`, `RawPairedSensorInfo.serialNumber/macAddressHex`, or `RawDeveloperDataInfo.applicationIdBytes`.

#### 18.4.3 Deterministic 6-Section Serialization Pipeline (§17.1–§17.5)
Write sequentially to a single `StringBuffer` in exact canonical order:

1. **`[INSTRUCTIONS]`**:
   - Emit the verbatim bilingual 2-phase coaching protocol from `domain-guidelines.md` §17.5.1 (`AppLocale.en`) or §17.5.2 (`AppLocale.it`).
2. **`[CONTEXT]`**:
   - **Session Metadata**: `file_name` (sanitized basename), `source_format` (`FIT`/`TCX`), `start_time_utc` (ISO-8601 UTC from `rawActivity.session?.startTime ?? rawActivity.records.firstOrNull?.timestamp`), `sport` & `sub_sport` (decoded FIT labels, defaulting `running`/`generic`), `outdoor_gps` (`activity.hasValidGpsTrack`), `gps_track_breaks` (`activity.gpsTrackQuality.trackBreakCount`), `total_distance_m` (`round(activity.rawTotalDistanceM)`), `total_elapsed_s` (`round(activity.rawTotalElapsedSec)`), `active_running_s` (`round(activity.rawTotalActiveSec)`), `paused_or_non_running_s` (`max(0, total_elapsed_s - active_running_s)`), `total_ascent_m` / `total_descent_m` (sum of lap positive/negative altitude deltas, or `not_recorded` when `!hasAltitude`), `run_type_mode` (`singleSession`/`perLap`), `session_run_type` (`{shortCode} ({auto|manual})` using English `shortLabel(AppLocale.en)`), `lap_source` (`fitOriginal`/`auto1Km`/`custom`), `temp_c` (`min=X.X, avg=Y.Y, max=Z.Z (wrist_device_sensor)` when any finite raw `temperatureCelsius` in `[-30, 60]` exists, else omit or `not_recorded`), `raw_record_count`, `active_sample_count`, `masked_sentinel_count`.
   - **HRV Notice**: When `rawActivity.rrIntervalsMs.isNotEmpty`, emit 1-line `rr_intervals_count: {N} (raw stream omitted for token optimization; unfiltered R-R requires ectopic artifact cleaning before HRV/DFA-a1 analysis)`.
   - **Zero-Pause Telemetry Note**: In compact mode, if `pause_s == 0` across all emitted bins, emit `total_pause_s: 0` in `[CONTEXT]` and omit `pause_s` column from `[TELEMETRY]`.
   - **Athlete Profile**: `weight_kg` (1 dec), `height_cm` (1 dec), `leg_length_cm` (1 dec **strictly** when `profile.explicitLegLengthCm != null && profile.explicitLegLengthCm! > 0`, else `not_measured`), `resting_hr_bpm`, `max_hr_bpm`, `lthr_bpm`, `threshold_pace_s_per_km` (`{sec} ({M:SS}/km)`), `rftp_w` (`{W}` or `not_set`), `age_years` (`rawActivity.userProfile?.ageYears ?? 'not_in_file'`), `sex` (FIT gender `0=female`, `1=male`, else `not_in_file`).
   - **Hardware & Provenance**: `primary_recorder` (`displayName`, `manufacturerName`, `softwareVersion`, `isSmartphone`), `external_sensors` (list of `displayName (role, protocol, sw=...)` or `none`), `hr_source_type` + `primary_hr_sensor.displayName`, `rd_placement_tier` (`inferredPlacementTier?.name ?? 'none'`), `placement_confidence`, `placement_reason`, deterministic `power_source` & `altitude_source` (§17.4.2), `available_streams` & `unavailable_streams` (derived from `streams` + actual non-null Stage-1-masked coverage across `gps_track`, `altitude`, `heart_rate`, `cadence`, `power`, `stance_time`, `vertical_oscillation`, `gct_balance`, `step_length`, `temperature`).
3. **`[SENSOR_CAVEATS]`**:
   - Evaluate all 14 deterministic rules from `domain-guidelines.md` §17.4.3 (`CAVEAT_HR_OPTICAL` through `CAVEAT_LEG_UNMEASURED`), render **only** triggered caveats in `locale` (`EN` or `IT`) prefixed with `- [{ID}] {message}` (if `0` caveats fire, emit `- none`), and record triggered IDs in `LlmPromptPackage.triggeredCaveatIds`.
4. **`[WORKOUT_PLAN]`** *(conditionally omitted if `rawActivity.workout == null && rawActivity.workoutSteps.isEmpty`)*:
   - Emit `workout_name`, `target_modality`, and compact CSV `step_idx,step_name,phase,duration_type,duration_val,target_type,target_val,target_low,target_high` decoding standard FIT workout scales:
     - `durationType`: `0=time` (`durationValue/1000` s), `1=distance` (`durationValue/100` m), `2=hr_less_than` / `3=hr_greater_than` (`>100 ? v-100 bpm : v%max`), `4=calories`, `5=open`, `6=repeat_until_steps_cmplt` (`from_step=durationValue,reps=targetValue`), `28=lap_press`, fallback `code_$t`.
     - `targetType`: `0=speed` (`low/1000`..`high/1000` m/s, 2 dec, or `zone_$targetValue`), `1=heart_rate` (`>100 ? v-100 bpm : v%max`, or `zone_$targetValue`), `2=open`, `3=cadence` (`spm`), `4=power` (`>1000 ? v-1000 W : v%ftp`), fallback `code_$t`.
5. **`[LAPS]`** *(always ALL `editableLaps` `1..K`, §17.1.1)*:
   - Resolve `ui_inc = activity.filterState.isIncluded(lap) ? 1 : 0`.
   - Resolve Sprint 13 `run_type` provenance (`{EnglishShortCode}(auto|man)`):
     - If `lap` is in `activity.includedLapSummaries`: use `summary.effectiveRunType` and `summary.isRunTypeManualOverride`.
     - If `lap` is excluded: use `lap.manualRunType ?? activity.autoDetectedLapRunTypes[lap.lapIndex] ?? activity.sessionRunType` and `isManual = lap.manualRunType != null`.
     - Always format via `rt.shortLabel(AppLocale.en)` (`CR`, `CL`, `LL`, `RM`, `CV`, `INT`).
   - Resolve `trigger` & `wkt_step` per §17.1.1 (`fitOriginal` 1:1 raw FIT decode vs. `auto_1km` vs. `custom`).
   - Aggregate `elapsed_s`, `timer_s`, `pause_s`, `asc_m`, `desc_m`, and Stage-1-masked sensor averages/maxes:
     - `activeCount >= 1`: aggregate all sensor averages/maxes strictly over `isRunningActive == true` records in lap `k`.
     - `activeCount == 0` (standing/walking rest lap): compute `v_avg_ms`, `v_max_ms`, `hr_avg`, `hr_max` over **all** Stage-1-masked records in lap `k` (preserving HRR!) and leave running-only biomechanics (`cad`, `pwr`, `gct`, `vo`, `bal_l`, `sl_cm`) empty (`""`).
   - Dynamically omit any optional column (`wkt_step`, `asc_m`/`desc_m`, `hr_*`, `cad_*`, `pwr_*`, `gct_avg`, `vo_avg`, `bal_l`, `sl_cm`) that is null/absent across all `K` laps.
6. **`[TELEMETRY]`** *(omitted when `mode == compact && granularity == lapsOnly`)*:
   - **Compact Mode (`LlmExportMode.compact`)**:
     - Resolve base bin width $W_{\text{base}}$ from $T_{\text{active,min}} = \text{rawTotalActiveSec} / 60.0$ per §17.2.2 (`<=30 -> 5`, `<=60 -> 10`, `<=105 -> 15`, `<=180 -> 20`, `>180 -> 30`; fixed `10` for `s10`; fixed `30` for `s30`).
     - Per-lap Short-Interval Fidelity Guard (in `auto` only): if `lap.phase ∈ {active, interval} && lapElapsedSec <= 180.0`, use $W_k = \min(W_{\text{base}}, 10)$.
     - Run lap-boundary-aligned block binning (§17.2.2) with Tail-Sliver Merge Guard (`< max(3.0, W_k / 3.0)`), pause-seconds accounting (`inactiveSec + max(0, dt - 1.0)` when `dt > 3.0`, clamped `[0, dt_s]`), active-only sensor means, and pure-pause HRR preservation (`v_ms` & `hr_bpm` emitted; running-only biomechanics `""`).
     - Header legend + CSV columns (`lap,t_s,dt_s,dist_m,v_ms[,alt_m][,hr_bpm][,cad_spm][,pwr_w][,gct_ms][,vo_mm][,bal_l][,sl_cm][,pause_s]`) dynamically omitting all-null columns and omitting `pause_s` when `0` across all bins.
   - **Full 1 Hz Mode (`LlmExportMode.full1Hz`)**:
     - Emit 1 row per original record `i = 0..N-1` (Stage-1-masked, zero smoothing, zero gap interpolation) with columns `lap,t_s,dist_m,v_ms[,alt_m][,hr_bpm][,cad_spm][,pwr_w][,gct_ms][,vo_mm][,bal_l][,sl_cm],act` (`act = 1` if `isRunningActive`, else `0`).
7. **Token Estimator (§17.2.4)**: `estimatedTokens = (text.length / 3.6).ceil()`.

---

### 18.5 Zero-Dependency Platform Export Adapter (`lib/platform/text_export_adapter*.dart`)

Follows the exact conditional-import architecture of `lib/platform/file_picker_adapter.dart` and `lib/platform/storage_adapter.dart` (uses `dart:html` matching this Flutter SDK — zero new dependencies):

1. **`lib/platform/text_export_adapter.dart`**:
   ```dart
   import 'text_export_adapter_stub.dart'
       if (dart.library.html) 'text_export_adapter_web.dart';

   abstract class TextExportAdapter {
     /// Copies [text] synchronously within a user gesture. Returns `false` if
     /// browser security (Safari / non-HTTPS) blocks clipboard writes so the UI
     /// can open the manual-copy Preview fallback cleanly.
     Future<bool> copyTextToClipboard(String text);

     /// Triggers a UTF-8 client-side file download named [fileName].
     Future<bool> downloadTextFile({
       required String fileName,
       required String content,
     });

     static TextExportAdapter create() => getTextExportAdapter();
   }
   ```
2. **`lib/platform/text_export_adapter_web.dart`** (`// ignore: avoid_web_libraries_in_flutter`, `import 'dart:html' as html;`):
   - `copyTextToClipboard(String text)`:
     1. When `(html.window.isSecureContext ?? false) && html.window.navigator.clipboard != null`: call `await html.window.navigator.clipboard!.writeText(text)` (initiated synchronously inside button tap — zero `await` prior to `writeText` so Safari preserves user-gesture activation!) and return `true`.
     2. On catch or insecure HTTP LAN context (`http://192.168.x.x:8080`): execute synchronous fallback via an off-screen read-only `html.TextAreaElement` (`value = text`, `position: fixed`, `opacity: 0`), append to `document.body`, `.focus()`, `.select()`, call `html.document.execCommand('copy')`, remove in `finally`, and return the boolean result. Never throws.
   - `downloadTextFile({required String fileName, required String content})`:
     - Construct `html.Blob([content], 'text/plain;charset=utf-8')`, create object URL via `html.Url.createObjectUrlFromBlob(blob)`, trigger synthetic `html.AnchorElement(href: url)..download = fileName..style.display = 'none'` click, remove anchor immediately, and revoke object URL after `Duration(seconds: 2)` (preventing Safari from aborting large 1 Hz downloads). Return `true` (`false` on catch).
3. **`lib/platform/text_export_adapter_stub.dart`**:
   - `StubTextExportAdapter` capturing `lastCopiedText`, `lastDownloadedFileName`, `lastDownloadedContent`, `copyCallCount`, `downloadCallCount`, with configurable `bool shouldCopySucceed = true` and `bool shouldDownloadSucceed = true` for deterministic unit/widget testing.

---

### 18.6 State Management & Memoization (`lib/state/app_controller.dart`)

Extend `AppController` with minimal, zero-jank export state:

- **Constructor DI**: Add optional `LlmPromptExporter llmPromptExporter = const LlmPromptExporter()` and `TextExportAdapter? textExportAdapter` (defaulting to `TextExportAdapter.create()`).
- **State & Cache**:
  - `LlmExportGranularity _llmExportGranularity = LlmExportGranularity.auto;`
  - `LlmPromptPackage? _cachedCompactLlmPackage;`
  - `int _cachedLlmRevision = -1;`
  - `AppLocale? _cachedLlmLocale;`
  - `LlmExportGranularity? _cachedLlmGranularity;`
- **Lifecycle**: Reset `_llmExportGranularity = LlmExportGranularity.auto;` and `_cachedCompactLlmPackage = null;` inside `ingestAndAnalyzeBytes(...)` on new activity load.
- **Public API**:
  - `LlmExportGranularity get llmExportGranularity => _llmExportGranularity;`
  - `void setLlmExportGranularity(LlmExportGranularity granularity)`: updates granularity, clears `_cachedCompactLlmPackage`, calls `notifyListeners()` (**no** `reanalyze()`, **no** `_analysisRevision++`).
  - `LlmPromptPackage? get compactLlmPromptPackage`: returns memoized package in `O(1)` whenever `_cachedLlmRevision == _analysisRevision && _cachedLlmLocale == _locale && _cachedLlmGranularity == _llmExportGranularity`; otherwise computes once using `_preparedActivity?.fullCleanedRecords` (takes `< 3 ms` synchronously — zero jank, Safari-safe) and caches it.
  - `LlmPromptPackage? buildFull1HzLlmPromptPackage()`: strictly **lazy on-demand** (never cached permanently, never computed on dashboard scroll/build); builds `LlmExportMode.full1Hz` when user clicks `Download Full 1 Hz (.txt)`.
  - `Future<bool> copyCompactLlmPrompt()`: reads already-memoized `compactLlmPromptPackage` synchronously and invokes `textExportAdapter.copyTextToClipboard(pkg.text)`.
  - `Future<bool> downloadFull1HzLlmPrompt()`: builds lazy `buildFull1HzLlmPromptPackage()` and invokes `textExportAdapter.downloadTextFile(fileName: pkg.fileName, content: pkg.text)`.

---

### 18.7 Footer UI Architecture & Localization (`US-78`)

#### 18.7.1 Strict Below-Tier-4 Placement (`lib/ui/dashboard_screen.dart`)
- **Zero edits** to `TopControlBar` or `ActivityBanner`.
- Immediately after `SliverPadding(sliver: SliverSplitsHeatmapTable(...))` inside `DashboardScreen`'s `CustomScrollView`, append one `SliverToBoxAdapter` wrapping `LlmPromptExportCard(controller: controller)` with matching horizontal `pagePad` and bottom padding `pagePad.bottom + 32` (reducing `SliverSplitsHeatmapTable`'s bottom padding to `20`).

#### 18.7.2 `LlmPromptExportCard` (`lib/ui/footer/llm_prompt_export_card.dart`)
- Styled as a dark laboratory `SectionCard` (`ValueKey('llm_export_footer_card')`) with subtle cyan accent border (`LabTheme.primaryCyan.withOpacity(0.28)`).
- **Header Band**:
  - Title (`s.llmExportCardTitle`, icon `Icons.auto_awesome_outlined`) + subtitle (`s.llmExportCardSubtitle`).
  - Two trust pills wrapped cleanly (`Wrap`):
    - `ValueKey('llm_export_privacy_badge')` (`Icons.lock_outline`, `LabTheme.optimalGreen`, `s.llmExportPrivacyBadge`).
    - `ValueKey('llm_export_zero_derived_badge')` (`Icons.verified_outlined`, `LabTheme.primaryCyan`, `s.llmExportZeroDerivedBadge`).
- **Controls & Action Band**:
  - **4-Option Resolution Selector**: `Auto ({Sec}s)` (`llm_export_granularity_auto`, showing live resolved `effectiveBinWidthSec` when `auto` is selected, or computed Auto base width), `10s` (`llm_export_granularity_10s`), `30s` (`llm_export_granularity_30s`), `Laps Only` (`llm_export_granularity_laps_only`), paired with a monospace live estimate pill (`ValueKey('llm_export_token_estimate')` displaying `s.llmExportTokensEst(tokens, rows)` or `s.llmExportTokensLapsOnly(tokens, laps)`).
  - **Action Row (Desktop horizontal / Mobile stacked, `>= 44 px` touch targets)**:
    - **Primary CTA** (`ValueKey('llm_export_copy_btn')`, filled `LabTheme.primaryCyan` button): `s.llmExportCopyBtn` → briefly switches (`~2.5 s`, cancellable `Timer` disposed in `dispose()`) to `Icons.check` + `s.llmExportCopiedBtn` + `ScaffoldMessenger` snackbar (`s.llmExportCopiedToast(tokens)`). If `copyCompactLlmPrompt()` returns `false`, immediately opens `showLlmPromptPreviewDialog(..., clipboardFallbackMode: true)`.
    - **Secondary CTA** (`ValueKey('llm_export_download_1hz_btn')`, `OutlinedButton`): `s.llmExportDownload1HzBtn` + subtle muted hint (`s.llmExportDownload1HzHint`, plus approximate 1 Hz size / raw record count).
    - **Tertiary Action** (`ValueKey('llm_export_preview_btn')`, compact `TextButton` / `OutlinedButton`): opens `showLlmPromptPreviewDialog(context, controller: controller, package: pkg)`.
- **Responsive Layout**: Uses `Responsive.isMobile(context)` (`< 720 px`) to stack header, full-width resolution chips, full-width Primary CTA (`minimumSize: Size(double.infinity, 44)`), and wrap-safe Secondary/Tertiary actions cleanly across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` and `IT`.

#### 18.7.3 `LlmPromptPreviewDialog` (`lib/ui/footer/llm_prompt_preview_dialog.dart`)
- Responsive modal (`ValueKey('llm_export_preview_dialog')`, `maxWidth: 880 px`, `maxHeight: 0.82 * viewportHeight`, full-bleed margins on mobile).
- Displays title (`s.llmExportPreviewTitle`), live metadata chips (`~{Tokens}`, `{Rows}`/`{Laps}`, active granularity), conditional Amber fallback notice (`ValueKey('llm_export_preview_fallback_banner')`, `s.llmExportClipboardFallbackHint`) when opened via clipboard denial, scrollable monospace `SelectableText` (`ValueKey('llm_export_preview_text')`), and footer actions: `Copy` (`llm_export_preview_copy_btn`), `Download Full 1 Hz (.txt)` (`llm_export_preview_download_btn`), and `Close` (`llm_export_preview_close_btn`).

#### 18.7.4 Bilingual Localization (`lib/l10n/app_strings.dart`)
- Add all 20 Sprint 14 `EN` / `IT` keys from PRD §18.4 (`llmExportCardTitle` through `llmExportCloseBtn`), plus formatters `llmExportResAuto(int sec)`, `llmExportTokensEst(int tokens, int rows)`, `llmExportTokensLapsOnly(int tokens, int laps)`, and `llmExportCopiedToast(int tokens)` using compact thousands formatting (e.g., `~9.4k` or `9,420` / `9.420`).

---

### 18.8 Verification & Visual Evidence Architecture (`US-79`)

1. **Pure-Dart Unit & Counter-Tests (`test/unit/llm_prompt_exporter_test.dart`)**:
   - **Zero-Derived-Leak Audit**: Scans `[CONTEXT]`, `[WORKOUT_PLAN]`, `[LAPS]`, and `[TELEMETRY]` across all 3 real fixtures (both Compact and Full 1 Hz) verifying zero presence of RunAnalyzer/Firstbeat derived fields (`Health Score`, `BFDI`, `ORI`, `k_leg`, `k_vert`, `GAP`, `v_NGP`, `RE_GAP`, `C_mech`, `SEF`, `Pa:Hr`, `Pw:Hr`, `Training Effect`, `normalizedPower`, `Calories`, `Vertical Ratio`, `Duty Factor`, `Flight Time`, `Coaching`, `smoothed`).
   - **Zero-Privacy-Leak Audit**: Scans the **entire** prompt (`[INSTRUCTIONS]` through `[TELEMETRY]`) across all 3 fixtures confirming zero GPS lat/lon strings, zero serial numbers (`3467387796`, `3630688735`, `3391373735`), zero BLE MAC (`9D:A8:4B:84:75:C9`), zero ANT IDs, zero `Default Runner`, and zero directory path separators in `file_name`.
   - **Tri-Fixture Telemetry & Binning Counter-Tests**:
     - `24915433799.zip`: Auto selects `20s`, ~450–480 rows, ~8k–12k tokens, 29 laps, `pause_s > 0`, triggers `CAVEAT_RD_TIER1_PELVIC`, `CAVEAT_POWER_GARMIN`, `CAVEAT_PROFILE_DEFAULT`; Full 1 Hz emits exact `9,068` rows with `act` `1`/`0` and zero micro-gap interpolation.
     - `25271317917.zip`: Both `Active`-Only (`4/10` included) and `All Laps` (`10/10`) export all `10` laps with truthful `ui_inc` (`4` vs. `10` ones), `[WORKOUT_PLAN]` steps, Auto `10s`, and Sprint 13 `CL`/`CV`/`CR`/`RM` provenance tags.
     - `25136401457.zip` (TCX): Auto `10s`, dynamically omits `pwr_w`/`gct_ms`/`vo_mm`/`bal_l`/`sl_cm`, populates `unavailable_streams`, triggers `CAVEAT_NO_RD`, `CAVEAT_TCX_SPEED`, `CAVEAT_ALT_GPS`, `CAVEAT_HR_OPTICAL`.
     - **Synthetic Counter-Tests**: All 5 `Auto` duration brackets (`5s`/`10s`/`15s`/`20s`/`30s`), short-interval `<= 180s` guard, lap-boundary non-crossing, tail-sliver merge, `Laps Only` omitting `[TELEMETRY]`, `0`-active-sample standing rest lap preserving `hr_avg`/`hr_max`/`v_avg_ms` while blanking running-only biomechanics, Stage-1 sentinel masking to `""` (never `0`/`null`), all-zero `pause_s` column omission, every one of the 14 `[SENSOR_CAVEATS]` rules, `leg_length_cm: not_measured` when unmeasured, `rr_intervals_count` 1-line summary, and `EN`/`IT` 2-phase `[INSTRUCTIONS]` parity.
2. **Widget & 4-Viewport Regression Suite (`test/widget/llm_prompt_export_card_test.dart`)**:
   - Zero `RenderFlex` overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in both `EN` and `IT`.
   - Asserts strict below-Tier-4 placement (**zero** export buttons inside `ActivityBanner` or `TopControlBar`).
   - Tests granularity switching (`Auto`/`10s`/`30s`/`Laps Only`) updating live token estimate without re-running `ActivityAnalyzer`, clipboard success toast (`StubTextExportAdapter(shouldCopySucceed: true)`), Safari/HTTP fallback automatically opening `LlmPromptPreviewDialog` with fallback banner (`shouldCopySucceed: false`), `Download Full 1 Hz (.txt)` filename & 1 Hz row-count verification, and `EN`/`IT` locale switching.
3. **Expanded Diagnostic Report (`lib/domain/services/diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart`)**:
   - Append `sprint14LlmPromptExport` audit section to `diagnostic-report.json` and `diagnostic-report.md` reporting exact token/row/lap/bin-width/caveat metrics across all 3 fixtures (including `25271317917.zip` both `Active`-Only and `All Laps`), plus explicit `zeroDerivedLeakPassed: true` and `zeroPrivacyLeakPassed: true` assertions alongside Sprint 1–13 invariance (`84/100`, `71/100`, `83/100`).
4. **Sprint 14 Golden PNG Suite (`docs/04-reviews/screenshots/64`–`67`, `test/goldens/dashboard_screenshots_test.dart`)**:
   - `64-sprint14-footer-llm-export-card-desktop.png` (`1440×900` — Desktop footer card below Tier 4 on `24915433799.zip`)
   - `65-sprint14-preview-modal-and-laps-only-desktop.png` (`1440×900` — `Preview` modal open on `25271317917.zip` in `Laps Only` showing `[INSTRUCTIONS]`, `[CONTEXT]`, `[SENSOR_CAVEATS]`, `[WORKOUT_PLAN]`, `[LAPS]` with all `10` laps)
   - `66-sprint14-italian-tcx-footer-and-preview.png` (`1440×900` — Full Italian (`IT`) localization on `25136401457.zip` TCX footer + preview confirming Italian prose & dynamic English CSV omission of RD/power)
   - `67-sprint14-mobile-portrait-llm-export-card.png` (`390×844` — Smartphone Portrait verifying zero-overflow stacked footer card below Tier 4)


---

## 19. Sprint 15 Architecture (`RunAnalyzer v1.14` — Smart Lap Division, Universal Terrain Slope Tags & Hip-Driven vs. Leg-Driven Propulsion Analysis)

Sprint 15 (`v1.14`) delivers two cohesive domain + UI capabilities grounded in [`docs/01-product/domain-guidelines.md`](../01-product/domain-guidelines.md) §18 and [`docs/01-product/prd.md`](../01-product/prd.md) §19 (`US-80`–`US-84`):
1. **Smart Lap Division (`Single Lap` Blank Canvas & 1-Click `Split by Grade` Macro-Slope FSM)** inside the Lap, Phase & Map Editor Modal, paired with dynamic, font-safe **Universal Terrain Slope Tags** (`LapTerrainCategory`: `Climb` / `Flat` / `Descent`).
2. **Hip-Driven vs. Leg-Driven Running Propulsion Analysis ("Corsa d'Anca" vs. "Corsa di Gamba")**: a transparent, grade-, speed-, and anthropometry-compensated 5-factor kinematic likelihood model (`Hip % / Leg %`) rendered across **Tier 3 (`CHART 8`)**, **Tier 2 (`CHART 1` Track #15)**, and **Tier 4 (`HIP/LEG` sticky column)**.

---

### 19.1 Architectural Invariants & Zero-Pollution Guardrails

1. **Zero New Dependencies**: `pubspec.yaml` remains **100% unchanged** (pure `dart:math` + Flutter SDK primitives only).
2. **Strict Pure-Dart Domain Isolation**: **0 Flutter imports** across `lib/domain/`. Every slope-segmentation FSM, terrain classifier, propulsion logistic model, rolling smoother, driver attributor, tooltip spec, reading guide, and diagnostic auditor lives in `lib/domain/`.
3. **Strict Tier 1, Virtual Coach, Header & `AppController` Invariance**:
   - **Zero** modifications to `lib/domain/services/threshold_evaluator.dart`, `lib/domain/services/virtual_coach.dart`, `lib/ui/tier1_executive/health_score_panel.dart`, `lib/ui/tier1_executive/kpi_cards_grid.dart`, `lib/ui/tier1_executive/virtual_coach_panel.dart`, `lib/ui/header/top_control_bar.dart`, `lib/ui/header/activity_banner.dart`, or `lib/state/app_controller.dart`.
   - Exact Sprint 1–14 tri-fixture Tier 1 Health Scores (`84/100`, `71/100`, `83/100`) and Virtual Running Coach prescriptions remain bit-for-bit identical.
4. **Strict `LlmPromptExporter` Zero-Derived-Data Invariance**:
   - `lib/domain/services/llm_prompt_exporter.dart` MUST remain untouched and MUST NOT emit any Sprint 15 derived fields (`propulsion`, `hipDrivePercent`, `legDrivePercent`, `terrainCategory`, `Hip-Driven`, `Leg-Driven`, `Corsa d'Anca`, `Corsa di Gamba`). Enforced by automated zero-derived-leak assertions in `test/`.
5. **Font-Safety Contract (Zero Missing-Glyph `▯` Boxes)**:
   - Flutter widget surfaces (`LapActionBottomSheet`, `LapInspectorHeader`, Chart 8 hover readout) render terrain slope icons strictly using Material `Icon` widgets (`Icons.trending_up`, `Icons.trending_flat`, `Icons.trending_down`) — never raw Unicode directional arrows (`↗`, `↘`, `→`).
   - `CustomPainter` / `TextPainter` canvases use strictly verified ASCII characters (`+`/`=`/`-`) or localized words (`Climb`/`Flat`/`Descent`, `Salita`/`Piano`/`Discesa`).

---

### 19.2 Feature 1 Pure-Dart Domain Design (`US-80`)

#### 19.2.1 Universal Terrain Slope Classifier (`LapTerrainCategory`)
Define `enum LapTerrainCategory { climb, flat, descent }` in `lib/domain/models/editable_lap.dart` (co-located with `LapSource` and `EditableLap`, zero extra model file bloat) with a single canonical static classifier matching §18.2.5:

```dart
enum LapTerrainCategory {
  climb,
  flat,
  descent;

  static const double climbThresholdPercent = 1.5;
  static const double descentThresholdPercent = -1.5;

  /// Dynamically classifies a lap from its mean grade (%) when a valid
  /// elevation stream exists; returns `null` on indoor/altitude-less runs.
  static LapTerrainCategory? fromAvgGradePercent(
    double? avgGradePercent, {
    required bool hasValidElevationStream,
  }) {
    if (!hasValidElevationStream ||
        avgGradePercent == null ||
        !avgGradePercent.isFinite) {
      return null;
    }
    if (avgGradePercent >= climbThresholdPercent) {
      return LapTerrainCategory.climb;
    }
    if (avgGradePercent <= descentThresholdPercent) {
      return LapTerrainCategory.descent;
    }
    return LapTerrainCategory.flat;
  }
}
```

#### 19.2.2 Smart Lap Division APIs (`lib/domain/services/lap_editor_service.dart`)

Add typed result models and two deterministic methods to `LapEditorService`:

```dart
enum GradeAutoSplitStatus {
  created,
  flatCourseNoTransitions,
  noElevationStream,
}

class GradeAutoSplitResult {
  final GradeAutoSplitStatus status;
  final List<EditableLap> laps;
  final int climbCount;
  final int flatCount;
  final int descentCount;
  final double rawElevationRangeM;

  const GradeAutoSplitResult({
    required this.status,
    required this.laps,
    this.climbCount = 0,
    this.flatCount = 0,
    this.descentCount = 0,
    this.rawElevationRangeM = 0.0,
  });

  bool get didCreateLaps => status == GradeAutoSplitStatus.created;
}
```

1. **`collapseToSingleLap({required double rawTotalDistanceM}) -> List<EditableLap>` (§18.1)**:
   - If `!rawTotalDistanceM.isFinite || rawTotalDistanceM <= 0.0`, return `const []`.
   - Otherwise emit exactly 1 `EditableLap`:
     - `lapIndex: 1`, `startDistanceM: 0.0`, `endDistanceM: rawTotalDistanceM`, `phase: LapPhase.unknown` (maps cleanly to `PhaseFilterGroup.unstructured`), `isPhaseManuallyEdited: false`, `manualRunType: null`.
   - Distance conservation: `endDistanceM - startDistanceM == rawTotalDistanceM` (`±0.01 m`).
2. **`autoSplitByTerrainGrade(...) -> GradeAutoSplitResult` (§18.2.1–§18.2.4)**:
   - Signature:
     ```dart
     GradeAutoSplitResult autoSplitByTerrainGrade({
       required List<CleanedRecordData> fullCleaned,
       required double rawTotalDistanceM,
       required bool hasValidElevationStream,
     })
     ```
   - **Indoor / No-Elevation Guard**: If `!hasValidElevationStream || fullCleaned.length < 2 || rawTotalDistanceM < minLapDistanceM`, return `GradeAutoSplitResult(status: GradeAutoSplitStatus.noElevationStream, laps: const [])`. *(Note: `CleanedRecordData.altitudeM` is non-nullable because `SignalCleaner` fills missing altitude with `0.0`; callers pass `hasValidElevationStream` resolved canonically via `LapTrackStreamAvailability.fromPrepared(prepared).hasValidElevationStream`.)*
   - **Step 1 — Clean Elevation-Distance Profile $\mathcal{E}$**:
     - Filter `r in fullCleaned` with `r.altitudeM.isFinite && r.distanceM.isFinite`.
     - Collapse consecutive records with `(r.distanceM - prevDist).abs() < 1e-6` using the arithmetic mean of their `altitudeM` values, producing strictly increasing `(d_m, z_m)` pairs; track `rawElevationRangeM = maxZ - minZ`.
     - **Early Flat-Course Guard**: If `pairs.length < 2 || rawElevationRangeM < 8.0`, return `GradeAutoSplitResult(status: GradeAutoSplitStatus.flatCourseNoTransitions, laps: const [], rawElevationRangeM: rawElevationRangeM)`.
   - **Step 2 — Uniform `10.0 m` Resampling Grid & `W = 100.0 m` Centered Macro-Slope**:
     - Construct uniform nodes $d_j = \min(j \cdot 10.0, D_{\text{total}})$ for $j = 0 \dots \lceil D_{\text{total}} / 10.0 \rceil$ (ensuring final node equals $D_{\text{total}}$ without duplicate trailing node).
     - Piecewise-linear altitude interpolator $\hat{z}(d)$ with flat endpoint clamping (`z_0` for $d \le d_0$, `z_{M-1}` for $d \ge d_{M-1}$) via $O(\log M)$ binary search (or linear advancing cursor in $O(M + J)$).
     - At each node $d_j$, compute $d_L = \max(0.0, d_j - 50.0)$, $d_R = \min(D_{\text{total}}, d_j + 50.0)$; if $(d_R - d_L) \ge 20.0$, $g_{\text{macro}}(d_j) = \text{clamp}((\hat{z}(d_R) - \hat{z}(d_L)) / (d_R - d_L) \times 100.0, -30.0, +30.0)$, else `0.0`.
   - **Step 3 — 3-State Schmitt-Trigger Hysteresis FSM (`_SlopeState { climb, flat, descent }`)**:
     - Initial ($j = 0$): `>= +2.0` $\rightarrow$ `climb`; `<= -2.0` $\rightarrow$ `descent`; else `flat`.
     - Transitions ($j = 1 \dots J$):
       - From `flat`: `>= +2.0` $\rightarrow$ `climb`; `<= -2.0` $\rightarrow$ `descent`.
       - From `climb`: `<= -2.0` $\rightarrow$ `descent` *(direct crest)*; else if `<= +1.0` $\rightarrow$ `flat`.
       - From `descent`: `>= +2.0` $\rightarrow$ `climb` *(direct valley)*; else if `>= -1.0` $\rightarrow$ `flat`.
     - Convert state runs into contiguous segments `[startM_r, endM_r]` placing boundaries at exact transition nodes $d_j$ and closing final segment at $D_{\text{total}}$.
   - **Step 4 — Exact Deterministic 4-Pass Post-Processing Pipeline** *(merge consecutive identical states after every pass)*:
     - **Pass 1 (`_bridgeBriefBenches`)**: Loop until stable: if interior segment $S_i$ ($0 < i < n - 1$) is `flat`, `D_i < 150.0`, and `state[i-1] == state[i+1]`, merge `S[i-1..i+1]` into `state[i-1]`.
     - **Pass 2 (Bump Absorption)**: For every `climb`/`descent` segment $S_i$, compute $D_i = \text{endM}_i - \text{startM}_i$ and $|\Delta z_{\text{net},i}| = |\hat{z}(\text{endM}_i) - \hat{z}(\text{startM}_i)|$. If $D_i < 250.0$ **OR** $|\Delta z_{\text{net},i}| < 6.0$, relabel to `flat`. Merge consecutive identical states.
     - **Pass 3 (Second Bench Bridge)**: Re-run `_bridgeBriefBenches` and merge consecutive identical states.
     - **Pass 4 (Boundary Tail Sliver Merge & Hard `50.0 m` Floor)**:
       - While `n >= 2` and `D_0 < 150.0`: absorb `S_0` into `S_1` (`startM_1 = 0.0`, keep `state_1`).
       - While `n >= 2` and `D_{n-1} < 150.0`: absorb `S_{n-1}` into `S_{n-2}` (`endM_{n-2} = D_total`, keep `state_{n-2}`).
       - While `n >= 2` and any interior `S_i` has `D_i < 50.0`: absorb `S_i` into the longer neighbor (`S_{i-1}` on tie) and merge consecutive identical states.
   - **Post-Pipeline Flat-Course Guard**: If resulting segment count `n <= 1`, return `GradeAutoSplitResult(status: GradeAutoSplitStatus.flatCourseNoTransitions, laps: const [], rawElevationRangeM: rawElevationRangeM)` (non-destructive!).
   - **Output**: Emit $n$ contiguous `EditableLap` instances (`lapIndex: 1..n`, `phase: LapPhase.unknown`, `isPhaseManuallyEdited: false`, `manualRunType: null`) + counts of climb/flat/descent segments.

---

### 19.3 Feature 2 Pure-Dart Propulsion Architecture (`US-82`)

#### 19.3.1 Immutable Domain Models (`lib/domain/models/propulsion_analysis.dart`)
Strictly **0 Flutter imports**:

```dart
enum PropulsionConfidence {
  high,
  estimatedWrist,
  unavailable,
}

enum PropulsionPatternBias {
  hipDriven,
  balanced,
  legDriven;

  static PropulsionPatternBias fromHipPercent(double hipDrivePercent) {
    if (hipDrivePercent >= 58.0) return PropulsionPatternBias.hipDriven;
    if (hipDrivePercent <= 42.0) return PropulsionPatternBias.legDriven;
    return PropulsionPatternBias.balanced;
  }
}

enum PropulsionFactor {
  brakingCompactness,      // j = 1 (ORI)
  horizontalProjection,    // j = 2 (VR + VO/L0)
  legStiffness,            // j = 3 (k_leg / m)
  stanceCrispness,         // j = 4 (GCT + DF_step)
  propulsionEffectiveness, // j = 5 (RE_GAP, optional)
}

enum PropulsionDirection {
  hip,
  leg,
}

class PropulsionDriver {
  final PropulsionFactor factor;
  final PropulsionDirection direction;
  final double signedContribution; // c_j = wHat_j * s_j
  final double observedValue;      // physical lap metric for localized tag

  const PropulsionDriver({
    required this.factor,
    required this.direction,
    required this.signedContribution,
    required this.observedValue,
  });

  double get magnitude => signedContribution.abs();
}

class PropulsionEstimate {
  final double hipDrivePercent;            // clamped [5.0, 95.0]
  final double legDrivePercent;            // 100.0 - hipDrivePercent
  final double logOddsZ;                   // z_hip in [-2.0, +2.0]
  final PropulsionPatternBias patternBias;
  final PropulsionConfidence confidence;
  final bool hasPowerFactor;
  final bool isSteepSlopeContext;          // |gradePercent| > 8.0
  final List<PropulsionDriver> topDrivers; // 2..3 deterministic contributors
  final Map<PropulsionFactor, double> effectiveWeights; // renormalized wHat_j

  const PropulsionEstimate({
    required this.hipDrivePercent,
    required this.legDrivePercent,
    required this.logOddsZ,
    required this.patternBias,
    required this.confidence,
    required this.hasPowerFactor,
    required this.isSteepSlopeContext,
    this.topDrivers = const [],
    this.effectiveWeights = const {},
  });
}

class SessionPropulsionSummary {
  final double hipDrivePercent;
  final double legDrivePercent;
  final PropulsionPatternBias patternBias;
  final PropulsionConfidence confidence;
  final int evaluatedLapCount;
  final int totalIncludedLapCount;
  final bool hasPowerFactor;
  final int validRollingSampleCount;

  const SessionPropulsionSummary({
    required this.hipDrivePercent,
    required this.legDrivePercent,
    required this.patternBias,
    required this.confidence,
    required this.evaluatedLapCount,
    required this.totalIncludedLapCount,
    required this.hasPowerFactor,
    this.validRollingSampleCount = 0,
  });
}
```

#### 19.3.2 Pure-Dart Propulsion Engine (`lib/domain/services/propulsion_engine.dart`)
Stateless service (`const PropulsionEngine()`, **0 Flutter imports**) implementing §18.3 verbatim:

1. **Sensor Eligibility & Confidence (`resolveConfidence`)**:
   - Inspects `DetectedHardwareProfile` and actual active running samples (`s.stanceTimeMs != null && s.verticalOscillationMm != null && s.cadenceSpm != null && s.speedMs >= 1.80`).
   - If zero valid RD samples exist (or `!hardware.streams.hasStanceTime || !hardware.streams.hasVerticalOscillation` when stream flags are populated without actual RD samples): returns `PropulsionConfidence.unavailable` (**never** infers from Cadence alone).
   - If `hardware.placementConfidence == DetectedPlacementConfidence.assumedUnknownFallback` OR `hardware.inferredPlacementTier == SensorPlacementTier.tier4WristOnly` OR `hardware.inferredPlacementTier == null`: returns `PropulsionConfidence.estimatedWrist`.
   - Otherwise (`tier1PelvicCoM`, `tier2ThoracicStrap`, `tier3Footpod`): returns `PropulsionConfidence.high`.
2. **Core 5-Factor Evaluator (`evaluateUnit(...) -> PropulsionEstimate?`)**:
   - Exact §18.3.2–§18.3.3 equations:
     - Uphill grade credit: $g_+ = \max(0.0, \min(g, 10.0) - 1.5)$.
     - $s_1$ (`w1 = 0.30`): $\text{ORI}_{\text{eff}} = \max(0.0, \text{ORI} - 1.5 g_+)$, $s_1 = \text{clamp}((25.0 - \text{ORI}_{\text{eff}}) / 15.0, -2.0, 2.0)$.
     - $s_2$ (`w2 = 0.25`): $\text{VR}_{\text{neutral}} = \text{clamp}(10.4 - 0.85 v - 0.12 g_+, 5.8, 9.5)$, $s_{\text{vr}} = (\text{VR}_{\text{neutral}} - \text{VR}) / 1.2$, $s_{\text{vo}} = (10.0 - (\Delta y_{\text{cm}} / L_0)) / 1.8$, $s_2 = \text{clamp}(0.70 s_{\text{vr}} + 0.30 s_{\text{vo}}, -2.0, 2.0)$.
     - $s_3$ (`w3 = |g| > 8.0 ? 0.07 : 0.20`): $\tilde{k}_{\text{neutral}} = \text{clamp}(0.085 + 0.010 v, 0.105, 0.145) - 0.0025 g_+$, $s_3 = \text{clamp}((\tilde{k}_{\text{leg}} - \tilde{k}_{\text{neutral}}) / 0.022, -2.0, 2.0)$.
     - $s_4$ (`w4 = 0.15`): $t_{c,\text{neutral}} = (325.0 - 24.0 v)\sqrt{L_0 / 0.85} + 12.0 + 3.0 g_+$, $DF_{\text{neutral}} = \text{clamp}(85.5 - 3.0 v, 68.0, 79.0) + 0.70 g_+$, $s_4 = \text{clamp}(0.60(t_{c,\text{neutral}} - t_c)/16.0 + 0.40(DF_{\text{neutral}} - DF_{\text{step}})/4.5, -2.0, 2.0)$.
     - $s_5$ (`w5 = 0.10` iff $RE_{\text{GAP}} \ne \text{null}$ && finite && $> 0.1$, else `0.0`): $RE_{\text{neutral}} = \texttt{isStrydPower} ? 0.94 : 0.73$, $s_5 = \text{clamp}((RE_{\text{GAP}} - RE_{\text{neutral}}) / 0.06, -2.0, 2.0)$.
     - Exact renormalization $\hat{w}_j = w'_j / \sum w'_k$, log-odds $z_{\text{hip}} = \sum \hat{w}_j s_j$, logistic $P_{\text{hip}} = \text{clamp}(100.0 / (1.0 + e^{-1.40 z_{\text{hip}}}), 5.0, 95.0)$, $P_{\text{leg}} = 100.0 - P_{\text{hip}}$.
     - Driver Attribution (`includeDrivers: true` for laps, `false` for fast 1 Hz sample loop): sort available factors descending by $|c_j| = |\hat{w}_j s_j|$ (tie-break ascending by `factor.index`), filter $|c_j| \ge 0.04$ (ensuring at least 2 drivers, capped at 3), store physical observed values (`ori`, `vrPct`, `legStiffnessKNm`, `gctMs`, `reGap`).
3. **Per-Lap Evaluator (`evaluateSplitSummary`)**:
   - Returns `null` if `confidence == PropulsionConfidence.unavailable`, `!split.isRunningActiveLap`, or `split.activeRdSampleCount < 5`.
   - Calls `evaluateUnit(...)` directly on `SplitSummary` active aggregates (`gradePercent: hasValidElevationStream ? split.avgGradePercent : 0.0`).
4. **Session Summary Aggregator (`summarizeSession`)**:
   - Active-time-weighted mean across included laps having non-null `propulsion` (`weight = lap.activeRunningSec > 0 ? lap.activeRunningSec : lap.durationSec`).
   - Returns `null` when `confidence == PropulsionConfidence.unavailable` or `0` evaluated laps exist.
5. **30-Second Block-Clamped Rolling Track (`computeSamplePropulsionTracks`)**:
   - Computes raw per-sample `rawHipDrivePercent` on active running samples (`isRunningActive && speedMs >= 1.80` with complete RD fields; `gradePercent: hasValidElevationStream ? s.gradePercent : 0.0`).
   - Computes centered 30-second rolling mean `smoothedHipDrivePercent` strictly clamped to `segmentId` contiguous blocks (`|t_q - t_i| <= 15.0 s` over `elapsedSec`), emitting `sum / count` **iff `count >= 5` valid active RD samples** fall inside the window; otherwise `null`.

#### 19.3.3 Pipeline Wiring Across Existing Domain Models & Services

1. **`lib/domain/models/sample_point.dart`**:
   - Add `final double? rawHipDrivePercent;` and `final double? smoothedHipDrivePercent;`.
   - Preserve both fields inside `SamplePoint.copyWith(...)` (used by Work-Bout BFDI).
2. **`lib/domain/models/split_summary.dart`**:
   - Add `final int activeRdSampleCount;` (default `0`), `final LapTerrainCategory? terrainCategory;`, and `final PropulsionEstimate? propulsion;`.
   - Preserve all 3 fields inside `copyWithRunType(...)` and add lightweight `copyWithAnalysis({LapTerrainCategory? terrainCategory, PropulsionEstimate? propulsion})`.
3. **`lib/domain/models/analyzed_activity.dart`**:
   - Add `final SessionPropulsionSummary? propulsionSummary;` (`null` on TCX/no-RD runs).
4. **`lib/domain/models/lap_inspector_data.dart` & `lib/domain/services/lap_inspector_service.dart`**:
   - Add `final LapTerrainCategory? terrainCategory;` to `LapTerrainSummary`, populated via `LapTerrainCategory.fromAvgGradePercent(avgGradePercent, hasValidElevationStream: hasValidElevationStream)` so `LapInspectorHeader` renders universal font-safe terrain badges without duplicating elevation checks.
5. **`lib/domain/services/split_calculator.dart`**:
   - In `_aggregateChunk(...)`, count `activeRdSampleCount` (active samples with `speedMs >= 1.80` and finite non-null `stanceTimeMs`, `verticalOscillationMm`, `cadenceSpm`, `legStiffnessKNm`, `verticalRatioPercent`, `overstridingRiskIndex`). Standing laps emit `activeRdSampleCount: 0`.
6. **`lib/domain/services/activity_analyzer.dart`**:
   - Inject `PropulsionEngine _propulsionEngine = const PropulsionEngine()`.
   - Resolve `hasValidElevationStream` once from `prepared` (same canonical check as `LapTrackStreamAvailability.fromPrepared(prepared).hasValidElevationStream`).
   - After `_applyRollingAverages(initialSamples)`, run `_propulsionEngine.resolveConfidence(...)` and `_propulsionEngine.annotateSamplePropulsion(...)` (attaching `rawHipDrivePercent` and 30 s block-clamped `smoothedHipDrivePercent` to `samples` in a single $O(N)$ pass, zero impact on any existing field).
   - Annotate `includedLapSummaries` (and `autoSplits`) with dynamic `terrainCategory` and `propulsion` (`activeRdSampleCount >= 5`), then compute `propulsionSummary = _propulsionEngine.summarizeSession(...)` and attach to `AnalyzedActivity`.
   - **Zero** changes to `healthScores`, `kpiStatusZones`, `coachingStrengths`, or `coachingPrescriptions`.
7. **`lib/domain/models/explorer_metric.dart` & `lib/domain/services/explorer_track_service.dart`**:
   - Append `hipDrivePercent` as the 15th enum value in `ExplorerMetric` (at the end of Biomechanics & Spring-Mass; `unit: '%'`, `minAxisSpan: 100.0`, `isInvertedAxis: false`, `requiresElevation: false`).
   - In `resolveAvailability`: for `hipDrivePercent`, require `activity.propulsionSummary != null` AND count of active samples with finite `s.smoothedHipDrivePercent != null` is `>= 2`; otherwise mark `isAvailable: false, missingElevation: false`.
   - In `resolveSeriesValues`: for `hipDrivePercent`, emit `s.smoothedHipDrivePercent` when `useSmoothed == true` and `s.rawHipDrivePercent` when `useSmoothed == false` (no extra on-the-fly 15s smoothing).
   - In `computeAxisBounds`: for `hipDrivePercent`, always return fixed global bounds `ExplorerAxisBounds(min: 0.0, max: 100.0, range: 100.0, isInverted: false, showSymmetryRef50: true, showZeroRef: false)`.
   - In `formatAxisTick`: return `'${value.round()}%'`. In `formatValue`: return `'Hip ${hip}% / Leg ${100 - hip}%'`.
8. **`lib/domain/services/split_tooltip_builder.dart` & `lib/domain/services/chart_reading_guide_builder.dart`**:
   - Append column `#19` (`columnIndex: 18`, `shortHeaderLabel: isIt ? 'ANCA/GAMBA' : 'HIP/LEG'`) to `SplitTooltipBuilder.buildAllTooltips(...)` with the 3 mandatory §5.6 / §18.3.6 scientific sections (What It Is, Running Impact, Target/Interpretation noting informational proxy & zero Health Score effect). Falls through `default:` in `_decoratePerLapTooltip` (intensity-invariant).
   - Add `case 'chart8_propulsion':` (`TIER 3 • CHART 8`) to `ChartReadingGuideBuilder.buildGuide(...)` with full bilingual explanation, `Hip`/`Leg` mechanics, `50%` midline, `║` discontinuity seams, confidence tiers, and explicit non-EMG disclaimer. Update `chart1_explorer` (mention `Hip Drive %` / `Spinta Anca %` 15th track) and `chart7b_splits_table` (`19`/`20` columns + `HIP/LEG` / `ANCA/GAMBA`).

---

### 19.4 UI Component Architecture (`US-81` & `US-83`)

#### 19.4.1 Upgraded Lap Editor Modal & Draft Controller (`US-81`)

1. **`lib/ui/header/lap_editor/lap_editor_draft_controller.dart`**:
   - Add fields & getters:
     - `late final bool hasValidElevationStream = LapTrackStreamAvailability.fromPrepared(prepared).hasValidElevationStream;`
     - `String? _infoBannerMessage;` + `String? get infoBannerMessage => _infoBannerMessage;` + `void clearInfoBanner()`.
     - `int _elevationEnsureRevision = 0;` + `int get elevationEnsureRevision => _elevationEnsureRevision;`.
     - `Map<int, double> _draftLapAvgGrades = const {};` (computed in `_recomputeMemoized()` from `prepared.fullCleanedRecords` using `owners`).
     - `double? avgGradePercentFor(int lapIndex) => _draftLapAvgGrades[lapIndex];`
     - `LapTerrainCategory? terrainCategoryFor(int lapIndex) => LapTerrainCategory.fromAvgGradePercent(_draftLapAvgGrades[lapIndex], hasValidElevationStream: hasValidElevationStream);`
     - `bool get isAlreadySingleUnstructuredLap => _draftLaps.length == 1 && _draftLaps.first.startDistanceM <= 1e-6 && (_draftLaps.first.endDistanceM - rawTotalDistanceM).abs() <= 0.05 && PhaseFilterGroup.fromLapPhase(_draftLaps.first.phase) == PhaseFilterGroup.unstructured && !isFiltered;`
   - **Auto-Dismiss Discipline**: Clear `_infoBannerMessage = null` at the start of every subsequent draft mutation (`togglePhaseFilter`, `toggleLapInclusion`, `selectAllLaps`, `selectActiveOnly`, `resetToFitLaps`, `resetToAuto1Km`, `splitLapAt`, `moveLapBoundary`, `removeLapBoundary`, `updateLapPhase`, `updateLapRunType`, `resetAllLapRunTypesToAuto`, `setSelectedLapDistanceM`, `setSelectedLapDurationSec`).
   - **`clearToSingleLap()`**:
     - No-op if `isAlreadySingleUnstructuredLap`.
     - Calls `activityAnalyzer.lapEditor.collapseToSingleLap(rawTotalDistanceM: prepared.rawTotalDistanceM)`.
     - Sets `_draftSource = LapSource.custom`, `_draftFilterState = const LapFilterState(selectedPhases: {PhaseFilterGroup.unstructured})`, `_lapRunTypeTouched = false`, `_guardrailReason = null`, `_infoBannerMessage = null`, `_selectedLapIndex = 1`, and `_commitDraftMutation()`.
   - **`autoSplitByTerrainGrade()` -> `GradeAutoSplitResult`**:
     - Calls `activityAnalyzer.lapEditor.autoSplitByTerrainGrade(fullCleaned: prepared.fullCleanedRecords, rawTotalDistanceM: prepared.rawTotalDistanceM, hasValidElevationStream: hasValidElevationStream)`.
     - On `noElevationStream`: no-op (button is disabled in UI).
     - On `flatCourseNoTransitions`: **DO NOT mutate `_draftLaps`, `_draftSource`, or `_draftFilterState`!** Set `_guardrailReason = null`, `_infoBannerMessage = AppStrings.of(locale).lapEditorAutoGradeFlatNotice`, call `notifyListeners()`, and return result.
     - On `created`: set `_draftLaps = List.unmodifiable(result.laps)`, `_draftSource = LapSource.custom`, `_draftFilterState = const LapFilterState(selectedPhases: {PhaseFilterGroup.unstructured})`, `_lapRunTypeTouched = false`, `_guardrailReason = null`, `_selectedLapIndex = 1`, `_elevationEnsureRevision++`, `_infoBannerMessage = AppStrings.of(locale).lapEditorAutoGradeApplied(result.laps.length)`, and `_commitDraftMutation()`.

2. **`lib/ui/header/lap_editor_track.dart`**:
   - Add optional `final int ensureElevationRevision;` (default `0`).
   - In `didUpdateWidget`, when `widget.ensureElevationRevision != oldWidget.ensureElevationRevision && _availability.hasValidElevationStream && !_toggles.showElevation`, set `_toggles = _toggles.copyWith(showElevation: true)` so the Elevation trace is immediately visible after `Split by Grade`.

3. **`lib/ui/header/lap_editor/lap_phase_map_editor_modal.dart`**:
   - **2-Row Desktop Sticky Header** (`_buildToolbarAndPhaseChips`):
     - **Row 1**: `phase_filter_chips_bar` (`Wrap` of all phase chips — full width, zero crowding at `1024–1180 px`).
     - **Row 2** (`SizedBox(height: 6)` below Row 1): Compact `Wrap` starting with `${s.lapModalLapsSectionLabel}:` (`Laps:` / `Lap:`), followed by:
       1. `lap_modal_fit_btn` (`FIT Laps` / `TCX Laps`, conditional on `_draft.hasFitLaps`)
       2. `lap_modal_auto1km_btn` (`Auto 1 km`)
       3. `lap_modal_clear_all_btn` (`Single Lap` / `Lap Unico`, `Icons.layers_clear_outlined`, disabled with tooltip `s.lapEditorAlreadySingleLapTooltip` when `_draft.isAlreadySingleUnstructuredLap`)
       4. `lap_modal_auto_grade_btn` (`Split by Grade` / `Lap per Pendenza`, `Icons.terrain_outlined`, disabled at `opacity: 0.42` with tooltip `s.lapEditorAutoGradeNoElevationTooltip` when `!_draft.hasValidElevationStream`)
       5. Existing conditional quick-filter buttons (`lap_modal_active_only_btn`, `lap_modal_all_laps_btn`, `lap_modal_reset_run_types_btn`).
     - **Mobile / Compact Body**: Identical 2-section vertical stack inside `_buildCompactBody` with wrap-safe `minHeight: 32` buttons and zero overflow at `375×812` / `390×844` in `EN` and `IT`.
   - **Non-Blocking Inline Info Banner (`lap_modal_info_banner`)**:
     - Rendered in both desktop sticky header and compact body whenever `_draft.infoBannerMessage != null`, styled with subtle cyan/amber info surface (`LabTheme.primaryCyan.withOpacity(0.14)` border `0.55`, `Icons.info_outline`), message text, and close button (`lap_modal_info_banner_close_btn`) calling `_draft.clearInfoBanner`.

4. **Shared Font-Safe Terrain Slope Badge (`lib/ui/common/terrain_slope_badge.dart`)**:
   - Small reusable widget accepting `LapTerrainCategory category`, `AppLocale locale`, `double? avgGradePercent`, and `bool compact = false`.
   - Renders strictly Material `Icon` + localized label (+ optional signed avg grade):
     - `climb` $\rightarrow$ `Icons.trending_up`, `#F59E0B` (Amber), `Climb` / `Salita`
     - `flat` $\rightarrow$ `Icons.trending_flat`, `#94A3B8` (Slate), `Flat` / `Piano`
     - `descent` $\rightarrow$ `Icons.trending_down`, `#38BDF8` (Sky), `Descent` / `Discesa`
   - Mounted in:
     - `LapActionBottomSheet` header identity `Wrap` (`ValueKey('lap_sheet_terrain_badge')`)
     - `LapInspectorHeader` identity `Wrap` (`ValueKey('lap_inspector_terrain_badge')`)
     - `HipVsLegPropulsionChart` hover readout strip (`ValueKey('chart8_readout_terrain_badge')`).

#### 19.4.2 Tier 3 — Chart 8 (`lib/ui/tier3_correlations/hip_vs_leg_propulsion_chart.dart`)

- **Placement in `lib/ui/dashboard_screen.dart`**: Inserted inside Tier 3 immediately after `GctAsymmetryChart` (preserving exact Chart 1–7B numbering; badged **`TIER 3 • CHART 8`**).
- **No-RD Graceful Fallback**: When `activity.propulsionSummary == null` (e.g., TCX `25136401457.zip`), renders `SectionCard(..., tierBadge: 'TIER 3 • CHART 8', readingGuide: guide)` wrapping `TelemetryUnavailableCard(chartId: 'chart8_propulsion', locale: locale, missingStreams: const ['GCT', 'Vertical Oscillation'])`.
- **Top Run-Wide Summary Split Bar (`ValueKey('chart8_summary_bar')`)**:
  - Header row (responsive `Wrap` on mobile) displaying:
    - `Hip-Driven {X}%` (`#14B8A6` Teal, bold) vs. `Leg-Driven {Y}%` (`#F59E0B` Amber, bold) where `X = summary.hipDrivePercent.round()`, `Y = 100 - X`.
    - Dominant pattern bias pill (`ValueKey('chart8_pattern_bias_pill')`: `Hip-Driven` / `Balanced / Hybrid` / `Leg-Driven`).
    - Confidence chip (`ValueKey('chart8_confidence_badge')`: `High Confidence (CoM / RD Sensor)` in subtle emerald/teal or `Estimated (Wrist RD)` in subtle amber).
  - Smooth horizontal 100% split bar (`height: 12`, rounded corners) with Teal left fill (`hipDrivePercent / 100`) and Amber right fill (`legDrivePercent / 100`) plus a crisp white `50%` center tick mark.
- **Per-Lap 100% Stacked Column Canvas (`_HipLegBarPainter`)**:
  - Mirrors `GctAsymmetryChart`'s exact gesture & zoom architecture: `ChartZoomToolbar(keyPrefix: 'chart8', ...)` + `ChartZoomViewport1D` (`1.0×–10.0×`) + `ZoomedBarProjection` + `AdaptiveLapLabels` + `DiscontinuityPainter` (`║` seams where `curIdx > prevIdx + 1`) + `ChartZoomViewportBar`.
  - Fixed Y-axis `0%–100%` (`0%`, `50%`, `100%` ASCII ticks) with a crisp horizontal dashed **`50%` equilibrium midline**.
  - Each included lap column renders bottom **Hip-Driven %** (`#14B8A6` Teal) + top **Leg-Driven %** (`#F59E0B` Amber), highlighted border on hovered column. Standing/zero-RD laps (`split.propulsion == null`) render a slim muted dashed placeholder bar with ASCII `N/A` label (never crashing).
- **Interactive Hover / Tap Readout (`ValueKey('chart8_hover_readout')`)**:
  - Uses `ChartHoverReadoutBar` for the primary metric tokens (`Lap L{k}`, `Hip {X}%`, `Leg {Y}%`, dominant pattern label, optional `Avg Grade`), augmented seamlessly with a compact secondary `Wrap` (visible when hovering an evaluated lap) displaying:
    - Font-safe `TerrainSlopeBadge` (Material `Icon`) when `split.terrainCategory != null`;
    - **Top 2–3 Biomechanical Drivers** (`s.propulsionDriversHeading`) rendered as compact Teal (`hip`) / Amber (`leg`) chips formatted via `AppStrings.propulsionDriverTag(driver)`;
    - Conditional Amber steep-slope pill (`s.propulsionSteepSlopeNote`) when `propulsion.isSteepSlopeContext == true`.
- **Transparent Disclaimer Footer (`ValueKey('chart8_disclaimer_footer')`)**:
  - Subtle muted `Icons.info_outline` + `s.propulsionDisclaimer` (`"Biomechanical likelihood estimated from Running Dynamics kinematics (not direct EMG or 3D joint angles)."`).

#### 19.4.3 Tier 2 — Chart 1 Track #15 (`lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`)

- Add `ExplorerMetric.hipDrivePercent => const Color(0xFF14B8A6)` to `explorerMetricColor(...)`.
- Because `SynchronizedExplorerChart` iterates `ExplorerMetric.values`, the 15th chip (`ValueKey('chart1_track_chip_hipDrivePercent')`, label `Hip Drive %` / `Spinta Anca %`) automatically appends to the end of `chart1_track_chips_wrap` (single-track economy; no mirror `Leg Drive %` chip) and disables automatically (`opacity: 0.38`, tooltip `s.propulsionNoRdMsg`) on TCX/no-RD files.
- Fixed `[0, 100%]` Y-axis with `showSymmetryRef50: true` automatically draws the dashed `50.0%` reference line and `50.0%` pill in `#14B8A6` Teal on whichever Y-axis side (`left` or `right`) holds `hipDrivePercent`.
- In `_buildScrubReadoutStrip`, format `ExplorerMetric.hipDrivePercent` via `s.propulsionScrubReadout(val)` (`Hip 71% / Leg 29%` in `EN`, `Anca 71% / Gamba 29%` in `IT`).

#### 19.4.4 Tier 4 — Compact Sticky `HIP/LEG` Column (`lib/ui/tier4_splits/splits_heatmap_table.dart`)

- Append `98.0` (`// 19. HIP/LEG`) to `kMetricColWidths` directly after `ORI` (`64.0`), updating `kTotalMetricsWidth = 1376.0` (`totalMetricsWidth(false) == 1384.0`, `totalMetricsWidth(true) == 1450.0`). Both `SliverSplitsHeatmapTable`'s `_StickySplitsHeaderDelegate` and `SplitsHeatmapTable` consume `metricColWidths` & `totalMetricsWidth` from `_SplitsHeatmapTableMixin`, guaranteeing `0.0 px` horizontal drift.
- Cell renderer `_buildPropulsionCell(SplitSummary sp, AppStrings s, AppLocale locale)`:
  - When `sp.propulsion == null` (standing rest lap or TCX/no-RD): renders `_mutedDashCell()` (`—`).
  - When non-null: computes integer `hip = p.hipDrivePercent.round()`, `leg = 100 - hip`; displays dominant compact monospace value (`'$hip% ${s.propulsionHipShort}'` when `hip >= 50` else `'$leg% ${s.propulsionLegShort}'` — e.g. `68% H` / `66% L` in `EN`, `68% A` / `66% G` in `IT`).
  - **Non-Punitive Informational Tinting**:
    - `hipDrivePercent >= 58.0` (`hipDriven`): background `Color(0xFF14B8A6).withOpacity(0.12)`, text `Color(0xFF2DD4BF)`.
    - `42.0 < hipDrivePercent < 58.0` (`balanced`): transparent background, text `LabTheme.textSecondary`.
    - `hipDrivePercent <= 42.0` (`legDriven`): background `Color(0xFFF59E0B).withOpacity(0.12)`, text `Color(0xFFFBBF24)`.
    - **Never** uses red `Action Needed` styling.
  - Wrap cell in a lightweight Flutter `Tooltip` displaying full `Hip {X}% / Leg {Y}%` + pattern bias + comma-joined top drivers.

#### 19.4.5 Bilingual Localization (`lib/l10n/app_strings.dart`)

Implement 100% of PRD §19.4 / Domain Guidelines §18.4.2 keys in `EN` and `IT`, plus deterministic helpers:
- `terrainTagLabel(LapTerrainCategory category)`
- `propulsionBiasLabel(PropulsionPatternBias bias)`
- `propulsionConfidenceLabel(PropulsionConfidence confidence)`
- `propulsionDriverTag(PropulsionDriver driver)` (exact §18.3.4 `EN`/`IT` templates with observed values formatted: ORI 0 dec, VR 1 dec, `k_leg` 1 dec, GCT 0 dec, RE 2 dec)
- `propulsionScrubReadout(double? hipPct)` (`Hip 71% / Leg 29%` / `Anca 71% / Gamba 29%`)
- `explorerTrackLabel(ExplorerMetric.hipDrivePercent)` $\rightarrow$ `Hip Drive %` / `Spinta Anca %`.

---

### 19.5 Verification, Diagnostic Audit & Visual Evidence Architecture (`US-84`)

1. **Pure-Dart Unit & Counter-Tests**:
   - `test/unit/sprint15_smart_lap_division_test.dart`: `collapseToSingleLap` (29→1 conservation `<= 0.01 m`, `LapPhase.unknown`, `manualRunType == null`, idempotence); `autoSplitByTerrainGrade` on `24915433799.zip` (multi-lap climb/flat/descent partition, `>= 50 m` floor, `>= 250 m` & `>= 6 m` net gain on hills, exact distance conservation); non-destructive Flat-Course Guard on `25271317917.zip` & `25136401457.zip`; Indoor null-elevation guard (`noElevationStream`, `terrainCategory == null`); Synthetic sawtooth/brief-bench `< 150 m` bridging (Pass 1 & 3), `< 250 m` / `< 6 m` micro-bump absorption (Pass 2), `< 150 m` leading/trailing sliver absorption (Pass 4), `50 m` interior floor; dynamic `LapTerrainCategory` boundaries (`+1.5%`, `-1.5%`).
   - `test/unit/sprint15_propulsion_engine_test.dart`: Exact §18.3 equations & bounds `[5%, 95%]`; tri-fixture real calibration (`24915433799.zip` session mean `60–68% Hip`, cold-start L1–2 `< 50%` vs. settled L16–24 `~68–76%`, non-penalized uphill L8 `~58–65%`; `25271317917.zip` `Active`-Only overstriding dip L4/L6 + L8 recovery; `25136401457.zip` TCX strict `null`); Grade Confounder Counter-Test (`0%` vs. `+4.0%` uphill with `+12 ms` GCT & `+2.8%` DF $\implies |\Delta P_{\text{hip}}| \le 5\text{ pp}$); No-Power 4-factor renormalization (`sum == 1.0`, zero NaNs); Steep-Slope Guard (`+10%` grade $\implies w'_3 = 0.07$ pre-norm, `isSteepSlopeContext == true`); Wrist-Only RD `estimatedWrist` tier; 30 s block-clamped rolling `segmentId` zero-bleed & `>= 5` sample guard; deterministic Top 2–3 driver ranking; `ExplorerTrackService` Track #15 (`[0, 100]`, `showSymmetryRef50 == true`, TCX disabled); **`LlmPromptExporter` Zero-Derived-Leak regression check** confirming zero Sprint 15 propulsion strings appear in exported prompts.
2. **4-Viewport Docker Widget & Regression Suite (`test/widget/sprint15_widget_test.dart`)**:
   - Viewports `375×812`, `812×375`, `768×1024`, `1440×900` in both `EN` and `IT` with zero `RenderFlex` overflows.
   - Verifies 2-row Lap Editor toolbar, `Single Lap` disable/reversibility, `Split by Grade` elevation-trace auto-enable + applied banner + flat-course non-destructive banner + indoor disabled state, Material-icon terrain badges; Chart 8 stacked columns, `50%` line, `║` seams, zoom, hover drivers, and TCX `TelemetryUnavailableCard`; Chart 1 15-chip bar (`Hip Drive %` + `Grade`/`HR`, `50%` line, scrub readout, TCX disabled); Tier 4 sticky `HIP/LEG` column sync (`0.0 px` drift) & non-punitive tinting; strict Tier 1 invariance (`16` KPI cards, untouched scores/coach).
3. **Expanded Diagnostic Report (`lib/domain/services/diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart`)**:
   - Append `sprint15SmartLapsAndPropulsion` to `diagnostic-report.json` and Section `## 16.` to `diagnostic-report.md` auditing: Sprint 1–14 tri-fixture Tier 1 & Coach invariance (`84/100`, `71/100`, `83/100`), Feature 1 (`Single Lap` & `Split by Grade` on `24915433799.zip`, Flat-Course Guard on `25271317917.zip` & `25136401457.zip`, synthetic sawtooth/indoor guards), Feature 2 across all 3 fixtures + synthetic counter-tests (grade confounder, no-power, steep-slope, wrist-RD, `segmentId` isolation).
4. **Sprint 15 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/68`–`72`, `test/goldens/dashboard_screenshots_test.dart`)**:
   - `68-sprint15-lap-editor-auto-grade-and-single-lap-desktop.png` (`1440×900`)
   - `69-sprint15-tier3-chart8-hip-vs-leg-and-drivers-desktop.png` (`1440×900`)
   - `70-sprint15-chart1-hip-drive-track-and-tier4-col-desktop.png` (`1440×900`)
   - `71-sprint15-italian-tcx-guards-and-flat-notice-desktop.png` (`1440×900`)
   - `72-sprint15-mobile-portrait-lap-editor-and-chart8.png` (`390×844`)

---

### 19.6 Post-Sprint 15 UI Invariants & Tier 4 `GRADE` Terrain Icon

1. **Zero-Flicker Hover & Layout-Invariance Architecture (All Interactive Charts)**:
   - Every interactive chart widget must guarantee `tester.getRect(plotCanvas)` invariance across idle, hovered (including near the top edge of the canvas), and exited pointer states.
   - Above-canvas readout strips (`ChartHoverReadoutBar`, `LapElevationOverlayChart` scrub bar) must retain fixed desktop height between idle and active states.
   - In `HipVsLegPropulsionChart` (`TIER 3 • CHART 8`), `_buildHoverDetailsStrip` is permanently mounted **below** `ChartZoomViewportBar` inside `chart8_drivers_slot` (`minHeight: 36.0`) with a muted idle placeholder (`${s.propulsionDriversHeading}: —`) and active `chart8_drivers_strip` content on hover/tap.
   - Enforced by automated desktop mouse-hover regression assertions in `test/widget/tier3_hover_and_kpi_chips_test.dart`.
2. **Tier 4 `GRADE` Column Terrain Slope Icon (`lib/ui/tier4_splits/splits_heatmap_table.dart`)**:
   - Widen `GRADE` column (`kMetricColWidths[3]`) from `76.0` to `84.0` (`kTotalMetricsWidth: 1384.0`) to accommodate the icon + signed percentage without truncation across all viewports.
   - Render `_buildGradeCell(sp, s, lapIdx)` reusing `TerrainSlopeBadge.iconFor(terrain)` (`Icons.trending_up` / `Icons.trending_flat` / `Icons.trending_down`) and `TerrainSlopeBadge.colorFor(terrain)` (Amber for climb, Slate for flat, Cyan for descent) with subtle `0.12` non-punitive pill tint on climb/descent, tabular figures, localized `Tooltip`, and plain grade text fallback when `sp.terrainCategory == null` (indoor/no-elevation runs).


---

## 20. Sprint 16 (`RunAnalyzer v1.15`) Architecture — 5-Stage `TP-PLA` Topographic Auto-Lapping, Contextual Granularity Banner & Universal 5-Tier Terrain Classification (`US-85` – `US-88`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-85` (Pure-Dart 5-stage `TP-PLA` topographic auto-lapping engine, `GradeSplitGranularity` / `GradeSplitConfig`, and 5-tier dual-criteria `LapTerrainCategory`), `US-86` (Contextual post-split `Macro | Balanced | Detailed` granularity banner in `LapPhaseMapEditorModal` + `LapEditorDraftController`, zero idle Row 2 toolbar clutter, and universal 5-tier font-safe Material-icon badges across all 4 UI surfaces), `US-87` (Sprint 16 Diagnostic Report §17 extension + 100% Sprint 1–15 invariance), `US-88` (Sprint 16 `EN`/`IT` localization, 4-viewport Docker regression suite, refreshed Golden PNG `68` & new Golden PNGs `73`–`75`).

---

### 20.1 Architectural Philosophy, Invariance & Non-Negotiable Constraints

1. **Zero New `pubspec.yaml` Dependencies**: Remains strictly `flutter` + `archive`. Gaussian convolution, 1D topological persistence, and constrained vertical-residual RDP are implemented in pure Dart (`dart:math`).
2. **Strict Pure-Dart Domain Isolation**: `0` Flutter imports inside `lib/domain/`. All topographic segmentation, preset configuration, and 5-tier terrain classification execute deterministically in pure Dart (`< 2 ms` for a `50 km` run on Dart VM & Flutter Web JS/WASM).
3. **100% Dockerized Execution**: All static analysis (`./scripts/analyze.sh`), unit/counter/widget tests (`./scripts/test.sh`), diagnostic exports, and Golden PNGs (`./scripts/generate-reports.sh`) run strictly inside Docker.
4. **KISS / YAGNI + Strategic Foresight**:
   - *KISS*: Keep the Row 2 Lap Editor toolbar strictly untouched (`FIT/TCX Laps`, `Auto 1 km`, `Single Lap`, `Split by Grade`); 1-click `Split by Grade` runs `Balanced` immediately with zero modal dialogs or raw numeric sliders.
   - *Strategic Foresight*: Encapsulate all 9 §19.2 parameters in an immutable `GradeSplitConfig` value object and expose `GradeSplitGranularity` (`macro`, `balanced`, `detailed`) as an optional named parameter on `LapEditorService.autoSplitByTerrainGrade(...)` so both the contextual post-split banner and future presets share one pure-Dart contract.
5. **Strict Zero-Touch Invariance List (Sprint 1–15 Analytical Parity)**:
   - **Zero** modifications to `SignalCleaner`, `BiomechanicsEngine`, `ThresholdEvaluator`, `DurabilityEngine`, `RunTypeDetector`, `VirtualCoach`, `PropulsionEngine`, `LlmPromptExporter`, `HealthScorePanel`, `KpiCardsGrid`, `VirtualCoachPanel`, `TopControlBar`, `ActivityBanner`, or `AppController` core scoring pipelines.
   - Re-confirm exact baseline parity across all 3 real fixtures:
     - `24915433799.zip` (`29/29`): **`84 / 100`** (`81/85/84/86`), `0` coach prescriptions, Propulsion `62.43% Hip / 37.57% Leg`.
     - `25271317917.zip` (`Active`-Only `L2, L4, L6, L8`): **`71 / 100`**, `6.38 km`, Propulsion `31.37% Hip`.
     - `25136401457.zip` (TCX `27/27`): **`83 / 100`** (`2/4` pillars), Propulsion `null`.
     - Sprint 14 LLM Export: `0` derived leaks, `0` privacy leaks.

---

### 20.2 Pure-Dart Domain Models & 5-Tier `LapTerrainCategory` (`US-85`)

#### 20.2.1 Universal 5-Tier Dual-Criteria `LapTerrainCategory` (`lib/domain/models/editable_lap.dart`)

Replace the Sprint 15 3-value `LapTerrainCategory` with the §19.3 5-tier dual-criteria taxonomy (0 Flutter imports):

```dart
/// Universal 5-tier dual-criteria terrain slope classification (§19.3).
enum LapTerrainCategory {
  steepClimb,
  gentleClimb,
  flat,
  gentleDescent,
  steepDescent;

  bool get isClimb => this == steepClimb || this == gentleClimb;
  bool get isDescent => this == steepDescent || this == gentleDescent;
  bool get isFlat => this == flat;

  /// Pure-ASCII prefix for headless-safe CustomPainter / TextPainter canvases (§19.3).
  String get asciiPrefix {
    switch (this) {
      case LapTerrainCategory.steepClimb:
        return '++';
      case LapTerrainCategory.gentleClimb:
        return '+';
      case LapTerrainCategory.flat:
        return '=';
      case LapTerrainCategory.gentleDescent:
        return '-';
      case LapTerrainCategory.steepDescent:
        return '--';
    }
  }

  /// Convenience static forwarder to [classifyLapTerrainCategory].
  static LapTerrainCategory? classify({
    required double? avgGradePercent,
    required double distanceM,
    required bool hasValidElevationStream,
  }) =>
      classifyLapTerrainCategory(
        avgGradePercent: avgGradePercent,
        distanceM: distanceM,
        hasValidElevationStream: hasValidElevationStream,
      );
}

/// Evaluates the exact §19.3 5-tier dual-criteria terrain taxonomy using mean
/// grade (%) and sign-consistent net elevation displacement
/// `deltaZNetM = (avgGradePercent * distanceM) / 100.0`.
LapTerrainCategory? classifyLapTerrainCategory({
  required double? avgGradePercent,
  required double distanceM,
  required bool hasValidElevationStream,
}) {
  if (!hasValidElevationStream ||
      avgGradePercent == null ||
      !avgGradePercent.isFinite ||
      !distanceM.isFinite ||
      distanceM <= 0.0) {
    return null;
  }
  final deltaZNetM = (avgGradePercent * distanceM) / 100.0;
  if (avgGradePercent >= 3.0 && deltaZNetM >= 4.0) {
    return LapTerrainCategory.steepClimb;
  }
  if ((avgGradePercent >= 1.5 && deltaZNetM >= 4.0) ||
      (avgGradePercent >= 0.5 && deltaZNetM >= 10.0)) {
    return LapTerrainCategory.gentleClimb;
  }
  if (avgGradePercent <= -3.0 && deltaZNetM <= -4.0) {
    return LapTerrainCategory.steepDescent;
  }
  if ((avgGradePercent <= -1.5 && deltaZNetM <= -4.0) ||
      (avgGradePercent <= -0.5 && deltaZNetM <= -10.0)) {
    return LapTerrainCategory.gentleDescent;
  }
  return LapTerrainCategory.flat;
}
```

#### 20.2.2 Complete Callsite Audit for `classifyLapTerrainCategory` (All 4 Production Callsites)

Every production callsite of Sprint 15's `LapTerrainCategory.fromAvgGradePercent` MUST be updated to pass `distanceM` cleanly:

1. `lib/domain/services/activity_analyzer.dart` (`includedLapSummaries`, line ~384):
   `classifyLapTerrainCategory(avgGradePercent: withRunType.avgGradePercent, distanceM: withRunType.distanceM, hasValidElevationStream: hasValidElevationStream)`
2. `lib/domain/services/activity_analyzer.dart` (`autoSplits`, line ~419):
   `classifyLapTerrainCategory(avgGradePercent: sp.avgGradePercent, distanceM: sp.distanceM, hasValidElevationStream: hasValidElevationStream)`
3. `lib/domain/services/lap_inspector_service.dart` (`_buildTerrainSummary`, line ~659):
   `classifyLapTerrainCategory(avgGradePercent: resolvedAvgGrade, distanceM: selectedLap.distanceM, hasValidElevationStream: hasValidElevationStream)`
4. `lib/ui/header/lap_editor/lap_editor_draft_controller.dart` (`terrainCategoryFor(int lapIndex)`, line ~120):
   Resolve `lap.distanceM` for `lapIndex` from `_draftLaps` and call `classifyLapTerrainCategory(avgGradePercent: _draftLapAvgGrades[lapIndex], distanceM: lap.distanceM, hasValidElevationStream: hasValidElevationStream)` (returns `null` if `lapIndex` not found).

#### 20.2.3 `GradeSplitGranularity`, `GradeSplitConfig` & Upgraded `GradeAutoSplitResult` (`lib/domain/services/lap_editor_service.dart`)

Add the immutable preset models directly alongside `GradeAutoSplitStatus` and `GradeAutoSplitResult` (strictly 0 Flutter imports):

```dart
/// Contextual granularity presets for the 5-Stage TP-PLA engine (§19.2).
enum GradeSplitGranularity {
  macro,
  balanced,
  detailed,
}

/// Immutable parameter bundle encapsulating all 9 §19.2 TP-PLA constants.
class GradeSplitConfig {
  final GradeSplitGranularity granularity;
  final double alpha;                     // Adaptive span ratio
  final double prominenceFloorM;          // P_min (m)
  final double prominenceCapM;            // P_max (m)
  final double kneeResidualFactor;        // E_knee = kneeResidualFactor * eps_z
  final double minLegLengthM;             // L_min (m)
  final double flatToSlopeGradeDeltaPct;  // Delta g_flatToSlope (%)
  final double sameSignGradeDeltaPct;     // Delta g_sameSign (%)
  final double sameSignMergeGradeDeltaPct;// Delta g_merge (%)
  final double tailSliverMaxDistanceM;    // L_tail (m)

  const GradeSplitConfig({
    required this.granularity,
    required this.alpha,
    required this.prominenceFloorM,
    required this.prominenceCapM,
    required this.kneeResidualFactor,
    required this.minLegLengthM,
    required this.flatToSlopeGradeDeltaPct,
    required this.sameSignGradeDeltaPct,
    required this.sameSignMergeGradeDeltaPct,
    required this.tailSliverMaxDistanceM,
  });

  static const GradeSplitConfig macro = GradeSplitConfig(
    granularity: GradeSplitGranularity.macro,
    alpha: 0.18,
    prominenceFloorM: 15.0,
    prominenceCapM: 40.0,
    kneeResidualFactor: 1.25,
    minLegLengthM: 400.0,
    flatToSlopeGradeDeltaPct: 1.0,
    sameSignGradeDeltaPct: 2.0,
    sameSignMergeGradeDeltaPct: 1.5,
    tailSliverMaxDistanceM: 300.0,
  );

  static const GradeSplitConfig balanced = GradeSplitConfig(
    granularity: GradeSplitGranularity.balanced,
    alpha: 0.10,
    prominenceFloorM: 8.0,
    prominenceCapM: 25.0,
    kneeResidualFactor: 1.00,
    minLegLengthM: 250.0,
    flatToSlopeGradeDeltaPct: 0.8,
    sameSignGradeDeltaPct: 1.4,
    sameSignMergeGradeDeltaPct: 1.0,
    tailSliverMaxDistanceM: 200.0,
  );

  static const GradeSplitConfig detailed = GradeSplitConfig(
    granularity: GradeSplitGranularity.detailed,
    alpha: 0.06,
    prominenceFloorM: 5.0,
    prominenceCapM: 15.0,
    kneeResidualFactor: 0.85,
    minLegLengthM: 150.0,
    flatToSlopeGradeDeltaPct: 0.6,
    sameSignGradeDeltaPct: 1.0,
    sameSignMergeGradeDeltaPct: 0.7,
    tailSliverMaxDistanceM: 120.0,
  );

  static GradeSplitConfig forGranularity(GradeSplitGranularity g) {
    switch (g) {
      case GradeSplitGranularity.macro:
        return macro;
      case GradeSplitGranularity.balanced:
        return balanced;
      case GradeSplitGranularity.detailed:
        return detailed;
    }
  }
}

/// Typed result emitted by [LapEditorService.autoSplitByTerrainGrade].
class GradeAutoSplitResult {
  final GradeAutoSplitStatus status;
  final GradeSplitGranularity granularity;
  final List<EditableLap> laps;
  final int steepClimbCount;
  final int gentleClimbCount;
  final int flatCount;
  final int gentleDescentCount;
  final int steepDescentCount;
  final double rawElevationRangeM;
  final double smoothElevationRangeM;

  const GradeAutoSplitResult({
    required this.status,
    this.granularity = GradeSplitGranularity.balanced,
    required this.laps,
    this.steepClimbCount = 0,
    this.gentleClimbCount = 0,
    this.flatCount = 0,
    this.gentleDescentCount = 0,
    this.steepDescentCount = 0,
    this.rawElevationRangeM = 0.0,
    this.smoothElevationRangeM = 0.0,
  });

  bool get didCreateLaps => status == GradeAutoSplitStatus.created;
  int get climbCount => steepClimbCount + gentleClimbCount;
  int get descentCount => steepDescentCount + gentleDescentCount;
}
```

---

### 20.3 Clean 5-Stage `TP-PLA` Implementation Layout (`lib/domain/services/lap_editor_service.dart`)

Replace the Sprint 15 Schmitt-trigger FSM constants & helpers (`_SlopeState`, `_SlopeSegment`, `_computeMacroGrades`, `_classifySlopeHysteresis`, `_bridgeBriefBenches`, `_absorbSubThresholdBumps`, `_mergeBoundarySliversAndFloor`) cleanly with modular, single-responsibility private helpers (each `< 55` lines, strictly deterministic):

- **Class Constants**:
  - `gradeGridStepM = 10.0`
  - `gradeMacroGaussianSigmaM = 40.0` ($R = \lceil 3 \cdot 40 / 10 \rceil = 12$)
  - `gradeSnapGaussianSigmaM = 15.0` ($R = \lceil 3 \cdot 15 / 10 \rceil = 5$)
  - `flatCourseMinRawElevationRangeM = 10.0`
  - `flatCourseMinSmoothElevationRangeM = 8.0`
  - `visualPinSnapMaxOffsetNodes = 5` ($\pm 50.0\text{ m}$ on the `10.0 m` grid)
- **Public Entry Point** (backward-compatible default `granularity: GradeSplitGranularity.balanced`):
  ```dart
  GradeAutoSplitResult autoSplitByTerrainGrade({
    required List<CleanedRecordData> fullCleaned,
    required double rawTotalDistanceM,
    required bool hasValidElevationStream,
    GradeSplitGranularity granularity = GradeSplitGranularity.balanced,
  })
  ```
- **Private Data Types & Helper Decomposition**:
  - `class _TpPlaBoundary { int gridIndex; final bool isPrimaryExtremum; final bool isCrest; }`
  - **Stage 1 (`_buildElevationProfile`, `_buildUniformDistanceGrid`, `_resampleUniformProfile`, `_gaussianSmoothClamped`)**:
    1. Build strictly increasing `(distanceM, altitudeM)` profile $\mathcal{E}$ (collapsing `|Δd| < 1e-6` by arithmetic mean) + `rawRangeM`.
    2. Build `10.0 m` uniform grid $d_0 \dots d_J$ and sample `zRaw[j] = _interpolateAltitude(profile, grid[j])`.
    3. Compute normalized symmetric discrete Gaussian kernel `w[-R..+R]` and convolve with boundary clamping (`idx.clamp(0, J)`) to produce `zMacro` ($\sigma = 40.0\text{ m}$) and `zSnap` ($\sigma = 15.0\text{ m}$), plus `smoothRangeM = max(zMacro) - min(zMacro)`.
  - **Stage 2 (Pre-Guards & Adaptive Scale)**:
    1. If `!hasValidElevationStream || fullCleaned.length < 2 || !rawTotalDistanceM.isFinite || rawTotalDistanceM < minLapDistanceM` $\to$ `noElevationStream`.
    2. If `profile.length < 2 || rawRangeM < flatCourseMinRawElevationRangeM || smoothRangeM < flatCourseMinSmoothElevationRangeM` $\to$ `flatCourseNoTransitions`.
    3. Resolve `config = GradeSplitConfig.forGranularity(granularity)`, `epsilonZ = (config.alpha * smoothRangeM).clamp(config.prominenceFloorM, config.prominenceCapM).toDouble()`, and `eKnee = config.kneeResidualFactor * epsilonZ`.
  - **Stage 3 (`_extractPrimaryPersistenceAnchors`)**:
    1. Scan `zMacro` to collect alternating strict local maxima & minima (midpoint `(a + b) ~/ 2` for constant interior plateaus strictly above/below both neighbors), anchored with pinned endpoints `0` and `J`.
    2. Interior persistence loop (`while (E.length >= 4)`): find interior pair `(p, p + 1)` ($1 \le p \le |E| - 3$) minimizing `|zMacro[E[p+1]] - zMacro[E[p]]|` (smallest-index tie-break via strict `<`); if `< epsilonZ`, remove both `E[p]` and `E[p+1]`, else break.
    3. Leading wobble loop (`while (E.length >= 3)`): if `|z[E[1]] - z[E[0]]| < epsilonZ && |z[E[1]] - z[E[0]]| < |z[E[2]] - z[E[1]]|`, remove `E[1]`, else break.
    4. Trailing wobble loop (`while (E.length >= 3)`): symmetric check on `(E[k-1], E[k-2], E[k-3])`, removing `E[k-2]`.
    5. Tag each interior survivor with `isPrimaryExtremum: true` and `isCrest: zMacro[a_r] > zMacro[a_{r-1}]`.
  - **Stage 4 (`_findSlopeKneesRecursive`)**:
    1. For each monotonic Stage 3 span `[u, v]`, return `const []` if `(grid[v] - grid[u]) < 2.0 * config.minLegLengthM`.
    2. Over all `w` with `(grid[w] - grid[u]) >= config.minLegLengthM && (grid[v] - grid[w]) >= config.minLegLengthM`, find `wStar` maximizing vertical chord residual `δ(w)` (strict `>` tie-break).
    3. Reject if `wStar == -1 || maxDelta < eKnee`.
    4. Compute `gL`, `gR` on `zMacro`, evaluate `catL`, `catR` via `classifyLapTerrainCategory(..., hasValidElevationStream: true)`, and accept iff `((catL == flat) != (catR == flat) && |gL - gR| >= config.flatToSlopeGradeDeltaPct) || (|gL - gR| >= config.sameSignGradeDeltaPct)`.
    5. Recurse on `[u, wStar]` and `[wStar, v]`, emitting `isPrimaryExtremum: false` boundaries in sorted order.
  - **Stage 5 (`_snapPrimaryExtremaToVisual`, `_absorbBoundaryTailSlivers`, `_enforceHardMinLapFloor`, `_cleanupSameSignRedundancy`, final guard & `EditableLap` emission)**:
    1. **Visual Pin Snap**: For each interior `isPrimaryExtremum == true` boundary `B[q]`, search `j in [max(idx - 5, prevIdx + 5), min(idx + 5, nextIdx - 5)]` on `zSnap` for `argmax` (`isCrest`) or `argmin` (`!isCrest`) (strict `>`/`<` tie-break).
    2. **Tail Sliver Absorption**: Absorb leading/trailing segments with `dist < config.tailSliverMaxDistanceM && |zMacro[end] - zMacro[start]| < epsilonZ`.
    3. **Hard `50.0 m` Floor**: While any segment has `dist < minLapDistanceM` (`50.0 m`) and `B.length >= 3`, drop the non-primary adjacent interior boundary (or merge into the longer neighbor, left on tie, when both boundaries have equal priority).
    4. **Same-Sign Redundancy Cleanup**: Loop until stable; for any interior boundary with `isPrimaryExtremum == false`, compute true cleaned-profile grades `gPrev`, `gNext` via `_interpolateAltitude(profile, ...)` and 5-tier categories `catPrev`, `catNext`; if `catPrev == catNext && |gPrev - gNext| < config.sameSignMergeGradeDeltaPct`, remove boundary. Primary opposite-sign crests/valleys (`isPrimaryExtremum == true`) are **never** removed.
    5. **Final Flat-Course & Barometric-Drift Guard**: Evaluate all candidate laps' 5-tier `LapTerrainCategory` from true cleaned-profile net grade & distance. If `laps.length <= 1` OR every candidate lap classifies as `LapTerrainCategory.flat`, return `flatCourseNoTransitions` with `laps: const []` (non-destructive).
    6. **Emit**: Contiguous `EditableLap`s (`lapIndex: 1..n`, `startDistanceM` exact `0.0`, final `endDistanceM` exact `rawTotalDistanceM`, `phase: LapPhase.unknown`, `isPhaseManuallyEdited: false`, `manualRunType: null`) + 5-tier counts.

---

### 20.4 UI State, Contextual Granularity Banner & Universal 5-Tier Badges (`US-86`)

#### 20.4.1 `LapEditorDraftController` Contract (`lib/ui/header/lap_editor/lap_editor_draft_controller.dart`)

- **New State & Getters**:
  - `GradeSplitGranularity? _activeGradeGranularity;` + `GradeSplitGranularity? get activeGradeGranularity => _activeGradeGranularity;`
  - `bool _showGradeGranularityControls = false;` + `bool get showGradeGranularityControls => _showGradeGranularityControls;`
- **DRY Banner Reset Helper**:
  - Add `void _clearInfoBannerState()` resetting `_infoBannerMessage = null; _activeGradeGranularity = null; _showGradeGranularityControls = false;`.
  - Invoke `_clearInfoBannerState()` inside `clearInfoBanner()` AND at the top of every non-grade draft mutation (`togglePhaseFilter`, `toggleLapInclusion`, `selectAllLaps`, `selectActiveOnly`, `resetToFitLaps`, `resetToAuto1Km`, `clearToSingleLap`, `splitLapAt`, `updateLapRunType`, `resetAllLapRunTypesToAuto`, `moveLapBoundary`, `removeLapBoundary`, `updateLapPhase`, `_applyPrecisionBoundaryEdit`).
  - `Cancel` disposes the draft controller without modifying `AppController` (100% atomic revert).
- **Upgraded Grade-Split Method**:
  ```dart
  GradeAutoSplitResult autoSplitByTerrainGrade({
    GradeSplitGranularity granularity = GradeSplitGranularity.balanced,
  })
  ```
  - Calls `activityAnalyzer.lapEditor.autoSplitByTerrainGrade(..., granularity: granularity)`.
  - On `noElevationStream`: no-op, return result.
  - On `flatCourseNoTransitions`: **never mutates `_draftLaps`, `_draftSource`, or `_draftFilterState`**. Sets `_guardrailReason = null`, `_infoBannerMessage = AppStrings.of(locale).lapEditorAutoGradeFlatNotice`. If triggered from the toolbar (`!_showGradeGranularityControls`), keeps `_activeGradeGranularity = null` and `_showGradeGranularityControls = false`; if triggered by switching presets inside an already-open confirmation banner (e.g. tapping `Macro` on a moderate course), keeps `_showGradeGranularityControls = true` and preserves the previous `_activeGradeGranularity` so the runner can immediately switch back to `Balanced` or `Detailed`. Calls `notifyListeners()`.
  - On `created`: sets `_draftLaps`, `_draftSource = LapSource.custom`, `_draftFilterState = {PhaseFilterGroup.unstructured}`, `_lapRunTypeTouched = false`, `_guardrailReason = null`, `_selectedLapIndex = 1`, `_elevationEnsureRevision++`, `_activeGradeGranularity = granularity`, `_showGradeGranularityControls = true`, `_infoBannerMessage = AppStrings.of(locale).lapEditorAutoGradeApplied(result.laps.length, granularity)`, and `_commitDraftMutation()`.
- **Updated `terrainCategoryFor(int lapIndex)`**:
  - Looks up `EditableLap` for `lapIndex` in `_draftLaps` and passes `distanceM: lap.distanceM` to `classifyLapTerrainCategory(...)`.

#### 20.4.2 `LapPhaseMapEditorModal` Contextual Post-Split Granularity Banner (`lib/ui/header/lap_editor/lap_phase_map_editor_modal.dart`)

- **Zero Idle Row 2 Clutter**: Row 2 (`lap_modal_generators_bar`) keeps strictly `FIT/TCX Laps`, `Auto 1 km`, `Single Lap`, and `Split by Grade` (calling `() => _draft.autoSplitByTerrainGrade()` with `balanced` default and updated tooltip `s.lapEditorAutoGradeTooltip`).
- **Contextual Inline Banner (`_buildInfoBanner(AppStrings s, String message, {required bool isDesktopWorkspace})`)**:
  - Preserves `ValueKey('lap_modal_info_banner')` and `ValueKey('lap_modal_info_banner_close_btn')`.
  - When `_draft.showGradeGranularityControls == true`, embeds a compact 3-way segmented pill (`ValueKey('lap_modal_grade_granularity_selector')`) inside the banner containing `Macro` (`ValueKey('grade_granularity_btn_macro')`), `Balanced` (`ValueKey('grade_granularity_btn_balanced')`), and `Detailed` (`ValueKey('grade_granularity_btn_detailed')`), each wrapped in a `Tooltip(message: s.gradeGranularityHint(g))` with `minHeight: 32.0` touch targets and active Amber/Cyan highlight matching `_draft.activeGradeGranularity == g`.
  - **Responsive Layout**:
    - Desktop (`isDesktopWorkspace == true`, `1440 px`): single-row `Row` (`Icon` + `Expanded(Text)` + segmented pill + close `InkWell`).
    - Compact / Mobile (`isDesktopWorkspace == false`, `375 px` / `390 px` / `768 px` / `812 px`): clean `Column` (top row: `Icon` + `Expanded(Text)` + close `InkWell`; second row `SizedBox(height: 6)` + `Wrap` holding the 3 segmented pills with `minHeight: 32.0`) guaranteeing zero RenderFlex overflow in both `EN` and `IT`.

#### 20.4.3 Universal 5-Tier Font-Safe Terrain Badges Across All 4 UI Surfaces

1. **`lib/ui/common/terrain_slope_badge.dart`**:
   - Update `iconFor(LapTerrainCategory)` & `colorFor(LapTerrainCategory)` strictly to §19.3:
     - `steepClimb` $\to$ `Icons.keyboard_double_arrow_up`, `Color(0xFFF97316)`
     - `gentleClimb` $\to$ `Icons.trending_up`, `Color(0xFFFBBF24)`
     - `flat` $\to$ `Icons.trending_flat`, `Color(0xFF94A3B8)`
     - `gentleDescent` $\to$ `Icons.trending_down`, `Color(0xFF38BDF8)`
     - `steepDescent` $\to$ `Icons.keyboard_double_arrow_down`, `Color(0xFF818CF8)`
   - Zero raw Unicode directional arrows anywhere in Flutter widgets or `CustomPainter` canvases.
2. **All 4 Consuming UI Surfaces** (verified already wired through `TerrainSlopeBadge` & `AppStrings.terrainTagLabel`):
   - `lib/ui/header/lap_editor/lap_action_bottom_sheet.dart` (`ValueKey('lap_sheet_terrain_badge')`)
   - `lib/ui/tier4_splits/lap_inspector/lap_inspector_header.dart` (`ValueKey('lap_inspector_terrain_badge')`)
   - `lib/ui/tier3_correlations/hip_vs_leg_propulsion_chart.dart` (`ValueKey('chart8_readout_terrain_badge')`, preserving §19.5 zero-flicker `chart8_drivers_slot` `minHeight: 36.0`)
   - `lib/ui/tier4_splits/splits_heatmap_table.dart` (`_buildGradeCell`, `ValueKey('tier4_grade_cell_$lapIdx')` & `ValueKey('tier4_terrain_icon_$lapIdx')`, rendering subtle `0.12` color tint for all 4 non-flat tiers and transparent background for `flat`).

#### 20.4.4 Bilingual Localization (`lib/l10n/app_strings.dart`)

Implement all 15 canonical §19.4.2 keys in both `EN` and `IT`:
- Update `lapEditorAutoGradeTooltip`, `lapEditorAutoGradeFlatNotice`, and `lapEditorAutoGradeApplied(int count, GradeSplitGranularity granularity)`.
- Add `gradeGranularityLabel(GradeSplitGranularity)` and `gradeGranularityHint(GradeSplitGranularity)` (`Macro`/`Balanced`/`Detailed` & `Macro`/`Bilanciato`/`Dettagliato` + 3 localized hints).
- Replace 3 terrain getters with all 5 (`terrainTagSteepClimb`, `terrainTagGentleClimb`, `terrainTagFlat`, `terrainTagGentleDescent`, `terrainTagSteepDescent`) and update `terrainTagLabel(LapTerrainCategory)`.

---

### 20.5 Diagnostic Report Extension (§17), Docker Verification & Golden Evidence (`US-87`, `US-88`)

1. **Diagnostic Report Extension (`lib/domain/services/diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart`)**:
   - Append `sprint16TpPlaTopographicAutoLapping` to `diagnostic-report.json` and Section `## 17. Sprint 16 TP-PLA Topographic Auto-Lapping & 5-Tier Terrain Classification Audit` to `diagnostic-report.md`:
     - Sprint 1–15 tri-fixture invariance (`24915433799.zip` `84/100` `62.43% Hip`, `25271317917.zip` `71/100` `31.37% Hip`, `25136401457.zip` `83/100` `2/4` pillars `propulsion=null`, LLM zero-derived/privacy leak parity).
     - `24915433799.zip` full `TP-PLA` audit across **`macro`**, **`balanced`**, and **`detailed`**: lap count, monotonic check $N_{\text{macro}} \le N_{\text{balanced}} \le N_{\text{detailed}}$, distance conservation error (`<= 0.01 m`), min lap length (`>= 50.0 m`), 5-tier category counts, and per-lap breakdown table (`start–end km`, distance, net $\Delta z$, avg grade, 5-tier category) for `Balanced`.
     - Real flat-course guards on `25271317917.zip` and `25136401457.zip` across all 3 granularities (`flatCourseNoTransitions`).
     - Synthetic counter-tests: indoor `noElevationStream`, `15 km / +12 m` linear barometric-drift Stage 5 guard (`flatCourseNoTransitions`), `18.0 km` §19.4.1 user-screenshot morphology fixture (exact `6` `Balanced` laps with pins within `±60 m` of `5.4, 8.1, 10.5, 11.4, 12.6 km`), `2.5 km +0.8% → 1.5 km +3.6%` same-sign knee split (`2.5 km ± 60 m` → `gentleClimb` + `steepClimb`), and 5-tier `LapTerrainCategory` boundary audit.
2. **Pure-Dart Unit & Counter-Tests (`test/unit/sprint16_tp_pla_auto_lapping_test.dart` + migrated `test/unit/sprint15_smart_lap_division_test.dart`)**:
   - Comprehensive stage-by-stage verification of Stages 1–5, all 9 preset parameters, monotonic scaling, `24915433799.zip` quality bar (`~6–14` Balanced / `~6–8` Macro), flat guards, barometric drift, user-screenshot `6`-lap regression, `Flat ↔ Slope` & same-sign knees, plateau/wobble/50 m floor edge cases, `< 5 ms` 50 km performance budget, and all 5-tier `LapTerrainCategory` boundaries.
3. **4-Viewport Docker Widget & Localization Suite (`test/widget/sprint16_tp_pla_widget_test.dart`)**:
   - Viewports `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT` with `0` `RenderFlex` overflows: idle Row 2 toolbar cleanliness, 1-click `Split by Grade` (`Balanced`), live `Macro | Balanced | Detailed` banner switching, flat-course non-destructive preservation, banner auto-hide on manual edits & `Cancel` revert, and 5-tier Material-icon badges across all 4 UI surfaces.
4. **Golden Visual Evidence (`test/goldens/dashboard_screenshots_test.dart`, `75/75` PNGs)**:
   - Refresh `68-sprint15-lap-editor-auto-grade-and-single-lap-desktop.png` (`1440×900` — `24915433799.zip` `TP-PLA` `Balanced` + contextual `Macro | Balanced | Detailed` banner + all 5 `LapTerrainCategory` badges).
   - Add `73-sprint16-synthetic-screenshot-morphology-6-laps-desktop.png` (`1440×900`).
   - Add `74-sprint16-italian-5tier-terrain-badges-and-granularity-desktop.png` (`1440×900`).
   - Add `75-sprint16-mobile-portrait-granularity-banner-and-5tier-badges.png` (`390×844`).


---

## 21. Sprint 17 (`RunAnalyzer v1.16`) Architecture — Lap Inspector 15-Metric Parity & 1D Zoom, Pace + Heart Rate Defaults, Immediate Upload Loading Feedback & Exclusive 4-Tier Dashboard Accordion (`US-89` – `US-93`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: `US-89` (Lap Inspector 15-metric canonical parity with `ExplorerMetric`, lap-clamped smoothing, `v >= 1.80 m/s` pause gating, `validCount >= 2`, elevation guard strictly on `gap`/`grade`, `[pace, heartRate]` 6-step default fallback, unified `explorerMetricColor` palette, and independent scroll-safe `1.0×–16.0×` 1D horizontal zoom with bottom-anchored `ChartZoomViewportBar` + `ChartZoomToolbar` & zoom-aware GPS beacon scrub), `US-90` (Tier 2 Chart 1 `ExplorerTrackService.defaultTracksFor` 6-step `[pace, heartRate]` default fallback & in-session continuity), `US-91` (Immediate file upload loading feedback across Home Page CTA, Top Control Bar `Upload` button, and sample loading via pre-read `onFileSelected` callback + pre-parse paint-frame yield), `US-92` (Exclusive 4-Tier Dashboard Accordion via `DashboardTier` in `AppController`, interactive `TierSectionHeader`, `TIER 1` default on load, independent footer `LlmPromptExportCard`, and preserved sticky `SliverSplitsHeatmapTable`), `US-93` (Sprint 17 `EN`/`IT` localization, Diagnostic Report §18, 4-viewport Docker regression suite & Golden PNGs `77`–`80`).

---

### 21.1 Architectural Philosophy, Invariance & Non-Negotiable Constraints

1. **Zero New `pubspec.yaml` Dependencies**: Remains strictly `flutter` + `archive`. All 15-metric smoothing, `1.0×–16.0×` viewport projection, upload loading state, and exclusive accordion controls use Pure-Dart and standard Flutter widgets.
2. **Strict Pure-Dart Domain Isolation (`lib/AGENTS.md`)**: `0` Flutter imports inside `lib/domain/`. All metric definitions, lap-clamped smoothing, sensor-availability guards, 6-step default chains, and 1D zoom viewport math live in `lib/domain/`.
3. **100% Dockerized Execution**: All static analysis (`./scripts/analyze.sh`), unit/counter/widget tests (`./scripts/test.sh`), diagnostic exports, and Golden PNGs (`./scripts/generate-reports.sh`) execute strictly inside Docker containers.
4. **KISS / YAGNI + Strategic Foresight**:
   - *KISS*: Reuse `ChartZoomViewport1D`, `ChartZoomViewportBar`, `ChartZoomToolbar`, `handleChartZoomPointerSignal`, `ChartPinchScaleGestureRecognizer`, `ChartSinglePointerHorizontalDragGestureRecognizer`, and `explorerMetricColor` directly — zero duplicated zoom reducers or parallel color tables. Keep `DashboardTier` inside `lib/state/app_controller.dart` (pure UI layout state, not a biomechanical domain model).
   - *Strategic Foresight*: Parameterize `ChartZoomViewport1D` (`maxZoomLimit`, default `10.0`) and `ChartZoomToolbar` (`maxZoom`, `zoomHintTooltip`) so existing `1.0×–10.0×` charts stay 100% invariant while `LapElevationOverlayChart` reaches `16.0×`; inject an optional `yieldFrame` hook on `AppController` so Flutter Web guaranteed-paints a loading frame (`32 ms`) before CPU-bound decoding while Docker `flutter_test` remains deterministic with zero dangling timers.
5. **Strict Zero-Touch Analytical Invariance List (Sprint 1–16 Parity)**:
   - **Zero** edits to `SignalCleaner`, `BiomechanicsEngine`, `ThresholdEvaluator`, `DurabilityEngine`, `RunTypeDetector`, `VirtualCoach`, `PropulsionEngine`, `LapEditorService` (`TP-PLA`), or `LlmPromptExporter`.
   - Re-confirm bit-for-bit tri-fixture parity:
     - `24915433799.zip` (`29/29`): **`84 / 100`** (`81/85/84/86`), `28.90 km`, `Avg Pace 5:13 /km`, `GAP 5:09 /km`, `Pa:Hr 4.20%`, `BFDI 0.9 / 100`, Propulsion `62.43% Hip / 37.57% Leg`, `TP-PLA Balanced` clean macro laps.
     - `25271317917.zip` (`Active`-Only `L2, L4, L6, L8`): **`71 / 100`**, `6.38 km`, `Work-Bout Pa:Hr 0.80%`, Propulsion `31.37% Hip`.
     - `25136401457.zip` (TCX `27/27`): **`83 / 100`** (`2/4` pillars), Propulsion `null`.
     - Sprint 14 External LLM Export: `0` derived leaks, `0` privacy leaks.

---

### 21.2 Pure-Dart Domain Models & Services (`US-89`, `US-90`, 0 Flutter Imports)

#### 21.2.1 Canonical 15-Metric `LapOverlayMetric` & Extended `LapProfileSample` (`lib/domain/models/lap_inspector_data.dart`)

1. **Reorder & Expand `LapOverlayMetric` in exact `ExplorerMetric` order (15 values)**:
   ```dart
   enum LapOverlayMetric {
     pace,
     gap,
     grade,
     heartRate,
     efGap,
     power,
     reGap,
     cadence,
     stepLength,
     gct,
     flightTime,
     kLeg,
     verticalOscillation,
     gctBalance,
     hipDrivePercent;

     bool get isInvertedAxis =>
         this == LapOverlayMetric.pace || this == LapOverlayMetric.gap;

     bool get requiresElevation =>
         this == LapOverlayMetric.gap || this == LapOverlayMetric.grade;
   }
   ```
2. **Extend `LapProfileSample` with the 5 new lap-clamped 5 s smoothed fields** (all nullable, optional in constructor for backward compatibility):
   - `final double? smoothed5sEfGap;`
   - `final double? smoothed5sReGap;`
   - `final double? smoothed5sStepLengthM;`
   - `final double? smoothed5sFlightTimeMs;`
   - `final double? smoothed5sVerticalOscillationCm;`
   - Update `double? valueForMetric(LapOverlayMetric metric)` to exhaustively switch across all 15 values.

#### 21.2.2 `LapInspectorService` 15-Metric Smoothing, Pause Gating, Availability & 6-Step Default Chain (`lib/domain/services/lap_inspector_service.dart`)

1. **Unified Elevation Guard**:
   - Pass `hasValidElevationStream` (already resolved via `LapTrackStreamAvailability.fromPrepared(prepared).hasValidElevationStream`) directly into `_buildProfileAndOverlayStats(...)`, replacing the ad-hoc `rawRecords[idx].altitudeM != null` check so zero-filled indoor FIT files (`altitudeM == 0.0`) behave identically to `ExplorerTrackService.hasValidElevationStream`.
   - Apply `hasValidElevationStream` **strictly to `LapOverlayMetric.gap` and `LapOverlayMetric.grade` only** (`metric.requiresElevation`). On indoor/no-elevation runs (`gradePercent == 0.0`), `efGap` and `reGap` remain enabled whenever Speed+HR or Power+Speed exist.
2. **Lap-Clamped Light Smoothing & `v >= 1.80 m/s` Stop/Pause Gating (§20.1.1)**:
   - Strictly clamped to `[0, n - 1]` (zero cross-lap bleed):
     - **Direct Stage 3**: `grade` (`s.gradePercent.clamp(-30.0, 30.0)` when finite).
     - **3 s centered mean (`[max(0, j - 1), min(n - 1, j + 1)]`)**: `heartRate` (finite `w.heartRateBpm > 0.0`).
     - **5 s centered mean (`[max(0, j - 2), min(n - 1, j + 2)]`) WITH `v >= 1.80 m/s` gating** (average strictly over window samples with `w.speedMs >= 1.80`, and emit `null` whenever current sample `s.speedMs < 1.80`):
       - `pace`: finite `w.paceSecPerKm > 0.0`, mean clamped `[150.0, 600.0]`.
       - `gap`: finite `w.gapPaceSecPerKm > 0.0`, mean clamped `[150.0, 600.0]`.
       - `efGap`: finite `w.efficiencyFactorGap > 0.0`.
       - `reGap`: finite `w.gradeAdjustedRunningEffectiveness > 0.0`.
       - `stepLength`: finite `w.stepLengthM > 0.0`.
       - `flightTime`: finite `w.flightTimeMs >= 0.0`.
     - **5 s centered mean (un-gated)**:
       - `power`: finite `w.powerWatts >= 0.0`.
       - `cadence`: finite `w.cadenceSpm > 0.0`.
       - `gct`: finite `w.stanceTimeMs > 0.0`.
       - `kLeg`: finite `w.legStiffnessKNm > 0.0`.
       - `verticalOscillation`: finite `w.verticalOscillationCm > 0.0`.
       - `gctBalance`: finite `w.stanceTimeBalancePercent > 0.0`.
     - **30 s block-clamped (`SamplePoint.smoothedHipDrivePercent`)**: `hipDrivePercent` (when `hasPropulsionData && v.isFinite`).
3. **Standardized `validCount >= 2` Availability & Exact Minimum Axis Spans (§20.1.1)**:
   - Every metric requires at least `2` raw valid source points AND `>= 2` finite resolved values in the lap (preventing a single sample from smearing across a 3 s/5 s window to pass `>= 2` falsely).
   - Minimum axis spans (`clampNonNegative: true` except `grade`):
     - `pace`: `30.0`, `gap`: `30.0`, `grade`: `[-3.0, +3.0]` (0.0% ref), `heartRate`: `10.0`, `efGap`: `0.15`, `power`: `30.0`, `reGap`: `0.05`, `cadence`: `10.0`, `stepLength`: `0.10`, `gct`: `20.0`, `flightTime`: `15.0`, `kLeg`: `2.0`, `verticalOscillation`: `1.0`, `gctBalance`: `[49.5, 50.5]` (50.0% ref), `hipDrivePercent`: fixed `[0.0, 100.0]` (50.0% ref).
4. **6-Step Deterministic Default Chain (`LapInspectorService.defaultOverlaysFor(LapInspectorData data)`, §20.2.2)**:
   ```dart
   static List<LapOverlayMetric> defaultOverlaysFor(LapInspectorData data) {
     bool avail(LapOverlayMetric m) => data.overlayStats[m]?.isAvailable == true;
     final hasPace = avail(LapOverlayMetric.pace);
     final hasHr = avail(LapOverlayMetric.heartRate);
     final hasGap = avail(LapOverlayMetric.gap);
     if (hasPace && hasHr) return const [LapOverlayMetric.pace, LapOverlayMetric.heartRate];
     if (hasPace && hasGap) return const [LapOverlayMetric.pace, LapOverlayMetric.gap];
     if (hasPace) return const [LapOverlayMetric.pace];
     if (hasHr) return const [LapOverlayMetric.heartRate];
     if (hasGap) return const [LapOverlayMetric.gap];
     for (final m in LapOverlayMetric.values) {
       if (avail(m)) return [m];
     }
     return const [];
   }
   ```

#### 21.2.3 `ExplorerTrackService.defaultTracksFor` 6-Step Default Chain (`lib/domain/services/explorer_track_service.dart`, `US-90`)

Update `defaultTracksFor(availability)` to the identical 6-step deterministic cascade (§20.2.2):
1. `pace && heartRate` $\implies$ `const [ExplorerMetric.pace, ExplorerMetric.heartRate]`
2. Else `pace && gap` $\implies$ `const [ExplorerMetric.pace, ExplorerMetric.gap]`
3. Else `pace` $\implies$ `const [ExplorerMetric.pace]`
4. Else `heartRate` $\implies$ `const [ExplorerMetric.heartRate]`
5. Else `gap` $\implies$ `const [ExplorerMetric.gap]`
6. Else first metric `m` in `ExplorerMetric.values` with `isAvailable == true` $\implies$ `[m]`; else `const []`.

All existing `reconcileSelection`, `toggleTrackFifo`, `isUnifiedPaceGapPair`, and `buildRenderPlan` semantics remain intact (`SynchronizedExplorerChart.didUpdateWidget` already resets to `defaultTracksFor` on new `rawActivity` and calls `reconcileSelection` on in-session filter/lap edits).

#### 21.2.4 Parameterized `maxZoomLimit` on `ChartZoomViewport1D` (`lib/domain/models/chart_zoom_viewport.dart`, `US-89`)

Extend `ChartZoomViewport1D` cleanly without breaking any existing `10.0×` chart or unit test:
- Keep `static const double minZoom = 1.0;` and `static const double maxZoom = 10.0;` unchanged.
- Add `static const double maxLapInspectorZoom = 16.0;` and `final double maxZoomLimit;` (default `maxZoom`).
- Add `static const ChartZoomViewport1D identity16 = ChartZoomViewport1D(maxZoomLimit: maxLapInspectorZoom);`.
- Update `visibleSpan`, `canZoomIn`, `zoomAtAnchor`, `panByNormalizedDelta`, `reset`, `operator ==`, and `hashCode` to clamp against and propagate `maxZoomLimit`.

---

### 21.3 Lap Inspector Independent Scroll-Safe 1D Zoom & 15-Metric UI (`US-89`)

#### 21.3.1 `ChartZoomToolbar` Generalization (`lib/ui/common/chart_zoom_controls.dart`)

Add two optional backward-compatible parameters to `ChartZoomToolbar`:
- `final double maxZoom;` (default `ChartZoomViewport1D.maxZoom`, used for `canZoomIn = zoom < maxZoom - 1e-4`).
- `final String? zoomHintTooltip;` (default `null`, falling back to `s.chartZoomCtrlWheelHint` on the `{z}×` badge tooltip).

#### 21.3.2 Stateful `LapElevationOverlayChart` Upgrade (`lib/ui/tier4_splits/lap_inspector/lap_elevation_overlay_chart.dart`)

1. **Stateful Conversion & Lap-Switch Zoom Reset**:
   - Convert `LapElevationOverlayChart` to a `StatefulWidget` owning `ChartZoomViewport1D _viewport = ChartZoomViewport1D.identity16` plus gesture tracking state (`_panStartViewport`, `_panStartFocalDx`, `_pinchBaseZoom`, `_pinchAnchorGlobalNorm`).
   - In `didUpdateWidget`, whenever `widget.data.lapIndex != oldWidget.data.lapIndex`, reset `_viewport = ChartZoomViewport1D.identity16` and clear active pan/pinch tracking.
2. **15-Chip Canonical Wrap & Unified `explorerMetricColor` Palette**:
   - Render all `15` `LapOverlayMetric.values` chips in canonical order (`ValueKey('lap_inspector_overlay_chip_${metric.name}')`) using the exact `explorerMetricColor` 15-color dark-lab palette (shared directly via a pure mapping helper to `explorerMetricColor` so Chart 1 and Lap Inspector share one visual language).
   - Unavailable chips render at `0.38` opacity with `onTap: null` and truthful localized tooltips (`gap` → `s.lapInspectorOverlayGapNoElev`, `grade` → `s.explorerRequiresElevationTooltip`, `hipDrivePercent` → `s.propulsionNoRdMsg`, others → `s.lapInspectorSensorUnavailable`).
   - Wire all 5 new metrics into `_buildOverlayReadoutToken`, `_formatRangePill`, and `_formatAxisTick` strictly per Domain Guidelines §20.1.1.
3. **Scroll-Safe Gesture Arena (`US-13`) & Zoom-Aware Scrub Mapping (§20.1.2)**:
   - Wrap plot canvas in `Listener(onPointerSignal: ...)` invoking `handleChartZoomPointerSignal(event: e, currentZoom: _viewport.zoom, plotBounds: Rect.fromLTWH(_kLeftMargin, _kTopMargin, plotW, plotH), onZoom: ...)`. Unmodified mouse wheel returns `false` immediately so `SingleChildScrollView(key: ValueKey('lap_inspector_scroll_view'))` scrolls smoothly without trapping.
   - Inside `MouseRegion(cursor: _viewport.isZoomed ? SystemMouseCursors.grab : MouseCursor.defer, onHover: ..., onExit: ...)`, use `RawGestureDetector(key: ValueKey('lap_inspector_chart_canvas_gesture'), behavior: HitTestBehavior.opaque)` registering:
     - `ChartSinglePointerHorizontalDragGestureRecognizer`: pans `_viewport` (`_panStartViewport!.panByNormalizedDelta(deltaDx / plotW)`) when `_viewport.isZoomed`; scrubs when `!_viewport.isZoomed`.
     - `ChartPinchScaleGestureRecognizer`: 2-finger pinch / trackpad pan-zoom anchored on cursor focal X within `[1.0, 16.0]`.
     - `TapGestureRecognizer`: `onTapDown` updates scrub at any zoom (`1.0×–16.0×`) so touch users can always tap-inspect zoomed points.
   - **Exact Zoom-Aware Scrub Coordinate Mapping**:
     ```dart
     final uPlot = ((dx - _kLeftMargin) / plotW).clamp(0.0, 1.0).toDouble();
     widget.scrubFraction.value = _viewport.fromViewportFraction(uPlot);
     ```
     Because `LapGpsMapView` and the scrub readout strip listen to `widget.scrubFraction` (`uLap = u_0 + u_plot / z`), the GPS map beacon stays pinpoint-accurate at `1.0×–16.0×` while chart zoom stays 100% decoupled from `LapGpsMapView`'s own camera zoom/pan.
4. **Bottom-Anchored Zoom Controls (PRD §21.4)**:
   - Directly below the plot `SizedBox`:
     - `const SizedBox(height: 4)`
     - `ChartZoomViewportBar(indicatorKey: const ValueKey('lap_inspector_zoom_viewport_bar'), isZoomed: _viewport.isZoomed, startFraction: _viewport.clampedViewStart, widthFraction: _viewport.visibleSpan)`
     - `const SizedBox(height: 6)`
     - `Align(alignment: Alignment.centerRight, child: ChartZoomToolbar(keyPrefix: 'lap_inspector_chart', zoom: _viewport.zoom, maxZoom: ChartZoomViewport1D.maxLapInspectorZoom, zoomHintTooltip: s.lapInspectorZoomHint, locale: widget.controller.locale, compact: true, onZoomIn: ..., onZoomOut: ..., onReset: ...))`
5. **Clipped Painter Projection & Zoomed X-Axis Distance Ticks (`_LapElevationOverlayPainter`)**:
   - Pass `viewport: _viewport` into `_LapElevationOverlayPainter` and include `viewport != oldDelegate.viewport` in `shouldRepaint`.
   - Project `xForDist(double localDistM) => plotLeft + viewport.toViewportFraction((localDistM / totalDist).clamp(0.0, 1.0)) * plotW`.
   - Clip elevation fill/ridge, overlay strokes, reference lines, and scrub crosshair/markers strictly to `plotRect` (`canvas.save(); canvas.clipRect(plotRect); ... canvas.restore();`), drawing the crosshair only when `cx >= plotLeft - 1.0 && cx <= plotRight + 1.0`.
   - Render Left Elevation Y-Axis (`12.0 m` floor) and Right Overlay Y-Axis strictly using **global lap bounds** (zoom-invariant per §20.1.2).
   - Render dynamic X-axis ticks for `[viewStartM, viewMidM, viewEndM]` (`viewport.clampedViewStart * totalDist` .. `viewport.viewEnd * totalDist`), right-aligning the end label to `plotRight` for zero overflow.

---

### 21.4 Immediate Upload Loading Feedback & Exclusive 4-Tier Dashboard Accordion (`US-91`, `US-92`)

#### 21.4.1 Immediate Pre-Read File Picker Callback (`lib/platform/file_picker_adapter*.dart`)

1. **`lib/platform/file_picker_adapter.dart`**:
   ```dart
   abstract class FilePickerAdapter {
     Future<PickedActivityFile?> pickActivityFile({
       void Function(String fileName)? onFileSelected,
     });

     static FilePickerAdapter create() => getFilePickerAdapter();
   }
   ```
2. **`lib/platform/file_picker_adapter_web.dart`**:
   - Inside `uploadInput.onChange`, immediately after verifying `files != null && files.isNotEmpty` and obtaining `final file = files[0];`, invoke **`onFileSelected?.call(file.name);`** *before* creating `FileReader` and calling `reader.readAsArrayBuffer(file)`.
   - Listen for the DOM `'cancel'` event on `uploadInput` (`const html.EventStreamProvider<html.Event>('cancel').forElement(uploadInput).listen(...)`) to run `cleanup()` and complete `null` cleanly if the user cancels the OS dialog (never triggering `onFileSelected` and never leaking hidden DOM `<input>` nodes).
3. **`lib/platform/file_picker_adapter_stub.dart`** (and any fake `FilePickerAdapter` test implementations):
   - Update override signature to `Future<PickedActivityFile?> pickActivityFile({void Function(String fileName)? onFileSelected}) async => null;`.

#### 21.4.2 `AppController` Loading, Overlay Init & Accordion State Machine (`lib/state/app_controller.dart`)

1. **`DashboardTier` Enum & Exclusive Accordion State**:
   ```dart
   enum DashboardTier { tier1, tier2, tier3, tier4 }
   ```
   - State: `DashboardTier? _expandedTier = DashboardTier.tier1;`
   - Getters: `DashboardTier? get expandedTier => _expandedTier;` and `bool isTierExpanded(DashboardTier tier) => _expandedTier == tier;`.
   - Mutators:
     - `void toggleDashboardTier(DashboardTier tier)`: sets `_expandedTier = (_expandedTier == tier) ? null : tier;` and calls `notifyListeners()`.
     - `void setExpandedTier(DashboardTier? tier)`: sets `_expandedTier = tier;` (if changed) and calls `notifyListeners()`.
   - **Lifecycle**: Reset `_expandedTier = DashboardTier.tier1;` inside `ingestAndAnalyzeBytes(...)` (fresh activity/sample load); **never** reset `_expandedTier` on `reanalyze`, profile switch, run-type change, locale switch, lap/phase edits, or Lap Inspector open/close.
2. **Immediate Loading Feedback & Injectable Paint-Frame Yield**:
   - Add `String? _loadingFileName;` + getter `String? get loadingFileName => _loadingFileName;`.
   - Add optional constructor parameter `Future<void> Function()? yieldFrame` defaulting to:
     ```dart
     static Future<void> _defaultYieldFrame() {
       if (kIsWeb) {
         return Future<void>.delayed(const Duration(milliseconds: 32));
       }
       return Future<void>.delayed(Duration.zero);
     }
     ```
   - Helper `void _beginActivityLoading(String? fileName)`: sets `_isLoading = true; _loadingFileName = fileName; _errorMessage = null; _inspectedLapIndex = null; _cachedInspectorData = null; notifyListeners();`.
   - **`pickAndLoadFile()`**:
     1. Calls `final picked = await filePicker.pickActivityFile(onFileSelected: _beginActivityLoading);`.
     2. If `picked == null`: if `_isLoading` was somehow set (e.g., `FileReader` read error), reset `_isLoading = false; _loadingFileName = null; notifyListeners();` and return; otherwise return immediately (cancel leaves `_isLoading == false`).
     3. Ensures `_beginActivityLoading(picked.name)` if not already active (or updates `_loadingFileName`), awaits `_yieldFrame()`, executes `ingestAndAnalyzeBytes(picked.bytes, picked.name)` inside `try/catch`, and resets `_isLoading = false; _loadingFileName = null; notifyListeners();` in `finally`.
   - **`loadSampleActivity(fixture)`**:
     1. Calls `_beginActivityLoading(fixture.fileName);` and awaits `_yieldFrame();` before `rootBundle.load` + `ingestAndAnalyzeBytes(...)`.
     2. Resets `_isLoading = false; _loadingFileName = null; notifyListeners();` in `finally`.
3. **Fresh-Load Lap Inspector Overlay Initialization**:
   - Track `bool _hasInitializedLapOverlays = false;` (reset to `false` with `_activeLapOverlays = const []` in `ingestAndAnalyzeBytes`).
   - In `_reconcileLapOverlays(LapInspectorData? data)` (called on `openLapInspector` and `_runAnalyzePrepared` when inspector is open):
     - If `!_hasInitializedLapOverlays`: initialize `_activeLapOverlays = List.unmodifiable(LapInspectorService.defaultOverlaysFor(data)); _hasInitializedLapOverlays = true; return;`.
     - Else if `_activeLapOverlays.isEmpty`: preserve intentional empty selection (`return;`).
     - Else retain still-available overlays; fall back to `LapInspectorService.defaultOverlaysFor(data)` only if `retained.isEmpty`.
   - In `toggleLapOverlay`: set `_hasInitializedLapOverlays = true;`.

#### 21.4.3 Loading UI & Exclusive Accordion UI (`lib/ui/dashboard_screen.dart`, `lib/ui/header/top_control_bar.dart`, `lib/ui/common/section_card.dart`)

1. **`DashboardScreen` Loading Card**:
   - Replace the minimal spinner in `DashboardScreen` (`controller.isLoading`) with a centered dark-lab card (`ValueKey('activity_loading_indicator')`, `maxWidth: 420`, `LabTheme.cardSurface`, `LabTheme.primaryCyan.withOpacity(0.45)` border) rendering:
     - `CircularProgressIndicator(color: LabTheme.primaryCyan, strokeWidth: 3.0)`
     - `s.uploadLoadingTitle` (`Analyzing activity…` / `Analisi attività in corso…`)
     - `s.uploadLoadingSubtitle` (`Parsing telemetry, cleaning signals & computing biomechanics` / `Lettura telemetria, pulizia segnali e calcolo biomeccanica`)
     - Optional muted filename pill (`ValueKey('activity_loading_filename')`, `overflow: TextOverflow.ellipsis`) when `controller.loadingFileName != null && controller.loadingFileName!.isNotEmpty`.
2. **`TopControlBar._buildUploadButton`**:
   - When `controller.isLoading == true`: `onPressed: null`, icon becomes `SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2.0, color: Colors.white))`, label becomes `s.uploadLoadingTopbarStatus` (`Loading…` / `Caricamento…`), styled with `disabledBackgroundColor: LabTheme.accentIndigo.withOpacity(0.55)` and `disabledForegroundColor: Colors.white`.
3. **Interactive `TierSectionHeader` (`lib/ui/common/section_card.dart`)**:
   - Add optional `final bool isExpanded;` (default `true`), `final VoidCallback? onTap;`, and `final String? tooltip;`.
   - When `onTap != null`, wrap in `Semantics(button: true, expanded: isExpanded, label: '$tierNumber • $title', child: Tooltip(message: tooltip ?? '', child: Material(color: Colors.transparent, child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(8), mouseCursor: SystemMouseCursors.click, child: ...))))`.
   - Style expanded headers with blended cyan tint (`Color.alphaBlend(LabTheme.primaryCyan.withOpacity(0.08), LabTheme.cardSurface)`), `LabTheme.primaryCyan.withOpacity(0.65)` border (`1.2 px`), and trailing `Icon(Icons.keyboard_arrow_up, color: LabTheme.primaryCyan, size: 20)`; style collapsed headers with `LabTheme.cardSurface`, `LabTheme.border` (`1.0 px`), and trailing `Icon(Icons.keyboard_arrow_down, color: LabTheme.textMuted, size: 20)`.
   - Use compact accordion spacing (`top: isMobile ? 10 : 12`, `bottom: isExpanded ? 12 : 0`) so collapsed headers stack cleanly without large blank gaps.
4. **`DashboardScreen` Exclusive 4-Tier Accordion Mounting**:
   - Assign stable keys `ValueKey('accordion_tier_header_tier1')`..`ValueKey('accordion_tier_header_tier4')` to the 4 `TierSectionHeader` widgets, displaying the canonical §20.4.2 titles (cyan `TIER N` pill + localized section title without duplicating `"TIER N"` visually, while exposing full canonical `s.accordionTier*Title` strings in `AppStrings` and `Semantics`).
   - Conditionally mount:
     - `TIER 1` children (`HealthScorePanel`, `KpiCardsGrid`, `VirtualCoachPanel`) iff `controller.isTierExpanded(DashboardTier.tier1)`.
     - `TIER 2` child (`SynchronizedExplorerChart`) iff `controller.isTierExpanded(DashboardTier.tier2)`.
     - `TIER 3` children (Charts 2–8: `StiffnessScatterChart`..`FatigueDriftRadarChart`) iff `controller.isTierExpanded(DashboardTier.tier3)`.
     - `TIER 4` sliver (`SliverPadding` + `SliverSplitsHeatmapTable`) iff `controller.isTierExpanded(DashboardTier.tier4)`.
   - Keep `ActivityBanner`, `PlacementWarningBanner` (when applicable), and `ActivityLapSummaryBar` permanently mounted above `TIER 1`, and keep `LlmPromptExportCard` permanently mounted below `TIER 4` inside its own `SliverToBoxAdapter` regardless of `controller.expandedTier`.

---

### 21.5 Bilingual Localization, Diagnostic Report §18, Legacy Test Migration & Golden Evidence (`US-93`)

1. **Bilingual Copy (`lib/l10n/app_strings.dart`)**:
   - Implement all 15 canonical Sprint 17 keys from Domain Guidelines §20.4.2 (`lapInspectorOverlayEfGap`, `lapInspectorOverlayReGap`, `lapInspectorOverlayStepLength`, `lapInspectorOverlayFlightTime`, `lapInspectorOverlayVo`, `lapInspectorZoomHint`, `uploadLoadingTitle`, `uploadLoadingSubtitle`, `uploadLoadingTopbarStatus`, `accordionTier1Title`..`accordionTier4Title`, `accordionExpandHint`, `accordionCollapseHint`) plus exhaustive 15-metric `lapInspectorOverlayLabel(LapOverlayMetric)` and clean `accordionTierHeadingBody(int tierIndex)` helper.
2. **Diagnostic Report Extension §18 (`lib/domain/services/diagnostic_exporter.dart` & `test/reports/diagnostic_report_generator_test.dart`)**:
   - Update Sprint 11 & Sprint 12 audit sections inside `diagnostic_exporter.dart` where `defaultOverlaysFor` / `defaultTracksFor` are inspected so Sprint 11's `isUnifiedPaceGapPair` explicitly validates `const [LapOverlayMetric.pace, LapOverlayMetric.gap]` while reporting Sprint 17's `[pace, heartRate]` fresh defaults accurately.
   - Append JSON key `sprint17LapInspectorParityDefaultsAndUx` and Markdown Section `## 18. Sprint 17 Lap Inspector 15-Metric Parity, Pace + HR Defaults & 1D Zoom Audit` verifying:
     - Sprint 1–16 tri-fixture invariance (`84/100`, `71/100`, `83/100`, Propulsion, `TP-PLA`, LLM zero-leak).
     - `[pace, heartRate]` defaults across all 3 real fixtures (Chart 1 + Lap Inspector) + all 6 synthetic fallback branches (§20.4.1).
     - Lap Inspector 15-metric availability (`15/15` on `24915433799.zip` & `25271317917.zip`; exact `7/15` enabled / `8/15` disabled on `25136401457.zip` TCX), `v < 1.80 m/s` pause gating (`efGap`, `reGap`, `stepLength`, `flightTime`), indoor `efGap`/`reGap` availability, minimum axis spans, and `1.0×–16.0×` zoom focal & GPS beacon scrub mapping $u_{\text{lap}} = u_0 + u_{\text{plot}}/z$.
3. **Legacy Test Migration Checklist (Preserving 100% Existing Coverage)**:
   - Update existing unit tests asserting legacy `[pace, gap]` defaults or `10`-metric `LapOverlayMetric` counts (`test/unit/sprint12_explorer_tracks_test.dart`, `test/unit/lap_inspector_service_test.dart`, `test/unit/sprint11_ergonomics_test.dart`, `test/reports/diagnostic_report_generator_test.dart`).
   - Update existing widget & golden tests that mount `DashboardScreen` and interact directly with Tier 2 / Tier 3 / Tier 4 widgets (e.g., calling `controller.setExpandedTier(DashboardTier.tier2 / tier3 / tier4)` or tapping `accordion_tier_header_tier*` before scrolling/asserting, including Golden `54` in `test/goldens/dashboard_screenshots_test.dart`).
   - Update any fake `FilePickerAdapter` test doubles to accept optional `{void Function(String fileName)? onFileSelected}`.
4. **New Sprint 17 Automated Docker Test Suite & Golden PNGs `77`–`80`**:
   - Pure-Dart unit & counter-tests: `test/unit/sprint17_parity_zoom_defaults_test.dart`.
   - 4-viewport (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`) widget & interaction tests: `test/widget/sprint17_ux_and_inspector_widget_test.dart`.
   - Golden Visual Evidence (`test/goldens/dashboard_screenshots_test.dart`, `80/80` total PNGs):
     - `77-sprint17-exclusive-accordion-and-loading-desktop.png` (`1440×900`)
     - `78-sprint17-chart1-pace-hr-and-lap-inspector-15metrics-zoom-desktop.png` (`1440×900`)
     - `79-sprint17-italian-tcx-15metrics-guards-and-accordion-desktop.png` (`1440×900`)
     - `80-sprint17-mobile-portrait-accordion-and-lap-inspector-zoom.png` (`390×844`)


---

## 22. Sprint 18 (`RunAnalyzer v1.17`) Architecture — Accordion UX Clarity: Explicit Expand/Collapse Signifiers, Plain-Language Tier Titles, Live Content-Preview Chips & Unified Visual Containment (`US-94` – `US-96`)

> **Author**: `tech-lead`  
> **Status**: `APPROVED_FOR_DEVELOPMENT`  
> **Scope**: Pure-UI/UX upgrade to the Exclusive 4-Tier Dashboard Accordion (`US-94` explicit `Expand`/`Collapse` bordered action pills, `4 px` left vertical accent stripes, thematic font-safe Material icons & hover affordances; `US-95` full-contrast plain-language titles & live content-preview chips visible both collapsed and expanded; `US-96` unified visual containment for expanded `TIER 1`–`TIER 3` and flush sticky-header containment for expanded `TIER 4` with strictly NO quick-jump summary bar, full `EN`/`IT` localization, 4-viewport Docker regression suite, refreshed Golden PNGs `77`–`80`, and new Golden PNG `81`).

---

### 22.1 Architectural Philosophy, Pure-UI Isolation & Invariance Constraints

1. **Zero Domain & State-Machine Modifications**:
   - **Zero** edits inside `lib/domain/`, `lib/data/`, `lib/platform/`, or `pubspec.yaml`.
   - **Zero** changes to `AppController`'s exclusive accordion state machine (`DashboardTier`, `expandedTier`, `toggleDashboardTier`, `setExpandedTier`, fresh-load reset to `tier1`, in-session preservation across profile/run-type/locale/lap/inspector changes).
   - **100% Sprint 1–17 Mathematical & Telemetry Invariance**: All tri-fixture scores (`84/100`, `71/100`, `83/100`), 16 KPIs, Virtual Coach, Charts 1–8, Lap Inspector 15-metric parity & `1.0×–16.0×` zoom, `TP-PLA`, External LLM Export, and immediate upload loading feedback remain bit-for-bit invariant.
2. **Strict Font-Safety Contract (Zero Missing-Glyph `▯` Boxes)**:
   - Use strictly native Material `Icon` widgets (`Icons.keyboard_arrow_down`, `Icons.keyboard_arrow_up`, `Icons.monitor_heart_outlined`, `Icons.show_chart`, `Icons.analytics_outlined`, `Icons.table_rows_outlined`) and pure ASCII (`->` in `Click Lap -> Map` / `Click su Lap -> Mappa`). Never emit raw Unicode triangles (`▾`, `▴`) or arrows (`→`).
3. **Explicit Anti-Feature Guard**:
   - Render **strictly NO** internal quick-jump summary bar, mini-TOC, or anchor navigation strip inside any expanded TIER.
4. **KISS / YAGNI + Performance Craft**:
   - *O(1) Left Accent Stripe*: Render the `4 px` left vertical accent stripe using `ClipRRect` + `Stack(Positioned(left: 0, top: 0, bottom: 0, width: 4.0, child: IgnorePointer(...)))` — avoiding both Flutter's non-uniform `Border` + `borderRadius` assertion and multi-pass `IntrinsicHeight` layout overhead around multi-line `Wrap` chips inside `CustomScrollView`.
   - *Reusable Building Blocks*: Keep `TierPreviewChip`, `TierSectionHeader`, and `TierAccordionBody` cleanly co-located in `lib/ui/common/section_card.dart`.

---

### 22.2 UI Component Architecture (`lib/ui/common/section_card.dart`, `US-94` – `US-96`)

#### 22.2.1 `TierPreviewChip` Value Model

```dart
/// Compact dark-lab content-preview pill rendered inside [TierSectionHeader]
/// in both collapsed and expanded states (§23.3 US-95).
class TierPreviewChip {
  final String label;
  final bool emphasized;

  const TierPreviewChip({
    required this.label,
    this.emphasized = false,
  });
}
```
- Emphasized chips (`emphasized: true` — used for live `Score {N}/100` on `TIER 1` and live `{N} Laps` on `TIER 4`): `LabTheme.primaryCyan.withOpacity(0.14)` fill, `LabTheme.primaryCyan.withOpacity(0.55)` border, `LabTheme.primaryCyan` bold `10.5 px` text with tabular figures.
- Standard preview chips (`emphasized: false`): `LabTheme.background.withOpacity(0.75)` fill, `LabTheme.borderLight.withOpacity(0.7)` border, `LabTheme.textSecondary` `10.5 px` `w600` text.

#### 22.2.2 Upgraded Interactive `TierSectionHeader`

Extend `TierSectionHeader` with backward-compatible optional properties:
- `final IconData? leadingIcon;`
- `final List<TierPreviewChip> previewChips;` (default `const []`)
- `final String? actionLabel;` (`s.accordionActionExpand` / `s.accordionActionCollapse`)
- `final Key? actionPillKey;` (`ValueKey('accordion_tier_action_pill_tier1')`..`tier4`)
- `final bool attachToBody;` (default `false` — set to `isExpanded` on `DashboardScreen`)

**Visual & Geometry Specification**:
1. **Border Radius & Outer Margin**:
   - Collapsed (`!attachToBody`): `BorderRadius.circular(10)`, standalone card margin `EdgeInsets.only(top: isMobile ? 10 : 12, bottom: 0)`.
   - Expanded (`attachToBody`): `BorderRadius.vertical(top: Radius.circular(10))`, margin `EdgeInsets.only(top: isMobile ? 10 : 12, bottom: 0)` — zero gap to the attached body/table below!
2. **Surface, Border & `4 px` Left Vertical Accent Stripe**:
   - Expanded surface: `Color.alphaBlend(LabTheme.primaryCyan.withOpacity(0.10), LabTheme.cardSurface)`; border `LabTheme.primaryCyan.withOpacity(0.60)` (`1.2 px`, omitting bottom border when `attachToBody` and replacing with a crisp subtle internal bottom divider `LabTheme.primaryCyan.withOpacity(0.25)` so header and body read as one unified framed card).
   - Collapsed surface: `LabTheme.cardSurface`; border `LabTheme.borderLight` (`1.0 px`).
   - Left `4 px` stripe inside `ClipRRect` via `Stack` + `Positioned(left: 0, top: 0, bottom: 0, width: 4.0)`: `LabTheme.primaryCyan` when expanded; `LabTheme.primaryCyan.withOpacity(0.32)` when collapsed.
   - `InkWell` hover feedback: `hoverColor: LabTheme.primaryCyan.withOpacity(0.08)`, `splashColor: LabTheme.primaryCyan.withOpacity(0.12)`, `mouseCursor: SystemMouseCursors.click`, wrapped in `Semantics(button: true, expanded: isExpanded, label: '$tierNumber • $title')` and `Tooltip(message: tooltip ?? '')`.
3. **Explicit Bordered Action Pill (`actionPillKey`)**:
   - Compact bordered pill (`padding: horizontal 10, vertical 5`, `borderRadius: 6`):
     - Expanded: `LabTheme.primaryCyan.withOpacity(0.16)` fill, `LabTheme.primaryCyan.withOpacity(0.65)` border, `LabTheme.primaryCyan` text (`Collapse` / `Chiudi`, `11 px`, `w700`) + `Icons.keyboard_arrow_up` (`16 px`).
     - Collapsed: `LabTheme.cardSurfaceLight` fill, `LabTheme.primaryCyan.withOpacity(0.45)` border, `LabTheme.textPrimary` text (`Expand` / `Apri`, `11 px`, `w700`) + `Icons.keyboard_arrow_down` (`16 px`, `LabTheme.primaryCyan`).
4. **Responsive Typography & Layout (`< 600 px` Mobile vs. `>= 600 px` Tablet/Desktop)**:
   - **Desktop / Tablet (`>= 600 px`)**: Left `Expanded` column (`Row([leadingIcon (16 px), TIER N pill, Expanded(Title 14.5 px w800 non-all-caps)])` + `SizedBox(height: 7)` + `Wrap(spacing: 6, runSpacing: 5, children: previewChips)`) alongside right-aligned Action Pill (`SizedBox(width: 12)` gap). Left inner padding `18 px` (clears the `4 px` stripe cleanly).
   - **Mobile (`< 600 px`)**: Clean vertical stack inside left-padded (`14 px`) container:
     - Row 1: `[leadingIcon (15 px)] + [TIER N pill] + [Spacer] + [Action Pill]` (guaranteed single line, zero crowding at `375 px`).
     - `SizedBox(height: 6)` + full-width Plain-Language Title (`13.5 px`, `w800`, full contrast, non-all-caps).
     - `SizedBox(height: 6)` + full-width `Wrap(spacing: 5, runSpacing: 5, children: previewChips)`.

#### 22.2.3 Unified Expanded Framing Widget (`TierAccordionBody`)

Add `TierAccordionBody` to `lib/ui/common/section_card.dart` for expanded `TIER 1`, `TIER 2`, and `TIER 3`:
```dart
class TierAccordionBody extends StatelessWidget {
  final Widget child;
  const TierAccordionBody({super.key, required this.child});
  ...
}
```
- Renders `ClipRRect(borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)))` containing a `Stack`:
  1. Framed body `Container`:
     - Surface: `Color.alphaBlend(LabTheme.primaryCyan.withOpacity(0.03), LabTheme.background)`
     - Border: `Border(left: BorderSide(color: cyanBorder, width: 1.2), right: BorderSide(color: cyanBorder, width: 1.2), bottom: BorderSide(color: cyanBorder, width: 1.2))` (note: zero `borderRadius` on the `BoxDecoration` itself because `ClipRRect` clips the bottom corners cleanly — zero non-uniform border assertions!).
     - Padding: `isMobile ? const EdgeInsets.fromLTRB(12, 10, 8, 12) : const EdgeInsets.fromLTRB(18, 14, 14, 16)` (preserves inner chart width on `375 px` while clearing the `4 px` left stripe).
  2. `Positioned(left: 0, top: 0, bottom: 0, width: 4.0, child: IgnorePointer(child: ColoredBox(color: LabTheme.primaryCyan)))`.
- Bottom spacing (`const SizedBox(height: 4)`) follows the closed `TierAccordionBody` before the next `TierSectionHeader`.

---

### 22.3 Flush `TIER 4` Containment Preserving Sticky Headers (`lib/ui/tier4_splits/splits_heatmap_table.dart`, `US-96`)

Extend `SliverSplitsHeatmapTable` with `final bool attachedToAccordionHeader;` (default `false`, 100% backward-compatible with standalone callers):
- When `attachedToAccordionHeader == true`:
  - Define shared frame accents: `final Color frameBorderColor = LabTheme.primaryCyan.withOpacity(0.60);`, `const double frameBorderWidth = 1.2;`, `const double leftStripeWidth = 4.0;`.
  - Pass `attachedToAccordionHeader: widget.attachedToAccordionHeader` into `_StickySplitsHeaderDelegate` (and include it in `shouldRebuild`).
  - **Sliver 1 (Card Top Chrome)**: `BorderRadius.zero` (flush with expanded `TIER 4` header), `Border(left: frameBorder, right: frameBorder)` (no top border), wrapped with the `Stack` + `Positioned(left: 0, top: 0, bottom: 0, width: 4.0, child: ColoredBox(color: LabTheme.primaryCyan))` and `+4.0 px` left inner padding.
  - **Sliver 2 (`SliverPersistentHeader(pinned: true)`)**: Keeps `pinned: true` 100% untouched! Adds matching `frameBorder` on left/right, `4.0 px` left cyan stripe inside a `Stack`, and symmetric `+4.0 px` left padding (`padding: EdgeInsets.fromLTRB(bodyPad.left + 4.0, 0, bodyPad.right, 0)`).
  - **Sliver 3 (Table Body Rows + Bottom Chrome)**: Wrapped in `ClipRRect(borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)))` with `Border(left: frameBorder, right: frameBorder, bottom: frameBorder)`, `4.0 px` left cyan stripe inside a `Stack`, and exact matching `+4.0 px` left padding (`padding: EdgeInsets.fromLTRB(bodyPad.left + 4.0, 0, bodyPad.right, bodyPad.bottom)`).
  - **Guarantee**: Frozen `SPLIT` column and horizontal scrolling metrics columns 2–19 maintain **`0.0 px` horizontal alignment error** in both normal and sticky-pinned scroll states across desktop and mobile.

---

### 22.4 `DashboardScreen` Wiring & Live Preview Chips (`lib/ui/dashboard_screen.dart`, `US-94` – `US-96`)

1. **Thematic Icons & Live Preview Chips per Tier**:
   - **TIER 1** (`Icons.monitor_heart_outlined`, `s.accordionTier1PlainTitle`):
     - `[if (act.healthScores.overallScore != null) TierPreviewChip(label: s.accordionChipScore(act.healthScores.overallScore!), emphasized: true), TierPreviewChip(label: s.accordionChip16Kpis), TierPreviewChip(label: act.coachingPrescriptions.isEmpty ? s.accordionChipVirtualCoach : s.accordionChipVirtualCoachCount(act.coachingPrescriptions.length))]`
     - Expanded body wrapped in `TierAccordionBody(key: const ValueKey('accordion_tier_body_tier1'), child: Column(...))`.
   - **TIER 2** (`Icons.show_chart`, `s.accordionTier2PlainTitle`):
     - `[TierPreviewChip(label: s.accordionChipMultiMetricChart), TierPreviewChip(label: s.accordionChipElevation), TierPreviewChip(label: s.accordionChipClickLapMap)]`
     - Expanded body wrapped in `TierAccordionBody(key: const ValueKey('accordion_tier_body_tier2'), child: SynchronizedExplorerChart(...))`.
   - **TIER 3** (`Icons.analytics_outlined`, `s.accordionTier3PlainTitle`):
     - `[TierPreviewChip(label: s.accordionChip7Charts), TierPreviewChip(label: s.accordionChipStiffness), TierPreviewChip(label: s.accordionChipLrSymmetry), TierPreviewChip(label: s.accordionChipHipVsLeg), TierPreviewChip(label: s.accordionChipDecoupling), TierPreviewChip(label: s.accordionChipFatigue)]`
     - Expanded body wrapped in `TierAccordionBody(key: const ValueKey('accordion_tier_body_tier3'), child: Column(...))`.
   - **TIER 4** (`Icons.table_rows_outlined`, `s.accordionTier4PlainTitle`):
     - `[TierPreviewChip(label: s.accordionChipLaps(act.includedLapSummaries.length), emphasized: true), TierPreviewChip(label: s.accordionChipHeatmapTable), TierPreviewChip(label: s.accordionChipLapMapProfile)]`
     - Expanded table mounted via `SliverSplitsHeatmapTable(activity: act, controller: controller, attachedToAccordionHeader: true)`.
2. **Independent Footer Preserved**: `LlmPromptExportCard` remains permanently mounted inside its own `SliverToBoxAdapter` below `TIER 4` with clean `16 px` top spacing when `TIER 4` is collapsed (and `20 px` bottom sliver padding when `TIER 4` is expanded).

---

### 22.5 Bilingual Localization, 4-Viewport Docker Suite & Golden Evidence (`US-96`)

1. **`lib/l10n/app_strings.dart`**: Implement all 23 canonical PRD §23.4 keys in `EN` & `IT` (`accordionActionExpand`, `accordionActionCollapse`, `accordionTier1PlainTitle`..`accordionTier4PlainTitle`, `accordionChipScore(int)`, `accordionChip16Kpis`, `accordionChipVirtualCoach`, `accordionChipVirtualCoachCount(int)`, `accordionChipMultiMetricChart`, `accordionChipElevation`, `accordionChipClickLapMap`, `accordionChip7Charts`, `accordionChipStiffness`, `accordionChipLrSymmetry`, `accordionChipHipVsLeg`, `accordionChipDecoupling`, `accordionChipFatigue`, `accordionChipLaps(int)`, `accordionChipHeatmapTable`, `accordionChipLapMapProfile`), updating `accordionTierHeadingBody(int)` to return the plain-language titles so `accordionTier1Title`..`accordionTier4Title` stay consistent.
2. **Sprint 18 Docker Widget Regression Suite (`test/widget/sprint18_accordion_clarity_widget_test.dart`)**:
   - Tests all 4 viewports (`375×812`, `812×375`, `768×1024`, `1440×900`) in `EN` & `IT` with zero `RenderFlex` overflows:
     - `Expand`/`Collapse` (`Apri`/`Chiudi`) pill text & chevron icon toggle across all 4 tiers;
     - All 4 plain-language titles and all content-preview chips visible both collapsed and expanded;
     - Live dynamic chip updates: `Score 84/100` (`24915433799.zip`) vs `Score 83/100` (`25136401457.zip` TCX), `Virtual Coach` (`0` rx on `24915433799.zip`) vs `Virtual Coach ({C})` (`> 0` rx on `25271317917.zip`), and `{N} Laps` updating live (`29 Laps` → `1 Lap` after collapsing to single lap, `27 Lap` in `IT`);
     - Unified `accordion_tier_body_tier1..3` container mounting + `TIER 4` flush `SliverSplitsHeatmapTable` sticky-header scroll test (`tier4_sticky_header_row` stays pinned);
     - Explicit verification of zero internal quick-jump bar and permanently visible `LlmPromptExportCard`.
3. **Golden Visual Evidence (`test/goldens/dashboard_screenshots_test.dart`, `81/81` PNGs)**:
   - Refresh `77-sprint17-exclusive-accordion-and-loading-desktop.png` (`1440×900`)
   - Refresh `78-sprint17-chart1-pace-hr-and-lap-inspector-15metrics-zoom-desktop.png` (`1440×900`)
   - Refresh `79-sprint17-italian-tcx-15metrics-guards-and-accordion-desktop.png` (`1440×900`)
   - Refresh `80-sprint17-mobile-portrait-accordion-and-lap-inspector-zoom.png` (`390×844`)
   - Add `81-sprint18-accordion-clarity-tier3-and-tier4-containment-desktop.png` (`1440×900` — showcasing expanded `TIER 3` unified containment, expanded `TIER 4` flush sticky-header containment, and all-4-collapsed standalone cards with footer `LlmPromptExportCard`).
