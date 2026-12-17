# 0007. The release input decides the release workflow; the kind decides the Pages job

**Status:** Accepted
**Date:** 2026-07-09 (revised 2026-12-17)
**Commits:** ed4d9ac, 0707970, ba697a6, c5577ac

Includes the former ADRs 0013 and 0015.

## Context

Coverage is feedback for developers. Releases and documentation sites are published. Not every project publishes, and not every kind has an API to document.

## Decision

- **Coverage always ships** if the kind has tests, whatever the release input says. Only the Haskell executable has none.
- **`release.yml` ships only with release `on`.**
- **The kind decides the Pages job.** A library gets `docs`, a TypeScript web app gets `deploy`, and every other application gets neither.

Each skill has one `release.yml` with every job and drops those that don't apply. Rust and TypeScript take a kind input for this; Rust defaults to `bin`, like cargo.

## Consequences

- The workflow commit is "Added GitHub Actions CI/CD workflows" with a release workflow and "Added GitHub Actions CI workflow" without one.
- A C++ executable's coverage report is empty until the project has tests.
- Codecov uploads need a token but don't fail CI without one.
- A project's older `cd.yml` counts as its release workflow.

## Alternatives considered

- Shipping every job and letting the user delete some (ed4d9ac): a fresh repo starts with failing jobs.
- Treating coverage as part of releasing (until 2026-12-17).
