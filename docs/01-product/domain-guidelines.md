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
