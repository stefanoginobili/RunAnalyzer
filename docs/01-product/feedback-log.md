# User Demo & Feedback Log — RunAnalyzer

> **Managed by**: `analyst` and `user`  
> **Status**: `SPRINT_3_VALIDATED`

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
