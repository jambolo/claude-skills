---
name: new-project-tools
version: 1.1.0
description: Shared script (a bash port and a PowerShell port), license text, and self-tests behind the new-*-project scaffolding skills, which call it by path, so install it next to them. Not a scaffolder itself; to create a project use the new-<language>-project skill.
disable-model-invocation: true
---

# New-project tools

The script does everything the `new-*-project` skills have in common. It ships as two ports, `scripts/scaffold.sh` for bash and `scripts/Scaffold.ps1` for PowerShell (Windows PowerShell 5.1 and PowerShell 7), with the same commands, options, and output. The skills call it at `${CLAUDE_SKILL_DIR}/../new-project-tools/scripts/`, so this folder must sit next to theirs.

## Commands

Run as `bash scaffold.sh <command>` in bash or `& Scaffold.ps1 <command>` in PowerShell, whichever shell you are in; neither port starts the other shell. The bash port needs `git` and `curl`, the PowerShell port only `git`. `base` and `render` create; everything after `base` runs from the project root.

| Command | Does |
| --- | --- |
| `base <dir> --gitignore <Template> [--ignore <rule>]... [--track <rule>]... [--repo <name>] [--no-coverage] [--no-ci]` | Creates the folder and a repo on `master`, then commits "New repo", `.gitignore`, `LICENSE`, and `README.md`. The ignore rules are the [github/gitignore](https://github.com/github/gitignore) template, plus `.claude/`, `.vscode/`, and each `--ignore`, minus each `--track`. `--repo` is the GitHub repository name for the badges when it differs from the folder's. `--no-coverage` omits the Codecov badge, `--no-ci` both badges. |
| `render [--set KEY=VALUE]... <src> <dst> [<src> <dst>]...` | Copies files or trees, replacing `@KEY@` in names and contents. |
| `commit <message> <path>...` | Commits only those paths, with exactly that message, if they changed. |
| `pins <file>...` | Moves versioned actions in a workflow to their latest stable major, or `GIT_TAG`s in a `CMakeLists.txt` to the latest stable tag and its policy maximum to the local CMake. |
| `workflows <templates-dir> [--no-release] [--drop <job>]... [--set KEY=VALUE]...` | Copies `ci.yml` and `release.yml`, deletes the dropped jobs, updates the pins, and commits. |
| `act` | Runs `build-and-test` and `lint-and-format` with [act](https://github.com/nektos/act) if it and Docker are available. |
| `slug` | Prints `<owner>/<repo>`: the `origin` remote, else the `gh` login or `github.user`, else `OWNER`. |
| `finish` | Branches `develop` from `master`, then prints the path, the commits, uncommitted files, and what the user still has to do. |

An existing file is never overwritten; `.gitignore` only gains missing rules and loses `--track` ones.

Each output line starts with a keyword: `COMMIT`, `CREATED`, `PIN`, `BRANCH`, `ACT`, `PATH`, `LOG`; `KEPT`, `UNCHANGED`, `SKIPPED` (nothing to do); `UNCOMMITTED`; `WARN` (continue, but act on it); `ERROR` and `USAGE` (stopped); `TODO` (for the user). Exit status is 0, 1 for a failure, or 2 for wrong usage.

`scripts/selftest.sh` tests the bash port and the shared release step offline; `scripts/Selftest.ps1` tests the PowerShell port. Each must report 0 failed.

## Adjusting a scaffold

- **Releasing** — every push to `master` whose manifest version has no tag is tagged `v<version>`, and `master` is merged into `develop`. Both pushes succeed or neither does, so a failed run can be rerun once its cause is fixed. The job needs `develop` on the remote and permission to push to it.
- **GitHub Pages** — the `docs` or `deploy` job fails until Pages is enabled (Settings > Pages > Source: GitHub Actions). Delete the job from a repo without Pages. To add one, copy it from the skill's `templates/release.yml`. A C++ executable also needs the documentation section of `templates/library/CMakeLists.txt` and the `docs` presets; a Tauri app can use the Rust or TypeScript job.
- **Coverage** — uploads need the `CODECOV_TOKEN` repository secret. Without it the upload fails but CI doesn't.
- **Submodules** — add `with: submodules: true` (`recursive` if nested) to each `actions/checkout` that needs them, at least in `build-and-test`. Private submodules also need a PAT in `token:`.
- **pnpm version** — set only in `packageManager` in `package.json`. `pnpm/action-setup` fails if it also has a `version:` input that disagrees.
- **TypeDoc** — if the public API grows beyond `src/index.ts`, add the entry points to the `docs` script.
- **Tauri** — `tauri.conf.json` sets the window size, a CSP that allows inline styles (Vite needs them in development), and `"targets": "all"`; narrow the targets to speed up `pnpm tauri build`.
