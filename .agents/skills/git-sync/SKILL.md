---
name: git-sync
description: >-
  Automatically stages, commits using Conventional Commits format, and pushes all
  workspace changes to origin/main. Use this skill automatically at the end of every
  workflow phase checkpoint, after persisting new project requirements/rules, or whenever
  a logical unit of work is completed, so the user never has to manually ask to commit and push.
---

# Git Sync Skill (Auto-Commit & Push)

This skill standardizes and automates committing and pushing project changes to the remote GitHub repository (`origin/main`) so the user never has to manually type "commit and push".

## When to Trigger

1. **Automatically after any Requirement or Rule Update**: Whenever `AGENTS.md`, `.agents/`, or `docs/` are updated with new user requirements or project rules.
2. **Automatically at Every Workflow Phase Checkpoint**: At the end of Phases 1, 2, 3, 4, and 5 in `software-house-workflow`.
3. **On Demand**: Whenever the user asks to sync, save, or checkpoint the repository.

## Execution Steps

1. **Check Status & Diff**:
   Run `git status --short` and `git diff` to inspect all modified and untracked files. If there are no changes, stop.
2. **Stage All Relevant Changes**:
   Run `git add .` (verifying via `.gitignore` that no temporary or secret files are staged).
3. **Commit with Conventional Commits**:
   Construct a concise English commit message following the Conventional Commits specification:
   - `<type>[optional scope]: <imperative description under 50 chars>`
   - Allowed types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`.
4. **Push to Remote**:
   Run `git push origin main` and report the short commit hash to the user.
