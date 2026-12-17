# issue-fixes-m7 — Ledger

Single source of truth for execution state. Sections are owned by different agents —
the planner seeds Plan + Phases; the decomposer fills Steps per phase; the supervisor
updates Steps and appends Revisions.

## Plan
- plan-name: issue-fixes-m7
- current-phase: done
- working-branch: milestone/7-strategy-coverage
- starting-commit: fd07f49794b80d9ebab6d9aeefffd39c28f46df4
- default-branch: main
- artifacts-dir: docs/

## Phases
| Phase | Status  | Notes |
|------:|---------|-------|
| 1     | complete | baseline red at starting-commit (registry imports deleted chart paths); expected. 19 automated DoD items PASS; manual item "strategy status check" CONFIRMED by owner 2026-12-14 (after a first attempt against a stale dev server) |

## Steps
| id | phase | status | files | commit | tokens | tool_uses | wall_s | retries |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 01 | 1 | done | docs/issue-fixes-m7-01-report.md, src/lib/strategy-loader.ts, src/lib/strategy-registry.test.ts, src/lib/strategy-registry.ts | e0c6e9f92cbf | 24906 | 11 | 76 | 0 |
| 02 | 1 | done | docs/issue-fixes-m7-02-report.md, src/lib/strategy-registry.test.ts | 4effc8ba97f8 | 19491 | 5 | 35 | 0 |
| 03 | 1 | done | docs/issue-fixes-m7-03-report.md, src/components/StrategyStatus.test.tsx, src/components/StrategyStatus.tsx | 98ab5dcc9f8f | 15197 | 5 | 31 | 0 |
| 04 | 1 | done | docs/issue-fixes-m7-04-report.md, src/App.run.test.tsx, src/components/SimulationResults.test.tsx | 2c762eec593f | 15401 | 8 | 29 | 0 |
| 05 | 1 | done | DEVELOPMENT.md, README.md, docs/DESIGN.md, docs/issue-fixes-m7-05-report.md | 595fa3d23342 | 19259 | 5 | 25 | 0 |
| 06 | 1 | done | CLAUDE.md, docs/ISSUES.md, docs/issue-fixes-m7-06-report.md | 3d6e813233b2 | 14808 | 6 | 19 | 0 |

### Phase 1 notes
- Graph: wave 1 = 01, 05, 06 (parallel; scopes disjoint). Wave 2 = 02, 03, 04 (each depends_on [01]; parallel; scopes disjoint). 01 gates all code/test work.
- 01 repairs the red baseline (registry + minimal repoint of the 4 imports in strategy-registry.test.ts to 6D_*); 02 then rewrites/extends that test file (sequential on the same file via depends_on).
- Lite: 04 (test name strings), 06 (CLAUDE.md gotcha + ISSUES.md SIM-10 removal); both apply blocks dry-run CHECKED against fd07f49-equivalent tree (72f0d18).
- Bootstrap: worktrees lack node_modules — run `pnpm install --frozen-lockfile` in every worktree before launch.
- Pinned contract (src/lib/strategy-registry.ts exports): `StrategyChart {file, meta, data}`, `STRATEGY_CHARTS`, `selectChart(rules)`, `UI_RULE_COMBINATIONS`, `strategyCacheKey(rules)` (`<deckCount>d-<h17|s17>-<das|ndas>-<ls|ns>`), `getStrategyData`, `getAvailableStrategies` (24 basenames); `BasicStrategyData.summary` in strategy-loader.ts. Import identifiers `D1_*`/`D2_*`/`D6_*`.
- Coupling: 05 documents 01's contract by name (selectChart, UI_RULE_COMBINATIONS, STRATEGY_CHARTS, strategyCacheKey, cache-key format) — no line numbers/counts recorded, so it runs parallel to 01.
- Risks for supervisor: 01 runs `vitest run src/lib` incl. monte-carlo.test.ts on owner charts; failure there -> needs-human with measured H17/S17 edge and blackjack % (brief constraint). Chart validation/coverage failure -> needs-human naming files. App.run.test.tsx (1-deck localStorage case) and simulator/settings tests may shift with new 1/2-deck/NDAS charts — trace any failure to the chart switch.
- StrategyStatus.test.tsx (03) is not in 04's acceptance; full `pnpm test` is left to the phase DoD.
- manual DoD "strategy status check": CONFIRMED by owner on 2026-12-14 (decks 1/2/6 x DAS/H17/late surrender; Active Strategy matched every selected option; first attempt used a stale dev server).

## Revisions
<!-- supervisor appends: phase | failed step | revision note | outcome -->
