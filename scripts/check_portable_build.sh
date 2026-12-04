#!/usr/bin/env bash
# check_portable_build.sh — keep the BUILD usable on macOS and other non-GNU systems.
#
# A consumer builds this repository on macOS (bash 3.2 at /bin/bash, BSD utilities, a
# case-insensitive file system) through `make prelude-src`, `make lean-prelude-src`, the dune
# build and Lake. Two things broke that there on 2026-12-03 and are cheap to keep out:
#
#   1. a bash-4 builtin (`mapfile`) in a script the build runs: bash 3.2 has no `mapfile`,
#      `readarray`, associative arrays, namerefs, case-modifying expansions, `|&`, `coproc`,
#      `wait -n`;
#   2. tracked files whose names differ only in case: a case-insensitive checkout keeps one of
#      each pair and git reports the tree as modified.
#
#   check_portable_build.sh              check this repository
#   check_portable_build.sh --selftest   plants on scratch input
#
# CLASS: a speedbump for a consumer-facing property, not a trust surface. It reads text; it
# cannot show that the build works on a Mac. What it does NOT see: an empty array expanded
# under `set -u` (an error before bash 4.4: write ${a[@]+"${a[@]}"}), negative substring
# lengths and indices, printf '%(...)T', $'\u....', anything GNU-only in a utility's options,
# a `-v` variable test written in a form other than `[[ -v x ]]`, `[[ ! -v x ]]`, `&& -v x`,
# `|| -v x`, `[ -v x ]` or `test -v x`, a `;&` or `;;&` case terminator that is not the last
# thing on its line, and a build-path script that is not yet in BUILD_SCRIPTS below (add it there). The scripts it covers are the ones the build and
# the people-facing tools run (BUILD_SCRIPTS below); the test ladder's lanes are Linux-only and
# use bash 4 freely. This script is not on the build path (its own patterns and plants name the
# constructs), though it is written for bash 3.2 and POSIX utilities too.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_SCRIPTS="tools/check_lem_sync.sh tools/check_handwritten_sync.sh tools/check_driver_fresh.sh
scripts/capped scripts/bootstrap.sh scripts/preflight.sh scripts/run_c.sh scripts/check_external_pin.sh
scripts/libc_prep.sh scripts/lean_probe.sh scripts/common.sh scripts/observations.sh scripts/fuel_classify.sh"

# stdin: one path per line. Prints each group of paths equal up to case; exit 1 iff any.
case_collisions() {
    # Every path AND every directory prefix of it is a name on disk: `Foo` beside `foo/x` collides too.
    awk '{ n = split($0, part, "/"); p = ""
           for (i = 1; i <= n; i++) { p = (i == 1 ? part[i] : p "/" part[i]); if (!(p in seen)) { seen[p] = 1; k = tolower(p); c[k]++; g[k] = g[k] "  " p } } }
         END { bad = 0; for (k in c) if (c[k] > 1) { print "  differ only in case:" g[k]; bad = 1 } exit bad }'
}

# args: files. Prints file:line:text for each bash-4-only construct outside comments; exit 1 iff any.
bash4_constructs() {
    local f rc=0 hits
    for f in "$@"; do
        [[ -f "$f" ]] || { echo "  missing build script: $f"; rc=1; continue; }
        # drop whole-line comments, then look for the constructs
        hits=$(grep -n -v '^[[:space:]]*#' "$f" | grep -E \
            '(^|[^A-Za-z_])(mapfile|readarray|coproc)([^A-Za-z_]|$)|(declare|local|typeset)[[:space:]]+-[A-Za-z]*[Agn]|(\[\[|(^|[[:space:];])\[|(^|[[:space:];])test|&&|\|\|)[[:space:]]+(![[:space:]]+)?-v[[:space:]]+[A-Za-z_]|&>>|(^|[[:space:]]);;?&[[:space:]]*$|\$\{[A-Za-z_][A-Za-z_0-9]*(\[[^]]*\])?(,,?|\^\^?)[^}]*\}|\|&|wait[[:space:]]+-n' \
            || true)
        if [[ -n "$hits" ]]; then printf '%s\n' "$hits" | sed "s|^|  $f:|"; rc=1; fi
    done
    return $rc
}

check() {
    local rc=0 out files=()
    local names
    cd "$ROOT" || { echo "check_portable_build: FAIL — cannot cd to $ROOT"; return 1; }
    names=$(git ls-files) || { echo "check_portable_build: FAIL — git ls-files failed"; return 1; }
    [[ -n "$names" ]] || { echo "check_portable_build: FAIL — no tracked files listed (vacuous)"; return 1; }
    if ! out=$(printf '%s\n' "$names" | case_collisions); then
        echo "check_portable_build: FAIL — tracked files whose names differ only in case (a case-insensitive file system keeps one of each):"
        printf '%s\n' "$out"; rc=1
    fi
    # shellcheck disable=SC2086  # BUILD_SCRIPTS is a whitespace-separated list of plain paths
    for f in $BUILD_SCRIPTS; do files+=("$f"); done
    if ! out=$(bash4_constructs "${files[@]}"); then
        echo "check_portable_build: FAIL — a build-path script uses a construct bash 3.2 (macOS /bin/bash) does not have:"
        printf '%s\n' "$out"; rc=1
    fi
    [[ $rc -eq 0 ]] && echo "check_portable_build: OK ($(printf '%s\n' "$names" | wc -l | tr -d ' ') tracked paths and their directories distinct up to case; ${#files[@]} build-path scripts free of bash-4 constructs)"
    return $rc
}

selftest() {
    local rc=0 out   # S is global: the EXIT trap reads it after this function returns
    mkdir -p "$ROOT/.tmp" || return 1
    S=$(mktemp -d "$ROOT/.tmp/portable-build-selftest.XXXXXXXX") || return 1
    trap 'rm -rf "$S"' EXIT
    plant() {  # <label> <expected rc> <expected substring> <actual rc> <output>
        if [[ "$4" -eq "$2" && "$5" == *"$3"* ]]; then echo "  PLANT OK   [$1] rc=$4"
        else echo "  PLANT FAIL [$1] rc=$4 (wanted $2 and '$3'): $5"; rc=1; fi
    }
    echo "check_portable_build: SELFTEST — scratch input under $S (nothing in the tree is touched)"
    out=$(printf 'a/x.c\na/y.c\nb/X.c\n' | case_collisions); plant "P1 distinct names" 0 "" $? "$out"
    out=$(printf 'a/x.c\na/X.c\na/y.c\n' | case_collisions); plant "P2 a pair differing in case" 1 "a/x.c  a/X.c" $? "$out"
    out=$(printf 'A/x.c\na/x.c\n' | case_collisions); plant "P3 directories differing in case" 1 "differ only in case" $? "$out"
    out=$(printf 'Foo\nfoo/x.c\n' | case_collisions); plant "P3b a file beside a directory of the same name up to case" 1 "Foo  foo" $? "$out"
    # shellcheck disable=SC2016  # the plants are script TEXT; nothing in them is to expand here
    printf '#!/bin/bash\n# mapfile is named in this comment only\nwhile IFS= read -r l; do echo "$l"; done\necho "${x:-}" "${arr[@]+"${arr[@]}"}"\n' > "$S/clean.sh"
    out=$(bash4_constructs "$S/clean.sh"); plant "P4 a bash 3.2 script, the word in a comment" 0 "" $? "$out"
    printf '#!/bin/bash\nmapfile -t lines < f\n' > "$S/mapfile.sh"
    out=$(bash4_constructs "$S/mapfile.sh"); plant "P5 mapfile (the 2026-12-03 failure)" 1 "mapfile.sh:2:" $? "$out"
    printf '#!/bin/bash\ndeclare -A m\n' > "$S/assoc.sh"
    out=$(bash4_constructs "$S/assoc.sh"); plant "P6 an associative array" 1 "assoc.sh:2:" $? "$out"
    # shellcheck disable=SC2016
    printf '#!/bin/bash\necho "${name,,}"\n' > "$S/lower.sh"
    out=$(bash4_constructs "$S/lower.sh"); plant "P7 a case-modifying expansion" 1 "lower.sh:2:" $? "$out"
    printf '#!/bin/bash\nmake |& tee log\n' > "$S/pipe.sh"
    out=$(bash4_constructs "$S/pipe.sh"); plant "P8 the |& pipe" 1 "pipe.sh:2:" $? "$out"
    out=$(bash4_constructs "$S/absent.sh"); plant "P9 a listed script that does not exist" 1 "missing build script" $? "$out"
    # One construct per plant, so that losing one alternative of the pattern turns one plant red.
    one() {  # <label> <expected rc> <file stem> <one line of script text>
        printf '#!/bin/bash\n%s\n' "$4" > "$S/$3.sh"
        out=$(bash4_constructs "$S/$3.sh"); local got=$?
        if [[ $2 -eq 1 ]]; then plant "$1" 1 "$3.sh:2:" "$got" "$out"; else plant "$1" 0 "" "$got" "$out"; fi
    }
    one "P10 local -A" 1 p10 'f() { local -A seen; }'
    one "P11 a nameref (typeset -n)" 1 p11 'f() { typeset -n ref=x; }'
    one "P12 declare -g" 1 p12 'f() { declare -g total=0; }'
    one "P13 [[ -v x ]]" 1 p13 '[[ -v x ]] && echo set'
    one "P14 [[ ! -v x ]]" 1 p14 'if [[ ! -v x ]]; then echo unset; fi'
    # shellcheck disable=SC2016  # script TEXT
    one "P15 -v after && inside [[ ]]" 1 p15 '[[ -n $a && -v x ]] && echo both'
    one "P16 [ -v x ] and test -v x" 1 p16 'if [ -v x ] || test -v y; then echo; fi'
    one "P17 the &>> redirection" 1 p17 'make &>> log'
    one "P18 the ;& case terminator" 1 p18 '  a) echo a ;&'
    one "P19 the ;;& case terminator" 1 p19 '  a) echo a ;;&'
    # shellcheck disable=SC2016  # script TEXT
    one "P20 legitimate bash 3.2 text that resembles the constructs" 0 p20 'local -a xs; local -r k=1; typeset -x E=1; grep -v x f; [[ -n "$(grep -v y f)" ]]; echo "&lt;&gt;"; sed "s/a/&;&/" f; cmd 2>&1 & case $x in a) : ;; esac'
    if [[ $rc -eq 0 ]]; then echo "check_portable_build: SELFTEST OK (21 plants with the declared verdict and message)"
    else echo "check_portable_build: SELFTEST FAILED"; fi
    return $rc
}

case "${1:-}" in
    "") check ;;
    --selftest) selftest ;;
    *) echo "usage: check_portable_build.sh [--selftest]" >&2; exit 2 ;;
esac
