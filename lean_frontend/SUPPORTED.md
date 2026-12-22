# Supported profile and announcement scope

**Merge-base bump stage 1, 2026-10-30:** upstream base `c3ff8c53f05982745f9b3a10b3d05442e214bcb5` (was `b9aeedcb4dd438763b0eef7f95ac19e93875d7de`), Lem `e6d8db5680962f49060257d6c2bcb13c284b910f`; the entry-point and Core-text changes are in `docs/2026-10-29_merge-base-bump-stage1-record.md` and the two consumer notes of 2026-10-30. Checked 2026-09-25 against Cerberus `bb487dda7c56981e76d67f53ae16e874cfe5ed61`
and Lem `67ec5de70e02e280bb348a4ba826696b76116732` (the Lem pin has since moved to `2d3a492758cb23dc4e417f2961983d25b36ce130` by functional re-pins (via `77ad4fa` and `4e70bb5`, both merged; the pin `2d3a492` was on `mdd/lean-backend` since the 2026-10-07 re-pin, landing note `47348c07e`; the pin `e6d8db5680962f49060257d6c2bcb13c284b910f` was the Lean 4.35.0 move of 2026-10-26, [re-pin record](docs/2026-10-25_lean-4.35-cerberus-record.md), both generated trees byte-identical under it; the current pin `2220010bc25f0c5682d8200f016e786ee66d65c6` is the 2026-11-10 re-pin to lem TODO 54 (unreferenced binders emitted `_name`, inert `termination_by` clauses dropped), [re-pin record](docs/2026-11-10_todo54-repin-record.md), generated OCaml byte-identical and the generated Lean changed in those shapes only), generated OCaml byte-identical at each: [re-pin record](docs/2026-10-04_lem-repin-4e70bb5-record.md), [PNVI S1 record](docs/2026-10-05_pnvi-s1-switch-parameter-record.md)). The exact rerun set and
remaining publication checks are in [the follow-up record](docs/2026-09-25_public-readiness-followup.md).
Earlier baseline inventories at Cerberus `e9f9d049f` and MUST cleanup gates
remain in [the remediation record](docs/2026-09-24_public-readiness-remediation.md)
and [the closure record](docs/2026-09-24_public-readiness-closure.md).
This is the current profile; the dated September 6 profile is history.

[AGENT] The announcement can describe an early executable Lean port of the
sequential Cerberus semantics and a general experimental Lem Lean backend.
It should name the limits below. It should not claim full C support,
universal OCaml equivalence, stable APIs or complete release certification.

[USER 2026-09-24]: the Lean Cerberus semantics have recently been accepted by the upstream customer working on reasoning about Cerberus. This records reported customer acceptance;
it is not a new independent measurement of a downstream checkout.

| Surface | Present evidence | Limit |
|---|---|---|
| Model and observations | Shared Lem input; fork OCaml versus Lean differential lanes; separately pinned pristine-upstream comparisons. `scripts/LADDER.md` defines the lanes and VALIDATION describes their projections. | Printed observations omit some internal state. Shared source and finite tests do not prove general correspondence or ISO C conformance. A registered failure/skip is not an agreement. |
| Execution totality | `scripts/check_exec_totality.sh` is enforced by `scripts/test_unit.sh`; kernel execution cones contain no partial definitions. | Frontend partiality remains. A total function may return an error, kill or opaque failure value; successful completion is not universal. |
| Axioms and native boundary | `check_theorem_axioms.sh`, `check_sorry_token.sh` and `check_exec_purity.sh` check the actual generated, hand-written and consumed LemLib surfaces and pinned boundaries (LemLib's native seams: the `failwithI`/fuel panic bindings and, since the 2026-09-30 lem re-pin, the TEMPORARY `lemSeqImpl` — VALIDATION §3). | No added axiom declarations does not prove native implementations equal their pure signatures. Source censuses and selected theorem-cone checks have distinct scopes (VALIDATION). |
| Fuel | `check_fuel_forms.sh`: 81 workers, comprising 62 measured (12 under hypotheses), 13 checked zero-case kills, six outside the execution closure, zero pending (derived from the registered forms at the baseline pin). | General successor-case propagation and completion monotonicity are not delivered by Lem (TODO 13). Measured stability is not a proof that the sentinel is never reached. Layout acyclicity remains a theorem hypothesis, not a universally established frontend invariant. |
| Program data | Enum compatible types and tag environments are explicit readers; execution symbol digest is `core_run_state.sym_digest`, passed through the driver entries. | The frontend digest/native MD5 seam remains. Reader seeds do not re-seed already-constructed closures; seed positions follow global reader order. |
| Runtime failures and representation | Failure-site and observation gates register known behavior; native harnesses use `LEAN_ABORT_ON_PANIC=1`. | Unused `let`s are forced at run time by LemLib's `lemSeq` (a temporary native seam, invisible to proofs); a failing expression Lean can still drop or delay elsewhere (lem-lean A3/A5) is not forced. Lem strings use Unicode scalars rather than OCaml bytes; ten Lem parity XFAILs are registered at the pin (two string cases, five ruled OCaml-target numeric deviations, three open discrepancies: A5 twice and A1-R). |
| Domain | Default sequential concrete-memory configuration, recorded LP64/libc assumptions, explicit fuel and address-space parameters. | The concrete memory model carries an opt-in, disabled-by-default access-receipt buffer (SC WP0, 2026-09-25: a passive diagnostic instrument, Tier A row 13 — not SC execution). Concurrency/weak memory is not implemented by this profile: `CerbConcurrency` contains stubs, and excluded CMM operations have unsupported markers. Every filesystem operation, including reading stdin, is refused (`CerbFS`, contract D2); inline assembly (GNU `asm`/`__asm__` statements and declarator asm labels) is refused by both engines where upstream erases it (contract D9, 2026-10-05, `scripts/check_asm_refusal.sh`); an overlapping `memcpy` and an allocation with an invalid alignment (upstream TODOs of the concrete memory model) are refused by both engines where upstream answers (contract D10, 2026-10-20, `scripts/check_item_g_refusals.sh`); a braced union initializer whose member designator names a member other than the first is refused by both engines where upstream's desugarer silently builds the first member (contract D11, 2026-10-20, `scripts/check_union_init_refusals.sh`); anonymous struct/union members — a struct-declaration with no declarator whose type specifier is a tagless struct/union (C17 6.7.2.1#13), i.e. every `union { … };` or `struct { … };` inside an aggregate, kernel-style C included — are refused by both engines at the member's declaration where upstream splices their members flat into the containing aggregate (wrong `sizeof`/offsets, no aliasing, brace-elided initializers one slot late; contract D12, 2026-10-26, `scripts/check_anonymous_members_refusal.sh`), which closes the anonymous-union gap D11 used to name (`struct S { union { int i; unsigned char c[4]; }; } s = { .c = {1,2,3,4} }` now refuses instead of answering silently wrong); named members (`union { … } u;`) are unaffected; a compound assignment whose LEFT operand contains a side effect — a postfix `++`/`--`, an assignment or compound assignment (the prefix forms), a comma, a call (pure or not), an assert, a `va_*` builtin, a statement expression or a compound literal anywhere inside the lvalue (`a[i++] += 5`, `*p++ |= x`, `buf[len++] += v`, `tbl[hash(k)] += 1`, `(*--ptr += 1)`) — is refused by both engines at elaboration where upstream elaborates the operand twice (a doubled call, a false `UB035_unsequenced_race`; contract D13, 2026-10-29, `scripts/check_compound_assignment_refusal.sh`); a read of a VOLATILE object inside that lvalue's address computation is deliberately NOT counted (a declared under-approximation against C17 5.1.2.3#2: the model gives `volatile` no semantics beyond the qualifier). A call can change a duplicated address calculation or interrupt a compound update, even on a single object. Plain `=` is unaffected; the macro integer types other than `wchar_t` and `wint_t` (`size_t`, `ptrdiff_t`, the `intptr_t`/`intmax_t` families, enums) carry the conversion rank of the type the implementation aliases them to (C17 6.3.1.1#1; contract D14, 2026-11-04, a fork-ahead fix of an upstream mistake, both engines by generation, `scripts/check_macro_type_ranks.sh`; `wchar_t` and `wint_t` behave exactly as upstream's do, its narrowing against the `int` family and its false `UB036` verdicts included, because upstream's model gives them ranges that contradict their alias — tray 62; corrected 2026-11-14, before which the mainline from `9b15a1f69` answered `WCHAR_MAX > 0` with 0; a program that mixes `wchar_t` with another macro type keeps the rank rule for the other operand), so their arithmetic and comparisons against the `int` family are 64-bit as gcc's where upstream narrows them to `unsigned int` (and the shipped libc's `strcspn`/`strpbrk` and two-way `strstr` behave as glibc's; `strspn` was never affected); the type checker's NON-STD typing of `size_t`/`intptr_t` against `long long` is unchanged (values equal; a false UB036 on `intptr_t` against an unsigned 64-bit partner is filed) and a negative value stored into a `wchar_t` object crashes as upstream's does (tray 62); with the C library linked, program termination runs the `atexit` handlers and flushes every open stream, a `printf` is the library's own (sequenced with the `FILE` buffer) and `vprintf` is defined (C17 5.1.2.2.3, 7.22.4.4#2-#4, 7.21.3, 7.21.6.10; contract D15, 2026-11-06, a fork-ahead fix of an upstream omission on both engines, `scripts/check_stdio_exit.sh`), where upstream lost every `FILE` buffer at termination and never ran the handlers on `return`; `_Exit`/`quick_exit`/`abort` flush nothing (implementation-defined, upstream's library), the exit status beyond 0..255 is reported as the C int, a printf-format UB is located inside the library's `vfprintf` (`<unknown location>` on the Lean engine, N4), and the libc-mode global layout (every printed address) moved with the edited library; `--nolibc` is unchanged except for a program that itself defines `exit` with external linkage (UB 7.1.3): the library's shape is routed and refused if it returns, another shape is not routed; the three oracle half-mirrors of the true-bug audit are closed on the OCaml side (contract D18, 2026-11-07, fork-ahead fixes of upstream mistakes in the hand-written oracle, the Lean engine unchanged, `scripts/check_half_mirrors.sh`): the simple escape `\?` decodes to 63 in every literal form, every byte 0..255 round-trips through the `snprintf`/`sprintf` store (`%c` of 127 is 127, of 19 is 19) and `memcmp` with a size beyond OCaml's `int` reports the out-of-bound load, where upstream's oracle crashed or stored 87/128; universal character names, multi-character and raw non-ASCII constants still crash both engines identically (tray 63, the crash-to-refusal item) and `'\0123'` is read as one four-digit octal escape (83; gcc 51, implementation-defined); the desugarer's constant-expression predicates accept every form C17 6.6#3-#9 lists for a static or thread storage-duration initializer — `&` through `[]`, `.`, `->` and `*` (`&arr[i].field`), the decay of a static array or member array, a string literal plus an offset, `?:` and `_Generic` over constants, an address constant plus or minus an integer constant expression through pointer casts (`(char *)&g + 4`), and `_Generic` in enumerators, case labels, array bounds and `_Static_assert` — and reject with the 6.7.9#4 diagnostic the operators 6.6#3 forbids (the comma) and the forms that are not constant (`&local`, `*&g`, a pointer variable's value) (contract D17, 2026-11-07, a fork-ahead fix of upstream omissions on both engines, `scripts/check_address_constants.sh`), where upstream rejected the former with the same diagnostic (or crashed on `_Generic`) and ran the latter; the accepted set is exactly upstream's plus those forms: an unevaluated `?:` branch or an unselected `_Generic` association that is not itself constant is rejected (the comma there included; declared, never fail-open), the 6.6#10 forms keep upstream's answers in both directions (a compound literal's address, `"hello"[1]`, a `const` object's value, `&g ? 3 : 4` rejected; `(int *)(long)&g` and the offsetof idiom through an integer cast UB055; `(long)&g`, `(long)ga`, `(int *)16` accepted; `(int)&g` UB024 at execution), upstream's `&`-arm residuals (`(long)&g - (long)&ga[0]` runs, `&g + (int)&g` is UB024, gcc rejects both) and its UB055 on a non-arithmetic cast operand stay, and the GNU `?:` in an integer-constant context still crashes both engines (TODO); the floating profile is ONE binary64 representation (`sizeof(float) == sizeof(double) == sizeof(long double) == 8`, `_Alignof(long double) == 8`, every floating computation in binary64; measured on both engines 2026-10-29) while the shipped `<float.h>` still says `FLT_MANT_DIG 24` / `LDBL_MANT_DIG 64` and has no `FLT_EPSILON` (tray 32, an intended gap; contract D6); function-pointer numbers are named deviation N1; the contract ([CONTRACT.md](CONTRACT.md)) is the full statement and says how deeply each part is tested; debug stubs remain. General CHERI, all C extensions and arbitrary malformed Core are not certified. |
| Semantics switches | Since 2026-10-07 (PNVI arc S4, `docs/2026-10-07_pnvi-s4-lane-record.md`): `--switches=PNVI_ae_udi` is supported and matched against the oracle under the same switch by `scripts/test_pnvi.sh` (Tier A row 14: upstream's 44 PNVI litmus files exhaustive, `tests/minimal` under the switch, the pKVM census drivers; 164 rows, 152 AGREE + 3 AGREE-FIRST + 7 registered refusal rows + 2 both-fail rows). | `inner_arg_temps` is accepted with the limits below; other switches, mixed sets and `--iso` are refused at the CLI. Inside PNVI, the upstream arms that crash, print or call themselves wrong are refusals (`R-PNVI-nn`, CONTRACT §3). The pKVM allocator drivers are compared in `--first` only (their exhaustive sets exceed the 4G per-test cap on the oracle). Row 14 needs the separately fetched, GPL-licensed pKVM case study (`deps/CN-pKVM-buddy-allocator-case-study` or `PKVM_CASE_STUDY`) and fails closed without it, so a fresh clone cannot pass full Tier A until that repository is provisioned (`scripts/LADDER.md` row 14). |
| Compound shifts | `<<=` and `>>=` shift at the promoted left operand's width and signedness. The result is converted back to the destination type (D22, [tray 105](docs/upstream-tray/105-compound-shift-count-width.md)). | D13 refuses syntactic side effects in the left operand. A call changing `i` in `a[i] <<= f()`, or writing `x` in `(x <<= 1) + f()`, can silently produce extra results or false UB on all three engines ([tray 61](docs/upstream-tray/61-compound-assignment-duplicates-left-operand.md#when-the-right-operand-changes-the-address)). |
| Implementation profile | Since 2026-11-22 (contract D20, `docs/2026-11-22_impl-profile-record.md`): plain-`char` signedness is a parameter of the run, selected by `--impl-profile=default\|hafnium` on both engines (in process: an instance of `CerberusImpl.ImplProfile`). It is read by the desugarer's constant evaluation, typing, elaboration, Core's signedness tests, the ranges and store/load. `default` (plain `char` signed) is the profile of every lane and baseline. `hafnium` (plain `char` unsigned; RefinedC's configuration) is **consumer-configured**: validated by `scripts/check_impl_profile.sh` alone (row 1: 28 programs under both profiles, 26 with both engines equal to gcc under `-funsigned-char` / `-fsigned-char`). | The PREPROCESSOR does not read the profile: `#if` arithmetic on character constants is the host `cc -E`'s, and `CHAR_MIN`/`CHAR_MAX` are 0 in `#if` under either profile. The Cabs JSON is the same under both profiles and does not record one. No other lane runs under `hafnium`. Core quotation is refused under it, and a default-quoted module replayed at a consumer's `hafniumImpl` is not stopped: quotation is not served under the second profile. The oracle accepts `hafnium` under the concrete memory model only. Plain-`char` signedness is the only field that varies; Morello's profile is not selectable. Bit-fields (so `char` bit-fields) are unsupported upstream. |

There is no enforced broad C fragment for which every failure, byte,
layout and native-boundary precondition is proved. Consumers must state
entry-specific hypotheses and use the current definitions, not infer a
universal theorem from a green differential baseline.

The whole switch set `--switches=inner_arg_temps` selects the matching
standard runtime and callee-allocated argument temporaries, including for
`main`. Use the matching `libc_inner_arg_temps.core` for execution and
quotation. `--call` under the switch and combinations with PNVI are refused.
The printer rejects argument-value spelling collisions; the loader rejects
body binders that reuse parameter names in every dump, including Normal.
This can conservatively refuse legal block-local shadowing; it is a
speedbump against known transport failures, not a fidelity proof.

Tier A row 15 compares complete ordered engine sequences exactly within
each mode. Its oracle-only cross-mode sanity check compares sets of
distinct complete observations, retaining all payload fields while ignoring
order and multiplicity. Normal's caller creates/stores each argument object
in unsequenced steps, multiplying exhaustive interleavings; the switched
callee allocates after the call. The exhaustive libc 001 witness has two
distinct outcomes, 80 Normal observations and 4 switched observations,
with exact engine agreement within each mode. Those counts are informational,
not pinned. A distinct-outcome difference is a finding. The registered
strerror assert Error remains BOTH_FAIL, never execution agreement.

A UB raised inside C-library code reports no source location on the Lean
engine (`loc: "<unknown location>"`), because the libc Core text transport
carries none: the oracle's Core printer emits no location annotations and the
Core parser has no grammar for them. The verdict and every other field agree;
the oracle's location is the reference. The differential lanes admit exactly
this difference as a reviewed `LOC_ONLY` class on named rows (today one:
`tests/libc_exec/042-strlen-unterminated-loc.c`), never silently (VALIDATION.md 2b
N4; declared 2026-10-30, remover queued in TODO). Since contract D15
(2026-11-06) a libc-mode `printf` is the library's own, so a printf-format UB
is raised inside the library's `vfprintf` and carries this limitation too.

Formatted output (contract D16, 2026-11-07; witness `scripts/check_printf_refusals.sh`,
row 1): the `printf` family's conversions are supported or refused as follows; a
refusal is a loud stop on both engines (oracle exit 125, Lean abort 134) with one
attributed text naming the conversion, never a wrong answer.

Attributes and discarded constructs (contract D19, 2026-11-20; witnesses
`scripts/check_attribute_carriage.sh` and `scripts/check_discarded_constructs.sh`, row 1): a
C23 `[[...]]` attribute is carried to Ail wherever the grammar accepts it and is given
no meaning (a standard attribute changes nothing the engines compute); GNU
`__attribute__` is a parse error. Refused with an attributed text: an alignment
specifier in a compound literal's type name, the `_Atomic` qualifier on a parameter of a
function definition or with a pointer/array declarator at block scope or in a
parameter (write `_Atomic(T)`), qualifiers inside an array parameter's brackets in a
function declaration, `#pragma pack` in every form, and the attribute
`cerb::with_address` wherever it is written (an unimplemented upstream extension). Every
other `#pragma` line is ignored. The `cerb::with_address` refusal is the C parser's: A Cabs JSON that this parser did not produce (written by hand, or by another producer) can still carry the attribute to the Lean engine: there the one-argument form on an object that is allocated ends in the existing loud `UPSTREAM_CRASH` stop, attributed to upstream's file and lines (`memory/concrete/impl_mem.ml`), and the other forms are ignored as upstream ignores them. Closing that on the Lean import is optional and not done (TODO.md). A layout attribute of another compiler is carried
like any other and changes nothing: `struct [[gnu::packed]] S` has the unpacked layout.

| Conversion / form | State |
|---|---|
| `%d %i %o %u %x %X` with `hh h l ll j z t` and none; `%c`; `%s` (precision honoured); `%p` (`void *`; the text is implementation-defined, pinned); `%%` | SUPPORTED, = gcc 13 on the witness rows |
| flags `- + space # 0`, a literal or `*` field width, a literal or `*` precision (negative `*` values as 7.21.6.1#5) | SUPPORTED, = gcc 13 (the `0` flag after the sign/base, `#` with `o`/`x`/`X`/`f`) |
| `%f`, `%lf` of a `double` (incl. infinities) | SUPPORTED, = gcc 13; `%f` of a NaN REFUSED on the Lean engine (CONTRACT §3) |
| `%e %E %g %G %a %A %F`, `%L<conv>` (long double) | REFUSED (not implemented; upstream reported them as `Invalid_format` UB); queued in TODO |
| `%n`, `%ls`, `%lc`; `%*%` (a `%%` specification carrying a `*` width or precision: UB by 7.21.6.1#8) | REFUSED (upstream crashed) |
| `snprintf`/`vsnprintf`: the return value, `n = 0`, a format's UB | SUPPORTED, = gcc 13 (7.21.6.5#2-#3) |
| an `int` argument for `%x`/`%X`/`%o`/`%u`, an `unsigned` for `%d`, a `long` for `%d`, a non-`int` `*` argument | UB153b (upstream's strict 7.21.6.1#9 reading, tray 27; pinned) |
| `%hs`, `%lls`, `%Ld` and the like; `#` with `d`/`s`, `0` with `s`/`c` | UB158 / UB157 (7.21.6.1#6-#7) |
| `+` on an unsigned conversion, a modifier other than `l` on `%c` | upstream's `DUMMY` UB verdicts (pinned, filed) |
| `%5%` (a literal width on `%%`: padded, upstream's arm under its own TODO), the space flag on an unsigned conversion (applied) | upstream's reading on invalid/questionable input (pinned, filed with tray 70) |
| a malformed specification (`%q`, a trailing `%`, `%ll`, `%.5.3d`, `%5*d`) | `Invalid_format` UB (7.21.6.1#9) |

Upstream's recursive-main guard is dead on the active driver path:
recursion into main executes. Bounded witnesses with and without argc/argv
pass both engines and modes (42 and 7 respectively, also the GCC results).
No recursive-main refusal is added; finite checks do not establish arbitrary
recursion or a universal correspondence theorem. See the
[completion record](docs/2026-10-23_inner-arg-temps-closeout-record.md) for
measured validation. Quotation hygiene remains separate work.

The minimal baseline contains 113 rows: 90 MATCH, 18 UB_MATCH and five
CERB_SKIP (derived from `scripts/exec_baseline.txt`, 2026-09-24 at the
baseline pin). The current pristine register has eight `shared-model-fix`
case rows, including two pairs of allocator witnesses, and one
`diagnostic-text` row for I0b's additional NaN-to-int evaluator frames;
case counts do not count independent defects. Full historical ladder/reporting runs keep
their original dates and source pins. The initial MUST checkpoint reran row 1
and six named fast differential lanes; the closure also checks multi-TU,
the multi-TU tray, address-space and immaculate lanes, as recorded above.

Remaining work is tracked in [TODO.md](TODO.md). Concurrency prototypes
and the archived reasoning effort are records, not offered product
features. The successor reasoning project is `cerberus-sl`; the older
`refined-cerberus` checkout was retired on 2026-09-16. Source: [USER 2026-09-16],
who named cerberus-sl as the main upstream customer at present and reported retiring refined-cerberus as too messy
([charter record](docs/2026-09-16_charter-allocator-soundness-address-bound.md),
checked 2026-09-24 at `e9f9d049f`; closure F6).


## Reproduce the supported demonstration

The README builds the default **sequential**, concrete-memory LP64 pipeline
and runs `tests/minimal/001-return-literal.c` (return 42). The small gate
set is row 1 (`test_unit.sh`) plus minimal, coverage, debug, float, bytes
and libc lanes; see the README's exact commands. The default observation
projection is `full`; the multi-TU tray uses its documented
`failure-class` projection. Neither an excluded case nor an exhausted run
counts as semantic agreement. The follow-up record records the pins and
actual rerun set; it does not promote the historical Tier B/C campaigns.

For fork defects use [OathTech/cerberus-lean issues](https://github.com/OathTech/cerberus-lean/issues)
with the C source, source/Lem pins, toolchain and command. Upstream drafts
are maintained in the tray; only entries labelled Filed have recorded
submission evidence. Release publication still requires the anonymous fetch
and clean dependency-download checks in the follow-up record (M9).
