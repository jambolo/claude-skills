# 0012. Scaffolds start at version 0.0.1 on `master`, with `develop` branched from it

**Status:** Accepted
**Date:** 2026-12-15
**Commits:** (this change)

## Context

The CI/CD topology ([0001](0001-shared-ci-cd-workflow-topology.md)) assumes git-flow — `master` released, `develop` integration — but the scaffolders left the branch name to `git init` (the local `init.defaultBranch`, often `main`) and never created `develop`. A fresh scaffold could therefore sit on a branch none of its workflows trigger on, and the `coverage` job and the CD back-merge had no `develop` to target.

Initial versions came from each generator's default: `0.1.0` (cargo, PkgTemplates, Tauri templates), `0.1.0.0` (cabal), `1.0.0` (`pnpm init`), and `0.0.1` (C++ templates).

## Decision

- Every scaffold's manifest starts at version `0.0.1`. Generator defaults that differ are overwritten before the manifest commit; bundled templates carry `0.0.1` directly.
- The seeded commits land on `master`: `git init -b master`; Rust runs `git symbolic-ref HEAD refs/heads/master` before the "New repo" commit because `cargo new` runs `git init` itself; Julia passes `Git(; branch="master")` to PkgTemplates.
- When every other step is done, the skill runs `git branch develop master` and stays on `master`.
- Partial-setup mode ([0005](0005-idempotent-partial-setup-mode.md)) keeps an existing manifest's version and an existing `develop`, and never renames a branch: a repo with no `master` is reported and gets no `develop`.

## Consequences

- A new repo matches the workflows' branch triggers from its first push, and the first CD release tags `v0.0.1` once the version is bumped deliberately past it.
- The scaffolders no longer depend on the machine's `init.defaultBranch`.
- Shipped as a minor bump of all six skills.
- `advent-of-code` scaffolds inherit the behavior through delegation.
