#!/usr/bin/env bash
# Contract D13, tray 61. The shared elaborator expands E1 op= E2 to
# E1 = E1 op E2. Reject side effects in E1, unstable address inputs and
# calls that can interrupt the update. See the 2026-10-29 and 2026-12-22
# compound-assignment refusal records in lean_frontend/docs.
#
# Pin the entire diagnostic including the operator location. OCaml must
# raise Failure (125), Lean must panic and abort (134). Require unchanged
# verdicts on controls, including genuine unsequenced conflicts.
#
# No arguments runs the default convention. --inner uses inner_arg_temps.
# --selftest plants five bad engine pairs (fabricated answers, a Lean-only
# answer, unconditional refusal, missing abort, different wording), checks
# their failure counts and runs the real pair under both conventions.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
REAL_BIN="$ROOT/lean_frontend/.lake/build/bin/cerberus-lean"
BIN="${CERB_LEAN_BIN_OVERRIDE:-$REAL_BIN}"
REAL_ORACLE="$ROOT/_build/default/backend/driver/main.exe"
ORACLE="${CERB_ORACLE_BIN_OVERRIDE:-$REAL_ORACLE}"
PREFIX="$ROOT/_build/install/default"
NAME=check_compound_assignment_refusal
switch=()
case "$#" in
    0) ;;
    1) case "$1" in
           --selftest) ;;
           --inner) switch=(--switches=inner_arg_temps) ;;
           *) echo "$NAME: unknown option $1" >&2; exit 2 ;;
       esac ;;
    *) echo "usage: $NAME [--selftest | --inner]" >&2; exit 2 ;;
esac
HEAD='Translation.translate_expression: refused - compound assignment whose left operand contains a side effect'
TAIL=" (an increment or decrement, an assignment, a function call, a comma, a va_arg, a statement expression or a compound literal anywhere inside the lvalue; C17 6.5.16#3 sequences the update after both value computations and 6.5.16.2#3 evaluates the lvalue E1 only once); upstream elaborates E1 op= E2 as E1 = E1 op E2 with E1 elaborated twice, under its own 'TODO: this elaboration is wrong because it duplicates any side-effect in E1' (translation.lem b9aeedcb4 :2506), so the lvalue's side effect runs twice (a call in the lvalue is called twice, a wrong value) or a false UB035_unsequenced_race is reported (the ++/--/comma forms) - the fork refuses rather than decides (survey cluster B, tray 61, 2026-10-29)"
# the oracle's Cerb_debug.error prefixes the text (the uncaught exception is Failure("internal error: <text>"))
OPREFIX='internal error: '
GAP_ORACLE='feature not yet supported: bit-fields'
GAP_LEAN='Error {msg: "desugaring failed at '
# Expected operator locations. A suffix selects the additional D13 diagnostic.
WITNESS_LOCS='w_ca02_idx_postinc.c=1:53 w_ca03_ptr_postinc.c=1:54 w_ca04_call_lvalue.c=2:22 w_ca05_shift_postinc.c=1:54 w_ca06_member_postinc.c=1:81 w_cb02_lhs_call_index.c=2:43 w_cb03_predec.c=1:54 w_cb04_ptr_deref_postinc_struct.c=1:91 w_cb08_comma_lhs.c=1:62 w_preincr_subeq.c=1:53 w_call_two_deep_muleq.c=2:59 w_comma_member_subscript_diveq.c=2:53 w_compound_literal_modeq.c=1:44 w_assign_in_cast_andeq.c=1:60 w_va_arg.c=2:95 w_postincr_xoreq.c=1:49 w_postincr_shreq.c=1:49 w_generic_controlling.c=1:67
w_rightindex.c=1:75/call w_rightglobal.c=1:60/call w_rightpointer.c=1:81/call
w_addr_ptr_member.c=1:113/call w_rightscalarmember.c=1:81/call w_interprocIndex.c=1:106/call
w_cycletail.c=1:113/call w_alias.c=1:87/call w_arr_nested_escape.c=1:85/call
w_arr_nested_index.c=1:95/call w_rightindirect.c=1:87/call w_siblingfixed.c=1:58/call
w_siblingconditional.c=1:74/call w_siblingprefix.c=1:58/call w_siblingargs.c=1:93/call
w_nesteddesignator.c=1:89/call w_siblingagg.c=1:62/call w_siblingaggwrite.c=1:51/peer
w_selected_generic.c=1:58/call w_volatile_subscript.c=1:58/read w_qptr.c=1:45/read
w_atomicread.c=1:54/read
w_qual_array.c=1:58/read w_qual_member_array.c=1:82/read w_qual_pointer_array.c=1:55/read
w_qual_multi.c=1:64/read w_qual_arith.c=1:64/read
w_mixed.c=1:71 w_pr58943.c=16:8/call
w_smx_csmith_4.c=75:18/call w_bufalias.c=1:64/call w_bufdirectstar.c=1:72/call w_external_read.c=1:49/call'
pinned_refusal() {
    local kv pin reason
    for kv in $WITNESS_LOCS; do
        [[ "${kv%%=*}" == "$1" ]] || continue
        pin="${kv#*=}"
        case "$pin" in
            */call) reason="a call may change its destination or an input to its address" ;;
            */peer) reason="another initializer may change an input to its address" ;;
            */read) reason="its address may use a volatile or atomic read" ;;
            */*) return 1 ;;
            *) printf '%s:%s:: %s%s' "$1" "$pin" "$HEAD" "$TAIL"; return ;;
        esac
        printf '%s:%s:: Translation.translate_expression: refused - compound assignment because %s (upstream duplicates the left operand and can split the update, C17 6.5.16.2#3, tray 61)' "$1" "${pin%/*}" "$reason"
        return
    done
    return 1
}

if [[ "${1:-}" == "--selftest" ]]; then
    mkdir -p "$ROOT/.tmp/scripts" || { echo "$NAME: FAIL — cannot create $ROOT/.tmp/scripts"; exit 1; }
    ST=$(mktemp -d "$ROOT/.tmp/scripts/$NAME.selftest.XXXXXX") || { echo "$NAME: FAIL — mktemp"; exit 1; }
    trap 'rm -rf "$ST"' EXIT
    ANSWER='Defined {value: "Specified(24)", stdout: "", stderr: "", blocked: "false"}'
    # (a) Answer every witness with the old cb-02 result. Run real controls and Cabs export.
    cat > "$ST/oracle-answer" <<EOS
#!/usr/bin/env bash
last="\${@: -1}"
if [[ " \$* " == *" --exec "* && "\$(basename "\$last")" == w_*.c ]]; then echo '$ANSWER'; exit 0; fi
exec "$REAL_ORACLE" "\$@"
EOS
    cat > "$ST/lean-answer-witnesses" <<EOS
#!/usr/bin/env bash
last="\${@: -1}"
if [[ "\$(basename "\$last")" == w_*.json ]]; then echo '$ANSWER'; exit 0; fi
exec "$REAL_BIN" "\$@"
EOS
    # (b) lean-answer: answer on every input
    printf '#!/usr/bin/env bash\necho %q\nexit 0\n' "$ANSWER" > "$ST/lean-answer"
    # (c) The stubs refuse everything. Use the same exact pin for a known
    # witness and a plausible left-operand diagnostic for every control.
    {
        printf 'WITNESS_LOCS=%q\nHEAD=%q\nTAIL=%q\n' "$WITNESS_LOCS" "$HEAD" "$TAIL" &&
        declare -f pinned_refusal
    } > "$ST/pins" || exit 1
    cat > "$ST/oracle-refuse-all" <<EOS
#!/usr/bin/env bash
if [[ " \$* " == *" --cabs-json "* ]]; then exec "$REAL_ORACLE" "\$@"; fi
source "$ST/pins" || exit 1
last="\${@: -1}"; b=\$(basename "\$last")
text=\$(pinned_refusal "\$b") || text="\$b:1:1:: \$HEAD\$TAIL"
printf 'internal error: %s\n' "\$text" >&2
echo 'cerberus: internal error, uncaught exception:' >&2
printf '          Failure("internal error: %s")\n' "\$text" >&2
exit 125
EOS
    cat > "$ST/lean-refuse-all" <<EOS
#!/usr/bin/env bash
source "$ST/pins" || exit 1
last="\${@: -1}"; b=\$(basename "\${last%.json}")
text=\$(pinned_refusal "\$b") || text="\$b:1:1:: \$HEAD\$TAIL"
printf 'PANIC at _private.LemLib.0.failwithIImpl LemLib:226:2: %s\n' "\$text" >&2
exit 134
EOS
    # (d) lean-no-abort: the real Lean's output, exit 0
    printf '#!/usr/bin/env bash\n"%s" "$@" 2>&1\nexit 0\n' "$REAL_BIN" > "$ST/lean-no-abort"
    # (e) lean-other-text: the real Lean, its refusal text altered, exit code kept
    cat > "$ST/lean-other-text" <<EOS
#!/usr/bin/env bash
out=\$("$REAL_BIN" "\$@" 2>&1); rc=\$?
printf '%s\n' "\$out" | sed "s/refused - compound assignment/declined - compound assignment/"
exit \$rc
EOS
    chmod +x "$ST"/oracle-answer "$ST"/lean-answer-witnesses "$ST"/lean-answer "$ST"/oracle-refuse-all "$ST"/lean-refuse-all "$ST"/lean-no-abort "$ST"/lean-other-text
    run_plant() {  # <label> <oracle> <lean> <expected failure count> [witness label that MUST be among the failures]...
        local label="$1" o="$2" l="$3" want="$4" got req; shift 4
        if CERB_ORACLE_BIN_OVERRIDE="$o" CERB_LEAN_BIN_OVERRIDE="$l" "$0" > "$ST/$label.out" 2>&1; then
            echo "$NAME: SELFTEST FAIL — plant '$label' PASSED the witnesses (vacuous check)"
            cat "$ST/$label.out"
            exit 1
        fi
        got=$(grep -c 'FAIL —' "$ST/$label.out")
        if [[ "$got" != "$want" ]]; then
            echo "$NAME: SELFTEST FAIL — plant '$label' caught $got failing witness(es), expected exactly $want"
            cat "$ST/$label.out"
            exit 1
        fi
        for req in "$@"; do  # the plant must fail THESE witnesses, not merely some (asm precedent, audit LOW-1)
            if ! grep -qF "FAIL — $req:" "$ST/$label.out"; then
                echo "$NAME: SELFTEST FAIL — plant '$label' did not fail the witness '$req' (the plant does not exercise it)"
                cat "$ST/$label.out"
                exit 1
            fi
        done
        echo "$NAME: selftest plant '$label' caught: $got failing witness(es) (= expected $want${*:+; incl. the required witnesses})"
    }
    # 51 refusals, 27 defined controls, 3 genuine UB controls and 1 gap.
    # The argument conflict has two UB traces and exits 0 in exhaustive mode.
    # (a) both engines fail every witness. (b) Lean fails every case.
    # (c) all controls fail. (d) all nonzero exits fail. (e) all texts fail.
    run_plant answer "$ST/oracle-answer" "$ST/lean-answer-witnesses" 102 \
        "ca-02: a postfix increment in the subscript (gcc 15; a false UB035 before)" \
        "cb-02: a call in the subscript (gcc 14; 24 before, g called twice)" \
        "a va_arg inside the lvalue" "a shift count call changes the subscript" \
        "GCC PR c/58943 would report false aborts" "B7 Csmith loses an agreement at a possible indirect write"
    run_plant lean-answer "$REAL_ORACLE" "$ST/lean-answer" 82 \
        "ca-02: a postfix increment in the subscript (gcc 15; a false UB035 before)" \
        "ca-04: a call as the lvalue (gcc 13; 23 before, g called twice)" \
        "ca-01: a plain subscript (5)" "GAP control (unchanged): cb-05, a post-increment on a bit-field member" \
        "a call in an initializer sibling"
    run_plant refuse-all "$ST/oracle-refuse-all" "$ST/lean-refuse-all" 31 \
        "ca-01: a plain subscript (5)" "cb-01: a side effect in the RIGHT operand only (11)" \
        "a volatile object as the lvalue (3)" "GAP control (unchanged): cb-05, a post-increment on a bit-field member" \
        "a function runs after its argument" "taking a buffer address keeps the index private" \
        "a volatile element as destination alone"
    run_plant lean-no-abort "$REAL_ORACLE" "$ST/lean-no-abort" 54 \
        "ca-02: a postfix increment in the subscript (gcc 15; a false UB035 before)" \
        "cb-08: a comma in the subscript (gcc 13; a false UB035 before)" \
        "GAP control (unchanged): cb-05, a post-increment on a bit-field member" \
        "a volatile index would be read twice" "an ordinary assignment remains unsequenced" \
        "a volatile array element used as an index"
    run_plant lean-other-text "$REAL_ORACLE" "$ST/lean-other-text" 51 \
        "ca-02: a postfix increment in the subscript (gcc 15; a false UB035 before)" \
        "a compound literal lvalue (%=)" "a store in another initializer changes the subscript" \
        "an atomic index would be read twice" "an indirect call may write the index" \
        "a pointer from an array of volatile pointers"
    "$0" && "$0" --inner; exit $?   # keep the EXIT trap
fi

[[ -x "$BIN" ]] || { echo "$NAME: FAIL — driver not built: $BIN"; exit 1; }
[[ -x "$ORACLE" ]] || { echo "$NAME: FAIL — oracle not built: $ORACLE"; exit 1; }
[[ -f "$PREFIX/lib/cerberus-lib/runtime/libcore/std.core" ]] || { echo "$NAME: FAIL — oracle runtime not staged under $PREFIX"; exit 1; }
mkdir -p "$ROOT/.tmp/scripts" || { echo "$NAME: FAIL — cannot create $ROOT/.tmp/scripts"; exit 1; }
W=$(mktemp -d "$ROOT/.tmp/scripts/$NAME.XXXXXX") || { echo "$NAME: FAIL — mktemp"; exit 1; }
trap 'rm -rf "$W"' EXIT
cd "$W" || { echo "$NAME: FAIL — cd $W"; exit 1; }
export NO_COLOR=1 TERM=dumb

fails=0; n=0
fail() { echo "$NAME: FAIL — $*"; fails=$((fails + 1)); }

oracle_exec() {  # <c-file> -> OOUT (stdout+stderr), ORC
    local mode=--mode=exhaustive
    # Keep the Csmith witness bounded even on a regression.
    [[ "$1" == w_smx_csmith_4.c ]] && mode=--mode=random
    OOUT=$("$ORACLE" --runtime="$PREFIX" --exec --batch "$mode" --nolibc "${switch[@]}" "$1" 2>&1); ORC=$?
}
lean_batch() {  # <json> -> LOUT (stdout+stderr), LRC
    local flags=(--batch)
    [[ "${1##*/}" == w_smx_csmith_4.c.json ]] && flags+=(--first)  # B7
    LOUT=$(env LEAN_ABORT_ON_PANIC=1 "$BIN" "${flags[@]}" --runtime="$PREFIX" "${switch[@]}" "$1" 2>&1); LRC=$?
}
cabs_ok() {  # <c-file> <json>: the export must succeed (the refusal is in the elaborator, after Cabs)
    "$ORACLE" --runtime="$PREFIX" --cabs-json "$1" > "$2" 2> "$2.err" && [[ -s "$2" ]]
}
verdict_lines() { grep -aE '^(Defined|Undefined|Error) ' | LC_ALL=C sort -u; }

witness() {  # <label> <c-file>
    local label="$1" c="$2" j="$W/$2.json" panic want
    want=$(pinned_refusal "$c") || { fail "$label: missing or invalid pin for $c"; return; }
    n=$((n + 1))
    oracle_exec "$c"
    if [[ $ORC -ne 125 || "$OOUT" != *"uncaught exception"* ||
          "$OOUT" != *"Failure(\"$OPREFIX$want\")"* ]] ||
       ! grep -aFxq -- "$OPREFIX$want" <<<"$OOUT"; then
        fail "$label: oracle: expected exit 125 + uncaught Failure(\"$OPREFIX$want\"); got rc=$ORC: ${OOUT:0:400}"
    fi
    if ! cabs_ok "$c" "$j"; then
        fail "$label: oracle --cabs-json failed: $(head -c 300 "$j.err")"; return
    fi
    lean_batch "$j"
    # Match the first panic's payload against the same whole text. An
    # unrelated panic must fail even if another line mentions the refusal.
    if [[ $LRC -ne 134 ]] || ! panic=$(grep -a -m1 '^PANIC ' <<<"$LOUT") ||
       [[ "$panic" != *": $want" ]]; then
        fail "$label: Lean: expected exit 134 (abort under LEAN_ABORT_ON_PANIC=1) + a PANIC line carrying '$want'; got rc=$LRC: ${LOUT:0:400}"
    fi
}
control() {  # <label> <c-file> <only expected verdict> [exit status]
    local label="$1" c="$2" want="$3" j="$W/$2.json" o rc="${4:-0}"
    n=$((n + 1))
    oracle_exec "$c"
    o=$(printf '%s\n' "$OOUT" | verdict_lines)
    [[ $ORC -eq $rc && "$o" == "$want" ]] || { fail "$label: oracle: expected rc=$rc [$want]; got rc=$ORC [$o]"; return; }
    cabs_ok "$c" "$j" || { fail "$label: oracle --cabs-json failed: $(head -c 300 "$j.err")"; return; }
    lean_batch "$j"
    [[ $LRC -eq $ORC && "$(printf '%s\n' "$LOUT" | verdict_lines)" == "$o" ]] \
        || fail "$label: expected Lean = oracle (rc $ORC, [$o]); got rc=$LRC: ${LOUT:0:300}"
}
gap_control() {  # <label> <c-file> <oracle text> <lean text>: both engines still REJECT as before (exit 1, their own texts)
    local label="$1" c="$2" otext="$3" ltext="$4" j="$W/$2.json"
    n=$((n + 1))
    oracle_exec "$c"
    [[ $ORC -eq 1 && "$OOUT" == *"$otext"* ]] \
        || { fail "$label: oracle: expected the pre-existing rejection (exit 1, '$otext'); got rc=$ORC: ${OOUT:0:300}"; return; }
    cabs_ok "$c" "$j" || { fail "$label: oracle --cabs-json failed: $(head -c 300 "$j.err")"; return; }
    lean_batch "$j"
    [[ $LRC -eq 1 && "$LOUT" == *"$ltext"* ]] \
        || fail "$label: Lean: expected the pre-existing rejection (exit 1, '$ltext'); got rc=$LRC: ${LOUT:0:300}"
}

# --- witnesses: the survey's side-effecting probes (tests/parity-probes/uncertainty/B-compound-assignment/, their
# texts verbatim; gcc 13's value and the engines' pre-refusal answer in the label) and this slice's own shapes.
printf 'int main(void){ int a[4]={0,0,0,0}; int i=0; a[i++] += 5; return i*10 + a[0]; }\n' > w_ca02_idx_postinc.c
printf 'int main(void){ int a[4]={0,0,0,0}; int *p = a; *p++ += 7; return (int)(p - a)*10 + a[0]; }\n' > w_ca03_ptr_postinc.c
printf 'static int n; static int a[2]; static int *g(void){ n++; return &a[0]; }\nint main(void){ *g() += 3; return n*10 + a[0]; }\n' > w_ca04_call_lvalue.c
printf 'int main(void){ unsigned u[2]={1,1}; int i=0; u[i++] <<= 2; return i*10 + (int)u[0]; }\n' > w_ca05_shift_postinc.c
printf 'struct S { int v; }; int main(void){ struct S s[2]={{1},{1}}; int i=0; s[i++].v |= 4; return i*10 + s[0].v; }\n' > w_ca06_member_postinc.c
printf 'static int n; static int g(void){ n++; return 0; }\nint main(void){ int a[2] = {0, 0}; a[g()] += 4; return n*10 + a[0]; }\n' > w_cb02_lhs_call_index.c
printf 'int main(void){ int a[2] = {0, 0}; int i = 1; a[--i] += 6; return i*10 + a[0]; }\n' > w_cb03_predec.c
printf 'struct S { int v; }; int main(void){ struct S s[2] = {{1},{2}}; struct S *p = s; (p++)->v += 5; return (int)(p - s)*10 + s[0].v; }\n' > w_cb04_ptr_deref_postinc_struct.c
printf 'static int n; int main(void){ int a[2] = {0, 0}; a[(n++, 0)] += 3; return n*10 + a[0]; }\n' > w_cb08_comma_lhs.c
printf 'int main(void){ int a[4]={0,0,0,0}; int i=0; a[++i] -= 5; return i*10 + a[1]; }   /* pre-increment (AilEcompoundAssign in the subscript) */\n' > w_preincr_subeq.c
printf 'static int n; static int g(void){ n++; return 0; }\nint main(void){ int a[2]={1,1}; int b[2]={0,0}; a[b[g()]] *= 3; return n*10 + a[0]; }   /* a call nested two levels deep */\n' > w_call_two_deep_muleq.c
printf 'struct S { int a[2]; }; static int n;\nint main(void){ struct S s = {{8,8}}; s.a[(n++, 0)] /= 2; return n*10 + s.a[0]; }   /* a comma in a member'"'"'s subscript */\n' > w_comma_member_subscript_diveq.c
printf 'int main(void){ return ((int[2]){7, 1})[0] %%= 4; }   /* a compound literal lvalue */\n' > w_compound_literal_modeq.c
printf 'int main(void){ int x = 7, *p = 0, *q = &x; *(int*)(p = q) &= 3; return x + (p == q); }   /* an assignment in a cast'"'"'s operand */\n' > w_assign_in_cast_andeq.c
printf '#include <stdarg.h>\nstatic int f(int n, ...){ va_list ap; va_start(ap, n); *va_arg(ap, int*) += 1; va_end(ap); return 0; }\nint main(void){ int x = 1; f(1, &x); return x; }   /* va_arg inside the lvalue */\n' > w_va_arg.c
printf 'int main(void){ int a[2]={5,5}; int i=0; a[i++] ^= 3; return i*10 + a[0]; }\n' > w_postincr_xoreq.c
printf 'int main(void){ int a[2]={8,8}; int i=0; a[i++] >>= 1; return i*10 + a[0]; }\n' > w_postincr_shreq.c
printf 'int main(void){ int a[2]={0,0}; int i=0; a[_Generic(i++, int: 0)] += 1; return i*10 + a[0]; }   /* the _Generic controlling expression is walked though C does not evaluate it: the over-approximation */\n' > w_generic_controlling.c
# --- controls: no side effect inside the lvalue
printf 'int main(void){ int a[4]={0,0,0,0}; int i=0; a[i] += 5; return i*10 + a[0]; }\n' > ctl_ca01_plain_subscript.c
printf 'static int n; static int g(void){ return ++n; }\nint main(void){ int x = 0; x += g(); return n*10 + x; }\n' > ctl_cb01_rhs_call_once.c
printf 'int main(void){ int a[2] = {0, 0}; int i = 0; a[i++] = 5; return i*10 + a[0]; }\n' > ctl_cb06_plain_eq_postinc.c
printf 'int main(void){ int a[2] = {0, 0}; int i = 0; a[i++]++; return i*10 + a[0]; }\n' > ctl_cb07_postinc_on_lvalue.c
printf 'int main(void){ int x = 1; int *p = &x; *p += 1; return x; }\n' > ctl_deref.c
printf 'struct S { int v; }; int main(void){ struct S s = {1}; s.v |= 4; return s.v; }\n' > ctl_member.c
printf 'int main(void){ int a[4]={1,1,1,1}; int f = 2; a[f] <<= 2; return a[2]; }\n' > ctl_subscript_variable.c
printf 'static int n; static int g(void){ n++; return 2; }\nint main(void){ int a[2]={0,0}; int i=0; a[i] += g(); return n*10 + a[0]; }   /* a side effect only in e2 */\n' > ctl_rhs_side_effect.c
printf 'int main(void){ volatile int v = 1; v += 2; return v; }   /* the volatile object itself: one load (the rvalue copy), one store */\n' > ctl_volatile_object.c
printf 'int main(void){ int a[8]={0,0,0,0,0,0,0,0}; int i=0; a[sizeof(i++)] += 1; return i*10 + a[4]; }   /* the sizeof operand does not survive typing: no refusal */\n' > ctl_sizeof_operand.c
# --- gap control: the survey's cb-05, a pre-existing rejection unchanged by this slice
printf 'struct S { unsigned bf : 3; }; int main(void){ struct S s[2] = {{1},{1}}; int i = 0; s[i++].bf += 2; return i*10 + s[0].bf; }\n' > gap_cb05_bitfield_postinc.c

# Calls, competing initializers and observable address inputs.
printf '%s\n' 'int i; long long f(void){i=1;return 1;} int main(void){int a[2]={1,3};a[i]<<=f();return a[0]*a[1];}' > w_rightindex.c
printf '%s\n' 'int x=3; long long f(void){x=2;return 1;} int main(void){x <<= f();return x;}' > w_rightglobal.c
printf '%s\n' 'int a[2]={1,3}; int *p = a; long long f(void){p=a+1;return 1;} int main(void){*p<<=f();return a[0]*a[1];}' > w_rightpointer.c
printf '%s\n' 'struct S{int x;};static struct S a,b;static struct S *p=&a;static int f(void){p=&b;return 1;}int main(void){p->x+=f();return a.x;}' > w_addr_ptr_member.c
printf '%s\n' 'struct S {int y;};struct S s={3};int f(void){s.y=2;return 1;} int main(void){s.y+=f();return s.y;}' > w_rightscalarmember.c
printf '%s\n' 'int i;static int f(void){i=1;return 1;}static int h(void){return f();} int main(void){int a[2]={1,3};a[i]+=h();return a[0]+a[1];}' > w_interprocIndex.c
printf '%s\n' 'int x=3; static int h(void){x=1;return 1;}static int f(int n){if(n>0)return f(n-1);return h();} int main(void){x+=f(1);return x;}' > w_cycletail.c
printf '%s\n' 'int i; static int f(int *q){*q=1;return 1;} int main(void){int a[2]={1,3};int j=0;a[j]+=f(&j);return a[0]+a[1];}' > w_alias.c
printf '%s\n' 'static int f(int *q){*q=2;return 1;}int main(void){int a[2][2]={{0,1},{1,2}};a[0][0]+=f(&a[0][0]);return a[0][0];}' > w_arr_nested_escape.c
printf '%s\n' 'static int i;static int f(void){i=1;return 1;}int main(void){int a[2][2]={{0,1},{1,2}};a[i][0]+=f();return a[0][0];}' > w_arr_nested_index.c
printf '%s\n' 'int i; int f(void){i=1;return 1;} int main(void){int (*fp)(void)=f;int a[2]={1,3};a[i]+=fp();return a[0]+a[1];}' > w_rightindirect.c
printf '%s\n' 'int x=3; int f(void){x=2;return 0;} int main(void){int y=(x <<= 1LL)+f();return 10*x+y;}' > w_siblingfixed.c
printf '%s\n' 'int i; int f(void){i=1;return 0;} int main(void){int a[2]={1,3};int y=(1?(a[i]+=1):0)+f();return a[0]+a[1];}' > w_siblingconditional.c
printf '%s\n' 'int x=3; int f(void){x=2;return 0;} int main(void){int y=(++x)+f();return 10*x+y;}' > w_siblingprefix.c
printf '%s\n' 'int x=3; int f(void){x=2;return 0;} int g(int a,int b){return a+b;} int main(void){int y=g(x+=1,f());return 10*x+y;}' > w_siblingargs.c
printf '%s\n' 'int x; int g(int p){return p;} int f(void){x=1;return 1;} int main(void){return (f(),g)(++x);}' > w_nesteddesignator.c
printf '%s\n' 'int x=3; int f(void){x=2;return 0;} int main(void){int r[]={x+=1,f()};return 10*x+r[0];}' > w_siblingagg.c
printf '%s\n' 'int i; int main(void){int a[2]={1,3};int r[]={a[i]+=1,i=1};return a[0]+a[1];}' > w_siblingaggwrite.c
printf '%s\n' 'int x; int f(void){x=2;return 1;} int main(void){return x+=_Generic(0,int:f(),default:1);}' > w_selected_generic.c
printf '%s\n' 'int main(void){ int a[2]={0,0}; volatile int i = 1; a[i] += 2; return a[1]; }' > w_volatile_subscript.c
printf '%s\n' 'int x;int *volatile p=&x;int main(void){ *p += 2; return x;}' > w_qptr.c
printf '%s\n' 'int main(void){int a[2]={0,0}; _Atomic(int) i=1; a[i]+=2;return a[1];}' > w_atomicread.c
printf '%s\n' 'int i;int f(void){i=1;return 1;}int main(void){int a[3]={1,2,3};a[i++]+=f();return a[0];}' > w_mixed.c
printf '%s\n' 'int f(int *p){*p=2;return 1;}int main(void){int i=0;int *p=&i;i+=f(&p[i]);return i;}' > w_bufalias.c
printf '%s\n' 'int f(int *p){*p=2;return 1;}int main(void){int a[2]={1,3};int i=0;a[i]+=f(&*(a+i));return i+a[0];}' > w_bufdirectstar.c

# Array decay loses the array's qualifiers in current typed Ail.
# Distinguish using a volatile element in the address from updating one.
printf '%s\n' 'volatile int ii[2];int main(void){int a[2]={1,2};a[ii[0]]+=1;return a[0];}' > w_qual_array.c
printf '%s\n' 'struct S{volatile int ii[2];};struct S s;int main(void){int a[2]={1,2};a[s.ii[0]]+=1;return a[0];}' > w_qual_member_array.c
printf '%s\n' 'int x=1;int *volatile pp[1]={&x};int main(void){*pp[0]+=1;return x;}' > w_qual_pointer_array.c
printf '%s\n' 'volatile int ii[2][2];int main(void){int a[2]={1,2};a[ii[0][0]]+=1;return a[0];}' > w_qual_multi.c
printf '%s\n' 'volatile int ii[2];int main(void){int a[2]={1,2};a[*((ii+1)-1)]+=1;return a[0];}' > w_qual_arith.c
printf '%s\n' 'volatile int a[2]={1,3};int main(void){a[0]+=1;return a[0];}' > ctl_qual_dest_subscript.c

# External linkage prevents relying on the local body. A known internal
# callee that reads the index leaves the update admissible.
printf '%s\n' 'int x=3; int f(void){return x;} int main(void){x+=f();return x;}' > w_external_read.c
printf '%s\n' 'int i; static int f(void){return i;} int main(void){int a[2]={1,3};a[i]+=f();return a[0];}' > ctl_internal_read.c
printf '%s\n' 'int x=3;static int f(int y){return y;}int main(void){x+=f(x++);return x;}' > ctl_arg_write.c

# Exercise the exact two corpus losses. Mirror the B7 Csmith staging
# (the shim adds a line). The PR stops before needing a linked abort.
gcc_dir="$ROOT/tests/gcc-torture/breakdown/success"
hdr="$ROOT/tests/csmith"
if ! cp "$gcc_dir/cerberus.h" "$hdr/csmith_cerberus.h" "$hdr/safe_math.h" . ||
   ! cp "$gcc_dir/pr58943.c" w_pr58943.c ||
   ! sed 's|#include "csmith.h"|#define CSMITH_MINIMAL\n#include "csmith_cerberus.h"|' \
       "$hdr/small_mix/csmith_4.c" > w_smx_csmith_4.c; then
    echo "$NAME: FAIL — staging corpus witnesses"
    exit 1
fi

# Private objects, ordering, unevaluated operands and genuine races.
printf '%s\n' 'int f(const char *msg){return msg[0];}int main(void){int x=3; x+=f("A");return x;}' > ctl_literal.c
printf '%s\n' 'int f(int *p){*p=2;return 1;}int main(void){int a[2]={1,3};int *p=a;int i=0;i+=f(&p[i]);return i+a[0];}' > ctl_buf.c
printf '%s\n' 'struct S {int a[2];}; int f(void){return 1;} int main(void){struct S s={{2,3}};s.a[1]+=f();return s.a[1];}' > ctl_arr_member.c
printf '%s\n' 'int i; static int f(void){i=1;return 1;} int main(void){int i=0;int a[2]={1,3};a[i]+=f();return a[0];}' > ctl_shadow.c
printf '%s\n' 'int x;int y;static int f(void){y+=1;return 1;}int main(void){x+=f();return x;}' > ctl_two_distinct.c
printf '%s\n' 'int x=3; static int f(int n){return n>0?f(n-1):2;} int main(void){x+=f(2);return x;}' > ctl_cyclic.c
printf '%s\n' 'int n;int f(void){n=1;return 1;}int g(int x){x+=f();return x;}int main(void){return g(2);}' > ctl_param.c
printf '%s\n' 'int x; int f(int y){x=2;return y;} int main(void){return f(++x);}' > ctl_sequencedarg.c
printf '%s\n' 'int x=3; int f(void){x=2;return 0;} int main(void){int y=(f(),(x <<= 1LL));return 10*x+y;}' > ctl_sequencedbefore.c
printf '%s\n' 'int x=3; int f(void){x=2;return 0;} int main(void){int y=((x <<= 1LL),f());return 10*x+y;}' > ctl_sequencedafter.c
printf '%s\n' 'int x;int f(void){x=1;return 1;}int main(void){return (x+=1)&&f();}' > ctl_ldynamic.c
printf '%s\n' 'int x;int f(void){x=1;return 1;}int main(void){return (x+=1)||f();}' > ctl_rdynamic.c
printf '%s\n' 'int x;int f(void){x=1;return 1;}int main(void){return (x+=1)?f():0;}' > ctl_ctest.c
printf '%s\n' 'int x; int f(void){x=2;return 1;} int main(void){return x += _Generic(0,int:1,default:f());}' > ctl_unselected.c
printf '%s\n' 'int x; int f(void){x=1;return 1;} int main(void){return sizeof (x+=f());}' > ctl_uneval.c
printf '%s\n' 'int main(void){int x=3; x+=(x=2,1);return x;}' > ctl_rightcommawrite.c
printf '%s\n' 'int main(void){int i=1;i+=i++;return i;}' > ctl_selfpost.c

witness "ca-02: a postfix increment in the subscript (gcc 15; a false UB035 before)" w_ca02_idx_postinc.c
witness "ca-03: a pointer post-increment as the lvalue (gcc 17; a false UB035 before)" w_ca03_ptr_postinc.c
witness "ca-04: a call as the lvalue (gcc 13; 23 before, g called twice)" w_ca04_call_lvalue.c
witness "ca-05: a postfix increment in the subscript, <<= (gcc 14; a false UB035 before)" w_ca05_shift_postinc.c
witness "ca-06: a post-incremented subscript of a struct member, |= (gcc 15; a false UB035 before)" w_ca06_member_postinc.c
witness "cb-02: a call in the subscript (gcc 14; 24 before, g called twice)" w_cb02_lhs_call_index.c
witness "cb-03: a pre-decrement in the subscript (gcc 6; a false UB035 before)" w_cb03_predec.c
witness "cb-04: a post-incremented pointer's member (gcc 16; a false UB035 before)" w_cb04_ptr_deref_postinc_struct.c
witness "cb-08: a comma in the subscript (gcc 13; a false UB035 before)" w_cb08_comma_lhs.c
witness "a pre-increment in the subscript (-=)" w_preincr_subeq.c
witness "a call two levels deep (*=)" w_call_two_deep_muleq.c
witness "a comma in a member's subscript (/=)" w_comma_member_subscript_diveq.c
witness "a compound literal lvalue (%=)" w_compound_literal_modeq.c
witness "an assignment in a cast's operand (&=)" w_assign_in_cast_andeq.c
witness "a va_arg inside the lvalue" w_va_arg.c
witness "a postfix increment in the subscript (^=)" w_postincr_xoreq.c
witness "a postfix increment in the subscript (>>=)" w_postincr_shreq.c
witness "a _Generic controlling expression (walked; the over-approximation)" w_generic_controlling.c
witness "a shift count call changes the subscript" w_rightindex.c
witness "a call can reset the destination of <<=" w_rightglobal.c
witness "a call changes a pointer used as the address" w_rightpointer.c
witness "a call changes the pointer to a member" w_addr_ptr_member.c
witness "a direct write to the same struct" w_rightscalarmember.c
witness "an internal helper calls an index writer" w_interprocIndex.c
witness "a recursive call followed by a writer" w_cycletail.c
witness "an internal helper writes through an escaped local index" w_alias.c
witness "a nested array element escapes to a writer" w_arr_nested_escape.c
witness "the outer index of a multidimensional array changes" w_arr_nested_index.c
witness "an indirect call may write the index" w_rightindirect.c
witness "a sibling call may interrupt a shift at a fixed address" w_siblingfixed.c
witness "a call outside a conditional reaches the selected update" w_siblingconditional.c
witness "a sibling call may interrupt a prefix increment" w_siblingprefix.c
witness "the other argument calls a writer" w_siblingargs.c
witness "a call in the function designator" w_nesteddesignator.c
witness "a call in an initializer sibling" w_siblingagg.c
witness "a store in another initializer changes the subscript" w_siblingaggwrite.c
witness "a call in a selected generic association" w_selected_generic.c
witness "a volatile index would be read twice" w_volatile_subscript.c
witness "a volatile pointer would be read twice" w_qptr.c
witness "an atomic index would be read twice" w_atomicread.c
witness "a volatile array element used as an index" w_qual_array.c
witness "a volatile array member used as an index" w_qual_member_array.c
witness "a pointer from an array of volatile pointers" w_qual_pointer_array.c
witness "a multidimensional volatile index array" w_qual_multi.c
witness "a volatile array read through pointer arithmetic" w_qual_arith.c
witness "the original left operand refusal still takes priority" w_mixed.c
witness "GCC PR c/58943 would report false aborts" w_pr58943.c
witness "B7 Csmith loses an agreement at a possible indirect write" w_smx_csmith_4.c
witness "a buffer pointer aliases its own subscript" w_bufalias.c
witness "taking the address of a subscript exposes its array" w_bufdirectstar.c
witness "a visible object and an externally linked helper" w_external_read.c
control "ca-01: a plain subscript (5)" ctl_ca01_plain_subscript.c 'Defined {value: "Specified(5)", stdout: "", stderr: "", blocked: "false"}'
control "cb-01: a side effect in the RIGHT operand only (11)" ctl_cb01_rhs_call_once.c 'Defined {value: "Specified(11)", stdout: "", stderr: "", blocked: "false"}'
control "cb-06: plain = with a post-incremented subscript (15)" ctl_cb06_plain_eq_postinc.c 'Defined {value: "Specified(15)", stdout: "", stderr: "", blocked: "false"}'
control "cb-07: ++ on the lvalue itself (11)" ctl_cb07_postinc_on_lvalue.c 'Defined {value: "Specified(11)", stdout: "", stderr: "", blocked: "false"}'
control "*p += 1 (2)" ctl_deref.c 'Defined {value: "Specified(2)", stdout: "", stderr: "", blocked: "false"}'
control "s.v |= 4 (5)" ctl_member.c 'Defined {value: "Specified(5)", stdout: "", stderr: "", blocked: "false"}'
control "a[f] <<= 2 with f a variable (4)" ctl_subscript_variable.c 'Defined {value: "Specified(4)", stdout: "", stderr: "", blocked: "false"}'
control "a side effect only in e2 (12)" ctl_rhs_side_effect.c 'Defined {value: "Specified(12)", stdout: "", stderr: "", blocked: "false"}'
control "a volatile object as the lvalue (3)" ctl_volatile_object.c 'Defined {value: "Specified(3)", stdout: "", stderr: "", blocked: "false"}'
control "a sizeof operand does not survive typing (1)" ctl_sizeof_operand.c 'Defined {value: "Specified(1)", stdout: "", stderr: "", blocked: "false"}'
control "a volatile element as destination alone" ctl_qual_dest_subscript.c 'Defined {value: "Specified(2)", stdout: "", stderr: "", blocked: "false"}'
control "a string literal alongside a private destination" ctl_literal.c 'Defined {value: "Specified(68)", stdout: "", stderr: "", blocked: "false"}'
control "taking a buffer address keeps the index private" ctl_buf.c 'Defined {value: "Specified(3)", stdout: "", stderr: "", blocked: "false"}'
control "direct access to a private struct array" ctl_arr_member.c 'Defined {value: "Specified(4)", stdout: "", stderr: "", blocked: "false"}'
control "a distinct local shadows the written global" ctl_shadow.c 'Defined {value: "Specified(2)", stdout: "", stderr: "", blocked: "false"}'
control "a helper writes an unrelated object" ctl_two_distinct.c 'Defined {value: "Specified(1)", stdout: "", stderr: "", blocked: "false"}'
control "a recursive helper has no writes" ctl_cyclic.c 'Defined {value: "Specified(5)", stdout: "", stderr: "", blocked: "false"}'
control "a private parameter survives an external call" ctl_param.c 'Defined {value: "Specified(3)", stdout: "", stderr: "", blocked: "false"}'
control "a function runs after its argument" ctl_sequencedarg.c 'Defined {value: "Specified(1)", stdout: "", stderr: "", blocked: "false"}'
control "comma sequences a call before the update" ctl_sequencedbefore.c 'Defined {value: "Specified(44)", stdout: "", stderr: "", blocked: "false"}'
control "comma sequences a call after the update" ctl_sequencedafter.c 'Defined {value: "Specified(20)", stdout: "", stderr: "", blocked: "false"}'
control "logical and sequences the call" ctl_ldynamic.c 'Defined {value: "Specified(1)", stdout: "", stderr: "", blocked: "false"}'
control "logical or short circuits" ctl_rdynamic.c 'Defined {value: "Specified(1)", stdout: "", stderr: "", blocked: "false"}'
control "the condition finishes before the selected arm" ctl_ctest.c 'Defined {value: "Specified(1)", stdout: "", stderr: "", blocked: "false"}'
control "a call in an unselected generic association" ctl_unselected.c 'Defined {value: "Specified(1)", stdout: "", stderr: "", blocked: "false"}'
control "unevaluated sizeof assignment" ctl_uneval.c 'Defined {value: "Specified(4)", stdout: "", stderr: "", blocked: "false"}'
control "an ordinary assignment remains unsequenced" ctl_rightcommawrite.c 'Undefined {ub: "UB035_unsequenced_race", stderr: "", loc: "<1:25--1:26>"}' 1
control "a postfix increment remains unsequenced" ctl_selfpost.c 'Undefined {ub: "UB035_unsequenced_race", stderr: "", loc: "<1:24--1:30>"}' 1
control "a read-only internal helper" ctl_internal_read.c 'Defined {value: "Specified(1)", stdout: "", stderr: "", blocked: "false"}'
control "a write in an argument remains unsequenced" ctl_arg_write.c 'Undefined {ub: "UB035_unsequenced_race", stderr: "", loc: "<1:29--1:38>"}' 0
gap_control "GAP control (unchanged): cb-05, a post-increment on a bit-field member" gap_cb05_bitfield_postinc.c "$GAP_ORACLE" "$GAP_LEAN"

[[ $fails -eq 0 ]] || { echo "$NAME: $fails witness failure(s) over $n cases"; exit 1; }
[[ $n -eq 82 ]] || { echo "$NAME: FAIL — expected 82 cases, got $n"; exit 1; }
echo "$NAME: OK ($n cases, ${switch[*]:-default}, 51 location-pinned refusals on both engines, 27 defined, 3 UB035, 1 unchanged bit-field rejection)"
