# Project Status — RunAnalyzer

- **Current Phase**: `COMPLETED — Sprint 9 (RunAnalyzer v1.8 — Automatic Hardware & Sensor Placement Detection + TCX / Degraded-Telemetry Support)`
- **Iteration / Sprint**: `Sprint 9 (RunAnalyzer v1.8 — Automatic Hardware & Sensor Placement Detection + TCX / Degraded-Telemetry Support)`
- **Active Agent**: `None (Milestone Complete & Validated)`
- **Last Updated**: 2026-12-10

---

## Progress Summary

| Phase | Status | Reference Document | Owner |
| :--- | :--- | :--- | :--- |
| 1. Agent Profiles & Skills Definition | `COMPLETED` | [`.agents/agents/`](../.agents/agents/) | Initial Setup |
| 2. Discovery, Domain Consulting & PRD (Sprint 9) | `COMPLETED` | [`docs/01-product/feedback-log.md`](./01-product/feedback-log.md), [`docs/01-product/domain-guidelines.md`](./01-product/domain-guidelines.md) (§12), [`docs/01-product/prd.md`](./01-product/prd.md) (§13) | `user` ↔ `analyst` ↔ `domain-expert` |
| 3. Architecture & Technical Specs (Sprint 9) | `COMPLETED` | [`docs/02-architecture/tech-spec.md`](./02-architecture/tech-spec.md) (§13), [`docs/03-tasks/backlog.md`](./03-tasks/backlog.md) (`TASK-44`–`TASK-50`) | `tech-lead` |
| 4. Development & Technical Code Review (Sprint 9) | `COMPLETED` | [`docs/03-tasks/backlog.md`](./03-tasks/backlog.md) (`TASK-44`–`TASK-50`: `DONE`), [`docs/04-reviews/code-reviews.md`](./04-reviews/code-reviews.md) (`CREV-10: APPROVED`) | `tech-lead` ↔ `developer` |
| 5. Pre-Demo Domain Review (Sprint 9) | `COMPLETED` | [`docs/04-reviews/domain-reviews.md`](./04-reviews/domain-reviews.md) (`DREV-09: APPROVED_FOR_DEMO`) | `analyst` ↔ `domain-expert` |
| 6. User Validation & Feedback (Sprint 9) | `COMPLETED` | [`docs/01-product/feedback-log.md`](./01-product/feedback-log.md) (`SPRINT_9_VALIDATED`) | `analyst` ↔ `user` |

---

## Checkpoint 5 Summary (Sprint 9 / RunAnalyzer v1.8 — Automatic Hardware & Sensor Placement Detection + TCX / Degraded-Telemetry Support Completed)

### v1.8.1 UI/UX Polish — Tier 3 Interactive Readouts, Full-Visibility KPI Chips & Clamped Reading Guides with Symbol Legend (2026-12-10)
- **Tier 3 Interactive Inspection (Charts 2–7A)**: Added shared [`chart_hover_readout.dart`](../lib/ui/common/chart_hover_readout.dart) readout strip and scroll-safe mouse hover + touch tap/drag crosshairs & highlights across all 6 Tier 3 charts ([`stiffness_scatter_chart.dart`](../lib/ui/tier3_correlations/stiffness_scatter_chart.dart), [`gait_duty_ribbon_chart.dart`](../lib/ui/tier3_correlations/gait_duty_ribbon_chart.dart), [`gct_asymmetry_chart.dart`](../lib/ui/tier3_correlations/gct_asymmetry_chart.dart), [`aerobic_decoupling_chart.dart`](../lib/ui/tier3_correlations/aerobic_decoupling_chart.dart), [`pace_bucket_profile_chart.dart`](../lib/ui/tier3_correlations/pace_bucket_profile_chart.dart), [`fatigue_drift_radar_chart.dart`](../lib/ui/tier3_correlations/fatigue_drift_radar_chart.dart)) with full `EN`/`IT` hints ([`app_strings.dart`](../lib/l10n/app_strings.dart)).
- **KPI Card Unavailable Chip Readability**: Moved `_unavailableChip` in [`kpi_cards_grid.dart`](../lib/ui/tier1_executive/kpi_cards_grid.dart) below the `N/A` value on desktop/tablet and removed the hardcoded `120 px`/`160 px` `maxLines: 1` ellipsis cap so `"Requires Running Dynamics Sensor"` (`EN`) and `"Richiede Sensore Running Dynamics"` (`IT`) render completely untruncated across desktop, tablet, and mobile.
- **Click-Only Unified Bottom-Sheet Scientific Tooltips & Tabular Targets/Legends**: Converted `MetricTooltip`, `ScientificHeaderTooltip`, and `ChartInfoTooltip` in [`metric_tooltip.dart`](../lib/ui/common/metric_tooltip.dart) to click-only triggers with `SystemMouseCursors.click`, opening the unified centered scrollable bottom sheet (`maxWidth: 680 px`) consistently across desktop, tablet, and mobile. Stacked the Tier badge above the full-width title and formatted both Section 3 (`Target & Interpretation` / `3-Zone Targets`) and Section 4 (`Symbols & Abbreviations`) as lightweight headerless `Table`s across all 10 guides ([`chart_reading_guide_builder.dart`](../lib/domain/services/chart_reading_guide_builder.dart)), KPI cards, and Tier 4 column headers.
- **Chart 2 Robust P2–P98 Percentile Framing & Axis Ticks**: Upgraded [`stiffness_scatter_chart.dart`](../lib/ui/tier3_correlations/stiffness_scatter_chart.dart) from raw absolute `min`/`max` bounds to P2–P98 percentile framing (+8%/10% padding, always preserving T1/T3 centroids) with X/Y axis labels (`ms`, `kN/m`, `spm`, `m:ss`, `%`) so isolated slowdown outliers no longer squash the running cloud to one side.
- **Zero-Flicker Readout Strip Height**: Locked consistent minimum heights on [`lap_elevation_overlay_chart.dart`](../lib/ui/tier4_splits/lap_inspector/lap_elevation_overlay_chart.dart) (`48 px` desktop / `60 px` mobile) and [`chart_hover_readout.dart`](../lib/ui/common/chart_hover_readout.dart) (`34 px` desktop / `48 px` mobile) so idle and active states never shift vertical layout on mouse enter/exit.
- **Lap Editor Track Desktop Left-Click Context Menu**: Switched [`lap_editor_track.dart`](../lib/ui/header/lap_editor_track.dart) desktop menu trigger from right-click (`onSecondaryTapDown` + `BrowserContextMenu` workaround, which raced with Windows Chrome's `mouseup` native context menu) to left-click (`onTapUp`) on both track lanes with `SystemMouseCursors.click`, matching mobile tap behavior while preserving horizontal pin drag.
- **Compact Color-Coded TopControlBar & Uniform Control Heights**: Removed the `Auto-Detected` / `Manual Override` chip and `Reset to Auto` link in [`top_control_bar.dart`](../lib/ui/header/top_control_bar.dart); the Run Type dropdown now tints green for the auto-detected type (with an `Auto` pill inside the menu and automatic reset on re-selection) and amber for manual overrides. Standardized all top-bar controls (Run Type, `EN|IT`, `Upload`, Profile dropdown, and Profile Manager icon) to `36 px` on desktop (`34 px` on mobile) with vertical centering.
- **Verification**: `0` `dart analyze` warnings, **`187 / 187`** passing Docker tests (including new click-only bottom-sheet, tabular target/legend, hover, zero-flicker height & KPI chip tests in [`tier3_hover_and_kpi_chips_test.dart`](../test/widget/tier3_hover_and_kpi_chips_test.dart) and [`localization_and_tooltips_test.dart`](../test/unit/localization_and_tooltips_test.dart)), and refreshed 42 Golden PNGs.

1. **Discovery, Sports-Science Consulting & PRD (`US-51`–`US-56`)**:
   - Formalized offline FIT hardware registry, 4-level HR provenance truthfulness, Gate 0 + 5-level deterministic sensor placement auto-inference (protecting HR-only `HRM 200` from false Tier 2 classification), conservative `Tier 4 — Estimated` fallback with mandatory amber Placement Unknown Warning, Bluetooth headphone (`OpenRun by Shokz`) & shoes/gear exclusion, athlete-only `RunnerProfile` cleanup, TCX v2 ingestion with 5-point smartphone-GPS speed hygiene & adaptive Stage 2 active gate, and weight-renormalized nullable 4-pillar degraded-telemetry scoring in [`docs/01-product/domain-guidelines.md`](./01-product/domain-guidelines.md) §12 (`domain-expert`) and [`docs/01-product/prd.md`](./01-product/prd.md) §13 (`analyst`).
2. **Architecture, 100% Dockerized Implementation & Code Review (`TASK-44`–`TASK-50`, `CREV-10: APPROVED`)**:
   - Authored §13 of [`docs/02-architecture/tech-spec.md`](./02-architecture/tech-spec.md) (`tech-lead`) preserving **zero new `pubspec.yaml` dependencies** (`flutter` + `archive` only; bundled `test/fixtures/25136401457.zip`) and **`0` Flutter imports in `lib/domain/`**.
   - Implemented [`detected_hardware.dart`](../lib/domain/models/detected_hardware.dart), [`fit_device_registry.dart`](../lib/domain/services/fit_device_registry.dart), auto-generated [`fit_device_catalog.g.dart`](../lib/domain/services/fit_device_catalog.g.dart) (`255` FIT SDK manufacturers & `507` Garmin products via Dockerized [`scripts/update-fit-devices.sh`](../scripts/update-fit-devices.sh)), [`hardware_detection_service.dart`](../lib/domain/services/hardware_detection_service.dart), [`tcx_parser.dart`](../lib/data/tcx/tcx_parser.dart), fixed [`activity_ingestor.dart`](../lib/data/fit/activity_ingestor.dart) (`mesg 0`/`23`/`147`/`206`/`207` + `.fit`/`.tcx`/`.zip` dispatch), adaptive [`signal_cleaner.dart`](../lib/domain/services/signal_cleaner.dart), weight-renormalized nullable [`threshold_evaluator.dart`](../lib/domain/services/threshold_evaluator.dart), athlete-only [`runner_profile.dart`](../lib/domain/models/runner_profile.dart) & [`profile_manager_modal.dart`](../lib/ui/header/profile_manager_modal.dart), [`hardware_details_sheet.dart`](../lib/ui/header/hardware_details_sheet.dart), [`placement_warning_banner.dart`](../lib/ui/header/placement_warning_banner.dart), [`telemetry_unavailable_card.dart`](../lib/ui/common/telemetry_unavailable_card.dart), updated [`activity_banner.dart`](../lib/ui/header/activity_banner.dart), degraded-telemetry Tiers 1–4 UX, 3-sample Clean Startup Empty State, and full `EN`/`IT` localization.
   - Passed Tech Lead Code Review (`CREV-10: APPROVED`) with **`0` `dart analyze` warnings**, **`182 / 182` passing Docker tests** (including 4-viewport `375×812`/`812×375`/`768×1024`/`1440×900` `EN` & `IT` zero-overflow sweep, generated FIT SDK catalog resolution tests, and all 5 synthetic placement/active-gate counter-tests), tri-fixture `diagnostic-report.{json,md}`, and **`42 / 42` Golden PNGs (`01`–`42`)**.
3. **Pre-Demo Domain Validation (`DREV-09: APPROVED_FOR_DEMO`)**:
   - Audited by `domain-expert` in [`docs/04-reviews/domain-reviews.md`](./04-reviews/domain-reviews.md): confirmed exact Sprint 1–8 invariance (`24915433799.zip`: `Garmin Epix Pro (Gen 2) 47mm`, **`84 / 100`**; `25271317917.zip`: **`Garmin fēnix 8 AMOLED (47/51mm)`**, `OpenRun by Shokz` excluded, **`71 / 100`**), TCX scientific truthfulness (`25136401457.zip`: `RunnerUp Pixel 11 Pro with barometer`, `27` laps, `10.08 km`, `5:12 /km`, `175 spm`, `Pa:Hr 2.92%`, weight-renormalized **`83 / 100`** over `2/4` pillars, zero fake `80/100` or `0.0` cells), and all 6 Sprint 9 Golden PNGs (`37`–`42`).
4. **Client Demo & User Sign-Off (`SPRINT_9_VALIDATED`)**:
   - Reviewed and officially validated (`VALIDATED`) by `user` in [`docs/01-product/feedback-log.md`](./01-product/feedback-log.md).

---

## Previous Milestone Checkpoints

### Sprint 8 + v1.7.3 / RunAnalyzer v1.7.3 — On-Demand Lap GPS Map, Elevation & L/R Balance Inspector (`US-44`–`US-50`, `TASK-38`–`TASK-43`)
- **Status**: `COMPLETED & VALIDATED` (`159 / 159` passing Docker tests across `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`, `0` `dart analyze` warnings, `CREV-09: APPROVED`, `DREV-08: APPROVED_FOR_DEMO`, Client `SPRINT_8_VALIDATED`, `36 / 36` Golden PNGs `01`–`36`; plus `v1.7.2` non-sticky edge-to-edge `ActivityBanner` & `v1.7.3` L/R GCT Balance map-inspector overlay).

### Sprint 7 + v1.6.1 / RunAnalyzer v1.6.1 — Lap & Phase Filter Editor, Non-Contiguous Biomechanics & Scroll/Elapsed-Time Polish (`US-37`–`US-43`, `TASK-32`–`TASK-37`)
- **Status**: `COMPLETED & VALIDATED` (`143 / 143` passing tests across `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`, `0` `dart analyze` warnings, `CREV-07` & `CREV-08: APPROVED`, `DREV-07: APPROVED_FOR_DEMO`, Client `SPRINT_7_VALIDATED`, `30 / 30` Golden PNGs `01`–`30`).

### Sprint 6 / RunAnalyzer v1.5 — Full Mobile & Responsive Web UI (`US-31`–`US-36`, `TASK-26`–`TASK-31`)
- **Status**: `COMPLETED & VALIDATED` (`121 / 121` passing tests across `375×812`, `812×375`, `768×1024`, `1440×900` in `EN` & `IT`, `0` `dart analyze` warnings, `CREV-06: APPROVED`, `DREV-06: APPROVED_FOR_DEMO`, Client `SPRINT_6_VALIDATED`, `24 / 24` Golden PNGs `01`–`24`).

### v1.4.2 Multi-Arch Docker Hub Release Automation (2026-12-07)
- **Status**: `COMPLETED` (4-stage multi-arch `Dockerfile`, manual GitHub Actions workflow `.github/workflows/docker-publish.yml`, `104 / 104` passing tests, `0` warnings).

### v1.4.1 Pre-Publication Clean Startup Update (`US-30`)
- **Status**: `COMPLETED` (clean empty startup state, primary Upload CTA + dual sample buttons + local-processing privacy notice, `104 / 104` passing tests).

### Sprint 5 / RunAnalyzer v1.4 (`US-25`–`US-29`, `TASK-21`–`TASK-25`)
- **Status**: `COMPLETED & VALIDATED` (`100/100` tests, `0` warnings, `CREV-05: APPROVED`, `DREV-05: APPROVED_FOR_DEMO`, Client `VALIDATED`).

### Sprint 4 / RunAnalyzer v1.3 (`US-20`–`US-24`, `TASK-16`–`TASK-20`)
- **Status**: `COMPLETED & VALIDATED` (`84/84` tests, `0` warnings, `CREV-04: APPROVED`, `DREV-04: APPROVED_FOR_DEMO`, Client `VALIDATED`).

### Sprint 3 / RunAnalyzer v1.2 (`US-15`–`US-19`, `TASK-11`–`TASK-15`)
- **Status**: `COMPLETED & VALIDATED` (`57/57` tests, `0` warnings, `DREV-03: APPROVED_FOR_DEMO`, Client `VALIDATED`).

### Sprint 2 / RunAnalyzer v1.1 (`US-10`–`US-14`, `TASK-06`–`TASK-10`)
- **Status**: `COMPLETED & VALIDATED` (`52/52` tests, `0` warnings, `DREV-02: APPROVED_FOR_DEMO`, Client `VALIDATED`).

### Sprint 1 / RunAnalyzer v1.0 (`US-01`–`US-09`, `TASK-01`–`TASK-05`)
- **Status**: `COMPLETED & VALIDATED` (`35/35` tests, `DREV-01: APPROVED_FOR_DEMO`, Client `VALIDATED`).
