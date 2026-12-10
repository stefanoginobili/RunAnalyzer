# Developer Automation Scripts (`scripts/`)

This directory contains executable `sh`/`bash` scripts created and maintained by the **Developer** (`developer`) to encapsulate all recurring Dockerized operations (e.g., `test.sh`, `analyze.sh`, `build-and-serve.sh`, `generate-reports.sh`, `docker-shell.sh`, `cache-bust-web.sh` for post-build static asset cache-busting inside the `web-builder` Docker stage, and `update-fit-devices.sh` to refresh `lib/domain/services/fit_device_catalog.g.dart` from the official Garmin FIT SDK profile).

## Guidelines for Scripts
1. **100% Docker-Backed**: Every script executes toolchains inside Docker containers without installing anything on the host.
2. **Self-Documenting**: Include a brief header comment or `--help` usage message so anyone returning to the project months later immediately knows how to use them.
3. **Parameterized Where Useful**: Support optional CLI arguments (e.g., target test file, fixture path, port number) with sensible defaults.
