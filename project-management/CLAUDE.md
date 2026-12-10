# CLAUDE.md — `project-management` family

Guidance for the `lead-developer` and `pipeline-tools` skills and the `planner`, `decomposer`, `supervisor`, `worker`, and `worker-lite` agents. See the repo root `CLAUDE.md` for skill/agent anatomy and repo-wide conventions.

The pipeline's design — skill vs. agent, the stages and their pins, inline phases, the Shared model, the `pipeline-tools` scripts, fixtures, benchmarks, and harness assumptions — is in [docs/design.md](docs/design.md); decisions are in [docs/adr/](docs/adr/README.md). Keep both current when the design changes.

## Keeping copies in sync

- The **"Shared model" section is duplicated verbatim across the planner, decomposer, and supervisor AGENT.md files** — edit all three together and bump all three. `lead-developer` does not carry it; its edits do not require bumping the agents.
- `worker-lite`'s body must stay byte-identical to `worker`'s; only the frontmatter differs. The worker contract must stay consistent with the "Worker report & commit protocol" paragraph in the Shared model.
- `bash project-management/scripts/check-shared-model.sh` exits 1 when the three Shared model copies differ, or when the worker and worker-lite bodies differ — run it before committing any edit to those agents.
- The step schema, ledger Steps columns, and `dod` block format are parsed by the `pipeline-tools` scripts — change the schema and the scripts together, and run `bash project-management/pipeline-tools/scripts/selftest.sh`.

## Editing an agent

- `description` is an auto-delegation trigger: keep the "invoke ONLY for pipeline work" exclusions, or the agent gets spawned on unrelated prompts.
- Changing `model`, `effort`, `tools`, `maxTurns`, or `omitClaudeMd` is a minor bump; changing the packet/prompt contract, the `RESULT:` protocol, or an artifact's format (ledger columns, step fields, report fields) is major.
- Re-check the harness assumptions in `docs/design.md` against the Claude Code docs after an upgrade.
- Agents can't ask the user — any new decision point must return `needs-human`, never assume.
- Installed definitions are read at session start; test in a fresh session after copying to `~/.claude/agents/`.
- End to end: `bash project-management/pipeline-tools/scripts/make-fixture.sh <empty dir>` builds the smoke-test repository (two phases, four pre-written steps); supervise its two phases in a session opened there and check the ledger, worktrees, and branches as `pipeline-tools/SKILL.md` describes. Run it after a Claude Code upgrade and after any change to the supervisor or workers.
- Model and effort pins change only on benchmark evidence: `bench-run.sh` (headless, per-run frontmatter overrides in the fixture's `.claude/agents/`, results in a TSV) and `bench-summary.sh`, with the decision rule in `pipeline-tools/SKILL.md`. A passing configuration is applied as a minor bump; the result rows and the decision record go in `project-management/benchmarks/<date>-bench-results.tsv` and `<date>.md`, and the commit message cites them. The pins also appear as text in the three Shared model copies, the lead-developer model table, and `docs/design.md` — update all of them together.
