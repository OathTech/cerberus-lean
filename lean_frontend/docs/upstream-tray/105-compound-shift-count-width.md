# A shift count can change the width or signedness of a compound shift

**TRUE BUG · semantics · draft, 2026-12-21.** A shift by the width of the
promoted left operand or more has undefined behaviour. Changing only
the count's type lets a compound shift of a 32-bit value by 40 succeed.

## Reproduce

Run each body as the body of `int main(void)` with
`cerberus --nolibc --exec --batch file.c`, default implementation,
upstream `c3ff8c53f` (32-bit int, 64-bit long long).

| Body | Observed |
| --- | --- |
| `int x = 200; long long k = 40; x >>= k; return x;` | `Specified(0)` |
| `int x = 200; long long k = 40; return x >> k;` | `UB51b_shift_too_large` |
| `unsigned x = 200; long long k = 40; x <<= k; return x;` | `Specified(0)` |
| `unsigned x = 200; long long k = 40; return x << k;` | `UB51b_shift_too_large` |
| `int x = 200; int k = 40; x >>= k; return x;` | `UB51b_shift_too_large` |
| `int x = 200; long long k = 3; x >>= k; return x;` | `Specified(25)` |

C17 6.5.16.2 ¶3 relates a compound assignment to the corresponding
binary expression and assignment, evaluating the left lvalue just once.
Under 6.5.7 ¶3 the operands undergo integer promotion separately. The
promoted left operand determines both the result type and the count limit.
The first four cases therefore all require the same undefined verdict.

An unsigned count can also change the signedness used for a right shift.
With `int x = -3; unsigned k = 1;`, `x >>= k; return x;` gives −1, while `return x >> k;` gives −2. The choice of how to right
shift a negative signed value is implementation-defined (6.5.7 ¶5).
The two forms should make the same choice.

## Cause and remedy

In upstream `frontend/model/translation.lem:2504–2531`, the
`AilEcompoundAssign` elaboration uses `GenTypesAux.usual_arithmetic` in
the fallback case, which includes both shifts. It attaches that type to
the new `AilEbinary`. Reuse the ordinary shift typing rule here, promoting
the left operand independently of the count, then converting the result
back to the destination type. Keep the existing special cases for
pointer arithmetic. These tests use simple lvalues and do not exercise
the separate issue of repeated evaluation.

## Status and provenance

Before the repair all six rows agreed on pristine upstream, the fork
OCaml driver and Lean. The local fork now uses the same integer promotion
as the two ordinary shift arms in `frontend/model/ail/genTyping.lem`.

With the command above, use these programs from
`tests/coverage/compound` for the wider comparison. Numbers abbreviate
`Specified` values.

| Program | Pristine | Corrected fork, both engines |
| --- | --- | --- |
| 013, 014, 015 | 0 | `UB51b_shift_too_large` |
| 016 | −6 | `UB052a_negative_left_shift` |
| 017 | 0 | `UB052b_non_representable_left_shift` |
| 018 | −1 | −2 |
| 019 | 0 | 0 |
| 020 | `UB051a_negative_shift` | same |
| 021, 022 | `UB51b_shift_too_large` | same |

Reported by refinedc-lean. Reproduced and drafted with AI assistance
(OpenAI Codex). No external submission recorded.
