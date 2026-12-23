# Moving a consumer to Lem 8ef02fa

Use the [compiler and LemLib revision](https://github.com/OathTech/lem-lean/commit/8ef02fafaaf542502133eafd9129ec00ca01df48)
in the [build instructions](../README.md) together. Regenerate OCaml and
Lean, including the auxiliary files. Rebuild consumers of the generated
types and regenerate any saved Core quotations under each switch setting.

## Ordered collections

A generated set now has type `Fset α`. An uninitialized `Fset.empty`
and a constructed `Fset.mk cmp Pset.Empty` contain the same elements but
only the latter retains an order for later operations. Choose the order
at construction, including for singletons. Preserve this distinction in
proofs, serializers and pattern matches. It also matters for `Fmap`.
The annotation proofs in [Core_run_aux_lemMeasureProofs.lean](../Core_run_aux_lemMeasureProofs.lean)
show the updated parameter types.

The generated driver now supplies ordered empty maps for the thread
worklist and the spawned thread's environment. A proof that constructs
those states explicitly needs `fmapEmptyBy defaultCompare` for thread
identifiers and `fmapEmptyBy (fun (x y : sym) => ordCompare x y)` for the
environment. See [the fuel exemplar](../test/Unit/FuelExemplar.lean).
Inputs that intentionally represent an uninitialized map can still
use `fmapEmpty`.

Map membership follows the captured key order directly. Use
`import LemLibPmapLaws` to access the separate LemLib proof
`Fmap.fmapMember_eq_isSome` relating membership to lookup. Domain extraction and
building a map from a set carry the comparison through. Map folds visit
bindings in key order. The value instance in [CerbFunMapInstances.lean](../CerbFunMapInstances.lean)
is still needed by the fold signature. Its same-constructor comparison
fails loudly and is unsuitable for sorting arbitrary declarations.
Retain empty-union traversal. Later unions can observe which of two
equal-under-comparison keys survived.

## Core quotation

Pass the pre-execution `file Unit` to `CerbQuote.quoteFile p f` or
`CerbQuote.moduleSource switches p f`. Remove any surrounding
`convert_file` call at those sites. The quotation boundary now owns
that conversion, so its three empty annotation sets have the known
orders from `empty_annotation`. An arbitrary set comparison cannot be
recovered from its elements. Quoted terms spell out the appropriate
`Fset.mk` dictionaries. Keep the provenance `p` from the actual
translation, library load or link, including the driver's input order.
Use distinct output files when quoting the program and libc together.
Aliased parent directories are checked before either output is written.

## Reader and translation arguments

Call `CerbMem.offsetofIval enumDefs tagDefsMap tag memb` with the explicit
tag table. Drop the redundant ambient tag argument. Keep the ambient
enum definitions and the existing implicit fuel instance. This selection
is local to `offsetof_ival`. The table may be populated before the
ambient tags are available, even when computing a union's alignment.

Direct callers of `translate_atomic_explicit` now pass the translation
standard library between the expression translator and the operation.
This supplies the same conversion functions as assignment. See the
[atomic conversion note](upstream-tray/106-atomic-value-conversion.md)
for changes to observable results and refusal cases.
