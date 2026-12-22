# Core library symbols after issue 5

2026-12-21, updated 2026-12-22 · for cerberus-sl, cerberus-caesium and refinedc-lean

When updating the Cerberus pin, regenerate any Core quotations and
derived files that include the standard library or implementation.
Both standalone libc literals change, as do user quotations containing
those definitions. The quotation syntax, existing parser signatures
and calling conventions are unchanged.

- Use `CoreParser.parseStdFile path text` for standard library source,
  then `CoreParser.parseImplFile std path text` with that parsed library.
  The driver checks names even in untaken branches. The existing
  `parseLibraryFile` lets you inspect one file with imports left open.
  A successful inspection alone does not establish that the driver can
  load the file.
- For custom runtimes use source spellings such as `signed ichar`,
  `signed long_long` and `long_double`. Type aliases accepted in quoted
  types need not work in integer operators. Printer-only spellings
  including `wint_t` and `ptraddr_t` are rejected in runtime source.
  Use integer tokens in source. The dump reader accepts floating literals.
  Give a list its full type annotation, for example `[17]: [integer]`.
  The first declaration wins for duplicate ailnames or repeated
  implementation constants, even via different aliases.
- Each formal and local pattern binder gets a distinct identity.
  Quoted struct and union tags resolve in the same scope as variables.
  Indentation does not group a semicolon in source. Use parentheses
  to delimit the scope of a sequence explicitly.
- In runtime source, `save` and `run` have no label environment in the
  OCaml library reader. Lean rejects them too. The driver also refuses
  `seq_rmw` and `seq_rmw_with_forward` because the OCaml reader loses
  the address. These are runtime refusals (exit 2). The dump reader
  retains labels and action operands.
- The source reader follows OCaml's null placeholder for `Cfunction`.
  The dump reader reconstructs the printed function pointer. Names
  such as `Cfvfromint` can denote ordinary functions in source.
- Use the binder symbol from the parsed tree. Reconstructing it with
  `internSym` is correct only for interned names such as top-level
  declarations and imports. Compare symbols by digest and number.
  Preserve the number as a Lean `Nat` through any serialization. A
  64-bit truncation loses the separation from name hashes.
- Library symbols still have the empty digest. In the pair of inputs
  loaded by the driver, std locals start at 2⁶⁴ and implementation locals
  at 2⁶⁴ + 1, each stepping by two. They are deterministic for the
  parsed tree. Do not rely on stable local numbers between edits,
  combine unrelated std trees as one library, or allocate program
  symbols under the empty digest. Use the program's own nonempty digest
  and threaded supply for fresh program symbols.
- `parseFile`, standalone location stamping, the two pinned libc dumps,
  the libc parameter-name refusal and metadata stitching retain their
  existing contracts. This change cannot recover identities lost when
  printing a dump.

Run `opam exec --switch=. -- ./scripts/test_unit.sh --core-quote-libc`
from a built checkout for the default and `inner_arg_temps` round trips.
The [implementation record](2026-12-21_core-library-scopes-record.md) explains the symbol
and quotation checks. See also the [review](2026-12-22_customer-premerge-review.md).
This is a local branch change. Adoption requires
a published revision.
