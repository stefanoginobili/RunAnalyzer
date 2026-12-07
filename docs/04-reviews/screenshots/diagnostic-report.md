# RunAnalyzer Biomechanical & Physiological Diagnostic Report

> **Generated**: 2026-12-07T20:20:32.142472Z  
> **Activity File**: `24915433799_ACTIVITY.fit` (419.9 KB)  
> **Active Runner Profile**: `Default Runner (Epix 2 Pro + HRM-200 + RD Pod)` (mass=91.0 kg, height=172.0 cm, L0=0.80 m)  
> **Session Run Type**: `Long Endurance Run (LL)` (Auto-detected: `Long Endurance Run (LL)`, Manual Override: false)  
> **Activity Trim Mode**: `suggestedHeuristic` (Trimmed: false, Core: 0.00 -> 28.90 km, Warm-Up Gate: 10 min)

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
- **Total Distance Covered**: 28.90 km
- **Trimming State**: mode=`suggestedHeuristic`, workBoutDecoupling=false, shortWindow=false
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
## 6B. Garmin FIT Laps Table

| Split | Orig | Phase | Partial | Shifted Span | Distance (Orig) | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 1 | 1 | interval | Full | 0.00–1.00 km | 1.00 (1.00) km | 5:26 /km | 5:38 /km | -0.8% | 129 | 403 | 0.67 | 172 | 1.07 | 268 | 81 | 76.8% | 9.0 | 8.2% | 49.9% | 10.65 | 28 |
| Lap 2 | 2 | interval | Full | 1.00–2.00 km | 1.00 (1.00) km | 5:18 /km | 5:38 /km | -1.5% | 146 | 408 | 0.66 | 173 | 1.09 | 270 | 77 | 77.9% | 9.1 | 8.1% | 49.8% | 10.05 | 29 |
| Lap 3 | 3 | interval | Full | 2.00–3.01 km | 1.00 (1.00) km | 5:26 /km | 5:17 /km | 0.5% | 148 | 406 | 0.70 | 174 | 1.05 | 268 | 77 | 77.7% | 8.7 | 8.1% | 49.8% | 10.78 | 20 |
| Lap 4 | 4 | interval | Full | 3.01–4.00 km | 1.00 (1.00) km | 5:26 /km | 5:12 /km | 0.7% | 150 | 406 | 0.72 | 175 | 1.04 | 266 | 76 | 77.8% | 8.3 | 7.8% | 49.3% | 10.90 | 17 |
| Lap 5 | 5 | interval | Full | 4.00–5.00 km | 1.00 (1.00) km | 5:23 /km | 5:10 /km | 0.7% | 152 | 405 | 0.73 | 175 | 1.06 | 263 | 79 | 76.9% | 8.2 | 7.7% | 49.3% | 11.03 | 18 |
| Lap 6 | 6 | interval | Full | 5.00–6.00 km | 1.00 (1.00) km | 5:18 /km | 5:01 /km | 1.0% | 153 | 410 | 0.74 | 177 | 1.06 | 255 | 84 | 75.4% | 8.1 | 7.5% | 49.1% | 11.40 | 13 |
| Lap 7 | 7 | interval | Full | 6.00–7.00 km | 1.00 (1.00) km | 5:16 /km | 4:58 /km | 1.0% | 149 | 406 | 0.76 | 179 | 1.07 | 261 | 74 | 78.0% | 7.4 | 6.8% | 48.6% | 10.72 | 12 |
| Lap 8 | 8 | interval | Full | 7.00–8.00 km | 1.00 (1.00) km | 5:11 /km | 4:34 /km | 2.2% | 157 | 444 | 0.75 | 180 | 1.07 | 267 | 67 | 79.9% | 7.2 | 6.6% | 49.0% | 10.14 | 17 |
| Lap 9 | 9 | interval | Full | 8.00–9.00 km | 1.00 (1.00) km | 4:59 /km | 5:28 /km | -1.9% | 152 | 385 | 0.73 | 179 | 1.11 | 254 | 81 | 75.8% | 7.6 | 6.6% | 49.2% | 10.64 | 13 |
| Lap 10 | 10 | interval | Full | 9.00–10.01 km | 1.00 (1.00) km | 5:06 /km | 5:18 /km | -0.8% | 149 | 395 | 0.72 | 179 | 1.09 | 261 | 74 | 77.8% | 7.2 | 6.5% | 49.7% | 10.46 | 14 |
| Lap 11 | 11 | interval | Full | 10.01–11.00 km | 1.00 (1.00) km | 5:02 /km | 5:00 /km | 0.1% | 152 | 412 | 0.74 | 183 | 1.09 | 253 | 75 | 77.0% | 7.0 | 6.3% | 48.1% | 10.70 | 10 |
| Lap 12 | 12 | interval | Full | 11.00–12.01 km | 1.00 (1.00) km | 4:56 /km | 5:19 /km | -1.4% | 153 | 404 | 0.71 | 183 | 1.12 | 255 | 74 | 77.6% | 7.2 | 6.3% | 48.8% | 10.31 | 17 |
| Lap 13 | 13 | interval | Full | 12.01–13.01 km | 1.00 (1.00) km | 5:08 /km | 5:00 /km | 0.4% | 153 | 411 | 0.76 | 182 | 1.09 | 257 | 74 | 77.8% | 7.0 | 6.2% | 48.2% | 10.54 | 15 |
| Lap 14 | 14 | interval | Full | 13.01–14.01 km | 1.00 (1.00) km | 5:01 /km | 5:30 /km | -2.0% | 152 | 375 | 0.74 | 182 | 1.10 | 257 | 73 | 77.8% | 7.1 | 6.3% | 49.0% | 10.47 | 14 |
| Lap 15 | 15 | interval | Full | 14.01–15.01 km | 1.00 (1.00) km | 5:04 /km | 4:57 /km | 0.4% | 156 | 400 | 0.76 | 178 | 1.10 | 263 | 75 | 77.9% | 7.3 | 6.4% | 49.3% | 10.24 | 18 |
| Lap 16 | 16 | interval | Full | 15.01–16.00 km | 1.00 (1.00) km | 5:13 /km | 4:58 /km | 0.8% | 156 | 395 | 0.79 | 177 | 1.08 | 258 | 81 | 76.3% | 7.2 | 6.4% | 49.1% | 10.90 | 15 |
| Lap 17 | 17 | interval | Full | 16.00–17.00 km | 1.00 (1.00) km | 5:16 /km | 5:00 /km | 0.9% | 156 | 385 | 0.80 | 179 | 1.07 | 257 | 78 | 76.7% | 6.9 | 6.2% | 48.6% | 11.01 | 11 |
| Lap 18 | 18 | interval | Full | 17.00–18.00 km | 1.00 (1.00) km | 5:23 /km | 5:06 /km | 0.9% | 155 | 384 | 0.78 | 179 | 1.04 | 260 | 75 | 77.7% | 6.9 | 6.5% | 49.2% | 11.23 | 10 |
| Lap 19 | 19 | interval | Full | 18.00–19.00 km | 1.00 (1.00) km | 5:15 /km | 4:58 /km | 1.0% | 155 | 384 | 0.79 | 180 | 1.05 | 255 | 78 | 76.5% | 6.8 | 6.3% | 49.2% | 11.47 | 8 |
| Lap 20 | 20 | interval | Full | 19.00–20.01 km | 1.00 (1.00) km | 5:19 /km | 4:44 /km | 2.0% | 157 | 418 | 0.78 | 180 | 1.05 | 259 | 76 | 77.5% | 6.7 | 6.2% | 48.7% | 11.01 | 12 |
| Lap 21 | 21 | interval | Full | 20.01–21.01 km | 1.00 (1.00) km | 5:11 /km | 5:20 /km | -0.8% | 157 | 365 | 0.77 | 179 | 1.06 | 258 | 77 | 77.0% | 7.0 | 6.4% | 49.2% | 11.12 | 12 |
| Lap 22 | 22 | interval | Full | 21.01–22.00 km | 1.00 (1.00) km | 5:16 /km | 5:26 /km | -0.6% | 154 | 371 | 0.75 | 178 | 1.06 | 258 | 78 | 76.7% | 7.0 | 6.4% | 49.7% | 11.14 | 12 |
| Lap 23 | 23 | interval | Full | 22.00–23.01 km | 1.00 (1.00) km | 4:54 /km | 5:05 /km | -0.7% | 158 | 407 | 0.74 | 181 | 1.14 | 250 | 81 | 75.6% | 7.0 | 6.0% | 49.7% | 10.76 | 15 |
| Lap 24 | 24 | interval | Full | 23.01–24.00 km | 1.00 (1.00) km | 4:55 /km | 4:58 /km | -0.2% | 158 | 408 | 0.76 | 183 | 1.12 | 251 | 78 | 76.2% | 6.9 | 6.0% | 49.1% | 10.54 | 11 |
| Lap 25 | 25 | interval | Full | 24.00–25.01 km | 1.00 (1.00) km | 5:10 /km | 5:29 /km | -1.2% | 159 | 380 | 0.72 | 179 | 1.08 | 258 | 78 | 76.8% | 7.1 | 6.4% | 49.8% | 10.89 | 15 |
| Lap 26 | 26 | interval | Full | 25.01–26.00 km | 1.00 (1.00) km | 5:10 /km | 5:33 /km | -1.5% | 157 | 375 | 0.74 | 179 | 1.09 | 261 | 74 | 77.9% | 7.0 | 6.2% | 48.7% | 10.29 | 15 |
| Lap 27 | 27 | interval | Full | 26.00–27.01 km | 1.00 (1.00) km | 5:14 /km | 5:22 /km | -0.5% | 160 | 369 | 0.77 | 179 | 1.07 | 257 | 79 | 76.4% | 7.2 | 6.5% | 49.5% | 11.07 | 11 |
| Lap 28 | 28 | interval | Full | 27.01–28.01 km | 1.00 (1.00) km | 5:42 /km | 4:57 /km | 2.3% | 163 | 383 | 0.79 | 175 | 1.00 | 267 | 76 | 77.9% | 7.0 | 6.9% | 50.2% | 11.59 | 13 |
| Lap 29 | 29 | interval | Full | 28.01–28.90 km | 0.90 (0.90) km | 5:27 /km | 5:07 /km | 1.1% | 161 | 382 | 0.79 | 176 | 1.05 | 260 | 81 | 76.3% | 7.2 | 6.6% | 50.1% | 11.36 | 13 |

---
## 7. 3-Layer Virtual Running Coach Prescriptions

### Confirmed Biomechanical Strengths:
- **High Achilles Tendon Elasticity** (0.119 kN/m/kg): Your leg spring behaves like a resilient carbon spring, returning substantial elastic strain energy on every contact.
- **Compact Non-Braking Footstrike** (ORI 15 / 100): You land closely beneath your hips, avoiding excessive anterior foot placement and braking transients.
- **Economical Vertical Ratio** (6.7% VR): Minimal vertical displacement is wasted relative to forward step progression, conserving carbohydrate fuel.
- **Solid Aerobic Cardiovascular Durability** (Pa:Hr 4.2%): Minimal cardiac drift between the first and second half of your run confirms well-developed slow-twitch mitochondrial density.

*All evaluated biomechanical rules are in the Optimal zone. No corrective prescriptions required!*

---
## 8. Sprint 4 & Sprint 5 Multi-Fixture Trimming, Lap Editing & Unified Alignment Validation

| Scenario | File | Trim Mode | Lap Source | Core Span | Warm-Up Gate | Run Type | Pa:Hr | Work-Bout | BFDI | Laps |
| :--- | :--- | :--- | :--- | :---: | :---: | :--- | :---: | :---: | :---: | :---: |
| 25271317917.zip — Auto-Explicit FIT Trim (Laps 2–8 Core) | `25271317917_ACTIVITY.fit` | `autoExplicitFit` | `fitOriginal` | 1.91–9.82 km (7.91 km) | 0 min | `Tempo / Lactate Threshold (CV)` | 0.80% | true | 28.1/100 | 7 |
| Sprint 5 Scenario A1: 25271317917.zip — Mid-Repeat Split of Lap 2 at 2.71 km | `25271317917_ACTIVITY.fit` | `autoExplicitFit` | `custom` | 1.91–9.82 km (7.91 km) | 0 min | `Tempo / Lactate Threshold (CV)` | 0.80% | true | 28.1/100 | 8 |
| Sprint 5 Scenario A2: 25271317917.zip — Auto 1 km Unified Source Switch | `25271317917_ACTIVITY.fit` | `autoExplicitFit` | `auto1Km` | 1.91–9.82 km (7.91 km) | 0 min | `Tempo / Lactate Threshold (CV)` | 1.03% | false | 28.1/100 | 9 |
| 25271317917.zip — Untrimmed Full Activity Comparison | `25271317917_ACTIVITY.fit` | `untrimmed` | `fitOriginal` | 0.00–12.10 km (12.10 km) | 9 min | `Tempo / Lactate Threshold (CV)` | 0.80% | true | 35.2/100 | 10 |
| Sprint 5 Scenario B: 24915433799.zip — Merge Lap 1+2 & Apply Warm-Up Phase Trim | `24915433799_ACTIVITY.fit` | `manual` | `custom` | 2.00–28.90 km (26.90 km) | 0 min | `Long Endurance Run (LL)` | 4.19% | false | 1.7/100 | 27 |
| 24915433799.zip — Applied Heuristic Suggestion (Long Run) | `24915433799_ACTIVITY.fit` | `appliedHeuristic` | `fitOriginal` | 1.69–28.90 km (27.21 km) | 1 min | `Long Endurance Run (LL)` | 4.20% | false | 0.6/100 | 28 |
| 24915433799.zip — Manual Mid-Lap Trim (3.40 – 10.50 km) | `24915433799_ACTIVITY.fit` | `manual` | `fitOriginal` | 3.40–10.50 km (7.10 km) | 0 min | `Steady / Marathon Pace (RM)` | 1.73% | false | 11.0/100 | 8 |
| 24915433799.zip — Clean Boundary Start Trim (3.00 km – End) | `24915433799_ACTIVITY.fit` | `manual` | `fitOriginal` | 3.00–28.90 km (25.90 km) | 0 min | `Long Endurance Run (LL)` | 4.29% | false | 1.8/100 | 27 |

### 25271317917.zip — Auto-Explicit FIT Trim (Laps 2–8 Core)
*4x1600m Threshold structured workout (Pace target); excludes Lap 1 WU and Laps 9–10 CD/doorstep.*

- **Trim Detection**: workout=`4x1600m Threshold`, targetModality=`pace`, confidence=`high`, startReason=`explicitFitWorkout`, endReason=`explicitFitWorkout`, antiFatigueGuardTriggered=false
- **Macro Aggregates**: Distance=7.91 km, AvgPace=4:35 /km, AvgGAP=4:35 /km, AvgHR=156.7 bpm, OverallScore=70/100

#### Garmin FIT Laps (18-Column Aligned View)

| Split | Orig | Phase | Partial | Shifted Span | Distance (Orig) | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 2 | 2 | active | Full | 0.00–1.60 km | 1.60 (1.60) km | 4:29 /km | 4:29 /km | 0.0% | 159 | 506 | 0.69 | 181 | 1.27 | 241 | 90 | 72.9% | 9.3 | 7.1% | 49.0% | 9.60 | 36 |
| Lap 3 | 3 | rest | Full | 1.60–2.13 km | 0.53 (0.53) km | 5:40 /km | 5:40 /km | 0.0% | 144 | 383 | 0.72 | 175 | 1.04 | 261 | 82 | 76.1% | 8.4 | 7.9% | 47.9% | 11.52 | 30 |
| Lap 4 | 4 | active | Full | 2.13–3.73 km | 1.60 (1.60) km | 4:24 /km | 4:24 /km | 0.0% | 161 | 507 | 0.70 | 179 | 1.30 | 245 | 90 | 73.2% | 9.1 | 6.8% | 49.0% | 9.06 | 48 |
| Lap 5 | 5 | rest | Full | 3.73–4.23 km | 0.50 (0.50) km | 5:56 /km | 5:56 /km | 0.0% | 144 | 375 | 0.72 | 172 | 1.02 | 263 | 85 | 75.6% | 8.6 | 8.2% | 48.1% | 11.83 | 34 |
| Lap 6 | 6 | active | Full | 4.23–5.83 km | 1.59 (1.59) km | 4:27 /km | 4:27 /km | 0.0% | 161 | 494 | 0.71 | 178 | 1.30 | 247 | 90 | 73.3% | 8.9 | 6.7% | 48.5% | 9.10 | 52 |
| Lap 7 | 7 | rest | Full | 5.83–6.31 km | 0.48 (0.48) km | 6:14 /km | 6:14 /km | 0.0% | 145 | 351 | 0.74 | 173 | 0.98 | 265 | 82 | 76.3% | 8.1 | 8.1% | 48.3% | 12.18 | 29 |
| Lap 8 | 8 | active | Full | 6.31–7.91 km | 1.59 (1.59) km | 4:26 /km | 4:26 /km | 0.0% | 162 | 487 | 0.73 | 182 | 1.28 | 241 | 89 | 73.1% | 8.3 | 6.3% | 47.8% | 9.38 | 37 |

### Sprint 5 Scenario A1: 25271317917.zip — Mid-Repeat Split of Lap 2 at 2.71 km
*Splits 1600 m Lap 2 into 2 x ~800 m Active halves (Custom Laps 11 raw / 8 trimmed: Lap 2–9) with unified Chart 1/3/4/7B sync.*

- **Trim Detection**: workout=`4x1600m Threshold`, targetModality=`pace`, confidence=`high`, startReason=`explicitFitWorkout`, endReason=`explicitFitWorkout`, antiFatigueGuardTriggered=false
- **Macro Aggregates**: Distance=7.91 km, AvgPace=4:35 /km, AvgGAP=4:35 /km, AvgHR=156.7 bpm, OverallScore=70/100

#### Garmin FIT Laps (18-Column Aligned View)

| Split | Orig | Phase | Partial | Shifted Span | Distance (Orig) | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 2 | 2 | active | Full | 0.00–0.80 km | 0.80 (0.80) km | 4:28 /km | 4:28 /km | 0.0% | 159 | 515 | 0.68 | 181 | 1.27 | 242 | 89 | 73.0% | 9.6 | 7.3% | 49.1% | 9.56 | 37 |
| Lap 3 | 3 | active | Full | 0.80–1.60 km | 0.80 (0.80) km | 4:30 /km | 4:30 /km | 0.0% | 159 | 497 | 0.71 | 182 | 1.27 | 240 | 90 | 72.8% | 9.0 | 6.9% | 49.0% | 9.64 | 35 |
| Lap 4 | 4 | rest | Full | 1.60–2.13 km | 0.53 (0.53) km | 5:40 /km | 5:40 /km | 0.0% | 144 | 383 | 0.72 | 175 | 1.04 | 261 | 82 | 76.1% | 8.4 | 7.9% | 47.9% | 11.52 | 30 |
| Lap 5 | 5 | active | Full | 2.13–3.73 km | 1.60 (1.60) km | 4:24 /km | 4:24 /km | 0.0% | 161 | 507 | 0.70 | 179 | 1.30 | 245 | 90 | 73.2% | 9.1 | 6.8% | 49.0% | 9.06 | 48 |
| Lap 6 | 6 | rest | Full | 3.73–4.23 km | 0.50 (0.50) km | 5:56 /km | 5:56 /km | 0.0% | 144 | 375 | 0.72 | 172 | 1.02 | 263 | 85 | 75.6% | 8.6 | 8.2% | 48.1% | 11.83 | 34 |
| Lap 7 | 7 | active | Full | 4.23–5.83 km | 1.59 (1.59) km | 4:27 /km | 4:27 /km | 0.0% | 161 | 494 | 0.71 | 178 | 1.30 | 247 | 90 | 73.3% | 8.9 | 6.7% | 48.5% | 9.10 | 52 |
| Lap 8 | 8 | rest | Full | 5.83–6.31 km | 0.48 (0.48) km | 6:14 /km | 6:14 /km | 0.0% | 145 | 351 | 0.74 | 173 | 0.98 | 265 | 82 | 76.3% | 8.1 | 8.1% | 48.3% | 12.18 | 29 |
| Lap 9 | 9 | active | Full | 6.31–7.91 km | 1.59 (1.59) km | 4:26 /km | 4:26 /km | 0.0% | 162 | 487 | 0.73 | 182 | 1.28 | 241 | 89 | 73.1% | 8.3 | 6.3% | 47.8% | 9.38 | 37 |

### Sprint 5 Scenario A2: 25271317917.zip — Auto 1 km Unified Source Switch
*Switches full run to 13 neutral LapPhase.unknown 1 km laps projected onto [1.91, 9.82] km; deactivates Work-Bout Pa:Hr cleanly.*

- **Trim Detection**: workout=`4x1600m Threshold`, targetModality=`pace`, confidence=`high`, startReason=`explicitFitWorkout`, endReason=`explicitFitWorkout`, antiFatigueGuardTriggered=false
- **Macro Aggregates**: Distance=7.91 km, AvgPace=4:35 /km, AvgGAP=4:35 /km, AvgHR=156.7 bpm, OverallScore=70/100

#### Garmin FIT Laps (18-Column Aligned View)

| Split | Orig | Phase | Partial | Shifted Span | Distance (Orig) | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 2 | 2 | unknown | Partial | 0.00–0.09 km | 0.09 (1.00) km | 4:22 /km | 4:22 /km | 0.0% | 154 | 490 | 0.65 | 179 | 1.22 | 247 | 87 | 73.9% | 10.5 | 8.3% | 48.5% | 10.50 | 37 |
| Lap 3 | 3 | unknown | Full | 0.09–1.09 km | 1.00 (1.00) km | 4:27 /km | 4:27 /km | 0.0% | 159 | 514 | 0.69 | 182 | 1.27 | 240 | 90 | 72.9% | 9.4 | 7.1% | 49.1% | 9.53 | 35 |
| Lap 4 | 4 | unknown | Full | 1.09–2.09 km | 1.00 (1.00) km | 5:06 /km | 5:06 /km | 0.0% | 151 | 434 | 0.71 | 178 | 1.14 | 252 | 86 | 74.5% | 8.7 | 7.4% | 48.4% | 10.67 | 33 |
| Lap 5 | 5 | unknown | Full | 2.09–3.09 km | 1.00 (1.00) km | 4:24 /km | 4:24 /km | 0.0% | 159 | 506 | 0.70 | 179 | 1.29 | 246 | 89 | 73.4% | 9.2 | 6.9% | 49.0% | 9.15 | 47 |
| Lap 6 | 6 | unknown | Full | 3.09–4.09 km | 1.00 (1.00) km | 5:02 /km | 5:02 /km | 0.0% | 156 | 444 | 0.71 | 176 | 1.17 | 254 | 87 | 74.4% | 8.8 | 7.4% | 48.6% | 10.27 | 43 |
| Lap 7 | 7 | unknown | Full | 4.09–5.09 km | 1.00 (1.00) km | 4:38 /km | 4:38 /km | 0.0% | 155 | 474 | 0.71 | 178 | 1.24 | 249 | 88 | 73.8% | 8.8 | 6.9% | 48.2% | 9.64 | 44 |
| Lap 8 | 8 | unknown | Full | 5.09–6.09 km | 1.00 (1.00) km | 4:55 /km | 4:55 /km | 0.0% | 159 | 445 | 0.72 | 175 | 1.20 | 254 | 89 | 74.1% | 8.7 | 7.1% | 48.6% | 10.13 | 47 |
| Lap 9 | 9 | unknown | Full | 6.09–7.09 km | 1.00 (1.00) km | 4:47 /km | 4:47 /km | 0.0% | 153 | 450 | 0.73 | 179 | 1.20 | 249 | 87 | 74.2% | 8.3 | 6.8% | 47.9% | 10.04 | 37 |
| Lap 10 | 10 | unknown | Partial | 7.09–7.91 km | 0.82 (1.00) km | 4:26 /km | 4:26 /km | 0.0% | 164 | 487 | 0.73 | 182 | 1.28 | 240 | 89 | 72.9% | 8.2 | 6.2% | 47.9% | 9.47 | 34 |

### 25271317917.zip — Untrimmed Full Activity Comparison
*Full 12.10 km session including Warm-Up and Cool-Down for pre/post-trim comparison.*

- **Trim Detection**: workout=`4x1600m Threshold`, targetModality=`pace`, confidence=`high`, startReason=`explicitFitWorkout`, endReason=`explicitFitWorkout`, antiFatigueGuardTriggered=false
- **Macro Aggregates**: Distance=12.10 km, AvgPace=4:44 /km, AvgGAP=4:44 /km, AvgHR=152.5 bpm, OverallScore=68/100

#### Garmin FIT Laps (18-Column Aligned View)

| Split | Orig | Phase | Partial | Shifted Span | Distance (Orig) | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 1 | 1 | warmup | Full | 0.00–1.91 km | 1.91 (1.91) km | 5:13 /km | 5:12 /km | 0.1% | 138 | 432 | 0.69 | 177 | 1.11 | 253 | 85 | 75.0% | 9.1 | 8.0% | 48.9% | 10.97 | 29 |
| Lap 2 | 2 | active | Full | 1.91–3.51 km | 1.60 (1.60) km | 4:29 /km | 4:29 /km | 0.0% | 159 | 506 | 0.69 | 181 | 1.27 | 241 | 90 | 72.9% | 9.3 | 7.1% | 49.0% | 9.60 | 36 |
| Lap 3 | 3 | rest | Full | 3.51–4.05 km | 0.53 (0.53) km | 5:40 /km | 5:40 /km | 0.0% | 144 | 383 | 0.72 | 175 | 1.04 | 261 | 82 | 76.1% | 8.4 | 7.9% | 47.9% | 11.52 | 30 |
| Lap 4 | 4 | active | Full | 4.05–5.64 km | 1.60 (1.60) km | 4:24 /km | 4:24 /km | 0.0% | 161 | 507 | 0.70 | 179 | 1.30 | 245 | 90 | 73.2% | 9.1 | 6.8% | 49.0% | 9.06 | 48 |
| Lap 5 | 5 | rest | Full | 5.64–6.15 km | 0.50 (0.50) km | 5:56 /km | 5:56 /km | 0.0% | 144 | 375 | 0.72 | 172 | 1.02 | 263 | 85 | 75.6% | 8.6 | 8.2% | 48.1% | 11.83 | 34 |
| Lap 6 | 6 | active | Full | 6.15–7.74 km | 1.59 (1.59) km | 4:27 /km | 4:27 /km | 0.0% | 161 | 494 | 0.71 | 178 | 1.30 | 247 | 90 | 73.3% | 8.9 | 6.7% | 48.5% | 9.10 | 52 |
| Lap 7 | 7 | rest | Full | 7.74–8.23 km | 0.48 (0.48) km | 6:14 /km | 6:14 /km | 0.0% | 145 | 351 | 0.74 | 173 | 0.98 | 265 | 82 | 76.3% | 8.1 | 8.1% | 48.3% | 12.18 | 29 |
| Lap 8 | 8 | active | Full | 8.23–9.82 km | 1.59 (1.59) km | 4:26 /km | 4:26 /km | 0.0% | 162 | 487 | 0.73 | 182 | 1.28 | 241 | 89 | 73.1% | 8.3 | 6.3% | 47.8% | 9.38 | 37 |
| Lap 9 | 9 | cooldown | Full | 9.82–11.76 km | 1.94 (1.94) km | 5:11 /km | 5:11 /km | 0.0% | 150 | 407 | 0.73 | 178 | 1.11 | 249 | 87 | 74.1% | 8.2 | 7.2% | 46.8% | 11.40 | 25 |
| Lap 10 | 10 | cooldown | Full | 11.76–12.10 km | 0.34 (0.34) km | 4:57 /km | 4:57 /km | 0.0% | 161 | 445 | 0.74 | 181 | 1.18 | 245 | 87 | 73.8% | 8.1 | 6.5% | 46.6% | 10.31 | 29 |

### Sprint 5 Scenario B: 24915433799.zip — Merge Lap 1+2 & Apply Warm-Up Phase Trim
*Merges Lap 1+2 (29 -> 28 laps), assigns Warm-Up to merged 2.00 km Lap 1, and applies Phase Trim with G_eff = 0 s.*

- **Trim Detection**: workout=`None`, targetModality=`none`, confidence=`high`, startReason=`coupledPaceAndHr`, endReason=`none`, antiFatigueGuardTriggered=true
- **Macro Aggregates**: Distance=26.90 km, AvgPace=5:13 /km, AvgGAP=5:08 /km, AvgHR=154.8 bpm, OverallScore=83/100

#### Garmin FIT Laps (18-Column Aligned View)

| Split | Orig | Phase | Partial | Shifted Span | Distance (Orig) | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 2 | 2 | interval | Full | 0.00–1.00 km | 1.00 (1.00) km | 5:26 /km | 5:17 /km | 0.5% | 148 | 406 | 0.70 | 174 | 1.05 | 268 | 77 | 77.7% | 8.7 | 8.1% | 49.8% | 10.78 | 20 |
| Lap 3 | 3 | interval | Full | 1.00–2.00 km | 1.00 (1.00) km | 5:26 /km | 5:12 /km | 0.7% | 150 | 406 | 0.72 | 175 | 1.04 | 266 | 76 | 77.8% | 8.3 | 7.8% | 49.3% | 10.90 | 17 |
| Lap 4 | 4 | interval | Full | 2.00–3.00 km | 1.00 (1.00) km | 5:23 /km | 5:10 /km | 0.7% | 152 | 405 | 0.73 | 175 | 1.06 | 263 | 79 | 76.9% | 8.2 | 7.7% | 49.3% | 11.03 | 18 |
| Lap 5 | 5 | interval | Full | 3.00–4.00 km | 1.00 (1.00) km | 5:18 /km | 5:01 /km | 1.0% | 153 | 410 | 0.74 | 177 | 1.06 | 255 | 84 | 75.4% | 8.1 | 7.5% | 49.1% | 11.40 | 13 |
| Lap 6 | 6 | interval | Full | 4.00–5.00 km | 1.00 (1.00) km | 5:16 /km | 4:58 /km | 1.0% | 149 | 406 | 0.76 | 179 | 1.07 | 261 | 74 | 78.0% | 7.4 | 6.8% | 48.6% | 10.72 | 12 |
| Lap 7 | 7 | interval | Full | 5.00–6.00 km | 1.00 (1.00) km | 5:11 /km | 4:34 /km | 2.2% | 157 | 444 | 0.75 | 180 | 1.07 | 267 | 67 | 79.9% | 7.2 | 6.6% | 49.0% | 10.14 | 17 |
| Lap 8 | 8 | interval | Full | 6.00–7.00 km | 1.00 (1.00) km | 4:59 /km | 5:28 /km | -1.9% | 152 | 385 | 0.73 | 179 | 1.11 | 254 | 81 | 75.8% | 7.6 | 6.6% | 49.2% | 10.64 | 13 |
| Lap 9 | 9 | interval | Full | 7.00–8.00 km | 1.00 (1.00) km | 5:06 /km | 5:18 /km | -0.8% | 149 | 395 | 0.72 | 179 | 1.09 | 261 | 74 | 77.8% | 7.2 | 6.5% | 49.7% | 10.46 | 14 |
| Lap 10 | 10 | interval | Full | 8.00–9.00 km | 1.00 (1.00) km | 5:02 /km | 5:00 /km | 0.1% | 152 | 412 | 0.74 | 183 | 1.09 | 253 | 75 | 77.0% | 7.0 | 6.3% | 48.1% | 10.70 | 10 |
| Lap 11 | 11 | interval | Full | 9.00–10.00 km | 1.00 (1.00) km | 4:56 /km | 5:19 /km | -1.4% | 153 | 404 | 0.71 | 183 | 1.12 | 255 | 74 | 77.6% | 7.2 | 6.3% | 48.8% | 10.31 | 17 |
| Lap 12 | 12 | interval | Full | 10.00–11.00 km | 1.00 (1.00) km | 5:08 /km | 5:00 /km | 0.4% | 153 | 411 | 0.76 | 182 | 1.09 | 257 | 74 | 77.8% | 7.0 | 6.2% | 48.2% | 10.54 | 15 |
| Lap 13 | 13 | interval | Full | 11.00–12.00 km | 1.00 (1.00) km | 5:01 /km | 5:30 /km | -2.0% | 152 | 375 | 0.74 | 182 | 1.10 | 257 | 73 | 77.8% | 7.1 | 6.3% | 49.0% | 10.47 | 14 |
| Lap 14 | 14 | interval | Full | 12.00–13.00 km | 1.00 (1.00) km | 5:04 /km | 4:57 /km | 0.4% | 156 | 400 | 0.76 | 178 | 1.10 | 263 | 75 | 77.9% | 7.3 | 6.4% | 49.3% | 10.24 | 18 |
| Lap 15 | 15 | interval | Full | 13.00–14.00 km | 1.00 (1.00) km | 5:13 /km | 4:58 /km | 0.8% | 156 | 395 | 0.79 | 177 | 1.08 | 258 | 81 | 76.3% | 7.2 | 6.4% | 49.1% | 10.90 | 15 |
| Lap 16 | 16 | interval | Full | 14.00–15.00 km | 1.00 (1.00) km | 5:16 /km | 5:00 /km | 0.9% | 156 | 385 | 0.80 | 179 | 1.07 | 257 | 78 | 76.7% | 6.9 | 6.2% | 48.6% | 11.01 | 11 |
| Lap 17 | 17 | interval | Full | 15.00–16.00 km | 1.00 (1.00) km | 5:23 /km | 5:06 /km | 0.9% | 155 | 384 | 0.78 | 179 | 1.04 | 260 | 75 | 77.7% | 6.9 | 6.5% | 49.2% | 11.23 | 10 |
| Lap 18 | 18 | interval | Full | 16.00–17.00 km | 1.00 (1.00) km | 5:15 /km | 4:58 /km | 1.0% | 155 | 384 | 0.79 | 180 | 1.05 | 255 | 78 | 76.5% | 6.8 | 6.3% | 49.2% | 11.47 | 8 |
| Lap 19 | 19 | interval | Full | 17.00–18.00 km | 1.00 (1.00) km | 5:19 /km | 4:44 /km | 2.0% | 157 | 418 | 0.78 | 180 | 1.05 | 259 | 76 | 77.5% | 6.7 | 6.2% | 48.7% | 11.01 | 12 |
| Lap 20 | 20 | interval | Full | 18.00–19.00 km | 1.00 (1.00) km | 5:11 /km | 5:20 /km | -0.8% | 157 | 365 | 0.77 | 179 | 1.06 | 258 | 77 | 77.0% | 7.0 | 6.4% | 49.2% | 11.12 | 12 |
| Lap 21 | 21 | interval | Full | 19.00–20.00 km | 1.00 (1.00) km | 5:16 /km | 5:26 /km | -0.6% | 154 | 371 | 0.75 | 178 | 1.06 | 258 | 78 | 76.7% | 7.0 | 6.4% | 49.7% | 11.14 | 12 |
| Lap 22 | 22 | interval | Full | 20.00–21.00 km | 1.00 (1.00) km | 4:54 /km | 5:05 /km | -0.7% | 158 | 407 | 0.74 | 181 | 1.14 | 250 | 81 | 75.6% | 7.0 | 6.0% | 49.7% | 10.76 | 15 |
| Lap 23 | 23 | interval | Full | 21.00–22.00 km | 1.00 (1.00) km | 4:55 /km | 4:58 /km | -0.2% | 158 | 408 | 0.76 | 183 | 1.12 | 251 | 78 | 76.2% | 6.9 | 6.0% | 49.1% | 10.54 | 11 |
| Lap 24 | 24 | interval | Full | 22.00–23.00 km | 1.00 (1.00) km | 5:10 /km | 5:29 /km | -1.2% | 159 | 380 | 0.72 | 179 | 1.08 | 258 | 78 | 76.8% | 7.1 | 6.4% | 49.8% | 10.89 | 15 |
| Lap 25 | 25 | interval | Full | 23.00–24.00 km | 1.00 (1.00) km | 5:10 /km | 5:33 /km | -1.5% | 157 | 375 | 0.74 | 179 | 1.09 | 261 | 74 | 77.9% | 7.0 | 6.2% | 48.7% | 10.29 | 15 |
| Lap 26 | 26 | interval | Full | 24.00–25.00 km | 1.00 (1.00) km | 5:14 /km | 5:22 /km | -0.5% | 160 | 369 | 0.77 | 179 | 1.07 | 257 | 79 | 76.4% | 7.2 | 6.5% | 49.5% | 11.07 | 11 |
| Lap 27 | 27 | interval | Full | 25.00–26.00 km | 1.00 (1.00) km | 5:42 /km | 4:57 /km | 2.3% | 163 | 383 | 0.79 | 175 | 1.00 | 267 | 76 | 77.9% | 7.0 | 6.9% | 50.2% | 11.59 | 13 |
| Lap 28 | 28 | interval | Full | 26.00–26.90 km | 0.90 (0.90) km | 5:27 /km | 5:07 /km | 1.1% | 161 | 382 | 0.79 | 176 | 1.05 | 260 | 81 | 76.3% | 7.2 | 6.6% | 50.1% | 11.36 | 13 |

### 24915433799.zip — Applied Heuristic Suggestion (Long Run)
*Dual-signal GAP+HR trims ~1.69 km warm-up; Anti-Fatigue Guard prevents trimming fatigued Laps 28–29.*

- **Trim Detection**: workout=`None`, targetModality=`none`, confidence=`high`, startReason=`coupledPaceAndHr`, endReason=`none`, antiFatigueGuardTriggered=true
- **Macro Aggregates**: Distance=27.21 km, AvgPace=5:13 /km, AvgGAP=5:08 /km, AvgHR=154.7 bpm, OverallScore=84/100

#### Garmin FIT Laps (18-Column Aligned View)

| Split | Orig | Phase | Partial | Shifted Span | Distance (Orig) | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 2 | 2 | interval | Partial | 0.00–0.31 km | 0.31 (1.00) km | 5:31 /km | 5:17 /km | 0.8% | 148 | 428 | 0.67 | 172 | 1.06 | 274 | 75 | 78.6% | 8.9 | 8.3% | 49.8% | 10.28 | 29 |
| Lap 3 | 3 | interval | Full | 0.31–1.31 km | 1.00 (1.00) km | 5:26 /km | 5:17 /km | 0.5% | 148 | 406 | 0.70 | 174 | 1.05 | 268 | 77 | 77.7% | 8.7 | 8.1% | 49.8% | 10.78 | 20 |
| Lap 4 | 4 | interval | Full | 1.31–2.31 km | 1.00 (1.00) km | 5:26 /km | 5:12 /km | 0.7% | 150 | 406 | 0.72 | 175 | 1.04 | 266 | 76 | 77.8% | 8.3 | 7.8% | 49.3% | 10.90 | 17 |
| Lap 5 | 5 | interval | Full | 2.31–3.31 km | 1.00 (1.00) km | 5:23 /km | 5:10 /km | 0.7% | 152 | 405 | 0.73 | 175 | 1.06 | 263 | 79 | 76.9% | 8.2 | 7.7% | 49.3% | 11.03 | 18 |
| Lap 6 | 6 | interval | Full | 3.31–4.31 km | 1.00 (1.00) km | 5:18 /km | 5:01 /km | 1.0% | 153 | 410 | 0.74 | 177 | 1.06 | 255 | 84 | 75.4% | 8.1 | 7.5% | 49.1% | 11.40 | 13 |
| Lap 7 | 7 | interval | Full | 4.31–5.31 km | 1.00 (1.00) km | 5:16 /km | 4:58 /km | 1.0% | 149 | 406 | 0.76 | 179 | 1.07 | 261 | 74 | 78.0% | 7.4 | 6.8% | 48.6% | 10.72 | 12 |
| Lap 8 | 8 | interval | Full | 5.31–6.31 km | 1.00 (1.00) km | 5:11 /km | 4:34 /km | 2.2% | 157 | 444 | 0.75 | 180 | 1.07 | 267 | 67 | 79.9% | 7.2 | 6.6% | 49.0% | 10.14 | 17 |
| Lap 9 | 9 | interval | Full | 6.31–7.31 km | 1.00 (1.00) km | 4:59 /km | 5:28 /km | -1.9% | 152 | 385 | 0.73 | 179 | 1.11 | 254 | 81 | 75.8% | 7.6 | 6.6% | 49.2% | 10.64 | 13 |
| Lap 10 | 10 | interval | Full | 7.31–8.31 km | 1.00 (1.00) km | 5:06 /km | 5:18 /km | -0.8% | 149 | 395 | 0.72 | 179 | 1.09 | 261 | 74 | 77.8% | 7.2 | 6.5% | 49.7% | 10.46 | 14 |
| Lap 11 | 11 | interval | Full | 8.31–9.31 km | 1.00 (1.00) km | 5:02 /km | 5:00 /km | 0.1% | 152 | 412 | 0.74 | 183 | 1.09 | 253 | 75 | 77.0% | 7.0 | 6.3% | 48.1% | 10.70 | 10 |
| Lap 12 | 12 | interval | Full | 9.31–10.31 km | 1.00 (1.00) km | 4:56 /km | 5:19 /km | -1.4% | 153 | 404 | 0.71 | 183 | 1.12 | 255 | 74 | 77.6% | 7.2 | 6.3% | 48.8% | 10.31 | 17 |
| Lap 13 | 13 | interval | Full | 10.31–11.31 km | 1.00 (1.00) km | 5:08 /km | 5:00 /km | 0.4% | 153 | 411 | 0.76 | 182 | 1.09 | 257 | 74 | 77.8% | 7.0 | 6.2% | 48.2% | 10.54 | 15 |
| Lap 14 | 14 | interval | Full | 11.31–12.31 km | 1.00 (1.00) km | 5:01 /km | 5:30 /km | -2.0% | 152 | 375 | 0.74 | 182 | 1.10 | 257 | 73 | 77.8% | 7.1 | 6.3% | 49.0% | 10.47 | 14 |
| Lap 15 | 15 | interval | Full | 12.31–13.31 km | 1.00 (1.00) km | 5:04 /km | 4:57 /km | 0.4% | 156 | 400 | 0.76 | 178 | 1.10 | 263 | 75 | 77.9% | 7.3 | 6.4% | 49.3% | 10.24 | 18 |
| Lap 16 | 16 | interval | Full | 13.31–14.31 km | 1.00 (1.00) km | 5:13 /km | 4:58 /km | 0.8% | 156 | 395 | 0.79 | 177 | 1.08 | 258 | 81 | 76.3% | 7.2 | 6.4% | 49.1% | 10.90 | 15 |
| Lap 17 | 17 | interval | Full | 14.31–15.31 km | 1.00 (1.00) km | 5:16 /km | 5:00 /km | 0.9% | 156 | 385 | 0.80 | 179 | 1.07 | 257 | 78 | 76.7% | 6.9 | 6.2% | 48.6% | 11.01 | 11 |
| Lap 18 | 18 | interval | Full | 15.31–16.31 km | 1.00 (1.00) km | 5:23 /km | 5:06 /km | 0.9% | 155 | 384 | 0.78 | 179 | 1.04 | 260 | 75 | 77.7% | 6.9 | 6.5% | 49.2% | 11.23 | 10 |
| Lap 19 | 19 | interval | Full | 16.31–17.31 km | 1.00 (1.00) km | 5:15 /km | 4:58 /km | 1.0% | 155 | 384 | 0.79 | 180 | 1.05 | 255 | 78 | 76.5% | 6.8 | 6.3% | 49.2% | 11.47 | 8 |
| Lap 20 | 20 | interval | Full | 17.31–18.31 km | 1.00 (1.00) km | 5:19 /km | 4:44 /km | 2.0% | 157 | 418 | 0.78 | 180 | 1.05 | 259 | 76 | 77.5% | 6.7 | 6.2% | 48.7% | 11.01 | 12 |
| Lap 21 | 21 | interval | Full | 18.31–19.31 km | 1.00 (1.00) km | 5:11 /km | 5:20 /km | -0.8% | 157 | 365 | 0.77 | 179 | 1.06 | 258 | 77 | 77.0% | 7.0 | 6.4% | 49.2% | 11.12 | 12 |
| Lap 22 | 22 | interval | Full | 19.31–20.31 km | 1.00 (1.00) km | 5:16 /km | 5:26 /km | -0.6% | 154 | 371 | 0.75 | 178 | 1.06 | 258 | 78 | 76.7% | 7.0 | 6.4% | 49.7% | 11.14 | 12 |
| Lap 23 | 23 | interval | Full | 20.31–21.31 km | 1.00 (1.00) km | 4:54 /km | 5:05 /km | -0.7% | 158 | 407 | 0.74 | 181 | 1.14 | 250 | 81 | 75.6% | 7.0 | 6.0% | 49.7% | 10.76 | 15 |
| Lap 24 | 24 | interval | Full | 21.31–22.31 km | 1.00 (1.00) km | 4:55 /km | 4:58 /km | -0.2% | 158 | 408 | 0.76 | 183 | 1.12 | 251 | 78 | 76.2% | 6.9 | 6.0% | 49.1% | 10.54 | 11 |
| Lap 25 | 25 | interval | Full | 22.31–23.31 km | 1.00 (1.00) km | 5:10 /km | 5:29 /km | -1.2% | 159 | 380 | 0.72 | 179 | 1.08 | 258 | 78 | 76.8% | 7.1 | 6.4% | 49.8% | 10.89 | 15 |
| Lap 26 | 26 | interval | Full | 23.31–24.31 km | 1.00 (1.00) km | 5:10 /km | 5:33 /km | -1.5% | 157 | 375 | 0.74 | 179 | 1.09 | 261 | 74 | 77.9% | 7.0 | 6.2% | 48.7% | 10.29 | 15 |
| Lap 27 | 27 | interval | Full | 24.31–25.31 km | 1.00 (1.00) km | 5:14 /km | 5:22 /km | -0.5% | 160 | 369 | 0.77 | 179 | 1.07 | 257 | 79 | 76.4% | 7.2 | 6.5% | 49.5% | 11.07 | 11 |
| Lap 28 | 28 | interval | Full | 25.31–26.31 km | 1.00 (1.00) km | 5:42 /km | 4:57 /km | 2.3% | 163 | 383 | 0.79 | 175 | 1.00 | 267 | 76 | 77.9% | 7.0 | 6.9% | 50.2% | 11.59 | 13 |
| Lap 29 | 29 | interval | Full | 26.31–27.21 km | 0.90 (0.90) km | 5:27 /km | 5:07 /km | 1.1% | 161 | 382 | 0.79 | 176 | 1.05 | 260 | 81 | 76.3% | 7.2 | 6.6% | 50.1% | 11.36 | 13 |

### 24915433799.zip — Manual Mid-Lap Trim (3.40 – 10.50 km)
*Mid-lap cut verifying Partial Lap 4 (0.60 / 1.00 km at 0.00–0.60 km) and Full Lap 5 (1.00 km at 0.60–1.60 km).*

- **Trim Detection**: workout=`None`, targetModality=`none`, confidence=`high`, startReason=`coupledPaceAndHr`, endReason=`none`, antiFatigueGuardTriggered=true
- **Macro Aggregates**: Distance=7.10 km, AvgPace=5:13 /km, AvgGAP=5:06 /km, AvgHR=151.7 bpm, OverallScore=81/100

#### Garmin FIT Laps (18-Column Aligned View)

| Split | Orig | Phase | Partial | Shifted Span | Distance (Orig) | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 4 | 4 | interval | Partial | 0.00–0.60 km | 0.60 (1.00) km | 5:26 /km | 5:15 /km | 0.6% | 149 | 400 | 0.72 | 176 | 1.04 | 267 | 75 | 78.2% | 8.2 | 7.8% | 48.9% | 10.86 | 24 |
| Lap 5 | 5 | interval | Full | 0.60–1.60 km | 1.00 (1.00) km | 5:23 /km | 5:10 /km | 0.7% | 152 | 405 | 0.73 | 175 | 1.06 | 263 | 79 | 76.9% | 8.2 | 7.7% | 49.3% | 11.03 | 26 |
| Lap 6 | 6 | interval | Full | 1.60–2.60 km | 1.00 (1.00) km | 5:18 /km | 5:01 /km | 1.0% | 153 | 410 | 0.74 | 177 | 1.06 | 255 | 84 | 75.4% | 8.1 | 7.5% | 49.1% | 11.40 | 19 |
| Lap 7 | 7 | interval | Full | 2.60–3.60 km | 1.00 (1.00) km | 5:16 /km | 4:58 /km | 1.0% | 149 | 406 | 0.76 | 179 | 1.07 | 261 | 74 | 78.0% | 7.4 | 6.8% | 48.6% | 10.72 | 18 |
| Lap 8 | 8 | interval | Full | 3.60–4.60 km | 1.00 (1.00) km | 5:11 /km | 4:34 /km | 2.2% | 157 | 444 | 0.75 | 180 | 1.07 | 267 | 67 | 79.9% | 7.2 | 6.6% | 49.0% | 10.14 | 23 |
| Lap 9 | 9 | interval | Full | 4.60–5.60 km | 1.00 (1.00) km | 4:59 /km | 5:28 /km | -1.9% | 152 | 385 | 0.73 | 179 | 1.11 | 254 | 81 | 75.8% | 7.6 | 6.6% | 49.2% | 10.64 | 19 |
| Lap 10 | 10 | interval | Full | 5.60–6.61 km | 1.00 (1.00) km | 5:06 /km | 5:18 /km | -0.8% | 149 | 395 | 0.72 | 179 | 1.09 | 261 | 74 | 77.8% | 7.2 | 6.5% | 49.7% | 10.46 | 21 |
| Lap 11 | 11 | interval | Partial | 6.61–7.10 km | 0.49 (1.00) km | 4:56 /km | 5:10 /km | -0.8% | 150 | 403 | 0.74 | 182 | 1.12 | 248 | 81 | 75.4% | 7.3 | 6.3% | 48.3% | 10.80 | 14 |

### 24915433799.zip — Clean Boundary Start Trim (3.00 km – End)
*Exact lap-boundary trim verifying shifted zeroed distances and partial-lap tolerance.*

- **Trim Detection**: workout=`None`, targetModality=`none`, confidence=`high`, startReason=`coupledPaceAndHr`, endReason=`none`, antiFatigueGuardTriggered=true
- **Macro Aggregates**: Distance=25.90 km, AvgPace=5:12 /km, AvgGAP=5:08 /km, AvgHR=155.1 bpm, OverallScore=84/100

#### Garmin FIT Laps (18-Column Aligned View)

| Split | Orig | Phase | Partial | Shifted Span | Distance (Orig) | Pace | GAP | Grade | HR | Power | RE | Cadence | Step L | GCT | Flight | DF | Vert Osc | VR | Balance (L/R) | k_leg | ORI |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Lap 3 | 3 | interval | Partial | 0.00–0.01 km | 0.01 (1.00) km | 5:33 /km | 5:06 /km | 1.6% | 151 | 405 | 0.74 | 173 | 1.07 | 265 | 83 | 76.0% | 8.7 | 8.1% | 50.1% | 11.27 | 24 |
| Lap 4 | 4 | interval | Full | 0.01–1.00 km | 1.00 (1.00) km | 5:26 /km | 5:12 /km | 0.7% | 150 | 406 | 0.72 | 175 | 1.04 | 266 | 76 | 77.8% | 8.3 | 7.8% | 49.3% | 10.90 | 17 |
| Lap 5 | 5 | interval | Full | 1.00–2.00 km | 1.00 (1.00) km | 5:23 /km | 5:10 /km | 0.7% | 152 | 405 | 0.73 | 175 | 1.06 | 263 | 79 | 76.9% | 8.2 | 7.7% | 49.3% | 11.03 | 18 |
| Lap 6 | 6 | interval | Full | 2.00–3.00 km | 1.00 (1.00) km | 5:18 /km | 5:01 /km | 1.0% | 153 | 410 | 0.74 | 177 | 1.06 | 255 | 84 | 75.4% | 8.1 | 7.5% | 49.1% | 11.40 | 13 |
| Lap 7 | 7 | interval | Full | 3.00–4.00 km | 1.00 (1.00) km | 5:16 /km | 4:58 /km | 1.0% | 149 | 406 | 0.76 | 179 | 1.07 | 261 | 74 | 78.0% | 7.4 | 6.8% | 48.6% | 10.72 | 12 |
| Lap 8 | 8 | interval | Full | 4.00–5.00 km | 1.00 (1.00) km | 5:11 /km | 4:34 /km | 2.2% | 157 | 444 | 0.75 | 180 | 1.07 | 267 | 67 | 79.9% | 7.2 | 6.6% | 49.0% | 10.14 | 17 |
| Lap 9 | 9 | interval | Full | 5.00–6.00 km | 1.00 (1.00) km | 4:59 /km | 5:28 /km | -1.9% | 152 | 385 | 0.73 | 179 | 1.11 | 254 | 81 | 75.8% | 7.6 | 6.6% | 49.2% | 10.64 | 13 |
| Lap 10 | 10 | interval | Full | 6.00–7.01 km | 1.00 (1.00) km | 5:06 /km | 5:18 /km | -0.8% | 149 | 395 | 0.72 | 179 | 1.09 | 261 | 74 | 77.8% | 7.2 | 6.5% | 49.7% | 10.46 | 14 |
| Lap 11 | 11 | interval | Full | 7.01–8.00 km | 1.00 (1.00) km | 5:02 /km | 5:00 /km | 0.1% | 152 | 412 | 0.74 | 183 | 1.09 | 253 | 75 | 77.0% | 7.0 | 6.3% | 48.1% | 10.70 | 10 |
| Lap 12 | 12 | interval | Full | 8.00–9.01 km | 1.00 (1.00) km | 4:56 /km | 5:19 /km | -1.4% | 153 | 404 | 0.71 | 183 | 1.12 | 255 | 74 | 77.6% | 7.2 | 6.3% | 48.8% | 10.31 | 17 |
| Lap 13 | 13 | interval | Full | 9.01–10.01 km | 1.00 (1.00) km | 5:08 /km | 5:00 /km | 0.4% | 153 | 411 | 0.76 | 182 | 1.09 | 257 | 74 | 77.8% | 7.0 | 6.2% | 48.2% | 10.54 | 15 |
| Lap 14 | 14 | interval | Full | 10.01–11.01 km | 1.00 (1.00) km | 5:01 /km | 5:30 /km | -2.0% | 152 | 375 | 0.74 | 182 | 1.10 | 257 | 73 | 77.8% | 7.1 | 6.3% | 49.0% | 10.47 | 14 |
| Lap 15 | 15 | interval | Full | 11.01–12.01 km | 1.00 (1.00) km | 5:04 /km | 4:57 /km | 0.4% | 156 | 400 | 0.76 | 178 | 1.10 | 263 | 75 | 77.9% | 7.3 | 6.4% | 49.3% | 10.24 | 18 |
| Lap 16 | 16 | interval | Full | 12.01–13.00 km | 1.00 (1.00) km | 5:13 /km | 4:58 /km | 0.8% | 156 | 395 | 0.79 | 177 | 1.08 | 258 | 81 | 76.3% | 7.2 | 6.4% | 49.1% | 10.90 | 15 |
| Lap 17 | 17 | interval | Full | 13.00–14.00 km | 1.00 (1.00) km | 5:16 /km | 5:00 /km | 0.9% | 156 | 385 | 0.80 | 179 | 1.07 | 257 | 78 | 76.7% | 6.9 | 6.2% | 48.6% | 11.01 | 11 |
| Lap 18 | 18 | interval | Full | 14.00–15.00 km | 1.00 (1.00) km | 5:23 /km | 5:06 /km | 0.9% | 155 | 384 | 0.78 | 179 | 1.04 | 260 | 75 | 77.7% | 6.9 | 6.5% | 49.2% | 11.23 | 10 |
| Lap 19 | 19 | interval | Full | 15.00–16.00 km | 1.00 (1.00) km | 5:15 /km | 4:58 /km | 1.0% | 155 | 384 | 0.79 | 180 | 1.05 | 255 | 78 | 76.5% | 6.8 | 6.3% | 49.2% | 11.47 | 8 |
| Lap 20 | 20 | interval | Full | 16.00–17.01 km | 1.00 (1.00) km | 5:19 /km | 4:44 /km | 2.0% | 157 | 418 | 0.78 | 180 | 1.05 | 259 | 76 | 77.5% | 6.7 | 6.2% | 48.7% | 11.01 | 12 |
| Lap 21 | 21 | interval | Full | 17.01–18.01 km | 1.00 (1.00) km | 5:11 /km | 5:20 /km | -0.8% | 157 | 365 | 0.77 | 179 | 1.06 | 258 | 77 | 77.0% | 7.0 | 6.4% | 49.2% | 11.12 | 12 |
| Lap 22 | 22 | interval | Full | 18.01–19.00 km | 1.00 (1.00) km | 5:16 /km | 5:26 /km | -0.6% | 154 | 371 | 0.75 | 178 | 1.06 | 258 | 78 | 76.7% | 7.0 | 6.4% | 49.7% | 11.14 | 12 |
| Lap 23 | 23 | interval | Full | 19.00–20.01 km | 1.00 (1.00) km | 4:54 /km | 5:05 /km | -0.7% | 158 | 407 | 0.74 | 181 | 1.14 | 250 | 81 | 75.6% | 7.0 | 6.0% | 49.7% | 10.76 | 15 |
| Lap 24 | 24 | interval | Full | 20.01–21.00 km | 1.00 (1.00) km | 4:55 /km | 4:58 /km | -0.2% | 158 | 408 | 0.76 | 183 | 1.12 | 251 | 78 | 76.2% | 6.9 | 6.0% | 49.1% | 10.54 | 11 |
| Lap 25 | 25 | interval | Full | 21.00–22.01 km | 1.00 (1.00) km | 5:10 /km | 5:29 /km | -1.2% | 159 | 380 | 0.72 | 179 | 1.08 | 258 | 78 | 76.8% | 7.1 | 6.4% | 49.8% | 10.89 | 15 |
| Lap 26 | 26 | interval | Full | 22.01–23.00 km | 1.00 (1.00) km | 5:10 /km | 5:33 /km | -1.5% | 157 | 375 | 0.74 | 179 | 1.09 | 261 | 74 | 77.9% | 7.0 | 6.2% | 48.7% | 10.29 | 15 |
| Lap 27 | 27 | interval | Full | 23.00–24.01 km | 1.00 (1.00) km | 5:14 /km | 5:22 /km | -0.5% | 160 | 369 | 0.77 | 179 | 1.07 | 257 | 79 | 76.4% | 7.2 | 6.5% | 49.5% | 11.07 | 11 |
| Lap 28 | 28 | interval | Full | 24.01–25.01 km | 1.00 (1.00) km | 5:42 /km | 4:57 /km | 2.3% | 163 | 383 | 0.79 | 175 | 1.00 | 267 | 76 | 77.9% | 7.0 | 6.9% | 50.2% | 11.59 | 13 |
| Lap 29 | 29 | interval | Full | 25.01–25.90 km | 0.90 (0.90) km | 5:27 /km | 5:07 /km | 1.1% | 161 | 382 | 0.79 | 176 | 1.05 | 260 | 81 | 76.3% | 7.2 | 6.6% | 50.1% | 11.36 | 13 |

