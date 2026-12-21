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



---

## 7. Sprint 4 (v1.3 Evolution) — Activity Trimming, Auto Warm-Up/Cool-Down Detection & Strict Real-Lap Alignment (`US-20` through `US-24`)

Following Client discovery (`docs/01-product/feedback-log.md`, 2026-12-03) and Domain Expert scientific specification (§7 of [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md)), **Sprint 4 (v1.3 Evolution)** introduces precision **Activity Trimming** so warm-up and cool-down phases never distort biomechanical, physiological, coaching, or split analytics. It combines automatic explicit FIT structured-workout detection (modality-agnostic across Pace, Heart Rate, Power, Cadence, and Open targets), non-intrusive dual-signal heuristic suggestions for unstructured runs, free-range dual sliders over a live mini telemetry backdrop, strict real-lap identity and partial-lap preservation, adaptive downstream recalculation, and dual-sample quick loading.

### 7.1 Sprint 4 UX Architecture & Interaction Design

1. **Activity Trimming Control Panel (`ActivityTrimPanel`) — Placement, Layout & Collapsibility**:
   - **Location**: Rendered immediately below `ActivityBanner` at the top of the primary scrollable dashboard canvas (directly above `TIER 1`), so it is immediately discoverable on load without permanently locking viewport height during deep scrolling across Tiers 1–4.
   - **Compact Collapsible Laboratory Strip**:
     - **Expanded State (default whenever a trim is active or a heuristic suggestion is pending)**:
       - **Header Row**: Panel title (`Activity Trimming (Warm-Up & Cool-Down)` / `Taglio Attività (Riscaldamento e Defaticamento)`), active `TrimMode` status pill (`FIT Workout Auto-Trim`, `Trim Suggested`, `Suggested Trim Applied`, `Manual Trim`, or `Untrimmed (Full Run)`), optional structured workout metadata chips (`wkt_name` e.g., `4x1600m Threshold` + `WorkoutTargetModality` pill e.g., `Pace Target` / `Heart Rate Target`), quick-action buttons (`View Full Activity`, `Re-Apply FIT Trim` when explicit FIT bounds exist), and a collapse chevron.
       - **Inline Heuristic Suggestion Banner** (shown only when `TrimMode.suggestedHeuristic` is active and not dismissed): Sleek amber/cyan laboratory callout displaying detected warm-up/cool-down spans (`km` & `mm:ss`), confidence pill (`High` / `Medium` / `Low`), brief physiological rationale (e.g., *lower GAP & HR ramp-up detected*), and one-click **`Apply Suggested Trim`** + **`Dismiss`** buttons.
       - **Live Mini Telemetry Backdrop & Free-Range Dual Sliders**:
         - Full-width compact telemetry strip (`~64–76 px` height) plotting the **full raw activity** ($0.0 \rightarrow D_{\text{raw,total}}$) with dual normalized sparklines: **Grade-Adjusted Pace (GAP)** (cyan) and **Heart Rate** (coral/amber, when present).
         - Thin top **FIT Lap Phase Ribbon** marking lap ticks and color-coded phase segments (`Warm-Up`, `Active`, `Rest`, `Cool-Down`) for visual reference without constraining slider movement.
         - Translucent greyed-out excluded overlays on $[0,\; d_{\text{trimStart}}]$ and $[d_{\text{trimEnd}},\; D_{\text{raw,total}}]$ framing the bright illuminated **Analyzed Core Block**.
         - **Two Free-Moving Continuous Sliders (Start Trim & End Trim)** integrated directly along the mini sparkline track (`0.01 km` / `10 m` continuous resolution; **strictly NO lap snapping**; enforces minimum core gap $\min(200\text{ m}, D_{\text{raw,total}})$).
       - **Live 3-Part Numeric Readout Bar**:
         - Left: `Start Trim (Warm-Up Excluded)` — `km` & `mm:ss` (e.g., `1.91 km • 10:00`).
         - Center (highlighted): `Analyzed Core Block` — `km`, `mm:ss`, and `% of Full Activity` (e.g., `7.91 km • 38:04 • 65.4% of 12.10 km`).
         - Right: `End Trim (Cool-Down Excluded)` — `km` & `mm:ss` (e.g., `2.28 km • 11:43`).
     - **Collapsed State**: Single compact bar retaining the active `TrimMode` pill, `Analyzed Core Block` summary (`7.91 / 12.10 km`), quick reset/re-apply button, and expand chevron.
   - **Activity Banner Trim Synchronization**: When trimmed, `ActivityBanner` displays macro metrics for the trimmed core window alongside a subtle inline indicator pill (e.g., `Core: 7.91 / 12.10 km (65%)`) so the runner always retains trim context even when scrolled down to Tiers 2–4.

2. **Real-Time Drag & Recalculation Ergonomics**:
   - Dragging either handle (`onChanged`) updates the shaded sparkline regions and the 3-part numeric readout bar smoothly at 60 fps with zero jank; releasing (`onChangeEnd`, or lightly debounced updates during slow drags) triggers full deterministic recalculation across Tiers 1–4.
   - All hover tooltips inside the trim panel and Tier 4 partial-lap badges remain pointer-transparent (`IgnorePointer`) so trackpad/mouse-wheel scrolling is never blocked (`US-13` invariant).

3. **Tier 4 (`Chart 7B`) Real-Lap & Partial-Lap Visual Hierarchy**:
   - In **`FIT Laps`** mode, the `SPLIT` column displays the **immutable original lap number** (`Lap 2`, `Lap 3`, …, `Lap 8`), a compact secondary shifted distance span (`0.00 – 1.60 km`), a color-coded **FIT Phase Pill** (`Active` / `Rest` / `Warm-Up` / `Cool-Down`) when present, and an amber **`Partial` (`Parziale`)** pill badge whenever a free slider cuts through the start or end of that lap (hovering displays `Partial lap (trimmed at start/end): {TrimmedKm} km of {OrigKm} km`).
   - In **`Auto 1 km Splits`** mode, splits cleanly start at `Km 1 (0.00 – 1.00 km)` across the trimmed window.

4. **Dual Sample Quick-Load Menu (`TopControlBar` & Empty State)**:
   - Replaces the single `"Sample Run"` button with a compact **`Samples ▾` (`Esempi ▾`)** dropdown/popup menu offering instant one-click access to both reference fixtures:
     1. **`Long Run — 28.9 km (24915433799.zip)`** (`Lungo — 28,9 km (24915433799.zip)`) — Unstructured endurance run demonstrating the heuristic suggestion banner & Anti-Fatigue Guard.
     2. **`4x1600m Threshold — 12.1 km (25271317917.zip)`** (`4x1600m Soglia — 12,1 km (25271317917.zip)`) — Structured Garmin FIT workout demonstrating automatic explicit warm-up/cool-down trimming, `Work-Bout Pa:Hr`, and real `Lap 2–8` alignment.

---

### 7.2 Sprint 4 Prioritized Backlog Summary (`US-20` – `US-24`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :--- | :--- |
| `US-20` | **Structured FIT Workout Parsing & Automatic Explicit Warm-Up/Cool-Down Trim (`TrimMode.autoExplicitFit`)** | `P0 - Critical` | `READY` |
| `US-21` | **Dual-Signal Algorithmic Warm-Up/Cool-Down Estimation & Non-Intrusive Suggestion Banner (`TrimMode.suggestedHeuristic`)** | `P0 - Critical` | `READY` |
| `US-22` | **Interactive Activity Trimming Panel with Free-Range Dual Sliders & Live Mini Telemetry Backdrop** | `P0 - Critical` | `READY` |
| `US-23` | **Strict Real-Lap Alignment, Partial Lap Preservation & Re-Zeroed Coordinates Across All Charts & Tables** | `P0 - Critical` | `READY` |
| `US-24` | **Trimmed Downstream Recalculation, Adaptive Warm-Up Gate, Structured Run-Type Detection & Dual Sample Quick-Load** | `P0 - Critical` | `READY` |

---

### 7.3 Detailed User Stories & Acceptance Criteria (`US-20` – `US-24`)

#### `US-20` — Structured FIT Workout Parsing & Automatic Explicit Warm-Up/Cool-Down Trim (`TrimMode.autoExplicitFit`)
- **As a** runner uploading a structured workout `.fit`/`.zip` file (guided by Pace, Heart Rate, Power, Cadence, or Open effort),
- **I want** RunAnalyzer to parse the embedded FIT `workout`, `workout_step`, and `lap` phase metadata and automatically pre-trim the warm-up and cool-down phases upon loading,
- **So that** my core workout intervals and threshold biomechanics are analyzed cleanly right away without manual setup, while still allowing me to inspect the full activity or adjust the trim freely.
- **Acceptance Criteria**:
  1. **FIT Structured Workout Parser**: Parses global messages `workout` (#26: `wkt_name`, `sport`, `num_valid_steps`), `workout_step` (#27: `message_index`, `duration_type`, `duration_value`, `target_type`, `target_value`, `custom_target_*_low/high`, `intensity`), and `lap` (#19: `message_index`, `intensity`, `lap_trigger`, `wkt_step_index`) per Domain Guidelines §7.1.1.
  2. **Modality-Agnostic Detection**: Explicit warm-up/cool-down detection relies exclusively on FIT phase `intensity` tags (`2 = warmup`, `3 = cooldown` from `lap.intensity` or linked `workout_step[wkt_step_index].intensity`) and supports Pace (`0`), Heart Rate (`1`), Open (`2`), Cadence (`3`), Power (`4`), and Mixed active targets equally. Default auto-lap tags (`intensity == 5` or `null`) are never treated as explicit warm-up or cool-down.
  3. **Contiguous Boundary & Trailing Micro-Lap Aggregation**: Aggregates the maximal contiguous leading `warmup` lap prefix and maximal contiguous trailing `cooldown` lap suffix, including absorbing post-cooldown doorstep trailing micro-laps (`lap_trigger == 7` / `session_end`, `wkt_step_index == null`, `< 180 s` or `< 500 m`, or `intensity == 3` following a cooldown lap) per §7.1.3.
  4. **Core-Block Safety Guardrail**: Accepts explicit auto-trim (`hasExplicitFitTrim = true`) only when at least one boundary is detected, at least one core lap remains ($k_{\text{wu}} < k_{\text{cd}} - 1$), $D_{\text{core}} \ge \max(400\text{ m},\; 0.15 \cdot D_{\text{raw,total}})$, and $T_{\text{core}} \ge 120\text{ s}$.
  5. **Auto-Applied UX & Reference Fixture Verification**: Pre-applies `TrimMode.autoExplicitFit` automatically on load; displays `wkt_name` (e.g., `4x1600m Threshold`), target modality pill (`Pace Target` / `Heart Rate Target` / etc.), `FIT Workout Auto-Trim` badge, and one-click `View Full Activity` / `Re-Apply FIT Trim` buttons while keeping both free sliders unlocked. On `test/fixtures/25271317917.zip`, automatically excludes `Lap 1` (`1.91 km`) and `Laps 9–10` (`2.28 km`), preserving `Laps 2–8` (`7.91 km`, `65.4%`).

#### `US-21` — Dual-Signal Algorithmic Warm-Up/Cool-Down Estimation & Non-Intrusive Suggestion Banner (`TrimMode.suggestedHeuristic`)
- **As a** runner loading an unstructured free run without explicit FIT workout phase tags,
- **I want** RunAnalyzer to automatically estimate likely warm-up and cool-down periods using both Grade-Adjusted Pace (GAP) and Heart Rate and surface them as a non-intrusive clickable suggestion,
- **So that** I can exclude slow ramp-up or jog-down periods with one click without the app ever forcing an algorithmic assumption or mistaking late-run cardiac-drift fatigue for a cool-down.
- **Acceptance Criteria**:
  1. **Dual-Signal Estimator & Guardrails**: When explicit FIT warm-up/cool-down tags are absent and $T_{\text{raw,active}} \ge 20\text{ min}$ and $D_{\text{raw,total}} \ge 3.0\text{ km}$, runs the Domain Guidelines §7.2 30-second active-bin estimator using Minetti $v_{\text{GAP}}$ and HR against robust median/MAD middle-core ($25\text{–}75\%$) and late-core ($55\text{–}78\%$) baselines, with physiological search horizons ($\le 25\%$ / $20\text{ min}$ / $3.5\text{ km}$), minimum phase thresholds ($\ge 3\text{ min}$ or $\ge 500\text{ m}$), minimum core retention ($\ge 50\%$ and $\ge 15\text{ min}$ / $2\text{ km}$), 2-bin ($60\text{ s}$) hysteresis, and kinematic-only fallback when HR is absent.
  2. **Mandatory Anti-Fatigue Guard**: Strictly enforces §7.2.4 so late-run endurance pace fade accompanied by elevated HR ($\Delta h_{\text{cd}} \le 2.0\text{ bpm}$ unless extreme jog-down $\delta_v \ge 18\%$ with falling HR slope $< -1.5\text{ bpm/min}$) is never misclassified as cool-down.
  3. **Suggestion-Only Policy & Banner UX**: Loads the full untrimmed activity (`[0.0, D_raw_total]`) by default (`TrimMode.suggestedHeuristic`) and displays a dismissible **Suggestion Banner** detailing detected warm-up and/or cool-down spans (`km` & `mm:ss`), confidence badge (`High` / `Medium` / `Low`), and one-click `Apply Suggested Trim` (transitions to `TrimMode.appliedHeuristic`) and `Dismiss` (`TrimMode.untrimmed`) buttons.
  4. **Reference Fixture Verification**: On `test/fixtures/24915433799.zip`, loads untrimmed (`28.90 km`), suggests a leading warm-up of `~1.0–1.2 km` (`~5:30–6:30 min`, `High` confidence), and suggests **no cool-down** (Anti-Fatigue Guard rejects Laps 28–29 at peak HR `161–163 bpm`).

#### `US-22` — Interactive Activity Trimming Panel with Free-Range Dual Sliders & Live Mini Telemetry Backdrop
- **As a** runner inspecting any loaded activity,
- **I want** a compact, laboratory-grade Activity Trimming Panel directly below the Activity Header Banner with a live mini GAP + HR sparkline and two free-moving continuous sliders,
- **So that** I can visually inspect my whole run, trim any exact start or end distance freely without lap snapping, and immediately see the impact across the entire dashboard.
- **Acceptance Criteria**:
  1. **Compact Collapsible Panel Placement**: Mounted directly below `ActivityBanner` at the top of the dashboard with an expand/collapse toggle (expanded by default when trimmed or when a heuristic suggestion is available) and a synchronized compact trim indicator inside `ActivityBanner`.
  2. **Live Mini Telemetry Backdrop**: Plots normalized GAP speed (cyan) and Heart Rate (amber/coral, if present) across the full raw activity distance, overlays subtle color-coded FIT lap phase ticks along the top edge, and visually dims excluded start/end regions outside `[d_trimStart, d_trimEnd]`.
  3. **Free-Range Continuous Dual Sliders (Strictly NO Lap Snapping)**: Provides Start Trim and End Trim handles moving continuously in raw distance (`0.01 km` precision, respecting minimum core width $\min(200\text{ m}, D_{\text{raw,total}})$) with zero lap snapping. Dragging transitions mode to `TrimMode.manual` and immediately recalculates all 4 dashboard tiers on release (or smoothly debounced) with zero UI lag.
  4. **Live Readouts, Quick Actions & Bilingual Glossary**: Displays excluded Start Trim (`km` & `mm:ss`), preserved Analyzed Core Block (`km`, `mm:ss`, `% of full run`), and excluded End Trim (`km` & `mm:ss`), plus context-aware `View Full Activity`, `Re-Apply FIT Trim`, and `Apply Suggested Trim` buttons. Uses 100% canonical `en` / `it` strings from Domain Guidelines §7.5 and preserves non-blocking scroll propagation (`US-13`).

#### `US-23` — Strict Real-Lap Alignment, Partial Lap Preservation & Re-Zeroed Coordinates Across All Charts & Tables
- **As a** runner analyzing a trimmed activity across charts and the Tier 4 splits table,
- **I want** distance and time axes to start cleanly at `0.00 km` / `00:00` while every recorded Garmin FIT lap keeps its real original lap number (`Lap N`), aligns accurately to the trimmed distance, and preserves partial laps when I cut mid-lap,
- **So that** I can always correlate Garmin workout intervals (`Lap 2`, `Lap 5`, etc.) with my trimmed metrics and never lose telemetry at manual slider boundaries.
- **Acceptance Criteria**:
  1. **Re-Zeroed Coordinates Across Charts 1–7B**: Transforms all in-range active samples to $d'_{\text{km}} = (d - d_{\text{trimStart}})/1000$ starting at `0.00 km` and $\tau' = \tau - \tau_{\text{trimStart}}$ starting at `00:00` across all 4 tiers (`ActivityBanner`, Chart 1, Chart 2, Chart 3, Chart 4, Chart 5, Chart 6, Chart 7A, and Chart 7B).
  2. **Immutable Real Lap Identity & Shifted Coordinates (`FIT Laps` View)**: Every in-range Garmin `.fit` lap retains its immutable `Lap k` label (`originalLapIndex = message_index + 1`, never renumbered to `Lap 1`) and displays its shifted trimmed distance range $[d'_{\text{lapStart},k},\; d'_{\text{lapEnd},k}]$ (e.g., original `Lap 5` spanning `5.00–6.00 km` after trimming `3.00 km` from start remains `Lap 5` spanning `2.00–3.00 km`).
  3. **Partial Lap Preservation & Bilingual Tooltips**: Any lap cut mid-lap ($> 5.0\text{ m}$ trimmed at start or end, retaining $> 1.0\text{ m}$ and $\ge 1$ active sample) is preserved (never dropped), displays an amber **`Partial` (`Parziale`)** pill badge, and exposes a pointer-transparent hover tooltip showing `Partial lap (trimmed at start/end): {TrimmedKm} km of {OrigKm} km` (bilingual per §7.5).
  4. **Phase Tag Preservation & Strict 18-Column In-Range Recalculation**: Retains FIT lap phase pills (`Active`, `Rest`, `Warm-Up`, `Cool-Down`) in Chart 7B `FIT Laps` view, and recalculates all 18 columns (and heatmap colors) strictly from in-range active running samples $[d_{\text{intStart},k},\; d_{\text{intEnd},k}]$—never copying untrimmed FIT lap summary fields.
  5. **Auto 1 km Splits Recomputation**: In `Auto 1 km Splits` mode (Chart 7B, Chart 3, Chart 4), cleanly recomputes `1.00 km` splits starting from `0.00 km` across the trimmed window (omitting only trailing micro-slivers $< 50\text{ m}$ with $< 10$ active samples).

#### `US-24` — Trimmed Downstream Recalculation, Adaptive Warm-Up Gate, Structured Run-Type Detection & Dual Sample Quick-Load
- **As a** runner and coach comparing unstructured long runs and structured interval/threshold workouts,
- **I want** decoupling gates, fatigue drift windows, and automatic run-type classification to adapt scientifically to the trimmed core block, and I want one-click access to both built-in sample runs,
- **So that** every score, coaching rule, and visual diagnostic remains physiologically accurate whether I analyze an untrimmed long run or an auto-trimmed `4x1600m Threshold` workout.
- **Acceptance Criteria**:
  1. **Adaptive Warm-Up Gate ($G_{\text{eff}}$) & Work-Bout `Pa:Hr` Isolation**: Implements §7.4.1 exactly ($G_{\text{eff}} = 0\text{ s}$ for `autoExplicitFit` with $\tau_{\text{trimStart}} \ge 180\text{ s}$; proportionally reduced for manual/heuristic start trims; unchanged when untrimmed) and surfaces status badges (`Warm-Up Gate: 0 min (Already Trimmed)`, `Warm-Up Gate: {Mins} min (Adjusted)`, `Short Window (< 10 min)`). For structured workouts with $\ge 2$ explicit `active` laps interleaved with $\ge 1$ `rest`/`recovery` laps, computes `Pa:Hr` strictly on `active` work-bout samples and displays the `Work-Bout Pa:Hr` / `Pa:Hr Frazioni Attive` badge on Chart 5 & Tier 1.
  2. **Re-Anchored `T1`/`T3` Windows**: Implements §7.4.2 ($T_1 = [0\%, 33\%]$ when start trimmed $\ge 180\text{ s}$; $T_3 = [67\%, 100\%]$ when end trimmed $\ge 300\text{ m}$; `[10%, 35%]` / `[70%, 95%]` when untrimmed to preserve 100% Sprint 1–3 invariance).
  3. **Upgraded `detectDefaultRunType` on Trim Changes**: Implements §7.4.3 Structured Active-Bout Rules `0A` (`interval_speed`) and `0B` (`tempo_threshold`), automatically re-classifying on trim changes unless `isRunTypeManualOverride == true`. On `25271317917.zip` auto-trimmed with Default Profile, deterministically classifies as `tempo_threshold` (`Tempo / Lactate Threshold (CV)`).
  4. **Dual Sample Quick-Load UX**: Upgrades `TopControlBar` and Empty State with a clean `Samples ▾` (`Esempi ▾`) quick-loader offering one-click loading of both `24915433799.zip` (Long Run) and `25271317917.zip` (`4x1600m Threshold`), preserving full untruncated readability (`US-19`).
  5. **Dual-Fixture Diagnostic Report & Visual Screenshot Suite (`docs/04-reviews/screenshots/`)**: Updates `scripts/generate-reports.sh` and the report/screenshot pipeline to emit comprehensive quantitative verification in `diagnostic-report.md` & `diagnostic-report.json` (untrimmed vs. trimmed metrics, explicit FIT detection, heuristic estimation, and free-slider mid-lap partial-lap alignment for **both** `24915433799.zip` and `25271317917.zip`) plus high-resolution screenshots of: (a) auto-trimmed `25271317917.zip` Trim Panel + Tier 1, (b) `25271317917.zip` Tier 4 `FIT Laps` view (`Lap 2–8` with phase pills & shifted ranges), (c) `24915433799.zip` Heuristic Suggestion Banner, (d) free-slider mid-lap trim proving `Partial` badge + tooltip + real `Lap N` alignment, and (e) Italian (`IT`) localization of the Activity Trimming UX.



---

## 8. Sprint 5 (v1.4 Evolution) — Interactive Trim & Lap Editor & Unified Single Source of Truth for Laps & Phases (`US-25` through `US-29`)

Following Client validation of Sprint 4 (`docs/01-product/feedback-log.md`, 2026-12-03) and Domain Expert scientific formalization (§8 of [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md)), **Sprint 5 (v1.4 Evolution)** elevates the top `ActivityTrimPanel` into a unified **`Activity Trim & Lap Editor`** (`Editor Taglio e Lap Attività`) that serves as the **single source of truth** for lap boundaries and physiological phases across the entire RunAnalyzer dashboard. Athletes can drag lap boundary pins smoothly on a dedicated top lane, right-click to split, merge, or label lap phases (`Warm-Up`, `Active`, `Rest`, `Cool-Down`, `Unstructured`), reset instantaneously to **`FIT Laps`** or **`Auto 1 km`**, and observe immediate real-time synchronization across Charts 1, 3, 4, 5, Tier 1, and Tier 4 (`Chart 7B`).

### 8.1 Sprint 5 UX Architecture & Interaction Design

1. **Single Source of Truth Architecture (Top Editor Controls, Tier 4 Follows)**:
   - **Header Upgrade (`Activity Trim & Lap Editor`)**:
     - Retains Sprint 4's collapsible laboratory card directly below `ActivityBanner`, workout metadata chips (`wkt_name`, `WorkoutTargetModality`), `TrimMode` pill, inline heuristic suggestion banner, and `View Full Activity` button.
     - Adds a compact **Lap Source Control Group** in the header row containing:
       - Live source badge pill: `FIT Laps (N)` / `Auto 1 km (N)` / `Custom Laps (N)` (`Lap FIT (N)` / `Auto 1 km (N)` / `Lap Personalizzati (N)`).
       - Two quick-reset buttons: **`FIT Laps`** (`Lap FIT`, restores original `.fit` boundaries & original `.fit` phases; falls back to `Auto 1 km` if 0 FIT laps exist) and **`Auto 1 km`** (`Auto 1 km`, partitions full run every `1.00 km` with `< 50 m` trailing micro-sliver absorption and neutral `LapPhase.unknown`).
     - Generalizes Sprint 4's `Re-Apply FIT Trim` button into a dynamic optional **`Apply Phase Trim`** (`Applica Taglio Fasi`) action shown whenever contiguous leading `Warm-Up` and/or trailing `Cool-Down` laps in the current editable lap list pass the core-block safety guardrail and differ from the active trim window by `> 5.0 m`.
   - **Tier 4 (`Chart 7B`) Simplification**:
     - Removes the redundant `Auto 1 km Splits | Recorded FIT Laps` segmented toggle from `SplitsHeatmapTable` so there is never a split-source mismatch between Chart 7B and the rest of the dashboard.
     - Replaces the toggle in Chart 7B's trailing header slot with a clean read-only source pill (`FIT Laps (N)` / `Auto 1 km (N)` / `Custom Laps (N)`) accompanied by a subtle secondary caption (`Synced with Trim & Lap Editor` / `Sincronizzato con Editor Taglio e Lap`).
   - **Session-Only Memory Scope**: Edited lap boundaries and manual phase tags live strictly in memory for the current session (zero `localStorage` persistence; automatically reset on page reload or when loading another `.fit`/`.zip` file).

2. **Dual-Lane Always-Active Track Ergonomics (Zero Gesture Collision)**:
   - The telemetry strip inside `Activity Trim & Lap Editor` is structured into **three cleanly separated vertical bands** sharing an identical horizontal distance coordinate mapping ($0.0 \rightarrow D_{\text{raw,total}}$):
     1. **Top Lane — Interactive Lap Marker & Phase Ribbon Track (`~28–32 px` height)**:
        - Renders contiguous color-coded lap phase blocks across the full raw run: **Amber** (`Warm-Up`), **Emerald** (`Active`), **Indigo** (`Rest`), **Purple** (`Cool-Down`), and subtle **Slate** (`Unstructured` / default auto-lap), with decluttered inline lap labels (`L1`, `L2`, …) where segment width permits.
        - Renders crisp interactive **draggable boundary pins** at every interior marker $b_1 \dots b_{K-1}$ (outer activity anchors $b_0 = 0.0$ and $b_K = D_{\text{raw,total}}$ are immutable). Each pin exposes a comfortable horizontal hit target (`~20–24 px`), hover highlight, horizontal resize cursor (`resizeLeftRight`), and a faint vertical dashed drop-line extending through the sparkline below.
        - Dragging a pin horizontally updates its position smoothly at **60 FPS** strictly clamped to $[b_{k-1} + 50\text{ m},\; b_{k+1} - 50\text{ m}]$ (preventing marker crossing and upholding the $\Delta d_{\min} = 50\text{ m}$ physiological guardrail), displays a live floating tooltip (`Lap K / Lap K+1 boundary: X.XX km` / `Confine Lap K / Lap K+1: X.XX km`), and commits full reactive dashboard recalculation on drag release.
     2. **Middle Band — Dual GAP + HR Mini Telemetry Sparkline (`~64–76 px` height)**:
        - Displays the full-run normalized **GAP Speed** (cyan) and **Heart Rate** (coral/amber) curves, shaded excluded trim overlays, subtle dashed lap boundary drop-lines, and a **fully localized micro-legend** (`GAP Speed` / `Passo GAP`, `Heart Rate` / `Freq. Cardiaca`).
     3. **Bottom Lane — Free-Range Continuous Trim Sliders (`~28–32 px` height)**:
        - Preserves Sprint 4's free-moving Start Trim and End Trim handles (`0.01 km` precision, strictly **no lap snapping**), isolated vertically from Top Lane pin gestures so the two controls never hijack each other.
   - **Compact Bilingual Interaction Hint Bar**: Rendered cleanly below the Bottom Lane / above the 3-part numeric readout bar (`Drag top pins to adjust laps • Right-click track to add, remove, or label phases` / `Trascina i pin in alto per spostare i lap • Clic destro per aggiungere, rimuovere o cambiare fase`).

3. **Dark-Laboratory Right-Click Context Menu**:
   - Native browser context menu is suppressed over the editor track canvas so right-clicking (`onSecondaryTapDown`) opens a crisp Flutter dark-laboratory popup menu anchored at the click position:
     - **Right-click inside a lap segment (away from existing markers)**:
       - Primary action: **`Add Lap Marker Here ({Km} km)`** (splits `Lap N` into two contiguous laps inheriting its phase and renumbering sequentially `1..K+1`; disabled with `Too close to boundary (min 50 m lap)` if `< 50 m` from `b_{k-1}` or `b_k`).
       - Phase section (`Set Phase for Lap {LapIndex}`): color-dot options for `Warm-Up`, `Active`, `Rest`, `Cool-Down`, and `Unstructured` (with checkmark on active phase).
     - **Right-click on an existing interior marker (`b_k`, within `~10–12 px` horizontal hit zone)**:
       - Primary destructive action: **`Remove Marker (Merge Lap {Left} & Lap {Right})`** (merges adjacent laps with dominant-segment phase inheritance and sequential renumbering `1..K-1`).
       - Adjacent phase controls: **`Set Phase for Lap {Left} (Left)`** and **`Set Phase for Lap {Right} (Right)`** allowing one-click phase updates on either bordering lap without closing and reopening the menu.

4. **Unified Visual Synchronization Across Charts 1, 3, 4, 5 & 7B**:
   - Every lap edit or reset updates a single projected `trimmedLaps` stream ($\mathcal{L}'$) rendered simultaneously in **Chart 1** (faint dashed vertical lap dividers + decluttered `L2`, `L3` top tags), **Chart 3** (Gait Phase & ORI Ribbon), **Chart 4** (Longitudinal L/R GCT Asymmetry bars), **Chart 5** (`Work-Bout Pa:Hr` isolation), **Tier 1** (`Health Scores`, `16 KPIs`, `Virtual Coach`, `RunTypeDetector`), and **Tier 4 (`Chart 7B`)**.

---

### 8.2 Sprint 5 Prioritized Backlog Summary (`US-25` – `US-29`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :--- | :--- |
| `US-25` | **Unified Full-Run Editable Lap Model & Dual Reset Controls (`FIT Laps` & `Auto 1 km`)** | `P0 - Critical` | `READY` |
| `US-26` | **Dual-Lane Interactive Lap Marker Track (Top Drag Pins + Bottom Trim Sliders)** | `P0 - Critical` | `READY` |
| `US-27` | **Right-Click Context Menu for Adding, Removing & Phase-Labeling Laps** | `P0 - Critical` | `READY` |
| `US-28` | **Manual Phase Propagation & Non-Intrusive Optional `Apply Phase Trim`** | `P0 - Critical` | `READY` |
| `US-29` | **Real-Time Unified Dashboard Sync (Charts 1, 3, 4, 5 & 7B) & Sprint 5 Evidence Suite** | `P0 - Critical` | `READY` |

---

### 8.3 Detailed User Stories & Acceptance Criteria (`US-25` – `US-29`)

#### `US-25` — Unified Full-Run Editable Lap Model & Dual Reset Controls (`FIT Laps` & `Auto 1 km`)
- **As a** runner inspecting and refining splits across an entire workout,
- **I want** the top `Activity Trim & Lap Editor` to act as the single source of truth for full-run laps with one-click `FIT Laps` and `Auto 1 km` reset buttons (and no duplicate toggle down in Tier 4),
- **So that** my lap definitions stay 100% consistent across every chart and table, remain independent of the active trim window, and can be reset cleanly at any time during my session.
- **Acceptance Criteria**:
  1. **Full-Run Zero-Gap `EditableLap` Partition**: Stores full-run laps $\mathcal{L} = (E_1, \dots, E_K)$ spanning $[0.0, D_{\text{raw,total}}]$ strictly in memory (no `localStorage` persistence; reset on reload or new file load), independent of `[d_trimStart, d_trimEnd]`.
  2. **Header Title, Source Pill & Dual Reset Buttons**: Upgrades `ActivityTrimPanel` header to `Activity Trim & Lap Editor` (`Editor Taglio e Lap Attività`), displays a live source pill (`FIT Laps (N)` / `Auto 1 km (N)` / `Custom Laps (N)`), and exposes two quick-reset buttons:
     - **`FIT Laps`** (`LapSource.fitOriginal`, default on file load): restores original `.fit` lap boundaries AND original resolved `.fit` phases (`isPhaseManuallyEdited = false`); automatically falls back to `Auto 1 km` if `.fit` contains `0` valid laps.
     - **`Auto 1 km`** (`LapSource.auto1Km`): partitions the full raw activity every `1000.0 m`, absorbs any final trailing micro-sliver `< 50.0 m` into the preceding lap (§8.1.2), and assigns neutral `LapPhase.unknown` to every lap.
  3. **Tier 4 (`Chart 7B`) Toggle Removal & Read-Only Sync Pill**: Removes the duplicate `Auto 1 km Splits | Recorded FIT Laps` segmented toggle from `SplitsHeatmapTable` and replaces it with a compact read-only source pill (`FIT Laps (N)` / `Auto 1 km (N)` / `Custom Laps (N)`) paired with the localized `Synced with Trim & Lap Editor` (`Sincronizzato con Editor Taglio e Lap`) hint.

#### `US-26` — Dual-Lane Interactive Lap Marker Track (Top Drag Pins + Bottom Trim Sliders)
- **As a** runner correcting misaligned watch lap presses or defining custom effort intervals,
- **I want** a dedicated Top Lane with color-coded lap phase segments and horizontally draggable boundary pins above the GAP+HR sparkline—completely separated from the Bottom Lane free-range Trim sliders,
- **So that** I can adjust any lap boundary smoothly and accurately without ever accidentally moving my trim sliders or crossing adjacent markers.
- **Acceptance Criteria**:
  1. **Top Lane Lap Phase Ribbon & Draggable Boundary Pins**: Displays contiguous phase-colored lap segments across $[0.0, D_{\text{raw,total}}]$ and interactive interior boundary pins ($b_1 \dots b_{K-1}$) with dashed vertical drop-lines extending across the middle GAP+HR sparkline.
  2. **Smooth 60 FPS Clamped Dragging (Zero Crossing)**: Dragging any interior pin moves smoothly at 60 FPS, clamped strictly to $[b_{k-1} + 50.0\text{ m},\; b_{k+1} - 50.0\text{ m}]$ (§8.1.3), renders a live floating distance tooltip (`Lap {Left} / Lap {Right} boundary: {Km} km` / bilingual §8.4), transitions `LapSource` to `LapSource.custom`, and commits full reactive recalculation upon drag release (`onHorizontalDragEnd`). Outer anchors $b_0 = 0.0$ and $b_K = D_{\text{raw,total}}$ remain immovable.
  3. **Zero Gesture Collision with Bottom Trim Sliders**: Top Lane pin drags and Bottom Lane free-range continuous trim slider drags occupy distinct vertical gesture zones and never interfere with each other.
  4. **Localized Hint Bar, Sparkline Legend & Scroll Safety**: Renders the compact bilingual interaction hint bar (`Drag top pins to adjust laps • Right-click track to add, remove, or label phases`), localizes the sparkline micro-legend (`GAP Speed` / `Passo GAP`, `Heart Rate` / `Freq. Cardiaca`), and preserves non-blocking vertical trackpad/mouse-wheel scrolling (`US-13`).

#### `US-27` — Right-Click Context Menu for Adding, Removing & Phase-Labeling Laps
- **As a** runner customizing an activity's lap structure and workout phases,
- **I want** to right-click anywhere along the Trim & Lap Editor track to split a lap, merge two adjacent laps by removing a marker, or assign a physiological phase,
- **So that** I can quickly reconstruct fartleks, split long repeats into halves (e.g., `1600 m` into `2 x 800 m`), or remove stray watch button presses with minimal clicks.
- **Acceptance Criteria**:
  1. **Native Browser Context Menu Suppression**: Suppresses the browser's default right-click menu on the Trim & Lap Editor track so `onSecondaryTapDown` consistently opens a styled dark-laboratory Flutter context menu at the click point.
  2. **Segment Right-Click Menu (Away from Existing Markers)**:
     - **`Add Lap Marker Here ({Km} km)`**: Splits `Lap k` at `d_new` into two contiguous laps inheriting `Lap k`'s phase, renumbers all full-run laps sequentially `1..K+1`, and switches to `LapSource.custom`. If `d_new` is `< 50.0 m` from either boundary (`b_{k-1}` or `b_k`), renders disabled with `Too close to boundary (min 50 m lap)` (`Troppo vicino al bordo (lap minimo 50 m)`).
     - **`Set Phase for Lap {LapIndex}`**: Allows selecting `Warm-Up`, `Active`, `Rest`, `Cool-Down`, or `Unstructured` (`LapPhase.unknown`), updating `phase` and `isPhaseManuallyEdited = true` immediately.
  3. **Existing Marker Right-Click Menu (On Interior Pin `b_k`)**:
     - **`Remove Marker (Merge Lap {Left} & Lap {Right})`**: Removes interior marker `b_k`, merges `Lap k` and `Lap k+1` using dominant-segment phase inheritance (longer segment wins; tie preserves leading `Lap k` per §8.1.3), renumbers all full-run laps sequentially `1..K-1`, and switches to `LapSource.custom`.
     - **Adjacent Lap Phase Controls**: Exposes **`Set Phase for Lap {Left} (Left)`** and **`Set Phase for Lap {Right} (Right)`** so the user can also change either bordering lap's phase directly from the marker menu.

#### `US-28` — Manual Phase Propagation & Non-Intrusive Optional `Apply Phase Trim`
- **As a** runner who manually tags intervals (`Active`/`Rest`) or warm-up/cool-down laps on an unstructured run,
- **I want** my manual `Active`/`Rest` labels to unlock `Work-Bout Pa:Hr` and structured run-type detection automatically, while `Warm-Up`/`Cool-Down` labels never hijack my trim sliders unless I click `Apply Phase Trim`,
- **So that** unstructured workouts gain the same clinical sports-science precision as programmed Garmin FIT workouts without unexpected UI jumps.
- **Acceptance Criteria**:
  1. **Uniform Downstream Physiological Activation**: Downstream engines evaluate `trimmedLaps` identically regardless of whether phases came from `.fit` metadata or manual editing (§8.2.2):
     - $\ge 2$ `Active` laps interleaved with $\ge 1$ `Rest` lap in `trimmedLaps` activates `Work-Bout Pa:Hr` (Chart 5 + Tier 1 KPI `4.2` + bilingual badge) and triggers `RunTypeDetector` Rules `0A`/`0B` (when `isRunTypeManualOverride == false`), cascading cleanly to Health Scores, 16 KPI thresholds, and Virtual Coach rules.
     - Clearing structured phases (e.g., clicking `Auto 1 km` or re-labeling `Rest` laps to `Active`/`Unstructured`) cleanly deactivates `Work-Bout Pa:Hr`.
  2. **Zero Forced Slider Jumps**: Manually assigning `Warm-Up` or `Cool-Down` to any lap never automatically alters `[d_trimStart, d_trimEnd]`.
  3. **Dynamic Optional `Apply Phase Trim` (`Applica Taglio Fasi`)**: Continuously evaluates leading contiguous `Warm-Up` prefix and trailing contiguous `Cool-Down` suffix on the editable lap list $\mathcal{L}$ (enforcing §7.1.3 core-block guardrails). Whenever valid phase-derived bounds differ from the active trim window by `> 5.0 m`, displays a one-click **`Apply Phase Trim`** button (generalizing Sprint 4's `Re-Apply FIT Trim`). Clicking it applies those boundaries and sets Adaptive Warm-Up Gate $G_{\text{eff}} = 0.0\text{ s}$ whenever the excluded leading warm-up is $\ge 180\text{ s}$.

#### `US-29` — Real-Time Unified Dashboard Sync (Charts 1, 3, 4, 5 & 7B) & Sprint 5 Evidence Suite
- **As a** runner and coach evaluating biomechanical telemetry across all four dashboard tiers,
- **I want** every lap boundary edit, phase assignment, or source reset in the Trim & Lap Editor to update Charts 1, 3, 4, 5, Tier 1, and Tier 4 (`Chart 7B`) immediately in unison,
- **So that** I can visually correlate exact lap boundaries on the time-series explorer with gait phases, bilateral asymmetry, cardiac decoupling, and per-lap heatmap metrics.
- **Acceptance Criteria**:
  1. **Single Projection Pipeline ($\mathcal{L} \rightarrow \mathcal{L}'$)**: Slicing full-run `editableLaps` by `[d_trimStart, d_trimEnd]` produces the canonical `trimmedLaps` list preserving full-run sequential `Lap N` numbering (offset accurately after trimmed leading laps), shifted re-zeroed spans (`0.00 km`), `Partial` flags (`5.0 m` tolerance), phase pills, and strictly in-range recalculated 18 columns.
  2. **Chart 1 Vertical Lap Markers & Decluttering Guard**: Overlays faint dashed vertical boundary lines ($\sim 18\%$ opacity) at every interior boundary $d'_{\text{end},j} \in (0, D'_{\text{trimmed}})$ (or projected $\tau'_{\text{end},j}$ in Time X-axis mode) with compact `L2`, `L3`, … top tags matching Chart 7B's exact numbering; dynamically thins top labels whenever consecutive label spacing is `< 28 px` so dense 29-lap runs never overlap text.
  3. **Charts 3, 4, 5, Tier 1 & Chart 7B Lockstep Sync**: Chart 3 (Gait Phase & ORI Ribbon), Chart 4 (Longitudinal L/R GCT Asymmetry bars), Chart 5 (`Work-Bout Pa:Hr`), Tier 1 (`Health Scores`, `16 KPIs`, `Coach`, `RunType`), and Chart 7B (`SplitsHeatmapTable`) all bind exclusively to `trimmedLaps` and update immediately on any lap mutation or reset (`FIT Laps` / `Auto 1 km`).
  4. **Sprint 5 Dual-Fixture Diagnostic Report & Visual Screenshots (`15`–`18`)**: Updates `scripts/generate-reports.sh` and report/screenshot generators in Docker to verify Scenarios A & B (§8.3.2) quantitatively in `diagnostic-report.md` & `diagnostic-report.json` and emit 4 high-resolution Golden PNG screenshots in `docs/04-reviews/screenshots/`:
     - `15-sprint5-dual-lane-trim-lap-editor.png` — Dual-lane `Activity Trim & Lap Editor` (`25271317917.zip`) with draggable Top Lane lap pins & phase ribbon, Bottom Lane trim sliders, `FIT Laps` / `Auto 1 km` reset buttons, localized legend, and hint bar.
     - `16-sprint5-mid-repeat-split-unified-sync.png` — Mid-repeat `Lap 2` split (`2 x 800 m` at `2.71 km`) synchronized live across Chart 1 vertical dashed markers (`L2`–`L9`), Chart 3/4, and Chart 7B (`Custom Laps (8)` read-only pill, no duplicate toggle).
     - `17-sprint5-context-menu-and-phase-trim.png` — Dark-laboratory right-click context menu & manual `Warm-Up` phase labeling exposing non-intrusive `Apply Phase Trim` on `24915433799.zip`.
     - `18-sprint5-lap-editor-italian-ui.png` — Complete Italian (`IT`) localization (`Editor Taglio e Lap Attività`, `Passo GAP` / `Freq. Cardiaca`, `Lap FIT`, `Auto 1 km`, `Applica Taglio Fasi`, Italian hint bar, and Tier 4 `Sincronizzato con Editor Taglio e Lap`).

---

## 9. Pre-Publication Readiness — Clean Empty Startup State (`US-30`)

In preparation for publishing RunAnalyzer on a client-managed host, the application must launch cleanly without auto-loading any personal/reference activity data.

#### `US-30` — Clean Empty Startup State with Primary Upload CTA, Sample Selection & Local-Processing Privacy Notice
- **As a** visitor opening a published instance of RunAnalyzer,
- **I want** the application to start with no activity loaded and present a clear entry screen with a primary `.FIT` / `.ZIP` upload CTA, direct access to the built-in sample workouts, and a local-processing privacy note,
- **So that** I immediately know how to upload my own run or explore a sample without seeing someone else's workout pre-loaded on screen.
- **Acceptance Criteria**:
  1. **No Auto-Load on Startup**: `AppController.initialize()` resolves locale preferences and initializes `ProfileRepository` (leaving the default runner profile unchanged) without automatically loading any `.fit` or `.zip` sample activity (`analyzedActivity == null`).
  2. **Centered Empty-State Landing Card (`DashboardScreen`)**:
     - Displays a prominent primary **Upload `.FIT` / `.ZIP` File** CTA button (`Carica file .FIT / .ZIP` in Italian) invoking the file picker for both `.fit` and `.zip` activity files.
     - Displays secondary buttons for selecting either built-in sample activity (`Long Run — 28.9 km` and `4x1600m Threshold — 12.1 km`). The `Samples ▾` dropdown is removed from `TopControlBar` so the top navigation remains uncluttered and sample selection lives exclusively on the initial landing screen.
     - Displays a clear bilingual privacy note confirming 100% client-side browser processing (`100% local browser processing — your activity files never leave your device.` / `Elaborazione 100% locale nel browser — i tuoi file di attività non lasciano mai il tuo dispositivo.`).
  3. **No Close/Reset-to-Empty Action Required**: Once an activity is loaded, users can upload another file directly via `TopControlBar`; no explicit "close activity" button is required.
  4. **Default Runner Profile Preserved**: Existing default runner profile parameters remain unchanged.


---

## 10. Sprint 6 (v1.5 Evolution) — Full Mobile & Responsive Web UI (`US-31` through `US-36`)

Following public deployment (`v1.4.2`), client smartphone testing (`docs/01-product/feedback-log.md`, 2026-12-07), a complete line-by-line UI audit, and Domain Expert scientific visualization guidelines (§9 of [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md)), **Sprint 6 (v1.5 Evolution)** transforms RunAnalyzer into a seamless responsive web application across **smartphones (portrait & landscape), tablets, and desktops** with **zero desktop regressions (`>= 1024 px`)**.

### 10.1 Canonical Responsive Breakpoints & Interaction Model

| Layout Class | Viewport Width | Target Devices | Navigation & Density | Tooltip / Context Input |
| :--- | :---: | :--- | :--- | :--- |
| **`Mobile`** | `< 600 px` | Smartphones portrait (`375×812`, `390×844`) | Compact 2-row `TopControlBar`, scrolling `ActivityBanner`, `12 px` page gutters, 2×2 Pillars, 2-col KPI grid (`>= 340 px`), full-screen modal sheets, frozen `SPLIT` table col | Tap → scrollable dark-lab Bottom Sheet (`showModalBottomSheet`); track tap/long-press + `"Edit Laps"` sheet |
| **`Tablet / Landscape Phone`** | `600 px – 1023 px` | Smartphones landscape (`812×375`), tablets (`768×1024`) | Wrapped compact `TopControlBar`, scrolling `ActivityBanner`, `16 px` gutters, 2-col KPIs, stacked `SectionCard` controls when needed, responsive Profile modal | Tap → Bottom Sheet (and mouse hover if mouse pointer present) |
| **`Desktop`** | `>= 1024 px` | Laptops & monitors (`1280+`, `1440×900`, `1920×1080`) | Single-row `TopControlBar`, full-width scrolling `ActivityBanner` (non-sticky, wide balanced layout — `US-50`), `860×620` Master-Detail Profile dialog, 4-col KPI grid | Non-blocking hover popovers (`OverlayPortal` + `IgnorePointer`, `US-13`) + right-click `showMenu` on Lap Editor (plus `"Edit Laps"` convenience access) |

### 10.2 Sprint 6 Prioritized Backlog Summary (`US-31` – `US-36`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :---: |
| `US-31` | **Responsive App Shell, Adaptive Top Navigation, Scrolling Mobile Activity Banner & Viewport Hygiene** | `P0 - Critical` | `READY` |
| `US-32` | **Responsive Profile Manager Modal (Full-Screen Keyboard-Safe Sheet on Mobile, Master-Detail on Desktop)** | `P0 - Critical` | `READY` |
| `US-33` | **Touch-First Scientific Bottom Sheets for All Tooltips, Pillars, Chart Guides & Table Headers** | `P0 - Critical` | `READY` |
| `US-34` | **Responsive Activity Trim & Lap Editor, Touch Action Sheet & Dedicated `"Edit Laps"` List Sheet** | `P0 - Critical` | `READY` |
| `US-35` | **Responsive Tiers 1–3 Layout, Mobile Chart Readability (Charts 1–7A) & Chart 1 Y-Axis Inversion Fix** | `P0 - Critical` | `READY` |
| `US-36` | **Tier 4 Splits Heatmap Table Frozen `SPLIT` Column & Sprint 6 Responsive Verification Suite (`19`–`24`)** | `P0 - Critical` | `READY` |

---

### 10.3 Detailed User Stories & Acceptance Criteria (`US-31` – `US-36`)

#### `US-31` — Responsive App Shell, Adaptive Top Navigation, Scrolling Mobile Activity Banner & Viewport Hygiene
- **As a** runner opening RunAnalyzer on a smartphone (portrait or landscape) or tablet,
- **I want** the top navigation bar, empty state landing screen, and activity summary banner to fit cleanly with zero horizontal overflow while keeping maximum screen space for my scores and charts,
- **So that** the app looks native and polished from the first frame on any screen size without changing the desktop experience.
- **Acceptance Criteria**:
  1. **Mobile Web Viewport, Safe Areas & PWA Orientation Hygiene (`web/index.html`, `web/manifest.json`, `DashboardScreen`)**:
     - `web/index.html` adds `viewport-fit=cover`, `<meta name="color-scheme" content="dark">`, `<meta name="theme-color" content="#0b0f19">`, `html, body { color-scheme: dark; background-color: #0b0f19; height: 100%; }`, and updates `#loading-indicator` to `height: 100dvh` (with `100vh` fallback); `web/manifest.json` sets both `"background_color"` and `"theme_color"` to `"#0b0f19"` and `MaterialApp.color` is set to `LabTheme.background` (`#0B0F19`) so Android WebAPK status bars and bottom gesture navigation bars share a uniform `#0b0f19` dark backdrop instead of mismatched cyan/light system chrome.
     - `web/manifest.json` omits the `"orientation"` member so installed mobile PWAs (e.g., Android Chrome WebAPKs) never force landscape lock and always allow natural portrait/landscape rotation while respecting the OS rotation lock.
     - `web/manifest.json` explicitly declares both `"purpose": "any"` (`icons/Icon-192.png`, `icons/Icon-512.png`) and full-bleed `"purpose": "maskable"` (`icons/Icon-maskable-192.png`, `icons/Icon-maskable-512.png`, solid `#12314A` background with the `#0EA5E9` line-chart glyph centered inside the W3C 80% / Android 66dp safe zone) icons so Android WebAPKs render native full-bleed adaptive icons without a legacy white circular plate or clipped borders.
     - `DashboardScreen` wraps its root layout in `SafeArea` so iOS notches, Dynamic Islands, and bottom home indicators never obscure controls.
  2. **Adaptive `TopControlBar` (`Zero Overflow` at `375 px`, `768 px`, `812 px`, `1440 px`)**:
     - On `Desktop (>= 1024 px)`: preserves the exact single-row layout.
     - On `Mobile / Tablet (< 1024 px)`: adapts into a clean compact 2-row (or wrapped) header:
       - **Row 1**: Compact Brand Logo (`RUNANALYZER`), `EN | IT` pill, compact `Upload` button, and Profile Manager icon button.
       - **Row 2** (compact context bar): Active `RunnerProfile` selector and (when an activity is loaded) `SessionRunType` selector + Auto/Manual badge + `Reset` link, using `Expanded`/`Flexible` constraints so no dropdown or badge ever overflows horizontally.
  3. **Scrolling `ActivityBanner` on Mobile & Tablet (`< 1024 px`)**:
     - On `< 1024 px` (both portrait and landscape phones), `ActivityBanner` renders inside the main `SingleChildScrollView` immediately above `ActivityTrimPanel` so the user gets full vertical reading space for Tiers 1–4. On Desktop (`>= 1024 px`), retains existing pinned placement.
     - `_sensorBadge` wraps text in `Flexible` to prevent narrow-screen badge overflow; removes stray fixed `SizedBox` inside `Wrap`.
  4. **Responsive Empty State (`US-30` Enhancement)**:
     - Reduces outer and inner card padding on `< 600 px` (`12–16 px` instead of `24 + 32 px`) and gives the primary Upload CTA and dual Sample buttons generous touch-friendly sizing (`minHeight >= 44 px`).

#### `US-32` — Responsive Profile Manager Modal (Full-Screen Keyboard-Safe Sheet on Mobile, Master-Detail on Desktop)
- **As a** runner editing my weight, leg length, LTHR, or threshold pace on a smartphone,
- **I want** the Profile Manager to adapt into a clean full-screen mobile sheet with stacked inputs and keyboard-safe scrolling,
- **So that** I can switch, create, edit, duplicate, or delete runner profiles smoothly on a phone without horizontal overflow or cramped inputs.
- **Acceptance Criteria**:
  1. **Desktop Parity (`>= 900 px`)**: Retains the existing `860 × 620` side-by-side Master-Detail `Dialog`.
  2. **Mobile / Tablet Adaptive Layout (`< 900 px`)**:
     - Adapts cleanly to viewport bounds (`insetPadding: EdgeInsets.all(8)` or full-screen dark-lab sheet with `SafeArea`) and respects `MediaQuery.viewInsetsOf(context).bottom` when the soft keyboard opens.
     - **Responsive Header**: Title (`Flexible`) + compact `Import FIT` action (when activity loaded) + `Close` icon with zero horizontal overflow.
     - **Profile Picker Strip**: Replaces the `250 px` left sidebar with a compact top profile selector (dropdown or horizontal scrollable chips showing active badge) + `+ New` button.
     - **Responsive Form Grid**: Stacks Anthropometrics (`Weight`, `Height`, `Leg Length`) and Physiological Anchors (`Rest HR`, `Max HR`, `LTHR`, `Threshold Pace`) into comfortable **2-column** (on `>= 360 px`) or **1-column** (`< 360 px`) rows so every label and numeric input is readable and easy to tap.
     - **Wrapped Action Bar**: `Save & Apply Live`, `Duplicate`, and `Delete` wrap cleanly with full reactivity (`US-14` preserved).

#### `US-33` — Touch-First Scientific Bottom Sheets for All Tooltips, Pillars, Chart Guides & Table Headers
- **As a** runner inspecting biomechanical metrics on a touchscreen device without a mouse cursor,
- **I want** tapping any KPI card, Health Score/Pillar gauge, `ⓘ How to read` guide badge, Tier 4 column header (`ⓘ`), or `Partial` lap badge to slide up a clean scrollable bottom sheet,
- **So that** I can read every formula, explanation, 3-zone target range, and calibration driver comfortably on my phone.
- **Acceptance Criteria**:
  1. **Zero-Truncation Scientific Fidelity (§9.3)**: Every mobile bottom sheet renders 100% of the underlying `MetricTooltipSpec`, `SplitColumnTooltipSpec`, or `ChartReadingGuideSpec` (Header + Formula, Section 1 *What It Is / What It Shows*, Section 2 *Running Impact / How to Read*, Section 3 complete 3-zone `Optimal` / `Monitor` / `Action Needed` ranges + `Calibration Drivers`, or *Target & Interpretation*) inside a `SingleChildScrollView` capped at `<= 85%` viewport height with drag handle, `Close` / `Chiudi` button, swipe-down, and tap-outside dismissal.
  2. **Unified Dual Input (`Desktop Hover` + `Mobile Tap`)**:
     - On `Desktop (>= 1024 px)`: preserves existing non-blocking hover popovers (`OverlayPortal` + `IgnorePointer`, `US-13`), clamped safely inside viewport width (`min(340/360, screenWidth - 32)`).
     - On `Mobile / Tablet (< 1024 px)`: tapping any `MetricTooltip`, `ScientificHeaderTooltip`, or `ChartInfoTooltip` opens the dark-lab modal bottom sheet without interfering with vertical/horizontal page scrolling.
     - Subtle visual affordance (e.g., compact `ⓘ` indicator on KPI cards/pillars on narrow viewports) signals tappability clearly.

#### `US-34` — Responsive Activity Trim & Lap Editor, Touch Action Sheet & Dedicated `"Edit Laps"` List Sheet
- **As a** runner trimming warm-ups/cool-downs or refining laps on a smartphone touchscreen,
- **I want** the Activity Trim & Lap Editor to fit cleanly on small screens, let me tap/long-press the track for quick actions, and offer a dedicated `"Edit Laps"` (`"Modifica Lap"`) thumb-friendly list sheet,
- **So that** I can split/merge laps and assign phases (`Warm-Up`, `Active`, `Rest`, `Cool-Down`, `Unstructured`) accurately even on 20–29 lap workouts without needing a mouse right-click.
- **Acceptance Criteria**:
  1. **Responsive `ActivityTrimPanel` Layout**:
     - **Header (`< 768 px`)**: Stacks title + status pills above a wrapped action bar (`FIT Laps`, `Auto 1 km`, **`Edit Laps` / `Modifica Lap`**, `Apply Phase Trim`, `View Full Activity`) with zero overflow.
     - **Heuristic Suggestion Banner (`< 600 px`)**: Stacks `Apply Suggested Trim` & `Dismiss` buttons cleanly below the rationale text.
     - **3-Part Numeric Readout Bar (`< 600 px`)**: Displays the highlighted `Analyzed Core Block` tile full-width on top, with `Start Trim` and `End Trim` side-by-side (`50% / 50%`) below.
  2. **Touch-Ergonomic `LapEditorTrack` & Bottom Action Menu**:
     - Expands touch lanes on `< 600 px` (Top Lane `>= 44 px`, Bottom Trim Slider `>= 40 px`, pin hit radius `>= 22 px` on touch) while keeping vertical separation between Lap Pins and Trim Sliders (`US-26`).
     - Supports **long-press (and tap on non-dragged track)** on mobile/tablet to open a styled **Bottom Action Sheet** exposing the exact same actions as desktop right-click (`Add Lap Marker Here ({Km} km)` / `Remove Marker (Merge Lap X & Lap Y)` + phase selectors for the target/adjacent laps). Desktop right-click `showMenu` remains unchanged.
     - Updates hint bar text dynamically for touch viewports (localized bilingual touch hint replacing `"Right-click"` on `< 1024 px`).
  3. **Dedicated `"Edit Laps"` (`"Modifica Lap"`) List Sheet (Client Option A)**:
     - Accessible via a prominent compact button in `ActivityTrimPanel` (available on mobile/tablet and desktop).
     - Renders a scrollable full-run list of all `EditableLap` items (`Lap 1`…`Lap K`), each showing Lap #, distance range (`0.00 – 1.91 km`), length (`1.91 km`), current color-coded phase selector (`Warm-Up`, `Active`, `Rest`, `Cool-Down`, `Unstructured`), a **Split at Midpoint** action (disabled when `lap.distanceM < 100.0 m` so both halves obey the `50.0 m` minimum guardrail), and a **Merge with Next** action (for `k < K`).
     - Enforces 100% of Sprint 5 §8.1–8.3 biomechanical invariants (zero-gap partition, `50.0 m` min lap length, dominant-segment phase inheritance, zero forced trim-slider jumps, real-time sync across Tiers 1–4, and session-only state).

#### `US-35` — Responsive Tiers 1–3 Layout, Mobile Chart Readability (Charts 1–7A) & Chart 1 Y-Axis Inversion Fix
- **As a** runner studying my biomechanics and charts in portrait or landscape on my phone,
- **I want** every dashboard card, KPI grid, legend, and chart canvas across Tiers 1–3 to render cleanly with accurate axes, zero clipped bars, zero overlapping labels, and touch crosshair scrubbing,
- **So that** mobile visual analysis is just as clear and scientifically accurate as desktop.
- **Acceptance Criteria**:
  1. **Responsive `SectionCard` Header**: On `< 768 px`, places `tierBadge`, title/subtitle, and `ⓘ How to read` cleanly in the top row and wraps `trailing` controls (dropdowns, mode toggles, KPI badges, sync hints) into a dedicated full-width sub-row below — eliminating overflow across Charts 1, 2, 5, 7A, and 7B.
  2. **Tier 1 Responsive Ergonomics**:
     - `HealthScorePanel`: Renders the 4 Health Pillars as a clean **2×2 grid** on `< 600 px` (preserves 4-across `Row` on `>= 600 px`).
     - `KpiCardsGrid`: Renders **2 columns** on `340–650 px` mobile screens (`1 col` only if `< 340 px`, `2 cols` on `650–950 px`, `4 cols` on `> 950 px`) with compact non-overflowing card headers.
     - `VirtualCoachPanel`: Wraps `_strengthBadge` text in `Flexible` so long localized strength titles wrap gracefully without overflowing.
  3. **Tier 2 — Chart 1 (`SynchronizedExplorerChart`)**:
     - Externalizes the series legend (`— Primary  --- Secondary`) into a compact `Wrap` row above the canvas (§9.1.1).
     - **Scientific Axis Fix (§9.2)**: Fixes primary Y-axis label inversion so all 6 non-`paceGap` tracks (`heartRate`, `powerRe`, `cadenceStep`, `gctFlight`, `stiffnessVo`, `gctBalance`) display `maxPrimary` at **TOP** and `minPrimary` at **BOTTOM** (while `paceGap` keeps faster/lower min/km at top). Expands `gctBalance` Y-axis bounds to include `[49.5, 50.5]` and plots the dashed `50% Symmetric` line on that shared scale.
     - Adds **touch tap-down and horizontal drag crosshair scrubbing** (using horizontal drag recognizer so vertical page scrolling is never hijacked) paired with a compact wrapped live readout bar and localized mobile touch hint (`Tap or drag chart to inspect` / `Tocca o trascina sul grafico per ispezionare`).
     - Applies `>= 36.0 px` mobile `L*` tag decluttering guard (`>= 28.0 px` on desktop) below `y >= 22.0 px`.
  4. **Tier 3 — Charts 2–7A (§9.1.2–9.1.4)**:
     - Converts all non-wrapping `Row` legends/headers to `Wrap` or responsive stacked layouts (Charts 3, 4, 5, 7A).
     - **Charts 3 & 4**: Implements §9.1.2 two-tier adaptive bar geometry (`M_side = 12–16 px` on `< 600 px`, `p_min = 9.0 px/split`, `p_scroll >= 12.0–14.0 px/split`) with automatic horizontal scroll + localized swipe hint (`Swipe to inspect all {Count} laps →` / `Scorri per vedere tutti i {Count} lap →`) whenever `N` splits exceed fit-to-width, guaranteeing **zero right-edge bar clipping** on 29-lap runs. Stacks Chart 4's top Left/Badge/Right summary cleanly on `< 600 px`.
     - **Chart 6 (`PaceBucketProfileChart`)**: Renders X-axis pace bucket labels rotated (`-35°` to `-45°`) or stacked 2-line on `< 480 px` with `>= 4 px` collision thinning / horizontal scroll fallback so pace labels never overlap.
     - **Chart 7A (`FatigueDriftRadarChart`)**: Uses quadrant-aware outer vertex label anchoring (top/bottom centered, right left-aligned outside, left right-aligned outside with soft wrapping) and side-label clearance (`>= 72–82 px`/side) so all 6 English & Italian labels never overlap the hexagon or clip outside the canvas.

#### `US-36` — Tier 4 Splits Heatmap Table Frozen `SPLIT` Column & Sprint 6 Responsive Verification Suite (`19`–`24`)
- **As a** runner inspecting all 18 split/lap columns on a smartphone,
- **I want** the `SPLIT` (Lap / Km) column frozen on the left while I swipe horizontally across metrics, and I want automated visual & layout verification across mobile, tablet, and desktop viewports,
- **So that** I always know which kilometer or lap I am reading and can trust that every screen works cleanly on any device.
- **Acceptance Criteria**:
  1. **Frozen Column 1 (`SPLIT`) + Synchronized Horizontal Scroll (`SplitsHeatmapTable`)**:
     - Freezes Column 1 (`SPLIT`, width `~116–132 px`, subtle right shadow/border divider) displaying Lap/Km #, color-coded Phase pill, tappable `Partial` badge, and shifted `start–end km` span.
     - Renders Columns 2–18 (`DIST` through `ORI`) inside a horizontally scrollable area with a visible scrollbar + localized swipe hint (`Scroll metrics →` / `Scorri metriche →` on `< 1024 px`).
     - Enforces strictly synchronized `headingRowHeight` and `dataRowHeight` between the frozen Column 1 and scrolling Columns 2–18 across every row (zero vertical misalignment).
     - All 18 column headers open their full 3-zone scientific breakdown (hover popover on desktop `>= 1024 px`, scrollable bottom sheet on tap `< 1024 px`).
  2. **Zero-Overflow Automated Responsive Test Suite**:
     - Automated Flutter widget tests inside Docker verify `0` layout/RenderFlex overflow exceptions across **`375×812` (Mobile Portrait)**, **`812×375` (Mobile Landscape)**, **`768×1024` (Tablet)**, and **`1440×900` (Desktop)** for Empty State, `24915433799.zip` (29 laps), and `25271317917.zip` (structured 4x1600m), in both `EN` and `IT`, plus unit/widget verification of Chart 1 Y-axis label ordering, bottom-sheet tooltips, `"Edit Laps"` sheet split/merge/phase mutations, and frozen Tier 4 `SPLIT` column sync.
  3. **Sprint 6 Mobile & Tablet Visual Evidence Suite (`docs/04-reviews/screenshots/19`–`24`)**:
     - Extends `scripts/generate-reports.sh` and golden screenshot tests inside Docker to emit 6 new visual verification PNGs (while preserving existing desktop PNGs `01`–`18` regression-free):
       - `19-sprint6-mobile-portrait-empty-and-header.png` (`390×844` — Clean mobile startup Empty State + adaptive TopControlBar)
       - `20-sprint6-mobile-portrait-tier1-trim-coach.png` (`390×844` — Loaded `25271317917.zip`: scrolling ActivityBanner, responsive ActivityTrimPanel, 2×2 Pillars, 2-col KPI grid, Virtual Coach)
       - `21-sprint6-mobile-portrait-charts-tier2-tier3.png` (`390×844` — `24915433799.zip` 29-lap mobile charts: Chart 1 fixed Y-axis + external legend, Charts 3 & 4 scrollable with zero clipping, Chart 6 clean labels, Chart 7A quadrant-anchored radar)
       - `22-sprint6-mobile-portrait-tier4-frozen-and-sheet.png` (`390×844` — Tier 4 Splits Table with frozen `SPLIT` column scrolled horizontally + tap-triggered 3-zone Scientific Bottom Sheet)
       - `23-sprint6-mobile-edit-laps-and-profile-sheets.png` (`390×844` — Touch-friendly `"Edit Laps"` (`"Modifica Lap"`) list sheet and responsive Mobile Profile Manager sheet in Italian `IT`)
       - `24-sprint6-mobile-landscape-and-tablet.png` (`812×375` landscape / `768×1024` tablet verification showing full-width chart ergonomics and non-pinned banner)

### 10.4 Sprint 6 Bilingual Copy Keys (`en` / `it`)

| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `mobileChartSwipeLapsHint(count)` | `Swipe to inspect all {count} laps →` | `Scorri per vedere tutti i {count} lap →` |
| `mobileTableScrollMetricsHint` | `Scroll metrics →` | `Scorri metriche →` |
| `mobileExplorerTouchHint` | `Tap or drag chart to inspect` | `Tocca o trascina sul grafico per ispezionare` |
| `mobileEditLapsBtn` | `Edit Laps` | `Modifica Lap` |
| `mobileEditLapsTitle` | `Edit Laps & Phases` | `Modifica Lap e Fasi` |
| `mobileSplitLapBtn` | `Split` | `Dividi` |
| `mobileMergeNextBtn` | `Merge ↓` | `Unisci ↓` |
| `mobileLapEditorHintBar` | `Drag pins to move laps • Tap/long-press track or use Edit Laps to split, merge & label phases` | `Trascina i pin per spostare i lap • Tocca/tieni premuto o usa Modifica Lap per dividere, unire e cambiare fase` |
| `mobileSheetCloseBtn` | `Close` | `Chiudi` |


---

## 11. Sprint 7 (v1.6 Evolution) — Lap & Phase Filter Editor, Non-Contiguous Biomechanics & Heuristic Lap Tagging (`US-37` through `US-42`)

Following real-world client training feedback (`docs/01-product/feedback-log.md`, 2026-12-07) and Domain Expert scientific formalization (§10 of [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md)), **Sprint 7 (v1.6 Evolution)** eliminates continuous start/end trim sliders and mid-lap `Partial` slicing completely, replacing them with **Lap-Phase-Based Activity Filtering** and **Hybrid Per-Lap Include/Exclude Overrides** directly coupled to the full-run `EditableLap` & Phase Editor. Athletes analyzing structured interval workouts (such as `4x1600m Threshold + 3 min Rest` in `25271317917.zip`) now isolate pure `Active` work bouts by default—eliminating interleaved recovery-jog contamination from every KPI, Health Pillar Score, Virtual Coach rule, and Chart 1–7B—while unstructured runs (`24915433799.zip`) load 100% unfiltered with a repurposed one-click heuristic action that creates editable, revertible `Warm-Up` / `Cool-Down` laps.

### 11.1 Sprint 7 UX Architecture (Desktop `>= 1024 px` & Mobile/Tablet `< 1024 px`)

1. **Upgraded Top Control Panel — `Lap & Phase Filter Editor` (`Editor Lap e Filtro Fasi`)**:
   - **Legacy Controls Removed**: Removes Bottom-Lane continuous `RangeSlider`, 3-tile Start/End Trim readouts, `Apply Phase Trim`, `View Full Activity`, and `Partial` mid-lap cut indicators/tooltips across the entire dashboard.
   - **Header Strip (Desktop single-row; Mobile `< 768 px` stacked with wrapped actions)**:
     - Icon (`Icons.tune` / `Icons.filter_alt`) + Title (`Lap & Phase Filter Editor` / `Editor Lap e Filtro Fasi`).
     - Live Source & Inclusion Badge (`FIT Laps (4/10)` when filtered; `FIT Laps (29)` when all included; `Auto 1 km (29)`; `Custom Laps (28/29)`).
     - Workout metadata chips (`wkt_name`, `WorkoutTargetModality`) when present in `.fit`.
     - Compact summary badge (`Analyzing 4/10 laps • 6.38 of 12.10 km` / `Analisi 4/10 lap • 6,38 su 12,10 km`).
     - Action group: **`FIT Laps`**, **`Auto 1 km`**, **`Edit Laps` (`Modifica Lap`)**, conditional **`All Laps` (`Tutti i Lap`)** (shown whenever any lap is excluded), conditional **`Active Only` (`Solo Attivi`)** (shown whenever `Active` laps exist and current selection differs from `{active}`), and expand/collapse toggle.
   - **Analyzed Phases Filter Bar (`Analyzed Phases:` / `Fasi Analizzate:`)**:
     - Mounted directly above the 2-lane track (wrapping cleanly on mobile with `minHeight >= 36 px` touch targets).
     - Renders **Present-Only Phase Filter Chips** in canonical order (`Warm-Up` → `Active` → `Rest` → `Cool-Down` → `Unstructured`), color-coded with semantic dots and live telemetry (`Active (4 • 6.38 km)`; or `Active (3/4 • 4.78 km)` when a per-lap override creates partial inclusion).
     - Single-phase runs (e.g., `24915433799.zip` on load) show one locked-on chip (`Unstructured (29 • 28.90 km)`) with lock/check visual cue.
     - Attempting to uncheck the last qualifying active phase (or isolating a zero-active-sample standing phase) is cleanly blocked with a non-intrusive inline/snackbar bilingual guard message (§10.8.1).
   - **Repurposed Heuristic Warm-Up / Cool-Down Suggestion Banner**:
     - Shown inline **only** when `editableLaps` has `0` `Warm-Up` AND `0` `Cool-Down` laps AND §7.2 detects a valid warm-up and/or cool-down.
     - Displays confidence badge, physiological signal badge, detected span(s), Anti-Fatigue Guard note when active, **`Create & Exclude Phase Laps` (`Crea ed Escludi Lap di Fase`)** primary CTA, and **`Dismiss` (`Ignora`)**.
   - **2-Lane Precision `LapEditorTrack` (Full Raw Activity `[0.0, D_raw_total]`)**:
     - **Top Lane (`32 px` desktop / `44 px` mobile)**: Contiguous phase-colored lap ribbon + draggable interior boundary pins (`50.0 m` minimum guardrail, zero marker crossing). Every excluded lap (via phase chip or per-lap override) renders **dimmed (`~28%` opacity) with subtle diagonal hatch overlay** in-place.
     - **Middle Lane (`72 px`)**: Normalized full-run `GAP + HR` sparkline with vertical dashed boundary drop-lines and matching **dimmed/hatched exclusion overlays** across excluded laps (visually illuminating skipped `Warm-Up`, interleaved `Rest` gaps, and `Cool-Down`).
     - Localized micro-legend (`GAP Speed`, `Heart Rate`, active phases) + updated bilingual desktop/touch hint bar (zero references to trim sliders).
   - **Compact Analyzed vs. Excluded Summary Bar**:
     - Desktop: 2-tile horizontal strip (`Analyzed: 4/10 laps • 6.38 / 12.10 km (53%) • 28:25` | `Excluded: 6 laps • 5.72 km`).
     - Mobile (`< 600 px`): Compact single-column or 2-line card with zero horizontal overflow.
   - **Synchronized `ActivityBanner` Badge**: Displays active filter summary (`4/10 laps • 6.38 of 12.10 km`) whenever filtered (replacing legacy trim badge).

2. **Hybrid Per-Lap Include/Exclude Overrides (Zero Clutter)**:
   - **Desktop Right-Click Context Menu**: On lap segment or interior marker, adds **`Exclude Lap {N} from Analysis` / `Include Lap {N} in Analysis`** (and Left/Right lap options on markers) alongside Add/Remove Marker & Phase assignment.
   - **Mobile Touch Action Sheet**: Tap/long-press on `LapEditorTrack` opens the dark-lab bottom action sheet exposing the exact same **`Exclude/Include Lap {N}`** toggle.
   - **Mobile & Desktop `"Edit Laps"` (`Modifica Lap`) List Sheet**: Every lap card includes a thumb-friendly **Include/Exclude toggle switch** (`>= 44 px` touch target), replaces legacy `Outside trim` pill with **`Excluded` (`Escluso`)**, dims excluded cards cleanly, enforces the §10.8.1 non-empty active guardrail, and keeps phase chips, `Split`, and `Merge ↓` in live real-time sync.

3. **Unified Non-Contiguous Discontinuity Visual Language Across Charts 1–7B**:
   - **Chart 1 (`SynchronizedExplorerChart`)**: Concatenated Analyzed Axis (`0.00 -> D_filt` km or `00:00 -> T_filt` min) with hard `moveTo` line & terrain-polygon breaks, distinct **`║` double-line discontinuity dividers (`3–4 px`, `~45%` opacity)** at skipped gaps (vs. single faint `18–22%` lines at contiguous boundaries), preserved full-run `L*` tags (`L2`, `L4`, `L6`, `L8`), and **Dual Analyzed + Raw crosshair readout** (`Lap 4 (Active) • 2.10 km (Raw 4.55 km)`).
   - **Charts 3 & 4 (`GaitDutyRibbonChart`, `GctAsymmetryChart`)**: Included laps only (`L2`, `L4`, `L6`, `L8`), `║` discontinuity dividers between non-contiguous bars, dashed/broken red ORI jump on Chart 3, legacy `*` partial marker removed, Sprint 6 mobile horizontal scroll & zero-clipping preserved.
   - **Chart 5 (`AerobicDecouplingChart`)**: Concatenated post-$G_{\text{eff}}$ steady time with broken `EF_GAP`/`EF_Power` strokes and `║` bout dividers topped with `L*` tags, preserving `H1`/`H2` means, OLS trendline, and `Work-Bout Pa:Hr` badge.
   - **Tier 4 — Chart 7B (`SplitsHeatmapTable`)**: Frozen `SPLIT` column (`US-36`) displaying full-run `Lap N`, Phase pill, and **Raw Activity Distance Span** (`1.91 – 3.51 km`); `Partial` badge & `(orig)` distance notation removed; slim muted **Discontinuity Separator Rows** (`⋯ 1 excluded lap • 0.53 km skipped ⋯`) with synchronized heights across frozen + scrolling columns; read-only sync pill showing `FIT Laps (4/10)` when filtered.

---

### 11.2 Sprint 7 Prioritized Backlog Summary (`US-37` – `US-42`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :---: |
| `US-37` | **Canonical 5-Group Phase Filter Model, Present-Only Phase Chips, Smart Defaults & Guardrails** | `P0 - Critical` | `READY` |
| `US-38` | **2-Lane `Lap & Phase Filter Editor` (Trim Sliders Removed), Dimmed/Hatched Track & Hybrid Per-Lap Overrides** | `P0 - Critical` | `READY` |
| `US-39` | **Repurposed Heuristic Warm-Up / Cool-Down Auto-Detect → Editable Consolidated Phase Laps** | `P0 - Critical` | `READY` |
| `US-40` | **Discontinuity-Safe Non-Contiguous Analysis Engine (`ActivityAnalyzer`, `RunTypeDetector`, `G_eff`, `Pa:Hr`, `BFDI`)** | `P0 - Critical` | `READY` |
| `US-41` | **Unified Non-Contiguous Discontinuity Rendering Across Charts 1–7B (Desktop & Mobile) & Updated Guides** | `P0 - Critical` | `READY` |
| `US-42` | **Sprint 7 Dual-Fixture Diagnostic Report, Automated Regression Suite & Visual Evidence (`25`–`30`)** | `P0 - Critical` | `READY` |

---

### 11.3 Detailed User Stories & Acceptance Criteria (`US-37` – `US-42`)

#### `US-37` — Canonical 5-Group Phase Filter Model, Present-Only Phase Chips, Smart Defaults & Guardrails
- **As a** runner analyzing structured interval sessions or unstructured endurance runs,
- **I want** RunAnalyzer to filter my workout cleanly by lap phase (`Warm-Up`, `Active`, `Rest`, `Cool-Down`, `Unstructured`) with smart automatic defaults on file load and instant phase toggle chips,
- **So that** interleaved recovery jogs, warm-ups, and cool-downs never contaminate my core biomechanics, scores, or coaching prescriptions.
- **Acceptance Criteria**:
  1. **Canonical 5-Group `PhaseFilterGroup` Mapping (§10.1.1)**: Maps `LapPhase` deterministically into `warmup` (`warmup`), `active` (`active`), `rest` (`rest`, `recovery`), `cooldown` (`cooldown`), and `unstructured` (`interval`, `unknown`, `other`).
  2. **Present-Only Filter Chips with Live Telemetry (§10.1.2)**: Renders only `PhaseFilterGroup` chips present in `editableLaps` in canonical order (`Warm-Up` → `Active` → `Rest` → `Cool-Down` → `Unstructured`), displaying localized label, lap count, and summed distance (e.g., `Active (4 • 6.38 km)`, or `Active (3/4 • 4.78 km)` when partially overridden). Single-phase runs display the sole chip locked-on (`Unstructured (29 • 28.90 km)`).
  3. **Deterministic Default Selection Rules (`D1`/`D2`/`D3`, §10.1.3)**:
     - **Rule D1 (Structured `Active` Qualifying)**: Selects `{ active }` ONLY (`Laps 2, 4, 6, 8`, `6.38 km` on `25271317917.zip`).
     - **Rule D2 (Semi-Structured `Unstructured` + WU/CD)**: Selects `{ unstructured }`.
     - **Rule D3 (Pure Unstructured / Fallback)**: Selects all non-empty present groups (`100%` of laps on `24915433799.zip`, preserving exact Sprint 1–6 baseline `84/100`).
     - **`FIT Laps` Reset**: Restores original FIT boundaries + phases, clears per-lap overrides, and re-evaluates `defaultSelectedPhases`.
     - **`Auto 1 km` Reset**: Generates uniform `1.00 km` `LapPhase.unknown` laps, clears overrides, and selects `{ unstructured }`.
     - **Quick-Filter Shortcuts**: Exposes one-click **`All Laps` (`Tutti i Lap`)** whenever partially filtered and **`Active Only` (`Solo Attivi`)** whenever `Active` laps exist and selection differs from `{ active }`.
  4. **Interactive Phase-Mutation Coupling (§10.1.4)**: Re-tagging `Lap k` clears its per-lap override, prunes empty old phases, initializes newly introduced `warmup`/`cooldown`/`rest` as **excluded** (unless doing so leaves `0` active samples) and newly introduced `active`/`unstructured` as **included**, and preserves pre-existing phases' toggle state.
  5. **Non-Empty Active & Zero-Active-Sample Guardrails (§10.8.1)**: Blocks deselecting the last qualifying active phase or excluding the last active lap with a clean bilingual hint (`At least 1 active lap must remain included` / `Selected phase contains no active running telemetry`). Zero-active-sample standing phases render normally (annotated `0 active`) and can be included alongside active phases, but cannot be isolated alone.

#### `US-38` — 2-Lane `Lap & Phase Filter Editor` (Trim Sliders Removed), Dimmed/Hatched Track & Hybrid Per-Lap Overrides
- **As a** runner customizing workout laps and filtering out anomalous splits on desktop or smartphone,
- **I want** a clean 2-lane `Lap & Phase Filter Editor` without redundant start/end trim sliders, where excluded laps are visibly dimmed/hatched in-place and any individual lap can be included or excluded without mislabeling its phase,
- **So that** I always see my full workout structure at a glance and can exclude a single GPS-glitched or traffic-light lap effortlessly on any screen size.
- **Acceptance Criteria**:
  1. **Complete Removal of Trim Sliders & Legacy Trim UI**: Removes Bottom-Lane `RangeSlider`, `ActivityTrimRange` slider interaction, 3-tile Start/End Trim readouts, `Apply Phase Trim`, and `View Full Activity` buttons. Upgrades panel title to **`Lap & Phase Filter Editor`** (`Editor Lap e Filtro Fasi`) and syncs `ActivityBanner` to display the active filter summary badge (`Analyzing {Included}/{Total} laps • {AnalyzedKm} of {RawKm} km`) when filtered.
  2. **2-Lane Responsive `LapEditorTrack` with In-Place Exclusion Shading (§10.7.2)**:
     - Always spans full raw activity `[0.0, D_raw_total]` with **Top Lane** (phase ribbon + draggable boundary pins respecting `50.0 m` min separation & zero crossing; `32 px` desktop / `44 px` mobile) + **Middle Lane** (`GAP + HR` sparkline with dashed boundary drop-lines).
     - Visually renders every excluded lap (via phase filter or per-lap override) **dimmed (`~28%` opacity) with a subtle diagonal hatch overlay** across both lanes.
     - Updates micro-legend and desktop/mobile hint bars in `EN` and `IT` with zero trim-slider references.
  3. **Hybrid Two-Level Inclusion & Tri-State Chip Semantics (§10.3)**:
     - Implements `selectedPhases` + `lapInclusionOverrides` (`Map<int, bool>`) evaluated by a single canonical `isIncluded(EditableLap)` predicate.
     - Clicking a Phase Filter Chip clears per-lap overrides for that phase and toggles all laps of that phase ON (if none or partial were included) or OFF (if all were included, subject to §10.8.1).
     - Split inherits effective inclusion state for both halves (shifting subsequent override keys `+1`); Merge inherits dominant segment's effective inclusion state (shifting subsequent override keys `-1`); Phase re-tag and resets (`FIT Laps`, `Auto 1 km`, `All Laps`) clear affected overrides.
  4. **Zero-Clutter Per-Lap Override Entry Points (Desktop & Mobile)**:
     - **Desktop Right-Click Context Menu**: Adds `Exclude Lap {N} from Analysis` / `Include Lap {N} in Analysis` on segments and Left/Right laps on markers.
     - **Mobile Track Touch Action Sheet**: Exposes the identical `Exclude/Include Lap {N}` toggle on tap/long-press.
     - **`"Edit Laps"` (`Modifica Lap`) Sheet**: Adds a thumb-friendly per-lap Include/Exclude toggle switch (`>= 44 px` hit target), displays `Excluded` (`Escluso`) badge and muted card styling for excluded laps (replacing `Outside trim`), and enforces §10.8.1 guardrails live.

#### `US-39` — Repurposed Heuristic Warm-Up / Cool-Down Auto-Detect → Editable Consolidated Phase Laps
- **As a** runner loading an unstructured long run or tempo run without Garmin workout steps,
- **I want** the automatic Warm-Up / Cool-Down detector to create and exclude real editable `Warm-Up` and `Cool-Down` laps inside the Lap Editor instead of moving trim sliders,
- **So that** I can fine-tune the detected boundary pin, re-include the warm-up in one click, or revert to original FIT laps at any time.
- **Acceptance Criteria**:
  1. **Validated Estimator & Non-Intrusive Banner Eligibility (§7.2 & §10.2.2)**: Retains §7.2's dual-signal `GAP + HR` estimator + Mandatory Anti-Fatigue Guard verbatim. Renders the dismissible inline banner **only** when `editableLaps` has `0` `Warm-Up` laps AND `0` `Cool-Down` laps AND §7.2 returns a valid suggestion (never auto-applied on load).
  2. **$\epsilon_{\text{snap}} = 120.0\text{ m}$ Snap Tolerance & Single-Block Consolidation (§10.2.1–10.2.2)**:
     - Clicking **`Create & Exclude Phase Laps` (`Crea ed Escludi Lap di Fase`)** snaps $d_{\text{wu}}$ (and/or $d_{\text{cd}}$) to the nearest existing interior boundary iff within $\le 120.0\text{ m}$, phase length $\ge 500.0\text{ m}$, and §7.2.2 Minimum Preserved Core Block holds; otherwise splits the enclosing lap at $d_{\text{wu}}$ / $d_{\text{cd}}$.
     - Consolidates all leading segments inside $[0, d^*_{\text{wu}}]$ into a **single `Lap 1` (`Warm-Up`)** and trailing segments inside $[d^*_{\text{cd}}, D_{\text{raw,total}}]$ into a **single `Lap K'` (`Cool-Down`)**, leaving every core interior boundary untouched.
     - **Core Phase Preservation**: Core laps inside $[d^*_{\text{wu}}, d^*_{\text{cd}}]$ retain their existing phase (`Unstructured` — never promoted to `Active`).
  3. **Post-Apply Filter State & Reversibility**: Renumbers laps `1..K'`, sets `LapSource = LapSource.custom`, clears per-lap overrides, and sets `selectedPhases = P_nonEmpty \ { warmup, cooldown }` (auto-excluding newly created `Warm-Up`/`Cool-Down` laps). Clicking `FIT Laps` or `Auto 1 km` cleanly reverts the partition in 1 click.
  4. **Fixture Verification (`24915433799.zip`)**: Creates `Lap 1 (Warm-Up: 0.00–1.69 km)`, preserves `Laps 2–29` (`Unstructured`), Anti-Fatigue Guard protects `Laps 28–29`, excludes `Lap 1` → `27.21 km` core Long Run with $G_{\text{eff}} = 0\text{ min}$.

#### `US-40` — Discontinuity-Safe Non-Contiguous Analysis Engine (`ActivityAnalyzer`, `RunTypeDetector`, `G_eff`, `Pa:Hr`, `BFDI`)
- **As a** runner inspecting non-contiguous work bouts (`Laps 2, 4, 6, 8`),
- **I want** every average, elevation total, rolling curve, run-type classification, decoupling gate, and fatigue index to respect excluded-lap boundaries mathematically,
- **So that** skipped recovery jogs never create phantom elevation climbs, cross-gap smoothing artifacts, or misclassified workout categories.
- **Acceptance Criteria**:
  1. **Contiguous Block Partitioning (`segmentId`) & Half-Open Ownership (§10.4.1)**: Partitions `includedLaps` into maximal contiguous blocks $\mathcal{B}_1 \dots \mathcal{B}_C$ and emits `ExclusionDiscontinuity` metadata ($\Delta d_{\text{gap},r}$, $n_{\text{gap},r}$) between non-adjacent laps; enforces half-open `[start, end)` ownership (closed on final lap $K$) preventing boundary double-counting; populates `lapIndex`, `segmentId`, raw `(d_raw, t_raw)`, and concatenated `(d_filt, tau_filt)` on every `SamplePoint`.
  2. **Discontinuity-Safe Aggregates & Rolling Windows (§10.4.2)**:
     - Sums total analyzed distance, elapsed time, and active seconds strictly across included laps/blocks (never `last - first`).
     - Computes `elevationGainM` and `elevationLossM` strictly within each contiguous block $\mathcal{B}_c$ (resetting `prevAlt` on `segmentId` change).
     - Strictly clamps 15 s / 30 s rolling averages, 30 s `NGP`, and 30 s `CV_v` windows to `[blockStartIdx(c), blockEndIdx(c)]` (zero cross-gap bleed).
     - Computes all 16 KPIs, 4 Health Pillar Scores, Overall Score, and Virtual Coach Rules 1–5 strictly over included `isRunningActive` samples.
  3. **Upgraded `RunTypeDetector` (§10.4.3)**: Evaluates both `fullEditableLaps` and `includedLaps`; triggers Structured Active-Bout Rules `0A`/`0B`/`0C` whenever $|\texttt{incActiveLaps}| \ge 2$ AND (`hasInterleavedRestInFullSession` $\lor$ `isNonContiguousActiveBouts`), classifying `25271317917.zip` `Active`-only (`L2, L4, L6, L8`) as **`Tempo / Lactate Threshold (CV)`**; adds Rule `1B` ($IF_{\text{GAP}} \ge 1.06 \land T_{\text{filt,min}} \le 25\text{ min} \Rightarrow$ `interval_speed`); classifies `Rest`-only or `Warm-Up`-only inspection cleanly via Rules 2–6.
  4. **Lap-Filter-Native Adaptive Warm-Up Gate ($G_{\text{eff}}$) & `Work-Bout Pa:Hr` (§10.5)**:
     - Implements §10.5.1 exact $G_{\text{eff}}$ piecewise formula ($0.0\text{ s}$ when excluded leading `Warm-Up` $\ge 180\text{ s}$, with badge `Warm-Up Gate: 0 min (Warm-Up Lap Excluded)` / `Soglia Riscaldamento: 0 min (Lap Riscaldamento Escluso)`).
     - Activates `Work-Bout Pa:Hr` for both mixed `Active + Rest` and non-contiguous `Active`-only bouts (`~0.80%` parity on `25271317917.zip`).
     - Enforces `< 60` steady samples (`Insufficient Data (< 1 min)`) and `< 600 s` (`Short Window (< 10 min)`) guardrails.
  5. **Concatenated `T1`/`T3` Fatigue Drift (`BFDI`, §10.6)**: Computes `T1` (`[0%, 33%]` if $\tau_{\text{preExcluded}} \ge 180\text{ s}$, else `[10%, 35%]`) and `T3` (`[67%, 100%]` if $D_{\text{postExcluded}} \ge 300\text{ m}$, else `[70%, 95%]`) along concatenated $d_{\text{filt}}$; enforces `>= 90` active samples AND $D_{\text{filt}} \ge 300\text{ m}$ guardrail (`Insufficient Distance (< 300 m / 90 s)`).

#### `US-41` — Unified Non-Contiguous Discontinuity Rendering Across Charts 1–7B (Desktop & Mobile) & Updated Guides
- **As a** runner comparing interval repeats side-by-side across charts and the splits table on desktop or mobile,
- **I want** Chart 1, Chart 3, Chart 4, Chart 5, and Tier 4 (`Chart 7B`) to display my filtered laps at full resolution with unmistakable visual discontinuity dividers wherever excluded laps were skipped,
- **So that** I can compare Repeat 1 through Repeat 4 effortlessly without wasted empty gaps or deceptive line connections.
- **Acceptance Criteria**:
  1. **Chart 1 (`SynchronizedExplorerChart`, Option A — §10.7.1)**:
     - Plots strictly on concatenated analyzed Distance (`0.00 -> D_filt` km) or Time (`00:00 -> T_filt` min).
     - Applies **hard stroke breaks (`moveTo`)** on all Primary/Secondary traces AND the shaded elevation polygon at every `segmentId` discontinuity.
     - Renders distinct **`║` double-line discontinuity dividers (`3–4 px`, `~45%` opacity)** at non-contiguous lap junctions vs. faint single dashed lines (`18–22%` opacity) at contiguous boundaries; preserves full-run `L*` top tags (`L2`, `L4`, `L6`, `L8`) respecting `>= 28 px` desktop / `>= 36 px` mobile clearance.
     - Displays **Dual Analyzed + Raw Crosshair Readout** (`Lap 4 (Active) • 2.10 km (Raw 4.55 km)`) on desktop hover and mobile touch scrubbing whenever any prior lap is excluded.
     - Preserves 100% pixel parity with Sprint 6 when all laps are included (`0` discontinuities).
  2. **Charts 3, 4 & 5 Discontinuity Visuals (§10.7.2 & §10.5.2)**:
     - **Chart 3 (`GaitDutyRibbonChart`)**: Included laps only (`L2`, `L4`, `L6`, `L8`), legacy `*` partial marker removed, `║` discontinuity dividers between non-adjacent bars, red **ORI curve rendered as a dashed/broken jump** across skipped gaps, §9.1.2 mobile horizontal scroll preserved.
     - **Chart 4 (`GctAsymmetryChart`)**: Included laps only with `║` discontinuity dividers between non-adjacent diverging bars, §9.1.2 mobile horizontal scroll preserved.
     - **Chart 5 (`AerobicDecouplingChart`)**: Breaks `EF_GAP` / `EF_Power` strokes at every `segmentId` change and renders `║` bout dividers with `L*` tags alongside `H1`/`H2` means and OLS trendline.
     - **Charts 2, 6 & 7A**: Operate strictly on included active samples with graceful bilingual empty/insufficient-distance badges (`< 300 m / 90 s` on Chart 2/7A).
  3. **Tier 4 — Chart 7B (`SplitsHeatmapTable`, §10.7.2)**:
     - Included laps only with frozen `SPLIT` column (`US-36`), full-run `Lap N`, Phase pill, and **Raw Activity Distance Span** (`1.91 – 3.51 km`).
     - Completely removes `Partial` badge and `(orig)` distance column notation.
     - Inserts slim, muted **Discontinuity Separator Rows** (`{SkippedCount} excluded lap(s) • {SkippedKm} km skipped`) between non-adjacent rows ($k_{r+1} > k_r + 1$) with strictly synchronized row heights across frozen Column 1 and scrolling Columns 2–18.
     - Trailing sync pill displays `{SourceLabel} ({Included}/{Total})` when filtered (`FIT Laps (4/10)`) + localized `Synced with Lap & Phase Filter Editor` hint.
  4. **Updated Bilingual Tooltips & `ⓘ How to Read` Guides**: Updates Chart 1, 3, 4, 5, 7A, 7B reading guides and KPI 4.2/4.3 tooltips in `EN` and `IT` to explain lap-phase filtering and `║` discontinuity indicators cleanly (zero leftover trim-slider copy).

#### `US-42` — Sprint 7 Dual-Fixture Diagnostic Report, Automated Regression Suite & Visual Evidence (`25`–`30`)
- **As a** sports scientist (`domain-expert`) and runner (`user`) validating Sprint 7,
- **I want** complete quantitative fixture reports, automated multi-viewport regression tests inside Docker, and 6 high-resolution desktop & mobile Golden PNG screenshots proving every phase-filtering and non-contiguous scenario,
- **So that** mathematical accuracy, zero-overflow mobile ergonomics, and Italian/English localization are verified before release.
- **Acceptance Criteria**:
  1. **Automated Docker Test Suite (`0` `dart analyze` warnings, 100% passing)**:
     - Unit tests covering `PhaseFilterGroup` defaults (`D1`/`D2`/`D3`), interactive phase-mutation coupling, tri-state chip clicks, `120 m` heuristic snap + single-block consolidation (`24915433799.zip`), per-lap override + split/merge key shifting, discontinuity-safe elevation/rolling/NGP/CV, `Active`-only `RunTypeDetector`, lap-filter $G_{\text{eff}}$, `Work-Bout Pa:Hr`, concatenated `BFDI`, non-empty active & zero-active-sample guardrails, single-lap & `Rest`-only inspection.
     - Widget tests verifying zero RenderFlex overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` (`EN` & `IT`), phase chip toggling, heuristic lap creation + `FIT Laps` revert, per-lap switch in `Edit Laps`, Chart 1/3/4/5 discontinuity painters, and Tier 4 synchronized skipped-lap separator rows.
  2. **Updated Dual-Fixture Diagnostic Report (`diagnostic-report.md` & `diagnostic-report.json`)**:
     - Verifies all 5 quantitative targets from §10.8.2 (`25271317917.zip`: `Active`-only `4/10` `6.38 km`, `Active + Rest` `7/10` `7.91 km`, All Phases `10/10` `12.10 km`; `24915433799.zip`: Default `29/29` `28.90 km` `84/100` invariance, Heuristic Warm-Up Applied & Excluded `28/29` `27.21 km`) plus a Per-Lap Override scenario (`25271317917.zip` excluding `Lap 2` → `3/10` `4.78 km`).
  3. **Sprint 7 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/25`–`30`)**:
     - `25-sprint7-active-only-filter-editor-and-tier1.png` (`1440 px` — `25271317917.zip` default `Active`-only load: 2-lane `Lap & Phase Filter Editor`, Present-Only Phase Chips, dimmed/hatched excluded WU/Rest/CD laps on track, and pure-threshold Tier 1 scores/KPIs).
     - `26-sprint7-noncontiguous-charts-discontinuities.png` (`1440 px` — `25271317917.zip` `Active`-only Charts 1, 3, 4, 5 showing Option A concatenated axis, hard stroke breaks, `║` discontinuity dividers, `L2/L4/L6/L8` tags, Dual Analyzed+Raw crosshair readout, dashed ORI jumps, and `Work-Bout Pa:Hr` with `║` bout dividers).
     - `27-sprint7-tier4-table-and-perlap-override.png` (`1440 px` — `25271317917.zip` Tier 4 `Chart 7B` showing `FIT Laps (4/10)`, raw spans `1.91 – 3.51 km`, zero `Partial` badges, slim skipped-lap separator rows, and per-lap override state `Active (3/4)`).
     - `28-sprint7-heuristic-lap-creation-longrun.png` (`1440 px` — `24915433799.zip` showing Heuristic Suggestion Banner `Create & Exclude Phase Laps` and post-apply consolidated `Lap 1 (Warm-Up 0.00–1.69 km)` excluded while `Laps 2–29` remain `Unstructured` with Anti-Fatigue Guard active).
     - `29-sprint7-italian-phase-filter-ui.png` (`1440 px` — Full Italian `IT` localization of `Editor Lap e Filtro Fasi`, `Fasi Analizzate`, `Solo Attivi`, `Tutti i Lap`, `Crea ed Escludi Lap di Fase`, `Soglia Riscaldamento: 0 min (Lap Riscaldamento Escluso)`, and Chart 7B skipped-lap dividers).
     - `30-sprint7-mobile-phase-filter-and-edit-laps.png` (`390×844` — Mobile Portrait responsive `Lap & Phase Filter Editor` with wrapped Phase Chips, 2-lane dimmed track, frozen `SPLIT` column with skipped-lap divider, and `"Edit Laps"` (`Modifica Lap`) sheet showing thumb-friendly per-lap Include/Exclude switches).

### 11.4 Sprint 7 Bilingual Copy Keys (`en` / `it`)

Implements 100% of the canonical localization keys defined in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §10.8.3 (`lap_filter_editor_title` through `decoupling_insufficient_data_badge`), plus the following updated UX navigation/hint strings (replacing legacy Sprint 4–6 trim wording):

| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `lapFilterEditorHintBar` | `Drag top pins to adjust laps • Right-click track to split, merge, label phase, or exclude lap` | `Trascina i pin in alto per spostare i lap • Clic destro per dividere, unire, cambiare fase o escludere un lap` |
| `mobileLapFilterEditorHintBar` | `Drag pins to move laps • Tap/long-press track or use Edit Laps to edit phases & exclusions` | `Trascina i pin per spostare i lap • Tocca/tieni premuto o usa Modifica Lap per gestire fasi ed esclusioni` |
| `lapSyncedFromFilterEditorHint` | `Synced with Lap & Phase Filter Editor` | `Sincronizzato con Editor Lap e Filtro Fasi` |
| `phaseChipZeroActiveSuffix` | `0 active` | `0 attivi` |
| `filterAnalyzedTileLabel` | `Analyzed Selection` | `Selezione Analizzata` |
| `filterExcludedTileLabel` | `Excluded Laps` | `Lap Esclusi` |


### 11.5 Post-Sprint 7 (`v1.6.1`) UX Polish — Scroll Position Preservation & Lap Pin Elapsed Time (`US-43`)

#### `US-43` — Scroll-Preserving Live Recalculation & Extended Elapsed-Time Lap Marker Tooltips
- **As a** runner refining lap boundaries, phases, or filters in the `Lap & Phase Filter Editor`,
- **I want** the page to stay anchored at my current scroll position whenever I edit a lap, phase, filter, profile, or run type—and to see cumulative elapsed time plus both adjacent laps' resulting durations when dragging a boundary pin (and elapsed time when adding a new marker),
- **So that** I never lose my place on screen during iterative edits and can align lap boundaries by both distance and clock time.
- **Acceptance Criteria**:
  1. **Zero Scroll-to-Top Jump (`DashboardScreen`)**: Removes the destructive `ValueKey('dashboard-rev-${controller.analysisRevision}-${locale.name}')` from `Scaffold` in `lib/ui/dashboard_screen.dart` so `SingleChildScrollView` preserves its exact `ScrollPosition` across every lap boundary drag, split, merge, phase change, phase filter chip click, per-lap override toggle, heuristic lap creation, reset (`FIT Laps` / `Auto 1 km` / `All Laps` / `Active Only`), run-type override, profile edit, and locale switch (`EN | IT`), while guaranteeing 100% reactive redraw across all charts (`shouldRepaint` & safe `didUpdateWidget` index clamping in `SynchronizedExplorerChart`).
  2. **Extended Pin-Drag Tooltip (`LapEditorTrack`)**: Computes exact elapsed time at any raw distance via fast $O(\log N)$ binary-search linear interpolation over `prepared.fullCleaned` (formatted `MM:SS` under 1 hour, `H:MM:SS` at `>= 1 hour`), displaying cumulative distance, cumulative elapsed time, and the resulting duration of both adjacent laps: `Lap {Left} / Lap {Right}: {Km} km • {Elapsed} (L{Left}: {LeftDur} | L{Right}: {RightDur})`, clamped safely within the track width on desktop and mobile.
  3. **Elapsed Time in Add-Marker Menu (Desktop Right-Click & Mobile Touch Sheet)**: Displays both distance and cumulative elapsed time in the `"Add Lap Marker Here"` action (`Add Lap Marker Here ({Km} km • {Elapsed})` / `Aggiungi Marcatore Lap Qui ({Km} km • {Elapsed})`).
  4. **Automated Docker Regression Tests**: Unit tests verifying $O(\log N)$ distance-to-time interpolation & `MM:SS`/`H:MM:SS` formatting + widget regression tests proving `ScrollController.offset` remains preserved (`> 0`) after toggling phase filters, dragging a lap pin, changing a lap phase, and switching locale, while KPI/chart output updates reactively.


---

## 12. Sprint 8 (v1.7 Evolution) — On-Demand Lap GPS Map & Elevation Inspector (`US-44` through `US-49`)

Following client feedback (`docs/01-product/feedback-log.md`, 2026-12-09) and Domain Expert geospatial/biomechanical formalization (§11 of [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md)), **Sprint 8 (v1.7 Evolution)** introduces an **On-Demand Lap GPS Map & Elevation Inspector** triggered directly from any lap row in **Tier 4 (`Chart 7B` / `SplitsHeatmapTable`)**. Runners inspecting anomalous pace fades, heart-rate spikes, vertical-oscillation jumps, or bilateral asymmetry shifts can immediately see **where on the route** that lap occurred—complete with a 3-layer GPS context map (respecting Sprint 7's Lap & Phase Filter), 3 map tile styles (`Dark Matter`, `OSM`, `Topo`), 3 polyline coloring modes (`Clean Highlight`, `Grade / Slope`, `Pace`), a locally auto-scaled lap elevation profile (`12.0 m` minimum span floor), up to 2 simultaneous telemetry overlays (FIFO across 7 sensor streams), and live zero-latency chart-to-map scrub synchronization—while preserving 100% local `.fit` processing, scroll safety (`US-13`), scroll-position anchoring (`US-43`), indoor/GPS-less graceful degradation, and full `EN`/`IT` responsive parity across desktop and mobile.

### 12.1 Sprint 8 UX Architecture & Interaction Blueprint

1. **Tier 4 (`Chart 7B` / `SplitsHeatmapTable`) Interactive Entry Point & Active-Row Cue**:
   - **Clickable Lap Rows**: Every included lap row in `SplitsHeatmapTable` becomes clickable/tappable (desktop pointer cursor `SystemMouseCursors.click` + subtle hover elevation) to open the **Lap GPS Map & Elevation Inspector** for that exact `EditableLap` (`lapIndex`).
   - **Frozen `SPLIT` Column Affordance**: A subtle, compact map/pin icon cue (`14–16 px`, muted cyan on idle, bright accent on hover/active) renders inside the frozen `SPLIT` column alongside the lap header so the affordance stays visible even when scrolling Columns 2–18 horizontally on narrow viewports. Hovering displays a bilingual tooltip (`Inspect Lap GPS Map & Elevation Profile` / `Ispeziona Mappa GPS e Profilo Altimetrico del Lap`).
   - **Active-Row Highlight & Live Row Switching**: While the Inspector is open for `Lap N`, that row renders a crisp active highlight (synchronized across both frozen Column 1 and scrolling Columns 2–18). Clicking another lap row while the Inspector is open switches directly to the newly clicked lap (resetting scrub state and auto-fitting the map camera) without dismissing and re-animating the panel.
   - **Zero Layout Shift & Scroll Preservation (`US-43`)**: When closed, Tier 4 retains 100% Sprint 7 layout parity. Opening, stepping between laps, or closing the Inspector **never** resets or shifts the main dashboard's vertical `ScrollPosition`.

2. **Responsive Inspector Container (Desktop vs. Mobile/Tablet)**:
   - **Desktop (`>= 1024 px`) — Non-Blocking Right-Side Drawer**:
     - Slides in from the right (`~480–540 px` wide, `100%` viewport height, dark-lab surface `#0F172A` with crisp left accent border and light/non-jarring backdrop) so the runner stays anchored on Tier 4 without losing dashboard context or scroll position.
     - Dismissible via the header Close (`×`) button, keyboard `Esc`, or clicking outside the drawer.
     - Scrollable internal body (`CustomScrollView` / `SingleChildScrollView`) so compact laptop heights (`1440×900`, `1280×720`) never clip the lower elevation/overlay chart.
   - **Mobile & Tablet (`< 1024 px`) — Draggable Touch Bottom Sheet**:
     - Presented via `DraggableScrollableSheet` (matching Sprint 6 dark-lab bottom sheets; initial height `~86%`, expandable to `~96%`, swipe-down-to-dismiss + backdrop tap + header Close button) with a centered `36×4 px` drag handle.
     - Engineered for **zero horizontal RenderFlex overflow** down to `375×812` portrait, `812×375` landscape, and `768×1024` tablet viewports in both `EN` and `IT`.
   - **Reactive State Coupling**: Updates live if `RunnerProfile`, `SessionRunType`, `Locale`, or `LapFilterState` changes (re-computing dynamic Pace coloring targets, `k_leg` overlay values, and localized strings); if an underlying lap edit removes or excludes the inspected lap, re-anchors gracefully to the nearest valid included lap or closes cleanly.

3. **Compact Inspector Header & Sequential Lap Navigation**:
   - **Identity Row**: Bold **`Lap {N}`** label + canonical **Phase Pill** (`Warm-Up`, `Active`, `Rest`, `Cool-Down`, `Unstructured` per §10.1.1) + **Raw Activity Distance Span** (`13.00 – 14.00 km`) + Dismiss (`×`) button.
   - **Sequential Included-Lap Stepper (`◀ Previous Lap` / `Next Lap ▶`)**:
     - Steps seamlessly through the chronologically ordered **currently included laps** ($\mathcal{L}_{\text{inc}}$) without closing the panel (e.g., stepping `Lap 2 → Lap 4 → Lap 6 → Lap 8` on `25271317917.zip` in `Active`-Only mode, or `Lap 1 .. Lap 29` on `24915433799.zip`).
     - Displays compact position cue (`1 / 4` or `14 / 29`), disables `Previous` on the first included lap and `Next` on the last included lap, updates the Tier 4 active-row highlight, clears any active scrub index, and auto-fits the map camera to the new lap.
   - **Compact Summary KPI Strip** (responsive 3×2 / wrapped dark-lab mini-tiles, zero truncation):
     - **`Pace`** (`mm:ss /km`), **`GAP`** (`mm:ss /km`), **`Avg HR`** (`bpm`, or `—` if unavailable);
     - **`+D / -D`** (`+24 m / -6 m`, mathematically identical to Tier 4 `SplitSummary` per §11.2), **`Avg Grade`** (`+1.8%`), and **`Peak Uphill / Downhill`** (`+5.4% / -2.1%` over Stage 3 smoothed grade).

4. **Upper Section — Interactive GPS Route Map (`~240–280 px` desktop / `~210–240 px` mobile)**:
   - **3-Layer Full-Route Visual Hierarchy (§11.1.3)**:
     - **Layer 1 (Bottom) — Excluded Laps**: Muted slate dashed stroke (`#64748B`, `~40%` opacity, `2.0–2.5 px`, `[6, 4]`), mirroring the dimmed/hatched excluded lanes of `LapEditorTrack` so full start-to-finish route geography is never lost.
     - **Layer 2 (Middle) — Included Non-Selected Laps**: Subtle solid context stroke (`#38BDF8` on `Dark Matter`, `#0284C7` on light `OSM`/`Topo`, `~52%` opacity, `2.5–3.0 px`).
     - **Layer 3 (Top Foreground) — Selected Lap**: High-contrast `4.5–5.0 px` colored polyline wrapped inside a `7.5–8.0 px` dark outer halo/casing (`#0B0F19`, `~88%` opacity), topped with circular Start (**`A`**, Emerald) and End (**`B`**, Red, with `< 15.0 m` closed-loop offset guard) badges, distance-spaced forward directional chevrons (`➤`, $\Delta s = \text{clamp}(D_{\text{lap}}/6, 120, 350)\text{ m}$), and the live scrub beacon.
   - **3-Way Map Tile Style Selector** (compact segmented pill bar with crisp `EN`/`IT` labels & tooltips):
     - **`Dark Matter`** *(Default)* — CartoDB Dark Matter (`LabTheme` dark laboratory aesthetic).
     - **`OSM`** — OpenStreetMap Standard (street names, parks, bridges, urban landmarks).
     - **`Topo`** — OpenTopoMap (contour lines, hillshading, trails, and topographic relief).
   - **3-Way Polyline Coloring Selector (§11.3)** (compact segmented pill bar + inline color legend when `Grade` or `Pace` is active):
     - **`Clean Highlight`** *(Default)* — Phase-aware foreground accent color (§10.1.1).
     - **`Grade / Slope`** — 5 Minetti-anchored physiological bands (`< -4%` Steep Downhill, `-4%..-1.5%` Moderate Downhill, `-1.5%..+1.5%` Flat, `+1.5%..+4%` Moderate Uphill, `> +4%` Steep Uphill) + compact 5-swatch legend.
     - **`Pace`** — 5 Profile + `SessionRunType`-calibrated dynamic bands (`Stop/Slow`, `Slower`, `On Target`, `Brisk`, `Fast Surge`) + live `mm:ss /km` target bracket legend (e.g., `Target (CV): 4:24–4:46 /km`) updating reactively when Profile or Run Type changes.
   - **Camera, Zoom & Scroll-Safe Ergonomics (`US-13`)**:
     - Auto-fits the selected lap on open and lap switch (`~16%` viewport padding, `80.0 m` minimum span floor preventing over-zoom past `z = 19`).
     - Floating **`Fit Lap`** / **`Fit Full Run`** camera toggle pill + explicit **`+` / `-` Zoom** buttons (`>= 32 px` desktop / `>= 40 px` mobile) + subtle tile attribution badge (`© OpenStreetMap • © CARTO` / `© OpenStreetMap` / `© OpenTopoMap`).
     - **Scroll-Safe Guarantee**: Raw mouse-wheel / two-finger trackpad scrolling over the map canvas **never** traps or hijacks drawer/page vertical scrolling (pan via drag, zoom via `+`/`-` buttons, pinch gesture on touch, or modifier-gated wheel zoom).
   - **Privacy & Indoor / GPS-Less Graceful Fallback (§11.1.2)**:
     - **100% Local `.fit` Processing**: All coordinate parsing, outlier rejection, RDP simplification, and polyline coloring execute strictly in-browser. External raster map tiles are fetched on-demand **only** when the user opens the Inspector on an outdoor activity with `hasValidGpsTrack == true`.
     - **Indoor / No GPS Fallback Card**: Whenever `hasValidGpsTrack == false` (treadmill, null GPS, or stationary indoor drift with $d_{\text{bbox}} < 25\text{ m}$ or $L_{\text{gps}} < 50\text{ m}$), replaces the map pane cleanly with a compact bilingual fallback card (`Indoor / No GPS Track` / `Indoor / Nessuna Traccia GPS` + localized explanation) while leaving the Header KPIs, Prev/Next Lap stepper, and Lower Elevation & Multi-Metric Profile 100% functional.

5. **Lower Section — Lap Elevation Profile & Multi-Metric Overlay Chart (`~185–220 px` plot canvas)**:
   - **Local Elevation Profile (§11.4.1)**: Shaded terrain area polygon (`#64748B` fill + `#94A3B8` ridge stroke) plotted against lap-local distance `[0.0, D_lap]` on the X-axis and altitude (`m`) on the Left Y-Axis, auto-scaled with `30%` headroom and a mandatory **`12.0 m` minimum vertical span floor** (keeping flat athletics tracks clean while making `8–10 m` bridges/climbs unmistakable).
   - **Interactive 7-Stream Overlay Chip Bar & Max-2 FIFO Concurrency (§11.4.2–11.4.3)**:
     - Compact wrapping chip bar listing all 8 telemetry overlays: **`Grade`**, **`Pace & GAP`** *(Default ON)*, **`Heart Rate`**, **`Power`**, **`Cadence`**, **`GCT`**, **`L/R Balance`** *(v1.7.2, `50.0%` symmetry reference line for curve/camber analysis)*, and **`Leg Stiffness (k_leg)`**, accompanied by a subtle `Up to 2 overlays` / `Max 2 metriche` hint.
     - **Max 2 Simultaneous Overlays (FIFO Rule)**: Overlay #1 owns the Right Y-Axis (solid `2.0 px` stroke, matching colored min/max ticks); Overlay #2 plots on its own independent auto-scaled range (dashed `[5, 3]` `1.8 px` stroke) with its physical min–max bounds shown in its active legend pill (e.g., `HR: 154–166 bpm`). Tapping a 3rd chip automatically drops the oldest active overlay, promotes Overlay #2 to Primary, and activates the new overlay as Secondary.
     - **Sensor-Availability Guard**: Chips whose sensor stream has `0` non-null samples in the inspected lap render muted/disabled with an explanatory bilingual tooltip (`Sensor data unavailable for this lap` / `Dati sensore non disponibili per questo lap`).
     - **Axis Orientation Fidelity (§9.2 & §11.4.2)**: `Pace & GAP` strictly inverted (faster pace = higher); `GCT` and all other 5 streams standard (higher value = higher).
   - **Live Chart-to-Map Scrub Synchronization (§11.4.4)**:
     - Hovering (desktop) or tapping and horizontally dragging (mobile touch, preserving vertical sheet scroll) sweeps a crisp vertical crosshair across the profile and moves a synchronized high-contrast **glowing GPS beacon** (`6 px` white core + `12 px` accent ring + `15 px` `#0B0F19` halo) live along the road via $O(\log N_k)$ distance interpolation (with $\pm 15\text{ s} / \pm 75\text{ m}$ nearest-valid fallback on GPS dropouts).
     - Compact non-overflowing **Live Readout Strip** displays: **Lap Distance** (`0.62 km`), **Raw Run Distance** (`Raw 2.53 km`), **Altitude** (`128.4 m`), **Smoothed Grade** (`+3.2%`), and **every active overlay metric** at the scrubbed sample (`Pace 4:25 /km • GAP 4:14 /km • HR 162 bpm`); when idle, displays the localized scrub prompt.

---

### 12.2 Sprint 8 Prioritized Backlog Summary (`US-44` – `US-49`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :---: |
| `US-44` | **GPS Coordinate Hygiene, Outlier Rejection, Indoor Detection & Dual-Tier RDP Track Pipeline** | `P0 - Critical` | `READY` |
| `US-45` | **Lap Terrain Summary (`+D / -D`, Avg/Peak Grades), Polyline Coloring Engine & Multi-Overlay Telemetry Model** | `P0 - Critical` | `READY` |
| `US-46` | **Tier 4 Clickable Lap Rows, Responsive On-Demand Inspector Shell (Desktop Drawer / Mobile Sheet) & Stepper Header** | `P0 - Critical` | `READY` |
| `US-47` | **Interactive GPS Route Map (3-Layer Hierarchy, 3-Way Tile Switcher `Dark Matter`/`OSM`/`Topo`, 3-Way Coloring, Camera Controls & Indoor Fallback)** | `P0 - Critical` | `READY` |
| `US-48` | **Lap Elevation Profile (`12 m` Floor), Max-2 FIFO Multi-Metric Overlays & Live Chart-to-Map Scrub Synchronization** | `P0 - Critical` | `READY` |
| `US-49` | **Sprint 8 Bilingual Localization (`EN`/`IT`), Dual-Fixture Diagnostic Report, Automated Docker Regression Suite & Visual Evidence (`31`–`36`)** | `P0 - Critical` | `READY` |

---

### 12.3 Detailed User Stories & Acceptance Criteria (`US-44` – `US-49`)

#### `US-44` — GPS Coordinate Hygiene, Outlier Rejection, Indoor Detection & Dual-Tier RDP Track Pipeline
- **As a** runner uploading real outdoor `.fit` workouts (marathons, urban runs, 400 m track intervals) or indoor treadmill sessions,
- **I want** GPS coordinates to be rigorously validated, cleaned of Null-Island or teleport glitches, accurately partitioned across my edited laps, and smoothly simplified only when needed,
- **So that** route maps render crisply at 60 FPS without fake straight-line spikes, track-oval rounding, or empty ocean screens on indoor runs.
- **Acceptance Criteria**:
  1. **Stage 1B WGS-84 Validation & Teleport Rejection (§11.1.1)**: Propagates `latitudeDeg`, `longitudeDeg`, `isGpsValid`, and `isGpsTrackBreak` through `SignalCleaner` into `SamplePoint`. Enforces `isCoordSane` (non-null, finite, $\phi \in (-90, +90)$, $\lambda \in [-180, +180]$, Null-Island exclusion $|\phi| > 10^{-5} \lor |\lambda| > 10^{-5}$), start-anchor consensus, sequential Haversine plausibility gate $\max(18.0\text{ m}, 15.0\text{ m/s} \cdot \Delta t)$, post-pause/tunnel re-anchoring (`isGpsTrackBreak = true` when $\Delta t > 10.0\text{ s}$ or $d > 150.0\text{ m}$), and interior micro-gap linear interpolation ($\le 3$ samples, $\Delta t \le 4.0\text{ s}$, $d \le 60.0\text{ m}$).
  2. **Deterministic Outdoor vs. Indoor Detection (§11.1.2)**: Computes `hasValidGpsTrack` over `fullCleaned` strictly as $(N_{\text{gps,valid}} \ge 10) \land (d_{\text{bbox}} \ge 25.0\text{ m}) \land (L_{\text{gps}} \ge 50.0\text{ m})$, rejecting both GPS-less treadmill files and stationary indoor GPS drift while classifying `24915433799.zip` and `25271317917.zip` as `true`.
  3. **Lap Polyline Partitioning & Visual Boundary Stitch (§11.1.3)**: Partitions coordinates strictly via `ActivityPhaseFilterService.assignRecordsToLaps` (half-open ownership, zero telemetry double-counting), prepends a render-only stitch vertex from $E_{k-1}$ iff `!isGpsTrackBreak && dt <= 3.0 s && d_hav <= 45.0 m`, and splits polyline strokes cleanly at every `isGpsTrackBreak == true`.
  4. **Dual-Tier RDP Simplification (§11.1.4)**: Keeps the selected lap 100% un-simplified 1 Hz whenever $N_{\text{sel}} \le 1{,}500$ (otherwise render-only RDP $\varepsilon_{\text{sel}} = 1.5\text{ m}$ pinning `A`/`B`/track breaks); applies per-lap background RDP ($\varepsilon_{\text{bg}} = 3.0\text{ m}$) when total background vertices exceed $2{,}500$; live chart-to-map scrubbing always indexes the full un-simplified 1 Hz sequence.
  5. **Zero Sprint 1–7 Regression**: Preserves 100% numerical invariance across all existing biomechanical, physiological, and scoring outputs on `24915433799.zip` (`84 / 100`) and `25271317917.zip` (`71 / 100`).

#### `US-45` — Lap Terrain Summary (`+D / -D`, Avg/Peak Grades), Polyline Coloring Engine & Multi-Overlay Telemetry Model
- **As a** runner investigating why a specific lap felt hard or slow,
- **I want** exact lap elevation gain/loss, average and peak uphill/downhill grades, Minetti-calibrated slope colors, profile-calibrated pace colors, and crisp 5-second smoothed lap overlays,
- **So that** every number in the Inspector matches Tier 4 and reflects true local road mechanics without barometric noise.
- **Acceptance Criteria**:
  1. **Exact Lap Terrain & Elevation Summary (§11.2)**: Computes `elevationGainM`, `elevationLossM`, `avgGradePercent`, `maxUphillGradePercent`, `maxDownhillGradePercent`, `minAltitudeM`, and `maxAltitudeM` for any `EditableLap`. Guarantees exact identity with Tier 4 `SplitSummary` (`±0.01 m` on `+D/-D`, `±0.01%` on `Avg Grade`) and enforces $g_{\text{down}} \le \bar{g}_k \le g_{\text{up}}$ within $[-30.0\%, +30.0\%]$ using Stage 3 smoothed grade.
  2. **3-Way Polyline Coloring Classification (§11.3)**:
     - `Clean Highlight`: Maps each lap phase to its canonical §10.1.1 foreground accent color.
     - `Grade / Slope`: Classifies consecutive segment midpoints $\tilde{g}_j$ across the 5 Minetti bands (`< -4.0%`, `[-4.0%, -1.5%)`, `[-1.5%, +1.5%]`, `(+1.5%, +4.0%]`, `> +4.0%`).
     - `Pace`: Classifies 5 s lap-clamped local speed $\tilde{v}_j$ via $IF_j = \tilde{v}_j / v_{\text{LT}}$ against active `RunnerProfile` + `SessionRunType.coefficients` (`Stop/Slow`, `Slower`, `On Target`, `Brisk`, `Fast Surge`) and formats the live target legend bracket in `mm:ss /km` (e.g., `4:24 – 4:46 /km` for `CV` at `4:35 /km` LT; `5:02 – 5:44 /km` for `LL`).
  3. **Lap-Local Elevation Framing & 7-Stream Smoothing (§11.4.1–11.4.2)**: Computes Y-axis elevation bounds with $\Delta z_{\text{plot}} = \max(12.0\text{ m}, 1.30 \cdot \Delta z_{\text{raw}})$ centered on $z_{\text{mid}}$, plus lap-clamped 5 s centered moving averages for `Pace`, `GAP`, `Power`, `Cadence`, `GCT`, and `k_leg`, 3 s centered moving average for `Heart Rate`, and direct Stage 3 `gradePercent` for `Grade`, exposing per-stream `isAvailable` flags (`count > 0`) cleanly.
  4. **Deterministic $O(\log N_k)$ Distance Scrub Lookup (§11.4.4)**: Resolves any normalized scrub position $u \in [0.0, 1.0]$ to exact `lapDistanceM`, `rawDistanceM`, interpolated WGS-84 coordinates (with $\pm 15\text{ s} / \pm 75\text{ m}$ nearest-valid fallback), altitude, smoothed grade, and active overlay values.

#### `US-46` — Tier 4 Clickable Lap Rows, Responsive On-Demand Inspector Shell (Desktop Drawer / Mobile Sheet) & Stepper Header
- **As a** runner reviewing my splits in Tier 4 (`SplitsHeatmapTable`) on desktop or smartphone,
- **I want** to click or tap any lap row to open an on-demand Inspector panel with summary KPIs and Previous/Next lap navigation without losing my place in the dashboard,
- **So that** I can inspect individual laps rapidly in context and step across consecutive or non-contiguous included laps effortlessly.
- **Acceptance Criteria**:
  1. **Tier 4 Row Interaction & Frozen Column Cue**: Renders a subtle map/pin icon affordance inside the frozen `SPLIT` column of every included lap row (`SplitsHeatmapTable`) with bilingual tooltip and desktop pointer cursor; clicking/tapping any row opens (or switches) the Inspector to that lap and applies a synchronized active-row highlight across both frozen Column 1 and scrolling Columns 2–18 while the Inspector is open.
  2. **Desktop Right-Side Drawer (`>= 1024 px`)**: Opens as a non-blocking right-side drawer (`~480–540 px` wide) preserving the main dashboard's exact scroll position (`ScrollController.offset` unchanged on open, lap switch, and close); dismissible via Close (`×`) button, `Esc` key, or clicking outside.
  3. **Mobile / Tablet Draggable Bottom Sheet (`< 1024 px`)**: Opens as a dark-lab `DraggableScrollableSheet` with centered drag handle, swipe-down/tap-outside/Close dismissal, and zero horizontal overflow across `375×812`, `812×375`, and `768×1024` in `EN` and `IT`.
  4. **Compact Header & Included-Lap Stepper**: Displays `Lap {N}`, canonical phase pill, raw distance span (`13.00 – 14.00 km`), compact KPI strip (`Pace`, `GAP`, `HR`, `+D / -D`, `Avg Grade`, `Peak Uphill / Downhill`), and **`◀ Previous Lap` / `Next Lap ▶`** buttons stepping strictly across included laps ($\mathcal{L}_{\text{inc}}$) with disabled boundary states, active-row sync, scrub reset, and camera auto-fit.

#### `US-47` — Interactive GPS Route Map (3-Layer Hierarchy, 3-Way Tile Switcher `Dark Matter`/`OSM`/`Topo`, 3-Way Coloring, Camera Controls & Indoor Fallback)
- **As a** runner mapping a lap onto real roads, hills, bridges, or a 400 m track,
- **I want** an interactive GPS route map with selectable `Dark Matter` / `OSM` / `Topo` map layers, `Clean Highlight` / `Grade` / `Pace` route coloring, directional arrows, camera fit controls, and a clean indoor fallback,
- **So that** I can understand terrain, turns, and pacing spatially on any basemap without sacrificing page scrolling or privacy.
- **Acceptance Criteria**:
  1. **3-Layer Full-Route Context Hierarchy (§11.1.3)**: Renders Layer 1 (Excluded laps dimmed dashed `#64748B`), Layer 2 (Included non-selected laps subtle solid `#38BDF8` on Dark Matter / `#0284C7` on OSM & Topo), and Layer 3 (Selected lap `4.5–5.0 px` core inside `7.5–8.0 px` `#0B0F19` halo + `A`/`B` markers with `< 15.0 m` closed-loop offset guard + distance-spaced white directional chevrons `➤`).
  2. **3-Way Map Tile Style Selector**: Provides instant switching between **`Dark Matter`** (default, CartoDB Dark Matter), **`OSM`** (OpenStreetMap Standard), and **`Topo`** (OpenTopoMap) with crisp `EN`/`IT` labels, tooltips, and compact tile attribution credits. External tile requests occur **strictly on demand** when the Inspector opens on a GPS-valid run (100% local `.fit` processing preserved).
  3. **3-Way Polyline Coloring Toggle & Inline Legend**: Switches smoothly between **`Clean Highlight`** (default), **`Grade / Slope`** (5 Minetti bands + 5-swatch legend), and **`Pace`** (5 Profile + `SessionRunType`-calibrated bands + live `mm:ss /km` target bracket legend).
  4. **Camera Auto-Fit, Zoom Controls & Scroll Safety (`US-13`)**: Auto-fits selected lap bounds (`~16%` padding, `80.0 m` min span floor) on open/lap change; provides **`Fit Lap` / `Fit Full Run`** toggle + explicit **`+` / `-` Zoom** buttons; raw mouse-wheel / two-finger trackpad scrolling over the map never traps vertical page/drawer scrolling.
  5. **Indoor / GPS-Less Graceful Fallback**: When `hasValidGpsTrack == false`, renders the clean bilingual `"Indoor / No GPS Track"` fallback card in place of the map (zero external tile requests, zero Null-Island ocean) while keeping Header KPIs, Prev/Next Lap navigation, and the Lower Elevation & Multi-Metric Profile fully usable.

#### `US-48` — Lap Elevation Profile (`12 m` Floor), Max-2 FIFO Multi-Metric Overlays & Live Chart-to-Map Scrub Synchronization
- **As a** runner correlating hills and turns with my physiological and biomechanical response inside a lap,
- **I want** a locally scaled elevation profile where I can overlay up to 2 telemetry metrics and scrub along the lap to watch my exact GPS position move along the map,
- **So that** I can pinpoint precisely where pace dipped, HR surged, GCT climbed, or leg stiffness dropped.
- **Acceptance Criteria**:
  1. **Local Elevation Profile with `12.0 m` Span Floor (§11.4.1)**: Plots lap elevation (`m`, shaded area + ridge stroke) on the Left Y-Axis against lap-local distance `[0.0, D_lap]`, enforcing $\Delta z_{\text{plot}} = \max(12.0\text{ m}, 1.30 \cdot \Delta z_{\text{raw}})$ so flat tracks (`25271317917.zip`) stay visually flat while `8–10 m` climbs stand out clearly.
  2. **7-Overlay Chip Bar & Max-2 FIFO Concurrency (§11.4.2–11.4.3)**:
     - Renders all 7 telemetry overlay chips (`Grade`, `Pace & GAP` default ON, `Heart Rate`, `Power`, `Cadence`, `GCT`, `Leg Stiffness (k_leg)`) plus the `Up to 2 overlays` / `Max 2 metriche` cue.
     - Enforces hard cap = `2` simultaneous overlays with automatic **FIFO replacement** on 3rd chip tap; Overlay #1 owns Right Y-Axis (solid stroke + colored axis labels), Overlay #2 plots dashed with its physical min–max bounds shown in its active legend pill.
     - Enforces inverted Y-axis for `Pace & GAP` (faster = higher) and standard Y-axis for `GCT` and all other 5 streams.
     - Disables unavailable sensor chips cleanly with localized tooltip (`Sensor data unavailable for this lap`) and zero runtime errors or NaNs.
  3. **Live Chart-to-Map Scrub Synchronization (§11.4.4)**:
     - Hover (desktop) or tap-and-horizontal-drag (mobile touch, never blocking vertical sheet scroll) moves a vertical crosshair on the chart and a synchronized high-contrast **glowing concentric GPS beacon** (`6 px` white core / `12 px` accent ring / `15 px` `#0B0F19` halo) live along the route polyline.
     - Updates a compact non-overflowing live readout strip showing `Lap Dist`, `Raw Dist`, `Alt (m)`, `Grade (%)`, and active overlay metrics with units; hides the map beacon gracefully (while continuing to update chart readout) if the scrubbed point falls inside an extended GPS dropout.

#### `US-49` — Sprint 8 Bilingual Localization (`EN`/`IT`), Dual-Fixture Diagnostic Report, Automated Docker Regression Suite & Visual Evidence (`31`–`36`)
- **As a** sports scientist (`domain-expert`) and runner (`user`) validating Sprint 8,
- **I want** complete `EN`/`IT` localization, updated quantitative diagnostic reports, automated Docker unit/widget regression tests across all 4 viewports, and 6 Golden PNG screenshots proving every outdoor, track, tile-style, mobile, and indoor fallback scenario,
- **So that** geospatial accuracy, biomechanical identity, responsive zero-overflow ergonomics, and bilingual polish are verified before release.
- **Acceptance Criteria**:
  1. **100% Bilingual Coverage (`EN` / `IT`)**: Implements all §11.6 (`domain-guidelines.md`) and §12.4 (`prd.md`) copy keys (including all 3 tile styles `Dark Matter` / `OSM` / `Topo`, coloring legends, 7 overlay chips, indoor fallback, and updated Tier 4 `ⓘ How to Read` guide mentioning clickable lap rows).
  2. **Automated Docker Test Suite (`0` `dart analyze` warnings, 100% passing)**:
     - **Pure-Dart Unit & Counter-Tests**: Coordinate sanity & Null-Island `(0, 0)` rejection, `500 m / 1 s` teleport spike rejection, tunnel/pause `isGpsTrackBreak`, $\le 3\text{ s}$ micro-gap interpolation, `hasValidGpsTrack` (outdoor vs. GPS-less treadmill vs. `< 25 m` stationary indoor drift), dual-tier RDP accuracy, exact `±0.01` `Inspector == SplitSummary` identity across all 29 laps of `24915433799.zip` and all 10 laps of `25271317917.zip`, Grade 5-band & Profile/RunType dynamic Pace 5-band classification, `12.0 m` elevation span floor, Max-2 FIFO overlay logic, and $O(\log N_k)$ scrub interpolation.
     - **Widget & Multi-Viewport Regression Tests (Deterministic Offline Tiles in Docker)**: Verifies zero RenderFlex overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` (`EN` & `IT`), Tier 4 click-to-open & active-row highlight, scroll-position preservation (`US-43`), `Prev`/`Next` lap stepping, 3-way tile & coloring toggles, Max-2 FIFO chip switching, unavailable sensor disabling, chart-to-map scrub updates, and indoor `"No GPS Track"` fallback.
  3. **Updated Dual-Fixture Diagnostic Report (`diagnostic-report.md` & `diagnostic-report.json`)**: Adds Sprint 8 Geospatial & Lap Inspector audit section reporting `hasValidGpsTrack`, valid/rejected GPS sample counts, RDP compression stats, full per-lap `+D / -D / Avg Grade / Peak Uphill / Peak Downhill / z_plot_span` verification (`24915433799.zip` & `25271317917.zip`), and Sprint 1–7 baseline invariance (`84/100` & `71/100`).
  4. **Sprint 8 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/31`–`36`)**:
     - `31-sprint8-desktop-lap-inspector-hilly-grade.png` (`1440×900` — `24915433799.zip` hilly lap in Right-Side Drawer with Tier 4 active-row highlight on left, `Dark Matter` basemap, `Grade / Slope` 5-band coloring + legend, `A`/`B` + chevrons, Elevation + `Pace & GAP` + `Heart Rate` dual overlay + live scrub beacon & readout).
     - `32-sprint8-desktop-track-4x1600m-pace-layers.png` (`1440×900` — `25271317917.zip` `Active`-Only `Lap 2` showing 3-layer map hierarchy [Excluded WU/Rest/CD dimmed dashed, Included `L4/L6/L8` solid, Selected `L2` foreground], `Pace` coloring with `Target (CV): 4:24–4:46 /km` legend, and `12.0 m` flat-track elevation floor).
     - `33-sprint8-map-styles-topo-and-osm.png` (`1440×900` — `Topo` [OpenTopoMap] and `OSM` [OpenStreetMap Standard] tile style switching + `Fit Full Run` view + `Clean Highlight` phase-colored foreground with dark halo contrast).
     - `34-sprint8-italian-inspector-overlays-and-scrub.png` (`1440×900` — Native Italian `IT` localization across Inspector header, `Lap Precedente`/`Lap Successivo`, 3-way map & coloring toggles, `Passo e GAP` + `Rigidezza (k_leg)` FIFO overlays, and live scrub readout).
     - `35-sprint8-mobile-portrait-inspector-sheet.png` (`390×844` — Smartphone Portrait Tier 4 frozen `SPLIT` map cue + Draggable Bottom Sheet open with zero overflow, compact KPI strip, map controls, and touch-scrubbed elevation/overlay profile).
     - `36-sprint8-indoor-no-gps-fallback.png` (`1440×900` — Synthetic GPS-less indoor activity rendering the bilingual `"Indoor / No GPS Track"` fallback card while keeping Header KPIs and Elevation/Telemetry Profile + overlays fully interactive).

### 12.4 Sprint 8 Bilingual Copy Keys (`en` / `it`)

Implements 100% of the canonical localization keys defined in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §11.6 (`lap_inspector_title` through `lap_inspector_sensor_unavailable`), extending the map tile style controls to the **3-Way Tile Style Selector** (`Dark Matter` / `OSM` / `Topo`) plus concise UI chrome labels:

| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `lapInspectorTileDarkLabel` | `Dark` | `Scura` |
| `lapInspectorTileDarkTooltip` | `OpenStreetMap Dark (Dark Theme)` | `OpenStreetMap Scuro (Tema Scuro)` |
| `lapInspectorTileOsmLabel` | `OSM` | `OSM` |
| `lapInspectorTileOsmTooltip` | `OpenStreetMap Standard (Streets & Landmarks)` | `OpenStreetMap Standard (Strade e Punti di Riferimento)` |
| `lapInspectorTileTopoLabel` | `Topo` | `Topo` |
| `lapInspectorTileTopoTooltip` | `OpenTopoMap (Contours, Hills & Trails)` | `OpenTopoMap (Curve di Livello, Rilievi e Sentieri)` |
| `lapInspectorMapStyleAriaLabel` | `Map Style` | `Stile Mappa` |
| `lapInspectorColorModeAriaLabel` | `Route Coloring` | `Colorazione Traccia` |
| `lapInspectorZoomInTooltip` | `Zoom In` | `Ingrandisci` |
| `lapInspectorZoomOutTooltip` | `Zoom Out` | `Riduci` |
| `lapInspectorCloseTooltip` | `Close Inspector` | `Chiudi Ispettore` |
| `lapInspectorLocalPrivacyNote` | `FIT parsed locally • Map tiles loaded on demand` | `File FIT elaborato in locale • Mappe caricate su richiesta` |
| `lapInspectorReadoutLapDist` | `Lap` | `Lap` |
| `lapInspectorReadoutAlt` | `Alt` | `Alt` |
| `lapInspectorReadoutGrade` | `Grade` | `Pend.` |

---

### 12.5 Post-Sprint 8 (`v1.7.2`) UX Polish — Non-Sticky Full-Width Wide-Viewport `ActivityBanner` (`US-50`)

#### `US-50` — Non-Sticky Edge-to-Edge `ActivityBanner` with Balanced Wide-Viewport Layout
- **As a** runner inspecting an activity on desktop or ultrawide screens (`>= 1024 px`),
- **I want** the `RUNNING SESSION` / `SESSIONE DI CORSA` header (`ActivityBanner`) to scroll naturally with the page (never pinned/sticky) and span the full viewport width edge-to-edge without empty side gaps,
- **So that** I get maximum vertical space while scrolling through Tiers 1–4 and enjoy a balanced, laboratory-grade header across wide monitors (`1280 px`, `1440 px`, `1920 px+`).
- **Acceptance Criteria**:
  1. **Non-Sticky Across All Viewports (`DashboardScreen`)**: `ActivityBanner` is rendered unconditionally as the first edge-to-edge child inside `SingleChildScrollView(key: ValueKey('dashboard_main_scroll_view'))` on mobile, tablet, AND desktop (`>= 1024 px`), leaving only `TopControlBar` persistent at the top.
  2. **Zero Side Gaps (Edge-to-Edge Full Width)**: `DashboardScreen`'s root `Column` uses `CrossAxisAlignment.stretch` and `ActivityBanner`'s root container enforces `width: double.infinity`, aligning inner content edges vertically with `TopControlBar` and dashboard cards (`20 px` desktop / `16 px` tablet / `12 px` mobile horizontal padding).
  3. **Balanced Wide-Viewport Internal Layout (`>= 1024 px`)**:
     - **Top Metadata Row**: Splits session identity (`RUNNING SESSION` / `SESSIONE DI CORSA` badge, file name, optional workout & filter pills, timestamp) on the left and hardware sensor badges flush right.
     - **Macro Metrics Strip**: Renders macro KPIs (`Distance`, `Active Time`, `Avg Pace`, `GAP`, `Elevation`, optional `Avg HR` & `Avg Power`) in a full-width proportional-flex row of subtle dark-lab metric tiles separated from metadata by a crisp `1 px` divider, with zero text truncation or RenderFlex overflow in `EN` and `IT` at `1024 px`, `1280 px`, `1440 px`, and `1920 px`.
  4. **Compact Mobile & Tablet Preservation (`< 1024 px`)**: Retains the compact wrapped layout on mobile and tablet with zero overflow.


---

## 13. Sprint 9 (v1.8 Evolution) — Automatic Hardware & Sensor Placement Detection + TCX / Degraded-Telemetry Support (`US-51` through `US-56`)

Following real-world client feedback (`docs/01-product/feedback-log.md`, 2026-12-10) and Domain Expert scientific formalization (§12 of [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md)), **Sprint 9 (v1.8 Evolution)** resolves the hardcoded watch/profile hardware bug (`Epix 2 Pro` shown on **`Garmin fēnix 8`** recordings), decouples hardware telemetry completely from `RunnerProfile`, introduces deterministic offline hardware & Running Dynamics placement-tier auto-inference with a mandatory **Placement Unknown Amber Warning** on unverifiable RD provenance, and extends RunAnalyzer to ingest **`.tcx`** and **`.zip`-wrapped `.tcx`** files (validated on real smartphone fixture `test/fixtures/25136401457.zip`) with truthful **Degraded-Telemetry UX** across all 4 dashboard tiers and the Sprint 8 GPS Map Inspector.

### 13.1 Sprint 9 UX Architecture & Interaction Blueprint

1. **Truthful `ActivityBanner` Hardware Chips & Clickable Hardware Details Popover / Bottom Sheet**:
   - **Per-Activity Hardware Ownership**: Replaces all static `activity.profile.watchModel`, `hrSensorModel`, and `sensorTier` badges in `ActivityBanner` with live per-activity `DetectedHardwareProfile` chips while preserving `US-50`'s non-sticky edge-to-edge wide-viewport layout and compact mobile wrapping.
   - **Compact Hardware Chip Cluster** (top-right on desktop `>= 1024 px`; wrapped row on mobile/tablet `< 1024 px`):
     - **Primary Recorder Chip**: Uses watch icon (`Icons.watch`) for sports watches or smartphone icon (`Icons.smartphone`) for phone apps, displaying resolved model identity (`Garmin fēnix 8 AMOLED (47/51mm)`, `Garmin Epix Pro (Gen 2) 47mm`, `RunnerUp Pixel 11 Pro with barometer`, or `"{Manufacturer} Device (ID {id})"` — never a hardcoded watch model).
     - **HR Source Chip** (`Icons.monitor_heart`): Displays confirmed external strap (`Garmin HRM 200`), `Optical Wrist HR`, neutral muted `Heart Rate (Source Unspecified)` (standard for `.tcx`), or `No HR Telemetry`.
     - **External RD / Footpod Chip** (conditional, shown only when an external Running Dynamics pod or footpod is detected, e.g., `Garmin Running Dynamics Pod`, `Stryd Footpod`; Bluetooth headphones such as `OpenRun by Shokz`, footwear/gear, and internal GNSS/barometer/radio chips are strictly excluded).
     - **Sensor Placement / Telemetry Confidence Pill**:
       - `verified` (`Tier 1 CoM`, `Tier 2 Chest`, `Tier 3 Footpod`, `Tier 4 Wrist`): emerald/cyan verified laboratory badge;
       - `assumedUnknownFallback`: prominent **amber warning pill** (`Icons.warning_amber_rounded`, `Sensor Placement Unknown (Estimated)` / `Posizione Sensore Sconosciuta (Stimata)`);
       - `noRunningDynamics`: calm neutral slate pill (`No Running Dynamics` / `Senza Running Dynamics`, zero warning tint).
   - **Interactive Hardware & Telemetry Details Popover / Bottom Sheet**:
     - Clicking or tapping any badge in the hardware chip cluster (subtle `ⓘ` affordance + pointer cursor) opens a dark-lab **Hardware & Telemetry Details** card (centered/anchored dialog popover on desktop `>= 1024 px`; scrollable `DraggableScrollableSheet`/modal bottom sheet on mobile/tablet `< 1024 px`, preserving main dashboard scroll position per `US-43`).
     - Displays:
       1. **Source File & Recorder**: Format (`.FIT` / `.TCX`), recorder model, manufacturer, firmware/software version (when present), and battery % / status (when present).
       2. **Detected Running Sensors**: External HR strap, RD Pod, footpod/Stryd with protocol badge (`ANT+` / `BLE`), firmware version, and battery % or status when reported in `.fit` `device_info` (strictly excluding headphones, gear, and internal chips).
       3. **HR Provenance & Running Dynamics Placement Inference**: Exact `HrSourceType`, inferred `SensorPlacementTier` (or `No Running Dynamics`), `Verified` vs `Assumed Unknown Fallback` confidence badge, concise inference reason, and full amber clinical caveat whenever `assumedUnknownFallback` is active.
       4. **Telemetry Stream Availability Matrix**: Compact cyan (available) vs. muted slate (unavailable) status pills for `GPS`, `Altitude`, `HR`, `Cadence`, `Power`, `GCT`, `Vert. Osc.`, and `L/R Balance`.

2. **Mandatory Placement-Unknown Amber Warning Banner (`placementConfidence == assumedUnknownFallback`)**:
   - Rendered as a crisp, dismissible **amber laboratory warning strip** directly beneath `ActivityBanner` (above `ActivityPhaseFilterPanel`) whenever Running Dynamics telemetry is present but sensor placement cannot be verified from file metadata.
   - Displays the exact domain-approved bilingual caveat (§12.2.2) explaining the conservative **`Tier 4 — Estimated`** fallback (`isStrydPower = false` unless Stryd dev fields exist) and calling out cautious interpretation of **`Δy / VR / SEF`**, **`GCT & k_leg`** (`±5–15 ms` bias shifts `k_leg` by `~6–9%`), **static `L/R Balance` offset** (rely on fatigue drift), and **`Power / RE_GAP`** thresholds.
   - Dismissing the strip keeps the amber confidence pill active in `ActivityBanner` so the runner can re-open the full explanation at any time.
   - **Zero False Alarms**: Never displayed on `verified` runs (`24915433799.zip`, `25271317917.zip`) or `noRunningDynamics` runs (`25136401457.zip`).

3. **Athlete-Only `RunnerProfile` & Streamlined `ProfileManagerModal`**:
   - Removes `watchModel`, `hrSensorModel`, `dynamicsSensorModel`, and `sensorTier` from `RunnerProfile` and completely removes the `Sensor Hardware Placement Tier` dropdown from `ProfileManagerModal`.
   - Renames modal header to **`RUNNER PROFILE MANAGER`** (`GESTIONE PROFILI ATLETA`), top-bar button tooltip to **`Runner Profile Manager`** (`Gestione Profilo Atleta`), and default reference profile to **`Default Runner`** (preserving exact `91.0 kg`, `172 cm`, `L0 = 80.0 cm`, `HR 40/165/180`, `LT 4:35 /km`).
   - Profile list subtitle reflects athlete physiology cleanly (`91kg • 172cm • LT 4:35/km`) with zero hardware references.
   - `RunnerProfile.fromJson` silently ignores legacy persisted hardware/tier JSON keys (100% backward-compatible with existing browser `localStorage`).
   - `Import from Loaded FIT` (`Importa da FIT Caricato`) imports athlete anthropometrics/HR anchors only and is shown only when a `.fit` activity (not `.tcx`) is loaded.

4. **Unified `.fit` / `.tcx` / `.zip` Upload & 3-Sample Clean Startup Empty State**:
   - File picker accepts `['fit', 'tcx', 'zip']` (case-insensitive), and upload CTA / empty-state subtitle copy explicitly advertise **`.FIT / .TCX / .ZIP`** in both `EN` and `IT`.
   - Clean Startup Empty State (`DashboardScreen._buildEmptyState`) presents a mathematically centered samples divider (`OR TRY A SAMPLE WORKOUT` / `OPPURE SCEGLI UN ALLENAMENTO DI ESEMPIO`) above a **compact vertical borderless link list** (`maxWidth: 380`, `minHeight >= 44 px`, muted icon + clickable filename-free title + subtle right-aligned format tag `FIT` / `TCX • No RD`, zero overflow on `375×812`, `812×375`, `768×1024`, `1440×900`):
     1. **`Long Run — 28.9 km`** (`FIT`) — `24915433799.zip` (`Garmin Epix Pro Gen 2` + `HRM 200` + `RD Pod`)
     2. **`4x1600m Threshold — 12.1 km`** (`FIT`) — `25271317917.zip` (`Garmin fēnix 8 AMOLED` + `HRM 200` + `RD Pod`)
     3. **`Track Run — 10.1 km`** (`TCX • No RD`) — `25136401457.zip` (`RunnerUp Pixel 11 Pro` + `27` laps + Degraded-Telemetry Mode)
   - `ActivityPhaseFilterPanel` source-lap reset button and Tier 4 sync badge adapt truthfully to file format (`FIT Laps` / `Lap FIT` for `.fit`; `TCX Laps` / `Lap TCX` for `.tcx`).

5. **Graceful Degraded-Telemetry Dashboard UX (TCX / No-RD / No-Power Mode)**:
   - **Tier 1 — `HealthScorePanel`**:
     - Overall gauge displays weight-renormalized score over available pillars (`N/4`), accompanied by a calm pill **`Partial Telemetry (2/4 Pillars)`** / **`Telemetria Parziale (2/4 Pilastri)`** when `availablePillarCount < 4` (or muted `N/A` when `0/4`).
     - Partial active pillars (`Economy` = `Partial (Cadence Only)`, `Durability` = `Partial (Cardio Pa:Hr Only)`) show their live score plus a compact scope sub-label and transparent weight-breakdown tooltip.
     - Unavailable pillars (`Spring-Mass Elasticity`, `Bilateral Symmetry`) render a clean muted ring displaying **`N/A`** and **`Requires Running Dynamics Sensor`** (zero `80/100` fake scores, zero red warning borders).
   - **Tier 1 — `KpiCardsGrid` (16 Cards)**:
     - Preserves the uniform 4-category grid structure.
     - Active KPIs (`Cadence`, derived `Step Length`, `Aerobic Decoupling Pa:Hr`) render live values, dynamic 3-zone badges, and full scientific tooltips.
     - Missing RD/Power KPIs render neutral muted **`N/A`** + compact slate pill (`Requires Running Dynamics Sensor` / `Requires Power Sensor`) with zero `0.0`, zero `NaN`, and zero red/amber false alarms; hovering/tapping still opens the educational metric tooltip noting the required sensor.
   - **Tier 1 — `VirtualCoachPanel`**:
     - Runs available rules (**Rule 1** cadence-only trigger `spm < refSpm - 6.0` with cadence-appropriate coaching copy when `ORI == null`, **Rule 5** `Pa:Hr` cardiac drift, plus **Confirmed Strengths** for Aerobic Durability & Optimal Cadence).
     - Displays a calm informational scope notice (`coach_partial_scope_note`) stating that biomechanical rules (`Stiffness`, `Vertical Bounce`, `L/R Symmetry`) are paused without a Running Dynamics sensor.
   - **Tier 2 — Chart 1 (`SynchronizedExplorerChart`)**:
     - Fully interactive on `Pace`, `GAP`, `HR`, `Cadence`, `Elevation`, and derived `Step Length`; unavailable stream selector chips (`Power`, `k_leg`, `GCT`, `VO`, `L/R Bal`) render muted/disabled with localized sensor tooltips.
   - **Tier 3 — Charts 2, 3, 4, 5, 6, 7A**:
     - **Charts 2, 3, 4, 7A** (RD-only): Render compact, uniform **Telemetry Unavailable Cards** inside their existing `SectionCard` (preserving `TIER 3 • CHART Y` badge and `ⓘ How to read` guide, replacing empty plot canvases with a clean centered dark-lab callout stating `Requires Running Dynamics Sensor` and listing the missing telemetry streams).
     - **Chart 5 (`AerobicDecouplingChart`)**: 100% active on `EF_GAP`, `H1/H2` means, OLS trendline, and `Pa:Hr %`; hides the `EF_Power` / `Pw:Hr` toggle when `hasPower == false`.
     - **Chart 6 (`PaceBucketProfileChart`)**: Active on observed vs. theoretical `Cadence` and derived `Step Length` across `0:15/km` pace buckets; nullable RD fields (`avgStanceTimeMs`, `avgLegStiffnessKNm`, `avgVerticalRatioPercent`) never plot `0.0`.
   - **Tier 4 — Chart 7B (`SplitsHeatmapTable`) & Sprint 8 GPS Map Inspector**:
     - Lists all `27` manual `~380 m` laps (`TCX Laps (27)`) with active `SPLIT`, `DIST`, `PACE`, `GAP`, `GRADE`, `HR`, `CADENCE`, and derived `STEP L` cells, rendering clean muted `—` cells (zero `0.0`, zero red heatmap tint) for unavailable RD/Power columns.
     - Clicking any lap opens the Sprint 8 **Lap GPS Map & Elevation Inspector** 100% active on the `27` GPS track loops (`hasValidGpsTrack == true`, barometric elevation profile, `Grade`, `Pace & GAP`, `HR`, `Cadence` overlays + live scrub beacon), with `Power`, `GCT`, `L/R Balance`, and `k_leg` overlay chips cleanly disabled.

---

### 13.2 Sprint 9 Prioritized Backlog Summary (`US-51` – `US-56`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :---: |
| `US-51` | **Offline FIT Hardware & Sensor Auto-Detection, Peripheral Filtering, Truthful `ActivityBanner` Chips & Hardware Details Popover / Sheet** | `P0 - Critical` | `READY` |
| `US-52` | **Deterministic Sensor Placement Tier Auto-Inference (`Tier 1–4` / `No Running Dynamics`) & Mandatory Placement-Unknown Amber Warning** | `P0 - Critical` | `READY` |
| `US-53` | **Athlete-Only `RunnerProfile` Cleanup & Backward-Compatible `ProfileManagerModal`** | `P0 - Critical` | `READY` |
| `US-54` | **Native `.tcx` & `.zip`-Wrapped `.tcx` Ingestion, 5-Point Smartphone-GPS Speed Hygiene, Adaptive Active Gate & 3-Sample Startup UX** | `P0 - Critical` | `READY` |
| `US-55` | **Graceful Degraded-Telemetry / No-Running-Dynamics Dashboard UX (Tiers 1–4, Nullable Renormalized Scores & Scoped Coach)** | `P0 - Critical` | `READY` |
| `US-56` | **Sprint 9 Bilingual Localization (`EN`/`IT`), Tri-Fixture Diagnostic Report, Automated 4-Viewport Docker Suite & Visual Evidence (`37`–`42`)** | `P0 - Critical` | `READY` |

---

### 13.3 Detailed User Stories & Acceptance Criteria (`US-51` – `US-56`)

#### `US-51` — Offline FIT Hardware & Sensor Auto-Detection, Peripheral Filtering, Truthful `ActivityBanner` Chips & Hardware Details Popover / Sheet
- **As a** runner who upgrades watches or switches between external sensors across sessions,
- **I want** RunAnalyzer to automatically identify my exact recording device and external running sensors from each uploaded file (while ignoring Bluetooth headphones and shoes) and let me inspect protocol, firmware, and battery details on demand,
- **So that** my `Garmin fēnix 8` or `Garmin Epix Pro (Gen 2)` is always shown accurately per activity without manual configuration.
- **Acceptance Criteria**:
  1. **Offline Manufacturer & Product Registry (§12.1.2)**: Decodes `file_id` (`mesg 0`), `device_info` (`mesg 23`), and paired friendly names (`mesg 147`) to resolve primary recorder and external sensors accurately—including `Garmin Epix Pro (Gen 2) 42/47/51mm` (`4312`/`4313`/`4314`), `Garmin fēnix 8 Solar / AMOLED` (`4532`/`4533`/`4534`/`4536`), Forerunner 255/265/955/965/570/970, fēnix 7/7 Pro, Enduro 2/3, HRM straps (`4606` `HRM 200`, `4130` `HRM-Pro Plus`, `3300` `HRM-Pro`, `4440` `HRM-Fit`, `3299` `HRM-Dual`, `1752`/`2327` `HRM-Run`, `1743` `HRM-Tri`, `4607` `HRM 600`), `Garmin Running Dynamics Pod` (`2593`), plus Polar, COROS, Suunto, Wahoo, Apple, Stryd (`mfg=265`), and RunScribe (`mfg=113`). Unknown IDs format truthfully as `"{Manufacturer} Device (ID {productId})"` — **never** hardcoded `'Garmin Epix 2 Pro'`.
  2. **Strict Peripheral Filtering (§12.1.2)**: Completely excludes Bluetooth audio/headphones (e.g., `OpenRun by Shokz` in `mesg 147`), shoes/footwear/gear, and internal bus components (GNSS, barometer, radio, sensor hub) from displayed sensors, while retaining `local_device_type == 8` internally for optical wrist HR inference.
  3. **Truthful HR Source Provenance (§12.1.2)**: Classifies HR strictly across the 4-level hierarchy (`externalStrap` > `opticalWrist` > `unspecified` > `none`), overriding local OHR when an external strap is paired and displaying `Heart Rate (Source Unspecified)` whenever HR telemetry exists without hardware provenance.
  4. **Truthful `ActivityBanner` Chips & Interactive Hardware Details Popover / Bottom Sheet**:
     - Displays per-activity chips sourced strictly from `activity.detectedHardware` (watch vs. smartphone icon, HR source, external RD/footpod if present, placement confidence pill), preserving `US-50` non-sticky full-width desktop layout and zero-overflow mobile wrapping.
     - Clicking/tapping the hardware chip cluster opens a dark-lab **Hardware & Telemetry Details** popover (desktop `>= 1024 px`) or bottom sheet (mobile/tablet `< 1024 px`) displaying recorder, detected running sensors with protocol (`ANT+`/`BLE`), firmware/software version, and battery %/status when available, HR source provenance, placement inference rationale, and available telemetry stream pills—preserving main scroll position (`US-43`).
  5. **Real-Fixture Verification**: `24915433799.zip` displays `Garmin Epix Pro (Gen 2) 47mm` + `Garmin HRM 200` + `Garmin Running Dynamics Pod`; `25271317917.zip` displays **`Garmin fēnix 8 AMOLED (47/51mm)`** + `Garmin HRM 200` + `Garmin Running Dynamics Pod` with **`OpenRun by Shokz` absent** everywhere.

#### `US-52` — Deterministic Sensor Placement Tier Auto-Inference (`Tier 1–4` / `No Running Dynamics`) & Mandatory Placement-Unknown Amber Warning
- **As a** runner relying on biomechanical stiffness, vertical oscillation, and power effectiveness targets,
- **I want** RunAnalyzer to infer my Running Dynamics sensor placement tier automatically from file evidence—and warn me clearly whenever placement cannot be confirmed,
- **So that** I always know the scientific confidence of my biomechanical metrics without manually selecting a tier per workout.
- **Acceptance Criteria**:
  1. **Strict Telemetry Gate & 5-Level Priority Hierarchy (§12.2.1)**:
     - **Gate 0**: When `hasRunningDynamicsStreams == false` (no non-null `stance_time`, `vertical_oscillation`, `stance_time_balance`, or `vertical_ratio`), sets `inferredPlacementTier = null`, `placementConfidence = noRunningDynamics`, `isStrydPower = false` (unless Stryd dev fields present).
     - **Priority 1**: Waist/pelvic RD Pod (`prod=2593` / ANT+ `devType=30`) $\implies$ `tier1PelvicCoM` (`verified`, `isStrydPower = false`).
     - **Priority 2**: RD-capable thoracic chest strap (`HRM-Run`/`Tri`/`Pro`/`Pro Plus`/`Fit`/`600`/`TICKR X`; **strictly excluding** HR-only straps such as `HRM 200` [`4606`], `HRM-Dual`, Polar H10) $\implies$ `tier2ThoracicStrap` (`verified`, `isStrydPower = false`).
     - **Priority 3**: Shoe footpod (Stryd `mfg=265`, RunScribe `mfg=113`, ANT+ SDM `devType=124`) $\implies$ `tier3Footpod` (`verified`, `isStrydPower = true` iff Stryd confirmed).
     - **Priority 4**: Confirmed Wrist-RD-capable primary watch with no unrecognized external RD/SDM sensor $\implies$ `tier4WristOnly` (`verified`, `isStrydPower = false`).
     - **Priority 5**: RD streams present with all Priorities 1–4 unmatched (stripped `device_info`, unrecognized 3rd-party pod, ambiguous multi-mount pod) $\implies$ **`tier4WristOnly` conservative fallback** + **`placementConfidence = assumedUnknownFallback`** (`isStrydPower = true` iff Stryd dev fields explicitly present).
  2. **Mandatory Placement-Unknown Amber Warning Banner & Popover Caveat (§12.2.2)**:
     - Whenever `placementConfidence == assumedUnknownFallback`, renders an amber warning pill in `ActivityBanner` AND a dismissible amber warning banner directly below `ActivityBanner` containing the verbatim §12.2.2 bilingual guidance (covering `Tier 4 — Estimated` fallback, `Δy/VR/SEF`, `GCT & k_leg` `±5–15 ms → ~6–9%` shift, static `L/R Balance` offset vs. fatigue drift, and `Power/RE_GAP` thresholds).
     - Clicking the amber badge in `ActivityBanner` opens Hardware Details showing the full warning even after dismissing the strip.
     - Zero warning rendered for `verified` (`24915433799.zip`, `25271317917.zip`) or `noRunningDynamics` (`25136401457.zip`).
  3. **Downstream Calibration Ownership**: All `ThresholdEvaluator`, `ActivityAnalyzer`, `Tooltip`, and `KpiCardsGrid` references to sensor placement tier and `isStrydPower` consume `activity.detectedHardware` (zero reads from `RunnerProfile`), preserving exact Sprint 1–8 scores (`84/100` & `71/100`) on both `.fit` fixtures.

#### `US-53` — Athlete-Only `RunnerProfile` Cleanup & Backward-Compatible `ProfileManagerModal`
- **As a** runner managing my physiological profile,
- **I want** `RunnerProfile` to store only my body measurements and physiological thresholds (mass, height, leg length, HR anchors, LT pace, optional rFTPw) without outdated watch, strap, or sensor-tier dropdowns,
- **So that** my profile stays clean and accurate even when I run with different watches, straps, or smartphone apps.
- **Acceptance Criteria**:
  1. **Domain Model Cleanup (§12.1.1)**: Permanently removes `watchModel`, `hrSensorModel`, `dynamicsSensorModel`, and `sensorTier` from `RunnerProfile`, its constructor, `copyWith`, and `toJson`. Retains `SensorPlacementTier` enum strictly for per-activity `DetectedHardwareProfile`.
  2. **Device-Agnostic Default Profile**: Updates `RunnerProfile.defaultReferenceProfile()` name to **`'Default Runner'`** while preserving exact reference anthropometrics & physiology (`91.0 kg`, `172 cm`, `L0 = 80.0 cm`, `HR 40/165/180`, `LT 4:35 /km`).
  3. **Backward-Compatible Persistence**: `RunnerProfile.fromJson` silently ignores legacy keys (`watchModel`, `hrSensorModel`, `dynamicsSensorModel`, `sensorTier`) so previously saved browser profiles load cleanly with zero migration errors.
  4. **Simplified `ProfileManagerModal` (Desktop & Mobile)**: Removes the Sensor Placement Tier dropdown completely, updates modal title (`RUNNER PROFILE MANAGER` / `GESTIONE PROFILI ATLETA`), top-bar tooltip, and profile list subtitles (`91kg • 172cm • LT 4:35/km`), and displays `Import from Loaded FIT` only when a `.fit` activity is loaded.

#### `US-54` — Native `.tcx` & `.zip`-Wrapped `.tcx` Ingestion, 5-Point Smartphone-GPS Speed Hygiene, Adaptive Active Gate & 3-Sample Startup UX
- **As a** runner exporting `.tcx` workouts from smartphone apps (like RunnerUp) or third-party platforms,
- **I want** to upload uncompressed `.tcx` or `.zip`-wrapped `.tcx` files directly into RunAnalyzer and analyze them with clean speed, cadence, lap, and GPS map accuracy,
- **So that** I can inspect smartphone and legacy GPS+HR runs in the exact same laboratory workflow as Garmin `.fit` files.
- **Acceptance Criteria**:
  1. **Unified `.fit` / `.tcx` / `.zip` Dispatch (§12.3.1)**: `ActivityIngestor` detects `.fit` first inside `.zip` archives, falling back to `.tcx` (case-insensitive); raw uploads detect both `.FIT` magic and XML/TCX headers (`<?xml` / `<TrainingCenterDatabase`). File picker accepts `['fit', 'tcx', 'zip']`.
  2. **TCX v2 Trackpoint, Creator & Lap Parsing (§12.3.2 & §12.3.5)**: Extracts `<Creator><Name>` verbatim (`RunnerUp Pixel 11 Pro with barometer`) + optional `<Version>`, `<Time>`, `<Position>`, `<AltitudeMeters>`, `<DistanceMeters>`, `<HeartRateBpm><Value>`, optional `<Watts>`/`<Speed>`, single-leg `<RunCadence>` normalized to double-leg SPM (`2 * c` for `c in (40, 125]`; `c` for `c in (125, 240]`; else `null`), and all `<Lap>` elements (`Active` $\to$ `LapPhase.active`, `Resting` $\to$ `LapPhase.rest`) into `RawFitActivity` with `sourceFormat = ActivitySourceFormat.tcx`.
  3. **5-Point Centered TCX Speed Hygiene & Adaptive Stage 2 Active Gate (§12.3.3–12.3.4)**:
     - When `<Speed>` is absent, computes 5-point centered finite-difference speed within contiguous temporal blocks ($\Delta t \le 3.0\text{ s}$), synthesizes Haversine distance if `<DistanceMeters>` is absent, rejects raw spikes $> 12.0\text{ m/s}$, and sets `v = 0.0` at gap boundaries so Stage 2 pause trimming works identically to `.fit`.
     - Stage 2 active gate enforces $v \ge 1.80 \land \text{SPM} \ge 135$ when `cadenceSpm != null`, and $v \ge 1.80$ alone when `cadenceSpm == null` (never collapsing cadence-less TCX/FIT files).
  4. **3-Sample Clean Startup Empty State & Truthful Source Labels**:
     - Updates upload CTAs and subtitle copy in `EN`/`IT` to `.FIT / .TCX / .ZIP`.
     - Adds a 3rd responsive sample button in the Empty State (`10.1 km Track Run (TCX • No RD)` / `10,1 km Pista (TCX • Senza RD)`) loading `25136401457.zip` cleanly on desktop and mobile (`>= 44 px` height, zero overflow).
     - Displays `TCX Laps` (`Lap TCX`) in `ActivityPhaseFilterPanel` and Tier 4 sync pill when `sourceFormat == tcx` (preserving `FIT Laps` / `Lap FIT` for `.fit`).

#### `US-55` — Graceful Degraded-Telemetry / No-Running-Dynamics Dashboard UX (Tiers 1–4, Nullable Renormalized Scores & Scoped Coach)
- **As a** runner uploading a GPS + HR + Cadence activity without a Running Dynamics pod or Power meter (such as `25136401457.zip`),
- **I want** RunAnalyzer to calculate honest renormalized scores for the pillars I have data for and clearly mark unavailable biomechanical metrics and charts as requiring a Running Dynamics or Power sensor,
- **So that** I get real value from pacing, cadence, cardiac drift, and GPS lap analysis without misleading fake scores, zeroed-out bars, or false red warnings.
- **Acceptance Criteria**:
  1. **Weight-Renormalized Nullable 4-Pillar Health Scoring (§12.4.1)**:
     - Replaces `null -> 80.0` and `bLPct == null -> devBal = 0.0` defaults with strict available-weight renormalization ($W_p = \sum_{j \in \mathcal{A}_p} w_{p,j}$).
     - Returns `null` (`N/A`) for any pillar with `0` available sub-metrics (`Spring-Mass Elasticity` and `Bilateral Symmetry` on `25136401457.zip`) and exposes `isPartial` + scope label for partial pillars (`Economy: Cadence Only`, `Durability: Cardio Pa:Hr Only`).
     - Renormalizes Overall Health Score strictly over available pillars (`availablePillarCount`) and renders the calm badge `Partial Telemetry ({N}/4 Pillars)` / `Telemetria Parziale ({N}/4 Pilastri)` whenever `< 4`.
     - Guarantees **exact bit-for-bit Sprint 1–8 score invariance** on full-telemetry `.fit` runs (`84/100` & `71/100`).
  2. **Tier 1 KPI Grid & Scoped Virtual Coach (§12.4.2)**:
     - Available KPIs (`Cadence`, derived `Step Length`, `Pa:Hr`) render live values and 3-zone badges; missing RD/Power KPIs render neutral muted `N/A` + `Requires Running Dynamics Sensor` / `Requires Power Sensor` (zero `0.0`, zero `NaN`, zero red/amber alarms).
     - Virtual Coach evaluates **Rule 1** (cadence-only trigger when `ORI == null`), **Rule 5** (`Pa:Hr`), and applicable **Strengths**, skips Rules 2–4 cleanly, and displays the bilingual `coach_partial_scope_note`.
  3. **Tiers 2, 3, 4 & Sprint 8 GPS Inspector Graceful Degradation (§12.4.2)**:
     - **Chart 1**: Active on `Pace`, `GAP`, `HR`, `Cadence`, `Elevation`, `Step Length`; unavailable stream chips cleanly disabled.
     - **Charts 2, 3, 4, 7A**: Render compact, dark-lab **Telemetry Unavailable Cards** (`Requires Running Dynamics Sensor`) preserving `SectionCard` headers & `ⓘ How to read` guides (zero empty axes or zero-height bars).
     - **Chart 5**: 100% active on `EF_GAP` + `H1/H2` + OLS + `Pa:Hr %`; `EF_Power` toggle hidden when `hasPower == false`.
     - **Chart 6**: Active on `Cadence` & derived `Step Length` vs. theoretical curves across `0:15/km` buckets; nullable RD bucket fields never render `0.0 ms`.
     - **Tier 4 (`Chart 7B`)**: Renders all laps (`27` × `~380 m` on `25136401457.zip`) with muted `—` cells (zero red shading) for unavailable RD/Power columns.
     - **Sprint 8 GPS Map Inspector**: 100% functional on `25136401457.zip`'s `27` track loops with barometric elevation + `Grade`, `Pace & GAP`, `HR`, `Cadence` overlays & scrub beacon; RD/Power overlay chips cleanly disabled.

#### `US-56` — Sprint 9 Bilingual Localization (`EN`/`IT`), Tri-Fixture Diagnostic Report, Automated 4-Viewport Docker Suite & Visual Evidence (`37`–`42`)
- **As a** sports scientist (`domain-expert`) and runner (`user`) validating Sprint 9,
- **I want** complete `EN`/`IT` localization, an expanded tri-fixture diagnostic report covering both `.fit` fixtures and the new `.tcx` fixture, automated Docker regression & counter-tests across all 4 viewports, and 6 Golden PNG screenshots,
- **So that** hardware auto-detection accuracy, unknown-placement safety, TCX degraded-telemetry truthfulness, and responsive zero-overflow UX are rigorously verified before release.
- **Acceptance Criteria**:
  1. **100% Bilingual Coverage (`EN` / `IT`)**: Implements all §12.5.2 (`domain-guidelines.md`) and §13.4 (`prd.md`) localization keys across `ActivityBanner`, Hardware Details popover/sheet, Placement Unknown warning banner, athlete-only `ProfileManagerModal`, 3-format upload & 3-sample Empty State, degraded Tier 1–4 panels, and `TCX Laps` badges.
  2. **Automated Docker Test Suite (`0` `dart analyze` warnings, 100% passing)**:
     - **Pure-Dart Unit & Counter-Tests**: FIT product registry (`Epix Pro Gen 2 47mm` `4313`, `fēnix 8 AMOLED` `4536`, unknown ID fallback), headphone/internal-chip exclusion (`OpenRun by Shokz`), HR provenance 4-level hierarchy, all 5 placement-inference priorities + Gate 0 (specifically verifying `fēnix 8 + HRM 200` without RD Pod $\implies$ `tier4WristOnly` `verified`, `fēnix 8 + HRM-Pro Plus` $\implies$ `tier2ThoracicStrap` `verified`, `Stryd` $\implies$ `tier3Footpod` `isStrydPower=true`, stripped `device_info` + RD $\implies$ `assumedUnknownFallback` warning), legacy `RunnerProfile.fromJson` backward compatibility, TCX/ZIP-TCX ingestion & single-leg cadence doubling & 5-point speed spike/pause hygiene, cadence-less active gate, and weight-renormalized nullable 4-pillar scoring (exact `84/100` & `71/100` invariance + `25136401457.zip` `2/4` partial telemetry).
     - **Widget & 4-Viewport Regression Tests**: Zero RenderFlex overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in both `EN` and `IT` covering `fēnix 8` banner + Hardware Details popover/sheet, Placement Unknown amber banner + dismiss/re-open, athlete-only `ProfileManagerModal`, 3-sample Empty State, and `25136401457.zip` TCX degraded dashboard + Sprint 8 GPS Map Inspector.
  3. **Tri-Fixture Diagnostic Report (`diagnostic-report.md` & `diagnostic-report.json`)**: Reports full hardware detection, sensor placement confidence, HR provenance, and biomechanical outputs across all 3 real fixtures (`24915433799.zip`, `25271317917.zip`, and `25136401457.zip`) plus synthetic placement-inference counter-test verdicts.
  4. **Sprint 9 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/37`–`42`)**:
     - `37-sprint9-fenix8-autodetect-and-hardware-popover.png` (`1440×900` — `25271317917.zip` showing **`Garmin fēnix 8 AMOLED (47/51mm)`**, `Garmin HRM 200`, `Garmin Running Dynamics Pod`, `Tier 1 CoM (Verified)` [zero `OpenRun by Shokz`], with Hardware Details Popover open displaying ANT+/BLE, firmware, battery %, and telemetry streams).
     - `38-sprint9-unknown-placement-warning-fallback.png` (`1440×900` — Synthetic stripped-`device_info` RD activity displaying the amber `Sensor Placement Unknown (Estimated Fallback)` pill and prominent amber Placement Unknown Warning Banner).
     - `39-sprint9-tcx-degraded-tier1-and-coach.png` (`1440×900` — `25136401457.zip` TCX loaded: `RunnerUp Pixel 11 Pro with barometer`, `Heart Rate (Source Unspecified)`, `No Running Dynamics` pill, weight-renormalized Overall Score with `Partial Telemetry (2/4 Pillars)`, muted `N/A` Spring/Symmetry gauges & RD/Power KPIs, and scoped Virtual Coach).
     - `40-sprint9-tcx-charts-table-and-gps-inspector.png` (`1440×900` — `25136401457.zip` TCX showing active Charts 1, 5 (`EF_GAP`), and 6 (Cadence & Step Length), compact `Requires Running Dynamics Sensor` cards on Charts 2/3/4/7A, `TCX Laps (27)` Tier 4 table with muted `—` RD/Power cells, and open Sprint 8 GPS Map Inspector on a 380 m track loop).
     - `41-sprint9-italian-hardware-profile-and-tcx.png` (`1440×900` — Full Italian `IT` localization across athlete-only `Gestione Profili Atleta` modal [no hardware/tier dropdown], 3-sample `.FIT / .TCX / .ZIP` Empty State, and Italian TCX degraded-telemetry view).
     - `42-sprint9-mobile-portrait-hardware-and-tcx.png` (`390×844` — Smartphone Portrait verifying zero-overflow wrapped `ActivityBanner` hardware chips, Hardware Details bottom sheet, Placement Unknown amber banner, and TCX degraded Tier 1 & Tier 4).

### 13.4 Sprint 9 Bilingual Copy Keys (`en` / `it`)

Implements 100% of the canonical localization keys defined in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §12.5.2 (`hw_recorder_label` through `coach_partial_scope_note`), plus the following UI chrome, profile cleanup, upload, and degraded-chart keys:

| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `uploadFile` | `Upload .FIT / .TCX / .ZIP` | `Carica .FIT / .TCX / .ZIP` |
| `emptyStateUploadCta` | `Upload .FIT / .TCX / .ZIP File` | `Carica file .FIT / .TCX / .ZIP` |
| `noActivitySubtitle` | `Upload your .FIT, .TCX, or .ZIP activity file to start biomechanical analysis, or choose one of the built-in sample workouts.` | `Carica un tuo file attività .FIT, .TCX o .ZIP per avviare l'analisi biomeccanica, oppure scegli uno degli allenamenti di esempio.` |
| `sampleTcxTrackTitle` | `10.1 km Track Run (TCX • No RD)` | `10,1 km Pista (TCX • Senza RD)` |
| `profileTooltip` | `Runner Profile Manager` | `Gestione Profilo Atleta` |
| `profileModalTitle` | `RUNNER PROFILE MANAGER` | `GESTIONE PROFILI ATLETA` |
| `tcxLapsBtn` | `TCX Laps` | `Lap TCX` |
| `hwDetailsTitle` | `Detected Hardware & Telemetry` | `Hardware e Telemetria Rilevati` |
| `hwDetailsOpenTooltip` | `Inspect detected device, sensors, protocol & battery details` | `Ispeziona dispositivo, sensori, protocollo e batteria rilevati` |
| `hwDetailsFormatLabel` | `Source Format` | `Formato File` |
| `hwDetailsExternalSensorsTitle` | `External Running Sensors` | `Sensori di Corsa Esterni` |
| `hwDetailsNoExternalSensors` | `No external running sensors recorded in file` | `Nessun sensore di corsa esterno registrato nel file` |
| `hwDetailsHrSourceTitle` | `Heart Rate Source` | `Sorgente Frequenza Cardiaca` |
| `hwDetailsPlacementTitle` | `Running Dynamics Placement` | `Posizionamento Running Dynamics` |
| `hwDetailsStreamsTitle` | `Available Telemetry Streams` | `Tracce Telemetriche Disponibili` |
| `hwDetailsProtocolLabel` | `Protocol` | `Protocollo` |
| `hwDetailsFirmwareLabel` | `Firmware` | `Firmware` |
| `hwDetailsBatteryLabel` | `Battery` | `Batteria` |
| `hwPlacementWarningDismiss` | `Dismiss` | `Chiudi` |
| `chartUnavailableTitle` | `Telemetry Unavailable for This File` | `Telemetria Non Disponibile per Questo File` |
| `chartUnavailableRdBody` | `This chart requires Running Dynamics telemetry (Ground Contact Time, Vertical Oscillation, or L/R Balance) from a compatible pod, chest strap, or watch.` | `Questo grafico richiede telemetria Running Dynamics (Tempo di Contatto, Oscillazione Verticale o Bilanciamento S/D) da un pod, fascia o orologio compatibile.` |
| `lapInspectorLocalPrivacyNote` | `Activity parsed locally • Map tiles loaded on demand` | `Attività elaborata in locale • Mappe caricate su richiesta` |

---

## 14. Sprint 10 (v1.9 Evolution) — Dedicated Lap, Phase & Map Editor Modal + Compact Dashboard Summary (`US-57` through `US-62`)

Following client feedback (`docs/01-product/feedback-log.md`, 2026-12-11) and Domain Expert mathematical formalization (§13 of [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md)), **Sprint 10 (v1.9 Evolution)** streamlines the main dashboard by replacing the expandable inline `ActivityPhaseFilterPanel` with a **Compact Non-Expandable Dashboard Summary Bar** and introduces a unified **Dedicated Lap, Phase & Map Editor Modal** (replacing the legacy `EditLapsSheet` across Desktop, Tablet, and Mobile). The modal operates on an isolated local draft (`Apply Changes` / `Cancel`) combining a **60 FPS timeline-synchronized read-only full-run GPS map**, the upgraded **2-lane interactive timeline (`LapEditorTrack`)** with adjacent-lap Duration + Distance pin-drag tooltips and a live hover telemetry strip, an **integrated scrollable lap list**, and **precision numeric Duration & Distance (`km`) editors with steppers** using deterministic local boundary shifting—preserving 100% Sprint 1–9 biomechanical invariance, scroll-position anchoring (`US-43`), scroll safety (`US-13`), indoor fallback, and full `EN`/`IT` responsive parity across `375×812`, `812×375`, `768×1024`, and `1440×900`.

### 14.1 Sprint 10 UX Architecture & Interaction Blueprint

1. **Compact Non-Expandable Dashboard Summary Bar (`ActivityLapSummaryBar`, replacing `ActivityPhaseFilterPanel`)**:
   - **Zero Inline Clutter**: Replaces the bulky inline expandable lap/phase editor on the main dashboard with a sleek, non-expandable single-card dark-lab summary bar positioned directly beneath `ActivityBanner` (and below `PlacementWarningBanner` when present).
   - **At-a-Glance Telemetry & Compact Visual Phase Strip**:
     - Left/Top Metadata: Source badge (`FIT Laps` / `TCX Laps` / `Auto 1 km` / `Custom Laps`), included/total lap count (`4 / 10 laps`), analyzed distance & percentage (`6.38 / 12.10 km • 53%`), and analyzed duration (`28:18`).
     - Center Visual Phase Strip: Slim (`10–14 px` tall) proportional horizontal ribbon spanning the full raw run `[0.0, D_raw_total]`, color-coded by each lap's canonical §10.1.1 phase color with excluded laps visibly dimmed and diagonally hatched (`~28%` opacity) so workout structure and active exclusions remain legible in a single glance.
     - Right/Bottom Action Cluster: Quick one-click preset buttons (**`Active Only`** / **`All Laps`**, applying immediately with `US-43` scroll-position preservation) alongside the prominent primary CTA button (**`Edit Laps & Map`** / **`Modifica Lap e Mappa`**) that opens the dedicated modal.
   - **Integrated Heuristic Suggestion Banner Preservation**: When eligible per §10.2.2 (unstructured run with `0` `Warm-Up` and `0` `Cool-Down` laps and valid §7.2 detection), renders the compact dismissible Heuristic Warm-Up / Cool-Down Suggestion strip cleanly inside or directly attached to the summary card so 1-click `Create & Exclude Phase Laps` remains effortlessly accessible.

2. **Dedicated Lap, Phase & Map Editor Modal (`LapPhaseMapEditorModal`, unifying & replacing `EditLapsSheet`)**:
   - **Responsive Container Across All Form Factors**:
     - **Desktop (`>= 1024 px`)**: Spacious centered dark-lab modal dialog (`maxWidth: ~1280 px`, `height: ~90%` viewport height, `#0F172A` surface with crisp border) presenting a balanced top-to-bottom / split-workspace layout where the GPS map, 2-lane timeline, and lap list + precision numeric editor are comfortably visible without cramped controls.
     - **Tablet (`768–1023 px`) & Mobile (`< 1024 px`)**: Full-screen responsive dark-lab modal with cleanly stacked sections (collapsible/compact map height on short landscape viewports `812×375`) and `>= 44 px` touch targets, guaranteeing zero RenderFlex overflow across `375×812`, `812×375`, `768×1024`, and `1440×900` in both `EN` and `IT`.
   - **Isolated Local Draft State & Atomic Footer (`Apply Changes` / `Cancel`)**:
     - Opening the modal clones the current `LapFilterState` (`editableLaps`, `selectedPhases`, `lapInclusionOverrides`, `lapSource`) into a local modal draft.
     - Every edit inside the modal (pin drag, split, merge, phase re-tag, phase filter chip toggle, per-lap inclusion switch, quick reset `FIT`/`TCX Laps` or `Auto 1 km`, or precision numeric Duration/Distance adjustment) mutates **only** the local draft—triggering **zero** main-dashboard recalculations while editing.
     - Header displays live draft status (`{Included}/{Total} laps • {AnalyzedKm} / {RawKm} km`) and an amber **`Unsaved Draft`** (`Bozza Non Salvata`) pill whenever the draft diverges from committed state.
     - Sticky Footer provides:
       - **`Cancel`** (`Annulla`): Discards all draft edits immediately with zero dashboard recalculations and preserves main-dashboard scroll position (`US-43`).
       - **`Apply Changes`** (`Applica Modifiche`): Commits the entire draft atomically in **one single `ActivityAnalyzer` recalculation pass**, enforcing §10.8.1's non-empty active selection invariant (`>= 1` included active lap; displays guardrail message and disables Apply if violated).
   - **Header Filter & Reset Controls**:
     - Hosts Present-Only Phase Filter Chips with Sprint 7 §10.3 tri-state semantics (`Warm-Up`, `Active`, `Rest`, `Cool-Down`, `Unstructured`), plus quick draft resets (`FIT Laps` / `TCX Laps`, `Auto 1 km`, `Active Only`, `All Laps`).

3. **Read-Only Full-Run Synchronized GPS Map Pane**:
   - **Draft-Reactive Full-Run Visualization (§13.4.1)**:
     - Renders the entire raw route `[0.0, D_raw_total]` using §11.1.1 cleaned coordinates and §11.1.4 RDP simplification (`ε = 3.0 m` when `> 2,500` vertices).
     - Included draft laps render as `3.5–4.0 px` phase-colored solid polylines over a `6.0–6.5 px` dark `#0B0F19` casing; excluded draft laps render as muted dashed slate (`#64748B`, `~38%` opacity, `[6, 4]`).
     - Displays Start (`A`), Finish (`B`), and compact interior lap boundary markers updating live as boundaries move, plus an optional `+1.0 px` spotlight emphasis on the currently selected lap in the numeric editor.
   - **60 FPS Timeline-to-Map Cursor Beacon (§13.4.2)**:
     - Hovering/scrubbing over the 2-lane timeline OR dragging any boundary pin updates a lightweight `ValueNotifier<double?>` (`hoveredDistanceM`), driving a glowing live GPS beacon at 60 FPS via `O(log M)` linear interpolation with `±15.0 s / ±75.0 m` nearest-valid fallback (hiding cleanly during long GPS tunnels without interrupting timeline readouts).
   - **Map Controls & Privacy**:
     - Compact overlay controls: 3-way basemap switcher (**`Dark Matter`** default / **`OSM`** / **`Topo`**), explicit **`+` / `-` Zoom** buttons, **`Fit All`** camera reset button, scroll-safe map ergonomics (`US-13`), and compact local-processing privacy attribution.
   - **Graceful Indoor / No-GPS Fallback**:
     - When `hasValidGpsTrack == false` (§11.1.2), replaces the map canvas with the clean bilingual `"Indoor / No GPS Track"` fallback card (zero external tile requests, zero Null-Island ocean) while keeping the timeline, pin drag, lap list, and precision numeric editor 100% operational.

4. **Upgraded 2-Lane Interactive Timeline (`LapEditorTrack`) & Live Hover Telemetry Strip**:
   - **Preserved Interactions**: Retains the full 2-lane timeline (Top Lane phase ribbon + draggable interior boundary pins + Bottom/Middle `GAP + HR` sparkline with dimmed/hatched excluded lanes) and all left-click (`onTapUp`) context-menu / mobile touch-sheet actions (Split, Merge, Set Phase, Include/Exclude Lap).
   - **Upgraded Adjacent-Lap Pin-Drag Tooltip (§13.3.1)**:
     - Primary line highlights BOTH adjacent laps' individual Duration AND Distance in km:
       `L2: 04:55 • 1.02 km | L3: 05:05 • 0.98 km`
     - Secondary subtle context line shows cumulative pin position: `@ 2.04 km (09:50)`.
     - Highlights a clamped adjacent lap in Amber (`#F59E0B`) whenever a drag hits the `50.0 m` minimum lap separation floor.
   - **Fixed-Height Live Hover / Scrub Telemetry Strip (§13.3.2)**:
     - Directly beneath the timeline (fixed min-height to guarantee zero vertical layout flicker), displays live interpolated telemetry at `hoveredDistanceM` / dragged pin position: **Lap & Phase** (`L2 (Active)` + `Excluded` tag if excluded), **Raw Distance** (`2.04 km`), **Elapsed Time** (`09:50`), **Altitude** (`128.4 m` or `—`), **5 s Smoothed Pace & GAP** (`4:26 /km • GAP 4:24 /km`), and **HR** (`161 bpm` when available); shows localized hover prompt (`Hover timeline or drag a pin to inspect GPS position`) when idle.

5. **Precision Single-Lap Numeric Editor & Integrated Scrollable Lap List**:
   - **Integrated Scrollable Lap List**:
     - Lists every draft lap `1..N` with: tap-to-select active highlight, `Lap N` label, phase pill with quick phase switcher, individual Duration & Distance (`04:55 • 1.02 km`), raw span (`1.91 – 2.93 km`), thumb-friendly Include/Exclude toggle switch (enforcing §10.8.1), and quick **`Split`** (`Dividi`) / **`Merge ↓`** (`Unisci ↓`) actions.
   - **Precision Numeric Length Controls (Selected Lap)**:
     - Edits the **individual length** (Duration OR Distance in km) of the selected lap—**never** cumulative distance/time from run start—using **strict local boundary shifting** (§13.2):
       - **Lap `1..N-1`**: Moves **only** its end boundary $b_i$ (Lap $i+1$ absorbs the exact inverse delta; all non-adjacent laps stay bit-for-bit invariant).
       - **Last Lap `N`**: Moves **only** its start boundary $b_{N-1}$ (Lap $N-1$ absorbs the exact inverse delta; Laps `1..N-2` stay bit-for-bit invariant).
       - **Minimum Separation Guardrail**: Strictly enforces `minLapDistanceM = 50.0 m` (`0.05 km`) on both affected laps; disables `-` / `+` steppers automatically when at min/max bounds and shows concise helper copy (`Adjusts boundary with next lap (last lap adjusts start boundary)`).
     - **Duration Field & Steppers**: Accepts `MM:SS`, `H:MM:SS`, or non-negative integer seconds (reverts cleanly on malformed input); paired with fine (`±1 s`) and coarse (`±5 s`) stepper buttons using §13.1.2's deterministic stopped-plateau escape rule.
     - **Distance (`km`) Field & Steppers**: Accepts `.` or `,` decimal separator (`1.02` / `1,02`), displays `2` decimals, paired with fine (`±0.01 km`) and coarse (`±0.05 km`) stepper buttons.
     - **Bidirectional Duration ↔ Distance Sync**: Changing Duration immediately recalculates Distance (`km`), boundary $b_k$, adjacent lap length, timeline pin, and map boundary marker—and vice versa.
     - **Single-Lap Degenerate Guard (`N == 1`)**: Disables Duration & Distance inputs and steppers with the clear localized hint (`Split this lap first to adjust individual length`).

---

### 14.2 Sprint 10 Prioritized Backlog Summary (`US-57` – `US-62`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :---: |
| `US-57` | **Inverse Time-to-Distance Lookup (`elapsedSec -> distanceM`), Stopped-Plateau Escape & Local Single-Lap Boundary Shift Domain Engine** | `P0 - Critical` | `READY` |
| `US-58` | **Compact Non-Expandable Dashboard Summary Bar (Visual Phase Strip, Quick Filters, Heuristic Banner & `Edit Laps & Map` CTA)** | `P0 - Critical` | `READY` |
| `US-59` | **Dedicated Lap, Phase & Map Editor Modal Shell with Atomic Local Draft State (`Apply Changes` / `Cancel`) & Unified Responsive Layout** | `P0 - Critical` | `READY` |
| `US-60` | **Read-Only Full-Run Synchronized GPS Map (60 FPS Cursor Beacon, Draft Phase Polylines, Basemap/Zoom Controls & Indoor Fallback)** | `P0 - Critical` | `READY` |
| `US-61` | **Upgraded 2-Lane Timeline (`LapEditorTrack` Adjacent-Lap Duration+Distance Tooltip & Live Hover Telemetry Strip) + Precision Single-Lap Numeric Editor & Integrated Lap List** | `P0 - Critical` | `READY` |
| `US-62` | **Sprint 10 Bilingual Localization (`EN`/`IT`), Tri-Fixture Invariance Verification, Automated 4-Viewport Docker Suite & Visual Evidence (`43`–`48`)** | `P0 - Critical` | `READY` |

---

### 14.3 Detailed User Stories & Acceptance Criteria (`US-57` – `US-62`)

#### `US-57` — Inverse Time-to-Distance Lookup (`elapsedSec -> distanceM`), Stopped-Plateau Escape & Local Single-Lap Boundary Shift Domain Engine
- **As a** runner adjusting an individual lap's exact duration or distance in kilometers,
- **I want** deterministic, pure-Dart bidirectional conversion between elapsed time and raw distance with safe stopped-plateau handling and strict local boundary shifting,
- **So that** editing Lap 2's length only shifts the shared boundary with Lap 3 (or Lap `N`'s start boundary for the final lap) while conserving total activity distance and enforcing the `50 m` minimum lap guardrail.
- **Acceptance Criteria**:
  1. **Canonical Forward & Inverse Lookup (§13.1.1)**: Implements `O(log M)` `interpolateDistanceAtElapsedSec(targetElapsedSec)` alongside `interpolateElapsedSecAtDistance(targetDistM)` over `fullCleaned`, guaranteeing monotonic, finite output across `[0.0, T_raw_total]` with exact boundary clamping and zero `NaN`/`Infinity`.
  2. **Deterministic Stopped-Plateau Escape (§13.1.2)**: Returns constant $d_{\text{stop}}$ for direct numeric time entry inside a flat stopped plateau, and implements rightward/leftward plateau escape for signed duration stepper increments (`±1s`, `±5s`) so steppers never freeze at traffic-light stops.
  3. **Local Boundary Shift Engine (§13.2.1–13.2.2)**:
     - For `1 <= i < N` (`N >= 2`), editing Lap `i`'s Duration or Distance (`km`) moves **only** end boundary $b_i$ clamped to `[b_{i-1} + 50.0, b_{i+1} - 50.0]`; Lap `i+1` absorbs the exact inverse delta; all non-adjacent laps remain bit-for-bit invariant.
     - For Last Lap `N` (`N >= 2`), editing Lap `N`'s Duration or Distance (`km`) moves **only** start boundary $b_{N-1}$ clamped to `[b_{N-2} + 50.0, b_N - 50.0]`; Lap `N-1` absorbs the exact inverse delta; Laps `1..N-2` remain bit-for-bit invariant.
     - For `N == 1`, returns an immutable no-op guardrail state (`canEditLength == false`).
     - Strictly conserves $\sum_{k=1}^N D_k \equiv D_{\text{raw,total}}$ (`±0.01 m`) and lap count $N$.
  4. **Zero Sprint 1–9 Regression**: Pure-Dart (`0` Flutter imports in `lib/domain/`) with zero modifications to any Sprint 1–9 biomechanical, physiological, threshold, or scoring equation (`84/100`, `71/100`, `83/100` bit-for-bit invariant).

#### `US-58` — Compact Non-Expandable Dashboard Summary Bar (Visual Phase Strip, Quick Filters, Heuristic Banner & `Edit Laps & Map` CTA)
- **As a** runner inspecting my dashboard on desktop or smartphone,
- **I want** the bulky inline lap editor replaced by a sleek, non-expandable summary bar showing my active lap selection, visual phase strip, quick `Active Only` / `All Laps` buttons, and a clear `Edit Laps & Map` button,
- **So that** Tier 1 health scores, KPIs, and Virtual Coach sit immediately visible near the top of the screen while deep lap editing is one click away.
- **Acceptance Criteria**:
  1. **Inline Editor Replacement**: Replaces the expandable inline `ActivityPhaseFilterPanel` on `DashboardScreen` with the non-expandable `ActivityLapSummaryBar`.
  2. **Complete At-a-Glance Summary**: Displays source badge (`FIT Laps` / `TCX Laps` / `Auto 1 km` / `Custom Laps`), included/total lap count, analyzed distance & percentage (`6.38 / 12.10 km • 53%`), analyzed duration (`28:18`), and a proportional compact visual phase strip colored by §10.1.1 with excluded laps dimmed/hatched.
  3. **Quick Presets & Primary Modal CTA**: Provides 1-click `Active Only` / `All Laps` preset buttons (respecting workout structure and `US-43` scroll-position preservation) and a prominent primary **`Edit Laps & Map`** (`Modifica Lap e Mappa`) button opening the dedicated modal.
  4. **Heuristic Suggestion Integration**: Preserves the non-intrusive Heuristic Warm-Up / Cool-Down Suggestion banner (§10.2.2) cleanly when eligible (e.g., `24915433799.zip`) without expanding the bar into an inline timeline editor.
  5. **Responsive Zero-Overflow Layout**: Renders cleanly with zero RenderFlex overflow across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` and `IT`.

#### `US-59` — Dedicated Lap, Phase & Map Editor Modal Shell with Atomic Local Draft State (`Apply Changes` / `Cancel`) & Unified Responsive Layout
- **As a** runner customizing multiple lap boundaries, phases, splits, and exclusions during a session,
- **I want** a dedicated modal editor that isolates all my changes in a local draft until I explicitly click `Apply Changes` (or discard via `Cancel`),
- **So that** I can refine my workout smoothly at 60 FPS without waiting for heavy dashboard recalculations on every intermediate adjustment.
- **Acceptance Criteria**:
  1. **Unified Modal Replacing `EditLapsSheet`**: Opens on Desktop (`>= 1024 px`) as a spacious centered dark-lab modal dialog and on Tablet/Mobile (`< 1024 px`) as a full-screen responsive dark-lab modal, retiring the legacy `EditLapsSheet`.
  2. **Isolated Local Draft State**: Clones committed `LapFilterState` on open; all mutations inside the modal (pin drag, split, merge, phase change, phase chip toggle, per-lap override, numeric edit, `FIT`/`TCX Laps`, `Auto 1 km`, `Active Only`, `All Laps`) update only local draft state with **zero** main-dashboard `ActivityAnalyzer` recalculations while open, displaying an `Unsaved Draft` (`Bozza Non Salvata`) indicator when dirty.
  3. **Explicit Atomic `Apply Changes` & `Cancel`**:
     - **`Cancel`** (`Annulla`) / `Esc` / Close (`×`) discards draft changes cleanly with zero dashboard recalculations and unchanged `analysisRevision` / `ScrollPosition`.
     - **`Apply Changes`** (`Applica Modifiche`) commits the draft in **one single atomic recalculation pass**, updating `ActivityLapSummaryBar`, `ActivityBanner`, Tiers 1–4, and preserving `US-43` scroll position while enforcing §10.8.1 (`>= 1` included active lap).
  4. **Present-Only Phase Chips & Quick Resets**: Exposes §10.3 tri-state phase filter chips and quick resets (`FIT`/`TCX Laps`, `Auto 1 km`, `Active Only`, `All Laps`) operating on the local draft.

#### `US-60` — Read-Only Full-Run Synchronized GPS Map (60 FPS Cursor Beacon, Draft Phase Polylines, Basemap/Zoom Controls & Indoor Fallback)
- **As a** runner adjusting lap boundaries on a road or track run,
- **I want** a full-run read-only GPS map inside the editor modal that updates lap colors/boundaries live with my draft and moves a glowing position beacon smoothly at 60 FPS as I hover the timeline or drag a pin,
- **So that** I can visually align every lap cut with exact intersections, hill crests, or track corners.
- **Acceptance Criteria**:
  1. **Draft-Reactive Full-Run Polylines & Markers (§13.4.1)**: Renders full `[0.0, D_raw_total]` cleaned GPS track with phase-colored solid polylines for included draft laps, dashed muted slate (`#64748B`, `~38%` opacity) for excluded draft laps, optional `+1.0 px` spotlight on the currently selected lap, Start (`A`) / Finish (`B`) badges, and live interior lap boundary markers.
  2. **60 FPS Synchronized Cursor Beacon (§13.4.2)**: Driven via `ValueNotifier<double?>` (`hoveredDistanceM`) on timeline hover/scrub AND boundary pin drag, resolving coordinates in `O(log M)` with `±15.0 s / ±75.0 m` nearest-valid fallback without rebuilding polylines or the modal tree.
  3. **Basemap, Camera & Scroll-Safe Controls**: Provides 3-way basemap toggle (`Dark Matter` default / `OSM` / `Topo`), **`+` / `-` Zoom** buttons, **`Fit All`** camera reset, scroll-safe ergonomics (`US-13`), and compact local-processing privacy note.
  4. **Graceful Indoor / No-GPS Fallback**: When `hasValidGpsTrack == false` (§11.1.2), displays the bilingual `"Indoor / No GPS Track"` fallback pane (zero tile requests, zero Null-Island ocean) while keeping timeline and numeric editing 100% functional.

#### `US-61` — Upgraded 2-Lane Timeline (`LapEditorTrack` Adjacent-Lap Duration+Distance Tooltip & Live Hover Telemetry Strip) + Precision Single-Lap Numeric Editor & Integrated Lap List
- **As a** runner fine-tuning exact lap splits by both visual dragging and keyboard/stepper precision,
- **I want** pin-drag tooltips showing both adjacent laps' individual duration and distance, a live hover telemetry readout, and an integrated lap list with numeric Duration & Distance (`km`) inputs and steppers,
- **So that** I can dial in exact splits (e.g., `1.00 km` or `05:00`) effortlessly on desktop or mobile.
- **Acceptance Criteria**:
  1. **Upgraded Pin-Drag Tooltip (§13.3.1)**: Displays both adjacent laps' individual Duration AND Distance in km on the primary line (`L2: 04:55 • 1.02 km | L3: 05:05 • 0.98 km`), subtle cumulative context (`@ 2.04 km (09:50)`), and Amber (`#F59E0B`) highlight when clamped at the `50.0 m` floor; clamped cleanly within track bounds.
  2. **Zero-Flicker Live Hover / Scrub Telemetry Strip (§13.3.2)**: Displays `L{k} ({Phase})` (+ `Excluded` if excluded), raw distance (`km`), elapsed time (`MM:SS`/`H:MM:SS`), altitude (`m`), 5 s smoothed `Pace & GAP`, and `HR` (`bpm` when available), with locked min-height so idle ↔ active transitions never shift layout.
  3. **Preserved Timeline Interactions**: Preserves horizontal pin dragging and left-click (`onTapUp`) / mobile touch-sheet menu actions (Split, Merge, Phase Re-Tag, Include/Exclude Lap) operating on the modal's local draft.
  4. **Integrated Scrollable Lap List & Precision Single-Lap Numeric Editor (§13.2.3)**:
     - Scrollable lap list lets the user select any lap, toggle inclusion (enforcing §10.8.1), change phase, Split, or Merge ↓.
     - Precision editor displays the selected lap's **individual Duration** (`MM:SS` / `H:MM:SS` / seconds input + `±1s` & `±5s` steppers) and **individual Distance in km** (`.` or `,` decimal input + `±0.01` & `±0.05 km` steppers) with instant bidirectional sync, local boundary shifting (`Lap 1..N-1` end boundary; `Lap N` start boundary), automatic stepper disabling at legal bounds, malformed-input revert, and disabled single-lap guard (`N == 1`).

#### `US-62` — Sprint 10 Bilingual Localization (`EN`/`IT`), Tri-Fixture Invariance Verification, Automated 4-Viewport Docker Suite & Visual Evidence (`43`–`48`)
- **As a** sports scientist (`domain-expert`) and runner (`user`) validating Sprint 10,
- **I want** 100% `EN`/`IT` localization, verified Sprint 1–9 tri-fixture invariance, automated Docker unit/widget tests across all 4 viewports, and 6 Golden PNG screenshots proving every summary-bar, modal-map, pin-drag, numeric-editor, indoor-fallback, and mobile scenario,
- **So that** surgical lap editing precision and responsive quality are verified before release.
- **Acceptance Criteria**:
  1. **100% Bilingual Localization (`EN` / `IT`)**: Implements all §13.4.4 (`domain-guidelines.md`) and §14.4 (`prd.md`) keys across the summary bar, modal header/footer, map controls, indoor fallback, hover telemetry strip, pin-drag tooltip, precision numeric editor, and integrated lap list.
  2. **Automated Docker Test Suite (`0` `dart analyze` warnings, 100% passing)**:
     - **Pure-Dart Unit & Counter-Tests**: `interpolateDistanceAtElapsedSec` monotonicity & clamping, stopped-plateau direct entry & rightward/leftward stepper escape, Case A (`1..N-1` end shift) & Case B (`N` start shift) conservation & non-adjacent lap invariance, `50.0 m` min-distance clamping, `N == 1` single-lap guard, duration/distance input parsing (`.` & `,`, `MM:SS`, `H:MM:SS`, malformed revert), and `O(log M)` beacon + `±15 s / ±75 m` fallback.
     - **Widget & 4-Viewport Regression Tests**: Zero RenderFlex overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` and `IT`; verifies Compact Summary Bar replaces inline editor, `Cancel` produces `0` dashboard recalculations, `Apply Changes` commits atomically in `1` recalculation, scroll position (`US-43`) stays preserved, precision numeric edits & steppers sync bidirectionally, pin-drag tooltip shows adjacent Duration + Distance, and indoor fixture renders `"Indoor / No GPS Track"`.
  3. **Tri-Fixture Diagnostic Invariance (`diagnostic-report.md` & `diagnostic-report.json`)**: Confirms exact Sprint 1–9 bit-for-bit invariance across `24915433799.zip` (`84/100`), `25271317917.zip` (`71/100`), and `25136401457.zip` (`Partial Telemetry 2/4 Pillars`, `83/100`), plus Sprint 10 local-boundary-shift & stopped-plateau verification section.
  4. **Sprint 10 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/43`–`48`)**:
     - `43-sprint10-compact-dashboard-summary-bar.png` (`1440×900` — Main dashboard on `25271317917.zip` showing the sleek non-expandable Compact Summary Bar with visual phase strip, `Active Only`/`All Laps` presets, `Edit Laps & Map` CTA, and Tier 1 immediately prominent).
     - `44-sprint10-desktop-modal-map-timeline-and-numeric.png` (`1440×900` — Dedicated `Lap, Phase & Map Editor` modal open on `25271317917.zip` showing phase-colored full-run GPS map with live cursor beacon, 2-lane timeline + hover telemetry strip, integrated lap list, selected `Lap 2` precision Duration/Distance numeric editor + steppers, `Unsaved Draft` badge, and `Cancel`/`Apply Changes` footer).
     - `45-sprint10-pin-drag-tooltip-and-local-shift.png` (`1440×900` — Active pin drag & local boundary shift on `24915433799.zip` showing adjacent-lap tooltip `L2: MM:SS • X.XX km | L3: MM:SS • X.XX km` + cumulative context + synchronized map beacon and updated boundary marker).
     - `46-sprint10-indoor-no-gps-modal-fallback.png` (`1440×900` — Modal opened on a GPS-less indoor activity displaying clean `"Indoor / No GPS Track"` fallback pane alongside fully operational 2-lane timeline, lap list, and numeric length editor).
     - `47-sprint10-italian-modal-and-summary-bar.png` (`1440×900` — Full Italian `IT` localization of `Modifica Lap e Mappa`, `Editor Lap, Fasi e Mappa`, `Durata`, `Distanza (km)`, `Bozza Non Salvata`, `Annulla`, `Applica Modifiche`, and live telemetry strip).
     - `48-sprint10-mobile-portrait-summary-and-modal.png` (`390×844` — Smartphone Portrait verifying zero-overflow Compact Summary Bar and full-screen responsive `Lap, Phase & Map Editor` modal with stacked map, timeline, lap list, precision steppers, and sticky footer).

### 14.4 Sprint 10 Bilingual Copy Keys (`en` / `it`)

Implements 100% of the canonical localization keys defined in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §13.4.4 (`lap_summary_edit_cta` through `lap_modal_unsaved_badge`), plus the following UI chrome, telemetry strip, and precision stepper keys:

| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `lapSummaryIncludedCount` | `{Included} / {Total} laps` | `{Included} / {Total} lap` |
| `lapModalDraftSummary` | `Draft: {Included}/{Total} laps • {AnalyzedKm} / {RawKm} km` | `Bozza: {Included}/{Total} lap • {AnalyzedKm} / {RawKm} km` |
| `lapModalListTitle` | `Laps ({Count})` | `Lap ({Count})` |
| `lapModalPrecisionEditorTitle` | `Precision Length — Lap {LapIndex}` | `Lunghezza di Precisione — Lap {LapIndex}` |
| `lapModalSelectLapPrompt` | `Select a lap from the list to edit exact duration or distance` | `Seleziona un lap dalla lista per modificare durata o distanza` |
| `lapModalFitAllBtn` | `Fit All` | `Centra Tutto` |
| `lapModalResetSectionLabel` | `Reset` | `Ripristina` |
| `lapModalApplyGuardrail` | `Keep at least 1 active lap included to apply changes` | `Mantieni almeno 1 lap attivo incluso per applicare le modifiche` |
| `lapModalAltitudeLabel` | `Alt` | `Alt` |
| `lapModalElapsedLabel` | `Time` | `Tempo` |
| `lapModalPinContextPrefix` | `@ {Km} km ({Elapsed})` | `@ {Km} km ({Elapsed})` |

---

### 14.5 Sprint 10 `v1.9.1` UX Refinement — Full-Width Map + Timeline Modal & Unified Centered Bottom Sheet (`2026-12-11`)

Following post-demo client feedback (`docs/01-product/feedback-log.md`, 2026-12-11), `LapPhaseMapEditorModal` is streamlined for long-run ergonomics (30+ laps):

1. **Clean Full-Width Modal Canvas**: Removes the persistent `Laps (N)` sidebar/list from `LapPhaseMapEditorModal`, giving **100% horizontal width** to both the **Read-Only Synchronized GPS Map** and the **2-Lane Interactive Timeline (`LapEditorTrack`) + Live Hover Telemetry Strip** across Desktop, Tablet, and Mobile.
2. **Unified Centered Bottom Sheet (`LapActionBottomSheet`)**: Replaces both the legacy desktop popup menu (`showMenu`) and separate mobile touch sheet with a single unified dark-lab centered bottom sheet (`maxWidth: 620 px` on desktop, full-width on mobile, `useRootNavigator: false`) triggered by left-click / tap on either lane of `LapEditorTrack`. Because the sheet rises from the bottom, the GPS map in the upper half of the modal remains visible for real-time visual feedback while clicking steppers.
3. **Immediate Draft Updates Inside Sheet (`Close` Only)**: All controls inside `LapActionBottomSheet` mutate `LapEditorDraftController` immediately (updating the timeline, boundary markers, and map beacon live) with a single **`Close`** (`Chiudi`) button; atomic **`Cancel`** / **`Apply Changes`** remains in the main modal footer.
4. **Context-Sensitive Sheet Modes**:
   - **Lap Tap (`Lap N`)**: Include/Exclude switch, 5-Phase pill selector, Precision Length (`Duration` `±1s`/`±5s` + `Distance (km)` `±0.01`/`±0.05` with local boundary shift & `N == 1` guard), **Split** at exact clicked position (`Split at X.XX km • MM:SS`, falling back to midpoint if within `50 m` of an edge), and **Merge with next lap** (when `lapIndex < N`).
   - **Boundary Separator Tap (`Lap k ↔ Lap k+1`)**: **Remove separator / Merge `Lap k` + `Lap k+1`**, Precision Boundary adjustment showing live lengths of both `Lap k` and `Lap k+1`, and quick Include/Exclude + Phase controls for both adjacent laps.

---

### 14.6 Sprint 10 `v1.9.2` Enhancements — Map Auto-Zoom Focus, Merge Previous Lap & Zoomable/Pannable Timeline (`2026-12-11`)

1. **Map Auto-Zoom on Timeline Selection**:
   - Clicking/tapping a **Lap (`Lap N`)** on `LapEditorTrack` automatically animates the GPS map camera to fit `Lap N`'s GPS bounds (`computeBoundsForLaps({lapIndex})`).
   - Clicking/tapping a **Boundary Separator (`Lap k / Lap k+1`)** automatically animates the GPS map camera to fit the combined GPS bounds of both adjacent laps (`computeBoundsForLaps({k, k + 1})`).
   - Closing `LapActionBottomSheet` preserves the zoomed map camera; users can tap **`Fit All`** (`Centra Tutto`) anytime to reset to the full-run bounds.
2. **Symmetric Merge Controls in Lap Bottom Sheet**:
   - Mode A (`Lap N`) provides **`Merge with Lap {N-1}`** (`Unisci con Lap {N-1}`, when `lapIndex > 1`) alongside **`Merge with Lap {N+1}`** (`Unisci con Lap {N+1}`, when `lapIndex < totalLaps`) and **Split**.
3. **Zoomable & Pannable 2-Lane Timeline (`1.0×` – `10.0×`)**:
   - Supports cursor-anchored **mouse-wheel zoom**, **2-finger pinch-to-zoom**, and explicit compact **`-` / `1.0×` / `+`** zoom buttons (clicking the zoom readout resets to `1.0×`).
   - When `zoom > 1.0×`: dragging on a boundary pin still moves that boundary pin; dragging anywhere else on the top or middle lane pans the visible distance window `[viewStartM, viewEndM]` smoothly; a slim horizontal viewport indicator bar shows the active window position along `[0.0, D_raw_total]`.

---

### 14.7 Sprint 10 `v1.9.3` Simplification — Single Lap Bottom Sheet (Marker Click Focuses Map Only) (`2026-12-11`)

- **Boundary Marker Click**: Tapping a boundary marker (`Lap k / Lap k+1`) zooms and centers the GPS map on the 2 adjacent laps (`{k, k + 1}`) and places the live cursor beacon on the boundary **without** opening a bottom sheet (all merge/precision/phase controls live symmetrically inside the adjacent laps' bottom sheet: `Merge with Lap {N-1}` • `Split` • `Merge with Lap {N+1}`).
- **Lap Click**: Tapping a lap zooms and centers the GPS map on that lap and opens the single unified `LapActionBottomSheet`.
- **Zero-Flicker Timeline Scrollbar & Smooth Wheel Zoom**: The `4 px` timeline viewport indicator slot is permanently reserved (zero layout flicker between `1.0×` and `> 1.0×`), and mouse-wheel zoom uses smooth delta-proportional exponential scaling (`exp(-clampedDy * 0.0012)`).

---

## 15. Sprint 11 (RunAnalyzer v1.10): Elevation-First Lap Editor Timeline, Sticky Tier 4 Header, Unified Scroll-Safe Chart Zoom & Separated Pace/GAP Lap Inspector Overlays

Sprint 11 (`v1.10`) elevates daily analytical ergonomics across the Lap Editor, Tier 2/Tier 3 diagnostic charts, Tier 4 split heatmap table, and Lap Detail Inspector while enforcing **strict Sprint 1–10 mathematical and scoring invariance** (`domain-guidelines.md` §14).

---

### 15.1 Sprint 11 Prioritized Backlog Summary (`US-63` – `US-66`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :--- |
| `US-63` | **Elevation-First `LapEditorTrack` Timeline (Independent `Elevation`/`Pace`/`HR` Toggles, `12.0 m` Span Floor, Live Grade/Altitude Strip & Indoor Fallback)** | `P0 - Critical` | `READY` |
| `US-64` | **Sticky 18-Column Header in TIER 4 `SplitsHeatmapTable` (Frozen `SPLIT`, Horizontally Synced Columns 2–18 & Non-Blocking Scientific Tooltips)** | `P0 - Critical` | `READY` |
| `US-65` | **Unified Scroll-Safe Chart Zoom & Pan (`1.0×`–`10.0×`) Across TIER 2 Chart 1, TIER 3 Charts 2–5 & `LapEditorTrack` (`Ctrl`/`Cmd` + Wheel, Pinch, Clamped Pan & Compact Controls)** | `P0 - Critical` | `READY` |
| `US-66` | **Separated `Pace` & `GAP` Independent Overlays in Lap Detail Inspector (`LapElevationOverlayChart`) + Sprint 11 Bilingual Parity, Tri-Fixture Invariance, 4-Viewport Docker Suite & Visual Evidence (`49`–`54`)** | `P0 - Critical` | `READY` |

---

### 15.2 Detailed User Stories & Acceptance Criteria (`US-63` – `US-66`)

#### `US-63` — Elevation-First `LapEditorTrack` Timeline (Independent `Elevation`/`Pace`/`HR` Toggles, `12.0 m` Span Floor, Live Grade/Altitude Strip & Indoor Fallback)
- **As a** runner locating exact lap boundaries on hilly or undulating routes inside `LapPhaseMapEditorModal`,
- **I want** the lower telemetry lane of `LapEditorTrack` to display **Terrain Elevation** by default with independent `Elevation`, `Pace`, and `HR` toggles and a live altitude/grade hover strip,
- **So that** I can visually align lap cuts with hills, crests, and descents immediately without pace/HR clutter, while still toggling Pace or HR on demand or falling back gracefully on indoor treadmill runs.
- **Acceptance Criteria**:
  1. **Three Independent Telemetry Toggles (§14.1.1)**: Compact toggle chips in `LapEditorTrack`'s header control **`Elevation`** (`Altimetria`, default **ON**), **`Pace`** (`Passo`, default **OFF**), and **`HR`** (`FC`, default **OFF**), supporting any combination of `0`, `1`, `2`, or `3` active traces simultaneously.
  2. **Elevation Styling & Global `12.0 m` Span Floor (§14.1.1–14.1.2)**:
     - Renders `fullCleaned` `altitudeM` as a filled slate area (`#64748B`, `~26%` opacity) with a `1.5 px` `#94A3B8` ridge stroke using global full-run framing $\Delta z_{\text{plot}} = \max(12.0\text{ m}, 1.30 \cdot \Delta z_{\text{raw}})$ so flat track runs (`25271317917.zip`) stay visually flat and horizontal zooming preserves true relative relief.
     - When toggled ON, `Pace` renders as solid `1.6 px` `#0EA5E9` (5 s smoothed active speed $v \ge 1.80\text{ m/s}$, inverted Y-axis, min span $\ge 30\text{ s/km}$, breaks across stops) and `HR` renders as solid `1.5 px` `#EF4444` (3 s smoothed `bpm`, standard Y-axis, min span $\ge 10\text{ bpm}$), both using zoom-invariant global Y-ranges.
  3. **Graceful Indoor / Missing-Sensor Fallback (§14.1.3)**:
     - When `hasValidElevationStream == false` (`< 2` finite `altitudeM` samples), `Elevation` is OFF and disabled with tooltip `"No Elevation Data (Indoor / Treadmill)"` / `"Nessun Dato Altimetrico (Indoor / Tapis Roulant)"`, and the track auto-enables `Pace` (if `hasValidPaceStream`) or `HR` (if `hasValidHrStream`). Missing `Pace` or `HR` streams disable their respective chips with explicit tooltips.
  4. **Upgraded Live Hover / Scrub Telemetry Strip (§14.1.4)**: Displays `L{k} ({PhaseLabel})` (+ `Excluded` if excluded), `{d_raw_km} km`, `{MM:SS}`/`{H:MM:SS}`, **`{z_m} m`** (`1` decimal), **`{+g.g%}`** (Stage 3 smoothed grade), `Pace {mm:ss}/km`, and `{hr} bpm` (with `—` when unavailable) in a fixed-height zero-flicker strip.
  5. **Responsive & Bilingual**: Zero RenderFlex overflow across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` and `IT`.

#### `US-64` — Sticky 18-Column Header in TIER 4 `SplitsHeatmapTable` (Frozen `SPLIT`, Horizontally Synced Columns 2–18 & Non-Blocking Scientific Tooltips)
- **As a** runner inspecting 25–42+ splits in the Tier 4 18-column biomechanical heatmap table,
- **I want** the entire 18-column table header (both the frozen `SPLIT` column and horizontally scrollable columns 2–18) to stay pinned while scrolling vertically down the table,
- **So that** I never lose track of which metric column (`GCT`, `FLIGHT`, `VR`, `k_leg`, `ORI`, etc.) I am reading on long runs.
- **Acceptance Criteria**:
  1. **Sticky 18-Column Header (§14.2)**: During vertical scrolling through `SplitsHeatmapTable`, the full 18-column header row remains pinned at the top of the table viewport with a subtle bottom elevation border/shadow separating header from body rows.
  2. **Frozen Left Column & Zero-Drift Horizontal Sync (§14.2)**: The `SPLIT` column header remains frozen on the left while columns 2–18 scroll horizontally in exact lock-step (zero sub-pixel drift) with all body rows and the summary row.
  3. **Non-Blocking Scientific Header Tooltips (`US-13`, `US-16`, §14.2)**: All 18 `ⓘ` column header tooltips (showing dynamic 3-zone thresholds calibrated to `RunnerProfile` and `SessionRunType`) render above the sticky header with zero z-index clipping and remain pointer-transparent (`IgnorePointer`) so hovering across sticky headers never traps vertical or horizontal wheel scrolling.
  4. **Responsive & Bilingual**: Zero RenderFlex overflow and clean scroll ergonomics across Desktop (`1440×900`), Tablet (`768×1024`), and Mobile (`375×812`, `812×375`) in `EN` and `IT`.

#### `US-65` — Unified Scroll-Safe Chart Zoom & Pan (`1.0×`–`10.0×`) Across TIER 2 Chart 1, TIER 3 Charts 2–5 & `LapEditorTrack` (`Ctrl`/`Cmd` + Wheel, Pinch, Clamped Pan & Compact Controls)
- **As a** runner analyzing dense time-series, scatter clusters, and 30+ lap progressions on desktop or touch devices,
- **I want** one consistent, scroll-safe zoom and pan experience across Tier 2 Chart 1, Tier 3 Charts 2–5, and `LapEditorTrack`,
- **So that** I can inspect fine biomechanical details up to `10.0×` without ever getting trapped during normal vertical page scrolling.
- **Acceptance Criteria**:
  1. **Unified Controls & Gesture Contract (§14.3.1)**:
     - Every zoom-enabled chart displays a compact **`-` / `1.0×` / `+` / `Reset`** control strip (`-` and `Reset` disabled/muted at `1.0×`; `+` disabled at `10.0×`; tooltip displays `"Ctrl/⌘ + Scroll to zoom • Drag to pan"` / `"Ctrl/⌘ + Rotella per zoom • Trascina per spostare"`).
     - **Mandatory `Ctrl`/`Cmd` + Mouse-Wheel (`US-13`)**: Mouse-wheel zooming triggers **only** when `Control` or `Meta` (`Cmd ⌘`) is held, using cursor-anchored focal math (`1.0×`–`10.0×`). Unmodified mouse-wheel scroll NEVER blocks or hijacks dashboard/modal vertical scrolling — **including inside `LapEditorTrack`** (updating `v1.9.2`/`v1.9.3`'s unmodified wheel zoom to require `Ctrl`/`Cmd` for 100% consistency).
     - **Touch Pinch & Clamped Drag-to-Pan**: Supports 2-finger pinch-to-zoom (`1.0×`–`10.0×`) and clamped drag-to-pan strictly when `zoom > 1.0×` (zero empty-space overscroll; never hijacks vertical scroll at `1.0×`; on `LapEditorTrack`, boundary pin drag always takes precedence over background pan).
  2. **Chart-by-Chart Scientific Invariants (§14.3.2)**:
     - **TIER 2 Chart 1 (`SynchronizedExplorerChart`)**: 1D X-axis zoom + H-pan with global Y-axis framing; crosshair, live readout, excluded-lap gaps, and elevation backdrop stay synchronized and clipped.
     - **TIER 3 Chart 2 (`StiffnessScatterChart`)**: Uniform 2D X+Y zoom ($z_x = z_y = z$) + 2D pan preserving correlation aspect ratio, dynamic visible X & Y tick labels, and clean clipping of points, $T_1$/$T_3$ centroids, and the $T_1 \rightarrow T_3$ drift vector.
     - **TIER 3 Chart 3 (`GaitDutyRibbonChart`) & Chart 4 (`GctAsymmetryChart`)**: 1D X-axis split/lap zoom + H-pan with global Y-axis framing, preserving adaptive lap labels, discontinuity seams (`⋮`), ORI markers, `50.0%` symmetry line, and hover tooltips.
     - **TIER 3 Chart 5 (`AerobicDecouplingChart`)**: 1D post-warmup time X-axis zoom + H-pan with global Y-axis framing; session-level **H1/H2 midpoint boundary**, **H1 & H2 mean dashed lines**, and **OLS regression line** remain mathematically exact (never recomputed on zoomed subset) and clipped cleanly.
     - **`LapEditorTrack`**: 1D raw-distance X-axis zoom + H-pan with global Y-axis framing and `Ctrl`/`Cmd` + wheel consistency.
  3. **Explicit Exclusions (§14.3.2)**: **TIER 3 Chart 6** (`PaceBucketProfileChart`) and **TIER 3 Chart 7A** (`FatigueDriftRadarChart`) MUST NOT display zoom controls or intercept zoom gestures.
  4. **Responsive & Bilingual**: Zero RenderFlex overflow across all 4 viewports in `EN` and `IT`.

#### `US-66` — Separated `Pace` & `GAP` Independent Overlays in Lap Detail Inspector (`LapElevationOverlayChart`) + Sprint 11 Bilingual Parity, Tri-Fixture Invariance, 4-Viewport Docker Suite & Visual Evidence (`49`–`54`)
- **As a** runner inspecting an individual lap's elevation profile alongside pacing and effort metrics — and as a sports scientist validating Sprint 11 before release,
- **I want** independent `Pace` and `GAP` overlay chips in the Lap Detail Inspector (sharing a unified inverted Right Y-Axis when both are active) plus complete bilingual parity, tri-fixture invariance verification, automated 4-viewport Docker tests, and Golden visual evidence (`49`–`54`),
- **So that** I can pair `GAP + HR` or `Pace + Power` cleanly without losing physical scale fidelity when viewing `Pace + GAP` together, and every Sprint 11 feature is scientifically and visually verified.
- **Acceptance Criteria**:
  1. **Independent `Pace` & `GAP` Chips (§14.4.1)**: Replaces composite `paceGap` with two independent chips: **`Pace`** (`Passo`, solid `2.0 px` `#0EA5E9`) and **`GAP`** (`GAP`, dashed `[5, 3]` `2.0 px` `#38BDF8`, or solid `#22D3EE` when sole active overlay), bringing the selectable overlay chip set to `9`.
  2. **Max-2 FIFO & Mandatory Unified Inverted Right Y-Axis (§14.4.2)**:
     - Retains hard cap = `2` simultaneous overlays with FIFO replacement on 3rd chip tap.
     - When `{pace, gap}` are both active, both MUST plot against a **single unified inverted `min/km` Right Y-Axis** spanning $[\min(p_{\text{pace}}, p_{\text{gap}}),\; \max(p_{\text{pace}}, p_{\text{gap}})]$ with min span $\ge 30\text{ s/km}$ (strictly forbidding independent auto-scaling that distorts climb/descent GAP-vs-Pace separation).
     - When one of `{pace, gap}` is paired with another metric (e.g., `GAP + HR`, `Pace + Power`, `GAP + Grade`), Overlay #1 owns the Right Y-Axis and Overlay #2 uses its independent auto-scaled range with `[min–max unit]` in its legend pill.
  3. **Default Open State & Indoor Fallback (§14.4.2)**:
     - Outdoor / elevation-available lap opens with **`[pace, gap]`** active by default.
     - Indoor / no-elevation lap opens with **`[pace]`** only, disabling `GAP` (tooltip `"Requires Elevation Data"` / `"Richiede Dati Altimetrici"`) and `Grade`.
  4. **100% Bilingual Localization (`EN` / `IT`)**: Implements every canonical key in `domain-guidelines.md` §14.5.2.
  5. **Automated Docker Test Suite (`0` `dart analyze` warnings, 100% passing)** & **Tri-Fixture Invariance (`diagnostic-report.{json,md}`)**:
     - Verifies exact Sprint 1–10 bit-for-bit invariance across `24915433799.zip` (`84/100`), `25271317917.zip` (`71/100`), and `25136401457.zip` (`83/100`, `2/4 Pillars`).
     - Pure-Dart unit/counter-tests for zoom viewport focal clamping (`1.0×`–`10.0×`), global `12.0 m` elevation span floor, indoor fallback toggle state, unified `Pace + GAP` axis union bounds, and FIFO overlay replacement.
     - Widget & 4-viewport regression tests (`375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`) verifying zero overflows, `Ctrl`/`Cmd`-only wheel zoom (unmodified wheel passes through), sticky Tier 4 header sync + non-blocking tooltips, and Charts 6 & 7A exclusion.
  6. **Sprint 11 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/49`–`54`)**:
     - `49-sprint11-lap-editor-elevation-first-and-toggles.png` (`1440×900` — `LapPhaseMapEditorModal` on `24915433799.zip` showing Elevation ON by default, Pace & HR OFF, live altitude/grade hover strip, and unified zoom bar).
     - `50-sprint11-tier4-sticky-header-scrolled.png` (`1440×900` — TIER 4 `SplitsHeatmapTable` on `24915433799.zip` scrolled down to mid/late splits showing pinned frozen `SPLIT` + synced 18-column sticky header and non-blocking header tooltip).
     - `51-sprint11-tier2-and-tier3-zoomed-charts.png` (`1440×900` — Zoomed TIER 2 Chart 1 (`3.0×`) and TIER 3 Charts 2 [2D zoomed with dynamic ticks & $T_1 \rightarrow T_3$ vector] & 5 [1D zoomed with exact H1/H2 & OLS lines] showing compact `-` / `3.0×` / `+` / `Reset` controls).
     - `52-sprint11-lap-inspector-separated-pace-gap.png` (`1440×900` — Lap Detail Inspector on a hilly lap of `24915433799.zip` showing separated `Pace` & `GAP` chips, unified inverted Right Y-Axis with GAP plotting strictly above Pace on climbs, and independent `GAP + HR` pairing verification).
     - `53-sprint11-italian-sprint11-controls.png` (`1440×900` — Full Italian (`IT`) localization across `Altimetria`/`Passo`/`FC` toggles, `Ctrl/⌘ + Rotella per zoom`, `Ripristina Zoom (1.0×)`, and `Passo`/`GAP` Lap Inspector chips).
     - `54-sprint11-mobile-portrait-zoom-and-sticky.png` (`390×844` — Smartphone Portrait verifying zero-overflow compact zoom controls, sticky Tier 4 header, Elevation-first `LapEditorTrack` toggles, and separated `Pace`/`GAP` Lap Inspector chips).

---

### 15.3 Sprint 11 Bilingual Copy Keys (`en` / `it`)

Implements 100% of the canonical localization keys defined in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §14.5.2 (`lap_track_toggle_elevation` through `lap_inspector_unified_pace_axis_hint`), plus:

| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `lap_track_no_pace_tooltip` | `No Pace Data` | `Nessun Dato Passo` |
| `lap_track_no_hr_tooltip` | `No HR Data` | `Nessun Dato FC` |
| `chart_zoom_reset_label` | `Reset` | `Reset` |
| `lap_track_grade_label` | `Grade` | `Pendenza` |


---

## 16. Sprint 12 (RunAnalyzer v1.11): Tier 2 Chart 1 Free Individual Track Selection, Max-2 FIFO & Smart Dual-Axis

Following Client direction (**Approach 2**) and Sports-Science specification ([`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §15), **Sprint 12 (`v1.11`)** upgrades **Tier 2 Chart 1 (`SynchronizedExplorerChart`)** from 7 preconfigured fixed pairs (`ExplorerTrackType`) to **14 pure individual toggleable track chips governed by a Max-2 FIFO concurrency cap** over the passive Elevation backdrop — with **strictly NO preset bar or preset shortcuts**, matching the clean, uncluttered UX of the Lap Detail Inspector (`LapElevationOverlayChart`, §14.4) while enforcing **strict Sprint 1–11 mathematical and scoring invariance**.

---

### 16.1 Sprint 12 UX & Interaction Design

1. **Pure 14-Chip Individual Track Selector (Strictly NO Preset Bar)**:
   - Replaces the legacy 7-preset selector with **14 compact, color-coded individual toggle chips** arranged in three implicit domain groupings (**Speed & Terrain**: `Pace`, `GAP`, `Grade` → **Cardio & Power**: `Heart Rate`, `EF (GAP)`, `Power`, `RE (GAP)` → **Biomechanics & Spring-Mass**: `Cadence`, `Step Length`, `GCT`, `Flight Time`, `Leg Stiffness`, `Vertical Osc.`, `L/R Balance`).
   - **No Preset Row / Shortcuts**: Strictly omits any preset bar, preset dropdown, or quick-pair shortcut strip to keep Chart 1's header compact and consistent with `LapElevationOverlayChart`.
   - **Max-2 FIFO Indicator Badge**: Displays a compact status pill (`Max 2 tracks` / `Max 2 tracce`) alongside the chip wrap so the concurrency rule is immediately clear.
   - **Sensor-Availability Guards (§15.1)**: Any track with `< 2` valid samples in the analyzed activity (or missing valid elevation for `GAP` and `Grade`) renders dimmed and disabled with an explicit localized tooltip (`"Requires Elevation Data"` / `"Richiede Dati Altimetrici"` or `"Sensor data unavailable for this activity"` / `"Dati sensore non disponibili per questa attività"`), and cannot enter the active queue.

2. **Deterministic Load Defaults, Max-2 FIFO & Zero-Track Elevation-Only State (§15.2)**:
   - **Default on Activity Load**:
     - Outdoor / elevation-available activity: **`[pace, gap]`** (preserving Sprints 1–11 visual parity on a unified inverted `min/km` axis).
     - Indoor / no-elevation fallback: **`[pace]`** → else **`[heartRate]`** → else first available track.
   - **Phase-Filter & Lap-Edit Continuity**: Preserves the runner's active track chips across Lap Phase Filter changes and lap edits, automatically pruning any chip that loses valid samples in the newly filtered subset (falling back cleanly if needed).
   - **Max-2 FIFO Toggle Rules**:
     - Tapping an **inactive** available chip appends it if `activeTracks.length < 2`; if `activeTracks.length == 2`, it **evicts `activeTracks[0]` (oldest)**, shifts `activeTracks[1]` to primary Left Y-Axis, and appends the newly tapped chip as secondary Right Y-Axis.
     - Tapping an **active** chip deselects it cleanly.
   - **Zero-Track State Permitted (`0` Active Tracks)**: Deselecting all chips renders the pure shaded **Elevation backdrop** (`12.0 m` minimum span floor per §14.1.2) with a subtle, non-intrusive hint (`"Select up to 2 tracks to overlay"` / `"Seleziona fino a 2 tracce da sovrapporre"`).

3. **Smart Dual Y-Axis vs. Unified `Pace + GAP` Axis & Scientific Guardrails (§15.3)**:
   - **Standard Dual Y-Axis (2 Distinct Non-Unified Tracks)**:
     - **Track 1 (`activeTracks[0]`) → Left Y-Axis**: Solid `2.0 px` stroke with color-coded Left Y-Axis ticks and unit header.
     - **Track 2 (`activeTracks[1]`) → Right Y-Axis**: Dashed `[5, 3]` `1.8 px` stroke (visually distinct even for color-blind users) with color-coded Right Y-Axis ticks and unit header.
     - **Single Track (`1` active)**: Assigned to Left Y-Axis (solid `2.0 px`); Right Y-Axis stays hidden/uncluttered.
   - **Mandatory Unified Inverted Axis (`{pace, gap}` in Either Order)**:
     - Whenever `pace` AND `gap` are both active (`[pace, gap]` or `[gap, pace]`), both **MUST merge onto a single shared inverted Left Y-Axis (`min/km`)** spanning $[\min(p_{\text{pace}}, p_{\text{gap}}),\; \max(p_{\text{pace}}, p_{\text{gap}})]$ with min span $\ge 30\text{ s/km}$, suppressing the Right Y-Axis and displaying the compact **`Shared Pace/GAP Axis (min/km)`** / **`Asse Condiviso Passo/GAP (min/km)`** pill (`Pace` solid `2.0 px` `#0EA5E9`; `GAP` dashed `[5, 3]` `2.0 px` `#38BDF8`). Independent auto-scaling of `Pace` and `GAP` is **strictly forbidden**.
   - **Explicit Inverted-Axis Direction Cue**: Whenever `pace` or `gap` is active — especially when paired with a non-inverted metric (`Heart Rate`, `Power`, `GCT`, `Leg Stiffness`) — its color-coded Y-axis label displays **`min/km ↑ faster`** / **`min/km ↑ più veloce`** (compact **`↑ faster`** / **`↑ più veloce`** on narrow mobile viewports).
   - **`50.0%` Symmetry Reference Guard (`gctBalance`)**: Clamps Y-axis bounds to at least **`[49.5%, 50.5%]`** and renders a horizontal dashed **`50.0%`** reference line in `gctBalance`'s exact accent color (`~55%` opacity) with a `50.0%` label anchored to `gctBalance`'s Y-axis side.
   - **`0.0%` Flat-Terrain Reference Guard (`grade`)**: Whenever `grade` spans climbs and descents ($g_{\min} < 0.0 < g_{\max}$), renders a subtle horizontal dashed **`0.0%`** reference line in `grade`'s accent color (`~40%` opacity) with a compact `0%` tick anchored to `grade`'s Y-axis side.

4. **Dynamic Scrub Readout, Updated Reading Guide & Full Control Compatibility (§15.4)**:
   - **Fixed-Height Live Hover / Touch Scrub Readout Strip**: Displays `Lap {k} ({PhaseLabel})` • Analyzed Coordinate (`{km} km` or `{MM:SS}`) • `Raw {RawKm} km` (when leading laps are excluded, §10.7.1) • Altitude (`{z_m} m`, if available) • each active track's localized short label and formatted value in its exact accent color (or Altitude + Smoothed Grade `{+g.g%}` when `0` tracks are active).
   - **Updated Bilingual Reading Guide (`en` / `it`)**: Replaces preset-specific copy with §15.4.2's free Max-2 explorer guidance (explaining FIFO replacement, Left solid vs. Right dashed axes, automatic unified `Pace + GAP` inverted scale, classic cross-domain pairings, and reading trend divergence rather than visual line crossings on unrelated units).
   - **100% Compatibility with Existing Chart 1 Controls**: Preserves X-axis **Distance (`km`) / Elapsed Time (`min`)** toggle, **Smoothed (block-clamped 15 s / 30 s) / Raw (1 Hz)** toggle, **`1.0×`–`10.0×`** scroll-safe `Ctrl`/`Cmd` + wheel zoom & clamped H-pan with **Global Y-Axis Framing** (§14.3), passive Elevation backdrop (`12.0 m` floor), and non-contiguous excluded-lap hard stroke breaks + `║` discontinuity dividers (§10.7.1).

---

### 16.2 Sprint 12 Prioritized Backlog Summary (`US-67` – `US-69`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :--- |
| `US-67` | **Pure-Dart 14-Track `ExplorerMetric` Catalog, Block-Clamped Stream Resolver, Max-2 FIFO Queue & Smart Dual/Unified Y-Axis Framing Engine** | `P0 - Critical` | `READY` |
| `US-68` | **Tier 2 Chart 1 (`SynchronizedExplorerChart`) 14-Chip Free-Selection UI (No Preset Bar), Dual-Axis & Guardrail Rendering, Dynamic Scrub Readout & Updated Reading Guide** | `P0 - Critical` | `READY` |
| `US-69` | **Sprint 12 Bilingual Localization (`EN`/`IT`), Tri-Fixture Invariance Verification, Automated 4-Viewport Docker Suite & Golden Visual Evidence (`55`–`58`)** | `P0 - Critical` | `READY` |

---

### 16.3 Detailed User Stories & Acceptance Criteria (`US-67` – `US-69`)

#### `US-67` — Pure-Dart 14-Track `ExplorerMetric` Catalog, Block-Clamped Stream Resolver, Max-2 FIFO Queue & Smart Dual/Unified Y-Axis Framing Engine
- **As a** runner comparing any two telemetry streams across pace, terrain, physiology, power, and running dynamics,
- **I want** a deterministic, pure-Dart domain engine defining all 14 individual tracks, sensor availability, Max-2 FIFO selection state, block-clamped smoothing, and smart dual/unified Y-axis framing,
- **So that** every cross-domain pairing (`GAP + HR`, `HR + Leg Stiffness`, `Cadence + VO`, `Grade + L/R Balance`) and `Pace + GAP` unified view is mathematically exact, immune to cross-gap smoothing contamination, and 100% testable in isolation.
- **Acceptance Criteria**:
  1. **Canonical 14-Track Enum & Metadata (`ExplorerMetric`, §15.1)**: Defines all 14 tracks (`pace`, `gap`, `grade`, `heartRate`, `efGap`, `power`, `reGap`, `cadence`, `stepLength`, `gct`, `flightTime`, `legStiffness`, `verticalOscillation`, `gctBalance`) with unit, inversion flag (`pace`, `gap` = inverted), canonical accent color, minimum axis span guard, and sensor-availability predicate (`>= 2` valid samples; `gap` & `grade` also require `hasValidElevationStream == true`).
  2. **Block-Clamped Smoothed & Raw Stream Resolution (§15.1, §10.4.2)**: Resolves both Smoothed (15 s / 30 s block-clamped with **zero smoothing across excluded-lap discontinuity gaps**) and Raw (1 Hz) values for all 14 tracks, clamping `pace`/`gap` to `[150, 600] s/km` on active samples ($v \ge 1.80\text{ m/s}$) and `grade` to `[-25.0, +25.0]%`.
  3. **Max-2 FIFO State Machine & Default/Continuity Rules (§15.2)**:
     - Deterministic initial default: `[pace, gap]` (outdoor) → `[pace]` (indoor) → `[heartRate]` → first available track.
     - Pure FIFO toggle function: adding a 3rd track evicts `activeTracks[0]`, shifts `activeTracks[1]` → `activeTracks[0]`, appends new track as `activeTracks[1]`; toggling an active track removes it; `0`-track empty state is explicitly valid.
     - Re-analysis continuity: prunes tracks that lose valid samples after lap/phase filtering without unnecessarily resetting still-valid user selections.
  4. **Smart Dual-Axis & Guardrail Framing Engine (§15.3)**:
     - Detects `{pace, gap}` (in either order) and computes unified inverted union bounds $[\min(p_{\text{pace}}, p_{\text{gap}}),\; \max(p_{\text{pace}}, p_{\text{gap}})]$ with min span $\ge 30\text{ s/km}$.
     - Computes global zoom-invariant Y-axis bounds with §15.1 min span guards for all 14 tracks, enforcing `gctBalance` $\supseteq [49.5\%, 50.5\%]$ (`showSymmetryRef50 = true`) and `grade` zero-line flag (`showZeroRef = gMin < 0 && gMax > 0`).
  5. **Strict Pure-Dart Isolation & Zero Sprint 1–11 Regression**: `0` Flutter imports in `lib/domain/`; zero modifications to any Sprint 1–11 biomechanical, physiological, threshold, or scoring equation.

#### `US-68` — Tier 2 Chart 1 (`SynchronizedExplorerChart`) 14-Chip Free-Selection UI (No Preset Bar), Dual-Axis & Guardrail Rendering, Dynamic Scrub Readout & Updated Reading Guide
- **As a** runner exploring my workout telemetry in Tier 2 Chart 1 on desktop or mobile,
- **I want** 14 clean, color-coded individual track chips (with no preset clutter), clear color-matched Left/Right Y-axes, automatic unified `Pace + GAP` scaling, inverted-axis cues, `50.0%` symmetry and `0.0%` grade reference lines, and a live scrub readout,
- **So that** I can visually diagnose any cross-domain relationship (such as cardiac drift, cadence-bounce coupling, or hill-induced asymmetry) with laboratory clarity.
- **Acceptance Criteria**:
  1. **14-Chip Selector & Strictly NO Preset Bar (§15.1–15.2)**:
     - Renders all 14 individual toggle chips in domain order with a compact `Max 2 tracks` / `Max 2 tracce` badge and **zero** preset buttons or shortcut bars.
     - Disabled/unavailable chips render dimmed with localized tooltip (`Requires Elevation Data` or `Sensor data unavailable for this activity`) and ignore taps.
     - Zero-track state renders pure shaded Elevation backdrop (`12.0 m` floor) + centered unobtrusive `"Select up to 2 tracks to overlay"` / `"Seleziona fino a 2 tracce da sovrapporre"` hint.
  2. **Smart Dual-Axis & Unified `Pace + GAP` Rendering (§15.3)**:
     - 1 active track → Left Y-Axis (solid `2.0 px`), Right Y-Axis hidden.
     - 2 non-unified tracks → Track 1 on Left Y-Axis (solid `2.0 px`, color-coded ticks/unit), Track 2 on Right Y-Axis (dashed `[5, 3]` `1.8 px`, color-coded ticks/unit).
     - `{pace, gap}` in either order → merged onto single inverted Left Y-Axis (`min/km`), Right Y-Axis suppressed, `Shared Pace/GAP Axis (min/km)` pill displayed, `Pace` solid `#0EA5E9` + `GAP` dashed `#38BDF8`.
     - Inverted-axis cue (`min/km ↑ faster` / `min/km ↑ più veloce`, or compact `↑ faster` / `↑ più veloce` on mobile) rendered whenever `pace` or `gap` is active.
     - `gctBalance` renders color-matched dashed `50.0%` symmetry line + `50.0%` tick on its own axis side; `grade` renders subtle dashed `0.0%` line + `0%` tick when straddling zero.
  3. **Dynamic Scrub Readout & Updated Reading Guide (§15.4)**:
     - Fixed-height zero-flicker hover/touch scrub readout shows Lap/Phase, Analyzed X-coordinate (`km` or `MM:SS`), `Raw {km}` (when leading laps excluded), Altitude (`m`), and active track values in exact accent colors (or Altitude + Smoothed Grade when `0` tracks active).
     - Chart 1's `ⓘ` Reading Guide displays §15.4.2's updated EN/IT free-explorer copy (pointer-transparent `IgnorePointer`, never trapping scroll).
  4. **Full Preservation of Chart 1 Controls**: Distance/Time X-axis toggle, Raw/Smoothed toggle, `1.0×`–`10.0×` scroll-safe `Ctrl`/`Cmd` + wheel zoom & clamped pan (with Global Y-Axis Framing), Elevation backdrop, and non-contiguous excluded-lap hard breaks + `║` dividers remain 100% functional.

#### `US-69` — Sprint 12 Bilingual Localization (`EN`/`IT`), Tri-Fixture Invariance Verification, Automated 4-Viewport Docker Suite & Golden Visual Evidence (`55`–`58`)
- **As a** sports scientist (`domain-expert`) and runner (`user`) validating Sprint 12,
- **I want** 100% `EN`/`IT` localization, verified Sprint 1–11 tri-fixture invariance, comprehensive automated Docker unit/widget tests across all 4 viewports, and 4 Golden PNG screenshots (`55`–`58`),
- **So that** every cross-domain pairing, sensor-availability guard, dual/unified axis rule, and responsive layout is verified before release.
- **Acceptance Criteria**:
  1. **100% Bilingual Localization (`EN` / `IT`)**: Implements every canonical key in `domain-guidelines.md` §15.5.2 and `prd.md` §16.4 across all 14 track chips, tooltips, axis cues, unified pill, empty-track hint, scrub readout, and Reading Guide.
  2. **Automated Docker Test Suite (`0` `dart analyze` warnings, 100% passing)** & **Tri-Fixture Invariance (`diagnostic-report.{json,md}`)**:
     - Confirms exact Sprint 1–11 bit-for-bit invariance across `24915433799.zip` (`84/100`), `25271317917.zip` (`71/100`), and `25136401457.zip` (`83/100`, `Partial Telemetry 2/4 Pillars`).
     - **Pure-Dart Unit & Counter-Tests**: All 14 `ExplorerMetric` resolvers (Smoothed block-clamped & Raw), Max-2 FIFO eviction order (`[A, B]` + tap `C` → `[B, C]`), deselection to `0` tracks, unified `{pace, gap}` union bounds in both `[pace, gap]` and `[gap, pace]` order, min-span guards, `gctBalance` `[49.5, 50.5]` clamping, `grade` zero-crossing predicate, indoor/TCX sensor-availability guards, and phase-filter continuity pruning.
     - **Widget & 4-Viewport Regression Tests (`375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`)**: Zero RenderFlex overflows; asserts strictly zero preset buttons rendered; verifies 14 chips, TCX disabled RD chips, FIFO replacement, unified `Pace + GAP` pill, cross-domain `GAP + HR` dual axes, zero-track elevation hint, and full compatibility with Distance/Time toggle, Raw/Smoothed toggle, `Ctrl`/`Cmd` + wheel zoom, and non-contiguous `║` breaks.
  3. **Sprint 12 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/55`–`58`)**:
     - `55-sprint12-chart1-default-pace-gap-unified-axis.png` (`1440×900` — Tier 2 Chart 1 on `24915433799.zip` showing the 14 pure individual track chips with strictly NO preset bar, `Max 2 tracks` badge, default `[pace, gap]` merged on the unified inverted Left Y-Axis with `Shared Pace/GAP Axis (min/km)` pill, `min/km ↑ faster` cue, shaded Elevation backdrop, and live scrub readout).
     - `56-sprint12-chart1-cross-domain-dual-axis-and-guards.png` (`1440×900` — Cross-domain dual-axis verification showing `GAP + Heart Rate` [inverted Left solid `GAP` vs. non-inverted Right dashed `Heart Rate`] with `1.0×`–`10.0×` zoom / non-contiguous `║` breaks on `25271317917.zip` or `24915433799.zip`, plus `L/R Balance` `50.0%` symmetry reference & `Grade` `0.0%` flat-terrain reference guardrails).
     - `57-sprint12-chart1-italian-and-tcx-sensor-guards.png` (`1440×900` — Full Italian (`IT`) localization across all 14 track chips, `Max 2 tracce`, `Asse Condiviso Passo/GAP (min/km)`, `min/km ↑ più veloce`, updated Reading Guide, and TCX fixture `25136401457.zip` showing cleanly disabled Running Dynamics chips `TCS`, `Volo`, `Rigidezza (k_leg)`, `Osc. Verticale`, `Bilanc. S/D`).
     - `58-sprint12-chart1-mobile-portrait-free-tracks.png` (`390×844` — Smartphone Portrait verifying zero-overflow 14-chip wrapping, compact `↑ faster` inverted cue, dual Y-axis legibility, scrub readout, and responsive X-axis/Raw-Smoothed/zoom controls).

---

### 16.4 Sprint 12 Bilingual Copy Keys (`en` / `it`)

Implements 100% of the canonical localization keys defined in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §15.5.2 (`explorer_max_two_hint` through `explorer_sensor_unavailable`), plus the following supplementary UI keys:

| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `explorer_max_two_hint` | `Max 2 tracks` | `Max 2 tracce` |
| `explorer_empty_tracks_hint` | `Select up to 2 tracks to overlay` | `Seleziona fino a 2 tracce da sovrapporre` |
| `explorer_unified_pace_gap_hint` | `Shared Pace/GAP Axis (min/km)` | `Asse Condiviso Passo/GAP (min/km)` |
| `explorer_inverted_pace_cue` | `min/km ↑ faster` | `min/km ↑ più veloce` |
| `explorer_inverted_pace_cue_compact` | `↑ faster` | `↑ più veloce` |
| `explorer_track_pace` | `Pace` | `Passo` |
| `explorer_track_gap` | `GAP` | `GAP` |
| `explorer_track_grade` | `Grade` | `Pendenza` |
| `explorer_track_hr` | `Heart Rate` | `Freq. Cardiaca` |
| `explorer_track_ef_gap` | `EF (GAP)` | `EF (GAP)` |
| `explorer_track_power` | `Power` | `Potenza` |
| `explorer_track_re_gap` | `RE (GAP)` | `RE (GAP)` |
| `explorer_track_cadence` | `Cadence` | `Cadenza` |
| `explorer_track_step_length` | `Step Length` | `Falcata` |
| `explorer_track_gct` | `GCT` | `TCS` |
| `explorer_track_flight_time` | `Flight Time` | `Volo` |
| `explorer_track_leg_stiffness` | `Leg Stiffness` | `Rigidezza (k_leg)` |
| `explorer_track_vo` | `Vertical Osc.` | `Osc. Verticale` |
| `explorer_track_gct_balance` | `L/R Balance` | `Bilanc. S/D` |
| `explorer_sensor_unavailable` | `Sensor data unavailable for this activity` | `Dati sensore non disponibili per questa attività` |
| `explorer_requires_elevation_tooltip` | `Requires Elevation Data` | `Richiede Dati Altimetrici` |


---

## 17. Sprint 13 (RunAnalyzer v1.12): Per-Lap Run Type Evaluation, Smart Multi-Intensity Auto-Activation & Hybrid Tier 1–4 Calibration

Following Client feedback (`docs/01-product/feedback-log.md`) and Sports-Science specification ([`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §16), **Sprint 13 (`v1.12`)** solves the multi-intensity workout evaluation gap (structured intervals, repeats with recovery jogs, progression runs, and fartleks) by introducing **Per-Lap Run Type Evaluation (`RunTypeMode.perLap`)**, **Smart Multi-Intensity Auto-Activation**, **Hybrid Tier 1–4 Per-Lap Calibration**, upgraded **Lap Editor ergonomics**, and a dedicated Tier 4 **`TYPE` / `TIPO`** column — while strictly guaranteeing **100% bit-for-bit Sprint 1–12 invariance** across all three default fixture views (`24915433799.zip`, `25271317917.zip` default `Active`-Only, and `25136401457.zip`).

---

### 17.1 Sprint 13 UX Architecture & Interaction Blueprint

1. **Header Run Type Mode Selector (`TopControlBar`) & Intensity Mix Pill (`ActivityLapSummaryBar`)**:
   - **7-Option Header Dropdown (`RunTypeMode` + 6 `SessionRunType` values)**:
     - Preserves the 6 physiological intensity zones (`CR → CL → LL → RM → CV → RIP/INT`) and adds **`Per-Lap Run Type`** (`Tipo Corsa per Lap`) with `Icons.layers`.
     - **Closed Pill Color Semantics**:
       - Single-session auto-detected → **Green** (`LabTheme.optimalGreen`) with `Icons.directions_run`.
       - Single-session manual override → **Amber** (`LabTheme.monitorAmber`) with `Icons.directions_run`.
       - **`Per-Lap Run Type` active** → **Cyan** (`LabTheme.primaryCyan`) with `Icons.layers` (visually distinguishing a multi-intensity mode switch from single-session Green/Amber selections).
     - **Open Menu `Auto` Recommendation Badge**: Whichever single option matches the deterministic §16.2 recommendation (one of the 6 single-session types **OR** `Per-Lap Run Type`) renders the Green **`Auto`** badge; all other single-session options render in Amber.
     - **Hover Tooltip**: When `Per-Lap Run Type` is active, displays the active intensity breakdown (e.g., `"Per-Lap Run Type — 4×CV, 4×CR, 2×CL. Edit individual laps in Lap Editor."`).
   - **`ActivityLapSummaryBar` Intensity Mix Pill**:
     - Whenever `activeRunTypeMode == RunTypeMode.perLap`, displays a compact Cyan pill summarizing the included laps' run-type counts (e.g., **`Per-Lap: 4×CV • 4×CR • 2×CL`**) directly above Tier 1 so workout composition is visible at a glance.

2. **Smart Multi-Intensity Auto-Activation (§16.2)**:
   - Evaluated deterministically over `includedLapSummaries`: automatically activates `RunTypeMode.perLap` (`Auto`) **only when** `autoDetectedSessionRunType != SessionRunType.longRun` AND (**Condition A**: mixed `Active` + non-active phases, OR **Condition B**: qualifying multi-intensity heterogeneity $|\mathcal{Q}| \ge 2 \land f_{\text{secondary}} \ge 0.20 \land \Delta \text{IF}_{\text{qualifying}} \ge 0.14$).
   - Preserves `singleSession` (`Auto`) on `24915433799.zip` (`LL`), `25271317917.zip` default `Active`-Only (`CV`), and `25136401457.zip` (`RM`), while **automatically activating `Per-Lap Run Type (Auto)`** as soon as the runner switches `25271317917.zip` to **`All Laps (10/10)`**.

3. **Lap Editor Ergonomics & Always-Visible Per-Lap Run Type Selector (`LapPhaseMapEditorModal`, `LapEditorTrack` & `LapActionBottomSheet`)**:
   - **Always-Visible Per-Lap Dropdown (`LapActionBottomSheet`)**:
     - Positioned directly below the 5-Phase Pill Selector (logical order: *Include? → Phase → Lap Run Type → Precision Length → Split/Merge*).
     - Displays all 6 `SessionRunType` options using the exact header color contract: this lap's §16.1 auto-detected type (`CR`/`CL`/`RM`/`CV`/`INT`) renders in **Green + `Auto` pill**, and all other 5 options (including `longRun (LL)` for manual parity) render in **Amber**.
     - Shows a concise lap telemetry sub-label (e.g., `GAP 4:25/km • 161 bpm`) explaining why that lap was auto-classified.
     - **Seamless Uniform → Per-Lap Auto-Switch**: If the header is currently in `singleSession` mode, displays a subtle contextual note (*"Changing a lap's run type activates Per-Lap mode when you click Apply"*) and automatically commits `RunTypeMode.perLap` upon clicking **`Apply Changes`** whenever any lap's `manualRunType` is edited.
   - **Fast Multi-Lap Editing Upgrades**:
     - **`◀ Prev / Next ▶` Lap Stepper in `LapActionBottomSheet` Header**: Lets the runner step sequentially through `Lap 1 → Lap 2 → ... → Lap N` without closing and re-tapping the timeline on every bout, keeping `_draft.selectedLapIndex` and the background GPS map synchronized.
     - **Short Run-Type Labels on `_TopLapRibbonPainter` (`LapEditorTrack`)**: When Per-Lap mode is active (or draft has per-lap edits) and segment width `visW >= 46 px`, renders **`L2 • CV`** / **`L3 • CR`** directly inside the lap bar and includes the resolved run type (`Auto` / `Manual`) in the live hover telemetry strip.
     - **Conditional Toolbar Reset (`Reset Lap Types (Auto)` / `Ripristina Tipi (Auto)`)**: Appears in `LapPhaseMapEditorModal`'s toolbar whenever $\ge 1$ draft lap carries a manual run-type override, resetting all laps back to `Auto` in one click.

4. **Hybrid Tier 1 Calibration (`HealthScorePanel`, `KpiCardsGrid`, `VirtualCoachPanel`)**:
   - **Pillars 1 & 2 (`Spring-Mass` & `Economy`)**: Active-time-weighted per-lap composite scoring over running laps $\mathcal{R}$ (`activeRunningSec > 0`, `avgSpeedMs >= 1.80 m/s`), excluding stopped/walking rest laps from distorting mechanical averages (§16.4.1–16.4.2).
   - **Pillar 3 (`Bilateral Symmetry`)**: Intensity-invariant (unchanged).
   - **Pillar 4 (`Durability`) + Work-Bout `BFDI` Isolation Guard**: Evaluated against `autoDetectedSessionRunType` with existing §10.5.2 Work-Bout `Pa:Hr` isolation PLUS the new §16.4.2 **Work-Bout `BFDI` Isolation Guard** whenever $\ge 2$ `Active` laps are mixed with non-active phases (preventing bimodal work/rest speed distributions from distorting fatigue drift).
   - **16 KPI Cards & `"Per-Lap Target"` Tooltips**: Raw displayed macro values remain unchanged; intensity-dependent KPI status badges use active-time-weighted per-lap compliance ($\ge 80$ Optimal / $55\text{–}79.9$ Monitor / $< 55$ Action Needed); whenever `perLap` mode is active with $\ge 2$ distinct active run types, intensity-dependent KPI tooltips display **`Per-Lap Target (CR • CL • CV)`** / **`Target Per-Lap (CR • CL • CV)`** instead of a misleading single-session numeric range (§16.4.3).
   - **Virtual Running Coach**: Rules 1–3 and strengths use per-lap-calibrated `ORI`, `referenceCadenceSpm`, and active-time-weighted `VR` / `normKLeg` thresholds; Rules 4–5 remain unchanged (§16.4.4).

5. **Tier 4 Dedicated `TYPE` / `TIPO` Column, Lap Inspector & Tier 2/3 Coherence**:
   - **Tier 4 (`SplitsHeatmapTable` / `SliverSplitsHeatmapTable`)**:
     - Adds a dedicated **`TYPE`** (`TIPO`) column (`~66 px` wide) as the **first scrollable metric column** immediately after frozen `SPLIT` (before `DIST`), rendered **strictly when `activeRunTypeMode == RunTypeMode.perLap`** (preserving the exact 18-column layout in `singleSession` mode and sticky-header lock-step horizontal sync).
     - Each row displays a crisp short-code pill (`CR`, `CL`, `LL`, `RM`, `CV`, `INT`/`RIP`) in **Green** (`Auto`) or **Amber** (`Manual`), with a non-blocking hover tooltip showing the full localized Run Type name + `(Auto)` / `(Manual)`.
     - All metric cells in row $k$ grade against `lap_k.effectiveRunType` (0-active-sample standing rest laps render muted `—` without false red tint); `Auto 1 km` splits resolve their lap type via §16.5.1 maximum overlap distance.
     - **Per-Lap-Aware Column Header Tooltips**: Intensity-dependent headers state `"Evaluated per lap using each lap's Run Type"` / `"Valutato per lap in base al Tipo Corsa di ciascun lap"` followed by a compact target breakdown for each distinct run type present in the table.
   - **Lap Detail Inspector (`LapInspectorHeader` & `LapGpsMapView`)**: Displays the inspected lap's Run Type badge (`Auto` Green / `Manual` Amber) + `Lap Target` / `Target Lap` context next to the Phase pill, calibrates Pace/GAP/HR KPI targets to `lap_k.effectiveRunType`, and colors `LapGpsMapView` pace-target route segments against `lap_k.effectiveRunType`.
   - **Tier 2 Chart 1 & Tier 3 Coherence**: Chart 1's live scrub readout appends the hovered lap's short run-type code when in Per-Lap mode (**`Lap 2 (Active • CV)`** / **`Lap 3 (Rest • CR)`**); Chart 3 (`GaitDutyRibbonChart`) reflects per-lap-calibrated `ORI`; Reading Guides across Tiers 1–3 reflect Per-Lap mode accurately.

---

### 17.2 Sprint 13 Prioritized Backlog Summary (`US-70` – `US-74`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :---: |
| `US-70` | **Pure-Dart Per-Lap Auto-Detection (`detectLapRunType`), Smart Multi-Intensity Auto-Activation (`RunTypeMode`), Split/Merge Reset & Sample-Level `ORI`/Cadence Binding** | `P0 - Critical` | `READY` |
| `US-71` | **Tier 1 Hybrid Per-Lap Calibration (Active-Time-Weighted Pillars 1–2, Work-Bout `BFDI` Isolation Guard, Per-Lap KPI Status Badges & `"Per-Lap Target"` Tooltips, Virtual Coach Rules 1–5)** | `P0 - Critical` | `READY` |
| `US-72` | **Header `Per-Lap Run Type` Selector (`TopControlBar`), `ActivityLapSummaryBar` Intensity Mix Pill & Upgraded Lap Editor Ergonomics (`LapActionBottomSheet` Dropdown + Stepper, Ribbon Labels & Reset)** | `P0 - Critical` | `READY` |
| `US-73` | **Tier 4 Dedicated `TYPE` / `TIPO` Column, Per-Lap Column Header Tooltips, `Auto 1 km` Overlap Mapping, Per-Lap Lap Inspector & Tier 2/3 Coherence** | `P0 - Critical` | `READY` |
| `US-74` | **Sprint 13 Bilingual Localization (`EN`/`IT`), Tri-Fixture Invariance + `All Laps` Diagnostic Report, Automated 4-Viewport Docker Suite & Golden Visual Evidence (`59`–`63`)** | `P0 - Critical` | `READY` |

---

### 17.3 Detailed User Stories & Acceptance Criteria (`US-70` – `US-74`)

#### `US-70` — Pure-Dart Per-Lap Auto-Detection (`detectLapRunType`), Smart Multi-Intensity Auto-Activation (`RunTypeMode`), Split/Merge Reset & Sample-Level `ORI`/Cadence Binding
- **As a** runner uploading structured interval workouts, progression runs, or steady endurance sessions,
- **I want** RunAnalyzer to classify every lap accurately into its true physiological intensity zone (immune to standing rest EPOC HR and short-repeat HR lag), automatically recommend `Per-Lap Run Type` only on genuine multi-intensity slices, and bind sample-level `ORI` and `referenceCadenceSpm` to each lap's effective run type,
- **So that** warm-ups, hard repeats, and recovery jogs are never misgraded while steady runs and `Active`-only views remain 100% invariant.
- **Acceptance Criteria**:
  1. **5-Zone Per-Lap Auto-Detection (`detectLapRunType`, §16.1.1–16.1.3)**:
     - Never auto-detects `SessionRunType.longRun` on an individual lap; output domain is strictly `{recovery, easyAerobic, marathonSteady, tempoThreshold, intervalSpeed}`.
     - Standing/walk guard: `activeSampleCount == 0` OR `avgSpeedMs < 1.80` OR $\text{IF}_{\text{GAP},k} < 0.60 \implies$ `recovery (CR)` immediately (blocking EPOC HR carryover).
     - Enforces the 4-condition `isHrSteadyEligible` gate ($\overline{\text{HR}} \ne \text{null} \land t_k \ge 180\text{ s} \land \text{phase} \notin \{\texttt{warmup}, \texttt{rest}, \texttt{recovery}, \texttt{cooldown}\} \land \Delta\text{IF}_{\text{decel}} < 0.12$) and exact top-to-bottom §16.1.3 decision tree (`intervalSpeed → tempoThreshold → marathonSteady → recovery → easyAerobic`).
  2. **Per-Lap Override & Split/Merge Semantics (§16.1.4)**:
     - Adds nullable `SessionRunType? manualRunType` (`null` = `Auto`) to `EditableLap` and exposes `autoDetectedRunType`, `effectiveRunType`, and `isRunTypeManualOverride` on `SplitSummary`.
     - Splitting a lap or merging two adjacent laps with differing overrides resets `manualRunType` to `null` (`Auto`) on the newly formed lap(s); boundary moves/precision edits preserve `manualRunType` while refreshing underlying auto-detection; unmodified laps retain overrides.
  3. **Smart Multi-Intensity Auto-Activation (`detectRecommendedRunTypeMode`, §16.2)**:
     - Implements `enum RunTypeMode { singleSession, perLap }` with the §16.2.1 Minimum Lap Guard ($M \ge 2$), Long Run Protection Guard (`autoDetectedSessionRunType == longRun ⇒ singleSession`), Condition A (mixed `Active` + non-active phases), and Condition B ($|\mathcal{Q}| \ge 2 \land f_{\text{secondary}} \ge 0.20 \land \Delta \text{IF}_{\text{qualifying}} \ge 0.14$).
     - Verified across all 3 real fixtures: `24915433799.zip` (`singleSession / LL`), `25271317917.zip` default `Active`-Only (`singleSession / CV`), `25271317917.zip` **`All Laps`** (`perLap / Auto`), and `25136401457.zip` (`singleSession / RM`).
  4. **Two-Pass Sample-Level `ORI` & `referenceCadenceSpm` Binding (§16.3)**:
     - In `perLap` mode, binds each sample `i` to `effectiveRunType[entry.lapIndex]` inside `BiomechanicsEngine.computeSamplePoint(...)`, eliminating phantom overstriding on slow warm-up/rest/cool-down laps.
     - In `singleSession` mode, produces 100% bit-for-bit identical outputs to Sprints 1–12.
  5. **Strict Pure-Dart Isolation**: `0` Flutter imports in `lib/domain/`.

#### `US-71` — Tier 1 Hybrid Per-Lap Calibration (Active-Time-Weighted Pillars 1–2, Work-Bout `BFDI` Isolation Guard, Per-Lap KPI Status Badges & `"Per-Lap Target"` Tooltips, Virtual Coach Rules 1–5)
- **As a** runner inspecting Tier 1 Executive Health Scores, KPI cards, and Virtual Running Coach prescriptions on a multi-intensity workout (`Per-Lap Run Type` active),
- **I want** Tier 1 mechanical pillars, KPI traffic-light badges, and coaching rules to aggregate truthful per-lap compliance across my running laps while isolating durability drift (`Pa:Hr` & `BFDI`) to active work bouts,
- **So that** my executive summary reflects how well I executed every phase of the workout without false red alarms or misleading single-zone target tooltips.
- **Acceptance Criteria**:
  1. **Active-Time-Weighted Pillars 1–2 & `SplitSummary` Aggregates (§16.4.1–16.4.2)**:
     - Exposes `activeRunningSec`, `activeSampleCount`, `avgVerticalStiffnessKNm`, `avgMassNormalizedLegStiffness`, `avgMassNormalizedVerticalStiffness`, `avgPeakForceBw`, `avgStanceElasticFractionPercent`, and `avgSpecificMechanicalCostJPerKgPerM` on `SplitSummary`.
     - Computes Pillar 1 (`Spring-Mass`) and Pillar 2 (`Economy`) via active-time-weighted mean over running laps $\mathcal{R}$ (`activeRunningSec > 0`, `avgSpeedMs >= 1.80 m/s`), preserving `PillarTelemetryScope` and §12.4.1 available-weight Overall renormalization (`[0.28, 0.27, 0.20, 0.25]`).
  2. **Pillar 3 Invariance & Pillar 4 Work-Bout `BFDI` Isolation Guard (§16.4.2)**:
     - Pillar 3 (`Bilateral Symmetry`) remains session-level and intensity-invariant.
     - Pillar 4 (`Durability`) evaluates against `autoDetectedSessionRunType`, preserves §10.5.2 Work-Bout `Pa:Hr` isolation, and applies the **Work-Bout `BFDI` Isolation Guard** whenever `incActiveLaps.length >= 2` alongside non-active phases (concatenating active-lap samples with `T1 = [0.00, 0.33]` and `T3 = [0.67, 1.00]`).
  3. **Tier 1 KPI Status Badge Aggregation & `"Per-Lap Target"` Tooltips (§16.4.3)**:
     - Preserves raw session macro values on all 16 KPI cards.
     - Computes intensity-dependent KPI status badges via active-time-weighted compliance $\bar{s}_M$ (`>= 80.0` Optimal, `55.0–79.9` Monitor, `< 55.0` Action Needed).
     - When `perLap` mode is active and $|\mathcal{T}_{\text{distinct}}| \ge 2$, intensity-dependent KPI tooltips render **`Per-Lap Target ({codes})`** / **`Target Per-Lap ({codes})`** (e.g., `Per-Lap Target (CR • CL • CV)`); when $|\mathcal{T}_{\text{distinct}}| == 1$, renders that single type's exact numeric target band; intensity-invariant KPIs always display exact numeric bands.
  4. **Virtual Running Coach Per-Lap Calibration (§16.4.4)**:
     - Rule 1 (`ORI`/Cadence) uses per-lap-calibrated `avgOri` and active-sample mean $\overline{\text{SPM}}_{\text{ref}}$; Rule 2 (`VR`) and Rule 3 (`normKLeg`) use active-time-weighted composite limits ($\overline{\text{VR}}_{\text{optMax/warnMax}}$, $\overline{\tilde{k}}_{\text{leg,optMin/warnMin}}$); Rules 4 & 5 remain unchanged.
  5. **Strict Single-Session Invariance**: In `singleSession` mode, Tier 1 executes the exact Sprint 1–12 pipeline with zero numeric delta.

#### `US-72` — Header `Per-Lap Run Type` Selector (`TopControlBar`), `ActivityLapSummaryBar` Intensity Mix Pill & Upgraded Lap Editor Ergonomics (`LapActionBottomSheet` Dropdown + Stepper, Ribbon Labels & Reset)
- **As a** runner switching between single-session and per-lap evaluation or customizing lap run types on a structured workout,
- **I want** a clear Cyan `Per-Lap Run Type` mode in the header dropdown, a summary pill showing my workout's intensity mix, and fast ergonomic per-lap editing inside the Lap Editor (dropdown + `◀ Prev / Next ▶` stepper + timeline labels + 1-click reset),
- **So that** I can inspect and adjust 10+ interval laps in seconds on both desktop and mobile without tedious modal-sheet round-trips.
- **Acceptance Criteria**:
  1. **`TopControlBar` Run Type Selector**:
     - Adds **`Per-Lap Run Type`** (`Tipo Corsa per Lap`) with `Icons.layers` to the header dropdown alongside the 6 `SessionRunType` items.
     - Closed trigger pill renders **Cyan** (`LabTheme.primaryCyan`) + `Icons.layers` when `Per-Lap` is active, **Green** when single-session Auto, **Amber** when single-session Manual.
     - Inside the open dropdown, whichever single item matches `recommendedMode` / auto-detection carries the Green **`Auto`** pill badge; tooltip displays the active per-lap mix breakdown.
     - Fits cleanly within desktop (`maxWidth: 195 px`) and compact mobile Row 2 (`375×812`) in both `EN` and `IT` with zero text clipping or RenderFlex overflow.
  2. **`ActivityLapSummaryBar` Intensity Mix Pill**:
     - When `activeRunTypeMode == RunTypeMode.perLap`, renders a compact Cyan summary pill (e.g., `Per-Lap: 4×CV • 4×CR • 2×CL`) showing the active included-lap run-type distribution.
  3. **Always-Visible Per-Lap Dropdown & Auto-Switch in `LapActionBottomSheet`**:
     - Renders the **Lap Run Type** (`Tipo Corsa Lap`) dropdown below the 5-Phase selector in BOTH `perLap` and `singleSession` modes.
     - Highlights the lap's §16.1 auto-detected run type in **Green + `Auto` pill** and all other 5 options (including `longRun (LL)`) in **Amber**; selecting the Auto item resets `manualRunType` to `null`.
     - Displays the lap's GAP & HR summary next to/below the label for immediate context.
     - When header is currently in `singleSession` mode, shows a subtle hint (*"Changing a lap's run type activates Per-Lap mode when you click Apply"*) and automatically transitions header mode to `RunTypeMode.perLap` on **`Apply Changes`** if any lap's `manualRunType` was modified.
  4. **Lap Editor Ergonomics (`LapActionBottomSheet`, `LapPhaseMapEditorModal` & `LapEditorTrack`)**:
     - Adds a compact **`◀ Prev / Next ▶`** lap stepper (`Lap k / N`) to `LapActionBottomSheet` header, updating the active lap fields, `_draft.selectedLapIndex`, and synchronized GPS map focus without closing the sheet.
     - Renders short run-type codes inside `_TopLapRibbonPainter` lap segments (`L2 • CV`) when Per-Lap mode is active and segment width `visW >= 46 px`, and appends resolved run type to the live hover telemetry strip.
     - Displays a conditional **`Reset Lap Types (Auto)`** (`Ripristina Tipi (Auto)`) toolbar button in `LapPhaseMapEditorModal` whenever $\ge 1$ draft lap has a manual override.

#### `US-73` — Tier 4 Dedicated `TYPE` / `TIPO` Column, Per-Lap Column Header Tooltips, `Auto 1 km` Overlap Mapping, Per-Lap Lap Inspector & Tier 2/3 Coherence
- **As a** runner inspecting lap-by-lap biomechanics in Tier 4, drilling into a lap on the GPS map, or scrubbing Tier 2 Chart 1,
- **I want** each lap's Run Type clearly visible in a dedicated Tier 4 `TYPE` column with truthful per-lap heatmap grading, per-lap-aware column header tooltips, a per-lap-calibrated Lap Inspector, and lap run-type tags in Chart 1's scrub readout,
- **So that** every tier tells one cohesive, scientifically truthful story for every single lap of a multi-intensity workout.
- **Acceptance Criteria**:
  1. **Tier 4 Dedicated `TYPE` / `TIPO` Column (`SplitsHeatmapTable` & `SliverSplitsHeatmapTable`, §16.5.1)**:
     - Shown **ONLY** when `activeRunTypeMode == RunTypeMode.perLap` (`~66 px` wide, first scrollable metric column directly after frozen `SPLIT`, before `DIST`), preserving exact sticky-header lock-step horizontal sync (`US-64`) and exact 18-column layout in `singleSession` mode.
     - Renders compact short-code pill (`CR`, `CL`, `LL`, `RM`, `CV`, `INT`/`RIP`) in **Green** (`Auto`) or **Amber** (`Manual`) with hover tooltip displaying full localized Run Type name + `(Auto)` / `(Manual)`.
     - Grades every metric cell in row $k$ against `lap_k.effectiveRunType`; 0-active-sample standing rest laps render muted `—` for unavailable biomechanics with zero false red tint.
  2. **`Auto 1 km` Splits Overlap Mapping (§16.5.1)**:
     - When `lapSource == LapSource.auto1Km` (or viewing `Auto 1 km` splits) in `perLap` mode, maps each 1 km split via maximum distance overlap $\ell_k$ with included laps (tie-break: higher intensity domain; fallback: `detectLapRunType` on the 1 km chunk), displaying its `TYPE` pill and grading cells consistently.
  3. **Tier 4 Per-Lap Column Header Tooltips (`SplitTooltipBuilder`, §16.5.1)**:
     - Dedicated header tooltip for `TYPE` / `TIPO` explaining Green (`Auto`) vs. Amber (`Manual`) and Lap Editor customization.
     - Intensity-dependent metric headers (`PACE`, `GAP`, `HR`, `POWER`, `RE_GAP`, `CADENCE`, `STEP L`, `GCT`, `FLIGHT`, `DUTY F`, `V.OSC`, `V.RATIO`, `k_leg`) display `"Evaluated per lap using each lap's Run Type"` / `"Valutato per lap in base al Tipo Corsa di ciascun lap"` plus compact target ranges for each distinct active run type present in the table.
     - Intensity-invariant headers (`SPLIT`, `DIST`, `GRADE`, `L/R BAL`, `ORI`) keep exact numeric bands.
  4. **Per-Lap Lap Inspector (`LapInspectorHeader`, `LapInspectorService` & `LapGpsMapView`, §16.5.2)**:
     - In `perLap` mode, displays the inspected lap's Run Type badge (`Auto` Green / `Manual` Amber) + `Lap Target` / `Target Lap` context in `LapInspectorHeader`.
     - Calibrates Pace/GAP/HR KPI targets and `LapGpsMapView` pace-target route coloring to `lap_k.effectiveRunType`.
  5. **Tier 2 Chart 1 & Tier 3 Coherence (§16.5.2)**:
     - Chart 1 live scrub readout appends the hovered lap's short run-type code when in `perLap` mode (`Lap 2 (Active • CV)` / `Lap 3 (Rest • CR)`).
     - Chart 3 (`GaitDutyRibbonChart`) renders per-lap-calibrated `ORI`, and Reading Guides for Charts 1, 2, 3, and 7A accurately reflect Per-Lap mode.

#### `US-74` — Sprint 13 Bilingual Localization (`EN`/`IT`), Tri-Fixture Invariance + `All Laps` Diagnostic Report, Automated 4-Viewport Docker Suite & Golden Visual Evidence (`59`–`63`)
- **As a** sports scientist (`domain-expert`) and runner (`user`) validating Sprint 13,
- **I want** 100% `EN`/`IT` localization, verified Sprint 1–12 default tri-fixture invariance, a detailed `All Laps` Per-Lap diagnostic audit, automated Docker unit/counter/widget tests across all 4 viewports, and 5 Golden PNG screenshots (`59`–`63`),
- **So that** every auto-detection guard, hybrid score, UI interaction, and responsive layout is rigorously verified before release.
- **Acceptance Criteria**:
  1. **100% Bilingual Coverage (`EN` / `IT`)**: Implements all canonical keys from `domain-guidelines.md` §16.5.4 and `prd.md` §17.4 with zero hardcoded untranslated strings.
  2. **Expanded Diagnostic Report (`diagnostic-report.{json,md}`)**:
     - Confirms exact Sprint 1–12 bit-for-bit default tri-fixture invariance: `24915433799.zip` (`singleSession / LL`, **`84 / 100`**), `25271317917.zip` default `Active`-Only (`singleSession / CV`, **`71 / 100`**), and `25136401457.zip` (`singleSession / RM`, **`83 / 100`**, `2/4 Pillars`).
     - Reports full `25271317917.zip` **`All Laps (10/10)`** Per-Lap audit: smart auto-activation (`Per-Lap Auto`), per-lap detected types (`L1=CL`, `L2/4/6/8=CV`, `L3/5/7/9=CR`, `L10=CR/CL`), Hybrid Tier 1 pillar & overall scores, Work-Bout `BFDI` isolation result, and all §16.5.3 synthetic counter-test verdicts.
  3. **Automated Docker Test Suite (`0` `dart analyze` warnings, 100% passing)**:
     - **Pure-Dart Unit & Counter-Tests**: All §16.1 decision-tree branches (never auto-detects `LL`, standing/walk `158 bpm` EPOC rest $\to$ `CR`, short 400 m `85 s` lagged-HR VO2max repeat $\to$ `INT`, HR steady-state 4-gate checks), §16.2 auto-activation (Long Run guard, Condition A, Condition B multi-pace progression run `5 km CL + 5 km CV`, single-lap kick exclusion on TCX), §16.3 sample-level `ORI`/`referenceCadenceSpm` binding, §16.4 Hybrid Tier 1 active-time weighting & Work-Bout `BFDI` isolation, §16.1.4 split/merge override reset, and §16.5.1 `Auto 1 km` max-overlap mapping.
     - **Widget & 4-Viewport Regression Tests (`375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`)**: Zero RenderFlex overflows; verifies Cyan `Per-Lap` header pill + Green `Auto` menu badge, `ActivityLapSummaryBar` intensity mix pill, always-visible `LapActionBottomSheet` dropdown + `◀ Prev / Next ▶` stepper + Uniform→Per-Lap auto-switch on Apply + `Reset Lap Types (Auto)`, Tier 4 `TYPE` column visibility gating + sticky-header sync + Per-Lap header tooltips, Lap Inspector `Lap Target` badge, and Chart 1 scrub readout `Lap k (Phase • Code)`.
  4. **Sprint 13 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/59`–`63`)**:
     - `59-sprint13-per-lap-auto-activated-header-and-tier1.png` (`1440×900` — `25271317917.zip` switched to `All Laps (10/10)` showing auto-activated Cyan `Per-Lap Run Type` header pill, open dropdown/summary `Per-Lap: 4×CV • 4×CR • 2×CL` pill in `ActivityLapSummaryBar`, Hybrid Tier 1 Health Scores, KPI cards, and `"Per-Lap Target"` KPI tooltip).
     - `60-sprint13-lap-editor-per-lap-dropdown-stepper-and-ribbon.png` (`1440×900` — `LapPhaseMapEditorModal` on `25271317917.zip` showing `L2 • CV` / `L3 • CR` labels on `_TopLapRibbonPainter`, `LapActionBottomSheet` open with `◀ Prev / Next ▶` stepper, Green `Auto` vs. Amber manual per-lap dropdown, GAP/HR context hint, and `Reset Lap Types (Auto)` toolbar button).
     - `61-sprint13-tier4-type-col-tooltip-inspector-and-chart1.png` (`1440×900` — Tier 4 `SplitsHeatmapTable` in Per-Lap mode showing dedicated `TYPE` column with Green `Auto` & Amber `Manual` short-code pills, Per-Lap column header tooltip listing distinct run types' targets, Lap Inspector open on a `CR` or `CV` lap showing `Lap Target` badge & calibrated GPS pace colors, and Chart 1 scrub readout `Lap 2 (Active • CV)`).
     - `62-sprint13-italian-per-lap-localization.png` (`1440×900` — Full Italian (`IT`) localization across `Tipo Corsa per Lap`, `Tipo Corsa Lap`, `TIPO` column, `Target Per-Lap` KPI tooltip, `Ripristina Tipi (Auto)`, and `Target Lap` in Lap Inspector).
     - `63-sprint13-mobile-portrait-per-lap.png` (`390×844` — Smartphone Portrait verifying zero-overflow Cyan `Per-Lap Run Type` header dropdown, `ActivityLapSummaryBar` intensity mix pill, `LapActionBottomSheet` stepper + per-lap dropdown, and Tier 4 `TYPE` column scroll ergonomics).

---

### 17.4 Sprint 13 Bilingual Copy Keys (`en` / `it`)

Implements 100% of the canonical localization keys defined in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §16.5.4 (`run_type_per_lap` through `lap_inspector_per_lap_badge`), plus the following supplementary UI keys:

| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `run_type_per_lap` | `Per-Lap Run Type` | `Tipo Corsa per Lap` |
| `run_type_per_lap_short` | `Per-Lap` | `Per-Lap` |
| `run_type_per_lap_desc` | `Each lap evaluated against its own intensity zone` | `Ogni lap valutato rispetto alla propria zona d'intensità` |
| `run_type_auto_badge` | `Auto` | `Auto` |
| `run_type_manual_badge` | `Manual` | `Manuale` |
| `kpi_target_per_lap` | `Per-Lap Target` | `Target Per-Lap` |
| `tier4_col_run_type` | `TYPE` | `TIPO` |
| `tier4_col_run_type_tooltip` | `Effective Run Type for this lap (Green = Auto, Amber = Manual)` | `Tipo Corsa effettivo per questo lap (Verde = Auto, Ambra = Manuale)` |
| `tier4_header_per_lap_hint` | `Evaluated per lap using each lap's Run Type` | `Valutato per lap in base al Tipo Corsa di ciascun lap` |
| `lap_editor_run_type_label` | `Lap Run Type` | `Tipo Corsa Lap` |
| `lap_editor_run_type_auto_hint` | `Auto-detected from lap GAP & steady HR` | `Rilevato automaticamente da GAP e FC stazionaria del lap` |
| `lap_editor_run_type_auto_switch_hint` | `Changing a lap's run type activates Per-Lap mode when you click Apply` | `Modificare il tipo corsa di un lap attiva la modalità Per-Lap all'applicazione` |
| `lap_editor_reset_run_types_btn` | `Reset Lap Types (Auto)` | `Ripristina Tipi (Auto)` |
| `lap_inspector_per_lap_badge` | `Lap Target` | `Target Lap` |


---

## 18. Sprint 14 (`RunAnalyzer v1.13`) — External LLM Deep-Analysis Prompt Export: Dual-Mode Privacy-Safe Telemetry Package & 2-Phase Interactive Coaching Protocol

Sprint 14 delivers an unbiased, privacy-safe, token-optimized **External LLM Deep-Analysis Prompt Export** module grounded in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §17. It allows any runner to copy or download a structured telemetry package for deep independent coaching analysis in external LLMs (ChatGPT, Claude, Gemini) without anchoring bias from RunAnalyzer's own scores or browser-freezing 1 Hz clipboard payloads, while preserving **100% Sprint 1–13 analytical invariance**.

### 18.1 Functional & UX Vision (Sprint 14)

1. **Strict Zero-Derived-Data & Privacy-Safe Boundary (§17.1, §17.4.1)**:
   - Excludes **100%** of RunAnalyzer computed KPIs, Health Pillar Scores, coaching verdicts, stiffness/GAP/decoupling models, and rolling-smoothed streams, as well as Garmin/Firstbeat firmware-derived models (`normalizedPowerWatts`, `aerobicTrainingEffect`, `anaerobicTrainingEffect`, `totalCaloriesKcal`), algebraically redundant streams (`verticalRatioPercent`, `stanceTimePercent`, `accumulatedPowerJoules`), and raw unfiltered `rrIntervalsMs` arrays (replaced by a 1-line sample count and ectopic-artifact warning).
   - Preserves **Stage-1 sentinel hygiene** (physiological bounds masking to empty CSV cells `""`), explicit `pause_s` / `act` markers, decoded hardware provenance (`DetectedHardwareProfile`), and `powerWatts` with explicit source attribution (`Garmin Native` vs. `Stryd Footpod`).
   - Automatically strips all PII and sensitive location/hardware identifiers before serialization: GPS `latitudeDeg`/`longitudeDeg`/bounds, `RunnerProfile.id` & `RunnerProfile.name`, device serial numbers, BLE MAC addresses, ANT+ device IDs, and file directory paths.

2. **Dual-Mode Export Resolving Sensitivity vs. Token Compactness (§17.2–§17.3)**:
   - **Mode A — Primary `Copy Compact Prompt`**: Exports lap-boundary-aligned, active-only adaptive block-averaged telemetry with a 4-option quick granularity selector (**`Auto` [Default]** | **`10s`** | **`30s`** | **`Laps Only`**), keeping typical prompts within `~4k–13k` tokens (`<= 500` rows) for smooth multi-turn chat pasting across all major LLMs.
   - **Mode B — Secondary `Download Full 1 Hz (.txt)`**: Exports the full Stage-1-masked 1 Hz telemetry bundle (`{sanitizedBaseName}_llm_1hz_prompt.txt`, zero smoothing/interpolation, `act` `1`/`0` flag) for direct file attachment to ChatGPT / Claude / Gemini **Code Interpreter** sandboxes.
   - **Standard Readable Physical Units & Dynamic Column Omission**: Uses compact English CSV headers with human/Python-safe physical units (`t_s`, `dt_s`, `dist_m`, `v_ms`, `alt_m`, `hr_bpm`, `cad_spm`, `pwr_w`, `gct_ms`, `vo_mm`, `bal_l`, `sl_cm`, `pause_s`/`act`), dynamically omitting entirely absent columns (e.g., RD/power on TCX files) and `pause_s` when zero across all bins.

3. **All-Laps Export, Hardware Provenance & Automatic Sensor Caveats (§17.1.1, §17.4.2–§17.4.3)**:
   - Exports **all** `EditableLap` rows (`1..K`)—including warm-up, standing/walking rest laps (preserving Heart Rate Recovery), and cool-down even when excluded from dashboard KPIs—annotated with `phase`, `ui_inc` (`1`/`0`), decoded `trigger`, `wkt_step`, `elapsed_s`, `timer_s`, `pause_s`, and Sprint 13 `run_type` provenance (`{shortCode}(auto|man)`).
   - Evaluates and emits only applicable warnings from the 14-rule deterministic `[SENSOR_CAVEATS]` matrix (e.g., optical PPG cadence-lock risk, RD placement Tier 1–4 caveats, Garmin Native vs. Stryd power offset, wrist thermistor `+5 °C to +12 °C` skin-heat bias, GPS-only altitude noise, TCX speed jitter, `default-runner` placeholder, weight mismatch, unmeasured leg length).

4. **Bilingual (`EN` / `IT`) 2-Phase Interactive Coaching Protocol (§17.5)**:
   - `[INSTRUCTIONS]` and `[SENSOR_CAVEATS]` automatically follow the active **`EN` / `IT`** app locale toggle in `TopControlBar` (zero redundant language selector inside the export card), while CSV headers stay compact English for token efficiency and Python parsing reliability.
   - Enforces a strict **2-Phase Protocol**: **Phase 1 (Intake Gate)** forbids premature analysis and caps clarifying questions to **one concise numbered batch (max 6–8 targeted, skippable questions)** covering external confounders absent from `.fit`/`.tcx` files; **Phase 2 (Deep Analysis)** instructs the LLM to run Python / Code Execution when available (or avoid fabricated decimal precision in text-only chat) and strictly respect `[SENSOR_CAVEATS]` and `unavailable_streams`.

5. **Clean Footer Placement & Dual-Mode UX (`DashboardScreen`, Below Tier 4 Only)**:
   - Renders as a dedicated laboratory `SectionCard` footer strictly **below Tier 4 (`SliverSplitsHeatmapTable`)** — with **zero** button, chip, or anchor link added to `ActivityBanner` or `TopControlBar`.
   - Includes `Privacy-Safe` and `Zero Derived Metrics` trust badges, resolution selector, live monospace token/row estimator (`ceil(length / 3.6)`), primary `Copy Compact Prompt`, secondary `Download Full 1 Hz (.txt)`, and tertiary **`Preview`** modal (which also serves as an automatic selectable-text manual-copy fallback if Safari/HTTP restricts the Web Clipboard API).

---

### 18.2 Sprint 14 Prioritized Backlog Summary (`US-75` – `US-79`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :---: |
| `US-75` | **Zero-Derived-Data, Privacy-Redacted Context, Hardware Provenance & Sensor Caveats Export Engine** | `P0 - Critical` | `READY` |
| `US-76` | **All-Laps Export, Adaptive Lap-Aligned Compact Telemetry & Full 1 Hz Package Generation** | `P0 - Critical` | `READY` |
| `US-77` | **Bilingual (`EN`/`IT`) 2-Phase Interactive Intake Protocol & Python/Code-Execution Guardrails** | `P0 - Critical` | `READY` |
| `US-78` | **Footer `LLM Prompt Export` Card UI (Below Tier 4 Only), Dual-Mode Actions (`Copy` + `Download 1 Hz`), Live Token Estimator & `Preview` / Manual-Copy Fallback Modal (Desktop `1440px` & Mobile `375px`)** | `P0 - Critical` | `READY` |
| `US-79` | **Tri-Fixture Automated Verification, Privacy/Zero-Derived-Leak Counter-Tests, Diagnostic Prompt Evidence & Sprint 14 Golden Visual Suite (`64`–`67`)** | `P0 - Critical` | `READY` |

---

### 18.3 Detailed User Stories & Acceptance Criteria (`US-75` – `US-79`)

#### `US-75` — Zero-Derived-Data, Privacy-Redacted Context, Hardware Provenance & Sensor Caveats Export Engine
- **As a** runner exporting an activity to a third-party cloud LLM for an unbiased second opinion,
- **I want** a pure-Dart export engine that packages full athlete/session context, workout targets, hardware provenance, and clinically accurate sensor caveats while strictly stripping all PII, GPS coordinates, and RunAnalyzer/Firstbeat derived metrics,
- **So that** my privacy is protected and the target LLM evaluates my run from objective raw sensor context without anchoring bias or sensor blind spots.
- **Acceptance Criteria**:
  1. **Strict Zero-Derived-Data Exclusion (§17.1)**:
     - Excludes 100% of RunAnalyzer computed scores, KPIs, and models (`GAP`, `v_NGP`, `RE`, `RE_GAP`, `C_mech`, `SEF`, `PER`, `k_leg`, `k_vert`, `massNormalizedStiffness`, `dimensionlessLegStiffness`, `peakForceN/Bw`, `flightTimeMs`, `stepDutyFactor`, `strideDutyFactor`, `contactTimeAsymmetryMs`, `asymmetryIndexPercent`, `ORI`, `Pa:Hr`, `Pw:Hr`, `EF`, `BFDI`, `Δk_leg`, `Δt_c`, `ΔVR`, `Δ|AI_GCT|`, `PaceBucketSummary`, `HealthPillarScores`, `CoachingStrength`, `CoachingPrescription`, `kpiStatusZones`, and all `smoothed*` series).
     - Excludes Garmin/Firstbeat derived fields (`normalizedPowerWatts`, `aerobicTrainingEffect`, `anaerobicTrainingEffect`, `totalCaloriesKcal`), redundant stream columns (`verticalRatioPercent`, `stanceTimePercent`, `accumulatedPowerJoules`), and raw `rrIntervalsMs` arrays (emitting only a 1-line `rr_intervals_count` summary + ectopic-artifact notice in `[CONTEXT]` when non-empty).
  2. **Mandatory Privacy Redaction Invariant (§17.4.1)**:
     - Strips all GPS coordinates (`latitudeDeg`, `longitudeDeg`, min/max lat/lon bounds), `RunnerProfile.id` & `RunnerProfile.name`, all device hardware identifiers (`serialNumber`, `macAddressHex`, `antDeviceNumber`, `fileId.serialNumber`, `pairedSensors.serialNumber/macAddressHex`), and any directory path segments from `fileName` (sanitized basename only).
  3. **Complete `[CONTEXT]` & Optional `[WORKOUT_PLAN]` Serialization (§17.1, §17.4.2)**:
     - Emits session metadata (`file_name`, `source_format`, `start_time_utc`, `sport`, `sub_sport`, `outdoor_gps`, `gps_track_breaks`, `total_distance_m`, `total_elapsed_s`, `active_running_s`, `paused_or_non_running_s`, `total_ascent_m`, `total_descent_m`, `run_type_mode`, `session_run_type` + `auto`/`manual`, `lap_source`, `temp_c` min/avg/max summary when non-null, `raw_record_count`, `active_sample_count`, `masked_sentinel_count`).
     - Emits athlete parameters (`weight_kg`, `height_cm`, `leg_length_cm` strictly emitting `not_measured` whenever `explicitLegLengthCm == null || <= 0` — never emitting `0.530 * H` as measured — `resting_hr_bpm`, `max_hr_bpm`, `lthr_bpm`, `threshold_pace_s_per_km` with `M:SS/km`, `rftp_w` or `not_set`, plus `age_years` & `sex` from `rawActivity.userProfile` or `not_in_file`).
     - Emits hardware provenance (`primary_recorder`, `external_sensors`, `hr_source_type`, `rd_placement_tier`, `placement_confidence`, `placement_reason`, deterministic `power_source` & `altitude_source`, `available_streams`, `unavailable_streams`).
     - Emits `[WORKOUT_PLAN]` (`workout_name`, `target_modality`, decoded `RawWorkoutStep` rows) when `rawActivity.workout != null || rawActivity.workoutSteps.isNotEmpty`; omits block cleanly otherwise.
  4. **14-Rule Automatic `[SENSOR_CAVEATS]` Engine (§17.4.3)**:
     - Evaluates all 14 deterministic caveat triggers (`CAVEAT_HR_OPTICAL`, `CAVEAT_RD_TIER1_PELVIC`, `CAVEAT_RD_TIER2_CHEST`, `CAVEAT_RD_TIER3_FOOTPOD`, `CAVEAT_RD_TIER4_WRIST`, `CAVEAT_NO_RD`, `CAVEAT_POWER_GARMIN`, `CAVEAT_ALT_GPS`, `CAVEAT_TCX_SPEED`, `CAVEAT_INDOOR_NO_GPS`, `CAVEAT_TEMP_WRIST`, `CAVEAT_PROFILE_DEFAULT`, `CAVEAT_WEIGHT_MISMATCH`, `CAVEAT_LEG_UNMEASURED`) and emits **only** triggered warnings in the active locale (`EN`/`IT`).
  5. **Strict Pure-Dart Isolation**: `0` Flutter imports in `lib/domain/`.

#### `US-76` — All-Laps Export, Adaptive Lap-Aligned Compact Telemetry & Full 1 Hz Package Generation
- **As a** runner analyzing structured intervals, long runs with stops, or TCX files in either quick chat paste or Python Code Interpreter,
- **I want** every lap exported with truthful active/recovery HRR semantics alongside both a token-compact lap-aligned adaptive CSV stream and a downloadable Stage-1-cleaned Full 1 Hz `.txt` package,
- **So that** copy-pasting never hits LLM token limits while full 1 Hz precision remains one click away for programmatic analysis.
- **Acceptance Criteria**:
  1. **Shared Stage-1 Sentinel Hygiene & Stage-2 Active Gate (§17.2.1)**:
     - Masks out-of-bounds/FIT-sentinel values across `speedMs`, `heartRateBpm`, `cadenceSpm`, `powerWatts`, `stanceTimeMs`, `verticalOscillationMm`, `stanceTimeBalancePercent`, and `stepLengthMm` to empty CSV cells (`""` — never `0`, `null`, or `N/A`), and reuses `SignalCleaner` Stage 2 `isRunningActive` verbatim.
  2. **All-Laps `[LAPS]` Table & Standing/Recovery HRR Rule (§17.1.1)**:
     - Exports **all** `editableLaps` (`1..K`) regardless of dashboard inclusion filters, reflecting custom splits/merges (`LapSource.fitOriginal`/`auto1Km`/`custom`) and strictly partitioning records via §10.4.1 half-open raw distance bounds.
     - Emits `lap`, `phase`, `run_type` (`{shortCode}(auto|man)` using English codes `CR`/`CL`/`LL`/`RM`/`CV`/`INT`), `ui_inc` (`1`/`0`), decoded `trigger`, `wkt_step` (omitted if all-null), `start_m`, `dist_m`, `elapsed_s`, `timer_s`, `pause_s`, `asc_m`, `desc_m`, `v_avg_ms`, `v_max_ms`, `hr_avg`, `hr_max`, `cad_avg`, `cad_max`, `pwr_avg`, `pwr_max`, `gct_avg`, `vo_avg`, `bal_l`, `sl_cm`.
     - For `0`-active-sample standing/walking recovery laps, preserves `v_avg_ms`, `v_max_ms`, `hr_avg`, and `hr_max` over all Stage-1-masked lap records (preserving HRR) while emitting `""` for running-only biomechanics.
  3. **Mode A — Compact Adaptive Telemetry (`Auto` | `10s` | `30s` | `Laps Only`, §17.2.2)**:
     - Implements the exact `Auto` duration-to-bin-width table (`<= 30m -> 5s`, `30–60m -> 10s`, `60–105m -> 15s`, `105–180m -> 20s`, `> 180m -> 30s`) plus the **Short-Interval Fidelity Guard** (`phase ∈ {active, interval} && elapsed_s <= 180s -> min(W_base, 10s)`).
     - Bins NEVER span across lap boundaries; applies the Tail-Sliver Merge Guard (`< max(3.0s, W_k / 3.0)`), computes `pause_s` (inactive seconds + watch-pause gaps `> 3.0s`, clamped to `[0, dt_s]`), computes active-only sensor means (preserving HRR `v_ms`/`hr_bpm` on pure-pause bins), and omits `[TELEMETRY]` completely in `Laps Only` mode.
  4. **Mode B — Full 1 Hz Package (`{sanitizedBaseName}_llm_1hz_prompt.txt`, §17.2.3)**:
     - Emits identical `[INSTRUCTIONS]`, `[CONTEXT]`, `[SENSOR_CAVEATS]`, `[WORKOUT_PLAN]`, and `[LAPS]` blocks followed by full native 1 Hz `[TELEMETRY]` (Stage-1-masked, zero smoothing, zero gap interpolation) with `act` (`1`/`0`) replacing `dt_s` and `pause_s`.
  5. **Standard Physical Units, Dynamic Omission & Token Estimator (§17.2.4, §17.3)**:
     - Formats compact English CSV headers using standard physical units (`v_ms` 2 dec, `alt_m` & `bal_l` 1 dec, all others integer; `sl_cm = mm / 10`), dynamically omits any all-null stream column (and omits `pause_s` from compact `[TELEMETRY]` when `0` across all bins), and exposes $\widehat{\text{Tokens}} = \lceil \text{promptText.length} / 3.6 \rceil$.

#### `US-77` — Bilingual (`EN`/`IT`) 2-Phase Interactive Intake Protocol & Python/Code-Execution Guardrails
- **As a** runner pasting the exported prompt into ChatGPT, Claude, or Gemini,
- **I want** the prompt instructions to follow my active app language (`EN` or `IT`), force the LLM to gather missing real-world context in one concise batch before analyzing, and enforce rigorous computation & sensor-honesty guardrails,
- **So that** the resulting coaching report accounts for weather, shoes, RPE, and fueling without endless back-and-forth interrogation or fabricated numbers.
- **Acceptance Criteria**:
  1. **Deterministic 6-Section Envelope (§17.5)**:
     - Generates sections in exact order: `[INSTRUCTIONS]`, `[CONTEXT]`, `[SENSOR_CAVEATS]`, `[WORKOUT_PLAN]` (only when present), `[LAPS]`, `[TELEMETRY]` (omitted in `Laps Only`).
  2. **App-Locale-Synced Bilingual Instructions (§17.5.1–§17.5.2)**:
     - Renders the canonical English `[INSTRUCTIONS]` block + English caveats when `AppLocale.en` is active and the canonical Italian `[INSTRUCTIONS]` block + Italian caveats when `AppLocale.it` is active (no redundant language toggle inside the export card).
     - Keeps all CSV headers and telemetry field keys in compact English in both locales.
  3. **Strict 2-Phase Interactive Protocol & Anti-Hallucination Guardrails**:
     - **Phase 1 (Intake Gate)**: Instructs the LLM to silently inspect all data, withhold the run analysis, and ask **one single numbered batch of at most 6–8 targeted, skippable questions** covering missing confounders (goal/block/race, RPE & limiter, real weather/wind/surface/camber, footwear/wear, pre-run readiness, fueling/hydration for `> 60 min`, pain/injury/form cues, and observed data anomalies).
     - **Phase 2 (Deep Analysis)**: Instructs the LLM to parse CSVs via Python / Code Execution when available (or strictly rely on verifiable trends without fabricating decimal precision when text-only), obey every caveat in `[SENSOR_CAVEATS]`, never invent `unavailable_streams`, and organize output into 4 coaching sections (Executive Summary, Pacing/Topography/Cardio, Biomechanics/Fatigue, Actionable Coaching Plan).

#### `US-78` — Footer `LLM Prompt Export` Card UI (Below Tier 4 Only), Dual-Mode Actions (`Copy` + `Download 1 Hz`), Live Token Estimator & `Preview` / Manual-Copy Fallback Modal (Desktop `1440px` & Mobile `375px`)
- **As a** runner finishing an inspection of Tiers 1–4 on desktop or mobile,
- **I want** a clean, unobtrusive `Deep Analysis with External LLM` footer card directly below Tier 4 offering 1-click compact copy, 1-click Full 1 Hz `.txt` download, live token/row transparency, and an inspectable `Preview` / manual-copy fallback dialog,
- **So that** I can seamlessly hand off my activity to any external LLM with full confidence in privacy and token size, without cluttering the dashboard header or charts.
- **Acceptance Criteria**:
  1. **Strict Footer-Only Placement (`DashboardScreen`)**:
     - Renders as a `SliverToBoxAdapter` laboratory `SectionCard` directly below Tier 4 `SliverSplitsHeatmapTable` whenever an activity is loaded (`act != null`).
     - **Zero** button, chip, or jump-link is added to `ActivityBanner` or `TopControlBar`.
  2. **Trust Badges, Resolution Selector & Live Token Estimator**:
     - Displays the `Privacy-Safe` (`LabTheme.optimalGreen` lock pill) and `Zero Derived Metrics` badges in the card header.
     - Provides a 4-option segmented selector: `Auto ({Sec}s)` | `10s` | `30s` | `Laps Only` (defaulting to `Auto`), synced immediately to a monospace live estimate (`~{Tokens} tokens • {Rows} rows` or `~{Tokens} tokens • {Laps} laps`).
     - Automatically recomputes estimates and payloads whenever the runner switches locale (`EN`/`IT`), edits/excludes laps, changes `RunTypeMode`, or switches `RunnerProfile`.
  3. **Dual-Mode Action Bar + `Preview` & Safari/HTTP Clipboard Fallback**:
     - **Primary CTA (`Copy Compact Prompt`)**: Copies the compact prompt via `Clipboard.setData` (or web adapter), switches briefly (`~2.5 s`) to `✓ Copied` feedback + confirmation toast/snackbar showing `~{Tokens}`. If Web Clipboard API fails or is blocked (e.g., Safari/non-HTTPS), automatically opens the **`Preview` / Manual-Copy modal** with selectable text and a clear manual-copy hint so the action never fails silently.
     - **Secondary CTA (`Download Full 1 Hz (.txt)`)**: Triggers a pure client-side browser Blob download of `{sanitizedBaseName}_llm_1hz_prompt.txt` (zero new `pubspec.yaml` dependencies) accompanied by the Code Interpreter usage hint (`llm_export_download_1hz_hint`) and approximate file size.
     - **Tertiary Action (`Preview`)**: Opens a read-only monospace dialog displaying the exact active prompt (`SelectableText`), live token/row metadata, and Copy / Download / Close actions.
  4. **4-Viewport Responsive Polish (`EN` & `IT`)**:
     - **Desktop (`1440×900`)**: Compact horizontal 2-band footer card with zero clipping.
     - **Mobile (`375×812` / `390×844`)**: Clean vertical stack with full-width resolution control, `>= 44 px` Primary CTA, and wrap-safe secondary actions (`Download Full 1 Hz` + `Preview`), verified with zero RenderFlex overflows across `375×812`, `812×375`, `768×1024`, and `1440×900`.

#### `US-79` — Tri-Fixture Automated Verification, Privacy/Zero-Derived-Leak Counter-Tests, Diagnostic Prompt Evidence & Sprint 14 Golden Visual Suite (`64`–`67`)
- **As a** sports scientist (`domain-expert`) and runner (`user`) validating Sprint 14,
- **I want** 100% `EN`/`IT` localization, verified Sprint 1–13 tri-fixture invariance, programmatic privacy and zero-derived-data leak assertions across all 3 real fixtures, expanded diagnostic prompt telemetry, automated Docker unit/widget tests across all 4 viewports, and 4 Golden PNG screenshots (`64`–`67`),
- **So that** every prompt contract, caveat trigger, token budget, and responsive UI state is objectively verified before release.
- **Acceptance Criteria**:
  1. **100% Bilingual Coverage (`EN` / `IT`)**: Implements all canonical keys from [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §17.6.2 and §18.4 below with zero hardcoded untranslated strings.
  2. **Expanded Diagnostic Report (`diagnostic-report.{json,md}`)**:
     - Confirms exact Sprint 1–13 tri-fixture analytical invariance (`24915433799.zip` = `84/100`, `25271317917.zip` Active-Only = `71/100`, `25136401457.zip` = `83/100`).
     - Reports Sprint 14 prompt export telemetry across all 3 fixtures (`24915433799.zip` Auto `20s` + Full 1 Hz `9,068` rows; `25271317917.zip` both `Active`-Only `4/10` and `All Laps 10/10` confirming all `10` laps exported + `[WORKOUT_PLAN]` + Auto `10s`; `25136401457.zip` TCX Auto `10s` + dynamic RD/power omission + 4 caveats), plus explicit PASS/FAIL results for Zero-Derived-Leak and Zero-Privacy-Leak audits.
  3. **Automated Docker Test Suite (`0` `dart analyze` warnings, 100% passing)**:
     - **Pure-Dart Unit & Counter-Tests**: Zero-Derived-Leak scanner (blocking RunAnalyzer & Firstbeat derived tokens), Zero-Privacy-Leak scanner (blocking GPS lat/lon, serial numbers `3467387796`/`3630688735`/`3391373735`, BLE MAC `9D:A8:4B:84:75:C9`, ANT IDs, and `Default Runner`), Stage-1 sentinel masking (`""` never `0`/`null`), standing/recovery `0`-active-sample lap HRR preservation, all 5 `Auto` bin-width brackets + short-interval `<= 180s` guard + lap-boundary non-crossing + tail-sliver merge, `Laps Only` `[TELEMETRY]` omission, Full 1 Hz row-count & zero-smoothing invariance, dynamic all-null & zero-pause column omission, all 14 `[SENSOR_CAVEATS]` triggers, and `EN`/`IT` 2-Phase `[INSTRUCTIONS]` parity.
     - **Widget & 4-Viewport Regression Tests (`375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`)**: Zero RenderFlex overflows; verifies strict below-Tier-4 placement (zero export controls in `ActivityBanner`/`TopControlBar`), live token update across `Auto`/`10s`/`30s`/`Laps Only`, clipboard success toast & clipboard-error fallback opening Preview modal, `Download Full 1 Hz` trigger, and `EN`/`IT` switching.
  4. **Sprint 14 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/64`–`67`)**:
     - `64-sprint14-footer-llm-export-card-desktop.png` (`1440×900` — Desktop footer card below Tier 4 on `24915433799.zip` showing `Privacy-Safe` & `Zero Derived Metrics` badges, `Auto (20s)` selector, live token/row estimate, `Copy Compact Prompt`, `Download Full 1 Hz (.txt)` + hint, and `Preview` button).
     - `65-sprint14-preview-modal-and-laps-only-desktop.png` (`1440×900` — `Preview` modal open on `25271317917.zip` displaying the clean 6-section envelope `[INSTRUCTIONS]`, `[CONTEXT]`, `[SENSOR_CAVEATS]`, `[WORKOUT_PLAN]`, `[LAPS]` with all `10` laps, `ui_inc`, and Sprint 13 `run_type` provenance, confirming zero PII or derived metrics).
     - `66-sprint14-italian-tcx-footer-and-preview.png` (`1440×900` — Full Italian (`IT`) localization on `25136401457.zip` TCX verifying Italian footer card UI, Italian `[INSTRUCTIONS]` & `[SENSOR_CAVEATS]`, and compact English CSV headers dynamically omitting unavailable RD/power columns).
     - `67-sprint14-mobile-portrait-llm-export-card.png` (`390×844` — Smartphone Portrait verifying zero-overflow stacked footer card below Tier 4, segmented resolution picker, live token readout, full-width `>= 44 px` Primary CTA, and clean secondary actions).

---

### 18.4 Sprint 14 Bilingual Copy Keys (`en` / `it`)

Implements 100% of the canonical localization keys defined in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §17.6.2 (`llm_export_card_title` through `llm_export_zero_derived_badge`), plus the following supplementary Preview / fallback UI keys:

| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `llm_export_card_title` | `Deep Analysis with External LLM` | `Analisi Approfondita con LLM Esterno` |
| `llm_export_card_subtitle` | `Unbiased raw telemetry, all laps & sensor caveats — privacy-safe & token-optimized` | `Telemetria grezza imparziale, tutti i lap e note sensori — privacy-safe e ottimizzato per token` |
| `llm_export_resolution_label` | `Telemetry Granularity` | `Granularità Telemetria` |
| `llm_export_res_auto` | `Auto ({Sec}s)` | `Auto ({Sec}s)` |
| `llm_export_res_10s` | `10s` | `10s` |
| `llm_export_res_30s` | `30s` | `30s` |
| `llm_export_res_laps_only` | `Laps Only` | `Solo Lap` |
| `llm_export_tokens_est` | `~{Tokens} tokens • {Rows} rows` | `~{Tokens} token • {Rows} righe` |
| `llm_export_tokens_laps_only` | `~{Tokens} tokens • {Laps} laps` | `~{Tokens} token • {Laps} lap` |
| `llm_export_copy_btn` | `Copy Compact Prompt` | `Copia Prompt Compatto` |
| `llm_export_copied_btn` | `Copied!` | `Copiato!` |
| `llm_export_copied_toast` | `Prompt copied to clipboard (~{Tokens} tokens)` | `Prompt copiato negli appunti (~{Tokens} token)` |
| `llm_export_download_1hz_btn` | `Download Full 1 Hz (.txt)` | `Scarica Completo 1 Hz (.txt)` |
| `llm_export_download_1hz_hint` | `Best for attaching to ChatGPT / Claude / Gemini Code Interpreter` | `Ideale da allegare a ChatGPT / Claude / Gemini con Code Interpreter` |
| `llm_export_privacy_badge` | `Privacy-Safe (No GPS coords, IDs, or name)` | `Privacy-Safe (Senza coordinate GPS, ID o nome)` |
| `llm_export_zero_derived_badge` | `Zero Derived Metrics` | `Zero Dati Derivati` |
| `llm_export_preview_btn` | `Preview` | `Anteprima` |
| `llm_export_preview_title` | `LLM Prompt Preview` | `Anteprima Prompt LLM` |
| `llm_export_clipboard_fallback_hint` | `Automatic clipboard copy was blocked by the browser. Select and copy the prompt manually below.` | `La copia automatica negli appunti è stata bloccata dal browser. Seleziona e copia manualmente il prompt qui sotto.` |
| `llm_export_close_btn` | `Close` | `Chiudi` |


---

## 19. Sprint 15 (`RunAnalyzer v1.14`) — Smart Lap Division (`Single Lap` & 1-Click `Split by Grade`), Universal Terrain Slope Tags & Hip-Driven vs. Leg-Driven Propulsion Analysis

Following Client discovery (`docs/01-product/feedback-log.md`, `CONFIRMED_FOR_SPRINT_15`) and the Sports-Science & Mathematical Specification ([`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §18), **Sprint 15 (`v1.14`)** adds two major analytical and ergonomic capabilities:
1. **Smart Lap Division inside the Lap, Phase & Map Editor Modal**: **`Single Lap`** (Blank Canvas collapse into 1 full-run lap) and **1-Click `Split by Grade`** (distance-domain macro-slope segmentation with Schmitt-trigger hysteresis and non-destructive indoor/flat-course guards), accompanied by universal font-safe **Terrain Slope Tags** (`Climb` / `Flat` / `Descent`).
2. **Hip-Driven vs. Leg-Driven Running Propulsion Analysis ("Corsa d'Anca" vs. "Corsa di Gamba")**: a transparent, speed-, anthropometry-, and grade-compensated 5-factor biomechanical likelihood model (`Hip % / Leg %`, summing to `100%`) surfaced cohesively across **Tier 3 (New Chart 8)**, **Tier 2 Chart 1 (15th Track Chip — 30 s rolling)**, and **Tier 4 (`HIP/LEG` compact column)** — while strictly preserving **100% Sprint 1–14 Tier 1 Biomechanical Health Score (`84/100`, `71/100`, `83/100`) and Virtual Running Coach invariance**.

---

### 19.1 Functional & UX Vision (Sprint 15)

1. **Upgraded Lap Editor Toolbar & Smart Lap Generators (`LapPhaseMapEditorModal`, `LapEditorDraftController`, `LapEditorService`)**:
   - **2-Row Desktop Sticky Header (Zero Crowding at `1024–1180 px`) & Clean Mobile Wrap (`375 px`)**:
     - **Row 1**: Phase Filter Chips (`Warm-Up`, `Active`, `Rest`, `Cool-Down`, `Unstructured`).
     - **Row 2**: Compact **`Laps:`** (`Lap:`) lap-structure generator strip — **`FIT Laps` / `TCX Laps`**, **`Auto 1 km`**, **`Single Lap`** (`Lap Unico`, `Icons.layers_clear_outlined`), and **`Split by Grade`** (`Lap per Pendenza`, `Icons.terrain_outlined`) — followed by existing conditional quick-filter buttons (`Active Only`, `All Laps`, `Reset Lap Types (Auto)`).
   - **1-Click Smart Default (`Balanced`) & Atomic Draft Safety**:
     - Both new generators mutate **only** the modal's local draft immediately (setting `LapSource.custom`, `manualRunType = null`, all-included `PhaseFilterGroup.unstructured`, and marking `_draft.isDirty = true`), remaining 100% reversible via **`Cancel`**, **`FIT Laps`**, or **`Auto 1 km`** until **`Apply Changes`** is pressed.
     - **`Single Lap`** disables cleanly (with tooltip `"Already a single full-run lap"`) when the draft already consists of 1 full-run unstructured lap with no exclusions.
     - **`Split by Grade`** disables cleanly (`opacity: 0.42`) on indoor/altitude-less runs (`!hasValidElevationStream`), preserves existing draft laps untouched on flat outdoor courses (`Δz_raw < 8.0 m` or `0` qualifying slope transitions) while showing a non-blocking inline info banner, and on successful split auto-ensures the **Elevation** layer is visible on `LapEditorTrack` with a concise summary notice (`"Created N terrain-grade laps"`).
   - **Universal Font-Safe Terrain Slope Tags (`LapTerrainCategory`)**:
     - Dynamically classifies every lap from `avgGradePercent` (`>= +1.5%` Climb, `<= -1.5%` Descent, otherwise Flat; `null` when elevation is absent).
     - Enforces a strict **Font-Safety Contract (zero missing-glyph `▯` boxes)**: Material `Icon` widgets (`Icons.trending_up` Amber `#F59E0B`, `Icons.trending_flat` Slate `#94A3B8`, `Icons.trending_down` Sky `#38BDF8`) in Flutter Widget UI (`LapActionBottomSheet`, `LapInspectorHeader`, Chart 8 hover readout), and pure ASCII (`+`/`=`/`-` or localized words `Climb`/`Flat`/`Descent`, `Salita`/`Piano`/`Discesa`) inside `CustomPainter` / `TextPainter` canvases.

2. **Multi-Tier Hip-Driven vs. Leg-Driven Propulsion Suite (Zero Tier 1 / Coach Churn)**:
   - **Primary Home — `TIER 3 • CHART 8` (`HipVsLegPropulsionChart`)**:
     - Positioned inside Tier 3 immediately adjacent to per-lap biomechanical bar charts **Chart 3 (`GaitDutyRibbonChart`)** and **Chart 4 (`GctAsymmetryChart`)** (preserving all existing Chart 1–7B badges and numbering).
     - **Top Run-Wide Summary Split Bar**: Horizontal 100% split bar showing active-time-weighted `Hip-Driven {X}%` (Teal `#14B8A6`) vs. `Leg-Driven {Y}%` (Amber `#F59E0B`), dominant pattern bias pill (`Hip-Driven` / `Balanced / Hybrid` / `Leg-Driven`), and `PropulsionConfidence` badge (`High Confidence` or `Estimated — Wrist RD`).
     - **Per-Lap 100% Stacked Columns**: Fixed `0–100%` Y-axis with dashed `50%` equilibrium midline, full-run `L*` numbering, `║` discontinuity seams across excluded gaps, unified `1.0×–10.0×` 1D zoom & pan (`ChartZoomToolbar`), standing/zero-RD `N/A` slot, interactive `ChartHoverReadout` revealing `Lap`, `Terrain` icon/label, exact `Hip X% / Leg Y%`, **Top 2–3 Biomechanical Drivers** (§18.3.4), and steep-slope note (`|g| > 8%`), plus a transparent kinematic-proxy footer & `?` Reading Guide. Renders `TelemetryUnavailableCard` on TCX/no-RD activities.
   - **Time-Series Explorer — `TIER 2 • CHART 1` Track #15 (`ExplorerMetric.hipDrivePercent`)**:
     - Single complementary track chip **`Hip Drive %`** (`Spinta Anca %`, Teal `#14B8A6`) appended to the Biomechanics & Spring-Mass chip group — never adding a redundant mirror `Leg Drive %` chip.
     - Plots the 30-second block-clamped rolling `smoothedHipDrivePercent` (`>= 5` valid active RD samples) on a fixed `[0%, 100%]` Y-axis with a dashed `50.0%` equilibrium line, seamlessly pairing via Sprint 12 Max-2 FIFO & Dual-Axis with `Grade`, `Pace`, `GAP`, `Heart Rate`, `Cadence`, or `Leg Stiffness`. Live scrub readout shows both sides (`Hip 71% / Leg 29%` — `Anca 71% / Gamba 29%`); disabled on TCX/no-RD files.
   - **Lap Heatmap Table — `TIER 4` Compact `HIP/LEG` (`ANCA/GAMBA`) Column**:
     - Placed directly after `ORI` (column #19 single-session / #20 per-lap mode) in lock-step sync with the Sprint 11 sticky header.
     - Displays compact monospace `68% H` / `66% L` (`68% A` / `66% G`) with subtle non-punitive informational tinting (Teal `>= 58%`, Neutral `42–58%`, Amber `<= 42%` — never red `Action Needed`), muted `—` on standing/no-RD laps, cell tooltip showing full `Hip/Leg` breakdown + top drivers, and a complete 3-section `ⓘ` scientific header tooltip.
   - **Strict Tier 1 & Virtual Coach Invariance**:
     - **NO** Tier 1 KPI card, executive bar, Health Pillar weight change, or Virtual Running Coach rule addition.

---

### 19.2 Sprint 15 Prioritized Backlog Summary (`US-80` – `US-84`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :---: |
| `US-80` | **Smart Lap Division Engine (`Single Lap` Blank Canvas & `Split by Grade` Macro-Slope FSM + Indoor/Flat-Course Guards) & Universal `LapTerrainCategory`** | `P0 - Critical` | `READY` |
| `US-81` | **Lap Editor Modal Toolbar Upgrade (Row 1 Phase Chips + Row 2 Lap Generators `FIT/TCX` / `Auto 1 km` / `Single Lap` / `Split by Grade` + Quick Filters), Inline Feedback Banner & Font-Safe Terrain Slope Tags** | `P0 - Critical` | `READY` |
| `US-82` | **Pure-Dart Hip-Driven vs. Leg-Driven Propulsion Engine (§18.3 5-Factor Grade-Compensated Logistic Model, Driver Attribution, 30s Rolling Track & Sensor Confidence Tiers)** | `P0 - Critical` | `READY` |
| `US-83` | **Multi-Tier Visualization Suite — Tier 3 Chart 8 (`HipVsLegPropulsionChart`), Tier 2 Chart 1 Track #15 (`Hip Drive %`) & Tier 4 Compact `HIP/LEG` Column (Strict Tier 1 & Coach Invariance)** | `P0 - Critical` | `READY` |
| `US-84` | **Sprint 15 Bilingual Localization (`EN`/`IT`), Tri-Fixture Invariance & Sprint 15 Diagnostic Audit, Automated 4-Viewport Docker Test Suite & Golden Visual Evidence (`68`–`72`)** | `P0 - Critical` | `READY` |

---

### 19.3 Detailed User Stories & Acceptance Criteria (`US-80` – `US-84`)

#### `US-80` — Smart Lap Division Engine (`Single Lap` Blank Canvas & `Split by Grade` Macro-Slope FSM + Indoor/Flat-Course Guards) & Universal `LapTerrainCategory`
- **As a** runner customizing laps on hilly or unstructured routes inside the Lap Editor,
- **I want** deterministic pure-Dart operations to collapse all laps into a single full-run blank canvas (`Single Lap`), automatically segment the course into meaningful climbs, flats, and descents (`Split by Grade`) without fragmenting on tiny road ripples, and classify every lap's terrain slope dynamically,
- **So that** I can either build custom splits from scratch or isolate every hill and downhill in one click without destroying flat-course or indoor workouts.
- **Acceptance Criteria**:
  1. **`Single Lap` ("Blank Canvas") Collapse (`LapEditorService`, §18.1)**:
     - Emits exactly `1` `EditableLap` (`lapIndex: 1`, `startDistanceM: 0.0`, `endDistanceM: rawTotalDistanceM`, `phase: LapPhase.unknown` / `PhaseFilterGroup.unstructured`, `isPhaseManuallyEdited: false`, `manualRunType: null`).
     - Preserves total distance conservation (`±0.01 m`), enforces `isIncluded == true` (all-included filter state), sets `LapSource.custom`, and acts idempotently when already a single full-run unstructured lap.
  2. **Distance-Domain Macro-Slope Auto-Lapping (`Split by Grade`, §18.2.1–§18.2.3)**:
     - Builds clean strictly-increasing elevation-distance profile $\mathcal{E}$ from `fullCleaned` finite altitude points (averaging duplicate-distance points), resamples onto a uniform `10.0 m` spatial grid, and computes centered macro-slope $g_{\text{macro}}(d_j)$ over window `W = 100.0 m` (`h = 50.0 m`, min span `>= 20.0 m`, clamped `[-30%, +30%]`).
     - Runs the 3-state Schmitt-Trigger hysteresis FSM (`Balanced` default: enter `±2.0%`, exit `±1.0%`, allowing direct crest/valley transitions).
     - Executes the exact 4-pass post-processing pipeline in order: **Pass 1** Brief-Bench Bridging (`< 150.0 m` flat between same-sign slopes), **Pass 2** Sub-Threshold Bump Absorption (`D < 250.0 m` OR `|\Delta z_net| < 6.0 m` relabeled `flat`), **Pass 3** Second Brief-Bench Bridging (`< 150.0 m`), and **Pass 4** Boundary Tail Sliver Merge (`< 150.0 m` leading/trailing slivers) + hard `50.0 m` minimum lap floor.
     - Emits contiguous `EditableLap` segments with `phase: LapPhase.unknown` (`PhaseFilterGroup.unstructured`), `manualRunType: null`, `LapSource.custom`, exact total distance conservation (`±0.01 m`), and every lap `>= 50.0 m`.
  3. **Indoor & Non-Destructive Flat-Course Guards (§18.2.4)**:
     - Reuses `hasValidElevationStream` (`>= 2` finite non-null altitude samples); rejects indoor/altitude-less runs cleanly.
     - Triggers non-destructive Flat-Course Guard whenever $\Delta z_{\text{raw}} < 8.0\text{ m}$ OR the 4-pass pipeline yields `<= 1` segment (`0` qualifying transitions), returning a typed status result (`flatCourseNoTransitions`) and leaving existing draft laps completely untouched.
  4. **Universal Dynamic `LapTerrainCategory` (§18.2.5)**:
     - Defines `enum LapTerrainCategory { climb, flat, descent }` evaluated dynamically from `avgGradePercent` on every lap (`>= +1.5%` → `climb`, `<= -1.5%` → `descent`, `(-1.5%, +1.5%)` → `flat`, `null` when elevation stream or grade is unavailable).
  5. **Strict Pure-Dart Isolation**: `0` Flutter imports in `lib/domain/`.

#### `US-81` — Lap Editor Modal Toolbar Upgrade (Row 1 Phase Chips + Row 2 Lap Generators `FIT/TCX` / `Auto 1 km` / `Single Lap` / `Split by Grade` + Quick Filters), Inline Feedback Banner & Font-Safe Terrain Slope Tags
- **As a** runner editing laps on desktop (`1440 px`) or smartphone (`375 px`),
- **I want** clean, accessible **`Single Lap`** and **`Split by Grade`** buttons right next to `FIT/TCX Laps` and `Auto 1 km`, clear inline non-blocking feedback when a flat course has no hills or after terrain laps are created, and crisp font-safe Terrain Slope Tags on every lap,
- **So that** lap restructuring is fast, reversible, visually aligned with the elevation profile, and free of toolbar crowding or missing-glyph characters.
- **Acceptance Criteria**:
  1. **2-Row Responsive Toolbar Layout (`LapPhaseMapEditorModal`)**:
     - On desktop (`isDesktopWorkspace`), separates **Row 1** (`phase_filter_chips_bar`) above **Row 2** (`Laps:` generator group: `FIT/TCX Laps`, `Auto 1 km`, `Single Lap`, `Split by Grade`, followed by conditional `Active Only`, `All Laps`, `Reset Lap Types (Auto)`) so adding the 2 new buttons never squeezes phase chips at `1024–1180 px`.
     - On mobile/compact (`375×812` / `390×844`), stacks cleanly in `_buildCompactBody` with `>= 32–36 px` touch targets and zero text clipping or RenderFlex overflow in `EN` and `IT`.
  2. **Button States, Draft Reversibility & Elevation-First Sync (`LapEditorDraftController` & `LapEditorTrack`)**:
     - Both actions update only local modal draft state (activating the `Unsaved changes` amber badge, reverting cleanly on `Cancel`, and committing only on `Apply Changes`).
     - `Single Lap` (`lap_modal_clear_all_btn`) is disabled with localized tooltip when the draft is already 1 unstructured full-run lap with no exclusions.
     - `Split by Grade` (`lap_modal_auto_grade_btn`) is visually disabled (`opacity: 0.42`) with localized tooltip on indoor/no-elevation activities.
     - Upon successful `Split by Grade`, automatically ensures the `Elevation` trace toggle on `LapEditorTrack` is enabled so the runner immediately sees lap boundaries aligned with climbs and descents.
  3. **Non-Blocking Inline Info Feedback Banner**:
     - Adds a dismissible informational banner slot inside `LapPhaseMapEditorModal` (distinct cyan/amber info styling alongside the existing red guardrail banner) displaying:
       - Flat-course notice (`lap_editor_auto_grade_flat_notice`) when `Split by Grade` leaves draft laps unchanged on flat routes (`25271317917.zip`, `25136401457.zip`);
       - Applied confirmation (`lap_editor_auto_grade_applied`, e.g., `"Created N terrain-grade laps"`) when terrain segmentation succeeds (`24915433799.zip`).
  4. **Universal Font-Safe Terrain Slope Tags (§18.2.5)**:
     - Displays `Climb` / `Flat` / `Descent` (`Salita` / `Piano` / `Discesa`) badges in `LapActionBottomSheet`, `LapInspectorHeader`, and Chart 8 hover readouts strictly using native Material `Icon` widgets (`Icons.trending_up` `#F59E0B`, `Icons.trending_flat` `#94A3B8`, `Icons.trending_down` `#38BDF8`) — never raw Unicode arrows (`↗`, `↘`, `→`).
     - Any terrain cues rendered inside `CustomPainter` / `TextPainter` canvases use strictly verified ASCII characters or localized words (`0` missing-glyph `▯` boxes in headless Docker PNGs).

#### `US-82` — Pure-Dart Hip-Driven vs. Leg-Driven Propulsion Engine (§18.3 5-Factor Grade-Compensated Logistic Model, Driver Attribution, 30s Rolling Track & Sensor Confidence Tiers)
- **As a** runner analyzing whether my mechanics rely more on proximal posterior-chain hip propulsion or anterior leg-driven braking/bounce,
- **I want** a rigorously calibrated, grade- and speed-compensated pure-Dart propulsion engine that computes per-lap and 30-second rolling `Hip % / Leg %` probabilities, identifies the top 2–3 contributing biomechanical factors per lap, and strictly honors Running Dynamics sensor availability and confidence tiers,
- **So that** uphill runs are never unfairly penalized as leg-driven, TCX files never fabricate fake probabilities, and every percentage is transparently explained.
- **Acceptance Criteria**:
  1. **Sensor Eligibility & `PropulsionConfidence` Tiers (§18.3.1)**:
     - Defines `enum PropulsionConfidence { high, estimatedWrist, unavailable }` and `enum PropulsionPatternBias { hipDriven, balanced, legDriven }`.
     - Tier 1 (Pelvic RD Pod), Tier 2 (Thoracic HRM-Pro/Run/Fit), and Tier 3 (Stryd Footpod) with valid GCT + VO + Cadence + Speed $\implies$ `PropulsionConfidence.high`.
     - Tier 4 (Wrist-Only RD) or `assumedUnknownFallback` with valid GCT + VO + Cadence + Speed $\implies$ `PropulsionConfidence.estimatedWrist`.
     - Missing `stanceTimeMs` OR missing `verticalOscillationMm` (e.g., `25136401457.zip` TCX) $\implies$ `PropulsionConfidence.unavailable` returning `null` everywhere (never inferred from Cadence alone).
  2. **Exact 5-Factor Standardized Logistic Equations (§18.3.2–§18.3.3)**:
     - Implements uphill grade credit $g_+ = \max(0.0, \min(g, 10.0) - 1.5)$ and all 5 signed factor scores $s_1 \dots s_5 \in [-2.0, +2.0]$ (`s_1` ORI braking compactness `w=0.30`; `s_2` VR/VO horizontal projection `w=0.25`; `s_3` mass-normalized leg stiffness `w=0.20`; `s_4` GCT/DF stance crispness `w=0.15`; optional `s_5` `RE_GAP` propulsion effectiveness `w=0.10` with Stryd `0.94` vs. Garmin `0.73` neutral).
     - Applies 4-factor renormalization when Power/`RE_GAP` is absent (`[0.3333, 0.2778, 0.2222, 0.1667, 0.0000]`), Steep-Slope Guard (`|g| > 8.0%` $\implies w'_3 = 0.07$ pre-normalization and `isSteepSlopeContext = true`), calibrated logistic curve $P_{\text{hip}} = \text{clamp}(100 / (1 + e^{-1.40 \cdot z_{\text{hip}}}), 5.0, 95.0)$, $P_{\text{leg}} = 100.0 - P_{\text{hip}}$, and pattern thresholds (`>= 58.0%` `hipDriven`, `<= 42.0%` `legDriven`, `42.0–58.0%` `balanced`).
  3. **Per-Lap Evaluation, Active-Time-Weighted Session Aggregate & Top 2–3 Driver Attribution (§18.3.3–§18.3.4)**:
     - Evaluates each included lap directly from its active `SplitSummary` aggregates when `activeRdSampleCount >= 5` (otherwise `null`), and computes active-time-weighted session $\overline{P}_{\text{hip}} / \overline{P}_{\text{leg}}$ across evaluated included laps.
     - Computes signed weighted contributions $c_j = \hat{w}_j \cdot s_j$, sorts descending by $|c_j|$ (tie-break by factor index `1..5`), selects factors with $|c_j| \ge 0.04$ (ensuring min `2`, max `3` drivers), and outputs structured driver models (`factor`, `direction`, `observedValue`, `contribution`) ready for `EN`/`IT` diagnostic tags.
  4. **30-Second Block-Clamped Rolling `smoothedHipDrivePercent` (§18.3.5)**:
     - Computes raw sample $P_{\text{hip},i}$ on active running samples with complete RD inputs and applies a centered 30-second rolling mean (`|t_q - t_i| <= 15.0 s`) strictly clamped within `segmentId` boundaries (`0` cross-gap bleed), emitting `null` whenever `< 5` valid active RD samples fall in the window.
  5. **Strict Pure-Dart Isolation & Zero Tier 1/Coach Side Effects**: `0` Flutter imports in `lib/domain/`; `HealthPillarScores` and `VirtualRunningCoach` remain 100% untouched.

#### `US-83` — Multi-Tier Visualization Suite — Tier 3 Chart 8 (`HipVsLegPropulsionChart`), Tier 2 Chart 1 Track #15 (`Hip Drive %`) & Tier 4 Compact `HIP/LEG` Column (Strict Tier 1 & Coach Invariance)
- **As a** runner inspecting my propulsion mechanics across the whole run, second-by-second against terrain/fatigue, and lap-by-lap in the splits table,
- **I want** a dedicated per-lap 100% stacked column chart in Tier 3 (`Chart 8`), a 15th `Hip Drive %` track chip in Tier 2 (`Chart 1`), and a compact `HIP/LEG` column in Tier 4 (`SplitsHeatmapTable`) — without cluttering Tier 1 or altering my Health Score or Virtual Coach,
- **So that** I can seamlessly cross-reference my hip-vs-leg running style across every analytical lens.
- **Acceptance Criteria**:
  1. **`TIER 3 • CHART 8` (`HipVsLegPropulsionChart`, §18.3.6)**:
     - Placed inside Tier 3 (`DashboardScreen`) immediately adjacent to per-lap Charts 3 (`GaitDutyRibbonChart`) and 4 (`GctAsymmetryChart`), badged **`TIER 3 • CHART 8`** (preserving Chart 1–7B numbering intact).
     - Renders the top run-wide 100% horizontal split bar (`Hip-Driven {X}%` Teal `#14B8A6` vs. `Leg-Driven {Y}%` Amber `#F59E0B`), pattern bias pill, and `PropulsionConfidence` badge (`High Confidence` / `Estimated — Wrist RD`).
     - Renders per-lap 100% stacked vertical columns (`0–100%` Y-axis, dashed `50%` equilibrium midline, Teal bottom = Hip %, Amber top = Leg %), full-run `L*` labels, `║` discontinuity seams across excluded laps, unified `1.0×–10.0×` 1D zoom/pan (`ChartZoomToolbar`, `Ctrl/⌘ + Scroll`, pinch, drag-pan), and muted `N/A` slot for standing/zero-RD laps.
     - Interactive hover/tap `ChartHoverReadout` displays `Lap {k}`, font-safe `Terrain` icon/label + avg grade (when available), `Hip {X}% / Leg {Y}%`, pattern bias, **Top 2–3 Biomechanical Drivers** with physical values, and steep-slope note when `|g| > 8%`.
     - Displays the transparent kinematic-proxy disclaimer footer and complete bilingual `?` Reading Guide (`ChartReadingGuideBuilder`).
     - On TCX / no-RD activities (`25136401457.zip`), renders `TelemetryUnavailableCard` (`propulsion_no_rd_msg`).
  2. **`TIER 2 • CHART 1` Track #15 (`ExplorerMetric.hipDrivePercent`, §18.3.5)**:
     - Adds **`Hip Drive %`** (`Spinta Anca %`, Teal `#14B8A6`) as the 15th individual toggleable chip at the end of the Biomechanics & Spring-Mass group (single-track economy; no mirror `Leg Drive %` chip).
     - Uses fixed `[0.0%, 100.0%]` Y-axis bounds with a dashed `50.0%` equilibrium reference line in `#14B8A6` (`showSymmetryRef50`), working seamlessly with Sprint 12 Max-2 FIFO and Smart Dual-Axis alongside any other track (e.g., `Hip Drive % + Grade`, `Hip Drive % + Heart Rate`).
     - Live scrub readout strip formats both sides cleanly: `Hip {X}% / Leg {Y}%` (`Anca {X}% / Gamba {Y}%`).
     - Disabled (`opacity: 0.38`) with unavailable sensor tooltip on TCX / no-RD activities.
  3. **`TIER 4` (`SplitsHeatmapTable` & `SliverSplitsHeatmapTable`) Compact `HIP/LEG` Column (§18.3.6)**:
     - Added directly after `ORI` (column #19 single-session / #20 per-lap mode) in lock-step synchronization with the Sprint 11 sticky header and horizontal scroll.
     - Renders compact monospace `{X}% H` / `{Y}% L` (`{X}% A` / `{Y}% G`) with non-punitive informational tinting (Teal `~12%` alpha `>= 58%`, neutral transparent `42–58%`, Amber `~12%` alpha `<= 42%` — never red), muted `—` on standing rest or no-RD laps, cell hover tooltip showing full `Hip X% / Leg Y%` + top drivers, and complete 3-section `ⓘ` sticky header tooltip.
  4. **Strict Tier 1 & Virtual Coach Invariance**:
     - `HealthScorePanel`, `KpiCardsGrid` (exact 4×4 = 16 cards), and `VirtualCoachPanel` render with **zero** additions or behavioral changes.

#### `US-84` — Sprint 15 Bilingual Localization (`EN`/`IT`), Tri-Fixture Invariance & Sprint 15 Diagnostic Audit, Automated 4-Viewport Docker Test Suite & Golden Visual Evidence (`68`–`72`)
- **As a** sports scientist (`domain-expert`) and runner (`user`) validating Sprint 15,
- **I want** 100% `EN`/`IT` localization, verified Sprint 1–14 tri-fixture score & coach invariance, an expanded Sprint 15 diagnostic audit, comprehensive pure-Dart synthetic counter-tests and 4-viewport Docker widget tests, and 5 Golden PNG screenshots (`68`–`72`),
- **So that** every algorithm guard, propulsion formula, chart interaction, and responsive layout is verified with zero missing glyphs or regressions before sign-off.
- **Acceptance Criteria**:
  1. **100% Bilingual Coverage (`EN` / `IT`)**: Implements all canonical keys from [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §18.4.2 and §19.4 below with zero hardcoded untranslated strings.
  2. **Expanded Diagnostic Report (`diagnostic-report.{json,md}`)**:
     - Confirms exact Sprint 1–14 tri-fixture Tier 1 & Coach invariance: `24915433799.zip` (**`84/100`**, `0` prescriptions), `25271317917.zip` `Active`-Only (**`71/100`**), `25136401457.zip` (**`83/100`**, `2/4` pillars).
     - Audits Feature 1 (`Single Lap` collapse & `Split by Grade` terrain lap count, conservation error, terrain tags on `24915433799.zip`, plus non-destructive Flat-Course Guard on `25271317917.zip` & `25136401457.zip`).
     - Audits Feature 2 across all 3 fixtures: `24915433799.zip` (session mean `~60–68% Hip`, cold-start L1–2 vs. settled L16–24 vs. non-penalized uphill L8, Track #15 valid 30 s points), `25271317917.zip` `Active`-Only (`L2, L4, L6, L8` overstriding shift in L4/L6 + L8 recovery), and `25136401457.zip` TCX (`null` / `unavailable` across all surfaces).
  3. **Automated Docker Test Suite (`0` `dart analyze` warnings, 100% passing)**:
     - **Pure-Dart Unit & Counter-Tests (§18.4.1)**: `Single Lap` collapse & idempotence; `Split by Grade` synthetic sawtooth/brief-bench `< 150 m` bridging, `< 250 m` / `< 6 m` bump absorption, `< 150 m` tail sliver merge, `50 m` floor, indoor null-elevation guard, flat-course non-destructive guard; dynamic `LapTerrainCategory`; Grade Confounder counter-test (`0%` vs `+4.0%` uphill `|ΔP_hip| <= 5 pp`); No-Power 4-factor renormalization; Steep-Slope `> 8%` guard (`w'_3 = 0.07`, `isSteepSlopeContext = true`); Wrist-Only RD `estimatedWrist` tier; TCX no-RD strict `null`; 30 s block-clamped rolling `segmentId` isolation & `>= 5` sample guard; deterministic Top 2–3 driver ranking.
     - **Widget & 4-Viewport Regression Tests (`375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`)**: Zero RenderFlex overflows; verifies 2-row Lap Editor toolbar, `Single Lap` & `Split by Grade` draft mutation + `Cancel` reversibility + flat-course info banner + indoor disabled state; Chart 8 stacked columns, `50%` midline, `║` discontinuity seams, zoom, hover drivers, and TCX `TelemetryUnavailableCard`; Chart 1 15-chip bar (`Hip Drive %` pairing with `Grade`/`HR`, `50%` line, scrub readout, TCX disabled chip); Tier 4 sticky `HIP/LEG` column sync & non-punitive tinting; strict Tier 1 invariance.
  4. **Sprint 15 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/68`–`72`)**:
     - `68-sprint15-lap-editor-auto-grade-and-single-lap-desktop.png` (`1440×900` — `LapPhaseMapEditorModal` on `24915433799.zip` after 1-click `Split by Grade`, showing 2-row sticky toolbar with `Single Lap` & `Split by Grade`, inline confirmation banner, elevation-aligned terrain lap pins, and font-safe `Climb`/`Flat`/`Descent` Material icon badges).
     - `69-sprint15-tier3-chart8-hip-vs-leg-and-drivers-desktop.png` (`1440×900` — `TIER 3 • CHART 8` (`HipVsLegPropulsionChart`) on `24915433799.zip` and/or `25271317917.zip` `Active`-Only showing top run-wide Teal/Amber summary bar + confidence chip, per-lap 100% stacked columns with `50%` midline & `║` discontinuity seams, interactive hover readout with Top 2–3 drivers & terrain tag, and kinematic-proxy disclaimer).
     - `70-sprint15-chart1-hip-drive-track-and-tier4-col-desktop.png` (`1440×900` — Tier 2 Chart 1 with 15th track chip `Hip Drive %` paired via Dual-Axis against `Grade` showing `0–100%` axis, dashed `50%` line, and `Hip X% / Leg Y%` scrub readout, plus Tier 4 `SplitsHeatmapTable` scrolled to show sticky `HIP/LEG` column directly after `ORI` with non-punitive Teal/Neutral/Amber tinting & `ⓘ` tooltip).
     - `71-sprint15-italian-tcx-guards-and-flat-notice-desktop.png` (`1440×900` — Full Italian (`IT`) localization on `25136401457.zip` TCX verifying Chart 8 `TelemetryUnavailableCard`, disabled `Spinta Anca %` chip in Chart 1, muted `—` `ANCA/GAMBA` column in Tier 4, and Lap Editor `Lap per Pendenza` non-destructive flat-course inline notice — zero missing-glyph `▯` boxes).
     - `72-sprint15-mobile-portrait-lap-editor-and-chart8.png` (`390×844` — Smartphone Portrait verifying zero-overflow stacked Lap Editor smart buttons + terrain tags, responsive Chart 8 stacked bars + wrap-safe driver readout, and 15-chip Chart 1 bar).

---

### 19.4 Sprint 15 Bilingual Copy Keys (`en` / `it`)

Implements 100% of the canonical localization keys defined in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §18.4.2 (`lap_editor_clear_all_btn` through `propulsion_no_rd_msg`), plus the following supplementary UI & Chart 8 / Tier 4 keys:

| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `lap_modal_laps_section_label` | `Laps` | `Lap` |
| `lap_editor_clear_all_btn` | `Single Lap` | `Lap Unico` |
| `lap_editor_clear_all_tooltip` | `Collapse all laps into 1 full-run lap (blank canvas)` | `Unisci tutti i lap in 1 lap unico (tela bianca)` |
| `lap_editor_already_single_lap_tooltip` | `Already a single full-run lap` | `Già un singolo lap sull'intera corsa` |
| `lap_editor_auto_grade_btn` | `Split by Grade` | `Lap per Pendenza` |
| `lap_editor_auto_grade_tooltip` | `Auto-split laps on significant climbs, flats & descents (±2% / 250m / 6m)` | `Dividi automaticamente su salite, tratti piani e discese significative (±2% / 250m / 6m)` |
| `lap_editor_auto_grade_no_elevation_tooltip` | `No Elevation Data (Indoor / Treadmill)` | `Nessun Dato Altimetrico (Indoor / Tapis Roulant)` |
| `lap_editor_auto_grade_flat_notice` | `No significant terrain grade variations detected (Flat course)` | `Nessuna variazione significativa di pendenza rilevata (Percorso pianeggiante)` |
| `lap_editor_auto_grade_applied` | `Created {Count} terrain-grade laps` | `Creati {Count} lap in base alla pendenza` |
| `terrain_tag_climb` | `Climb` | `Salita` |
| `terrain_tag_flat` | `Flat` | `Piano` |
| `terrain_tag_descent` | `Descent` | `Discesa` |
| `propulsion_chart_title` | `Hip-Driven vs. Leg-Driven Propulsion` | `Corsa d'Anca vs. Corsa di Gamba` |
| `propulsion_chart_subtitle` | `Per-lap grade-compensated biomechanical propulsion pattern likelihood (Hip % vs. Leg %)` | `Stima per lap del pattern di propulsione compensata per pendenza (% Anca vs. % Gamba)` |
| `propulsion_hip_label` | `Hip-Driven` | `Corsa d'Anca` |
| `propulsion_leg_label` | `Leg-Driven` | `Corsa di Gamba` |
| `propulsion_balanced_label` | `Balanced / Hybrid` | `Bilanciata / Mista` |
| `propulsion_hip_short` | `H` | `A` |
| `propulsion_leg_short` | `L` | `G` |
| `propulsion_confidence_high` | `High Confidence (CoM / RD Sensor)` | `Alta Affidabilità (Sensore RD)` |
| `propulsion_confidence_wrist` | `Estimated (Wrist RD)` | `Stimato (RD da Polso)` |
| `propulsion_disclaimer` | `Biomechanical likelihood estimated from Running Dynamics kinematics (not direct EMG or 3D joint angles).` | `Stima biomeccanica basata sulla cinematica Running Dynamics (non EMG diretta o analisi 3D).` |
| `propulsion_steep_slope_note` | `Steep slope (>8%): terrain mechanics dominate` | `Pendenza elevata (>8%): prevale la meccanica del terreno` |
| `propulsion_drivers_heading` | `Key Biomechanical Drivers` | `Fattori Biomeccanici Principali` |
| `explorer_track_hip_drive` | `Hip Drive %` | `Spinta Anca %` |
| `tier4_col_hip_leg` | `HIP/LEG` | `ANCA/GAMBA` |
| `propulsion_no_rd_msg` | `Requires Running Dynamics Sensor (GCT & Vertical Oscillation)` | `Richiede Sensore Running Dynamics (TCS e Oscillazione Verticale)` |

---

### 19.5 Post-Sprint 15 UX Invariants & Tier 4 Refinements

1. **Zero-Flicker Chart Interaction Standard (Global UX Invariant)**:
   - Interactive hover, scrub, and tap readouts across **all** charts (Tier 2, Tier 3, and Lap Inspector) **must never** cause vertical layout shifts of the plot canvas or pointer enter/exit flickering.
   - Above-canvas readout bars must maintain a constant height between idle and hovered states.
   - Secondary detail strips that may contain multiple badges/chips (such as Chart 8's terrain tag and Top 2–3 biomechanical drivers) must be rendered **below** the plot canvas inside a reserved-height slot (`minHeight`) rather than conditionally appearing above the chart.
2. **Tier 4 Splits & Lap Heatmap Table — Terrain Slope Icon in `GRADE` Column**:
   - Each lap row in the bottom Splits & Lap Heatmap Table (`TIER 4 • CHART 7B`) displays the canonical climb / flat / descent Material icon (`TerrainSlopeBadge.iconFor` / `TerrainSlopeBadge.colorFor`) alongside the average grade percentage in the `GRADE` column whenever `terrainCategory != null` (with localized tooltip `Climb`/`Flat`/`Descent` or `Salita`/`Piano`/`Discesa`, and plain text fallback when elevation/terrain is unavailable on indoor runs).


---

## 20. Sprint 16 (`RunAnalyzer v1.15`) — Topographic-Persistence & Piecewise-Linear Auto-Lapping (`TP-PLA`), Contextual Granularity Presets & Universal 5-Tier Terrain Classification (`US-85` – `US-88`)

Following real-world client screenshot feedback (`docs/01-product/feedback-log.md`, `CONFIRMED_FOR_SPRINT_16`) and the scientific replacement specification in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §19, **Sprint 16 (`RunAnalyzer v1.15`)** supersedes Sprint 15's §18.2 fixed-threshold local-derivative FSM (`US-80`/`US-81` grade-splitting engine and 3-tier terrain taxonomy) with the scale-aware **5-Stage `TP-PLA` Topographic Auto-Lapping Engine**, introduces a zero-clutter **contextual `Macro` | `Balanced` | `Detailed` granularity switcher inside the post-split confirmation banner**, and upgrades universal terrain badges to **5 Dual-Criteria tiers** across the Lap Editor, Lap Inspector, Tier 3 Chart 8, and Tier 4 `GRADE` column — while maintaining **100% Sprint 1–15 analytical, Health Score, Virtual Coach, Propulsion, and LLM Export invariance**.

---

### 20.1 Functional & UX Vision (Sprint 16)

1. **Scale-Aware 5-Stage `TP-PLA` Topographic Engine (`LapEditorService`, `GradeSplitGranularity`, `GradeSplitConfig`)**:
   - **Zero Opposite-Sign Welding & Zero Summit Chattering**: Replaces the `W = 100 m` `±2.0%/±1.0%` Schmitt-trigger FSM with a uniform `10.0 m` spatial grid, dual zero-phase symmetric Gaussian smoothing ($\sigma_d = 40.0\text{ m}$ macro profile + $\sigma_{\text{snap}} = 15.0\text{ m}$ visual pin-snapping profile), 1D topological persistence pruning (prominence $\ge \varepsilon_z$) guaranteeing every prominent crest and valley is isolated, constrained vertical-residual RDP (`splitKnees`) detecting both `Flat ↔ Slope` and same-sign `Gentle ↔ Steep` knees, and Stage 5 zero-lag visual extremum snapping (`±50 m`), sliver protection, same-sign redundancy cleanup, and final flat-course / barometric-drift guards.
   - **Guaranteed Monotonic Granularity**: Encapsulates all 9 preset parameters cleanly for `GradeSplitGranularity` (`macro`, `balanced`, `detailed`) so $N_{\text{macro}} \le N_{\text{balanced}} \le N_{\text{detailed}}$ with exact distance conservation (`±0.01 m`) and `>= 50.0 m` minimum lap length.
2. **Zero-Clutter Contextual Post-Split Granularity Banner UX (`LapPhaseMapEditorModal`, `LapEditorDraftController`)**:
   - **Idle Toolbar Preserved**: Row 2 (`Laps: FIT/TCX Laps | Auto 1 km | Single Lap | Split by Grade`) keeps **zero extra toolbar controls**; clicking **`Split by Grade`** (`Lap per Pendenza`) executes **`Balanced`** immediately in 1 click and ensures the `Elevation` trace is active on `LapEditorTrack`.
   - **Contextual Inline Switcher**: Immediately upon a successful grade split, the confirmation info banner (`"Created {Count} terrain laps ({Granularity})"`) embeds a compact 3-way segmented pill — **`Macro` | `Balanced` | `Detailed`** (`Macro` | `Bilanciato` | `Dettagliato`) with localized descriptive tooltips (`grade_granularity_*_hint`) — allowing 1-tap live re-segmentation without leaving the modal or crowding `375 px` mobile viewports. Dismissing the banner, switching to `FIT/TCX Laps`/`Auto 1 km`/`Single Lap`, or manually editing boundaries cleanly hides the granularity switcher.
   - **Updated Plain-Language Copy**: Replaces the stale Sprint 15 tooltip `(±2% / 250m / 6m)` with plain-language topographic copy (`Auto-split laps at major crests, valleys & slope changes (Balanced)`).
3. **Universal 5-Tier Font-Safe Terrain Badges (`LapTerrainCategory`, `TerrainSlopeBadge`)**:
   - Upgrades `LapTerrainCategory` to 5 dual-criteria tiers combining average grade $\bar{g}_k$ and sign-consistent net elevation displacement $\Delta z_{\text{net},k} = (\bar{g}_k \cdot D_k) / 100.0$:
     - **`Steep Climb`** (`Salita Ripida`) — `#F97316`, `Icons.keyboard_double_arrow_up` (ASCII `++`)
     - **`Gentle Climb`** (`Salita Leggera`) — `#FBBF24`, `Icons.trending_up` (ASCII `+`)
     - **`Flat`** (`Piano`) — `#94A3B8`, `Icons.trending_flat` (ASCII `=`)
     - **`Gentle Descent`** (`Discesa Leggera`) — `#38BDF8`, `Icons.trending_down` (ASCII `-`)
     - **`Steep Descent`** (`Discesa Ripida`) — `#818CF8`, `Icons.keyboard_double_arrow_down` (ASCII `--`)
   - Applied uniformly with zero raw Unicode arrows (`0` missing-glyph `▯` boxes) across **`LapActionBottomSheet`**, **`LapInspectorHeader`**, **Tier 3 Chart 8 (`HipVsLegPropulsionChart`) hover readout**, and **Tier 4 `SplitsHeatmapTable` `GRADE` column** (preserving `US-81` & §19.5 contracts).

---

### 20.2 Sprint 16 Prioritized Backlog Summary (`US-85` – `US-88`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :---: |
| `US-85` | **Pure-Dart 5-Stage `TP-PLA` Topographic Auto-Lapping Engine (`GradeSplitGranularity` `macro`/`balanced`/`detailed`, Zero-Phase Gaussian $\sigma=40/15\text{ m}$, 1D Persistence, Constrained vRDP Knees, Flat/Barometric-Drift Guards) & 5-Tier Dual-Criteria `LapTerrainCategory`** | `P0 - Critical` | `READY` |
| `US-86` | **Contextual Post-Split Granularity Banner UX (`Macro` \| `Balanced` \| `Detailed` Inside Confirmation Banner, 1-Click `Balanced` Button, Updated `EN`/`IT` Tooltips) & Universal 5-Tier Font-Safe Terrain Badges Across Lap Action Sheet, Lap Inspector, Tier 3 Chart 8 & Tier 4 `GRADE` Column** | `P0 - Critical` | `READY` |
| `US-87` | **Sprint 16 Diagnostic Report Extension (§17: `24915433799.zip` `Macro`/`Balanced`/`Detailed` Audit, Real Flat-Course Guards, Synthetic Screenshot-Morphology / Same-Sign Knee / Barometric-Drift Counter-Tests & 100% Sprint 1–15 Invariance)** | `P0 - Critical` | `READY` |
| `US-88` | **Sprint 16 Bilingual Localization (`EN`/`IT`), 4-Viewport Automated Docker Test Suite (`375×812`, `812×375`, `768×1024`, `1440×900`) & Golden Visual Evidence Suite (Refreshed `68` + New `73`–`75`)** | `P0 - Critical` | `READY` |

---

### 20.3 Detailed User Stories & Acceptance Criteria (`US-85` – `US-88`)

#### `US-85` — Pure-Dart 5-Stage `TP-PLA` Topographic Auto-Lapping Engine & 5-Tier Dual-Criteria `LapTerrainCategory`
- **As a** runner segmenting rolling, hilly, or mountain activities by route slope,
- **I want** a pure-Dart topographic geometry engine (`TP-PLA`) that locates prominent crests, valleys, and slope-regime knees regardless of whether grades are `0.7%` or `8%`, ignores overpass/bridge notches and slow barometric drift, supports `Macro` / `Balanced` / `Detailed` presets, and classifies every lap across 5 dual-criteria terrain tiers,
- **So that** climbs and descents are never welded together, rolling hills never fracture into micro-slivers, pins snap cleanly to visible peaks/troughs, and multi-kilometer gentle hills are truthfully labeled.
- **Acceptance Criteria**:
  1. **Stage 1 — `10.0 m` Spatial Grid & Dual Zero-Phase Gaussian Smoothing (§19.2)**:
     - Extracts finite strictly-increasing elevation-distance profile $\mathcal{E}$ from `fullCleaned` (averaging duplicate distances), resamples to a uniform `10.0 m` grid $d_0 \dots d_J$, and applies boundary-clamped symmetric zero-phase Gaussian convolution to produce primary macro profile $\tilde{z}_j$ ($\sigma_d = 40.0\text{ m}$, $R = 12$) and visual pin-snapping profile $\tilde{z}^{\text{snap}}_j$ ($\sigma_{\text{snap}} = 15.0\text{ m}$, $R = 5$).
  2. **Stage 2 — Indoor/Flat Pre-Guard & `GradeSplitGranularity` Presets (§19.2)**:
     - Returns non-destructive `noElevationStream` when `!hasValidElevationStream` and non-destructive `flatCourseNoTransitions` when $\Delta z_{\text{raw}} < 10.0\text{ m}$ OR $\Delta z_{\text{smooth}} < 8.0\text{ m}$.
     - Defines `enum GradeSplitGranularity { macro, balanced, detailed }` (`balanced` default) implementing the exact 9-parameter table in §19.2 (`α`, `P_min`, `P_max`, `E_knee`, `L_min`, `Δg_flatToSlope`, `Δg_sameSign`, `Δg_merge`, `L_tail`) and adaptive vertical prominence $\varepsilon_z = \text{clamp}(\alpha \cdot \Delta z_{\text{smooth}}, P_{\min}, P_{\max})$.
  3. **Stage 3 — 1D Topological Persistence Primary Anchors (§19.2)**:
     - Extracts alternating strict extrema (midpoint for interior plateaus), iteratively prunes interior peak–valley pairs with $h_p < \varepsilon_z$ (deterministic smallest-index tie-break), prunes leading/trailing endpoint wobbles ($< \varepsilon_z$ and strictly smaller than adjacent swing), and tags surviving interior extrema with `isPrimaryExtremum = true` and `crest`/`valley` type so every span $[a_r, a_{r+1}]$ is strictly monotonic.
  4. **Stage 4 — Constrained Vertical-Residual RDP Slope Knees (§19.2)**:
     - Recursively splits monotonic anchor spans (`d_v - d_u >= 2 * L_min`, sub-legs `>= L_min`, max chord residual $\delta(w^*) \ge E_{\text{knee}}$) whenever the dual slope-contrast gate passes: **`Flat ↔ Slope`** (`(catL == flat) != (catR == flat)` AND $|\bar{g}_L - \bar{g}_R| \ge \Delta g_{\text{flatToSlope}}$) **OR** **same-sign pitch change** (`|\bar{g}_L - \bar{g}_R| \ge \Delta g_{\text{sameSign}}`), tagging accepted knees with `isPrimaryExtremum = false`.
  5. **Stage 5 — Visual Pin Snapping, Sliver Protection, Same-Sign Cleanup & Final Drift Guard (§19.2)**:
     - Snaps every `isPrimaryExtremum == true` boundary within its safe `±50.0 m` window onto $\arg\max/\arg\min$ of $\tilde{z}^{\text{snap}}_j$ with zero boundary inversion; absorbs boundary tail slivers (`< L_tail && |Δz| < ε_z`); enforces hard `50.0 m` floor; merges redundant adjacent same-sign non-primary splits (`cat_{q-1} == cat_q && |Δg| < Δg_merge`) while strictly protecting primary opposite-sign crests/valleys; and triggers non-destructive `flatCourseNoTransitions` whenever `n <= 1` OR **every** candidate lap classifies as `LapTerrainCategory.flat` (rejecting slow barometric weather drift).
     - Preserves exact `EditableLap` output invariants (`phase = LapPhase.unknown`, `manualRunType = null`, `LapSource.custom`, `isIncluded = true`, $\sum D_r = D_{\text{raw,total}} \pm 0.01\text{ m}$, every $D_r \ge 50.0\text{ m}$).
  6. **Universal 5-Tier Dual-Criteria `LapTerrainCategory` (§19.3)**:
     - Replaces the 3-value enum with `enum LapTerrainCategory { steepClimb, gentleClimb, flat, gentleDescent, steepDescent }` evaluated from `avgGradePercent` ($\bar{g}_k$) and $\Delta z_{\text{net},k} = (\bar{g}_k \cdot D_k)/100.0$ using exact top-to-bottom §19.3 thresholds (`±3.0% & ±4 m`, `±1.5% & ±4 m OR ±0.5% & ±10 m`, else `flat`; `null` when elevation/grade invalid or $D_k \le 0$).
  7. **Strict Pure-Dart Isolation**: `0` Flutter imports in `lib/domain/`; zero new `pubspec.yaml` dependencies.

#### `US-86` — Contextual Post-Split Granularity Banner UX & Universal 5-Tier Font-Safe Terrain Badges
- **As a** runner inspecting and fine-tuning slope-based laps on desktop or mobile,
- **I want** a clean 1-click `Split by Grade` toolbar button (`Balanced` default), an immediate contextual `Macro` | `Balanced` | `Detailed` selector inside the post-split confirmation banner, and crisp 5-tier font-safe terrain badges everywhere laps are shown,
- **So that** I can switch terrain resolution in 1 tap with zero idle toolbar clutter and immediately distinguish steep climbs/descents from sustained gentle hills.
- **Acceptance Criteria**:
  1. **Zero Idle Toolbar Clutter & 1-Click `Balanced` Execution (`LapPhaseMapEditorModal`, `LapEditorDraftController`)**:
     - Row 2 toolbar remains strictly `FIT/TCX Laps`, `Auto 1 km`, `Single Lap`, and `Split by Grade` (no extra permanent selector on Row 2).
     - Clicking `Split by Grade` runs `GradeSplitGranularity.balanced`, updates draft state atomically (100% reversible via `Cancel`), auto-enables `Elevation` on `LapEditorTrack`, and updates tooltip copy to `lap_editor_auto_grade_tooltip` (§19.4.2).
  2. **Contextual Post-Split Granularity Banner (`Macro` | `Balanced` | `Detailed`)**:
     - On successful split, the inline confirmation banner displays `Created {Count} terrain laps ({Granularity})` alongside a compact 3-way segmented control (`Macro` | `Balanced` | `Detailed` / `Macro` | `Bilanciato` | `Dettagliato`) with localized hints (`grade_granularity_*_hint`).
     - Tapping any granularity option immediately re-runs `TP-PLA` over the activity's cleaned elevation stream, updates the draft laps & banner lap count live, and preserves `Unsaved Draft` reversibility.
     - On flat outdoor runs (`flatCourseNoTransitions`), preserves existing draft laps untouched and shows `lap_editor_auto_grade_flat_notice` (without misleading active granularity changes if all presets are flat, or cleanly informing the user if switching to `Macro` yields `flatCourseNoTransitions`).
     - Zero RenderFlex overflow across `1440×900`, `768×1024`, `812×375`, and `375×812` (`EN` & `IT`); wraps cleanly on narrow portrait screens with `>= 32 px` touch targets.
  3. **Universal 5-Tier Font-Safe Terrain Badges (`TerrainSlopeBadge` & All 4 UI Surfaces)**:
     - Maps all 5 `LapTerrainCategory` tiers strictly to §19.3 colors and native Material `Icon` widgets (`#F97316` `keyboard_double_arrow_up`, `#FBBF24` `trending_up`, `#94A3B8` `trending_flat`, `#38BDF8` `trending_down`, `#818CF8` `keyboard_double_arrow_down`) and pure-ASCII canvas prefixes (`++`, `+`, `=`, `-`, `--`) — strictly zero raw Unicode arrows (`0` `▯` missing glyphs).
     - Renders consistently across **`LapActionBottomSheet`**, **`LapInspectorHeader`**, **Tier 3 Chart 8 (`HipVsLegPropulsionChart`) hover readout** (preserving §19.5 zero-flicker reserved height), and **Tier 4 `SplitsHeatmapTable` `GRADE` column** (with localized 5-tier tooltip).

#### `US-87` — Sprint 16 Diagnostic Report Extension (§17) & 100% Sprint 1–15 Invariance Audit
- **As a** sports scientist (`domain-expert`) auditing Sprint 16 before client sign-off,
- **I want** a dedicated §17 Sprint 16 section in `diagnostic-report.{json,md}` reporting real-fixture `TP-PLA` results across all 3 granularities, flat guards, and synthetic counter-tests alongside full Sprint 1–15 invariance checks,
- **So that** mathematical accuracy, monotonic scaling, barometric-drift immunity, and zero regressions are quantitatively verified.
- **Acceptance Criteria**:
  1. **100% Sprint 1–15 Invariance**: Re-confirms `24915433799.zip` (**`84/100`**, `0` coach prescriptions, Propulsion `62.43% Hip / 37.57% Leg`), `25271317917.zip` `Active`-Only (**`71/100`**, `31.37% Hip`), `25136401457.zip` TCX (**`83/100`**, `2/4` pillars, Propulsion `null`), and Sprint 14 LLM Export parity (`llmZeroDerivedPropulsionPassed = true`).
  2. **Real-Fixture `TP-PLA` Audit (`24915433799.zip`)**: Reports exact lap counts, conservation error (`<= 0.01 m`), min lap length (`>= 50.0 m`), per-lap start/end distance, net elevation, avg grade, and 5-tier `LapTerrainCategory` distribution for **`macro`** (`~6–8` laps), **`balanced`** (`~6–14` laps, zero 5-sliver summit fragmentation, sustained gentle climbs/descents tagged `Gentle Climb`/`Gentle Descent`), and **`detailed`**, proving $N_{\text{macro}} \le N_{\text{balanced}} \le N_{\text{detailed}}$.
  3. **Real-Fixture Flat Guards**: Confirms `25271317917.zip` (`10` laps preserved) and `25136401457.zip` (`27` laps preserved) trigger non-destructive `flatCourseNoTransitions` across all 3 granularities (`macro`, `balanced`, `detailed`).
  4. **Synthetic Counter-Test Audit**: Records pass/fail and quantitative outputs for:
     - Indoor/null-elevation guard (`noElevationStream`, `LapTerrainCategory == null`);
     - Slow barometric drift (`15.0 km`, `+12.0 m` linear `+0.08%` → Stage 5 `flatCourseNoTransitions`);
     - User-screenshot morphology fixture (`18.0 km` §19.4.1 → exact `6` clean `Balanced` laps with pins within `±60 m` of `5.4, 8.1, 10.5, 11.4, 12.6 km`, zero overpass splits, zero rolling-hump slivers);
     - Same-sign knee fixture (`2.5 km +0.8%` → `1.5 km +3.6%` → split at `2.5 km ± 60 m` into `Gentle Climb` + `Steep Climb`);
     - 5-tier `LapTerrainCategory` boundary suite.

#### `US-88` — Sprint 16 Bilingual Localization (`EN`/`IT`), 4-Viewport Docker Test Suite & Golden Visual Evidence (`68` Refreshed + `73`–`75`)
- **As a** sports scientist (`domain-expert`) and runner (`user`) validating Sprint 16 visually and interactively,
- **I want** 100% `EN`/`IT` localization, comprehensive pure-Dart & 4-viewport Docker regression tests, and refreshed/new Golden PNG visual proof verifying peak/trough pin alignment and zero micro-slivers,
- **So that** every algorithmic fix and UX detail is visibly proven before demo sign-off.
- **Acceptance Criteria**:
  1. **100% Bilingual Coverage (`EN` / `IT`)**: Implements all 15 canonical keys from [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §19.4.2 with zero untranslated strings and zero missing-glyph `▯` boxes.
  2. **Automated Docker Test Suite (`0` `dart analyze` warnings, 100% passing)**:
     - **Pure-Dart Unit & Counter-Tests (§19.4.1)**: Stage 1 Gaussian overpass attenuation & zero phase shift; Stage 2 indoor & flat pre-guards + monotonic `macro <= balanced <= detailed` scaling; Stage 3 persistence peak/valley extraction & plateau/wobble handling; Stage 4 `Flat ↔ Slope` & same-sign `Gentle → Steep` knees; Stage 5 `±50 m` visual pin snapping, tail sliver absorption, `50 m` floor, same-sign redundancy merge with opposite-sign primary protection, and Stage 5 barometric-drift guard; User-screenshot morphology exact `6`-lap assertion; all 5-tier `LapTerrainCategory` boundaries + short-glitch `< 4 m` → `flat`.
     - **Widget & 4-Viewport Regression Tests (`375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`)**: Zero RenderFlex overflows; verifies idle Row 2 toolbar cleanliness, 1-click `Split by Grade` (`Balanced`), live `Macro` / `Balanced` / `Detailed` switching inside the confirmation banner, `Cancel` reversibility, flat-course preservation, and 5-tier Material-icon badges across `LapActionBottomSheet`, `LapInspectorHeader`, Chart 8 hover readout, and Tier 4 `GRADE` column.
  3. **Sprint 16 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/`)**:
     - **Refreshed `68-sprint15-lap-editor-auto-grade-and-single-lap-desktop.png`** (`1440×900` — `24915433799.zip` after 1-click `Split by Grade` (`Balanced`), proving twin 5-sliver summit explosions are completely eliminated, pins sit visually dead-on the twin summits and valley troughs, confirmation banner displays the compact `Macro | Balanced | Detailed` selector, and bottom showcase displays all 5 font-safe `LapTerrainCategory` badges).
     - **New `73-sprint16-synthetic-screenshot-morphology-6-laps-desktop.png`** (`1440×900` — `LapPhaseMapEditorModal` on the `18.0 km` synthetic user-screenshot morphology fixture proving `TP-PLA` `Balanced` produces exactly `6` clean, peak/trough-aligned laps with zero climb+descent mergers, zero overpass false splits, and zero middle-ridge micro-slivers).
     - **New `74-sprint16-italian-5tier-terrain-badges-and-granularity-desktop.png`** (`1440×900` — Full Italian (`IT`) localization showcasing `Macro` / `Bilanciato` / `Dettagliato` granularity view and crisp 5-tier Italian badges (`Salita Ripida`, `Salita Leggera`, `Piano`, `Discesa Leggera`, `Discesa Ripida`) across `LapActionBottomSheet`, `LapInspectorHeader`, Tier 3 Chart 8 hover readout, and Tier 4 `GRADE` column with zero `▯` missing glyphs).
     - **New `75-sprint16-mobile-portrait-granularity-banner-and-5tier-badges.png`** (`390×844` — Smartphone Portrait verifying zero-overflow post-split confirmation banner with `Macro | Balanced | Detailed` selector, crisp elevation-aligned pins, and wrap-safe 5-tier badges).

---

### 20.4 Sprint 16 Bilingual Copy Keys (`en` / `it`)

Implements 100% of the canonical Sprint 16 glossary in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §19.4.2 (`lap_editor_auto_grade_btn`, `lap_editor_auto_grade_tooltip`, `lap_editor_auto_grade_applied`, `lap_editor_auto_grade_flat_notice`, `grade_granularity_macro`/`_hint`, `grade_granularity_balanced`/`_hint`, `grade_granularity_detailed`/`_hint`, and all 5 `terrain_tag_*` keys: `steep_climb`, `gentle_climb`, `flat`, `gentle_descent`, `steep_descent`).


---

## 21. `RunAnalyzer v1.15.1` — Quick UX Enhancement: Direct On-Demand Lap Inspector Access from Tier 2 (`SynchronizedExplorerChart`)

Following direct client usability feedback, **v1.15.1** enables opening the On-Demand Lap GPS Map & Elevation Inspector (`LapInspectorHost`) directly from **Tier 2 Chart 1 (`SynchronizedExplorerChart`)** in addition to Tier 4 (`SplitsHeatmapTable`), with zero impact on telemetry calculations or existing zoom/pan/scrub ergonomics:

1. **Desktop Direct Canvas Click & Readout CTA (`width >= 1024 px`)**:
   - Single-clicking any included lap on the Chart 1 canvas (`TapGestureRecognizer.onTapUp`, never `onTapDown`) opens `LapInspectorHost` for the clicked lap at the current zoom/pan viewport while keeping horizontal drag-scrub (`1.0x`), drag-pan (`> 1.0x`), and wheel zoom strictly conflict-free.
   - A unified outer `MouseRegion` wraps both the scrub readout strip and the chart canvas so moving the pointer upward from a hovered lap to click the trailing readout CTA (`Inspect Lap {N}` / `Ispeziona Lap {N}`) never triggers a premature hover-reset snap-back.
   - Displays `SystemMouseCursors.click` (`grab` when zoomed), a soft cyan hover lap band (`0.06` opacity) + brightened `L#` tag on multi-lap runs, and a subtle inline discoverability hint (`Click any lap on chart for GPS & Elevation Inspector`).
2. **Mobile & Tablet Non-Disruptive Scrub + Explicit Lap CTA (`width < 1024 px`)**:
   - Canvas taps and drags remain strictly dedicated to crosshair scrubbing and zoomed panning (never auto-launching the bottom sheet on canvas tap).
   - The fixed-height scrub readout strip embeds a tap-friendly (`>= 32 px` min height) cyan CTA pill (`[map] Inspect Lap {N}` on tablet/landscape; compact `[map] Lap {N} ›` on `< 600 px` portrait) that opens the inspector for the currently scrubbed/default lap with zero RenderFlex overflow or layout flicker.
3. **Live Visual Synchronization & Edge-Case Safety**:
   - Whenever `controller.inspectedLapIndex` is active, Chart 1 renders a synchronized cyan highlight band (`0.11` fill, `2.0 px` top cap, highlighted `L#` tag) that tracks `Prev` / `Next` lap stepping live.
   - Verified across single-lap runs, non-contiguous filtered laps (`includedLaps` guard + discontinuity-aligned spans), zoomed viewports (`1.0x–16.0x`), and 0-active-track elevation-only views in both `EN` and `IT`.
4. **Bottom-Anchored Chart Zoom Controls (All Zoomable Charts & Lap Editor Timeline)**:
   - Moves `ChartZoomToolbar` (`- | 1.0× | + | Reset`) out of card/track headers and places it directly below each plot canvas (aligned right, immediately beneath `ChartZoomViewportBar`) across Tier 2 Chart 1 (`SynchronizedExplorerChart`), Tier 3 Charts 2, 3, 4, 5, and 8 (`StiffnessScatterChart`, `GaitDutyRibbonChart`, `GctAsymmetryChart`, `AerobicDecouplingChart`, `HipVsLegPropulsionChart`), and the `LapEditorTrack` timeline so zoom buttons stay visually glued to the chart even when many track/filter chips are displayed above it.


---

## 22. Sprint 17 (`RunAnalyzer v1.16`) — Lap Inspector 15-Metric Parity & 1D Zoom, Pace + Heart Rate Defaults, Immediate Upload Loading Feedback & Exclusive 4-Tier Dashboard Accordion (`US-89` – `US-93`)

Following confirmed client UX direction (`docs/01-product/feedback-log.md`, `CONFIRMED_FOR_SPRINT_17`) and the sports-science & telemetry parity specification in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §20, **Sprint 17 (`RunAnalyzer v1.16`)** delivers full 15-metric analytical and zoom parity inside the On-Demand Lap Inspector, aligns both Tier 2 Chart 1 and the Lap Inspector to a **`Pace + Heart Rate`** fresh-load default, eliminates Web upload UI freezes with immediate multi-entry loading feedback, and transforms the 4 Dashboard Tiers into a clean **Exclusive Accordion** — while enforcing **100% Sprint 1–16 biomechanical, physiological, Health Score, Virtual Coach, Propulsion, `TP-PLA`, and External LLM Export invariance**.

---

### 22.1 Functional & UX Vision (Sprint 17)

1. **Lap Inspector Full 15-Metric Parity & Independent Scroll-Safe 1D Zoom (`LapElevationOverlayChart`, `LapInspectorService`)**:
   - **Canonical 15-Stream Catalog**: Expands `LapOverlayMetric` from `10` to all **`15` streams** matching Tier 2 Chart 1 (`ExplorerMetric`) in identical domain order (**Speed & Terrain**: `Pace`, `GAP`, `Grade` → **Cardio & Power**: `Heart Rate`, `EF (GAP)`, `Power`, `RE (GAP)` → **Biomechanics & Spring-Mass**: `Cadence`, `Step Length`, `GCT`, `Flight Time`, `Leg Stiffness`, `Vertical Osc.`, `L/R Balance`, `Hip Drive %`) and identical dark-lab accent hex palette (`explorerMetricColor`).
   - **Bottom-Anchored Independent `1.0×–16.0×` Zoom**: Adds `ChartZoomViewportBar` + right-aligned `ChartZoomToolbar` (`- | {z}× | + | Reset`) directly below the plot canvas (matching PRD §21.4), with `Ctrl/⌘ + Scroll`, two-finger pinch, and clamped horizontal pan when zoomed. Chart zoom is **100% decoupled** from `LapGpsMapView` zoom/pan while keeping the live GPS scrub beacon synchronized via $u_{\text{lap}} = u_0 + u_{\text{plot}}/z$, locking global lap Y-axes across zoom levels, and auto-resetting to `1.0×` when stepping to another lap.
2. **Unified `Pace + Heart Rate` Fresh-Load Default Across Tier 2 Chart 1 & Lap Inspector**:
   - Fresh activity load on both `SynchronizedExplorerChart` and `LapElevationOverlayChart` opens directly to **`[pace, heartRate]`** (external mechanical load vs. internal cardiovascular cost) via the shared 6-step deterministic fallback chain (§20.2.2). In-session filter/lap edits retain user-selected streams, and manually pairing `{pace, gap}` continues to enforce the unified inverted `min/km` axis.
3. **Immediate Upload Loading Feedback (Zero Perceived Web Freeze)**:
   - Selecting a `.fit`/`.tcx`/`.zip` file from **any entry point** (Home Page empty-state CTA, Top Control Bar `Upload` button with or without an active run, or sample fixture loader) immediately paints a high-contrast dark-lab loading view (`CircularProgressIndicator` + localized `Analyzing activity…` title & subtitle) AND switches the Top Control Bar `Upload` button to a disabled compact spinner state (`Loading…` / `Caricamento…`) **before** browser byte-reading completes and **before** synchronous ZIP/FIT/TCX decoding & biomechanics computation begin. Canceling the OS file picker never leaves the UI stuck in loading.
4. **Exclusive 4-Tier Dashboard Accordion (`DashboardScreen`, `TierSectionHeader`)**:
   - Eliminates excessive vertical scrolling by converting `TIER 1`, `TIER 2`, `TIER 3`, and `TIER 4` into an **exclusive single-open accordion**:
     - **`TIER 1`** starts expanded by default on every newly loaded activity (`TIER 2`–`TIER 4` start collapsed, reducing first-paint visual density while keeping executive scores, 16 KPIs, and Virtual Coach immediately visible).
     - Clicking any collapsed TIER opens it and automatically collapses the previously open TIER; clicking the currently open TIER collapses it (allowing all 4 TIERs to be closed at once).
     - In-session interactions (profile switch, run-type override, locale switch, lap/phase filter edits, opening/closing Lap Inspector) **preserve** the active accordion selection without snapping the user back to `TIER 1`.
     - **`LlmPromptExportCard`** remains permanently mounted and independently visible at the dashboard footer below `TIER 4` regardless of accordion state.
     - **`SliverSplitsHeatmapTable`** retains its full Sprint 11 sticky 18/19/20-column header and non-blocking `ⓘ` tooltips whenever `TIER 4` is expanded.

---

### 22.2 Sprint 17 Prioritized Backlog Summary (`US-89` – `US-93`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :---: |
| `US-89` | **Lap Inspector (`LapElevationOverlayChart`) Full 15-Metric Canonical Parity (`efGap`, `reGap`, `stepLength`, `flightTime`, `verticalOscillation`), `[pace, heartRate]` Default Fallback & Independent Scroll-Safe 1D Horizontal Zoom (`1.0×–16.0×`) with Synced GPS Beacon** | `P0 - Critical` | `READY` |
| `US-90` | **Tier 2 Chart 1 (`SynchronizedExplorerChart`) Default Pre-Selection to `[pace, heartRate]` via 6-Step Deterministic Fallback Chain & In-Session Continuity** | `P0 - Critical` | `READY` |
| `US-91` | **Immediate File Upload Loading Feedback Across All Entry Points (Home Page CTA, Top Control Bar `Upload` Button & Sample Load) with Pre-Read Callback & Pre-Parse Paint-Frame Yield** | `P0 - Critical` | `READY` |
| `US-92` | **Exclusive 4-Tier Dashboard Accordion (`TIER 1`–`TIER 4` Single-Open/Collapsible Headers, `TIER 1` Default on Load, Independent Footer `LlmPromptExportCard`, Preserved Sticky Tier 4 Header & Lap Inspector Integration)** | `P0 - Critical` | `READY` |
| `US-93` | **Sprint 17 Bilingual Localization (`EN`/`IT`), Diagnostic Report §18 Audit, 4-Viewport Automated Docker Test Suite (`375×812`, `812×375`, `768×1024`, `1440×900`) & Golden Visual Evidence Suite (`77`–`80`)** | `P0 - Critical` | `READY` |

---

### 22.3 Detailed User Stories & Acceptance Criteria (`US-89` – `US-93`)

#### `US-89` — Lap Inspector (`LapElevationOverlayChart`) Full 15-Metric Parity, Pace + HR Default & Independent Scroll-Safe 1D Zoom (`1.0×–16.0×`)
- **As a** runner inspecting a specific lap in the On-Demand Lap Detail Inspector (`LapInspectorHost`),
- **I want** access to all 15 telemetry overlays matching Tier 2 Chart 1, a default `Pace + Heart Rate` view on fresh activity load, and an independent scroll-safe `1.0×–16.0×` horizontal chart zoom that keeps the GPS map scrub beacon accurately synced,
- **So that** I can forensically examine efficiency (`EF (GAP)`, `RE (GAP)`), stride mechanics (`Step Length`, `Flight Time`, `Vertical Osc.`), and sub-lap micro-segments without losing map position or getting trapped during vertical scroll.
- **Acceptance Criteria**:
  1. **15-Metric Canonical Parity (`LapOverlayMetric`, `LapInspectorService`, §20.1.1)**:
     - Expands and orders `LapOverlayMetric` identically to `ExplorerMetric` (`pace`, `gap`, `grade`, `heartRate`, `efGap`, `power`, `reGap`, `cadence`, `stepLength`, `gct`, `flightTime`, `kLeg`, `verticalOscillation`, `gctBalance`, `hipDrivePercent`) using the unified `explorerMetricColor` 15-color dark-lab palette.
     - Applies exact lap-clamped smoothing (`[0, N_lap - 1]`, zero cross-lap bleed): direct Stage 3 `grade`; 3 s centered mean for `heartRate`; 5 s centered mean for `pace`, `gap`, `efGap`, `power`, `reGap`, `cadence`, `stepLength`, `gct`, `flightTime`, `kLeg`, `verticalOscillation`, `gctBalance`; 30 s block-clamped `smoothedHipDrivePercent` for `hipDrivePercent`.
     - Enforces stop/pause stroke-break gating (`v >= 1.80 m/s`; emits `null` when `s.speedMs < 1.80`) on `pace`, `gap`, `efGap`, `reGap`, `stepLength`, and `flightTime`.
     - Enforces standardized `validCount >= 2` availability across all 15 metrics; enforces `hasValidElevationStream` **strictly on `gap` and `grade` only** (`efGap` and `reGap` stay enabled on indoor/no-elevation runs whenever Speed+HR or Power+Speed exist).
     - Enforces §20.1.1 minimum axis spans (`0.15 m/min/bpm`, `0.05 kg/N`, `0.10 m`, `15.0 ms`, `1.0 cm`, etc.), right-axis tick formats, scrub readout formats, and Overlay #2 `[min–max unit]` legend range pills.
  2. **Default `[pace, heartRate]` & Preserved Max-2 FIFO / Unified `{pace, gap}` Axis (§20.2)**:
     - Evaluates `LapInspectorService.defaultOverlaysFor(data)` via the exact 6-step deterministic fallback chain (`[pace, heartRate]` → `[pace, gap]` → `[pace]` → `[heartRate]` → `[gap]` → first available metric → `[]`) on fresh activity load.
     - Retains Max-2 FIFO concurrency (`0`, `1`, or `2` overlays atop Left-Axis Elevation) and mandatory single unified inverted Right Y-Axis (`minSpan >= 30.0 s/km`) whenever `{pace, gap}` are active together in either order.
     - Stepping between laps (`Prev`/`Next` or selecting another lap) preserves still-available active overlay chips, pruning unavailable ones and invoking the fallback chain only if a previously non-empty selection loses every active metric.
  3. **Independent Scroll-Safe 1D Horizontal Zoom (`1.0×–16.0×`) & Synced GPS Map Beacon (§20.1.2)**:
     - Embeds bottom-anchored `ChartZoomViewportBar` + right-aligned `ChartZoomToolbar` (`- | {z}× | + | Reset` with `lap_inspector_zoom_hint` tooltip) directly beneath the plot canvas (per PRD §21.4).
     - Supports `Ctrl/⌘ + Scroll` cursor-anchored focal zoom (`1.0×–16.0×`), two-finger pinch zoom, and clamped horizontal drag-pan when `z > 1.0`; unmodified vertical mouse-wheel scrolling ALWAYS bubbles cleanly to the Lap Inspector drawer/sheet scroll container (`US-13`).
     - Chart zoom (`z`, `u_0`) operates **100% independently** of `LapGpsMapView` zoom/pan (neither alters the other).
     - Scrubbing at plot-local fraction $u_{\text{plot}}$ resolves true lap fraction $u_{\text{lap}} = u_0 + u_{\text{plot}} / z$ before invoking `LapInspectorService.resolveScrub(data, u_lap)`, keeping the crosshair, live readout strip, and GPS map beacon pinpoint-accurate across `1.0×–16.0×`.
     - Global lap Y-axes (Left Elevation with `12.0 m` floor + Right/Secondary overlay bounds) remain zoom-invariant; switching to another lap auto-resets chart zoom cleanly to `1.0×` (`u_0 = 0.0`).
  4. **Responsive & Zero-Flicker Layout**: All 15 chips wrap cleanly with zero RenderFlex overflow and zero hover-readout vertical jitter (§19.5) across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` and `IT`.

#### `US-90` — Tier 2 Chart 1 (`SynchronizedExplorerChart`) Default Pre-Selection to Pace + Heart Rate
- **As a** runner opening any outdoor or indoor activity in Tier 2 Chart 1,
- **I want** Chart 1 to pre-select **`Pace` + `Heart Rate`** (`[pace, heartRate]`) by default on fresh activity load,
- **So that** I immediately see pace execution paired directly against cardiovascular response without manual chip clicks.
- **Acceptance Criteria**:
  1. **Identical 6-Step Deterministic Default Chain (`ExplorerTrackService.defaultTracksFor`, §20.2.2)**:
     - Fresh activity load evaluates: (1) `[pace, heartRate]` → (2) `[pace, gap]` → (3) `[pace]` → (4) `[heartRate]` → (5) `[gap]` → (6) first available track in canonical `ExplorerMetric` order → `[]`.
  2. **Default Dual-Axis Visual Framing (§20.2.3)**:
     - On default `[pace, heartRate]`, `Pace` plots on the Left Y-Axis (solid `#0EA5E9`, **INVERTED** with `min/km ↑ faster` / `min/km ↑ più veloce` cue) and `Heart Rate` plots on the Right Y-Axis (dashed `[5, 3]` `#EF4444`, non-inverted `bpm`).
  3. **Continuity & Unified `{pace, gap}` Preservation (§20.2.3)**:
     - Phase-filter toggles, lap edits, profile switches, and run-type changes within the **same activity** preserve the user's current track selection (pruning only metrics that lose valid samples and falling back only if a non-empty selection becomes empty).
     - Loading a **new activity file** resets active tracks cleanly via `defaultTracksFor`.
     - Manually selecting `{pace, gap}` (in either order) continues to merge both onto the single unified inverted Left Y-Axis (`min/km`) with the `Shared Pace/GAP Axis (min/km)` pill.

#### `US-91` — Immediate File Upload Loading Feedback Across All Entry Points
- **As a** runner uploading a `.fit`, `.tcx`, or `.zip` file in the browser (from the Home Page or from the Top Bar while an activity is already open),
- **I want** to see immediate spinner and status feedback the moment I select my file,
- **So that** I know RunAnalyzer is actively decoding and analyzing my run rather than appearing frozen during large file ingestion.
- **Acceptance Criteria**:
  1. **Universal Entry-Point Coverage**:
     - Triggers identical loading feedback from: (a) Home Page empty-state CTA (`empty_state_upload_button`), (b) Top Control Bar `Upload` button (`top_bar_upload_button`, both on empty state and when replacing an already-loaded activity), and (c) `loadSampleActivity` / byte-loading flows.
  2. **Elimination of Both Web Perceived-Freeze Root Causes**:
     - **Immediate Post-Pick State Trigger**: `FilePickerAdapter` exposes an immediate file-selected notification (triggered as soon as the browser `<input type="file">` reports a chosen file, *before* `FileReader.readAsArrayBuffer` completes) so `AppController` sets `isLoading = true` and notifies listeners immediately. If the user cancels the OS file picker (no file selected), `isLoading` remains `false` (never stuck).
     - **Pre-Parse Paint-Frame Yield**: Before executing synchronous ZIP decompression, `.fit`/`.tcx` decoding, and biomechanics analysis (`ingestAndAnalyzeBytes`), `AppController` yields to the Flutter event/frame loop (e.g., `await Future<void>.delayed(...)` / post-frame yield) so Flutter Web flushes at least one rendered loading frame to the screen before CPU-bound work starts.
  3. **High-Clarity Loading UX (Main Area + Top Bar)**:
     - **Main Content Loading State (`DashboardScreen`)**: Displays a centered dark-lab loading card (`ValueKey('activity_loading_indicator')`) containing a `LabTheme.primaryCyan` `CircularProgressIndicator`, localized title (`upload_loading_title`: `Analyzing activity…` / `Analisi attività in corso…`), localized subtitle (`upload_loading_subtitle`: `Parsing telemetry, cleaning signals & computing biomechanics` / `Lettura telemetria, pulizia segnali e calcolo biomeccanica`), and optional muted filename badge when known.
     - **Top Control Bar Upload Button (`TopControlBar`)**: While `controller.isLoading == true`, `top_bar_upload_button` is disabled and switches to a compact `14 px` spinner + localized `upload_loading_topbar_status` (`Loading…` / `Caricamento…`) with zero horizontal overflow across all 4 viewports (`375×812`, `812×375`, `768×1024`, `1440×900`, `EN` & `IT`).
  4. **Clean Error & Lap Inspector Safety**:
     - Starting a new upload closes any open `LapInspectorHost` overlay so the loading indicator is never obscured.
     - On corrupt/unsupported file errors, `isLoading` reliably resets to `false` inside `finally`, displaying the error banner and re-enabling all upload triggers cleanly.

#### `US-92` — Exclusive 4-Tier Dashboard Accordion (`TIER 1`–`TIER 4`)
- **As a** runner reviewing a dense multi-tier biomechanical dashboard on desktop, tablet, or smartphone,
- **I want** `TIER 1`, `TIER 2`, `TIER 3`, and `TIER 4` to operate as an exclusive single-open accordion (starting with `TIER 1` open by default, allowing me to collapse all sections, and keeping the footer LLM Export card always accessible),
- **So that** I can focus on one analytical tier at a time with dramatically less vertical scrolling and faster visual navigation.
- **Acceptance Criteria**:
  1. **Exclusive Single-Open & All-Collapsed State Machine (`DashboardTier`)**:
     - Introduces `enum DashboardTier { tier1, tier2, tier3, tier4 }` with nullable `expandedTier` state (`DashboardTier?`).
     - **Default on New Activity / Sample Load**: `expandedTier` initializes/resets to **`DashboardTier.tier1`** (`TIER 1` expanded; `TIER 2`, `TIER 3`, `TIER 4` collapsed).
     - **Exclusive Switch**: Clicking any collapsed TIER header sets `expandedTier` to that TIER, automatically collapsing the previously open TIER.
     - **Toggle-Off (All Closed Allowed)**: Clicking the currently expanded TIER header sets `expandedTier = null`, allowing all 4 TIERs to be collapsed simultaneously.
     - **In-Session State Preservation**: Switching athlete profile, changing run-type mode/override, switching `EN`/`IT` locale, applying lap/phase filter edits, or opening/closing `LapInspectorHost` **preserves** the current `expandedTier` value (never forces a reset back to `TIER 1`).
  2. **Interactive `TierSectionHeader` UX & Accessibility**:
     - Each `TierSectionHeader` renders as a full-width clickable accordion header (`ValueKey('accordion_tier_header_tier1')`..`tier4`, `SystemMouseCursors.click`, `InkWell`, `Semantics(button: true, expanded: isExpanded)`).
     - Displays the `TIER N` cyan badge, localized title & subtitle (canonical `EN`/`IT` labels from §20.4.2), and a crisp trailing expand/collapse chevron (`Icons.keyboard_arrow_up` when expanded, `Icons.keyboard_arrow_down` when collapsed) with localized tooltip (`accordion_collapse_hint` / `accordion_expand_hint`).
     - Visually differentiates expanded headers (accented `primaryCyan` border + subtle cyan tint) from collapsed headers (clean muted `LabTheme.border` card surface) for immediate scanability.
  3. **Independent Footer & Preserved Downstream Integrations**:
     - **`LlmPromptExportCard`** remains permanently mounted and visible directly below `TIER 4` regardless of which TIER is open or if all 4 TIERs are collapsed.
     - **`ActivityBanner`**, **`PlacementWarningBanner`** (when applicable), and **`ActivityLapSummaryBar`** remain permanently visible above `TIER 1`.
     - **Sticky Tier 4 Header Preserved**: When `TIER 4` is expanded, `SliverSplitsHeatmapTable` mounts cleanly inside `DashboardScreen`'s `CustomScrollView`, preserving Sprint 11's pinned 18/19/20-column header and non-blocking `ⓘ` tooltips; when `TIER 4` is collapsed, its table sliver is cleanly collapsed.
     - **Lap Inspector Compatibility**: Opening `LapInspectorHost` from `TIER 2` Chart 1 (`v1.15.1`) when `TIER 2` is expanded, or from `TIER 4` rows when `TIER 4` is expanded, remains 100% functional.
  4. **Responsive Parity**: Zero RenderFlex overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` and `IT` in every accordion state (`tier1` open, `tier2` open, `tier3` open, `tier4` open, and all collapsed).

#### `US-93` — Sprint 17 Bilingual Localization (`EN`/`IT`), Diagnostic Report §18, 4-Viewport Docker Test Suite & Golden Visual Evidence (`77`–`80`)
- **As a** sports scientist (`domain-expert`) and runner (`user`) validating Sprint 17 before release,
- **I want** 100% `EN`/`IT` localization, a Sprint 17 §18 diagnostic report confirming full Sprint 1–16 invariance and new telemetry/zoom/default invariants, comprehensive Dockerized unit/widget tests across all 4 viewports, and 4 Golden PNG screenshots (`77`–`80`),
- **So that** every UX and analytical upgrade is scientifically and visually proven with zero regressions.
- **Acceptance Criteria**:
  1. **100% Bilingual Localization (`EN` / `IT`)**: Implements all 15 canonical keys from [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §20.4.2 (`lap_inspector_overlay_ef_gap` through `accordion_collapse_hint`) with zero untranslated strings and zero missing-glyph `▯` boxes.
  2. **Diagnostic Report Extension (§18 in `diagnostic-report.{json,md}`)**:
     - Re-confirms 100% Sprint 1–16 tri-fixture invariance: `24915433799.zip` (`84/100`, `62.43% Hip`, `TP-PLA Balanced`), `25271317917.zip` (`Active`-Only `71/100`, `31.37% Hip`), `25136401457.zip` (TCX `83/100`, `2/4` pillars, Propulsion `null`), and External LLM zero-derived/privacy invariance.
     - Audits `[pace, heartRate]` fresh-load defaults across all 3 real fixtures (both Tier 2 Chart 1 & Lap Inspector) plus all 6 synthetic fallback branches (§20.4.1).
     - Audits Lap Inspector 15-metric availability (`15/15` on FIT RD+Power laps; exact `7/15` enabled / `8/15` disabled on `25136401457.zip` TCX), stop/pause `v < 1.80 m/s` null gating on `efGap`/`reGap`/`stepLength`/`flightTime`, minimum axis span guards, and 1D zoom (`1.0×–16.0×`) + GPS beacon scrub coordinate mapping $u_{\text{lap}} = u_0 + u_{\text{plot}}/z$.
  3. **Automated 100% Dockerized Test Suite (`0` `dart analyze` warnings, 100% passing)**:
     - **Pure-Dart Unit & Counter-Tests**: All 15 `LapOverlayMetric` smoothing, pause-gating, min-span, and sensor-guard tests; 6-step deterministic default fallback chain for both `ExplorerTrackService` and `LapInspectorService`; `{pace, gap}` unified axis preservation; 1D zoom clamping (`1.0×–16.0×`) & scrub mapping $u_{\text{lap}} = u_0 + u_{\text{plot}}/z$; `AppController` immediate `onFileSelected` loading trigger, cancel safety, and `expandedTier` lifecycle (default `tier1` on new load, toggle-off to `null`, exclusive switching, preservation across in-session edits).
     - **Widget & 4-Viewport Regression Tests (`375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`)**: Zero RenderFlex overflows; verifies Exclusive 4-Tier Accordion (default `TIER 1`, exclusive switch, collapse all, independent footer `LlmPromptExportCard`, sticky `TIER 4` header when expanded, Lap Inspector open from `TIER 2` & `TIER 4`); verifies immediate loading UI on Home Page & Top Bar; verifies `TIER 2` Chart 1 `[pace, heartRate]` default; verifies Lap Inspector 15 chips in canonical order, TCX `7/15` enabled / `8/15` disabled guards, bottom-anchored `ChartZoomToolbar`, unmodified wheel pass-through, map-zoom independence, and lap-switch zoom reset.
  4. **Sprint 17 Golden Visual Evidence Suite (`docs/04-reviews/screenshots/77`–`80`)**:
     - `77-sprint17-exclusive-accordion-and-loading-desktop.png` (`1440×900` — Desktop view on `24915433799.zip` proving `TIER 1` expanded by default with `TIER 2`–`TIER 4` cleanly collapsed showing chevrons and independent footer `LlmPromptExportCard` visible, paired with the immediate upload loading view showing `Analyzing activity…` + Top Control Bar `Loading…`).
     - `78-sprint17-chart1-pace-hr-and-lap-inspector-15metrics-zoom-desktop.png` (`1440×900` — Desktop view with `TIER 2` expanded showcasing Chart 1's `[pace, heartRate]` default (`min/km ↑ faster` Left Axis + `bpm` Right Axis) alongside `LapInspectorHost` open with all `15` chips in canonical order, `[pace, heartRate]` active by default, and bottom-anchored `1.0×–16.0×` zoom bar zoomed to `3.0×` with synced GPS scrub beacon).
     - `79-sprint17-italian-tcx-15metrics-guards-and-accordion-desktop.png` (`1440×900` — Full Italian (`IT`) localization on `25136401457.zip` TCX verifying Italian accordion headers, Italian loading feedback (`Analisi attività in corso…`), and Lap Inspector `15`-chip TCX sensor guards (`7/15` enabled including `EF (GAP)` & `Falcata`; `8/15` disabled) with zero missing-glyph `▯` boxes).
     - `80-sprint17-mobile-portrait-accordion-and-lap-inspector-zoom.png` (`390×844` — Smartphone Portrait verifying zero-overflow Exclusive 4-Tier Accordion headers & chevrons, immediate loading card, and Lap Inspector `15`-chip wrap + bottom-anchored zoom toolbar).

---

### 22.4 Sprint 17 Bilingual Copy Keys (`en` / `it`)

Implements 100% of the canonical Sprint 17 glossary in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §20.4.2:

| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `lap_inspector_overlay_ef_gap` | `EF (GAP)` | `EF (GAP)` |
| `lap_inspector_overlay_re_gap` | `RE (GAP)` | `RE (GAP)` |
| `lap_inspector_overlay_step_length` | `Step Length` | `Falcata` |
| `lap_inspector_overlay_flight_time` | `Flight Time` | `Volo` |
| `lap_inspector_overlay_vo` | `Vertical Osc.` | `Osc. Verticale` |
| `lap_inspector_zoom_hint` | `Ctrl/⌘ + Scroll to zoom • Drag to pan` | `Ctrl/⌘ + Rotella per zoom • Trascina per spostare` |
| `upload_loading_title` | `Analyzing activity…` | `Analisi attività in corso…` |
| `upload_loading_subtitle` | `Parsing telemetry, cleaning signals & computing biomechanics` | `Lettura telemetria, pulizia segnali e calcolo biomeccanica` |
| `upload_loading_topbar_status` | `Loading…` | `Caricamento…` |
| `accordion_tier1_title` | `TIER 1 • Executive Summary & Coaching` | `TIER 1 • Riepilogo Esecutivo e Coaching` |
| `accordion_tier2_title` | `TIER 2 • Synchronized Time-Series Explorer` | `TIER 2 • Esploratore Serie Temporali Sincronizzate` |
| `accordion_tier3_title` | `TIER 3 • Biomechanics & Physiology Deep-Dive` | `TIER 3 • Approfondimento Biomeccanica e Fisiologia` |
| `accordion_tier4_title` | `TIER 4 • Splits, Laps & Telemetry Table` | `TIER 4 • Tabella Split, Lap e Telemetria` |
| `accordion_expand_hint` | `Tap to expand section` | `Tocca per espandere la sezione` |
| `accordion_collapse_hint` | `Tap to collapse section` | `Tocca per comprimere la sezione` |


---

## 23. Sprint 18 (`RunAnalyzer v1.17`) — Accordion UX Clarity: Explicit Expand/Collapse Signifiers, Plain-Language Tier Titles, Live Content-Preview Chips & Unified Visual Containment (`US-94` – `US-96`)

Following direct post-Sprint 17 visual feedback from the Physical Human (`docs/01-product/feedback-log.md`, `CONFIRMED_FOR_SPRINT_18`), **Sprint 18 (`RunAnalyzer v1.17`)** is a focused, **pure-UI/UX** refinement of the Exclusive 4-Tier Dashboard Accordion (`TierSectionHeader` and `DashboardScreen`). It transforms the 4 accordion headers from subtle divider bars into unmistakable interactive controls with self-explanatory plain-language titles, live content-preview chips, and unified visual framing around expanded content — while enforcing **100% Sprint 1–17 mathematical, telemetry, scoring, coaching, propulsion, `TP-PLA`, External LLM Export, sticky Tier 4 header, and zero-new-dependency invariance**.

---

### 23.1 Functional & UX Vision (Sprint 18)

1. **Unmistakable Clickable Accordion Affordance (`TierSectionHeader`)**:
   - **Explicit Action Pill**: Replaces the dim isolated chevron with a bordered, high-contrast trailing action pill — **`Expand` + `Icons.keyboard_arrow_down`** (`Apri`) when collapsed and **`Collapse` + `Icons.keyboard_arrow_up`** (`Chiudi`) when expanded — so first-time users immediately recognize that every TIER header opens and closes on click/tap.
   - **Left Accent Stripe & Thematic Icons**: Adds a `4 px` left vertical accent stripe (bright `LabTheme.primaryCyan` when expanded; muted cyan/slate when collapsed) and a distinctive font-safe native Material icon beside each `TIER 1–4` badge (`Icons.monitor_heart_outlined`, `Icons.show_chart`, `Icons.analytics_outlined`, `Icons.table_rows_outlined`).
   - **Crisp Hover & Cursor Feedback**: Full-header `InkWell` hover tint, elevated border contrast on hover/expand, `SystemMouseCursors.click`, and semantic button/expanded state.
2. **Self-Explanatory Plain-Language Titles & Live Content-Preview Chips**:
   - Replaces abstract headings and dim subtitle paragraphs with clear, full-contrast, slightly larger plain-language titles (`EN` & `IT`) directly above a clean horizontal `Wrap` of **content-preview chips** (rendered in **both** collapsed and expanded states so users know exactly what lives inside each TIER before and after opening).
   - **Live Dynamic Chips**: `TIER 1` surfaces the live `Score {N}/100` (`Punteggio {N}/100`) and conditional `Virtual Coach ({C})` prescription count; `TIER 4` surfaces the live `{N} Laps` (`{N} Lap`) included split count.
   - **Strict Font-Safety Contract**: All icons, arrows, and chevrons use native Material `Icon` widgets (`Icons.keyboard_arrow_down`, `Icons.keyboard_arrow_up`, `Icons.arrow_forward`) or pure ASCII (`->`) — strictly zero raw Unicode triangles (`▾`, `▴`) or arrows (`→`) that can render as `▯` missing-glyph boxes in headless Docker PNGs.
3. **Unified Visual Containment — Strictly NO Quick-Jump Bar**:
   - **Standalone Collapsed Cards**: Collapsed TIER headers render as independent rounded cards (`BorderRadius.circular(10)`).
   - **Seamless Expanded Containers (`TIER 1`–`TIER 3`)**: Expanding `TIER 1`, `TIER 2`, or `TIER 3` visually fuses the header (`BorderRadius.vertical(top: Radius.circular(10))`) directly onto a framed body container (`BorderRadius.vertical(bottom: Radius.circular(10))`) featuring a subtle dark-tinted backdrop, `1.2 px` cyan-accented border, and a continuous `4 px` left vertical cyan accent stripe wrapping all child cards with responsive internal padding (tightened cleanly on `< 600 px` mobile screens to preserve chart plot width).
   - **Flush Expanded `TIER 4` With Sticky Header Preserved**: Expanding `TIER 4` connects the `TIER 4` header flush (`BorderRadius.vertical(top: Radius.circular(10))`, matching cyan border and left cyan stripe) to the top of `SliverSplitsHeatmapTable` while keeping Sprint 11's pinned sticky 18/19/20-column table header and non-blocking `ⓘ` tooltips 100% intact inside `CustomScrollView`.
   - **Explicit Client Constraint**: Strictly **NO** internal quick-jump summary bar or anchor strip inside any expanded TIER.

---

### 23.2 Sprint 18 Prioritized Backlog Summary (`US-94` – `US-96`)

| ID | User Story / Functional Requirement | Priority | Status |
| :--- | :--- | :---: | :---: |
| `US-94` | **Unmistakable Clickable Accordion Signifiers (`Expand`/`Collapse` High-Contrast Action Pill, `4 px` Left Vertical Accent Stripe, Thematic Font-Safe Material Icons & Crisp Hover Affordance)** | `P0 - Critical` | `READY` |
| `US-95` | **Plain-Language Tier Titles (`EN` & `IT`) & Live Content-Preview Chips Inside Every Accordion Header (Visible Both Collapsed & Expanded)** | `P0 - Critical` | `READY` |
| `US-96` | **Unified Visual Containment of Expanded Sections (`TIER 1`–`TIER 3` Framed Container & `TIER 4` Flush Sticky-Header Integration, Strictly NO Quick-Jump Bar) + Sprint 18 Bilingual Parity, 4-Viewport Docker Suite & Golden Visual Evidence (`77`–`80` Refreshed + `81`)** | `P0 - Critical` | `READY` |

---

### 23.3 Detailed User Stories & Acceptance Criteria (`US-94` – `US-96`)

#### `US-94` — Unmistakable Clickable Accordion Signifiers (`Expand`/`Collapse` Pill, `4 px` Accent Stripe & Thematic Icons)
- **As a** runner opening the RunAnalyzer dashboard for the first time on desktop or mobile,
- **I want** each of the 4 TIER accordion headers to look unmistakably clickable with an explicit `Expand` / `Collapse` action pill, a left vertical accent stripe, a thematic section icon, and clear hover feedback,
- **So that** I immediately understand I can open, switch, and collapse sections without guessing whether the bars are static dividers.
- **Acceptance Criteria**:
  1. **Explicit Trailing Action Pill (`Expand` / `Collapse` | `Apri` / `Chiudi`)**:
     - Replaces the Sprint 17 isolated chevron with a bordered, high-contrast action pill (`ValueKey('accordion_tier_action_pill_tier1')`..`tier4`) displaying localized **`Expand`** (`Apri`) + native `Icons.keyboard_arrow_down` when collapsed, and **`Collapse`** (`Chiudi`) + native `Icons.keyboard_arrow_up` when expanded.
     - Strictly uses native Material `Icon` widgets (zero raw Unicode `▾`/`▴` symbols).
     - Adapts cleanly on narrow mobile viewports (`375×812`) with zero text truncation or RenderFlex overflow.
  2. **`4 px` Left Vertical Accent Stripe**:
     - Every `TierSectionHeader` renders a crisp `4 px` vertical accent bar along its left edge: bright `LabTheme.primaryCyan` when expanded, subtle muted cyan/slate when collapsed.
  3. **Distinctive Font-Safe Thematic Material Icons**:
     - Renders a native Material `Icon` alongside each `TIER N` badge:
       - `TIER 1`: `Icons.monitor_heart_outlined` (or `Icons.health_and_safety_outlined`)
       - `TIER 2`: `Icons.show_chart`
       - `TIER 3`: `Icons.analytics_outlined` (or `Icons.biotech_outlined`)
       - `TIER 4`: `Icons.table_rows_outlined`
  4. **Interactive Hover, Cursor & Accessibility Contract**:
     - Preserves `ValueKey('accordion_tier_header_tier1')`..`tier4`, `SystemMouseCursors.click`, `InkWell` hover highlight (`hoverColor` subtle cyan/slate wash), localized tooltip (`accordion_expand_hint` / `accordion_collapse_hint`), and `Semantics(button: true, expanded: isExpanded)`.

#### `US-95` — Plain-Language Tier Titles & Live Content-Preview Chips
- **As a** runner scanning the 4 dashboard tiers before and after opening them,
- **I want** direct, plain-language section titles and live content-preview chips embedded inside every accordion header,
- **So that** I know immediately where my Health Score, 16 KPIs, Virtual Coach, 15-metric timeline, 7 biomechanics charts, and per-lap table live — and can even glance at my live overall score and lap count while sections are collapsed.
- **Acceptance Criteria**:
  1. **Plain-Language Full-Contrast Titles (`EN` & `IT`, Larger Readable Typography)**:
     - Replaces dim subtitle walls and abstract titles with clear, full-contrast titles (`13.5–15 px` desktop, `13–14 px` mobile, `FontWeight.w700`/`w800`, non-all-caps for effortless scanning):
       - **TIER 1**: `Health Score, 16 KPIs & Virtual Coach` | `Valutazione, 16 KPI e Virtual Coach`
       - **TIER 2**: `Run Telemetry Timeline (15 Metrics)` | `Andamento Corsa nel Tempo (15 Metriche)`
       - **TIER 3**: `Biomechanics, Symmetry & Fatigue` | `Analisi Biomeccanica, Simmetria e Fatica`
       - **TIER 4**: `Per-Lap & Per-Km Detailed Table` | `Tabella Dettaglio per Lap e Chilometro`
  2. **Live Content-Preview Chips (Visible Both Collapsed & Expanded)**:
     - Renders a compact, scannable horizontal `Wrap` (`spacing: 6`, `runSpacing: 5`) of dark-lab preview pills directly below each TIER title in **both** collapsed and expanded states:
       - **TIER 1**:
         - Live Score chip: `Score {N}/100` (`Punteggio {N}/100`, derived from `act.healthScores.overallScore.round()`, subtly highlighted with cyan/status accent)
         - `16 KPIs` (`16 KPI`)
         - `Virtual Coach` when `act.coachingPrescriptions.isEmpty`, OR `Virtual Coach ({C})` when `act.coachingPrescriptions.length > 0`
       - **TIER 2**:
         - `Multi-Metric Chart` (`Grafico Multi-Metrica`)
         - `Elevation` (`Altimetria`)
         - `Click Lap -> Map` (`Click su Lap -> Mappa`, using native `Icons.arrow_forward` or pure ASCII `->` — strictly zero raw Unicode `→`!)
       - **TIER 3**:
         - `7 Charts` (`7 Grafici`)
         - `Stiffness` (`Rigidità`)
         - `L/R Symmetry` (`Simmetria S/D`)
         - `Hip vs Leg` (`Spinta Anca/Gamba`)
         - `Decoupling` (`Deriva`)
         - `Fatigue` (`Fatica`)
       - **TIER 4**:
         - Live Lap Count chip: `{N} Laps` (singular `1 Lap` when `N == 1`) / `{N} Lap` (live count from `act.includedLapSummaries.length` / splits, updating live after lap/phase filter edits!)
         - `Heatmap Table` (`Tabella Heatmap`)
         - `Lap Map & Profile` (`Dettaglio & Mappa Lap`)
  3. **Zero Overflow & Zero Missing Glyphs**: All preview chips wrap cleanly without clipping or `RenderFlex` overflow across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` and `IT`, with zero `▯` missing-glyph boxes.

#### `US-96` — Unified Visual Containment of Expanded Sections (Strictly NO Quick-Jump Bar), Sprint 18 4-Viewport Docker Verification & Golden Visual Evidence
- **As a** runner reading charts and tables inside an expanded TIER — and as a reviewer validating Sprint 18 across desktop and mobile,
- **I want** each expanded TIER header and its body content to form one cohesive framed visual unit (with zero internal quick-jump bar clutter and full preservation of Tier 4's sticky table header and all Sprint 1–17 invariants), verified by automated 4-viewport Docker tests and refreshed Golden PNG screenshots,
- **So that** visual hierarchy is effortless and zero regressions are introduced.
- **Acceptance Criteria**:
  1. **Unified Visual Containment (`TIER 1`, `TIER 2`, `TIER 3`)**:
     - When collapsed, `TierSectionHeader` renders as a standalone rounded card (`BorderRadius.circular(10)`).
     - When `TIER 1`, `TIER 2`, or `TIER 3` is expanded, header (`BorderRadius.vertical(top: Radius.circular(10))`, `0` bottom gap) and body (`ValueKey('accordion_tier_body_tier1')`..`tier3`, `BorderRadius.vertical(bottom: Radius.circular(10))`) join seamlessly into a single framed container with:
       - Subtle dark-tinted surface distinguishing the open section from page background;
       - Matching `1.2 px` cyan-accented border (`LabTheme.primaryCyan.withOpacity(0.55–0.65)`);
       - Continuous `4 px` left vertical cyan accent stripe running unbroken from top of header to bottom of body;
       - Clean internal padding (`14–16 px` desktop, `8–10 px` mobile to protect inner chart width at `375 px`).
  2. **Flush Expanded `TIER 4` With Sticky Header 100% Preserved**:
     - When `TIER 4` is expanded, the `TIER 4` header (`BorderRadius.vertical(top: Radius.circular(10))`, `0` bottom gap) connects seamlessly flush onto `SliverSplitsHeatmapTable` (matching cyan border & left cyan accent continuity, flush top border radius on the table card) while **100% preserving Sprint 11's pinned 18/19/20-column sticky header** and non-blocking `ⓘ` tooltips during vertical scroll inside `CustomScrollView`.
  3. **Explicit Anti-Feature Guard (Strictly NO Quick-Jump Bar)**:
     - **Zero** internal quick-jump summary bar, mini-TOC, or section-anchor strip is rendered inside any expanded TIER.
  4. **100% Sprint 1–17 Invariance**:
     - Exclusive single-open behavior preserved (`TIER 1` default on new load; opening a tier collapses the previous one; clicking the active tier collapses all 4; in-session state preserved across profile, run-type, locale, and lap/phase edits; independent permanently visible footer `LlmPromptExportCard`; `LapInspectorHost` opens cleanly from `TIER 2` & `TIER 4`).
     - Zero modifications to `lib/domain/` mathematical/biomechanical/scoring/coaching/propulsion/`TP-PLA`/LLM-Export logic and zero new `pubspec.yaml` dependencies.
  5. **100% Bilingual Coverage, Automated 4-Viewport Docker Test Suite (`0` warnings) & Golden Visual Evidence**:
     - Implements all canonical Sprint 18 `EN`/`IT` copy keys (§23.4) with zero untranslated strings.
     - Dockerized unit & widget regression tests verify: `Expand`/`Collapse` (`Apri`/`Chiudi`) action pills toggling accurately; live `Score {N}/100`, `Virtual Coach ({C})`, and `{N} Laps` chips updating dynamically across fixtures and lap edits; unified expanded body containers for `TIER 1`–`TIER 3` and flush `TIER 4` sticky-header preservation; zero internal quick-jump bar; and zero RenderFlex overflows across `375×812`, `812×375`, `768×1024`, and `1440×900` in `EN` & `IT`.
     - **Golden Visual Evidence Suite (`docs/04-reviews/screenshots/`)**:
       - **Refreshed `77-sprint17-exclusive-accordion-and-loading-desktop.png`** (`1440×900` — Updated with Sprint 18 `TIER 1` unified expanded frame + plain-language titles + live `Score 84/100` / `29 Laps` chips + `Collapse` / `Expand` action pills + `4 px` cyan accent stripes + collapsed `TIER 2`–`TIER 4` standalone cards + footer `LlmPromptExportCard`, paired with loading state).
       - **Refreshed `78-sprint17-chart1-pace-hr-and-lap-inspector-15metrics-zoom-desktop.png`** (`1440×900` — Updated with Sprint 18 `TIER 2` unified expanded frame, plain-language title, `Multi-Metric Chart` / `Elevation` / `Click Lap -> Map` chips, `Collapse` pill, and Lap Inspector 15-metric zoom).
       - **Refreshed `79-sprint17-italian-tcx-15metrics-guards-and-accordion-desktop.png`** (`1440×900` — Full Italian (`IT`) localization showing `Apri`/`Chiudi` pills, `Valutazione, 16 KPI e Virtual Coach`, `Punteggio 83/100`, `27 Lap`, `Andamento Corsa nel Tempo (15 Metriche)`, `Analisi Biomeccanica, Simmetria e Fatica`, `Tabella Dettaglio per Lap e Chilometro`, and TCX Lap Inspector guards with zero `▯` missing glyphs).
       - **Refreshed `80-sprint17-mobile-portrait-accordion-and-lap-inspector-zoom.png`** (`390×844` — Smartphone Portrait verifying zero-overflow Sprint 18 headers, `Expand`/`Collapse` pills, wrapped preview chips, unified expanded container, and Lap Inspector zoom).
       - **New `81-sprint18-accordion-clarity-tier3-and-tier4-containment-desktop.png`** (`1440×900` — Dedicated Sprint 18 visual proof showcasing expanded `TIER 3` unified containment wrapping charts + expanded `TIER 4` flush sticky-header containment + all-4-collapsed standalone cards overview with independent footer `LlmPromptExportCard`).

---

### 23.4 Sprint 18 Bilingual Copy Keys (`en` / `it`)

| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `accordion_action_expand` | `Expand` | `Apri` |
| `accordion_action_collapse` | `Collapse` | `Chiudi` |
| `accordion_tier1_plain_title` | `Health Score, 16 KPIs & Virtual Coach` | `Valutazione, 16 KPI e Virtual Coach` |
| `accordion_tier2_plain_title` | `Run Telemetry Timeline (15 Metrics)` | `Andamento Corsa nel Tempo (15 Metriche)` |
| `accordion_tier3_plain_title` | `Biomechanics, Symmetry & Fatigue` | `Analisi Biomeccanica, Simmetria e Fatica` |
| `accordion_tier4_plain_title` | `Per-Lap & Per-Km Detailed Table` | `Tabella Dettaglio per Lap e Chilometro` |
| `accordion_chip_score` | `Score {Score}/100` | `Punteggio {Score}/100` |
| `accordion_chip_16_kpis` | `16 KPIs` | `16 KPI` |
| `accordion_chip_virtual_coach` | `Virtual Coach` | `Virtual Coach` |
| `accordion_chip_virtual_coach_count` | `Virtual Coach ({Count})` | `Virtual Coach ({Count})` |
| `accordion_chip_multi_metric_chart` | `Multi-Metric Chart` | `Grafico Multi-Metrica` |
| `accordion_chip_elevation` | `Elevation` | `Altimetria` |
| `accordion_chip_click_lap_map` | `Click Lap -> Map` | `Click su Lap -> Mappa` |
| `accordion_chip_7_charts` | `7 Charts` | `7 Grafici` |
| `accordion_chip_stiffness` | `Stiffness` | `Rigidità` |
| `accordion_chip_lr_symmetry` | `L/R Symmetry` | `Simmetria S/D` |
| `accordion_chip_hip_vs_leg` | `Hip vs Leg` | `Spinta Anca/Gamba` |
| `accordion_chip_decoupling` | `Decoupling` | `Deriva` |
| `accordion_chip_fatigue` | `Fatigue` | `Fatica` |
| `accordion_chip_laps_plural` | `{Count} Laps` | `{Count} Lap` |
| `accordion_chip_laps_singular` | `1 Lap` | `1 Lap` |
| `accordion_chip_heatmap_table` | `Heatmap Table` | `Tabella Heatmap` |
| `accordion_chip_lap_map_profile` | `Lap Map & Profile` | `Dettaglio & Mappa Lap` |
