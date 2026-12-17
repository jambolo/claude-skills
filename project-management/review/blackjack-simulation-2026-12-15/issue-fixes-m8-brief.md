# issue-fixes-m8 — Brief

## Goal
Close the last open issues (BLD-04, BLD-05, BLD-06, BLD-07, DOC-01, DOC-02) of the blackjack-simulator issue-fixes project: remove dead code, enable TypeScript `strict`, delete four ESLint rule overrides, split vendor code so the build prints no chunk-size warning, make all docs match current behaviour, and empty `docs/ISSUES.md`. Refactor, config and docs only: simulation behaviour must not change.

## Context

### Repository
- Repo root: `/home/john/projects/blackjack-simulator` (all paths below are repo-relative).
- Working branch: `milestone/8-cleanup-docs`. Starting commit: `3c83a169ecad20dca9d8a1ed3b1559621c18bdf9` (short `3c83a16`).
- All line numbers in this brief were read at `3c83a16`; edits shift them. Re-locate every item by symbol name or quoted text, never by line number.
- Stack: React 19 + TypeScript ~6.0 + Vite 8.4.3 (bundler Rolldown 1.4.0) + MUI 9 (Emotion) + Recharts 3 + Vitest 5 + ESLint 10 flat config with typescript-eslint 8 and eslint-plugin-react-hooks 7.
- Package manager: pnpm only (never npm/yarn). Lockfile `pnpm-lock.yaml`.
- Source layout: `src/lib/` = simulation core (plain TS, no React/DOM; runs in Web Workers). `src/components/`, `src/App.tsx`, `src/main.tsx`, `src/ErrorFallback.tsx` = UI. `src/assets/strategies/*.json` = 24 owner-supplied strategy charts.

### Commands (run from repo root)
| Purpose | Command | Notes |
| --- | --- | --- |
| install (fresh worktree) | `pnpm install --frozen-lockfile --prefer-offline` | only if `node_modules/` is missing |
| tests | `pnpm test` | `vitest run`; projects `unit` (node, `src/**/*.test.ts`) and `dom` (jsdom, `src/**/*.test.tsx`) in `vitest.config.ts`, which merges `vite.config.ts` |
| single test file | `pnpm exec vitest run <path>` | |
| typecheck | `pnpm exec tsc --noEmit` (= `pnpm run typecheck`) | tsconfig `include` is `["src"]` only |
| lint | `pnpm run lint` | `eslint .` |
| build | `pnpm run build` | `tsc --noEmit && vite build`, output `dist/` |
| CI | `.github/workflows/ci.yml` | runs install, lint, typecheck, test, build |

### Measured state at `3c83a16`
- `pnpm exec tsc --noEmit --strict` exits 0 with 0 errors. BLD-05 is therefore only the config flag; dead-code removal must not introduce strict errors.
- `pnpm run lint` with the four overrides deleted reports exactly 9 errors:
  | File | Finding | Rule |
  | --- | --- | --- |
  | `src/components/SimulationResults.tsx` | `const winRate = stats.winRate;` assigned, never used | `@typescript-eslint/no-unused-vars` |
  | `src/components/TrueCountWinRates.tsx` | `function AvgWinTooltip({ active, payload, label }: any)` | `@typescript-eslint/no-explicit-any` |
  | `src/lib/blackjack-engine.ts` | `import { Card, Hand, BlackjackRules } from './types';` — `Hand`, `BlackjackRules` unused | `@typescript-eslint/no-unused-vars` |
  | `src/lib/blackjack-engine.ts` | `needsNewShoe(penetration: number, totalDecks: number)` — `totalDecks` unused | `@typescript-eslint/no-unused-vars` |
  | `src/lib/multi-threaded-simulator.test.ts` | `class FakeWorker` `constructor(_url?: unknown, _options?: unknown)` — both params unused | `@typescript-eslint/no-unused-vars` |
  | `src/lib/simulator.ts` | `import { StrategyManager } from './strategy-loader';` unused | `@typescript-eslint/no-unused-vars` |
  | `src/lib/simulator.ts` | in `calculateResults`, `let winAmount = 0;` initial value never read | `no-useless-assignment` |
  `react-hooks/static-components` reported nothing. The preset default for `@typescript-eslint/no-unused-vars` does NOT ignore `_`-prefixed names.
- `pnpm run build` prints: `(!) Some chunks are larger than 500 kB after minification.` Chunks: `index-*.js` 641.87 kB, `TrueCountWinRates-*.js` 420.42 kB (lazy, contains Recharts), `simulation-worker-*.js` 83.50 kB.
- `src/lib/utils.ts` no longer exists. `strategy-loader.ts` has no `getAction` method (the `canSplit`/`pairRank` branch is gone). `multi-threaded-simulator.ts` imports `TrueCountStats` and uses it (`const fresh: TrueCountStats`), so that import is NOT dead.
- No `eslint-disable`, `@ts-ignore`, `@ts-expect-error` or `@ts-nocheck` anywhere in `src/`.

### BLD-06 dead code — remaining items and exact disposition
| File | Symbol | Production references | Test references | Action |
| --- | --- | --- | --- | --- |
| `src/lib/simulator.ts` | field `private initialized: boolean = false;` and method `initialize()` of `BlackjackGame` (body: `if (this.initialized) return; this.playerLogic.initialize(); this.initialized = true;`) | `game.initialize();` in `runWorkerTask` (`src/lib/worker-task.ts`) and in `runSimulation` (`src/lib/simulator.ts`) | `src/lib/monte-carlo.test.ts` (one line `  game.initialize();`), `src/lib/simulator.test.ts` (`game.initialize();` x3, `g.initialize();` x1) | Delete field, method and every call. Redundant: the `PlayerLogic` constructor already sets `this.strategy = StrategyManager.getStrategy(this.rules)` and `getStrategy` is cached per rules key, so behaviour is unchanged. |
| `src/lib/player-logic.ts` | method `initialize()` of `PlayerLogic` (body `this.strategy = StrategyManager.getStrategy(this.rules);`) | only `BlackjackGame.initialize` | none | Delete method and its JSDoc. Keep the constructor assignment. |
| `src/lib/simulator.ts` | `import { StrategyManager } from './strategy-loader';` | none | — | Delete import line. |
| `src/lib/simulator.ts` | `private dealerShouldHit(dealerHand: Hand)` | none | none | Delete. |
| `src/lib/simulator.ts` | params `canSplit: boolean = true, splitCount: number = 0` of `private playPlayerHand(...)` | only caller passes 2 args: `this.playPlayerHand(playerHand, dealerUpCard)` | — | Remove both params; call `this.playerLogic.playPlayerHands(playerHand, dealerUpCard, this.deck, this.cardCounter)`. |
| `src/lib/player-logic.ts` | params `canSplit: boolean = true, splitCount: number = 0` of `playPlayerHands(...)` and their `@param` JSDoc lines | no caller passes them | `src/lib/player-logic.test.ts` calls with 4 args only | Remove both params. Replace with a local `let splitCount = 0;` at the top of the method body; drop the `canSplit &&` term from the `canSplitHand` expression (it was always `true`). Logic otherwise unchanged. |
| `src/lib/blackjack-engine.ts` | `Hand`, `BlackjackRules` in `import { Card, Hand, BlackjackRules } from './types';` | — | — | Import only `Card`. |
| `src/lib/blackjack-engine.ts` | param `totalDecks` of `needsNewShoe(penetration: number, totalDecks: number)` and comment line `` // `totalDecks` is unused and can be removed. `` | callers in `simulator.ts`: `this.deck.needsNewShoe(this.rules.penetration, this.rules.deckCount)` (x2) | check with `grep -rn needsNewShoe src` | Make it `needsNewShoe(penetration: number)`; update every caller to pass only `this.rules.penetration`; delete the comment line. |
| `src/lib/blackjack-engine.ts` | `static isBusted(total: number)` of `HandCalculator` | none | `src/lib/blackjack-engine.test.ts` `describe('HandCalculator.isBusted', ...)` block (2 `it`s) | Delete method and that whole `describe` block. |
| `src/lib/dealer-logic.ts` | methods `isBusted(dealerHand: Hand)` and `getFinalResult(dealerHand: Hand)` of `DealerLogic` with their JSDoc | none | none | Delete both. Then remove any import in `dealer-logic.ts` left unused (`import { Hand, Card, BlackjackRules } from './types';` — lint decides). |
| `src/lib/strategy-loader.ts` | `static clearCache()` and `static preloadCommonStrategies()` of `StrategyManager` with JSDoc | none | `src/lib/strategy-registry.test.ts` test `'keys the cache on the rules'` calls `StrategyManager.clearCache();` as its first line | Delete both methods; delete the `StrategyManager.clearCache();` line from that test (the test's assertions stay valid: the cache is keyed by rules). |
| `src/lib/strategy-registry.ts` | `export function getAvailableStrategies(): string[]` | none | none | Delete. |
| `src/lib/multi-threaded-simulator.ts` | no-op branch `case 'start':` + `break;` in the worker `onmessage` `switch (msg.type)` | — | — | Delete the two lines only. KEEP the `start` member of `WorkerMessage` in `src/lib/types.ts` and the `post({ type: 'start', ... })` in `worker-task.ts`: `src/lib/worker-task.test.ts` asserts it and `docs/DESIGN.md` documents it. |
| `src/lib/types.ts` | `SimulationStats.trueCountFrequency`, `PartialStats.trueCountFrequency` | — | — | KEEP (export format stability). Do not touch its producers/mergers. |
After removal, any import made unused must also go (lint enforces).

### BLD-04 ESLint — target `eslint.config.js`
Delete exactly these four lines from the final config object's `rules`:
```
      "@typescript-eslint/no-explicit-any": "off",
      "@typescript-eslint/no-unused-vars": "off",
      "react-hooks/static-components": "off",
      "no-useless-assignment": "off",
```
Keep `"react-hooks/set-state-in-effect": "off",` and `"preserve-caught-error": "off",` unchanged. Do not add `argsIgnorePattern`/any other config for these rules (the DoD greps the rule names in `eslint.config.js`). Fix each finding in source:
- `SimulationResults.tsx`: delete the unused `const winRate = stats.winRate;` (check nothing else reads `winRate` as a bare identifier).
- `TrueCountWinRates.tsx` `AvgWinTooltip`: replace `any` with a precise local props type, e.g. `{ active?: boolean; payload?: ReadonlyArray<{ payload: <row type> }>; label?: string | number }` where `<row type>` is the type of the objects in the chart `data` array in the same file; or Recharts' exported tooltip content props type if it type-checks under `strict`. Rendered output must not change.
- `multi-threaded-simulator.test.ts` `FakeWorker`: `constructor() { FakeWorker.instances.push(this); }` (TS permits `new FakeWorker(url, opts)` via the `as unknown as typeof Worker` cast; verify the file still type-checks and tests pass).
- `simulator.ts` `calculateResults`: declare `let winAmount: number;` without initialiser (every branch assigns it); same for any similar finding.
- `blackjack-engine.ts`, `simulator.ts` imports/params: covered by BLD-06 above.

### BLD-05 TypeScript — target `tsconfig.json`
Replace the line `"strictNullChecks": true,` with `"strict": true,` (one occurrence of `"strict": true`; `strict` implies `strictNullChecks`). No other compiler option changes. Fix any resulting errors in `src/` (none expected).

### BLD-07 vendor code splitting — target `vite.config.ts`
Owner decision: code splitting via Rolldown output options. Vite 8 option path: `build.rolldownOptions.output.codeSplitting` (`build.rollupOptions` is the legacy alias; `manualChunks`/`advancedChunks` are deprecated — do not use). Raising `build.chunkSizeWarningLimit` is not acceptable and must not appear in the file. Verified at `3c83a16` (temp config, then discarded): adding this to the existing `defineConfig({...})` object, keeping `plugins` and `resolve` unchanged, removes the warning:
```ts
  build: {
    rolldownOptions: {
      output: {
        codeSplitting: {
          groups: [
            { name: 'react', test: /[\\/]node_modules[\\/](react|react-dom|scheduler)[\\/]/, priority: 30 },
            { name: 'mui', test: /[\\/]node_modules[\\/](@mui|@emotion)[\\/]/, priority: 20 },
            { name: 'recharts', test: /[\\/]node_modules[\\/](recharts|d3-[^\\/]+|victory-vendor)[\\/]/, priority: 10 },
          ],
        },
      },
    },
  },
```
Resulting chunks: `index-*.js` 136.35 kB, `react-*.js` 218.21 kB, `mui-*.js` 286.67 kB, `recharts-*.js` 415.54 kB, `TrueCountWinRates-*.js` 5.10 kB, `rolldown-runtime-*.js` 0.77 kB, `simulation-worker-*.js` 83.50 kB. `dist/index.html` preloads `react-*` and `mui-*` but NOT `recharts-*` (Recharts stays lazy behind `React.lazy` `TrueCountWinRates`). Group names must be exactly `react`, `mui`, `recharts` (DoD checks `dist/assets` file names). `vitest.config.ts` merges `vite.config.ts`; `build` options do not affect tests.

### DOC-01 / DOC-02 documentation — targets `README.md`, `DEVELOPMENT.md`, `docs/DESIGN.md`, `CLAUDE.md`
Rule: every behavioural statement must be true of the code at the end of this milestone (after BLD-04..07). Verify each statement against source by symbol name; correct false ones in place; do not add speculative content. `docs/DESIGN.md` has no "Known issues" section and must not gain one (no issue remains open or deferred). `CLAUDE.md` "## Gotchas" must list only behaviour that still exists.
Known stale or required edits (found at `3c83a16`; not exhaustive — still verify every other statement):
| File | Quoted text | Problem | Required end state |
| --- | --- | --- | --- |
| `docs/DESIGN.md` (UI component table, `SimulationResults` row) | role cell of the `SimulationResults` row: `Overview, outcomes, and actions tabs; JSON export` | `src/components/SimulationResults.tsx` has four tabs: `Overview`, `Hand Outcomes`, `Player Actions`, `Card Counting` | Row names all four tabs; the phrase `Overview, outcomes, and actions tabs` no longer appears |
| `DEVELOPMENT.md` (## Building) | `The build warns about large chunks. This is expected (MUI and Recharts) and not an error.` | False after BLD-07 | Replace with: vendor code is split into `react`, `mui` and `recharts` chunks via `build.rolldownOptions.output.codeSplitting` in `vite.config.ts`, and the build emits no chunk-size warning; a new warning is a regression. The phrase `build warns about large chunks` no longer appears |
| `DEVELOPMENT.md` (## Architecture tree) | tree under `├── lib/` | Omits `rng.ts`, `settings.ts`, `worker-task.ts` (all exist in `src/lib/`); `src/ErrorFallback.tsx` also absent | Tree lists every non-test `src/lib/*.ts` file as its own `├── <name>.ts` / `└── <name>.ts` line followed by a space and a one-phrase role (same format as existing lines); add `ErrorFallback.tsx`. Roles: `rng.ts` seeded RNG (`createSeededRng`); `settings.ts` `sanitizeRules`/`sanitizeSimulationConfig` for stored settings; `worker-task.ts` `runWorkerTask`, the worker's side-effect-free body; `ErrorFallback.tsx` error-boundary screen ("Try Again" clears stored settings) |
| `DEVELOPMENT.md` (### Code conventions) | — | Strict mode and restored lint rules not stated | Add one bullet: `tsconfig.json` has `"strict": true`; ESLint uses the typescript-eslint and react-hooks recommended presets with only `react-hooks/set-state-in-effect` and `preserve-caught-error` disabled; do not add `any`, unused code, or `eslint-disable`/`@ts-ignore` comments |
| `CLAUDE.md` (## Project) | `How the simulator works, strategy JSON format, known issues: [docs/DESIGN.md](docs/DESIGN.md).` | `docs/DESIGN.md` has no known-issues section | Drop `, known issues` from that sentence |
| all four docs | any mention of a symbol deleted by BLD-06 (`initialize()`, `clearCache`, `preloadCommonStrategies`, `getAvailableStrategies`, `isBusted`, `getFinalResult`, `dealerShouldHit`, `needsNewShoe(penetration, totalDecks)`) | — | None remain (none found at `3c83a16`) |
Verified TRUE at `3c83a16` (leave as is unless code changes): README UI labels `Game Rules Configuration`, `Reset to Defaults`, `Active Strategy`, `Simulation Configuration`, `Start Simulation`, `Stop`, `Performance Metrics`, `Betting Returns by True Count`, `Export JSON`, `Strategy Used`, `Try Again`; README four tabs `Overview`/`Hand Outcomes`/`Player Actions`/`Card Counting`; defaults (`DEFAULT_RULES` in `src/lib/types.ts`: 6 decks, penetration 2, H17, DAS, no RSA, no HSA, no LS); `docs/DESIGN.md` `start` message row (kept by BLD-06); `Deck` default RNG `Math.random`; `StrategyManager.getCacheKey()` exists (private, uses `strategyCacheKey`); CLAUDE.md three Gotchas bullets.
Out of the doc set: `docs/issue-fixes-m1-*` .. `docs/issue-fixes-m8-*` pipeline artifacts — never edit or cite them.

### docs/ISSUES.md end state
Replace the whole file with exactly:
```markdown
# ISSUES

Machine-oriented issue list. Input for an AI that plans fixes. Not user documentation.

## Meta

- No issues are open.
- Last full review: baseline commit `e91c7a0` (2026-12-14).
- Closing commit range: issue-fixes project plan commit `f7b395c` through the milestone 8 (cleanup-docs) squash commit on `develop`.
- New issues: add `### <ID> <title>` entries with fields `sev`, `ev`, `where`, `problem`, `fix`.
```
(No `### ` heading lines; the last bullet contains `### ` mid-line, not at line start.)

## Constraints
- Behaviour must not change. The Vitest suite from milestones 1-7 is the safety net; it must pass unmodified except for the test edits this brief lists (BLD-06: `initialize()` calls, `HandCalculator.isBusted` describe block, `StrategyManager.clearCache();` line; BLD-04: `FakeWorker` constructor).
- `src/lib/monte-carlo.test.ts`: the only permitted change is deleting the line `  game.initialize();`. Seed (`createSeededRng(12345)`), shoe count (`200000`) and bands (`0.52`/`0.76`, `0.31`/`0.55`, `4.4`/`4.7`) must not change.
- `src/assets/strategies/*.json` are owner-supplied: never edit.
- `package.json` and `pnpm-lock.yaml` unchanged: no new dependencies (runtime or dev), no script changes.
- `src/lib/` must not import React, react-dom, MUI or Emotion, nor touch the DOM.
- UI styling via MUI `sx` only: no system props on Typography/Stack, no dotted palette colour strings, no `inputProps=`. `src/App.tsx` and `src/components/` must not reference `hardwareConcurrency`.
- Single `calculateBetSize`, in `src/lib/betting.ts`.
- No `eslint-disable*`, `@ts-ignore`, `@ts-expect-error`, `@ts-nocheck` added anywhere; no rule overrides added to `eslint.config.js`; no `chunkSizeWarningLimit`.
- Never run a formatter or `eslint --fix` across the repo; edit only the lines a change needs. Never format `docs/issue-fixes-m8-*.md`.
- pnpm only. No pushing. Commits on the local working branch only.

## Assumptions
- `pnpm exec tsc --noEmit --strict` stays at 0 errors after BLD-06 deletions (pure removals).
- The three Rolldown group regexes match pnpm's `node_modules/.pnpm/<pkg>@<ver>/node_modules/<pkg>/` paths (verified by the probe build).
- Removing `BlackjackGame.initialize`/`PlayerLogic.initialize` is behaviour-neutral because `StrategyManager.getStrategy` returns the cached instance the constructor already holds.
- The ISSUES.md commit range names `develop` symbolically; the squash SHA is unknown at plan time.

## Out of scope
- Any change to simulation logic, statistics, strategy selection, worker protocol (`WorkerMessage` incl. `start`), or UI rendering.
- `react-hooks/set-state-in-effect` and `preserve-caught-error` overrides: leave in place.
- Removing `trueCountFrequency`.
- Editing strategy chart JSON, CI workflow, `package.json`, lockfile, `vitest.config.ts`, `index.html`.
- Earlier milestone artifacts `docs/issue-fixes-m1..m7-*`.
- Pushing, merging to `develop`/`main`.

## Definition of Done (project)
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
# vendor chunks react, mui, recharts emitted
cmd: ls dist/assets | grep -cE '^(react|mui|recharts)-.*\.js$'
expect: 3
# recharts stays lazy (not preloaded by index.html)
cmd: ! grep -q 'recharts-' dist/index.html
expect: exit 0
# code splitting via codeSplitting, no warning-limit bump
cmd: grep -q 'codeSplitting' vite.config.ts && ! grep -q 'chunkSizeWarningLimit' vite.config.ts
expect: exit 0
# strict mode on
cmd: grep -cE '"strict": *true' tsconfig.json
expect: 1
# lint overrides removed
cmd: ! grep -qE 'no-unused-vars|no-explicit-any|static-components|no-useless-assignment' eslint.config.js
expect: exit 0
# kept lint overrides untouched
cmd: grep -cE '"(react-hooks/set-state-in-effect|preserve-caught-error)": "off"' eslint.config.js
expect: 2
# no suppression comments
cmd: ! grep -rnE 'eslint-disable|@ts-ignore|@ts-expect-error|@ts-nocheck' src eslint.config.js
expect: exit 0
# dead symbols gone
cmd: ! grep -rnE 'dealerShouldHit|getFinalResult|preloadCommonStrategies|clearCache|getAvailableStrategies|isBusted|activeWorkers|initialize\(\)|initialized' src
expect: exit 0
# dead params and imports gone
cmd: ! grep -q totalDecks src/lib/blackjack-engine.ts && ! grep -q StrategyManager src/lib/simulator.ts && ! grep -q "case 'start'" src/lib/multi-threaded-simulator.ts && ! grep -qE 'canSplit: boolean|splitCount: number' src/lib/simulator.ts src/lib/player-logic.ts && test ! -e src/lib/utils.ts
expect: exit 0
# trueCountFrequency kept
cmd: grep -c 'trueCountFrequency: Record<number, number>' src/lib/types.ts
expect: 2
# monte-carlo test only lost the initialize call
cmd: git diff 3c83a169ecad20dca9d8a1ed3b1559621c18bdf9 -- src/lib/monte-carlo.test.ts | grep -E '^[-+]' | grep -vE '^(---|\+\+\+) '
expect: -  game.initialize();
# strategy charts untouched
cmd: git diff --quiet 3c83a169ecad20dca9d8a1ed3b1559621c18bdf9 -- src/assets/strategies
expect: exit 0
# no dependency or script changes
cmd: git diff --quiet 3c83a169ecad20dca9d8a1ed3b1559621c18bdf9 -- package.json pnpm-lock.yaml
expect: exit 0
# src/lib free of React/DOM libraries
cmd: ! grep -rlE "from ['\"](react|react-dom|@mui/|@emotion/)" src/lib
expect: exit 0
# DESIGN tabs claim fixed
cmd: ! grep -q 'Overview, outcomes, and actions tabs' docs/DESIGN.md
expect: exit 0
# DEVELOPMENT chunk-warning claim removed
cmd: ! grep -q 'build warns about large chunks' DEVELOPMENT.md
expect: exit 0
# DEVELOPMENT architecture lists every src/lib module
cmd: for f in $(git ls-files 'src/lib/*.ts' | grep -v '\.test\.ts$'); do grep -qE "(├|└)── $(basename "$f")( |\$)" DEVELOPMENT.md || echo "$f"; done | wc -l
expect: 0
# no known-issues pointer or section
cmd: ! grep -qi 'known issues' CLAUDE.md docs/DESIGN.md
expect: exit 0
# docs mention no deleted symbols
cmd: ! grep -nE 'initialize\(|clearCache|getAvailableStrategies|preloadCommonStrategies|isBusted|getFinalResult|dealerShouldHit' README.md DEVELOPMENT.md docs/DESIGN.md CLAUDE.md
expect: exit 0
# no issue entries remain
cmd: ! grep -q '^### ' docs/ISSUES.md
expect: exit 0
# ISSUES Meta states none open and names the range
cmd: grep -c -e '^- No issues are open\.$' -e 'f7b395c' docs/ISSUES.md
expect: 2
# final browser acceptance
manual: Run `pnpm run dev`, simulate 100,000 shoes at default rules. Confirm house edge is between 0.52% and 0.76% and that README "Using the app" matches what the UI shows.
```
