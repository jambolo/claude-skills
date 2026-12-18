# Shared mechanics of the new-*-project skills: the PowerShell port of scaffold.sh.
# Usage is in ../SKILL.md. Same commands, options, and output lines as scaffold.sh;
# an edit to one must be mirrored in the other.
# Runs on Windows PowerShell 5.1 and PowerShell 7. Needs only git.
# Exit status: 0 success, 1 failure, 2 usage.

$ErrorActionPreference = 'Stop'
$CmdArgs = @($args | ForEach-Object { [string]$_ })

$GitHubUrl = if ($env:SCAFFOLD_GITHUB_URL) { $env:SCAFFOLD_GITHUB_URL } else { 'https://github.com' }
$GitIgnoreUrl = if ($env:SCAFFOLD_GITIGNORE_URL) { $env:SCAFFOLD_GITIGNORE_URL } else { 'https://raw.githubusercontent.com/github/gitignore/main' }
$Here = $PSScriptRoot
$StopToken = 'scaffold-stop'
$script:Code = 0
$script:RepoName = ''
$script:Tokens = New-Object System.Collections.ArrayList
$script:Track = New-Object System.Collections.Generic.List[string]
$script:Ignore = New-Object System.Collections.Generic.List[string]
$script:Refs = @()
$script:GitCode = 0
$script:GitErr = ''
$script:GitExe = $null

# File contents are handled as Latin-1 strings, one character per byte, so every byte
# and line ending the script does not change survives. Text that comes from an argument
# or from git goes through Raw first.
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Latin1 = [System.Text.Encoding]::GetEncoding(28591)
function Raw([string]$Text) { $Latin1.GetString($Utf8.GetBytes($Text)) }
function Full([string]$Path) { [IO.Path]::GetFullPath([IO.Path]::Combine((Get-Location).ProviderPath, $Path)) }
function Exists([string]$Path) { Test-Path -LiteralPath (Full $Path) }
function ReadText([string]$Path) { $Latin1.GetString([IO.File]::ReadAllBytes((Full $Path))) }
function WriteText([string]$Path, [string]$Text) { [IO.File]::WriteAllBytes((Full $Path), $Latin1.GetBytes($Text)) }

function Die([string]$Message) { [Console]::Error.WriteLine("ERROR $Message"); $script:Code = 1; throw $StopToken }
function Usage([string]$Message) { [Console]::Error.WriteLine("USAGE $Message"); $script:Code = 2; throw $StopToken }
function InRoot { if (-not (Exists '.git')) { Die 'run this from the project root' } }

# Split text into lines; a carriage return stays on its line.
function Lines([string]$Text) {
    $list = New-Object System.Collections.Generic.List[string]
    if ($Text.Length -gt 0) {
        $parts = $Text.Split("`n")
        $n = $parts.Length
        if ($Text.EndsWith("`n")) { $n-- }
        for ($i = 0; $i -lt $n; $i++) { $list.Add($parts[$i]) }
    }
    return , $list
}
function Unlines($List) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($l in $List) { [void]$sb.Append($l).Append("`n") }
    return $sb.ToString()
}

# Run git; return stdout as lines and set $script:GitCode and $script:GitErr.
function Git([string[]]$A) {
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { $all = @(& $script:GitExe @A 2>&1) } finally { $ErrorActionPreference = $old }
    $script:GitCode = $LASTEXITCODE
    $out = New-Object System.Collections.Generic.List[string]
    $err = New-Object System.Collections.Generic.List[string]
    foreach ($x in $all) {
        if ($x -is [System.Management.Automation.ErrorRecord]) { $err.Add($x.ToString()) } else { $out.Add([string]$x) }
    }
    $script:GitErr = $err -join ' '
    return $out.ToArray()
}
function GitOrDie([string[]]$A) {
    $out = Git $A
    if ($script:GitCode -ne 0) { Die "git $($A[0]) failed: $($script:GitErr)" }
    return $out
}
function GitTest([string[]]$A) { [void](Git $A); return ($script:GitCode -eq 0) }

# Commit only the named paths, with exactly the given message.
function Commit-Paths([string]$Message, [string[]]$Paths) {
    $keep = New-Object System.Collections.Generic.List[string]
    foreach ($p in $Paths) {
        if (-not (Exists $p)) { "SKIPPED $p (missing)"; continue }
        if (GitTest 'check-ignore', '-q', '--', $p) { "SKIPPED $p (ignored)"; continue }
        [void](GitOrDie 'add', '--', $p)
        if (@(Git 'ls-files', '--', $p).Count -gt 0) { $keep.Add($p) }
    }
    if ($keep.Count -eq 0 -or (GitTest (@('diff', '--cached', '--quiet', '--') + $keep.ToArray()))) {
        "UNCHANGED $Message"
        return
    }
    $file = Join-Path $script:Work 'message'
    [IO.File]::WriteAllText($file, $Message, $Utf8)
    [void](GitOrDie (@('commit', '-q', '-F', $file, '--') + $keep.ToArray()))
    "COMMIT $Message"
}

# Commit a file only if git doesn't track it yet.
function Commit-New([string]$Message, [string]$Path) {
    if ((Exists $Path) -and @(Git 'ls-files', '--', $Path).Count -eq 0) { Commit-Paths $Message @($Path) }
}

# <owner>/<repo> from origin, else the signed-in GitHub user, else OWNER.
function Get-Slug {
    $url = @(Git 'remote', 'get-url', 'origin')
    if ($script:GitCode -eq 0 -and $url.Count -gt 0 -and $url[0] -cmatch '.*github\.com[^/]*[:/]([^/:]+)/([^/]+)/?$') {
        return ($Matches[1] + '/' + ($Matches[2] -replace '\.git$', ''))
    }
    $owner = ''
    if (Get-Command gh -CommandType Application -ErrorAction SilentlyContinue) {
        $old = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try { $login = @(& gh api user --jq .login 2>$null) } catch { $login = @() } finally { $ErrorActionPreference = $old }
        if ($LASTEXITCODE -eq 0 -and $login.Count -gt 0) { $owner = ([string]$login[0]).Trim() }
    }
    if (-not $owner) {
        $user = @(Git 'config', 'github.user')
        if ($script:GitCode -eq 0 -and $user.Count -gt 0) { $owner = $user[0].Trim() }
    }
    if (-not $owner) { $owner = 'OWNER' }
    $repo = if ($script:RepoName) { $script:RepoName } else { Split-Path -Leaf (Get-Location).ProviderPath }
    return "$owner/$repo"
}

function Norm([string]$Line) { ($Line -replace '[ \t\r]+$', '') -replace '/$', '' }

# The rules of $Add that $Have lacks; a trailing slash is not significant.
function Missing-Rules([string]$Have, [string]$Add) {
    $seen = New-Object System.Collections.Generic.HashSet[string]
    foreach ($l in (Lines $Have)) { [void]$seen.Add((Norm $l)) }
    $new = New-Object System.Collections.Generic.List[string]
    foreach ($l in (Lines $Add)) {
        if ($l -match '^[ \t\r]*(#|$)') { continue }
        if ($seen.Add((Norm $l))) { $new.Add(($l -replace '\r$', '')) }
    }
    return , $new
}

# Remove the --track rules from the text.
function Drop-Rules([string]$Text) {
    if ($script:Track.Count -eq 0) { return $Text }
    $drop = New-Object System.Collections.Generic.HashSet[string]
    foreach ($l in $script:Track) { [void]$drop.Add((Norm $l)) }
    $kept = New-Object System.Collections.Generic.List[string]
    foreach ($l in (Lines $Text)) { if (-not $drop.Contains((Norm $l))) { $kept.Add($l) } }
    return (Unlines $kept)
}

function Append-Rules([string]$Text, [string]$Title, $Rules) {
    if ($Rules.Count -eq 0) { return $Text }
    if ($Text.Length -gt 0) {
        if (-not $Text.EndsWith("`n")) { $Text += "`n" }
        $Text += "`n"
    }
    return $Text + "# $Title`n" + (Unlines $Rules)
}

# The github/gitignore template as text, or $null when it can't be read.
function Get-Upstream([string]$Template) {
    $url = "$GitIgnoreUrl/$Template.gitignore"
    try {
        if ($url -match '^file://') {
            $path = $url -replace '^file://', ''
            if ($path -match '^/[A-Za-z]:') { $path = $path.Substring(1) }
            return $Latin1.GetString([IO.File]::ReadAllBytes($path))
        }
        $file = Join-Path $script:Work 'upstream'
        $oldProgress = $ProgressPreference
        $ProgressPreference = 'SilentlyContinue'
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $url -OutFile $file -UseBasicParsing
        } finally { $ProgressPreference = $oldProgress }
        return $Latin1.GetString([IO.File]::ReadAllBytes($file))
    } catch {
        return $null
    }
}

function Write-Gitignore([string]$Template) {
    $upstream = Get-Upstream $Template
    if ($null -eq $upstream) {
        $upstream = ''
        "WARN .gitignore: no $Template rules from github/gitignore; add the build outputs by hand"
    }
    $upstream = Drop-Rules $upstream
    $before = $null
    if (Exists '.gitignore') {
        $before = ReadText '.gitignore'
        $text = Drop-Rules $before
        $text = Append-Rules $text "$Template (github/gitignore)" (Missing-Rules $text $upstream)
    } else {
        $text = $upstream
    }
    $additions = Unlines @($script:Ignore | ForEach-Object { Raw $_ })
    $text = Append-Rules $text 'Project additions' (Missing-Rules $text $additions)
    if ($text -cne $before) { WriteText '.gitignore' $text }
}

function Add-Token([string]$Pair) {
    $i = $Pair.IndexOf('=')
    if ($i -lt 0) { Usage "--set needs KEY=VALUE, got $Pair" }
    [void]$script:Tokens.Add(@($Pair.Substring(0, $i), $Pair.Substring($i + 1)))
}

# Replace every @KEY@. $AsBytes: the text is file content, so values go in as UTF-8.
function Expand-Tokens([string]$Text, [bool]$AsBytes) {
    foreach ($t in $script:Tokens) {
        $value = if ($AsBytes) { Raw $t[1] } else { $t[1] }
        $Text = $Text.Replace('@' + $t[0] + '@', $value)
    }
    return $Text
}

function Render-File([string]$Source, [string]$Destination) {
    $dst = Expand-Tokens ($Destination -replace '^\./', '') $false
    if (Exists $dst) { "KEPT $dst"; return }
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName((Full $dst)))
    Copy-Item -LiteralPath (Full $Source) -Destination (Full $dst)
    $bytes = [IO.File]::ReadAllBytes((Full $Source))
    if ([Array]::IndexOf($bytes, [byte]0) -lt 0 -and [Array]::IndexOf($bytes, [byte]64) -ge 0) {
        $text = $Latin1.GetString($bytes)
        $rendered = Expand-Tokens $text $true
        if ($rendered -cne $text) { WriteText $dst $rendered }
    }
    "CREATED $dst"
}

function Write-License {
    foreach ($pattern in 'LICENSE*', 'LICENCE*', 'COPYING*') {
        $found = @(Get-ChildItem -LiteralPath (Get-Location).ProviderPath -Force | Where-Object { $_.Name -like $pattern } | Sort-Object Name)
        if ($found.Count -gt 0) { "KEPT $($found[0].Name)"; return }
    }
    $script:Tokens.Clear()
    Add-Token "YEAR=$((Get-Date).Year)"
    Add-Token "HOLDER=$(@(Git 'config', 'user.name')[0])"
    Render-File (Join-Path $Here '../reference/mit-license.txt') 'LICENSE'
}

function Write-Readme([bool]$Coverage, [bool]$Ci) {
    $found = @(Get-ChildItem -LiteralPath (Get-Location).ProviderPath -Force | Where-Object { $_.Name -like 'README*' } | Sort-Object Name)
    if ($found.Count -gt 0) { "KEPT $($found[0].Name)"; return }
    $text = "# $(Split-Path -Leaf (Get-Location).ProviderPath)`n"
    if ($Ci) {
        $repo = Get-Slug
        $text += "`n[![CI](https://github.com/$repo/actions/workflows/ci.yml/badge.svg)](https://github.com/$repo/actions/workflows/ci.yml)`n"
        if ($Coverage) {
            $text += "[![codecov](https://codecov.io/gh/$repo/branch/develop/graph/badge.svg)](https://codecov.io/gh/$repo/tree/develop)`n"
        }
    }
    WriteText 'README.md' (Raw $text)
}

# The value of an option, or a usage error when it is the last argument.
function Need([string[]]$A, [int]$Index) {
    if ($Index + 1 -ge $A.Count) { Usage "$($A[$Index]) needs a value" }
    return $A[$Index + 1]
}

function Cmd-Base([string[]]$A) {
    $dir = ''; $template = ''; $coverage = $true; $ci = $true
    $script:Track.Clear()
    $script:Ignore.Clear()
    $script:Ignore.Add('.claude/'); $script:Ignore.Add('.vscode/')
    for ($i = 0; $i -lt $A.Count; $i++) {
        $arg = $A[$i]
        if ($arg -ceq '--gitignore') { $template = Need $A $i; $i++ }
        elseif ($arg -ceq '--ignore') { $script:Ignore.Add((Need $A $i)); $i++ }
        elseif ($arg -ceq '--track') { $script:Track.Add((Need $A $i)); $i++ }
        elseif ($arg -ceq '--repo') { $script:RepoName = Need $A $i; $i++ }
        elseif ($arg -ceq '--no-coverage') { $coverage = $false }
        elseif ($arg -ceq '--no-ci') { $ci = $false }
        elseif ($arg.StartsWith('-')) { Usage "base: unknown option $arg" }
        elseif ($dir) { Usage 'base takes one directory' }
        else { $dir = $arg }
    }
    if (-not $dir -or -not $template) { Usage 'base <dir> --gitignore <template>' }
    $name = @(Git 'config', 'user.name')
    if ($script:GitCode -ne 0 -or $name.Count -eq 0 -or -not $name[0]) { Die 'git config user.name is not set' }
    [void][IO.Directory]::CreateDirectory((Full $dir))
    Set-Location -LiteralPath (Full $dir)
    if (-not (Exists '.git')) { [void](GitOrDie 'init', '-q', '-b', 'master') }
    if (GitTest 'rev-parse', '-q', '--verify', 'HEAD') {
        'KEPT existing history'
        foreach ($l in (Git 'status', '--short')) { "WARN uncommitted before this run: $l" }
    } else {
        [void](GitOrDie 'symbolic-ref', 'HEAD', 'refs/heads/master')
        [void](GitOrDie 'commit', '-q', '--allow-empty', '--only', '-m', 'New repo')
        'COMMIT New repo'
    }
    Write-Gitignore $template
    Commit-Paths 'Added .gitignore' @('.gitignore')
    Write-License
    Commit-New 'Added MIT License' 'LICENSE'
    Write-Readme $coverage $ci
    Commit-New 'Added default README.md' 'README.md'
}

# Every file under a folder, as sorted paths relative to it; anything named .git is skipped.
function Get-Tree([string]$Root) {
    $files = New-Object System.Collections.Generic.List[string]
    $stack = New-Object System.Collections.Generic.Stack[string]
    $stack.Push($Root)
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        foreach ($entry in [IO.Directory]::GetFileSystemEntries($dir)) {
            if ([IO.Path]::GetFileName($entry) -ceq '.git') { continue }
            if ([IO.Directory]::Exists($entry)) { $stack.Push($entry) }
            else { $files.Add($entry.Substring($Root.Length).TrimStart('\', '/').Replace('\', '/')) }
        }
    }
    $sorted = $files.ToArray()
    [Array]::Sort($sorted, [StringComparer]::Ordinal)
    return , $sorted
}

function Cmd-Render([string[]]$A) {
    $script:Tokens.Clear()
    $i = 0
    while ($i -lt $A.Count) {
        if ($A[$i] -ceq '--set') { Add-Token (Need $A $i); $i += 2 }
        elseif ($A[$i].StartsWith('-')) { Usage "render: unknown option $($A[$i])" }
        else { break }
    }
    $rest = $A.Count - $i
    if ($rest -eq 0 -or $rest % 2 -ne 0) { Usage 'render [--set KEY=VALUE]... <src> <dst> [<src> <dst>]...' }
    for (; $i -lt $A.Count; $i += 2) {
        $src = $A[$i] -replace '[/\\]$', ''
        $dst = $A[$i + 1] -replace '[/\\]$', ''
        $full = Full $src
        if ([IO.Directory]::Exists($full)) {
            foreach ($f in (Get-Tree $full)) { Render-File (Join-Path $full $f) "$dst/$f" }
        } elseif ([IO.File]::Exists($full)) {
            Render-File $full $dst
        } else {
            Die "no such template: $src"
        }
    }
}

function Cmd-Commit([string[]]$A) {
    if ($A.Count -lt 2) { Usage 'commit <message> <path>...' }
    InRoot
    Commit-Paths $A[0] @($A[1..($A.Count - 1)])
}

# Order version strings the way `sort -V` does: numeric parts, then the shorter first.
function Compare-Version([string]$Left, [string]$Right) {
    $l = @(($Left -replace '^v', '').Split('.') | ForEach-Object { [long]$_ })
    $r = @(($Right -replace '^v', '').Split('.') | ForEach-Object { [long]$_ })
    for ($i = 0; $i -lt [Math]::Min($l.Count, $r.Count); $i++) {
        if ($l[$i] -ne $r[$i]) { return [Math]::Sign($l[$i] - $r[$i]) }
    }
    if ($l.Count -ne $r.Count) { return [Math]::Sign($l.Count - $r.Count) }
    return [string]::CompareOrdinal($Left, $Right)
}

# Cache a repo's tags and branches in $script:Refs; $false when it can't be read.
function Fetch-Refs([string]$Repo) {
    $script:Refs = @(Git 'ls-remote', '--tags', '--heads', '--refs', "$GitHubUrl/$Repo")
    return ($script:GitCode -eq 0)
}

function Latest-Tag {
    $best = ''
    foreach ($line in $script:Refs) {
        if ($line -cmatch 'refs/tags/(v?[0-9]+(\.[0-9]+)*)$') {
            $tag = $Matches[1]
            if (-not $best -or (Compare-Version $tag $best) -gt 0) { $best = $tag }
        }
    }
    return $best
}

function Pin-Actions([string]$File) {
    $name = Split-Path -Leaf $File
    $lines = Lines (ReadText $File)
    $uses = New-Object System.Collections.Generic.HashSet[string]
    foreach ($l in $lines) {
        if ($l -cmatch '.*uses: *([^@ ]+)@(v[0-9][0-9.]*)') {
            $part = $Matches[1].Split('/')
            $version = $Matches[2]
            if ($part.Count -ge 2) { [void]$uses.Add($part[0] + '/' + $part[1] + ' ' + $version) }
        }
    }
    $sorted = @($uses)
    [Array]::Sort($sorted, [StringComparer]::Ordinal)
    foreach ($use in $sorted) {
        $repo, $old = $use.Split(' ')
        if (-not (Fetch-Refs $repo)) { "WARN ${repo}: cannot list tags, kept $old"; continue }
        $latest = Latest-Tag
        if (-not $latest) { "WARN ${repo}: no release tags, kept $old"; continue }
        $new = $latest.Split('.')[0]
        # Some actions publish no moving major ref.
        $moving = [regex]('refs/(tags|heads)/' + [regex]::Escape($new) + '$')
        if (-not ($script:Refs | Where-Object { $moving.IsMatch($_) })) { $new = $latest }
        if ($new -ceq $old) { continue }
        $pin = [regex]('(uses: *' + [regex]::Escape($repo) + '(/[^@ ]*)?@)v[0-9][0-9.]*')
        for ($i = 0; $i -lt $lines.Count; $i++) { $lines[$i] = $pin.Replace($lines[$i], ('${1}' + $new), 1) }
        WriteText $File (Unlines $lines)
        "PIN $name $repo $old -> $new (check its release notes for breaking changes)"
    }
}

function Pin-CMake([string]$File) {
    $name = Split-Path -Leaf $File
    $lines = Lines (ReadText $File)
    $notes = New-Object System.Collections.Generic.List[string]
    $repo = ''
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        $bare = $line.TrimEnd("`r")
        if ($bare.Contains('GIT_REPOSITORY')) {
            $repo = if ($bare -cmatch '.*github\.com/([^/ ]+/[^/ ]+)$') { $Matches[1] -replace '\.git$', '' } else { '' }
        } elseif ($bare.Contains('GIT_TAG')) {
            $old = if ($bare -cmatch '.*GIT_TAG +([^ ]+).*') { $Matches[1] } else { '' }
            $latest = ''
            if ($repo -and (Fetch-Refs $repo)) { $latest = Latest-Tag }
            if (-not $latest) {
                $shown = if ($repo) { $repo } else { 'unknown repository' }
                $notes.Add("WARN ${shown}: cannot list tags, kept $old")
            } elseif ($old -and $latest -cne $old) {
                $at = $line.IndexOf($old, [StringComparison]::Ordinal)
                $lines[$i] = $line.Substring(0, $at) + $latest + $line.Substring($at + $old.Length)
                $notes.Add("PIN $name $repo $old -> $latest")
            }
            $repo = ''
        } elseif ($bare.StartsWith('cmake_minimum_required', [StringComparison]::Ordinal)) {
            $cmake = Get-Command cmake -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($cmake -and $bare -cmatch '.*VERSION ([0-9.]+).*') {
                $range = $Matches[1]
                $dots = $range.IndexOf('...')
                $floor = if ($dots -ge 0) { $range.Substring(0, $dots) } else { $range }
                $upper = if ($dots -ge 0) { $range.Substring($range.LastIndexOf('...') + 3) } else { $range }
                $have = ''
                $first = @(& $cmake.Source --version)[0]
                if ($first -cmatch '.* ([0-9]+\.[0-9]+).*') { $have = $Matches[1] }
                if ($have -and $upper -and $have -cne $upper -and (Compare-Version $have $upper) -gt 0) {
                    $at = $line.IndexOf($range, [StringComparison]::Ordinal)
                    $lines[$i] = $line.Substring(0, $at) + "$floor...$have" + $line.Substring($at + $range.Length)
                    $notes.Add("PIN $name cmake policy maximum $upper -> $have")
                }
            }
        }
    }
    WriteText $File (Unlines $lines)
    $notes
}

function Cmd-Pins([string[]]$A) {
    if ($A.Count -eq 0) { Usage 'pins <file>...' }
    foreach ($f in $A) {
        if (-not [IO.File]::Exists((Full $f))) { Die "no such file: $f" }
        if ($f -clike '*.yml' -or $f -clike '*.yaml') { Pin-Actions $f }
        elseif ($f -clike '*CMakeLists.txt') { Pin-CMake $f }
        else { Usage "pins handles workflows and CMakeLists.txt, not $f" }
    }
}

# Delete one job from a workflow, with the blank lines that followed it.
function Drop-Job([string]$Text, [string]$Job) {
    $out = New-Object System.Collections.Generic.List[string]
    $blank = New-Object System.Collections.Generic.List[string]
    $start = [regex]('^  ' + [regex]::Escape($Job) + ':')
    $inJobs = $false; $skip = $false
    foreach ($line in (Lines $Text)) {
        $bare = $line.TrimEnd("`r")
        if ($bare -cmatch '^[^ #]') { $inJobs = ($bare -cmatch '^jobs:'); $skip = $false }
        if ($inJobs -and $bare -cmatch '^  [A-Za-z0-9_-]+:') { $skip = $start.IsMatch($bare) }
        if ($skip) { continue }
        if ($bare -match '^[ \t]*$') { $blank.Add($line); continue }
        $out.AddRange($blank); $blank.Clear()
        $out.Add($line)
    }
    return (Unlines $out)
}

function Cmd-Workflows([string[]]$A) {
    $templates = ''; $release = $true; $message = 'Added GitHub Actions CI workflow'
    $drops = New-Object System.Collections.Generic.List[string]
    $copied = New-Object System.Collections.Generic.List[string]
    $script:Tokens.Clear()
    for ($i = 0; $i -lt $A.Count; $i++) {
        $arg = $A[$i]
        if ($arg -ceq '--no-release') { $release = $false }
        elseif ($arg -ceq '--drop') { $drops.Add((Need $A $i)); $i++ }
        elseif ($arg -ceq '--set') { Add-Token (Need $A $i); $i++ }
        elseif ($arg.StartsWith('-')) { Usage "workflows: unknown option $arg" }
        else { $templates = $arg -replace '[/\\]$', '' }
    }
    InRoot
    $usage = 'workflows <templates-dir> [--no-release] [--drop <job>]... [--set KEY=VALUE]...'
    if (-not $templates -or -not [IO.File]::Exists((Full "$templates/ci.yml"))) { Usage $usage }
    foreach ($job in $drops) {
        $start = [regex]('(?m)^  ' + [regex]::Escape($job) + ':')
        $known = $false
        foreach ($f in 'ci.yml', 'release.yml') {
            if ([IO.File]::Exists((Full "$templates/$f")) -and $start.IsMatch((ReadText "$templates/$f"))) { $known = $true }
        }
        if (-not $known) { Die "no job named $job in the templates" }
    }
    [void][IO.Directory]::CreateDirectory((Full '.github/workflows'))
    foreach ($f in 'ci.yml', 'release.yml') {
        $dst = ".github/workflows/$f"
        if ($f -eq 'release.yml') {
            if (-not $release) { continue }
            if (Exists '.github/workflows/cd.yml') { 'KEPT .github/workflows/cd.yml as the release workflow'; continue }
        }
        if (Exists $dst) { "KEPT $dst"; continue }
        if (-not [IO.File]::Exists((Full "$templates/$f"))) { Die "no such template: $templates/$f" }
        $text = ReadText "$templates/$f"
        foreach ($job in $drops) { $text = Drop-Job $text $job }
        $text = Expand-Tokens $text $true
        $left = @()
        $number = 0
        foreach ($l in (Lines $text)) {
            $number++
            if ($l -cmatch '@[A-Z_]+@') { $left += "${number}:$($l.TrimEnd("`r"))" }
        }
        if ($left.Count -gt 0) { $left; Die "$f has tokens left; pass them with --set" }
        WriteText $dst $text
        Pin-Actions $dst
        $copied.Add($dst)
        if ($f -ne 'ci.yml') { $message = 'Added GitHub Actions CI/CD workflows' }
    }
    if ($copied.Count -eq 0) { return }
    Commit-Paths $message $copied.ToArray()
}

# Optional local check of the two jobs that can run in a Linux container.
function Cmd-Act {
    InRoot
    if (-not (Get-Command act -CommandType Application -ErrorAction SilentlyContinue)) { 'ACT skipped: act is not installed'; return }
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $running = $false
        if (Get-Command docker -CommandType Application -ErrorAction SilentlyContinue) {
            try { [void]@(& docker info 2>&1); $running = ($LASTEXITCODE -eq 0) } catch { $running = $false }
        }
        if (-not $running) { 'ACT skipped: Docker is not running'; return }
        foreach ($run in 'push:build-and-test', 'pull_request:lint-and-format') {
            $on, $job = $run.Split(':')
            $log = @(& act $on -j $job -P ubuntu-latest=catthehacker/ubuntu:act-latest 2>&1 | ForEach-Object { "$_" })
            if ($LASTEXITCODE -eq 0) {
                "ACT pass $job"
            } else {
                "ACT fail $job"
                $log | Select-Object -Last 40
                $script:Code = 1
            }
        }
    } finally { $ErrorActionPreference = $old }
}

function Cmd-Finish {
    $w = '.github/workflows'
    InRoot
    if (GitTest 'rev-parse', '-q', '--verify', 'refs/heads/develop') {
        'KEPT develop'
    } elseif (GitTest 'rev-parse', '-q', '--verify', 'refs/heads/master') {
        [void](GitOrDie 'branch', 'develop', 'master')
        'BRANCH develop'
    } else {
        'TODO there is no master branch, so develop was not created; the workflows expect both'
    }
    "PATH $((Get-Location).ProviderPath)"
    Git 'log', '--reverse', '--format=LOG %s' | Select-Object -Last 15
    foreach ($l in (Git 'status', '--short')) { "UNCOMMITTED $l" }
    if ((Exists 'README.md') -and (ReadText 'README.md').Contains('github.com/OWNER/')) { 'TODO replace OWNER in the README.md badges' }
    if (Exists "$w/release.yml") { 'TODO push develop along with master: the first push to master tags the current version and merges into develop' }
    if ((Exists "$w/ci.yml") -and (ReadText "$w/ci.yml").Contains('CODECOV_TOKEN')) { 'TODO add the CODECOV_TOKEN repository secret (Settings > Secrets and variables > Actions)' }
    $pages = $false
    if ([IO.Directory]::Exists((Full $w))) {
        foreach ($f in [IO.Directory]::GetFiles((Full $w), '*.yml')) {
            if ($Latin1.GetString([IO.File]::ReadAllBytes($f)).Contains('actions/deploy-pages@')) { $pages = $true }
        }
    }
    if ($pages) { 'TODO enable GitHub Pages (Settings > Pages > Source: GitHub Actions) or delete the Pages job from release.yml' }
    if ((Exists '.gitmodules') -and [IO.Directory]::Exists((Full $w))) { "TODO set 'submodules: true' on the checkout steps that need submodules" }
}

function Main([string[]]$A) {
    $git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $git) { Die 'git is not installed or not on PATH' }
    $script:GitExe = $git.Source
    if ($A.Count -eq 0) { Usage 'Scaffold.ps1 base|render|commit|pins|workflows|act|slug|finish ...' }
    $rest = if ($A.Count -gt 1) { @($A[1..($A.Count - 1)]) } else { @() }
    switch -CaseSensitive ($A[0]) {
        'base' { Cmd-Base $rest }
        'render' { Cmd-Render $rest }
        'commit' { Cmd-Commit $rest }
        'pins' { Cmd-Pins $rest }
        'workflows' { Cmd-Workflows $rest }
        'act' { Cmd-Act }
        'finish' { Cmd-Finish }
        'slug' { Get-Slug }
        default { Usage "unknown command $($A[0])" }
    }
}

# The caller's location, environment, and console encoding are put back on the way out.
$savedLocation = (Get-Location).ProviderPath
$savedPrompt = $env:GIT_TERMINAL_PROMPT
$savedEncoding = [Console]::OutputEncoding
$script:Work = Join-Path ([IO.Path]::GetTempPath()) ('scaffold-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($script:Work)
try {
    $env:GIT_TERMINAL_PROMPT = '0'
    try { [Console]::OutputEncoding = $Utf8 } catch { }
    Main $CmdArgs
} catch {
    if ("$_" -ne $StopToken) {
        [Console]::Error.WriteLine("ERROR $_")
        $script:Code = 1
    }
} finally {
    Set-Location -LiteralPath $savedLocation
    $env:GIT_TERMINAL_PROMPT = $savedPrompt
    try { [Console]::OutputEncoding = $savedEncoding } catch { }
    Remove-Item -LiteralPath $script:Work -Recurse -Force -ErrorAction SilentlyContinue
}
exit $script:Code
