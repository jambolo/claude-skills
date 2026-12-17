# 0008. Scaffold commit messages are exact, with no attribution trailer

**Status:** Accepted
**Date:** 2026-10-16
**Commits:** 3a67c8b

## Decision

Each scaffold commit has exactly the message its skill gives. There is no `Co-Authored-By:` or other trailer, even if the session's commit guidance asks for one. Commits are made through `scaffold.sh`, which adds nothing.

## Why

The content is boilerplate and needs no attribution. Fixed messages also give every scaffold the same history.

## Consequences

- The rule covers only the scaffold's own commits. Later commits follow the project's conventions.
- Every scaffolder's "Rules" section states it, because the session's guidance would otherwise win.
