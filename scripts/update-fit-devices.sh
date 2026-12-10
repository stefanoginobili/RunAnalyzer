#!/usr/bin/env bash
# update-fit-devices.sh — Regenerates lib/domain/services/fit_device_catalog.g.dart
# from the official Garmin FIT SDK profile (profile.py or local Profile.xlsx) strictly inside Docker.
#
# Usage:
#   ./scripts/update-fit-devices.sh
#   ./scripts/update-fit-devices.sh --input /path/to/Profile.xlsx
#   ./scripts/update-fit-devices.sh --input /path/to/profile.py
#   ./scripts/update-fit-devices.sh --url https://raw.githubusercontent.com/garmin/fit-python-sdk/main/garmin_fit_sdk/profile.py
#   ./scripts/update-fit-devices.sh --help

if [ -z "${BASH_VERSION:-}" ]; then
  exec bash "$0" "$@"
fi
set -euo pipefail

SCRIPT_PATH="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "${SCRIPT_PATH}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

DEFAULT_URL="https://raw.githubusercontent.com/garmin/fit-python-sdk/main/garmin_fit_sdk/profile.py"
PYTHON_IMAGE="${FIT_UPDATER_PYTHON_IMAGE:-python:3.12-alpine}"
INPUT_FILE=""
SOURCE_URL="${DEFAULT_URL}"

show_help() {
  cat <<'EOF'
update-fit-devices.sh — 100% Dockerized Garmin FIT SDK Device Catalog Updater

Generates lib/domain/services/fit_device_catalog.g.dart containing all official
FIT SDK manufacturer IDs and Garmin product IDs, preserving curated overrides
and biomechanical capability flags inside FitDeviceRegistry.

Options:
  --input <path>   Parse a local Garmin FIT SDK Profile.xlsx or profile.py file
                   instead of downloading from GitHub.
  --url <url>      Override the remote profile.py URL (default: official
                   garmin/fit-python-sdk main branch).
  -h, --help       Show this help message.

Environment variables:
  FIT_UPDATER_PYTHON_IMAGE   Docker image to use (default: python:3.12-alpine)
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --input)
      if [ "$#" -lt 2 ]; then
        echo "Error: --input requires a file path" >&2
        exit 1
      fi
      INPUT_FILE="$2"
      shift 2
      ;;
    --url)
      if [ "$#" -lt 2 ]; then
        echo "Error: --url requires a URL" >&2
        exit 1
      fi
      SOURCE_URL="$2"
      shift 2
      ;;
    -h|--help)
      show_help
      exit 0
      ;;
    *)
      echo "Unknown argument: $1 (use --help for usage)" >&2
      exit 1
      ;;
  esac
done

DOCKER_ARGS=(--rm -i -v "${PROJECT_ROOT}:/workspace" -w /workspace)
CONTAINER_INPUT=""

if [ -n "${INPUT_FILE}" ]; then
  if [ ! -f "${INPUT_FILE}" ]; then
    echo "Error: input file not found: ${INPUT_FILE}" >&2
    exit 1
  fi
  ABS_INPUT="$(cd "$(dirname "${INPUT_FILE}")" && pwd)/$(basename "${INPUT_FILE}")"
  DOCKER_ARGS+=(-v "${ABS_INPUT}:/tmp/fit_input$(basename "${ABS_INPUT}" | sed 's/^[^.]*//'):ro")
  CONTAINER_INPUT="/tmp/fit_input$(basename "${ABS_INPUT}" | sed 's/^[^.]*//')"
fi

echo "=========================================================="
echo " Updating FIT Device Catalog (100% Dockerized)"
echo "=========================================================="

docker run "${DOCKER_ARGS[@]}" "${PYTHON_IMAGE}" python3 - "${CONTAINER_INPUT}" "${SOURCE_URL}" <<'PYEOF'
import datetime
import re
import sys
import urllib.request
import xml.etree.ElementTree as ET
import zipfile

input_path = sys.argv[1]
source_url = sys.argv[2]
output_path = "lib/domain/services/fit_device_catalog.g.dart"


def parse_profile_py(source_text: str):
    namespace = {}
    exec(compile(source_text, "profile.py", "exec"), namespace)
    profile = namespace["Profile"]
    types = profile["types"]
    mfgs = {}
    for k, v in types["manufacturer"].items():
        try:
            mfgs[int(k)] = str(v)
        except (ValueError, TypeError):
            pass
    prods = {}
    for k, v in types["garmin_product"].items():
        try:
            prods[int(k)] = str(v)
        except (ValueError, TypeError):
            pass
    return mfgs, prods


def parse_profile_xlsx(xlsx_path: str):
    """Zero-dependency Profile.xlsx parser for the Types sheet."""
    with zipfile.ZipFile(xlsx_path, "r") as zf:
        shared_strings = []
        if "xl/sharedStrings.xml" in zf.namelist():
            root = ET.fromstring(zf.read("xl/sharedStrings.xml"))
            ns = {"s": "http://schemas.openxmlformats.org/spreadsheetml/2006/main"}
            for si in root.findall("s:si", ns):
                text = "".join(t.text or "" for t in si.findall(".//s:t", ns))
                shared_strings.append(text)

        # Types sheet is always sheet1.xml in Garmin FIT SDK Profile.xlsx
        sheet_xml = zf.read("xl/worksheets/sheet1.xml")
        root = ET.fromstring(sheet_xml)
        ns = {"s": "http://schemas.openxmlformats.org/spreadsheetml/2006/main"}

        def cell_val(c):
            t = c.attrib.get("t")
            v = c.find("s:v", ns)
            if v is None or v.text is None:
                is_el = c.find("s:is", ns)
                if is_el is not None:
                    return "".join(x.text or "" for x in is_el.findall(".//s:t", ns))
                return ""
            if t == "s":
                idx = int(v.text)
                return shared_strings[idx] if 0 <= idx < len(shared_strings) else ""
            return v.text

        mfgs = {}
        prods = {}
        current_type = ""
        for row in root.findall(".//s:sheetData/s:row", ns):
            cols = {}
            for c in row.findall("s:c", ns):
                ref = c.attrib.get("r", "")
                col = "".join(ch for ch in ref if ch.isalpha())
                cols[col] = cell_val(c).strip()
            col_a = cols.get("A", "")
            col_c = cols.get("C", "")
            col_d = cols.get("D", "")
            if col_a:
                current_type = col_a
            if current_type in ("manufacturer", "garmin_product") and col_c and col_d:
                try:
                    num = int(col_d, 0)
                except ValueError:
                    continue
                if current_type == "manufacturer":
                    mfgs[num] = col_c
                else:
                    prods[num] = col_c
        return mfgs, prods


ACRONYM_MAP = {
    "hrm": "HRM",
    "gps": "GPS",
    "gnss": "GNSS",
    "lte": "LTE",
    "usb": "USB",
    "ant": "ANT",
    "antfs": "ANT-FS",
    "antplus": "ANT+",
    "ble": "BLE",
    "bt": "BT",
    "iq": "IQ",
    "connectiq": "Connect IQ",
    "sdm": "SDM",
    "sdm4": "SDM4",
    "rd": "RD",
    "amoled": "AMOLED",
    "mip": "MIP",
    "marq": "MARQ",
    "MARQ2": "MARQ (Gen 2)",
    "marq2": "MARQ (Gen 2)",
    "d2": "D2",
    "srm": "SRM",
    "ios": "iOS",
    "tv": "TV",
    "os": "OS",
    "us": "US",
    "eu": "EU",
    "apac": "APAC",
    "cn": "CN",
    "jp": "JP",
    "sea": "SEA",
    "xt": "XT",
    "xl": "XL",
    "pro": "Pro",
    "plus": "Plus",
    "solar": "Solar",
    "music": "Music",
    "tri": "Tri",
    "run": "Run",
    "dual": "Dual",
    "fit": "Fit",
    "pod": "Pod",
    "swim": "Swim",
    "swim2": "Swim 2",
    "edge": "Edge",
    "enduro": "Enduro",
    "enduro2": "Enduro 2",
    "enduro3": "Enduro 3",
    "epix": "Epix",
    "instinct": "Instinct",
    "instinct2": "Instinct 2",
    "instinct2s": "Instinct 2S",
    "instinct2x": "Instinct 2X",
    "instinct3": "Instinct 3",
    "venu": "Venu",
    "venu2": "Venu 2",
    "venu2s": "Venu 2S",
    "venu3": "Venu 3",
    "venu3s": "Venu 3S",
    "vivoactive": "vívoactive",
    "vivoactive3": "vívoactive 3",
    "vivoactive4": "vívoactive 4",
    "vivoactive4s": "vívoactive 4S",
    "vivoactive5": "vívoactive 5",
    "vivomove": "vívomove",
    "vivosmart": "vívosmart",
    "vivosport": "vívosport",
    "vivofit": "vívofit",
    "tactix": "tactix",
    "tactix7": "tactix 7",
    "tactix8": "tactix 8",
    "quatix": "quatix",
    "quatix7": "quatix 7",
    "approach": "Approach",
    "descent": "Descent",
    "etrex": "eTrex",
    "gpsmap": "GPSMAP",
    "inreach": "inReach",
    "montana": "Montana",
    "oregon": "Oregon",
    "varia": "Varia",
    "vector": "Vector",
    "rally": "Rally",
    "tacx": "Tacx",
    "coros": "COROS",
    "wahoo": "Wahoo",
    "stryd": "Stryd",
    "suunto": "Suunto",
    "polar": "Polar",
    "favero": "Favero",
    "bryton": "Bryton",
    "hammerhead": "Hammerhead",
    "zwift": "Zwift",
    "garmin": "Garmin",
    "gen2": "(Gen 2)",
    "gen3": "(Gen 3)",
}


def format_token(tok: str) -> str:
    low = tok.lower()
    if low in ACRONYM_MAP:
        return ACRONYM_MAP[low]
    # Forerunner shorthand: fr945, fr265s, fr55, fr955, etc.
    m = re.fullmatch(r"fr(\d+[a-z]*)", low)
    if m:
        return f"Forerunner {m.group(1).upper()}"
    # Fenix shorthand: fenix6x, fenix7s, fenix8, fenixe
    m = re.fullmatch(r"fenix(\d+[a-z]*|e)", low)
    if m:
        return f"fēnix {m.group(1).upper()}"
    if low == "fenix":
        return "fēnix"
    # Edge shorthand: edge1040, edge530, edge840
    m = re.fullmatch(r"edge(\d+[a-z]*)", low)
    if m:
        return f"Edge {m.group(1).upper()}"
    # HRM shorthand: hrm1, hrm2ss, hrm3ss, hrm4
    m = re.fullmatch(r"hrm(\d+[a-z]*)", low)
    if m:
        return f"HRM {m.group(1).upper()}"
    # Size tokens: 42mm, 47mm, 51mm
    if re.fullmatch(r"\d+mm", low):
        return low
    # Pure digits or mixed model code like 1050, 965, 2s
    if re.fullmatch(r"\d+[a-z]+", low):
        return low.upper()
    return tok.capitalize()


def format_manufacturer(raw: str) -> str:
    tokens = [format_token(t) for t in raw.split("_") if t]
    return " ".join(tokens)


def format_garmin_product(raw: str) -> str:
    low = raw.lower()
    if low == "running_dynamics_pod":
        return "Garmin Running Dynamics Pod"
    if low == "hrm_run":
        return "Garmin HRM-Run"
    if low == "hrm_run_single_byte_product_id":
        return "Garmin HRM-Run"
    if low == "hrm_tri":
        return "Garmin HRM-Tri"
    if low == "hrm_pro":
        return "Garmin HRM-Pro"
    if low == "hrm_pro_plus":
        return "Garmin HRM-Pro Plus"
    if low == "hrm_dual":
        return "Garmin HRM-Dual"
    if low == "hrm_fit":
        return "Garmin HRM-Fit"
    tokens = [format_token(t) for t in raw.split("_") if t]
    name = " ".join(tokens)
    if not name.lower().startswith("garmin ") and not name.lower().startswith("tacx "):
        name = f"Garmin {name}"
    return name


def dart_escape(s: str) -> str:
    return s.replace("\\", "\\\\").replace("'", "\\'").replace("$", "\\$")


if input_path:
    source_label = input_path
    if input_path.lower().endswith(".xlsx"):
        mfgs, prods = parse_profile_xlsx(input_path)
    else:
        with open(input_path, "r", encoding="utf-8") as f:
            mfgs, prods = parse_profile_py(f.read())
else:
    source_label = source_url
    req = urllib.request.Request(source_url, headers={"User-Agent": "RunAnalyzer-FitUpdater/1.0"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        src = resp.read().decode("utf-8")
    mfgs, prods = parse_profile_py(src)

now_utc = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d")

lines = [
    "// GENERATED CODE - DO NOT MODIFY BY HAND.",
    "// Regenerate via: ./scripts/update-fit-devices.sh",
    f"// Source: {source_label}",
    f"// Updated: {now_utc}",
    "",
    f"const String fitSdkCatalogUpdatedAt = '{now_utc}';",
    "",
    "/// Official FIT SDK manufacturer IDs mapped to display names.",
    "const Map<int, String> fitSdkManufacturers = {",
]

for k in sorted(mfgs.keys()):
    lines.append(f"  {k}: '{dart_escape(format_manufacturer(mfgs[k]))}',")

lines.extend([
    "};",
    "",
    "/// Official FIT SDK Garmin product IDs mapped to display names.",
    "const Map<int, String> fitSdkGarminProducts = {",
])

for k in sorted(prods.keys()):
    lines.append(f"  {k}: '{dart_escape(format_garmin_product(prods[k]))}',")

lines.extend([
    "};",
    "",
])

with open(output_path, "w", encoding="utf-8") as out:
    out.write("\n".join(lines))

print(f"Generated {output_path}: {len(mfgs)} manufacturers, {len(prods)} Garmin products.")
PYEOF

echo "=========================================================="
echo " FIT Device Catalog updated successfully!"
echo "=========================================================="
