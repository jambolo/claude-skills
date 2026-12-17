# jewel-thief-m5 — Brief

## Goal
Build the full game loop around the existing board: title screen, job intro, job complete, No way in (narration + stats), high scores, settings, continue/resume, and big-chain narration. All narration is hand-written in the BRAND.md voice and lives in JSON under `src/content/`.

## Context

### Project
- Jewel Thief: noir match-3 desktop game. Tauri 2 shell (`src-tauri/`, Rust), pure rules core (`src-core/`, Rust), frontend `src/` (TypeScript + Vite, no framework, plain DOM).
- Repo root: `/home/john/projects/jewel-thief`. Working branch: `milestone/5-screens-narration`.
- Facts below were read at commit `4bec910`. Line numbers shift with edits; re-verify against live source.

### Commands (run from repo root)
| Purpose | Command |
| --- | --- |
| lint | `pnpm lint` (eslint over the repo; TS via typescript-eslint recommended) |
| typecheck | `pnpm typecheck` (`tsc --noEmit`, strict, noUnusedLocals, noUnusedParameters, noImplicitReturns) |
| format check | `pnpm format:check` (prettier; config `.prettierrc.json`: singleQuote, semi, trailingComma all, printWidth 132) |
| format own files | `pnpm exec prettier --write <path> ...` (source files only, incl. `src/content/*.json`) |
| tests | `pnpm test` (`vitest run`, jsdom, includes `src/**/*.test.ts`) |
| one test file | `pnpm exec vitest run src/<file>.test.ts` |
| build | `pnpm build` (`tsc --noEmit && vite build` → `dist/`) |
| rust tests | `pnpm build >/dev/null && cargo test --workspace` (shell embeds `dist/`) |
| dev app | `pnpm tauri dev` |

- `.prettierignore` excludes `src/assets/`, `*.md`, `docs/...`. Everything else under `src/` (TS, CSS, JSON) is format-checked.
- JSON imports work in TS (`import x from './content/jobs.json'`); `src/test-support/ipc.ts` already imports fixture JSON this way.
- CSS: `index.html` links `/src/styles.css`; `src/main.ts` imports `./assets/tokens.css`. A TS module may also `import './<name>.css'` (Vite bundles it; Vitest stubs it), which lets screens own separate CSS files.

### Frontend modules (`src/`, at 4bec910)
| File | Role |
| --- | --- |
| `api.ts` | Only door to the backend (`invoke`). Types: `Snapshot`, `Stats`, `Phase`, `SwapResult`, `Settings`, `Motion`, `IdleTipOff`, `ScoreEntry`, `Step`. Object `api` with `newGame, resumeGame, swap, tipOff, idleHint, nextJob, snapshot, highScores, getSettings, setSettings, recordPlayTime`. Nothing else may import `@tauri-apps/api`. |
| `screens.ts` | Screen seam: `type Screen = { mount(root, params: unknown): void; unmount(): void }`; `setScreenRoot`, `registerScreen(name, screen)`, `showScreen(name, params?)` (unmounts current, clears root, mounts new), `currentScreen()`, `resetScreens()`. |
| `app.ts` | Controller. Module state: `settings, motion, snapshot, busy, pending, hud, input, clock, idle`. `run(op)` serialises backend ops (one at a time; on error re-reads `api.snapshot()`). `gameScreen` mounts HUD + board + input. `enterSnapshot(snap, rank)` (lines 101–124): `jobComplete` → immediately `api.nextJob()` (to be replaced); `playing` → game screen; `gameOver` → `showScreen('gameOver', {take, highScoreRank, onTakeAJob})`. `launch(root)` (lines 135–149): registers screens, creates play clock + idle timer, `getSettings` → `applySettings` → `enterSnapshot(resumeGame() ?? newGame())`. Exports: `launch, requestSwap, requestTipOff, applySettings, settled, shutdown, currentSnapshot`. |
| `game-over.ts` | M4 placeholder notice ("No way in", take, Take a job button). To be replaced by the No way in screen. |
| `animator.ts` | `playScript(script, { motion, onStep?, onScore? })`; `onScore(step)` receives each `{kind:'score', raw, gain, take, haul, chain}` step as it plays. |
| `board.ts` | `mountBoard, unmountBoard, renderBoard, boardElement, showHint, clearHint, ...`. Board lives in `.jt-frame` inside `section.jt-game`. |
| `hud.ts` | `createHud({take, job, haul, haulTarget})`, `updateHud`, `setTipOffEnabled`. Numbers via `toLocaleString('en-US')`. |
| `motion.ts` | `resolveMotion(setting) → 'full' \| 'reduced'` (system → `prefers-reduced-motion`); `play(el, keyframes, options)` WAAPI wrapper (no-op when `el.animate` missing, as in jsdom); `DURATION = {quick:120, base:240, slow:480}`; `EASE_STEALTH`, `EASE_REVEAL`. |
| `play-clock.ts` | `createPlayClock(send, now?)`: accumulates visible playing time; `setPlaying(bool)`, `flush()` (calls `send(secs)` only when secs > 0, returns secs), `dispose()`; auto-flush every 30000 ms and on hide. In `app.ts`, `send` fires `api.recordPlayTime` without awaiting. |
| `idle.ts` | `createIdleTimer(onIdle, 16000)`: `arm()`, `stop()`. |
| `styles.css` | Global styles: `.jt-game`, `.jt-frame`, `.jt-hud*`, `.jt-button` (Inter, uppercase via CSS, tracked), `.jt-notice*`. |
| `assets/tokens.css` | Brand tokens: colors `--jt-ink/onyx/graphite/slate/smoke/platinum/pearl`, `--jt-text`, `--jt-text-muted`, `--jt-font-display` (Bodoni Moda, roman + italic @font-face), `--jt-font-ui` (Inter), `--jt-space-*`, `--jt-dur-*`, `--jt-ease-stealth`, `--jt-ease-reveal`, `--jt-tracking-label`, `--jt-text-label`, `--jt-text-display`. `@media (prefers-reduced-motion: reduce)` zeroes `--jt-dur-*` (OS setting only, not the in-game setting). |
| `test-support/ipc.ts` | `installIpc(overrides?) → IpcCall[]` mocks every command from `protocol/fixtures/` (override per command with `(args) => result`); `resetIpc()`; `fixtureFor(cmd)`. |
| `test-support/waapi.ts`, `match-media.ts` | `stubAnimate()` records WAAPI calls; `stubMatchMedia(reduce)`. |

### Backend protocol (via `src/api.ts` only)
- `new_game` → Snapshot (fresh game; autosaves, overwriting any save).
- `resume_game` → Snapshot | null (loads the save into the session; null when no save; leaves an in-memory finished game untouched when null).
- `swap(a,b)` → `{script, highScoreRank}`; `highScoreRank` is a 0-based index into the high-score list (0 = top row), non-null only when the swap ended the game and the take made the top 10. On game over the shell records the score and deletes the save.
- `tip_off`, `idle_hint`, `next_job` (jobComplete → playing, next job), `snapshot` → Snapshot | null.
- `high_scores` → `ScoreEntry[]` (≤10, best first; `{take, jobsCompleted, date}`; date ISO-8601 UTC, e.g. `2026-12-06T12:00:00Z`).
- `get_settings` / `set_settings(settings)` → `Settings {motion: 'system'|'reduced'|'full', idleTipOff: 'on'|'off'}`; persisted.
- `record_play_time(seconds)` → Snapshot | null (adds seconds to `stats.timePlayedMs`; 0 is harmless).
- After game over the shell keeps the finished game in memory: `snapshot` and `record_play_time` still work.
- Snapshot: `{board, phase: 'playing'|'jobComplete'|'gameOver', seed, job, take, haul, haulTarget, stats}`; `stats = {moves, take, jobsCompleted, stonesTaken, longestChain, chargedMade, keysMade, timePlayedMs}`. `seed` is an integer < 2^53 (safe JS integer). Save is written after every swap, tip_off, next_job, new_game.
- Protocol gap analysis: every field this milestone needs exists. No shell/core/fixture change is expected.

### Test fixtures (`protocol/fixtures/`, default `installIpc` mapping)
| Command | Fixture | Key values |
| --- | --- | --- |
| new_game, next_job | `snapshot-playing.json` | phase playing, seed 7, job 3, take 4200, haul 1500/2000 |
| resume_game | `snapshot-job-complete.json` | phase jobComplete, seed 7, job 3 |
| snapshot, record_play_time | `snapshot-game-over.json` | phase gameOver, take 4200; stats moves 12, jobsCompleted 2, stonesTaken 96, longestChain 4, chargedMade 2, keysMade 1, timePlayedMs 123456 |
| swap | `swap-result.json` | script waves chain 1 and 2; snapshot phase playing; `highScoreRank: 2` |
| high_scores | `scores.json` | 3 rows: 9000/5, 4200/2, 800/1, all dated `2026-12-06T12:00:00Z` |
| get/set_settings | `settings.json` | `{motion:'reduced', idleTipOff:'off'}` |
- Tests needing other states (no save, gameOver from swap, chain ≥ 4, jobComplete from swap) use `installIpc({ cmd: () => value })` overrides built from `fixtureFor(...)` with fields changed. Do not edit fixture files for frontend-only tests.

### Existing tests that this milestone invalidates
- `src/app.test.ts` "launches into the game screen" expects calls `['get_settings','resume_game','next_job']` and the game screen on launch. Launch now shows the title screen; rewrite.
- `src/app-play.test.ts` "flushes on game over" expects `No way in` text and last record_play_time `{seconds: 4}`; adapt to the new No way in flow.
- `src/game-over.test.ts` tests the M4 notice; replace or delete with `game-over.ts`.
- Other tests in these files that call `launch(root)` and then swap must first navigate title → job intro → board.

### Brand facts (from `docs/branding/BRAND.md`)
- Voice (§3.1): thief's first-person internal monologue, present tense, short sentences, fragments fine, one idea per line, concrete objects, dry wit, at most one wry turn per line. No exclamation marks, no emoji, no ALL CAPS (tracked-caps labels are done by CSS `text-transform`, never literal caps in source text). UI controls use plain neutral language; voice is for narration only.
- Thief (§2): faceless, unnamed, never gendered; only "I" in narration. Code: only the obscenely rich; no one gets hurt, no weapons; take the stones, leave the card. Calling card on the pillow is the recurring device. Beats technology with patience: smart-home hubs, biometric safes, laser grids, superyachts, penthouses, private islands, panic rooms.
- Marks (§3.1, §9): invented surnames only, judged through possessions; never real people or real brands. Art by real artists as set dressing is allowed ("a Basquiat over the minibar").
- Vocabulary (§3.2): level → Job ("Job 4: The Varga penthouse"), score → Take (no currency symbol), progress bar → Haul, hint → Tip-off, game over → No way in, cascade/combo → Chain, power gem → Charged stone, hypercube → Master key, new game → Take a job.
- Sample copy (§3.3), use verbatim in content:
  - Title: `Sweet dreams. I'll let myself in.` / `Somewhere, a man is very sure of his alarm system.` / `Tonight's dress code: black.`
  - Job intro: `Job 3. The Hargreave estate. Twelve cameras, two dogs, and a wine cellar insured for more than the house.` / `Job 7. A penthouse with a panic room. Nobody up here panics.` / `Job 12. Superyacht, international waters. No police. No witnesses. No hurry.`
  - Job complete: `In. Out. A card on the pillow.` / `They'll notice at breakfast.`
  - Big chain: `Careless. Lovely.` / `One thing leads to another.`
  - No way in: `Nothing moves. Time to walk away.` / `The good thief knows when to leave.`
  - Taglines (§3.4) may inspire lines: `Leave only a card.` `The rich sleep. I don't.` `Nothing is ever truly locked.` `Patience is the best lock-pick.`
- Logo (§4): stacked lockup = primary logo on the title screen; pearl on ink; never recolor, glow, shadow, stretch, or animate with bounce. Source: `docs/branding/logo/lockup-pearl.svg` (text outlined; has `role="img"` and aria-label).
- Type (§6): display/job titles Bodoni Moda 500; narration Bodoni Moda Italic 400, sentence case; labels tracked caps 12–13 px; UI/numbers Inter with `font-feature-settings: "tnum"`; Bodoni unreadable below ~18 px; max two weights per screen.
- Color (§5): UI chrome monochrome (ink/onyx/graphite/slate/smoke/platinum/pearl); gem colors only for gems.
- Imagery (§7): no lens flares, sparkles, confetti. Motion (§8): things slip into place, never bounce; `--jt-ease-stealth`; reveals fade up from black; respect reduced motion.
- Content boundaries (§9): no violence, weapons, gore, explicit content, slurs; Teen/PEGI 12.
- Differentiation (§10): no cosmic/mystical/space imagery; never use another match-3 game's announcer words, rank/badge names, stat-screen layout, or warp/space transitions.

## Constraints

### Scope
- Change `src/` only (screens, content data, styles, tests, `src/assets/`). `src-tauri/`, `src-core/`, `protocol/fixtures/` change only if a real protocol gap is found; then add the field in shell + fixtures + `api.ts` with tests (core only if it truly lacks the data).
- No new npm dependencies. No framework.

### Content files (all narration lives here and nowhere else)
- Narration = every line in the thief's voice: title lines, job titles and intros, job complete lines, No way in lines, big-chain lines, high-score empty-state line, and the word lists for procedural jobs. None of it may appear as a string literal in non-test `.ts` files. UI labels (buttons, headings, stat labels, settings labels, confirmation prompt) are not narration and live in TS.
- `src/content/jobs.json` — exact shape: `{ "jobs": [ { "job": 1, "title": "<title>", "intro": "<intro>" }, ... ] }` with exactly 12 entries, `job` 1..12 in order. `title` has no "Job N." prefix and no trailing period; `intro` is one or more full sentences ending in `.`. Displayed as heading `Job <N>. <title>.` plus intro line.
  - job 3: title `The Hargreave estate`, intro `Twelve cameras, two dogs, and a wine cellar insured for more than the house.`
  - job 7: title `A penthouse with a panic room`, intro `Nobody up here panics.`
  - job 12: title `Superyacht, international waters`, intro `No police. No witnesses. No hurry.`
  - the other nine: hand-written, invented surnames (e.g. job 4 `The Varga penthouse`), contemporary luxury venues (penthouses, estates, private islands, vineyards, galleries, chalets, superyachts), concrete security details (biometric safes, laser grids, smart-home hubs, panic rooms, cameras, dogs).
- `src/content/narration.json` — object of string arrays, at least these keys: `title` (≥ 6 lines, the 3 BRAND title lines first), `jobComplete` (≥ 6, both BRAND lines included), `noWayIn` (≥ 5, both BRAND lines included), `bigChain` (≥ 5, both BRAND lines included), `highScoresEmpty` (≥ 1).
- `src/content/procedural.json` — word lists and templates for jobs ≥ 13 (e.g. invented surnames ≥ 20, venues ≥ 12, security details as full sentences ≥ 20). Combined output must read as one heading + intro in the same voice, e.g. `Job 14. The Okonkwo-Lind vineyard. A wine cave with a retina scanner. The dog prefers me.`
- No character `!` anywhere in any `src/content/*.json` file (keys included).
- JSON files are prettier-formatted (`pnpm exec prettier --write src/content/*.json`).

### Content selection (deterministic; no `Math.random` in any non-test `src/**/*.ts` file)
- Jobs 1–12: from `jobs.json`. Jobs ≥ 13: generated from `procedural.json` by a seeded PRNG keyed on `(snapshot.seed, job)` — identical text for the same seed and job across resume and relaunch; varies with job number. `seed` is a safe integer < 2^53: split as `lo = seed % 2**32`, `hi = Math.floor(seed / 2**32)` before 32-bit hashing (`seed | 0` alone drops the high bits).
- Job complete line: seeded by `(seed, job)`. No way in line: seeded by `(seed, job)`. Big-chain line: seeded by `(seed, job, moves)`.
- Title lines: rotate in array order starting at index 0, advancing every 6000 ms while the title screen is mounted; timer cleared on unmount.

### Screens and flow
| Screen | Shows | Controls (exact labels) → effect |
| --- | --- | --- |
| Title | stacked lockup (`src/assets/lockup-pearl.svg`, copied byte-identical from `docs/branding/logo/lockup-pearl.svg`), one rotating narration line (`aria-live="polite"`) | `Take a job` → if a save exists: in-page confirmation (prompt `Taking a job replaces your saved game.`, buttons `Take a job` / `Cancel`; never `window.confirm`), else directly → `new_game` → Job intro. `Continue` (rendered only when a save exists) → saved phase `playing` → Job intro; saved phase `jobComplete` → Job complete. `High scores` → High scores (no highlight). `Settings` → Settings. |
| Job intro | heading `Job <N>. <title>.`, intro line | `Start` → game board (HUD + board of the current snapshot, unchanged) |
| Game | M4 board + HUD; big-chain overlay | swap result phase `playing` → stay; `jobComplete` → Job complete; `gameOver` → No way in with `highScoreRank` |
| Job complete | completion line, current take | `Next job` → `next_job` → Job intro for the new job |
| No way in | heading `No way in`, narration line, then stats: `Take`, `Jobs completed`, `Stones taken`, `Longest chain`, `Charged stones made`, `Master keys made`, `Time played` | `High scores` → High scores highlighting `highScoreRank`; `Take a job` → `new_game` → Job intro (no confirmation: save was deleted at game over); `Title` → Title |
| High scores | heading `High scores`; table columns `#`, `Take`, `Jobs`, `Date`; up to 10 rows; empty state = `highScoresEmpty` line | `Back` → Title. Row at 0-based index `highScoreRank` gets `aria-current="true"` and a visual highlight only when arriving from the game that just ended |
| Settings | heading `Settings`; `Motion`: `Match system` / `Reduced` / `Full`; `Idle tip-off`: `On` / `Off` (radio groups or segmented buttons, keyboard operable) | each change → `set_settings` → `applySettings(result)` immediately (motion and idle behavior update live); `Back` → Title |
- Launch: `get_settings` → `applySettings` → `resume_game` → Title (save exists ⇔ result non-null; keep the resumed snapshot for Continue). Launch never calls `new_game` or `next_job` and never auto-enters the board.
- Returning to Title (from No way in, High scores, Settings) re-checks `resume_game` to decide whether `Continue` shows.
- No way in data order: stop the play clock; flush its pending seconds and, when seconds > 0, `await api.recordPlayTime(seconds)` (the existing `src/app-play.test.ts` test "only sends positive integers" requires every sent value > 0); then `await api.snapshot()`; render stats from that snapshot. The record_play_time call must complete before the snapshot call is issued (assert call order in tests). Time played format: `m:ss` under one hour, `h:mm:ss` at or above (123456 ms → `2:03`). Numbers: `toLocaleString('en-US')`. Dates: `new Date(date).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'UTC' })` (→ `6 Dec 2026`). Rank column 1-based.
- Play clock runs only while the Game screen shows phase `playing`; stopped (and flushed) on Job complete and No way in; not running on Title, Job intro, High scores, Settings.
- Big chain: during `playScript`, the first `score` step of a move with `chain >= 4` shows one `bigChain` line over the board for 2400 ms; at most one per move; non-blocking (never awaited by the move, `pointer-events: none`, input stays live); `aria-live="polite"`; removed on screen unmount.
- Stats layout: our own — narration line first, then a plain label/value list. No rank, badge, title, progress-to-next-rank, "best move", or per-mode breakdown.
- All backend calls stay serialised through the controller's `run(...)` pattern (one op at a time; buttons ignore clicks while busy).

### Visual and motion
- Every screen reveal fades up from black: root element opacity 0 → 1 via `play()` from `src/motion.ts` with `EASE_REVEAL` and `DURATION.slow`, only when the resolved motion mode is `full`; in `reduced` mode content appears with no animation. Title line rotation: crossfade under the same rule. No CSS `transition`/`animation` for reveals or narration (CSS ignores the in-game Motion setting). No bounce, scale-pop, slide-in, warp, zoom, or starfield effects.
- Narration text: Bodoni Moda Italic 400 (`font-family: var(--jt-font-display); font-style: italic`), sentence case, ≥ 18 px. Job titles/headings: Bodoni Moda 500. Labels/buttons: existing `.jt-button` / tracked caps via CSS. Numbers: Inter with `font-feature-settings: "tnum"`. Monochrome chrome only.
- Buttons are native `<button type="button">`; each screen focuses its primary button on mount (title: `Take a job`; intro: `Start`; complete: `Next job`; No way in: `Take a job`; high scores and settings: `Back`).

### Copy validation test (required, Vitest)
For every string value (recursively) in every `src/content/*.json` file:
- no `!`; no emoji (`/\p{Extended_Pictographic}/u`); no all-caps word (`/\b[A-Z]{2,}\b/`).
- no banned term, case-insensitive whole word/phrase: announcer words `excellent, awesome, incredible, unbelievable, spectacular, extraordinary, blazing speed, level complete, level up, get ready, game over, welcome back, good job`; competitor names `bejeweled, hyperspace, hypercube, power gem`; rank names `gemwasher, appraiser, geologist, gemologist, jeweler, polisher, bezelier, etcher, engraver, gemcarver, lapidary, glyptographer, jewelcrafter, journeyman, apprentice, legendary`; generic game words `level, score, combo, cascade, hint, bonus, points`; space/warp words `warp, cosmic, galaxy, galactic, nebula, planet, orbit, starship, teleport`; weapons/violence `gun, pistol, knife, blood, kill, shoot`; real marks `bezos, musk, zuckerberg, buffett, arnault, branson, rockefeller, rothschild, getty, onassis, vanderbilt, kardashian`; real brands `rolex, cartier, tiffany, hermes, hermès, gucci, chanel, prada, bulgari, bvlgari, dior, versace, louis vuitton, van cleef, harry winston, de beers, patek philippe, audemars piguet, ferrari, lamborghini, bugatti, rolls-royce, bentley, maserati, porsche`.
- every complete narration line (all `jobs.json` intros, all `narration.json` lines, generated procedural intros) ends with `.`; `jobs.json` has 12 entries with `job` 1..12 and non-empty title/intro.
- procedural: same `(seed, job)` → identical text; jobs 13..40 for seed 7 all produce valid lines passing the same checks.
- every rendered screen's `textContent` contains no `!`.

### Transition tests (required, Vitest + `installIpc`)
One test at least per edge: launch → Title (no save: no Continue; save: Continue shown); Title Take a job (no save) → new_game → Job intro → Start → board; Title Take a job (save) → confirm → Cancel stays on Title / Take a job → new_game; Continue (playing save) → Job intro with saved job text → board with the saved board/take; Continue (jobComplete save) → Job complete → Next job → next_job → Job intro; swap → jobComplete → Job complete; swap → gameOver → No way in (record_play_time awaited before snapshot; stats rendered from snapshot: `4,200`, `2`, `96`, `4`, `2`, `1`, `2:03` with default fixtures); No way in → High scores (row `highScoreRank` highlighted) / Take a job / Title; Title → High scores (no highlight) → Back; Title → Settings → change motion and idle tip-off (set_settings args, applySettings effect) → Back; big chain ≥ 4 shows a line and clears after 2400 ms, chain < 4 shows none; title line rotates after 6000 ms; job ≥ 13 intro is stable for the same seed.

## Assumptions
- Protocol is complete for this milestone (verified at 4bec910: rank, stats incl. timePlayedMs, seed, phases, settings, scores all present; `random_seed()` < 2^53).
- `highScoreRank` is 0-based (`persist::insert_score` returns the insertion index).
- A save exists exactly when `resume_game` returns non-null; the save is deleted at game over, so `Take a job` from No way in needs no confirmation.
- jsdom lacks `Element.animate`; `play()` no-ops there, so tests need no WAAPI stub unless asserting animation calls (`stubAnimate()` available).
- Settings are reachable from Title only; High scores from Title and No way in.

## Out of scope
- Sound, music, illustrated backgrounds, thief silhouette art, calling-card animation.
- Changes to board, animator, input, HUD behavior beyond wiring screen transitions and the big-chain overlay.
- Pause menu or in-game settings access; quitting to title mid-job.
- Localisation; any change to scoring, tuning, or rules in `src-core/`.
- CI/CD workflow changes, packaging, release.

## Definition of Done (project)
```dod
# frontend lint
cmd: pnpm lint
expect: exit 0
# frontend typecheck
cmd: pnpm typecheck
expect: exit 0
# frontend format
cmd: pnpm format:check
expect: exit 0
# frontend tests
cmd: pnpm test
expect: exit 0
# frontend build
cmd: pnpm build
expect: exit 0
# rust tests
cmd: pnpm build >/dev/null && cargo test --workspace
expect: exit 0
# narration files present
cmd: [ "$(ls src/content/*.json 2>/dev/null | wc -l)" -ge 1 ] && echo present
expect: present
# no exclamation marks in narration
cmd: grep -rn '!' src/content --include='*.json' | wc -l
expect: 0
# game loop
manual: in `pnpm tauri dev`: title shows lockup and rotating lines; Take a job → job intro → board → job complete narration → next job intro; quit mid-job and relaunch shows Continue and restores the exact board, take and job text; No way in shows narration and stats; high scores list the game; settings persist across relaunch; copy reads in the BRAND.md voice
```
