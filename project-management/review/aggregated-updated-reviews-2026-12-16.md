# Open items from the pipeline reviews and benchmarks (2026-12-16)

What is still open from the project-management reviews and benchmarks, checked against the
current files on 2026-12-16: lead-developer 3.1.0, planner 5.0.1, decomposer 5.0.0,
supervisor 4.2.0, worker 3.1.0, worker-lite 1.1.0, pipeline-tools 1.5.1.

Issues found in the current skills are in `issues-found-2026-12-16.md`.

## Sources

| Source | State |
| --- | --- |
| `Project-Management Pipeline Review 2026-10-22.pdf` ("the PDF") | Replaced by this file and removed |
| `code-review_2026-10-16.md` | All 9 findings closed; removed |
| `benchmarks/2026-10-22.md`, `2026-10-22-lead-developer.md`, `2026-10-23-single-vs-pipeline.md` and the TSVs | Kept: they are the evidence for the model and effort pins |
| ADRs 0016 and 0017 | Kept; their unimplemented parts are item 1 |
| `review/blackjack-simulation-2026-12-15/` ("blackjack": 8 milestones, 8 phases, 71 steps) | Kept: real-run evidence |
| `review/jewel-thief-2026-12-07/` ("jewel-thief": 5 milestones, 8 phases, 55 steps) | Kept: real-run evidence |

The removed files are in git history:

```bash
git show "6bed64e:project-management/Project-Management Pipeline Review 2026-10-22.pdf" > review.pdf
git show 3a67c8b:project-management/code-review_2026-10-16.md
```

## Summary

Ordered by expected value. The order is a judgment, not a measurement.

| # | Item | Source | Kind |
| --- | --- | --- | --- |
| 1 | Implement the rest of ADRs 0016 and 0017 | ADRs | scripts and agents |
| 2 | Limit over-strict acceptance checks | lead-developer benchmark | decomposer rule |
| 3 | Benchmark the planner's effort | lead-developer benchmark | experiment |
| 4 | Attribute cost by agent with OpenTelemetry | PDF, cost evaluation 1 and 3 | harness |
| 5 | Benchmark one frozen real milestone | PDF, cost evaluation 2; single-vs-pipeline benchmark | experiment |
| 6 | Say in `lead-developer` when one session is the better choice | single-vs-pipeline benchmark | skill text |
| 7 | Report the derived metrics | PDF, cost evaluation 5 | harness |
| 8 | Try Haiku on more steps | PDF, F9 and cost evaluation 5 | experiment |
| 9 | Make recording a manual confirmation cheaper | PDF, F10 | scripts and agents |
| 10 | Fix one step-id format | lead-developer benchmark | decomposer rule |
| 11 | Trim the Shared model | PDF, F4, I12 and architecture 9 | agent text |

## Real-run figures used below

From the project and milestone ledgers. Tokens are the totals the Agent tool reported, not
cost. The share is of the time spent in planner, decomposer and supervisor runs; the
supervisor's time includes its workers.

| Stage | blackjack tokens | blackjack time | jewel-thief tokens | jewel-thief time |
| --- | --- | --- | --- | --- |
| planner | 784,213 | 2,851 s (32%) | 421,761 | 1,802 s (24%) |
| decomposer | 815,404 | 2,793 s (31%) | 824,691 | 3,280 s (44%) |
| supervisor | 408,988 | 3,219 s (36%) | 364,417 | 2,382 s (32%) |
| supervisor resumes | 113,240 (4) | 64 s | 55,857 (2) | 32 s |
| workers | 1,105,223 (61 of 71 steps) | 2,912 s summed | 1,143,337 (55 steps) | 2,854 s summed |

Retries: 4 in 126 steps.

| Step | Cause |
| --- | --- |
| jewel-thief m2 p1-03 | Step defect: the acceptance grep contradicted `cargo fmt` output |
| jewel-thief m2 p2-02 | Step defect: the step expected the wrong JSON shape |
| jewel-thief m5 s09 | Worker error: two commits |
| blackjack m1 s6 | Not recorded |

## Items

### 1. Implement the rest of ADRs 0016 and 0017

**State.** Both ADRs are Accepted, but only `phase-ready.sh` exists. Missing from the
repository and the installed copy: `steps-register.sh`, `phase-complete.sh`, and
`step-verify.sh --quiet` and `--merge-on-pass`. `docs/design.md` (Key decisions table)
says so. The commits the ADRs cite (7eb8eaf, e79193f, ecb60b2, 175539b) are not in this
clone, so the code must be rebuilt from the ADR text, which specifies it in detail.

**Measured benefit** (ADR text; the run data was not kept):

| Change | Result |
| --- | --- |
| Decomposer, m10 phase 2, four code steps | 1.59 against 2.09 USD (−24%), no overlap between arms, about ten fewer tool calls |
| Decomposer, three-step documentation phase | No saving |
| Verify and merge in one call, m18 phase 3 | 0.20 against 0.22 USD, one fewer turn, cache reads −12.5% |
| Verify and merge in one call, m10 phase 2 | 15–17 turns against 19–20, cache reads −19%; cost effect within noise |

**Other evidence.**
- Jewel-thief m2 finished with `current-phase: 3` in a two-phase plan instead of `done`.
  `phase-complete.sh` would set that field.
- No script checks step files before they are committed. Overlapping scopes surface as a merge
  conflict. `steps-register.sh` is specified to check scopes, dependencies and cycles.

**Trade-off.** With `--merge-on-pass` a passing step is merged before the supervisor sees any
evidence, so "check the check" must happen before the call.

### 2. Limit over-strict acceptance checks

**State.** `decomposer/AGENT.md:271` says "Prefer anchored patterns and presence checks over
exact counts". Nothing covers mutant batteries or md5 pins, and line 266 offers `| md5sum` as
a way to reduce output.

**Evidence.**
- In the 2026-10-22 lead-developer exercise, the acceptance for m2 step 03 ran 15 mutant
  variants and pinned two md5 sums. The step took 416 s, and the supervisor took 536 s against
  117 s for m1.
- In blackjack, the decomposer's ledger notes record md5 figures in 7 of 8 milestones. Several
  pin files edited by `sed`, `awk` or prose rather than by an `apply` block (m1 s3, m2 s14,
  m6 09 and 10). No recorded retry came from an md5 pin.
- Two of the 4 real-run retries came from a wrong step or check, not from the worker's work.

**Change.** In the decomposer's acceptance field note:
- Use md5 figures only for the result of an `apply` block, taken from `step-apply.sh --check`.
- Put mutation checks in the phase Definition of Done, if they are wanted at all.
- Do not match text whose layout a formatter controls, unless the pattern was run against
  formatted output.

### 3. Benchmark the planner's effort

**State.** The planner runs on `opus` / `high`. No benchmark has tested another effort.

**Evidence.**
- The planner was the largest single stage by tokens in both milestones of the lead-developer
  exercise: 57,307 and 73,281 tokens, 313 s and 427 s.
- It took 32% and 24% of agent time in the two real runs.
- Moving the decomposer from high to medium cut `mid` cost by 21% with the same outcome.

**Experiment.** The harness already supports it (checked with `--dry-run`):

```bash
S=~/.claude/skills/pipeline-tools/scripts
bash $S/bench-run.sh --config lead-baseline --mode lead --repeat 3 --yes
bash $S/bench-run.sh --config planner-medium --mode lead --set planner.effort=medium --repeat 3 --yes
bash $S/bench-summary.sh
```

**Limits.**
- A run cost 3.56 and 4.24 USD on 2026-10-23. That spread could hide a planner saving.
- The planner and decomposer both run on Opus, so the per-model breakdown cannot separate them.
  Do item 4 first.
- The agents have changed since 2026-10-23, so the baseline must be run again.

### 4. Attribute cost by agent with OpenTelemetry

**State.** Not mentioned in the family's docs or scripts. The harness records cost per model.
That separated the stages while the supervisor ran on Opus and the workers on Sonnet. Now the
supervisor and workers share Sonnet, and the planner and decomposer share Opus.

**Method, from the PDF** (Claude Code docs as of 2026-10-22; check again before use):
- Metrics: `claude_code.token.usage`, by `type` (input, output, cacheRead, cacheCreation), and
  `claude_code.cost.usage`.
- Group by the `agent.name` attribute.
- Set `OTEL_LOG_TOOL_DETAILS=1`, or custom agent names collapse to `custom`.
- Export to any OTLP backend.
- Do not parse transcripts under `~/.claude/projects/`; their format is undocumented.

### 5. Benchmark one frozen real milestone

**State.** The PDF asked for three benchmarks: smoke, mid, and one real milestone, chosen once
and frozen. The first two exist. `make-fixture.sh` accepts only its built-in fixtures, so a
real milestone needs a new fixture or a way to point the harness at a repository and commit.

**Evidence.** The pipeline has not yet beaten a single session on cost:

| Fixture | Pipeline | One Sonnet session | One Opus session |
| --- | --- | --- | --- |
| `notes` (project) | 3.90 USD, 1,444 s | 0.15 USD, 24 s | 0.38 USD, 55 s |
| `mid` | 1.64 USD, 605 s | 0.16 USD, 40 s | 0.38 USD, 77 s |

All arms passed the same checks. The pipeline's overhead is about 0.55 USD per phase and
1.95 USD per milestone. Where it breaks even is unknown.

**Experiment.** Run the same milestone from the same commit in one session and through
`lead-developer`, judged by the same `dod` checks. Compare DoD result, then cost, then time.
A blackjack or jewel-thief milestone would suit: their briefs are in this folder. The code and
the `archive/` tags are in those projects' own repositories; `archive/issue-fixes-m1` was not
found in any repository under `~/projects`.

**Also.** The pins were measured on planner 4.0.0, decomposer 4.0.0–4.1.0 and supervisor
4.0.0–4.1.0. No benchmark file covers the current versions. Re-run the `mid` baseline when this
item or item 3 is done.

### 6. Say in `lead-developer` when one session is the better choice

**State.** The rule is in `docs/design.md`, and `pipeline-tools/SKILL.md` gives the
measurements. `lead-developer/SKILL.md` does not mention it. Its description sends a single
bounded goal to the `planner`, which is still the pipeline.

**Rule, as measured on 2026-10-23.** Default to one session: Sonnet first, Opus at medium when
the task needs judgment. Use the pipeline for a milestone that one session would not be trusted
to finish and verify: many files, parallel work, or results that need independent checking.

### 7. Report the derived metrics

**State.** `bench-summary.sh` prints cost, duration, DoD rate, phases, retries, revisions and
tokens. It prints none of these:

| Metric | Definition | Reading | Data available |
| --- | --- | --- | --- |
| Verification catch rate | Steps the supervisor failed after the worker reported a pass | Near zero supports using Haiku more; high means step specs need work | No: the ledger counts retries but not who was at fault |
| Parallelism factor | Summed step time divided by phase time | Near 1.0 suggests waves are not running concurrently | Yes |
| Rework ratio | Tokens in retries, revisions and amendments over the total | Cost of failures | No: a step's tokens are not split by attempt |
| Cache-hit ratio | Cache reads over total input | Low means a definition's prefix changes between calls | Partly: per-model cache reads are in the TSV |
| Cost per phase and per merged step | List price | Compares runs of different sizes | Yes |

**First figures.** Summed step time over supervisor time was 1.04 for blackjack (without m6,
whose step times are missing) and 1.20 for jewel-thief. Supervisor time includes setup,
verification and the DoD run, so this understates worker concurrency. The 2026-10-22 smoke run
showed that parallel launches do run concurrently.

### 8. Try Haiku on more steps

**State.** `worker-lite` (Haiku) gets only steps whose exact content is given. All others go to
Sonnet.

**Evidence.**
- At the prices in the PDF (cached 2026-10-06), Haiku costs a twentieth of Sonnet per token:
  0.10 and 0.50 USD per million input and output tokens, against 2.00 and 10.00.
- Only 1 of the 4 retries in 126 real steps is known to be a worker error.
- Running `lite` steps on Sonnet instead of Haiku cost 12% more on `smoke`, with equal outcomes.
- The saving is capped: Sonnet workers were 11% of the baseline `mid` cost, about 0.31 USD of
  2.81.

**Experiment.** `bench-run.sh --config worker-haiku --fixture mid --set worker.model=haiku --repeat 2 --yes`,
against a fresh `mid` baseline. Reject it if retries or revisions rise. The low retry rate
supports a trial, not a switch.

**Gap.** The ledger has no `tier` column, so retry rates by tier cannot be read from it.

### 9. Make recording a manual confirmation cheaper

**State.** When a phase has a `MANUAL` item, the supervisor returns `needs-human`. After the
user answers, a new supervisor is started to record the answer and close the phase. The PDF
(F10) accepted the cost of such restarts and asked for a count.

**Count.** 6 of 16 real phases: blackjack m1, m5, m6 and m7, and jewel-thief m3 and m4. They used
169,097 tokens, about 28,000 each, for 2 or 3 tool calls.

**Change.** First apply L3 in the issues file: most of these restarts came from manual items that did
not need to be in the phase. For the rest, let the lead developer record the confirmation with `phase-complete.sh` (item 1)
instead of starting a supervisor. This changes who may write the milestone ledger, so it needs
an ADR.

### 10. Fix one step-id format

**State.** The decomposer's schema says only `<id>`. Runs have used `1.1`, `01`, `s1`, `s01` and
`p1-01`, sometimes changing between milestones of one project. All of them parse.

**Change.** Pin one form in the step schema. The benchmark suggested `<phase><letter>`, as in the
fixtures (`1a`, `2b`). That form runs out at 26 steps; the largest real phase had 14.

### 11. Trim the Shared model

**State.** The section is about 1,400 words in each of three agents, up from about 1,200 when
the PDF was written.

**Proposal (I12).** Keep Artifacts, Calling a sibling, Return protocol and Artifact style in all
three, about 40 lines. Move the worker report protocol to the decomposer and supervisor, the
integration model to the planner (ledger fields) and supervisor, and the step fields to the
supervisor.

**Value.** Low in money, because the text is mostly cache reads. The gain is less irrelevant
text per agent and fewer three-file edits. If edits stay frequent, the PDF suggests generating
the three files from one shared source (architecture 9). `check-shared-model.sh` already catches
drift.

## Rules to keep

**Do not remove** (PDF): verification against ground truth by the supervisor, self-contained step
files, the base check without self-repair, disjoint scopes with worktree isolation, and the
revision and amendment loops.

**Adopting a change:** it must lower mean cost on every fixture, with DoD pass rate, retries and
revisions no worse than the baseline beyond the noise floor. Use two or three repeats per
configuration. Change one thing at a time. Test a capable model at lower effort before changing
the model.

**Record rejected experiments.** The November ones are in `docs/adr/README.md`, "Measured and not
adopted".

## Closed

| Source | Closed items |
| --- | --- |
| PDF, implementation | I1–I11, I13–I16 |
| PDF, architecture | 1, 3–8 and 10. 2 is done except that the planner still gets pasted milestone text (L10 in the issues file); 9 has its drift check, and the rest is item 11 |
| PDF, experiments | X3, X4, X5 and X9 were run. X1, X2, X6, X7 and X8 were adopted with no recorded comparison |
| Code review | Findings 1–9 |
| 2026-10-22 benchmark | Decomposer at medium, supervisor on Sonnet, `worker-lite` on Haiku |
| Single-vs-pipeline benchmark | The `mid` comparison |
