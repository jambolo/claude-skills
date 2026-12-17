# issue-fixes-m1 — Ledger

Single source of truth for execution state. Sections are owned by different agents —
the planner seeds Plan + Phases; the decomposer fills Steps per phase; the supervisor
updates Steps and appends Revisions.

## Plan
- plan-name: issue-fixes-m1
- current-phase: done
- working-branch: milestone/1-test-harness
- starting-commit: 18db3ae2e59e9919504fbeb2dbaa3e32bb7c05e4
- default-branch: main
- artifacts-dir: docs/

## Phases
| Phase | Status  | Notes |
|------:|---------|-------|
| 1     | complete | DoD 17/17 automated PASS; manual item (hot path: no new per-card/per-rng() allocation vs 18db3ae) CONFIRMED by owner 2026-12-14 |

## Steps
| id | phase | status | files | commit | tokens | tool_uses | wall_s | retries |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| s1 | 1 | done | docs/issue-fixes-m1-s1-report.md, package.json, pnpm-lock.yaml, vitest.config.ts | 3d35108583d2 | 17653 | 10 | 39 | 0 |
| s2 | 1 | done | docs/issue-fixes-m1-s2-report.md, src/lib/blackjack-engine.ts, src/lib/rng.ts, src/lib/simulator.ts | cebb93586a5a | 18656 | 8 | 35 | 0 |
| s3 | 1 | done | DEVELOPMENT.md, docs/ISSUES.md, docs/issue-fixes-m1-s3-report.md | c702a138d504 | 16068 | 6 | 22 | 0 |
| s4 | 1 | done | docs/issue-fixes-m1-s4-report.md, src/lib/blackjack-engine.test.ts, src/lib/rng.test.ts | 1f19ed838ab3 | 17217 | 5 | 36 | 0 |
| s5 | 1 | done | docs/issue-fixes-m1-s5-report.md, src/lib/card-counter.test.ts, src/lib/dealer-logic.test.ts | 368e5b9d2c53 | 18388 | 10 | 59 | 0 |
| s6 | 1 | done | docs/issue-fixes-m1-s6-report.md, src/lib/simulator.test.ts | 0d3bde72ef7e | 17381 | 8 | 44 | 1 |
| s7 | 1 | done | docs/issue-fixes-m1-s7-report.md, src/App.test.tsx | 869b1ea45341 | 15000 | 9 | 47 | 0 |
<!-- decomposer appends one row per step (id | phase | pending | files | blank...) and a
     "Phase <N> notes" paragraph below the table: dependency graph, couplings, bootstrap
     facts, emergent contracts. step-merge.sh fills status, files, commit, and the cost
     columns tokens | tool_uses | wall_s | retries per step -->

### Phase 1 notes
- Graph: wave A = s1 (toolchain), s2 (rng/Deck/BlackjackGame contracts), s3 (docs) in parallel, no deps. Wave B = s5 [s1], s7 [s1], s4 [s1,s2], s6 [s1,s2] in parallel. s5/s7 may launch as soon as s1 merges.
- Scopes pairwise disjoint; only s1 touches package.json/pnpm-lock.yaml.
- Bootstrap: run `pnpm install --frozen-lockfile` in every worktree before launch (wave B needs s1's lockfile installed; acceptances also re-run it).
- Tiers: s1, s2, s7 lite (apply blocks; dry-run CHECKED against 7eddee8). s3, s4, s5, s6 standard. No judgment routes.
- Pre-verified in a scratch worktree (vitest 5.1.2): s1 actions + acceptance, s2 apply + acceptance (tsc 34, lint, build), s7 App smoke renders under jsdom (dom-ok), seeded `{ rng }` vs `{ deck }` first playHand() toEqual.
- s3 acceptance pins md5 of DEVELOPMENT.md outside `## Testing` (before: 3766373c09e4e227e80581ebbedf758a; from `### Debugging the simulation`: 01948aa47130c510d4914009a5181434) and docs/ISSUES.md after BLD-02 removal (50ebd037d607dfd395919ef7125047fa).
- Smoke test pinned to src/App.test.tsx (App verified to render). The brief's StrategyStatus fallback path (src/components/StrategyStatus.test.tsx) would fail the DoD item `git diff --quiet 18db3ae... -- src/components ...` (a committed new file shows in the diff); if App ever stops rendering, that is an amendment, not a fallback.
- Emergent contracts (later phases): `Rng`, `createSeededRng` in src/lib/rng.ts; `Deck(deckCount, rng = Math.random)`, `Deck.loadCards(cards)`; `BlackjackGameOptions { rng?, deck? }`; vitest projects `unit` (node, *.test.ts) / `dom` (jsdom, *.test.tsx).

## Revisions
<!-- supervisor appends: phase | failed step | revision note | outcome -->
