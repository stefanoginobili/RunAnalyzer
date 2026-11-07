#!/usr/bin/env bash
# analyze.sh — Runs 'flutter pub get' and strict 'dart analyze' inside Docker
# Usage: ./scripts/analyze.sh or sh scripts/analyze.sh
if [ -z "${BASH_VERSION:-}" ]; then
  exec bash "$0" "$@"
fi
set -euo pipefail

SCRIPT_PATH="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "${SCRIPT_PATH}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

echo "=========================================================="
echo " Running RunAnalyzer Static Analysis (100% Dockerized)"
echo "=========================================================="

"${SCRIPT_DIR}/docker-shell.sh" bash -c "flutter pub get && dart analyze --fatal-warnings"

echo "=========================================================="
echo " Analysis Completed Successfully: 0 errors, 0 warnings! "
echo "=========================================================="
