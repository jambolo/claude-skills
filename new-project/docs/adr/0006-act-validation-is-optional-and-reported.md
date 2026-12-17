# 0006. Checking workflows with act is optional and reported

**Status:** Accepted
**Date:** 2026-07-09
**Commits:** ed4d9ac, ba697a6, c5577ac

## Decision

If `act` is installed and Docker is running, the scaffolder runs the two jobs that work in a Linux container, `build-and-test` and `lint-and-format`. Otherwise it reports that the check was skipped and why. The Windows and macOS legs, `coverage`, and `release.yml` are never checked this way. For Tauri, a timeout on the slow first run also counts as skipped.

`new-cpp-project` doesn't use act, because its empty placeholder sources don't build.

## Consequences

- A missing tool never fails a scaffold, but a broken template may not show until the first push.

## Alternatives considered

- Requiring act and Docker (ed4d9ac): heavy prerequisites for a partial check.
