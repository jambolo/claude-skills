---
name: new-typescript-project
version: 2.1.0
description: Scaffold a new strict TypeScript project with pnpm — a library (default), a Node command-line app, or a Vite web app — with ESLint, Prettier, Vitest, seeded git commits, .gitignore, MIT license, README, GitHub Actions CI, and a release workflow (libraries publish TypeDoc docs, web apps the built app, to GitHub Pages). Also finishes a partially set-up TypeScript project, adding only what's missing. Use when the user asks to start/create/initialize/bootstrap a new TypeScript, TS, or pnpm project, or to complete/fill in the setup of an existing one. For a desktop app use new-tauri-project.
---

# New TypeScript project (pnpm)

## Inputs

- **project name** (required) — directory and package name.
- **kind**:
  - `library` (default) — `tsc` emits `dist/` with typings.
  - `cli` — a Node command-line app; also for an "application" with no mention of a browser or the web.
  - `app` — a browser app bundled by Vite.
- **release** — `on` (default) or `off`. `on` adds `release.yml`, which tags each new version on `master` and publishes to GitHub Pages: TypeDoc docs for `library`, the built app for `app`, nothing for `cli`. `off` adds only CI: pass `--no-release` in the workflows step.

With an existing `package.json`, read the kind from it: `vite` in the dev dependencies → `app`, else `"private": true` → `cli`, else `library`.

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

Requires `git` (plus `curl` under bash), `node`, and `pnpm`. Start in the directory that will hold the project folder.

1. Base files.

   ```bash
   bash "$S" base <name> --gitignore Node --ignore dist/ --ignore docs/
   cd <name>
   ```

   ```powershell
   & $S base <name> --gitignore Node --ignore dist/ --ignore docs/
   cd <name>
   ```

2. Manifest and sources. If `package.json` already existed, add only the fields and scripts it lacks from `$T/<kind>/package.json`, and keep its version. If `src/` already existed, delete the sample files this adds to it.

   ```bash
   bash "$S" render --set PROJECT_NAME=<name> --set PNPM_VERSION="$(pnpm --version)" "$T/common" . "$T/<kind>" .
   bash "$S" commit "Added default package manifest" package.json
   ```

   ```powershell
   & $S render --set PROJECT_NAME=<name> --set "PNPM_VERSION=$(pnpm --version)" "$T/common" . "$T/<kind>" .
   & $S commit "Added default package manifest" package.json
   ```

3. Toolchain. Add only the missing packages. typescript-eslint doesn't load on a TypeScript major it doesn't support yet; the second command then installs the newest one it does support. Report that downgrade.

   ```bash
   pnpm add -D typescript eslint @eslint/js typescript-eslint prettier vitest @vitest/coverage-v8 <extra>
   node -e "require('typescript-eslint')" ||
     pnpm add -D "typescript@$(node -p "require('typescript-eslint/package.json').peerDependencies.typescript")"
   bash "$S" commit "Added TypeScript toolchain" package.json pnpm-lock.yaml pnpm-workspace.yaml
   ```

   ```powershell
   pnpm add -D typescript eslint @eslint/js typescript-eslint prettier vitest @vitest/coverage-v8 <extra>
   node -e "require('typescript-eslint')"
   if ($LASTEXITCODE -ne 0) { pnpm add -D "typescript@$(node -p "require('typescript-eslint/package.json').peerDependencies.typescript")" }
   & $S commit "Added TypeScript toolchain" package.json pnpm-lock.yaml pnpm-workspace.yaml
   ```

   `<extra>` is `@types/node typedoc` for `library`, `@types/node` for `cli`, and `vite` for `app`.

4. Configuration. For `library` and `cli`, if there is no `tsconfig.json`, generate one from the installed compiler's defaults. `include` and `exclude` have no flags, and without the `exclude` the tests are compiled into `dist/` and run twice.

   ```bash
   pnpm exec tsc --init --rootDir src --outDir dist --types node --noUnusedLocals --noUnusedParameters
   node -e "const f='tsconfig.json'; fs.writeFileSync(f, fs.readFileSync(f, 'utf8').replace('{', '{ \"include\": [\"src\"], \"exclude\": [\"**/*.test.ts\"],'))"
   ```

   ```powershell
   pnpm exec tsc --init --rootDir src --outDir dist --types node --noUnusedLocals --noUnusedParameters
   $f = "$PWD/tsconfig.json"; $c = [IO.File]::ReadAllText($f); [IO.File]::WriteAllText($f, $c.Insert($c.IndexOf('{') + 1, ' "include": ["src"], "exclude": ["**/*.test.ts"],'))
   ```

   Then, for every kind:

   ```bash
   pnpm format && pnpm build && pnpm test && pnpm lint && pnpm format:check
   bash "$S" commit "Added tsconfig, lint/format config, and sample source" \
     tsconfig.json eslint.config.mjs .prettierrc.json .prettierignore src index.html vite.config.ts package.json
   ```

   ```powershell
   pnpm format && pnpm build && pnpm test && pnpm lint && pnpm format:check
   & $S commit "Added tsconfig, lint/format config, and sample source" `
     tsconfig.json eslint.config.mjs .prettierrc.json .prettierignore src index.html vite.config.ts package.json
   ```

   In an existing project, skip `pnpm format`; it would rewrite the user's files.

5. Workflows.

   ```bash
   bash "$S" workflows "$T" --drop deploy                # library
   bash "$S" workflows "$T" --drop docs --drop deploy    # cli
   bash "$S" workflows "$T" --drop docs                  # app
   ```

   ```powershell
   & $S workflows $T --drop deploy                # library
   & $S workflows $T --drop docs --drop deploy    # cli
   & $S workflows $T --drop docs                  # app
   ```

6. Finish.

   ```bash
   bash "$S" act
   bash "$S" finish
   ```

   ```powershell
   & $S act
   & $S finish
   ```

   `act` runs the CI jobs locally when `act` and Docker are available and says so when they aren't. `finish` creates `develop` from `master` and prints the facts to report.

Report the kind, any TypeScript downgrade, and everything `act` and `finish` printed, including each `TODO`.

To change a scaffold later (Pages, submodules, secrets), see "Adjusting a scaffold" in `${CLAUDE_SKILL_DIR}/../new-project-tools/SKILL.md`.
