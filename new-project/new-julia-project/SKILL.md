---
name: new-julia-project
version: 2.1.0
description: Scaffold a new Julia package with PkgTemplates — with seeded git commits, .gitignore, MIT license, README, GitHub Actions CI, and a release workflow that tags versions and publishes Documenter docs to GitHub Pages. Also finishes a partially set-up Julia package, adding only what's missing. Use when the user asks to start/create/initialize/bootstrap a new Julia project or package, or to complete/fill in the setup of an existing one.
---

# New Julia package

## Inputs

- **project name** (required) — directory and package name, which must be a Julia identifier. Convert a repo-style name by splitting on every character that isn't a letter or digit, capitalizing each segment, and joining them (`advent-of-code-2024` → `AdventOfCode2024`). Report the conversion.
- **release** — `on` (default) or `off`. `on` adds `release.yml`, which tags each new version on `master` and publishes Documenter docs to GitHub Pages. `off` adds only CI: pass `--no-release` in the workflows step.

There is one kind, a package; it also serves as an "application".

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

Requires `git` (plus `curl` under bash) and `julia` with the `PkgTemplates` package installed. Start in the directory that will hold the project folder.

1. Base files. Julia repositories are conventionally named `<Name>.jl`; an existing `origin` remote wins.

   ```bash
   bash "$S" base <Name> --gitignore Julia --repo <Name>.jl
   cd <Name>
   ```

   ```powershell
   & $S base <Name> --gitignore Julia --repo <Name>.jl
   cd <Name>
   ```

2. Package. Skip generation if `Project.toml` exists, and commit only. PkgTemplates refuses an existing folder, so it generates in a temporary one. Its `docs/make.jl` fails CI's format check, so the copy is formatted first. With release `off`, remove `Documenter{NoDeploy}(), `.

   ```bash
   G="$(mktemp -d)"; R="$(bash "$S" slug)"
   julia -e 'using PkgTemplates; Template(; interactive=false, user=ARGS[1], dir=ARGS[2], plugins=[ProjectFile(; version=v"0.0.1"), Git(; branch="master"), Documenter{NoDeploy}(), !License, !Readme, !CompatHelper, !TagBot, !GitHubActions, !Dependabot])(ARGS[3])' "${R%%/*}" "$G" <Name>
   julia -e 'using Pkg; Pkg.activate(; temp=true); Pkg.add("JuliaFormatter"); using JuliaFormatter; format(ARGS[1])' "$G/<Name>"
   bash "$S" render "$G/<Name>" .
   julia --project=. -e 'using Pkg; Pkg.test()'
   bash "$S" commit "Added default Julia package" Project.toml src test docs
   ```

   The PowerShell commands pass every string as an argument, because Windows PowerShell 5.1 drops double quotes inside one.

   ```powershell
   $G = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid()); New-Item -ItemType Directory $G | Out-Null
   $R = & $S slug
   julia -e 'using PkgTemplates; Template(; interactive=false, user=ARGS[1], dir=ARGS[2], plugins=[ProjectFile(; version=VersionNumber(ARGS[4])), Git(; branch=ARGS[5]), Documenter{NoDeploy}(), !License, !Readme, !CompatHelper, !TagBot, !GitHubActions, !Dependabot])(ARGS[3])' ($R.Split('/')[0]) $G <Name> 0.0.1 master
   julia -e 'using Pkg; Pkg.activate(; temp=true); Pkg.add(ARGS[2]); using JuliaFormatter; format(ARGS[1])' "$G/<Name>" JuliaFormatter
   & $S render "$G/<Name>" .
   julia --project=. -e 'using Pkg; Pkg.test()'
   & $S commit "Added default Julia package" Project.toml src test docs
   ```

3. Workflows. Add `--drop docs` if there is no `docs/make.jl`, and report that the package has no Documenter setup.

   ```bash
   bash "$S" workflows "$T"
   ```

   ```powershell
   & $S workflows $T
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

Report any name conversion, that `docs/make.jl` needs an `origin` remote to run locally, and everything `act` and `finish` printed, including each `TODO`.

To change a scaffold later (Pages, submodules, secrets), see "Adjusting a scaffold" in `${CLAUDE_SKILL_DIR}/../new-project-tools/SKILL.md`.
