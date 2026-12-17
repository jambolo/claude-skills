# CLAUDE.md — `new-project` family

Guidance for the `new-*-project` scaffolders. See the repo root `CLAUDE.md` for skill anatomy and repo-wide conventions.

The design is in [docs/design.md](docs/design.md) and the decisions are in [docs/adr/](docs/adr/README.md). Keep both current when the design changes.

- A mechanic that more than one scaffolder needs goes in `new-project-tools/scripts/scaffold.sh`, not in a `SKILL.md`. A `SKILL.md` holds only what is specific to its language.
- The "Rules" section is the same in every scaffolder (`new-generic-project` has no `$T`). Edit all of them together.
- After changing the script or a workflow template, run `bash new-project/new-project-tools/scripts/selftest.sh`; it must report 0 failed. Then run the changed skill in an empty directory.
- A change to `scaffold.sh`'s commands or options can break every scaffolder: bump `new-project-tools` major and update them in the same commit.
- `advent-of-code` bootstraps through these skills, so behavior changes here reach it.
