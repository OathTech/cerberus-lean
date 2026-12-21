# Atomic store and scalar initialization reach a byte encoder assertion before conversion

**TRUE BUG · robustness · draft, 2026-12-21.** Two defined programs send
the original integer to the one-byte encoder. Both terminate with an
internal assertion in `memory/concrete/impl_mem.ml:932` on upstream
`c3ff8c53f` with its default implementation.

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

## Status and provenance

Measured on 2026-12-21. Pristine upstream and the fork OCaml driver
exit 125 on both inputs. Lean stops with the corresponding
`UPSTREAM_CRASH` at `CerbMem.intToBytes`. All three engines agree on the
three controls. GCC 15.2.0 with `-std=c17 -O0` returned 1 and 3 on the
original programs. Reported by refinedc-lean. Reproduced and drafted
with AI assistance (OpenAI Codex). No external submission recorded.
