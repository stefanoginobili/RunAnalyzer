# User Demo & Feedback Log — RunAnalyzer

> **Managed by**: `analyst` and `user`  
> **Status**: `SPRINT_1_VALIDATED`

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
