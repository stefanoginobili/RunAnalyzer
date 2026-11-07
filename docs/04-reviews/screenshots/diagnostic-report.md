# RunAnalyzer Biomechanical & Physiological Diagnostic Report

> **Generated**: 2026-11-07T15:08:38.524527Z  
> **Activity File**: `24915433799_ACTIVITY.fit` (419.9 KB)  
> **Active Runner Profile**: `Default Runner (Epix 2 Pro + HRM-200 + RD Pod)` (mass=91.0 kg, height=172.0 cm, L0=0.80 m)

---
## 1. Executive Summary & Health Pillar Scores

| Health Pillar | Score (0-100) | Status |
| :--- | :---: | :--- |
| **Overall Biomechanical Health** | **81 / 100** | Optimal (Green) |
| Spring-Mass Elasticity | 70 / 100 | Monitor (Amber) |
| Gait & Propulsion Economy | 75 / 100 | Monitor (Amber) |
| Bilateral Symmetry | 90 / 100 | Optimal (Green) |
| Cardiovascular & Neuromuscular Durability | 90 / 100 | Optimal (Green) |

---
## 2. Telemetry Ingestion, Sensor Discovery & Signal Hygiene

- **Total Records Parsed**: 9068 samples
- **Active Running Samples (Stage 2 Gate)**: 9012 samples (150.2 min)
- **Steady Cardio Samples (10-min Warmup Gate)**: 8413 samples
- **Total Distance Covered**: 28.90 km
- **Elevation Gain / Loss**: +297 m / -295 m

### Discovered Hardware Sensors:
- **Garmin Epix 2 Pro**: DevType 5, Mfg 1, Prod 4313, SN 3467387796, SW 27.18
- **Garmin HRM-200 Chest Strap**: DevType 1, Mfg 1, Prod 4606, SN 3630688735, SW 5.1
- **Garmin Running Dynamics Pod (Waist CoM Tier 1)**: DevType 30, Mfg 1, Prod 2593, SN 3391373735, SW 2.4

---
## 3. Biomechanical & Physiological Metric Diagnostics

*Spring-mass stiffness computed via Morin (2005) sine-wave ground reaction force formulation.*

| Category | Metric | Mean | Min / Max | p5 / p50 / p95 | Status Zone |
| :--- | :--- | :---: | :---: | :---: | :---: |
| Pace | Running Pace | 5:15 /km | 3:06 /km / 7:40 /km | 4:48 /km / 5:14 /km / 5:41 /km | Optimal |
| Pace | Grade-Adjusted Pace (GAP) | 5:15 /km | 2:48 /km / 10:17 /km | 4:22 /km / 5:12 /km / 6:13 /km | Optimal |
| Physiology | Heart Rate (bpm) | 153.57 | 73.00 / 171.00 | 143.00 / 155.00 / 163.00 | Optimal |
| Power | Running Power (W) | 395.64 | 223.00 / 803.00 | 339.00 / 391.00 / 466.00 | Optimal |
| Economy | Running Effectiveness (RE_GAP) | 0.75 | 0.25 / 1.93 | 0.59 / 0.75 / 0.88 | Action Needed |
| Economy | Specific Mech. Cost (J/kg/m) | 1.37 | 0.61 / 2.38 | 1.17 / 1.35 / 1.63 | Optimal |
| Temporal | Cadence (spm) | 178.39 | 136.00 / 208.00 | 171.00 / 179.00 / 185.00 | Optimal |
| Temporal | Ground Contact Time (ms) | 259.67 | 197.00 / 437.00 | 242.00 / 259.00 / 278.00 | Monitor |
| Temporal | Flight Time (ms) | 76.91 | 0.00 / 193.96 | 60.82 / 76.98 / 91.86 | Optimal |
| Temporal | Step Duty Factor (%) | 77.16 | 55.71 / 100.00 | 72.79 / 77.13 / 81.88 | Monitor |
| Spring-Mass | Peak vGRF (N) | 1819.35 | 1401.79 / 2516.07 | 1712.00 / 1817.36 / 1925.88 | Optimal |
| Spring-Mass | Peak vGRF (BW) | 2.04 | 1.57 / 2.82 | 1.92 / 2.04 / 2.16 | Optimal |
| Spring-Mass | Leg Stiffness k_leg (kN/m) | 10.81 | 2.28 / 17.14 | 9.26 / 10.79 / 12.54 | Monitor |
| Spring-Mass | Norm. Leg Stiffness (kN/m/kg) | 0.12 | 0.03 / 0.19 | 0.10 / 0.12 / 0.14 | Monitor |
| Spring-Mass | Vertical Stiffness k_vert (kN/m) | 33.98 | 21.92 / 47.13 | 31.07 / 34.03 / 36.68 | Optimal |
| Spatial | Step Length (m) | 1.07 | 0.64 / 2.41 | 0.97 / 1.07 / 1.17 | Optimal |
| Spatial | Vertical Oscillation (cm) | 7.40 | 3.12 / 17.17 | 6.15 / 7.12 / 9.37 | Optimal |
| Spatial | Vertical Ratio (%) | 6.72 | 3.68 / 11.21 | 5.65 / 6.53 / 8.37 | Optimal |
| Spatial | Overstriding Risk Index (ORI) | 27.33 | 0.00 / 100.00 | 14.48 / 26.65 / 41.08 | Monitor |
| Symmetry | GCT Balance (% Left) | 49.25 | 41.62 / 57.68 | 47.31 / 49.34 / 51.03 | Optimal |
| Symmetry | Contact Time Delta (ms) | 5.48 | 0.00 / 43.16 | 0.39 / 4.44 / 14.04 | Monitor |

---
## 4. Durability, Decoupling & Late-Run Fatigue Drift

### Aerobic Decoupling (H1 vs H2):
- **Pa:Hr Decoupling**: 4.20% (EF_GAP: 1.29 -> 1.23 m/beat)
- **Pw:Hr Decoupling**: 8.26% (EF_Power: 2.67 -> 2.44 W/bpm)

### Biomechanical Fatigue Drift (Iso-Pace T1 [10-35%] -> T3 [70-95%]):
- **Composite BFDI**: 0.9 / 100
- **Leg Stiffness Decay (Δk_leg)**: -0.18%
- **GCT Inflation (Δt_c)**: -1.62%
- **Vertical Ratio Drift (ΔVR)**: -11.94%
- **Asymmetry Drift Shift (Δ|AI_GCT|)**: -0.17%

---
## 5. Speed-Stratified Pace Buckets

| Pace Bucket | Samples | Mean Speed | Cadence (spm) | SPM Ref | GCT (ms) | GCT Ref | Step Length | Vert Osc | Leg Stiffness |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 3:00 - 3:15 | 8 | 5.33 m/s | 196.3 | 186.7 | 219.8 | 197.0 | 1.57 m | 7.9 cm | 6.52 kN/m |
| 3:30 - 3:45 | 11 | 4.59 m/s | 179.5 | 181.8 | 261.2 | 214.9 | 1.63 m | 8.3 cm | 6.48 kN/m |
| 3:45 - 4:00 | 13 | 4.31 m/s | 185.2 | 180.0 | 242.1 | 221.7 | 1.36 m | 8.5 cm | 7.86 kN/m |
| 4:15 - 4:30 | 76 | 3.78 m/s | 182.4 | 176.6 | 246.4 | 234.3 | 1.26 m | 8.0 cm | 9.42 kN/m |
| 4:30 - 4:45 | 205 | 3.58 m/s | 182.4 | 175.3 | 249.8 | 239.1 | 1.16 m | 7.4 cm | 9.86 kN/m |
| 4:45 - 5:00 | 1113 | 3.40 m/s | 181.1 | 174.1 | 252.4 | 243.3 | 1.13 m | 7.1 cm | 10.41 kN/m |
| 5:00 - 5:15 | 3232 | 3.25 m/s | 179.5 | 173.1 | 258.1 | 247.1 | 1.09 m | 7.2 cm | 10.64 kN/m |
| 5:15 - 5:30 | 3044 | 3.11 m/s | 177.3 | 172.2 | 261.3 | 250.4 | 1.05 m | 7.6 cm | 11.05 kN/m |
| 5:30 - 5:45 | 1019 | 2.97 m/s | 175.2 | 171.3 | 267.9 | 253.7 | 1.02 m | 7.8 cm | 11.18 kN/m |
| 5:45 - 6:00 | 166 | 2.86 m/s | 174.3 | 170.6 | 269.8 | 256.4 | 0.98 m | 7.5 cm | 11.62 kN/m |
| 6:00 - 6:15 | 38 | 2.72 m/s | 171.1 | 169.7 | 270.9 | 259.7 | 0.95 m | 7.6 cm | 12.29 kN/m |
| 6:15 - 6:30 | 28 | 2.62 m/s | 170.6 | 169.0 | 276.4 | 262.2 | 0.90 m | 6.7 cm | 12.36 kN/m |
| 6:30 - 6:45 | 15 | 2.52 m/s | 171.1 | 168.4 | 285.4 | 264.6 | 0.89 m | 6.6 cm | 12.18 kN/m |
| 6:45 - 7:00 | 31 | 2.42 m/s | 169.7 | 167.7 | 278.6 | 267.0 | 0.86 m | 6.8 cm | 13.40 kN/m |
| 7:00 - 7:15 | 6 | 2.37 m/s | 169.2 | 167.4 | 281.3 | 268.1 | 0.83 m | 6.3 cm | 13.43 kN/m |

---
## 6. Auto 1 km Splits Table

| Split | Distance | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 1 km | 0.99 km | 5:25 /km | 5:37 /km | -0.8% | 129 | 403 | 0.67 | 172 | 1.07 | 268 | 81 | 76.8% | 9.0 | 8.2% | 49.9% | 10.65 | 31 |
| 2 km | 1.00 km | 5:17 /km | 5:38 /km | -1.5% | 146 | 408 | 0.66 | 173 | 1.09 | 270 | 77 | 77.9% | 9.1 | 8.1% | 49.8% | 10.05 | 34 |
| 3 km | 1.00 km | 5:29 /km | 5:19 /km | 0.5% | 148 | 406 | 0.70 | 174 | 1.05 | 268 | 77 | 77.7% | 8.7 | 8.1% | 49.8% | 10.78 | 28 |
| 4 km | 1.00 km | 5:27 /km | 5:13 /km | 0.7% | 150 | 406 | 0.72 | 175 | 1.04 | 266 | 76 | 77.8% | 8.3 | 7.8% | 49.3% | 10.90 | 27 |
| 5 km | 1.00 km | 5:25 /km | 5:11 /km | 0.7% | 152 | 405 | 0.73 | 175 | 1.06 | 263 | 79 | 76.9% | 8.2 | 7.7% | 49.3% | 11.04 | 27 |
| 6 km | 1.00 km | 5:16 /km | 5:00 /km | 1.0% | 153 | 410 | 0.74 | 177 | 1.06 | 256 | 83 | 75.4% | 8.1 | 7.5% | 49.1% | 11.39 | 23 |
| 7 km | 1.00 km | 5:16 /km | 4:58 /km | 1.0% | 149 | 406 | 0.76 | 179 | 1.06 | 261 | 74 | 78.0% | 7.4 | 6.8% | 48.6% | 10.73 | 27 |
| 8 km | 1.00 km | 5:12 /km | 4:36 /km | 2.2% | 157 | 444 | 0.75 | 180 | 1.07 | 267 | 67 | 79.9% | 7.2 | 6.6% | 49.0% | 10.14 | 31 |
| 9 km | 1.00 km | 4:59 /km | 5:29 /km | -1.9% | 152 | 385 | 0.73 | 179 | 1.11 | 254 | 81 | 75.8% | 7.6 | 6.6% | 49.2% | 10.64 | 27 |
| 10 km | 1.00 km | 5:09 /km | 5:20 /km | -0.8% | 149 | 395 | 0.72 | 179 | 1.09 | 261 | 74 | 77.8% | 7.3 | 6.5% | 49.7% | 10.46 | 29 |
| 11 km | 1.00 km | 5:00 /km | 4:58 /km | 0.1% | 152 | 411 | 0.74 | 183 | 1.09 | 253 | 76 | 77.0% | 7.0 | 6.3% | 48.1% | 10.70 | 26 |
| 12 km | 1.00 km | 4:56 /km | 5:19 /km | -1.4% | 153 | 404 | 0.71 | 183 | 1.11 | 255 | 74 | 77.6% | 7.2 | 6.3% | 48.8% | 10.31 | 32 |
| 13 km | 1.00 km | 5:04 /km | 4:55 /km | 0.4% | 153 | 411 | 0.76 | 182 | 1.09 | 257 | 74 | 77.8% | 7.0 | 6.2% | 48.2% | 10.54 | 29 |
| 14 km | 1.00 km | 5:03 /km | 5:33 /km | -2.0% | 151 | 375 | 0.74 | 182 | 1.10 | 257 | 73 | 77.8% | 7.1 | 6.3% | 49.0% | 10.47 | 29 |
| 15 km | 1.00 km | 5:08 /km | 5:01 /km | 0.4% | 156 | 400 | 0.76 | 178 | 1.10 | 263 | 75 | 77.9% | 7.3 | 6.4% | 49.3% | 10.24 | 31 |
| 16 km | 1.00 km | 5:13 /km | 4:58 /km | 0.8% | 156 | 395 | 0.79 | 177 | 1.08 | 258 | 81 | 76.3% | 7.2 | 6.4% | 49.1% | 10.89 | 26 |
| 17 km | 1.00 km | 5:13 /km | 4:57 /km | 0.9% | 156 | 385 | 0.80 | 179 | 1.07 | 257 | 78 | 76.7% | 6.9 | 6.2% | 48.6% | 11.01 | 25 |
| 18 km | 1.00 km | 5:24 /km | 5:07 /km | 0.9% | 155 | 384 | 0.78 | 179 | 1.04 | 260 | 75 | 77.7% | 6.9 | 6.5% | 49.2% | 11.22 | 24 |
| 19 km | 1.00 km | 5:17 /km | 5:00 /km | 1.0% | 155 | 384 | 0.79 | 180 | 1.05 | 255 | 78 | 76.5% | 6.8 | 6.3% | 49.2% | 11.47 | 22 |
| 20 km | 1.00 km | 5:16 /km | 4:42 /km | 2.0% | 157 | 418 | 0.78 | 180 | 1.05 | 259 | 76 | 77.5% | 6.7 | 6.2% | 48.7% | 11.01 | 26 |
| 21 km | 0.99 km | 5:16 /km | 5:26 /km | -0.8% | 157 | 365 | 0.77 | 179 | 1.06 | 258 | 77 | 77.1% | 7.0 | 6.4% | 49.2% | 11.12 | 26 |
| 22 km | 1.00 km | 5:17 /km | 5:27 /km | -0.6% | 154 | 371 | 0.75 | 178 | 1.06 | 258 | 78 | 76.7% | 6.9 | 6.4% | 49.7% | 11.14 | 26 |
| 23 km | 0.99 km | 4:55 /km | 5:06 /km | -0.7% | 158 | 407 | 0.74 | 181 | 1.14 | 250 | 81 | 75.6% | 7.0 | 6.0% | 49.7% | 10.76 | 29 |
| 24 km | 1.00 km | 4:53 /km | 4:56 /km | -0.2% | 158 | 408 | 0.76 | 183 | 1.12 | 251 | 78 | 76.2% | 6.9 | 6.0% | 49.1% | 10.53 | 27 |
| 25 km | 1.00 km | 5:13 /km | 5:32 /km | -1.2% | 159 | 380 | 0.72 | 179 | 1.08 | 258 | 78 | 76.8% | 7.1 | 6.4% | 49.8% | 10.89 | 28 |
| 26 km | 1.00 km | 5:07 /km | 5:31 /km | -1.5% | 157 | 375 | 0.74 | 179 | 1.09 | 261 | 74 | 77.9% | 7.0 | 6.2% | 48.7% | 10.30 | 30 |
| 27 km | 1.00 km | 5:13 /km | 5:22 /km | -0.5% | 160 | 369 | 0.77 | 179 | 1.07 | 257 | 79 | 76.4% | 7.2 | 6.4% | 49.5% | 11.07 | 25 |
| 28 km | 1.00 km | 5:43 /km | 5:02 /km | 2.3% | 163 | 383 | 0.79 | 175 | 1.00 | 267 | 76 | 77.9% | 7.0 | 6.9% | 50.2% | 11.59 | 23 |
| 29 km | 0.89 km | 5:25 /km | 5:06 /km | 1.1% | 161 | 382 | 0.79 | 176 | 1.05 | 260 | 81 | 76.3% | 7.2 | 6.6% | 50.1% | 11.36 | 24 |

---
## 7. 3-Layer Virtual Running Coach Prescriptions

### Confirmed Biomechanical Strengths:
- **Economical Vertical Ratio** (6.7% VR): Minimal vertical displacement is wasted relative to forward step progression, conserving carbohydrate fuel.

### [Monitor] Overstriding & Braking Mechanics Detected

**1. Plain-Language Diagnosis**:  
Your step length is disproportionately long for your current pace while your cadence is low. This means your foot is touching down too far in front of your hips (Center of Mass), creating a mechanical braking impulse on every step that lengthens Ground Contact Time and increases load on the shins, knees (patellofemoral joint), and hamstrings.

**2. In-Run Mental Cues**:
- *"Put your feet down underneath your hips, not out in front of your chest."*
- *"Think "quick, light taps" like running over hot coals or thin ice."*
- *"Lead forward from your ankles and sternum, letting your feet kiss the ground behind your knee line."*

**3. Corrective Drills & Strength Prescriptions**:
- Metronome +5% Cadence Progression: Increase cadence by just +5% (+8 spm) at the same pace for 3 x 3 min intervals during easy runs.
- Wall Lean / Falling Starts (4 x 20 m): Initiate forward propulsion from ankle dorsiflexion rather than reaching with the swing leg.
- Fast-Leg / Low-Knee Claw Drill (3 x 30 m): Pull the foot actively backward prior to ground contact (hamstring pawing pre-activation).

### [Monitor] Compliant / Collapsing Mid-Stance Leg Spring

**1. Plain-Language Diagnosis**:  
During stance (or in the final third of your run), your leg spring is yielding too much under load—Ground Contact Time rises while Flight Time shrinks. Instead of snapping back like a stiff carbon leaf spring via the Achilles tendon, your ankle and knee flex excessively at mid-stance, forcing your muscles to burn extra oxygen to lift you back up.

**2. In-Run Mental Cues**:
- *"Pre-tense your ankle just before your foot touches the ground (dorsiflexion pre-activation)."*
- *"Think "pop off the pavement"—spend as little time on the ground as possible without bouncing high."*
- *"Stand tall through your hips at mid-stance; don't let your pelvis sink."*

**3. Corrective Drills & Strength Prescriptions**:
- Ankle Ankling & Double-Contact Pogo Jumps (3 x 15 reps): Train stretch-shortening cycle (SSC) reflex stiffness in the soleus/gastrocnemius-Achilles complex.
- Heavy Slow Resistance (HSR) Bent-Knee (Soleus) & Straight-Leg Calf Raises (3 x 8–10 reps with 3s eccentric): Soleus supports up to 6–8x body weight during mid-stance and prevents GCT collapse under fatigue.

### [Action Needed] Aerobic Decoupling & Cardiovascular Drift (Pw:Hr 8.3%)

**1. Plain-Language Diagnosis**:  
In the second half of your run, your Heart Rate climbed significantly relative to your Grade-Adjusted Pace/Power (efficiency dropped by 8.3%). Your cardiovascular system had to pump more times per minute to produce the exact same mechanical output. This points to aerobic base fatigue (glycogen depletion in Type I slow-twitch fibers recruiting less-efficient Type IIa fibers) and/or dehydration-induced plasma volume loss.

**2. In-Run Mental Cues**:
- *"Start the first 20% of your run 5–8 sec/km more conservatively to preserve slow-twitch fiber economy."*
- *"Hydrate proactively on runs > 50 min (especially in warmer temperatures)."*
- *"When HR climbs late in the run, relax your shoulders, jaw, and hands and shorten your stride slightly rather than muscling through."*

**3. Corrective Drills & Strength Prescriptions**:
- Extend Zone 2 Aerobic Volume: Build mitochondrial capillary density with steady runs kept strictly below your aerobic threshold (LT1 ~ 75–80% HR_max) until decoupling stays < 3.5%.
- Progression Long Runs: Practice holding form stiffness (k_leg) during the final 15 min of long runs.

