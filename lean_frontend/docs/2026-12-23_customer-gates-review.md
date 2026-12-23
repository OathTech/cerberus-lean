# Which checks bought confidence on the customer branch?

**2026-12-23 · assessment and development checks.** The previous full run was
incomplete. It cannot certify the current candidate. The one-hour B9
timeout affected a test of the comparison harness. Extending the timer
alone would still leave a gap in what that test detects.

## Cost and scope

The earlier fast run took 71 minutes on the staged precursor of
`48fc09666` (parent `843fac706`). All 20 selected commands exited
successfully. Full mode then repeated Tier A on the clean commit
`48fc09666`. Its 43 attempted commands used about 199 minutes in total.
B9 timed out after 3,600 seconds. The run was stopped during B12 after
32 seconds. B13 through B17 never ran. The interrupted report still
says `running`. It is a record of attempts only.

| Earlier full run | Time | What it established |
| --- | ---: | --- |
| A1, unit script | 50.8 min | Includes shared checks before selection of a named test. The earlier fast run spent 42.5 minutes here. No per-step timing is available. |
| A15, calling conventions | 7.4 min | A passing baseline allowed two resource rows. For list sum and list reverse, all eight captures across both engines and conventions exited 137. There was no semantic result on those two programs. |
| B7, GCC | 32.4 min | Of 2,033 rows, 1,926 agreed on return values, 16 were triaged and 91 skipped. The new refusal on `smx_csmith_4.c` counts as a Lean crash skip. A separate exact refusal test checks that reason. |
| B8.2, killed-process classification | 13.3 min | Distinguishes actual cgroup OOM, bare signal, missing witness, grandchild death and native exit 137. Some tests feed a real 5 GiB allocator to an entire suite repeatedly. |
| B9, observation fault injection | 60 min | 59 of 95 groups completed. Six verify runs took about 10 minutes, five libc runs about 15, and seven completed immaculate runs about 29. These estimates use the times between case starts. |
| B10.1, pristine oracle | 5.2 min | 936 semantic agreements, 49 reviewed differences, 25 matching failures and two interface agreements. Compares fork OCaml with pristine OCaml. A matching failure establishes no successful execution. |

## Correctness issues

1. **A planted crash can go undetected.** In
   [the observation harness](../../scripts/test_observation_lanes.py)
   the crash variants target `g2-memcmp-uninit`. The accepted legacy
   case looks for a passing suite, a plant banner, a legacy warning
   anywhere and no `SHARED_CRASH`. The control with no crash injected
   already satisfies those conditions. I checked the control's output
   against that predicate. The target's own capture is a structured
   `ModelFailure` at `CerbMem.memcmpByte`, while another row supplies the
   warning. The accepted model variant also lacks a target-specific
   witness. These are checks of the acceptance logic. The interrupted
   run did not reach those two variants.
2. **Some validation disappears under Python optimization.** The
   stop-policy function uses 23 Python assertions. The release runner
   inherits the environment, including `PYTHONOPTIMIZE`. Use explicit
   failures or reject optimized execution before testing.
3. **A stable tree can still be dirty.** The
   [runner](../../scripts/release.py) compares pre/post source identity
   and external inputs. Its artifact check catches absent entries and
   errors but does not compare contents for every surviving entry.
   Require a clean named commit for landing and compare the identities
   of the actual binaries and inputs being attested. Allow a clearly
   identified staged development run. Never infer release readiness
   from the command status alone.

## Decision for the customer landing

[USER 2026-12-23] Use named inputs for fault injection in B9 and keep
the full A5, B4 and B5 comparisons. After development checks and two fresh
reviews, make one local candidate commit. Run Tier A once as part of the
full A+B validation on that commit. This avoids repeating Tier A before
the commit. Any merge still needs separate signoff on the results.

## Recommendations

- Keep the real semantic comparisons, build, drift and freshness checks,
  proof replay and axiom checks. Give generated sources, binaries and
  inputs one explicit identity throughout a certification run.
- Run each real suite once. Exercise every injected fault through the
  actual lane entry point on a small named fixture. Check the target
  capture, exact classification and a marker proving mutation. Include a
  disabled-mutation control that must fail. Preserve the differences
  between byte output, UB classification, abnormal exit and timeout.
  Retain a real capped allocation for each distinct OOM detection path.
- Time A1 by step before changing coverage. The
  [fuel scanner](../../scripts/check_no_fuel_numerals.sh) makes one Perl
  invocation per file per scan. Its 37 negative cases, indirection
  control, restored copy and real scan imply about 14,520 invocations
  on the 363-file inventory. Batch that traversal if measured worthwhile.
  A1 and B11 repeat the same failure-reach checks, about 36 seconds in B11.
- Keep a finite timeout. Measure the revised B9 before choosing it.
  During development run the affected executables directly. Make a
  single full run on the intended landing commit after review and signoff
  on the gate design. The existing [project rules](../CLAUDE.md) still
  apply until changed.
- Report the two A15 resource rows separately from completed comparisons.
  Their value is detecting a change in which engine reaches a limit. For
  semantic coverage, a smaller terminating list example in each convention
  would be more informative. Keep the existing resource pins in this stack.
- Keep B7 as an independent comparison. Report the reason for every new
  skip alongside the hit count. For the one new refusal, the exact test in
  [A1](../../scripts/check_compound_assignment_refusal.sh) is what checks
  the agreed behavior. A skip in B7 alone would tell us nothing about it.

## Changes tested on the work branch

[AGENT 2026-12-23] Preserve the old B9 full-corpus count at the
point of use. B4 now requires 127 passes with zero failures, including
the recorded call-point checks. The B9 fixture keeps its own exact
one-fixture, one-call, three-check requirement. The B7 ledger contains
2,033 rows, comprising 1,921 agreements, 16 triaged cases and 96 skips.
The B10 inventory now has 1,034 cases. These counts describe membership
before the full validation run.

The [release runner](../../scripts/release.py) now checks that full
validation starts on a clean commit. It checks for hidden index entries
and untracked files despite local Git display settings. LemLib must be
a separate, clean checkout at the manifest revision. An invalid initial
inventory stops dispatch. The runner compares all inventoried artifacts
before and after each run, identifies development trees, rejects optimized
Python and requires finite, positive timeouts. Its [tests](../../scripts/test_release.py)
cover a replaced file, an added inventory entry, dirty trees, optimized
execution and invalid deadlines. The standalone stop-policy tests also
refuse to run when Python would discard their assertions. The command
`python3 scripts/test_release.py -v` passed all 21 tests including the two groups added after review. Direct attempts
to start full validation on a dirty worktree or with infinite or undefined
timeouts stopped before dispatch.

The [fuel scan](../../scripts/check_no_fuel_numerals.sh) now strips comments
in a single process, resetting its state for each file. It filters files on
disk instead of expanding a large shell variable for every pattern. W2
selects rows containing `reconstructValue` before removing string contents.
Every W2 rule requires that name. The old and new readers emitted identical
rows for all 365 source files. One scan fell from 27.57 s to 0.91 s.
The revised self-test took 42.76 s. It caught
all 37 negative cases, passed the restored copy and still missed the
documented E5 indirection through an unrelated constant. These numbers
measure the scanner, not the whole of A1. Reproduce with
`/usr/bin/time -v scripts/check_no_fuel_numerals.sh` and again with
`--selftest`.

The [observation harness](../../scripts/test_observation_lanes.py) now
requires evidence of an actual change in output or status from each
injected engine and checks the lane's own exit code. The CI sweep normally
exits successfully on an output difference, which must appear in its sole
row as `STDOUT_DIFF`. For the shared crash the harness checks the target's classification,
exit status and stream hashes against that evidence. It decodes the precise
legacy, model and invariant payloads. The unmodified terminal control must
fail both positive crash checks when no injection took place.

The harness option `--fixtures` selects `t1_id` including `id(5)`,
`002-puts` and the pair `d3-s3-alignas-enum` and `g2-memcmp-uninit`.
The 24 affected groups ran in approximately 217 s in a development trial.
Each suite refuses this option's internal flag without both engine
overrides and `SKIP_BUILD=1`, or in combination with baseline recording
in either argument order. The original source pin for `scripts/common.sh`
correctly failed on the new guard. Removing only its definition reproduces
the old file byte for byte. The revised pin covers this guard and leaves
all driver and freshness checks intact. `scripts/check_fork_drift.sh`
passed all 109 source pins and 37 generated-file pins before the final
review. The conditional-pointer fix added one of each. The final check
matched 110 sources and 38 normalized generated diffs.
The ordinary invocations of A5, B4 and B5 retain the complete corpora.
The fault tests check the harness and cannot count as semantic evidence.

The complete trial of `python3 scripts/test_observation_lanes.py --fixtures`
passed all 95 groups across 16 entry points in about 564 s. That includes
23 controls expected to be accepted. The only group without an engine
mutation was the terminal control. The tighter process-status check
followed this trial. It accepted all 95 captures, rejected substituted
statuses 2, 124 and signal 9 on every group, and passed a fresh run of
the five CI cases (`--lane ci_sweep`). The 3600 s lane limit leaves
ample headroom for this version of B9. The ladder selects `--fixtures`.
Omit the flag to reproduce the longer, full-corpus fault tests.

After tightening flag handling, both `control` and `bytes` passed again
for all three affected suites. Reproduce in the project switch with
`python3 scripts/test_observation_lanes.py --fixtures --lane verify --lane libc_exec --lane immaculate --plant control --plant bytes`.
The final shell checks also passed with
`shellcheck -x -P scripts scripts/{test_immaculate,test_verify,test_libc_exec,check_compound_assignment_refusal,check_cli_refusals,check_no_fuel_numerals}.sh`.
After replacing the compound-assignment test's chained conditions with
explicit checks, `scripts/check_compound_assignment_refusal.sh` and
`scripts/check_compound_assignment_refusal.sh --inner` each passed all
119 cases before the audit, then 135 after the first review pass.
The final conditional-pointer inputs bring the total to 146.

For reproduction, `python3 scripts/release.py --list` shows membership.
`opam exec --switch=. -- ./scripts/ci_lean.sh --mode fast` selects A.
The same entry point without arguments runs A and B. To inspect the
observation issue, compare the targeted row's raw Lean stdout and stderr
with the suite-wide criteria in the `immaculate` control and legacy
variant of `scripts/test_observation_lanes.py`. Use
`--lane immaculate --plant control --plant crash-legacy` with that
script for a focused rerun. These timings describe the earlier machine
load and revision. To exercise the named inputs, add `--fixtures`.
