# issue-fixes-m8 — Ledger

Single source of truth for execution state. Sections are owned by different agents —
the planner seeds Plan + Phases; the decomposer fills Steps per phase; the supervisor
updates Steps and appends Revisions.

## Plan
- plan-name: issue-fixes-m8
- current-phase: done
- working-branch: milestone/8-cleanup-docs
- starting-commit: 3c83a169ecad20dca9d8a1ed3b1559621c18bdf9
- default-branch: origin/main
- artifacts-dir: docs/

## Phases
| Phase | Status  | Notes |
|------:|---------|-------|
| 1     | complete | DOD PASS 26/26; milestone DoD 8/8 automated PASS; manual final browser acceptance (also covers project DoD manual item) CONFIRMED by owner 2026-12-15 |

## Steps
| id | phase | status | files | commit | tokens | tool_uses | wall_s | retries |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 01 | 1 | done | docs/issue-fixes-m8-01-report.md, src/lib/blackjack-engine.test.ts, src/lib/blackjack-engine.ts, src/lib/monte-carlo.test.ts, src/lib/player-logic.ts, src/lib/simulator.test.ts, src/lib/simulator.ts, src/lib/worker-task.ts | 91fa948a66e6 | 21705 | 9 | 130 | 0 |
| 02 | 1 | done | docs/issue-fixes-m8-02-report.md, src/lib/dealer-logic.ts, src/lib/multi-threaded-simulator.test.ts, src/lib/multi-threaded-simulator.ts, src/lib/strategy-loader.ts, src/lib/strategy-registry.test.ts, src/lib/strategy-registry.ts | 2cac96c0cc87 | 20565 | 8 | 94 | 0 |
| 03 | 1 | done | docs/issue-fixes-m8-03-report.md, src/components/SimulationResults.tsx, src/components/TrueCountWinRates.tsx | 0ea5be8567fb | 15171 | 5 | 84 | 0 |
| 04 | 1 | done | docs/issue-fixes-m8-04-report.md, eslint.config.js, tsconfig.json, vite.config.ts | 35288a818b63 | 17117 | 8 | 99 | 0 |
| 05 | 1 | done | DEVELOPMENT.md, docs/issue-fixes-m8-05-report.md | 0dfa46c8c8a1 | 20476 | 7 | 29 | 0 |
| 06 | 1 | done | docs/DESIGN.md, docs/issue-fixes-m8-06-report.md | 8c2d3d558079 | 24005 | 7 | 18 | 0 |
| 07 | 1 | done | CLAUDE.md, docs/issue-fixes-m8-07-report.md | 59d406f4d3b9 | 18052 | 7 | 22 | 0 |
| 08 | 1 | done | docs/ISSUES.md, docs/issue-fixes-m8-08-report.md | 7ddb8b425f68 | 14204 | 8 | 21 | 0 |

### Phase 1 notes
- Graph: all 8 steps have depends_on [] and run in one parallel wave; file scopes pairwise disjoint.
  - 01 BLD-06/BLD-04 game core (simulator, player-logic, worker-task, blackjack-engine + tests incl. monte-carlo.test.ts).
  - 02 BLD-06/BLD-04 dealer-logic, strategy-loader, strategy-registry(+test), multi-threaded-simulator(+test FakeWorker).
  - 03 BLD-04 UI findings (SimulationResults winRate, TrueCountWinRates AvgWinTooltip any).
  - 04 BLD-05/BLD-04/BLD-07 config (tsconfig strict, eslint overrides, vite codeSplitting) — tier lite, apply block; dry-run in a temp worktree: tsc ok, build no warning, 3 vendor chunks, recharts not preloaded.
  - 05 DOC DEVELOPMENT.md; 06 DOC docs/DESIGN.md; 07 DOC README.md + CLAUDE.md (apply drops ", known issues"); 08 docs/ISSUES.md — tier lite (apply creates docs/ISSUES.md.new, action mv over docs/ISSUES.md; md5 608242471603ecf793e2ab1924d15c58).
- Couplings: steps 01-03 lint their own files with the four rules enabled via `eslint --rule '{...}'` (static-components cannot be set on CLI; it reported nothing at base). Repo-wide `pnpm run lint` is only clean after 01-04 all merge — checked by the phase DoD, not by any step. Step 04's acceptance runs `tsc --noEmit` repo-wide under strict (0 errors at base); 01-03 run `tsc --noEmit --strict`.
- Doc steps 05-07 describe the end-of-milestone state from facts projected into their context (deleted symbols, needsNewShoe(penetration), strict, codeSplitting groups) rather than depending on code steps; if a code step is revised in a way that changes those facts, re-check 05-07.
- Bootstrap: fresh worktree needs `pnpm install --frozen-lockfile --prefer-offline` if node_modules/ is missing. Full `pnpm test` ~14 s.
- Step 01 acceptance diffs monte-carlo.test.ts against starting commit 3c83a169ecad20dca9d8a1ed3b1559621c18bdf9 (must be ancestor of the worktree base).

## Revisions
