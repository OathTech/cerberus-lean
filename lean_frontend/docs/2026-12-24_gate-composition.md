# Reducing repeated validation work

[USER 2026-12-24] Start with the [cost assessment](2026-12-24_validation-workflow.md#gate-composition-for-discussion).
Cut repeated fault injections and duplicate checks. Measure A1 before
changing its coverage.

## What the candidate checks

[AGENT 2026-12-24] The [ladder](../../scripts/LADDER.md) contains 19
Tier A and 26 Tier B commands. The nine Tier C reports are unchanged.

* A12 replaces A12.1 and A12.2. Compare the engines once on all 18
  cases. Use those observations for the altered expectations and the
  ordinary committed-file comparison. Keep all 14 fault and CLI cases.
  The modes for recording, testing and reading another file are exclusive.
  For a refusal, check the diagnostic and both CLI exit codes (124 for
  Cmdliner, 2 for Lean). Preserve the signal status on a real timeout.
* A1 already runs both former B11 commands, including a fresh reachability
  probe. Keep them there. No register entry changed. A1 prints the cost and
  exit status of each step in its [normal log](../REFERENCE.md#unit-executables-and-row-1-gates).
* A14.1 keeps six unmodified PNVI cases for the control and seven baseline
  mutations. Nine engine overrides now run on one input each. The switch
  and refusal cases use the pointer and bounds examples, the crash cases
  use the provenance example, and both Error cases use `073-exit.libc`.
  Require each diagnostic on its target. Missing-engine and empty-selection
  checks remain. This reduces the selected rows in the nine runs from
  54 to nine. A14.2 still compares the full corpus.
  Both runs reject invalid or resource-limited default oracle captures.
  Those captures previously counted as a change caused by the switch.
  The switch probes now require differing observations, and the Error
  probe checks the injected payload.
* B8.2 uses the real oracle with a Lean stub on `002-puts` and
  `g1-ge-funptr`. Both must fail comparison with exactly the named KILL
  result. Decode the libc oracle in both probes, since a broken oracle
  can also cause DIFF. Require Lean's exit-137 diagnostic for the signal
  control and the expected baseline deviation for the immaculate probe.
  Read the actual status and memory counter alongside the classification. Keep the CI,
  URI, chvalid, direct and descendant breaches, missing counter and native
  exit 137. The selector requires a Lean override and the real oracle.

The two affected B8.2 suites used to try the allocator on 150 C inputs.
They now try it on two. This trades the old suite-wide absence-of-match
check for exact assertions on the two relevant classification paths.
New paths need a separate witness. A5 and B5 still run all their real
programs. B9 keeps its own fixtures and two-override guard.

The [shared helpers](../../scripts/common.sh) behind the updated drift
pin validate the two suites' options and refuse baseline recording with
substitute drivers. B8.2 and B9 already select `SKIP_BUILD=1`. Their
libc and immaculate fixtures now check executables and generation stamps
instead of rebuilding on every invocation. B8.2 checks the real oracle's
freshness. B9 checks both real drivers behind the wrappers. The full
comparisons still build both drivers.

## Focused checks

From a built and provisioned worktree, put the local switch on the path
and run the following commands under the usual memory cap.

```bash
(
    set -eu
    ./scripts/test_kill_plant.sh
    ./scripts/test_pnvi.sh --selftest
    ./scripts/test_address_space.sh --selftest
    ./scripts/test_libc_exec.sh --selftest
    ./scripts/check_failure_reach.sh --selftest
    ./scripts/check_failure_reach.sh
    ./scripts/check_fork_drift.sh
    ./scripts/check_fork_drift.sh --selftest
    BASE=extra CUR=other python3 scripts/test_observation_lanes.py \
        --fixtures --lane immaculate --lane libc_exec --plant control --plant lean-exit2
)
```

The last command also checks a failure found during development. Bash
preserved an inherited scalar as a row named `0` in an associative
array. The immaculate harness now initializes both comparison tables
explicitly. A normal passing comparison and a deliberate driver failure
must both receive their expected outcomes.
