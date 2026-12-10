# Design — `project-management` family

Decision records: [adr/](adr/README.md). Benchmarks: [../benchmarks/](../benchmarks/).

A skill-driven, agent-executed pipeline for building a whole project — or one large goal — with a fleet of cheap-model (Sonnet, Haiku) worker subagents under a verifying supervisor. The `lead-developer` skill is the only stage that talks to the user; the five stages below it are Claude Code **agent definitions** (installed to `~/.claude/agents/<name>.md`), each pinning its own model and effort so no caller has to. The stages cooperate only through Markdown artifacts keyed by a shared `<plan-name>` ([0001](adr/0001-three-stages-cooperate-only-through-markdown-artifacts.md)), the deterministic mechanics live in the `pipeline-tools` skill's scripts ([0013](adr/0013-deterministic-mechanics-are-pipeline-tools-scripts.md)), and each piece installs independently.

## Skill vs. agent

`lead-developer` is a skill (`SKILL.md`): its plan operation interviews the user, which a subagent cannot do, and its execute operation runs inline at depth 0 so the chain below it fits the harness's default subagent nesting limit. `pipeline-tools` is a skill because a skill leaf can carry `scripts/` and fixtures and installs at a path the agents can name (`~/.claude/skills/pipeline-tools/scripts/`); an agent installs as a single file and cannot. It has no real operation of its own beyond the self-test, fixtures, and benchmarks.

The five pipeline stages are **agent definitions** (`AGENT.md`) ([0010](adr/0010-pipeline-stages-are-agents-with-pinned-model-and-effort.md)): they never need the user mid-run, and the agent frontmatter gives what a skill cannot — pinned `model:`/`effort:` per stage (aliases, not versioned ids), a `tools:` allowlist (only the supervisor has the `Agent` tool), `maxTurns:` on the workers, and `omitClaudeMd: true` on the workers (Claude Code 2.1.271+), so they see their step file and nothing else — not even the project's CLAUDE.md.

| Leaf | Kind | Model / effort | Tools | Spawns |
| --- | --- | --- | --- | --- |
| `lead-developer` | skill | caller's session | caller's session | planner (plan, amendment), decomposer, supervisor |
| `pipeline-tools` | skill | — | — | nothing (scripts the agents call) |
| `planner` | agent | Opus / high | Read, Write, Edit, Grep, Glob, Bash | nothing |
| `decomposer` | agent | Opus / medium | Read, Write, Edit, Grep, Glob, Bash | nothing (returns `needs-amendment`; the caller spawns the planner) |
| `supervisor` | agent | Sonnet / high | the same plus `Agent` | worker / worker-lite, decomposer (undecomposed phase, revision), planner (amendment) |
| `worker` | agent | Sonnet / medium, `maxTurns: 80`, `omitClaudeMd` | Read, Write, Edit, Grep, Glob, Bash | nothing |
| `worker-lite` | agent | Haiku / medium, `maxTurns: 40`, `omitClaudeMd` | Read, Write, Edit, Grep, Glob, Bash | nothing |

No stage other than the workers has a turn cap.

Callers spawn a stage with `subagent_type: <name>` and `run_in_background: false` (omitted only when the Agent tool does not list it — an unlisted parameter fails the call) ([0012](adr/0012-every-agent-launch-is-foreground.md)), and pass **no** `model`, `effort`, or `isolation` option. A prompt carries only `<plan-name>`, `artifacts-dir`, the working branch, and the operation's inputs (milestone section, phase number, revision note, amendment note, or a worker packet).

Nesting: `lead-developer` runs at depth 0; the deepest chain is `lead-developer` → supervisor → worker / decomposer / planner, two levels below the main conversation, inside the default limit of three. `lead-developer` is never invoked from inside a subagent.

## The stages

- **lead-developer** (skill) — interviews the user and turns a project synopsis into a milestone-based `<project-name>-project-plan.md` plus a `<project-name>-project-ledger.md`, then executes milestone by milestone ([0009](adr/0009-lead-developer-drives-the-pipeline-per-milestone.md)): each on its own `milestone/<n>-<slug>` branch with plan-name `<project-name>-m<n>`, driving the planner → decomposer → supervisor agents as fresh subagents phase by phase, verifying the milestone's Definition of Done itself with `dod-run.sh`, archiving the branch tip as a tag, and squash-merging into `develop`. It stays at project altitude (structure, components, techniques, milestone boundaries) and never writes briefs, steps, or code. It does not carry the pipeline's "Shared model" section. It treats every agent's `done` as a lead and checks ground truth (artifacts exist, commits on the milestone branch, ledger advanced).
- **planner** (agent) — two operations. *Plan*: turns a goal into a `<plan-name>-brief.md` (goal, context, constraints, assumptions, out of scope, project Definition of Done as a `dod` block), a phased `<plan-name>-roadmap.md` (ordered phases, each with objective, scope, optional `Mode: inline`, dependencies, a phase `dod` block, risks), and a seeded `<plan-name>-ledger.md`; excludes the artifacts from formatter gates unless told `lead-developer` already did. Prefers fewer, wider phases, since every phase boundary costs a full decomposer and supervisor run. Reads no other plan's artifacts and reads narrowly ([0020](adr/0020-the-planner-reads-no-other-plans-artifacts-and-reads-narrowly.md)). Returns `needs-human` with all questions in one round when the goal is underspecified. *Amend*: the sole editor of the brief and roadmap after seeding ([0007](adr/0007-brief-and-roadmap-stay-planner-owned-amendment-protocol.md)).
- **decomposer** (agent) — two operations on one phase. *Decompose*: reads the brief, its one phase of the roadmap via `phase-context.sh` ([0019](adr/0019-the-decomposer-reads-one-phase-of-the-roadmap.md)), and the ledger, and writes atomic, parallelizable **step** files (`<plan-name>-<id>.md`), each self-contained for a worker that sees nothing else; registers them in the ledger and writes the phase notes. *Revise*: given a revision note, emits only corrected or added steps and marks the failed one `superseded`. A brief or roadmap defect comes back as `RESULT: needs-amendment` with an amendment note, nothing written.
- **supervisor** (agent) — runs one phase: ensures it is decomposed (spawning the decomposer if not), computes the ready set with `phase-ready.sh`, creates a worktree per ready step with `wave-create.sh`, launches one `worker` (or `worker-lite`) per step with a five-line packet, verifies each result with `step-verify.sh`, merges and records passing work with `step-merge.sh`, runs the phase `dod` block with `dod-run.sh`, and drives the failure loop. It resolves `judgment` steps itself when they are technical and within the brief, acting under the worker contract. Never trusts a worker's self-report ([0002](adr/0002-supervisor-verifies-against-ground-truth.md)). It reads only the `phase-ready.sh` output, not the step files or the ledger, unless it needs one step's body.
- **worker** (agent) — reads its step file, records its base, asserts its dependencies' artifacts, applies any `apply` block with `step-apply.sh`, executes the step's `actions` inside the worktree it is given (absolute paths, `git -C`), runs the acceptance itself, writes its report, and finishes with exactly one commit. Carries the per-step contract (path discipline, base assertion, honest acceptance, report format, one-commit rule) in its own definition, so the supervisor hands it only a five-line packet (worktree, plan-name, id, artifacts-dir, step-file).
- **worker-lite** (agent) — the same contract on Haiku, for steps whose `tier` is `lite` ([0014](adr/0014-lite-steps-go-to-a-haiku-worker.md)). Its body is byte-identical to `worker`'s; only the frontmatter differs.

### Inline phases

A roadmap phase marked `- **Mode:** inline` ([0015](adr/0015-a-small-phase-runs-inline-in-the-supervisor.md)) is the planner's call: one unit of work with nothing to parallelize, at most three files listed by exact path in `Scope`, no design decision the brief has not made, fully proved by its `dod` block. It skips the decomposer and the workers: `lead-developer` spawns the supervisor directly, and the supervisor, reading only the phase section and the brief's constraints, edits the listed files in the main tree (no worktree, no step file), runs the phase `dod` (at most two fix attempts), commits once (`supervise(<plan-name>): phase <N> (inline)`), and records it as ledger step `<N>.1` with `n/a` cost columns and an `inline:` bullet in the phase notes. There is no `step-verify.sh` on an inline phase; the `dod` run is the only check. If the phase proves not to be inline, the supervisor restores the tree, appends a Revisions row, and decomposes it normally.

### Shared model

The three pipeline agents (planner, decomposer, supervisor) install independently and cooperate only through the shared Markdown artifacts. Each carries the same "Shared model" section, duplicated verbatim from the section heading to the `<!-- shared-model: end -->` marker; text after the marker is stage-specific. It holds the artifact table, the scripts rule, roles and model pins, the sibling-call rule, the return protocol, the phase/step model, the integration model, the artifact style (including `dod` format and the formatter rule), the worker report and commit protocol, and the brief amendment protocol. `project-management/scripts/check-shared-model.sh` exits 1 when the copies differ or when the worker and worker-lite bodies differ. The workers do not carry the Shared model; their contract matches its "Worker report & commit protocol" paragraph.

## Artifacts

Every artifact lives in one `artifacts-dir` (`docs/` if the repo has one, else the root), recorded in the ledger (and, for a project, the project ledger). Artifacts are written for models, not people: structured, explicit, self-contained, never formatted ([0001](adr/0001-three-stages-cooperate-only-through-markdown-artifacts.md), [0011](adr/0011-artifacts-are-excluded-from-formatter-gates.md)).

| Artifact | Written by | Read by | Lifecycle |
| --- | --- | --- | --- |
| `<project-name>-project-plan.md` | lead-developer (plan operation) | lead-developer | Committed on `develop`; immutable during execution — a defective milestone section goes to the user. Holds the project `dod` block and one section per milestone (slug, objective, scope, deliverables, depends-on, milestone `dod` block, `planner-context`). |
| `<project-name>-project-ledger.md` | lead-developer | lead-developer | On `develop`. Milestones table (status `pending` / `in-progress` / `done`, branch, merge commit, archive tag in Notes) and Events rows carrying each stage's tokens, tool uses, and duration. Events during a milestone are buffered in memory and written at Merge, since `develop` is not checked out. |
| `<plan-name>-brief.md` | planner (seed, amendments) | decomposer, supervisor (inline phases: constraints) | The durable "what and why"; carries everything a worker could need, build and test commands included, and pins line numbers to a commit. Retained on `develop` after the milestone. |
| `<plan-name>-roadmap.md` | planner (seed, amendments) | decomposer (one phase), supervisor, lead-developer (phase list, inline marks) | Ordered `## Phase <N>` sections with `dod` blocks. Deleted before the squash; reachable via the archive tag. |
| `<plan-name>-ledger.md` | planner (seed: Plan, Phases), decomposer (Steps rows, phase notes), supervisor (results, Revisions), `step-merge.sh` (Steps rows) | all three; `phase-ready.sh` | The single source of truth for execution state and what makes a run resumable. Plan section: `current-phase`, `working-branch`, `starting-commit`, `default-branch`, `artifacts-dir`. Steps columns: `id, phase, status, files, commit, tokens, tool_uses, wall_s, retries` — the pipeline's only per-step cost record. Rows are never erased ([0008](adr/0008-ledger-rows-are-never-erased.md)). Retained on `develop`. |
| `<plan-name>-<id>.md` (step) | decomposer (supervisor for an in-flight correction) | worker; supervisor only via `phase-ready.sh` or when it must open one | Deleted before the squash; reachable via the archive tag. |
| `<plan-name>-<id>-report.md` | worker (supervisor for a `judgment` step) | supervisor, as a hint | In the step's own commit. Deleted before the squash; reachable via the archive tag. |

Step statuses: `pending`, `done`, `failed` (written by `step-merge.sh`), `superseded` (by a revision), `removed` (superfluous; reason in the phase notes). Phase statuses: `pending`, `complete`; `current-phase` becomes `done` after the last phase.

Every Definition of Done — project plan, milestone, brief, roadmap phase — is a fenced `dod` block: one record per item, `# <name>` then `cmd:` (one shell line, from the repo root) and `expect:` (exact stdout, or `exit 0`), or `manual:` for what only a person can confirm. `dod-run.sh` executes it, located by heading text (`Phase <N>`, `Milestone <n>`, `Definition of Done (project)`), so those headings are part of the format. A `MANUAL` item never fails a run; it is relayed to a person.

## Branches, worktrees, and commits

- **Project level.** `develop` is the integration branch and must already exist; `lead-developer` never creates it. Before each milestone it marks the milestone `in-progress` on `develop`, then branches `milestone/<n>-<slug>` from `develop`'s HEAD. That branch is the pipeline's working branch.
- **Plan level** ([0003](adr/0003-supervisor-creates-worktrees-at-an-exact-base.md)). All pipeline work accumulates on one local, usually unpushed working branch, recorded with its starting commit in the ledger. Nothing in the pipeline pushes.
- **Worktrees.** Per wave, `wave-create.sh` records `BASE` = the working branch's current HEAD, refuses a dirty tree or a dependency commit not in `BASE`, and creates `wt/<plan-name>-<id>` worktrees at `BASE` outside the main tree (e.g. `../worktrees/`), immediately before launch, never in advance. The Agent tool's `isolation: "worktree"` is never used: it bases on the remote default branch. A lone ready step may run in the main tree. A bootstrap command named in the phase notes is run in every fresh worktree before launch; workers never improvise setup.
- **One commit per step** ([0005](adr/0005-a-step-ends-in-one-commit-with-a-fixed-report.md)). A worker ends in exactly one commit, `step(<plan-name>/<id>): <summary>`, containing every changed in-scope path and its report.
- **Merge and record.** `step-merge.sh` merges the step branch with a merge commit `merge(<plan-name>): step <id>`, rewrites the step's ledger row, commits `supervise(<plan-name>): record step <id>`, and deletes the worktree and branch. A conflicting merge is aborted, never hand-resolved.
- **Plan artifacts are committed as the plan proceeds** ([0004](adr/0004-plan-artifacts-are-committed-as-the-plan-proceeds.md)), with fixed messages: `plan(<plan>): brief, roadmap, ledger`, `amend(<plan>): <what>`, `decompose(<plan>): phase <N> steps`, `decompose(<plan>): revise phase <N>`, `supervise(<plan>): correct step <id>`, `supervise(<plan>): step <id> (judgment)`, `supervise(<plan>): phase <N> (inline)`, `supervise(<plan>): phase <N> complete`. History is how the revision loop knows which version of a step a worker ran against.
- **Milestone merge.** After the milestone `dod` passes: tag the branch tip `archive/<project-name>-m<n>` (local, never pushed), delete the roadmap, step files, and reports on the branch (`lead(<project>): m<n> artifact cleanup`), confirm `develop` has not moved, squash-merge into `develop` as one commit `milestone(<project>): m<n> <name>`, delete the branch with `-D`, and commit the project ledger update `lead(<project>): m<n> complete`. `develop` carries code, the project plan and ledger, and each milestone's brief and ledger; everything else is reachable through the archive tags.

## Steps

The step schema is parsed by the scripts (top-level `- <field>:` at column 0, block lines indented four spaces, list entries `- <path>` indented four spaces), so schema and scripts change together. Fields, in order:

- `id`, `depends_on` — ordering; ids of steps that must be `done` first.
- `route` — `mechanical` (a worker) or `judgment` (the supervisor resolves it within the brief, or escalates; never a worker).
- `tier` — `standard` (`worker`) or `lite` (`worker-lite`): `lite` when the content is given verbatim and the check is given, nothing to design. When in doubt, `standard`.
- `objective`, `context`, `actions` — the worker's: `context` projects the slice of brief and roadmap the worker needs, naming earlier outputs by concrete path; `actions` opens with a dependency-artifact assertion when `depends_on` is non-empty, so a mis-based worktree is detected (`missing-base`), never repaired.
- `files_in_scope` — exact repo-relative plain paths, including the step's own report; the only paths the worker may change. Co-parallel steps' scopes are pairwise disjoint. A step that records facts about a file a sibling edits (line links, counts) depends on that sibling ([0006](adr/0006-acceptance-checks-are-dry-run-and-gate-steps-check-their-report.md)).
- `apply` (optional) — verbatim content as operations (`replace`, `insert-after`, `insert-before`, `append`, `create`), applied byte for byte by `step-apply.sh` before `actions`; the worker never retypes it ([0018](adr/0018-verbatim-content-is-applied-by-a-script.md)). The decomposer dry-runs it with `--check` and takes line counts and hashes for the acceptance from that output. A step whose whole work is its `apply` block is `lite`.
- `acceptance_cmd` / `acceptance_expect` — a bash command run from the worktree root and its exact stdout (trailing newlines ignored, exit 0 required) or `exit 0`. The decomposer dry-runs every check against the content its actions mandate; a check honest work cannot satisfy is a decomposition bug.

Specification-level `actions` backed by a strong acceptance are the rule; verbatim content only where a plausible variant would be silently wrong. A phase needs no verification-only step, since the supervisor runs the phase `dod`; an opt-in gate step (for a slow DoD item) checks the structure of its own report, never project state.

The decomposer hand-writes the Steps rows (`pending`, cost columns blank) and a `### Phase <N> notes` block (dependency graph, couplings, bootstrap command, emergent contracts) and commits them with the step files. No script validates the step files before that commit: scope disjointness and an acyclic graph are the decomposer's discipline, and an overlap surfaces later as a merge conflict that goes back as a revision. `phase-ready.sh` then derives the ready set from the ledger and the step files' `depends_on`, `route`, and `tier`. Marking a phase `complete` and advancing `current-phase` is a supervisor ledger edit, committed with `supervise(<plan>): phase <N> complete`. ([0016](adr/0016-the-ledger-registry-and-ready-set-are-scripted.md) describes `steps-register.sh` and `phase-complete.sh` scripts for the first and last of these jobs; they are not part of `pipeline-tools`.)

## Verification and the failure loop

Ground truth is a script's verdict and the diff, never a report ([0002](adr/0002-supervisor-verifies-against-ground-truth.md)). Per returned step, the supervisor runs `step-verify.sh` (exactly one commit since `BASE`, clean tree, changed paths within `files_in_scope` with the report among them, `acceptance_cmd` against `acceptance_expect`). On a PASS whose acceptance is a count or pattern, it reads the diff and fails a pass manufactured for the check. Then a separate `step-merge.sh` call records it. A FAIL verdict is final; it is never argued with by re-running commands by hand.

A failed step takes one of five paths:

- **Retry** — a transient or worker-level miss on a correct spec: recreate the worktree, relaunch the same packet, at most two retries. A `missing-base` report is the supervisor's own base miss: repair, recreate, retry.
- **Correct in flight** — right work, defective spec (typically an unsatisfiable acceptance): the supervisor edits the step file, appends a Revisions row, commits, and retries.
- **Revise** — a wrong step (scope overlap, missing context, too large, a merge conflict): discard the worktree and spawn the decomposer with a **revision note** (failed step, verdict lines, command, expected, observed, root cause, suggested fix). One more retry after a revision.
- **Amend** — the defect is in the brief or roadmap: an **amendment note** (trigger, defect quoted exactly, observed, root cause, suggested amendment, blast radius) to the planner, which edits in place, ripple-checks every echo of the text, appends a Revisions row, and commits. Gate-strengthening amendments proceed; gate-weakening or scope/DoD changes need human approval. Pending steps embedding the stale text then go through revision; completed steps stay untouched. The supervisor spawns the planner itself; the decomposer returns `needs-amendment` and its caller (supervisor or `lead-developer`) spawns the planner and re-invokes the decomposer.
- **Escalate** — a `judgment` step beyond the supervisor's authority, or failure after retry and revision: `step-merge.sh --status failed` records the row and cost columns without merging, the ledger is committed, and the supervisor returns `needs-human` so the run resumes where it stopped.

Independent in-flight siblings still finish and merge; only a failed step's dependents wait. After a parallel wave, the supervisor re-checks facts one step recorded about files a sibling edited, fixing drift in an integration commit and recording the coupling.

The phase closes on `dod-run.sh` against the roadmap's `Phase <N>` block: all PASS → phase complete; a `MANUAL` item → ledger committed, phase left pending, `needs-human`; a FAIL → a revision note to the decomposer, or an amendment note when the DoD itself is defective. The milestone closes on `lead-developer`'s own `dod-run.sh` against the project plan's `Milestone <n>` block plus a check that every roadmap phase is done; the project closes on the project plan's project `dod`. A milestone or project DoD failure is reported to the user, not remediated.

## Return protocol and escalation

Agents cannot reach the user, so every run ends with exactly one last line:

- `RESULT: done` — after a one-paragraph summary, each item backed by a tool result from the run.
- `RESULT: needs-human` — the questions or escalation verbatim: an underspecified goal, a `judgment` step beyond authority, repeated failure, a gate-weakening amendment, a `MANUAL` DoD item, a branch mismatch, or a repo gate (e.g. a pre-commit hook) rewriting an artifact. A nested `needs-human` is forwarded verbatim up the chain.
- `RESULT: needs-amendment` — decomposer only, with an amendment note.
- `RESULT: failed` — what broke (missing scripts, missing artifacts, a malformed packet or step file). A missing `RESULT:` line reads as `failed`.

Worker outcomes are recorded in the report's `status` (`pass`, `fail`, `missing-base`); the worker returns `done` whenever it committed a report, whatever its status, `needs-human` only when a hook rewrote or rejected an artifact, and `failed` when it could not commit a report at all.

`lead-developer` relays a clarification `needs-human` to the user and re-spawns the same invocation with the answers; on any other `needs-human` or `failed` it stops, reports state, and waits. Revisions and amendments the pipeline resolves internally never reach it. Any new decision point in an agent returns `needs-human` rather than assuming.

## pipeline-tools

The deterministic mechanics are bash scripts the agents call by path (`~/.claude/skills/pipeline-tools/scripts/`), acting on their first verdict or record lines. Exit codes: 0 success, 1 verdict failure, 2 usage or unparsable input. An agent that needs the scripts and finds them missing returns `RESULT: failed`.

| Script | Used by | Does |
| --- | --- | --- |
| `wave-create.sh` | supervisor | worktrees at BASE with the dirty-tree and dependency gates; recreates stale ones |
| `step-verify.sh` | supervisor | one commit, clean tree, scope, acceptance → `VERDICT PASS` / `FAIL` with evidence |
| `step-merge.sh` | supervisor | merge, ledger row with cost columns, record commit, cleanup; `--status failed` records without merging |
| `step-apply.sh` | worker, worker-lite, decomposer (`--check`) | applies a step's `apply` block all-or-nothing, preserving line endings |
| `dod-run.sh` | supervisor, lead-developer | runs a `dod` block found by heading (or a checks file) |
| `phase-context.sh` | decomposer | the roadmap preamble and one `## Phase <N>` section |
| `phase-ready.sh` | supervisor | plan fields, phase summary, `READY` / `WAITING` / `DONE` / `OTHER` per step, the phase's notes |
| `find-formatter-gates.sh` | planner, lead-developer | detects Prettier, markdownlint-cli2, markdownlint-cli, dprint, pre-commit; reports whether artifacts are covered and the entry to add |
| `lib.sh` | the scripts | sourced step-file parsers |

The step schema (`files_in_scope`, `acceptance_cmd`, `acceptance_expect`, `apply` and their indentation), the ledger Steps columns, the `## Phase <N>` heading, and the `dod` block format are parsed by those scripts, so the schema and the scripts change together. `.gitattributes` pins `*.sh` to LF.

The skill also carries:

- **Fixtures** (`make-fixture.sh`): `smoke` (plan `smoke`, two phases, four pre-written steps, one `lite`), `smoke-undecomposed` (the same without step files), `mid` (plan `textstat`, three undecomposed phases with a `judgment` decision in phase 2), and `project` (a `develop` branch and a two-milestone `notes` `SYNOPSIS.md` for an end-to-end `lead-developer` run; `fixture/project-dod.txt` is its DoD as a checks file).
- **A headless benchmark harness**: `bench-run.sh` runs a fixture as per-phase supervisor runs (`--mode supervise`), a headless `lead-developer` run with the interview suppressed (`--mode lead`), or a single session with the Agent tool disallowed (`--mode single`), with per-run frontmatter overrides (`--set agent.field=value`, copied into the fixture's `.claude/agents/`), and records cost, tokens by model, wall-clock, retries, revisions, leftovers, and the DoD verdict as TSV rows; `bench-summary.sh` averages per configuration and prints the decision rule.
- **`selftest.sh`**, which exercises every script with a bash-simulated worker, no model.

## Model and effort pins

Pins change only on benchmark evidence: a configuration is adopted when, on every fixture, its mean cost is below the baseline's and its DoD pass rate, retries, and revisions are no worse beyond the noise floor. `project-management/benchmarks/` holds the result rows and the decision record for each benchmark:

- **[2026-10-22](../benchmarks/2026-10-22.md)**: decomposer effort high → medium cut `mid` cost 21%; supervisor Opus → Sonnet at high effort cut 43% on `smoke` and 26% on `mid`; combined, the adopted pins cost 1.64 USD on `mid` against 2.81 (−41%) with identical outcomes. `lite` steps on Sonnet cost 12% more than on Haiku, so `worker-lite` stays on Haiku.
- **[2026-10-22 lead-developer exercise](../benchmarks/2026-10-22-lead-developer.md)**: the first end-to-end `project` run passed (both milestones merged, project DoD 5/5, no retries or revisions); the planner was the largest stage per milestone.
- **[2026-10-23](../benchmarks/2026-10-23-single-vs-pipeline.md)**: a single session with no subagents reached the same Definition of Done far cheaper — on `notes`, 0.15 USD (Sonnet) and 0.38 (Opus) against 3.90 for the pipeline; on `mid`, 0.16 (Sonnet, 10× cheaper) and 0.38 (Opus at medium, 4× cheaper) against 1.64. The pipeline's overhead is fixed — about 0.55 USD per phase and 1.95 USD per milestone — so it pays only on milestone-sized work one session cannot be trusted to finish and verify: many-file changes, parallel workers, ground-truth verification. The crossover was not found on the fixtures.

The token-saving changes of 2026-11-26/27 (inline phases, `phase-ready.sh`, `step-apply.sh`, `phase-context.sh`, the planner's reading rules) were measured on replays of a real project; their figures are in the ADRs (0015–0020), and the changes measured and not adopted are listed in the [ADR index](adr/README.md#measured-and-not-adopted).

## Key decisions

| Decision | ADR |
| --- | --- |
| Three stages cooperate only through Markdown artifacts keyed by `<plan-name>`; the Shared model is duplicated | [0001](adr/0001-three-stages-cooperate-only-through-markdown-artifacts.md) |
| The supervisor verifies every step against ground truth | [0002](adr/0002-supervisor-verifies-against-ground-truth.md) |
| One local working branch; the supervisor creates every worktree at an exact base | [0003](adr/0003-supervisor-creates-worktrees-at-an-exact-base.md) |
| Plan artifacts are committed as the plan proceeds | [0004](adr/0004-plan-artifacts-are-committed-as-the-plan-proceeds.md) |
| A step ends in one commit with a fixed report; unsatisfiable checks are reported, not gamed | [0005](adr/0005-a-step-ends-in-one-commit-with-a-fixed-report.md) |
| Acceptance checks are dry-run; coupled steps declare a dependency; gate steps check their report | [0006](adr/0006-acceptance-checks-are-dry-run-and-gate-steps-check-their-report.md) |
| The brief and roadmap stay planner-owned; defects travel as amendment notes | [0007](adr/0007-brief-and-roadmap-stay-planner-owned-amendment-protocol.md) |
| Ledger rows are never erased; each phase has a notes block | [0008](adr/0008-ledger-rows-are-never-erased.md) |
| `lead-developer` runs the pipeline per milestone, squash-merged into `develop` | [0009](adr/0009-lead-developer-drives-the-pipeline-per-milestone.md) |
| Stages are agents with pinned model, effort, and tools | [0010](adr/0010-pipeline-stages-are-agents-with-pinned-model-and-effort.md) |
| Artifacts are excluded from formatter gates, never formatted | [0011](adr/0011-artifacts-are-excluded-from-formatter-gates.md) |
| Every agent launch is foreground | [0012](adr/0012-every-agent-launch-is-foreground.md) |
| Deterministic mechanics are `pipeline-tools` scripts over a parsed schema | [0013](adr/0013-deterministic-mechanics-are-pipeline-tools-scripts.md) |
| `lite` steps go to a Haiku worker with the same contract | [0014](adr/0014-lite-steps-go-to-a-haiku-worker.md) |
| A small phase runs inline in the supervisor | [0015](adr/0015-a-small-phase-runs-inline-in-the-supervisor.md) |
| The ready set is scripted (`phase-ready.sh`); step registration and phase completion remain agent edits, contrary to the ADR | [0016](adr/0016-the-ledger-registry-and-ready-set-are-scripted.md) |
| Verify and record in one call — not in effect: the supervisor calls `step-verify.sh` and `step-merge.sh` separately, and neither has `--quiet` or `--merge-on-pass` | [0017](adr/0017-verify-and-record-in-one-call.md) |
| Verbatim content is applied by `step-apply.sh` | [0018](adr/0018-verbatim-content-is-applied-by-a-script.md) |
| The decomposer reads one phase of the roadmap | [0019](adr/0019-the-decomposer-reads-one-phase-of-the-roadmap.md) |
| The planner reads no other plan's artifacts, and reads narrowly | [0020](adr/0020-the-planner-reads-no-other-plans-artifacts-and-reads-narrowly.md) |

## Harness assumptions

The harness limits the agents rely on are documented defaults, not constants: subagent nesting depth (3 below the main conversation; `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`), concurrency (20; `CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS` — the supervisor launches a wider ready set as consecutive waves of at most 20), and the base of `isolation: worktree` (the remote default branch unless `worktree.baseRef` is `head`). Whether foreground Agent calls issued in one message run concurrently is not documented, but the 2026-10-22 smoke run showed they do (parallel steps' commits landed one second apart); the smoke test's parallelism check exists to detect a change. Installed agent definitions are read at session start. `bench-run.sh` needs `claude` v2.1.259+ (`--permission-prompts none`).
