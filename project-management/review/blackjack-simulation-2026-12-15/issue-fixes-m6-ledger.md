# issue-fixes-m6 — Ledger

Single source of truth for execution state. Sections are owned by different agents —
the planner seeds Plan + Phases; the decomposer fills Steps per phase; the supervisor
updates Steps and appends Revisions.

## Plan
- plan-name: issue-fixes-m6
- current-phase: done
- working-branch: milestone/6-ui-behaviour
- starting-commit: 2f88d5fb618d9996d4874e0766db39ca35bfac70
- default-branch: main
- artifacts-dir: docs/

## Phases
| Phase | Status  | Notes |
|------:|---------|-------|
| 1     | complete | 22 automated DoD items PASS; manual behaviour check CONFIRMED by owner 2026-12-14 |

## Steps
| id | phase | status | files | commit | tokens | tool_uses | wall_s | retries |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 01 | 1 | done | docs/issue-fixes-m6-01-report.md, src/hooks/use-local-storage.test.tsx, src/hooks/use-local-storage.ts, src/lib/settings.test.ts, src/lib/settings.ts | 07a1cf4e12d5 | n/a | n/a | n/a | 0 |
| 02 | 1 | done | docs/issue-fixes-m6-02-report.md, src/components/TrueCountWinRates.test.tsx, src/components/TrueCountWinRates.tsx | a4c31dfc787e | n/a | n/a | n/a | 0 |
| 03 | 1 | done | docs/issue-fixes-m6-03-report.md, index.html, src/theme.test.ts, src/theme.ts | 12723e40e946 | n/a | n/a | n/a | 0 |
| 04 | 1 | done | docs/issue-fixes-m6-04-report.md, src/components/RuleConfiguration.test.tsx, src/components/RuleConfiguration.tsx | fb0914d2f4c4 | n/a | n/a | n/a | 0 |
| 05 | 1 | done | docs/issue-fixes-m6-05-report.md, src/components/SimulationConfiguration.test.tsx, src/components/SimulationConfiguration.tsx | ee00695c8be6 | n/a | n/a | n/a | 0 |
| 06 | 1 | done | docs/issue-fixes-m6-06-report.md, src/ErrorFallback.test.tsx, src/ErrorFallback.tsx | aebe3812a9f3 | n/a | n/a | n/a | 0 |
| 07 | 1 | done | docs/issue-fixes-m6-07-report.md, src/components/SimulationResults.test.tsx, src/components/SimulationResults.tsx | 15223d0442bd | n/a | n/a | n/a | 0 |
| 08 | 1 | done | docs/issue-fixes-m6-08-report.md, src/App.run.test.tsx, src/App.tsx | 803a6c674c5f | n/a | n/a | n/a | 0 |
| 09 | 1 | done | DEVELOPMENT.md, README.md, docs/DESIGN.md, docs/issue-fixes-m6-09-report.md | cf1944de5faf | n/a | n/a | n/a | 0 |
| 10 | 1 | done | docs/ISSUES.md, docs/issue-fixes-m6-10-report.md | 6986396c5526 | n/a | n/a | n/a | 0 |

### Phase 1 notes
- Bootstrap: run `pnpm install --frozen-lockfile` in every worktree before launch (acceptances run tsc, eslint, vitest).
- Graph / waves: W1 = 01 (settings.ts + useLocalStorage sanitize), 02 (TrueCountWinRates), 03 (theme/index.html, lite, apply), 04 (RuleConfiguration relabel + disabled), 07 (SimulationResults prop type + tests), 10 (ISSUES.md, lite, sed) in parallel. W2 = 05 (SimulationConfiguration; deps 01), 06 (ErrorFallback, lite, apply; deps 01). W3 = 08 (App.tsx + App.run.test.tsx; deps 01, 04, 05). W4 = 09 (README/DEVELOPMENT/DESIGN; deps all code steps 01-08).
- Couplings: 08 passes `disabled` to RuleConfiguration/SimulationConfiguration (needs 04, 05 for tsc) and uses settings.ts (01). 07 needs no dependency: SimulationConfig is assignable to the old `unknown` prop and vice versa for App. 09 prose describes code from 01-08 (roadmap: docs after code).
- Pinned hashes: 10 expects docs/ISSUES.md md5 072c6ea524461254f3c9b27afb9357ec before, 63566c1dd99c192f1e0671225dba149e after `sed -i '63,106d;160d'` (124 lines). 09 pins docs/DESIGN.md content before `## UI` at md5 ef7c838257acdeac2c45df7a8f804e94. No other step touches those files.
- 03 and 06 apply blocks were dry-run and trial-applied in a scratch worktree (06 with a stub settings.ts): acceptance outputs matched.
- Full `pnpm test` and `pnpm run build` run only at the phase DoD; step acceptances run tsc, lint and the affected vitest files.
- Emergent contracts: src/lib/settings.ts exports RULES_STORAGE_KEY, SIMULATION_CONFIG_STORAGE_KEY, MIN_SHOE_COUNT, MAX_SHOE_COUNT, RunSettings, clampShoeCount, sanitizeRules, sanitizeSimulationConfig; `useLocalStorage(key, default, sanitize?)`; `disabled?: boolean` on RuleConfiguration and SimulationConfiguration; App state `finalResult: { stats, settings: RunSettings } | null`; new tests src/lib/settings.test.ts, src/hooks/use-local-storage.test.tsx, src/components/TrueCountWinRates.test.tsx, src/theme.test.ts.
- manual DoD "behaviour check" (shoe-count field accepts 5000; Strategy Used/export keep completed-run rules after rule toggle; `{}` simulation-config loads default shoe count): CONFIRMED by the owner on 2026-12-14.

## Revisions
