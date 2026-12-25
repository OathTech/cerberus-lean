# Upstream report drafts — index

> Cerberus developers: start with [README.md](README.md), the reader's guide to this directory.

Prepared reports for Cerberus and related upstream projects. Code references
inside individual reports were checked at the pins and dates stated there;
this index does not revalidate every historical file:line against today's
upstream. Filing is the operator's call. Report 07 remains for the record by
default.

Upstream backports (not new filings): [PR 1020, pointer-to-_Bool arguments
under inner_arg_temps](backport-pr1020-inner-arg-temps.md), adopted in the
2026-10-21 mode slice; checkpoint status is in the linked slice record.
Report [15](15-bool-float-conversion-truncation.md) is fixed upstream by
`3230aa494` and backported in I0b of that slice. This records the fix's
disposition, not an external submission or issue closure. Since stage 1 of
the merge-base bump (2026-10-30, base `c3ff8c53f`,
`../2026-10-29_merge-base-bump-stage1-record.md`) both backports are
upstream's own text, carried by the base; reports 01, 04 and 15 are
closed in this index as fixed upstream and carried ([USER 2026-10-29] Q10).
Report 33 was closed with them and is REOPENED ([USER 2026-11-10]): the
upstream commit its closure rested on, `cee382443`, changed branching on an
unspecified value only, and the 2026-11-10 re-run at `c3ff8c53f` shows the
additive-operator verdict the report asks about unchanged (row 33; the
status at the top of the report);
report 67 (the b3e11ea33..736690a65 window) is open as filed, its one-line
backport a registered fork-ahead delta until stage 2.

The witness corpora (programs with gcc's, pristine upstream's and the fork's answers pinned) and how to run one program
from them without this repository's test ladder: [CORPORA.md](CORPORA.md).

## Submission status

The Recorded-state and Submission-evidence columns were reconciled on 2026-09-25 against committed records at Cerberus
`c13a1054133b49c954fe27ac4c1b4e33a418c51f` and have been amended row by row since; the CLASS and STATE columns and rows
72-77 date from 2026-11-10, when no submission state was re-examined. These are recorded submission
states, not a fresh GitHub issue-status census. **Draft** = prepared with no
recorded submission; **Sent** = transmitted without an issue URL;
**Filed** = recorded issue URL; **Closed** = recorded upstream closure.
A fork-side fix does not mean Filed or Closed. This tray holds issue reports only, not patches.

Derived inventory (2026-09-29): 53 report files, **48 Draft, 4 Sent, 1 Filed, 0 Closed** (the four Sent = the ISO-fix register's reports 10/11/13/40, communicated privately to the maintainers; report 19, the register's DEFERRED row R4, stays Draft).
Added since that count: report 49 (2026-10-03, Draft); reports 50–53 (2026-10-07, Draft, PNVI arc S4 —
the `--switches` fail-open parser, the `combine_prov` crash on upstream's own PNVI litmus suite, the debug
`Printf.printf` arm, `array_shift_ptrval`'s crash on a symbolic pointer via `memcpy`).
Report 55 (2026-10-17, Draft): UB088 reported regardless of whether the caller uses the value (ISO §6.9.1#12),
raised by the consumer cerberus-caesium; number 54 is held by the in-flight PNVI lane branch.
Report 58 (2026-10-20, Draft): the oracle's literal library-location test rejects its own cpp `./` header spelling under a relative runtime;
since 2026-10-26 the fork's oracle classifies by resolved directory (quotation hygiene Q1, a fork-ahead delta; the report stands for upstream).
Reports 56–57 (2026-10-19, Draft): `memcpy` on overlapping objects copies silently (the memory model's TODO) and
`aligned_alloc` with an invalid alignment allocates (the proxy checks only the size clause), cerberus-caesium's items
G1/G2; since 2026-10-20 the fork REFUSES both cases in both engines (contract D10, a fork-ahead refusal noted in each
draft's Origin; the drafts stay Draft — they report upstream's TODOs, not the refusal).
Report 59 (2026-10-20, Draft; the orchestrator assigned this number): union initializers — the
desugarer (`desugaring_init.lem`) builds every braced union initializer as the FIRST member whatever the designators say
(its own TODO and level-0 "is WRONG for union" print; 12 silent-wrong rows against gcc 13), plus three neighbouring
initializer defects it does not record (a struct/union VALUE as a member initializer rejected; a designated union
compound literal in the initializer position rejected, elsewhere silently wrong; a designated union inside a struct dying
on draft 08's `AilEinvalid` internal error) and an anonymous union member flattened into the enclosing struct's layout;
since 2026-10-20 the fork REFUSES part (a) in both engines (contract D11, fork-ahead; the draft stays Draft).
Reports 60–63 (2026-10-20, Draft, the upstream-uncertainty survey `docs/2026-10-20_upstream-uncertainty-survey-record.md`):
anonymous struct/union members spliced into the containing aggregate (silent wrong layout/aliasing/initialisation),
compound assignment elaborated with the left operand duplicated (a call in the lvalue runs twice; `a[i++] += v` is a
false UB035), `wchar_t`'s unsigned range vs signed representation (an assertion on a negative value), and
`decode_character_constant`'s crash on multi-character and non-ASCII constants. Numbering: 58 (Core quoting) and 59 (union
initializers) precede these on the mainline; reconciled at the rebase of 2026-10-21. Since 2026-10-26 the fork REFUSES
report 60's case in both engines (contract D12, a fork-ahead refusal noted in the draft's Origin; the draft stays Draft —
it reports the splice and asks for the feature). Two survey findings already have tray entries whose upstream
status changed after our merge-base (upstream/master fetched 2026-10-20): report 15 (`_Bool` from a floating
value) is fixed by upstream `3230aa494` and report 04 (the pure shift of a null pointer) by `f4a3a3d54`; a backport
of each was proposed (as written on 2026-10-20; superseded: both fixes are in the base `c3ff8c53f` since 2026-10-30, and
both tray files were closed with a status line and a re-run on 2026-11-10).
Reports 72–77 (2026-11-10, Draft, the reporting slice — roadmap `../2026-11-10_roadmap-maintenance-and-reporting.md` item 2): the sibling
findings of the true-bug audit of 2026-11-04 that had no report, and the crash sites that had none (`sscanf`, statement
expressions, the `argv` store, the GNU `?:`, the library stubs and header gaps, non-finite floating-to-integer conversion). The
same pass re-ran reports 04, 08, 10, 12, 15, 21, 22, 23, 30, 31, 33, 34, 47, 61, 62 and 63 on pristine upstream at `c3ff8c53f` and
appended a dated re-run section to each (01, 18, 39 and 45: a status or locus note, not a run).
Issue 1010 is recorded below but has no tray report, so is outside this count.
Draft duplicate searches must be repeated before filing; the dated search
notes below establish only what was checked then.

### How to read the CLASS and STATE columns (added 2026-11-10, the reporting slice)

[AGENT 2026-11-10] Every report has one CLASS and one STATE. The classes were assigned by the agent in the reporting
slice (roadmap `../2026-11-10_roadmap-maintenance-and-reporting.md`, item 2) and are open to the operator's revision.

**CLASS** — what kind of finding the report is:

- `semantics` — a question of C's meaning that any implementation of the model has to answer: a wrong value, a false
  undefined-behaviour verdict, a missed one, a conforming program rejected, a missing language or library feature.
  Defects of the shipped C library (`runtime/libc`) are classed here by their symptom.
- `robustness` — the tool crashes, raises an internal error or does not terminate where a value, a verdict or a
  diagnostic belongs. A report whose title is the crash is classed here even when the same mechanism also gives a wrong
  value (62; 26's `*` forms), and whatever its title says when every reproducer crashes or hangs (47). One hardening
  note that claims no clause is kept here too (31, withdrawn as a C17 defect report).
- `code` — an artifact of the present code or build rather than of C: a one-token slip whose intended meaning is not
  in question (01, 39), the Core printer and parser (02, 03, 35, 65), diagnostic text, the command line, a path test, a
  comment, an internal invariant, a proposal.

The five reports for other projects (`lean4/`, `lem/`, `ocaml/`) carry the class of the finding in their own project.

**STATE in the fork** — what the fork's two engines do today with the report's case, against pristine upstream at the
merge-base `c3ff8c53f`:

- `fixed (Dn)` — the fork answers as the report asks; `Dn` is the row of `lean_frontend/CONTRACT.md` that declares the
  change. A fix made before the contract rows existed says where it is recorded instead.
- `refused (Dn)` — the fork stops with a declared, attributed refusal in place of upstream's answer or crash (a
  refusal is not a fix: the report still asks upstream for the feature or the verdict). The PNVI refusals carry their
  `R-PNVI-nn` identifiers.
- `unchanged` — the fork behaves as pristine upstream does at `c3ff8c53f`. `unchanged (fixed in the base)` means
  upstream fixed it before `c3ff8c53f` and the fork carries upstream's text. A dash after the state introduces a
  qualification that must be read with it (33; 20 and 62 carried one from 2026-11-10 to 2026-11-14 for the fork's
  `WCHAR_MAX > 0` defect, corrected on 2026-11-14 — their rows say so in words).
- `n/a` — a report for another project.

A dagger (†) marks a state observed by running the report's reproducer on the fork's engines on 2026-11-10 (20 and
62: again on 2026-11-14, after the correction); the others are the state the report or this index recorded earlier,
not re-run in that pass.

Counts (derived from the table below by script, re-derived 2026-11-10 after the pre-merge review's dispositions; 81 rows
= 76 Cerberus reports + 5 for other projects). By class, all rows: semantics 43, robustness 22, code 16; Cerberus
reports only: semantics 41, robustness 20, code 15. By state, Cerberus reports: unchanged 44 (3 of them fixed
in the base: 01, 04, 15; 33 is open again, reopened 2026-11-10, and is plainly unchanged; 31 is withdrawn as a
C17 defect report), fixed 21 (one of them, 40, in the Lean engine only; one, 20, corrected on 2026-11-14 after a defect of its first patch), fixed in part and
refused in part 1 (26), refused 10 (59 in part); other projects, n/a 5. Class by state, Cerberus reports:
semantics 23 unchanged / 12 fixed / 6 refused; robustness 12 unchanged / 5 fixed / 1 fixed and
refused / 2 refused; code 9 unchanged / 4 fixed / 2 refused.

Added 2026-11-20 ([AGENT 2026-11-20], the discarded-constructs census, `../2026-11-20_discarded-constructs-census.md`;
record `../2026-11-20_attribute-preservation-record.md`): reports 78-99, 22 rows, NOT included in the counts above (which are
the 2026-11-10 derivation): by class semantics 10, robustness 11, code 1; by state fixed (D19) 3 (78, 80, 84), fixed, refused
and diagnosed (D19) 1 (79), fixed in part (D19) 1 (83), refused (D19) 3 (81, 82, 99), refused in part (D19) 1 (85: `#pragma pack`), unchanged 13 (86-98). Each state was
observed by running the report's reproducers on the fork's engines and on pristine `c3ff8c53f` on 2026-11-20.

| Report | CLASS | STATE in the fork | Recorded state | Submission evidence |
|---|---|---|---|---|
| [01-float-mul-is-addition.md](01-float-mul-is-addition.md) | code | unchanged (fixed in the base) | Filed; fixed upstream (`766073467`), carried by the base since stage 1 of the merge-base bump (2026-10-30; ISO-fix register R6 retired) | [Cerberus #1009](https://github.com/rems-project/cerberus/issues/1009), operator 2026-08-19 |
| [02-pp-core-unparseable-forms.md](02-pp-core-unparseable-forms.md) | code | unchanged | Draft | No submission recorded |
| [03-pp-core-ambiguous-output.md](03-pp-core-ambiguous-output.md) | code | unchanged | Draft | No submission recorded |
| [04-null-pointer-arith-crash.md](04-null-pointer-arith-crash.md) | robustness | unchanged (fixed in the base) † | Draft; fixed upstream (`f4a3a3d54`, `Fixes: cerberus-lean-04`), carried by the base since stage 1 of the merge-base bump (2026-10-30; both engines `UB046_array_pointer_outside`, record §4) | No submission recorded |
| [05-va-arg-missing-type-check.md](05-va-arg-missing-type-check.md) | semantics | unchanged | Draft | No submission recorded |
| [06-funinfo-has-proto-question.md](06-funinfo-has-proto-question.md) | code | unchanged | Draft | No submission recorded |
| [07-symbol-identity-fragility.md](07-symbol-identity-fragility.md) | code | unchanged | Draft | No submission recorded |
| [08-desugar-nested-init-internal-error.md](08-desugar-nested-init-internal-error.md) | robustness | unchanged † | Draft | No submission recorded |
| [09-address-constant-member-rejected.md](09-address-constant-member-rejected.md) | semantics | fixed (D17) † | Draft; fixed in the fork 2026-11-07 (fork-ahead delta, contract D17; the report carries the patch; 28 and 29 merged into it) | No submission recorded; to be filed |
| [10-decode-rejects-question-escape.md](10-decode-rejects-question-escape.md) | robustness | fixed (D18) † | Sent; fixed in the fork (2026-11-07, a fork-ahead delta: the `\?` arm in `decode.ml`; the Lean engine answered so since 2026-09-03 under the retired ISO-fix register row; record `../2026-11-07_half-mirrors-oracle-record.md`, patch against `c3ff8c53f` in the draft) | Communicated privately to the Cerberus maintainers by the operator, 2026-09-26 ([USER 2026-09-26] reported having notified the Cerberus maintainers privately); no public issue URL |
| [11-escaped-char-octal-roundtrip-corruption.md](11-escaped-char-octal-roundtrip-corruption.md) | semantics | fixed (D18) † | Sent; fixed in the fork (2026-11-07, a fork-ahead delta: `escaped_char` as the decoder's right inverse, every byte 0..255 round-tripping; the Lean engine answered so since 2026-09-03 under the retired ISO-fix register row; record `../2026-11-07_half-mirrors-oracle-record.md`, patch against `c3ff8c53f` in the draft) | Communicated privately to the Cerberus maintainers by the operator, 2026-09-26 ([USER 2026-09-26] reported having notified the Cerberus maintainers privately); no public issue URL |
| [12-bswap64-overflow-crash.md](12-bswap64-overflow-crash.md) | robustness | unchanged † | Draft | No submission recorded |
| [13-memcmp-hugesize-overflow-crash.md](13-memcmp-hugesize-overflow-crash.md) | robustness | fixed (D18) † | Sent; fixed in the fork (2026-11-07, a fork-ahead delta: `memcmp` counting on `Z`, the checked load's UB verdict reached; the Lean engine answered so since 2026-09-03 under the retired ISO-fix register row; record `../2026-11-07_half-mirrors-oracle-record.md`, patch against `c3ff8c53f` in the draft) | Communicated privately to the Cerberus maintainers by the operator, 2026-09-26 ([USER 2026-09-26] reported having notified the Cerberus maintainers privately); no public issue URL |
| [14-ailname-proxy-shadows-user-functions.md](14-ailname-proxy-shadows-user-functions.md) | semantics | unchanged † | Draft | No submission recorded |
| [15-bool-float-conversion-truncation.md](15-bool-float-conversion-truncation.md) | semantics | unchanged (fixed in the base) † | Fixed upstream; backported; carried by the base since stage 1 of the merge-base bump (2026-10-30, the I0b backport merged away) | Upstream `3230aa494`; inner_arg_temps I0b. No submission recorded |
| [16-snprintf-truncation-return-length.md](16-snprintf-truncation-return-length.md) | semantics | fixed (D16) † | Draft; fixed in the fork 2026-11-07 (fork-ahead delta, contract D16; the report carries the PATCH as a code snippet: the would-be length, formatting at n = 0, the UB verdict passed through) | No submission recorded; to be filed with the patch |
| [17-diagnostic-embeds-symbol-id.md](17-diagnostic-embeds-symbol-id.md) | code | unchanged † | Draft | No submission recorded |
| [18-monadic-list-combinators-non-tail.md](18-monadic-list-combinators-non-tail.md) | robustness | unchanged | Draft | No submission recorded |
| [19-dynamic-addrs-never-cleaned.md](19-dynamic-addrs-never-cleaned.md) | semantics | unchanged | Draft | No submission recorded |
| [20-size-t-integer-rank-uac.md](20-size-t-integer-rank-uac.md) | semantics | fixed (D14) †, corrected 2026-11-14: the patch the report carried from 2026-11-04 to 2026-11-14 made `WCHAR_MAX > 0` answer 0 (un-forked upstream and gcc: 1); the report now carries the corrected patch, which leaves `wchar_t` and `wint_t` as upstream has them (dry-run against `c3ff8c53f` quoted), and a section on what the first patch got wrong; observed on the fork's engines 2026-11-14 | Draft; fixed in the fork 2026-11-04 and corrected 2026-11-14 (fork-ahead delta, contract D14; the report carries the patch) | No submission recorded; to be filed |
| [21-provenance-lost-through-arithmetic-pvi.md](21-provenance-lost-through-arithmetic-pvi.md) | semantics | unchanged † | Draft | No submission recorded |
| [22-ptrdiff-strips-array-layer.md](22-ptrdiff-strips-array-layer.md) | semantics | unchanged † | Draft; fixed upstream (`d6eab7d91`, 2026-11-24, rems-project/cerberus PR 1063, on the independent report rems-project/cerberus issue 1062) before it was filed | No submission recorded; not to be filed. The fix arrives with stage 2 of the merge-base bump |
| [23-string-literal-init-of-char-array-members.md](23-string-literal-init-of-char-array-members.md) | semantics | unchanged † | Draft | No submission recorded |
| [24-stdio-buffer-not-flushed-at-exit.md](24-stdio-buffer-not-flushed-at-exit.md) | semantics | fixed (D15) † | Draft; fixed in the fork 2026-11-06 (fork-ahead delta, contract D15; the report carries the patch; 25 merged into it) | No submission recorded; to be filed |
| [25-atexit-not-run-on-main-return.md](25-atexit-not-run-on-main-return.md) | semantics | fixed (D15) † | Merged into 24 (2026-11-06); fixed in the fork | filed with 24 |
| [26-printf-star-width-crash.md](26-printf-star-width-crash.md) | robustness | fixed (D16: the `*` forms); refused (D16: `%n`, `%ls`, `%lc`, `%*%`) † | Draft; the `*` width/precision fixed in the fork 2026-11-07 (fork-ahead delta, contract D16; the report carries the remedy in PROSE, the fork's `load_star_argument` is the implementation), %n/%ls/%lc and `%*%` DECLARED REFUSALS in the fork (not a fix for upstream) | No submission recorded; to be filed with the fork's hunk against c3ff8c53f attached |
| [27-printf-hex-int-argument-ub153b.md](27-printf-hex-int-argument-ub153b.md) | semantics | unchanged † | Draft; the fork KEEPS the strict verdict (2026-11-07: upstream's defensible 7.21.6.1#9 reading, pinned as a UB row of scripts/check_printf_refusals.sh) | No submission recorded |
| [28-conditional-in-static-initializer.md](28-conditional-in-static-initializer.md) | semantics | fixed (D17) † | Merged into 09 (2026-11-07); fixed in the fork | filed with 09 |
| [29-string-literal-address-constant.md](29-string-literal-address-constant.md) | semantics | fixed (D17) † | Merged into 09 (2026-11-07); fixed in the fork | filed with 09 |
| [30-strncmp-zero-length.md](30-strncmp-zero-length.md) | semantics | unchanged † | Draft | No submission recorded |
| [31-calloc-overflow-check.md](31-calloc-overflow-check.md) | robustness | unchanged † | Draft; WITHDRAWN 2026-11-10 as a C17 defect report pending a primary-source check (the quoted overflow requirement is not in C11 and could not be verified in C17); kept as a hardening note: the multiplication wraps silently | No submission recorded |
| [32-float-evaluated-as-double.md](32-float-evaluated-as-double.md) | semantics | unchanged | Draft | No submission recorded |
| [33-unspecified-operand-exceptional-condition-question.md](33-unspecified-operand-exceptional-condition-question.md) | semantics | unchanged † — OPEN: reopened ([USER 2026-11-10]); the 2026-10-29 closure rested on `cee382443`, which changed branching on an unspecified value only, and the additive-operator verdict is unchanged at `c3ff8c53f` (re-run 2026-11-10) | Draft; open (reopened 2026-11-10). Upstream `cee382443`, in the base since 2026-10-30, makes branching on an unspecified value UB by default (`UB_CERB004_unspecified__if/while/do/switch`); it does not answer this report's question about the additive operator | No submission recorded |
| [34-aligned-alloc-zero-alignment-division-by-zero.md](34-aligned-alloc-zero-alignment-division-by-zero.md) | robustness | unchanged † | Draft | No submission recorded |
| [35-pp-core-grammar-mismatches.md](35-pp-core-grammar-mismatches.md) | code | unchanged | Draft | No submission recorded |
| [36-mk-conv-int-bypasses-impl-def-signed-conversion.md](36-mk-conv-int-bypasses-impl-def-signed-conversion.md) | semantics | unchanged | Draft | No submission recorded |
| [37-are-compatible-cross-tu-recursive-struct-nontermination.md](37-are-compatible-cross-tu-recursive-struct-nontermination.md) | robustness | fixed (no contract row; the report's fork-status section) | Draft | No submission recorded |
| [38-pememberof-cross-tu-struct-value-tag-identity.md](38-pememberof-cross-tu-struct-value-tag-identity.md) | semantics | unchanged | Draft | No submission recorded |
| [39-are-compatible-array-bound-typo.md](39-are-compatible-array-bound-typo.md) | code | fixed (no contract row; the report's fork-status section) | Draft | No submission recorded |
| [40-float-literal-hex-subnormal-double-rounding-inherited.md](40-float-literal-hex-subnormal-double-rounding-inherited.md) | semantics | fixed in the Lean engine only (ISO-fix register R5, no contract row) | Sent | Communicated privately to the Cerberus maintainers by the operator, 2026-09-26 ([USER 2026-09-26] reported having notified the Cerberus maintainers privately); no public issue URL |
| [41-struct-flexible-array-member-vs-sized-array-compatibility-question.md](41-struct-flexible-array-member-vs-sized-array-compatibility-question.md) | semantics | unchanged | Draft | No submission recorded |
| [42-unary-minus-floating-zero-sign-question.md](42-unary-minus-floating-zero-sign-question.md) | semantics | unchanged | Draft | No submission recorded |
| [43-many-many1-input-indexed-recursion-proposal.md](43-many-many1-input-indexed-recursion-proposal.md) | code | unchanged | Draft | No submission recorded |
| [44-concrete-allocator-euclidean-align-down-overlap-at-exhaustion.md](44-concrete-allocator-euclidean-align-down-overlap-at-exhaustion.md) | semantics | fixed (no contract row; the report's fork-status section) † | Draft | No submission recorded |
| [45-core-match-pattern-truncating-zip-arity.md](45-core-match-pattern-truncating-zip-arity.md) | code | fixed (no contract row; the report's fork-status section) | Draft | No submission recorded |
| [46-function-pointer-number-is-a-fresh-supply-artefact.md](46-function-pointer-number-is-a-fresh-supply-artefact.md) | semantics | unchanged | Draft | No submission recorded |
| [47-alignas-incomplete-type-not-diagnosed.md](47-alignas-incomplete-type-not-diagnosed.md) | robustness | fixed (no contract row; the report's fork-status section) † | Draft | No submission recorded |
| [48-funptrmap-keyed-by-number-conflates-libc-statics.md](48-funptrmap-keyed-by-number-conflates-libc-statics.md) | semantics | unchanged | Draft | No submission recorded |
| [49-par-results-returned-in-reverse-thread-order.md](49-par-results-returned-in-reverse-thread-order.md) | semantics | unchanged | Draft | No submission recorded |
| [50-switches-parser-fail-open.md](50-switches-parser-fail-open.md) | code | refused (R-PNVI-11, R-PNVI-12; no contract row) | Draft | No submission recorded |
| [51-combine-prov-crash-on-pnvi-litmus.md](51-combine-prov-crash-on-pnvi-litmus.md) | robustness | refused (R-PNVI-01; no contract row) | Draft | No submission recorded |
| [52-debug-printf-in-eff-array-shift-pnvi-arm.md](52-debug-printf-in-eff-array-shift-pnvi-arm.md) | code | refused (R-PNVI-10; no contract row) | Draft | No submission recorded |
| [53-array-shift-ptrval-crash-on-symbolic-pointer-memcpy.md](53-array-shift-ptrval-crash-on-symbolic-pointer-memcpy.md) | robustness | refused (R-PNVI-06; no contract row) | Draft | No submission recorded |
| [55-ub088-reported-regardless-of-use.md](55-ub088-reported-regardless-of-use.md) | semantics | unchanged † | Draft | No submission recorded |
| [56-memcpy-overlap-copies-silently.md](56-memcpy-overlap-copies-silently.md) | semantics | refused (D10) | Draft | No submission recorded; the fork REFUSES the case since 2026-10-20 (contract D10, fork-ahead, not a fix for upstream) |
| [57-aligned-alloc-invalid-alignment-allocates.md](57-aligned-alloc-invalid-alignment-allocates.md) | semantics | refused (D10) | Draft | No submission recorded; the fork REFUSES the case since 2026-10-20 (contract D10, fork-ahead, not a fix for upstream) |
| [58-relative-runtime-library-location.md](58-relative-runtime-library-location.md) | code | fixed (no contract row; quotation hygiene Q1) | Draft | No submission recorded; the fork's oracle implements the remedy since 2026-10-26 (quotation hygiene Q1, fork-ahead delta, not a fix for upstream) |
| [59-union-initializer-desugaring.md](59-union-initializer-desugaring.md) | semantics | refused (D11: part (a)); parts (b), (c) unchanged | Draft | No submission recorded; the fork REFUSES part (a) since 2026-10-20 (contract D11, fork-ahead, not a fix for upstream); parts (b) and (c) unchanged |
| [60-anonymous-members-spliced-into-containing-aggregate.md](60-anonymous-members-spliced-into-containing-aggregate.md) | semantics | refused (D12) † | Draft | No submission recorded; the fork REFUSES the case since 2026-10-26 (contract D12, fork-ahead, not a fix for upstream; the report stands) |
| [61-compound-assignment-duplicates-left-operand.md](61-compound-assignment-duplicates-left-operand.md) | semantics | refused (D13) † | Draft | The fork also refuses potential interference from a call, observable address inputs and some competing initializer stores. The draft covers the duplication, split updates and the distinct GNU `?:` diagnostic loss. No submission recorded. |
| [62-wchar-t-unsigned-range-signed-representation-crash.md](62-wchar-t-unsigned-range-signed-representation-crash.md) | robustness | unchanged † (the crash, and every other program of the report: since 2026-11-14 the fork answers each as un-forked upstream does; from 2026-11-04 to 2026-11-14 it answered `WCHAR_MAX > 0` with 0 where pristine and gcc answer 1, the report's fork-status paragraph; the report gained the `wint_t` and limit-macro table on 2026-11-14) | Draft | No submission recorded; the fork crashes as upstream does (an earlier plan for a declared refusal, [USER 2026-10-20], is not being carried out: the roadmap of 2026-11-10 reports the crash sites instead) |
| [63-character-decoding-crashes-on-multichar-and-utf8.md](63-character-decoding-crashes-on-multichar-and-utf8.md) | robustness | unchanged † | Draft | No submission recorded; the fork crashes as upstream does (an earlier plan for declared refusals, [USER 2026-10-20], is not being carried out: the roadmap of 2026-11-10 reports the crash sites instead) |
| [64-recursive-main-guard-bypassed.md](64-recursive-main-guard-bypassed.md) | semantics | unchanged | Draft | Report only; active driver bypasses guard; no submission recorded |
| [65-inner-arg-temps-core-symbol-loss.md](65-inner-arg-temps-core-symbol-loss.md) | code | fixed (no contract row; the fork's printer remedy) | Draft | Fork printer remedy and loader detector implemented; cross-mode multiplicity dispositioned; no submission recorded |
| [66-main-inner-arg-temps-comment.md](66-main-inner-arg-temps-comment.md) | code | unchanged | Draft | Report only; main uses the switch despite the exclusion comment; no submission recorded |
| [67-const-expr-sizeof-struct-not-found-window.md](67-const-expr-sizeof-struct-not-found-window.md) | robustness | fixed (no contract row; the backport of upstream `736690a65`) † | Draft; fixed upstream (736690a65) before it was filed | Regression window b3e11ea33..736690a65: a struct/union sizeof or _Alignof in an integer constant expression raises Not_found (the mini-run's Core file has no tag definitions); found by the merge-base bump stage 1, carried as a backport of the fixing line until stage 2. No submission recorded |
| [68-printf-floating-conversions-unparsed-false-invalid-format.md](68-printf-floating-conversions-unparsed-false-invalid-format.md) | semantics | refused (D16) † | Draft (2026-11-07); the fork parses the full 7.21.6.1#7-#8 syntax and REFUSES the unimplemented floating conversions (contract D16: a declared refusal, not a fix for upstream; the report asks for the conversions or an explicit error) | No submission recorded |
| [69-printf-j-z-t-modifiers-false-ub153b.md](69-printf-j-z-t-modifiers-false-ub153b.md) | semantics | fixed (D16) † | Draft (2026-11-07); fixed in the fork (fork-ahead delta, contract D16; the report carries the remedy in PROSE: the expected side normalised through the alias table) | No submission recorded; to be filed with the fork's hunk against c3ff8c53f attached |
| [70-printf-zero-flag-before-sign-and-hash-f-no-point.md](70-printf-zero-flag-before-sign-and-hash-f-no-point.md) | semantics | fixed (D16) | Draft (2026-11-07); fixed in the fork (fork-ahead delta, contract D16; the report carries the remedy in PROSE); two related findings kept as upstream has them (`%5%`, the space flag), the `%*%` form REFUSED, the `-0.0` finding filed apart as 71 | No submission recorded; to be filed with the fork's hunk against c3ff8c53f attached |
| [71-unary-minus-floating-zero-loses-sign.md](71-unary-minus-floating-zero-loses-sign.md) | semantics | unchanged | Draft (2026-11-07); NOT fixed in the fork (a translation-layer slice of its own; the report carries the remedy in prose) | No submission recorded |
| [72-sscanf-false-ub048-null-pointer-subtraction-in-shlim.md](72-sscanf-false-ub048-null-pointer-subtraction-in-shlim.md) | semantics | unchanged † | Draft (2026-11-10, the reporting slice: `sscanf` with any non-empty format is a false UB048 (the shipped library subtracts a null read pointer in `__shlim`)); unchanged in the fork | No submission recorded |
| [73-statement-expression-with-statement-inside-crashes-break-at-sseq.md](73-statement-expression-with-statement-inside-crashes-break-at-sseq.md) | robustness | unchanged † | Draft (2026-11-10, the reporting slice: a GNU statement expression containing an assignment, `++` or `if` dies in `break_at_sseq`); unchanged in the fork | No submission recorded |
| [74-program-argument-bytes-stored-through-character-decoder.md](74-program-argument-bytes-stored-through-character-decoder.md) | robustness | unchanged † | Draft (2026-11-10, the reporting slice: a backslash or non-ASCII byte in `--args` crashes `prepare_main_args`); unchanged in the fork | No submission recorded |
| [75-gnu-conditional-omitted-operand-internal-error.md](75-gnu-conditional-omitted-operand-internal-error.md) | robustness | unchanged † | Draft (2026-11-10, the reporting slice: the GNU `a ?: b` ends in an internal error, an unrelated one in integer-constant contexts (was a note in 61)); unchanged in the fork | No submission recorded |
| [76-libc-perror-strerror-stubs-and-missing-declarations.md](76-libc-perror-strerror-stubs-and-missing-declarations.md) | semantics | unchanged † | Draft (2026-11-10, the reporting slice: `strerror`/`perror` stubs; `<wchar.h>`, `<uchar.h>`, `<float.h>` gaps; `<math.h>` not linked); unchanged in the fork | No submission recorded |
| [77-floating-to-integer-non-finite-z-overflow.md](77-floating-to-integer-non-finite-z-overflow.md) | robustness | unchanged † | Draft (2026-11-10, the reporting slice: an infinity or NaN converted to an integer type is an uncaught `Z.Overflow` (15's residual)); unchanged in the fork | No submission recorded |
| [78-attribute-specifier-sequences-dropped.md](78-attribute-specifier-sequences-dropped.md) | semantics | fixed (D19) † | Draft (2026-11-20, the discarded-constructs census: attributes accepted by the grammar are dropped at 33 sites, an object's earlier declarations included; `cerb::byte` depends on its placement; `[[fallthrough]];` is rejected) | No submission recorded |
| [79-alignment-specifier-ignored-in-type-names-and-for-init.md](79-alignment-specifier-ignored-in-type-names-and-for-init.md) | semantics | fixed, refused and diagnosed (D19) † | Draft (2026-11-20, the discarded-constructs census: `_Alignas` in a compound literal's type name and on a for-init declaration is ignored; elsewhere in a type name it is accepted) | No submission recorded |
| [80-noreturn-return-operand-not-evaluated.md](80-noreturn-return-operand-not-evaluated.md) | semantics | fixed (D19) † | Draft (2026-11-20, the discarded-constructs census: the operand of `return` in a `_Noreturn` function is never evaluated: a false UB071) | No submission recorded |
| [81-atomic-qualifier-misplaced-on-parameters-and-block-declarators.md](81-atomic-qualifier-misplaced-on-parameters-and-block-declarators.md) | semantics | refused (D19) † | Draft (2026-11-20, the discarded-constructs census: the `_Atomic` qualifier is dropped from a parameter's object and applied to the whole declared type at block scope and in parameters) | No submission recorded |
| [82-array-parameter-qualifiers-land-on-element-type.md](82-array-parameter-qualifiers-land-on-element-type.md) | semantics | refused (D19) † | Draft (2026-11-20, the discarded-constructs census: type qualifiers inside the brackets of an array parameter qualify the element type; in a function definition the form is rejected) | No submission recorded |
| [83-old-style-parameter-lists-dropped.md](83-old-style-parameter-lists-dropped.md) | robustness | fixed in part (D19) † | Draft (2026-11-20, the discarded-constructs census: old-style identifier lists and declaration lists are dropped without a diagnostic in three shapes) | No submission recorded |
| [84-builtin-expect-macro-unparenthesised.md](84-builtin-expect-macro-unparenthesised.md) | code | fixed (D19) † | Draft (2026-11-20, the discarded-constructs census: `__builtin_expect(EXP, C)` expands to `((long)EXP)`: the cast binds to the first operand of the argument) | No submission recorded |
| [85-pragma-lines-skipped-by-the-lexer.md](85-pragma-lines-skipped-by-the-lexer.md) | semantics | refused in part (D19) † | Draft (2026-11-20, the discarded-constructs census: every `#pragma` line is skipped by the lexer; a `#pragma` on the last line is a parse error; the fork refuses `#pragma pack`) | No submission recorded |
| [86-block-scope-typedef-alignas-and-initializer-accepted.md](86-block-scope-typedef-alignas-and-initializer-accepted.md) | robustness | unchanged † | Draft (2026-11-20, the discarded-constructs census: a block-scope typedef accepts an alignment specifier and an initializer) | No submission recorded |
| [87-function-specifiers-on-non-functions-accepted.md](87-function-specifiers-on-non-functions-accepted.md) | robustness | unchanged † | Draft (2026-11-20, the discarded-constructs census: `inline` and `_Noreturn` are accepted on objects, parameters and typedefs) | No submission recorded |
| [88-declaration-declaring-nothing-accepted.md](88-declaration-declaring-nothing-accepted.md) | robustness | unchanged † | Draft (2026-11-20, the discarded-constructs census: a declaration that declares nothing is accepted) | No submission recorded |
| [89-parameter-qualifiers-lost-after-prior-declaration.md](89-parameter-qualifiers-lost-after-prior-declaration.md) | robustness | unchanged † | Draft (2026-11-20, the discarded-constructs census: a parameter's qualifiers and `register` are lost when the function was declared earlier) | No submission recorded |
| [90-qualified-function-type-at-block-scope.md](90-qualified-function-type-at-block-scope.md) | robustness | unchanged † | Draft (2026-11-20, the discarded-constructs census: a qualified function type declared at block scope is accepted (UB066 missed)) | No submission recorded |
| [91-char-array-initialized-from-prefixed-string.md](91-char-array-initialized-from-prefixed-string.md) | robustness | unchanged † | Draft (2026-11-20, the discarded-constructs census: a character array is initialized from a wide string literal) | No submission recorded |
| [92-excess-initializers-accepted.md](92-excess-initializers-accepted.md) | robustness | unchanged † | Draft (2026-11-20, the discarded-constructs census: excess initializers and out-of-range array designators are accepted and discarded) | No submission recorded |
| [93-const-not-enforced-on-compound-literals-parameters-members.md](93-const-not-enforced-on-compound-literals-parameters-members.md) | semantics | unchanged † | Draft (2026-11-20, the discarded-constructs census: modifying a const compound literal, parameter or struct member is not detected) | No submission recorded |
| [94-block-scope-static-thread-local-crashes.md](94-block-scope-static-thread-local-crashes.md) | robustness | unchanged † | Draft (2026-11-20, the discarded-constructs census: a block-scope `static _Thread_local` object crashes or has no definition) | No submission recorded |
| [95-composite-array-type-dropped-on-redeclaration.md](95-composite-array-type-dropped-on-redeclaration.md) | semantics | unchanged † | Draft (2026-11-20, the discarded-constructs census: a redeclaration with an incomplete array type replaces the complete one) | No submission recorded |
| [96-for-init-array-of-unknown-size-crashes.md](96-for-init-array-of-unknown-size-crashes.md) | robustness | unchanged † | Draft (2026-11-20, the discarded-constructs census: a `for`-init array whose size comes from its initializer crashes) | No submission recorded |
| [97-block-extern-redeclarations-of-internal-object-false-ub015.md](97-block-extern-redeclarations-of-internal-object-false-ub015.md) | semantics | unchanged † | Draft (2026-11-20, the second look at the attribute slice: two block-scope `extern` redeclarations of one internal-linkage object give a false UB015) | No submission recorded |
| [98-block-scope-typedef-merged-with-file-scope-typedef.md](98-block-scope-typedef-merged-with-file-scope-typedef.md) | semantics | unchanged † | Draft (2026-11-20, the second look: a shadowing block-scope typedef is treated as a redefinition of the file-scope one; a different type is rejected, the same type merged with its attributes) | No submission recorded |
| [99-cerb-with-address-crashes-in-the-allocator.md](99-cerb-with-address-crashes-in-the-allocator.md) | robustness | refused (D19) † | Draft (2026-11-20, the check of the second look: `[[cerb::with_address("...")]]` on an object ends in an uncaught `Failure` in the concrete allocator; the fork refuses the attribute at the parser, in every placement and with any arguments) | No submission recorded |
| [100-implementation-profile-read-at-module-initialisation.md](100-implementation-profile-read-at-module-initialisation.md) | semantics | fixed (D20) † | Draft (2026-11-22, the implementation-profile slice: `AilTypesAux.is_signed_ity` is a point-free binding of `(Ocaml_implementation.get()).is_signed_ity`, read at module initialisation, so after `Ocaml_implementation.set HafniumImpl.impl` the elaboration, Core's signedness tests and the concrete store and load stay on the default record while the constant decoder and the ranges follow the selected one: a store crash and a silently mixed answer under `HafniumImpl`, measured through the library; the one-line patch is in the report; observed on the fork's engines 2026-11-22) | No submission recorded |
| [101-limit-macros-unusable-in-if.md](101-limit-macros-unusable-in-if.md) | semantics | unchanged † | Draft (2026-11-22, found by the pre-merge review of the implementation-profile slice: the `<limits.h>` macros expand to `__cerbvar_*` identifiers, so `#if CHAR_MIN < 0`, `#if INT_MAX > 32767` and the like evaluate them as 0; C17 5.2.4.2.1#1 requires them usable in `#if`; measured on un-forked upstream 2026-11-22) | No submission recorded |
| [102-wide-character-constant-wrapped-as-plain-char.md](102-wide-character-constant-wrapped-as-plain-char.md) | semantics | unchanged † | Draft (2026-11-22, the same review: a prefixed character constant is decoded and wrapped as a plain `char` constant, so `L'\xff' == 255` is false; measured on un-forked upstream 2026-11-22) | No submission recorded |
| [103-strncmp-compares-as-plain-char.md](103-strncmp-compares-as-plain-char.md) | semantics | unchanged † | Draft (2026-11-22, the same review: `strncmp` returns the difference of plain `char` values where C17 7.24.4#1 says `unsigned char`, so `strncmp("\x80", "\x7f", 1) > 0` is false; `strcmp` beside it is right; measured on un-forked upstream 2026-11-22) | No submission recorded |
| [105-compound-shift-count-width.md](105-compound-shift-count-width.md) | semantics | fixed (D22) | Draft (2026-12-21, refinedc-lean, compound shift takes its width and signedness from the wrong type on pristine) | No submission recorded |
| [106-atomic-value-conversion.md](106-atomic-value-conversion.md) | robustness and semantics | fixed (D23) | Draft (2026-12-21, refinedc-lean, atomic store and initializer conversion on pristine upstream) | No submission recorded |
| [107-initializer-list-order.md](107-initializer-list-order.md) | semantics | refused (D24) | Draft (2026-12-22, array and struct initializer lists can give a false unsequenced-access verdict) | No submission recorded |
| [lean4/01-stack-overflow-handler-deadlock.md](lean4/01-stack-overflow-handler-deadlock.md) | robustness | n/a | Draft | No submission recorded |
| [lean4/02-nat-div-mod-literal-folding.md](lean4/02-nat-div-mod-literal-folding.md) | code | n/a | Draft | No submission recorded |
| [lean4/03-float-tobits-canonicalizes-nan.md](lean4/03-float-tobits-canonicalizes-nan.md) | semantics | n/a | Draft | No submission recorded |
| [lem/01-polymorphic-compare-on-set-values.md](lem/01-polymorphic-compare-on-set-values.md) | robustness | n/a | Draft | No submission recorded |
| [ocaml/01-float-of-hex-double-rounding-subnormal.md](ocaml/01-float-of-hex-double-rounding-subnormal.md) | semantics | n/a | Draft | No submission recorded |

Per operator directive [USER, 2026-08-19]: every report carries a
concrete proposed remedy and a classification (TRUE BUG / INTENDED GAP /
UNCLEAR) with justification; this ranking puts true bugs first and
questions last.

Report 104 is on the parked `fix/const-array-decay` branch.

## Ranking (by upstream value)

**Superseded as a statement of current state (2026-11-10, [AGENT]).** This section is the dated history of how each
report was ranked and amended; it is not kept in step with the table above. Where the two differ — for example item 1
still describes report 01 as open, and it was fixed upstream by `766073467`, which the base contains — the table above
and [README.md](README.md) are the current statement.

1. **01-float-mul-is-addition.md** — TRUE BUG. `Cerb_floating.mul` is
   literally `(+.)` (util/cerb_floating.ml:5): every OCaml-side use of
   Lem-level float multiplication (defacto memory model) computes x+y.
   One-line fix proposed. **FILED as
   https://github.com/rems-project/cerberus/issues/1009** (operator,
   2026-08-19; open as of 2026-08-23, unfixed on master).
2. **02-pp-core-unparseable-forms.md** — TRUE BUG (conditional on
   round-trip intent). `--pp core` prints bodyless `proc` declarations
   the grammar cannot parse (and drops their return type), and
   `Cfunction(f)` values re-parse to null pointers (grammar TODO punt).
   Grammar production + `fun_ptrval` fix proposed.
3. **03-pp-core-ambiguous-output.md** — TRUE BUG (same conditionality).
   Unparenthesised `PEif` operands and layout-only `;`-sequences make
   `--pp core` output re-parse to a *different* tree, silently.
   Printer parenthesisation rules proposed.
4. **04-null-pointer-arith-crash.md** — INTENDED GAP (literal TODO), but
   crash-severity: `p + 1` on a null pointer crashes the tool with an
   uncaught `Failure` (impl_mem.ml:2217) instead of a UB verdict; the
   effectful sibling already does the right thing (`fail ~loc
   MerrArrayShift`, :2252). 6-line reproducer; interface-level remedy
   proposed.
5. **05-va-arg-missing-type-check.md** — INTENDED GAP (TODO at
   impl_mem.ml:2731), confirmed observable: our differential port shows
   the missing `va_arg` type check is load-bearing (adding it changes
   verdicts on programs that currently run). Check proposed, guarded or
   with a changelog note.
6. **06-funinfo-has-proto-question.md** — UNCLEAR / minor, framed as a
   question: `funinfo.has_proto` diverges between decl-TU and def-TU
   entries yet all 221 `cfunction`-tuple bindings in the libc dump bind
   it dead. Normalise or drop — upstream's call.
7. **07-symbol-identity-fragility.md** — UNCLEAR, question / **for the
   record only** by default: symbol equality ignores names and
   uniqueness rests on an implicit shared-global-counter invariant. Our
   observed collision required our own modification (0-based desugar
   supply), so unmodified upstream is not shown to misbehave — the draft
   says so explicitly and proposes documentation / a debug assertion /
   stream offsets (our 2^20 fix as evidence). File only if the operator
   wants the design question raised. [arc-12 update: the fork-side
   consequences are now measured at scale (margin 483, fork libc
   beyond it) and repaired by fail-stop — see cerberus-lean
   lean_frontend/docs/2026-08-21_arc12-renumbering-case.md; the
   upstream-facing question is unchanged.]

Added 2026-08-21 (arc-12 S3 — the F-A/F-B campaign findings, un-forked
repros re-verified against deps/cerberus-upstream @ b9aeedcb4 on this
date; slots between 01 and 04 in bug-value):

8. **08-desugar-nested-init-internal-error.md** — TRUE BUG. Nested
   braced initializers (3-D scalar arrays; a struct-nesting class)
   desugar to AilEinvalid and die as an uncaught internal-error
   exception (exit 125, OCaml backtrace) instead of a diagnostic;
   killed ~52% of csmith default-config programs in our campaign.
   Two minimized native-verified reproducers + two-level remedy.
9. **09-address-constant-member-rejected.md** — TRUE BUG; FIXED IN THE FORK 2026-11-07 (a fork-ahead delta, contract D17, record `../2026-11-07_address-constants-record.md`; the report is the filing, 28 and 29 merged into it, with the patch against `c3ff8c53f`: the desugarer's constant-expression predicates accept every form C17 6.6#3-#9 lists and reject the comma and the non-static `&`; witness `scripts/check_address_constants.sh`, 244 programs; the accepted set upstream's plus the §6.6#3-#9 forms, nothing else — the pre-merge review's P1-1 ruling). Originally: C11 §6.6p9
   address constants combining array subscript + member designator
   (`&arr[i].field` on static storage) rejected as "not a compile-time
   constant" while each designator ALONE is accepted (`&arr[i]` and
   `&obj.field` both run); clean 1-D fixture + two accepted controls
   isolating the composition boundary (revised per the arc-12 audit
   B-F3 — the earlier 2-D witness kept only as a secondary note, its
   nested initializer being near draft 08's class); remedy proposed.

10. **10-decode-rejects-question-escape.md** — TRUE BUG (arc-14). The
    C11 simple-escape `'\?'` (§6.4.4.4#4, value 63; gcc agrees) has no
    arm in `decode_character_constant_aux`, falls into the octal
    validator, and the tool dies on an uncaught `Failure` — a crash on
    strictly-conforming input. One-line remedy (+ the octal validator's
    `'8'` off-by-one noted). Repro verbatim 2026-08-22; decode.ml
    byte-identical to master @ b9aeedcb4.
11. **11-escaped-char-octal-roundtrip-corruption.md** — TRUE BUG
    (arc-14). `store_chars_in_array` round-trips every printf-stored
    char through `decode_character_constant (escaped_char c)`, but
    `Char.escaped`'s DECIMAL `\ddd` is read back by the OCTAL decoder:
    `snprintf("%c", 127)` stores 87 ('W'). Silent formatted-path data
    corruption; gcc (and our Lean port) return 127. Octal-emitting
    `escaped_char` remedy proposed. Repro verbatim 2026-08-22.

12. **12-bswap64-overflow-crash.md** — TRUE BUG (arc-14 re-mark).
    `__builtin_bswap64` starts with `Z.to_int64`, which RAISES
    `Z.Overflow` for every argument >= 2^63 — half the uint64_t domain,
    legal C — killing the tool with an internal error (gcc returns the
    swapped value). Z-native remedy proposed (also removes the signed
    Z.of_int64 result wart). Repro verbatim 2026-08-22; file
    byte-identical to master @ b9aeedcb4.

13. **13-memcmp-hugesize-overflow-crash.md** — TRUE BUG (arc-14 S4b,
    professor B'). `Concrete.memcmp` converts the C-controlled size with
    `Z.to_int` (impl_mem.ml:2660), which raises uncaught `Z.Overflow`
    for e.g. `memcmp(a, b, (size_t)-1)` — a tool crash where a UB
    verdict belongs (the checked per-byte load right below already
    produces the correct out-of-bound UB; our Lean port reports it).
    Z-native loop remedy + a `Z.to_int` family audit suggested (cf. 12).
    Repro verbatim 2026-08-22.

Added 2026-08-22 (arc/cn-differential — CN-tutorial warm-up lane S0):

14. **14-ailname-proxy-shadows-user-functions.md** — TRUE BUG. The Core
    stdlib claims plain C names via `[ailname = ...]` proxies (`read`,
    `write`, `open`, `stat`, ...) and translation.lem:245/:4317
    redirect ANY identifier of that name to the proxy WITHOUT checking
    whether the program defines its own function — a program-defined
    `read` is silently hijacked: ill-formed-program refusal under
    --nolibc, spurious UB038 wrong-arity with libc (gcc runs it fine;
    2-line repro). Hit 6/106 cn-tutorial exercises. Guarded-lookup
    remedy proposed. Repro verbatim 2026-08-22 vs upstream @ b9aeedcb4.

Added 2026-08-30 (parity-detective beyond-testset probe campaign +
gcc second-oracle lane — `lean_frontend/docs/2026-08-30_parity-detective-report.md`,
`…_gcc-oracle-lane-record.md`; repros re-verified against
deps/cerberus-upstream binary + runtime @ b9aeedcb4 on this date; NOT
covered by the 2026-08-23 duplicate search — search at filing time):

15. **15-bool-float-conversion-truncation.md** — TRUE BUG, fixed upstream
    by `3230aa494` and backported in I0b (2026-10-21). Original finding: floating→
    `_Bool` conversion truncates BEFORE the §6.3.1.2#1
    compare-to-zero test (std.core:83 guards on the truncated `n`,
    not the floating value): `_Bool b = 0.5` yields 0 where every
    conforming compiler gives 1; non-finite operands crash the tool
    (uncaught `Z.Overflow` at impl_mem.ml:2554, exit 125) on
    defined-behavior C. Both our Lean port and the oracle agree
    (deliberately mirrored — the defect is in the shared Core
    stdlib); gcc gives the ISO value. One-branch std.core remedy.
    Repro `tests/parity-probes/probes/bool_conv.c`, verbatim
    2026-08-30.
16. **16-snprintf-truncation-return-length.md** — TRUE BUG; FIXED IN THE FORK 2026-11-07 (a fork-ahead delta, contract D16, record `../2026-11-07_printf-refusals-record.md`; the report carries the patch: the would-be length, formatting at n = 0, a format's UB verdict passed through instead of the `TODO: snprintf()` crash).
    `snprintf` on truncation returns the truncated length
    (formatted.lem:799-801 returns `length cs'`, the `List.take
    (n-1)` list) instead of §7.21.6.5#3's would-have-been length;
    the `n = 0` path returns 0 without formatting. Inverts the
    standard's completeness test (`ret < n`) and breaks the
    two-pass sizing idiom; stored bytes + NUL are correct — return
    value only. Mirrored by our Lean port (both return 9 on the
    probe; gcc: 15). Repro
    `tests/parity-probes/probes/snprintf_trunc.c`, verbatim
    2026-08-30.

Added 2026-09-01 (effect-retirement arc close-out — the C1-F2
finding registered per the standing numbering-independence principle
[USER 2026-08-31]):

17. **17-diagnostic-embeds-symbol-id.md** — TRUE BUG (minor,
    diagnostic quality). The unknown-procedure diagnostic
    (core_run.lem:69) embeds the raw fresh-symbol counter value
    (`show psym`), making user-facing error text depend on symbol
    allocation history — non-reproducible under semantically-neutral
    renumbering (our libxml2-uri lane pins it modulo the id;
    upstream's own value differs from every fork's). Remedy: render
    the symbol description only in user-facing diagnostics.

Amended 2026-08-30: draft 08 gains reproducer 3 (2-D array of
struct, 3 lines, `probes/oracle_2d_struct_init.c` — the scalar 2-D
control works; measured as 58% of 320 fresh-seed csmith programs,
the dominant oracle-skip cause); draft 10 gains the gcc-lane
mechanical confirmation of the `\?` = 63 pin (`AGREE gcc=63
lean={63}` — the first oracle-independent referee for an
oracle-wrong pin).

## Other upstreams — `lean4/` subdirectory (added 2026-09-02, arc/mem-scale S0)

The tray above targets `rems-project/cerberus`. Reports for OTHER
upstreams live in per-target subdirectories with their own numbering,
same draft format (classification, verbatim evidence, remedy,
provenance note), same filing checklist and labeling policy:

- **lean4/01-stack-overflow-handler-deadlock.md** — target
  `leanprover/lean4` (runtime, `src/runtime/stack_overflow.cpp`). TRUE
  BUG, NOT FIXED as of nightly-2026-08-02: the stack-overflow `SIGSEGV`
  handler calls `pthread_getattr_np` (which mallocs / takes locks) before
  it writes anything, so an overflow whose deepest frame is inside glibc
  `malloc`/`realloc`/`free` — every Lean bignum operation — blocks the
  handler on the arena mutex forever: no "Stack overflow detected"
  line, no exit. STANDALONE REPRODUCER (2026-09-03): `lean4/repro/
  OverflowInMalloc.lean`, 28 lines, no dependencies, `lean -c` + `leanc`;
  control `PlainRecursion.lean` aborts loudly. Hangs on v4.28.0, v4.32.2,
  v4.33.0 and the nightly (matrix in the draft); mechanism first-hand from
  `strace -f -k` (`segv_handler → pthread_getattr_np → malloc →
  __lll_lock_wait_private` on `arena->mutex`), the same on our driver's
  original trigger (`tests/mem-scale-probes/probes/a_zero_global_10000000.c`,
  now secondary evidence). Remedy: record stack bounds per thread outside
  signal context; handler = loads + `write(2)` + `abort()`. Records:
  `docs/2026-09-03_lean4-runtime-repro-record.md` (experiments incl.
  negatives); `docs/2026-09-01_mem-scale-profile.md` §6.2–6.3 (original
  observation).

- **lean4/02-nat-div-mod-literal-folding.md** — target `leanprover/lean4`
  (elaborator/`Meta` literal folding). UNCLEAR, question with a standalone
  reproducer (`lean4/repro/DivModLiteralFold.lean`, no imports): `rfl`
  fails on `8 / f (k+1)` and `8 % f (k+1)` (and the `Int` division)
  although `f (k+1)` reduces to the literal `4` by `rfl` and `- * +`/
  `Nat.beq` fold on the same input — the `Nat.div`/`Nat.mod` literal fast
  path does not normalise its arguments first. Identical four errors on
  v4.28.0, v4.32.2, v4.33.0 and nightly-2026-08-02 (verbatim matrix in
  the draft). Found while proving a fuel-parametric theorem
  (`docs/2026-09-04_fuel-parameter-C1-record.md` §4.3); worked around by
  rewriting the divisor first. Added 2026-09-05.

- **`ocaml/` subdirectory** (added 2026-09-15, target `ocaml/ocaml`, the runtime; own
  numbering, `ocaml/README.md`): `ocaml/01-float-of-hex-double-rounding-subnormal.md` —
  TRUE BUG, `caml_float_of_hex` (`runtime/floats.c:355,369`) rounds twice for a subnormal
  result; Cerberus-facing note: draft 40 below. (Reports for the Lem authors live in
  `lem/`, see `README.md` §6.)

Added 2026-09-02 (arc/mem-scale S1' — cerberus-side, upstream-facing):

18. **18-monadic-list-combinators-non-tail.md** — TRUE BUG
    (robustness). `ailErr_mapM` (`ail/errorMonad.lem:86-92`),
    `state_exception.lem` `sequence`/`foldrM`, `undefined.lem`
    `sequence` (and the same shape across the sibling monad modules,
    listed) recurse in NON-tail position of a function-typed monad:
    one stack frame per list element, reached from an N-element
    zero-initialised static aggregate via `cabs_to_ail_aux.lem:124` →
    `genTyping.lem:484`. Loud on OCaml with a bounded stack (exit 125,
    `Lem_list.replicate` backtrace), a silent hang on our Lean target.
    Suggested remedy: accumulate-and-reverse (effect order,
    short-circuit and result preserved — argued in the draft). Our
    fork PROTOTYPED and MEASURED it (8 M completes; 10 M still hangs —
    the residual frame is the Lean runtime's `lean_apply_*` entering
    closures by call) and REVERTED it [USER 2026-09-02] as poor ROI
    against trust-surface stability; the fork does NOT carry it.
    (Erratum 2026-09-02 [AGENT], audit M1: an earlier entry said
    "our fork carries it" — corrected.)

Added 2026-09-03 (probe/dynamic-addrs — the refined-cerberus consumer's
note `refined-cerberus/docs/2026-09-03_upstream-note-dynamic-addrs.md`,
reproduced on deps/cerberus-upstream @ b9aeedcb4 and on the fork; record
`lean_frontend/docs/2026-09-03_dynamic-addrs-investigation.md`):

19. **19-dynamic-addrs-never-cleaned.md** — TRUE BUG (memory-model
    soundness gap; low C exposure). The concrete model records dynamic
    allocations by ADDRESS (`dynamic_addrs`, impl_mem.ml:497; prepended
    :1433, never removed; `is_dynamic` = `List.mem` :661-663) and
    admits zero-size regions, so a `alloc(8, 0)` issued at the base of
    a live created object lets `free` of that AUTOMATIC object pass the
    dynamic check: no UB179a, `Specified(0)`; the object's later
    scope-exit kill then dies on an internal `failwith`. Core-level
    reproducer (both oracles verbatim, 2026-09-03); NOT reachable from C
    through malloc/aligned_alloc/realloc on any engine (argument
    temporaries, translation.lem:4435 — the draft says so). Our Lean
    port mirrors it (libc-injection instrument). Remedy: track dynamic
    allocations by allocation ID, not address (the note's two fixes
    assessed and shown not verdict-preserving as stated). Probes:
    `tests/noodle-probes/dynamic-addrs/`.

Added 2026-09-05 (the 2026-09-03 semantic-discrepancy probe campaign's
oracle-side findings — record `lean_frontend/docs/2026-09-03_noodle-cerberus-lean.md`,
probes `tests/noodle-probes/` — plus two findings of the 2026-09-03/04
seam audits; every reproducer re-run 2026-09-05 on deps/cerberus-upstream
@ b9aeedcb4, the fork's oracle @ 928aa1e76 and the Lean port, lines
verbatim in each draft; slice record
`lean_frontend/docs/2026-09-05_zero-discrepancy-Z4-docs-record.md`).
Unless a draft says otherwise, both Cerberus engines agree with each other
and gcc disagrees — the defect is in the shared model, not in our port:

20. **20-size-t-integer-rank-uac.md** — TRUE BUG; FIXED IN THE FORK 2026-11-04 (a fork-ahead delta, contract D14, record `../2026-11-04_macro-type-ranks-record.md`; the report is the filing, with the patch, the library consequences and cerberus-caesium's translation-side analysis credited). `size_t` (a macro
    `integerType` constructor) has no rank in `lt_integer_rank_ISO`
    (ailTypesAux.lem:527-529, the code's own "probably wrong for macro
    types" TODO), so the usual arithmetic conversions with `int`/`char`/
    `short`/`unsigned int` convert BOTH operands to `unsigned int`: values
    ≥ 2^32 are truncated (`n + 1` = 705032705 for n = 5000000000;
    `n == 705032704` is TRUE). Silent wrong values AND control flow; the
    largest class found. Remedy: rank the macro types through the
    implementation's alias table.
21. **21-provenance-lost-through-arithmetic-pvi.md** — TRUE BUG relative
    to the PVI model's evident intent / UNCLEAR if intended (framed as a
    question). `mk_conv_int`/`mk_wrapI` (core_eval.lem:29-46, :61-80)
    rebuild every arithmetic result as a provenance-free integer, so
    `(int*)((unsigned long)p + 4)` is UB043 under the default model
    although `op_ival` propagates provenance. Two-line remedy if intended.
22. **22-ptrdiff-strips-array-layer.md** — TRUE BUG. `diff_ptrval`
    (impl_mem.ml:1961-1967) strips one `Array` layer off the pointee type
    before dividing: `&a[2] - &a[0]` on `int a[3][4]` is 8, not 2. One
    `match` to delete (the elaboration already passes the pointee type).
    FIXED UPSTREAM 2026-11-24 (`d6eab7d91`, all three memory models, with the
    test `tests/ci/0364-ptrdiff_array_elements.c`), reported there
    independently; not filed from here. The fork is unchanged until stage 2.
23. **23-string-literal-init-of-char-array-members.md** — TRUE BUG. A
    string literal initialising a `char`-array ELEMENT or MEMBER
    (`char a[2][3] = {"ab","cd"}`, `struct{char c[3];} w = {{"ab"}}`) is a
    constraint violation: desugaring_init.lem:461-462 has the sub-aggregate
    case stubbed (`if false (* … string literal *) then internal_error
    "TODO: explode the elements"`). Ubiquitous idiom; remedy = the TODO.
24. **24-stdio-buffer-not-flushed-at-exit.md** — TRUE BUG; FIXED IN THE FORK 2026-11-06 (a fork-ahead delta, contract D15, record `../2026-11-05_stdio-exit-flush-record.md`; the report is the filing, 25 merged into it, with the patch against `c3ff8c53f`: the driver routes the startup function's return through the library's `exit` with the library linked, the library's `exit` flushes every open stream after the handlers, the `printf` proxy is withheld from libc-mode programs so `printf` is the library's own and ordered with the buffer, `vprintf` defined). Before: `fputs("out", stdout); return 0;` printed nothing, `puts("a"); puts("b");` only `a` (stdout fully buffered after its first write), `printf` reordered before earlier buffered writes.
25. **25-atexit-not-run-on-main-return.md** — TRUE BUG; MERGED INTO 24 and FIXED IN THE FORK 2026-11-06 (the same driver path: `atexit` handlers now run on return from `main`, §5.1.2.2.3; the witness `atexit_on_return` pins gcc's `m21`, status 4, on both engines).
26. **26-printf-star-width-crash.md** — TRUE BUG (crash on legal input); the `*` width/precision FIXED IN THE FORK 2026-11-07 (contract D16, the same record; the report carries the remedy), `%n`/`%ls`/`%lc` DECLARED REFUSALS in the fork with attributed texts (the report now names them too). Siblings filed apart: 68 (the floating conversions reported as Invalid_format), 69 (`%jd`/`%zd`/`%td` false UB153b), 70 (the `0`/`#` flags).
    `%*d`: the format parser accepts `*` (formatted.lem:113/119) but every
    consumer is a placeholder — `error "TODO: formatted.lem 6"` (:741-742),
    `assert_false "TODO: FW_asterisk"` (:253) — uncaught `Failure`, exit
    125. Remedy: consume the `int` argument.
27. **27-printf-hex-int-argument-ub153b.md** — TRUE BUG (over-strict).
    `%x`/`%X`/`%o` with an `int` argument → UB153b: the no-length-modifier
    arm demands exact type equality with `unsigned int`
    (formatted.lem:515-538) while the `l`/`ll`/`j` arms already accept
    either signedness. Remedy: accept the same-representation counterpart,
    then check representability by value (`%u` with -1 stays UB).
28. **28-conditional-in-static-initializer.md** — TRUE BUG; MERGED INTO 09 and FIXED IN THE FORK 2026-11-07 (the same predicates; `?:` and `_Generic` in a static initializer are accepted, the witness's `ice_init_cond` pins gcc's 10). Originally: `static int
    a = (3 > 2) ? 10 : 20;` rejected "not a compile-time constant":
    `is_arithmetic_constant_expression` (cabs_to_ail.lem:794-843) has no
    `AilEcond` arm although `is_integer_constant_expression` (:727-740)
    does — so `?:` works in enum/array-size/case contexts and not in
    initialisers. One arm to add.
29. **29-string-literal-address-constant.md** — TRUE BUG; MERGED INTO 09 and FIXED IN THE FORK 2026-11-07 (the `AilEstr` arm of `is_address_constant`; the witness's `ac_str_plus` pins gcc's 101). Originally (tray-09-
    adjacent): `static const char *s = "hello" + 1;` rejected:
    `is_address_constant` (cabs_to_ail.lem:894-925) has no string-literal
    arm; a bare literal is special-cased by the caller (:934-960), the
    literal-plus-offset form is not. One arm to add.
30. **30-strncmp-zero-length.md** — TRUE BUG (libc). `strncmp(s1, s2, 0)`
    compares one character (string.c:85-90: the `--n > 0` test follows the
    first compare); musl's ancestor has the check.
31. **31-calloc-overflow-check.md** — TRUE BUG (libc, minor). `calloc`
    has no `nmemb * size` overflow check (stdlib.c:125-134); C17 §7.22.3.2
    requires NULL. **Hold LIFTED** ([USER 2026-09-05] agreed to item (5)): the draft stands on the UPSTREAM evidence alone (ISO 7.22.3.2 overflow check absent); Lean now agrees with the oracle on the reproducer (Z2-M-04 lazy allocation), so the "Lean differs" framing is dropped — file as a plain TRUE BUG (minor). Previous note: the
    upstream evidence is re-verified, but our own three-engine record for
    the probe moved since it was first taken (the Lean column: out of
    memory → agrees with the oracle), so the draft is held for the
    operator's second look per the slice rule; the hold is stated in the
    draft's header.
32. **32-float-evaluated-as-double.md** — INTENDED GAP (literal
    `TODO:hack ==> 4`, ocaml_implementation.ml:206-208; permitted by
    §6.2.5#10) with a TRUE BUG on the consistency side: the shipped
    `runtime/libc/include/float.h:4` declares `FLT_MANT_DIG 24` for a
    `float` that has 53 bits and `sizeof(float) == 8`. Remedy: a binary32
    arm (M) or a consistent `float.h` (S).
33. **33-unspecified-operand-exceptional-condition-question.md** —
    UNCLEAR, question. `(x & 0) + 3` with indeterminate `x` is
    `UB036_exceptional_condition` at the `+` (translation.lem:2165-2171's
    signed catch-all "since the addition may overflow") while the `&`
    yields `Unspecified`; asks which reading (§6.3.2.1#2 UB at the read,
    or propagating unspecified values) is intended.
34. **34-aligned-alloc-zero-alignment-division-by-zero.md** — TRUE BUG
    (tool crash). `aligned_alloc(0, n)`: std.core:385 evaluates `size
    rem_t align` with no alignment check; `Concrete.op_ival IntRem_t` is
    `Z.rem` (impl_mem.ml:11, :2481-2482), unguarded where `IntDiv`
    (:2479-2480) is guarded — uncaught `Division_by_zero`, exit 125, on
    both oracles. Remedy: validate `align` in the proxy (C17: NULL) AND
    make Core `rem_t`/`rem_f` by zero a UB verdict. Found by the 2026-09-03
    memory-model seam audit (`docs/2026-09-04_zero-discrepancy-Z2-record.md`
    §2.1/§10.1; since 2026-10-03 our port mirrors the crash —
    `docs/2026-10-03_total-arith-and-bookkeeping-record.md`).
35. **35-pp-core-grammar-mismatches.md** — item 1 TRUE BUG (parser:
    `core_parser.mly:767-774` drops `seq_rmw`'s second operand on
    symbolification — re-reading a dump of `x++` turns the pointer into a
    dangling `case` expression; C-reachable witness verbatim); items 2-4
    TRUE BUG conditional on round-trip intent (as 02/03): the printer
    spells `Cfvfromint`/`Civfromfloat` (lexer: `Fvfromint`/`Ivfromfloat`;
    29 occurrences in the oracle's own libc dump), `wrapI_div`/`wrapI_rem_t`
    (not lexer keywords), `pcall(f, )`, `builtin f (bTys)` without `: eff`,
    `PtrMemberShift[s, m]` without the dot. Found by the 2026-09-03 Core
    text-parser seam audit (`docs/2026-09-03_zero-discrepancy-Z2-audit.md`
    §2.14, rows CP-09/10/15/21). Also notes a parser assertion failure on
    a user-file `builtin` declaration (core_parser.mly:961).

36. **36-mk-conv-int-bypasses-impl-def-signed-conversion.md** — UNCLEAR →
    likely TRUE BUG (latent, unobservable under the shipped gcc impl).
    `core_eval.lem:61-81` (`mk_conv_int`, the evaluator's `PEconv_int`
    rule) wraps every non-representable conversion with `wrapI`, while
    `std.core:25-55`'s `conv_int` calls the impl-defined
    `<Integer.conv_nonrepresentable_signed_integer>` for SIGNED targets
    (§6.3.1.3#3); the code's own `TODO` records the intent. Agree today
    only because the gcc impl defines that function as `wrapI`. Remedy:
    branch on signedness and evaluate the impl constant. Reported to us by
    the refined-cerberus team (their 2026-09-05 note); cites re-verified.

Added 2026-09-08 (the fuel-pending close-out — option C of the pure-failure
reachability census; record `lean_frontend/docs/2026-09-08_fuel-pending-closeout-record.md`
D3; the C4 record's F-C4-1 / its pre-merge audit §5.1 owed this draft; both
oracles re-run 2026-09-08, lines verbatim in the draft):

37. **37-are-compatible-cross-tu-recursive-struct-nontermination.md** — TRUE
    BUG (non-termination on strictly conforming input). `Ctype_aux.are_compatible_aux`
    (ctype_aux.lem:69-192) decides §6.2.7#1 structural compatibility of two
    struct types from DIFFERENT translation units by recursing into every
    member pair (:95-136) and through pointer members (:92) with no "assumed
    compatible" set, so `struct node { int v; struct node *next; }` defined in
    two TUs and passed by value across them (`core_aux.lem:182-184`
    memValueFromValue) recurses forever: both oracles `rc=124` at 60 s, the
    same program in one TU `Specified(7)` (the same-TU fast path :98-99).
    Every multi-TU program storing a recursive-struct VALUE across TUs hangs.
    Remedy: the standard's own device — an assumed-compatible set of tag pairs
    threaded through the recursion. Reproducers `tests/failure-probes/cross_tu_node/`.
    (Our Lean port dies there by native stack overflow, rc=134; its three
    `ctype_aux` fuel'd workers stay in `scripts/fuel_forms_pending.txt` — no
    frontend-guaranteed hypothesis bounds a recursion that legal C makes
    cyclic.)
    FORK STATUS 2026-09-10: FIXED in the fork (are-compatible-assumed-set slice,
    `lean_frontend/docs/2026-09-10_are-compatible-assumed-set-record.md`; the
    draft's new "Fork status" section carries the patch summary and the fresh
    three-engine run). The three workers are MEASURED without a hypothesis.

38. **38-pememberof-cross-tu-struct-value-tag-identity.md** — TRUE BUG /
    LIMITATION exposed by 37's fix: with `are_compatible` terminating, the same
    reproducer reaches `core_eval.lem:945-946`'s `PEmemberof(struct)` exact-tag
    guard — a `struct node` VALUE returned from TU 1 is rejected under TU 2's
    compatible definition (`ill-formed program: mismatched tags`, both fork
    engines agreeing up to symbol numbering; upstream never gets here, rc=124).
    Remedy: consult `Ctype_aux.are_compatible` at member selection (the check
    `memValueFromValue` already performs on store) or retag at the TU boundary.
    File together with 37. Reproducer: draft 37's `tests/failure-probes/cross_tu_node/`.
    Fork status 2026-10-03: the fork's 2026-09-15 consult is REVERTED; the fork mirrors
    upstream's exact-tag guard ([USER 2026-10-03] mirror-upstream ruling; record
    `docs/2026-10-03_mirror-upstream-d38-alignas-record.md`). Still a report for upstream.
    FORK STATUS 2026-09-15: FIXED in the fork at `dbe633ec5` (semantics-audit repairs
    D3, record `lean_frontend/docs/2026-09-11_semantics-audit-repairs-record.md` §D3):
    `PEmemberof(struct)` consults `Ctype_aux.are_compatible` when the tags differ (the
    consult `memValueFromValue` already performs on store; equal tags never reach it).
    The reproducer now runs to gcc's value on both fork engines — fork oracle
    `Defined {value: "Specified(7)", stdout: "", stderr: "", blocked: "false"}` rc 0,
    fork Lean the same, pristine upstream still `rc=124` — and is pinned as the lane case
    `tests/multi_tu_tray/node` (LADDER Tier A row 6b). The draft's new "Fork status"
    section carries the `.lem` hunk and the fresh runs; the union arm is NOT changed
    (the "union twin", `lean_frontend/TODO.md` "Semantics-audit repairs").

39. **39-are-compatible-array-bound-typo.md** — TRUE BUG / minor (slotting note: ranks
    with 37/38 — the Core-level compatibility predicate, C-reachable only through struct
    values crossing translation units; file together with 37 and 38). `ctype_aux.lem:80`,
    the `Array/Array` arm of `are_compatible_aux`: `match (n1_opt, n1_opt)` pairs the first
    bound with ITSELF, so `int a[1]` and `int a[2]` are "compatible" wherever
    `Ctype_aux.are_compatible` is consulted (`memValueFromValue` on store,
    `core_aux.lem:200`); the Ail-level twin `ailTypesAux.lem:807-813` is correct. Masked on
    upstream by 38's exact-tag guard — fixing 38 alone UNMASKS it (an incompatible value
    accepted silently). One-token remedy `(n1_opt, n2_opt)`. Reproducers
    `tests/multi_tu_tray/arr-1-2-return` (+ compatible twins), three-engine runs verbatim
    in the draft. Carries two related observations: in the default switch set the
    by-value ARGUMENT path consults no compatibility (`core_run.lem:947-950`: a pointer to
    a caller temporary; `Specified(7)` on every engine even for `{int a}` vs `{int b}`),
    and under `--switches=inner_arg_temps` an incompatible argument dies at the store-side
    consult (`core_run.lem:527`) with an uncaught `Failure` (exit 125) rather than a
    diagnostic. FORK STATUS 2026-09-15: FIXED at `dbe633ec5`; pinned by the unit exe
    `are-compatible-test` and `tests/multi_tu_tray` (row 6b).

Added 2026-09-15 (the semantics-audit repairs slice — record
`lean_frontend/docs/2026-09-11_semantics-audit-repairs-record.md`; numbering per its
charter §8 item 8: 39 = the array-bound typo above (D4), 40 = R5 inherited (D1b), 41 =
the flexible-array-member compatibility question, 42 = unary minus on a floating zero;
41 and 42 rank with the questions, 40 with them for visibility):

40. **40-float-literal-hex-subnormal-double-rounding-inherited.md** — INHERITED /
    minor (slotting note: not a Cerberus bug — it ranks with the questions, below every
    TRUE BUG; listed for visibility of the runtime dependency). `Impl_mem.str_fval`
    (impl_mem.ml:2523-2524) and `Cerb_floating.of_string` (cerb_floating.ml:8-16)
    delegate C floating constants to OCaml's `float_of_string`; its `caml_float_of_hex`
    (runtime/floats.c:355, :369) rounds a >53-bit hexadecimal mantissa twice when the
    result is subnormal, one quantum off on a tie — C11 §6.4.4.2#3 requires correct
    rounding for hexadecimal constants. `0x8000000000000BFp-1082 ==
    0x1.0000000000002p-1023` → Cerberus `Specified(0)`, gcc/Python/our port 1. Remedy:
    the runtime fix (OCaml-target draft `ocaml/01`), or parse hex constants exactly in
    Cerberus. ISO-fix register R5 in the fork (VALIDATION.md §2).

41. **41-struct-flexible-array-member-vs-sized-array-compatibility-question.md** —
    UNCLEAR / minor, framed as a question (slotting note: question tier, ranks with
    06/07/33; not a bug claim; no fork change — mirror rule). `struct S {int n; int a[];}`
    (TU 1) vs `struct S {int n; int a[2];}` (TU 2), a value returned across the TUs and
    member-selected: INCOMPATIBLE on pristine upstream, on the fixed fork and on its Lean
    port alike — `are_compatible_aux` keeps the flexible array member OUTSIDE the member
    list it compares (`ctype_aux.lem:117` member COUNT 1 ≠ 2 → false; `ctype.lem:76-85`
    `StructDef … * maybe flexible_array_member`); gcc links and runs it (7). Does the
    authors' §6.2.7#1 reading intend FAM-vs-sized-array incompatibility, given §6.7.6.2#6
    makes an incomplete array type compatible with any array of compatible element type
    (the ordinary member `int (*p)[]` vs `int (*p)[2]` IS compatible on the fork)?
    Reproducer `tests/multi_tu_tray/fam-vs-array-return`, three-engine runs verbatim.

42. **42-unary-minus-floating-zero-sign-question.md** — UNCLEAR / minor, framed as a
    question (slotting note: question tier; both fork engines AND upstream agree, so not
    a port bug and no fork change). Unary minus on a floating operand is elaborated as
    `0.0 - x` (`translation.lem:1525-1554`: `Caux.mk_op_pe C.OpSub zero_pe …` with
    `zero_pe = Mem.zero_fval`; `core_eval.lem:446` `OpSub -> FloatSub`; `impl_mem.ml:2533`
    `(-.)`), so `-z` with `z = 0.0`, and `-0x0p0` (an unsigned constant under unary minus),
    yield `+0` where IEEE 754-2019 §5.5.1 `negate` / C11 Annex F.3 give `−0`: sign-bit
    probes `Specified(0)` on all three engines vs gcc exit 1; the controls `0.0 * -1.0`
    (−0) and `-1.5` agree everywhere. Does the concrete model intend Annex F semantics for
    negation (one-arm remedy: a dedicated `neg_fval`), or is `+0` an accepted "negative
    of" `+0` for a non-IEC-60559 model? Probes in the record's evidence directory
    (`d4-negzero-three-engine.txt`), deliberately NOT lane files.

43. **43-many-many1-input-indexed-recursion-proposal.md** — PROPOSAL / minor (slotting note:
    proposal tier, ranks with the questions 06/07/33/41/42 — no bug claim, no ISO matter,
    no observable change; a termination-checkable formulation offered to upstream).
    `Monadic_parsing.many`/`many1` (`monadic_parsing.lem:93-99`) recurse with no structural
    decrease in their only parameter (the parser `p`); the input that makes the recursion
    well-founded is bound inside the `ParserM` lambdas of `<|>`/`>>=`, so a total-language
    port cannot give the pair a termination argument. Proposal: two mutually recursive RUN
    functions `many_run`/`many1_run` on the input whose bodies are the exact unfoldings of the
    current definitions, plus `many p = ParserM (many_run p)` / `many1 p = ParserM (many1_run p)`
    — extensionally the same parsers on every input (argument in the draft; kernel theorem
    relating the old and new workers on the fork). LANDED on the fork's
    `arc/parser-progress-measure` (record `lean_frontend/docs/2026-09-11_parser-progress-measure-record.md`);
    the printf parser family lost its fuel there. Drafted by Claude (Fable 5.1) under operator
    direction; AI-provenance note per the tray's policy.
44. **44-concrete-allocator-euclidean-align-down-overlap-at-exhaustion.md** — TRUE BUG /
    model soundness (slotting note, re-slotted 2026-09-17 [AGENT] after the part-one pre-merge
    audit refuted the draft's "no test reaches it": OBSERVABLE at the default address-space bound
    — ONE `malloc` request larger than the cursor by less than `align/2`, a 13-line program
    (`tests/minimal/112-allocator-exhausted-single-request.c`), makes upstream return an
    overlapping, misaligned object (`Specified(6)`) where the fork kills; ranks with the
    true-bug tier's silent-wrong-value bugs, beside 34, the same allocator).
    `Concrete.allocator` (`memory/concrete/impl_mem.ml:1247-1262`; VIP twin
    `memory/vip/impl_mem.ml:202-211`) aligns the new base with `z - (if q < 0 then -m else m)`,
    a TRUNCATING-division idiom, but `quomod = ediv_rem` (`:9`) is Euclidean: once the cursor is
    below the request (`z < 0`) the line ADDS the remainder, and for `-align/2 < z < 0` the
    allocation SUCCEEDS at an address in `(0, align)` — an object overlapping the last live one
    and not `align`-aligned — instead of the out-of-memory kill. Reproduced on the reference's
    Zarith arithmetic and on the Lean mirror (cursor 3, 4-byte object aligned 4 → address 2), and
    by the witness program on all three engines (pristine `Specified(6)`, fork = Lean out of memory).
    Remedy 1 (fail when `z < 0` before rounding; the `q < 0` branch becomes dead) in both models.
    Fork fix RULED [USER 2026-09-16] (unambiguously wrong, so the fork may fix ahead of upstream),
    scheduled after the pristine-oracle instrument slice. Found by the cerberus-sl S2 agent
    (Claude, Anthropic), verified and drafted by Claude (Fable 5.1) under operator direction;
    file together with 34.
45. **45-core-match-pattern-truncating-zip-arity.md** — TRUE BUG / Core-level fail-open
    default, ISO-independent (slotting note, 2026-09-20 [AGENT]: with the Core-level soundness gaps —
    not C-reachable, the elaborator never emits the mismatch — behind the C-reachable true bugs;
    consumer-requested, cerberus-sl hidden-state note item 7). `Core_aux.match_pattern`
    (`core_aux.lem:2033-2039`) and `Core_typing.typecheck_pattern` (`core_typing.lem:182-186`) fold
    tuple patterns over Lem's TRUNCATING `List.zip` (`list.lem:987-992`), so a pattern `(a, b)`
    MATCHES the value `(1, 2, 3)` binding the prefix (`select_case` commits to the arm instead of
    trying the next), and a `Ctuple` pattern of the wrong arity TYPECHECKS against a tuple type,
    surplus sub-patterns silently dropped. Upstream's own `simpl_match_pattern`
    (`core_rewrite.lem:1287-1300`) already guards the same shape with `if List.length pats' <>
    List.length cvals then Nothing`. Witness: a `.core` `case (1, 2, 3) of | (a, b) => a + b | _ => 0`
    — pristine `b9aeedcb4` gives `Specified(3)`. LANDED on the fork's `fix/match-pattern-arity` (shared
    body, both guards; record `lean_frontend/docs/2026-09-20_match-pattern-arity-record.md`; kernel
    facts in `test/Unit/MatchPatternArityTest.lean`). Drafted by Claude (Fable 5.1) under operator
    direction; AI-provenance note per the tray's policy.

46. **46-function-pointer-number-is-a-fresh-supply-artefact.md** — QUESTION / design, C-reachable
    (added 2026-09-28 [AGENT]). A function pointer's integer value (`impl_mem.ml:2487-2488`), its stored bytes
    (`:1203-1220`) and `%p` are the symbol's fresh-counter number, so they depend on how many `std.core` symbols
    were drawn before the user TU (`core_parser.mly:184,220`). The fork registers the difference as named
    deviation N1 (VALIDATION §2b). From the 2026-09-28 served-surface audit P1-1; drafted by Claude (Opus 5.5)
    under operator direction; AI-provenance note per the tray's policy.

47. **47-alignas-incomplete-type-not-diagnosed.md** — TRUE BUG / missed constraint diagnostic,
    C-reachable (added 2026-09-27 [AGENT]). `_Alignas(type-name)` never checks §6.5.3.4#1 (via
    §6.7.5#5): `desugar_alignment_specifier` (`cabs_to_ail.lem:2757-2761`) stores `AlignType ty`
    unexamined, while the expression form `_Alignof` is diagnosed (`AlignofInvalidApplication`,
    `genTyping.lem`). Pristine `b9aeedcb4`: `struct A { _Alignas(struct A) char c; }` does not
    terminate (rc 124); a forward-declared struct or a non-character member crashes with
    `Not_found` (rc 125); gcc rejects all three. Remedy: the completeness/function check at the
    specifier, reusing `AlignofInvalidApplication`. Fork fix RULED [USER 2026-09-27] (constraint
    violation; the report goes in the tray if not already there). From the C4
    audit's F-A2; drafted by Claude (Opus 5.5) under operator direction; AI-provenance note per the
    tray's policy. FIXED IN THE FORK 2026-10-03, completeness check only
    (`fix/mirror-upstream-d38-alignas`; the `ctype_aux.lem` alignment-compatibility half of the record
    branch `fix/alignas-p2d3` was NOT taken, [USER 2026-10-03]); "Fork status" has all engines' outputs.

48. **48-funptrmap-keyed-by-number-conflates-libc-statics.md** — TRUE BUG (latent upstream FIXME made concrete),
    C-reachable in libc mode (added 2026-09-29 [AGENT]). `impl_mem.ml:1206` keys the function-pointer map by symbol
    number alone; libc.co's numbers and the program's fresh numbers overlap, so a user function can replace a libc
    static's entry (`__stdout_write`), turning `fputs` into a spurious UB041. The fork records the difference under
    named deviation N1. From the 2026-09-29 discrepancy bug hunt (BUG-1); drafted by Claude (Opus 5.5) under operator
    direction; AI-provenance note per the tray's policy.

Amended 2026-09-05: draft 10 gains an addendum for the STRING-LITERAL
form of `\?` (`"\?"` reaches the same decoder from translation.ml:3029;
`tests/noodle-probes/ptr/ptr_string_literals.c`, upstream exit 125
verbatim; gcc and our port agree byte for byte) — the one-arm remedy
covers both entry points.

## Filed / duplicate-search status (2026-08-23, read-only gh session)

- **01 → FILED as issues/1009** (operator, 2026-08-19, open). Also filed
  outside this tray: **issues/1010** "Core binary-expression checker
  ignores the expected result type" (core_typing.lem:1025; operator,
  2026-08-19, open — no tray draft; finding predates the tray format).
- **Duplicate search (drafts 02-14): NO duplicates found** — 2-4 keyword
  variants each, issues + PRs, open + closed. Near-misses checked and
  ruled distinct: #198 (pointer-byte repro, not 04), #97 (fn-ptr struct
  init, not 08), CN memcmp/multidim issues (not 13/08).
- **Related, cite when filing:** #154 (open, 2020) — escape-sequence
  char-constant VALUE semantics; same code region as 10/11, different
  defect. #370 (closed) — lexer crash on `\e`; precedent that
  crash-instead-of-diagnostic on escapes is bug-classed upstream.
- **Master spot-check (2026-08-23):** cerb_floating.ml mul still `(+.)`,
  bswap64 still `Z.to_int64`-first, decode.ml still missing the `'\?'`
  arm and still using `escaped_char` — drafts 01/10/11/12 all still live
  on current master.
- Caveat: GitHub search is text-match; a very differently-worded
  duplicate could hide. Re-run step (2) at actual filing time.
- **Drafts 15–38 and lean4/02 have NOT been duplicate-searched** (no
  network window since 2026-08-23); step (2) is mandatory for each at
  filing time. Likely neighbours to check: anything on `size_t`/integer
  rank (20), `aligned_alloc` (34), `atexit`/stdio flushing (24/25),
  `printf` format checking (26/27), the Core parser (35), and struct
  compatibility / `are_compatible` / multi-file linking (37).

## Provenance labeling policy ([USER 2026-08-23])

The Cerberus team requires AI-derived work to be labeled as such. Every issue filed from this tray carries an
explicit AI-provenance note in its body (precedent: #1009's "Bug detected by Claude Fable" line).

## Filing checklist (operator; needs network + GitHub)

For each draft, in ranking order (10, 11, 12, 13, 14, 15, 16, 20, 23, 22,
24, 25, 27, 28, 30, 26, 34, 19, 18, 08, 09, 29, 31,
17, 02, 03, 35, 04, 05, 32, 21, 33, 06; 07 on request; 01 done — 20–35
slotted 2026-09-05 [AGENT]: the silent-wrong-value bugs on common idioms
(20, 23, 22, 24, 25, 27, 28, 30) and the two crashes on legal input (26,
34) with the true-bug tier ahead of the Core-level 19; 29 and 31 with the
minor true bugs; 35 with the pp-round-trip pair 02/03; 32 (intended gap)
and the two questions 21/33 with the question tier; 17 and 18 slotted
2026-09-02 [AGENT]: 18 (true bug, robustness) with the true-bug tier,
17 (minor, diagnostic quality) with the minor tier; 19 slotted 2026-09-03
[AGENT] with the true-bug tier after 16 — a soundness gap, but Core-level
only, so behind the C-reachable ones): (1) re-verify the repro against CURRENT upstream master
(ours is pinned at b9aeedcb4); (2) search the upstream issue tracker
for duplicates; (3) file with the draft's title, repro, verbatim
output, classification and remedy sections; (4) record the issue URL
back into the draft's header and this index; (5) apply the provenance
labeling policy above (AI note in the body; trailers on commits). F-D (symbol collisions)
is NOT filed — fork-side, repaired by fail-stop; the upstream-facing
design question stays draft 07.

## Evidencing caveats (honesty notes)

- 01: found by code audit; not executed through an upstream
  defacto-model build (data flow is direct and unconditional).
- 05: the "adding the check would change behaviour" claim rests on the
  arc-6 decision-log D11 record and the S2 mirror-port corpus results,
  not on a preserved side-by-side run with the check enabled.
- 07: reclassified during drafting from "upstream-reportable" (arc-4 D6)
  to record-only/question after verifying the colliding stream was
  introduced by our commit 8923d6436 — see the provenance footer there.
