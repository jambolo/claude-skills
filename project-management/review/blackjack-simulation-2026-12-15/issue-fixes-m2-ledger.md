# issue-fixes-m2 — Ledger

Single source of truth for execution state. Sections are owned by different agents —
the planner seeds Plan + Phases; the decomposer fills Steps per phase; the supervisor
updates Steps and appends Revisions.

## Plan
- plan-name: issue-fixes-m2
- current-phase: done
- working-branch: milestone/2-type-safety-ci
- starting-commit: a215ece83fed21c32184c95644b78ed18f29982f
- default-branch: main
- artifacts-dir: docs

## Phases
| Phase | Status  | Notes |
|------:|---------|-------|
| 1     | complete | Milestone DoD 11/11 automated PASS; manual visual check CONFIRMED by owner 2026-12-14 |

## Steps
| id | phase | status | files | commit | tokens | tool_uses | wall_s | retries |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| s1 | 1 | done | docs/issue-fixes-m2-s1-report.md, src/App.tsx | 85d2eaa00456 | 13936 | 5 | 48 | 0 |
| s2 | 1 | done | docs/issue-fixes-m2-s2-report.md, src/ErrorFallback.test.tsx, src/ErrorFallback.tsx | 621577172603 | 16620 | 5 | 47 | 0 |
| s3 | 1 | done | docs/issue-fixes-m2-s3-report.md, src/components/BettingReturns.test.tsx, src/components/BettingReturns.tsx | 2f40e161e085 | 24348 | 9 | 357 | 0 |
| s4 | 1 | done | docs/issue-fixes-m2-s4-report.md, src/components/PerformanceStats.test.tsx, src/components/PerformanceStats.tsx | 5d065f5857ca | 15350 | 5 | 48 | 0 |
| s5 | 1 | done | docs/issue-fixes-m2-s5-report.md, src/components/RuleConfiguration.test.tsx, src/components/RuleConfiguration.tsx | 5e92b9b17216 | 15691 | 5 | 48 | 0 |
| s6 | 1 | done | docs/issue-fixes-m2-s6-report.md, src/components/SimulationConfiguration.test.tsx, src/components/SimulationConfiguration.tsx | 52943e88a787 | 16795 | 5 | 44 | 0 |
| s7 | 1 | done | docs/issue-fixes-m2-s7-report.md, src/components/SimulationProgress.tsx | 9e2f271f346b | 16039 | 5 | 45 | 0 |
| s8 | 1 | done | docs/issue-fixes-m2-s8-report.md, src/components/SimulationResults.tsx | 357d1ddec00d | 14975 | 5 | 45 | 0 |
| s9 | 1 | done | docs/issue-fixes-m2-s9-report.md, src/components/StrategyStatus.tsx | d074d096da50 | 14231 | 5 | 44 | 0 |
| s10 | 1 | done | docs/issue-fixes-m2-s10-report.md, src/components/TrueCountWinRates.tsx | 6283dda08588 | 14992 | 5 | 46 | 0 |
| s11 | 1 | done | docs/issue-fixes-m2-s11-report.md, package.json | 7fa16c65b998 | 15723 | 9 | 40 | 0 |
| s12 | 1 | done | .github/workflows/ci.yml, docs/issue-fixes-m2-s12-report.md | 27e3924d2f4f | 15099 | 6 | 19 | 0 |
| s13 | 1 | done | CLAUDE.md, DEVELOPMENT.md, docs/issue-fixes-m2-s13-report.md | 770d9b7f5020 | 15007 | 6 | 17 | 0 |
| s14 | 1 | done | docs/ISSUES.md, docs/issue-fixes-m2-s14-report.md | 3320db03501f | 14530 | 5 | 17 | 0 |

### Phase 1 notes
- Graph: wave A = s1-s10, s12, s13, s14 (13 parallel, pairwise-disjoint scopes). Wave B = s11 (depends_on s1-s10: `pnpm run typecheck`/`build` pass only once every src tsc error is fixed).
- Routes: all mechanical. Tiers: s11, s12, s13, s14 lite (s11-s13 apply blocks dry-run OK; s14 runs a given awk/sed command, checked by md5 9b5a7554737f8060f9cd13009e1c886d / 393 lines). s1-s10 standard.
- Bootstrap: run `pnpm install --frozen-lockfile` in every worktree before launch (acceptances run tsc, eslint, vitest, vite build).
- Source-step acceptances (s1-s10) check per-file: zero UI-01/UI-02 grep sites, unchanged count of style tokens (props moved, not dropped), no style=/styled(, zero tsc errors for that file (other files' errors expected until merged), eslint, full `pnpm test`.
- Tests: s2 ErrorFallback.test.tsx (UI-04 + UI-02), s3 BettingReturns.test.tsx (display block, text.secondary, success/error ternary), s4 PerformanceStats.test.tsx (h6 fontWeight 700), s5 RuleConfiguration.test.tsx (Stack space-between/center), s6 SimulationConfiguration.test.tsx (UI-03 attrs). Pre-fix jsdom values verified by probe: caption display `inline`, h5 color `rgba(0, 0, 0, 0.87)`, header Stack justify/align `normal`, h6 weight `600`, body2 color `rgba(0, 0, 0, 0.87)` — all differ from post-fix targets. s6 test validated end to end (pass post-fix, fail pre-fix).
- Couplings: s13 (DEVELOPMENT.md) documents `pnpm run typecheck` and ci.yml created by s11/s12; text-only, no line/count coupling. s14 is independent of all.
- Merge order: none required within wave A.

## Revisions
