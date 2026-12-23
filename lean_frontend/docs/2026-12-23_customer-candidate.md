# Customer stack before the release gate

**2026-12-23 · `fix/customer-lem` on `48fc09666`.** This combines the
[initial fixes](2026-12-21_customer-backlog-record.md), the
[Core and shift corrections](2026-12-22_customer-premerge-review.md),
the [first refusal extension](2026-12-22_compound-assignment-refusal-record.md)
and the migration below. The base of the stack is `bfba90458`.
The two reviewers have completed their follow-ups. The previous green full run
was on `98a9bf22e`. The [later, interrupted run](2026-12-23_customer-gates-review.md)
and the focused checks below do not certify this stack.

[USER 2026-12-23] Finish the straightforward changes and review them
together before deciding the remaining scope and running the release
checks. Retain the December 22 policy of refusing a known problematic
case when the correct positive semantics are unclear.

## What is in this stack

| Filing | Disposition |
| --- | --- |
| 1 | Index dead allocation IDs. The lifetime proof relates membership to the previous list representation. |
| 3 | Skip event history in the CLI. Keep the library default and the separate node labels. |
| 4 | Index tag and enum lookups, skip irrelevant table traversals and bound compatibility fuel without enumerating pairs. |
| 5 | Bind local names by scope in Core library source. Keep dump recovery separate. Reject unresolved runtime bindings and unsupported source actions. |
| 7 | Distinguish killed steps for unsupported operations from fuel exhaustion in the proof model. Retain the existing runtime failure boundary. |
| 8 | Export the post-link runner and batch verdicts in `RunLinked`. [Caller obligations](2026-12-21_consumer-note-customer-backlog.md). |
| 10 and 11 | Move both generators and LemLib to `8ef02fa`. Select the enum reader for `offsetof_ival`, use one explicit tag table and inherit comparator-preserving map membership. [Migration](2026-12-23_consumer-note-lem.md). |
| 12 | Use direct key checks for visibility overlap and name selection. Preserve the staged linker and the original empty-union traversal. |
| RefinedC reports | Correct [compound shift promotion](upstream-tray/105-compound-shift-count-width.md) and [atomic value conversion](upstream-tray/106-atomic-value-conversion.md). |
| Findings from review | Refuse unstable compound updates (D13), unsupported atomic postfix operations (D23) and interfering initializers (D24). See the [contract](../CONTRACT.md). |

[AGENT 2026-12-23] Apply existing assignment conversion at scalar
initialization and atomic stores. A byte encoder cannot distinguish a
Boolean conversion from unsigned truncation. Preserve the existing
aggregate path, including the fresh-symbol order observable in the
`div`, `ldiv` and `lldiv` Core dumps. Consumers should still regenerate
scalar-literal quotations. Type checking can observe an atomic postfix
result without executing the operation. Ordinary Core updates cannot
express the required ordering for an executed atomic postfix operation.

[AGENT 2026-12-23] Check potentially interacting initializer expressions
at their typed boundary. Conservatively reject overlap, calls beside
accesses and competing observable operations. Preserve effects inside
immediately loaded arithmetic literals, looking through the synthetic
conversion of an atomic destination. This avoids assigning a new
evaluation order to the program. Unknown pointers, shared base objects,
pure calls and dead code can lead to conservative refusals. The guard
does not model every alias or provide a full volatile access trace.

## Independent review

The three review areas were Core and quotation, C shifts and sequencing,
and the earlier backlog including generated parity and coverage.
The [earlier findings](2026-12-22_customer-premerge-review.md) led to
the scope fixes and the D13 extension. Subsequent passes caught a
constant-expression path, sibling initializer interactions, observable
writes, temporary array members, lost atomic qualifiers, result typing
and the missing pointer and floating postfix boundary. The newer
negative controls reject an answer printed before an otherwise correct
failure, lost duplicate UB observations and changed diagnostic text.
The quotation checks distinguish the stored order of each empty set,
test comparator changes hidden in helpers and reject aliased output
destinations. The reviewers also checked the aggregate adjustment after
the first libc dump comparison showed renamed temporary symbols.

The [landing plan](2026-12-23_customer-gates-review.md#decision-for-the-customer-landing)
adds independent review of semantics and CLI behavior, and of gate
integrity and coverage. It does not authorize publication or a merge.

## Scope after review

- **2 and 12.** Keep bytes after an allocation dies, retain empty-union
  traversal, and keep staged dependency sorting. [Reproductions](2026-12-21_customer-backlog-open.md)
  show a device read of 42 after lifetime end, a changed key
  representative and a lost global initializer. A sparse, proven-safe
  reclamation strategy or linker repair needs a separate design.
- **3.** The [driver history change](2026-12-23_consumer-note-driver-trace.md)
  keeps the library default. CLI execution stops retaining the event
  list. This change and the gate repairs follow the reviews above.
- **4.** Defer caching layouts across requests until there is a measured
  remaining bottleneck and an agreed lifetime for the cache.
- **6 and 9.** Combined PNVI/permissive pointer arithmetic and a short
  `wchar_t` profile expand the supported configuration. Review each
  separately, including the matching OCaml behavior.
- **Tray 104.** Keep the general array-qualifier work on
  `fix/const-array-decay` pending the C17 versus C23 decision.
  D23 keeps the direct lvalue qualifiers and refuses decay when a nested
  or temporary array could expose an incorrectly qualified atomic object.
- **Release.** The [gate assessment](2026-12-23_customer-gates-review.md)
  records the failure modes, the repairs and the approved change to
  the inputs used for fault injection.

## Final pre-merge audit

Two independent reviewers examined tree `1b3f034c1`. One focused on
semantics and CLI execution, the other on coverage and release checks.
The first pass blocked landing. Both engines could agree on an incorrect
value because they shared the same translation.

[AGENT 2026-12-23] Address the reported conversion errors at the two
existing conversion points. In `translate_function_call` and
`translate_stmt`, use the source and destination value types, keeping
storage and function compatibility unchanged. The Boolean parameter now
receives 1 for 2, and an unsigned char receives 3 for 259. An out-of-range
conversion on return gives UB017 even when discarded. The four new
[regressions](upstream-tray/106-atomic-value-conversion.md) also cover
pointer arguments. Both calling conventions use the same conversion.

[AGENT 2026-12-23] Refuse decay where qualifications could be lost on
the way to an atomic subobject. Through a const view of a matrix, both
engines had accepted a store into a row. The check follows arrays and
by-value fields once per tag and stops at pointers. For temporary arrays
the intermediate representation lacks a qualifier field. Conservatively
refuse those containing atomic objects even on a read. These refusals
use a located typing error. They do not give general semantics to
qualified multidimensional arrays.

[AGENT 2026-12-23] The second pass on tree `5343f8d08` found that
`composite_pointer` retained only the first arm's qualifiers. Merge
the qualifiers on both pointed-to types. When both point to arrays
but their qualifier slots differ, refuse the expression. An outer
`_Generic` mixing the resulting pointer with `void *` could otherwise
select the C23 branch in a C17 program. The guard can exclude valid
C17 code while the representation of array qualifications is open.

[AGENT 2026-12-23] In library source, enforce the lexer spelling of
`error`, `undef`, implementation names, case pipes and array brackets
while preserving dump reading. A bare carriage return is invalid in
library source outside comments and strings. A closing angle inside
a `DUMMY` payload remains unsupported. OCaml takes the longest eligible
token, which can span two apparent expressions on one line. Lean now
checks the suffix and refuses that ambiguous token. Keeping the two
markers on separate lines is a control in the parser tests.
Refuse variadic named calls because their hidden argument is missing
from the injected call site. The trace test now exercises a two-way
step and checks the exact node labels as well as event retention.
See the [runner and gate changes](2026-12-23_customer-gates-review.md).

Repeat the axiom probes below with these declarations as well.

```lean
import GenTyping
import Translation
import CerbCall
#print axioms array_base_type
#print axioms has_atomic_subobject
#print axioms refuse_atomic_decay
#print axioms perform_decays
#print axioms call_null_type
#print axioms translate_function_call
#print axioms translate_stmt
#print axioms CerbCall.lookupSignature
#print axioms composite_pointer
#print axioms well_typed_conditional
```

### Follow-up checks

Both reviewers cleared the blockers for a full run. The semantics
reviewer also reproduced the new C cases and flagged a misleading
parser diagnostic. The coverage reviewer rechecked the fixes, the
generated changes and the registry counts. The source scanner now
reports the ambiguous `DUMMY` token before parser backtracking can
hide the reason. It also respects the longest token in
`1<<builtin_foo>>3`. The spaced form and dump mode have separate tests.

- `core-parser-test` passed all 444 cases and
  `scripts/check_runtime_resolution.sh` passed 61 witnesses.
  `scripts/check_cli_refusals.sh` passed.
- `scripts/check_compound_assignment_refusal.sh` passed with default
  settings and with `--inner`. Each run checked 77 refusals, 51 defined
  results, four UB035, two UB017 and 12 typing diagnostics.
- `SKIP_BUILD=1 scripts/test_exec.sh tests/coverage/atomic` passed with
  16 defined results and five matching UB classifications. Case 020
  expects `UB_MATCH` because the discarded return conversion still
  incurs UB017. The coverage labels agree with all 21 observations.
  `python3 scripts/test_upstream_oracle.py --with-lean --only '^coverage/atomic/'`
  found 19 registered differences and two agreements with pristine
  upstream. Lean agreed with the fork on all 21. Independently, GCC
  with `-std=c17 -pedantic-errors -Wall -Wextra -Werror` at `-O0` and
  `-O2` returned 1, 3, 10 and 111 for 017, 018, 019 and 021 respectively.
  The undefined case was excluded from the GCC comparison.
- The seven probe blocks across the records linked below checked 86
  distinct declarations. `CoreParser.renameCtype`, `refuse_atomic_decay`
  and `CerbUtils.recordTraceEvent` used no axioms. The other 83 used
  only the standard three. The same 35 modules listed under Kernel
  and trust and CLI follow-up passed `lake build --wfail` and
  `lake env leanchecker MODULE` (exit 0 each). The source, drift,
  pin, totality, purity, failure and theorem checks passed, including
  all 235 registered pure failure sites. The register still classifies
  21 as unknown and has two unresolved owners.
- SpecLab passed `lake build --wfail`. The full preflight reported
  `DUNE_CACHE=disabled`, required here for a fresh build.

## Development checks through the Lem migration

These counts predate the final two reviews and the new D23 cases.

Reproduce in a provisioned worktree with its own local opam switch,
the pinned Lem generator and both runtimes. Use the project cap for
builds and test commands. Run the scripts below from the repository root
under `opam exec --switch=. --` and Lake commands in `lean_frontend`.

- Rebuilt both preludes, the Dune driver and Lean executables.
  `lake build --wfail CerberusLean cerberus-lean core-quote-test core-parser-test run-digest-test`
  and compilation of all 26 `Unit.<stem>` modules from `test/Unit/*.lean`
  passed. Only selected executables ran. Building the fuel exemplar
  exposed two places where a proof constructed empty maps without the
  driver's comparators. The [updated proof](../test/Unit/FuelExemplar.lean)
  retains the original statement.
- `tools/check_driver_fresh.sh --check`, `tools/check_lem_sync.sh` with
  both `--check` and `--check-lean`, `tools/check_handwritten_sync.sh`,
  `scripts/check_pin_sites.sh` and `scripts/check_fork_drift.sh` passed.
  The two generators emitted the same warning texts and counts as the
  previous build (188 Lean, 116 OCaml). The migration and C changes
  affected generated OCaml modules `genTyping` and `translation`.
  The CLI follow-up also changes `driver`. These are the only generated
  OCaml differences against `48fc09666` after a fresh generation.
- `scripts/libc_prep.sh --check` initially exposed the aggregate naming
  change described above. After the fix both existing dumps and their
  192-procedure name checks passed without changing either dump pin.
  The new `--quote-libc` outputs do need new hashes. Compare them to
  `48fc09666` by checking the exact three annotation comparators, stripping
  just those wrappers and expanding every private `cq_` reference outside
  strings. Expanded source matched byte for byte for 4,508 annotations
  under the default convention and 3,575 under `inner_arg_temps`.
- `core-quote-test --fuel 1000000 --fixture` caught all four set comparator
  mutations, a hidden order change and output aliases. For the linked
  check, emit Cabs JSON for both `test/CoreQuote/inputs/linked/tu*.c`
  with the OCaml driver and use the 12 TUs from `scripts/libc_prep.sh --jsons`
  with `--quote-core`. Run `core-quote-test --fuel 1000000 --libc --module FILE --input JSON1 --input JSON2`.
  Default-convention elaboration, comparison and kernel replay all passed.
  `core-parser-test` passed 395 checks and `run-digest-test 17 65536` passed
  all six groups.

### C outcomes

- `SKIP_BUILD=1 scripts/test_exec.sh PATH` on each of `tests/coverage/atomic`,
  `tests/coverage/compound`, `tests/coverage/layout` and
  `tests/immaculate/nolibc/offsetof-union-member.c` gave 28 matching
  results and 12 matching UB classifications, with no skips. All 17
  new rows agreed between Lean and fork OCaml under both conventions.
  GCC 15.2 with `-std=c17` at `-O0` and `-O2` gave the expected process
  exit statuses on the 13 defined new rows.
- With a provisioned independent oracle, run
  `python3 scripts/test_upstream_oracle.py --build-manifest MANIFEST --cn-root CN --with-lean --only '^coverage/(atomic/|layout/layout-001-enum-offset|compound/compound-0(1[3-9]|2[0-2])-)' --out DIR`.
  Lean agreed with the fork on all 27 rows. Pristine OCaml agreed on
  seven. The other 20 matched registered differences exactly (14 atomic,
  six shift). The Lean column is a report and was checked separately.
- `scripts/check_compound_assignment_refusal.sh --selftest` caught all five
  planted engine faults. The real drivers passed 119 cases per calling convention,
  with 77 matching refusals, 36 defined controls, four UB035 cases and
  two other diagnostic controls in each run. The wider refusal still
  costs coverage on [Csmith 4](2026-12-22_compound-assignment-refusal-record.md).
  The earlier 12,054-input comparison predates D23 and D24.
- `bash scripts/test_translation_fuel.sh` detected the three dead-code
  witnesses and both constant-expression failures. All eight success
  controls passed. `python3 tests/mem-scale-probes/access_costs.py --large-tags`
  returned 42 twice for 4,000 structs (3.08 and 3.16 seconds of user CPU
  on a shared host). This is a functional control.

### Kernel and trust

The checks `check_sorry_token.sh`, `check_exec_purity.sh`,
`check_exec_totality.sh`, `check_lakefile_roots.sh`, `check_no_fuel_numerals.sh`,
`check_failure_reach.sh`, `check_theorem_axioms.sh` and
`gen_fuel_parametricity.py --check` from `scripts/` all passed. The census
found no sorry tokens in 359 files, no axiom declarations in 232 generated
files, 235 registered failure sites (two owners unresolved) and all 20
pinned fuel wrappers. No new unsafe definitions, externs, implementation
overrides or native proof procedures were found in the changes. The
[existing runtime boundaries](2026-12-21_customer-backlog-record.md#kernel-and-runtime-checks)
remain.

`lake env leanchecker MODULE` exited 0 separately for each of these 31 modules.

```text
GenTypesAux GenTyping Translation Translation_lemMeasureProofs CoreParser Main
Unit.CoreParserTest CerbTagsWf CerbCtypeMeasure CerberusImpl_lemMeasureProofs
CerbMem_lemMeasureProofs Ctype_aux_lemMeasureProofs Unit.MemoryAccessProofs
Unit.PnviArmsTest Unit.EnumDataTest Unit.ReconstructLegacyTest
Unit.RunDigestTest RunLinked CerbMem Translation_auxiliary Mini_pipeline
Mini_pipeline_auxiliary Cabs_to_ail Cabs_to_ail_auxiliary
Unit.TotalityProofTest Unit.TranslationFuelTest Unit.FuelExemplar
Core_run_aux_lemMeasureProofs CerbQuote Unit.CoreQuoteTest CerbFunMapInstances
```

`lake check --inadvisably-no-sandbox` exited 0. The default kernel
accepted the export with only `propext`, `Quot.sound` and
`Classical.choice`. The diagnostic ran with the checker sandbox disabled.
A sandboxed `lake check` outside nono is outstanding for acceptance.

From `lean_frontend`, run `../scripts/lean_probe.sh FILE` separately on
the Lean blocks from the [backlog](2026-12-21_customer-backlog-validation.md),
[correctness](2026-12-22_customer-correctness-validation.md),
[review](2026-12-22_customer-premerge-review.md) and
[refusal](2026-12-22_compound-assignment-refusal-record.md) records and
the two below. The initial 69 declarations used subsets of `propext`,
`Classical.choice` and `Quot.sound`. Rechecking LemLib's
`LemLibPmapLaws.lean` reported no axioms for `Fmap.fmapMember_eq_isSome`.

```lean
import Core_run_aux_lemMeasureProofs
import Translation
import GenTyping
import CerbQuote
import Main

#print axioms Core_run_aux_lemMeasureProofs.add_to_sb_measure_sufficient
#print axioms Core_run_aux_lemMeasureProofs.add_to_asw_measure_sufficient
#print axioms Core_run_aux_lemMeasureProofs.convert_pexpr_measure_sufficient
#print axioms Core_run_aux_lemMeasureProofs.convert_expr_measure_sufficient
#print axioms translate_atomic_explicit
#print axioms translate_assignment_conversion
#print axioms translate_postfix
#print axioms initializer_interference
#print axioms compound_join
#print axioms CerbMem.offsetofIval
#print axioms CerbQuote.quoteFile
#print axioms CerbQuote.moduleSource
```

```lean
import Unit.FuelExemplar

#print axioms CerbUtils.recordTraceEvent
#print axioms action_request_sequential2
#print axioms advance_step
#print axioms CerbND.driver2_wrapper_defeq
#print axioms CerbND.drive_nonmemory_steps_aux2_wrapper_defeq
#print axioms FuelExemplar.Round.loop_step_done
#print axioms FuelExemplar.Round.process_done
#print axioms FuelExemplar.Round.driver2_done
#print axioms FuelExemplar.drive_after_setup
#print axioms FuelExemplar.round_done
#print axioms FuelExemplar.exemplar_certified_shipped_forall

example {α : Type} (x : α) (xs : List α) :
    CerbUtils.recordTraceEvent x xs = x :: xs := rfl
example {α : Type} (x : α) (xs : List α) :
    @CerbUtils.recordTraceEvent CerbUtils.cliTrace α x xs = xs := rfl
```

### CLI follow-up

After clean regeneration with `DUNE_CACHE=disabled` and `dune build --force`,
both builds passed with `--wfail` (422 jobs for the frontend targets, 150
for SpecLab). The six probe files above checked 76 distinct declarations,
including seven added for the CLI. Two required no axioms and the rest used
only standard ones. Both event-list equations reduced by `rfl`.
`lake env leanchecker MODULE` exited 0 for all 35 modules, the 31
listed above plus `CerbUtils`, `Driver`, `CerbCall` and `CerbND`.
`lake check --inadvisably-no-sandbox` returned 0 again with the same
three axioms. The owner check remains outstanding. The updated source
checks passed on 361 files in the sorry scan and 234 generated files
in the axiom scan.
See the [consumer note](2026-12-23_consumer-note-driver-trace.md) for
the execution tests and memory measurement.
