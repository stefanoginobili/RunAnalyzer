#!/usr/bin/env bash
# build-and-serve.sh — Builds and starts the RunAnalyzer Flutter Web service via Docker Compose,
# then waits for Enter (or Ctrl+C) before tearing down the Compose stack.
# Usage: ./scripts/build-and-serve.sh [port] or sh scripts/build-and-serve.sh [port]
if [ -z "${BASH_VERSION:-}" ]; then
  exec bash "$0" "$@"
fi
set -euo pipefail

SCRIPT_PATH="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "${SCRIPT_PATH}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
COMPOSE_FILE="${PROJECT_ROOT}/docker-compose.yml"

export PORT="${1:-8080}"
LEGACY_CONTAINER_NAME="runanalyzer-web-server"

if docker compose version >/dev/null 2>&1; then
  COMPOSE_CMD=(docker compose)
elif command -v docker-compose >/dev/null 2>&1; then
  COMPOSE_CMD=(docker-compose)
else
  echo "[build-and-serve.sh] Error: neither 'docker compose' nor 'docker-compose' is available." >&2
  exit 1
fi

CLEANED_UP=0
cleanup() {
  if [ "${CLEANED_UP}" -eq 1 ]; then
    return
  fi
  CLEANED_UP=1
  echo ""
  echo "[build-and-serve.sh] Stopping and tearing down Docker Compose stack..."
  "${COMPOSE_CMD[@]}" -f "${COMPOSE_FILE}" down
  echo "[build-and-serve.sh] Docker Compose stack stopped."
}

echo "=========================================================="
echo " Building & Serving RunAnalyzer Web (Docker Compose)      "
echo "=========================================================="

# Remove legacy standalone container if left running from previous script versions
if docker ps -a --format '{{.Names}}' | grep -q "^${LEGACY_CONTAINER_NAME}$"; then
  echo "[build-and-serve.sh] Removing legacy container '${LEGACY_CONTAINER_NAME}'..."
  docker rm -f "${LEGACY_CONTAINER_NAME}" >/dev/null 2>&1 || true
fi

echo "[build-and-serve.sh] Starting 'web' service on http://localhost:${PORT}..."
"${COMPOSE_CMD[@]}" -f "${COMPOSE_FILE}" up -d --build web

trap cleanup INT TERM

sleep 2

echo "=========================================================="
echo " RunAnalyzer is live at: http://localhost:${PORT} "
echo " Press [Enter] to stop and tear down Docker Compose... "
echo "=========================================================="

read -r || true
cleanup
