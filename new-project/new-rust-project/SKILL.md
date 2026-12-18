---
name: new-rust-project
version: 2.1.0
description: Scaffold a new Rust project with cargo — a binary (default) or library crate — with seeded git commits, .gitignore, MIT license, README, GitHub Actions CI, and a release workflow (libraries also publish cargo doc to GitHub Pages). Also finishes a partially set-up Rust project, adding only what's missing. Use when the user asks to start/create/initialize/bootstrap a new Rust or cargo project, or to complete/fill in the setup of an existing one. For a Rust desktop app with a UI use new-tauri-project.
---

# New Rust project

## Inputs

- **project name** (required) — directory and crate name.
- **kind** — `bin` (default; also for an "application") or `lib`.
- **release** — `on` (default) or `off`. `on` adds `release.yml`, which tags each new version on `master` and, for `lib`, publishes `cargo doc` to GitHub Pages. `off` adds only CI: pass `--no-release` in the workflows step.

With an existing `Cargo.toml`, read the kind from it: `lib` only if the package has a library target, no binary target, and is not a workspace root.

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

Requires `git` (plus `curl` under bash) and `cargo`. Start in the directory that will hold the project folder.

1. Base files. `Cargo.lock` is committed for everything that is built and run — binaries, applications, services, and workspace roots — so every build resolves the same dependency versions. It is ignored only for a library crate.

   ```bash
   bash "$S" base <name> --gitignore Rust --track Cargo.lock    # bin
   bash "$S" base <name> --gitignore Rust --ignore Cargo.lock   # lib
   ```

   ```powershell
   & $S base <name> --gitignore Rust --track Cargo.lock    # bin
   & $S base <name> --gitignore Rust --ignore Cargo.lock   # lib
   ```

2. Crate. If `Cargo.toml` exists, skip `cargo init` and the version edit, which keeps its version.

   ```bash
   cd <name>
   cargo init --vcs none        # lib: add --lib
   sed -i.bak 's/^version = "0.1.0"/version = "0.0.1"/' Cargo.toml && rm Cargo.toml.bak
   cargo build --all-targets && cargo test
   bash "$S" commit "Added default Cargo.toml" Cargo.toml Cargo.lock src
   ```

   ```powershell
   cd <name>
   cargo init --vcs none        # lib: add --lib
   $f = "$PWD/Cargo.toml"; [IO.File]::WriteAllText($f, ([IO.File]::ReadAllText($f) -replace '(?m)^version = "0\.1\.0"', 'version = "0.0.1"'))
   cargo build --all-targets && cargo test
   & $S commit "Added default Cargo.toml" Cargo.toml Cargo.lock src
   ```

   For `lib`, the script reports `Cargo.lock` as ignored.

3. Workflows. `CRATE_NAME` is the crate name with `-` replaced by `_`.

   ```bash
   bash "$S" workflows "$T" --drop docs                         # bin
   bash "$S" workflows "$T" --set CRATE_NAME=<crate_name>       # lib
   ```

   ```powershell
   & $S workflows $T --drop docs                         # bin
   & $S workflows $T --set CRATE_NAME=<crate_name>       # lib
   ```

4. Finish.

   ```bash
   bash "$S" act
   bash "$S" finish
   ```

   ```powershell
   & $S act
   & $S finish
   ```

   `act` runs the CI jobs locally when `act` and Docker are available and says so when they aren't. `finish` creates `develop` from `master` and prints the facts to report.

Report the kind and everything `act` and `finish` printed, including each `TODO`.

To change a scaffold later (Pages, submodules, secrets), see "Adjusting a scaffold" in `${CLAUDE_SKILL_DIR}/../new-project-tools/SKILL.md`.
