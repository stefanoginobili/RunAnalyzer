# Product Requirements Document (PRD) — RunAnalyzer v1

> **Author**: `analyst` (following discovery with `user` & scientific specification with `domain-expert`)  
> **Status**: `APPROVED_FOR_ARCHITECTURE`  
> **Target Platform**: 100% Dockerized Flutter Web Application  
> **Primary Reference Fixture**: [`test/fixtures/24915433799.zip`](../../test/fixtures/24915433799.zip) (`24915433799_ACTIVITY.fit`)  
> **Domain Reference**: [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md)

---

## 1. Product Vision & Goal

**RunAnalyzer** is a laboratory-grade **Single-Activity Running Biomechanics & Virtual Coaching Web Application** built for data-obsessed runners. While consumer platforms (such as Garmin Connect or Strava) display surface-level averages and basic time-series charts, RunAnalyzer unlocks the deep physical, physiological, and neuromuscular story hidden inside `.fit` activity files.

By combining **Morin’s Sine-Wave Spring-Mass Model**, **Minetti’s Grade-Adjusted Metabolic Cost Model**, **Aerobic Decoupling ($Pa:Hr$ & $Pw:Hr$)**, **Running Effectiveness ($RE$)**, **Duty Factor ($DF$)**, **Overstriding Risk Index ($\text{ORI}$)**, and **Iso-Pace Biomechanical Fatigue Drift ($\text{BFDI}$)** with an intelligent **3-Layer Virtual Running Coach**, RunAnalyzer evaluates a runner's technique objectively, pinpoints inefficiencies and injury risks, and prescribes actionable in-run mental cues and corrective strength/plyometric drills.

---

## 2. User Profile, Reference Hardware & Multi-Profile Calibration

### 2.1 Target Persona
- **Profile**: Amateur runner deeply passionate about running telemetry, data correlations, biomechanics, and running economy; non-technical regarding software engineering, expecting an intuitive, visually compelling, coach-guided analytical interface.
- **v1 Focus**: 100% dedicated to an extraordinarily deep, interactive **Single-Activity Analyzer** accepting both raw `.fit` files and Garmin Connect `.zip` archives directly (plus instant one-click loading of the built-in reference workout `24915433799.zip`).

### 2.2 Default Reference Runner Profile (Pre-Configured Default Profile)
To ensure immediate, physics-accurate calculations on [`test/fixtures/24915433799.zip`](../../test/fixtures/24915433799.zip), RunAnalyzer must ship with the client's exact reference parameters as the **Default Runner Profile**, while supporting full **Multi-Profile CRUD Management**:

| Parameter Category | Parameter Name | Symbol | Default Reference Value | Unit / Notes |
| :--- | :--- | :--- | :--- | :--- |
| **Identity** | Profile Name | — | `Default Runner (Epix 2 Pro + HRM-200 + RD Pod)` | Active by default |
| **Anthropometrics** | Body Mass (Weight) | $m$ | `91.0` | $\text{kg}$ |
| **Anthropometrics** | Standing Height | $H$ | `172.0` (`1.72`) | $\text{cm}$ ($\text{m}$) |
| **Anthropometrics** | Explicit Leg Length | $L_0$ | `80.0` (`0.80`) | $\text{cm}$ ($\text{m}$); optional toggle to use Winter ($0.53 \times H$) if blank |
| **Physiology** | Resting Heart Rate | $\text{HR}_{\text{rest}}$ | `40` | $\text{bpm}$ |
| **Physiology** | Max Heart Rate | $\text{HR}_{\text{max}}$ | `180` | $\text{bpm}$ |
| **Physiology** | Lactate Threshold HR | $\text{LTHR}$ | `165` | $\text{bpm}$ |
| **Physiology** | Threshold Pace | $v_{\text{LT}}$ | `4:35 /km` (`275` $\text{s/km}$, `3.636` $\text{m/s}$) | $\text{min:sec /km}$ |
| **Hardware Stack** | Watch / Head Unit | — | `Garmin Epix 2 Pro` | Barometric altimeter + multi-band GNSS + wrist power |
| **Hardware Stack** | Heart Rate Sensor | — | `Garmin HRM-200 Chest Strap` | Clinical-grade ECG HR & HRV |
| **Hardware Stack** | Dynamics Sensor & Placement | — | `Garmin Running Dynamics Pod (Waist / CoM Tier 1)` | Tier 1 Pelvic/CoM placement ($B_L$, $t_c$, $\Delta y$, $L_{\text{step}}$) |

### 2.3 Multi-Profile Management & Device Agnosticism
1. **Multi-Profile CRUD & Live Recalculation**:
   - Users can **Create, View, Edit, Duplicate, Delete, and Switch** between multiple distinct **Runner Profiles** (persisted locally in browser storage with pre-seeded Default Profile).
   - Each Runner Profile encapsulates:
     - **Anthropometrics**: Body Mass ($m$), Height ($H$), Explicit Leg Length ($L_0$) (with automatic fallback to $0.530 \times H$ if left unspecified).
     - **Physiological Anchors**: $\text{HR}_{\text{rest}}$, $\text{HR}_{\text{max}}$, $\text{LTHR}$, Threshold Pace ($\text{min:sec/km}$), and optional Functional Threshold Power ($\text{rFTPw}$).
     - **Hardware Setup Profile**: Sensor placement tier (*Tier 1: Waist/Pelvic Pod*, *Tier 2: Chest Strap Dynamics*, *Tier 3: Footpod*, *Tier 4: Wrist-Only*) and custom sensor labels.
   - **Real-Time Reactive Engine**: Switching the active Runner Profile or editing any parameter ($m, H, L_0, \text{HR}_{\text{max}}, \text{LTHR}$, Threshold Pace, Sensor Tier) must immediately recalculate all dependent metrics ($F_{\max}, k_{\text{vert}}, k_{\text{leg}}, \tilde{k}_{\text{leg}}, RE, C_{\text{mech}}, \tilde{L}_{\text{step}}, \text{ORI}$, HR zones, and Coaching Prescriptions) and refresh all charts without re-uploading the file.
2. **Automatic `.fit` Metadata & Sensor Discovery**:
   - Upon loading a `.fit`/`.zip` file, RunAnalyzer inspects `device_info` (#23), `user_profile` (#3), and `zones_target` (#7) messages to display detected hardware sensors, firmware, battery status, and any embedded profile metadata, offering a one-click option to import embedded `.fit` anthropometrics into a new profile if desired.
   - Graceful degradation across any device brand/model per Section 1.2 of [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md).

---

## 3. Information Architecture & 4-Tier UX Design

RunAnalyzer features a dark-mode scientific telemetry aesthetic (high-contrast sports lab theme with semantic zone colors: **Optimal = Emerald Green**, **Monitor = Amber Gold**, **Action Needed = Coral Red**, **Primary Accent = Electric Cyan/Indigo**) structured around the client-validated **4-Tier Analytical Workflow** plus a persistent **Top Control Bar & Profile Drawer**:

### Top Navigation & Control Header
- **File Ingestion Dropzone & Quick-Load**: Drag-and-drop or file picker accepting `.fit` and `.zip` archives directly in the browser, plus a prominent **"Load Sample Run (`24915433799.zip`)"** button for instant exploration.
- **Activity Header Banner**: Date/time, Sport/Sub-Sport badge, Total Distance ($\text{km}$), Active Duration vs. Elapsed Duration, Average Pace & Grade-Adjusted Pace ($\text{GAP}$), Elevation Gain/Loss ($\text{m}$), Mean HR / Max HR, Mean Power / Normalized Power, and **Detected Sensor Hardware Badges** (e.g., *Epix 2 Pro*, *HRM-200*, *Running Dynamics Pod [Tier 1 CoM]*).
- **Active Runner Profile Selector & Drawer Trigger**: Dropdown to switch active Runner Profile instantaneously + button to open the **Runner & Hardware Profile Manager Modal/Drawer** (Create/Edit/Delete profiles).

---

### Tier 1: Executive & Virtual Coach Summary (Top Dashboard Section)
1. **Overall Biomechanical & Efficiency Health Score ($0\text{–}100$)** & **4 Pillar Sub-Scores**:
   - **Spring-Mass Elasticity** ($k_{\text{leg}}, \tilde{k}_{\text{leg}}, k_{\text{vert}}, \text{SEF}$)
   - **Gait & Propulsion Economy** ($DF_{\text{step}}, t_c, t_f, \text{VR}, RE_{\text{GAP}}, \text{ORI}$)
   - **Bilateral Symmetry** ($B_L/B_R, \Delta t_{c,LR}, \Delta |AI_{\text{GCT}}|$)
   - **Cardiovascular & Neuromuscular Durability** ($\text{Decoupling}_{Pa:Hr}, \text{Decoupling}_{Pw:Hr}, \text{BFDI}$)
2. **KPI Metric Cards Grid (Raw + Advanced + "Unheard-Of" Metrics)**:
   - Displays run-wide active means, speed-contextualized status badges (`Optimal` / `Monitor` / `Action Needed`), and plain-English hover/expand tooltips for:
     - **Pace & Power**: Pace, Minetti **GAP**, Normalized Graded Pace (**NGP**), Power ($W$ & $W/\text{kg}$), **Running Effectiveness ($RE_{\text{GAP}}$)**, **Specific Mechanical Cost ($C_{\text{mech}}$ in $\text{J/kg/m}$)**.
     - **Temporal Gait**: Total Cadence ($\text{SPM}$ vs $\text{SPM}_{\text{ref}}$), Ground Contact Time ($t_c\text{ ms}$), **Flight Time ($t_f\text{ ms}$)**, **Step Period ($T_{\text{step}}\text{ ms}$)**, **Step Duty Factor ($DF_{\text{step}}\%$)** & **Stride Duty Factor ($DF$)**, **Aerial-to-Contact Ratio ($\text{ACR}$)**.
     - **Spring-Mass Physics**: **Peak vGRF ($F_{\max}$ in $\text{N}$ & $\text{BW}$)**, **Leg Spring Stiffness ($k_{\text{leg}}$ in $\text{kN/m}$ & $\tilde{k}_{\text{leg}}$ in $\text{kN/m/kg}$)**, **Vertical Stiffness ($k_{\text{vert}}$ & $k_{\text{vert,sensor}}$)**, **Dimensionless Stiffness ($\tilde{K}_{\text{leg}}$)**, **Stance Elastic Fraction ($\text{SEF}\%$)**.
     - **Spatial & Bounce Mechanics**: Step Length ($L_{\text{step}}\text{ m}$), **Height-Normalized Step Length ($\tilde{L}_{\text{step}}$)**, **Leg-Normalized Step Length ($L_{\text{step}}/L_0$)**, Vertical Oscillation ($\Delta y\text{ cm}$), Vertical Ratio ($\text{VR}\%$), **Propulsion Efficiency Ratio ($\text{PER}$)**, **Overstriding Risk Index ($\text{ORI}$)**.
     - **Symmetry & Durability**: L/R GCT Balance ($B_L\% / B_R\%$), **Absolute L/R Delta ($\Delta t_{c,LR}\text{ ms}$)**, **Asymmetry Fatigue Shift ($\Delta |AI_{\text{GCT}}|$)**, **Efficiency Factor ($\text{EF}_{\text{GAP}}$ in $\text{m/beat}$ & $\text{EF}_{\text{Power}}$ in $\text{W/bpm}$)**, **Aerobic Decoupling ($Pa:Hr\%$ & $Pw:Hr\%$)**, **Biomechanical Fatigue Drift Index ($\text{BFDI}$)**.
3. **3-Layer Virtual Running Coach Prescription Panel**:
   - Evaluates Rules 1–5 from [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) (Overstriding/Braking, Vertical Bounce, Leg Spring Compliance/Decay, L/R GCT Asymmetry + Waist Pod Camber/Clip check, and Cardiac Drift).
   - Displays **Key Biomechanical Strengths** alongside prioritized **3-Layer Coaching Cards** (*1. Plain-Language Diagnosis* → *2. In-Run Mental Cues* → *3. Corrective Drills & Strength Prescriptions*).

---

### Tier 2: Interactive Synchronized Multi-Metric Time-Series Explorer
- **Chart 1 — Multi-Stream Synchronized Time-Series Explorer**:
  - **X-Axis Toggle**: Switch seamlessly between **Distance ($\text{km}$)** and **Elapsed Active Time ($\text{min}$)**.
  - **Smoothing Toggle**: Switch between **15s/30s Rolling Smoothed Stream** (default for clean trend visualization) and **Raw 1 Hz Active Stream**.
  - **Shaded Terrain Elevation & Grade Backdrop** rendered behind the time-series tracks.
  - **Configurable Multi-Track / Overlay Selector** allowing simultaneous synchronized inspection of primary & derived streams:
    - Pace & Grade-Adjusted Pace ($\text{GAP}$)
    - Heart Rate ($\text{bpm}$) & Efficiency Factor ($\text{EF}_{\text{GAP}}$)
    - Power ($\text{W}$), Running Effectiveness ($RE_{\text{GAP}}$), & Mechanical Cost ($C_{\text{mech}}$)
    - Cadence ($\text{SPM}$), Step Length ($L_{\text{step}}$), & Overstriding Risk ($\text{ORI}$)
    - Ground Contact Time ($t_c$), Flight Time ($t_f$), & Step Duty Factor ($DF_{\text{step}}\%$)
    - Leg Spring Stiffness ($k_{\text{leg}}$), Vertical Stiffness ($k_{\text{vert}}$), Vertical Oscillation ($\Delta y$), & Vertical Ratio ($\text{VR}$)
    - Left/Right GCT Balance ($B_L\%$) & Asymmetry ($\Delta t_{c,LR}\text{ ms}$)
  - **Synchronized Crosshair Tooltip** showing exact multi-metric readout and speed-adjusted zone status at any point along the run.

---

### Tier 3: Biomechanical Correlation, Scatter & Durability Analytics
Implements Charts 2, 3, 4, 5, 6, and 7a from [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md):
- **Chart 2 — Spring-Mass Mechanics & Stiffness Quadrant Scatter Plot**:
  - Ground Contact Time $t_c$ ($\text{ms}$) vs. Leg Spring Stiffness $k_{\text{leg}}$ / $\tilde{k}_{\text{leg}}$, colored by Pace/GAP, with **Early Run ($T_1$) vs. Late Run ($T_3$) Centroids & Fatigue Drift Vector Arrow**; plus switchable correlation modes (`Cadence vs. GCT`, `Pace vs. Vertical Ratio`, `Grade vs. Leg Stiffness / Power`).
- **Chart 3 — Gait Phase & Duty Factor Ribbon + Aerial vs. Stance Breakdown Bar**:
  - Stacked Stance ($t_c\text{ ms}$) vs. Flight ($t_f\text{ ms}$) phase bars across splits/pace buckets + continuous Step Duty Factor ($DF_{\text{step}}\%$) & Overstriding Risk ($\text{ORI}$) trend.
- **Chart 4 — Left / Right GCT Balance Asymmetry Gauge & Longitudinal Drift Chart**:
  - Symmetrical diverging horizontal gauge centered at $50.0\% / 50.0\%$ ($\Delta t_{c,LR}\text{ ms}$) + longitudinal 1 km split diverging bar chart distinguishing static waistband pod offset from progressive neuromuscular fatigue drift ($\Delta B_{L,\text{fatigue}}$).
- **Chart 5 — Aerobic Decoupling & Efficiency Factor ($EF$) Split Regression Chart**:
  - Post-warmup rolling $\text{EF}_{\text{GAP}}$ ($\text{m/beat}$) and $\text{EF}_{\text{Power}}$ ($\text{W/bpm}$) with shaded **Half 1 ($H_1$) vs. Half 2 ($H_2$)** mean horizontal lines, linear drift regression line, and decoupling percentage callout.
- **Chart 6 — Speed-Stratified Biomechanical Profile (Pace Bucket Fingerprints)**:
  - Groups active samples into $0\text{:}15\text{/km}$ pace buckets comparing actual Cadence, Step Length, GCT, Vertical Oscillation, and Leg Stiffness against theoretical speed-adjusted reference curves ($\text{SPM}_{\text{ref}}(v)$, $t_{c,\text{ref}}(v)$).
- **Chart 7a — Biomechanical Fatigue Drift Radar / Early ($T_1$) vs. Late ($T_3$) Comparison**:
  - Iso-pace / quasi-flat comparison between **First Third ($T_1$: $10\%\text{–}35\%$)** and **Final Third ($T_3$: $70\%\text{–}95\%$)** across 6 normalized axes (*Leg Stiffness $k_{\text{leg}}$, Flight Time $t_f$, GCT Efficiency $1/t_c$, Vertical Economy $1/\text{VR}$, L/R Symmetry, and Aerobic Efficiency $\text{EF}$*), displaying exact component drift deltas ($\Delta k_{\text{leg}}\%, \Delta t_c\%, \Delta \text{VR}\%, \Delta |AI_{\text{GCT}}|, \text{BFDI}$).

---

### Tier 4: Splits & Lap Biomechanical Breakdown Heatmap Table
- **Chart 7b — Per-Kilometer (1 km) & Garmin Lap Biomechanical Heatmap Table**:
  - Toggle between **Auto 1 km Splits** and **Recorded `.fit` Laps**.
  - Columns: `Split #`, `Distance`, `Pace`, `GAP`, `Grade (%)`, `HR (bpm)`, `Power (W)`, `RE (kg/N)`, `Cadence (spm)`, `Step Length (m)`, `GCT (ms)`, `Flight Time (ms)`, `Duty Factor (%)`, `Vert. Osc. (cm)`, `Vert. Ratio (%)`, `GCT Balance (L/R %)`, `Leg Stiffness k_leg (kN/m)`, and `ORI`.
  - Cells are color-tinted (`Optimal` / `Monitor` / `Action Needed`) according to speed-contextualized thresholds so form breakdown on specific kilometers or hills jumps out immediately.

---

## 4. Prioritized Functional Requirements & User Stories

All requirements below are in scope for **Sprint 1 (Complete v1 Delivery)** so that the Domain Expert and Client can validate the entire end-to-end experience on `24915433799.zip`.

| ID | User Story / Functional Requirement | Acceptance Criteria (Functional & UX) | Priority | Status |
| :--- | :--- | :--- | :--- | :--- |
| `US-01` | **`.fit` & `.zip` Activity Ingestion + Built-in Sample Loader** | 1. Accepts raw `.fit` binary files and Garmin Connect `.zip` archives containing a `.fit` file via drag-and-drop or file picker.<br>2. Provides a one-click `"Load Sample Run (24915433799.zip)"` action (and loads it automatically or prominently on startup).<br>3. Parses `session`, `lap`, `record`, `device_info`, `user_profile`, `zones_target`, and `hrv` messages with verified scale/offset bounds per Domain Guidelines §1.1. | `P0 - Critical` | `READY` |
| `US-02` | **4-Stage Signal Hygiene & Data Cleaning Pipeline** | 1. Filters invalid FIT sentinels and out-of-bounds spikes (§1.3 Stage 1).<br>2. Applies the Active Running Gate (`v >= 1.80 m/s`, `SPM >= 135`, non-walking) and 3s pause/stop boundary trimming (§1.3 Stage 2).<br>3. Computes smoothed terrain grade $g(\%)$ over a $\ge 30\text{ m}$ / $11\text{s}$ window clamped to $[-30\%, +30\%]$ (§1.3 Stage 3).<br>4. Generates both Raw Active Streams and 15s/30s Rolling Smoothed Streams + 10-min Warm-Up Gate for Cardiac Drift (§1.3 Stage 4). | `P0 - Critical` | `READY` |
| `US-03` | **Multi-Profile Runner & Hardware Configuration Engine** | 1. Pre-loads the Default Reference Runner Profile ($m = 91\text{ kg}$, $H = 172\text{ cm}$, $L_0 = 80\text{ cm}$, $\text{HR}_{\text{rest}} = 40$, $\text{HR}_{\text{max}} = 180$, $\text{LTHR} = 165$, Threshold Pace $= 4\text{:}35\text{/km}$, Epix 2 Pro + HRM-200 + RD Pod Tier 1).<br>2. Full UI to Create, View, Edit, Duplicate, Delete, and Switch between multiple Runner Profiles.<br>3. Auto-detects hardware sensors from `.fit` `device_info` messages and adjusts confidence badges & graceful degradation by Sensor Tier.<br>4. Switching profiles or editing parameters dynamically recalculates all metrics and charts in real time. | `P0 - Critical` | `READY` |
| `US-04` | **Standard, Spring-Mass & "Unheard-Of" Biomechanical Engine** | 1. Accurately computes all formulas in Domain Guidelines §2 & §3: $T_{\text{step}}, t_f, \text{ACR}, DF_{\text{step}}, DF_{\text{stride}}$, Morin's $F_{\max}, \Delta y_{\text{stance}}, k_{\text{vert}}, \tilde{k}_{\text{vert}}, \Delta L, k_{\text{leg}}, \tilde{k}_{\text{leg}}, k_{\text{vert,sensor}}$, $B_L/B_R, t_{c,L}/t_{c,R}, \Delta t_{c,LR}, AI_{\text{GCT}}, \Delta B_{L,\text{fatigue}}$, $\text{VR}, \tilde{L}_{\text{step}}, L_{\text{step}}/L_0$, $\text{EF}_{\text{GAP}}, \text{EF}_{\text{Power}}, \text{Decoupling}_{Pa:Hr}, \text{Decoupling}_{Pw:Hr}$, Minetti $\text{GAP}$ & $\text{NGP}$, $RE, RE_{\text{GAP}}, C_{\text{mech}}$, $\text{SEF}, \text{PER}, \tilde{K}_{\text{leg}}$, $\text{SPM}_{\text{ref}}(v), R_{\text{stance}}, \text{ORI}$, and Iso-Pace $T_1 \rightarrow T_3$ $\text{BFDI}$. | `P0 - Critical` | `READY` |
| `US-05` | **Tier 1 UX: Executive Summary, Health Scores & 3-Layer Virtual Coach** | 1. Displays Activity Header, Sensor Hardware Badges, Overall Biomechanical Health Score + 4 Pillar Scores, and categorized KPI Metric Cards with speed-adjusted status badges (`Optimal`/`Monitor`/`Action Needed`).<br>2. Renders the **Virtual Running Coach Panel** highlighting top biomechanical strengths and 3-Layer Prescription Cards (Plain-Language Diagnosis, In-Run Mental Cues, Corrective Drills) triggered by Rules 1–5 (§4.2). | `P0 - Critical` | `READY` |
| `US-06` | **Tier 2 UX: Synchronized Multi-Metric Time-Series Explorer (Chart 1)** | 1. Interactive multi-track chart with Distance ($\text{km}$) vs. Time ($\text{min}$) X-axis toggle, Raw vs. Smoothed stream toggle, shaded Elevation/Grade backdrop, selectable metric tracks, zone bands, and synchronized crosshair tooltip. | `P0 - Critical` | `READY` |
| `US-07` | **Tier 3 UX: Correlation, Scatter, Asymmetry, Decoupling & Fatigue Charts (Charts 2–7a)** | 1. Renders Chart 2 (Spring-Mass Stiffness vs. GCT Scatter with $T_1 \rightarrow T_3$ Fatigue Vector + switchable correlation pairs), Chart 3 (Gait Phase & Duty Factor Ribbon), Chart 4 (L/R GCT Balance Gauge & Longitudinal Split Drift), Chart 5 (Aerobic Decoupling & EF Half-Split Regression), Chart 6 (Speed-Stratified Pace Bucket Fingerprints), and Chart 7a (Iso-Pace $T_1$ vs. $T_3$ Fatigue Drift Radar/Comparison). | `P0 - Critical` | `READY` |
| `US-08` | **Tier 4 UX: Per-Kilometer & Lap Biomechanical Heatmap Table (Chart 7b)** | 1. Renders interactive 1 km Split / Garmin Lap table with all 18 biomechanical & physiological columns and speed-contextualized `Optimal`/`Monitor`/`Action Needed` cell highlighting. | `P0 - Critical` | `READY` |
| `US-09` | **Automated Diagnostic Report & Visual Screenshot Generation (`docs/04-reviews/screenshots/`)** | 1. Generates `diagnostic-report.json` and `diagnostic-report.md` containing full parsed metadata, sensor list, cleaned sample counts, run-wide summary metrics, $T_1$ vs $T_3$ fatigue drift, $H_1$ vs $H_2$ decoupling, 1 km split table, and triggered coaching rules from `test/fixtures/24915433799.zip` using the Default Reference Runner Profile ($91\text{ kg}, 172\text{ cm}, L_0 = 80\text{ cm}$).<br>2. Captures high-resolution screenshots (`*.png`) of all dashboard tiers and charts in Docker for Domain Expert & User validation. | `P0 - Critical` | `READY` |


---

## 5. Sprint 2 (v1.1 Evolution) — UX Architecture & Prioritized Functional Requirements (`US-10` – `US-14`)

Following Client validation of v1.0 and Domain Expert scientific calibration (§5 of [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md)), **Sprint 2 (v1.1 Evolution)** upgrades RunAnalyzer with full bilingual localization (`en` / `it`), workout-intent-aware dynamic biomechanical/physiological targets (`SessionRunType` + `RunnerProfile`), interactive 3-part scientific tooltips on all 18 columns of Chart 7B, and two critical UX responsiveness/scrolling fixes.

### 5.1 Sprint 2 UX Architecture Enhancements

1. **Top Navigation Bar — Bilingual Switcher (`EN` | `IT`) & Session Run Type Selector**:
   - **Segmented Language Pill (`EN` | `IT`)**:
     - Placed in the Top Control Header next to the Profile Selector.
     - **Resolution Order on Startup**:
       1. Read saved user preference from `localStorage` key `run_analyzer.preferred_locale_v1` (`'en'` or `'it'`).
       2. If no saved key exists, inspect browser/system default language (`PlatformDispatcher.instance.locale.languageCode == 'it' ? 'it' : 'en'`).
       3. Fallback to `'en'`.
     - Clicking `EN` or `IT` immediately persists the selection to `localStorage` and re-renders 100% of the UI (Top Header, Hardware Badges, Health Score & 4 Pillar titles, all 16 KPI titles/subtitles/tooltips/status badges, 3-Layer Virtual Coach strengths & prescription cards, all 7 Chart titles/subtitles/axes/legends/crosshairs, Tier 4 18-column headers & tooltips, and the Profile Manager Modal) with zero page reload.
   - **Interactive Session Run Type (`SessionRunType`) Selector & Auto-Detect Badge**:
     - Placed prominently in the Top Control Header / Activity Context Bar.
     - Displays the 6 canonical training categories from Domain Guidelines §5.1.1:
       - `recovery` (`Recovery Run` / `Corsa Rigenerante (CR)`)
       - `easy_aerobic` (`Easy Aerobic (CL)` / `Corsa Lenta (CL)`)
       - `long_run` (`Long Endurance Run (LL)` / `Lungo / Lunghissimo (LL)`)
       - `marathon_steady` (`Steady / Marathon Pace (RM)` / `Medio / Ritmo Maratona (FM / RM)`)
       - `tempo_threshold` (`Tempo / Lactate Threshold (CV)` / `Corto Veloce / Soglia (CV / SAN)`)
       - `interval_speed` (`Intervals / VO2max & Speed` / `Ripetute / VO2max & Velocità`)
     - **Smart Auto-Detection + Manual Override UX**:
       - Upon loading any `.fit`/`.zip` activity (or when the active Runner Profile's $v_{\text{LT}}$ / $\text{LTHR}$ changes while in Auto mode), RunAnalyzer runs `detectDefaultRunType` (§5.1.2) and displays a subtle badge: **`Auto-Detected` (`Rilevato Automaticamente`)** (for `24915433799.zip` + Default Profile $\rightarrow$ `long_run`).
       - Selecting a different Run Type switches the badge to **`Manual Override` (`Selezionato Manualmente`)** with a one-click **`Reset to Auto` (`Ripristina Auto`)** action.

2. **Dynamic Profile + Session Run-Type Target Engine (End-to-End Reactivity)**:
   - Every target band, status badge (`Optimal` / `Monitor` / `Action Needed` | `Ottimale` / `Monitorare` / `Intervento Richiesto`), 4 Pillar score, Overall Biomechanical Health Score ($0\text{–}100$), Chart reference band, Virtual Coach rule trigger, and Tier 4 table cell color + column header target string is computed dynamically from the tuple $(\mathcal{P}, RT)$ per Domain Guidelines §5.2–§5.5.

3. **Tier 4 (`Chart 7B`) — 18-Column Header Interactive Scientific Tooltips**:
   - Every column header of Chart 7B features a subtle info icon (`ⓘ`) / hover-focus target that opens a structured 3-section scientific tooltip/popover in the active language (`en` or `it`) per Domain Guidelines §5.6:
     1. **What It Is (`Cos'è`)**: Concise definition and physical unit.
     2. **Running Impact (`Impatto sulla Corsa`)**: Biomechanical, metabolic, and injury-risk impact.
     3. **Your Dynamic Target (`Il Tuo Target Dinamico`)**: Live-interpolated target range for the active `RunnerProfile` ($\mathcal{P}$) and selected `SessionRunType` ($RT$).

4. **Non-Blocking Trackpad / Mouse-Wheel Vertical Page Scrolling**:
   - Hovering over KPI cards, Pillar gauges, Charts, or Tier 4 column header tooltips must **never** trap or swallow `PointerScrollEvent` (two-finger trackpad scroll or mouse wheel). The primary vertical `CustomScrollView` / `SingleChildScrollView` must scroll smoothly at all times regardless of where the cursor rests.

5. **Immediate Reactive UI Refresh on File Upload & Profile CRUD**:
   - Uploading a `.fit` or `.zip` file via the file picker/dropzone, clicking `"Load Sample Run"`, or creating/editing/switching/deleting a `RunnerProfile` in the Profile Manager Modal must synchronously notify the state controller and immediately re-render all 4 dashboard tiers without requiring a manual browser refresh or secondary click.

---

### 5.2 Sprint 2 Prioritized User Stories (`US-10` – `US-14`)

| ID | User Story / Functional Requirement | Acceptance Criteria (Functional, Scientific & UX) | Priority | Status |
| :--- | :--- | :--- | :--- | :--- |
| `US-10` | **Bilingual Localization (`en` / `it`) with Browser-Locale Auto-Detection & Persistent Switcher** | 1. Top Navigation Bar includes an interactive `EN` \| `IT` language switcher.<br>2. Startup locale resolution: checks saved preference in `localStorage` (`run_analyzer.preferred_locale_v1`); if absent, uses browser default language (`'it'` if browser locale starts with `it`, else `'en'`); persists user selection on toggle.<br>3. Translates 100% of the UI per Domain Guidelines §5.6–§5.7: Top Header, Profile Manager Modal, Run-Type Selector, Health Score & 4 Pillars, all 16 KPI Cards & Tooltips, 3-Layer Virtual Coach Strengths & 5 Rules (Diagnosis, Cues, Drills), all 7 Charts (titles, subtitles, axis labels, legends, tooltips), and Tier 4 Splits Table. | `P0 - Critical` | `READY` |
| `US-11` | **Session Run Type Selector & Dynamic Profile + Run-Type Calibrated Target Engine** | 1. Implements the 6 `SessionRunType` categories (`recovery`, `easy_aerobic`, `long_run`, `marathon_steady`, `tempo_threshold`, `interval_speed`) and the deterministic `detectDefaultRunType` decision tree (§5.1.2), auto-classifying `24915433799.zip` as `long_run`.<br>2. Top bar selector displays active Run Type, `Auto-Detected` vs. `Manual Override` badge, and one-click reset to auto-detected.<br>3. Implements all mathematical scaling equations in Domain Guidelines §5.2–§5.5 parameterized by both Active Profile $\mathcal{P} = (m, H, L_0, \text{HR}_{\text{rest}}, \text{HR}_{\text{max}}, \text{LTHR}, v_{\text{LT}}, \text{rFTPw})$ and Run Type $RT$.<br>4. Dynamically updates all KPI target ranges & statuses, 4 Pillar scores & Overall Health Score, Chart reference lines/zones, Virtual Coach rules, and Tier 4 cell heatmap coloring whenever Profile or Run Type changes. | `P0 - Critical` | `READY` |
| `US-12` | **Tier 4 (`Chart 7B`) 18-Column Header Interactive Scientific Tooltips** | 1. All 18 column headers of Chart 7B (`Split #`, `Distance`, `Pace`, `GAP`, `Grade (%)`, `HR (bpm)`, `Power (W)`, `RE (kg/N)`, `Cadence (spm)`, `Step Length (m)`, `GCT (ms)`, `Flight Time (ms)`, `Duty Factor (%)`, `Vert. Osc. (cm)`, `Vert. Ratio (%)`, `GCT Balance (L/R %)`, `Leg Stiffness k_leg (kN/m)`, `ORI`) display an interactive tooltip/popover.<br>2. Each tooltip renders the 3 mandatory sections from Domain Guidelines §5.6 in the active language (`en`/`it`): (1) *What It Is / Cos'è*, (2) *Running Impact / Impatto sulla Corsa*, and (3) *Your Dynamic Target / Il Tuo Target Dinamico* populated with live values for the active Profile + Session Run Type. | `P0 - Critical` | `READY` |
| `US-13` | **UX Bug Fix #1: Uninterrupted Trackpad & Mouse-Wheel Vertical Scrolling Over Tooltips** | 1. Passing the cursor over any tooltip trigger (KPI cards, Pillar gauges, Tier 4 column headers, or Charts) during two-finger trackpad scrolling or mouse-wheel scrolling never blocks or traps vertical scrolling of the main dashboard.<br>2. Verified via widget/integration scroll propagation test. | `P0 - Critical` | `READY` |
| `US-14` | **UX Bug Fix #2: Immediate Reactive UI Auto-Refresh on `.fit`/`.zip` Upload & Profile Edit** | 1. Uploading a new `.fit` or `.zip` file immediately parses, auto-detects `SessionRunType`, recomputes all metrics, and updates all 4 dashboard tiers automatically.<br>2. Creating, editing, switching, or deleting a `RunnerProfile` in the Profile Manager immediately recalculates all dependent physics ($F_{\max}, k_{\text{leg}}, k_{\text{vert}}, RE_{\text{GAP}}, \text{ORI}$), dynamic targets, Health Scores, Charts, and Tier 4 table cells/tooltips in real time.<br>3. Verified via automated widget reactivity tests and updated diagnostic/screenshot export (`docs/04-reviews/screenshots/`). | `P0 - Critical` | `READY` |


---

## 6. Sprint 3 (v1.2 Evolution) — Full 3-Zone Threshold Transparency, Chart Reading Guides & UX Polish (`US-15` through `US-19`)

### `US-15` — Tier 1 KPI Cards & 4 Health Pillar Gauges: Full Multi-Zone Threshold Breakdown & Calibration Drivers
- **As a** runner inspecting the 16 KPI cards and the 4 Health Pillar gauges right below `TIER 1`,
- **I want** the hover tooltip on every KPI card and every Health Pillar gauge to display not only the definition and formula, but also the **complete 3-zone threshold breakdown** (`Optimal / Ottimale`, `Monitor / Monitorare`, `Action Needed / Intervento Richiesto`) and the **Calibration Drivers / Parametri Determinanti** (which profile parameters and session run type determine those thresholds),
- **So that** I immediately understand why a metric is green, amber, or red and how my weight, leg length, threshold pace, LTHR, or workout type shapes those numbers.
- **Acceptance Criteria**:
  1. All **16 KPI cards** in `KpiCardsGrid` (`lib/ui/tier1_executive/kpi_cards_grid.dart`) and the **Overall + 4 Pillar gauges** in `HealthScorePanel` (`lib/ui/tier1_executive/health_score_panel.dart`) use an upgraded rich tooltip showing:
     - **Header & Formula**
     - **1. What It Is / Cos'è & Running Impact**
     - **2. Dynamic Thresholds / Soglie Dinamiche**:
       - 🟢 `Optimal / Ottimale`: exact dynamic range
       - 🟡 `Monitor / Monitorare`: exact dynamic range
       - 🔴 `Action Needed / Intervento`: exact dynamic range
     - **3. Calibration Drivers / Determinato da**: explicit summary of the active profile/session parameters (e.g. `Body Mass 91 kg, L0=80 cm, Long Endurance Run (LL)`).
  2. `Peak vGRF` ($F_{\max}$) and `Stance Elastic Fraction` ($\text{SEF}\%$) evaluate against their newly formalized 3-zone equations in `ThresholdEvaluator` (§6.1.1 of `domain-guidelines.md`).

### `US-16` — Tier 4 (Chart 7B) Column Header Tooltips: Multi-Line Text Wrapping Fix & Complete 3-Zone Breakdown
- **As a** runner inspecting the 18 column header tooltips of the Tier 4 Splits Heatmap Table (`Chart 7B`),
- **I want** the tooltip text to wrap properly onto multiple lines without ever overflowing or getting cut off, and to display all three threshold bands (`Optimal`, `Monitor`, `Action Needed`) plus the determining profile/session values,
- **So that** every word of the tooltip is 100% readable and I know the exact boundaries for green, amber, and red cells in that column.
- **Acceptance Criteria**:
  1. **Layout & Wrapping Fix**: `ScientificHeaderTooltip` / `ScientificTooltipCard` (`lib/ui/common/metric_tooltip.dart`) explicitly enforces bounded width constraints (`SizedBox(width: 340)` + `softWrap: true`) inside an `UnconstrainedBox` / viewport-clamped follower so `DataTable`'s horizontal `SingleChildScrollView` / `DataColumn` unbounded width never prevents text wrapping or clips the tooltip.
  2. **Viewport Clamping**: Tooltips near the left or right edge of the viewport dynamically adjust their horizontal follower offset so they never clip outside the browser window.
  3. **Complete 3-Zone Threshold Breakdown**: Every one of the 18 columns in `SplitTooltipBuilder` (`lib/domain/services/split_tooltip_builder.dart`) displays:
     - 🟢 `Optimal / Ottimale` range
     - 🟡 `Monitor / Monitorare` range
     - 🔴 `Action Needed / Intervento` range
     - ⚙️ `Determined by / Determinato da` (profile & session parameters).

### `US-17` — Educational "How to Read This Chart" Tooltips on All Charts & Panels
- **As a** runner exploring the laboratory charts across Tiers 1, 2, 3, and 4,
- **I want** an interactive info badge (`ⓘ Come leggere / How to read`) on the header of every chart and major panel that explains what the chart displays, how to read its visual elements, and what target patterns to look for,
- **So that** I can interpret complex biomechanical visualizations (like the Spring-Mass Phase Quadrant, Duty Factor Ribbon, Efficiency Factor Regression, Pace Buckets, and Fatigue Drift Radar) like a sports scientist.
- **Acceptance Criteria**:
  1. `SectionCard` (`lib/ui/common/section_card.dart`) supports an optional `ChartReadingGuideSpec? readingGuide` parameter that renders an interactive `ⓘ` info badge (`How to read / Come leggere`) next to the section title.
  2. Hovering over the badge opens a non-blocking, pointer-transparent (`IgnorePointer`) 3-section educational tooltip (`1. What It Shows / Cosa Riporta`, `2. How to Read It / Come Leggerlo`, `3. Target & Interpretation / Valori Target e Interpretazione`) populated from §6.3 of `domain-guidelines.md` for all **9 SectionCards**:
     - Tier 1 Panel 1A: Biomechanical & Physiological Health Scores
     - Tier 1 Panel 1B: 3-Layer Virtual Running Coach
     - Tier 2 Chart 1: Multi-Stream Synchronized Time-Series Explorer
     - Tier 3 Chart 2: Spring-Mass Mechanics & Stiffness Quadrant ($k_{\text{leg}}$ vs. GCT)
     - Tier 3 Chart 3: Gait Phase, Duty Factor Ribbon & Overstriding Trend (ORI)
     - Tier 3 Chart 4: Left / Right GCT Balance Gauge & Longitudinal Drift
     - Tier 3 Chart 5: Aerobic Decoupling & Efficiency Factor (EF) Split Regression
     - Tier 3 Chart 6: Speed-Stratified Biomechanical Profile (Pace Buckets)
     - Tier 3 Chart 7A: Biomechanical Fatigue Drift Radar (Early T1 vs. Late T3)
     - Tier 4 Chart 7B: Per-Kilometer / Per-Lap Biomechanical Heatmap Table

### `US-18` — Uniform Section & Tier Naming Hierarchy (`TIER 1`, `TIER 2`, `TIER 3`, `TIER 4`)
- **As a** user scrolling down the dashboard,
- **I want** uniform, clearly badged section headers for `TIER 1`, `TIER 2`, `TIER 3`, and `TIER 4` (and consistent numbering on every `SectionCard`),
- **So that** the visual architecture of the 4-tier laboratory dashboard is immediately clear and consistent.
- **Acceptance Criteria**:
  1. Introduce a dedicated uniform `TierSectionBanner` widget (or standardized `TIER X` pill badge in `SectionCard` + major Tier dividers in `DashboardScreen`) so all 4 tiers are explicitly and uniformly labeled in both `en` and `it`:
     - **`TIER 1`** — *Executive Summary, 16 KPIs & Virtual Running Coach* / *Sintesi Esecutiva, 16 KPI & Virtual Running Coach*
     - **`TIER 2`** — *Synchronized Multi-Stream Telemetry Explorer (Chart 1)* / *Esploratore Telemetria Sincronizzata Multi-Traccia (Grafico 1)*
     - **`TIER 3`** — *Biomechanical Correlations, Symmetry & Durability Suite (Charts 2–7A)* / *Correlazioni Biomeccaniche, Simmetria & Durabilità (Grafici 2–7A)*
     - **`TIER 4`** — *Granular Per-Kilometer & Per-Lap Biomechanical Matrix (Chart 7B)* / *Matrice Biomeccanica Granulare per Chilometro e Lap (Tabella 7B)*
  2. Every `SectionCard` also displays a uniform `TIER X • CHART Y` badge chip in its header bar.

### `US-19` — Top Control Bar Dropdown Menu Sizing & Full Item Visibility
- **As a** user interacting with the dropdown menus in the top header bar (`SessionRunType` selector and `RunnerProfile` selector),
- **I want** all menu options to be completely visible without horizontal truncation (`...`) when the dropdown menu is opened,
- **So that** I can read the full Italian and English workout names (e.g., *"Lungo / Lunghissimo (LL)"*, *"Corto Veloce / Soglia (CV / SAN)"*, *"Ripetute / VO2max & Velocità"*) and full profile names.
- **Acceptance Criteria**:
  1. Remove the overly narrow `ConstrainedBox(constraints: BoxConstraints(maxWidth: 160))` and `ConstrainedBox(constraints: BoxConstraints(maxWidth: 110))` inside the `DropdownMenuItem`s in `TopControlBar` (`lib/ui/header/top_control_bar.dart`) or use `selectedItemBuilder` so that:
     - When the dropdown popup menu is open, every `DropdownMenuItem` renders its full label without `TextOverflow.ellipsis` truncation;
     - In the closed top bar, `selectedItemBuilder` (or a wider responsive constraint of `230px` / `210px`) cleanly displays the active selection without crowding the header bar.
