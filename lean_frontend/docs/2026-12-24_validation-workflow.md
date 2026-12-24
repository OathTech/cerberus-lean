# Validation before landing

## Decision

[USER 2026-12-24] Use focused checks through local commits. Review the
complete candidate independently, then run A+B once on the exact clean
commit. After landing, rebuild affected artifacts and check freshness.
Prose changes need accuracy, link and command checks. The
[working rules](../CLAUDE.md#2-landing-on-mainline) retain the proof
checks, the requirement to rerun after a change to code or validation
inputs, and separate approval for landing and pushing.

This removes two routine repeats. A+B already runs A, and repeating
row 1 in the primary checkout does not establish which binary is loaded.
The source and binary freshness checks address that question directly.
Every table row in the [ladder](../../scripts/LADDER.md) is unchanged.
The new prose changes the whole-file hash recorded by the runner. The
parsed commands, arguments and order are identical to `e20b26b48`.

[USER 2026-12-24] Independent review is required before each mainline
landing. The person or agent managing the work chooses the scope and
number of reviewers without a separate approval round.

## Gate composition for discussion

[AGENT 2026-12-24] These recommendations have **no effect on gate
membership**. I would first reduce repeated executions inside the
checks. Keep the full comparisons on real programs while doing this.

The [A15 run](2026-12-24_a15-landing-record.md) on `3c54cd059` took
125 minutes. The following elapsed times are rounded from that run.
They include the work within each command. They do not measure how
many minutes a proposed change would save.

| Check | Minutes | What a failure can tell us |
|---|---:|---|
| A1, unit script | 26.2 | A proof, generated artifact, compiler behavior or validation tool has regressed. The total mixes these costs. |
| B7, GCC | 25.7 | A previously agreeing program diverges from an independent compiler. Both Cerberus engines can share a mistake. |
| B13, libc quotation | 14.1 | A generated or linked literal fails to elaborate or replay in a calling convention. |
| B1 and B12, libxml2 | 11.8 | B1 compares Lean with fork OCaml. B12 compares fork OCaml with pristine upstream on the same slices. |
| B15–B17, full matrices | 7.7 | A printf, macro-rank or attribute case outside the smaller A1 sets can regress. |
| B8.2, process death | 6.5 | A harness can mistake a cap breach for a program result, or ordinary exit 137 for a cap breach. |
| B9, observation faults | 4.4 | A comparison can accept changed output, a failed command or the wrong explanation for a crash. |
| A14.1, PNVI fault injection | 2.3 | A missing switch, mislabelled crash or altered baseline can escape detection. |
| B8.1, B8.3 and B8.4 together | 0.7 | The same status can hide a hang, fuel exhaustion or a model failure. Each harness has its own expected outcome. |

For a fresh breakdown use `python3 scripts/release.py --list` and the
`lanes[].id` and `lanes[].seconds` fields in the next full run's
`report.json`. The tier totals on this run were about 44 and 81 minutes.
B8.2 and B9 took 6 minutes 31 seconds and 4 minutes 25 seconds
respectively. Even eliminating both entirely would leave about
114 minutes. The larger opportunity for routine work is the schedule.
On this run a separate Tier A would have repeated about 44 minutes of
checks. The actual post-landing repeat of row 1 took 25 minutes 50 seconds.

### 1. Narrow B8.2 and strengthen its assertions

[`test_kill_plant.sh`](../../scripts/test_kill_plant.sh#L86) replaces
Lean with an allocator requesting 5 GiB under a 4 GiB cap. Two of its
calls alone send that same stub through 45 libc and 105 immaculate
C cases. The ordinary A5 and B5 lanes already own the full comparisons.

I tried the actual B8.2 log checks on synthetic results with failing
suite status. They accepted one libc `KILL` with 44 `DIFF` rows and
the named immaculate `KILL` with 104 `INVALID` rows. Removing the one
required kill or introducing a match failed each check. This shows
what the assertions distinguish. It says nothing about the actual
classification of the 150 rows in the successful run.

Keep real direct and descendant cap breaches, the unreadable-counter
case, a bare signal and a native program returning 137. Require the
expected exit, target row, classification and presence or absence of
the cap witness for each distinct path. For the two loops, start with
one named case per harness, preserving a separate case wherever the
classification path differs. Two cases would avoid 148 of those 150
allocator launches. The trade-off is losing the suite-wide check for
zero matches under a forced failure. Use a cheap injected failure
across the full corpus only if that broader assertion is needed.
The existing [fixture selector](../../scripts/common.sh#L61)
requires both engine overrides and the
[immaculate fixture](../../scripts/test_immaculate.sh#L218) omits
`g1-ge-funptr`. Simply adding the fixture flag would lose that control.
Keep ordinary corpus selection unchanged.

### 2. Run the same check once

* [A1](../../scripts/test_unit.sh#L335) and B11 both invoke
  `check_failure_reach.sh --selftest` and its ordinary check. Each
  invocation builds a [fresh probe](../../scripts/check_failure_reach.sh#L60).
  Keep both checks in A1 and remove the duplicate pair in B11
  (29 seconds in this run).
* [A12.1](../../scripts/test_address_space.sh#L277) already checks the
  committed expectations on its real observations after trying altered
  expectations. Use one set of engine results for the A12.2 default
  comparison and the A12.1 mutations. Keep the CLI boundary cases.
* [A14.1](../../scripts/test_pnvi.sh#L164) runs P7a, P7b, P8a, P8b, P8c
  and P9 on six programs apiece. Each expects a failure on one named
  program. Target just that program in each of those six runs, reducing
  36 row executions to six. Keep the six-row control, the seven baseline
  mutations that already reuse its results, and the full A14.2 comparison.
* A1 exercises subsets of the B15–B17 matrices. The current subsets
  contain 32 printf cases, 114 macro-rank cases and 147 attribute cases.
  All 293 names recur in the full matrices. Time the individual A1
  steps during a planned run. Preserve the subset-specific assertions
  and full matrices. Reuse observations within one run where inputs,
  binaries, modes and success criteria match.

### 3. Require a concrete failure for a harness test

Keep a harness test in every full run only when it detects a distinct
way the actual candidate could pass incorrectly. Require the smallest
input that exercises the path and evidence that the fault reached that
input. A broken setup or an unrelated warning cannot stand in for the
expected rejection. Run broader tests of the test code when that code
or its dependencies change. Delete exact duplicates.

* Retain the real B7, B13, B1 and B12 comparisons. A command named
  `--selftest` can also execute real compiler cases. For instance,
  [attribute carriage](../../scripts/discard_witness.py#L273) captures
  real observations once and applies its mutations to those values.
  Removing the mutations alone would leave the engine cost.
* Keep B9 cases with a demonstrated false pass. In the
  [September audit](2026-09-06_validation-foundations-premerge-audit.md#L71)
  the actual immaculate suite accepted fuel exhaustion as a matching
  crash. The default execution comparison also reported 100% agreement
  and exited successfully despite a difference in the location of
  undefined behavior. [B9](../../scripts/test_observation_lanes.py#L385)
  now exercises both. Its separate [wrong-row bug](2026-12-23_customer-gates-review.md#correctness-issues)
  was in the test itself. It explains why the check must name its target.
  The synthetic descendant message exercises the decoder. A real cgroup
  event still needs a separate check in B8.2.
* A candidate for running only on relevant changes is the
  [fuel scanner's 37 mutations](../../scripts/check_no_fuel_numerals.sh#L300).
  The [previous measurement](2026-12-23_customer-gates-review.md#changes-tested-on-the-work-branch)
  was 43 seconds for the self-test against under a second for the
  regular scan. Keep scanning the actual sources every time. Run the
  mutations when the scanner, exceptions, source layout or tooling
  changes. If the affected set is uncertain, run them all.
* Clarify reports that currently block a run. B14 combines libc object
  and text pins with a [bare-name census](../../scripts/libc_prep.sh#L107).
  Despite the historical report label, a changed count exits nonzero.
  Keep the transport pins. Decide separately whether a changed spelling
  count warrants blocking until reviewed.

### Reproduce the B8.2 assertion check

From a worktree root, this extracts only the two sets of log assertions
and their helpers at the measured commit. Both should accept these
synthetic summaries despite the misclassified rows. It never starts the
allocator. Removing either `KILL` line makes the corresponding check fail.

```sh
python3 -B - <<'PY'
from pathlib import Path
from subprocess import check_output, run
from tempfile import TemporaryDirectory
Path('.tmp').mkdir(exist_ok=True)
src = check_output(['git', 'show', '3c54cd059:scripts/test_kill_plant.sh'], text=True).splitlines()
def check(start, end, name, rows):
    script = '\n'.join(['set -uo pipefail', 'WORK=$1', 'fail=0', 'rc=1',
                        *src[46:51], *src[start-1:end], 'exit "$fail"'])
    with TemporaryDirectory(dir='.tmp') as work:
        Path(work, name).write_text(rows)
        run(['bash', '-c', script, 'probe', work], check=True)
check(88, 90, 'libc.log',
      '  KILL  002-puts: oracle exit 0, lean exit 137 — lean: OOM-KILLED (exit 137; cgroup memory cap 4G)\n'
      + ''.join(f'  DIFF  row-{i}:\n' for i in range(44))
      + 'SUMMARY: match=0 loc_only=0 diff=45\n')
check(98, 102, 'imm.log',
      '  KILL  g1-ge-funptr  O[VAL] L[KILL]\n'
      + ''.join(f'  INVALID  row-{i}  O[VAL] L[INVALID]\n' for i in range(104)))
PY
```
