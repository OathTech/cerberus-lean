# Compound integer shifts when updating Cerberus

2026-12-21 · for cerberus-sl, cerberus-caesium and refinedc-lean

The shared elaborator now uses the promoted left operand's type for
`<<=` and `>>=`, just as for the ordinary operators. Assignment still
converts the result to the destination type. The parser, Cabs JSON,
typed Ail interface and Lean entry point types are unchanged.

If you pin elaborated Core or prove facts by unfolding the old
translation, regenerate the affected programs and inspect the type
passed to the width test and the signedness check.

- Shifting a 32-bit int by 40 is undefined even when the count has
  type long long. Expect `UB51b_shift_too_large` where the previous
  model could give zero.
- An unsigned count does not turn a signed left operand into an unsigned
  one. Negative and unrepresentable signed left shifts remain undefined.
  With the default implementation, shifting −3 right by an unsigned 1
  now yields −2 in both forms.
- A narrow left operand first promotes. The width check does not use
  the storage size of a char or short. Conversion back still occurs,
  including when the value of the assignment expression is used.
- D13 still refuses syntactic side effects in the left operand. Two
  upstream defects can give extra results or false UB without a diagnostic.
  In `a[i] <<= f()`, a call that changes `i` can lead both engines to load
  and store different elements. Even in `(x <<= 1LL) + f()`, a call
  writing `x` can run between the load and store. These defects also
  affect `+=`. Avoid relying on these results. If the intended order
  is known, sequence the call explicitly in a separate statement.
  See [tray 61](upstream-tray/61-compound-assignment-duplicates-left-operand.md#when-the-right-operand-changes-the-address).
- Programs relying on atomic conversion support should consult the
  separate [report 106](upstream-tray/106-atomic-value-conversion.md).

See [D22](../CONTRACT.md#5-decisions), the
[focused tests](2026-12-21_compound-shifts-record.md) and
[report 105](upstream-tray/105-compound-shift-count-width.md).
No downstream pin has been changed.
