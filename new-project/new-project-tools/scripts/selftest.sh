#!/usr/bin/env bash
# Offline self-test of scaffold.sh and the workflow templates.
set -uo pipefail

S="$(cd "$(dirname "$0")" && pwd)/scaffold.sh"
FAMILY="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
# Native Windows programs (curl, git) need a Windows path, not an MSYS one.
if command -v cygpath > /dev/null 2>&1; then TMP="$(cygpath -m "$TMP")"; fi
trap 'rm -rf "$TMP"' EXIT
passed=0; failed=0

check() { # <description> <command>...
  local what="$1"; shift
  if "$@" > /dev/null 2>&1; then passed=$((passed + 1)); else failed=$((failed + 1)); echo "FAIL $what"; fi
}
refute() { local what="$1"; shift; if "$@" > /dev/null 2>&1; then check "$what" false; else check "$what" true; fi; }
run() { bash "$S" "$@" > "$TMP/out" 2>&1; }
messages() { git log --reverse --format=%B | grep . | paste -sd'|' -; }

# Isolated git config, a local gitignore source, and a local "GitHub"
export HOME="$TMP/home" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$TMP/gitconfig"
mkdir -p "$HOME" "$TMP/ignore"
git config --global user.name 'A & B / C'
git config --global user.email test@example.com
git config --global github.user octo
git config --global init.defaultBranch main
export GH_CONFIG_DIR="$TMP/gh"; unset GH_TOKEN GITHUB_TOKEN
printf '# Built\ntarget\nCargo.lock\n' > "$TMP/ignore/Rust.gitignore"
export SCAFFOLD_GITIGNORE_URL="file://$TMP/ignore" SCAFFOLD_GITHUB_URL="$TMP/hub"
hub() { # <owner/repo> <tag>...
  local r="$TMP/hub/$1" t; shift
  git init -q "$r" && git -C "$r" commit -q --allow-empty -m x
  for t in "$@"; do git -C "$r" tag "$t"; done
}
hub actions/checkout v7 v7.0.1 v8 v8.0.0 v9.0.0-rc1
hub acme/exact v2.0.0 v3.1.0
hub google/googletest v1.17.0 v1.99.0

# base: fresh project
cd "$TMP"
run base demo --gitignore Rust --track Cargo.lock --ignore target/ --ignore extra/
cd demo
check "base makes one commit per step, messages only" [ "$(messages)" = "New repo|Added .gitignore|Added MIT License|Added default README.md" ]
check "base commits on master" [ "$(git symbolic-ref --short HEAD)" = master ]
check "--track removes a rule" [ "$(grep -c 'Cargo.lock' .gitignore)" = 0 ]
check "rules are not duplicated" [ "$(grep -c target .gitignore)" = 1 ]
check "extra rules are added" grep -qx 'extra/' .gitignore
check ".claude/ is ignored" grep -qx '.claude/' .gitignore
check "license holder is literal" grep -qx "Copyright (c) $(date +%Y) A & B / C" LICENSE
check "README badges use the owner" grep -q 'github.com/octo/demo/actions' README.md
check "README has the codecov badge" grep -q codecov README.md

# base: second run and partial setup
run base . --gitignore Rust --ignore extra/ --track Cargo.lock
check "base is idempotent" [ "$(git rev-list --count HEAD)" = 4 ]
echo edit >> README.md && run base . --gitignore Rust --track Cargo.lock
check "base warns about uncommitted work" grep -q 'WARN uncommitted before this run:  M README.md' "$TMP/out"
check "base leaves an edited file uncommitted" [ "$(git status --short)" = ' M README.md' ]
git checkout -q README.md
mkdir "$TMP/part" && cd "$TMP/part"
git init -q && echo mine > README.md && echo staged > other && git add other
printf 'target/' > .gitignore
run base . --gitignore Rust --no-coverage
check "an unborn branch becomes master" [ "$(git symbolic-ref --short HEAD)" = master ]
check "an existing README is kept" [ "$(cat README.md)" = mine ]
check "staged user files are not committed" [ -z "$(git ls-tree -r --name-only HEAD | grep other)" ]
check ".gitignore is merged" grep -qx 'Cargo.lock' .gitignore
check "an existing rule survives" grep -qx 'target/' .gitignore
cd "$TMP" && run base Pkg --gitignore Rust --repo Pkg.jl
check "--repo names the GitHub repository" grep -q 'github.com/octo/Pkg.jl/actions' Pkg/README.md
cd "$TMP" && run base offline --gitignore Nope --no-ci
check "a missing template warns" grep -q 'WARN .gitignore' "$TMP/out"
refute "--no-ci writes no badge" grep -q badge "$TMP/offline/README.md"

# slug
cd "$TMP/offline"
for url in git@github.com:o/r.git https://github.com/o/r ssh://git@github.com/o/r.git https://github.com/o/r.x.git; do
  git remote remove origin 2> /dev/null; git remote add origin "$url"
  run slug; check "slug of $url" grep -qxE 'o/r(\.x)?' "$TMP/out"
done

# render and commit
cd "$TMP/demo"
mkdir -p "$TMP/tpl/sub/@NAME@" "$TMP/tpl/.git"
echo 'n=@NAME@ k=@KEEP@' > "$TMP/tpl/sub/@NAME@/@NAME@.txt"
echo new > "$TMP/tpl/README.md"; : > "$TMP/tpl/empty"; echo x > "$TMP/tpl/.git/x"
run render --set 'NAME=a&b' "$TMP/tpl" .
check "render substitutes names and contents" grep -qx 'n=a&b k=@KEEP@' 'sub/a&b/a&b.txt'
refute "render keeps existing files" grep -qx new README.md
check "render copies empty files" [ -e empty ]
run commit "Added sub" sub missing target
check "commit reports a missing path" grep -q 'SKIPPED missing' "$TMP/out"
check "commit leaves other files alone" [ "$(git status --short)" = '?? empty' ]
run commit "Added sub" sub
check "commit skips an unchanged step" grep -q 'UNCHANGED' "$TMP/out"

# workflows and pins
mkdir "$TMP/wf"
cat > "$TMP/wf/ci.yml" << 'EOF'
jobs:
  build-and-test:
    steps:
      - uses: actions/checkout@v7
      - uses: acme/exact/sub@v2
      - uses: dtolnay/rust-toolchain@stable
      - uses: gone/away@v1

  coverage:
    steps:
      - run: echo @NAME@
EOF
printf 'jobs:\n  build:\n    x: 1\n\n  docs:\n    x: 2\n\n  deploy:\n    x: 3\n' > "$TMP/wf/release.yml"
run workflows "$TMP/wf" --drop docs
check "leftover tokens are an error" grep -q 'ERROR ci.yml has tokens left' "$TMP/out"
run workflows "$TMP/wf" --drop nope --set NAME=x
check "an unknown job is an error" grep -q 'no job named nope' "$TMP/out"
run workflows "$TMP/wf" --drop docs --set NAME=x
W=.github/workflows
check "actions move to the latest stable major" grep -q 'actions/checkout@v8$' $W/ci.yml
check "an action without a major ref gets the exact tag" grep -q 'acme/exact/sub@v3.1.0$' $W/ci.yml
check "channel pins stay" grep -q 'rust-toolchain@stable' $W/ci.yml
check "an unreachable action is kept" grep -q 'WARN gone/away' "$TMP/out"
check "--drop removes only that job" [ "$(grep -cE '^  (build|docs|deploy):' $W/release.yml)" = 2 ]
check "both workflows give the CI/CD message" [ "$(git log -1 --format=%B | head -1)" = "Added GitHub Actions CI/CD workflows" ]
cd "$TMP/offline" && run workflows "$TMP/wf" --no-release --set NAME=x
check "--no-release gives the CI message" [ "$(git log -1 --format=%s)" = "Added GitHub Actions CI workflow" ]
refute "--no-release ships no release.yml" [ -e $W/release.yml ]
printf 'cmake_minimum_required(VERSION 3.1...3.2)\n# GIT_REPOSITORY https://github.com/google/googletest.git\n# GIT_TAG        v1.17.0' > CMakeLists.txt
run pins CMakeLists.txt
check "GIT_TAG moves to the exact latest tag" grep -qx '# GIT_TAG        v1.99.0' CMakeLists.txt
if command -v cmake > /dev/null; then refute "the policy maximum is raised" grep -q '3\.1\.\.\.3\.2' CMakeLists.txt; fi
check "the policy minimum is kept" grep -q 'VERSION 3\.1\.\.\.' CMakeLists.txt

# finish
cd "$TMP/demo" && run finish
check "finish creates develop at master" [ "$(git rev-parse develop)" = "$(git rev-parse master)" ]
check "finish says to push both branches" grep -q 'TODO push develop' "$TMP/out"
check "finish lists uncommitted files" grep -q 'UNCOMMITTED ?? empty' "$TMP/out"
git branch -q -D develop && git branch -m master trunk && run finish
check "finish reports a missing master" grep -q 'TODO there is no master' "$TMP/out"

# The release step is the same in every template, and works end to end
step() { awk '/name: Tag and merge into develop/ { on = 1; next } on && /^  [a-z]/ { exit } on && NF' "$1" | sed '1d;s/^ \{10\}//'; }
first=""
for f in "$FAMILY"/new-*-project/templates/release.yml; do
  step "$f" > "$TMP/step"
  [ -n "$first" ] || { first="$TMP/first"; cp "$TMP/step" "$first"; }
  check "release step matches: $f" cmp "$TMP/step" "$first"
done
git init -q --bare "$TMP/up.git" && git clone -q "$TMP/up.git" "$TMP/rel" 2> /dev/null && cd "$TMP/rel"
git checkout -q -b master && git commit -q --allow-empty -m one && git branch develop
git commit -q --allow-empty -m two && git push -q origin master develop && git branch -q -D develop
export VERSION=1.2.3
check "release step runs" bash -e "$TMP/first"
check "release tags master" [ "$(git -C "$TMP/up.git" rev-parse v1.2.3)" = "$(git -C "$TMP/up.git" rev-parse master)" ]
check "release merges master into develop" git -C "$TMP/up.git" merge-base --is-ancestor master develop
git checkout -q master
check "release step is a no-op the second time" bash -e "$TMP/first"
VERSION="" refute "release step fails without a version" bash -e "$TMP/first"

echo "$passed passed, $failed failed"
[ "$failed" -eq 0 ]
