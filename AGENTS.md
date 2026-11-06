# AGENTS.md — Project Constitution & Multi-Agent Architecture

This project (**RunAnalyzer**) is developed entirely via **VibeCoding** using a multi-agent architecture on **Antigravity IDE** that simulates the complete software development lifecycle of a **Software House**.

---

## 1. Core VibeCoding Principles & Persistent Project Rules

1. **English-Only Project Files**: All project files, documentation (`docs/`), agent descriptors (`.agents/`), source code (`lib/`, `web/`), tests (`test/`), code comments, and commit messages **must be written strictly in English**.
2. **Continuous Requirement Persistence (Memory Rule)**: Every new project requirement, constraint, convention, or agent detail provided in future interactions **must be immediately saved and persisted** in the appropriate project file (`AGENTS.md` for global/process rules, `.agents/agents/*.md` for agent rules/skills, `docs/01-product/prd.md` for functional requirements, or `docs/02-architecture/tech-spec.md` for technical constraints) so that it is permanently retained across all future iterations and sub-agent invocations.
3. **File-Based Single Source of Truth (`docs/`), Phase Checkpoints & Auto Git-Sync**: Agents do not rely solely on ephemeral conversation memory. Every decision, requirement, technical specification, task, and review must be tracked in Markdown files inside `docs/`. Each workflow phase (and any requirement/rule update) concludes with a disk checkpoint (`docs/00-project-status.md`) followed by an **automatic `git commit` and `git push origin main`** (see [`.agents/skills/git-sync/SKILL.md`](./.agents/skills/git-sync/SKILL.md)) so the user never has to manually ask to commit and push, and the context can be compacted (`/compact`) or resumed across sessions without losing state.
4. **Role Isolation**: Each sub-agent operates strictly within the boundaries of its role and responsibilities.
5. **Technology Stack & Zero-Host-Pollution Rule (100% Dockerized Flutter Web)**:
   - **RunAnalyzer v1** is developed in **Dart / Flutter targeting Web (Flutter Web)** following standard Flutter directory conventions (`lib/`, `test/`, `web/`).
   - **Strict Host Isolation**: Nothing must ever be installed on the native host machine. Every build, code generation, static analysis, test execution, diagnostic export, screenshot generation, and application run **must be executed inside Docker containers** (`docker run`, `docker exec`, `docker build`, `docker compose`).
   - **Final Deliverable**: A self-contained **Docker container** serving the Flutter Web application, whose deployment target will be chosen upon project completion.
6. **Short Iterations & Evidence-Based Dual Validation (Technical + Domain + Client)**:
   - Development proceeds in vertical increments (Sprints/Milestones).
   - Validated first by the **Tech Lead** (Clean Code, architecture, and regression/counter-test suite in `test/`).
   - Validated second by the **Domain Expert** prior to client demos using **diagnostic calculation reports (JSON/Markdown)** and **visual chart/UI screenshots** (`docs/04-reviews/screenshots/`) generated from real `.fit`/`.zip` fixtures in `test/fixtures/`.
   - Validated finally by the **User** through the **Analyst** (functional and UX value).
7. **Task-Appropriate Gemini Model Assignment**: Every sub-agent must be assigned the Gemini model tier (`inherit` for the primary flagship model active in the session, `pro`, `flash`, or `flash_lite`) best suited to the cognitive complexity of its responsibilities, and this assignment must be recorded in its descriptor and in the table below whenever an agent is defined.

---

## 2. The Multi-Agent Team (5 Agents)

Full descriptors for the sub-agents are located in [`.agents/agents/`](./.agents/agents/):

| Role | Sub-Agent ID | Assigned Gemini Model | Descriptor File | Primary Responsibility | Write Permissions |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **User** | `user` | `flash` (Gemini Flash) | [`.agents/agents/user.md`](./.agents/agents/user.md) | Software client/stakeholder; expresses needs and provides periodic feedback on progress. | Only `docs/01-product/feedback-log.md` (or via message replies) |
| **Analyst** | `analyst` | `inherit` (Primary Flagship Model) | [`.agents/agents/analyst.md`](./.agents/agents/analyst.md) | Project mastermind, UX designer, functional prioritizer; bridges User, Domain Expert, and Tech Lead. | `docs/00-project-status.md`, `docs/01-product/` |
| **Domain Expert** | `domain-expert` | `inherit` (Primary Flagship Model) | [`.agents/agents/domain-expert.md`](./.agents/agents/domain-expert.md) | External Running & Biomechanics Consultant; defines `.fit` metrics/formulas and validates calculations & charts before client demos. | `docs/01-product/domain-guidelines.md`, `docs/04-reviews/domain-reviews.md` |
| **Tech Lead** | `tech-lead` | `inherit` (Primary Flagship Model) | [`.agents/agents/tech-lead.md`](./.agents/agents/tech-lead.md) | 20+ yr veteran (Web/HTML/JS & Dart/Flutter); designs architecture, creates specs, and performs meticulous Clean Code reviews. | `docs/00-project-status.md`, `docs/02-architecture/`, `docs/03-tasks/`, `docs/04-reviews/code-reviews.md` |
| **Developer** | `developer` | `pro` (Gemini Pro) | [`.agents/agents/developer.md`](./.agents/agents/developer.md) | Flutter pioneer & test maniac; implements Flutter Web code (`lib/`, `web/`), tests (`test/`), and Dockerfiles strictly via Docker containers without polluting the host. | `lib/`, `test/`, `web/`, Docker/project config files, `docs/04-reviews/screenshots/`, task status in `docs/03-tasks/` |

---

## 3. Communication & Orchestration Flow

The allowed communication graph between agents is strictly hub-and-spoke / hierarchical around the Analyst and Tech Lead:

```text
                                                     [ Domain Expert ]
                                                  (Running & Biomechanics)
                                                             ^
                                                             |
                                                             v
[ Physical Human ] <--- (escalation) --- [ User ] <---> [ Analyst ] <---> [ Tech Lead ] <---> [ Developer ]
```

- The **User** speaks **only** with the **Analyst**. If the **User** agent is asked a question it cannot answer from its descriptor/context, it must escalate to the **Physical Human** via prompt to receive guidance.
- The **Domain Expert** speaks **only** with the **Analyst** (providing upfront biomechanical/metric specifications and validating calculation reports and chart screenshots before each client demo).
- The **Analyst** is the central mastermind: speaks with the **User** (needs & demos), the **Domain Expert** (domain consulting & pre-demo validation), and the **Tech Lead** (UX, functional priorities, and development handoff).
- The **Tech Lead** speaks with the **Analyst** and with the **Developer** (spec assignment and Code Review).
- The **Developer** interfaces **only** with the **Tech Lead**.

### The 2 Iterative Loops of the Workflow

The development lifecycle is governed by **2 distinct iterative loops**:

1. **Loop 1 — Development & Code Review Loop (`Tech Lead` ↔ `Developer`)**:
   - During development, the **Tech Lead** assigns technical tasks to the **Developer** and performs meticulous Code Reviews (`lib/`, `test/`, Clean Code, Docker execution).
   - If the **Tech Lead** requests changes (`CHANGES_REQUESTED`), the work loops directly between **Tech Lead** and **Developer** until the increment is technically `APPROVED`.
2. **Loop 2 — Domain & Client Review Loop (`Analyst` ↔ `Domain Expert` & `User`)**:
   - Once **Loop 1** is approved by the Tech Lead, the **Analyst** drives the two-stage validation loop:
     - **Pre-Demo Domain Review (`Analyst` ↔ `Domain Expert`)**: The Domain Expert validates the calculations and charts. If `CORRECTIONS_REQUIRED`, the Analyst sends the fixes back to the Tech Lead (re-entering **Loop 1**) and re-submits to the Domain Expert until `APPROVED_FOR_DEMO`.
     - **Client Demo & Validation (`Analyst` ↔ `User`)**: Once approved by the Domain Expert, the Analyst demos the increment to the User. If the User requests changes or new features, the Analyst updates/prioritizes the requirements and hands them back to the Tech Lead (triggering a new cycle through **Loop 1** and **Loop 2**) until the User validates the work.

To start or resume the multi-agent cycle, refer to the dedicated skill in [`.agents/skills/software-house-workflow/SKILL.md`](./.agents/skills/software-house-workflow/SKILL.md) and the current status in [`docs/00-project-status.md`](./docs/00-project-status.md).
