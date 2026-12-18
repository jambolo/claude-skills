# 0016. Shared mechanics are one script in a sibling skill

**Status:** Accepted
**Date:** 2026-12-17

## Context

Most of each `SKILL.md` was the same prose: creating the repo, merging `.gitignore`, checking the license, resolving badge owners, listing and updating action pins, deleting jobs, existing-project rules, and workflow descriptions. The model re-read it and did it by hand on every run, and each fix had to be made in up to seven files.

## Decision

- `new-project-tools/scripts/scaffold.sh` does all of it. The skills call it and keep only what is specific to their language.
- Templates are folder trees per kind or layer, so one command copies and fills them.
- Workflow behavior is described once, in the [design](../design.md). The YAML is the reference.
- The script ends with a report: commits, uncommitted files, and what the user still has to do.

## Consequences

- The seven skills went from 99 KB to 30 KB, and a scaffold takes a few commands instead of dozens.
- The deterministic parts have an offline self-test.
- `new-project-tools` must be installed next to the scaffolders, which stop if it is missing. `skill-version-check` installs it with them.
- The scaffolders needed bash and `curl`. Since 2026-12-18 a PowerShell port removes that requirement on Windows ([0018](0018-the-shared-script-ships-as-bash-and-powershell-ports.md)).

## Alternatives considered

- A copy of the script in each skill: self-contained folders, but seven copies to keep the same.
- One `new-project` skill with a file per language: less to install, but it would remove the seven names that users and `advent-of-code` call, and their specific triggers.
