# 0011. C++ scaffolds include a `.clang-format`

**Status:** Accepted
**Date:** 2026-11-26
**Commits:** 5af7900

## Context

CI checked formatting with no style file, so it enforced clang-format's LLVM default, which nobody had chosen.

## Decision

The scaffold commits a `.clang-format`: Google style, 120 columns, 4-space indent, access modifiers flush with the class.

## Why

All projects should share one style. This one is a compromise between the author's preference and the most common style.

## Consequences

- Editors and CI read the same file.
- There is no `.clang-tidy`; clang-tidy runs its default checks, and any finding fails the lint job.
