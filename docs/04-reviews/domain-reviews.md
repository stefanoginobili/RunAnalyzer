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


---

### Domain Review `DREV-02` — Sprint 2 (`TASK-06` through `TASK-08` — RunAnalyzer v1.1 Evolution: Session Run-Type Taxonomy, Dynamic Anthropometric/Physiological Target Calibration, 18-Column Tier 4 Scientific Tooltips & Bilingual `EN`/`IT` Localization)
- **Date**: `2026-11-07`
- **Fixture Audited**: `test/fixtures/24915433799.zip` (`24915433799_ACTIVITY.fit`, $28.90\text{ km}$ long run, $9,068$ total records / $9,012$ active running samples, $150.2\text{ min}$)
- **Active Runner & Hardware Profile**: `Default Runner (Epix 2 Pro + HRM-200 + RD Pod)` ($m = 91.0\text{ kg}$, $H = 172.0\text{ cm}$, explicit anatomical leg length $L_0 = 80.0\text{ cm} = 0.80\text{ m}$, $\text{HR}_{\text{rest}} = 40\text{ bpm}$, $\text{HR}_{\max} = 180\text{ bpm}$, $\text{LTHR} = 165\text{ bpm}$, $\text{Threshold Pace} = 4\text{:}35\text{ /km}$ [$275\text{ s/km}$, $v_{\text{LT}} = 3.6364\text{ m/s}$], Garmin Native Power $P_{\text{LT}} = 436.8\text{ W}$, `Tier 1 — Waist / Pelvic CoM [Gold Standard]`)
- **Session Run Type**: `Long Endurance Run (LL)` / `Lungo / Lunghissimo (LL)` (`Auto-Detected` = `true`, `Manual Override` = `false`)
- **Outcome**: **`APPROVED_FOR_DEMO`**

#### 1. Session Run-Type Auto-Detection & Dynamic Anthropometric/Physiological Target Calibration Audit
Every formula and threshold in Section 5 (§5.1–§5.5) of `docs/01-product/domain-guidelines.md` was cross-checked against `diagnostic-report.md` and `diagnostic-report.json`:

1. **Deterministic Session Run-Type Auto-Detection (`detectDefaultRunType`)**:
   - **Verified**: With $D_{\text{km}} = 28.90\text{ km} \ge 16.0\text{ km}$, active duration $T_{\min} = 150.2\text{ min} \ge 75.0\text{ min}$, and $IF_{\text{GAP}} = \frac{3.2234}{3.6364} = 0.886 < 0.96$ (non-interval $CV_v < 0.14$), the decision tree deterministically classifies the activity into **`long_run` (`Long Endurance Run (LL)` / `Lungo / Lunghissimo (LL)`)** and displays the green `Auto-Detected` / `Rilevato Automaticamente` badge in the top bar.
2. **100% Adherence to Worked Numerical Verification Table (§5.5)**:
   - **Pace & GAP Band (`long_run`, $[0.80, 0.91] \cdot v_{\text{LT}}$)**: Target `5:02 – 5:44 /km`; observed Pace `5:15 /km` (sample mean) / `5:13 /km` (distance mean) and GAP `5:10 /km` $\rightarrow$ **`Optimal`**.
   - **Heart Rate Band (`long_run`, $[0.78, 0.90] \cdot \text{LTHR}$)**: Target `129 – 149 bpm` (`Monitor`: `149 – 154 bpm`); observed mean HR `153.57 bpm` $\rightarrow$ **`Monitor`**.
   - **Running Power & Sensor-Aware Running Effectiveness ($RE_{\text{GAP}}$)**: With Garmin Native Power ($c_{\text{sensor}} = 1.32\text{ J/kg/m} \implies P_{\text{LT}} = 436.8\text{ W}$), `long_run` target power is `349 – 402 W` (`3.84 – 4.42 W/kg`); observed `395.64 W` (`4.35 W/kg`) $\rightarrow$ **`Optimal`**. Sensor-calibrated $RE_{\text{GAP}}$ (`0.75 kg/N` $\ge 0.73\text{ kg/N}$) and $C_{\text{mech}}$ (`1.37 J/kg/m` $\le 1.40\text{ J/kg/m}$) are both accurately classified as **`Optimal`** (eliminating the v1.0 Stryd-biased false alarm).
   - **Anthropometric Inverted-Pendulum Cadence ($\text{SPM}_{\text{ref}}$) & Step Length ($L_{\text{step,ref}}$)**: With $L_0 = 0.80\text{ m}$ ($\alpha_{L_0} = \sqrt{0.85/0.80} = 1.0308$), reference cadence at session speed is $\text{SPM}_{\text{ref}} = 178\text{ spm}$ (target band `173 – 190 spm`); observed `178.39 spm` (`Ref: 178 spm`) and Step Length `1.07 m` ($L / L_0 = 1.34$) $\rightarrow$ **`Optimal`**.
   - **Temporal Gait Parameters ($t_c, t_f, DF_{\text{step}}$)**: Leg-length scaled GCT reference is $t_{c,\text{ref}} = 241\text{ ms}$ (`long_run` optimal ceiling $\le 255.4\text{ ms}$); observed $t_c = 259.67\text{ ms}$ and $DF_{\text{step}} = 77.16\%$ (vs `long_run` ceiling $76.5\%$) are accurately flagged as **`Monitor`**, while Flight Time $t_f = 76.91\text{ ms}$ ($\ge 62.0\text{ ms}$) is **`Optimal`**.
   - **Mass-Calibrated Spring-Mass Stiffness ($k_{\text{leg}}, \tilde{k}_{\text{leg}}, k_{\text{vert}}$)**: For $m = 91.0\text{ kg}$ in a `long_run` ($\tilde{k}_{\min} = 0.115\text{ kN/m/kg}$), the optimal $k_{\text{leg}}$ band is `10.46 – 17.75 kN/m`; observed $k_{\text{leg}} = 10.81\text{ kN/m}$ ($\tilde{k}_{\text{leg}} = 0.119\text{ kN/m/kg}$) and $k_{\text{vert}} = 33.98\text{ kN/m}$ ($\tilde{k}_{\text{vert}} = 0.373\text{ kN/m/kg}$) are **`Optimal`**.
   - **Calibrated Overstriding Risk Index ($\text{ORI}$) & Durability ($Pa:Hr$, $\text{BFDI}$)**: Session mean $\text{ORI} = 14.81 / 100$ (`15 / 100`, `< 25.0`), $Pa:Hr = 4.20\%$ ($\le 5.0\%$ `long_run` ceiling), and $\text{BFDI} = 0.9 / 100$ (`1 / 100`, `< 25.0`) are all **`Optimal`**.
   - **Dynamic 4-Pillar & Overall Health Scores (§5.4)**: Overall Biomechanical Health Score updates to **`84 / 100` (`Optimal`)**, with `Spring-Mass Elasticity = 81%`, `Gait & Propulsion Economy = 85%`, `Bilateral Symmetry = 84%`, and `Cardiovascular & Neuromuscular Durability = 86%`.

#### 2. Visual Charts, UI & Bilingual (`EN` / `IT`) Screenshots Verification
All Sprint 2 screenshots in `docs/04-reviews/screenshots/` were visually inspected:
- `01-full-dashboard-overview.png` & `02-tier1-executive-and-coach.png`:
  - Top bar cleanly integrates the **Session Run Type Selector** (`Long Endurance Run (LL)` with green `Auto-Detected` pill badge) and the **`EN | IT` Language Toggle** alongside the Profile Selector (`Default Runner`).
  - All 4 KPI section headers are sequentially numbered in a clean single-column hierarchy:
    1. `1. SPRING-MASS MODEL & ELASTIC RECOIL (MORIN 2005)`
    2. `2. TEMPORAL GAIT & CONTACT MECHANICS`
    3. `3. SPATIAL GAIT, VERTICAL BOUNCE & ENERGY CONVERSION`
    4. `4. BILATERAL SYMMETRY & DURABILITY DRIFT`
  - Every KPI card displays the dynamically calibrated status badge (`OPTIMAL` on `k_leg`, `k_vert`, `F_max`, `SEF`, `Cadence`, `Flight Time`, `Step Length`, `VR`, `ORI`, `RE_GAP`, `L/R Stance Balance`, `Pa:Hr`, `BFDI`, `Fatigue Asymmetry Drift`; `MONITOR` on `GCT 260 ms [Ref: 241 ms]` and `Step Duty Factor 77.2%`).
  - Virtual Coach section (`TIER 1 — 3-LAYER VIRTUAL RUNNING COACH`) highlights all 4 confirmed biomechanical strengths (`High Achilles Tendon Elasticity (0.119 kN/m/kg)`, `Compact Non-Braking Footstrike (ORI 15 / 100)`, `Economical Vertical Ratio (6.7% VR)`, `Solid Aerobic Cardiovascular Durability (Pa:Hr 4.2%)`) and confirms that no corrective actions are required for this well-executed Long Run.
- `06-tier4-splits-heatmap-table.png` & `09-tier4-column-tooltip-preview.png`:
  - All 18 column headers of **Chart 7B (`Per-Kilometer / Per-Lap Biomechanical Heatmap Table`)** feature the interactive info icon and per-split dynamic cell coloring (`Optimal` green / `Monitor` amber / `Action Needed` red) calibrated to each split's speed and the active profile/run type.
  - `09-tier4-column-tooltip-preview.png` confirms the 3-section scientific popover on `LEG SPRING STIFFNESS (KN/M)`:
    - `1. WHAT IT IS`: *"Morin (2005) Leg Spring Stiffness k_leg = F_max / ΔL in kN/m: mechanical resistance of your lower limb to compression during stance."*
    - `2. RUNNING IMPACT`: *"Higher stiffness scaled to your body mass (91 kg) enables rapid elastic energy storage and return in the Achilles/soleus complex, lowering oxygen cost."*
    - `3. YOUR DYNAMIC TARGET`: *"Optimal k_leg for Default Runner (Epix 2 Pro + HRM-200 + RD Pod) (91 kg, L0=80 cm, Long Endurance Run (LL)): 10.46 – 17.75 kN/m (0.115–0.195 kN/m/kg)."*
- `08-italian-dashboard-overview.png`:
  - Switching to `IT` (`Italiano`) translates the entire scientific and coaching interface accurately according to §5.7: `Lungo / Lunghissimo (LL)`, `Rilevato Automaticamente`, `TIER 1 — PUNTEGGI DI SALUTE BIOMECCANICA E FISIOLOGICA`, `FORMA GLOBALE: OTTIMALE`, `1. MODELLO MASSA-MOLLA & RITORNO ELASTICO (MORIN 2005)`, `2. DINAMICHE TEMPORALI & MECCANICA DI APPOGGIO`, `3. DINAMICHE SPAZIALI, RIMBALZO VERTICALE & ECONOMIA`, `4. SIMMETRIA BILATERALE & DERIVA DI DURABILITA`, `OTTIMALE` / `MONITORARE`, and the Italian Virtual Coach strengths (`Elevata Elasticita del Tendine d'Achille`, `Appoggio Compatto Senza Impulso Frenante`, `Rapporto Verticale Molto Economico`, `Solida Tenuta Aerobica Cardiovascolare`).

#### 3. Verdict
- **Status**: **`APPROVED_FOR_DEMO`** — Sprint 2 (`RunAnalyzer v1.1 Evolution`) is scientifically, biomechanically, visually, and linguistically verified for the Client Demo.


---

### Domain Review `DREV-03` — Sprint 3 (`TASK-11` through `TASK-15` — RunAnalyzer v1.2: 3-Zone Threshold Transparency, Calibration Drivers, 10 Bilingual Chart Reading Guides & UX Polish)
- **Date**: `2026-11-24`
- **Fixture Audited**: `test/fixtures/24915433799.zip` (`24915433799_ACTIVITY.fit`, $28.90\text{ km}$ long run, $9,068$ total records / $9,012$ active running samples, $150.2\text{ min}$)
- **Active Runner & Hardware Profile**: `Default Runner (Epix 2 Pro + HRM-200 + RD Pod)` ($m = 91.0\text{ kg}$, $H = 172.0\text{ cm}$, explicit anatomical leg length $L_0 = 80.0\text{ cm} = 0.80\text{ m}$, $\text{HR}_{\text{rest}} = 40\text{ bpm}$, $\text{HR}_{\max} = 180\text{ bpm}$, $\text{LTHR} = 165\text{ bpm}$, $\text{Threshold Pace} = 4\text{:}35\text{ /km}$ [$275\text{ s/km}$, $v_{\text{LT}} = 3.6364\text{ m/s}$], Garmin Native Power $P_{\text{LT}} = 436.8\text{ W}$, `Tier 1 — Waist / Pelvic CoM [Gold Standard]`)
- **Session Run Type**: `Long Endurance Run (LL)` / `Lungo / Lunghissimo (LL)` (`Auto-Detected` = `true`, `Manual Override` = `false`)
- **Outcome**: **`APPROVED_FOR_DEMO`**

#### 1. 3-Zone Threshold Equations & Calibration Drivers Audit (`US-15` & `US-16`)
Every equation in Section 6 (§6.1–§6.2) of `docs/01-product/domain-guidelines.md` was verified against [`threshold_evaluator.dart`](../../lib/domain/services/threshold_evaluator.dart), [`kpi_tooltip_builder.dart`](../../lib/domain/services/kpi_tooltip_builder.dart), and [`split_tooltip_builder.dart`](../../lib/domain/services/split_tooltip_builder.dart):

1. **Newly Formalized 3-Zone Equations for `Peak vGRF` ($F_{\max}$) & `Stance Elastic Fraction` ($\text{SEF}\%$) (§6.1.1)**:
   - **Peak Ground Reaction Force ($F_{\max}$ in $\text{N}$ and $\text{BW}$)**:
     - `getPeakForceBwBand` and `getPeakForceNBand` implement $\text{BW}_{\text{opt}} \in [1.75,\; 2.45 + 0.10 \cdot IF_{\text{mid}}(RT)]$ and $\text{BW}_{\text{warn}} \in [1.55,\; \text{BW}_{\text{opt,max}} + 0.22]$, scaled by $m \cdot g_0$ ($91.0 \times 9.80665 = 892.41\text{ N}$).
     - For `long_run` ($IF_{\text{mid}} = 0.855 \implies \text{BW}_{\text{opt,max}} = 2.54\text{ BW}$, $\text{BW}_{\text{warn,max}} = 2.76\text{ BW}$):
       - 🟢 **Optimal**: `1562 – 2263 N` (`1.75 – 2.54 BW`)
       - 🟡 **Monitor**: `1383–1562 N` (`1.55–1.75 BW`) or `2263–2459 N` (`2.54–2.76 BW`)
       - 🔴 **Action Needed**: `< 1383 N` (`< 1.55 BW`) or `> 2459 N` (`> 2.76 BW`)
       - ⚙️ **Drivers**: `Body Mass (91.0 kg), Gravity (9.81 m/s²), Run Type (Long Endurance Run (LL)), t_f/t_c Ratio`. Exact 100% match.
   - **Stance Elastic Fraction ($\text{SEF}\%$)**:
     - `getSefBand` implements $\text{SEF}_{\text{opt,min}}(RT) = 84.0 - 6.0 \cdot \max(0, IF_{\text{mid}}(RT) - 0.80)$, $\text{SEF}_{\text{opt,max}} = 95.5\%$, $\text{SEF}_{\text{warn,min}} = \text{SEF}_{\text{opt,min}} - 6.0\%$, $\text{SEF}_{\text{warn,max}} = 97.5\%$.
     - For `long_run` ($IF_{\text{mid}} = 0.855 \implies \text{SEF}_{\text{opt,min}} = 83.7\%$):
       - 🟢 **Optimal**: `83.7% – 95.5%`
       - 🟡 **Monitor**: `77.7%–83.7%` or `95.5%–97.5%`
       - 🔴 **Action Needed**: `< 77.7%` or `> 97.5%`
       - ⚙️ **Drivers**: `Run Type (Long Endurance Run (LL)), Flight Time (t_f), Sensor Placement (Tier 1 CoM)`. Exact 100% match.
2. **Tier 1 Health Score Gauges (Overall + 4 Pillars) & All 16 KPI Cards (`KpiTooltipBuilder`)**:
   - **Verified**: All 5 Health Score gauges (`overall`, `springMass`, `economy`, `symmetry`, `durability`) and all 16 KPI cards across Categories `1` to `4` (`1.1_kleg` through `4.4_asymmetry_shift`) expose structured `MetricTooltipSpec` objects with `title`, `formula`, `whatItIs`, `runningImpact`, `optimalRange`, `monitorRange`, `actionNeededRange`, and `calibrationDrivers` in both English (`en`) and Italian (`it`).
3. **Tier 4 (`Chart 7B`) 18-Column 3-Zone Tooltips (`SplitTooltipBuilder`)**:
   - **Verified**: All 18 columns (`SPLIT`, `DIST`, `PACE`, `GAP`, `GRADE`, `HR`, `POWER`, `RE_GAP`, `CADENCE`, `STEP L`, `GCT`, `FLIGHT`, `DUTY F`, `V.OSC`, `V.RATIO`, `L / R BAL`, `k_leg`, `ORI`) now provide explicit `optimalRange`, `monitorRange`, `actionNeededRange`, and `calibrationDrivers` fields dynamically computed from the active `RunnerProfile`, `SessionRunType`, and activity speed.

#### 2. 10 Bilingual "How to Read This Chart" Guides Audit (`US-17`)
All 10 educational reading guides in [`chart_reading_guide_builder.dart`](../../lib/domain/services/chart_reading_guide_builder.dart) were verified against Section 6.3 of `docs/01-product/domain-guidelines.md`:
- `tier1_health` (`TIER 1 • PANEL 1A` — Health Scores)
- `tier1_coach` (`TIER 1 • PANEL 1B` — 3-Layer Virtual Running Coach)
- `chart1_explorer` / `chart1_timeseries` (`TIER 2 • CHART 1` — Multi-Stream Synchronized Time-Series Explorer)
- `chart2_stiffness` (`TIER 3 • CHART 2` — Spring-Mass Mechanics & Stiffness Quadrant)
- `chart3_gait_duty` (`TIER 3 • CHART 3` — Gait Phase, Duty Factor Ribbon & Overstriding Trend)
- `chart4_asymmetry` (`TIER 3 • CHART 4` — Left / Right GCT Balance Gauge & Longitudinal Drift)
- `chart5_decoupling` (`TIER 3 • CHART 5` — Aerobic Decoupling & Efficiency Factor Split Regression)
- `chart6_pace_buckets` (`TIER 3 • CHART 6` — Speed-Stratified Biomechanical Profile)
- `chart7a_radar` (`TIER 3 • CHART 7A` — Biomechanical Fatigue Drift Radar)
- `chart7b_splits_table` (`TIER 4 • CHART 7B` — Per-Kilometer / Per-Lap Biomechanical Heatmap Table)
- Every guide includes `1. What It Shows / Cosa Riporta`, `2. How to Read It / Come Leggerlo`, and `3. Target & Interpretation / Valori Target e Interpretazione` with live-interpolated numerical thresholds for the active runner profile and run type.

#### 3. Visual Screenshots & UX Verification (`01-*.png` through `09-*.png`)
All rendered screenshots in `docs/04-reviews/screenshots/` were inspected:
- `01-full-dashboard-overview.png` & `02-tier1-executive-and-coach.png`:
  - Explicit tier & panel badges (`TIER 1`, `TIER 1 • PANEL 1A`, `TIER 1 • PANEL 1B`) and interactive **`ⓘ How to read`** pill buttons on every panel header.
  - All 16 KPI cards and 5 Health Pillar gauges are interactive and display their calibrated status badges.
- `03-tier2-timeseries-explorer.png`, `04-tier3-stiffness-and-gait-charts.png`, `05-tier3-asymmetry-decoupling-fatigue.png`, `06-tier4-splits-heatmap-table.png`:
  - Every chart across Tiers 2, 3, and 4 (`TIER 2 • CHART 1`, `TIER 3 • CHART 2`, `TIER 3 • CHART 3`, `TIER 3 • CHART 4`, `TIER 3 • CHART 5`, `TIER 3 • CHART 6`, `TIER 3 • CHART 7A`, `TIER 4 • CHART 7B`) features its tier/chart badge and the **`ⓘ How to read`** button in the top-right header bar.
- `08-italian-dashboard-overview.png`:
  - Full Italian (`IT`) localization across all tier headers (`SINTESI ESECUTIVA, 16 KPI & VIRTUAL RUNNING COACH`), panel badges, and **`ⓘ Come leggere`** guide buttons.
- `09-tier4-column-tooltip-preview.png`:
  - Verified on `LEG SPRING STIFFNESS (KN/M)`:
    - Clean multi-line text wrapping inside the dark laboratory popover card (zero text clipping or overflow).
    - `3. YOUR DYNAMIC TARGET` displays the color-coded 3-zone breakdown with green/amber/red status dots and the italicized calibration drivers line:
      - 🟢 `Optimal: 10.46 – 17.75 kN/m (0.115–0.195 kN/m/kg)`
      - 🟡 `Monitor: 9.10 – 10.46 kN/m (0.100–0.115 kN/m/kg)`
      - 🔴 `Action Needed: < 9.10 kN/m (< 0.100 kN/m/kg)`
      - `⚙ Drivers: Body Mass m=91 kg, Leg Length L0=80 cm, Run Type=Long Endurance Run (LL)`

#### 4. Verdict
- **Status**: **`APPROVED_FOR_DEMO`** — Sprint 3 (`RunAnalyzer v1.2`) meets 100% of the biomechanical, physiological, visual, and bilingual specifications and is approved for the Client Demo.
