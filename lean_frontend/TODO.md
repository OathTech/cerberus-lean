# TODO — semantics roadmap and backlog

Grouped by horizon. One line per item; depth lives in the pointed-at
records. (Verification-layer work is out of scope for this branch —
the semantics is the product here; a verification layer consumes it
downstream.)

**Direction since 2026-11-10** ([USER 2026-11-10], recorded in
[`docs/2026-11-10_roadmap-maintenance-and-reporting.md`](docs/2026-11-10_roadmap-maintenance-and-reporting.md); this
paragraph [AGENT 2026-11-10], the reporting slice). The roadmap says which parts of this backlog are worked on; no entry
below is deleted or renumbered by it. **Active:** closing the lem pin invariant (the generated-tree warnings item of
"Queued larger work" and lem-lean's own TODO 54); upstream reporting (the tray, `docs/upstream-tray/INDEX.md` with its
CLASS and STATE columns and `docs/upstream-tray/CORPORA.md`); consumer support at the consumers' pins; and "Needs
maintainer action or network access" (filing is the operator's). **Reported, not started** (each has a tray report;
none is to be implemented unless a consumer is blocked): in "Upstream-uncertainty survey follow-ups", the open arms of
"Crashes on valid C become declared refusals" (tray 62; 73; 63 and 74; the braced-initializer arm, tray 08), "GNU `?:`
in a constant-expression position" (tray 75), the refused `printf` conversions of "The formatter's refusals and fixes"
(trays 26, 68) and stage 2 of the merge-base bump; and wherever they are mentioned below, `bswap64` (12),
`aligned_alloc` of a zero alignment (34), the shipped library's `strncmp`/`strncpy`, `calloc` and `sscanf` (30, 31, 72),
nested initializers (08) and string-literal members (23). **Not active:** every other section ("Queued larger work"
apart from the pin item, the fuel-parameter follow-ups, the risk-map follow-ups, "Small items", the parked designs)
stays logged as it is. Entries marked DONE or LANDED are records.

- **CLOSED 2026-11-14 — the silent wrong answer on the mainline since D14 (`WCHAR_MAX > 0` was 0).** ([AGENT
  2026-11-10] found by the reporting slice, confirmed by its pre-merge review
  `docs/2026-11-10_reporting-premerge-review.md` F1/F2; closed by `fix/wchar-rank`, record
  `docs/2026-11-14_wchar-rank-record.md`.) `#include <stdint.h>` / `int main(void) { return WCHAR_MAX > 0; }` answered
  `Specified(0)` on both fork engines from `9b15a1f69` up to (not including) `0b10975b6`, where pristine `c3ff8c53f` answers `Specified(1)` and gcc 13
  exits 1: D14 (`9b15a1f69`) gave `wchar_t` the rank of `int` while the memory model's `wchar_t` maximum is the unsigned
  one. The cause was established by runs on 2026-11-14 and the defect measured at 483 of 54,329 one-expression
  programs, `wint_t` included (`WINT_MIN > -1` was 1). [USER 2026-11-14] ruled `wchar_t` out of the rank
  normalisation, its rank comparisons upstream's exactly, and approved the same for `wint_t`. The witness the entry
  owed is in `scripts/check_macro_type_ranks.sh` (13 KEPT rows in row 1 and 6 more under `--full`, pinned to pristine's
  line, the period's lines their negative control). Still open, upstream's and reported, not the fork's to answer:
  `wchar_t`'s and `wint_t`'s ranges against their alias (tray 62), with the narrowing and the false `UB036` verdicts
  that follow from them.
- **The KEPT witness rows pin upstream's defects for `wchar_t`/`wint_t` as required outcomes, until tray 62 is
  settled upstream** ([AGENT 2026-11-14], pre-merge review F10). `wchar_t w = 1; long l = 2^33; w + l` must be 1 on
  both engines, `(w - 200000) < 0` must be a false `UB036`: that is the [USER 2026-11-14] ruling (upstream's
  behaviour exactly), not an endorsement. When upstream gives the two types one signedness, or at the merge-base
  bump that brings it: delete the two `match` arms of `rank_operand` and the four table arms, re-run
  `tests/macro_type_ranks/generate.py`, and re-derive or retire the 19 KEPT rows (`kept.txt`, `d14.txt`).

The [Lem migration](docs/2026-12-23_consumer-note-lem.md) describes the
current dependency. The September plan, [October pin](docs/2026-10-04_lem-repin-4e70bb5-record.md),
[PNVI switch record](docs/2026-10-05_pnvi-s1-switch-parameter-record.md)
and later delivery records describe their respective revisions.
The current supported product is [SUPPORTED.md](SUPPORTED.md).
Concurrency is excluded: [USER 2026-09-24] concluded that the concurrency branch prototype had failed, reported working on a remediation, and ruled that dependency dead for now.
The SC prototype and feature branches are parked records; no cleanup,
announcement or current consumer depends on their integration. The
replacement is governed by the [SC concurrency master plan](../SC-CONCURRENCY.md)
(live status, acceptance criteria and landing policy); the older
[SC integration charter](docs/2026-09-06_concurrency-integration-charter.md)
is superseded by it. The separately owned legacy csmith run stays out
of this work's scope.

## Delivered program data: run digest and enum map

- Runtime minting takes `core_run_state.sym_digest`, seeded explicitly by the
  driver entry from the last program Cabs TU (empty for an empty Cabs list).
  Other input paths carry their actual entry digest: OCaml Core text sets it,
  while Core objects preserve the current global. The frontend digest seam
  remains. The acceptance facts, validation evidence and combined
  E-A/D-S consumer re-pin note are in
  [the D-S record](docs/2026-09-22_run-digest-as-state-record.md).
- The E-A/D-S adoption instructions for cerberus-sl are: carry `Program.digest`,
  add the run-state invariant, and remove `MintDigestC` and its pin. The
  [independent review](docs/2026-09-22_run-digest-audit.md) found no implementation
  blocker; its documentation corrections and authorized landing are recorded
  [here](docs/2026-09-22_run-digest-review-fixes.md). The consumer's proof/corpus
  checks are downstream work; the operator reported acceptance on September 24
  (SUPPORTED.md), without a new independently measured downstream pin.

## RefinedC simulation

[USER 2026-12-23] Prioritize the RefinedC team's follow-up requests
after the earlier customer fixes. Their
`cerberus-lean-simulation-requests.md` and `cerberus-lean-type-equations.md`
concern proof access and replay on pin `3d07098b8215`. The team reports
no execution discrepancy. The initial
fragment uses one translation unit, signed integer functions, no libc or
global objects, concrete memory, Hafnium and the default switches.

The [consumer note](docs/2026-12-24_consumer-note-refinedc-equations.md)
covers items 1 and 2. Items 3–5 remain open for triage.

1. **Integer type equations.** The first load in an open function and
   nested sums now have the four requested equations by reduction.
   Defer `inject_type` on `Basic` until the proof covers typing itself.
2. **Empty global merge.** The empty ordering and polymorphic merge
   reduce to `[]`. The startup proof carries this through `translate`
   and `convert_file`. The nonempty ordering loop remains partial.
3. **Explicit elaboration digest.** Assess passing the translation unit's
   digest alongside the fresh seed through the driver's real elaborator,
   including `fresh_elab_sym` and `PrefFunArg`. Prove the symbol equation
   for any digest. Check two units with distinct digests and fixed seeds
   in both orders for identical per-unit names and final supplies.
4. **Hafnium quotation and replay, D20.** Include the implementation
   profile, switches, run digest and supply at entry to
   `initial_driver_state` as Lean values with the converted Core file.
   Preserve provenance, path and unsupported-input checks. Replay
   [fn_arg_return.c](../tests/impl_profile/fn_arg_return.c) under both
   profiles (reported results 29 Hafnium and 34 default) and reject
   mismatches in both directions.
5. **Small CLI fuel budgets.** The team's `cerberus-lean-cli-fuel.md`
   reports that calling `bump(41)` under Hafnium at `61efcbad9` with
   budgets 4 or 5 exhausts the compound-assignment traversal during
   translation. With `LEAN_ABORT_ON_PANIC=1` this gives SIGABRT instead
   of the driver's structured exhaustion on `3d07098b8215`. Both give a
   structured error at 6 and 10 and return 42 at 38. Clarify the CLI
   contract and consider separate translation and execution budgets.
   Preserve loud failure on exhausted pure traversals.

## Customer-reported items (2026-12-21)

[USER 2026-12-21] The first pass covers straightforward fixes on a work branch and brings
the remaining choices back for discussion. The numbers below are the customer's. See the
[initial filing](docs/2026-12-21_customer-issues-triage.md), the
[implementation and checks](docs/2026-12-21_customer-backlog-record.md) and the
[open cases with reproductions](docs/2026-12-21_customer-backlog-open.md).
The [combined candidate](docs/2026-12-23_customer-candidate.md) supersedes the earlier open-case status below.
The [initial validation](docs/2026-12-22_customer-correctness-validation.md) covers both priority fixes.
The [pre-merge review](docs/2026-12-22_customer-premerge-review.md) records the follow-up fixes and remaining limits.

- **Core library scope (5) on `fix/customer-correctness`.** The library reader assigns
  fresh identities to local binders. The nested control returns 42 on both drivers.
  Consumers need to [regenerate quotations](docs/2026-12-21_consumer-note-core-library-scopes.md).
  [Checks and limits](docs/2026-12-21_core-library-scopes-record.md).
- **Compound shifts on `fix/customer-correctness` (D22).** [Tray 105](docs/upstream-tray/105-compound-shift-count-width.md)
  is fixed in the shared model. [Consumer impact](docs/2026-12-21_consumer-note-compound-shifts.md).
  The [compound-assignment extension](docs/2026-12-22_compound-assignment-refusal-record.md)
  refuses possible changes to the destination or its address during an
  update, including a call in a sibling operand. [Tray 61](docs/upstream-tray/61-compound-assignment-duplicates-left-operand.md)
  remains open for the semantic repair. Preserve ordinary unsequenced
  conflicts as well as both permitted orders relative to a call.
  [Tray 107](docs/upstream-tray/107-initializer-list-order.md) has a separate
  refusal for interfering initializer expressions (D24).
- **Atomic values (D23).** [Tray 106](docs/upstream-tray/106-atomic-value-conversion.md)
  now uses destination conversions for stores and initializers. Unsupported
  atomic postfix operations stop before ordinary update translation.
- **On the work branch (1, 4, 7, 8, parts of 10 and 12).** Indexed dead allocations,
  tree lookups, smaller layout costs and compatibility fuel without pair enumeration, refusal
  constructors distinct from fuel, a linked-file library entry, a one-table layout path,
  and direct key checks for linking and name selection.
  [Consumer migration](docs/2026-12-21_consumer-note-customer-backlog.md).
- **Lem integration (10, 11 and part of 12).** The compiler and LemLib
  use `8ef02fa`. Map membership uses the captured comparison, set orders
  survive conversion and `offsetof_ival` selects the enum reader.
  [Consumer migration](docs/2026-12-23_consumer-note-lem.md).
- **Driver history (3).** The CLI stops accumulating past events. The library
  keeps them by default. See the [caller and proof changes](docs/2026-12-23_consumer-note-driver-trace.md).
- **Memory (2).** Unconditional byte deletion changes device reads under a
  nondefault address-space top. Keep the existing behavior pending a safe reclamation design.
- **Further optimization (4, 12).** Immutable layout reuse and a
  change to global dependency ordering need separate review. An empty-union shortcut changes
  a later key representative in OCaml. Sorting once can retain a global that the staged linker
  drops after resolving a tentative definition. See the reproductions above.
- **Feature decisions (6, 9).** The combined PNVI/permissive switch set and a short-wchar
  profile remain outside the current support contract.
- **Parked, not landed: the qualifiers of an array reaching the pointer it converts to (contract D21 on the branch
  `fix/const-array-decay`; tray 104; reported by refinedc-lean).** The pre-merge review found the fix moves valid
  C17 programs to C23's answer for multi-dimensional arrays; the user's ruling between three ways forward is open.
  Start from `docs/2026-12-20_const-array-decay-park-record.md` on that branch.

## Queued larger work

- **Locations in the Core text transport** (declared limitation N4, VALIDATION.md 2b; found by
  the merge-base bump stage 1, 2026-10-30) — the pinned libc Core text dumps carry no location
  annotations (`pp_core.ml` hard-wires `show_locations = false`; `CoreParser.lean` has no grammar
  for `{-# … #-}` location comments), so every memop/load/store inside libc runs at
  `<unknown location>` on the Lean engine while the oracle reports the C location. Latent until
  upstream f4a3a3d54 made `memcmp` load at the memop's `loc`. The slice: print locations into the
  dump (a printer option, or the fork's own dump mode), parse them in `CoreParser` into the
  annotation list, re-pin both libc dumps (`libc_prep.sh --record`) and the quotation pins
  (`core-quote-libc*.sha256`; the quotation instrument's representation of annotations), then
  retire the `LOC_ONLY` class and its disposition rows in `tests/libc_exec/dispositions.txt` and
  `tests/inner_arg_temps/baseline.json`. Witness: `tests/libc_exec/042-strlen-unterminated-loc.c`
  (`strlen` on an unterminated array; both engines `UB_CERB002a_out_of_bound_load`; oracle
  `<357:9--357:11>`, Lean `<unknown location>`), since 2026-11-04: the first witness,
  `016-strstr-twoway-oob.c`, lost its out-of-bounds read to the macro-type-rank fix (tray 20; the read
  was the library's own `ip+1` narrowed to 32 bits) and is `MATCH` on both lanes now.

- **Quotation hygiene follow-up** — mirror resolved-path library-location
  classification into the fork OCaml oracle and refuse quotation through
  non-canonical runtime spellings. These ruled-yes I1b changes are explicitly
  deferred from inner_arg_temps; see its charter amendment. Keep the Normal
  runtime-location divergence pin until that separate slice validates the change.

- **Preserve all Core symbol identities in library transport** — number every
  named symbol (for example `i_123`) and join globals through metadata, or use
  a binary/JSON transport. This is a separate slice: it changes the Normal
  dump pin and the name join. The tray-65 fork remedy distinguishes argument
  values and refuses collisions with bare names; the loader rejects body
  binders that reuse parameter names. Neither check establishes general
  scope/liveness fidelity, and the loader can refuse legal block-local
  shadowing. See [tray 65](docs/upstream-tray/65-inner-arg-temps-core-symbol-loss.md)
  and the [transport record](docs/2026-10-22_inner-arg-temps-transport-record.md).
- **SC concurrency** — excluded from this release; built from current mainline
  under the [SC master plan](../SC-CONCURRENCY.md). The failed prototype is a
  quarry, not a candidate awaiting integration. WP0 (passive memory receipts)
  has landed; current status and later milestones live in the plan.
- **The implementation as a parameter: `char` signedness** — DONE 2026-11-22 (contract D20; record
  `docs/2026-11-22_impl-profile-record.md`; filed 2026-10-16 from cerberus-caesium's plan, built for refinedc-lean):
  `class CerberusImpl.ImplProfile`, `--impl-profile=default|hafnium` on both engines, upstream's start-up binding
  fixed (tray 100), the witness lane `scripts/check_impl_profile.sh`. Left open, each a declared limit and none
  started: (i) no execution, libc or csmith lane runs under `hafnium` ([USER 2026-11-22]: the witness lane alone);
  (ii) **Core quotation is not served under `hafnium`** (with the operator): quoting is refused there, and a
  default-quoted module replayed at a consumer's `hafniumImpl` is not stopped; the durable form is to record the
  profile in the quoted module (a definition the consumer compares, or a module closed over the instance), which
  closes both directions; whether the switch set has the same gap for quotation under `PNVI_ae_udi` was raised by
  the pre-merge review and not examined; (iii) the rest of the implementation record (sizes, alignments, the alias
  table, Morello's profile) stays constants: a second field is added to the class, no second binder; (iv) the
  preprocessor is the host's and does not follow the profile (D20); (v) the oracle refuses `hafnium` under every
  memory model but the concrete one.
- **Two Lean-versus-oracle observations from the impl-profile pre-merge review (2026-11-22; both profiles; measured
  by the worker on the review's programs, not investigated).** (a) `strtol("42x", &e, 10)` in libc mode: the oracle
  prints one `Defined {value: "Specified(142)", …}` line, the Lean driver prints `EXECUTION 0:` … `EXECUTION 2:`
  blocks, each with that verdict: the engines agree on the verdict and differ in how many executions the
  exhaustive run reports. Whether the lanes normalise this was not checked. (b) `printf("%d\n", 1L)`: both engines
  `UB153b_illtyped_argument_for_format`; the oracle's `loc` is a libc position (`<717:10--717:40>`), the Lean
  engine's `<unknown location>` (the libc lane has a `loc_only` class). Neither is an upstream report; they are the
  zero-discrepancy rule's business.
- **A-road polish basket** — backend/semantics cleanups (pure-render
  emission split, remaining audit L-slice gaps, ott finish);
  itemized with prices in
  `docs/2026-08-31_semantics-forward-assessment.md` (the F-axes);
  deliberately parked behind the substantive track.

- **Native link input is package-relative (consumer finding, cerberus-caesium,
  2026-10-19).** Every `[[lean_exe]]` in `lean_frontend/lakefile.toml` carries
  `moreLinkArgs = ["native/md5.o"]`, relative to the package. Lake links from
  the workspace root, so a consumer that builds the driver as a Lake
  dependency links from its own root and the path misses (the consumer keeps
  a link workaround). A TOML lakefile cannot compute a path or declare an
  `extern_lib`; the fix is a `lakefile.lean` with an `extern_lib` target for
  `native/*.o`, which Lake then links into every dependent executable itself.
  Gate: row 1 plus a dependency-flavour link smoke test in a scratch consumer
  package. Price S–M. [AGENT 2026-10-19] filed; no change yet.
- **Generated-tree compiler warnings are a lem-backend item.** Building the
  generated tree replays 337 warnings in the `CerbQuote` seam's closure and
  837 under `generated/` in the driver's closure (measured 2026-10-19 at
  `e7e9bb427`): `Variable name … is not explicitly referenced` on pattern
  variables and `unused termination_by, function is not recursive`. Both are
  emission patterns of the Lean backend, fixed in lem-lean (its TODO 54) and
  re-pinned here; nothing in this repository can fix them. The hand-written
  class-valued test definitions and one unused simp argument were fixed on
  2026-10-19 (`fix/hygiene-20261019`).
  DONE 2026-11-10 on `arc/todo54-repin` (record
  `docs/2026-11-10_todo54-repin-record.md`): the pin moved to lem `2220010`;
  the stored Lake logs carry 823 warnings for modules of the tree before and 0
  after (derived), and the root package builds with `-DwarningAsError=true`.
  speclab's own package carries the flag too (review F8). The third package,
  `tests/mem-scale-probes/micro`, was the item below (not built since
  2026-09-20; that re-pin moved its manifest only); retired 2026-11-14.
- **CLOSED 2026-11-14 — `scripts/build_provider_smoke.py:26` hard-coded a lem revision**
  (`LEM_REV = 'f6542f8e…'`, a 2026-09 pin) that `scripts/check_pin_sites.sh`
  did not know as a pin site. Found by the pre-merge review of the lem TODO 54
  re-pin (`docs/2026-11-10_todo54-repin-premerge-review.md`, F4); logged only,
  no change. [AGENT 2026-11-10] Closed by `fix/wchar-rank` M2 (record
  `docs/2026-11-14_wchar-rank-record.md` §6): the script reads the pin from
  `scripts/fork_drift_manifest.txt` `[meta] lem-pin`, fail-closed. [AGENT 2026-11-14]
- **`scripts/build_provider_smoke.py`'s rehearsal is unverified: it has not been run since 2026-09** (noted at
  `fix/wchar-rank` M2, 2026-11-14, when its hard-coded lem revision was replaced by a read of the manifest's pin).
  Only its cancellation path is exercised (`scripts/test_release.py`, row 1). Nothing is known to be wrong with it:
  it builds lem with `LEMVERSION=<7 hex>` on the make command line, so the `Lem <7 hex>` its `pins()` compares with
  is what that lem prints, by reading (pre-merge review F3, which withdrew this entry's first claim of a stale
  check). Wanted at some claim point: one real rehearsal. [AGENT 2026-11-14]

- **Lean toolchain bump 4.32.2 → 4.35.0.** Scoped 2026-10-20
  (`docs/2026-10-20_lean-4.35-scoping-record.md`): moderate; the toolchain is
  installed on the box; seven removed-`String` sites, five `split` repairs, one
  test `rfl`, one LemLib `omega` proof, two emitter keywords; the risk is
  `CerbMemAccessFacts.lean` (two theorems with unsolved goals; trust surface)
  and the float lanes. Buys `lake check` / `--paranoid`, whose sandbox needs an
  operator-side `bwrap` decision on this box. [USER 2026-10-20] scheduled after
  the Core-quoting landing; its own charter then; lem-lean first (its TODO
  carries the backend side). DONE 2026-10-26 on `arc/lean-4.35` (charter
  `docs/2026-10-25_worker-charter-lean-4.35-plan-b.md`, record
  `docs/2026-10-25_lean-4.35-cerberus-record.md`, pre-merge review
  `docs/2026-10-26_lean-4.35-cerberus-premerge-review.md`): Lean 4.35.0 in every
  `lean-toolchain`, LemLib/opam lem/`deps/lem-pinned` at `e6d8db5`, both generated
  trees byte-identical under the new lem; the repairs (removed `String` functions,
  five `split` sites, `CerbMemAccessFacts.loadM_erasure` proof-only, the
  `FuelExemplar` `rfl`, 15 deprecation sites, three unused-simp-argument warnings);
  the 128-field witness, the inlining-class census, the D14 gate repaired and
  hardened (the per-declaration `native_decide`/`bv_decide` axiom form plus a
  name-independent allowlist parse); kernel replay exit 0, `lake check` (no-sandbox)
  accepted, the full battery's 44 commands passed. The landing note records the ff.

- **CLOSED 2026-11-14 (RETIRED, [USER 2026-11-14]) — `tests/mem-scale-probes/micro` (the `memscale-micro` Tier C
  reporting instrument) had not built since 2026-09-20** — found at the Lean 4.35 move
  (record `docs/2026-10-25_lean-4.35-cerberus-record.md` §1.2 (h)): five
  `Application type mismatch` errors (`Micro.lean:85,90,95,115,116`:
  `memValueToBytes tagDefs` / `reconstructValue tagDefs`, whose first argument has
  been `CerbMem.EnumDefs` since `3ad477462`, program-data parameters E-A; the file
  was last changed 2026-09-17). No lane or gate builds it, so nothing noticed.
  Fix shape: thread an `EnumDefs` through the five call sites and re-derive the
  measurement; or retire the instrument with its `results/`. Needs a ruling; not
  the move's change. [AGENT 2026-10-26] Ruled 2026-11-14: the package is deleted
  with every reference to it (`fix/wchar-rank` M2, record
  `docs/2026-11-14_wchar-rank-record.md` §6); the `results/*micro*.tsv` measurement
  records stay. [AGENT 2026-11-14, executing the ruling]

- **The ≥128-field record refusal in lem's Lean backend (lem-lean TODO 55) after
  Lean 4.35.0.** The move's witness (record §2.1): on 4.35.0 a 128-, 129- and
  255-field structure allocates and runs (4.32.2 segfaults at 128, exit 139), and
  256 fields do not elaborate on either toolchain (`constructor … has too many
  fields`), so the toolchain's own bound is 255. The refusal lives in lem's
  emitter (`lean_max_constructor_fields = 127`), an emitter change the move's
  charter reserves to lem-lean while its P4 asked for the lift; RESOLVED as KEEP
  in the move [AGENT 2026-10-26, within the operator's 2026-10-22 ruling, relayed
  by the orchestrator]. Proposed lem-lean follow-up, its own slice under a ruling:
  re-derive the bound to 255 with a message stating the 4.35.0 facts and move the
  two negative probes to 256.

## Upstream-uncertainty survey follow-ups (2026-10-20)

Record: [`docs/2026-10-20_upstream-uncertainty-survey-record.md`](docs/2026-10-20_upstream-uncertainty-survey-record.md)
(the uncertainty-marker inventory of the shared model and the 247 probes; corpus `tests/parity-probes/uncertainty/`,
not a gate). The items were queued behind the three deliveries to cerberus-caesium (Core quoting, `inner_arg_temps`,
the outcome protocol; [USER 2026-10-20]); all three have landed, so the queue is open; the slice shapes are the record's §3.

- **Anonymous struct/union members: refuse in the shared Lem** ([USER 2026-10-20]; record §2.1, slice 1; tray 60) —
  **DONE 2026-10-26** (branch `fix/anonymous-members-refusal`, contract D12, record
  `docs/2026-10-26_anonymous-members-refusal-record.md`): `desugar_struct_declaration`'s splice arm `error`s (the D11
  shape rather than `Desugar_NotYetSupported`, which the port's batch record renders unattributed — record §2), both
  engines by generation; `tests/coverage/struct/struct-008-anon-struct.c` retired with its baseline row, the
  union-initializer script's anonymous-union control retired, `scripts/check_anonymous_members_refusal.sh` in row 1.
  Still pending from it: the ci-sweep scoreboard rows `gcc-torture/breakdown/success/anon-1.c` (MATCH → both-crash)
  and `suite/desugaring/13-non_anonymous_empty_sdecltors.error.c` (CERB_REJECT → crash class; its first line is an
  anonymous member) move at the next deliberate re-record of `tests/ci_sweep/results/`. Follow-up OPTION
  (pre-merge review P2-1, 2026-10-27; not taken): a `Main.lean` batch-rendering slice carrying the desugar cause
  text in the `Error {msg: …}` record would let D12 and D11 become D9-style frontend refusals (exit 1, attributed
  on both engines) by changing only their one arm each from `error` to `E.fail`; the record's `msg` field is
  consumer-visible wire, so this goes with the outcome protocol's structural-outcome WP2 mover.
- **Compound assignment with a side-effecting left operand: refuse** ([USER 2026-10-20]; record §2.2, slice 2; tray 61) —
  **DONE 2026-10-29** (branch `fix/compound-assignment-refusal`, contract D13, record
  `docs/2026-10-29_compound-assignment-refusal-record.md`): translation.lem's `AilEcompoundAssign` arm (pristine :2505-2531,
  its TODO at :2506) `error`s when the syntactic walker `compound_assign_lhs_has_side_effect` finds a side effect anywhere
  inside `e1` — a pure `error` with the attributed text rather than the GNU `?:` arm's `record_error_at`, which the
  constant-expression mini-run discards (record §2.2) — both engines by generation;
  `scripts/check_compound_assignment_refusal.sh` in row 1; 0 baselined rows moved. Still pending from it: the ONE ci-sweep
  scoreboard row that moves at the next deliberate re-record of `tests/ci_sweep/results/`,
  `tests/gcc-torture/breakdown/success/990222-1.c` (`while ((*--ptr += 1) > '9') *ptr = '0';`), today
  (`torture_success.tsv:509`, verbatim; a false UB both engines agreed on):
  ```text
  torture_success	tests/gcc-torture/breakdown/success/990222-1.c	UB_MATCH	UB:UB035_unsequenced_race
  ```
  → both engines refuse. The December extension also changes the
  historical score for `pr58943.c` at the next re-record. See tray 61
  and the [consumer note](docs/2026-12-22_consumer-note-compound-assignment.md).
- **Program termination with the C library linked** (trays 24 and 25; the true-bug audit of 2026-11-04 ranked them
  second with an impact upgrade: every `FILE` write after the first newline was lost; [USER 2026-11-04] agreed the fix
  pass) — **DONE 2026-11-06** (branch `fix/stdio-exit-flush`, contract D15, record
  `docs/2026-11-05_stdio-exit-flush-record.md`): the SHARED driver routes the startup function's return through the
  library's `exit` with the library linked, the library's `exit` flushes every open stream after the handlers, each
  engine withholds the `printf` proxy from a libc-mode program (the library's own `printf`, ordered with the buffer),
  `vprintf` defined; a program-defined `exit` of the library's shape that returns is a loud kill (the pre-merge review's
  P2-1; `--nolibc` otherwise unchanged); `scripts/check_stdio_exit.sh` in row 1; the libc dumps and pins re-derived; two `tests/libc_exec`
  rows (034, 041) moved to gcc's lines, the libc-mode global layout moved (five `address-layout` register rows, nine
  PNVI litmus rows and the four immaculate zd-z28 rows re-recorded). Closed with it: the audit's stdio sibling (§4 item
  2, the K2 rows), its `vprintf` finding. Still open from it: a printf-format UB of a libc-mode program is located
  inside the library's `vfprintf` (`<unknown location>` on Lean: the N4 transport item is the remover); `perror`/
  `strerror` assert (the audit's K2 rows); the pristine lane's `address-layout` class is new (2026-11-06).
- **The three oracle half-mirrors (trays 10, 11, 13)** (the true-bug audit of 2026-11-04: the Lean engine answered right
  under ISO-fix register rows R1/R2/R3 while the fork's own OCaml oracle still crashed or corrupted; [USER 2026-11-04]
  agreed the fix pass under the standing bar) — **DONE 2026-11-07** (branch `fix/half-mirrors-oracle`, contract D18,
  record `docs/2026-11-07_half-mirrors-oracle-record.md`, witness `scripts/check_half_mirrors.sh`): the oracle's
  `decode.ml` carries the `\?` arm and an `escaped_char` mirroring `CerbDecode.escaped_char` (every byte 0..255
  round-trips through `snprintf`), `impl_mem.ml`'s `memcmp` counts on `Z`; R1/R2/R3 RETIRED, the immaculate pins now
  `MATCH`. Siblings found and left where they belong: universal character names (`\u00e9`, `\U0001F600`, in constants
  and strings) crash both engines identically in the decoder's catch-all like tray 63's multi-character and non-ASCII
  constants — the crash-to-refusal item below owns that site (one refusal arm covers all three shapes; UCNs need the
  execution character set, so a refusal is the answer, not an implementation); `'\0123'` is a four-digit octal read
  (83) where the grammar stops at three digits and gcc sees a multi-character constant (51; implementation-defined,
  tray 63's class); the shipped library's `strncmp`/`strncpy` read before honouring n = 0 (tray 30, with the `strncpy`
  sibling the audit added); `calloc` without the overflow check (tray 31); `memmove(NULL, b, 1)` differs from pristine
  through tray 20's rank fix (the base already answered UB046). Pinned as gap controls or declared rows in the witness.
- **The constant-expression predicates: address constants, `?:`, `_Generic`, string literals, the comma** (trays 09, 28,
  29; the true-bug audit's §4 items 7, 16, 17; [USER 2026-11-04] agreed the fix pass) — **DONE 2026-11-07** (branch
  `fix/address-constants`, contract D17, record `docs/2026-11-07_address-constants-record.md`): the SHARED desugarer
  predicates accept every form C17 6.6#3-#9 lists (`&arr[i].field` through the indirection arm, the decay of a static
  or member array, `"hello" + 1`, `?:` and `_Generic`, `(char *)&g + 4`, `_Generic` in the integer-constant contexts
  where the wildcard arm crashed) and reject the comma, `&local`, `*&g`, a pointer variable's value with the 6.7.9#4
  diagnostic; the accepted set is exactly upstream's plus those forms and nothing else (the pre-merge review's P1-1
  ruling, option (ii): `(int *)(long)&g`, the offsetof idiom through an integer cast, `&g ? 3 : 4` and `_Generic` over
  `(long)&g` keep upstream's UB055 / rejection; `(long)ga` upstream's acceptance); both engines by generation;
  `scripts/check_address_constants.sh` in row 1 (244 programs); 09 is the filing with 28 and 29 merged into it. Moved: 8 corpus rejections now run at gcc's values — the ci-sweep scoreboard
  rows `torture_success.tsv` `921019-1.c`, `980223.c`, `pr53084.c` and `torture_fail.tsv` `desugaring/const-addr-expr-1.c`
  (`CERB_REJECT` today) change class at the next deliberate re-record of `tests/ci_sweep/results/` —, one `diagnostic-
  text` register row (`ci/0268`, `int x = &1;`: the desugarer's constraint before the typing's). Still open from it:
  the judgement areas kept as upstream (a compound literal's address `&(int){3}`, 6.5.2.5#5; the value of a string
  literal element `"hello"[1]`; a `const` object's value; `(int)&g` accepted as upstream does where gcc says not
  computable at load time) — filed as the report's open questions; an unevaluated `?:` branch or an unselected
  `_Generic` association that is not itself a constant expression is rejected, the comma there included (6.6#3's own
  exception, review P2-2: upstream's rejection kept — selecting the association at desugar time would re-implement the
  typing's selection); the `_Generic` arm of `is_integer_constant_expression` is the fork's reading of 6.5.1.1#3 (6.6#6
  does not name generic selections; upstream's TODO crash is what it replaced; review P3-3c); upstream's residuals
  through the arithmetic predicate's retained `&` arm (review P3-1: `(long)&g - (long)&ga[0]` runs, `&g + (int)&g` is
  UB024, gcc rejects both) and its UB055 path for a non-arithmetic cast operand (review P3-2: `(int *)(double)3`,
  `(int *)(long)(int *)g`, `(long)&g + g`, where gcc gives a constraint) — the caller's bullet-4 tail and the cast arm's
  integer test, a TODO of upstream's; an ill-typed decay-shaped initializer reports the typing's error at desugaring
  (`gs.nope`; review P3-5: the `ci/0268` diagnostic class); `tests/csmith_findings/oracle/init_addr_const.c` (a 2-D
  array of structs with a braced initializer) now reaches draft 08's `Translation called on Ail program with an
  invalid node` instead of the over-strict rejection that used to stop it earlier — draft 08's class (pristine crashes
  on it without the formerly rejected line), not gated: draft 08 is the remover and this program its reproducer
  (review P3-4); the GNU `?:` item below: the initializer context now rejects it cleanly, the
  enumerator/case/array/_Static_assert contexts still crash (the witness's gap row).
- **The formatter's refusals and fixes** (trays 26 and 16; the true-bug audit of 2026-11-04 rows 16, 26, 27 and §4
  items 1, 3, 10; [USER 2026-11-04] agreed the fix pass under the standing bar) — **DONE 2026-11-07** (branch
  `fix/printf-refusals`, contract D16, record `docs/2026-11-07_printf-refusals-record.md`): the SHARED `formatted.lem`
  parses the full 7.21.6.1#7-#8 syntax and REFUSES, with one attributed text per class, every floating conversion
  other than `%f`/`%lf` and the `L` modifier (a false `Invalid_format` UB before; new tray 68), `%n`, `%ls`, `%lc`
  (crashes before) and a `*` argument without a constant value; FIXED: the `*` field width/precision from an `int`
  argument (7.21.6.1#5; tray 26 — implemented, not refused), the `j`/`z`/`t` expected types normalised through the
  alias table (`%jd` of an `intmax_t` was a false UB153b; new tray 69; the audit's §4 item 3), `snprintf`'s would-be
  length, `n = 0` formatting and the UB verdict passed through (tray 16), the `0` flag after the sign/base and `#`'s
  point on `%f` (new tray 70, found by the vicinity probe), a non-`l` modifier with `%s` as UB158;
  `scripts/check_printf_refusals.sh` in row 1 (161 programs); the libc Core text untouched; `tests/libc_exec` 026/027/028
  moved to gcc's values (`shared-model-fix` register rows); `tests/coverage/fmt` fmt-014/015 re-recorded CERB_SKIP (the
  refusal class move), fmt-043 MATCH, fmt-003/005/010/020/022 at gcc's text; `tests/immaculate` ts-fmt-star-width/
  -precision re-recorded to the values; 13 pristine-lane register rows; no ci-sweep scoreboard row moved. Closed with it: the audit's §4 items 1, 3
  and 10; the crash-to-refusal item's arm (5) below. Left as filed: tray 27 (the strict `%x`-of-`int` reading, pinned
  as a UB row of the witness). Still open from it:
  - **Implement the floating conversions `%e %E %g %G %a %A %F` and the `L` modifier** (size M: the e/E/g/G forms
    over the existing `format_string_of_float` path — OCaml's `Printf` on the oracle, a `CerbFloat` mirror on the Lean
    side with the pp-test's zero-discrepancy pin; a/A the hexadecimal form; `L` needs a `long double` argument model,
    today `sizeof(long double) == 8`, D6) — until then each is the D16 refusal.
  - **`%n`, `%ls`, `%lc`** (size S each: `%n` stores the count through the pointer argument; the wide forms need
    `wcrtomb`'s single-byte reading) — the D16 refusals.
  - **`%f` of `-0.0` prints `0.000000` on both engines** (gcc `-0.000000`) — FILED as upstream-tray report 71
    (2026-11-07, the pre-merge review's P3-5): `translation.lem`'s `AilEunary Minus` arm elaborates a floating negation
    as `0.0 - e`, so a zero negates to `+0.0` (`z * -1.0` keeps the sign, `0.0 - z` is correctly `+0.0`); a
    translation-layer slice with its own witness fixes it (one arm; `tests/coverage/fmt/fmt-005-f-negative-zero.c`
    carries the shape). Not this slice's mechanism.
  - The space flag on an unsigned conversion (`% u` prints ` 5`; gcc `5`) and the padded `%5%` are upstream's readings of
    questionable/invalid input, kept and pinned (tray 70's related findings); `%*%` is a declared refusal (the review's
    P2-1); the `%s`-of-a-non-pointer crash (UB input) is tolerated, unchanged.
  - **`%d` of an unspecified value prints `[UNSPEC]` inside a `Defined` verdict** (upstream's placeholder in `convert`'s
    `aux`; UB input when the object's address is never taken, 6.3.2.1#2): kept as upstream's convention, but it sits
    beside the `*` refusal that declines to guess a width (the review's P3-1 names the asymmetry) — a candidate for a
    declared refusal in a later crash-to-refusal round.
- **The macro integer types' conversion rank** (tray 20; the survey's cluster K, which the survey marked CORRECT having
  probed only compatibility and `_Generic`; rediscovered by cerberus-caesium's filing 05 at a blocked libxml2
  refinement; [USER 2026-11-04] approved the fork fix) — **DONE 2026-11-04** (branch `fix/macro-type-ranks`, contract
  D14, record `docs/2026-11-04_macro-type-ranks-record.md`): `lt_integer_rank`/`eq_integer_rank` normalise their
  operands through the implementation's alias table outside CHERI, the two `long long` rows, the loud catch-all; both
  engines by generation; `scripts/check_macro_type_ranks.sh` in row 1; the libc Core and its pins re-derived; two
  `tests/libc_exec` rows moved to gcc's values (015, 016) and two `shared-model-fix` rows registered; the N4 witness
  moved to `042-strlen-unterminated-loc.c`. Still open from it, filed in tray 20's related findings, not fixed
  (upstream's deliberate NON-STD typing arms; the consumer's RefinedC parity): `size_t`/`intptr_t` against `long
  long`/`unsigned long` are TYPED `size_t`/`intptr_t` (gcc: `unsigned long long`/`unsigned long`; values equal), and
  `intptr_t` against an unsigned 64-bit partner is a false `UB036_exceptional_condition` (`intptr_t a = 5; unsigned
  long b = 2^64-6; a + b`; gcc defined) — the slice that retires those arms (or refuses them) is a typing change with
  a consumer note. A negative value stored into a `wchar_t` object is tray 62's crash (the crash-to-refusal item
  above, arm (1)); `tests/parity-probes/uncertainty/E-wchar_t/wt-06` answered gcc's 14 from 2026-11-04 to 2026-11-14
  (`wchar_t` promoted to `int`) and answers upstream's 4 again since the correction (the entry at the top). Instrument note: an exhaustive-mode run of `tests/libc_exec/015` exceeds 60 s on both oracles.
- **GNU `?:` in a constant-expression position loses its refusal** (found by the slice above, 2026-10-29; tray 61's
  related note; upstream's arm, not fixed here): the `AilEcond e1 Nothing e3` arm refuses through `E.record_error_at`,
  and the constant-expression mini-run (`mini_pipeline.lem:157`, plain `runStateM`) discards the recorded error and
  executes the `skip` placeholder — `enum { E = 3 ?: 4 }`, `case (3 ?: 4):`, `_Static_assert((3 ?: 4) == 3, "")` and
  `int b[(3 ?: 4)]` die with an unrelated `internal error` on both engines (a crash, never a wrong answer). Options: turn
  that arm's `record_error_at` into a pure `error` with the same text (the D13 mechanism; one arm, a manifest re-pin), or
  make the mini-run use `runStateM_errors`; either is a small slice. Upstream is told in tray 61.
- **`_Bool` from a fractional floating value** (record §2.3; tray 15) — **DONE 2026-10-21** by the backport of upstream
  `3230aa494` as checkpoint I0b of the inner_arg_temps arc ([USER 2026-10-21] ruling A in
  `docs/2026-10-21_codex-charter-inner-arg-temps.md`; record `docs/2026-10-21_inner-arg-temps-i0b-record.md`; mainline
  commit `1e7df2ac2`, closed by `9756f6a60`): `conv_arith`'s `_Bool` arm tests the floating value (`loaded_ivfromfloat`),
  with upstream's CI witness `tests/ci/0343-subzero-floating-to-_Bool.c` adopted. Re-measured 2026-10-29 on both engines:
  `_Bool b = 0.5; _Bool c = -0.25; return b*10 + c;` answers `Specified(11)` (§6.3.1.2#1), where the survey measured 0.
  No refusal was needed; no gated row moved.
- **Crashes on valid C become declared refusals** ([USER 2026-10-20]: a crash is an unspecified stop, a refusal a
  specified one; the conversion changes no accepted program's answer; record §2.5, §2.7-§2.9, slice 3). Five arms (arm 4 retired by the merge-base bump):
  (1) `wchar_t` with a negative value (`bytes_of_int` assertion from the unsigned-range/signed-alias contradiction at
  impl_mem.ml:2449/:2479 vs ocaml_implementation.ml:167; tray 62); (2) statement expressions whose block contains an
  assignment/`++`/`if` (`break_at_sseq, Cbound`, failure register row 183); (3) multi-character and UTF-8 character
  constants and — found 2026-11-07 by the half-mirrors slice, the same catch-all — universal character names `\u`/`\U`
  in constants and string literals, and — found by that slice's pre-merge review (F3) — a backslash or a non-ASCII byte
  in a program argument (`driver.lem:1792` `prepare_main_args` stores every `argv` byte through the decoder with no
  `escaped_char`; both engines crash identically, gcc 92 for `'a\\b'`; the store needs the right inverse the formatted
  store got, a Lem edit) (`decode_character_constant`, decode.ml:218; tray 63); (4) `NULL + 0` (impl_mem.ml:2277 `failwith`,
  mirror `CerbMem.lean:1975`; tray 04) — **RETIRED 2026-10-30: upstream's fix `f4a3a3d54` (the pure
  `array_shift_ptrval` returns `UB046_array_pointer_outside` on a null pointer) is carried by the stage-1
  merge-base, mirrored by seam S2; both engines agree on `tests/minimal/097`, `tests/ci/0120`/`0121`,
  `ts-fmt-s-null` (bump record §4)**; (5) the `printf` `%.*d`
  (negative precision, tray 26) and `%n` arms (formatted.lem:453/:726) — **DONE 2026-11-07** (fix/printf-refusals,
  contract D16: the `*` forms are IMPLEMENTED, `%n`/`%ls`/`%lc` are attributed refusals; the entry above). Each of
  the others becomes an attributed refusal in both engines with a witness; 0 gated rows move. A sixth arm, found by the compound-assignment slice's pre-merge reviewer
  on the mainline `b4a48f635` (2026-10-29, review P-incidental; pre-existing, both engines, not touched by that slice):
  a fully braced initializer of a struct containing an array of structs — `struct T { int b; }; struct S { struct T
  a[2]; }; struct S s = {{{1},{2}}};` — dies before elaboration with `internal error: Translation called on Ail program
  with an invalid node` (oracle exit 125; Lean the same PANIC, exit 134), valid C17 6.7.9#17-20 (gcc 12); a crash, so
  tolerated, but a declared refusal is the valid refinement; no tray draft yet.
- **Float profile documentation, no code** ([USER 2026-10-20]; record §2.4; tray 32). SUPPORTED.md and CONTRACT D6
  state `sizeof(float) == sizeof(double) == sizeof(long double) == 8`, all binary64, `_Alignof(long double) == 8`;
  tray 32 gains the `float.h` contradiction (`FLT_MANT_DIG 24` / `LDBL_MANT_DIG 64` against 53-bit values,
  `FLT_EPSILON` absent). The shipped `runtime/libc/include/float.h` is NOT edited.
- **Row-183 witness and the census correction** (record §2.8). `scripts/failure_reach_register.txt` row 183
  (`break_at_sseq, Cbound`, reach UNKNOWN) gets the six C witnesses of `tests/parity-probes/uncertainty/P-statement-expressions/`;
  `docs/2026-10-04_real-c-reach-census.md` (M1) is corrected from "statement expressions are supported" to "supported
  unless the block contains an assignment, `++` or `if` statement".

- **Cerberus merge-base bump b9aeedcb4 (2026-08-13) → upstream/master, staged.** Scoped
  2026-10-20 (`docs/2026-10-20_merge-base-bump-scoping-record.md`: 46 upstream commits, 34
  conflicting files; [USER 2026-10-20] staged it after the cerberus-caesium deliveries).
  **Stage 1 DONE 2026-10-30** on branch `arc/merge-base-bump` (charter
  `docs/2026-10-29_worker-charter-merge-base-bump-stage1.md`, record
  `docs/2026-10-29_merge-base-bump-stage1-record.md`): a true merge of the 25 commits to
  `c3ff8c53f` (2026-09-30; [USER 2026-10-29] Q1/Q5), the fork's supply/top/reader threading
  re-threaded onto upstream's elaboration environment (seams S1–S8), kernel replay and censuses
  green, every moved baseline row dispositioned (§4), the fork-drift manifest re-derived on the
  new base and the pristine instrument rebuilt (§5), ISO-fix register R6/R7 retired, trays
  01/04/15/33 closed as carried by the base. The landing (ff-only onto `mdd/cerberus-lean`, then
  the container's `deps/cerberus-upstream` + `scripts/env.sh` to `c3ff8c53f`) is the operator's.
  **Stage 2 QUEUED** (to the upstream tip, ~15–19 worker-days + audit; scoping §3/§10, Q3/Q4/Q6/Q8
  open): `Config` as the run-parameter carrier and the `tagDefs`-reader retirement; the CN parser
  split; `Core.file.calling_convention0` → `callconv`; the `.error.c` → `.undef.c` renames
  (0676e9fca); the two stage-1 fork-ahead deltas leave — the TWO lines of 736690a65 carried ahead (the
  `mini_pipeline.lem` tag map and `ocaml_implementation.ml`'s alignof union arm, tray 67; with them
  `CerbMem.offsetofIval`'s two-map call and the workers' dead `ambient` parameter retire) when 736690a65 is in the base, and the `formatted.lem`
  `store_chars_in_array` restatement if lem-lean's `let … in function` rendering (lem-lean TODO 59)
  lands first; the `CerbStopSites` cites still at `b9aeedcb4` re-checked against the moved text;
  the pristine-difference register's remaining tray-37/44/47 rows re-examined on the tip.

## Semantics-audit repairs (2026-09-11) — RESOLVED findings and the rows they leave

Record `docs/2026-09-11_semantics-audit-repairs-record.md`; charter
`docs/2026-09-11_codex-charter-semantics-audit-repairs.md` (§6–§8 carry the
resumption rulings and errata). Branch `arc/semantics-audit-repairs`.

- ~~**Finding 4 — C floating literals not correctly rounded**~~ — RESOLVED (D1,
  `c807ce603`): `CerbFloat.of_string` parses to an exact rational and rounds ONCE
  in `Nat` to binary64 (`roundToBinary64Bits`, `Float.ofBits`; no `Float`
  arithmetic before assembly); battery `tests/float/081–105` + unit exe
  `float-literal-test` (42 bit-pattern pins). The oracle's own defect — OCaml's
  `caml_float_of_hex` double-rounds a >53-bit mantissa to a subnormal — is
  ISO-fix register **R5** (D1b, `146179d24`; VALIDATION §2; immaculate pin
  `r5-hex-subnormal-double-rounding` DIFF; trays `40`, `ocaml/01`).
- ~~**Finding 3 — raw bytes ≥ 0x80 in string literals / character constants
  broke the Cabs JSON bridge**~~ — RESOLVED (D2, `a43abba65`): `json_of_bytes`
  at the three byte sites of `cabs_json.ml`, fail-closed `getByteStr` importer
  (code point ≥ 256 = a carrier violation, an `Except` error), bridge probe
  `scripts/test_cabs_bytes_probe.py` in `test_parse.sh`; pins
  `tests/minimal/107–111`, `tests/immaculate/nolibc/f3-*`. RESIDUAL (VALIDATION
  §3(b) row, 2026-09-15): TEXT fields (`EDecl_magic` text, attribute-argument
  strings — whole strings, `c_parser.mly:1771-1775`) still copy raw bytes, so a
  non-UTF-8 byte in SOURCE TEXT makes the bridge REFUSE loudly where the oracle
  proceeds. Mover: a text-field encoder decision in a separate slice.
- **Finding 5 + draft 38 — cross-TU struct-value compatibility** — PARTLY REVERTED
  2026-10-03 (branch `fix/mirror-upstream-d38-alignas`, record
  `docs/2026-10-03_mirror-upstream-d38-alignas-record.md`; [USER 2026-10-03] ruled the general
  rule: no innovation relative to Cerberus-upstream unless something is very obviously a bug;
  otherwise fall back to loudly rejecting, as unsupported or matching upstream; cerberus-sl
  confirmed it does not rely on cross-TU `PEmemberof`). KEPT from D3 (`dbe633ec5` + `83dc6ba00`):
  `ctype_aux.lem` array arm `(n1_opt, n2_opt)` (draft 39), unit exe `are-compatible-test`, corpus
  `tests/multi_tu_tray/` (LADDER Tier A row 6b). REVERTED: the `PEmemberof(struct)`
  `are_compatible` consult; `core_eval.lem` again carries upstream's exact-tag guard (byte-equal to
  upstream at :940-958; fork-drift `core_eval.ml` row removed). Every cross-TU struct value
  returned and member-selected is rejected loudly (`ill-formed program: … mismatched tags`), as
  on pristine. Draft 38 stays an upstream report; fork status updated there.
- ~~**Union twin**~~ — DROPPED 2026-10-03 (next-phase plan P2d-1 dropped under the same
  [USER 2026-10-03] ruling): with the struct consult reverted, the union arm's exact-tag
  identity (`core_eval.lem` `PEmemberof(union)`, `core_aux.lem:204-208`) already mirrors
  upstream. No work.
- **Failure-text symbol projection** — IMPLEMENTED for LADDER Tier A row 6b ONLY
  (`observations.py --projection failure-class`; `test_multi_tu.sh
  --failure-class-projection`; charter §8 item 2): `Symbol(<digits>, ` → `Symbol(_, `
  in Error/Undefined payloads, nothing else; plant-tested. Every other lane row
  keeps `full`; any wider use is a separate operator decision (the general
  projection was parked at the 2026-09-11 landing).
- **Argument-path compatibility — OBSERVED MODELLING LIMIT** (charter §8 item 1):
  in the default switch set a by-value struct argument crosses the TU boundary as
  a pointer to a caller temporary (`core_run.lem:962-970`) and no compatibility is
  consulted (`arr-1-2-arg`, even `{int a}` vs `{int b}`, → `Specified(7)` on every
  engine); under `--switches=inner_arg_temps` the store-side consult rejects with an
  uncaught `Failure` (exit 125), not a diagnostic. Pinned as behaviour
  (`tests/multi_tu_tray/arr-*-arg`); the upstream question rides in draft 39.
- **FAM vs sized array** — `struct S {int n; int a[];}` vs `{int n; int a[2];}` is
  INCOMPATIBLE on all three engines (member COUNT; the FAM lives outside the member
  list); gcc runs it. Draft 41 (question); no change.
- **Unary minus on a floating zero** — `-x` elaborates as `0.0 - x`
  (`translation.lem:1530-1551`), so `-(+0.0)` is `+0` where IEEE/Annex F give `-0`;
  both fork engines and upstream agree. Draft 42 (question); no port change.
- **Doc residuals outside the slice's fence** (for the orchestrator):
  `docs/2026-09-05_observation-contract.md`'s comparison matrix lacks a row for row
  6b's labelled projection; `docs/upstream-tray/README.md` §4's triage table stops
  before draft 36; `scripts/test_immaculate.sh`'s header comment (`:22-27`) lists
  R1–R3 only (its OK message line names R5 since 2026-09-15); VALIDATION §2's R4
  paragraph says "today the markers are `CerbDecode.lean` R1/R2" (R5's marker is in
  `CerbFloat.lean`).

- **Pre-merge audit follow-ups (2026-09-15, `docs/2026-09-15_semantics-audit-repairs-premerge-audit.md`; F1/F2/F4/F5 fixed at landing):**
  (a) F3 — WON'T FIX (mirror upstream), 2026-10-03: [USER 2026-10-03] agreed to keep only the
  completeness check and mirror upstream on alignment compatibility (Cerberus TODO cases are not
  resolved unless the answer is extremely obvious). `are_compatible_aux` keeps upstream's
  `(*TODO alignment*)` placeholders. The member-alignment comparison written on the record branch
  `fix/alignas-p2d3` (`cf4af48f8`, and the refusal variant `b1c7831e4`) stays a record and is not
  merged. With draft 38's consult reverted (same date), the gap is no longer observable through
  `PEmemberof`: every cross-TU struct value is rejected by tag. It remains reachable only through the
  store-side consult (`memValueFromValue`). History:
  F3 — `Ctype_aux.are_compatible_aux` ignores member ALIGNMENT specifiers
  (`ctype_aux.lem:141` `(*TODO alignment*)`); C11 §6.2.7#1 requires equivalent
  alignment specifiers on corresponding members. Pre-existing upstream gap, newly
  observable through the `PEmemberof` consult (`_Alignas(16) int x` vs `int x`:
  fork/Lean 7, upstream rejects by tag, gcc 7; no wrong read inside Cerberus).
  Tray candidate (noted in draft 39's related observations); a shared-model fix is
  the same class as the array-bound typo and needs the same operator sign-off.
  (b) F6 — latent, C-unreachable seam divergences in `CerbFloat.of_string`: the
  trailing-suffix strip runs before the `0x` check (a hex FLOAT literal always
  carries a `p` exponent, so `0x1f`-shaped text cannot reach it from C); OCaml's
  `float_of_string` also accepts `_` separators and `inf`/`nan` spellings the seam
  panics on (never produced by the C lexer). Documentary; tighten if the CoreParser
  path ever feeds such text.
  (c) The pristine lane's reviewed-diagnostic pins hash the FULL fork stderr,
  including OCaml backtrace line numbers of generated files, so any `.lem` body
  growth moves them (the `minimal/097` re-pin at landing, record "Orchestrator
  external review"). Question for the lane: normalise `line N, characters A-B`
  in backtrace frames before hashing, keeping the message text exact.
  (d) Hand-maintained counts in `scripts/LADDER.md` / `VALIDATION.md` §5 go stale
  with every corpus addition (audit F1/F4): consider deriving them from the
  baseline files at release time.

## Fuel-parameter arc — C2 follow-ups (record `docs/2026-09-04_fuel-parameter-C2-record.md` §9)

- **Translation expression/statement measures (2026-10-18).** The four
  structural helpers are MEASURED; `translate_expression` and `translate_stmt`
  retain AMBIENT fuel outside the gate's drive dependency closure. A future
  joint measure needs to account for logical-operator desugaring and the
  statement-expression callback's use of its translator. No sufficiency
  theorem is currently claimed for these two. Their zero arms directly
  refuse through opaque `failwithI`, including plain `runStateM` callers; see
  `docs/2026-10-18_translation-fuel-record.md` and the consumer note.
- **Constant-expression mini-run execution fuel (2026-10-19).** Exhaustion
  inside the mini-run reaches `mini_pipeline.lem:216`'s generic `error`
  arm (`TODO error: the driver found less/more than one active execution`)
  and is classified LEAN_CRASH rather than FUEL. This pre-existing execution
  failure is separate from the translation zero-arm fix; give it an
  attributed fuel refusal in a later slice. See
  `docs/2026-10-19_translation-fuel-premerge-audit.md`.
- ~~**Point-free `function` tails (6 PENDING rows; lem-lean TODO 17)**~~ —
  RESOLVED at C3 (2026-09-05, `docs/2026-09-05_fuel-parameter-C3-record.md`):
  lem d4ba548 hoists the scrutinee as `lemTail`; the six declares + proofs
  landed (`AilTypesAux_lemMeasureProofs`, `Core_reduction_lemMeasureProofs`),
  register 21 → 15. Residual: none of the six (the mutual blocks' measures are
  the derived sizes of the whole walked structure, proved sufficient).
- ~~**Compatibility trio (three pending workers)**~~ — RESOLVED 2026-09-10
  (are-compatible-assumed-set slice, `docs/2026-09-10_are-compatible-assumed-set-record.md`;
  [USER 2026-09-10] ruled for the lem BODY change): `are_compatible_aux` threads a
  path-local assumed-compatible list of tag pairs (C11 §6.2.7#1's device for
  recursive types), the block is total, and the three workers are MEASURED WITHOUT
  a hypothesis (`lean_frontend/CerbCtypeMeasure.lean`, proofs in
  `Ctype_aux_lemMeasureProofs.lean`). Register 5 → 2 (`many`/`many1` only). The
  fork's OCaml oracle changes identically (fork-drift `[expected-semantic]`
  `ctype_aux.ml` pin moved; upstream-tray draft 37 carries the patch, now with a
  "Fork status" section). Residual: the reproducer now exposes the NEXT cross-TU
  limitation — `core_eval.lem:946` `PEmemberof(struct)` exact-tag identity on a
  struct value that crossed the TU boundary (both fork engines: `ill-formed
  program … mismatched tags`, agreeing up to symbol numbering; upstream still
  rc=124) — tray draft 38 (`docs/upstream-tray/38-…tag-identity.md`); its fix is a
  separate shared-model change (operator decision, same class as this one). Taken at D3
  (2026-09-15), REVERTED 2026-10-03 (mirror-upstream ruling; see "Finding 5 + draft 38" above):
  this residual is again the fork's behaviour, by decision.
- ~~**`to_pure`/`to_pures`**~~ and ~~**`hack`**~~ — RESOLVED at the fuel-pending
  close-out (2026-09-08, `docs/2026-09-08_fuel-pending-closeout-record.md`, option C
  of the reachability census): MEASURED under the arena SHAPE hypothesis
  (`CerbCoreShape.IsValuePexpr` / `IsPureExpr` / `AllPureExprs`; one hop at
  `finalize`/`driver_globals` by `prepare_exit`, driver.lem:1309-1316 — the census's
  Q4 cite corrected in the record §2.1). The hypotheses are cited invariants, not
  theorems: a theorem about `drive`'s final state discharges them from
  `prepare_exit`'s definition (consumer-side; not done). Register 8 → 5.
- ~~**`many`/`many1`**~~ — RESOLVED 2026-09-15 (parser-progress-measure slice,
  `docs/2026-09-11_parser-progress-measure-record.md`; [USER 2026-09-11] ruled for
  the shared lem BODY change, approving D3): `many`/`many1` are restated as
  input-indexed recursion — two mutually recursive RUN functions `many_run`/`many1_run`
  on the input (monadic_parsing.lem:119-132), extensionally the same parsers on every
  input for every `p` (D1 argument; kernel theorems relating the old and new workers,
  `test/Unit/ManyRestatementTest.lean`) — and the two workers are MEASURED under the
  progress hypothesis `CerbParserProgress.Consumes p` (measures `2 * List.length cs + 2` /
  `+ 1`; proofs `Monadic_parsing_lemMeasureProofs.lean`), discharged as a THEOREM at
  every printf call site (`CerbParserProgress.callSites_consume`). Register 2 → 0:
  `scripts/fuel_forms_pending.txt` is EMPTY (header-only); the printf parser family
  lost its ambient `[LemFuel]`; upstream-tray draft 43 carries the restatement as a
  proposal. The close-out record's "what remains" pointer for this pair is closed here.
  Residual: none (the fuel-pending register is closed; a new reachable ambient worker
  is RED by the gate).
- **Fuel-forms instrument repair** — P0 checked the exact worker/argument
  correspondence and zero-case shapes; its decoy plants now reject. Keep
  general propagation and completion proofs distinct from this instrument.
- **Fuel propagation/monotonicity for the 13 zero-case rows (Lem TODO 13)** —
  `arc/nd-fuel-stability` supplies completed-observation stability for the
  three CerbND runners and `nd_bind`/`liftND`/`liftAction`, with fixed operands
  and independently quantified worker/observer budgets (record
  `docs/2026-09-08_nd-fuel-stability-record.md`; full A+B green,
  adversarial audit PASS with its documentation finding resolved,
  external review pending; audit
  `docs/2026-09-09_nd-fuel-stability-adversarial-audit.md`).
  The other seven rows retain their obligations: `eval_pexpr_aux2`,
  `eval_pexpr_aux_broken` (outside the drive cone), `full_eval_pexpr`,
  `print_eval_conv_aux`, `drive_nonmemory_steps_aux2`, `driver2`, and
  `load_character_array_aux`. Increasing ambient fuel captured in callees
  needs separate composition proofs. The fuel-forms classifier still means
  kill-at-zero only; it does not certify stability or general propagation.
- **The defacto memory model is unreachable from `drive` (F-C2-4)** — 12
  fuel'd rows (9 measured) are dead code for the exec pipeline; decide
  whether they leave the exec-cone module lists (D-C2-7). S.

## Pure-failure correspondence — PARKED design, its tripwire (2026-09-08)

- **The F1 twin design is PARKED** (`docs/2026-09-07_pure-failure-correspondence-design.md`;
  the census `docs/2026-09-07_pure-failure-reachability-census.md` found 0
  DISCARDABLE among the 231 pure exec-closure sites; [USER 2026-09-07] chose option C).
  Its TRIPWIRE is the failure-reach register gate (`scripts/check_failure_reach.sh`,
  `scripts/failure_reach_register.txt`, run by `test_unit.sh` in Tier A row 1): flip
  conditions = a DISCARDABLE site that is REACHABLE (the gate's DISCARDABLE verdict on
  a generated dead let-binding, or the lem probe suite
  `tests/failure-probes/discarded_failures.lem`), a REACHABLE step-level site where the
  oracle SUCCEEDS (today 0 — the 36 one-sided rows are all `CerbFS`), growth of the
  well-typed-UB-free reachable set beyond 4, or an operator ruling for the logical
  property. The 17 UNKNOWN rows of the register (cross-TU compatibility ×4,
  sequential-fragment progress ×8, memory well-formedness ×4, one Eunseq shape) move
  only by a witness or an invariant, through `--emit`/`--reseal` in a commit. S per row.

## Risk-map baseline audit follow-ups (record `docs/2026-09-07_risk-map-baseline.md`, 2026-09-07)

All six surfaces MOVED-WITH-RULING, no MOVED-UNRULED. Documentary and
hygiene items the audit confirmed (each re-verified by the orchestrator):

- **R3 has no `-- ISO-fix register R3` code marker in `CerbMem.lean`** (audit
  §4; VALIDATION §2 already acknowledges it) — the existing C-Z4 item "R3
  marker + register/marker bijection gate" closes it; no new task.
- **`scripts/fuel_hypotheses.txt:43-46` and `CerbTagsWf.lean:19-40` state
  "Acyclic holds for every program the frontend ACCEPTS CORRECTLY" as a
  guarantee** (audit §3) — it is a CONJECTURE about the frontend with a known
  counterexample (F-A2), not a theorem; restate both as "conjectured frontend
  invariant; consumers discharge `Acyclic` at their entry (cerberus-sl
  does, FUEL.md)". Docs/comment only.
- **`CerbGlobal.lean:17` header comment "every read already returned these
  values"** is overbroad (audit §3; erratum in the cerbglobal record):
  `backend_name` moved `"cerberus-lean"` → `"Driver"` (mirror of `main.ml:124`).
  Fix the comment; state the non-Cn/non-Bmc argument as the execution-
  equivalence reason. Hand-written seam comment → rides the next seam slice.
- **Stale counts in comments/tables** (audit §5): ~~`lean_frontend/test/Unit/TotalityProofTest.lean:21`
  "(64 at C1; 22 at C4)" is fine as history but the caller comment the
  audit read should say the CURRENT ambient pin count (22)~~ — DONE 2026-09-15
  (parser-progress-measure D3: the header carries the history through 14 and states
  "CURRENT count: 14");
  `scripts/unsafebaseio_allowlist.txt:41` "66 -> 37 PIN" describes a later
  checkpoint (the tooling-inclusive count is 38: B 61 − 29 + 5 + 1, audit §4);
  `scripts/LADDER.md` Tier B row 9 cites a 90-case timing where the lane
  now reports `91/91`. Comment/table fixes; ride the next instrument slice.
- **`2026-09-06_csmith-sweep-post-p0.md` "12 TIMEOUT rows"** → 9 data rows
  (erratum appended to that record).
- Open obligations the audit lists as residual, all already carried: fuel
  monotonicity/propagation (lem TODO 13), native/logical correspondence
  (frontend digest only since D-S; F7 — `beqMemValueSafe`'s obligation CLOSED 2026-09-19: `BEq MemValue`
  is the structural `beqMemValue`, seam-hygiene H3), the pure-failure correspondence design
  (master plan step 2), C-P1 timing, consumer proof-check at the current
  pin (their step 6). Repeat risk map = master plan step 7.

## Fuel-parameter arc — C3 follow-ups (record `docs/2026-09-05_fuel-parameter-C3-record.md` §7–§8)

- **Eager `get_ctx` measure cost — resolved in the fuel-measure-cost worktree;
  remaining performance bar re-scoped.** The operator's standing price
  [USER 2026-09-05]: the cost is accepted so long as it is truly under 10% CPU,
  and changing the trust surface is a high bar. The full 1,669-row before/after
  CPU instrument and pre-arc comparison are recorded in
  [the fuel-measure-cost record](docs/2026-09-07_fuel-measure-cost-record.md).
  Code `6ce040f06` replaces the full arena-size traversal with a proved
  conservative context-call bound; the obligation shape and trust cone stay.
  Landed 2026-09-08 (orchestrator review F1) as the NAMED structural
  definition `CerbCoreMeasure.getCtxBound` in the seam
  `lean_frontend/CerbCoreMeasure.lean`; the Lean `macro` D3 used to pass lem's
  FM-free validator is deleted and `CerbTagsWf.lean` is back to its mainline
  text (record, "Landing improvements").
  On 369/371, visible measure cost falls from about 45%/39% to 4.3%/4.6%;
  paired total CPU overhead versus pre-arc is 7.50%/7.29%.
  D4's 287-row paired table has one ratio exception, `sia_csmith_078.c`:
  +30.77% initially, +13.80% with all six runs retained, +5.14% in the fixed
  four follow-ups. The CPU spike is unreproduced; its exact cause is unresolved.
  `sa_csmith_419.c` remains TIMEOUT at 15 seconds (completed mean 15.62 s,
  pre-arc 14.50 s). The all-program property is not certified. Broader measure
  scope, a Lem fuel-scheme change, representation work or a revision bisect
  remain operator decisions; none is implemented here.

## Fuel-parameter arc — C4 follow-ups (record `docs/2026-09-05_fuel-parameter-C4-record.md` §7–§8)

- **The dead `[LemFuel]` binders of the layout oracle's callers (work-list
  item 2, second half).** The five layout wrappers, `reconstructValue` and
  `memValueToBytes` are fuel-free since C4, but the ~20 `CerbMem` functions
  that took `[LemFuel]` only to reach them (`sizeofIval`, `alignofIval`,
  `offsetofIval`, `loadM`, `storeM`, `arrayShiftPtrval`, … — `grep -c
  '\[LemFuel\]' lean_frontend/CerbMem.lean` = 23) still carry the binder,
  and mem.lem's `declare {lean} fuel_consumer val` rows (allocate_object,
  load, store, ne_ptrval, …) make their generated callers carry it too.
  Removing them is a Lean-only cascade (the declares are Lean-target lines;
  OCaml byte-identical by construction) that touches many generated heads —
  its own slice, with the generated-tree diff enumerated in a manifest for
  cerberus-sl. Until then the binders are dead (nothing reads the
  ambient fuel below them). S.
- ~~**F-C4-1**~~ — RESOLVED 2026-09-10 by the lem body change (assumed-compatible list;
  see the C2 block's compatibility-trio entry and `docs/2026-09-10_are-compatible-assumed-set-record.md`).
  History: **F-C4-1 — `Ctype_aux.are_compatible_aux` recurses through pointers and
  function types (STD §6.2.7#1 structural compatibility): a cross-TU pair of
  same-named self-referential structs (`struct node { struct node *next; }`
  in each translation unit, reached via `memValueFromValue` on a struct
  value crossing TUs) makes BOTH oracles recurse forever (rc=124 at 60 s)
  and the Lean driver fail loudly by NATIVE STACK OVERFLOW (rc=134, ~3 s —
  the recursion is not tail-recursive; the fuel is never reached; C4 audit
  §5.1/F-A7).** At that historical checkpoint the three ctype_aux rows were PENDING.
  They left the register on 2026-09-10; the current register is empty. Reproduced by the
  pre-merge audit (its `node_a.c`/`node_b.c`); the upstream-tray draft is
  WRITTEN (close-out D3, 2026-09-08: draft 37 + `tests/failure-probes/
  cross_tu_node/`; TRUE BUG: the standard's rule needs an "assumed compatible"
  set for recursive types). Operator decision (filing; a lem body change).
- ~~**F-A2 (C4 audit)**~~ — RESOLVED 2026-10-03 (branch `fix/mirror-upstream-d38-alignas`, record
  `docs/2026-10-03_mirror-upstream-d38-alignas-record.md` §2): `desugar_alignment_specifier` applies
  §6.5.3.4#1 via §6.7.5#5 (`AlignofInvalidApplication`). Both fork engines refuse tray 47's three
  reproducers at the oracle's location (`tests/coverage/alignas/`, three pristine-register rows). Only
  this completeness half of P2d-3 was taken; see F3 above for the alignment-compatibility half. History:
  **F-A2 (C4 audit) — frontend GAP, upstream TRUE-BUG tray candidate:**
  `_Alignas(type)` on a CHARACTER-typed member bypasses the completeness
  check (`ailTypesAux.lem:1291-1292` `Just LT` → `cabs_to_ail.lem:2882-2883`
  stores `AlignType al_ty` unexamined), so `struct A { _Alignas(struct A) char
  c; }` (ISO §6.5.3.4#1 constraint violation; gcc rejects) is ACCEPTED; its
  table has a by-value self-edge, `CerbTagsWf.Acyclic` is false, both oracles
  hang, Lean gives the loud `CerbMem.memberAlign: fuel exhausted`. The
  hypothesis is honest and the register header says "for programs the
  frontend accepts correctly". Tray draft WRITTEN 2026-09-27: `docs/upstream-tray/47-alignas-incomplete-type-not-diagnosed.md`
  (widened: a forward-declared struct or a non-character member crashes both oracles with `Not_found`).
  Fork fix RULED [USER 2026-09-27]: a constraint violation, and it goes in the tray if not there
  already — next-phase plan P2d-3.
- **Stack overflow vs fuel (C4 audit F-A7), for the mem-scale/stack-ceiling
  backlog:** deep NON-tail recursion in a fuel'd worker dies on the 8 MB
  native stack (rc=134 `Stack overflow detected. Aborting.`) long before the
  default fuel is consumed — the fuel is not the operative bound there; the
  harness reads it as a crash-class death, not FUEL. Cross-reference the
  mem-scale S0 survey's `STACK_OVERFLOW` item. M.
- **F-A8 (C4 audit NOTE):** `cerberus-lean --batch --fuel N a.json b.json`
  (two JSON inputs) is refused as `unknown flag` while the single-input form
  accepts `--fuel <N>` (`Main.lean` parses `--fuel` only on the single-input
  path); either the multi-TU form takes `--fuel` or the refusal says why. S.
- **A decidable acyclicity check as a load-time Tier C instrument.**
  `CerbTagsWf.Acyclic` is an existential over ranks (the natural hypothesis
  for the consumer); a bounded traversal computing ranks (or "definition
  order is a rank" on `fmapElements`, if the spine order is definition order
  — it is key order today) would let the differential lanes assert the
  invariant on every loaded program, with a theorem `check = true → Acyclic`.
  S–M.
- **Two csmith corpus rows MATCH→TIMEOUT — RESOLVED at 15 seconds in
  `arc/fuel-measure-cost`, code `6ce040f06`, instrument `5f14f0702`; landed
  2026-09-08 (`arc/fuel-measure-cost-land`).**
  `sa_csmith_369.c` and `sa_csmith_371.c` both read MATCH in the full
  HEAD-after lane (CPU 12.07 / 10.06 s) and the separate shard-2/6 check
  (11.48 / 9.64 s). Their baseline rows remain unchanged MATCH. The full
  lane reports `0 regression(s), 1 improvement(s)`: `sia_csmith_169.c`
  completed at 14.93 s CPU / 14.94 s wall against the 15 s budget. D3's
  dedicated instrument commit re-recorded it TIMEOUT → MATCH; the landing
  REVERTED that row (orchestrator review F2): no margin — a MATCH pin that
  times out under load is a FATAL regression, a TIMEOUT pin that completes is
  a non-fatal reported improvement — so it stays TIMEOUT, class-(b) pending,
  with the completion evidence in the record (LADDER load caveat). No other
  baseline row moved. The nine baseline TIMEOUT rows are still pending
  completions, including `sa_csmith_419.c`, which completed pre-arc and
  remains the measured budget exception.
- **Environment-measure eager cost — measured, remedy deferred.**
  `CerbTagsWf.envBound ambient ty` still traverses the tag environment on
  layout/reconstruction calls. The full-corpus instrument and D2/D3/D4
  profiles are in the same record: environment measures contribute at most
  0.25% on the final 369/371 profiles and 0.20% on the residual 419/078
  profiles. They do not explain the known regressions or provide a measured
  remedy for 419's remaining 15-second miss. All six wrappers and hypotheses
  are unchanged. The `refsOf ty = []` guarded bound remains a future
  candidate requiring a kernel-checked sufficiency proof and workload
  evidence; it is not implemented or claimed proved here. The measured
  subset does not establish an environment-cost bound for every program.

## Small items (independent; can ride along with any fix batch)

- **Discarded constructs left as they are (2026-11-20, contract D19; census
  `docs/2026-11-20_discarded-constructs-census.md` §2, record `docs/2026-11-20_attribute-preservation-record.md` §8).**
  Filed, not built: `#pragma` lines other than `pack` skipped (tray 85; `#pragma pack` is refused, [USER 2026-11-20]); an identifier list in a non-definition
  declarator and its nested crash (83); accepted constraint violations — a block-scope typedef's alignment specifier
  or initializer (86), function specifiers on non-functions (87), a declaration that declares nothing (88), parameter
  qualifiers lost after a prior declaration (89), a qualified function type at block scope (90), a character array
  initialized from a wide string (91), excess initializers (92); `const` not enforced on compound literals,
  parameters and members (93); the loud rows — block-scope `static _Thread_local` (94), the composite array type
  (95), a `for`-init array of unknown size (96), `static`/qualifiers in a definition's array parameter and a
  file-scope `_Atomic` array (81, 82). Refused where upstream's placement is wrong, to be lifted when upstream repairs
  it: the `_Atomic` qualifier on parameters and derived block-scope declarators (81), array-parameter qualifiers
  (82), the compound literal's alignment specifier (79). Also filed from the second look: a false UB015 on two block-scope `extern`
  redeclarations of one internal object (tray 97) and the shadowing typedef merged with the outer one (tray 98). `cerb::with_address` is refused by the parser everywhere (tray 99), to be lifted if upstream implements it. OPTIONAL, not done: the refusal covers C sources only; a Cabs JSON this parser did not produce can carry the attribute to the Lean engine (the one-argument form on an allocated object ends in the loud `UPSTREAM_CRASH` stop, other forms are ignored), and the same two string tests in `CabsImport.jsonToAttribute` would close it. For the next slice that edits those seams: three Lean comments are now incomplete, `CerbDecode.lean:43`, `CerbMem.lean:2319` and `CerbMem.lean:2460` call their arms reachable only through `cerb::with_address` and do not say that no C source reaches them any more, only such a Cabs JSON. Cosmetic: the refusal's diagnostic column is that of the token after the attribute (the lexer's position when the action raises); file and line are right. `[[gnu::packed]]` is carried with no meaning and the struct has the unpacked layout (a known hazard, D19; not refused). No attribute has a meaning; a consumer that wants
  `[[noreturn]]` to be `_Noreturn` asks for it.

- **`match_pattern`/`typecheck_pattern` fail CLOSED on tuple-arity mismatch — LANDED
  (2026-09-20, `fix/match-pattern-arity`, record
  `docs/2026-09-20_match-pattern-arity-record.md`; cerberus-sl hidden-state note item 7,
  [USER 2026-09-20 via cerberus-sl] asked for it immediately).** Both shared-model
  zips (`core_aux.lem` matcher, `core_typing.lem` typing rule) guard the arity like upstream's
  own `simpl_match_pattern` (`core_rewrite.lem:1287-1300`); kernel facts T1–T4 + typing pin T5
  in `test/Unit/MatchPatternArityTest.lean` (`match-pattern-arity-test`). Left: (i) upstream-tray
  draft 45 UNFILED (operator network window); (ii) `subst_pattern_val`/`subst_pattern_pexpr`
  still zip — reachable only after a successful match, so equal lengths on every call (stated,
  not changed); (iii) the consumer's selector equality (`SelectAgreesC`) is theirs to discharge
  at the one re-pin (their §4 Q4) — T1–T3 are its matcher-level premises.
  **Closure round (2026-09-22, record §12; audit R1/R2):** (ii) above was FALSE — the helpers are
  reached without the matcher; every tuple-binding helper now guards its arity (one loud leaf
  `Core_aux.tuple_arity_error`, a `failure_reach_register` row), Core_run's `Elet`/`Ewseq`/`Esseq`
  check the matcher (Illformed_program = the PElet route), the typechecker's tuple-EXPRESSION
  arms (`PEctor Ctuple`, `Eunseq`, `Epar`) fail closed instead of deleting operands, and (round 2)
  the `maybe`-returning `subst_pattern` DECLINES (`Nothing`, fit-tested by `match_pattern`) so
  `--rewrite` = default = `Illformed_program` — the loud leaf is the backstop (no executing route). (iv) ~~the
  OTHER truncating `List.zip`s of `core_typing.lem` are CALL-arity checks … out of this slice's rulings; a
  charter of their own~~ — DONE in closure round 3 (2026-09-23, record §15; second-round audit R3/R4 rolled in
  [USER 2026-09-23]): the seven argument-list arms of `core_typing.lem` (`PEcall` inference + checking, `Ememop`,
  `Eccall` fixed + the fixed prefix of a variadic call, `Eproc`, `Erun`) guard the count before zipping, both
  directions, with the existing `MismatchExpected` (`CoreTyping_TODO` at the two `Eccall` arms, the site's own
  constructor); AND — which the deferral did not list — `Erun` at RUNTIME in both engines
  (`core_reduction.lem` `step_ctx`'s `Erun`, the driver's; `core_run.lem`'s) checks the argument count before
  evaluation/substitution and raises `Illformed_program` (pre-fix a surplus `error(...)` was never evaluated and a
  shortage kept the parameter's OLD binding). Fitting inputs preserve every argument (pinned structurally). The guard's own
  finding: the shipped stdlib's `builtin pread`/`pwrite` declarations had THREE formals against four-argument
  call sites and four-value runtime arms (`std.core:618-619`, `std_inner_arg_temps.core:574-575`) — FIXED in both
  files ([USER 2026-09-23] ruled that unambiguous bugs get fixes), tray 45 subsection. Left
  from the audit's inspection, reported without a live counterexample: `equalInferred`'s tuple zip
  (`core_typing_aux.lem`), `to_pure`'s `Ecase` and `Esave` traversals. (v) `Core_reduction` — THE engine the driver steps with — had its six let-form sites guarded
  too (the audit cited `core_run.lem`, the second engine); `update_env_aux`'s loud leaf is the backstop;
  (vi) `VALIDATION.md` §3 and `LADDER.md` row 1's exe count were outside both fences.
- **C-TF1 landed (2026-09-08, `docs/2026-09-08_monadic-failstop-record.md`) — follow-ups.**
  (a) Byte/text escaping is separated in `arc/batch-diagnostic-bytes`
  (`docs/2026-09-09_batch-diagnostic-bytes-record.md`, full Tier A+B and
  adversarial audit passed; external review pending):
  `CerbEscape` shares byte escaping, with distinct byte-carrier and UTF-8
  text adapters. The earlier instruction to unify on UTF-8 was incorrect
  for model stdout/stderr; their FF and C3 A9 pins must stay byte-exact.
  (b) Reasoning-artifact
  lens: `CerbFuel.fuelExhaustedLoc` and `CerbFail.modelFailStopLoc` are
  `opaque`s (boundary census 16); consumers cannot prove them different from
  any location. A transparent `def` (`Loc.other "…"`, kernel-decidable
  against every program location) would remove two boundary rows and let
  theorems case on the kill kind — operator decision (deviates from the C1
  Option-C precedent). (c) The immaculate pin label `L=CRASH` now also covers
  the typed fail-stop (exit 1) — rename to `L=FAILSTOP` in a re-record with
  justification if the coarse label becomes misleading.


- **Byte representation and printer producer contracts (M)** — corrected
  2026-09-06 after audit VF-07. `Main.batchEscape` handles the execution IO
  path's byte-carrier Chars: `driver_fs_step.update_stdout/update_stderr`
  append `String.ofList out_chars`, with one model byte per Char. Existing
  `tests/immaculate` libc fixtures already print bytes C3 A9 and FF and agree with
  OCaml's `String.escaped`. Converting these carriers to UTF-8 would corrupt
  that behavior (FF would become C3 BF). Keep those byte-preserving pins.
  Bridge parse failures, libc-loading diagnostics, and ModelFailure messages
  are Unicode text: `arc/batch-diagnostic-bytes` routes them through UTF-8
  escaping, with actual producer probes and all-byte printer controls
  (record above). The generic Lem String/Char representation debt, model
  producer byte-domain invariants, and two Lem String XFAILs remain open.
  No blanket printer conversion is justified. See the
  [observation contract](docs/2026-09-05_observation-contract.md#mainbatchescape-producer-trace)
  and [audit repair record](docs/2026-09-06_validation-foundations-audit-repairs.md).

- **Driver-freshness stamp: the oracle `bin` hash is not source-
  determined, and the switch's lem libraries are an uncovered link
  input (S)** — registered 2026-09-05 (pre-merge audit
  `docs/2026-09-05_cerbglobal-defs-audit-premerge.md` F3/§2.5; slice
  record `docs/2026-09-05_cerbglobal-defs-record.md` §5.3).
  (a) `ocaml_frontend/dune:12-18`'s `version.ml` rule (`(deps
  (universe))`, `tools/gen_version.ml` `git describe --dirty --always`
  + commit date) is linked into `main.exe` via `Version.version`
  (`backend/driver/main.ml:558`, `backend/common/pipeline.ml:659`), so
  the stamped `bin` hash moves with HEAD and the dirty flag at an
  unchanged `src` hash (three hashes at one `src` during the CerbGlobal
  slice) — a permanent reproducibility nuisance: either exclude
  `Version` from the oracle link (the string is printed by `--version`,
  never consumed) or document it in `tools/check_driver_fresh.sh`'s
  header. (b) The oracle links the switch-installed `lem`, `lem_num`,
  `lem_zarith` (`ocaml_frontend/dune:10`, transitively from
  `backend/driver/dune`); a lem RUNTIME change would relink the oracle
  at an unchanged `src` and could change behaviour invisibly to the
  stamp — today governed only by the pin invariant (branch heads = opam
  pin = Lake pin). Cheap extra leg: record `git -C deps/lem-pinned
  rev-parse HEAD` in the oracle stamp and compare on `--check`; at
  minimum name `lem*` explicitly in the header's non-goals. Neither
  blocked the CerbGlobal merge.

- **core_linking.lem's dangling `set_fold` declare (S)** — registered
  2026-09-03 (pin-bump record §8): `frontend/model/core_linking.lem:61-63`
  declares an UNUSED `val set_fold` with an OCaml rep `Pset.fold` and a
  Lean rep `CerbUtils.set_fold`; the Lean def was deleted at the 3c88f0d
  pin bump (dead, and its "sets are sorted lists" premise false). Remove
  the three lines in a slice allowed to touch the `.lem` (expected OCaml
  rendering delta: none — a target_rep'd val emits no definition — but
  the lem-sync source hash moves and the fork-drift review must re-run).
- **Lem-side record errata to carry to lem-lean (S, operator/orchestrator)**
  — from the 3c88f0d pin bump (record §7/§8): `doc/lean-backend/
  2026-09-03_parity-fix-record.md` §5's `CerbMem.lean:1352` "returns 0
  where the oracle RAISES" claim is false (impl_mem.ml:2479-2480 has the
  same zero guard); "CerbMem.lean (22) now render through lemNatDiv/…"
  is inaccurate (hand-written, not re-rendered); the impact list missed
  the transitive `Std.Data.TreeMap` import and proof-term dependence on
  `List.foldr` reduction (`test/Unit/FuelExemplar.lean`); `Utils.default0`
  did not revert to `default`.
- Step-runner execution ceiling — SURFACING NOTE (pin bump 3c88f0d,
  2026-09-03, record §5.4): `d_loop_1000000.c` lean-first now parks in
  the Lean runtime's stack-overflow handler (exit 124, `HANG(cpu 36.66s
  of 600.08s wall)`) instead of `Stack overflow detected. Aborting.`
  (exit 134) — reproduced 2+2 against the old-pin binary; same ceiling,
  same (b) class, different failure surfacing (the handler deadlock
  VALIDATION.md documents for the >7 M aggregates). `e_memcpy_1000000`
  still aborts (134, `STACK_OVERFLOW;`). The rest of this item is as
  measured at the FUEL arc:
  the PROCESS-STACK ceiling is BINDING
  AGAIN (measured 2026-09-03, FUEL arc record §6): at the coupled driver
  family's budget `CerbFuel.driverFuel` = 10^8 (the FUEL arc's budget
  commit; since the fuel-parameter arc C1 that budget is the `--fuel`
  default `Main.lean` `defaultFuel`, the same value), `tests/mem-scale-probes/probes/d_loop_1000000.c` and
  `e_memcpy_1000000.c` die with `Stack overflow detected. Aborting.`
  (exit 134, after 44.6 s / 99.8 s) while `d_loop_100000`/
  `e_memcpy_100000` complete with the oracle's values — onset between
  10^5 and 10^6 loop iterations for loop shapes. The 2026-08-30 re-
  characterisation ("the old process-stack overflow no longer
  reproduces; the binding ceiling is the fuel budget") described the
  10^6-fuel regime, where fuel exhaustion (~1.7e4 plain loop iterations
  / ~6e4 C-recursion depth) masked the stack. Harness reading: LEAN_CRASH
  (exit ≥ 128, `(no PANIC line captured)`), measure.sh note
  `STACK_OVERFLOW;` — fatal, never agreement, never FUEL. NEVER a stack-
  size knob (registered-defect shape); the structural fix is the
  stack-ceiling design's route: `docs/2026-08-31_stack-ceiling-design.md`;
  history: `docs/2026-08-19_arc6-s0-survey.md`. Fuel exhaustion itself
  is a TYPED outcome since the FUEL arc (`CerbND.fuelExhaustedKill`, the
  harness FUEL class; `docs/2026-09-02_fuel-arc-design.md`).
- Front-end `mkListN` ceiling (FUEL arc record §5, 2026-09-03): a zero-
  initialised local aggregate of 10^6 elements
  (`tests/mem-scale-probes/probes/b_zero_local_1000000.c`, and
  `_10000000`) dies in the FRONT END — `mkListN_aux_lemFuel` (called from
  `constructValue_aux` ← `wip_desugar_initializer`, symbolised from the
  panic backtrace) exhausts the fuel — `lemDefaultFuel` = 10^6 at the
  time; the ambient `--fuel` (default 10^8) since the fuel-parameter arc
  C1 — building the
  n-element list — as a pure-return-worker PANIC (exit 134, harness
  `FUEL(panic)`), unchanged by the driver-family budget (it is outside
  the coupled six; Q4). Evidence for a per-declaration budget declare on
  `mkListN_aux` (an operand-bounded measure: n elements) — a ruling item,
  not applied.
- **`finalize`/`hack` boundary** — the existing fixture lemma reduces
  finalization under singleton-thread/value-arena hypotheses. Since the
  fuel-pending close-out (2026-09-08) the value-arena hypothesis is NAMED
  (`CerbCoreShape.IsValuePexpr`/`IsPureExpr`) and its invariant CITED
  (`prepare_exit`, driver.lem:1309-1316, the only exit of `driver2`); `hack`,
  `to_pure`, `to_pures` are fuel-free under it. Still open: PROVE the hypothesis
  for `drive`'s final state (a theorem from `prepare_exit`'s definition; the
  singleton-thread part likewise), or implement the reviewed strict
  failure/completion design. No blanket "cheap closure" or unconditional fuel
  independence is established.

- Comment-only `.lem` cleanup (fuel-parameter C1, pre-merge audit N3):
  `frontend/model/defacto_memory.lem:2678`, `formatted.lem:327`,
  `monadic_parsing.lem:113` still name the deleted `lemDefaultFuel` in
  COMMENTS. Left deliberately: lem copies comments into the generated
  OCaml text, so fixing them moves `ocaml_frontend/generated` and breaks
  the C1 byte-identity invariant. Do it at the next `.lem`-touching
  upstream-facing change (or as a comment-only delta with the lem-sync
  stamp re-recorded, by operator ruling).
- Cross-block fuel threading in the lem backend (FUEL arc follow-up,
  design note §1.6 route iii): a caller's fuel passed into callee
  workers across `let rec` blocks (today the L1 mechanism threads fuel
  through self/block-member calls only — lean_backend.ml:2852-2863,
  :4088-4097 — which is why `drive_lemFuel` was a hand-written mirror
  until the fuel-parameter arc C1 made the generated `drive [LemFuel]`
  the fuel-parametric pipeline itself; the mirror is deleted).
  Motivation: the coupled-family analysis (stack-ceiling design
  :139-146). Class 0 (Lean emission only) but it changes every budget
  and consumer side condition in the call graph → next-lem-arc
  candidate, own design pass.
- **Backend `sorry` target representations — CLOSED** in the September 24
  MUST cleanup and closure (Lem `6b20bfd02de924d078725efa96c6675115b8b17a`):
  generation refuses bare `sorry`, including type representations. The
  excluded CMM declarations use `LemUnsupported` markers; concurrency remains
  outside the supported profile. See the two public-readiness closure records.
- KNOWN HANG — FRONT-END stack-depth ceiling with a SILENT overflow
  (found 2026-09-01, arc/mem-scale P0; re-scoped R1 2026-09-02;
  profile `docs/2026-09-01_mem-scale-profile.md` §6.2-6.3): the Lean
  driver neither completes nor fails on a zero-initialised static
  aggregate of more than ~7-8 million ELEMENTS
  (`tests/mem-scale-probes/probes/a_zero_global_10000000.c`;
  `char g[8000000]` hangs, `char g[7000000]` and `int g[2500000]`
  complete; `--pp-core` ALONE hangs, so it is the front end, not
  CerbMem). strace: the working thread takes SIGSEGV SEGV_ACCERR
  (stack guard page of the runtime thread's 1 GiB stack) and then
  blocks forever in `futex(FUTEX_WAIT_PRIVATE)` inside the handler —
  no "Stack overflow detected. Aborting." Prime candidate:
  `cabs_to_ail_aux.lem:124` N-element ConstantArray →
  `ail/genTyping.lem:484` `E.mapM` → `ail/errorMonad.lem:86-92`
  non-tail `ailErr_mapM` (`generated/ErrorMonad.lean:121`, partial
  def; same shape `state_exception.lem:79` foldrM, `Undefined.lean:
  1390` sequence0). Oracle contrast: `OCAMLRUNPARAM=l=200000` fails
  LOUDLY in 0.03 s (exit 125). Three items: (a) fix = .lem
  accumulate-and-reverse (tray) or lem-backend tail rendering — a
  TWO-REPO slice; no equality theorem possible (partial def), gate =
  completion + battery; (b) Lean upstream bug report (signal-handler
  deadlock after guard-page SIGSEGV) with the strace excerpt; (c)
  interim LOUDNESS: HANG classification (exit 124 with CPU/wall <
  0.1) — DONE in S0 (2026-09-02): `scripts/common.sh classify_exit124`
  shared by `scripts/test_exec.sh` (status `HANG`, fatal) and
  `scripts/test_ci_sweep.sh` (`LEAN_HANG`/`CERB_HANG`); plant
  `scripts/test_hang_plant.sh` (sleep→HANG, busy→TIMEOUT, both lanes);
  the 10 M probe reads `HANG(cpu 3.29s of 400.12s wall)` in
  test_exec.sh; no committed row changed class. Item (b) drafted:
  `docs/upstream-tray/lean4/01-stack-overflow-handler-deadlock.md`.
  Never a stack-size knob (charter C9, `docs/2026-09-01_mem-scale-design.md`).
  RULED [AGENT 2026-09-02, orchestrator, operator-informed] (Q5): fix
  at source in the cerberus `.lem` (accumulate-and-reverse mapM; NOT a
  lem-backend change unless the completion gate shows the tail call
  is not realised — charter §6.0/§6.3); plant-tested completion gate
  = a_zero_global_10000000 Lean --first completes with the oracle's
  verdict, asserted as status, never timing.
  OUTCOME (mem-scale S1', 2026-09-02; record
  `docs/2026-09-02_mem-scale-record.md` §S1'): the `.lem`
  accumulate-and-reverse rewrite was built and measured — it moved the
  onset (8 M elements now COMPLETE with the oracle's verdict; 10 M
  still hang) — and then REVERTED per [USER 2026-09-02] (poor return on
  investment for a change to the trust surface). Mechanism
  located first-hand: our emitted C is tail-shaped (`jmp lean_apply_*`),
  but the Lean 4.32.2 RUNTIME's `lean_apply_1/2` enter the closure by
  indirect CALL on 22 of 24 arity paths, so every per-element closure
  application in a function-typed monad's run loop costs one
  `lean_apply_*` frame (~110 B/element; 1 GiB thread stack ⇒ ~8 M
  elements). STANDING CEILING, now LOUD (S0 HANG class); registered in
  VALIDATION.md §5. FALLBACK CANDIDATE for the next lem arc (class 0,
  Lean-emission-only, needs its own ruling): a lem-backend RUN-LOOP
  rendering of the monadic list combinators (`mapM`/`sequence`/`foldrM`)
  for function-typed monads — interpret the list inside the `run`
  function directly, no per-element closure application — so the
  OCaml text is untouched and the Lean side stops paying the runtime
  frame. Companion (runtime-side, upstream): make `lean_apply_*`'s
  exact-arity paths tail calls — noted in
  `docs/upstream-tray/lean4/01-stack-overflow-handler-deadlock.md`.
  Upstream-facing source fix drafted regardless: tray draft 18.
- ~~Harness memory limits use `ulimit -v`~~ — DONE (mem-scale S2,
  2026-09-02: `e02d4105a` migration of all 20 code sites + 2 header
  comments to per-test `scripts/capped` at `CERB_TEST_MEM_MAX=4G`;
  `e866357c6` OOM-witness classification; `de574fbc8` baseline
  instrument; record `docs/2026-09-02_mem-scale-record.md` §S2). The
  original item, for the record: `ulimit -v` (virtual address space) in
  SEVEN harnesses: `scripts/test_ci_sweep.sh:222,252,258`,
  `scripts/test_libc_exec.sh:82,90,97`, `tests/parity-probes/
  run_probe.sh:43,51,56`, `scripts/test_gcc_oracle.sh:361,368`,
  `scripts/test_libxml2.sh:141,159,191,201`, `scripts/
  test_libxml2_uri.sh:104,174`, `scripts/test_immaculate.sh:116,123,
  131` — and `scripts/LADDER.md:73` makes it normative (operator
  directive, arc 5). Lean's virtual footprint is ~2-3.6x its RSS, so
  a 4 GB `-v` kills Lean at ~1.7 GB RSS while the oracle runs to
  3.1 GB — the detective's two "OOM" rows were this artefact (profile
  §2); the libxml2 lanes are biased against Lean today. RULED [USER
  2026-09-02] (Q2 agreed): superseded by per-test `scripts/capped`
  with `CERB_MEM_MAX=4G`; LADDER.md:73 text updated; migration of the
  seven harnesses + dedicated baseline-instrument commit = mem-scale
  S2 (charter §6.4); then re-run the class-(b) rows.
- **Tier-C CI re-record — measured 2026-09-06**: all 2,186 rows across
  15 suites were remeasured on repaired functional candidate `de9f6d361`.
  [Current results and the separate original history](docs/2026-09-06_ci-reporting-results.md)
  retain 1,359 agreements, one libc UB-location defect, three filesystem
  refusals and three Lean timeouts. The sole movement from `1066d89ee` is
  `pr63209.c`: CERB_TIMEOUT to LEAN_TIMEOUT at the unchanged 15-second budget.
  Fresh TSVs and both runs' raw records are retained in the evidence archives;
  the original 56 historical movements and default scoreboards remain unchanged.
  Remaining work
  is the registered semantic/completion obligations and remeasurement after
  relevant changes, not another run of this completed candidate measurement.
- **Bit-level float representation (L)** — queued 2026-09-29 ([USER 2026-09-29] agreed to queue it as
  proposed); the mover of named deviation N2 (VALIDATION §2b). `CerbMem` stores floats through `Float.toBits`,
  which canonicalizes NaNs, so a stored NaN loses its sign and payload. Proposal: represent C floating values as bit
  patterns with IEEE arithmetic written in Lean, following x86 NaN rules (the oracle's platform), validated against
  the oracle and the gcc lane, with the performance cost measured; floats would also become kernel-evaluable. A
  design pass is scoped with the operator before any briefing.
- **libc without a lossy text vehicle (M-L)** — queued 2026-09-30 ([USER 2026-09-30] left (1) or (2) as possible
  later work); the mover of named deviation N3 (VALIDATION §2b). Lean loads libc from `tests/libc/libc.core`, a text
  dump printed with `%.12g`, which rounds `0x1p64` (N3) and carries no source locations (Z1-A1). Two routes, to be
  scoped with the operator: (1) a round-tripping Core float printer everywhere (fixes N3 only; moves the Lean
  printer mirror, pp-test transcripts and possibly the batch float rendering, which must stay the oracle's); (2)
  build libc in Lean from `runtime/libc/src` through the validated front end and link it as the oracle does (fixes
  N3 and Z1-A1, retires the dump pin; needs speed and oracle-equivalence measurement). No special printing mode for
  the dump ([USER 2026-09-30], no single-situation special-case fixes).
- **Discrepancy bug hunt (M)** — queued 2026-09-28 ([USER 2026-09-28] directed a fan-out of multiple agents on a
  discrepancy bug hunt, looking for anything in cerberus-lean that might produce bugs like the one reported the
  day before): parallel hunters for pathleak-class defects (hand-written seams answering without a
  faithful model, in places no lane exercises). Scope agreed with the operator before briefing; inputs: the
  2026-09-28 served-surface audit, test-depth map and thin-surface tests record. Includes the `CerbMem` file-wide
  `impl_mem.ml` line-cite drift found by the pre-merge audit.
- **CerbFS: a SibylFS-faithful filesystem model (M-L)** — registered
  2026-09-02, rescoped 2026-09-28. Since contract D2 ([USER 2026-09-28]
  chose refusal as the safer option) every CerbFS operation refuses
  (`docs/2026-09-28_cerbfs-refuse-all-record.md`); the earlier served
  subset had thin positive coverage and served a wrong answer on path
  spellings (the pathleak report). The mover, if the filesystem becomes
  worth supporting: a model that mirrors SibylFS (path resolution
  included), with a probe family written from the contract, not from the
  corpora. Until then the refusal is the contract.
- **Clean Lake packaging (M)** — forward-assessment F4.1
  (`docs/2026-08-31_semantics-forward-assessment.md`): a stable,
  documented exec-facing module surface, consumer-facing lakefile
  targets that do not drag the test exes, version tags, a one-page API
  doc. The current reasoning consumer is `cerberus-sl`;
  `refined-cerberus` was retired on 2026-09-16 (SUPPORTED.md).
  Registered here 2026-09-02 so the item has a home in the backlog.
- **Regeneration recipe: wipe the generated dir first (S)** — registered
  2026-09-02. `make lean-prelude-src` / `make prelude-src` regenerate
  INTO the existing `lean_frontend/generated/` / `ocaml_frontend/
  generated/` without clearing them; a file left behind by a removed
  `.lem` module lingers (the recipe hand-`rm -f`s the two known names
  from C1, `Core_unstruct*.lean`) and — because the lem-sync stamp is
  recorded over whatever the directory holds after the recipe — would be
  STAMPED as legitimate output (fail-open shape). Wanted: wipe-then-
  regenerate (hand-written copies re-copied by the same recipe), so the
  stamp covers exactly the recipe's output. Companion: Lake's
  `.lake/build` keeps orphaned artifacts too (the 2026-09-02 prune record found
  pre-split ones) — a clean-build leg at boundaries.
- Speclab leak checks' oracle-differential leg: wire the new oracle
  `--batch-alloc-census` line (landed 2026-09-01,
  `docs/2026-09-01_s-basket.md`) into the speclab lanes.
- Upstream-tray candidate (found 2026-09-01, S-basket item 1): the
  sizeof/alignof Union arms read the Tags GLOBAL (impl_mem.ml:173,
  :255) while the rest of the layout family threads ~tagDefs —
  elaboration-time offsetof over a union-containing struct crashes
  upstream (probed, exit 125); pinned as a crash pair
  (tests/immaculate/nolibc/offsetof-union-member.c). NO TRAY DRAFT
  YET (stated explicitly 2026-09-02): drafting is S — repro from the
  pinned pair + the impl_mem.ml cites — mover: the next tray-drafting
  pass (`docs/upstream-tray/INDEX.md` filing checklist).

(2026-09-01: the pr44468 offsetof panic, the CoreParser `enum TAG`
arm, the `--args` flag, the allocation-census line, the DivMod
canonicity consolidation, the printf/Monadic_parsing totalization
tail, and the Lean-side lem-sync freshness stamp all closed in the
S-basket slice — `docs/2026-09-01_s-basket.md`.)

- **Stop vocabulary: a dedicated `libc` boundary?** DONE 2026-10-26 in the
  quotation-hygiene slice (Q3, `docs/2026-10-26_quotation-hygiene-record.md`): the
  design-v2 §10 amendment (proposed by the worker, ratified at landing) adds
  boundaries `libc` (the two loader refusals, items their codes) and `memory`
  (the item-G refusals, migrated from legacy panics to REFUSAL envelopes with
  the oracle's texts as `detail`). The union-initializer refusal (D11) stays
  legacy with its WP2 mover. [AGENT 2026-10-26]
- **Libc text transport: a per-proc bare-name census as a speedbump.** DONE
  2026-10-26 (quotation hygiene Q4): `scripts/libc_prep.sh --check` runs
  `scripts/libc_bare_name_census.py` on the `-d5` dump of each variant, scoped to
  the procs the pinned text transports, against `tests/libc/bare_name_census.tsv`
  (six rows per variant; the review's 7/10 counts included std.core's and other
  linked runtime procs the transport does not carry); Tier B row 14 (a claim-point
  report, moved out of row 1 at the pre-merge review's P3-4), three plants. A
  speedbump on the printed spelling, not transport fidelity; the principled fix
  stays the queued transport item above. [AGENT 2026-10-26]
- **inner_arg_temps fuzzing over the in-tree csmith corpus.** DONE 2026-10-26
  (quotation hygiene Q5): Tier C row `test_inner_arg_temps.sh --csmith-corpus
  [--shard K/M]` runs the lane's fuzz logic over the 1669 committed files; the
  first sweep's sizes, times and classes are in
  `docs/2026-10-26_quotation-hygiene-record.md` Q5. Discrepancies are findings,
  never a baseline. [AGENT 2026-10-26]

## Needs maintainer action or network access

- **Upstream filing tray** — drafted bug reports and prepared PR
  branches from the differential campaigns (several oracle-wrong
  findings pinned Lean-right), maintained operator-side and filed as
  network windows allow.
- **Residual effect axiom — CLOSED.** `runEffectful` is deleted, fresh supply
  is explicit, and the axiom census covers the consumed LemLib (VALIDATION).
  D-S made the execution digest run-state data; the frontend/native digest
  seam remains. E-A made enum definitions explicit readers, so the old enum
  registry is no longer a pending temporal seam. Configuration parameterization
  remains separate work; the parked concurrency branch is not its delivery plan.

- **Pin the Lake dependency SET** (C2 audit follow-up, registered
  2026-09-01): no gate asserts the lake-manifest package set, so a
  future `require` would join the built surface outside every census
  (the C2 ratchet scans the LemLib copy because it KNOWS about it);
  relatedly, `.lake/packages` can carry stale non-manifest package
  dirs (worktree-priming leftovers) that a path-glob gate could
  mistake for consumed code. Wanted: a leg that reads
  `lake-manifest.json` (BOTH packages — `lean_frontend/` and
  `lean_frontend/speclab/`; the measurement package
  `tests/mem-scale-probes/micro/`, added to this item 2026-09-02, was
  retired 2026-11-14), asserts the package set is exactly the reviewed list, and
  fails on non-manifest directories in the shared packagesDir.
- **Raw-string awareness for the census stripper** (C2 delta-audit
  note, registered 2026-09-01): the shared comment/string stripper in
  `check_theorem_axioms.sh` does not know Lean raw string literals
  (`r#"..."#`) — a banned token inside one would be treated as code
  (over-trip, safe) but a `"` inside one could desync the string
  lexer. Zero raw strings exist on the scanned surface today
  (grep-verified at registration). Wanted: stripper hardening, or a
  cheap raw-string ban probe (`r#"` fails until the stripper learns
  the form).

- **Whole-project trust-surface risk map** [USER 2026-09-05 asked that a
  whole-project risk map be scheduled at the end of this, stating whether
  the trust surface has moved: the surgery under way is all reasonable, but
  it must not disturb the core Cerberus correctness properties] — an
  INDEPENDENT pass (fresh auditor) after Z4 and the fuel close-out, BEFORE
  the fresh-noodler exit test; baseline = the 2026-08-31 semantics-first
  split. Surfaces: the oracle (`.lem` changes = Lean-only declares only;
  OCaml generated tree byte-identical at every merge; fork-drift
  manifest); execution behaviour (the battery re-run from scratch on the
  final head, every movement one of the ruled ones); the definitions
  consumers reason about (fuel parameter, measured wrappers, absorbing
  payloads, deleted wrappers — each claimed zero-execution-effect: evidence
  vs argument); the trust base (axiom census 0, kernel-only ban, opaque
  boundary rows moved and why, ISO-fix register still 3, exception
  classes unchanged); the gates (added/changed/weakened, plant evidence);
  the consumer surface (what cerberus-sl depends on, what became
  provisional). Output per surface: moved/unmoved · evidence · residual
  risk · named mover. Price M.
