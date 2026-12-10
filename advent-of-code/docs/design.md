# Design — `advent-of-code` family

Decision records: [adr/](adr/README.md).

## advent-of-code

Manages Advent of Code projects in any language. One skill ([SKILL.md](../advent-of-code/SKILL.md)): language-agnostic, multi-operation, instruction-only (no templates, scripts, or agents). Four operations, which a single request may combine (e.g. scaffold a project and stub day 1):

- **init** — generate or update the project's `CLAUDE.md` with project facts
- **scaffold** — create a new year's repo: delegated bootstrap plus an AoC layer
- **stub** — add a new day to an existing project
- **run** — run a day's solution and verify it against the answers in `README.md`

The skill's `description` names each `new-<language>-project` scaffolder and directs non-AoC projects to them, to keep dispatch unambiguous.

## The AoC project contract

Every managed project satisfies one language-independent contract, stated once in SKILL.md. Operations reference it rather than restate it, and generated `CLAUDE.md` files record only how a project *realizes* it plus any deviations ([0002](adr/0002-aoc-project-contract-stated-once-facts-vs-procedure.md)).

| Clause | Requirement |
| --- | --- |
| Structure | A shared common library plus one runnable entry point per day. Days are independent; the common library is the only cross-day code ([0001](adr/0001-common-library-plus-independent-per-day-entry-points.md)). |
| Flags | `--part <1\|2>` (default 1) and `--example` (read `example.txt` instead of `input.txt`). |
| Output | Banner `=== Day <N>, part <P> ===`; answer as the last stdout line, `Answer: <value>`. |
| Inputs | Each day directory holds `input.txt` (real input) and `example.txt` (sample). Public repo: `input.txt` gitignored; private: committed. Decided once, at scaffold ([0005](adr/0005-puzzle-inputs-are-not-republished-from-public-repos.md)). |
| Answers | `README.md` has one `## Day <N>` section per day with a right-aligned `\| Part \| Answer \|` table. A blank cell means unsolved. |

Changing the flags, banner, or answer format changes an artifact format — a major version bump — and can break `run` on existing projects unless their `CLAUDE.md` records a deviation.

## Generated project layout

```text
<project-root>/
├── CLAUDE.md
├── README.md          # title, description, one answer table per day
├── LICENSE            # MIT
├── <common-lib>/      # argument parsing, banner, data loaders
└── day<NN>/           # one per day; name and shape follow the researched layout
    ├── <entry point>
    ├── input.txt
    └── example.txt
```

The exact layout (crate/package/module/script per day, naming, build wiring) is not fixed by the skill; it is researched per language at scaffold time ([0004](adr/0004-aoc-layout-researched-from-community-practice.md)).

The common library provides:

- Setup / argument parsing implementing the contract flags and banner; returns day, part, and input filename.
- Data loaders: single string, lines, comma-separated integers, character grid, integer grid.

## Inputs to the skill

The guiding rule is **read the project before asking the user**.

- **stub / run** — everything (language, build and run commands, layout, library API, naming, input locations) comes from the project's `CLAUDE.md`, then from existing day directories and build files. Only the day number is needed, and it is usually in the request. The user is asked only for what cannot be derived.
- **init / scaffold** — need language and environment, year, and the operation(s). Missing items are requested in one short message. Scaffold also needs repo visibility to decide whether `input.txt` is committed, and asks if it is unstated.

## Operations

### init

Writes or updates the project-root `CLAUDE.md`. It holds **project facts** (commands, paths, types, APIs, conventions), never **operation procedure** or **contract semantics**; the test is whether a sentence names a tool, file, path, type, or command of this repo ([0002](adr/0002-aoc-project-contract-stated-once-facts-vs-procedure.md)).

Sections: project identity (language, runtime, build system, year, one-line bootstrap provenance), repository layout, project-specific steps to add a day, exact build/run commands including how contract flags are passed, common library API, conventions (input file locations, whether `input.txt` is committed, naming). An "answer locations" section appears only when the project deviates from the contract; contract-conforming behavior is left unsaid, because where `CLAUDE.md` is silent the contract applies.

For an existing project, layout and run command are facts read from the repo. For a new one, they come from scaffold's research, and `CLAUDE.md` cites the sources. If the user hasn't said how flags reach the program, init proposes a language-appropriate convention and documents it.

Updating preserves accurate sections, changes only what changed, and deletes prose that restates skill procedure.

### scaffold

Two phases, one commit per step throughout; the seeded git history is intentional output.

**Phase A — bootstrap** ([0003](adr/0003-scaffold-delegates-bootstrap-to-new-language-project-skills.md)). If a `new-<language>-project` skill exists, it is invoked via the Skill tool, never replicated by hand. The language's notes are passed in the Skill tool's `args`, since the bootstrap skill loads into the same context and its defaults would otherwise win:

| Language | Skill | AoC-specific notes |
| --- | --- | --- |
| Rust | `new-rust-project` | Name = repo name; binary-only — skip `cd.yml`, drop `docs` and `coverage` CI jobs unless asked. |
| C++ | `new-cpp-project` | Executable variant. |
| TypeScript | `new-typescript-project` | Creates its own folder, pnpm only — invoke from the parent directory. |
| Julia | `new-julia-project` | Package name must be a valid Julia identifier. |
| Haskell | `new-haskell-project` | Default library + executable kind; days become further executables. |

Other languages bootstrap inline following the shared [scaffolder conventions](../../new-project/docs/design.md): empty "New repo" commit, `.gitignore`, MIT license, title-only `README.md`, build config — one commit each. No CI unless the user asks.

**Phase B — AoC layer**:

1. Research the community's prevailing AoC layout for the language (WebSearch/WebFetch: well-starred repos and templates, dominant tooling such as `cargo-aoc`), adopt it subject to the contract and the bootstrap's toolchain/CI, and restructure the single-target bootstrap into library + per-day entry points ([0004](adr/0004-aoc-layout-researched-from-community-practice.md)). Where community practice conflicts with the contract, the contract wins and the deviation is recorded.
2. Rewrite `README.md` (the one sanctioned overwrite): year title, description, and a `## Day 1` answer table.
3. Common library.
4. Day 1 via the stub operation.
5. CI fix-up so any bootstrap-installed workflow passes on the multi-target layout.
6. `CLAUDE.md` via init, recording bootstrap provenance and the layout's sources and rationale (deferred to this step so research results are carried into it).

Success criterion: `run day 1 part 1` builds, runs, and prints the banner.

### stub

A copy-and-register operation. It reads `CLAUDE.md` and one or two existing days and produces a day indistinguishable in style from them (from scaffold, the researched layout and library API are the precedent). The stub calls the library's setup, prints the banner, has placeholder part-1/part-2 solvers, includes empty `input.txt` and `example.txt`, is wired into the build, and adds a blank `## Day <N>` README table. Everything is one commit; with `input.txt` gitignored, the commit carries only `example.txt`.

### run

Runs a day and compares output with the README answer table. The table holds **real-input answers only** ([0006](adr/0006-run-verifies-real-input-answers-only.md)):

- **Scope** follows the request: one part (`--part <N>`), one day (both parts), or no day named — every day with a non-empty `input.txt`, one table per day.
- **Run command** comes from `CLAUDE.md`, build files, or existing days; failing those, the user is asked and offered an init update to record it.
- **Answer extraction** uses the contract's `Answer:` line unless `CLAUDE.md` records a different signal.
- **Example runs** (`--example`) are reported and stop — no comparison, verdict, or write-back.
- **Failures** (non-zero exit, no `Answer:` line, timeout) are reported with exit code, stdout, and stderr, classified as build error, runtime panic, or missing input, shown as `—` in the report, and never written back.
- **Report** is a `Part | Expected | Got | ✓/✗` table; on mismatch, full stdout is shown.
- **Write-back** of a blank cell is offered only when the solver has real logic and `input.txt` is non-empty, judged from source and file, never from the value (`0` is legitimate). On yes, the cell is filled and committed.

## Invariants

- The contract is defined only in SKILL.md; generated `CLAUDE.md` files hold facts and deviations, never procedure or contract semantics.
- Days never depend on each other.
- The skill carries no per-language layout table; layout is researched once per project, then is a recorded fact that later sessions reuse.
- Nothing a scaffolder skill does is reimplemented.
- Existing work is not clobbered: `CLAUDE.md` is merged, README day sections are appended; the scaffold-time README rewrite is the only exception.
- Answers come from actual process output, never invented.
- The README answer table contains only verified real-input answers.

## Dependencies

- **`new-project` family** — runtime dependency for scaffold Phase A. A scaffolder change can change this skill's output; adding a scaffolder means adding a row to the Phase A table and naming it in the `description`. If a scaffolder is not installed, scaffold falls back to the inline bootstrap (no templates, no CI).
- **Web access** — required by scaffold Phase B step 1's layout research.
