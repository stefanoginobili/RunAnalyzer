#!/usr/bin/env bash
# cache-bust-web.sh — Post-build cache-busting step for Flutter Web release output.
#
# Computes a deterministic content hash across the compiled Flutter Web bundle
# (optionally prefixed with BUILD_VERSION, e.g. CI UTC tag yyyyMMdd.sssss),
# moves all versioned static assets under `v/<BUILD_ID>/`, rewrites `index.html`,
# `manifest.json`, and `version.json`, and installs a self-healing legacy shim
# at `/flutter_bootstrap.js` for pre-migration cached HTML snapshots.
#
# Usage:
#   ./scripts/cache-bust-web.sh [web_build_dir]
#   BUILD_VERSION=20261207.12345 ./scripts/cache-bust-web.sh build/web

if [ -z "${BASH_VERSION:-}" ]; then
  exec bash "$0" "$@"
fi
set -euo pipefail

WEB_DIR="${1:-build/web}"
BUILD_VERSION="${BUILD_VERSION:-}"

if [ ! -d "${WEB_DIR}" ]; then
  echo "[cache-bust-web.sh] Error: directory '${WEB_DIR}' does not exist." >&2
  exit 1
fi

if [ -d "${WEB_DIR}/v" ]; then
  echo "[cache-bust-web.sh] Error: '${WEB_DIR}/v' already exists. Run against a fresh 'flutter build web' output." >&2
  exit 1
fi

for required_file in index.html flutter_bootstrap.js main.dart.js version.json manifest.json; do
  if [ ! -f "${WEB_DIR}/${required_file}" ]; then
    echo "[cache-bust-web.sh] Error: expected '${WEB_DIR}/${required_file}' not found." >&2
    exit 1
  fi
done

hash_cmd() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$@"
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$@"
  else
    echo "[cache-bust-web.sh] Error: neither 'sha256sum' nor 'shasum' is available." >&2
    exit 1
  fi
}

# Compute deterministic 12-char SHA-256 content hash over all compiled bundle files
CONTENT_HASH="$(
  (
    cd "${WEB_DIR}"
    find . -type f ! -name '.last_build_id' ! -name '.gitkeep' \
      | LC_ALL=C sort \
      | while IFS= read -r rel_path; do
          hash_cmd "${rel_path}"
        done
  ) | hash_cmd | awk '{print substr($1, 1, 12)}'
)"

if [ -z "${CONTENT_HASH}" ]; then
  echo "[cache-bust-web.sh] Error: failed to compute content hash." >&2
  exit 1
fi

SAFE_VERSION="$(printf '%s' "${BUILD_VERSION}" | tr -cd 'A-Za-z0-9._-')"
if [ -n "${SAFE_VERSION}" ]; then
  BUILD_ID="${SAFE_VERSION}-${CONTENT_HASH}"
else
  BUILD_ID="${CONTENT_HASH}"
fi

VERSION_DIR="${WEB_DIR}/v/${BUILD_ID}"
mkdir -p "${VERSION_DIR}"

echo "[cache-bust-web.sh] Stamping web bundle with BUILD_ID='${BUILD_ID}'..."

# Move compiled JS/Wasm entrypoints and deferred chunks into v/<BUILD_ID>/
for file_pattern in \
  flutter_bootstrap.js \
  flutter.js \
  main.dart.js \
  main.dart.js.map \
  main.dart.wasm \
  main.dart.mjs; do
  if [ -f "${WEB_DIR}/${file_pattern}" ]; then
    mv "${WEB_DIR}/${file_pattern}" "${VERSION_DIR}/${file_pattern}"
  fi
done

shopt -s nullglob
for chunk in "${WEB_DIR}"/main.dart.js_*.part.js "${WEB_DIR}"/main.dart.js_*.part.js.map; do
  mv "${chunk}" "${VERSION_DIR}/"
done
shopt -u nullglob

# Move static asset directories into v/<BUILD_ID>/
for asset_dir in assets canvaskit icons; do
  if [ -d "${WEB_DIR}/${asset_dir}" ]; then
    mv "${WEB_DIR}/${asset_dir}" "${VERSION_DIR}/${asset_dir}"
  fi
done

# Copy favicons into v/<BUILD_ID>/ while retaining root fallbacks for direct browser requests
for icon_file in favicon.svg favicon.png; do
  if [ -f "${WEB_DIR}/${icon_file}" ]; then
    cp "${WEB_DIR}/${icon_file}" "${VERSION_DIR}/${icon_file}"
  fi
done

# Rewrite index.html to embed BUILD_ID and reference versioned static asset paths
sed \
  -e "s|__BUILD_ID__|${BUILD_ID}|g" \
  -e "s|src=\"flutter_bootstrap.js\"|src=\"v/${BUILD_ID}/flutter_bootstrap.js\"|g" \
  -e "s|href=\"favicon.svg\"|href=\"v/${BUILD_ID}/favicon.svg\"|g" \
  -e "s|href=\"favicon.png\"|href=\"v/${BUILD_ID}/favicon.png\"|g" \
  -e "s|href=\"icons/|href=\"v/${BUILD_ID}/icons/|g" \
  -e "s|href=\"manifest.json\"|href=\"manifest.json?v=${BUILD_ID}\"|g" \
  "${WEB_DIR}/index.html" > "${WEB_DIR}/index.html.tmp"
mv "${WEB_DIR}/index.html.tmp" "${WEB_DIR}/index.html"

# Rewrite manifest.json icon paths to point to v/<BUILD_ID>/icons/ while preserving start_url="."
sed \
  -e "s|\"src\": \"icons/|\"src\": \"v/${BUILD_ID}/icons/|g" \
  -e "s|\"src\":\"icons/|\"src\":\"v/${BUILD_ID}/icons/|g" \
  "${WEB_DIR}/manifest.json" > "${WEB_DIR}/manifest.json.tmp"
mv "${WEB_DIR}/manifest.json.tmp" "${WEB_DIR}/manifest.json"

# Stamp version.json with build_id for runtime stale-HTML detection
VERSION_JSON_ONE_LINE="$(tr -d '\r\n' < "${WEB_DIR}/version.json" | sed -E 's/[[:space:]]+$//')"
VERSION_JSON_CLEAN="$(printf '%s' "${VERSION_JSON_ONE_LINE}" | sed -E 's/,[[:space:]]*"build_id"[[:space:]]*:[[:space:]]*"[^"]*"//g')"
VERSION_JSON_STAMPED="$(printf '%s' "${VERSION_JSON_CLEAN}" | sed -E "s/\\}\$/,\"build_id\":\"${BUILD_ID}\"}/")"
printf '%s\n' "${VERSION_JSON_STAMPED}" > "${WEB_DIR}/version.json"

# Install a self-healing legacy shim at /flutter_bootstrap.js (served with no-store)
# so browsers holding a pre-migration cached index.html automatically reload into the new build.
cat > "${WEB_DIR}/flutter_bootstrap.js" <<'EOF'
// Legacy unversioned bootstrap shim: forces a one-time cache-busted reload
// when an older cached index.html requests /flutter_bootstrap.js directly.
(function () {
  var key = 'runanalyzer_legacy_bootstrap_reload';
  try {
    if (window.sessionStorage && sessionStorage.getItem(key) === '1') {
      return;
    }
    if (window.sessionStorage) {
      sessionStorage.setItem(key, '1');
    }
  } catch (_) {}
  var url = new URL(window.location.href);
  url.searchParams.set('_cb', String(Date.now()));
  window.location.replace(url.toString());
})();
EOF

# Fail-fast build integrity assertions
for expected in \
  "${VERSION_DIR}/flutter_bootstrap.js" \
  "${VERSION_DIR}/main.dart.js" \
  "${VERSION_DIR}/assets/AssetManifest.bin.json"; do
  if [ ! -f "${expected}" ]; then
    echo "[cache-bust-web.sh] Integrity error: missing '${expected}'." >&2
    exit 1
  fi
done

if grep -q "__BUILD_ID__" "${WEB_DIR}/index.html"; then
  echo "[cache-bust-web.sh] Integrity error: unreplaced '__BUILD_ID__' placeholder found in index.html." >&2
  exit 1
fi

if ! grep -q "v/${BUILD_ID}/flutter_bootstrap.js" "${WEB_DIR}/index.html"; then
  echo "[cache-bust-web.sh] Integrity error: index.html does not reference versioned flutter_bootstrap.js." >&2
  exit 1
fi

if ! grep -q "\"build_id\":\"${BUILD_ID}\"" "${WEB_DIR}/version.json"; then
  echo "[cache-bust-web.sh] Integrity error: version.json missing expected build_id." >&2
  exit 1
fi

echo "[cache-bust-web.sh] Success: versioned assets written to ${VERSION_DIR}"
