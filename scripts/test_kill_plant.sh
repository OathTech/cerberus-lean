#!/bin/bash
# test_kill_plant.sh — plant test for the per-test memory cap and its KILL
# classification (mem-scale S2, 2026-09-02; charter §6.4, Q2 [USER
# 2026-09-02]). Vacuity must be loud: the Lean driver is replaced by a stub
# (common.sh plant hook CERB_LEAN_BIN_OVERRIDE — banner on every use) that
# allocates 5 GiB of resident memory, so under the 4G per-test cgroup cap
# the kernel SIGKILLs it (exit 137 + capped's OOM-KILLED witness banner, the
# cgroup's memory.events oom_kill counter). Each harness
# that carries the cap must then read its own KILL class — never MATCH,
# never a skip. Check the lane output and the underlying captures.
#   test_ci_sweep.sh      -> row LEAN_KILL
#   test_libc_exec.sh     -> status KILL, nonzero exit
#   test_immaculate.sh    -> KILL statuses, nonzero exit
#   test_libxml2_uri.sh   -> "killed by SIGKILL (exit 137" lane FAIL
#   test_libxml2.sh       -> "[<slice>] FAIL: Lean KILLED" (one slice)
#   test_gcc_oracle.sh    -> a native run's own exit(137) must still flow
#                            to comparison (never SKIP_GCC_KILL)
# NEGATIVE leg: a stub that SIGKILLs itself (exit 137, NO cgroup OOM event)
# must NOT read as the cap class — ci_sweep LEAN_CRASH "signal exit 137",
# libc_exec DIFF — because capped's OOM-KILLED witness (memory.events
# oom_kill) is what the KILL classes key on, not the bare exit status.
# The oracle-side KILL paths mirror the Lean ones textually; they are not
# plantable without replacing the oracle binary and are not asserted here.
# Nothing here touches the semantics.
# Also plants capped itself (audit m1/m2): an UNREADABLE witness must not be
# reported as "not a cap breach", and a grandchild's OOM kill is bannered
# even when the direct child exits with another status.
# Usage: ./scripts/test_kill_plant.sh   (needs the OCaml environment: opam exec --switch=. --)
set -euo pipefail
die() { echo "PLANT FAIL: $*" >&2; exit 1; }
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
command -v python3 >/dev/null || { echo "Error: python3 needed for the allocating stub" >&2; exit 1; }

WORK=$(mktemp -d "$TMP_DIR/kill-plant.XXXXXXXXXX") || { echo "Error: mktemp failed" >&2; exit 1; }
register_cleanup "$WORK"
# 5 GiB resident under a 4 GiB cap: the kernel kills it inside the cgroup.
cat > "$WORK/stub_alloc" <<'EOS'
#!/bin/sh
exec python3 -c 'b = bytearray(5 * 1024 ** 3); print(len(b))'
EOS
cat > "$WORK/stub_sigkill" <<'EOS'
#!/bin/sh
kill -KILL $$
EOS
chmod +x "$WORK/stub_alloc" "$WORK/stub_sigkill"

check() {   # <label> <expected-regex> <logfile>
    local line
    if ! line=$(grep -m1 -E "$2" "$3"); then
        tail -12 "$3" >&2
        die "$1: expected /$2/"
    fi
    echo "PLANT OK   [$1]: ${line:0:200}"
}

# Each failure must come from the named input, with the expected process
# status and cgroup evidence. Isolate captures so an earlier run cannot
# supply another probe's witness.
probe() {   # <label> <expected lane status> <stub> <command...>
    local label="$1" want="$2" stub="$3" rc=0
    shift 3
    CERB_OBSERVATION_DIR="$OBSERVATION_RUN_DIR/$label" CERB_LEAN_BIN_OVERRIDE="$WORK/$stub" \
        "$@" > "$WORK/$label.log" 2>&1 || rc=$?
    if [[ $rc != "$want" ]]; then
        tail -15 "$WORK/$label.log" >&2
        die "$label: expected exit $want, got $rc"
    fi
}

check_death() {   # <oom|no_oom> <status file> <stderr file>
    [[ $# == 3 && -f "$2" && -f "$3" ]] || die "missing or ambiguous capture: $*"
    [[ $(cat "$2") == 137 ]] || die "expected exit 137 in $2"
    if [[ "$1" == oom ]]; then
        grep -qE '^capped: OOM-KILLED \(exit 137 .*memory\.events oom_kill=[1-9][0-9]*;' "$3" ||
            die "missing positive cap witness in $3"
    else
        grep -qE '^capped: KILLED \(exit 137 .*memory\.events oom_kill=0;' "$3" ||
            die "missing zero cap counter in $3"
        if is_cap_kill 137 "$3"; then die "unexpected cap witness in $3"; fi
    fi
}

# Exactly one comparison must have been attempted. The regular A5 and B5
# invocations exercise the full corpora with the real engines.
check_fixture() {   # <label> <expected result> <baseline.new>
    [[ $# == 3 && -f "$3" ]] || die "missing or ambiguous fixture results: $*"
    check "$1 fixture" '^KILL FIXTURE: testing one named input only$' "$WORK/$1.log"
    printf '%s\n' "$2" | diff -u - "$3" || die "$1: unexpected fixture results"
}

# KILL bypasses token comparison, and DIFF can result from a bad
# oracle alone. Require a complete value from the real 002-puts run.
check_libc_oracle() {   # <002-puts.ocaml>
    [[ $# == 1 && -f "$1.status" && $(cat "$1.status") == 0 ]] ||
        die "missing, ambiguous or failed libc oracle: $*"
    local token
    token=$(python3 "$OBSERVATION_CODEC" tokens --stdout "$1" --stderr "$1.err" --status 0) ||
        die "invalid libc oracle capture: $1"
    [[ "$token" == VAL:* && "$token" != *$'\n'* ]] || die "expected one value from 002-puts"
}

# Direct breach, unreadable counter and descendant breach exercise
# different branches of capped. The child status alone is insufficient.
rc=0
"${CAPPED_TEST[@]}" "$WORK/stub_alloc" > "$WORK/direct.out" 2> "$WORK/direct.err" || rc=$?
[[ $rc == 137 ]] || die "direct allocator exited $rc"
check "direct breach" '^capped: OOM-KILLED \(exit 137 .*memory\.events oom_kill=[1-9][0-9]*;' "$WORK/direct.err"

sed 's|/memory\.events"|/memory.events.DOES_NOT_EXIST"|' "$CAPPED_BIN" > "$WORK/capped_nowitness"
chmod +x "$WORK/capped_nowitness"
grep -qF 'memory.events.DOES_NOT_EXIST' "$WORK/capped_nowitness" || die "could not change the counter path"
rc=0
CERB_MEM_MAX=1G "$WORK/capped_nowitness" sh -c 'kill -KILL $$' > /dev/null 2> "$WORK/nowit.err" || rc=$?
[[ $rc == 137 ]] || die "unreadable-counter probe exited $rc"
check "counter unavailable" '^capped: KILLED, OOM witness UNAVAILABLE \(exit 137 ' "$WORK/nowit.err"

rc=0
CERB_MEM_MAX=1G "$CAPPED_BIN" sh -c 'python3 -c "b = bytearray(2 * 1024 ** 3)"; exit 1' > /dev/null 2> "$WORK/grand.err" || rc=$?
[[ $rc == 1 ]] || die "descendant probe exited $rc"
is_cap_kill "$rc" "$WORK/grand.err" || die "missing descendant cap classification"
check "descendant breach" '^capped: OOM-KILLED \(memory\.events oom_kill=[1-9][0-9]*, .*command exit 1 ' "$WORK/grand.err"

export SKIP_BUILD=1
raw="$OBSERVATION_RUN_DIR"

# The CI sweep reports outcomes in its TSV and returns success for both.
probe sweep 0 stub_alloc "$SCRIPT_DIR/test_ci_sweep.sh" --suite ci --max 1 --out "$WORK/sweep"
check "ci_sweep -> LEAN_KILL" $'^ci\ttests/ci/0001-emptymain[.]c\tLEAN_KILL\texit 137, capped OOM-KILLED' "$WORK/sweep/ci.tsv"
check_death oom "$raw/sweep"/*/ci.1.lean.{status,stderr}
probe sweep2 0 stub_sigkill "$SCRIPT_DIR/test_ci_sweep.sh" --suite ci --max 1 --out "$WORK/sweep2"
check "ci_sweep SIGKILL stub -> LEAN_CRASH" $'^ci\ttests/ci/0001-emptymain[.]c\tLEAN_CRASH\texit 137:' "$WORK/sweep2/ci.tsv"
check_death no_oom "$raw/sweep2"/*/ci.1.lean.{status,stderr}

probe libc 1 stub_alloc "$SCRIPT_DIR/test_libc_exec.sh" --kill-fixture
check_libc_oracle "$raw/libc"/*/libc-exec.*/002-puts.ocaml
check_fixture libc "002-puts KILL" "$raw/libc"/*/libc-exec.*/baseline.new
check "libc_exec -> KILL" '^  KILL  002-puts: oracle exit 0, lean exit 137 — lean: OOM-KILLED' "$WORK/libc.log"
check_death oom "$raw/libc"/*/libc-exec.*/002-puts.lean.{status,err}
probe libc2 1 stub_sigkill "$SCRIPT_DIR/test_libc_exec.sh" --kill-fixture
check_libc_oracle "$raw/libc2"/*/libc-exec.*/002-puts.ocaml
check_fixture libc2 "002-puts DIFF" "$raw/libc2"/*/libc-exec.*/baseline.new
check "libc_exec SIGKILL -> DIFF" '^  DIFF  002-puts:$' "$WORK/libc2.log"
check "libc_exec SIGKILL diagnostic" '^OBSERVATION ERROR: engine killed or exited 137; no completed observation$' "$WORK/libc2.log"
check_death no_oom "$raw/libc2"/*/libc-exec.*/002-puts.lean.{status,err}

# Keep the real C case. The in-Lean illtyped-store probe always says KILL.
probe imm 1 stub_alloc "$SCRIPT_DIR/test_immaculate.sh" --kill-fixture
check_fixture imm "g1-ge-funptr KILL | L=KILL" "$raw/imm"/*/immaculate.*/baseline.new
check "immaculate -> KILL" '^  KILL +g1-ge-funptr +O\[ERR:.*\] L\[KILL\]$' "$WORK/imm.log"
check "immaculate baseline" '^DEVIATION: g1-ge-funptr expected \[MATCH .*\] got \[KILL \| L=KILL\]$' "$WORK/imm.log"
check_death oom "$raw/imm"/*/immaculate.*/g1-ge-funptr.{l.status,lerr}

probe uri 1 stub_alloc "$SCRIPT_DIR/test_libxml2_uri.sh"
check "libxml2_uri -> killed label" 'LEAN_NOLIBC killed by SIGKILL \(exit 137 — the per-test cgroup memory cap' "$WORK/uri.log"
check_death oom "$raw/uri"/*/libxml2-uri.*/lean.{out.status,err}
probe xml 1 stub_alloc "$SCRIPT_DIR/test_libxml2.sh" chvalid_battery_00
check "libxml2 -> Lean OOM-KILLED" '^\[chvalid_battery_00\] FAIL: Lean OOM-KILLED \(exit 137; cgroup memory cap' "$WORK/xml.log"
check_death oom "$raw/xml"/*/libxml2-test.*/chvalid_battery_00.lean.{out.status,err}

# --- test_gcc_oracle.sh: a native program's OWN exit(137) still compares -
# (the ledger has four such csmith rows; `--max 1` on a one-file dir with a
# program that exits 137 — the Lean side is the real driver here)
mkdir -p "$WORK/gcc137" || die "gcc137 directory"
printf 'int main(void) { return 137; }\n' > "$WORK/gcc137/exit137.c" || die "gcc137 source"
CERB_OBSERVATION_DIR="$raw" "$SCRIPT_DIR/test_gcc_oracle.sh" "$WORK/gcc137" > "$WORK/gcc.log" 2>&1 || die "gcc exit(137) lane failed"
check "gcc_oracle exit(137) native -> compared (AGREE gcc=137 lean={137}), not SKIP_GCC_KILL" 'AGREE +\S*exit137\.c: gcc=137 lean=\{137\}' "$WORK/gcc.log"
if grep -q SKIP_GCC_KILL "$WORK/gcc.log"; then die "gcc_oracle: exit(137) read as a cap kill"; fi
for run in run1 run2; do
    check_death no_oom "$raw"/test_gcc_oracle.*/1.gcc.1."$run".{status,stderr}
done

echo "test_kill_plant: all exit statuses, cap witnesses and classifications matched"
