# Atomic store and scalar initialization reach a byte encoder assertion before conversion

**TRUE BUG · robustness · draft, 2026-12-21.** Two defined programs send
the original integer to the one-byte encoder. Both terminate with an
internal assertion in `memory/concrete/impl_mem.ml:932` on upstream
`c3ff8c53f` with its default implementation.

## Fork resolution on 2026-12-23

The [D23 candidate](../../CONTRACT.md) converts the desired value before
an explicit store and applies the destination conversion during scalar
initialization. The original cases now return 1 and 3. Direct assignment
and postfix expressions have the non-atomic result type even during
generic selection. A translated atomic postfix operation is refused
because ordinary `SeqRMW` lacks the required atomic ordering. The store
target retains the qualifications of a direct lvalue array element.
Where decay could lose the qualifiers of an atomic subobject, the
checker reports an unsupported feature. This includes qualified
multidimensional arrays, qualified arrays containing atomic fields
by value, and temporary arrays containing atomic objects. Some valid
reads also stop at this boundary. Direct lvalue conversion and
unqualified nested lvalues still work. Tray 104 remains open.

Fixed arguments and return statements also convert as if by assignment.
The typed operand may have an extra atomic wrapper even when its value
is a pointer or a floating value. The conversion uses the underlying
types, preserving the declared types for compatibility and storage.
An inherited type-checking limit remains. For example, forwarding a
call with result type `_Atomic(_Bool)` directly as the return expression
of an `int` function is still rejected. The conversion above applies
to the return statement inside the atomic-returning function.

The result of `cond ? p : q` must preserve the qualifiers from both
pointee types. Looking only at the first arm can admit a store through
a const pointer. For compatible pointees, combine the qualifiers after
checking compatibility of the underlying types. When the operands both
point to arrays and their qualifier fields differ, refuse the conditional
because of the unresolved representation issue in tray 104. This can
refuse valid C17 code.

The [coverage cases](../../../tests/coverage/atomic/) distinguish these
effects independently of the OCaml versus Lean comparison. The
[upstream register](../../../scripts/upstream_oracle_differences.json)
pins 19 differences on this group. Cases 007 and 013 agree with pristine.
The draft and the original measurements below describe the earlier code.

| Cases | What the check distinguishes | C17 |
| --- | --- | --- |
| 001–005 | Boolean conversion of 256 and 2, unsigned narrowing of 259 and −1, static and automatic objects, atomic and ordinary compound literals. The in-range Boolean case previously returned 222 and now returns 111. | 6.3.1.2 ¶1, 6.3.1.3, 6.5.2.5 ¶6, 6.7.9 ¶11 |
| 006–009 | Evaluate each argument once, retain UB035 on genuinely unsequenced writes, convert pointers and fractional Boolean values, and report UB017 for the out-of-range floating conversion. | 6.5 ¶2, 6.5.2.2, 6.3.2.3, 6.3.1.2, 6.3.1.4 ¶1 |
| 010–012 | Executed store with acquire and load with release give UB205 and UB206. An unevaluated operation with a recognized order does not trigger those checks. | 7.17.7.1 ¶2, 7.17.7.2 ¶2, 6.5.3.4 |
| 013–016 | Same-type aggregate control, assignment result, weighted const/volatile element checks, non-atomic result types in generic selection. Cases 014–016 give 111 on the fork. Pristine rejects 014 and returns 200 and 0 respectively on 015 and 016. | 6.3.2.1, 6.5.1.1, 6.5.2.3, 6.5.2.4, 6.5.16 ¶3, 6.7.3 |
| 017–019 | Pristine rejects the two assignment results and crashes storing a pointer as a Boolean. The fork converts 2 to true, 259 to 3, and non-null and null pointers to 1 and 0. | 6.5.2.2 ¶7, 6.5.16 ¶3, 6.3.1.2, 6.3.1.3 ¶2 |
| 020 | Pristine rejects the assignment result. Converting 1e40 to int on return gives UB017 on the fork, even though the caller discards the result. | 6.3.1.4 ¶1, 6.8.6.4 ¶3 |
| 021 | Combine const and volatile in both orders. Pristine gives 10 and the fork gives 111. | 6.5.15 ¶6 |

The [refusal harness](../../../scripts/check_compound_assignment_refusal.sh)
also covers integer, floating and pointer postfix operations, a negative
enum constant as order, and a store through a const-qualified array.
It checks the new calls and returns under both conventions, pins
rejection locations for unsafe array decays and conditionals, and
checks unqualified, same-qualifier, null and void pointer controls.
Order decoding still requires a directly recognized constant.

## Reproduce

Run `cerberus --exec --batch store.c` with the supplied library.

```c
#include <stdatomic.h>
int main(void) {
  atomic_bool flag = 0;
  int v = 256;
  atomic_store(&flag, v);
  return atomic_load(&flag);
}
```

The diagnostic names `bytes_of_int(unsigned)`, 256 and 8 bits. The
expected result is 1. In C17 7.17.7.1 the desired argument has the
corresponding non-atomic type. A nonzero integer converts to true
(6.3.1.2). Casting the argument to `_Bool` makes this example return 1.

Run `cerberus --nolibc --exec --batch init.c`.

```c
int main(void) {
  int v = 259;
  _Atomic(unsigned char) a = v;
  return a;
}
```

The same assertion now reports 259. Scalar initialization uses the
assignment conversion (6.7.9 ¶11, 6.5.16.1 ¶2). With 8-bit unsigned
char the expected result is 3 (6.3.1.3 ¶2). An explicit cast to
`unsigned char` or a separate declaration and assignment both return 3.

## Suggested remedy

Ensure conversion to the corresponding value type before the store and
on the scalar initializer path. Check `frontend/model/translation.lem`
at `AtomicStoreExplicit` (lines 1169–1197 at this pin). The path takes
the type of the desired expression and passes its translated value to
`pstore` with the destination type. Check the initializer separately.
The shared assertion alone does not establish a shared translation site.
Keep the encoder invariant. Truncating 256 to a byte would still give
the wrong answer for the Boolean.

## Original measurements and provenance

Measured on 2026-12-21. Pristine upstream and the fork OCaml driver
exit 125 on both inputs. Lean stops with the corresponding
`UPSTREAM_CRASH` at `CerbMem.intToBytes`. All three engines agree on the
three controls. GCC 15.2.0 with `-std=c17 -O0` returned 1 and 3 on the
original programs. Reported by refinedc-lean. Reproduced and drafted
with AI assistance (OpenAI Codex). No external submission recorded.
