---
name: new-haskell-project
version: 2.1.0
description: Scaffold a new Haskell project with cabal init — library + executable (default), executable, or library — with seeded git commits, .gitignore, MIT license, README, GitHub Actions CI, and a release workflow (libraries also publish Haddock docs to GitHub Pages). Also finishes a partially set-up Haskell project, adding only what's missing. Use when the user asks to start/create/initialize/bootstrap a new Haskell, cabal, or GHC project, or to complete/fill in the setup of an existing one.
---

# New Haskell project (cabal)

## Inputs

- **project name** (required) — directory and package name: letters and digits in hyphen-separated segments, each with at least one letter (`my-app`, not `my_app`).
- **kind**:

  | kind | `cabal init` flags | test suite |
  | --- | --- | --- |
  | library + executable (default; also for an "application") | `--libandexe --tests` | yes |
  | executable | `--exe` | no |
  | library | `--lib --tests` | yes |

- **release** — `on` (default) or `off`. `on` adds `release.yml`, which tags each new version on `master` and, for the library kind, publishes Haddock docs to GitHub Pages. `off` adds only CI: pass `--no-release` in the workflows step.

With an existing `.cabal` file, read the kind from its `library` and `executable` stanzas. If it has no `test-suite`, also pass `--drop coverage` in the workflows step.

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

Requires `git` (plus `curl` under bash), `ghc`, and `cabal`. Start in the directory that will hold the project folder.

1. Base files.

   ```bash
   bash "$S" base <name> --gitignore Haskell    # executable kind: add --no-coverage
   cd <name>
   ```

   ```powershell
   & $S base <name> --gitignore Haskell    # executable kind: add --no-coverage
   cd <name>
   ```

2. Package. Skip generation if a `*.cabal` file exists, and commit only. Generating in a temporary folder keeps existing files safe.

   ```bash
   G="$(mktemp -d)"
   (cd "$G" && cabal init --non-interactive <flags> --package-name=<name> --license=MIT)
   sed -i.bak -E 's/^(version: *)0\.1\.0\.0/\10.0.1/' "$G/<name>.cabal"
   sed -i.bak 's/^## 0\.1\.0\.0/## 0.0.1/' "$G/CHANGELOG.md"
   rm "$G"/*.bak
   sed -i.bak 's/^import qualified MyLib/import MyLib/; s/MyLib\.someFunc/someFunc/' "$G/app/Main.hs" && rm "$G/app/Main.hs.bak"    # library + executable only
   bash "$S" render "$G" .
   cabal build all && cabal test all --test-show-details=direct
   bash "$S" commit "Added default Cabal package" <name>.cabal CHANGELOG.md app src test
   ```

   ```powershell
   $G = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid()); New-Item -ItemType Directory $G | Out-Null
   Push-Location $G; cabal init --non-interactive <flags> --package-name=<name> --license=MIT; Pop-Location
   function Edit-File($f, $from, $to) { [IO.File]::WriteAllText($f, ([IO.File]::ReadAllText($f) -replace $from, $to)) }
   Edit-File "$G/<name>.cabal" '(?m)^(version: *)0\.1\.0\.0' '${1}0.0.1'
   Edit-File "$G/CHANGELOG.md" '(?m)^## 0\.1\.0\.0' '## 0.0.1'
   Edit-File "$G/app/Main.hs" '(?m)^import qualified MyLib' 'import MyLib'    # library + executable only
   Edit-File "$G/app/Main.hs" 'MyLib\.someFunc' 'someFunc'                    # library + executable only
   & $S render $G .
   cabal build all && cabal test all --test-show-details=direct
   & $S commit "Added default Cabal package" <name>.cabal CHANGELOG.md app src test
   ```

   - The `Main.hs` edit removes a qualified import that Ormolu would reformat, which fails CI's format check.
   - If `cabal` has no package index yet, run `cabal update` first.
   - The executable kind reports `No tests to run` and exits 0.

3. Workflows. CI uses the GHC that ran `cabal init`, because cabal bounds `base` to it. `TEST_SUITE` is the `test-suite` name in the `.cabal` file.

   ```bash
   V="$(ghc --numeric-version)"
   bash "$S" workflows "$T" --set GHC_VERSION="$V" --set TEST_SUITE=<name>-test --drop docs       # library + executable
   bash "$S" workflows "$T" --set GHC_VERSION="$V" --drop coverage --drop docs                    # executable
   bash "$S" workflows "$T" --set GHC_VERSION="$V" --set TEST_SUITE=<name>-test                   # library
   ```

   ```powershell
   $V = ghc --numeric-version
   & $S workflows $T --set "GHC_VERSION=$V" --set TEST_SUITE=<name>-test --drop docs       # library + executable
   & $S workflows $T --set "GHC_VERSION=$V" --drop coverage --drop docs                    # executable
   & $S workflows $T --set "GHC_VERSION=$V" --set TEST_SUITE=<name>-test                   # library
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
