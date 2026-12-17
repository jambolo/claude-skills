# issue-fixes-m7 — Brief

## Goal
Close issue SIM-10: select the basic-strategy chart whose `meta` matches deck count, S17/H17, DAS and late surrender for every rule set the UI offers, using the 24 owner-supplied charts; show the selected chart's rules in the UI and export; fail loudly (throw) on a missing or ambiguous chart.

## Context

### Repository
- Repo root: `/home/john/projects/blackjack-simulator`. Working branch `milestone/7-strategy-coverage`. Facts below read at commit `fd07f49794b80d9ebab6d9aeefffd39c28f46df4`; cited line numbers shift with edits — re-locate with `grep -n` before editing.
- Stack: TypeScript ~6.0, React 19, MUI 9, Vite 8, Vitest 5, ESLint 10. Package manager: pnpm (never npm).
- Path alias `@/*` -> `src/*` (tsconfig `paths`, Vite alias). JSON imports work (`moduleResolution: bundler`). `src/vite-env.d.ts` references `vite/client`, so `import.meta.glob` is typed. There is NO `@types/node`: test files under `src/` are type-checked by `tsc --noEmit`, so tests must NOT import `node:fs`/`fs`/`path`.

### Commands (run from repo root)
| purpose | command | notes |
| --- | --- | --- |
| install (only if `node_modules/` missing in a worktree) | `pnpm install --frozen-lockfile` | |
| all tests | `pnpm test` | `vitest run`; project `unit` = `src/**/*.test.ts` in node env; project `dom` = `src/**/*.test.tsx` in jsdom |
| one test file | `pnpm exec vitest run <path>` | |
| typecheck | `pnpm exec tsc --noEmit` | covers test files too |
| lint | `pnpm run lint` | `eslint .` |
| build | `pnpm run build` | `tsc --noEmit && vite build`; a large-chunk warning is expected, not an error |

### Baseline is RED (expected, not a defect)
Owner commit `6ca88e9` renamed the four old charts `H17_DAS_LS.json`, `H17_DAS_NS.json`, `S17_DAS_LS.json`, `S17_DAS_NS.json` to `6D_*` and added 20 more. These still import the old, now missing paths, so typecheck, tests and build fail until this milestone repairs them:
- `src/lib/strategy-registry.ts` lines 6-9: `import H17_DAS_LS from '@/assets/strategies/H17_DAS_LS.json';` (and `H17_DAS_NS`, `S17_DAS_LS`, `S17_DAS_NS`).
- `src/lib/strategy-registry.test.ts` lines 2-5: same four imports.

### Strategy charts — `src/assets/strategies/` (24 files, owner-supplied, READ-ONLY)
Names: `<D>_<H17|S17>_<DAS|NDAS>_<LS|NS>.json`, `<D>` in `1D`, `2D`, `6D`.
| prefix | `meta.decks` |
| --- | --- |
| `1D_` | `[1, 1]` |
| `2D_` | `[2, 2]` |
| `6D_` | `[4, 8]` |
- `meta.dealer_stands_on_soft_17` is `true` iff name has `S17`; `meta.double_after_split_allowed` is `true` iff `DAS` (not `NDAS`); `meta.surrender_allowed` is `true` iff `LS`.
- Verified at seeding (fd07f49): exactly 24 files; every file passes the structural rules of `validateStrategyFile`; every file's `meta` agrees with its name. Every file's top-level keys: `meta, dealer_upcards, actions, legend`; `meta` keys: `decks, peek_style, dealer_stands_on_soft_17, double_after_split_allowed, surrender_allowed, surrender_type`.
- There are NO un-prefixed `H17_*.json` / `S17_*.json` files.
- Spot values in `6D_H17_DAS_LS.json`: `actions.hard['17']['A']` = `Rs`, `actions.pair['8']['A']` = `Rp`, `actions.soft['18']['2']` = `Ds` (the existing test `keeps codes verbatim` relies on these).

### `BlackjackRules` (`src/lib/types.ts`)
```ts
deckCount: 1 | 2 | 6; penetration: 0.5 | 1 | 1.5 | 2; dealerHitsSoft17: boolean;
doubleAfterSplit: boolean; resplitAces: boolean; hitAfterSplitAces: boolean; lateSurrender: boolean;
```
`DEFAULT_RULES` = 6 decks, penetration 2, H17 (`dealerHitsSoft17: true`), DAS true, resplitAces false, hitAfterSplitAces false, lateSurrender false.
UI rule combinations that select a chart: deckCount {1, 2, 6} x dealerHitsSoft17 {true, false} x doubleAfterSplit {true, false} x lateSurrender {true, false} = 24.

### `src/lib/strategy-registry.ts` today (143 lines)
- Imports the 4 old charts (broken). Exports `interface StrategyFile` (lines 12-28: `meta { decks: number[]; peek_style; dealer_stands_on_soft_17; double_after_split_allowed; surrender_allowed; surrender_type? }`, `dealer_upcards`, `actions { hard, soft, pair }`, `legend`).
- `export function validateStrategyFile(file: StrategyFile, label: string): void` (lines 48-73): milestone-3 structural validation (hard rows 5-21, soft 13-21, pair 2-10 and A; all ten upcards per row; hard/soft codes `H S Dh Ds Rh Rs`; pair codes add `P Rp`); throws `Error` whose message starts with `<label>:`. KEEP it, unchanged in behaviour; reuse it.
- `convertStrategyFile(file, label)` (lines 95-109): calls `validateStrategyFile`, builds name `Basic Strategy - ${S17|H17}, DAS, ${LS|NS}` (DAS hardcoded), adds always-hit rows hard `4` and soft `12` (`hitRow()`), copies codes verbatim.
- `STRATEGY_REGISTRY` (lines 115-120): object keyed `h17-das-ls`, `h17-das-ns`, `s17-das-ls`, `s17-das-ns`.
- `export function getStrategyData(rules)` (lines 125-140): key `<h17|s17>-das-<ls|ns>`, ignores `deckCount` and `doubleAfterSplit`; throws `Unknown strategy key: <key>` if absent.
- `export function getAvailableStrategies(): string[]` (lines 142-144): unused elsewhere.

### `src/lib/strategy-loader.ts` (161 lines)
- `interface BasicStrategyData { name; hardTotals; softTotals; pairs }` (lines 8-13); used only by strategy-registry.ts and strategy-loader.ts.
- `loadBasicStrategy(rules)` calls `getStrategyData(rules)` and builds Maps.
- `StrategyManager.getStrategy(rules)` caches per `getCacheKey(rules)`; `getCacheKey` (lines 137-141) returns `<h17|s17>-das-<ls|ns>` — ignores deckCount and DAS (bug: two rule sets with different charts would share a cache entry).
- `preloadCommonStrategies()` includes a 1-deck rule set; keep as is.
- Users: `src/lib/player-logic.ts` (`StrategyManager.getStrategy(this.rules)`), `src/lib/simulator.ts`, tests.

### Callers of the strategy name
- `src/components/StrategyStatus.tsx` (67 lines): `getStrategyData(rules)` in `useMemo`; shows `strategyData.name` and caption `Rules: {rulesSummary}` where `rulesSummary` is built from `rules` with `DAS` hardcoded (line 14). Error path: catch -> `Error` chip + `Alert`.
- `src/components/SimulationResults.tsx` line 90: `const strategyName = rules ? getStrategyData(rules).name : 'Unknown Strategy';` used for "Strategy Used:" (line 145) and export field `strategy` (line 95). `rules` is the run snapshot (milestone 6). Needs no logic change once `name` is derived from `meta`.
- Tests asserting the old name text: `src/App.run.test.tsx` lines 75 and 81 (`'Basic Strategy - H17, DAS, NS'`, default rules); `src/components/SimulationResults.test.tsx` lines 90 and 103 (`'Basic Strategy - H17, DAS, LS'`, DEFAULT_RULES + lateSurrender).

### Existing tests touching charts
- `src/lib/strategy-registry.test.ts`: `validateStrategyFile` accepts charts / rejects defects (uses `copy()` of `H17_DAS_LS`); `getStrategyData` keeps codes verbatim (DEFAULT_RULES + LS: hard 17 vs A `Rs`, pair 8 vs A `Rp`, soft 18 vs 2 `Ds`, no `surrender` key); `resolveAction`; `StrategyManager` lookups.
- `src/lib/monte-carlo.test.ts`: seed 12345, 200k shoes, 6 decks, DAS, no surrender, H17 and S17; bands H17 edge 0.52..0.76 %, S17 edge 0.31..0.55 %, blackjack 4.4..4.7 %. It now runs on owner-edited `6D_H17_DAS_NS.json` / `6D_S17_DAS_NS.json`.
- Tests using 1/2 decks or DAS off (may now get a different chart): `src/App.run.test.tsx`, `src/lib/settings.test.ts`, `src/lib/simulator.test.ts`.

### Design decisions (fixed; implement exactly)
1. **Imports.** `strategy-registry.ts` imports all 24 charts with explicit static imports (build-time; main and worker bundles both get them; no `fetch`, no `import.meta.glob` in production code). Form: `import <ident> from '@/assets/strategies/<FILE>.json';` with single quotes. Identifiers cannot start with a digit: use `D1_H17_DAS_LS`, `D2_...`, `D6_...` (or any valid identifier).
2. **Chart table.** Build one list of entries, one per file: `{ file: '<FILE basename without .json>', meta: StrategyFile['meta'], data: BasicStrategyData }`. Export it (e.g. `export const STRATEGY_CHARTS: readonly StrategyChart[]`) so tests can enumerate it. Every chart passes `validateStrategyFile(chart, '<FILE>')` when built (module load).
3. **Selection by `meta`, never by file name.** A chart matches `rules` when `meta.decks[0] <= rules.deckCount && rules.deckCount <= meta.decks[1]` AND `meta.dealer_stands_on_soft_17 === !rules.dealerHitsSoft17` AND `meta.double_after_split_allowed === rules.doubleAfterSplit` AND `meta.surrender_allowed === rules.lateSurrender`. Export `selectChart(rules)` returning the single matching entry. Zero matches -> throw `Error` whose message contains `No strategy chart for` and the rules summary; more than one -> throw `Error` whose message contains `Multiple strategy charts for` and the matching file names. No fallback chart of any kind; the string `STRATEGY_REGISTRY['s17-das-ns']` must not appear in `strategy-registry.ts`.
4. **`getStrategyData(rules)`** returns `selectChart(rules).data`. Same signature.
5. **Load-time coverage validation.** At module load, after building the table, iterate all 24 UI combinations (deckCount `[1, 2, 6]` x three booleans) and call `selectChart` for each; any zero or multiple match throws at import time. Export the combination list or a function producing it (e.g. `UI_RULE_COMBINATIONS`) so tests reuse it.
6. **Name and summary from `meta`.** Add `summary: string` to `BasicStrategyData` (strategy-loader.ts). `summary` = `<decks>, <H17|S17>, <DAS|NDAS>, <LS|NS>` where `<decks>` = `1 deck` when `decks` is `[1, 1]`, `<n> decks` when `decks[0] === decks[1] === n > 1`, `<a>-<b> decks` (ASCII hyphen) otherwise. `name` = `Basic Strategy - <summary>`. Exact names: `Basic Strategy - 1 deck, H17, DAS, NS`; `Basic Strategy - 2 decks, S17, NDAS, LS`; `Basic Strategy - 4-8 decks, H17, DAS, NS` (DEFAULT_RULES); `Basic Strategy - 4-8 decks, H17, DAS, LS` (DEFAULT_RULES + lateSurrender).
7. **Cache key.** `StrategyManager.getCacheKey(rules)` = `${rules.deckCount}d-${h17|s17}-${das|ndas}-${ls|ns}` (all four selecting rules). Registry may export a helper for this; `strategy-loader.ts` keeps importing only from `./strategy-registry` and `./types`.
8. **`getAvailableStrategies()`** returns the 24 file basenames (keep exported).
9. **StrategyStatus.** Keep layout and error path. Show `strategyData.name`; caption `Rules: ${strategyData.summary}` (from `meta`, not from `rules`; delete the hardcoded `DAS` summary).
10. **SimulationResults.** "Strategy Used:" and export `strategy` keep using `getStrategyData(rules).name` from the run snapshot; no other change.
11. **`doubleAfterSplit` in play** still also controls whether doubling after a split is permitted (`PlayerLogic`); do not change play logic.

### Tests to have at the end (Vitest)
- `src/lib/strategy-registry.test.ts` (rewrite imports; no `fs`):
  - every on-disk chart is registered: `Object.keys(import.meta.glob('/src/assets/strategies/*.json'))` mapped to basenames equals the sorted `STRATEGY_CHARTS` file list; length 24.
  - each of the 24 charts passes `validateStrategyFile`.
  - file name agrees with `meta` for every chart: parse `^(1D|2D|6D)_(H17|S17)_(DAS|NDAS)_(LS|NS)$`; `1D`->`[1,1]`, `2D`->`[2,2]`, `6D`->`[4,8]`; three booleans match the tokens.
  - for each of the 24 UI combinations exactly one chart matches by `meta` (count matches directly against `STRATEGY_CHARTS`, not only via `selectChart`), and `selectChart`/`getStrategyData` returns it; its `meta` equals the rules; the 24 selections are 24 distinct files.
  - `selectChart` throws for an uncovered rule set (e.g. `deckCount: 3` cast through `unknown`).
  - name/summary exact strings from decision 6 for at least the four examples listed.
  - `StrategyManager` returns distinct strategies for rule sets differing only in `deckCount` or only in `doubleAfterSplit` (cache key covers them).
  - keep existing `rejects defective charts`, `keeps codes verbatim`, `resolveAction`, `StrategyManager` lookup tests (repoint `copy()` to `6D_H17_DAS_LS`).
- `src/components/StrategyStatus.test.tsx` (new, jsdom): renders `rules` = `{ ...DEFAULT_RULES, deckCount: 2, dealerHitsSoft17: false, doubleAfterSplit: false, lateSurrender: true }` and finds `Basic Strategy - 2 decks, S17, NDAS, LS` and `Rules: 2 decks, S17, NDAS, LS`; DEFAULT_RULES shows `Basic Strategy - 4-8 decks, H17, DAS, NS`.
- Update name expectations: `src/App.run.test.tsx` lines 75, 81 -> `Basic Strategy - 4-8 decks, H17, DAS, NS`; `src/components/SimulationResults.test.tsx` lines 90, 103 -> `Basic Strategy - 4-8 decks, H17, DAS, LS`.

### Docs to update (exact targets)
- `README.md` "What it does" line 10 (`Plays every hand with the basic strategy chart that matches the selected rules.`): keep the claim (now true); may add that charts cover 1, 2 and 6 decks x H17/S17 x DAS/no DAS x surrender/no surrender.
- `README.md` "Active Strategy" paragraph line 45 (`**Active Strategy** shows which basic strategy chart will be used. Charts exist for H17 and S17, each with and without late surrender. All charts assume DAS.`): rewrite — shows the selected chart's name (decks, H17/S17, DAS/NDAS, LS/NS from the chart); one chart per combination of deck count, H17/S17, DAS and late surrender (24 charts). Remove `All charts assume DAS.`
- `docs/DESIGN.md` "Strategy files" (lines 139-167): the bullet `meta and legend are informational ... meta.decks isn't used.` -> `meta` selects the chart (decks range, three booleans) and sets the display name; `legend` informational. Replace `There are four charts, all for 4–8 decks with DAS: ...` with the 24-file naming scheme and the prefix -> `meta.decks` table (6D = 4-8 decks).
- `docs/DESIGN.md` "Loading" (lines 169-177): step 1 imports all 24 charts; step 4 -> selection by `meta` (rule from decision 3), zero or multiple matches throw; add load-time coverage check of the 24 UI combinations; step 5 cache key from decision 7; delete the sentence `The same 4–8 deck charts are used for 1- and 2-deck games, and the DAS chart is used even when doubleAfterSplit is off (the rule still controls whether doubling is allowed).` and keep the fact that `doubleAfterSplit` also controls doubling after split in play.
- `DEVELOPMENT.md` "Add a rule option" step 4 (line 138): rule that changes basic strategy -> add a `meta` field and charts for every combination, extend the match in `selectChart`, the coverage combinations, and `StrategyManager.getCacheKey()`.
- `DEVELOPMENT.md` "Add a strategy" (lines 142-148): file naming `<1D|2D|6D>_<H17|S17>_<DAS|NDAS>_<LS|NS>.json`; `meta` must agree with the name (tested); import it in `strategy-registry.ts` and add it to the chart table; selection is by `meta`; load throws if any UI combination matches zero or several charts; check **Active Strategy**.
- `CLAUDE.md` Gotchas line 41 (`- \`getStrategyData()\` ignores \`deckCount\` and \`doubleAfterSplit\`; an unknown key throws.`): replace with a gotcha stating selection is by chart `meta`, every UI rule combination must match exactly one chart or the registry module throws at load, and chart files are owner-supplied (do not edit). Do not touch other Gotchas.
- `docs/ISSUES.md`: delete the `### SIM-10 ...` entry (heading through the blank line before the `---` that ends the SIM section; keep `## SIM: simulation core (\`src/lib\`)` heading, blank line, `---`, matching the empty `## WRK` section shape). Also remove the now-stale SIM-10 references: in DOC-01 delete the bullet starting `` - `README.md:10` "Plays every hand `` (ends `(SIM-10).`); in DOC-02 `problem:` delete `SIM-10 (mentioned only in "Loading"), ` from the omitted list. Afterwards `grep -c 'SIM-10' docs/ISSUES.md` prints `0`.

## Constraints
- NEVER create, edit, rename, reformat, regenerate or "correct" any file in `src/assets/strategies/`. `git diff --quiet 6ca88e9 -- src/assets/strategies` must exit 0 at every commit.
- If a chart fails structural validation, its `meta` disagrees with its name, or the 24 UI combinations do not each match exactly one chart: stop, return `RESULT: needs-human` naming the files. Do not work around it in code.
- `src/lib/monte-carlo.test.ts` must not change (seed, shoe count, bands). If it fails with the owner's charts: return `RESULT: needs-human` with the measured H17/S17 edge and blackjack % values from the failure output.
- `src/lib` stays free of React and DOM imports.
- MUI styling via `sx` only: no system props on `Typography`/`Stack`/`Box`, no dotted palette colour strings outside `sx`, no `inputProps=`.
- Charts reach both main and worker bundles via static build-time imports; no network fetch.
- No behaviour change outside SIM-10 (strategy selection, strategy name/summary, cache key, docs). Play logic, settlement, statistics, settings sanitisation unchanged.
- No new dependencies; no `@types/node`; tests must not import `fs`/`path`.
- Do not modify `docs/issue-fixes-m1-*` .. `docs/issue-fixes-m6-*`, `docs/issue-fixes-project-plan.md`, `docs/issue-fixes-project-ledger.md`.
- No pushing. Never run a formatter on `docs/issue-fixes-m7-*.md`.
- Code comments: very brief, describe what, not why.

## Assumptions
- The owner-supplied chart contents are correct basic strategy; verifying strategy content is not this milestone's job.
- The UI deck options remain exactly 1, 2, 6 (`BlackjackRules['deckCount']`).
- Changed simulation results for 1-/2-deck and no-DAS rule sets are the intended effect of SIM-10.

## Out of scope
- Editing or generating chart cell contents; adding charts for deck counts the UI does not offer.
- Adding deck options to the UI; changing `resplitAces` / `hitAfterSplitAces` handling (no chart dimension for them).
- Other `docs/ISSUES.md` entries beyond the SIM-10 references listed above; the three `calculateBetSize` copies.
- Changing `validateStrategyFile` rules.

## Definition of Done (project)
```dod
# all 24 charts present
cmd: ls src/assets/strategies/*.json | wc -l
expect: 24
# charts unchanged since owner commit
cmd: git diff --quiet 6ca88e9 -- src/assets/strategies
expect: exit 0
# monte carlo test unchanged
cmd: git diff --quiet fd07f49794b80d9ebab6d9aeefffd39c28f46df4 -- src/lib/monte-carlo.test.ts
expect: exit 0
# history artifacts unchanged
cmd: git diff --quiet fd07f49794b80d9ebab6d9aeefffd39c28f46df4 -- 'docs/issue-fixes-m[1-6]-*' docs/issue-fixes-project-plan.md
expect: exit 0
# registry imports all 24 charts
cmd: grep -cE "from '@/assets/strategies/(1D|2D|6D)_(H17|S17)_(DAS|NDAS)_(LS|NS)\.json'" src/lib/strategy-registry.ts
expect: 24
# no imports of removed chart names
cmd: ! grep -rqE "strategies/(H17|S17)_" src
expect: exit 0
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
# app test expects meta-derived name
cmd: grep -c 'Basic Strategy - 4-8 decks, H17, DAS, NS' src/App.run.test.tsx
expect: 2
# SIM-10 closed
cmd: ! grep -q '^### SIM-10 ' docs/ISSUES.md
expect: exit 0
# no stale SIM-10 references
cmd: grep -c 'SIM-10' docs/ISSUES.md || true
expect: 0
# stale DAS loading sentence removed
cmd: ! grep -q 'The same 4–8 deck charts are used for 1- and 2-deck games' docs/DESIGN.md
expect: exit 0
# stale README DAS claim removed
cmd: ! grep -q 'All charts assume DAS' README.md
expect: exit 0
# stale CLAUDE.md gotcha removed
cmd: ! grep -q 'ignores `deckCount` and `doubleAfterSplit`' CLAUDE.md
expect: exit 0
# strategy status check
manual: Run `pnpm run dev`. Switch decks between 1, 2 and 6 and toggle DAS, H17 and late surrender: "Active Strategy" names a chart matching every selected option each time.
```
