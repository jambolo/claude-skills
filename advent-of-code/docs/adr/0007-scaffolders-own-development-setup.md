# 0007. Scaffolders own all development setup; scaffold passes one requirement

**Status:** Accepted
**Date:** 2026-12-17
**Amends:** [0003](0003-scaffold-delegates-bootstrap-to-new-language-project-skills.md)

## Context

[0003](0003-scaffold-delegates-bootstrap-to-new-language-project-skills.md) delegated the bootstrap to the `new-<language>-project` skills, but the skill kept development knowledge of its own:
- a per-language Notes column (Rust: kind `bin`, skip `release.yml`, drop `coverage`; C++: executable; TypeScript: invoke from the parent directory; Julia: identifier-safe name; Haskell: library + executable)
- a five-step inline bootstrap for other languages, which hardcoded the copyright holder
- a Rust-specific CI fix-up example

Each note had to track the scaffolder it configured, and 3a67c8b and later commits had to correct them as those skills changed.

## Decision

- `advent-of-code` contains only Advent of Code instructions.
- Phase A invokes the language's scaffolder, or `new-generic-project` for any other language. It passes one requirement to every scaffolder: project name `advent-of-code-<year>`, the language, "an application with release `off`".
- Each scaffolder maps "application" to its own kind and handles its own naming rules. The `new-project` family adds the shared `release` input, a TypeScript `cli` kind, and Julia name conversion to support this.
- The inline bootstrap is removed.
- CI is checked against the restructured layout, without language-specific instructions.

## Consequences

- A scaffolder change no longer needs a matching edit here unless it breaks the requirement.
- Scaffolding needs `new-generic-project` installed for languages without a dedicated scaffolder. There is no fallback inside this skill.
- The README rewrite keeps the scaffolder's badge lines.
