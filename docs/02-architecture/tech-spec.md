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
