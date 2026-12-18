---
name: new-generic-project
version: 1.1.0
description: Scaffold a new project in a language that has no dedicated new-<language>-project skill (e.g. Go, Python, Zig, Kotlin) — seeded git commits, a language-tuned .gitignore, MIT license, README, the language's native project manifest when it has a generator, and master/develop branches. No CI. Also finishes a partially set-up project, adding only what's missing. Use when the user asks to start/create/initialize/bootstrap a new project in a language not covered by new-cpp-project, new-haskell-project, new-julia-project, new-rust-project, new-typescript-project, or new-tauri-project; for those languages use that skill instead.
---

# New project (any other language)

## Inputs

- **project name** (required) — directory name, and the module or package name where the generator takes one.
- **language** (required).

There is no CI, so a **release** request has no effect.

## Rules

`$S` is the shared script. Set it in every shell call, for the shell you are in:

```bash
S="${CLAUDE_SKILL_DIR}/../new-project-tools/scripts/scaffold.sh"
```

```powershell
$S = "${CLAUDE_SKILL_DIR}/../new-project-tools/scripts/Scaffold.ps1"
```

If `$S` does not exist, stop and ask the user to install the `new-project-tools` skill.

- Each step gives its commands for bash and for PowerShell. Use the block for the shell you are in, and never start one shell from the other. Windows PowerShell 5.1 has no `&&`: there, run chained commands one at a time and stop at the first that fails.
- The script keeps every existing file and commits only what changed, so the same steps finish a partially set-up project.
- Make each commit with `$S commit`, exactly as shown. Add no `Co-Authored-By:` or other trailer, even if the session's commit guidance asks for one.
- If the script warns about files that were uncommitted before this run, leave the user's own work out of every commit.
- Act on every other `WARN` and `ERROR` line the script prints.

## Steps

Requires `git` (plus `curl` under bash) and the language's toolchain. Start in the directory that will hold the project folder.

1. Base files. `<Template>` is a name from [github/gitignore](https://github.com/github/gitignore), case-sensitive (`Go`, `Python`, `Zig`). If there is none, the script warns: write the language's build-output and cache rules by hand and commit them with `"Added .gitignore"`.

   ```bash
   bash "$S" base <name> --gitignore <Template> --no-ci
   cd <name>
   ```

   ```powershell
   & $S base <name> --gitignore <Template> --no-ci
   cd <name>
   ```

2. Manifest. Skip this if the project already has one.
   - Run the language's own generator in place, for example `go mod init <module path>`, `uv init --app --vcs none`, or `zig init`. Don't let it create a git repo or replace the README, license, or `.gitignore`; restore them if it does.
   - Keep any sample sources it writes. Set the initial version to `0.0.1` if the manifest has one.
   - If the language has no generator, write the minimal build file it needs, or skip this step.

   Commit exactly the files this step created:

   ```bash
   bash "$S" commit "Added default project manifest" <path>...
   ```

   ```powershell
   & $S commit "Added default project manifest" <path>...
   ```

3. Finish.

   ```bash
   bash "$S" finish
   ```

   ```powershell
   & $S finish
   ```

   `finish` creates `develop` from `master` and prints the facts to report.

Report the generator used, or that there was none, and everything `finish` printed, including each `TODO`.
