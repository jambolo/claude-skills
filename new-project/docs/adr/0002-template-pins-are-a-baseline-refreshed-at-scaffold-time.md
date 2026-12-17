# 0002. Template version pins are a baseline, updated at scaffold time

**Status:** Accepted
**Date:** 2026-06-09
**Commits:** ed4d9ac, 167878f, c5577ac, 7cb1c8f

## Context

Version pins in templates go stale, and nothing updates them in this repo.

## Decision

A pin in a template is a starting point. `scaffold.sh` updates it in the copied file, reading tags with `git ls-remote` (no login needed):

| Pin | Becomes |
| --- | --- |
| Versioned action | Latest stable major (`@v7`), or the exact tag if the action has no moving major ref |
| CMake `GIT_TAG`, including commented examples | Exact latest stable tag |
| CMake policy maximum | The local CMake, if newer; the minimum never changes |
| Cargo requirements (Tauri) | Latest, through `cargo add` |
| Haskell GHC | The local `ghc`, because cabal bounds `base` to it |
| A channel or tool name (`@stable`, `lts/*`, `@cargo-llvm-cov`, Julia `'1'`) | Unchanged |

## Consequences

- Scaffolding needs access to github.com. If a lookup fails, the script warns and keeps the old pin.
- Templates may lag without harm.
- An update can cross a major version and break a template. The script names every pin it moved.
- Pinning actions to a major gives automatic patches at the cost of exact reproducibility. CMake dependencies don't make that trade.

## Alternatives considered

- Hand-bumped versions, such as `node-version: 24`: always stale.
- Update bots in the scaffold (Julia's CompatHelper, TagBot, Dependabot): disabled in favor of one rule for all languages.
