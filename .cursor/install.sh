#!/usr/bin/env bash
#
# Cloud Agent bootstrap for "Project Orion" / ActionRoguelike.
#
# This project is an Unreal Engine 5.6 C++ game (see ActionRoguelike.uproject ->
# "EngineAssociation": "5.6"). Everything — building, "linting" (the UBT compile),
# automation tests, and running the editor/game — goes through the Unreal Engine
# toolchain, so a full UE 5.6 for Linux install is required to build or run.
#
# This script does two things and is safe to run repeatedly (idempotent):
#   1. Installs the host packages UE 5.6 needs to build/run on Linux.
#   2. If an Unreal Engine 5.6 install is available, compiles the editor target.
#      If it is not, it installs the prerequisites, prints guidance, and exits 0
#      so the environment is still usable for reading/editing code.
#
# Obtaining the engine is credential-gated by Epic (EULA) and cannot be automated
# without your Epic account. See .cursor/README.md for the two supported routes.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_FILE="${REPO_ROOT}/ActionRoguelike.uproject"

log() { printf '\n\033[1;36m[install]\033[0m %s\n' "$*"; }

# ---------------------------------------------------------------------------
# 1. Host prerequisites for building/running Unreal Engine 5.6 on Linux.
# ---------------------------------------------------------------------------
PKGS=(
  build-essential clang lld cmake ninja-build pkg-config
  git curl wget unzip ca-certificates
  dotnet-sdk-8.0
  libvulkan1 mesa-vulkan-drivers libgl1 libglu1-mesa
  libsdl2-2.0-0 libx11-6 libxcb1 libxkbcommon0 libxrandr2 libxi6 libxcursor1
  libnss3 libasound2t64 zlib1g
)

if command -v apt-get >/dev/null 2>&1; then
  log "Installing host prerequisites via apt-get (idempotent)"
  SUDO=""
  if [[ "$(id -u)" -ne 0 ]]; then SUDO="sudo"; fi
  $SUDO DEBIAN_FRONTEND=noninteractive apt-get update -y
  $SUDO DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${PKGS[@]}"
else
  log "apt-get not found; skipping host package install (non-Debian base image)"
fi

log "Toolchain versions:"
clang --version | head -1 || true
dotnet --version 2>/dev/null | sed 's/^/dotnet /' || true

# ---------------------------------------------------------------------------
# 2. Locate Unreal Engine 5.6 for Linux and build the project if present.
# ---------------------------------------------------------------------------
# Accepts an explicit path from any of these env vars, otherwise probes a few
# well-known locations (including the layout of Epic's official UE containers).
ENGINE_ROOT="${UE_ROOT:-${UNREAL_ENGINE_ROOT:-${UE5_ROOT:-}}}"
if [[ -z "${ENGINE_ROOT}" ]]; then
  for candidate in \
    /opt/UnrealEngine "${HOME}/UnrealEngine" \
    /home/ue4/UnrealEngine /usr/local/UnrealEngine \
    /opt/unreal-engine /home/ue5/UnrealEngine; do
    if [[ -x "${candidate}/Engine/Build/BatchFiles/Linux/Build.sh" ]]; then
      ENGINE_ROOT="${candidate}"
      break
    fi
  done
fi

BUILD_SH="${ENGINE_ROOT:+${ENGINE_ROOT}/Engine/Build/BatchFiles/Linux/Build.sh}"

if [[ -n "${ENGINE_ROOT}" && -x "${BUILD_SH}" ]]; then
  log "Found Unreal Engine 5.6 for Linux at: ${ENGINE_ROOT}"
  log "Building ActionRoguelikeEditor (Linux Development) — first build can take a while"
  "${BUILD_SH}" ActionRoguelikeEditor Linux Development \
    -project="${PROJECT_FILE}" -TargetType=Editor
  log "Build complete. Run the editor with:"
  echo "  \"${ENGINE_ROOT}/Engine/Binaries/Linux/UnrealEditor\" \"${PROJECT_FILE}\""
else
  cat <<EOF

============================================================================
Host prerequisites are installed, but Unreal Engine 5.6 for Linux was NOT
found, so the project was not compiled.

Unreal Engine is gated behind Epic's EULA and cannot be downloaded here
without your Epic account. Once the engine is available, set UE_ROOT to the
folder that contains Engine/Build/BatchFiles and re-run this script:

  export UE_ROOT=/path/to/UnrealEngine
  bash .cursor/install.sh

See .cursor/README.md for the two supported ways to provide the engine.
============================================================================
EOF
fi
