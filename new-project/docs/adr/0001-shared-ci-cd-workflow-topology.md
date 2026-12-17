# 0001. Workflows are bundled templates with one shared job topology

**Status:** Accepted
**Date:** 2026-06-09 (revised 2026-12-17)
**Commits:** ed4d9ac, 646403b, e5badcf, ba697a6, 0707970, c5577ac

## Context

Every scaffold needs CI and releases. Written per language, the workflows would drift in job names, triggers, and gates.

## Decision

Each skill bundles `templates/ci.yml` and `templates/release.yml`, copied with token substitution and job removal only. All of them share job names, triggers, and gates:

- `ci.yml`: `build-and-test` on pushes to `master`, `develop`, and `release/**` and on every pull request; `lint-and-format` on pull requests only; `coverage` on `develop` only.
- `release.yml`, on every push to `master`: `build` gates everything; `release` tags the manifest version if it has no tag and merges `master` into `develop`; a Pages job publishes docs or the app.

The tag and the merge are pushed together with `git push --atomic`. The `release` step is the same text in every template, and the self-test checks that.

## Consequences

- Scaffolds assume git-flow branches and GitHub-hosted runners.
- All publishing is in one workflow. Pages updates on every push to `master`; tagging waits for a new version.
- A push to `master` builds twice, once per workflow.
- If the merge conflicts or `develop` is missing, nothing is pushed and the run can be repeated. Before 2026-12-17 the tag was pushed first, so a rerun saw the tag and never merged.
- The merge into `develop` is pushed with `GITHUB_TOKEN`, which doesn't start workflows. Coverage and CI on `develop` next run when someone pushes to it.
- A new language needs templates that fit this topology.

## Alternatives considered

- `docs` in `ci.yml` and tagging in `cd.yml` (until 2026-12-17): split publishing across two files.
- Running `release.yml` only when the manifest changes: docs would publish only on a version bump.
- A template per package manager or per kind: more files to keep current for the same result.
