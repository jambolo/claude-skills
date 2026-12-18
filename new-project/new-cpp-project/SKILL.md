---
name: new-cpp-project
version: 3.2.0
description: Scaffold a new C++ project using CMake — an executable (default) or a library — with seeded git commits, .gitignore, MIT license, README, CMakeLists.txt, CMakePresets.json, .clang-format, GitHub Actions CI, and a release workflow (libraries also publish Doxygen docs to GitHub Pages). Also finishes a partially set-up C++ project, adding only what's missing. Use when the user asks to start/create/initialize/bootstrap a new C++ or CMake project, set up a C++ executable or library, or complete/fill in the setup of an existing one.
---

# New C++ project (CMake)

## Inputs

- **project name** (required) — directory and CMake project name.
- **kind** — `executable` (default; also for an "application") or `library`.
- **executable name** (`executable` only) — defaults to the project name.
- **release** — `on` (default) or `off`. `on` adds `release.yml`, which tags each new version on `master` and, for `library`, publishes Doxygen docs to GitHub Pages. `off` adds only CI: pass `--no-release` in the workflows step.

With an existing `CMakeLists.txt`, read the kind from its main target: `add_library` → `library`, `add_executable` → `executable`.

## Rules

`$S` is the shared script and `$T` is this skill's templates. Set both in every shell call, for the shell you are in:

```bash
S="${CLAUDE_SKILL_DIR}/../new-project-tools/scripts/scaffold.sh"
T="${CLAUDE_SKILL_DIR}/templates"
```

```powershell
$S = "${CLAUDE_SKILL_DIR}/../new-project-tools/scripts/Scaffold.ps1"
$T = "${CLAUDE_SKILL_DIR}/templates"
```

If `$S` does not exist, stop and ask the user to install the `new-project-tools` skill.

- Each step gives its commands for bash and for PowerShell. Use the block for the shell you are in, and never start one shell from the other. Windows PowerShell 5.1 has no `&&`: there, run chained commands one at a time and stop at the first that fails.
- The script keeps every existing file and commits only what changed, so the same steps finish a partially set-up project.
- Make each commit with `$S commit`, exactly as shown. Add no `Co-Authored-By:` or other trailer, even if the session's commit guidance asks for one.
- If the script warns about files that were uncommitted before this run, leave the user's own work out of every commit.
- Act on every other `WARN` and `ERROR` line the script prints.

## Steps

Requires `git`, plus `curl` under bash. CMake is needed only to build: 3.28 or newer for an executable, 4.5 or newer for a library. Start in the directory that will hold the project folder.

1. Base files. `--track` removes a rule that older versions of this skill wrote; the presets are committed.

   ```bash
   bash "$S" base <name> --gitignore C++ --track CMakePresets.json \
     --ignore CMakeUserPresets.json \
     --ignore out/ --ignore .vs/ --ignore CMakeSettings.json --ignore '*.orig'
   ```

   ```powershell
   & $S base <name> --gitignore C++ --track CMakePresets.json `
     --ignore CMakeUserPresets.json `
     --ignore out/ --ignore .vs/ --ignore CMakeSettings.json --ignore '*.orig'
   ```

2. Build files. Run `pins` only if this run created `CMakeLists.txt`; it moves the dependency tags, and the CMake policy maximum, to current versions.

   ```bash
   cd <name>
   bash "$S" render --set PROJECT_NAME=<name> --set EXECUTABLE_NAME=<executable> "$T/common" . "$T/<kind>" .
   bash "$S" pins CMakeLists.txt
   bash "$S" commit "Added default CMakeLists.txt" CMakeLists.txt
   bash "$S" commit "Added CMakePresets.json" CMakePresets.json
   bash "$S" commit "Added .clang-format" .clang-format
   ```

   ```powershell
   cd <name>
   & $S render --set PROJECT_NAME=<name> --set EXECUTABLE_NAME=<executable> "$T/common" . "$T/<kind>" .
   & $S pins CMakeLists.txt
   & $S commit "Added default CMakeLists.txt" CMakeLists.txt
   & $S commit "Added CMakePresets.json" CMakePresets.json
   & $S commit "Added .clang-format" .clang-format
   ```

   The other files it creates are empty placeholders and library support files. Leave them uncommitted: CI is meaningful only once the user commits real sources.

   If `CMakeLists.txt` already existed, replace `"$T/<kind>" .` with `"$T/<kind>/CMakePresets.json" CMakePresets.json`, so no placeholders are added. Report which of these it lacks, without editing it: the `<name>_BUILD_TESTS` option and, for a library, `<name>_BUILD_DOCS` and `VERIFY_INTERFACE_HEADER_SETS`. The presets and workflows use them.

3. Workflows.

   ```bash
   bash "$S" workflows "$T" --drop docs    # executable
   bash "$S" workflows "$T"                # library
   ```

   ```powershell
   & $S workflows $T --drop docs    # executable
   & $S workflows $T                # library
   ```

4. Finish. Don't check the workflows with `act`; the empty placeholders don't build.

   ```bash
   bash "$S" finish
   ```

   ```powershell
   & $S finish
   ```

   `finish` creates `develop` from `master` and prints the facts to report.

Report the kind, that CI and the first release fail until the uncommitted files are filled in and committed, that `cmake --workflow --preset dev` builds and tests locally and `--preset ci` does what CI does, and everything `finish` printed, including each `TODO`.

To change a scaffold later (Pages, submodules, secrets), see "Adjusting a scaffold" in `${CLAUDE_SKILL_DIR}/../new-project-tools/SKILL.md`.
