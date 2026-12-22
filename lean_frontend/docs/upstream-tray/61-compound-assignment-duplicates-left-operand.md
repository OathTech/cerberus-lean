# Compound assignment is elaborated with the left operand duplicated: a side effect in the lvalue runs twice, and `a[i++] += v` is reported as UB035

**Affected:** `frontend/model/translation.lem:2505-2531` (`| A.AilEcompoundAssign e1 aop e2 ->`, under the
comment `(* TODO: this elaboration is wrong because it duplicates any side-effect in E1 *)` at :2506: the arm rewrites the
expression to `AilEassign e1 (AilEbinary (AilErvalue e1) aop e2)`, so `e1` is elaborated twice, once as the
lvalue and once as the rvalue). Checked at the fork's merge-base `b9aeedcb4` (the pristine binary answers the
same); the Lean port is generated from the same `.lem`.

## Description

C17 §6.5.16#3 sequences the update of the left operand after the value computations of both operands, and
§6.5.16.2#3 says the lvalue `E1` is evaluated only once. With an increment, a call or a comma inside the lvalue
the second elaborated copy is a second side effect. Measured 2026-10-20 on the fork @ `3ac3ff336`
(`scripts/test_exec.sh`, both engines agree; gcc 13 gives the standard's answer):

```c
static int n; static int g(void){ n++; return 0; }
int main(void){ int a[2] = {0, 0}; a[g()] += 4; return n*10 + a[0]; }   /* gcc 14: g runs once */
```
```text
[1/1] MATCH cb-02-lhs-call-index: VAL:{value: "Specified(24)", stdout: "", stderr: "", blocked: "false"}
```
(every one of the five exhaustive executions answers 24: `g` ran twice.)

```c
int main(void){ int a[4]={0,0,0,0}; int i=0; a[i++] += 5; return i*10 + a[0]; }   /* gcc 15; defined: i modified once */
```
```text
[1/1] UB_MATCH ca-02-idx-postinc: UB:{ub: "UB035_unsequenced_race", stderr: "", loc: "<1:46--1:57>"}
```

The same false `UB035_unsequenced_race` for `*p++ += 7`, `u[i++] <<= 2`, `s[i++].v |= 4`, `a[--i] += 6`,
`(p++)->v += 5` and a comma in the subscript; a side effect in the RIGHT operand is evaluated once (`x += g()`),
and plain `=` is unaffected. Witnesses: `tests/parity-probes/uncertainty/B-compound-assignment/` in the fork.

## Expected

Bind the lvalue once and use it twice: elaborate `E1 op= E2` as (in Ail terms) `let p = &E1 in *p = *p op E2`,
the way `AilEassign` and `AilErvalue` already elaborate the pointer and the load separately. The TODO at
`translation.lem:2506` records the intent.

## Origin

Found by the fork's upstream-uncertainty survey (2026-10-20, `lean_frontend/docs/2026-10-20_upstream-uncertainty-survey-record.md`,
cluster B). Classification: TRUE BUG (a wrong value when the lvalue contains a call; a wrong UB verdict for the
`++`/`--`/comma forms, which are everyday C: `*p++ |= x`, `buf[len++] += v`). Fork plan ([USER 2026-10-20]):
refuse a compound assignment whose left operand has a side effect (a syntactic predicate on the Ail, both engines
through the shared `.lem`); the one-binding elaboration is this report's proposal to upstream, to be adopted on
re-pin. The report above describes upstream as it stands.

## Fork-ahead refusal (2026-10-29)

REFUSED in the fork since 2026-10-29 (contract D13, record
`lean_frontend/docs/2026-10-29_compound-assignment-refusal-record.md`; witnesses
`scripts/check_compound_assignment_refusal.sh`): a syntactic walk over the left operand in the shared
`translation.lem` arm (a postfix `++`/`--`, an assignment, a compound assignment — the prefix forms —, a comma, a
call, an assert, a `va_*` builtin, a statement expression or a compound literal anywhere inside it) and a Lem
`error` whose text carries the location. Not a fix for upstream: the report above stands and asks for the
one-binding elaboration. In the October survey one gcc-torture program met that refusal,
`gcc.c-torture/execute/990222-1.c` (`while ((*--ptr += 1) > '9') *ptr = '0';`), which upstream reports as
`UB035_unsequenced_race` — a second, real-code witness for the "Description" above.

## Additional fork refusal (2026-12-22)

[The shared D13 check](../2026-12-22_compound-assignment-refusal-record.md)
now also stops the three examples below in both fork engines. It
looks for calls that may change the destination or an input to its
address, including calls in a sibling operand. It also checks for
observable address reads and [competing initializer stores](107-initializer-list-order.md).
The observations below describe pristine and the earlier fork. The
upstream repair still needs to preserve genuine unsequenced conflicts.

## When the right operand changes the address

[AGENT 2026-12-22] The address can change even if the left expression
has no side effect. This case passes the original syntactic guard. The two
evaluations can read one element and write a different one.

```c
int i;
long long f(void) { i = 1; return 1; }
int main(void) {
    int a[2] = {1, 3};
    a[i] <<= f();
    return a[0] * a[1];
}
```

Run `cerberus --nolibc --exec --batch --mode=exhaustive file.c`.
The call body is indeterminately sequenced with respect to the caller's
other evaluations. The lvalue is evaluated once (C17 6.5.2.2 ¶10 and
6.5.16.2 ¶3, also in [N1570](../../../tools/n1570.html)). The call
can change which element doubles. Either choice gives a product of 6.

Derived counts from pristine `c3ff8c53f`, fork OCaml and Lean at
`cf8d89b07` with the default implementation, 34 traces per driver
and program. All three produced the same counts.

| Operation and result expression | Correct result (observed traces) | Extra results (observed traces) |
|---|---:|---|
| Above | 6 (29 traces) | 2 (3), 18 (2) |
| Start from `{2, 6}` and use `>>=`, same product | 6 (29) | 2 (3), 18 (2) |
| Start from `{1, 3}` and use `+=`, return `a[0]+a[1]` | 5 (29) | 3 (3), 7 (2) |

Replacing the last line of the shift examples with
`return 4 / (a[0] * a[1] - 2);` gives three false
`UB045a_division_by_zero` verdicts and two results of 0 on each
driver. The remaining 29 traces return the required 1.
The same counts occur for `+=` with `return 2 / (a[0] + a[1] - 3);`.
Removing `i = 1;` from the first program gives 6 on all 34 traces per
driver. Making `i` volatile leaves the original counts unchanged.

Binding the destination once must preserve the possible orders with
the right operand. The [shift type correction](105-compound-shift-count-width.md)
addresses a separate arithmetic question. The fork now refuses this interference.

## When a call interrupts a compound assignment

The other part of C17 6.5.16.2 ¶3 applies even when the destination
is fixed. Relative to an indeterminately sequenced call, a compound
assignment is a single evaluation. See also 6.5.2.2 ¶10 in
[N1570](../../../tools/n1570.html).

```c
int x = 3;
int f(void) { x = 2; return 0; }
int main(void) {
    int y = (x <<= 1LL) + f();
    return 10 * x + y;
}
```

Calling `f` first gives 44. Calling it last gives 26. The extra 66
requires reading 3, calling `f`, then writing 6. The address never
changes. Binding it once cannot by itself enforce this rule.

Derived results from the same exhaustive command as above on 2026-12-22.
Pristine, fork OCaml and Lean each produced each of these values once.
Changing `1LL` to `1` or `1u` gave the same results.

| Expression | Initial `x` | `x` written by `f` | Permitted | Extra |
|---|---:|---:|---|---:|
| `(x <<= 1LL) + f()` | 3 | 2 | 44, 26 | 66 |
| `(x >>= 1LL) + f()` | 6 | 4 | 22, 43 | 33 |
| `(x += 1LL) + f()` | 3 | 2 | 33, 24 | 44 |

Replacing the last statement of the first program with
`return x == 6 ? 1 / (6 - x) : 1;` gives 1 twice and a false
`UB045a_division_by_zero` once. Each explicitly sequenced initializer,
`(f(), (x <<= 1LL))` or `((x <<= 1LL), f())`, gives only 1. Removing
the assignment in `f` makes the division by zero real on all three traces.

The two defects can also combine. In the first array example, let
`f` set `i` and return 0. Use `int y = (a[i] <<= 1LL) + f();` before
returning the product. All three drivers give 6 on 39 traces and
the impossible products 2 and 18 on three and two traces respectively.

## A fixed destination and a call on the right

[AGENT 2026-12-22] The call need not be outside the assignment.
The [GCC regression test for PR c/58943](../../../tests/gcc-torture/execute/pr58943.c)
starts with `x[0] == 2`. Its `foo` sets bit 7 and returns 1. In
`x[0] |= foo()` the outer update needs the result of `foo`. If the
outer operation is a single evaluation with respect to the call, it
must preserve bit 7. The result is 131. Reading 2 before the call
and storing 3 afterwards causes the test to abort.

Run the [adapted test](../../../tests/gcc-torture/breakdown/success/pr58943.c)
with the library linked. Repeat with `--switches=inner_arg_temps`.

```sh
cerberus --exec --batch --mode=exhaustive tests/gcc-torture/breakdown/success/pr58943.c
```

First two executions on pristine `c3ff8c53f` with the default
implementation, verbatim standard output excerpt.

```text
EXECUTION 0:
Defined {value: "Specified(127)", stdout: "", stderr: "SIGABRT\n", blocked: "false"}
EXECUTION 1:
Defined {value: "Specified(0)", stdout: "", stderr: "", blocked: "false"}
```

Derived counts per engine and convention on pristine, fork OCaml and
Lean at `98a9bf22e` were five successful returns and four false aborts.
GCC 15.2.0 with `-std=c11 -Wall -Wextra -Werror` at both `-O0` and
`-O2` gave exit 0 on the original test. A library-free example for the
earlier `--nolibc` command gave both 4 and 6 on each driver.

```c
int x = 3;
long long f(void) { x = 2; return 1; }
int main(void) { x <<= f(); return x; }
```

Prefix increment follows the same compound assignment path. Substituting
`(++x) + f()` in the preceding sibling-call example (where `f` returns 0)
gave 33, 24 and the extra 44. Postfix `(x++) + f()` gave only the two
permitted results, 32 and 23.

The upstream repair needs to evaluate the address once, exclude call
bodies from the middle of the update and preserve unsequenced conflicts
with ordinary operand evaluations. A useful negative control is
`int main(void) { int x = 3; x += (x = 2, 1); return x; }`.
The comma sequences the write before the constant. It does not sequence
that write relative to the read of `x` on the left (C11 6.5 ¶¶2–3).
Moving the load unconditionally after the right operand can lose
`UB035_unsequenced_race` here.

## Related finding, not fixed in the fork: the GNU `?:` arm's `record_error_at` is discarded by the mini-run

`translation.lem` :2318-2321 (the `AilEcond e1 Nothing e3` arm) refuses the GNU `?:` operator through
`E.record_error_at loc "TODO: elaboration of ?: operator"` and returns a `skip` placeholder; the recorded error is
raised by `runStateM_errors` at the end of `translate`. The constant-expression mini-run
(`mini_pipeline.lem:157`, `evalIntegerConstantExpression`) runs the elaboration with plain `runStateM`, so there the
error is discarded and the placeholder executed. Measured at `b9aeedcb4`'s behaviour on the fork (2026-10-29, both
engines): `enum { E = 3 ?: 4 }`, `case (3 ?: 4):` and `int b[(3 ?: 4)]` die with `internal error: PEcase,
mismatched ==> […]Unit`, `_Static_assert((3 ?: 4) == 3, "")` with `TODO error: the driver found less/more than one
active execution` — unattributed crashes after the `unsupported:` line, not the declared refusal. The fork's
compound-assignment refusal uses a pure `error` for this reason; the `?:` arm is left as upstream has it.

## Pointer (2026-11-10)

[AGENT 2026-11-10], the reporting slice. The related finding above (the GNU `?:` arm) has its own report since
2026-11-10, re-run on pristine upstream at `c3ff8c53f`:
[75](75-gnu-conditional-omitted-operand-internal-error.md). This report's own reproducer (`a[g()] += 4`, the call
run twice) still answers `Specified(44)` on pristine today where gcc exits 34.
