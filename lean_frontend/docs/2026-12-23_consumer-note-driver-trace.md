# Driver history in the Lean CLI and library

**2026-12-23 · customer item 3.** A program with many calls can keep old
memory values live through `driver_state.trace`. The CLI needs verdicts
and sometimes node labels. Neither reads the list of past memory and
function events. Library clients can inspect that list.

[AGENT 2026-12-23] Keep the library default and select the cheaper mode
at [the CLI execution boundary](../Main.lean). The OCaml driver always
prepends each event. The [Lean reader](../../frontend/model/lean_trace_mode.lem)
selects the behavior of [the same operation](../../frontend/model/driver.lem)
at all ten active sites. In `CerbUtils.cliTrace` mode it returns the old
list unchanged, including any events supplied by the caller. This leaves
the memory actions, branch choices, `--first`, `--call` and
`--trace-nodes` in place. There is no new command-line option.

## Updating callers

- Ordinary calls infer the low-priority `CerbUtils.libraryTrace` instance.
  The public [`runLinked`](../RunLinked.lean) keeps its argument list
  and uses that mode explicitly. For an explicit choice, call
  `RunLinked.withTraceMode CerbUtils.cliTrace` with the same remaining
  arguments. Both entry points retain the same input obligations.
- A named call requires a non-variadic function with integer parameters
  and a `signed int` result in the normal calling convention. A variadic
  definition needs a hidden argument even if there are no trailing
  values. Both entry points now report the unsupported signature
  explicitly through `driveCall`. Ordinary C calls are unaffected.
- In proofs or calls with explicit instance arguments, use
  `@drive fuel profile mode switches …`. Generated `driver_globals`,
  `driver2` and the lifted step functions put the new argument between
  profile and switches when both are present. The hand-written
  `@CerbCall.driveCall` and `@CerbCall.callFinish` take
  `fuel profile switches mode` first. Use `CerbUtils.libraryTrace` to
  keep the old behavior.
- When a result holds in either mode, quantify over
  `[tm : CerbUtils.TraceMode]`. See the [fuel exemplar](../test/Unit/FuelExemplar.lean).
  Its final theorem now covers both choices.

## Checks

From a built worktree, `scripts/capped lean_frontend/.lake/build/bin/run-digest-test 17 65536`
checks a real allocation and return starting from a nonempty trace. It
checks history order, the seed, the step count, the allocation address and
identical nonempty node labels.

A development comparison used the same Cabs inputs before and after the
change. All 16 runs agreed byte-for-byte on stdout, stderr and exit status.
These covered a two-call expression with unspecified call order, a direct
integer call, division by zero and a loop. The loop returned 42 twice
on each build. Peak RSS was 124824 and 124164 KiB before the change,
107240 and 106036 KiB after it. This is a measurement of one workload.

To repeat the memory comparison on each build, use a scratch directory
as `TMPDIR` and run the last command twice in an active project switch.

```sh
export LEAN_ABORT_ON_PANIC=1
cat > "$TMPDIR/calls.c" <<'C'
static int f(void) { int x = 41; return ++x; }
int main(void) {
    int x = 0;
    for (int i = 0; i < 20000; i++) x = f();
    return x;
}
C
scripts/capped _build/default/backend/driver/main.exe --runtime=_build/install/default \
  --nolibc --cabs-json "$TMPDIR/calls.c" > "$TMPDIR/calls.json"
scripts/capped /usr/bin/time -f '%e wall %U user %M KiB' \
  lean_frontend/.lake/build/bin/cerberus-lean --batch --first \
  --runtime _build/install/default "$TMPDIR/calls.json"
```
