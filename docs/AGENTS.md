# Contextual Rules for Documentation (`docs/`)

1. **English Only**: Every document, requirement, task, and review inside `docs/` must be written in English.
2. **Immediate Persistence of New Requirements**: Whenever a new functional, UX, domain, or technical requirement is expressed, it must be immediately recorded in `docs/` (`01-product/prd.md`, `01-product/domain-guidelines.md`, or `02-architecture/tech-spec.md`) so it persists across all future iterations.
3. **Traceability**: Every requirement in `01-product/prd.md` must have a unique identifier (e.g., `REQ-01`, `US-01`) referenced in technical tasks in `03-tasks/backlog.md` and in reviews in `04-reviews/`.
4. **Write Ownership**:
   - `00-project-status.md`: Updated by **Analyst** and **Tech Lead** at every phase transition.
   - `01-product/prd.md` & `01-product/feedback-log.md`: Managed by the **Analyst** (incorporating **User** feedback).
   - `01-product/domain-guidelines.md`: Managed by the **Domain Expert** and the **Analyst**.
   - `02-architecture/`: Managed exclusively by the **Tech Lead**.
   - `03-tasks/`: Created by the **Tech Lead**; the **Developer** only updates task status (`TODO` -> `IN_PROGRESS` -> `IN_REVIEW` -> `DONE`).
   - `04-reviews/code-reviews.md`: Managed exclusively by the **Tech Lead**.
   - `04-reviews/domain-reviews.md`: Managed by the **Domain Expert** (coordinated by the **Analyst** before client demos).
5. **Clarity & Conciseness**: Avoid redundant prose; use tables, bullet points, and verifiable checklists.
