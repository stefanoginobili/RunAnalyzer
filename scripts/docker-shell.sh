#!/usr/bin/env bash
# docker-shell.sh — Run an arbitrary command inside the RunAnalyzer Flutter Docker environment
# Usage: ./scripts/docker-shell.sh [command...] or sh scripts/docker-shell.sh [command...]
if [ -z "${BASH_VERSION:-}" ]; then
  exec bash "$0" "$@"
fi
set -euo pipefail

SCRIPT_PATH="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "${SCRIPT_PATH}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

IMAGE_NAME="runanalyzer:dev-test"

# Ensure image exists or build it
if ! docker image inspect "${IMAGE_NAME}" >/dev/null 2>&1; then
  echo "[scripts/docker-shell.sh] Building Docker test environment image '${IMAGE_NAME}'..."
  docker build --target dev-test -t "${IMAGE_NAME}" "${PROJECT_ROOT}"
fi

if [ $# -eq 0 ]; then
  echo "[scripts/docker-shell.sh] Starting interactive bash shell inside container..."
  docker run --rm -it \
    -v "${PROJECT_ROOT}:/app" \
    -v runanalyzer-pub-cache:/root/.pub-cache \
    -w /app \
    "${IMAGE_NAME}" bash
else
  docker run --rm \
    -v "${PROJECT_ROOT}:/app" \
    -v runanalyzer-pub-cache:/root/.pub-cache \
    -w /app \
    "${IMAGE_NAME}" "$@"
fi
