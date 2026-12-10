# CLAUDE.md — `skill-management` family

Guidance for the `skill-version-check` and `script-version-check` skills. See the repo root `CLAUDE.md` for skill anatomy and repo-wide conventions.

The skills' design — refresh, statuses, kinds, leftovers, sync rules, and the two script ports — is in [docs/design.md](docs/design.md); decisions are in [docs/adr/](docs/adr/README.md). Keep both current when the design changes.

## Two script ports per skill, kept in sync

Each skill's comparison logic exists as a PowerShell and a bash port (see `docs/design.md`). **An edit to one must be mirrored in the other.** Keep the bash ports free of `jq` as a requirement and of gawk-only features, and keep `*.sh` pinned to LF in `.gitattributes`.
