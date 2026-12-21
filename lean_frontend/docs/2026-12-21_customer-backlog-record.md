# Customer backlog implementation record

2026-12-21 · Cerberus branch `fix/customer-backlog` from `bfba90458`.
[Initial triage](2026-12-21_customer-issues-triage.md) ·
[validation on the committed build](2026-12-21_customer-backlog-validation.md) ·
[consumer migration](2026-12-21_consumer-note-customer-backlog.md) ·
[open cases and reproductions](2026-12-21_customer-backlog-open.md).

[AGENT 2026-12-21] The first pass is one Cerberus working branch covering
the low-risk changes below. The Lem prerequisite has its own commit on a
matching branch. Neither branch is a landing. No change to switch
admission, implementation profiles, trace retention, killed bytes,
Core binding or the evaluation order of initializers is included.

## What changed

- **1. Liveness.** Store the dead storage instance IDs in a persistent
  ordered set. Both kill paths insert and the readers test membership.
  `MemoryAccessProofs.dead_contains` proves agreement with list membership
  for arbitrary histories, including repeated kills. The representation
  of the field changes for consumers.
- **4. Tag tables.** Search the captured tree order in tag, member and enum
  lookup. `lookupNode` retains the stored key including its description.
  `CerberusImpl.lookup_eq_fmapLookupBy` relates the value to the standard
  map lookup. `sum_entries` relates the direct tree sum to the entry list.
  Types with no by-value tag reference skip table weighting, including
  pointers and arrays of such values. By-value layout still pays for
  structural size. For cross-unit compatibility the entry fuel counts
  occurrences in place and bounds the pair count by their product.
  `CerbCtypeMeasure` proves that this dominates the decreasing potential.
  No Cartesian product or list of assumed-pair tests runs in that wrapper.
  The same-unit fast path remains constant for matching tag forms.
- **7. Refusal shape.** A monadic refusal yields a killed step with an
  `Other (MerrOther …)` reason and unchanged state in the kernel. A fuel
  stop uses `Error0`. Preserve the exact message and the time of the
  strict runtime failure. The formatter retains its original unframed
  text, and the CLI still requires `LEAN_ABORT_ON_PANIC`. The patch
  covers PNVI, switch guards, overlap, alignment and the ten formatter
  arms. The existing internal formatter invariant is separate.
- **8. Linked execution.** A client can import `RunLinked` and provide
  its own main. The CLI and library share admission checks and batch
  formatting. The runner receives a linked Core file, fresh supply, run
  digest and explicit run settings. Preserve batch-wide byte validation
  before emitting a verdict. The CLI keeps parsing, elaboration, linking
  and quotation.
- **10. One-table specialization.** All four concrete layout call sites
  use `offsetsofIn`. Its body is definitionally the existing two-map
  wrapper applied to the same table twice. Inlining the two small
  wrappers lets Lean share the weight evaluation. Inspect
  `lean_frontend/.lake/build/ir/CerberusImpl.c` after building, in the
  definition ending in `_offsetsofIn`: one call to `_defsWeight`, down
  from two in the general bound. The legacy reconstruction comparison
  unfolds this definition. The historical implementations are intact.
  Reader generation and the general theorem are unchanged.
- **12. Map domains.** Test the incoming unit's visibility keys directly
  against the accumulated map. Keep both the overlap failure and the
  precise union operation. The driver and call injection filter bindings
  in ascending order, preserving every matching key. This relies on the
  standard order on visibility IDs and the generated order on symbol maps.
  The failure of the proposed empty-union optimization is documented in
  the open cases and tested in Lem.
- **11. Lem.** `e2ad795940570a7030f11fb33e9f1f6412d48ab8` replaces
  membership through a domain set with a comparator-preserving lookup.
  See `doc/lean-backend/2026-12-21_map-member-record.md` in lem-lean.
  The kernel theorem `Fmap.fmapMember_eq_isSome` uses no axioms. The
  separate Lem build, suite and nine-emitter check passed. The previous
  Cerberus pins remain at `2220010bc25f0c5682d8200f016e786ee66d65c6`.
  Only the isolated consumer experiment used the new Lem code.

## Evidence for register edits

`scripts/check_failure_reach.sh --emit` produced exactly one changed
site. The old opaque kill reason had only switch-guard callers. The
new opaque message is a strict argument inside the reason and also has
reachable alignment, memcpy and formatter callers. The row now records
this reachability and position. The live census still has 235 sites
(233 in the execution closure and 2 unresolved owners), zero discardable
positions. The reach tally is 173 unreachable by invariant, 41 reachable
and 21 unknown. The shared leaf says nothing about reachability of a
particular PNVI arm. The command to verify the register is
`scripts/check_failure_reach.sh`.

For the fork-drift manifest I compared the 86 generated OCaml sources
from the same compiler at the base and on the work branch. 84 are
byte-identical. In `core_linking.ml` a trailing space changes. In
`driver.ml` the domain and filter lets now bind inside the scrutinee of
the same match. Neither bound variable occurs in the arms. The formatter
helper expands to the same OCaml error, and the compatibility annotations
are Lean-only. Review with `diff -ru` on the two
`ocaml_frontend/generated` directories after `make prelude-src`. Only
the four changed source hashes and two reviewed generated-diff hashes
were edited. The fork-drift gate passed.

## Measurements

Non-gating wall seconds on this machine, two runs per input. Each cell
contains both trials. Each Lean process includes startup, Cabs import,
elaboration and execution. Every process had to match the OCaml batch
line for the result 42. The process-level totals do not isolate execution
time or reproduce customer workload timings.

| Case | Base | Cerberus branch | Branch with local Lem |
| --- | ---: | ---: | ---: |
| 100 locals × 60 calls | 1.00 / 0.97 | 0.76 / 0.77 | 0.79 / 0.77 |
| 100 locals × 240 calls | 7.45 / 7.42 | 2.99 / 2.99 | 2.99 / 2.93 |
| Cross-unit call, 0 extra tags | 0.03 / 0.03 | 0.03 / 0.03 | 0.03 / 0.03 |
| Cross-unit call, 400 extra tags per unit | 1.15 / 1.20 | 0.23 / 0.23 | 0.20 / 0.20 |
| Scalar, 600 extra tags | 0.60 / 0.58 | 0.31 / 0.31 | 0.27 / 0.28 |
| Field, 600 extra tags | 0.64 / 0.64 | 0.33 / 0.33 | 0.30 / 0.29 |
| 10,000 store loop | 2.09 / 2.09 | 2.07 / 2.05 | 2.05 / 2.07 |
| Two units, 4,000 structs total | 4.18 / 4.11 | 4.17 / 4.09 | 3.09 / 2.99 |

For the store case peak RSS remained about 182–185 MiB. The branch
does not address the separate trace retention issue. In the 240-call
case RSS rose from about 98 to 104 MiB. The set improves lookup time,
with storage overhead. The 400-tag case fell from about 120 to 90–93 MiB.

From each built root, use the same probe by absolute path:

```sh
scripts/capped python3 "$probe"
scripts/capped python3 "$probe" --large-tags
```

Here `probe` is this branch's `tests/mem-scale-probes/access_costs.py`.
For the last column, use a temporary consumer copy with the Lem branch's
bin directory first on PATH and its library directory as LEMLIB. Use its
`lean-lib` as a Lake path dependency in that copy, regenerate both trees
and rebuild. The scratch consumer used the same fork OCaml binary and
runtime after confirming byte identity of the generated OCaml trees.
The only changes in the generated Lean tree were Cabs_to_ail_effect,
Cn_desugaring and Core_typing. All six focused tests passed on the
isolated build after supplying the run-digest JSON fixture.

### Heap lifetime control

I also checked the heap kill path with this independent example.

```c
#include <stdlib.h>
int main(void) {
  int sum = 0;
  for (int i = 0; i < 4000; ++i) {
    unsigned char *p = malloc(1);
    if (!p) return 2;
    *p = (unsigned char)(i % 100);
    sum += *p;
    free(p);
  }
  return sum == 198000 ? 42 : 1;
}
```

Use the invocation in `scripts/test_libc_exec.sh` for one first-trace
row, with `--mode=random` for the OCaml control and `--first` for Lean.
Use the same 12 metadata files, Cabs JSON and fork runtime for each Lean
binary. Time each individual driver with `/usr/bin/time -f '%e %U %M'`.
All six runs returned 42 with no output. The two base Lean runs took
10.52 and 10.39 s, the work branch 4.70 and 4.73 s, and OCaml 4.57
and 4.52 s. The peak Lean RSS changed from about 187 to 190 MiB.
A 100-iteration control with expected sum 4950 also returned 42.
These are local measurements of this one-byte example.

## Kernel and runtime checks

The six test executables are memory-access-test, run-digest-test,
pnvi-arms-test, monadic-failstop-test, enum-data-test and
reconstruct-legacy-test. Use `scripts/test_unit.sh` for their arguments
and checks. `scripts/check_item_g_refusals.sh` passed 19 cases and
`scripts/check_printf_refusals.sh --full` passed 161. A separate client
importing RunLinked received exit 2 on missing abort protection, an
unsupported switch set, mismatched calling convention, a disallowed call
and zero address-space top. A correctly configured empty file reached
the normal missing-startup-function error.

`lake env leanchecker` exited 0 separately for each of the following
modules under the project cap.

- `CerbTagsWf`, `CerbCtypeMeasure`, `CerberusImpl_lemMeasureProofs`,
  `CerbMem_lemMeasureProofs`, `Ctype_aux_lemMeasureProofs`.
- `Unit.MemoryAccessProofs`, `Unit.PnviArmsTest`, `Unit.EnumDataTest`,
  `Unit.ReconstructLegacyTest`, `Unit.RunDigestTest`.

The individual axiom checks cover the occurrence counts and bounds,
three compatibility theorems, tree lookup and summation, the five
layout obligations, two reconstruction obligations, dead-set membership
and both refusal theorems. All 22 use subsets of propext, Classical.choice
and Quot.sound. Both examples in the consumer note compile. There are no
new unsafe definitions, implementation overrides, externs, axioms,
sorry terms, native proof procedures or resource increases. Existing
runtime trust boundaries remain in LemLib's failure, fuel and sequencing
operations and in CerberusFresh's external digest and thunk operations.
The other registered unsafe declaration is a test tool's main in
`Unit.FuelFormsTool`. See `scripts/unsafebaseio_allowlist.txt` and the axiom census
in `scripts/check_theorem_axioms.sh`.

## Additional map comparisons

These are finite checks, separate from the kernel results. To reproduce
the visibility check, make every subset of keys 0 through 5, in ascending
and descending insertion orders, with the natural comparator. For each
ordered pair compare `disjointDomains` to the emptiness of the intersection
of the two map domains. Compare the bindings of every successful
`safe_map_union` with `fmapUnionBy defaultCompare`. For each individual
map use all 64 predicates given by a mask on its six keys and compare
`matchingKeys` with the list of the filtered domain. The 16,384 pairs,
2,916 disjoint unions and 8,192 filters agreed. An overlapping pair
with key sets {0,2} and {1,2} aborted with exit 134 and the original
overlap diagnostic under `LEAN_ABORT_ON_PANIC=1`.

For the symbol check, insert each subset of the nine pairs of string
digests "0" through "2" and numbers 0 through 2, ordered by digest then
number. Use both `symbol_compare` and `ordCompare`. Reinsert (1,1) under
a different description for every mask divisible by three. Compare all
16 queries in the extended range 0 through 3 in each coordinate, with
yet another description. Use the old linear `symbolEquality` search as
the reference. Check the returned descriptions as well as digest and
number. Also compare the filtered domain for each of the four digests.
All 16,384 queries and 4,096 filters agreed. The smaller permanent
regressions are in `test/Unit/EnumDataTest.lean`.

## Three-engine report

Before committing, I ran the Tier C report under the cap, with the
pristine build present and the local switch active.

```sh
scripts/capped python3 scripts/test_upstream_oracle.py --with-lean --corpus tier-b --out "$TMPDIR/threeway"
```

The independent comparison passed in 448.8 s with unchanged source.
Its 1,002 rows give 932 semantic agreements, 43 registered differences,
25 matching failures and two interface agreements. This includes the
registered pristine timeout on `multi_tu_tray/node`. The report-only
Lean column has 943 agreements, 41 differences, 16 pairs with no
decodable verdict and two CLI cases without a Lean run.

Derived counts from joining every entry of `lean_differences` in
`report.json` to its owning lane by basename follow. For the libc
execution lane remove the final `.c` from the name.

| Owning record | Difference | Both undecodable |
| --- | ---: | ---: |
| `scripts/exec_baseline.txt` | 2 CERB_SKIP | 0 |
| `scripts/exec_coverage_baseline.txt` | 13 CERB_SKIP, 2 UNSUPPORTED | 2 CERB_SKIP |
| `scripts/exec_debug_baseline.txt` | 4 CERB_SKIP | 0 |
| `tests/bytes/*.elab` | 5 front-end rejections | 0 |
| `tests/libc_exec/baseline.txt` | 2 LOC_ONLY | 0 |
| `tests/immaculate/baseline.txt` | 13 DIFF | 14 MATCH with L=CRASH |

All 57 have existing dispositions. The last row's crash-class matches
do not establish semantic agreement. No differential expectation changed.

I separately replayed the 1,000 Lean commands against the base checkout
and the isolated Lem consumer. The freshness stamps passed for the base
and worktree drivers. For each `lean.command.json`, use the same timeout
and arguments, substituting only the driver, from the built worktree.
Use the worktree install prefix as `CERB_INSTALL_PREFIX`,
`LEAN_ABORT_ON_PANIC=1`, `TERM=dumb` and `NO_COLOR=1`. I capped each
group of replays. In both comparisons all exit statuses and stdout bytes
matched. A strict byte comparison of stderr **failed** on the same 22
panics for each driver. The other 978 matched in full. For all 22 I
checked exit 134 and exact equality of the complete text up to the
backtrace. Every remaining line was a stack frame or the optional shell
abort record, checked with `LEAN_FRAME` and `ABORT_WRAPPER` from
`scripts/observations.py`. The panic payloads match. These replays
exercise the same Cabs inputs. They do not certify new dependency pins.

## First Tier A run

The first fast run failed A15. I had set `CERB_TEST_MEM_MAX=16G`
as well as capping builds. This changed the test conditions.
`corpus/p07_list_sum` and `corpus/p08_list_reverse` completed and
agreed in the inner mode. In `tests/inner_arg_temps/baseline.json`
both are resource rows at the harness default of 4G. The baseline
checker failed on p07, its first changed row. I removed the test cap
override for the rerun. No expectations, source or test were adjusted
to get around this failure. At the default cap these resource rows are
limits on the evidence, even when the baseline check passes.
