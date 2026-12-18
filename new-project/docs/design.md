# Design — `new-project` family

Six scaffolders with their own language — `new-cpp-project`, `new-haskell-project`, `new-julia-project`, `new-rust-project`, `new-typescript-project`, `new-tauri-project` — plus `new-generic-project` for any other, and `new-project-tools`, the script they share. `advent-of-code` also uses them to bootstrap its projects.

Decisions and their reasons are in [adr/](adr/README.md). Script commands, and how to adjust a finished scaffold, are in [new-project-tools/SKILL.md](../new-project-tools/SKILL.md).

## How a scaffolder is built

A `SKILL.md` lists inputs and a short sequence of commands. The work is in three places:

| Part | Holds |
| --- | --- |
| `new-project-tools/scripts/scaffold.sh` and `Scaffold.ps1` | Everything common: repo, `.gitignore`, license, README, commits, rendering, version pins, workflows, branches, final report ([0016](adr/0016-shared-mechanics-are-one-script.md)), as a bash port and a PowerShell port that behave the same ([0018](adr/0018-the-shared-script-ships-as-bash-and-powershell-ports.md)) |
| The skill's `templates/` | `ci.yml`, `release.yml`, and one folder per kind or layer, copied as a tree |
| The language's own generator | The manifest and starter sources, where a good generator exists ([0004](adr/0004-generator-preference-order.md)) |

The scaffolders find the script by relative path, so `new-project-tools` must be installed next to them. They stop if it is missing. Each step in a `SKILL.md` is written for both shells, and a run stays in the shell it started in.

## What every scaffold has

- A folder named after the project, used as it is if it exists.
- One commit per step, with exactly the messages the skill gives and no attribution trailer ([0008](adr/0008-scaffold-commit-messages-are-exact-no-attribution-trailers.md)): "New repo", "Added .gitignore", "Added MIT License", "Added default README.md", then the language's own, then "Added GitHub Actions CI/CD workflows" ("CI workflow" without a release workflow).
- Branches `master` and `develop`, and version `0.0.1` ([0012](adr/0012-scaffolds-start-at-0-0-1-on-master-and-develop.md)).
- A `.gitignore` that covers the language, `.claude/`, and `.vscode/`; an MIT license in the name of `git config user.name`; and a README with the title and the CI and Codecov badges.
- CI and, with release `on`, a release workflow. `new-generic-project` has neither, and no badges.

**Existing projects.** The same steps finish a partially set-up project ([0005](adr/0005-idempotent-partial-setup-mode.md)): existing files, versions, and branches are kept, and a step commits only what it changed.

**Shared inputs.** Every language skill takes **release** `on` (default) or `off`, and maps a request for an "application" to one of its kinds ([0014](adr/0014-shared-release-input-and-application-requests.md)).

**Pins.** Versions in templates are only a starting point; each scaffold moves them to the current release ([0002](adr/0002-template-pins-are-a-baseline-refreshed-at-scaffold-time.md)).

## Workflows

Both follow one topology in every language ([0001](adr/0001-shared-ci-cd-workflow-topology.md)). `master` is released, `develop` is integration, and `release/**` are release branches.

| Workflow | Job | Runs on | Does |
| --- | --- | --- | --- |
| `ci.yml` | `build-and-test` | pushes to those branches and every pull request | Builds and tests on each OS in the matrix |
| | `lint-and-format` | pull requests | Checks formatting and lints |
| | `coverage` | `develop`, after `build-and-test` | Uploads coverage to Codecov |
| `release.yml` | `build` | every push to `master` | Builds and tests, so a broken `master` is never tagged |
| | `release` | after `build` | Tags `v<version>` if that tag doesn't exist and merges `master` into `develop` |
| | `docs` or `deploy` | after `build` | Publishes to GitHub Pages |

A newer push to a pull request cancels the run in progress. Each `release.yml` template has the jobs for every kind; the skill drops the ones that don't apply ([0007](adr/0007-publishing-jobs-follow-scaffold-kind.md)):

| Skill and kind | OS matrix | Coverage tool | Version read from | Pages job |
| --- | --- | --- | --- | --- |
| C++ `executable` | Ubuntu, Windows | gcovr | `CMakeLists.txt` | — |
| C++ `library` | Ubuntu, Windows | gcovr | `CMakeLists.txt` | `docs` (Doxygen) |
| Haskell library + executable | Ubuntu | HPC | `.cabal` | — |
| Haskell executable | Ubuntu | — (no test suite) | `.cabal` | — |
| Haskell library | Ubuntu | HPC | `.cabal` | `docs` (Haddock) |
| Julia | Ubuntu | `julia-processcoverage` | `Project.toml` | `docs` (Documenter) |
| Rust `bin` | Ubuntu, Windows | `cargo llvm-cov` | `Cargo.toml` | — |
| Rust `lib` | Ubuntu, Windows | `cargo llvm-cov` | `Cargo.toml` | `docs` (`cargo doc`) |
| TypeScript `library` | Ubuntu, Windows | Vitest | `package.json` | `docs` (TypeDoc) |
| TypeScript `cli` | Ubuntu, Windows | Vitest | `package.json` | — |
| TypeScript `app` | Ubuntu, Windows | Vitest | `package.json` | `deploy` (Vite build) |
| Tauri | Ubuntu, Windows, macOS | `cargo llvm-cov` + Vitest | `package.json` | — |

Linux-runnable jobs are checked locally with act when it is available, except for C++ ([0006](adr/0006-act-validation-is-optional-and-reported.md)).

## Language specifics

### C++

- **Templates are the source**, because CMake has no project generator: `common/` plus `executable/` or `library/`. The executable's `CMakePresets.json` is the library's without the `docs` and `ci-verify-headers` presets; change both together.
- **Placeholders stay uncommitted.** `main.cpp`, the library's source and header, its package config template, and its `test/` folder are created for the user to fill in. CI is meaningful only once they are committed.
- **Presets are the only home of build settings** ([0009](adr/0009-cpp-builds-are-driven-by-a-committed-cmakepresets-json.md)): `dev`, `ci`, `coverage`, and for libraries `docs`. The workflows contain no CMake flags.
- **CMake versions** ([0010](adr/0010-cpp-templates-target-current-cmake.md)): an executable needs 3.28, a library 4.5. Only the policy maximum is updated.
- **A library is a complete package**: a header file set in which every public header must compile on its own, GoogleTest tests (one executable per `test/*.cpp`), and an install with a CMake package config, a CPS description, and an SPDX SBOM.
- **Format** is the scaffolded `.clang-format` ([0011](adr/0011-cpp-scaffolds-ship-a-clang-format.md)); `clang-tidy` runs its default checks, and any finding fails the job.

### Haskell

- `cabal init` generates the package in a temporary folder, and the missing files are copied in.
- CI pins GHC to the compiler that ran `cabal init`, because cabal bounds `base` to it. It caches the cabal store right after the dependencies build, so a broken project build doesn't lose the cache.
- `lint-and-format` runs Ormolu and HLint. The generated qualified import is rewritten, because Ormolu formats it differently under `GHC2021`. The Haddock job finds its output by search, because the path contains the platform and GHC version.

### Julia

- PkgTemplates generates the package in a temporary folder, because it refuses an existing one. Its own README, license, CI, and bot plugins are disabled.
- A repo-style name is converted to a Julia identifier. The badges assume the conventional repository name `<Name>.jl`.
- With release `on`, the `Documenter` plugin adds `docs/`. The release workflow deploys it, not Documenter itself.
- `lint-and-format` runs JuliaFormatter and JET. The generated package is formatted before it is copied in, because PkgTemplates' `docs/make.jl` doesn't match JuliaFormatter's default style.

### Rust

- `cargo init` generates the crate.
- `Cargo.lock` is committed for binaries, applications, services, and workspace roots, and ignored for library crates ([0017](adr/0017-lockfiles-are-committed-except-for-library-crates.md)).

### TypeScript

- pnpm only ([0003](adr/0003-pnpm-only-for-node-scaffolds.md)). `common/` plus `library/`, `cli/`, or `app/` supply `package.json`, the ESLint and Prettier configuration, and a tested sample.
- `library` and `cli` get `tsconfig.json` from `tsc --init`. `app` gets it from a template, because Vite needs settings `tsc --init` doesn't produce.
- typescript-eslint lags new TypeScript majors. When it can't load, TypeScript is reinstalled within its declared peer range.

### Tauri

- Three layers: `src-core` (all logic, no Tauri), `src-tauri` (a thin shell), and `src` (the frontend, where only `api.ts` touches Tauri). A sample "greet" flow with tests runs through all three.
- The frontend builds before the Rust workspace everywhere, because the shell embeds `dist/` at compile time.
- The matrix has one OS per platform the app ships on, because Tauri doesn't cross-compile.
- `package.json` holds the released version; `tauri.conf.json` and both crates are bumped with it by hand.

### Any other language

`new-generic-project` runs the language's own generator if there is one. It has no workflows, because there is no template to base them on.
