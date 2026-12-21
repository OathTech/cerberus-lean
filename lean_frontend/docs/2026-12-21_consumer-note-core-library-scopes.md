# Core library symbols after issue 5

2026-12-21 · for cerberus-sl, cerberus-caesium and refinedc-lean

When updating the Cerberus pin, regenerate any Core quotations and
derived files that include the standard library or implementation.
Both standalone libc literals change, as do user quotations containing
those definitions. The syntax of the quotation, the public parser types
and the calling conventions are unchanged.

- `CoreParser.parseLibraryFile` assigns a distinct identity to each
  parameter, local pattern binder, sequential RMW variable and save
  parameter. A run uses the enclosing procedure's label, including forward
  references. Missing and multiply defined labels in a library body are
  parse errors. This check is stricter than relying on a label map overwrite.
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
and quotation checks. This is a local branch change. Adoption requires
a published revision.
