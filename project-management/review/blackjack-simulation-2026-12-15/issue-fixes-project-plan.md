# issue-fixes — Project Plan

## Overview

- Goal: close every issue in `docs/ISSUES.md` (56 entries: SIM-01..17, WRK-01..06, UI-01..14, BLD-01..07, PERF-01..05, DOC-01..02) in the Blackjack Simulator.
- Why: the simulator understates house edge by about 0.25 pp at default rules, plays several chart cells wrong, has UI regressions from MUI 9.6, and has no tests, type gate or CI.
- Target: browser-only static app. Vite 8 + React 19 + TypeScript 6 + MUI 9 + Recharts 3. Package manager pnpm 10. Simulation runs in Web Workers.
- Users: the repo owner; results are read as house-edge and card-counting estimates.
- Source of truth for issue detail: `docs/ISSUES.md` (IDs, evidence, `where`, `fix`, `test`, `deps`, `docs`). Line refs there are against commit `e91c7a0`.
- Issue-to-milestone map:
  - M1: BLD-02
  - M2: UI-01, UI-02, UI-03, UI-04, BLD-01, BLD-03
  - M3: SIM-01, SIM-02, SIM-03, SIM-04, SIM-05, SIM-06, SIM-12, SIM-15, SIM-16
  - M4: SIM-07, SIM-11, SIM-14, SIM-17, WRK-01, WRK-02, WRK-03, WRK-04, WRK-05, WRK-06, PERF-01, PERF-02, PERF-05
  - M5: SIM-08, SIM-09, SIM-13, UI-08, UI-09, UI-10, UI-12, PERF-03, PERF-04
  - M6: UI-05, UI-06, UI-07, UI-11, UI-13, UI-14
  - M7: SIM-10
  - M8: BLD-04, BLD-05, BLD-06, BLD-07, DOC-01, DOC-02

## Architecture

Current layers (unchanged by this project):

- `src/lib/` simulation core, plain TypeScript, no React/DOM: `types.ts`, `blackjack-engine.ts` (`Deck`, `HandCalculator`), `dealer-logic.ts`, `player-logic.ts`, `card-counter.ts` (`HiLoCounter`), `simulator.ts` (`BlackjackGame`, `runSimulation`), `strategy-registry.ts`, `strategy-loader.ts`.
- Worker orchestration: `src/lib/simulation-worker.ts` (worker entry), `src/lib/multi-threaded-simulator.ts` (`MultiThreadedSimulator`, `runSimulationMultiThreaded`).
- UI: `src/App.tsx`, `src/components/*.tsx`, `src/hooks/use-local-storage.ts`, `src/theme.ts`, `src/main.tsx`, `src/ErrorFallback.tsx`.
- Charts: `src/assets/strategies/*.json`.
- Docs: `README.md`, `DEVELOPMENT.md`, `docs/DESIGN.md`, `CLAUDE.md`, `docs/ISSUES.md`.

Target-state changes introduced by this project:

- `Hand` carries split state (`fromSplit`, `splitAces`); natural blackjack only on the original two-card hand.
- Chart action codes (`H`, `S`, `P`, `Dh`, `Ds`, `Rh`, `Rs`, `Rp`) are preserved to decision time and resolved with `{canDouble, canSurrender, canSplit}`. No derived surrender table. Charts are validated at load; failures throw.
- One shared run loop counts completed shoes; used by both the worker and the single-threaded path.
- Worker protocol: discriminated-union message types in `types.ts`; abort rejects with `AbortError`; worker errors reject and surface in the UI; latest-snapshot-per-worker live stats; effective worker count reported to the UI.
- Stats carry a second moment (`sumSquaredNetWin`) and a real standard deviation. One `calculateBetSize` in `src/lib/betting.ts`.
- Chart selection by chart `meta` (deck range, S17/H17, DAS, surrender), 24 charts.
- localStorage values sanitised per key before use.
- Tests colocated as `src/**/*.test.ts` / `*.test.tsx`. CI at `.github/workflows/ci.yml`.

## Techniques

- Vitest for unit and component tests; `@testing-library/react` with jsdom for components. `pnpm test` runs once (non-watch).
- Deterministic simulation in tests: injectable RNG on `Deck` (default `Math.random`), a small seeded PRNG in `src/lib`, and a way to load a fixed card sequence (scripted deck).
- Seeded Monte Carlo regression tests with tolerance bands (see M3).
- Worker orchestration tested without real workers (fake `Worker` or logic factored out of the worker entry).
- MUI styling through `sx` only. `Typography` `color` only with values MUI 9 supports (`primary`, `secondary`, `success`, `error`, `info`, `warning`, `textPrimary`, `textSecondary`, `textDisabled`) or via `sx`.
- GitHub Actions for CI.
- Rolldown output code splitting for vendor chunks.

## Constraints

- pnpm only. No pushing; all work stays local on `develop` and milestone branches.
- New devDependencies allowed: Vitest, jsdom, Testing Library packages, and what CI needs. No new runtime dependencies.
- Before using any library API or config option (Vitest with Vite 8, MUI 9, Rolldown, react-error-boundary 6, GitHub Actions), check current documentation; do not rely on memory.
- `src/lib/` must not import React or touch the DOM.
- No behaviour change outside the issues assigned to the milestone.
- Every fix that is testable gets a regression test in the same milestone. Use the `test:` line of the issue as the minimum assertion set.
- Every milestone gate includes `pnpm run lint`, `pnpm test`, `pnpm run build`; from M2 on also `pnpm exec tsc --noEmit`.
- Docs (DOC-02 rule): each milestone, in the same change, updates `README.md`, `DEVELOPMENT.md`, `docs/DESIGN.md` (including its "Known issues" list) and `CLAUDE.md` "Gotchas" wherever they describe behaviour the milestone changed, and deletes the closed issues' `### <ID>` entries from `docs/ISSUES.md`.
- Code style per `CLAUDE.md` and `DEVELOPMENT.md`: minimal idiomatic code, very brief comments describing what code does, named exports for components, `@/` alias across directories, relative imports within `src/lib/`.
- Per-round hot path (`playHand` and callees): no new allocations or expensive work.
- localStorage keys stay `blackjack-rules` and `simulation-config`.
- Export JSON: additive changes allowed; existing fields keep their names (`trueCountFrequency` stays).
- Do not use or modify `origin/fix/double-and-surrender-default-actions`. Do not merge Dependabot PRs.
- Decisions fixed by the owner:
  - SIM-10: full coverage. Chart JSON contents are supplied by the owner; no agent authors or edits chart cell contents.
  - SIM-13: true count is floored (`Math.floor`).
  - WRK-03: implement live statistics (do not remove the path).
  - UI-13: system font stack; no web font, no Google Fonts request, no font package.
  - UI-14: relabel only; `penetration` field name, values and semantics unchanged.
  - BLD-07: fix by code splitting (not only by raising the warning limit).
  - UI verification: Vitest + Testing Library, plus one manual browser check per UI-affecting milestone.

## Out of scope

- New game rules (insurance, early surrender, 6:5, European no-peek), count-based strategy deviations, composition-dependent strategy.
- Authoring or correcting basic-strategy chart contents.
- Seeded or reproducible runs exposed in the UI (RNG injection is for tests).
- UI redesign, new charts or visualisations, responsive/accessibility work beyond the listed issues.
- Playwright or other browser e2e automation.
- Deployment, `base` path configuration, publishing.
- Renaming or migrating stored settings fields.

## Definition of Done (project)

```dod
# lint clean
cmd: pnpm run lint
expect: exit 0
# typecheck clean
cmd: pnpm exec tsc --noEmit
expect: exit 0
# tests pass
cmd: pnpm test
expect: exit 0
# build succeeds
cmd: pnpm run build
expect: exit 0
# build type-checks
cmd: ! grep -q -- '--noCheck' package.json
expect: exit 0
# no open issue entries remain
cmd: ! grep -q '^### ' docs/ISSUES.md
expect: exit 0
# all 24 strategy charts present
cmd: ls src/assets/strategies/*.json | wc -l
expect: 24
# CI workflow present
cmd: test -f .github/workflows/ci.yml
expect: exit 0
# browser acceptance
manual: Run `pnpm run dev`, simulate 100,000 shoes at default rules (6 decks, H17, DAS, no surrender). Confirm house edge is between 0.52% and 0.76%, standard deviation is between 1.0 and 1.3, live stats update during the run, Stop cancels cleanly, and text weights, colours and header alignment render correctly.
```

## Milestone 1 — Test harness

- slug: test-harness
- objective: add the test infrastructure needed to fix simulation and UI issues with regression tests, without changing app behaviour.
- scope: `package.json`, test configuration, `src/lib/blackjack-engine.ts` (`Deck`), a seeded PRNG module in `src/lib/`, the construction path from `BlackjackGame` to `Deck`, new test files, `DEVELOPMENT.md` Testing section, `docs/ISSUES.md`.
- deliverables:
  - `pnpm test` script running Vitest once (non-watch); jsdom + Testing Library configured for `*.test.tsx`.
  - `Deck` accepts an optional RNG (default `Math.random`) and can be loaded with a fixed card order; `BlackjackGame` can be constructed with either; default behaviour unchanged.
  - Seeded PRNG utility in `src/lib/`.
  - Characterisation tests for currently-correct logic: `HandCalculator` (totals, soft, blackjack, canSplit), `DealerLogic.shouldDealerHit` (S17 and H17), `HiLoCounter` (tags, running count, decks remaining floor), `BlackjackGame.calculateResults` for non-split hands (the Settlement table in `docs/DESIGN.md`), and one component render smoke test.
  - `DEVELOPMENT.md` Testing section updated; `### BLD-02` entry removed from `docs/ISSUES.md`.
- depends-on: nothing
- definition-of-done:
  ```dod
  # tests pass
  cmd: pnpm test
  expect: exit 0
  # lint clean
  cmd: pnpm run lint
  expect: exit 0
  # build succeeds
  cmd: pnpm run build
  expect: exit 0
  # no new type errors (baseline is 34)
  cmd: pnpm exec tsc --noEmit | grep -c 'error TS'
  expect: 34
  # Math.random appears once (default RNG only)
  cmd: grep -c 'Math.random' src/lib/blackjack-engine.ts
  expect: 1
  # BLD-02 closed
  cmd: ! grep -q '^### BLD-02 ' docs/ISSUES.md
  expect: exit 0
  ```
- planner-context: |
    Repo: Vite 8 + React 19 + TypeScript 6 + MUI 9 app, pnpm 10. Read `CLAUDE.md`,
    `DEVELOPMENT.md` and `docs/DESIGN.md` first. Issue detail: `docs/ISSUES.md` entry BLD-02.
    Scope of BLD-02 in this project = infrastructure plus characterisation tests only;
    regression tests for individual bugs are written by the later milestones that fix them.
    Do NOT fix any simulation or UI bug here; tests must pass against current behaviour, so
    characterise only logic that is currently correct (do not assert split-hand, strategy
    lookup, shoe-count, standard-deviation or bet-size behaviour: those are known-wrong).
    `pnpm exec tsc --noEmit` currently fails with exactly 34 errors (all in
    `src/components/*.tsx`, `src/App.tsx`, `src/main.tsx`); test files live under `src/` and
    are type-checked, so they must add zero errors. Tests are colocated: `src/**/*.test.ts`
    and `*.test.tsx`. jsdom has no `Worker`; do not start a simulation in component tests.
    `Math.random` must remain only as the default RNG in `blackjack-engine.ts` (one
    occurrence). Hot path rule: RNG injection must not add per-card allocations.
    Constraints: pnpm only; new devDependencies only (Vitest, jsdom, Testing Library); check
    current Vitest docs for Vite 8 compatibility and config before writing config; `src/lib`
    must not import React or DOM; no pushing. Docs rule: update `DEVELOPMENT.md` Testing
    section (remove "There is no automated test suite yet", document `pnpm test`), and
    delete the `### BLD-02` entry from `docs/ISSUES.md`.

## Milestone 2 — Type safety and CI

- slug: type-safety-ci
- objective: restore UI styling lost under MUI 9.6, make the type check pass and gate the build on it, and add CI.
- scope: `src/App.tsx`, `src/main.tsx`, `src/ErrorFallback.tsx`, `src/components/*.tsx`, `package.json`, `.github/workflows/`, docs.
- deliverables:
  - UI-01: no system props on `Typography`/`Stack`; moved into `sx`.
  - UI-02: no dotted palette paths in `Typography` `color`; replaced by `sx` colour or supported values.
  - UI-03: shoe-count `TextField` passes `min`/`max`/`step` to the `<input>` via `slotProps.htmlInput`.
  - UI-04: `ErrorFallback` typed with `FallbackProps`; non-`Error` values rendered safely.
  - BLD-01: `pnpm run build` type-checks (no `--noCheck`); `typecheck` script added.
  - BLD-03: GitHub Actions workflow running install (frozen lockfile), lint, typecheck, test, build on push and pull request.
  - Component tests asserting restored styles (weight, colour, display, alignment) and input attributes.
  - Docs updated; the six issue entries removed from `docs/ISSUES.md`.
- depends-on: 1
- definition-of-done:
  ```dod
  # typecheck clean
  cmd: pnpm exec tsc --noEmit
  expect: exit 0
  # typecheck script works
  cmd: pnpm run typecheck
  expect: exit 0
  # build no longer skips type checking
  cmd: ! grep -q -- '--noCheck' package.json
  expect: exit 0
  # tests pass
  cmd: pnpm test
  expect: exit 0
  # lint clean
  cmd: pnpm run lint
  expect: exit 0
  # build succeeds
  cmd: pnpm run build
  expect: exit 0
  # no system props on Typography or Stack
  cmd: ! grep -rnE '<(Typography|Stack)[^>]*\b(fontWeight|display|justifyContent|alignItems)=' src
  expect: exit 0
  # no dotted palette paths in Typography color
  cmd: ! grep -rnE '<Typography[^>]*\bcolor=(\{[^}]*)?"[a-z]+\.[a-zA-Z]+"' src
  expect: exit 0
  # no legacy inputProps
  cmd: ! grep -rn 'inputProps=' src/components src/App.tsx
  expect: exit 0
  # CI workflow present
  cmd: test -f .github/workflows/ci.yml
  expect: exit 0
  # issues closed
  cmd: ! grep -qE '^### (UI-01|UI-02|UI-03|UI-04|BLD-01|BLD-03) ' docs/ISSUES.md
  expect: exit 0
  # visual check
  manual: Run `pnpm run dev` and confirm: stat values are bold; secondary text is grey; positive/negative values are green/red; the "Game Rules Configuration" header has the reset button right-aligned; the betting-strategy legend lines are stacked one per line.
  ```
- planner-context: |
    Read `CLAUDE.md`, `DEVELOPMENT.md`. Issue detail with exact file:line lists:
    `docs/ISSUES.md` entries UI-01, UI-02, UI-03, UI-04, BLD-01, BLD-03.
    Facts verified against installed `@mui/material` 9.6.0: `Typography` and `Stack` no
    longer treat `fontWeight`, `display`, `justifyContent`, `alignItems` as style props
    (they become DOM attributes, no CSS); `Typography` `color` only styles palette keys
    (`primary`, `secondary`, `success`, `error`, `info`, `warning`) and `textPrimary`,
    `textSecondary`, `textDisabled`, so `"text.secondary"` / `"success.main"` produce no
    colour and are NOT flagged by `tsc`; `TextField` forwards native input attributes via
    `slotProps.htmlInput`. `FallbackProps.error` is `unknown` in react-error-boundary 6.
    UI-01 has 32 sites, UI-02 has 46 sites; when a line has both a system prop and an
    existing `sx`, merge into one `sx`. Keep JSX opening tags for `Typography`/`Stack` on
    one line where they are today (the DoD greps are single-line).
    Test stack from milestone 1: Vitest + Testing Library + jsdom, tests colocated under
    `src/`. Add component tests that assert computed/inline styles or class-generated
    rules for at least one site per issue, and that the shoe-count `<input>` has
    `min="1"`, `max="100000000"`, `step="1"`.
    BLD-01: build script becomes a type-checking build (for example
    `tsc --noEmit && vite build`); add `"typecheck": "tsc --noEmit"`.
    BLD-03: workflow file must be `.github/workflows/ci.yml`; use pnpm 10 (the
    `packageManager` field pins it); steps: `pnpm install --frozen-lockfile`,
    `pnpm run lint`, `pnpm run typecheck`, `pnpm test`, `pnpm run build`. Check current
    GitHub Actions setup docs for pnpm. The workflow cannot be executed locally; its gate
    is file presence plus YAML validity.
    Constraints: styling through `sx` only; no behaviour change beyond these issues; no new
    runtime dependencies; no pushing. Docs rule: update `DEVELOPMENT.md` (Building and
    Testing sections: build now type-checks; remove the paragraph about leftover MUI/
    error-boundary type errors; mention CI) and `CLAUDE.md` Gotchas (remove the
    `--noCheck` gotcha); delete the six `### <ID>` entries from `docs/ISSUES.md`.

## Milestone 3 — Player decision logic

- slug: player-decisions
- objective: make split handling and chart-action resolution correct so simulated play is true basic strategy for the loaded chart.
- scope: `src/lib/types.ts` (`Hand`), `src/lib/player-logic.ts`, `src/lib/strategy-registry.ts`, `src/lib/strategy-loader.ts`, `src/lib/simulator.ts` (settlement, dealer-play condition), `src/lib/blackjack-engine.ts` (`HandCalculator`), tests, docs.
- deliverables:
  - SIM-01, SIM-02, SIM-03, SIM-04: per-hand split state; split hands never natural; split-ace one-card rule on both hands; re-evaluation after split enables resplit; pair chart consulted before hard-total surrender.
  - SIM-05, SIM-06: `Dh`/`Ds`/`Rh`/`Rs`/`Rp` resolved at decision time; derived surrender table and `canDouble`-as-initial-hand proxy removed.
  - SIM-15: chart validation at load (throws); hard-coded fallback strategy and silent `H` defaults removed.
  - SIM-16: ten-value ranks normalised for pair lookup.
  - SIM-12: dealer does not draw when every live player hand is a natural.
  - Scripted-deck regression tests for every `test:` line of these issues, and a seeded Monte Carlo regression test.
  - Docs updated; the nine issue entries removed from `docs/ISSUES.md`.
- depends-on: 1, 2
- definition-of-done:
  ```dod
  # tests pass
  cmd: pnpm test
  expect: exit 0
  # typecheck clean
  cmd: pnpm exec tsc --noEmit
  expect: exit 0
  # lint clean
  cmd: pnpm run lint
  expect: exit 0
  # build succeeds
  cmd: pnpm run build
  expect: exit 0
  # derived surrender table removed
  cmd: ! grep -rq 'extractSurrenderActions' src
  expect: exit 0
  # hard-coded fallback strategy removed
  cmd: ! grep -rqE 'getHardStrategyFallback|getSoftStrategyFallback' src
  expect: exit 0
  # issues closed
  cmd: ! grep -qE '^### (SIM-01|SIM-02|SIM-03|SIM-04|SIM-05|SIM-06|SIM-12|SIM-15|SIM-16) ' docs/ISSUES.md
  expect: exit 0
  ```
- planner-context: |
    Read `CLAUDE.md`, `DEVELOPMENT.md`, `docs/DESIGN.md` ("Playing a round", "Strategy").
    Issue detail (evidence, locations, fix, test assertions): `docs/ISSUES.md` entries
    SIM-01, SIM-02, SIM-03, SIM-04, SIM-05, SIM-06, SIM-12, SIM-15, SIM-16, and the
    "Fix groups and ordering" section (G-HAND and G-ACTION are one unit of work: fixing
    SIM-03 without SIM-04 makes SIM-04 worse; SIM-12 depends on SIM-01).
    Target design: `Hand` gains `fromSplit` and `splitAces`; `isBlackjack` is true only for
    the original two-card hand. Chart codes `H`, `S`, `P`, `Dh`, `Ds`, `Rh`, `Rs`, `Rp` are
    kept through conversion and resolved at decision time with
    `{canDouble, canSurrender, canSplit}`: `Dh` double|hit, `Ds` double|stand,
    `Rh` surrender|hit, `Rs` surrender|stand, `Rp` surrender|split. Surrender allowed only
    when `!fromSplit`, two cards, `rules.lateSurrender`. For a two-card pair read the pair
    chart first. Split limit stays 3 splits (4 hands). `resplitAces` and
    `hitAfterSplitAces` semantics per README rule table.
    Chart validation (SIM-15): every chart must define hard 5-21, soft 13-21, pairs 2-10
    and A for all 10 upcards with known codes only; the existing synthetic rows for hard 4
    and soft 12 (always hit) may stay as generated rows. Unknown registry key throws.
    Chart selection key is NOT changed here (still H17/S17 x LS/NS; DAS and deck count are
    milestone 7). Do not edit chart JSON contents.
    Test tools from milestone 1: scripted deck and seeded RNG on `Deck`/`BlackjackGame`;
    tests colocated in `src/lib/*.test.ts`.
    Monte Carlo regression (seeded, single-threaded, 6 decks, penetration 2, DAS, no RSA,
    no HSA, no surrender, at least 200,000 shoes): house edge must be within 0.52%..0.76%
    for H17 and 0.31%..0.55% for S17; blackjack outcomes per round within 4.4%..4.7%.
    Measured before any fix: 0.410% / 0.178% and 4.87%; with only SIM-01 + SIM-02 patched:
    0.653% / 0.447%. Bands are sanity bounds, not exact targets. Keep this test's runtime
    reasonable (mark slow if needed but it must run under `pnpm test`).
    Hot path: no new per-round allocations beyond the two boolean fields.
    Constraints: `src/lib` free of React/DOM; no behaviour change outside these issues; no
    pushing; ignore remote branch `origin/fix/double-and-surrender-default-actions`.
    Docs rule: update `docs/DESIGN.md` ("Player decisions", "Loading", "Lookups", and
    remove the matching "Known issues" bullets: split blackjacks, `Ds`, first hand never
    resplits, hit after split aces), `README.md` if it describes changed behaviour; delete
    the nine `### <ID>` entries from `docs/ISSUES.md`.

## Milestone 4 — Run loop and workers

- slug: run-loop-workers
- objective: make runs count shoes correctly, fail and cancel cleanly, report live statistics and the real worker count, and remove per-round overhead in the loop and deck.
- scope: `src/lib/simulator.ts` (run loop, stats accessors), `src/lib/simulation-worker.ts`, `src/lib/multi-threaded-simulator.ts`, `src/lib/blackjack-engine.ts` (`Deck`), `src/lib/types.ts` (worker protocol types), `src/App.tsx`, `src/components/SimulationProgress.tsx`, `src/components/PerformanceStats.tsx`, tests, docs.
- deliverables:
  - SIM-07, SIM-17: one shared loop counting completed shoes; iteration guard removed.
  - SIM-11: shoe exhaustion mid-round handled without throwing. PERF-02: shoe built once, reshuffled in place.
  - SIM-14: `resetStats` removed or made safe.
  - WRK-01: worker errors reject and surface in the UI; single-threaded path only when `Worker` is undefined, and it yields and honours abort.
  - WRK-02: abort rejects with `AbortError`; listener cleanup; pre-aborted signal handled.
  - WRK-03, PERF-05: live statistics from latest snapshot per worker shown during the run.
  - WRK-04: UI shows the effective worker count; multi-threaded flag reflects reality.
  - WRK-05: `targetShoes` validated. WRK-06: typed message union in `types.ts`, `import type` on the main thread.
  - PERF-01: loop condition does not copy stats.
  - Tests for loop counts, abort, error propagation, validation, snapshot aggregation.
  - Docs updated; the thirteen issue entries removed from `docs/ISSUES.md`.
- depends-on: 1, 2, 3
- definition-of-done:
  ```dod
  # tests pass
  cmd: pnpm test
  expect: exit 0
  # typecheck clean
  cmd: pnpm exec tsc --noEmit
  expect: exit 0
  # lint clean
  cmd: pnpm run lint
  expect: exit 0
  # build succeeds
  cmd: pnpm run build
  expect: exit 0
  # iteration guard removed
  cmd: ! grep -rq 'maxIterations' src/lib
  expect: exit 0
  # UI does not read hardware concurrency directly
  cmd: ! grep -rq 'hardwareConcurrency' src/App.tsx src/components
  expect: exit 0
  # issues closed
  cmd: ! grep -qE '^### (SIM-07|SIM-11|SIM-14|SIM-17|WRK-01|WRK-02|WRK-03|WRK-04|WRK-05|WRK-06|PERF-01|PERF-02|PERF-05) ' docs/ISSUES.md
  expect: exit 0
  # run behaviour check
  manual: Run `pnpm run dev`. (1) Simulate 1 shoe at default rules: about 40 hands and 1 shoe reported. (2) Simulate 100,000 shoes: hands, shoes, win rate and net update live during the run and the worker count shown is at most 8. (3) Start a long run, click Stop, then start again: both actions work and no stale results appear.
  ```
- planner-context: |
    Read `CLAUDE.md`, `DEVELOPMENT.md`, `docs/DESIGN.md` ("Running a simulation").
    Issue detail: `docs/ISSUES.md` entries SIM-07, SIM-11, SIM-14, SIM-17, WRK-01, WRK-02,
    WRK-03, WRK-04, WRK-05, WRK-06, PERF-01, PERF-02, PERF-05, and group G-RUN in
    "Fix groups and ordering".
    Owner decisions: WRK-03 is fixed by IMPLEMENTING live stats (latest snapshot per worker,
    replaced not accumulated, summed on the main thread, passed to the progress callback;
    the existing stats grid in `SimulationProgress` then renders). WRK-04: the simulator
    exposes the effective worker count = min(hardwareConcurrency || 4, 8, targetShoes) and
    the UI displays that; `src/App.tsx` and `src/components/` must not reference
    `hardwareConcurrency`.
    Shoe semantics (SIM-07): a shoe is complete when the reshuffle threshold is reached;
    a run of N shoes plays N complete shoes and reports `totalShoes === N`; shoes are split
    across workers as today. `penetration` = decks left undealt at reshuffle (unchanged).
    Deck (SIM-11 + PERF-02): build the card array once, reshuffle in place, deal by index;
    if the shoe empties mid-round, continue from a reshuffle of the cards not in play and
    reset the counter to match; never throw. Keep the injectable RNG and scripted-deck
    support from milestone 1 working.
    Abort (WRK-02): reject with a `DOMException` named `AbortError`; `App` treats it as a
    normal stop and does cleanup in `finally`.
    Errors (WRK-01): no automatic re-run on the main thread; the UI notice shows the error
    message. The no-`Worker` path must yield to the event loop between batches and honour
    the abort signal.
    Testing: jsdom has no `Worker`; test orchestration with a fake `Worker` or by factoring
    logic out of the worker entry. Tools from milestone 1 available.
    Hot path: the per-round loop must not copy the stats object.
    Constraints: `src/lib` free of React/DOM; no behaviour change outside these issues; MUI
    styling through `sx` only; no pushing.
    Docs rule: update `docs/DESIGN.md` ("Starting", "Messages", "Progress", "Merging
    results", "Cancelling", "Deck", and remove "Known issues" bullets: shoe count, no live
    statistics, fallback re-runs everything), `README.md` lines about shoe count range and
    "CPU cores used", `CLAUDE.md` Gotchas if affected; delete the thirteen `### <ID>`
    entries from `docs/ISSUES.md`.

## Milestone 5 — Statistics and betting

- slug: statistics-betting
- objective: make reported statistics and the betting-returns analysis mathematically correct and consistently labelled.
- scope: `src/lib/types.ts` (stats), `src/lib/simulator.ts` (stats update), `src/lib/multi-threaded-simulator.ts` (merge, finalise), `src/lib/card-counter.ts`, new `src/lib/betting.ts`, `src/lib/utils.ts` (deleted), `src/components/SimulationResults.tsx`, `src/components/BettingReturns.tsx`, `src/components/SimulationProgress.tsx`, tests, docs.
- deliverables:
  - SIM-08: second moment tracked and merged; real standard deviation; standard error of house edge shown.
  - SIM-09: single `calculateBetSize` in `src/lib/betting.ts`; other copies and `src/lib/utils.ts` deleted.
  - SIM-13: true count floored; PERF-04: allocation-free Hi-Lo tag.
  - PERF-03: derived rates computed on read/finalise, not per round.
  - UI-08: outcome rates share a stated denominator; "Hit/Stand" replaced by a tracked count or removed.
  - UI-09: betting totals over all true-count bins; tails aggregated for display; average's denominator defined and labelled.
  - UI-10: legend text corrected; no empty table. UI-12: one unit label; win-rate threshold colouring removed or unified.
  - Tests for each; docs updated; the nine issue entries removed from `docs/ISSUES.md`.
- depends-on: 1, 2, 3, 4
- definition-of-done:
  ```dod
  # tests pass
  cmd: pnpm test
  expect: exit 0
  # typecheck clean
  cmd: pnpm exec tsc --noEmit
  expect: exit 0
  # lint clean
  cmd: pnpm run lint
  expect: exit 0
  # build succeeds
  cmd: pnpm run build
  expect: exit 0
  # single bet-size implementation
  cmd: grep -rlE '(function|private) calculateBetSize' src | wc -l
  expect: 1
  # bet-size module in place
  cmd: test -f src/lib/betting.ts && test ! -e src/lib/utils.ts
  expect: exit 0
  # true count no longer uses Math.round
  cmd: ! grep -q 'Math.round' src/lib/card-counter.ts
  expect: exit 0
  # issues closed
  cmd: ! grep -qE '^### (SIM-08|SIM-09|SIM-13|UI-08|UI-09|UI-10|UI-12|PERF-03|PERF-04) ' docs/ISSUES.md
  expect: exit 0
  # results check
  manual: Run `pnpm run dev`, simulate 100,000 shoes at default rules. Confirm standard deviation is between 1.0 and 1.3, the betting table shows bet 8 for true counts 5 and above with aggregated tail columns, the legend reads "1 to 4" for the linear range, and net winnings use the same unit label everywhere.
  ```
- planner-context: |
    Read `CLAUDE.md`, `DEVELOPMENT.md` ("Statistics" conventions, "Change the betting
    spread"), `docs/DESIGN.md` ("Card counting", "Statistics"). Issue detail:
    `docs/ISSUES.md` entries SIM-08, SIM-09, SIM-13, UI-08, UI-09, UI-10, UI-12, PERF-03,
    PERF-04, and group G-BET.
    Owner decisions: true count binning uses `Math.floor` (SIM-13). Bet spread spec:
    tc <= -3 -> 0; -2..0 -> 0.5; 1..4 -> tc; >= 5 -> 8. The single implementation lives in
    `src/lib/betting.ts` and is exported; `src/lib/utils.ts` is deleted; no other
    definition may exist (DoD greps for `function calculateBetSize` /
    `private calculateBetSize`).
    SIM-08: add `sumSquaredNetWin` (sum of per-round netWin squared) to the run stats and
    the worker partial stats, sum across workers, sd = sqrt(sumSq/n - (net/n)^2); expected
    about 1.1-1.2 units per round at default rules; also expose the standard error of the
    house edge. Stats flow through the typed worker protocol and live-snapshot aggregation
    added in milestone 4; extend both.
    UI-09: totals and averages over ALL bins; display aggregates tails into `<= -3` and
    `>= 9` columns; label the average's denominator.
    Conventions to keep: `netWinnings` in initial-bet units; `totalHands` counts rounds;
    win/loss/push counted per hand including split hands; win rate excludes pushes.
    Export JSON: additive only; existing field names stay (`trueCountFrequency` stays).
    Hot path: no per-round allocation or derived-rate computation.
    MUI rules: style via `sx`; `Typography` `color` only supported keys or `sx` (milestone
    2 DoD greps still apply). Tests: Vitest + Testing Library from milestones 1-2.
    Flooring shifts bins; if milestone 3's Monte Carlo regression test asserts anything
    per-bin, adjust it; overall house-edge bands are unaffected.
    Docs rule: update `docs/DESIGN.md` ("Card counting" rounding, "Derived values",
    "Betting spread", remove "Known issues" bullets: bet size mismatch, standard
    deviation), `README.md` (betting table note about counts of 5 and above),
    `DEVELOPMENT.md` ("Change the betting spread" now names one place), `CLAUDE.md` Gotchas
    (`calculateBetSize` gotcha); delete the nine `### <ID>` entries from `docs/ISSUES.md`.

## Milestone 6 — UI behaviour

- slug: ui-behaviour
- objective: fix the remaining UI behaviour defects: results tied to the run that produced them, usable shoe-count input, validated stored settings, chart summary defects, fonts, and the penetration label.
- scope: `src/App.tsx`, `src/hooks/use-local-storage.ts`, `src/components/SimulationConfiguration.tsx`, `src/components/SimulationResults.tsx`, `src/components/TrueCountWinRates.tsx`, `src/components/RuleConfiguration.tsx`, `src/ErrorFallback.tsx`, `src/theme.ts`, `index.html`, `src/main.tsx`, tests, docs.
- deliverables:
  - UI-05: rules and config snapshotted at run start and used for results and export; rule and shoe-count controls disabled while running.
  - UI-06: shoe-count field editable as free text, committed and clamped on blur/Enter, with validation feedback.
  - UI-07: per-key sanitisers for stored rules and config; error fallback reset clears both keys.
  - UI-11: actual plotted count range; out-of-range list not hidden; tooltip component hoisted; unused locals removed.
  - UI-13: system font stack; Google Fonts links removed; single `main.css` reference.
  - UI-14: penetration control relabelled to describe decks left undealt.
  - Component tests for each; docs updated; the six issue entries removed from `docs/ISSUES.md`.
- depends-on: 1, 2, 4, 5
- definition-of-done:
  ```dod
  # tests pass
  cmd: pnpm test
  expect: exit 0
  # typecheck clean
  cmd: pnpm exec tsc --noEmit
  expect: exit 0
  # lint clean
  cmd: pnpm run lint
  expect: exit 0
  # build succeeds
  cmd: pnpm run build
  expect: exit 0
  # no external font request
  cmd: ! grep -rqE 'fonts\.googleapis\.com|fonts\.gstatic\.com' index.html src
  expect: exit 0
  # theme does not name an unloaded font
  cmd: ! grep -q 'Public Sans' src/theme.ts
  expect: exit 0
  # stylesheet referenced once
  cmd: ! grep -q 'main.css' index.html
  expect: exit 0
  # issues closed
  cmd: ! grep -qE '^### (UI-05|UI-06|UI-07|UI-11|UI-13|UI-14) ' docs/ISSUES.md
  expect: exit 0
  # behaviour check
  manual: Run `pnpm run dev`. (1) Clear the shoe-count field and type 5000: the field shows 5000. (2) Run a simulation, then toggle a rule: "Strategy Used" and the exported JSON still show the rules of the completed run. (3) In DevTools set localStorage `simulation-config` to `{}` and reload: the app loads with the default shoe count.
  ```
- planner-context: |
    Read `CLAUDE.md`, `DEVELOPMENT.md`, `docs/DESIGN.md` ("UI"). Issue detail:
    `docs/ISSUES.md` entries UI-05, UI-06, UI-07, UI-11, UI-13, UI-14.
    Owner decisions: UI-13 = system font stack (remove the Google Fonts `<link>` and
    preconnect tags from `index.html`, remove "Public Sans" from `src/theme.ts`, add no
    font package); keep `main.css` imported in `src/main.tsx` and remove the `<link>` in
    `index.html`. UI-14 = relabel only: the `penetration` field name, values
    (`VALID_PENETRATIONS`) and semantics (decks left undealt at reshuffle) do not change;
    no storage migration.
    UI-07: localStorage keys stay `blackjack-rules` and `simulation-config`; sanitise by
    merging with `DEFAULT_RULES` / `DEFAULT_SIMULATION_CONFIG`, validating types and enums,
    enforcing `VALID_PENETRATIONS[deckCount]`, and clamping `shoeCount` to an integer in
    1..100000000; invalid input falls back to defaults. Sanitisers are plain functions
    (testable without React). Stored-rule shape may gain fields in milestone 7; merging with
    defaults must tolerate unknown and missing fields.
    UI-05: snapshot `{ rules, simulationConfig }` when a run starts, store it with the
    final stats, and pass the snapshot to `SimulationResults` (strategy name and export).
    The run API after milestone 4 rejects with `AbortError` on stop and surfaces errors.
    UI-06 limits: 1..100000000, integer.
    MUI rules: style via `sx`; `Typography` `color` only supported keys or `sx`; native
    input attributes via `slotProps.htmlInput` (milestone 2 DoD greps still apply).
    Tests: Vitest + Testing Library; jsdom has no `Worker`, do not start real simulations.
    Constraints: no new runtime dependencies; no behaviour change outside these issues; no
    pushing. Docs rule: update `README.md` (penetration wording, export description,
    settings persistence), `DEVELOPMENT.md` ("Add a rule option" note about stored rules),
    `docs/DESIGN.md` ("UI"); delete the six `### <ID>` entries from `docs/ISSUES.md`.

## Milestone 7 — Strategy chart coverage

- slug: strategy-coverage
- objective: select a basic-strategy chart that matches deck count, S17/H17, DAS and surrender for every rule set the UI offers, using owner-supplied charts.
- scope: `src/assets/strategies/` (owner-supplied files, read-only for agents), `src/lib/strategy-registry.ts`, `src/lib/strategy-loader.ts`, `src/components/StrategyStatus.tsx`, `src/components/SimulationResults.tsx` (strategy name), tests, docs.
- deliverables:
  - Registry loads all 24 charts and selects by chart `meta` (deck range, `dealer_stands_on_soft_17`, `double_after_split_allowed`, `surrender_allowed`); cache key extended to match.
  - Load-time validation that every rule combination the UI can produce (decks 1, 2, 6 x H17/S17 x DAS/NDAS x LS/NS) resolves to exactly one chart whose `meta` matches; mismatch or missing chart throws.
  - `StrategyStatus` and results show the selected chart's decks, S17/H17, DAS/NDAS, LS/NS from `meta`.
  - Tests: selection for all 24 combinations; each chart passes the structural validation from milestone 3; file name agrees with `meta`.
  - Docs updated; `### SIM-10` removed from `docs/ISSUES.md`.
- depends-on: 1, 2, 3
- definition-of-done:
  ```dod
  # all 24 charts present
  cmd: ls src/assets/strategies/*.json | wc -l
  expect: 24
  # tests pass
  cmd: pnpm test
  expect: exit 0
  # typecheck clean
  cmd: pnpm exec tsc --noEmit
  expect: exit 0
  # lint clean
  cmd: pnpm run lint
  expect: exit 0
  # build succeeds
  cmd: pnpm run build
  expect: exit 0
  # no silent fallback chart
  cmd: ! grep -q "STRATEGY_REGISTRY\['s17-das-ns'\]" src/lib/strategy-registry.ts
  expect: exit 0
  # SIM-10 closed
  cmd: ! grep -q '^### SIM-10 ' docs/ISSUES.md
  expect: exit 0
  # strategy status check
  manual: Run `pnpm run dev`. Switch decks between 1, 2 and 6 and toggle DAS, H17 and late surrender: "Active Strategy" names a chart matching every selected option each time.
  ```
- planner-context: |
    Read `CLAUDE.md`, `DEVELOPMENT.md` ("Add a strategy"), `docs/DESIGN.md` ("Strategy").
    Issue detail: `docs/ISSUES.md` entry SIM-10. Owner decision: FULL coverage with
    owner-supplied charts.
    PRECONDITION: `src/assets/strategies/` must already contain 24 JSON files when this
    milestone starts (4 existing + 20 supplied by the owner). If
    `ls src/assets/strategies/*.json | wc -l` is not 24, or a supplied file fails structural
    validation or its `meta` disagrees with its name, STOP and return `RESULT: needs-human`
    naming the missing or defective files. Agents must NOT author, generate, correct or
    reformat chart cell contents under any circumstances.
    File contract (same JSON schema as the existing charts; see `docs/DESIGN.md`
    "Strategy files"):
    - 4-8 decks, DAS (existing): `H17_DAS_LS.json`, `H17_DAS_NS.json`, `S17_DAS_LS.json`,
      `S17_DAS_NS.json`; `meta.decks` = `[4, 8]`.
    - 4-8 decks, no DAS: `H17_NDAS_LS.json`, `H17_NDAS_NS.json`, `S17_NDAS_LS.json`,
      `S17_NDAS_NS.json`; `meta.decks` = `[4, 8]`.
    - 1 deck: `1D_<H17|S17>_<DAS|NDAS>_<LS|NS>.json` (8 files); `meta.decks` = `[1, 1]`.
    - 2 decks: `2D_<H17|S17>_<DAS|NDAS>_<LS|NS>.json` (8 files); `meta.decks` = `[2, 2]`.
    - `meta.dealer_stands_on_soft_17`, `meta.double_after_split_allowed`,
      `meta.surrender_allowed` must agree with the file name.
    Selection is by `meta`, not by file name: a chart matches when
    `meta.decks[0] <= deckCount <= meta.decks[1]` and the three booleans equal the rules.
    The UI offers deck counts 1, 2, 6. After milestone 3 the loader preserves action codes,
    validates chart structure at load and throws on unknown keys; reuse that validation.
    `doubleAfterSplit` still also controls whether doubling after split is permitted in
    play. Strategy name shown to the user and written to the export is derived from `meta`.
    Worker bundle: charts are imported at build time into both the main and worker bundles;
    keep it that way (no network fetch).
    Tests: Vitest; assert one-and-only-one chart per UI rule combination (24), and that
    name and `meta` agree for every file.
    Constraints: `src/lib` free of React/DOM; MUI styling via `sx`; no behaviour change
    outside SIM-10; no pushing. Docs rule: update `README.md` ("What it does" chart claim,
    "Active Strategy" paragraph), `docs/DESIGN.md` ("Strategy files", "Loading" including
    the sentence about 1- and 2-deck games and DAS), `DEVELOPMENT.md` ("Add a strategy",
    "Add a rule option"), `CLAUDE.md` Gotchas (`getStrategyData()` gotcha); delete the
    `### SIM-10` entry from `docs/ISSUES.md`.

## Milestone 8 — Cleanup, strictness and docs

- slug: cleanup-docs
- objective: remove dead code, turn on strict type checking and the disabled lint rules, split the oversized bundle, and bring all documentation in line with final behaviour.
- scope: `src/**` (dead code, strictness fixes), `eslint.config.js`, `tsconfig.json`, `vite.config.ts`, `README.md`, `DEVELOPMENT.md`, `docs/DESIGN.md`, `CLAUDE.md`, `docs/ISSUES.md`.
- deliverables:
  - BLD-06: remaining dead code listed in the issue removed (keep `trueCountFrequency`).
  - BLD-05: `"strict": true` with all resulting errors fixed.
  - BLD-04: the four lint-rule overrides deleted from `eslint.config.js` (rules revert to preset defaults) and all findings fixed.
  - BLD-07: vendor code splitting so no chunk-size warning is emitted.
  - DOC-01, DOC-02: every listed claim corrected; "Known issues" and "Gotchas" list only what is still true.
  - `docs/ISSUES.md` contains no `### ` issue entries; its Meta section states that no issues are open and names the closing commit range.
- depends-on: 1, 2, 3, 4, 5, 6, 7
- definition-of-done:
  ```dod
  # tests pass
  cmd: pnpm test
  expect: exit 0
  # typecheck clean
  cmd: pnpm exec tsc --noEmit
  expect: exit 0
  # lint clean
  cmd: pnpm run lint
  expect: exit 0
  # build emits no chunk-size warning
  cmd: ! (pnpm run build 2>&1 | grep -q 'larger than 500 kB')
  expect: exit 0
  # build succeeds
  cmd: pnpm run build
  expect: exit 0
  # strict mode on
  cmd: grep -cE '"strict": *true' tsconfig.json
  expect: 1
  # lint overrides removed
  cmd: ! grep -qE 'no-unused-vars|no-explicit-any|static-components|no-useless-assignment' eslint.config.js
  expect: exit 0
  # no issue entries remain
  cmd: ! grep -q '^### ' docs/ISSUES.md
  expect: exit 0
  # final browser acceptance
  manual: Run `pnpm run dev`, simulate 100,000 shoes at default rules. Confirm house edge is between 0.52% and 0.76% and that README "Using the app" matches what the UI shows.
  ```
- planner-context: |
    Read `CLAUDE.md`, `DEVELOPMENT.md`, `docs/DESIGN.md`, `README.md`. Issue detail:
    `docs/ISSUES.md` entries BLD-04, BLD-05, BLD-06, BLD-07, DOC-01, DOC-02.
    All other issues are already fixed and merged; their code has changed since the line
    refs in `docs/ISSUES.md` were written, so re-locate every item by symbol name, not line
    number. Some BLD-06 items may already be gone (for example `src/lib/utils.ts`,
    `discardPile`, `maxIterations`, the fallback strategy); remove what remains. Keep
    `SimulationStats.trueCountFrequency` (export stability).
    BLD-04: delete the overrides for `@typescript-eslint/no-explicit-any`,
    `@typescript-eslint/no-unused-vars`, `react-hooks/static-components`,
    `no-useless-assignment` from `eslint.config.js` rather than setting them to a level
    (DoD greps for the rule names). Leave `react-hooks/set-state-in-effect` and
    `preserve-caught-error` as they are unless trivially fixable.
    BLD-05: set `"strict": true` in `tsconfig.json`.
    BLD-07: owner decision = code splitting (react/react-dom, MUI + Emotion, Recharts) via
    Rolldown output options in `vite.config.ts`; check current Vite 8 / Rolldown docs for
    the option names; raising `chunkSizeWarningLimit` alone is not acceptable. The build
    must print no "larger than 500 kB" warning.
    DOC-01/DOC-02: verify every behavioural statement in `README.md`, `DEVELOPMENT.md`,
    `docs/DESIGN.md` and `CLAUDE.md` against the code as it now is; "Known issues" in
    `docs/DESIGN.md` and "Gotchas" in `CLAUDE.md` must list only behaviour that still
    exists. `docs/ISSUES.md` end state: no `### ` headings; keep the title and a short Meta
    section stating that no issues are open.
    Behaviour must not change: this milestone is refactor, config and docs only; the full
    test suite from milestones 1-7 is the safety net.
    Constraints: pnpm only; no new runtime dependencies; MUI styling via `sx`; `src/lib`
    free of React/DOM; no pushing.
