# Running & Biomechanics Domain Guidelines — RunAnalyzer

> **Authors**: `domain-expert` (Running & Biomechanics Consultant) & `analyst`  
> **Status**: `APPROVED_SPECIFICATION`  
> **Reference Setup**: Garmin Epix 2 Pro + Garmin HRM-200 Chest Strap + Garmin Running Dynamics Pod (extensible to any standard `.fit` running activity)

This document is the authoritative scientific, biomechanical, and physiological specification for **RunAnalyzer**. It defines raw `.fit` telemetry extraction, sensor/hardware profile tolerances, signal-cleaning algorithms, peer-reviewed mathematical models, speed- and grade-stratified thresholds, 3-layer virtual coaching prescriptions, and multi-variable visual chart specifications.

---

## 1. Raw `.fit` Telemetry, Hardware Profiles & Signal Hygiene

### 1.1 Standard `.fit` Messages & Fields Catalog

All `.fit` files follow the Garmin Flexible and Interoperable Data Transfer (FIT) protocol. Binary integer values in `.fit` messages must be transformed using the canonical linear formula before any domain calculation:

$$\text{Physical Value} = \frac{\text{Raw Integer}}{\text{Scale}} - \text{Offset}$$

*(Note: When using a Dart `.fit` parser that optionally applies scale/offset automatically, the ingestion layer MUST verify whether values are still in raw integer scale or already scaled by checking physical bounds—e.g., whether `enhanced_speed` is $\sim 3500$ [raw $\text{mm/s}$] or $\sim 3.5$ [$\text{m/s}$], or whether `stance_time` is $\sim 2450$ [raw $0.1\text{ ms}$] or $\sim 245.0$ [$\text{ms}$]).*

#### A. `record` Message (Global Message Number `20` — 1 Hz Time-Series Stream)

| FIT Field Name | Field # | Raw Type | Scale | Offset | Native Unit | Canonical Domain Unit & Conversion |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `timestamp` | 253 | `uint32` | 1 | 0 | s since UTC `1989-12-31T00:00:00Z` | `DateTime` UTC ($\text{FIT Epoch} + 631065600\text{ s} = \text{Unix Epoch}$) |
| `position_lat` | 0 | `sint32` | 1 | 0 | semicircles | Degrees: $\text{deg} = \text{semicircles} \times \frac{180}{2^{31}}$ |
| `position_long` | 1 | `sint32` | 1 | 0 | semicircles | Degrees: $\text{deg} = \text{semicircles} \times \frac{180}{2^{31}}$ |
| `distance` | 5 | `uint32` | 100 | 0 | m | Meters ($\text{m}$) and Kilometers ($\text{km} = \text{m} / 1000$) |
| `enhanced_speed` (fallback: `speed` #6) | 73 | `uint32` | 1000 | 0 | m/s | Velocity $v$ in $\text{m/s}$; Pace in $\text{sec/km} = \frac{1000}{v}$ |
| `enhanced_altitude` (fallback: `altitude` #2) | 78 | `uint32` | 5 | 500 | m | Elevation $z$ in $\text{m}$ |
| `grade` | 9 | `sint16` | 100 | 0 | % | Terrain slope $g$ in $\%$ (or fractional slope $i = g / 100$). Derived from barometric altitude + GPS distance if field #9 is absent. |
| `heart_rate` | 3 | `uint8` | 1 | 0 | bpm | Heart Rate ($\text{HR}$) in $\text{bpm}$ |
| `cadence` | 4 | `uint8` | 1 | 0 | rpm (strides/min) | Single-leg cadence ($\text{rpm}$) |
| `fractional_cadence` | 53 | `uint8` | 128 | 0 | rpm | Total Step Rate (SPM, both feet): $\text{SPM} = 2 \times \left(\text{cadence} + \frac{\text{fractional\_cadence}}{128}\right)$ |
| `power` | 7 | `uint16` | 1 | 0 | W | Mechanical/Running Power $P$ in Watts ($\text{W}$) |
| `accumulated_power` | 29 | `uint32` | 1 | 0 | J | Cumulative mechanical work in Joules ($\text{J}$) |
| `vertical_oscillation` | 39 | `uint16` | 10 | 0 | mm | Vertical Oscillation $\Delta y_{\text{meas}}$ in $\text{mm}$ (and $\text{cm} = \text{mm}/10$, $\text{m} = \text{mm}/1000$) |
| `stance_time_percent` | 40 | `uint16` | 100 | 0 | % | Native Stance Time Percent ($\%$) |
| `stance_time` | 41 | `uint16` | 10 | 0 | ms | Ground Contact Time $t_c$ ($\text{GCT}$) in $\text{ms}$ (and $\text{s} = \text{ms}/1000$) |
| `activity_type` | 42 | `enum` | — | — | enum | `1` = Running, `6` = Walking |
| `vertical_ratio` | 83 | `uint16` | 100 | 0 | % | Vertical Ratio $\text{VR}$ in $\%$ |
| `stance_time_balance` | 84 | `uint16` | 100 | 0 | % Left | Left Foot GCT Balance $B_L$ in $\%$ (e.g., `50.80` = $50.8\%$ Left / $49.2\%$ Right) |
| `step_length` | 85 | `uint16` | 10 | 0 | mm | Step Length $L_{\text{step}}$ in $\text{mm}$ (and $\text{m} = \text{mm}/1000$) |
| `temperature` | 13 | `sint8` | 1 | 0 | °C | Ambient/Watch sensor temperature in $^\circ\text{C}$ |

*(Developer Note: Also scan `developer_data_id` [#207] and `field_description` [#206] messages in case an external sensor such as Stryd, RunScribe, or Connect IQ fields writes `Form Power`, `Leg Spring Stiffness`, or `Air Power` into Developer Data fields).*

#### B. `session` (#18) & `lap` (#19) Summary Messages
Extract macro-aggregates for cross-checking and split tables:
- `start_time`, `total_elapsed_time` (scale 1000, s), `total_timer_time` (scale 1000, s), `total_distance` (scale 100, m)
- `total_ascent` (m), `total_descent` (m), `total_calories` (kcal)
- `avg_speed` / `enhanced_avg_speed`, `max_speed` / `enhanced_max_speed`
- `avg_heart_rate`, `max_heart_rate`, `avg_running_cadence`, `max_running_cadence`, `avg_power`, `max_power`, `normalized_power`
- `avg_vertical_oscillation`, `avg_stance_time`, `avg_stance_time_percent`, `avg_stance_time_balance`, `avg_vertical_ratio`, `avg_step_length`
- `total_training_effect` (scale 10, Aerobic TE $0.0\text{–}5.0$), `total_anaerobic_training_effect` (scale 10, Anaerobic TE $0.0\text{–}5.0$)
- `sport` (`1` = running), `sub_sport` (`0` = generic/road, `1` = treadmill, `3` = trail, `4` = track)

#### C. `device_info` (#23) — Sensor & Hardware Discovery
Used to build the **Hardware Setup Profile** automatically:
- `device_index`, `device_type` / `antplus_device_type` (`120` = Heart Rate Strap, `124` = Stride Speed & Distance / Footpod, Running Dynamics Pod / HRM Running Dynamics), `manufacturer`, `product` / `garmin_product`, `serial_number`, `software_version`, `battery_status`, `source_type` (`antplus`, `bluetooth_low_energy`, `local`).

#### D. `user_profile` (#3), `zones_target` (#7), `time_in_zone` (#216), and `hrv` (#78)
- From `user_profile` (#3):
  - `weight` (scale 10, $\text{kg}$) → Runner Body Mass $m$
  - `height` (scale 100, $\text{m}$) → Runner Stature $H$
  - `gender` (`0` = female, `1` = male), `age` (years), `resting_heart_rate` (bpm)
- From `zones_target` (#7) / `sport` / `time_in_zone` (#216):
  - `max_heart_rate` ($\text{HR}_{\text{max}}$), `threshold_heart_rate` ($\text{LTHR}$), `functional_threshold_power` ($\text{rFTPw}$), HR and Power zone boundaries.
- From `hrv` (#78):
  - `time` array (scale 1000, R-R intervals in seconds $\rightarrow \times 1000$ for $\text{ms}$) when recorded by chest straps like HRM-200 / HRM-Pro.

---

### 1.2 Sensor & Device Agnosticism + Hardware Setup Profile

While our initial reference setup is **Garmin Epix 2 Pro + HRM-200 + Running Dynamics Pod**, RunAnalyzer must be 100% device-agnostic across `.fit` files while accounting for sensor physics:

1. **Sensor Placement Biomechanics & Precision Tiers**:
   - **Tier 1 — Pelvic / Waist Pod (`Running Dynamics Pod` clipped to center-back waistband)**:
     - Located closest to the anatomical **Center of Mass (CoM)** at the L4–S1 lumbosacral junction.
     - **Highest fidelity for CoM Vertical Oscillation ($\Delta y$), Step Length, GCT ($t_c$), and Left/Right GCT Balance ($B_L$)**.
     - *Hardware Caveat*: Waistband slack or slightly off-center clipping can introduce a static baseline offset of $0.3\%\text{–}0.8\%$ in `stance_time_balance`. Therefore, our analysis evaluates **both** absolute L/R balance AND **intra-run L/R asymmetry drift ($\Delta B_L$ from early to late run)**, which is immune to static clip offset!
   - **Tier 2 — Thoracic Strap (`HRM-Pro`, `HRM-Run`, `HRM-Fit`)**:
     - Measures trunk/thorax kinematics. Note that `HRM-200` provides clinical-grade ECG Heart Rate and R-R intervals (`hrv`), while the paired `Running Dynamics Pod` provides the 6 running dynamics streams, and the `Epix 2 Pro` fuses them with barometric altimeter + multi-band GNSS + native running power.
   - **Tier 3 — Footpod (`Stryd`)**:
     - Measures lower-limb kinematics at the shoe lace; reports slightly lower vertical oscillation and independent leg spring stiffness (`LSS`).
   - **Tier 4 — Wrist-Only Wearable (Optical HR + Wrist Accelerometer)**:
     - Arm swing contaminates vertical oscillation and GCT; `stance_time_balance` is typically absent (`null`). Coaching confidence badges must automatically downgrade from `High Confidence (CoM Pod + ECG Strap)` to `Estimated (Wrist Sensor)` when no external pod/strap is detected in `device_info`.

2. **Graceful Degradation Matrix (Missing Streams)**:
   - **Missing `stance_time_balance`**: Hide L/R Asymmetry charts; keep all symmetric spring-mass and efficiency metrics active.
   - **Missing Running Dynamics (`stance_time`, `vertical_oscillation`, `step_length`)**: Compute Step Length dynamically from speed and cadence ($L_{\text{step}} = \frac{60 \cdot v}{\text{SPM}}$); keep GAP, Cardiac Drift, Pace/HR Efficiency, and Cadence-Stride coupling active; mark Spring-Mass Stiffness and Duty Factor as `"Requires Running Dynamics Sensor"`.
   - **Missing `power`**: Compute **Metabolic Power & Mechanical Cost proxies** via Minetti's Grade-Adjusted Energy Cost model ($C_r(i)$) so efficiency analysis remains available.
   - **Missing Anthropometrics (`weight` $m$, `height` $H$) in `.fit`**:
     - Extract automatically from `user_profile` message if present.
     - Allow user override in the RunAnalyzer UI Profile drawer (defaulting to $m = 70.0\text{ kg}$, $H = 1.75\text{ m}$ if absent from both `.fit` and UI, with a clear UI prompt banner).
     - Always expose **mass-normalized stiffness** ($\tilde{k}_{\text{vert}} = k_{\text{vert}} / m$ in $\text{kN/m/kg}$ or $\text{s}^{-2}$) alongside absolute $\text{kN/m}$, because mass-normalized stiffness is **100% independent of body weight $m$**!

---

### 1.3 Signal Hygiene & `.fit` Data Cleaning Rules

Raw 1 Hz `.fit` streams contain real-world artifacts that severely distort biomechanical regressions if left unfiltered. Every record $i$ at timestamp $t_i$ must pass through a non-destructive 4-stage pipeline (preserving raw values for raw time-series inspection while flagging validity masks for analytics):

1. **Stage 1 — Sentinel & Out-of-Bounds Masking (`isValidSample`)**:
   - Discard FIT invalid sentinel integers (`0xFF`, `0xFFFF`, `0xFFFFFFFF`).
   - Enforce physiological bounds per field:
     - Velocity $v \in [0.0, 12.0]\text{ m/s}$
     - Heart Rate $\text{HR} \in [35, 230]\text{ bpm}$
     - Total Cadence $\text{SPM} \in [110, 240]\text{ steps/min}$ (for running)
     - Ground Contact Time $t_c \in [120, 450]\text{ ms}$
     - GCT Balance $B_L \in [40.0\%, 60.0\%]$
     - Vertical Oscillation $\Delta y \in [30, 180]\text{ mm}$
     - Step Length $L_{\text{step}} \in [400, 2500]\text{ mm}$
     - Power $P \in [0, 1000]\text{ W}$
   - If a single sensor field drops out (`null` or out of bounds) for $\le 3$ consecutive seconds while running, linearly interpolate for visual continuity; if $> 3\text{ s}$, leave as a gap (`null`).

2. **Stage 2 — Active Running Gate (`isRunningActive`)**:
   - Traffic lights, water stops, and walking transitions skew averages (e.g., walking GCT $> 450\text{ ms}$ destroys mean GCT and stiffness).
   - A sample $i$ is marked `isRunningActive = true` **if and only if**:
     $$v_i \ge 1.80\text{ m/s } (\text{pace } \le 9\text{:}15\text{ /km}) \quad \land \quad \text{SPM}_i \ge 135\text{ spm} \quad \land \quad \text{activity\_type}_i \ne \text{walking}$$
   - **Pause / Stop Boundary Trimming**: Exclude the first $3\text{ s}$ immediately before and after any timer pause or stop ($v < 0.5\text{ m/s}$) from biomechanical regressions to eliminate deceleration braking spikes and accelerometer re-lock transients.

3. **Stage 3 — Terrain Grade Computation & Smoothing ($g_i$)**:
   - Barometric altitude (`enhanced_altitude`) has $\sim 0.1\text{–}0.2\text{ m}$ quantization noise over $1\text{ s}$ ($\sim 3\text{ m}$ horizontal distance), which causes wild $\pm 5\%$ spikes in instantaneous slope.
   - If native `grade` is missing or noisy, compute smoothed grade over a centered horizontal distance window $\Delta d \ge 30\text{ m}$ (or $11\text{-second}$ Savitzky-Golay / rolling mean filter on altitude and distance):
     $$i_{\text{smooth}}(t) = \frac{z(t + 5\text{s}) - z(t - 5\text{s})}{\max\big(d(t + 5\text{s}) - d(t - 5\text{s}),\; 15.0\text{ m}\big)}, \quad g(\%) = 100 \times i_{\text{smooth}}(t)$$
   - Clamp grade to $g \in [-30\%, +30\%]$ to prevent GPS/barometer glitches from exploding metabolic polynomial terms.

4. **Stage 4 — Dual Time-Series Representation**:
   - **Raw Active Stream**: Used for exact split integrals, histograms, and scatter plots.
   - **Rolling Smoothed Stream**: Apply a **15-second centered rolling mean** (or exponential moving average with $\tau = 10\text{ s}$) for visual line charts, and a **30-second rolling window** for derived ratio streams (Efficiency Factor, Running Effectiveness, Stiffness time-series).
   - **Warm-Up Trimming Gate (`isSteadyCardioValid`)**: Exclude the first **600 seconds (10 minutes)** of the run (or first $15\%$ of total duration if the run is $< 40\text{ min}$) from **Cardiac Drift / Aerobic Decoupling** calculations so initial heart rate kinetics ($\dot{V}\text{O}_2$ on-transient) and optical/strap lock-in spikes never bias cardiovascular drift.

---

## 2. Standard & Advanced Biomechanical / Physiological Derived Metrics

For every active running sample $i$ (`isRunningActive == true`), compute the following fundamental and derived biomechanical quantities.

### 2.1 Temporal Gait Parameters: Step Period ($T_{\text{step}}$), Flight Time ($t_f$), and Duty Factor ($DF$)

- **Inputs**: Total Cadence $\text{SPM}$ ($\text{steps/min}$), Ground Contact Time $t_c$ ($\text{ms}$).
- **Formulas**:
  1. **Step Period** ($T_{\text{step}}$, total time from one foot strike to the contralateral foot strike):
     $$T_{\text{step}}\text{ (ms)} = \frac{60000}{\text{SPM}}, \qquad T_{\text{step}}\text{ (s)} = \frac{60}{\text{SPM}}$$
  2. **Flight Time** ($t_f$, aerial phase duration between toe-off and contralateral foot strike):
     $$t_f\text{ (ms)} = \max\left(0,\; T_{\text{step}}\text{ (ms)} - t_c\text{ (ms)}\right)$$
  3. **Aerial-to-Contact Ratio**:
     $$\text{ACR} = \frac{t_f}{t_c}$$
  4. **Duty Factor ($DF$)**:
     $$DF = \frac{t_c}{2 \cdot T_{\text{step}}} = \frac{t_c}{t_c + t_f} \times 0.5 \quad \text{(Full-stride single-limb duty factor)}$$
     $$\text{Step Duty Factor } DF_{\text{step}} (\%) = \frac{t_c}{T_{\text{step}}} \times 100 = \frac{t_c}{t_c + t_f} \times 100$$
     *(Convention Note: In running biomechanics literature, both the step contact fraction $DF_{\text{step}} = \frac{t_c}{t_c + t_f}$ [typically $55\%\text{–}85\%$ of a single step period, where $< 100\%$ indicates an aerial phase $t_f > 0$] and the full stride cycle duty factor $DF_{\text{stride}} = \frac{t_c}{2(t_c + t_f)}$ [typically $0.27\text{–}0.42$, where $< 0.50$ indicates running with an aerial phase] are used. RunAnalyzer reports **Step Contact Fraction** $\frac{t_c}{t_c + t_f} (\%)$ alongside **Stride Duty Factor** $DF = \frac{t_c}{2(t_c + t_f)}$ so both clinical conventions are transparent).*
- **Citation**: Alexander (1992); Biewener (2003); Lussiana et al. (2019), *Sports Medicine* ("Aerial vs. Terrestrial Running Patterns").

---

### 2.2 Spring-Mass Model: Vertical Stiffness ($k_{\text{vert}}$) & Leg Spring Stiffness ($k_{\text{leg}}$)

During stance, the human leg acts as a linear mechanical spring absorbing and returning elastic energy in the Achilles tendon, plantar fascia, and quadriceps/patellar tendon complex. We implement the gold-standard **Morin et al. (2005) Sine-Wave Spring-Mass Model**:

- **Inputs**:
  - Runner body mass $m$ ($\text{kg}$, from active Runner Profile or `.fit` `user_profile.weight`; reference user profile: $m = 91.0\text{ kg}$)
  - Runner stature $H$ ($\text{m}$, from active Runner Profile or `.fit` `user_profile.height`; reference user profile: $H = 1.72\text{ m}$)
  - Standing anatomical leg length $L_0$ ($\text{m}$, greater trochanter to ground):
    - Uses the explicit **Leg Length ($L_0$)** configured in the active Runner Profile when provided (reference user profile: $L_0 = 0.80\text{ m}$ / $80\text{ cm}$).
    - Falls back to **Winter (2009) Anthropometric Model** ($L_0 = 0.530 \times H$) only when explicit leg length is not specified in the profile.
  - Reference Runner Physiological Parameters (Default User Profile):
    - Body Mass $m = 91.0\text{ kg}$, Height $H = 172\text{ cm}$ ($1.72\text{ m}$), Leg Length $L_0 = 80\text{ cm}$ ($0.80\text{ m}$)
    - Resting HR $\text{HR}_{\text{rest}} = 40\text{ bpm}$, Max HR $\text{HR}_{\text{max}} = 180\text{ bpm}$, Threshold HR $\text{LTHR} = 165\text{ bpm}$, Threshold Pace $= 4\text{:}35\text{ /km}$ ($275\text{ s/km}$, $v_{\text{LT}} \approx 3.636\text{ m/s}$).
  - *Multi-Profile Support*: All anthropometric and physiological formulas must dynamically read from the currently selected **Runner Profile** (allowing multiple distinct runner profiles to be created, selected, and compared).
  - Ground contact time $t_c$ in seconds ($t_c = \text{stance\_time} / 1000$)
  - Flight time $t_f$ in seconds ($t_f = T_{\text{step}} - t_c$)
  - Forward running speed $v$ in $\text{m/s}$ (`enhanced_speed`)
  - Gravitational acceleration $g_0 = 9.80665\text{ m/s}^2$
- **Step-by-Step Mathematical Derivation (Morin et al., 2005)**:
  1. **Peak Vertical Ground Reaction Force ($F_{\max}$ in $\text{N}$ and $\text{BW}$)**:
     $$F_{\max} = m \cdot g_0 \cdot \frac{\pi}{2} \cdot \left(\frac{t_f}{t_c} + 1\right)$$
     $$\text{Peak vGRF in Body Weights (BW)} = \frac{F_{\max}}{m \cdot g_0} = \frac{\pi}{2} \cdot \left(\frac{t_f}{t_c} + 1\right)$$
  2. **Stance-Phase Center-of-Mass Vertical Displacement ($\Delta y_{\text{stance}}$ in $\text{m}$)**:
     $$\Delta y_{\text{stance}} = \frac{F_{\max} \cdot t_c^2}{m \cdot \pi^2} - \frac{g_0 \cdot t_c^2}{8}$$
  3. **Vertical Stiffness ($k_{\text{vert}}$ in $\text{kN/m}$) & Mass-Normalized Vertical Stiffness ($\tilde{k}_{\text{vert}}$ in $\text{kN/m/kg}$)**:
     $$k_{\text{vert}}\text{ (kN/m)} = \frac{F_{\max}}{1000 \cdot \Delta y_{\text{stance}}}, \qquad \tilde{k}_{\text{vert}}\text{ (kN/m/kg)} = \frac{k_{\text{vert}}}{m}$$
  4. **Leg Compression ($\Delta L$ in $\text{m}$)**:
     *(Guard: ensure the radicand $L_0^2 - \left(\frac{v \cdot t_c}{2}\right)^2 > 0$; if $\frac{v \cdot t_c}{2} \ge 0.95 L_0$, clamp $\frac{v \cdot t_c}{2}$ to $0.95 L_0$)*:
     $$\Delta L = L_0 - \sqrt{L_0^2 - \left(\frac{v \cdot t_c}{2}\right)^2} + \Delta y_{\text{stance}}$$
  5. **Leg Spring Stiffness ($k_{\text{leg}}$ in $\text{kN/m}$) & Mass-Normalized Leg Stiffness ($\tilde{k}_{\text{leg}}$ in $\text{kN/m/kg}$)**:
     $$k_{\text{leg}}\text{ (kN/m)} = \frac{F_{\max}}{1000 \cdot \Delta L}, \qquad \tilde{k}_{\text{leg}}\text{ (kN/m/kg)} = \frac{k_{\text{leg}}}{m}$$
  6. **Sensor Cross-Validation — Sensor-Derived Total Vertical Stiffness ($k_{\text{vert,sensor}}$)**:
     Because the Garmin Running Dynamics Pod directly measures peak-to-trough CoM vertical oscillation ($\Delta y_{\text{meas}} = \text{vertical\_oscillation} / 1000$ in $\text{m}$, which equals $\Delta y_{\text{stance}} + \Delta y_{\text{flight}}$ where $\Delta y_{\text{flight}} = \frac{g_0 t_f^2}{8}$), we also compute:
     $$\Delta y_{\text{stance,sensor}} = \max\left(0.015,\; \Delta y_{\text{meas}} - \frac{g_0 \cdot t_f^2}{8}\right)$$
     $$k_{\text{vert,sensor}}\text{ (kN/m)} = \frac{F_{\max}}{1000 \cdot \Delta y_{\text{stance,sensor}}}$$
     *(Cross-checking $\Delta y_{\text{meas}}$ against theoretical $\Delta y_{\text{model}} = \Delta y_{\text{stance}} + \frac{g_0 t_f^2}{8}$ quantifies how closely the runner behaves like an ideal harmonic spring!)*
- **Citation**: Morin, J.-B., Dalleau, G., Kyröläinen, H., Jeannin, T., & Belli, A. (2005). *A simple method for measuring stiffness during running*. Journal of Applied Biomechanics, 21(2), 167–180.

---

### 2.3 Ground Contact Time (GCT) Balance & Asymmetry Metrics

- **Inputs**: `stance_time_balance` ($B_L$ in $\%$ Left), `stance_time` ($t_c$ in $\text{ms}$).
- **Formulas**:
  1. **Left & Right GCT Percentage**:
     $$B_L (\%) = \text{stance\_time\_balance}, \qquad B_R (\%) = 100.0 - B_L$$
  2. **Estimated Left & Right Foot Contact Times ($t_{c,L}, t_{c,R}$ in $\text{ms}$)**:
     Since $B_L = \frac{t_{c,L}}{t_{c,L} + t_{c,R}} \times 100$ and mean $t_c = \frac{t_{c,L} + t_{c,R}}{2}$:
     $$t_{c,L}\text{ (ms)} = 2 \cdot t_c \cdot \left(\frac{B_L}{100}\right), \qquad t_{c,R}\text{ (ms)} = 2 \cdot t_c \cdot \left(\frac{B_R}{100}\right)$$
  3. **Absolute Contact Time Asymmetry ($\Delta t_{c,LR}$ in $\text{ms}$)**:
     $$\Delta t_{c,LR}\text{ (ms)} = |t_{c,L} - t_{c,R}| = 2 \cdot t_c \cdot \frac{|B_L - 50.0|}{100}$$
  4. **Signed Asymmetry Index ($AI_{\text{GCT}}$ in $\%$)**:
     $$AI_{\text{GCT}} (\%) = 2 \cdot (B_L - 50.0) \quad \text{(Positive = Left foot lingers longer; Negative = Right foot lingers longer)}$$
  5. **Fatigue-Induced Asymmetry Shift ($\Delta B_{L,\text{fatigue}}$)**:
     $$\Delta B_{L,\text{fatigue}} = |B_{L,\text{final third}} - 50.0| - |B_{L,\text{first third}} - 50.0|$$
     *(A positive value $> +0.4\%$ indicates unilateral neuromuscular fatigue where asymmetry worsens as the run progresses).*

---

### 2.4 Vertical Ratio ($\text{VR}$) & Stature-Normalized Stride Length ($\tilde{L}_{\text{step}}$)

- **Vertical Ratio ($\text{VR}$ in $\%$)**:
  $$\text{VR} (\%) = \frac{\Delta y_{\text{meas}}\text{ (mm)}}{L_{\text{step}}\text{ (mm)}} \times 100$$
  *(Uses native `vertical_ratio` #83 if present, otherwise computed via the formula above).*
- **Stature-Normalized Step Length ($\tilde{L}_{\text{step}}$)**:
  $$\tilde{L}_{\text{step}} = \frac{L_{\text{step}}\text{ (m)}}{H\text{ (m)}}, \qquad \text{Leg-Normalized Step Length} = \frac{L_{\text{step}}\text{ (m)}}{L_0\text{ (m)}}$$
  *(Normalizing step length by runner height $H$ removes tall-vs-short stature bias).*

---

### 2.5 Cardiac Drift & Aerobic Decoupling ($Pa:Hr$ and $Pw:Hr$)

Aerobic decoupling quantifies how much cardiovascular cost rises relative to mechanical output over the course of a steady-state run due to thermoregulatory sweat loss (stroke volume reduction), slow-component $\dot{V}\text{O}_2$ drift, and slow-twitch muscle fiber fatigue.

- **Inputs**: Active running samples after the warm-up gate ($t \ge 600\text{ s}$, or $t \ge 0.15 \cdot T_{\text{total}}$ if total run duration $< 40\text{ min}$).
- **Formulas**:
  1. **Grade-Adjusted Efficiency Factor ($\text{EF}_{\text{GAP}}$ in $\text{m/min/bpm}$)**:
     $$\text{EF}_{\text{GAP}}(t) = \frac{v_{\text{GAP}}(t)\text{ (m/s)} \times 60}{\text{HR}(t)\text{ (bpm)}}$$
     *(Represents how many grade-adjusted meters the runner covers per single heartbeat! E.g., $v_{\text{GAP}} = 3.33\text{ m/s}$ [$5\text{:}00\text{/km}$] at $150\text{ bpm} \implies \text{EF}_{\text{GAP}} = 1.33\text{ m/beat}$).*
  2. **Power-to-Heart-Rate Efficiency Factor ($\text{EF}_{\text{Power}}$ in $\text{W/bpm}$)**:
     $$\text{EF}_{\text{Power}}(t) = \frac{P(t)\text{ (W)}}{\text{HR}(t)\text{ (bpm)}}$$
  3. **Aerobic Decoupling Percentage ($Pa:Hr$ and $Pw:Hr$ in $\%$)**:
     Partition the post-warmup active run into two equal time halves: **Half 1 ($H_1$)** and **Half 2 ($H_2$)**:
     $$\text{Decoupling}_{Pa:Hr} (\%) = \frac{\overline{\text{EF}}_{\text{GAP}, H_1} - \overline{\text{EF}}_{\text{GAP}, H_2}}{\overline{\text{EF}}_{\text{GAP}, H_1}} \times 100$$
     $$\text{Decoupling}_{Pw:Hr} (\%) = \frac{\overline{\text{EF}}_{\text{Power}, H_1} - \overline{\text{EF}}_{\text{Power}, H_2}}{\overline{\text{EF}}_{\text{Power}, H_1}} \times 100$$
     *(Interpretation: Positive $\%$ means efficiency dropped / HR drifted upward for the same pace/power in the second half; $< 3.5\%$ indicates strong aerobic durability; $> 5.0\%$ signals significant cardiovascular decoupling).*
- **Citation**: Friel, J. (2009), *Total Heart Rate Training*; Coyle & González-Alonso (2001), *Cardiovascular drift during prolonged exercise*, Exerc Sport Sci Rev.

---

## 3. Cutting-Edge / "Unheard-Of" Biomechanical & Efficiency Metrics

These metrics go far beyond standard consumer fitness apps, extracting deep laboratory-grade insights from standard `.fit` streams.

### 3.1 Grade-Adjusted Pace (GAP) & Metabolic Cost of Transport — Minetti Model (2002)

Running uphill or downhill radically alters metabolic energy expenditure. Using **Minetti et al. (2002)**, the metabolic energy cost of running $C_r(i)$ (in $\text{J}\cdot\text{kg}^{-1}\cdot\text{m}^{-1}$) as a function of fractional terrain slope $i = \text{grade}(\%) / 100$ (clamped to $i \in [-0.30, +0.30]$) is:

$$C_r(i) = 155.4\,i^5 - 30.4\,i^4 - 43.3\,i^3 + 46.3\,i^2 + 19.5\,i + 3.6$$

where $C_r(0) = 3.6\text{ J}\cdot\text{kg}^{-1}\cdot\text{m}^{-1}$ is the metabolic cost of level running.

- **Grade Cost Factor ($\text{GCF}$)**:
  $$\text{GCF}(i) = \frac{C_r(i)}{C_r(0)} = \frac{C_r(i)}{3.6}$$
- **Grade-Adjusted Velocity ($v_{\text{GAP}}$ in $\text{m/s}$) & Grade-Adjusted Pace ($\text{GAP}$ in $\text{sec/km}$)**:
  $$v_{\text{GAP}}(t) = v(t) \times \text{GCF}\big(i(t)\big), \qquad \text{GAP (sec/km)} = \frac{1000}{v_{\text{GAP}}(t)}$$
- **Normalized Graded Speed ($v_{\text{NGP}}$)**:
  Using a 30-second rolling average of $v_{\text{GAP}}$ raised to the 4th power (analogous to Coggan's Normalized Power to weight high-intensity surges):
  $$v_{\text{NGP}} = \left( \frac{1}{N} \sum_{k=1}^{N} \left(\overline{v}_{\text{GAP},30\text{s}}(t_k)\right)^4 \right)^{1/4}$$
- **Citation**: Minetti, A. E., Moia, C., Roi, G. S., Susta, D., & Ferretti, G. (2002). *Energy cost of walking and running at extreme uphill and downhill slopes*. Journal of Applied Physiology, 93(3), 1039–1046.

---

### 3.2 Running Effectiveness ($RE$) & Specific Mechanical Cost of Transport ($C_{\text{mech}}$)

When Running Power ($P$ in Watts) is present in the `.fit` file, we can measure how effectively the runner converts mechanical power into forward velocity:

1. **Running Effectiveness ($RE$ in $\text{kg/N}$ or $\text{m/s per W/kg}$)**:
   $$RE(t) = \frac{v(t)\text{ (m/s)}}{P(t)\text{ (W)} / m\text{ (kg)}} = \frac{m \cdot v(t)}{P(t)}$$
   - **Grade-Adjusted Running Effectiveness ($RE_{\text{GAP}}$)** (neutralizing hills so flat and hilly segments can be compared fairly):
     $$RE_{\text{GAP}}(t) = \frac{m \cdot v_{\text{GAP}}(t)}{P(t)}$$
   - *Physical Meaning*: $RE$ is the inverse of the specific mechanical cost of transport. Elite runners achieve $RE \approx 0.98\text{–}1.06\text{ kg/N}$; recreational runners typically sit between $0.82\text{–}0.96\text{ kg/N}$.
2. **Specific Mechanical Cost of Transport ($C_{\text{mech}}$ in $\text{J}\cdot\text{kg}^{-1}\cdot\text{m}^{-1}$)**:
   $$C_{\text{mech}}(t) = \frac{1}{RE(t)} = \frac{P(t)}{m \cdot v(t)}$$
   - *Physical Meaning*: Exact Joules of mechanical work expended per kilogram of body weight to move $1\text{ meter}$ forward!
- **Citation**: Barnes, K. R., & Kilding, A. E. (2019), *Running economy: measurement, norms, and determining factors*, Sports Medicine - Open.

---

### 3.3 Elastic Recoil & Propulsion Efficiency Index ($\text{ERPI}$)

How much of the runner's vertical spring oscillation is driven by passive elastic tendon recoil during stance versus wasted aerial parabolic lobbing, and how well does it translate into forward movement?

1. **Stance Elastic Fraction ($\text{SEF}$ in $\%$)**:
   During flight, gravity alone dictates vertical displacement: $\Delta y_{\text{flight}} = \frac{g_0 \cdot t_f^2}{8}$. The remainder of total vertical oscillation $\Delta y_{\text{meas}}$ happens during stance via leg spring compression:
   $$\text{SEF} (\%) = \frac{\Delta y_{\text{meas}} - \Delta y_{\text{flight}}}{\Delta y_{\text{meas}}} \times 100$$
2. **Horizontal-to-Vertical Velocity Ratio (Propulsion Efficiency Ratio $\text{PER}$)**:
   Average vertical speed over a step is $v_{\text{vert}} = \frac{2 \cdot \Delta y_{\text{meas}}}{T_{\text{step}}}$. The ratio of forward speed to vertical oscillation speed is:
   $$\text{PER} = \frac{v}{v_{\text{vert}}} = \frac{v \cdot T_{\text{step}}}{2 \cdot \Delta y_{\text{meas}}} = \frac{L_{\text{step}}}{2 \cdot \Delta y_{\text{meas}}} = \frac{50}{\text{VR}(\%)}$$
3. **Dimensionless Stiffness / Froude Efficiency ($\tilde{K}_{\text{leg}}$)**:
   $$\tilde{K}_{\text{leg}} = \frac{k_{\text{leg}} \cdot L_0}{m \cdot g_0}$$
   *(Dimensionless leg stiffness normalized to body weight and leg length; typical human running range is $25\text{–}45$. Higher values at a given speed indicate superior elastic energy return from the Achilles tendon).*

---

### 3.4 Cadence-to-Stride Optimal Coupling & Overstriding Risk Index ($\text{ORI}$)

Runners can increase speed either by increasing step frequency ($\text{SPM}$) or step length ($L_{\text{step}}$). **Overstriding** occurs when a runner reaches forward with their foot landing far ahead of their Center of Mass ($x_{\text{brake}} \approx \frac{v \cdot t_c}{2}$), combining a disproportionately long step relative to leg length with a depressed cadence and prolonged ground contact braking phase.

- **Dynamic Speed-Adjusted Reference Cadence ($\text{SPM}_{\text{ref}}(v)$)**:
  Empirically, optimal self-selected cadence increases with speed $v$ ($\text{m/s}$):
  $$\text{SPM}_{\text{ref}}(v) = 152.0 + 6.5 \times v$$
  *(e.g., at $v = 2.78\text{ m/s}$ [$6\text{:}00\text{/km}$] $\rightarrow 170.1\text{ spm}$; at $v = 3.33\text{ m/s}$ [$5\text{:}00\text{/km}$] $\rightarrow 173.6\text{ spm}$; at $v = 4.17\text{ m/s}$ [$4\text{:}00\text{/km}$] $\rightarrow 179.1\text{ spm}$).*
- **CoM-to-Foot Stance Excursion Ratio ($R_{\text{stance}}$)**:
  The horizontal distance the Center of Mass travels while the foot is on the ground normalized to leg length $L_0$:
  $$R_{\text{stance}} = \frac{v \cdot t_c}{L_0}$$
- **Overstriding Risk Index ($\text{ORI}$, scaled $0\text{–}100$)**:
  Combine three biomechanical signatures of overstriding:
  1. **Cadence Deficit**: $Z_{\text{cad}} = \max\left(0,\; \frac{\text{SPM}_{\text{ref}}(v) - \text{SPM}}{15.0}\right)$
  2. **Excess Relative Step Length**: $Z_{\text{step}} = \max\left(0,\; \frac{(L_{\text{step}} / L_0) - (0.55 + 0.22 \cdot v)}{0.30}\right)$
  3. **Excess Stance Duty Factor**: $Z_{\text{df}} = \max\left(0,\; \frac{DF_{\text{step}}(\%) - (82.0 - 4.0 \cdot v)}{10.0}\right)$
  $$\text{ORI} = \min\left(100,\; 100 \times \left(0.45 \cdot Z_{\text{cad}} + 0.35 \cdot Z_{\text{step}} + 0.20 \cdot Z_{\text{df}}\right)\right)$$
  - **Zones**: $\text{ORI} < 25$ = **Low Risk (Compact Stride)**; $25\text{–}50$ = **Moderate Risk (Mild Reach)**; $> 50$ = **High Overstriding Braking Risk**.

---

### 3.5 Biomechanical Fatigue Drift Index ($\text{BFDI}$ — Early vs. Late Run Form Decay)

Raw early-vs-late comparison can be fooled if the runner runs faster or climbs a hill at the end of a workout. Therefore, **Biomechanical Fatigue Drift** compares the **First Third ($T_1$: $10\%\text{–}35\%$ of run distance)** against the **Final Third ($T_3$: $70\%\text{–}95\%$ of run distance)** filtered to **Iso-Pace / Quasi-Flat Samples** ($|g| \le 2.5\%$ and speed within $\pm 10\%$ of the runner's median active speed; if fewer than 30 samples match, normalize GCT and stiffness by speed first).

- **Component Drift Metrics ($T_1 \rightarrow T_3$)**:
  1. **Leg Stiffness Decay ($\Delta k_{\text{leg}}\%$)**:
     $$\Delta k_{\text{leg}} (\%) = \frac{\overline{k}_{\text{leg}, T_3} - \overline{k}_{\text{leg}, T_1}}{\overline{k}_{\text{leg}, T_1}} \times 100 \quad (\text{Fatigue signature: negative } \% \text{ drop})$$
  2. **Ground Contact Time Inflation ($\Delta t_c\%$)**:
     $$\Delta t_c (\%) = \frac{\overline{t}_{c, T_3} - \overline{t}_{c, T_1}}{\overline{t}_{c, T_1}} \times 100 \quad (\text{Fatigue signature: positive } \% \text{ increase})$$
  3. **Vertical Ratio Drift ($\Delta \text{VR}\%$)**:
     $$\Delta \text{VR} (\%) = \frac{\overline{\text{VR}}_{T_3} - \overline{\text{VR}}_{T_1}}{\overline{\text{VR}}_{T_1}} \times 100 \quad (\text{Fatigue signature: positive } \% \text{ increase})$$
  4. **Asymmetry Drift ($\Delta |AI_{\text{GCT}}|$)**:
     $$\Delta |AI_{\text{GCT}}| = |B_{L, T_3} - 50.0| - |B_{L, T_1} - 50.0| \quad (\text{Fatigue signature: positive } \% \text{ shift})$$
- **Composite Biomechanical Fatigue Drift Index ($\text{BFDI}$, $0\text{–}100$ score)**:
  $$\text{BFDI} = \min\Big(100,\; 5.0 \cdot \max(0, -\Delta k_{\text{leg}}\%) + 5.0 \cdot \max(0, \Delta t_c\%) + 3.0 \cdot \max(0, \Delta \text{VR}\%) + 15.0 \cdot \max(0, \Delta |AI_{\text{GCT}}|)\Big)$$
  - **Zones**: $\text{BFDI} < 20$ = **High Neuromuscular Durability (Resilient Form)**; $20\text{–}45$ = **Moderate Fatigue Drift**; $> 45$ = **Significant Late-Run Form Breakdown**.

---

## 4. Reference Thresholds, Virtual Coach Prescriptions & Visual Chart Specifications

### 4.1 Speed-Adjusted Reference Thresholds (`Optimal` / `Monitor` / `Action Needed`)

Because cadence, GCT, step length, vertical ratio, and stiffness change with running speed $v$ ($\text{m/s}$), RunAnalyzer evaluates every metric against speed-contextualized reference bands:

| Metric | Unit | Speed Context | Optimal Zone (Green) | Monitor Zone (Amber) | Action Needed Zone (Red) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Cadence ($\text{SPM}$)** | $\text{spm}$ | Dynamic vs $\text{SPM}_{\text{ref}}(v) = 152 + 6.5v$ | $\ge \text{SPM}_{\text{ref}}(v) - 4$ | $\text{SPM}_{\text{ref}}(v) - 10$ to $-4$ | $< \text{SPM}_{\text{ref}}(v) - 10$ |
| **Ground Contact Time ($t_c$)** | $\text{ms}$ | Speed-expected $t_{c,\text{ref}}(v) = 325 - 24v$ | $\le t_{c,\text{ref}}(v) + 10\text{ ms}$ | $+10\text{ to }+28\text{ ms}$ above ref | $> t_{c,\text{ref}}(v) + 28\text{ ms}$ |
| **Step Duty Factor ($DF_{\text{step}}$)** | $\%$ | Across endurance speeds ($2.5\text{–}4.5\text{ m/s}$) | $62\%\text{ – }74\%$ | $74\%\text{ – }80\%$ (or $< 58\%$) | $> 80\%$ (shuffling / collapsing) |
| **Flight Time ($t_f$)** | $\text{ms}$ | At endurance speeds ($v \ge 2.8\text{ m/s}$) | $75\text{ – }140\text{ ms}$ | $45\text{ – }75\text{ ms}$ | $< 45\text{ ms}$ (minimal flight) |
| **Vertical Oscillation ($\Delta y$)** | $\text{cm}$ | Across endurance speeds | $6.2\text{ – }9.2\text{ cm}$ | $9.2\text{ – }10.8\text{ cm}$ | $> 10.8\text{ cm}$ (excessive bounce) |
| **Vertical Ratio ($\text{VR}$)** | $\%$ | Speed-normalized oscillation cost | $< 8.2\%$ | $8.2\%\text{ – }9.8\%$ | $> 9.8\%$ |
| **Normalized Leg Stiffness ($\tilde{k}_{\text{leg}}$)** | $\text{kN/m/kg}$ | Speed $2.8\text{–}4.2\text{ m/s}$ | $0.14\text{ – }0.22\text{ kN/m/kg}$ ($\sim 10\text{–}15\text{ kN/m}$ at $70\text{ kg}$) | $0.11\text{ – }0.14\text{ kN/m/kg}$ | $< 0.11\text{ kN/m/kg}$ (compliant/collapsing) |
| **Normalized Vertical Stiffness ($\tilde{k}_{\text{vert}}$)** | $\text{kN/m/kg}$ | Speed $2.8\text{–}4.2\text{ m/s}$ | $0.32\text{ – }0.50\text{ kN/m/kg}$ ($\sim 22\text{–}35\text{ kN/m}$ at $70\text{ kg}$) | $0.25\text{ – }0.32\text{ kN/m/kg}$ | $< 0.25\text{ kN/m/kg}$ |
| **L/R GCT Balance ($B_L$)** | $\%$ | All running speeds | $49.2\%\text{ – }50.8\%$ ($\Delta t_c < 4\text{ ms}$) | $48.2\%\text{–}49.2\%$ or $50.8\%\text{–}51.8\%$ | $< 48.2\%$ or $> 51.8\%$ ($\Delta t_c > 9\text{ ms}$) |
| **Asymmetry Fatigue Shift ($\Delta |AI_{\text{GCT}}|$)** | $\%$ | $T_1 \rightarrow T_3$ shift | $\le 0.4\%$ | $0.4\%\text{ – }0.9\%$ | $> 0.9\%$ |
| **Aerobic Decoupling ($Pa:Hr$ / $Pw:Hr$)** | $\%$ | Post-warmup $H_1$ vs $H_2$ | $< 3.5\%$ | $3.5\%\text{ – }5.5\%$ | $> 5.5\%$ |
| **Running Effectiveness ($RE_{\text{GAP}}$)** | $\text{kg/N}$ | Grade-adjusted | $\ge 0.96\text{ kg/N}$ | $0.88\text{ – }0.96\text{ kg/N}$ | $< 0.88\text{ kg/N}$ |
| **Overstriding Risk Index ($\text{ORI}$)** | $0\text{–}100$ | Speed & leg-length normalized | $< 25$ | $25\text{ – }50$ | $> 50$ |
| **Biomechanical Fatigue Drift ($\text{BFDI}$)** | $0\text{–}100$ | Iso-pace $T_1$ vs $T_3$ | $< 20$ | $20\text{ – }45$ | $> 45$ |

---

### 4.2 Virtual Running Coach Rulebook (3-Layer Prescriptions: Diagnosis → In-Run Cues → Corrective Drills)

Whenever a metric falls into `Monitor` or `Action Needed`, the Virtual Coach generates a structured 3-layer prescription card:

#### Rule 1: Overstriding & Braking Mechanics (`ORI > 25` or `SPM < SPM_ref - 6` with elevated `GCT`)
- **1. Plain-Language Diagnosis**:
  > *"Your step length is disproportionately long for your current pace while your cadence is low. This means your foot is touching down too far in front of your hips (Center of Mass), creating a mechanical braking impulse on every step that lengthens Ground Contact Time and increases load on the shins, knees (patellofemoral joint), and hamstrings."*
- **2. In-Run Mental Cues**:
  - *"Put your feet down **underneath your hips**, not out in front of your chest."*
  - *"Think **'quick, light taps'** like running over hot coals or thin ice."*
  - *"Lead forward from your **ankles and sternum**, letting your feet kiss the ground behind your knee line."*
- **3. Corrective Drills & Strength Work**:
  - **Metronome +5% Cadence Progression**: Increase cadence by just $+5\%$ ($+8\text{ spm}$) at the same pace for $3 \times 3\text{ min}$ intervals during easy runs.
  - **Wall Lean / Falling Starts** ($4 \times 20\text{ m}$): Initiate forward propulsion from ankle dorsiflexion rather than reaching with the swing leg.
  - **Fast-Leg / Low-Knee Claw Drill** ($3 \times 30\text{ m}$): Pull the foot actively backward prior to ground contact (hamstring pawing pre-activation).

#### Rule 2: Excessive Vertical Bounce & Poor Vertical Ratio (`VR > 8.5%` or `Vertical Oscillation > 9.5 cm`)
- **1. Plain-Language Diagnosis**:
  > *"You are spending too much metabolic energy pushing your body **upward** against gravity rather than **forward** down the road. High vertical oscillation increases peak landing impact forces ($F_{\max}$) on the tibial shaft and plantar fascia without adding horizontal speed."*
- **2. In-Run Mental Cues**:
  - *"Imagine running beneath a **low ceiling just $2\text{ cm}$ above your head**—glide smoothly forward without touching it."*
  - *"Keep your **gaze on the horizon** and imagine your pelvis riding on level rails."*
  - *"Push the road **backward** behind you at toe-off instead of jumping upward."*
- **3. Corrective Drills & Strength Work**:
  - **Low-Amplitude Pogo Hops** ($3 \times 20\text{ s}$): Focus on crisp, stiff ankle contacts with minimal knee bend and horizontal projection.
  - **Glute Bridge to Single-Leg Hip Extension** ($3 \times 12$/side): Strengthen posterior chain hip extension so propulsion comes from the glutes rather than vertical calf bounding.

#### Rule 3: Compliant / Collapsing Leg Spring (`Normalized Leg Stiffness < 0.13 kN/m/kg` or late-run stiffness drop `Δk_leg < -6%`)
- **1. Plain-Language Diagnosis**:
  > *"During stance (or in the final third of your run), your leg spring is yielding too much under load—Ground Contact Time rises while Flight Time shrinks. Instead of snapping back like a stiff carbon leaf spring via the Achilles tendon, your ankle and knee flex excessively at mid-stance, forcing your muscles to burn extra oxygen to lift you back up."*
- **2. In-Run Mental Cues**:
  - *"Pre-tense your ankle **just before your foot touches the ground** (dorsiflexion pre-activation)."*
  - *"Think **'pop off the pavement'**—spend as little time on the ground as possible without bouncing high."*
  - *"Stand tall through your hips at mid-stance; don't let your pelvis sink."*
- **3. Corrective Drills & Strength Work**:
  - **Ankle Ankling & Double-Contact Pogo Jumps** ($3 \times 15\text{ reps}$): Train stretch-shortening cycle (SSC) reflex stiffness in the soleus/gastrocnemius-Achilles complex.
  - **Heavy Slow Resistance (HSR) Bent-Knee (Soleus) & Straight-Leg Calf Raises** ($3 \times 8\text{–}10\text{ reps}$ with $3\text{s}$ eccentric): Soleus supports up to $6\text{–}8\times$ body weight during mid-stance and prevents GCT collapse under fatigue.

#### Rule 4: Left / Right Ground Contact Time Asymmetry (`|B_L - 50.0| > 0.8%` or Fatigue Shift `Δ|AI_GCT| > 0.4%`)
- **1. Plain-Language Diagnosis**:
  > *"Your **[Left / Right]** foot stays on the ground **$\Delta t_{c,LR}\text{ ms}$ longer** per step than the opposite side (or drifts further off-center as you fatigue). In biomechanics, the foot with the **longer Ground Contact Time** is frequently the limb experiencing reduced hip abductor (gluteus medius) stability, contralateral pelvic drop, or weaker ankle push-off stiffness—or it is compensating for pain/stiffness on the faster-clearing opposite leg."*
- **2. In-Run Mental Cues**:
  - *"Listen to the rhythm of your footsteps—make both feet sound **equally crisp and symmetrical** (`tap-tap`, not `thud-tap`)."*
  - *"On the longer-contact side, focus on a **snappier big-toe push-off** and keeping your hip bone level at mid-stance."*
  - *"Check your arm swing: a shorter, tighter arm swing on one side drives a faster turnover on the opposite leg."*
- **3. Corrective Drills & Strength Work**:
  - **Single-Leg Stance Hip Hitch / Pelvic Drop Control** ($3 \times 12$/side on a step): Directly targets gluteus medius eccentric control during mid-stance.
  - **Single-Leg Romanian Deadlifts (SL-RDL) & Unilateral Calf Raises** ($3 \times 10$/side): Identify and equalize left-vs-right strength or endurance deficits.
  - **Single-Leg Hop-and-Stick + A-Skips**: Improve unilateral neuromuscular timing.
  - *(Hardware Check Note: If $B_L$ is shifted by a constant amount from Minute 1 to Minute 60 with zero fatigue drift [$\Delta |AI_{\text{GCT}}| < 0.2\%$] and you run on a cambered road or wear a waist pod, verify that the Running Dynamics Pod is clipped dead-center on the spine and account for road crown slant!)*

#### Rule 5: High Cardiac Drift / Aerobic Decoupling (`Decoupling > 5.0%`)
- **1. Plain-Language Diagnosis**:
  > *"In the second half of your run, your Heart Rate climbed significantly relative to your Grade-Adjusted Pace/Power ($\text{EF}$ dropped by $X\%$). Your cardiovascular system had to pump more times per minute to produce the exact same mechanical output. This points to aerobic base fatigue (glycogen depletion in Type I slow-twitch fibers recruiting less-efficient Type IIa fibers) and/or dehydration-induced plasma volume loss."*
- **2. In-Run Mental Cues**:
  - *"Start the first $20\%$ of your run $5\text{–}8\text{ sec/km}$ more conservatively to preserve slow-twitch fiber economy."*
  - *"Hydrate proactively on runs $> 50\text{ min}$ (especially when ambient/watch temp exceeds $18^\circ\text{C}$)."*
  - *"When HR climbs late in the run, relax your shoulders, jaw, and hands and shorten your stride slightly rather than muscling through."*
- **3. Corrective Drills & Training Adjustments**:
  - **Extend Zone 2 Aerobic Volume**: Build mitochondrial capillary density with steady runs kept strictly below your aerobic threshold ($\text{LT}_1 \approx 75\text{–}80\%\text{ HR}_{\max}$) until decoupling stays $< 3.5\%$.
  - **Progression Long Runs**: Practice holding form stiffness ($k_{\text{leg}}$) during the final $15\text{ min}$ of long runs.

---

### 4.3 Recommended Visualizations & Multi-Variable Charts

To make these advanced biomechanical concepts immediately intuitive and actionable for the runner, RunAnalyzer must implement the following 7 visual chart components:

1. **Multi-Stream Synchronized Time-Series Explorer (with Elevation & Grade Backdrop)**:
   - Shared X-axis (Distance $\text{km}$ or Elapsed Time $\text{min}$) with a shaded terrain elevation profile in the background.
   - Synchronized crosshair tooltip comparing any 2–3 streams simultaneously (e.g., `GAP vs. Heart Rate`, `Leg Stiffness vs. GCT`, `Cadence vs. Step Length`, `Power vs. Running Effectiveness`).
   - Color-coded threshold bands (Optimal / Monitor / Action Needed) shaded behind the active metric trace.

2. **Spring-Mass Mechanics & Stiffness Quadrant Scatter Plot ($k_{\text{leg}}$ vs. Ground Contact Time $t_c$, colored by Pace/GAP)**:
   - X-axis: Ground Contact Time $t_c$ ($\text{ms}$, inverted so faster/shorter contact is to the right).
   - Y-axis: Normalized Leg Spring Stiffness $\tilde{k}_{\text{leg}}$ ($\text{kN/m/kg}$) or absolute $k_{\text{leg}}$ ($\text{kN/m}$).
   - Point Color: Running Speed / Pace.
   - Overlay two distinct centroids (`Early Run T1` vs. `Late Run T3` connected by a **Fatigue Drift Vector Arrow**) so the runner visually sees how their leg spring shifted under fatigue.

3. **Gait Phase & Duty Factor Ribbon + Aerial vs. Stance Breakdown Bar**:
   - Stacked horizontal step cycle bar showing **Stance Phase ($t_c\text{ ms}$)** vs. **Flight Phase ($t_f\text{ ms}$)** across pace buckets or splits, plus a continuous **Step Duty Factor ($DF_{\text{step}}\%$) & Overstriding Risk ($\text{ORI}$)** trend line.

4. **Left / Right GCT Balance Asymmetry Gauge & Longitudinal Drift Chart**:
   - **Top**: Symmetrical diverging horizontal gauge centered at $50.0\% / 50.0\%$ showing mean $B_L / B_R$, absolute $\Delta t_{c,LR}$ in $\text{ms}$, and color-coded symmetry zone.
   - **Bottom**: Split-by-split (or rolling 1 km) diverging bar chart centered at $50.0\%$ showing whether asymmetry stayed flat (static clip/camber offset) or widened progressively in the final third (true neuromuscular fatigue).

5. **Aerobic Decoupling & Efficiency Factor ($EF$) Split Regression Chart**:
   - Dual-panel or dual-axis plot showing **Rolling Efficiency Factor ($\text{EF}_{\text{GAP}}$ in $\text{m/beat}$ and $\text{EF}_{\text{Power}}$ in $\text{W/bpm}$)** across post-warmup time, with shaded **Half 1 ($H_1$)** vs. **Half 2 ($H_2$)** mean horizontal reference lines and a linear regression trendline illustrating exact cardiac drift slope.

6. **Speed-Stratified Biomechanical Profile (Pace Bucket Fingerprints)**:
   - Group active running samples into $0\text{:}15\text{/km}$ pace buckets (e.g., $5\text{:}30\text{–}5\text{:}45$, $5\text{:}15\text{–}5\text{:}30$, $5\text{:}00\text{–}5\text{:}15$, $< 5\text{:}00\text{/km}$) and plot how Cadence, Step Length, GCT, Vertical Oscillation, and Leg Stiffness scale with speed compared to the theoretical optimal curve.

7. **Biomechanical Fatigue Drift Radar / Spider & Split Heatmap Table**:
   - **Radar / Comparison Card**: Comparing `First Third (T1 - Fresh)` vs. `Final Third (T3 - Fatigued)` across 6 normalized axes: *Leg Stiffness ($k_{\text{leg}}$), Flight Time ($t_f$), GCT Efficiency ($1/t_c$), Vertical Economy ($1/\text{VR}$), L/R Symmetry, and Aerobic Efficiency ($\text{EF}$)*.
   - **Per-Kilometer / Per-Lap Biomechanical Heatmap Table**: Columns for Split #, Pace, GAP, HR, Power, Cadence, Step Length, GCT, Flight Time, Duty Factor, Vertical Osc., Vertical Ratio, GCT Balance ($L/R\%$), and Leg Stiffness ($k_{\text{leg}}$), with cells subtly tinted by their `Optimal / Monitor / Action Needed` status.


---

## 5. Sprint 2 (v1.1) — Session Run-Type Taxonomy, Dynamic Anthropometric/Physiological Target Calibration & Bilingual (`en`/`it`) Scientific Specifications

### 5.1 Canonical Taxonomy of Session Run Types (`SessionRunType`) & Auto-Detection Heuristics

A biomechanical or physiological metric cannot be judged against a static threshold without knowing **both** who the runner is (**Active Runner Profile**) and what training stimulus the workout was designed to achieve (**Session Run Type**, $RT$).

#### 5.1.1 The 6 Canonical Session Run Types (`SessionRunType`)

RunAnalyzer defines 6 mutually exclusive, exhaustive training categories spanning the physiological spectrum from active recovery below the first ventilatory/lactate turnpoint ($<\text{LT}_1$) to supramaximal/$\dot{V}\text{O}_2\text{max}$ intervals ($>\text{LT}_2$):

| Enum ID (`SessionRunType`) | Label (`en`) | Label (`it`) | Physiological Domain | Intensity Factor $IF_{\text{GAP}} = v_{\text{GAP}} / v_{\text{LT}}$ | Target $\% \text{LTHR}$ ($\overline{\text{HR}} / \text{LTHR}$) | Target $\% \text{HRR}$ (Karvonen) | Typical Duration $T_{\text{active}}$ |
| :--- | :--- | :--- | :--- | :---: | :---: | :---: | :---: |
| `recovery` | **Recovery Run** | **Corsa Rigenerante (CR)** | Zone 1 — Active Recovery ($<\text{LT}_1$) | $0.70 \text{ – } 0.80$ | $68\% \text{ – } 78\%$ | $55\% \text{ – } 68\%$ | $20 \text{ – } 50\text{ min}$ |
| `easy_aerobic` | **Easy Aerobic (CL)** | **Corsa Lenta (CL)** | Zone 2 — Fundamental Aerobic ($\le\text{LT}_1$) | $0.78 \text{ – } 0.88$ | $76\% \text{ – } 86\%$ | $66\% \text{ – } 78\%$ | $30 \text{ – } 75\text{ min}$ |
| `long_run` | **Long Endurance Run (LL)** | **Lungo / Lunghissimo (LL)** | Zone 2 to Lower Zone 3 — Glycogen & Neuromuscular Durability | $0.80 \text{ – } 0.91$ | $78\% \text{ – } 90\%$ | $68\% \text{ – } 84\%$ | $\ge 75\text{ min}$ (or $D \ge 16.0\text{ km}$) |
| `marathon_steady` | **Steady / Marathon Pace (RM)** | **Medio / Ritmo Maratona (FM / RM)** | Zone 3 — Aerobic Steady State ($\text{LT}_1 \leftrightarrow \text{LT}_2$) | $0.88 \text{ – } 0.96$ | $86\% \text{ – } 95\%$ | $78\% \text{ – } 90\%$ | $35 \text{ – } 110\text{ min}$ |
| `tempo_threshold` | **Tempo / Lactate Threshold (CV)** | **Corto Veloce / Soglia (CV / SAN)** | Zone 4 — Maximal Lactate Steady State ($\approx \text{LT}_2$) | $0.96 \text{ – } 1.04$ | $95\% \text{ – } 102\%$ | $90\% \text{ – } 96\%$ | $20 \text{ – } 60\text{ min}$ |
| `interval_speed` | **Intervals / VO2max & Speed** | **Ripetute / VO2max & Velocità** | Zone 5 — Aerobic Power $\dot{V}\text{O}_2\text{max}$ & Anaerobic Capacity ($>\text{LT}_2$) | $1.04 \text{ – } 1.20$ *(work bouts)* | $98\% \text{ – } 106\%\text{ LTHR}$ *($92\text{–}100\%\text{ HR}_{\max}$ peak)* | $92\% \text{ – } 100\%$ | Structured work/rest bouts |

---

#### 5.1.2 Deterministic Auto-Detection Heuristic (`detectDefaultRunType`)

When a `.fit` activity is loaded, RunAnalyzer automatically classifies the session into a smart default `SessionRunType` using active running telemetry (`isRunningActive == true`) and the active **Runner Profile** ($v_{\text{LT}}$ in $\text{m/s}$, $\text{LTHR}$ in $\text{bpm}$). The user can override this selection at any time via the Dashboard Run-Type Selector (with a `"Reset to Auto-Detected"` option).

- **Step 1 — Compute Session Feature Vector**:
  1. Active duration $T_{\min} = \frac{T_{\text{active,sec}}}{60}$ (in minutes) and total distance $D_{\text{km}}$ (in kilometers).
  2. Session mean Grade-Adjusted Speed $\overline{v}_{\text{GAP}}$ ($\text{m/s}$), Normalized Graded Speed $v_{\text{NGP}}$ ($\text{m/s}$), and Pace Intensity Factor:
     $$IF_{\text{GAP}} = \frac{\overline{v}_{\text{GAP}}}{v_{\text{LT}}}, \qquad IF_{\text{NGP}} = \frac{v_{\text{NGP}}}{v_{\text{LT}}}, \qquad VI = \frac{v_{\text{NGP}}}{\overline{v}_{\text{GAP}}} \text{ (Variability Index)}$$
  3. Heart Rate Intensity Ratio:
     $$R_{\text{HR}} = \frac{\overline{\text{HR}}}{\text{LTHR}}$$
  4. Speed Coefficient of Variation ($CV_v$) across 30-second rolling windows and 95th-percentile speed ratio ($IF_{p95} = \frac{v_{p95}}{v_{\text{LT}}}$):
     $$CV_v = \frac{\sigma(v_{30\text{s}})}{\mu(v_{30\text{s}})}$$
  5. Lap Structure bimodal check: count manual/workout laps where $v_{\text{lap}} \ge 1.03 \cdot v_{\text{LT}}$ interspersed with recovery laps where $v_{\text{lap}} \le 0.82 \cdot v_{\text{LT}}$.

- **Step 2 — Ordered Decision Tree (Evaluated Top-to-Bottom)**:
  1. **`interval_speed` (Intervals / Ripetute)**:
     $$\big(CV_v \ge 0.14 \;\land\; IF_{p95} \ge 1.04\big) \;\lor\; \big(VI \ge 1.06 \;\land\; IF_{p95} \ge 1.04\big) \;\lor\; \big(\text{Bimodal Work/Rest Laps} \ge 3\big)$$
  2. **`long_run` (Long Endurance Run / Lungo)**:
     $$\big(D_{\text{km}} \ge 16.0\text{ km} \;\lor\; T_{\min} \ge 75.0\text{ min}\big) \;\land\; \big(IF_{\text{GAP}} < 0.96\big)$$
  3. **`tempo_threshold` (Tempo / Lactate Threshold / Corto Veloce)**:
     $$IF_{\text{GAP}} \ge 0.96 \;\lor\; \big(IF_{\text{GAP}} \ge 0.93 \;\land\; R_{\text{HR}} \ge 0.95\big)$$
  4. **`marathon_steady` (Steady / Marathon Pace / Medio)**:
     $$IF_{\text{GAP}} \in [0.88,\; 0.96) \;\lor\; \big(IF_{\text{GAP}} \ge 0.85 \;\land\; R_{\text{HR}} \in [0.87,\; 0.95)\big)$$
  5. **`recovery` (Recovery Run / Rigenerante)**:
     $$IF_{\text{GAP}} < 0.78 \;\land\; R_{\text{HR}} < 0.78 \;\land\; T_{\min} \le 55.0\text{ min}$$
  6. **`easy_aerobic` (Easy Aerobic / Corsa Lenta — Default Fallback)**:
     All remaining steady aerobic sessions ($IF_{\text{GAP}} \in [0.78, 0.88)$ and $T_{\min} < 75.0\text{ min}$, $D_{\text{km}} < 16.0\text{ km}$).

- **Verification on Reference Fixture `test/fixtures/24915433799.zip` with Default Reference Profile**:
  - Profile: $v_{\text{LT}} = 4\text{:}35\text{/km} = 275\text{ s/km} = 3.6364\text{ m/s}$, $\text{LTHR} = 165\text{ bpm}$.
  - Activity telemetry: $D_{\text{km}} = 28.90\text{ km} \ge 16.0\text{ km}$, $T_{\min} = 150.2\text{ min} \ge 75.0\text{ min}$, $\overline{\text{GAP}} = 5\text{:}15\text{/km} \implies \overline{v}_{\text{GAP}} = 3.1746\text{ m/s}$, $IF_{\text{GAP}} = \frac{3.1746}{3.6364} = 0.8730 < 0.96$, $R_{\text{HR}} = \frac{153.57}{165} = 0.9307$, $CV_v \approx 0.052 < 0.14$.
  - **Result**: Rule 1 (`interval_speed`) is `false`; Rule 2 (`long_run`) is **`true`** ($28.90\text{ km} \ge 16.0\text{ km}$ and $IF_{\text{GAP}} = 0.873 < 0.96$). The fixture deterministically auto-detects as **`long_run` (`Long Endurance Run` / `Lungo (LL)`)**.

---

### 5.2 Dynamic Profile & Session Run-Type Calibration Coefficients

Let the active **Runner Profile** be defined by the tuple:
$$\mathcal{P} = \big(m,\; H,\; L_0,\; \text{HR}_{\text{rest}},\; \text{HR}_{\text{max}},\; \text{LTHR},\; v_{\text{LT}},\; \text{rFTPw}_{\text{opt}}\big)$$
where:
- $m$ = Body Mass in $\text{kg}$ (Default Reference Profile: $91.0\text{ kg}$)
- $H$ = Stature in $\text{m}$ (Default Reference Profile: $1.72\text{ m}$)
- $L_0$ = Standing Lower-Limb Length in $\text{m}$ (Default Reference Profile: $0.80\text{ m}$; fallback $0.530 \cdot H$)
- $\text{HR}_{\text{rest}}, \text{LTHR}, \text{HR}_{\text{max}}$ = Heart Rate landmarks in $\text{bpm}$ (Default Reference Profile: $40 / 165 / 180\text{ bpm}$)
- $v_{\text{LT}} = \frac{1000}{\text{Pace}_{\text{LT}}(\text{s/km})}$ = Lactate Threshold Velocity in $\text{m/s}$ (Default Reference Profile: $\text{Pace}_{\text{LT}} = 275\text{ s/km} [4\text{:}35\text{/km}] \implies v_{\text{LT}} = 3.6364\text{ m/s}$)
- $\alpha_{L_0} = \sqrt{\frac{0.85}{L_0}}$ = **Anthropometric Inverted-Pendulum Natural Frequency Scaling Factor** (Alexander, 1992; Pontzer, 2007). A runner with shorter legs ($L_0 = 0.80\text{ m}$) has a higher natural limb pendulum frequency ($\alpha_{L_0} = \sqrt{0.85/0.80} = 1.0308$) and proportionally shorter optimal step excursion than a tall runner ($L_0 = 0.92\text{ m} \implies \alpha_{L_0} = 0.9612$).

#### 5.2.1 Master Run-Type Scaling Coefficient Matrix ($RT$)

Each `SessionRunType` $RT$ defines exact physiological and biomechanical scaling coefficients applied to $\mathcal{P}$:

| Coefficient / Symbol | `recovery` | `easy_aerobic` | `long_run` | `marathon_steady` | `tempo_threshold` | `interval_speed` |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Pace Intensity Band $[IF_{\min}, IF_{\max}]$** ($v / v_{\text{LT}}$) | $[0.70, 0.80]$ | $[0.78, 0.88]$ | $[0.80, 0.91]$ | $[0.88, 0.96]$ | $[0.96, 1.04]$ | $[1.04, 1.20]$ |
| **Reference Speed $v_{\text{target}}(RT)$** ($IF_{\text{mid}} \cdot v_{\text{LT}}$) | $0.75 \cdot v_{\text{LT}}$ | $0.83 \cdot v_{\text{LT}}$ | $0.855 \cdot v_{\text{LT}}$ | $0.92 \cdot v_{\text{LT}}$ | $1.00 \cdot v_{\text{LT}}$ | $1.10 \cdot v_{\text{LT}}$ |
| **Pace Monitor Buffer $\Delta IF_{\text{warn}}$** | $\pm 0.04$ | $\pm 0.04$ | $\pm 0.04$ | $\pm 0.03$ | $\pm 0.03$ | $\pm 0.05$ |
| **HR Band $[h_{\min}, h_{\max}]$** ($\times \text{LTHR}$) | $[0.68, 0.78]$ | $[0.76, 0.86]$ | $[0.78, 0.90]$ | $[0.86, 0.95]$ | $[0.95, 1.02]$ | $[0.96, 1.06]$ |
| **HR Monitor Buffer $\Delta h_{\text{warn}}$** ($\times \text{LTHR}$) | $\pm 0.03$ | $\pm 0.03$ | $\pm 0.035$ | $\pm 0.03$ | $\pm 0.025$ | $\pm 0.03$ |
| **Power Band $[p_{\min}, p_{\max}]$** ($\times P_{\text{LT}}$) | $[0.68, 0.79]$ | $[0.77, 0.88]$ | $[0.80, 0.92]$ | $[0.88, 0.96]$ | $[0.96, 1.04]$ | $[1.04, 1.22]$ |
| **Cadence Shift $\Delta\text{SPM}_{RT}$** ($\text{spm}$) | $-2.0$ | $0.0$ | $0.0$ | $+1.5$ | $+3.0$ | $+6.0$ |
| **GCT Allowance $\Delta t_{c,RT}$** ($\text{ms}$) | $+16\text{ ms}$ | $+12\text{ ms}$ | $+14\text{ ms}$ | $+10\text{ ms}$ | $+8\text{ ms}$ | $+6\text{ ms}$ |
| **Max Optimal Duty Factor $DF_{\text{opt,max}}$** ($\%$) | $78.0\%$ | $76.0\%$ | $76.5\%$ | $74.0\%$ | $72.0\%$ | $69.0\%$ |
| **Max Monitor Duty Factor $DF_{\text{warn,max}}$** ($\%$) | $82.0\%$ | $80.0\%$ | $80.5\%$ | $78.5\%$ | $76.5\%$ | $74.0\%$ |
| **Min Optimal Flight Time $t_{f,\text{opt,min}}$** ($\text{ms}$) | $50\text{ ms}$ | $60\text{ ms}$ | $62\text{ ms}$ | $75\text{ ms}$ | $88\text{ ms}$ | $105\text{ ms}$ |
| **Min Monitor Flight Time $t_{f,\text{warn,min}}$** ($\text{ms}$) | $35\text{ ms}$ | $42\text{ ms}$ | $45\text{ ms}$ | $55\text{ ms}$ | $65\text{ ms}$ | $80\text{ ms}$ |
| **Normalized Leg Stiffness Band $[\tilde{k}_{\min}, \tilde{k}_{\max}]$** ($\text{kN/m/kg}$) | $[0.105, 0.175]$ | $[0.115, 0.190]$ | $[0.115, 0.195]$ | $[0.125, 0.210]$ | $[0.135, 0.225]$ | $[0.150, 0.250]$ |
| **Min Monitor Leg Stiffness $\tilde{k}_{\text{warn,min}}$** ($\text{kN/m/kg}$) | $0.090$ | $0.098$ | $0.100$ | $0.108$ | $0.115$ | $0.128$ |
| **Normalized Vertical Stiffness $[\tilde{k}_{v,\min}, \tilde{k}_{v,\max}]$** ($\text{kN/m/kg}$) | $[0.26, 0.42]$ | $[0.28, 0.45]$ | $[0.29, 0.46]$ | $[0.31, 0.49]$ | $[0.34, 0.52]$ | $[0.38, 0.58]$ |
| **Max Optimal Vertical Ratio $\text{VR}_{\text{opt,max}}$** ($\%$) | $8.8\%$ | $8.4\%$ | $8.3\%$ | $7.9\%$ | $7.5\%$ | $7.1\%$ |
| **Max Monitor Vertical Ratio $\text{VR}_{\text{warn,max}}$** ($\%$) | $10.2\%$ | $9.8\%$ | $9.7\%$ | $9.2\%$ | $8.8\%$ | $8.4\%$ |
| **Max Optimal Decoupling $Dec_{\text{opt,max}}$** ($\%$) | $4.0\%$ | $3.5\%$ | $5.0\%$ | $3.8\%$ | $3.5\%$ | $6.5\%$ |
| **Max Monitor Decoupling $Dec_{\text{warn,max}}$** ($\%$) | $6.0\%$ | $5.5\%$ | $7.5\%$ | $5.8\%$ | $5.5\%$ | $9.5\%$ |
| **Max Optimal Fatigue Drift $\text{BFDI}_{\text{opt,max}}$** | $18$ | $20$ | $25$ | $20$ | $18$ | $28$ |
| **Max Monitor Fatigue Drift $\text{BFDI}_{\text{warn,max}}$** | $38$ | $42$ | $48$ | $42$ | $38$ | $52$ |

---

### 5.3 Explicit Mathematical Formulas for Dynamic Profile + Run-Type Targets

For every metric below, let $v_{\text{eval}}$ be the evaluation speed in $\text{m/s}$ (for session-level KPIs, $v_{\text{eval}} = \overline{v}_{\text{GAP}}$; for a specific split or sample $k$, $v_{\text{eval}} = v_{\text{GAP},k}$ or $v_k$).

#### 1. Target Pace & GAP Band ($\text{sec/km}$ and $\text{m/s}$)
- **Target Velocity Band**:
  $$v_{\text{opt,min}}(RT) = IF_{\min}(RT) \cdot v_{\text{LT}}, \qquad v_{\text{opt,max}}(RT) = IF_{\max}(RT) \cdot v_{\text{LT}}$$
- **Target Pace Band ($\text{sec/km}$, where lower seconds = faster pace)**:
  $$\text{Pace}_{\text{opt,fast}}(RT) = \frac{1000}{v_{\text{opt,max}}(RT)} = \frac{\text{Pace}_{\text{LT}}}{IF_{\max}(RT)}, \qquad \text{Pace}_{\text{opt,slow}}(RT) = \frac{1000}{v_{\text{opt,min}}(RT)} = \frac{\text{Pace}_{\text{LT}}}{IF_{\min}(RT)}$$
- **Status Classification**:
  - `Optimal`: $v_{\text{eval}} \in [v_{\text{opt,min}}(RT),\; v_{\text{opt,max}}(RT)]$
  - `Monitor`: $v_{\text{eval}} \in [(IF_{\min} - \Delta IF_{\text{warn}})v_{\text{LT}},\; v_{\text{opt,min}}) \;\cup\; (v_{\text{opt,max}},\; (IF_{\max} + \Delta IF_{\text{warn}})v_{\text{LT}}]$
  - `Action Needed`: Outside the `Monitor` band (note: for `recovery` and `easy_aerobic`, running faster than $(IF_{\max} + \Delta IF_{\text{warn}})v_{\text{LT}}$ flags *"Training Intensity Discipline Warning — Running Too Fast for Recovery/Easy Stimulus"*).

#### 2. Target Heart Rate Band ($\text{bpm}$)
- **Primary LTHR-Anchored Formulation** (blended with Heart Rate Reserve $\text{HRR} = \text{HR}_{\text{max}} - \text{HR}_{\text{rest}}$ when $\text{HR}_{\text{rest}}$ is configured):
  $$\text{HR}_{\text{opt,min}}(RT) = \text{round}\big(h_{\min}(RT) \cdot \text{LTHR}\big), \qquad \text{HR}_{\text{opt,max}}(RT) = \min\Big(\text{HR}_{\text{max}},\; \text{round}\big(h_{\max}(RT) \cdot \text{LTHR}\big)\Big)$$
  $$\text{HR}_{\text{warn,min}}(RT) = \text{round}\big((h_{\min}(RT) - \Delta h_{\text{warn}}) \cdot \text{LTHR}\big), \qquad \text{HR}_{\text{warn,max}}(RT) = \min\Big(\text{HR}_{\text{max}},\; \text{round}\big((h_{\max}(RT) + \Delta h_{\text{warn}}) \cdot \text{LTHR}\big)\Big)$$
- **Status Classification**:
  - `Optimal`: $\text{HR} \in [\text{HR}_{\text{opt,min}},\; \text{HR}_{\text{opt,max}}]$
  - `Monitor`: $\text{HR} \in [\text{HR}_{\text{warn,min}},\; \text{HR}_{\text{opt,min}}) \;\cup\; (\text{HR}_{\text{opt,max}},\; \text{HR}_{\text{warn,max}}]$
  - `Action Needed`: $\text{HR} < \text{HR}_{\text{warn,min}}$ or $\text{HR} > \text{HR}_{\text{warn,max}}$.

#### 3. Target Running Power Band ($\text{W}$ and $\text{W/kg}$) & Sensor-Aware $RE_{\text{GAP}}$ Scaling
- **Profile Threshold Power ($P_{\text{LT}}$ in Watts)**:
  If the Runner Profile specifies an explicit `rFTPw`, set $P_{\text{LT}} = \text{rFTPw}$. Otherwise, derive $P_{\text{LT}}$ from body mass $m$, threshold speed $v_{\text{LT}}$, and the detected power sensor architecture $c_{\text{sensor}}$:
  - **Garmin Native Wrist / RD Pod Running Power** (includes vertical oscillation + grade + horizontal kinetic work; empirical specific mechanical cost $c_{\text{sensor}} = 1.32\text{ J}\cdot\text{kg}^{-1}\cdot\text{m}^{-1}$):
    $$P_{\text{LT,Garmin}}\text{ (W)} = 1.32 \cdot m \cdot v_{\text{LT}}$$
  - **Stryd Footpod Power** ($c_{\text{sensor}} = 1.04\text{ J}\cdot\text{kg}^{-1}\cdot\text{m}^{-1}$):
    $$P_{\text{LT,Stryd}}\text{ (W)} = 1.04 \cdot m \cdot v_{\text{LT}}$$
- **Target Power Band ($\text{W}$ and $\text{W/kg}$)**:
  $$P_{\text{opt,min}}(RT) = p_{\min}(RT) \cdot P_{\text{LT}}, \qquad P_{\text{opt,max}}(RT) = p_{\max}(RT) \cdot P_{\text{LT}}$$
  $$P_{\text{warn,min}}(RT) = (p_{\min}(RT) - 0.05) \cdot P_{\text{LT}}, \qquad P_{\text{warn,max}}(RT) = (p_{\max}(RT) + 0.05) \cdot P_{\text{LT}}$$
- **Sensor-Calibrated Running Effectiveness ($RE_{\text{GAP}}$ in $\text{kg/N}$) & Specific Mechanical Cost ($C_{\text{mech}}$ in $\text{J/kg/m}$)**:
  Because $RE_{\text{GAP}} = \frac{m \cdot v_{\text{GAP}}}{P} = \frac{1}{C_{\text{mech}}}$, reference bands MUST reflect the active power sensor's baseline specific cost $c_{\text{sensor}}$ ($1.32\text{ J/kg/m}$ for Garmin Native Power $\implies RE_{\text{ref}} = \frac{1}{1.32} = 0.758\text{ kg/N}$; $1.04\text{ J/kg/m}$ for Stryd $\implies RE_{\text{ref}} = 0.962\text{ kg/N}$):
  - **For Garmin Native Power (Epix 2 Pro / Forerunner / Fenix)**:
    - $RE_{\text{GAP}}$: `Optimal` $\ge 0.73\text{ kg/N}$; `Monitor` $0.67 \text{ – } 0.73\text{ kg/N}$; `Action Needed` $< 0.67\text{ kg/N}$.
    - $C_{\text{mech}}$: `Optimal` $\le 1.40\text{ J/kg/m}$; `Monitor` $1.40 \text{ – } 1.52\text{ J/kg/m}$; `Action Needed` $> 1.52\text{ J/kg/m}$.
  - **For Stryd Footpod Power**:
    - $RE_{\text{GAP}}$: `Optimal` $\ge 0.95\text{ kg/N}$; `Monitor` $0.88 \text{ – } 0.95\text{ kg/N}$; `Action Needed` $< 0.88\text{ kg/N}$.

#### 4. Anthropometric & Run-Type Scaled Cadence ($\text{SPM}$) and Step Length ($L_{\text{step}}$)
- **Dynamic Reference Cadence ($\text{SPM}_{\text{ref}}(v, L_0, RT)$)**:
  $$\text{SPM}_{\text{ref}}(v, L_0, RT) = \big(152.0 + 6.5 \cdot v\big) \cdot \sqrt{\frac{0.85}{L_0}} + \Delta\text{SPM}_{RT}$$
  - `Optimal`: $\text{SPM} \in [\text{SPM}_{\text{ref}} - 5.0,\; \text{SPM}_{\text{ref}} + 12.0]$
  - `Monitor`: $\text{SPM} \in [\text{SPM}_{\text{ref}} - 11.0,\; \text{SPM}_{\text{ref}} - 5.0) \;\cup\; (\text{SPM}_{\text{ref}} + 12.0,\; \text{SPM}_{\text{ref}} + 18.0]$
  - `Action Needed`: $\text{SPM} < \text{SPM}_{\text{ref}} - 11.0$ or $\text{SPM} > \text{SPM}_{\text{ref}} + 18.0$.
- **Dynamic Reference Step Length ($L_{\text{step,ref}}(v, L_0, RT)$ in $\text{m}$)**:
  Since $v = L_{\text{step}} \cdot \frac{\text{SPM}}{60}$, the biomechanically optimal step length at speed $v$ for leg length $L_0$ is:
  $$L_{\text{step,ref}}(v, L_0, RT) = \frac{60 \cdot v}{\text{SPM}_{\text{ref}}(v, L_0, RT)}$$
  - `Optimal`: $L_{\text{step}} \in [0.92 \cdot L_{\text{step,ref}},\; 1.05 \cdot L_{\text{step,ref}}]$ (and leg-normalized ratio $L_{\text{step}}/L_0 \le 0.58 + 0.23 \cdot v$)
  - `Monitor`: $L_{\text{step}} \in [0.85 \cdot L_{\text{step,ref}},\; 0.92 \cdot L_{\text{step,ref}}) \;\cup\; (1.05 \cdot L_{\text{step,ref}},\; 1.12 \cdot L_{\text{step,ref}}]$
  - `Action Needed`: $L_{\text{step}} > 1.12 \cdot L_{\text{step,ref}}$ (severe overstriding reach) or $< 0.85 \cdot L_{\text{step,ref}}$.

#### 5. Temporal Gait Parameters ($t_c$, $t_f$, $DF_{\text{step}}\%$, $DF_{\text{stride}}$, $\text{ACR}$)
- **Ground Contact Time Reference ($t_{c,\text{ref}}(v, L_0)$ in $\text{ms}$)**:
  Shorter legs have a shorter contact arc $v \cdot t_c \propto L_0$, while higher body mass slightly increases impulse demand:
  $$t_{c,\text{ref}}(v, L_0) = \big(325.0 - 24.0 \cdot v\big) \cdot \sqrt{\frac{L_0}{0.85}}$$
  - `Optimal`: $t_c \le t_{c,\text{ref}}(v, L_0) + \Delta t_{c,RT}$
  - `Monitor`: $t_c \in (t_{c,\text{ref}} + \Delta t_{c,RT},\; t_{c,\text{ref}} + \Delta t_{c,RT} + 18.0\text{ ms}]$
  - `Action Needed`: $t_c > t_{c,\text{ref}} + \Delta t_{c,RT} + 18.0\text{ ms}$.
- **Step Duty Factor ($DF_{\text{step}}\%$) & Flight Time ($t_f$ in $\text{ms}$)**:
  Evaluated directly against the Run-Type thresholds $DF_{\text{opt,max}}(RT)$, $DF_{\text{warn,max}}(RT)$, $t_{f,\text{opt,min}}(RT)$, and $t_{f,\text{warn,min}}(RT)$ from the Master Matrix in §5.2.1.

#### 6. Spring-Mass & Impact Physics ($F_{\max}$, $k_{\text{leg}}$, $\tilde{k}_{\text{leg}}$, $k_{\text{vert}}$, $\tilde{k}_{\text{vert}}$, $\tilde{K}_{\text{leg}}$, $\text{SEF}\%$)
- **Absolute Leg Spring Stiffness ($k_{\text{leg}}$ in $\text{kN/m}$)**:
  Scaled directly by active profile mass $m$ ($\text{kg}$) and Run Type $RT$:
  $$k_{\text{leg,opt,min}}(m, RT) = m \cdot \tilde{k}_{\min}(RT), \qquad k_{\text{leg,opt,max}}(m, RT) = m \cdot \tilde{k}_{\max}(RT)$$
  $$k_{\text{leg,warn,min}}(m, RT) = m \cdot \tilde{k}_{\text{warn,min}}(RT)$$
  - `Optimal`: $k_{\text{leg}} \ge k_{\text{leg,opt,min}}(m, RT)$ (i.e., $\tilde{k}_{\text{leg}} \ge \tilde{k}_{\min}(RT)$)
  - `Monitor`: $k_{\text{leg}} \in [k_{\text{leg,warn,min}}(m, RT),\; k_{\text{leg,opt,min}}(m, RT))$
  - `Action Needed`: $k_{\text{leg}} < k_{\text{leg,warn,min}}(m, RT)$.
- **Absolute Vertical Stiffness ($k_{\text{vert}}$ in $\text{kN/m}$)**:
  $$k_{\text{vert,opt,min}}(m, RT) = m \cdot \tilde{k}_{v,\min}(RT), \qquad k_{\text{vert,opt,max}}(m, RT) = m \cdot \tilde{k}_{v,\max}(RT)$$
  $$k_{\text{vert,warn,min}}(m, RT) = m \cdot \big(\tilde{k}_{v,\min}(RT) - 0.05\big)$$
- **Peak Vertical Ground Reaction Force ($F_{\max}$ in $\text{N}$ and $\text{BW}$)**:
  $$\text{BW}_{\text{opt}}(RT) \in [1.80,\; 2.45 + 0.10 \cdot IF_{\text{mid}}(RT)]\text{ BW}, \qquad F_{\max,\text{opt}}\text{ (N)} = m \cdot g_0 \cdot \text{BW}_{\text{opt}}(RT)$$

#### 7. Vertical Mechanics ($\Delta y$ in $\text{cm}$, $\text{VR}\%$, $\text{PER}$) & Overstriding Risk Index ($\text{ORI}$)
- **Leg-Length Scaled Vertical Oscillation ($\Delta y$ in $\text{cm}$)**:
  $$\Delta y_{\text{opt,max}}(L_0, RT) = 9.2 \cdot \left(\frac{L_0}{0.85}\right)\text{ cm}, \qquad \Delta y_{\text{warn,max}}(L_0, RT) = 10.8 \cdot \left(\frac{L_0}{0.85}\right)\text{ cm}$$
  *(For Default Profile $L_0 = 0.80\text{ m}$: `Optimal` $\le 8.66\text{ cm}$, `Monitor` $8.66\text{–}10.16\text{ cm}$, `Action Needed` $> 10.16\text{ cm}$).*
- **Vertical Ratio ($\text{VR}\%$)**:
  Evaluated via $\text{VR}_{\text{opt,max}}(RT)$ and $\text{VR}_{\text{warn,max}}(RT)$ in §5.2.1 (`long_run`: `Optimal` $\le 8.3\%$, `Monitor` $8.3\%\text{–}9.7\%$, `Action Needed` $> 9.7\%$).
- **Profile & Run-Type Calibrated Overstriding Risk Index ($\text{ORI}$, $0\text{–}100$)**:
  Upgrades the §3.4 equation by using the runner's anthropometric cadence reference $\text{SPM}_{\text{ref}}(v, L_0, RT)$ and Run-Type duty factor allowance:
  $$Z_{\text{cad}} = \max\left(0,\; \frac{\text{SPM}_{\text{ref}}(v, L_0, RT) - \text{SPM}}{15.0}\right)$$
  $$Z_{\text{step}} = \max\left(0,\; \frac{(L_{\text{step}} / L_0) - (0.58 + 0.22 \cdot v)}{0.30}\right)$$
  $$Z_{\text{df}} = \max\left(0,\; \frac{DF_{\text{step}}(\%) - \big(DF_{\text{opt,max}}(RT) + 6.0 - 2.0 \cdot v\big)}{10.0}\right)$$
  $$\text{ORI} = \min\Big(100,\; 100 \times \big(0.45 \cdot Z_{\text{cad}} + 0.35 \cdot Z_{\text{step}} + 0.20 \cdot Z_{\text{df}}\big)\Big)$$
  - `Optimal`: $\text{ORI} < 25.0$; `Monitor`: $25.0 \le \text{ORI} \le 50.0$; `Action Needed`: $\text{ORI} > 50.0$.

#### 8. Bilateral Symmetry ($B_L$, $\Delta t_{c,LR}$, $\Delta |AI_{\text{GCT}}|$) & Durability ($Pa:Hr\%$, $Pw:Hr\%$, $\text{BFDI}$)
- **GCT Balance ($B_L\%$)**:
  - `Optimal`: $B_L \in [49.2\%, 50.8\%]$; `Monitor`: $[48.2\%, 49.2\%) \cup (50.8\%, 51.8\%]$; `Action Needed`: $< 48.2\%$ or $> 51.8\%$.
- **Contact Time Delta ($\Delta t_{c,LR}$ in $\text{ms}$)**:
  Scaled by $t_{c,\text{ref}}$: `Optimal` $\le 4.5\text{ ms}$; `Monitor` $4.5\text{–}9.0\text{ ms}$; `Action Needed` $> 9.0\text{ ms}$.
- **Aerobic Decoupling ($Pa:Hr\%$ and $Pw:Hr\%$) & Biomechanical Fatigue Drift ($\text{BFDI}$)**:
  Evaluated against $Dec_{\text{opt,max}}(RT)$, $Dec_{\text{warn,max}}(RT)$, $\text{BFDI}_{\text{opt,max}}(RT)$, and $\text{BFDI}_{\text{warn,max}}(RT)$ from §5.2.1.
  - *Crucial Domain Rule for Hilly Courses ($\text{Elevation Gain} \ge 8\text{ m/km}$)*: On rolling/hilly routes where grade changes differ between Half 1 and Half 2, **Grade-Adjusted Pace Decoupling ($Pa:Hr\%$ via $\text{EF}_{\text{GAP}}$)** is the primary cardiovascular durability indicator, while $Pw:Hr\%$ is weighted secondary ($30\%$) because wrist-based native power includes elevation potential energy asymmetries between uphill-heavy and downhill-heavy halves.

---

### 5.4 Dynamic 4-Pillar Sub-Scores & Overall Biomechanical Health Score ($0\text{–}100$)

Each metric $M_j$ is mapped to a continuous normalized sub-score $S(M_j; \mathcal{P}, RT) \in [0, 100]$ anchored to its dynamic thresholds:
- Inside `Optimal` band: $S \in [80, 100]$ (linear interpolation from $80$ at the `Optimal`/`Monitor` boundary to $100$ at the ideal target center).
- Inside `Monitor` band: $S \in [55, 79]$ (linear interpolation from $79$ down to $55$ at the `Monitor`/`Action Needed` boundary).
- Inside `Action Needed` band: $S \in [20, 54]$ (linear decay below $55$, clamped at $20$).

1. **Pillar 1 — Spring-Mass Elasticity ($S_{\text{spring}}$)**:
   $$S_{\text{spring}} = 0.40 \cdot S(\tilde{k}_{\text{leg}}) + 0.25 \cdot S(\tilde{k}_{\text{vert}}) + 0.20 \cdot S(t_c) + 0.15 \cdot S(t_f)$$
2. **Pillar 2 — Gait & Propulsion Economy ($S_{\text{economy}}$)**:
   $$S_{\text{economy}} = 0.25 \cdot S(\text{VR}) + 0.25 \cdot S(\text{ORI}) + 0.20 \cdot S(\text{SPM}) + 0.15 \cdot S(DF_{\text{step}}) + 0.15 \cdot S(RE_{\text{GAP}})$$
3. **Pillar 3 — Bilateral Symmetry ($S_{\text{symmetry}}$)**:
   $$S_{\text{symmetry}} = 0.50 \cdot S(B_L) + 0.25 \cdot S(\Delta t_{c,LR}) + 0.25 \cdot S(\Delta |AI_{\text{GCT}}|)$$
4. **Pillar 4 — Cardiovascular & Neuromuscular Durability ($S_{\text{durability}}$)**:
   $$S_{\text{durability}} = 0.45 \cdot S(\text{BFDI}) + 0.40 \cdot S(Pa:Hr\%) + 0.15 \cdot S(Pw:Hr\%)$$
5. **Overall Biomechanical Health Score ($S_{\text{overall}}$)**:
   $$S_{\text{overall}} = \text{round}\Big(0.28 \cdot S_{\text{spring}} + 0.27 \cdot S_{\text{economy}} + 0.20 \cdot S_{\text{symmetry}} + 0.25 \cdot S_{\text{durability}}\Big)$$

---

### 5.5 Worked Numerical Verification Table (`24915433799.zip` + Default Reference Profile)

- **Default Reference Profile**: $m = 91.0\text{ kg}$, $H = 1.72\text{ m}$, $L_0 = 0.80\text{ m}$ ($\alpha_{L_0} = \sqrt{0.85/0.80} = 1.0308$, $\beta_{L_0} = \sqrt{0.80/0.85} = 0.9701$), $\text{HR}_{\text{rest}} = 40\text{ bpm}$, $\text{LTHR} = 165\text{ bpm}$, $\text{HR}_{\text{max}} = 180\text{ bpm}$, $\text{Pace}_{\text{LT}} = 4\text{:}35\text{/km}$ ($275\text{ s/km}$, $v_{\text{LT}} = 3.6364\text{ m/s}$), $P_{\text{LT,Garmin}} = 1.32 \times 91.0 \times 3.6364 = 436.8\text{ W}$.
- **Session Observed Mean Speed**: $\overline{v} = 3.1746\text{ m/s}$ ($5\text{:}15\text{/km}$).

| Metric | Observed (`24915433799`) | Target (`long_run` — Auto-Detected) | Status (`long_run`) | Target (`easy_aerobic`) | Target (`marathon_steady`) | Target (`tempo_threshold`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Pace / GAP** | `5:15 /km` ($3.17\text{ m/s}$) | `5:02 – 5:44 /km` ($2.91\text{–}3.31\text{ m/s}$) | **Optimal** | `5:12 – 5:53 /km` | `4:46 – 5:12 /km` | `4:24 – 4:46 /km` |
| **Heart Rate** | `153.6 bpm` | `129 – 149 bpm` (`Monitor`: `149–154 bpm`) | **Monitor** | `125 – 142 bpm` | `142 – 157 bpm` | `157 – 168 bpm` |
| **Running Power** | `395.6 W` ($4.35\text{ W/kg}$) | `349 – 402 W` ($3.84\text{–}4.42\text{ W/kg}$) | **Optimal** | `336 – 384 W` | `384 – 419 W` | `419 – 454 W` |
| **Running Effectiveness ($RE_{\text{GAP}}$)** | `0.75 kg/N` | `>= 0.73 kg/N` *(Garmin sensor)* | **Optimal** | `>= 0.73 kg/N` | `>= 0.74 kg/N` | `>= 0.75 kg/N` |
| **Specific Mech. Cost ($C_{\text{mech}}$)** | `1.37 J/kg/m` | `<= 1.40 J/kg/m` | **Optimal** | `<= 1.40 J/kg/m` | `<= 1.38 J/kg/m` | `<= 1.36 J/kg/m` |
| **Cadence ($\text{SPM}$) @ $v=3.17\text{ m/s}$** | `178.4 spm` | `172.9 – 189.9 spm` ($\text{SPM}_{\text{ref}} = 177.9$) | **Optimal** | `172.9 – 189.9 spm` | `174.4 – 191.4 spm` | `175.9 – 192.9 spm` |
| **Step Length ($L_{\text{step}}$) @ $v=3.17\text{ m/s}$** | `1.07 m` | `0.98 – 1.12 m` ($L_{\text{ref}} = 1.07\text{ m}$) | **Optimal** | `0.98 – 1.12 m` | `0.98 – 1.11 m` | `0.97 – 1.10 m` |
| **Ground Contact Time ($t_c$)** | `259.7 ms` | `<= 255.4 ms` ($t_{c,\text{ref}} = 241.4\text{ ms}$) | **Monitor** | `<= 253.4 ms` | `<= 251.4 ms` | `<= 249.4 ms` |
| **Flight Time ($t_f$)** | `76.9 ms` | `>= 62.0 ms` (`Monitor`: `45–62 ms`) | **Optimal** | `>= 60.0 ms` | `>= 75.0 ms` | `>= 88.0 ms` |
| **Step Duty Factor ($DF_{\text{step}}$)** | `77.2 %` | `60.0 – 76.5 %` (`Monitor`: `76.5–80.5%`) | **Monitor** | `60.0 – 76.0 %` | `58.0 – 74.0 %` | `56.0 – 72.0 %` |
| **Leg Stiffness ($k_{\text{leg}}$)** | `10.81 kN/m` | `10.47 – 17.75 kN/m` (`Monitor`: `9.10–10.47`) | **Optimal** | `10.47 – 17.29 kN/m` | `11.38 – 19.11 kN/m` | `12.29 – 20.48 kN/m` |
| **Norm. Leg Stiffness ($\tilde{k}_{\text{leg}}$)** | `0.119 kN/m/kg` | `0.115 – 0.195 kN/m/kg` | **Optimal** | `0.115 – 0.190` | `0.125 – 0.210` | `0.135 – 0.225` |
| **Vertical Stiffness ($k_{\text{vert}}$)** | `33.98 kN/m` | `26.39 – 41.86 kN/m` | **Optimal** | `25.48 – 40.95 kN/m` | `28.21 – 44.59 kN/m` | `30.94 – 47.32 kN/m` |
| **Vertical Oscillation ($\Delta y$)** | `7.40 cm` | `5.8 – 8.7 cm` | **Optimal** | `5.8 – 8.7 cm` | `5.8 – 8.5 cm` | `5.6 – 8.3 cm` |
| **Vertical Ratio ($\text{VR}$)** | `6.72 %` | `<= 8.3 %` (`Monitor`: `8.3–9.7%`) | **Optimal** | `<= 8.4 %` | `<= 7.9 %` | `<= 7.5 %` |
| **Overstriding Risk ($\text{ORI}$)** | `12.4 / 100` | `< 25.0` (`Monitor`: `25–50`) | **Optimal** | `< 25.0` | `< 25.0` | `< 25.0` |
| **GCT Balance ($B_L / B_R$)** | `49.3% / 50.7%` | `49.2% – 50.8%` | **Optimal** | `49.2% – 50.8%` | `49.2% – 50.8%` | `49.2% – 50.8%` |
| **Aerobic Decoupling ($Pa:Hr$)** | `4.20 %` | `<= 5.0 %` (`Monitor`: `5.0–7.5%`) | **Optimal** | `<= 3.5 %` | `<= 3.8 %` | `<= 3.5 %` |
| **Biomechanical Fatigue ($\text{BFDI}$)** | `0.9 / 100` | `< 25.0` (`Monitor`: `25–48`) | **Optimal** | `< 20.0` | `< 20.0` | `< 18.0` |

*(Note how calibrating for the runner's $91.0\text{ kg}$ mass, $0.80\text{ m}$ leg length, Garmin Native Power sensor, and `long_run` training type resolves the false-positive warnings from v1.0: $k_{\text{leg}} = 10.81\text{ kN/m}$ is above the $10.47\text{ kN/m}$ Long-Run optimal floor, $\text{ORI}$ drops from $27.3$ to $12.4$ once $DF_{\text{step}}$ and $\text{SPM}_{\text{ref}}$ are calibrated, $RE_{\text{GAP}} = 0.75\text{ kg/N}$ is recognized as `Optimal` for Garmin Native Power, and $Pa:Hr = 4.20\%$ is `Optimal` for a $28.9\text{ km}$ Long Run while $\text{HR} = 153.6\text{ bpm}$ and $t_c = 259.7\text{ ms}$ are accurately highlighted in `Monitor`!).*

---

### 5.6 Tier 4 (`Chart 7B`) 18-Column Header Tooltip Specifications (`en` & `it`)

Every column header of **Chart 7B (`Per-Kilometer / Per-Lap Biomechanical Heatmap Table`)** must display an interactive scientific popover/tooltip structured into **3 mandatory sections**:
1. **What It Is (`Cos'è`)**
2. **Running Impact (`Impatto sulla Corsa`)**
3. **Your Dynamic Target (`Il Tuo Target Dinamico` — live-interpolated from Active Profile $\mathcal{P}$ and Run Type $RT$)**

#### Column 1: `Split #` (`en`: `Split #` | `it`: `Split #`)
- **1. What It Is**:
  - `en`: *"Sequential index of the 1 km split or manual/programmed workout lap."*
  - `it`: *"Indice progressivo del chilometro (split da 1 km) o del lap registrato durante l'allenamento."*
- **2. Running Impact**:
  - `en`: *"Allows you to track longitudinal progression and pinpoint the exact kilometer where pacing, terrain grade, or neuromuscular fatigue altered your mechanics."*
  - `it`: *"Permette di seguire l'evoluzione longitudinale della sessione e individuare il chilometro esatto in cui ritmo, pendenza o fatica neuromuscolare hanno modificato la biomeccanica."*
- **3. Dynamic Target Template**:
  - `en`: *"Session Structure: {N} total splits ({RunTypeLabel}). Compare Early Run (T1: Splits 1–{T1_end}) vs. Late Run (T3: Splits {T3_start}–{N})."*
  - `it`: *"Struttura Sessione: {N} split totali ({RunTypeLabel}). Confronta Inizio Corsa (T1: Split 1–{T1_end}) vs. Fine Corsa (T3: Split {T3_start}–{N})."*

#### Column 2: `Distance` (`en`: `Distance` | `it`: `Distanza`)
- **1. What It Is**:
  - `en`: *"Active horizontal ground distance covered during the split or lap, in kilometers (km)."*
  - `it`: *"Distanza orizzontale attiva percorsa durante lo split o il lap, espressa in chilometri (km)."*
- **2. Running Impact**:
  - `en`: *"Identifies standard 1.00 km auto-splits versus partial final splits or variable-distance interval bouts."*
  - `it`: *"Distingue gli split standard da 1,00 km dalle frazioni finali parziali o dalle ripetute a distanza variabile."*
- **3. Dynamic Target Template**:
  - `en`: *"Standard Auto-Split: 1.00 km (Total Session Distance: {TotalDistanceKm} km — {RunTypeLabel})."*
  - `it`: *"Auto-Split Standard: 1,00 km (Distanza Totale Sessione: {TotalDistanceKm} km — {RunTypeLabel})."*

#### Column 3: `Pace` (`en`: `Pace` | `it`: `Passo`)
- **1. What It Is**:
  - `en`: *"Actual GPS ground running pace in minutes and seconds per kilometer (min/km), inversely proportional to horizontal speed ($1000 / v$)."*
  - `it`: *"Passo reale di corsa al suolo in minuti e secondi al chilometro (min/km), inversamente proporzionale alla velocità orizzontale ($1000 / v$)."*
- **2. Running Impact**:
  - `en`: *"Primary measure of external running speed; strongly influenced by uphill/downhill gradients and wind."*
  - `it`: *"Misura primaria della velocità esterna di corsa; è fortemente influenzata dalle pendenze (salite/discese) e dal vento."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal for {ProfileName} ({RunTypeLabel}, LT {PaceLT}/km): {PaceOptFast} – {PaceOptSlow} /km."*
  - `it`: *"Ottimale per {ProfileName} ({RunTypeLabel}, Soglia {PaceLT}/km): {PaceOptFast} – {PaceOptSlow} /km."*

#### Column 4: `GAP` (`en`: `GAP` | `it`: `GAP (Passo Pendenza)`)
- **1. What It Is**:
  - `en`: *"Grade-Adjusted Pace (min/km) computed via the Minetti (2002) metabolic energy cost polynomial $C_r(i)$: the equivalent flat-road pace requiring the same metabolic energy expenditure."*
  - `it`: *"Passo Regolato per la Pendenza (min/km) calcolato con il modello metabolico di Minetti (2002) $C_r(i)$: indica il passo equivalente in pianura a parità di costo energetico."*
- **2. Running Impact**:
  - `en`: *"Neutralizes hills so you can judge true physiological pacing discipline across climbs and descents without terrain bias."*
  - `it`: *"Neutralizza l'effetto di salite e discese per valutare la reale regolarità dello sforzo metabolico su percorsi ondulati."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal GAP for {ProfileName} ({RunTypeLabel}, {IF_min_pct}%–{IF_max_pct}% v_LT): {PaceOptFast} – {PaceOptSlow} /km."*
  - `it`: *"GAP Ottimale per {ProfileName} ({RunTypeLabel}, {IF_min_pct}%–{IF_max_pct}% v_LT): {PaceOptFast} – {PaceOptSlow} /km."*

#### Column 5: `Grade (%)` (`en`: `Grade (%)` | `it`: `Pendenza (%)`)
- **1. What It Is**:
  - `en`: *"Mean terrain slope $g = (\Delta\text{altitude} / \Delta\text{distance}) \times 100$ over the split (+% uphill, -% downhill)."*
  - `it`: *"Pendenza media del terreno $g = (\Delta\text{quota} / \Delta\text{distanza}) \times 100$ nello split (+% salita, -% discesa)."*
- **2. Running Impact**:
  - `en`: *"Uphill grades naturally shorten step length, increase duty factor, and raise metabolic power; steep downhills increase eccentric braking peak forces ($F_{\max}$)."*
  - `it`: *"La salita accorcia naturalmente la falcata, aumenta il duty factor e il costo metabolico; la discesa accentua le forze eccentriche di frenata ($F_{\max}$)."*
- **3. Dynamic Target Template**:
  - `en`: *"Terrain Context: Flat [-1.0%, +1.0%], Rolling [±1.0% to ±3.0%], Hilly [> ±3.0%]. Used to normalize GAP and BFDI."*
  - `it`: *"Contesto Terreno: Pianura [-1,0%, +1,0%], Ondulato [±1,0% a ±3,0%], Collinare [> ±3,0%]. Usato per normalizzare GAP e BFDI."*

#### Column 6: `HR (bpm)` (`en`: `HR (bpm)` | `it`: `FC (bpm)`)
- **1. What It Is**:
  - `en`: *"Mean cardiac contraction frequency in beats per minute (bpm) during the split."*
  - `it`: *"Frequenza cardiaca media in battiti al minuto (bpm) registrata durante lo split."*
- **2. Running Impact**:
  - `en`: *"Reflects internal cardiovascular strain. Progressive upward drift at constant GAP indicates dehydration or slow-twitch glycogen depletion."*
  - `it`: *"Riflette il carico cardiovascolare interno. Una deriva verso l'alto a parità di GAP segnala disidratazione o deplezione di glicogeno nelle fibre lente."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal HR for {ProfileName} ({RunTypeLabel}, {HR_min_pct}%–{HR_max_pct}% LTHR {LTHR} bpm): {HROptMin} – {HROptMax} bpm."*
  - `it`: *"FC Ottimale per {ProfileName} ({RunTypeLabel}, {HR_min_pct}%–{HR_max_pct}% SAN {LTHR} bpm): {HROptMin} – {HROptMax} bpm."*

#### Column 7: `Power (W)` (`en`: `Power (W)` | `it`: `Potenza (W)`)
- **1. What It Is**:
  - `en`: *"External mechanical running power output in Watts (W), integrating horizontal propulsion, vertical oscillation work, and grade potential energy."*
  - `it`: *"Potenza meccanica esterna di corsa in Watt (W), che integra propulsione orizzontale, lavoro verticale contro la gravità e dislivello."*
- **2. Running Impact**:
  - `en`: *"Provides an instantaneous measure of mechanical output with zero physiological lag on hills or surges."*
  - `it`: *"Fornisce una misura istantanea del lavoro meccanico erogato senza il ritardo fisiologico tipico della frequenza cardiaca."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal Power for {ProfileName} ({MassKg} kg, {RunTypeLabel}): {PowerOptMin} – {PowerOptMax} W ({WkgOptMin} – {WkgOptMax} W/kg)."*
  - `it`: *"Potenza Ottimale per {ProfileName} ({MassKg} kg, {RunTypeLabel}): {PowerOptMin} – {PowerOptMax} W ({WkgOptMin} – {WkgOptMax} W/kg)."*

#### Column 8: `RE (kg/N)` (`en`: `RE (kg/N)` | `it`: `RE (kg/N)`)
- **1. What It Is**:
  - `en`: *"Grade-Adjusted Running Effectiveness $RE_{\text{GAP}} = (m \cdot v_{\text{GAP}}) / P$ in kg/N (m/s of grade-adjusted speed generated per W/kg of power)."*
  - `it`: *"Running Effectiveness corretta per la pendenza $RE_{\text{GAP}} = (m \cdot v_{\text{GAP}}) / P$ in kg/N (m/s di velocità generati per ogni W/kg di potenza)."*
- **2. Running Impact**:
  - `en`: *"Quantifies how efficiently your biomechanics convert mechanical Watts into forward speed. Higher RE means less wasted vertical or braking work."*
  - `it`: *"Quantifica l'efficienza con cui la tua biomeccanica converte i Watt meccanici in velocità di avanzamento. Più è alta, minore è l'energia sprecata."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal RE for {ProfileName} ({SensorPowerType}, {MassKg} kg, {RunTypeLabel}): >= {REOptMin} kg/N (Monitor: {REWarnMin} – {REOptMin} kg/N)."*
  - `it`: *"RE Ottimale per {ProfileName} ({SensorPowerType}, {MassKg} kg, {RunTypeLabel}): >= {REOptMin} kg/N (Monitorare: {REWarnMin} – {REOptMin} kg/N)."*

#### Column 9: `Cadence (spm)` (`en`: `Cadence (spm)` | `it`: `Cadenza (pam)`)
- **1. What It Is**:
  - `en`: *"Total step rate of both feet in steps per minute (spm)."*
  - `it`: *"Frequenza totale dei passi di entrambi i piedi in passi al minuto (pam / spm)."*
- **2. Running Impact**:
  - `en`: *"Higher cadence closer to your leg-length natural frequency places foot strike closer to your Center of Mass, reducing braking impulse and peak joint loading."*
  - `it`: *"Una cadenza adeguata alla lunghezza dell'arto avvicina l'appoggio al baricentro, riducendo l'impulso frenante e i carichi articolari su ginocchia e tibie."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal Cadence for {ProfileName} (L0={L0_cm} cm, {RunTypeLabel} @ {SplitPace}/km): {CadOptMin} – {CadOptMax} spm (Ref: {CadRef} spm)."*
  - `it`: *"Cadenza Ottimale per {ProfileName} (L0={L0_cm} cm, {RunTypeLabel} @ {SplitPace}/km): {CadOptMin} – {CadOptMax} pam (Rif: {CadRef} pam)."*

#### Column 10: `Step Length (m)` (`en`: `Step Length (m)` | `it`: `Lunghezza Passo (m)`)
- **1. What It Is**:
  - `en`: *"Horizontal distance covered from one foot strike to the opposite foot strike in meters ($L_{\text{step}} = 60 \cdot v / \text{SPM}$)."*
  - `it`: *"Distanza orizzontale coperta tra l'appoggio di un piede e il successivo appoggio del piede opposto in metri ($L_{\text{step}} = 60 \cdot v / \text{SPM}$)."*
- **2. Running Impact**:
  - `en`: *"Step length should grow via backward hip extension push-off, not by reaching the front foot ahead of the pelvis (overstriding)."*
  - `it`: *"L'ampiezza del passo deve nascere dalla spinta posteriore dell'anca, non allungando il piede davanti al bacino in fase di atterraggio (overstriding)."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal Step Length for {ProfileName} (L0={L0_cm} cm, {RunTypeLabel} @ {SplitPace}/km): {StepOptMin} – {StepOptMax} m (Ref: {StepRef} m)."*
  - `it`: *"Lunghezza Passo Ottimale per {ProfileName} (L0={L0_cm} cm, {RunTypeLabel} @ {SplitPace}/km): {StepOptMin} – {StepOptMax} m (Rif: {StepRef} m)."*

#### Column 11: `GCT (ms)` (`en`: `GCT (ms)` | `it`: `TCS / GCT (ms)`)
- **1. What It Is**:
  - `en`: *"Ground Contact Time ($t_c$) in milliseconds (ms): duration each foot remains in contact with the ground per step."*
  - `it`: *"Tempo di Contatto al Suolo ($t_c$) in millisecondi (ms): durata della fase di appoggio di ciascun piede ad ogni passo."*
- **2. Running Impact**:
  - `en`: *"Shorter GCT reflects crisp ankle stiffness and fast stretch-shortening recoil; rising GCT late in a run signals neuromuscular fatigue."*
  - `it`: *"Un TCS ridotto indica un'ottima reattività elastica della caviglia; un suo aumento nel finale di corsa è il primo segnale di affaticamento neuromuscolare."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal GCT for {ProfileName} (L0={L0_cm} cm, {RunTypeLabel} @ {SplitPace}/km): <= {GCTOptMax} ms (Monitor: {GCTOptMax} – {GCTWarnMax} ms)."*
  - `it`: *"TCS Ottimale per {ProfileName} (L0={L0_cm} cm, {RunTypeLabel} @ {SplitPace}/km): <= {GCTOptMax} ms (Monitorare: {GCTOptMax} – {GCTWarnMax} ms)."*

#### Column 12: `Flight Time (ms)` (`en`: `Flight Time (ms)` | `it`: `Tempo di Volo (ms)`)
- **1. What It Is**:
  - `en`: *"Aerial phase duration ($t_f = T_{\text{step}} - t_c$) in milliseconds (ms) where neither foot touches the ground."*
  - `it`: *"Durata della fase aerea ($t_f = T_{\text{step}} - t_c$) in millisecondi (ms) tra lo stacco di un piede e l'atterraggio dell'altro."*
- **2. Running Impact**:
  - `en`: *"Sustained horizontal flight time comes from effective elastic recoil of the Achilles and plantar fascia rather than muscular effort."*
  - `it`: *"Un buon tempo di volo orizzontale deriva dalla restituzione gratuita di energia elastica del tendine d'Achille anziché da lavoro muscolare extra."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal Flight Time for {ProfileName} ({RunTypeLabel}): >= {FlightOptMin} ms (Monitor: {FlightWarnMin} – {FlightOptMin} ms)."*
  - `it`: *"Tempo di Volo Ottimale per {ProfileName} ({RunTypeLabel}): >= {FlightOptMin} ms (Monitorare: {FlightWarnMin} – {FlightOptMin} ms)."*

#### Column 13: `Duty Factor (%)` (`en`: `Duty Factor (%)` | `it`: `Duty Factor (%)`)
- **1. What It Is**:
  - `en`: *"Step Duty Factor $DF_{\text{step}} = (t_c / T_{\text{step}}) \times 100$: percentage of each step cycle spent on the ground versus in the air."*
  - `it`: *"Step Duty Factor $DF_{\text{step}} = (t_c / T_{\text{step}}) \times 100$: percentuale della durata del passo trascorsa a contatto col suolo rispetto alla fase di volo."*
- **2. Running Impact**:
  - `en`: *"Lower Duty Factor indicates an elastic, spring-like gait; values creeping above 78–80% indicate a heavy, ground-bound 'shuffling' stride."*
  - `it`: *"Un Duty Factor contenuto indica una corsa elastica e reattiva; valori oltre il 78–80% segnalano una corsa 'seduta' e schiacciata a terra."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal Duty Factor for {ProfileName} ({RunTypeLabel}): <= {DFOptMax}% (Monitor: {DFOptMax}% – {DFWarnMax}%)."*
  - `it`: *"Duty Factor Ottimale per {ProfileName} ({RunTypeLabel}): <= {DFOptMax}% (Monitorare: {DFOptMax}% – {DFWarnMax}%)."*

#### Column 14: `Vert. Osc. (cm)` (`en`: `Vert. Osc. (cm)` | `it`: `Osc. Vert. (cm)`)
- **1. What It Is**:
  - `en`: *"Vertical Oscillation ($\Delta y$) in centimeters (cm): peak-to-trough vertical bounce of your Center of Mass on each step."*
  - `it`: *"Oscillazione Verticale ($\Delta y$) in centimetri (cm): escursione verticale del Centro di Massa ad ogni passo."*
- **2. Running Impact**:
  - `en`: *"Some vertical motion is needed to load the leg spring, but excessive bounce wastes oxygen fighting gravity and amplifies landing shock."*
  - `it`: *"Una minima escursione carica la molla dell'arto, ma un rimbalzo eccessivo spreca ossigeno contro la gravità e aumenta i picchi d'impatto."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal Vert. Osc. for {ProfileName} (L0={L0_cm} cm, {RunTypeLabel}): 5.8 – {VOOptMax} cm (Monitor: {VOOptMax} – {VOWarnMax} cm)."*
  - `it`: *"Osc. Vert. Ottimale per {ProfileName} (L0={L0_cm} cm, {RunTypeLabel}): 5,8 – {VOOptMax} cm (Monitorare: {VOOptMax} – {VOWarnMax} cm)."*

#### Column 15: `Vert. Ratio (%)` (`en`: `Vert. Ratio (%)` | `it`: `Rapporto Vert. (%)`)
- **1. What It Is**:
  - `en`: *"Vertical Ratio $\text{VR} = (\Delta y / L_{\text{step}}) \times 100$: vertical bounce expressed as a percentage of horizontal step length."*
  - `it`: *"Rapporto Verticale $\text{VR} = (\Delta y / L_{\text{step}}) \times 100$: rapporto percentuale tra oscillazione verticale e lunghezza del passo."*
- **2. Running Impact**:
  - `en`: *"Direct index of geometric propulsion economy: lower VR means a higher fraction of your effort propels you forward rather than upward."*
  - `it`: *"Indice diretto dell'economia geometrica di corsa: più è basso, maggiore è la quota di energia indirizzata in avanti anziché verso l'alto."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal Vert. Ratio for {ProfileName} ({RunTypeLabel}): <= {VROptMax}% (Monitor: {VROptMax}% – {VRWarnMax}%)."*
  - `it`: *"Rapporto Vert. Ottimale per {ProfileName} ({RunTypeLabel}): <= {VROptMax}% (Monitorare: {VROptMax}% – {VRWarnMax}%)."*

#### Column 16: `GCT Balance (L/R %)` (`en`: `GCT Balance (L/R %)` | `it`: `Bilanc. TCS (S/D %)`)
- **1. What It Is**:
  - `en`: *"Left vs. Right Ground Contact Time distribution ($B_L\% / B_R\%$), where 50.0% / 50.0% represents perfect bilateral symmetry."*
  - `it`: *"Ripartizione percentuale del Tempo di Contatto al Suolo tra piede Sinistro e Destro ($B_L\% / B_R\%$), dove 50,0% / 50,0% indica simmetria perfetta."*
- **2. Running Impact**:
  - `en`: *"Deviations > 0.8% (or progressive drift under fatigue) reveal unilateral hip abductor weakness, ankle stiffness deficit, or antalgic compensation."*
  - `it`: *"Scostamenti > 0,8% (o una deriva progressiva con la fatica) rivelano asimmetrie di stabilità dell'anca, spinta della caviglia o compensi antalgici."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal Symmetry for {ProfileName}: 49.2% – 50.8% Left (Monitor: 48.2%–49.2% or 50.8%–51.8%)."*
  - `it`: *"Simmetria Ottimale per {ProfileName}: 49,2% – 50,8% Sin (Monitorare: 48,2%–49,2% o 50,8%–51,8%)."*

#### Column 17: `Leg Stiffness k_leg (kN/m)` (`en`: `Leg Stiffness k_leg (kN/m)` | `it`: `Rigidezza k_leg (kN/m)`)
- **1. What It Is**:
  - `en`: *"Morin (2005) Leg Spring Stiffness $k_{\text{leg}} = F_{\max} / \Delta L$ in kN/m: mechanical resistance of your lower limb to compression during stance."*
  - `it`: *"Rigidezza della molla dell'arto inferiore $k_{\text{leg}} = F_{\max} / \Delta L$ (Morin, 2005) in kN/m: resistenza meccanica della gamba alla compressione in appoggio."*
- **2. Running Impact**:
  - `en`: *"Higher stiffness scaled to your body mass ($m$) enables rapid elastic energy storage and return in the Achilles/soleus complex, lowering oxygen cost."*
  - `it`: *"Una rigidezza adeguata alla tua massa corporea ($m$) massimizza il ritorno elastico gratuito del complesso soleo-Achilleo, riducendo il consumo di ossigeno."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal k_leg for {ProfileName} ({MassKg} kg, L0={L0_cm} cm, {RunTypeLabel}): {KlegOptMin} – {KlegOptMax} kN/m ({NormKlegMin}–{NormKlegMax} kN/m/kg)."*
  - `it`: *"k_leg Ottimale per {ProfileName} ({MassKg} kg, L0={L0_cm} cm, {RunTypeLabel}): {KlegOptMin} – {KlegOptMax} kN/m ({NormKlegMin}–{NormKlegMax} kN/m/kg)."*

#### Column 18: `ORI` (`en`: `ORI` | `it`: `ORI (Overstriding)`)
- **1. What It Is**:
  - `en`: *"Overstriding Risk Index (0–100 composite score) combining cadence deficit, leg-normalized step reach ($L_{\text{step}}/L_0$), and stance duty factor excess."*
  - `it`: *"Indice di Rischio Overstriding (punteggio 0–100) che combina deficit di cadenza, ampiezza del passo rispetto alla gamba ($L_{\text{step}}/L_0$) ed eccesso di duty factor."*
- **2. Running Impact**:
  - `en`: *"Scores > 25 warn that your foot is landing ahead of your hips, creating a braking shockwave through the tibia and knee on every step."*
  - `it`: *"Valori > 25 indicano che il piede atterra troppo avanti rispetto al bacino, generando un impulso frenante su tibia e ginocchio ad ogni appoggio."*
- **3. Dynamic Target Template**:
  - `en`: *"Optimal ORI for {ProfileName} (L0={L0_cm} cm, {RunTypeLabel}): < 25 (Monitor: 25 – 50; Action Needed: > 50)."*
  - `it`: *"ORI Ottimale per {ProfileName} (L0={L0_cm} cm, {RunTypeLabel}): < 25 (Monitorare: 25 – 50; Intervento: > 50)."*

---

### 5.7 Bilingual (`en` / `it`) Scientific & Coaching Terminology Glossary

To guarantee clinical accuracy across the bilingual UI switcher (`en` | `it`), all domain terms, pillars, charts, status badges, and Virtual Coach prescriptions must use the following canonical translations:

#### A. Status Badges, Pillars & Core UI Labels
| Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `status_optimal` | `Optimal` | `Ottimale` |
| `status_monitor` | `Monitor` | `Monitorare` |
| `status_action_needed` | `Action Needed` | `Intervento Richiesto` |
| `pillar_overall` | `Overall Biomechanical Health` | `Salute Biomeccanica Globale` |
| `pillar_spring` | `Spring-Mass Elasticity` | `Elasticità Massa-Molla` |
| `pillar_economy` | `Gait & Propulsion Economy` | `Economia di Passo e Propulsione` |
| `pillar_symmetry` | `Bilateral Symmetry` | `Simmetria Bilaterale` |
| `pillar_durability` | `Cardiovascular & Neuromuscular Durability` | `Tenuta Cardiovascolare e Neuromuscolare` |
| `run_type_selector_label` | `Session Run Type` | `Tipologia Allenamento` |
| `run_type_auto_badge` | `Auto-Detected` | `Rilevato Automaticamente` |
| `run_type_manual_badge` | `Manual Override` | `Selezionato Manualmente` |

#### B. Tier 2 — 7 Visual Chart Titles & Subtitles (`en` / `it`)
| Chart # | English Title (`en`) | Italian Title (`it`) |
| :--- | :--- | :--- |
| **Chart 1** | `Multi-Stream Synchronized Time-Series Explorer` | `Esploratore Serie Temporali Sincronizzate Multi-Traccia` |
| **Chart 2** | `Spring-Mass Mechanics & Stiffness Quadrant (k_leg vs. GCT)` | `Quadrante Meccanica Massa-Molla e Rigidezza (k_leg vs. TCS)` |
| **Chart 3** | `Gait Phase, Duty Factor Ribbon & Overstriding Trend` | `Fasi del Passo, Duty Factor e Trend Overstriding (ORI)` |
| **Chart 4** | `Left / Right GCT Balance Gauge & Longitudinal Drift` | `Simmetria Bilaterale TCS (S/D) e Deriva Longitudinale` |
| **Chart 5** | `Aerobic Decoupling & Efficiency Factor (EF) Split Regression` | `Disaccoppiamento Aerobico e Regressione Efficiency Factor (EF)` |
| **Chart 6** | `Speed-Stratified Biomechanical Profile (Pace Buckets)` | `Profilo Biomeccanico Stratificato per Velocità (Fasce di Passo)` |
| **Chart 7A** | `Biomechanical Fatigue Drift Radar (Early T1 vs. Late T3)` | `Radar Deriva Biomeccanica da Fatica (Inizio T1 vs. Fine T3)` |
| **Chart 7B** | `Per-Kilometer / Per-Lap Biomechanical Heatmap Table` | `Tabella Heatmap Biomeccanica per Chilometro / Lap` |

#### C. Tier 3 — Virtual Running Coach 5 Rules in Italian (`it`) (Matching §4.2 `en`)
- **Rule 1 (`it`) — Overstriding e Meccanica Frenante (`Overstriding & Braking Mechanics`)**:
  - **1. Diagnosi Biomeccanica**: *"La lunghezza del passo è eccessiva rispetto al ritmo attuale e alla lunghezza del tuo arto inferiore ($L_0$), mentre la cadenza è inferiore al target ottimale. Il piede atterra troppo avanti rispetto al baricentro (bacino), generando ad ogni appoggio un impulso frenante che prolunga il Tempo di Contatto al Suolo e sovraccarica tibie, articolazione femoro-rotulea e ischiocrurali."*
  - **2. Cue Mentali in Corsa**:
    - *"Poggia i piedi **sotto il bacino**, non davanti al petto."*
    - *"Pensa a **tocchi rapidi e leggeri** come se corressi su carboni ardenti."*
    - *"Guida l'avanzamento dalle **caviglie e dallo sterno**, lasciando che il piede tocchi terra dietro la linea del ginocchio."*
  - **3. Esercizi Correttivi e Forza**:
    - **Progressione Cadenza +5% con Metronomo**: Aumenta la cadenza del $+5\%$ ($\sim +8\text{ pam}$) a parità di passo per $3 \times 3\text{ min}$ durante le corse lente.
    - **Wall Lean / Partenze in Caduta** ($4 \times 20\text{ m}$): Inizia la propulsione dalla dorsiflessione di caviglia senza allungare la gamba in avanti.
    - **Fast-Leg / Griffé a Ginocchio Basso** ($3 \times 30\text{ m}$): Richiama attivamente il piede all'indietro prima del contatto al suolo.
- **Rule 2 (`it`) — Eccessiva Oscillazione Verticale e Rapporto Verticale Elevato (`Excessive Vertical Bounce & Poor Vertical Ratio`)**:
  - **1. Diagnosi Biomeccanica**: *"Stai spendendo troppa energia metabolica per spingere il corpo **verso l'alto** contro la gravità anziché **in avanti**. L'elevata oscillazione verticale aumenta le forze di picco all'impatto ($F_{\max}$) su tibia e fascia plantare senza incrementare la velocità orizzontale."*
  - **2. Cue Mentali in Corsa**:
    - *"Immagina di correre sotto un **soffitto basso a soli $2\text{ cm}$ dalla testa**—scivola in avanti senza sfiorarlo."*
    - *"Mantieni lo **sguardo all'orizzonte** e immagina il bacino scorrere su due binari paralleli al suolo."*
    - *"Spingi l'asfalto **dietro di te** in fase di stacco anziché saltare verso l'alto."*
  - **3. Esercizi Correttivi e Forza**:
    - **Pogo Hops a Bassa Ampiezza** ($3 \times 20\text{ s}$): Contatti rapidi e rigidi di caviglia con minimo piegamento del ginocchio e proiezione orizzontale.
    - **Ponte Glutei Monopodalico** ($3 \times 12$/lato): Rinforza l'estensione d'anca della catena posteriore per spingere in avanti anziché rimbalzare coi polpacci.
- **Rule 3 (`it`) — Molla dell'Arto Cedevole in Appoggio (`Compliant / Collapsing Mid-Stance Leg Spring`)**:
  - **1. Diagnosi Biomeccanica**: *"Durante la fase di appoggio (o nell'ultimo terzo della corsa), la molla dell'arto inferiore cede eccessivamente sotto il carico corporeo ($m$)—il Tempo di Contatto al Suolo ($t_c$) sale mentre il Tempo di Volo ($t_f$) si riduce. Caviglia e ginocchio flettono troppo a metà appoggio, costringendo i muscoli a consumare più ossigeno per risollevarti."*
  - **2. Cue Mentali in Corsa**:
    - *"Pre-attiva la caviglia **un istante prima di toccare terra** (dorsiflessione attiva)."*
    - *"Pensa a **rimbalzare via dall'asfalto**—resta a terra il minor tempo possibile senza saltare in alto."*
    - *"Resta alto col bacino a metà appoggio; non lasciarti 'sedere' sull'anca."*
  - **3. Esercizi Correttivi e Forza**:
    - **Ankling & Pogo Jumps a Doppio Contatto** ($3 \times 15\text{ rip}$): Allena il riflesso di stiramento-accorciamento (SSC) del complesso soleo-gastrocnemio-Achille.
    - **Calf Raise Pesanti a Ginocchio Flesso (Soleo) e Teso** ($3 \times 8\text{–}10\text{ rip}$ con $3\text{s}$ eccentrica): Il soleo sostiene fino a $6\text{–}8\times$ il peso corporeo a metà appoggio e previene il collasso del TCS.
- **Rule 4 (`it`) — Asimmetria Bilaterale del Tempo di Contatto Sinistra/Destra (`Left / Right GCT Asymmetry`)**:
  - **1. Diagnosi Biomeccanica**: *"Il tuo piede **[Sinistro / Destro]** rimane a terra **$\Delta t_{c,LR}\text{ ms}$ più a lungo** ad ogni passo rispetto al controlaterale (o peggiora con la fatica). Il lato con maggior tempo di contatto presenta tipicamente minore stabilità degli abduttori d'anca (gluteo medio) o minore reattività elastica di caviglia, oppure compensa una rigidità sull'arto opposto."*
  - **2. Cue Mentali in Corsa**:
    - *"Ascolta il ritmo dei passi—rendi il suono dei due piedi **identico e simmetrico** (`tap-tap`, non `thud-tap`)."*
    - *"Sul lato più lento, concentrati su una **spinta finale rapida dell'alluce** e sul mantenere il bacino in bolla."*
    - *"Controlla l'oscillazione delle braccia: un movimento più compatto e ritmico del braccio opposto velocizza lo stacco del piede."*
  - **3. Esercizi Correttivi e Forza**:
    - **Hip Hitch / Controllo Caduta Pelvica su Gradino** ($3 \times 12$/lato): Rinforzo specifico eccentrico del gluteo medio in appoggio monopodalico.
    - **Stacco Rumeno Monopodalico (SL-RDL) & Calf Raise Unilaterali** ($3 \times 10$/lato): Riduce i deficit di forza ed elasticità tra arto sinistro e destro.
- **Rule 5 (`it`) — Elevata Deriva Cardiaca e Disaccoppiamento Aerobico (`High Cardiac Drift / Aerobic Decoupling`)**:
  - **1. Diagnosi Biomeccanica**: *"Nella seconda metà della sessione, la Frequenza Cardiaca è salita sensibilmente rispetto al Passo Regolato per la Pendenza (l'efficienza $\text{EF}$ è calata del $X\%$). L'apparato cardiovascolare ha dovuto aumentare i battiti per sostenere lo stesso output meccanico, segnale di affaticamento delle fibre lente di Tipo I e/o perdita di volume plasmatico per sudorazione."*
  - **2. Cue Mentali in Corsa**:
    - *"Parti nei primi $20\%$ della corsa $5\text{–}8\text{ sec/km}$ più prudente per preservare il glicogeno delle fibre lente."*
    - *"Idratati in modo proattivo nelle uscite $> 50\text{ min}$ (specialmente con temperatura $> 18^\circ\text{C}$)."*
    - *"Quando la FC sale nel finale, rilassa spalle, mandibola e mani e accorcia leggermente il passo."*
  - **3. Esercizi Correttivi e Adattamenti d'Allenamento**:
    - **Volume Aerobico in Zona 2 (Corsa Lenta / Lungo)**: Sviluppa la densità mitocondriale e capillare correndo sotto la prima soglia ventilatoria ($\text{LT}_1$) finché il disaccoppiamento resta $< 3,5\text{–}5,0\%$.
    - **Lunghi Progressivi**: Allena il mantenimento della rigidezza elastica ($k_{\text{leg}}$) negli ultimi $15\text{ min}$ del lungo.


---

## 6. Sprint 3 (v1.2) — Full 3-Zone (`Optimal` / `Monitor` / `Action Needed`) Threshold Transparency, Calibration Drivers & Bilingual Chart Reading Guides

### 6.1 Explicit 3-Zone Threshold Equations & Calibration Drivers for All Tier 1 KPIs & Pillars (`US-15`)

To give the runner 100% transparency into how every badge and score is determined, every **Health Pillar Gauge** (Overall + 4 Pillars) and every **Tier 1 KPI Card** (16 cards across Categories `1` to `4`) must expose a structured popover/tooltip containing:
1. **1. What It Is (`Cos'è`)** — Biomechanical/physiological definition and mathematical formula.
2. **2. Running Impact (`Impatto sulla Corsa`)** — Why it matters for metabolic economy and injury resilience.
3. **3. Complete 3-Zone Threshold Breakdown & Calibration Drivers (`Soglie Dinamiche a 3 Zone e Parametri Determinanti`)**:
   - 🟢 **`Optimal` / `Ottimale`**: Exact numerical range for the active runner and session.
   - 🟡 **`Monitor` / `Monitorare`**: Exact numerical transition range.
   - 🔴 **`Action Needed` / `Intervento Richiesto`**: Exact numerical critical threshold.
   - ⚙️ **`Calibration Drivers` / `Parametri Determinanti`**: Explicit list of the active `RunnerProfile` parameters ($m, H, L_0, \text{HR}_{\text{rest}}, \text{LTHR}, \text{HR}_{\text{max}}, v_{\text{LT}}$, Sensor Tier), `SessionRunType` ($RT$), and evaluation speed ($v$) that dynamically compute those boundaries.

#### 6.1.1 Newly Formalized 3-Zone Equations for `Peak vGRF` ($F_{\max}$) & `Stance Elastic Fraction` ($\text{SEF}\%$)

Previously, `Peak vGRF` and `Stance Elastic Fraction (SEF)` displayed only an `Optimal` badge without explicit 3-zone boundaries in their tooltips. Their canonical 3-zone equations are:

1. **Peak Vertical Ground Reaction Force ($F_{\max}$ in $\text{N}$ and $\text{BW}$)**:
   - Let $IF_{\text{mid}}(RT)$ be the midpoint Intensity Factor of the selected `SessionRunType` ($0.75$ for `recovery`, $0.83$ for `easy_aerobic`, $0.855$ for `long_run`, $0.92$ for `marathon_steady`, $1.00$ for `tempo_threshold`, $1.10$ for `interval_speed`), and $m g_0 = m \times 9.80665\text{ N}$:
     $$\text{BW}_{\text{opt,min}} = 1.75\text{ BW}, \qquad \text{BW}_{\text{opt,max}}(RT) = 2.45 + 0.10 \cdot IF_{\text{mid}}(RT)\text{ BW}$$
     $$\text{BW}_{\text{warn,min}} = 1.55\text{ BW}, \qquad \text{BW}_{\text{warn,max}}(RT) = \text{BW}_{\text{opt,max}}(RT) + 0.22\text{ BW}$$
     $$F_{\max,\text{zone}}\text{ (N)} = m \cdot g_0 \cdot \text{BW}_{\text{zone}}$$
   - **Zones (for Default Profile $m = 91.0\text{ kg} \implies m g_0 = 892.4\text{ N}$, `long_run` $IF_{\text{mid}} = 0.855 \implies \text{BW}_{\text{opt,max}} = 2.54\text{ BW}$)**:
     - 🟢 **Optimal**: `1562 – 2263 N` (`1.75 – 2.54 BW`)
     - 🟡 **Monitor**: `1383 – 1562 N` (`1.55 – 1.75 BW`, sluggish low-impulse push-off) or `2263 – 2459 N` (`2.54 – 2.76 BW`, elevated landing shock)
     - 🔴 **Action Needed**: `< 1383 N` (`< 1.55 BW`) or `> 2459 N` (`> 2.76 BW`, high tibial/plantar impact overload)
   - ⚙️ **Calibration Drivers**: Body Mass $m = 91.0\text{ kg}$, Run Type `Long Endurance Run (LL)` ($IF_{\text{mid}} = 0.855$), Aerial-to-Contact Ratio $t_f / t_c$.

2. **Stance Elastic Fraction ($\text{SEF}$ in $\%$)**:
   - Measures the percentage of total vertical CoM oscillation ($\Delta y_{\text{meas}}$) absorbed and returned by the leg spring during stance ($\Delta y_{\text{meas}} - \Delta y_{\text{flight}}$) versus passive aerial lobbing ($\Delta y_{\text{flight}} = \frac{g_0 t_f^2}{8}$). At faster Run Types, flight time $t_f$ naturally increases, slightly lowering the stance fraction floor:
     $$\text{SEF}_{\text{opt,min}}(RT) = 84.0 - 6.0 \cdot \max\big(0,\; IF_{\text{mid}}(RT) - 0.80\big)\;(\%), \qquad \text{SEF}_{\text{opt,max}} = 95.5\%$$
     $$\text{SEF}_{\text{warn,min}}(RT) = \text{SEF}_{\text{opt,min}}(RT) - 6.0\%, \qquad \text{SEF}_{\text{warn,max}} = 97.5\%$$
   - **Zones (for `long_run` $IF_{\text{mid}} = 0.855 \implies \text{SEF}_{\text{opt,min}} = 83.7\%$)**:
     - 🟢 **Optimal**: `83.7% – 95.5%` (balanced tendon recoil with healthy aerial phase)
     - 🟡 **Monitor**: `77.7% – 83.7%` (excessive aerial lobbing) or `95.5% – 97.5%` (ground-bound minimal flight)
     - 🔴 **Action Needed**: `< 77.7%` (wasted vertical ballistic bounding) or `> 97.5%` (collapsed aerial phase $t_f \approx 0$)
   - ⚙️ **Calibration Drivers**: Run Type `Long Endurance Run (LL)`, Flight Time $t_f$, Measured CoM Vertical Oscillation $\Delta y_{\text{meas}}$ (`Tier 1 Waist Pod`).

---

#### 6.1.2 Master 3-Zone Reference Table for All 4 Health Pillars & 16 Tier 1 KPIs (Worked for Default Profile on `24915433799.zip` — `long_run`)

Profile $\mathcal{P}_{\text{def}}$: `Default Runner (Epix 2 Pro + HRM-200 + RD Pod)` ($m = 91.0\text{ kg}$, $H = 172\text{ cm}$, $L_0 = 80.0\text{ cm}$, $\text{HR}_{\text{rest}} = 40\text{ bpm}$, $\text{LTHR} = 165\text{ bpm}$, $\text{HR}_{\text{max}} = 180\text{ bpm}$, $\text{Pace}_{\text{LT}} = 4\text{:}35\text{/km}$, Garmin Native Power $P_{\text{LT}} = 436.8\text{ W}$), Run Type $RT =$ `Long Endurance Run (LL)`, Session Mean Speed $\overline{v} = 3.19\text{ m/s}$ (`5:13 /km`).

| Tier 1 Element | Observed | 🟢 Optimal (`Ottimale`) | 🟡 Monitor (`Monitorare`) | 🔴 Action Needed (`Intervento`) | ⚙️ Calibration Drivers (`en` / `it`) |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Overall & 4 Pillar Gauges** | `84 / 100` (`81, 92, 78, 90`) | `80 – 100 / 100` | `65 – 79 / 100` | `< 65 / 100` | Profile ($m=91\text{ kg}$, $L_0=80\text{ cm}$, $\text{LTHR}=165\text{ bpm}$, $\text{LT}=4\text{:}35\text{/km}$) + Run Type (`LL`) |
| **1.1 Leg Stiffness ($k_{\text{leg}}$)** | `10.81 kN/m` (`0.119 kN/m/kg`) | `10.46 – 17.75 kN/m` (`0.115 – 0.195 kN/m/kg`) | `9.10 – 10.46 kN/m` (`0.100 – 0.115 kN/m/kg`) | `< 9.10 kN/m` (`< 0.100 kN/m/kg`) | Body Mass ($m=91.0\text{ kg}$), Leg Length ($L_0=80\text{ cm}$), Run Type (`LL`) |
| **1.2 Vertical Stiffness ($k_{\text{vert}}$)** | `34.0 kN/m` (`0.373 kN/m/kg`) | `26.39 – 41.86 kN/m` (`0.290 – 0.460 kN/m/kg`) | `21.84 – 26.39 kN/m` (`0.240 – 0.290 kN/m/kg`) | `< 21.84 kN/m` (`< 0.240 kN/m/kg`) | Body Mass ($m=91.0\text{ kg}$), Run Type (`LL`), Contact/Flight Ratio ($t_f/t_c$) |
| **1.3 Peak vGRF ($F_{\max}$)** | `1819 N` (`2.04 BW`) | `1562 – 2263 N` (`1.75 – 2.54 BW`) | `1383 – 1562 N` or `2263 – 2459 N` (`1.55–1.75` or `2.54–2.76 BW`) | `< 1383 N` (`< 1.55 BW`) or `> 2459 N` (`> 2.76 BW`) | Body Mass ($m=91.0\text{ kg}$), Gravity ($g_0$), Run Type (`LL`) |
| **1.4 Stance Elastic Fraction ($\text{SEF}$)** | `89.9%` | `83.7% – 95.5%` | `77.7% – 83.7%` or `95.5% – 97.5%` | `< 77.7%` or `> 97.5%` | Run Type (`LL`), Flight Time ($t_f$), Sensor Tier (`Tier 1 CoM Pod`) |
| **2.1 Running Cadence ($\text{SPM}$)** | `178 spm` | `173 – 190 spm` ($\text{Ref: } 178\text{ spm}$) | `167 – 173 spm` or `190 – 196 spm` | `< 167 spm` or `> 196 spm` | Leg Length ($L_0=80\text{ cm}$, $\alpha_{L_0}=1.031$), Session Speed ($5\text{:}13\text{/km}$), Run Type (`LL`) |
| **2.2 Ground Contact Time ($t_c$)** | `260 ms` | `<= 255 ms` ($\text{Ref: } 241\text{ ms}$) | `255 – 273 ms` | `> 273 ms` | Leg Length ($L_0=80\text{ cm}$, $\beta_{L_0}=0.970$), Session Speed ($5\text{:}13\text{/km}$), Run Type (`LL` $+14\text{ ms}$) |
| **2.3 Flight Time ($t_f$)** | `77 ms` | `>= 62 ms` | `45 – 62 ms` | `< 45 ms` | Run Type (`LL`), Step Period ($T_{\text{step}}$), Ground Contact Time ($t_c$) |
| **2.4 Step Duty Factor ($DF_{\text{step}}$)** | `77.2%` (`Stride: 0.39`) | `58.0% – 76.5%` | `76.5% – 80.5%` (or `54.0% – 58.0%`) | `> 80.5%` (or `< 54.0%`) | Run Type (`LL`), Contact-to-Step Ratio ($t_c / T_{\text{step}}$) |
| **3.1 Step Length ($L_{\text{step}}$)** | `1.07 m` ($L/L_0 = 1.34$) | `0.99 – 1.13 m` ($\text{Ref: } 1.07\text{ m}$) | `0.91 – 0.99 m` or `1.13 – 1.20 m` | `< 0.91 m` or `> 1.20 m` | Leg Length ($L_0=80\text{ cm}$), Height ($H=172\text{ cm}$), Session Speed ($5\text{:}13\text{/km}$), Run Type (`LL`) |
| **3.2 Vertical Ratio ($\text{VR}$)** | `6.7%` ($\Delta y = 7.4\text{ cm}$) | `<= 8.3%` ($\Delta y \le 8.7\text{ cm}$) | `8.3% – 9.7%` ($\Delta y: 8.7\text{–}10.2\text{ cm}$) | `> 9.7%` ($\Delta y > 10.2\text{ cm}$) | Leg Length ($L_0=80\text{ cm}$), Run Type (`LL`), Sensor Tier (`Tier 1 CoM Pod`) |
| **3.3 Overstriding Risk ($\text{ORI}$)** | `15 / 100` | `< 25 / 100` | `25 – 50 / 100` | `> 50 / 100` | Leg Length ($L_0=80\text{ cm}$), Cadence Ref ($178\text{ spm}$), Duty Factor Max ($76.5\%$), Speed ($5\text{:}13\text{/km}$) |
| **3.4 Running Effectiveness ($RE_{\text{GAP}}$)** | `0.75 kg/N` ($1.37\text{ J/kg/m}$) | `>= 0.73 kg/N` ($\le 1.40\text{ J/kg/m}$) | `0.67 – 0.73 kg/N` ($1.40\text{–}1.52\text{ J/kg/m}$) | `< 0.67 kg/N` ($> 1.52\text{ J/kg/m}$) | Body Mass ($m=91.0\text{ kg}$), Power Sensor (`Garmin Native Power`, $c=1.32$), Grade-Adjusted Speed ($v_{\text{GAP}}$) |
| **4.1 L/R Stance Balance ($B_L / B_R$)** | `49.2% L / 50.8% R` ($\Delta t_c: 5.5\text{ ms}$) | `49.2% – 50.8% L` ($\Delta t_c \le 4.5\text{ ms}$) | `48.2%–49.2%` or `50.8%–51.8% L` ($\Delta t_c: 4.5\text{–}9.0\text{ ms}$) | `< 48.2%` or `> 51.8% L` ($\Delta t_c > 9.0\text{ ms}$) | Sensor Tier (`Tier 1 Waist Pod`), Bilateral Contact Time ($t_{c,L}, t_{c,R}$) |
| **4.2 Aerobic Decoupling ($Pa:Hr$)** | `4.2%` ($Pw:Hr: 8.3\%$) | `<= 5.0%` | `5.0% – 7.5%` | `> 7.5%` | Run Type (`LL`), Threshold HR ($\text{LTHR}=165\text{ bpm}$), Warm-Up Gate ($t \ge 10\text{ min}$) |
| **4.3 Biomechanical Fatigue Drift ($\text{BFDI}$)** | `1 / 100` ($\Delta k_{\text{leg}}: -0.2\%$) | `< 25 / 100` | `25 – 48 / 100` | `> 48 / 100` | Run Type (`LL`), Iso-Pace Early ($T_1$) vs Late ($T_3$) Stiffness/GCT/VR/Symmetry Drift |
| **4.4 Fatigue Asymmetry Drift ($\Delta |AI_{\text{GCT}}|$)** | `-0.17%` | `<= +0.40%` | `+0.40% – +0.90%` | `> +0.90%` | Early ($T_1: 10\text{–}35\%$) vs Late ($T_3: 70\text{–}95\%$) Bilateral Balance Shift |

---

### 6.2 Upgraded Tier 4 (`Chart 7B`) 18-Column Header Tooltips with Full 3-Zone Breakdown (`US-16`)

In **Chart 7B (`Per-Kilometer / Per-Lap Biomechanical Heatmap Table`)**, Section 3 (`3. YOUR DYNAMIC TARGET` / `3. IL TUO TARGET DINAMICO`) of every column header tooltip must display the complete 3-zone breakdown (`Optimal` / `Monitor` / `Action Needed`) plus the **Calibration Drivers** line:

| Col # | Column Header (`en` / `it`) | 🟢 Optimal (`Ottimale`) | 🟡 Monitor (`Monitorare`) | 🔴 Action Needed (`Intervento`) | ⚙️ Calibration Drivers (`Parametri Determinanti`) |
| :---: | :--- | :--- | :--- | :--- | :--- |
| **1** | `SPLIT` / `SPLIT` | `T1 Early (Splits 1–{T1_end}): Fresh Baseline` | `T2 Middle (Splits {T1_end+1}–{T3_start-1}): Steady State` | `T3 Late (Splits {T3_start}–{N}): Watch for Fatigue Drift` | `Total Splits: {N}, Run Type: {RunTypeLabel}` |
| **2** | `DIST` / `DIST` | `0.95 – 1.05 km (Standard 1 km Split)` | `0.50 – 0.95 km or 1.05 – 2.00 km (Partial / Custom Lap)` | `< 0.50 km (Short Bout / Stride)` | `Total Session Distance: {TotalDistanceKm} km ({RunTypeLabel})` |
| **3** | `PACE` / `PASSO` | `{PaceOptFast} – {PaceOptSlow} /km` | `{PaceWarnFast}–{PaceOptFast}` or `{PaceOptSlow}–{PaceWarnSlow} /km` | `< {PaceWarnFast}` or `> {PaceWarnSlow} /km` | `Threshold Pace LT={PaceLT}/km, Run Type={RunTypeLabel} ({IF_min_pct}%–{IF_max_pct}% v_LT)` |
| **4** | `GAP` / `GAP` | `{PaceOptFast} – {PaceOptSlow} /km` | `{PaceWarnFast}–{PaceOptFast}` or `{PaceOptSlow}–{PaceWarnSlow} /km` | `< {PaceWarnFast}` or `> {PaceWarnSlow} /km` | `Threshold Pace LT={PaceLT}/km, Run Type={RunTypeLabel}, Minetti Grade Model C_r(i)` |
| **5** | `GRADE` / `PEND.` | `-1.5% to +1.5% (Flat / Quasi-Flat)` | `-3.5% to -1.5%` or `+1.5% to +3.5% (Rolling)` | `< -3.5% (Steep Downhill Braking)` or `> +3.5% (Steep Climb)` | `Barometric Altitude + GPS Distance Smoothing Window (>=30 m)` |
| **6** | `HR` / `FC` | `{HROptMin} – {HROptMax} bpm` | `{HRWarnMin}–{HROptMin}` or `{HROptMax}–{HRWarnMax} bpm` | `< {HRWarnMin}` or `> {HRWarnMax} bpm` | `LTHR={LTHR} bpm, Max HR={MaxHR} bpm, Rest HR={RestHR} bpm, Run Type={RunTypeLabel}` |
| **7** | `POWER` / `POTENZA` | `{PowerOptMin} – {PowerOptMax} W ({WkgOptMin}–{WkgOptMax} W/kg)` | `{PowerWarnMin}–{PowerOptMin}` or `{PowerOptMax}–{PowerWarnMax} W` | `< {PowerWarnMin}` or `> {PowerWarnMax} W` | `Body Mass m={MassKg} kg, Threshold Power P_LT={PLT} W ({SensorPowerType}), Run Type={RunTypeLabel}` |
| **8** | `RE_GAP` / `RE_GAP` | `>= {REOptMin} kg/N (<= {CmechOptMax} J/kg/m)` | `{REWarnMin} – {REOptMin} kg/N` | `< {REWarnMin} kg/N (> {CmechWarnMax} J/kg/m)` | `Body Mass m={MassKg} kg, Power Sensor ({SensorPowerType}), Split GAP Speed` |
| **9** | `CADENCE` / `CADENZA` | `{CadOptMin} – {CadOptMax} spm (Ref: {CadRef} spm)` | `{CadWarnMin}–{CadOptMin}` or `{CadOptMax}–{CadWarnMax} spm` | `< {CadWarnMin}` or `> {CadWarnMax} spm` | `Leg Length L0={L0_cm} cm, Split Speed ({SplitPace}/km), Run Type={RunTypeLabel}` |
| **10** | `STEP L` / `PASSO (m)` | `{StepOptMin} – {StepOptMax} m (Ref: {StepRef} m)` | `{StepWarnMin}–{StepOptMin}` or `{StepOptMax}–{StepWarnMax} m` | `< {StepWarnMin}` or `> {StepWarnMax} m (Overstriding Reach)` | `Leg Length L0={L0_cm} cm, Height H={HeightCm} cm, Split Speed ({SplitPace}/km)` |
| **11** | `GCT` / `TCS` | `<= {GCTOptMax} ms (Ref: {GCTRef} ms)` | `{GCTOptMax} – {GCTWarnMax} ms` | `> {GCTWarnMax} ms` | `Leg Length L0={L0_cm} cm, Split Speed ({SplitPace}/km), Run Type={RunTypeLabel}` |
| **12** | `FLIGHT` / `VOLO` | `>= {FlightOptMin} ms` | `{FlightWarnMin} – {FlightOptMin} ms` | `< {FlightWarnMin} ms` | `Run Type={RunTypeLabel}, Step Period T_step, Ground Contact Time t_c` |
| **13** | `DUTY F` / `DUTY F` | `58.0% – {DFOptMax}%` | `{DFOptMax}% – {DFWarnMax}%` | `> {DFWarnMax}% (Ground-Bound Shuffling)` | `Run Type={RunTypeLabel}, Contact-to-Step Ratio (t_c / T_step)` |
| **14** | `V.OSC` / `OSC.V` | `5.8 – {VOOptMax} cm` | `{VOOptMax} – {VOWarnMax} cm` | `> {VOWarnMax} cm` | `Leg Length L0={L0_cm} cm, Run Type={RunTypeLabel}, Sensor Tier ({SensorTierShort})` |
| **15** | `V.RATIO` / `RAPP.V` | `<= {VROptMax}%` | `{VROptMax}% – {VRWarnMax}%` | `> {VRWarnMax}%` | `Run Type={RunTypeLabel}, Vertical Oscillation Δy / Step Length L_step` |
| **16** | `L / R BAL` / `BIL S/D` | `49.2% – 50.8% L (Δt_c <= 4.5 ms)` | `48.2%–49.2%` or `50.8%–51.8% L (Δt_c: 4.5–9.0 ms)` | `< 48.2%` or `> 51.8% L (Δt_c > 9.0 ms)` | `Sensor Tier ({SensorTierShort}), Bilateral Stance Time Balance` |
| **17** | `k_leg` / `k_leg` | `{KlegOptMin} – {KlegOptMax} kN/m ({NormKlegMin}–{NormKlegMax} kN/m/kg)` | `{KlegWarnMin} – {KlegOptMin} kN/m ({NormKlegWarnMin}–{NormKlegMin} kN/m/kg)` | `< {KlegWarnMin} kN/m (< {NormKlegWarnMin} kN/m/kg)` | `Body Mass m={MassKg} kg, Leg Length L0={L0_cm} cm, Run Type={RunTypeLabel}` |
| **18** | `ORI` / `ORI` | `< 25 / 100 (Compact Stride)` | `25 – 50 / 100 (Moderate Anterior Reach)` | `> 50 / 100 (High Braking Overstriding Risk)` | `Leg Length L0={L0_cm} cm, Cadence Ref ({CadRef} spm), Duty Factor Max ({DFOptMax}%)` |

---

### 6.3 Educational "How to Read This Chart" Guide Specifications (`US-17` — Bilingual `en` & `it`)

Every major panel and chart header across Tiers 1, 2, 3, and 4 must include an interactive info button (`ⓘ`) that opens a structured 3-section **Chart Reading Guide** popover:
1. **`1. WHAT IT SHOWS` / `1. COSA RIPORTA`**
2. **`2. HOW TO READ IT` / `2. COME LEGGERLO`**
3. **`3. TARGET & INTERPRETATION` / `3. VALORI TARGET E INTERPRETAZIONE`**

#### Guide 1 — Tier 1 Panel A: `Biomechanical & Physiological Health Scores` (`Punteggi di Salute Biomeccanica e Fisiologica`)
- **1. What It Shows / Cosa Riporta**:
  - `en`: *"Synthesizes 16 laboratory biomechanical and physiological metrics into an Overall Health Score (0–100) and 4 weighted domain pillars: Spring-Mass Elasticity (28%), Gait & Propulsion Economy (27%), Cardiovascular & Neuromuscular Durability (25%), and Bilateral Symmetry (20%)."*
  - `it`: *"Sintetizza le 16 metriche biomeccaniche e fisiologiche di laboratorio in un Punteggio Globale di Salute (0–100) e 4 pilastri pesati: Elasticità Massa-Molla (28%), Economia di Passo e Propulsione (27%), Tenuta Cardiovascolare e Neuromuscolare (25%) e Simmetria Bilaterale (20%)."*
- **2. How to Read It / Come Leggerlo**:
  - `en`: *"The circular gauge on the left displays your overall session efficiency, while the 4 horizontal progress bars show which specific biomechanical system is your strongest asset or your primary limiter. Hover any pillar or KPI card to inspect its exact 3-zone thresholds."*
  - `it`: *"L'indicatore circolare a sinistra mostra l'efficienza globale della sessione, mentre le 4 barre orizzontali indicano quale sistema biomeccanico rappresenta il tuo punto di forza o il tuo fattore limitante. Passa il mouse sui pilastri o sulle card KPI per visualizzare le soglie a 3 zone."*
- **3. Target & Interpretation / Valori Target e Interpretazione**:
  - `en`: *"🟢 Optimal: 80–100 (high elastic return, compact non-braking stride, symmetric contact, low drift) | 🟡 Monitor: 65–79 (mild mechanical inefficiency or late-run drift) | 🔴 Action Needed: < 65 (significant energy leak, braking overload, or asymmetry requiring corrective drills). Calibrated for {ProfileName} ({MassKg} kg, L0={L0_cm} cm) and {RunTypeLabel}."*
  - `it`: *"🟢 Ottimale: 80–100 (alto ritorno elastico, passo compatto non frenante, appoggio simmetrico, bassa deriva) | 🟡 Monitorare: 65–79 (lieve inefficienza meccanica o deriva finale) | 🔴 Intervento Richiesto: < 65 (importante dispersione energetica, sovraccarico frenante o asimmetria). Calibrato su {ProfileName} ({MassKg} kg, L0={L0_cm} cm) e {RunTypeLabel}."*

#### Guide 2 — Tier 1 Panel B: `3-Layer Virtual Running Coach` (`Virtual Running Coach — Diagnosi e Prescrizioni a 3 Livelli`)
- **1. What It Shows / Cosa Riporta**:
  - `en`: *"Automated clinical coaching engine that evaluates your session against 5 biomechanical rules (Overstriding, Vertical Bounce, Leg Spring Compliance, Bilateral Asymmetry, and Cardiac Drift) calibrated to your anthropometrics and selected Run Type."*
  - `it`: *"Motore di coaching clinico automatizzato che valuta la sessione rispetto a 5 regole biomeccaniche (Overstriding, Rimbalzo Verticale, Cedevolezza della Molla, Asimmetria Bilaterale e Deriva Cardiaca) calibrate sui tuoi dati antropometrici e sul Tipo di Corsa."*
- **2. How to Read It / Come Leggerlo**:
  - `en`: *"Green badges at the top confirm biomechanical strengths where your form is inside the Optimal zone. If any metric enters Monitor or Action Needed, a 3-layer prescription card appears below: (1) Plain-Language Diagnosis, (2) In-Run Mental Cues for your next workout, and (3) Corrective Drills & Strength Work."*
  - `it`: *"I badge verdi in alto confermano i punti di forza biomeccanici in zona Ottimale. Se un parametro entra in zona Monitorare o Intervento, compare una scheda prescrittiva a 3 livelli: (1) Diagnosi Clinica, (2) Cue Mentali da applicare in corsa e (3) Esercizi Correttivi e di Forza."*
- **3. Target & Interpretation / Valori Target e Interpretazione**:
  - `en`: *"🟢 Optimal: 0 corrective cards triggered (all 5 biomechanical rules in optimal range) | 🟡 Monitor: Amber card (apply In-Run Mental Cues during your next run) | 🔴 Action Needed: Red priority card (integrate the prescribed plyometric/strength drills 2–3x/week)."*
  - `it`: *"🟢 Ottimale: 0 schede correttive attivate (tutte le 5 regole nei range ottimali) | 🟡 Monitorare: Scheda ambra (applica i Cue Mentali nella prossima uscita) | 🔴 Intervento Richiesto: Scheda rossa prioritaria (inserisci gli esercizi correttivi e di forza 2–3 volte/settimana)."*

#### Guide 3 — Tier 2 Chart 1: `Multi-Stream Synchronized Time-Series Explorer` (`Esploratore Serie Temporali Sincronizzate Multi-Traccia`)
- **1. What It Shows / Cosa Riporta**:
  - `en`: *"Synchronized longitudinal traces of Primary Metrics (GAP, Pace, Heart Rate, Power, Cadence) and Secondary Biomechanics (Leg Stiffness k_leg, GCT, Vertical Oscillation, Step Length, L/R Balance) plotted over a shaded terrain elevation profile."*
  - `it`: *"Tracce longitudinali sincronizzate delle Metriche Primarie (GAP, Passo, Frequenza Cardiaca, Potenza, Cadenza) e della Biomeccanica Secondaria (Rigidezza k_leg, TCS, Oscillazione Verticale, Lunghezza Passo, Bilanciamento S/D) sovrapposte al profilo altimetrico del percorso."*
- **2. How to Read It / Come Leggerlo**:
  - `en`: *"Move your cursor horizontally across the chart to inspect exact synchronized values at any kilometer or minute. Use the top chips to switch between Distance (km) and Time (min), toggle 15-second rolling smoothing vs. raw 1 Hz telemetry, and compare how hills (shaded grey backdrop) affect your mechanics."*
  - `it`: *"Muovi il cursore orizzontalmente sul grafico per leggere i valori sincronizzati in ogni chilometro o minuto. Usa i selettori in alto per passare da Distanza (km) a Tempo (min), attivare lo smoothing mobile a 15s rispetto ai dati grezzi a 1 Hz e osservare l'impatto delle salite (sfondo grigio) sulla meccanica."*
- **3. Target & Interpretation / Valori Target e Interpretazione**:
  - `en`: *"🟢 Optimal Pattern: Steady k_leg ({KlegOptMin}–{KlegOptMax} kN/m) and GCT (<={GCTOptMax} ms) traces that remain horizontal in the final third while HR stays within {HROptMin}–{HROptMax} bpm | 🔴 Warning Pattern: Late-run divergence where HR and GCT climb steadily upward while k_leg and Cadence sag downward."*
  - `it`: *"🟢 Pattern Ottimale: Tracce di k_leg ({KlegOptMin}–{KlegOptMax} kN/m) e TCS (<={GCTOptMax} ms) stabili e orizzontali anche nell'ultimo terzo con FC entro {HROptMin}–{HROptMax} bpm | 🔴 Pattern Critico: Divergenza finale in cui FC e TCS salgono progressivamente mentre k_leg e Cadenza calano."*

#### Guide 4 — Tier 3 Chart 2: `Spring-Mass Mechanics & Stiffness Quadrant (k_leg vs. GCT)` (`Quadrante Meccanica Massa-Molla e Rigidezza (k_leg vs. TCS)`)
- **1. What It Shows / Cosa Riporta**:
  - `en`: *"2D biomechanical phase space plotting Ground Contact Time (X-axis, inverted so shorter/faster contact is to the right) against Leg Spring Stiffness k_leg (Y-axis, in kN/m), with Early Run (T1: 10–35%) and Late Run (T3: 70–95%) centroids connected by a Fatigue Drift Vector."*
  - `it`: *"Spazio delle fasi biomeccanico 2D che mette in relazione il Tempo di Contatto al Suolo (asse X, invertito con contatti più rapidi a destra) e la Rigidezza dell'Arto k_leg (asse Y, in kN/m), con i baricentri di Inizio Corsa (T1: 10–35%) e Fine Corsa (T3: 70–95%) uniti dal Vettore di Deriva da Fatica."*
- **2. How to Read It / Come Leggerlo**:
  - `en`: *"Each dot is an active running sample colored by speed. The upper-right quadrant represents high-stiffness, fast-recoil elastic running ('Reactive Tendon Spring'); the lower-left quadrant represents long-contact, compliant yielding ('Compliant / Collapsing'). Watch the direction and length of the arrow from the green T1 centroid to the red T3 centroid."*
  - `it`: *"Ogni punto è un campione attivo colorato per velocità. Il quadrante in alto a destra rappresenta una corsa elastica e reattiva ('Molla Tendinea Reattiva'); il quadrante in basso a sinistra indica un appoggio lungo e cedevole. Osserva direzione e lunghezza della freccia dal centroide verde T1 al centroide rosso T3."*
- **3. Target & Interpretation / Valori Target e Interpretazione**:
  - `en`: *"🟢 Optimal: Cloud and centroids inside the upper-right quadrant (GCT <= {GCTOptMax} ms, k_leg >= {KlegOptMin} kN/m for {MassKg} kg) with a short T1->T3 vector (Δk_leg drop < 4%) | 🟡 Monitor: k_leg {KlegWarnMin}–{KlegOptMin} kN/m or GCT {GCTOptMax}–{GCTWarnMax} ms | 🔴 Action Needed: Arrow pointing sharply down-left into the lower-left quadrant (Δk_leg drop > 6%, GCT > {GCTWarnMax} ms)."*
  - `it`: *"🟢 Ottimale: Nuvola e centroidi nel quadrante alto-destra (TCS <= {GCTOptMax} ms, k_leg >= {KlegOptMin} kN/m per {MassKg} kg) con vettore T1->T3 corto (calo Δk_leg < 4%) | 🟡 Monitorare: k_leg {KlegWarnMin}–{KlegOptMin} kN/m o TCS {GCTOptMax}–{GCTWarnMax} ms | 🔴 Intervento: Freccia orientata in basso a sinistra (calo Δk_leg > 6%, TCS > {GCTWarnMax} ms)."*

#### Guide 5 — Tier 3 Chart 3: `Gait Phase, Duty Factor Ribbon & Overstriding Trend` (`Fasi del Passo, Duty Factor e Trend Overstriding (ORI)`)
- **1. What It Shows / Cosa Riporta**:
  - `en`: *"Split-by-split stacked decomposition of the total step period ($T_{\text{step}}$ in ms, left Y-axis) into Ground Contact Phase ($t_c$, blue bottom bar) and Aerial Flight Phase ($t_f$, cyan top bar), overlaid with the continuous Overstriding Risk Index curve (ORI 0–100, amber line, right Y-axis)."*
  - `it`: *"Scomposizione chilometro per chilometro della durata totale del passo ($T_{\text{step}}$ in ms, asse Y sinistro) tra Fase di Appoggio ($t_c$, barra blu inferiore) e Fase di Volo ($t_f$, barra ciano superiore), con sovrapposta la curva dell'Indice di Rischio Overstriding (ORI 0–100, linea ambra, asse Y destro)."*
- **2. How to Read It / Come Leggerlo**:
  - `en`: *"Total bar height is $T_{\text{step}} = 60000 / \text{SPM}$. The ratio of the blue bar to total height is your Step Duty Factor ($DF_{\text{step}}\%$). A rising amber ORI line indicates splits where cadence dropped and step reach lengthened relative to your leg length ($L_0 = {L0_cm}\text{ cm}$)."*
  - `it`: *"L'altezza totale della barra è $T_{\text{step}} = 60000 / \text{SPM}$. Il rapporto tra barra blu e altezza totale è lo Step Duty Factor ($DF_{\text{step}}\%$). Un'impennata della linea ambra ORI segnala i chilometri in cui la cadenza è scesa e il passo si è allungato eccessivamente rispetto alla gamba ($L_0 = {L0_cm}\text{ cm}$)."*
- **3. Target & Interpretation / Valori Target e Interpretazione**:
  - `en`: *"🟢 Optimal ({RunTypeLabel}): Duty Factor <= {DFOptMax}%, Flight Time >= {FlightOptMin} ms, and amber ORI line < 25 | 🟡 Monitor: Duty Factor {DFOptMax}%–{DFWarnMax}%, Flight Time {FlightWarnMin}–{FlightOptMin} ms, or ORI 25–50 | 🔴 Action Needed: Duty Factor > {DFWarnMax}% (shuffling) or ORI > 50 (high braking impact)."*
  - `it`: *"🟢 Ottimale ({RunTypeLabel}): Duty Factor <= {DFOptMax}%, Tempo di Volo >= {FlightOptMin} ms e linea ORI < 25 | 🟡 Monitorare: Duty Factor {DFOptMax}%–{DFWarnMax}%, Volo {FlightWarnMin}–{FlightOptMin} ms o ORI 25–50 | 🔴 Intervento: Duty Factor > {DFWarnMax}% o ORI > 50 (forte impatto frenante)."*

#### Guide 6 — Tier 3 Chart 4: `Left / Right GCT Balance Gauge & Longitudinal Drift` (`Simmetria Bilaterale TCS (S/D) e Deriva Longitudinale`)
- **1. What It Shows / Cosa Riporta**:
  - `en`: *"Top: Run-wide bilateral symmetry gauge centered at 50.0% Left / 50.0% Right with millisecond contact time delta ($\Delta t_{c,LR}$). Bottom: Split-by-split diverging bar chart showing directional Left (>50%, upward bar) vs. Right (<50%, downward bar) bias across every kilometer."*
  - `it`: *"In alto: Indicatore di simmetria bilaterale media centrato su 50,0% Sin / 50,0% Des con differenza assoluta in millisecondi ($\Delta t_{c,LR}$). In basso: Grafico a barre divergenti per chilometro che mostra lo sbilanciamento verso Sinistra (>50%, barra in alto) o Destra (<50%, barra in basso)."*
- **2. How to Read It / Come Leggerlo**:
  - `en`: *"Compare the early splits against the final third: a small, constant offset from Km 1 to the finish often reflects road camber or waist-pod clip position, whereas bars that grow progressively taller (turning amber/red) in the final third reveal true unilateral neuromuscular fatigue."*
  - `it`: *"Confronta i primi chilometri con l'ultimo terzo: uno scostamento piccolo e costante dal Km 1 al traguardo dipende spesso dalla pendenza trasversale della strada o dal posizionamento della clip del Pod, mentre barre che crescono progressivamente (diventando ambra/rosse) nel finale indicano un vero affaticamento neuromuscolare unilaterale."*
- **3. Target & Interpretation / Valori Target e Interpretazione**:
  - `en`: *"🟢 Optimal: 49.2% – 50.8% L (Δt_c <= 4.5 ms) and Fatigue Shift Δ|AI_GCT| <= +0.40% | 🟡 Monitor: 48.2%–49.2% or 50.8%–51.8% L (Δt_c 4.5–9.0 ms) or Fatigue Shift +0.40% to +0.90% | 🔴 Action Needed: < 48.2% or > 51.8% L (Δt_c > 9.0 ms) or Fatigue Shift > +0.90%."*
  - `it`: *"🟢 Ottimale: 49,2% – 50,8% Sin (Δt_c <= 4,5 ms) e Deriva Fatica Δ|AI_GCT| <= +0,40% | 🟡 Monitorare: 48,2%–49,2% o 50,8%–51,8% Sin (Δt_c 4,5–9,0 ms) o Deriva +0,40% a +0,90% | 🔴 Intervento: < 48,2% o > 51,8% Sin (Δt_c > 9,0 ms) o Deriva > +0,90%."*

#### Guide 7 — Tier 3 Chart 5: `Aerobic Decoupling & Efficiency Factor (EF) Split Regression` (`Disaccoppiamento Aerobico e Regressione Efficiency Factor (EF)`)
- **1. What It Shows / Cosa Riporta**:
  - `en`: *"Post-warmup (after the 10-minute steady-state gate) time-series of Grade-Adjusted Efficiency Factor ($\text{EF}_{\text{GAP}} = \frac{v_{\text{GAP}} \times 60}{\text{HR}}$ in meters covered per heartbeat), comparing Half 1 ($H_1$, green horizontal reference line) against Half 2 ($H_2$, amber horizontal reference line) and the linear drift trendline."*
  - `it`: *"Serie temporale post-riscaldamento (dopo i primi 10 minuti) dell'Efficiency Factor corretto per la pendenza ($\text{EF}_{\text{GAP}} = \frac{v_{\text{GAP}} \times 60}{\text{FC}}$ in metri percorsi per singolo battito cardiaco), con confronto tra Prima Metà ($H_1$, linea orizzontale verde), Seconda Metà ($H_2$, linea ambra) e retta di regressione della deriva."*
- **2. How to Read It / Come Leggerlo**:
  - `en`: *"Higher EF_GAP means your heart covers more ground per beat. If the $H_2$ dashed line sits close to the $H_1$ line, your cardiovascular system maintained steady economy. A downward-sloping trendline where $H_2$ drops far below $H_1$ indicates cardiac drift (HR rising for the same GAP)."*
  - `it`: *"Un EF_GAP più alto significa che percorri più metri a ogni battito. Se la linea tratteggiata $H_2$ resta vicina alla linea $H_1$, il sistema cardiovascolare ha mantenuto un'economia stabile. Una pendenza negativa con $H_2$ molto più bassa di $H_1$ indica deriva cardiaca (FC in aumento a parità di GAP)."*
- **3. Target & Interpretation / Valori Target e Interpretazione**:
  - `en`: *"🟢 Optimal ({RunTypeLabel}): Pa:Hr Decoupling <= {DecOptMax}% (strong mitochondrial durability and hydration) | 🟡 Monitor: {DecOptMax}% – {DecWarnMax}% (moderate late-run cardiovascular drift) | 🔴 Action Needed: > {DecWarnMax}% (significant glycogen depletion or dehydration; build Zone 2 volume below LTHR {LTHR} bpm)."*
  - `it`: *"🟢 Ottimale ({RunTypeLabel}): Disaccoppiamento Pa:Hr <= {DecOptMax}% (ottima tenuta aerobica e idratazione) | 🟡 Monitorare: {DecOptMax}% – {DecWarnMax}% (moderata deriva cardiovascolare finale) | 🔴 Intervento: > {DecWarnMax}% (marcata deplezione di glicogeno o disidratazione; consolida il volume aerobico sotto SAN {LTHR} bpm)."*

#### Guide 8 — Tier 3 Chart 6: `Speed-Stratified Biomechanical Profile (Pace Buckets)` (`Profilo Biomeccanico Stratificato per Velocità (Fasce di Passo)`)
- **1. What It Shows / Cosa Riporta**:
  - `en`: *"Groups all active running samples into 15 sec/km pace buckets (from slowest on the left to fastest on the right) and compares your observed mean Cadence (solid blue line, left Y-axis) and Leg Stiffness k_leg (amber line, right Y-axis) against your theoretical anthropometric optimal cadence curve $\text{SPM}_{\text{ref}}(v, L_0)$ (dashed green line)."*
  - `it`: *"Raggruppa i campioni attivi di corsa in fasce di passo da 15 sec/km (dalla più lenta a sinistra alla più veloce a destra) e confronta la Cadenza media osservata (linea continua blu, asse Y sinistro) e la Rigidezza k_leg (linea ambra, asse Y destro) con la curva teorica di cadenza ottimale $\text{SPM}_{\text{ref}}(v, L_0)$ (linea tratteggiata verde)."*
- **2. How to Read It / Come Leggerlo**:
  - `en`: *"Check whether your solid blue Cadence line tracks parallel to or above the dashed green reference curve as you speed up. If the blue line flattens out at faster paces while k_leg drops, you are generating speed by over-reaching with your stride rather than spinning a faster, stiffer turnover."*
  - `it`: *"Verifica se la linea blu della Cadenza segue parallelamente o supera la curva verde tratteggiata all'aumentare della velocità. Se alle alte velocità la linea blu si appiattisce e k_leg scende, stai cercando velocità allungando eccessivamente la falcata anziché aumentare frequenza e reattività."*
- **3. Target & Interpretation / Valori Target e Interpretazione**:
  - `en`: *"🟢 Optimal: Observed Cadence stays within -5 to +12 spm of the dashed green curve ($\text{SPM}_{\text{ref}} = (152 + 6.5v)\sqrt{0.85/L_0} + \Delta\text{SPM}_{RT}$) and k_leg stays >= {KlegOptMin} kN/m across endurance pace buckets | 🟡 Monitor: Cadence 5–11 spm below reference | 🔴 Action Needed: Cadence > 11 spm below reference curve."*
  - `it`: *"🟢 Ottimale: Cadenza osservata entro -5 / +12 pam rispetto alla curva verde ($\text{SPM}_{\text{ref}} = (152 + 6.5v)\sqrt{0.85/L_0} + \Delta\text{SPM}_{RT}$) e k_leg >= {KlegOptMin} kN/m nelle fasce aerobiche | 🟡 Monitorare: Cadenza 5–11 pam sotto il riferimento | 🔴 Intervento: Cadenza > 11 pam sotto la curva teorica."*

#### Guide 9 — Tier 3 Chart 7A: `Biomechanical Fatigue Drift Radar (Early T1 vs. Late T3)` (`Radar Deriva Biomeccanica da Fatica (Inizio T1 vs. Fine T3)`)
- **1. What It Shows / Cosa Riporta**:
  - `en`: *"6-axis spider radar comparing iso-pace, quasi-flat mechanics in the First Third of the run (T1: 10–35% distance, green polygon) against the Final Third (T3: 70–95% distance, red polygon) across: Leg Stiffness ($k_{\text{leg}}$), Flight Time ($t_f$), GCT Efficiency ($1/t_c$), Vertical Economy ($1/\text{VR}$), L/R Symmetry, and Aerobic Efficiency ($\text{EF}_{\text{GAP}}$)."*
  - `it`: *"Radar esagonale a 6 assi che confronta a parità di passo e in quasi-pianura il Primo Terzo di corsa (T1: 10–35% della distanza, poligono verde) con l'Ultimo Terzo (T3: 70–95%, poligono rosso) su: Rigidezza ($k_{\text{leg}}$), Tempo di Volo ($t_f$), Efficienza TCS ($1/t_c$), Economia Verticale ($1/\text{VR}$), Simmetria S/D ed Efficienza Aerobica ($\text{EF}_{\text{GAP}}$)."*
- **2. How to Read It / Come Leggerlo**:
  - `en`: *"Every axis is normalized from 0 (center = poor) to 100 (outer ring = optimal). When the red T3 polygon overlaps or expands outside the green T1 polygon, your neuromuscular form held rock-solid under fatigue. Any axis where the red polygon shrinks inward toward the center pinpoints the specific mechanical system that broke down late in the run."*
  - `it`: *"Ogni asse è normalizzato da 0 (centro = critico) a 100 (anello esterno = ottimale). Se il poligono rosso T3 si sovrappone o espande quello verde T1, la tua biomeccanica ha retto perfettamente alla fatica. Gli assi su cui il poligono rosso collassa verso il centro indicano il sistema meccanico che ha ceduto nel finale."*
- **3. Target & Interpretation / Valori Target e Interpretazione**:
  - `en`: *"🟢 Optimal ({RunTypeLabel}): Composite BFDI < {BFDIOptMax} / 100 (T3 red polygon >= 95% of T1 green area) | 🟡 Monitor: BFDI {BFDIOptMax} – {BFDIWarnMax} / 100 (moderate inward shrinkage on 1–2 axes) | 🔴 Action Needed: BFDI > {BFDIWarnMax} / 100 (pronounced late-run polygon collapse)."*
  - `it`: *"🟢 Ottimale ({RunTypeLabel}): Indice BFDI < {BFDIOptMax} / 100 (poligono rosso T3 >= 95% dell'area verde T1) | 🟡 Monitorare: BFDI {BFDIOptMax} – {BFDIWarnMax} / 100 (moderata contrazione interna su 1–2 assi) | 🔴 Intervento: BFDI > {BFDIWarnMax} / 100 (marcato collasso finale del poligono)."*

#### Guide 10 — Tier 4 Chart 7B (Overall Table Guide): `Per-Kilometer / Per-Lap Biomechanical Heatmap Table` (`Tabella Heatmap Biomeccanica per Chilometro / Lap`)
- **1. What It Shows / Cosa Riporta**:
  - `en`: *"Granular 18-column split-by-split diagnostic matrix integrating pace, grade-adjusted pace (GAP), terrain slope, heart rate, power, running effectiveness, temporal/spatial gait parameters, bilateral symmetry, spring-mass stiffness, and overstriding risk for every kilometer or recorded FIT lap."*
  - `it`: *"Matrice diagnostica granulare a 18 colonne chilometro per chilometro (o per lap FIT) che integra passo, GAP, pendenza, frequenza cardiaca, potenza, running effectiveness, parametri spazio-temporali del passo, simmetria bilaterale, rigidezza massa-molla e rischio overstriding."*
- **2. How to Read It / Come Leggerlo**:
  - `en`: *"Scan down any column to see how that metric evolved from Split 1 to the finish, or scan across a single row to diagnose why a specific kilometer felt hard. Every cell is dynamically color-tinted (Green = Optimal, Amber = Monitor, Red = Action Needed) evaluated at that split's exact speed and grade. Hover any of the 18 column headers (`ⓘ`) to view its 3-zone thresholds."*
  - `it`: *"Scorri verticalmente una colonna per seguire l'evoluzione della metrica dal Km 1 al traguardo, oppure leggi orizzontalmente una riga per capire cosa è accaduto in uno specifico chilometro. Ogni cella è colorata dinamicamente (Verde = Ottimale, Ambra = Monitorare, Rosso = Intervento) in base alla velocità di quello split. Passa il mouse sulle 18 intestazioni (`ⓘ`) per le soglie a 3 zone."*
- **3. Target & Interpretation / Valori Target e Interpretazione**:
  - `en`: *"🟢 Optimal: Predominantly green rows across steady splits | 🟡 Monitor: Isolated amber cells on steep climbs/descents or final kilometers | 🔴 Action Needed: Clusters of red cells across consecutive splits (use the column header tooltips to see the exact profile and run-type parameters driving each threshold)."*
  - `it`: *"🟢 Ottimale: Righe prevalentemente verdi negli split regolari | 🟡 Monitorare: Celle ambra isolate su salite/discese ripide o negli ultimi chilometri | 🔴 Intervento: Sequenze di celle rosse su più split consecutivi (consulta i tooltip delle singole colonne per i parametri del profilo che determinano ciascuna soglia)."*
