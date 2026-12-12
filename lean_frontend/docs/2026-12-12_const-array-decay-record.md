# Record: the qualifiers of an array reach the pointer it converts to (contract D21, 2026-12-12)

Branch `fix/const-array-decay`. Contract D21; upstream-tray report 104; witness
`scripts/check_const_array_decay.sh` (ladder row 1); consumer notes
`2026-12-12_consumer-note-{refinedc-lean,cerberus-sl,cerberus-caesium}-const-array-decay.md`.

## 1. The defect

C17 6.7.3#9: the qualifiers in the specification of an array type qualify its element type. So `const int
ys[2]` has elements of type `const int`, and `ys` converts (6.3.2.1#3) to `const int *`. Upstream's Ail typing
built that pointer with no qualifiers (`perform_decays` in `frontend/model/ail/genTyping.lem`, under its own
`(* TODO: qualifiers?? *)`). Measured on pristine upstream `c3ff8c53f`, and the same on both of the fork's
engines before this change:

- a constraint violation was accepted: `int *p = ys;`, `p = &ys[0]`, `g(ys)` for an `int *` parameter, `return
  ys;` from a function returning `int *`, `void *v = ys;`, and the same through a typedef, a block-scope or
  static array, a `volatile` array, a two-dimensional array, an array inside a const struct, a const array
  member and a compound literal. A later store through the pointer was found at run time (UB064) where the
  object was const, and not at all where it was not (a store through a `const struct S *` to an array member
  of a non-const object ran silently). A read was never found.
- a direct store `ys[0] = 1`, `ys[0]++`, `ys[0] += 1` was accepted at typing and found at run time (UB064).
- **a valid program got a wrong answer**: `_Generic(ys, const int *: 1, int *: 2, default: 3)` returned 2 on
  both engines (gcc: 1). This is the case that makes the defect one of the semantics and not only of its
  diagnostics.

Reported by refinedc-lean on 2026-12-11 (its front end received an ordinary store to `ys`).

## 2. The decision

[USER 2026-12-12] ruled the fix. The path to it is recorded because it bears on the standing rule that an
upstream TODO is normally left alone:

1. The agent proposed a fork fix under the "demonstrable mistake against the standard" rule.
2. The site carries an upstream TODO; the user's first ruling was a refusal, on the ground that upstream's
   TODOs usually mark cases the fork does not know enough to settle.
3. The agent worked the refusal out. Refusing every conversion of a qualified array stops the C library (its
   sources read const arrays). Refusing only the conversions that discard a qualifier needs the correct type
   computed beside upstream's, which is the fix itself kept apart from the typing it would correct, and it
   leaves `_Generic` wrong.
4. The user ruled the fix: the standard's text is unambiguous here, the change is one arm, and the refusal
   forms were worse than the thing they avoided.

This is an override of the first kind of fork-ahead delta (the fork's own fix, filed in the tray). It is not a
precedent for settling upstream TODOs in general.

## 3. The change

One hunk, `frontend/model/ail/genTyping.lem`, the array arm of `perform_decays`: the pointer type that
`AAux.array_coercion` returns is rebuilt with the lvalue's qualifiers `qs` on the pointed-to type. Upstream's
TODO and its debug warning stay in place above it. The model is shared Lem, so the oracle and the Lean port
change together; nothing hand-written changed on either side.

A nested array needs nothing more: for `const int zs[2][2]`, `zs` converts to a pointer whose pointed-to type
is the const-qualified row, and `zs[0]` is an lvalue with those qualifiers, which converts in turn. Upstream's
compatibility check already treats that pointer as `const int (*)[2]` (the controls `c_2d_ptr_const`,
`c_typedef_2d` and `g_struct_2d` pin it).

Sites inspected and left alone, because none of them has the lvalue's qualifiers in hand or none is live for
an lvalue: `array_coercion`, `lvalue_coercion` and `rvalue_coercion` in `ailTypesAux.lem`; the `GenArray` arm
of `genTypesAux.lem`; the unused `array_decay` and the rvalue-array arm in `genTyping.lem`; the four uses in
`translation.lem` and `translation_aux.lem`, which read the type the typing pass assigned.

No proof changed: no tracked Lean file moves (`git diff --stat` over `lean_frontend/` excluding `docs/` is
empty), so the kernel-replay gate has nothing new to replay. The axiom censuses of row 1 ran with the ladder.

## 4. The witness

`scripts/check_const_array_decay.sh --selftest`, in `scripts/test_unit.sh` (row 1). 54 programs under
`tests/const_array_decay/`, both engines, through `scripts/discard_witness.py`:

| Class | Programs | Pinned |
|---|---|---|
| `v_*` constraint violations (gcc rejects each) | 27 | both engines stop at typing with upstream's existing diagnostic for a qualified pointer |
| `c_*` valid controls (gcc accepts each) | 22 | the verdict, equal to gcc's exit status; one is UB064 (a store through an explicit cast) |
| `g_*` valid programs whose answer is corrected | 5 | the verdict, equal to gcc's exit status |

`gcc.txt` holds gcc 15.2's answers (`-std=c11 -pedantic-errors`, without `-w`), 0 mismatches against the pins.
`pristine.txt` is the negative control: pristine upstream's line on the 31 rows that moved (26 of the 27
violations, `v_addr_whole` being diagnosed by upstream already and kept as a control of the class, and the
five `g_*`). The `pristine` plant fails exactly those 31 rows; the `lean-fixed` plant fails all 54.

The elaborated Core (`--pp=core`, the oracle before and after the change) is byte-identical on the 22
controls and differs on the five `g_*` programs, which select a different association.

Nine of the programs (the typedef'd row type, the pointer to a const row, the two-dimensional array inside a
const struct, a `const int a[2]` parameter, a program mixing comparison, difference, `?:` and `_Generic`) were
added after the first full run, from probes of where the one-arm fix might not reach. All behaved as the
standard says. Two shapes could not be probed: a two-dimensional array member with a nested brace initializer
stops both engines before typing (tray 08, unchanged by this slice), and `int a[const 2]` as a parameter is
refused by the desugarer (unchanged).

## 5. What else moved

Every tracked `tests/**/*.c` (8,204 files) was typed by the oracle before and after the change (`--nolibc
--pp=core`, exit status). Besides the new witnesses, **two programs move**, both from accepted to rejected:
`tests/ci/0296-global_const_array.undef.c` and its copy under `tests/cheri-ci/`. They are upstream's test of
a direct store to an element of a const array (`ys[0] = 1; // but this is UB`), which expects the run-time
UB064. Both engines now reject the store at typing (6.5.16#2, "expression is not assignable"). Dispositions:

- `scripts/exec_ci_baseline.txt` (a reporting scoreboard, Tier C): the row is re-recorded `UB_MATCH` →
  `CERB_SKIP` with a dated note in the file's header. The engines' agreement on the rejection is pinned by
  the witness (`v_direct_store`, the same shape), not by that lane.
- `tests/ci_sweep/results/*.tsv` and `tests/parity-probes/sweep-2026-08-30/*.tsv` are dated snapshots and are
  not rewritten; their 0296 rows are stale from this commit on.
- The pristine-oracle instrument: `tests/ci` is one of its reporting corpora (`--corpus ci`), not part of Tier
  B row 10, so the ladder does not see the file. Run on it alone, the instrument reported an unregistered
  difference; the case is now a row of `scripts/upstream_oracle_differences.json` (class `shared-model-fix`,
  both sides' signatures, citing this record and tray 104) and the same run reports `reviewed_difference`.
- The file keeps upstream's `.undef.c` name, and its copy under `tests/cheri-ci/` is in no lane's baseline.

The sweep is of typing without the C library. With the library, the evidence is the ladder (the libc lanes,
the csmith corpus, the external corpora): green.

## 6. Where the claim stops

- The qualifiers are carried, all of them (`const`, `volatile`, `restrict`); what a `volatile` access means is
  untouched.
- Tray 93 (a store to a const compound literal, parameter or struct member is not detected at run time) is
  unchanged. A constraint violation of the kinds above is now caught at typing wherever the array's type says
  const; the run-time check is as before.
- C23's change to array qualification (an array and its element type are identically qualified) is not
  modelled; C17's reading is.
- The witness is 54 programs. The repository's other corpora show that nothing else in them moved; they do not
  show that every use of a qualified array in every program types as the standard says.

## 7. Gates

Recorded in the landing note for this branch: the full ladder on the exact commit, the fork-drift re-pin
(`[source-content]` `genTyping.lem`, `[expected-semantic]` `genTyping.ml`, single-row edits with a dated NOTE),
the pre-merge review and its dispositions.
