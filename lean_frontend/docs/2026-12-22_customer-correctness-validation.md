# Validation of Core binding and compound shifts

[AGENT 2026-12-22] `fix/customer-correctness` from `da4287b09`, Lean 4.35.0.
The Lem compiler and LemLib stayed at `2220010`.

| Revision | Change | Fast before commit | Full on clean commit (UTC) |
| --- | --- | ---: | --- |
| `a562df89e8e534ac49ca499259b295b418742bed` | [Core scope](2026-12-21_core-library-scopes-record.md) | 20/20 | 48/48, Dec 21 20:35–23:50 |
| `d6d373fbaefff7f288e7a46cba050ebd34d3a626` | [Compound shifts](2026-12-21_compound-shifts-record.md) on top | 20/20 | 48/48, Dec 22 00:56–03:54 |

Each full run selected all 20 Tier A and 28 Tier B commands in the
[ladder](../../scripts/LADDER.md). The first runner was paused briefly
while GCC finished, then resumed before the next command. No lane was
replaced. I checked the selected commands against the catalogue and
verified exit codes, process cleanup and both log hashes. Source,
artifacts and external inputs were unchanged within each full run.
All 232 Lean and 86 OCaml generated files matched their respective
fast-run hashes after regeneration and after each full run.

## Repeating the checks

From the provisioned worktree at either revision, with the
[external prerequisites](../README.md#validation-levels-and-prerequisites)
available, use fresh output directories for each invocation.

```bash
set -euo pipefail
ulimit -c 0
export TMPDIR="$PWD/.tmp"
mkdir -p "$TMPDIR"
export CERB_UPSTREAM_TREE="$PWD/.validation-foundations/fork-drift-upstream/ocaml_frontend/generated"
export CERB_MEM_MAX=16G DUNE_CACHE=disabled PYTHONUNBUFFERED=1
unset CERB_TEST_MEM_MAX
scripts/capped opam exec --switch=. -- make clean-prelude-src clean-lean
scripts/capped scripts/bootstrap.sh build
scripts/capped scripts/bootstrap.sh oracles
scripts/capped opam exec --switch=. -- scripts/preflight.sh
opam exec --switch=. -- tools/check_driver_fresh.sh --check
opam exec --switch=. -- ./scripts/ci_lean.sh --mode full --out "$TMPDIR/full"
CERB_MEM_MAX=12G scripts/capped opam exec --switch=. -- python3 scripts/test_upstream_oracle.py \
  --with-lean --corpus tier-b --out "$TMPDIR/threeway"
```

The fast runs used `--mode fast` on the staged trees. No engine, drift
or freshness override was active. Preflight flagged the deliberately
disabled Dune cache. Lem generation kept the same warning lines as the
parent (188 Lean and 116 OCaml, in order).

An extra check for byte-identical artifacts failed on the first fast
run. The pre-commit OCaml build refreshed its clean version string to
include `-dirty`. I reproduced both `version.ml` hashes from
`tools/gen_version.ml`, using the parent description with and without
that suffix and the same commit date. The oracle freshness stamp had
the same source hash. The 28 changed entries included the OCaml driver,
the stamp, version-related objects and libraries, and the three compiled
libc and libm files. The full runs on both clean commits had identical
before and after artifact inventories.

## Scope and outcomes

- On both builds the 307 parser tests, 37 runtime witnesses and 30
  compound-assignment refusal and control cases passed. All six libc
  quotation round trips passed, including kernel replay of `LibcLiteral`,
  `LinkedLiteral` and `LinkedRichLiteral` in both calling conventions.
- All 216 staged library variants gave the expected results. The previous
  driver gave wrong values in 48 of them. The [scope record](2026-12-21_core-library-scopes-record.md#testing-more-binding-forms)
  gives the inputs. These use deliberately modified libraries.
- All 22 compound programs agreed between fork OCaml and Lean, 14
  defined and eight undefined. The [small comparison](2026-12-21_compound-shifts-record.md#additional-experiments)
  found 13 changed results in 61. All 624 pairs in the wider comparison
  (1,248 programs) gave the expected values or UB names. GCC agreed at
  both optimization levels for all 432 defined programs. All 80 profile, calling convention
  and exploration checks agreed.
- Both full runs matched all 1,354 libxml2 points and passed 127
  verification checks and 95 observation controls. The 2,033 GCC result
  lines were identical except for a temporary directory in one existing
  type error. Each run compared 1,943 cases, with 1,927 agreements,
  16 previously classified exceptions and zero new disagreements.
  The 90 skips included six timeouts and 13 Lean crashes.

## Three-engine comparison

| Observations | Scope only, `a562df89e` | Both fixes, `d6d373fba` |
| --- | ---: | ---: |
| Programs and interface tests | 1,002 | 1,012 |
| Pristine and fork OCaml agree on semantics | 932 | 936 |
| Registered differences from pristine | 43 | 49 |
| Both OCaml drivers fail | 25 | 25 |
| Interface agreements | 2 | 2 |
| Lean agrees with fork OCaml | 943 | 953 |
| Lean differs from fork OCaml | 41 | 41 |
| Both fork observations undecodable | 16 | 16 |
| No Lean interface test | 2 | 2 |

B10 and the separate three-engine report agreed on every pristine and
fork exit status, stdout hash and projected diagnostic hash. All 1,002
existing cases kept their classifications and signatures. Programs
013–018 in [tray 105](upstream-tray/105-compound-shift-count-width.md#status-and-provenance)
are the six registered corrections. The four other new cases agree with
pristine. Both fork engines agree on all ten.

The [previous breakdown](2026-12-21_customer-backlog-record.md#three-engine-report)
accounts for all 57 Lean differences or undecodable pairs in each run.
Both pristine timeouts, `coverage/alignas/alignas-001-self-char.c` and
`multi_tu_tray/node`, have existing register entries. Matching failures
and resource limits provide no evidence of semantic agreement.

I also replayed the 1,000 Lean commands from the first report with the
parent driver from `da4287b09`, following the same breakdown's recipe.
I compared those results to the scope commit and then compared the
common Lean results of the two reports by case ID. In each comparison
all exit codes and stdout matched. Stderr was byte-identical in 978.
In the remaining 22 existing panics the payload matched up to
`backtrace:`. Each remaining line matched `LEAN_FRAME` or the final
`ABORT_WRAPPER` from `scripts/observations.py`.

## Resource failures

In A15, `p07_list_sum` and `p08_list_reverse` exceeded the resource
bounds in both modes on both engines. In the first full run six
executions hit the 4 GiB cap (exit 137 with the cgroup kill banner)
and two timed out (exit 124). In the second full run all eight hit
the memory cap. A15 passed its baseline check of these classifications.

I replayed the same commands and Cabs inputs separately on the combined
commit. With 16 GiB, the first two attempts timed out at 30 seconds.
A third completed, but my initial diagnostic assumed a single trace and
rejected a valid two-trace result. Using the repository decoder and
a 180-second diagnostic timeout, all eight executions exited 0 in
27.8–38.5 s each. In each mode both engines gave the same two ordered
observations for the sum and the same single observation for the
reversal. Each observation was `Specified(0)` with empty stdout and
stderr and no blocking. Neither the gate nor its baseline changed.

To repeat, use the four `*.command` files per program matching
`corpus__p0[78]_*.{normal,inner}.{oracle,lean}.command` under the full
run's `A15/observations/test_inner_arg_temps.*/lane`. Run from the
repository root with the local switch active, `CERB_MEM_MAX=16G`,
`LEAN_ABORT_ON_PANIC=1`, `TERM=dumb` and `NO_COLOR=1`. Change only
`timeout 30s` to `timeout 180s` in the arguments being replayed. Decode
each capture with `scripts/observations.py` using
`parse(stdout, stderr, status, 'batch').tokens('full')`.

## Kernel and trust checks

A1 found zero axiom declarations, zero `sorry` tokens in 357 files,
and the existing 235 pure failure sites. No new `unsafe`, `@[extern]`,
`implemented_by`, `native_decide` or increased Lean limits were added.
The [existing trust boundaries](2026-12-21_customer-backlog-record.md#kernel-and-runtime-checks)
remain, including LemLib failure, fuel and sequencing operations,
CerberusFresh digest and thunk operations and the test tool
`Unit.FuelFormsTool`. The three parser traversals `relocPat`, `relocPE`
and `relocE` remain partial. The scope repair is tested by execution and syntax tree inspection.
There is no new parser correctness theorem.

From `lean_frontend`, run `../scripts/capped lake env leanchecker MODULE`
for each of the following. All exited 0 on the indicated revision.

- Both revisions — `CoreParser`, `Main`, `Unit.CoreParserTest`.
- Combined revision — `GenTypesAux`, `GenTyping`, `Translation`,
  `Translation_lemMeasureProofs`.

The following checks on the combined revision used only subsets of
`propext`, `Classical.choice` and `Quot.sound`. Use the repository's
`scripts/lean_probe.sh` with this input.

```lean
import Translation_lemMeasureProofs
import GenTyping
import CoreParser
#print axioms CoreParser.parseLibraryFile
#print axioms CoreParser.parseFile
#print axioms CoreParser.checkParameterBinders
#print axioms symbolEquality
#print axioms integer_promote
#print axioms well_typed_binary_arithmetic
#print axioms translate_expression
#print axioms translate_expression_lemFuel_zero
#print axioms compound_assign_lhs_has_side_effect_lemFuel_zero
#print axioms Translation_lemMeasureProofs.translate_constant_measure_sufficient
```

The local `../scripts/capped lake check --inadvisably-no-sandbox` run
in `lean_frontend` exited 0 with the same three axioms. This is diagnostic.
The operator still needs to run `../scripts/capped lake check` there
outside nono for a sandboxed replay.

The results cover the local branch. Integration of any Lem candidate,
a pre-merge audit, release acceptance and adoption by consumers
remain separate. See the [Core migration note](2026-12-21_consumer-note-core-library-scopes.md)
and [shift migration note](2026-12-21_consumer-note-compound-shifts.md).
