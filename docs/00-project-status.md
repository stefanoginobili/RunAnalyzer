# Project Status — RunAnalyzer

- **Current Phase**: `07 - Multi-Arch Docker Hub CI/CD Release Automation`
- **Iteration / Sprint**: `v1.4.2 CI/CD Release Pipeline (Manual GitHub Actions -> Docker Hub)`
- **Active Agent**: `Direct Infrastructure Update`
- **Last Updated**: 2026-12-07

---

## Progress Summary

| Phase | Status | Reference Document | Owner |
| :--- | :--- | :--- | :--- |
| 1. Agent Profiles & Skills Definition | `COMPLETED` | [`.agents/agents/`](../.agents/agents/) | Initial Setup |
| 2. Discovery, Domain Consulting & PRD/UX (Sprint 5) | `COMPLETED` | [`docs/01-product/feedback-log.md`](./01-product/feedback-log.md), [`docs/01-product/domain-guidelines.md`](./01-product/domain-guidelines.md) (§8), [`docs/01-product/prd.md`](./01-product/prd.md) (§8) | `user` ↔ `analyst` ↔ `domain-expert` |
| 3. Architecture & Technical Specs (Sprint 5) | `COMPLETED` | [`docs/02-architecture/tech-spec.md`](./02-architecture/tech-spec.md) (§8), [`docs/03-tasks/backlog.md`](./03-tasks/backlog.md) (`TASK-21`–`TASK-25`) | `tech-lead` |
| 4. Development & Technical Code Review (Sprint 5) | `COMPLETED` | [`docs/03-tasks/backlog.md`](./03-tasks/backlog.md), [`docs/04-reviews/code-reviews.md`](./04-reviews/code-reviews.md) (`CREV-05: APPROVED`) | `tech-lead` ↔ `developer` |
| 5. Pre-Demo Domain Review (Sprint 5) | `COMPLETED` | [`docs/04-reviews/domain-reviews.md`](./04-reviews/domain-reviews.md) (`DREV-05: APPROVED_FOR_DEMO`) | `analyst` ↔ `domain-expert` |
| 6. User Validation & Feedback (Sprint 5) | `COMPLETED` | [`docs/01-product/feedback-log.md`](./01-product/feedback-log.md) (`SPRINT_5_VALIDATED`) | `analyst` ↔ `user` |
| 7. Multi-Arch Docker Hub CI/CD Release Automation | `COMPLETED` | [`.github/workflows/docker-publish.yml`](../.github/workflows/docker-publish.yml), [`Dockerfile`](../Dockerfile), [`docs/02-architecture/tech-spec.md`](./02-architecture/tech-spec.md) (§9) | Infrastructure Update |

---

## v1.4.2 Multi-Arch Docker Hub Release Automation

- **Dockerfile Multi-Arch Optimization**: Refactored [`Dockerfile`](../Dockerfile) into 4 stages (`flutter-base` on `--platform=$BUILDPLATFORM`, `dev-test`, `web-builder`, and multi-arch `prod-web` on `nginx:alpine`) with `pubspec.lock` caching so Flutter Web compiles once natively while producing unified `linux/amd64` and `linux/arm64` images.
- **Manual GitHub Actions Pipeline**: Added [`.github/workflows/docker-publish.yml`](../.github/workflows/docker-publish.yml) (`workflow_dispatch` with `push_latest` and `run_checks` boolean inputs), atomic UTC tag generation (`yyyyMMdd.sssss`, 5-digit zero-padded seconds since midnight UTC), 2-job credential isolation (`quality-gate` → `build-and-push`), and dedicated GitHub Environment `release` requiring explicit `DOCKERHUB_USERNAME`, `DOCKERHUB_REPOSITORY` (no default), and `DOCKERHUB_TOKEN` (PAT with `Read & Write`).
- **Verification**: Verified UTC tag edge cases inside Linux Docker, `0` `dart analyze` warnings, `104 / 104` passing tests in `dev-test` and via `./scripts/analyze.sh` + `./scripts/test.sh`, YAML validity, and local Docker Buildx multi-arch (`linux/amd64` + `linux/arm64`) OCI manifest generation.

---

## v1.4.1 Pre-Publication Clean Startup Update (`US-30`)

- **Startup Behavior**: Removed automatic sample loading from [`lib/state/app_controller.dart`](../lib/state/app_controller.dart) (`initialize()`) so the app launches with `analyzedActivity == null` while preserving locale resolution and the default runner profile. Also fixed `reanalyze()` to call `notifyListeners()` when no activity is loaded so language switching (`EN | IT`) and profile management refresh the empty state immediately.
- **Empty State & Top Bar UX**: Upgraded [`lib/ui/dashboard_screen.dart`](../lib/ui/dashboard_screen.dart) (`_buildEmptyState`) and [`lib/l10n/app_strings.dart`](../lib/l10n/app_strings.dart) with a centered dark-lab card featuring a primary **Upload `.FIT` / `.ZIP` File** CTA, secondary sample buttons (`Long Run — 28.9 km`, `4x1600m Threshold — 12.1 km`), and a bilingual local-processing privacy notice; removed the redundant `Samples ▾` dropdown from [`lib/ui/header/top_control_bar.dart`](../lib/ui/header/top_control_bar.dart).
- **Verification**: Added [`test/widget/startup_empty_state_test.dart`](../test/widget/startup_empty_state_test.dart) (`4` new tests); verified `0` `dart analyze` warnings, `104 / 104` passing tests, and clean `prod-web` Docker image build inside Docker.

---

## Checkpoint 5 Summary (Sprint 5 / RunAnalyzer v1.4 Evolution Completed)

1. **Product & Scientific Specifications (`US-25`–`US-29`)**:
   - Authored Section 8 of [`docs/01-product/domain-guidelines.md`](./01-product/domain-guidelines.md) and Section 8 of [`docs/01-product/prd.md`](./01-product/prd.md) establishing the top **`Activity Trim & Lap Editor`** as the single source of truth for full-run editable laps (`EditableLap`, `LapSource`: `FIT Laps`, `Auto 1 km`, `Custom`), `50.0 m` minimum lap guardrail, dominant-segment merge phase inheritance, sequential renumbering, manual phase assignment (`Warm-Up`, `Active`, `Rest`, `Cool-Down`, `Unstructured`), non-intrusive `Apply Phase Trim` ($G_{\text{eff}} = 0\text{ s}$), unified Chart 1/3/4/5/7B sync, and 23-key `en`/`it` glossary.
2. **Clean Architecture & 100% Dockerized Implementation (`TASK-21`–`TASK-25`)**:
   - Built pure-Dart [`lib/domain/models/editable_lap.dart`](../lib/domain/models/editable_lap.dart) and [`lib/domain/services/lap_editor_service.dart`](../lib/domain/services/lap_editor_service.dart), upgraded [`lib/domain/services/split_calculator.dart`](../lib/domain/services/split_calculator.dart), [`lib/domain/services/activity_analyzer.dart`](../lib/domain/services/activity_analyzer.dart), [`lib/domain/models/analyzed_activity.dart`](../lib/domain/models/analyzed_activity.dart), and [`lib/state/app_controller.dart`](../lib/state/app_controller.dart) (strictly in-memory session state).
   - Built pixel-aligned 3-band [`lib/ui/header/lap_editor_track.dart`](../lib/ui/header/lap_editor_track.dart) (`Top Lane` draggable pins + phase ribbon, `Middle` GAP/HR sparkline + vertical dashed drop-lines + localized legend, `Bottom Lane` continuous `RangeSlider`, scoped `kIsWeb` right-click suppression, dark-lab `showMenu`), upgraded [`lib/ui/header/activity_trim_panel.dart`](../lib/ui/header/activity_trim_panel.dart), synchronized [`lib/ui/tier2_timeseries/synchronized_explorer_chart.dart`](../lib/ui/tier2_timeseries/synchronized_explorer_chart.dart) (vertical dashed lap dividers + decluttered `L*` tags), [`lib/ui/tier3_correlations/gait_duty_ribbon_chart.dart`](../lib/ui/tier3_correlations/gait_duty_ribbon_chart.dart), [`lib/ui/tier3_correlations/gct_asymmetry_chart.dart`](../lib/ui/tier3_correlations/gct_asymmetry_chart.dart), and [`lib/ui/tier4_splits/splits_heatmap_table.dart`](../lib/ui/tier4_splits/splits_heatmap_table.dart) (removed redundant toggle; added read-only sync pill).
   - Passed Tech Lead Code Review (`CREV-05: APPROVED` in [`docs/04-reviews/code-reviews.md`](./04-reviews/code-reviews.md)): `0` Flutter imports in `lib/data/` & `lib/domain/`, `0` `dart analyze` warnings, and `100 / 100` passing automated tests inside Docker.
3. **Pre-Demo Domain Validation (`DREV-05`)**:
   - Audited and signed off as `APPROVED_FOR_DEMO` by `domain-expert` in [`docs/04-reviews/domain-reviews.md`](./04-reviews/domain-reviews.md) across Scenarios A1, A2, B, and all 4 Sprint 5 screenshots (`15`–`18`).
4. **Client Demo & User Sign-Off (`VALIDATED`)**:
   - Dual-fixture [`diagnostic-report.md`](./04-reviews/screenshots/diagnostic-report.md) and all 4 Sprint 5 Golden PNG screenshots (`15-*.png` through `18-*.png`) reviewed and validated by `user` in [`docs/01-product/feedback-log.md`](./01-product/feedback-log.md).

---

## Previous Milestone Checkpoints

### Sprint 4 / RunAnalyzer v1.3 (`US-20`–`US-24`, `TASK-16`–`TASK-20`)
- **Status**: `COMPLETED & VALIDATED` (`84/84` tests, `0` `dart analyze` warnings, `CREV-04: APPROVED`, `DREV-04: APPROVED_FOR_DEMO`, Client `VALIDATED` in [`docs/01-product/feedback-log.md`](./01-product/feedback-log.md)).

### Sprint 3 / RunAnalyzer v1.2 (`US-15`–`US-19`, `TASK-11`–`TASK-15`)
- **Status**: `COMPLETED & VALIDATED` (`57/57` tests, `0` `dart analyze` issues, `DREV-03: APPROVED_FOR_DEMO`, Client `VALIDATED` in [`docs/01-product/feedback-log.md`](./01-product/feedback-log.md)).

### Sprint 2 / RunAnalyzer v1.1 (`US-10`–`US-14`, `TASK-06`–`TASK-10`)
- **Status**: `COMPLETED & VALIDATED` (`52/52` tests, `DREV-02: APPROVED_FOR_DEMO`, Client `VALIDATED` in [`docs/01-product/feedback-log.md`](./01-product/feedback-log.md)).

### Sprint 1 / RunAnalyzer v1.0 (`US-01`–`US-09`, `TASK-01`–`TASK-05`)
- **Status**: `COMPLETED & VALIDATED` (`35/35` tests, `DREV-01: APPROVED_FOR_DEMO`, Client `VALIDATED` in [`docs/01-product/feedback-log.md`](./01-product/feedback-log.md)).
