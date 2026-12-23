# D13 extension for compound updates

> **2026-12-23 update.** The [combined candidate](2026-12-23_customer-candidate.md)
> covers the subsequent Lem migration, atomic conversions and wider
> initializer refusals. The results below describe the earlier revision.

[USER 2026-12-22] Extend the shared refusal to compound assignments
whose address or destination can change during evaluation. Where a
straightforward correction is unavailable and the input can be refused,
stop with a diagnostic. The new audit is deferred and landing
remains on hold. Validate this change on the existing Lem pin before
starting the Lem migration in a separate worktree based on it.

[AGENT 2026-12-22] Use the [targeted rule](2026-12-22_compound-assignment-options.md)
that follows writes. Keep the conservative treatment of indirect stores.
The extra exemption studied there would depend on assumptions about
how a pointer was acquired. No ordering rule or arithmetic operation
changes in this work.

## What went wrong

The [backlog review](2026-12-22_customer-premerge-review.md) identified
a defect shared with pristine. For `a[i] <<= f()`, the duplicated left
operand can select two different elements when `f` writes `i`. With
`{1, 3}`, doubling either element leaves the product 6. The old model
also gives 2 and 18. Even a single fixed object is vulnerable. In
`(x <<= 1LL) + f()` a call writing `x` can run between the load and
store. The old model adds 66 to the permitted observations 44 and 26.
[Tray 61](upstream-tray/61-compound-assignment-duplicates-left-operand.md)
has the sources, clauses and reproduction commands.

An attempted single read-modify-write translation also suppressed real
unsequenced conflicts. The [experiment](2026-12-22_compound-assignment-options.md#why-the-obvious-translation-change-is-risky)
is separate from this change. Preserve the existing D22 promotions,
the ordinary assignment and postfix paths, and the original
[left-operand diagnostic](2026-10-29_compound-assignment-refusal-record.md).
An upstream replacement must evaluate the lvalue once, preserve the
permitted orders relative to calls and still report genuine UB035.

## Where the check runs

The [shared model](../../frontend/model/translation.lem) checks typed
Ail immediately before whole-program translation. The
[constant-expression evaluator](../../frontend/model/mini_pipeline.lem)
checks its typed expression before its separate translation. There
are no internal function summaries on that path. Both entry points
use the existing immediate `error` mechanism. An error recorded in the
elaboration state can be discarded by the mini-run. The original
syntactic test stays at `AilEcompoundAssign`. A mixed case such as
`a[i++] += f()` keeps that test's reason.

1. Summarize each expression and statement. Collect stores, calls,
   automatic objects, exposures and potential updates. For each
   update keep its operator location, destination and loads involved
   in locating the destination. Direct members and subscripts use the
   base symbol, including for multidimensional arrays. Scan both
   operands of a subscript. A volatile or atomic address read suffices
   for refusal. Loading a volatile destination once does not. The qualifier
   of a volatile array can disappear during decay. Carry that
   possibility through subscripts and pointer arithmetic until an
   lvalue-to-rvalue conversion reads the element.
2. At unordered operators compare updates with calls in the other
   operand. Preserve those calls for outer expressions. A function
   body follows its own argument evaluations, but the arguments and
   designator can interfere with one another. Keep comma, `&&`, `||`
   and `?:` boundaries. Follow the selected generic association and
   skip unevaluated operands in this pass. For initializer peers,
   conservatively pair any store with an update whose address uses
   a load. [Tray 107](upstream-tray/107-initializer-list-order.md)
   remains open for other initializer orders.
3. Filter private automatic objects and parameters over the **entire**
   function. An explicit address or escaping array decay exposes the
   base. A string literal has static storage. For `&*e` scan `e`.
   In particular `&p[i]` can expose an array but reading `i` here
   does not expose `i`. An unclassified exposure prevents the private
   exemption. Use Ail symbol identity, including through shadowing.
4. Traverse competing calls with a visited set per update. Trust a
   summary only for a direct, internally linked definition with no
   library redirection. Consider indirect stores and unknown effects
   possible writes to visible objects. A watched unknown location
   can overlap any visible write. Stop at a conflict and report the
   operator location and reason.

This is a static screen. Dead code, different fields of the same
object, disjoint pointers or harmless external helpers can trigger it.
It relies on the ordinary sequential C model of private automatic
storage. It does not settle fabricated pointers, concurrency, general
atomic semantics or extensions. The [consumer note](2026-12-22_consumer-note-compound-assignment.md)
describes the diagnostic, compatibility and source-level choices.

## Reproducing the focused checks

Use a [provisioned build](2026-12-22_customer-correctness-validation.md#repeating-the-checks)
on this branch, with the local opam switch active, `TMPDIR` in the
worktree and core dumps disabled.

```bash
scripts/capped scripts/check_compound_assignment_refusal.sh --selftest
scripts/check_fork_drift.sh
scripts/check_fuel_forms.sh
scripts/check_failure_reach.sh
```

The [row 1 script](../../scripts/check_compound_assignment_refusal.sh)
includes all ten operators. The 82 cases passed on the regenerated
drivers under both conventions. All five deliberately broken driver
pairs produced the expected failure counts. Fabricated answers on both
sides caused 102 failures, a fixed Lean answer 82, unconditional
refusal 31, losing the abort status 54 and altered text 51.

- 18 existing syntactic refusals and a case with both a side effect
  in the left operand and a competing call.
- 32 additional refusals including transitive and recursive calls,
  argument and designator order, initializer peers, escapes, nested
  subscripts, volatile and atomic reads, GCC PR c/58943 and the exact
  staged Csmith source. Each pins the full text and location on both
  engines, OCaml's 125 and Lean's 134.
- 27 defined controls including private objects, sequencing, a volatile
  destination and unevaluated expressions. Three cases require
  `UB035_unsequenced_race`, including the assignment and argument
  conflicts lost in the experimental translation. The bit-field
  rejection remains unchanged.

A wider comparison exposed three missed refusals in the first version. Both drivers
still produced `Specified(2)` for a volatile array element used as an
index, the same access via a struct member, and an element of an array
of volatile pointers. [Array decay](../../frontend/model/ail/genTyping.lem)
uses [`array_coercion`](../../frontend/model/ail/ailTypesAux.lem),
which returns an unqualified pointer target. Looking only at the type
of the loaded lvalue missed all three reads. The corrected check keeps
the original array qualifier for this purpose. It leaves the
[separate array-typing decision](../TODO.md) open. Row 1 includes those
three cases, a multidimensional array, pointer arithmetic and an
accepted update to a volatile array element.

For the original [PR c/58943](../../tests/gcc-torture/breakdown/success/pr58943.c)
with libc, follow the [comparison recipe](2026-12-22_compound-assignment-options.md#how-to-check-these-estimates)
using the matching normal or `inner_arg_temps` dump and all 12
metadata units. In each convention both engines previously returned
zero five times and 127 with `SIGABRT` four times. Both now refuse
at `16:8`. The same refusal occurs before linking in the focused check.

For [Csmith](../../tests/csmith/small_mix/csmith_4.c), reproduce the B7
staging and compare against a native execution.

```bash
set -euo pipefail
stage=$(mktemp -d "$TMPDIR/d13-check.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
cp tests/csmith/{csmith_cerberus.h,safe_math.h} "$stage/"
src="$stage/smx_csmith_4.c"
sed 's|#include "csmith.h"|#define CSMITH_MINIMAL\n#include "csmith_cerberus.h"|' \
    tests/csmith/small_mix/csmith_4.c > "$src"
gcc -std=gnu17 -O0 -o "$stage/native" "$src"
for attempt in 1 2; do
    rc=0
    "$stage/native" || rc=$?
    echo "$rc"
    test "$rc" = 121
done
cp tests/minimal/001-return-literal.c tests/coverage/compound/compound-013-shr-wide-count.c "$stage/"
SKIP_BUILD=1 scripts/capped scripts/test_gcc_oracle.sh --write-baseline="$stage/results" "$stage"
```

The three-file diagnostic subset uses exhaustive mode. Its derived
classifications are one agreement, one shift UB and one
`SKIP_LEAN_CRASH`. The first attempts failed the runner's nonempty
comparison requirement until the defined control was included.
The regular B7 Csmith run uses `--first`. Both modes refuse the staged
program at `75:18`. A reachable store through `p_27` in `func_26` could
overlap a nested update to `g_102` or `g_62`. The original source is
one line shorter. GCC and the old Lean first trace give 121.
[One B7 expectation](../../scripts/gcc_oracle_baseline.txt) moves from
`AGREE` to `SKIP_LEAN_CRASH`. The runner groups panics by status.
Row 1 separately requires this diagnostic, including in Lean's
`--first` mode. No other B7 row, comparison rule or pristine exception
changes. The exhaustive Csmith corpus already skipped this program.

## Generated changes and trust boundary

Regenerate both outputs with `make prelude-src lean-prelude-src` under
the project switch. Compare the earlier and current worktrees after
generation at the same Lem pin. The [drift register](../../scripts/fork_drift_manifest.txt)
changes only `translation.lem`, `mini_pipeline.lem` and the normalized
OCaml diff for each. The model introduces the analysis and threads
an elaboration check through `translate_program` and
`evalIntegerConstantExpressionAux`. The indentation of the body of
`translate_program` changes in Lean after adding the bind. Comparing
tokens with the previous generation isolates the inserted bind.
`Translation_auxiliary.lean` also opens the new `compound_order` type.
A first drift check failed because a field named `updates` changed the
generated names of unrelated CN binders. Renaming that field in Lem
restored `cabs_to_ail.ml` and `Cabs_to_ail.lean`. The existing drift pin stands.

The three recursive workers take the existing caller fuel and stop
directly at zero. The fuel check classifies all three outside the
execution closure. It reports 67 measured, 13 absorbing, 11 ambient
outside that closure and zero ambient inside. The failure-reach
register remains at 235 sites.

The first staged Tier A run failed in A1. I omitted the three new
wrapper proofs from `Unit.TotalityProofTest`. The fuel-forms classification
alone does not check the set of wrappers. Compare
`python3 scripts/gen_fuel_parametricity.py --emit` with that file.
The expression and statement workers take the caller's instance as well
as the explicit budget. The conflict worker takes only the budget.
With the three proofs in place, the unplanted controls still failed.
They expected 17 wrappers. The generated definitions and the proofs now
have 20. Both positive counts in the self-test reflect those three
additions. The checks of missing and unexpected wrappers are unchanged.

Part 1 checks all 20 equalities for arbitrary fuel by definitional
equality. `Unit.TranslationFuelTest` separately requires all four D13
workers to reduce to the opaque fuel stop at zero. These equations make
no claim of fuel sufficiency or soundness of the analysis.

The [translation fuel checks](../../scripts/test_translation_fuel.sh)
test the frontend boundary. The prepass can reach zero before the
original translation. The two added inputs have the same 193 internal
functions and a compound update in an unused function. They differ
only in the callee of that update. At fuel 128 the short chain succeeds
and the long chain must abort with a fuel error. At 100000 both return 0.

For the focused axiom check run `../scripts/lean_probe.sh` from
`lean_frontend` on this file. All 15 checks used subsets of
`propext`, `Classical.choice` and `Quot.sound`.

```lean
import Translation
import Mini_pipeline
import Unit.TranslationFuelTest
#print axioms TranslationFuelTest.compound_lhs_zero_boundary
#print axioms TranslationFuelTest.compound_expression_zero_boundary
#print axioms TranslationFuelTest.compound_statement_zero_boundary
#print axioms TranslationFuelTest.compound_conflict_zero_boundary
#print axioms compound_expression_lemFuel_zero
#print axioms compound_statement_lemFuel_zero
#print axioms compound_conflict_lemFuel_zero
#print axioms compound_expression
#print axioms compound_statement
#print axioms compound_conflict
#print axioms check_compound_sites
#print axioms check_compound_program
#print axioms check_compound_constant
#print axioms translate_program
#print axioms evalIntegerConstantExpressionAux
```

An earlier constraint check can reject an assignment in a `case`
label, enumeration or static assertion before the mini-run. The
previous and new drivers agreed on those rejections. Exercise the
mini-run's guard directly using `LEAN_ABORT_ON_PANIC=1` and the same
probe recipe. The ordinary pointer returns `true`. The volatile one
must abort with the observable-read reason. The analogous OCaml test
on the generated constructors returned an elaboration action for the
first expression and raised `Failure` for the second.

```lean
import Main
def tinyId (qs : qualifiers) (ty : ctype) (n : Nat) (nm : String) : expression genTypeCategory :=
  .AnnotatedExpression (.GenLValueType qs ty false) [] .unknown (.AilEident (.Symbol "probe" n (.SD_Id nm)))
def tinyRead (ty : ctype) (e : expression genTypeCategory) : expression genTypeCategory :=
  .AnnotatedExpression (.GenRValueType (inject_type ty)) [] .unknown (.AilErvalue e)
def tinyMini (vol : Bool) : expression genTypeCategory :=
  let ty := mk_ctype_pointer no_qualifiers signed_int
  let p := tinyRead ty (tinyId { no_qualifiers with volatile := vol } ty 1 "p")
  let lhs := AnnotatedExpression (.GenLValueType no_qualifiers signed_int false) [] .unknown (.AilEunary .Indirection p)
  let y := tinyRead signed_int (tinyId no_qualifiers signed_int 2 "y")
  .AnnotatedExpression (.GenRValueType (inject_type signed_int)) [] .unknown (.AilEcompoundAssign lhs .Add0 y)
def exercise (vol : Bool) : Bool :=
  letI : LemFuel := ⟨defaultFuel⟩
  let checked := check_compound_constant (tinyMini vol) default default
  checked.2 == (default : elab_state)
#eval exercise false
#eval exercise true
```

## Measured change in coverage

I compared the OCaml driver built at `843fac706` with the regenerated
candidate at the same Lem pin. These are derived counts of **translations**
in the default convention. Populations overlap. A retained input exited 0
on both runs with byte-identical Core. A new refusal must change exit 0
to 125, emit the D13 reason and produce no Core.

| Inputs | Pairs | Retained | New refusals | Other failures on both runs |
| --- | ---: | ---: | ---: | --- |
| Direct C files | 6,729 | 4,269 | 1 | 2,373 exit 1, 83 exit 125, 3 timeouts |
| Retry direct exit 1 with libc | 2,373 | 0 | 0 | 2,373 exit 1 |
| Csmith | 1,669 | 1,664 | 1 | 1 exit 1, 3 exit 125 |
| Tier B oracle | 1,012 | 992 | 0 | 16 exit 1, 4 exit 125 |
| CI | 245 | 123 | 0 | 120 exit 1, 2 exit 125 |
| libxml2 chvalid | 4 | 4 | 0 | 0 |
| Library and pKVM | 22 | 22 | 0 | 0 |

Across 12,054 pairs, 7,074 retained identical Core. Only PR c/58943
and the staged Csmith source above changed.
Three [memory-scale probes](../../tests/mem-scale-probes/probes)
timed out on both runs. `a_zero_global_10000000.c`,
`b_zero_local_1000000.c` and `b_zero_local_10000000.c` contain only
plain assignments. Failures and timeouts give no evidence of agreement.
A customer's code can have different aliasing patterns and coverage loss.

To repeat, use the [input lists](2026-12-22_compound-assignment-options.md#how-to-check-these-estimates).
Set `OLD` to the earlier driver and use the same staged runtime, working
directory and input paths on both sides. For example, from the regenerated
worktree use the following in Bash with `TMPDIR` set and the switch active.

```bash
set -euo pipefail
stage=$(mktemp -d "$TMPDIR/d13-pp.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
pair() {
    local limit="$1" exe rc digest
    shift
    for exe in "${OLD:?}" "$PWD/_build/default/backend/driver/main.exe"; do
        rc=0
        scripts/capped timeout --kill-after=2s "$limit" "$exe" \
            --runtime="$PWD/_build/install/default" --pp=core "$@" \
            > "$stage/core" 2> "$stage/err" || rc=$?
        digest=$(sha256sum "$stage/core")
        printf '%s %s\n' "$rc" "$digest"
        if (( rc != 0 )); then head -n 2 "$stage/err"; fi
    done
}
pair 20 --nolibc tests/gcc-torture/breakdown/success/pr58943.c
```

For direct files use `pair 20 --nolibc FILE` and retry previous exit 1
with `pair 20 FILE`. Set the time limit to 8 for `tests/mem-scale-probes`.
For the other populations use 60. For the four named oracle groups
use `corpus(None, stage)` from [the oracle runner](../../scripts/test_upstream_oracle.py)
and select each group through `CORPORA`. Take each case's flags,
removing `--exec`, `--batch`, `--mode=exhaustive`, `--typecheck-core`,
`--pp=core` and any `--args` with its argument. Preserve all translation
units and preprocessing flags. The extra 22 cases use `--nolibc`.
