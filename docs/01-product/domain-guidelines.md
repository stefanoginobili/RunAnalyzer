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


---

## 7. Sprint 4 (v1.3) — Activity Trimming, Warm-Up/Cool-Down Detection & Trimmed Biomechanical Recalculation

Warm-up jogging and post-workout cool-down phases exhibit deliberately lower velocity, depressed neuromuscular stiffness ($k_{\text{leg}}$), elevated Ground Contact Time ($t_c$), and non-steady-state cardiovascular kinetics ($\dot{V}\text{O}_2$/HR on-transient or parasympathetic recovery). Including these phases in core workout analytics skews session averages, masks true threshold/interval biomechanics, and biases longitudinal fatigue models. Section 7 defines the exact FIT parsing rules, dual-signal physiological estimation algorithms, real-lap alignment invariants, downstream recalculation rules, and bilingual terminology governing **Activity Trimming**.

---

### 7.1 Explicit FIT Structured Workout Detection Rules (`TrimMode.autoExplicitFit`)

When an athlete executes a structured workout sent from Garmin Connect, TrainingPeaks, Final Surge, or similar platforms, the `.fit` file encodes explicit workout architecture and phase tags.

#### 7.1.1 Canonical FIT Messages & Fields for Structured Workout Parsing

| FIT Message | Global Msg # | Field Name | Field # | Raw Type / Scale | Domain Meaning & Sprint 4 Role |
| :--- | :---: | :--- | :---: | :--- | :--- |
| **`workout`** | `26` | `wkt_name` | `8` | `string` | Human-readable workout title (e.g., `"4x1600m Threshold"`). |
| **`workout`** | `26` | `sport` | `4` | `enum` | Sport identifier (`1` = running). |
| **`workout`** | `26` | `num_valid_steps` | `6` | `uint16` | Number of valid `workout_step` records. |
| **`workout_step`** | `27` | `message_index` | `254` | `uint16` | 0-based step ID referenced by `lap.wkt_step_index`. |
| **`workout_step`** | `27` | `duration_type` | `1` | `enum` | `0`=time, `1`=distance, `2/3`=HR, `5`=open, `6–13`=repeat blocks, `28/29`=power. |
| **`workout_step`** | `27` | `duration_value` | `2` | `uint32` | Step target duration (scale `1000` $\rightarrow\text{s}$) or distance (scale `100` $\rightarrow\text{m}$). |
| **`workout_step`** | `27` | `target_type` | `3` | `enum` | **Workout Guidance Modality**: `0`=Speed/Pace, `1`=Heart Rate, `2`=Open, `3`=Cadence, `4`=Power, `5`=Grade. |
| **`workout_step`** | `27` | `target_value` / `custom_target_*_low/high` | `4`, `5`, `6` | `uint32` | Zone ID or explicit lower/upper bounds (Pace: scale `1000` m/s; HR: $>100 \Rightarrow \text{bpm}+100$, $\le 100 \Rightarrow \%\text{HR}_{\max}$; Power: $>1000 \Rightarrow \text{W}+1000$, $\le 1000 \Rightarrow \%\text{FTP}$). |
| **`workout_step`** | `27` | `intensity` | `7` | `enum` | Canonical phase tag: `0`=`active`, `1`=`rest`, `2`=`warmup`, `3`=`cooldown`, `4`=`recovery`, `5`=`interval`, `6`=`other`. |
| **`lap`** | `19` | `message_index` | `254` | `uint16` | 0-based lap sequence; immutable display index `originalLapIndex = message_index + 1`. |
| **`lap`** | `19` | `intensity` | `23` | `enum` | Same FIT `intensity` enum as `workout_step` (`2`=`warmup`, `3`=`cooldown`, `0`=`active`, `1`=`rest`, `4`=`recovery`, `5`=`interval`/auto-lap default). |
| **`lap`** | `19` | `lap_trigger` | `24` | `enum` | `0`=manual, `1`=time, `2`=distance, `7`=`session_end`, `8`=fitness_equipment. |
| **`lap`** | `19` | `wkt_step_index` | `71` | `uint16` | Optional foreign key linking the recorded lap directly to `workout_step[message_index]`. |

#### 7.1.2 Modality-Agnostic Target Support (`Pace`, `Heart Rate`, `Power`, `Open`)

- **Phase Detection Independence**: Explicit warm-up/cool-down detection **must depend exclusively on FIT phase `intensity` tags** (`intensity == 2` warmup, `intensity == 3` cooldown) and **must never filter out or assume a specific `target_type`**. Structured workouts guided by **Pace (`target_type = 0`)**, **Heart Rate (`target_type = 1`)**, **Open effort (`target_type = 2`)**, **Cadence (`target_type = 3`)**, or **Running Power (`target_type = 4`)** are all supported identically.
- **Primary Target Modality Extraction (`WorkoutTargetModality`)**: Inspect all `workout_step` messages where `intensity == 0` (`active`). If all active steps share one `target_type`, tag the session accordingly (`pace`, `heartRate`, `power`, `cadence`, `open`); if multiple target types are combined across active steps, tag as `mixed`. Display this modality badge alongside `wkt_name` in the Trim Bar.

#### 7.1.3 Contiguous Boundary Aggregation & Core-Block Safety Guardrails

Let the chronologically ordered recorded `.fit` laps be $L_1, L_2, \dots, L_K$, each mapped to its exact record-aligned cumulative distance interval $[d_{\text{lapStart},k},\; d_{\text{lapEnd},k}]$ and elapsed timer interval $[\tau_{\text{lapStart},k},\; \tau_{\text{lapEnd},k}]$.

1. **Effective Lap Phase Resolution (`resolveLapPhase(k)`)**:
   - If `lap[k].intensity` is `2` (`warmup`) or `3` (`cooldown`), use `lap[k].intensity`.
   - Else if `lap[k].wkt_step_index != null` and `workout_step[wkt_step_index].intensity` is `2` or `3`, inherit that phase intensity.
   - *Critical Unstructured Guard*: `intensity == 5` (`interval`, the default auto-1km lap tag emitted by Garmin Epix 2 Pro / Forerunner watches on unstructured runs such as `24915433799.zip`) and `null` are **never** treated as explicit warmup or cooldown.

2. **Leading Warm-Up Prefix Aggregation**:
   - Scan forward $k = 1, 2, \dots, K$ and collect the maximal **contiguous prefix** where `resolveLapPhase(k) == warmup (2)`.
   - Let $k_{\text{wu}}$ be the index of the final lap in this prefix ($k_{\text{wu}} = 0$ if $L_1$ is not warmup).
   - Set:
     $$d_{\text{explicitStart}} = \begin{cases} d_{\text{lapEnd}, k_{\text{wu}}} & \text{if } k_{\text{wu}} \ge 1 \\ 0.0 & \text{if } k_{\text{wu}} = 0 \end{cases}$$

3. **Trailing Cool-Down Suffix Aggregation (Multi-Lap & Trailing Jog Handling)**:
   - Scan backward $k = K, K-1, \dots, 1$ and collect the maximal **contiguous suffix** where `resolveLapPhase(k) == cooldown (3)`.
   - **Post-Cooldown Trailing Micro-Lap Rule**: Athletes frequently finish the programmed cool-down step and jog an extra $50\text{–}450\text{ m}$ back to their doorstep before stopping the watch, generating a final lap $L_K$ with `lap_trigger == 7` (`session_end`) and `wkt_step_index == null`.
     - If $L_K$ itself carries `intensity == 3` (as in `25271317917.zip` Lap 10), the contiguous suffix rule automatically aggregates both Lap 9 and Lap 10.
     - If $L_K$ has `lap_trigger == 7` (`session_end`), `wkt_step_index == null`, `intensity` $\notin \{0, 1, 2, 3\}$, duration $< 180\text{ s}$ (or distance $< 500\text{ m}$), **and** $L_{K-1}$ has `resolveLapPhase(K-1) == cooldown (3)`, absorb $L_K$ into the trailing cool-down suffix so no dangling jog sliver remains.
   - Let $k_{\text{cd}}$ be the index of the first lap in the trailing cool-down suffix ($k_{\text{cd}} = K + 1$ if none).
   - Set:
     $$d_{\text{explicitEnd}} = \begin{cases} d_{\text{lapStart}, k_{\text{cd}}} & \text{if } k_{\text{cd}} \le K \\ D_{\text{raw,total}} & \text{if } k_{\text{cd}} = K + 1 \end{cases}$$

4. **Core-Block Preservation Safety Guardrail**:
   Explicit FIT detection is accepted (`hasExplicitFitTrim = true`) **if and only if** all of the following hold:
   - At least one boundary was detected: $(k_{\text{wu}} \ge 1) \;\lor\; (k_{\text{cd}} \le K)$;
   - At least one core lap remains between them: $k_{\text{wu}} < k_{\text{cd}} - 1$;
   - Preserved core distance satisfies $D_{\text{core}} = d_{\text{explicitEnd}} - d_{\text{explicitStart}} \ge \max\big(400\text{ m},\; 0.15 \cdot D_{\text{raw,total}}\big)$;
   - Preserved active duration satisfies $T_{\text{core}} \ge 120\text{ s}$.
   - If the guardrail fails (e.g., a malformed file where every lap is marked `warmup`), discard explicit detection and load as `TrimMode.untrimmed`.

5. **Application Policy (`Auto-Applied`)**:
   - When `hasExplicitFitTrim == true`, RunAnalyzer **automatically pre-applies** $[d_{\text{explicitStart}}, d_{\text{explicitEnd}}]$ upon file load (`TrimMode.autoExplicitFit`), displaying the detected FIT badge, workout name, target modality, and one-click **`View Full Activity`** / **`Re-Apply FIT Trim`** controls while keeping both free-range sliders unlocked for manual adjustment.

#### 7.1.4 Empirical Verification on Real Fixture `test/fixtures/25271317917.zip`

- **Embedded FIT Metadata**: `workout.wkt_name = "4x1600m Threshold"`, `num_valid_steps = 5`, active steps use `target_type = 0` (**Pace**, `3.448–3.846 m/s` = `4:20–4:50 /km`).
- **Leading Warm-Up**: `Lap 1` (`1910.0 m`, `600.0 s`, `5:14 /km`, `HR 137 bpm`, `intensity = 2`, `wkt_step_index = 0`) $\implies d_{\text{explicitStart}} = 1910.0\text{ m}$ (`1.91 km`).
- **Trailing Cool-Down**: `Lap 9` (`1930.0 m`, `600.0 s`, `5:11 /km`, `HR 150 bpm`, `intensity = 3`, `wkt_step_index = 4`) + `Lap 10` (`350.0 m`, `102.9 s`, `4:53 /km`, `HR 161 bpm`, `intensity = 3`, `trigger = session_end`, `wkt_step_index = null`) $\implies$ contiguous suffix = `Laps 9–10` (`2280.0 m` / `2.28 km`, `702.9 s`) $\implies d_{\text{explicitEnd}} = 9820.0\text{ m}$ (`9.82 km`).
- **Preserved Core Block**: `Laps 2–8` (`4x1600m` active + `3 min` rest) = **`7.91 km`** ($65.4\%$ of $12.10\text{ km}$ raw distance). Guardrail passes; pre-applied automatically as `TrimMode.autoExplicitFit`.

---

### 7.2 Algorithmic Warm-Up & Cool-Down Estimation for Unstructured Runs (`TrimMode.suggestedHeuristic`)

When no explicit FIT structured warm-up/cool-down metadata is present (e.g., `24915433799.zip` or free-run GPS sessions), RunAnalyzer executes a **Dual-Signal Physiological + Kinematic Estimator** combining **Grade-Adjusted Velocity ($v_{\text{GAP}}$)** and **Heart Rate ($\text{HR}$)** so both pace-guided and HR-guided unstructured workouts are handled accurately.

#### 7.2.1 Preconditions, 30-Second Active Binning & Robust Core Baselines

1. **Minimum Session Eligibility**: Execute heuristic estimation only if raw active running duration $T_{\text{raw,active}} \ge 1200\text{ s}$ ($20\text{ min}$) and raw distance $D_{\text{raw,total}} \ge 3000\text{ m}$ ($3.0\text{ km}$). Shorter runs return no suggestion.
2. **30-Second Active Bin Partition**: Partition `isRunningActive == true` samples chronologically into non-overlapping **30-second active bins** $b_1, b_2, \dots, b_M$. For each bin $b_j$, compute:
   - Mean Grade-Adjusted Velocity $v_j = \overline{v}_{\text{GAP},j}$ ($\text{m/s}$) — using Minetti GAP prevents uphill starts/finishes from mimicking slow warm-ups/cool-downs and prevents downhill finishes from masking cool-downs;
   - Mean Heart Rate $h_j = \overline{\text{HR}}_j$ ($\text{bpm}$), flagged `hasValidHr = true` if valid HR exists for $\ge 70\%$ of active samples;
   - Bin boundary cumulative distance $[d_{j,0}, d_{j,1}]$ and active elapsed time $[\tau_{j,0}, \tau_{j,1}]$.
3. **Robust Core Steady-State Baselines**:
   - **Middle Core Window** $C_{\text{core}} = \{j : \lfloor 0.25 M \rfloor \le j \le \lceil 0.75 M \rceil\}$:
     $$v_{\text{core}} = \text{median}_{j \in C_{\text{core}}}(v_j), \qquad \sigma_v = \max\Big(0.08,\; 1.4826 \cdot \text{MAD}_{j \in C_{\text{core}}}(v_j)\Big)$$
     $$h_{\text{core}} = \text{median}_{j \in C_{\text{core}}}(h_j), \qquad \sigma_h = \max\Big(3.0,\; 1.4826 \cdot \text{MAD}_{j \in C_{\text{core}}}(h_j)\Big)$$
   - **Late-Core Window** $C_{\text{late}} = \{j : \lfloor 0.55 M \rfloor \le j \le \lceil 0.78 M \rceil\}$ (accounts for normal aerobic cardiac drift across prolonged endurance runs):
     $$v_{\text{late}} = \text{median}_{j \in C_{\text{late}}}(v_j), \qquad h_{\text{late}} = \text{median}_{j \in C_{\text{late}}}(h_j)$$

#### 7.2.2 Physiological Search Horizons & Minimum Core Invariants

- **Maximum Warm-Up Horizon**: $\tau_{\text{wu,max}} = \min(1200\text{ s},\; 0.25 \cdot T_{\text{raw,active}})$ and $d_{\text{wu,max}} = \min(3500\text{ m},\; 0.25 \cdot D_{\text{raw,total}})$.
- **Maximum Cool-Down Horizon** (backward from finish): $\tau_{\text{cd,max}} = \min(1200\text{ s},\; 0.25 \cdot T_{\text{raw,active}})$ and $d_{\text{cd,max}} = \min(3500\text{ m},\; 0.25 \cdot D_{\text{raw,total}})$.
- **Minimum Valid Phase Threshold**: An estimated warm-up or cool-down must span **$\ge 180\text{ s}$ ($3\text{ min}$) OR $\ge 500\text{ m}$** to filter out initial GNSS lock-in or brief traffic-light stops.
- **Minimum Preserved Core Block**: After applying any suggested warm-up and/or cool-down, the preserved core must retain $\ge \max(900\text{ s},\; 0.50 \cdot T_{\text{raw,active}})$ and $\ge \max(2000\text{ m},\; 0.50 \cdot D_{\text{raw,total}})$.

#### 7.2.3 Leading Warm-Up Classification Rule (`isWarmupBin(j)`)

For each bin $b_j$ within the warm-up horizon, define relative kinematic deficit $\delta_{v,\text{wu}}(j) = \frac{v_{\text{core}} - v_j}{v_{\text{core}}}$ and cardiovascular ramp-up deficit $\Delta h_{\text{wu}}(j) = h_{\text{core}} - h_j$:

- **Dual-Signal Mode (`hasValidHr == true`)** — `isWarmupBin(j) = true` if **any** of the following holds:
  1. **Coupled Pace + HR Warm-Up**: $\delta_{v,\text{wu}}(j) \ge 0.035$ ($\ge 3.5\%$ slower GAP) $\;\land\; \Delta h_{\text{wu}}(j) \ge 6.0\text{ bpm}$;
  2. **Pace-Guided Easy Warm-Up**: $\delta_{v,\text{wu}}(j) \ge 0.070$ ($\ge 7.0\%$ slower GAP) $\;\land\; \Delta h_{\text{wu}}(j) \ge 2.0\text{ bpm}$;
  3. **HR-Guided / Physiological $\dot{V}\text{O}_2$ On-Transient Warm-Up**: $\Delta h_{\text{wu}}(j) \ge \max(12.0\text{ bpm},\; 2.2\,\sigma_h) \;\land\; v_j \le 1.02 \cdot v_{\text{core}}$.
- **Kinematic-Only Fallback (`hasValidHr == false`)**:
  - `isWarmupBin(j) = true` iff $\delta_{v,\text{wu}}(j) \ge 0.060 \;\land\; v_j \le v_{\text{core}} - 1.2\,\sigma_v$.
- **Hysteresis Termination Rule**: Scan forward from $j = 1$. Warm-up terminates at the first bin $j^*$ where **2 consecutive bins ($60\text{ s}$)** evaluate to `isWarmupBin == false`. Candidate warm-up ends at $d_{\text{wu}} = d_{j^*-1, 1}$ and $\tau_{\text{wu}} = \tau_{j^*-1, 1}$, accepted iff $\tau_{\text{wu}} \ge 180\text{ s}$ or $d_{\text{wu}} \ge 500\text{ m}$.

#### 7.2.4 Trailing Cool-Down Classification Rule & Anti-Fatigue Guard (`isCooldownBin(j)`)

> **Physiological Distinction (Cool-Down vs. Late-Run Cardiac-Drift Fatigue)**: A genuine cool-down exhibits a voluntary drop in mechanical output ($v_{\text{GAP}}$ drops) **coupled with cardiovascular unloading** (HR falls below the late-core steady state). Conversely, late-run endurance fatigue exhibits a pace fade **accompanied by elevated or rising HR** (cardiac drift). Late-run fatigue is a primary diagnostic target of RunAnalyzer and **must never be misclassified as cool-down**.

For each bin $b_j$ scanning **backward** from $j = M$ within the cool-down horizon, define kinematic drop $\delta_{v,\text{cd}}(j) = \frac{v_{\text{late}} - v_j}{v_{\text{late}}}$, cardiovascular recovery drop $\Delta h_{\text{cd}}(j) = h_{\text{late}} - h_j$ (positive when HR drops below late-core), and local trailing HR slope $\dot{h}_j$ ($\text{bpm/min}$ via linear fit across the trailing bins $[j, M]$):

- **Mandatory Anti-Fatigue Guard (`hasValidHr == true`)**:
  - If $\Delta h_{\text{cd}}(j) \le 2.0\text{ bpm}$ (meaning $h_j \ge h_{\text{late}} - 2\text{ bpm}$ — HR remains elevated near or above late-core steady state), immediately set **`isCooldownBin(j) = false`** *unless* the athlete executes an extreme voluntary jog-down ($\delta_{v,\text{cd}}(j) \ge 0.18$ **and** strictly falling HR $\dot{h}_j < -1.5\text{ bpm/min}$).
- **Dual-Signal Mode (`hasValidHr == true`)** — Passing the Anti-Fatigue Guard, `isCooldownBin(j) = true` if **any** of the following holds:
  1. **Coupled Pace + HR Cool-Down**: $\delta_{v,\text{cd}}(j) \ge 0.060 \;\land\; \Delta h_{\text{cd}}(j) \ge \max(5.0\text{ bpm},\; 1.2\,\sigma_h)$;
  2. **HR-Guided Recovery Cool-Down**: $\Delta h_{\text{cd}}(j) \ge \max(10.0\text{ bpm},\; 2.0\,\sigma_h) \;\land\; \delta_{v,\text{cd}}(j) \ge 0.030$;
  3. **Sharp Voluntary Jog-Down with Active HR Recovery**: $\delta_{v,\text{cd}}(j) \ge 0.140 \;\land\; \Delta h_{\text{cd}}(j) \ge 2.0\text{ bpm} \;\land\; \dot{h}_j < 0$.
- **Kinematic-Only Fallback (`hasValidHr == false`)**:
  - Conservative threshold to prevent late-run fatigue fade from triggering false suggestions: `isCooldownBin(j) = true` iff $\delta_{v,\text{cd}}(j) \ge 0.120 \;\land\; v_j \le v_{\text{late}} - 2.0\,\sigma_v$.
- **Hysteresis Termination Rule**: Scan backward from $j = M$. If `isCooldownBin(M) == false`, no cool-down exists. Otherwise, cool-down begins at the first bin $j^{\dagger}$ (scanning backward) preceded by **2 consecutive bins ($60\text{ s}$)** with `isCooldownBin == false`. Candidate cool-down starts at $d_{\text{cd}} = d_{j^{\dagger}, 0}$, accepted iff $(T_{\text{raw,active}} - \tau_{j^{\dagger}, 0}) \ge 180\text{ s}$ or $(D_{\text{raw,total}} - d_{\text{cd}}) \ge 500\text{ m}$.

#### 7.2.5 Suggestion-Only Policy & Empirical Verification on `test/fixtures/24915433799.zip`

- **Policy (`TrimMode.suggestedHeuristic`)**: Algorithmic estimates are **never applied automatically**. The activity loads untrimmed (`[0.0, D_raw_total]`) and surfaces a non-intrusive, dismissible **Suggestion Banner** detailing the detected distance/duration, confidence level (`high` = dual-signal agreement, `medium` = single strong signal, `low` = HR-absent kinematic fallback), and physiological reason, with one-click **`Apply Suggestion`** and **`Dismiss`** controls.
- **Verification on `24915433799.zip` (28.90 km Unstructured Long Run)**:
  - Baselines: $v_{\text{core}} \approx 3.18\text{ m/s}$ (`5:14 /km`), $h_{\text{core}} \approx 153\text{ bpm}$, $h_{\text{late}} \approx 156\text{ bpm}$.
  - **Leading Warm-Up**: Lap 1 (`0.00–1.00 km`, `5:27 /km` $\implies \delta_v \approx 3.8\%$, `HR 128 bpm` $\implies \Delta h_{\text{wu}} \approx +25\text{ bpm}$) satisfies both Rules 1 and 3 (`high` confidence). Lap 2 (`5:18 /km`, `HR 146 bpm`) exits warm-up. Result: **Suggests leading Warm-Up trim of `~1.0–1.2 km` (`~5:30–6:30 min`)**.
  - **Trailing Cool-Down**: Laps 28–29 (`5:41 /km`, `HR 163 bpm` and `5:23 /km`, `HR 161 bpm`) yield $\Delta h_{\text{cd}} = -7\text{ to }-5\text{ bpm}$ (HR at session peak, well above $h_{\text{late}}$) and $\delta_v \approx 4\%\text{–}8\% < 18\%$. The **Anti-Fatigue Guard** strictly rejects Laps 28–29. Result: **No Cool-Down suggested** (`trimEnd = 28.90 km`).

---

### 7.3 Strict Real-Lap Alignment, Partial Laps & Coordinate Re-Zeroing

#### 7.3.1 Canonical Trim Range & Mode State Machine

- **Canonical Trim Window (`ActivityTrimRange`)**: Represented continuously in raw cumulative distance meters $[d_{\text{trimStart}},\; d_{\text{trimEnd}}]$ (NOT snapped to Garmin lap boundaries), satisfying:
  $$0.0 \le d_{\text{trimStart}} < d_{\text{trimEnd}} \le D_{\text{raw,total}}, \qquad d_{\text{trimEnd}} - d_{\text{trimStart}} \ge \min\big(200.0\text{ m},\; D_{\text{raw,total}}\big)$$
  with exact timestamp/elapsed-time projections $[\tau_{\text{trimStart}}, \tau_{\text{trimEnd}}]$ obtained by monotonic lookup/interpolation on the `.fit` `record` stream.
- **Canonical `TrimMode` States**:
  - `untrimmed`: Full raw activity (`d_trimStart = 0`, `d_trimEnd = D_raw_total`), no active suggestion or suggestion dismissed.
  - `autoExplicitFit`: Automatically pre-applied from explicit FIT `warmup`/`cooldown` lap metadata (§7.1).
  - `suggestedHeuristic`: Algorithmic estimate available (§7.2), currently displaying full untrimmed activity until accepted.
  - `appliedHeuristic`: User clicked **`Apply Suggestion`** on the heuristic estimate.
  - `manual`: User dragged either free-range trim slider to custom boundaries.

#### 7.3.2 Coordinate Re-Zeroing Transformation

Every `.fit` `record` sample $r_i$ (raw cumulative distance $d_i$, raw active/timer seconds $\tau_i$, raw wall-clock seconds $t_i$) is included in the trimmed analytics window iff $d_{\text{trimStart}} \le d_i \le d_{\text{trimEnd}}$. Its trimmed coordinates are re-zeroed cleanly to `0.0 m` and `0.0 s`:

$$d'_i = \max\big(0.0,\; d_i - d_{\text{trimStart}}\big)\;\text{m}, \qquad d'_{\text{km},i} = \frac{d'_i}{1000.0}$$
$$\tau'_i = \max\big(0.0,\; \tau_i - \tau_{\text{trimStart}}\big)\;\text{s}, \qquad t'_{\text{elapsed},i} = \max\big(0.0,\; t_i - t_{\text{trimStart}}\big)\;\text{s}$$

Total trimmed distance is $D'_{\text{trimmed}} = d_{\text{trimEnd}} - d_{\text{trimStart}}$, and all charts (Charts 1–7B) plot strictly on $d'_{\text{km}} \in [0.0,\; D'_{\text{trimmed}}/1000]$ or $\tau'_{\min} \in [0.0,\; T'_{\text{active}}/60]$.

#### 7.3.3 Strict Real-Lap Preservation & Partial Lap Invariant

For every recorded Garmin `.fit` lap $k$ (`originalLapIndex = k`, raw cumulative span $[d_{\text{lapStart},k},\; d_{\text{lapEnd},k}]$):

1. **Intersection Interval**:
   $$d_{\text{intStart},k} = \max\big(d_{\text{lapStart},k},\; d_{\text{trimStart}}\big), \qquad d_{\text{intEnd},k} = \min\big(d_{\text{lapEnd},k},\; d_{\text{trimEnd}}\big)$$
2. **Exclusion vs. Inclusion**:
   - Exclude lap $k$ only if $d_{\text{intEnd},k} - d_{\text{intStart},k} \le 1.0\text{ m}$ or zero in-range active samples exist.
   - Otherwise, **preserve lap $k$** with:
     - **Immutable Real Lap Number**: Always labeled **`Lap k`** (`originalLapIndex = k`, e.g., `Lap 5` — **never** renumbered to `Lap 1` or `Lap 2`).
     - **Shifted Trimmed Span**:
       $$d'_{\text{lapStart},k} = d_{\text{intStart},k} - d_{\text{trimStart}}, \qquad d'_{\text{lapEnd},k} = d_{\text{intEnd},k} - d_{\text{trimStart}}, \qquad D'_{\text{lap},k} = d'_{\text{lapEnd},k} - d'_{\text{lapStart},k}$$
       *(Worked example: Original `Lap 5` spans `5.00 – 6.00 km`. After trimming `3.00 km` from the start, `Lap 5` retains label **`Lap 5`** and displays trimmed span **`2.00 – 3.00 km`** with `1.00 km` distance. If `3.40 km` is trimmed from the start and `Lap 4` spanned `3.00 – 4.00 km`, `Lap 4` is retained as **`Lap 4 (Partial)`** spanning **`0.00 – 0.60 km`** with `0.60 km` distance!)*
     - **Partial Lap Flags** (with $5.0\text{ m}$ GPS/quantization tolerance so exact lap-aligned trims are not falsely marked partial):
       $$\text{isPartialStart}_k = \big(d_{\text{trimStart}} > d_{\text{lapStart},k} + 5.0\text{ m}\big), \qquad \text{isPartialEnd}_k = \big(d_{\text{trimEnd}} < d_{\text{lapEnd},k} - 5.0\text{ m}\big)$$
       $$\text{isPartial}_k = \text{isPartialStart}_k \;\lor\; \text{isPartialEnd}_k$$
     - **Strict In-Range Recalculation of All 18 Columns**: Every metric in Chart 7B (Distance, Pace, GAP, Grade, HR, Power, $RE_{\text{GAP}}$, Cadence, Step Length, GCT, Flight Time, Duty Factor, Vertical Osc., Vertical Ratio, L/R Balance, $k_{\text{leg}}$, ORI) is computed **strictly from the in-range active running samples** satisfying $d_{\text{intStart},k} \le d_i \le d_{\text{intEnd},k}$ — never copied verbatim from raw untrimmed FIT `lap` summary fields.
     - **Phase Tag Preservation**: Retain each real lap's FIT phase tag (`Active`, `Rest`, `Warm-Up`, `Cool-Down`) so structured interval workouts display work vs. recovery laps unambiguously in Chart 7B.

#### 7.3.4 Auto 1 km Splits Recomputation

In **Auto 1 km Splits** mode (Chart 7B, Chart 3 Gait Ribbon, and Chart 4 Longitudinal Asymmetry), partition the trimmed active stream cleanly from $d' = 0.0\text{ m}$ in `1000.0 m` increments:
- Split 1: $[0.00,\; 1.00]\text{ km}$, Split 2: $[1.00,\; 2.00]\text{ km}$, $\dots$, Final Split $N$: $[(N-1).00,\; D'_{\text{trimmed}}/1000]\text{ km}$ (dropping only a trailing micro-sliver $< 50\text{ m}$ with $< 10$ active samples).

---

### 7.4 Impact on Downstream Metrics, Adaptive Warm-Up Gate, Run-Type Auto-Detection & Coaching

#### 7.4.1 Adaptive 10-Minute Aerobic Decoupling Warm-Up Gate ($G_{\text{eff}}$)

In §1.3 & §2.5, the 10-minute Warm-Up Gate ($G_{\text{base}} = \min(600\text{ s},\; 0.15 \cdot T_{\text{raw,active}})$) protects $Pa:Hr$ and $Pw:Hr$ from initial $\dot{V}\text{O}_2$/HR on-transient ramp-up. Once the runner trims the start of the activity by $\tau_{\text{trimStart}}$ active seconds, applying a second full 10-minute gate would **double-discard** valid steady-state/threshold telemetry (e.g., discarding the first two $1600\text{ m}$ intervals of `25271317917.zip` after already trimming its 10-minute FIT warm-up).

Therefore, RunAnalyzer computes the **Adaptive Effective Warm-Up Gate ($G_{\text{eff}}$)** inside the trimmed window ($\tau' \ge G_{\text{eff}}$):

$$G_{\text{eff}} = \begin{cases} 0.0\text{ s} & \text{if } \text{trimMode} = \texttt{autoExplicitFit} \;\land\; \tau_{\text{trimStart}} \ge 180.0\text{ s} \;\text{(explicit FIT warm-up trimmed)} \\ \min\Big(\max\big(0.0,\; G_{\text{base}} - \tau_{\text{trimStart}}\big),\; 0.25 \cdot T'_{\text{active}}\Big) & \text{if } \tau_{\text{trimStart}} > 0\text{ s} \;\text{(manual or heuristic start trim)} \\ \min\big(600.0\text{ s},\; 0.15 \cdot T'_{\text{active}}\big) & \text{if } \tau_{\text{trimStart}} = 0\text{ s} \;\text{(untrimmed — exact Sprint 1–3 invariance)} \end{cases}$$

- **Short-Window Confidence Qualifier**: If post-gate active duration $(T'_{\text{active}} - G_{\text{eff}}) < 600\text{ s}$ ($10\text{ min}$), compute $Pa:Hr$ and annotate it with a `"Short Window (< 10 min)"` qualifier.
- **Structured Interval Work-Bout Decoupling (`Work-Bout Pa:Hr`)**: When the trimmed window contains $\ge 2$ explicit FIT `active` (`intensity == 0`) laps interleaved with $\ge 1$ explicit FIT `rest`/`recovery` (`intensity == 1` or `4`) laps (such as `25271317917.zip` Laps 2–8), compute $H_1$ vs. $H_2$ $\text{EF}_{\text{GAP}}$ decoupling strictly across the **`active` work-bout samples** (excluding recovery jogs so HR drop during rest laps does not distort cardiac drift) and display the badge **`Work-Bout Pa:Hr`** / **`Pa:Hr Frazioni Attive`**.

#### 7.4.2 Re-Anchored `T1`/`T3` Fatigue Drift Windows (`BFDI`, Chart 2, Chart 7A)

Re-anchor `T1` (Early Fresh) and `T3` (Late Fatigued) across the trimmed distance $D'_{\text{trimmed}}$:
- **Untrimmed Start** ($\tau_{\text{trimStart}} < 180\text{ s}$): $T_1 = [10\%,\; 35\%]$ of $D'_{\text{trimmed}}$ (100% Sprint 1–3 consistency).
- **Trimmed Start** ($\tau_{\text{trimStart}} \ge 180\text{ s}$): $T_1 = [0\%,\; 33\%]$ of $D'_{\text{trimmed}}$ (start of trimmed core is already warmed up).
- **Untrimmed End** ($D_{\text{raw,total}} - d_{\text{trimEnd}} < 300\text{ m}$): $T_3 = [70\%,\; 95\%]$ of $D'_{\text{trimmed}}$.
- **Trimmed End** ($D_{\text{raw,total}} - d_{\text{trimEnd}} \ge 300\text{ m}$): $T_3 = [67\%,\; 100\%]$ of $D'_{\text{trimmed}}$.
- *Note on Interval/Threshold Workouts*: Because `BFDI` filters $T_1$ and $T_3$ to **iso-pace quasi-flat samples** ($|g| \le 2.5\%$ and speed within $\pm 10\%$ of the trimmed window's median active speed), in workouts like `4x1600m + 3m rest` where active bouts represent $>70\%$ of active running, the median speed equals the threshold work speed — automatically isolating `active` work-bout mechanics in both $T_1$ and $T_3$ while excluding slow recovery jogs!

#### 7.4.3 Dynamic `detectDefaultRunType` Upgrade & Interval/Threshold Calibration

Whenever `ActivityTrimRange` changes, if the user has **not** set a manual `SessionRunType` override (`isRunTypeManualOverride == false`), RunAnalyzer automatically re-runs `detectDefaultRunType` on the trimmed telemetry (if `isRunTypeManualOverride == true`, the user's manual selection is preserved).

To classify structured interval and cruise-interval (threshold repeat) workouts accurately once warm-up and cool-down are trimmed, insert **Structured Active-Bout Evaluation** at the top of Step 2 of §5.1.2:
- If the trimmed window contains $\ge 2$ explicit FIT `active` (`intensity == 0`) laps interleaved with $\ge 1$ explicit FIT `rest`/`recovery` (`intensity == 1` or `4`) laps:
  - Compute **Work-Bout Intensity Factor** $IF_{\text{work}} = \overline{v}_{\text{GAP,work}} / v_{\text{LT}}$ and **Work-Bout HR Ratio** $R_{\text{HR,work}} = \overline{\text{HR}}_{\text{work}} / \text{LTHR}$ across the `active` laps only.
  - **Rule 0A (`interval_speed`)**: If $IF_{\text{work}} \ge 1.04$ **or** (mean active bout distance $\le 1200\text{ m}$ $\land$ $IF_{\text{work}} \ge 1.01$), classify as **`interval_speed`** (`Intervals / VO2max & Speed`).
  - **Rule 0B (`tempo_threshold`)**: Else if $IF_{\text{work}} \in [0.95,\; 1.04)$ **or** ($IF_{\text{work}} \ge 0.92 \;\land\; R_{\text{HR,work}} \ge 0.94$), classify as **`tempo_threshold`** (`Tempo / Lactate Threshold (CV)` — classic cruise intervals such as `4x1600m Threshold`!).
  - **Rule 0C**: Otherwise fall through to standard Rules 2–6 evaluated on $IF_{\text{work}}$ and $R_{\text{HR,work}}$.
- **Verification on `25271317917.zip` (`4x1600m Threshold`) with Default Profile ($v_{\text{LT}} = 3.636\text{ m/s}$ [`4:35 /km`], $\text{LTHR} = 165\text{ bpm}$)**:
  - Trimmed Laps 2–8 contain 4 explicit `active` `1600 m` laps (`4:24–4:28 /km` $\implies \overline{v}_{\text{work}} \approx 3.76\text{ m/s}$, $IF_{\text{work}} \approx 1.034$, $\overline{\text{HR}}_{\text{work}} \approx 160.5\text{ bpm} \implies R_{\text{HR,work}} = 0.973$) + 3 explicit `rest` laps (`3 min`).
  - Rule 0A is `false` ($1.034 < 1.04$, bout length $1600\text{ m} > 1200\text{ m}$); Rule 0B is **`true`** $\implies$ deterministically classifies as **`tempo_threshold` (`Tempo / Lactate Threshold (CV)`)**! (For a runner with a slower threshold pace, e.g. `5:00 /km`, $IF_{\text{work}} = 1.13 \ge 1.04$ automatically classifies the exact same file as `interval_speed`!).

#### 7.4.4 Full Reactive Downstream Recalculation Contract

Every change to `ActivityTrimRange` deterministically recalculates the entire 4-tier dashboard:
1. **Tier 1**: Overall Health Score, 4 Pillar Sub-Scores, all 16 KPI cards (and their dynamic 3-zone tooltip targets calibrated to trimmed $\overline{v}'_{\text{GAP}}$ and updated `SessionRunType`), plus Virtual Running Coach Rules 1–5 and confirmed strengths.
2. **Tier 2 (Chart 1)**: Multi-stream time-series traces, elevation backdrop, and synchronized crosshair re-zeroed to `0.00 km` / `00:00`.
3. **Tier 3 (Charts 2–7A)**: Spring-Mass Quadrant scatter + `T1`/`T3` vector, Gait Phase & ORI Ribbon, Bilateral GCT Balance Gauge & Longitudinal Drift, Adaptive-Gate Aerobic Decoupling Regression, Speed-Stratified Pace Buckets, and Fatigue Drift Radar.
4. **Tier 4 (Chart 7B)**: Both `Auto 1 km Splits` (re-zeroed from `0.00 km`) and `FIT Laps` (real `Lap N` identity, shifted coordinates, `Partial` flags, and strictly in-range 18-column recalculation).

---

### 7.5 Bilingual (`en` / `it`) Activity Trimming Terminology Glossary

| Localization Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `trim_panel_title` | `Activity Trimming (Warm-Up & Cool-Down)` | `Taglio Attività (Riscaldamento e Defaticamento)` |
| `trim_start_label` | `Start Trim (Warm-Up Excluded)` | `Taglio Iniziale (Riscaldamento Escluso)` |
| `trim_end_label` | `End Trim (Cool-Down Excluded)` | `Taglio Finale (Defaticamento Escluso)` |
| `trim_core_window_label` | `Analyzed Core Block` | `Blocco Centrale Analizzato` |
| `trim_full_activity_label` | `Full Activity` | `Intera Attività` |
| `trim_mode_untrimmed` | `Untrimmed (Full Run)` | `Non Tagliata (Corsa Completa)` |
| `trim_mode_auto_fit` | `FIT Workout Auto-Trim` | `Taglio Auto Allenamento FIT` |
| `trim_mode_suggested` | `Trim Suggested` | `Taglio Suggerito` |
| `trim_mode_heuristic_applied` | `Suggested Trim Applied` | `Taglio Stimato Applicato` |
| `trim_mode_manual` | `Manual Trim` | `Taglio Manuale` |
| `trim_suggestion_banner_title` | `Estimated Warm-Up / Cool-Down Detected` | `Riscaldamento / Defaticamento Stimato Rilevato` |
| `trim_suggestion_apply_btn` | `Apply Suggested Trim` | `Applica Taglio Suggerito` |
| `trim_suggestion_dismiss_btn` | `Dismiss` | `Ignora` |
| `trim_reset_full_btn` | `View Full Activity` | `Mostra Intera Attività` |
| `trim_reapply_fit_btn` | `Re-Apply FIT Trim` | `Riapplica Taglio FIT` |
| `trim_workout_target_pace` | `Pace Target` | `Target Passo` |
| `trim_workout_target_hr` | `Heart Rate Target` | `Target Frequenza Cardiaca` |
| `trim_workout_target_power` | `Power Target` | `Target Potenza` |
| `trim_workout_target_open` | `Open Target` | `Target Libero` |
| `trim_workout_target_mixed` | `Mixed Targets` | `Target Misti` |
| `trim_lap_partial_badge` | `Partial` | `Parziale` |
| `trim_lap_partial_start_tooltip` | `Partial lap (trimmed at start): {TrimmedKm} km of {OrigKm} km` | `Lap parziale (tagliato all'inizio): {TrimmedKm} km su {OrigKm} km` |
| `trim_lap_partial_end_tooltip` | `Partial lap (trimmed at end): {TrimmedKm} km of {OrigKm} km` | `Lap parziale (tagliato alla fine): {TrimmedKm} km su {OrigKm} km` |
| `trim_lap_phase_warmup` | `Warm-Up` | `Riscaldamento` |
| `trim_lap_phase_active` | `Active` | `Attivo` |
| `trim_lap_phase_rest` | `Rest` | `Recupero` |
| `trim_lap_phase_cooldown` | `Cool-Down` | `Defaticamento` |
| `trim_gate_bypassed_badge` | `Warm-Up Gate: 0 min (Already Trimmed)` | `Soglia Riscaldamento: 0 min (Già Escluso)` |
| `trim_gate_scaled_badge` | `Warm-Up Gate: {Mins} min (Adjusted)` | `Soglia Riscaldamento: {Mins} min (Adattata)` |
| `trim_work_bout_decoupling_badge` | `Work-Bout Pa:Hr` | `Pa:Hr Frazioni Attive` |
| `trim_short_window_badge` | `Short Window (< 10 min)` | `Finestra Breve (< 10 min)` |


---

## 8. Sprint 5 (v1.4) — Interactive Lap Boundary Editing, Phase Assignment & Unified Split Propagation

In real-world running telemetry, Garmin `.fit` lap markers frequently suffer from missed manual lap presses, accidental button hits, unprogrammed fartlek/interval workouts, or auto-1 km laps that misalign with terrain or effort transitions. Section 8 elevates the top **Trim & Lap Editor** into the **Single Source of Truth** for lap boundaries and physiological phases across the entire RunAnalyzer dashboard, establishing exact partition invariants, phase-inheritance rules, downstream physiological effects, multi-chart propagation, and bilingual (`en`/`it`) terminology.

---

### 8.1 Canonical Editable Lap Model & Minimum Segment Invariants

#### 8.1.1 Full-Run Zero-Gap Partition (`EditableLap`) & Trim Independence

Laps always exist across the **entire raw activity distance** $[0.0,\; D_{\text{raw,total}}]$ completely independently of the active trim window $[d_{\text{trimStart}},\; d_{\text{trimEnd}}]$.

A valid editable lap partition $\mathcal{L} = (E_1, E_2, \dots, E_K)$ ($K \ge 1$) is uniquely parameterized by $K - 1$ strictly ascending **interior boundary markers** (in raw cumulative meters):

$$0.0 = b_0 < b_1 < b_2 < \dots < b_{K-1} < b_K = D_{\text{raw,total}}$$

Every `EditableLap` $E_k$ ($k \in \{1, \dots, K\}$) satisfies:
- **Sequential 1-Based Index**: `lapIndex` $= k \in \{1, \dots, K\}$ across the full raw run.
- **Exact Contiguous Partition (Zero Gaps, Zero Overlaps)**:
  $$d_{\text{start},k} = b_{k-1}, \qquad d_{\text{end},k} = b_k, \qquad d_{\text{end},k} = d_{\text{start},k+1} \;\; \forall\, 1 \le k < K$$
- **Physiological Phase Tag**: `phase` $\in \{\texttt{warmup}, \texttt{active}, \texttt{rest}, \texttt{cooldown}, \texttt{interval}, \texttt{unknown}\}$ plus `isPhaseManuallyEdited` (`bool`).
- **Session-Only Memory Invariant**: The edited partition $\mathcal{L}$ and active `LapSource` are strictly **in-memory session state** (no `localStorage` persistence; automatically reset on browser reload or upon loading a new `.fit`/`.zip` activity).

#### 8.1.2 Two Canonical Reset Sources (`LapSource`)

The editor tracks `LapSource` $\in \{\texttt{fitOriginal},\; \texttt{auto1Km},\; \texttt{custom}\}$ and exposes two one-click reset actions:

1. **`FIT Laps` (`LapSource.fitOriginal` — Initial Default on File Load)**:
   - Restores all interior boundary markers $b_1, \dots, b_{K-1}$ directly from the recorded `.fit` `lap` (#19) record-aligned cumulative end distances and restores **every lap's original resolved `.fit` phase** (`resolveLapPhase(k)` per §7.1.3: `warmup`, `active`, `rest`, `cooldown`, or `interval`), setting `isPhaseManuallyEdited = false`.
   - *Degenerate FIT Fallback*: If a `.fit` file contains `0` recorded laps (or only zero-distance laps), initialize automatically using `Auto 1 km`.
   - *Backward Compatibility*: Preserves 100% Sprint 1–4 default behavior on both `24915433799.zip` (`29` recorded Garmin 1 km FIT laps) and `25271317917.zip` (`10` structured FIT laps).

2. **`Auto 1 km` (`LapSource.auto1Km`)**:
   - Generates uniform virtual `1000.0 m` interior boundaries across the full raw activity:
     $$b_m = 1000.0 \cdot m, \qquad m = 1, 2, \dots, M = \left\lfloor \frac{D_{\text{raw,total}}}{1000.0} \right\rfloor$$
   - **Trailing Micro-Sliver Absorption Rule**: If $M \ge 1$ and the final trailing segment satisfies $(D_{\text{raw,total}} - b_M) < 50.0\text{ m}$, drop $b_M$ so the micro-sliver is absorbed into the preceding lap $E_M$ (preventing noisy sub-50 m degenerate final rows). *(Example: `28,900.38 m` $\implies$ remainder `900.38 m >= 50 m` $\implies$ `29` laps; `10,018 m` $\implies$ remainder `18 m < 50 m` $\implies$ `10` laps with Lap 10 spanning `9.00–10.02 km`).*
   - **Neutral Phase Assignment Rule (`LapPhase.unknown`)**: Every `Auto 1 km` lap is assigned **`LapPhase.unknown`** (neutral/unstructured — **not** `active`, `rest`, `warmup`, or `cooldown`).
     - *Scientific Rationale*: Assigning `LapPhase.unknown` ensures that switching a structured interval workout (such as `25271317917.zip`) to `Auto 1 km` yields clean, uniform per-kilometer telemetry without falsely triggering `Work-Bout Pa:Hr` or structured Rule `0A`/`0B` active/rest isolation.

#### 8.1.3 Minimum Lap Separation Guardrail ($\Delta d_{\min} = 50.0\text{ m}$) & Atomic Edit Rules

At endurance running speeds ($2.5\text{–}5.0\text{ m/s}$), a distance of **$\Delta d_{\min} = 50.0\text{ m}$** represents $10\text{–}20\text{ s}$ ($\sim 30\text{–}60$ footstrikes at $180\text{ spm}$)—the minimum physiological sample window required for stable Morin (2005) leg stiffness ($k_{\text{leg}}$), bilateral GCT balance ($B_L$), and smoothed grade/GAP convergence. All interactive lap mutations enforce:

$$b_k - b_{k-1} \ge \Delta d_{\min} = 50.0\text{ m} \qquad \forall\, k \in \{1, \dots, K\}$$

Any manual add, remove, move, or phase mutation transitions `LapSource` to `LapSource.custom` and obeys the following exact mathematical rules:

1. **Add Marker — Split `Lap k` at Distance $d_{\text{new}}$**:
   - **Validity Guardrail**: Permitted iff $d_{\text{new}} \in [b_{k-1} + 50.0\text{ m},\; b_k - 50.0\text{ m}]$ (which implies $b_k - b_{k-1} \ge 100.0\text{ m}$; if violated, disable the `"Add Lap Marker Here"` context menu action with an explanatory minimum-length tooltip).
   - **Partition Update**: Replaces $E_k = [b_{k-1}, b_k]$ with two contiguous laps $E'_k = [b_{k-1}, d_{\text{new}}]$ and $E'_{k+1} = [d_{\text{new}}, b_k]$.
   - **Phase Inheritance**: Both $E'_k$ and $E'_{k+1}$ inherit $E_k.\text{phase}$.
   - **Sequential Renumbering**: All laps across $[0.0, D_{\text{raw,total}}]$ are immediately renumbered sequentially `1 .. K+1`.

2. **Remove Interior Marker $b_k$ — Merge `Lap k` & `Lap k+1`**:
   - **Validity Guardrail**: Permitted for any interior marker $1 \le k \le K-1$ (activity anchors $b_0 = 0.0$ and $b_K = D_{\text{raw,total}}$ are immutable and cannot be removed).
   - **Partition Update**: Replaces $E_k = [b_{k-1}, b_k]$ and $E_{k+1} = [b_k, b_{k+1}]$ with a single merged lap $E'_k = [b_{k-1}, b_{k+1}]$.
   - **Dominant-Segment Phase Inheritance**:
     $$E'_k.\text{phase} = \begin{cases} E_{k+1}.\text{phase} & \text{if } (b_{k+1} - b_k) > (b_k - b_{k-1}) \\ E_k.\text{phase} & \text{otherwise (including exact tie)} \end{cases}$$
     *(Physiological Rationale: Absorbing a short stray lap or $150\text{ m}$ buffer into a $1600\text{ m}$ active repeat preserves the dominant segment's true training phase rather than overwriting it with the short sliver's phase; equal-length merges deterministically preserve the leading lap $E_k$'s phase).*
   - **Sequential Renumbering**: All laps across $[0.0, D_{\text{raw,total}}]$ are immediately renumbered sequentially `1 .. K-1`.

3. **Move Interior Marker $b_k$ — Resize Adjacent `Lap k` & `Lap k+1`**:
   - **Clamped Legal Corridor (Zero Marker Crossing)**:
     $$b'_k = \text{clamp}\big(d_{\text{new}},\; b_{k-1} + 50.0\text{ m},\; b_{k+1} - 50.0\text{ m}\big)$$
   - **Partition Update**: Updates $E_k.\text{endDistanceM} = b'_k$ and $E_{k+1}.\text{startDistanceM} = b'_k$, preserving both laps' phases and all sequential lap indices `1 .. K`, while recalculating all 18 biomechanical metrics for both resized laps in real time.

---

### 8.2 Manual Lap Phase Assignment & Downstream Physiological Effects

#### 8.2.1 Canonical Editable Phases (`Warm-Up`, `Active`, `Rest`, `Cool-Down`)

Via the right-click context menu on any lap segment (or on an existing lap marker), the user can assign any of the **4 canonical physiological training phases**:
- **`Warm-Up`** (`LapPhase.warmup` — Amber)
- **`Active`** (`LapPhase.active` — Emerald)
- **`Rest`** (`LapPhase.rest` — Indigo)
- **`Cool-Down`** (`LapPhase.cooldown` — Purple)

*(Unstructured laps from `Auto 1 km` [`unknown`] or Garmin default auto-laps [`interval`] remain visually neutral without a structured workout phase pill until explicitly assigned by the user).*

#### 8.2.2 Identical Downstream Physiological Activation (FIT-Originated or User-Assigned)

Downstream analytical engines evaluate the **active editable lap list's trimmed projection** (`trimmedLaps`) **uniformly**, whether phases originated from `.fit` metadata or were manually assigned by the user on an unstructured run:

1. **Structured `Work-Bout Pa:Hr` Isolation (§7.4.1)**:
   - Activated whenever `trimmedLaps` contains **$\ge 2$ laps with `phase == active` interleaved with $\ge 1$ lap with `phase == rest`** (regardless of `LapSource`).
   - Isolates Chart 5 (`H1` vs `H2` $\text{EF}_{\text{GAP}}$ decoupling) and Tier 1 KPI `4.2` strictly to active-lap samples, displaying the **`Work-Bout Pa:Hr` / `Pa:Hr Frazioni Attive`** badge.
   - If the user clears rest/active structure (e.g., resets to `Auto 1 km` or changes all `rest` laps to `active`), `Work-Bout Pa:Hr` cleanly reverts to standard post-$G_{\text{eff}}$ continuous decoupling.
2. **Structured Active-Bout `RunTypeDetector` (§7.4.3 Rules `0A`/`0B`/`0C`)**:
   - Triggered identically on user-assigned `active` + `rest` laps whenever `isRunTypeManualOverride == false`, computing $IF_{\text{work}}$ and $R_{\text{HR,work}}$ strictly across `active` laps to distinguish cruise intervals (`tempo_threshold`) from $\dot{V}\text{O}_2\text{max}$ repeats (`interval_speed`).
3. **Full Tier 1 Recalculation**:
   - Any resulting change in `Work-Bout Pa:Hr` or auto-detected `SessionRunType` immediately updates the Overall Health Score, 4 Pillar Sub-Scores, all 16 KPI dynamic 3-zone thresholds, and Virtual Running Coach Rules 1–5.

#### 8.2.3 Non-Intrusive Phase-to-Trim Separation & Optional `Apply Phase Trim`

- **Zero Forced Slider Jumps**: Manually assigning `Warm-Up` or `Cool-Down` to any lap **must NEVER automatically move or snap the user's Bottom-Lane Trim Sliders**. The trim window remains 100% under the user's explicit control.
- **Dynamic Optional `Apply Phase Trim` (`Applica Taglio Fasi`) Action**:
  - RunAnalyzer continuously evaluates §7.1.3's contiguous leading-`Warm-Up` prefix and trailing-`Cool-Down` suffix detection (subject to the exact same core-block safety guardrail: $\ge 1$ core lap, $D_{\text{core}} \ge \max(400\text{ m}, 0.15 \cdot D_{\text{raw,total}})$, $T_{\text{core}} \ge 120\text{ s}$) over the **current editable lap list $\mathcal{L}$**.
  - Whenever valid leading `Warm-Up` and/or trailing `Cool-Down` phase boundaries exist in $\mathcal{L}$ that differ from the active trim window by $> 5.0\text{ m}$, the editor offers a one-click **`Apply Phase Trim`** (`Applica Taglio Fasi`) button (unifying and generalizing Sprint 4's `Re-Apply FIT Trim` button).
  - If clicked by the user with a leading `Warm-Up` block $\ge 180\text{ s}$, the Adaptive Warm-Up Gate (§7.4.1) sets cleanly to $G_{\text{eff}} = 0.0\text{ s}$ (recognizing that the athlete explicitly excluded their warm-up phase).

---

### 8.3 Unified Single Source of Truth Propagation Across Charts 1, 3, 4, 5 & 7B

Every lap edit, phase assignment, reset (`FIT Laps` / `Auto 1 km`), or trim slider change executes a single deterministic projection pipeline:

$$\mathcal{L} \;\big(\text{Full-Run } \texttt{editableLaps} \text{ on } [0.0, D_{\text{raw,total}}]\big) \xrightarrow{\text{Slice by } [d_{\text{trimStart}},\, d_{\text{trimEnd}}]} \mathcal{L}' \;\big(\text{Canonical } \texttt{trimmedLaps}\big)$$

Every element $S_j \in \mathcal{L}'$ preserves:
- Its full-run sequential `lapIndex` (e.g., if `Lap 1` and `Lap 2` precede $d_{\text{trimStart}}$, the first visible lap in $\mathcal{L}'$ is **`Lap 3`**);
- Its shifted re-zeroed span $[d'_{\text{start},j},\; d'_{\text{end},j}] \subseteq [0.0,\; D'_{\text{trimmed}}]$;
- Its `isPartial` flag ($5.0\text{ m}$ boundary tolerance per §7.3.3);
- Its `phase` tag;
- All **18 biomechanical & physiological columns** strictly recalculated from in-range active samples ($d_{\text{intStart},j} \le d_i \le d_{\text{intEnd},j}$).

#### 8.3.1 Dashboard-Wide Chart Propagation Contract

| Dashboard Component | Unified Data Binding from `trimmedLaps` ($\mathcal{L}'$) |
| :--- | :--- |
| **Tier 4 — Chart 7B (`Splits & Laps Heatmap Table`)** | Consumes $\mathcal{L}'$ directly as its sole row source. The redundant internal `Auto 1 km Splits \| Recorded FIT Laps` segmented toggle is **removed** and replaced by a read-only source indicator pill (`FIT Laps (N)` / `Auto 1 km (N)` / `Custom Laps (N)`). Displays `Lap N`, shifted span, phase pill, `Partial` badge, and all 18 recalculated columns. |
| **Tier 2 — Chart 1 (`Synchronized Time-Series Explorer`)** | Overlays subtle vertical dashed boundary lines at every interior lap boundary $d'_{\text{end},j} \in (0,\; D'_{\text{trimmed}})$ (or projected trimmed elapsed time $\tau'_{\text{end},j}$ when X-axis = `Time`), topped with compact **`L2`**, **`L3`**, ... annotations matching Chart 7B's exact numbering. *Decluttering Guard*: When horizontal spacing between consecutive labels is $< 28\text{ px}$ (e.g., 29 laps on a long run), render all faint dashed lines ($\sim 18\%$ opacity) while thinning top labels dynamically so text never overlaps. |
| **Tier 3 — Chart 3 (`Gait Phase, Duty Factor & ORI Ribbon`)** | Consumes $\mathcal{L}'$ directly: each stacked Stance ($t_c$) + Flight ($t_f$) bar and ORI curve vertex maps 1-to-1 to a lap in $\mathcal{L}'$ (labeled `L2`, `L3`, ...; partial laps marked with `*`). Splitting, merging, moving a marker, or switching `FIT Laps` $\leftrightarrow$ `Auto 1 km` updates Chart 3 immediately in lockstep. |
| **Tier 3 — Chart 4 (`L/R GCT Balance Gauge & Longitudinal Drift`)** | Bottom diverging longitudinal asymmetry bar chart consumes $\mathcal{L}'$ directly (`L2`, `L3`, ...), exposing bilateral stance asymmetry changes across custom workout intervals (e.g., comparing `Active` repeats vs. `Rest` jogs). |
| **Tier 3 — Chart 5 (`Aerobic Decoupling`) & Tier 1 (`Health Scores`, `16 KPIs`, `Coach`, `RunType`)** | Evaluates `Work-Bout Pa:Hr` isolation, Adaptive Warm-Up Gate ($G_{\text{eff}}$), and `RunTypeDetector` Rules `0A`/`0B` directly from $\mathcal{L}'$'s `active`/`rest` structure, keeping all scores, targets, and coaching prescriptions 100% synchronized. |

#### 8.3.2 Worked Verification Scenarios on Real Fixtures

1. **Scenario A — `test/fixtures/25271317917.zip` (`4x1600m Threshold`) Interactive Split, Reset & Restore**:
   - **Initial Load (`FIT Laps`, Auto-Trimmed)**: `10` raw FIT laps, auto-trimmed to `Laps 2–8` (`7.91 km`, `7` laps across Charts 3, 4, 7B; `6` interior dashed markers in Chart 1; `Work-Bout Pa:Hr = 0.80%`; `Tempo / Lactate Threshold (CV)`).
   - **Split `Lap 2` Mid-Repeat**: Right-clicking inside `Lap 2` at `2.71 km` (`800 m` into the first `1600 m` repeat) and selecting **`Add Lap Marker Here`** splits `Lap 2` into two `800 m` `Active` laps (`Lap 2` & `Lap 3`), renumbering subsequent laps sequentially (`11` raw laps; `8` trimmed laps `Lap 2`–`Lap 9` in Charts 3, 4, 7B; `7` interior dashed dividers in Chart 1), with all 18 biomechanical columns recomputed independently for each `800 m` half.
   - **Switch to `Auto 1 km`**: Replaces laps with `12` neutral `1.00 km` laps (`LapPhase.unknown`), projected across `[1.91, 9.82] km` into `Lap 2 [Partial 0.00–0.09 km]`, `Laps 3–9 [Full 1.00 km]`, and `Lap 10 [Partial 7.09–7.91 km]`; `Work-Bout Pa:Hr` cleanly deactivates (`false`) because `Auto 1 km` laps carry neutral phase.
   - **Reset to `FIT Laps`**: Instantly restores all `10` original FIT laps, original phases (`Warm-Up`, `Active`, `Rest`, `Cool-Down`), and `Work-Bout Pa:Hr = 0.80%`.

2. **Scenario B — `test/fixtures/24915433799.zip` (Unstructured `28.90 km` Long Run) Manual Phase Tagging & Merge**:
   - **Merge `Lap 1` + `Lap 2`**: Right-clicking boundary marker `1.00 km` and selecting **`Remove Marker (Merge Laps)`** merges them into a single `2.00 km` `Lap 1` and renumbers remaining laps sequentially (`28` total laps).
   - **Label `Lap 1` as `Warm-Up`**: Right-clicking `Lap 1` and setting phase to `Warm-Up` updates the top lane phase ribbon to Amber without jumping the bottom trim sliders, while exposing the one-click **`Apply Phase Trim`** button (`0.00 -> 2.00 km`) for optional user-triggered alignment.

---

### 8.4 Bilingual (`en` / `it`) Interactive Lap Editor Terminology Glossary

| Localization Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `trim_lap_editor_title` | `Activity Trim & Lap Editor` | `Editor Taglio e Lap Attività` |
| `lap_source_fit_btn` | `FIT Laps` | `Lap FIT` |
| `lap_source_auto1km_btn` | `Auto 1 km` | `Auto 1 km` |
| `lap_source_badge_fit` | `FIT Laps ({Count})` | `Lap FIT ({Count})` |
| `lap_source_badge_auto1km` | `Auto 1 km ({Count})` | `Auto 1 km ({Count})` |
| `lap_source_badge_custom` | `Custom Laps ({Count})` | `Lap Personalizzati ({Count})` |
| `lap_editor_hint_bar` | `Drag top pins to adjust laps • Right-click track to add, remove, or label phases` | `Trascina i pin in alto per spostare i lap • Clic destro per aggiungere, rimuovere o cambiare fase` |
| `lap_ctx_add_marker` | `Add Lap Marker Here ({Km} km)` | `Aggiungi Separatore Lap qui ({Km} km)` |
| `lap_ctx_add_marker_disabled` | `Too close to boundary (min 50 m lap)` | `Troppo vicino al bordo (lap minimo 50 m)` |
| `lap_ctx_remove_marker` | `Remove Marker (Merge Lap {Left} & Lap {Right})` | `Rimuovi Separatore (Unisci Lap {Left} e Lap {Right})` |
| `lap_ctx_change_phase_header` | `Set Phase for Lap {LapIndex}` | `Imposta Fase per Lap {LapIndex}` |
| `lap_ctx_change_phase_left` | `Set Phase for Lap {LapIndex} (Left)` | `Imposta Fase per Lap {LapIndex} (Sinistra)` |
| `lap_ctx_change_phase_right` | `Set Phase for Lap {LapIndex} (Right)` | `Imposta Fase per Lap {LapIndex} (Destra)` |
| `lap_phase_warmup` | `Warm-Up` | `Riscaldamento` |
| `lap_phase_active` | `Active` | `Attivo` |
| `lap_phase_rest` | `Rest` | `Recupero` |
| `lap_phase_cooldown` | `Cool-Down` | `Defaticamento` |
| `lap_phase_neutral` | `Unstructured` | `Non Strutturato` |
| `lap_apply_phase_trim_btn` | `Apply Phase Trim` | `Applica Taglio Fasi` |
| `lap_drag_tooltip` | `Lap {Left} / Lap {Right} boundary: {Km} km` | `Confine Lap {Left} / Lap {Right}: {Km} km` |
| `lap_synced_from_editor_hint` | `Synced with Trim & Lap Editor` | `Sincronizzato con Editor Taglio e Lap` |
| `trim_legend_gap_speed` | `GAP Speed` | `Passo GAP` |
| `trim_legend_heart_rate` | `Heart Rate` | `Freq. Cardiaca` |


---

## 9. Sprint 6 (v1.5) — Mobile Visualization, Chart Readability & Scientific Fidelity Guidelines

Deploying RunAnalyzer publicly on smartphones introduces narrow portrait viewports (`375–390 px`, yielding `~300–350 px` inner chart canvas widths), landscape smartphones (`~812 px`), and touch-first interaction without mouse hover. Section 9 establishes the mandatory biomechanical visualization standards, mathematical axis bug fixes, scientific tooltip retention contracts, and responsive table/editor invariants so that mobile analysis delivers **100% laboratory fidelity** with zero clipped late-run fatigue data, zero label collisions, and zero desktop regressions (`>= 1024 px`).

### 9.1 Mobile Chart Readability & Axis Density Standards (`~300–350 px` Plot Width)

#### 9.1.1 Chart 1 — `Multi-Stream Synchronized Time-Series Explorer` (`SynchronizedExplorerChart`)
1. **Externalized Series Legend (Zero Y-Axis Collision)**: Move the primary/secondary series legend (`— Primary  --- Secondary`) out of the canvas top band (`y = 6 px`) into a dedicated compact `Wrap` row directly above the canvas, reserving canvas top corners exclusively for Y-axis upper bounds.
2. **Vertical Plot Envelope & Terrain Separation**: Minimum canvas height `>= 220 px` on mobile portrait (`240–280 px` on tablet/desktop); shaded elevation backdrop capped to bottom `<= 28%` of canvas height.
3. **`L*` Lap Divider & Tag Decluttering Guard**: Render all faint vertical dashed interior lap dividers (`~18–22%` opacity); apply responsive horizontal tag clearance guard `>= 36.0 px` on narrow viewports (`< 600 px`; `>= 28.0 px` on desktop), positioned strictly below `y >= 22.0 px` with safe left/right margins (`>= 44 px`).
4. **Touch Crosshair Scrubbing & Compact Readout**: Support tap-down and horizontal drag scrubbing (without hijacking vertical page scroll) paired with a compact, non-overflowing live readout strip above the chart.

#### 9.1.2 Charts 3 & 4 — `GaitDutyRibbonChart` & `GctAsymmetryChart` (Zero Late-Run Clipping Invariant)
- **Clinical Invariant — Never Clip Trailing Fatigued Splits ($T_3$)**: Rightmost bar must ALWAYS satisfy `M_left + N * w_bar + (N - 1) * g_bar + M_right <= W_canvas`.
- **Two-Tier Adaptive Geometry & Horizontal Scroll Threshold**: Compact side margins on mobile (`12–16 px` on `< 600 px`); `w_min = 7.0 px`, `g_min = 2.0 px` (`p_min = 9.0 px/split`, scroll pitch `p_scroll >= 12.0–14.0 px/split`). Fit-to-width when `2*M_side + N*p_min <= W_viewport`; otherwise wrap in `SingleChildScrollView(scrollDirection: Axis.horizontal)` with `W_canvas = max(W_viewport, 2*M_side + N*p_scroll)` and swipe affordance cue (`"Swipe to inspect all {Count} laps →"` / `"Scorri per vedere tutti i {Count} lap →"`).
- **Chart 3**: Exact `t_c`/`t_f` proportions, continuous red ORI line across all `N` laps with scaled mobile dot radius (`2.5–3.0 px`), `Wrap` legend.
- **Chart 4**: Full-width `50.0%` reference line with clear `L`/`R` polarity cues, stacked top Bilateral Balance summary header on `< 600 px`, `Wrap` legend.
- **Unified X-Axis `L*` Label Guard**: `>= 4–6 px` spacing preserving first and last lap anchors.

#### 9.1.3 Chart 6 — `Speed-Stratified Biomechanical Profile` (`PaceBucketProfileChart`)
- On `< 480 px`, render X-axis pace bucket labels rotated `-35°` to `-45°` (bottom margin `42–48 px`) OR compact 2-line stacked (`"4:45\n-5:00"`), with `>= 4 px` collision fallback (thinning to every 2nd bucket preserving first/last, or horizontal scroll at `>= 48 px/bucket`). Preserve monotonic speed ordering and leg-length-calibrated `SPM_ref(v)` overlay.

#### 9.1.4 Chart 7A — `Biomechanical Fatigue Drift Radar` (`FatigueDriftRadarChart`)
- **Quadrant-Aware Vertex Label Anchoring**: Top centered above, Bottom centered below, Right vertices left-aligned outside (`pt.dx + 8`, bounded `maxWidth`), Left vertices right-aligned outside (`pt.dx - 8`, bounded `maxWidth` with 2-line soft wrap). Side-label budget `>= 72–82 px`/side, canvas height `>= 230–250 px`, hexagon radius `>= 56–65 px`. Preserve all 6 bilingual axis names (`EN` & `IT`) verbatim; `Wrap` legend for `T1`/`T3`.

### 9.2 Chart 1 Primary Y-Axis Min/Max Label Inversion Fix & `gctBalance` Reference Line
1. Fix `synchronized_explorer_chart.dart:436-441`: keep `_formatPace(minPrimary)` at top and `_formatPace(maxPrimary)` at bottom for `paceGap`; for all 6 non-`paceGap` tracks (`heartRate`, `powerRe`, `cadenceStep`, `gctFlight`, `stiffnessVo`, `gctBalance`), swap to **`maxPrimary` at TOP** and **`minPrimary` at BOTTOM**.
2. For `gctBalance`, expand primary Y-axis bounds to include `50.0%` (`minY = min(minVal, 49.5)`, `maxY = max(maxVal, 50.5)`) and plot the dashed `50% Symmetric` reference line on that shared primary scale instead of pinning it to the bottom (`y = 0.84h`).

### 9.3 Scientific Tooltip & 3-Zone Fidelity in Mobile Bottom Sheets
- Zero-truncation contract on touch/narrow viewports (`< 1024 px`): tap-triggered scrollable modal bottom sheets (`showModalBottomSheet`) retaining 100% of Title + Formula, Section 1 (What It Is), Section 2 (Running Impact), all 3 dynamic zones (`Optimal`, `Monitor`, `Action Needed`), and `Calibration Drivers` (plus full 3-section `ⓘ How to Read` guides and `Partial` badge details). Desktop hover (`>= 1024 px`) unchanged.

### 9.4 Tier 4 Splits Table Mobile Hierarchy, Frozen `SPLIT` Column & Mobile Lap Editor Invariants
- Freeze Column 1 (`SPLIT`, `~112–132 px`, subtle right shadow divider) displaying all 4 clinical identifiers (Lap/Km #, Phase pill, tappable `Partial` badge, shifted `start–end km` span) with strictly synchronized `headingRowHeight` and `dataRowHeight` across frozen and scrolling columns (2–18). Retain all 15 color-coded heatmap cells untruncated + touch bottom sheet on all 18 column headers.
- Mobile `"Edit Laps"` list sheet and touch bottom menu enforce 100% of §8.1–8.3 biomechanical invariants (`50.0 m` min lap length, zero-gap partition, dominant-segment phase inheritance, zero forced trim-slider jumps, unified real-time dashboard sync).

### 9.5 Bilingual (`en` / `it`) Sprint 6 Mobile UI & Chart Cue Glossary
- `mobile_chart_swipe_laps_hint`: `Swipe to inspect all {Count} laps →` / `Scorri per vedere tutti i {Count} lap →`
- `mobile_table_scroll_metrics_hint`: `Scroll metrics →` / `Scorri metriche →`
- `mobile_explorer_touch_hint`: `Tap or drag chart to inspect` / `Tocca o trascina sul grafico per ispezionare`
- `mobile_edit_laps_btn`: `Edit Laps` / `Modifica Lap`
- `mobile_sheet_close_btn`: `Close` / `Chiudi`


---

## 10. Sprint 7 (v1.6) — Lap-Phase Activity Filtering, Non-Contiguous Biomechanics & Heuristic Lap Tagging

Real-world structured running sessions (e.g., `4x1600m Threshold + 3 min Rest` in `test/fixtures/25271317917.zip`, fartleks, and track intervals) alternate high-intensity work bouts with slow recovery jogs or standing pauses. Continuous start/end trim sliders (`[d_trimStart, d_trimEnd]`, §7.3) cannot exclude interleaved `Rest` laps (`Laps 3, 5, 7`), causing recovery-jog mechanics to contaminate run-wide averages, Tier 1 Health Pillar Scores, Virtual Coach rules, and Charts 1–7B.

Section 10 **supersedes continuous start/end trim sliders (§7.3) and `Partial` mid-lap cuts** with **Lap-Phase-Based Activity Filtering** directly coupled to the full-run `EditableLap` & Phase Editor (§8), establishing exact phase-filter defaults, heuristic-to-lap creation rules, hybrid per-lap overrides, discontinuity-safe kinematics for non-contiguous bouts, reformulated `G_eff` / `Pa:Hr` / `BFDI` equations, Chart 1–7B coordinate conventions, fixture validation targets, and bilingual (`en`/`it`) terminology.

---

### 10.1 Canonical Phase Filter Model, Visibility & Default Selection Rules

#### 10.1.1 Canonical 5-Group Phase Mapping (`PhaseFilterGroup`)

Every full-run `EditableLap` $E_k \in \mathcal{L} = (E_1, \dots, E_K)$ carries a fine-grained `LapPhase` enum. For filtering and visual grouping, map `LapPhase` deterministically onto **5 canonical UI Phase Filter Groups** via $\phi(\text{LapPhase}) \to \text{PhaseFilterGroup}$:

| Canonical Filter Group | Enum Key | Mapped `LapPhase` Values | Semantic Color | Physiological Role |
| :--- | :--- | :--- | :--- | :--- |
| **Warm-Up** | `warmup` | `LapPhase.warmup` | Amber | Progressive metabolic & neuromuscular ramp-up |
| **Active** | `active` | `LapPhase.active` | Emerald | Structured primary work bouts / repeats |
| **Rest** | `rest` | `LapPhase.rest`, `LapPhase.recovery` | Indigo | Interleaved recovery jogs or standing pauses |
| **Cool-Down** | `cooldown` | `LapPhase.cooldown` | Purple | Voluntary post-workout unloading & HR recovery |
| **Unstructured** | `unstructured` | `LapPhase.interval`, `LapPhase.unknown` | Neutral Slate | Free-run, Garmin auto-1 km laps, or `Auto 1 km` splits |

*(Physiological Rationale: FIT `intensity == 1` [`rest`] and `intensity == 4` [`recovery`] represent the same physiological recovery state; FIT `intensity == 5` [`interval`, emitted by Garmin watches on unstructured 1 km auto-laps such as `24915433799.zip`] and `LapPhase.unknown` represent unstructured running.)*

#### 10.1.2 Dynamic Filter Chip Visibility

- **Present-Only Rule**: Render **ONLY** the `PhaseFilterGroup` chips currently present in `editableLaps` ($\mathcal{P}_{\text{present}} = \{ \phi(E_k.\text{phase}) : E_k \in \mathcal{L} \}$), ordered canonically: `Warm-Up` $\rightarrow$ `Active` $\rightarrow$ `Rest` $\rightarrow$ `Cool-Down` $\rightarrow$ `Unstructured`.
- **Live Chip Telemetry**: Each chip displays its localized phase label, live lap count, and summed distance (e.g., `Active (4 • 6.38 km)`). When a per-lap override creates a partial inclusion within a phase (§10.3), display `included/total` counts (e.g., `Active (3/4 • 4.78 km)`).
- **Single-Phase Activity Display**: When $|\mathcal{P}_{\text{present}}| = 1$ (e.g., `24915433799.zip` on load: `Unstructured (29 • 28.90 km)`), display the single chip locked-on (`active`, non-deselectable per §10.8.1) so the runner immediately sees that 100% of laps are included.

#### 10.1.3 Deterministic Default Selection Rules (`defaultSelectedPhases`)

Let $\mathcal{P}_{\text{nonEmpty}} \subseteq \mathcal{P}_{\text{present}}$ be the subset of present phase groups containing at least one lap with $\ge 1$ `isRunningActive` sample. For any group $P$, let $D_P$ and $T_P$ denote its summed raw distance and active running seconds. Evaluate top-to-bottom on file load and resets:

1. **Rule D1 — Structured Workout (`Active` Present & Qualifying)**:
   - **Condition**: `active` $\in \mathcal{P}_{\text{nonEmpty}}$ **and** either `active` is the sole non-empty group OR $(D_{\text{active}} \ge \max(400.0\text{ m},\; 0.15 \cdot D_{\text{raw,total}}) \;\land\; T_{\text{active}} \ge 120.0\text{ s})$.
   - **Default Selection**: **`{ active }` ONLY** (`Warm-Up`, `Rest`, `Cool-Down`, and any stray `Unstructured` laps start **excluded**).
   - *Empirical Effect on `25271317917.zip`*: Automatically isolates `Laps 2, 4, 6, 8` (`6.38 km`, `4:26–4:27 /km`, `161 bpm`), completely eliminating recovery-jog contamination (`Laps 3, 5, 7`) from every KPI, Health Score, Virtual Coach rule, and Chart 1–7B.
2. **Rule D2 — Semi-Structured Run (`Unstructured` Core with `Warm-Up` and/or `Cool-Down`)**:
   - **Condition**: Rule D1 did not trigger, `unstructured` $\in \mathcal{P}_{\text{nonEmpty}}$, (`warmup` $\in \mathcal{P}_{\text{present}}$ $\lor$ `cooldown` $\in \mathcal{P}_{\text{present}}$), and $(D_{\text{unstr}} \ge \max(400.0\text{ m},\; 0.15 \cdot D_{\text{raw,total}}) \;\land\; T_{\text{unstr}} \ge 120.0\text{ s})$.
   - **Default Selection**: **`{ unstructured }`** (`Warm-Up`, `Cool-Down`, and `Rest` excluded).
3. **Rule D3 — Pure Unstructured Run / Fallback**:
   - **Condition**: Otherwise (including `24915433799.zip` on load and `Auto 1 km` reset).
   - **Default Selection**: **All non-empty present groups ($\mathcal{P}_{\text{nonEmpty}}$)** — `100%` of laps included, guaranteeing **exact Sprint 1–6 baseline invariance** (`28.90 km`, `84/100` on `24915433799.zip`).
4. **Reset & Quick-Filter Actions**:
   - **`FIT Laps` Reset**: Restores original `.fit` lap boundaries & resolved phases (`LapSource.fitOriginal`), clears all per-lap overrides (§10.3), and re-evaluates `defaultSelectedPhases(editableLaps)`.
   - **`Auto 1 km` Reset**: Generates uniform `1000.0 m` `LapPhase.unknown` (`unstructured`) laps (`LapSource.auto1Km`, §8.1.2), clears all per-lap overrides, and selects `{ unstructured }`.
   - **Quick-Filter Shortcuts**: Whenever the activity is partially filtered, expose a one-click **`All Laps`** (`Tutti i Lap`) button (selects all present phases and clears all per-lap overrides); when `active` laps exist and the current selection differs from `{ active }`, expose a one-click **`Active Only`** (`Solo Attivi`) shortcut.

#### 10.1.4 Interactive Phase-Mutation Coupling Rules

When the user manually changes `Lap k`'s phase from $p_{\text{old}} = \phi(\text{oldPhase})$ to $p_{\text{new}} = \phi(\text{newPhase})$ (while current selection is $S$):

1. **Clear Per-Lap Override on `Lap k`**: Remove any manual per-lap inclusion override on `Lap k` so it cleanly follows its newly assigned phase.
2. **Prune Empty Old Phase**: If no laps remain with phase group $p_{\text{old}}$, remove $p_{\text{old}}$ from $S$.
3. **Newly Introduced Phase ($p_{\text{new}} \notin \mathcal{P}_{\text{present,before}}$)**:
   - If $p_{\text{new}} \in \{\texttt{warmup},\; \texttt{cooldown},\; \texttt{rest}\}$: **Initialize $p_{\text{new}}$ as EXCLUDED ($p_{\text{new}} \notin S$)** *provided* the remaining included laps still contain $\ge 1$ active running sample. *(Ergonomic & Clinical Rationale: Tagging `Lap 1` as `Warm-Up` on an unstructured run or tagging recovery jogs as `Rest` on a fartlek immediately excludes them from core analytics in a single gesture, while surfacing the unchecked chip for 1-click re-inclusion.)* If excluding $p_{\text{new}}$ would violate the non-empty active guardrail (§10.8.1), include $p_{\text{new}}$ automatically.
   - If $p_{\text{new}} \in \{\texttt{active},\; \texttt{unstructured}\}$: **Initialize $p_{\text{new}}$ as INCLUDED ($p_{\text{new}} \in S$)**.
4. **Pre-Existing Phase ($p_{\text{new}} \in \mathcal{P}_{\text{present,before}}$)**:
   - **Preserve $p_{\text{new}}$'s current toggle state in $S$** without flipping it (e.g., if `Warm-Up` is already excluded and the user tags `Lap 2` as `Warm-Up`, `Lap 2` cleanly joins `Lap 1` as excluded).
   - Enforce §10.8.1: if moving `Lap k` into an excluded phase leaves `0` included active samples, automatically toggle $p_{\text{new}}$ ON to prevent an empty state.

---

### 10.2 Heuristic Auto-Detect Warm-Up / Cool-Down → Lap Creation & Tagging Rules

On unstructured runs, the validated **Dual-Signal `GAP + HR` Estimator + Mandatory Anti-Fatigue Guard (§7.2.1–7.2.4)** is retained verbatim to compute candidate distances $d_{\text{wu}}$ and/or $d_{\text{cd}}$. Instead of moving trim sliders, applying the suggestion mutates `editableLaps` directly into editable, revertible laps:

#### 10.2.1 Boundary Insertion & Nearby-Marker Snap Tolerance ($\epsilon_{\text{snap}} = 120.0\text{ m}$)

Because §7.2 operates on **30-second active bins** ($\sim 90\text{–}120\text{ m}$ spatial quantization at endurance speeds), inserting a boundary within $\le 120\text{ m}$ of an existing lap marker creates artificial quantization slivers rather than true physiological transitions:

1. **Leading Warm-Up Boundary ($d^*_{\text{wu}}$)** (when §7.2 detects a valid $d_{\text{wu}}$):
   - Find the nearest existing interior boundary $b_{\text{near}} = \arg\min_{b_m \in \{b_1, \dots, b_{K-1}\}} |d_{\text{wu}} - b_m|$.
   - **Snap Rule**: If $|d_{\text{wu}} - b_{\text{near}}| \le \epsilon_{\text{snap}} = 120.0\text{ m}$, $b_{\text{near}} \ge 500.0\text{ m}$, and the remaining core satisfies §7.2.2's Minimum Preserved Core Block ($\ge \max(900\text{ s}, 50\%\text{ time})$ and $\ge \max(2000\text{ m}, 50\%\text{ dist})$), set $d^*_{\text{wu}} = b_{\text{near}}$ (reuse existing marker).
   - **Split Rule**: Otherwise, insert a new interior boundary marker at $d^*_{\text{wu}} = d_{\text{wu}}$ (guaranteed $\ge 120.0\text{ m} > \Delta d_{\min} = 50.0\text{ m}$ from both adjacent boundaries).
2. **Trailing Cool-Down Boundary ($d^*_{\text{cd}}$)** (when §7.2 detects a valid $d_{\text{cd}}$ passing the Anti-Fatigue Guard):
   - Symmetric snap rule: snap to $b_{\text{near}}$ iff $|d_{\text{cd}} - b_{\text{near}}| \le 120.0\text{ m}$, $(D_{\text{raw,total}} - b_{\text{near}}) \ge 500.0\text{ m}$, and core preservation passes; otherwise insert a new marker at $d^*_{\text{cd}} = d_{\text{cd}}$.

#### 10.2.2 Phase Consolidation, Core Phase Preservation & Post-Apply State

1. **Single-Block Consolidation**:
   - **Warm-Up**: Remove all interior markers strictly inside $(0.0,\; d^*_{\text{wu}})$, consolidating $[0.0,\; d^*_{\text{wu}}]$ into a **single `Warm-Up` lap (`Lap 1`)** with `phase = LapPhase.warmup` and `isPhaseManuallyEdited = true`.
   - **Cool-Down**: Remove all interior markers strictly inside $(d^*_{\text{cd}},\; D_{\text{raw,total}})$, consolidating $[d^*_{\text{cd}},\; D_{\text{raw,total}}]$ into a **single `Cool-Down` lap (`Lap K'`)** with `phase = LapPhase.cooldown` and `isPhaseManuallyEdited = true`.
   - *Scientific & Ergonomic Rationale*: Mirrors real Garmin structured workouts (`25271317917.zip` has one `Lap 1: Warm-Up`) and exposes a single unconstrained draggable pin at $d^*_{\text{wu}}$ (and $d^*_{\text{cd}}$) with zero trapped interior pins, while leaving every core lap boundary inside $[d^*_{\text{wu}},\; d^*_{\text{cd}}]$ completely untouched!
2. **Core Lap Phase Invariant**: All laps strictly inside $[d^*_{\text{wu}},\; d^*_{\text{cd}}]$ **retain their original phase** (remaining `Unstructured` on unstructured runs — **never** falsely promoted to `Active`).
3. **Renumbering & Source**: Renumber all laps sequentially `1 .. K'`, set `LapSource = LapSource.custom`, clear per-lap overrides, and set `selectedPhases = P_nonEmpty \ { warmup, cooldown }` (auto-excluding the newly created `Warm-Up` / `Cool-Down` laps).
4. **Banner Eligibility & Reversibility**:
   - Display the non-intrusive Heuristic Suggestion Banner **only** when `editableLaps` currently contains **zero** `Warm-Up` laps AND **zero** `Cool-Down` laps, and §7.2 returns a valid suggestion (`hasSuggestedWarmup || hasSuggestedCooldown`).
   - Clicking **`FIT Laps`** or **`Auto 1 km`** reverts cleanly to the original partition in 1 click.

---

### 10.3 Hybrid Two-Level Lap Inclusion Model (Phase Filter Chips + Per-Lap Override)

**Definitive Sports-Science Recommendation**: Implement a **Hybrid Two-Level Inclusion Model** combining **Primary Phase Filter Chips** with a **Secondary Per-Lap Include/Exclude Override** — NOT pure phase-only filtering.

- **Clinical Justification**: Real-world running activities frequently require excluding a single anomalous lap without corrupting its physiological phase label (e.g., excluding a single traffic-light or GPS-glitched `Lap 14` on an unstructured long run without mislabeling it as `Rest`, or excluding `Lap 2` from a `4x1600m` session to inspect Repeats 2–4 cleanly).
- **Exact State Model**:
  - Level 1 (Primary): `Set<PhaseFilterGroup> selectedPhases`
  - Level 2 (Secondary Override): `Map<int, bool> lapInclusionOverrides` keyed by full-run `lapIndex` $k$ (`true` = force-include, `false` = force-exclude, absent = inherit from `selectedPhases`).
  - **Canonical Effective Inclusion Predicate** (sole inclusion contract consumed by all downstream engines):
    $$\text{isIncluded}(E_k) = \begin{cases} \texttt{lapInclusionOverrides}[k] & \text{if } k \in \texttt{lapInclusionOverrides} \\ \phi(E_k.\text{phase}) \in \texttt{selectedPhases} & \text{otherwise} \end{cases}$$
- **Tri-State Phase Chip Click Semantics**:
  - Clicking Phase Chip $P$ **clears all entries in `lapInclusionOverrides` belonging to laps of phase $P$**, and:
    - If **all** laps of phase $P$ were included $\implies$ removes $P$ from `selectedPhases` (deselects all of $P$, subject to §10.8.1).
    - If **none** OR **only a subset (partial)** of laps of phase $P$ were included $\implies$ adds $P$ to `selectedPhases` (selects all of $P$).
- **Structural Edit Coupling**:
  - **Split `Lap k`**: Both resulting laps inherit `Lap k`'s effective inclusion state (preserving overrides if distinct from phase default) and shift subsequent override keys $+1$.
  - **Merge `Lap k` & `Lap k+1`**: Merged lap inherits the dominant segment's effective inclusion state (matching §8.1.3) and shifts subsequent override keys $-1$.
  - **Re-Tag Phase / Reset (`FIT Laps`, `Auto 1 km`, `All Laps`)**: Clears the affected override(s) cleanly.
- **UI Placement (Zero Clutter)**: Primary Phase Filter Chips sit in the top Editor Bar; Per-Lap Exclude/Include lives inside the Desktop Editor Track right-click context menu and the Mobile `Edit Laps` sheet switch (where all full-run laps are always accessible).

---

### 10.4 Exact Discontinuity-Safe Mathematics for Non-Contiguous Filtered Laps

Let the chronologically ordered included laps be $\mathcal{L}_{\text{inc}} = (E_{k_1}, E_{k_2}, \dots, E_{k_m})$ ($1 \le k_1 < \dots < k_m \le K$, $m \ge 1$).

#### 10.4.1 Contiguous Block Partitioning & Half-Open Sample Ownership

1. **Maximal Contiguous Blocks ($\mathcal{B}_1, \dots, \mathcal{B}_C$)**: Group consecutive laps $E_{k_r}, E_{k_{r+1}} \in \mathcal{L}_{\text{inc}}$ into the **same** contiguous block iff $k_{r+1} = k_r + 1$. Whenever $k_{r+1} > k_r + 1$, record an **Exclusion Discontinuity** $\mathcal{G}_r$ representing skipped laps $\{E_{k_r+1}, \dots, E_{k_{r+1}-1}\}$ with skipped distance $\Delta d_{\text{gap},r} = d_{\text{start},k_{r+1}} - d_{\text{end},k_r}$ and skipped lap count $n_{\text{gap},r} = k_{r+1} - k_r - 1$.
2. **Half-Open Sample Ownership (Zero Double-Counting)**: Each raw cleaned record $r_i$ at raw cumulative distance $d_{\text{raw},i}$ belongs to **at most one** lap $E_k$:
   - For $1 \le k < K$: $d_{\text{start},k} \le d_{\text{raw},i} < d_{\text{end},k}$
   - For $k = K$: $d_{\text{start},K} \le d_{\text{raw},i} \le d_{\text{end},K}$
   - Tag every included sample $s_i$ with immutable `lapIndex` ($k$), `segmentId` ($c \in \{1, \dots, C\}$), raw coordinates $(d_{\text{raw},i}, t_{\text{raw},i})$, and **concatenated analyzed coordinates**:
     $$d_{\text{filt},i} = \sum_{u=1}^{c-1} D_{\mathcal{B}_u} + \big(d_{\text{raw},i} - d_{\text{blockStart},c}\big), \qquad \tau_{\text{filt},i} = \sum_{u=1}^{c-1} T_{\mathcal{B}_u} + \big(t_{\text{raw},i} - t_{\text{blockStart},c}\big)$$

#### 10.4.2 Discontinuity-Safe Aggregates, Kinematics & Rolling Filters

1. **Total Analyzed Distance & Duration**:
   $$D_{\text{filt}} = \sum_{E_k \in \mathcal{L}_{\text{inc}}} \big(d_{\text{end},k} - d_{\text{start},k}\big), \qquad T_{\text{filt,elapsed}} = \sum_{c=1}^{C} T_{\mathcal{B}_c}, \qquad T_{\text{filt,active}} = \sum_{c=1}^{C} \sum_{\substack{i \in \mathcal{B}_c \\ \text{isRunningActive}_i}} \Delta t_i^{(c)}$$
   *(Never compute $D_{\text{filt}}$ as `last.rawDistanceM - first.rawDistanceM`, which erroneously includes excluded interior laps! Within each block $\mathcal{B}_c$, the first sample uses $\Delta t = 1.0\text{ s}$ and `previousSample = null`.)*
2. **Elevation Gain & Loss (Zero Phantom Climb)**:
   Compute altitude deltas **strictly within each contiguous block $\mathcal{B}_c$** (resetting `prevAlt` whenever `segmentId` changes):
   $$\text{ElevGain}_{\text{filt}} = \sum_{c=1}^{C} \sum_{j=2}^{|\mathcal{B}_c|} \max\big(0,\; z_{c,j} - z_{c,j-1}\big), \qquad \text{ElevLoss}_{\text{filt}} = \sum_{c=1}^{C} \sum_{j=2}^{|\mathcal{B}_c|} \max\big(0,\; z_{c,j-1} - z_{c,j}\big)$$
3. **Terrain Grade, 15 s / 30 s Rolling Averages & $v_{\text{NGP}}$**:
   - **Terrain Grade ($g_i$)**: Pre-computed in Stage 3 (`SignalCleaner`) over the **full raw continuous altitude/distance stream** prior to filtering so true road slope is preserved right up to lap edges.
   - **15 s / 30 s Rolling Averages (Stage 4)**: Every centered rolling window $[i - W, i + W]$ MUST be **strictly clamped to `[blockStartIdx(c), blockEndIdx(c)]`** — zero cross-gap bleeding between non-contiguous laps.
   - **Normalized Graded Speed ($v_{\text{NGP}}$)**: Compute $\overline{v}_{\text{GAP},30\text{s}}^{(c)}(t_k)$ strictly within each contiguous block $\mathcal{B}_c$, then compute the global 4th-power root across all included active samples:
     $$v_{\text{NGP}} = \left(\frac{1}{N_{\text{active}}} \sum_{c=1}^{C} \sum_{k \in \mathcal{B}_c^{\text{active}}} \big(\overline{v}_{\text{GAP},30\text{s}}^{(c)}(t_k)\big)^4\right)^{1/4}$$
   - **30-Second Rolling Speed CV ($CV_v$)**: Likewise construct 30 s bins strictly within each contiguous block $\mathcal{B}_c$.
4. **Run-Wide KPIs, Health Pillar Scores & Virtual Coach**: Computed strictly over all `isRunningActive == true` samples belonging to $\mathcal{L}_{\text{inc}}$.

#### 10.4.3 Upgraded `RunTypeDetector` — Fixing the `Active`-Only Edge Case

In Sprint 4–6 (§7.4.3), structured Rules `0A`/`0B`/`0C` required `restRecoveryLaps.isNotEmpty` inside the *filtered* lap list. When `Rest` laps are filtered out (leaving `Active`-only laps such as `Laps 2, 4, 6, 8`), `restRecoveryLaps` becomes `0`, which would bypass Rules `0A`/`0B` and misclassify fast `VO2max` repeat sessions (e.g., `6x800m`) as `tempo_threshold` due to low within-bout $CV_v$.

**Upgraded Rule Contract**: Pass **both** `fullEditableLaps` ($\mathcal{L}$) and `includedLaps` ($\mathcal{L}_{\text{inc}}$) into `RunTypeDetector.detectDefaultRunType`:

1. Let `incActiveLaps` $= \{ L \in \mathcal{L}_{\text{inc}} : L.\text{phase} == \texttt{active} \}$.
2. Define structural interval topology over the full session:
   - `hasInterleavedRestInFullSession` = `true` iff either $\exists\, L \in \mathcal{L}_{\text{inc}}$ with `phase` $\in \{\texttt{rest}, \texttt{recovery}\}$, **OR** there exist two laps $E_{k_a}, E_{k_b} \in \texttt{incActiveLaps}$ ($k_a < k_b$) with at least one lap $E_r \in \mathcal{L}$ ($k_a < r < k_b$) having `phase` $\in \{\texttt{rest}, \texttt{recovery}\}$.
   - `isNonContiguousActiveBouts` = `true` iff $|\texttt{incActiveLaps}| \ge 2$ and $C \ge 2$ (at least one exclusion gap separates included `Active` bouts).
3. **Structured Active-Bout Rules `0A / 0B / 0C`**: Trigger whenever $|\texttt{incActiveLaps}| \ge 2 \;\land\; (\texttt{hasInterleavedRestInFullSession} \;\lor\; \texttt{isNonContiguousActiveBouts})$. Compute distance-weighted $IF_{\text{work}} = \overline{v}_{\text{GAP,work}} / v_{\text{LT}}$, $R_{\text{HR,work}} = \overline{\text{HR}}_{\text{work}} / \text{LTHR}$, and mean bout distance $\bar{D}_{\text{bout}}$ across `incActiveLaps`:
   - **Rule 0A (`interval_speed`)**: $IF_{\text{work}} \ge 1.04 \;\lor\; (\bar{D}_{\text{bout}} \le 1200.0\text{ m} \;\land\; IF_{\text{work}} \ge 1.01)$.
   - **Rule 0B (`tempo_threshold`)**: $IF_{\text{work}} \in [0.95,\; 1.04) \;\lor\; (IF_{\text{work}} \ge 0.92 \;\land\; R_{\text{HR,work}} \ge 0.94)$.
   - **Rule 0C**: Fall through to Rules 2–6 evaluated on $IF_{\text{work}}, R_{\text{HR,work}}, D_{\text{filt}}, T_{\text{filt}}$.
4. **Suprathreshold Guard (`Rule 1B` for Single/Unstructured High-Speed Filtering)**: In standard Rule 1 (`interval_speed`), also classify as **`interval_speed`** if $IF_{\text{GAP}} \ge 1.06 \;\land\; T_{\text{filt,min}} \le 25.0\text{ min}$.
5. **Verification on `25271317917.zip` (`Active`-Only: `Laps 2, 4, 6, 8`, Default Profile $v_{\text{LT}} = 3.636\text{ m/s}$, $\text{LTHR} = 165\text{ bpm}$)**:
   - $|\texttt{incActiveLaps}| = 4$, `hasInterleavedRestInFullSession = true` (`L3, L5, L7` in $\mathcal{L}$), $\bar{D}_{\text{bout}} \approx 1595\text{ m} > 1200\text{ m}$, $IF_{\text{work}} \approx 1.032 < 1.04$, $R_{\text{HR,work}} \approx 0.974 \implies$ Rule 0A `false`, Rule 0B **`true`** $\implies$ **`Tempo / Lactate Threshold (CV)`** (`tempo_threshold`).

---

### 10.5 Adaptive Warm-Up Gate ($G_{\text{eff}}$) & Non-Contiguous Aerobic Decoupling on Chart 5

#### 10.5.1 Lap-Filter-Native Adaptive Warm-Up Gate ($G_{\text{eff}}$)

Let $k_1$ be the full-run `lapIndex` of the first included lap in $\mathcal{L}_{\text{inc}}$, and let $\mathcal{L}_{\text{pre}} = \{ E_1, \dots, E_{k_1 - 1} \}$ be the leading excluded prefix (empty if $k_1 = 1$). Let $\tau_{\text{preExcluded}}$ be the total `isRunningActive` seconds across $\mathcal{L}_{\text{pre}}$, `hasExcludedLeadingWarmup` $= (\exists\, E_k \in \mathcal{L}_{\text{pre}} : E_k.\text{phase} == \texttt{warmup})$, and $G_{\text{base}} = \min(600.0\text{ s},\; 0.15 \cdot T_{\text{raw,active}})$.

Apply $G_{\text{eff}}$ along the concatenated included active timeline ($\tau_{\text{filt,active}} \ge G_{\text{eff}}$):

$$G_{\text{eff}} = \begin{cases} 0.0\text{ s} & \text{if } \texttt{hasExcludedLeadingWarmup} \;\land\; \tau_{\text{preExcluded}} \ge 180.0\text{ s} \\[4pt] \min\Big(\max\big(0.0,\; G_{\text{base}} - \tau_{\text{preExcluded}}\big),\; 0.25 \cdot T_{\text{filt,active}}\Big) & \text{if } \tau_{\text{preExcluded}} > 0.0\text{ s} \;\text{ (non-warmup leading laps excluded, or warmup } < 180\text{ s)} \\[4pt] \min\big(600.0\text{ s},\; 0.15 \cdot T_{\text{filt,active}}\big) & \text{if } k_1 = 1 \;\text{ (Lap 1 included — exact Sprint 1–6 invariance)} \end{cases}$$

#### 10.5.2 Non-Contiguous Work-Bout `Pa:Hr` / `Pw:Hr` & Chart 5 Visualization

1. **Automatic `Work-Bout Pa:Hr` Isolation (`isWorkBoutDecoupling`)**:
   Set `isWorkBoutDecoupling = true` whenever **either**:
   - **Mixed `Active + Rest` Included**: $\mathcal{L}_{\text{inc}}$ contains $\ge 2$ `active` laps AND $\ge 1$ `rest`/`recovery` lap $\implies$ automatically restrict Chart 5's `steadySamples` strictly to the `active` laps (preventing recovery jogs from distorting cardiac drift); **OR**
   - **Non-Contiguous `Active`-Only Included**: $|\texttt{incActiveLaps}| \ge 2$ AND (`hasInterleavedRestInFullSession` $\lor$ $C \ge 2$) $\implies$ `steadySamples` already contains pure `active` work bouts (`L2, L4, L6, L8`) and surfaces the **`Work-Bout Pa:Hr` / `Pa:Hr Frazioni Attive`** badge cleanly.
   - *Exact Invariance*: On `25271317917.zip`, both `Active`-only (`L2, L4, L6, L8`) and `Active + Rest` (`L2–L8`) evaluate `H1 = L2 + L4` vs. `H2 = L6 + L8` with $G_{\text{eff}} = 0.0\text{ s}$, producing identical `Work-Bout Pa:Hr ≈ 0.80%`.
2. **Chart 5 Visual Rendering Across Discontinuities**:
   - Plot concatenated post-gate steady time ($\tau_{\text{steady}} \in [0, T_{\text{steady}}]$) so `H1` (left 50%) and `H2` (right 50%) occupy equal visual spans.
   - **Break `EF_GAP` and `EF_Power` line paths** at every `segmentId` transition (never bridge across excluded rest gaps) and draw vertical **double-line discontinuity dividers (`║`)** topped with compact bout tags (`L2`, `L4`, `L6`, `L8`).
   - Retain horizontal `H1`/`H2` mean dashed lines and the global OLS drift trendline across the steady sequence.
3. **Minimum Guardrails**:
   - Require `steadySamples.length >= 60` (`>= 1 min` post-gate); if `< 60`, return `null` (`Insufficient Data (< 1 min)`).
   - If post-gate active duration `< 600.0 s` (`< 10 min`), compute `Pa:Hr`/`Pw:Hr` and display the **`Short Window (< 10 min)`** / **`Finestra Breve (< 10 min)`** badge.

---

### 10.6 Concatenated `T1` vs `T3` Fatigue Drift (`BFDI`, Chart 2, Chart 7A) Across Non-Contiguous Bouts

Evaluate `T1` (Early Fresh) and `T3` (Late Fatigued) strictly along the **concatenated filtered distance coordinate** $d_{\text{filt},i} \in [0.0,\; D_{\text{filt}}]$:

1. **Lap-Filter-Anchored Window Fractions**:
   Let $\tau_{\text{preExcluded}}$ be active running seconds across leading excluded laps $\mathcal{L}_{\text{pre}} = \{E_1, \dots, E_{k_1 - 1}\}$, and $D_{\text{postExcluded}}$ be summed raw distance across trailing excluded laps $\mathcal{L}_{\text{post}} = \{E_{k_m + 1}, \dots, E_K\}$ ($0.0$ if $k_m = K$):
   $$[t_{1,\text{start}}, t_{1,\text{end}}] = \begin{cases} [0.00,\; 0.33] & \text{if } \tau_{\text{preExcluded}} \ge 180.0\text{ s} \\ [0.10,\; 0.35] & \text{otherwise} \end{cases}, \qquad [t_{3,\text{start}}, t_{3,\text{end}}] = \begin{cases} [0.67,\; 1.00] & \text{if } D_{\text{postExcluded}} \ge 300.0\text{ m} \\ [0.70,\; 0.95] & \text{otherwise} \end{cases}$$
2. **Uniform Repeats & Asymmetric Ladders**:
   - On uniform repeats (`4x1600m` `Active`-only, $D_{\text{filt}} = 6.38\text{ km}$): $T_1 = [0.00, 2.11]\text{ km}$ (`L2` + early `L4`) vs. $T_3 = [4.27, 6.38]\text{ km}$ (late `L6` + `L8`) — 100% pure work-bout mechanics.
   - On asymmetric ladders (e.g., `400m–800m–1600m–800m–400m` or cut-downs): equal $33\%$ distance windows prevent short final bouts from dominating or skewing `T3` against long opening bouts.
3. **Iso-Pace / Quasi-Flat Filter & Minimum Guardrails**:
   - Filter `T1` and `T3` to $|g_i| \le 2.5\%$ and $|v_i - v_{\text{med}}| \le 0.10 \cdot v_{\text{med}}$ (where $v_{\text{med}}$ is median included active speed); fall back to unfiltered `T1`/`T3` individually if fewer than `20` samples match.
   - **Minimum Guardrail**: Compute `BFDI`, Chart 2 `T1→T3` Centroid Vector, and Chart 7A 6-Axis Radar iff `includedActiveSamples.length >= 90` **and** $D_{\text{filt}} \ge 300.0\text{ m}$; otherwise return `null` and display a clean `"Insufficient Distance (< 300 m / 90 s)"` indicator.

---

### 10.7 Unified Coordinate System & Visual Representation Across Editor Track & Charts 1–7B

#### 10.7.1 Chart 1 (`SynchronizedExplorerChart`) — Definitive Choice: Option A (Concatenated Analyzed Axis)

**Decision**: Chart 1 plots strictly on the **Concatenated Analyzed Axis** ($d_{\text{filt}} \in [0.00,\; D_{\text{filt}}/1000]\text{ km}$ in `Distance` mode; $\tau_{\text{filt}} \in [0.00,\; T_{\text{filt,elapsed}}/60]\text{ min}$ in `Time` mode) — NOT a raw timeline with empty gaps.

- **Scientific & Responsive Justification**: On interval workouts (`25271317917.zip` is $52.7\%$ active; `10x400m` sessions are $\sim 30\%$ active), a raw timeline wastes $47\%\text{–}70\%$ of horizontal plot width on dead gaps, collapsing work bouts into unreadable slivers on `375 px` mobile screens. Because the **Full-Raw `LapEditorTrack`** directly above Chart 1 already displays the entire raw timeline `[0.00, D_raw_total]`, pairing a **Full-Raw Overview Track** with a **Concatenated High-Resolution Signal Explorer** delivers both macro spatial context and maximum forensic precision.
- **Zero Deceptive Continuity Rules (Desktop & Mobile)**:
  1. **Hard Stroke Breaks**: Break (`moveTo`) all Primary/Secondary telemetry curves AND the shaded elevation polygon across every `segmentId` discontinuity — **never** draw false connecting ramps across excluded laps.
  2. **Double-Line Discontinuity Dividers (`║`)**: Render contiguous interior lap boundaries as faint single vertical dashed lines (`18–22%` opacity); render non-contiguous exclusion boundaries as a distinct **`3–4 px` vertical break band with paired dashed lines (`║`, `~45%` opacity)** so skipped gaps are unmistakable at a glance.
  3. **Preserved `L*` Tagging**: Top lap annotations retain full-run `Lap N` numbers (`L2`, `L4`, `L6`, `L8`), obeying §9.1.1's responsive clearance guard (`>= 28 px` desktop, `>= 36 px` mobile `< 600 px`).
  4. **Dual-Coordinate Crosshair Readout**: Whenever any lap prior to the hovered sample is excluded, show **Analyzed coordinate + Lap/Phase + Raw Activity coordinate** (e.g., `Lap 4 (Active) • 2.10 km (Raw 4.55 km)`) on both desktop hover and mobile touch scrubbing strip.
  5. **Full-Run Parity**: When 100% of laps are included, $d_{\text{filt}} \equiv d_{\text{raw}}$, zero discontinuities exist, and Chart 1 is pixel-identical to Sprint 6.

#### 10.7.2 Editor Track (`LapEditorTrack`) & Charts 2–7B Visual Contract

| Component | Coordinate System & Visual Representation in Sprint 7 (v1.6) |
| :--- | :--- |
| **Lap & Phase Editor Track (`LapEditorTrack`)** | Always spans **Full Raw Activity** $[0.0,\; D_{\text{raw,total}}]$. **Bottom-Lane Trim Sliders REMOVED completely.** 2-lane precision layout: **Top Lane** (phase-colored ribbon + draggable boundary pins enforcing $\Delta d_{\min} = 50\text{ m}$) + **Middle Lane** (`GAP + HR` sparkline). Excluded laps (via phase chip or per-lap override) render **dimmed (`~28%` opacity) with subtle diagonal hatch overlay** in-place across both lanes. Header hosts Present-Only Phase Filter Chips, Workout Badge, Heuristic Suggestion Banner (when eligible), and `FIT Laps` / `Auto 1 km` / `All Laps` actions. |
| **Chart 2 (`StiffnessScatterChart`)** | Active samples strictly from $\mathcal{L}_{\text{inc}}$; `T1` and `T3` centroids & drift vector computed via concatenated $d_{\text{filt}}$ (§10.6). |
| **Chart 3 (`GaitDutyRibbonChart`)** | Included laps $\mathcal{L}_{\text{inc}}$ only, preserving full-run `L*` numbering (`L2`, `L4`, `L6`, `L8`). **`Partial` marker (`*`) removed.** Insert vertical **double-line discontinuity markers (`║`)** between non-contiguous bars and render the red **ORI curve as a dashed/broken jump** across non-contiguous gaps. Retains §9.1.2 mobile scroll & zero-clipping invariants. |
| **Chart 4 (`GctAsymmetryChart`)** | Included laps $\mathcal{L}_{\text{inc}}$ only, preserving full-run `L*` numbering, with vertical **double-line discontinuity markers (`║`)** between non-contiguous diverging bars. Retains §9.1.2 mobile invariants. |
| **Chart 5 (`AerobicDecouplingChart`)** | Concatenated post-$G_{\text{eff}}$ steady time with broken `EF` strokes and `║` bout dividers (§10.5.2). |
| **Chart 6 (`PaceBucketProfileChart`)** | $0\text{:}15\text{/km}$ pace buckets strictly from included active samples (min 5 samples/bucket). |
| **Chart 7A (`FatigueDriftRadarChart`)** | 6-axis `T1` vs `T3` radar strictly from included active samples using §10.6 $d_{\text{filt}}$ windows. |
| **Tier 4 — Chart 7B (`SplitsHeatmapTable`)** | Included laps $\mathcal{L}_{\text{inc}}$ only, preserving full-run `Lap N` numbering and phase pill. **`Partial` badge and `(orig)` distance column notation REMOVED completely.** Frozen `SPLIT` column displays **Raw Activity Distance Span** (e.g., `Lap 2 • Active • 1.91 – 3.51 km`). Between non-contiguous rows ($k_{r+1} > k_r + 1$), insert a slim muted **Discontinuity Separator Row** (`⋯ 1 excluded lap • 0.53 km skipped ⋯`). Source pill shows included/total count when filtered (e.g., `FIT Laps (4 / 10)`). |

---

### 10.8 Edge Cases, Guardrails, Expected Fixture Outcomes & Bilingual (`en` / `it`) Glossary

#### 10.8.1 Mandatory Edge-Case Guardrails

1. **Non-Empty Active Selection Invariant**: Every filter mutation MUST preserve **$\ge 1$ included lap containing $\ge 1$ `isRunningActive == true` sample** (unless the entire raw activity contains `0` active running samples, in which case preserve $\ge 1$ included lap). Attempting to deselect the last qualifying phase chip or exclude the last active lap is blocked cleanly with a brief bilingual hint.
2. **Zero-Active-Sample Phase Handling** (e.g., standing track recoveries where $v < 1.80\text{ m/s}$ for every sample): Render the phase chip normally (annotated as `0 active` / `Standing`), allow toggling it ON alongside active phases (it contributes `0` active running samples), and prevent isolating it as the sole selected phase via Guardrail 1.
3. **Single-Lap Inspection**: Permitted cleanly across all tiers (`Chart 3/4` render 1 bar, `Chart 7B` renders 1 row); `Pa:Hr` applies adaptive $G_{\text{eff}}$ + `< 600 s` / `< 60 s` guardrails; `BFDI` computes intra-lap `T1`/`T3` if `activeSamples >= 90` and $D_{\text{filt}} \ge 300\text{ m}$, else degrades to `N/A`.
4. **Mixed `Unstructured` + `Warm-Up` & `Rest`-Only / `Warm-Up`-Only Inspection**:
   - Mixed `Unstructured` (included) + `Warm-Up` (excluded $\ge 180\text{ s}$) sets $G_{\text{eff}} = 0.0\text{ s}$ and runs standard `RunTypeDetector` on the `Unstructured` core.
   - `Rest`-only or `Warm-Up`-only inspection (when running samples exist, e.g., jogging recoveries on `25271317917.zip`) is permitted: `isWorkBoutDecoupling = false`, `RunTypeDetector` evaluates Rules 2–6 directly on those laps' pace & HR (`easy_aerobic` or `recovery`), and all KPIs/charts recalibrate cleanly.

#### 10.8.2 Expected Quantitative Validation Targets on Real Fixtures (Default Reference Profile: `91 kg`, `172 cm`, `L0 = 80 cm`, `LT = 4:35 /km`, `LTHR = 165 bpm`)

| Fixture & Scenario | Included Laps | $D_{\text{filt}}$ | Avg Pace / GAP | Avg HR | $G_{\text{eff}}$ | Auto `RunType` | `Pa:Hr` (`Work-Bout`) | `BFDI` | Overall Score |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- | :---: | :---: | :---: |
| **`25271317917.zip` — Default (`Active` Only: `L2, L4, L6, L8`)** | `4 / 10` (`3` gaps) | `6.38 km` | `4:26–4:27 /km` | `~160.8 bpm` | `0 min` | `Tempo / Lactate Threshold (CV)` | `~0.80%` (`true`) | `~15–32 / 100` | `~66–74 / 100` *(pure threshold work: `k_leg ~9.3 kN/m`, `GCT ~244 ms`, `ORI ~43`)* |
| **`25271317917.zip` — `Active + Rest` (`L2–L8`)** | `7 / 10` (`0` gaps) | `7.91 km` | `4:35 /km` | `156.7 bpm` | `0 min` | `Tempo / Lactate Threshold (CV)` | `0.80%` (`true`) | `28.1 / 100` | `70 / 100` *(Sprint 4–6 parity)* |
| **`25271317917.zip` — All Phases (`L1–L10`)** | `10 / 10` (`0` gaps) | `12.10 km` | `4:44 /km` | `152.5 bpm` | `9 min` | `Tempo / Lactate Threshold (CV)` | `0.80%` (`true`) | `35.2 / 100` | `68 / 100` *(Sprint 4–6 parity)* |
| **`24915433799.zip` — Default Unfiltered (`Unstructured` `L1–L29`)** | `29 / 29` (`0` gaps) | `28.90 km` | `5:15 / 5:15 /km` | `153.6 bpm` | `10 min` | `Long Endurance Run (LL)` | `4.20%` (`false`) | `0.9 / 100` | **`84 / 100`** *(exact Sprint 1–6 invariance)* |
| **`24915433799.zip` — Heuristic Warm-Up Applied & Excluded (`L2–L29`)** | `28 / 29` (`L1: 0–1.69 km` WU excluded) | `27.21 km` | `5:13 / 5:08 /km` | `154.7 bpm` | `0 min` | `Long Endurance Run (LL)` | `~4.2%` (`false`) | `~0.5–1.5 / 100` | `83–84 / 100` *(Anti-Fatigue Guard preserves `L28–L29`)* |

#### 10.8.3 Canonical Bilingual (`en` / `it`) Sprint 7 Phase Filtering & Discontinuity Terminology Glossary

| Localization Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `lap_filter_editor_title` | `Lap & Phase Filter Editor` | `Editor Lap e Filtro Fasi` |
| `phase_filter_bar_label` | `Analyzed Phases` | `Fasi Analizzate` |
| `phase_chip_warmup` | `Warm-Up` | `Riscaldamento` |
| `phase_chip_active` | `Active` | `Attivo` |
| `phase_chip_rest` | `Rest` | `Recupero` |
| `phase_chip_cooldown` | `Cool-Down` | `Defaticamento` |
| `phase_chip_unstructured` | `Unstructured` | `Non Strutturato` |
| `phase_filter_all_laps_btn` | `All Laps` | `Tutti i Lap` |
| `phase_filter_active_only_btn` | `Active Only` | `Solo Attivi` |
| `phase_filter_summary_badge` | `Analyzing {Included}/{Total} laps • {AnalyzedKm} of {RawKm} km` | `Analisi {Included}/{Total} lap • {AnalyzedKm} su {RawKm} km` |
| `phase_filter_min_one_guard` | `At least 1 active lap must remain included` | `Almeno 1 lap attivo deve rimanere incluso` |
| `phase_filter_no_active_samples_guard` | `Selected phase contains no active running telemetry` | `La fase selezionata non contiene telemetria di corsa attiva` |
| `lap_ctx_exclude_lap` | `Exclude Lap {LapIndex} from Analysis` | `Escludi Lap {LapIndex} dall'Analisi` |
| `lap_ctx_include_lap` | `Include Lap {LapIndex} in Analysis` | `Includi Lap {LapIndex} nell'Analisi` |
| `lap_excluded_badge` | `Excluded` | `Escluso` |
| `heuristic_create_laps_banner_title` | `Estimated Warm-Up / Cool-Down Detected` | `Riscaldamento / Defaticamento Stimato Rilevato` |
| `heuristic_create_laps_apply_btn` | `Create & Exclude Phase Laps` | `Crea ed Escludi Lap di Fase` |
| `heuristic_create_laps_dismiss_btn` | `Dismiss` | `Ignora` |
| `chart_discontinuity_tooltip` | `Skipped gap: {SkippedCount} excluded lap(s) ({SkippedKm} km)` | `Salto: {SkippedCount} lap esclusi ({SkippedKm} km)` |
| `chart_crosshair_raw_coord` | `Raw {RawKm} km` | `Grezzo {RawKm} km` |
| `table_skipped_laps_divider` | `{SkippedCount} excluded lap(s) • {SkippedKm} km skipped` | `{SkippedCount} lap esclusi • {SkippedKm} km saltati` |
| `lap_source_filtered_badge` | `{SourceLabel} ({Included}/{Total})` | `{SourceLabel} ({Included}/{Total})` |
| `gate_warmup_excluded_badge` | `Warm-Up Gate: 0 min (Warm-Up Lap Excluded)` | `Soglia Riscaldamento: 0 min (Lap Riscaldamento Escluso)` |
| `bfdi_insufficient_distance_badge` | `Insufficient Distance (< 300 m / 90 s)` | `Distanza Insufficiente (< 300 m / 90 s)` |
| `decoupling_insufficient_data_badge` | `Insufficient Data (< 1 min)` | `Dati Insufficienti (< 1 min)` |


---

## 11. Sprint 8 (v1.7) — On-Demand Lap GPS Map & Elevation Inspector

While Tier 2 (Chart 1) and Tier 4 (`SplitsHeatmapTable`) expose macro-level telemetry and per-lap summaries, runners and coaches inspecting an anomalous lap (e.g., a sudden pace fade, heart-rate spike, vertical-oscillation jump, or bilateral asymmetry shift) need immediate **spatial and topographic context**: *Was that lap climbing an overpass, navigating tight 90° urban turns, running repeated 400 m track bends, or slowing at a traffic light?*

Section 11 establishes the complete geospatial, mathematical, biomechanical, and visualization specifications for the **On-Demand Lap GPS Map & Elevation Inspector**, aligned seamlessly with `RawRecord` (`latitudeDeg`, `longitudeDeg`), `SignalCleaner`, `SplitCalculator`, `EditableLap` (§8), `LapFilterState` (§10), and `SynchronizedExplorerChart` (§9.2).

---

### 11.1 GPS Coordinate Hygiene, Outlier Rejection, Lap Mapping & Indoor Detection

#### 11.1.1 Stage 1B — WGS-84 Coordinate Validation & Kinematic Jump Rejection

Garmin `.fit` `position_lat` and `position_long` semicircles are decoded in `RawRecord` into WGS-84 decimal degrees (`latitudeDeg`, `longitudeDeg`) via $\text{deg} = \text{semicircles} \times (180 / 2^{31})$. Propagate cleaned geospatial coordinates (`latitudeDeg`, `longitudeDeg`, `isGpsValid`, `isGpsTrackBreak`) through `CleanedRecordData` into `SamplePoint` via the following deterministic pipeline inside `SignalCleaner`:

1. **Coordinate Sanity Predicate (`isCoordSane`)**: A raw sample $(\phi_i, \lambda_i)$ is structurally sane iff:
   - Both $\phi_i$ (`latitudeDeg`) and $\lambda_i$ (`longitudeDeg`) are non-null and finite (`!isNaN && !isInfinite`);
   - Geographic bounds: $\phi_i \in (-90.0,\; +90.0)^\circ$ and $\lambda_i \in [-180.0,\; +180.0]^\circ$ (strictly excluding polar/FIT `0x7FFFFFFF` `sint32` invalid sentinels);
   - **Null-Island Sentinel Exclusion**: $|\phi_i| > 10^{-5} \;\lor\; |\lambda_i| > 10^{-5}$ (excludes uninitialized `(0.0, 0.0)` fixes within $\sim 1.1\text{ m}$ of the equator/prime-meridian origin).

2. **Haversine Surface Distance**: For any two WGS-84 points $A = (\phi_1, \lambda_1)$ and $B = (\phi_2, \lambda_2)$ in radians, compute surface distance using mean Earth radius $R_\oplus = 6{,}371{,}008.8\text{ m}$:
   $$d_{\text{hav}}(A, B) = 2 R_\oplus \arcsin\!\left(\sqrt{\sin^2\!\left(\frac{\phi_2 - \phi_1}{2}\right) + \cos\phi_1 \cos\phi_2 \sin^2\!\left(\frac{\lambda_2 - \lambda_1}{2}\right)}\right)$$

3. **Kinematic Teleport / Spike Outlier Rejection**:
   - **Start-Anchor Consensus**: Initialize the accepted GPS anchor $p_{\text{anchor}} = (\phi_a, \lambda_a, t_a)$ at the first sane coordinate $i_0$ whose implied speed to the next sane coordinate $i_1$ satisfies $d_{\text{hav}}(p_{i_0}, p_{i_1}) \le \max(18.0\text{ m},\; 15.0 \cdot \max(1.0,\; t_{i_1} - t_{i_0}))$ (preventing a single cold-lock glitch at $i = 0$ from poisoning the track; if only one sane coordinate exists, accept it directly).
   - **Sequential Plausibility Gate**: For each subsequent sane coordinate $p_i$ with $\Delta t = \max(1.0,\; t_i - t_a)$ seconds and $d = d_{\text{hav}}(p_a, p_i)$:
     - **Accept (Continuous)**: If $d \le \max(18.0\text{ m},\; 15.0\text{ m/s} \cdot \Delta t)$ (`15.0 m/s` $\approx 54\text{ km/h}$ covers elite sprint speeds plus GNSS CEP jitter; `18.0 m` short-interval buffer prevents false rejections under dense urban/tree multipath): mark `isGpsValid = true`, `isGpsTrackBreak = (\Delta t > 10.0\text{ s} \;\lor\; d > 150.0\text{ m})`, and advance $p_{\text{anchor}} \leftarrow p_i$.
     - **Re-Anchor After Pause / Tunnel Outage**: If $\Delta t > 10.0\text{ s}$ and $p_i$ agrees with the next sane coordinate $p_{i_{\text{next}}}$ within the plausibility gate ($d_{\text{hav}}(p_i, p_{i_{\text{next}}}) \le \max(18.0\text{ m},\; 15.0 \cdot \max(1.0, t_{i_{\text{next}}} - t_i))$): accept $p_i$ with `isGpsTrackBreak = true` (prevents drawing fake straight-line chords across tunnels or paused car/transit transfers) and advance $p_{\text{anchor}} \leftarrow p_i$.
     - **Reject (Teleport Spike)**: Otherwise mask $p_i$ (`isGpsValid = false`, `latitudeDeg = null`, `longitudeDeg = null`) and keep $p_{\text{anchor}}$ unchanged.

4. **Interior Micro-Gap Linear Interpolation ($\le 3\text{ s}$)**: Matching Stage 1's 3-second micro-gap convention (`SignalCleaner._interpolateMicroGaps`), if an interior dropout of `1–3` consecutive samples is bounded by accepted anchors $p_{\text{start}}, p_{\text{end}}$ with $(t_{\text{end}} - t_{\text{start}}) \le 4.0\text{ s}$ and $d_{\text{hav}}(p_{\text{start}}, p_{\text{end}}) \le 60.0\text{ m}$, linearly interpolate $(\phi, \lambda)$ and set `isGpsValid = true` so 1 Hz scrubbing and lap boundary pins stay seamless. Gaps $> 3\text{ s}$ remain `null`.

#### 11.1.2 Deterministic Outdoor vs. Indoor / GPS-Less Detection (`hasValidGpsTrack`)

Evaluate `hasValidGpsTrack` over the cleaned full-run stream (`fullCleaned`):

$$\texttt{hasValidGpsTrack} \iff \big(N_{\text{gps,valid}} \ge 10\big) \;\land\; \big(d_{\text{bbox}} \ge 25.0\text{ m}\big) \;\land\; \big(L_{\text{gps}} \ge 50.0\text{ m}\big)$$

where:
- $N_{\text{gps,valid}}$ is the count of samples with `isGpsValid == true`;
- $d_{\text{bbox}} = d_{\text{hav}}(\phi_{\min}, \lambda_{\min},\; \phi_{\max}, \lambda_{\max})$ is the WGS-84 bounding-box diagonal of valid coordinates (rejects stationary indoor/treadmill GPS drift oscillating within $\pm 5\text{–}10\text{ m}$ of a window);
- $L_{\text{gps}} = \sum_{\text{continuous valid pairs}} d_{\text{hav}}(p_{j-1}, p_j)$ is the summed continuous Haversine track length (excluding `isGpsTrackBreak` jumps).

**Graceful Indoor / GPS-Less Degradation**:
- When `hasValidGpsTrack == false`, the Inspector **never** renders an empty ocean or Null-Island map tile canvas. Instead, it displays a clean bilingual notice (`"Indoor / No GPS Track"` / `"Indoor / Nessuna Traccia GPS"`) in place of the map pane while keeping the **Lap Elevation & Multi-Metric Profile Inspector** 100% openable and interactive (allowing full per-lap inspection of Pace, HR, Power, Cadence, GCT, and $k_{\text{leg}}$ with live chart scrub readout).

#### 11.1.3 Mapping GPS Polylines to `EditableLap` Boundaries & 3-Layer Map Hierarchy

1. **Single Source of Truth Ownership**: Assign every raw cleaned sample to its unique `EditableLap` $E_k \in \mathcal{L}$ using `ActivityPhaseFilterService.assignRecordsToLaps(editableLaps, fullCleaned)` (§10.4.1 half-open $[d_{\text{start},k}, d_{\text{end},k})$, closed on $k = K$).
2. **Visual Boundary Stitch (Zero Polyline Micro-Gaps)**: While all telemetry sums remain strictly half-open (zero double-counting), when constructing the **render polyline** for lap $E_k$ ($k > 1$), prepend the last valid GPS vertex of $E_{k-1}$ as a render-only leading vertex iff the boundary step is continuous (`!isGpsTrackBreak`, $\Delta t \le 3.0\text{ s}$, $d_{\text{hav}} \le 45.0\text{ m}$). Break strokes strictly wherever `isGpsTrackBreak == true`.
3. **3-Layer Full-Route Context Hierarchy**: Always preserve macro spatial context of the entire run while spotlighting the inspected lap $E_{k_{\text{sel}}}$:
   - **Layer 1 (Bottom) — Excluded Laps** ($\{E_k \in \mathcal{L} : \neg\text{isIncluded}(E_k)\}$): Muted slate (`#64748B`, `~40%` opacity, `2.0–2.5 px`, dashed `[6, 4]`), visually mirroring the dimmed/hatched excluded lanes of `LapEditorTrack` (§10.7.2).
   - **Layer 2 (Middle) — Included Non-Selected Laps** ($\{E_k \in \mathcal{L}_{\text{inc}} : k \neq k_{\text{sel}}\}$): Muted context accent (`#38BDF8` on Dark Matter / `#0284C7` on Light OSM/Topo, `~52%` opacity, `2.5–3.0 px` solid stroke).
   - **Layer 3 (Top Foreground) — Selected Lap ($E_{k_{\text{sel}}}$)**: Prominent `4.5–5.0 px` colored core stroke over a `7.5–8.0 px` dark outer casing/halo (`#0B0F19` at `~88%` opacity) in the active Polyline Coloring Mode (§11.3), topped with `A`/`B` markers, directional chevrons, and the live scrub beacon.
4. **Camera Auto-Fit Guardrails**: Opening or switching the inspected lap auto-fits the map viewport to $E_{k_{\text{sel}}}$'s valid GPS bounds with `~16%` padding and a minimum span floor of `80.0 m` (so a short `50 m` lap never over-zooms past tile zoom `z = 19`), paired with a 1-click **`Fit Lap`** / **`Fit Full Run`** toggle.

#### 11.1.4 Dual-Tier Track Simplification (Crisp Marathon Performance & Tight Track Fidelity)

To guarantee smooth 60 FPS pan/zoom on 1 Hz marathons ($\sim 10{,}800+$ samples) without rounding tight $36.5\text{ m}$ athletics-track bends (`25271317917.zip`), highway ramps, or urban 90° corners:
1. **Selected Lap ($E_{k_{\text{sel}}}$)**:
   - Render **100% un-simplified 1 Hz valid vertices** whenever $N_{\text{sel}} \le 1{,}500$ (covers every standard lap up to $\sim 25\text{ min}$ / $5\text{ km}$, including 100% of laps in `24915433799.zip` and `25271317917.zip`).
   - If a custom/unsplit lap exceeds $1{,}500$ vertices, apply **Ramer–Douglas–Peucker (RDP)** in local equirectangular meters ($\Delta x = R_\oplus \cos\bar{\phi} \cdot \Delta\lambda$, $\Delta y = R_\oplus \cdot \Delta\phi$) with tight tolerance $\varepsilon_{\text{sel}} = 1.5\text{ m}$ (pinning `A`, `B`, and all `isGpsTrackBreak` endpoints) **for polyline rendering only**; live chart-to-map scrubbing (§11.4.4) ALWAYS indexes the full un-simplified 1 Hz sample sequence.
2. **Background Context Route (Layers 1 & 2)**:
   - When total background vertices exceed $2{,}500$, apply per-lap RDP with tolerance $\varepsilon_{\text{bg}} = 3.0\text{ m}$ (preserving every lap's first and last valid vertex and all track breaks). Compresses a 10,800-point marathon by $\sim 75\%$ with $< 3.0\text{ m}$ maximum lateral deviation while keeping corners, bridges, and ovals crisp.
3. **Repeated Loop / Track Disambiguation**: Render consecutive segments of the selected lap in strict chronological order (later passes drawn atop earlier passes), paired with `A`/`B` markers, distance-spaced directional chevrons, and the live scrub beacon so overlapping 400 m track passes (`25271317917.zip` `4x1600m`) remain completely readable.

---

### 11.2 Lap Terrain & Elevation Summary Metrics (`+D / -D`, Avg Grade, Peak Grades)

For any inspected `EditableLap` $E_k \in \mathcal{L}$ (included or excluded), let $\mathcal{S}_k^{\text{all}}$ be all cleaned samples owned by $E_k$, let $\mathcal{S}_k^{\text{active}} = \{ s \in \mathcal{S}_k^{\text{all}} : s.\text{isRunningActive} \}$, and define the **canonical lap metric sequence**:

$$\mathcal{S}_k = \begin{cases} \mathcal{S}_k^{\text{active}} & \text{if } |\mathcal{S}_k^{\text{active}}| \ge 1 \\ \mathcal{S}_k^{\text{all}} & \text{otherwise (standing / zero-active-sample lap)} \end{cases}$$

Compute all 5 deterministic terrain & elevation metrics for $E_k$:

1. **Elevation Gain (`+D`, meters)** & **Elevation Loss (`-D`, meters)**:
   $$\text{ElevGain}_k = \sum_{j=2}^{|\mathcal{S}_k|} \max\big(0.0,\; z_{k,j} - z_{k,j-1}\big), \qquad \text{ElevLoss}_k = \sum_{j=2}^{|\mathcal{S}_k|} \max\big(0.0,\; z_{k,j-1} - z_{k,j}\big)$$
   - **Exact Tier 4 & §10.4.2 Mathematical Identity**: Matches `SplitCalculator._aggregateChunk` (`split_calculator.dart`) and `SplitCalculator._buildNonActiveLapSummary` verbatim. Every included lap MUST satisfy `Inspector.elevationGainM == SplitSummary.elevationGainM` and `Inspector.elevationLossM == SplitSummary.elevationLossM` (`±0.01 m`), preserving full Sprint 1–7 numerical invariance. *(Barometric micro-jitter protection is intentionally enforced visually via §11.4.1's `12.0 m` vertical span floor and mathematically in Peak Grades via Stage 3 smoothing, rather than altering `SplitCalculator`'s canonical sum.)*
   - Optional secondary tooltip metric: Net Elevation Change $\Delta z_{\text{net},k} = z_{k,\text{last}} - z_{k,\text{first}} \equiv \text{ElevGain}_k - \text{ElevLoss}_k$.
2. **Average Grade (`Avg Grade`, %)**:
   $$\bar{g}_k = \frac{1}{|\mathcal{S}_k|} \sum_{j=1}^{|\mathcal{S}_k|} g_{k,j}$$
   where $g_{k,j}$ is the Stage 3 spatially smoothed grade (`SignalCleaner`, adaptive $\ge 30\text{ m}$ horizontal window, clamped $[-30.0\%, +30.0\%]$). Guarantees exact identity with Tier 4 `SplitSummary.avgGradePercent`.
3. **Peak Uphill Grade (`Max Uphill`, %)** & **Peak Downhill Grade (`Max Downhill`, %)**:
   $$g_{\text{up},k} = \max_{j \in \{1, \dots, |\mathcal{S}_k|\}} g_{k,j}, \qquad g_{\text{down},k} = \min_{j \in \{1, \dots, |\mathcal{S}_k|\}} g_{k,j}$$
   - Computed strictly over the Stage 3 smoothed grade stream $g_i$ (never raw 1 s $\Delta z / \Delta d$) so 0.2 m barometric quantization steps never fabricate phantom `+15%` walls on flat roads or athletics tracks.
   - Always obey the mathematical invariant $g_{\text{down},k} \le \bar{g}_k \le g_{\text{up},k}$ and $[-30.0\%, +30.0\%]$ bounds. Format with explicit sign (`+4.6%`, `-3.8%`, `0.0%`).
4. **Lap Altitude Bounds (`Min Alt`, `Max Alt`, meters)**: Computed over $\mathcal{S}_k^{\text{all}}$ so summary min/max altitude matches the drawn elevation profile curve identically.

---

### 11.3 Lap Polyline Coloring Semantics (Clean Highlight, Grade/Slope, Pace)

All 3 coloring modes wrap the foreground `4.5–5.0 px` colored polyline inside a `7.5–8.0 px` high-contrast dark casing (`#0B0F19`, `~88%` opacity) so every band remains crisply readable on both **CartoDB Dark Matter** (default) and **Light OSM / OpenTopoMap** basemap tiles.

#### 11.3.1 Mode 1 — Clean Highlight (Default)

- **Phase-Aware Foreground Color** (100% consistent with §10.1.1 canonical phase palette):
  - `Active`: Emerald (`#10B981`) • `Warm-Up`: Amber (`#F59E0B`) • `Rest`: Indigo (`#6366F1`) • `Cool-Down`: Purple (`#8B5CF6`) • `Unstructured`: Primary Cyan (`#0EA5E9`).
- **Start (`A`) & End (`B`) Markers**:
  - `A` (Lap Start): `22–24 px` circular badge, `#10B981` fill, bold white `"A"`, `2 px` `#0B0F19` outer border.
  - `B` (Lap End): `22–24 px` circular badge, `#EF4444` fill, bold white `"B"`, `2 px` `#0B0F19` outer border.
  - *Closed-Loop / Track Overlap Guard*: If $d_{\text{hav}}(A, B) < 15.0\text{ m}$ (e.g., an exact `1600 m` 4×400 m track lap), slightly offset `B` by `12–16 px` along the terminal backward tangent (or render a paired `A / B` anchor) so neither marker occludes the other.
- **Distance-Spaced Directional Chevron Arrows (`➤`)**:
  - Place forward-pointing white chevrons (with dark `#0B0F19` stroke) along the selected lap polyline at deterministic geodesic spacing:
    $$\Delta s_{\text{arrow}} = \text{clamp}\!\left(\frac{D_{\text{lap}}}{6.0},\; 120.0\text{ m},\; 350.0\text{ m}\right)$$
    skipping within `40.0 m` of `A` and `B`, rotated to local forward bearing $\theta = \operatorname{atan2}((\lambda_{j+1}-\lambda_j)\cos\phi_j,\; \phi_{j+1}-\phi_j)$. Guarantees unambiguous directionality on out-and-back roads and multi-pass track ovals.

#### 11.3.2 Mode 2 — Grade / Slope Coloring

Color each consecutive segment $(p_{j-1}, p_j)$ by midpoint Stage 3 smoothed grade $\tilde{g}_j = \frac{1}{2}(g_{j-1} + g_j)$ across **5 Minetti-anchored physiological slope bands** (accompanied by an inline 5-swatch map legend):

| Slope Band | Grade Range ($\tilde{g}_j$) | Biomechanical & Metabolic Meaning | Hex Color |
| :--- | :---: | :--- | :---: |
| **Steep Downhill** | $< -4.0\%$ | High eccentric quadriceps braking load & impact shock | `#3B82F6` (Vivid Blue) |
| **Moderate Downhill** | $[-4.0\%,\; -1.5\%)$ | Gravity-assisted stride; near metabolic optimum | `#06B6D4` (Bright Cyan) |
| **Flat** | $[-1.5\%,\; +1.5\%]$ | Quasi-level terrain; neutral Minetti cost ($GCF \approx 0.92\text{–}1.08$) | `#10B981` (Emerald Green) |
| **Moderate Uphill** | $(+1.5\%,\; +4.0\%]$ | Elevated concentric propulsion; step length shortens | `#F59E0B` (Vivid Amber) |
| **Steep Uphill** | $> +4.0\%$ | High gravitational work ($GCF > 1.24$); steep metabolic surge | `#EF4444` (Vivid Red) |

#### 11.3.3 Mode 3 — Pace Coloring (Profile- & Run-Type-Calibrated Dynamic Intensity Scale)

Color each consecutive segment $(p_{j-1}, p_j)$ using the **5-second lap-clamped smoothed local speed** $\tilde{v}_j$ (§11.4.2) anchored dynamically to the active `RunnerProfile` ($v_{\text{LT}} = 1000 / \text{thresholdPaceSecPerKm}$) and active `SessionRunType.coefficients` (`ifMin`, `ifMax`, `deltaIfWarn`):

$$IF_j = \frac{\tilde{v}_j}{v_{\text{LT}}}$$

| Pace / Effort Band | Exact Condition | Coaching Interpretation | Hex Color |
| :--- | :---: | :--- | :---: |
| **Stop / Walk / Bottleneck** | $\tilde{v}_j < 1.80\text{ m/s}$ **or** $IF_j < IF_{\min} - 2 \cdot \Delta_{\text{warn}}$ | Traffic light, water stop, sharp U-turn, or walk break | `#94A3B8` (Muted Slate) |
| **Slower Than Target** | $\tilde{v}_j \ge 1.80\text{ m/s} \;\land\; IF_j < IF_{\min}$ | Uphill slowdown, late-lap fade, or conservative start | `#38BDF8` (Sky Blue) |
| **On Target (Optimal Zone)** | $IF_j \in [IF_{\min},\; IF_{\max}]$ | Steady pacing locked inside active `SessionRunType` zone | `#10B981` (Emerald Green) |
| **Brisk / Above Target** | $IF_j \in (IF_{\max},\; IF_{\max} + \Delta_{\text{warn}}]$ | Downhill rollout, strong push, or mild over-pacing | `#F59E0B` (Vivid Amber) |
| **Fast Surge** | $IF_j > IF_{\max} + \Delta_{\text{warn}}$ | Finishing kick, surge, or suprathreshold spike | `#F43F5E` (Vivid Rose/Red) |

- *Scientific Rationale*: Anchoring to $(v_{\text{LT}}, \texttt{SessionRunType})$ avoids the classic min–max relative distortion where a rock-steady metronomic `1600 m` threshold repeat (`4:25–4:28 /km`) gets falsely painted half blue and half red. Instead, on-target threshold work glows **Emerald**, while genuine bottlenecks (Slate/Blue) and surges (Amber/Rose) stand out immediately.
- **Dynamic Legend Readout**: Display the active target pace bracket directly in the map legend in `mm:ss /km` (e.g., `Target (CV): 4:24 – 4:46 /km`; `Target (LL): 5:02 – 5:44 /km`), updating reactively whenever `RunnerProfile` or `SessionRunType` changes.

---

### 11.4 Lap Elevation Profile & Multi-Metric Overlay Scientific Specification

#### 11.4.1 Local Elevation Framing (Y-Axis Auto-Scale with `12.0 m` Minimum Span Floor)

Plot all lap records $\mathcal{S}_k^{\text{all}}$ against **lap-local distance** $d_{\text{local},i} = d_{\text{raw},i} - d_{\text{start},k} \in [0.0,\; D_{\text{lap}}]$ on the X-axis, and elevation $z_i$ (shaded gradient area polygon `#64748B` at `~24%` opacity + `1.5 px` `#94A3B8` ridge stroke) anchored to the **Left Y-Axis** (`m`).

Let $z_{\min} = \min_{\mathcal{S}_k^{\text{all}}} z_i$, $z_{\max} = \max_{\mathcal{S}_k^{\text{all}}} z_i$, $\Delta z_{\text{raw}} = z_{\max} - z_{\min}$, and $z_{\text{mid}} = \frac{1}{2}(z_{\min} + z_{\max})$. Enforce a mandatory **`12.0 m` minimum vertical span floor** with `30%` breathing headroom:

$$\Delta z_{\text{plot}} = \max\!\big(12.0\text{ m},\; 1.30 \cdot \Delta z_{\text{raw}}\big), \qquad z_{\text{axis,min}} = z_{\text{mid}} - \frac{\Delta z_{\text{plot}}}{2}, \qquad z_{\text{axis,max}} = z_{\text{mid}} + \frac{\Delta z_{\text{plot}}}{2}$$

- **Flat Track Protection (`25271317917.zip`, $\Delta z_{\text{raw}} \approx 0.4\text{–}1.2\text{ m}$)**: $\Delta z_{\text{plot}} = 12.0\text{ m} \implies \pm 0.5\text{ m}$ barometric flutter spans $< 9\%$ of plot height (clean horizontal flat profile — zero fake mountain artifact).
- **Bridge / Overpass Sensitivity ($\Delta z_{\text{raw}} = 8.0\text{–}10.0\text{ m}$)**: Occupies `67–77%` of vertical plot height with crisp legibility.
- **Steep Climb Sensitivity (`24915433799.zip`, e.g. $\Delta z_{\text{raw}} = 35\text{ m}$)**: $\Delta z_{\text{plot}} = 45.5\text{ m}$, occupying `77%` of chart height with clean top/bottom clearance.

#### 11.4.2 Lap-Local Light Smoothing & Selectable Metric Overlays (7 Streams)

Because Chart 1's `15 s` rolling average blurs intra-lap corner accelerations and short bridge climbs on a `1.0–1.6 km` lap, compute a **5-second centered moving average** ($[j - 2,\; j + 2]$, strictly clamped to `[0, N_lap - 1]`, averaging non-null values) inside the Inspector for kinematic/mechanical streams (`Pace`, `GAP`, `Power`, `Cadence`, `GCT`, `k_leg`), a **3-second centered moving average** (`[j - 1, j + 1]`) for `Heart Rate`, and **Stage 3 smoothed `gradePercent` directly** (no double-smoothing) for `Grade`:

| Overlay Key | Display Label (`EN` / `IT`) | Stream & Smoothing | Unit | Y-Axis Orientation & Min Span | Stroke Color | Sensor-Availability Fallback |
| :--- | :--- | :--- | :---: | :--- | :---: | :--- |
| `grade` | `Grade / Slope` / `Pendenza` | Stage 3 `gradePercent` ($g_i$) | `%` | Standard (up = steeper uphill); dashed `0.0%` reference line; span $\ge [-3\%, +3\%]$ | `#F59E0B` (Amber) | Always enabled when elevation exists; muted/disabled if `0` valid altitude records |
| `paceGap` *(Default)* | `Pace & GAP` / `Passo e GAP` | 5 s smoothed `paceSecPerKm` (solid) + `gapPaceSecPerKm` (dashed) on active samples ($v \ge 1.80\text{ m/s}$, clamped $[150, 600]\text{ s/km}$) | `min/km` | **INVERTED** (faster pace = smaller `sec/km` at **TOP**, slower at **BOTTOM** — 100% consistent with Chart 1 §9.2); min span $\ge 30\text{ s/km}$ | `#0EA5E9` (Cyan solid Pace) + `#38BDF8` (Sky dashed GAP) | Always enabled when `speedMs > 0.1` exists; break stroke across paused stops ($v < 1.80\text{ m/s}$) |
| `heartRate` | `Heart Rate` / `Freq. Cardiaca` | 3 s smoothed `heartRateBpm` | `bpm` | Standard (higher = higher); min span $\ge 10\text{ bpm}$ | `#EF4444` (Crimson Red) | Disabled/hidden with tooltip `"No HR Sensor Data"` if lap has `0` non-null HR samples |
| `power` | `Power` / `Potenza` | 5 s smoothed `powerWatts` | `W` | Standard (higher = higher); min span $\ge 30\text{ W}$ | `#A855F7` (Purple) | Disabled/hidden with tooltip `"No Power Data"` if lap has `0` power samples |
| `cadence` | `Cadence` / `Cadenza` | 5 s smoothed `cadenceSpm` | `spm` | Standard (higher = higher); min span $\ge 10\text{ spm}$ | `#10B981` (Emerald) | Disabled/hidden if lap has `0` cadence samples |
| `gct` | `GCT` / `TCS` | 5 s smoothed `stanceTimeMs` | `ms` | **STANDARD** (higher `ms` = higher, matching Chart 1 `gctFlight` §9.2 so prolonged uphill/fatigued stance rises upward consistently across the dashboard); min span $\ge 20\text{ ms}$ | `#EC4899` (Magenta) | Disabled/hidden with tooltip `"Requires Running Dynamics Sensor"` if lap has `0` GCT samples |
| `gctBalance` *(v1.7.2)* | `L/R Balance` / `Bilanc. S/D` | 5 s smoothed `stanceTimeBalancePercent` (`% Left`) | `% L/R` | **STANDARD** centered around dashed `50.0%` symmetry line (matching Chart 1 `gctBalance` §9.2); min bounds `[49.5%, 50.5%]`; readout displays `L% / R%` | `#818CF8` (Bright Indigo) | Disabled/hidden if lap has `0` GCT balance samples |
| `kLeg` | `Leg Stiffness (k_leg)` / `Rigidezza Gamba (k_leg)` | 5 s smoothed `legStiffnessKNm` (Morin 2005) | `kN/m` | Standard (higher = stiffer); min span $\ge 2.0\text{ kN/m}$ | `#14B8A6` (Teal) | Disabled/hidden with tooltip `"Requires Running Dynamics Sensor"` if lap has `0` valid `k_leg` samples |

#### 11.4.3 Multi-Overlay Concurrency Rule (Max 2 Simultaneous Overlays)

To prevent unreadable spaghetti inside a compact drawer/sheet chart:
- **Default State on Open**: `Pace & GAP` active (single composite overlay sharing one inverted `min/km` Right Y-Axis).
- **Hard Cap = `2` Simultaneous Overlays** (layered atop the always-present Left-Axis Elevation backdrop):
  - **1 Overlay Active**: Elevation on Left Y-Axis (`m`); Overlay #1 on **Right Y-Axis** (solid `2.0 px` stroke, exact top/bottom unit labels in Overlay #1's color).
  - **2 Overlays Active**: Overlay #1 (Primary) owns the **Right Y-Axis** (solid `2.0 px`); Overlay #2 (Secondary) plots on its **own independent auto-scaled vertical range** (dashed `[5, 3]` `1.8 px` stroke) with its min/max physical bounds displayed cleanly in its active legend pill (e.g., `HR: 154–166 bpm`) so incompatible units never share a distorted scale.
  - **3rd Overlay Toggle (FIFO Ergonomics)**: Tapping a 3rd metric chip automatically drops the oldest active overlay, promotes Overlay #2 to Primary, and activates the newly tapped metric as Overlay #2 (zero extra uncheck tap needed), displaying a subtle `"Up to 2 overlays"` / `"Max 2 metriche"` cue.

#### 11.4.4 Live Chart-to-Map Scrub Synchronization Contract

1. **Deterministic Distance Lookup ($O(\log N_k)$)**: Hovering (desktop) or tapping/horizontally dragging (mobile touch, preserving vertical scroll) at normalized horizontal position $u \in [0.0,\; 1.0]$ computes:
   $$d_{\text{target,local}} = u \cdot D_{\text{lap}}, \qquad d_{\text{target,raw}} = d_{\text{start},k} + d_{\text{target,local}}$$
   Binary-search $\mathcal{S}_k^{\text{all}}$ on `rawDistanceM` to find bounding samples $(s_j, s_{j+1})$ and nearest sample $j^* = \arg\min_{r \in \{j, j+1\}} |d_{\text{raw},r} - d_{\text{target,raw}}|$.
2. **Map Beacon Coordinates & Dropout Fallback**:
   - **Smooth Sub-Second Interpolation**: If both $s_j$ and $s_{j+1}$ have `isGpsValid == true`, `!s_{j+1}.isGpsTrackBreak`, $\Delta t \le 4.0\text{ s}$, and $d_{\text{raw},j+1} > d_{\text{raw},j}$, linearly interpolate $(\phi_{\text{scrub}}, \lambda_{\text{scrub}})$ with $\alpha = \text{clamp}\big((d_{\text{target,raw}} - d_{\text{raw},j}) / (d_{\text{raw},j+1} - d_{\text{raw},j}),\; 0.0,\; 1.0\big)$.
   - **Nearest-Valid Fallback**: Else if $s_{j^*}.\text{isGpsValid}$, use $(\phi_{j^*}, \lambda_{j^*})$; else scan outward within the lap for the nearest `isGpsValid == true` sample within $\pm 15.0\text{ s}$ (or $\pm 75.0\text{ m}$); if none exists, hide the map beacon while continuing to update the chart crosshair & readout.
3. **Synchronized Visuals & Mandatory Readout Strip**:
   - Map renders a high-contrast glowing concentric beacon (`6 px` white core, `12 px` active accent ring, `15 px` `#0B0F19` outer halo) moving in zero-latency lockstep with the vertical crosshair on the elevation profile.
   - Compact non-overflowing readout strip above/below the profile displays: **Lap Distance** (`0.62 km` or `620 m`), **Raw Run Distance** (`Raw 2.53 km`), **Altitude** (`128.4 m`), **Smoothed Grade** (`+3.2%`), and **every active overlay metric** at $j^*$ with units (e.g., `Pace 4:25 /km • GAP 4:14 /km • HR 162 bpm`).

---

### 11.5 Pre-Demo Validation Criteria (`DREV-08`)

Before signing off `APPROVED_FOR_DEMO` for Sprint 8, the Domain Expert will audit `diagnostic-report.{md,json}`, automated counter-tests, and Golden PNG screenshots across the following mandatory checks:

1. **Zero Sprint 1–7 Regression Invariance**:
   - `24915433799.zip` (Unfiltered `29/29`): `Overall 84 / 100` (`81/85/84/86`), `28.90 km`, `Avg Pace 5:13 /km`, `GAP 5:09 /km`, `Pa:Hr 4.20%`, `BFDI 0.9 / 100`.
   - `25271317917.zip` (Default `Active`-Only `L2, L4, L6, L8`): `Overall 71 / 100`, `6.38 km`, `Avg Pace / GAP 4:26 /km`, `Avg HR 160.7 bpm`, `Work-Bout Pa:Hr 0.80%`, `Tempo / Lactate Threshold (CV)`.
2. **`test/fixtures/24915433799.zip` (`28.90 km` Hilly Long Run, `29` Laps)**:
   - `hasValidGpsTrack == true`, zero Null-Island `(0, 0)` or non-finite coordinates, valid RDP background compression logged in diagnostic report.
   - Exact mathematical identity across all 29 laps: `Inspector.elevationGainM == SplitSummary.elevationGainM` (`±0.01 m`), `Inspector.elevationLossM == SplitSummary.elevationLossM` (`±0.01 m`), `Inspector.avgGradePercent == SplitSummary.avgGradePercent` (`±0.01%`), and `g_down <= avgGrade <= g_up` inside `[-30%, +30%]`.
   - Visual inspection of a hilly lap in **Grade** coloring (vivid Amber/Red climbs, Emerald flats, Cyan/Blue descents) and **Pace** coloring (dynamically anchored to `Long Endurance Run (LL)` `5:02–5:44 /km` at default `4:35 /km` LT).
3. **`test/fixtures/25271317917.zip` (`4x1600m` Structured Track Workout, `10` Laps)**:
   - `hasValidGpsTrack == true`; 3-layer map hierarchy visibly separates Excluded (`L1, L3, L5, L7, L9, L10` dimmed dashed), Included Non-Selected (`L4, L6, L8` medium solid), and Selected (`L2` foreground + `A`/`B` + directional chevrons on the 400 m oval).
   - **Flat-Track Floor Audit**: On `Lap 2`, verify `z_axis_max - z_axis_min >= 12.0 m` in diagnostic JSON/MD and visually flat elevation line in Golden PNG (zero fake-mountain barometric amplification).
   - **Pace Coloring Audit**: Target legend displays `4:24 – 4:46 /km` (`Tempo / Lactate Threshold (CV)` at `4:35 /km` LT) and paints steady `4:26–4:29 /km` laps Emerald.
   - **Overlay & Scrub Audit**: Verify inverted `Pace & GAP` (faster = higher) + secondary `Heart Rate` (or `k_leg`) dual overlay, FIFO 3rd-toggle replacement, and synchronized live scrub beacon + readout (`Lap Dist`, `Raw Dist`, `Alt`, `Grade`, overlays).
4. **Synthetic Indoor / Corrupt-GPS / Missing-Sensor Counter-Tests**:
   - GPS-less treadmill fixture (`null` coords) $\implies$ `hasValidGpsTrack == false`, clean bilingual `"Indoor / No GPS Track"` fallback, profile inspector remains interactive.
   - Stationary indoor GPS fixture (`d_bbox < 25 m`) $\implies$ `hasValidGpsTrack == false`.
   - Injected `(0.0, 0.0)` Null-Island & `500 m / 1 s` teleport spikes $\implies$ rejected cleanly without distorting bounds or scrub beacon.
   - Missing Power / Running Dynamics fixture $\implies$ unavailable overlay chips cleanly disabled with zero NaNs or exceptions.
5. **Responsive (`1440 px` Desktop & `375 px` Mobile Portrait) & Bilingual (`EN` / `IT`) Audit**:
   - Zero layout shift when Inspector is closed; crisp dark/light tile readability; zero overflow on `375 px` mobile sheet; authentic Italian (`IT`) localization across all §11.6 keys.

---

### 11.6 Canonical Bilingual (`en` / `it`) Sprint 8 Lap GPS Map & Elevation Inspector Glossary

| Localization Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `lap_inspector_title` | `Lap {LapIndex} — GPS & Elevation Inspector` | `Lap {LapIndex} — Mappa GPS e Altimetria` |
| `lap_inspector_open_tooltip` | `Inspect Lap GPS Map & Elevation Profile` | `Ispeziona Mappa GPS e Profilo Altimetrico del Lap` |
| `lap_inspector_prev_lap` | `Previous Lap` | `Lap Precedente` |
| `lap_inspector_next_lap` | `Next Lap` | `Lap Successivo` |
| `lap_inspector_fit_lap` | `Fit Lap` | `Centra Lap` |
| `lap_inspector_fit_run` | `Fit Full Run` | `Centra Corsa` |
| `lap_inspector_map_dark` | `Dark Map` | `Mappa Scura` |
| `lap_inspector_map_light` | `Light Map` | `Mappa Chiara` |
| `lap_inspector_color_highlight` | `Clean Highlight` | `Evidenziazione` |
| `lap_inspector_color_grade` | `Grade / Slope` | `Pendenza` |
| `lap_inspector_color_pace` | `Pace` | `Passo` |
| `lap_inspector_elev_gain` | `Elev Gain (+D)` | `Dislivello + (+D)` |
| `lap_inspector_elev_loss` | `Elev Loss (-D)` | `Dislivello - (-D)` |
| `lap_inspector_avg_grade` | `Avg Grade` | `Pendenza Media` |
| `lap_inspector_max_uphill` | `Peak Uphill` | `Salita Max` |
| `lap_inspector_max_downhill` | `Peak Downhill` | `Discesa Max` |
| `lap_inspector_profile_title` | `Elevation Profile & Telemetry Overlays` | `Profilo Altimetrico e Metriche Sovrapposte` |
| `lap_inspector_overlay_limit_hint` | `Up to 2 overlays` | `Max 2 metriche` |
| `lap_inspector_overlay_grade` | `Grade` | `Pendenza` |
| `lap_inspector_overlay_pace_gap` | `Pace & GAP` | `Passo e GAP` |
| `lap_inspector_overlay_hr` | `Heart Rate` | `Freq. Cardiaca` |
| `lap_inspector_overlay_power` | `Power` | `Potenza` |
| `lap_inspector_overlay_cadence` | `Cadence` | `Cadenza` |
| `lap_inspector_overlay_gct` | `GCT` | `TCS` |
| `lap_inspector_overlay_kleg` | `Leg Stiffness (k_leg)` | `Rigidezza (k_leg)` |
| `lap_inspector_indoor_badge` | `Indoor / No GPS Track` | `Indoor / Nessuna Traccia GPS` |
| `lap_inspector_indoor_subtitle` | `No valid outdoor GPS coordinates found — elevation & telemetry profile remains available below.` | `Nessuna coordinata GPS outdoor valida — il profilo altimetrico e telemetrico resta disponibile qui sotto.` |
| `lap_inspector_grade_steep_down` | `Steep Down (< -4%)` | `Discesa Ripida (< -4%)` |
| `lap_inspector_grade_mod_down` | `Down (-4% to -1.5%)` | `Discesa (-4% / -1.5%)` |
| `lap_inspector_grade_flat` | `Flat (-1.5% to +1.5%)` | `Pianura (-1.5% / +1.5%)` |
| `lap_inspector_grade_mod_up` | `Up (+1.5% to +4%)` | `Salita (+1.5% / +4%)` |
| `lap_inspector_grade_steep_up` | `Steep Up (> +4%)` | `Salita Ripida (> +4%)` |
| `lap_inspector_pace_stop` | `Stop / Slow` | `Fermo / Lento` |
| `lap_inspector_pace_below` | `Slower` | `Più Lento` |
| `lap_inspector_pace_target` | `Target ({RunTypeShort}: {Fast}–{Slow} /km)` | `Target ({RunTypeShort}: {Fast}–{Slow} /km)` |
| `lap_inspector_pace_brisk` | `Brisk` | `Brillante` |
| `lap_inspector_pace_surge` | `Surge` | `Allungo` |
| `lap_inspector_scrub_hint` | `Hover or drag profile to scrub GPS position` | `Passa o trascina sul profilo per scorrere la posizione GPS` |
| `lap_inspector_sensor_unavailable` | `Sensor data unavailable for this lap` | `Dati sensore non disponibili per questo lap` |

---

## 12. Sprint 9 (v1.8) — Automatic Hardware & Sensor Placement Detection + TCX / Degraded-Telemetry Support

Prior to Sprint 9, RunAnalyzer relied on static hardware fields inside `RunnerProfile` (`watchModel`, `hrSensorModel`, `dynamicsSensorModel`, `sensorTier`) and a hardcoded `devIdx == 0` watch fallback, causing misidentification whenever the runner changed watches (e.g., switching from **Garmin Epix Pro Gen 2** to **Garmin fēnix 8**) or imported third-party/smartphone **TCX** activities lacking Running Dynamics and Power telemetry.

Section 12 establishes the authoritative sports-science rules for **file-driven hardware discovery**, **deterministic sensor placement auto-inference**, **HR source truthfulness**, **TCX telemetry cleaning**, and **graceful degraded-telemetry scoring and visualization**.

---

### 12.1 Hardware Identity, Peripheral Filtering & HR Source Truthfulness

#### 12.1.1 Removal of Static Hardware Fields from `RunnerProfile`

`RunnerProfile` MUST store **only runner-intrinsic anthropometric and physiological parameters**: `id`, `name`, `weightKg`, `heightCm`, `explicitLegLengthCm`, `restingHr`, `maxHr`, `lthr`, `thresholdPaceSecPerKm`, and optional `rFtpWatts`.

- **Removed Fields**: `watchModel`, `hrSensorModel`, `dynamicsSensorModel`, and `sensorTier` are removed permanently from `RunnerProfile` and the Profile Drawer UI (`fromJson` must silently ignore legacy keys for backward compatibility with persisted browser profiles).
- **Device-Agnostic Default Profile Name**: Rename default reference profile from `'Default Runner (Epix 2 Pro + HRM-200 + RD Pod)'` to `'Default Runner'` (keeping exact reference anthropometrics/physiology: `91.0 kg`, `172 cm`, `L0 = 80.0 cm`, `HR_rest = 40`, `LTHR = 165`, `HR_max = 180`, `LT = 4:35 /km`).
- **Per-Activity Ownership**: All hardware identities, HR source classification, `SensorPlacementTier`, `DetectedPlacementConfidence`, and `isStrydPower` belong strictly to the **ingested activity** (`DetectedHardwareProfile`), never to `RunnerProfile`.

#### 12.1.2 Recording Device & External Sensor Truthfulness Rules

1. **Primary Recorder Identity**:
   - **`.fit` files**: Resolve `(manufacturer, product)` from `file_id` (`mesg 0`) and `device_info` (`mesg 23`, `device_index == 0`) via an explicit manufacturer/product registry (including Garmin `4312`/`4313`/`4314` = `Garmin Epix Pro (Gen 2) 42/47/51mm`, `4532`/`4533`/`4534`/`4536` = `Garmin fēnix 8 Solar / AMOLED`, Forerunner 255/265/955/965/570/970, fēnix 7/7 Pro, Enduro 2/3, plus Polar, COROS, Suunto, Wahoo, Apple). If a product ID is unrecognized, report `"{Manufacturer} Device (ID {productId})"` (or `"Unknown Recording Device"`) — **never** hardcode a watch model for `device_index == 0`.
   - **`.tcx` files**: Extract `<Activity><Creator><Name>` verbatim (e.g., `RunnerUp Pixel 11 Pro with barometer`) and optional `<Version>` (`Major.Minor`).
2. **Strict Non-Running Peripheral Exclusion**:
   - **Ignore Bluetooth audio/headphones completely**: Any paired audio device (e.g., `OpenRun by Shokz` appearing in Garmin proprietary `mesg 147` or BLE audio/headset descriptors) has zero biomechanical relevance and MUST be filtered out prior to display and inference.
   - **Omit shoes / footwear / gear completely**: Do not display or prompt for footwear metadata.
   - **Filter internal bus components**: Exclude internal GNSS, barometer, radio, and sensor-hub `device_info` entries from the user-facing external sensor list (retaining `local_device_type == 8` strictly for internal HR-source inference).
3. **Heart Rate Source Classification Hierarchy**:
   Evaluate HR provenance strictly in descending order of physiological validity:
   - **Level 1 — External HR Strap / Armband (`externalStrap`)**: Present in `.fit` `device_info` with ANT+ HR (`source_type == 1 && device_type == 120`), BLE HR (`source_type == 3 && device_type == 1`), or known Garmin HRM product ID (`4606` = `Garmin HRM 200`, `4130` = `HRM-Pro Plus`, `3300` = `HRM-Pro`, `4440` = `HRM-Fit`, `3299` = `HRM-Dual`, `1752`/`2327` = `HRM-Run`, `1743` = `HRM-Tri`, `4607` = `HRM 600`), enriched with paired sensor name from `mesg 147` when present. Always overrides `local_device_type == 8` (watches still log the local OHR chip even when an external strap supplies HR).
   - **Level 2 — Optical Wrist HR (`opticalWrist`)**: `hasHeartRate == true`, **no** external HR strap detected in `device_info`, and `local_device_type == 8` (or a known OHR-equipped watch is the primary recorder). Label: `Optical Wrist HR ({RecorderName})` / `FC Ottica da Polso ({RecorderName})`.
   - **Level 3 — Unspecified HR Source (`unspecified`)**: `hasHeartRate == true`, but the file carries no HR sensor hardware metadata (standard for `.tcx` files such as `25136401457_ACTIVITY.tcx`, or stripped `.fit` exports). Label: **`Heart Rate (Source Unspecified)`** / **`Frequenza Cardiaca (Sensore Non Specificato)`**. **Hard Rule**: Never fabricate a chest strap model or assume optical wrist HR when sensor provenance is absent.
   - **Level 4 — No HR Telemetry (`none`)**: `hasHeartRate == false`. Label: `No HR Telemetry` / `Nessun Dato FC`.

---

### 12.2 Deterministic Sensor Placement Tier Auto-Inference Hierarchy

Define the telemetry-backed placement state on every analyzed activity:
- `SensorPlacementTier? inferredPlacementTier` (`tier1PelvicCoM`, `tier2ThoracicStrap`, `tier3Footpod`, `tier4WristOnly`, or **`null`** when no Running Dynamics exist)
- `DetectedPlacementConfidence placementConfidence`:
  - `verified` — Running Dynamics telemetry is present AND hardware metadata unambiguously identifies sensor placement.
  - `assumedUnknownFallback` — Running Dynamics telemetry is present, BUT hardware metadata cannot confirm sensor placement (triggers mandatory Placement Unknown Warning).
  - `noRunningDynamics` — Activity contains zero Running Dynamics streams (`inferredPlacementTier == null`; no placement warning; triggers Degraded-Telemetry Mode §12.4).

#### 12.2.1 Telemetry Gate & Strict 5-Level Priority Hierarchy

Define `hasRunningDynamicsStreams` = at least one cleaned/raw record contains non-null `stance_time`, `vertical_oscillation`, `stance_time_balance`, or `vertical_ratio`. *(Single-channel `cadence` and speed/cadence-derived `step_length` do NOT constitute Running Dynamics.)*

| Priority | Condition (Hardware + Telemetry Evidence) | `inferredPlacementTier` | `placementConfidence` | `isStrydPower` |
| :---: | :--- | :--- | :--- | :---: |
| **Gate 0** | `!hasRunningDynamicsStreams` (e.g., `25136401457.zip` TCX or GPS+HR+Cadence watch) | `null` | `noRunningDynamics` | `false` *(unless Stryd dev fields present)* |
| **1** | `hasRunningDynamicsStreams` **AND** Waist/Pelvic RD Pod in `device_info`: Garmin RD Pod (`mfg == 1 && prod == 2593`), OR ANT+ RD Pod (`source_type == 1 && device_type == 30`), OR known pelvic pod name (`"RD Pod"`, `"Running Dynamics Pod"`, `"Lumo Run"`) | `tier1PelvicCoM` | `verified` | `false` |
| **2** | Priority 1 unmatched **AND** confirmed **RD-capable thoracic chest strap** in `device_info`: Garmin `HRM-Run` (`1752`/`2327`), `HRM-Tri` (`1743`), `HRM-Pro` (`3300`), `HRM-Pro Plus` (`4130`), `HRM-Fit` (`4440`), `HRM 600` (`4607`), or `TICKR X`. *(**MUST exclude** HR-only straps such as `HRM-200` [`4606`], `HRM-Dual` [`3299`], Polar H10, standard TICKR!)* | `tier2ThoracicStrap` | `verified` | `false` |
| **3** | Priorities 1–2 unmatched **AND** shoe-mounted footpod in `device_info`/`developer_data_id`: Stryd (`mfg == 265` / `"Stryd"`), RunScribe (`mfg == 113`), or ANT+ SDM (`source_type == 1 && device_type == 124`) | `tier3Footpod` | `verified` | `true` **iff** Stryd confirmed (`mfg == 265` or Stryd dev fields) |
| **4** | Priorities 1–3 unmatched **AND** primary recorder (`devIdx == 0`) is a **confirmed Wrist-RD-capable watch** (e.g., Garmin Epix Pro Gen 2, fēnix 7 Pro / 8 / E, FR 265/955/965/570/970, Enduro 2/3, Tactix 7 Pro/8, Marq Gen 2, Instinct 3, Venu 3/4; Polar Vantage V3/Grit X2 Pro; Apple Watch Series 8+/Ultra) **AND** no unrecognized external RD/SDM sensor is present | `tier4WristOnly` | `verified` | `false` |
| **5** | `hasRunningDynamicsStreams` **AND** Priorities 1–4 all unmatched (stripped `device_info`, unrecognized 3rd-party pod, ambiguous multi-mount pod such as COROS POD 2, or unknown recorder exporting RD) | **`tier4WristOnly`** *(Conservative Fallback)* | **`assumedUnknownFallback`** | `true` **iff** Stryd dev fields explicitly present, else `false` |

- **Critical HRM-200 Rule**: `Garmin HRM 200` (`prod=4606`) is an ECG Heart-Rate-only strap with **no** Running Dynamics accelerometer. When paired with a `fēnix 8` (`prod=4536`) **and** an `RD Pod` (`prod=2593`) — as in `25271317917.zip` — Priority 1 matches `tier1PelvicCoM` (`verified`). When paired with a `fēnix 8` **without** an RD Pod, Priority 1–3 do not match and Priority 4 accurately resolves `tier4WristOnly` (`verified`), because the watch wrist accelerometer generated the RD telemetry.

#### 12.2.2 Unknown Placement Fallback Scientific Rationale & Mandatory Warning

- **Why `tier4WristOnly` is the Optimal Conservative Fallback**: When Running Dynamics streams exist without verifiable placement provenance, assuming `Tier 1 (Gold Standard CoM)` or `Tier 2 (Thoracic)` would falsely inflate clinical precision if the streams actually originated from a wrist IMU or misaligned third-party sensor, and assuming `Tier 3 (Stryd)` would silently corrupt Running Power (`c = 1.04` vs `1.32`) and `RE_GAP` thresholds. Defaulting to `tier4WristOnly` (`Estimated` confidence, `isStrydPower = false` unless Stryd developer fields exist) protects against over-confident clinical claims while keeping all Morin (2005) and kinematic calculations active. *(Even if `stance_time_balance` is present — implying a non-wrist sensor — placement between waistband, chest, or dual-footpod remains unverifiable, so `assumedUnknownFallback` and the warning MUST still be shown.)*
- **Mandatory Placement Unknown Warning**: Whenever `placementConfidence == assumedUnknownFallback`, display a prominent amber warning banner/popover (accessible from the Activity Hardware Banner and Sensor Confidence badge) stating:
  - **English (`en`)**: *"Running Dynamics sensor placement could not be verified from this file. RunAnalyzer is applying a conservative fallback (**Tier 4 — Estimated confidence**, standard mechanical power scaling). Interpret **Vertical Oscillation (Δy) / Vertical Ratio / SEF**, **GCT & Leg Stiffness (k_leg)** (±5–15 ms timing bias shifts k_leg by ~6–9%), **L/R Balance baseline offset** (rely on intra-run fatigue drift instead), and **Power / RE_GAP** thresholds with caution."*
  - **Italian (`it`)**: *"Impossibile verificare la posizione del sensore Running Dynamics da questo file. RunAnalyzer applica un fallback conservativo (**Tier 4 — Confidenza Stimata**, scala potenza meccanica standard). Interpreta con cautela **Oscillazione Verticale (Δy) / Rapporto Verticale / SEF**, **TCS e Rigidezza Gamba (k_leg)** (un bias di ±5–15 ms varia k_leg del ~6–9%), **offset statico Bilanciamento S/D** (affidati alla deriva da fatica) e soglie **Potenza / RE_GAP**."*

---

### 12.3 TCX Ingestion & Signal Hygiene (`25136401457.zip` Support)

RunAnalyzer must seamlessly ingest uncompressed `.tcx` and `.zip` archives containing `.tcx` (Garmin Training Center XML v2, e.g., `25136401457_ACTIVITY.tcx`) into the exact same `RawFitActivity` domain model with zero downstream parser branching:

1. **Archive Dispatch**: Inside `ActivityIngestor`, inspect ZIP entries for `.fit` first; if no `.fit` exists, accept `.tcx` (case-insensitive). For raw byte uploads, detect XML/TCX header (`<?xml` or `<TrainingCenterDatabase`) alongside FIT `.FIT` magic.
2. **Trackpoint Extraction**:
   - Timestamp (`<Time>` ISO-8601 UTC), GPS (`<Position><LatitudeDegrees>`, `<LongitudeDegrees>`), Altitude (`<AltitudeMeters>`), Cumulative Distance (`<DistanceMeters>`), Heart Rate (`<HeartRateBpm><Value>`), Power (`<ns3:Watts>` / `<Watts>` if present), Explicit Speed (`<ns3:Speed>` / `<Speed>` if present).
   - **Single-Leg `RunCadence` Normalization**: TCX v2 `<RunCadence>` reports single-leg strides/min (rpm). Convert deterministically to total steps/min:
     $$\text{SPM} = \begin{cases} 2 \cdot c_{\text{raw}} & \text{if } c_{\text{raw}} \in (40,\; 125] \\ c_{\text{raw}} & \text{if } c_{\text{raw}} \in (125,\; 240] \\ \text{null} & \text{otherwise} \end{cases}$$
3. **TCX Derived Speed (`ΔDistance / ΔTime`) with Smartphone-GPS Spike & Stall Hygiene**:
   - When `<Speed>` is absent on trackpoints (standard in `RunnerUp` and many TCX exports):
     - If `<DistanceMeters>` is also absent, synthesize cumulative distance via Haversine surface increments between consecutive sane GPS fixes (§11.1.1).
     - Partition records into contiguous temporal runs broken wherever $\Delta t_i = t_i - t_{i-1} > 3.0\text{ s}$ (timer pause/dropout) or $\Delta t_i \le 0$.
     - Compute a **5-point centered finite-difference speed** ($[i - 2,\; i + 2]$, clamped within the contiguous temporal run; falling back to $[i - 1,\; i + 1]$ or one-sided difference at block boundaries):
       $$v_i = \frac{\max\big(0.0,\; d_{\text{right}} - d_{\text{left}}\big)}{t_{\text{right}} - t_{\text{left}}}$$
     - **Spike & Pause Protection**: Reject single-interval GPS jumps where raw $\Delta d / \Delta t > 12.0\text{ m/s}$ (masked to `null` for Stage 1 interpolation); mark gap boundary samples ($\Delta t_i > 3.0\text{ s}$) with `v = 0.0` so Stage 2's $\pm 3\text{ s}$ pause-trimming operates identically to `.fit`.
     - *Scientific Rationale*: A 5-point ($\sim 4\text{ s}$) centered distance window eliminates 1-second smartphone GNSS stall/catch-up oscillations (`0.0 m/s` followed by `6.5 m/s` on flat loops like `25136401457_ACTIVITY.tcx`) that would otherwise falsely trip Stage 2's `v < 0.5 m/s` pause gate mid-stride, while keeping lap transitions crisp and preserving exact distance-weighted `avgSpeed = movingDistM / movingSec`.
4. **Telemetry-Adaptive Stage 2 Active Running Gate (`SignalCleaner`)**:
   - When `cadenceSpm` is present (`maskedCad[i] != null`): enforce the exact canonical Sprint 1–8 gate ($v_i \ge 1.80\text{ m/s} \land \text{SPM}_i \ge 135.0 \land \text{activity\_type}_i \ne 6$).
   - When `cadenceSpm` is absent (`maskedCad[i] == null`, e.g., cadence-less TCX or $> 3\text{ s}$ cadence dropout): gate strictly on $v_i \ge 1.80\text{ m/s} \land \text{activity\_type}_i \ne 6$ (retaining $\pm 3\text{ s}$ pause trimming) so valid GPS running segments are never falsely dropped.
5. **TCX Lap Import**: Map each `<Lap>` element into `RawLap` (`startTime`, `totalElapsedTimeSec`, `totalDistanceM`, `avgHeartRateBpm`, `maxHeartRateBpm`, `avgSpeedMs`, `avgCadenceSpm`). Map `<Intensity>Active</Intensity>` $\to$ `LapPhase.active` and `<Intensity>Resting</Intensity>` $\to$ `LapPhase.rest`. When all laps share `Active` with zero `Rest`/`Warm-Up`/`Cool-Down` (as in `25136401457_ACTIVITY.tcx`'s 27 manual ~380 m track loops), all laps are included by default as a single contiguous block (`hasInterleavedRestInFullSession = false`) and `RunTypeDetector` evaluates continuous Rules 1–6 accurately.

---

### 12.4 Degraded-Telemetry / No-Running-Dynamics Mode Behavior

When an activity lacks Running Dynamics (`placementConfidence == noRunningDynamics`) and/or Power (`hasPower == false`) — such as `25136401457.zip` (GPS + Barometer Altitude + HR + Cadence only) — RunAnalyzer MUST NEVER fabricate placeholder `80/100` scores, `0.0` chart bars, `NaN`s, or red false-alarm badges.

#### 12.4.1 Weight-Renormalized, Nullable 4-Pillar Health Scoring (`ThresholdEvaluator`)

Replace fixed `null -> 80.0` defaults and `bLPct == null -> devBal = 0.0` with **strict available-weight renormalization**:

1. **Per-Pillar Weighted Mean**: For each pillar $p \in \{\text{spring}, \text{economy}, \text{symmetry}, \text{durability}\}$ with canonical sub-metrics $\{(m_j, w_{p,j})\}$ ($\sum_j w_{p,j} = 1.00$):
   - Let $\mathcal{A}_p = \{ j : m_j \ne \text{null} \}$ and $W_p = \sum_{j \in \mathcal{A}_p} w_{p,j}$ (`availableWeightFraction` $\in [0.0, 1.0]$).
   - If $\mathcal{A}_p = \emptyset$ ($W_p = 0$): **Pillar Score $S_p = \texttt{null}$** (`N/A` — displayed cleanly as unavailable, NOT `80/100` or `90/100`).
   - Otherwise:
     $$S_p = \text{clamp}\!\left(\text{round}\!\left(\frac{\sum_{j \in \mathcal{A}_p} w_{p,j} \cdot S(m_j)}{W_p}\right),\; 20,\; 100\right)$$
   - Flag `isPartial = (W_p > 0.0 && W_p < 0.999)` so partial pillars display a transparent telemetry scope label (e.g., on `25136401457.zip`: Economy = `Cadence Only` [$W = 0.20$]; Durability = `Cardio Only (Pa:Hr)` [$W = 0.40$]; Spring = `N/A`; Symmetry = `N/A`).
2. **Overall Health Score Renormalization**: Let $\mathcal{P}_{\text{avail}} = \{ p : S_p \ne \text{null} \}$ with canonical pillar weights $w_{\text{spring}} = 0.28$, $w_{\text{economy}} = 0.27$, $w_{\text{symmetry}} = 0.20$, $w_{\text{durability}} = 0.25$:
   - If $\mathcal{P}_{\text{avail}} = \emptyset$: `overallScore = null` (`N/A`).
   - Otherwise:
     $$S_{\text{overall}} = \text{clamp}\!\left(\text{round}\!\left(\frac{\sum_{p \in \mathcal{P}_{\text{avail}}} w_p \cdot S_p}{\sum_{p \in \mathcal{P}_{\text{avail}}} w_p}\right),\; 0,\; 100\right)$$
   - Expose `availablePillarCount = |\mathcal{P}_{\text{avail}}|` (`0..4`). When `< 4`, display a calm badge: `Partial Telemetry ({N}/4 Pillars)` / `Telemetria Parziale ({N}/4 Pilastri)`.
3. **Exact Sprint 1–8 Full-Telemetry Invariance Proof**: When all 15 sub-metrics are non-null (as on `24915433799.zip` and `25271317917.zip`), $W_p \equiv 1.00$ for all 4 pillars and $\sum w_p \equiv 1.00$, guaranteeing **bit-for-bit identical scores** (`84/100` and `71/100`).

#### 12.4.2 Tier-by-Tier Graceful Degradation Matrix (TCX / No-RD Mode)

| Dashboard Layer | Available Telemetry (Active on `25136401457.zip`) | Missing Telemetry Behavior (Zero `NaN` / Zero False Warnings) |
| :--- | :--- | :--- |
| **Activity Hardware Banner** | Recorder (`RunnerUp Pixel 11 Pro with barometer`), HR (`Heart Rate (Source Unspecified)`), neutral badge `No Running Dynamics` | Zero hardcoded watch/strap models; zero Placement Unknown Warning |
| **Tier 1 — Health Gauges** | Overall (renormalized over available pillars), Economy (`Cadence Only`), Durability (`Cardio Only Pa:Hr`) | Spring-Mass Elasticity & Bilateral Symmetry show muted `N/A` + `Requires RD Sensor` |
| **Tier 1 — 16 KPI Cards** | `Cadence (SPM)`, `Derived Step Length (L_step = 60v/SPM)`, `Aerobic Decoupling (Pa:Hr)` with dynamic 3-zone badges | RD & Power cards (`k_leg`, `k_vert`, `F_max`, `SEF`, `GCT`, `Flight`, `DF`, `VR`, `ORI`, `RE_GAP`, `L/R Bal`, `BFDI`, `ΔAsym`) render neutral muted `N/A` + `Requires RD` / `Requires Power` (never `0.0` or red badges) |
| **Tier 1 — Virtual Coach** | **Rule 1** (Cadence-only trigger `spm < refSpm - 6.0` with cadence-appropriate phrasing when `ORI == null`), **Rule 5** (`Pa:Hr` Cardiac Drift), **Strengths** (`Solid Aerobic Durability` + `Optimal Cadence Economy` when optimal) | **Rules 2, 3, 4** silently skipped; displays informational scope note explaining RD-dependent coaching rules are paused |
| **Chart 1 (Time-Series)** | `Pace`, `GAP`, `HR`, `Cadence`, `Elevation`, derived `Step Length` | Unavailable stream chips (`Power`, `k_leg`, `GCT`, `VO`, `L/R Bal`) cleanly hidden/disabled |
| **Charts 2, 3, 4, 7A** | N/A (require `GCT`, `k_leg`, `DF`, `L/R Bal`) | Render compact, clean **Telemetry Unavailable Card** (`Requires Running Dynamics Sensor`) — never empty axes or zero bars |
| **Chart 5 (Aerobic Decoupling)** | **100% Active**: `EF_GAP` (`m/beat`), `H1/H2` means, OLS trendline, `Pa:Hr %` | `EF_Power` / `Pw:Hr` toggle cleanly hidden when `hasPower == false` |
| **Chart 6 (Pace Buckets)** | **Active (Cadence & Step Length)**: `0:15/km` buckets plotting observed vs. theoretical cadence and derived step length | Nullable bucket RD fields (`avgStanceTimeMs`, `avgLegStiffnessKNm`, `avgVerticalRatioPercent`) — never plot `0.0 ms` GCT |
| **Tier 4 — Heatmap Table (`7B`)** | All laps (`27` × `~380 m` on `25136401457.zip`): `SPLIT`, `DIST`, `PACE`, `GAP`, `GRADE`, `HR`, `CADENCE`, `STEP L` (derived) | Unavailable RD & Power columns display clean muted `—` cells (zero `0.0`, zero red shading) |
| **Sprint 8 GPS & Elevation Inspector** | **100% Active**: 27 track loops, barometric elevation profile, `Grade`, `Pace & GAP`, `HR`, `Cadence` overlays + scrub beacon | `Power`, `GCT`, `L/R Bal`, `k_leg` overlay chips cleanly disabled |

---

### 12.5 Pre-Demo Validation Criteria (`DREV-09`) & Bilingual Glossary

#### 12.5.1 Mandatory Quantitative & Forensic Validation Targets

1. **Zero Regression Invariance on `.fit` Fixtures (Profile Hardware Fields Removed)**:
   - **`24915433799.zip`**: Auto-detects `Garmin Epix Pro (Gen 2) 47mm` (`prod=4313`), `Garmin HRM 200` (`prod=4606`), `Garmin Running Dynamics Pod` (`prod=2593`) $\implies$ `tier1PelvicCoM` (`verified`), `isStrydPower = false`, **exact `84 / 100`** (`81/85/84/86`), `28.90 km`, `Pa:Hr 4.20%`, `BFDI 0.9 / 100`.
   - **`25271317917.zip` (`Active`-Only `L2, L4, L6, L8`)**: Auto-detects **`Garmin fēnix 8 AMOLED (47/51mm)`** (`prod=4536` — fixing the reported Epix bug!), `Garmin HRM 200` (`prod=4606`), `Garmin Running Dynamics Pod` (`prod=2593`), **ignores `OpenRun by Shokz`** $\implies$ `tier1PelvicCoM` (`verified`), `isStrydPower = false`, **exact `71 / 100`**, `6.38 km`, `Avg Pace / GAP 4:26 /km`, `Avg HR 160.7 bpm`, `Work-Bout Pa:Hr 0.80%`.
2. **Real TCX Fixture (`test/fixtures/25136401457.zip` — `25136401457_ACTIVITY.tcx`)**:
   - Recorder = `RunnerUp Pixel 11 Pro with barometer`; HR Source = `Heart Rate (Source Unspecified)`; `inferredPlacementTier == null`; `placementConfidence == noRunningDynamics`; zero placement-unknown warning.
   - `27` laps imported (`~10.08 km`), plausible derived pace & GAP (`5-pt` centered speed with zero phantom stop gaps), double-leg `Cadence` (`~160–185 spm`), derived `Step Length`, live `Pa:Hr`, `hasValidGpsTrack == true`.
   - Health Scores: Spring = `null` (`N/A`), Symmetry = `null` (`N/A`), Economy = live (`Cadence Only`), Durability = live (`Cardio Only Pa:Hr`), Overall = weight-renormalized (`Partial Telemetry 2/4 Pillars`). Zero `NaN`s, zero `80/100` placeholders, zero red alerts on missing RD/Power KPIs/table cells.
3. **Synthetic Sensor-Inference Counter-Tests**:
   - `fēnix 8` + `HRM 200` (no RD Pod) with RD streams $\implies$ `tier4WristOnly` (`verified`) (proves HR-only `HRM 200` does NOT falsely trigger `tier2ThoracicStrap`).
   - `fēnix 8` + `HRM-Pro Plus` (`prod=4130`) with RD streams $\implies$ `tier2ThoracicStrap` (`verified`).
   - Stryd (`mfg=265`) with RD/Power streams $\implies$ `tier3Footpod` (`verified`, `isStrydPower = true`).
   - Stripped `device_info` + RD streams $\implies$ `tier4WristOnly` (`assumedUnknownFallback`, `isStrydPower = false`) + visible **Placement Unknown Warning**.
   - Cadence-less TCX/FIT ($v \ge 1.80\text{ m/s}$, `cadenceSpm == null`) $\implies$ active running samples retained cleanly without empty-activity collapse.

#### 12.5.2 Canonical Bilingual (`en` / `it`) Sprint 9 Hardware & Degraded-Telemetry Glossary

| Localization Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `hw_recorder_label` | `Recorder` | `Dispositivo` |
| `hw_hr_optical_wrist` | `Optical Wrist HR ({Recorder})` | `FC Ottica da Polso ({Recorder})` |
| `hw_hr_unspecified` | `Heart Rate (Source Unspecified)` | `Frequenza Cardiaca (Sensore Non Specificato)` |
| `hw_hr_none` | `No HR Telemetry` | `Nessun Dato FC` |
| `hw_placement_verified` | `Verified Sensor Placement` | `Posizione Sensore Verificata` |
| `hw_placement_unknown_badge` | `Sensor Placement Unknown (Estimated Fallback)` | `Posizione Sensore Sconosciuta (Stima Conservativa)` |
| `hw_placement_unknown_warning` | `Running Dynamics sensor placement could not be verified from this file. Applying conservative Tier 4 (Estimated) fallback — interpret Δy/VR/SEF, GCT & k_leg (±5–15 ms bias shifts k_leg ~6–9%), static L/R Balance offset, and Power/RE_GAP thresholds with caution.` | `Impossibile verificare la posizione del sensore Running Dynamics da questo file. Applicato fallback conservativo Tier 4 (Stimato) — interpreta con cautela Δy/VR/SEF, TCS e k_leg (bias ±5–15 ms varia k_leg ~6–9%), offset statico Bilanciamento S/D e soglie Potenza/RE_GAP.` |
| `telemetry_no_rd_badge` | `No Running Dynamics` | `Senza Running Dynamics` |
| `telemetry_partial_pillars_badge` | `Partial Telemetry ({Available}/4 Pillars)` | `Telemetria Parziale ({Available}/4 Pilastri)` |
| `telemetry_pillar_cadence_only` | `Partial (Cadence Only)` | `Parziale (Solo Cadenza)` |
| `telemetry_pillar_cardio_only` | `Partial (Cardio Pa:Hr Only)` | `Parziale (Solo Cardio Pa:Hr)` |
| `telemetry_requires_rd` | `Requires Running Dynamics Sensor` | `Richiede Sensore Running Dynamics` |
| `telemetry_requires_power` | `Requires Power Sensor` | `Richiede Sensore Potenza` |
| `coach_partial_scope_note` | `Biomechanical rules (Stiffness, Vertical Bounce, L/R Symmetry) require a Running Dynamics sensor. Evaluating Cadence & Cardiovascular Durability (Pa:Hr).` | `Le regole biomeccaniche (Rigidezza, Rimbalzo Verticale, Simmetria S/D) richiedono un sensore Running Dynamics. Valutazione attiva su Cadenza e Tenuta Cardiovascolare (Pa:Hr).` |

---

## 13. Sprint 10 (v1.9) — Precision Single-Lap Duration/Distance Boundary Editing & Full-Run Synchronized Map Specification

To keep the main RunAnalyzer dashboard lightweight while giving runners and coaches surgical control over lap boundaries, Sprint 10 replaces the expanded inline editor with a **Compact Dashboard Summary Bar** plus a **Dedicated Lap, Phase & Map Editor Modal** operating on an isolated local draft (`Apply` / `Cancel`). Section 13 establishes the exact mathematical contracts for inverse elapsed-time-to-distance lookup, local single-lap duration/distance boundary shifting, pin-drag and hover telemetry readouts, 60 FPS full-run GPS map synchronization, and strict Sprint 1–9 biomechanical invariance.

---

### 13.1 Deterministic Inverse Lookup (`elapsedSec -> distanceM`) & Stopped-Plateau Handling

Let the full-run cleaned sample stream (`fullCleaned`) be $\mathcal{R} = (r_0, r_1, \dots, r_{M-1})$ ordered by non-decreasing elapsed time $0.0 = t_0 \le t_1 \le \dots \le t_{M-1} = T_{\text{raw,total}}$ (`elapsedSec`) and monotonically non-decreasing cumulative distance $0.0 = d_0 \le d_1 \le \dots \le d_{M-1} = D_{\text{raw,total}}$ (`rawDistanceM`).

#### 13.1.1 Canonical Forward & Inverse Mapping Pair

1. **Forward Lookup — `interpolateElapsedSecAtDistance(targetDistM)` ($T(d)$)**:
   - Given $d \in [d_0, d_{M-1}]$, binary-search $\mathcal{R}$ (`O(log M)`) for the first (leftmost) index $j \in \{0, \dots, M-2\}$ with $d_{j+1} \ge d$ (so on any constant-distance stopped plateau $d_a = d_{a+1} = \dots = d_b = d_{\text{stop}}$, $T(d_{\text{stop}}) = t_a$, the deterministic first-arrival timestamp).
   - If $d_{j+1} > d_j$: return $t_j + \frac{d - d_j}{d_{j+1} - d_j} \cdot (t_{j+1} - t_j)$; else return $t_j$.
2. **Inverse Lookup — `interpolateDistanceAtElapsedSec(targetElapsedSec)` ($D(t)$)**:
   - **Boundary Clamps**:
     - If $M = 0$: return `0.0`.
     - If $t \le t_0$: return $d_0$.
     - If $t \ge t_{M-1}$: return $d_{M-1}$.
   - **Binary Search (`O(log M)`)**: Find the greatest index $j \in \{0, \dots, M-2\}$ such that $t_j \le t \le t_{j+1}$ (if duplicate timestamps $t_j = t_{j+1} = t$ exist, advance to the rightmost index with $t_j \le t$ so $t_{j+1} > t$, or return $d_{M-1}$ at the tail).
   - **Linear Interpolation**:
     $$D(t) = \begin{cases} d_j + \dfrac{t - t_j}{t_{j+1} - t_j} \cdot (d_{j+1} - d_j) & \text{if } t_{j+1} > t_j \\[6pt] d_{j+1} & \text{if } t_{j+1} = t_j \end{cases}$$
   - **Monotonicity Guarantee**: Because $d_j \le d_{j+1}$ everywhere, $D(t)$ is guaranteed continuous, finite (zero `NaN`/`Infinity`), and monotonically non-decreasing across $[0.0,\; T_{\text{raw,total}}]$.

#### 13.1.2 Deterministic Stopped / Paused Plateau Handling

During traffic-light stops, water breaks, or auto-pause segments, elapsed time advances while cumulative distance remains flat: $d_a = d_{a+1} = \dots = d_b = d_{\text{stop}}$ for $t_a < t_{a+1} < \dots < t_b$.

1. **Direct Numeric Duration Entry (`T_target`)**:
   - For any $t \in [t_a, t_b]$, $D(t) = d_{\text{stop}}$ deterministically.
   - Because `EditableLap` boundaries are canonically stored in raw cumulative meters ($b_k$, §8.1.1), immediately after updating $b'_k$ the displayed duration re-reads $T(b'_k)$ so Distance and Duration inputs remain 100% mutually consistent with the physical distance boundary.
2. **Duration Stepper (`+Δt` / `-Δt`) Plateau-Escape Rule**:
   - If a stepper click requests a signed time shift $\Delta t \ne 0$ that lands inside a flat stopped plateau where $D(\tau_{\text{raw}}) == b_k$ (zero distance advance) while $b_k$ is not already at its legal clamp limit ($b_{k,\max}$ for rightward shift, $b_{k,\min}$ for leftward shift):
     - **Rightward Escape** (increasing boundary distance): scan forward from $b$ to the first sample $q > b$ with $d_q > d_{\text{stop}}$ and set $d_{\text{escaped}} = d_q$ (clamped to $[b_{k,\min}, b_{k,\max}]$).
     - **Leftward Escape** (decreasing boundary distance): scan backward from $a$ to the last sample $q < a$ with $d_q < d_{\text{stop}}$ and set $d_{\text{escaped}} = d_q$ (clamped to $[b_{k,\min}, b_{k,\max}]$).
   - *Rationale*: Prevents duration stepper buttons from appearing "frozen" when a lap boundary touches a 30–60 s traffic-light stop, while preserving strict determinism and zero phantom distance invention.
3. **Timer-Pause Gap (`Δt > 3.0 s` with `Δd > 0`)**: Linear interpolation over $(t_j, d_j) \to (t_{j+1}, d_{j+1})$ stays strictly bounded inside $[d_j, d_{j+1}]$ with zero extrapolation.

---

### 13.2 Local Boundary Shift Equations & Clamping Guardrails

Let the modal's local draft partition be $\mathcal{L}_{\text{draft}} = (E_1, \dots, E_N)$ ($N \ge 1$) with raw cumulative distance boundaries $0.0 = b_0 < b_1 < \dots < b_{N-1} < b_N = D_{\text{raw,total}}$ and boundary elapsed times $\tau_k = T(b_k)$ ($\tau_0 = 0.0$, $\tau_N = T_{\text{raw,total}}$). Every lap $E_i$ has individual distance $D_i = b_i - b_{i-1}$ (m) and individual duration $T_i = \tau_i - \tau_{i-1}$ (s). The minimum lap separation guardrail from §8.1.3 remains strictly $\Delta d_{\min} = \texttt{minLapDistanceM} = 50.0\text{ m}$.

- **Single-Lap Degenerate Guard ($N = 1$)**: Both $b_0 = 0.0$ and $b_1 = D_{\text{raw,total}}$ are immutable activity anchors. Duration and Distance numeric inputs and steppers MUST be disabled/read-only with an explanatory hint (`"Split lap first to edit length"`).

#### 13.2.1 Case A — Interior or First Lap ($1 \le i < N$, $N \ge 2$)

Editing Lap $i$ moves **ONLY its end boundary $b_i$** (shared between $E_i$ and $E_{i+1}$). Lap $E_{i+1}$ absorbs the exact opposite delta ($\Delta D_{i+1} = -\Delta D_i$, $\Delta T_{i+1} = -\Delta T_i$); all other laps ($E_1 \dots E_{i-1}$ and $E_{i+2} \dots E_N$) remain **strictly untouched**.

- **Legal Boundary Corridor**:
  $$b_{i,\min} = b_{i-1} + 50.0\text{ m}, \qquad b_{i,\max} = b_{i+1} - 50.0\text{ m}$$
- **Legal Individual Distance & Duration Bounds**:
  $$D_{i,\min} = 50.0\text{ m}, \qquad D_{i,\max} = (b_{i+1} - b_{i-1}) - 50.0\text{ m} = D_i + D_{i+1} - 50.0\text{ m}$$
  $$T_{i,\min} = \max\big(1.0\text{ s},\; T(b_{i,\min}) - \tau_{i-1}\big), \qquad T_{i,\max} = T(b_{i,\max}) - \tau_{i-1}$$
- **Distance Target Edit** ($D_{\text{target,km}} \implies D_{\text{target,m}} = 1000.0 \cdot D_{\text{target,km}}$, or stepper $D_i + \Delta D$):
  $$b'_i = \text{clamp}\big(b_{i-1} + D_{\text{target,m}},\; b_{i,\min},\; b_{i,\max}\big)$$
- **Duration Target Edit** ($T_{\text{target}}$ in seconds, or stepper $T_i + \Delta t$):
  $$\tau'_{i,\text{raw}} = \tau_{i-1} + T_{\text{target}} \quad (\text{or } \tau_i + \Delta t)$$
  $$b'_i = \text{clamp}\big(D(\tau'_{i,\text{raw}}),\; b_{i,\min},\; b_{i,\max}\big)$$
  *(applying §13.1.2's Plateau-Escape Rule rightward for $\Delta t > 0$ and leftward for $\Delta t < 0$ if $D(\tau'_{i,\text{raw}}) == b_i$).*
- **Bidirectional Sync Post-Update**:
  $$D'_i = b'_i - b_{i-1}, \quad D'_{i+1} = b_{i+1} - b'_i, \qquad \tau'_i = T(b'_i), \quad T'_i = \tau'_i - \tau_{i-1}, \quad T'_{i+1} = \tau_{i+1} - \tau'_i$$

#### 13.2.2 Case B — Last Lap ($i = N$, $N \ge 2$)

Because the activity's end anchor $b_N = D_{\text{raw,total}}$ is immutable, editing Lap $N$ moves **ONLY its start boundary $b_{N-1}$** (shared between $E_{N-1}$ and $E_N$). Lap $E_N$ expands/contracts leftward, Lap $E_{N-1}$ absorbs the exact opposite delta ($\Delta D_{N-1} = -\Delta D_N$, $\Delta T_{N-1} = -\Delta T_N$), and Laps $E_1 \dots E_{N-2}$ remain **strictly untouched**.

- **Legal Boundary Corridor**:
  $$b_{N-1,\min} = b_{N-2} + 50.0\text{ m}, \qquad b_{N-1,\max} = b_N - 50.0\text{ m}$$
- **Legal Individual Distance & Duration Bounds**:
  $$D_{N,\min} = 50.0\text{ m}, \qquad D_{N,\max} = (b_N - b_{N-2}) - 50.0\text{ m} = D_{N-1} + D_N - 50.0\text{ m}$$
  $$T_{N,\min} = \max\big(1.0\text{ s},\; \tau_N - T(b_{N-1,\max})\big), \qquad T_{N,\max} = \tau_N - T(b_{N-1,\min})$$
- **Distance Target Edit** ($D_{\text{target,m}} = 1000.0 \cdot D_{\text{target,km}}$, or stepper $D_N + \Delta D$):
  $$b'_{N-1} = \text{clamp}\big(b_N - D_{\text{target,m}},\; b_{N-1,\min},\; b_{N-1,\max}\big)$$
- **Duration Target Edit** ($T_{\text{target}}$ in seconds, or stepper $T_N + \Delta t$):
  $$\tau'_{N-1,\text{raw}} = \tau_N - T_{\text{target}} \quad (\text{or } \tau_{N-1} - \Delta t)$$
  $$b'_{N-1} = \text{clamp}\big(D(\tau'_{N-1,\text{raw}}),\; b_{N-1,\min},\; b_{N-1,\max}\big)$$
  *(applying §13.1.2's Plateau-Escape Rule **leftward** for $\Delta t > 0$ [growing Lap $N$] and **rightward** for $\Delta t < 0$ [shrinking Lap $N$] if $D(\tau'_{N-1,\text{raw}}) == b_{N-1}$).*
- **Bidirectional Sync Post-Update**:
  $$D'_N = b_N - b'_{N-1}, \quad D'_{N-1} = b'_{N-1} - b_{N-2}, \qquad \tau'_{N-1} = T(b'_{N-1}), \quad T'_N = \tau_N - \tau'_{N-1}, \quad T'_{N-1} = \tau'_{N-1} - \tau_{N-2}$$

#### 13.2.3 Input Validation, Stepper Precision & Atomic Draft Isolation

1. **Duration Format**: Accept `MM:SS` (`04:55`), `H:MM:SS` (`1:02:15`), or non-negative integer seconds (`295`); display `MM:SS` for `< 3600 s` and `H:MM:SS` for `>= 3600 s`. Malformed inputs revert cleanly to the current draft value on submit/blur.
2. **Distance Format**: Accept decimal km with `.` or `,` separator (`1.02` or `1,02`), formatted to `2` decimal places (`0.01 km`) in the input while storing exact floating-point meters in `EditableLap`.
3. **Steppers**: Default discrete increments of `±5 s` (duration) and `±0.05 km` (`50 m`, distance) — or fine `±1 s` / `±0.01 km` alongside `±5 s` / `±0.05 km`; automatically disable `-` when at `minAllowed` and `+` when at `maxAllowed`.
4. **Atomic Draft State (`Apply` / `Cancel`)**: All modal edits (pin drags, numeric inputs, splits, merges, phase re-tags, phase chips, per-lap overrides) mutate **only** the local modal draft. **Cancel** discards all draft changes with zero dashboard recalculations; **Apply** commits the entire draft atomically in **one single recalculation pass**, enforcing §10.8.1's non-empty active selection invariant (`>= 1` included active lap).

---

### 13.3 Pin-Drag Tooltip & Live Timeline Hover Telemetry Specification

#### 13.3.1 Pin-Drag Tooltip (Adjacent Individual Lap Lengths)

While dragging interior boundary pin $b_k$ ($1 \le k < N$) on the 2-lane timeline, the floating drag tooltip MUST prioritize **both adjacent laps' individual lengths** (Duration AND Distance in km):

- **Primary Line (Mandatory)**:
  $$\texttt{L\{k\}: \{MM:SS\} • \{D\_k\} km  |  L\{k+1\}: \{MM:SS\} • \{D\_\{k+1\}\} km}$$
  *(Example: `L2: 04:55 • 1.02 km | L3: 05:05 • 0.98 km`)*
- **Secondary Context Line**: Compact cumulative pin position `@ {b_k_km} km ({tau_k_fmt})` so macro run position stays visible without cluttering the primary individual-lap comparison.
- **Guardrail Visual Cue**: When $b'_k$ reaches $b_{k,\min}$ or $b_{k,\max}$ (`50.0 m` floor on either adjacent lap), highlight the clamped lap's segment in Amber (`#F59E0B`) to communicate the physical guardrail immediately.

#### 13.3.2 Live Timeline Hover / Scrub Telemetry Strip

Hovering over the 2-lane timeline (desktop) or scrubbing horizontally (mobile), or actively dragging pin $b_k$, displays a compact non-overflowing live telemetry readout at $d_{\text{cursor}} \in [0.0,\; D_{\text{raw,total}}]$:

- **Lap & Phase**: `L{k} ({PhaseLabel})` (+ muted `Excluded` tag if excluded in draft)
- **Distance**: `{d_raw_km} km` (`2` decimals)
- **Elapsed Time**: `{MM:SS}` (or `H:MM:SS`)
- **Altitude**: `{z_m} m` (`1` decimal; `—` if unavailable)
- **Pace & GAP**: `Pace {mm:ss}/km` • `GAP {mm:ss}/km` (5 s smoothed local speed per §11.4.2; `Stop` / `—` when $v < 1.80\text{ m/s}$)
- **Heart Rate**: `{hr} bpm` (omitted or `—` when activity has no HR telemetry)

---

### 13.4 Full-Run Synchronized Map Beacon Resolution & Strict Sprint 1–9 Invariance

#### 13.4.1 Draft-Reactive Full-Run Read-Only Map Styling

The modal's read-only GPS map renders the entire raw route $[0.0,\; D_{\text{raw,total}}]$ using §11.1.1's cleaned WGS-84 coordinates (`isGpsValid`, `isGpsTrackBreak`) and §11.1.4's RDP simplification ($\varepsilon = 3.0\text{ m}$ when total valid vertices $> 2{,}500$; un-simplified when $\le 2{,}500$):

1. **Included Draft Laps**: `3.5–4.0 px` solid polyline over a `6.0–6.5 px` dark casing (`#0B0F19`, `~85%` opacity), colored by each lap's **draft phase** using the canonical §10.1.1 / §11.3.1 palette (`Active` `#10B981`, `Warm-Up` `#F59E0B`, `Rest` `#6366F1`, `Cool-Down` `#8B5CF6`, `Unstructured` `#0EA5E9`).
2. **Excluded Draft Laps**: Muted slate (`#64748B`, `~38%` opacity, `2.0–2.5 px`, dashed `[6, 4]`), reacting instantaneously to draft phase-chip or per-lap inclusion toggles.
3. **Lap Boundary Markers**: Start (`A`), Finish (`B`), and compact interior boundary markers at each $b_k$ (`1 <= k < N`), updating live as pins are dragged or numeric lap lengths are adjusted.
4. **Focused Lap Spotlight**: When a lap is selected for numeric editing, optionally emphasize its polyline (`+1.0 px` core stroke) so the runner immediately sees which segment on the route is growing or shrinking.

#### 13.4.2 60 FPS Beacon Resolution (`O(log M)` + `±15.0 s / ±75.0 m` Fallback) & Indoor Degradation

Given timeline cursor distance $d_{\text{cursor}} \in [0.0,\; D_{\text{raw,total}}]$ (mouse hover OR dragged pin position $b'_k$):

1. **Binary Search (`O(log M)`)**: Search `fullCleaned` on `rawDistanceM` for bounding samples $(r_j, r_{j+1})$ and nearest sample $j^* = \arg\min_{q \in \{j, j+1\}} |d_q - d_{\text{cursor}}|$.
2. **Sub-Second Linear Interpolation**: If both $r_j$ and $r_{j+1}$ satisfy `isGpsValid == true`, `!r_{j+1}.isGpsTrackBreak`, $(t_{j+1} - t_j) \le 4.0\text{ s}$, and $d_{j+1} > d_j$, interpolate $(\phi_{\text{beacon}}, \lambda_{\text{beacon}})$ with $\alpha = \text{clamp}((d_{\text{cursor}} - d_j)/(d_{j+1} - d_j),\; 0.0,\; 1.0)$.
3. **Nearest-Valid GPS Fallback (`±15.0 s / ±75.0 m`)**: Else if $r_{j^*}.\text{isGpsValid}$, use $(\phi_{j^*}, \lambda_{j^*})$; else scan outward in `fullCleaned` for the nearest `isGpsValid == true` sample satisfying $|t_q - t_{j^*}| \le 15.0\text{ s}$ **or** $|d_q - d_{\text{cursor}}| \le 75.0\text{ m}$. If none exists (e.g., long tunnel), hide the map beacon cleanly while continuing to update the timeline crosshair and hover telemetry strip.
4. **60 FPS Decoupling Contract**: Propagate `hoveredDistanceM` via a lightweight `ValueNotifier<double?>` so only the beacon marker layer and compact telemetry strip repaint on pointer move—never re-simplifying polylines or rebuilding the full modal tree.
5. **Graceful Indoor / No-GPS Fallback**: Reuse §11.1.2's exact `hasValidGpsTrack` predicate ($N_{\text{gps,valid}} \ge 10 \land d_{\text{bbox}} \ge 25.0\text{ m} \land L_{\text{gps}} \ge 50.0\text{ m}$). When `false`, render the clean bilingual `"Indoor / No GPS Track"` fallback pane (zero Null-Island tiles) while preserving 100% of timeline, pin-drag, and numeric editing functionality.

#### 13.4.3 Strict Sprint 1–9 Biomechanical Invariance & Pre-Demo Validation (`DREV-10`)

Sprint 10 MUST NOT modify any biomechanical, physiological, signal-cleaning, threshold, or scoring equation from Sections 1–12. Before `APPROVED_FOR_DEMO`, `DREV-10` will audit:

1. **Bit-for-Bit Default Invariance on All 3 Real Fixtures**:
   - `24915433799.zip` (`29/29`): `84 / 100` (`81/85/84/86`), `28.90 km`, `Pa:Hr 4.20%`, `BFDI 0.9 / 100`.
   - `25271317917.zip` (`Active`-Only `L2, L4, L6, L8`): `71 / 100`, `6.38 km`, `Avg Pace / GAP 4:26 /km`, `Avg HR 160.7 bpm`, `Work-Bout Pa:Hr 0.80%`.
   - `25136401457.zip` (TCX `27/27`, `No Running Dynamics`): `Partial Telemetry (2/4 Pillars)`, `~10.08 km`, `Spring = N/A`, `Symmetry = N/A`.
2. **Local Boundary Shift & Conservation Invariants**:
   - Editing Lap $i$ ($1 \le i < N$) via Distance or Duration mutates **only** $b_i$; $\sum_{k=1}^N D_k \equiv D_{\text{raw,total}}$ (`±0.01 m`), lap count $N$ is unchanged, $E_k$ ($k \notin \{i, i+1\}$) are bit-for-bit invariant, and $D'_i, D'_{i+1} \ge 50.0\text{ m}$.
   - Editing Last Lap $N$ ($N \ge 2$) mutates **only** $b_{N-1}$; $E_1 \dots E_{N-2}$ are invariant, and $D'_{N-1}, D'_N \ge 50.0\text{ m}$.
   - Stopped-plateau counter-test verifies `interpolateDistanceAtElapsedSec` returns constant $d_{\text{stop}}$ without NaN and duration steppers escape plateaus cleanly.
   - **Cancel** leaves dashboard state 100% unchanged; **Apply** updates all charts/KPIs/table in one atomic recalculation.
3. **Visual & Responsive Audit (`1440 px` Desktop & `375 px` Mobile)**:
   - Compact Dashboard Summary Bar displays source badge, included/total laps, distance/percentage, duration, compact phase strip, quick `Active Only`/`All Laps` actions, and primary CTA button.
   - Modal displays synchronized phase-colored full-run map + live beacon, adjacent-lap pin-drag tooltip (`L{k}: MM:SS • X.XX km | L{k+1}: MM:SS • X.XX km`), numeric Duration/Distance inputs with bidirectional sync, and clean indoor fallback on GPS-less fixtures.

#### 13.4.4 Canonical Bilingual (`en` / `it`) Sprint 10 Modal & Precision Editor Glossary

| Localization Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `lap_summary_edit_cta` | `Edit Laps & Map` | `Modifica Lap e Mappa` |
| `lap_modal_title` | `Lap, Phase & Map Editor` | `Editor Lap, Fasi e Mappa` |
| `lap_modal_apply_btn` | `Apply Changes` | `Applica Modifiche` |
| `lap_modal_cancel_btn` | `Cancel` | `Annulla` |
| `lap_edit_duration_label` | `Duration` | `Durata` |
| `lap_edit_distance_label` | `Distance (km)` | `Distanza (km)` |
| `lap_edit_single_lap_hint` | `Split this lap first to adjust individual length` | `Dividi prima questo lap per modificarne la lunghezza` |
| `lap_edit_local_shift_hint` | `Adjusts boundary with next lap (last lap adjusts start boundary)` | `Sposta il confine col lap successivo (l'ultimo lap sposta l'inizio)` |
| `lap_edit_min_distance_guard` | `Minimum lap length is 50 m (0.05 km)` | `La lunghezza minima di un lap è 50 m (0,05 km)` |
| `lap_map_hover_hint` | `Hover timeline or drag a pin to inspect GPS position` | `Passa sulla timeline o trascina un pin per vedere la posizione GPS` |
| `lap_modal_unsaved_badge` | `Unsaved Draft` | `Bozza Non Salvata` |

---

## 14. Sprint 11 (v1.10) — Elevation-First Lap Editor Timeline, Unified Ctrl/Cmd-Wheel Chart Zoom (Tier 2 & Tier 3 + Lap Editor), Sticky Tier 4 Header & Separated Pace/GAP Lap Inspector Overlays

Real-world multi-session usage of RunAnalyzer across hilly long runs, dense 25–40+ lap workouts, and structured track sessions highlighted four high-impact ergonomic and analytical refinements: (1) terrain elevation is the most intuitive landmark for locating lap boundaries in `LapEditorTrack`, (2) long Tier 4 split tables lose column context during vertical scroll, (3) dense time-series, bar, and scatter charts benefit from unified, scroll-safe zoom and pan, and (4) runners inspecting individual laps need independent `Pace` and `GAP` toggles without sacrificing physical scale fidelity when both are viewed together.

Section 14 establishes the authoritative scientific, visual, and interaction contracts for Sprint 11 while enforcing **zero changes** to Sprint 1–10 biomechanical and physiological equations.

---

### 14.1 Elevation-First Lap Editor Timeline (`LapEditorTrack`)

#### 14.1.1 Default Telemetry Layer Hierarchy & Independent Toggles

In the lower telemetry lane of `LapEditorTrack` (inside the Lap, Phase & Map Editor Modal), **Terrain Elevation (Altitude)** replaces Pace + HR as the default visual landmark because topographic features (climbs, crests, bridges, descents) remain spatially fixed regardless of pacing fluctuations or cardiac lag.

Provide **3 independent toggle controls** (`Elevation`, `Pace`, `HR`) allowing any combination of `0`, `1`, `2`, or `3` active traces:

| Layer Key | Display Label (`EN` / `IT`) | Default State (Outdoor w/ Elevation) | Visual Styling & Smoothing | Y-Axis Orientation & Global Framing |
| :--- | :--- | :---: | :--- | :--- |
| `elevation` | `Elevation` / `Altimetria` | **ON** | Filled area polygon (`#64748B`, `~26%` opacity) + `1.5 px` `#94A3B8` ridge stroke (`fullCleaned` `altitudeM`) | Standard (higher = higher altitude); **Global full-run range** with **`12.0 m` minimum span floor** (§14.1.2) |
| `pace` | `Pace` / `Passo` | **OFF** | Solid `1.6 px` `#0EA5E9` (Cyan); 5 s smoothed active speed ($v \ge 1.80\text{ m/s}$, §11.4.2); break across stops | **INVERTED** (faster pace = smaller `sec/km` at **TOP**, slower at **BOTTOM**); global active `[min, max]`, min span $\ge 30\text{ s/km}$ |
| `hr` | `HR` / `FC` | **OFF** | Solid `1.5 px` `#EF4444` (Crimson Red); 3 s smoothed `heartRateBpm` | Standard (higher `bpm` = higher); global `[min, max]`, min span $\ge 10\text{ bpm}$ |

#### 14.1.2 Global Elevation Framing with `12.0 m` Minimum Span Floor

Let $z_{\min}, z_{\max}$ be the minimum and maximum finite `altitudeM` across `fullCleaned`, $\Delta z_{\text{raw}} = z_{\max} - z_{\min}$, and $z_{\text{mid}} = \frac{1}{2}(z_{\min} + z_{\max})$. Enforce the exact §11.4.1 minimum vertical span floor:

$$\Delta z_{\text{plot}} = \max\!\big(12.0\text{ m},\; 1.30 \cdot \Delta z_{\text{raw}}\big), \qquad z_{\text{axis,min}} = z_{\text{mid}} - \frac{\Delta z_{\text{plot}}}{2}, \qquad z_{\text{axis,max}} = z_{\text{mid}} + \frac{\Delta z_{\text{plot}}}{2}$$

- **Flat-Course Protection**: On flat track workouts (`25271317917.zip`, $\Delta z_{\text{raw}} \approx 1\text{–}2\text{ m}$), the `12.0 m` floor keeps barometric flutter visually flat instead of amplifying noise into phantom hills.
- **Zoom-Invariant Y-Axis**: When zooming horizontally (`1.0×`–`10.0×`) in `LapEditorTrack`, retain the global full-run $[z_{\text{axis,min}}, z_{\text{axis,max}}]$ (and global Pace/HR Y-ranges) so panning from a climb onto a flat section preserves true relative relief.

#### 14.1.3 Graceful Indoor / Treadmill / Missing-Sensor Fallback

Define `hasValidElevationStream` = at least `2` finite, non-null `altitudeM` samples exist in `fullCleaned` (similarly `hasValidPaceStream` and `hasValidHrStream`).

- **When `hasValidElevationStream == false`** (e.g., indoor treadmill run or altitude-stripped export):
  1. Keep `showElevation = false` and **disable** the `Elevation` toggle chip with a clear tooltip/indicator (`"No Elevation Data (Indoor / Treadmill)"` / `"Nessun Dato Altimetrico (Indoor / Tapis Roulant)"`).
  2. **Auto-Enable Fallback**: Automatically set `showPace = true` if `hasValidPaceStream == true`; else automatically set `showHr = true` if `hasValidHrStream == true`.
- **Missing Pace or HR**: Independently disable the corresponding chip with an explicit sensor-unavailable tooltip (`"No Pace Data"`, `"No HR Data"`).

#### 14.1.4 Live Timeline Hover / Scrub Telemetry Strip Readout

Hovering or scrubbing along `LapEditorTrack` (or actively dragging an interior boundary pin $b_k$) MUST display a compact, non-overflowing telemetry strip at $d_{\text{cursor}}$ containing:
- **Lap & Phase**: `L{k} ({PhaseLabel})` (+ muted `Excluded` tag if excluded in draft)
- **Distance & Elapsed Time**: `{d_raw_km} km` (`2` decimals) • `{MM:SS}` (or `H:MM:SS`)
- **Elevation & Smoothed Grade**: **`{z_m} m`** (`1` decimal, `—` if unavailable) • **`{+g.g%}`** (Stage 3 smoothed grade, `—` if unavailable)
- **Pace & HR**: `Pace {mm:ss}/km` (`Stop` / `—` when $v < 1.80\text{ m/s}$) • `{hr} bpm` (`—` if HR unavailable)

---

### 14.2 Sticky Header in TIER 4 Table (`SplitsHeatmapTable`)

On long endurance runs (`24915433799.zip`: `29` rows; `25136401457.zip`: `27` rows; marathons: `42+` rows), scrolling vertically through the 18-column biomechanical matrix without a pinned header forces repeated scroll-backs and risks misreading adjacent columns (e.g., `GCT` vs. `FLIGHT`, `VR` vs. `ORI`, `k_leg` vs. `L/R BAL`).

1. **Pinned 18-Column Header**: Keep the entire 18-column header row — both the **frozen left `SPLIT` column** and **horizontally scrollable columns 2–18** — sticky at the top of the viewport / table scroll container during vertical scrolling (with a subtle bottom elevation shadow/border separating header from scrolling rows).
2. **Exact Horizontal Scroll Synchronization**: Horizontally scrolling columns 2–18 MUST synchronize with zero sub-pixel drift between the sticky header and all body rows (including the summary/footer row when visible).
3. **Non-Blocking Pointer-Transparent Scientific Header Tooltips (`US-13`, `US-16`)**:
   - All 18 column header `ⓘ` tooltips (displaying dynamic 3-zone thresholds calibrated to `RunnerProfile` and `SessionRunType`) MUST remain 100% functional while the header is pinned.
   - Tooltip overlays MUST render above the sticky header layer (zero z-index clipping) and MUST remain pointer-transparent (`IgnorePointer`) so hovering across sticky headers never traps vertical or horizontal wheel scrolling.

---

### 14.3 Unified Chart Zoom & Pan Specification (TIER 2, TIER 3 & Lap Editor)

#### 14.3.1 Unified Desktop & Touch Gesture Contract (`US-13` Scroll-Safe)

Apply one identical, predictable interaction model across all zoom-enabled charts (**Tier 2 Chart 1**, **Tier 3 Charts 2, 3, 4, 5**, and **`LapEditorTrack`**):

1. **Zoom Range**: Continuous scale factor $z \in [1.0,\; 10.0]$ (`1.0×` = full unzoomed view, `10.0×` = 10% visible span).
2. **Compact Zoom Control Strip**: Placed unobtrusively in each chart's header/toolbar:
   - **`-`** button (zoom out step, e.g., $z' = \max(1.0,\; z / 1.35)$; disabled at `1.0×`);
   - Live zoom badge (**`1.0×`**, **`2.4×`**, etc., monospace);
   - **`+`** button (zoom in step, e.g., $z' = \min(10.0,\; z \cdot 1.35)$; disabled at `10.0×`);
   - **`Reset`** button (restores `1.0×` and zero pan offset; muted/disabled when already at `1.0×`);
   - Subtle modifier cue in tooltip or compact label: `"Ctrl/⌘ + Scroll to zoom"` / `"Ctrl/⌘ + Rotella per zoom"`.
3. **Scroll-Safe Mouse-Wheel Zoom (`Ctrl` / `Cmd` Modifier Mandatory)**:
   - Mouse-wheel zooming triggers **if and only if** `Control` (`Ctrl`) or `Meta` (`Cmd ⌘`) is held during the pointer scroll event.
   - **Strict Page-Scroll Preservation (`US-13`)**: Unmodified vertical mouse-wheel scrolling (`!isControlPressed && !isMetaPressed`) MUST NEVER be consumed or trapped by any chart or by `LapEditorTrack`; it always bubbles naturally to the dashboard or modal vertical scroll container.
   - **Cursor-Anchored Focal Zoom**: When `Ctrl`/`Cmd` + wheel fires at normalized plot coordinate $u_{\text{cursor}} \in [0.0, 1.0]$, adjust viewport origin $u_0$ so the data coordinate under the cursor stays stationary:
     $$u'_0 = \text{clamp}\!\left(u_0 + u_{\text{cursor}} \cdot \left(\frac{1}{z} - \frac{1}{z'}\right),\; 0.0,\; 1.0 - \frac{1}{z'}\right)$$
4. **Touch / Trackpad Pinch-to-Zoom**: Two-finger pinch gestures scale smoothly within $[1.0, 10.0]$ anchored around the pinch focal point.
5. **Clamped Drag-to-Pan when Zoomed (`z > 1.0×`)**:
   - When $z > 1.0$, dragging pans the visible viewport strictly clamped within $[0.0,\; 1.0 - 1/z]$ (zero empty-space overscroll) without breaking hover/scrub crosshair readouts.
   - When $z == 1.0$, drag gestures never hijack vertical page/modal scrolling.
   - On `LapEditorTrack`, dragging an interior boundary pin $b_k$ always takes precedence over background timeline pan; dragging the background lane when $z > 1.0$ pans the timeline cleanly.

#### 14.3.2 Chart-by-Chart Scope & Scientific Invariants

| Chart / Component | Zoom Mode | Visible Viewport & Projection Invariants | Y-Axis Framing Rule |
| :--- | :---: | :--- | :--- |
| **TIER 2 — Chart 1** (`SynchronizedExplorerChart`) | **1D X-Axis** (`1.0×`–`10.0×`) + H-Pan | Continuous Distance (`km`) or Elapsed Time (`mm:ss`) X-axis zoom. Crosshair hover, live multi-stream readout, excluded-lap discontinuity gaps (§10.5.3), and elevation backdrop remain 100% synchronized and clipped to plot bounds. | **Global Y-Axis Framing (Mandatory)** — preserves honest magnitude comparison between fresh early-run and fatigued late-run segments without exaggerating flat-section noise. |
| **TIER 3 — Chart 2** (`StiffnessScatterChart`) | **2D X+Y** (`1.0×`–`10.0×`) + 2D Pan | Simultaneous uniform 2D zoom ($z_x = z_y = z$) anchored to cursor/center so the speed/GCT-vs-$k_{\text{leg}}$ correlation slope is never distorted. $T_1$ & $T_3$ centroids, the $T_1 \rightarrow T_3$ drift vector, and scatter points project accurately and clip strictly inside the plot box. | **Dynamic Visible X & Y Tick Labels** updating to $[x_{\text{vis,min}}, x_{\text{vis,max}}]$ and $[y_{\text{vis,min}}, y_{\text{vis,max}}]$, strictly clamped to global data bounds. |
| **TIER 3 — Chart 3** (`GaitDutyRibbonChart`) | **1D X-Axis** (`1.0×`–`10.0×`) + H-Pan | Discrete split/lap index X-axis zoom for clean bar-by-bar inspection on dense 25–40+ lap runs. Preserves adaptive lap labels (`L1`, `L2`, …), discontinuity seams (`⋮`), ORI markers, and hover tooltips. | **Global Y-Axis Framing (Mandatory)** — bar heights remain directly comparable across the run. |
| **TIER 3 — Chart 4** (`GctAsymmetryChart`) | **1D X-Axis** (`1.0×`–`10.0×`) + H-Pan | Discrete split/lap index X-axis zoom preserving adaptive lap labels, discontinuity seams, the dashed `50.0%` bilateral symmetry reference line, and hover tooltips. | **Global Y-Axis Framing (Mandatory)** — keeps `±1% / ±2%` asymmetry zone bands visually consistent. |
| **TIER 3 — Chart 5** (`AerobicDecouplingChart`) | **1D X-Axis** (`1.0×`–`10.0×`) + H-Pan | Continuous post-warmup active time X-axis ($\tau' \ge G_{\text{eff}}$) zoom. The **H1/H2 midpoint vertical boundary**, **H1 & H2 horizontal mean dashed lines**, and **OLS linear regression line** MUST remain mathematically exact (session-level, **never recomputed on the zoomed subset**) and cleanly clipped to the visible X-window. | **Global Y-Axis Framing (Mandatory)** — preserves true visual slope of $\text{EF}_{\text{GAP}}$ cardiac drift. |
| **Lap Editor — `LapEditorTrack`** | **1D X-Axis** (`1.0×`–`10.0×`) + H-Pan | Continuous full-run raw distance $[0.0, D_{\text{raw,total}}]$ zoom using the exact unified `Ctrl`/`Cmd` + wheel, pinch, `-`/`+`/`Reset`, and background drag-to-pan contract. Enables meter-level pin dragging ($b_k$) and synchronized GPS map beacon scrubbing on long runs. | **Global Full-Run Y-Axis Framing (Mandatory)** (`12.0 m` floor for Elevation; global bounds for Pace/HR). |
| **TIER 3 — Chart 6** (`PaceBucketProfileChart`) | **Excluded** | Small discrete set of categorical `0:15/km` pace buckets — zooming adds visual clutter with zero diagnostic value. | Standard global framing. |
| **TIER 3 — Chart 7A** (`FatigueDriftRadarChart`) | **Excluded** | 6-axis normalized (`0–100`) polar radar — zooming distorts radial geometry and invalidates $T_1$ vs. $T_3$ polygon area comparison. | Fixed `0–100` polar scale. |

---

### 14.4 Separated `Pace` & `GAP` Toggles in Lap Detail Modal (`LapElevationOverlayChart`)

#### 14.4.1 Replacement of Composite `paceGap` with Two Independent Chips

Replace the single composite `paceGap` (`Pace & GAP`) overlay from §11.4.2 with two independent, toggleable overlay chips:

| Overlay Key | Display Label (`EN` / `IT`) | Stream & Smoothing | Unit | Y-Axis Orientation & Min Span | Stroke Styling | Sensor-Availability Fallback |
| :--- | :--- | :--- | :---: | :--- | :--- | :--- |
| `pace` | `Pace` / `Passo` | 5 s smoothed `paceSecPerKm` on active samples ($v \ge 1.80\text{ m/s}$, clamped $[150, 600]\text{ s/km}$) | `min/km` | **INVERTED** (faster = smaller `sec/km` at **TOP**); min span $\ge 30\text{ s/km}$ | Solid `2.0 px` `#0EA5E9` (Cyan); break across paused stops | Disabled if lap has `0` active speed samples |
| `gap` | `GAP` / `GAP` | 5 s smoothed `gapPaceSecPerKm` (Minetti 2002) on active samples ($v \ge 1.80\text{ m/s}$, clamped $[150, 600]\text{ s/km}$) | `min/km` | **INVERTED** (faster = smaller `sec/km` at **TOP**); min span $\ge 30\text{ s/km}$ | Dashed `[5, 3]` `2.0 px` `#38BDF8` (Sky) *(or solid `#22D3EE` when sole active overlay)*; break across paused stops | Disabled with tooltip `"Requires Elevation Data"` if lap has `0` valid altitude/GAP samples |

*(All other 7 overlay chips from §11.4.2 — `Grade`, `Heart Rate`, `Power`, `Cadence`, `GCT`, `L/R Balance`, `Leg Stiffness (k_leg)` — remain unchanged, bringing the total selectable chip set to `9`.)*

#### 14.4.2 Max-2 FIFO Concurrency & Mandatory Unified-Axis Rule for `Pace + GAP`

Retain §11.4.3's **Hard Cap = `2` Simultaneous Overlays** (FIFO replacement on 3rd chip tap) atop the always-present Left-Axis Elevation backdrop, with the following strict physical-scale rule:

1. **Both `Pace` AND `GAP` Active Simultaneously (`{pace, gap}`)**:
   - Because both streams share identical physical units (`min/km`, inverted), they **MUST share a single unified inverted Right Y-Axis** whose bounds span the union of both active streams:
     $$p_{\min} = \min\!\Big(\min_j p_{\text{pace},j},\; \min_j p_{\text{gap},j}\Big), \qquad p_{\max} = \max\!\Big(\max_j p_{\text{pace},j},\; \max_j p_{\text{gap},j}\Big)$$
     enforcing a minimum span $\ge 30\text{ s/km}$ with clean vertical padding.
   - *Physical Fidelity Guarantee*: On climbs, GAP (faster equivalent flat pace) MUST plot strictly **above** actual Pace; on descents, GAP plots **below** actual Pace; on flat tracks (`25271317917.zip`), both curves track together cleanly. Auto-scaling `Pace` and `GAP` on separate ranges is **strictly forbidden** because it destroys the visual pace-vs-effort gap.
   - Render `Pace` as solid `2.0 px` `#0EA5E9` and `GAP` as dashed `[5, 3]` `2.0 px` `#38BDF8` against the single Right Y-Axis (`min/km`).
2. **One of `{Pace, GAP}` Paired with Any Other Metric (e.g., `GAP + HR`, `Pace + Power`, `GAP + Grade`)**:
   - Apply standard §11.4.3 dual-overlay framing: Overlay #1 (Primary) owns the **Right Y-Axis** (solid `2.0 px` with colored top/bottom tick labels), and Overlay #2 (Secondary) plots on its **independent auto-scaled vertical range** (dashed `[5, 3]` `1.8 px`, with its exact `[min–max unit]` bounds shown in its active legend pill).
3. **Default Active State on Modal Open**:
   - **Outdoor / Elevation-Available Lap**: Default to **`[pace, gap]`** (both `Pace` and `GAP` active on their unified inverted Right Y-Axis), preserving 100% backward-compatible visual richness from Sprints 8–10 while allowing immediate 1-click deactivation of either stream or 1-click FIFO pairing with `HR`, `Power`, `Grade`, or `k_leg`.
   - **Indoor / No-Elevation Lap**: Default to **`[pace]`** only, with `GAP` and `Grade` chips cleanly disabled.

---

### 14.5 Strict Mathematical Invariance, Pre-Demo Validation Criteria (`DREV-11`) & Bilingual Glossary

#### 14.5.1 Strict Sprint 1–10 Mathematical & Scoring Invariance

Sprint 11 introduces **zero modifications** to any biomechanical, physiological, signal-cleaning, threshold, or scoring formula from Sections 1–13. Before signing off `APPROVED_FOR_DEMO`, `DREV-11` will verify:

1. **Bit-for-Bit Fixture Invariance**:
   - `test/fixtures/24915433799.zip` (`29/29`): **`84 / 100`** (`81/85/84/86`), `28.90 km`, `Avg Pace 5:13 /km`, `GAP 5:09 /km`, `Pa:Hr 4.20%`, `BFDI 0.9 / 100`.
   - `test/fixtures/25271317917.zip` (`Active`-Only `L2, L4, L6, L8`): **`71 / 100`**, `6.38 km`, `Avg Pace / GAP 4:26 /km`, `Avg HR 160.7 bpm`, `Work-Bout Pa:Hr 0.80%`.
   - `test/fixtures/25136401457.zip` (TCX `27/27`, `No Running Dynamics`): **`83 / 100`** (`Partial Telemetry 2/4 Pillars`, `~10.08 km`, `Spring = N/A`, `Symmetry = N/A`).
2. **Elevation-First `LapEditorTrack` Audit**:
   - Outdoor fixtures (`24915433799.zip` hilly relief, `25271317917.zip` flat track w/ `12.0 m` floor): Elevation ON by default, Pace OFF, HR OFF; independent toggling works cleanly; hover strip shows Elevation (`m`), Grade (`%`), Pace, HR.
   - Synthetic indoor/treadmill fixture (zero valid altitude): Elevation chip disabled with tooltip; Pace auto-enabled as fallback.
3. **Sticky Tier 4 Header Audit**:
   - On `24915433799.zip` (`29` rows), vertical scroll pins frozen `SPLIT` + columns 2–18 with exact horizontal scroll sync and non-blocking pointer-transparent header tooltips (`US-13`, `US-16`).
4. **Unified Chart Zoom & Pan Audit**:
   - Compact `-` / `1.0×` / `+` / `Reset` controls present on Tier 2 Chart 1, Tier 3 Charts 2, 3, 4, 5, and `LapEditorTrack`; absent on Chart 6 and Chart 7A.
   - Unmodified mouse-wheel scroll passes cleanly to page/modal scroll; `Ctrl`/`Cmd` + wheel zooms smoothly within `[1.0×, 10.0×]`.
   - Chart 2 2D zoom preserves uniform correlation aspect, updates dynamic X/Y ticks, and clips $T_1 \rightarrow T_3$ centroids/vector cleanly.
   - Chart 5 1D zoom preserves exact session-level H1/H2 boundary, mean lines, and OLS trendline without recomputation.
5. **Separated `Pace` & `GAP` Lap Inspector Audit**:
   - Default open shows `[pace, gap]` on a **single unified inverted `min/km` Right Y-Axis** (verified on a hilly lap of `24915433799.zip` where GAP plots strictly above Pace on climbs).
   - Independent pairing (`GAP + HR`, `Pace + Power`) renders cleanly on dual axes; FIFO 3rd-chip replacement works seamlessly; indoor fixture disables `GAP` and defaults to `[pace]`.

#### 14.5.2 Canonical Bilingual (`en` / `it`) Sprint 11 Glossary

| Localization Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `lap_track_toggle_elevation` | `Elevation` | `Altimetria` |
| `lap_track_toggle_pace` | `Pace` | `Passo` |
| `lap_track_toggle_hr` | `HR` | `FC` |
| `lap_track_no_elevation_tooltip` | `No Elevation Data (Indoor / Treadmill)` | `Nessun Dato Altimetrico (Indoor / Tapis Roulant)` |
| `chart_zoom_in_tooltip` | `Zoom In` | `Ingrandisci` |
| `chart_zoom_out_tooltip` | `Zoom Out` | `Riduci` |
| `chart_zoom_reset_tooltip` | `Reset Zoom (1.0×)` | `Ripristina Zoom (1.0×)` |
| `chart_zoom_ctrl_wheel_hint` | `Ctrl/⌘ + Scroll to zoom • Drag to pan` | `Ctrl/⌘ + Rotella per zoom • Trascina per spostare` |
| `lap_inspector_overlay_pace` | `Pace` | `Passo` |
| `lap_inspector_overlay_gap` | `GAP` | `GAP` |
| `lap_inspector_overlay_gap_no_elev` | `Requires Elevation Data` | `Richiede Dati Altimetrici` |
| `lap_inspector_unified_pace_axis_hint` | `Shared Pace/GAP Axis (min/km)` | `Asse Condiviso Passo/GAP (min/km)` |


---

## 15. Sprint 12 (v1.11) — Tier 2 Chart 1 Free Individual Track Selection, Max-2 FIFO & Smart Dual-Axis Semantics

In Sprints 1–11, **Tier 2 Chart 1 (`SynchronizedExplorerChart`)** restricted runners to 7 mutually exclusive preconfigured track pairs (`ExplorerTrackType`). While those presets introduced guided biomechanical pairings, they prevented high-value cross-domain diagnostics widely used in endurance coaching (such as `GAP vs. Heart Rate` for direct visual aerobic decoupling, `Pace/GAP vs. Cadence`, `Heart Rate vs. Leg Spring Stiffness`, `Cadence vs. Vertical Oscillation`, and `Grade vs. GCT / L/R Balance`).

Following the proven UX pattern established in the Lap Inspector (`LapElevationOverlayChart`, §11.4 & §14.4), **Sprint 12 replaces the 7 fixed preset buttons with 14 pure individual toggleable track chips governed by a strict Max-2 FIFO concurrency cap** over the passive Elevation backdrop — with **strictly NO preset bar or preset shortcuts** to keep the interface clean and uncluttered. Section 15 defines the exact track catalog, default/fallback states, dual-axis & unified-axis guardrails, scrub readout, bilingual Reading Guide, and invariance criteria.

---

### 15.1 Canonical 14-Track Catalog & Sensor-Availability Guards

Expose all **14 individual tracks** as compact, color-coded toggle chips ordered logically in three implicit domain groups (**Speed & Terrain → Cardio & Power → Biomechanics & Spring-Mass**) without adding visual clutter or preset rows.

| # | Canonical ID (`ExplorerMetric`) | Display Label (`EN` / `IT`) | Unit | Inverted Y-Axis | Primary Stream Source (`SamplePoint`) & Smoothing | Min Axis Span Guard | Sensor-Availability Guard Condition |
| :-: | :--- | :--- | :---: | :---: | :--- | :---: | :--- |
| 1 | `pace` | `Pace` / `Passo` | `min/km` | **YES** (faster ↑) | `smoothedPaceSecPerKm` (15 s active; fallback `paceSecPerKm`), active $v \ge 1.80\text{ m/s}$, clamped $[150, 600]\text{ s/km}$ | $\ge 30\text{ s/km}$ | Disabled if `< 2` valid active pace samples |
| 2 | `gap` | `GAP` / `GAP` | `min/km` | **YES** (faster ↑) | 15 s block-clamped rolling mean of `gapPaceSecPerKm` (Minetti 2002), active $v \ge 1.80\text{ m/s}$, clamped $[150, 600]\text{ s/km}$ | $\ge 30\text{ s/km}$ | Disabled (`Requires Elevation Data`) if `hasValidElevationStream == false` OR `< 2` valid GAP samples |
| 3 | `grade` | `Grade` / `Pendenza` | `%` | No | `gradePercent` (Stage 3 terrain-smoothed slope, §2.2), clamped $[-25.0, +25.0]\%$ | $\ge 2.0\%$ | Disabled (`Requires Elevation Data`) if `hasValidElevationStream == false` |
| 4 | `heartRate` | `Heart Rate` / `Freq. Cardiaca` | `bpm` | No | `smoothedHeartRateBpm` (15 s; fallback `heartRateBpm`) | $\ge 10\text{ bpm}$ | Disabled if `< 2` valid HR samples |
| 5 | `efGap` | `EF (GAP)` / `EF (GAP)` | `m/min/bpm` | No | `smoothedEfGap` (30 s; fallback `efficiencyFactorGap`), active steady samples | $\ge 0.15$ | Disabled if `< 2` valid `EF_GAP` samples (requires Speed + HR) |
| 6 | `power` | `Power` / `Potenza` | `W` | No | `smoothedPowerWatts` (15 s; fallback `powerWatts`) | $\ge 20\text{ W}$ | Disabled if `< 2` valid Power samples |
| 7 | `reGap` | `RE (GAP)` / `RE (GAP)` | `kg/N` | No | 15 s block-clamped rolling mean of `gradeAdjustedRunningEffectiveness` | $\ge 0.05$ | Disabled if `< 2` valid `RE_GAP` samples (requires Power + Speed) |
| 8 | `cadence` | `Cadence` / `Cadenza` | `spm` | No | `smoothedCadenceSpm` (15 s; fallback `cadenceSpm`) | $\ge 6\text{ spm}$ | Disabled if `< 2` valid Cadence samples |
| 9 | `stepLength` | `Step Length` / `Falcata` | `m` | No | 15 s block-clamped rolling mean of `stepLengthMm / 1000.0` | $\ge 0.10\text{ m}$ | Disabled if `< 2` valid Step Length samples |
| 10 | `gct` | `GCT` / `TCS` | `ms` | No | `smoothedStanceTimeMs` (15 s; fallback `stanceTimeMs`) | $\ge 15\text{ ms}$ | Disabled if `< 2` valid GCT samples (no Running Dynamics) |
| 11 | `flightTime` | `Flight Time` / `Volo` | `ms` | No | 15 s block-clamped rolling mean of `flightTimeMs` | $\ge 15\text{ ms}$ | Disabled if `< 2` valid Flight Time samples (requires GCT + Cadence) |
| 12 | `legStiffness` | `Leg Stiffness` / `Rigidezza (k_leg)` | `kN/m` | No | `smoothedLegStiffnessKNm` (15 s; fallback `legStiffnessKNm`) | $\ge 1.0\text{ kN/m}$ | Disabled if `< 2` valid $k_{\text{leg}}$ samples (requires Running Dynamics) |
| 13 | `verticalOscillation` | `Vertical Osc.` / `Osc. Verticale` | `cm` | No | `smoothedVerticalOscillationMm / 10.0` (15 s; fallback `verticalOscillationMm / 10.0`) | $\ge 1.0\text{ cm}$ | Disabled if `< 2` valid VO samples |
| 14 | `gctBalance` | `L/R Balance` / `Bilanc. S/D` | `% L` | No | 15 s block-clamped rolling mean of `stanceTimeBalancePercent` | Clamped $\supseteq [49.5, 50.5]\%$ | Disabled if `< 2` valid bilateral L/R GCT Balance samples |

*(Note: All block-clamped rolling averages strictly obey §10.4.2 — zero smoothing across non-contiguous excluded-lap gaps. Disabled chips render dimmed with an explicit localized sensor-unavailable tooltip and cannot enter the active selection queue.)*

---

### 15.2 Default Active Pair on Load & 0 / 1 / 2 Toggle Semantics

1. **Deterministic Default on Activity Load**:
   - **Outdoor / Elevation-Available Activity**: Default to **`[pace, gap]`** (matching Lap Inspector §14.4.2 and preserving visual parity with Sprint 1–11 initial load on a unified inverted `min/km` axis).
   - **Indoor / No-Elevation Fallback**: If `gap` is unavailable, default to **`[pace]`**; if `pace` is also unavailable, default to **`[heartRate]`**; otherwise select the first available track.
   - **Phase-Filter / Re-Analysis Continuity**: When the runner changes Lap Phase Filters or edits laps, preserve their currently selected chips, automatically pruning any chip that loses valid samples in the newly filtered subset (and falling back cleanly if needed).
2. **0 / 1 / 2 Active Chips Behavior (Consistent with Lap Inspector)**:
   - Tapping an **inactive** available chip adds it to `activeTracks`:
     - If `activeTracks.length < 2`: append to `activeTracks`.
     - If `activeTracks.length == 2`: **FIFO replacement** — evict `activeTracks[0]` (oldest), shift `activeTracks[1]` to `activeTracks[0]`, and append the newly tapped track as `activeTracks[1]`.
   - Tapping an **active** chip removes it cleanly.
   - **Zero-Track State Permitted (`activeTracks.isEmpty`)**: Consistent with `LapElevationOverlayChart`, the runner MAY deselect down to **`0` active tracks**, displaying the pure shaded **Elevation backdrop** (or flat baseline on indoor runs) with a compact, unobtrusive hint (`"Select up to 2 tracks to overlay"` / `"Seleziona fino a 2 tracce da sovrapporre"`).

---

### 15.3 Max-2 Dual Y-Axis Semantics & Mandatory Sports-Science Guardrails

All plotted streams continue to render over the passive shaded **Elevation backdrop** (`#64748B`, `~18–22%` fill, `12.0 m` minimum span floor per §14.1.2) on the **Concatenated Analyzed X-Axis** (with §10.7.1 hard stroke breaks + `║` discontinuity dividers across excluded laps, and §14.3.2 `1.0×`–`10.0×` 1D X-axis zoom with **Global Y-Axis Framing**).

1. **Standard Dual Y-Axis Assignment (2 Distinct Tracks, Non-Unified)**:
   - **Track 1 (`activeTracks[0]`) → Left Y-Axis**: Solid `2.0 px` stroke; Left Y-Axis top/bottom tick labels and unit header rendered in Track 1's exact accent color.
   - **Track 2 (`activeTracks[1]`) → Right Y-Axis**: Dashed `[5, 3]` `1.8 px` stroke (visually distinct from Track 1 even for color-blind users); Right Y-Axis top/bottom tick labels and unit header rendered in Track 2's exact accent color.
   - **Single Track (`activeTracks.length == 1`)**: Assigned to the **Left Y-Axis** with a solid `2.0 px` stroke; Right Y-Axis remains empty/uncluttered.

2. **Mandatory Unified Inverted Axis Rule (`{pace, gap}` in Either Order)**:
   - Whenever `activeTracks` contains **both** `pace` and `gap` (regardless of selection order `[pace, gap]` or `[gap, pace]`):
     - **Merge onto a single shared inverted Left Y-Axis (`min/km`)** whose global bounds span the union of both streams:
       $$p_{\min} = \min\!\Big(\min_i p_{\text{pace},i},\; \min_i p_{\text{gap},i}\Big), \qquad p_{\max} = \max\!\Big(\max_i p_{\text{pace},i},\; \max_i p_{\text{gap},i}\Big)$$
       enforcing a minimum span $\ge 30\text{ s/km}$.
     - Suppress the Right Y-Axis to avoid duplicate scales and display a compact unified-axis pill (`"Shared Pace/GAP Axis (min/km)"` / `"Asse Condiviso Passo/GAP (min/km)"`).
     - Render `Pace` as solid `2.0 px` `#0EA5E9` (Cyan) and `GAP` as dashed `[5, 3]` `2.0 px` `#38BDF8` (Sky).
     - *Physical Fidelity Invariant*: Plotting `Pace` and `GAP` on separate auto-scaled axes is **strictly forbidden** because it destroys the visual pace-vs-effort terrain gap.

3. **Explicit Inverted-Axis Direction Cue (`Pace` or `GAP`)**:
   - Whenever `pace` or `gap` is active — especially when paired with a non-inverted metric such as `Heart Rate`, `GCT`, or `Power` — its color-coded Y-axis label MUST include a clear direction cue (`min/km ↑ faster` / `min/km ↑ più veloce`, or compact `↑ faster` / `↑ più veloce` on narrow mobile widths) so the runner never misinterprets an upward-moving pace curve as slowing down.

4. **Symmetry Reference Guard for `L/R GCT Balance` (`gctBalance`)**:
   - Whenever `gctBalance` is active (alone or paired with any second metric):
     - Clamp its Y-axis bounds to at least **`[49.5%, 50.5%]`** ($\min \le 49.5$, $\max \ge 50.5$) so tiny $0.1\%$ noise is not amplified and the `50.0%` baseline always plots inside the viewport.
     - Draw a horizontal dashed **`50.0%` symmetry reference line** in **`gctBalance`'s exact accent color** (`~55%` opacity) with a small `50.0%` label anchored to `gctBalance`'s Y-axis side so it is never visually confused with the paired track's scale.

5. **Zero-Line Flat Reference Guard for `Grade (%)` (`grade`)**:
   - Whenever `grade` is active and its global Y-axis bounds strictly straddle zero ($g_{\min} < 0.0 < g_{\max}$), draw a subtle horizontal dashed **`0.0%` flat-terrain reference line** in `grade`'s accent color (`~40%` opacity) with a compact `0%` tick anchored to `grade`'s Y-axis side so climbs (`> 0%`) and descents (`< 0%`) remain immediately distinguishable.

---

### 15.4 Dynamic Scrub Readout & Bilingual Reading Guide

#### 15.4.1 Live Hover / Touch Scrub Readout Strip
Hovering (desktop) or horizontally scrubbing (mobile) across Chart 1 displays a compact, non-overflowing readout strip containing:
- **Context**: `Lap {k} ({PhaseLabel})` • Analyzed Coordinate (`{km} km` or `{MM:SS}`) • `Raw {RawKm} km` (when leading laps are excluded, §10.7.1) • Altitude (`{z_m} m`, if available).
- **Active Tracks (`1` or `2` values)**: Each active track's localized short label and formatted value in its exact accent color (e.g., `GAP 5:04 /km • HR 156 bpm` or `Cadence 174 spm • VO 8.6 cm`).
- **Zero Active Tracks (`0` values)**: Context + Altitude + Smoothed Grade (`{+g.g%}` if available).

#### 15.4.2 Updated Bilingual Reading Guide (`en` / `it`)
Replace the preset-specific static guide text on Chart 1 with a concise, scientifically grounded Reading Guide reflecting the free Max-2 explorer model:

- **English (`en`)**:
  > *"Select any 1 or 2 tracks to overlay atop the shaded elevation profile (tapping a 3rd track replaces the oldest). Track 1 plots on the color-coded Left Y-axis (solid line) and Track 2 on the Right Y-axis (dashed line); when Pace and GAP are paired, they automatically merge onto one shared inverted scale (`min/km ↑ faster`) so the vertical gap reflects true hill cost. Classic pairings: **GAP + Heart Rate** (cardiac drift), **Cadence + Step Length** (speed mechanics), **Heart Rate + Leg Stiffness** (fatigue coupling). When comparing two unrelated units, focus on how trends rise, fall, or diverge over time—not on where the two lines visually cross."*
- **Italian (`it`)**:
  > *"Seleziona 1 o 2 tracce qualsiasi da sovrapporre al profilo altimetrico (toccando una 3ª traccia viene sostituita la meno recente). La Traccia 1 usa l'asse Y sinistro colorato (linea continua) e la Traccia 2 l'asse Y destro (linea tratteggiata); selezionando insieme Passo e GAP, i due segnali condividono automaticamente un unico asse invertito (`min/km ↑ più veloce`) per mostrare il reale costo della pendenza. Coppie classiche: **GAP + Freq. Cardiaca** (deriva cardiaca), **Cadenza + Falcata** (meccanica della velocità), **Freq. Cardiaca + Rigidezza** (accoppiamento fatica). Confrontando unità diverse, osserva l'andamento e la divergenza delle curve nel tempo, non il punto in cui si incrociano visivamente."*

---

### 15.5 Scientific Invariance, Pre-Demo Validation Criteria (`DREV-12`) & Bilingual Glossary

#### 15.5.1 Strict Sprint 1–11 Mathematical & Scoring Invariance
Sprint 12 is strictly a Tier 2 Chart 1 visualization and interaction upgrade. It introduces **zero modifications** to any biomechanical, physiological, signal-cleaning, threshold, or scoring equation from Sections 1–14. Before `APPROVED_FOR_DEMO`, `DREV-12` will audit:

1. **Bit-for-Bit Tri-Fixture Invariance**:
   - `test/fixtures/24915433799.zip` (`29/29`): **`84 / 100`** (`81/85/84/86`), `28.90 km`, `Avg Pace 5:13 /km`, `GAP 5:09 /km`, `Pa:Hr 4.20%`, `BFDI 0.9 / 100`.
   - `test/fixtures/25271317917.zip` (`Active`-Only `L2, L4, L6, L8`): **`71 / 100`**, `6.38 km`, `Avg Pace / GAP 4:26 /km`, `Avg HR 160.7 bpm`, `Work-Bout Pa:Hr 0.80%`.
   - `test/fixtures/25136401457.zip` (TCX `27/27`, `No Running Dynamics`): **`83 / 100`** (`Partial Telemetry 2/4 Pillars`, `~10.08 km`, `Spring = N/A`, `Symmetry = N/A`).
2. **Chart 1 Free-Selection & Guardrail Audit (`1440 px` Desktop & `375 px` Mobile)**:
   - **No preset bar / shortcuts** rendered; all 14 individual track chips visible, scannable, and properly sensor-guarded (on TCX fixture `25136401457.zip`, Running Dynamics chips `GCT`, `Flight Time`, `Leg Stiffness`, `Vertical Osc.`, `L/R Balance` are cleanly disabled).
   - **Default load**: `[pace, gap]` active on a **single unified inverted `min/km` Left Y-Axis** with `Shared Pace/GAP Axis (min/km)` indicator and zero Right Y-Axis duplication.
   - **Cross-domain pairing**: `GAP + Heart Rate` renders `GAP` on the inverted Left Y-Axis (`min/km ↑ faster`, solid) and `Heart Rate` on the non-inverted Right Y-Axis (`bpm`, dashed) with color-coded labels.
   - **Symmetry & Grade references**: `L/R Balance` clamps to $\supseteq [49.5\%, 50.5\%]$ with a color-matched dashed `50.0%` reference line; `Grade` draws a subtle `0.0%` line when spanning climbs and descents.
   - **Zero-track & Zoom/Discontinuity**: Deselecting down to `0` tracks shows pure Elevation backdrop + hint; `1.0×`–`10.0×` zoom + `║` discontinuity breaks on `25271317917.zip` remain 100% intact.

#### 15.5.2 Canonical Bilingual (`en` / `it`) Sprint 12 Glossary

| Localization Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `explorer_max_two_hint` | `Max 2 tracks` | `Max 2 tracce` |
| `explorer_empty_tracks_hint` | `Select up to 2 tracks to overlay` | `Seleziona fino a 2 tracce da sovrapporre` |
| `explorer_unified_pace_gap_hint` | `Shared Pace/GAP Axis (min/km)` | `Asse Condiviso Passo/GAP (min/km)` |
| `explorer_inverted_pace_cue` | `min/km ↑ faster` | `min/km ↑ più veloce` |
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


---

## 16. Sprint 13 (v1.12) — Per-Lap Run Type Evaluation, Smart Multi-Intensity Auto-Activation & Hybrid Tier 1–4 Calibration

In Sprints 1–12, RunAnalyzer evaluated every sample, KPI, chart target band, and Tier 4 split row against a single session-wide `SessionRunType`. While ideal for homogeneous steady runs, long endurance runs, and `Active`-only interval slices, a single session run type systematically distorts evaluation whenever the analyzed slice contains **multi-intensity laps**—such as viewing `All Laps` on structured intervals (`Warm-Up + Active Repeats + Recovery Jogs + Cool-Down`), progression runs, fartleks, or multi-pace track sessions.

Sprint 13 introduces **Per-Lap Run Type Evaluation (`RunTypeMode.perLap`)**, **Smart Multi-Intensity Auto-Activation**, and **Hybrid Tier 1–4 Calibration**, while guaranteeing **100% bit-for-bit invariance** across all Sprint 1–12 default tri-fixture views.

---

### 16.1 Per-Lap Auto-Detection Decision Tree (`detectLapRunType`)

For every lap $k$ (given its `SplitSummary`, optional preceding lap $k-1$ in full-activity order, and active `RunnerProfile` with $v_{\text{LT}} = \text{thresholdSpeedMs} > 0.1$ [fallback $1000/275\text{ m/s}$] and $\text{LTHR} = \text{lthr} > 0$ [fallback $165.0\text{ bpm}$]), auto-detect the lap's physiological intensity domain deterministically:

#### 16.1.1 Strict Exclusion of `SessionRunType.longRun` from Per-Lap Auto-Detection
- **`longRun (LL)` is NEVER auto-detected on an individual lap.** `LL` is a session-level duration and glycogen-depletion construct ($\ge 16.0\text{ km}$ or $\ge 75.0\text{ min}$), not an instantaneous lap intensity zone; individual laps within a long run occur at `easyAerobic (CL)` or `marathonSteady (RM)`.
- The auto-detection output domain is strictly the **5 physiological intensity zones**:
  $$\{\text{recovery},\; \text{easyAerobic},\; \text{marathonSteady},\; \text{tempoThreshold},\; \text{intervalSpeed}\}$$
- **`longRun (LL)` Manual Parity**: `longRun` remains manually selectable inside the per-lap editor dropdown (rendered with the amber manual-override indicator) for parity with the session header selector.

#### 16.1.2 Input Signals, Standing Guard & Steady-State HR Kinetic Lag Gate
1. **Primary Mechanical Intensity Driver ($\text{IF}_{\text{GAP},\text{lap}}$)**:
   $$v_{\text{GAP},k} = \begin{cases} \text{avgGapSpeedMs}_k & \text{if } \text{avgGapSpeedMs}_k > 0.1 \\ \text{avgSpeedMs}_k & \text{otherwise} \end{cases}, \qquad \text{IF}_{\text{GAP},k} = \frac{v_{\text{GAP},k}}{v_{\text{LT}}}$$
   *(Using Minetti GAP ensures uphill repeats are graded by true metabolic intensity rather than downgraded by climb slowdown.)*
2. **Standing / Walk-Rest Guard (Immediate Rule)**:
   - If lap $k$ has **`0` active running samples** (`activeSampleCount == 0`) **OR** `avgSpeedMs_k < 1.80 m/s` **OR** $\text{IF}_{\text{GAP},k} < 0.60$:
     $$\text{return } \texttt{SessionRunType.recovery}$$
   - This prevents elevated post-bout EPOC heart rate during standing/walking rests from ever promoting a rest lap above `recovery`.
3. **Steady-State Heart Rate Eligibility Gate (`isHrSteadyEligible`)**:
   - Let $r_{\text{HR},k} = \overline{\text{HR}}_k / \text{LTHR}$ (when $\overline{\text{HR}}_k$ is non-null).
   - Because cardiac on-transient ($\tau_{\text{HR}} \approx 30\text{–}60\text{ s}$) depresses HR on short repeats and cardiac off-transient / EPOC keeps HR elevated during recovery jogs and cool-downs, $r_{\text{HR},k}$ is permitted as a secondary modifier **if and only if ALL four conditions hold**:
     1. $\overline{\text{HR}}_k \ne \text{null}$, **AND**
     2. $\text{durationSec}_k \ge 180.0\text{ s}$ ($\ge 3\text{ min}$ cardiac steady-state floor), **AND**
     3. $\text{lapPhase}_k \notin \{\texttt{warmup},\; \texttt{rest},\; \texttt{recovery},\; \texttt{cooldown}\}$, **AND**
     4. Preceding-lap deceleration guard: either lap $k-1$ does not exist, OR $(\text{IF}_{\text{GAP},k-1} - \text{IF}_{\text{GAP},k}) < 0.12$ (protecting unstructured laps immediately following a surge/fartlek from recovery HR carryover).

#### 16.1.3 Ordered Top-to-Bottom Per-Lap Decision Tree
Let `hasAdjacentSlowerRestLap` be `true` if lap $k-1$ or lap $k+1$ has `lapPhase ∈ {rest, recovery}` OR is slower by $\ge 0.15\text{ IF}$ ($\text{IF}_{\text{GAP},k} - \text{IF}_{\text{GAP},\text{adj}} \ge 0.15$). Evaluate strictly in order:

1. **`intervalSpeed (INT / RIP)`**:
   - $\text{IF}_{\text{GAP},k} \ge 1.04$, **OR**
   - $\Big(\text{IF}_{\text{GAP},k} \ge 1.01 \;\land\; d_k \le 1200.0\text{ m} \;\land\; t_k \le 300.0\text{ s} \;\land\; (\text{lapPhase}_k = \texttt{active} \lor \texttt{hasAdjacentSlowerRestLap})\Big)$
2. **`tempoThreshold (CV)`**:
   - $\text{IF}_{\text{GAP},k} \ge 0.96$, **OR**
   - $\big(\texttt{isHrSteadyEligible} \;\land\; \text{IF}_{\text{GAP},k} \ge 0.93 \;\land\; r_{\text{HR},k} \ge 0.95\big)$
3. **`marathonSteady (RM)`**:
   - $\text{IF}_{\text{GAP},k} \ge 0.88$, **OR**
   - $\big(\texttt{isHrSteadyEligible} \;\land\; \text{IF}_{\text{GAP},k} \ge 0.85 \;\land\; 0.87 \le r_{\text{HR},k} < 0.95\big)$
4. **`recovery (CR)`**:
   - If $\text{lapPhase}_k \in \{\texttt{rest},\; \texttt{recovery}\}$:
     $$\text{IF}_{\text{GAP},k} < 0.80$$
     *(Aligns with `recovery.ifMax = 0.80`; HR carryover is ignored completely, while fast aerobic float recoveries $\ge 0.80$ truthfully classify as `easyAerobic` or higher.)*
   - Else:
     $$\text{IF}_{\text{GAP},k} < 0.78 \;\land\; \big(\neg\texttt{isHrSteadyEligible} \lor r_{\text{HR},k} < 0.80\big)$$
5. **`easyAerobic (CL)`**: Default fallback.

#### 16.1.4 Lap Editor Override, Split & Merge Semantics
- Each `EditableLap` carries an optional `SessionRunType? manualRunType` (`null` = `Auto`).
- Effective lap run type: $\text{effectiveRunType}_k = \text{manualRunType}_k \mathbin{??} \text{autoDetectedRunType}_k$.
- **Split & Merge Reset Rule**: When a lap is split into two laps or two adjacent laps are merged inside `LapEditorService` (unless both merged laps share the exact same non-null `manualRunType`), clear `manualRunType` to `null` (`Auto`) on the newly formed lap(s) so intensity re-detects cleanly from the updated boundaries. Boundary moves/precision edits preserve `manualRunType` on adjacent laps while refreshing the underlying `Auto` detection. Unmodified laps preserve their overrides.

---

### 16.2 Smart Multi-Intensity Auto-Activation (`detectRecommendedRunTypeMode`)

Define `enum RunTypeMode { singleSession, perLap }`. The header Run Type dropdown (`TopControlBar`) exposes the 6 single-session `SessionRunType` values plus **`Per-Lap Run Type`** (`Tipo Corsa per Lap`), highlighting whichever single option matches the auto-detected recommendation with the **`Auto`** pill badge; when `Per-Lap Run Type` is active, the closed header dropdown pill renders in **Cyan** (`LabTheme.primaryCyan`) with `Icons.layers` to visually distinguish a mode switch from single-session Green (`Auto`) / Amber (`Manual`) selections.

#### 16.2.1 Deterministic Auto-Activation Algorithm
Evaluated strictly over the currently **included** laps (`includedLapSummaries`, count $M$):

1. **Minimum Lap Guard**: If $M < 2$, return `RunTypeMode.singleSession`.
2. **Long Run Protection Guard (Mandatory)**:
   - If the session-level `autoDetectedSessionRunType == SessionRunType.longRun` (i.e., $(\text{distKm} \ge 16.0 \lor t_{\min} \ge 75.0) \land \text{IF}_{\text{GAP,session}} < 0.96$):
     $$\text{return } \texttt{RunTypeMode.singleSession}$$
   - *(Long endurance runs never auto-switch to Per-Lap mode; the runner may still select Per-Lap manually to inspect a fast-finish long run.)*
3. **Condition A — Mixed Structural Phases**:
   - Included laps contain **at least 1** lap with `lapPhase == LapPhase.active` **AND at least 1** lap with `lapPhase ∈ {warmup, rest, recovery, cooldown}`.
4. **Condition B — Qualifying Multi-Intensity Heterogeneity**:
   - Consider all included laps with positive distance ($d_k > 0$), total included distance $D_{\text{total}} = \sum_k d_k > 0$.
   - Group included distance by each lap's **auto-detected** `autoRunType_k`: let $D_t = \sum_{k:\,\text{auto}_k = t} d_k$ and $f_t = D_t / D_{\text{total}}$.
   - Let the secondary-domain distance fraction be:
     $$f_{\text{secondary}} = 1.0 - \max_t f_t$$
   - Define the set of **qualifying intensity domains** $\mathcal{Q} = \{t \mid f_t \ge 0.15\}$ (domains representing at least $15\%$ of included distance, preventing an isolated single-lap kick or GPS sliver from spoofing multi-intensity spread). For each $t \in \mathcal{Q}$, compute its distance-weighted mean $\overline{\text{IF}}_{\text{GAP},t}$ across running laps ($v_k \ge 1.80\text{ m/s}$, $t_k \ge 15.0\text{ s}$) in domain $t$:
     $$\Delta \text{IF}_{\text{qualifying}} = \max_{t \in \mathcal{Q}} \overline{\text{IF}}_{\text{GAP},t} - \min_{t \in \mathcal{Q}} \overline{\text{IF}}_{\text{GAP},t}$$
   - Condition B triggers if and only if:
     $$|\mathcal{Q}| \ge 2 \;\land\; f_{\text{secondary}} \ge 0.20 \;\land\; \Delta \text{IF}_{\text{qualifying}} \ge 0.14$$
5. **Verdict**:
   $$\text{recommendedMode} = (\text{Condition A} \lor \text{Condition B}) \;?\; \texttt{RunTypeMode.perLap} \;:\; \texttt{RunTypeMode.singleSession}$$

#### 16.2.2 Tri-Fixture Regression & Auto-Activation Verification Matrix

| Fixture & View | Auto Session Type | Condition A | Condition B | Recommended Mode (`Auto`) | Expected Invariance / Behavior |
| :--- | :--- | :---: | :---: | :---: | :--- |
| `24915433799.zip` (`29/29` Long Run, `28.90 km`) | `longRun (LL)` | Blocked (Long Run Guard) | Blocked (Long Run Guard) | **`singleSession` (`LL`)** | **100% bit-for-bit invariant**: `84 / 100` (`81/85/84/86`) |
| `25271317917.zip` (Default `Active`-Only `L2, L4, L6, L8`) | `tempoThreshold (CV)` | `false` (`Active` only) | `false` ($|\mathcal{Q}| = 1$: all `CV`) | **`singleSession` (`CV`)** | **100% bit-for-bit invariant**: `71 / 100` (`67/73/62/81`) |
| `25271317917.zip` (**`All Laps` `10/10`**) | `tempoThreshold (CV)` | **`true`** (`Active` + `WU/Rest/CD`) | `true` (`CR/CL/CV` spread $> 0.20$) | **`perLap` (`Auto`)** | Auto-activates Per-Lap: `L1=CL`, `L2/4/6/8=CV`, `L3/5/7/9=CR`, `L10=CR/CL` |
| `25136401457.zip` (`27/27` TCX Track Run) | `marathonSteady (RM)` | `false` (`Unstructured` only) | `false` (Lap 25 `INT` is $3.8\% < 15\%$; `CL` vs `RM` domain spread $\approx 0.04 < 0.14$) | **`singleSession` (`RM`)** | **100% bit-for-bit invariant**: `83 / 100` (`N/A, 81, N/A, 85`) |

---

### 16.3 Sample-Level `ORI` & `referenceCadenceSpm` Per-Lap Binding

In `ActivityAnalyzer.analyzePrepared`:
1. **Preliminary Pass**: Build preliminary included lap summaries, run `detectLapRunType` across all editable/included laps, resolve each lap's `effectiveRunType`, and resolve `recommendedRunTypeMode` and `activeRunTypeMode`.
2. **Full Biomechanics Pass**: For every record `i` owned by `entry.lapIndex`, pass:
   $$\text{sampleRunType}_i = \begin{cases} \text{effectiveRunType}_{\text{entry.lapIndex}} & \text{if } \texttt{activeRunTypeMode == RunTypeMode.perLap} \\ \text{activeSessionRunType} & \text{if } \texttt{activeRunTypeMode == RunTypeMode.singleSession} \end{cases}$$
   into `BiomechanicsEngine.computeSamplePoint(...)`.
3. **Biomechanical Effect**:
   - In `singleSession` mode: 100% identical to Sprints 1–12.
   - In `perLap` mode: `referenceCadenceSpm` (`cadenceShiftSpm`) and `overstridingRiskIndex` (`dfOptMax` & `refCadence`) adapt cleanly to every lap's intensity domain, eliminating phantom overstriding on warm-up, recovery, and cool-down laps and making Tier 1 `avgOri`, Tier 3 Chart 3 (`GaitDutyRibbonChart`), and Tier 4 `ORI` cells strictly coherent.

---

### 16.4 Tier 1 Hybrid Per-Lap Calibration (Pillars, KPI Badges, Durability & Virtual Coach)

When `activeRunTypeMode == RunTypeMode.singleSession`, Tier 1 executes the unchanged Sprint 1–12 pipeline. When `activeRunTypeMode == RunTypeMode.perLap`, Tier 1 uses the following **Hybrid Per-Lap Composite Model**:

#### 16.4.1 Active-Time Weights Over Running Laps ($\mathcal{R}$)
Let $\mathcal{R}$ be the subset of `includedLapSummaries` that contain active running telemetry (`activeRunningSec_k > 0` and `avgSpeedMs_k >= 1.80 m/s`), excluding 0-active-sample standing/walking rest laps so stopped segments cannot distort mechanical averages. For each $k \in \mathcal{R}$:
$$t_k = \text{activeRunningSec}_k > 0, \qquad w_k = \frac{t_k}{\sum_{j \in \mathcal{R}} t_j}$$
*(Fallback if $\mathcal{R}$ is empty: fall back to session-level evaluation using `autoDetectedSessionRunType`.)*

To avoid approximations, `SplitSummary` exposes the exact per-lap active aggregates required for Pillar 1, Pillar 2, and KPI scoring: `activeRunningSec`, `activeSampleCount`, `avgVerticalStiffnessKNm`, `avgMassNormalizedLegStiffness`, `avgMassNormalizedVerticalStiffness`, `avgPeakForceBw`, `avgStanceElasticFractionPercent`, and `avgSpecificMechanicalCostJPerKgPerM`.

#### 16.4.2 Four-Pillar & Overall Health Score Equations
1. **Pillar 1 — Spring-Mass Elasticity ($S_{\text{spring}}$)** & **Pillar 2 — Gait & Propulsion Economy ($S_{\text{economy}}$)**:
   - For each running lap $k \in \mathcal{R}$, compute the lap's continuous Pillar sub-scores $S_{\text{spring},k}$ and $S_{\text{economy},k}$ via `ThresholdEvaluator` against `(profile, lap_k.effectiveRunType, lap_k.avgSpeedMs)` using the exact §5.4 weights (`Spring`: `0.40 k_leg + 0.25 k_vert + 0.20 t_c + 0.15 t_f`; `Economy`: `0.25 VR + 0.25 ORI + 0.20 SPM + 0.15 DF + 0.15 RE_GAP`) and available-metric renormalization.
   - Aggregate across $k \in \mathcal{R}$ where $S_{\text{pillar},k} \ne \text{null}$:
     $$S_{\text{pillar}} = \text{round}\!\left(\frac{\sum_{k \in \mathcal{R},\, S_{\text{pillar},k} \ne \text{null}} t_k \cdot S_{\text{pillar},k}}{\sum_{k \in \mathcal{R},\, S_{\text{pillar},k} \ne \text{null}} t_k}\right) \in [20, 100]$$
   - `PillarTelemetryScope` (`unavailable`, `full`, `partialCadenceOnly`, `partialGeneric`) is computed identically from the available metric weight fraction across $\mathcal{R}$.
2. **Pillar 3 — Bilateral Symmetry ($S_{\text{symmetry}}$)**:
   - Intensity-invariant (`B_L`, $\Delta t_{c,\text{LR}}$, $\Delta |AI_{\text{GCT}}|$); computed identically at the session level.
3. **Pillar 4 — Cardiovascular & Neuromuscular Durability ($S_{\text{durability}}$) + Work-Bout `BFDI` Isolation Guard**:
   - Evaluated against `autoDetectedSessionRunType` (cross-time durability cannot be scored on individual short laps).
   - **Work-Bout `Pa:Hr` Isolation**: Preserves §10.5.2 unchanged.
   - **Work-Bout `BFDI` Isolation Guard (New in §16.4.2)**: Whenever `incActiveLaps.length >= 2` **AND** the included slice also contains non-active phases (`warmup`, `rest`, `recovery`, or `cooldown`), restrict `DurabilityEngine.computeBiomechanicalFatigueDrift` strictly to samples owned by `incActiveLaps`, concatenated over active-work distance with `T1 = [0.00, 0.33]` and `T3 = [0.67, 1.00]` (matching §10.5.2 Work-Bout `Pa:Hr` isolation).
   - *Scientific Rationale*: When `All Laps` is enabled on `25271317917.zip`, work bouts (`4:26/km`) and rest jogs (`~6:15/km`) form a bimodal speed distribution whose global median sits in the empty gap between work and rest; isolating `BFDI` to `incActiveLaps` measures true neuromuscular stiffness/GCT decay from early repeats (`L2`) to late repeats (`L8`) while preserving 100% invariance in `Active`-only view!
4. **Overall Health Score**:
   - Retains the exact §12.4.1 available-weight renormalization over `[0.28, 0.27, 0.20, 0.25]`.

#### 16.4.3 Tier 1 KPI Status Badge Aggregation & `"Per-Lap Target"` Tooltips
- Numerical values displayed on the 16 Tier 1 KPI cards remain the truthful macro-aggregates across all included active running samples.
- For each **intensity-dependent KPI** $M \in \{\text{Pace}, \text{GAP}, \text{HR}, \text{Power}, \text{RE}_{\text{GAP}}, C_{\text{mech}}, \text{Cadence}, \text{Step Length}, \text{GCT}, t_f, DF, \text{VR}, k_{\text{leg}}, k_{\text{vert}}, F_{\max}, \text{SEF}\}$:
  - Score each running lap $k \in \mathcal{R}$ using `ThresholdEvaluator`'s continuous $[20, 100]$ sub-score function $s_{M,k}$ against `(profile, lap_k.effectiveRunType, lap_k.avgSpeedMs)` (using the exact `DynamicTargetBand` bounds of metric $M$).
  - Compute the active-time-weighted compliance score:
    $$\bar{s}_M = \frac{\sum_{k \in \mathcal{R},\, s_{M,k} \ne \text{null}} t_k \cdot s_{M,k}}{\sum_{k \in \mathcal{R},\, s_{M,k} \ne \text{null}} t_k}$$
  - Map $\bar{s}_M$ deterministically to the KPI card's traffic-light status zone:
    $$\text{zone}(M) = \begin{cases} \texttt{MetricStatusZone.optimal} & \text{if } \bar{s}_M \ge 80.0 \\ \texttt{MetricStatusZone.monitor} & \text{if } 55.0 \le \bar{s}_M < 80.0 \\ \texttt{MetricStatusZone.actionNeeded} & \text{if } \bar{s}_M < 55.0 \end{cases}$$
- **KPI Tooltip Target Label Rule**:
  - Let $\mathcal{T}_{\text{distinct}} = \{\text{effectiveRunType}_k \mid k \in \mathcal{R}\}$.
  - If `activeRunTypeMode == RunTypeMode.perLap` AND $|\mathcal{T}_{\text{distinct}}| \ge 2$: intensity-dependent KPI tooltips display **`Per-Lap Target`** (`Target Per-Lap`) together with the ordered list of distinct short run-type codes present (e.g., `Per-Lap Target (CR • CL • CV)`), never a misleading single-session numeric band.
  - If $|\mathcal{T}_{\text{distinct}}| == 1$ (say $\{T\}$): display $T$'s exact numeric target band.
  - Intensity-invariant KPIs (`L/R Balance`, $\Delta t_{c,\text{LR}}$, `VO`, `ORI`, `Pa:Hr`, `BFDI`) always display their exact numeric target bands.

#### 16.4.4 Virtual Running Coach Rules 1–5 & Strengths in Per-Lap Mode
- **Rule 1 (`ORI` / Cadence) & Strengths**: Uses per-lap-calibrated `avgOri` and active-sample mean $\overline{\text{SPM}}_{\text{ref}} = \frac{1}{|\mathcal{A}|}\sum_{i \in \mathcal{A}} \text{referenceCadenceSpm}_i$.
- **Rule 2 (`VR` / `VO`) & VR Strength**: Evaluates `avgVr` against the active-time-weighted composite VR limits:
  $$\overline{\text{VR}}_{\text{optMax}} = \sum_{k \in \mathcal{R}} w_k \cdot \text{coef}_k.\text{vrOptMax}, \qquad \overline{\text{VR}}_{\text{warnMax}} = \sum_{k \in \mathcal{R}} w_k \cdot \text{coef}_k.\text{vrWarnMax}$$
- **Rule 3 (`normKLeg` / $\Delta k_{\text{leg}}$) & Stiffness Strength**: Evaluates `avgNormKLeg` against the active-time-weighted composite normalized leg stiffness limits:
  $$\overline{\tilde{k}}_{\text{leg,optMin}} = \sum_{k \in \mathcal{R}} w_k \cdot \text{coef}_k.\text{normKLegOptMin}, \qquad \overline{\tilde{k}}_{\text{leg,warnMin}} = \sum_{k \in \mathcal{R}} w_k \cdot \text{coef}_k.\text{normKLegWarnMin}$$
- **Rule 4 (Bilateral Asymmetry)**: Intensity-invariant — unchanged.
- **Rule 5 (Cardiac Drift)**: Evaluated against `autoDetectedSessionRunType` with work-bout `Pa:Hr` isolation — unchanged.

---

### 16.5 Tier 4, Auto-1km Splits Mapping, Lap Inspector, Tier 2/3 & Bilingual Glossary

#### 16.5.1 Tier 4 (`SplitsHeatmapTable`) & `Auto 1 km` Per-Lap Mapping
1. **FIT / Custom Laps View (`activeRunTypeMode == perLap`)**:
   - Display a compact **`TYPE`** (`TIPO`) column directly adjacent to the frozen `SPLIT` column rendering each lap's short run-type badge (`CR`, `CL`, `LL`, `RM`, `CV`, `INT`/`RIP`):
     - **Emerald/Green** pill when `Auto` (`!isRunTypeManualOverride`), **Amber** pill when manually overridden, with hover tooltip showing full localized name + `(Auto)` / `(Manual)`.
   - Evaluate every heatmap cell in lap row $k$ against `lap_k.effectiveRunType` (standing/0-active-sample laps render `-` for unavailable biomechanics with zero false red shading).
   - Intensity-dependent column header tooltips state `"Evaluated per lap using each lap's Run Type"` (`"Valutato per lap in base al Tipo Corsa di ciascun lap"`) followed by a compact summary of the target ranges for the distinct run types present in the table.
2. **`Auto 1 km` Splits View in Per-Lap Mode**:
   - For each 1 km split spanning `[s.filteredStartDistanceM, s.filteredEndDistanceM]`, compute its distance overlap $\ell_k$ with every included lap $k$:
     $$\ell_k = \max\!\big(0,\; \min(s_{\text{end}}, \text{lap}_{k,\text{end}}) - \max(s_{\text{start}}, \text{lap}_{k,\text{start}})\big)$$
   - Assign the 1 km split the `effectiveRunType` of the overlapping lap with the **largest total overlap distance** per run type (tie-break: higher intensity domain; fallback: `detectLapRunType` on the 1 km split chunk if no lap overlaps). Display the resulting `TYPE` badge and grade all cells of that 1 km row against it.

#### 16.5.2 Lap GPS & Elevation Inspector, Tier 2 Chart 1 & Tier 3 Coherence
- **Lap GPS & Elevation Inspector (Sprint 8)**: In Per-Lap mode, inspecting lap $k$ passes `lap_k.effectiveRunType` to `LapInspectorService`, `LapInspectorHeader`, and `LapGpsMapView` so the header run-type badge, KPI target bands (e.g. `Target CR` vs `Target CV`), and GPS route pace-target segment coloring match lap $k$'s exact intensity domain.
- **Tier 2 Chart 1 (`SynchronizedExplorerChart`)**: When in Per-Lap mode, the live hover/scrub readout appends the hovered lap's short run-type code to the context label (e.g., `Lap 2 (Active • CV)` / `Lap 3 (Rest • CR)`).
- **Tier 3 Charts & Reading Guides**: Chart 3 (`GaitDutyRibbonChart`) renders per-lap-calibrated `ORI`; Charts 2, 3, and 7A note composite Per-Lap evaluation in their Reading Guides when Per-Lap mode is active.

#### 16.5.3 Pre-Demo Domain Validation Criteria (`DREV-13`)
Before `APPROVED_FOR_DEMO`, `DREV-13` will audit:
1. **100% Sprint 1–12 Default Tri-Fixture Invariance**:
   - `24915433799.zip` (`29/29`): `singleSession (Auto: LL)`, **`84 / 100`** (`81/85/84/86`).
   - `25271317917.zip` (Default `Active`-Only `L2, L4, L6, L8`): `singleSession (Auto: CV)`, **`71 / 100`** (`67/73/62/81`).
   - `25136401457.zip` (TCX `27/27`): `singleSession (Auto: RM)`, **`83 / 100`** (`N/A, 81, N/A, 85`).
2. **`25271317917.zip` `All Laps` (`10/10`) Smart Auto-Activation & Hybrid Calibration Audit**:
   - Header automatically activates `Per-Lap Run Type (Auto)`; Warm-Up (`L1`) classifies `CL`, active work bouts (`L2, L4, L6, L8`) classify `CV`, recovery jogs (`L3, L5, L7, L9`) classify `CR` despite post-bout HR carryover, Cool-Down (`L10`) classifies `CR`/`CL`.
   - Work-bout `BFDI` isolation prevents bimodal speed distortion; Tier 4 `TYPE` column grades every row cleanly against its own run type; Lap Inspector shows `Target CR` on `L3` and `Target CV` on `L2`; Chart 1 scrub readout shows `Lap {k} ({Phase} • {ShortType})`.
3. **Synthetic Counter-Tests**:
   - Standing/walk rest lap with `158 bpm` HR → `recovery (CR)` (HR carryover blocked).
   - Short 400 m VO2max repeat (`85 s`, `IF = 1.08`, lagged `rHr = 0.86`) → `intervalSpeed (INT)` (not downgraded by HR on-transient).
   - Multi-pace Progression Run (`5 km CL + 5 km CV`, `Unstructured`) → auto-activates `RunTypeMode.perLap` via Condition B; manual lap override changes badge green → amber and updates Tier 1/4 + Lap Inspector; split/merge resets override on mutated lap(s) to `Auto`.

#### 16.5.4 Canonical Bilingual (`en` / `it`) Sprint 13 Glossary

| Localization Key | English (`en`) | Italian (`it`) |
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
| `lap_inspector_per_lap_badge` | `Lap Target` | `Target Lap` |


---

## 17. Sprint 14 (v1.13) — External LLM Deep-Analysis Prompt Export: Telemetry Specification, Sensor Caveats & 2-Phase Coaching Protocol

Sprint 14 introduces an **External LLM Deep-Analysis Prompt Export** footer module (placed strictly below Tier 4; **never** inside `ActivityBanner`) allowing the athlete to export an unbiased, privacy-redacted, sensor-annotated, zero-derived-data telemetry package for deep coaching analysis in external LLMs (ChatGPT, Claude, Gemini).

To eliminate **anchoring bias** (from pre-computed RunAnalyzer scores/verdicts) and prevent **LLM numeric hallucination** (from pasting 150k+ tokens of uncleaned 1 Hz noise or unlabeled sensor biases), Section 17 establishes deterministic contracts for:
1. Strict **Zero-Derived-Data Inclusion/Exclusion Boundaries**;
2. **Stage-1 Sentinel Hygiene, Lap-Aligned Adaptive Binning, Pause Accounting & Full 1 Hz Export**;
3. **Standard Physical Units, Rounding & Dynamic All-Null Column Omission**;
4. **Hardware Provenance, Privacy Redaction & Automatic Sensor Caveat Triggers**;
5. **Bilingual (`en` / `it`) 2-Phase Interactive Coaching Prompt Structure**;
6. **Pre-Demo Tri-Fixture Validation Criteria (`DREV-14`) & UI Glossary**.

---

### 17.1 Strict "Zero Derived Data" Inclusion / Exclusion Matrix

The exported package MUST contain **only** athlete/session context, hardware provenance, prescribed workout structure, curated lap boundaries/tags, and Stage-1-hygienized physical sensor telemetry. Every RunAnalyzer biomechanical/physiological model and every proprietary watch/Firstbeat physiological rating is **strictly excluded**.

| Domain Block | Strictly INCLUDED (Raw / Context / Provenance) | Strictly EXCLUDED (Derived / Redundant / PII) |
| :--- | :--- | :--- |
| **Session Context** | Sanitized basename `file_name`, `source_format` (`FIT`/`TCX`), `start_time_utc` (ISO-8601), `sport`, `sub_sport`, `outdoor_gps` (`true`/`false`), `gps_track_breaks`, `total_distance_m`, `total_elapsed_s`, `active_running_s`, `paused_or_non_running_s`, `total_ascent_m`, `total_descent_m`, `run_type_mode` (`singleSession`/`perLap`), `session_run_type` + provenance (`auto`/`manual`), `lap_source` (`fitOriginal`/`auto1Km`/`custom`), `temp_c` (`min/avg/max` from raw records if non-null), `raw_record_count`, `active_sample_count`, `masked_sentinel_count`. | Garmin/Firstbeat derived fields (`normalizedPowerWatts`, `aerobicTrainingEffect`, `anaerobicTrainingEffect`, `totalCaloriesKcal`); ALL RunAnalyzer computed KPIs & aggregates (`GAP`, `v_NGP`, `RE`, `RE_GAP`, `C_mech`, `SEF`, `PER`, `k_leg`, `k_vert`, `massNormalizedStiffness`, `dimensionlessLegStiffness`, `peakForceN/Bw`, `flightTimeMs`, `stepDutyFactor`, `strideDutyFactor`, `contactTimeAsymmetryMs`, `asymmetryIndexPercent`, `ORI`, `Pa:Hr`, `Pw:Hr`, `EF`, `BFDI`, `Δk_leg`, `Δt_c`, `ΔVR`, `Δ\|AI_GCT\|`, `PaceBucketSummary`, `HealthPillarScores`, `CoachingStrength`, `CoachingPrescription`, `kpiStatusZones`). |
| **Athlete Profile** | `weight_kg`, `height_cm`, `leg_length_cm` (ONLY when `explicitLegLengthCm != null && > 0`; otherwise emit `not_measured` — **never** emit the derived `0.530 * H` fallback as measured), `resting_hr_bpm`, `max_hr_bpm`, `lthr_bpm`, `threshold_pace_s_per_km` (with `M:SS/km`), `rftp_w` (if set, else `not_set`); plus `age_years` and `sex` from `rawActivity.userProfile` if present (else `not_in_file`). | `RunnerProfile.id`, `RunnerProfile.name` (PII redacted); derived `effectiveLegLengthM` when unmeasured. |
| **Hardware & Provenance** | `primary_recorder` (`displayName`, `manufacturerName`, `softwareVersion`, `isSmartphone`), `external_sensors` (`displayName`, `role`, `protocol`, `softwareVersion`), `hr_source_type` + `primary_hr_sensor.displayName`, `rd_placement_tier`, `placement_confidence`, `placement_reason`, `power_source`, `altitude_source`, `available_streams`, `unavailable_streams`, triggered `[SENSOR_CAVEATS]`. | `serialNumber`, `macAddressHex`, `antDeviceNumber`, `fileId.serialNumber`, `pairedSensors.macAddressHex/serialNumber`, `batteryLevelPercent/Status/Voltage`, `developerDataIds.applicationIdBytes`. |
| **Workout Plan** | Present whenever `rawActivity.workout != null` or `rawActivity.workoutSteps.isNotEmpty`: `workout_name`, `target_modality`, and all `RawWorkoutStep` rows (`step_idx`, `step_name`, `phase`, `duration_type`, `duration_val`, `target_type`, `target_val`, `target_low`, `target_high` decoded per FIT standard scales where applicable). | — (Omit `[WORKOUT_PLAN]` block cleanly if no structured workout metadata exists in the file.) |
| **Laps Table (`[LAPS]`)** | **ALL** `editableLaps` (`1..K`), including warmup, rest/recovery, and cooldown even when excluded from dashboard KPIs. Reflects any custom splits/merges (`LapSource.custom` / `auto1Km`). Columns: `lap`, `phase`, `run_type` (`{shortCode}(auto)` or `{shortCode}(man)`), `ui_inc` (`1`/`0`), `trigger`, `wkt_step`, `start_m`, `dist_m`, `elapsed_s`, `timer_s`, `pause_s`, `asc_m`, `desc_m`, `v_avg_ms`, `v_max_ms`, `hr_avg`, `hr_max`, `cad_avg`, `cad_max`, `pwr_avg`, `pwr_max`, `gct_avg`, `vo_avg`, `bal_l`, `sl_cm` (dynamically omitting all-null columns). | Derived lap metrics (`GAP`, `avgGradePercent`, `RE`, `k_leg`, `k_vert`, `ORI`, `flightTimeMs`, `DF`, `VR`, `peakForceBw`, `SEF`, `C_mech`, heatmap zones). |
| **Telemetry Stream (`[TELEMETRY]`)** | Stage-1 sentinel-masked physical streams: `lap`, `t_s`, (`dt_s` compact only), `dist_m`, `v_ms`, `alt_m`, `hr_bpm`, `cad_spm`, `pwr_w`, `gct_ms`, `vo_mm`, `bal_l`, `sl_cm`, (`pause_s` compact only; `act` 1 Hz only). Dynamically omit all-null columns. | `latitudeDeg`, `longitudeDeg` (PII + ~40% token waste), `gradePercent` (null/derived), `accumulatedPowerJoules` (redundant), `stanceTimePercent` (redundant), `verticalRatioPercent` (redundant), `temperatureCelsius` per-row (moved to session summary), all derived `SamplePoint` fields, all rolling-smoothed (`smoothed*`) streams. |
| **HRV / R-R (`rrIntervalsMs`)** | 1-line summary in `[CONTEXT]` when `rrIntervalsMs.isNotEmpty`: `rr_intervals_count: {N} (raw stream omitted for token optimization; unfiltered R-R requires ectopic artifact cleaning before HRV/DFA-a1 analysis)`. | Raw `rrIntervalsMs` numeric array (10k–25k values). |

#### 17.1.1 Standing / Recovery Lap Aggregation Rule (`[LAPS]`)
Every lap $k \in \{1, \dots, K\}$ in `[LAPS]` owns records strictly via §10.4.1 half-open raw distance bounds ($d_{\text{start},k} \le d_{\text{raw},i} < d_{\text{end},k}$, closed $\le d_{\text{end},K}$ on lap $K$):
- **`elapsed_s`**: Wall-clock span of lap $k$ (`round(last.rawElapsedSec - first.rawElapsedSec + 1)`, or `RawLap.totalElapsedTimeSec` when `lapSource == fitOriginal` and indices align 1:1).
- **`timer_s`**: Sum of active running seconds (`isRunningActive == true`, capped $\Delta t_i \in [0, 5]\text{ s}$) inside lap $k$.
- **`pause_s`**: `max(0, elapsed_s - timer_s)`.
- **`asc_m` / `desc_m`**: Sum of positive / negative consecutive `altitudeM` deltas strictly within lap $k$ (matching §10.4.2; rounded to integer `m`).
- **Active vs. Non-Running Lap Averages**:
  - When lap $k$ has $\ge 1$ `isRunningActive == true` sample: compute `v_avg_ms`, `v_max_ms`, `hr_avg`, `hr_max`, `cad_avg`, `cad_max`, `pwr_avg`, `pwr_max`, `gct_avg`, `vo_avg`, `bal_l`, `sl_cm` over lap $k$'s `isRunningActive == true` Stage-1-masked samples.
  - When lap $k$ has **`0` active running samples** (e.g., a standing or walking recovery rest lap): still compute `v_avg_ms`, `v_max_ms`, `hr_avg`, and `hr_max` across **all** Stage-1-masked samples in lap $k$ (preserving **Heart Rate Recovery [HRR]**!), while emitting empty cells (`""`) for running-only biomechanics (`cad`, `pwr`, `gct`, `vo`, `bal_l`, `sl_cm`).
- **`trigger` & `wkt_step`**: When `lapSource == fitOriginal` and `editableLaps.length == rawActivity.laps.length`, decode `rawLap.lapTrigger` (`0=manual`, `1=time`, `2=distance`, `3=pos_start`, `4=pos_lap`, `5=pos_waypoint`, `6=pos_marked`, `7=session_end`, `8=fitness_equip`, else `other`) and `wkt_step = rawLap.wktStepIndex`; when `lapSource == auto1Km`, emit `trigger = auto_1km` and empty `wkt_step`; when `lapSource == custom`, emit `trigger = custom` and empty `wkt_step`.
- **`run_type` Provenance**: Emit `{shortCode}(auto)` or `{shortCode}(man)` using Sprint 13's `effectiveRunType` for lap $k$ (English short codes: `CR`, `CL`, `LL`, `RM`, `CV`, `INT`).

---

### 17.2 Stage-1 Sentinel Hygiene, Adaptive Binning & Dual-Mode Export Rules

#### 17.2.1 Stage-1 Sentinel & Physical Bounds Masking (Shared by Both Modes)
Apply identical physiological bounds masking (§1.3 / `SignalCleaner` Stage 1) to `rawActivity.records` before export:

| Stream | Valid Physical Range | Out-of-Bounds / FIT Sentinel Action |
| :--- | :--- | :--- |
| `speedMs` | $[0.0,\; 12.0]\text{ m/s}$ | Mask to `null` (empty CSV cell `""`) |
| `heartRateBpm` | $[35.0,\; 230.0]\text{ bpm}$ | Mask to `null` (`""`) |
| `cadenceSpm` | $[110.0,\; 240.0]\text{ spm}$ | Mask to `null` (`""`) |
| `powerWatts` | $[0.0,\; 1000.0]\text{ W}$ | Mask to `null` (`""`) |
| `stanceTimeMs` | $[120.0,\; 450.0]\text{ ms}$ | Mask to `null` (`""`) |
| `verticalOscillationMm` | $[30.0,\; 180.0]\text{ mm}$ | Mask to `null` (`""`) |
| `stanceTimeBalancePercent` | $[40.0,\; 60.0]\text{ \%L}$ | Mask to `null` (`""`) |
| `stepLengthMm` | $[400.0,\; 2500.0]\text{ mm}$ (`40..250 cm`) | Mask to `null` (`""`) |

- **Zero Coercion**: Masked values are ALWAYS emitted as empty CSV cells (`""`), **never** as `0`, `null`, or `N/A`.
- **Stage-2 Active Gate (`isRunningActive`)**: Reuse `SignalCleaner` Stage 2 verbatim ($v \ge 1.80\text{ m/s}$, $\text{cadence} \ge 135\text{ spm}$ when present, `activityType != 6`, plus 3 s pause-edge trim around $v < 0.5\text{ m/s}$ or $\Delta t > 3.0\text{ s}$).
- **No Synthetic Smoothing / No Gap Interpolation in Full 1 Hz Mode**: In **Full 1 Hz Mode (`.txt`)**, emit strictly Stage-1-masked original records (zero micro-gap interpolation, zero rolling smoothing) accompanied by `act` (`1` = `isRunningActive`, `0` = pause/stop/walk).

#### 17.2.2 Mode A — Primary Compact Prompt Export (`Copy Compact Prompt`)
Exposes a 4-option quick resolution selector: **`Auto` (Default)** | **`10s`** | **`30s`** | **`Laps Only`**.

1. **Deterministic `Auto` Bin-Width Table ($W_{\text{base}}$)**:
   Let $T_{\text{active,min}} = T_{\text{raw,active}} / 60.0$ be total active running minutes across all laps `1..K`:

   | Total Active Duration ($T_{\text{active,min}}$) | Base Bin Width ($W_{\text{base}}$) | Expected Bin Count | Target Token Budget |
   | :--- | :---: | :---: | :---: |
   | $T_{\text{active,min}} \le 30.0\text{ min}$ | **`5 s`** | $\le 360$ rows | $\sim 4\text{k}–7\text{k}$ tokens |
   | $30.0 < T_{\text{active,min}} \le 60.0\text{ min}$ | **`10 s`** | $180–360$ rows | $\sim 5\text{k}–8\text{k}$ tokens |
   | $60.0 < T_{\text{active,min}} \le 105.0\text{ min}$ | **`15 s`** | $240–420$ rows | $\sim 6\text{k}–10\text{k}$ tokens |
   | $105.0 < T_{\text{active,min}} \le 180.0\text{ min}$ | **`20 s`** | $315–540$ rows | $\sim 8\text{k}–12\text{k}$ tokens |
   | $T_{\text{active,min}} > 180.0\text{ min}$ | **`30 s`** | $\ge 360$ rows | $\sim 8\text{k}–13\text{k}$ tokens |

   - **Short-Interval Fidelity Guard (in `Auto` mode only)**: For any lap $k$ with `phase ∈ {active, interval}` and `elapsed_s <= 180 s`, clamp that lap's bin width to $W_k = \min(W_{\text{base}}, 10\text{ s})$ so short track repeats or hill reps inside longer runs retain high temporal fidelity. For all other laps, $W_k = W_{\text{base}}$.
   - **Fixed Override Options**:
     - `10s` $\implies W_k = 10\text{ s}$ for all laps.
     - `30s` $\implies W_k = 30\text{ s}$ for all laps.
     - `Laps Only` $\implies$ Omit `[TELEMETRY]` block completely; export `[INSTRUCTIONS]`, `[CONTEXT]`, `[SENSOR_CAVEATS]`, `[WORKOUT_PLAN]` (if present), and `[LAPS]` ($\sim 1.5\text{k}–2.5\text{k}$ tokens).

2. **Lap-Boundary-Aligned Anti-Aliased Block Averaging Algorithm**:
   - Process laps sequentially $k = 1 \dots K$. **Bins NEVER span across a lap boundary.**
   - Within lap $k$, iterate chronologically through its owned records. Start a new bin when the current bin is empty or when `(r.rawElapsedSec - binFirst.rawElapsedSec) >= W_k`.
   - **Tail-Sliver Merge Guard**: If the last bin of lap $k$ has wall-clock span $< \max(3.0\text{ s},\; W_k / 3.0)$ and lap $k$ already has $\ge 1$ preceding bin, merge the trailing sliver's records into that preceding bin.
   - **Bin Output Fields**:
     - `lap`: `k`
     - `t_s`: `round(binLast.rawElapsedSec)` (cumulative wall-clock elapsed seconds at bin end)
     - `dt_s`: `max(1, round(binLast.rawElapsedSec - prevBinEndElapsedSec))` (for the very first bin of the activity, `max(1, round(binLast.rawElapsedSec - binFirst.rawElapsedSec + 1))`)
     - `dist_m`: `round(binLast.distanceM)` (cumulative raw distance at bin end)
     - `alt_m`: arithmetic mean of non-null `altitudeM` in bin (1 decimal)
     - `pause_s`: sum of wall-clock seconds in the bin where `isRunningActive == false` plus any inter-record watch-pause gap $(\Delta t_i - 1.0)$ when $\Delta t_i > 3.0\text{ s}$, rounded and clamped to `[0, dt_s]`.
     - **Active-Only Sensor Means** (`v_ms`, `hr_bpm`, `cad_spm`, `pwr_w`, `gct_ms`, `vo_mm`, `bal_l`, `sl_cm`):
       - If the bin contains $\ge 1$ `isRunningActive == true` record: arithmetic mean over the bin's `isRunningActive == true` non-null masked records.
       - If the bin contains **`0` active running records** (pure pause/standing/walking bin): emit `v_ms` (mean raw speed over all bin records) and `hr_bpm` (mean non-null HR over all bin records to preserve HRR), and emit empty cells (`""`) for `cad_spm`, `pwr_w`, `gct_ms`, `vo_mm`, `bal_l`, `sl_cm`.

#### 17.2.3 Mode B — Secondary Full 1 Hz Package (`Download Full 1 Hz (.txt)`)
- Generates a UTF-8 `.txt` file named `{sanitizedBaseName}_llm_1hz_prompt.txt` containing the exact same `[INSTRUCTIONS]`, `[CONTEXT]`, `[SENSOR_CAVEATS]`, `[WORKOUT_PLAN]`, and `[LAPS]` blocks, followed by `[TELEMETRY]` at full native 1 Hz resolution (every record $i = 0 \dots N-1$, Stage-1 masked, zero smoothing/interpolation) with `act` (`1`/`0`) replacing `dt_s` and `pause_s`.
- Designed specifically for uploading/attaching to LLM environments with **Python / Code Interpreter** sandboxes (avoiding browser clipboard / chat input token limits).

#### 17.2.4 Live Token Budget Estimator
For UI transparency, display an estimated token count before copying:
$$\widehat{\text{Tokens}} = \left\lceil \frac{\text{promptText.length}}{3.6} \right\rceil$$
*(Empirical calibration factor `3.6 chars/token` accounts for dense numeric CSV punctuation/digits, which tokenize slightly denser than English prose `~4.0 chars/token`.)*

---

### 17.3 Standard Readable Physical Units, Rounding & Dynamic Column Omission

CSV headers and unit legends are **always emitted in compact English** (regardless of `IT`/`EN` UI locale) to maximize token compactness and Python parsing reliability across all LLMs.

| CSV Column | Physical Unit | Rounding / Format | Applicable Scope | Dynamic Omission Rule |
| :--- | :--- | :--- | :--- | :--- |
| `lap` | index (`1..K`) | integer | Laps, Compact, 1 Hz | Always present |
| `t_s` | elapsed seconds (`s`) | integer | Compact, 1 Hz | Always present |
| `dt_s` | bin duration (`s`) | integer | Compact only | Always present (Compact) |
| `dist_m` | meters (`m`) | integer | Laps (`dist_m`, `start_m`), Compact, 1 Hz | Always present |
| `v_ms` | velocity (`m/s`) | 2 decimals (`3.21`) | Laps (`v_avg_ms`, `v_max_ms`), Compact, 1 Hz | Always present |
| `alt_m` | altitude (`m`) | 1 decimal (`142.4`) | Compact, 1 Hz (Laps use integer `asc_m`/`desc_m`) | Omit if `!streams.hasAltitude` or all-null |
| `hr_bpm` | heart rate (`bpm`) | integer (`154`) | Laps (`hr_avg`, `hr_max`), Compact, 1 Hz | Omit if all-null |
| `cad_spm` | cadence (`spm`, both feet) | integer (`178`) | Laps (`cad_avg`, `cad_max`), Compact, 1 Hz | Omit if all-null |
| `pwr_w` | running power (`W`) | integer (`396`) | Laps (`pwr_avg`, `pwr_max`), Compact, 1 Hz | Omit if all-null |
| `gct_ms` | ground contact time (`ms`) | integer (`260`) | Laps (`gct_avg`), Compact, 1 Hz | Omit if all-null |
| `vo_mm` | vertical oscillation (`mm`) | integer (`74`) | Laps (`vo_avg`), Compact, 1 Hz | Omit if all-null |
| `bal_l` | L/R GCT balance (`% Left`) | 1 decimal (`49.3`) | Laps (`bal_l`), Compact, 1 Hz | Omit if all-null |
| `sl_cm` | step length (`cm` = `mm / 10`) | integer (`107`) | Laps (`sl_cm`), Compact, 1 Hz | Omit if all-null |
| `pause_s` | paused/non-running time (`s`) | integer (`0..dt_s`) | Laps, Compact only | Omit from `[TELEMETRY]` if `0` across ALL bins (note `total_pause_s: 0` in `[CONTEXT]`) |
| `act` | running-active flag (`1`/`0`) | `1` or `0` | Full 1 Hz only | Always present (1 Hz) |
| `wkt_step` | FIT workout step index | integer | Laps only | Omit if all-null |

---

### 17.4 Hardware Provenance, Privacy Redaction & Automatic Sensor Caveat Rules

#### 17.4.1 Mandatory Privacy Redaction Invariant
Before serializing any text, the export engine MUST strip:
1. All GPS coordinates (`latitudeDeg`, `longitudeDeg`, `minLatDeg`/`maxLatDeg`/`minLonDeg`/`maxLonDeg`).
2. All athlete names and IDs (`RunnerProfile.name`, `RunnerProfile.id`).
3. All device hardware identifiers (`serialNumber`, `macAddressHex`, `antDeviceNumber`, `fileId.serialNumber`, `pairedSensors.serialNumber/macAddressHex`).
4. Any directory path components from `fileName` (basename only).

#### 17.4.2 Deterministic `altitude_source` & `power_source` Classification
- **`altitude_source`**:
  - `!streams.hasAltitude` $\implies$ `none`
  - `sourceFormat == fit && !primaryRecorder.isSmartphone && primaryRecorder.manufacturerId == 1` $\implies$ `barometric`
  - Otherwise $\implies$ `gps_or_unverified`
- **`power_source`**:
  - `!streams.hasPower` $\implies$ `none`
  - `detectedHardware.isStrydPower` $\implies$ `Stryd Footpod`
  - `primaryRecorder.manufacturerId == 1` $\implies$ `Garmin Native (wrist/RD-pod model)`
  - Otherwise $\implies$ `External / Native (non-Stryd)`

#### 17.4.3 Automatic Sensor & Profile Caveat Trigger Matrix
Emit **only** caveats whose trigger condition evaluates to `true` (keeping `[SENSOR_CAVEATS]` concise and high-signal). Render caveats in the active prompt locale (`EN` or `IT`):

| Caveat ID | Deterministic Trigger Condition | Clinical / Telemetry Warning Conveyed to Target LLM |
| :--- | :--- | :--- |
| `CAVEAT_HR_OPTICAL` | `streams.hasHeartRate && (hrSourceType == opticalWrist || hrSourceType == unspecified)` | HR is optical wrist PPG (or unverified source): susceptible to **cadence lock** (~170–185 bpm plateaus), cold vasoconstriction dropouts, and 10–20 s lag on short intervals. |
| `CAVEAT_RD_TIER1_PELVIC` | `streams.hasRunningDynamics && inferredPlacementTier == tier1PelvicCoM` | Running Dynamics measured at Pelvic CoM (Gold Standard RD Pod). Note: off-center clip placement on loose shorts can introduce a static L/R GCT balance offset. |
| `CAVEAT_RD_TIER2_CHEST` | `streams.hasRunningDynamics && inferredPlacementTier == tier2ThoracicStrap` | Running Dynamics measured via Thoracic Chest Strap (High Confidence). Vertical Oscillation typically reads ~0.5–1.0 cm higher than Pelvic CoM due to torso pitch. |
| `CAVEAT_RD_TIER3_FOOTPOD` | `streams.hasRunningDynamics && inferredPlacementTier == tier3Footpod` | Footpod sensor (e.g., Stryd): high pace/distance/power/GCT precision; single-foot mounting provides no bilateral L/R GCT balance. |
| `CAVEAT_RD_TIER4_WRIST` | `streams.hasRunningDynamics && (inferredPlacementTier == tier4WristOnly || placementConfidence == assumedUnknownFallback)` | Running Dynamics estimated from wrist arm-swing (or unverified placement): lower GCT/VO precision, no L/R balance, sensitive to watch checks or holding bottles/gels. |
| `CAVEAT_NO_RD` | `!streams.hasRunningDynamics` | Running Dynamics channels (GCT, VO, L/R Balance) are absent in this file. Do NOT infer or fabricate them. |
| `CAVEAT_POWER_GARMIN` | `streams.hasPower && !isStrydPower && primaryRecorder.manufacturerId == 1` | Running Power is **Garmin Native** (reads ~15–25% higher than Stryd/cycling watts). Do NOT benchmark raw W or W/kg against Stryd norms. |
| `CAVEAT_ALT_GPS` | `altitude_source == gps_or_unverified` | Altitude is GPS-derived (or unverified barometer): micro-grade variations and cumulative ascent/descent carry elevated noise. |
| `CAVEAT_TCX_SPEED` | `sourceFormat == tcx` | Source is `.tcx`: speed is GPS-differentiated (higher short-window jitter) and ANT+/BLE sensor metadata & Running Dynamics are absent. |
| `CAVEAT_INDOOR_NO_GPS` | `!gpsTrackQuality.hasValidGpsTrack` | No valid outdoor GPS track detected (indoor/treadmill or GPS-off): speed/distance rely on inertial calibration, and treadmill belt mechanics alter GCT/VO/stiffness. |
| `CAVEAT_TEMP_WRIST` | At least one raw record has non-null `temperatureCelsius` | Device temperature is from a wrist-worn thermistor biased **+5 °C to +12 °C above true ambient air temperature** due to skin heat. Never diagnose heat stress from device temperature alone. |
| `CAVEAT_PROFILE_DEFAULT` | `profile.id == 'default-runner'` | Athlete profile uses the default placeholder ID (`default-runner`): confirm actual weight, height, and HR/pace thresholds in Phase 1 before relying on mass/zone-dependent math. |
| `CAVEAT_WEIGHT_MISMATCH` | `rawActivity.userProfile?.weightKg != null && (profile.weightKg - rawActivity.userProfile!.weightKg!).abs() >= 2.0` | Configured profile weight (`{profileKg} kg`) differs from FIT file user profile weight (`{fitKg} kg`); confirm true body mass in Phase 1. |
| `CAVEAT_LEG_UNMEASURED` | `profile.explicitLegLengthCm == null || profile.explicitLegLengthCm! <= 0` | Standing leg length ($L_0$) is not explicitly measured; if computing Morin (2005) spring-mass leg stiffness, use Winter's anthropometric estimate $L_0 = 0.530 \times H$ and state it as an estimate. |

---

### 17.5 Bilingual (`en` / `it`) 2-Phase Interactive Coaching Prompt Architecture

Every exported prompt follows a deterministic 6-section envelope:
```text
[INSTRUCTIONS]
[CONTEXT]
[SENSOR_CAVEATS]
[WORKOUT_PLAN]   <-- omitted if no workout / workout steps exist
[LAPS]
[TELEMETRY]      <-- omitted in Laps Only mode
```

#### 17.5.1 Canonical English `[INSTRUCTIONS]` Block (`AppLocale.en`)
```text
[INSTRUCTIONS]
ROLE: Act as an expert Exercise Physiologist, Running Biomechanics Specialist, and Endurance Running Coach.
OUTPUT LANGUAGE: Write ALL responses strictly in English.

DATA INTEGRITY: The dataset below contains ONLY raw/Stage-1-cleaned physical telemetry, lap structure, workout targets (if present), athlete parameters, and hardware provenance. Zero pre-computed biomechanical scores or verdicts are included so your analysis remains 100% independent.

MANDATORY 2-PHASE PROTOCOL:
- PHASE 1 (INTAKE GATE — DO NOT ANALYZE YET):
  1. Silently inspect all [CONTEXT], [SENSOR_CAVEATS], [WORKOUT_PLAN], [LAPS], and [TELEMETRY] data first.
  2. DO NOT produce the run analysis yet.
  3. Ask ONE concise, numbered list of AT MOST 6 to 8 high-leverage, targeted questions covering ONLY external context missing from the file and relevant to this specific run:
     - Session goal / training block / target race & date;
     - Overall RPE (1–10) and primary limiter (cardiovascular/breathing vs. muscular/legs);
     - Real ambient weather (air temperature, humidity, wind), running surface, road camber, and course geometry;
     - Footwear model & category (e.g., carbon-plated supershoe vs. daily trainer vs. trail) and wear state;
     - Pre-run readiness (sleep quality, accumulated training load/fatigue);
     - In-run fueling & hydration (carbs/h, fluids, electrolytes — ask especially if duration > 60 min);
     - Any pain, tightness, unilateral injury history, or intentional form cue practiced;
     - Any specific anomalies observed in the data (e.g., long pauses, pace/HR drops, or unverified profile values).
  4. Explicitly tell the runner they may answer briefly and skip any question they do not know. Cap intake to ONE question round unless the runner raises a critical injury/medical concern.

- PHASE 2 (DEEP ANALYSIS — ONLY AFTER THE RUNNER REPLIES):
  1. COMPUTATION RULE: If you have access to Python / Code Execution, parse the CSV tables programmatically to compute exact derived physiological and biomechanical metrics (e.g., Grade-Adjusted Pace, Morin 2005 vertical & leg spring stiffness, aerobic decoupling Pa:Hr / Pw:Hr, speed/grade-stratified mechanics, iso-pace early-vs-late fatigue drift, HR recovery on rest laps). If you do NOT have code execution, NEVER fabricate fake decimal precision—rely strictly on verifiable lap-to-lap and time-series patterns.
  2. SENSOR HONESTY: Strictly respect every caveat in [SENSOR_CAVEATS] and NEVER invent, estimate, or comment on metrics listed in unavailable_streams.
  3. DELIVERABLE STRUCTURE:
     a) Executive Summary & Goal/Workout Compliance;
     b) Pacing, Topography & Cardiovascular/Metabolic Response (HR kinetics, cardiac drift, HRR if intervals);
     c) Running Biomechanics & Neuromuscular Fatigue Evolution (contextualized by speed, grade, shoes, and sensor tier);
     d) Actionable Coaching Plan: Key Strengths + Top 2–3 Root-Cause Weaknesses with (1) Plain-language diagnosis, (2) In-run mental cues, and (3) Targeted drills, strength, or training adjustments.
```

#### 17.5.2 Canonical Italian `[INSTRUCTIONS]` Block (`AppLocale.it`)
```text
[INSTRUCTIONS]
RUOLO: Agisci come Fisiologo dell'Esercizio, Specialista in Biomeccanica della Corsa e Running Coach di livello avanzato.
LINGUA DI OUTPUT: Scrivi TUTTE le risposte rigorosamente in italiano.

INTEGRITÀ DEI DATI: Il dataset sottostante contiene ESCLUSIVAMENTE telemetria fisica grezza/ripulita (Stage 1), struttura dei lap, obiettivi dell'allenamento (se presenti), profilo atleta e provenienza hardware. Non è incluso alcun punteggio o verdetto biomeccanico pre-calcolato, affinché la tua analisi sia indipendente al 100%.

PROTOCOLLO OBBLIGATORIO IN 2 FASI:
- FASE 1 (RACCOLTA CONTESTO — NON ESEGUIRE ANCORA L'ANALISI):
  1. Analizza silenziosamente tutti i blocchi [CONTEXT], [SENSOR_CAVEATS], [WORKOUT_PLAN], [LAPS] e [TELEMETRY].
  2. NON fornire ancora l'analisi della corsa.
  3. Poni UN SOLO elenco numerato e conciso di MASSIMO 6–8 domande mirate ad alto impatto, riguardanti ESCLUSIVAMENTE il contesto esterno non presente nel file e rilevante per questa specifica sessione:
     - Obiettivo della seduta / blocco di allenamento / gara target e data;
     - RPE complessivo (1–10) e fattore limitante principale (respiro/cardio vs. fatica muscolare/gambe);
     - Meteo reale (temperatura aria, umidità, vento), fondo/superficie, pendenza laterale della strada (camber) e tipologia di percorso;
     - Modello e categoria di scarpe (es. piastra in carbonio vs. daily trainer vs. trail) e stato di usura;
     - Stato di recupero pre-corsa (qualità del sonno, carico settimanale/fatica accumulata);
     - Integrazione e idratazione in corsa (carboidrati/ora, liquidi, elettroliti — chiedi soprattutto se durata > 60 min);
     - Eventuali dolori, fastidi, storico infortuni monolaterali o accorgimenti tecnici provati intenzionalmente;
     - Eventuali anomalie specifiche osservate nei dati (es. pause prolungate, cali improvvisi di passo/FC o dati profilo da confermare).
  4. Specifica chiaramente all'atleta che può rispondere in modo sintetico e saltare qualsiasi domanda di cui non conosce la risposta. Limita la raccolta a UN SOLO turno di domande, salvo emergano criticità fisiche/infortuni rilevanti.

- FASE 2 (ANALISI APPROFONDITA — SOLO DOPO LA RISPOSTA DELL'ATLETA):
  1. REGOLA DI CALCOLO: Se disponi di un ambiente Python / Code Execution, analizza programmaticamente le tabelle CSV per calcolare con esattezza le metriche fisiologiche e biomeccaniche derivate (es. Passo Aggiustato per Pendenza/GAP, rigidezza verticale e della gamba secondo Morin 2005, deriva/disaccoppiamento aerobico Pa:Hr e Pw:Hr, meccanica stratificata per velocità/pendenza, deriva da fatica inizio-vs-fine a parità di passo, recupero FC nei lap di recupero). Se NON disponi di esecuzione codice, NON inventare falsi decimali: basati rigorosamente su trend verificabili lap-per-lap e serie temporali.
  2. ONESTÀ SENSORIALE: Rispetta rigorosamente tutte le avvertenze in [SENSOR_CAVEATS] e NON inventare o commentare mai metriche elencate in unavailable_streams.
  3. STRUTTURA DELL'ANALISI:
     a) Sintesi Esecutiva e Aderenza all'Obiettivo / Allenamento;
     b) Gestione del Passo, Altimetria e Risposta Cardiovascolare/Metabolica (cinetica FC, deriva cardiaca, recupero FC se ripetute);
     c) Biomeccanica della Corsa ed Evoluzione della Fatica Neuromuscolare (contestualizzata per velocità, pendenza, scarpe e tipologia sensori);
     d) Piano di Coaching Operativo: Punti di Forza + Principali 2–3 Aree di Miglioramento con (1) Diagnosi chiara, (2) Cue mentali applicabili in corsa e (3) Esercizi tecnici, forza o aggiustamenti di allenamento mirati.
```

---

### 17.6 Pre-Demo Domain Validation Criteria (`DREV-14`) & Bilingual UI Glossary

#### 17.6.1 Mandatory Tri-Fixture & Guardrail Validation Checklist (`DREV-14`)
Before `APPROVED_FOR_DEMO`, `DREV-14` will audit:
1. **100% Sprint 1–13 Analytical Invariance**: Zero modifications to any biomechanical, physiological, scoring, or chart equation (`24915433799.zip` = `84/100`, `25271317917.zip` Active-Only = `71/100`, `25136401457.zip` TCX = `83/100`).
2. **Zero-Derived-Data Leak Audit**: Programmatic assertion across all generated prompts confirms **zero** presence of RunAnalyzer or Firstbeat derived outputs (`Health Score`, `BFDI`, `ORI`, `k_leg`, `k_vert`, `GAP`, `Pa:Hr`, `Pw:Hr`, `Training Effect`, `Normalized Power`, `Calories`, `Vertical Ratio`, `Duty Factor`, `Flight Time`, `Coaching Prescription`).
3. **Zero-Privacy-Leak Audit**: Programmatic assertion confirms **zero** GPS lat/lon coordinates, **zero** serial numbers (`3467387796`, `3630688735`, `3391373735`), **zero** BLE MAC addresses (`9D:A8:4B:84:75:C9`), **zero** ANT device numbers, and **zero** athlete profile names (`Default Runner`).
4. **Tri-Fixture Telemetry Verification**:
   - **`test/fixtures/24915433799.zip`** (`28.90 km`, `29` laps, `150.2 min` active, `382 s` paused):
     - Compact `Auto` selects `20 s` bins (~450–480 rows, ~8k–12k estimated tokens); exports all `29` laps; triggers `CAVEAT_RD_TIER1_PELVIC`, `CAVEAT_POWER_GARMIN`, `CAVEAT_PROFILE_DEFAULT` (and `CAVEAT_TEMP_WRIST` when temperature records exist); `pause_s` truthfully captures stops.
     - Full 1 Hz `.txt` exports all `9,068` rows with Stage-1 masking and `act` (`1`/`0`).
   - **`test/fixtures/25271317917.zip`** (`4x1600m Threshold`, `Active`-Only UI filter AND `All Laps` UI filter):
     - **Both** views export **all `10` laps** (preserving Warm-Up `L1`, Rest HRR `L3/L5/L7`, Cool-Down `L9/L10`), while `ui_inc` truthfully reflects `1`/`0` for the current dashboard filter (`4` ones in `Active`-Only vs `10` ones in `All Laps`).
     - `[WORKOUT_PLAN]` exports `4x1600m Threshold` steps; Compact `Auto` selects `10 s` bins (~350–380 rows); `run_type` reflects Sprint 13 `CL`/`CV`/`CR` tags with `(auto)`/`(man)` provenance.
   - **`test/fixtures/25136401457.zip`** (`TCX`, `10.08 km`, `27` laps, No RD, No Power):
     - Compact `Auto` selects `10 s` bins (~315 rows); dynamically omits `pwr_w`, `gct_ms`, `vo_mm`, `bal_l`, `sl_cm` from `[LAPS]` and `[TELEMETRY]` headers; lists absent channels in `unavailable_streams`; triggers `CAVEAT_NO_RD`, `CAVEAT_TCX_SPEED`, `CAVEAT_ALT_GPS`, and `CAVEAT_HR_OPTICAL`.
5. **UI Placement & Bilingual Verification (`1440 px` Desktop & `375 px` Mobile)**:
   - Export card renders **strictly below Tier 4** in the dashboard footer (**zero** button/link in `ActivityBanner`).
   - Resolution selector (`Auto` / `10s` / `30s` / `Laps Only`), live estimated token pill, primary **Copy Compact Prompt** CTA (with copy confirmation feedback), and secondary **Download Full 1 Hz (.txt)** CTA render cleanly with zero overflow on desktop and mobile.
   - Switching `IT` $\leftrightarrow$ `EN` switches `[INSTRUCTIONS]` and `[SENSOR_CAVEATS]` language while keeping compact English CSV column headers.

#### 17.6.2 Canonical Bilingual (`en` / `it`) Sprint 14 UI Glossary

| Localization Key | English (`en`) | Italian (`it`) |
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
| `llm_export_copied_toast` | `Prompt copied to clipboard (~{Tokens} tokens)` | `Prompt copiato negli appunti (~{Tokens} token)` |
| `llm_export_download_1hz_btn` | `Download Full 1 Hz (.txt)` | `Scarica Completo 1 Hz (.txt)` |
| `llm_export_download_1hz_hint` | `Best for attaching to ChatGPT / Claude / Gemini Code Interpreter` | `Ideale da allegare a ChatGPT / Claude / Gemini con Code Interpreter` |
| `llm_export_privacy_badge` | `Privacy-Safe (No GPS coords, IDs, or name)` | `Privacy-Safe (Senza coordinate GPS, ID o nome)` |
| `llm_export_zero_derived_badge` | `Zero Derived Metrics` | `Zero Dati Derivati` |


---

## 18. Sprint 15 (v1.14) — Smart Lap Division (Single-Lap Blank Canvas & Macro-Slope Auto-Lapping), Universal Terrain Slope Tags & Hip-Driven vs. Leg-Driven Running Propulsion Analysis

Sprint 15 introduces two high-value analytical capabilities requested for deep topographic and mechanical inspection:
1. **Smart Lap Division Buttons** inside the Lap, Phase & Map Editor Modal: **Clear All Laps (Single Lap / Blank Canvas)** and **1-Click Auto-Split by Terrain Grade** (distance-domain macro-slope segmentation with hysteresis), paired with universal font-safe **Terrain Slope Tags** (`Climb` / `Flat` / `Descent`).
2. **Hip-Driven vs. Leg-Driven Running Propulsion Analysis ("Corsa d'Anca" vs. "Corsa di Gamba")**: a transparent, speed-, anthropometry-, and grade-compensated biomechanical likelihood model (`Hip % / Leg %`, summing to `100%`) surfaced across **Tier 3 (New Chart 8)**, **Tier 2 Chart 1 (15th Track Chip — 30 s rolling)**, and **Tier 4 (`HIP/LEG` column)**, while enforcing **100% Sprint 1–14 Tier 1 Biomechanical Health Score and Virtual Running Coach invariance**.

---

### 18.1 Feature 1A — Single Lap ("Blank Canvas") Collapse Specification

Inside the Lap, Phase & Map Editor Modal (`LapEditorService`), the **"Clear All Laps" / "Single Lap"** action collapses any existing lap partition $\mathcal{L} = \{E_1, \dots, E_N\}$ into a single full-run lap so the athlete can build a custom partition from scratch using splits and pin drags.

1. **Deterministic Output**:
   - Emit exactly `1` `EditableLap` spanning:
     $$d_{\text{start},1} = 0.0\text{ m}, \qquad d_{\text{end},1} = D_{\text{raw,total}}$$
   - **Metadata**:
     - `lapIndex = 1`
     - `phase = LapPhase.unstructured`
     - `isIncluded = true` (strictly enforces §10.8.1 non-empty active selection invariant)
     - `manualRunType = null` (`Auto` — triggers clean run-type auto-detection)
     - `lapSource = LapSource.custom`
2. **Invariants & Draft Safety**:
   - **Total Distance Conservation**: $D_1 = d_{\text{end},1} - d_{\text{start},1} \equiv D_{\text{raw,total}}$ (`±0.01 m`).
   - **Atomic Draft Isolation (§13.2.3)**: Mutates **only** the local modal draft; reversible via **Cancel** or **FIT Laps** / **Auto 1 km** with zero dashboard recalculation until **Apply Changes**.
   - **Idempotence**: If the draft already has `N == 1` lap spanning `[0.0, D_raw_total]` with `LapPhase.unstructured`, clicking the button is a clean no-op (or remains disabled with subtle tooltip `"Already a single lap"`).

---

### 18.2 Feature 1B — Distance-Domain Macro-Slope Auto-Lapping Algorithm & Universal Terrain Slope Classification

> [!NOTE]
> **Superseded in Sprint 16 (§19)**: The Sprint 15 local-derivative `±2.0% / ±1.0%` Schmitt-trigger FSM (`W = 100 m`) and 3-tier `±1.5%` terrain classifier below have been **superseded by Section 19 (`TP-PLA` Topographic-Persistence & Piecewise-Linear Auto-Lapping, Contextual `Macro`/`Balanced`/`Detailed` Presets, and 5-Tier Dual-Criteria `LapTerrainCategory`)**. §18.2 is retained solely for historical audit traceability.

#### 18.2.1 Distance-Domain Macro-Grade Extraction ($g_{\text{macro}}(d)$)

Naive slope splitting on Stage 3 `gradePercent` (`30 m` window) fragments rolling road courses on minor curb ramps, highway overpasses, and barometric quantization blips. Execute macro-slope segmentation strictly in the **distance domain** over `fullCleaned`:

1. **Clean Elevation-Distance Profile ($\mathcal{E}$)**:
   - Extract all records $r_i \in \texttt{fullCleaned}$ where `r_i.altitudeM != null && r_i.altitudeM!.isFinite && r_i.distanceM.isFinite`.
   - Collapse consecutive records sharing identical `distanceM` (`|d_m - d_{m-1}| < 1e-6`) by retaining the arithmetic mean of their `altitudeM`, yielding a strictly increasing distance sequence $\mathcal{E} = \{(d_0, z_0), (d_1, z_1), \dots, (d_{M-1}, z_{M-1})\}$.
   - Define the piecewise-linear altitude interpolator $\hat{z}(d)$ on $\mathcal{E}$, clamped flat at the endpoints ($\hat{z}(d) = z_0$ for $d \le d_0$; $\hat{z}(d) = z_{M-1}$ for $d \ge d_{M-1}$).
2. **Uniform Spatial Resampling Grid (`10.0 m` Step) & `W = 100.0 m` Centered Window**:
   - Let $D_{\text{total}} = D_{\text{raw,total}}$. Construct uniform spatial sample nodes $d_j = \min(j \cdot 10.0,\; D_{\text{total}})$ for $j = 0, 1, \dots, J = \lceil D_{\text{total}} / 10.0 \rceil$ (sampling in distance makes the filter 100% invariant to pace slowdowns, stops, or variable GPS recording intervals).
   - At each node $d_j$, compute the centered spatial macro-slope with half-window $h = W / 2 = 50.0\text{ m}$:
     $$d_L = \max(0.0,\; d_j - 50.0), \qquad d_R = \min(D_{\text{total}},\; d_j + 50.0)$$
     $$g_{\text{macro}}(d_j) = \begin{cases} \text{clamp}\!\left(\dfrac{\hat{z}(d_R) - \hat{z}(d_L)}{d_R - d_L} \times 100.0,\; -30.0,\; +30.0\right) & \text{if } (d_R - d_L) \ge 20.0\text{ m} \\ 0.0 & \text{otherwise} \end{cases}$$

#### 18.2.2 3-State Schmitt-Trigger Hysteresis FSM (`Balanced` Single Smart Default)

Define `enum _SlopeState { climb, flat, descent }`. Anchored to §11.3.2 Minetti physiological bands (`Flat = [-1.5%, +1.5%]`), classify the grid sequentially with hysteresis deadband (`±2.0%` entry, `±1.0%` exit):

1. **Initial State ($j = 0$)**:
   - `climb` if $g_{\text{macro}}(d_0) \ge +2.0\%$
   - `descent` if $g_{\text{macro}}(d_0) \le -2.0\%$
   - `flat` otherwise.
2. **State Transition Rules ($j = 1 \dots J$)**:
   - From **`flat`**:
     - $g_{\text{macro}}(d_j) \ge +2.0\% \implies \texttt{climb}$
     - $g_{\text{macro}}(d_j) \le -2.0\% \implies \texttt{descent}$
     - Otherwise remain `flat`.
   - From **`climb`**:
     - $g_{\text{macro}}(d_j) \le -2.0\% \implies \texttt{descent}$ *(direct crest transition)*
     - Else if $g_{\text{macro}}(d_j) \le +1.0\% \implies \texttt{flat}$
     - Otherwise remain `climb`.
   - From **`descent`**:
     - $g_{\text{macro}}(d_j) \ge +2.0\% \implies \texttt{climb}$ *(direct valley transition)*
     - Else if $g_{\text{macro}}(d_j) \ge -1.0\% \implies \texttt{flat}$
     - Otherwise remain `descent`.
3. **Run-Length Segment Construction**:
   - Convert consecutive identical state runs into contiguous half-open distance segments $S_r = (\text{state}_r,\; \text{startM}_r,\; \text{endM}_r)$ spanning `[0.0, D_total]` (placing each transition boundary at the exact node $d_j$ where the state changed; final segment ends at `D_total`).

#### 18.2.3 Deterministic 4-Pass Post-Processing Pipeline (Exact Execution Order)

Execute the following 4 passes strictly in order (merging adjacent identical states after each pass):

- **Pass 1 — Brief-Bench Bridging (`< 150.0 m`)**:
  - Repeat until no merge occurs: if an interior segment $S_i$ ($0 < i < n - 1$) satisfies $\text{state}_i == \texttt{flat}$, $(\text{endM}_i - \text{startM}_i) < 150.0\text{ m}$, **AND** $\text{state}_{i-1} == \text{state}_{i+1}$ (both `climb` or both `descent`), merge $S_{i-1}, S_i, S_{i+1}$ into a single segment of $\text{state}_{i-1}$.
- **Pass 2 — Sub-Threshold Bump Absorption (`D < 250.0 m` OR `|\Delta z_net| < 6.0 m`)**:
  - For every segment $S_i$ with $\text{state}_i \in \{\texttt{climb}, \texttt{descent}\}$, compute horizontal length $D_i = \text{endM}_i - \text{startM}_i$ and net vertical prominence $|\Delta z_{\text{net},i}| = |\hat{z}(\text{endM}_i) - \hat{z}(\text{startM}_i)|$.
  - If $D_i < 250.0\text{ m}$ **OR** $|\Delta z_{\text{net},i}| < 6.0\text{ m}$, relabel $\text{state}_i \leftarrow \texttt{flat}$.
  - Merge all consecutive identical-state segments.
- **Pass 3 — Second Brief-Bench Bridging (`< 150.0 m`)**:
  - Re-run Pass 1 once (bridges any `< 150.0 m` flat gap created when Pass 2 pruned a tiny opposite-sign dip inside a sustained hill) and merge adjacent identical states.
- **Pass 4 — Boundary Tail Sliver Merge (`< 150.0 m`) & Hard `50.0 m` `EditableLap` Floor**:
  - While segment count $n \ge 2$ and the first segment has $D_0 < 150.0\text{ m}$: absorb $S_0$ into $S_1$ (keeping $\text{state}_1$ and setting $\text{startM}_1 = 0.0$).
  - While segment count $n \ge 2$ and the last segment has $D_{n-1} < 150.0\text{ m}$: absorb $S_{n-1}$ into $S_{n-2}$ (keeping $\text{state}_{n-2}$ and setting $\text{endM}_{n-2} = D_{\text{total}}$).
  - While segment count $n \ge 2$ and any interior segment $S_i$ has $D_i < 50.0\text{ m}$: absorb $S_i$ into the longer of its two neighbors ($S_{i-1}$ on tie) and merge adjacent identical states.

#### 18.2.4 Indoor & Flat-Course Non-Destructive Guards + Lap Phase / Run-Type Rules

1. **Indoor / No-Elevation Guard**:
   - Reuse §14.1.3 `hasValidElevationStream` (`>= 2` finite non-null `altitudeM` samples).
   - When `false`: disable the **"Auto-Split by Grade"** button with bilingual tooltip `"No Elevation Data (Indoor / Treadmill)"` / `"Nessun Dato Altimetrico (Indoor / Tapis Roulant)"`.
2. **Flat-Course Guard (Non-Destructive)**:
   - Compute raw elevation range $\Delta z_{\text{raw}} = \max(\mathcal{E}_z) - \min(\mathcal{E}_z)$.
   - If $\Delta z_{\text{raw}} < 8.0\text{ m}$ **OR** the 4-pass pipeline produces $n \le 1$ segment (`0` qualifying transitions):
     - **DO NOT overwrite or collapse the current draft laps.** Preserve existing draft laps unchanged and display a clean bilingual feedback notice (`"No significant terrain grade variations detected (Flat course)"` / `"Nessuna variazione significativa di pendenza rilevata (Percorso pianeggiante)"`).
     - *(Guarantees `25271317917.zip` and `25136401457.zip` trigger the Flat-Course Guard cleanly without destroying workout or track laps.)*
3. **Output `EditableLap` Properties**:
   - Emit $n$ contiguous `EditableLap` objects spanning `[startM_r, endM_r]` with:
     - `phase = LapPhase.unstructured` (never overload `LapPhase` with terrain labels — `LapPhase` strictly governs structured workout phase filtering and work-bout durability isolation);
     - `isIncluded = true`;
     - `manualRunType = null` (`Auto`, matching §16.1.4 Split/Merge Reset Rule so Sprint 13 `detectLapRunType` classifies every terrain lap via Minetti **GAP**);
     - `lapSource = LapSource.custom`.
   - **Conservation Invariant**: $\sum_{r=1}^n (\text{endM}_r - \text{startM}_r) \equiv D_{\text{raw,total}}$ (`±0.01 m`) and every lap satisfies $D_r \ge 50.0\text{ m}$.

#### 18.2.5 Universal Lap Terrain Slope Classification (`LapTerrainCategory`) & Font-Safety Contract

Define `enum LapTerrainCategory { climb, flat, descent }` evaluated dynamically on **every** lap (whether FIT Original, Auto 1 km, Manual Custom, or Grade-Split) from `SplitSummary.avgGradePercent`:

$$\text{terrainCategory}(k) = \begin{cases} \texttt{null} & \text{if } \neg\texttt{hasValidElevationStream} \;\lor\; \bar{g}_k == \texttt{null} \\ \texttt{LapTerrainCategory.climb} & \text{if } \bar{g}_k \ge +1.5\% \\ \texttt{LapTerrainCategory.descent} & \text{if } \bar{g}_k \le -1.5\% \\ \texttt{LapTerrainCategory.flat} & \text{if } -1.5\% < \bar{g}_k < +1.5\% \end{cases}$$

*(Evaluating dynamically from $\bar{g}_k$ ensures terrain tags remain 100% truthful even after manual pin drags, splits, or merges.)*

- **Visual Palette & Mandatory Font-Safety Rule (Zero Missing-Glyph `▯` Boxes)**:
  - In **Flutter Widget UI** (Lap Editor rows/cards, Lap Inspector badges, tooltips), ALWAYS use native Material `Icon` widgets — **never** rare Unicode directional arrow characters (`↗`, `↘`, `→`):
    - `climb`: `Icons.trending_up`, Vivid Amber (`#F59E0B`), `Climb` / `Salita`
    - `flat`: `Icons.trending_flat`, Muted Slate (`#94A3B8`), `Flat` / `Piano`
    - `descent`: `Icons.trending_down`, Sky/Cyan (`#38BDF8`), `Descent` / `Discesa`
  - Inside **`CustomPainter` / `TextPainter` canvases** (where Material icon fonts are not embedded in headless Docker text fallback), use strictly verified **ASCII strings** (`+` / `=` / `-`, or localized words `Climb`/`Flat`/`Descent`, `Salita`/`Piano`/`Discesa`) — never raw Unicode arrows.

---

### 18.3 Feature 2 — Hip-Driven vs. Leg-Driven Running Propulsion Model ("Corsa d'Anca" vs. "Corsa di Gamba")

#### 18.3.1 Scientific Framing, Sensor Eligibility & Confidence Tiers

Standard `.fit` Running Dynamics sensors do **not** measure 3D hip/knee joint angles, inverse-dynamics joint moments, or surface EMG. Instead, they capture the repeatable **Center-of-Mass (CoM) & stance-phase kinematic signature** distinguishing **Hip-Driven (proximal posterior-chain horizontal propulsion)** from **Leg-Driven (anterior quadriceps/knee-extensor braking & distal vertical bounce)** running patterns.

Every chart, readout, and tooltip MUST frame the metric transparently as an **Estimated Biomechanical Propulsion Pattern Likelihood (`Hip % / Leg %`, $P_{\text{hip}} + P_{\text{leg}} = 100\%$)**, never as direct muscle EMG.

| Hardware / Telemetry Tier | Eligibility | Confidence Tier (`PropulsionConfidence`) | Behavior |
| :--- | :---: | :--- | :--- |
| **Tier 1 (Pelvic CoM RD Pod)**, **Tier 2 (Thoracic HRM-Pro/Run/Fit)**, **Tier 3 (Stryd Footpod)** with valid GCT + VO + Cadence + Speed | **Eligible** | `high` (`High Confidence`) | Full 5-factor model (4-factor renormalized if Running Power absent). |
| **Tier 4 (Wrist-Only RD)** or `assumedUnknownFallback` with valid GCT + VO + Cadence + Speed | **Eligible** | `estimatedWrist` (`Estimated — Wrist RD`) | Full model computed with explicit reduced-confidence badge/caveat. |
| **No Running Dynamics** (missing `stanceTimeMs` OR missing `verticalOscillationMm`, e.g., `25136401457.zip` TCX) | **Ineligible** | `unavailable` (`null`) | **NEVER** infer from Cadence alone. Return `null` across all surfaces (`TelemetryUnavailableCard` in Chart 8, disabled 15th chip in Chart 1, muted `—` in Tier 4). |

#### 18.3.2 Exact 5-Factor Standardized Biomechanical Equations (Grade-, Speed- & Anthropometry-Compensated)

For any evaluation unit (either an active running sample $i$ or a lap $k$'s active running aggregate `SplitSummary` with `activeRdSampleCount >= 5`), require non-null finite values for:
- Horizontal speed $v \ge 1.80\text{ m/s}$, standing leg length $L_0$ ($\text{m}$, from active `RunnerProfile.effectiveLegLengthM`), body mass $m$ ($\text{kg}$),
- Overstriding Risk Index $\text{ORI} \in [0, 100]$,
- Vertical Ratio $\text{VR}$ ($\%$) and Vertical Oscillation $\Delta y_{\text{cm}} = \Delta y_{\text{mm}} / 10.0$ ($\text{cm}$),
- Mass-normalized Leg Spring Stiffness $\tilde{k}_{\text{leg}} = k_{\text{leg}} / m$ ($\text{kN/m/kg}$),
- Ground Contact Time $t_c$ ($\text{ms}$) and Step Duty Factor $DF_{\text{step}}$ ($\%$),
- Optional: Grade-Adjusted Running Effectiveness $RE_{\text{GAP}}$ ($\text{kg/N}$) and `isStrydPower` flag,
- Terrain slope $g$ ($\%$; `0.0` when elevation unavailable).

Define the **uphill grade credit** $g_+ = \max\!\big(0.0,\; \min(g, 10.0) - 1.5\big)$ (zero on flats and downhills; activates strictly above $+1.5\%$ uphill where gravity naturally lengthens stance duration and increases glute/hip-extensor demand per Vernillo et al., 2017; clamped at $+10.0\%$).

Compute the **5 standardized signed factor scores** $s_j \in [-2.0, +2.0]$ (`+` = Hip-Driven pull, `-` = Leg-Driven pull, `0.0` = neutral):

1. **Factor 1 — Anterior Braking & Stride Compactness ($s_1$, base weight $w_1 = 0.30$)**:
   $$\text{ORI}_{\text{eff}} = \max\!\big(0.0,\; \text{ORI} - 1.5 \cdot g_+\big)$$
   $$s_1 = \text{clamp}\!\left(\frac{25.0 - \text{ORI}_{\text{eff}}}{15.0},\; -2.0,\; +2.0\right)$$
   *(Foot landing cleanly beneath the pelvis [`ORI < 25`] drives positive Hip-Driven pull; anterior reaching/braking [`ORI > 25`, e.g., downhill or fatigued overstriding] drives negative Leg-Driven pull.)*

2. **Factor 2 — Horizontal-vs-Vertical Projection Economy ($s_2$, base weight $w_2 = 0.25$)**:
   $$\text{VR}_{\text{neutral}}(v, g) = \text{clamp}\!\big(10.4 - 0.85 \cdot v - 0.12 \cdot g_+,\; 5.8,\; 9.5\big)$$
   $$s_{\text{vr}} = \frac{\text{VR}_{\text{neutral}}(v, g) - \text{VR}}{1.2}, \qquad s_{\text{vo}} = \frac{10.0 - (\Delta y_{\text{cm}} / L_0)}{1.8}$$
   $$s_2 = \text{clamp}\!\big(0.70 \cdot s_{\text{vr}} + 0.30 \cdot s_{\text{vo}},\; -2.0,\; +2.0\big)$$
   *(Low vertical ratio and compact leg-normalized vertical oscillation signal posterior-chain horizontal glide; high vertical bounce signals quad/calf vertical bounding.)*

3. **Factor 3 — Leg Spring Stiffness Elasticity ($s_3$, base weight $w_3 = 0.20$)**:
   $$\tilde{k}_{\text{neutral}}(v, g) = \text{clamp}\!\big(0.085 + 0.010 \cdot v,\; 0.105,\; 0.145\big) - 0.0025 \cdot g_+$$
   $$s_3 = \text{clamp}\!\left(\frac{\tilde{k}_{\text{leg}} - \tilde{k}_{\text{neutral}}(v, g)}{0.022},\; -2.0,\; +2.0\right)$$
   *(Stiff mid-stance spring reflects strong proximal pelvic/hip control and Achilles recoil; compliant yielding reflects knee-flexion collapse under load.)*

4. **Factor 4 — Stance Crispness & Duty Factor ($s_4$, base weight $w_4 = 0.15$)**:
   $$t_{c,\text{neutral}}(v, L_0, g) = \big(325.0 - 24.0 \cdot v\big) \cdot \sqrt{\frac{L_0}{0.85}} + 12.0 + 3.0 \cdot g_+$$
   $$DF_{\text{neutral}}(v, g) = \text{clamp}\!\big(85.5 - 3.0 \cdot v,\; 68.0,\; 79.0\big) + 0.70 \cdot g_+$$
   $$s_4 = \text{clamp}\!\left(0.60 \cdot \frac{t_{c,\text{neutral}}(v, L_0, g) - t_c}{16.0} + 0.40 \cdot \frac{DF_{\text{neutral}}(v, g) - DF_{\text{step}}}{4.5},\; -2.0,\; +2.0\right)$$
   *(Uphill grade credit $+3.0\text{ ms}/\%$ and $+0.70\%/\%$ prevents uphill stance physics from falsely penalizing climbs as Leg-Driven.)*

5. **Factor 5 — Mechanical Propulsion Effectiveness ($s_5$, base weight $w_5 = 0.10$, optional)**:
   - Computed iff $RE_{\text{GAP}} \ne \text{null}$ and finite ($RE_{\text{GAP}} > 0.1$):
     $$RE_{\text{neutral}} = \begin{cases} 0.94 & \text{if } \texttt{isStrydPower} \\ 0.73 & \text{otherwise (Garmin Native / other)} \end{cases}$$
     $$s_5 = \text{clamp}\!\left(\frac{RE_{\text{GAP}} - RE_{\text{neutral}}}{0.06},\; -2.0,\; +2.0\right)$$
   - If Running Power is absent ($RE_{\text{GAP}} == \text{null}$), set raw weight $w'_5 = 0.0$ and renormalize across Factors 1–4.

#### 18.3.3 Steep-Slope Dampening, Weight Renormalization, Logistic Probability & Pattern Classification

1. **Dynamic Weight Vector & Steep-Slope Guard (`|g| > 8.0%`)**:
   - Start from raw weights: $w'_1 = 0.30,\; w'_2 = 0.25,\; w'_3 = 0.20,\; w'_4 = 0.15,\; w'_5 = (s_5 \ne \text{null} \;?\; 0.10 : 0.00)$.
   - **Steep-Slope Guard**: Whenever $|g| > 8.0\%$, Morin's level-ground spring-mass assumptions lose precision; dampen stiffness weight to $w'_3 \leftarrow 0.35 \times 0.20 = 0.07$ and set `isSteepSlopeContext = true` (surfaced as a subtle tooltip note `"Steep slope (>8%): terrain mechanics dominate"`).
   - **Exact Renormalization**: Let $W_{\text{sum}} = \sum_{j=1}^{5} w'_j > 0$ and $\hat{w}_j = w'_j / W_{\text{sum}}$.
     - *(Standard with Power, $|g| \le 8\%$)*: `[0.30, 0.25, 0.20, 0.15, 0.10]`.
     - *(Without Power, $|g| \le 8\%$)*: `[0.3333, 0.2778, 0.2222, 0.1667, 0.0000]`.
2. **Weighted Log-Odds & Calibrated Logistic Probability**:
   $$z_{\text{hip}} = \sum_{j=1}^{5} \hat{w}_j \cdot s_j \in [-2.0,\; +2.0]$$
   $$P_{\text{hip}} = \text{clamp}\!\left(\frac{100.0}{1.0 + e^{-1.40 \cdot z_{\text{hip}}}},\; 5.0,\; 95.0\right), \qquad P_{\text{leg}} = 100.0 - P_{\text{hip}}$$
   *(Clamping to `[5.0%, 95.0%]` prevents an indirect kinematic proxy from ever claiming absolute `0%` or `100%` biomechanical certainty.)*
3. **Pattern Label Thresholds (`PropulsionPatternBias`)**:
   - $P_{\text{hip}} \ge 58.0\%$: **`hipDriven`** (`Hip-Driven` / `Corsa d'Anca`)
   - $P_{\text{hip}} \le 42.0\%$: **`legDriven`** (`Leg-Driven` / `Corsa di Gamba`)
   - $42.0\% < P_{\text{hip}} < 58.0\%$: **`balanced`** (`Balanced / Hybrid` / `Bilanciata / Mista`)
4. **Per-Lap Evaluation & Active-Time-Weighted Session Aggregate**:
   - Evaluate each included lap $k$ directly from its active running `SplitSummary` aggregates (`activeRdSampleCount >= 5`; otherwise `null`). This guarantees exact mathematical coherence between Tier 4 visible metrics, Chart 8 bars, and driver attributions.
   - Compute the **run-wide summary split** (for Chart 8's top summary bar only — never Tier 1) as the active-time-weighted mean across included laps $\mathcal{R}_{\text{RD}}$ that have non-null $P_{\text{hip},k}$:
     $$\overline{P}_{\text{hip}} = \frac{\sum_{k \in \mathcal{R}_{\text{RD}}} t_k \cdot P_{\text{hip},k}}{\sum_{k \in \mathcal{R}_{\text{RD}}} t_k}, \qquad \overline{P}_{\text{leg}} = 100.0 - \overline{P}_{\text{hip}}$$

#### 18.3.4 Deterministic Per-Lap Driver Attribution Algorithm (Top 2–3 Contributors)

For every evaluated lap $k$, compute each available factor's signed weighted contribution $c_j = \hat{w}_j \cdot s_j$ ($j \in \{1..5\}$):
1. Sort available factors descending by magnitude $|c_j|$ (tie-break by factor index $j = 1 \dots 5$).
2. Keep factors with $|c_j| \ge 0.04$ (if fewer than `2` qualify, keep the top `2` by $|c_j|$); cap to at most **`3`** drivers.
3. For each selected factor $j$, assign direction `hip` if $c_j > 0$ else `leg`, and map to a concise localized diagnostic tag including the lap's observed physical value:
   - `j = 1` (`brakingCompactness`): `hip` $\rightarrow$ `"Compact stride (ORI {val})"` / `"Falcata compatta (ORI {val})"`; `leg` $\rightarrow$ `"Anterior braking (ORI {val})"` / `"Frenata anteriore (ORI {val})"`.
   - `j = 2` (`horizontalProjection`): `hip` $\rightarrow$ `"Horizontal glide (VR {val}%)"` / `"Spinta orizzontale (VR {val}%)"`; `leg` $\rightarrow$ `"Vertical bounce (VR {val}%)"` / `"Rimbalzo verticale (VR {val}%)"`.
   - `j = 3` (`legStiffness`): `hip` $\rightarrow$ `"Elastic spring ({val} kN/m)"` / `"Molla elastica ({val} kN/m)"`; `leg` $\rightarrow$ `"Yielding spring ({val} kN/m)"` / `"Molla cedevole ({val} kN/m)"`.
   - `j = 4` (`stanceCrispness`): `hip` $\rightarrow$ `"Crisp contact (GCT {val} ms)"` / `"Appoggio reattivo (TCS {val} ms)"`; `leg` $\rightarrow$ `"Prolonged contact (GCT {val} ms)"` / `"Appoggio prolungato (TCS {val} ms)"`.
   - `j = 5` (`propulsionEffectiveness`): `hip` $\rightarrow$ `"High effectiveness (RE {val})"` / `"Alta efficacia (RE {val})"`; `leg` $\rightarrow$ `"Low effectiveness (RE {val})"` / `"Bassa efficacia (RE {val})"`.

#### 18.3.5 30-Second Block-Clamped Rolling `Hip-Driven %` Track (Tier 2 — Chart 1, Track #15)

Extend §15.1's `ExplorerMetric` catalog from 14 tracks to **15 tracks** by adding `hipDrivePercent` at the end of the Biomechanics & Spring-Mass group:

1. **Sample Computation**: On every `isRunningActive == true` sample $i$ having all required RD inputs (`stanceTimeMs`, `verticalOscillationMm`, `cadenceSpm`, `legStiffnessKNm`, `verticalRatioPercent`, `overstridingRiskIndex`), compute raw sample $P_{\text{hip},i}$ via §18.3.2–§18.3.3 (using sample's active `sampleRunType` ORI and Stage 3 `gradePercent`).
2. **30-Second Block-Clamped Rolling Window (`smoothedHipDrivePercent`)**:
   - Strictly obeying §10.4.2 (zero smoothing across `segmentId` discontinuity boundaries), for each sample $i$ average all non-null $P_{\text{hip},q}$ in the centered 30-second window $|t_q - t_i| \le 15.0\text{ s}$ within the same `segmentId`.
   - **Minimum Sample Guard**: Emit the rolling value iff the window contains **`>= 5` valid active RD samples**; otherwise emit `null` (breaks line cleanly across pauses/dropouts).
3. **Chart 1 Visual & Axis Contract (§15.3 Compliant)**:
   - **Chip Label**: `Hip Drive %` (`EN`) / `Spinta Anca %` (`IT`).
   - **Single-Track Economy**: Expose **only ONE track** (`Hip Drive %`); never add a redundant mirror `Leg Drive %` chip.
   - **Y-Axis Framing**: Fixed **`[0.0%, 100.0%]`** scale (non-inverted: higher = more Hip-Driven, lower = more Leg-Driven) with a horizontal dashed **`50.0%` equilibrium reference line** in the track's exact accent color (`#14B8A6` Teal, `~50%` opacity) anchored to `hipDrivePercent`'s Y-axis side — identical in discipline to `gctBalance`'s `50.0%` line (§15.3.4).
   - **Max-2 FIFO & Live Scrub Readout**: Fully compatible with any second track (e.g., `Hip Drive % + Grade`, `Hip Drive % + Heart Rate`, `Hip Drive % + GAP`). Live scrub readout displays both complementary percentages: `Hip 71% / Leg 29%` (`Anca 71% / Gamba 29%`).
   - **Sensor-Availability Guard**: Disabled with tooltip `"Requires Running Dynamics Sensor"` when `< 2` valid smoothed points exist (e.g., TCX `25136401457.zip`).

#### 18.3.6 Tier 3 — Chart 8 (`HipVsLegPropulsionChart`) & Tier 4 `HIP/LEG` Column Visual Specifications

1. **TIER 3 • CHART 8 (`HipVsLegPropulsionChart` — Primary Home)**:
   - **Placement**: Inside the Tier 3 Biomechanics Deep-Dive Grid, immediately adjacent to per-lap Charts 3 (`GaitDutyRibbonChart`) and 4 (`GctAsymmetryChart`).
   - **Top Run-Wide Summary Split Bar**: Compact horizontal 100% split bar displaying session active-time-weighted `Hip-Driven {X}%` (Teal `#14B8A6`) vs. `Leg-Driven {Y}%` (Amber `#F59E0B`), pattern bias pill (`Hip-Driven` / `Balanced` / `Leg-Driven`), and confidence chip (`High Confidence` or `Estimated — Wrist RD`).
   - **Per-Lap 100% Stacked Column Chart**:
     - X-axis: Included laps $\mathcal{L}_{\text{inc}}$ preserving full-run `L*` numbering (`L2`, `L4`, `L6`, `L8`), vertical double-line discontinuity seams (`║`) across excluded gaps (§10.7.2), and unified **`1.0×–10.0×` 1D X-axis zoom & pan** (§14.3, `Ctrl/⌘ + Scroll`, `-`/`+`/`Reset`).
     - Y-axis: Fixed `0%–100%` global framing with a crisp horizontal dashed **`50%` equilibrium midline**.
     - Columns: Bottom segment = **`Hip-Driven %`** (`#14B8A6` Teal); Top segment = **`Leg-Driven %`** (`#F59E0B` Amber). Standing/zero-RD laps inside an RD activity render a slim muted `N/A` placeholder slot without crashing.
     - **Interactive Hover / Tap Tooltip**: Displays `Lap {k} ({Phase})` (+ `Terrain` icon/label & avg grade if available), exact `Hip {X}% / Leg {Y}%`, pattern bias label, **Top 2–3 Biomechanical Drivers** (§18.3.4), and steep-slope note if `|g| > 8%`.
     - **Transparency Footer / Reading Guide**: Explains Hip-Driven vs. Leg-Driven mechanics clearly in `EN` / `IT` and explicitly states *"Kinematic likelihood estimate from Running Dynamics — not direct EMG or 3D joint capture."*
     - **Graceful No-RD Fallback**: On TCX / no-RD activities (`25136401457.zip`), render the standard `TelemetryUnavailableCard` (`"Requires Running Dynamics Sensor (GCT & Vertical Oscillation)"`).

2. **TIER 4 (`SplitsHeatmapTable` & `SliverSplitsHeatmapTable`) — Compact `HIP/LEG` Column**:
   - **Position**: Placed directly after `ORI` (column #19 in single-session mode / #20 when Per-Lap `TYPE` column is visible), synchronized 100% with the Sprint 11 sticky header and horizontal scroll.
   - **Cell Format & Informational Non-Punitive Tinting**:
     - Compact monospace value showing dominant pattern or compact split: e.g., **`68% H`** (when $P_{\text{hip}} \ge 50\%$) / **`66% L`** (when $P_{\text{leg}} > 50\%$) — in Italian **`68% A`** (`Anca`) / **`66% G`** (`Gamba`) — with cell tooltip displaying full `Hip 68% / Leg 32%` + top drivers.
     - **Non-Punitive Informational Styling**: Because Hip/Leg ratio is a *mechanical recruitment pattern* rather than a pass/fail medical threshold, tint cells subtly in neutral informational tones: subtle Teal tint (`#14B8A6` at `~12%` alpha) for Hip-Driven (`>= 58%`), neutral transparent/slate for Balanced (`42–58%`), and subtle Amber tint (`#F59E0B` at `~12%` alpha) for Leg-Driven (`<= 42%`) — **never** harsh red `Action Needed` cells.
     - Render muted **`—`** on standing rest laps or no-RD/TCX activities (`25136401457.zip`).
   - **Sticky Header `ⓘ` Scientific Tooltip** (3 mandatory §5.6 sections, `EN` / `IT`):
     - *What It Is*: Estimated Hip-Driven ("Corsa d'Anca") vs. Leg-Driven ("Corsa di Gamba") propulsion likelihood from CoM Running Dynamics (`ORI`, `VR`, `k_leg`, `GCT`, `RE_GAP`), grade-compensated.
     - *Running Impact*: Higher Hip % reflects compact posterior-chain horizontal propulsion; shifts toward Leg % indicate anterior braking reach, vertical bounce, or knee-dominant yielding under fatigue or downhill load.
     - *Target / Interpretation*: `>= 58%` Hip-Driven Bias • `42–58%` Balanced/Hybrid • `<= 42%` Leg-Driven Bias *(Informational kinematic proxy — not EMG; does not affect the 0–100 Health Score)*.

3. **Strict Tier 1 Health Score & Virtual Running Coach Invariance**:
   - **NO** Tier 1 KPI card or summary badge is added.
   - **ZERO** changes to the 4 Health Pillars (`S_spring`, `S_economy`, `S_symmetry`, `S_durability`), Overall Biomechanical Health Score (`S_overall`), or Virtual Running Coach Rules 1–5.

---

### 18.4 Tri-Fixture Invariance, Synthetic Counter-Tests (`DREV-15`) & Bilingual Glossary

#### 18.4.1 Mandatory Pre-Demo Validation Matrix (`DREV-15`)

Before signing off `APPROVED_FOR_DEMO`, `DREV-15` will audit:

1. **100% Sprint 1–14 Tri-Fixture Score & Coach Invariance**:
   - `test/fixtures/24915433799.zip` (`29/29`): **`84 / 100`** (`81/85/84/86`), `28.90 km`, `Pa:Hr 4.20%`, `BFDI 0.9 / 100`, `0` corrective coach prescriptions.
   - `test/fixtures/25271317917.zip` (`Active`-Only `L2, L4, L6, L8`): **`71 / 100`**, `6.38 km`, `Avg Pace/GAP 4:26 /km`, `Work-Bout Pa:Hr 0.80%`.
   - `test/fixtures/25136401457.zip` (TCX `27/27`): **`83 / 100`** (`Partial Telemetry 2/4 Pillars`, `Spring = N/A`, `Symmetry = N/A`).
2. **Real-Fixture Feature 1 (Lap Division) Verification**:
   - **Single Lap ("Blank Canvas")** on `24915433799.zip`: collapses `29` laps $\rightarrow$ `1` lap (`0.00–28.90 km`, `LapPhase.unstructured`, `manualRunType = null`, conservation error `<= 0.01 m`).
   - **Auto-Split by Terrain Grade** on `24915433799.zip` (`+297 m / -295 m`): generates meaningful multi-lap climb/flat/descent partition (every lap `>= 50 m`, all climbs/descents `>= 250 m` & `>= 6 m` net elevation change, total distance conserved `28.90 km`, `LapPhase.unstructured`, `manualRunType = null`, terrain tags `Climb`/`Flat`/`Descent` matching `avgGradePercent`).
   - **Flat-Course Guard** on `25271317917.zip` & `25136401457.zip`: triggers non-destructive guard (`0` transitions / $\Delta z_{\text{raw}} < 8.0\text{ m}$), keeping existing `10` / `27` laps intact.
3. **Real-Fixture Feature 2 (Hip vs. Leg) Calibration Audit**:
   - **`24915433799.zip`**: Session mean `~60–68% Hip` (`Hip-Driven` bias); cold-start Laps 1–2 visibly lower (`~32–45% Hip` / Leg-Driven bias) transitioning to settled groove Laps 16–24 (`~68–76% Hip`); uphill Lap 8 (`+2.2%`) remains non-penalized (`~58–65% Hip`); Chart 1 Track #15 (`Hip Drive %`) renders smooth 30 s curve with `50%` line.
   - **`25271317917.zip` (`Active`-Only `L2, L4, L6, L8`)**: Detects mid-workout overstriding shift toward Leg-Driven in Lap 4 & Lap 6 (`ORI 48–52`, `~24–35% Hip`) with partial Hip-Driven recovery in Lap 8 (`ORI 37`, `VR 6.3%`, `+10–16 pp` higher Hip % than L6); Chart 8 renders `║` discontinuity seams cleanly.
   - **`25136401457.zip` (TCX, No RD)**: Chart 8 renders `TelemetryUnavailableCard`; Chart 1 Track #15 (`Hip Drive %`) is disabled with sensor tooltip; Tier 4 `HIP/LEG` cells render muted `—` (zero fabricated probabilities).
4. **Mandatory Synthetic Counter-Tests**:
   - **Indoor / Null-Elevation Treadmill**: `Auto-Split by Grade` disabled (`hasValidElevationStream == false`); `LapTerrainCategory == null`.
   - **Synthetic Sawtooth / Brief-Bench Hill**: `600 m +4% climb` + `100 m 0% bench` + `500 m +4% climb` $\implies$ bridged into **1 single `1,200 m` climb lap** (Pass 1); `120 m +3% micro-bump` (`3.6 m` gain) $\implies$ absorbed into `flat` (Pass 2); `80 m` leading sliver $\implies$ absorbed into neighbor (Pass 4).
   - **Grade Confounder Counter-Test**: Two identical biomechanical runs, one flat (`0%`) and one `+4.0%` uphill (with expected `+12 ms` GCT & `+2.8%` DF uphill shift), produce nearly identical $P_{\text{hip}}$ (`|ΔP_hip| <= 5 pp`), proving uphill mechanics are not falsely penalized.
   - **No-Power Weight Renormalization Counter-Test**: Stripping Power from an RD activity cleanly renormalizes Factors 1–4 weights to `1.00` without NaNs or extreme probability jumps.
   - **Steep-Slope Guard Counter-Test (`+10%` grade)**: Sets `isSteepSlopeContext == true` and dampens $k_{\text{leg}}$ weight to `0.07` pre-normalization.
   - **Tier 4 Wrist-Only RD Counter-Test**: Computes valid $P_{\text{hip}} / P_{\text{leg}}$ with `PropulsionConfidence.estimatedWrist` badge.
   - **Font-Safety & Responsive Visual Audit (`1440 px` Desktop & `375 px` Mobile)**: Zero missing-glyph `▯` boxes in Golden PNGs (Material `Icon` widgets in UI, pure ASCII in `CustomPainter`), zero overflow in Chart 8, Chart 1 15-chip bar, Tier 4 sticky `HIP/LEG` column, and Lap Editor buttons.

#### 18.4.2 Canonical Bilingual (`en` / `it`) Sprint 15 UI Glossary

| Localization Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `lap_editor_clear_all_btn` | `Single Lap` | `Lap Unico` |
| `lap_editor_clear_all_tooltip` | `Collapse all laps into 1 full-run lap (blank canvas)` | `Unisci tutti i lap in 1 lap unico (tela bianca)` |
| `lap_editor_auto_grade_btn` | `Split by Grade` | `Lap per Pendenza` |
| `lap_editor_auto_grade_tooltip` | `Auto-split laps on significant climbs, flats & descents (±2% / 250m / 6m)` | `Dividi automaticamente su salite, tratti piani e discese significative (±2% / 250m / 6m)` |
| `lap_editor_auto_grade_flat_notice` | `No significant terrain grade variations detected (Flat course)` | `Nessuna variazione significativa di pendenza rilevata (Percorso pianeggiante)` |
| `lap_editor_auto_grade_applied` | `Created {Count} terrain-grade laps` | `Creati {Count} lap in base alla pendenza` |
| `terrain_tag_climb` | `Climb` | `Salita` |
| `terrain_tag_flat` | `Flat` | `Piano` |
| `terrain_tag_descent` | `Descent` | `Discesa` |
| `propulsion_chart_title` | `Hip-Driven vs. Leg-Driven Propulsion` | `Corsa d'Anca vs. Corsa di Gamba` |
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

## 19. Sprint 16 (v1.15) — Topographic-Persistence & Piecewise-Linear Auto-Lapping (TP-PLA), Contextual Granularity Presets & 5-Tier Terrain Classification

Sprint 16 replaces the Sprint 15 §18.2 local-derivative Schmitt-trigger FSM with a **scale-aware, zero-phase topographic-geometry segmentation engine (`TP-PLA`)**, introduces a contextual **`Macro` / `Balanced` / `Detailed`** granularity switcher inside the post-split confirmation banner (preserving 1-click `Balanced` direct execution in the toolbar), and upgrades `LapTerrainCategory` to a **5-tier dual-criteria classifier** (`Steep Climb`, `Gentle Climb`, `Flat`, `Gentle Descent`, `Steep Descent`).

---

### 19.1 Permanent Scientific & Algorithmic Anti-Pattern Note (Why Fixed-Threshold Derivative FSMs Fail)

> [!WARNING]
> **Permanent Knowledge Rule — Never Segment Running Elevation via Fixed-Threshold Local-Derivative FSMs**:
> Real-world validation against rolling road courses and `24915433799.zip` exposed five structural failures inherent to local-derivative (`W = 100 m`) Schmitt-trigger (`±2.0% / ±1.0%`) slope segmentation:
> 1. **Integral Blindness on Long Gentle Hills**: Elevation change is the spatial integral $\Delta z = \int g(d)\,dd$. A sustained `+0.8%` to `+1.8%` climb over `3–6 km` accumulates `+30` to `+90 m` of gravitational work ($W_{\text{grav}} = mg_0\Delta z$) and elevates Minetti (2002) metabolic cost by `+3.5%` to `+8.5%` (`+11` to `+27 s/km` GAP penalty), yet never triggers a `±2.0%` derivative threshold.
> 2. **Opposite-Sign Macro Cancellation**: Because a derivative FSM has no representation of topographic extrema (crests & valleys), an ascent (`+1.5%`) followed by a long descent (`-1.2%`) remains locked in `flat` across the summit, merging concentric uphill propulsion and eccentric downhill braking into a single `~0.0%` "Flat" lap — destroying the primary biomechanical purpose of terrain lapping.
> 3. **Simultaneous Chattering & Phase Lag**: A `100 m` finite-difference window oscillates rapidly across `±2.0%` on undulating ridges (spawning `250–400 m` micro-sliver clusters around hill crests), while sequential hysteresis systematically shifts transition boundaries downstream of the visible summit or trough.
> 4. **Destructive Bump-Absorption Cliffs**: Hard-coded `250 m / 6 m` bump relabeling erases short steep crest kickers sitting between gentle approaches, welding opposite-sign macro trends together while allowing slightly larger rolling noise bumps to survive as slivers.
> 5. **Grade-Only Terrain Tagging (`±1.5%`)**: Tagging a `3.5 km` `-1.1%` descent (`-38.5 m`) or `5.0 km` `+0.9%` climb (`+45.0 m`) as `Flat` contradicts both physiological reality and visual perception.

All future terrain segmentation in RunAnalyzer **MUST** operate on **zero-phase smoothed elevation-distance geometry $z(d)$** using **topographic prominence (1D persistence)** for primary trend reversals and **constrained vertical-residual piecewise-linear approximation** for slope-regime inflection points.

---

### 19.2 Exact 5-Stage `TP-PLA` Topographic Auto-Lapping Algorithm

Execute all 5 stages deterministically in the **distance domain** over `fullCleaned` (100% invariant to pace slowdowns, stops, and variable GPS sampling intervals).

#### Stage 1 — Uniform `10.0 m` Spatial Grid & Zero-Phase Gaussian Filtering

1. **Clean Strictly Increasing Elevation-Distance Profile ($\mathcal{E}$)**:
   - Extract all records $r_i \in \texttt{fullCleaned}$ where `r_i.altitudeM != null && r_i.altitudeM!.isFinite && r_i.distanceM.isFinite`.
   - Collapse consecutive equal-distance records (`|d_m - d_{m-1}| < 1e-6`) by arithmetic mean of `altitudeM`, yielding $\mathcal{E} = \{(d_0, z_0), \dots, (d_{M-1}, z_{M-1})\}$ with piecewise-linear interpolator $\hat{z}(d)$ clamped flat at endpoints.
2. **Uniform `10.0 m` Resampling Grid**:
   - Let $D_{\text{total}} = D_{\text{raw,total}}$ and step $\Delta d = 10.0\text{ m}$.
   - Construct $J + 1$ nodes $d_j = \min(j \cdot 10.0,\; D_{\text{total}})$ for $j = 0, 1, \dots, J = \lceil D_{\text{total}} / 10.0 \rceil$ with raw interpolated values $z_j = \hat{z}(d_j)$.
3. **Zero-Phase Symmetric Gaussian Smoothing**:
   - For any spatial standard deviation $\sigma$ (in meters) and discrete truncation radius $R = \lceil 3\sigma / 10.0 \rceil$, define normalized symmetric weights for $k \in [-R, +R]$:
     $$w_k = \frac{\exp\!\left(-\dfrac{(10.0 \cdot k)^2}{2\sigma^2}\right)}{\sum_{q=-R}^{R} \exp\!\left(-\dfrac{(10.0 \cdot q)^2}{2\sigma^2}\right)}$$
   - Compute convolved elevation using **boundary clamping** ($z_{\text{clamp}}(u) = z_{\min(\max(u, 0), J)}$):
     $$z_{\sigma}[j] = \sum_{k=-R}^{R} w_k \cdot z_{\text{clamp}}(j + k)$$
   - Produce **two** zero-phase curves:
     - **Primary Macro Profile ($\tilde{z}_j$)**: $\sigma_d = 40.0\text{ m}$ ($R = 12$, support $\pm 120.0\text{ m}$, FWHM $\approx 94\text{ m}$). Per its spatial Fourier transfer function $H(\lambda) = \exp(-2\pi^2\sigma_d^2 / \lambda^2)$, `<100 m` overpass notches, underpasses, and barometric blips are attenuated by `>= 96%` ($H(100) = 0.042$), while `200 m+` hill repeats ($\lambda = 400\text{ m}$) retain `82%` amplitude ($H(400) = 0.82$) with **zero phase shift**.
     - **Visual Pin-Snapping Profile ($\tilde{z}^{\text{snap}}_j$)**: $\sigma_{\text{snap}} = 15.0\text{ m}$ ($R = 5$, support $\pm 45.0\text{ m}$) for pixel-accurate summit/valley placement in Stage 5.

#### Stage 2 — Indoor/Flat Pre-Guard & Contextual Granularity Presets (`GradeSplitGranularity`)

1. **Indoor / No-Elevation Guard**:
   - If `!hasValidElevationStream` (`< 2` finite non-null `altitudeM` samples), disable **"Split by Grade"** and return `noElevationStream` (non-destructive).
2. **Flat-Course Pre-Guard (Non-Destructive)**:
   - Compute $\Delta z_{\text{raw}} = \max_i z_i - \min_i z_i$ and $\Delta z_{\text{smooth}} = \max_j \tilde{z}_j - \min_j \tilde{z}_j$.
   - If $\Delta z_{\text{raw}} < 10.0\text{ m}$ **OR** $\Delta z_{\text{smooth}} < 8.0\text{ m}$ → return `flatCourseNoTransitions` immediately without mutating existing draft laps.
3. **Granularity Preset Enum & Exact Parameter Table**:
   - Define `enum GradeSplitGranularity { macro, balanced, detailed }` with **`balanced`** as the 1-click default.
   - Compute the **Adaptive Vertical Prominence Scale**:
     $$\varepsilon_z = \text{clamp}\!\big(\alpha \cdot \Delta z_{\text{smooth}},\; P_{\min},\; P_{\max}\big)$$

| Parameter | Symbol | `macro` (`Macro`) | `balanced` (`Balanced` — Default) | `detailed` (`Detailed`) |
| :--- | :---: | :---: | :---: | :---: |
| Adaptive span ratio | $\alpha$ | `0.18` | `0.10` | `0.06` |
| Prominence floor | $P_{\min}$ | `15.0 m` | `8.0 m` | `5.0 m` |
| Prominence ceiling | $P_{\max}$ | `40.0 m` | `25.0 m` | `15.0 m` |
| Knee vertical residual threshold | $E_{\text{knee}}$ | $1.25 \cdot \varepsilon_z$ | $1.00 \cdot \varepsilon_z$ | $0.85 \cdot \varepsilon_z$ |
| Minimum sub-leg horizontal length | $L_{\min}$ | `400.0 m` | `250.0 m` | `150.0 m` |
| Flat $\leftrightarrow$ Slope contrast | $\Delta g_{\text{flatToSlope}}$ | `1.0%` | `0.8%` | `0.6%` |
| Same-Sign pitch-change contrast | $\Delta g_{\text{sameSign}}$ | `2.0%` | `1.4%` | `1.0%` |
| Same-Sign redundancy merge floor | $\Delta g_{\text{merge}}$ | `1.5%` | `1.0%` | `0.7%` |
| Boundary tail sliver threshold | $L_{\text{tail}}$ | `300.0 m` | `200.0 m` | `120.0 m` |

*(Strict Monotonicity Property: Because every pruning/acceptance threshold is monotonically ordered `macro >= balanced >= detailed`, lap granularity reliably satisfies $N_{\text{macro}} \le N_{\text{balanced}} \le N_{\text{detailed}}$ on rolling, hilly, and mountain courses.)*

#### Stage 3 — Primary Structural Anchors via 1D Topological Persistence (Prominent Crests & Valleys)

1. **Alternating Extrema Extraction**:
   - Scan $\tilde{z}_0, \dots, \tilde{z}_J$ to collect all strict local maxima and minima (for any constant interior plateau $\tilde{z}_a = \dots = \tilde{z}_b$ strictly higher than both $\tilde{z}_{a-1}$ and $\tilde{z}_{b+1}$, emit midpoint $\lfloor(a+b)/2\rfloor$ as a maximum; symmetrically for a minimum).
   - Construct the strictly alternating index list $E = [e_0, e_1, \dots, e_k]$ where $e_0 = 0$ and $e_k = J$ are pinned endpoints.
2. **Interior Peak–Valley Persistence Pruning**:
   - Repeat while $|E| \ge 4$:
     - For each interior consecutive pair $(e_p, e_{p+1})$ ($1 \le p \le |E| - 3$), compute vertical excursion $h_p = |\tilde{z}(e_{p+1}) - \tilde{z}(e_p)|$.
     - Select $p^* = \arg\min_{1 \le p \le |E| - 3} h_p$ (deterministic tie-break: smallest index $p$).
     - If $h_{p^*} < \varepsilon_z$, remove both $e_{p^*}$ and $e_{p^*+1}$ from $E$ (preserving strict alternation and retaining the globally taller summit / deeper valley on double-peaked ridges).
     - Otherwise terminate the loop.
3. **Leading & Trailing Endpoint Wobble Pruning**:
   - **Leading wobble**: While $|E| \ge 3$ and $|\tilde{z}(e_1) - \tilde{z}(e_0)| < \varepsilon_z$ **AND** $|\tilde{z}(e_1) - \tilde{z}(e_0)| < |\tilde{z}(e_2) - \tilde{z}(e_1)|$, remove $e_1$.
   - **Trailing wobble**: While $|E| \ge 3$ and $|\tilde{z}(e_{|E|-1}) - \tilde{z}(e_{|E|-2})| < \varepsilon_z$ **AND** $|\tilde{z}(e_{|E|-1}) - \tilde{z}(e_{|E|-2})| < |\tilde{z}(e_{|E|-2}) - \tilde{z}(e_{|E|-3})|$, remove $e_{|E|-2}$.
4. **Output & Monotonicity Guarantee**:
   - The surviving list $A = [a_0, a_1, \dots, a_m]$ ($a_0 = 0, a_m = J$) marks every macro summit and valley with prominence $\ge \varepsilon_z$. Every interior span $[a_r, a_{r+1}]$ is **strictly monotonic** (pure net ascent or pure net descent — never a climb+descent cancellation). Tag every interior anchor $a_1 \dots a_{m-1}$ with `isPrimaryExtremum = true` and `extremumType` (`crest` if $\tilde{z}(a_r) > \tilde{z}(a_{r-1})$, else `valley`).

#### Stage 4 — Secondary Structural Breakpoints via Constrained Vertical-Residual RDP (Slope Knees)

Within each monotonic anchor span $[a_r, a_{r+1}]$, run deterministic recursive `splitKnees(u, v)` to capture **both** `Flat ↔ Slope` transitions and genuine same-sign pitch breaks (e.g., `Gentle Climb +0.8% → Steep Kicker +3.5%`):

1. If $(d_v - d_u) < 2 \cdot L_{\min}$, return `[]`.
2. Over all candidate indices $w \in (u, v)$ satisfying $(d_w - d_u) \ge L_{\min}$ **AND** $(d_v - d_w) \ge L_{\min}$, compute vertical chord residual:
   $$\delta(w) = \left|\tilde{z}_w - \left(\tilde{z}_u + \frac{d_w - d_u}{d_v - d_u}(\tilde{z}_v - \tilde{z}_u)\right)\right|$$
   Let $w^* = \arg\max_w \delta(w)$ (deterministic tie-break: smallest index $w$).
3. If no valid $w$ exists **OR** $\delta(w^*) < E_{\text{knee}}$, return `[]`.
4. Compute smoothed sub-leg average grades:
   $$\bar{g}_L = \frac{\tilde{z}_{w^*} - \tilde{z}_u}{d_{w^*} - d_u} \times 100.0, \qquad \bar{g}_R = \frac{\tilde{z}_v - \tilde{z}_{w^*}}{d_v - d_{w^*}} \times 100.0$$
   Evaluate 5-tier categories (§19.3): `catL = classifyTerrain(barG_L, d_w* - d_u)` and `catR = classifyTerrain(barG_R, d_v - d_w*)`.
5. **Dual Slope-Contrast Acceptance Gate**: Accept $w^*$ **iff**:
   - **Flat $\leftrightarrow$ Slope Knee**: `(catL == flat) != (catR == flat)` **AND** $|\bar{g}_L - \bar{g}_R| \ge \Delta g_{\text{flatToSlope}}$, **OR**
   - **Same-Sign Pitch Change Knee (e.g., Gentle $\leftrightarrow$ Steep)**: $|\bar{g}_L - \bar{g}_R| \ge \Delta g_{\text{sameSign}}$.
6. If accepted, tag $w^*$ with `isPrimaryExtremum = false` and return `[...splitKnees(u, w*), w*, ...splitKnees(w*, v)]`; otherwise return `[]`.

#### Stage 5 — Visual Pin Snapping, Sliver Protection, Same-Sign Cleanup & Final Guard

Combine all Stage 3 and Stage 4 breakpoints into sorted boundary list $B = [b_0, b_1, \dots, b_n]$ ($b_0 = 0, b_n = J$) and execute strictly in order:

1. **Zero-Lag Visual Extremum Snapping**:
   - For each interior boundary $b_q$ with `isPrimaryExtremum == true`:
     - Define safe search window $[u_{\min}, u_{\max}] = [\max(b_q - 5,\; b_{q-1} + 5),\; \min(b_q + 5,\; b_{q+1} - 5)]$ ($\pm 50.0\text{ m}$ on the `10 m` grid, guaranteeing zero boundary inversion and preserving `>= 50 m` spacing).
     - If $u_{\min} \le u_{\max}$, update $b_q$ to $\arg\max_{j \in [u_{\min}, u_{\max}]} \tilde{z}^{\text{snap}}_j$ (if `crest`) or $\arg\min_{j \in [u_{\min}, u_{\max}]} \tilde{z}^{\text{snap}}_j$ (if `valley`) (smallest index on tie).
2. **Boundary Tail Sliver Absorption**:
   - While $n \ge 2$ and first segment $S_0$ has $(d_{b_1} - d_{b_0}) < L_{\text{tail}}$ **AND** $|\tilde{z}_{b_1} - \tilde{z}_{b_0}| < \varepsilon_z$: remove $b_1$.
   - While $n \ge 2$ and last segment $S_{n-1}$ has $(d_{b_n} - d_{b_{n-1}}) < L_{\text{tail}}$ **AND** $|\tilde{z}_{b_n} - \tilde{z}_{b_{n-1}}| < \varepsilon_z$: remove $b_{n-1}$.
3. **Hard `50.0 m` `EditableLap` Floor**:
   - While $n \ge 2$ and any segment $S_i$ has $(d_{b_{i+1}} - d_{b_i}) < 50.0\text{ m}$: drop the adjacent interior boundary with `isPrimaryExtremum == false` (if both have equal priority, merge $S_i$ into the longer neighbor, left on tie).
4. **Same-Sign Redundancy Cleanup (Opposite-Trend Reversal Protected)**:
   - Repeat until no merge occurs: for any interior boundary $b_q$ ($1 \le q \le n - 1$) with **`isPrimaryExtremum == false`**, compute raw segment grades $\bar{g}_{q-1}, \bar{g}_q$ and 5-tier categories `cat_{q-1}`, `cat_q`.
   - If `cat_{q-1} == cat_q` **AND** $|\bar{g}_{q-1} - \bar{g}_q| < \Delta g_{\text{merge}}$, remove $b_q$.
   - **Opposite-Sign Invariant**: A Stage 3 primary crest/valley boundary (`isPrimaryExtremum == true`) separating an uphill leg ($\Delta z \ge +\varepsilon_z$) and a downhill leg ($\Delta z \le -\varepsilon_z$) — or vice versa — is **NEVER** removed.
5. **Final Flat-Course & Barometric-Drift Guard (Non-Destructive)**:
   - Convert surviving boundaries $B$ to candidate laps $[d_{b_r}, d_{b_{r+1}}]$ (forcing exact endpoints `startM_0 = 0.0` and `endM_{n-1} = D_total`) and evaluate each lap's 5-tier `LapTerrainCategory` (§19.3) from its true cleaned elevation grade $\bar{g}_r$ and distance $D_r$.
   - If $n \le 1$ **OR** **every** candidate lap classifies as `LapTerrainCategory.flat` (protects flat runs experiencing slow weather barometric drift, e.g., `+12 m` over `15 km` = `+0.08%`):
     - Return `flatCourseNoTransitions` without overwriting existing draft laps!
6. **Output `EditableLap` Contract & Contextual Granularity Banner UX**:
   - Emit $n$ contiguous `EditableLap` records preserving exact §18.2.4 invariants (`phase = LapPhase.unstructured`, `isIncluded = true`, `manualRunType = null`, `lapSource = LapSource.custom`, $\sum D_r \equiv D_{\text{raw,total}} \pm 0.01\text{ m}$, every $D_r \ge 50.0\text{ m}$).
   - **Contextual Post-Split Banner UX**: Clicking **"Split by Grade"** in the Lap Editor toolbar executes `GradeSplitGranularity.balanced` immediately in 1 click. The confirmation banner displays the lap count alongside a compact 3-way segmented granularity selector (**`Macro` | `Balanced` | `Detailed`**) so the athlete can re-run at coarser or finer resolution in 1 tap without adding idle toolbar clutter.

---

### 19.3 5-Tier Universal `LapTerrainCategory` Specification (Equations, Palette & Font-Safety Contract)

Upgrade `enum LapTerrainCategory` to **5 mutually exclusive tiers** evaluated dynamically on **every** lap (FIT Original, Auto 1 km, Manual Custom, or TP-PLA Grade-Split):

```dart
enum LapTerrainCategory {
  steepClimb,
  gentleClimb,
  flat,
  gentleDescent,
  steepDescent,
}
```

#### Exact Dual-Criteria Classification Equations

For any lap $k$ with `hasValidElevationStream == true`, finite `avgGradePercent` ($\bar{g}_k$), and finite `distanceM` ($D_k > 0$), compute the exact sign-consistent **net elevation displacement**:
$$\Delta z_{\text{net},k} = \frac{\bar{g}_k \cdot D_k}{100.0}$$
*(Coupling $\Delta z_{\text{net},k}$ directly to `SplitSummary.avgGradePercent` and `SplitSummary.distanceM` guarantees 100% sign consistency, zero elevation-hysteresis contradiction, and universal availability across every callsite — Lap Editor, Lap Inspector, Chart 8 tooltips, and Tier 4 table.)*

Evaluate strictly in top-to-bottom mutually exclusive order:

1. **Null Guard**: Return `null` iff $\neg\texttt{hasValidElevationStream} \;\lor\; \bar{g}_k == \texttt{null} \;\lor\; \neg\bar{g}_k.\text{isFinite} \;\lor\; D_k \le 0$.
2. **`steepClimb` (`Steep Climb` / `Salita Ripida`)**:
   $$\bar{g}_k \ge +3.0\% \;\land\; \Delta z_{\text{net},k} \ge +4.0\text{ m}$$
3. **`gentleClimb` (`Gentle Climb` / `Salita Leggera`)**:
   $$\big(\bar{g}_k \ge +1.5\% \;\land\; \Delta z_{\text{net},k} \ge +4.0\text{ m}\big) \;\lor\; \big(\bar{g}_k \ge +0.5\% \;\land\; \Delta z_{\text{net},k} \ge +10.0\text{ m}\big)$$
4. **`steepDescent` (`Steep Descent` / `Discesa Ripida`)**:
   $$\bar{g}_k \le -3.0\% \;\land\; \Delta z_{\text{net},k} \le -4.0\text{ m}$$
5. **`gentleDescent` (`Gentle Descent` / `Discesa Leggera`)**:
   $$\big(\bar{g}_k \le -1.5\% \;\land\; \Delta z_{\text{net},k} \le -4.0\text{ m}\big) \;\lor\; \big(\bar{g}_k \le -0.5\% \;\land\; \Delta z_{\text{net},k} \le -10.0\text{ m}\big)$$
6. **`flat` (`Flat` / `Piano`)**: All remaining finite cases.

#### Visual Palette & Mandatory Font-Safety Contract (Zero Missing-Glyph `▯` Boxes)

| `LapTerrainCategory` | English (`en`) | Italian (`it`) | Dark-Mode Color (Hex) | Flutter Widget Material `Icon` | `CustomPainter` Pure-ASCII Prefix |
| :--- | :--- | :--- | :---: | :--- | :---: |
| `steepClimb` | `Steep Climb` | `Salita Ripida` | Vivid Coral-Orange (`#F97316`) | `Icons.keyboard_double_arrow_up` | `++` |
| `gentleClimb` | `Gentle Climb` | `Salita Leggera` | Warm Amber (`#FBBF24`) | `Icons.trending_up` | `+` |
| `flat` | `Flat` | `Piano` | Muted Slate (`#94A3B8`) | `Icons.trending_flat` | `=` |
| `gentleDescent` | `Gentle Descent` | `Discesa Leggera` | Sky Cyan (`#38BDF8`) | `Icons.trending_down` | `-` |
| `steepDescent` | `Steep Descent` | `Discesa Ripida` | Bright Indigo (`#818CF8`) | `Icons.keyboard_double_arrow_down` | `--` |

- **Strict Font-Safety Rule**: Never emit raw Unicode directional arrows (`↗`, `↘`, `→`, `↑`, `↓`) anywhere in Flutter Widgets or `CustomPainter` canvases. Always use native Material `Icon` widgets in Flutter UI and pure ASCII prefixes (`++`, `+`, `=`, `-`, `--`) or localized words inside `CustomPainter` / `TextPainter`.

---

### 19.4 Invariance, Pre-Demo Validation Matrix (`DREV-16`) & Bilingual Glossary

#### 19.4.1 Mandatory Pre-Demo Validation Matrix (`DREV-16`)

Before approving Sprint 16 (`APPROVED_FOR_DEMO`), `DREV-16` will audit:

1. **100% Sprint 1–15 Analytical & Scoring Invariance**:
   - `test/fixtures/24915433799.zip` (`29/29`): **`84 / 100`** (`81/85/84/86`), `28.90 km`, `Pa:Hr 4.20%`, `BFDI 0.9 / 100`, `0` corrective coach prescriptions, Propulsion `62.43% Hip / 37.57% Leg`.
   - `test/fixtures/25271317917.zip` (`Active`-Only `L2, L4, L6, L8`): **`71 / 100`**, `6.38 km`, Propulsion `31.37% Hip`.
   - `test/fixtures/25136401457.zip` (TCX `27/27`): **`83 / 100`** (`2/4` pillars), Propulsion `null`.
   - External LLM Export (`Sprint 14`): 100% zero-derived-leak and zero-privacy-leak parity.
2. **Real-Fixture `TP-PLA` Verification on `24915433799.zip` (`28.90 km`, `+297 m / -295 m`, $\Delta z_{\text{smooth}} \approx 75\text{ m}$)**:
   - **Monotonic Granularity Scaling**: Strict non-decreasing lap count $N_{\text{macro}} \le N_{\text{balanced}} \le N_{\text{detailed}}$ with zero distance conservation error (`<= 0.01 m`) and every lap $\ge 50.0\text{ m}$.
   - **`Balanced` Quality Bar**: Eliminates Sprint 15's `23`-lap twin 5-sliver summit fragmentation; produces **`~6–14` clean macro laps** (initial descent, Loop 1 climb/kicker, Loop 1 descent, Loop 2 climb/kicker, Loop 2 descent, final climb); the `4–6 km` sustained climbs (`+0.8%–1.0%`) and descents (`-0.8%–1.2%`) are tagged **`Gentle Climb` / `Gentle Descent`**, NOT `Flat`.
   - **`Macro` Quality Bar**: Produces **`~6–8` pure macro laps** cleanly framing the major ascents and descents.
   - **Visual Pin Alignment (`68-sprint16-*.png`)**: Inspect rendered elevation timeline to verify split pins sit visually dead-on the twin summits and valley bottoms with zero phase lag and zero unreadable micro-sliver clusters.
3. **Real-Fixture Flat-Course Guards**:
   - `25271317917.zip` (`Δz_raw ≈ 1.2 m`) & `25136401457.zip` (`Δz_raw = 0.0 m`): Both trigger `flatCourseNoTransitions` non-destructively (preserving `10` / `27` existing laps) across all 3 granularity presets (`macro`, `balanced`, `detailed`).
4. **Mandatory Synthetic Counter-Tests**:
   - **Indoor / Null-Elevation Guard**: `hasValidElevationStream == false` → `noElevationStream`, button disabled, `LapTerrainCategory == null`.
   - **Slow Barometric-Drift Counter-Test**: `15.0 km` linear drift from `100.0 m` to `112.0 m` (`+12.0 m` gain, `+0.08%` grade) → passes Stage 2 pre-guard (`>= 10 m`) yet triggers **Stage 5 Final Flat-Course Guard** (`flatCourseNoTransitions`) because all resulting laps classify as `flat`.
   - **User-Screenshot Morphology Regression Fixture (`18.0 km`, $\Delta z_{\text{smooth}} \approx 65\text{ m}$)**: Synthetic profile faithfully reproducing the real-world failure topology:
     - `0.0–5.4 km`: sustained gentle climb (`+32 m`, `+0.59%`) with a sharp `60 m` `-3.5 m` overpass V-notch at `5.2 km`;
     - `5.4–8.1 km`: sustained gentle descent (`-18 m`, `-0.67%`);
     - `8.1–10.5 km`: rolling climb (`+22 m`, `+0.92%`) with 3 superimposed `±3.5 m` undulating humps (`~400 m` each);
     - `10.5–11.4 km`: saddle descent (`-11 m`, `-1.22%`);
     - `11.4–12.6 km`: main summit climb (`+22 m`, `+1.83%`);
     - `12.6–18.0 km`: long final descent (`-47 m`, `-0.87%`) with an `80 m` `+3.5 m` overpass bump at `15.0 km`.
     - **Required `Balanced` Output**: Exactly **`6` clean macro laps** (`Gentle Climb`, `Gentle Descent`, `Gentle Climb`, `Gentle Descent`, `Gentle Climb`, `Gentle Descent`) with pins snapped within `±60 m` of `5.4, 8.1, 10.5, 11.4, 12.6 km` — **zero** climb+descent mergers, **zero** overpass false splits, and **zero** rolling-hump slivers!
   - **Same-Sign Knee Counter-Test (`Gentle → Steep`)**: `2.5 km` `+0.8%` (`+20 m`) followed by `1.5 km` `+3.6%` (`+54 m`) → split cleanly at `2.5 km` (`±60 m`) into `Gentle Climb` + `Steep Climb` (Stage 4 knee $\delta \approx 26\text{ m} \ge E_{\text{knee}}$ and $\Delta\bar{g} = 2.8\% \ge 1.4\%$).
   - **5-Tier Boundary & Font-Safety Audit**: Unit-verify all 5 `LapTerrainCategory` boundaries (`+3.0%/+4m`, `+1.5%/+4m`, `+0.5%/+10m`, flat, symmetric descents, short glitch `<4m` → `flat`), zero `▯` missing-glyph boxes across Desktop (`1440 px`) & Mobile (`375 px`) screenshots, and post-split contextual granularity selector interaction.

#### 19.4.2 Canonical Bilingual (`en` / `it`) Sprint 16 UI Glossary

| Localization Key | English (`en`) | Italian (`it`) |
| :--- | :--- | :--- |
| `lap_editor_auto_grade_btn` | `Split by Grade` | `Lap per Pendenza` |
| `lap_editor_auto_grade_tooltip` | `Auto-split laps at major crests, valleys & slope changes (Balanced)` | `Dividi automaticamente su creste, valli e cambi di pendenza (Bilanciato)` |
| `lap_editor_auto_grade_applied` | `Created {Count} terrain laps ({Granularity})` | `Creati {Count} lap per pendenza ({Granularity})` |
| `lap_editor_auto_grade_flat_notice` | `No significant elevation changes detected (Flat course)` | `Nessuna variazione altimetrica significativa rilevata (Percorso pianeggiante)` |
| `grade_granularity_macro` | `Macro` | `Macro` |
| `grade_granularity_macro_hint` | `Major climbs & descents only` | `Solo grandi salite e discese` |
| `grade_granularity_balanced` | `Balanced` | `Bilanciato` |
| `grade_granularity_balanced_hint` | `Crests, valleys & clear slope changes` | `Creste, valli e cambi netti di pendenza` |
| `grade_granularity_detailed` | `Detailed` | `Dettagliato` |
| `grade_granularity_detailed_hint` | `Includes shorter hills & rolling undulations` | `Include salite brevi e ondulazioni` |
| `terrain_tag_steep_climb` | `Steep Climb` | `Salita Ripida` |
| `terrain_tag_gentle_climb` | `Gentle Climb` | `Salita Leggera` |
| `terrain_tag_flat` | `Flat` | `Piano` |
| `terrain_tag_gentle_descent` | `Gentle Descent` | `Discesa Leggera` |
| `terrain_tag_steep_descent` | `Steep Descent` | `Discesa Ripida` |


---

## 20. Sprint 17 (v1.16) — Lap Inspector 15-Metric Parity & 1D Zoom, Pace + Heart Rate Defaults & Dashboard UX Polish

Sprint 17 brings full telemetry and ergonomic parity between **Tier 2 Chart 1 (`SynchronizedExplorerChart`)** and the **On-Demand Lap Inspector (`LapElevationOverlayChart`)**, updates fresh-activity chart defaults across both surfaces to **Pace + Heart Rate** (external mechanical load vs. internal cardiovascular load), adds independent scroll-safe `1.0×–16.0×` horizontal zoom to the Lap Inspector chart, and introduces two pure-UX responsiveness upgrades (**Immediate Upload Loading Feedback** and the **Exclusive 4-Tier Dashboard Accordion**).

Sprint 17 introduces **zero modifications** to any biomechanical, physiological, signal-cleaning, scoring, coaching, propulsion, TP-PLA auto-lapping, or External LLM export formula from Sections 1–19.

---

### 20.1 Lap Inspector (`LapElevationOverlayChart`) — Full 15-Metric Canonical Parity with Tier 2 Chart 1

#### 20.1.1 Canonical 15-Metric Ordering, Smoothing, Axis Spans, Units & Sensor Guards

Expand and reorder `LapOverlayMetric` from `10` streams to all **`15` canonical streams** in exact 1-to-1 ordering parity with `ExplorerMetric` (§15.1 & §18.3.5: **Speed & Terrain → Cardio & Power → Biomechanics & Spring-Mass**).

Because the Lap Inspector examines a single lap (typically `400 m`–`1600 m`), retain §11.4.2's **lap-clamped light smoothing windows** (strictly clamped to `[0, N_lap - 1]`, zero cross-lap bleeding):
- **Stage 3 spatial grade (direct, zero double-smoothing)**: `grade`
- **3-second centered moving average (`[max(0, j - 1), min(n - 1, j + 1)]`)**: `heartRate`
- **5-second centered moving average (`[max(0, j - 2), min(n - 1, j + 2)]`)**: `pace`, `gap`, `efGap`, `power`, `reGap`, `cadence`, `stepLength`, `gct`, `flightTime`, `kLeg`, `verticalOscillation`, `gctBalance`
- **30-second block-clamped rolling average (`SamplePoint.smoothedHipDrivePercent`, `>= 5` active RD samples per §18.3.5)**: `hipDrivePercent`

**Unified Accent Palette & Sensor-Availability Parity**:
- Adopt the exact `explorerMetricColor` 15-color dark-lab palette across both Tier 2 Chart 1 and the Lap Inspector so every stream carries identical visual identity dashboard-wide.
- Standardize availability across all 15 `LapOverlayMetric` streams to **`validCount >= 2`** finite valid points in the lap (matching `ExplorerTrackService`, preventing single-point degenerate traces).
- **Elevation Dependency Rule**: Strictly mirror `ExplorerMetric.requiresElevation`: ONLY `gap` and `grade` require `hasValidElevationStream == true`. On indoor/no-elevation runs (`gradePercent == 0.0` $\implies GCF = 1.0 \implies v_{\text{GAP}} \equiv v$), `efGap` degrades accurately to flat Efficiency Factor ($60 v / \text{HR}$) and `reGap` degrades accurately to flat Running Effectiveness ($m \cdot v / P$).
- **Stop / Pause Stroke-Break Gating (`v >= 1.80 m/s`)**: For all speed-dependent derived streams (`pace`, `gap`, `efGap`, `reGap`, `stepLength`, and `flightTime`), average strictly over window samples with `w.speedMs >= 1.80` and emit `null` whenever the current sample has `s.speedMs < 1.80`. This breaks strokes cleanly across traffic lights and pauses so zero-speed stops or walking double-support (`t_f = 0 ms`) never collapse the lap Y-axis scale.

| # | Canonical ID (`LapOverlayMetric`) | Parity ID (`ExplorerMetric`) | Display Label (`EN` / `IT`) | Accent Hex | Smoothing & Gating (Lap-Clamped) | Unit & Readout Format | Right Axis Tick Format | Y-Axis Orientation, Min Span & Ref Lines | Sensor-Availability Guard |
| :-: | :--- | :--- | :--- | :---: | :--- | :--- | :---: | :--- | :--- |
| 1 | `pace` | `pace` | `Pace` / `Passo` | `#0EA5E9` | 5 s mean of `paceSecPerKm` (`v >= 1.80`, clamped `[150, 600] s/km`; `null` if `v < 1.80`) | `m:ss /km` | `m:ss` | **INVERTED** (faster ↑); min span $\ge 30.0\text{ s/km}$; `>= 0` | `validCount >= 2` |
| 2 | `gap` | `gap` | `GAP` / `GAP` | `#38BDF8` *(sole `#22D3EE`)* | 5 s mean of `gapPaceSecPerKm` (`v >= 1.80`, clamped `[150, 600] s/km`; `null` if `v < 1.80`) | `m:ss /km` | `m:ss` | **INVERTED** (faster ↑); min span $\ge 30.0\text{ s/km}$; `>= 0` *(unified axis w/ `pace` per §14.4.2)* | `hasValidElevationStream && validCount >= 2` |
| 3 | `grade` | `grade` | `Grade` / `Pendenza` | `#A3E635` | Direct Stage 3 `gradePercent` (`[-30, +30]%`) | `+g.g%` | `+g.g%` | Standard; span $\supseteq [-3.0\%, +3.0\%]$; dashed **`0.0%`** flat ref line | `hasValidElevationStream && validCount >= 2` |
| 4 | `heartRate` | `heartRate` | `Heart Rate` / `Freq. Cardiaca` | `#EF4444` | 3 s mean of finite `heartRateBpm > 0` | `{int} bpm` | `{int}` | Standard; min span $\ge 10.0\text{ bpm}$; `>= 0` | `validCount >= 2` |
| 5 | **`efGap`** *(NEW)* | `efGap` | `EF (GAP)` / `EF (GAP)` | `#F472B6` | 5 s mean of `efficiencyFactorGap > 0` (`v >= 1.80`; `null` if `v < 1.80`) | `{0.00} m/min/bpm` | `{0.00}` | Standard; min span $\ge 0.15\text{ m/min/bpm}$; `>= 0` | `validCount >= 2` (Speed + HR) |
| 6 | `power` | `power` | `Power` / `Potenza` | `#F59E0B` | 5 s mean of finite `powerWatts >= 0` | `{int} W` | `{int}` | Standard; min span $\ge 30.0\text{ W}$; `>= 0` | `validCount >= 2` |
| 7 | **`reGap`** *(NEW)* | `reGap` | `RE (GAP)` / `RE (GAP)` | `#FB923C` | 5 s mean of `gradeAdjustedRunningEffectiveness > 0` (`v >= 1.80`; `null` if `v < 1.80`) | `{0.00} kg/N` | `{0.00}` | Standard; min span $\ge 0.05\text{ kg/N}$; `>= 0` | `validCount >= 2` (Power + Speed) |
| 8 | `cadence` | `cadence` | `Cadence` / `Cadenza` | `#6366F1` | 5 s mean of finite `cadenceSpm > 0` | `{int} spm` | `{int}` | Standard; min span $\ge 10.0\text{ spm}$; `>= 0` | `validCount >= 2` |
| 9 | **`stepLength`** *(NEW)* | `stepLength` | `Step Length` / `Falcata` | `#818CF8` | 5 s mean of `stepLengthM > 0` (`stepLengthMm / 1000`, `v >= 1.80`; `null` if `v < 1.80`) | `{0.00} m` | `{0.00}` | Standard; min span $\ge 0.10\text{ m}$; `>= 0` | `validCount >= 2` (RD or Speed + Cadence) |
| 10 | `gct` | `gct` | `GCT` / `TCS` | `#8B5CF6` | 5 s mean of finite `stanceTimeMs > 0` | `{int} ms` | `{int}` | Standard; min span $\ge 20.0\text{ ms}$; `>= 0` | `validCount >= 2` (RD) |
| 11 | **`flightTime`** *(NEW)* | `flightTime` | `Flight Time` / `Volo` | `#C084FC` | 5 s mean of `flightTimeMs >= 0` (`v >= 1.80`; `null` if `v < 1.80`) | `{int} ms` | `{int}` | Standard; min span $\ge 15.0\text{ ms}$; `>= 0` | `validCount >= 2` (RD: GCT + Cadence) |
| 12 | `kLeg` | `legStiffness` | `Leg Stiffness` / `Rigidezza (k_leg)` | `#10B981` | 5 s mean of finite `legStiffnessKNm > 0` | `{0.00} kN/m` | `{0.0}` | Standard; min span $\ge 2.0\text{ kN/m}$; `>= 0` | `validCount >= 2` (RD) |
| 13 | **`verticalOscillation`** *(NEW)* | `verticalOscillation` | `Vertical Osc.` / `Osc. Verticale` | `#34D399` | 5 s mean of finite `verticalOscillationCm > 0` (`verticalOscillationMm / 10`) | `{0.0} cm` | `{0.0}` | Standard; min span $\ge 1.0\text{ cm}$; `>= 0` | `validCount >= 2` (RD) |
| 14 | `gctBalance` | `gctBalance` | `L/R Balance` / `Bilanc. S/D` | `#2DD4BF` | 5 s mean of finite `stanceTimeBalancePercent > 0` (`% Left`) | `{0.0}% L / {0.0}% R` | `{0.0}%` | Standard; clamped $\supseteq [49.5\%, 50.5\%]$; dashed **`50.0%`** symmetry ref line | `validCount >= 2` (Bilateral RD) |
| 15 | `hipDrivePercent` | `hipDrivePercent` | `Hip Drive %` / `Spinta Anca %` | `#14B8A6` | Direct `smoothedHipDrivePercent` (30 s block-clamped, `>= 5` RD samples, §18.3.5) | `Hip {X}% / Leg {Y}%` *(IT: `Anca {X}% / Gamba {Y}%`)* | `{int}%` | Standard; fixed **`[0.0%, 100.0%]`**; dashed **`50.0%`** equilibrium ref line | `hasPropulsionData && validCount >= 2` |

- **Secondary Range Pill Formatting (for Overlay #2)**:
  - `efGap`: `{min.toStringAsFixed(2)}–{max.toStringAsFixed(2)} m/min/bpm`
  - `reGap`: `{min.toStringAsFixed(2)}–{max.toStringAsFixed(2)} kg/N`
  - `stepLength`: `{min.toStringAsFixed(2)}–{max.toStringAsFixed(2)} m`
  - `flightTime`: `{min.round()}–{max.round()} ms`
  - `verticalOscillation`: `{min.toStringAsFixed(1)}–{max.toStringAsFixed(1)} cm`
- **Max-2 FIFO & Unified `{pace, gap}` Axis Invariant**: Retain §11.4.3's strict Max-2 FIFO replacement queue (`0`, `1`, or `2` active overlays atop Left-Axis Elevation) and §14.4.2's mandatory single unified inverted Right Y-Axis (`minSpan >= 30.0 s/km`, union bounds) whenever `{pace, gap}` are active simultaneously in either order.

#### 20.1.2 Independent Scroll-Safe 1D Horizontal Zoom (`1.0×–16.0×`) & Synchronized GPS Map Scrub

Extend §14.3.1's unified scroll-safe zoom contract (and PRD §21.4 bottom-anchored `ChartZoomToolbar` placement) to `LapElevationOverlayChart`:

1. **Zoom Range & Bottom-Anchored Controls**:
   - Continuous 1D horizontal scale factor $z \in [1.0,\; 16.0]$ (`1.0×` = full inspected lap $[0, D_{\text{lap}}]$; `16.0×` = `6.25%` visible lap distance — enabling sub-`65 m` inspection on a `1 km` lap or `~1.8 km` inspection on a `28.9 km` single-lap canvas).
   - Bottom-anchored zoom strip directly beneath the plot canvas (`ChartZoomViewportBar` + right-aligned `ChartZoomToolbar` `- | {z}× | + | Reset` with `Ctrl/⌘ + Scroll` tooltip, matching `SynchronizedExplorerChart` and all Tier 3 zoomable charts).
2. **Scroll-Safe Gesture Discipline (`US-13`)**:
   - Mouse-wheel focal zoom activates **if and only if** `Ctrl` or `Cmd (⌘)` is pressed; unmodified vertical wheel scrolling MUST always bubble cleanly to the Lap Inspector drawer/sheet scroll container.
   - Focal zoom anchors strictly on cursor local fraction $u_{\text{plot}} \in [0.0, 1.0]$:
     $$u'_0 = \text{clamp}\!\left(u_0 + u_{\text{plot}} \cdot \left(\frac{1}{z} - \frac{1}{z'}\right),\; 0.0,\; 1.0 - \frac{1}{z'}\right)$$
   - Supports two-finger pinch-to-zoom on touch/trackpad and clamped horizontal drag-to-pan within $[0.0,\; 1.0 - 1/z]$ when $z > 1.0$.
3. **Strict Decoupling from GPS Map Zoom**:
   - Chart zoom (`z`, `u_0`) MUST operate 100% independently of the GPS map viewport zoom/pan (`LapGpsMapView`) — zooming the telemetry chart never rescales or re-centers the map, and zooming/panning the map never alters chart zoom.
4. **Zoom-Aware Chart-to-Map Scrub Synchronization Invariant**:
   - Let the visible normalized lap window be $[u_0,\; u_1]$ where $u_1 = u_0 + 1/z \le 1.0$.
   - When hovering/scrubbing at plot-local fraction $u_{\text{plot}} = \text{clamp}((x_{\text{cursor}} - x_{\text{left}}) / W_{\text{plot}},\; 0.0,\; 1.0)$, compute the **true lap-normalized fraction** before invoking `LapInspectorService.resolveScrub(data, u_lap)`:
     $$u_{\text{lap}} = u_0 + \frac{u_{\text{plot}}}{z} \in [u_0,\; u_1] \subseteq [0.0,\; 1.0]$$
   - Render the vertical crosshair strictly at $x_{\text{crosshair}} = x_{\text{left}} + \big((u_{\text{lap}} - u_0) \cdot z\big) \cdot W_{\text{plot}}$ (clipped to `[x_left, x_right]`).
   - Guarantees pinpoint accuracy of the GPS map scrub beacon and live telemetry readout strip across the entire `1.0×–16.0×` zoom range.
5. **Zoom-Invariant Global Lap Y-Axes & Lap-Switch Reset**:
   - Keep Left-Axis Elevation (`12.0 m` minimum span floor) and all active overlay Y-axes locked to the **full inspected lap's global bounds** during zoom/pan so climb relief and effort magnitudes are never distorted.
   - Switching to a different lap (`Prev` / `Next` or clicking another Tier 4 row) resets chart zoom cleanly to `1.0×` (`u_0 = 0.0`) while preserving still-available active overlay chips.

---

### 20.2 Deterministic `[pace, heartRate]` Default Track & Overlay Fallback Chain (Tier 2 Chart 1 & Lap Inspector)

#### 20.2.1 Scientific & Coaching Rationale

Superseding §14.4.2 & §15.2's `[pace, gap]` default, fresh-activity load on **both Tier 2 Chart 1 (`SynchronizedExplorerChart`) and the Lap Inspector (`LapElevationOverlayChart`)** defaults to **`[pace, heartRate]`**:
- Pairing **external mechanical output (Pace)** directly against **internal cardiovascular cost (Heart Rate)** is the foundational endurance-coaching lens across both flat/indoor and hilly outdoor runs, immediately exposing aerobic cardiac drift, uphill effort spikes, interval HR kinetics, and late-run deceleration without requiring manual track changes.
- Because `Pace` and `Heart Rate` are available across `.fit`, `.tcx`, outdoor, and indoor treadmill files, the athlete experiences one consistent default across virtually every workout.

#### 20.2.2 Identical 6-Step Deterministic Fallback Chain

Both `ExplorerTrackService.defaultTracksFor(availability)` and `LapInspectorService.defaultOverlaysFor(data)` MUST evaluate the exact same deterministic cascade on **fresh activity load**:

1. **`pace` AND `heartRate` available** $\implies$ **`[pace, heartRate]`** *(Primary Default — applies to `24915433799.zip`, `25271317917.zip`, `25136401457.zip`, and indoor treadmill runs with HR)*
2. **Else if `pace` AND `gap` available** *(no-HR outdoor file)* $\implies$ **`[pace, gap]`** *(activates unified inverted Pace+GAP scale)*
3. **Else if `pace` available** *(no-HR indoor / no-elevation file)* $\implies$ **`[pace]`**
4. **Else if `heartRate` available** *(no-speed / stationary HR-only lap or file)* $\implies$ **`[heartRate]`**
5. **Else if `gap` available** $\implies$ **`[gap]`**
6. **Else** $\implies$ first metric $m$ in the canonical 15-metric order (`values`) with `isAvailable == true` (`[m]`); if none are available, return `[]`.

#### 20.2.3 Axis Framing & Selection Continuity Rules

- **Tier 2 Chart 1 Default Framing (`[pace, heartRate]`)**: `pace` plots on the **Left Y-Axis** (solid `#0EA5E9`, **INVERTED** with mandatory `min/km ↑ faster` / `min/km ↑ più veloce` cue per §15.3.3); `heartRate` plots on the **Right Y-Axis** (dashed `[5, 3]` `#EF4444`, non-inverted `bpm`).
- **Lap Inspector Default Framing (`[pace, heartRate]`)**: Elevation backdrop owns the **Left Y-Axis** (`m`); `pace` owns the **Right Y-Axis** (solid `#0EA5E9`, **INVERTED**); `heartRate` plots as Overlay #2 on its independent auto-scaled range (dashed `[5, 3]` `#EF4444`, with `min–max bpm` range pill).
- **Phase-Filter / Lap-Edit Continuity**: Changing lap phase filters, editing laps, or navigating between laps inside the **same loaded activity** preserves the user's currently chosen metrics, pruning only metrics that become unavailable (and invoking the fallback chain only if a previously non-empty selection loses every active metric). Loading a **new activity file** resets both charts cleanly via the 6-step default chain.
- **Unified `{pace, gap}` Preserved**: Whenever the user selects `{pace, gap}` together in either order, both charts continue to merge them onto a single unified inverted `min/km` axis (§14.4.2 & §15.3.2).

---

### 20.3 Pure-UX Improvements (Zero Domain Math Impact) & Sprint 1–16 Invariance

1. **Immediate Upload Loading Feedback (Home Page & Top Bar)**:
   - Triggering a spinner + localized status message immediately upon file selection/drop (prior to async ZIP/FIT/TCX byte decoding and analysis) is strictly a presentation-layer responsiveness improvement and performs zero alteration to `.fit`/`.tcx`/`.zip` parsing or Stage 1–3 signal cleaning.
2. **Exclusive 4-Tier Dashboard Accordion**:
   - Rendering TIER 1–4 as an exclusive accordion (TIER 1 expanded by default on new file load; clicking an inactive tier switches cleanly to it; clicking the currently active tier collapses it; `LlmPromptExportCard` remains independently mounted at the dashboard footer) is purely a layout container.
   - All analytical outputs (Health Scores, 16 KPIs, Virtual Coach, Charts 1–8, Tier 4 splits, Lap Inspector, and External LLM Export) remain **100% invariant** regardless of which tier is currently expanded or collapsed.

---

### 20.4 Pre-Demo Validation Matrix (`DREV-17`) & Bilingual Glossary

#### 20.4.1 Mandatory Pre-Demo Validation Matrix (`DREV-17`)

Before signing off `APPROVED_FOR_DEMO`, `DREV-17` will verify:

1. **100% Sprint 1–16 Tri-Fixture Mathematical & Analytical Invariance**:
   - `test/fixtures/24915433799.zip` (`29/29`): **`84 / 100`** (`81/85/84/86`), `28.90 km`, `Avg Pace 5:13 /km`, `GAP 5:09 /km`, `Pa:Hr 4.20%`, `BFDI 0.9 / 100`, Propulsion `62.43% Hip / 37.57% Leg`, TP-PLA `Balanced` `~6–14` clean macro laps.
   - `test/fixtures/25271317917.zip` (`Active`-Only `L2, L4, L6, L8`): **`71 / 100`**, `6.38 km`, `Avg Pace / GAP 4:26 /km`, `Work-Bout Pa:Hr 0.80%`, Propulsion `31.37% Hip`.
   - `test/fixtures/25136401457.zip` (TCX `27/27`, No RD / No Power): **`83 / 100`** (`2/4` pillars), Propulsion `null`.
   - External LLM Export (`Sprint 14`): 100% zero-derived-leak and zero-privacy-leak parity.
2. **Default `[pace, heartRate]` & Fallback Counter-Tests (Both Chart 1 & Lap Inspector)**:
   - Fresh load of `24915433799.zip`, `25271317917.zip`, and `25136401457.zip`: both Tier 2 Chart 1 and Lap Inspector default to **`[pace, heartRate]`** (Pace inverted on primary axis with direction cue, HR non-inverted dashed secondary).
   - Synthetic counter-tests verify all 6 fallback branches: (a) Outdoor w/ HR $\rightarrow$ `[pace, heartRate]`, (b) Indoor w/ HR (no elevation) $\rightarrow$ `[pace, heartRate]` (`gap` & `grade` disabled; `efGap` available!), (c) Outdoor no-HR $\rightarrow$ `[pace, gap]` (unified inverted axis), (d) Indoor no-HR $\rightarrow$ `[pace]`, (e) Stationary HR-only $\rightarrow$ `[heartRate]`.
3. **Lap Inspector 15-Metric Parity & Sensor-Guard Audit**:
   - All `15` chips render in canonical `ExplorerMetric` order on `24915433799.zip` and `25271317917.zip` (all `15/15` enabled on RD+Power FIT laps).
   - On TCX `25136401457.zip` (GPS + Alt + HR + Cadence; no Power, no RD): `pace`, `gap`, `grade`, `heartRate`, `efGap`, `cadence`, `stepLength` (`7/15`) are **enabled**; `power`, `reGap`, `gct`, `flightTime`, `kLeg`, `verticalOscillation`, `gctBalance`, `hipDrivePercent` (`8/15`) are cleanly **disabled** with localized sensor tooltips.
   - Verify stop/pause gating (`v < 1.80 m/s` emits `null` for `efGap`, `reGap`, `stepLength`, `flightTime`), exact minimum axis spans (`0.15`, `0.05`, `0.10`, `15.0`, `1.0`), and unified `{pace, gap}` inverted Right Y-Axis preservation when the user taps `GAP` + `Pace`.
4. **Lap Inspector 1D Zoom (`1.0×–16.0×`) & Synchronized Map Scrub Audit**:
   - Unit & widget tests verify zoom bounds `[1.0×, 16.0×]`, unmodified wheel pass-through (zero scroll trap), focal cursor stability, strict independence from map zoom, zoom-aware scrub mapping $u_{\text{lap}} = u_0 + u_{\text{plot}} / z$ producing exact beacon coordinates on the GPS map, and auto-reset to `1.0×` on lap change.
5. **Visual & Responsive Audit (`1440 px` Desktop & `375 px` Mobile, `EN` & `IT`)**:
   - Verify Exclusive 4-Tier Accordion (TIER 1 open by default, independent footer LLM Export card, clean collapse/expand), immediate loading state rendering, crisp 15-chip wrap layout in Lap Inspector with zero overflow or missing-glyph `▯` boxes, and authentic bilingual `EN`/`IT` labels.

#### 20.4.2 Canonical Bilingual (`en` / `it`) Sprint 17 UI Glossary

| Localization Key | English (`en`) | Italian (`it`) |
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
