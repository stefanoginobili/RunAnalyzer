#!/usr/bin/env bash
# build-and-serve.sh — Builds Flutter Web production build and starts Docker Nginx container on port 8080
# Usage: ./scripts/build-and-serve.sh [port] or sh scripts/build-and-serve.sh [port]
if [ -z "${BASH_VERSION:-}" ]; then
  exec bash "$0" "$@"
fi
set -euo pipefail

SCRIPT_PATH="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "${SCRIPT_PATH}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

PORT="${1:-8080}"
IMAGE_NAME="runanalyzer:web"
CONTAINER_NAME="runanalyzer-web-server"

echo "=========================================================="
echo " Building RunAnalyzer Flutter Web (Docker Multi-stage)    "
echo "=========================================================="

# Build production Nginx image (triggers dev-test -> web-builder -> prod-web)
echo "[build-and-serve.sh] Building production Nginx image '${IMAGE_NAME}'..."
docker build --target prod-web -t "${IMAGE_NAME}" "${PROJECT_ROOT}"

# Stop existing container if running
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
  echo "[build-and-serve.sh] Stopping existing container '${CONTAINER_NAME}'..."
  docker rm -f "${CONTAINER_NAME}" >/dev/null 2>&1 || true
fi

echo "[build-and-serve.sh] Starting '${CONTAINER_NAME}' on http://localhost:${PORT}..."
docker run -d --name "${CONTAINER_NAME}" -p "${PORT}:8080" "${IMAGE_NAME}"

sleep 2

echo "=========================================================="
echo " RunAnalyzer is live at: http://localhost:${PORT} "
echo " Stop with: docker stop ${CONTAINER_NAME} "
echo "=========================================================="
