# issue-fixes-m3 — Ledger

Single source of truth for execution state. Sections are owned by different agents —
the planner seeds Plan + Phases; the decomposer fills Steps per phase; the supervisor
updates Steps and appends Revisions.

## Plan
- plan-name: issue-fixes-m3
- current-phase: done
- working-branch: milestone/3-player-decisions
- starting-commit: 0e463f28026c2ade8d3ed17611d8acb02cdb7134
- default-branch: main
- artifacts-dir: docs

## Phases
| Phase | Status  | Notes |
|------:|---------|-------|
| 1     | complete |       |

## Steps
| id | phase | status | files | commit | tokens | tool_uses | wall_s | retries |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| s1 | 1 | done | docs/issue-fixes-m3-s1-report.md, src/lib/blackjack-engine.ts, src/lib/dealer-logic.test.ts, src/lib/dealer-logic.ts, src/lib/player-logic.ts, src/lib/simulator.test.ts, src/lib/simulator.ts, src/lib/types.ts | 56376f854912 | 16345 | 6 | 41 | 0 |
| s2 | 1 | done | docs/issue-fixes-m3-s2-report.md, src/lib/strategy-loader.ts, src/lib/strategy-registry.test.ts, src/lib/strategy-registry.ts | b21cf707ddae | 28822 | 6 | 45 | 0 |
| s3 | 1 | done | CLAUDE.md, DEVELOPMENT.md, docs/ISSUES.md, docs/issue-fixes-m3-s3-report.md | ac2c94f7ff33 | 16335 | 7 | 19 | 0 |
| s4 | 1 | done | docs/DESIGN.md, docs/issue-fixes-m3-s4-report.md | 7ebe09034307 | 19843 | 9 | 28 | 0 |
| s5 | 1 | done | docs/issue-fixes-m3-s5-report.md, src/lib/player-logic.ts | f9679bbfb0a9 | 22568 | 5 | 48 | 0 |
| s6 | 1 | done | docs/issue-fixes-m3-s6-report.md, src/lib/player-logic.test.ts | 3fb343809888 | 19342 | 6 | 43 | 0 |
| s7 | 1 | done | docs/issue-fixes-m3-s7-report.md, src/lib/simulator.test.ts | ff1229d35289 | 14567 | 5 | 22 | 0 |
| s8 | 1 | done | docs/issue-fixes-m3-s8-report.md, src/lib/monte-carlo.test.ts | b1aada8182b4 | 15555 | 6 | 103 | 0 |

### Phase 1 notes
- Graph: wave A = s1, s2, s3, s4 (parallel, pairwise-disjoint scopes). Wave B = s5 (depends_on s1, s2). Wave C = s6, s7, s8 (parallel; s6/s8 depend_on s5, s7 depends_on s1, s5).
- Routes: all mechanical. Tiers: s3 lite (apply block dry-run OK: CLAUDE.md md5 2c9333da6cc8a8a17e2636fae856ca09, DEVELOPMENT.md md5 fda8c9aeef4943003cc4056e6803f868; ISSUES.md via given awk, md5 0acc21c60f580ad54f414cd1e4ecfd2c / 321 lines / 35 `### ` headings). Others standard.
- Bootstrap: run `pnpm install --frozen-lockfile` in every worktree before launch (acceptances run tsc, eslint, vitest).
- Expected broken intermediate state: after s2 merges and before s5 merges, src/lib/player-logic.ts does not typecheck and every test suite that reaches PlayerLogic fails at runtime (removed shouldSurrender/shouldSplitPair/shouldHit). s2 acceptance tolerates tsc errors only in src/lib/player-logic.ts and runs only strategy-registry.test.ts. Merge s5 before running any full-suite check; s5 acceptance is full tsc + lint + pnpm test.
- Couplings: s1 adds Hand.fromSplit/splitAces + HandCalculator.pairRank + dealer-play loop (SIM-12) + SIM-12 test in simulator.test.ts; s5 consumes them. s7 extends simulator.test.ts after s1 (sequential, same file). s1 edits only createHand in player-logic.ts; s5 rewrites that file afterwards.
- s6/s7/s8 are regression gates for s5: a failing scenario with an honest test is an s5 defect (revise s5), not a test change. s8 Monte Carlo bands/seed/shoe count are fixed by the brief; an out-of-band result is escalated, never retuned.
- s4 (DESIGN.md) documents names pinned by the brief (getPairCode, getTotalCode, resolveAction, validateStrategyFile, pairRank, fromSplit, splitAces, "Unknown strategy key"); text-only coupling, no line numbers or counts.
- Emergent contracts for later milestones: StrategyAction = H|S|P|Dh|Ds|Rh|Rs|Rp (verbatim chart codes); PlayerAction; resolveAction(code, canDouble, canSurrender, canSplit); OptimizedBasicStrategy.getPairCode/getTotalCode throw on missing cells; validateStrategyFile(file, label) runs at registry module load; getStrategyData throws `Unknown strategy key: <key>`.

## Revisions
