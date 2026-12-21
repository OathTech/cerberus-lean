# Triage: twelve draft issues from a customer, and two observations from refinedc-lean (2026-12-21)

The user handed over a customer's report on 2026-12-20: eight draft issues (an archive of Markdown files with
reference patches) and an addendum of four, written against `mdd/cerberus-lean` @ `fd7273ad9` and lem-lean @
`2220010bc`. The user asked for them to be examined and logged in the backlog [USER 2026-12-21]. This is the
first reading [AGENT 2026-12-21]; the backlog entries are in [`TODO.md`](../TODO.md), section "Customer-reported
items (2026-12-21)". It is a triage, not a gate: nothing here changes code, a baseline or a register.

**What was and was not done.** Every issue was read. The file and line citations of each were checked against
mainline `fd7273ad9` and the vendored LemLib, and match. **None of the customer's measurements was reproduced,
and none of the reference patches was applied, built or reviewed line by line.** The "read" column below is a
first judgement to be tested, not a conclusion.

**The customer's own files are not in the repository.** When this was written they were in the primary
checkout's untracked scratch directory (`.tmp/oathtech-cerberus-lean-8-issues-v3.zip`,
`.tmp/oathtech-cerberus-lean-addendum-v1.md`, extracted under `.tmp/customer-issues-v3/`), which is not backed
up. The reference patches are only there; get the files from the user again if they are gone.

**Summary.** No issue reports a wrong answer of the semantics. Seven are performance (1, 2, 3, 4, 11, 12 and
the measurement half of others), two are features that extend what the Lean engine accepts (6, 9), three are
structure or cleanup (7, 8, 10), and one (5) is a structural difference from the OCaml parser whose soundness
consequences have not been examined.

## The issues

| # | Target | Ask | Kind | First read |
|---|---|---|---|---|
| 1 | `CerbMem.lean` | `MemState.deadAllocations` from a list to `Std.TreeSet` (every liveness check scans it; quadratic). Customer's figures: 4,000 `malloc`/`free` 525-546 s → 130 s; X25519 over 3600 s → about 300 s | performance | Low risk: only membership and insertion are used. `CerbMemAccessFacts.lean` and `test/Unit/MemoryAccessProofs.lean` mention the field and are not in the customer's patch (which edits `CerbMem.lean` and three unit tests): check them, and replay the kernel on what changes. The field's type is visible to consumers: consumer note |
| 2 | `CerbMem.lean` | `killM` erases the killed allocation's bytes from `bytemap` (it grows with all memory ever allocated). Customer's figures: peak RSS 1078 → 451 MiB on a copy loop | performance | A deliberate difference from the oracle, which keeps the bytes (mirror-OCaml doctrine: it must be documented in the code as deliberate and argued). The customer's argument is that the allocator never reuses an address and every load requires a live in-bounds allocation. Not audited here: every reader of `bytemap` (loads, `memcmp`, `memcpy`, `realloc`, the PNVI arms), and whether any state comparison or proof observes the map |
| 3 | `driver.lem`, `Main.lean` | The driver's `trace` list is consed on every memory event and never read by the CLI; make recording opt-in through a new instance-implicit class, off in the CLI. Customer's figures: peak RSS 524 → 107 MiB on X25519, on top of 1 and 2 | performance | Confirmed that `Main.lean` does not read the trace. The change is in the shared Lem model (fork-drift re-pins; the OCaml side must be shown unchanged) and adds a binder to every definition over the driver state, as the switch set and the implementation profile did: an interface change for all three consumers, with notes. The customer's patch also edits `Makefile` and a gate script |
| 4 | `CerbTagsWf.lean`, `CerbCtypeMeasure.lean`, `CerbMem.lean`, `CerberusImpl.lean` | Whole-table scans of the tag definitions on every load, store, `sizeof` and compatibility check. Three options offered: (A) tree lookups in place of `(fmapElements m).find?` and a counting fold; (B) a precomputed cache threaded through the reader; (C) a pointer-identity `IO.Ref` cache behind `@[implemented_by]` | performance | Option A fits the project. **Option C, which the reference patch illustrates, conflicts with the trust rules** (kernel-opaque artifacts are eliminated or on the declared boundary list; it adds a row to `scripts/unsafebaseio_allowlist.txt`). The patch also changes `Ctype_aux_lemMeasureProofs.lean`, a measure-proof carrier: kernel replay is a named gate for it |
| 5 | `CoreParser.lean` | Parsed Core library files give every identifier a symbol made from the hash of its name, so same-named local binders in different scopes are one symbol; the OCaml parser freshens binders per scope. Ask: a scope-aware freshening pass in `parseLibraryFile` | **possible correctness** | See below |
| 6 | `Main.lean`, `CerbMem.lean` | Accept `--switches=PNVI_ae_udi,permissive_pointer_arith` and port the permissive arm of pointer subtraction (`impl_mem.ml:1978-1983`) | feature | Today a deliberate refusal (switches other than the two accepted are refused). A semantic extension of the Lean engine: needs the user's charter, an arm-for-arm mirror of the OCaml, and a differential lane under the switch pair before any claim |
| 7 | `CerbMem.lean`, `formatted.lem` | Refusal leaves are bare `failwithI` or share a constructor with fuel exhaustion, so a proof cannot tell a refusal from `fuelExhaustedKill`; route them through `NDkilled (Other (MerrOther …))` | proof structure | Touches the shared `formatted.lem` (the oracle's behaviour and texts at those sites must be shown byte-identical; fork-drift re-pins) and the failure census. Related to an item already open in the landing notes: refusals arriving in LemLib panic frames instead of stop records |
| 8 | `Main.lean`, `lakefile.toml` | Move post-link execution (`runLinked`) and the batch verdict printers into a library module, leaving `Main.lean` a thin CLI | refactor | No semantic content. Touches the driver that the freshness stamps and several gates read; the pending redesign may make it moot |
| 9 | `CerberusImpl.lean` | Add `wchar_t`'s underlying type to the implementation profile (for `-fshort-wchar`), beside `char_is_signed` | feature | Extends contract D20. The site carries upstream's own "TODO: check"; `wchar_t`'s rank and range were the subject of a silent wrong answer once (closed 2026-11-14, top of `TODO.md`). Needs the user's charter and a witness lane under the new profile |
| 10 | `CerbMem.lean`, `CerberusImpl.lean`, lem-lean | Drop a redundant tag-definitions parameter that `reader_consumer` forces on `offsetofIval`; needs lem-lean to let a consumer name the readers it takes | cleanup | Two-repository pin dance. No behaviour |
| 11 | lem-lean `library/map.lem`, `LemLib.lean` | `Map.member` has no Lean target representation, so each call flattens the map and rebuilds a set. Customer's figure: desugaring 4,000 structs takes 20 s, 87% of start-up. Ask: two lines giving it a logarithmic lookup | performance | Citations confirmed in the vendored LemLib. Small, and probably the best value for effort. LemLib is in the trust base: the change is made and gated in lem-lean first, then re-pinned here with the generated trees regenerated |
| 12 | lem-lean `LemLib.lean`, `core_linking.lem`, `Driver` | Three scaling costs when linking many translation units: `Pmap.union` does not short-circuit an empty side; `safe_map_union` rebuilds two sets per link step; `merge_globs` reruns a quadratic topological order per unit (the last shared with upstream) | performance | Part lem-lean, part shared model. The third item is upstream's and belongs in the tray if taken up |

## Issue 5: the one to examine first

`CoreParser.mkSym` builds `Symbol "" name.hash.toNat (SD_Id name)`: the symbol of an identifier in a parsed
`.core` or `.impl` file is a function of its spelling alone. The comment above it shows this was chosen
deliberately. The OCaml Core parser (`core_parser.mly`, `register_sym` / `lookup_sym` / `under_scope`) gives
each binder a fresh symbol per scope.

The customer states that this breaks binder-distinctness on parsed library procedures and "risks unintended
capture" where Core terms are substituted or analysed across scopes. The report does not contain a program on
which the Lean engine answers wrongly, and none was looked for here. No record was found in `TODO.md`,
`VALIDATION.md` or `DESIGN.md` that the consequences of the hashing were examined. What is needed, in order:
(i) establish whether Core execution's substitution can capture across two same-named binders in the shipped
`std.core`, the implementation file and the pinned libc Core (an argument from the code, or a search of those
files for a shadowing shape that would trigger it); (ii) if it can, find the program, which would be a
Lean ≠ oracle finding of the first rank; (iii) if it cannot, record why, and treat the freshening pass as an
ordinary structural improvement. Two distinct names hashing to the same number is a separate question under
the same heading.

## Two observations from refinedc-lean (2026-12-12), not yet in the tray

Reproduced by this agent on pristine upstream `c3ff8c53f` and on both mainline engines at `fd7273ad9`: upstream
behaviours the fork mirrors. The programs and outputs are in
`docs/2026-12-20_const-array-decay-park-record.md` section 7 on the branch `fix/const-array-decay` (not on the
mainline); the essentials:

- **Compound shift assignment is defined where ISO C leaves it undefined.** `int x = 200; long long n = 40;
  x >>= n;` gives `Specified(0)` on all three, where the plain `x >> n` gives `UB51b_shift_too_large` (C17
  6.5.16.2#3 with 6.5.7#3). A silently defined answer. The cause the reporter gives (the compound-assignment
  arm of `translation.lem` applying the usual arithmetic conversions to shifts) was not verified.
- **No conversion of the value at an atomic store or an `_Atomic` initialiser.** `atomic_store(&n, 256)` into
  an `atomic_bool`, and `_Atomic(unsigned char) m = d;` with `d = 259`, stop on all three with upstream's
  `bytes_of_int` assertion (the Lean engine's mirrored-crash stop). A loud stop, not a wrong answer.

Each wants an upstream-tray report; the first also wants the user's decision between a refusal and a fix.

## What every item would cost

Each of 1 to 12 that is taken up is a slice under the landing rule: its own branch, the full ladder on the
exact commit, a pre-merge review, the user's sign-off. Those that change the shared Lem model (3, 7, 12) or
content-pinned files re-pin the fork-drift manifest. Those that change a type or binder a consumer reads (1,
3, 7, 8, 9) get consumer notes. Those that change proofs (1, 4) replay the kernel. Those in lem-lean (10, 11,
12) go through the two-repository pin dance. The customer's patches are a starting point for each, not a
substitute for the slice.
