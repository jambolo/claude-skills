# 0009. C++ build settings live in a committed `CMakePresets.json`

**Status:** Accepted
**Date:** 2026-11-24
**Commits:** 7cb1c8f

## Context

The workflows repeated the same CMake flags in five jobs, and a developer had no local equivalent of the CI build.

## Decision

The scaffold commits a `CMakePresets.json` with `dev`, `ci`, `coverage`, and (libraries) `docs` workflow presets. Every workflow job runs a preset and contains no CMake flags. `CMakeUserPresets.json` and `out/` are ignored.

## Consequences

- `cmake --workflow --preset ci` reproduces CI locally.
- The C++ workflow templates need no substitution; only the presets contain the project name.
- The presets depend on options in the template `CMakeLists.txt`: `<name>_BUILD_TESTS`, `<name>_BUILD_DOCS`, and a library's header verification. With an existing `CMakeLists.txt`, the skill reports the missing ones.
- Build trees are in `out/<preset>` (`build/<preset>` until 2026-12-18); `build/` is not used or ignored.

## Alternatives considered

- Flags in each job (until 7cb1c8f).
- Ignoring `CMakePresets.json` as personal settings (until 7cb1c8f); the personal file is `CMakeUserPresets.json`.
