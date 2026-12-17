# issue-fixes-m6 — Brief

## Goal
Fix six UI behaviour defects (UI-05, UI-06, UI-07, UI-11, UI-13, UI-14 in `docs/ISSUES.md`): results and export tied to the run that produced them, a usable shoe-count input, validated stored settings, `TrueCountWinRates` summary defects, fonts/stylesheet references, and the penetration label. Add component/unit tests for each, update docs, delete the six issue entries.

## Context

### Repository and commands
- React 19 + TypeScript + Vite 8 + MUI 9.6 + Recharts 3 single-page app. Package manager: pnpm (never npm). Path alias `@/` = `src/`.
- Install: `pnpm install --frozen-lockfile`.
- Tests: `pnpm test` (= `vitest run`). One file: `pnpm exec vitest run <path>`.
- Typecheck: `pnpm exec tsc --noEmit` (also `pnpm run typecheck`).
- Lint: `pnpm run lint` (= `eslint .`; warnings do not fail it).
- Build: `pnpm run build` (= `tsc --noEmit && vite build`).
- Baseline at commit `2f88d5f` (branch `milestone/6-ui-behaviour`): tsc, lint, tests (20 files, 153 tests) all pass.
- Line numbers below were read at commit `2f88d5f`; edits shift them — re-locate by `grep -n` before editing.

### Test conventions (Vitest + Testing Library, no jest-dom)
- `vitest.config.ts` projects: `src/**/*.test.ts` run in `node`; `src/**/*.test.tsx` run in `jsdom`. A test that renders React must be `.test.tsx`; pure-function tests are `.test.ts`.
- Imports: `import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'`; `import { cleanup, fireEvent, render, screen } from '@testing-library/react'`. Every DOM test file has `afterEach(() => cleanup())`.
- No jest-dom matchers. Assert with `toBeTruthy()`, `toBeNull()`, `toBe(...)`, attribute reads (`input.getAttribute('min')`), `(el as HTMLInputElement).disabled`, `window.getComputedStyle(el).color`.
- Components are rendered inside `<ThemeProvider theme={appTheme}>` (`import { ThemeProvider } from '@mui/material'`, `import { appTheme } from '@/theme'`). `App` tests render `<App />` directly.
- jsdom has no `Worker`. Never start a real simulation in a DOM test. App tests mock the run API exactly as `src/App.run.test.tsx` does:
  ```ts
  vi.mock('@/lib/multi-threaded-simulator', () => ({
    runSimulationMultiThreaded: vi.fn(),
    getEffectiveWorkerCount: vi.fn(() => 3),
    isMultiThreadedSupported: vi.fn(() => true),
  }));
  const runMock = vi.mocked(runSimulationMultiThreaded);
  beforeEach(() => { localStorage.clear(); runMock.mockReset(); });
  ```
  Resolve with a `SimulationStats` object (`runMock.mockResolvedValue(stats)`) for a completed run; return a never-settling promise (`runMock.mockReturnValue(new Promise(() => {}))`) to observe the running state. A full `SimulationStats` literal is in `src/components/SimulationResults.test.tsx` lines 10-28 (fields: totalHands, totalShoes, wins, losses, pushes, blackjacks, surrenders, doubles, splits, netWinnings, sumSquaredNetWin, winRate, houseEdge, standardDeviation, houseEdgeStandardError, trueCountFrequency, trueCountStats).
- jsdom has `localStorage` (cleared per test with `localStorage.clear()`), `Blob` with `.text()`, but no `URL.createObjectURL`/`URL.revokeObjectURL`: stub them (`URL.createObjectURL = vi.fn(() => 'blob:test')`, `URL.revokeObjectURL = vi.fn()`) and read the exported JSON from the `Blob` passed to `createObjectURL`.
- MUI facts for queries: an outlined `Select`/`TextField` with a `label` renders the label text twice (InputLabel + notched-outline legend), so use `getAllByText(...)` or role queries, not `getByText`. `TextField` input is reachable with `screen.getByLabelText('<label>')`. A disabled MUI `Select` renders `role="combobox"` with `aria-disabled="true"`; a disabled `Switch`/`TextField` sets the native `input.disabled`. `Button` disabled sets native `disabled`.
- Recharts 3 `ResponsiveContainer` guards `typeof ResizeObserver`, so `TrueCountWinRates` renders in jsdom without a stub (chart has zero size; the summary text renders normally). If a test still throws on `ResizeObserver`, stub it with `vi.stubGlobal`.
- Strategy names (from `getStrategyData` in `src/lib/strategy-registry.ts`): `Basic Strategy - H17, DAS, NS` (DEFAULT_RULES), `Basic Strategy - H17, DAS, LS` (lateSurrender on), `Basic Strategy - S17, DAS, NS`, `Basic Strategy - S17, DAS, LS`. `StrategyStatus` also renders the live strategy name, so an App test asserting "Strategy Used" must scope to the `Strategy Used:` element's parent (`screen.getByText('Strategy Used:').parentElement!.textContent`).

### MUI rules (enforced by inherited DoD greps)
- Style via `sx`. No system props on `Typography`/`Stack` (`fontWeight=`, `display=`, `justifyContent=`, `alignItems=`).
- `Typography` `color=` only with a bare palette key (`"primary"`); dotted colours (`"text.secondary"`) only inside `sx`.
- Native input attributes via `slotProps={{ htmlInput: { ... } }}`; never `inputProps=`.

### Types and constants — `src/lib/types.ts` (read-only this milestone)
```ts
export interface BlackjackRules {
  deckCount: 1 | 2 | 6;
  penetration: 0.5 | 1 | 1.5 | 2;   // decks left undealt at reshuffle
  dealerHitsSoft17: boolean;
  doubleAfterSplit: boolean;
  resplitAces: boolean;
  hitAfterSplitAces: boolean;
  lateSurrender: boolean;
}
export interface SimulationConfig { shoeCount: number; }
export const DEFAULT_RULES: BlackjackRules = { deckCount: 6, penetration: 2, dealerHitsSoft17: true, doubleAfterSplit: true, resplitAces: false, hitAfterSplitAces: false, lateSurrender: false };
export const DEFAULT_SIMULATION_CONFIG: SimulationConfig = { shoeCount: 100000 };
export const VALID_PENETRATIONS: Record<BlackjackRules['deckCount'], number[]> = { 1: [0.5], 2: [0.5, 1], 6: [0.5, 1, 1.5, 2] };
```

### Current state of each file (at `2f88d5f`)
- `src/hooks/use-local-storage.ts` (21 lines): `useLocalStorage<T>(key, defaultValue)`; initial state = `JSON.parse(localStorage.getItem(key))` cast to `T` with no validation (falls back to `defaultValue` only when missing or unparsable); a `useEffect` writes `JSON.stringify(value)` back on every change, swallowing storage errors.
- `src/App.tsx` (231 lines): line 24-25 `useLocalStorage<BlackjackRules>('blackjack-rules', DEFAULT_RULES)` and `useLocalStorage<SimulationConfig>('simulation-config', DEFAULT_SIMULATION_CONFIG)`. `handleStartSimulation` (46-113) passes live `rules` and `simulationConfig.shoeCount` to `runSimulationMultiThreaded`, stores result in `finalStats` state. Line 151 renders `Run {simulationConfig.shoeCount.toLocaleString()} complete shoes using basic strategy` (throws if `shoeCount` is not a number). Lines 138-141 `<RuleConfiguration rules={rules} onRulesChange={setRules} />`; 175-178 `<SimulationConfiguration simulationConfig={simulationConfig} onSimulationConfigChange={setSimulationConfig} />`; 201-206 `<SimulationResults stats={finalStats} rules={rules} simulationConfig={simulationConfig} onNotify=... />` (live values: UI-05 defect). Completion notice (96-99): `Simulation complete. Played ${hands} hands across ${shoes} shoes (${shoeCount} requested).`
- `src/components/SimulationResults.tsx` (238 lines): props `{ stats: SimulationStats; rules?: BlackjackRules; simulationConfig?: unknown; onNotify? }` (57-63). `strategyName = rules ? getStrategyData(rules).name : 'Unknown Strategy'` (90). `handleExportJSON` (92-115) builds `{ exportDate, strategy: strategyName, rules: rules || null, simulationConfig: simulationConfig || null, results: stats }`, downloads via `URL.createObjectURL(blob)` and an `<a download>` click, then `onNotify('Results exported successfully', 'success')`. Line 145 renders `Strategy Used:` + `{strategyName}`. Button text `Export JSON`.
- `src/components/SimulationConfiguration.tsx` (33 lines): `TextField id="shoe-count" label="Number of Shoes to Simulate" type="number" slotProps={{ htmlInput: { min: 1, max: 100000000, step: 1 } }} value={simulationConfig.shoeCount}`; `onChange` runs `parseInt(e.target.value) || 100000` then clamps 1..100000000 and commits on every keystroke (UI-06 defect: clearing or typing `0` snaps to 100000). Caption Typography `Range: 1 to 100,000,000 shoes. More shoes provide more accurate results but take longer to run.` (existing test asserts its colour and the min/max/step attributes).
- `src/components/RuleConfiguration.tsx` (170 lines): props `{ rules, onRulesChange }`. Deck count `Select` (id `deck-count`), penetration `Select` (lines 85-99: `InputLabel id="penetration-label">Deck Penetration`, `Select labelId="penetration-label" id="penetration" label="Deck Penetration"`, options `1/2 Deck`, `1 Deck`, `1.5 Decks`, `2 Decks` from `VALID_PENETRATIONS[rules.deckCount]`), five `Switch`es (ids `dealer-soft-17`, `double-after-split`, `resplit-aces`, `hit-split-aces`, `late-surrender`; labels `Dealer Hits Soft 17`, `Double After Split (DAS)`, `Resplit Aces (RSA)`, `Hit After Split Aces (HSA)`, `Late Surrender (LS)`), and a `Reset to Defaults` text `Button`. Changing deck count auto-adjusts penetration to the last valid entry.
- `src/components/TrueCountWinRates.tsx` (215 lines): `allData` = bins with `hands >= 10`, sorted; `chartData` = bins with `-0.2 <= avgWinPerHand <= 0.2` and `-8 <= trueCount <= 8`. Unused locals `yAxisMin`/`yAxisMax` (34-35). `AvgWinTooltip` defined inside the component (46-59). `minCount = -8; maxCount = 8` constants (71-72) printed as "Count Range" (117) — always `-8 to 8`. Summary grid and the "Values Outside Display Range (not shown on graph)" list (122-154) are both inside `{totalHands > 0 && (...)}` (92), so the out-of-range list is hidden when no bin is plotted. Chart axes fixed `domain={[-8, 8]}` / `domain={[-0.2, 0.2]}`; captions "Y-axis fixed to -0.2 to 0.2, X-axis fixed to -8 to 8." Lazy-loaded by `SimulationResults` ("Card Counting" tab). No test file exists.
- `src/ErrorFallback.tsx` (47 lines): `ErrorFallback({ error, resetErrorBoundary }: FallbackProps)`; `Try Again` button `onClick={resetErrorBoundary}`. Rendered by `react-error-boundary` in `src/main.tsx`; reset re-mounts `App`, which re-reads localStorage in its `useState` initialisers. Existing test `src/ErrorFallback.test.tsx` asserts Try Again calls `resetErrorBoundary`.
- `src/theme.ts` line 21: `fontFamily: '"Public Sans", "Segoe UI", "Helvetica Neue", Arial, sans-serif',` ("Public Sans" is never loaded).
- `index.html` lines 8-11: two `<link rel="preconnect">` to `https://fonts.googleapis.com` / `https://fonts.gstatic.com`, a Google Fonts Inter stylesheet `<link>`, and `<link href="/src/main.css" rel="stylesheet" />`. `src/main.tsx` line 9 `import "./main.css"` (keep). `src/main.css` sets only `:root { color-scheme: light; }`.
- `eslint.config.js` disables `react-hooks/static-components` and `react-hooks/set-state-in-effect` (do not change the config this milestone).

### Run API (milestone 4 contract — preserve)
- `runSimulationMultiThreaded(rules: BlackjackRules, targetShoes = 1000, onProgress?: (progress: number, stats: SimulationStats) => void, abortSignal?: AbortSignal): Promise<SimulationStats>` in `src/lib/multi-threaded-simulator.ts`. Rejects `RangeError` unless `targetShoes` is an integer >= 1; rejects `DOMException` named `AbortError` on abort; rejects `Error('Worker <id> error: <msg>')` on worker failure.
- App must keep: on start store `runWorkerCount = getEffectiveWorkerCount(shoeCount)` and `runIsMultiThreaded = isMultiThreadedSupported()`; Stop → `abort()` + `"Simulation stopped"` info notice; `catch`: AbortError → no notice, else `Simulation failed: <message>` error notice; `finally` cleanup only when `abortControllerRef.current === controller`; progress callback ignores calls after abort and sets `currentStats` only when `stats.totalHands > 0`. No `hardwareConcurrency` reference in `src/App.tsx` or `src/components/`. `src/App.run.test.tsx` covers this and must keep passing.

## Contracts (binding: names and behaviour shared across steps)

### `src/lib/settings.ts` (new module, plain functions, no React import) — UI-07
```ts
import { BlackjackRules, SimulationConfig } from "@/lib/types";
export const RULES_STORAGE_KEY = "blackjack-rules";
export const SIMULATION_CONFIG_STORAGE_KEY = "simulation-config";
export const MIN_SHOE_COUNT = 1;
export const MAX_SHOE_COUNT = 100000000;
export interface RunSettings { rules: BlackjackRules; simulationConfig: SimulationConfig; }
export function clampShoeCount(value: number): number;
export function sanitizeRules(value: unknown): BlackjackRules;
export function sanitizeSimulationConfig(value: unknown): SimulationConfig;
```
- `clampShoeCount(n)`: `!Number.isFinite(n)` → `DEFAULT_SIMULATION_CONFIG.shoeCount`; else `Math.min(MAX_SHOE_COUNT, Math.max(MIN_SHOE_COUNT, Math.round(n)))`. Examples: `0 → 1`, `-5 → 1`, `2.6 → 3`, `0.4 → 1`, `200000000 → 100000000`, `NaN → 100000`, `Infinity → 100000`.
- `sanitizeRules(value)`: never throws; always returns a NEW object whose keys are exactly the keys of `DEFAULT_RULES` (iterate `Object.keys(DEFAULT_RULES)`; unknown stored keys are dropped, missing keys take the default — so a field added to `BlackjackRules`/`DEFAULT_RULES` later is handled with no sanitiser change if its type is boolean/number/string).
  - `value` not a non-null, non-array object → `{ ...DEFAULT_RULES }`.
  - Generic rule per key: take the stored value when `typeof stored[key] === typeof DEFAULT_RULES[key]`, else the default.
  - `deckCount`: must be one of `1 | 2 | 6`, else `DEFAULT_RULES.deckCount`.
  - `penetration`: must be included in `VALID_PENETRATIONS[<sanitised deckCount>]`, else the LAST entry of that list (`VALID_PENETRATIONS[deckCount][VALID_PENETRATIONS[deckCount].length - 1]`; same choice `RuleConfiguration` makes on deck change).
  - Examples: `null`/`"x"`/`[]`/`{}` → equals `DEFAULT_RULES`; `{ deckCount: 1, penetration: 2 }` → `deckCount 1, penetration 0.5`; `{ deckCount: 3 }` → `deckCount 6`; `{ lateSurrender: "yes" }` → `lateSurrender false`; `{ lateSurrender: true, extra: 1 }` → `lateSurrender true`, no `extra` key.
- `sanitizeSimulationConfig(value)`: never throws; NEW object with exactly the keys of `DEFAULT_SIMULATION_CONFIG`. Non-object/null/array → `{ ...DEFAULT_SIMULATION_CONFIG }`. `shoeCount`: `typeof === "number"` → `clampShoeCount(shoeCount)`; anything else (missing, string, null) → `DEFAULT_SIMULATION_CONFIG.shoeCount`. Examples: `{}` → `{ shoeCount: 100000 }`; `{ shoeCount: 0 }` → `1`; `{ shoeCount: 5000.4 }` → `5000`; `{ shoeCount: "5000" }` → `100000`; `{ shoeCount: 1e12 }` → `100000000`.
- Tests: `src/lib/settings.test.ts` (node env) covering every example above.

### `src/hooks/use-local-storage.ts` — UI-07
- New signature: `useLocalStorage<T>(key: string, defaultValue: T, sanitize?: (value: unknown) => T)`.
- Initial state: `localStorage.getItem(key)`; `null` → `defaultValue`; `JSON.parse` throws → `defaultValue`; otherwise `sanitize ? sanitize(parsed) : parsed as T`. Any thrown error → `defaultValue`.
- Write-back `useEffect` unchanged (so a sanitised value overwrites the bad stored value on mount).

### `src/App.tsx` — UI-05, UI-07
- `useLocalStorage<BlackjackRules>(RULES_STORAGE_KEY, DEFAULT_RULES, sanitizeRules)` and `useLocalStorage<SimulationConfig>(SIMULATION_CONFIG_STORAGE_KEY, DEFAULT_SIMULATION_CONFIG, sanitizeSimulationConfig)`; no other literal `'blackjack-rules'`/`'simulation-config'` strings in `src/App.tsx`.
- Replace `finalStats` state with `finalResult: { stats: SimulationStats; settings: RunSettings } | null`.
- At start: `const settings: RunSettings = { rules: { ...rules }, simulationConfig: { ...simulationConfig } };` and use ONLY `settings` for the run: `runSimulationMultiThreaded(settings.rules, settings.simulationConfig.shoeCount, ...)`, `getEffectiveWorkerCount(settings.simulationConfig.shoeCount)`, and the completion notice's `(<n> requested)`. On success: `setFinalResult({ stats, settings })`. At start: `setFinalResult(null)`.
- Results block renders when `finalResult && !isSimulating`; `PerformanceStats totalHands={finalResult.stats.totalHands}`, `BettingReturns trueCountStats={finalResult.stats.trueCountStats}`, `<SimulationResults stats={finalResult.stats} rules={finalResult.settings.rules} simulationConfig={finalResult.settings.simulationConfig} onNotify=... />`.
- `<RuleConfiguration ... disabled={isSimulating} />` and `<SimulationConfiguration ... disabled={isSimulating} />`.
- All M4 run-API behaviour listed under Context/Run API unchanged.

### `src/components/SimulationResults.tsx` — UI-05
- Props: `{ stats: SimulationStats; rules?: BlackjackRules; simulationConfig?: SimulationConfig; onNotify? }` (only `simulationConfig`'s type changes from `unknown`). The component uses only these props (it never reads live state). Export JSON shape unchanged: `{ exportDate, strategy, rules, simulationConfig, results }`.

### `src/components/RuleConfiguration.tsx` — UI-05, UI-14
- New optional prop `disabled?: boolean` (default `false`): when true, both `Select`s, all five `Switch`es and the `Reset to Defaults` button are disabled.
- Penetration control label: exact text `Decks Left at Reshuffle` for both the `InputLabel` child and the `Select` `label` prop. The string `Deck Penetration` no longer appears in the file. `labelId="penetration-label"`, `id="penetration"`, option texts (`1/2 Deck`, `1 Deck`, `1.5 Decks`, `2 Decks`), the `penetration` field, `VALID_PENETRATIONS` and the deck-change auto-adjust are unchanged.

### `src/components/SimulationConfiguration.tsx` — UI-05, UI-06
- New optional prop `disabled?: boolean` (default `false`) → `TextField disabled`.
- Keep `id="shoe-count"`, `label="Number of Shoes to Simulate"`, `type="number"`, `slotProps={{ htmlInput: { min: 1, max: 100000000, step: 1 } }}`, and the range caption Typography unchanged.
- Local state `text: string`, initialised to `String(simulationConfig.shoeCount)`; the `TextField` `value` is `text`. When the `simulationConfig.shoeCount` prop changes (e.g. storage, reset), `text` resets to `String(shoeCount)`; the mechanism is free but `pnpm run lint` must stay clean.
- `onChange`: `setText(e.target.value)` only; never calls `onSimulationConfigChange`.
- Commit on `onBlur` and on `onKeyDown` with `key === "Enter"`: `const t = text.trim(); const n = Number(t);` if `t === ""` or `!Number.isFinite(n)` → `setText(String(simulationConfig.shoeCount))` (revert, no callback); else `const c = clampShoeCount(n)` (from `@/lib/settings`); `setText(String(c))`; if `c !== simulationConfig.shoeCount` call `onSimulationConfigChange({ ...simulationConfig, shoeCount: c })`.
- Validation feedback: when `text` is not a valid entry, `TextField` gets `error` and `helperText="Enter a whole number from 1 to 100,000,000"`; otherwise no `error` and no helper text. Valid entry = `/^\d+$/.test(text.trim())` and `1 <= Number(text.trim()) <= 100000000`.
- Examples (start 100000): clear → field shows `""`, error text shown, no callback; type `5000` → field `5000`, no callback; blur → callback `{ shoeCount: 5000 }`, field `5000`. `0` + Enter → callback `1`, field `1`. `200000000` + blur → callback `100000000`. `""` + blur → field `100000`, no callback.

### `src/ErrorFallback.tsx` — UI-07
- `Try Again` `onClick`: `try { localStorage.removeItem(RULES_STORAGE_KEY); localStorage.removeItem(SIMULATION_CONFIG_STORAGE_KEY); } catch { /* ignore */ }` then `resetErrorBoundary()`. Nothing else changes.

### `src/components/TrueCountWinRates.tsx` — UI-11
- `AvgWinTooltip` is a module-scope function component declared at column 0 as `function AvgWinTooltip(` (same props `{ active, payload, label }`, same rendered output); used as `<Tooltip content={<AvgWinTooltip />} />`.
- Remove `yAxisMin`, `yAxisMax`, and the constant `minCount = -8` / `maxCount = 8` locals.
- "Count Range" value: `chartData.length > 0` → `` `${min} to ${max}` `` where `min`/`max` are the smallest and largest `trueCount` in `chartData` (data is sorted ascending: first and last); else `No data`.
- The out-of-range block ("Values Outside Display Range (not shown on graph)" and its `TC <n>: <avg.toFixed(4)>` chips) renders whenever `outOfRangeValues.length > 0`, outside the `totalHands > 0` guard. The summary grid (Best/Worst/Count Range) stays inside the guard.
- Chart axes, filters, captions, colours: unchanged.
- Tests: `src/components/TrueCountWinRates.test.tsx` (jsdom): (a) bins `-2` (hands 20, netWinnings -1), `0` (50, 0), `3` (30, 1) → Count Range text `-2 to 3`; (b) only out-of-range bins (e.g. `9` with 20 hands, `-1` with 20 hands and netWinnings 10) → `Values Outside Display Range (not shown on graph)` and `TC 9:` chip present, `Best Count` absent. A `TrueCountStats` needs `hands, wins, losses, pushes, blackjacks, netWinnings, winRate, betAmount, totalReturns`.

### `src/theme.ts`, `index.html` — UI-13
- `src/theme.ts` typography line exactly: `    fontFamily: 'system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif',`. Nothing else in the theme changes.
- `index.html`: delete the two `preconnect` `<link>`s, the Google Fonts stylesheet `<link>`, and the `<link href="/src/main.css" rel="stylesheet" />`. `src/main.tsx` keeps `import "./main.css"` unchanged.
- Test: `src/theme.test.ts` (node env) asserts `appTheme.typography.fontFamily` equals the exact string above.

### Docs
- `README.md`: rules table row `Deck Penetration` → `Decks Left at Reshuffle` (meaning: decks left undealt when the shoe is reshuffled); line 47 `2-deck penetration` → `2 decks left at reshuffle`; persistence sentence: rules AND shoe count are saved in the browser; invalid or unrecognised saved values fall back to defaults; **Try Again** on the error screen clears saved settings. Section "2. Choose how many shoes to run": value is applied when the field loses focus or Enter is pressed; out-of-range values are clamped to 1..100,000,000. Section "3. Run the simulation": rule and shoe-count controls are locked while a run is in progress. Section "5. Export" line 82: export contains the rules and shoe count the run used (not the current settings), the strategy name and full statistics; "Strategy Used" likewise shows the run's strategy.
- `DEVELOPMENT.md` "Add a rule option" (line 140 sentence `Saved rules in users' localStorage won't have the new field. Handle \`undefined\` or merge with \`DEFAULT_RULES\`.`): replace with: stored rules pass through `sanitizeRules` in `src/lib/settings.ts`, which keeps each `DEFAULT_RULES` key whose stored type matches and fills missing keys from `DEFAULT_RULES`; a field with restricted values (enum/union) needs an explicit check there plus a test in `src/lib/settings.test.ts`.
- `docs/DESIGN.md` "UI" section (line 256 to end): App state includes the run snapshot (`RunSettings` captured at start, stored with final stats, passed to `SimulationResults` for "Strategy Used" and export); stored values pass through `sanitizeRules`/`sanitizeSimulationConfig` (`src/lib/settings.ts`); rule and shoe-count controls disabled while running; table rows: `RuleConfiguration` penetration control labelled "Decks Left at Reshuffle"; `SimulationConfiguration` commits on blur/Enter, clamps to 1..100,000,000, shows a validation message; `TrueCountWinRates` shows the plotted count range and lists out-of-range bins; `ErrorFallback` "Try Again" clears both storage keys before resetting; typography uses the system font stack (no web fonts). Do not edit other DESIGN sections.
- `docs/ISSUES.md`: delete the whole `### UI-05`, `### UI-06`, `### UI-07`, `### UI-11`, `### UI-13`, `### UI-14` entries (heading through last field line); delete the DOC-01 bullet line ``  - `README.md:82` export contains "the rules": current rules, not the run's (UI-05).``. Leave every other entry (including BLD-04's and DOC-02's mentions of UI ids) unchanged. Keep the `## UI` heading and the `---` separators.
- Do not edit `CLAUDE.md` or any `docs/issue-fixes-m1..m5-*` file.

## Constraints
- No new runtime or dev dependencies; `package.json` and `pnpm-lock.yaml` unchanged.
- No behaviour change outside UI-05, UI-06, UI-07, UI-11, UI-13, UI-14.
- localStorage keys stay `blackjack-rules` and `simulation-config`; no storage migration; `penetration` field name, values and semantics (decks left undealt at reshuffle) unchanged.
- No font package, no self-hosted font files, no external font request.
- Do not modify `eslint.config.js`, `vitest.config.ts`, `tsconfig*.json`, `vite.config.ts`, `src/lib/types.ts`, `src/lib/multi-threaded-simulator.ts`.
- MUI rules in Context ("MUI rules") apply to all new/changed code and tests.
- Tests must not contain the literals `fonts.googleapis.com`, `fonts.gstatic.com` (the DoD greps `src`); absence of removed strings is checked by the DoD, not by tests.
- Tests never start a real simulation (jsdom has no `Worker`); mock `@/lib/multi-threaded-simulator` in App tests.
- No pushing; commit on the local working branch only.

## Assumptions
- `type="number"` stays on the shoe-count input (keeps native min/max/step and the existing test); "free text" means the field holds whatever the user types in local string state, committed only on blur/Enter.
- New module `src/lib/settings.ts` (and its test) is within scope as the home of the UI-07 sanitisers, storage keys, shoe-count limits and the `RunSettings` type.
- Clamping rounds to the nearest integer (`Math.round`).
- Penetration label text `Decks Left at Reshuffle` satisfies the owner's "relabel only" decision.
- Milestone 7 may add fields to `BlackjackRules`; the key-driven sanitiser handles boolean additions without change.

## Out of scope
- Re-enabling `react-hooks/static-components` or any lint rule (BLD-04, later milestone).
- Strategy selection by DAS/deck count (SIM-10), other ISSUES entries, DOC-01/DOC-02 beyond the single bullet named above, the stale `--noCheck` note in `CLAUDE.md`.
- Changing chart axes, filters, or the `SimulationResults` tab set.
- Converting penetration to a dealt fraction; renaming the field.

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
# no external font request
cmd: ! grep -rqE 'fonts\.googleapis\.com|fonts\.gstatic\.com' index.html src
expect: exit 0
# theme does not name an unloaded font
cmd: ! grep -q 'Public Sans' src/theme.ts
expect: exit 0
# theme uses the system font stack
cmd: grep -c "fontFamily: 'system-ui, -apple-system" src/theme.ts
expect: 1
# stylesheet referenced once
cmd: ! grep -q 'main.css' index.html
expect: exit 0
# main.tsx still imports main.css
cmd: grep -c '^import "./main.css"' src/main.tsx
expect: 1
# sanitiser module and tests exist
cmd: test -f src/lib/settings.ts && test -f src/lib/settings.test.ts
expect: exit 0
# component tests for chart summary and theme exist
cmd: test -f src/components/TrueCountWinRates.test.tsx && test -f src/theme.test.ts
expect: exit 0
# tooltip hoisted to module scope
cmd: grep -cE '^(export )?function AvgWinTooltip\(' src/components/TrueCountWinRates.tsx
expect: 1
# unused chart locals removed
cmd: ! grep -qE 'yAxisMin|yAxisMax|minCount = -8|maxCount = 8' src/components/TrueCountWinRates.tsx
expect: exit 0
# penetration relabelled
cmd: grep -q 'Decks Left at Reshuffle' src/components/RuleConfiguration.tsx && grep -q 'Decks Left at Reshuffle' README.md
expect: exit 0
# old penetration label gone
cmd: ! grep -q 'Deck Penetration' src/components/RuleConfiguration.tsx README.md docs/DESIGN.md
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
# no hardwareConcurrency in UI
cmd: ! grep -rn 'hardwareConcurrency' src/App.tsx src/components
expect: exit 0
# no new dependencies
cmd: git diff --quiet 2f88d5fb618d9996d4874e0766db39ca35bfac70 -- package.json pnpm-lock.yaml
expect: exit 0
# issues closed
cmd: ! grep -qE '^### (UI-05|UI-06|UI-07|UI-11|UI-13|UI-14) ' docs/ISSUES.md
expect: exit 0
# DOC-01 UI-05 bullet removed
cmd: ! grep -q 'README.md:82' docs/ISSUES.md
expect: exit 0
# behaviour check
manual: Run `pnpm run dev`. (1) Clear the shoe-count field and type 5000: the field shows 5000. (2) Run a simulation, then toggle a rule: "Strategy Used" and the exported JSON still show the rules of the completed run. (3) In DevTools set localStorage `simulation-config` to `{}` and reload: the app loads with the default shoe count.
```
