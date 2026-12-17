# issue-fixes-m4 — Brief

## Goal
Fix the run loop and worker orchestration (issues SIM-07, SIM-11, SIM-14, SIM-17, WRK-01, WRK-02, WRK-03, WRK-04, WRK-05, WRK-06, PERF-01, PERF-02, PERF-05): runs count complete shoes correctly, fail and cancel cleanly, report live statistics and the real worker count, and drop per-round overhead in the loop and `Deck`. Update docs and delete the thirteen issue entries from `docs/ISSUES.md`.

## Context

### Repository
- Root: `/home/john/projects/blackjack-simulator`. Working branch `milestone/4-run-loop-workers`. Never push.
- Package manager: pnpm (never npm/yarn). Node v26 (has global `navigator` with `hardwareConcurrency`, global `DOMException`; no global `Worker`).
- Stack: React 19, MUI 9.6, TypeScript ~6.0, Vite, Vitest 5.1, ESLint 10.
- Line numbers below were read at commit `01bd1714ac5e4224e3e5f005bc65f56a5f2af87a`; any edit shifts them. Re-locate with `grep -n` before editing. `docs/ISSUES.md` line refs (`path:line`) are against an older commit `e91c7a0` and are stale; ignore them.

### Commands (run from repo root)
| Command | Purpose |
| --- | --- |
| `pnpm test` | `vitest run`; all tests (about 20 s; includes the Monte Carlo test) |
| `pnpm exec vitest run <path>` | one test file |
| `pnpm exec tsc --noEmit` | type-check (also `pnpm run typecheck`) |
| `pnpm run lint` | ESLint |
| `pnpm run build` | `tsc --noEmit && vite build` |

Baseline at `01bd171`: lint, tsc, tests (14 files, 95 tests) all pass.

### Test setup
- `vitest.config.ts`: project `unit` = `src/**/*.test.ts` in node env; project `dom` = `src/**/*.test.tsx` in jsdom.
- Globals off: import `describe`, `it`, `expect`, `vi`, `afterEach`, `beforeEach` from `'vitest'`.
- Component tests: call `cleanup()` from `@testing-library/react` in `afterEach`; wrap MUI renders in `<ThemeProvider theme={appTheme}>` (`appTheme` from `@/theme`) when asserting styles (see `src/components/PerformanceStats.test.tsx`).
- Neither node nor jsdom has `Worker`. Component tests must never run a real simulation; mocking `@/lib/multi-threaded-simulator` with `vi.mock` is allowed.
- Orchestration tests: stub `Worker` with `vi.stubGlobal('Worker', FakeWorker)` in a node-env `*.test.ts` (FakeWorker records `postMessage` calls and `terminate()`, and lets the test fire `onmessage({ data })` / `onerror(...)`), and/or test logic factored out of the worker entry. Restore with `vi.unstubAllGlobals()` in `afterEach`. `navigator.hardwareConcurrency` can be stubbed with `vi.stubGlobal('navigator', { hardwareConcurrency: N })`.
- Deterministic tools (milestone 1): `createSeededRng(seed)` in `src/lib/rng.ts` returns `Rng` (`() => number` in [0,1)); `new Deck(deckCount, rng)`; `deck.loadCards(cards)` (deal returns `cards[0]` first); `new BlackjackGame(rules, { rng })` or `{ deck }`.
- `DEFAULT_RULES` (`src/lib/types.ts`): 6 decks, penetration 2, H17, DAS, no RSA, no HSA, no surrender. Reshuffle threshold = `Math.floor(penetration * 52)` = 104 cards of 312; about 40 rounds per shoe.

### Files in scope and current state (at `01bd171`)
- `src/lib/blackjack-engine.ts` (120 lines): `Deck` lines 4-77. Fields `cards: Card[]`, `discardPile: Card[]`, `rng`. `initialize(deckCount)` builds `deckCount*52` cards; `shuffle()` Fisher-Yates over `cards` with `this.rng`; `deal()` throws `'Cannot deal from empty deck - ...'` when empty, else `cards.pop()` and pushes to `discardPile`; `loadCards(cards)` sets `this.cards = cards.slice().reverse()`; `hasEnoughCards(count)`; `needsNewShoe(penetration, totalDecks)` = `cards.length < Math.floor(penetration*52)`; `getRemainingCards()`; `reset(deckCount)` rebuilds the array and shuffles (PERF-02).
- `src/lib/player-logic.ts`: `performSplit` (~line 134), `performDouble` (~161), `performHit` (~176) each throw `'Not enough cards to complete ...'` when `!deck.hasEnoughCards(n)`, then call `deck.deal()` and `cardCounter.countCard(card)`.
- `src/lib/dealer-logic.ts` `playDealerHand` (~line 22): throws `'Not enough cards for dealer to complete hand'` when `!deck.hasEnoughCards(1)`.
- `src/lib/card-counter.ts` `HiLoCounter`: `countCard(card)`, `countCards(cards)`, `reset(totalDecks)` (running count 0, cardsDealt 0), `getTrueCountInteger()`; decks remaining = `(totalDecks*52 - cardsDealt)/52`, min 0.5. Do not change this file.
- `src/lib/simulator.ts` (321 lines): `BlackjackGame` (lines 14-286). Constructor sets `this.stats.totalShoes = 1` (line 36; SIM-07); unused fields `completedShoes`, `currentShoeHands`. `playHand()` (line 147): at round start, if `deck.needsNewShoe(...)` then `stats.totalShoes++`, `deck.reset`, `cardCounter.reset`; then deals 4 cards, counts them, plays the round, `updateStats`. `getStats()` returns `{ ...this.stats }` (shallow copy). `resetStats()` (line 283) replaces `this.stats` while `PlayerLogic` keeps the old reference (SIM-14; unused). `runSimulation(rules, targetShoes=1000, onProgress?)` (line 288): `async` with no `await`, loop `while (game.getStats().totalShoes < targetShoes)` copying stats twice per round (PERF-01), progress every `max(1, floor(targetShoes/100))` shoes capped at 99, sets `standardDeviation = |net|/sqrt(hands)`, final `onProgress(100, finalStats)`.
- `src/lib/simulation-worker.ts` (121 lines): exports `WorkerMessage { type: 'start'|'progress'|'complete'|'error'; workerId; data?: any }`, `SimulationTask { rules; targetShoes; workerId }`, `PartialStats` (12 fields: totalHands, totalShoes, wins, losses, pushes, blackjacks, surrenders, doubles, splits, netWinnings, trueCountFrequency, trueCountStats). Top level assigns `self.onmessage`: posts `start` `{ targetShoes }`; loop with `maxIterations = targetShoes * 100` guard that silently breaks (SIM-17); `progress` `{ progress, partialStats }` every 1% of its shoes; `complete` `{ partialStats }`; `error` `{ error: message }` on exception. `extractPartialStats(stats)` copies the 12 fields (maps by reference).
- `src/lib/multi-threaded-simulator.ts` (282 lines): line 2 imports `WorkerMessage, SimulationTask, PartialStats` from `'./simulation-worker'` without `import type` (WRK-06). `calculateBetSize` (lines 4-14, caps at 8; used for `betAmount` when merging; G-BET, out of scope, keep as is). `MultiThreadedSimulator`: constructor default `workerCount = Math.min(navigator.hardwareConcurrency || 4, 8)`; `runSimulation(rules, targetShoes, onProgress?, abortSignal?)`: abort listener without `once`/removal and no pre-aborted check (WRK-02); `effectiveWorkerCount = Math.min(this.workerCount, targetShoes)` with no validation (WRK-05; 0 never settles, NaN throws); creates `new Worker(new URL('./simulation-worker.ts', import.meta.url), { type: 'module' })`; shoes split `floor(target/n)` each, first `target % n` get one extra (keep); `handleProgress` passes empty stats (WRK-03); `combineStats` sums counters and merges true-count maps key by key; `convertToSimulationStats` derives winRate (wins/(wins+losses)*100), houseEdge (-net/hands*100), standardDeviation (|net|/sqrt(hands)); `abort()` terminates without settling. `runSimulationMultiThreaded(rules, targetShoes=1000, onProgress?, abortSignal?)` (line 263): no `Worker` → `runSimulation` from `./simulator` (dynamic import); otherwise on any rejection re-runs everything with `runSimulation` on the main thread, ignoring abort (WRK-01).
- `src/lib/types.ts` (87 lines): `BlackjackRules`, `SimulationConfig`, `Card`, `Hand`, `GameResult`, `TrueCountStats`, `SimulationStats`, `DEFAULT_RULES`, `DEFAULT_SIMULATION_CONFIG` (`shoeCount: 100000`), `VALID_PENETRATIONS`. No `any`.
- `src/App.tsx` (213 lines): `handleStartSimulation` (line 43): Stop branch aborts, sets `isSimulating=false`, `abortController=null`, shows `"Simulation stopped"` info notice; run calls `runSimulationMultiThreaded(rules, simulationConfig.shoeCount, cb, controller.signal)`; cb ignores when aborted and sets `currentStats` only when `stats.totalHands > 0`; bare `catch {}` shows `"Simulation failed. Please try again."` (WRK-01); `finally` resets `isSimulating`/`abortController`. Line 142 caption `Multi-threaded simulation using {navigator.hardwareConcurrency || 4} CPU cores`. Line 182 `isMultiThreaded={true}` to `PerformanceStats`. Renders `SimulationProgress` when `isSimulating || currentStats`.
- `src/components/SimulationProgress.tsx` (91 lines): props `progress, isRunning, currentStats?`; stats grid (Total Hands, Shoes Played, Win Rate, Net Winnings) renders when `currentStats` is set; line 85 caption `Multi-threaded processing on {navigator.hardwareConcurrency || 4} CPU cores`.
- `src/components/PerformanceStats.tsx` (65 lines): props `startTime?, endTime?, totalHands, isMultiThreaded`; line 16 `estimatedSpeedup = isMultiThreaded ? navigator.hardwareConcurrency || 4 : 1`; third tile label `CPU Cores`. Test `src/components/PerformanceStats.test.tsx` renders it with `isMultiThreaded={false}`.
- `src/lib/monte-carlo.test.ts`: `new BlackjackGame(rules, { rng: createSeededRng(12345) })`, loop `while (game.getStats().totalShoes <= 200000) game.playHand();`, bands H17 edge 0.52..0.76, S17 edge 0.31..0.55, blackjack % 4.4..4.7.
- Other tests touching changed APIs: `src/lib/blackjack-engine.test.ts` (Deck tests incl. `'throws when dealing from an exhausted deck'`, `'restores a full shoe on reset'`), `src/lib/simulator.test.ts` (scripted decks via `loadCards` padded with 100-110 extra cards; seeded-equality tests), `src/App.test.tsx` (renders heading).
- Docs: `docs/DESIGN.md` sections under `## Running a simulation` (`### Starting`, `### Splitting the work`, `### Messages`, `### Progress`, `### Merging results`, `### Cancelling`), `## Playing a round` step 1 and `### Deck`, `## UI` table, `## Known issues`; `README.md` lines 3, 5, 51, 61; `CLAUDE.md` `## Gotchas` line `Worker count is capped at \`min(hardwareConcurrency, 8)\`.`; `DEVELOPMENT.md` `#### Writing deterministic tests` and `### Debugging the simulation`; `docs/ISSUES.md`.

## Contracts (binding: names and behaviour shared across steps)

### Worker protocol types — `src/lib/types.ts` (WRK-06)
```ts
export interface SimulationTask { rules: BlackjackRules; targetShoes: number; workerId: number; }
export interface PartialStats {
  totalHands: number; totalShoes: number; wins: number; losses: number; pushes: number;
  blackjacks: number; surrenders: number; doubles: number; splits: number; netWinnings: number;
  trueCountFrequency: Record<number, number>; trueCountStats: Record<number, TrueCountStats>;
}
export type WorkerMessage =
  | { type: 'start'; workerId: number; data: { targetShoes: number } }
  | { type: 'progress'; workerId: number; data: { progress: number; partialStats: PartialStats } }
  | { type: 'complete'; workerId: number; data: { partialStats: PartialStats } }
  | { type: 'error'; workerId: number; data: { error: string } };
```
- These three are removed from `simulation-worker.ts`. Nothing imports from `./simulation-worker`. Main-thread modules import them with `import type`.

### Deck — `src/lib/blackjack-engine.ts` (SIM-11, PERF-02)
- `constructor(deckCount: number, rng: Rng = Math.random)` unchanged. Builds the `deckCount*52` card objects once; shuffles in place with `rng` (Fisher-Yates); deals by index. No `discardPile`; no per-shuffle array rebuild.
- `reset(deckCount)`: returns every built card to the shoe and reshuffles in place; rebuilds only if `deckCount` differs from the built count. After `loadCards`, `reset` restores a full `deckCount*52` shoe.
- `startRound(): void` (new): cards dealt before this call are discards; cards dealt after it are in play.
- `onMidRoundReshuffle: ((inPlay: readonly Card[]) => void) | null` (new public field, default `null`).
- `deal(): Card` never throws. When no undealt card remains: the discards (cards dealt before the latest `startRound()`) are shuffled with `rng` and become the undealt cards; in-play cards stay out of the shoe; `onMidRoundReshuffle?.(inPlay)` is called; then the next card is dealt. If there are no discards (only after `loadCards` with a short script or with no `startRound()` call), reshuffle the full built shoe instead, call the listener the same way, and deal.
- `loadCards(cards)`: undealt cards become a copy of `cards`, dealt `cards[0]` first; clears dealt/in-play bookkeeping; does not mutate the input.
- Unchanged: `shuffle()` (reshuffles the undealt cards in place), `hasEnoughCards(count)`, `needsNewShoe(penetration, totalDecks)`, `getRemainingCards()`.
- `player-logic.ts` and `dealer-logic.ts`: delete the `hasEnoughCards` guards and their `throw new Error('Not enough cards ...')` lines; nothing else changes there.

### BlackjackGame and shared loop — `src/lib/simulator.ts` (SIM-07, SIM-11, SIM-14, SIM-17, PERF-01, WRK-01)
- Shoe semantics: a shoe is complete when, after a round, `deck.needsNewShoe(penetration, deckCount)` is true. `stats.totalShoes` = completed shoes, starts at 0. A run of N shoes plays exactly N complete shoes, reports `totalShoes === N`, and plays no round of shoe N+1. `penetration` = decks left undealt at reshuffle (unchanged).
- Constructor: `stats.totalShoes` stays 0 (delete `this.stats.totalShoes = 1`); sets `deck.onMidRoundReshuffle = (inPlay) => { cardCounter.reset(rules.deckCount); cardCounter.countCards(inPlay); }` so the counter matches the reshuffled shoe (the caller of `deal()` then counts the returned card as usual). Delete unused fields `completedShoes`, `currentShoeHands`.
- `playHand()`: (1) if `deck.needsNewShoe(...)` at round start (only possible after `loadCards` with a short script): `deck.reset`, `cardCounter.reset`, no shoe counted; (2) `deck.startRound()`; (3) play and settle the round as today; (4) after `updateStats`, if `deck.needsNewShoe(...)`: `stats.totalShoes++`, `deck.reset(deckCount)`, `cardCounter.reset(deckCount)`. A mid-round reshuffle never counts a shoe.
- `getCompletedShoes(): number` (new): returns `stats.totalShoes` without copying.
- `getStats()` unchanged (shallow copy); call it only when emitting progress or final results, never per round.
- `resetStats()` deleted.
- `export function playShoes(game: BlackjackGame, targetShoes: number, onShoeComplete?: (completedShoes: number) => void): void` (new): calls `game.playHand()` while `game.getCompletedShoes() < targetShoes`; after a round that completed a shoe, calls `onShoeComplete(game.getCompletedShoes())`. No iteration guard. The single loop used by the worker task, `runSimulation`, and `monte-carlo.test.ts`.
- `export async function runSimulation(rules, targetShoes = 1000, onProgress?, abortSignal?): Promise<SimulationStats>`: the no-`Worker` main-thread path. If `abortSignal?.aborted` on entry or before any batch: reject `new DOMException('Simulation aborted', 'AbortError')`. Plays in batches of at most 200 shoes via `playShoes(game, Math.min(done + batch, targetShoes))`; after each batch calls `onProgress(Math.min(completed / targetShoes * 100, 99), stats)` (stats from `getStats()` with derived fields) and yields with `await new Promise((r) => setTimeout(r, 0))`. At the end sets `standardDeviation = |net|/sqrt(hands)` (unchanged formula), calls `onProgress(100, finalStats)`, resolves `finalStats`.

### Worker task — `src/lib/worker-task.ts` (new) and `src/lib/simulation-worker.ts`
- `export function runWorkerTask(task: SimulationTask, post: (message: WorkerMessage) => void): void` in `src/lib/worker-task.ts` (no top-level side effects): posts `start` `{ targetShoes }`; creates `BlackjackGame(task.rules)`, `initialize()`; `playShoes(game, task.targetShoes, cb)` where cb posts `progress` `{ progress: Math.min(completed / targetShoes * 100, 99), partialStats }` every `Math.max(1, Math.floor(targetShoes / 100))` completed shoes; then posts `complete` `{ partialStats }`; on exception posts `error` `{ error: message }` (`'Unknown error'` for non-`Error`). `partialStats` holds the 12 `PartialStats` fields; maps passed by reference (postMessage clones them; tests' fake `post` must `structuredClone`).
- `simulation-worker.ts`: only `import type` of the types, imports `runWorkerTask`, and assigns `self.onmessage = (e: MessageEvent<SimulationTask>) => runWorkerTask(e.data, (m) => self.postMessage(m));`.

### Orchestration — `src/lib/multi-threaded-simulator.ts` (WRK-01..WRK-05, PERF-05)
- `export function isMultiThreadedSupported(): boolean` → `typeof Worker !== 'undefined'`.
- `export function getEffectiveWorkerCount(targetShoes: number): number`: `1` when `!isMultiThreadedSupported()`; else `Math.max(1, Math.min(globalThis.navigator?.hardwareConcurrency || 4, 8, targetShoes))`; when `targetShoes` is not a valid count (see validation) use `Math.min(hardwareConcurrency || 4, 8)`. This equals the number of workers a run creates.
- Validation (WRK-05): `targetShoes` valid iff `Number.isInteger(targetShoes) && targetShoes >= 1`. Invalid → returned promise rejects with `RangeError` whose message contains `targetShoes`; no `Worker` constructed.
- `runSimulationMultiThreaded(rules, targetShoes = 1000, onProgress?, abortSignal?)`, in order: validate → if `abortSignal?.aborted` reject `DOMException` named `AbortError` → if `!isMultiThreadedSupported()` return `runSimulation(rules, targetShoes, onProgress, abortSignal)` → else return `new MultiThreadedSimulator().runSimulation(...)`. No catch-and-re-run; worker failures reject to the caller.
- `MultiThreadedSimulator.runSimulation`: same validation and pre-abort checks; worker count `Math.min(this.workerCount, targetShoes)`; default `workerCount = Math.min(globalThis.navigator?.hardwareConcurrency || 4, 8)` floored at 1; shoe split unchanged. Settles exactly once; on settle terminates all workers and removes the abort listener. Abort listener registered with `{ once: true }`; abort → terminate workers, reject `new DOMException('Simulation aborted', 'AbortError')`. `error` message or `worker.onerror` → terminate all, reject `new Error(\`Worker ${id} error: ${message}\`)`. Messages arriving after settle are ignored.
- Live stats (WRK-03, PERF-05): keep the latest `PartialStats` per `workerId` (from `progress` and `complete`; replace, never add). On each `progress` message call `onProgress(Math.min(averageWorkerProgress, 99), toSimulationStats(sum of latest snapshots))`. When all workers sent `complete`: final = `toSimulationStats(sum of complete snapshots)`; call `onProgress(100, final)`; resolve `final`. Summation rules are today's `combineStats` (counters summed, maps merged key by key, `betAmount` from this file's `calculateBetSize`), derived fields as today's `convertToSimulationStats`.

### UI — `src/App.tsx`, `src/components/SimulationProgress.tsx`, `src/components/PerformanceStats.tsx` (WRK-01..WRK-04)
- No reference to `hardwareConcurrency` in `src/App.tsx` or `src/components/` (tests included).
- `App` imports `runSimulationMultiThreaded`, `getEffectiveWorkerCount`, `isMultiThreadedSupported` from `@/lib/multi-threaded-simulator`.
- Caption under "Simulation Control": if `isMultiThreadedSupported()`: `` `Multi-threaded simulation using ${n} ${n === 1 ? 'worker' : 'workers'}` `` with `n = getEffectiveWorkerCount(simulationConfig.shoeCount)`; else `Single-threaded simulation (Web Workers unavailable)`.
- On start, App stores the run's `workerCount = getEffectiveWorkerCount(shoeCount)` and `isMultiThreaded = isMultiThreadedSupported()` in state and passes both to `SimulationProgress` and `PerformanceStats`.
- Stop: `abortController.abort()` and the `"Simulation stopped"` info notice; `isSimulating`/`abortController` are reset in `finally`. `catch (error)`: if `error` has `name === 'AbortError'` → no further notice; else `showNotice(\`Simulation failed: ${error instanceof Error ? error.message : String(error)}\`, "error")`. Cleanup in `finally` only if this run's controller is still the current one (e.g. a ref), so a stopped run never alters a newer run's state. Progress callback ignores calls once its controller is aborted; sets `progress` and, when `stats.totalHands > 0`, `currentStats`.
- `SimulationProgress`: new required props `workerCount: number`, `isMultiThreaded: boolean`. Running caption: `` `Multi-threaded processing on ${workerCount} ${workerCount === 1 ? 'worker' : 'workers'}` `` or `Single-threaded processing`. Stats grid unchanged (now fed by live stats).
- `PerformanceStats`: new required prop `workerCount: number` (keep `isMultiThreaded`); third tile label `Workers`, value `isMultiThreaded ? workerCount : 1`.

## Constraints
- `src/lib` imports no React and no DOM APIs (`document`, `window`); `DOMException`, `setTimeout`, `globalThis.navigator` are allowed.
- No behaviour change outside the thirteen issues. Keep: shoe split across workers, `calculateBetSize` copies (G-BET), standard-deviation formula (SIM-08), true-count rounding, strategy selection, injectable RNG and `loadCards` scripted-deck support (all existing tests keep passing except `'throws when dealing from an exhausted deck'`, which is replaced by a never-throws test).
- Hot path: the per-round loop never copies the stats object; `getStats()` only on progress/final emission.
- `src/lib/monte-carlo.test.ts`: seed `12345`, shoe count `200000` (literal appears exactly once), and all six band bounds unchanged. Only the loop line changes, to `playShoes(game, 200000)` (or equivalent with that literal). It must still pass; measured values may shift within the bands.
- MUI: styling through `sx` only, following patterns already in each file; no new system props (`mt=`, `fontWeight=`, etc.) on `Typography`/`Stack`/`Box`, no `inputProps=`.
- TypeScript: no `any` in `src/lib/types.ts`; worker messages handled by narrowing on `type`.
- Imports: `@/` alias across directories; relative paths within `src/lib`.
- Docs (DOC-02): `docs/DESIGN.md` sections `### Starting`, `### Splitting the work` (worker count formula), `### Messages`, `### Progress`, `### Merging results`, `### Cancelling`, `## Playing a round` step 1, `### Deck`, the `## UI` table rows for `SimulationProgress` and `PerformanceStats`, and the overview sentence calling the main-thread path a "fallback" describe the new behaviour; delete the three `## Known issues` bullets starting `- **Shoe count.**`, `- **No live statistics.**`, `- **Fallback re-runs everything**`; no remaining text says the promise "never settles". `README.md`: line 3 shoe range stays 1 to 100 million (now true); line 5 says runs use up to 8 Web Workers instead of "your CPU cores"; line 61 replaces "CPU cores used" with the number of workers used. `CLAUDE.md` Gotchas worker-count line becomes `` Worker count is `min(hardwareConcurrency || 4, 8, shoeCount)`; 1 (main thread) when `Worker` is unavailable. `` `DEVELOPMENT.md`: update `#### Writing deterministic tests` (reshuffle now after a round; `playShoes`) and `### Debugging the simulation` (`runSimulation` signature) where they no longer match.
- `docs/ISSUES.md`: delete the thirteen entries `### SIM-07`, `### SIM-11`, `### SIM-14`, `### SIM-17`, `### WRK-01` … `### WRK-06`, `### PERF-01`, `### PERF-02`, `### PERF-05` (heading through the line before the next `### `/`## `/`---`); delete the `` - `G-RUN` = ... `` bullet; in `### DOC-01` delete the two sub-bullets citing `README.md:3` (SIM-07) and `README.md:61` (WRK-04). Leave every other entry and the `## WRK` / `## PERF` section headings intact. 22 `### ` headings remain.
- Do not modify `docs/issue-fixes-m1-*`, `-m2-*`, `-m3-*`, `docs/issue-fixes-project-*`.
- Never push. Never run a formatter or auto-fixer on `docs/issue-fixes-m4-*.md`.

## Assumptions
- Milestones 1-3 are merged on this branch (`rng.ts`, `Deck.loadCards`, `BlackjackGame` options, Vitest, CI, `Hand.fromSplit`/`splitAces`, Monte Carlo test).
- The mid-round shoe exhaustion path is essentially unreachable with real shoes (max 22 cards per round vs 26 minimum); it is exercised only by scripted-deck tests.
- Changing the reshuffle algorithm (in-place) changes seeded card sequences; no existing test pins a specific seeded sequence across a reshuffle.

## Out of scope
- SIM-08 (standard deviation), SIM-09/G-BET (three `calculateBetSize` copies), SIM-10, SIM-13, PERF-03, PERF-04, all UI-*, BLD-*, other DOC-01 bullets, DOC-02 entry text.
- Seeded/reproducible runs from the UI; changing how shoes are split across workers; changing `penetration` semantics.
- Automatic re-run on the main thread after a worker failure (removed, not replaced).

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
# other issue entries kept
cmd: grep -cE '^### ' docs/ISSUES.md
expect: 22
# resetStats removed
cmd: ! grep -rq 'resetStats' src
expect: exit 0
# deck has no discard pile
cmd: ! grep -q 'discardPile' src/lib/blackjack-engine.ts
expect: exit 0
# no card-exhaustion throws
cmd: ! grep -rqE 'Not enough cards|Cannot deal from empty deck' src/lib
expect: exit 0
# loop conditions do not copy stats
cmd: ! grep -rqE 'while \(.*getStats\(\)' src/lib
expect: exit 0
# worker entry not imported
cmd: ! grep -rq "from './simulation-worker" src
expect: exit 0
# no any in types.ts
cmd: ! grep -qw 'any' src/lib/types.ts
expect: exit 0
# protocol types imported as types on the main thread
cmd: grep -qE "^import type .*from './types'" src/lib/multi-threaded-simulator.ts
expect: exit 0
# Monte Carlo seed and bands unchanged
cmd: grep -cF -e 'createSeededRng(12345)' -e '(0.52)' -e '(0.76)' -e '(0.31)' -e '(0.55)' -e '(4.4)' -e '(4.7)' src/lib/monte-carlo.test.ts
expect: 9
# Monte Carlo shoe count unchanged
cmd: grep -c '200000' src/lib/monte-carlo.test.ts
expect: 1
# DESIGN known issues removed
cmd: ! grep -qE '^- \*\*(Shoe count|No live statistics|Fallback re-runs everything)' docs/DESIGN.md
expect: exit 0
# DESIGN no longer says abort never settles
cmd: ! grep -q 'never settles' docs/DESIGN.md
expect: exit 0
# README no longer claims CPU cores used
cmd: ! grep -q 'CPU cores used' README.md
expect: exit 0
# run behaviour check
manual: Run `pnpm run dev`. (1) Simulate 1 shoe at default rules: about 40 hands and 1 shoe reported. (2) Simulate 100,000 shoes: hands, shoes, win rate and net update live during the run and the worker count shown is at most 8. (3) Start a long run, click Stop, then start again: both actions work and no stale results appear.
```
