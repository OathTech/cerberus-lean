# Why A15 runs out of memory on two three-node lists

[AGENT 2026-12-24] The [sum](../corpus/p07_list_sum.c) and
[reversal](../corpus/p08_list_reverse.c) each traverse a three-node
list. Both declare a static arena of 1,048,576 nodes but use only
slots 0, 1 and 2. The full arena is initialized before either list
function runs. Reducing just the capacity removes the resource
failure. This investigation left the engines, fixtures, baseline and
gate unchanged.

## What A15 checked before the change

The [baseline](../../tests/inner_arg_temps/baseline.json) at `638ea91b0`
had 189 rows. Only these two were resource rows. A15 gives each ordinary
process 4 GiB and 30 seconds. For these cases, it expected the switched
executions to hit a bound and repeated both engines in Normal mode as
failure controls. The baseline grouped a cap hit and a timeout together.
It rejected a completed comparison. The
[earlier full run](2026-12-24_consumer-note-refinedc-equations.md#review-and-validation-results)
recorded eight exits of 137 and no result for either program.

## Where the memory goes

1. The [tentative definition](../../frontend/model/cabs_to_ail_effect.lem#L2757)
   becomes a [zero initializer](../../frontend/model/cabs_to_ail_aux.lem#L124).
   The [constant translator](../../frontend/model/translation.lem#L217)
   maps over the whole array. The resulting Core creates the object and
   stores an explicit array value.
2. A node occupies 16 bytes on the tested profile. The 16 MiB C array
   means 16,777,216 byte addresses in the concrete model.
   [OCaml allocation](../../memory/concrete/impl_mem.ml#L1197) and
   [store](../../memory/concrete/impl_mem.ml#L1565) build lists of bytes
   and insert them into an address map. Lean likewise
   [allocates](../CerbMem.lean#L2317), [serializes](../CerbMem.lean#L714)
   and [writes each byte](../CerbMem.lean#L2151).
   Peak usage includes the live Core terms, lists and maps.

The measurements below use the drivers from `753c483f6`. Only a
Markdown landing record separates that revision from `638ea91b0`.
The Lean binary matched the rebuilt one byte for byte. The OCaml
binaries matched after accounting for the version, date, build ID
and debug information.

Derived peak RSS in MiB for the sum with `inner_arg_temps`, measured
with GNU time. Each completed run produced two `Specified(0)` results.

| Arena slots | OCaml | Lean |
| ---: | ---: | ---: |
| 4 | 44 | 80 |
| 4,096 | 63 | 99 |
| 32,768 | 211 | 240 |
| 131,072 | 701 | 730 |
| 262,144 | 1,354 | 1,382 |

For a control, keep just the struct declaration, the static array of
131,072 nodes and `int main(void) { return 0; }`. Even this unused
array took 717 MiB in OCaml and 730 MiB in Lean. Removing the array took
those peaks down to 43 and 81 MiB. The list algorithm, its pointer
updates and the second trace are unnecessary to reproduce the cost.

## Full-size replay

With the same A15 commands, Cabs inputs and exhaustive mode, a
diagnostic allowance of 16 GiB and 180 seconds per execution let all
eight runs complete. Derived results for the original files follow.
Peak RSS is in MiB. Time is elapsed seconds. Counts are per engine.

| Program | Convention | OCaml peak | OCaml time | Lean peak | Lean time | Traces |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Sum | Inner | 5,418 | 20.58 | 5,321 | 22.59 | 2 |
| Sum | Normal | 5,284 | 20.31 | 5,321 | 22.28 | 2 |
| Reverse | Inner | 5,409 | 20.41 | 5,322 | 22.78 | 1 |
| Reverse | Normal | 5,276 | 20.38 | 5,322 | 22.65 | 1 |

The complete ordered observations matched within each mode. All were
`Specified(0)` with empty stdout and stderr and no blocking. Every peak
exceeded 4 GiB. This time all ran within 30 seconds. An
[earlier replay](2026-12-22_customer-correctness-validation.md#resource-failures)
also hit the time limit with 16 GiB.

All four OCaml Core dumps completed at 4 GiB and 30 seconds, producing
about 97.5 MB of text each. Both Normal dumps matched the pinned hashes.
Lean's `--pp-core` signature output also completed within those limits.
The two printers expose different amounts of information.

## Recommendation

[AGENT 2026-12-24] Keep the [frozen corpus](../corpus/README.md) intact.
In A15, replace the two resource rows with explicitly named four-slot
execution witnesses derived from those files. Require exactly one
matching capacity definition. Leave every other byte unchanged.
Three slots are live and the fourth stays unused. Sum follows slots
1, 2, 0 and checks that 4 + (−1) + 7 gives 10. Reverse starts with
slots 2, 0, 1 and checks the sequence 3, 2, 1 followed by a null link.
Neither sample inspects the numerical values of the addresses.

Use [`Row(expected=0)`](../../scripts/inner_arg_temps_lane.py) for
each. Merely shrinking a successful ordinary corpus row would lose
Normal mode. The expected-value path runs all four combinations,
compares full ordered observations within each mode, compares the
oracle's sets between modes and requires a complete zero result.

With four slots, the printed aggregates and all functions including
`main` matched the [sum](../../tests/corpus/p07_list_sum_funs.core)
and [reversal](../../tests/corpus/p08_list_reverse_funs.core) pins in
Normal mode. In switched mode the same sections were byte-identical
between full and reduced inputs. The globals differ. The eight reduced
executions took under a second combined and returned the same ordered
observations as the originals.

Native GCC returned zero on both original and reduced inputs. Changing
the expected sum to 11 or the final expected reversed value to 0 made
all four combinations return 1 or 3 respectively. Both wrong answers
were rejected. Injected Normal-only output drift, a dropped sum trace,
a Lean-only timeout and timeouts on every side were also rejected.

The existing [A1 quotation round trips](../test/CoreQuote/CoreQuoteRoundTrip.py#L285)
and [B4 dump and function checks](../../scripts/test_verify.sh#L244)
still use the million-slot inputs. Neither checks full-size execution.
Full-size execution took 172 seconds for these two samples alone.
Changing only the budget would have left the old baseline rejecting
success.
An engine fix for large arrays would need to preserve the semantics of
zero initialization, padding and pointer provenance in both models.

## Decision

[USER 2026-12-24] Use the four-slot witnesses for A15 and keep the
million-slot runs as a separate performance measurement. This preserves
the full-size translation checks and makes wrong execution results
observable in the routine gate. See the
[lane instructions](../VALIDATION.md#the-inner_arg_temps-differential-lane)
for current commands.

## Reproduction

From a built worktree with GNU time and a project-local `TMPDIR`, run
the following diagnostic. Each capture goes through `scripts/capped`.
It defaults to four slots. Export `A15_SIZE=original` for the larger
budget or choose one of the intermediate sizes below. This exercises
only the two rows and leaves the baseline alone.

```sh
python3 -B - <<'PY'
import os, sys, tempfile
from pathlib import Path
sys.path.insert(0, 'scripts')
from inner_arg_temps_lane import ROOT, Row, Runner, require

size = os.environ.get('A15_SIZE', '4')
require(size in ('4', '4096', '32768', '131072', '262144', 'original'), size)
full = size == 'original'

class Timed(Runner):
    def capture(self, label, command, seconds=30, cwd=ROOT):
        stats = self.out / 'stats'
        cmd = ['/usr/bin/time', '-o', stats, '-f', '%M KiB %e s', *command]
        prefix = super().capture(label, cmd, 180 if full else seconds, cwd)
        print(label, stats.read_text().strip())
        return prefix

with tempfile.TemporaryDirectory(dir=os.environ['TMPDIR']) as d:
    runner = Timed('_build/default/backend/driver/main.exe',
                   'lean_frontend/.lake/build/bin/cerberus-lean', d)
    runner.env['CERB_MEM_MAX'] = '16G' if full else '4G'
    for stem in ('p07_list_sum', 'p08_list_reverse'):
        src = Path('lean_frontend/corpus') / (stem + '.c')
        if not full:
            old = b'#define ARENA 1048576\n'
            raw = src.read_bytes()
            require(raw.count(old) == 1, 'unexpected arena declaration')
            src = Path(d) / src.name
            src.write_bytes(raw.replace(old, f'#define ARENA {size}\n'.encode()))
        runner.row(Row('probe/' + stem, src, expected=0))
PY
```
