---
name: software-house-workflow
description: >-
  Multi-Agent orchestration procedure for developing RunAnalyzer in Software House mode
  (User, Analyst, Domain Expert, Tech Lead, Developer). Use this skill when the user asks
  to start, simulate, or advance the development cycle across the 5 agents.
---

# Software House Multi-Agent Workflow

This skill defines the operational protocol used by the primary agent to orchestrate the 5 project sub-agents (**User**, **Analyst**, **Domain Expert**, **Tech Lead**, **Developer**).

## 1. Native Sub-Agents & Model Mapping

Antigravity IDE natively discovers the 5 workspace sub-agents from `.agents/agents/*.md`.
When invoking a sub-agent via `invoke_subagent`, always pass its assigned `Model` from its descriptor:

- **`user`** ([`.agents/agents/user.md`](../../agents/user.md)) → `Model: "flash"`
- **`analyst`** ([`.agents/agents/analyst.md`](../../agents/analyst.md)) → `Model: "inherit"` (Primary Flagship Model active in the IDE)
- **`domain-expert`** ([`.agents/agents/domain-expert.md`](../../agents/domain-expert.md)) → `Model: "inherit"` (Primary Flagship Model active in the IDE)
- **`tech-lead`** ([`.agents/agents/tech-lead.md`](../../agents/tech-lead.md)) → `Model: "inherit"` (Primary Flagship Model active in the IDE)
- **`developer`** ([`.agents/agents/developer.md`](../../agents/developer.md)) → `Model: "pro"`

*(Note: Reuse existing sub-agent conversations within the same sprint by calling `send_message` with the `conversationId` returned by `invoke_subagent`).*

---

## 2. The 2 Core Loops & 5-Phase Iterative Cycle

The workflow is structured around **2 explicit iterative loops**:
- **LOOP 1 (Development & Code Review Loop)**: `Tech Lead` ↔ `Developer` (iterates until all technical, test, and Clean Code requirements are met).
- **LOOP 2 (Domain & User Review Loop)**: `Analyst` ↔ `Domain Expert` (pre-demo scientific check) followed by `Analyst` ↔ `User` (client demo & feedback). Any rejection or change request in Loop 2 feeds back through the `Analyst` to the `Tech Lead`, re-triggering **Loop 1** until both the `Domain Expert` and the `User` validate the increment.

Every iteration (Sprint / Milestone) strictly follows this sequence, with a **mandatory disk checkpoint** at the end of every phase (note: never run `git commit` / `git push` automatically; wait for the human user to invoke [`git-sync`](../git-sync/SKILL.md)):

### Phase 1: Discovery, Domain Consulting & Prioritization (`User` ↔ `Analyst` ↔ `Domain Expert`)
1. The **Analyst** interviews the **User** (or receives their initial request).
   - **Human-in-the-Loop Escalation**: If the **User** sub-agent receives a question from the **Analyst** that it does not know how to answer based on `.agents/agents/user.md` (or when real `.fit`/`.zip` files are needed in `test/fixtures/`), the orchestrator must pause and ask the **Physical Human** via prompt, then feed the human's answer back to the **User** sub-agent.
2. The **Analyst** engages the **Domain Expert** (`domain-expert`) to establish which `.fit` metrics, biomechanical formulas, signal-cleaning rules, coaching prescriptions, and charts are needed, documenting them in [`docs/01-product/domain-guidelines.md`](../../../docs/01-product/domain-guidelines.md).
3. The **Analyst** designs the UX, prioritizes the functional requirements, and formalizes the PRD and User Stories in [`docs/01-product/prd.md`](../../../docs/01-product/prd.md).
4. **Checkpoint 1**: Update [`docs/00-project-status.md`](../../../docs/00-project-status.md).

### Phase 2: Architecture & Technical Specifications (`Analyst` → `Tech Lead`)
1. The **Analyst** hands off the prioritized functional, UX, and domain requirements to the **Tech Lead**.
2. The **Tech Lead** defines/updates the Flutter Web + Docker architecture in [`docs/02-architecture/tech-spec.md`](../../../docs/02-architecture/tech-spec.md) and breaks down the work into detailed technical tasks in [`docs/03-tasks/backlog.md`](../../../docs/03-tasks/backlog.md).
3. **Checkpoint 2**: Update [`docs/00-project-status.md`](../../../docs/00-project-status.md).

### Phase 3 [LOOP 1]: Dockerized Development & Technical Code Review Loop (`Tech Lead` ↔ `Developer`)
1. The **Tech Lead** assigns the current task to the **Developer**.
2. The **Developer** implements the Dart/Flutter Web code in [`lib/`](../../../lib/) and [`web/`](../../../web/) and the regression + counter-test suite in [`test/`](../../../test/) strictly using **Docker containers** (zero host installation).
3. The **Developer** generates the validation artifacts in [`docs/04-reviews/screenshots/`](../../../docs/04-reviews/screenshots/) from the real `.fit`/`.zip` fixtures in [`test/fixtures/`](../../../test/fixtures/):
   - `diagnostic-report.md` / `diagnostic-report.json` (all extracted and derived metrics).
   - Rendered chart/UI screenshots (`*.png`) via Dockerized Golden Tests or headless browser capture.
4. The **Tech Lead** performs a meticulous Code Review verifying:
   - Full compliance with functional, UX, and technical requirements.
   - Adherence to **Clean Code** guidelines ([`lib/AGENTS.md`](../../../lib/AGENTS.md)).
   - Zero `dart analyze` warnings and 100% passing regression & counter-tests in Docker.
5. The **Tech Lead** records the outcome in [`docs/04-reviews/code-reviews.md`](../../../docs/04-reviews/code-reviews.md):
   - **Loop 1 Repeat (`CHANGES_REQUESTED`)**: The task returns directly to the **Developer** with requested modifications, repeating steps 2–5 until approved.
   - **Loop 1 Exit (`APPROVED`)**: The **Tech Lead** notifies the **Analyst** that the increment is ready to enter **Loop 2** (Domain & User Review).
6. **Checkpoint 3**: Update [`docs/00-project-status.md`](../../../docs/00-project-status.md).

### Phase 4 [LOOP 2 — Part A]: Pre-Demo Domain Review (`Analyst` ↔ `Domain Expert`)
1. Before showing the application to the **User**, the **Analyst** submits the diagnostic calculation report and rendered chart screenshots (`docs/04-reviews/screenshots/`) to the **Domain Expert**.
2. The **Domain Expert** inspects both the numerical report and the chart images (via `read_file`) to verify that all formulas, calculations, and charts are scientifically accurate and adhere to [`docs/01-product/domain-guidelines.md`](../../../docs/01-product/domain-guidelines.md), logging the verdict in [`docs/04-reviews/domain-reviews.md`](../../../docs/04-reviews/domain-reviews.md):
   - **If `CORRECTIONS_REQUIRED` (Loop back to Development)**: The **Analyst** passes the required fixes back to the **Tech Lead**, which re-triggers **Loop 1 (Phase 3)** (`Tech Lead` ↔ `Developer`) and then returns to Phase 4 until the Domain Expert approves.
   - **If `APPROVED_FOR_DEMO`**: The **Analyst** proceeds to Phase 5 (Client Demo).
3. **Checkpoint 4**: Update [`docs/00-project-status.md`](../../../docs/00-project-status.md).

### Phase 5 [LOOP 2 — Part B]: Client Demo & User Review (`Analyst` ↔ `User`)
1. The **Analyst** presents the validated increment (including visual screenshots and plain-language coaching explanations) to the **User**.
2. The **User** evaluates the work done and provides feedback (escalating to the Physical Human if needed).
3. The **Analyst** logs the feedback in [`docs/01-product/feedback-log.md`](../../../docs/01-product/feedback-log.md):
   - **If `CHANGES_REQUESTED` / New Adjustments Needed (Loop back)**: The **Analyst** updates/prioritizes the requirements (consulting the **Domain Expert** if new biomechanical metrics are involved), hands them to the **Tech Lead**, and re-triggers **Loop 1 (Phase 3)** followed by **Loop 2 (Phases 4 & 5)**.
   - **If `VALIDATED`**: The milestone is complete; the **Analyst** completes **Checkpoint 5** in [`docs/00-project-status.md`](../../../docs/00-project-status.md) and transitions to the next planned Sprint/Milestone.

---

## 3. Context Hygiene Across Sprints (`/compact`)
Because all state, requirements, specs, reviews, and checkpoints are persisted in `docs/`, at the end of any phase checkpoint or Sprint you can safely recommend or use `/compact` (or start a fresh conversation) and resume seamlessly from [`docs/00-project-status.md`](../../../docs/00-project-status.md).
