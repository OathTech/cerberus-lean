# Customer backlog pre-merge review

2026-12-22 · `fix/customer-correctness` from `bfba90458`

[USER 2026-12-22] Approved three independent reviews of the five
commits ending at `cf8d89b07`, covering the Core reader, compound
shifts and the earlier backlog work. The reviewers also checked
follow-up changes. Review and validation do not authorize a merge or
publication.

## Core library scope

[AGENT 2026-12-22] Use OCaml source semantics for the two runtime
inputs. Keep the special cases needed to recover printed libc Core
in the dump reader. Retain the public single-file parser for inspection.
For execution, resolve the standard library against all its declarations
and the implementation against the standard library plus its own aggregate
declarations. The two readers share the existing location walk. This
checks names in untaken branches too.

The original fix gave locals distinct identities, but several uses still
resolved to the wrong symbol. The following comparisons use copies of the
installed library. No wrong answer in the shipped library was demonstrated.
The inputs and expected results are in
[`check_runtime_resolution.sh`](../../scripts/check_runtime_resolution.sh).

| Failure in a staged library | Observation before correction | Resolution |
|---|---|---|
| A local shadows a tag inside a quoted type | OCaml 42, Lean 17 | Resolve nested struct and union tags in lexical scope. Follow OCaml's lookup for aggregate expressions, member shifts and calls. Keep member identifiers separate. |
| A continuation after a semicolon is outdented past a shadowing let | OCaml 17, Lean 42 | Ignore layout in source. Explicit grouping ends the scope and gives 42 on both. |
| The else branch of a pure conditional contains a product | OCaml 18, Lean 35 | Parse the full branch according to the source grammar. |
| A type has two leading `const` tokens and two pointer stars | OCaml 42, Lean 17 | Consume each qualifier at its own pointer level. Distinguish source parameter lists `()` and `(void)`. |
| An integer is immediately followed by `else` or `end` | OCaml 17, Lean aborted converting `17e` to a float | Match only decimal digits for a source integer. Exponents belong to printed floats and require digits. |
| An implementation uses an aggregate declared later or colliding with an import | Missed name or missed duplicate | Register aggregate names before reading bodies. Check duplicate and imported names. |
| Two definitions use different names for the same implementation constant | `bits_in_byte` then `Characters.bits_in_byte` gave OCaml 8, Lean 17 | Compare resolved keys. The first definition wins. The same rule holds for duplicate ailnames. Preserve insertion order on unique inputs. |

A literal `Cfunction` in source is OCaml's null placeholder. A printed one
represents a function pointer. Printer spellings of constructors and floats
can be ordinary source identifiers. Only the exact arithmetic keywords
are reserved. Check constructor arities, list annotations, binder keywords
and supported type spellings in source. The source lexer has no pure
memory-operation token. Effectful memory operations use a separate
production. The [consumer note](2026-12-21_consumer-note-core-library-scopes.md)
gives the API and quotation consequences.

The runtime reader rejects unresolved names and labels, including paired
`save` and `run`. OCaml registers labels for general files but skips that
step in `symbolify_std`. It also [loses the address](upstream-tray/35-pp-core-grammar-mismatches.md)
of a source `seq_rmw` or `seq_rmw_with_forward`. Lean refuses those runtime
actions even in untaken arms. This is a conservative refusal. Inspection
can still read the action. The scope change neither validates arbitrary
Core nor recovers information discarded by the dump printer.

## Compound assignment

The [D22 arithmetic correction](2026-12-21_compound-shifts-record.md)
passed the review of promotion, assignment conversion, the two generated
implementations, the ten new cases and the six registered differences from
pristine. Review exposed two additional wrong answers shared with pristine.

- A call changing a subscript can cause a load from one element and a
  store to another. In `a[i] <<= f()` the product should always be 6.
  All three drivers also produced 2 and 18.
- Even at a fixed address, `(x <<= 1LL) + f()` can interleave the call
  with the update. A test allowing 44 and 26 also returned 66.

Both defects can cause false division-by-zero verdicts. The same issue
occurs with `>>=` and `+=`. [Tray 61](upstream-tray/61-compound-assignment-duplicates-left-operand.md#when-the-right-operand-changes-the-address)
gives the programs, the C clauses, controls, command and derived counts.

[AGENT 2026-12-22] Keep these findings visible in the contract and draft
report. Leave D13's existing refusal unchanged in this candidate. It
does not catch either case. Binding an address once alone leaves the
second case. A separate repair would have to preserve both allowed
orderings relative to a call. The drift hashes for this review reflect
the corrected volatile-read comment in the shared model.

## Earlier backlog

The [migration note](2026-12-21_consumer-note-customer-backlog.md) now
distinguishes the allocation record erased on kill from retained bytes and
the dead ID. It explains which input checks belong to callers of
`runLinked`. The test executable exercises all six direct-call refusals
in child processes and checks that a valid configuration reaches the
empty-program startup error. The first draft failed the fuel policy.
The harness now supplies both fuel and the valid address-space top.
The lookup, nested-type cost and explicit refusal comments were corrected.

## How to repeat

Use a built checkout, its local opam switch and a fresh project scratch
directory. The focused checks below are part of Tier A row 1.

```sh
export LEAN_ABORT_ON_PANIC=1
(cd lean_frontend && ../scripts/capped lake build core-parser-test run-digest-test &&
  ../scripts/capped .lake/build/bin/core-parser-test &&
  ../scripts/capped .lake/build/bin/run-digest-test 17 65536)
scripts/capped opam exec --switch=. -- scripts/check_runtime_resolution.sh --selftest
scripts/capped opam exec --switch=. -- scripts/check_no_fuel_numerals.sh
```

To repeat the driver comparisons under the other convention, use the
[staged runtime recipe](2026-12-21_customer-backlog-open.md#1-scope-in-the-core-reader-5)
and each replacement from the runtime script. Apply the replacement in
`std_inner_arg_temps.core` instead of `std.core` and pass
`--switches=inner_arg_temps` to both drivers at execution.

Derived focused counts on the reviewed changes were 395 passing parser
checks and 61 runtime witnesses, including 22 successful comparisons and
four source refusals. Both broken driver controls failed as intended.
An initial Tier A run was stopped during A1 when the numeric lexer
problem surfaced. That incomplete run provides no landing evidence.

On the corrected sources, from `lean_frontend`, run
`../scripts/capped lake env leanchecker MODULE` for each of
`CoreParser`, `Main`, `RunLinked`, `CerbMem`, `CerbCtypeMeasure`,
`CerbTagsWf`, `Unit.CoreParserTest` and `Unit.RunDigestTest`.
All eight replays exited 0 in the focused check. No new proof of parser
correctness is claimed. The parser still has 111 partial definitions.
The general traversal `mapCtypeTagsM` replaces the recursion in
`renameCtype`.

## Validation after review

[AGENT 2026-12-22] The [earlier validation](2026-12-22_customer-correctness-validation.md)
predates a change to the parsed ladder table and the review corrections.
I reran the [full recipe](2026-12-22_customer-correctness-validation.md#repeating-the-checks)
on clean commit `98a9bf22eb4148b9ba9015134e0b80c71babfb4c`.
The staged fast run passed 20/20. The full run on December 22,
07:16–10:14 UTC, passed all 48 commands, 20 in Tier A and 28 in Tier B.
I checked the command catalogue, exits, cleanup, source and artifact
inventories and log hashes. After rederivation, the hashes of all 232
generated Lean files and 86 generated OCaml files matched the fast run.
No freshness, drift or engine override was used. Lem's existing 188 Lean
and 116 OCaml warning lines were unchanged.

Derived results and limitations follow.

- A1 passed all 21 suites, including the focused counts above. The
  scan covered 357 files with no `sorry` tokens. The axiom census
  found zero axiom declarations. The [runtime trust boundaries](2026-12-21_customer-backlog-record.md#kernel-and-runtime-checks)
  in LemLib and CerberusFresh, the test-only unsafe entry point and
  the partial parser remain. The changes add no unsafe declarations,
  externs, implementation overrides or native proof procedures.
- A3 had 225 value matches and 42 UB matches, 18 skips and two expected
  unsupported failures. Both fork engines agreed on all ten D22 cases.
- A15 passed its baseline check, with **eight resource failures**.
  Both engines in both conventions hit the 4 GiB limit and exited 137
  for `p07_list_sum` and `p08_list_reverse`. In a [separate replay](2026-12-22_customer-correctness-validation.md#resource-failures)
  with 16 GiB and 180 seconds all eight exited 0 in 23.0–26.5 seconds.
  Both engines gave two ordered results for sum and one for reversal,
  each `Specified(0)` with empty streams and no blocking. The original
  limits and baseline stand.
- B7 found 1,927 GCC agreements, 16 previously classified exceptions,
  90 skips and zero regressions. Five baseline timeouts gave agreements
  this time. The [impact study](2026-12-22_compound-assignment-options.md)
  uses these current outcomes.
- The separate Tier B three-engine report and B10.1 agreed on all
  1,012 pristine and fork OCaml statuses, stdout hashes and projected
  diagnostics. There were 936 semantic agreements, 49 registered
  differences, 25 matching failures and two interface agreements.
  Pristine timed out on `coverage/alignas/alignas-001-self-char.c`
  and `multi_tu_tray/node`. The reporting-only Lean comparison retained
  953 agreements, 41 differences, 16 pairs of undecodable observations
  and two inapplicable interface tests. No classification or status
  changed since `cf8d89b07`.

From `lean_frontend`, `../scripts/capped lake env leanchecker MODULE`
exited 0 for each of the following 19 modules.

- `GenTypesAux`, `GenTyping`, `Translation`, `Translation_lemMeasureProofs`
- `CoreParser`, `Main`, `Unit.CoreParserTest`, `RunLinked`, `CerbMem`
- `CerbTagsWf`, `CerbCtypeMeasure`, `CerberusImpl_lemMeasureProofs`,
  `CerbMem_lemMeasureProofs`, `Ctype_aux_lemMeasureProofs`
- `Unit.MemoryAccessProofs`, `Unit.PnviArmsTest`, `Unit.EnumDataTest`,
  `Unit.ReconstructLegacyTest`, `Unit.RunDigestTest`

I repeated the [22 backlog checks](2026-12-21_customer-backlog-validation.md#proof-checks-and-scope)
and the [ten Core and shift checks](2026-12-22_customer-correctness-validation.md#kernel-and-trust-checks)
and ran the following through `scripts/lean_probe.sh`. All 38 used
only subsets of `propext`, `Classical.choice` and `Quot.sound`.

```lean
import Main
import RunLinked
#print axioms CoreParser.parseStdFile
#print axioms CoreParser.parseImplFile
#print axioms CoreParser.renameCtype
#print axioms loadCoreImpl
#print axioms loadCoreStdlib
#print axioms runLinked
```

The diagnostic `../scripts/capped lake check --inadvisably-no-sandbox`
exited 0 with the same three axioms. The owner still needs to run
`../scripts/capped lake check` outside nono in `lean_frontend`.
The [proposal](2026-12-22_compound-assignment-options.md) discusses
the outstanding compound assignment cases. This validation covers the
reviewed implementation with its existing D13 guard.
