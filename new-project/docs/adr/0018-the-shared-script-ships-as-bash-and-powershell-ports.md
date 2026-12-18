# 0018. The shared script ships as a bash port and a PowerShell port

**Status:** Accepted
**Date:** 2026-12-18

## Context

[0016](0016-shared-mechanics-are-one-script.md) moved the shared mechanics into `scaffold.sh`, so every scaffolder needed bash. On Windows, Claude Code runs commands through PowerShell, and a review on 2026-12-18 found that none of the scaffolders worked there:

- With the `PATH` a PowerShell session gets, `bash` is the WSL launcher, not Git Bash. `bash "$S" slug` exited 127 because WSL can't open a Windows path.
- `sed`, `awk`, `grep`, and `mktemp` are not on that `PATH`.
- The steps used bash syntax that PowerShell rejects or misreads: `S="..."`, a trailing `\`, `(cd dir && ...)`, `"${R%%/*}"`, and `\"` inside a `node -e` argument.

## Decision

- `Scaffold.ps1` is a port of `scaffold.sh` with the same commands, options, output lines, and exit status. It runs on Windows PowerShell 5.1 and PowerShell 7 and needs only `git`.
- Every step in a `SKILL.md` has a `bash` block and a `powershell` block. A run stays in the shell it started in; neither port starts the other shell.
- `Selftest.ps1` is the PowerShell port's self-test. It does not run the release step, which is bash for the GitHub runner; `selftest.sh` does.
- PowerShell blocks may use `&&`, which needs PowerShell 7. The Rules tell a 5.1 session to run chained commands one at a time.

## Consequences

- The scaffolders work from PowerShell on Windows without Git Bash or WSL.
- Two implementations must be kept the same by hand. The family `CLAUDE.md` says so, and each port has a self-test.
- On 2026-12-18 both ports scaffolded the same C++ library to the same committed tree with the same output lines.
- The PowerShell port keeps a template's line endings, where the bash port under Git Bash writes LF. With `core.autocrlf` the committed files are the same.
- The `SKILL.md` files are longer, because each step is written twice.
- The Haskell and Julia PowerShell steps were written without `cabal` or `julia` on the authoring machine and have not been run.

## Alternatives considered

- PowerShell only: one implementation, but Linux, macOS, and WSL would need `pwsh` installed.
- Bash steps with a note on how to translate them: shorter files, but the translation was what failed.
