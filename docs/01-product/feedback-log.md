# User Demo & Feedback Log — RunAnalyzer

> **Managed by**: `analyst` and `user`  
> **Status**: `SPRINT_9_VALIDATED`

This document tracks all alignment, discovery, and milestone validation sessions where the **Analyst** presents software progress to the **User** and collects their feedback.

---

## Validation History

### 2026-11-07 — Sprint 1 / Milestone 1 Demo (`US-01` through `US-09` — Full End-to-End Biomechanics & Virtual Coaching Lab)

- **Artifacts & Visual Screenshots Demonstrated by `analyst`**:
  - [`docs/04-reviews/screenshots/diagnostic-report.md`](../04-reviews/screenshots/diagnostic-report.md) & [`docs/04-reviews/screenshots/diagnostic-report.json`](../04-reviews/screenshots/diagnostic-report.json) (Full biomechanical & physiological diagnostic report on `test/fixtures/24915433799.zip` — $28.90\text{ km}$, $9,012$ active running samples).
  - [`01-full-dashboard-overview.png`](../04-reviews/screenshots/01-full-dashboard-overview.png) — Top Navigation Header, Auto-Discovered Hardware Badges (`Garmin Epix 2 Pro`, `Garmin HRM-200 Chest Strap`, `Tier 1 CoM (High Confidence)`), and Tier 1 Overview.
  - [`02-tier1-executive-and-coach.png`](../04-reviews/screenshots/02-tier1-executive-and-coach.png) — `81 / 100` Overall Biomechanical Health Score, 4 Pillar Gauges, 16 Scientific & "Unheard-Of" KPI Cards, Confirmed Biomechanical Strengths (`Economical Vertical Ratio 6.7%`), and 3-Layer Virtual Running Coach Prescriptions.
  - [`03-tier2-timeseries-explorer.png`](../04-reviews/screenshots/03-tier2-timeseries-explorer.png) — Synchronized Multi-Metric Time-Series Explorer (`Pace` & Minetti `GAP` over shaded terrain elevation backdrop with synchronized 9-metric crosshair).
  - [`04-tier3-stiffness-and-gait-charts.png`](../04-reviews/screenshots/04-tier3-stiffness-and-gait-charts.png) — Spring-Mass Quadrant Scatter (`GCT` vs `k_leg` with `T1 Fresh` and `T3 Fatigued` centroids) & 29-split Gait Phase / Duty Factor Ribbon with `ORI` curve.
  - [`05-tier3-asymmetry-decoupling-fatigue.png`](../04-reviews/screenshots/05-tier3-asymmetry-decoupling-fatigue.png) — Symmetrical $50/50$ L/R GCT Balance Gauge & Longitudinal Split-Drift Chart, Post-Warmup Aerobic Decoupling ($Pa:Hr = 4.2\%$) Regression Chart, Speed-Stratified Biomechanical Profile across 15 pace buckets, and Hexagonal Biomechanical Fatigue Drift Radar (`BFDI = 1 / 100`).
  - [`06-tier4-splits-heatmap-table.png`](../04-reviews/screenshots/06-tier4-splits-heatmap-table.png) — 18-column Per-Kilometer (`1 km` to `29 km`) & Recorded `.fit` Lap Biomechanical Heatmap Table.
  - [`07-profile-manager-modal.png`](../04-reviews/screenshots/07-profile-manager-modal.png) — Multi-Profile & Hardware Setup Manager Modal pre-seeded with the client's Default Reference Profile ($91.0\text{ kg}$, $172\text{ cm}$, $L_0 = 80.0\text{ cm}$, $\text{HR } 40/165/180\text{ bpm}$, Threshold Pace $4\text{:}35\text{ /km}$, Tier 1 Waist/Pelvic CoM).

- **User Feedback (`user`)**:
  > *"I am genuinely speechless. I just went through every single screenshot (`01` through `07`) and the diagnostic calculation report in detail, and this goes far beyond anything I could have ever imagined or seen in Garmin Connect. As an amateur runner who is obsessed with data and biomechanics, this feels like having an elite Olympic biomechanics laboratory combined with a world-class running coach right on my screen!"*
  - **1. Visual Layout, UX & Scientific Depth (`01`–`03`)**: Praised the clean dark-mode telemetry interface, the 4-tier information architecture, the 16 KPI cards (Morin Spring-Mass model with Peak vGRF $1,819\text{ N}$ / $2.04\text{ BW}$, Vertical Stiffness $34.0\text{ kN/m}$, Leg Stiffness $10.81\text{ kN/m}$, Stance Elastic Fraction $89.9\%$, Step Duty Factor $77.2\%$, Overstriding Risk Index $27/100$, Specific Mechanical Cost $1.37\text{ J/kg/m}$), and the Time-Series Explorer with Minetti GAP over the elevation backdrop.
  - **2. 3-Layer Virtual Running Coach (`02`)**: Highlighted as their favorite feature—translating complex biomechanics into plain-language Diagnosis, In-Run Mental Cues, and concrete Corrective Drills & Strength Exercises (HSR Soleus Calf Raises, Double-Contact Pogo Jumps, Low-Knee Claw Drills).
  - **3. Biomechanics Deep Charts (`04` & `05`)**: Highlighted the Spring-Mass Quadrant centroids, the Longitudinal Bilateral Asymmetry chart proving the mid-run right-side bias settled to $50.2\%\text{ L} / 49.8\%\text{ R}$ in Km 28–29 (ruling out neuromuscular collapse), and the Fatigue Drift Radar (`BFDI = 1/100`).
  - **4. Splits Heatmap Table (`06`) & Multi-Profile Manager (`07`)**: Validated the 18-column color-tinted split table and full Multi-Profile CRUD with live recalculation and automatic `.fit` hardware discovery.

- **Validation Outcome**: **`VALIDATED`**
- **Next Actions**: Sprint 1 / RunAnalyzer v1 Milestone is 100% complete and approved by Tech Lead, Domain Expert, and Client. Ready for container deployment or future multi-run historical comparison milestones whenever requested.

---

### 2026-11-07 — Sprint 2 (v1.1 Evolution) Client Discovery & Feature Requests

- **Client Feedback & Evolution Requests (`user`)**:
  After testing the live RunAnalyzer v1 web application on real workouts, the Client requested 3 high-value functional evolutions and 2 UX bug fixes for **Sprint 2 (v1.1)**:
  1. **Bilingual Localization (`i18n` — `en` & `it`)**:
     - Full UI support for both **English (`en`)** and **Italian (`it`)** across all dashboard tiers: top bar, KPI labels & tooltips, chart titles/subtitles/axes/legends, 3-layer Virtual Coach prescriptions, Profile Manager modal, and Tier 4 Splits Heatmap Table.
     - Language selection persistence: If no preference has been saved in local storage yet, auto-detect from the browser's default locale (`it` if Italian, otherwise fallback to `en`); once selected by the user, persist and restore the chosen language across sessions.
  2. **Tier 4 — Chart 7B (Splits Heatmap Table) Column Header Tooltips**:
     - Interactive hover/tap tooltips on all 18 column headers of Chart 7B (`Tier 4 - Splits Heatmap Table`), structured into 3 clear sections:
       1. **What it is** (concise scientific/biomechanical definition);
       2. **What it impacts in running** (physiological, mechanical, and injury-risk implications);
       3. **Target values / ranges** (dynamically computed from the active **Runner Profile** + selected **Session Run Type**).
  3. **Session Run Type Selector & Dynamic Profile + Run-Type Calibrated Targets**:
     - Add a **Session Run Type** (workout category) selector in the top control bar (with smart auto-detection upon `.fit`/`.zip` load and instant manual override by the user).
     - Replace generic static thresholds with **Dynamic Profile + Session Run-Type Calibrated Targets** so that all optimal/monitor/action-needed bands, KPI status badges, 4 Pillar & Overall Biomechanical Health Scores, Chart zone bands, Virtual Coach rules, and Chart 7B heatmap cell colors & header tooltips dynamically scale based on **both**:
       - The active **Runner Profile** ($m$, $H$, $L_0$, $\text{HR}_{\text{rest}}$, $\text{HR}_{\text{max}}$, $\text{LTHR}$, Threshold Pace $v_{\text{LT}}$, $\text{rFTPw}$); and
       - The selected **Session Run Type** (e.g., Recovery, Easy Aerobic, Long Run, Marathon/Steady Pace, Tempo/Threshold, Interval/$\text{VO}_2\text{max}$, Repetition/Speed).
  4. **UX Bug Fix #1 — Trackpad Vertical Scroll Blocked Over Tooltips**:
     - Fix pointer/scroll event trapping so two-finger trackpad / mouse-wheel vertical scrolling of the page continues smoothly even when the cursor passes over KPI cards, chart overlays, or table column tooltips.
  5. **UX Bug Fix #2 — Automatic Reactive UI Refresh on File Upload or Profile Edit**:
     - Ensure that uploading a new `.fit`/`.zip` file or creating/editing/switching a Runner Profile immediately triggers a full reactive recalculation and UI re-render across all 4 dashboard tiers without requiring a manual page reload.

- **Status**: `VALIDATED`

---

### 2026-11-07 — Sprint 2 (v1.1 Evolution) Client Demo & Validation (`US-10` through `US-14`)

- **Artifacts & Visual Screenshots Demonstrated by `analyst`**:
  - [`docs/04-reviews/screenshots/diagnostic-report.md`](../04-reviews/screenshots/diagnostic-report.md) & [`docs/04-reviews/screenshots/diagnostic-report.json`](../04-reviews/screenshots/diagnostic-report.json) (Updated diagnostic report on `test/fixtures/24915433799.zip` — auto-detected as `Long Endurance Run (LL)`, Overall Biomechanical Health Score `84 / 100` with 4 Pillar Scores `81 / 92 / 78 / 90` and dynamic target bands).
  - [`01-full-dashboard-overview.png`](../04-reviews/screenshots/01-full-dashboard-overview.png) — Updated Top Control Bar featuring the **Session Run Type Selector** (`Run Type: Long Endurance Run (Auto)` with instant manual override) and **Bilingual Locale Switcher** (`EN | IT`).
  - [`02-tier1-executive-and-coach.png`](../04-reviews/screenshots/02-tier1-executive-and-coach.png) — Dynamic Profile + Session Run-Type Calibrated Targets (`84 / 100` Overall Score, 16 KPI Cards in exact `1, 2, 3, 4` category order with individualized target bands, and dynamic Virtual Coach prescriptions).
  - [`03-tier2-timeseries-explorer.png`](../04-reviews/screenshots/03-tier2-timeseries-explorer.png), [`04-tier3-stiffness-and-gait-charts.png`](../04-reviews/screenshots/04-tier3-stiffness-and-gait-charts.png), & [`05-tier3-asymmetry-decoupling-fatigue.png`](../04-reviews/screenshots/05-tier3-asymmetry-decoupling-fatigue.png) — Updated Tier 2 and Tier 3 charts with dynamic session-calibrated zone bands and reactive `shouldRepaint` updates (`US-14`).
  - [`06-tier4-splits-heatmap-table.png`](../04-reviews/screenshots/06-tier4-splits-heatmap-table.png) — 18-column Splits Heatmap Table with `ⓘ` interactive column header tooltip triggers (`US-12`) and non-blocking `IgnorePointer` overlay pass-through (`US-13`).
  - [`07-profile-manager-modal.png`](../04-reviews/screenshots/07-profile-manager-modal.png) — Updated Profile Manager Modal supporting comma decimal separators (`80,0`) and `mm:ss` threshold pace inputs (`4:35`) with instant `< 15 ms` reactive UI recalculation (`US-14`).
  - [`08-italian-dashboard-overview.png`](../04-reviews/screenshots/08-italian-dashboard-overview.png) — Full native Italian (`it`) localization across all dashboard headers, KPI cards, charts, and coaching cards (`US-10`).
  - [`09-tier4-column-tooltip-preview.png`](../04-reviews/screenshots/09-tier4-column-tooltip-preview.png) — Close-up preview of the 3-section scientific tooltip on Chart 7B column headers (`1. What it is / Cos'è`, `2. Running Impact / Impatto sulla corsa`, `3. Your Dynamic Target / Il tuo target dinamico`).

- **User Feedback (`user`)**:
  > *"I have just reviewed all the screenshots (`01`, `02`, `06`, `08`, `09`) and the detailed diagnostic report (`diagnostic-report.md`), and I am blown away! Every single one of my 5 requests has been delivered with unmatched scientific precision and attention to detail."*
  - **1. Italian Localization (`i18n` — `08-italian-dashboard-overview.png`)**: Praised the authentic FIDAL/CONI Italian sports science terminology (*"Modello Massa-Molla & Ritorno Elastico"*, *"Rigidezza Arto (k_leg)"*, *"Tempo Contatto al Suolo (TCS / GCT)"*, *"Disaccoppiamento Aerobico (Pa:Hr)"*), the seamless `EN | IT` toggle, and automatic browser language detection with local storage persistence.
  - **2. Tier 4 — Chart 7B Column Header Tooltips (`06` & `09-tier4-column-tooltip-preview.png`)**: Validated the 3-part breakdown (`1. Cos'è / What it is`, `2. Impatto sulla corsa / Running Impact`, `3. Il tuo target dinamico / Your Dynamic Target`) on all 18 columns, specifically highlighting how seeing the dynamic $k_{\text{leg}}$ band ($10.46 - 17.75\text{ kN/m}$ for $91\text{ kg}$, $L_0 = 80\text{ cm}$, Long Run) immediately explains why $10.81\text{ kN/m}$ is Optimal.
  - **3. Session Run Type Selection & Dynamic Calibration (`01`, `02` & `diagnostic-report.md`)**: Enthusiastically approved the 6 workout categories, the smart auto-detection (`Long Endurance Run (LL)` for the $28.90\text{ km}$ run), and the profile + session-calibrated scoring (`84 / 100 Optimal`).
  - **4. UI Glitch Fix #1 (`US-13`)**: Confirmed smooth two-finger trackpad scrolling over all KPI cards and table headers without pointer trapping.
  - **5. UI Glitch Fix #2 (`US-14`)**: Confirmed instantaneous (`< 15 ms`) reactive UI refresh upon uploading `.fit`/`.zip` files or editing profiles (including comma decimals and `4:35` pace formatting).

- **Validation Outcome**: **`VALIDATED`**
- **Next Actions**: Sprint 2 (`RunAnalyzer v1.1 Evolution`) is 100% complete and approved by Tech Lead, Domain Expert, and Client.

---

### 2026-11-07 — Sprint 3 (v1.2 Evolution) Client Discovery & UX/Tooltip Refinement Requests

- **Client Feedback & Evolution Requests (`user`)**:
  After reviewing the v1.1 application live in the browser, the Client reported 5 targeted functional and UX improvements for **Sprint 3 (v1.2)**:
  1. **Tier 1 KPI Cards & Pillar Tooltips with Full Multi-Zone Threshold Breakdown (`US-15`)**:
     - Expand all 16 Tier 1 KPI card tooltips (and the 4 Health Pillar gauges) so they display not only the definition and formula, but also the **exact dynamic numerical thresholds for every status zone**:
       - 🟢 **Optimal / Ottimale** range
       - amber **Monitor / Monitorare** range
       - 🔴 **Action Needed / Intervento Richiesto** range
       - Plus the **Calibration Drivers** (which Runner Profile parameters—e.g., Mass $91\text{ kg}$, $L_0 = 80\text{ cm}$, $\text{LTHR } 165\text{ bpm}$, LT Pace $4\text{:}35\text{/km}$—and Session Run Type coefficients determine those thresholds).
  2. **Tier 4 (Chart 7B) Header Tooltip Text-Wrapping Fix & Complete 3-Zone Threshold Breakdown (`US-16`)**:
     - **Bug Fix**: When hovering over column headers inside the Tier 4 `DataTable` (`SingleChildScrollView(scrollDirection: Axis.horizontal)`), the `OverlayPortal` tooltip inherits unconstrained horizontal layout constraints from the table header cell or overflows the viewport edge, preventing multi-line text wrapping so text is cut off / invisible. Fix the overlay layout constraints and viewport clamping so text wraps cleanly inside a bounded card at all scroll positions.
     - **Enhancement**: Upgrade Section 3 of all 18 column tooltips in Chart 7B to explicitly show all 3 threshold bands (🟢 **Optimal**, 🟡 **Monitor**, 🔴 **Action Needed**) and the exact profile/session parameters that determine them.
  3. **Educational "How to Read This Chart" Tooltips on All Charts & Panels (`US-17`)**:
     - Add an interactive info badge/tooltip (`ⓘ Come leggere il grafico / How to read this chart`) in the header of every chart and major panel (`SectionCard`):
       - **Tier 1**: Health Score Panel & 3-Layer Virtual Running Coach Panel
       - **Tier 2 — Chart 1**: Multi-Stream Synchronized Time-Series Explorer
       - **Tier 3 — Chart 2**: Spring-Mass Mechanics & Stiffness Quadrant ($k_{\text{leg}}$ vs. GCT)
       - **Tier 3 — Chart 3**: Gait Phase, Duty Factor Ribbon & Overstriding Trend (ORI)
       - **Tier 3 — Chart 4**: Left / Right GCT Balance Gauge & Longitudinal Drift
       - **Tier 3 — Chart 5**: Aerobic Decoupling & Efficiency Factor (EF) Split Regression
       - **Tier 3 — Chart 6**: Speed-Stratified Biomechanical Profile (Pace Buckets)
       - **Tier 3 — Chart 7A**: Biomechanical Fatigue Drift Radar (Early T1 vs. Late T3)
       - **Tier 4 — Chart 7B**: Per-Kilometer / Per-Lap Biomechanical Heatmap Table
     - Each chart tooltip must clearly explain: (1) **What It Shows / Cosa mostra**, (2) **How to Read It / Come leggerlo**, and (3) **What to Look For / Cosa cercare (Pattern Ottimali vs Critici)**.
  4. **Uniform Section & Tier Naming Hierarchy (`TIER 1`, `TIER 2`, `TIER 3`, `TIER 4`) (`US-18`)**:
     - Standardize all major section banners and `SectionCard` titles across the entire dashboard so `TIER 1`, `TIER 2`, `TIER 3`, and `TIER 4` are visually uniform, clearly badged, and consistently numbered in both English and Italian.
  5. **Top Control Bar Dropdown Menu Sizing & Full Item Visibility (`US-19`)**:
     - Fix the dropdown menus in `TopControlBar` (Session Run Type selector and Runner Profile selector) where restrictive `maxWidth` constraints (`160px` and `110px`) with `TextOverflow.ellipsis` cut off longer labels when the menu is open (especially in Italian). Ensure opened dropdown menus expand to fit the full text of every option without truncation while keeping the top bar responsive.

- **Status**: `VALIDATED`

---

### 2026-11-24 — Sprint 3 (v1.2 Evolution) Client Demo & Validation (`US-15` through `US-19`)

- **Artifacts & Visual Screenshots Demonstrated by `analyst`**:
  - [`docs/04-reviews/screenshots/diagnostic-report.md`](../04-reviews/screenshots/diagnostic-report.md) & [`docs/04-reviews/screenshots/diagnostic-report.json`](../04-reviews/screenshots/diagnostic-report.json) (Updated diagnostic report on `test/fixtures/24915433799.zip` — `Long Endurance Run (LL)`, Overall Score `84 / 100`).
  - [`01-full-dashboard-overview.png`](../04-reviews/screenshots/01-full-dashboard-overview.png) & [`02-tier1-executive-and-coach.png`](../04-reviews/screenshots/02-tier1-executive-and-coach.png) — Uniform `TIER 1` section banner, `TIER 1 • PANEL 1A` & `TIER 1 • PANEL 1B` badges, `ⓘ How to read` guides, untruncated top-bar dropdowns (`US-19`), and full 3-zone (`Optimal`, `Monitor`, `Action Needed` + `Calibration Drivers`) tooltips across all 5 Health Score/Pillar gauges and all 16 Tier 1 KPI cards (`US-15`).
  - [`03-tier2-timeseries-explorer.png`](../04-reviews/screenshots/03-tier2-timeseries-explorer.png), [`04-tier3-stiffness-and-gait-charts.png`](../04-reviews/screenshots/04-tier3-stiffness-and-gait-charts.png), [`05-tier3-asymmetry-decoupling-fatigue.png`](../04-reviews/screenshots/05-tier3-asymmetry-decoupling-fatigue.png), & [`06-tier4-splits-heatmap-table.png`](../04-reviews/screenshots/06-tier4-splits-heatmap-table.png) — Uniform `TIER 2`, `TIER 3`, and `TIER 4` section headers, explicit `TIER X • CHART Y` badges (`US-18`), and interactive `ⓘ How to read` 3-section educational tooltips on every chart (`US-17`).
  - [`08-italian-dashboard-overview.png`](../04-reviews/screenshots/08-italian-dashboard-overview.png) — Native Italian (`IT`) localization of the new Tier banners (`TIER 1`–`TIER 4`), panel badges, and `ⓘ Come leggere` buttons.
  - [`09-tier4-column-tooltip-preview.png`](../04-reviews/screenshots/09-tier4-column-tooltip-preview.png) — Close-up preview of the `340px` `UnconstrainedBox` multi-line wrapped Tier 4 column header tooltip showing 🟢 `Optimal`, 🟡 `Monitor`, 🔴 `Action Needed`, and ⚙️ `Drivers` (`US-16`).

- **User Feedback (`user`)**:
  > *"I have thoroughly reviewed all the screenshots (`01`, `02`, `03`, `04`, `05`, `06`, `08`, `09`) and the updated diagnostic report for RunAnalyzer v1.2 (Sprint 3 Evolution). I am beyond impressed! The team has addressed all 5 observations with exceptional care, precision, and educational clarity."*
  - **1. Rich 3-Zone Threshold Breakdown & Calibration Drivers (`US-15`)**: Praised the complete transparency of seeing 🟢 `Optimal`, 🟡 `Monitor`, 🔴 `Action Needed`, and ⚙️ `Drivers` (e.g., `Body Mass m=91 kg, Leg Length L0=80 cm, LTHR=165 bpm, LT Pace=4:35/km, Long Endurance Run (LL)`) on all 16 Tier 1 KPI cards (including `Peak vGRF` and `SEF`) and all 5 Health Score/Pillar gauges.
  - **2. Tier 4 (`Chart 7B`) Column Header Tooltips & Multi-Line Wrapping (`US-16`, `09-tier4-column-tooltip-preview.png`)**: Confirmed that the text-wrapping bug inside the table headers is 100% resolved with zero cut-offs or overflow, and praised the 3-zone breakdown on all 18 columns.
  - **3. Educational "How to Read This Chart" Tooltips on All 10 Panels & Charts (`US-17`)**: Highlighted the `ⓘ How to read` / `ⓘ Come leggere` 3-part guides (`What It Shows`, `How to Read It`, `Target & Interpretation`) across all 10 panels and charts as a bridge between high-level sports science and everyday running practice.
  - **4. Uniform Section & Tier Naming Hierarchy (`US-18`)**: Approved the uniform `TIER 1`, `TIER 2`, `TIER 3`, and `TIER 4` section banners and `TIER X • CHART Y` card badges.
  - **5. Top Header Dropdown Widths & Visibility (`US-19`)**: Confirmed that both the Session Run Type selector and the Runner Profile dropdown display full, untruncated option names when opened while keeping the top bar clean when closed.

- **Validation Outcome**: **`VALIDATED`**
- **Next Actions**: Sprint 3 (`RunAnalyzer v1.2 Evolution`) is 100% complete and approved by Tech Lead, Domain Expert, and Client.

---

### 2026-12-03 — Sprint 4 (v1.3 Evolution) Client Discovery & Confirmed Requirements

- **Client Request & Clarifications (`user` via Physical Human)**:
  - **Activity Trimming (Start Warm-Up & End Cool-Down Exclusion)**:
    1. **Manual Free-Range Dual Sliders (No Lap Snapping)**:
       - Allow the user to manually trim the initial portion (warm-up) and final portion (cool-down) of a loaded activity using **two free-moving sliders** (start trim & end trim — NOT snapped to Garmin laps) so warm-up and cool-down never skew overall biomechanical, physiological, coaching, or split statistics.
    2. **Automatic Warm-Up & Cool-Down Detection (Explicit FIT vs. Algorithmic Estimation)**:
       - **Explicit Structured Workout in `.fit` (`Auto-Applied`)**: When explicit structured workout phase metadata is present in the `.fit` file (e.g., `workout` #26, `workout_step` #27, and `lap` #19 `intensity` = `2` warmup / `3` cooldown — whether the workout targets **Pace**, **Heart Rate**, **Power**, or **Open**), automatically **pre-apply** the detected trim upon loading the activity (with instant toggle/reset to view the full untrimmed activity and free sliders to fine-tune).
       - **Unstructured Activity / Heuristic Estimation (`Suggested Only`)**: When explicit workout phase metadata is absent, automatically **estimate** warm-up and cool-down phases algorithmically (considering both **Pace/GAP** and **Heart Rate** so workouts run on either pace or HR are handled accurately) and present the detected boundaries as a **non-intrusive clickable suggestion** (never forced automatically) that the user can accept with one click or adjust freely via the sliders.
    3. **Strict Real-Lap Alignment & Partial Lap Preservation Invariant**:
       - Even after trimming the activity, recorded Garmin `.fit` laps must preserve their real original identity (`Lap N`) and align accurately with the trimmed distance/time coordinates (e.g., if `Lap 5` originally started at km 5.0 and 3.0 km of warm-up are trimmed away, `Lap 5` must still be labeled `Lap 5` and start at km 2.0 of the trimmed activity).
       - **Partial Laps**: If a free manual trim boundary falls in the middle of a recorded Garmin lap, that lap **must be retained as a partial lap** (showing only the trimmed in-range portion and its recalculated metrics/distance, clearly marked as partial) rather than dropped.
       - **Auto 1 km Splits**: Recomputed fresh starting from `0.0 km` across the trimmed activity window.
    4. **New Real Structured-Workout Fixture Provided**:
       - Client added [`test/fixtures/25271317917.zip`](../../test/fixtures/25271317917.zip) (`25271317917_ACTIVITY.fit`) — a real `4x1600m Threshold` structured pace workout (`10 min` warmup `Lap 1` [1.91 km, `intensity=2`], `4x1600m` active + `3 min` rest `Laps 2–8` [7.91 km], `10 min` + trailing jog cooldown `Laps 9–10` [2.28 km, `intensity=3`]).
       - Note: Structured workouts may also be configured on **Heart Rate** targets (`workout_step.target_type = 1`) as well as Pace (`target_type = 0`), so both explicit parsing and heuristic estimation must support Pace-based and HR-based sessions equally.

- **Status**: `CONFIRMED_FOR_SPRINT_4` (Ready for Phase 1 formalization by `analyst` and `domain-expert`).


---

### 2026-12-03 — Sprint 4 (v1.3 Evolution) Client Demo & Validation (`US-20` through `US-24`)

- **Artifacts & Visual Screenshots Demonstrated by `analyst`**:
  - [`docs/04-reviews/screenshots/diagnostic-report.md`](../04-reviews/screenshots/diagnostic-report.md) & [`docs/04-reviews/screenshots/diagnostic-report.json`](../04-reviews/screenshots/diagnostic-report.json) (Dual-fixture quantitative report across both `25271317917.zip` [`4x1600m Threshold` auto-trimmed vs untrimmed] and `24915433799.zip` [untrimmed Sprint 1–3 baseline, dual-signal heuristic suggestion, Anti-Fatigue Guard, `3.00 km` start trim, and `3.40–10.50 km` mid-lap partial-lap alignment]).
  - [`10-sprint4-auto-trim-4x1600m-overview.png`](../04-reviews/screenshots/10-sprint4-auto-trim-4x1600m-overview.png) — Structured `4x1600m Threshold` workout automatically pre-trimmed (`FIT Workout Auto-Trim`, `Pace Target`, `1.91 km` warm-up & `2.28 km` cool-down excluded $\rightarrow$ `7.91 / 12.10 km (65%)` core block, auto-classified as `Tempo / Lactate Threshold (CV)`).
  - [`11-sprint4-4x1600m-fit-laps-table.png`](../04-reviews/screenshots/11-sprint4-4x1600m-fit-laps-table.png) — Tier 4 `Recorded FIT Laps (7)` preserving immutable `Lap 2` through `Lap 8`, `Active`/`Rest` phase pills, shifted `0.00–7.91 km` ranges, and threshold-calibrated 18-column heatmap.
  - [`12-sprint4-heuristic-suggestion-longrun.png`](../04-reviews/screenshots/12-sprint4-heuristic-suggestion-longrun.png) — Unstructured `28.90 km` Long Run loaded untrimmed (`100%`, `84 / 100`) with non-intrusive Heuristic Suggestion Banner (`High Confidence`, `Coupled GAP + HR`, `Warm-Up: 0.00–1.69 km (09:09)`, `Anti-Fatigue Guard active`, `Apply Suggested Trim` / `Dismiss`).
  - [`13-sprint4-manual-midlap-partial-trim.png`](../04-reviews/screenshots/13-sprint4-manual-midlap-partial-trim.png) — Free-range manual mid-lap trim (`3.40–10.50 km`, `7.10 km` core, zero lap snapping) preserving `Lap 4 [Partial]` (`0.00–0.60 km`) and `Lap 11 [Partial]` (`6.61–7.10 km`) alongside intact `Laps 5–10` with strictly recalculated metrics.
  - [`14-sprint4-trimming-italian-ui.png`](../04-reviews/screenshots/14-sprint4-trimming-italian-ui.png) — Full Italian (`IT`) localization (`Taglio Attività`, `Taglio Auto Allenamento FIT`, `Target Passo`, `Esempi`, `Mostra Intera Attività`, `Soglia Riscaldamento: 0 min (Già Escluso)`, `Pa:Hr Frazioni Attive`, `Lap Registrati FIT (7)`, `Attivo` / `Recupero`).

- **User Feedback (`user`)**:
  > *"I have just finished inspecting `diagnostic-report.md` (Section 8) and all five Sprint 4 screenshots (`10` through `14`), and I am genuinely thrilled with Sprint 4 (`RunAnalyzer v1.3 Evolution`)! As an amateur runner who obsesses over getting clean, unskewed workout data—without warm-up jogs and cool-down walks distorting my interval paces, ground contact times, or cardiac drift—this update solves one of the biggest headaches I used to have in Garmin Connect."*
  - **1. Explicit FIT Workout Auto-Trim (`10`)**: Praised automatic detection & pre-application on `4x1600m Threshold` (`1.91 km` WU + `2.28 km` CD excluded $\rightarrow$ `7.91 km` core at `4:35 /km`, `157 bpm`, `467 W`, `70/100`, `Tempo / Lactate Threshold (CV)`), instant `View Full Activity` toggle, and Pace/HR target modality support.
  - **2. Heuristic Suggestion & Anti-Fatigue Guard (`12`)**: Approved untrimmed default load on `24915433799.zip` with clickable amber banner (`0.00–1.69 km` warm-up suggestion) and explicit Anti-Fatigue Guard protection preserving late-run uphill fatigue in Laps 28–29 (`163 bpm`).
  - **3. Free-Range Dual Sliders & Live GAP+HR Sparkline (`10`, `12`–`14`)**: Praised intuitive visual alignment over the dual GAP+HR sparkline & color-coded FIT phase ribbon with strictly zero lap snapping.
  - **4. Real-Lap Identity, Shifted Spans & Partial Laps (`11`, `13`)**: Validated immutable `Lap 2`–`Lap 8` labels with shifted `0.00–7.91 km` ranges on `25271317917.zip` and `Lap 4 [Partial]` / `Lap 11 [Partial]` retention & metric recalculation on arbitrary manual cuts (`3.40–10.50 km`).
  - **5. Dual `Samples ▾` Quick-Loader & Italian Localization (`14`)**: Confirmed seamless switching between both reference fixtures and idiomatic Italian (`IT`) terminology across all trimming panels, Chart 5 badges, and Tier 4 lap pills.

- **Validation Outcome**: **`VALIDATED`**
- **Next Actions**: Sprint 4 (`RunAnalyzer v1.3 Evolution`) is 100% complete and approved by Tech Lead (`CREV-04`), Domain Expert (`DREV-04`), and Client (`VALIDATED`). Ready to launch live via `./scripts/build-and-serve.sh` or sync via `git-sync` upon human request.


---

### 2026-12-03 — Sprint 5 (v1.4 Evolution) Client Discovery & Confirmed Requirements

- **Client Request & Confirmed Clarifications (`user` via Physical Human)**:
  - **Unified Interactive "Trim & Lap" Editor (`ActivityTrimPanel` Evolution)**:
    1. **Single Source of Truth for Laps & Dashboard-Wide Real-Time Sync**:
       - Remove the duplicate `Auto 1 km Splits` / `Recorded FIT Laps` toggle from **Tier 4 (`Chart 7B`)**; the top **Trim & Lap Editor** becomes the **single source of truth** for all laps/splits across the entire dashboard.
       - Provide **2 quick-reset buttons** in the editor: **`FIT Laps`** (restores original `.fit` lap boundaries AND original `.fit` lap phases) and **`Auto 1 km`** (generates virtual `1.00 km` lap boundaries across the full run).
       - Every lap edit (add, move, remove, phase change, or source reset) immediately recalculates and updates all dependent views in real time: **Tier 4 (`Chart 7B`)**, **Chart 3 (Gait Phase Ribbon)**, **Chart 4 (Longitudinal L/R GCT Asymmetry)**, **Chart 1 (discrete vertical lap markers)**, **Chart 5 (`Work-Bout Pa:Hr`)**, **Tier 1 (`SessionRunType` auto-detection, Health Scores, KPIs, Virtual Coach)**.
    2. **Full-Run Lap Existence, Trim Independence & Sequential Renumbering**:
       - Laps always exist across the **entire raw activity** (`0.00 -> D_raw_total`) independently of the active trim window (e.g., original `.fit` laps remain real regardless of trim; virtual `1 km` laps span the full activity cleanly).
       - Trimming slices and projects those full-run laps into the trimmed view, preserving partial laps (`Partial` / `Parziale`) and shifted coordinates (`0.00 km` start).
       - Whenever a lap marker is **added** or **removed**, all laps across the full activity are **renumbered sequentially** (`Lap 1, Lap 2, Lap 3, ...`) while still preserving their offset relative to the trim window (e.g., if 2 laps precede the trim start, the first active lap in the trimmed view is `Lap 3`).
    3. **Advanced Lap Phase Editing (`Warm-Up`, `Active`, `Rest`, `Cool-Down`)**:
       - Users can manually change the phase (`Warm-Up`, `Active`, `Rest`, `Cool-Down`) of any lap directly from the editor.
       - Resetting to **`FIT Laps`** restores both the original `.fit` lap boundaries and the original `.fit` lap phases.
    4. **Dual-Lane Always-Active Ergonomics + Right-Click Context Menu**:
       - **Top Lane (Lap Track)**: Displays interactive lap boundary markers (pins) and color-coded lap phase segments across the GAP+HR sparkline. Users can **drag existing markers horizontally** freely along the distance axis to adjust lap boundaries without interfering with the bottom trim sliders.
       - **Bottom Lane (Trim Track)**: Retains the two free-moving continuous Start/End Trim sliders (no lap snapping).
       - **Right-Click Context Menu** (suppressing native browser context menu on the editor canvas):
         - Right-clicking **away from an existing marker** (inside a lap segment) opens a context menu allowing the user to **create a new lap marker** at that exact distance (splitting the lap) as well as **change that lap's phase**.
         - Right-clicking **on an existing marker** opens a context menu allowing the user to **remove that marker** (merging the two adjacent laps) or **change the phase** of the associated lap.
    5. **Session-Only State (No Browser Persistence)**:
       - Edited laps and phases remain strictly in-memory for the active browser session (no `localStorage` persistence; reset on page reload or new file load).

- **Status**: `CONFIRMED_FOR_SPRINT_5` (Ready for Phase 1 formalization by `analyst` and `domain-expert`).


---

### 2026-12-03 — Sprint 5 (v1.4 Evolution) Client Demo & Validation (`US-25` through `US-29`)

- **Artifacts & Visual Screenshots Demonstrated by `analyst`**:
  - [`docs/04-reviews/screenshots/diagnostic-report.md`](../04-reviews/screenshots/diagnostic-report.md) & [`docs/04-reviews/screenshots/diagnostic-report.json`](../04-reviews/screenshots/diagnostic-report.json) (Dual-fixture quantitative report including Sprint 5 Scenarios A1 [mid-repeat `Lap 2` split into `2 x 0.80 km`], A2 [`Auto 1 km` unified neutral switch], and B [`Lap 1 + Lap 2` merge + manual `Warm-Up` phase + `Apply Phase Trim`]).
  - [`15-sprint5-dual-lane-trim-lap-editor.png`](../04-reviews/screenshots/15-sprint5-dual-lane-trim-lap-editor.png) — Dual-lane `Activity Trim & Lap Editor` on `25271317917.zip` (`Top Lane` color-coded phase ribbon `L1`–`L10` & draggable boundary pins, `Middle` GAP+HR sparkline with vertical drop-lines, `Bottom Lane` free-range trim sliders, `FIT Laps`/`Auto 1 km` resets, and bilingual hint bar).
  - [`16-sprint5-mid-repeat-split-unified-sync.png`](../04-reviews/screenshots/16-sprint5-mid-repeat-split-unified-sync.png) — Scenario A1 live unified propagation across Chart 1 vertical dashed dividers (`L2`–`L9`), Chart 3 Gait Phase Ribbon (`8` bars), Chart 4 Longitudinal L/R GCT Balance (`8` bars), and Tier 4 Chart 7B (`Custom Laps (8)` read-only sync pill + `Synced with Trim & Lap Editor`, duplicate toggle removed).
  - [`17-sprint5-context-menu-and-phase-trim.png`](../04-reviews/screenshots/17-sprint5-context-menu-and-phase-trim.png) — Scenario B dark-laboratory right-click context menu (`Add Lap Marker Here (1.10 km)`, `Set Phase for Lap 1`: `Warm-Up ✓`, `Active`, `Rest`, `Cool-Down`, `Unstructured`) after merging `Lap 1 + Lap 2` (`Custom Laps (28)`) and exposing non-intrusive `Apply Phase Trim` without jumping bottom trim sliders.
  - [`18-sprint5-lap-editor-italian-ui.png`](../04-reviews/screenshots/18-sprint5-lap-editor-italian-ui.png) — Complete Italian (`IT`) localization (`Editor Taglio e Lap Attività`, `Lap FIT (10)`, `Auto 1 km`, `Applica Taglio Fasi`, `Passo GAP` / `Freq. Cardiaca`, Italian hint bar, and Tier 4 `Sincronizzato con Editor Taglio e Lap`).

- **User Feedback (`user`)**:
  > *"Sprint 5 (`RunAnalyzer v1.4 Evolution`) is an absolute triumph—this turns RunAnalyzer into a genuinely interactive biomechanics & workout workbench!"*
  - **1. Single Source of Truth & Real-Time Sync (`15`, `16`)**: Praised removal of the duplicate Tier 4 toggle in favor of `Custom Laps (8)` + `Synced with Trim & Lap Editor`, one-click `FIT Laps` / `Auto 1 km` resets, and instantaneous propagation of mid-repeat splits (`Lap 2` `0.80 km` + `Lap 3` `0.80 km`) across Charts 1, 3, 4, and 7B.
  - **2. Full-Run Trim-Independent Laps & Sequential Renumbering (`16`, `17`)**: Validated full-run lap existence independent of trim and clean sequential renumbering (`Lap 2`–`Lap 9` on split; `Custom Laps (28)` on merge).
  - **3. Manual Phase Editing, `FIT Laps` Restore & Non-Intrusive `Apply Phase Trim` (`17`, `18`)**: Approved manual `Warm-Up` tagging without forced slider jumps, explicit `Apply Phase Trim` control, and full boundary + phase restoration via `FIT Laps`.
  - **4. Dual-Lane Ergonomics & Dark-Lab Context Menu (`15`, `17`)**: Praised clear vertical separation between draggable Top Lane pins and Bottom Lane trim sliders, plus the dark-laboratory right-click context menu.
  - **5. Session-Only Scope & Italian Localization (`18`)**: Confirmed strictly in-memory session state and idiomatic Italian terminology across the entire editor, localized sparkline legend (`Passo GAP` / `Freq. Cardiaca`), and Tier 4 sync pill.

- **Validation Outcome**: **`VALIDATED`**
- **Next Actions**: Sprint 5 (`RunAnalyzer v1.4 Evolution`) is 100% complete and approved by Tech Lead (`CREV-05`), Domain Expert (`DREV-05`), and Client (`VALIDATED`). Ready to launch live via `./scripts/build-and-serve.sh` or sync via `git-sync` upon human request.


---

### 2026-12-07 — Sprint 6 (v1.5 Evolution) Discovery — Full Mobile & Responsive Web UI

- **Initiated By**: `user` → `analyst` (following public deployment of `v1.4.2`)
- **Problem Statement**:
  - The client opened their live published RunAnalyzer instance on a smartphone and reported that the UI/graphics were severely broken on mobile viewports (overflowing top bar, unusable fixed-width profile modal, overlapping chart headers/legends, clipped bars on long runs, and inaccessible hover/right-click interactions).
  - The client requested a full responsive overhaul across smartphones (portrait & landscape) and tablets with **zero regressions to the validated desktop experience (`>= 1024 px`)**.
- **Confirmed Client Preferences (`user`)**:
  1. **Dual Orientation Support & Non-Pinned Activity Summary**:
     - Primary mobile workflows include **portrait mode** immediately post-run (overall score, Virtual Coach, key KPIs) AND **landscape mode** for deeper curve, pacing, and split inspection. Both orientations must render cleanly without cramped headers.
     - Confirmed that `ActivityBanner` should **scroll normally with the page** on mobile/tablet (`< 1024 px`) rather than remaining pinned at the top, maximizing vertical viewport space for analytics.
  2. **Touch-First Activity Trim & Lap Editor (Option A Selected)**:
     - Tap / long-press on the interactive Trim & Lap Editor track opens a clean dark-laboratory **bottom sheet menu** to add/remove markers or assign phases.
     - **Plus** a dedicated **`"Edit Laps"` (`"Modifica Lap"`)** button that opens a thumb-friendly full-lap list sheet allowing users to inspect every lap, change phases (`Warm-Up`, `Active`, `Rest`, `Cool-Down`, `Unstructured`), split a lap, or merge adjacent laps effortlessly—especially critical for 15–29+ lap sessions.
  3. **Tap-to-Open Scientific Bottom Sheets & Frozen `SPLIT` Column**:
     - Tapping any KPI card, Health Pillar, `ⓘ How to read` guide, `Partial` badge, or Tier 4 column header slides up a **scrollable dark-lab bottom sheet** (swipe down, tap outside, or tap `Close` / `Chiudi` to dismiss).
     - Tier 4 (`Chart 7B`) Splits Heatmap Table must **freeze Column 1 (`SPLIT` / Lap & Km)** on the left while swiping horizontally across Columns 2–18 so the runner never loses row context.
- **Status**: `CONFIRMED_FOR_SPRINT_6` (Formalized in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §9 and [`docs/01-product/prd.md`](./prd.md) §10; ready for `tech-lead` Phase 2).


---

### 2026-12-07 — Sprint 6 (v1.5 Evolution) Client Demo & Validation (`US-31` through `US-36`)

- **Artifacts & Visual Screenshots Demonstrated by `analyst`**:
  - [`docs/04-reviews/screenshots/diagnostic-report.md`](../04-reviews/screenshots/diagnostic-report.md) & [`docs/04-reviews/screenshots/diagnostic-report.json`](../04-reviews/screenshots/diagnostic-report.json) (Verified zero numerical regressions across `24915433799.zip` and `25271317917.zip`).
  - [`19-sprint6-mobile-portrait-empty-and-header.png`](../04-reviews/screenshots/19-sprint6-mobile-portrait-empty-and-header.png) — Smartphone portrait (`390×844`) clean startup Empty State + adaptive 2-row `TopControlBar` with `>= 44 px` touch targets.
  - [`20-sprint6-mobile-portrait-tier1-trim-coach.png`](../04-reviews/screenshots/20-sprint6-mobile-portrait-tier1-trim-coach.png) — Loaded `4x1600m Threshold` run on smartphone portrait: scrolling `ActivityBanner`, responsive `ActivityTrimPanel` (`Edit Laps` button), `70 / 100` Health Score + 2×2 Pillars, crisp 2-column grid across all 16 KPI cards (`ⓘ` touch cues), and full-width Virtual Running Coach prescriptions.
  - [`21-sprint6-mobile-portrait-charts-tier2-tier3.png`](../04-reviews/screenshots/21-sprint6-mobile-portrait-charts-tier2-tier3.png) — `28.90 km` (29-lap) Long Run mobile charts: Chart 1 externalized legend + fixed Y-axis & touch scrubbing, Charts 3 & 4 horizontally scrollable (`Swipe to inspect all 29 laps →`) with zero $T_3$ clipping & stacked bilateral header, Chart 6 rotated pace buckets (`Swipe pace buckets →`), and Chart 7A quadrant-anchored radar with zero overlapping labels.
  - [`22-sprint6-mobile-portrait-tier4-frozen-and-sheet.png`](../04-reviews/screenshots/22-sprint6-mobile-portrait-tier4-frozen-and-sheet.png) — Tier 4 18-column Splits Heatmap Table with frozen `SPLIT` column locked on the left during horizontal metric scroll (`Scroll metrics →`) + zero-truncation tap-triggered `RE_GAP` Scientific Bottom Sheet (formula, impact, all 3 dynamic zones, and calibration drivers).
  - [`23-sprint6-mobile-edit-laps-and-profile-sheets.png`](../04-reviews/screenshots/23-sprint6-mobile-edit-laps-and-profile-sheets.png) — Italian (`IT`) thumb-friendly **`Modifica Lap e Fasi`** (`Edit Laps`) list sheet (`Riscaldamento`/`Attivo`/`Recupero`/`Defaticamento`, `Dividi`, `Unisci ↓`) + keyboard-safe responsive **`Gestione Profili Atleta & Hardware`** mobile modal.
  - [`24-sprint6-mobile-landscape-and-tablet.png`](../04-reviews/screenshots/24-sprint6-mobile-landscape-and-tablet.png) & [`01-full-dashboard-overview.png`](../04-reviews/screenshots/01-full-dashboard-overview.png) — Smartphone landscape (`812×375`), tablet (`768×1024`), and regression-free desktop (`1440 px`) parity verification.

- **User Feedback (`user`)**:
  > *"I just went through all 7 screenshots and honestly, I am blown away! You nailed every single thing I asked for — this actually feels like a real mobile sports-science lab now instead of a shrunken desktop page."*
  - **1. Smartphone Portrait Startup & Adaptive Header (`19`)**: Praised the clean 2-row top bar (`EN | IT`, `Upload`, profile icon + full profile selector underneath) and thumb-friendly CTAs.
  - **2. Scrolling Banner, 2×2 Pillars, 2-Column KPIs & Full-Width Coach (`20`)**: Validated letting `ActivityBanner` scroll on mobile, praised the scannable 2-column grid for all 16 KPI cards with clear `ⓘ` cues, and approved full-width Virtual Coach readability.
  - **3. 29-Lap Mobile Charts (`21`)**: Praised Chart 1's live readout & clean axes, horizontal swipe on Charts 3, 4, and 6 preserving late-run fatigued splits and pace buckets, and zero label overlap on Chart 7A's radar.
  - **4. Frozen `SPLIT` Column & Scientific Bottom Sheets (`22`)**: Highlighted the locked `SPLIT` column while swiping across all 18 columns and the readable slide-up `RE_GAP` bottom panel with all 3 dynamic target zones and calibration drivers.
  - **5. Italian `Modifica Lap e Fasi` & Mobile Profile Manager (`23`)**: Enthusiastically validated Option A (`Dividi`, `Unisci ↓`, big phase chips) and the spacious mobile Runner Profile form in Italian.
  - **6. Landscape, Tablet & Desktop Parity (`24` & `01`)**: Confirmed smooth portrait/landscape/tablet adaptation and 100% preserved desktop layout.

- **Validation Outcome**: **`VALIDATED`**
- **Next Actions**: Sprint 6 (`RunAnalyzer v1.5 — Full Mobile & Responsive Web UI`) is 100% complete and approved by Tech Lead (`CREV-06`), Domain Expert (`DREV-06`), and Client (`VALIDATED`). Ready to test locally via `./scripts/build-and-serve.sh` or sync & release via `git-sync` + GitHub Actions Docker publish upon human request.


---

### 2026-12-07 — Sprint 7 (v1.6 Evolution) Incoming Client Feedback — Lap Phase-Based Activity Filtering

- **Initiated By**: `user` (via Physical Human, after several days of real-world usage)
- **Problem Statement**:
  - After using RunAnalyzer in real-world training for several days, the client observed that the continuous start/end **trim slider mechanism does not work effectively** for real workouts—especially structured/interval sessions—because **interleaved recovery/rest pauses between repeats** sit inside the trimmed start/end range and contaminate overall averages, biomechanical KPIs, scores, and chart analyses.
- **Client Proposal & Guidance**:
  - **Remove the continuous start/end trim sliders completely** and replace trimming with **lap-phase-based activity filtering** (e.g., analyze only `Active` phases, or `Active` + `Warm-Up` phases, etc.).
  - **Repurpose the automatic heuristic warm-up/cool-down detection action**: instead of moving trim sliders on unstructured runs, applying the auto-detection should **create/tag `Warm-Up` and `Cool-Down` laps** directly inside the Lap & Phase Editor, so they integrate seamlessly with phase-based filtering and remain fully editable (draggable pin / phase change / revert via `FIT Laps`).
  - The client explicitly defers to the **Domain Expert (`domain-expert`)** for sports-science and biomechanical recommendations on the best way to select, filter, and analyze subsets of an activity (including how to handle non-contiguous filtered laps across time-series charts, splits, decoupling, fatigue drift, and unstructured runs).
- **Status**: `CONFIRMED_FOR_SPRINT_7` (Formalized in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §10 and [`docs/01-product/prd.md`](./prd.md) §11).


---

### 2026-12-08 — Sprint 7 (v1.6 Evolution) Client Demo & Validation (`US-37` through `US-42`)

- **Artifacts & Visual Screenshots Demonstrated by `analyst`**:
  - [`docs/04-reviews/screenshots/diagnostic-report.md`](../04-reviews/screenshots/diagnostic-report.md) & [`docs/04-reviews/screenshots/diagnostic-report.json`](../04-reviews/screenshots/diagnostic-report.json) (6-scenario dual-fixture quantitative verification: `25271317917.zip` Default `Active`-Only `4/10` `6.38 km` `4:26 /km` `160.7 bpm` `Work-Bout Pa:Hr 0.80%` `71/100`, `Active + Rest` `7/10` `7.91 km` `4:43 /km` `71/100`, All Phases `10/10` `12.10 km` `4:53 /km` `68/100`, Per-Lap Override excluding `Lap 2` `3/10` `4.79 km` `4:25 /km` `70/100`; `24915433799.zip` Default Unfiltered `29/29` `28.90 km` `84/100` invariance, and Heuristic Warm-Up Created & Excluded `28/29` `27.21 km` `G_eff = 0 min` `84/100`).
  - [`25-sprint7-active-only-filter-editor-and-tier1.png`](../04-reviews/screenshots/25-sprint7-active-only-filter-editor-and-tier1.png) — `4x1600m Threshold` default `Active`-Only load (`L2, L4, L6, L8`, `4:26 /km`, `160.7 bpm`, `71/100`), 2-lane `Lap & Phase Filter Editor` (trim sliders removed), Present-Only Phase Filter Chips, and in-place dimmed/hatched excluded WU/Rest/CD laps.
  - [`26-sprint7-noncontiguous-charts-discontinuities.png`](../04-reviews/screenshots/26-sprint7-noncontiguous-charts-discontinuities.png) — Charts 1, 3, 4, and 5 showing Option A concatenated analyzed axis, hard stroke breaks, `║` double-line discontinuity dividers, `L2/L4/L6/L8` tags, Dual Analyzed+Raw crosshair readout (`Lap 2 (Active) • 0.68 km (Raw 2.59 km)`), dashed ORI jumps, and `Work-Bout Pa:Hr 0.80%` with `║` bout dividers.
  - [`27-sprint7-tier4-table-and-perlap-override.png`](../04-reviews/screenshots/27-sprint7-tier4-table-and-perlap-override.png) — Tier 4 `Chart 7B` with `FIT Laps (4/10)`, raw distance spans (`1.91 – 3.51 km`), zero `Partial` badges, slim skipped-lap separator rows (`— 1 excluded lap • 0.50 km skipped —`), and Hybrid Per-Lap Override excluding `Lap 2` (`Active (3/4 • 4.79 km)`).
  - [`28-sprint7-heuristic-lap-creation-longrun.png`](../04-reviews/screenshots/28-sprint7-heuristic-lap-creation-longrun.png) — Unstructured `28.90 km` Long Run showing repurposed Heuristic Suggestion Banner (`Create & Exclude Phase Laps`) and post-apply consolidated `Lap 1 (Warm-Up: 0.00–1.69 km)` excluded while `Laps 2–29` remain `Unstructured` (`27.21 km`, `G_eff = 0 min`, `84/100`, Anti-Fatigue Guard protecting `Laps 28–29`).
  - [`29-sprint7-italian-phase-filter-ui.png`](../04-reviews/screenshots/29-sprint7-italian-phase-filter-ui.png) — Complete native Italian (`IT`) localization (`Editor Lap e Filtro Fasi`, `Fasi Analizzate`, `Solo Attivi`, `Tutti i Lap`, `PASSO MEDIO 4:26 /km`, `Media Prima Metà (H1)`, `— 1 lap escluso • 0.53 km saltato —`).
  - [`30-sprint7-mobile-phase-filter-and-edit-laps.png`](../04-reviews/screenshots/30-sprint7-mobile-phase-filter-and-edit-laps.png) & [`01-full-dashboard-overview.png`](../04-reviews/screenshots/01-full-dashboard-overview.png) — Smartphone Portrait (`390×844`) responsive `Lap & Phase Filter Editor`, frozen `SPLIT` column with skipped-lap divider, `"Edit Laps & Phases"` bottom sheet with per-lap toggle switches, and regression-free desktop baseline parity (`84/100`).

- **User Feedback (`user`)**:
  - **1. Solves the Real Interval Workout Problem (`25`)**: Praised automatic `Active`-Only isolation on `4x1600m Threshold` (`6.38 km` at true `4:26 /km` and `161 bpm`, `k_leg 9.29 kN/m`, `Work-Bout Pa:Hr 0.8%`), eliminating Warm-Up, Cool-Down, and interleaved Rest jog contamination completely.
  - **2. Non-Contiguous Charts & Table Clarity (`26`, `27`)**: Validated Option A concatenated axis, hard stroke breaks, `║` discontinuity dividers, dashed ORI jumps, Dual Analyzed+Raw crosshair readouts, raw Tier 4 spans, and slim skipped-lap separator rows.
  - **3. Hybrid Per-Lap Override & Heuristic Warm-Up Creation (`27`, `28`)**: Approved excluding single bad laps with indeterminate chip indicators (`Active (3/4 • 4.79 km)`) and repurposing the heuristic detector into editable `Create & Exclude Phase Laps` while protecting fatigued finishes (`Laps 28–29`).
  - **4. Italian Localization & Mobile UX (`29`, `30`)**: Validated authentic Italian terminology and thumb-friendly Smartphone Portrait (`390×844`) phase chips, 2-lane track, and `"Edit Laps & Phases"` include/exclude switches.

- **Validation Outcome**: **`VALIDATED`**
- **Next Actions**: Sprint 7 (`RunAnalyzer v1.6 — Lap & Phase Filter Editor & Non-Contiguous Biomechanics`) is 100% complete and approved by Tech Lead (`CREV-07`), Domain Expert (`DREV-07`), and Client (`SPRINT_7_VALIDATED`). Ready to test live via `./scripts/build-and-serve.sh` or sync & release via `git-sync` upon human request.


---

### 2026-12-08 — Post-Sprint 7 (`v1.6.1` UX Polish) Client Feedback — Scroll Preservation & Lap Pin Drag Time Display

- **Initiated By**: `user` (via Physical Human, after testing `v1.6` live)
- **Feedback**:
  - Confirmed the new `Lap & Phase Filter Editor` bar works great.
  - **Issue 1 (Scroll-to-Top Jump Bug)**: Every edit in the lap/phase bar (dragging a lap boundary pin, changing a lap phase, toggling a phase filter, or per-lap inclusion) causes the page to reload/jump back to the top (`offset = 0`). Must eliminate this scroll jump completely so the user's viewport position stays anchored during all lap/phase/filter edits (caused by `Scaffold` `ValueKey('dashboard-rev-${controller.analysisRevision}-${locale.name}')` recreating the `SingleChildScrollView` tree on every analysis revision).
  - **Enhancement 2 (Elapsed Time on Lap Boundary Pin Drag & Add-Marker Menu)**:
    - Extended pin-drag tooltip displaying cumulative distance, cumulative elapsed time, and resulting durations of both adjacent laps (e.g., `Lap 2 / Lap 3: 3.51 km • 17:15 (L2: 07:15 | L3: 03:00)`).
    - Also display cumulative elapsed time alongside distance in the Desktop right-click context menu and Mobile touch bottom action sheet `"Add Lap Marker Here"` item (e.g., `Add Lap Marker Here (3.51 km • 17:15)` / `Aggiungi Marcatore Lap Qui (3,51 km • 17:15)`).
- **Status**: `COMPLETED_V1_6_1` (Implemented in `lib/`, verified with `143 / 143` passing Docker tests, `0` warnings, `30 / 30` regenerated PNGs, and `CREV-08: APPROVED`).


---

### 2026-12-09 — Sprint 8 (v1.7 Evolution) Incoming Client Feedback — On-Demand Lap GPS Map & Elevation Inspector

- **Initiated By**: `user` (via Physical Human; UX direction already approved with `user`)
- **Core Problem**:
  - When inspecting the Tier 4 Splits & Lap Heatmap Table (`Chart 7B`), the runner wants to mentally re-associate each lap with its exact physical location on the route (hills, descents, tight corners, crowds, bridges, park loops, etc.).
- **Requested Feature & UX Requirements**:
  1. **Selected UX Pattern — On-Demand Lap Inspector Drawer / Bottom Sheet**:
     - Clicking any lap row in Tier 4 (`SplitsHeatmapTable`) — indicated by a subtle map/pin cue in the frozen `SPLIT` column — opens an on-demand **Lap GPS Map & Elevation Inspector** panel:
       - **Desktop (`>= 1024 px`)**: Non-blocking right-side Drawer (or dedicated side panel) so the runner stays anchored in Tier 4 without losing scroll position.
       - **Mobile / Tablet (`< 1024 px`)**: Draggable Bottom Sheet consistent with Sprint 6 touch sheets.
     - **Panel Header**: Lap title/number, phase badge (`Warm-Up`, `Active`, `Rest`, `Cool-Down`), raw distance span, key summary KPIs (Pace, GAP, Avg HR, elevation gain/loss `+D / -D`, avg & max grade), plus quick **`Previous Lap` / `Next Lap`** navigation buttons to step through laps without closing the panel.
  2. **Interactive GPS Route Map (Upper Section)**:
     - Displays the full activity route as subdued background context (with laps excluded by Sprint 7's Lap & Phase Filter rendered as dashed/dimmed tracks so spatial context of start/finish is never lost).
     - Highlights the selected lap prominently in the foreground with automatic fit-to-bounds zoom, Start (`A`) and End (`B`) lap pins, directional arrows along the route (crucial for out-and-back and repeated loop workouts such as `25271317917.zip` 4x1600m), and a quick **`Fit Full Route`** toggle button.
     - **Map Tile Style Selector**: **CartoDB Dark Matter** (default dark theme matching `LabTheme`), **OpenStreetMap Standard**, and **OpenTopoMap** (contour lines, hills, trails).
     - **Lap Polyline Coloring Toggle**: **Clean Highlight** (default) + optional **Grade/Slope** coloring (uphill/flat/downhill) and **Pace** coloring.
     - **Graceful GPS-less / Indoor Fallback**: Clear `"No GPS track"` badge/fallback for indoor/treadmill or GPS-less `.fit` activities while still rendering the elevation/metric chart if available (or a clean message).
     - **Scroll-Safe & Privacy-Preserving**: Strictly scroll-safe (never traps vertical page trackpad/wheel scrolling per `US-13`), and all `.fit` parsing and track computation remains 100% local in the browser (only map tiles are loaded on demand when the panel is opened).
  3. **Lap Elevation Profile & Multi-Metric Overlay Chart (Lower Section)**:
     - Dedicated elevation profile chart (altitude in meters, shaded area, Y-axis auto-scaled to the selected lap's local elevation range so even small 8–10 m overpasses/climbs stand out clearly) along the lap's distance.
     - **Interactive Metric Overlay Chip Selector**: Allows overlaying one or more telemetry parameters (respecting available sensors in the `.fit` file): **Slope / Grade (%)**, **Pace & GAP**, **Heart Rate (bpm)**, **Power (W)**, **Cadence (SPM)**, **GCT (ms)**, and **Leg Stiffness ($k_{\text{leg}}$)**.
     - **Live Chart-to-Map Scrub Synchronization**: Hovering (desktop) or dragging (mobile) across the lap elevation/overlay chart moves a synchronized position marker live along the road on the GPS map while showing an instant readout of distance, altitude, slope, and active overlay metrics.
  4. **Bilingual Support (`EN` / `IT`) & Responsive Verification**:
     - 100% localized in English and Italian, verified across all 4 viewports (`375×812`, `812×375`, `768×1024`, `1440×900`) and both reference fixtures (`24915433799.zip` and `25271317917.zip`).
- **Status**: `NEW_REQUEST_FOR_ANALYST`


---

### 2026-12-09 — Sprint 8 (RunAnalyzer v1.7 — On-Demand Lap GPS Map & Elevation Inspector) Client Demo & Validation

- **Demo Presenter**: `analyst` (following `CREV-09: APPROVED` & `DREV-08: APPROVED_FOR_DEMO`)
- **Evaluator**: `user`
- **Artifacts Reviewed**:
  - `docs/04-reviews/screenshots/31-sprint8-desktop-lap-inspector-hilly-grade.png`
  - `docs/04-reviews/screenshots/32-sprint8-desktop-track-4x1600m-pace-layers.png`
  - `docs/04-reviews/screenshots/33-sprint8-map-styles-topo-and-osm.png`
  - `docs/04-reviews/screenshots/34-sprint8-italian-inspector-overlays-and-scrub.png`
  - `docs/04-reviews/screenshots/35-sprint8-mobile-portrait-inspector-sheet.png`
  - `docs/04-reviews/screenshots/36-sprint8-indoor-no-gps-fallback.png`
- **Client Feedback**:
  1. **Desktop Non-Blocking Drawer & Hilly Grade Analysis (`31`)**: Keeping Tier 4 anchored on the left with the frozen `SPLIT` map cue and non-blocking right-side drawer preserves place across 29-lap runs; `Previous Lap` / `Next Lap` stepping, compact 6-KPI header, 5-band `Grade / Slope` coloring, `A`/`B` markers, directional chevrons, and synchronized Elevation + `Pace & GAP` + `Heart Rate` scrub beacon directly solve the mental route re-association goal.
  2. **Track Repeat Layering & Dynamic Pace Coloring (`32`)**: On `25271317917.zip` (`4x1600m`), the 3-layer route hierarchy (dimmed dashed excluded laps, solid included reps, foreground `Lap 2`), profile-calibrated `Target (CV: 4:24–4:46 /km)` legend, and `12.0 m` flat-track elevation floor keep both the 400 m oval and elevation profile crisp and intuitive.
  3. **Topo & OSM Basemaps + Local Privacy (`33`)**: Switching between `Dark Matter`, `OSM`, and `Topo` with `Fit Lap` / `Fit Full Run`, dark halo contrast, and the `FIT parsed locally • Map tiles loaded on demand` note covers road, park, and hill runs with clear privacy assurance.
  4. **Native Italian Localization & Biomechanical Overlays (`34`)**: Full Italian copy (`Lap 4 — Mappa GPS e Altimetria`, `Lap Precedente` / `Lap Successivo`, `Scura` / `OSM` / `Topo`, `Passo e GAP` + `Rigidezza (k_leg)`, localized live scrub readout) feels completely natural and actionable.
  5. **Mobile Portrait Sheet & Indoor Fallback (`35`–`36`)**: Zero-overflow draggable bottom sheet on `390×844` and clean `"Indoor / No GPS Track"` fallback card keeping telemetry overlays usable on treadmill runs.
- **Status**: `SPRINT_8_VALIDATED` (`VALIDATED`)

---

### 2026-12-10 — Sprint 9 (v1.8 Evolution) Incoming Client Feedback — Automatic Hardware & Sensor Placement Detection + TCX / Degraded-Telemetry Support

- **Initiated By**: `user` (via Physical Human, after upgrading watch hardware and testing smartphone TCX exports)
- **Reported Bug**:
  - After upgrading from **Garmin Epix 2 Pro** to **Garmin fēnix 8** (`product = 4536`, already present in `test/fixtures/25271317917.zip`), RunAnalyzer continued displaying `"Garmin Epix 2 Pro"` on every uploaded activity because `ActivityBanner` rendered static `RunnerProfile` fields (`watchModel`, `hrSensorModel`, `sensorTier`) and `ActivityIngestor._parseDeviceInfo` hardcoded `devIdx == 0 → 'Garmin Epix 2 Pro'`.
- **Confirmed Client Scope Decisions**:
  1. **Ignore Bluetooth Audio / Headphones Completely**: Paired headphones (such as `OpenRun by Shokz` recorded in Garmin `mesg 147`) have zero running-biomechanics relevance and must be completely excluded from UI display and sensor inference.
  2. **Omit Shoes / Footwear / Gear Completely**: Do not display, track, or prompt for footwear/gear metadata.
  3. **Athlete-Only `RunnerProfile` Cleanup**: Permanently remove static hardware and sensor-placement settings (`watchModel`, `hrSensorModel`, `dynamicsSensorModel`, `sensorTier`) from `RunnerProfile` and `ProfileManagerModal`, keeping `RunnerProfile` focused exclusively on athlete-intrinsic anthropometrics and physiology (with silent backward-compatible JSON loading for previously saved browser profiles and device-agnostic `'Default Runner'` naming).
  4. **File-Driven Hardware & Sensor Placement Auto-Detection + Unknown-Placement Warning**:
     - Automatically detect the primary recording device, external running sensors (HR chest strap / armband, Running Dynamics Pod, footpod / Stryd), HR source provenance (`External Strap`, `Optical Wrist HR`, `Heart Rate (Source Unspecified)`, or `No HR Telemetry`), and Running Dynamics placement tier (`Tier 1–4` or `No Running Dynamics`) strictly from each uploaded file.
     - Whenever Running Dynamics telemetry is present in a file **without** verifiable sensor placement metadata, apply the conservative fallback (**`Tier 4 — Estimated`**) and display an explicit **amber Placement Unknown Warning** explaining the fallback and impacted biomechanical metrics.
  5. **New 3rd Real Fixture & `.tcx` / Degraded-Telemetry Support**:
     - Client added [`test/fixtures/25136401457.zip`](../../test/fixtures/25136401457.zip) (`25136401457_ACTIVITY.tcx` — Garmin Training Center XML v2 recorded on smartphone **`RunnerUp Pixel 11 Pro with barometer`** + external HR strap, `27` manual `~380 m` track laps, `10.08 km`, GPS + barometric altitude + HR + cadence, **zero Running Dynamics**, **zero Power**).
     - RunAnalyzer must seamlessly ingest uncompressed `.tcx` and `.zip`-wrapped `.tcx` files and present truthful **Degraded-Telemetry UX** across all 4 dashboard tiers and the Sprint 8 GPS Map Inspector (weight-renormalized nullable 4-pillar Health Scores with `Partial Telemetry (N/4 Pillars)` badge, muted `N/A` KPIs/table cells, scoped Virtual Coach, and clean `Requires Running Dynamics Sensor` chart cards — zero fabricated `80/100` placeholders, `0.0` bars, or false-alarm red warnings).
- **Status**: `CONFIRMED_FOR_SPRINT_9` (Formalized in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §12 and [`docs/01-product/prd.md`](./prd.md) §13; ready for `tech-lead` Phase 2).

---

### 2026-12-10 — Sprint 9 (`RunAnalyzer v1.8` — Automatic Hardware & Sensor Placement Detection + TCX / Degraded-Telemetry Support) Client Demo & Validation (`US-51` through `US-56`)

- **Demo Presenter**: `analyst` (following `CREV-10: APPROVED` & `DREV-09: APPROVED_FOR_DEMO`)
- **Evaluator**: `user`
- **Artifacts Reviewed**:
  - [`docs/04-reviews/screenshots/diagnostic-report.md`](../04-reviews/screenshots/diagnostic-report.md) & [`docs/04-reviews/screenshots/diagnostic-report.json`](../04-reviews/screenshots/diagnostic-report.json) (§8 Scenario 7 & §10 Tri-Fixture Audit)
  - `docs/04-reviews/screenshots/37-sprint9-fenix8-autodetect-and-hardware-popover.png`
  - `docs/04-reviews/screenshots/38-sprint9-unknown-placement-warning-fallback.png`
  - `docs/04-reviews/screenshots/39-sprint9-tcx-degraded-tier1-and-coach.png`
  - `docs/04-reviews/screenshots/40-sprint9-tcx-charts-table-and-gps-inspector.png`
  - `docs/04-reviews/screenshots/41-sprint9-italian-hardware-profile-and-tcx.png`
  - `docs/04-reviews/screenshots/42-sprint9-mobile-portrait-hardware-and-tcx.png`
- **Client Feedback**:
  1. **Watch & Sensor Auto-Detection Fixed (`37`, `42`)**: `25271317917.zip` (`4x1600m Threshold`) accurately displays **`Garmin fēnix 8 AMOLED (47/51mm)`**, `Garmin HRM 200` (`BLE`, `Battery: 50% • OK`), and `Garmin Running Dynamics Pod` (`ANT+`), while `24915433799.zip` displays `Garmin Epix Pro (Gen 2) 47mm`. Bluetooth headphones (`OpenRun by Shokz`) and shoes/gear are completely excluded, and the **Detected Hardware & Telemetry** dialog (`37`) / bottom sheet (`42`) presents firmware, protocol, battery, placement verification (`Tier 1 CoM (Verified)`), and available streams clearly.
  2. **Athlete-Only Profile & Unknown Placement Fallback (`38`, `41`, `42`)**: All watch, HR strap, RD Pod, and placement tier settings are cleanly removed from `Gestione Profili Atleta` (`41`). When Running Dynamics placement cannot be verified (`38`, `42`), RunAnalyzer applies the conservative `Tier 4 (Estimated)` fallback and displays the clear amber `Sensor Placement Unknown (Estimated Fallback)` banner and badge.
  3. **`.tcx` Support & Truthful Degraded-Telemetry Mode (`39`, `40`, `41`, `42`)**: `25136401457.zip` (`RunnerUp Pixel 11 Pro with barometer`, `27/27` laps, `10.08 km`, `5:12 /km`, `175 spm`, `Pa:Hr 2.92%`) imports via the 3rd sample button (`10.1 km Track Run (TCX • No RD)`), showing `Heart Rate (Source Unspecified)`, `No Running Dynamics`, renormalized **`83 / 100`** (`Partial Telemetry 2/4 Pillars`: Economy `81%`, Durability `85%`, Spring & Symmetry `N/A`), muted `N/A` KPIs and `—` Tier 4 cells, compact `Telemetry Unavailable for This File` cards on RD-only charts, scoped Virtual Coach, and full Sprint 8 GPS Map Inspector across all 27 track loops.
  4. **Italian Localization & Mobile Usability (`41`, `42`)**: Confirmed authentic Italian translations and zero-overflow `390×844` mobile portrait layout. *(Minor non-blocking polish note for future: shorten Italian `Passo Soglia (mm:ss o s/k...` label in profile modal to avoid ellipsis.)*
- **Validation Outcome**: **`VALIDATED`** (`SPRINT_9_VALIDATED`)
- **Next Actions**: Sprint 9 (`RunAnalyzer v1.8`) is 100% complete and validated across all 5 agents (`181 / 181` passing Docker tests, `0` `dart analyze` warnings, `42 / 42` Golden PNGs). Ready to test live via `./scripts/build-and-serve.sh` or sync via `git-sync` upon human request.

---

### 2026-12-11 — Sprint 10 (v1.9 Evolution) Incoming Client Feedback — Dedicated Lap, Phase & Map Editor Modal + Compact Dashboard Summary

- **Initiated By**: `user` (via Physical Human)
- **Problem Statement**:
  - The inline expandable `ActivityPhaseFilterPanel` occupied substantial vertical space above Tier 1 on the main dashboard, while editing lap boundaries by distance/duration lacked a simultaneous full-run GPS map view and precision numeric controls for adjusting individual lap length.
- **Confirmed Client Scope Decisions**:
  1. **Compact Non-Expandable Dashboard Summary Bar**: Replace the expandable inline `ActivityPhaseFilterPanel` with a sleek, non-expandable summary card on the main dashboard showing source badge, included/total laps, distance/percentage, duration, compact visual phase strip (excluded laps hatched), quick `Active Only` / `All Laps` buttons, and a primary CTA button (`Edit Laps & Map` / `Modifica Lap e Mappa`) to open the dedicated modal.
  2. **Dedicated Lap, Phase & Map Editor Modal** (unifying/replacing `EditLapsSheet` across Desktop, Tablet & Mobile):
     - Local draft state with explicit **`Apply Changes`** (atomic single recalculation) and **`Cancel`** buttons.
     - Read-only full-run GPS map synchronized at 60 FPS with mouse hover & pin drag on the timeline (phase-colored included laps, dashed muted excluded laps, boundary markers, live cursor beacon, Dark/OSM/Topo basemap toggle, Zoom +/- & Fit All; graceful indoor fallback when no valid GPS track).
     - Full 2-lane interactive timeline (`LapEditorTrack`) preserving all existing drag & left-click context-menu interactions, plus live hover crosshair & telemetry readout strip.
     - Updated pin-drag tooltip showing BOTH adjacent laps' individual duration AND distance in km (`L2: 04:55 • 1.02 km | L3: 05:05 • 0.98 km`), plus subtle cumulative position context.
     - Precision numeric text inputs + steppers (`±1s`/`±5s` and `±0.01`/`±0.05 km`) for editing the **individual length (Duration or Distance in km)** of a single lap (NOT cumulative from start), using **local boundary shift** (Lap `1..N-1` moves its end boundary; Lap `N` moves its start boundary; `minLapDistanceM = 50 m`), with bidirectional Duration ↔ Distance sync and an integrated scrollable lap list for quick selection, inclusion toggles, phase tagging, split & merge.
  3. **Bilingual & Responsive Parity**: 100% localized in `EN` and `IT`, verified with zero overflow across `375×812`, `812×375`, `768×1024`, and `1440×900`, preserving exact Sprint 1–9 biomechanical invariance.
- **Status**: `CONFIRMED_FOR_SPRINT_10` (Formalized in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §13 and [`docs/01-product/prd.md`](./prd.md) §14; ready for `tech-lead` Phase 2).

---

### 2026-12-11 — Sprint 10 (RunAnalyzer v1.9) Client Demo & Validation Sign-Off

- **Reviewed By**: `user` (Client / Stakeholder)
- **Evidence Inspected**: Golden PNGs `43`–`48` (`43-sprint10-compact-dashboard-summary-bar.png` through `48-sprint10-mobile-portrait-summary-and-modal.png`), verified by `CREV-11: APPROVED` (`204/204` Docker tests, `0` warnings) and `DREV-10: APPROVED_FOR_DEMO`.
- **Feedback Highlights**:
  - Compact Dashboard Summary Bar cleanly frees up vertical space for Tier 1 while showing source badge, selection stats, slim visual phase strip, quick presets, and `Edit Laps & Map` CTA.
  - Dedicated `Lap, Phase & Map Editor` modal delivers synchronized read-only full-run GPS map + live 60 FPS cursor beacon, upgraded 2-lane timeline with adjacent-lap Duration + Distance pin-drag tooltip (`L2: 07:32 • 1.41 km | L3: 03:14 • 0.59 km`), single-lap Precision Length (`Duration` ±1s/±5s & `Distance km` ±0.01/±0.05) local boundary shifting, unified lap list, `Unsaved Draft` badge, and atomic `Cancel` / `Apply Changes` footer.
  - Indoor GPS-less fallback (`Indoor / No GPS Track`), Italian (`IT`) localization, and `390×844` mobile portrait layout all validated with zero issues.
- **Verdict**: **`SPRINT_10_VALIDATED`** (`VALIDATED` — Milestone Complete).

---

### 2026-12-11 — Sprint 10 v1.9.1 Post-Review Refinement Request — Streamlined Map+Timeline Modal & Unified Centered Bottom Sheet

- **Initiated By**: `user` (Physical Human)
- **Feedback**:
  - On long runs (e.g., 28–30+ laps), displaying a persistent scrollable lap list side-by-side inside `LapPhaseMapEditorModal` adds visual weight and reduces horizontal width for the GPS map and 2-lane timeline.
- **Confirmed v1.9.1 UX Decisions**:
  1. **Clean Full-Width Map + Timeline Modal**: Remove the persistent scrollable lap list and side panel from `LapPhaseMapEditorModal` so the modal showcases **full-width Read-Only Synchronized GPS Map + full-width 2-Lane Interactive Timeline + Live Hover Telemetry Strip** (plus header/phase filter chips/quick resets and sticky `Cancel` / `Apply Changes` footer).
  2. **Unified Centered Bottom Sheet (Desktop & Mobile Parity)**: Clicking anywhere on either lane of the 2-lane timeline (`onTapUp`) opens a single unified centered dark-lab **Bottom Sheet** (`maxWidth: 620 px` on desktop, full-width on mobile — matching `v1.8.1` scientific tooltips and leaving the upper GPS map visible while adjusting controls):
     - **Immediate Draft Sync (No Apply/Cancel inside the sheet)**: Edits inside the bottom sheet mutate the modal's local draft immediately (moving the boundary marker and live map beacon in real time behind the sheet) with a single **`Close`** button; the main modal's **`Cancel` / `Apply Changes`** footer remains the atomic commit/discard barrier.
     - **Tap on a Lap (`Lap N`)**: Include/Exclude toggle switch, 5-Phase selector pills, **Precision Length** editor (`Duration` `MM:SS`/`H:MM:SS` + `±1s`/`±5s` steppers & `Distance (km)` + `±0.01`/`±0.05 km` steppers, local boundary shift, `N == 1` guard), **Split** at exact clicked position (`Split at X.XX km (MM:SS)`) with fallback to midpoint if `< 50 m` from an edge, and **Merge with next lap** (when `N > lapIndex`).
     - **Tap on a Boundary Separator (`Lap k ↔ Lap k+1`)**: **Remove boundary / Merge `Lap k` + `Lap k+1`**, **Precision Boundary Adjustment** (Duration/Distance inputs & steppers showing both `Lap k` and `Lap k+1` live lengths), and quick Include/Exclude + Phase selectors for both adjacent laps.
- **Status**: `CONFIRMED_FOR_V1_9_1`

---

### 2026-12-11 — Sprint 10 v1.9.2 Enhancements — Auto-Zoom Map Focus, Merge Previous Lap & Zoomable/Pannable Timeline

- **Initiated By**: `user` (Physical Human)
- **Confirmed v1.9.2 Decisions**:
  1. **Map Auto-Zoom on Lap Tap**: Tapping a lap (`Lap N`) on the editor timeline automatically zooms and centers the read-only GPS map on that lap's geographic bounds (keeping the camera there after closing the sheet; user can return anytime via `Fit All` / `Centra Tutto`).
  2. **Map Auto-Zoom on Boundary Marker Tap**: Tapping a boundary separator (`Lap k / Lap k+1`) automatically zooms and centers the GPS map on the combined geographic bounds of both adjacent laps (`Lap k` ∪ `Lap k+1`).
  3. **Merge with Previous Lap**: Mode A (`Lap N`) of `LapActionBottomSheet` includes **`Merge with Lap {N-1}`** (`Unisci con Lap {N-1}`, when `N > 1`) symmetrically alongside **`Merge with Lap {N+1}`** (`Unisci con Lap {N+1}`, when `N < totalLaps`) and **Split**.
  4. **Zoomable & Pannable Timeline (`1.0×` – `10.0×`)**: `LapEditorTrack` supports mouse-wheel zoom (anchored at cursor), 2-finger pinch-to-zoom, horizontal pan dragging (outside boundary pins when `zoom > 1.0×`, while dragging on a pin always moves the boundary), explicit `-` / `1.0×` / `+` zoom controls, and a subtle viewport window indicator bar whenever `zoom > 1.0×`.
- **Status**: `CONFIRMED_FOR_V1_9_2`

---

### 2026-12-11 — Sprint 10 v1.9.3 Simplification — Single Lap Bottom Sheet Only (Marker Click = Map Focus Only)

- **Initiated By**: `user` (Physical Human)
- **Confirmed Decision**:
  - Remove the boundary-marker bottom sheet (Mode B) completely because 100% of its actions (merge, precision boundary adjustment, include/exclude, phase) are already covered symmetrically in the Lap Bottom Sheet (`Unisci con Lap {N-1}` • `Dividi` • `Unisci con Lap {N+1}`).
  - Clicking a **boundary marker** now solely focuses/zooms the GPS map on the 2 adjacent laps (`Lap k` ∪ `Lap k+1`) and places the live cursor beacon on that boundary without opening a sheet.
  - Clicking a **lap** focuses/zooms the GPS map on that lap and opens the single unified Lap Bottom Sheet.
- **Status**: `CONFIRMED_FOR_V1_9_3`

---

### 2026-12-14 — Sprint 11 (RunAnalyzer v1.10) Client Discovery & Confirmed UX Refinements

- **Initiated By**: `user` (via Physical Human)
- **Context**: Real-world multi-session usage across hilly long runs (`24915433799.zip`), structured track sessions (`25271317917.zip`), and dense 25–40+ lap workouts surfaced four ergonomic and analytical improvements.
- **Confirmed Client Scope & UX Clarifications**:
  1. **Elevation-First `LapEditorTrack` Timeline**:
     - Switch the lower telemetry lane of `LapEditorTrack` inside `LapPhaseMapEditorModal` from Pace+HR default to **Terrain Elevation (Altitude)** as the primary topographic landmark, using global full-run framing with a `12.0 m` minimum span floor (`domain-guidelines.md` §14.1.2).
     - Provide **3 independent toggle chips**: **`Elevation`** (default **ON**), **`Pace`** (default **OFF**), and **`HR`** (default **OFF**), allowing any `0`–`3` trace combination, plus a live hover/scrub telemetry strip displaying `Elevation (m)`, `Grade (%)`, `Pace`, and `HR`.
     - **Indoor / Missing-Elevation Fallback**: When no valid elevation stream exists, disable `Elevation` with an explicit tooltip (`No Elevation Data (Indoor / Treadmill)`) and auto-enable `Pace` (or `HR` if Pace is unavailable).
  2. **Sticky 18-Column Header in TIER 4 `SplitsHeatmapTable`**:
     - Pin the entire 18-column header row — frozen left `SPLIT` column + horizontally synchronized columns 2–18 (zero sub-pixel drift) — during vertical scrolling across long runs (29–42+ rows).
     - Preserve 100% functional, pointer-transparent (`IgnorePointer`), non-blocking `ⓘ` scientific header tooltips (`US-13`, `US-16`) above the sticky header layer.
  3. **Unified Scroll-Safe Chart Zoom & Pan (`1.0×` – `10.0×`)** *(UX Clarification #1 Confirmed by Physical Human)*:
     - Apply one identical zoom & pan interaction contract across **TIER 2 Chart 1** (1D X-axis), **TIER 3 Chart 2** (2D uniform X+Y), **TIER 3 Charts 3, 4, 5** (1D X-axis), **AND `LapEditorTrack`** (1D X-axis — updating `LapEditorTrack`'s wheel zoom to also require `Ctrl`/`Cmd` for 100% consistency across the app).
     - Controls & gestures: compact **`-` / `1.0×` / `+` / `Reset`** toolbar, 2-finger pinch-to-zoom, clamped drag-to-pan when zoomed (`> 1.0×`), and **`Ctrl`/`Cmd` + mouse-wheel** zoom (unmodified vertical mouse-wheel scrolling ALWAYS bubbles cleanly to page/modal scroll per `US-13`).
     - **Explicit Exclusions**: **TIER 3 Chart 6** (categorical pace buckets) and **TIER 3 Chart 7A** (polar fatigue radar) remain non-zoomable.
  4. **Separated `Pace` & `GAP` Overlays in Lap Detail Inspector (`LapElevationOverlayChart`)** *(UX Clarification #2 Confirmed by Physical Human)*:
     - Split the composite `Pace & GAP` overlay chip into two independent toggle chips: **`Pace`** (`Passo`) and **`GAP`** (`GAP`), bringing the total chip set to `9` while retaining **Max-2 FIFO** concurrency.
     - **Unified Inverted Right Y-Axis Rule**: When both `Pace` and `GAP` are active simultaneously, they MUST share a single unified inverted `min/km` Right Y-Axis (`min(Pace, GAP)` to `max(Pace, GAP)`, min span `>= 30 s/km`) so GAP plots strictly above Pace on climbs and below on descents.
     - **Default State on Open**: `[pace, gap]` on outdoor/elevation-available laps; `[pace]` on indoor/no-elevation laps with `GAP` disabled (`Requires Elevation Data`).
- **Status**: `CONFIRMED_FOR_SPRINT_11` (Formalized in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §14 and [`docs/01-product/prd.md`](./prd.md) §15; ready for `tech-lead` Phase 2).

---

### 2026-12-14 — Sprint 11 (`RunAnalyzer v1.10`) Client Demo & Final Sign-Off (`SPRINT_11_VALIDATED`)

- **Reviewed By**: `user` (Client Stakeholder) via `analyst`
- **Artifacts Inspected**: Golden PNGs `49`–`54` (`docs/04-reviews/screenshots/49-sprint11-lap-editor-elevation-first-and-toggles.png` through `54-sprint11-mobile-portrait-zoom-and-sticky.png`) following `CREV-12: APPROVED` (`0` warnings, `223 / 223` tests passing) and `DREV-11: APPROVED_FOR_DEMO` (tri-fixture invariance `84/100`, `71/100`, `83/100`).
- **Client Feedback**:
  - Validated Elevation-first `LapEditorTrack` (`Elevation` ON by default, independent `Pace` & `HR` toggles, live altitude & grade hover readout).
  - Validated Sticky 18-column TIER 4 `SplitsHeatmapTable` header with frozen `SPLIT` column, synced horizontal scroll, and non-blocking `ⓘ` tooltips.
  - Validated Unified scroll-safe Zoom & Pan (`- / × / + / Reset`, pinch, pan, `Ctrl`/`Cmd` + wheel) across Tier 2 Chart 1, Tier 3 Charts 2 (2D), 3, 4, 5 (1D), and `LapEditorTrack` (with Charts 6 & 7A cleanly excluded).
  - Validated Separated `Pace` and `GAP` independent chips in the Lap Detail Inspector with shared inverted `min/km` axis when both are active and free pairing (`GAP + HR`, etc.).
  - Validated full Italian (`IT`) localization and mobile portrait (`390×844`) responsive ergonomics.
- **Status**: **`SPRINT_11_VALIDATED`** — Sprint 11 (`RunAnalyzer v1.10`) officially approved and closed.


---

## Sprint 12 (`RunAnalyzer v1.11`) Client Demo & Validation — Tier 2 Chart 1 Free Individual Track Selection, Max-2 FIFO & Smart Dual-Axis (`US-67` – `US-69`)

- **Date**: 2026-12-15
- **Participants**: `analyst` ↔ `user` (following `CREV-13: APPROVED` & `DREV-12: APPROVED_FOR_DEMO`)
- **Reviewed Evidence**: Golden PNGs [`55-sprint12-chart1-default-pace-gap-unified-axis.png`](../04-reviews/screenshots/55-sprint12-chart1-default-pace-gap-unified-axis.png), [`56-sprint12-chart1-cross-domain-dual-axis-and-guards.png`](../04-reviews/screenshots/56-sprint12-chart1-cross-domain-dual-axis-and-guards.png), [`57-sprint12-chart1-italian-and-tcx-sensor-guards.png`](../04-reviews/screenshots/57-sprint12-chart1-italian-and-tcx-sensor-guards.png), and [`58-sprint12-chart1-mobile-portrait-free-tracks.png`](../04-reviews/screenshots/58-sprint12-chart1-mobile-portrait-free-tracks.png)
- **Status**: **`SPRINT_12_VALIDATED`**

### Client Feedback Summary
1. **Initial Visual Review Polish Loop (Resolved & Re-Verified)**:
   - Requested eliminating missing-glyph boxes (`▯`) for `↑` and `║` inside Chart 1's `EN`/`IT` Reading Guide text (`57`) and adding a dark rounded pill backdrop behind the `0%` and `50.0%` reference labels on the canvas (`56`).
   - Both fixes were implemented, verified inside Docker (`0` `dart analyze` warnings, `237/237` passing tests, `58/58` Golden PNGs), and re-inspected on updated PNGs `56` and `57`.
2. **Final Sign-Off (`SPRINT_12_VALIDATED`)**:
   - Approved **Approach 2** (14 pure individual toggleable track chips with Max-2 FIFO concurrency and strictly NO preset bar), default unified inverted `Pace + GAP` axis, cross-domain dual Y-axes (`GAP + Heart Rate`, `Grade + L/R Balance`) with crisp `0%`/`50.0%` pills, accurate TCX sensor-availability guards (`7/14` disabled), font-safe `EN`/`IT` Reading Guide, and zero-overflow `390×844` mobile portrait layout.


---

## Sprint 13 (`RunAnalyzer v1.12`) Client Demo & Validation — Per-Lap Run Type Evaluation, Smart Multi-Intensity Auto-Activation & Hybrid Tier 1–4 Calibration (`US-70` – `US-74`)

- **Date**: 2026-12-17
- **Participants**: `analyst` ↔ `user` (following `CREV-14: APPROVED` & `DREV-13: APPROVED_FOR_DEMO`)
- **Reviewed Evidence**: Golden PNGs [`59-sprint13-per-lap-auto-activated-header-and-tier1.png`](../04-reviews/screenshots/59-sprint13-per-lap-auto-activated-header-and-tier1.png), [`60-sprint13-lap-editor-per-lap-dropdown-stepper-and-ribbon.png`](../04-reviews/screenshots/60-sprint13-lap-editor-per-lap-dropdown-stepper-and-ribbon.png), [`61-sprint13-tier4-type-col-tooltip-inspector-and-chart1.png`](../04-reviews/screenshots/61-sprint13-tier4-type-col-tooltip-inspector-and-chart1.png), [`62-sprint13-italian-per-lap-localization.png`](../04-reviews/screenshots/62-sprint13-italian-per-lap-localization.png), and [`63-sprint13-mobile-portrait-per-lap.png`](../04-reviews/screenshots/63-sprint13-mobile-portrait-per-lap.png)
- **Status**: **`SPRINT_13_VALIDATED`**

### Client Feedback Summary
1. **Smart Auto-Activation & Cyan Header Visibility (`59`)**:
   - Validated the Cyan `Per-Lap Run Type` (`Tipo Corsa per Lap`) header option with automatic activation on mixed-phase/multi-intensity views (`25271317917.zip` `All Laps 10/10`) while preserving Single-Session defaults on steady runs (`24915433799.zip` `LL`, `25271317917.zip` `Active`-Only `CV`, `25136401457.zip` `RM`).
   - Praised the Cyan intensity-mix summary pill (`Per-Lap: 3×CV • 3×RM • 2×CR • 1×INT • 1×CL`) above Tier 1 and the Hybrid Tier 1 calibration (`73/100` vs forced single-session `70/100`, `Durability = 81/100` with Work-Bout `BFDI` isolation).
2. **Upgraded Lap Editor Ergonomics (`60`)**:
   - Approved the always-visible Green (`Auto`) / Amber (`Manual`) `Lap Run Type` dropdown with `GAP • HR` context and auto-switch to `Per-Lap` on `Apply`, the `< 3 / 10 >` lap stepper, timeline ribbon labels (`L1 • RM`, `L9 • RM`), and the conditional `Reset Lap Types (Auto)` button.
3. **Coherent Multi-Tier Calibration (`61`)**:
   - Validated Chart 1's scrub readout (`Lap 2 (Active • CV)`), Tier 4's dedicated `TYPE` column with Green Auto & Amber Manual (`CR*`) badges and truthful per-lap heatmap grading, and the Lap Inspector's `Lap Target: CR (Auto)` calibration & GPS pace coloring.
4. **Italian Localization & Mobile Responsiveness (`62`, `63`)**:
   - Confirmed authentic Italian terminology (`Tipo Corsa per Lap`, `TIPO`, `RIP`, `Target Per-Lap (CR • CL • RM • CV • RIP)`) and zero-overflow `390×844` smartphone portrait layout. Zero changes requested; Sprint 13 (`RunAnalyzer v1.12`) signed off.


---

### 2026-12-18 — Sprint 14 (`RunAnalyzer v1.13`) Requirements Discovery & Coherence Consultation (`CONFIRMED_FOR_SPRINT_14`)

- **Participants**: `user` (Client Stakeholder) ↔ `analyst`, with upfront consultation from `domain-expert` and `tech-lead`
- **Client Feature Request**: Add a footer action at the bottom of the dashboard allowing the runner to copy a token-optimized, zero-derived-data prompt containing full activity/device/sensor context, all laps, and maximum-sensitivity telemetry, instructing an external LLM to gather any missing information first and then perform a deep coaching analysis in Italian.
- **Confirmed Specification Decisions (6/6 Approved)**:
  1. **Dual-Mode Export (Resolving Sensitivity vs. Token Budget)**:
     - Primary **`Copy Compact Prompt`** using lap-boundary-aligned, active-only adaptive block averaging (`Auto` [default] / `10s` / `30s` / `Laps Only`, `~4k–13k` tokens, standard readable physical units with dynamic all-null column omission).
     - Secondary **`Download Full 1 Hz (.txt)`** exporting the Stage-1-masked 1 Hz telemetry package (`{sanitizedBaseName}_llm_1hz_prompt.txt`) for direct attachment to ChatGPT / Claude / Gemini Code Interpreter.
     - Tertiary **`Preview`** modal for inspecting the exact exported prompt before sharing (and serving as an automatic manual-copy fallback if Safari/HTTP restricts the Web Clipboard API).
  2. **Strict Zero-Derived-Data Boundary**: Exclude 100% of RunAnalyzer scores, KPIs, and verdicts AND Garmin/Firstbeat derived models (`Normalized Power`, `Training Effect`, `Calories`, redundant `VR%`/`GCT%`/`accumulatedPower`, raw `rrIntervalsMs`), while retaining Stage-1 sentinel hygiene (`""`), `pause_s`/`act` markers, and `powerWatts` with explicit source provenance (`Garmin Native` vs. `Stryd Footpod`).
  3. **Privacy-Safe by Default**: Automatically strip GPS `lat/lon`, device serial numbers, BLE MAC addresses, ANT+ device IDs, and `RunnerProfile.id`/`name` before export, visibly marked with a `Privacy-Safe` badge.
  4. **All Laps Exported**: Export all `EditableLap` rows (`1..K`), including warm-up, standing/walking rest laps (preserving Heart Rate Recovery), and cool-down even when excluded from dashboard KPIs, tagged with `phase`, `ui_inc` (`1`/`0`), `trigger`, `wkt_step`, `elapsed_s`/`timer_s`/`pause_s`, and Sprint 13 `run_type` (`auto`/`man`).
  5. **2-Phase Interactive Intake Protocol & Python/Code-Execution Rule**: Phase 1 caps clarifying questions to **one concise numbered batch (max 6–8 targeted, skippable questions)** covering external confounders absent from `.fit`/`.tcx` files before starting analysis; Phase 2 instructs the LLM to parse CSVs with Python / Code Execution when available (or avoid fabricated decimal precision when text-only) while strictly obeying all triggered `[SENSOR_CAVEATS]`.
  6. **Language & Strict Footer-Only Placement**: `[INSTRUCTIONS]` and `[SENSOR_CAVEATS]` automatically follow the active **`IT / EN`** app locale toggle (no separate redundant toggle inside the card; CSV column headers remain compact English for token/Python reliability). The export card renders strictly **below Tier 4** in `DashboardScreen` — **zero** button, chip, or anchor link in `ActivityBanner` or `TopControlBar`.
- **Status**: `CONFIRMED_FOR_SPRINT_14` (Formalized in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §17 and [`docs/01-product/prd.md`](./prd.md) §18 (`US-75` – `US-79`); ready for `tech-lead` Phase 2 Technical Architecture & Task Breakdown).


---

## Sprint 14 (`RunAnalyzer v1.13`) Client Demo & Validation — External LLM Deep-Analysis Prompt Export (`US-75` – `US-79`)

- **Date**: 2026-12-18
- **Participants**: `analyst` ↔ `user` (following `CREV-15: APPROVED` & `DREV-14: APPROVED_FOR_DEMO`)
- **Reviewed Evidence**: Golden PNGs [`64-sprint14-footer-llm-export-card-desktop.png`](../04-reviews/screenshots/64-sprint14-footer-llm-export-card-desktop.png), [`65-sprint14-preview-modal-and-laps-only-desktop.png`](../04-reviews/screenshots/65-sprint14-preview-modal-and-laps-only-desktop.png), [`66-sprint14-italian-tcx-footer-and-preview.png`](../04-reviews/screenshots/66-sprint14-italian-tcx-footer-and-preview.png), and [`67-sprint14-mobile-portrait-llm-export-card.png`](../04-reviews/screenshots/67-sprint14-mobile-portrait-llm-export-card.png)
- **Status**: **`SPRINT_14_VALIDATED`**

### Client Feedback Summary
1. **Strict Footer-Only Placement & Trust Badges (`64`, `67`)**: Validated the clean `Deep Analysis with External LLM` footer card below Tier 4 (with zero clutter added to `ActivityBanner` or `TopControlBar`), clear `Privacy-Safe` and `Zero Derived Metrics` badges, and zero-overflow `390×844` mobile portrait layout.
2. **Dual-Mode Export, Granularity Picker & Live Token Estimate (`64`, `65`)**: Validated `Auto` / `10s` / `30s` / `Laps Only` granularity switching with instant live token/row feedback (`~9,766 tokens • 462 rows`, `~1,877 tokens • 10 laps`), primary `Copy Compact Prompt`, and companion `Download Full 1 Hz (.txt)` (`9,068 rows, ~496 KB`) with Code Interpreter hint.
3. **All Laps, `[WORKOUT_PLAN]`, `[SENSOR_CAVEATS]` & Dynamic TCX Column Omission (`65`, `66`)**: Confirmed all `10` laps exported on `25271317917.zip` (including warmup/rest/cooldown with `ui_inc` and Sprint 13 `run_type` provenance), accurate Garmin Native power / default-profile caveats, and clean omission of unavailable Power/RD columns on `25136401457.zip` TCX.
4. **Natural Italian Localization & Clipboard-Blocked Fallback (`66`)**: Confirmed authentic Italian UI & caveats, compact English CSV headers, and clear amber manual-copy fallback banner inside `Anteprima Prompt LLM`. Zero changes requested; Sprint 14 (`RunAnalyzer v1.13`) officially signed off.


---

### 2026-12-19 — Sprint 15 (`RunAnalyzer v1.14`) Requirements Discovery & Confirmed Scope (`CONFIRMED_FOR_SPRINT_15`)

- **Participants**: `user` (Client / Physical Human) ↔ `analyst`, with upfront scientific & architectural consultation from `domain-expert` and `tech-lead`
- **Client Feature Requests**:
  1. **Smart Lap Division Buttons in the Lap Editor**: Add a **Clear All Laps (`Single Lap`)** button to collapse an activity into a 1-lap blank canvas for building custom laps from scratch, and an **Auto-Split by Terrain Grade (`Split by Grade`)** button to automatically place lap boundaries where climbs and descents start and end.
  2. **Hip-Driven vs. Leg-Driven Running Analysis ("Corsa d'Anca" vs. "Corsa di Gamba")**: Estimate the percentage breakdown (`Hip % / Leg %`) per lap (visualized via a per-lap bar/column chart) and expose a companion time-series axis in Chart 1.
- **Confirmed Specification Decisions (`A1`–`A4` Approved by Physical Human)**:
  1. **`A1` — 1-Click Smart Default (`Balanced`) for `Split by Grade` + `Single Lap` Blank Canvas**:
     - `Single Lap` collapses any partition into 1 full-run `EditableLap` (`[0.0, D_raw_total]`, `LapPhase.unknown`/`unstructured`, `manualRunType = null`, `LapSource.custom`), 100% draft-isolated and reversible via `Cancel` / `FIT Laps` / `Auto 1 km`.
     - `Split by Grade` operates as a single zero-friction 1-click smart default (`Balanced`: distance-domain `W = 100 m` centered macro-slope, `±2.0%` enter / `±1.0%` exit Schmitt-trigger hysteresis, `D_min = 250 m`, `|\Delta z_net| >= 6.0 m`, `< 150 m` brief-bench bridging & tail-sliver merge, `50 m` floor).
     - Indoor/no-elevation runs disable `Split by Grade` with tooltip; flat outdoor courses (`\Delta z_raw < 8.0 m` or `0` transitions) preserve existing draft laps non-destructively with an inline info notice.
  2. **`A2` — Multi-Tier Hip-Driven vs. Leg-Driven Surface Map (Tiers 2, 3 & 4 Only — Zero Tier 1 Churn)**:
     - **TIER 3 • CHART 8 (`HipVsLegPropulsionChart`)**: Primary visual home immediately adjacent to per-lap Charts 3 & 4 — top run-wide Teal/Amber horizontal split bar + `PropulsionConfidence` chip, per-lap 100% stacked columns (`0–100%`, `50%` midline, `║` discontinuity seams, `1.0×–10.0×` 1D zoom), interactive hover/tap Top 2–3 biomechanical driver readout, kinematic-proxy disclaimer, and `TelemetryUnavailableCard` on TCX/no-RD runs.
     - **TIER 2 • CHART 1 Track #15 (`Hip Drive %` / `Spinta Anca %`)**: Single complementary 30-second block-clamped rolling track chip (`[0%, 100%]` Y-axis with `50%` dashed midline, full Max-2 FIFO & Dual-Axis compatibility, scrub readout `Hip X% / Leg Y%`, disabled on TCX/no-RD runs). *(Confirmed "grafico del tire uno" referred to Tier 2 — Chart 1.)*
     - **TIER 4 (`SplitsHeatmapTable` / `SliverSplitsHeatmapTable`)**: Compact `HIP/LEG` (`ANCA/GAMBA`) column directly after `ORI` in lock-step sticky-header sync with non-punitive Teal/Neutral/Amber informational tinting, 3-section `ⓘ` header tooltip, and muted `—` on standing/no-RD laps.
     - **Strict Tier 1 Invariance**: **NO** Tier 1 KPI card or executive bar; **100% Sprint 1–14 Health Pillar & Overall Score invariance** (`84/100`, `71/100`, `83/100`).
  3. **`A3` — Strict Virtual Running Coach Invariance**:
     - **NO** Virtual Running Coach rules, strengths, or prescriptions are added or modified (100% Sprint 1–14 Coach invariance).
  4. **`A4` — Universal Font-Safe Terrain Slope Tags**:
     - Dynamic `LapTerrainCategory` (`Climb` / `Flat` / `Descent` — IT: `Salita` / `Piano` / `Discesa`) rendered via native Material `Icon` widgets (`Icons.trending_up`, `Icons.trending_flat`, `Icons.trending_down`) in Flutter UI and pure ASCII in `CustomPainter` canvases (guaranteeing zero missing-glyph `▯` boxes).
- **Status**: `CONFIRMED_FOR_SPRINT_15` (Formalized in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §18 and [`docs/01-product/prd.md`](./prd.md) §19 (`US-80` – `US-84`); ready for `tech-lead` Phase 2 Technical Architecture & Task Breakdown).


---

## Sprint 15 (`RunAnalyzer v1.14`) Client Demo & Validation — Smart Lap Division (`Single Lap` & `Split by Grade`), Universal Terrain Slope Tags & Hip-Driven vs. Leg-Driven Propulsion Analysis (`US-80` – `US-84`)

- **Date**: 2026-12-19
- **Participants**: `analyst` ↔ `user` (following `CREV-16: APPROVED` & `DREV-15: APPROVED_FOR_DEMO`)
- **Reviewed Evidence**: Golden PNGs [`68-sprint15-lap-editor-auto-grade-and-single-lap-desktop.png`](../04-reviews/screenshots/68-sprint15-lap-editor-auto-grade-and-single-lap-desktop.png), [`69-sprint15-tier3-chart8-hip-vs-leg-and-drivers-desktop.png`](../04-reviews/screenshots/69-sprint15-tier3-chart8-hip-vs-leg-and-drivers-desktop.png), [`70-sprint15-chart1-hip-drive-track-and-tier4-col-desktop.png`](../04-reviews/screenshots/70-sprint15-chart1-hip-drive-track-and-tier4-col-desktop.png), [`71-sprint15-italian-tcx-guards-and-flat-notice-desktop.png`](../04-reviews/screenshots/71-sprint15-italian-tcx-guards-and-flat-notice-desktop.png), and [`72-sprint15-mobile-portrait-lap-editor-and-chart8.png`](../04-reviews/screenshots/72-sprint15-mobile-portrait-lap-editor-and-chart8.png)
- **Status**: **`SPRINT_15_VALIDATED`**

### Client Feedback Summary
1. **Smart Lap Division & Terrain Slope Tags (`68`, `71`, `72`)**: Validated intuitive placement of `Single Lap` (`Lap Unico`) and 1-click `Split by Grade` (`Lap per Pendenza`) in the 2-row Lap Editor toolbar, accurate `23`-lap topographic segmentation on `24915433799.zip` (`6` climbs, `12` flats, `5` descents) aligned with the elevation trace, non-destructive flat-course preservation on TCX (`27/27` laps kept with clear Italian notice), and crisp Material-icon `Climb`/`Flat`/`Descent` badges with zero missing glyphs.
2. **Hip-Driven vs. Leg-Driven Propulsion Across Tiers 2, 3 & 4 (`69`, `70`, `71`, `72`)**:
   - Validated **Tier 3 • Chart 8** (`62% Hip / 38% Leg` run-wide bar, cold-start vs. settled groove progression, non-penalized uphill `L8 +2.2%` at `59% Hip`, `4x1600m` `║` discontinuity seams, Top 3 biomechanical driver pills, and transparent kinematic-proxy disclaimer).
   - Validated **Tier 2 • Chart 1 Track #15** (`Hip Drive %` / `Spinta Anca %` paired via Dual-Axis with `Grade`, `0–100%` + dashed `50%` midline) and **Tier 4 `HIP/LEG` (`ANCA/GAMBA`)** sticky column with soft non-punitive Teal/Neutral/Amber tinting and muted `—` on no-RD TCX runs.
   - Validated authentic Italian (`IT`) localization, graceful TCX degradation, zero-overflow `390×844` mobile portrait layout, and 100% Tier 1 / Virtual Coach invariance. Zero changes requested; Sprint 15 (`RunAnalyzer v1.14`) officially signed off.


---

### 2026-12-19 — Post-Sprint 15 Quick Refinement (`v1.14.1`): Remove Sample Activities from Homepage Empty State

- **Initiated By**: `user` (Physical Human)
- **Change**: Removed the 3 bundled sample activity links (`empty_state_sample_long_run`, `empty_state_sample_threshold`, `empty_state_sample_tcx_track`) and sample divider from the homepage empty state in [`lib/ui/dashboard_screen.dart`](../../lib/ui/dashboard_screen.dart) so the landing screen presents exclusively the primary `.fit`/`.zip`/`.tcx` Upload CTA and the local-processing Privacy Notice. (`AppController.loadSampleActivity` and `SampleFixtureId` remain intact for automated Docker tests and diagnostic fixtures.)
- **Status**: `APPLIED_AND_VERIFIED`


---

### 2026-12-19 — Post-Sprint 15 Quick Enhancement (`v1.14.2`): Add `Hip Drive %` (`Spinta Anca %`) Track & Header Badge to Lap Detail Inspector Modal

- **Initiated By**: `user` (Physical Human)
- **Change**: Extended the On-Demand Lap Detail Inspector (`LapInspectorData`, `LapInspectorService`, `LapElevationOverlayChart`, `LapInspectorHeader`) with:
  1. **`LapOverlayMetric.hipDrivePercent` (10th overlay chip)**: Reuses the exact 30-second block-clamped rolling `smoothedHipDrivePercent` from `PropulsionEngine` (`[0%, 100%]` fixed Y-axis with dashed `50%` equilibrium midline, Max-2 FIFO compatible, localized `Hip Drive %` / `Spinta Anca %` chip and `Hip X% / Leg Y%` / `Anca X% / Gamba Y%` scrub readout, disabled with `Requires Running Dynamics Sensor` tooltip on TCX/no-RD laps).
  2. **Header Propulsion Badge (`lap_inspector_propulsion_badge`)**: Displays the inspected lap's compact non-punitive Teal/Slate/Amber propulsion split (`H X% / L Y%` | `A X% / G Y%`) beside `TerrainSlopeBadge` whenever Running Dynamics telemetry is available.
- **Status**: `APPLIED_AND_VERIFIED`


---

### 2026-12-19 — Sprint 16 (`RunAnalyzer v1.15`) Discovery, Root-Cause Audit & Confirmed Scope (`CONFIRMED_FOR_SPRINT_16`)

- **Participants**: `user` (Client / Physical Human) ↔ `analyst`, with independent read-only scientific & architectural audits from `domain-expert` and `tech-lead`
- **Client Critique & Real-World Evidence**:
  - The Physical Human shared a real-world Lap Editor screenshot of `Split by Grade` (`Lap per Pendenza`) showing three severe segmentation failures on a rolling road course:
    1. `L1` welded a sustained gentle climb, an overpass-notched summit, and a long descent into a single lap;
    2. `L2–L6` fractured a short undulating middle climb into `5` unreadable micro-slivers;
    3. `L7` welded a saddle, a climb to the highest peak, and a massive `~30%`-of-run final descent into one lap.
- **Multidisciplinary Root-Cause Audit (`domain-expert` + `tech-lead` + `analyst`)**:
  - Confirmed a **100% conceptual/algorithmic design flaw** (zero coding bugs) in Sprint 15's §18.2 local-derivative (`W = 100 m`) fixed-threshold (`±2.0% / ±1.0%`) Schmitt-trigger FSM: **integral blindness** on sustained gentle hills (`±0.6%–1.9%`), **opposite-sign climb+descent cancellation** across crests/valleys, **rolling-ridge chattering & phase lag** (also visible in Sprint 15 PNG `68`'s twin 5-sliver summit clusters on `24915433799.zip`), and **grade-only `±1.5%` terrain tagging** mislabeling multi-kilometer climbs/descents as `Flat`.
  - Converged on **5-Stage `TP-PLA`** (zero-phase Gaussian smoothing + 1D topological persistence crests/valleys + constrained vertical-residual RDP knees + visual pin snapping + flat/barometric-drift guards) and strengthened `.agents/agents/domain-expert.md` §3.2 with a mandatory **Visual Signal-to-Boundary Alignment & Anti-Chatter Checklist** for all future `DREV` reviews.
- **Confirmed Specification Decisions (`A1`–`A3` Approved by Physical Human)**:
  1. **`A1` — 1-Click `Balanced` Toolbar Button + Contextual Post-Split Granularity Banner**:
     - Clicking **`Split by Grade`** (`Lap per Pendenza`) in Row 2 executes **`GradeSplitGranularity.balanced`** immediately in 1 click with zero idle toolbar clutter.
     - Immediately after splitting, the inline confirmation banner (`Created {Count} terrain laps ({Granularity})`) hosts a compact 3-way segmented selector — **`Macro` | `Balanced` | `Detailed`** (`Macro` | `Bilanciato` | `Dettagliato`) — enabling 1-tap live re-segmentation on the same elevation profile.
  2. **`A2` — Same-Sign Slope-Regime Knees Enabled (Stage 4 Constrained vRDP)**:
     - Within each monotonic crest-to-valley span, Stage 4 splits at **both** `Flat ↔ Slope` transitions ($\Delta g_{\text{flatToSlope}}$) **and** genuine same-sign pitch changes (e.g., `Gentle Climb +0.8% → Steep Climb +3.6%`, gated by vertical residual $\ge E_{\text{knee}}$, sub-leg length $\ge L_{\min}$, and $\Delta g_{\text{sameSign}}$).
  3. **`A3` — Universal 5-Tier Dual-Criteria `LapTerrainCategory`**:
     - Upgrade `LapTerrainCategory` across all surfaces (`LapActionBottomSheet`, `LapInspectorHeader`, Tier 3 Chart 8 hover readout, and Tier 4 `GRADE` column) to **5 font-safe Material-icon tiers** combining grade `%` and net elevation displacement $\Delta z_{\text{net}}$: **`Steep Climb`** (`Salita Ripida`), **`Gentle Climb`** (`Salita Leggera`), **`Flat`** (`Piano`), **`Gentle Descent`** (`Discesa Leggera`), and **`Steep Descent`** (`Discesa Ripida`).
- **Status**: `CONFIRMED_FOR_SPRINT_16` (Formalized in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §19 and [`docs/01-product/prd.md`](./prd.md) §20 (`US-85` – `US-88`); ready for `tech-lead` Phase 2 Technical Architecture & Task Breakdown).


---

### 2026-12-19 — Sprint 16 (`RunAnalyzer v1.15`) Client Demo & Final Validation (`SPRINT_16_VALIDATED`)

- **Participants**: `analyst` ↔ `user` (Client / Stakeholder)
- **Demo Package Reviewed**: [`docs/04-reviews/screenshots/diagnostic-report.md`](../04-reviews/screenshots/diagnostic-report.md) (§17), [`docs/04-reviews/domain-reviews.md`](../04-reviews/domain-reviews.md) (`DREV-16: APPROVED_FOR_DEMO`), and Golden PNGs `68` (refreshed), `73`, `74`, `75`.
- **Client Validation Summary**:
  - **`A1` (1-Click `Balanced` + Contextual `Macro | Balanced | Detailed` Banner)**: Confirmed clean idle Row 2 toolbar, immediate `13` well-proportioned terrain laps on `24915433799.zip` (replacing Sprint 15's `23` fragmented laps), crisp contextual banner (`Macro | Balanced | Detailed` / `Macro | Bilanciato | Dettagliato`), and zero-overflow mobile portrait (`390×844`) wrapping.
  - **`A2` (Peak/Trough Alignment, Same-Sign Knees & Overpass/Hump Filtering)**: Confirmed exact `6` clean laps on the `18.00 km` user-screenshot morphology fixture with pins dead-on every crest, valley, and saddle (`maxPinErr = 10.0 m`), ignoring both overpass notches/bumps and middle-ridge micro-undulations.
  - **`A3` (Universal 5-Tier Font-Safe Terrain Badges)**: Confirmed all 5 color-coded Material-icon tiers (`Steep Climb` / `Salita Ripida`, `Gentle Climb` / `Salita Leggera`, `Flat` / `Piano`, `Gentle Descent` / `Discesa Leggera`, `Steep Descent` / `Discesa Ripida`) across Lap Editor, Lap Inspector, Lap Detail Sheet, Tier 3 Chart 8, and Tier 4 `GRADE` column in `EN` & `IT`.
- **Verdict**: **`SPRINT_16_VALIDATED`** (Zero requested changes; Checkpoint 5 completed).


---

### 2026-12-19 — Sprint 16 Real-World Fixture Follow-Up (`invernalissima_2026.zip` Permanently Added)

- **Participants**: Physical Human ↔ `analyst`
- **Real-File Verification (`invernalissima_2026.zip` / `25380571975_ACTIVITY.fit`, `21.28 km`, `51.6 m` elevation span)**:
  - Verified live `TP-PLA` output directly on the Physical Human's real race file: **`Macro` = `2` laps** (`0–14.93 km` outbound climb + `14.93–21.28 km` return descent), **`Balanced` = `7` laps** (detecting the long `6.51–9.35 km` descent `L2`, the `14.93–21.28 km` final descent `L7`, and every intermediate crest/valley while ignoring overpass notches/bumps), **`Detailed` = `9` laps**.
- **Client Decisions Confirmed**:
  1. **False-Flat Threshold Retained (`±0.50%`)**: Confirmed `L1` (`+0.43%`, `+28.0 m`) and `L2` (`-0.40%`, `-11.4 m`) remain classified as `Piano` (false-flat) per §19.3 — zero change to the 5-tier dual-criteria thresholds.
  2. **Permanent Regression Fixture**: Approved adding [`test/fixtures/invernalissima_2026.zip`](../../test/fixtures/invernalissima_2026.zip) permanently to `test/fixtures/` with dedicated unit regression tests, §17 diagnostic report telemetry, and Golden PNG `76`.


---

### 2026-12-20 — Sprint 17 (`RunAnalyzer v1.16`) Confirmed UI/UX Requirements (`CONFIRMED_FOR_SPRINT_17`)

- **Participants**: Physical Human (`user`) ↔ `analyst`, with scientific & telemetry specification finalized by `domain-expert` ([`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §20)
- **Confirmed Client Scope Decisions (4 Core Improvements)**:
  1. **Lap Inspector (`LapElevationOverlayChart`) — Full 15-Metric Parity, Pace + HR Default & Independent Scroll-Safe 1D Zoom (`US-89`)**:
     - Expand `LapOverlayMetric` from `10` to all **`15` canonical streams** in exact `ExplorerMetric` order and accent color palette (`pace`, `gap`, `grade`, `heartRate`, `efGap`, `power`, `reGap`, `cadence`, `stepLength`, `gct`, `flightTime`, `kLeg`, `verticalOscillation`, `gctBalance`, `hipDrivePercent`), applying lap-clamped light smoothing (`3 s` HR, `5 s` derived/RD, `30 s` Hip Drive %, direct Stage 3 grade), pause stroke-break gating (`v >= 1.80 m/s`), `validCount >= 2`, and elevation guards strictly on `gap` and `grade` (§20.1.1).
     - Default on fresh activity load to **`[pace, heartRate]`** via the 6-step deterministic fallback chain (§20.2.2), preserving Max-2 FIFO concurrency and the unified inverted Right Y-Axis whenever `{pace, gap}` are selected together.
     - Add independent scroll-safe 1D horizontal chart zoom (`1.0×–16.0×`) with bottom-anchored `ChartZoomViewportBar` + right-aligned `ChartZoomToolbar` (`- | {z}× | + | Reset` directly beneath the plot canvas per PRD §21.4), `Ctrl/⌘ + Scroll`, touch pinch, clamped horizontal drag-pan when zoomed, strict independence from GPS map zoom, accurate zoom-aware GPS scrub beacon sync ($u_{\text{lap}} = u_0 + u_{\text{plot}}/z$), zoom-invariant global lap Y-axes, and auto-reset to `1.0×` on lap switch.
  2. **Tier 2 Chart 1 (`SynchronizedExplorerChart`) — Default Pre-Selection to Pace + Heart Rate (`US-90`)**:
     - Update `ExplorerTrackService.defaultTracksFor` so fresh activity load defaults to **`[pace, heartRate]`** (`Pace` inverted solid on Left Y-Axis with `min/km ↑ faster` cue; `Heart Rate` dashed on Right Y-Axis) using the identical 6-step deterministic fallback chain (§20.2.2), preserving user track selection across in-session phase-filter/lap edits and preserving unified `{pace, gap}` axis scaling when manually paired.
  3. **Immediate File Upload Loading Feedback — All Entry Points (`US-91`)**:
     - Show immediate, visible loading feedback (dark-lab spinner card with localized `Analyzing activity…` / `Analisi attività in corso…` title & subtitle + Top Control Bar `Loading…` / `Caricamento…` button indicator) whenever the user picks a `.fit`/`.tcx`/`.zip` file from the **Home Page** empty-state CTA, the **Top Control Bar** `Upload` button (even with an existing activity open), or sample loading.
     - Eliminate both Flutter Web stalls: trigger `isLoading` immediately upon file selection (before `FileReader.readAsArrayBuffer` completes, cleanly remaining idle on picker cancel) and yield a paint frame before synchronous decoding and biomechanics calculation run.
  4. **Exclusive 4-Tier Dashboard Accordion (`US-92`)**:
     - Convert the 4 `TierSectionHeader` bars (`TIER 1`, `TIER 2`, `TIER 3`, `TIER 4`) in `DashboardScreen` into an interactive **exclusive single-open accordion**: opening a TIER closes the previously open TIER; **`TIER 1`** starts expanded by default on new activity load (preserving the currently open/closed TIER across in-session profile, run-type, locale, or lap edits); clicking the currently open TIER collapses it (allowing all 4 TIERs to be collapsed simultaneously); the footer **`LlmPromptExportCard`** remains independent and always visible below the 4 accordion sections; `SliverSplitsHeatmapTable` preserves sticky headers when `TIER 4` is open; `LapInspectorHost` continues opening cleanly from `TIER 2` or `TIER 4`.
- **Status**: `CONFIRMED_FOR_SPRINT_17` (Formalized in [`docs/01-product/domain-guidelines.md`](./domain-guidelines.md) §20 and [`docs/01-product/prd.md`](./prd.md) §22 (`US-89`–`US-93`); ready for `tech-lead` Phase 2 Technical Architecture & Task Breakdown).


---

### 2026-12-21 — Sprint 17 (`RunAnalyzer v1.16`) Client Demo & Validation Sign-Off (`SPRINT_17_VALIDATED`)

- **Participants**: `analyst` ↔ `user` (following `CREV-18: APPROVED` and `DREV-17: APPROVED_FOR_DEMO`)
- **Reviewed Evidence**: Golden PNGs [`77`](../04-reviews/screenshots/77-sprint17-exclusive-accordion-and-loading-desktop.png), [`78`](../04-reviews/screenshots/78-sprint17-chart1-pace-hr-and-lap-inspector-15metrics-zoom-desktop.png), [`79`](../04-reviews/screenshots/79-sprint17-italian-tcx-15metrics-guards-and-accordion-desktop.png), and [`80`](../04-reviews/screenshots/80-sprint17-mobile-portrait-accordion-and-lap-inspector-zoom.png) (`EN`/`IT`, desktop `1440×900` & mobile portrait `390×844`) plus [`diagnostic-report.md`](../04-reviews/screenshots/diagnostic-report.md) (§18).
- **Client Validation Summary**:
  1. **Lap Detail (`LapElevationOverlayChart`)**: All 15 canonical metrics match Tier 2 Chart 1 in English and Italian (`Falcata`, `TCS`, `Volo`, `Osc. Verticale`, `Bilanc. S/D`, `Spinta Anca %`), `.tcx` sensor guards disable unavailable streams accurately (`7/15` enabled / `8/15` disabled), `[Passo, Freq. Cardiaca]` opens by default, and the independent bottom-anchored `1.0×–16.0×` zoom toolbar keeps the GPS map zoom independent while syncing the scrub beacon.
  2. **Tier 2 Chart 1 (`SynchronizedExplorerChart`)**: Opens directly with `Pace` + `Heart Rate` pre-selected by default.
  3. **Immediate File Upload Loading Feedback**: Displays immediate dark-lab spinner card (`Analyzing activity…` / `Analisi attività in corso…` + filename) and Top Control Bar spinner (`Loading…` / `Caricamento…`) across both desktop and mobile.
  4. **Exclusive 4-Tier Dashboard Accordion**: `TIER 1` opens by default on new file load, opening another tier collapses the previous one, clicking the active tier collapses all 4 sections cleanly, and the External LLM Export panel remains independently visible at the footer.
- **Verdict**: **`SPRINT_17_VALIDATED`** (Zero requested changes; Sprint 17 milestone complete).


---

### 2026-12-21 — Sprint 18 (`RunAnalyzer v1.17`) Post-Sprint 17 Client Feedback & Confirmed Scope (`CONFIRMED_FOR_SPRINT_18`)

- **Participants**: Physical Human (`user`) ↔ `analyst`
- **Client Critique of Sprint 17 Accordion**:
  - After live inspection of Sprint 17 (`v1.16`), the Physical Human identified three UX clarity gaps in the Exclusive 4-Tier Dashboard Accordion:
    1. Accordion headers looked too much like static section dividers (dim, tiny chevron isolated on the far right with weak click affordance);
    2. Tier titles felt overly academic/abstract (`Executive Summary & Coaching`, `Synchronized Time-Series Explorer`, `Biomechanics & Physiology Deep-Dive`), making it unclear at a glance what each section contains before opening;
    3. Once expanded, child cards floated below the header without a clear unified visual frame connecting them to their parent TIER.
- **Confirmed Pure-UI/UX Redesign Decisions (Zero Domain Formula Changes)**:
  1. **Unmistakable Clickable Accordion Signifiers (`US-94`)**:
     - Replace the isolated dim chevron with an explicit high-contrast trailing action pill: **`Expand`** + native chevron (`Apri` in `IT`) when collapsed and **`Collapse`** + native chevron (`Chiudi` in `IT`) when expanded (strictly font-safe native Material icons, zero raw Unicode triangles, overflow-free at `375 px`).
     - Add a **`4 px` left vertical accent stripe** (bright cyan when expanded, muted cyan/slate when collapsed), a **distinctive thematic native Material icon** beside each `TIER 1–4` badge, and crisp hover highlight + pointer cursor.
  2. **Plain-Language Tier Titles + Live Content-Preview Chips (`US-95`)**:
     - Replace abstract titles and dim subtitle walls with clear, larger, full-contrast plain-language titles (`EN` & `IT`) paired with a clean horizontal `Wrap` of **live content-preview chips** directly inside each header (visible both collapsed and expanded):
       - **TIER 1**: `Health Score, 16 KPIs & Virtual Coach` / `Valutazione, 16 KPI e Virtual Coach` — live chips: `Score {N}/100` (`Punteggio {N}/100`), `16 KPIs` (`16 KPI`), `Virtual Coach` (or `Virtual Coach ({C})` when prescriptions `> 0`).
       - **TIER 2**: `Run Telemetry Timeline (15 Metrics)` / `Andamento Corsa nel Tempo (15 Metriche)` — chips: `Multi-Metric Chart` (`Grafico Multi-Metrica`), `Elevation` (`Altimetria`), `Click Lap -> Map` (`Click su Lap -> Mappa`, font-safe Material arrow or pure ASCII `->`).
       - **TIER 3**: `Biomechanics, Symmetry & Fatigue` / `Analisi Biomeccanica, Simmetria e Fatica` — chips: `7 Charts` (`7 Grafici`), `Stiffness` (`Rigidità`), `L/R Symmetry` (`Simmetria S/D`), `Hip vs Leg` (`Spinta Anca/Gamba`), `Decoupling` (`Deriva`), `Fatigue` (`Fatica`).
       - **TIER 4**: `Per-Lap & Per-Km Detailed Table` / `Tabella Dettaglio per Lap e Chilometro` — live chips: `{N} Laps` (`{N} Lap` — live included lap count), `Heatmap Table` (`Tabella Heatmap`), `Lap Map & Profile` (`Dettaglio & Mappa Lap`).
  3. **Unified Visual Containment of Expanded Sections — Strictly NO Quick-Jump Bar (`US-96`)**:
     - Collapsed headers render as standalone rounded cards (`BorderRadius.circular(10)`).
     - Expanded `TIER 1`, `TIER 2`, and `TIER 3` seamlessly fuse header (`BorderRadius.vertical(top: Radius.circular(10))`) and framed body (`BorderRadius.vertical(bottom: Radius.circular(10))`, dark-tinted surface, `1.2 px` cyan border, continuous `4 px` left cyan accent stripe) into one unified accordion container.
     - Expanded `TIER 4` joins flush to `SliverSplitsHeatmapTable` with matching cyan containment while **100% preserving Sprint 11's pinned sticky table header** inside `CustomScrollView`.
     - **Explicitly Rejected by Client**: Strictly **NO** internal quick-jump summary bar inside any expanded TIER.
- **Status**: `CONFIRMED_FOR_SPRINT_18` (Formalized in [`docs/01-product/prd.md`](./prd.md) §23 (`US-94`–`US-96`); zero domain math changes required; ready for `tech-lead` Phase 2 Technical Architecture & Task Breakdown).


---

### 2026-12-21 — Sprint 18 (`RunAnalyzer v1.17`) Client Demo & Validation Sign-Off (`SPRINT_18_VALIDATED`)

- **Participants**: `analyst` ↔ `user` (following `CREV-19: APPROVED` and `DREV-18: APPROVED_FOR_DEMO`)
- **Reviewed Evidence**: Refreshed Golden PNGs [`77`](../04-reviews/screenshots/77-sprint17-exclusive-accordion-and-loading-desktop.png), [`78`](../04-reviews/screenshots/78-sprint17-chart1-pace-hr-and-lap-inspector-15metrics-zoom-desktop.png), [`79`](../04-reviews/screenshots/79-sprint17-italian-tcx-15metrics-guards-and-accordion-desktop.png), [`80`](../04-reviews/screenshots/80-sprint17-mobile-portrait-accordion-and-lap-inspector-zoom.png), and new Golden PNG [`81`](../04-reviews/screenshots/81-sprint18-accordion-clarity-tier3-and-tier4-containment-desktop.png) (`EN`/`IT`, desktop `1440×900` & mobile portrait `390×844`).
- **Client Validation Summary**:
  1. **Unmistakable Clickable Accordion Signifiers**: Bordered `Expand` / `Collapse` (`Apri` / `Chiudi`) action pills with native chevrons, thematic Material icons per tier, and `4 px` left vertical accent stripes clearly communicate clickability and open/closed state.
  2. **Plain-Language Titles & Live Content-Preview Chips**: Clear, immediate titles paired with live `Score {N}/100`, `Virtual Coach`, and `{N} Laps` preview chips make every tier's contents obvious both collapsed and expanded across desktop and `390×844` mobile portrait in `EN` and `IT`.
  3. **Unified Visual Containment (Strictly NO Quick-Jump Bar)**: Expanded `TIER 1`–`TIER 3` fuse seamlessly onto framed body containers and expanded `TIER 4` joins flush onto the sticky-header Splits Heatmap Table with unbroken `4 px` cyan left stripes, zero internal quick-jump bar, and permanently visible footer External LLM Export card.
- **Verdict**: **`SPRINT_18_VALIDATED`** (Zero requested changes; Sprint 18 milestone complete).
