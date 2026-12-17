# jewel-thief-m5 — Ledger

Single source of truth for execution state. Sections are owned by different agents —
the planner seeds Plan + Phases; the decomposer fills Steps per phase; the supervisor
updates Steps and appends Revisions.

## Plan
- plan-name: jewel-thief-m5
- current-phase: done
- working-branch: milestone/5-screens-narration
- starting-commit: 4bec910f6c808e269dd9860e79d1f6e7078628d7
- default-branch: none
- artifacts-dir: docs/

## Phases
| Phase | Status  | Notes |
|------:|---------|-------|
| 1     | complete | milestone DoD manual `game loop`: confirmed by the user 2026-12-06 (via lead-developer) |

## Steps
| id | phase | status | files | commit | tokens | tool_uses | wall_s | retries |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| s01 | 1 | done | docs/jewel-thief-m5-s01-report.md, src/content.test.ts, src/content.ts, src/content/jobs.json, src/content/narration.json, src/content/procedural.json | e4be5bad039b | 22779 | 5 | 60 | 0 |
| s02 | 1 | done | docs/jewel-thief-m5-s02-report.md, src/styles.css | ec47f89782dd | 14098 | 6 | 18 | 0 |
| s03 | 1 | done | docs/jewel-thief-m5-s03-report.md, src/assets/lockup-pearl.svg, src/title-screen.css, src/title-screen.test.ts, src/title-screen.ts | 8ba8ca257359 | 23131 | 11 | 58 | 0 |
| s04 | 1 | done | docs/jewel-thief-m5-s04-report.md, src/job-complete.test.ts, src/job-complete.ts, src/job-intro.test.ts, src/job-intro.ts | 339f88cc5953 | 17561 | 5 | 33 | 0 |
| s05 | 1 | done | docs/jewel-thief-m5-s05-report.md, src/no-way-in.css, src/no-way-in.test.ts, src/no-way-in.ts | 83edda4a2dae | 17320 | 4 | 29 | 0 |
| s06 | 1 | done | docs/jewel-thief-m5-s06-report.md, src/high-scores.css, src/high-scores.test.ts, src/high-scores.ts | 03ac66dd1c28 | 17612 | 7 | 31 | 0 |
| s07 | 1 | done | docs/jewel-thief-m5-s07-report.md, src/settings-screen.css, src/settings-screen.test.ts, src/settings-screen.ts | e5195acf65de | 17542 | 7 | 31 | 0 |
| s08 | 1 | done | docs/jewel-thief-m5-s08-report.md, src/big-chain.css, src/big-chain.test.ts, src/big-chain.ts | 32256b82406d | 15957 | 5 | 25 | 0 |
| s09 | 1 | done | docs/jewel-thief-m5-s09-report.md, src/app-play.test.ts, src/app.test.ts, src/app.ts, src/game-over.test.ts, src/game-over.ts, src/test-support/flow.ts | 5ce427d11926 | 63838 | 21 | 94 | 1 |
| s10 | 1 | done | docs/jewel-thief-m5-s10-report.md, src/app-flow.test.ts | fe5697ed0d89 | 21981 | 7 | 34 | 0 |
| s11 | 1 | done | docs/jewel-thief-m5-s11-report.md, src/app-end.test.ts | 55022e93bee7 | 21555 | 9 | 34 | 0 |

### Phase 1 notes
- Graph: wave 1 = s01..s08 in parallel (pairwise-disjoint scopes). Wave 2 = s09 (depends s01, s03..s08; not s02). Wave 3 = s10, s11 in parallel (both depend s09).
- Routes/tiers: all mechanical. s02 lite (whole work in apply block; dry-run md5 of result 418c0fcdae1e492ad446da4d494dff6d, 276 lines). s09 has an apply block creating src/test-support/flow.ts (dry-run md5 cc3c8c75a8bce0de9bb0ec97dec8b8d9); rest of s09 is spec-level.
- Bootstrap (every worktree, before launch): `pnpm install --frozen-lockfile`.
- Emergent contracts (pinned in step files; later work must honor): screens are pure renderers receiving narration via params (no screen imports src/content.ts); every screen section carries data-screen = title | jobIntro | jobComplete | noWayIn | highScores | settings; game screen stays section.jt-game. Exports: titleScreen/TitleParams/TITLE_LINE_MS (src/title-screen.ts), jobIntroScreen/JobIntroParams, jobCompleteScreen/JobCompleteParams, noWayInScreen/NoWayInParams/formatPlayTime, highScoresScreen/HighScoresParams/formatScoreDate, settingsScreen/SettingsParams (onChange(next: Settings)), showBigChain(board, line, motion)/clearBigChain/BIG_CHAIN_MS (src/big-chain.ts), content.ts jobText/titleLines/jobCompleteLine/noWayInLine/bigChainLine/highScoresEmptyLine. Button data-action names: take-a-job, continue, high-scores, settings, confirm-take-a-job, cancel, start, next-job, title, back. Test helper src/test-support/flow.ts: clickAction, toBoard.
- procedural.json shape pinned: { surnames[], venues[], details[], closers[] }; title = "The <surname> <venue>", intro = "<detail> <closer>".
- Shared CSS classes (s02, src/styles.css): jt-screen, jt-heading, jt-narration, jt-label, jt-number, jt-actions; .jt-notice* removed. Screens reference these names without depending on s02; per-screen CSS lives in its own file imported by the module.
- Coupling: s09 controller awaits record_play_time via a `lastSend` promise captured by the play-clock send closure, then calls snapshot (brief No way in data order).
- Fact correction vs brief fixture table: protocol/fixtures/swap-result.json script.snapshot phase is gameOver (not playing); existing M4 tests already rely on this; steps project the actual value. Descriptive only, no DoD impact.
- Copy voice is subjective: s01 is mechanical against the copy-validation test; voice quality is judged by the project DoD manual item.

## Revisions
