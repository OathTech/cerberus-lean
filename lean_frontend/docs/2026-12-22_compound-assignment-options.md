# Which compound assignments should Cerberus refuse?

[USER 2026-12-22] The branch stays off mainline pending a comparison
of ways to handle compound assignments whose destination may change.

[AGENT 2026-12-22] **Proposal for discussion.** Extend D13 when a call
could change the destination or any value needed to locate it. On the
measured inputs this would stop one program that gets a false abort and
one program that currently matches GCC. The more selective version below
could keep the latter at the cost of another assumption about aliases.
The [reviewed code](2026-12-22_customer-premerge-review.md) at
`98a9bf22e` still uses the original D13 rule.

## Why cover fixed destinations too?

The [examples in tray 61](upstream-tray/61-compound-assignment-duplicates-left-operand.md#when-the-right-operand-changes-the-address)
show two independent mistakes. All three engines agree on the wrong
outcomes. Neither depends on the [D22 shift promotion change](2026-12-21_compound-shifts-record.md).

| Case | What C permits | Additional observations |
| --- | --- | --- |
| `a[i] <<= f()`, starting at `{1,3}`, with `f` changing `i` and returning 1 | Either element can double. The product stays 6. | Products 2 and 18 from reading and updating different elements. |
| `(x <<= 1LL) + f()`, with `f` resetting `x` from 3 to 2 | The call can precede or follow the update. | The call can occur between load and store. A test allowing 44 or 26 also gives 66. |
| [GCC PR c/58943](../../tests/gcc-torture/breakdown/success/pr58943.c), `x[0] \|= foo()` | Both bits set by the two operations survive. The test returns 0. | Five returns of 0 and four false aborts per engine and convention. |

The third example already has a [recorded engine match](validation-foundations-evidence/final-reporting-summary.json).
The matching behaviors include the abort. An address-only refusal, or
evaluating the address just once, leaves both fixed-destination examples
open. See [C11 6.5.16.2 ¶3](../../tools/n1570.html#6.5.16.2p3) and
[6.5.2.2 ¶10](../../tools/n1570.html#6.5.2.2p10).

## Estimated loss of coverage

The table gives derived counts of inputs that reach Core and would
acquire an additional refusal. The populations overlap. Counts exclude
later failures caused by losing a dependency. For Csmith the second
number counts affected programs that agreed with GCC in B7 on this commit.

| Candidate rule | Direct (4,270) | Tier B oracle (992) | Library and pKVM (22) | Csmith (1,665) / GCC agreements (1,659) |
| --- | ---: | ---: | ---: | ---: |
| Any potentially overlapping call | 27 | 21 | 4 | 787 / 782 |
| Same, only when locating the destination reads a value | 0 | 0 | 0 | 36 / 36 |
| Exempt private automatic objects, include the destination | 3 | 0 | 0 | 716 / 712 |
| Also exempt simple nonwriting internal helpers | 1 | 0 | 0 | 311 / 308 |
| Follow possible writes to address inputs alone | 0 | 0 | 0 | 0 / 0 |
| **Follow possible writes to address inputs or destination** | **1** | **0** | **0** | **1 / 1** |
| Also treat reads as conflicts | 1 | 0 | 0 | 2 / 2 |
| Possible writes, further exclude certain indirect stores | 1 | 0 | 0 | 0 / 0 |

The first rule would stop the staged libc build at `stdio.c`,
`string.c` and `uio.c`. It also catches three updates to a local length
in libxml2's `uri.c`. The table understates the downstream cost of that
rule. Exempting private scalars alone would still affect
`tests/libc_exec/024-ctype-battery.c`. The private-object rules allow a
local array used only through direct subscripts.

The recommended rule's one direct hit is the false abort in PR c/58943.
The Csmith hit is [small_mix/csmith_4.c](../../tests/csmith/small_mix/csmith_4.c),
line 74. Two nested updates touch `g_102[2]` and `g_62`. A reachable
function, `func_26`, writes through `p_27`. The analysis cannot rule out
an alias. B7's `smx_csmith_4.c` currently returns 121 with both GCC and
Lean. The separate exhaustive corpus already skips it. Treating every
read as a conflict adds [small_arrays/csmith_65.c](../../tests/csmith/small_arrays/csmith_65.c)
where `func_13` reads the index `g_21`.

The last row changes only the treatment of indirect stores through
unknown pointers. The experiment excludes a store only for an internally
linked object defined in this translation unit, with no exposed address
anywhere in the unit and no indication of pointer fabrication or opaque
writes. Direct writes, external calls and unresolved calls still count.
The two Csmith destinations qualify. The GCC failure still triggers.
This variant passed 15 extra checks including recursion, addressing an
array element, decay, escaped members, a global pointer initializer,
a later escape, a callback and an integer-to-pointer cast. It depends
on how Cerberus treats pointer provenance and extensions. I would keep
the more conservative rule unless there is a concrete need for this
extra precision.

## Proposed rule in the shared model

1. Keep the existing [D13 left-operand test](2026-10-29_compound-assignment-refusal-record.md).
   Inspect the surrounding typed Ail before
   [translation](../../frontend/model/translation.lem) rewrites the
   compound assignment. Cover every `op=` and prefix increment and
   decrement. Postfix uses a different operation.
2. Collect the destination and every lvalue-to-rvalue conversion used
   to compute its address. Use symbol identity. For `a[i]` watch the
   array and `i`. For `*p` watch the pointer and the possible pointees.
   Group direct members and subscripts by base object. Treat an unknown
   base as potentially overlapping any nonprivate write.
3. Collect calls on the right and in other operands that can overlap
   this update, including other arguments and the function designator.
   A call body follows its own arguments. Respect the ordering within
   comma, `&&`, `||` and conditional expressions while checking for
   siblings outside them. Skip unevaluated operands and unselected
   generic associations. A prepass must see initializer expressions,
   nested calls and the constant-expression path too.
4. Exclude automatic objects and parameters whose addresses cannot
   escape. Count taking a member or element address as exposing its
   base. For directly resolved internal functions, collect writes and
   follow callees transitively, handling cycles. Treat unresolved
   stores, external and indirect calls and unsupported effects as
   possible writes. Refuse on intersection with the watched objects.
5. Also refuse observable reads used to compute an address, such as a
   volatile subscript. A volatile destination by itself does not
   involve a second volatile load. If a separate initializer can write
   while this address depends on a read, stop conservatively. The
   [initializer ordering error](upstream-tray/107-initializer-list-order.md)
   also occurs without any compound assignment and needs its own fix.

An illustrative diagnostic would include the operator's source location
and this reason.

```text
refused - compound assignment whose destination or address input may change during evaluation
```

This is a static test. It can stop unreachable code, an innocent
external helper or a program that would have genuine undefined behavior.
The experiment observed 35 positives among 87 small probes, including
all 25 designated hazards. It kept all 24 designated controls. Ten
additional flags included dead code, apparent aliases and true races.
The two argument conventions gave identical flags. These probes test
examples, with no claim of soundness for arbitrary C. In particular,
qualification was checked only where it survived in typed Ail. Atomic
operations, concurrency, extensions and unusual pointer models need
separate analysis.

## Why the obvious translation change is risky

I tried a disposable OCaml translation for non-atomic integers. At the
`AilEcompoundAssign` arm it evaluated the address and right argument
once, unsequenced, then used
[`seq_rmw`](../../frontend/model/core_aux.lem) with forwarding to
compute and store the result from the old value. It reused the original
arithmetic and store conversion. This preserves the two allowed array
states and the two sibling-call orders. It removes the false aborts
from PR c/58943. All 20 non-libc compound arithmetic controls, including
all ten D22 cases, retained their observations under both conventions.

It also **loses genuine unsequenced conflicts**. For example, try
each program with `cerberus --nolibc --exec --batch --mode=exhaustive`.

```c
int main(void) { int x = 3; x += (x = 2, 1); return x; }
```

```c
int x = 3;
int f(int y) { return 1; }
int main(void) { x += f(x++); return x; }
```

The left value read conflicts with the ordinary assignment or argument
increment ([C11 6.5 ¶2](../../tools/n1570.html#6.5p2)). The experiment
moved that read past a sequence point. It gave 3 and 5 respectively
where all three original engines give `UB035_unsequenced_race`.
Of 59 probes in scope per convention, 30 retained their observations
and counts, five changed multiplicity alone and 24 changed the set of
answers, including six lost UB results. Core typechecking accepted
all 59. Forwarding also has explicit unsupported paths for CN and BMC.
I would leave the semantic repair with upstream.

## How to check these estimates

Use a [provisioned build](2026-12-22_customer-correctness-validation.md#repeating-the-checks)
on `98a9bf22e` with the local opam switch active. Run the following in
Bash from the repository root with a fresh project scratch directory.

```bash
set -euo pipefail
export TMPDIR="$PWD/.tmp"
mkdir -p "$TMPDIR"
driver="$PWD/_build/default/backend/driver/main.exe"
runtime="$PWD/_build/install/default"
file=tests/gcc-torture/breakdown/success/pr58943.c
scripts/capped "$driver" --runtime="$runtime" --ast=ail --pp=core "$file" > "$TMPDIR/pr58943.ail-core"
scripts/capped "$driver" --runtime="$runtime" --cabs-json "$file" > "$TMPDIR/pr58943.json"
scripts/capped "$driver" --runtime="$runtime" --exec --batch --mode=exhaustive "$file"
```

For Lean, use the matching `libc__024*.{normal,inner}.lean.command`
under the A15 observations directory. Replace the final program JSON
argument with `"$TMPDIR/pr58943.json"` and remove `--first`. Preserve
all twelve `--libc-tu` arguments, runtime, library and switches. A run
without libc cannot resolve the test's abort function.

The table estimates static refusals. It does not measure a patched
release. I used disposable OCaml observers linked against the staged
front end. To reconstruct the counts, examine the typed Ail returned
by `c_frontend_and_elaboration` in
[`backend/driver/main.ml`](../../backend/driver/main.ml), before Core
passes. Walk each successful unit's object definitions, functions and
static assertions. Use `--pp=core` to decide success and the algorithm
above for each `AilEcompoundAssign`. Mark calls from sibling subtrees
at unordered operators and initializer lists. Record `AilErvalue`
inside the left expression separately from the destination. Exclude
postfix. Count an input once if any site triggers. For the simple
helper variant stop after one level of known nonwriting callees and
allow known pure integer operators on parameters and constants.
Compare affected Csmith filenames with the current B7 results.

- The direct survey took all `.c` files in `tests` outside
  `tests/csmith`, plus `lean_frontend/corpus` and the provisioned
  `cn/tests/cn`, each with `--nolibc`. Of 6,729 files, 2,373 exited 1
  both initially and when retried with
  libc, 83 exited 125 and three memory-scale probes timed out at
  eight seconds. Those three had no compound or prefix operation in
  Cabs. They remain timeouts.
- For the oracle survey use the 1,012 fork commands from the Tier B
  `--with-lean` report. Replace execution, program arguments and Core
  typechecking with `--pp=core` while keeping the translation units,
  preprocessing and library flags. Sixteen exited 1 and four exited 125.
- For libraries and pKVM use [libxml2 preparation](../../scripts/libxml2_prep.sh)
  for `uri.c`, its harness, `xmlstring.c`, `xmlmemory.c`, `globals.c`
  and `chvalid.c`. Run the four [pKVM harnesses](../../tests/census/pkvm)
  with their allocator units and `--switches=PNVI_ae_udi`. Include
  the twelve [libc units](../../scripts/libc_prep.sh). All 22 succeeded.
- Stage the 1,669 Csmith files with the prefixes and header
  substitution from [the corpus script](../../scripts/test_csmith_corpus.sh).
  Use `--nolibc`. Three exited 125 and one exited 1.

The survey used the default convention. I re-elaborated all 839
candidate inputs with the detailed observer and compared site and
call classifications. The observer produced byte-identical Core to
the unmodified driver on a 60-site control in both conventions.
The further indirect-store exemption can only remove flags. I
rechecked both affected inputs under that variant. A source scan
cannot predict how often a customer workload will hit the rule.

## Follow-up

The [D13 implementation record](2026-12-22_compound-assignment-refusal-record.md)
gives the measured effects of the selected rule. The estimates above
describe the original experiment.

## Proposed validation

Make the refusal in shared Lem with a source location and a reason.
Follow D13's immediate error path so the constant-expression evaluator
cannot discard a recorded diagnostic. Regenerate both engines,
exercise the overlapping and sequenced examples in both conventions
and check the exact refusal text and location. Retain the current
D13 witnesses and explicitly revisit its volatile-index control.
Check failure reachability, drift, pristine differences and the
effect on the GCC agreement register before changing any expectation.
Document the contract change in a consumer migration note. Revalidate
and review the implementation separately.
