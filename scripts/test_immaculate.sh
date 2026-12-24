#!/bin/bash
# test_immaculate.sh — arc-14 (the immaculate pass) targeted-differential
# lane (born TEST-FIRST at S0; wording refreshed post-S1 per D2).
#
# Targeted probes for the latent-wrong-answer GRAVE/SERIOUS items of the
# two grumpy-professor registers
# (lean_frontend/docs/2026-08-21_grumpy-audit-cerberus-semantics.md, restored
#  2026-09-02; and the lem-backend register, PARKED — not restored — at tag
#  park/reasoning-era-20260831:lean_frontend/docs/reasoning-era/2026-08-21_grumpy-audit-lem-backend.md).
# These findings were latent precisely
# because the standing corpora never exercised the failing inputs; this
# lane exercises them permanently.
#
# THE BASELINE (tests/immaculate/baseline.txt) records the current
# EXPECTED state, re-recorded deliberately per fix batch with the flipped
# finding ids in the commit message. History: at S0 it recorded 12
# failing rows (the honest pre-fix state); after the S1 fix batches it
# records the post-fix shape — MATCH on the fixed rows, plus the
# documented-deliberate rows that are NOT MATCH by design:
#   (g5-decode-question, zd-e2-ptr-string-literals, g5-escape-roundtrip,
#                        zd-r2-highbyte, zd-r2-crash-digit9, s4b-memcmp-hugesize
#                        were the ISO-fix register R1/R2/R3 pins — ORACLE_CRASH or
#                        DIFF, Lean-right — until 2026-11-07; the fork's OCaml oracle
#                        now answers the Lean engine's line (trays 10/11/13 fixed in
#                        the fork, contract D18, R1/R2/R3 RETIRED) and the six rows
#                        are MATCH; the three zd-ta-alignas-huge-* rows likewise MATCH
#                        since R7 RETIRED 2026-10-30 at the merge-base bump)
#   r5-hex-subnormal-double-rounding  DIFF, Lean-right 1 vs oracle 0 (OCaml runtime
#                        caml_float_of_hex rounds twice for a subnormal hex
#                        result — tray ocaml/01 + #40; ISO-fix register R5,
#                        admitted [USER 2026-09-15])
#   g6-hash-collision    TRIPWIRE (parseFile fail-stops on constructed
#                        hash collisions)
# The script is fail-closed BOTH directions against that baseline: any
# deviation (regression or improvement) exits nonzero and forces a
# deliberate, justified re-record (the test_exec.sh / uri-baseline
# discipline).
#
# Corpora:
#   tests/immaculate/nolibc/*.c  — oracle --exec --batch --nolibc  vs
#                                  Lean pipeline --batch --first
#   tests/immaculate/libc/*.c    — oracle --exec --batch (libc loaded) vs
#                                  Lean --batch --first --libc <dump> --libc-tu…
#   tests/immaculate/g6-hash-collision.lean — in-Lean CoreParser symbol
#                                  conflation probe (no oracle side)
#
# Comparison is on the SEMANTIC VERDICT TOKEN (UB verdict / value / error /
# crash). Since the zero-discrepancy arc (2026-09-03, charter
# lean_frontend/docs/2026-09-03_zero-discrepancy-design.md §1.3/§4.1,
# [USER 2026-09-03] ruled that the UB location is part of behaviour) the UB token is the WHOLE
# `Undefined {…}` payload — ub code, the killed state's stderr AND the
# loc — byte-for-byte; a loc-rendering or stderr difference is a DIFF,
# never normalised away. (Until then the token was the ub code alone,
# "normalized to ignore source locations" — the instrument blind spot
# the charter closed.) Defined rows likewise carry the WHOLE payload
# (value, stdout, stderr, blocked): the escaping of the stdout/stderr
# fields is verdict content too (Z2 audit row Z2-P-01).
#
# Usage: ./scripts/test_immaculate.sh [--record-baseline]
# Internal probes only: --observation-fixture (B9) or --kill-fixture (B8.2).
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

TIMEOUT_SECS="${TIMEOUT_SECS:-60}"
# Per-test memory cap: `scripts/capped` at CERB_TEST_MEM_MAX (default 4G,
# cgroup RSS; common.sh CAPPED_TEST) — mem-scale S2 (2026-09-02, Q2 [USER
# 2026-09-02]) replacing the arc-5 `ulimit -v 4000000`. A cap breach (exit
# 137 + capped's OOM-KILLED witness) is token KILL on that side and lane
# status KILL — two KILL tokens never MATCH (classify below).

fixture_only=false
kill_only=false
RECORD_BASELINE=false
if observation_fixture_requested "$@"; then
    fixture_only=true
elif kill_fixture_requested "$@"; then
    kill_only=true
elif record_baseline_requested "$@"; then
    RECORD_BASELINE=true
fi

command -v timeout &>/dev/null || { echo "Error: 'timeout' not found" >&2; exit 1; }

CORPUS="$PROJECT_ROOT/tests/immaculate"
BASELINE="$CORPUS/baseline.txt"
fail() { echo "FAIL: $*" >&2; exit 1; }

$RECORD_BASELINE || [[ -f "$BASELINE" ]] || fail "baseline not found: $BASELINE (run --record-baseline)"

if $fixture_only || $kill_only; then
    require_fixture_drivers
else
    build_cerberus
    build_lean
fi

RUNTIME_DIR="$PROJECT_ROOT/_build/install/default"
[[ -d "$RUNTIME_DIR" ]] || fail "runtime dir not found: $RUNTIME_DIR"

mkdir -p "$OBSERVATION_RUN_DIR" || fail "cannot create raw evidence directory"
OUTPUT_DIR=$(mktemp -d "$OBSERVATION_RUN_DIR/immaculate.XXXXXXXXXX") || fail "mktemp failed"
cd "$PROJECT_ROOT" || fail "cannot cd to $PROJECT_ROOT"

# Validate a complete observation, then retain the historical baseline spelling.
# Undefined {ub: "CODE", stderr: "S", loc: "L"} -> UB:{ub: "CODE", stderr: "S", loc: "L"}
# Defined   {value: "VAL", stdout: "S", stderr: "E", blocked: "B"} -> VAL:{value: "VAL", stdout: "S", stderr: "E", blocked: "B"}
# Error     {msg: "MSG"}       -> ERR:{msg: "MSG"}
# empty / uncaught exception / panic (with nonzero/crash exit) -> CRASH
verdict() {   # <stdout-file> <rc> <stderr-file> [lean]
    local outf="$1" rc="$2" errf="$3" line stop_kind=""
    printf '%s\n' "$rc" > "$outf.status"
    line=$(cat "$outf")
    if [[ "${4:-}" == lean ]]; then
        stop_kind=$(python3 - "$OBSERVATION_CODEC" "$outf" "$errf" "$rc" <<'PY_STOP'
import sys
from pathlib import Path
sys.path.insert(0, str(Path(sys.argv[1]).parent))
import observations as obs
decoded = obs.decode_stop(Path(sys.argv[2]).read_bytes(), Path(sys.argv[3]).read_bytes(), int(sys.argv[4]))
if any(isinstance(entry.stop, obs.Invariant) for entry in decoded.stops):
    print('INVARIANT')
elif decoded.problems:
    print('INVALID: stop protocol: ' + '; '.join(problem.reason for problem in decoded.problems))
if decoded.legacy_panics:
    print('immaculate: legacy, origin unattributed (coarse CRASH pin only)', file=sys.stderr)
PY_STOP
        ) || { echo "INVALID"; return; }
        if [[ "$stop_kind" == INVARIANT ]]; then echo "INVARIANT"; return; fi
    fi
    if is_cap_kill "$rc" "$errf"; then
        # memory-cap breach (exit 137 + capped's OOM-KILLED witness on
        # stderr): its own token, so it can never read as a verdict
        echo "KILL"; return
    fi
    # Preserve witnessed OOM precedence, but never turn a protocol problem
    # into a coarse CRASH pin when no resource early return applies.
    if [[ "$stop_kind" == INVALID:* ]]; then
        printf 'OBSERVATION ERROR: immaculate %s\n' "$stop_kind" >&2
        echo "INVALID"; return
    fi
    # Historical negative pins classify deliberate engine failures coarsely.
    # MATCH | L=CRASH means that failure class was observed on both sides;
    # it is not a semantic success or full diagnostic correspondence claim.
    # A timeout, arbitrary abnormal exit, or a verdict followed by failure
    # must never be admitted by this exception.
    if ! python3 "$OBSERVATION_CODEC" tokens --stdout "$outf" --stderr "$errf" \
            --status "$rc" --policy immaculate > "$outf.tokens"; then
        echo "INVALID"; return
    fi
    if grep -qE '^(INTERNAL_ERROR|MODEL_FAILURE):' "$outf.tokens"; then
        echo "CRASH"; return
    fi
    if [[ "$line" == Undefined* ]]; then
        # whole payload: {ub: "…", stderr: "…", loc: "…"} (charter §4.1)
        echo "UB:$(sed -n 's/^Undefined \(.*\)$/\1/p' <<<"$line")"
    elif [[ "$line" == Defined* ]]; then
        # whole payload: {value: "…", stdout: "…", stderr: "…", blocked: "…"}
        # — the stdout/stderr fields are verdict content (Z2-P-01: their
        # escaping differed byte-for-byte and no value-only token saw it)
        echo "VAL:$(sed -n 's/^Defined \(.*\)$/\1/p' <<<"$line")"
    elif [[ "$line" == Error* ]]; then
        # whole payload too: the oracle's MerrOther messages embed unescaped
        # quotes (`Error {msg: "MerrOther "…""}`), which a `[^"]*` field
        # extractor truncated to `MerrOther ` (found while pinning Z-07)
        echo "ERR:$(sed -n 's/^Error \(.*\)$/\1/p' <<<"$line")"
    else
        # exit code disambiguates a bare/odd line
        [[ "$rc" -ge 2 ]] && echo "CRASH" || echo "OTHER:$line"
    fi
}

# Classify oracle-token vs lean-token into a lane status.
classify() {
    local o="$1" l="$2"
    if [[ "$l" == "INVARIANT" ]]; then echo "INVARIANT"
    elif [[ "$o" == "INVALID" || "$l" == "INVALID" ]]; then echo "INVALID"
    elif [[ "$o" == "KILL" || "$l" == "KILL" ]]; then echo "KILL"
    elif [[ "$o" == "$l" ]]; then echo "MATCH"
    elif [[ "$o" == "CRASH" ]]; then echo "ORACLE_CRASH"
    else echo "DIFF"; fi
}

: > "$OUTPUT_DIR/baseline.new"
# An inherited scalar would otherwise become a spurious row with key 0.
declare -A CUR=()

run_c_case() {  # $1=name $2=cfile $3=libc(0/1) [$4=--args string]
    local name="$1" c="$2" libc="$3" xargs="${4:-}" orc=0 lrc=0
    local oflags=(--exec --batch)
    [[ "$libc" -eq 0 ]] && oflags+=(--nolibc)
    # argv rows (2026-09-01 S-basket item 7): the same --args string goes
    # to both sides (oracle backend/driver/main.ml:512-514; Lean driver
    # Main.lean --args). Empty string = no flag (the historical argv).
    [[ -n "$xargs" ]] && oflags+=(--args "$xargs")
    ( "${CAPPED_TEST[@]}" timeout "${TIMEOUT_SECS}s" \
        opam exec --switch="$PROJECT_ROOT" -- \
        "$CERBERUS_BIN" --runtime="$RUNTIME_DIR" "${oflags[@]}" "$c" \
        > "$OUTPUT_DIR/$name.o" 2>"$OUTPUT_DIR/$name.oerr" ) || orc=$?
    local otok; otok="$(verdict "$OUTPUT_DIR/$name.o" "$orc" "$OUTPUT_DIR/$name.oerr")"
    # cabs-json (no --nolibc; the cpp side is identical between sides)
    ( "${CAPPED_TEST[@]}" timeout "${TIMEOUT_SECS}s" \
        opam exec --switch="$PROJECT_ROOT" -- \
        "$CERBERUS_BIN" --runtime="$RUNTIME_DIR" --cabs-json "$c" \
        > "$OUTPUT_DIR/$name.json" 2>"$OUTPUT_DIR/$name.json.err" ) || fail "cabs-json failed for $name"
    [[ -s "$OUTPUT_DIR/$name.json" ]] || fail "empty cabs-json for $name"
    local largs=(--batch --first)
    [[ -n "$xargs" ]] && largs+=(--args "$xargs")
    [[ "$libc" -eq 1 ]] && largs+=("${LIBC_ARGS[@]}")
    ( "${CAPPED_TEST[@]}" timeout "${TIMEOUT_SECS}s" \
        env LEAN_ABORT_ON_PANIC=1 "$CERBERUS_LEAN_BIN" "${largs[@]}" \
        "$OUTPUT_DIR/$name.json" \
        > "$OUTPUT_DIR/$name.l" 2>"$OUTPUT_DIR/$name.lerr" ) || lrc=$?
    local ltok; ltok="$(verdict "$OUTPUT_DIR/$name.l" "$lrc" "$OUTPUT_DIR/$name.lerr" lean)"
    local status; status="$(classify "$otok" "$ltok")"
    # The Lean token is PART of the recorded state (F2 lane hardening):
    # on ORACLE_CRASH rows the status alone cannot see a Lean-side value
    # change (e.g. the '\?' fix moving 0 -> 63), so the baseline pins
    # status AND Lean token.
    CUR["$name"]="$status | L=$ltok"
    printf "  %-14s %-20s  O[%s] L[%s]\n" "$status" "$name" "$otok" "$ltok"
    echo "$name $status | L=$ltok" >> "$OUTPUT_DIR/baseline.new"
    # An invariant cannot be accepted or recorded as a negative-test baseline.
    [[ "$status" != INVARIANT ]] || fail "INVARIANT in $name (oracle $otok)"
}

echo ""
echo "immaculate test-first lane (arc-14 S0)"
echo "======================================"

prepare_libc() {
    local libc_jsons_out j
    local -a LIBC_JSONS
    echo "[libc]"
    libc_jsons_out=$("$PROJECT_ROOT/scripts/libc_prep.sh" --jsons "$OUTPUT_DIR/libcjson") \
        || fail "libc_prep.sh --jsons failed (pin drift or oracle missing)"
    mapfile -t LIBC_JSONS <<< "$libc_jsons_out"
    [[ ${#LIBC_JSONS[@]} -eq 12 ]] || fail "expected 12 libc metadata jsons, got ${#LIBC_JSONS[@]}"
    LIBC_ARGS=(--libc "$PROJECT_ROOT/tests/libc/libc.core")
    for j in "${LIBC_JSONS[@]}"; do LIBC_ARGS+=(--libc-tu "$j"); done
}

if $kill_only; then
    grep '^g1-ge-funptr ' "$BASELINE" > "$OUTPUT_DIR/fixture.expected" ||
        fail "cannot read g1-ge-funptr baseline"
    BASELINE="$OUTPUT_DIR/fixture.expected"
    run_c_case g1-ge-funptr "$CORPUS/nolibc/g1-ge-funptr.c" 0
elif $fixture_only; then
    # Exercise a normal verdict as well as the shared crash. The complete
    # semantic suite compares its full baseline on the ordinary path.
    run_c_case d3-s3-alignas-enum "$CORPUS/nolibc/d3-s3-alignas-enum.c" 0
    prepare_libc
    run_c_case g2-memcmp-uninit "$CORPUS/libc/g2-memcmp-uninit.c" 1
    grep -E '^(d3-s3-alignas-enum|g2-memcmp-uninit) ' "$BASELINE" > "$OUTPUT_DIR/fixture.expected" ||
        fail "cannot read fixture baseline"
    BASELINE="$OUTPUT_DIR/fixture.expected"
else
    echo "[nolibc]"
    for c in "$CORPUS"/nolibc/*.c; do
        run_c_case "$(basename "$c" .c)" "$c" 0
    done

    echo "[argv]"
    # --args differential rows (2026-09-01 S-basket item 7; probe set =
    # arc-15 S0 preliminaries probe (b), values hand-checked there). Each
    # row runs BOTH sides with --args "ab cd" — argv becomes
    # ["cmdname","ab","cd"], exercising prepare_main_args' argv object
    # initialization (generated/Driver.lean) through the CLI.
    for c in "$CORPUS"/argv/*.c; do
        run_c_case "$(basename "$c" .c)-args" "$c" 0 "ab cd"
    done

    prepare_libc
    for c in "$CORPUS"/libc/*.c; do
        run_c_case "$(basename "$c" .c)" "$c" 1
    done

    echo "[in-lean probe]"
    # G6: CoreParser symbol-hash conflation. Run the probe under lake env lean
    # from lean_frontend (root package; the probe imports only root-package
    # modules, so lake env lean is correct here — no cross-package prefix).
    # scripts/capped enforces the memory cap.
    g6_out="$(cd "$PROJECT_ROOT/lean_frontend" && \
        "$PROJECT_ROOT/scripts/capped" lake env lean --run \
        "$CORPUS/g6-hash-collision.lean")" || fail "G6 probe failed"
    g6_status="$(sed -n 's/^G6_STATUS=//p' <<<"$g6_out")"
    [[ -n "$g6_status" ]] || fail "G6 probe produced no G6_STATUS line (output: $g6_out)"
    CUR["g6-hash-collision"]="$g6_status"
    printf "  %-14s %-20s\n" "$g6_status" "g6-hash-collision"
    echo "g6-hash-collision $g6_status" >> "$OUTPUT_DIR/baseline.new"

    # Ill-typed-store kill (2026-09-01 S-basket item 5): CerbMem.storeM's
    # internal-invariant guard (impl_mem.ml:1673-1681 mirror) is
    # unreachable from typed C through either pipeline, so its pin is an
    # in-Lean probe (probe header has the reachability argument); expected
    # status KILL.
    it_out="$(cd "$PROJECT_ROOT/lean_frontend" && \
        "$PROJECT_ROOT/scripts/capped" lake env lean --run \
        "$CORPUS/illtyped-store.lean" --fuel "$CERB_TEST_FUEL")" ||
        fail "illtyped-store probe failed"
    it_status="$(sed -n 's/^ILLTYPED_STATUS=//p' <<<"$it_out")"
    [[ -n "$it_status" ]] || fail "illtyped-store probe produced no ILLTYPED_STATUS line (output: $it_out)"
    CUR["illtyped-store"]="$it_status"
    printf "  %-14s %-20s\n" "$it_status" "illtyped-store"
    echo "illtyped-store $it_status" >> "$OUTPUT_DIR/baseline.new"
fi

echo ""
if $RECORD_BASELINE; then
    sort "$OUTPUT_DIR/baseline.new" -o "$OUTPUT_DIR/baseline.new"
    {
        echo "# arc-14 immaculate test-first lane baseline (scripts/test_immaculate.sh)."
        echo "#"
        echo "# THIS IS THE HONEST CURRENT-TREE BASELINE (recorded at S0; re-recorded"
        echo "# per fix batch with the flipped finding ids in the commit message)."
        echo "# DIFF / ORACLE_CRASH / CONFLATED rows are NOT gate failures — they are"
        echo "# the recorded wrong-answer state the remaining S1/S2 fixes will FLIP."
        echo "# The lane is fail-closed against THIS file: a fix that flips a row"
        echo "# (or a regression on a MATCH row) exits nonzero and forces a"
        echo "# deliberate, justified re-record."
        echo "#"
        echo "# Status vocabulary:"
        echo "#   MATCH        oracle and Lean agree on the semantic verdict (control rows)."
        echo "#   DIFF         both sides produced a verdict; they disagree (the target bug)."
        echo "#   ORACLE_CRASH oracle fail-closed with an uncaught exception / assert;"
        echo "#                Lean silently returned a value (Lean-side latent-wrong)."
        echo "#   CONFLATED    G6 in-Lean probe: two distinct hash-colliding identifiers"
        echo "#                intern to the SAME symbol (silent conflation)."
        echo "#"
        echo "# Finding -> row map (register: lean_frontend/docs/2026-08-21_grumpy-audit-cerberus-semantics.md; the lem-backend register is parked on tag park/reasoning-era-20260831):"
        echo "#   G1 semantics: g1-lt-null, g1-ge-funptr (relational kill-path -> value-path)"
        echo "#   G2 semantics: g2-memcpy-oob, g2-memcpy-readonly, g2-memcmp-uninit (checked-path bypass)"
        echo "#   G3 semantics: g3-realloc-non-heap (UB179c), g3-realloc-dead (UB179d) (wrong UB family)"
        echo "#   G4 semantics: g4-ffs-negative, g4-ffs-intmin (Int.toNat clamp); g4-ctz-nonzero"
        echo "#                 and g4-bswap-controls are controls (16/32 asserts unreachable from C;"
        echo "#                 bswap64 >= 2^63 IS reachable: g4-bswap64-overflow, both fail-stop, tray #12)"
        echo "#   S12 semantics: g5-escape-roundtrip (ORACLE-WRONG: Char.escaped decimal read back"
        echo "#                 as octal corrupts %c-stored char 127 -> 87; gcc & Lean = 127)"
        echo "#   G5 semantics: g5-decode-question (ORACLE-WRONG: '\\?' is a legal C11 escape = 63,"
        echo "#                 gcc agrees; upstream failwiths -> upstream-filing candidate),"
        echo "#                 g5-decode-multichar (impl-defined; oracle fail-closed is defensible)"
        echo "#   G6 semantics: g6-hash-collision (CoreParser symbol-hash conflation)"
        echo "#"
        echo "# Post-S1 state (the S0 flips are DONE — see the F1-F3 commit messages):"
        echo "#   G1/G2/G3/G4 rows and 'ab' -> MATCH (fixed in S1 F1/F2)."
        echo "#   g5-decode-question, zd-e2-ptr-string-literals, g5-escape-roundtrip, zd-r2-highbyte,"
        echo "#     zd-r2-crash-digit9, s4b-memcmp-hugesize -> MATCH since 2026-11-07: they were the"
        echo "#     ISO-fix register R1/R2/R3 pins (ORACLE_CRASH or DIFF, Lean-right: '\\?' with no"
        echo "#     arm in decode.ml, Char.escaped's decimal read back as octal by the %c store,"
        echo "#     memcmp's Z.to_int overflow — upstream-tray 10/11/13) until the fork's OCaml"
        echo "#     oracle moved to the Lean engine's line (fix/half-mirrors-oracle, contract D18,"
        echo "#     record docs/2026-11-07_half-mirrors-oracle-record.md); R1/R2/R3 RETIRED."
        echo "#   g6-hash-collision -> TRIPWIRE (CoreParser fail-stops on hash collisions, F3)."
        echo "#"
        echo "# zero-discrepancy Z1 pins (2026-09-03; charter docs/2026-09-03_zero-discrepancy-design.md"
        echo "# §4.2 rows 'Lean != oracle: D4-D7 (+ D1/D2 loc)', E2 and the R2 da_* rows; record"
        echo "# docs/2026-09-03_zero-discrepancy-Z1-record.md): the zd-* rows are the census's"
        echo "# Lean-vs-oracle reproducers, pinned at the CURRENT Lean value before each fix"
        echo "# (DIFF) and re-recorded MATCH by the fix commit that cites them. The UB token"
        echo "# is loc+stderr-inclusive since this pin commit (header), so every UB row"
        echo "# carries the oracle's <L:C--L:C> loc once Z-03 lands; zd-e2-ptr-string-literals"
        echo "# was the register-R1 ORACLE_CRASH pair until 2026-11-07 (MATCH since, R1 RETIRED)."
        echo "#"
        echo "# zero-discrepancy Z2 pins (2026-09-03; Z2 seam audit docs/2026-09-03_zero-discrepancy-Z2-audit.md"
        echo "# §4/§5, record docs/2026-09-04_zero-discrepancy-Z2-record.md): zd-z2cp01-strtod-inf (libc.core \`inf\`"
        echo "# literal), zd-z2i01-cerbty-int32-uac (IntN_t aliasing), zd-z2f01-lseek-whence (SibylFS EINVAL) — each"
        echo "# pinned at the CURRENT Lean token BEFORE its fix (DIFF) and re-recorded MATCH by the fix commit."
        echo "# zd-z2m01-* (aligned_alloc(0,·): oracle Division_by_zero at std.core:385 rem_t) are both-crash"
        echo "# MATCH | L=CRASH since 2026-10-03 (hand-edited from ORACLE_CRASH | L=UB:DUMMY(align_alloc) on the two"
        echo "# (0, 8) rows): Lean's integerRem_t/integerRem_f fail-stop on a zero divisor as zarith raises, under"
        echo "# [USER 2026-10-03] rule that the fork does not innovate relative to Cerberus upstream and falls back to loudly"
        echo "# rejecting (as unsupported, or matching upstream) (docs/2026-10-03_total-arith-and-bookkeeping-record.md; supersedes"
        echo "# the 2026-09-03 KIND-2 pending reading and the Z2 record §10.1 recommendation). Z2 probe-integration pins"
        echo "# (record §5): zd-z2-free-funptr (Z-07 re-witness, MATCH), zd-z2m03-malloc-oom-msg (MATCH — Lean runs"
        echo "# it since Z2-M-04), zd-z2fl03-nan-to-int and zd-z2f04-closedir (both-crash MATCH | L=CRASH pairs)."
        echo "#"
        echo "# total-arith sweep pins (2026-10-03, hand-inserted; docs/2026-10-03_total-arith-and-bookkeeping-record.md §2, §7):"
        echo "# zd-ta-alignas-huge-{sizeof,union-alignof,desugar} — a front-end-accepted _Alignas(2^62) read through Z.to_int"
        echo "# (impl_mem.ml:248/:267, ocaml_implementation.ml:501): oracle Z.Overflow (exit 125). ISO-fix register R7 (the R3"
        echo "# class; [USER 2026-10-03] F1 ruling agreeing with the analysis and approving the fix): Lean computes upstream's unbounded"
        echo "# answer -> ORACLE_CRASH | L=<value> (hand-re-pinned 2026-10-03 from a short-lived both-crash MATCH | L=CRASH pin);"
        echo "# zd-ta-alignas-2p61-control (2^61, inside OCaml's int range) MATCH on both."
        echo "# R7 RETIRED 2026-10-30 (the merge-base bump carried upstream's unbounded sizeof/alignof): the three"
        echo "# zd-ta-alignas-huge-* rows are MATCH since."
        echo "#"
        echo "# zero-discrepancy Z3 pins (2026-09-05; charter row Z-28 / detective RC-2, record"
        echo "# docs/2026-09-05_zero-discrepancy-Z3-record.md): zd-z28-<name> are BYTE-IDENTICAL copies of three of"
        echo "# the six tests/pnvi_testsuite STDOUT_DIFF rows (same MD5 => same oracle interleaving as the committed"
        echo "# ci_sweep rows) — the deterministic three; the other three (provenance_equality_{auto,global,global_fn}_yx)"
        echo "# have TWO executions ((p==q) true/false) and the oracle's default --mode=random (Random.self_init,"
        echo "# driver_ocaml.ml:153) picks one per run, so this single-trace lane cannot pin them (the Z3 record's"
        echo "# exhaustive pnvi spot sweep does). zd-z28-addr-layout-{a,b} are one program under two digests"
        echo "# (comment-only difference), so the program's globals land at DIFFERENT positions among the libc"
        echo "# TUs' globals on both engines. All five pinned DIFF before the fix, re-recorded MATCH by the fix commit."
        # (header drift repaired 2026-09-20, program-data parameters E-A: the two notes below lived only in the
        #  committed baseline — hand-edited after their re-records — and were LOST by the first --record-baseline of
        #  this slice; the recipe is the authority, so they are restored HERE, byte for byte)
        echo "# ISO-fix register R5 pin (2026-09-15; [USER 2026-09-15] ruling, charter"
        echo "# lean_frontend/docs/2026-09-11_codex-charter-semantics-audit-repairs.md §6; record"
        echo "# lean_frontend/docs/2026-09-11_semantics-audit-repairs-record.md §D1b): r5-hex-subnormal-double-rounding"
        echo "# is ORACLE-WRONG — the OCaml runtime's caml_float_of_hex (floats.c:355,369) rounds a >53-bit"
        echo "# hexadecimal mantissa twice when the result is subnormal (C11 §6.4.4.2#3 requires correct"
        echo "# rounding; gcc and Python agree with Lean). Recorded DIFF | L=Specified(1) (oracle Specified(0));"
        echo "# it flips to MATCH and RETIRES R5 when the OCaml runtime is fixed (tray ocaml/01, Cerberus-facing 40)."
        echo "# Finding-3 pins (2026-09-11 semantics-audit repairs D2, the byte-preserving Cabs bridge; record"
        echo "# lean_frontend/docs/2026-09-11_semantics-audit-repairs-record.md §D2): f3-raw-high-byte-{int,uchar,char-const}"
        echo "# MATERIALISE a raw source byte >= 0x80 from a string literal / character constant — both engines"
        echo "# fail-stop at the decoder (oracle decode.ml:199-200 uncaught Failure exit 125; Lean CerbDecode panic,"
        echo "# LEAN_ABORT_ON_PANIC=1 abort): recorded MATCH | L=CRASH, the both-crash pair shape. Before D2 the Lean"
        echo "# side could not even READ the cabs-json of these files (raw bytes => non-UTF-8 JSON); the bridge now"
        echo "# carries one Char per byte. f3-escaped-high-byte-uchar is the escaped control twin (MATCH Specified(195))."
        echo "#"
        echo "# program-data parameters E-A (2026-09-20; record docs/2026-09-20_program-data-parameters-EA-DA-record.md §4):"
        echo "# the seven d3-* rows are the permanent witnesses of the DESUGAR-TIME enum reads the D3 seeds cover"
        echo "# (S-3 _Alignas alignof_ty; S-4a/b/c the three redeclaration compatibility checks; S-5a _Generic overlap;"
        echo "# S-5b __builtin_types_compatible_p; S-8/S-9 sizeof of an enum-typed expression + its ctype read). The"
        echo "# standing corpora exercise NONE of the nine seed sites; before the seeds every one of these crashed on the"
        echo "# Lean side with the lookupEnum failwithI (the desugar entry's enum map is EMPTY) while the oracle ran them."
        echo "# Recorded MATCH by the seed commit. The d3-s7-callback-* rows (pre-merge audit E1, 2026-09-20; record §10): the"
        echo "# GNU \`typeof(({ … }))\` statement-expression witnesses of the S-7 typing site — the record's earlier claim that S-7"
        echo "# has no oracle-accepted witness was WRONG (the parser recognises \`typeof\`, not \`__typeof__\`); before the E1 fix the"
        echo "# seeded typer was handed a block-typing CALLBACK built outside the seed, so every one of them crashed on Lean"
        echo "# (lookupEnum failwithI) while the oracle ran them. Only S-1 (a cast inside an integer constant expression) has no"
        echo "# oracle-accepted witness (the oracle rejects casts there)."
        cat "$OUTPUT_DIR/baseline.new"
    } > "$BASELINE"
    echo "BASELINE RECORDED: $BASELINE"
    exit 0
fi

# --- fail-closed compare against the committed baseline ---
rc=0
declare -A BASE=()
while read -r name rest; do
    [[ -z "$name" || "$name" == \#* ]] && continue
    BASE["$name"]="$rest"
done < "$BASELINE"

for name in "${!CUR[@]}"; do
    exp="${BASE[$name]:-<absent>}"
    got="${CUR[$name]}"
    if [[ "$exp" != "$got" ]]; then
        echo "DEVIATION: $name expected [$exp] got [$got]" >&2
        rc=1
    fi
done
for name in "${!BASE[@]}"; do
    [[ -z "${CUR[$name]:-}" ]] && { echo "MISSING: $name in baseline but not run" >&2; rc=1; }
done

if [[ $rc -eq 0 ]] && $kill_only; then
    echo "g1-ge-funptr fixture matches the committed baseline"
elif [[ $rc -eq 0 ]] && $fixture_only; then
    echo "OK: both immaculate fixtures match the committed baseline"
elif [[ $rc -eq 0 ]]; then
    echo "OK: lane matches the committed baseline (MATCH except the ISO-fix register pin R5 r5-hex-subnormal-double-rounding DIFF — VALIDATION.md 'ISO-fix register'; the R1/R2/R3 pins g5-decode-question, zd-e2-ptr-string-literals, g5-escape-roundtrip, zd-r2-highbyte, zd-r2-crash-digit9, s4b-memcmp-hugesize are MATCH since 2026-11-07 (retired, trays 10/11/13 fixed in the fork) and the R7 pins zd-ta-alignas-huge-{sizeof,union-alignof,desugar} MATCH since 2026-10-30 (retired) — and the in-Lean probes g6 TRIPWIRE / illtyped-store KILL)."
else
    echo "" >&2
    echo "A deviation means either a regression OR a fix flipped a row." >&2
    echo "If a fix legitimately flipped a row to MATCH, re-record deliberately:" >&2
    echo "  ./scripts/test_immaculate.sh --record-baseline   (in its own commit, with justification)" >&2
fi
exit $rc
