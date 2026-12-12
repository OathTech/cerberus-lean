# Consumer note for refinedc-lean: a qualified array converts to a pointer to the qualified element type (2026-12-12)

From: the `fix/const-array-decay` worker [AGENT]. Answers your report of 2026-12-11 (an ordinary store to `ys`
reaching your front end for `const int ys[2]; int *p = ys; *p = 1;`). Contract D21; record
`2026-12-12_const-array-decay-record.md`; witness `scripts/check_const_array_decay.sh` (ladder row 1);
upstream-tray report 104. [USER 2026-12-12] ruled the fix.

## What changed for you

Ail typing now gives the converted array the pointer type the standard gives it (C17 6.7.3#9, 6.3.2.1#3): for
`const int ys[2]`, `ys` and `&ys[0]` have type `const int *`. Both engines, one change in the shared model.

- **The programs you reported no longer reach you.** Initializing, assigning, passing or returning a qualified
  array as a pointer to the unqualified element type is a constraint violation at typing, with the diagnostic
  a const scalar already got ("… discards qualifiers"). A direct store to an element (`ys[0] = 1`, `++`, `+=`)
  is "expression is not assignable". The same holds for typedef'd, block-scope, static, `volatile` and
  two-dimensional arrays, an array inside a const struct (by `.` and `->`), a const array member and a
  compound literal.
- **The typed Ail you receive changes on valid programs**: the type annotation of an `AilEarray_decay` node
  whose operand is a qualified array lvalue is now `Pointer qs elem` with the lvalue's qualifiers, where it was
  `Pointer no_qualifiers elem`. If your translation reads the pointee qualifiers of a decayed array (for a
  layout, an ownership mode, or to decide whether a store is to a const location), it now sees `const` there.
- **`_Generic` on a qualified array selects differently**, correctly: `_Generic(ys, const int *: 1, int *: 2)`
  is 1 (it was 2).

## What you need to do at the re-pin

- The refusal you added on your side for these conversions and stores becomes unreachable for the shapes
  above. Whether to keep it as a second check is yours to decide; the frontend no longer depends on it.
- If your differential pins the frontend's answer on a program of one of these shapes, the pin moves from a
  run-time result (UB064, or a value) to a typing rejection.
- An explicit cast still removes the qualifier, as the standard says: `int *p = (int *)ys; *p = 1;` types, and
  the store is UB064 at run time, as before.

## Limits

- Tray 93 is unchanged: a store to a const compound literal, parameter or struct member that does get past
  typing (through a cast) is not detected at run time.
- The witness is 54 programs; the list of shapes is in the record, section 4.
- C23's reading of array qualification is not modelled.
