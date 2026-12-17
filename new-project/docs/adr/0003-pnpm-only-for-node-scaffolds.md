# 0003. Node-based scaffolds use pnpm only

**Status:** Accepted
**Date:** 2026-06-10
**Commits:** e5badcf, ba697a6, c5577ac

## Decision

`new-typescript-project` and `new-tauri-project` use pnpm for everything and offer no npm or yarn choice. Any future Node-based scaffolder does the same. The pnpm version is set once, in `packageManager` in `package.json`, and `pnpm/action-setup` has no `version:` input, because the action fails if the two disagree.

## Consequences

- One set of templates and one lockfile format. CI installs with `--frozen-lockfile`.
- A script whose name is also a pnpm command must be called with `pnpm run`. `pnpm docs` runs the built-in command, not the script.

## Alternatives considered

- Letting the user choose npm or pnpm (646403b): twice the templates for the same project.
