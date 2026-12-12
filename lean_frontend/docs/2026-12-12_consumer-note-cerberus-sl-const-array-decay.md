# Consumer note for cerberus-sl: a qualified array converts to a pointer to the qualified element type (2026-12-12)

From: the `fix/const-array-decay` worker [AGENT]. Contract D21; record `2026-12-12_const-array-decay-record.md`;
witness `scripts/check_const_array_decay.sh` (ladder row 1); upstream-tray report 104. [USER 2026-12-12] ruled
the fix.

## What changed

One arm of `GenTyping.perform_decays` (generated from `frontend/model/ail/genTyping.lem`): the pointer type an
array lvalue converts to carries the lvalue's qualifiers on the pointed-to type (C17 6.7.3#9, 6.3.2.1#3), where
upstream builds it unqualified. Both engines change together.

- Programs that discard the qualifier of a qualified array (`int *p = ys;` for `const int ys[2]`, an argument,
  a return, `&ys[0]`, a direct store to an element) are rejected at typing. Before, they elaborated to Core
  and a store was UB064 at run time.
- On accepted programs, the Ail type annotation of the decayed array is `Pointer qs elem`. The elaborated Core
  of a program that reads a const array through a pointer to const is unchanged on the witness controls: the
  qualifier of a pointed-to type does not reach Core's ctype for a load or store there. `_Generic` on a
  qualified array now selects the `const` association, so the Core of such a program changes (it selects a
  different expression).

## What you need to do at the re-pin

- No binder, signature or instance changed. No hand-written Lean file changed and no proof moved.
- `GenTyping.perform_decays` has one more `let` and `match` in its body. A proof of yours that unfolds it
  through the array arm needs that step; nothing in this repository unfolds it.
- A quoted Core module of a program in the classes above either no longer exists (the program is rejected) or,
  for `_Generic` on a qualified array, differs. Re-quote those.

## Limits

Tray 93 (run-time const checks on compound literals, parameters and struct members) is unchanged. The witness
is 54 programs.
