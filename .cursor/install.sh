#!/usr/bin/env bash
#
# Cloud Agent environment bootstrap for the ActionRoguelike (Project Orion) UE 5.6 project.
#
# Responsibilities (all idempotent):
#   1. Install the host packages needed to build/run Unreal Engine projects on Linux.
#   2. Make an Unreal Engine 5.6 Linux install available at $UE_ROOT.
#   3. Compile the ActionRoguelike editor target against that engine.
#
# The engine itself is NOT redistributable and is gated behind an Epic Games
# account, so it cannot be fetched anonymously. This script supports two ways of
# providing it (checked in order):
#   * An engine already present at $UE_ROOT (e.g. baked into a snapshot/image, or
#     restored from a mounted volume).
#   * A download URL in $UE_LINUX_DOWNLOAD_URL pointing at an Unreal Engine 5.6
#     Linux archive (.zip / .tar.gz / .tar.xz), such as the signed link obtained
#     from https://www.unrealengine.com/en-US/linux after signing in.
#
# When no engine can be found the script still succeeds so that the rest of the
# environment (toolchain, source checkout) is usable; it simply skips the build
# and prints how to supply the engine.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
UPROJECT="${PROJECT_ROOT}/ActionRoguelike.uproject"

# Where the engine lives (or will be installed). Override by exporting UE_ROOT.
UE_ROOT="${UE_ROOT:-/opt/UnrealEngine}"

log() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
warn() { printf '\n\033[1;33m[warn] %s\033[0m\n' "$*"; }

# ---------------------------------------------------------------------------
# 1. Host packages
# ---------------------------------------------------------------------------
install_prerequisites() {
  log "Installing host prerequisites (dotnet, clang, Vulkan runtime, ...)"
  export DEBIAN_FRONTEND=noninteractive

  local SUDO=""
  if [ "$(id -u)" -ne 0 ]; then SUDO="sudo"; fi

  ${SUDO} apt-get update -y
  ${SUDO} apt-get install -y --no-install-recommends \
    dotnet-sdk-8.0 \
    clang \
    lld \
    build-essential \
    libicu-dev \
    libssl-dev \
    zlib1g-dev \
    python3 \
    xdg-user-dirs \
    libsdl2-2.0-0 \
    libvulkan1 \
    vulkan-tools \
    mesa-vulkan-drivers \
    git-lfs \
    curl \
    unzip

  # Pull any Git LFS content (no-op if the repo does not use LFS).
  git -C "${PROJECT_ROOT}" lfs install --local >/dev/null 2>&1 || true
  git -C "${PROJECT_ROOT}" lfs pull >/dev/null 2>&1 || true
}

# ---------------------------------------------------------------------------
# 2. Engine acquisition
# ---------------------------------------------------------------------------
engine_present() {
  [ -x "${UE_ROOT}/Engine/Build/BatchFiles/Linux/Build.sh" ] || \
  [ -x "${UE_ROOT}/Engine/Binaries/Linux/UnrealEditor" ]
}

download_engine() {
  local url="$1"
  local archive="/tmp/unreal-engine-download"
  log "Downloading Unreal Engine 5.6 (Linux) archive"

  case "${url}" in
    *.zip)          archive="${archive}.zip" ;;
    *.tar.gz|*.tgz) archive="${archive}.tar.gz" ;;
    *.tar.xz)       archive="${archive}.tar.xz" ;;
    *)              archive="${archive}.zip" ;;
  esac

  curl -fL --retry 4 --retry-delay 5 -o "${archive}" "${url}"

  local staging="/tmp/unreal-engine-extract"
  rm -rf "${staging}"
  mkdir -p "${staging}"

  log "Extracting engine archive"
  case "${archive}" in
    *.zip)     unzip -q "${archive}" -d "${staging}" ;;
    *.tar.gz)  tar -xzf "${archive}" -C "${staging}" ;;
    *.tar.xz)  tar -xJf "${archive}" -C "${staging}" ;;
  esac

  # The archive may contain a single top-level directory; normalise to $UE_ROOT.
  local engine_dir
  engine_dir="$(find "${staging}" -maxdepth 3 -type d -name Engine -print -quit || true)"
  if [ -z "${engine_dir}" ]; then
    warn "Could not locate an 'Engine' directory inside the downloaded archive."
    return 1
  fi
  local root_dir
  root_dir="$(dirname "${engine_dir}")"

  local SUDO=""
  if [ ! -w "$(dirname "${UE_ROOT}")" ]; then SUDO="sudo"; fi
  ${SUDO} mkdir -p "$(dirname "${UE_ROOT}")"
  ${SUDO} rm -rf "${UE_ROOT}"
  ${SUDO} mv "${root_dir}" "${UE_ROOT}"
  rm -f "${archive}"
}

ensure_engine() {
  if engine_present; then
    log "Found Unreal Engine at ${UE_ROOT}"
    return 0
  fi

  if [ -n "${UE_LINUX_DOWNLOAD_URL:-}" ]; then
    download_engine "${UE_LINUX_DOWNLOAD_URL}" || return 1
    engine_present
    return $?
  fi

  return 1
}

# ---------------------------------------------------------------------------
# 3. Build the game's editor target
# ---------------------------------------------------------------------------
build_project() {
  log "Registering engine install and generating project files"
  # Register this engine so the .uproject resolves by association.
  "${UE_ROOT}/Engine/Build/BatchFiles/Linux/Build.sh" -help >/dev/null 2>&1 || true

  log "Building ActionRoguelikeEditor (Linux, Development)"
  "${UE_ROOT}/Engine/Build/BatchFiles/Linux/Build.sh" \
    ActionRoguelikeEditor Linux Development \
    -project="${UPROJECT}" \
    -TargetType=Editor

  log "Build complete."
}

main() {
  install_prerequisites

  if ensure_engine; then
    build_project
  else
    warn "Unreal Engine 5.6 for Linux was not found at ${UE_ROOT} and no \
UE_LINUX_DOWNLOAD_URL was provided."
    warn "Toolchain and source are ready, but the engine-dependent build was skipped."
    warn "Provide the engine by either:"
    warn "  * baking/mounting an installed UE 5.6 Linux build at ${UE_ROOT}, or"
    warn "  * setting the UE_LINUX_DOWNLOAD_URL secret to an Unreal Engine 5.6"
    warn "    Linux archive URL (from https://www.unrealengine.com/en-US/linux)."
  fi
}

main "$@"
