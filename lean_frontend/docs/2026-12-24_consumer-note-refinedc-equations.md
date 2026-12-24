# RefinedC simulation equations

[USER 2026-12-24] Address the type equations and empty global ordering
together. An open-function proof needs the former at the first integer
load. Starting the driver adds the latter obligation.

## Using the equations

[AGENT 2026-12-24] Use definitional equality in the generated model.
`import Translation` suffices for both requests. Add `import Core_run_aux`
for the converted file. The [regression proofs](../test/Unit/TranslationEquationsTest.lean)
show all the quantifiers. A consumer need not import the tests.

* `interpret_genType` on `GenBasic` preserves the caller's location.
  `interpret_genIntegerType` on `Concrete`, `Promote` and `Usual` exposes
  the return or ordered binds, including the actual promotion and usual
  arithmetic functions. All four equations hold by `rfl` with variable
  subexpressions, tables, location, implementation and profile.
  `signed_add` applies the two induction hypotheses under promotion.
* `topo_order acc (empty_dep []) graph = acc` and
  `@merge_globs a b [] [] [] = []` hold by `rfl`. The latter uses
  arbitrary annotation types. `no_globals` starts with an empty list of
  global objects from `translate_program` and proves that
  `(convert_file (translate …).1).globs = []`. This allows a nonempty
  function table. `empty_start` also checks the default input directly.

After importing `CaesiumSimulation.Ail.Types` and
`CaesiumSimulation.Ail.Cold`, the simulation can discharge its two
premises inside `CaesiumSimulation.Ail` with

```lean
theorem types : TypeEquations :=
  ⟨fun _ _ _ => rfl, fun _ _ _ => rfl, fun _ _ _ => rfl, fun _ _ _ _ => rfl⟩

theorem order : EmptyOrder := rfl
```

Then `types.resolves e` supplies the resolution premise for any tree in
that grammar. The other startup premises, including fuel and runtime
conditions, still apply.

## Implementation and scope

The Lean termination declarations in
[genTypesAux.lem](../../frontend/model/ail/genTypesAux.lem) let Lean
check structural recursion on the original inputs. The OCaml output for
this module is unchanged. The [linker](../../frontend/model/core_linking.lem)
exposes the existing ready-set check before the partial worker. An empty
ready set returns the accumulator even if the remaining graph is nonempty.
A nonempty set enters the original loop with all three inputs unchanged.
The first iteration repeats the emptiness test. Selection, accumulation,
cycle behavior and tentative-definition filtering are unchanged.
There is no general termination result for the nonempty sort. The
[fork manifest](../../scripts/fork_drift_manifest.txt) records the two
new Lem source hashes and the normalized OCaml linker diff.

The definition of `inject_type`, the elaboration digest, quotation and
CLI fuel handling are outside these changes.

## Moving the simulation pin

The simulation snapshot `a846e774fa85` uses Cerberus `3d07098b8215`
and Lem `2220010bc25f`. The [Lem migration](2026-12-23_consumer-note-lem.md)
also applies. In an isolated copy, the unmodified import closure for
`Ail.Types` and `Ail.Cold` first failed in the same three modules on
`61efcbad9` and on this branch.

* `Allocation` needs tree-set insertion for retired allocations.
* `Procedure` needs the initial environment's symbol order. Preserve
  comparators for empty worklists, continuations and elaboration tables
  too. Use `empty_annotation` for converted loads and jumps.
* `Ail.Fold` can use the map's stored bindings directly. For union,
  `LemLib.compatibleOrders_iff` in `LemLibCollectionLaws` discharges the
  runtime check for ordered inputs using the same comparison.
  Use `CerbUtils.matchingKeys` for the single-function lookup in
  `Ail.Signature`.

## Proof migration in isolation

[AGENT 2026-12-24] A separate RefinedC compatibility patch exercises
both equations in the one-return grammar. It leaves the RefinedC
pins unchanged. Three details matter for using the equations.

* Keep the orders on the desugarer's empty typedef, loop and CN maps
  and on a static function's empty external-name table. Reconstruct
  the original typed input exactly. Initialize the Caesium+ enum
  table as `Lem_Map.fromList []` for the Hafnium category proof.
* Check `Tree.depth + 2 ≤ fuel` during recognition and carry it through
  certification to the compound-assignment scan. The outer block and
  return each consume one level before the expression. This is a
  sufficient bound for the scan on this grammar. Execution can still
  exhaust the same CLI fuel setting.
* Regenerate the runtime with the [paired Core readers](2026-12-21_consumer-note-core-library-scopes.md).
  The conversion proofs for `conv_loaded_int`, `conv_int` and
  `is_representable_integer` now use seven distinct local symbols.
  Quote the linked library and implementation before `convert_file`.
  Both tables from each of the five frontend runs below gave the same
  quotation. The standalone producer reproduced the complete runtime
  module byte for byte.

In `CaesiumSimulation.Ail`, `cold_closed` supplies the two equations
to `cold`. `Check.Source.closed` uses them on the recognized typed
input given successful production lowering with no findings.
`Check.Source.pinned` also discharges the runtime and wrapper lookup
premises for `Pinned.libraries names`. The input, lowering and
reserved-name hypotheses still apply. This result starts at typed
input and instantiates a quoted table. It does not prove that parsing
any source file produces that table.

The handoff is separate from the Cerberus source. Apply the matching
patch to a clean RefinedC worktree.

| RefinedC snapshot | Patch | Direct check |
| --- | --- | --- |
| `a846e774fa85` | `refinedc-ail-32e853e6-v3.patch` | Identical inputs to `32e853e6e9e5` after patching |
| `32e853e6e9e5`, `decbb7f9a1a0` | `refinedc-ail-32e853e6-v3.patch` | 197 source modules each |
| `542da3092e0b` | `refinedc-ail-542da309-v4.patch` | 198 source modules |

Only `Ail.Signature` changed among the inputs on `decbb7f9a1a0`.
The later snapshot introduces `driver_killed`. The v4 patch adjusts
only `CallDriver` to supply the same empty worklist order there.
On the last three snapshots, the listed proof dependencies elaborated
with warnings as errors against this Cerberus build and the existing
RefinedC library. The 20 axiom queries included all three combined
theorems and reported only standard axioms. All 44 direct kernel
replays below exited 0 in each run.

Once dependencies are aligned, the corresponding checks from the
simulation package are

```sh
(
    cap() {
        if command -v capped >/dev/null 2>&1
        then capped "$@"
        else "$@"
        fi
    }
    cap lake build --wfail CaesiumSimulation.Ail.PinnedEquations \
        CaesiumSimulation.Flow.Roundtrip || exit 1
    for m in Activation Allocation ArgumentTable CallDriver Conversion Formals \
        Library PinnedRuntime Pop RuntimeFile \
        Procedure Read Return Wrapper.Globals Wrapper.Halt Wrapper.Install \
        Ail.Certified Ail.Cold Ail.Compound Ail.Context Ail.Continuations \
        Ail.Equations Ail.Expression Ail.Fold Ail.Frontend Ail.Input Ail.Library \
        Ail.Linked Ail.OrderedTypes Ail.PinnedEquations \
        Ail.Pipeline Ail.Recognize Ail.Refinement \
        Ail.Return Ail.Roundtrip Ail.Runtime Ail.Settings Ail.Signature \
        Ail.Translate Ail.Types Ail.Unit Flow.Language Flow.Recognize Flow.Roundtrip
    do
        cap lake env leanchecker "CaesiumSimulation.$m" || exit 1
    done
)
```

To compare the runtime from `lean_frontend/` in a built Cerberus tree,
set `handoff` to the directory containing the companion producer and
`refinedc` to the patched RefinedC root. Use absolute paths.

```bash
(
    set -o pipefail
    LEAN_ABORT_ON_PANIC=1 ../scripts/capped lake env lean \
        -DautoImplicit=false -DwarningAsError=true --run \
        "${handoff:?}/RuntimeProducer.lean" .. |
        cmp - "${refinedc:?}/simulation/CaesiumSimulation/RuntimeFile.lean"
)
```

Five Hafnium programs with no global objects passed recognition,
certification, lowering, translation, linking and conversion. Identity,
constant return and static identity passed at fuel 4, addition of one
at 5 and a nested sum with two parameters at 7. The recognizer refused
each at one less. Adding an entry to any of the three metadata maps
prevented admission.

A downstream pin update still needs the paired readers in the pipeline,
`InputQuote` support for the stored orders and new saved quotations.
`CaptureCore` must quote `file Unit` before conversion and match the
runtime module header when it compares whole files.

The control-flow proof check covers decoding and reconstruction only.
`Flow.Check.admit` accepted `return x;` at 3 and
`x = x + 1; return x;` at 5. With the same inputs, Hafnium and
`LEAN_ABORT_ON_PANIC=1`, the CLI aborted in the compound scan at those
budgets. It returned a structured fuel error at 4 and 6 respectively
and 42 for both at 60 with arguments 42 and 41. The
[fuel checks](../../scripts/test_fuel_plant.sh) distinguish a fatal
translation panic (exit 134) from execution exhaustion (exit 1).
The [budget question](../TODO.md#refinedc-simulation) remains open.

## Checking the Cerberus equations

After regenerating both trees and building in the worktree, from
`lean_frontend/` run

```sh
(
    ../scripts/capped lake build --wfail Unit.TranslationEquationsTest \
        totality-proof-test || exit 1
    ../scripts/capped .lake/build/bin/totality-proof-test || exit 1
    for m in GenTypesAux Core_linking Translation Core_run_aux \
        Unit.TranslationEquationsTest Unit.TotalityProofTest
    do
        ../scripts/capped lake env leanchecker "$m" || exit 1
    done
)
```

Each of those six kernel replays exited 0. `#print axioms` on the nine
regression theorems reported only standard axioms. The four original
RefinedC proof examples elaborated unchanged. The four type equations,
empty ordering, empty merge and default startup failed by
`rfl` on `61efcbad9` and pass here. Run `scripts/check_fork_drift.sh` and
`scripts/test_multi_tu.sh` in the project opam environment for the
generated OCaml comparison and the eight linked execution cases.
The linked cases all matched. The default-target diagnostic replay
with `lake check --inadvisably-no-sandbox` reported only standard
axioms. A sandboxed `lake check` remains a separate owner check.

## Review and validation results

[USER 2026-12-24] Use two independent reviews and one full validation
run for the pair. Follow up with a Markdown-only record after
verification.

[AGENT 2026-12-24] The two reviewers covered model semantics and
generated parity, and the downstream proofs and their assumptions.
Neither found a blocker in Cerberus. Both found that the published
examples could hide a failed build. Injecting a failure at each
command now stops the example in Bash, Dash and Zsh. The runtime
comparison also catches either side failing in Bash. The consumer
review covered the corrected v3 proof and the remaining capture work.
The v4 adaptation came after review.

Regenerate both model trees and rebuild before a full run. From the
top of that worktree with validation inputs installed, run

```sh
(
    export CERB_MEM_MAX=32G DUNE_CACHE=disabled
    scripts/capped opam exec --switch=. -- ./scripts/ci_lean.sh --mode full || exit 1
    scripts/capped opam exec --switch=. -- \
        python3 scripts/test_upstream_oracle.py --with-lean || exit 1
)
```

The following counts are derived from the reports.

* All 20 Tier A and 28 Tier B commands passed on `9e2e80d97788`
  after regenerating both trees. The run took 2 h 22 min 43 s.
  All 96 log hashes matched. Source, 1,772 artifacts and three
  external inputs were unchanged. The ladder checks known failures
  against their baselines. In A15, `p07_list_sum` and
  `p08_list_reverse` hit the 4 GiB cap on both engines in both
  calling conventions. All eight exits were 137. These cases
  produced no program verdicts.
* The 95 B9 fault-injection checks passed. B13 checked all six
  libc quotation round trips and kernel replays across the two
  calling conventions. The four libxml2 batches covered 1,354 inputs
  and had identical output in B1 and B12 across all three engines.
* The GCC comparison checked 2,033 rows, with 1,926 agreements,
  16 triaged differences and 91 skips. All 198 checks at `-O2`
  agreed. Five prior Lean timeouts completed and agreed. Six Lean
  timeouts remained. The `ts-fmt-star-precision` and `ts-fmt-star-width`
  skip reasons changed from Lean crash to native stdout. Both native
  runs in each case matched Lean on stdout and return value. The B5
  output comparisons also matched OCaml. Neither skip was counted
  as a GCC agreement.
* The separate three-engine report covered 1,034 cases. Pristine and
  fork OCaml had 939 semantic agreements, 68 reviewed differences, 25
  matching failures and two interface agreements. The library check
  passed. Across this run and B10.1, every OCaml status and stdout
  matched, and the only stderr differences were timing lines.
  The Lean comparison had 975 agreements, 41 differences, 16
  pairs with no decodable result and two inapplicable CLI cases.
  All 57 exceptions matched existing records. The execution baselines
  account for 23, the byte tests for five, the libc location pins for
  two and the immaculate suite for 27. No execution baseline or
  upstream difference register changed.
