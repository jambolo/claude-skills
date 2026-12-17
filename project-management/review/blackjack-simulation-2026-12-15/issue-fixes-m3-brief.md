# issue-fixes-m3 — Brief

## Goal
Make split handling and chart-action resolution correct so simulated play is true basic strategy for the loaded chart. Closes SIM-01, SIM-02, SIM-03, SIM-04, SIM-05, SIM-06, SIM-12, SIM-15, SIM-16 from `docs/ISSUES.md`.

## Context

### Repository facts
- Repo root: `/home/john/projects/blackjack-simulator`. Working branch `milestone/3-player-decisions`. All facts below read at commit `0e463f28026c2ade8d3ed17611d8acb02cdb7134` (`0e463f2`). Line numbers are from that commit; edits shift them — re-locate with `grep -n` before editing.
- Package manager: pnpm (never npm/yarn). TypeScript ~6.0, Vite, Vitest, ESLint (flat config `eslint.config.js`; `no-unused-vars` and `no-explicit-any` are off).
- Commands (run from repo root):

| Command | Purpose |
| --- | --- |
| `pnpm test` | `vitest run`; all tests |
| `pnpm exec vitest run <file>` | one test file |
| `pnpm exec tsc --noEmit` | typecheck (also `pnpm run typecheck`) |
| `pnpm run lint` | ESLint |
| `pnpm run build` | `tsc --noEmit && vite build` |

- Baseline at `0e463f2`: 11 test files / 78 tests pass; tsc, lint clean.
- `vitest.config.ts`: project `unit` = node env, `src/**/*.test.ts`; project `dom` = jsdom, `src/**/*.test.tsx`. Globals OFF: import `describe`, `it`, `expect` from `'vitest'`. Tests colocated in `src/lib/*.test.ts`. `tsconfig.json` includes `src`, so test files are typechecked.
- Imports inside `src/lib/` are relative (`./types`); across dirs use `@/` alias (`@/assets/strategies/H17_DAS_LS.json`).
- `src/lib/` must not import React/MUI or touch the DOM (runs in Web Workers).

### Domain types (`src/lib/types.ts` @0e463f2)
- `Card = { suit: 'hearts'|'diamonds'|'clubs'|'spades'; rank: 'A'|'2'..'10'|'J'|'Q'|'K'; value: number }`. `value`: A = 11, J/Q/K = 10, else face value.
- `Hand = { cards: Card[]; total: number; soft: boolean; isBlackjack: boolean; doubled: boolean; surrendered: boolean; bet: number }` (lines 21-29).
- `BlackjackRules = { deckCount: 1|2|6; penetration: 0.5|1|1.5|2; dealerHitsSoft17; doubleAfterSplit; resplitAces; hitAfterSplitAces; lateSurrender }` (booleans). `DEFAULT_RULES` = 6 decks, penetration 2, H17, DAS on, RSA off, HSA off, LS off.
- Hand objects are created at: `src/lib/simulator.ts` `createHand` (~line 69), `src/lib/dealer-logic.ts` `createHand` (~line 82), `src/lib/player-logic.ts` `createHand` (~line 347); test fixtures `hand()` in `src/lib/simulator.test.ts` (~line 8) and `makeHand()` in `src/lib/dealer-logic.test.ts` (~line 5). Every one must set the new fields (typecheck fails otherwise).

### Engine (`src/lib/blackjack-engine.ts` @0e463f2)
- `HandCalculator.calculateHand(cards)` → `{ total, soft }` (aces 11, demoted while > 21). `isBlackjack(cards)`: 2 cards, one ace, one value-10. `canSplit(cards)`: 2 cards with equal `value` (so J,Q is a pair). `isBusted(total)`.
- `Deck(deckCount, rng = Math.random)`; `deal()` pops; `loadCards(cards)` makes `deal()` return `cards[0]`, `cards[1]`, ... in order; `hasEnoughCards(n)`; `needsNewShoe(penetration, _)` true when remaining < `Math.floor(penetration * 52)`.
- `src/lib/rng.ts`: `type Rng = () => number`; `createSeededRng(seed)` (mulberry32).
- `src/lib/card-counter.ts`: `new HiLoCounter(totalDecks)`; `countCard(card)`, `countCards(cards)`.
- `src/lib/dealer-logic.ts`: `DealerLogic(rules)`; `createHand(cards)`; `hasBlackjack(hand)`; `getUpCardValue(hand)` returns `cards[0].value` (ace = 11); `playDealerHand(hand, deck, counter)`.

### Round flow (`BlackjackGame.playHand()` in `src/lib/simulator.ts` @0e463f2, ~lines 144-185)
1. Reshuffle if `deck.needsNewShoe(...)` (increments `stats.totalShoes`, resets deck + counter).
2. Record true count.
3. Deal order: player card 1, dealer card 1 (upcard), player card 2, dealer card 2 (hole). All four counted.
4. If dealer has blackjack → settle `[playerHand]` immediately, return.
5. `playerLogic.playPlayerHands(playerHand, dealerUpCard, deck, counter)` → final hands. During play, a split deals one card to the current hand, then one to the new hand; hits/doubles deal one card.
6. Dealer plays iff `finalPlayerHands.some(hand => hand.total <= 21 && !hand.surrendered)` (~line 175). SIM-12 changes this.
7. `calculateResults(hands, dealerHand)` (~lines 95-141) settles in order: surrendered −0.5·bet; player bust −bet; dealer bust → `isBlackjack` ? +1.5·bet ('blackjack') : +bet; player `isBlackjack` && !dealer → +1.5·bet; dealer `isBlackjack` && !player → −bet; compare totals. No settlement-logic change is needed: once split hands have `isBlackjack === false`, split 21 vs dealer 3-card 21 pushes and vs dealer 20 wins +1 by the total comparison.
- `BlackjackGame(rules, { rng?, deck? })`; `initialize()`; `playHand(): GameResult` (`{ playerHands, dealerHand, results, netWin }`); `getStats()` returns a shallow copy of `SimulationStats` (`totalHands` = rounds, `totalShoes` starts at 1 and increments per reshuffle, `blackjacks`, `splits`, `doubles`, `surrenders`, `netWinnings`, `houseEdge` = `-(netWinnings/totalHands)*100`). Private `stats`/`calculateResults` are reachable in tests as `game['calculateResults'](...)` (existing pattern).

### Current decision path (`src/lib/player-logic.ts` @0e463f2, 368 lines) and its defects
- `PlayerLogic(rules, stats)`; `playPlayerHands(playerHand, dealerUpCard, deck, cardCounter, canSplit = true, splitCount = 0): Hand[]` loops `currentHandIndex` over `hands`.
- Loop (lines 71-121): skip bust/surrendered/blackjack → `shouldAttemptSurrender` (requires `handIndex === 0`, uses derived surrender table by hard total; SIM-04) → `shouldAttemptSplit` → `performSplit` then falls through to hit/stand/double on the same hand in the same pass (SIM-03); split-ace freeze only for the current hand (lines 96-99; SIM-02) → `getPlayerAction` (canDouble = 2 cards && (!splitCount || DAS)).
- `performSplit` (197-221) creates the new hand with `createHand([secondCard], bet)`, deals card1 to current hand then card2 to new hand, `recalculateHand` both, pushes new hand. `recalculateHand` (363-368) sets `isBlackjack = HandCalculator.isBlackjack(cards)` for any two cards (SIM-01).
- `initializeStrategy` (31-37) swallows load errors → `strategy = null` → hard-coded fallbacks: surrender (141-147), pair table (176-191), `getHardStrategyFallback` / `getSoftStrategyFallback` (250-314) (SIM-15).
- Pair lookup uses `hand.cards[0].rank` (line 175) while pair detection uses `value` (SIM-16).
- `src/lib/strategy-registry.ts` (193 lines): imports 4 JSON charts; `convertAction` (44-56) collapses `Dh`/`Ds`→`D`, `Rh`/`Rs`/`Rp`→`R`, unknown→`H`; `extractSurrenderActions` (61-81) builds a `surrender` table from hard rows; `convertStrategyFile` (86-159) adds synthetic rows hard `4` and soft `12` (all `H`); `STRATEGY_REGISTRY` keys `h17-das-ls`, `h17-das-ns`, `s17-das-ls`, `s17-das-ns` (built at module load); `getStrategyData(rules)` (175-190) falls back to `s17-das-ns` for unknown key; `getAvailableStrategies()`. `getStrategyData(rules).name` is used by `src/components/StrategyStatus.tsx` and `src/components/SimulationResults.tsx` (keep `name` and the function signature).
- `src/lib/strategy-loader.ts` (278 lines): `StrategyAction = 'H'|'S'|'D'|'P'|'R'`; `BasicStrategyData`/`OptimizedStrategy` with `hardTotals`, `softTotals`, `pairs`, `surrender`; `loadBasicStrategy(rules)` builds `Map<number|string, Map<number, StrategyAction>>` (upcard `'A'` → 11); `OptimizedBasicStrategy.getAction` uses `canDouble` as an "initial hand" proxy for surrender (126-129) and maps unavailable `D` → `H`; `getHardAction`/`getSoftAction`/`getPairAction` fall back to rules or `|| 'H'` (147-184); `shouldHit`/`shouldSplitPair`/`shouldSurrender` (201-221); `StrategyManager.getStrategy` caches per key and rewraps errors as `'Unable to load any basic strategy'` (241-248). Nothing outside `player-logic.ts` calls `OptimizedBasicStrategy` methods.

### Strategy charts (`src/assets/strategies/*.json`, verified at 0e463f2)
- Files: `H17_DAS_LS.json`, `H17_DAS_NS.json`, `S17_DAS_LS.json`, `S17_DAS_NS.json`. Format: `{ meta, dealer_upcards, actions: { hard, soft, pair }, legend }`. All four define hard `5`-`21`, soft `13`-`21`, pair `2`-`10` and `A`, each row with upcards `2`,`3`,`4`,`5`,`6`,`7`,`8`,`9`,`10`,`A`.
- Codes present: hard {H, S, Dh, Rh, Rs}; soft {H, S, Dh, Ds}; pair {H, S, P, Dh, Rp}. `P` and `Rp` appear only in pair rows; no `R*` code appears in any soft row.
- Cells used by tests: pair 8 vs A = `Rp` (H17_DAS_LS), `P` (S17_DAS_LS, both NS); pair 8 vs 9/10 = `P` (all); pair A = `P` vs all (all); pair 5 = `Dh`; pair 10 = `S`; hard 17 vs A = `Rs` (H17_DAS_LS), `S` (others); hard 16 vs 10 = `Rh` (both LS), `H` (both NS); hard 15 vs 10 = `Rh` (LS); soft 18 vs 2-6 = `Ds` (H17), vs 2 = `S` and 3-6 = `Ds` (S17); soft 19 vs 6 = `Ds` (H17), `S` (S17); soft 17 vs 4 = `Dh` (all).

### Target design (contract shared by all steps)

**Hand** (`src/lib/types.ts`): add two required fields `fromSplit: boolean` and `splitAces: boolean`. Original player hand and dealer hand: both `false`. Both hands produced by a split: `fromSplit = true`; if the split pair was aces, both `splitAces = true`. `isBlackjack` = `!hand.fromSplit && HandCalculator.isBlackjack(hand.cards)` everywhere `isBlackjack` is (re)computed for a player hand.

**Pair rank** (`src/lib/blackjack-engine.ts`): add `static pairRank(card: Card): string` to `HandCalculator` returning `'10'` when `card.value === 10` (ranks 10/J/Q/K), else `card.rank`. Pair chart lookups use `HandCalculator.pairRank(hand.cards[0])` (SIM-16).

**Chart codes** (`src/lib/strategy-loader.ts`):
```ts
export type StrategyAction = 'H' | 'S' | 'P' | 'Dh' | 'Ds' | 'Rh' | 'Rs' | 'Rp';
export type PlayerAction = 'hit' | 'stand' | 'double' | 'split' | 'surrender';
// BasicStrategyData / OptimizedStrategy: fields name, hardTotals, softTotals, pairs only (surrender removed)
export function resolveAction(code: StrategyAction, canDouble: boolean, canSurrender: boolean, canSplit: boolean): PlayerAction | null;
class OptimizedBasicStrategy {
  getPairCode(pairRank: string, dealerUpCard: number): StrategyAction;            // pair chart; throws if row/cell missing
  getTotalCode(total: number, soft: boolean, dealerUpCard: number): StrategyAction; // soft or hard chart; throws if row/cell missing
}
```
`dealerUpCard` is 2-11 (ace = 11). `resolveAction` table:

| code | result |
| --- | --- |
| `H` | `'hit'` |
| `S` | `'stand'` |
| `Dh` | canDouble ? `'double'` : `'hit'` |
| `Ds` | canDouble ? `'double'` : `'stand'` |
| `Rh` | canSurrender ? `'surrender'` : `'hit'` |
| `Rs` | canSurrender ? `'surrender'` : `'stand'` |
| `P` | canSplit ? `'split'` : `null` |
| `Rp` | canSurrender ? `'surrender'` : canSplit ? `'split'` : `null` |

`null` means "fall through to the hard/soft chart". Pass the three flags as separate boolean arguments — never allocate an object per decision. Remove: `extractSurrenderActions`, the `surrender` table/field, `getSurrenderAction`, `shouldSurrender`, `shouldHit`, `shouldSplitPair`, `getAction` (and its `canDouble`-as-initial-hand proxy), the `D`/`R` collapsed codes, every `|| 'H'` default and every missing-row fallback. `StrategyManager.getStrategy` lets the original error propagate (no rewrap that hides the message). `StrategyManager.getCacheKey`, `clearCache`, `preloadCommonStrategies` unchanged.

**Registry** (`src/lib/strategy-registry.ts`): codes are copied verbatim (no conversion). Export `type StrategyFile` and `function validateStrategyFile(file: StrategyFile, label: string): void`; `convertStrategyFile` calls it for every chart before conversion, so a defective chart throws at module load. Validation rules:
- `actions.hard` has rows `'5'`..`'21'`; `actions.soft` has rows `'13'`..`'21'`; `actions.pair` has rows `'2'`..`'10'` and `'A'`.
- Every row present (required or extra) maps each upcard `'2'`,`'3'`,`'4'`,`'5'`,`'6'`,`'7'`,`'8'`,`'9'`,`'10'`,`'A'` to a code.
- Allowed codes: hard and soft rows {`H`,`S`,`Dh`,`Ds`,`Rh`,`Rs`}; pair rows {`H`,`S`,`P`,`Dh`,`Ds`,`Rh`,`Rs`,`Rp`}.
- On failure throw `Error` whose message contains `label`, the section (`hard`/`soft`/`pair`), the row key, and the upcard (when applicable).
- After validation, add the synthetic always-`H` rows hard `4` and soft `12` (kept as generated rows; they serve 2,2 and A,A hands that cannot split).
- `getStrategyData(rules)`: unknown key → `throw new Error(\`Unknown strategy key: ${key}\`)`. Key derivation unchanged (`<h17|s17>-das-<ls|ns>`).

**Decision loop** (`PlayerLogic.playPlayerHands`, same signature). `splitCount` counts splits this round; limit 3 splits (4 hands). For the hand at `currentHandIndex`:
1. If `total > 21 || surrendered || isBlackjack` → next hand.
2. Compute flags (no allocation):
   - `isPair` = `HandCalculator.canSplit(hand.cards)` (2 cards, equal value).
   - `canSplitHand` = `canSplit` param && `isPair` && `splitCount < 3` && (`hand.cards[0].rank !== 'A'` || `!hand.splitAces` || `rules.resplitAces`).
   - `canSurrender` = `!hand.fromSplit && hand.cards.length === 2 && rules.lateSurrender`.
   - `canDouble` = `hand.cards.length === 2 && (!hand.fromSplit || rules.doubleAfterSplit)`.
3. Split-ace freeze (SIM-02): if `hand.splitAces && !rules.hitAfterSplitAces`: the hand is final (stand → next hand) unless it is A,A with `canSplitHand` and the pair chart resolves to `'split'`; then split as in step 4.
4. Pair first (SIM-04): if `isPair`, `code = strategy.getPairCode(HandCalculator.pairRank(hand.cards[0]), up)`; if `code` is `P` or `Rp`, `a = resolveAction(code, canDouble, canSurrender, canSplitHand)`; `'split'` → split (both hands `fromSplit = true`; `splitAces = true` on both if aces; `isBlackjack = false`; `splitCount++`; `stats.splits++`) then `continue` WITHOUT advancing the index (SIM-03: re-evaluate from step 1); `'surrender'` → surrender; `null` → fall through. Any other pair code → fall through.
5. `a = resolveAction(strategy.getTotalCode(total, soft, up), canDouble, canSurrender, false)`: `'surrender'` → `surrendered = true`, `stats.surrenders++`, next hand; `'double'` → `doubled = true`, `bet *= 2`, deal one card, `stats.doubles++`, next hand; `'hit'` → deal one card, loop again (next hand if bust); `'stand'` → next hand.
- Surrender is therefore possible only on the original two-card hand, through `Rh`/`Rs` (hard chart) or `Rp` (pair chart). Soft rows contain no `R*` code, so soft hands never surrender.
- HSA on: split aces play normally (hit/stand/double per chart; double needs DAS). RSA on: A,A on a split-ace hand may be split again while `splitCount < 3`. README rule table: DAS "Allow doubling on split hands"; RSA "Allow splitting aces again"; HSA "Allow drawing more than one card to split aces"; up to 4 hands.
- `PlayerLogic` always has a strategy: `StrategyManager.getStrategy(rules)` errors propagate; delete the `try/catch` that nulls it, the `| null` strategy type, and all fallback methods (`getHardStrategyFallback`, `getSoftStrategyFallback`, fallback surrender and pair tables).

**Dealer play** (SIM-12, `src/lib/simulator.ts`): dealer plays iff at least one final player hand has `total <= 21 && !surrendered && !isBlackjack`. A plain `for` loop is preferred over `.some` with a closure (hot path).

### Test tools and patterns
- Scripted deck: `const deck = new Deck(6); deck.loadCards(cards);` then `new BlackjackGame(rules, { deck })`. `playHand()` first checks `needsNewShoe`: a loaded list shorter than `Math.floor(rules.penetration * 52)` is discarded and replaced by a shuffled shoe — pad the script with filler cards up to at least that length (e.g. penetration 2 → 104 cards). Filler is dealt only if the script runs out, so the script must cover every card the scenario draws.
- Card literal: `{ suit: 'spades', rank: 'K', value: 10 }` (A → 11, J/Q/K → 10).
- Avoid a dealer natural unless the scenario needs it (upcard A or 10-value with a hole card completing blackjack ends the round before player play).
- `PlayerLogic` may also be driven directly: `new PlayerLogic(rules, { surrenders: 0, doubles: 0, splits: 0 }).playPlayerHands(hand, up, deck, new HiLoCounter(6))` with a hand built from cards (all `Hand` fields set, `fromSplit`/`splitAces` false).
- Strategy cache: `StrategyManager` caches per key across tests in one file; `StrategyManager.clearCache()` exists.

### Test files (exact paths)
| File | Covers |
| --- | --- |
| `src/lib/player-logic.test.ts` (new) | SIM-01..SIM-06, SIM-16 decision scenarios |
| `src/lib/strategy-registry.test.ts` (new) | SIM-15 validation, unknown key, codes kept verbatim, no `surrender` field |
| `src/lib/simulator.test.ts` (existing; extend) | SIM-01 settlement through `playHand`, SIM-12 dealer-play condition; fixture `hand()` gains the two fields |
| `src/lib/dealer-logic.test.ts` (existing) | fixture `makeHand()` gains the two fields only |
| `src/lib/monte-carlo.test.ts` (new) | seeded Monte Carlo regression |

Required assertions (each `test:` line of the issues, plus SIM-12/15/16):
- SIM-01: A,A split, next card K to each: both hands `isBlackjack === false`; a split 21 vs dealer 3-card 21 pushes (net 0 for that hand); split 21 vs dealer 20 pays +1 (result `'win'`, not `'blackjack'`).
- SIM-02: HSA off (RSA off): after A,A split, every split-ace hand has exactly 2 cards and `doubled === false` — including a second hand dealt a card that would otherwise hit/double (e.g. A,5).
- SIM-03: 8,8 vs 6, subsequent draws 8s: 4 hands result; `splits` stat 3 (cap); with fewer 8s, the first (original-index) hand is resplit when it receives an 8.
- SIM-04 (LS on): 8,8 vs 9 and vs 10 split under H17 and S17 charts; 8,8 vs A surrenders under H17 (`Rp`) and splits under S17; 10,6 vs 10 surrenders.
- SIM-05: soft 18 with 3 cards vs 5 stands; soft 19 with 3 cards vs 6 (H17) stands; soft 17 with 3 cards vs 4 hits.
- SIM-06 (H17 LS): hard 17 with 3 cards vs A stands; hard 16 with 3 cards vs 10 hits; soft hands never surrender; post-split 8,8 vs A (H17 LS, `Rp`) is resplit.
- SIM-12: player natural vs dealer non-natural (single hand): dealer hand keeps exactly 2 cards; round result `'blackjack'`, net +1.5.
- SIM-15: `validateStrategyFile` throws for a chart (deep copy of a shipped chart, mutated) missing a hard row, missing an upcard cell, containing an unknown code (e.g. `'X'`), and with `P` in a hard row; it does not throw for any of the four shipped charts; `getStrategyData` for H17+LS rules returns codes verbatim (hard 17 vs A = `Rs`, pair 8 vs A = `Rp`, soft 18 vs 2 = `Ds`) and has no `surrender` property. The unknown-key throw is not reachable from any `BlackjackRules` value (both key parts derive from booleans); it is checked by the DoD grep, not by a test.
- SIM-16: a J,Q (or 10,K) pair is looked up under pair row `'10'` (`HandCalculator.pairRank` returns `'10'` for 10/J/Q/K, rank otherwise); J,Q vs 6 stands (pair 10 = `S`).

### Monte Carlo regression (`src/lib/monte-carlo.test.ts`)
- Rules: `{ deckCount: 6, penetration: 2, dealerHitsSoft17: <true|false>, doubleAfterSplit: true, resplitAces: false, hitAfterSplitAces: false, lateSurrender: false }`.
- `const game = new BlackjackGame(rules, { rng: createSeededRng(12345) }); game.initialize();` play `game.playHand()` while `game.getStats().totalShoes <= 200000` (= 200,000 complete shoes, ~7.6M rounds). Single-threaded, no workers.
- Assert per rule set: H17 `houseEdge` in [0.52, 0.76]; S17 `houseEdge` in [0.31, 0.55]; `100 * blackjacks / totalHands` in [4.4, 4.7].
- One `it` per rule set, each with an explicit timeout of `120_000` ms. Must run under plain `pnpm test`: no `.skip`, `.todo`, `skipIf`, or env-gated skipping.
- Reference measurements: before any fix, seed 12345, 200k shoes: H17 0.364%, S17 0.133%, blackjacks 4.86% (so the test fails pre-fix), about 7 s per rule set (node, esbuild bundle). Issue baselines (300k shoes, unseeded): pre-fix 0.410% / 0.178%, BJ 4.87%; SIM-01+SIM-02 patched 0.653% / 0.447%; expected BJ ≈ 4.53%. Published basic-strategy edges ≈ 0.64% (H17) / 0.43% (S17). 2-sigma at 200k shoes ≈ ±0.085 pp.
- Seed 12345 is fixed. Never change the seed, shoe count, or bands to make the test pass.

### Docs to update (DOC-02 rule: docs describe the mechanism after the fix)
- `docs/DESIGN.md` (252 lines @0e463f2; headings: `## Data model` 36, `### Hand values` 103, `### Player decisions` 107, `### Loading` 163, `### Lookups` 175, `## Known issues` 240; `## Playing a round` step 6 at ~line 96):
  - Data model `Hand` bullet: add `fromSplit`, `splitAces`.
  - Playing a round step 6: dealer plays only if at least one player hand is neither busted, surrendered, nor a blackjack.
  - Hand values: blackjack is an ace + ten-value two-card hand that did not come from a split.
  - Player decisions: rewrite to the Decision loop above (pair chart first; `P`/`Rp`; re-evaluation after split / resplit; split-ace one-card rule on every split-ace hand; surrender only on the original two-card hand via chart `R*` codes; canDouble rule).
  - Loading: codes kept verbatim; per-chart validation at load (rows, upcards, codes) that throws; synthetic hard 4 / soft 12 rows; unknown key throws. Delete the `Dh`/`Ds`→`D`, `R*`→`R` bullet, the surrender-table bullet, and "Unknown keys fall back to `s17-das-ns`". Keep the paragraph that 4-8 deck DAS charts are used for 1/2 decks and DAS off (milestone 7).
  - Lookups: describe `getPairCode`, `getTotalCode`, `resolveAction` table; pair lookups normalise ten-value ranks to `10`; no fallbacks (missing cell throws). Delete the `shouldSurrender`/`shouldHit` text, "A `D` that can't be taken becomes a hit", "Missing entries fall back ...", and "If no chart loads at all, `PlayerLogic` falls back to a hard-coded approximate basic strategy."
  - Known issues: delete exactly these bullets: `**Split blackjacks.**`, `` **`Ds` with three or more cards** ``, `**First hand never resplits.**`, `**Hit after split aces**`. Keep all others.
- `docs/ISSUES.md`: delete the nine entries `### SIM-01`, `### SIM-02`, `### SIM-03`, `### SIM-04`, `### SIM-05`, `### SIM-06`, `### SIM-12`, `### SIM-15`, `### SIM-16` — each from its heading line through the line before the next `### ` or `## ` heading. Change nothing else in the file.
- `CLAUDE.md` Gotchas: the bullet ``- `getStrategyData()` ignores `deckCount` and `doubleAfterSplit`, and silently falls back to `s17-das-ns` when no strategy matches.`` becomes ``- `getStrategyData()` ignores `deckCount` and `doubleAfterSplit`; an unknown key throws.``
- `DEVELOPMENT.md` `### Add a strategy`: add a step stating the chart must define hard 5–21, soft 13–21 and pairs 2–10 and A for all ten upcards using only `H`, `S`, `P`, `Dh`, `Ds`, `Rh`, `Rs`, `Rp` (`P`/`Rp` only in pair rows); it is validated at load and a defect throws.
- `README.md`: no change required (checked @0e463f2: no sentence describes split blackjacks, code collapsing, surrender lookup, or fallbacks).

## Constraints
- Code changes confined to: `src/lib/types.ts` (`Hand`), `src/lib/blackjack-engine.ts` (`HandCalculator`), `src/lib/player-logic.ts`, `src/lib/strategy-registry.ts`, `src/lib/strategy-loader.ts`, `src/lib/simulator.ts` (`createHand`, dealer-play condition), `src/lib/dealer-logic.ts` (`createHand`: add the two `false` fields only), test files listed above. Docs: `docs/DESIGN.md`, `docs/ISSUES.md`, `CLAUDE.md`, `DEVELOPMENT.md`.
- Do not edit chart JSON in `src/assets/strategies/`.
- Do not change the chart-selection key (still H17/S17 × LS/NS; DAS and deck count are milestone 7), `StrategyManager.getCacheKey`, `runSimulation`, worker files, bet sizing, true-count logic, or components.
- No behaviour change outside the nine issues.
- Hot path: no new per-round allocations beyond the two boolean fields on `Hand` (no per-decision objects, arrays, or closures).
- `src/lib/` stays free of React/MUI/DOM imports.
- Split limit stays 3 splits (4 hands).
- Existing characterisation tests: change one only where an issue fix requires it, and only the assertion the fix changes.
- Do not modify `docs/issue-fixes-m1-*`, `docs/issue-fixes-m2-*`, `docs/issue-fixes-project-*`.
- No pushing. Ignore remote branch `origin/fix/double-and-surrender-default-actions`.
- Use pnpm only.

## Assumptions
- Milestones 1-2 are merged into the working branch (scripted deck, seeded RNG, Vitest, typecheck in build, CI).
- All four shipped charts pass the new validation unchanged (verified @0e463f2).
- No code outside `player-logic.ts` calls `OptimizedBasicStrategy` lookup methods; components use only `getStrategyData(rules).name`.
- `PlayerLogic.playPlayerHands` callers pass `canSplit = true`, `splitCount = 0`.

## Out of scope
- SIM-07, SIM-08, SIM-09, SIM-10, SIM-11, SIM-13, SIM-14, SIM-17, WRK-*, UI-*, BLD-*, PERF-*, DOC-01.
- Strategy selection by DAS or deck count (milestone 7); new charts.
- Removing unused `StrategyManager.preloadCommonStrategies`, `getAvailableStrategies`, or other dead code not named above.
- README rewrites.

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
# derived surrender table removed
cmd: ! grep -rq 'extractSurrenderActions' src
expect: exit 0
# hard-coded fallback strategy removed
cmd: ! grep -rqE 'getHardStrategyFallback|getSoftStrategyFallback' src
expect: exit 0
# silent H defaults removed
cmd: ! grep -rqF "|| 'H'" src/lib
expect: exit 0
# surrender lookup API removed
cmd: ! grep -rqE 'getSurrenderAction|shouldSurrender' src
expect: exit 0
# issues closed
cmd: ! grep -qE '^### (SIM-01|SIM-02|SIM-03|SIM-04|SIM-05|SIM-06|SIM-12|SIM-15|SIM-16) ' docs/ISSUES.md
expect: exit 0
# other issues untouched
cmd: grep -cE '^### ' docs/ISSUES.md
expect: 35
# new test files exist
cmd: ls src/lib/player-logic.test.ts src/lib/strategy-registry.test.ts src/lib/monte-carlo.test.ts | wc -l
expect: 3
# monte carlo regression passes and is not skipped
cmd: ! grep -qE '\.(skip|todo|skipIf)\b' src/lib/monte-carlo.test.ts && pnpm exec vitest run src/lib/monte-carlo.test.ts
expect: exit 0
# chart JSON unchanged
cmd: git diff --quiet 0e463f28026c2ade8d3ed17611d8acb02cdb7134 -- src/assets/strategies
expect: exit 0
# prior plan artifacts unchanged
cmd: git diff --quiet 0e463f28026c2ade8d3ed17611d8acb02cdb7134 -- docs/issue-fixes-m1-brief.md docs/issue-fixes-m1-ledger.md docs/issue-fixes-m2-brief.md docs/issue-fixes-m2-ledger.md docs/issue-fixes-project-plan.md
expect: exit 0
# lib free of UI imports
cmd: ! grep -rqE "from ['\"](react|react-dom|@mui)" src/lib
expect: exit 0
# DESIGN known-issue bullets removed
cmd: ! grep -qE '\*\*Split blackjacks\.\*\*|\*\*First hand never resplits\.\*\*|\*\*Hit after split aces\*\*|with three or more cards\*\*' docs/DESIGN.md
expect: exit 0
# DESIGN loading/lookups no longer describe fallbacks or collapsed codes
cmd: ! grep -qE 'fall back to .s17-das-ns|surrender table|hard-coded approximate|become .D.; ' docs/DESIGN.md
expect: exit 0
# DESIGN documents per-hand split state
cmd: grep -q 'fromSplit' docs/DESIGN.md
expect: exit 0
# unknown strategy key throws
cmd: grep -q 'Unknown strategy key' src/lib/strategy-registry.ts
expect: exit 0
# CLAUDE.md gotcha updated
cmd: ! grep -q 'silently falls back to `s17-das-ns`' CLAUDE.md
expect: exit 0
```
