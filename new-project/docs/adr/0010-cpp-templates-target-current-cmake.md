# 0010. C++ templates target current CMake: 3.28 for executables, 4.5 for libraries

**Status:** Accepted
**Date:** 2026-11-24
**Commits:** 7cb1c8f

## Context

A new project has no existing users to support, so it can start from current practice. The author wants new projects to use current CMake features.

## Decision

Use a built-in CMake feature instead of a hand-written one, and accept the minimum version it needs:

- **Executable: 3.28**, which Ubuntu 24.04 ships. It is the first with everything the template uses: the FetchContent options, `block()`, header verification, and `CMAKE_COMPILE_WARNING_AS_ERROR`.
- **Library: 4.5**, for CPS export, `SemanticVersion` compatibility, `install(SBOM)`, and Doxygen's `USES_TERMINAL`.

Other choices in the templates:

- Policies are set by a version range, not one by one.
- An installed dependency is preferred to a download (`FIND_PACKAGE_ARGS`).
- Warnings are errors only in the `ci` preset, and never for third-party code.
- Doxygen is configured by variables in `CMakeLists.txt`, not a `Doxyfile`.

## Consequences

- Anyone who builds a scaffolded library from source needs CMake 4.5 or newer.
- `SemanticVersion` treats `0.x` releases as incompatible with each other.

## Alternatives considered

- One minimum for both kinds: either an unnecessary requirement for executables or fewer packaging features for libraries.
- 3.23 with workarounds (until 7cb1c8f), including a 2,951-line `Doxyfile.in`.
