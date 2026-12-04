# Real `.fit` / `.zip` Sample Fixtures

This directory (`test/fixtures/`) contains real Garmin Connect export files recorded with the User's current reference setup: **Garmin Epix 2 Pro**, **Garmin HRM-200 Heart Rate Chest Strap**, and **Garmin Running Dynamics Pod**.

## Available Fixtures

| File | Size | Inner `.fit` File | Uncompressed Size | Description |
| :--- | :--- | :--- | :--- | :--- |
| `24915433799.zip` | ~430 KB | `24915433799_ACTIVITY.fit` | ~867 KB | Real Garmin Connect unstructured Long Run (~28.90 km, 29 auto-1km laps, no embedded `workout`/`workout_step` messages) containing full high-resolution sensor and Running Dynamics streams. |
| `25271317917.zip` | ~176 KB | `25271317917_ACTIVITY.fit` | ~360 KB | Real Garmin Connect structured workout (`4x1600m Threshold` pace-targeted workout with explicit FIT `workout` #26, `workout_step` #27, and `lap` #19 `intensity` tags: Lap 1 Warm-Up 1.91 km, Laps 2–8 Main Set 7.91 km, Laps 9–10 Cool-Down 2.28 km). |

## How Agents Use These Fixtures
1. **Developer (`developer`)**: Uses `test/fixtures/24915433799.zip` for `.zip` extraction and `.fit` binary parsing integration tests, regression tests, counter-tests, and for generating the diagnostic report and Golden/browser screenshots in `docs/04-reviews/screenshots/`.
2. **Tech Lead (`tech-lead`)**: Verifies during Code Review that tests and diagnostic exports run cleanly against `test/fixtures/24915433799.zip`.
3. **Domain Expert (`domain-expert`)**: Inspects the diagnostic calculation report and rendered chart screenshots generated from `24915433799.zip` to validate biomechanical and physiological accuracy before client demos.
4. **Analyst & User (`analyst`, `user`)**: Use the outputs generated from `24915433799.zip` during Milestone Demos.
