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
There is no general termination result for the nonempty sort.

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

Account for the compound-assignment scan introduced before this branch.
In this grammar the scan consumes a level each for the enclosing block
and return before visiting the expression. `Tree.depth + 2` suffices for
that pass. The driver has separate execution obligations. For example,
with the Hafnium profile and `LEAN_ABORT_ON_PANIC=1`, a function returning
its signed integer argument reaches the scan's fuel panic at 3 and
reports structured exhaustion at 4. Neither budget suffices for execution.

To exercise the two changes together, supply `order` to `cold` and use
`types.resolves u.body.expr` for its expression hypothesis. Keep the
validity, runtime, wrapper lookup, accepted input, adjusted depth and
reserved-name conditions. This tests the two missing proof steps on
typed input. It does not establish a new downstream pin or check the
saved Core quotations.

The isolated compatibility experiment used a separate patch against
`a846e774fa85`. It built `CaesiumSimulation.Ail.Equations` and its
imports from source with the candidate model and existing RefinedC
library, without a Lake pin update. The combined theorem `cold_closed`
had only the three standard axioms. After applying the downstream
changes and aligning dependencies, the corresponding check from
the simulation package is

```sh
lake build --wfail CaesiumSimulation.Ail.Equations
for m in Types OrderedTypes Fold Continuations Compound Translate Cold Equations
do
    lake env leanchecker "CaesiumSimulation.Ail.$m" || exit 1
done
```

The direct Lean replays of these eight modules all exited 0.

## Checks

After regenerating both trees and building in the worktree, from
`lean_frontend/` run

```sh
lake build --wfail Unit.TranslationEquationsTest totality-proof-test
.lake/build/bin/totality-proof-test
for m in GenTypesAux Core_linking Translation Core_run_aux \
    Unit.TranslationEquationsTest Unit.TotalityProofTest
do
    lake env leanchecker "$m" || exit 1
done
```

Each of those six kernel replays exited 0. `#print axioms` on the nine
regression theorems reported only standard axioms. The four type
equations, empty ordering, empty merge and default startup failed by
`rfl` on `61efcbad9` and pass here. Run `scripts/check_fork_drift.sh` and
`scripts/test_multi_tu.sh` in the project opam environment for the
generated OCaml comparison and the eight linked execution cases.
The linked cases all matched. The default-target diagnostic replay
with `lake check --inadvisably-no-sandbox` reported only standard
axioms. A sandboxed `lake check` remains a separate owner check.
