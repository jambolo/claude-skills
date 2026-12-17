# issue-fixes-m5 — Brief

## Goal
Make reported statistics and the betting-returns analysis mathematically correct and consistently labelled (issues SIM-08, SIM-09, SIM-13, PERF-03, PERF-04, UI-08, UI-09, UI-10, UI-12): real standard deviation plus house-edge standard error, one bet-spread implementation in `src/lib/betting.ts`, floored true count, allocation-free Hi-Lo tag, derived rates computed only on read, honest outcome denominators, betting totals over all true counts, one unit label. Add tests, update docs, delete the nine issue entries from `docs/ISSUES.md`.

## Context

### Repository
- Root: `/home/john/projects/blackjack-simulator`. Working branch `milestone/5-statistics-betting`. Never push.
- Package manager: pnpm 10 (never npm/yarn). Node v26.
- Stack: React 19, MUI 9.6, TypeScript ~6.0, Vite, Vitest, ESLint 10 (`eslint.config.js`; `no-explicit-any` and `no-unused-vars` off).
- Line numbers below were read at commit `13ca9e54d835eef3d957389c293589747e707eb6`; any edit shifts them. Re-locate with `grep -n` before editing. `path:line` refs inside `docs/ISSUES.md` are against older commit `e91c7a0` and are stale; ignore them.

### Commands (run from repo root)
| Command | Purpose |
| --- | --- |
| `pnpm test` | `vitest run`; all tests (about 20 s; includes the Monte Carlo test) |
| `pnpm exec vitest run <path>` | one test file |
| `pnpm exec tsc --noEmit` | type-check, test files included (also `pnpm run typecheck`) |
| `pnpm run lint` | ESLint |
| `pnpm run build` | `tsc --noEmit && vite build` |

Baseline at `13ca9e5`: lint clean, tsc clean, tests 18 files / 131 tests pass.

### Test setup
- `vitest.config.ts`: `src/**/*.test.ts` run in node; `src/**/*.test.tsx` run in jsdom.
- Globals off: import `describe`, `it`, `expect`, `vi`, `afterEach`, `beforeEach` from `'vitest'`.
- Component tests: `cleanup()` from `@testing-library/react` in `afterEach`; wrap renders in `<ThemeProvider theme={appTheme}>` (`appTheme` from `@/theme`, `ThemeProvider` from `@mui/material`) when asserting colours. Pattern: `src/components/BettingReturns.test.tsx` (asserts `window.getComputedStyle(el).color`: success green `rgb(46, 125, 50)`, error red `rgb(211, 47, 47)`, text.secondary `rgba(0, 0, 0, 0.6)`). Switch MUI tabs with `fireEvent.click(screen.getByRole('tab', { name: '<label>' }))`.
- Component tests never run a simulation (no `Worker` in node/jsdom).
- Deterministic tools: `createSeededRng(seed)` in `src/lib/rng.ts`; `new BlackjackGame(rules, { rng })` or `{ deck }`; `deck.loadCards(cards)`; `playShoes(game, n)` (exported from `src/lib/simulator.ts`) plays exactly n complete shoes. `DEFAULT_RULES` (`src/lib/types.ts`): 6 decks, penetration 2, H17, DAS, no RSA/HSA/surrender; about 40 rounds per shoe; 2000 shoes take well under 1 s.
- Orchestration tests (`src/lib/multi-threaded-simulator.test.ts`) stub `Worker` with a `FakeWorker` and build `PartialStats` with a local `snap(totalHands, extra)` helper and `TrueCountStats` with `tcs(hands)`; `src/lib/worker-task.test.ts` asserts the exact sorted key list `FIELDS` of posted `partialStats` (12 keys today).

### Domain conventions (keep)
- `netWinnings` and every per-round `netWin` are in initial-bet units (1-unit initial bet; doubles/splits raise a round's stake).
- `totalHands` counts rounds, not split hands. `wins`/`losses`/`pushes`/`blackjacks` count per hand, split hands included; a blackjack also counts as a win.
- Win rate = wins ÷ (wins + losses) × 100 (pushes excluded).
- `penetration` = decks left undealt at reshuffle.
- True count is used only for statistics binning and the after-the-fact betting spread; play decisions never read it, so changing its rounding does not change house edge or any seeded outcome.

### Files in scope and current state (at `13ca9e5`)
- `src/lib/types.ts` (115 lines): `TrueCountStats` (lines 40-50: hands, wins, losses, pushes, blackjacks, netWinnings, winRate, betAmount, totalReturns); `SimulationStats` (52-68: totalHands, totalShoes, wins, losses, pushes, blackjacks, surrenders, doubles, splits, netWinnings, winRate, houseEdge, standardDeviation, trueCountFrequency, trueCountStats); worker protocol (M4): `SimulationTask` (90-94), `PartialStats` (96-109, the 12 raw fields: totalHands, totalShoes, wins, losses, pushes, blackjacks, surrenders, doubles, splits, netWinnings, trueCountFrequency, trueCountStats), `WorkerMessage` union (111-115; `progress` and `complete` carry `partialStats: PartialStats`). No `any`.
- `src/lib/card-counter.ts` (105 lines): `HiLoCounter`. `getHiLoValue(card)` (lines 18-29) allocates arrays per card: `['2','3','4','5','6'].includes(rank)` etc. (PERF-04). `countCard`, `countCards(cards: Card[])`, `getRunningCount`, `getDecksRemaining` (`max(0.5, (totalDecks*52 - cardsDealt)/52)`), `getTrueCount`, `getTrueCountInteger()` (line 74-76, `Math.round`; SIM-13; its doc comment says "rounded"), `reset(totalDecks)`, `getState()` (returns `trueCountInteger`).
- `Card.value` (built in `src/lib/blackjack-engine.ts` line 36): `A` → 11, `J`/`Q`/`K` → 10, else face value 2-10.
- `src/lib/utils.ts` (9 lines): unused `calculateBetSize` (no cap). Nothing imports it.
- `src/lib/simulator.ts` (336 lines): `BlackjackGame` (lines 14-294). `private stats: SimulationStats` (line 17) passed to `new PlayerLogic(rules, this.stats)` (PlayerLogic only increments `surrenders`, `doubles`, `splits`). Constructor (31-34) sets `deck.onMidRoundReshuffle = (inPlay) => { cardCounter.reset(...); cardCounter.countCards([...inPlay]); }`. `initializeStats()` (47-65). `playHand()` (145-198): line 153 `trueCountAtStart = cardCounter.getTrueCountInteger()`, increments `trueCountFrequency`, line 167 `this.cardCounter.countCards([playerCard1, dealerCard1, playerCard2, dealerCard2])` (per-round array allocation), calls `updateStats` then `finishShoeIfNeeded`. `initializeTrueCountStats(tc)` (208-222) creates the bin with `betAmount: this.calculateBetSize(tc)`. `private calculateBetSize` (224-232; no cap: tc ≥ 1 returns tc; SIM-09). `updateStats(result)` (234-285): increments totals, bin hands/netWinnings, `totalReturns += netWin * betAmount` when `betAmount > 0`, outcome counters; lines 277-284 recompute `stats.winRate`, `stats.houseEdge`, `tcStats.winRate` every round (PERF-03). `getStats()` (287-289) returns `{ ...this.stats }`. `getCompletedShoes()` (291-293). `playShoes` (296-308). `runSimulation(rules, targetShoes, onProgress?, abortSignal?)` (310-336): batches of 200 shoes, `onProgress(…, game.getStats())`; line 333 sets `standardDeviation = |net| / sqrt(hands)` (SIM-08).
- `src/lib/multi-threaded-simulator.ts` (258 lines): local `calculateBetSize` (lines 4-14, caps at 8; SIM-09); `emptyPartialStats()` (46-61); `combineStats(snapshots: PartialStats[]): PartialStats` (63-116; sums counters, merges maps key by key, new bins get `betAmount: calculateBetSize(tc)`, recomputes bin `winRate` per merge); `toSimulationStats(partial)` (118-132; winRate, houseEdge, `standardDeviation = |net|/sqrt(hands)`); live stats `toSimulationStats(combineStats([...latestSnapshots.values()]))` (line 202) and final (line 211). Imports `runSimulation` from `./simulator`.
- `src/lib/worker-task.ts` (52 lines): `toPartialStats(stats: SimulationStats): PartialStats` (lines 4-19) copies the 12 fields (maps by reference); `runWorkerTask` posts `progress`/`complete` with `toPartialStats(game.getStats())`.
- `src/lib/monte-carlo.test.ts`: seeded H17/S17 house-edge and blackjack-% bands; asserts nothing per true-count bin. Must stay byte-identical.
- `src/components/SimulationResults.tsx` (239 lines): `StatPanel({title, value, isPositive})` (14-36; colours value success/error and shows TrendUp/TrendDown icon); `MetricCard` (38-56); `formatNetWinnings` (81-88) prints `$` (`${sign}$${…}` and `…k`); title `Simulation Results (Flat Betting $1)` (line 135); rates (117-127): `lossRate = losses/(wins+losses)`, `pushRate`, `blackjackRate`, `surrenderRate`, `doubleRate`, `splitRate` all ÷ `totalHands`, `hitStandHands = totalHands − doubles − splits − surrenders`; Overview tab: StatPanels House Edge, Net Winnings, `Win Rate` with `isPositive={winRate >= 45}` (line 171), `Avg Win/Hand` (`formatCurrency(avg, 4)`, no unit); Game Statistics rows incl. `Standard Deviation (Winnings):` `stats.standardDeviation.toFixed(2)` (190-191); tabs `Overview`, `Hand Outcomes` (Wins/Losses/Pushes/Blackjacks MetricCards, 196-209), `Player Actions` (Doubles/Splits/Surrenders/`Hit/Stand`, 211-229), `Card Counting`. Export JSON `results: stats` (line 98). No test file exists.
- `src/components/BettingReturns.tsx` (125 lines): props `{ trueCountStats: Record<number, TrueCountStats> }`; `allData` filtered to `-2 ≤ tc ≤ 8` (line 31) and totals/average computed from the filtered data (34-36; UI-09); legend captions (47-50): `True Count ≤ -3: Bet = 0 (no play)`, `True Count -2, -1, 0: Bet = 0.5 units`, `True Count ≥ 1: Bet = True Count units`, `True Count ≥ 5: Bet = 8 units` (UI-10); totals box `Total Returns` / `Avg Return per Hand` (`+x.xx units`, `+x.xxx units`); table (79-114) always rendered, rows `Bet Size` (`toFixed(1)`) and `Total Returns`; `No Data Available` block when `allData.length === 0` (116-121), rendered below the empty table (UI-10). Rendered by `src/App.tsx` line 207 as `<BettingReturns trueCountStats={finalStats.trueCountStats} />`. Existing test `src/components/BettingReturns.test.tsx` asserts texts `True Count ≤ -3: Bet = 0 (no play)` (display block), `Simulated betting returns using card counting strategy.` (text.secondary), `+12.50 units` (green), `-3.00 units` (red), using a single bin `1`.
- `src/components/SimulationProgress.tsx` (95 lines): live grid: Total Hands, Shoes Played, `Win Rate` coloured `currentStats.winRate >= 50 ? "success.main" : "error.main"` (line 68; UI-12), Net Winnings `formatCurrency` → `+x.xx units`. Test `src/components/SimulationProgress.test.tsx` covers worker captions only.
- `src/App.tsx`: not in scope; props of `SimulationResults`, `BettingReturns`, `SimulationProgress` do not change.

### Docs current state (at `13ca9e5`)
- `docs/DESIGN.md`: `## Data model` bullets `SimulationStats` (line 44) and `TrueCountStats` (45); `## Playing a round` step 2 (line 94) "The rounded true count before the deal…"; `## Card counting` (201-209): Hi-Lo tags, line 207 "**True count**: running count ÷ decks remaining, rounded to the nearest integer when used as a bin key."; `## Statistics` → `### Per-round accounting` (213-223), `### Derived values` table (225-232; row `| "Standard deviation" | \|netWinnings\| ÷ √totalHands |`), `### Betting spread` (234-243; row `| ≥ 5 | 8 (see known issues) |`); `## UI` table row `BettingReturns` (line 258); `## Known issues` (262-267, end of file): heading, intro line, exactly two bullets `- **Bet size mismatch.** …` and `- **"Standard deviation"** is …`.
- `README.md` `### 4. Read the results` (57-78): Overview bullet (63), Hand Outcomes (64), Player Actions (65), betting table (69-74), line 76 "Returns at true counts of 5 and above are currently computed with a bet equal to the true count, not 8. See [known issues](docs/DESIGN.md#known-issues).", line 78 "Win rate excludes pushes. …".
- `DEVELOPMENT.md`: `## Architecture` tree (74-93; lists `src/lib` files, no `betting.ts`); `### Statistics` conventions (116-120); `### Change the betting spread` (147-149): "defined in `calculateBetSize()` in two places that must stay in sync … `src/lib/utils.ts` contains an unused third copy."
- `CLAUDE.md` `## Gotchas` line 41: `` - `calculateBetSize` exists in three places with different logic: … and `src/lib/utils.ts` (unused). ``
- `docs/ISSUES.md` (231 lines): 22 `### ` headings. `## Fix groups and ordering` bullet line 39 `` - `G-BET` = SIM-09, UI-09, UI-10. ``. Entries to delete: `### SIM-08` (47), `### SIM-09` (55), `### SIM-13` (73), `### UI-08` (111), `### UI-09` (118), `### UI-10` (126), `### UI-12` (140), `### PERF-03` (205), `### PERF-04` (209). Section headings `## SIM`, `## WRK`, `## UI`, `## PERF` (with its intro line "All `[read]`; …") stay.

## Contracts (binding: names and behaviour shared across steps)

### Bet spread and betting summary — `src/lib/betting.ts` (new; SIM-09, UI-09)
```ts
import type { TrueCountStats } from './types';
export function calculateBetSize(trueCount: number): number;
export interface BettingColumn { label: string; betAmount: number; hands: number; totalReturns: number; }
export interface BettingSummary { columns: BettingColumn[]; totalReturns: number; totalRounds: number; avgReturnPerRound: number; }
export function summarizeBettingReturns(trueCountStats: Record<number, TrueCountStats> | undefined): BettingSummary;
```
- `calculateBetSize(tc)` (integer tc): `tc <= -3` → `0`; `-2..0` → `0.5`; `1..4` → `tc`; `>= 5` → `8`. The only definition in `src/` (no other `function calculateBetSize`, no `private calculateBetSize`, no local copy under another name).
- `summarizeBettingReturns(stats)`: `undefined` treated as `{}`. Totals over ALL bins in the input: `totalReturns` = Σ bin `totalReturns`; `totalRounds` = Σ bin `hands`; `avgReturnPerRound` = `totalRounds > 0 ? totalReturns / totalRounds : 0`. `columns`, ascending by true count: one column `label: '≤ -3'`, `betAmount: calculateBetSize(-3)` (0) summing every bin with tc ≤ -3, present only if at least one such bin exists; one column per present bin with -2 ≤ tc ≤ 8, `label: String(tc)`, `betAmount: calculateBetSize(tc)`; one column `label: '≥ 9'`, `betAmount: calculateBetSize(9)` (8) summing every bin with tc ≥ 9, present only if at least one such bin exists. Column `hands`/`totalReturns` are sums over the bins it covers. Keys parsed with `Number(key)`. Pure; no React.
- `src/lib/utils.ts` is deleted. `BlackjackGame.calculateBetSize` and the local copy in `multi-threaded-simulator.ts` are deleted; both files import `calculateBetSize` from `./betting`.

### Raw and derived stats — `src/lib/types.ts`, `src/lib/simulator.ts` (SIM-08, PERF-03)
- `PartialStats` gains `sumSquaredNetWin: number;` (Σ over rounds of `netWin * netWin`, in units²). `SimulationStats` gains `sumSquaredNetWin: number;` and `houseEdgeStandardError: number;` (percent). Declare each as one line `  <name>: number;` with no comment mentioning it elsewhere in `types.ts`. All existing fields keep their names (`trueCountFrequency` stays). `WorkerMessage` unchanged (carries the extended `PartialStats`).
- `export function finalizeStats(raw: PartialStats): SimulationStats` in `src/lib/simulator.ts`: pure, never mutates `raw` or its maps. With `n = raw.totalHands`:
  - `winRate` = `wins + losses > 0 ? wins / (wins + losses) * 100 : 0`
  - `houseEdge` = `n > 0 ? -(netWinnings / n) * 100 : 0`
  - `standardDeviation` = `n > 0 ? Math.sqrt(Math.max(0, sumSquaredNetWin / n - (netWinnings / n) ** 2)) : 0` (population sd of per-round `netWin`, units per round; about 1.1-1.2 at default rules)
  - `houseEdgeStandardError` = `n > 0 ? standardDeviation / Math.sqrt(n) * 100 : 0`
  - `trueCountFrequency`: new object copying `raw.trueCountFrequency`.
  - `trueCountStats`: new object; each bin a new object `{ ...bin, winRate: (w + l > 0 ? w / (w + l) * 100 : 0), betAmount: calculateBetSize(Number(key)) }`.
  - All other `PartialStats` fields copied unchanged. Never `NaN` for zero hands.
- `BlackjackGame`: `private stats` becomes `PartialStats` (still passed to `PlayerLogic`) and starts with `sumSquaredNetWin: 0`. `updateStats` adds `result.netWin * result.netWin` to `sumSquaredNetWin` and no longer computes `winRate`, `houseEdge`, or bin `winRate` (no derived-rate code inside `updateStats`; the method keeps the name `updateStats` and the signature `private updateStats(`). New bins are created with `winRate: 0`, `betAmount: calculateBetSize(tc)`; returns accumulate `totalReturns += result.netWin * tcStats.betAmount`. `getStats(): SimulationStats` returns `finalizeStats(this.stats)`; called only on progress/final emission (unchanged rule).
- `runSimulation`: delete the `standardDeviation = |net|/sqrt(hands)` line; stats come from `getStats()`.
- `playHand` hot path: replace `countCards([playerCard1, dealerCard1, playerCard2, dealerCard2])` with four `countCard` calls (no array literal per round). `HiLoCounter.countCards` takes `readonly Card[]`, so the mid-round-reshuffle listener passes `inPlay` without `[...inPlay]`.

### Merge — `src/lib/multi-threaded-simulator.ts`, `src/lib/worker-task.ts` (SIM-08, PERF-03)
- `emptyPartialStats()` includes `sumSquaredNetWin: 0`; `combineStats` sums `sumSquaredNetWin` across snapshots like every other counter, merges maps key by key as today, does not compute bin `winRate` (new merged bins start `winRate: 0`, `betAmount: 0`; `finalizeStats` sets both). Live and final stats = `finalizeStats(combineStats(...))`; the local `toSimulationStats` is deleted. Import `finalizeStats` from `./simulator`.
- `worker-task.ts` `toPartialStats` copies `sumSquaredNetWin` too (13 fields). `worker-task.test.ts` `FIELDS` gains `'sumSquaredNetWin'`.

### True count and Hi-Lo tag — `src/lib/card-counter.ts` (SIM-13, PERF-04)
- `getTrueCountInteger()` returns `Math.floor(this.getTrueCount())` (e.g. −0.5 → −1, −1.5 → −2, 0.5 → 0, 1.5 → 1, 2 → 2). The string `Math.round` must not appear anywhere in the file, comments included; doc comment says "floored".
- Hi-Lo tag from `card.value` with no allocation: `value <= 6` → +1 (values 2-6), `value <= 9` → 0 (7-9), else −1 (10, 11). No `includes(` and no array literal in the file's per-card path.

### UI — `src/components/SimulationResults.tsx` (UI-08, UI-12, SIM-08)
- Unit label everywhere: `units`. No `$` character in rendered text. Title `Simulation Results (flat 1-unit bet)`.
- Net Winnings value: sign (`+` when ≥ 0, else `-`) + absolute value + ` units`; abs > 100000 → `${sign}${Math.round(abs / 1000).toLocaleString()}k units`; else 2 decimals with `toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 })` + ` units` (e.g. `+1,234.50 units`, `-150k units`).
- `StatPanel` `isPositive` becomes optional; when `undefined` the value has no success/error colour (sx `color: "text.primary"`) and no trend icon. Overview StatPanels: `House Edge` (unchanged), `Net Winnings` (as above), `Win Rate (excl. pushes)` with no `isPositive` (no threshold colouring), `Avg Win per Round` value `${formatCurrency(avg, 4)} units`.
- Game Statistics rows: replace `Standard Deviation (Winnings):` with `Standard Deviation per Round:` → `` `${stats.standardDeviation.toFixed(3)} units` ``; add row `House Edge Standard Error:` → `` `±${stats.houseEdgeStandardError.toFixed(3)}%` ``.
- Hand Outcomes tab: `resolvedHands = stats.wins + stats.losses + stats.pushes`; Wins, Losses, Pushes, Blackjacks percents = count ÷ resolvedHands × 100 (0 when resolvedHands is 0), so Wins + Losses + Pushes = 100%. Caption below the cards (Typography variant `caption`, sx `color: "text.secondary"`, `display: "block"`, `mt: 1`): `` `Percentages are of ${formatNumber(resolvedHands)} resolved hands (split hands counted separately; blackjacks are included in wins).` ``
- Player Actions tab: `Hit/Stand` card and `hitStandHands` removed; Doubles, Splits, Surrenders percents = count ÷ `stats.totalHands` × 100 (0 when 0); grid `gridTemplateColumns: { xs: "1fr 1fr", md: "repeat(3, 1fr)" }`; caption (same styling) `` `Percentages are per round (${formatNumber(stats.totalHands)} rounds).` ``
- Export JSON unchanged in shape (`results: stats`, now including `sumSquaredNetWin` and `houseEdgeStandardError`).

### UI — `src/components/BettingReturns.tsx` (UI-09, UI-10)
- Data from `summarizeBettingReturns(trueCountStats)` (`@/lib/betting`); no local filter, no local bet logic.
- Legend captions exactly, in order: `True Count ≤ -3: Bet = 0 (no play)`, `True Count -2, -1, 0: Bet = 0.5 units`, `True Count 1 to 4: Bet = True Count units`, `True Count ≥ 5: Bet = 8 units`.
- Totals box: `Total Returns` → `±x.xx units` (as today, from `summary.totalReturns`); label `Avg Return per Round (all rounds)` → `±x.xxx units` from `summary.avgReturnPerRound`.
- Table: header row first cell empty, then one cell per column `label`; rows `Bet Size` (`betAmount.toFixed(1)`) and `Total Returns` (as today). Tail headers are `≤ -3` and `≥ 9`.
- When `summary.columns.length === 0`: render neither the totals box nor the table (no `<table>` element); render the `No Data Available` block. Legend and description always render.

### UI — `src/components/SimulationProgress.tsx` (UI-12)
- Win-rate tile label `Win Rate (excl. pushes)`; value has no conditional colour (no success/error by threshold). Net winnings stays `+x.xx units`.
- No source file under `src/components/` contains the pattern `[wW]inRate >= `.

### Required tests
- `src/lib/betting.test.ts` (new): `calculateBetSize` for -10, -3, -2, -1, 0, 1, 2, 3, 4, 5, 8, 9, 20 → 0, 0, 0.5, 0.5, 0.5, 1, 2, 3, 4, 8, 8, 8, 8; `summarizeBettingReturns`: bins -5, -3, 0, 2, 9, 12 → columns `≤ -3`, `0`, `2`, `≥ 9` with summed hands/returns and bets 0, 0.5, 2, 8; totals include tail bins; `avgReturnPerRound` = totalReturns ÷ all hands; `{}` and `undefined` → no columns, zeros.
- `src/lib/card-counter.test.ts`: true count floored for negative and positive fractional values (at least one case each of −0.5→−1-style and +x.5→floor) and exact integers; tags by `card.value` (existing rank tests keep passing).
- `src/lib/simulator.test.ts` (or a new `src/lib/*.test.ts`; never `monte-carlo.test.ts`): `finalizeStats` on a hand-built `PartialStats` (e.g. per-round netWins 1, −1, 1.5, 0 → n 4, net 1.5, sumSq 4.25, sd ≈ 0.96014, SE = sd/√4×100); zero hands → all derived 0, no `NaN`; input not mutated. Seeded `DEFAULT_RULES` game, `playShoes(game, 2000)`: `standardDeviation` in [1.0, 1.3]; for every bin `betAmount === calculateBetSize(tc)` and `totalReturns` ≈ `netWinnings × calculateBetSize(tc)` (`toBeCloseTo`).
- `src/lib/multi-threaded-simulator.test.ts`: `sumSquaredNetWin` summed across workers and final `standardDeviation` computed from the merged sums; `snap()` helper includes `sumSquaredNetWin`.
- `src/lib/worker-task.test.ts`: `FIELDS` includes `sumSquaredNetWin`.
- `src/components/BettingReturns.test.tsx`: legend `True Count 1 to 4: Bet = True Count units` present and `True Count ≥ 1: Bet = True Count units` absent; tail headers `≤ -3`/`≥ 9` from multiple tail bins; total includes a tc 10 bin; avg label `Avg Return per Round (all rounds)`; empty `{}` → no `table` element and `No Data Available` shown. Existing four tests keep passing.
- `src/components/SimulationResults.test.tsx` (new): no `$` in `container.textContent`; net winnings shown with `units`; Hand Outcomes percents with wins 40, losses 50, pushes 10 → `40.00%`, `50.00%`, `10.00%` and the resolved-hands caption; Player Actions has no `Hit/Stand`; Overview shows `Standard Deviation per Round:` and `House Edge Standard Error:`; win-rate value not coloured success/error.
- `src/components/SimulationProgress.test.tsx`: win-rate value colour is neither success green nor error red for winRate 40 and 60.

## Constraints
- `src/lib` imports no React and no DOM APIs.
- Hot path (`playHand`/`updateStats`): no per-round allocation (no array literals, no object spread, no stats copy) and no derived-rate computation. Derived values only in `finalizeStats`.
- No behaviour change outside the nine issues: play decisions, shoe accounting, worker split, protocol message shapes (beyond the added field), abort/error handling stay as M4 left them.
- `src/lib/monte-carlo.test.ts` byte-identical to `13ca9e5` (seed, shoe count, bands). It asserts no per-bin values; flooring cannot change house edge.
- Export JSON: additive only. Existing field names stay.
- MUI: styling via `sx` only, following patterns in each file; no system props (`mt=`, `fontWeight=`, `color="text.secondary"` etc.) on `Typography`/`Stack`/`Box`; `Typography`'s `color` prop only with supported keys (`primary`, `secondary`, …), palette paths like `text.secondary` only inside `sx`; no `inputProps=`.
- TypeScript: no `any` in `src/lib/types.ts`. Imports: `@/` alias across directories; relative paths within `src/lib`.
- Docs (DOC-02), same change set:
  - `docs/DESIGN.md`: `## Card counting` true-count bullet says floored with `` `Math.floor` `` and gives an example (−0.5 → −1); Hi-Lo tag derived from `card.value`. `## Playing a round` step 2: "rounded" → "floored". `## Data model` `SimulationStats` bullet mentions `sumSquaredNetWin`, `standardDeviation`, `houseEdgeStandardError`. `### Per-round accounting`: adds `netWin²` to `sumSquaredNetWin`; bin `totalReturns` uses `calculateBetSize` from `src/lib/betting.ts`. `### Derived values`: computed by `finalizeStats()` on read (progress and final), never per round; rows Win rate, House edge, `Standard deviation` = √(sumSquaredNetWin ÷ n − (netWinnings ÷ n)²) in units per round, `Standard error of house edge` = standard deviation ÷ √n × 100, average win per hand per true count; the old `"Standard deviation"` row removed. `### Betting spread`: single source `calculateBetSize()` in `src/lib/betting.ts`; `≥ 5` row reads `8` (no known-issues reference); totals and the average cover all true counts; the average is per round over all rounds; the table aggregates `≤ −3` and `≥ 9` into one column each. `## UI` table: `BettingReturns` row mentions aggregated tail columns. Delete `## Known issues` entirely (heading, intro line, both bullets — no bullets remain). No `#known-issues` link may remain in `README.md`, `DEVELOPMENT.md`, `docs/DESIGN.md`.
  - `README.md`: replace line 76 with a note that totals and the average cover every true count, counts ≤ −3 and ≥ 9 are grouped into one column each, the average is per round over all rounds (no "currently computed" text, no known-issues link). Overview bullet mentions standard deviation per round and standard error of the house edge. Hand Outcomes bullet says percentages are of resolved hands. Net winnings in units.
  - `DEVELOPMENT.md`: `### Change the betting spread` names one place, `calculateBetSize()` in `src/lib/betting.ts` (used for both the shown bet and returns), plus the legend in `src/components/BettingReturns.tsx`; no mention of `utils.ts` or "two places". Architecture tree gains `│   ├── betting.ts           Bet spread and betting-returns summary`. `### Statistics` conventions add: standard deviation from `sumSquaredNetWin`; derived values computed on read.
  - `CLAUDE.md` `## Gotchas`: delete the `calculateBetSize` bullet; leave the other bullets untouched.
  - `docs/ISSUES.md`: delete the nine entries `### SIM-08`, `### SIM-09`, `### SIM-13`, `### UI-08`, `### UI-09`, `### UI-10`, `### UI-12`, `### PERF-03`, `### PERF-04` (heading through the line before the next `### `/`## `/`---`); delete the `` - `G-BET` = SIM-09, UI-09, UI-10. `` bullet. Leave every other entry, the DOC-01/DOC-02 text, and all `## ` section headings (incl. `## PERF` and its intro line). 13 `### ` headings remain.
- Do not modify `docs/issue-fixes-m1-*`, `-m2-*`, `-m3-*`, `-m4-*`, `docs/issue-fixes-project-*`.
- Never push. Never run a formatter or auto-fixer on `docs/issue-fixes-m5-*.md`.

## Assumptions
- Milestones 1-4 are merged on this branch (seeded RNG, scripted deck, Vitest/jsdom, CI, `playShoes`, `worker-task.ts`, typed `WorkerMessage`, latest-snapshot live stats).
- Per-round `netWin` values are multiples of 0.5 bounded by about ±8, so `sumSquaredNetWin` stays exact in double precision for any run size the UI allows.
- `finalizeStats` copying the bin maps on each progress emission is cheap (≤ about 40 bins, ≤ about 100 emissions per worker).

## Out of scope
- SIM-10, UI-05, UI-06, UI-07, UI-11, UI-13, UI-14, BLD-*, DOC-01 bullets, DOC-02 entry text, the `pnpm run build` gotcha in `CLAUDE.md`.
- `TrueCountWinRates` behaviour (it reads bin `winRate`, now filled by `finalizeStats`).
- Changing play decisions, the bet spread values, shoe/worker accounting, or the shape of worker messages beyond the added field.
- Benchmark tooling.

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
# single bet-size implementation
cmd: grep -rlE '(function|private) calculateBetSize' src | wc -l
expect: 1
# bet-size module in place
cmd: test -f src/lib/betting.ts && test ! -e src/lib/utils.ts
expect: exit 0
# true count no longer uses Math.round
cmd: ! grep -q 'Math.round' src/lib/card-counter.ts
expect: exit 0
# Hi-Lo tag allocation-free
cmd: ! grep -q 'includes(' src/lib/card-counter.ts
expect: exit 0
# no per-round count array
cmd: ! grep -q 'countCards(\[' src/lib/simulator.ts
expect: exit 0
# no derived rates in updateStats
cmd: grep -q 'private updateStats(' src/lib/simulator.ts && ! (awk '/private updateStats\(/,/^  }$/' src/lib/simulator.ts | grep -qE 'winRate|houseEdge')
expect: exit 0
# second moment in both stats types
cmd: grep -cE '^ +sumSquaredNetWin: number;' src/lib/types.ts
expect: 2
# house-edge standard error field
cmd: grep -cE '^ +houseEdgeStandardError: number;' src/lib/types.ts
expect: 1
# old standard deviation formula gone
cmd: ! grep -rqE 'Math.abs\([a-zA-Z.]*netWinnings\) / Math.sqrt' src/lib
expect: exit 0
# no dollar unit in results
cmd: ! grep -qE 'Flat Betting \$1|\$\$\{' src/components/SimulationResults.tsx
expect: exit 0
# Hit/Stand removed
cmd: ! grep -q 'Hit/Stand' src/components/SimulationResults.tsx
expect: exit 0
# no win-rate threshold colouring
cmd: ! grep -rqE '[wW]inRate >= ' src/components
expect: exit 0
# legend corrected
cmd: grep -cF 'True Count 1 to 4: Bet = True Count units' src/components/BettingReturns.tsx
expect: 1
# contradictory legend line gone
cmd: ! grep -qF 'True Count ≥ 1:' src/components/BettingReturns.tsx
expect: exit 0
# Monte Carlo test unchanged
cmd: git diff --quiet 13ca9e54d835eef3d957389c293589747e707eb6 -- src/lib/monte-carlo.test.ts
expect: exit 0
# history artifacts unchanged
cmd: git diff --quiet 13ca9e54d835eef3d957389c293589747e707eb6 -- ':(glob)docs/issue-fixes-m[1-4]-*'
expect: exit 0
# issues closed
cmd: ! grep -qE '^### (SIM-08|SIM-09|SIM-13|UI-08|UI-09|UI-10|UI-12|PERF-03|PERF-04) ' docs/ISSUES.md
expect: exit 0
# other issue entries kept
cmd: grep -cE '^### ' docs/ISSUES.md
expect: 13
# G-BET group removed
cmd: ! grep -q 'G-BET' docs/ISSUES.md
expect: exit 0
# DESIGN known issues removed
cmd: ! grep -qE '^## Known issues|Bet size mismatch|rounded to the nearest integer|"Standard deviation"' docs/DESIGN.md
expect: exit 0
# no dangling known-issues links
cmd: ! grep -q 'known-issues' README.md DEVELOPMENT.md docs/DESIGN.md
expect: exit 0
# DESIGN documents floor and second moment
cmd: awk '/^## Card counting/,/^## Statistics/' docs/DESIGN.md | grep -q 'Math.floor' && grep -q 'sumSquaredNetWin' docs/DESIGN.md
expect: exit 0
# README stale bet note removed
cmd: ! grep -q 'currently computed with a bet equal to the true count' README.md
expect: exit 0
# betting spread documented in one place
cmd: grep -q 'src/lib/betting.ts' DEVELOPMENT.md && ! grep -q 'two places that must stay in sync' DEVELOPMENT.md
expect: exit 0
# no doc mentions utils.ts
cmd: ! grep -q 'src/lib/utils.ts' CLAUDE.md DEVELOPMENT.md README.md docs/DESIGN.md
expect: exit 0
# results check
manual: Run `pnpm run dev`, simulate 100,000 shoes at default rules. Confirm standard deviation is between 1.0 and 1.3, the betting table shows bet 8 for true counts 5 and above with aggregated tail columns, the legend reads "1 to 4" for the linear range, and net winnings use the same unit label everywhere.
```
