# A15 list execution, 24 December 2026

[USER 2026-12-24] Approved the local fast-forward of `mdd/cerberus-lean`
from `638ea91b0556002355329adb796e456341425a77` to
`3c54cd05992f831c16848d828358b925edd3d90f`. No push was made.
The [investigation](2026-12-24_a15-list-arenas.md) explains why A15
now executes two four-slot lists and how to measure the original inputs.

## Review and verification

[AGENT 2026-12-24] An independent review found two issues. A standalone
measurement could use an edited fixture. An empty `CERB_TEST_MEM_MAX`
could select the outer wrapper's 64 GiB default. The candidate checks
the existing frozen corpus and treats an empty setting like an absent
one. In isolated copies, changing either arena with additional
preprocessor directives stopped both the focused check and measurement.
The size defaults were 4 GiB and 16 GiB respectively.

After regenerating both trees and rebuilding at the landing commit, all
20 Tier A and 28 Tier B commands passed in 2 h 04 min 59 s. The 96 log
hashes matched. Source, 1,772 inventoried artifacts and the three external
corpora were unchanged. These are derived counts. Tier C and separate
release reporting were outside this checkpoint. No Lean source, proof,
engine, frozen fixture or Core pin changed.

* A15 took 293 seconds. Its 189 rows comprised 140 exhaustive agreements,
  42 first-trace agreements, five registered failures on both engines,
  two location-only differences and zero resource outcomes. Only the
  two list entries changed. The harness rejected wrong answers even
  when every execution agreed on them.
* All eight list executions returned `Specified(0)` with empty streams
  and no blocking. In each mode each engine produced two sum traces and
  one reversal trace. The elapsed times of the eight executions totaled
  about 0.62 seconds from the capture timestamps. The optional full-size
  measurement produced the same observations in 169.85 seconds combined,
  with 5.15–5.29 GiB peak RSS per execution. A1 checked both original
  quotation round trips. B4 checked the original Core hashes and functions.
* The primary checkout was regenerated and rebuilt. Row 1 passed in
  25 min 50 s. The focused list check, source sync, driver freshness and
  frozen corpus checks passed there too.

## Reproduction

Use the [primary build commands](2026-12-24_refinedc-landing-record.md#primary-checkout)
and the pinned validation inputs. For the candidate, run the full ladder
in a clean worktree after the build. The focused and measurement commands
can also be run separately.

```sh
(
    set -eu
    export CERB_MEM_MAX=32G DUNE_CACHE=disabled LEAN_NUM_THREADS=5
    export CERB_UPSTREAM_TREE="$PWD/.validation-foundations/fork-drift-upstream/ocaml_frontend/generated"
    scripts/capped opam exec --switch=. -- ./scripts/preflight.sh
    scripts/capped opam exec --switch=. -- ./scripts/ci_lean.sh --mode full
    scripts/capped opam exec --switch=. -- ./scripts/test_inner_arg_temps.sh \
        --rows '^witness/p0[78]_list_.*-arena4$'
    CERB_TEST_MEM_MAX='' scripts/capped opam exec --switch=. -- \
        ./scripts/test_inner_arg_temps.sh --measure-lists
)
```

Both generated trees, Lem logs, 294 frontend and SpecLab `.olean` files
and 29 Lean executables were byte-identical between builds. The OCaml
drivers matched after `objcopy --strip-debug --remove-section=.note.gnu.build-id`
on copies. The runtime objects embed absolute header paths. Repeating
the [runtime recipes](../../runtime/libc/dune) in scratch with each
driver and the other checkout's `_build/install/default/bin` first on
`PATH` reproduced all three of that checkout's installed objects byte
for byte in both directions. Both emitted the existing
[union initializer diagnostic](2026-10-20_union-init-refusal-record.md)
while building `libm.co`.
