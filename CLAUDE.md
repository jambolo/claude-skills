# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

Authoring source for a collection of [Claude Code skills](https://docs.claude.com/en/docs/claude-code/skills). There is no application, build, or test runner — the deliverable is the skill content itself. A skill is "run" by installing it (copy its folder to `~/.claude/skills/<name>/`) or packaging it, then invoking it from a Claude session.

## Repository layout

Skills and agents are grouped by family into category folders at the repo root. Each category folder holds one or more **leaf folders**, each of which is either a **skill** (holds `SKILL.md`) or an **agent** (holds `AGENT.md` — a Claude Code subagent definition). A leaf never holds both.

The category folders are organizational only — the unit of installation and discovery is the **leaf folder**. A skill leaf is copied whole to `~/.claude/skills/<name>/`; an agent leaf's `AGENT.md` is copied to the single file `~/.claude/agents/<name>.md`.

## Skill and agent anatomy

The `description` frontmatter is the dispatch trigger — it is the only thing Claude sees when deciding whether to invoke the skill or delegate to the agent. It must enumerate concrete trigger phrases and cross-reference siblings to disambiguate where their scopes are adjacent. When editing either, treat `description` as load-bearing, not as a summary. An agent's description is also an **auto-delegation** trigger, so it must additionally say what the agent is *not* for — an over-broad agent description gets the agent spawned on unrelated prompts.

Leaf folder name must equal frontmatter `name` (kebab-case). Installation and discovery assume this — the enclosing category folder is not part of the name.

## Versioning

Every `SKILL.md` and `AGENT.md` carries a semver `version:` line directly under `name:`, and `manifest.json` at the repo root mirrors it for every entry (including `skill-version-check` itself); every entry carries `"kind"`, either `"skill"` or `"agent"` — there is no default kind, and the entries live in the manifest's `entries` array. **The two must always agree** — a mismatch is "manifest drift" and is treated as an error by the `skill-version-check` skill, which compares the manifest against the versions installed under `~/.claude/skills/` and `~/.claude/agents/`.

After changing a skill's or agent's content, bump its `version:` (patch = wording, minor = new capability or a changed agent `model`/`effort`/`tools`, major = changed operations/inputs/artifact formats or a change of kind) **and** update its manifest entry in the same commit.

## Removing a skill or agent

Do not just delete the leaf. In the same commit, drop its manifest entry and add a tombstone to the manifest's top-level `removed` array (`{ "name", "kind", "removed": "<YYYY-MM-DD>" }`) so `skill-version-check` can offer to delete the installed copy from `~/.claude/skills/` or `~/.claude/agents/`. Keep tombstones; never regenerate the manifest without carrying `removed` over.

## Skill families

Each category folder has its own `CLAUDE.md` with the family's editing rules; it loads when you work under that folder. Each family's design is in its `docs/design.md` (decisions in `docs/adr/`). The root `README.md` only summarizes the skills and agents and links to those design docs — put skill detail in the design doc, not the README.

## Validating a change

- End-to-end: copy the skill folder to `~/.claude/skills/<name>/` (or the agent's `AGENT.md` to `~/.claude/agents/<name>.md`, then start a new session), invoke it in an empty scratch directory, and inspect the resulting git log + tree.
- Version/manifest state: `pwsh skill-management/skill-version-check/scripts/Compare-SkillVersions.ps1 -RepoRoot .` (or `bash skill-management/skill-version-check/scripts/compare-skill-versions.sh --repo-root .`) — the "Manifest drift" section must be empty.
- `new-project` family only: `bash new-project/new-project-tools/scripts/selftest.sh` and `pwsh new-project/new-project-tools/scripts/Selftest.ps1` must each report 0 failed.
- Pipeline agents only: `bash project-management/scripts/check-shared-model.sh` must exit 0 (the duplicated "Shared model" sections are identical; worker and worker-lite bodies are identical), and `bash project-management/pipeline-tools/scripts/selftest.sh` must report 0 failed.
