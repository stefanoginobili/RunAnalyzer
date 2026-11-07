# Pre-Demo Domain Validation Log — Running & Biomechanics Consultant

> **Reviewer**: `domain-expert` (Running & Biomechanics Consultant)  
> **Coordinator**: `analyst`

Before the **Analyst** presents any increment to the **User**, the **Domain Expert** reviews the application's calculations, derived metrics, coaching advice, and charts to verify that everything is scientifically accurate and respects the guidelines in [`docs/01-product/domain-guidelines.md`](../01-product/domain-guidelines.md).

---

## Domain Validation History

### Domain Review `DREV-01` — Sprint 1 (`TASK-01` through `TASK-05` — Full End-to-End Biomechanics & Coaching Dashboard)
- **Date**: `2026-11-07`
- **Fixture Audited**: `test/fixtures/24915433799.zip` (`24915433799_ACTIVITY.fit`, $28.90\text{ km}$ long run, $9,068$ total records / $9,012$ active running samples)
- **Active Runner & Hardware Profile**: `Default Runner (Epix 2 Pro + HRM-200 + RD Pod)` ($m = 91.0\text{ kg}$, $H = 172.0\text{ cm}$, explicit anatomical leg length $L_0 = 80.0\text{ cm} = 0.80\text{ m}$, $\text{HR}_{\text{rest}} = 40\text{ bpm}$, $\text{HR}_{\max} = 180\text{ bpm}$, $\text{LTHR} = 165\text{ bpm}$, $\text{Threshold Pace} = 4\text{:}35\text{ /km}$, `Tier 1 — Waist / Pelvic CoM [Gold Standard]`)
- **Outcome**: **`APPROVED_FOR_DEMO`**

#### 1. Calculations, Mathematical Formulas & Signal Hygiene Audit
Every formula in `docs/01-product/domain-guidelines.md` was independently cross-checked by hand against the sample-level and run-wide outputs in `diagnostic-report.json` and `diagnostic-report.md`:

1. **Telemetry Ingestion, Hardware Discovery & 4-Stage Signal Hygiene**:
   - **Verified**: All three sensors in the `.fit` file were accurately identified from `device_info` messages: **Garmin Epix 2 Pro** (`Prod 4313, SW 27.18`), **Garmin HRM-200 Chest Strap** (`Prod 4606, SW 5.1`), and **Garmin Running Dynamics Pod** (`Prod 2593, SW 2.4`), automatically activating the `Tier 1 CoM (High Confidence)` badge.
   - **Verified**: Stage 2 Active Running Gate ($v \ge 1.80\text{ m/s}$, $\text{SPM} \ge 135$) cleanly filtered $9,068$ raw records to $9,012$ active running samples ($150.2\text{ min}$, $28.90\text{ km}$), and Stage 4 Warm-Up Gate ($t \ge 600\text{ s}$) retained $8,413$ steady-state samples for aerobic decoupling.
2. **Temporal Gait & Duty Factor ($T_{\text{step}}, t_f, DF_{\text{step}}, DF_{\text{stride}}$)**:
   - **Verified**: Mean $\text{SPM} = 178.39\text{ spm} \implies T_{\text{step}} = \frac{60000}{178.39} = 336.34\text{ ms}$. With mean $t_c = 259.67\text{ ms}$, Flight Time $t_f = 76.91\text{ ms}$, Step Duty Factor $DF_{\text{step}} = \frac{t_c}{T_{\text{step}}} = 77.16\%$, and Stride Duty Factor $DF_{\text{stride}} = \frac{DF_{\text{step}}}{2} = 0.39$. Exact match.
3. **Morin et al. (2005) Sine-Wave Spring-Mass Model ($F_{\max}, \Delta y_{\text{stance}}, k_{\text{vert}}, \tilde{k}_{\text{vert}}, \Delta L, k_{\text{leg}}, \tilde{k}_{\text{leg}}, \tilde{K}_{\text{leg}}$)**:
   - **Verified**: For $m = 91.0\text{ kg}$, $g_0 = 9.80665\text{ m/s}^2$ ($m g_0 = 892.41\text{ N}$), $t_c = 0.25967\text{ s}$, $t_f = 0.07691\text{ s}$:
     - Peak vGRF: $F_{\max} = 892.41 \times \frac{\pi}{2} \times \left(\frac{0.07691}{0.25967} + 1\right) = 1819.35\text{ N}$ ($2.04\text{ BW}$). Exact match.
     - Stance CoM displacement: $\Delta y_{\text{stance}} = \frac{1819.35 \times (0.25967)^2}{91.0 \times \pi^2} - \frac{9.80665 \times (0.25967)^2}{8} = 0.05355\text{ m}$ ($5.36\text{ cm}$).
     - Vertical Stiffness: $k_{\text{vert}} = \frac{1819.35}{1000 \times 0.05355} = 33.98\text{ kN/m}$ ($\tilde{k}_{\text{vert}} = \frac{33.98}{91.0} = 0.373\text{ kN/m/kg}$). Exact match.
     - Leg Compression ($\Delta L$) with explicit $L_0 = 0.80\text{ m}$ and $v = 3.1906\text{ m/s}$: $\Delta L = 0.80 - \sqrt{0.80^2 - (0.41425)^2} + 0.05355 = 0.11495 + 0.05355 = 0.1685\text{ m}$.
     - Leg Spring Stiffness: $k_{\text{leg}} = \frac{1819.35}{1000 \times 0.1685} = 10.81\text{ kN/m}$ ($\tilde{k}_{\text{leg}} = \frac{10.81}{91.0} = 0.119\text{ kN/m/kg}$; Dimensionless $\tilde{K}_{\text{leg}} = \frac{k_{\text{leg}} L_0}{m g_0} = 9.69$). Exact match.
     - Stance Elastic Fraction ($\text{SEF}$): With $\Delta y_{\text{flight}} = \frac{g_0 t_f^2}{8} = 7.25\text{ mm}$ and $\Delta y_{\text{meas}} = 74.0\text{ mm}$, $\text{SEF} = \frac{74.0 - 7.25}{74.0} = 89.9\%$. Exact match.
4. **Minetti (2002) Grade-Adjusted Pace (GAP), Running Effectiveness ($RE_{\text{GAP}}$) & Specific Mechanical Cost ($C_{\text{mech}}$)**:
   - **Verified**: Across undulating terrain ($+297\text{ m} / -295\text{ m}$), mean pace $5\text{:}13\text{ /km}$ ($3.19\text{ m/s}$) adjusts to $\text{GAP } 5\text{:}10\text{ /km}$ ($3.22\text{ m/s}$) and $v_{\text{NGP}} = 3.27\text{ m/s}$. Uphill splits (e.g., Split 8 at $+2.2\%$ grade: Pace $5\text{:}12\text{/km} \rightarrow \text{GAP } 4\text{:}36\text{/km}$) and downhill splits (e.g., Split 9 at $-1.9\%$ grade: Pace $4\text{:}59\text{/km} \rightarrow \text{GAP } 5\text{:}29\text{/km}$) obey Minetti's 5th-order polynomial.
   - **Verified**: At $P = 395.6\text{ W}$ and $m = 91.0\text{ kg}$ ($4.35\text{ W/kg}$), $RE = \frac{3.1906}{4.3477} = 0.74\text{ kg/N}$ ($RE_{\text{GAP}} = 0.75\text{ kg/N}$) and $C_{\text{mech}} = 1.37\text{ J/kg/m}$.
5. **Bilateral GCT Balance ($B_L / B_R$), Contact Time Asymmetry ($\Delta t_{c,LR}$), Decoupling & Iso-Pace Fatigue Drift ($\text{BFDI}$)**:
   - **Verified**: Mean $B_L = 49.25\%\text{ L} / 50.75\%\text{ R}$, $\Delta t_{c,LR} = 5.48\text{ ms}$ (Right foot $+3.9\text{ ms}$ mean bias), with Asymmetry Fatigue Shift $\Delta |AI_{\text{GCT}}| = -0.17\%$ (converging to $50.1\%\text{ L}$ in Km 28–29).
   - **Verified**: Post-warmup Aerobic Decoupling $Pa:Hr = 4.20\%$ ($\text{EF}_{\text{GAP}}: 1.29 \rightarrow 1.23\text{ m/beat}$) and $Pw:Hr = 8.26\%$ ($\text{EF}_{\text{Power}}: 2.67 \rightarrow 2.44\text{ W/bpm}$).
   - **Verified**: Iso-Pace Fatigue Drift ($T_1 \rightarrow T_3$) shows $\text{BFDI} = 0.9 / 100$ ($\Delta k_{\text{leg}} = -0.18\%$, $\Delta t_c = -1.62\%$, $\Delta \text{VR} = -11.94\%$, $\Delta |AI_{\text{GCT}}| = -0.17\%$).

#### 2. Visual Charts & UI Screenshots Check (`01-*.png` through `07-*.png`)
All 7 screenshots were visually inspected and verified:
- `01-full-dashboard-overview.png` & `02-tier1-executive-and-coach.png`: Clean dark-mode laboratory aesthetic; hardware discovery badges (`Garmin Epix 2 Pro`, `Garmin HRM-200 Chest Strap`, `Tier 1 CoM (High Confidence)`); 4 Health Pillar gauges + Overall `81 / 100` gauge; 16 KPI cards with dual absolute/normalized units and speed-contextualized status badges; and complete 3-Layer Virtual Running Coach cards.
- `03-tier2-timeseries-explorer.png`: Synchronized multi-metric time-series chart with shaded elevation profile backdrop, synchronized cursor readout (`X Cursor: 28.90 km`, `Pace`, `GAP`, `HR`, `Power`, `Cadence`, `GCT`, `k_leg`, `L/R Bal`, `Elev`), X-axis toggle, and Raw/Smoothed stream toggle.
- `04-tier3-stiffness-and-gait-charts.png`: Spring-Mass Quadrant scatter plot (`GCT vs Stiffness` with inverted GCT X-axis, `Early Run T1` green centroid, `Late Run T3` red centroid, and Fatigue Drift Vector) + 29-split stacked Stance Phase ($t_c$) vs Flight Phase ($t_f$) bar ribbon with overlaid Overstriding Risk ($\text{ORI}$) curve.
- `05-tier3-asymmetry-decoupling-fatigue.png`: Symmetrical $50.0\%/50.0\%$ L/R GCT Balance gauge + 29-split diverging bar chart; Post-warmup Rolling $\text{EF}_{\text{GAP}}$ chart with $H_1$ vs $H_2$ mean lines and linear drift regression; Speed-Stratified Biomechanical Profile across 15 pace buckets ($3\text{:}00\text{–}3\text{:}15$ to $7\text{:}00\text{–}7\text{:}15\text{ /km}$) vs theoretical $\text{SPM}_{\text{ref}}(v)$; and Hexagonal Fatigue Drift Radar (`T1 Fresh` vs `T3 Fatigued` polygons).
- `06-tier4-splits-heatmap-table.png`: 18-column per-kilometer biomechanical heatmap table (Splits 1 to 29) with speed-contextualized status cell tinting and toggle for `Auto 1 km Splits` vs `Recorded FIT Laps (29)`.
- `07-profile-manager-modal.png`: Runner & Hardware Profile Manager modal displaying saved profiles, anthropometric inputs (`91.0 kg`, `172 cm`, `80.0 cm` $L_0$), physiological thresholds (`40` / `180` / `165 bpm`, `275 s/km`), Sensor Placement Tier selector (`Tier 1 — Waist / Pelvic CoM (Gold Standard)`), and `Import from Loaded FIT` action.

#### 3. Coaching Insights & Explanations Check
- All three triggered 3-Layer Virtual Coach prescriptions (`[Monitor] Overstriding & Braking Mechanics Detected`, `[Monitor] Compliant / Collapsing Mid-Stance Leg Spring`, and `[Action Needed] Aerobic Decoupling & Cardiovascular Drift`) plus the confirmed Biomechanical Strength badge (`Economical Vertical Ratio 6.7% VR`) match the clinical guidelines in `docs/01-product/domain-guidelines.md` verbatim.
- **Required Corrections**: None (`0` blocking issues). Approved for immediate Client Demo!
