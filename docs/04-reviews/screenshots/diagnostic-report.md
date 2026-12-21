# RunAnalyzer Biomechanical & Physiological Diagnostic Report

> **Generated**: 2026-12-21T20:04:13.672353Z  
> **Activity File**: `24915433799_ACTIVITY.fit` (419.9 KB)  
> **Active Runner Profile**: `Default Runner` (mass=91.0 kg, height=172.0 cm, L0=0.80 m)  
> **Session Run Type**: `Long Endurance Run (LL)` (Auto-detected: `Long Endurance Run (LL)`, Manual Override: false)  
> **Lap & Phase Filter**: `29/29` laps (28.90 of 28.90 km, 0 gap(s), Warm-Up Gate: 10 min)

---
## 1. Executive Summary & Health Pillar Scores

| Health Pillar | Score (0-100) | Status |
| :--- | :---: | :--- |
| **Overall Biomechanical Health** | **84 / 100** | Optimal (Green) |
| Spring-Mass Elasticity | 81 / 100 | Optimal (Green) |
| Gait & Propulsion Economy | 85 / 100 | Optimal (Green) |
| Bilateral Symmetry | 84 / 100 | Optimal (Green) |
| Cardiovascular & Neuromuscular Durability | 86 / 100 | Optimal (Green) |

---
## 2. Telemetry Ingestion, Sensor Discovery & Signal Hygiene

- **Total Records Parsed**: 9068 samples
- **Active Running Samples (Stage 2 Gate)**: 9012 samples (150.2 min)
- **Steady Cardio Samples (Adaptive Warmup Gate 10 min)**: 8413 samples
- **Analyzed Distance**: 28.90 km (Raw: 28.90 km)
- **Phase Filter State**: phases=[unstructured], discontinuities=0, workBoutDecoupling=false, shortWindow=false
- **Elevation Gain / Loss**: +297 m / -295 m

### Discovered Hardware Sensors & Auto-Inferred Placement:
- **Source Format**: `FIT` | **Primary Recorder**: `Garmin Epix Pro (Gen 2) 47mm` (SW 27.18)
- **HR Provenance**: `externalStrap` (`Garmin HRM 200`)
- **Placement Tier**: `tier1PelvicCoM` (`verified`, reason=`pelvicRdPod`, isStrydPower=false)
- **Garmin HRM 200** (externalHrStrap, ble): Mfg 1, Prod 4606, SW 5.10, Batt 50%
- **Garmin Running Dynamics Pod** (runningDynamicsPod, antPlus): Mfg 1, Prod 2593, SW 2.40, Batt status=3

---
## 3. Biomechanical & Physiological Metric Diagnostics

*Spring-mass stiffness computed via Morin (2005) sine-wave ground reaction force formulation.*

| Category | Metric | Mean | Min / Max | p5 / p50 / p95 | Status Zone |
| :--- | :--- | :---: | :---: | :---: | :---: |
| Pace | Running Pace | 5:15 /km | 3:06 /km / 7:40 /km | 4:48 /km / 5:14 /km / 5:41 /km | Optimal |
| Pace | Grade-Adjusted Pace (GAP) | 5:15 /km | 2:48 /km / 10:17 /km | 4:22 /km / 5:12 /km / 6:13 /km | Optimal |
| Physiology | Heart Rate (bpm) | 153.57 | 73.00 / 171.00 | 143.00 / 155.00 / 163.00 | Monitor |
| Power | Running Power (W) | 395.64 | 223.00 / 803.00 | 339.00 / 391.00 / 466.00 | Optimal |
| Economy | Running Effectiveness (RE_GAP) | 0.75 | 0.25 / 1.93 | 0.59 / 0.75 / 0.88 | Optimal |
| Economy | Specific Mech. Cost (J/kg/m) | 1.37 | 0.61 / 2.38 | 1.17 / 1.35 / 1.63 | Optimal |
| Temporal | Cadence (spm) | 178.39 | 136.00 / 208.00 | 171.00 / 179.00 / 185.00 | Optimal |
| Temporal | Ground Contact Time (ms) | 259.67 | 197.00 / 437.00 | 242.00 / 259.00 / 278.00 | Monitor |
| Temporal | Flight Time (ms) | 76.91 | 0.00 / 193.96 | 60.82 / 76.98 / 91.86 | Optimal |
| Temporal | Step Duty Factor (%) | 77.16 | 55.71 / 100.00 | 72.79 / 77.13 / 81.88 | Monitor |
| Spring-Mass | Peak vGRF (N) | 1819.35 | 1401.79 / 2516.07 | 1712.00 / 1817.36 / 1925.88 | Optimal |
| Spring-Mass | Peak vGRF (BW) | 2.04 | 1.57 / 2.82 | 1.92 / 2.04 / 2.16 | Optimal |
| Spring-Mass | Leg Stiffness k_leg (kN/m) | 10.81 | 2.28 / 17.14 | 9.26 / 10.79 / 12.54 | Optimal |
| Spring-Mass | Norm. Leg Stiffness (kN/m/kg) | 0.12 | 0.03 / 0.19 | 0.10 / 0.12 / 0.14 | Optimal |
| Spring-Mass | Vertical Stiffness k_vert (kN/m) | 33.98 | 21.92 / 47.13 | 31.07 / 34.03 / 36.68 | Optimal |
| Spatial | Step Length (m) | 1.07 | 0.64 / 2.41 | 0.97 / 1.07 / 1.17 | Optimal |
| Spatial | Vertical Oscillation (cm) | 7.40 | 3.12 / 17.17 | 6.15 / 7.12 / 9.37 | Optimal |
| Spatial | Vertical Ratio (%) | 6.72 | 3.68 / 11.21 | 5.65 / 6.53 / 8.37 | Optimal |
| Spatial | Overstriding Risk Index (ORI) | 14.81 | 0.00 / 100.00 | 2.33 / 12.20 / 35.11 | Optimal |
| Symmetry | GCT Balance (% Left) | 49.25 | 41.62 / 57.68 | 47.31 / 49.34 / 51.03 | Optimal |
| Symmetry | Contact Time Delta (ms) | 5.48 | 0.00 / 43.16 | 0.39 / 4.44 / 14.04 | Monitor |

---
## 4. Durability, Decoupling & Late-Run Fatigue Drift

### Aerobic Decoupling (H1 vs H2):
- **Pa:Hr Decoupling**: 4.20% (EF_GAP: 1.29 -> 1.23 m/beat, workBout=false, shortWindow=false)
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
| 1 km | 0.99 km | 5:26 /km | 5:38 /km | -0.8% | 129 | 403 | 0.67 | 172 | 1.07 | 268 | 81 | 76.8% | 9.0 | 8.2% | 49.9% | 10.65 | 28 |
| 2 km | 1.00 km | 5:18 /km | 5:38 /km | -1.5% | 146 | 408 | 0.66 | 173 | 1.09 | 270 | 77 | 77.9% | 9.1 | 8.1% | 49.8% | 10.05 | 29 |
| 3 km | 1.00 km | 5:27 /km | 5:17 /km | 0.5% | 148 | 406 | 0.70 | 174 | 1.05 | 268 | 77 | 77.7% | 8.7 | 8.1% | 49.8% | 10.78 | 20 |
| 4 km | 1.00 km | 5:26 /km | 5:12 /km | 0.7% | 150 | 406 | 0.72 | 175 | 1.04 | 266 | 76 | 77.8% | 8.3 | 7.8% | 49.3% | 10.90 | 17 |
| 5 km | 1.00 km | 5:23 /km | 5:10 /km | 0.7% | 152 | 405 | 0.73 | 175 | 1.06 | 263 | 79 | 76.9% | 8.2 | 7.7% | 49.3% | 11.04 | 18 |
| 6 km | 1.00 km | 5:18 /km | 5:01 /km | 1.0% | 153 | 410 | 0.74 | 177 | 1.06 | 256 | 83 | 75.4% | 8.1 | 7.5% | 49.1% | 11.39 | 13 |
| 7 km | 1.00 km | 5:16 /km | 4:58 /km | 1.0% | 149 | 406 | 0.76 | 179 | 1.06 | 261 | 74 | 78.0% | 7.4 | 6.8% | 48.6% | 10.73 | 12 |
| 8 km | 1.00 km | 5:11 /km | 4:34 /km | 2.2% | 157 | 444 | 0.75 | 180 | 1.07 | 267 | 67 | 79.9% | 7.2 | 6.6% | 49.0% | 10.14 | 17 |
| 9 km | 1.00 km | 4:59 /km | 5:28 /km | -1.9% | 152 | 385 | 0.73 | 179 | 1.11 | 254 | 81 | 75.8% | 7.6 | 6.6% | 49.2% | 10.64 | 13 |
| 10 km | 1.00 km | 5:07 /km | 5:18 /km | -0.8% | 149 | 395 | 0.72 | 179 | 1.09 | 261 | 74 | 77.8% | 7.3 | 6.5% | 49.7% | 10.46 | 14 |
| 11 km | 1.00 km | 5:01 /km | 4:59 /km | 0.1% | 152 | 411 | 0.74 | 183 | 1.09 | 253 | 76 | 77.0% | 7.0 | 6.3% | 48.1% | 10.70 | 10 |
| 12 km | 1.00 km | 4:56 /km | 5:19 /km | -1.4% | 153 | 404 | 0.71 | 183 | 1.11 | 255 | 74 | 77.6% | 7.2 | 6.3% | 48.8% | 10.31 | 17 |
| 13 km | 1.00 km | 5:08 /km | 5:00 /km | 0.4% | 153 | 411 | 0.76 | 182 | 1.09 | 257 | 74 | 77.8% | 7.0 | 6.2% | 48.2% | 10.54 | 15 |
| 14 km | 1.00 km | 5:01 /km | 5:30 /km | -2.0% | 151 | 375 | 0.74 | 182 | 1.10 | 257 | 73 | 77.8% | 7.1 | 6.3% | 49.0% | 10.47 | 14 |
| 15 km | 1.00 km | 5:04 /km | 4:57 /km | 0.4% | 156 | 400 | 0.76 | 178 | 1.10 | 263 | 75 | 77.9% | 7.3 | 6.4% | 49.3% | 10.24 | 18 |
| 16 km | 1.00 km | 5:13 /km | 4:58 /km | 0.8% | 156 | 395 | 0.79 | 177 | 1.08 | 258 | 81 | 76.3% | 7.2 | 6.4% | 49.1% | 10.89 | 15 |
| 17 km | 1.00 km | 5:16 /km | 5:00 /km | 0.9% | 156 | 385 | 0.80 | 179 | 1.07 | 257 | 78 | 76.7% | 6.9 | 6.2% | 48.6% | 11.01 | 11 |
| 18 km | 1.00 km | 5:23 /km | 5:06 /km | 0.9% | 155 | 384 | 0.78 | 179 | 1.04 | 260 | 75 | 77.7% | 6.9 | 6.5% | 49.2% | 11.22 | 10 |
| 19 km | 1.00 km | 5:15 /km | 4:58 /km | 1.0% | 155 | 384 | 0.79 | 180 | 1.05 | 255 | 78 | 76.5% | 6.8 | 6.3% | 49.2% | 11.47 | 8 |
| 20 km | 1.00 km | 5:19 /km | 4:44 /km | 2.0% | 157 | 418 | 0.78 | 180 | 1.05 | 259 | 76 | 77.5% | 6.7 | 6.2% | 48.7% | 11.01 | 12 |
| 21 km | 0.99 km | 5:11 /km | 5:20 /km | -0.8% | 157 | 365 | 0.77 | 179 | 1.06 | 258 | 77 | 77.1% | 7.0 | 6.4% | 49.2% | 11.12 | 12 |
| 22 km | 1.00 km | 5:16 /km | 5:26 /km | -0.6% | 154 | 371 | 0.75 | 178 | 1.06 | 258 | 78 | 76.7% | 6.9 | 6.4% | 49.7% | 11.14 | 12 |
| 23 km | 0.99 km | 4:54 /km | 5:04 /km | -0.7% | 158 | 407 | 0.74 | 181 | 1.14 | 250 | 81 | 75.6% | 7.0 | 6.0% | 49.7% | 10.76 | 15 |
| 24 km | 1.00 km | 4:55 /km | 4:58 /km | -0.2% | 158 | 408 | 0.76 | 183 | 1.12 | 251 | 78 | 76.2% | 6.9 | 6.0% | 49.1% | 10.53 | 11 |
| 25 km | 1.00 km | 5:10 /km | 5:29 /km | -1.2% | 159 | 380 | 0.72 | 179 | 1.08 | 258 | 78 | 76.8% | 7.1 | 6.4% | 49.8% | 10.89 | 15 |
| 26 km | 1.00 km | 5:09 /km | 5:33 /km | -1.5% | 157 | 375 | 0.74 | 179 | 1.09 | 261 | 74 | 77.9% | 7.0 | 6.2% | 48.7% | 10.30 | 15 |
| 27 km | 1.00 km | 5:14 /km | 5:23 /km | -0.5% | 160 | 369 | 0.77 | 179 | 1.07 | 257 | 79 | 76.4% | 7.2 | 6.4% | 49.5% | 11.07 | 11 |
| 28 km | 1.00 km | 5:42 /km | 4:58 /km | 2.3% | 163 | 383 | 0.79 | 175 | 1.00 | 267 | 76 | 77.9% | 7.0 | 6.9% | 50.2% | 11.59 | 13 |
| 29 km | 0.89 km | 5:27 /km | 5:07 /km | 1.1% | 161 | 382 | 0.79 | 176 | 1.05 | 260 | 81 | 76.3% | 7.2 | 6.6% | 50.1% | 11.36 | 13 |

---
## 6B. Included Laps Table

| Split | Orig | Phase | Raw Span | Distance | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 1 | 1 | interval | 0.00–1.00 km | 1.00 km | 5:26 /km | 5:38 /km | -0.8% | 129 | 403 | 0.67 | 172 | 1.07 | 268 | 81 | 76.8% | 9.0 | 8.2% | 49.9% | 10.65 | 28 |
| Lap 2 | 2 | interval | 1.00–2.00 km | 1.00 km | 5:18 /km | 5:38 /km | -1.5% | 146 | 408 | 0.66 | 173 | 1.09 | 270 | 77 | 77.9% | 9.1 | 8.1% | 49.8% | 10.05 | 29 |
| Lap 3 | 3 | interval | 2.00–3.01 km | 1.00 km | 5:26 /km | 5:17 /km | 0.5% | 148 | 406 | 0.70 | 174 | 1.05 | 268 | 77 | 77.7% | 8.7 | 8.1% | 49.8% | 10.78 | 20 |
| Lap 4 | 4 | interval | 3.01–4.00 km | 1.00 km | 5:26 /km | 5:12 /km | 0.7% | 150 | 406 | 0.72 | 175 | 1.04 | 266 | 76 | 77.8% | 8.3 | 7.8% | 49.3% | 10.90 | 17 |
| Lap 5 | 5 | interval | 4.00–5.00 km | 1.00 km | 5:23 /km | 5:10 /km | 0.7% | 152 | 405 | 0.73 | 175 | 1.06 | 263 | 79 | 76.9% | 8.2 | 7.7% | 49.3% | 11.03 | 18 |
| Lap 6 | 6 | interval | 5.00–6.00 km | 1.00 km | 5:18 /km | 5:01 /km | 1.0% | 153 | 410 | 0.74 | 177 | 1.06 | 255 | 84 | 75.4% | 8.1 | 7.5% | 49.1% | 11.40 | 13 |
| Lap 7 | 7 | interval | 6.00–7.00 km | 1.00 km | 5:16 /km | 4:58 /km | 1.0% | 149 | 406 | 0.76 | 179 | 1.07 | 261 | 74 | 78.0% | 7.4 | 6.8% | 48.6% | 10.72 | 12 |
| Lap 8 | 8 | interval | 7.00–8.00 km | 1.00 km | 5:11 /km | 4:34 /km | 2.2% | 157 | 444 | 0.75 | 180 | 1.07 | 267 | 67 | 79.9% | 7.2 | 6.6% | 49.0% | 10.14 | 17 |
| Lap 9 | 9 | interval | 8.00–9.00 km | 1.00 km | 4:59 /km | 5:28 /km | -1.9% | 152 | 385 | 0.73 | 179 | 1.11 | 254 | 81 | 75.8% | 7.6 | 6.6% | 49.2% | 10.64 | 13 |
| Lap 10 | 10 | interval | 9.00–10.01 km | 1.00 km | 5:06 /km | 5:18 /km | -0.8% | 149 | 395 | 0.72 | 179 | 1.09 | 261 | 74 | 77.8% | 7.2 | 6.5% | 49.7% | 10.46 | 14 |
| Lap 11 | 11 | interval | 10.01–11.00 km | 1.00 km | 5:02 /km | 5:00 /km | 0.1% | 152 | 412 | 0.74 | 183 | 1.09 | 253 | 75 | 77.0% | 7.0 | 6.3% | 48.1% | 10.70 | 10 |
| Lap 12 | 12 | interval | 11.00–12.01 km | 1.00 km | 4:56 /km | 5:19 /km | -1.4% | 153 | 404 | 0.71 | 183 | 1.12 | 255 | 74 | 77.6% | 7.2 | 6.3% | 48.8% | 10.31 | 17 |
| Lap 13 | 13 | interval | 12.01–13.01 km | 1.00 km | 5:08 /km | 5:00 /km | 0.4% | 153 | 411 | 0.76 | 182 | 1.09 | 257 | 74 | 77.8% | 7.0 | 6.2% | 48.2% | 10.54 | 15 |
| Lap 14 | 14 | interval | 13.01–14.01 km | 1.00 km | 5:01 /km | 5:30 /km | -2.0% | 152 | 375 | 0.74 | 182 | 1.10 | 257 | 73 | 77.8% | 7.1 | 6.3% | 49.0% | 10.47 | 14 |
| Lap 15 | 15 | interval | 14.01–15.01 km | 1.00 km | 5:04 /km | 4:57 /km | 0.4% | 156 | 400 | 0.76 | 178 | 1.10 | 263 | 75 | 77.9% | 7.3 | 6.4% | 49.3% | 10.24 | 18 |
| Lap 16 | 16 | interval | 15.01–16.00 km | 1.00 km | 5:13 /km | 4:58 /km | 0.8% | 156 | 395 | 0.79 | 177 | 1.08 | 258 | 81 | 76.3% | 7.2 | 6.4% | 49.1% | 10.90 | 15 |
| Lap 17 | 17 | interval | 16.00–17.00 km | 1.00 km | 5:16 /km | 5:00 /km | 0.9% | 156 | 385 | 0.80 | 179 | 1.07 | 257 | 78 | 76.7% | 6.9 | 6.2% | 48.6% | 11.01 | 11 |
| Lap 18 | 18 | interval | 17.00–18.00 km | 1.00 km | 5:23 /km | 5:06 /km | 0.9% | 155 | 384 | 0.78 | 179 | 1.04 | 260 | 75 | 77.7% | 6.9 | 6.5% | 49.2% | 11.23 | 10 |
| Lap 19 | 19 | interval | 18.00–19.00 km | 1.00 km | 5:15 /km | 4:58 /km | 1.0% | 155 | 384 | 0.79 | 180 | 1.05 | 255 | 78 | 76.5% | 6.8 | 6.3% | 49.2% | 11.47 | 8 |
| Lap 20 | 20 | interval | 19.00–20.01 km | 1.00 km | 5:19 /km | 4:44 /km | 2.0% | 157 | 418 | 0.78 | 180 | 1.05 | 259 | 76 | 77.5% | 6.7 | 6.2% | 48.7% | 11.01 | 12 |
| Lap 21 | 21 | interval | 20.01–21.01 km | 1.00 km | 5:11 /km | 5:20 /km | -0.8% | 157 | 365 | 0.77 | 179 | 1.06 | 258 | 77 | 77.0% | 7.0 | 6.4% | 49.2% | 11.12 | 12 |
| Lap 22 | 22 | interval | 21.01–22.00 km | 1.00 km | 5:16 /km | 5:26 /km | -0.6% | 154 | 371 | 0.75 | 178 | 1.06 | 258 | 78 | 76.7% | 7.0 | 6.4% | 49.7% | 11.14 | 12 |
| Lap 23 | 23 | interval | 22.00–23.01 km | 1.00 km | 4:54 /km | 5:05 /km | -0.7% | 158 | 407 | 0.74 | 181 | 1.14 | 250 | 81 | 75.6% | 7.0 | 6.0% | 49.7% | 10.76 | 15 |
| Lap 24 | 24 | interval | 23.01–24.00 km | 1.00 km | 4:55 /km | 4:58 /km | -0.2% | 158 | 408 | 0.76 | 183 | 1.12 | 251 | 78 | 76.2% | 6.9 | 6.0% | 49.1% | 10.54 | 11 |
| Lap 25 | 25 | interval | 24.00–25.01 km | 1.00 km | 5:10 /km | 5:29 /km | -1.2% | 159 | 380 | 0.72 | 179 | 1.08 | 258 | 78 | 76.8% | 7.1 | 6.4% | 49.8% | 10.89 | 15 |
| Lap 26 | 26 | interval | 25.01–26.00 km | 1.00 km | 5:10 /km | 5:33 /km | -1.5% | 157 | 375 | 0.74 | 179 | 1.09 | 261 | 74 | 77.9% | 7.0 | 6.2% | 48.7% | 10.29 | 15 |
| Lap 27 | 27 | interval | 26.00–27.01 km | 1.00 km | 5:14 /km | 5:22 /km | -0.5% | 160 | 369 | 0.77 | 179 | 1.07 | 257 | 79 | 76.4% | 7.2 | 6.5% | 49.5% | 11.07 | 11 |
| Lap 28 | 28 | interval | 27.01–28.01 km | 1.00 km | 5:42 /km | 4:57 /km | 2.3% | 163 | 383 | 0.79 | 175 | 1.00 | 267 | 76 | 77.9% | 7.0 | 6.9% | 50.2% | 11.59 | 13 |
| Lap 29 | 29 | interval | 28.01–28.90 km | 0.90 km | 5:27 /km | 5:07 /km | 1.1% | 161 | 382 | 0.79 | 176 | 1.05 | 260 | 81 | 76.3% | 7.2 | 6.6% | 50.1% | 11.36 | 13 |

---
## 7. 3-Layer Virtual Running Coach Prescriptions

### Confirmed Biomechanical Strengths:
- **High Achilles Tendon Elasticity** (0.119 kN/m/kg): Your leg spring behaves like a resilient carbon spring, returning substantial elastic strain energy on every contact.
- **Compact Non-Braking Footstrike** (ORI 15 / 100): You land closely beneath your hips, avoiding excessive anterior foot placement and braking transients.
- **Economical Vertical Ratio** (6.7% VR): Minimal vertical displacement is wasted relative to forward step progression, conserving carbohydrate fuel.
- **Solid Aerobic Cardiovascular Durability** (Pa:Hr 4.2%): Minimal cardiac drift between the first and second half of your run confirms well-developed slow-twitch mitochondrial density.

*All evaluated biomechanical rules are in the Optimal zone. No corrective prescriptions required!*

---
## 8. Sprint 7 Multi-Fixture Phase Filtering, Non-Contiguous Biomechanics & Heuristic Lap Tagging Validation

| Scenario | File | Included Laps | Gaps | D_filt | Avg Pace / GAP | Avg HR | G_eff | Auto RunType | Pa:Hr (Work-Bout) | BFDI | Overall Score |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- | :---: | :---: | :---: |
| Scenario 1: 25271317917.zip — Default Active Only (L2, L4, L6, L8) | `25271317917_ACTIVITY.fit` | 4/10 | 3 | 6.38 km | 4:26 /km / 4:26 /km | 160.7 bpm | 0 min | `Tempo / Lactate Threshold (CV)` | 0.80% (true) | 26.2/100 | 71 / 100 |
| Scenario 2: 25271317917.zip — Active + Rest Core (L2–L8) | `25271317917_ACTIVITY.fit` | 7/10 | 0 | 7.91 km | 4:43 /km / 4:43 /km | 156.7 bpm | 0 min | `Tempo / Lactate Threshold (CV)` | 0.80% (true) | 26.2/100 | 72 / 100 |
| Scenario 3: 25271317917.zip — All Phases Unfiltered (L1–L10) | `25271317917_ACTIVITY.fit` | 10/10 | 0 | 12.10 km | 4:53 /km / 4:53 /km | 152.5 bpm | 9 min | `Tempo / Lactate Threshold (CV)` | 0.80% (true) | 26.2/100 | 73 / 100 |
| Scenario 4: 24915433799.zip — Default Unfiltered Baseline (L1–L29) | `24915433799_ACTIVITY.fit` | 29/29 | 0 | 28.90 km | 5:13 /km / 5:09 /km | 153.6 bpm | 10 min | `Long Endurance Run (LL)` | 4.20% (false) | 0.9/100 | 84 / 100 |
| Scenario 5: 24915433799.zip — Heuristic Warm-Up Created & Excluded | `24915433799_ACTIVITY.fit` | 28/29 | 0 | 27.21 km | 5:13 /km / 5:07 /km | 154.7 bpm | 0 min | `Long Endurance Run (LL)` | 4.13% (false) | 0.6/100 | 84 / 100 |
| Scenario 6: 25271317917.zip — Per-Lap Override Excluding Lap 2 (L4, L6, L8) | `25271317917_ACTIVITY.fit` | 3/10 | 2 | 4.79 km | 4:25 /km / 4:25 /km | 161.3 bpm | 0 min | `Tempo / Lactate Threshold (CV)` | 1.20% (true) | 18.2/100 | 70 / 100 |
| Scenario 7: 25136401457.zip — TCX Smartphone Track Run (No RD, 27 Laps) | `25136401457_ACTIVITY.tcx` | 27/27 | 0 | 10.08 km | 5:12 /km / 5:12 /km | 141.2 bpm | 8 min | `Steady / Marathon Pace (RM)` | 2.92% (false) | N/A | 83 / 100 |

### Scenario 1: 25271317917.zip — Default Active Only (L2, L4, L6, L8)
*Default Rule D1 excludes WU (L1), Rest (L3, L5, L7) & CD (L9-L10); 4/10 laps, 3 non-contiguous gaps, G_eff = 0 s, Work-Bout Pa:Hr.*

- **Heuristic & Metadata**: workout=`4x1600m Threshold`, targetModality=`pace`, confidence=`high`, antiFatigueGuardTriggered=true
- **Macro Aggregates**: Included=4/10, Distance=6.38 km (Raw 12.10 km), AvgPace=4:26 /km, AvgGAP=4:26 /km, AvgHR=160.7 bpm, k_leg=9.29 kN/m, GCT=244 ms, ORI=43.2, OverallScore=71 / 100
- **Discontinuities**: L2->L4 (skipped 1, 0.53 km); L4->L6 (skipped 1, 0.50 km); L6->L8 (skipped 1, 0.48 km)

#### Included Laps (Raw Activity Spans)

| Split | Orig | Phase | Raw Span | Distance | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 2 | 2 | active | 1.91–3.51 km | 1.60 km | 4:29 /km | 4:29 /km | 0.0% | 159 | 506 | 0.69 | 181 | 1.27 | 241 | 90 | 72.9% | 9.3 | 7.1% | 49.0% | 9.60 | 36 |
| Lap 4 | 4 | active | 4.05–5.64 km | 1.60 km | 4:24 /km | 4:24 /km | 0.0% | 161 | 507 | 0.70 | 179 | 1.30 | 245 | 90 | 73.2% | 9.1 | 6.8% | 49.0% | 9.06 | 48 |
| Lap 6 | 6 | active | 6.15–7.74 km | 1.59 km | 4:27 /km | 4:27 /km | 0.0% | 161 | 494 | 0.71 | 178 | 1.30 | 247 | 90 | 73.3% | 8.9 | 6.7% | 48.5% | 9.10 | 52 |
| Lap 8 | 8 | active | 8.23–9.82 km | 1.59 km | 4:26 /km | 4:26 /km | 0.0% | 162 | 487 | 0.73 | 182 | 1.28 | 241 | 89 | 73.1% | 8.3 | 6.3% | 47.8% | 9.38 | 37 |

### Scenario 2: 25271317917.zip — Active + Rest Core (L2–L8)
*Toggling Rest ON restores contiguous L2-L8 core (7/10 laps, 0 gaps, 7.91 km) with Work-Bout Pa:Hr parity.*

- **Heuristic & Metadata**: workout=`4x1600m Threshold`, targetModality=`pace`, confidence=`high`, antiFatigueGuardTriggered=true
- **Macro Aggregates**: Included=7/10, Distance=7.91 km (Raw 12.10 km), AvgPace=4:43 /km, AvgGAP=4:43 /km, AvgHR=156.7 bpm, k_leg=9.90 kN/m, GCT=248 ms, ORI=38.5, OverallScore=72 / 100

#### Included Laps (Raw Activity Spans)

| Split | Orig | Phase | Raw Span | Distance | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 2 | 2 | active | 1.91–3.51 km | 1.60 km | 4:29 /km | 4:29 /km | 0.0% | 159 | 506 | 0.69 | 181 | 1.27 | 241 | 90 | 72.9% | 9.3 | 7.1% | 49.0% | 9.60 | 36 |
| Lap 3 | 3 | rest | 3.51–4.05 km | 0.53 km | 5:40 /km | 5:40 /km | 0.0% | 144 | 383 | 0.72 | 175 | 1.04 | 261 | 82 | 76.1% | 8.4 | 7.9% | 47.9% | 11.52 | 15 |
| Lap 4 | 4 | active | 4.05–5.64 km | 1.60 km | 4:24 /km | 4:24 /km | 0.0% | 161 | 507 | 0.70 | 179 | 1.30 | 245 | 90 | 73.2% | 9.1 | 6.8% | 49.0% | 9.06 | 63 |
| Lap 5 | 5 | rest | 5.64–6.15 km | 0.50 km | 5:56 /km | 5:56 /km | 0.0% | 144 | 375 | 0.72 | 172 | 1.02 | 263 | 85 | 75.5% | 8.6 | 8.2% | 48.1% | 11.83 | 13 |
| Lap 6 | 6 | active | 6.15–7.74 km | 1.59 km | 4:27 /km | 4:27 /km | 0.0% | 161 | 494 | 0.71 | 178 | 1.30 | 247 | 90 | 73.3% | 8.9 | 6.7% | 48.5% | 9.10 | 52 |
| Lap 7 | 7 | rest | 7.74–8.23 km | 0.48 km | 6:15 /km | 6:15 /km | 0.0% | 145 | 351 | 0.74 | 173 | 0.98 | 265 | 82 | 76.3% | 8.1 | 8.1% | 48.3% | 12.18 | 8 |
| Lap 8 | 8 | active | 8.23–9.82 km | 1.59 km | 4:26 /km | 4:26 /km | 0.0% | 162 | 487 | 0.73 | 182 | 1.28 | 241 | 89 | 73.1% | 8.3 | 6.3% | 47.8% | 9.38 | 37 |

### Scenario 3: 25271317917.zip — All Phases Unfiltered (L1–L10)
*All Laps preset restores full 12.10 km session (10/10 laps, 0 gaps, scaled warm-up gate).*

- **Heuristic & Metadata**: workout=`4x1600m Threshold`, targetModality=`pace`, confidence=`high`, antiFatigueGuardTriggered=true
- **Macro Aggregates**: Included=10/10, Distance=12.10 km (Raw 12.10 km), AvgPace=4:53 /km, AvgGAP=4:53 /km, AvgHR=152.5 bpm, k_leg=10.35 kN/m, GCT=249 ms, ORI=31.7, OverallScore=73 / 100

#### Included Laps (Raw Activity Spans)

| Split | Orig | Phase | Raw Span | Distance | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 1 | 1 | warmup | 0.00–1.91 km | 1.91 km | 5:13 /km | 5:12 /km | 0.1% | 138 | 429 | 0.69 | 177 | 1.11 | 253 | 85 | 75.0% | 9.1 | 8.0% | 48.9% | 10.97 | 22 |
| Lap 2 | 2 | active | 1.91–3.51 km | 1.60 km | 4:29 /km | 4:29 /km | 0.0% | 159 | 506 | 0.69 | 181 | 1.27 | 241 | 90 | 72.9% | 9.3 | 7.1% | 49.0% | 9.60 | 36 |
| Lap 3 | 3 | rest | 3.51–4.05 km | 0.53 km | 5:40 /km | 5:40 /km | 0.0% | 144 | 383 | 0.72 | 175 | 1.04 | 261 | 82 | 76.1% | 8.4 | 7.9% | 47.9% | 11.52 | 15 |
| Lap 4 | 4 | active | 4.05–5.64 km | 1.60 km | 4:24 /km | 4:24 /km | 0.0% | 161 | 507 | 0.70 | 179 | 1.30 | 245 | 90 | 73.2% | 9.1 | 6.8% | 49.0% | 9.06 | 63 |
| Lap 5 | 5 | rest | 5.64–6.15 km | 0.50 km | 5:56 /km | 5:56 /km | 0.0% | 144 | 375 | 0.72 | 172 | 1.02 | 263 | 85 | 75.5% | 8.6 | 8.2% | 48.1% | 11.83 | 13 |
| Lap 6 | 6 | active | 6.15–7.74 km | 1.59 km | 4:27 /km | 4:27 /km | 0.0% | 161 | 494 | 0.71 | 178 | 1.30 | 247 | 90 | 73.3% | 8.9 | 6.7% | 48.5% | 9.10 | 52 |
| Lap 7 | 7 | rest | 7.74–8.23 km | 0.48 km | 6:15 /km | 6:15 /km | 0.0% | 145 | 351 | 0.74 | 173 | 0.98 | 265 | 82 | 76.3% | 8.1 | 8.1% | 48.3% | 12.18 | 8 |
| Lap 8 | 8 | active | 8.23–9.82 km | 1.59 km | 4:26 /km | 4:26 /km | 0.0% | 162 | 487 | 0.73 | 182 | 1.28 | 241 | 89 | 73.1% | 8.3 | 6.3% | 47.8% | 9.38 | 37 |
| Lap 9 | 9 | cooldown | 9.82–11.76 km | 1.94 km | 5:11 /km | 5:11 /km | 0.0% | 150 | 407 | 0.73 | 178 | 1.11 | 249 | 87 | 74.1% | 8.2 | 7.2% | 46.8% | 11.41 | 18 |
| Lap 10 | 10 | cooldown | 11.76–12.10 km | 0.34 km | 4:57 /km | 4:57 /km | 0.0% | 161 | 445 | 0.74 | 181 | 1.18 | 245 | 87 | 73.8% | 8.1 | 6.5% | 46.6% | 10.31 | 22 |

### Scenario 4: 24915433799.zip — Default Unfiltered Baseline (L1–L29)
*Rule D3 preserves full 28.90 km Long Run (29/29 Unstructured laps, G_eff = 10 min, Sprint 1-3 exact parity).*

- **Heuristic & Metadata**: workout=`None`, targetModality=`none`, confidence=`high`, antiFatigueGuardTriggered=true
- **Macro Aggregates**: Included=29/29, Distance=28.90 km (Raw 28.90 km), AvgPace=5:13 /km, AvgGAP=5:09 /km, AvgHR=153.6 bpm, k_leg=10.81 kN/m, GCT=260 ms, ORI=14.8, OverallScore=84 / 100

#### Included Laps (Raw Activity Spans)

| Split | Orig | Phase | Raw Span | Distance | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 1 | 1 | interval | 0.00–1.00 km | 1.00 km | 5:26 /km | 5:38 /km | -0.8% | 129 | 403 | 0.67 | 172 | 1.07 | 268 | 81 | 76.8% | 9.0 | 8.2% | 49.9% | 10.65 | 28 |
| Lap 2 | 2 | interval | 1.00–2.00 km | 1.00 km | 5:18 /km | 5:38 /km | -1.5% | 146 | 408 | 0.66 | 173 | 1.09 | 270 | 77 | 77.9% | 9.1 | 8.1% | 49.8% | 10.05 | 29 |
| Lap 3 | 3 | interval | 2.00–3.01 km | 1.00 km | 5:26 /km | 5:17 /km | 0.5% | 148 | 406 | 0.70 | 174 | 1.05 | 268 | 77 | 77.7% | 8.7 | 8.1% | 49.8% | 10.78 | 20 |
| Lap 4 | 4 | interval | 3.01–4.00 km | 1.00 km | 5:26 /km | 5:12 /km | 0.7% | 150 | 406 | 0.72 | 175 | 1.04 | 266 | 76 | 77.8% | 8.3 | 7.8% | 49.3% | 10.90 | 17 |
| Lap 5 | 5 | interval | 4.00–5.00 km | 1.00 km | 5:23 /km | 5:10 /km | 0.7% | 152 | 405 | 0.73 | 175 | 1.06 | 263 | 79 | 76.9% | 8.2 | 7.7% | 49.3% | 11.03 | 18 |
| Lap 6 | 6 | interval | 5.00–6.00 km | 1.00 km | 5:18 /km | 5:01 /km | 1.0% | 153 | 410 | 0.74 | 177 | 1.06 | 255 | 84 | 75.4% | 8.1 | 7.5% | 49.1% | 11.40 | 13 |
| Lap 7 | 7 | interval | 6.00–7.00 km | 1.00 km | 5:16 /km | 4:58 /km | 1.0% | 149 | 406 | 0.76 | 179 | 1.07 | 261 | 74 | 78.0% | 7.4 | 6.8% | 48.6% | 10.72 | 12 |
| Lap 8 | 8 | interval | 7.00–8.00 km | 1.00 km | 5:11 /km | 4:34 /km | 2.2% | 157 | 444 | 0.75 | 180 | 1.07 | 267 | 67 | 79.9% | 7.2 | 6.6% | 49.0% | 10.14 | 17 |
| Lap 9 | 9 | interval | 8.00–9.00 km | 1.00 km | 4:59 /km | 5:28 /km | -1.9% | 152 | 385 | 0.73 | 179 | 1.11 | 254 | 81 | 75.8% | 7.6 | 6.6% | 49.2% | 10.64 | 13 |
| Lap 10 | 10 | interval | 9.00–10.01 km | 1.00 km | 5:06 /km | 5:18 /km | -0.8% | 149 | 395 | 0.72 | 179 | 1.09 | 261 | 74 | 77.8% | 7.2 | 6.5% | 49.7% | 10.46 | 14 |
| Lap 11 | 11 | interval | 10.01–11.00 km | 1.00 km | 5:02 /km | 5:00 /km | 0.1% | 152 | 412 | 0.74 | 183 | 1.09 | 253 | 75 | 77.0% | 7.0 | 6.3% | 48.1% | 10.70 | 10 |
| Lap 12 | 12 | interval | 11.00–12.01 km | 1.00 km | 4:56 /km | 5:19 /km | -1.4% | 153 | 404 | 0.71 | 183 | 1.12 | 255 | 74 | 77.6% | 7.2 | 6.3% | 48.8% | 10.31 | 17 |
| Lap 13 | 13 | interval | 12.01–13.01 km | 1.00 km | 5:08 /km | 5:00 /km | 0.4% | 153 | 411 | 0.76 | 182 | 1.09 | 257 | 74 | 77.8% | 7.0 | 6.2% | 48.2% | 10.54 | 15 |
| Lap 14 | 14 | interval | 13.01–14.01 km | 1.00 km | 5:01 /km | 5:30 /km | -2.0% | 152 | 375 | 0.74 | 182 | 1.10 | 257 | 73 | 77.8% | 7.1 | 6.3% | 49.0% | 10.47 | 14 |
| Lap 15 | 15 | interval | 14.01–15.01 km | 1.00 km | 5:04 /km | 4:57 /km | 0.4% | 156 | 400 | 0.76 | 178 | 1.10 | 263 | 75 | 77.9% | 7.3 | 6.4% | 49.3% | 10.24 | 18 |
| Lap 16 | 16 | interval | 15.01–16.00 km | 1.00 km | 5:13 /km | 4:58 /km | 0.8% | 156 | 395 | 0.79 | 177 | 1.08 | 258 | 81 | 76.3% | 7.2 | 6.4% | 49.1% | 10.90 | 15 |
| Lap 17 | 17 | interval | 16.00–17.00 km | 1.00 km | 5:16 /km | 5:00 /km | 0.9% | 156 | 385 | 0.80 | 179 | 1.07 | 257 | 78 | 76.7% | 6.9 | 6.2% | 48.6% | 11.01 | 11 |
| Lap 18 | 18 | interval | 17.00–18.00 km | 1.00 km | 5:23 /km | 5:06 /km | 0.9% | 155 | 384 | 0.78 | 179 | 1.04 | 260 | 75 | 77.7% | 6.9 | 6.5% | 49.2% | 11.23 | 10 |
| Lap 19 | 19 | interval | 18.00–19.00 km | 1.00 km | 5:15 /km | 4:58 /km | 1.0% | 155 | 384 | 0.79 | 180 | 1.05 | 255 | 78 | 76.5% | 6.8 | 6.3% | 49.2% | 11.47 | 8 |
| Lap 20 | 20 | interval | 19.00–20.01 km | 1.00 km | 5:19 /km | 4:44 /km | 2.0% | 157 | 418 | 0.78 | 180 | 1.05 | 259 | 76 | 77.5% | 6.7 | 6.2% | 48.7% | 11.01 | 12 |
| Lap 21 | 21 | interval | 20.01–21.01 km | 1.00 km | 5:11 /km | 5:20 /km | -0.8% | 157 | 365 | 0.77 | 179 | 1.06 | 258 | 77 | 77.0% | 7.0 | 6.4% | 49.2% | 11.12 | 12 |
| Lap 22 | 22 | interval | 21.01–22.00 km | 1.00 km | 5:16 /km | 5:26 /km | -0.6% | 154 | 371 | 0.75 | 178 | 1.06 | 258 | 78 | 76.7% | 7.0 | 6.4% | 49.7% | 11.14 | 12 |
| Lap 23 | 23 | interval | 22.00–23.01 km | 1.00 km | 4:54 /km | 5:05 /km | -0.7% | 158 | 407 | 0.74 | 181 | 1.14 | 250 | 81 | 75.6% | 7.0 | 6.0% | 49.7% | 10.76 | 15 |
| Lap 24 | 24 | interval | 23.01–24.00 km | 1.00 km | 4:55 /km | 4:58 /km | -0.2% | 158 | 408 | 0.76 | 183 | 1.12 | 251 | 78 | 76.2% | 6.9 | 6.0% | 49.1% | 10.54 | 11 |
| Lap 25 | 25 | interval | 24.00–25.01 km | 1.00 km | 5:10 /km | 5:29 /km | -1.2% | 159 | 380 | 0.72 | 179 | 1.08 | 258 | 78 | 76.8% | 7.1 | 6.4% | 49.8% | 10.89 | 15 |
| Lap 26 | 26 | interval | 25.01–26.00 km | 1.00 km | 5:10 /km | 5:33 /km | -1.5% | 157 | 375 | 0.74 | 179 | 1.09 | 261 | 74 | 77.9% | 7.0 | 6.2% | 48.7% | 10.29 | 15 |
| Lap 27 | 27 | interval | 26.00–27.01 km | 1.00 km | 5:14 /km | 5:22 /km | -0.5% | 160 | 369 | 0.77 | 179 | 1.07 | 257 | 79 | 76.4% | 7.2 | 6.5% | 49.5% | 11.07 | 11 |
| Lap 28 | 28 | interval | 27.01–28.01 km | 1.00 km | 5:42 /km | 4:57 /km | 2.3% | 163 | 383 | 0.79 | 175 | 1.00 | 267 | 76 | 77.9% | 7.0 | 6.9% | 50.2% | 11.59 | 13 |
| Lap 29 | 29 | interval | 28.01–28.90 km | 0.90 km | 5:27 /km | 5:07 /km | 1.1% | 161 | 382 | 0.79 | 176 | 1.05 | 260 | 81 | 76.3% | 7.2 | 6.6% | 50.1% | 11.36 | 13 |

### Scenario 5: 24915433799.zip — Heuristic Warm-Up Created & Excluded
*Create & Exclude Phase Laps consolidates Lap 1 Warm-Up (~0-1.69 km excluded), preserves Unstructured core (~27.21 km) & sets G_eff = 0 s.*

- **Heuristic & Metadata**: workout=`None`, targetModality=`none`, confidence=`high`, antiFatigueGuardTriggered=true
- **Macro Aggregates**: Included=28/29, Distance=27.21 km (Raw 28.90 km), AvgPace=5:13 /km, AvgGAP=5:07 /km, AvgHR=154.7 bpm, k_leg=10.84 kN/m, GCT=259 ms, ORI=13.9, OverallScore=84 / 100

#### Included Laps (Raw Activity Spans)

| Split | Orig | Phase | Raw Span | Distance | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 2 | 2 | interval | 1.69–2.00 km | 0.31 km | 5:31 /km | 5:17 /km | 0.8% | 148 | 428 | 0.67 | 172 | 1.06 | 274 | 75 | 78.6% | 8.9 | 8.3% | 49.8% | 10.28 | 29 |
| Lap 3 | 3 | interval | 2.00–3.01 km | 1.00 km | 5:26 /km | 5:17 /km | 0.5% | 148 | 406 | 0.70 | 174 | 1.05 | 268 | 77 | 77.7% | 8.7 | 8.1% | 49.8% | 10.78 | 20 |
| Lap 4 | 4 | interval | 3.01–4.00 km | 1.00 km | 5:26 /km | 5:12 /km | 0.7% | 150 | 406 | 0.72 | 175 | 1.04 | 266 | 76 | 77.8% | 8.3 | 7.8% | 49.3% | 10.90 | 17 |
| Lap 5 | 5 | interval | 4.00–5.00 km | 1.00 km | 5:23 /km | 5:10 /km | 0.7% | 152 | 405 | 0.73 | 175 | 1.06 | 263 | 79 | 76.9% | 8.2 | 7.7% | 49.3% | 11.03 | 18 |
| Lap 6 | 6 | interval | 5.00–6.00 km | 1.00 km | 5:18 /km | 5:01 /km | 1.0% | 153 | 410 | 0.74 | 177 | 1.06 | 255 | 84 | 75.4% | 8.1 | 7.5% | 49.1% | 11.40 | 13 |
| Lap 7 | 7 | interval | 6.00–7.00 km | 1.00 km | 5:16 /km | 4:58 /km | 1.0% | 149 | 406 | 0.76 | 179 | 1.07 | 261 | 74 | 78.0% | 7.4 | 6.8% | 48.6% | 10.72 | 12 |
| Lap 8 | 8 | interval | 7.00–8.00 km | 1.00 km | 5:11 /km | 4:34 /km | 2.2% | 157 | 444 | 0.75 | 180 | 1.07 | 267 | 67 | 79.9% | 7.2 | 6.6% | 49.0% | 10.14 | 17 |
| Lap 9 | 9 | interval | 8.00–9.00 km | 1.00 km | 4:59 /km | 5:28 /km | -1.9% | 152 | 385 | 0.73 | 179 | 1.11 | 254 | 81 | 75.8% | 7.6 | 6.6% | 49.2% | 10.64 | 13 |
| Lap 10 | 10 | interval | 9.00–10.01 km | 1.00 km | 5:06 /km | 5:18 /km | -0.8% | 149 | 395 | 0.72 | 179 | 1.09 | 261 | 74 | 77.8% | 7.2 | 6.5% | 49.7% | 10.46 | 14 |
| Lap 11 | 11 | interval | 10.01–11.00 km | 1.00 km | 5:02 /km | 5:00 /km | 0.1% | 152 | 412 | 0.74 | 183 | 1.09 | 253 | 75 | 77.0% | 7.0 | 6.3% | 48.1% | 10.70 | 10 |
| Lap 12 | 12 | interval | 11.00–12.01 km | 1.00 km | 4:56 /km | 5:19 /km | -1.4% | 153 | 404 | 0.71 | 183 | 1.12 | 255 | 74 | 77.6% | 7.2 | 6.3% | 48.8% | 10.31 | 17 |
| Lap 13 | 13 | interval | 12.01–13.01 km | 1.00 km | 5:08 /km | 5:00 /km | 0.4% | 153 | 411 | 0.76 | 182 | 1.09 | 257 | 74 | 77.8% | 7.0 | 6.2% | 48.2% | 10.54 | 15 |
| Lap 14 | 14 | interval | 13.01–14.01 km | 1.00 km | 5:01 /km | 5:30 /km | -2.0% | 152 | 375 | 0.74 | 182 | 1.10 | 257 | 73 | 77.8% | 7.1 | 6.3% | 49.0% | 10.47 | 14 |
| Lap 15 | 15 | interval | 14.01–15.01 km | 1.00 km | 5:04 /km | 4:57 /km | 0.4% | 156 | 400 | 0.76 | 178 | 1.10 | 263 | 75 | 77.9% | 7.3 | 6.4% | 49.3% | 10.24 | 18 |
| Lap 16 | 16 | interval | 15.01–16.00 km | 1.00 km | 5:13 /km | 4:58 /km | 0.8% | 156 | 395 | 0.79 | 177 | 1.08 | 258 | 81 | 76.3% | 7.2 | 6.4% | 49.1% | 10.90 | 15 |
| Lap 17 | 17 | interval | 16.00–17.00 km | 1.00 km | 5:16 /km | 5:00 /km | 0.9% | 156 | 385 | 0.80 | 179 | 1.07 | 257 | 78 | 76.7% | 6.9 | 6.2% | 48.6% | 11.01 | 11 |
| Lap 18 | 18 | interval | 17.00–18.00 km | 1.00 km | 5:23 /km | 5:06 /km | 0.9% | 155 | 384 | 0.78 | 179 | 1.04 | 260 | 75 | 77.7% | 6.9 | 6.5% | 49.2% | 11.23 | 10 |
| Lap 19 | 19 | interval | 18.00–19.00 km | 1.00 km | 5:15 /km | 4:58 /km | 1.0% | 155 | 384 | 0.79 | 180 | 1.05 | 255 | 78 | 76.5% | 6.8 | 6.3% | 49.2% | 11.47 | 8 |
| Lap 20 | 20 | interval | 19.00–20.01 km | 1.00 km | 5:19 /km | 4:44 /km | 2.0% | 157 | 418 | 0.78 | 180 | 1.05 | 259 | 76 | 77.5% | 6.7 | 6.2% | 48.7% | 11.01 | 12 |
| Lap 21 | 21 | interval | 20.01–21.01 km | 1.00 km | 5:11 /km | 5:20 /km | -0.8% | 157 | 365 | 0.77 | 179 | 1.06 | 258 | 77 | 77.0% | 7.0 | 6.4% | 49.2% | 11.12 | 12 |
| Lap 22 | 22 | interval | 21.01–22.00 km | 1.00 km | 5:16 /km | 5:26 /km | -0.6% | 154 | 371 | 0.75 | 178 | 1.06 | 258 | 78 | 76.7% | 7.0 | 6.4% | 49.7% | 11.14 | 12 |
| Lap 23 | 23 | interval | 22.00–23.01 km | 1.00 km | 4:54 /km | 5:05 /km | -0.7% | 158 | 407 | 0.74 | 181 | 1.14 | 250 | 81 | 75.6% | 7.0 | 6.0% | 49.7% | 10.76 | 15 |
| Lap 24 | 24 | interval | 23.01–24.00 km | 1.00 km | 4:55 /km | 4:58 /km | -0.2% | 158 | 408 | 0.76 | 183 | 1.12 | 251 | 78 | 76.2% | 6.9 | 6.0% | 49.1% | 10.54 | 11 |
| Lap 25 | 25 | interval | 24.00–25.01 km | 1.00 km | 5:10 /km | 5:29 /km | -1.2% | 159 | 380 | 0.72 | 179 | 1.08 | 258 | 78 | 76.8% | 7.1 | 6.4% | 49.8% | 10.89 | 15 |
| Lap 26 | 26 | interval | 25.01–26.00 km | 1.00 km | 5:10 /km | 5:33 /km | -1.5% | 157 | 375 | 0.74 | 179 | 1.09 | 261 | 74 | 77.9% | 7.0 | 6.2% | 48.7% | 10.29 | 15 |
| Lap 27 | 27 | interval | 26.00–27.01 km | 1.00 km | 5:14 /km | 5:22 /km | -0.5% | 160 | 369 | 0.77 | 179 | 1.07 | 257 | 79 | 76.4% | 7.2 | 6.5% | 49.5% | 11.07 | 11 |
| Lap 28 | 28 | interval | 27.01–28.01 km | 1.00 km | 5:42 /km | 4:57 /km | 2.3% | 163 | 383 | 0.79 | 175 | 1.00 | 267 | 76 | 77.9% | 7.0 | 6.9% | 50.2% | 11.59 | 13 |
| Lap 29 | 29 | interval | 28.01–28.90 km | 0.90 km | 5:27 /km | 5:07 /km | 1.1% | 161 | 382 | 0.79 | 176 | 1.05 | 260 | 81 | 76.3% | 7.2 | 6.6% | 50.1% | 11.36 | 13 |

### Scenario 6: 25271317917.zip — Per-Lap Override Excluding Lap 2 (L4, L6, L8)
*Hybrid filter combines Active phase + manual exclusion of Lap 2 (3/10 laps, 2 gaps, 4.78 km).*

- **Heuristic & Metadata**: workout=`4x1600m Threshold`, targetModality=`pace`, confidence=`high`, antiFatigueGuardTriggered=true
- **Macro Aggregates**: Included=3/10, Distance=4.79 km (Raw 12.10 km), AvgPace=4:25 /km, AvgGAP=4:25 /km, AvgHR=161.3 bpm, k_leg=9.18 kN/m, GCT=245 ms, ORI=45.7, OverallScore=70 / 100
- **Discontinuities**: L4->L6 (skipped 1, 0.50 km); L6->L8 (skipped 1, 0.48 km)

#### Included Laps (Raw Activity Spans)

| Split | Orig | Phase | Raw Span | Distance | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 4 | 4 | active | 4.05–5.64 km | 1.60 km | 4:24 /km | 4:24 /km | 0.0% | 161 | 507 | 0.70 | 179 | 1.30 | 245 | 90 | 73.2% | 9.1 | 6.8% | 49.0% | 9.06 | 48 |
| Lap 6 | 6 | active | 6.15–7.74 km | 1.59 km | 4:27 /km | 4:27 /km | 0.0% | 161 | 494 | 0.71 | 178 | 1.30 | 247 | 90 | 73.3% | 8.9 | 6.7% | 48.5% | 9.10 | 52 |
| Lap 8 | 8 | active | 8.23–9.82 km | 1.59 km | 4:26 /km | 4:26 /km | 0.0% | 162 | 487 | 0.73 | 182 | 1.28 | 241 | 89 | 73.1% | 8.3 | 6.3% | 47.8% | 9.38 | 37 |

### Scenario 7: 25136401457.zip — TCX Smartphone Track Run (No RD, 27 Laps)
*RunnerUp Pixel 11 Pro TCX with 27 track laps (~10.08 km), 5-pt GPS speed derivation, doubled single-leg cadence, and weight-renormalized 2/4 partial health pillars.*

- **Heuristic & Metadata**: workout=`None`, targetModality=`none`, confidence=`high`, antiFatigueGuardTriggered=true
- **Macro Aggregates**: Included=27/27, Distance=10.08 km (Raw 10.08 km), AvgPace=5:12 /km, AvgGAP=5:12 /km, AvgHR=141.2 bpm, k_leg=N/A kN/m, GCT=N/A ms, ORI=N/A, OverallScore=83 / 100

#### Included Laps (Raw Activity Spans)

| Split | Orig | Phase | Raw Span | Distance | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 1 | 1 | active | 0.00–0.38 km | 0.38 km | 5:08 /km | 5:08 /km | 0.0% | 100 | - | - | 176 | 1.11 | - | - | -% | - | -% | -% | - | - |
| Lap 2 | 2 | active | 0.38–0.76 km | 0.38 km | 5:09 /km | 5:09 /km | 0.0% | 121 | - | - | 176 | 1.10 | - | - | -% | - | -% | -% | - | - |
| Lap 3 | 3 | active | 0.76–1.14 km | 0.38 km | 4:54 /km | 4:54 /km | 0.0% | 128 | - | - | 176 | 1.16 | - | - | -% | - | -% | -% | - | - |
| Lap 4 | 4 | active | 1.14–1.52 km | 0.38 km | 5:02 /km | 5:02 /km | 0.0% | 144 | - | - | 176 | 1.13 | - | - | -% | - | -% | -% | - | - |
| Lap 5 | 5 | active | 1.52–1.90 km | 0.38 km | 4:57 /km | 4:57 /km | 0.0% | 144 | - | - | 178 | 1.14 | - | - | -% | - | -% | -% | - | - |
| Lap 6 | 6 | active | 1.90–2.29 km | 0.38 km | 4:55 /km | 4:55 /km | 0.0% | 146 | - | - | 179 | 1.13 | - | - | -% | - | -% | -% | - | - |
| Lap 7 | 7 | active | 2.29–2.67 km | 0.39 km | 5:04 /km | 5:04 /km | 0.0% | 145 | - | - | 178 | 1.11 | - | - | -% | - | -% | -% | - | - |
| Lap 8 | 8 | active | 2.67–3.05 km | 0.38 km | 5:11 /km | 5:11 /km | 0.0% | 143 | - | - | 177 | 1.09 | - | - | -% | - | -% | -% | - | - |
| Lap 9 | 9 | active | 3.05–3.43 km | 0.38 km | 5:16 /km | 5:16 /km | 0.0% | 142 | - | - | 177 | 1.07 | - | - | -% | - | -% | -% | - | - |
| Lap 10 | 10 | active | 3.43–3.81 km | 0.38 km | 5:22 /km | 5:22 /km | 0.0% | 141 | - | - | 175 | 1.07 | - | - | -% | - | -% | -% | - | - |
| Lap 11 | 11 | active | 3.81–4.18 km | 0.37 km | 5:26 /km | 5:26 /km | 0.0% | 140 | - | - | 176 | 1.05 | - | - | -% | - | -% | -% | - | - |
| Lap 12 | 12 | active | 4.18–4.56 km | 0.38 km | 5:15 /km | 5:15 /km | 0.0% | 142 | - | - | 173 | 1.10 | - | - | -% | - | -% | -% | - | - |
| Lap 13 | 13 | active | 4.56–4.94 km | 0.38 km | 5:12 /km | 5:12 /km | 0.0% | 144 | - | - | 171 | 1.12 | - | - | -% | - | -% | -% | - | - |
| Lap 14 | 14 | active | 4.94–5.33 km | 0.38 km | 5:22 /km | 5:22 /km | 0.0% | 142 | - | - | 173 | 1.08 | - | - | -% | - | -% | -% | - | - |
| Lap 15 | 15 | active | 5.33–5.71 km | 0.39 km | 5:18 /km | 5:18 /km | 0.0% | 143 | - | - | 173 | 1.09 | - | - | -% | - | -% | -% | - | - |
| Lap 16 | 16 | active | 5.71–6.10 km | 0.38 km | 5:21 /km | 5:21 /km | 0.0% | 142 | - | - | 172 | 1.09 | - | - | -% | - | -% | -% | - | - |
| Lap 17 | 17 | active | 6.10–6.48 km | 0.39 km | 5:18 /km | 5:18 /km | 0.0% | 143 | - | - | 175 | 1.08 | - | - | -% | - | -% | -% | - | - |
| Lap 18 | 18 | active | 6.48–6.86 km | 0.38 km | 5:23 /km | 5:23 /km | 0.0% | 142 | - | - | 175 | 1.06 | - | - | -% | - | -% | -% | - | - |
| Lap 19 | 19 | active | 6.86–7.25 km | 0.39 km | 5:23 /km | 5:23 /km | 0.0% | 143 | - | - | 172 | 1.08 | - | - | -% | - | -% | -% | - | - |
| Lap 20 | 20 | active | 7.25–7.63 km | 0.39 km | 5:24 /km | 5:24 /km | 0.0% | 145 | - | - | 170 | 1.09 | - | - | -% | - | -% | -% | - | - |
| Lap 21 | 21 | active | 7.63–8.01 km | 0.38 km | 5:31 /km | 5:31 /km | 0.0% | 144 | - | - | 171 | 1.06 | - | - | -% | - | -% | -% | - | - |
| Lap 22 | 22 | active | 8.01–8.38 km | 0.37 km | 5:28 /km | 5:28 /km | 0.0% | 142 | - | - | 173 | 1.06 | - | - | -% | - | -% | -% | - | - |
| Lap 23 | 23 | active | 8.38–8.76 km | 0.38 km | 5:24 /km | 5:24 /km | 0.0% | 143 | - | - | 174 | 1.06 | - | - | -% | - | -% | -% | - | - |
| Lap 24 | 24 | active | 8.76–9.14 km | 0.38 km | 5:25 /km | 5:25 /km | 0.0% | 145 | - | - | 174 | 1.06 | - | - | -% | - | -% | -% | - | - |
| Lap 25 | 25 | active | 9.14–9.53 km | 0.38 km | 4:14 /km | 4:14 /km | 0.0% | 155 | - | - | 182 | 1.29 | - | - | -% | - | -% | -% | - | - |
| Lap 26 | 26 | active | 9.53–9.91 km | 0.38 km | 4:55 /km | 4:55 /km | 0.0% | 161 | - | - | 178 | 1.14 | - | - | -% | - | -% | -% | - | - |
| Lap 27 | 27 | active | 9.91–10.08 km | 0.17 km | 5:25 /km | 5:25 /km | 0.0% | 146 | - | - | 176 | 1.05 | - | - | -% | - | -% | -% | - | - |


---
## 9. Sprint 8 Geospatial Hygiene, Lap Inspector Terrain Identity & Elevation Framing Audit

| Audit Target | File | hasValidGpsTrack | Valid / Total GPS | BBox Diag | Track Length | Pace Target Bracket | Max +D/-D/Grade Diff | Min z_plot_span | Bg RDP (Raw -> Rendered) |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 24915433799.zip (29/29 Laps) | `24915433799_ACTIVITY.fit` | true | 9068/9068 | 4850.2 m | 29.10 km | LL: 5:02 /km–5:44 /km | 0.0000m / 0.0000m / 0.0000% | 12.00 m | 8739 -> 448 |
| 25271317917.zip (Active-Only 4/10 Laps) | `25271317917_ACTIVITY.fit` | true | 3547/3547 | 179.4 m | 12.08 km | CV: 4:24 /km–4:46 /km | 0.0000m / 0.0000m / 0.0000% | 12.00 m | 3117 -> 292 |
| 25271317917.zip (All 10/10 Laps) | `25271317917_ACTIVITY.fit` | true | 3547/3547 | 179.4 m | 12.08 km | RM: 4:46 /km–5:13 /km | 0.0000m / 0.0000m / 0.0000% | 12.00 m | 2947 -> 281 |
| 25136401457.zip (TCX 27/27 Laps) | `25136401457_ACTIVITY.tcx` | true | 3162/3162 | 179.0 m | 10.07 km | RM: 4:46 /km–5:13 /km | 0.0000m / 0.0000m / 0.0000% | 12.00 m | 3046 -> 322 |

### Synthetic Counter-Tests:
- **Null-GPS Treadmill**: `hasValidGpsTrack=false`, validSamples=0/20
- **Stationary Indoor Drift (< 25 m bbox)**: `hasValidGpsTrack=false`, bboxDiagonalM=11.31 m
- **Null-Island (0, 0) & 500 m/s Teleport Spike Rejection**: rejected=0/25, maxLatDeg=45.464955

### 24915433799.zip (29/29 Laps) — Per-Lap Terrain & Elevation Framing

| Lap | Phase | Distance | Inspector +D / -D | SplitSummary +D / -D | Avg Grade (Insp / Split) | Peak Up / Down | z_plot_span | Vertices (Raw -> Rendered) | Chevrons |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| L1 | interval | 1.00 km | +5.8 / -14.0 m | +5.8 / -14.0 m | -0.77% / -0.77% | +8.6% / -4.9% | 12.00 m | 329 -> 329 | 5 |
| L2 | interval | 1.00 km | +6.8 / -23.2 m | +6.8 / -23.2 m | -1.46% / -1.46% | +2.0% / -14.7% | 25.74 m | 319 -> 319 | 5 |
| L3 | interval | 1.00 km | +8.6 / -3.4 m | +8.6 / -3.4 m | 0.52% / 0.52% | +4.1% / -2.6% | 12.00 m | 327 -> 327 | 5 |
| L4 | interval | 1.00 km | +12.4 / -5.4 m | +12.4 / -5.4 m | 0.74% / 0.74% | +10.4% / -7.9% | 12.00 m | 325 -> 325 | 5 |
| L5 | interval | 1.00 km | +13.0 / -5.8 m | +13.0 / -5.8 m | 0.70% / 0.70% | +8.9% / -7.3% | 12.00 m | 324 -> 324 | 5 |
| L6 | interval | 1.00 km | +12.4 / -2.4 m | +12.4 / -2.4 m | 0.99% / 0.99% | +3.4% / -1.1% | 13.26 m | 318 -> 318 | 5 |
| L7 | interval | 1.00 km | +15.0 / -4.8 m | +15.0 / -4.8 m | 1.01% / 1.01% | +6.3% / -3.7% | 17.68 m | 319 -> 319 | 5 |
| L8 | interval | 1.00 km | +24.4 / -3.2 m | +24.4 / -3.2 m | 2.22% / 2.22% | +10.4% / -3.3% | 28.34 m | 310 -> 310 | 5 |
| L9 | interval | 1.00 km | +1.4 / -22.0 m | +1.4 / -22.0 m | -1.92% / -1.92% | +1.9% / -13.1% | 26.78 m | 299 -> 299 | 5 |
| L10 | interval | 1.00 km | +6.0 / -14.4 m | +6.0 / -14.4 m | -0.77% / -0.77% | +4.5% / -6.9% | 15.34 m | 310 -> 310 | 5 |
| L11 | interval | 1.00 km | +8.0 / -7.4 m | +8.0 / -7.4 m | 0.07% / 0.07% | +4.4% / -2.9% | 12.00 m | 301 -> 301 | 5 |
| L12 | interval | 1.00 km | +6.6 / -21.2 m | +6.6 / -21.2 m | -1.43% / -1.43% | +1.8% / -5.4% | 18.98 m | 296 -> 296 | 5 |
| L13 | interval | 1.00 km | +13.8 / -12.0 m | +13.8 / -12.0 m | 0.35% / 0.35% | +9.3% / -5.1% | 12.00 m | 310 -> 310 | 5 |
| L14 | interval | 1.00 km | +3.0 / -24.6 m | +3.0 / -24.6 m | -1.96% / -1.96% | +2.3% / -14.5% | 28.08 m | 302 -> 302 | 5 |
| L15 | interval | 1.00 km | +8.8 / -4.6 m | +8.8 / -4.6 m | 0.43% / 0.43% | +3.3% / -3.2% | 12.00 m | 304 -> 304 | 5 |
| L16 | interval | 1.00 km | +12.4 / -5.0 m | +12.4 / -5.0 m | 0.78% / 0.78% | +11.7% / -10.4% | 12.00 m | 312 -> 312 | 5 |
| L17 | interval | 1.00 km | +13.6 / -4.6 m | +13.6 / -4.6 m | 0.89% / 0.89% | +8.9% / -6.6% | 12.00 m | 316 -> 316 | 5 |
| L18 | interval | 1.00 km | +11.0 / -1.8 m | +11.0 / -1.8 m | 0.93% / 0.93% | +4.0% / -1.3% | 12.22 m | 322 -> 322 | 5 |
| L19 | interval | 1.00 km | +13.0 / -2.2 m | +13.0 / -2.2 m | 1.03% / 1.03% | +5.9% / -1.2% | 14.30 m | 319 -> 319 | 5 |
| L20 | interval | 1.00 km | +24.4 / -5.2 m | +24.4 / -5.2 m | 2.00% / 2.00% | +11.3% / -3.1% | 25.22 m | 320 -> 320 | 5 |
| L21 | interval | 1.00 km | +7.2 / -16.8 m | +7.2 / -16.8 m | -0.82% / -0.82% | +2.4% / -14.6% | 20.80 m | 310 -> 310 | 5 |
| L22 | interval | 1.00 km | +4.6 / -10.6 m | +4.6 / -10.6 m | -0.61% / -0.61% | +1.9% / -3.2% | 12.00 m | 316 -> 316 | 5 |
| L23 | interval | 1.00 km | +5.8 / -14.0 m | +5.8 / -14.0 m | -0.74% / -0.74% | +3.7% / -5.3% | 12.74 m | 297 -> 297 | 5 |
| L24 | interval | 1.00 km | +6.6 / -9.2 m | +6.6 / -9.2 m | -0.22% / -0.22% | +4.5% / -2.8% | 12.00 m | 295 -> 295 | 5 |
| L25 | interval | 1.00 km | +7.8 / -20.0 m | +7.8 / -20.0 m | -1.21% / -1.21% | +2.5% / -7.2% | 17.42 m | 311 -> 311 | 5 |
| L26 | interval | 1.00 km | +2.8 / -17.6 m | +2.8 / -17.6 m | -1.46% / -1.46% | +3.2% / -8.6% | 19.24 m | 309 -> 309 | 5 |
| L27 | interval | 1.00 km | +3.2 / -8.4 m | +3.2 / -8.4 m | -0.50% / -0.50% | +2.6% / -3.1% | 12.00 m | 315 -> 315 | 5 |
| L28 | interval | 1.00 km | +24.6 / -4.4 m | +24.6 / -4.4 m | 2.34% / 2.34% | +15.5% / -1.9% | 28.86 m | 341 -> 341 | 5 |
| L29 | interval | 0.90 km | +14.2 / -6.4 m | +14.2 / -6.4 m | 1.06% / 1.06% | +5.0% / -7.1% | 12.00 m | 292 -> 292 | 5 |

### 25271317917.zip (Active-Only 4/10 Laps) — Per-Lap Terrain & Elevation Framing

| Lap | Phase | Distance | Inspector +D / -D | SplitSummary +D / -D | Avg Grade (Insp / Split) | Peak Up / Down | z_plot_span | Vertices (Raw -> Rendered) | Chevrons |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| L2 | active | 1.60 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 430 -> 430 | 5 |
| L4 | active | 1.60 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 422 -> 422 | 5 |
| L6 | active | 1.59 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 426 -> 426 | 5 |
| L8 | active | 1.59 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 424 -> 424 | 5 |

### 25271317917.zip (All 10/10 Laps) — Per-Lap Terrain & Elevation Framing

| Lap | Phase | Distance | Inspector +D / -D | SplitSummary +D / -D | Avg Grade (Insp / Split) | Peak Up / Down | z_plot_span | Vertices (Raw -> Rendered) | Chevrons |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| L1 | warmup | 1.91 km | +1.2 / -0.0 m | +1.2 / -0.0 m | 0.07% / 0.07% | +3.9% / 0.0% | 12.00 m | 600 -> 600 | 5 |
| L2 | active | 1.60 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 430 -> 430 | 5 |
| L3 | rest | 0.53 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 181 -> 181 | 4 |
| L4 | active | 1.60 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 422 -> 422 | 5 |
| L5 | rest | 0.50 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 180 -> 180 | 3 |
| L6 | active | 1.59 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 426 -> 426 | 5 |
| L7 | rest | 0.48 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 180 -> 180 | 3 |
| L8 | active | 1.59 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 424 -> 424 | 5 |
| L9 | cooldown | 1.94 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 601 -> 601 | 5 |
| L10 | cooldown | 0.34 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 103 -> 103 | 2 |

### 25136401457.zip (TCX 27/27 Laps) — Per-Lap Terrain & Elevation Framing

| Lap | Phase | Distance | Inspector +D / -D | SplitSummary +D / -D | Avg Grade (Insp / Split) | Peak Up / Down | z_plot_span | Vertices (Raw -> Rendered) | Chevrons |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| L1 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 116 -> 116 | 2 |
| L2 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 119 -> 119 | 2 |
| L3 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 111 -> 111 | 2 |
| L4 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 116 -> 116 | 2 |
| L5 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 113 -> 113 | 2 |
| L6 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 113 -> 113 | 2 |
| L7 | active | 0.39 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 117 -> 117 | 2 |
| L8 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 119 -> 119 | 2 |
| L9 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 120 -> 120 | 2 |
| L10 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 122 -> 122 | 2 |
| L11 | active | 0.37 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 124 -> 124 | 2 |
| L12 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 120 -> 120 | 2 |
| L13 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 120 -> 120 | 2 |
| L14 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 123 -> 123 | 2 |
| L15 | active | 0.39 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 123 -> 123 | 2 |
| L16 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 123 -> 123 | 2 |
| L17 | active | 0.39 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 123 -> 123 | 2 |
| L18 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 122 -> 122 | 2 |
| L19 | active | 0.39 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 125 -> 125 | 2 |
| L20 | active | 0.39 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 125 -> 125 | 2 |
| L21 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 126 -> 126 | 2 |
| L22 | active | 0.37 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 124 -> 124 | 2 |
| L23 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 124 -> 124 | 2 |
| L24 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 124 -> 124 | 2 |
| L25 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 97 -> 97 | 2 |
| L26 | active | 0.38 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 113 -> 113 | 2 |
| L27 | active | 0.17 km | +0.0 / -0.0 m | +0.0 / -0.0 m | 0.00% / 0.00% | +0.0% / 0.0% | 12.00 m | 60 -> 60 | 1 |


---
## 10. Sprint 9 Hardware Auto-Detection, Sensor Placement Inference & TCX Degraded-Telemetry Audit

| Fixture | Primary Recorder | External Running Sensors | HR Source | Placement Tier | Confidence | Stryd Power | Overall Score |
| :--- | :--- | :--- | :--- | :--- | :--- | :---: | :---: |
| `24915433799_ACTIVITY.fit` | `Garmin Epix Pro (Gen 2) 47mm` | Garmin HRM 200, Garmin Running Dynamics Pod | `externalStrap` | `tier1PelvicCoM` | `verified` | false | 84/100 (4/4) |
| `25271317917_ACTIVITY.fit` | `Garmin fēnix 8 AMOLED (47/51mm)` | Garmin HRM 200, Garmin Running Dynamics Pod | `externalStrap` | `tier1PelvicCoM` | `verified` | false | 71/100 (4/4) |
| `25136401457_ACTIVITY.tcx` | `RunnerUp Pixel 11 Pro with barometer` | *None* | `unspecified` | `null (No RD)` | `noRunningDynamics` | false | 83/100 (2/4) |

### Sprint 9 Synthetic Placement & Active-Gate Counter-Tests:
- **fēnix 8 + HRM 200 (No RD Pod) + RD**: `tier4WristOnly` (`verified`, Stryd=false)
- **fēnix 8 + HRM-Pro Plus + RD**: `tier2ThoracicStrap` (`verified`, Stryd=false)
- **Stryd Footpod + RD/Power**: `tier3Footpod` (`verified`, Stryd=true)
- **Stripped `device_info` + RD**: `tier4WristOnly` (`assumedUnknownFallback`, warning=true)
- **Cadence-Less TCX/FIT Active Gate**: retained=40/40 active samples

---
## 11. Sprint 10 Precision Boundary Editing, Full-Run Map & Tri-Fixture Invariance Audit

| Fixture | Included / Total | Score | Distance (m) | Full-Run GPS Vertices (Raw -> Rendered) | RDP Applied |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `24915433799_zip` | 29/29 | 84/100 | 28900.38 | 9068 -> 456 | true |
| `25271317917_zip` | 4/10 | 71/100 | 6384.90 | 3547 -> 333 | true |
| `25136401457_zip` | 27/27 | 83/100 | 10079.25 | TCX (2/4 Pillars) | N/A |

### Local Boundary Shift & Stopped-Plateau Verification:
- **Case A (Lap 2 -> 1.80 km)**: `lapCountUnchanged=true`, `nonAdjacentBitInvariant=true`, `conservationDiff=0.0000 m`, `L2=1800.0 m`, `L3=332.1 m`
- **Case B (Last Lap N -> 0.90 km)**: `lapCountUnchanged=true`, `nonAdjacentBitInvariant=true`, `LN=900.0 m`, `min50mFloor=50.0 m`
- **Stopped-Plateau Counter-Test**: `directMidPlateau=80.0 m`, `rightwardEscape=84.0 m`, `leftwardEscape=76.0 m`

---
## 12. Sprint 11 Ergonomics, Elevation-First Track, Sticky Tier 4, Unified Zoom & Separated Pace/GAP Audit

- **Tri-Fixture Scoring Invariance**: `24915433799.zip` = `84/100`, `25271317917.zip` = `71/100`, `25136401457.zip` = `83/100`
- **`24915433799_zip` LapEditorTrack**: `hasElev=true`, `defaults=(elev=true, pace=false, hr=false)`, `elevSpan=85.54 m`
- **`25271317917_zip` LapEditorTrack**: `hasElev=true`, `defaults=(elev=true, pace=false, hr=false)`, `elevSpan=12.00 m`
- **`25136401457_zip` LapEditorTrack**: `hasElev=true`, `defaults=(elev=true, pace=false, hr=false)`, `elevSpan=12.00 m`
- **Indoor Fallback Counter-Test**: `trackHasElev=false`, `trackDefaults=(elev=false, pace=true, hr=false)`, `inspectorGapAvail=false`, `inspectorDefaults=[pace, heartRate]`
- **Separated Pace & GAP Inspector (Lap 28)**: `defaults=[pace, heartRate]`, `unifiedPair=true`, `unifiedSpan=270.3 s/km`, `climbGapFaster=true`
- **Zoom Engine Audit**: `1D focalError=1.11e-16`, `2D span=0.25`, `aspectPreserved=true`

---
## 13. Sprint 12 Tier 2 Chart 1 Free 14-Track Selection, Max-2 FIFO & Smart Dual-Axis Audit

- **Tri-Fixture Scoring Invariance**: `24915433799.zip` = `84/100`, `25271317917.zip` = `71/100`, `25136401457.zip` = `83/100`
- **`24915433799_zip` Chart 1 Tracks**: `available=15/15`, `defaults=[pace, heartRate]`, `unifiedPaceGap=false`, `elevFloorSpan=85.54 m`, `unavailable=[]`
- **`25271317917_zip` Chart 1 Tracks**: `available=15/15`, `defaults=[pace, heartRate]`, `unifiedPaceGap=false`, `elevFloorSpan=12.00 m`, `unavailable=[]`
- **`25136401457_zip` Chart 1 Tracks**: `available=7/15`, `defaults=[pace, heartRate]`, `unifiedPaceGap=false`, `elevFloorSpan=12.00 m`, `unavailable=[power, reGap, gct, flightTime, legStiffness, verticalOscillation, gctBalance, hipDrivePercent]`
- **Max-2 FIFO & Cross-Domain Dual Axis**: `tapHr=[gap, heartRate]`, `tapCadence=[heartRate, cadence]`, `zeroCount=0`, `gapHrUnified=false`, `leftInverted=true`, `rightInverted=false`, `gradeZeroRef=true`, `gct50Ref=true`
- **Indoor Fallback Counter-Test**: `hasElev=false`, `gapMissingElev=true`, `gradeMissingElev=true`, `defaults=[pace, heartRate]`

---
## 14. Sprint 13 Per-Lap Run Type & Hybrid Tier 1–4 Calibration Audit

- **Tri-Fixture Default Invariance (`RunTypeMode.singleSession`)**: `24915433799.zip` = `84/100` (`singleSession` / `longRun`), `25271317917.zip` Active-Only = `71/100` (`singleSession` / `tempoThreshold`), `25136401457.zip` TCX = `83/100` (`singleSession` / `marathonSteady`)
- **`25271317917.zip` All Laps (10/10) Per-Lap Auto-Activation**: `mode=perLap` (`recommended=perLap`), `Overall=73/100` vs Forced Single-Session `70/100` (`delta=3 pts`), Pillars=`(74/77/54/81)`, `isWorkBoutBfdi=true`, `BFDI=26.16`, `types=[recovery, easyAerobic, marathonSteady, tempoThreshold, intervalSpeed]`

| Lap | Phase | Active Samples | GAP | HR | Auto Run Type | Effective |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| L1 | warmup | 595 | 5:12 /km | 138 bpm | `marathonSteady` | `marathonSteady` |
| L2 | active | 430 | 4:29 /km | 159 bpm | `tempoThreshold` | `tempoThreshold` |
| L3 | rest | 181 | 5:40 /km | 144 bpm | `easyAerobic` | `easyAerobic` |
| L4 | active | 422 | 4:24 /km | 161 bpm | `intervalSpeed` | `intervalSpeed` |
| L5 | rest | 180 | 5:56 /km | 144 bpm | `recovery` | `recovery` |
| L6 | active | 426 | 4:27 /km | 161 bpm | `tempoThreshold` | `tempoThreshold` |
| L7 | rest | 180 | 6:15 /km | 145 bpm | `recovery` | `recovery` |
| L8 | active | 424 | 4:26 /km | 162 bpm | `tempoThreshold` | `tempoThreshold` |
| L9 | cooldown | 601 | 5:11 /km | 150 bpm | `marathonSteady` | `marathonSteady` |
| L10 | cooldown | 103 | 4:57 /km | 161 bpm | `marathonSteady` | `marathonSteady` |

- **Synthetic Counter-Tests**: `longRunGuardMode=singleSession`, `mixedIntervalRecommended=perLap`, `standingRestActive=0 (isRunningActive=false, auto=recovery)`, `workBoutBfdiActivated=true`, `singleSessionParity=92 vs 92 (diff=0)`, `auto1KmMapped=6 splits (recovery)`

---
## 15. Sprint 14 External LLM Deep-Analysis Prompt Export Audit

- **Sprint 1–13 Tri-Fixture Analytical Invariance**: `24915433799.zip` = `84/100`, `25271317917.zip` Active-Only = `71/100`, `25136401457.zip` TCX = `83/100`
- **Guardrail Audits**: `zeroDerivedLeakPassed=true`, `zeroPrivacyLeakPassed=true`

| Fixture | Auto Bin | Compact Rows | Est. Tokens (EN / IT) | Full 1 Hz Rows (KB) | Laps (ui_inc=1) | Workout Plan | Caveats | Leaks (Derived / Privacy) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- | :---: |
| `24915433799_zip` | `20s` | 462 | 9766 / 9933 | 9068 (487.4 KB) | 29 (29) | false | `CAVEAT_RD_TIER1_PELVIC, CAVEAT_POWER_GARMIN, CAVEAT_PROFILE_DEFAULT` | PASS / PASS |
| `25271317917_zip_activeOnly` | `10s` | 355 | 7451 / 7618 | 3547 (189.7 KB) | 10 (4) | true | `CAVEAT_RD_TIER1_PELVIC, CAVEAT_POWER_GARMIN, CAVEAT_PROFILE_DEFAULT` | PASS / PASS |
| `25271317917_zip_allLaps` | `10s` | 355 | 7450 / 7617 | 3547 (189.7 KB) | 10 (10) | true | `CAVEAT_RD_TIER1_PELVIC, CAVEAT_POWER_GARMIN, CAVEAT_PROFILE_DEFAULT` | PASS / PASS |
| `25136401457_zip_tcx` | `10s` | 319 | 5317 / 5485 | 3162 (108.8 KB) | 27 (27) | false | `CAVEAT_HR_OPTICAL, CAVEAT_NO_RD, CAVEAT_ALT_GPS, CAVEAT_TCX_SPEED, CAVEAT_PROFILE_DEFAULT` | PASS / PASS |


---
## 16. Sprint 15 Smart Lap Division & Hip-vs-Leg Propulsion Audit

- **Sprint 1–14 Tri-Fixture Analytical Invariance**: `24915433799.zip` = `84/100` (`rx=0`), `25271317917.zip` Active-Only = `71/100`, `25136401457.zip` TCX = `83/100` (`2/4` pillars)
- **Feature 1 — Single Lap (`24915433799.zip`)**: `laps=1`, `err=0.0 m`, `phase=unknown`, `manualRunType=null`
- **Feature 1 — Split by Grade (`24915433799.zip`)**: `status=created`, `laps=13` (`climb=4`, `flat=3`, `descent=6`), `minLap=380.0 m`, `err=0.0 m`; Flat guards: `25271317917=flatCourseNoTransitions`, `25136401457=flatCourseNoTransitions`; Indoor guard: `noElevationStream`
- **Feature 2 — `24915433799.zip` Propulsion**: `62.43% Hip / 37.57% Leg` (`hipDriven`, `high`), `L1-2=36.36%`, `L16-24=69.83%`, `L8=58.7%`, `rollingPts=9012`
- **Feature 2 — `25271317917.zip` Active-Only Propulsion**: `31.37% Hip` (`high`), per-lap={L2: 34.38, L4: 25.99, L6: 25.28, L8: 39.79}
- **Feature 2 — `25136401457.zip` TCX Propulsion**: `propulsionSummaryIsNull=true`, `nonNullLapCount=0`
- **Synthetic Counter-Tests**: `gradeConfounderΔ=1.69 pp` (`pass=true`), `noPowerWeightSum=1.0`, `steepSlopeFlag=true` (`wHat3=0.0805`), `llmZeroDerivedPropulsionPassed=true`


---
## 17. Sprint 16 TP-PLA Topographic Auto-Lapping & 5-Tier Terrain Classification Audit

- **Sprint 1–15 Tri-Fixture Invariance**: `24915433799.zip` = `84/100` (`62.43% Hip`, `rx=0`), `25271317917.zip` Active-Only = `71/100` (`31.37% Hip`), `25136401457.zip` TCX = `83/100` (`2/4` pillars, `propulsionNull=true`), `llmZeroLeakPassed=true`
- **`24915433799.zip` Monotonic Scaling**: `macro=6` <= `balanced=13` <= `detailed=28` (`monotonic=true`, `smoothRange=64.98 m`, `err=0.0 m`, `minLap=380.0 m`)

| Preset | Status | Laps | Steep+ | Gentle+ | Flat | Gentle- | Steep- | Err (m) | Min Lap (m) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `macro` | `created` | 6 | 0 | 3 | 0 | 3 | 0 | 0.0 | 1640.0 |
| `balanced` | `created` | 13 | 1 | 3 | 3 | 2 | 4 | 0.0 | 380.0 |
| `detailed` | `created` | 28 | 2 | 4 | 12 | 6 | 4 | 0.0 | 200.0 |

### `24915433799.zip` `Balanced` Per-Lap Breakdown

| Lap | Start–End (km) | Dist (m) | Net Δz (m) | Avg Grade (%) | 5-Tier Category |
| :---: | :---: | :---: | :---: | :---: | :--- |
| L1 | 0.0–1.11 | 1110.0 | -8.2 | -0.74% | `flat` |
| L2 | 1.11–1.64 | 530.0 | -19.4 | -3.66% | `steepDescent` |
| L3 | 1.64–7.97 | 6330.0 | 64.19 | 1.01% | `gentleClimb` |
| L4 | 7.97–8.36 | 390.0 | -15.99 | -4.1% | `steepDescent` |
| L5 | 8.36–10.34 | 1980.0 | -17.4 | -0.88% | `gentleDescent` |
| L6 | 10.34–13.49 | 3150.0 | -11.72 | -0.37% | `flat` |
| L7 | 13.49–14.06 | 570.0 | -19.88 | -3.49% | `steepDescent` |
| L8 | 14.06–19.52 | 5460.0 | 45.0 | 0.82% | `gentleClimb` |
| L9 | 19.52–20.41 | 890.0 | 20.8 | 2.34% | `gentleClimb` |
| L10 | 20.41–20.79 | 380.0 | -15.8 | -4.16% | `steepDescent` |
| L11 | 20.79–27.22 | 6430.0 | -49.8 | -0.77% | `gentleDescent` |
| L12 | 27.22–27.74 | 520.0 | 20.2 | 3.88% | `steepClimb` |
| L13 | 27.74–28.9 | 1160.4 | 9.8 | 0.84% | `flat` |

- **Real Flat-Course Guards**: `25271317917={macro: flatCourseNoTransitions, balanced: flatCourseNoTransitions, detailed: flatCourseNoTransitions}`, `25136401457={macro: flatCourseNoTransitions, balanced: flatCourseNoTransitions, detailed: flatCourseNoTransitions}`
- **Synthetic Counter-Tests**: `indoor=noElevationStream`, `barometricDrift15km12m=flatCourseNoTransitions` (`passed=true`), `screenshotMorphology18km=6 laps` (`maxPinErr=10.0 m`, `passed=true`), `sameSignKnee=2 laps` (`pinErr=10.0 m`, `passed=true`)

### `invernalissima_2026.zip` Real Half-Marathon `TP-PLA` Regression Audit

- **Monotonic Scaling**: `macro=2` <= `balanced=7` <= `detailed=9` (`monotonic=true`, `smoothRange=50.77 m`, `err=0.0 m`, `minLap=940.0 m`)

| Lap | Start–End (km) | Dist (m) | Net Δz (m) | Avg Grade (%) | 5-Tier Category |
| :---: | :---: | :---: | :---: | :---: | :--- |
| L1 | 0.0–6.51 | 6510.0 | 28.08 | 0.43% | `flat` |
| L2 | 6.51–9.35 | 2840.0 | -11.28 | -0.4% | `flat` |
| L3 | 9.35–10.81 | 1460.0 | 22.4 | 1.53% | `gentleClimb` |
| L4 | 10.81–12.44 | 1630.0 | 5.48 | 0.34% | `flat` |
| L5 | 12.44–13.38 | 940.0 | -10.68 | -1.14% | `gentleDescent` |
| L6 | 13.38–14.93 | 1550.0 | 16.8 | 1.08% | `gentleClimb` |
| L7 | 14.93–21.276 | 6346.3 | -49.6 | -0.78% | `gentleDescent` |


---
## 18. Sprint 17 Lap Inspector 15-Metric Parity, Pace + HR Defaults & 1D Zoom Audit

- **Sprint 1–16 Tri-Fixture Invariance**: `24915433799.zip` = `84/100` (`81/85/84/86`, Hip `62.43%`), `25271317917.zip` (`Active`-Only) = `71/100` (Hip `31.37%`), `25136401457.zip` (TCX) = `83/100` (Propulsion `null`), `llmZeroLeakPassed=true`
- **Canonical 15-Metric Parity (`ExplorerMetric` 1:1)**: `canonicalOrderMatchesExplorer=true`, `24915433799.zip` Lap 1 enabled `15/15`, defaults `chart1=[pace, heartRate]`, `inspector=[pace, heartRate]`
- **TCX Sensor Guards (`25136401457.zip`)**: enabled `7/15` (`[pace, gap, grade, heartRate, efGap, cadence, stepLength]`), disabled `[power, reGap, gct, flightTime, kLeg, verticalOscillation, gctBalance, hipDrivePercent]`, defaults `chart1=[pace, heartRate]`, `inspector=[pace, heartRate]`
- **Indoor & Pause (`v < 1.80 m/s`) Counter-Tests**: `gap=false`, `grade=false`, `efGap=true`, `reGap=true`, `pauseGatingPassed=true`
- **1D Zoom (`1.0×–16.0×`) & GPS Beacon Scrub Sync**: `identity10Max=10.0`, `identity16Max=16.0`, `clampedMax=16.0`, `focalErr3x=5.55e-17`, `focalErr16x=0.00e+0`, `scrubMapErr=0.00e+0`, `beaconExact=true`
