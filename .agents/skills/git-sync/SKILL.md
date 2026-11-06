---
name: git-sync
description: >-
  Stages, commits using Conventional Commits format in English, and pushes all workspace
  changes to origin/main. Trigger this skill ONLY when explicitly requested or invoked by
  the human user (never automatically).
---

# Git Sync Skill (Manual Trigger Only)

This skill standardizes staging, committing, and pushing project changes to the remote GitHub repository (`origin/main`) when explicitly requested by the human user.

## Trigger Rule (Strict)

- **Manual Human Invocation Only**: Never execute `git commit` or `git push` automatically. Run this skill **only** when the human user explicitly invokes it (e.g., via `/git-sync` or by asking to sync).

## Execution Steps

1. **Check Status & Diff**:
   Run `git status --short` and `git diff` to inspect all modified and untracked files. If there are no changes, inform the user and stop.
2. **Stage All Relevant Changes**:
   Run `git add .` (verifying via `.gitignore` that no temporary or secret files are staged).
3. **Commit with Conventional Commits**:
   Construct a concise English commit message following the Conventional Commits specification:
   - `<type>[optional scope]: <imperative description under 50 chars>`
   - Allowed types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`.
4. **Push to Remote**:
   Run `git push origin main` and report the short commit hash to the user.
