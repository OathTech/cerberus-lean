# Compound shift typing in both elaborators

> **2026-12-23 update.** The [combined candidate](2026-12-23_customer-candidate.md)
> covers the subsequent Lem migration, atomic conversions and wider
> initializer refusals. The results below describe the earlier revision.

2026-12-21 trial · 2026-12-22 on `fix/customer-correctness` · [D22](../CONTRACT.md#5-decisions)
· [consumer guidance](2026-12-21_consumer-note-compound-shifts.md)

## Review

[Report 105](upstream-tray/105-compound-shift-count-width.md) covers a
case where both engines gave a defined answer for an undefined shift.
The ordinary shift arms in `frontend/model/ail/genTyping.lem` attach
`integer_promote gty1`. The compound expression has a different result
type, the type of the assignment. That is correct. The bug was in
`frontend/model/translation.lem` when constructing the intermediate
binary expression. The fallback `usual_arithmetic` incorporated the count
into its type. This changed both the width limit and the signedness branch.

Only `Shl` and `Shr` change. The existing typing check for these two
operators requires `is_integer` on both operands
(`genTyping.lem`, `well_typed_binary_arithmetic`).
That predicate accepts exactly the `GenBasic (GenInteger _)` form
required by `GenTypesAux.integer_promote`. The two operands still undergo
independent integer promotions in ordinary shift translation and the
assignment still converts back.

The code still duplicates lvalue evaluation and part of the typing
logic. The existing D13 guard refuses side effects in the lvalue before
this translation. It misses a right-hand call that changes the address
computed by an otherwise side-effect-free lvalue. Even a fixed destination
can be modified by a call between the read and write. See the [two review
cases in tray 61](upstream-tray/61-compound-assignment-duplicates-left-operand.md#when-the-right-operand-changes-the-address).
The local upstream snapshot `9d49d3bc0` still has the same fallback in
`translation.lem` and left promotion in `genTyping.lem` (source check
only, no fetch). The executed pristine reference is `c3ff8c53f`.

Regenerate with `make prelude-src lean-prelude-src` in the local switch.
Compare `ocaml_frontend/generated/*.ml` and
`lean_frontend/generated/*.lean` against the built parent. The expected
difference is the two operator arms and their comment in
`translation.ml` and `Translation.lean`. The fork-drift manifest
records the source hash and the SHA-256 of the diff produced by
`diff -u --label upstream/translation.ml --label fork/translation.ml
"$CERB_UPSTREAM_TREE/translation.ml" ocaml_frontend/generated/translation.ml`.

## Regression tests

`tests/coverage/compound/compound-013-*` through `022-*` run in A3,
B10 and the three-engine report. The [report table](upstream-tray/105-compound-shift-count-width.md#status-and-provenance)
lists outcomes. For these ten programs, run from a built checkout
with the local switch active.

```sh
export LEAN_ABORT_ON_PANIC=1
scripts/capped scripts/test_exec.sh tests/coverage/compound
scripts/capped python3 scripts/test_upstream_oracle.py --with-lean --corpus tier-b \
  --only '^coverage/compound/compound-0(1[3-9]|2[0-2])-' --out "$TMPDIR/shift-controls"
```

The first six are intentional upstream differences. Their register entries
come from the expected batch lines, cross-checked against the unmodified
drivers and an isolated candidate build. The five undefined cases have
exit 1 and location `<5:5--5:12>`. The defined case returns −2 with
exit 0. The pristine results have exit 0. All have empty projected
diagnostics. The two plain shifts, negative count and conversion control
require no register entry. A3 also checks the twelve existing compound
programs. A1 retains the side-effect and non-shift controls.

## Additional experiments

The small comparison used 28 pairs of ordinary assignment and compound
shift plus five controls. It includes a right-side increment, the value
of an assignment, a subscripted lvalue, pointer addition and integer
multiplication. Thirteen compound cases differed from the corresponding
ordinary form before the repair. No other result needed to change.

To reproduce the small comparison, declare x with the given type and k
with the type indicated by the suffix or cast. Write each shift as
`x op= k` and `x = x op k`. Return x, except for the two defined large
left shifts. For `3u << 31` return `x == 2147483648u` and for
`1ULL << 40` return `x == 1099511627776ULL`. Compare the ordinary and
compound results and UB names on each driver using the flags below.

| Left type | Initial x | Shift | k initializers, each in a separate pair |
| --- | --- | --- | --- |
| `int` | `200` | `>>` | `40LL`, `40`, `3LL`, `32ULL` |
| `unsigned` | `200` | `<<` | `40LL` |
| `unsigned` | `3` | `<<` | `31LL` |
| `unsigned` | `0x80000000u` | `>>` | `31LL` |
| `unsigned` | `1` | `<<` | `32LL`, `18446744073709551615ULL` |
| `unsigned` | `7` | `<<` | `-1LL` |
| `int` | `7` | `>>` | `-1LL` |
| `int` | `-3` | `<<` | `1u`, `1ULL` |
| `int` | `1` | `<<` | `31LL`, `31u` |
| `unsigned short` | `32768` | `<<` | `16LL` |
| `unsigned char` | `129` | `<<` | `1LL` |
| `unsigned char` | `1` | `<<` | `8LL` |
| `unsigned char` | `129` | `>>` | `8ULL` |
| `_Bool` | `1` | `<<` | `2LL` |
| `int` | `-3` | `>>` | `1u`, `1ULL` |
| `long long` | `1099511627776LL` | `>>` | `(unsigned char)40` |
| `unsigned long long` | `1` | `<<` | `(unsigned char)40` |
| `unsigned long` | `1` | `>>` | `64` |
| `unsigned` | `3` | `>>` | `4294967296ULL` |
| `signed short` | `-7` | `>>` | `1u` |
| `enum Kind { a=0, b=200 }` | `b` | `>>` | `40LL` |

Use these five control bodies in `int main(void)`, one at a time. Their
expected return values are 142, 22, 8, 99 and −12 respectively.

```c
unsigned x = 7; long long k = 1; x <<= k++; return 10*x+k;
unsigned char x=129; long long k=1; int y = (x <<= k); return 10*y+x;
unsigned x[2]={17,99}; int i=0; long long k=1; x[i] >>= k; return x[0];
int x[2]={7,99}; int *p = x; long long k=1; p += k; return *p;
int x = -6; long long k = 2; x *= k; return x;
```

For the wider comparison use the following Cartesian product.
Each pair consists of the same shift written as `x = x op k` and
`x op= k` on an ordinary local. The inputs have no lvalue side effects.

| Parameter | Values |
| --- | --- |
| Left type and starting value | `_Bool` 1, `char` −3, `signed char` −3, `unsigned char` 129, `short` −3, `unsigned short` 32768, `int` −3, `unsigned int` 3, `long` −3, `unsigned long` 3, `long long` −3, `unsigned long long` 3 |
| Count type | signed char, unsigned short, int, unsigned, long long, unsigned long long |
| Count initializer | −1, 1, W−1, W with W the promoted left width, 32 or 64 |
| Operator | left, right |
| Profile | all left types under default, plain char repeated under hafnium |

Generate one `int main(void)` per variant. Initialize x and k to the
values above, perform the indicated statement and return whether x equals
the expected stored value, or x itself for an undefined case. Use a
`ULL` suffix for expected values above `INT_MAX`. Convert −1 to the
count type first. Check a negative signed count, a count at or above W,
a negative left operand of left shift and an unrepresentable signed left
shift, in that order. On the other cases use arithmetic signed right
shift for this implementation, reduction modulo the unsigned width and
conversion back to the original destination. Plain char is signed by
default and unsigned under hafnium. Compare with
`--nolibc --exec --batch --mode=exhaustive --impl-profile=P`
and Lean `--batch --impl-profile=P` on the same input via the Cabs JSON
bridge. Use the same explicit runtime for the fork on both sides.
For the defined cases, combine the individual functions with a main
that checks each returns 1. Compile with GCC using `-std=c17
-pedantic-errors`, `-O0` and `-O2` and the matching
`-fsigned-char` or `-funsigned-char`. No executable result of an
undefined C program is used as a reference.

The focused mode check uses the ten committed programs with
`--impl-profile=default` or `hafnium`, with and without
`--switches=inner_arg_temps`, in exhaustive and first modes (80 pairs).
The first mode uses the OCaml default and Lean `--batch --first`.
These samples complement the existing profile lane. They do not broaden
the support contract.
