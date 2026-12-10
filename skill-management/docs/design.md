# Design — `skill-management` family

Decision records: [adr/](adr/README.md).

Repo self-maintenance: keeping installed copies in step with the repos that own them. Two sibling skills share one model — a semver version line in every owned file, a root `manifest.json` that mirrors it, a bundled comparison script in two ports, and four operations (Refresh, Check, Sync, Bookkeeping) — and differ only in what they target:

| | `skill-version-check` | `script-version-check` |
| --- | --- | --- |
| Repo | `jambolo/claude-skills` (fixed upstream) | whatever repo the cwd is in (its own `origin`) |
| Kinds | `skill`, `agent` | `script` |
| Version source | frontmatter `version:` in `SKILL.md` / `AGENT.md` | `# version:` header comment in the first 15 lines |
| Install target | `~/.claude/skills/<name>/` (folder), `~/.claude/agents/<name>.md` (file) | `~/bin/<name>` (file) |
| Leftovers | `superseded` and `removed` | `removed` only |
| Scripts run from | the repo (`skill-management/skill-version-check/scripts/`) | the skill's install folder (`~/.claude/skills/script-version-check/scripts/`) |

## The shared model

### Manifest

`manifest.json` at the repo root is the inventory of everything the repo owns and the comparison basis for every status ([0001](adr/0001-semver-in-frontmatter-mirrored-by-a-root-manifest.md), [0002](adr/0002-manifest-is-the-comparison-basis-drift-is-an-error.md)). Its presence also marks the repo root: both skills' scripts find the root by walking up from the cwd to the nearest ancestor holding `manifest.json`. The file has the same name in every repo either skill manages ([0009](adr/0009-script-repos-get-a-sibling-skill-not-a-third-kind.md)).

- **Header.** `manifestVersion` (2 for `claude-skills`, 1 for script repos), `updated` (date), and the default install root(s) — `skillInstallRoot` / `agentInstallRoot`, or `installRoot`. The install-root keys are documentation; the scripts take their install roots from their own defaults or flags, not from the manifest.
- **`entries`.** One flat object per owned item: `name`, `version`, `kind`, `path` (relative to the repo root, forward slashes), plus `family` in `claude-skills`. `name` pins the install location (leaf folder name or script filename); `path` locates the source, so family folders stay organizational. Entries are ordered by family then name (skills) or by name (scripts). Every owned item appears; a missing version is an error, never a reason to omit the entry.
- **`kind`.** Mandatory on every entry, with no default. A missing or unrecognized `kind` aborts the whole run rather than being guessed ([0007](adr/0007-agents-share-the-manifest-via-a-kind-discriminator.md)). Each skill accepts only its own kinds, so pointing the wrong skill at a repo fails loudly.
- **`removed`.** Optional top-level array of tombstones `{ "name", "kind", "removed": "<YYYY-MM-DD>" }` ([0010](adr/0010-removals-are-tombstones-in-the-manifest.md)). `kind` is mandatory here too (an invalid one aborts the run) and decides where Check looks. Tombstones are kept indefinitely and dropped only when the name is reused by a live entry of the same kind. `removed` is the one hand-maintained part of the manifest — it cannot be derived from the repo — so regeneration must carry it over unchanged.

The bash ports' `jq`-less fallback parser depends on entries and tombstones staying flat objects ([0005](adr/0005-comparison-ships-as-two-hand-synced-script-ports.md)).

### Statuses

Each row compares three versions: `Manifest`, `Repo` (the repo copy's version line), and `Local` (the installed copy's). Only `Local` vs `Manifest` produces the status:

| Status | Meaning | Sync treatment |
| --- | --- | --- |
| `OK` | local == manifest | nothing to do |
| `OUTDATED` | local < manifest | offered for update |
| `AHEAD` | local > manifest — uncommitted local edits | excluded unless the user explicitly includes it |
| `MISSING` | nothing at the install path | offered for install |
| `UNVERSIONED` | installed copy has no version line (pre-versioning install) | treated as `OUTDATED` |
| `DIFFERENT` | versions not comparable numerically | reported verbatim, excluded unless explicitly included |

`Repo` exists only to detect **manifest drift** (`Manifest != Repo`), reported in its own section. Drift makes the status column untrustworthy, so Sync refuses to run until Bookkeeping clears it, and an empty drift section is a repo invariant checked when validating any change ([0002](adr/0002-manifest-is-the-comparison-basis-drift-is-an-error.md)).

### Operations

- **Refresh** runs first, before every other operation. It pulls the checked-out branch `--ff-only` and never rebases, merges, stashes, resets, or discards local work. Divergence, a pull blocked by local edits, or an unreachable upstream is reported and the operation continues against the local snapshot, with the report saying the answer may be stale and why. A non-default branch is called out. Refresh writes only to the repo, never to an install root ([0004](adr/0004-refresh-first-ff-only-degrade-to-local-snapshot.md)).
- **Check** (the default) is read-only: run the bundled comparison script and summarize — verdict first, table only when something needs attention.
- **Sync** = Check, then copy repo → install root for entries the user confirms. It refuses while drift exists, asks for confirmation first if Refresh could not reach upstream, excludes `AHEAD`/`DIFFERENT` by default, offers to remove reported leftovers (exactly the reported paths, only with confirmation; declining is accepted with a warning that the obsolete item is still live), and re-runs Check at the end. It never copies install root → repo.
- **Bookkeeping** regenerates the manifest from the repo's version lines (carrying `removed` over), bumps an entry's version, or records a removal as a tombstone.

### Unowned installs and leftovers

The install roots are shared directories. Anything there that is neither a manifest entry nor a tombstone is out of scope: the scripts skip it and the report never mentions it ([0008](adr/0008-unowned-installs-are-ignored-except-superseded.md), superseding [0006](adr/0006-orphans-are-reported-not-deleted-except-superseded.md)). The only items either skill may delete are name-derived **leftovers**, listed by Check and removed by Sync with confirmation:

- **`removed`** — an installed item whose name and kind match a tombstone and that is not a live entry of that kind again ([0010](adr/0010-removals-are-tombstones-in-the-manifest.md)).
- **`superseded`** (`skill-version-check` only) — an installed item whose name the manifest now lists under the other kind: the old copy left behind by a skill ↔ agent conversion, which would otherwise keep dispatching alongside its replacement.

### Versioning and bump policy

A version bump rides in the same commit as the content edit, and the manifest entry is updated in that commit too — a commit is the unit of release ([0003](adr/0003-version-bumps-ride-in-the-content-commit.md)). Levels are chosen by caller impact:

- **patch** — wording, typos, clarifications (for scripts: comment or output changes) that do not change behavior.
- **minor** — new, backward-compatible capability; for an agent also a changed `model`, `effort`, `tools`, or `maxTurns`; for a script a new option or supported input.
- **major** — changed operation names, inputs, or artifact formats (for scripts: arguments, flags, output format, or side effects); for skills/agents also a change of kind.

Removing an owned item is likewise a same-commit obligation: drop the entry and add a tombstone. Where one edit lands in several files (the `project-management` "Shared model" section), every affected entry is bumped together.

## skill-version-check

Keeps the skills installed under `~/.claude/skills/` and the agents under `~/.claude/agents/` in step with this repo. Every `SKILL.md` and `AGENT.md` carries a semver `version:` directly under `name:` in its frontmatter, mirrored by its manifest entry.

- **Repo root.** The cwd or its nearest ancestor holding `manifest.json`; else the one known clone path (`C:\Users\<user>\Projects\Claude\claude-skills`); else ask the user, or offer to clone upstream. Never a guessed third location.
- **Refresh.** Pulls from `jambolo/claude-skills` on GitHub. It first verifies that `origin` is that repo (HTTPS or SSH form); if it is anything else, or the folder is not a git repo, it stops without pulling and never adds or rewrites a remote. Upstream is pinned, so a fork cannot be driven without editing the skill ([0004](adr/0004-refresh-first-ff-only-degrade-to-local-snapshot.md)).
- **Kinds.** Skills and agents are peers ([0007](adr/0007-agents-share-the-manifest-via-a-kind-discriminator.md)): every entry declares `"kind"` as `"skill"` or `"agent"`. The kind selects the layout — `<path>/SKILL.md` → `<skillInstallRoot>/<name>/SKILL.md`, or `<path>/AGENT.md` → `<agentInstallRoot>/<name>.md`. A leaf holding both files is an error (one name, one kind).
- **Check.** One row per entry with `Name`, `Kind`, `Manifest`, `Repo`, `Local`, `Status`; then a **Manifest drift** section and a **Leftovers** section whose `Kind` reads `skill (superseded by agent)` / `agent (superseded by skill)` or `skill (removed)` / `agent (removed)`; then a `Summary:` line of per-status counts.
- **Sync.** A skill leaf is mirrored as a folder with delete semantics (`robocopy /MIR` on Windows, `rsync -a --delete` elsewhere, or remove-and-copy without `rsync`), preserving the `+x` bit on `scripts/*.sh`. An agent is copied as the single file `<name>.md`; the agents folder holds agents the repo does not own, so it is never mirrored or pruned. Leftovers are removed as a folder (skill) or file (agent). Agent definitions load at session start, so a new or changed agent needs a new Claude Code session.
- **Bookkeeping.** Regenerates the manifest by walking `*/*/SKILL.md` and `*/*/AGENT.md`, or bumps an entry.
- It never copies install root → repo, and it never reads, reports, or touches plugin skills and agents under `~/.claude/plugins/`.

```powershell
& ".\skill-management\skill-version-check\scripts\Compare-SkillVersions.ps1" [-RepoRoot <repo>] [-SkillInstallRoot <dir>] [-AgentInstallRoot <dir>] [-Json]
```

```bash
bash skill-management/skill-version-check/scripts/compare-skill-versions.sh [--repo-root <repo>] [--skill-install-root <dir>] [--agent-install-root <dir>] [--json]
```

Default install roots: `$env:USERPROFILE\.claude\{skills,agents}` (PowerShell), `$HOME/.claude/{skills,agents}` (bash).

## script-version-check

The same model pointed at repos of standalone bash scripts (e.g. `jambolo/git-helpers`) installed to `~/bin`, instead of this repo. It is a sibling skill rather than a third kind because locating the repo, reading a version, and installing each work differently ([0009](adr/0009-script-repos-get-a-sibling-skill-not-a-third-kind.md)). The ADRs mostly describe `skill-version-check`; this section follows the skill's `SKILL.md`.

- **Target repo.** Whatever folder holds `manifest.json`, found by walking up from the cwd; if none is found, ask. There is no hardcoded upstream and no fallback path.
- **Refresh.** Pulls `--ff-only` from the repo's own `origin`, whatever it points to — no URL check, and it never adds or rewrites a remote. Unlike `skill-version-check`, a folder that is not a git repo or has no `origin` does not stop the operation: the pull is skipped, reported, and Check continues against the local files.
- **Kinds.** Every manifest entry has `"kind": "script"` — the only kind; anything else, in `entries` or `removed`, aborts.
- **Versions.** A script's version is the first `# version: x.y.z` comment within the first 15 lines (by convention directly under the shebang), since bash has no frontmatter. The repo copy and the installed copy are read the same way.
- **Manifest.** `manifestVersion` 1, `installRoot`, flat `entries` (`name` = filename; `path` relative to the repo root, usually just the filename but a subfolder is allowed — installation is always flat to `~/bin/<name>`), ordered by name, no `family`.
- **Check.** Same columns (`Kind` is always `script`), same statuses, same drift section and `Summary:` line. A **Removed leftovers** section lists each regular file at `~/bin/<name>` whose name is tombstoned and is not a live entry again.
- **Sync.** Copies single files repo → `~/bin/<name>` (`install -m 0755` on POSIX, `Copy-Item` on Windows). `~/bin` is not owned by the repo, so the skill never enumerates or mirrors it; unlisted files there are never reported. The only deletions are confirmed removals of exactly the tombstoned files reported. After Sync it notes if `~/bin` is not on `PATH`. Never copies `~/bin` → repo, and never touches anything under `~/.claude/`.
- **Bookkeeping.** Regenerates the manifest from the files with a bash shebang (`#!/usr/bin/env bash`, `#!/bin/bash`, `#!/bin/sh`) at the top level and in subfolders the existing manifest already points into, reading each header; non-script files are never entries, and adding a previously unmanaged script needs the user's confirmation. Also bumps a script's version and records removals as tombstones.

The comparison scripts run from the skill's install folder, not from the scripts repo:

```powershell
& "$env:USERPROFILE\.claude\skills\script-version-check\scripts\Compare-ScriptVersions.ps1" [-RepoRoot <repo>] [-InstallRoot <dir>] [-Json]
```

```bash
bash ~/.claude/skills/script-version-check/scripts/compare-script-versions.sh [--repo-root <repo>] [--install-root <dir>] [--json]
```

Default install root: `$env:USERPROFILE\bin` (PowerShell), `$HOME/bin` (bash).

## Two script ports per skill

The comparison is a bundled script rather than prose, because it is mechanical, exhaustive over the manifest, and feeds a destructive operation ([0005](adr/0005-comparison-ships-as-two-hand-synced-script-ports.md)). Each skill's logic exists twice: `scripts/Compare-SkillVersions.ps1` / `scripts/compare-skill-versions.sh`, and `scripts/Compare-ScriptVersions.ps1` / `scripts/compare-script-versions.sh`. Each pair are ports of each other, picked by shell: same six statuses, same `Name`/`Kind`/`Manifest`/`Repo`/`Local`/`Status` columns, same drift section, same leftovers section and markers (including `removed` array parsing), same `Summary:` line, and the same root discovery and flags. An edit to one is mirrored in the other in the same commit; shared behavior between the two skills is kept in step by convention, so a shared fix lands in all four scripts.

- **JSON mode.** `-Json` / `--json` replaces the tables with one object: `repoRoot`, the install root(s) (`skillInstallRoot` + `agentInstallRoot`, or `installRoot`), an `entries` array (`Name`, `Kind`, `Manifest`, `Repo`, `Local`, `Status`, `Drift` boolean, `RepoPath`, `LocalPath`), and an `orphans` array holding only leftovers (`Name`, `Kind` with its marker, `Local` or `null`, `Path`).
- **Bash portability.** The bash ports need only `bash` and standard POSIX tools (`awk`, `grep`, `sed`, plus `find` for the skill port). They use `jq` when it is on `PATH` and fall back to a built-in awk scanner of the flat manifest when it is not, and they avoid gawk-only features. They tolerate CRLF from tools they call — `\r` is stripped from Windows `jq.exe` output and from file lines.
- **Line endings.** `*.sh` files are pinned to LF via `.gitattributes` so a Windows checkout cannot ship CRLF into a shebang.
