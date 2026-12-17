# 0017. Lockfiles are committed, except for Rust library crates

**Status:** Accepted
**Date:** 2026-12-17

## Context

The Rust skill relied on upstream's Rust ignore rules listing `Cargo.lock`, and deleted that rule for binaries. Upstream no longer lists it, so the skill no longer ignored it for libraries.

## Decision

- **Commit `Cargo.lock`** for binaries, applications, services, and workspace roots. Builds are reproducible, and everyone, including CI and deployments, resolves the same dependency versions.
- **Ignore `Cargo.lock`** for a library crate that other packages depend on. Cargo ignores a dependency's lockfile anyway, and committing it causes merge churn and stale assumptions.
- The skills state the rule to `scaffold.sh` explicitly (`--track` or `--ignore`) instead of relying on upstream.
- `pnpm-lock.yaml` is always committed, because CI installs with `--frozen-lockfile`.

## Consequences

- With an existing crate, the kind is read from the manifest: it is a library only if it has no binary target and isn't a workspace root.
