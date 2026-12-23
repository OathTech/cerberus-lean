# New compound-assignment refusals when updating Cerberus

2026-12-22 · for cerberus-sl, cerberus-caesium and refinedc-lean

Both fork engines can now refuse a compound assignment even when the
left operand has no syntactic side effect. This applies to every `op=`
and the prefix forms of `++` and `--`. The [shift promotion change](2026-12-21_consumer-note-compound-shifts.md)
still applies when translation succeeds.

**2026-12-23 extension.** A sibling initializer that may read or write
the destination can also stop a fixed-address update, as in
`int r[] = {x += 1, x};`. The [initializer check](upstream-tray/107-initializer-list-order.md)
also applies when there is no compound update. For the simultaneous
type and quotation changes, see the [Lem migration](2026-12-23_consumer-note-lem.md).

## Which programs can stop?

| Example | Why it can stop |
| --- | --- |
| `a[i] <<= f()` | The call may change `i` or write to `a`. The old expansion could read one element and write a different one. |
| `(x += 1) + f()` or `g(++x, f())` | A sibling call may write `x`. The old expansion could run the call between the read and write. |
| `a[i] += 2` with volatile or atomic `i`, or `a[v[0]] += 2` with a volatile array `v` | Computing the address twice repeats an observable read. |
| `int r[] = {a[i] += 1, i = 1};` | A different initializer stores while locating the destination requires a load. [General initializer ordering](upstream-tray/107-initializer-list-order.md) remains open. |

The check follows internal functions and their callees. It treats
indirect stores, unresolved calls and external calls conservatively.
Different fields of one object, dead code and apparent aliases can
therefore trigger it. A private local `len += f()` can still run when
its address does not escape. A call such as `f(++x)` runs its body after
the argument evaluation. A volatile destination alone (`v += 2`)
does not entail a second volatile load. Plain assignment and postfix
updates have separate translations.

## Handling the diagnostic

Treat this as a failed translation. The source position points to the
update. The existing diagnostic for side effects in the left operand
remains. Each new reason starts with the following text after the location.

```text
Translation.translate_expression: refused - compound assignment because
```

OCaml reports an uncaught `Failure` (125). Run Lean with
`LEAN_ABORT_ON_PANIC=1` and expect a panic and abort (134). These are
legacy diagnostics. The generic stop decoder cannot attribute them.
A crash status by itself cannot identify this refusal. Check the message
and location as well. There is no new Cabs JSON field or command-line
option. The entry points and the representation of generated Core are
unchanged. Regenerate affected Core and review any proofs that unfold
the shared translator.

When the program requires a particular order, express it in separate
statements. For example, `int n = f(); a[i] <<= n;` deliberately selects
the index **after** the call if `f` returns `int`. This narrows the C
program's choices. Do not apply it mechanically to programs whose
other permitted orders matter. A textual expansion to `E1 = E1 op E2`
can introduce the very error this guard prevents.

See [D13](../CONTRACT.md#5-decisions), the [implementation and checks](2026-12-22_compound-assignment-refusal-record.md)
and [upstream report 61](upstream-tray/61-compound-assignment-duplicates-left-operand.md).
No downstream pin has been changed.
