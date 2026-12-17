# 0012. Scaffolds start at version 0.0.1 with `master` and `develop`

**Status:** Accepted
**Date:** 2026-12-15
**Commits:** c2a5ed9

## Context

The workflows expect git-flow branches, but the first branch was whatever `init.defaultBranch` named, and `develop` didn't exist. Initial versions followed each generator's default.

## Decision

- Every generated manifest starts at `0.0.1`.
- The commits are made on `master`. The last step branches `develop` from it and stays on `master`.

## Consequences

- The first push triggers the workflows whatever the machine's Git settings.
- With release `on`, the first push to `master` tags `v0.0.1`. `develop` must be on the remote by then, and the scaffolder's report says so.
