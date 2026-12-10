#!/usr/bin/env bash
# Compares the versions recorded in a scripts repo's manifest.json
# against the versions of the same bash scripts installed in the user's ~/bin.
# POSIX/Linux counterpart of Compare-ScriptVersions.ps1.
#
# Emits one row per manifest entry with the manifest version, the version
# declared in the repo copy's `# version:` header, the version in the installed
# copy's header, and a status:
#
#   OK          local version equals the manifest version
#   OUTDATED    local version is older than the manifest version
#   AHEAD       local version is newer than the manifest version
#   MISSING     nothing installed at the entry's install path
#   UNVERSIONED installed file has no `# version:` header comment
#   DIFFERENT   versions differ but are not comparable as Major.Minor[.Build[.Revision]]
#
# Every manifest entry declares `kind: script`; there is no default and no
# other kind, and an entry with a missing or different kind is an error. The
# layout is:
#
#   script  repo <path>  -> <install-root>/<name>
#
# A script's version is the first line matching `# version: <value>`
# (case-insensitive `version`) within the first 15 lines of the file.
#
# Also reports manifest drift (manifest version != repo header version) and
# removed leftovers: a file installed under a name the manifest's optional
# `removed` array marks as obsolete. The install root is not owned by the repo,
# so nothing else installed there is ever reported.
#
# Usage:
#   compare-script-versions.sh [--repo-root <path>] [--install-root <path>] [--json]
#
#   --repo-root     Root of the scripts repo (the folder holding
#                   manifest.json). Defaults to the nearest ancestor of
#                   the current directory containing one.
#   --install-root  Script install root. Defaults to $HOME/bin.
#   --json          Emit a JSON report on stdout instead of formatted tables.

set -euo pipefail

repo_root=""
install_root="${HOME}/bin"
json=0

die() { printf '%s\n' "$*" >&2; exit 1; }

usage() {
    sed -n '2,39p' "$0" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
    case "$1" in
        --repo-root)    [ $# -ge 2 ] || die "--repo-root needs a value"; repo_root="$2"; shift 2 ;;
        --install-root) [ $# -ge 2 ] || die "--install-root needs a value"; install_root="$2"; shift 2 ;;
        --json)         json=1; shift ;;
        -h|--help)      usage; exit 0 ;;
        *)              die "Unknown argument: $1" ;;
    esac
done

resolve_repo_root() {
    local dir
    dir="$(pwd -P)"
    while :; do
        if [ -f "$dir/manifest.json" ]; then printf '%s\n' "$dir"; return 0; fi
        [ "$dir" = "/" ] && return 1
        dir="$(dirname "$dir")"
    done
}

# Reads a script's `# version:` header. Prints nothing when the file is absent
# or no matching comment appears in the first 15 lines.
header_version() {
    local path="$1"
    [ -f "$path" ] || return 0
    awk '
        NR > 15 { exit }
        {
            line = $0
            sub(/\r$/, "", line)
            if (tolower(line) !~ /^#[[:space:]]*version:/) next
            sub(/^#[[:space:]]*[^:]*:[[:space:]]*/, "", line)
            sub(/[[:space:]]+$/, "", line)
            if (line == "") next
            print line
            exit
        }
    ' "$path"
}

# PowerShell [version] accepts 2-4 numeric components; anything else is DIFFERENT.
is_comparable_version() {
    printf '%s' "$1" | grep -Eq '^[0-9]+(\.[0-9]+){1,3}$'
}

version_compare() {
    local local_v="$1" manifest_v="$2"
    if [ "$local_v" = "$manifest_v" ]; then printf 'OK\n'; return; fi
    if ! is_comparable_version "$local_v" || ! is_comparable_version "$manifest_v"; then
        printf 'DIFFERENT\n'; return
    fi
    local i a b
    local -a la mb
    IFS='.' read -r -a la <<< "$local_v"
    IFS='.' read -r -a mb <<< "$manifest_v"
    for i in 0 1 2 3; do
        a="${la[i]:-0}"; b="${mb[i]:-0}"
        if [ "$((10#$a))" -lt "$((10#$b))" ]; then printf 'OUTDATED\n'; return; fi
        if [ "$((10#$a))" -gt "$((10#$b))" ]; then printf 'AHEAD\n'; return; fi
    done
    printf 'OK\n'
}

json_escape() {
    printf '%s' "$1" | awk '
        BEGIN { RS = "\a" }
        {
            gsub(/\\/, "\\\\")
            gsub(/"/, "\\\"")
            gsub(/\t/, "\\t")
            gsub(/\r/, "\\r")
            gsub(/\n/, "\\n")
            printf "%s", $0
        }'
}

[ -n "$repo_root" ] || repo_root="$(resolve_repo_root || true)"
[ -n "$repo_root" ] || die 'manifest.json not found. Pass --repo-root <path to the scripts repo>.'
repo_root="${repo_root%/}"
install_root="${install_root%/}"

manifest_path="$repo_root/manifest.json"
[ -f "$manifest_path" ] || die "Manifest not found: $manifest_path"

# Emits one TAB-separated `name<TAB>version<TAB>path<TAB>kind` line per manifest
# entry. `kind` is mandatory; an entry without one comes through empty and is
# rejected by the caller.
read_manifest() {
    if command -v jq >/dev/null 2>&1; then
        # The native Windows jq.exe ends each output line with \r\n; strip the \r
        # once here so it cannot leak into the last field (kind). No-op elsewhere.
        jq -r '.entries[] | [.name, .version, .path, (.kind // "")] | @tsv' "$manifest_path" | tr -d '\r'
    else
        # Minimal scanner for the manifest shape: slurps the file, isolates the
        # "entries" array, and pulls name/version/path/kind out of each flat
        # object. Layout-independent (one object per line or per file), but it
        # assumes entry objects contain no nested objects or arrays, which the
        # manifest schema guarantees.
        awk '
            function field(obj, key,   re, s) {
                re = "\"" key "\"[ \t\r\n]*:[ \t\r\n]*\"[^\"]*\""
                if (!match(obj, re)) return ""
                s = substr(obj, RSTART, RLENGTH)
                sub(/^[^:]*:[ \t\r\n]*"/, "", s)
                sub(/"$/, "", s)
                return s
            }
            { data = data $0 "\n" }
            END {
                i = index(data, "\"entries\"")
                if (i == 0) exit 1
                rest = substr(data, i)
                j = index(rest, "[")
                if (j == 0) exit 1
                rest = substr(rest, j)
                k = index(rest, "]")
                if (k > 0) rest = substr(rest, 1, k)
                while (match(rest, /\{[^{}]*\}/)) {
                    obj = substr(rest, RSTART, RLENGTH)
                    rest = substr(rest, RSTART + RLENGTH)
                    name = field(obj, "name")
                    if (name != "") printf "%s\t%s\t%s\t%s\n", name, field(obj, "version"), field(obj, "path"), field(obj, "kind")
                }
            }
        ' "$manifest_path"
    fi
}

# Emits one TAB-separated `name<TAB>kind` line per tombstone in the optional
# top-level "removed" array. Absent array means nothing was removed.
read_removed() {
    if command -v jq >/dev/null 2>&1; then
        jq -r '(.removed // [])[] | [.name, (.kind // "")] | @tsv' "$manifest_path" | tr -d '\r'
    else
        awk '
            function field(obj, key,   re, s) {
                re = "\"" key "\"[ \t\r\n]*:[ \t\r\n]*\"[^\"]*\""
                if (!match(obj, re)) return ""
                s = substr(obj, RSTART, RLENGTH)
                sub(/^[^:]*:[ \t\r\n]*"/, "", s)
                sub(/"$/, "", s)
                return s
            }
            { data = data $0 "\n" }
            END {
                i = index(data, "\"removed\"")
                if (i == 0) exit 0
                rest = substr(data, i)
                j = index(rest, "[")
                if (j == 0) exit 0
                rest = substr(rest, j)
                k = index(rest, "]")
                if (k > 0) rest = substr(rest, 1, k)
                while (match(rest, /\{[^{}]*\}/)) {
                    obj = substr(rest, RSTART, RLENGTH)
                    rest = substr(rest, RSTART + RLENGTH)
                    name = field(obj, "name")
                    if (name != "") printf "%s\t%s\n", name, field(obj, "kind")
                }
            }
        ' "$manifest_path"
    fi
}

entries_tsv="$(read_manifest)"
[ -n "$entries_tsv" ] || die "No entries found in $manifest_path (manifestVersion 1 expects an 'entries' array)."

# Rows, TAB-separated: name, kind, manifest, repo, local, status, drift, repoPath, localPath
rows=""
known=""
while IFS=$'\t' read -r name manifest_version rel_path kind; do
    [ -n "$name" ] || continue
    [ "$kind" = "script" ] || die "Manifest entry '$name' has kind '$kind'; every entry must declare kind as 'script'."

    known="${known}${name}"$'\n'
    repo_file="$repo_root/$rel_path"
    local_file="$install_root/$name"

    repo_version="$(header_version "$repo_file")"
    local_version="$(header_version "$local_file")"

    if [ ! -f "$local_file" ]; then
        status="MISSING"
    elif [ -z "$local_version" ]; then
        status="UNVERSIONED"
    else
        status="$(version_compare "$local_version" "$manifest_version")"
    fi

    drift="false"
    [ "$repo_version" = "$manifest_version" ] || drift="true"

    rows="${rows}${name}"$'\t'"${kind}"$'\t'"${manifest_version}"$'\t'"${repo_version:-(none)}"$'\t'"${local_version:-(none)}"$'\t'"${status}"$'\t'"${drift}"$'\t'"${repo_file}"$'\t'"${local_file}"$'\n'
done <<< "$entries_tsv"

# Leftovers, TAB-separated: name, local version, path. Only a regular file at
# <install-root>/<name> for a tombstoned name that is not a live entry again.
leftovers=""
while IFS=$'\t' read -r name kind; do
    [ -n "$name" ] || continue
    [ "$kind" = "script" ] || die "Removed entry '$name' has kind '$kind'; every removed entry must declare kind as 'script'."
    if printf '%s' "$known" | grep -Fxq "$name"; then continue; fi
    [ -f "$install_root/$name" ] || continue
    leftovers="${leftovers}${name}"$'\t'"$(header_version "$install_root/$name")"$'\t'"${install_root}/${name}"$'\n'
done <<< "$(read_removed)"

if [ "$json" -eq 1 ]; then
    printf '{\n'
    printf '  "repoRoot": "%s",\n' "$(json_escape "$repo_root")"
    printf '  "installRoot": "%s",\n' "$(json_escape "$install_root")"
    printf '  "entries": [\n'
    first=1
    while IFS=$'\t' read -r name kind mver rver lver status drift repo_path local_path; do
        [ -n "$name" ] || continue
        [ "$first" -eq 1 ] || printf ',\n'
        first=0
        printf '    { "Name": "%s", "Kind": "%s", "Manifest": "%s", "Repo": "%s", "Local": "%s", "Status": "%s", "Drift": %s, "RepoPath": "%s", "LocalPath": "%s" }' \
            "$(json_escape "$name")" "$(json_escape "$kind")" "$(json_escape "$mver")" "$(json_escape "$rver")" \
            "$(json_escape "$lver")" "$(json_escape "$status")" "$drift" \
            "$(json_escape "$repo_path")" "$(json_escape "$local_path")"
    done <<< "$rows"
    [ "$first" -eq 1 ] || printf '\n'
    printf '  ],\n'
    printf '  "orphans": [\n'
    first=1
    if [ -n "$leftovers" ]; then
        while IFS=$'\t' read -r name lver opath; do
            [ -n "$name" ] || continue
            [ "$first" -eq 1 ] || printf ',\n'
            first=0
            if [ -n "$lver" ]; then ljson="\"$(json_escape "$lver")\""; else ljson='null'; fi
            printf '    { "Name": "%s", "Kind": "script (removed)", "Local": %s, "Path": "%s" }' \
                "$(json_escape "$name")" "$ljson" "$(json_escape "$opath")"
        done <<< "$leftovers"
    fi
    [ "$first" -eq 1 ] || printf '\n'
    printf '  ]\n'
    printf '}\n'
    exit 0
fi

# Renders TAB-separated stdin as an aligned table under the given headers.
print_table() {
    awk -F '\t' -v headers="$1" '
        function pad(s, width) { return sprintf("%-" width "s", s) }
        BEGIN { n = split(headers, h, ","); for (i = 1; i <= n; i++) w[i] = length(h[i]) }
        $0 == "" { next }
        { rows[++r] = $0
          for (i = 1; i <= n; i++) if (length($i) > w[i]) w[i] = length($i) }
        END {
            for (i = 1; i <= n; i++) printf "%s%s", (i < n ? pad(h[i], w[i]) : h[i]), (i < n ? " " : "\n")
            for (i = 1; i <= n; i++) {
                bar = ""
                for (j = 0; j < w[i]; j++) bar = bar "-"
                printf "%s%s", bar, (i < n ? " " : "\n")
            }
            for (k = 1; k <= r; k++) {
                split(rows[k], f, "\t")
                for (i = 1; i <= n; i++) printf "%s%s", (i < n ? pad(f[i], w[i]) : f[i]), (i < n ? " " : "\n")
            }
        }'
}

printf 'Repo:    %s\n' "$repo_root"
printf 'Scripts: %s\n' "$install_root"
printf '\n'
printf '%s' "$rows" | cut -f1-6 | print_table 'Name,Kind,Manifest,Repo,Local,Status'
printf '\n'

drifted="$(printf '%s' "$rows" | awk -F '\t' '$7 == "true" { print $1 "\t" $2 "\t" $3 "\t" $4 }')"
if [ -n "$drifted" ]; then
    printf 'Manifest drift (manifest version != repo header version):\n'
    printf '%s\n' "$drifted" | print_table 'Name,Kind,Manifest,Repo'
    printf '\n'
fi

if [ -n "$leftovers" ]; then
    printf 'Removed leftovers (installed, but the manifest marks them removed):\n'
    printf '%s' "$leftovers" | awk -F '\t' '{ print $1 "\tscript (removed)\t" ($2 == "" ? "(none)" : $2) "\t" $3 }' | print_table 'Name,Kind,Local,Path'
    printf '\n'
fi

summary="$(printf '%s' "$rows" | awk -F '\t' '
    $0 == "" { next }
    { c[$6]++; if (!($6 in seen)) { seen[$6] = 1; order[++n] = $6 } }
    END {
        out = ""
        for (i = 1; i <= n; i++) out = out (i > 1 ? " " : "") order[i] "=" c[order[i]]
        print out
    }')"
printf 'Summary: %s\n' "$summary"
