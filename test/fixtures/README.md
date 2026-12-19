# Real `.fit`, `.tcx` & `.zip` Sample Fixtures

This directory (`test/fixtures/`) contains real athlete export files covering Garmin FIT workouts (watch + external chest strap + running dynamics pod) and smartphone TCX workouts (GPS + HR + cadence, no Running Dynamics).

## Available Fixtures

| File | Size | Inner Activity File | Uncompressed Size | Recorded Hardware & Description |
| :--- | :--- | :--- | :--- | :--- |
| `24915433799.zip` | ~430 KB | `24915433799_ACTIVITY.fit` | ~867 KB | Real Garmin Connect unstructured Long Run (`Garmin Epix Pro (Gen 2) 47mm`, `Garmin HRM 200`, `Garmin Running Dynamics Pod`, ~28.90 km, 29 laps, full Running Dynamics streams). |
| `25271317917.zip` | ~176 KB | `25271317917_ACTIVITY.fit` | ~360 KB | Real Garmin Connect structured workout (`Garmin fēnix 8 AMOLED (47/51mm)`, `Garmin HRM 200`, `Garmin Running Dynamics Pod`, `OpenRun by Shokz` excluded; `4x1600m Threshold` pace-targeted workout: Lap 1 Warm-Up 1.91 km, Laps 2–8 Main Set 7.91 km, Laps 9–10 Cool-Down 2.28 km). |
| `25136401457.zip` | ~70 KB | `25136401457_ACTIVITY.tcx` | ~1,896 KB | Real Training Center XML v2 smartphone track run (`RunnerUp Pixel 11 Pro with barometer`, 27 track laps ~10.08 km, GPS + barometric altitude + HR + single-leg `RunCadence`, zero Running Dynamics / Power telemetry). |
| `invernalissima_2026.zip` | ~289 KB | `25380571975_ACTIVITY.fit` | ~578 KB | Real rolling half marathon (`21.28 km`, `22` FIT laps, `51.6 m` elevation span); real-world Sprint 16 `TP-PLA` regression fixture validating gentle false-flat climb/descent classification (`±0.50%` threshold) & overpass rejection. |

## How Agents Use These Fixtures
1. **Developer (`developer`)**: Uses `test/fixtures/{24915433799,25271317917,25136401457,invernalissima_2026}.zip` for `.fit`/`.tcx`/`.zip` ingestion, hardware auto-detection, placement inference, degraded-telemetry, `TP-PLA` topographic auto-lapping, diagnostic reports, and Golden screenshot verification in `docs/04-reviews/screenshots/`.
2. **Tech Lead (`tech-lead`)**: Verifies during Code Review that tests and multi-fixture diagnostic exports run cleanly against all 4 fixtures inside Docker.
3. **Domain Expert (`domain-expert`)**: Inspects the multi-fixture diagnostic report and rendered chart screenshots to validate biomechanical formulas, placement tiers, `TP-PLA` segmentation, and degraded TCX behavior before client demos.
4. **Analyst & User (`analyst`, `user`)**: Use the outputs generated from all 4 fixtures during Milestone Demos.
