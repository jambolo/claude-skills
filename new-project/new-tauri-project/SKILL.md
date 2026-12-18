---
name: new-tauri-project
version: 2.1.0
description: Scaffold a new Tauri desktop application — a UI-agnostic Rust core crate, a thin Tauri shell crate, and a TypeScript + Vite frontend managed by pnpm — with tests on every layer, ESLint, Prettier, seeded git commits, .gitignore, MIT license, README, GitHub Actions CI, and a release workflow. Also finishes a partially set-up Tauri project, adding only what's missing. Use when the user asks to start/create/initialize/bootstrap a new Tauri app, desktop app, or Rust + TypeScript GUI project, or to complete/fill in the setup of an existing one. For a pure Rust project (no UI) use new-rust-project; for a pure TypeScript/Node project use new-typescript-project.
---

# New Tauri project (Rust core + TypeScript frontend)

The scaffold has three layers, with a sample "greet" flow through all of them:

- `src-core/` (crate `<name>-core`) — all application logic and its tests; no Tauri dependency.
- `src-tauri/` (crate `<name>`) — a thin shell: the window, the commands, and the JSON protocol. Heavy work goes through `tauri::async_runtime::spawn_blocking`.
- `src/` — the frontend. Only `api.ts` imports `@tauri-apps/api`; tests mock that boundary.

## Inputs

- **project name** (required) — kebab-case; names the directory, package, and shell crate.
- **bundle identifier** (optional) — reverse-DNS; defaults to `com.example.<name without hyphens>`.
- **release** — `on` (default) or `off`. `on` adds `release.yml`, which tags each new version on `master`. `off` adds only CI: pass `--no-release` in the workflows step.

There is one kind, an application; nothing is published to GitHub Pages.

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

Requires `git` (plus `curl` under bash), `node`, `pnpm`, and `cargo`. The Rust build also needs MSVC on Windows and Tauri's system libraries on Linux; if those are missing, report the [Tauri prerequisites](https://tauri.app/start/prerequisites/) instead of debugging. Start in the directory that will hold the project folder.

1. Base files. Both lockfiles are committed, because this is an application.

   ```bash
   bash "$S" base <name> --gitignore Node --track Cargo.lock \
     --ignore dist/ --ignore /target --ignore /src-tauri/gen/ --ignore '**/*.rs.bk' --ignore '*.pdb'
   cd <name>
   ```

   ```powershell
   & $S base <name> --gitignore Node --track Cargo.lock `
     --ignore dist/ --ignore /target --ignore /src-tauri/gen/ --ignore '**/*.rs.bk' --ignore '*.pdb'
   cd <name>
   ```

2. Frontend files. If `package.json` already existed, add only the fields and scripts it lacks from `$T/frontend/package.json`, and keep its version. If `src/` already existed, delete the sample files this adds to it.

   ```bash
   bash "$S" render --set PROJECT_NAME=<name> --set PNPM_VERSION="$(pnpm --version)" "$T/frontend" .
   bash "$S" commit "Added default package manifest" package.json
   ```

   ```powershell
   & $S render --set PROJECT_NAME=<name> --set "PNPM_VERSION=$(pnpm --version)" "$T/frontend" .
   & $S commit "Added default package manifest" package.json
   ```

3. Toolchain. Add only the missing packages. typescript-eslint doesn't load on a TypeScript major it doesn't support yet; the third command then installs the newest one it does support. Report that downgrade.

   ```bash
   pnpm add @tauri-apps/api
   pnpm add -D @tauri-apps/cli typescript vite vitest jsdom @vitest/coverage-v8 eslint @eslint/js typescript-eslint prettier
   node -e "require('typescript-eslint')" ||
     pnpm add -D "typescript@$(node -p "require('typescript-eslint/package.json').peerDependencies.typescript")"
   bash "$S" commit "Added TypeScript and Tauri toolchain" package.json pnpm-lock.yaml pnpm-workspace.yaml
   ```

   ```powershell
   pnpm add @tauri-apps/api
   pnpm add -D @tauri-apps/cli typescript vite vitest jsdom @vitest/coverage-v8 eslint @eslint/js typescript-eslint prettier
   node -e "require('typescript-eslint')"
   if ($LASTEXITCODE -ne 0) { pnpm add -D "typescript@$(node -p "require('typescript-eslint/package.json').peerDependencies.typescript")" }
   & $S commit "Added TypeScript and Tauri toolchain" package.json pnpm-lock.yaml pnpm-workspace.yaml
   ```

4. Check and commit the frontend. In an existing project, skip `pnpm format`; it would rewrite the user's files.

   ```bash
   pnpm format && pnpm build && pnpm test && pnpm lint && pnpm format:check
   bash "$S" commit "Added tsconfig, lint/format config, and sample frontend" \
     tsconfig.json eslint.config.mjs .prettierrc.json .prettierignore vite.config.ts index.html src package.json
   ```

   ```powershell
   pnpm format && pnpm build && pnpm test && pnpm lint && pnpm format:check
   & $S commit "Added tsconfig, lint/format config, and sample frontend" `
     tsconfig.json eslint.config.mjs .prettierrc.json .prettierignore vite.config.ts index.html src package.json
   ```

5. Rust workspace. The frontend must be built first, because `tauri::generate_context!` embeds `dist/`. The first build takes several minutes.

   ```bash
   bash "$S" render --set PROJECT_NAME=<name> --set PROJECT_SNAKE=<name with - as _> --set IDENTIFIER=<identifier> "$T/rust" .
   (cd src-tauri && cargo add tauri serde_json && cargo add serde --features derive && cargo add --build tauri-build)
   pnpm tauri icon app-icon.png
   pnpm format
   cargo build --workspace --all-targets && cargo test --workspace
   bash "$S" commit "Added Rust workspace: compute core and Tauri shell" Cargo.toml Cargo.lock app-icon.png src-core src-tauri
   ```

   ```powershell
   & $S render --set PROJECT_NAME=<name> --set PROJECT_SNAKE=<name with - as _> --set IDENTIFIER=<identifier> "$T/rust" .
   Push-Location src-tauri; cargo add tauri serde_json; cargo add serde --features derive; cargo add --build tauri-build; Pop-Location
   pnpm tauri icon app-icon.png
   pnpm format
   cargo build --workspace --all-targets && cargo test --workspace
   & $S commit "Added Rust workspace: compute core and Tauri shell" Cargo.toml Cargo.lock app-icon.png src-core src-tauri
   ```

   - `cargo add` moves the requirements to the latest releases. If that is a new Tauri major, update `$schema` in `tauri.conf.json` and fix what the compiler reports.
   - In an existing project, render only the missing parts (for example `"$T/rust/src-core" src-core`), make sure an existing workspace `Cargo.toml` lists both members, and skip `cargo add` for an existing crate, `tauri icon` if `src-tauri/icons/` has icons, and `pnpm format`.

6. Workflows.

   ```bash
   bash "$S" workflows "$T"
   ```

   ```powershell
   & $S workflows $T
   ```

7. Finish.

   ```bash
   bash "$S" act
   bash "$S" finish
   ```

   ```powershell
   & $S act
   & $S finish
   ```

   `act` runs the CI jobs locally when `act` and Docker are available and says so when they aren't. `finish` creates `develop` from `master` and prints the facts to report. The first `act` run compiles all of Tauri in a container; if it times out, report it as skipped.

Report any TypeScript downgrade, everything `act` and `finish` printed, including each `TODO`, and these:

- `package.json` is the version the release workflow reads. Bump `src-tauri/tauri.conf.json` and both crate `Cargo.toml`s with it.
- Before shipping, replace a `com.example` identifier, and replace `app-icon.png` (square, 1024×1024) and rerun `pnpm tauri icon app-icon.png`.

To change a scaffold later (Pages, submodules, secrets), see "Adjusting a scaffold" in `${CLAUDE_SKILL_DIR}/../new-project-tools/SKILL.md`.
