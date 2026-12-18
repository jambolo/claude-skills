# Offline self-test of Scaffold.ps1 and the workflow templates: the PowerShell port of
# selftest.sh. It does not run the release step, which is bash for the GitHub runner;
# selftest.sh does.

$ErrorActionPreference = 'Continue'
$S = Join-Path $PSScriptRoot 'Scaffold.ps1'
$Family = (Resolve-Path (Join-Path $PSScriptRoot '../..')).ProviderPath
$Shell = (Get-Process -Id $PID).Path
$Tmp = Join-Path ([IO.Path]::GetTempPath()) ('scaffold-test-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $Tmp)
$Tmp = (Resolve-Path -LiteralPath $Tmp).ProviderPath
$script:Passed = 0; $script:Failed = 0; $script:Out = @()
$start = (Get-Location).ProviderPath
$saved = @{}
foreach ($n in 'HOME', 'GIT_CONFIG_NOSYSTEM', 'GIT_CONFIG_GLOBAL', 'GH_CONFIG_DIR', 'GH_TOKEN', 'GITHUB_TOKEN', 'SCAFFOLD_GITIGNORE_URL', 'SCAFFOLD_GITHUB_URL') {
    $saved[$n] = [Environment]::GetEnvironmentVariable($n)
}

function Check([string]$What, [scriptblock]$Test) {
    $ok = $false
    try { $ok = [bool](& $Test) } catch { $ok = $false }
    if ($ok) { $script:Passed++ } else { $script:Failed++; "FAIL $What" }
}
function Refute([string]$What, [scriptblock]$Test) {
    $ok = $true
    try { $ok = [bool](& $Test) } catch { $ok = $false }
    Check $What ([scriptblock]::Create($(if ($ok) { '$false' } else { '$true' })))
}
function Run { $script:Out = @(& $Shell -NoProfile -ExecutionPolicy Bypass -File $S @args 2>&1 | ForEach-Object { "$_" }) }
function Said([string]$Pattern) { [bool]($script:Out | Where-Object { $_ -cmatch $Pattern }) }
function FileLines([string]$Path) { @([IO.File]::ReadAllText((Join-Path (Get-Location).ProviderPath $Path)) -split "`r?`n") }
function Has([string]$Path, [string]$Pattern) { [bool](FileLines $Path | Where-Object { $_ -cmatch $Pattern }) }
function HasLine([string]$Path, [string]$Line) { [bool](FileLines $Path | Where-Object { $_ -ceq $Line }) }
function Count([string]$Path, [string]$Pattern) { @(FileLines $Path | Where-Object { $_ -cmatch $Pattern }).Count }
function Messages { @(git log --reverse --format=%B | Where-Object { $_ }) -join '|' }
function Status { @(git status --short) -join "`n" }
function Hub([string]$Repo) {
    $r = Join-Path $Tmp "hub/$Repo"
    git init -q $r
    git -C $r commit -q --allow-empty -m x
    foreach ($t in $args) { git -C $r tag $t }
}

try {
    # Isolated git config, a local gitignore source, and a local "GitHub"
    $env:HOME = Join-Path $Tmp 'home'
    $env:GIT_CONFIG_NOSYSTEM = '1'
    $env:GIT_CONFIG_GLOBAL = Join-Path $Tmp 'gitconfig'
    $env:GH_CONFIG_DIR = Join-Path $Tmp 'gh'
    $env:GH_TOKEN = $null; $env:GITHUB_TOKEN = $null
    [void](New-Item -ItemType Directory -Path $env:HOME, (Join-Path $Tmp 'ignore'))
    git config --global user.name 'A & B / C'
    git config --global user.email test@example.com
    git config --global github.user octo
    git config --global init.defaultBranch main
    [IO.File]::WriteAllText((Join-Path $Tmp 'ignore/Rust.gitignore'), "# Built`ntarget`nCargo.lock`n")
    $env:SCAFFOLD_GITIGNORE_URL = 'file://' + (Join-Path $Tmp 'ignore')
    $env:SCAFFOLD_GITHUB_URL = Join-Path $Tmp 'hub'
    Hub actions/checkout v7 v7.0.1 v8 v8.0.0 v9.0.0-rc1
    Hub acme/exact v2.0.0 v3.1.0
    Hub google/googletest v1.17.0 v1.99.0

    # base: fresh project
    Set-Location -LiteralPath $Tmp
    Run base demo --gitignore Rust --track Cargo.lock --ignore target/ --ignore extra/
    Check 'base leaves the caller where it was' { (Get-Location).ProviderPath -eq $Tmp }
    Set-Location demo
    Check 'base makes one commit per step, messages only' { (Messages) -ceq 'New repo|Added .gitignore|Added MIT License|Added default README.md' }
    Check 'base commits on master' { (git symbolic-ref --short HEAD) -ceq 'master' }
    Check '--track removes a rule' { (Count .gitignore 'Cargo.lock') -eq 0 }
    Check 'rules are not duplicated' { (Count .gitignore 'target') -eq 1 }
    Check 'extra rules are added' { HasLine .gitignore 'extra/' }
    Check '.claude/ is ignored' { HasLine .gitignore '.claude/' }
    Check 'license holder is literal' { HasLine LICENSE "Copyright (c) $((Get-Date).Year) A & B / C" }
    Check 'README badges use the owner' { Has README.md 'github\.com/octo/demo/actions' }
    Check 'README has the codecov badge' { Has README.md 'codecov' }

    # base: second run and partial setup
    Run base . --gitignore Rust --ignore extra/ --track Cargo.lock
    Check 'base is idempotent' { (git rev-list --count HEAD) -eq '4' }
    Add-Content -LiteralPath README.md -Value 'edit'
    Run base . --gitignore Rust --track Cargo.lock
    Check 'base warns about uncommitted work' { Said 'WARN uncommitted before this run:  M README\.md' }
    Check 'base leaves an edited file uncommitted' { (Status) -ceq ' M README.md' }
    git checkout -q README.md
    $part = Join-Path $Tmp 'part'
    [void](New-Item -ItemType Directory -Path $part)
    Set-Location -LiteralPath $part
    git init -q
    [IO.File]::WriteAllText((Join-Path $part 'README.md'), "mine`n")
    [IO.File]::WriteAllText((Join-Path $part 'other'), "staged`n")
    git add other
    [IO.File]::WriteAllText((Join-Path $part '.gitignore'), 'target/')
    Run base . --gitignore Rust --no-coverage
    Check 'an unborn branch becomes master' { (git symbolic-ref --short HEAD) -ceq 'master' }
    Check 'an existing README is kept' { [IO.File]::ReadAllText((Join-Path $part 'README.md')) -ceq "mine`n" }
    Check 'staged user files are not committed' { -not (git ls-tree -r --name-only HEAD | Where-Object { $_ -cmatch 'other' }) }
    Check '.gitignore is merged' { HasLine .gitignore 'Cargo.lock' }
    Check 'an existing rule survives' { HasLine .gitignore 'target/' }
    Set-Location -LiteralPath $Tmp
    Run base Pkg --gitignore Rust --repo Pkg.jl
    Check '--repo names the GitHub repository' { Has Pkg/README.md 'github\.com/octo/Pkg\.jl/actions' }
    Run base offline --gitignore Nope --no-ci
    Check 'a missing template warns' { Said 'WARN \.gitignore' }
    Refute '--no-ci writes no badge' { Has offline/README.md 'badge' }

    # slug
    Set-Location -LiteralPath (Join-Path $Tmp 'offline')
    foreach ($url in 'git@github.com:o/r.git', 'https://github.com/o/r', 'ssh://git@github.com/o/r.git', 'https://github.com/o/r.x.git') {
        git remote remove origin 2>$null
        git remote add origin $url
        Run slug
        Check "slug of $url" { Said '^o/r(\.x)?$' }
    }
    Check 'slug can be captured in a variable' { (& $S slug) -cmatch '^o/r(\.x)?$' }

    # render and commit
    Set-Location -LiteralPath (Join-Path $Tmp 'demo')
    $tpl = Join-Path $Tmp 'tpl'
    [void](New-Item -ItemType Directory -Path (Join-Path $tpl 'sub/@NAME@'), (Join-Path $tpl '.git'))
    [IO.File]::WriteAllText((Join-Path $tpl 'sub/@NAME@/@NAME@.txt'), "n=@NAME@ k=@KEEP@`r`n")
    [IO.File]::WriteAllText((Join-Path $tpl 'README.md'), "new`n")
    [IO.File]::WriteAllBytes((Join-Path $tpl 'empty'), [byte[]]@())
    [IO.File]::WriteAllBytes((Join-Path $tpl 'binary'), [byte[]](64, 78, 65, 77, 69, 64, 0, 255))
    [IO.File]::WriteAllText((Join-Path $tpl '.git/x'), "x`n")
    Run render --set 'NAME=a&b' $tpl .
    Check 'render substitutes names and contents' { HasLine 'sub/a&b/a&b.txt' 'n=a&b k=@KEEP@' }
    Check 'render keeps line endings' { [IO.File]::ReadAllText((Join-Path $Tmp 'demo/sub/a&b/a&b.txt')).EndsWith("`r`n") }
    Check 'render copies binary files unchanged' { [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $Tmp 'demo/binary'))) -ceq 'QE5BTUVAAP8=' }
    Refute 'render keeps existing files' { HasLine README.md 'new' }
    Check 'render copies empty files' { Test-Path -LiteralPath empty }
    Refute 'render skips .git' { Test-Path -LiteralPath x }
    Remove-Item -LiteralPath binary
    Run commit 'Added sub' sub missing target
    Check 'commit reports a missing path' { Said 'SKIPPED missing' }
    Check 'commit leaves other files alone' { (Status) -ceq '?? empty' }
    Run commit 'Added sub' sub
    Check 'commit skips an unchanged step' { Said 'UNCHANGED' }
    Run commit
    Check 'wrong usage exits 2' { $LASTEXITCODE -eq 2 -and (Said '^USAGE ') }

    # workflows and pins
    $wf = Join-Path $Tmp 'wf'
    [void](New-Item -ItemType Directory -Path $wf)
    [IO.File]::WriteAllText((Join-Path $wf 'ci.yml'), (@(
                'jobs:'
                '  build-and-test:'
                '    steps:'
                '      - uses: actions/checkout@v7'
                '      - uses: acme/exact/sub@v2'
                '      - uses: dtolnay/rust-toolchain@stable'
                '      - uses: gone/away@v1'
                ''
                '  coverage:'
                '    steps:'
                '      - run: echo @NAME@'
            ) -join "`n") + "`n")
    [IO.File]::WriteAllText((Join-Path $wf 'release.yml'), "jobs:`n  build:`n    x: 1`n`n  docs:`n    x: 2`n`n  deploy:`n    x: 3`n")
    Run workflows $wf --drop docs
    Check 'leftover tokens are an error' { $LASTEXITCODE -eq 1 -and (Said 'ERROR ci\.yml has tokens left') }
    Run workflows $wf --drop nope --set NAME=x
    Check 'an unknown job is an error' { Said 'no job named nope' }
    Run workflows $wf --drop docs --set NAME=x
    $w = '.github/workflows'
    Check 'actions move to the latest stable major' { Has "$w/ci.yml" 'actions/checkout@v8$' }
    Check 'an action without a major ref gets the exact tag' { Has "$w/ci.yml" 'acme/exact/sub@v3\.1\.0$' }
    Check 'channel pins stay' { Has "$w/ci.yml" 'rust-toolchain@stable' }
    Check 'an unreachable action is kept' { Said 'WARN gone/away' }
    Check '--drop removes only that job' { (Count "$w/release.yml" '^  (build|docs|deploy):') -eq 2 }
    Check '--drop leaves one blank line between jobs' { [IO.File]::ReadAllText((Join-Path $Tmp "demo/$w/release.yml")) -ceq "jobs:`n  build:`n    x: 1`n`n  deploy:`n    x: 3`n" }
    Check 'both workflows give the CI/CD message' { @(git log -1 --format=%B)[0] -ceq 'Added GitHub Actions CI/CD workflows' }
    Set-Location -LiteralPath (Join-Path $Tmp 'offline')
    Run workflows $wf --no-release --set NAME=x
    Check '--no-release gives the CI message' { (git log -1 --format=%s) -ceq 'Added GitHub Actions CI workflow' }
    Refute '--no-release ships no release.yml' { Test-Path -LiteralPath "$w/release.yml" }
    [IO.File]::WriteAllText((Join-Path $Tmp 'offline/CMakeLists.txt'), "cmake_minimum_required(VERSION 3.1...3.2)`n# GIT_REPOSITORY https://github.com/google/googletest.git`n# GIT_TAG        v1.17.0")
    Run pins CMakeLists.txt
    Check 'GIT_TAG moves to the exact latest tag' { HasLine CMakeLists.txt '# GIT_TAG        v1.99.0' }
    if (Get-Command cmake -CommandType Application -ErrorAction SilentlyContinue) {
        Refute 'the policy maximum is raised' { Has CMakeLists.txt '3\.1\.\.\.3\.2' }
    }
    Check 'the policy minimum is kept' { Has CMakeLists.txt 'VERSION 3\.1\.\.\.' }

    # finish
    Set-Location -LiteralPath (Join-Path $Tmp 'demo')
    Run finish
    Check 'finish creates develop at master' { (git rev-parse develop) -ceq (git rev-parse master) }
    Check 'finish says to push both branches' { Said 'TODO push develop' }
    Check 'finish lists uncommitted files' { Said 'UNCOMMITTED \?\? empty' }
    git branch -q -D develop
    git branch -m master trunk
    Run finish
    Check 'finish reports a missing master' { Said 'TODO there is no master' }

    # The release step is the same in every template
    $first = $null
    foreach ($f in (Get-ChildItem -Path (Join-Path $Family 'new-*-project/templates/release.yml'))) {
        $step = New-Object System.Collections.Generic.List[string]
        $on = $false
        foreach ($l in ([IO.File]::ReadAllText($f.FullName) -split "`r?`n")) {
            if ($l -cmatch 'name: Tag and merge into develop') { $on = $true; continue }
            if ($on -and $l -cmatch '^  [a-z]') { break }
            if ($on -and $l.Trim()) { $step.Add($l) }
        }
        $text = $step -join "`n"
        if ($null -eq $first) { $first = $text }
        Check "release step matches: $($f.FullName)" { $text.Length -gt 0 -and $text -ceq $first }
    }
} finally {
    Set-Location -LiteralPath $start
    foreach ($n in $saved.Keys) { [Environment]::SetEnvironmentVariable($n, $saved[$n]) }
    Remove-Item -LiteralPath $Tmp -Recurse -Force -ErrorAction SilentlyContinue
}

"$script:Passed passed, $script:Failed failed"
if ($script:Failed -ne 0) { exit 1 }
exit 0
