# Claude Skills

A collection of [Claude Code skills](https://docs.claude.com/en/docs/claude-code/skills) and agents, grouped by family into category folders. Each family's design is described in its `docs/design.md`.

## advent-of-code

Design: [advent-of-code/docs/design.md](advent-of-code/docs/design.md)

- **advent-of-code** — manages Advent of Code projects in any language: init, scaffold, stub, and run.

## new-project

Design: [new-project/docs/design.md](new-project/docs/design.md)

Each scaffolds a new project: a git repo with one commit per setup step, a `.gitignore`, an MIT license, a README, the language's build configuration, a skeleton source layout, and GitHub Actions CI.

- **new-cpp-project** — C++ CMake executable or library.
- **new-haskell-project** — Haskell package via `cabal init`.
- **new-julia-project** — Julia package via `PkgTemplates`.
- **new-rust-project** — Rust crate via `cargo`.
- **new-typescript-project** — strict TypeScript project with pnpm.
- **new-tauri-project** — Tauri desktop app: Rust core, Tauri shell, TypeScript frontend.

## project-management

Design: [project-management/docs/design.md](project-management/docs/design.md)

A pipeline that builds a project, or one large goal, with cheap-model worker subagents under a verifying supervisor.

- **lead-developer** (skill) — interviews the user, writes a milestone plan, and drives the pipeline milestone by milestone.
- **planner** (agent) — turns a goal into a brief, a phased roadmap, and a ledger.
- **decomposer** (agent) — breaks one phase into self-contained, parallelizable step files.
- **supervisor** (agent) — runs one phase: launches workers, verifies each step, merges, and checks the phase's Definition of Done.
- **worker** (agent) — executes one step in its own worktree and finishes with one commit.
- **worker-lite** (agent) — the worker on Haiku, for steps with verbatim content.
- **pipeline-tools** (skill) — the scripts the agents call, plus fixtures, a benchmark harness, and a self-test.

## skill-management

Design: [skill-management/docs/design.md](skill-management/docs/design.md)

- **skill-version-check** — compares installed skills and agents with this repo's `manifest.json`, and installs, updates, or removes them.
- **script-version-check** — the same for repos of bash scripts installed to `~/bin`.

## Installing

A skill leaf installs as a folder: copy it to `~/.claude/skills/<name>/`. An agent leaf installs as a file: copy its `AGENT.md` to `~/.claude/agents/<name>.md`, then start a new session. Or let `skill-version-check` do it. `manifest.json` at the repo root records the current version of every skill and agent.
