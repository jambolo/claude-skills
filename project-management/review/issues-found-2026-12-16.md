# Issues found in the project-management skills (2026-12-16)

D1 to D7 were found while checking the reviews and benchmarks against the current files. L1 to L14
are improvements found in the logs of two real runs. G1 to G9 compare the skills with Anthropic's
current model guidance. None is fixed yet.
Paths are relative to `project-management/`. Versions: lead-developer 3.1.0, planner 5.0.1,
decomposer 5.0.0, supervisor 4.2.0, pipeline-tools 1.5.1.

`check-shared-model.sh`, `selftest.sh` (133 passed) and `compare-skill-versions.sh` all pass, so
none of these is caught by an existing check.

| # | Severity | Where | Defect |
| --- | --- | --- | --- |
| D1 | High | `decomposer/AGENT.md:299-321` | The `apply` template lacks its required markers |
| D2 | Medium | `docs/adr/0016`, `docs/adr/0017`, `docs/adr/README.md` | Accepted ADRs describe scripts that do not exist |
| D3 | Medium | `lead-developer/SKILL.md:308` | Expects phase status `done`; the supervisor writes `complete` |
| D4 | Low | `lead-developer/SKILL.md:94` | Describes a spawn chain that no longer exists |
| D5 | Low | `pipeline-tools/SKILL.md:58, 98-100, 202` | Out-of-date statements about the benchmarks |
| D6 | Low | Shared model, e.g. `decomposer/AGENT.md:80` | Implies the planner's pin was benchmarked |
| D7 | Low | `docs/adr/0011`, line 13 | Cites a review file that has been removed |

## D1. The `apply` template lacks its required markers

The template has blank lines where `@old`, `@new`, `@anchor` and `@text` belong. The text after it
reads "(`` only)" for `append`. None of the four markers appears anywhere in the file. The
installed `~/.claude/agents/decomposer.md` has the same gap.

**Effect.** `step-apply.sh` rejects a block written as the template shows. Reproduced with a
`replace` operation:

```
FAIL: 1 defect(s)
DEFECT 1 f.txt: missing @old, @new
```

The template also says "no blank separator lines", which contradicts its own blank lines. The
real runs did produce working `apply` blocks, so those decomposers found the syntax some other
way. How, and at what cost, is unknown.

**Fix.** Use the form in the header of `pipeline-tools/scripts/step-apply.sh`:

```
- apply: |
    @@ replace <path>
    @old
    <text that occurs exactly once in the file — part of a line, or several lines>
    @new
    <its replacement>
    @@ insert-after <path>
    @anchor
    <one line, or a fragment found in exactly one line of the file>
    @text
    <the lines to insert directly after that line>
    @@ create <path>
    @text
    <the whole new file>
    @@ end
```

Change "(`` only)" to "(`@text` only)". A `selftest.sh` assertion that the decomposer's template
contains all four markers would catch a repeat.

## D2. Accepted ADRs describe scripts that do not exist

ADR 0016 specifies `steps-register.sh`, `phase-ready.sh` and `phase-complete.sh`; only
`phase-ready.sh` exists. ADR 0017 specifies `step-verify.sh --quiet` and `--merge-on-pass`; neither
flag exists. The "Reversed designs" table in `docs/adr/README.md` lists the old behavior as
replaced, but the agents still work that way. `docs/design.md` states the true position. The commits
the ADRs cite are not in this clone.

**Effect.** The ADRs mislead a reader, and the measured savings are not being realized.

**Fix.** Implement them (item 1 in `aggregated-updated-reviews-2026-12-16.md`), or mark in the ADRs
and their index which parts are not in effect.

## D3. Phase status `done` against `complete`

The Evaluate step requires "every Phases row `done`, `current-phase: done`". The supervisor writes
`complete` in the Phases row (`supervisor/AGENT.md:368-370, 400`). The milestone ledgers of both
real runs use `complete`.

**Effect.** Read literally, the check fails for every finished milestone. The real runs passed, so
the lead developer read past it.

**Fix.** Change the line to: every Phases row `complete`, and `current-phase: done`.

## D4. Out-of-date depth budget

The text gives the deepest chain as "supervisor → decomposer → planner (amendment)". The decomposer
has no Agent tool and returns `RESULT: needs-amendment` instead, so the supervisor spawns the
planner.

**Effect.** None at run time. It overstates the nesting by one level.

**Fix.** The deepest chain is supervisor → worker, decomposer or planner: two levels below the main
conversation, within the default limit of three.

## D5. Out-of-date benchmark statements

| Line | Text | Now |
| --- | --- | --- |
| 100 | "The benchmarks never run the planner or the `lead-developer` skill" | `bench-run.sh --mode lead` runs both |
| 58 | The `project` fixture is "interactive only" | `--mode lead` runs it headless, and `--mode single` uses it too |
| 202 | The adopted pipeline "costs about 1.64 USD" on `mid` | Measured on 2026-10-23, before the November changes; not measured since |

## D6. The planner's pin is presented as benchmarked

The Shared model lists the planner, decomposer and supervisor pins and then says "(benchmarked
2026-10-22)". That benchmark varied only the decomposer, supervisor and `worker-lite`. The planner's
effort has never been tested (item 3 in the aggregated file).

**Fix.** Limit the note to the decomposer and supervisor. The sentence is in all three agents
(`planner/AGENT.md:82`, `decomposer/AGENT.md:80`, `supervisor/AGENT.md:82`), so edit and bump all
three together.

## D7. ADR 0011 cites a removed file

It points to `project-management/code-review_2026-10-16.md`, which is no longer in the tree.

**Fix.** Cite `git show 3a67c8b:project-management/code-review_2026-10-16.md`, as the ADR index does
for the earlier run reviews.

## Problems seen in real runs

These are run results, not errors in the text. The ledgers are in this folder.

| Run | Problem | Cause |
| --- | --- | --- |
| jewel-thief m2 | `current-phase` ended at 3 in a two-phase plan, not `done` | The supervisor edits this field by hand; D2's `phase-complete.sh` would set it |
| jewel-thief m2 p1-03 | One retry: the acceptance grep expected one-line struct variants that `cargo fmt` splits | Step defect; item 2 in the aggregated file |
| jewel-thief m2 p2-02 | One retry: the step expected `board` to be an array, but it is `{"rows": ...}` | Step defect |
| jewel-thief m5 s09 | One retry: the worker made two commits | Worker error, caught by verification |
| blackjack m1 s6 | One retry with no recorded reason | Unknown; the Revisions table is empty |
| blackjack m6 | All 10 steps have `n/a` for tokens, tool uses and time, so the cost record is lost | Unknown |

## Improvements found in the run logs

From the ledgers, briefs and project plans of both runs. Step files, roadmaps, worker reports and
agent prompts were not kept, so nothing here comes from them.

### Do these apply to the current skills?

Yes, as far as the evidence shows. Each finding was checked against the current skill text.

- The agents and `lead-developer` were last changed in 262520e (2026-11-27) and installed on this
  machine on 2026-12-01. The runs are dated 2026-12-06 (jewel-thief) and 2026-12-14 to 15
  (blackjack).
- The only later change (795018d, 2026-12-10) touched `pipeline-tools`: `selftest.sh`, its
  `SKILL.md` version, and how `lib.sh` reads benchmark results. It affects none of these findings.
- The ledgers do not record skill versions (L12). `apply` blocks arrived in decomposer 5.0.0, and
  the ledgers mention them in every milestone except jewel-thief m1. For that milestone, or if a run
  used another machine's installation, the version is not confirmed.

### What worked

In 126 steps the ledgers show no decomposer revisions, amendments or merge conflicts, and 4 retries.
The changes below are mostly about cost and time, and should not weaken verification.

### Summary

| # | Value | Where | Finding |
| --- | --- | --- | --- |
| L1 | High | planner, decomposer | One-phase milestones pay for two Opus runs over the same code |
| L2 | High | decomposer | Steps have no minimum size |
| L3 | Medium | planner | Manual checks copied into a phase restart the supervisor |
| L4 | Medium | supervisor | A wrong check or an extra commit reruns the whole step |
| L5 | Medium | supervisor, scripts | A third to a half of supervisor time is not spent waiting for workers |
| L6 | Medium | decomposer, supervisor | Each new worktree probably rebuilds from scratch |
| L7 | Medium | decomposer | No rule on when a step runs the full test suite |
| L8 | Medium | decomposer | No limit on building the solution while decomposing |
| L9 | Medium | planner | The same Definition of Done is written up to three times |
| L10 | Low | lead-developer | Milestone text is pasted into the planner's prompt |
| L11 | Low | lead-developer, planner | Manual checks that could not be done, or failed falsely |
| L12 | Low | planner, lead-developer | Ledger fields: missing, unused or inconsistent |
| L13 | Low | decomposer | Notes written for readers who never see them |
| L14 | Low | supervisor, decomposer | Worktree location is not fixed, so steps carry a workaround |

### L1. One-phase milestones pay for two Opus runs over the same code

**Evidence.** 10 of 13 milestones had one phase: all 8 in blackjack, and m1 and m5 in jewel-thief.
Each still used a planner run and then a decomposer run. Together those took 63% of agent time in
blackjack and 68% in jewel-thief. The briefs run from 2,361 to 4,218 words and already hold step-level
design: exact signatures, test cases, and line-by-line documentation edits.

**Cause in the skills.** The planner is told that anything a worker could need must be in the brief,
and also that naming files to edit means it has "dropped into the decomposer's job". The briefs
follow the first rule.

**Change.** For a one-phase plan, let one Opus run write the brief and the step files. Otherwise,
settle the conflict: the brief holds contracts and constraints, and the decomposer works out the
edits. The first option changes the architecture, so it needs a benchmark and an ADR.

### L2. Steps have no minimum size

**Evidence.**
- No worker run with recorded tokens used fewer than about 12,800, even to delete entries from one
  file.
- 17 of blackjack's 71 steps changed only Markdown files. The 15 with recorded costs used 262,196
  tokens, 24% of the recorded worker tokens. Every milestone from m2 on had at least two such steps.
  One per milestone would have meant 9 fewer runs.
- Blackjack m2 used ten steps (s1 to s10) for similar edits to one component each: 162,977 tokens.

**Cause in the skills.** The sizing rule says only when to split a step, and the decomposer is told
to prefer "more steps ready at once".

**Change.** Add a lower bound: combine small edits of the same kind when they can wait for the same
dependencies. Use one documentation step per phase unless the files are large. Keep each step within
the worker's turn limit.

### L3. Manual checks copied into a phase restart the supervisor

**Evidence.** There were 6 restarts, using 169,097 tokens.

| Restarts | Manual item | Tokens |
| --- | --- | --- |
| blackjack m5, m6, m7; jewel-thief m4 | Already in the project plan's milestone checks | 112,517 |
| blackjack m1; jewel-thief m3 | Added by the planner | 56,580 |

Four other milestones had a manual item in the project plan and no restart: blackjack m2, m4 and m8,
and jewel-thief m5. The lead developer asked the user at Evaluate, as designed. The blackjack m1 item
asked the owner whether a code path allocates memory, which an agent could have checked.

**Change.** Tell the planner to leave the milestone's manual items out of phase `dod` blocks, because
the lead developer handles them at Evaluate. It should add a manual item to a phase only when later
phases depend on the answer, and only for something a person must judge. This avoids most restarts
without the ledger-ownership change in item 9 of the aggregated file.

### L4. A wrong check or an extra commit reruns the whole step

**Evidence.**
- jewel-thief m2 p1-03: the Revisions row says "work itself correct"; only the acceptance grep was
  wrong. The step was still retried.
- jewel-thief m5 s09: retried because the worker made two commits. Its row shows 63,838 tokens, the
  highest in either run; the other ten steps in that milestone used 14,098 to 23,131.

**Cause in the skills.** Decide option (b) corrects the step file and then retries "as in (a)", which
discards the worktree. Option (a) does the same for any worker-level miss.

**Change.**
- When only the check was wrong, run `step-verify.sh` again on the existing worktree, with `--step`
  pointing at the corrected file in the main tree. Retry only if that fails.
- When the only failure is the number of commits, squash them
  (`git reset --soft <BASE>`, then one commit) and verify again.

Both were tested on the `smoke` fixture with the current scripts: verification went from FAIL to
PASS, and `step-merge.sh` merged the result. The squash is a supervisor edit to a worker's commit, so
ADR 0005 should record it.

### L5. A third to a half of supervisor time is not spent waiting for workers

**Evidence.** The longest chain of worker times was compared with the supervisor's total time, using
the waves in the phase notes.

| Run | Supervisor time | Longest worker chain | Remainder |
| --- | --- | --- | --- |
| blackjack (7 phases; m6 has no step times) | 2,795 s | 1,337 s (48%) | 1,458 s |
| jewel-thief (8 phases) | 2,382 s | 1,603 s (67%) | 779 s |

The remainder covers installing dependencies in each worktree, re-running every acceptance check, the
phase checks, and the supervisor's own turns. The logs do not split it further.

**Change.** Implement ADR 0017 (D2) to remove a turn per step. Have the scripts print how long
bootstrap, verification and the phase checks take, so the rest can be targeted. Skip the bootstrap for
steps that do not need it: documentation-only steps had it too, because the rule is to run it in every
worktree.

### L6. Each new worktree probably rebuilds from scratch

**Evidence.** In jewel-thief m3, five steps that compile the Tauri crate took 145 to 212 s each. The
eight steps of m1, which compile only the core crate, took 27 to 56 s. The m1 notes suggested a shared
`CARGO_TARGET_DIR`; the m3 notes did not. That the time went on cold builds is an inference.

**Change.** Ask the decomposer to name a build cache in its bootstrap notes when the project compiles
slowly, such as a shared `CARGO_TARGET_DIR`. Cargo locks a shared directory, so parallel builds would
wait for each other. Measure it before making it a rule.

### L7. No rule on when a step runs the full test suite

**Evidence.** In blackjack m2, ten parallel steps each ran the whole `pnpm test`, and the phase checks
ran it again. One of them, s3, took 357 s; the other nine took 44 to 48 s. The cause of that outlier is
unknown. From m5 on, the notes say full tests run only at the phase checks, with no recorded loss.

**Change.** Add the later practice to the decomposer's acceptance note: a step runs the type check,
lint and the tests its change can break, and the phase checks run the full suite.

### L8. No limit on building the solution while decomposing

**Evidence.** The decomposer took 31% of agent time in blackjack and 44% in jewel-thief. Its notes
describe work beyond checking commands:
- blackjack m1: steps s1 and s2 and the smoke test run in a scratch worktree.
- blackjack m2: a new test "validated end to end", passing after the fix and failing before it.
- blackjack m8: the configuration step run in a temporary worktree, with type check and build.
- jewel-thief m3: a game-over scenario probed across 300 seeds.

**Trade-off.** This may be why so few steps failed.

**Change.** Limit trial runs to `apply` blocks and to facts that a check depends on. Do not write a
worker's code to prove that a step is possible. Benchmark it, and reject it if retries rise.

### L9. The same Definition of Done is written up to three times

**Evidence.** All 99 milestone commands in the two project plans appear again, word for word, in the
briefs, which hold 234 commands in total. In five blackjack milestones (m1, m4, m5, m6, m8) the
phase's item count equals the brief's, so the roadmap probably repeats the list again. Under
`lead-developer`, no stage runs the brief's copy: the supervisor runs the phase's, and the lead
developer runs the project plan's.

**Change.** In a one-phase plan, keep the list in the roadmap phase and have the brief point to it.
`bench-run.sh` judges plan fixtures by the brief's block, so the fixtures must keep theirs.

### L10. Milestone text is pasted into the planner's prompt

**Evidence.** The skill puts "the milestone's full section from the project plan" in the planner's
prompt. Those sections total 4,763 words in blackjack and 4,403 in jewel-thief, and the lead developer
writes them out again at its own model's output price.

**Change.** Pass the plan's path and the milestone heading, and let the planner read that section. The
October review proposed this (architecture 2).

### L11. Manual checks that could not be done, or failed falsely

**Evidence.**
- jewel-thief m4 asked the user to confirm reduced motion. The user could not check it, and the
  settings screen that makes it easy to test came in m5.
- blackjack m7's check was first reported as failing because the user's dev server was stale. The lead
  developer investigated before the user confirmed it.

**Change.** Have the lead developer write manual items that can be done with what exists at that
milestone, including any setup. When it asks for a check, it should say which branch to run and to
restart any running server.

### L12. Ledger fields: missing, unused or inconsistent

| Field | Evidence | Change |
| --- | --- | --- |
| Skill versions | Not recorded, so a log cannot be tied to the version that produced it | Planner and lead developer record the installed versions when seeding |
| Project plan path | jewel-thief's plan is `docs/PLAN.md`, not `<project-name>-project-plan.md`. Its ledger gained two hand-added fields so that `dod-run.sh` would get the right file | Add a `project-plan` field and use it in the `dod-run.sh` calls |
| `default-branch` | Holds `main`, `origin/main`, `master`, `origin/master` and `none`, varying within one project. No script reads it | Remove it, or define its format |
| `artifacts-dir` | Both `docs` and `docs/` | Define one form |
| Retry reason | blackjack m1 s6 has a retry and no reason | Have the supervisor record a reason for every retry, not only for corrections and revisions |

### L13. Notes written for readers who never see them

**Evidence.** Four ledgers end with contracts meant for later phases or milestones that could not read
them: blackjack m1 and m3, and jewel-thief m4 and m5. No later phase existed in those plans, and the
planner is told never to open another plan's ledger. The supervisor still loads the notes.

**Change.** Have the decomposer write contracts only when a later phase of the same plan needs them.

### L14. Worktree location is not fixed, so steps carry a workaround

**Evidence.** jewel-thief takes its Rust line width from `/home/john/projects/rustfmt.toml`, outside
the repository. The decomposers did not know where worktrees would be, so in m1 to m3 the Rust steps
passed `--config max_width=132`. The supervisor's own example, `../worktrees`, would have inherited
the file.

**Change.** Make the sibling directory `../worktrees` the rule, and state it in the Shared model so the
decomposer can rely on it.

## Fit with Anthropic's current model guidance

Checked on 2026-12-16 against the live prompting guides for Opus 5.5, Sonnet 5.5, Haiku 5.5 and
Fable 5.2, and the Claude Code subagent, skill, environment-variable and best-practice docs. Nothing
was benchmarked for this section. The last prompt audit of these skills was bc9f869 (2026-09-17),
before the October and November rewrites.

### Summary

| # | Value | Where | Finding |
| --- | --- | --- | --- |
| G1 | High | pipeline-tools | `--driver-effort` overrides every agent's effort pin |
| G2 | High | planner, supervisor | Two effort pins are above the recommended start and untested |
| G3 | Medium | lead-developer, ADR 0012 | Foreground launches are not available in interactive sessions |
| G4 | Medium | supervisor, pipeline-tools | A model is launched for steps a script could do |
| G5 | Medium | lead-developer | Delegation is justified by context size |
| G6 | Medium | lead-developer, supervisor | An early stop is treated as a failure |
| G7 | Medium | lead-developer, pipeline-tools | Descriptions are not listed, and compaction may cut the skill |
| G8 | Low | decomposer | Prose is used to steer thinking |
| G9 | Low | all | Capitals used for emphasis |

Current models also follow text more literally, so contradictory instructions cost more. The main
case is the planner's "anything a worker could need must be here" against its rule on naming files
(L1).

### G1. `--driver-effort` overrides every agent's effort pin

**Evidence.** `bench-run.sh` sets `CLAUDE_CODE_EFFORT_LEVEL` for the run. The subagent docs say that
variable takes precedence over the `effort` field in an agent definition. In `lead` or `supervise`
mode the option would therefore change every agent, not only the driver. This comes from the docs and
the script; it was not run.

**Past results.** Not affected. In both result files, only `single` runs used the option.

**Change.** Pass `claude --effort <level>` instead, which an agent's own `effort` overrides. Update the
option's help text, the two mentions in `pipeline-tools/SKILL.md`, and the `selftest.sh` check that
expects the variable.

### G2. Two effort pins are above the recommended start and untested

| Agent | Pin | Recommended start | Status |
| --- | --- | --- | --- |
| planner | opus / high | `medium` | Never benchmarked (item 3 in the aggregated file) |
| decomposer | opus / medium | `medium` | Matches; benchmarked |
| supervisor | sonnet / high | `medium` for well-specified agentic work, `high` for harder or longer | `medium` was tested only with the supervisor on Opus (X3) |
| worker | sonnet / medium | `medium` | Matches |
| worker-lite | haiku / medium | `medium` | Matches |

The October benchmarks ran on the 5.5 models, so their results still apply.

**Change.** Benchmark `planner.effort=medium` and `supervisor.effort=medium`, and change a pin only on
the result.

### G3. Foreground launches are not available in interactive sessions

**Evidence.** `lead-developer` and ADR 0012 require `run_in_background: false`. In interactive sessions,
Claude Code's fork mode is on by default, and while it is on, subagents started from the main
conversation run in the background. The Agent tool in the session that made this review (2.1.345) has
no such parameter. The skill then says to omit it, but not what to do instead.

**Change.** Say that a launch may run in the background, and that the lead developer must wait for the
completion notice before the next step. Keep the parameter where the tool lists it: under `claude -p`,
a spawning agent waits only for foreground children. Update ADR 0012 and the harness assumptions in
`docs/design.md`.

### G4. A model is launched for steps a script could do

**Evidence.** A step whose whole work is its `apply` block still goes to `worker-lite`, which runs
`step-apply.sh`, runs the check, writes a report and commits. The inputs fully determine the result.
Anthropic's audit guide says to move such calls into code. How many steps in the two runs were of this
kind is unknown, because the ledgers do not record `tier`.

**Change.** Add a script that applies, checks, writes the report and commits, and have the supervisor
run it for these steps. `step-verify.sh` still checks the result. D2 covers other scripted work that is
accepted but not implemented.

### G5. Delegation is justified by context size

**Evidence.** `lead-developer` runs each stage as a subagent because its own context "must stay small
enough to drive many milestones". Claude Code's best practices now list protecting the context window,
and delegating for a better answer, as outdated reasons. Parallel work, independent review and cheaper
models are still good ones.

**Change.** State the reasons that still hold. This also supports L1 and item 6 in the aggregated file.

### G6. An early stop is treated as a failure

**Evidence.** The Opus 5.5 guide says the model can end a long unattended turn with a status report
while work remains. The pipeline reads a missing `RESULT:` line as `failed`, and the lead developer then
stops the run. Neither run's ledgers record this happening.

**Change.** When the `RESULT:` line is missing, resume the same agent once with `SendMessage`, naming
what is missing, and fail only if that does not work. The supervisor's `tools` list lacks
`SendMessage`, so it would need adding for the agents it starts.

### G7. Descriptions are not listed, and compaction may cut the skill

**Evidence.**
- In the session that made this review, `lead-developer` and `pipeline-tools` appeared in the skill
  list by name only, so Claude could not match a request to them by description. The probable cause is
  the list's size budget, which drops the descriptions of the least-used skills first.
- After compaction, Claude Code keeps only the first 5,000 tokens of a skill. `lead-developer` is
  18,293 characters, roughly that size (an estimate, not a count), and its Merge steps are near the end.

**Change.** Shorten the two descriptions, or raise `skillListingBudgetFraction` in the user's settings.
Shorten `lead-developer`, or tell it to reload the skill after compaction.

### G8. Prose is used to steer thinking

The decomposer's "Writing the files" paragraph tells it what to settle "while reasoning" and not to
draft there. The guides recommend lowering effort instead, which is more reliable. The paragraph dates
from bc9f869, before the decomposer moved to `medium`. Test removing it.

### G9. Capitals used for emphasis

About eight instructions in the skill and agent bodies use `ONLY`, `NEVER`, `MUST` or `NOT`. Plain
wording is now preferred, because emphasis can make a model over-apply a rule. Change these when the
files are next edited.

### Already in line

- Script checks and Definition of Done runs are the kind of verification the guides say to keep.
- The worker's scope limit counters Sonnet 5.5's habit of adding unrequested tests and documents, and
  its required acceptance run counters skipped checks.
- There are no "think hard" lines and no requests to write out reasoning.
- Prohibitions that give a reason should stay.
