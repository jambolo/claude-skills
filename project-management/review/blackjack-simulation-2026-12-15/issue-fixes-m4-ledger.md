# issue-fixes-m4 — Ledger

Single source of truth for execution state. Sections are owned by different agents —
the planner seeds Plan + Phases; the decomposer fills Steps per phase; the supervisor
updates Steps and appends Revisions.

## Plan
- plan-name: issue-fixes-m4
- current-phase: done
- working-branch: milestone/4-run-loop-workers
- starting-commit: 01bd1714ac5e4224e3e5f005bc65f56a5f2af87a
- default-branch: main
- artifacts-dir: docs

## Phases
| Phase | Status  | Notes |
|------:|---------|-------|
| 1     | complete | all 9 steps done, DoD 20/20; milestone DoD 7/7 automated PASS; manual run-behaviour check CONFIRMED by owner 2026-12-14 |

## Steps
| id | phase | status | files | commit | tokens | tool_uses | wall_s | retries |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 01 | 1 | done | docs/issue-fixes-m4-01-report.md, src/lib/blackjack-engine.test.ts, src/lib/blackjack-engine.ts, src/lib/dealer-logic.ts, src/lib/player-logic.ts | 3050d48aa25e | 22412 | 5 | 52 | 0 |
| 02 | 1 | done | docs/issue-fixes-m4-02-report.md, src/lib/types.ts | 22a3fe0e26b4 | 13669 | 6 | 20 | 0 |
| 03 | 1 | done | docs/issue-fixes-m4-03-report.md, src/lib/monte-carlo.test.ts, src/lib/simulator.test.ts, src/lib/simulator.ts | 7a7742e3f176 | 25390 | 7 | 85 | 0 |
| 04 | 1 | done | docs/issue-fixes-m4-04-report.md, src/lib/worker-task.test.ts, src/lib/worker-task.ts | ef8ac59aa4cd | 16136 | 5 | 35 | 0 |
| 05 | 1 | done | docs/issue-fixes-m4-05-report.md, src/lib/multi-threaded-simulator.test.ts, src/lib/multi-threaded-simulator.ts | f41fdbe4dc4b | 27091 | 6 | 65 | 0 |
| 06 | 1 | done | docs/issue-fixes-m4-06-report.md, src/lib/simulation-worker.ts | 3bf05bd94850 | 12884 | 4 | 44 | 0 |
| 07 | 1 | done | docs/issue-fixes-m4-07-report.md, src/App.run.test.tsx, src/App.test.tsx, src/App.tsx, src/components/PerformanceStats.test.tsx, src/components/PerformanceStats.tsx, src/components/SimulationProgress.test.tsx, src/components/SimulationProgress.tsx | a2ecb5b213c6 | 25312 | 5 | 56 | 0 |
| 08 | 1 | done | CLAUDE.md, DEVELOPMENT.md, README.md, docs/DESIGN.md, docs/issue-fixes-m4-08-report.md | d7e21a1fb057 | 25817 | 6 | 33 | 0 |
| 09 | 1 | done | docs/ISSUES.md, docs/issue-fixes-m4-09-report.md | ebeb3a6dc407 | 12849 | 4 | 12 | 0 |

### Phase 1 notes
- Bootstrap: run `pnpm install --frozen-lockfile` in every worktree before launch (acceptances run tsc, eslint, vitest, vite build).
- Graph / waves: W1 = 01 (Deck), 02 (types, lite, apply), 09 (ISSUES.md) in parallel. W2 = 03 (simulator loop; deps 01). W3 = 04 (worker-task.ts; deps 02,03) and 05 (orchestration; deps 02,03) in parallel. W4 = 06 (simulation-worker.ts thin entry; deps 04,05), 07 (UI; deps 05), 08 (docs; deps 03,04,05) in parallel.
- Coupling: 06 must follow 05 because removing the protocol types from simulation-worker.ts breaks tsc while multi-threaded-simulator.ts still imports from './simulation-worker'. 06 is the first step whose acceptance runs the full `pnpm test` and `pnpm run build`; 03 runs all of src/lib (incl. Monte Carlo, ~20 s).
- 08 writes prose about UI captions/props pinned in the brief contracts but does not depend on 07; if 07's final strings deviate, 08's text goes stale (supervisor: compare at phase DoD).
- 09 acceptance pins docs/ISSUES.md to md5 b7abfb68f1b95d42054ea1035d78b8b5 (231 lines, 22 `### ` headings) computed against the file at 5ac8d82; any other step touching docs/ISSUES.md would break it (none does).
- Emergent contracts: Deck `startRound()`, `onMidRoundReshuffle`; `BlackjackGame.getCompletedShoes()`; `playShoes`; `runSimulation(rules, targetShoes, onProgress?, abortSignal?)`; `runWorkerTask(task, post)` in src/lib/worker-task.ts; `isMultiThreadedSupported()`, `getEffectiveWorkerCount(targetShoes)`; SimulationProgress props `workerCount`, `isMultiThreaded`; PerformanceStats prop `workerCount`; new test files src/lib/worker-task.test.ts, src/lib/multi-threaded-simulator.test.ts, src/components/SimulationProgress.test.tsx, src/App.run.test.tsx.

## Revisions
<!-- supervisor appends: phase | failed step | revision note | outcome -->
<!-- decomposer appends one row per step (id | phase | pending | files | blank...) and a
     "Phase <N> notes" paragraph below the table: dependency graph, couplings, bootstrap
     facts, emergent contracts. step-merge.sh fills status, files, commit, and the cost
     columns tokens | tool_uses | wall_s | retries per step -->
