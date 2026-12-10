# CLAUDE.md — `advent-of-code` family

Guidance for the `advent-of-code` skill. See the repo root `CLAUDE.md` for skill anatomy and repo-wide conventions.

The skill's design — operations, delegated bootstrap, researched layout — is in [docs/design.md](docs/design.md); decisions are in [docs/adr/](docs/adr/README.md). Keep both current when the design changes.

- The scaffold operation delegates bootstrap to the `new-*-project` skills, so a change there can change this skill's output.
