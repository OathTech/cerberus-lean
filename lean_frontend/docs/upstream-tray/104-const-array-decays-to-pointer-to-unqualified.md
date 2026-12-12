# A const-qualified array converts to a pointer to an UNQUALIFIED element type, so a discarded qualifier is not diagnosed

**Affected:** `frontend/model/ail/ailTypesAux.lem` @ `c3ff8c53f`: :987 (`array_coercion`: `Array elem_ty _ -> Pointer no_qualifiers elem_ty`); the same shape in `frontend/model/ail/genTypesAux.lem` (`GenArray ty _ -> GenPointer no_qualifiers ty`).

## Description

C17 6.7.3#9: when the specification of an array type includes type qualifiers, the element type is so qualified. So `const int ys[2]` has elements of type `const int`, and `ys` converts (6.3.2.1#3) to `const int *`. Initializing or assigning an `int *` from it, or passing it to an `int *` parameter, discards the qualifier of the pointed-to type, which violates the constraint of simple assignment (6.5.16.1#1, reached through 6.7.9#11 for an initializer and 6.5.2.2#2 for an argument). A direct assignment `ys[0] = 1` violates 6.5.16#2 (the left operand is not a modifiable lvalue).

Cerberus's Ail typing gives the converted array the type `int *`: the array-to-pointer conversion builds a pointer with no qualifiers on the element type it finds in the array type, and the qualifier of the declaration is not there. None of the four programs below is diagnosed. A const SCALAR is: `const int y; int *p = &y;` is rejected at 6.7.9#11.

Where the program then stores through the pointer, the run reports `UB064_modifying_const`; where it only reads, the run is a defined result from a program that has a constraint violation.

## Reproducers

```c
const int ys[2] = {1, 2};
int main(void) { int *p = ys; *p = 1; return ys[0]; }           /* (a) initializer   */
```
```c
const int ys[2] = {1, 2};
int main(void) { int *p; p = &ys[0]; return *p; }               /* (b) assignment    */
```
```c
const int ys[2] = {1, 2};
int g(int *q) { return q[1]; }
int main(void) { return g(ys); }                                /* (c) argument      */
```
```c
const int ys[2] = {1, 2};
int main(void) { ys[0] = 1; return ys[0]; }                     /* (d) direct store  */
```

Upstream: (a) `Undefined {ub: "UB064_modifying_const", stderr: "", loc: "<2:31--2:37>"}`; (b) `Defined {value: "Specified(1)", stdout: "", stderr: "", blocked: "false"}`; (c) `Defined {value: "Specified(2)", stdout: "", stderr: "", blocked: "false"}`; (d) `Undefined {ub: "UB064_modifying_const", stderr: "", loc: "<2:18--2:27>"}`. gcc: each is an error under `-pedantic-errors` (a discarded `const` qualifier for (a) to (c), assignment of a read-only location for (d)).

Control, diagnosed by upstream: `const int y = 1; int main(void) { int *p = &y; return *p; }` (the 6.7.9#11 constraint).

(Measured 2026-12-11 with `cerberus --nolibc --exec --batch --mode=exhaustive` on the un-forked upstream binary and runtime @ `c3ff8c53f`; gcc 15.2 `-std=c11 -pedantic-errors -fsyntax-only`. Reported by a consumer, refinedc-lean, which saw its own front end receive an ordinary store to `ys` for (a), and saw the same in upstream RefinedC `2e89846b` with its Cerberus `f11e6b33`. Upstream's own tests `tests/ci/0296-global_const_array.undef.c` and its `cheri-ci` copy expect the run-time UB for a direct store.)

## A valid program with a wrong answer

```c
const int ys[2] = {1, 2};
int main(void) { return _Generic(ys, const int *: 1, int *: 2, default: 3); }
```

Upstream: `Defined {value: "Specified(2)", stdout: "", stderr: "", blocked: "false"}`; gcc: exit status 1. The
controlling expression undergoes the array-to-pointer conversion (6.5.1.1#2 as amended by DR 481) and has type
`const int *`.

A store through a `const struct S *` to an array member of a non-const object is not caught at run time either
(the object is not const), so it runs silently:

```c
struct S { int a[2][2]; };
int main(void) { struct S t; t.a[1][1] = 4; const struct S *s = &t; s->a[1][1] = 2; return 0; }
```

Upstream: `Defined {value: "Specified(0)", ...}`; gcc: assignment of a read-only location.

(Both measured 2026-12-12, same binary and flags.)

## Suggested fix

The live site is the array arm of `perform_decays` in `frontend/model/ail/genTyping.lem` (@ `c3ff8c53f` :1840,
under `(* TODO: qualifiers?? *)`), which has the lvalue's qualifiers `qs` in hand and discards them:

```
-              AnnotatedExpression (GenRValueType (inject_type (AAux.array_coercion ty)))
+              AnnotatedExpression (GenRValueType (inject_type decayed_ty))
```

with `decayed_ty` the result of `AAux.array_coercion ty` rebuilt as `Pointer qs elem_ty`. Nested arrays need
nothing more: the row of a const two-dimensional array is an lvalue with the same qualifiers. With this change
upstream's own `tests/ci/0296-global_const_array.undef.c` is rejected at typing (6.5.16#2) where it expects the
run-time UB064.

## Fork status

Fixed in the fork (contract D21, 2026-12-12), with the patch above, a registered fork-ahead delta; both engines
change together (shared Lem). `scripts/check_const_array_decay.sh` pins 54 programs on both engines (27
constraint violations, 22 valid controls, 5 `_Generic` programs), with gcc 15.2's answers beside them and the
upstream answers recorded above as its negative control. Record:
`lean_frontend/docs/2026-12-12_const-array-decay-record.md`.
