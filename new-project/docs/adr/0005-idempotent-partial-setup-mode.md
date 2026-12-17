# 0005. Every scaffolder also finishes a partially set-up project

**Status:** Accepted
**Date:** 2026-07-09 (revised 2026-12-17)
**Commits:** ba697a6, c5577ac

## Decision

Every step can run on a project that already has its output:

- An existing file is kept, never overwritten. `.gitignore` gains missing rules, and loses only rules that would hide a file the scaffold commits.
- Generation is skipped when the language's manifest exists. Its version is kept.
- Generators that can't run in an existing folder (PkgTemplates, `cabal init`) run in a temporary one, and the missing files are copied in.
- A commit contains only the paths its step names, and is made only if they changed.
- Files that were already uncommitted are reported, and the user's own work is left out of the commits.
- No branch is renamed. A repo without `master` is reported and gets no `develop`.

## Consequences

- Running a scaffolder twice changes nothing.
- The mode adds; it doesn't repair a file that is out of date.
- No scaffolder has to stop and ask about a non-empty folder. Julia did until 2026-12-17.

## Alternatives considered

- Failing when the folder exists (until ba697a6).
- `git add --all` in later steps (until 2026-12-17): swept the user's uncommitted work into scaffold commits.
