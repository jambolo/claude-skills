# issue-fixes-m2 — Brief

## Goal
Restore UI styling lost under MUI 9.6 (UI-01, UI-02), fix the shoe-count input attributes (UI-03) and the `ErrorFallback` typing (UI-04), make `tsc` pass and gate `pnpm run build` on it (BLD-01), and add a GitHub Actions CI workflow (BLD-03). Close the six issues in `docs/ISSUES.md` and update docs.

## Context

### Repository
- Root: `/home/john/projects/blackjack-simulator`. Working branch `milestone/2-type-safety-ci`, starting commit `a215ece83fed21c32184c95644b78ed18f29982f`.
- Stack: React 19, TypeScript ~6.0, Vite 8, MUI `@mui/material` 9.6.0 (installed), `react-error-boundary` 6.1.7, Recharts. Package manager: pnpm 10 (`"packageManager": "pnpm@10.20.0"` in `package.json`). Never use npm or yarn.
- `tsconfig.json`: `include: ["src"]`, `noEmit: true`, `strictNullChecks: true`, `jsx: react-jsx`, path alias `@/*` -> `./src/*`. Test files under `src/` ARE type-checked by `tsc --noEmit`.
- Theme: `src/theme.ts` exports `appTheme` (palette primary `#1f7a4d`, secondary `#b88a2a`; typography h4/h5 weight 700, h6 weight 600). Resolved palette values (verified): `text.secondary` = `rgba(0, 0, 0, 0.6)`, `success.main` = `#2e7d32`, `error.main` = `#d32f2f`, `primary.main` = `#1f7a4d`. `appTheme.vars` is unset (no CSS variables; sx emits literal colours).
- `src/main.tsx` renders `<ThemeProvider theme={appTheme}><CssBaseline/><ErrorBoundary FallbackComponent={ErrorFallback}><App/></ErrorBoundary></ThemeProvider>`.

### Commands (run from repo root)
| Command | Effect | State at starting commit |
| --- | --- | --- |
| `pnpm install --frozen-lockfile` | install deps | ok |
| `pnpm run lint` | `eslint .` | exit 0 |
| `pnpm exec tsc --noEmit` | type check | 34 errors (32 UI-01 TS2769, 1 UI-03 TS2322 `SimulationConfiguration.tsx(20,11)`, 1 UI-04 TS2322 `main.tsx(15,20)`) |
| `pnpm test` | `vitest run` | 6 files, 63 tests pass |
| `pnpm run build` | currently `tsc -b --noCheck && vite build` | exit 0 (chunk-size warning is expected, not an error) |

### Test setup (from milestone 1)
- `vitest.config.ts` merges `vite.config.ts`; two projects: `unit` (node, `src/**/*.test.ts`) and `dom` (jsdom, `src/**/*.test.tsx`). `@/` alias works in tests.
- Tests colocated next to the code (e.g. `src/components/Foo.test.tsx`). Globals OFF: import `describe`, `it`, `expect`, `afterEach`, `vi` explicitly from `'vitest'`. Use `render`, `screen`, `cleanup`, `fireEvent` from `@testing-library/react`; call `cleanup()` in `afterEach`.
- `@testing-library/jest-dom` is NOT installed: no `toHaveStyle`/`toHaveAttribute`; use `window.getComputedStyle(el).<prop>` and `el.getAttribute(name)` with `toBe`.
- Existing: `src/App.test.tsx` (App render smoke test, asserts text `Blackjack Simulation Tool`).
- jsdom has no `Worker`: component tests must never start a simulation (never click Run, never call `runSimulationMultiThreaded`).
- `src/components/SimulationResults.tsx` lazy-loads `TrueCountWinRates` via `React.lazy`; content inside it needs `await screen.findBy...`.

### Verified jsdom 31 / emotion facts (for style assertions)
- `getComputedStyle` applies rules from `<style>` elements (emotion's injected sx classes): a rule `.a{font-weight:700;display:block;justify-content:space-between;color:rgba(0, 0, 0, 0.6)}` reads back as `700`, `block`, `space-between`, `rgba(0, 0, 0, 0.6)`.
- Hex colours read back normalized: `#2e7d32` -> `rgb(46, 125, 50)`; `#d32f2f` -> `rgb(211, 47, 47)`.
- Unstyled element: `color` `rgb(0, 0, 0)`, `fontWeight` `400`.
- A style test must FAIL on the pre-fix code: pick sites where the fix changes the computed value. Under `appTheme`, `h5` is already weight 700 and `h6` is 600 — so `fontWeight={700}` on an `h5` proves nothing; on an `h6` (e.g. `src/components/PerformanceStats.tsx` `variant="h6" color="primary" fontWeight={700}`) it does. Render components inside `<ThemeProvider theme={appTheme}>` (import `ThemeProvider` from `@mui/material`, `appTheme` from `@/theme`).

### MUI 9.6.0 facts (verified against installed package)
- `Typography` and `Stack` no longer treat `fontWeight`, `display`, `justifyContent`, `alignItems` as style props: they become DOM attributes with no CSS (and a TS2769 error).
- `Typography` `color` only styles palette keys `primary`, `secondary`, `success`, `error`, `info`, `warning` and `textPrimary`, `textSecondary`, `textDisabled`. Dotted paths (`"text.secondary"`, `"success.main"`, `"error.main"`, `"primary.main"`, `"secondary.main"`) produce NO colour and are NOT flagged by `tsc`.
- `sx` accepts palette paths: `sx={{ color: "text.secondary" }}` works.
- `TextField` forwards native `<input>` attributes via `slotProps={{ htmlInput: { ... } }}`; legacy `inputProps` lands on the root `div`.
- No other system props exist on `Box`/`Grid`/`Stack`/`Typography` in `src` (grep verified at starting commit).

### Issue detail (line numbers read at commit `a215ece`; edits shift them — re-verify against live source with the greps below)

UI-01 — 32 sites, all on single-line opening tags. Props `fontWeight`, `display` on `Typography`; `justifyContent`, `alignItems` on `Stack`.
- `src/App.tsx:135`
- `src/components/BettingReturns.tsx:47,48,49,50,67,73`
- `src/components/PerformanceStats.tsx:38,48,58`
- `src/components/RuleConfiguration.tsx:47,48`
- `src/components/SimulationProgress.tsx:29,52,59,66,73`
- `src/components/SimulationResults.tsx:28,51,179,183,187,191`
- `src/components/StrategyStatus.tsx:36,47`
- `src/components/TrueCountWinRates.tsx:51,88,89,104,110,116,124`
- Locate: `grep -rnE '<(Typography|Stack)[^>]*\b(fontWeight|display|justifyContent|alignItems)=' src` (32 lines at start).
- Fix: move each prop into `sx` (`sx={{ fontWeight: 700 }}`, `sx={{ display: "block" }}`, `sx={{ justifyContent: "space-between", alignItems: "center" }}`); when the tag already has `sx`, merge into that one `sx` object (7 UI-01 lines already have `sx`).

UI-02 — 46 lines, all `Typography`, all single-line opening tags. Value counts: `"text.secondary"` 37, `"primary.main"` 2, `"secondary.main"` 1, `"error.main"` 1, ternary `{<cond> ? "success.main" : "error.main"}` 5.
- `src/App.tsx:114,138,141`
- `src/ErrorFallback.tsx:20`
- `src/components/BettingReturns.tsx:42,66,67,72,73`
- `src/components/PerformanceStats.tsx:36,46,56`
- `src/components/RuleConfiguration.tsx:163,164,165,166`
- `src/components/SimulationConfiguration.tsx:29`
- `src/components/SimulationProgress.tsx:33,55,62,66,69,73,76,83,84`
- `src/components/SimulationResults.tsx:27,28,148,178,182,186,190`
- `src/components/StrategyStatus.tsx:50,54`
- `src/components/TrueCountWinRates.tsx:52,53,54,87,88,89,103,104,109,110,115`
- Locate: `grep -rnE '<Typography[^>]*\bcolor=(\{[^}]*)?"[a-z]+\.[a-zA-Z]+"' src` (46 lines at start).
- Fix: replace `color=<value>` with an `sx` `color` key carrying the same value: `color="text.secondary"` -> `sx={{ color: "text.secondary" }}`; `color={c ? "success.main" : "error.main"}` -> `sx={{ color: c ? "success.main" : "error.main" }}`; merge into an existing `sx`. Leave already-supported `color="primary"` (7) and `color="secondary"` (1) unchanged.
- Some lines carry both UI-01 and UI-02 (e.g. `src/components/SimulationResults.tsx:28` `<Typography variant="h5" fontWeight={700} color={isPositive ? "success.main" : "error.main"}>` -> `<Typography variant="h5" sx={{ fontWeight: 700, color: isPositive ? "success.main" : "error.main" }}>`).
- `MetricCard` in `src/components/SimulationResults.tsx` already uses `sx={{ color }}` with hex values; only its `fontWeight={700}` is UI-01.

UI-03 — `src/components/SimulationConfiguration.tsx:20` `inputProps={{ min: 1, max: 100000000, step: 1 }}` on the `TextField` labelled `Number of Shoes to Simulate` -> `slotProps={{ htmlInput: { min: 1, max: 100000000, step: 1 } }}`. Leave the onChange clamping (line 24) unchanged. Props: `SimulationConfiguration({ simulationConfig: SimulationConfig, onSimulationConfigChange: (config) => void })`.

UI-04 — `src/ErrorFallback.tsx:5-10` declares its own `ErrorFallbackProps { error: Error; resetErrorBoundary: () => void }`; `:36` renders `{error.message}`. react-error-boundary 6 exports `type FallbackProps = { error: unknown; resetErrorBoundary: (...args: unknown[]) => void }`. Fix: delete the local interface, `import type { FallbackProps } from "react-error-boundary"`, type the component `({ error, resetErrorBoundary }: FallbackProps)`, render `{error instanceof Error ? error.message : String(error)}`. `src/main.tsx:15` (`FallbackComponent={ErrorFallback}`) then type-checks with no edit. `ErrorFallback` also has one UI-02 site (line 20). Its "Try Again" button calls `resetErrorBoundary`.

BLD-01 — `package.json` `scripts.build` is `"tsc -b --noCheck && vite build"`. Change to exactly `"tsc --noEmit && vite build"`; add `"typecheck": "tsc --noEmit"`. Only passes once UI-01, UI-03, UI-04 are merged (tsc must be clean).

BLD-03 — `.github/` holds only `dependabot.yml` (daily npm updates). Add `.github/workflows/ci.yml` (see Constraints, CI workflow). Cannot run locally; gated by file presence, YAML parse (PyYAML available: `python3 -c 'import yaml'`), and structure checks. Note PyYAML parses the `on:` key as boolean `True`.
- Current action releases (checked 2026-12-14): `actions/checkout` v7.0.1, `actions/setup-node` v7.2.0, `pnpm/action-setup` v6.1.1.
- `pnpm/action-setup`: omit the `version` input when `package.json` has `packageManager` (it reads it; a differing `version` errors).
- `actions/setup-node`: `cache: pnpm` requires pnpm already on PATH, so `pnpm/action-setup` runs BEFORE `actions/setup-node`. `node-version: lts/*` matches `DEVELOPMENT.md` prerequisite "Node.js (a current LTS release)".

### Docs to update (line numbers at `a215ece`)
- `DEVELOPMENT.md`:
  - `## Building` table (lines 14-21): `pnpm run build` row -> "Type-check, then production build into `dist/`"; add row `pnpm run typecheck` | "Type-check with `tsc --noEmit`".
  - Lines 23-27: paragraph "`pnpm run build` runs `tsc -b --noCheck` and then `vite build`. Because of `--noCheck`, **the build does not type-check**. Check types with:" plus its ```` ```bash ```` block -> replace with: `pnpm run build` runs `tsc --noEmit` then `vite build`, so a type error fails the build; `pnpm run typecheck` runs the type check alone.
  - `## Testing`, PR checklist item 3 (line 41): "`pnpm exec tsc --noEmit` reports no new errors. It currently fails with errors left over from the MUI 9 and react-error-boundary 6 upgrades (...)" -> "`pnpm run typecheck` passes."
  - `## Testing`: add a CI paragraph: `.github/workflows/ci.yml` runs on every push and pull request: `pnpm install --frozen-lockfile`, `pnpm run lint`, `pnpm run typecheck`, `pnpm test`, `pnpm run build`.
  - `## Deploying` line 66: "No CI or deployment pipeline is configured in this repo." -> "No deployment pipeline is configured; CI (`.github/workflows/ci.yml`) only runs checks."
- `CLAUDE.md` `## Gotchas` line 42: delete the bullet "`pnpm run build` uses `tsc --noCheck`; type-check with `pnpm exec tsc --noEmit`." Leave other bullets.
- `docs/ISSUES.md`:
  - Delete the six entries, each from its `### <ID> ` heading through the line before the next `### ` / `## ` heading: `### UI-01` (line 235), `### UI-02` (250), `### UI-03` (267), `### UI-04` (273), `### BLD-01` (356), `### BLD-03` (365).
  - `## Fix groups and ordering` line 40: delete bullet "- `G-MUI` = UI-01, UI-02, UI-03, UI-04, then BLD-01." (all members closed).
  - `### DOC-01` line 447: delete bullet "- `DEVELOPMENT.md:36` describes the `tsc` errors as leftover type errors: they are runtime regressions (UI-01, UI-03)." (the paragraph it cites is removed).
  - `### DOC-02` line 455: in "`docs/DESIGN.md` Known issues omits SIM-04, SIM-06, SIM-10 (mentioned only in \"Loading\"), UI-01, UI-02, UI-03, UI-05, UI-09." remove "UI-01, UI-02, UI-03, " (now closed).
  - Keep `## Meta` line 8 (historical mention of "UI-01..UI-04") unchanged. End state: `grep -cE 'UI-0[1-4]|BLD-0[13]' docs/ISSUES.md` prints `1`.
- `docs/DESIGN.md`, `README.md`: no references to these issues, `--noCheck`, or CI; no change.

## Constraints
- Styling through `sx` only: no `style=` props, no `styled()`, no new CSS files, no MUI system props, no `Typography` `color` dotted paths.
- JSX opening tags for `Typography`/`Stack` stay on ONE line where they are today (DoD greps are line-based).
- No behaviour change beyond these six issues. Do not touch `src/lib/`, other issues' code, the onChange clamping in `SimulationConfiguration`, or `MetricCard` hex colours.
- No new dependencies of any kind (runtime or dev); `pnpm-lock.yaml` stays byte-identical to `a215ece`.
- `package.json` scripts: `build` exactly `tsc --noEmit && vite build`; `typecheck` exactly `tsc --noEmit`; other scripts unchanged; no other `package.json` field changes.
- Tests: colocated `src/**/*.test.tsx`; at least one assertion per issue; each style assertion must fail on pre-fix code:
  - UI-01 fontWeight: a `Typography` whose variant weight differs from 700 under `appTheme` (e.g. `PerformanceStats` `h6` stat value) -> `getComputedStyle(el).fontWeight` is `700`.
  - UI-01 display: a `BettingReturns` legend caption (`True Count ≤ -3: Bet = 0 (no play)`) -> `display` is `block`.
  - UI-01 alignment: the `RuleConfiguration` header `Stack` containing `Game Rules Configuration` and the reset button -> `justifyContent` is `space-between` and `alignItems` is `center`.
  - UI-02: one `text.secondary` site -> `color` is `rgba(0, 0, 0, 0.6)`; one success/error ternary site -> `rgb(46, 125, 50)` or `rgb(211, 47, 47)` as the condition dictates.
  - UI-03: the `<input>` from `screen.getByLabelText('Number of Shoes to Simulate')` has attributes `min="1"`, `max="100000000"`, `step="1"`.
  - UI-04: `ErrorFallback` with `new Error('boom')` shows `boom`; with the string `'plain failure'` shows `plain failure`; with a non-Error object renders without throwing (`String(value)`); clicking `Try Again` calls `resetErrorBoundary` (`vi.fn()`).
  - Tests must type-check under `tsc --noEmit` and pass `pnpm run lint`.
- CI workflow `.github/workflows/ci.yml`, exactly:
  - `name: CI`; triggers `push` and `pull_request` (no branch filters); `permissions: contents: read`.
  - One job, `runs-on: ubuntu-latest`, steps in this order: `uses: actions/checkout@v7`; `uses: pnpm/action-setup@v6` (no `with.version`); `uses: actions/setup-node@v7` with `node-version: lts/*` and `cache: pnpm`; then exactly five `run` steps, in order: `pnpm install --frozen-lockfile`, `pnpm run lint`, `pnpm run typecheck`, `pnpm test`, `pnpm run build`. No other `run` steps.
- Never push. Never run a formatter or `--fix` on files under `docs/`.

## Assumptions
- Installed `node_modules` matches `pnpm-lock.yaml` (MUI 9.6.0, react-error-boundary 6.1.7, jsdom 31).
- `vite build` succeeds once the type check is clean (it does at the starting commit).
- The workflow is validated locally only by PyYAML parse and structure checks; its first real run happens on GitHub after a later push (not part of this milestone).

## Out of scope
- All other `docs/ISSUES.md` entries (UI-05..UI-14, BLD-04..BLD-07, SIM-*, WRK-*, PERF-*, DOC-* beyond the three edits listed).
- TypeScript `strict` mode, ESLint rule changes, chunk-size warning.
- Deployment pipelines, branch protection, pushing the branch.
- `docs/issue-fixes-m1-*.md` (history only; never modify).

## Definition of Done (project)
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
# build script exact
cmd: node -p 'require("./package.json").scripts.build'
expect: tsc --noEmit && vite build
# typecheck script exact
cmd: node -p 'require("./package.json").scripts.typecheck'
expect: tsc --noEmit
# tests pass
cmd: pnpm test
expect: exit 0
# component tests added
cmd: test "$(find src -name '*.test.tsx' | wc -l)" -ge 2
expect: exit 0
# lint clean
cmd: pnpm run lint
expect: exit 0
# build succeeds
cmd: pnpm run build
expect: exit 0
# no new dependencies
cmd: git diff --quiet a215ece83fed21c32184c95644b78ed18f29982f -- pnpm-lock.yaml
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
# CI workflow triggers
cmd: python3 -c 'import yaml; d=yaml.safe_load(open(".github/workflows/ci.yml")); on=d.get("on", d.get(True)); print(" ".join(sorted(on)))'
expect: pull_request push
# CI workflow run steps
cmd: python3 -c 'import yaml; d=yaml.safe_load(open(".github/workflows/ci.yml")); print("|".join(s["run"] for j in d["jobs"].values() for s in j["steps"] if "run" in s))'
expect: pnpm install --frozen-lockfile|pnpm run lint|pnpm run typecheck|pnpm test|pnpm run build
# CI workflow actions order
cmd: python3 -c 'import yaml; d=yaml.safe_load(open(".github/workflows/ci.yml")); print(" ".join(s["uses"].split("@")[0] for j in d["jobs"].values() for s in j["steps"] if "uses" in s))'
expect: actions/checkout pnpm/action-setup actions/setup-node
# CI pnpm version from packageManager
cmd: python3 -c 'import yaml; d=yaml.safe_load(open(".github/workflows/ci.yml")); print(any("version" in (s.get("with") or {}) for j in d["jobs"].values() for s in j["steps"] if s.get("uses","").startswith("pnpm/action-setup")))'
expect: False
# issues closed
cmd: ! grep -qE '^### (UI-01|UI-02|UI-03|UI-04|BLD-01|BLD-03) ' docs/ISSUES.md
expect: exit 0
# no stale references to closed issues
cmd: grep -cE 'UI-0[1-4]|BLD-0[13]' docs/ISSUES.md
expect: 1
# docs drop noCheck
cmd: ! grep -q -- '--noCheck' CLAUDE.md DEVELOPMENT.md
expect: exit 0
# docs drop leftover-errors paragraph
cmd: ! grep -q 'left over from the MUI 9' DEVELOPMENT.md
expect: exit 0
# docs drop no-CI claim
cmd: ! grep -q 'No CI' DEVELOPMENT.md
expect: exit 0
# docs mention CI and typecheck
cmd: grep -q 'ci.yml' DEVELOPMENT.md && grep -q 'pnpm run typecheck' DEVELOPMENT.md
expect: exit 0
# milestone-1 history untouched
cmd: git diff --quiet a215ece83fed21c32184c95644b78ed18f29982f -- docs/issue-fixes-m1-brief.md docs/issue-fixes-m1-ledger.md
expect: exit 0
# visual check
manual: Run `pnpm run dev` and confirm: stat values are bold; secondary text is grey; positive/negative values are green/red; the "Game Rules Configuration" header has the reset button right-aligned; the betting-strategy legend lines are stacked one per line.
```
