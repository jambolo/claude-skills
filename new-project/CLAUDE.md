# CLAUDE.md — `new-project` family

Guidance for the `new-*-project` scaffolders. See the repo root `CLAUDE.md` for skill anatomy and repo-wide conventions.

The design is in [docs/design.md](docs/design.md) and the decisions are in [docs/adr/](docs/adr/README.md). Keep both current when the design changes.

- A mechanic that more than one scaffolder needs goes in the shared script, not in a `SKILL.md`. A `SKILL.md` holds only what is specific to its language.
- The shared script is two ports, `new-project-tools/scripts/scaffold.sh` (bash) and `Scaffold.ps1` (PowerShell 5.1 and 7), with the same commands, options, and output lines. **An edit to one must be mirrored in the other**, and each has its own self-test (`selftest.sh`, `Selftest.ps1`).
- Every step in a `SKILL.md` gives a `bash` block and a `powershell` block that do the same thing. Neither may start the other shell, and a PowerShell block must not depend on `sed`, `awk`, `curl`, or other POSIX tools.
- The "Rules" section is the same in every scaffolder (`new-generic-project` has no `$T`). Edit all of them together.
- After changing either port or a workflow template, run `bash new-project/new-project-tools/scripts/selftest.sh` and `pwsh new-project/new-project-tools/scripts/Selftest.ps1`; each must report 0 failed. Then run the changed skill in an empty directory.
- A change to the script's commands or options can break every scaffolder: bump `new-project-tools` major and update them in the same commit.
- `advent-of-code` bootstraps through these skills, so behavior changes here reach it.
