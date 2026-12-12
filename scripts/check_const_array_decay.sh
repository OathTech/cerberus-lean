#!/usr/bin/env bash
# check_const_array_decay.sh — row-1 witness for the qualifiers of an array lvalue reaching the pointer it
# converts to (contract D21; upstream-tray report 104; record
# lean_frontend/docs/2026-12-12_const-array-decay-record.md).
#
# C17 6.7.3#9: the qualifiers in the specification of an array type qualify its element type; 6.3.2.1#3: the
# array converts to a pointer to that element type. Upstream builds the pointer unqualified (its own TODO at
# frontend/model/ail/genTyping.lem), so `int *p = ys;` for `const int ys[2]` was accepted, a store through it was
# found only at run time (UB064) and a read not at all, and `_Generic(ys, const int *: 1, int *: 2)` answered 2.
# Since 2026-12-12 the fork carries the lvalue's qualifiers to the pointed-to type, in the shared Lem model, so
# both engines change together.
#
# Witnesses: tests/const_array_decay/*.c, pinned in expected.txt (gcc's answers in gcc.txt):
#   v_*   constraint violations gcc rejects under -std=c11 -pedantic-errors: initializer, assignment, argument,
#         return, `&ys[0]`, pointer arithmetic, conversion to `void *`, the conditional operator, direct store,
#         `++`, `+=`; block-scope, static, typedef'd, volatile and two-dimensional arrays (also through a
#         typedef'd row type); an array inside a const struct (by `.` and `->`, one- and two-dimensional); a
#         const array member; a compound literal; the address of the whole array (v_addr_whole: upstream
#         diagnosed this one already, a control of the class). Each stops at typing on both engines, with
#         upstream's existing diagnostic for a qualified pointer.
#   c_*   valid controls gcc accepts, whose answers must not move: reads, pointers to const, an explicit cast
#         (a read through it, and a store through it, which stays UB064 at run time), sizeof, comparison and
#         difference, non-const arrays, string literals, a const char array, a pointer to a const row taken
#         from a const two-dimensional array, a `const int a[2]` parameter.
#   g_*   valid programs whose answer the fix corrects: `_Generic` selects on `const int *` (and on
#         `const int (*)[2]` for a two-dimensional array).
# Both engines. Negative control: pristine.txt (pristine upstream's measured line for every moved row); the
# `pristine` plant must fail exactly those rows.
#
# Usage: check_const_array_decay.sh [--selftest]
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
args=()
for a in "$@"; do
    case "$a" in
        --selftest) args+=(--selftest "--require-plants=pristine,lean-fixed") ;;
        *) echo "check_const_array_decay: unknown argument $a" >&2; exit 2 ;;
    esac
done
exec python3 "$ROOT/scripts/discard_witness.py" "$ROOT/tests/const_array_decay" ${args[@]+"${args[@]}"}
