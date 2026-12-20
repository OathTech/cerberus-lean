# Park record and handoff: the const-array-decay fix (contract D21) is NOT landed (2026-12-20)

Written by the session that did the work [AGENT 2026-12-20], at the user's request for a handoff
[USER 2026-12-20]. This record ends that session's work on the slice. It is on the branch
`fix/const-array-decay` only; the mainline (`mdd/cerberus-lean`, `fd7273ad9`) has none of this.

**State in one paragraph.** The branch head before this record, `48619da93`, carries a one-hunk fix in the
shared Lem model, a 54-program witness lane, the re-pins and the documents. An independent pre-merge review
(2026-12-12) confirmed one defect in it, for multi-dimensional arrays (section 2). The user was asked to choose
between three ways forward (section 3) and has not ruled. Nothing may land until that ruling is applied, the
documents are corrected, the full ladder is green on the resulting commit and the user signs off. **The other
documents on this branch (the record of 2026-12-12, the CONTRACT D21 entry, tray report 104, the three consumer
notes, the VALIDATION/SUPPORTED/REFERENCE rows) describe the fix as written and contain the claims section 4
lists as wrong. Do not treat them as current until they are corrected.**

## 1. What is on the branch

- `381cc651a`: upstream-tray report 104 (Markdown).
- `48619da93`: the slice. `frontend/model/ail/genTyping.lem`, the array arm of `perform_decays`: the pointer an
  array lvalue converts to is rebuilt with the lvalue's qualifiers on the pointed-to type.
  `tests/const_array_decay/` (54 programs, `expected.txt`, `gcc.txt`, `pristine.txt`),
  `scripts/check_const_array_decay.sh` wired into `scripts/test_unit.sh` (row 1) and `scripts/LADDER.md`;
  `scripts/fork_drift_manifest.txt` re-pinned (genTyping.lem, genTyping.ml, dated NOTE);
  `scripts/exec_ci_baseline.txt` row of `0296-global_const_array.undef.c` re-recorded `UB_MATCH` → `CERB_SKIP`;
  `scripts/upstream_oracle_differences.json` row `ci/0296-global_const_array.undef.c`; the documents.
- This record.

The decision history ([USER 2026-12-12]: fix rather than refuse, after a refusal was worked out and found
worse) is in `2026-12-12_const-array-decay-record.md` section 2. That ruling was given for an unambiguous
one-arm fix; it does not settle section 3 below.

## 2. The review's confirmed defect

Independent reviewer, 2026-12-12, on `48619da93`; reproduced by the author the same day (fixed engines of the
worktree, pristine upstream `c3ff8c53f`, gcc 15.2).

Cerberus's ctype has one form, `Pointer qs (Array elem n)`, for both "pointer to an array of const int" (what
C17 6.7.3#9 gives `zs` for `const int zs[2][2]`: the qualifier is on the element, the array type is
unqualified) and "pointer to a const-qualified array" (C23's reading). Upstream already treats that form the
C23 way: `void *v = &ys;` for `const int ys[2]` is rejected by pristine upstream. The fix makes the decay of a
multi-dimensional qualified array produce that form, so valid C17 programs in which such a pointer meets
`void *` move to the C23 answer:

| Program (each one line; `zs` is `const int zs[2][2]={{1,2},{3,4}}`, `v` a `void *`) | gcc `-std=c11` | gcc `-std=c23` | pristine | fixed (both engines) |
|---|---|---|---|---|
| `void *v = zs;` | accepts | rejects | accepts | **rejects** |
| `_Generic(1 ? zs : v, void*:1, const void*:2)` | 1 | 2 | 1 | **2** |
| `_Generic(zs, const int (*)[2]:1, int (*)[2]:2, default:3)` | 1 | 1 | 2 | 1 |
| `void *v = &ys;` (one-dimensional; not touched by the fix) | accepts | rejects | rejects | rejects |

Rows one and two are regressions against C17 and against upstream; row three is the improvement the same
mechanism buys; row four is upstream's existing behaviour of the same kind. The reviewer's newly rejected
C17-valid programs (gcc C11 accepts each with exit status 1, pristine answers `Specified(1)`, the fixed engines
reject with "incompatible pointer types initializing 'void*' with an expression of type 'const signed
int*[2]'" or the analogous text):

```c
const int zs[2][2]={{1,2},{3,4}}; int main(void){ void *v = zs; return v != 0; }
const int zs[2][2]={{1,2},{3,4}}; int main(void){ void *v = &zs[1]; return v != 0; }
const int zs[2][2]={{1,2},{3,4}}; static int f(void *p){ return p!=0; } int main(void){ return f(zs); }
const int zs[2][2]={{1,2},{3,4}}; int main(void){ void *v; v = zs; return v != 0; }
struct S { int a[2][2]; }; int main(void){ struct S t; t.a[0][0]=1; const struct S *s=&t; void *v = s->a; return v != 0; }
const int zs[2][2]={{1,2},{3,4}}; int main(void){ int b=0; void *v=&b; void *w = 1 ? zs : v; return w != 0; }
```

and the changed `Defined` answer:

```c
const int zs[2][2]={{1,2},{3,4}}; int main(void){ int b=0; void *v=&b; return _Generic(1 ? zs : v, void*:1, const void*:2); }
```

One-dimensional arrays are not affected. The reviewer ran about 60 valid and 50 invalid programs over
one-dimensional and other shapes (volatile writes, `?:`, comparisons, casts, `sizeof`, initializers, array
parameters, compound literals, typedefs, unions, nested structs, libc calls with `--libc`) and found the fixed
engines equal to gcc and to each other on all of them, apart from the programs above.

## 3. The decision that is open (the user's)

1. **Narrow the fix to arrays whose element type is not itself an array** (the author's recommendation
   [AGENT 2026-12-12]). One-dimensional arrays stay fixed, including a row of a two-dimensional array (`int *p =
   zs[0];` is rejected, the row being an lvalue with the qualifiers). For the outer decay of a
   multi-dimensional array upstream's behaviour stays as it is: `int (*p)[2] = zs;` stays accepted and the
   third row of the table stays wrong, both to be declared in tray 104 and the contract entry as the part not
   fixed. No valid program moves away from upstream. Not yet implemented or measured: the expected effect on
   the witness set is that `v_2d_ptr`, `v_typedef_2d`, `v_struct_2d_ptr`, `g_typedef_2d` and `g_struct_2d`
   change (some back to pristine's answer, to be re-classed as declared gaps), and the others stay; measure,
   do not assume.
2. **Keep the fix as written and declare the C23 reading** for pointers to qualified arrays. More violations
   caught, row three right; valid C17 programs rejected and one valid answer changed away from gcc-C11 and
   upstream. By the project's rule on upstream's judgement this is the fork choosing a reading on a hard case.
3. **Change the type representation** so C17's reading is expressible. A large change to upstream's model; the
   user had already rejected designs of that weight for this defect.

## 4. Other review findings, to be fixed on the branch whatever the ruling

Each was accepted by the author; none is fixed yet.

- The 2026-12-12 record (section 6) and the contract entry say C17's reading of array qualification is
  modelled and C23's is not. False for the shapes of section 2.
- The record says all qualifiers are carried, naming `restrict`. A restrict-qualified array element
  (`int *restrict a[2]`) is rejected before and after the change ("restrict requires a pointer"; gcc accepts),
  so nothing was shown for `restrict`. `_Atomic` arrays are refused in both. (The `restrict` rejection is
  itself an upstream defect that is not in the tray.)
- The consumer notes say the elaborated Core changes only for `_Generic`. `sizeof(a+0)` for a const array now
  elaborates to `Ivsizeof('const signed int*')` where it was `Ivsizeof('signed int*')` (same answer): the
  pointee qualifier does reach Core ctypes. The measured statement that holds is narrower: byte-identical Core
  on the 22 witness controls.
- The count of 8,204 swept test programs (record, contract, VALIDATION, commit message) was taken with 45
  witnesses; the tree has 8,213 tracked `tests/**/*.c` after the last nine were added. Re-run the sweep on the
  final change (old oracle against new, `--nolibc --pp=core`, exit status per file) and state its count.
- The record's list of inspected sites omits the `lvalue_coercion` / `rvalue_coercion` uses in
  `genTyping.lem` (near lines 695, 712, 1339, 1587, 1603, 1619, 1955 of the branch's file). The reviewer read
  them as not live for arrays; the record should say they were looked at and why.
- Witness gaps: no row for the `void *` shapes of section 2, none for a write to a volatile non-const array,
  none in libc mode. The reviewer's probes of the last two pass.
- The new `| ty' -> ty'` arm of the hunk is unreachable and returns the array type silently; make it fail
  loudly (fail-closed rule).
- Tray 104: its "Affected" header names `array_coercion` while the patch is in `perform_decays`; its suggested
  patch has the section-2 effect and does not say so; "6.5.1.1#2 as amended by DR 481" is loose (C17's text
  already includes it).
- `tests/ci/expected/0296-global_const_array.undef.c.expected` (upstream's file) still says UB064; no ladder
  lane was seen reading it. Decide whether to leave it with a note.
- Not checked by anyone: a libc string-function program on a `const char` array (strcpy/strcat/strlen/strchr)
  timed out at 120 s on the fixed and the unfixed engines alike.

## 5. Evidence status

- A full ladder run on `f7bcd6a37` (an earlier state of the branch: the fix and 45 witnesses) was 48/48. It is
  not landing evidence for anything.
- The certifying run on `48619da93` was stopped by the author after 2 of 48 commands, when the review's defect
  made the commit one that would not land. No full run exists on `48619da93`.
- Run and green on `48619da93`'s content before it was committed: the witness lane with its self-test (54
  programs; plants `pristine` and `lean-fixed` caught), the fork-drift gate after the re-pin, the pristine
  instrument on `ci/0296` alone (`reviewed_difference`), `test_exec.sh --check-baseline=scripts/exec_ci_baseline.txt
  tests/ci` (0 regressions).
- The evidence directories were scratch and have been deleted; everything above is reproducible from the
  branch with the commands named.

## 6. To finish the slice

1. Get the user's ruling on section 3.
2. Apply it; make the unreachable arm loud; extend the witnesses (section 4); re-derive `expected.txt` with
   `scripts/discard_witness.py tests/const_array_decay --derive-exec`, gcc's and pristine's answers by hand as
   before (pristine binary: `.validation-foundations/independent-oracle-v2/cerberus/_build/default/backend/driver/main.exe`
   with `CERB_INSTALL_PREFIX` at its `_build/install/default`); re-pin the two fork-drift rows (the genTyping
   pins move again) with a dated NOTE; re-check the `ci/0296` register row and baseline row still hold.
3. Correct every document listed in the state paragraph, and the counts.
4. One coherent commit; re-derive the trees (`make clean-prelude-src`, `DUNE_CACHE=disabled scripts/bootstrap.sh
   build`, `scripts/bootstrap.sh oracles`), `scripts/preflight.sh`, then `python3 scripts/release.py --mode full`
   on the exact commit (`CERB_MEM_MAX=32G`, `CERB_UPSTREAM_TREE` exported as preflight prints).
5. A fresh independent review (the first reviewer's scope was unrestricted; ask the second to test the ruling's
   boundary hard).
6. Ask the user for sign-off with the evidence; ff-only; the primary checkout follows (rebuild, row 1); landing
   note; the push is the user's, from a terminal outside the sandbox; then send the landed hash and the
   consumer-relevant summary to the refinedc-lean release session, which reported the defect and was told on
   2026-12-12 that the fix was in progress and not landed.

The worktree `worktrees/fix-const-array-decay` is primed (switch link, LemLib source, its own oracles) and its
binaries are those of `48619da93`.

## 7. Two further observations from refinedc-lean, not yet filed (2026-12-12)

Sent by the refinedc-lean release session, which is not blocked by them. Both reproduced by the author on
pristine upstream `c3ff8c53f` and on both mainline engines at `fd7273ad9` (oracle and Lean agree), so both are
upstream behaviours the fork mirrors. Neither is in the upstream tray. The user was asked whether to file them
and whether the first gets a refusal or fix; no answer yet. The cause given for the first is the reporter's
reading of `translation.lem` and was not verified here.

**(a) Compound shift assignment is defined where ISO C leaves it undefined.** A silently defined answer:

```c
int main(void) { int x = 200; long long n = 40; x >>= n; return x; }            /* Specified(0) on all three */
int main(void) { int x = 200; long long n = 40; return x >> n; }                /* UB51b_shift_too_large on all three */
int main(void) { unsigned x = 200; long long n = 40; x <<= n; return x; }       /* Specified(0) */
int main(void) { int x = 1073741824; long long n = 1; x <<= n; return x == (-2147483647 - 1); }   /* Specified(1) */
```

C17 6.5.16.2#3 with 6.5.7#3: the shift's operands are promoted separately and the result has the promoted left
type, so a count of 40 on a 32-bit left operand is undefined. Reporter's trace: the `AilEcompoundAssign` arm of
`frontend/model/translation.lem` (about lines 2618-2650 at `3d07098b8`) types the synthesised binary expression
with the usual arithmetic conversions for every operator other than `+`/`-`, shifts included, so the shift is
done at `long long`. By the project's rule that no silently wrong answer is tolerated, this wants a tray report
and a decision (refusal or fix) as its own slice.

**(b) No conversion of the value at an atomic store or an `_Atomic` initialiser.** A loud stop, not a wrong
answer:

```c
#include <stdatomic.h>
int main(void) { atomic_bool n = 0; int d = 256; atomic_store(&n, d); return atomic_load(&n); }   /* --libc */
int main(void) { int d = 259; _Atomic(unsigned char) m = d; return m; }
int main(void) { int d = 259; _Atomic(unsigned char) m; m = d; return m; }      /* control: Specified(3) */
```

The first two stop on all three: upstream's assertion in `bytes_of_int` (`memory/concrete/impl_mem.ml`), the
fork's oracle exit 125 and the Lean engine's mirrored-upstream-crash stop (`CerbMem.intToBytes`, `i= 256` and
`i= 259`, 8 bits). gcc returns 1 and 3. C converts the value in both places (7.17.7.1; 6.7.9#11). Wants a tray
report; whether the crash becomes a declared refusal is the usual refinement.
