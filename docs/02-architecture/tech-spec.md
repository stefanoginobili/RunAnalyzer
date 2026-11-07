# Technical Specifications & Architecture — RunAnalyzer

> **Author**: `tech-lead`  
> **Status**: `STACK DEFINED — AWAITING DETAILED ARCHITECTURE`

## 1. Technology Stack & Delivery Constraints

Based on the development team's expertise and agreement with the User:

- **Application Framework & Language**: **Flutter & Dart** (standard Flutter layout: `lib/`, `test/`, `web/`).
- **Target Platform (v1.0)**: **Flutter Web** (Browser-based application; client-side `.fit` and `.zip` archive processing).
- **Development & Build Environment**: **100% Dockerized (Zero Host Pollution) + Shell Script Automation (`scripts/`)**
  - No SDKs, compilers, or dependencies may ever be installed on the native host machine.
  - All CLI operations (`flutter`, `dart`, `pub`, tests, builds, dev server, diagnostic exports, screenshot generation) must be executed via Docker containers (`docker run`, `docker exec`, `docker compose`).
  - All recurring Docker commands must be encapsulated in clean, self-documented, and parameterized `sh`/`bash` scripts inside [`scripts/`](../../scripts/) so neither the Developer nor the Tech Lead has to type complex terminal commands manually.
- **Final Deliverable**: A production-ready **Docker container** packaging the built Flutter Web application (e.g., multi-stage `Dockerfile`: Flutter Web build stage -> lightweight static web server stage), ready for deployment once the project is completed.

## 2. Evidence-Based Validation Artifacts (For Domain Expert & Client Demos)

Because the **Domain Expert**, **Analyst**, and **User** are multimodal AI agents operating in the workspace, every milestone increment must produce two verifiable artifacts inside `docs/04-reviews/screenshots/` (generated via Docker on real `.fit`/`.zip` files placed in `test/fixtures/`):

1. **Diagnostic Calculation Report (`diagnostic-report.json` / `diagnostic-report.md`)**:
   - Produced by a pure-Dart test/CLI utility running the domain calculation engine against the fixture `.fit`/`.zip` file.
   - Outputs all extracted streams, cleaned data summaries, and derived biomechanical/physiological metrics (with units, intermediate values, and coaching triggers) so the **Domain Expert** can audit every formula to the decimal place.
2. **Visual Chart & UI Screenshots (`*.png`)**:
   - Produced inside Docker via **Flutter Golden Tests (`matchesGoldenFile`)** or headless browser capture of the running Flutter Web container.
   - Saved in `docs/04-reviews/screenshots/` so the **Domain Expert**, **Analyst**, and **User** can visually inspect the actual rendered charts, dashboards, and coaching cards using `read_file`.

## 3. System Architecture & Extensibility Constraints
- **Device-Agnostic Core + Pluggable Hardware Setup Profile**:
  - The `.fit` parser and biomechanical calculation engine must be **as device-agnostic as possible**, operating on canonical `.fit` data streams so the application remains valid if the User changes devices in the future.
  - Where calculation precision or signal filtering depends on the specific sensor setup (currently **Garmin Epix 2 Pro + HRM-200 Chest Strap + Running Dynamics Pod**), the hardware setup must be abstracted as a **configurable parameter / Hardware Profile** (a prime example of the Tech Lead's strategic foresight: minimal extra effort today so supporting a new device setup tomorrow only requires adding a new profile/extension).
- _[Further architectural details to be specified by the Tech Lead in Phase 2 after receiving the PRD and Domain Guidelines from the Analyst]_

## 4. Specific Quality & Clean Code Standards
In addition to the general rules in [`lib/AGENTS.md`](../../lib/AGENTS.md), the Developer must adhere to:
- Zero warnings/errors from `dart analyze` (executed via Docker).
- Passing automated test suite via `flutter test` (executed via Docker), including regression tests and **counter-tests** to prevent false-positive green tests.
- Clean separation between `.fit`/`.zip` binary parsing, biomechanical/physiological domain calculations (pure Dart), state management, and Flutter Web UI/chart widgets.
