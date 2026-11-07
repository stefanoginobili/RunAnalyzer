#!/usr/bin/env bash
# generate-reports.sh — Generates diagnostic-report.json/.md and PNG screenshots inside Docker
# Usage: ./scripts/generate-reports.sh or sh scripts/generate-reports.sh
if [ -z "${BASH_VERSION:-}" ]; then
  exec bash "$0" "$@"
fi
set -euo pipefail

SCRIPT_PATH="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "${SCRIPT_PATH}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

OUTPUT_DIR="${PROJECT_ROOT}/docs/04-reviews/screenshots"
mkdir -p "${OUTPUT_DIR}"

echo "=========================================================="
echo " Generating Diagnostic Reports & Visual Screenshots "
echo "=========================================================="

echo "[1/2] Generating diagnostic-report.json and diagnostic-report.md..."
"${SCRIPT_DIR}/docker-shell.sh" bash -c "flutter pub get && flutter test test/reports/diagnostic_report_generator_test.dart"

echo "[2/2] Rendering high-resolution dashboard & chart screenshots..."
"${SCRIPT_DIR}/docker-shell.sh" bash -c "flutter test test/goldens/dashboard_screenshots_test.dart"

echo "=========================================================="
echo " Evidence artifacts successfully written to: "
echo " ${OUTPUT_DIR}"
echo "=========================================================="
ls -lh "${OUTPUT_DIR}"
