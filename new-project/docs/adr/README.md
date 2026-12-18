# Architecture decision records — `new-project` family

Each record states a decision that still holds and why. When a decision changes, revise its record and note the date; Git has the earlier text. Start a new record for a new decision. The design itself is in [../design.md](../design.md).

| # | Decision | Date |
| --- | --- | --- |
| [0001](0001-shared-ci-cd-workflow-topology.md) | Workflows are bundled templates with one shared job topology | 2026-06-09 |
| [0002](0002-template-pins-are-a-baseline-refreshed-at-scaffold-time.md) | Template version pins are a baseline, updated at scaffold time | 2026-06-09 |
| [0003](0003-pnpm-only-for-node-scaffolds.md) | Node-based scaffolds use pnpm only | 2026-06-10 |
| [0004](0004-generator-preference-order.md) | Prefer the language's generator, then upstream rules, then bundled templates | 2026-07-09 |
| [0005](0005-idempotent-partial-setup-mode.md) | Every scaffolder also finishes a partially set-up project | 2026-07-09 |
| [0006](0006-act-validation-is-optional-and-reported.md) | Checking workflows with act is optional and reported | 2026-07-09 |
| [0007](0007-publishing-jobs-follow-scaffold-kind.md) | The release input decides the release workflow; the kind decides the Pages job | 2026-07-09 |
| [0008](0008-scaffold-commit-messages-are-exact-no-attribution-trailers.md) | Scaffold commit messages are exact, with no attribution trailer | 2026-10-16 |
| [0009](0009-cpp-builds-are-driven-by-a-committed-cmakepresets-json.md) | C++ build settings live in a committed `CMakePresets.json` | 2026-11-24 |
| [0010](0010-cpp-templates-target-current-cmake.md) | C++ templates target current CMake: 3.28 for executables, 4.5 for libraries | 2026-11-24 |
| [0011](0011-cpp-scaffolds-ship-a-clang-format.md) | C++ scaffolds include a `.clang-format` | 2026-11-26 |
| [0012](0012-scaffolds-start-at-0-0-1-on-master-and-develop.md) | Scaffolds start at version 0.0.1 with `master` and `develop` | 2026-12-15 |
| [0014](0014-shared-release-input-and-application-requests.md) | Callers state requirements; scaffolders map them to a kind | 2026-12-17 |
| [0016](0016-shared-mechanics-are-one-script.md) | Shared mechanics are one script in a sibling skill | 2026-12-17 |
| [0017](0017-lockfiles-are-committed-except-for-library-crates.md) | Lockfiles are committed, except for Rust library crates | 2026-12-17 |
| [0018](0018-the-shared-script-ships-as-bash-and-powershell-ports.md) | The shared script ships as a bash port and a PowerShell port | 2026-12-18 |

0013 and 0015 were merged into 0001 and 0007 on 2026-12-17.
