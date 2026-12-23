# Initializer lists can produce false unsequenced-access diagnostics

**TRUE BUG · semantics · draft, 2026-12-22.** Cerberus diagnoses a
race on a defined program. Reproduced on pristine `c3ff8c53f` and
both fork engines at `98a9bf22e` with the default implementation.

## Fork resolution on 2026-12-23

[D24](../../CONTRACT.md) refuses the interfering lists in the reproducer
and controls below. The shared typed-Ail check compares distinct
initializer expressions. A potentially aliasing store, a call beside
another access, or observable accesses on both sides can trigger it.
A sibling that may access a compound update's destination can trigger
the more specific D13 reason even when the address is fixed. The
diagnostic uses the left expression at the boundary, looking through
a synthetic atomic conversion. Some aggregate nodes have no source
location of their own.

The [focused controls](../../../scripts/check_compound_assignment_refusal.sh)
include independent writes and ordinary arithmetic compound literals,
as well as negative cases that preserve side effects within literals.
The guard can refuse pure calls and disjoint indirect accesses. The
scheduler change below remains a separate upstream question. The
measurements below predate D24.

## Reproduce

Save as `init.c` and run
`cerberus --nolibc --exec --batch --mode=exhaustive init.c`.

```c
int i;
int main(void) {
    int a[2] = {i++, i++};
    return 10 * a[0] + a[1];
}
```

The two expressions initialize distinct elements. The first one
evaluated gets 0 and the second gets 1. Either 1 or 10 is permitted.
C11 6.7.9 ¶23 makes these evaluations indeterminately sequenced
([N1570](../../../tools/n1570.html#6.7.9p23)). See also 5.1.2.3 ¶3 and
6.5 ¶2. The two increments are defined whichever expression goes first.

Pristine standard output on 2026-12-22, verbatim, exit 1.

```text
Undefined {ub: "UB035_unsequenced_race", stderr: "", loc: "<other location: Cabs_to_ail.constructValue>"}
```

The two fork drivers report the same UB. GCC 15.2.0 with
`-std=c11 -Wall -Wextra -Werror` at both `-O0` and `-O2` gave 1.
The struct variant has the same problem. Replace the declaration inside `main`
with `struct S { int x, y; } a = {i++, i++};` and return
`10 * a.x + a.y`.

## Controls

The following observations are derived from the same command,
with and without `--switches=inner_arg_temps`. All three engines agreed.

| Replacement for the body of `main` | Expected | Observed |
| --- | --- | --- |
| `int a[2]; a[0]=i++; a[1]=i++; return 10*a[0]+a[1];` | 1 | 1 |
| `int a[2]; a[1]=i++; a[0]=i++; return 10*a[0]+a[1];` | 10 | 10 |
| `int a[2]={i,i}; return 10*a[0]+a[1];` | 0 | 0 |
| `return i++ + i++;` | Undefined | `UB035_unsequenced_race` |
| `int a[2]={1,3}; int r[]={a[i],i=1}; return r[0];` | 1 or 3 | `UB035_unsequenced_race` |
| `int a[2]={1,3}; int r[]={a[i]+=1,i=1}; return a[0]+a[1];` | 5 | `UB035_unsequenced_race` |

## Location and suggested remedy

The `AilEarray` and `AilEstruct` arms in
[`translation.lem`](../../../frontend/model/translation.lem) apply
`mk_unseq_e` to multiple initializer expressions. See lines 2770–2771
and 2809–2810 at `c3ff8c53f`, lines 2894–2895 and 2933–2934 on the
fork. Both comments describe 6.7.9 ¶23 as unsequenced.

Evaluate each list element to completion before beginning the next,
allowing any remaining element to be chosen. Keep each result associated
with its original array index or field. Always choosing source order
would lose one permitted result.

The last control also involves [compound assignment](61-compound-assignment-duplicates-left-operand.md).
The [D13 extension](../2026-12-22_compound-assignment-refusal-record.md)
now refuses this case in both fork engines because a store in another
initializer may change the subscript. On pristine upstream, the read-only subscript and
two postfix increments reproduce the initializer problem independently. The general ordering rule remains open.

Found and reproduced with OpenAI Codex while checking the scope of
the earlier compound assignment report. No external submission recorded.
