# A wider count changes the width of a compound shift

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

## Likely cause and remedy

In upstream `frontend/model/translation.lem:2504–2531`, the
`AilEcompoundAssign` elaboration uses `GenTypesAux.usual_arithmetic` in
the fallback case, which includes both shifts. It attaches that type to
the new `AilEbinary`. Reuse the ordinary shift typing rule here, promoting
the left operand independently of the count, then converting the result
back to the destination type. Keep the existing special cases for
pointer arithmetic. These tests use simple lvalues and do not exercise
the separate issue of repeated evaluation.

## Status and provenance

All six rows agreed on pristine upstream, the fork OCaml driver and the
Lean driver on 2026-12-21. This is a shared upstream behaviour.
Reported by refinedc-lean. Reproduced and drafted with AI assistance
(OpenAI Codex). No external submission recorded.
