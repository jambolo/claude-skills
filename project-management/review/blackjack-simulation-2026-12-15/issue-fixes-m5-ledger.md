# issue-fixes-m5 — Ledger

Single source of truth for execution state. Sections are owned by different agents —
the planner seeds Plan + Phases; the decomposer fills Steps per phase; the supervisor
updates Steps and appends Revisions.

## Plan
- plan-name: issue-fixes-m5
- current-phase: done
- working-branch: milestone/5-statistics-betting
- starting-commit: 13ca9e54d835eef3d957389c293589747e707eb6
- default-branch: main
- artifacts-dir: docs/

## Phases
| Phase | Status  | Notes |
|------:|---------|-------|
| 1     | complete | 29 automated DoD items PASS; manual results check CONFIRMED by owner 2026-12-14 |

## Steps
| id | phase | status | files | commit | tokens | tool_uses | wall_s | retries |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 01 | 1 | done | docs/issue-fixes-m5-01-report.md, src/lib/betting.test.ts, src/lib/betting.ts, src/lib/utils.ts | bdb67c039ea3 | 15208 | 4 | 23 | 0 |
| 02 | 1 | done | docs/issue-fixes-m5-02-report.md, src/lib/card-counter.test.ts, src/lib/card-counter.ts | 745c7d720ed1 | 16518 | 6 | 33 | 0 |
| 03 | 1 | done | docs/issue-fixes-m5-03-report.md, src/lib/multi-threaded-simulator.test.ts, src/lib/multi-threaded-simulator.ts, src/lib/simulator.ts, src/lib/types.ts, src/lib/worker-task.test.ts, src/lib/worker-task.ts | 9d3992bf4c70 | 28198 | 8 | 67 | 0 |
| 04 | 1 | done | docs/issue-fixes-m5-04-report.md, src/lib/multi-threaded-simulator.test.ts, src/lib/simulator.test.ts | 105e1f8c2d1c | 19969 | 8 | 33 | 0 |
| 05 | 1 | done | docs/issue-fixes-m5-05-report.md, src/components/SimulationResults.test.tsx, src/components/SimulationResults.tsx | c83e43349add | 22869 | 5 | 47 | 0 |
| 06 | 1 | done | docs/issue-fixes-m5-06-report.md, src/components/BettingReturns.test.tsx, src/components/BettingReturns.tsx | 6934666555ef | 17946 | 5 | 28 | 0 |
| 07 | 1 | done | docs/issue-fixes-m5-07-report.md, src/components/SimulationProgress.test.tsx, src/components/SimulationProgress.tsx | 1476921236ce | 14579 | 5 | 24 | 0 |
| 08 | 1 | done | CLAUDE.md, DEVELOPMENT.md, README.md, docs/DESIGN.md, docs/issue-fixes-m5-08-report.md | 3922283879d3 | 17153 | 6 | 16 | 0 |
| 09 | 1 | done | docs/ISSUES.md, docs/issue-fixes-m5-09-report.md | 45a3b8f41585 | 13790 | 8 | 31 | 0 |

### Phase 1 notes
- Bootstrap: run `pnpm install --frozen-lockfile` in every worktree before launch (acceptances run tsc, eslint, vitest).
- Graph / waves: W1 = 01 (betting.ts, deletes utils.ts), 02 (card-counter), 08 (docs, lite, apply), 09 (ISSUES.md, lite, sed) in parallel. W2 = 03 (types + simulator + merge + worker-task; deps 01,02) and 06 (BettingReturns; deps 01) in parallel. W3 = 04 (lib tests; deps 03), 05 (SimulationResults; deps 03), 07 (SimulationProgress; deps 03) in parallel.
- Coupling: 03 bundles every file that must compile with the new `sumSquaredNetWin`/`houseEdgeStandardError` fields (types.ts, simulator.ts, multi-threaded-simulator.ts, worker-task.ts, snap() in multi-threaded-simulator.test.ts, FIELDS in worker-task.test.ts). 04 edits multi-threaded-simulator.test.ts again after 03 (sequential, no overlap). 07 depends on 03 only because its test builds a full SimulationStats literal.
- DoD "single bet-size implementation" holds only after 01 and 03 both merge (03 deletes the two remaining copies).
- 08 writes prose pinned to brief contracts (finalizeStats, summarizeBettingReturns, tail labels) without depending on code steps; if 03/06 deviate, 08's text goes stale (supervisor: compare at phase DoD). 08 acceptance pins md5s of DESIGN.md/README.md/DEVELOPMENT.md/CLAUDE.md computed against HEAD 990eb63; 09 pins docs/ISSUES.md md5 072c6ea524461254f3c9b27afb9357ec (169 lines, 13 `### `). No other step touches those files.
- Full `pnpm test` and `pnpm run build` run only at the phase DoD; step acceptances run tsc, lint, and the affected vitest files (02 and 03 run all of src/lib incl. Monte Carlo).
- Emergent contracts: `calculateBetSize`, `summarizeBettingReturns`, `BettingColumn`, `BettingSummary` in src/lib/betting.ts; `finalizeStats(raw: PartialStats): SimulationStats` in src/lib/simulator.ts; `PartialStats.sumSquaredNetWin`; `SimulationStats.houseEdgeStandardError`; `HiLoCounter.countCards(readonly Card[])`; new test files src/lib/betting.test.ts, src/components/SimulationResults.test.tsx.
- manual DoD item "results check" (pnpm run dev, 100,000 shoes: std dev 1.0-1.3, bet 8 at true count 5+ with aggregated tail columns, legend "1 to 4", consistent net-winnings unit label): CONFIRMED by owner on 2026-12-14.

## Revisions
