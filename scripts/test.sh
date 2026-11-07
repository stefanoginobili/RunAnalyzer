#!/usr/bin/env bash
# test.sh — Runs unit, counter-test and golden test suite inside Docker
# Usage: ./scripts/test.sh [optional test path] or sh scripts/test.sh [optional test path]
if [ -z "${BASH_VERSION:-}" ]; then
  exec bash "$0" "$@"
fi
set -euo pipefail

SCRIPT_PATH="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "${SCRIPT_PATH}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

TEST_TARGET="${1:-test/}"

echo "=========================================================="
echo " Running RunAnalyzer Test Suite inside Docker: ${TEST_TARGET}"
echo "=========================================================="

"${SCRIPT_DIR}/docker-shell.sh" bash -c "flutter pub get && flutter test ${TEST_TARGET}"

echo "=========================================================="
echo " All Tests Passed Successfully!"
echo "=========================================================="
