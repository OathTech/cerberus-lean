# Consumer note for cerberus-caesium: a qualified array converts to a pointer to the qualified element type (2026-12-12)

From: the `fix/const-array-decay` worker [AGENT]. Contract D21; record `2026-12-12_const-array-decay-record.md`;
witness `scripts/check_const_array_decay.sh` (ladder row 1); upstream-tray report 104. [USER 2026-12-12] ruled
the fix.

## What changed

Ail typing gives an array lvalue's converted pointer the lvalue's qualifiers on the pointed-to type (C17
6.7.3#9, 6.3.2.1#3): `ys` for `const int ys[2]` is a `const int *`. Upstream, and upstream RefinedC's frontend
with it, builds `int *`. Both of this repository's engines change together.

- A program that discards the qualifier (`int *p = ys;`, an argument, a return, `&ys[0]`, a direct store to an
  element) is rejected at typing; it used to elaborate.
- `_Generic` on a qualified array selects the `const` association.
- A program that reads a const array through a pointer to const elaborates to the same Core as before on the
  witness controls.

## What you need to do at the re-pin

- Nothing in the interface: no signature, binder or instance changed.
- A quoted Core module of a program that discards an array's qualifier can no longer be produced; one that
  uses `_Generic` on a qualified array differs. Re-quote those.
- Where you compare with upstream RefinedC's frontend on such a program, the two now differ by design: this
  repository rejects, upstream accepts (tray 104, reported, not yet submitted).

## Limits

Tray 93 is unchanged. The witness is 54 programs.
