# Triage: panics and mirrored crashes seen by refinedc-lean's differential run (2026-12-11)

refinedc-lean runs this repository's test programs through `cerberus-lean
--batch --impl-profile=hafnium` (every evaluation order) at mainline
`3d07098b8` and compares with its own stepper. Its run of 2026-12-11 reported
9 "legacy panics" of the generated model and 10 "mirrored upstream crashes",
of which two had been spot-checked. The user asked for the rest to be
investigated [USER 2026-12-11]. This is the result. It is a triage, not a
gate: nothing here changes a baseline or a register.

**Result: no finding.** Every failure reproduces on BOTH engines with the
same message, and every failure family is already on record in this
repository. Three of the programs supplied were not failures at all.

## 1. What was examined

The refinedc-lean release session supplied 75 programs, a superset: every
program whose driver output, in its records, contained a `PANIC` frame or a
mirrored-failure marker. Its 9 and 10 are narrower classes of its own tool
within these, restricted to programs its stepper also ran.

Two facts about that input mattered:

- It had **not run the OCaml oracle** on any of them. Its "mirrored upstream
  crash" label was read off the Lean driver's own stop record. Whether the
  oracle really fails where Lean says it mirrors a failure had not been
  checked by anyone for this run.
- Its Cabs JSON was produced with its own preprocessor command (`cc -E …
  -funsigned-char`, its include paths) and the oracle's `--nostdinc --nolibc
  --cabs-json`; its driver runs were exhaustive, nolibc, no switches.

## 2. Method

Each of the 75 was run here, at `cecbe9275` (mainline; the engines are those
built at `9ef66b82e`, the only later commits being Markdown), through both
engines the way this repository's default lane does:

```
oracle:  main.exe --runtime=_build/install/default --nolibc --impl-profile=P --exec --batch --mode=exhaustive FILE.c
export:  main.exe --runtime=_build/install/default --cabs-json FILE.c
Lean:    LEAN_ABORT_ON_PANIC=1 cerberus-lean --batch --impl-profile=P FILE.json
```

for P = `hafnium` and P = `default`, each process under an 8G cap and a 60 s
limit. For each run: exit status, stdout, and the first failure text of each
side (the oracle's uncaught exception or `internal error` line; Lean's `PANIC
at …` line or its `cerberus-lean stop [...]` record). The preprocessing
differs from the customer's (this repository's default `cc -E` command, no
`-funsigned-char`); no result below depends on it. A one-off script, not
committed.

Then, for each failure family, the repository's records were searched for it
(upstream tray, VALIDATION, CONTRACT, the immaculate baseline, the
failure-reach register, the witness lanes' expected tables).

## 3. Results

| Outcome | Programs |
|---|---|
| Both engines fail; oracle exit 125 (uncaught exception), Lean exit 134 (abort); the two messages are the same text | 71 |
| Both engines fail; oracle exit 125 (assertion), Lean exit 1 with a `ModelFailure` line carrying an `UPSTREAM_CRASH` stop record | 1 |
| Both engines succeed and print the same line | 3 |
| Lean fails where the oracle does not, or the reverse | **0** |

Under `default` the results are the same, except that two of the three
succeeding programs return 1 where they return 2 under `hafnium`, on both
engines alike: they are the signedness controls of `tests/half_mirrors`.

**The three that are not failures** (`half_mirrors/nolibc_esc_char_q.c`,
`nolibc_hex_char_ff_signed.c`, `nolibc_oct_char_377_signed.c`): in the
customer's index their "marker" is the path `mirrors/…/src.json`. Its text
search matched the word in the directory name. They are not in its narrower
counts for any reason found here; the customer was told.

**The 72 failures by family** (derived tallies; message texts abbreviated):

| # | Failure, as both engines give it | Kind | On record |
|---|---|---|---|
| 25 + 11 | `Cabs_to_ail.desugar_struct_declaration: refused - anonymous union / struct member` | declared refusal | CONTRACT, VALIDATION; witness `scripts/check_anonymous_members_refusal.sh` (row 1). The 36 programs are `tests/parity-probes`, a non-gating probe corpus |
| 5 | `Translation called on Ail program with an invalid node` (nested and address-constant initializers, e.g. `int g[2][2][2] = {{{1,2},{3,4}},{{5,6},{7,8}}}`) | upstream crash on valid C, mirrored | upstream-tray reports 08, 09, 59; `tests/csmith_findings/oracle` |
| 4 + 2 | `Cabs_to_ail…: refused - the _Atomic type qualifier …` | declared refusal | `tests/discarded_constructs/expected.txt` (contract D19 witness) |
| 4 | `Division_by_zero` / Lean stop `CerbMem.integerRemTrunc` (`aligned_alloc(0, …)`) | upstream crash, mirrored | VALIDATION §0 (Z2-M-01); immaculate baseline; upstream-tray report 34 |
| 3 | `…desugar_array_declarator: refused - type qualifiers inside the brackets of an array parameter` | declared refusal | upstream-tray INDEX; `tests/discarded_constructs/expected.txt` |
| 2 | `AilTypesAux.is_complete: called an a function type` | upstream crash on upstream's own `.error.c` test, mirrored | upstream-tray report 47; `scripts/exec_ci_baseline.txt` |
| 2 | `…refused - an alignment specifier in the type name of a compound literal` | declared refusal | upstream-tray report 79 |
| 2 | `decode_character_constant: invalid char constant` / Lean stop `CerbDecode.characterSlash` | upstream crash, mirrored | immaculate baseline (`f3-raw-high-byte-*`) |
| 2 + 1 | `TODO[Core_reduction]: CompareExchangeStrong`, `…: Fence` | upstream unimplemented, mirrored | `scripts/failure_reach_register.txt` |
| 1 | `PEcase, mismatched` | upstream crash, mirrored | VALIDATION; upstream-tray reports 03, 09; `tests/address_constants/expected.txt` |
| 1 | `…refused - an attribute declaration ('[[...]];') …` | declared refusal | CONTRACT; `tests/attribute_carriage/expected.txt` |
| 1 | `Concrete.memcpy: refused - memcpy on overlapping objects` | declared refusal | CONTRACT, VALIDATION |
| 1 | `unknown function pointer` / Lean stop `CerbMem.reconstructUnknownFunction` | upstream crash, mirrored | `scripts/failure_reach_register.txt` (`failure-probes/reach/funptr_reload.c`) |
| 1 | `TODO Core_reduction ==> any_bounded_int()` | upstream unimplemented, mirrored | CONTRACT, VALIDATION; immaculate baseline |
| 1 | `case_ptrval` / Lean stop `CerbMem.casePtrvalDevice` | upstream crash, mirrored | immaculate baseline (`zd-z2m02-device-funptr-call`) |
| 1 | `annotate_definition: symbol not found in the context` (`int a; extern int a;` in one block) | upstream crash on upstream's own `.fail.c` test, mirrored | `tests/ci_sweep/results/suite.tsv`; the consumer note of 2026-10-17. **No upstream-tray report** |
| 1 | `Concrete.allocator: refused - allocation with an invalid alignment` | declared refusal | CONTRACT |
| 1 | impl_mem.ml `assert false` in `memcmp` / Lean `ModelFailure` with stop `CerbMem.memcmpByte` | upstream crash, mirrored | immaculate baseline (`ts-memcmp-struct-padding MATCH \| L=CRASH`) |

Of the 75 programs, 28 are named in a pinned table of a gating or scoreboard
lane; the other 47 sit in probe corpora (`tests/parity-probes`,
`tests/csmith_findings`, `tests/sc-recovery`, `tests/z2-probes`), which
LADDER.md lists as instruments, neither gates nor scoreboards. For those the
family is on record, not the individual file.

## 4. What this does and does not show

- It shows that, for these 75 programs under both profiles, the Lean port
  fails exactly where the oracle fails and with the oracle's text, so the
  customer's "mirrored" label, taken from Lean's message alone, is borne out
  by the oracle. That is the rule of VALIDATION §0 holding on this sample.
- It does not show the comparison the lanes make. Exit statuses and first
  failure lines were compared, not the lanes' classified verdicts, and no
  libc mode or switch set was run.
- The customer's two narrower counts (9 and 10) were not reconciled program
  by program; its superset was triaged whole instead.

## 5. Observations, none acted on

1. **A candidate upstream-tray report:** `annotate_definition: symbol not
   found in the context` on a block-scope `extern` redeclaration of a local.
   It is a constraint violation, so failing is right; upstream fails with an
   internal error where a diagnostic is due. Low value; upstream's own test
   expects a failure.
2. **Stale line cites in a stop record:** the `CerbMem.memcmpByte` stop cites
   `impl_mem.ml` lines 2658-2659 of upstream `b9aeedcb4`, which is correct at
   that commit; the fork's merge-base has since moved to `c3ff8c53f`, where
   the assertion is at line 2595. The cite names its commit, so it is not
   wrong, only older than the base.
3. **Many declared refusals still arrive in a LemLib panic frame** (exit
   134) and not as a structured stop record (anonymous members, `_Atomic`,
   array-parameter qualifiers, compound-literal alignment, attribute
   declarations: 48 of the 72; derived from the family counts above). A consumer's tool has to
   recognise them by message text, as refinedc-lean's does. Moving them to
   stop records is the kind of work the outcome protocol began; it is not
   proposed here.

[AGENT 2026-12-11] ran the reproduction and wrote this record. The input list
and its raw records are the refinedc-lean release session's.
