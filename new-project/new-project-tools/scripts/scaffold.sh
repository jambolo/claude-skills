#!/usr/bin/env bash
# Shared mechanics of the new-*-project skills. Usage is in ../SKILL.md.
# Exit status: 0 success, 1 failure, 2 usage.
set -euo pipefail

GITHUB="${SCAFFOLD_GITHUB_URL:-https://github.com}"
GITIGNORE="${SCAFFOLD_GITIGNORE_URL:-https://raw.githubusercontent.com/github/gitignore/main}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_NAME=""
export GIT_TERMINAL_PROMPT=0

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

die() { echo "ERROR $*" >&2; exit 1; }
usage() { echo "USAGE $*" >&2; exit 2; }
need() { [ "$1" -ge 2 ] || usage "$2 needs a value"; }
in_root() { [ -e .git ] || die "run this from the project root"; }

# Replace a file's contents in place, keeping its mode.
replace() { cat "$2" > "$1"; }

# Commit only the named paths, with exactly the given message.
commit_paths() {
  local msg="$1" p
  local paths=()
  shift
  for p in "$@"; do
    if [ ! -e "$p" ]; then echo "SKIPPED $p (missing)"; continue; fi
    if git check-ignore -q -- "$p"; then echo "SKIPPED $p (ignored)"; continue; fi
    git add -- "$p"
    if [ -n "$(git ls-files -- "$p")" ]; then paths+=("$p"); fi
  done
  if [ ${#paths[@]} -eq 0 ] || git diff --cached --quiet -- "${paths[@]}"; then
    echo "UNCHANGED $msg"
    return 0
  fi
  git commit -q -m "$msg" -- "${paths[@]}"
  echo "COMMIT $msg"
}

# Commit a file only if git doesn't track it yet.
commit_new() {
  if [ -e "$2" ] && [ -z "$(git ls-files -- "$2")" ]; then commit_paths "$1" "$2"; fi
}

# Print <owner>/<repo> from origin, else the signed-in GitHub user, else OWNER.
slug() {
  local s owner=""
  s="$(git remote get-url origin 2>/dev/null | sed -nE 's#.*github\.com[^/]*[:/]([^/:]+)/([^/]+)/?$#\1/\2#p' | sed 's/\.git$//')" || true
  if [ -n "$s" ]; then echo "$s"; return; fi
  if command -v gh >/dev/null 2>&1; then owner="$(gh api user --jq .login 2>/dev/null)" || owner=""; fi
  if [ -z "$owner" ]; then owner="$(git config github.user)" || owner=""; fi
  echo "${owner:-OWNER}/${REPO_NAME:-$(basename "$PWD")}"
}

# Print the rules of file $2 that file $1 lacks; a trailing slash is not significant.
missing_rules() {
  awk 'function norm(s) { sub(/[ \t\r]+$/, "", s); sub(/\/$/, "", s); return s }
       pass == 1 { have[norm($0)] = 1; next }
       /^[ \t\r]*(#|$)/ { next }
       !(norm($0) in have) { have[norm($0)] = 1; sub(/\r$/, ""); print }' pass=1 "$1" pass=2 "$2"
}

# Remove the --track rules from file $1.
drop_rules() {
  [ -s "$WORK/track" ] || return 0
  awk 'function norm(s) { sub(/[ \t\r]+$/, "", s); sub(/\/$/, "", s); return s }
       pass == 1 { drop[norm($0)] = 1; next }
       !(norm($0) in drop)' pass=1 "$WORK/track" pass=2 "$1" > "$WORK/kept"
  replace "$1" "$WORK/kept"
}

append_rules() {
  [ -s "$2" ] || return 0
  if [ -s .gitignore ]; then
    [ -z "$(tail -c 1 .gitignore)" ] || echo >> .gitignore
    echo >> .gitignore
  fi
  { echo "# $1"; cat "$2"; } >> .gitignore
}

write_gitignore() {
  local template="$1" rule
  : > "$WORK/upstream"
  if ! curl -fsSL "$GITIGNORE/$template.gitignore" -o "$WORK/upstream" 2>/dev/null; then
    : > "$WORK/upstream"
    echo "WARN .gitignore: no $template rules from github/gitignore; add the build outputs by hand"
  fi
  drop_rules "$WORK/upstream"
  if [ -e .gitignore ]; then
    drop_rules .gitignore
    missing_rules .gitignore "$WORK/upstream" > "$WORK/add"
    append_rules "$template (github/gitignore)" "$WORK/add"
  else
    cp "$WORK/upstream" .gitignore
  fi
  missing_rules .gitignore "$WORK/ignore" > "$WORK/add"
  append_rules "Project additions" "$WORK/add"
}

write_license() {
  local f
  for f in LICENSE* LICENCE* COPYING*; do
    if [ -e "$f" ]; then echo "KEPT $f"; return; fi
  done
  : > "$WORK/tokens"
  add_token "YEAR=$(date +%Y)"
  add_token "HOLDER=$(git config user.name)"
  render_file "$HERE/../reference/mit-license.txt" LICENSE
}

write_readme() {
  local coverage="$1" ci="$2" f repo
  for f in README*; do
    if [ -e "$f" ]; then echo "KEPT $f"; return; fi
  done
  echo "# $(basename "$PWD")" > README.md
  [ "$ci" = 1 ] || return 0
  repo="$(slug)"
  {
    echo
    echo "[![CI](https://github.com/$repo/actions/workflows/ci.yml/badge.svg)](https://github.com/$repo/actions/workflows/ci.yml)"
    if [ "$coverage" = 1 ]; then
      echo "[![codecov](https://codecov.io/gh/$repo/branch/develop/graph/badge.svg)](https://codecov.io/gh/$repo/tree/develop)"
    fi
  } >> README.md
}

cmd_base() {
  local dir="" template="" coverage=1 ci=1
  : > "$WORK/track"
  printf '%s\n' .claude/ .vscode/ > "$WORK/ignore"
  while [ $# -gt 0 ]; do
    case "$1" in
      --gitignore) need $# "$1"; template="$2"; shift 2 ;;
      --ignore) need $# "$1"; printf '%s\n' "$2" >> "$WORK/ignore"; shift 2 ;;
      --track) need $# "$1"; printf '%s\n' "$2" >> "$WORK/track"; shift 2 ;;
      --repo) need $# "$1"; REPO_NAME="$2"; shift 2 ;;
      --no-coverage) coverage=0; shift ;;
      --no-ci) ci=0; shift ;;
      -*) usage "base: unknown option $1" ;;
      *) [ -z "$dir" ] || usage "base takes one directory"; dir="$1"; shift ;;
    esac
  done
  if [ -z "$dir" ] || [ -z "$template" ]; then usage "base <dir> --gitignore <template>"; fi
  [ -n "$(git config user.name)" ] || die "git config user.name is not set"
  mkdir -p "$dir"
  cd "$dir"
  [ -e .git ] || git init -q -b master
  if git rev-parse -q --verify HEAD >/dev/null; then
    echo "KEPT existing history"
    git status --short | sed 's/^/WARN uncommitted before this run: /'
  else
    git symbolic-ref HEAD refs/heads/master
    git commit -q --allow-empty --only -m "New repo"
    echo "COMMIT New repo"
  fi
  write_gitignore "$template"
  commit_paths "Added .gitignore" .gitignore
  write_license
  commit_new "Added MIT License" LICENSE
  write_readme "$coverage" "$ci"
  commit_new "Added default README.md" README.md
}

# Add one --set KEY=VALUE to the sed script that substitutes @KEY@.
add_token() {
  case "$1" in *=*) ;; *) usage "--set needs KEY=VALUE, got $1" ;; esac
  printf 's/@%s@/%s/g\n' "${1%%=*}" "$(printf '%s' "${1#*=}" | sed 's/[&/\]/\\&/g')" >> "$WORK/tokens"
}

render_file() {
  local src="$1" dst
  dst="$(printf '%s\n' "${2#./}" | sed -f "$WORK/tokens")"
  if [ -e "$dst" ]; then echo "KEPT $dst"; return; fi
  mkdir -p "$(dirname "$dst")"
  cp "$src" "$dst"
  if grep -Iq '@' "$src"; then
    sed -f "$WORK/tokens" "$src" > "$WORK/rendered"
    replace "$dst" "$WORK/rendered"
  fi
  echo "CREATED $dst"
}

cmd_render() {
  local src dst f
  : > "$WORK/tokens"
  while [ $# -gt 0 ]; do
    case "$1" in
      --set) need $# "$1"; add_token "$2"; shift 2 ;;
      -*) usage "render: unknown option $1" ;;
      *) break ;;
    esac
  done
  if [ $# -eq 0 ] || [ $(($# % 2)) -ne 0 ]; then usage "render [--set KEY=VALUE]... <src> <dst> [<src> <dst>]..."; fi
  while [ $# -gt 0 ]; do
    src="${1%/}"; dst="${2%/}"; shift 2
    if [ -d "$src" ]; then
      find "$src" -name .git -prune -o -type f -print | LC_ALL=C sort > "$WORK/files"
      while IFS= read -r f; do render_file "$f" "$dst/${f#"$src"/}"; done < "$WORK/files"
    elif [ -f "$src" ]; then
      render_file "$src" "$dst"
    else
      die "no such template: $src"
    fi
  done
}

cmd_commit() {
  [ $# -ge 2 ] || usage "commit <message> <path>..."
  in_root
  commit_paths "$@"
}

# Cache a repo's tags and branches in $WORK/refs; fail when it can't be read.
fetch_refs() { git ls-remote --tags --heads --refs "$GITHUB/$1" > "$WORK/refs" 2>/dev/null; }
latest_tag() { sed -nE 's#.*refs/tags/(v?[0-9]+(\.[0-9]+)*)$#\1#p' "$WORK/refs" | sort -V | tail -1; }

pin_actions() {
  local file="$1" action old repo latest new
  sed -nE 's/.*uses: *([^@ ]+)@(v[0-9][0-9.]*).*/\1 \2/p' "$file" | awk '{ split($1, p, "/"); print p[1] "/" p[2], $2 }' | sort -u > "$WORK/uses"
  while read -r repo old; do
    if ! fetch_refs "$repo"; then echo "WARN $repo: cannot list tags, kept $old"; continue; fi
    latest="$(latest_tag)"
    if [ -z "$latest" ]; then echo "WARN $repo: no release tags, kept $old"; continue; fi
    new="${latest%%.*}"
    # Some actions publish no moving major ref.
    grep -qE "refs/(tags|heads)/$new$" "$WORK/refs" || new="$latest"
    [ "$new" != "$old" ] || continue
    sed -E "s#(uses: *$repo(/[^@ ]*)?@)v[0-9][0-9.]*#\1$new#" "$file" > "$WORK/pinned"
    replace "$file" "$WORK/pinned"
    echo "PIN $(basename "$file") $repo $old -> $new (check its release notes for breaking changes)"
  done < "$WORK/uses"
}

pin_cmake() {
  local file="$1" line repo="" old latest range floor upper have
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      *GIT_REPOSITORY*) repo="$(printf '%s\n' "$line" | sed -nE 's#.*github\.com/([^/ ]+/[^/ ]+)$#\1#p' | sed 's/\.git$//')" ;;
      *GIT_TAG*)
        old="$(printf '%s\n' "$line" | sed -nE 's/.*GIT_TAG +([^ ]+).*/\1/p')"
        latest=""
        if [ -n "$repo" ] && fetch_refs "$repo"; then latest="$(latest_tag)"; fi
        if [ -z "$latest" ]; then
          echo "WARN ${repo:-unknown repository}: cannot list tags, kept $old" >&2
        elif [ "$latest" != "$old" ]; then
          line="${line/"$old"/$latest}"
          echo "PIN $(basename "$file") $repo $old -> $latest" >&2
        fi
        repo="" ;;
      cmake_minimum_required*)
        if command -v cmake >/dev/null 2>&1; then
          range="$(printf '%s\n' "$line" | sed -nE 's/.*VERSION ([0-9.]+).*/\1/p')"
          floor="${range%%...*}"; upper="${range##*...}"
          have="$(cmake --version | sed -nE '1s/.* ([0-9]+\.[0-9]+).*/\1/p')"
          if [ "$have" != "$upper" ] && [ "$(printf '%s\n' "$have" "$upper" | sort -V | tail -1)" = "$have" ]; then
            line="${line/"$range"/$floor...$have}"
            echo "PIN $(basename "$file") cmake policy maximum $upper -> $have" >&2
          fi
        fi ;;
    esac
    printf '%s\n' "$line"
  done < "$file" > "$WORK/pinned" 2> "$WORK/notes"
  replace "$file" "$WORK/pinned"
  cat "$WORK/notes"
}

cmd_pins() {
  local f
  [ $# -gt 0 ] || usage "pins <file>..."
  for f in "$@"; do
    [ -f "$f" ] || die "no such file: $f"
    case "$f" in
      *.yml | *.yaml) pin_actions "$f" ;;
      *CMakeLists.txt) pin_cmake "$f" ;;
      *) usage "pins handles workflows and CMakeLists.txt, not $f" ;;
    esac
  done
}

drop_job() {
  awk -v job="$2" '
    /^[^ #]/ { injobs = ($0 ~ /^jobs:/); skip = 0 }
    injobs && /^  [A-Za-z0-9_-]+:/ { skip = ($0 ~ ("^  " job ":")) }
    skip { next }
    /^[ \t]*$/ { blank++; next }
    { while (blank > 0) { print ""; blank-- } print }' "$1" > "$WORK/dropped"
  replace "$1" "$WORK/dropped"
}

cmd_workflows() {
  local templates="" release=1 f job dst msg="Added GitHub Actions CI workflow"
  local drops=() copied=()
  : > "$WORK/tokens"
  while [ $# -gt 0 ]; do
    case "$1" in
      --no-release) release=0; shift ;;
      --drop) need $# "$1"; drops+=("$2"); shift 2 ;;
      --set) need $# "$1"; add_token "$2"; shift 2 ;;
      -*) usage "workflows: unknown option $1" ;;
      *) templates="${1%/}"; shift ;;
    esac
  done
  in_root
  [ -f "$templates/ci.yml" ] || usage "workflows <templates-dir> [--no-release] [--drop <job>]... [--set KEY=VALUE]..."
  for job in ${drops[@]+"${drops[@]}"}; do
    grep -qE "^  $job:" "$templates/ci.yml" "$templates/release.yml" || die "no job named $job in the templates"
  done
  mkdir -p .github/workflows
  for f in ci.yml release.yml; do
    dst=".github/workflows/$f"
    if [ "$f" = release.yml ]; then
      [ "$release" = 1 ] || continue
      if [ -e .github/workflows/cd.yml ]; then echo "KEPT .github/workflows/cd.yml as the release workflow"; continue; fi
    fi
    if [ -e "$dst" ]; then echo "KEPT $dst"; continue; fi
    cp "$templates/$f" "$dst"
    for job in ${drops[@]+"${drops[@]}"}; do drop_job "$dst" "$job"; done
    sed -f "$WORK/tokens" "$dst" > "$WORK/rendered"
    replace "$dst" "$WORK/rendered"
    if grep -nE '@[A-Z_]+@' "$dst"; then rm "$dst"; die "$f has tokens left; pass them with --set"; fi
    pin_actions "$dst"
    copied+=("$dst")
    [ "$f" = ci.yml ] || msg="Added GitHub Actions CI/CD workflows"
  done
  [ ${#copied[@]} -gt 0 ] || return 0
  commit_paths "$msg" "${copied[@]}"
}

# Optional local check of the two jobs that can run in a Linux container.
cmd_act() {
  local run event job rc=0
  in_root
  if ! command -v act >/dev/null 2>&1; then echo "ACT skipped: act is not installed"; return 0; fi
  if ! docker info >/dev/null 2>&1; then echo "ACT skipped: Docker is not running"; return 0; fi
  for run in push:build-and-test pull_request:lint-and-format; do
    event="${run%%:*}"; job="${run#*:}"
    if act "$event" -j "$job" -P ubuntu-latest=catthehacker/ubuntu:act-latest > "$WORK/act" 2>&1; then
      echo "ACT pass $job"
    else
      echo "ACT fail $job"; tail -40 "$WORK/act"; rc=1
    fi
  done
  return "$rc"
}

cmd_finish() {
  local w=.github/workflows pages
  in_root
  if git rev-parse -q --verify refs/heads/develop >/dev/null; then
    echo "KEPT develop"
  elif git rev-parse -q --verify refs/heads/master >/dev/null; then
    git branch develop master
    echo "BRANCH develop"
  else
    echo "TODO there is no master branch, so develop was not created; the workflows expect both"
  fi
  echo "PATH $PWD"
  git log --reverse --format='LOG %s' | tail -15
  git status --short | sed 's/^/UNCOMMITTED /'
  if grep -qs 'github.com/OWNER/' README.md; then echo "TODO replace OWNER in the README.md badges"; fi
  if [ -e "$w/release.yml" ]; then echo "TODO push develop along with master: the first push to master tags the current version and merges into develop"; fi
  if grep -qs CODECOV_TOKEN "$w/ci.yml"; then echo "TODO add the CODECOV_TOKEN repository secret (Settings > Secrets and variables > Actions)"; fi
  pages="$(cat "$w"/*.yml 2>/dev/null | grep -c 'actions/deploy-pages@' || true)"
  if [ "$pages" != 0 ]; then echo "TODO enable GitHub Pages (Settings > Pages > Source: GitHub Actions) or delete the Pages job from release.yml"; fi
  if [ -e .gitmodules ] && [ -d "$w" ]; then echo "TODO set 'submodules: true' on the checkout steps that need submodules"; fi
}

[ $# -gt 0 ] || usage "scaffold.sh base|render|commit|pins|workflows|act|slug|finish ..."
cmd="$1"; shift
case "$cmd" in
  base | render | commit | pins | workflows | act | finish) "cmd_$cmd" "$@" ;;
  slug) slug ;;
  *) usage "unknown command $cmd" ;;
esac
