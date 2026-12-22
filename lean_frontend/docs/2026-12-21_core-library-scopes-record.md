# Lexical binding in runtime Core libraries

2026-12-21 · `fix/customer-correctness` from `da4287b09` ·
[consumer note](2026-12-21_consumer-note-core-library-scopes.md)

[USER 2026-12-21] Address the two silent wrong answers first, Core
library capture (customer 5) and the shared compound-shift bug
([tray 105](upstream-tray/105-compound-shift-count-width.md)).
This record covers the reader.

## Scope of the repair

[AGENT 2026-12-21] Resolve library names in the existing location walk.
This gives every binding a distinct number without a second copy of the
expression traversal. The counter never rewinds on scope exit. Keeping
the empty digest and allocating above every 64-bit name hash avoids
both hash collisions with locals and dependence on the runtime path.
Even numbers belong to ordinary declarations consumed by
`Main.loadCoreStdlib`, odd numbers to the independently read
implementation declarations consumed by `Main.loadCoreImpl`.

- Formals bind right to left, as in `core_parser.mly`'s `foldrM`.
  Pattern components bind left to right, as in `mapM`. A repeated
  spelling in a parameter list selects the first occurrence, in a
  pattern the last. All occurrences have distinct
  binding identities even for those malformed examples.
- Let initializers, sequence inputs and case scrutinees see the outer
  bindings. The extension covers only the body or that one case arm.
  Ordinary call targets use the same lookup as variable occurrences.
  Top-level and imported identities and member names remain interned.
- The [2026-12-22 review](2026-12-22_customer-premerge-review.md)
  supersedes the first revision's treatment of labels and tags. Quoted
  type tags take part in name resolution. The OCaml standard library
  reader does not register labels, so the library readers reject even
  a matched save and run. The driver checks references in the context
  of the standard library and refuses source sequential RMW actions.
  Inspection of one input still allows imports. Core input validation
  remains partial.
- The parser's existing partial functions are still outside the total
  execution model. This change adds no partial functions, axioms or
  proof shortcuts. Name-hash protection for distinct top-level spellings
  still operates per input. The separate dump loader still has the
  printer's limitations ([tray 65](upstream-tray/65-inner-arg-temps-core-symbol-loss.md)).

## Reproduction and controls

The [reproduction](2026-12-21_customer-backlog-open.md#1-scope-in-the-core-reader-5)
uses an independently staged standard library. The unmodified builtin
returns 3. Distinct inner and outer names return 42. The same spelling
returned 17 on the base Lean driver and 42 on OCaml. Both now return 42.
The defect is demonstrated with a modified runtime. The shipped
libraries reuse names, without a demonstrated wrong answer in those
shipped examples.

In a built checkout, run the following from the root with the local
switch active and `LEAN_ABORT_ON_PANIC=1`.

```sh
(cd lean_frontend && ../scripts/capped lake build core-parser-test &&
  ../scripts/capped .lake/build/bin/core-parser-test)
scripts/capped scripts/check_runtime_resolution.sh --selftest
```

At `a562df89e` the parser executable passed 307 tests. The runtime checks
passed all 37 witnesses and rejected both stub drivers. As a sensitivity check only,
pointing `CERB_LEAN_BIN_OVERRIDE` at the built parent driver and running
the witnesses without `--selftest` failed exactly the same-spelling case,
returning 17. No override belongs in the ladder run.

### Testing more binding forms

I compared 216 small changes to a private copy of the runtime with the
OCaml driver, the previous Lean binary and the corrected one. The new
Lean and OCaml results agreed with the expected integers in every case.
The parent returned a wrong number in 24 cases per convention, all with
the same spelling. The 54 distinct-name controls per convention agreed
on the parent too.

Use the same C file, driver arguments and body replacement as in the
[reproduction](2026-12-21_customer-backlog-open.md#1-scope-in-the-core-reader-5).
Repeat with `--switches=inner_arg_temps` on both drivers and replace
the body in `std_inner_arg_temps.core` instead. For each run, keep the
installed runtime intact and replace the copied file in a temporary
directory. The following recipe gives all the variants.

1. Choose `z` to mean either `x` or `y`. Bind `x` to 42 with a let,
   weak sequence or strong sequence. Use `pure(42)` for the sequences.
2. For each outer choice, try the same three binding forms for `z`
   with initializer `x + 5`. Either return `Specified(z)` in its scope
   (47), or put the inner binding in the input of a strong sequence
   binding `used`. Have that input end with `pure(z)`. Return the
   specified value of `x` (42), `used` (47) or `x + used` (89).
3. For each outer choice, also check six different inputs binding
   `used`, always returning the specified sum. Match `Specified(x + 5)`
   on `Specified(z: integer)` in a pure case and an effectful case.
   In another effectful case rebind `z` strongly to `z + 1` and return
   `z - 1`. Match `(x, x + 5)` against a wildcard then `z`. Use a
   strong binding of `z` in the taken arm of an if. Finally use a pure
   let inside `pure`. Each input should produce 47.

## Quotation review

With the original and new binaries I generated both standalone literals
before touching either pin. Both original SHA-256 values matched the
parent. For each pair I expanded the printer's sharing definitions in
dependency order and compared the whole result. Restoring only the new
empty-digest `SD_Id` numbers at or above 2⁶⁴ to the old numbers of the
same spelling yielded identical bytes. Each old name had one number and
each new number one spelling. This rules out unrelated literal changes,
but cannot alone verify that occurrences point to the correct binder.
The scope tests and both-driver control check that separately.

| Mode | Old hash prefix | New hash prefix | Distinct locals (std + impl) | Occurrences including binders |
| --- | --- | --- | ---: | ---: |
| Normal | `0a845b19` | `6a643594` | 360 + 13 | 819 |
| inner_arg_temps | `addb1648` | `c55d98de` | 279 + 13 | 657 |

To regenerate, run `scripts/libc_prep.sh --jsons "$TMPDIR/metadata"`
and pass each of the twelve paths it prints, in order, as a separate
`--libc-tu` argument. Run the capped driver at the repository root with
`--runtime=_build/install/default --fuel 1000000 --quote-libc OUT.lean
--libc tests/libc/libc.core` and those arguments. Repeat with
`--switches=inner_arg_temps` and `tests/libc/libc_inner_arg_temps.core`.
The two pins in `test/CoreQuote` are the unmodified output digests.
The complete round trips and replays are in Tier B row 13.
