# issue-fixes-m1 — Brief

## Goal
Add test infrastructure (Vitest, jsdom, Testing Library, injectable/seeded RNG, fixed-order deck) plus characterisation tests for currently-correct logic, so later milestones can fix simulation and UI bugs with regression tests. App behaviour must not change.

## Context

### Repository
- Repo root: `/home/john/projects/blackjack-simulator` (all paths below are repo-relative).
- Stack: Vite 8.4.3, React 19, TypeScript ~6.0.3, MUI 9, Recharts 3, pnpm 10.20.0 (pinned via `packageManager`). Node v26.13.0 installed.
- `package.json` `"type": "module"`. Current scripts: `dev`, `build` (`tsc -b --noCheck && vite build`), `lint` (`eslint .`), `optimize`, `preview`. No `test` script, no test runner, no test files.
- Current `dependencies` (9 keys): `@emotion/react`, `@emotion/styled`, `@mui/icons-material`, `@mui/material`, `@phosphor-icons/react`, `react`, `react-dom`, `react-error-boundary`, `recharts`. Must stay exactly these 9.
- `tsconfig.json`: `include: ["src"]`, `strictNullChecks: true` (not `strict`), `skipLibCheck: true`, `noEmit: true`, `jsx: react-jsx`, `lib: ES2020, DOM, DOM.Iterable`, `moduleResolution: bundler`, `allowImportingTsExtensions: true`, `paths: {"@/*": ["./src/*"]}`. No `types` field. Root-level `*.config.ts` files are NOT type-checked by `tsc --noEmit` (outside `include`).
- `vite.config.ts` (repo root): `defineConfig` from `vite`; `plugins: [react()]` (`@vitejs/plugin-react-swc`); `resolve.alias: { '@': resolve(import.meta.dirname, 'src') }`. Default export.
- `eslint.config.js`: flat config, lints every `**/*.{ts,tsx}` (ignores only `dist`, `node_modules`) with `globals.browser`; `@typescript-eslint/no-explicit-any` off, `no-unused-vars` off; `react-refresh/only-export-components` is `warn`. ESLint exits 0 on warnings.

### Commands (run from repo root)
- Fresh worktree setup: `pnpm install --frozen-lockfile` (before any other command).
- Type-check: `pnpm exec tsc --noEmit` — currently fails with exactly 34 `error TS` lines, all in `src/components/*.tsx`, `src/App.tsx`, `src/main.tsx`. Count: `pnpm exec tsc --noEmit | grep -c 'error TS'` → `34`. Test files under `src/` are type-checked and must add zero errors.
- Lint: `pnpm run lint` (exit 0 at baseline).
- Build: `pnpm run build` (exit 0 at baseline; chunk-size warning is expected).
- Tests (after this milestone): `pnpm test` → `vitest run` (single run, non-watch).

### Test tooling facts (checked against npm registry 2026-12-14)
- `vitest` latest 5.1.2; peer `vite: ^6.4.0 || ^7.0.0 || ^8.0.0`; engines node `^22.12.0 || ^24.0.0 || >=26.0.0`. `globals` defaults to `false` → test files import `describe`, `it`, `expect` (etc.) from `'vitest'` explicitly.
- Vitest 5 has NO `environmentMatchGlobs`. Per-glob environments use `test.projects` (inline project objects; `extends: true` inherits root config incl. plugins and `resolve.alias`). Per-file docblock `// @vitest-environment jsdom` is also supported. Valid `environment` values: `'node'` (default), `'jsdom'`, `'happy-dom'`, `'edge-runtime'`.
- `vitest/config` exports `defineConfig`, `defineProject`, `mergeConfig` is from `vite` (also re-exported by `vitest/config`).
- `jsdom` latest 31.3.0 (engines node `^22.22.2 || ^24.15.0 || >=26.0.0`).
- `@testing-library/react` latest 16.3.3; peers `react ^18||^19`, `react-dom ^18||^19`, `@testing-library/dom ^10.0.0` (must be installed explicitly); `@testing-library/dom` latest 10.4.2.
- `@testing-library/jest-dom` is NOT used (adds matcher type augmentation; not needed). Assert with plain Vitest matchers, e.g. `expect(screen.getByText('...')).toBeTruthy()` (`getBy*` throws when absent).
- With `globals: false`, Testing Library does not auto-register `cleanup`; call `cleanup()` from `@testing-library/react` in `afterEach` if a file renders more than once.
- jsdom has no `Worker`. Never start a simulation in a component test (do not click the Run button; do not call `runSimulationMultiThreaded`).

### Source facts (line numbers read at commit `18db3ae`; edits shift them — re-verify against live source)
- `src/lib/types.ts`: `Card { suit: 'hearts'|'diamonds'|'clubs'|'spades'; rank: 'A'|'2'..'10'|'J'|'Q'|'K'; value: number }` (A=11, J/Q/K=10, else face value). `Hand { cards: Card[]; total: number; soft: boolean; isBlackjack: boolean; doubled: boolean; surrendered: boolean; bet: number }`. `GameResult { playerHands: Hand[]; dealerHand: Hand; results: ('win'|'loss'|'push'|'blackjack')[]; netWin: number }`. `BlackjackRules { deckCount: 1|2|6; penetration: 0.5|1|1.5|2; dealerHitsSoft17; doubleAfterSplit; resplitAces; hitAfterSplitAces; lateSurrender: boolean }`. `DEFAULT_RULES` = 6 decks, penetration 2, `dealerHitsSoft17: true`, DAS true, others false.
- `src/lib/blackjack-engine.ts` (107 lines):
  - `class Deck`: fields `private cards: Card[]`, `private discardPile: Card[]`; `constructor(deckCount: number)` calls `initialize(deckCount)` then `shuffle()`; `initialize` builds `deckCount × 52` cards (suits × ranks order hearts,diamonds,clubs,spades × A..K); `shuffle()` Fisher–Yates at line 33: `const j = Math.floor(Math.random() * (i + 1));` swap via destructuring; `deal()` throws `'Cannot deal from empty deck - deck should be reset before calling deal()'` when empty, else `this.cards.pop()!` and pushes to `discardPile` — i.e. deals from the END of `cards`; `hasEnoughCards(count)`; `needsNewShoe(penetration, totalDecks)` returns `cards.length < Math.floor(penetration * 52)`; `getRemainingCards()`; `reset(deckCount)` clears discard, re-initializes, shuffles.
  - `class HandCalculator` (static): `calculateHand(cards) → { total, soft }` (aces 11, demoted to 1 while total > 21; soft = an ace still counts 11); `isBlackjack(cards)` = exactly 2 cards, one rank `'A'` and one `value === 10`; `isBusted(total)` = total > 21; `canSplit(cards)` = 2 cards with equal `value` (so K+Q and 10+J are splittable).
  - `Math.random` occurs once (line 33) and nowhere else in `src/`.
- `src/lib/simulator.ts`: `class BlackjackGame`, `constructor(rules: BlackjackRules)` at line 20; line 22 `this.deck = new Deck(rules.deckCount);`; also creates `PlayerLogic`, `DealerLogic`, `HiLoCounter(rules.deckCount)`. `playHand()` (line ~139) first checks `this.deck.needsNewShoe(...)` and, if true, calls `this.deck.reset(rules.deckCount)` — a loaded fixed-order deck shorter than `floor(penetration × 52)` cards (26 at 0.5, 104 at 2) is therefore reshuffled before the first deal. Deal order is player, dealer, player, dealer. `private calculateResults(playerHands: Hand[], dealerHand: Hand): GameResult` at line 88 — tests reach it with TS bracket access `game['calculateResults'](hands, dealer)` (permitted on `private` members); do NOT change its visibility.
- `src/lib/simulation-worker.ts:46` `new BlackjackGame(rules)` — the only production construction site; must keep compiling and behaving identically with no edit.
- `src/lib/dealer-logic.ts`: `class DealerLogic`, `constructor(rules: BlackjackRules)`; `shouldDealerHit(dealerHand: Hand): boolean` = `total < 17` → true; `total === 17 && soft && rules.dealerHitsSoft17` → true; else false. Reads only `total`, `soft`.
- `src/lib/card-counter.ts`: `class HiLoCounter`, `constructor(totalDecks)`; `countCard(card)` adds Hi-Lo tag by rank (2–6 → +1; 7–9 → 0; 10/J/Q/K/A → −1) and increments `cardsDealt`; `countCards(cards)`; `getRunningCount()`; `getDecksRemaining()` = `max(0.5, (totalDecks*52 − cardsDealt)/52)`; `getTrueCount()` = running / decksRemaining; `getTrueCountInteger()` = `Math.round(getTrueCount())`; `reset(totalDecks)`; `getState()`.
- `src/App.tsx`: default export `App`; renders heading text `Blackjack Simulation Tool` (Typography h4); uses `useLocalStorage`; imports `runSimulationMultiThreaded` but only calls it on the Run button. `src/components/StrategyStatus.tsx`: `export function StrategyStatus({ rules = DEFAULT_RULES })`, pure display via `getStrategyData`. Imports use the `@/` alias.

### Settlement table (`docs/DESIGN.md` "Settlement"; `calculateResults` checks rows in this order, per hand)
| Condition | result | net (× hand bet) |
| --- | --- | --- |
| `surrendered` | loss | −0.5 |
| player `total > 21` | loss | −1 |
| dealer `total > 21` | win (`blackjack` if player `isBlackjack`) | +1 (+1.5 for blackjack) |
| player `isBlackjack`, dealer not | blackjack | +1.5 |
| dealer `isBlackjack`, player not | loss | −1 |
| player total > dealer total / < | win / loss | ±1 |
| equal totals (incl. both blackjack) | push | 0 |

`netWin` = sum over hands. A doubled hand has `bet: 2` and settles ±2.

### Known-wrong behaviour — must NOT be asserted by any test
Split-hand outcomes (SIM-01..04, e.g. split A+10 counted as blackjack), strategy lookup/selection (SIM-05, -06, -10, -15, -16), shoe counting (SIM-07), standard deviation (SIM-08), bet size (SIM-09), true-count rounding at .5 boundaries (SIM-13: `getTrueCountInteger`), mid-round shoe exhaustion (SIM-11), dealer drawing vs a lone natural (SIM-12).

### Contracts to implement (later milestones rely on these exact names)
- New module `src/lib/rng.ts`:
  - `export type Rng = () => number;` — returns a float in `[0, 1)`.
  - `export function createSeededRng(seed: number): Rng` — deterministic 32-bit PRNG (mulberry32): same seed → same sequence; every value in `[0, 1)`; no `Math.random`, no React/DOM imports, no per-call allocation.
- `Deck` (`src/lib/blackjack-engine.ts`):
  - `constructor(deckCount: number, rng: Rng = Math.random)` — `import type { Rng } from './rng'`; store as a `private readonly rng: Rng` field; `shuffle()` calls `this.rng()` in place of `Math.random()`. This default parameter is the ONLY `Math.random` text in the file (no comments mentioning it).
  - `loadCards(cards: Card[]): void` — replaces the undealt cards with a copy of `cards` such that successive `deal()` calls return `cards[0]`, `cards[1]`, … in order (store reversed, since `deal()` pops from the end); empties `discardPile`; does not mutate the argument. A later `reset()` rebuilds and shuffles a full shoe with `this.rng` as before.
  - No other behaviour change: default-constructed `Deck` deals `deckCount × 52` cards, shuffle algorithm and call count unchanged (one `rng()` call per swap, `i` from length−1 down to 1).
- `BlackjackGame` (`src/lib/simulator.ts`):
  - `export interface BlackjackGameOptions { rng?: Rng; deck?: Deck }` (in `simulator.ts`).
  - `constructor(rules: BlackjackRules, options: BlackjackGameOptions = {})` — `this.deck = options.deck ?? new Deck(rules.deckCount, options.rng);` (pass `options.rng` through so `Deck`'s default applies; never write `Math.random` in `simulator.ts`). An injected `deck` should have been built with `rules.deckCount` decks (the `HiLoCounter` assumes it).
  - `new BlackjackGame(rules)` behaves exactly as before.

### Test files (colocated; `*.test.ts` run in node, `*.test.tsx` in jsdom)
- `src/lib/rng.test.ts` — `createSeededRng`: determinism, range, different seeds differ.
- `src/lib/blackjack-engine.test.ts` — `HandCalculator` (totals, soft, multi-ace, bust, `isBlackjack`, `canSplit` incl. K+Q) and `Deck` (default ctor 52×N cards; same seed → identical deal order; `loadCards` order; `reset` after load restores a full shoe).
- `src/lib/dealer-logic.test.ts` — `shouldDealerHit` for S17 (`dealerHitsSoft17: false`) and H17 (`true`): totals 16/17/18, soft vs hard 17, soft 18.
- `src/lib/card-counter.test.ts` — `HiLoCounter` tags for every rank, running count over a sequence, `getDecksRemaining` value and 0.5 floor, `getTrueCount` (unrounded) on a non-boundary case, `reset`. Do not assert `getTrueCountInteger` at .5 boundaries.
- `src/lib/simulator.test.ts` — `calculateResults` for single non-split hands covering every Settlement row (+ doubled bet), via `game['calculateResults']`; `BlackjackGame` constructible with `{ rng }` and with `{ deck }` (e.g. two games with same seed produce identical first `playHand()` results). Do not assert anything about split hands, strategy decisions, shoes, std dev, or bet size.
- Exactly one `*.test.tsx` smoke test: preferred `src/App.test.tsx` rendering `<App />` and asserting `Blackjack Simulation Tool` is present. If `App` cannot render under jsdom without polyfills or source changes, use `src/components/StrategyStatus.test.tsx` rendering `<StrategyStatus />` instead. Never start a simulation.

### Docs
- `DEVELOPMENT.md` `## Testing` section (lines 31–40 at `18db3ae`, ends before `### Debugging the simulation`): remove the sentence `There is no automated test suite yet.`; document `pnpm test` (Vitest, single run), colocated `src/**/*.test.ts` (node) / `src/**/*.test.tsx` (jsdom), add `pnpm test` passes to the pre-PR checklist, replace the "Unit tests for deterministic logic would be welcome…" paragraph with how to write deterministic tests (`createSeededRng`, `new Deck(n, rng)`, `deck.loadCards(...)`, `new BlackjackGame(rules, { rng } | { deck })`, the reshuffle threshold `floor(penetration × 52)`), and the no-`Worker`-in-jsdom rule. Leave `### Debugging the simulation` and other sections unchanged.
- `docs/ISSUES.md`: delete the whole `### BLD-02 No tests; simulation is not reproducible` entry (heading through the line before `### BLD-03`, lines 365–371 at `18db3ae`). Leave other lines that mention BLD-02 (line 42 Fix groups bullet, line 378 `deps: BLD-01, BLD-02`) unchanged.

## Constraints
- pnpm only (never npm/yarn). Add exactly these devDependencies and nothing else: `vitest`, `jsdom`, `@testing-library/react`, `@testing-library/dom`. Install with `pnpm add -D vitest@^5.1.2 jsdom@^31.3.0 @testing-library/react@^16.3.3 @testing-library/dom@^10.4.2`; commit `package.json` and `pnpm-lock.yaml` together. `dependencies` unchanged.
- `package.json` script `"test": "vitest run"` (non-watch). Other scripts unchanged.
- Vitest config in a new root `vitest.config.ts` that merges the existing `vite.config.ts` (`mergeConfig(viteConfig, defineConfig({ test: { … } }))`) so the `@` alias and React plugin apply; `test.projects` with two inline projects (`extends: true`): name `unit`, `environment: 'node'`, `include: ['src/**/*.test.ts']`; name `dom`, `environment: 'jsdom'`, `include: ['src/**/*.test.tsx']`. Do not edit `vite.config.ts` or `tsconfig.json`.
- No behaviour change: do not fix any simulation or UI bug. Do not modify `src/components/**`, `src/App.tsx`, `src/main.tsx`, `src/lib/simulation-worker.ts`, `src/lib/multi-threaded-simulator.ts`, `src/lib/player-logic.ts`, `src/lib/dealer-logic.ts`, `src/lib/card-counter.ts`, `src/lib/strategy-*.ts`, `src/lib/types.ts`, `src/lib/utils.ts`. Production source edits are limited to `src/lib/blackjack-engine.ts`, `src/lib/simulator.ts`, new `src/lib/rng.ts`.
- `Math.random` text appears in `src/` only once: the `Deck` constructor default in `src/lib/blackjack-engine.ts`.
- Hot path: RNG injection adds no per-card or per-shuffle-step allocation (no closures/arrays/objects created per `rng()` call or per `deal()`); keep the existing swap code.
- `src/lib/**` non-test files must not import React, react-dom, Testing Library, or touch DOM globals.
- Tests must pass against current behaviour and assert only currently-correct logic (see Known-wrong list).
- Test files import Vitest APIs explicitly from `'vitest'`; type-check clean (`tsc --noEmit` count stays 34); lint clean.
- Code style: TypeScript, 2-space indent, single quotes in `src/lib`; modules inside `src/lib/` import each other relatively (`./rng`); across directories use `@/`. Minimal comments.
- No pushing. Commit locally only.

## Assumptions
- Network access to the npm registry is available for `pnpm add`.
- `skipLibCheck: true` suppresses any type issues inside Vitest/Testing Library `.d.ts` files without adding `@types/node`.
- `App` renders under jsdom (MUI, `useLocalStorage`) without a simulation being started; if not, the `StrategyStatus` fallback applies.

## Out of scope
- Regression tests for individual SIM/WRK/UI bugs; scripted-deck playHand scenario tests; seeded Monte Carlo baseline tests (later milestones).
- Fixing any bug, including type errors (BLD-01), PERF-02 deck rebuild, CI (BLD-03), coverage tooling, `@testing-library/jest-dom`, `@testing-library/user-event`.
- Editing `docs/DESIGN.md`, `README.md`, `CLAUDE.md`, or any `docs/ISSUES.md` line other than the BLD-02 entry.

## Definition of Done (project)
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
# Math.random nowhere else in src
cmd: grep -rl 'Math.random' src
expect: src/lib/blackjack-engine.ts
# BLD-02 closed
cmd: ! grep -q '^### BLD-02 ' docs/ISSUES.md
expect: exit 0
# test script is a single run
cmd: node -p "require('./package.json').scripts.test"
expect: vitest run
# runtime dependencies unchanged
cmd: node -p "Object.keys(require('./package.json').dependencies).join(',')"
expect: @emotion/react,@emotion/styled,@mui/icons-material,@mui/material,@phosphor-icons/react,react,react-dom,react-error-boundary,recharts
# devDependencies added
cmd: node -p "['vitest','jsdom','@testing-library/react','@testing-library/dom'].every(d => d in require('./package.json').devDependencies)"
expect: true
# seeded PRNG exported
cmd: grep -c 'export function createSeededRng' src/lib/rng.ts
expect: 1
# characterisation test files present
cmd: ls src/lib/rng.test.ts src/lib/blackjack-engine.test.ts src/lib/dealer-logic.test.ts src/lib/card-counter.test.ts src/lib/simulator.test.ts | wc -l
expect: 5
# exactly one component smoke test
cmd: find src -name '*.test.tsx' | wc -l
expect: 1
# src/lib has no React/DOM-library imports
cmd: grep -rlE "from ['\"](react|react-dom|@testing-library/[a-z]+)['\"]" src/lib | wc -l
expect: 0
# app/UI and untouched lib modules unchanged
cmd: git diff --quiet 18db3ae2e59e9919504fbeb2dbaa3e32bb7c05e4 -- src/components src/App.tsx src/main.tsx src/lib/simulation-worker.ts src/lib/multi-threaded-simulator.ts src/lib/player-logic.ts src/lib/dealer-logic.ts src/lib/card-counter.ts src/lib/types.ts src/lib/utils.ts src/lib/strategy-loader.ts src/lib/strategy-registry.ts vite.config.ts tsconfig.json
expect: exit 0
# docs: no-test-suite sentence removed
cmd: grep -c 'There is no automated test suite yet' DEVELOPMENT.md || true
expect: 0
# docs: pnpm test documented
cmd: grep -q 'pnpm test' DEVELOPMENT.md
expect: exit 0
# hot path
manual: Deck shuffle/deal allocate nothing new per card or per rng() call compared to 18db3ae (rng stored as a field, called directly).
```
