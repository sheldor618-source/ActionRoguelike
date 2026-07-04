# AGENTS.md

## Cursor Cloud specific instructions

### What this project is
`ActionRoguelike` ("Project Orion") is a **C++ game built on Unreal Engine 5.6** (see
`ActionRoguelike.uproject` → `"EngineAssociation": "5.6"`). It is a single product: an
Unreal game/editor. There is no web/backend service, no package manager manifest
(no `package.json`/`requirements.txt`/etc.), and no standalone test runner. All
building, linting, testing, and running goes through the Unreal Engine toolchain
(UnrealBuildTool / UnrealEditor / Automation), which requires a full Unreal Engine
5.6 installation.

### Hard requirement: Unreal Engine 5.6 must be installed (not present by default)
The Cloud VM does **not** ship with Unreal Engine, and it cannot be installed
automatically here:
- `EpicGames/UnrealEngine` on GitHub is a private repo (returns 404 for the VM's
  `gh` account). Access requires linking a GitHub account to the Epic Games org and
  accepting the EULA.
- `unrealengine.com` binary downloads return 403 (they are gated behind an Epic
  Games account + EULA and are delivered via the Epic launcher / authenticated CDN).
- The engine is very large (tens of GB) and, for source builds, additionally
  requires a lengthy compile.

Because of this, the update script installs nothing engine-related. Obtaining the
engine is a manual, credential-gated step that must be done before any build/run.

### Platform caveat
`ActionRoguelike.uproject` sets `"TargetPlatforms": ["Windows"]`, and the only
prebuilt binary tracked in the repo is `Binaries/Win64/UnrealEditor-ActionRoguelike.dll`
(a Windows DLL that cannot run on Linux). To build/run on this Linux VM you must use
**Unreal Engine 5.6 for Linux** and regenerate the Linux module binaries from source;
the checked-in Windows DLL is not usable here.

### How to build / lint / test / run once Unreal Engine 5.6 is available
Assume the engine is installed at `$UE_ROOT` (the folder that contains
`Engine/Build/BatchFiles`). From the repo root (`/workspace`):

- Generate project files (optional, for IDEs):
  `"$UE_ROOT/Engine/Build/BatchFiles/Linux/GenerateProjectFiles.sh" -project="$PWD/ActionRoguelike.uproject" -game -engine`
- Build the editor target (development):
  `"$UE_ROOT/Engine/Build/BatchFiles/Linux/Build.sh" ActionRoguelikeEditor Linux Development -project="$PWD/ActionRoguelike.uproject"`
- Run the editor (headful; needs a display):
  `"$UE_ROOT/Engine/Binaries/Linux/UnrealEditor" "$PWD/ActionRoguelike.uproject"`
- Run automation tests headless (example):
  `"$UE_ROOT/Engine/Binaries/Linux/UnrealEditor-Cmd" "$PWD/ActionRoguelike.uproject" -ExecCmds="Automation RunTests Project; Quit" -unattended -nop4 -nullrhi -log`

There is no separate "lint" tool in this repo; C++ correctness is enforced by the
UnrealBuildTool compile step above (bundled clang toolchain).

### Notes / gotchas
- The repo uses the module source directly (`Source/ActionRoguelike`,
  `Source/RogueEditor`); the first build for a new engine install can take a long time.
- Some experimental features are toggled via `#define` in the C++ (see `README.md`)
  and may be disabled by default.
- Running the editor GUI requires a display server; a bare headless VM can only run
  the `-nullrhi`/commandlet/automation paths, not the interactive editor.
