# RefinedC simulation equations, 2026-12-24

[USER 2026-12-24] Approved the local fast-forward of
`mdd/cerberus-lean` from `61efcbad9cfbc37a352288abf70fc36ec7d43466`
to `753c483f63ff5bf9637bfc0665c90bfda9d4883d` and the primary rebuild.
The two commits expose the Ail integer equations and the empty global
ordering in Lean, exercise both in proofs and explain their use.
RefinedC adoption and its dependency pins remain separate.

## Candidate and review

[AGENT 2026-12-24] Both independent reviews found no Cerberus blocker.
All 20 Tier A and 28 Tier B commands passed on
`9e2e80d97788b039e5ebf13ef3a486ce5daaec40`. The
[consumer note](2026-12-24_consumer-note-refinedc-equations.md#review-and-validation-results)
records the checks, skips and separate three-engine comparison.
Only that Markdown file changed afterwards. The owner ran `lake check`
in `lean_frontend` on the final candidate and reported acceptance by
the default kernel with only `propext`, `Quot.sound` and `Classical.choice`.

The A15 programs `p07_list_sum` and `p08_list_reverse` still hit the
4 GiB limit in both engines and calling conventions. Their eight exits
of 137 matched the pinned resource failures. Neither program produced a verdict.

## Primary checkout

Use the project switch, the [fork drift inputs](../VALIDATION.md#provisioning-the-fork-drift-oracle)
and Lem and LemLib at `8ef02fafaaf542502133eafd9129ec00ca01df48`.
The commands below reproduce the refresh from the project root.
Giving Dune an explicit root avoids its search above the checkout.
The six SpecLab test executables need explicit targets because the
default SpecLab build covers only the library.

```sh
(
    export CERB_MEM_MAX=32G DUNE_CACHE=disabled LEAN_NUM_THREADS=5
    run_cerberus_opam() { scripts/capped opam exec --switch=. -- "$@"; }
    run_cerberus_opam make clean-prelude-src clean-lean || exit 1
    run_cerberus_opam make -j2 prelude-src lean-prelude-src || exit 1
    run_cerberus_opam dune build --root "$PWD" --force -j 6 backend/driver/main.exe \
        cerberus-lib.install cerberus.install || exit 1
    run_cerberus_opam dune install --root "$PWD" --prefix "$PWD/_build/local-install" \
        cerberus-lib || exit 1
    run_cerberus_opam ./tools/check_driver_fresh.sh --record-oracle || exit 1
    run_cerberus_opam ./tools/check_driver_fresh.sh --check-oracle || exit 1
    run_cerberus_opam make lean-native-obj || exit 1
    (cd lean_frontend && ../scripts/capped lake build --wfail) || exit 1
    run_cerberus_opam ./tools/check_driver_fresh.sh --record-lean || exit 1
    run_cerberus_opam ./tools/check_driver_fresh.sh --check || exit 1
    (cd lean_frontend/speclab && ../../scripts/capped lake build --wfail) || exit 1
    (cd lean_frontend/speclab && ../../scripts/capped lake build --wfail \
        speclab-test speclab-core-test speclab-bytearr-core-test \
        speclab-list-core-test speclab-seed-core-test speclab-tree-core-test) || exit 1
    run_cerberus_opam ./scripts/test_unit.sh || exit 1
    run_cerberus_opam ./tools/check_lem_sync.sh --check || exit 1
    run_cerberus_opam ./tools/check_lem_sync.sh --check-lean || exit 1
    run_cerberus_opam ./tools/check_driver_fresh.sh --check || exit 1
)
```

Row 1 exited 0 in 27 min 17 s. Derived counts include 21 unit executables,
61 runtime resolution witnesses and 146 compound assignments in each
calling convention. Both engines refused the same 77 in each mode.
The axiom census, failure register, fork drift, pins and freshness checks
passed. The token scan found no `sorry` in 362 files.

Following the [replay commands](2026-12-24_consumer-note-refinedc-equations.md#checking-the-cerberus-equations),
`lake env leanchecker` exited 0 again for `GenTypesAux`, `Core_linking`,
`Translation`, `Core_run_aux`, `Unit.TranslationEquationsTest` and
`Unit.TotalityProofTest`. Running `#print axioms` on all nine theorems in
`TranslationEquations` gave only the three standard axioms.

## Comparing the builds

Both generated trees, their sync stamps and the Lem logs matched the
gated copies byte for byte, including existing generator warnings.
Comparing the relative paths and bytes of the two packages' `.olean`
files and executables gave 263 frontend and 31 SpecLab modules and
23 frontend and six SpecLab binaries, all identical.

The OCaml driver embeds the commit description and date from
[`gen_version.ml`](../../tools/gen_version.ml). After removing debug
information and the build ID from copies with
`objcopy --strip-debug --remove-section=.note.gnu.build-id`, substituting
the two unique strings from each build's
`_build/default/ocaml_frontend/version.ml` made the copies identical.
To check the runtime objects, repeat the [Dune recipes](../../runtime/libc/dune) in a scratch directory
with each driver and the other build's `_build/install/default/bin` first
on `PATH` for runtime lookup. In both directions, the entire payload
after the version line matched the installed `libc.co`,
`libc_inner_arg_temps.co` and `libm.co` for those source paths.
Both builds emitted the existing [union initializer diagnostic](2026-10-20_union-init-refusal-record.md)
for `libm.co`. The refusal tests passed.
