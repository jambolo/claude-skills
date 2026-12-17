# 0004. Prefer the language's generator, then upstream rules, then bundled templates

**Status:** Accepted
**Date:** 2026-07-09 (revised 2026-12-17)
**Commits:** e5badcf, ba697a6, c5577ac

## Context

A bundled copy of a tool's default output ages; the tool's own generator doesn't. But a generator whose output is entirely replaced adds only a dependency.

## Decision

For each file, use the first that fits:

1. The language's own generator, when a useful part of its output survives: `cargo init`, `cabal init`, PkgTemplates, `tsc --init`, `pnpm tauri icon`. Adjust its output rather than replacing it.
2. Rules fetched from upstream: `.gitignore` comes from github/gitignore.
3. A bundled template.

Deliberate uses of templates:

| File | Why |
| --- | --- |
| `LICENSE` | The text never changes. `npx license` took the author from npm's configuration and ran the title and copyright lines together, so its output had to be checked and a bundled copy kept anyway. |
| `package.json` | Every field `pnpm init` writes was replaced, except an ISC license that was wrong. |
| `tsconfig.json` for Vite and Tauri | Vite needs `moduleResolution: bundler` and `noEmit`, which `tsc --init` doesn't produce. |
| `CMakeLists.txt` and presets | CMake has no project generator. |

## Consequences

- Non-Node scaffolds no longer need Node or npx.
- If github/gitignore can't be reached, the script warns and the language's rules are written by hand.

## Alternatives considered

- `npx gitignore`: downloads the same files through an extra tool.
- Bundling everything (ed4d9ac, 646403b): stale copies to maintain.
