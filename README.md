# RunAnalyzer 🏃‍♂️📊

**RunAnalyzer** is a web application for runners designed to perform deep biomechanical and physiological analysis on `.fit` activity files (and `.zip` exports from Garmin Connect).

Built to go beyond standard fitness platforms, RunAnalyzer extracts raw and derived running dynamics metrics, visualizes trends and correlations through interactive charts, and translates complex sports science into clear, actionable coaching advice—just like having a real running coach by your side.

---

## ✨ Key Highlights

- **Direct `.fit` & `.zip` Support**: Upload raw `.fit` files or `.zip` archives exported directly from Garmin Connect.
- **Deep Biomechanical & Physiological Analysis**: Analyze running dynamics, cardiac drift, leg spring stiffness, ground contact balance, vertical ratio, cadence/stride correlations, and fatigue degradation.
- **Virtual Running Coach Insights**: Understand whether your running biomechanics are on track, what needs improvement, and how to correct your form through plain-language explanations and practical cues.
- **Device-Agnostic & Extensible**: Works with standard `.fit` streams while supporting configurable hardware setup profiles for maximum calculation accuracy.
- **100% Containerized Flutter Web App**: Built with **Dart & Flutter Web** and packaged as a self-contained **Docker** container.

---

## 🤖 VibeCoding & Multi-Agent Development

This repository is developed entirely through **VibeCoding** on **Antigravity IDE** using a 5-agent Software House architecture powered by **Gemini**:

- **User (`user`)**: The amateur runner and product stakeholder.
- **Analyst (`analyst`)**: Functional & UX mastermind coordinating product vision and priorities.
- **Domain Expert (`domain-expert`)**: Running & Biomechanics Consultant defining scientific models and validating results.
- **Tech Lead (`tech-lead`)**: Software architect and meticulous Clean Code reviewer.
- **Developer (`developer`)**: Flutter Web & Docker engineer with a strong focus on regression and counter-testing.

For architectural rules and multi-agent workflows, see [`AGENTS.md`](./AGENTS.md) and [`docs/`](./docs/).

---

## 🐳 Docker Hub Release & Deployment

Production builds are published to **Docker Hub** as unified multi-architecture images (**`linux/amd64`** and **`linux/arm64`**) via the manually triggered GitHub Actions workflow [`.github/workflows/docker-publish.yml`](./.github/workflows/docker-publish.yml).

- **Image Tag Format**: `yyyyMMdd.sssss` (UTC date + 5-digit zero-padded seconds elapsed since `00:00:00 UTC`), plus optional `:latest` controlled by the `push_latest` workflow input.
- **Required GitHub Environment (`release`) Configuration**:
  - **Environment Variables**: `DOCKERHUB_USERNAME` (Docker Hub username) and `DOCKERHUB_REPOSITORY` (explicit repository name, e.g., `runanalyzer` or `org/runanalyzer`; no default fallback).
  - **Environment Secrets**: `DOCKERHUB_TOKEN` (Docker Hub Personal Access Token with **Read & Write** scope).
- **Triggering a Release**: Open **GitHub → Actions → Build & Push Docker Image (Docker Hub) → Run workflow**, choose `push_latest` and `run_checks` options, and run.
- **Running a Published Image**:
  ```bash
  docker run --rm -p 8080:8080 <dockerhub-username>/<dockerhub-repository>:<tag>
  ```
