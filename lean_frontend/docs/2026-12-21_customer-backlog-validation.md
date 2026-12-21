# Customer backlog validation

[AGENT 2026-12-21] · `fix/customer-backlog` · tested Cerberus commit
`cb3a26f44f828ba6181db27f3bcf266dca4bfe8f` · Lean 4.35.0

[Implementation and local timings](2026-12-21_customer-backlog-record.md) ·
[Open decisions and reproducers](2026-12-21_customer-backlog-open.md) ·
[Consumer migration](2026-12-21_consumer-note-customer-backlog.md)

## Result

All 48 commands in the [full test suite](../../scripts/LADDER.md)
passed, 20 in Tier A and 28 in Tier B.
The suite ran from 04:40:21 to 07:24:53 UTC on the clean commit above.
I compared the selected commands with the catalogue and checked
all exit codes, process cleanup results and stdout and stderr hashes.
Source, external input and artifact inventories were identical before
and after. No driver, oracle, freshness or drift overrides were
active. The compiler and LemLib both used the existing `2220010` pin.

The [earlier fast run](2026-12-21_customer-backlog-record.md#first-tier-a-run)
failed with the wrong per-test cap. Repeating the whole fast run with
the default 4 GiB test cap passed 20/20 before the commit. The same
default applied to the full run. The differential baselines are unchanged.

## How to repeat

Use a provisioned worktree at the tested commit, with the local switch,
dependencies and upstream oracles in the [setup guide](../README.md#validation-levels-and-prerequisites).
Run from its root in Bash. Choose fresh output directories for each run.

```sh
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
opam exec --switch=. -- ./scripts/ci_lean.sh --mode full --out "$TMPDIR/full1"
CERB_MEM_MAX=12G scripts/capped opam exec --switch=. -- python3 scripts/test_upstream_oracle.py \
  --with-lean --corpus tier-b --out "$TMPDIR/threewayExact"
```

The generated directories contained 232 Lean and 86 OCaml sources.
Their per-file SHA-256 hashes were identical before regeneration,
after the rebuild and after the full run. The Lean frontend build
reported 413 jobs. SpecLab reported 150. Preflight reported ready
with one warning for the disabled Dune cache. Lem generation retained the
same warning lines in the same order as the base checkout (188 Lean,
116 OCaml). Both driver freshness checks passed.

## What the tests established

The counts below come from the individual logs and oracle reports.

- A1 checked all 88 fuel-consuming workers and matched the register of
  235 pure failure sites.
  The axiom census passed and the token check found no `sorry` in 357
  files. The unchanged runtime trust boundaries are listed in the
  [implementation record](2026-12-21_customer-backlog-record.md#kernel-and-runtime-checks).
- A5 matched 43 libc rows with two further location-only differences.
  A10 matched all 16 URI checks. A11 matched all 213 CN results,
  including six undefined-behaviour outcomes.
- A14 checked 164 PNVI rows, including seven refusals and two cases
  where both sides failed. A15 checked 189 rows. Its counts were 138
  exhaustive matches, 42 first-trace matches, five failures on both
  sides, two first-trace location differences and two resource failures.
  For `p07_list_sum` and `p08_list_reverse`, each engine in each mode
  exited 137 with a cgroup memory kill at 4 GiB. These runs provided
  no verdicts. The gate checks the recorded classifications.
- B1 matched all four libxml2 slices covering 1,354 points. B12
  independently matched the same four slices against pristine upstream.
  B4 passed 127 checks. B9 caught the expected behaviours in all 95
  observation controls. B13 replayed six quoted literals across both
  conventions. B15, B16 and B17 checked 161 formatter programs,
  126 macro type rank programs and 419 attribute programs.
- B7 considered 2,033 GCC inputs. There were 1,928 agreements, 16
  previously triaged differences, 89 skips and zero regressions. Six
  previously timed-out cases agreed on this machine. Two formatting
  cases remained skipped, with GCC stdout as the reason. These timing
  results do not warrant a baseline edit.
- B10 and the separate three-engine run both checked 1,002 cases
  against upstream. The results included 932 semantic agreements,
  43 registered differences, 25 matching failures and two interface
  agreements. The report-only Lean column had 943 agreements,
  41 differences, 16 undecodable pairs and two inapplicable cases.
  The 439.7 s repeat on the clean commit reproduced every earlier
  classification and difference ID. The 1,000 Lean executions reproduced
  exit codes, stdout and diagnostic payloads. Of these, 978 also matched
  stderr byte for byte. Only backtrace frames and shell abort records
  differed on the 22 panics. See the
  [breakdown by test suite](2026-12-21_customer-backlog-record.md#three-engine-report).

I also reran the [scope, device and global-order examples](2026-12-21_customer-backlog-open.md)
on the regenerated build. The same scope disagreement, retained device
byte and order-sensitive global appeared. The two upstream witnesses
still reproduced. The direct `RunLinked` client rejected the five invalid
configurations with exit 2 and reached the startup diagnostic with the
valid configuration and an empty program.

## Proof checks and scope

Each of the ten modules [named in the record](2026-12-21_customer-backlog-record.md#kernel-and-runtime-checks)
passed `../scripts/capped lake env leanchecker MODULE` independently
from `lean_frontend`, exit 0. Both consumer examples compiled. For the
22 individual checks, run the following in a scratch Lean file with
`../scripts/capped lake env lean -DwarningAsError=true FILE` from the
same directory. The only dependencies reported were subsets of
`propext`, `Quot.sound` and `Classical.choice`.

```lean
import CerberusImpl_lemMeasureProofs
import CerbMem_lemMeasureProofs
import Ctype_aux_lemMeasureProofs
import Unit.MemoryAccessProofs
import Unit.PnviArmsTest
#print axioms CerbCtypeMeasure.length_pmapTags
#print axioms CerbCtypeMeasure.count_weight_le
#print axioms CerbCtypeMeasure.auxBound_le_fuel
#print axioms CerbCtypeMeasure.paramsAuxBound_le_fuel
#print axioms CerbCtypeMeasure.paramsBound_le_fuel
#print axioms Ctype_aux_lemMeasureProofs.are_compatible_aux_measure_sufficient
#print axioms Ctype_aux_lemMeasureProofs.are_compatible_params_aux0_measure_sufficient
#print axioms Ctype_aux_lemMeasureProofs.are_compatible_params0_measure_sufficient
#print axioms CerberusImpl.lookup_eq_fmapLookupBy
#print axioms CerberusImpl.lookup_mem_entries
#print axioms CerberusImpl.sum_entries
#print axioms CerberusImpl.pot_lt_envBound
#print axioms CerberusImpl.alignofCtype_measure_sufficient
#print axioms CerberusImpl.sizeofCtype_measure_sufficient
#print axioms CerberusImpl.memberAlign_measure_sufficient
#print axioms CerberusImpl.offsetsofMembers_measure_sufficient
#print axioms CerberusImpl.offsetsof_measure_sufficient
#print axioms CerbMem.reconstructValueAbst_measure_sufficient
#print axioms CerbMem.reconstructValue_measure_sufficient
#print axioms MemoryAccessProofs.dead_contains
#print axioms PnviArmsTest.refusal_ne_fuel
#print axioms PnviArmsTest.refusal_preserves_state
```

Local `lake check --inadvisably-no-sandbox` returned 0 for Cerberus and
the separate Lem change. Both runs reported only those three axioms.
These are local quick checks. Sandboxed `lake check` remains an
operator check outside nono in `lean_frontend` and in Lem's `lean-lib`.

This record covers the working branch. It does not claim release
certification, an independent pre-merge audit, downstream adoption or
a merge. The separate Lem commit `e2ad795940570a7030f11fb33e9f1f6412d48ab8`
has its own backend checks and isolated consumer experiment. Integrating
it still requires both new pins, regeneration and a new full run.
