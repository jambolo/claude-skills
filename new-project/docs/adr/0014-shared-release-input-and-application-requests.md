# 0014. Callers state requirements; scaffolders map them to a kind

**Status:** Accepted
**Date:** 2026-12-17

## Context

`advent-of-code` configured each scaffolder with language-specific notes and set up other languages itself. Any scaffolder change could make those notes wrong.

## Decision

- Every language skill accepts **release** `on` or `off` ([0007](0007-publishing-jobs-follow-scaffold-kind.md)). It is named for the workflow it adds, which also tags versions and merges `develop`, not only publishes.
- Every language skill maps a request for an "application" to one of its kinds: C++ `executable`, Haskell library + executable, Rust `bin`, TypeScript `cli` (`app` if the request mentions a browser). Julia and Tauri have one kind.
- `new-julia-project` converts a repo-style name to a Julia identifier itself.
- `new-generic-project` covers every other language, without CI.

## Consequences

- A caller passes one request, such as "an application with release `off`", and never edits a scaffolder's output.
- A new scaffolder must support both.
